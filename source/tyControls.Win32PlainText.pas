unit tyControls.Win32PlainText;
{$mode objfpc}{$H+}

{ Win32 only (#689): plain text by the numbers of its glyphs.

  Asked to measure or draw a line of text, Windows has its layout engine look at it (Uniscribe,
  through DrawText, and through GetTextExtentPoint32 for a text with characters beyond Latin).
  The engine keeps the widths of glyphs in pages, and the first text that touches a page makes it
  work out the whole page: some milliseconds, for every page, at every size and weight. A Chinese
  font has some hundred pages, and three characters lie on three of them, so a form with a few
  dozen Chinese captions waited half a second for widths nobody asked about.

  Most text needs none of what the engine does. When a line is made of characters that stand for
  themselves, in a font that has a glyph for each of them and no rule for any of them, the text is
  its glyphs side by side, each as wide as it is: GetGlyphIndices, GetTextExtentPointI and
  ExtTextOut with ETO_GLYPH_INDEX say and draw exactly that, and ask about those glyphs only.

  WHAT IS PLAIN. Both have to hold, everything else is left to the system as before:
    - The characters (PlainChar): printable ASCII and Latin-1, Chinese and Japanese characters,
      their punctuation and full-width forms, some common signs. No combining marks, nothing written
      from right to left, no surrogates, no control characters.
    - The font (PlainFace): upright, a TrueType or OpenType font whose layout tables have no
      kerning and no ligature or contextual substitution. That is so for the interface fonts of
      Chinese and Korean Windows (Microsoft YaHei, SimSun, SimHei, DengXian, Microsoft JhengHei,
      Malgun Gothic). Segoe UI, Arial and Tahoma have kerning: they are not plain.

  The sizes are those DrawText gives, without exception, compared over the 9000 interface texts of
  this library and its examples, in eight fonts, from 11 to 31 pixels, regular and bold, in grey
  and in ClearType. So are the pixels, but for one case: DrawText draws a line with Chinese and Latin
  letters in several pieces, and where the last glyph of a piece touches the first of the next, a
  pixel or two of the seam may be a shade lighter or darker (one such line in a hundred, by a
  quarter of the full range at most). tests/test.win32.plaintext.pas compares a part of them.

  Main thread only. The whole unit is under LCLWin32: on every other widgetset it is empty. }

interface

{$IFDEF LCLWin32}
uses
  Windows;

var
  { FOR THE TESTS: leave all text to the system, as before #689; how many calls were answered by
    the numbers; how many faces have had their tables read. }
  TyWin32PlainTextByNumber: Boolean = True;
  TyWin32PlainTextAnswered: Integer = 0;
  TyWin32PlainFacesRead: Integer = 0;

{ GetTextExtentPoint for ACount bytes of UTF-8. False, and nothing done, when the text is not
  plain in the font of ADC. }
function TyWin32PlainExtent(ADC: HDC; AStr: PChar; ACount: Integer; out ASize: Windows.SIZE): Boolean;
{ DrawText, for one line without a prefix: with DT_CALCRECT it sets the right and the bottom of
  ARect, else it draws at its top left corner. AHeight: what DrawText returns. False as above, and
  for any other flag. }
function TyWin32PlainDrawText(ADC: HDC; AStr: PChar; ACount: Integer; var ARect: Windows.RECT;
  AFlags: UINT; out AHeight: Integer): Boolean;
{ A font was added or taken away: a name may stand for another font now. }
procedure TyWin32ForgetPlainFaces;
{$ENDIF}

implementation

{$IFDEF LCLWin32}
uses
  Classes, SysUtils, Generics.Collections;

const
  GGI_MARK_NONEXISTING_GLYPHS = 1;
  ETO_GLYPH_INDEX = $0010;
  cMaxChars = 1024;      { a longer line is no caption }

function GetGlyphIndicesW(DC: HDC; Str: PWideChar; Count: Integer; Glyphs: PWord;
  Flags: DWORD): DWORD; stdcall; external 'gdi32';
function GetTextExtentPointI(DC: HDC; Glyphs: PWord; Count: Integer; var Size: Windows.SIZE): BOOL;
  stdcall; external 'gdi32';
function GetFontData(DC: HDC; Table, Offset: DWORD; Buffer: Pointer; Size: DWORD): DWORD;
  stdcall; external 'gdi32';
function GetLayout(DC: HDC): DWORD; stdcall; external 'gdi32';

type
  TFaces = specialize TDictionary<UnicodeString, Boolean>;

var
  { by name, weight class and charset: whether the face is plain }
  GFaces: TFaces = nil;
  { the font asked about last }
  GLast: LOGFONTW;
  GLastPlain: Boolean = False;
  GLastKnown: Boolean = False;

procedure TyWin32ForgetPlainFaces;
begin
  GLastKnown := False;
  if GFaces <> nil then GFaces.Clear;
end;

function PlainChar(AChar: WideChar): Boolean;
begin
  case Ord(AChar) of
    $0020..$007E, $00A1..$00AC, $00AE..$00FF,
    $2010..$2027, $2030..$203B,            { dashes, quotes, dots, per mille ... }
    $20AC, $2103, $2116, $2122,            { euro, degree Celsius, number, trade mark }
    $2190..$2193, $2460..$249B, $25A0..$25FF,
    $3000..$3029, $3041..$3096, $30A1..$30FE,
    $3400..$4DBF, $4E00..$9FFF, $F900..$FAFF,
    $FF01..$FF5E, $FFE0..$FFE6:
      Result := True;
  else
    Result := False;
  end;
end;

type
  { a layout table of the font: GPOS or GSUB }
  TLayoutTable = record
    Data: array of Byte;
    Present, Good: Boolean;
  end;

function ReadLayoutTable(ADC: HDC; const ATag: string): TLayoutTable;
var
  n, tag: DWORD;
begin
  Result := Default(TLayoutTable);
  tag := Ord(ATag[1]) or (Ord(ATag[2]) shl 8) or (Ord(ATag[3]) shl 16) or (DWORD(Ord(ATag[4])) shl 24);
  n := GetFontData(ADC, tag, 0, nil, 0);
  if n = GDI_ERROR then
  begin
    Result.Good := True;   { it has none }
    Exit;
  end;
  Result.Present := True;
  { The list of features is at the start of the table, long before its rules. }
  if n > 65536 then n := 65536;
  if n < 10 then Exit;
  SetLength(Result.Data, n);
  Result.Good := GetFontData(ADC, tag, 0, @Result.Data[0], n) = n;
end;

{ Whether ATable has one of the features named in ANames (four letters each, one after the
  other) -- or cannot be read, which counts as having it. }
function HasFeature(const ATable: TLayoutTable; const ANames: string): Boolean;

  function Word16(AAt: Integer): Integer;
  begin
    if AAt + 1 > High(ATable.Data) then Exit(-1);
    Result := ATable.Data[AAt] shl 8 or ATable.Data[AAt + 1];
  end;

var
  at, count, i, k: Integer;
  name: string;
begin
  if not ATable.Good then Exit(True);
  Result := False;
  if not ATable.Present then Exit;
  at := Word16(6);                       { offset of the feature list }
  if at < 0 then Exit(True);
  if at = 0 then Exit;
  count := Word16(at);
  if (count < 0) or (at + 2 + count * 6 > Length(ATable.Data)) then Exit(True);
  for i := 0 to count - 1 do
  begin
    SetLength(name, 4);
    for k := 1 to 4 do name[k] := Chr(ATable.Data[at + 2 + i * 6 + k - 1]);
    k := Pos(name, ANames);
    if (k > 0) and ((k - 1) mod 4 = 0) then Exit(True);
  end;
end;

function ReadFace(ADC: HDC): Boolean;
var
  place, swap: TLayoutTable;
begin
  Inc(TyWin32PlainFacesRead);
  { a bitmap or a vector font has no tables at all: there is nothing to win with it }
  if GetFontData(ADC, Ord('c') or (Ord('m') shl 8) or (Ord('a') shl 16) or (DWORD(Ord('p')) shl 24),
       0, nil, 0) = GDI_ERROR then Exit(False);
  place := ReadLayoutTable(ADC, 'GPOS');
  { an old font's pairs in 'kern' are the engine's business when it has no newer table }
  if not place.Present and (GetFontData(ADC, Ord('k') or (Ord('e') shl 8) or (Ord('r') shl 16)
       or (DWORD(Ord('n')) shl 24), 0, nil, 0) <> GDI_ERROR) then Exit(False);
  if HasFeature(place, 'kerndist') then Exit(False);
  swap := ReadLayoutTable(ADC, 'GSUB');
  { what is on without being asked for, but ccmp, which is about marks }
  Result := not HasFeature(swap, 'ligacligcaltrligrcltlocl');
end;

{ Whether text in the font of ADC is its glyphs side by side, and the DC draws them where the
  LCL's callers expect it: upright, one unit a pixel, from the top left corner. }
function PlainFace(ADC: HDC; ADraws: Boolean): Boolean;
var
  lf: LOGFONTW;
  key: UnicodeString;
begin
  Result := False;
  lf := Default(LOGFONTW);
  if GetObjectW(GetCurrentObject(ADC, OBJ_FONT), SizeOf(lf), @lf) = 0 then Exit;
  if (lf.lfEscapement <> 0) or (lf.lfOrientation <> 0) or (lf.lfItalic <> 0)
    or (lf.lfFaceName[0] = '@') or (lf.lfWidth <> 0) then Exit;
  if ADraws and ((lf.lfUnderline <> 0) or (lf.lfStrikeOut <> 0)) then Exit;
  if (GetMapMode(ADC) <> MM_TEXT) or (GetTextCharacterExtra(ADC) <> 0) or (GetTextAlign(ADC) <> 0)
    or (GetLayout(ADC) <> 0) or (GetGraphicsMode(ADC) <> GM_COMPATIBLE) then Exit;
  if GLastKnown and (CompareByte(lf, GLast, SizeOf(lf)) = 0) then Exit(GLastPlain);
  key := UnicodeString(PWideChar(@lf.lfFaceName[0])) + '|' + UnicodeString(IntToStr(Ord(lf.lfWeight >= 600)))
    + '|' + UnicodeString(IntToStr(lf.lfCharSet));
  if GFaces = nil then GFaces := TFaces.Create;
  if not GFaces.TryGetValue(key, Result) then
  begin
    Result := ReadFace(ADC);
    GFaces.Add(key, Result);
  end;
  GLast := lf;
  GLastPlain := Result;
  GLastKnown := True;
end;

type
  TGlyphs = array[0..cMaxChars - 1] of Word;

{ The glyphs of ACount bytes of UTF-8, when the text is plain. }
function PlainGlyphs(ADC: HDC; AStr: PChar; ACount: Integer; ADraws: Boolean; out AGlyphs: TGlyphs;
  out AChars: Integer): Boolean;
var
  w: UnicodeString;
  i: Integer;
begin
  Result := False;
  AChars := 0;
  if not TyWin32PlainTextByNumber or (GetCurrentThreadId <> MainThreadID) or (AStr = nil) then Exit;
  if ACount < 0 then ACount := StrLen(AStr);
  if (ACount = 0) or (ACount > cMaxChars) then Exit;
  SetLength(w, ACount);
  i := Utf8ToUnicode(PUnicodeChar(w), ACount + 1, AStr, ACount) - 1;
  if i <= 0 then Exit;
  AChars := i;
  for i := 1 to AChars do
    if not PlainChar(w[i]) then Exit;
  if not PlainFace(ADC, ADraws) then Exit;
  if GetGlyphIndicesW(ADC, PWideChar(w), AChars, @AGlyphs[0], GGI_MARK_NONEXISTING_GLYPHS)
     <> DWORD(AChars) then Exit;
  for i := 0 to AChars - 1 do
    if AGlyphs[i] = $FFFF then Exit;     { another font has to help out }
  Result := True;
end;

function TyWin32PlainExtent(ADC: HDC; AStr: PChar; ACount: Integer; out ASize: Windows.SIZE): Boolean;
var
  g: TGlyphs;
  n: Integer;
begin
  ASize := Default(Windows.SIZE);
  Result := PlainGlyphs(ADC, AStr, ACount, False, g, n) and GetTextExtentPointI(ADC, @g[0], n, ASize);
  if Result then Inc(TyWin32PlainTextAnswered);
end;

function TyWin32PlainDrawText(ADC: HDC; AStr: PChar; ACount: Integer; var ARect: Windows.RECT;
  AFlags: UINT; out AHeight: Integer): Boolean;
const
  cKnown = DT_CALCRECT or DT_SINGLELINE or DT_NOPREFIX or DT_NOCLIP;
var
  g: TGlyphs;
  n: Integer;
  sz: Windows.SIZE;
  opts: UINT;
begin
  Result := False;
  AHeight := 0;
  if ((AFlags and not cKnown) <> 0) or ((AFlags and DT_SINGLELINE) = 0)
    or ((AFlags and DT_NOPREFIX) = 0) then Exit;
  if not PlainGlyphs(ADC, AStr, ACount, (AFlags and DT_CALCRECT) = 0, g, n) then Exit;
  sz := Default(Windows.SIZE);
  if not GetTextExtentPointI(ADC, @g[0], n, sz) then Exit;
  if (AFlags and DT_CALCRECT) <> 0 then
  begin
    ARect.Right := ARect.Left + sz.cx;
    ARect.Bottom := ARect.Top + sz.cy;
  end
  else
  begin
    opts := ETO_GLYPH_INDEX;
    if (AFlags and DT_NOCLIP) = 0 then opts := opts or ETO_CLIPPED;
    if not ExtTextOutW(ADC, ARect.Left, ARect.Top, opts, @ARect, PWideChar(@g[0]), n, nil) then Exit;
  end;
  AHeight := sz.cy;
  Inc(TyWin32PlainTextAnswered);
  Result := True;
end;

finalization
  FreeAndNil(GFaces);
{$ENDIF}

end.
