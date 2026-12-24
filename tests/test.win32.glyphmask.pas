unit test.win32.glyphmask;
{$mode objfpc}{$H+}

{ Win32: an icon of an icon font is made from the outline the system has of it, without BGRA's
  bitmaps (#684). It has to be the picture BGRA's text call draws, to the pixel, in every size,
  font and colour, and whatever this way does not know has to be left to BGRA. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Forms, Graphics, LazUTF8, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes, BGRAText,
  tyControls.Types, tyControls.Painter, tyControls.PlatformWS, tyControls.IconFont,
  tyControls.Icons.Lucide
  {$IFDEF LCLWin32}, tyControls.Win32WS, tyControls.Win32Glyphs{$ENDIF};

type
  TTyGlyphMaskTest = class(TTestCase)
  {$IFDEF LCLWin32}
  private
    { an icon as AWay makes it, never from a kept mask }
    function Picture(AFont: TTyCustomIconFont; ACode: Cardinal; ASize: Integer; AColor: TTyColor;
      AWay: TTyWin32GlyphWay): TBGRABitmap;
    procedure CheckAsBgraDraws(const AFamily: string; const ACodes: array of Cardinal;
      const ASizes: array of Integer; AColor: TTyColor);
    procedure CheckLeftToBgra(const AWhat, AFamily, AText: string; ASize: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheIconsAreTheOnesBgraDraws;
    procedure TestInAClearColour;
    procedure TestInFontsWithADescentAndWideGlyphs;
    procedure TestGlyphsThatLeaveTheFontsBox;
    procedure TestAFontWithWrongNumbers;
    procedure TestAnIconCostsAnOutlineAndNoObject;
    procedure TestALargeIconIsDrawnOnTheKeptBitmap;
    procedure TestIconsThatFillTheirLineAreOutlinesToo;
    procedure TestGlyphsLargerThanTheirSquareAreOutlinesToo;
    procedure TestADifferenceInAPlainGlyphIsSeen;
    procedure TestWhatItDoesNotKnowIsLeftToBgra;
    procedure TestAFamilyThatComesAndGoes;
    procedure TestAnUnloadedFileIsNotInUse;
    procedure TestFewFontsAreKeptAndTheOldestGoes;
    procedure TestAnotherThreadKeepsToBgra;
  {$ENDIF}
  end;

{ Lucide's bytes with another family name, of six letters, in its name table. }
function RenamedLucide(const AFace: string): RawByteString;

implementation

function RenamedLucide(const AFace: string): RawByteString;
var
  s: TFileStream;
  i, j, hits: Integer;
begin
  s := TFileStream.Create(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'assets' + PathDelim
    + 'lucide' + PathDelim + 'lucide.ttf', fmOpenRead or fmShareDenyWrite);
  try
    Result := '';
    SetLength(Result, s.Size);
    s.ReadBuffer(Result[1], s.Size);
  finally
    s.Free;
  end;
  hits := 0;
  for i := 1 to Length(Result) - 12 do
    if CompareMem(@Result[i], PChar('lucide'), 6) then
    begin
      Move(PChar(AFace)^, Result[i], 6);
      Inc(hits);
    end
    else if CompareMem(@Result[i], PChar(#0'l'#0'u'#0'c'#0'i'#0'd'#0'e'), 12) then
    begin
      for j := 0 to 5 do Result[i + 1 + j * 2] := AFace[j + 1];
      Inc(hits);
    end;
  if hits < 2 then raise Exception.Create('the family name was not found');
end;

{$IFDEF LCLWin32}
function GetGlyphIndicesW(DC: HDC; Str: PWideChar; Count: Integer; Glyphs: PWord;
  Flags: DWORD): DWORD; stdcall; external 'gdi32';

const
  cBlack = TTyColor($FF000000);

var
  WidgetSetReady: Boolean = False;

procedure TTyGlyphMaskTest.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  TyWin32GlyphWay := gwOutline;
  TyWin32GlyphsByIndex := True;
  TyInvalidateTextMeasureCache;
  TyWin32DropGlyphFonts;
end;

procedure TTyGlyphMaskTest.TearDown;
begin
  TyWin32GlyphWay := gwOutline;
  TyInvalidateTextMeasureCache;
end;

function Differ(A, B: TBGRABitmap): Integer;
var
  p, q: PBGRAPixel;
  i: Integer;
begin
  if (A.Width <> B.Width) or (A.Height <> B.Height) then Exit(MaxInt);
  Result := 0;
  p := A.Data;
  q := B.Data;
  for i := 1 to A.NbPixels do
  begin
    if PCardinal(p)^ <> PCardinal(q)^ then Inc(Result);
    Inc(p);
    Inc(q);
  end;
end;

function LucideCode(AIndex: Integer): Cardinal;
begin
  Result := TyLucideFont.CodepointOf(TyLucideGlyphName(AIndex));
end;

function TTyGlyphMaskTest.Picture(AFont: TTyCustomIconFont; ACode: Cardinal; ASize: Integer;
  AColor: TTyColor; AWay: TTyWin32GlyphWay): TBGRABitmap;
begin
  TyInvalidateTextMeasureCache;     { and with it the kept masks }
  TyWin32GlyphWay := AWay;
  try
    Result := AFont.RenderCodepoint(ACode, ASize, AColor);
  finally
    TyWin32GlyphWay := gwOutline;
  end;
end;

{ Each size is gone through twice over: what a font learns from its first glyphs is what the
  others are made with. }
procedure TTyGlyphMaskTest.CheckAsBgraDraws(const AFamily: string; const ACodes: array of Cardinal;
  const ASizes: array of Integer; AColor: TTyColor);
var
  f: TTyIconFont;
  i, k, inked: Integer;
  want, got: array of TBGRABitmap;
  way: TTyWin32GlyphWay;
begin
  f := TTyIconFont.Create(nil);
  want := nil;
  got := nil;
  SetLength(want, Length(ACodes));
  SetLength(got, Length(ACodes));
  try
    f.FontFamily := AFamily;
    for k := 0 to High(ASizes) do
    begin
      inked := 0;
      TyInvalidateTextMeasureCache;
      TyWin32GlyphWay := gwBgra;
      for i := 0 to High(ACodes) do
      begin
        want[i] := f.RenderCodepoint(ACodes[i], ASizes[k], AColor);
        if not want[i].Empty then Inc(inked);
      end;
      AssertTrue(Format('%s has these icons', [AFamily]), inked > Length(ACodes) div 2);
      for way := gwOutline to gwText do
      begin
        TyInvalidateTextMeasureCache;
        TyWin32GlyphWay := way;
        for i := 0 to High(ACodes) do got[i] := f.RenderCodepoint(ACodes[i], ASizes[k], AColor);
        for i := 0 to High(ACodes) do
        begin
          AssertEquals(Format('%s %x at %d px, way %d: pixels that differ',
            [AFamily, ACodes[i], ASizes[k], Ord(way)]), 0, Differ(want[i], got[i]));
          FreeAndNil(got[i]);
        end;
      end;
      for i := 0 to High(ACodes) do FreeAndNil(want[i]);
    end;
  finally
    TyWin32GlyphWay := gwOutline;
    for i := 0 to High(ACodes) do
    begin
      want[i].Free;
      got[i].Free;
    end;
    f.Free;
  end;
end;

procedure TTyGlyphMaskTest.TestTheIconsAreTheOnesBgraDraws;
var
  codes: array of Cardinal;
  i: Integer;
begin
  codes := nil;
  SetLength(codes, 24);
  for i := 0 to High(codes) do codes[i] := LucideCode(7 + i * 83);
  CheckAsBgraDraws(TyLucideFont.FontFamily, codes, [8, 9, 12, 16, 17, 20, 24, 32, 48], cBlack);
  SetLength(codes, 8);
  CheckAsBgraDraws(TyLucideFont.FontFamily, codes, [57, 72, 100, 128], cBlack);
end;

procedure TTyGlyphMaskTest.TestInAClearColour;
const
  cColours: array[0..3] of TTyColor = ($80FFFFFF, $38C01020, $01123456, $FE2060C0);
var
  i: Integer;
begin
  for i := 0 to High(cColours) do
    CheckAsBgraDraws(TyLucideFont.FontFamily, [LucideCode(3), LucideCode(400), LucideCode(900),
      LucideCode(1500)], [16, 24], cColours[i]);
end;

procedure TTyGlyphMaskTest.TestInFontsWithADescentAndWideGlyphs;
var
  done: Integer;
begin
  { glyphs below the line, wider than the square and taller than it; which of these fonts there
    are depends on the Windows }
  done := 0;
  if Screen.Fonts.IndexOf('Wingdings') >= 0 then
  begin
    CheckAsBgraDraws('Wingdings', [$F04A, $F028, $F0E0, $F0FC, $F06C, $F076, $F051, $F0AB],
      [12, 16, 24, 48, 72], cBlack);
    Inc(done);
  end;
  if Screen.Fonts.IndexOf('Webdings') >= 0 then
  begin
    CheckAsBgraDraws('Webdings', [$F04A, $F028, $F0E0, $F0FC, $F06C, $F076, $F051, $F0AB],
      [12, 16, 24, 48], cBlack);
    Inc(done);
  end;
  if Screen.Fonts.IndexOf('Marlett') >= 0 then
  begin
    CheckAsBgraDraws('Marlett', [$F030, $F031, $F032, $F072, $F061, $F062, $F069, $F06E],
      [8, 12, 16, 24, 48], cBlack);
    Inc(done);
  end;
  if Screen.Fonts.IndexOf('Segoe MDL2 Assets') >= 0 then
  begin
    CheckAsBgraDraws('Segoe MDL2 Assets', [$E700, $E701, $E713, $E721, $E73E, $E76C, $E8BB, $E921],
      [10, 16, 20, 24, 48, 72], cBlack);
    Inc(done);
  end;
  if done = 0 then Ignore('none of the fonts is installed');
end;

{ The last ones reach over the box that the font gives for all its glyphs, at the top or at the left:
  the system's numbers of their outlines are not those of its data. The plain ones before them teach
  the font all its shades, so that nothing but the outline itself can tell. }
procedure TTyGlyphMaskTest.TestGlyphsThatLeaveTheFontsBox;
const
  cCut: array[0..9] of Cardinal = ($E0C5, $E0C6, $E0C7, $E0C8, $E0C9, $E195, $E1CF, $E1D1, $E202, $E218);
  cAside: array[0..5] of Cardinal = ($F04E, $F0A4, $F0BE, $F0F6, $F0F8, $F0E8);
var
  codes: array of Cardinal;
  i, done: Integer;
begin
  done := 0;
  codes := nil;
  if Screen.Fonts.IndexOf('Segoe UI Symbol') >= 0 then
  begin
    SetLength(codes, 40 + Length(cCut));
    for i := 0 to 39 do codes[i] := $E100 + i;
    for i := 0 to High(cCut) do codes[40 + i] := cCut[i];
    CheckAsBgraDraws('Segoe UI Symbol', codes, [8, 14, 20, 24, 36], cBlack);
    Inc(done);
  end;
  if Screen.Fonts.IndexOf('Symbol') >= 0 then
  begin
    SetLength(codes, 24 + Length(cAside));
    for i := 0 to 23 do codes[i] := $F061 + i;
    { at 8 px Windows itself draws this one in two ways, a pixel apart, and takes turns }
    codes[$F072 - $F061] := $F041;
    for i := 0 to High(cAside) do codes[24 + i] := cAside[i];
    CheckAsBgraDraws('Symbol', codes, [8, 12, 16, 28, 40], cBlack);
    Inc(done);
  end;
  if done = 0 then Ignore('neither font is installed');
end;

procedure TTyGlyphMaskTest.TestAnIconCostsAnOutlineAndNoObject;
var
  i, lines, texts, made: Integer;
begin
  lines := TyWin32GlyphOutlines;
  texts := TyWin32GlyphTexts;
  for i := 0 to 59 do TyLucideFont.RenderCodepoint(LucideCode(i * 5), 20, cBlack).Free;
  { the first ones teach which shade a level is }
  AssertTrue(Format('%d of 60 were drawn large', [TyWin32GlyphTexts - texts]),
    TyWin32GlyphTexts - texts < 12);
  AssertTrue(Format('%d from their outlines', [TyWin32GlyphOutlines - lines]),
    TyWin32GlyphOutlines - lines > 40);
  made := TyWin32GlyphObjectsMade;
  lines := TyWin32GlyphOutlines;
  texts := TyWin32GlyphTexts;
  for i := 0 to 59 do TyLucideFont.RenderCodepoint(LucideCode(1000 + i * 5), 20, cBlack).Free;
  AssertEquals('no context, bitmap or font for any of the next 60', made, TyWin32GlyphObjectsMade);
  AssertTrue('all but a few from their outlines',
    (TyWin32GlyphOutlines - lines > 45) and (TyWin32GlyphTexts - texts < 6));
end;

procedure TTyGlyphMaskTest.TestALargeIconIsDrawnOnTheKeptBitmap;
var
  i, made: Integer;
begin
  TyWin32GlyphWay := gwText;
  TyLucideFont.RenderCodepoint(LucideCode(0), 72, cBlack).Free;
  made := TyWin32GlyphObjectsMade;
  for i := 1 to 10 do TyLucideFont.RenderCodepoint(LucideCode(i), 72, cBlack).Free;
  AssertEquals('objects', made, TyWin32GlyphObjectsMade);
end;

procedure TTyGlyphMaskTest.TestIconsThatFillTheirLineAreOutlinesToo;
var
  f: TTyIconFont;
  i, lines, texts: Integer;
begin
  { most icons of this font reach from the top of the line to its bottom, and from side to side }
  if Screen.Fonts.IndexOf('Segoe MDL2 Assets') < 0 then
  begin
    Ignore('the font is not installed');
    Exit;
  end;
  f := TTyIconFont.Create(nil);
  try
    f.FontFamily := 'Segoe MDL2 Assets';
    lines := TyWin32GlyphOutlines;
    texts := TyWin32GlyphTexts;
    for i := $E700 to $E77F do f.RenderCodepoint(i, 16, cBlack).Free;
    lines := TyWin32GlyphOutlines - lines;
    texts := TyWin32GlyphTexts - texts;
    AssertTrue(Format('%d outlines, %d drawn', [lines, texts]), lines > 10 * texts);
  finally
    f.Free;
  end;
end;

procedure TTyGlyphMaskTest.TestGlyphsLargerThanTheirSquareAreOutlinesToo;
const
  { from two to three times as wide or high as a letter }
  cCodes: array[0..12] of Cardinal = ($E000, $E001, $E002, $E003, $E004, $E006, $E007, $E009, $E00A,
    $E00B, $E00C, $E00D, $E00F);
var
  f: TTyIconFont;
  i, lines: Integer;
begin
  if Screen.Fonts.IndexOf('Gabriola') < 0 then
  begin
    Ignore('the font is not installed');
    Exit;
  end;
  f := TTyIconFont.Create(nil);
  try
    f.FontFamily := 'Gabriola';
    lines := TyWin32GlyphOutlines;
    for i := 0 to High(cCodes) do f.RenderCodepoint(cCodes[i], 20, cBlack).Free;
    lines := TyWin32GlyphOutlines - lines;
    AssertTrue(Format('%d of 13 outlines', [lines]), lines > 6);
  finally
    f.Free;
  end;
  CheckAsBgraDraws('Gabriola', cCodes, [10, 20, 40], cBlack);
end;

{ Frames of upright and level lines, whose outlines have solid ink and none. At this size the system
  smooths the edges of the text and not of the outline: that is all there is to tell them apart. }
procedure TTyGlyphMaskTest.TestADifferenceInAPlainGlyphIsSeen;
begin
  if Screen.Fonts.IndexOf('Segoe MDL2 Assets') >= 0 then
    CheckAsBgraDraws('Segoe MDL2 Assets', [$E922, $EF2D, $EF2E, $EF2F, $E700, $E713], [55, 72], cBlack)
  else
    Ignore('the font is not installed');
end;

procedure TTyGlyphMaskTest.CheckLeftToBgra(const AWhat, AFamily, AText: string; ASize: Integer);
var
  mask: array of Byte;
  i: Integer;
begin
  mask := nil;
  SetLength(mask, ASize * ASize);
  FillChar(mask[0], Length(mask), 77);
  AssertFalse(AWhat, TyGlyphMask(AFamily, AText, ASize, @mask[0]));
  for i := 0 to High(mask) do AssertEquals(AWhat + ': left as it was', 77, mask[i]);
end;

procedure NoText(bmp: TBGRACustomBitmap; AFont: TFont; xf, yf: single; text: string;
  color: TBGRAPixel; tex: IBGRAScanner; align: TAlignment; mode: TBGRATextOutImproveReadabilityMode);
begin
end;

procedure TTyGlyphMaskTest.TestWhatItDoesNotKnowIsLeftToBgra;
var
  fam, moon, sun: string;
  mask: array[0..16 * 16 - 1] of Byte;
begin
  fam := TyLucideFont.FontFamily;
  moon := TyLucideFont.GlyphText('moon');
  sun := TyLucideFont.GlyphText('sun');
  AssertTrue('an icon it takes', TyGlyphMask(fam, moon, 16, @mask[0]));
  CheckLeftToBgra('two of them', fam, moon + sun, 16);
  CheckLeftToBgra('nothing', fam, '', 16);
  CheckLeftToBgra('a letter', 'Arial', 'g', 16);
  CheckLeftToBgra('a letter of three bytes', 'Arial', UnicodeToUTF8($4E2D), 16);
  CheckLeftToBgra('half a character', fam, Copy(moon, 1, 2), 16);
  CheckLeftToBgra('an icon beyond the first 65,536', fam, UnicodeToUTF8($F0001), 16);
  CheckLeftToBgra('one the font has not got', fam, UnicodeToUTF8($F8F0), 16);
  CheckLeftToBgra('a small one, which BGRA scales in another way', fam, moon, 7);
  CheckLeftToBgra('a very large one', fam, moon, 129);
  AssertTrue('BGRATextFX is not in the tests', BGRATextOutImproveReadabilityProc = nil);
  BGRATextOutImproveReadabilityProc := @NoText;
  try
    CheckLeftToBgra('another drawing of text in BGRA', fam, moon, 16);
  finally
    BGRATextOutImproveReadabilityProc := nil;
  end;
end;

function BigEndian(const AData: RawByteString; APos, ACount: Integer): LongWord;
begin
  Result := 0;
  while ACount > 0 do
  begin
    Result := Result shl 8 or Ord(AData[APos]);
    Inc(APos);
    Dec(ACount);
  end;
end;

{ Where the table AName of a font file begins, counted from 1. }
function TableAt(const AData: RawByteString; const AName: string): Integer;
var
  i: Integer;
begin
  for i := 0 to Integer(BigEndian(AData, 5, 2)) - 1 do
    if Copy(AData, 13 + 16 * i, 4) = AName then Exit(BigEndian(AData, 13 + 16 * i + 8, 4) + 1);
  raise Exception.Create('no table ' + AName);
end;

{ The icon stands AUnits further to the right in its place than its outline says, or to the left. }
procedure MoveIcon(var AData: RawByteString; AGlyph, AUnits: Integer);
var
  p: Integer;
  bearing: SmallInt;
begin
  UniqueString(AData);
  p := TableAt(AData, 'hmtx') + 4 * AGlyph + 2;
  bearing := SmallInt(BigEndian(AData, p, 2)) + AUnits;
  AData[p] := Chr(Hi(Word(bearing)));
  AData[p + 1] := Chr(Lo(Word(bearing)));
end;

function GlyphOf(const AFamily: string; ACode: Cardinal): Integer;
var
  dc: HDC;
  fnt: TFont;
  ch: WideChar;
  glyph: Word;
begin
  dc := CreateCompatibleDC(0);
  fnt := TFont.Create;
  try
    fnt.Name := AFamily;
    fnt.Height := 40;
    SelectObject(dc, fnt.Reference.Handle);
    ch := WideChar(ACode);
    glyph := $FFFF;
    GetGlyphIndicesW(dc, @ch, 1, @glyph, 1);
    SelectObject(dc, GetStockObject(SYSTEM_FONT));
    Result := glyph;
  finally
    DeleteDC(dc);
    fnt.Free;
  end;
end;

{ Icon fonts are put together by all sorts of tools. Here an icon stands somewhere else than its
  outline says, and so reaches over the box the font gives for its glyphs, by a pixel or by many,
  on either side. }
procedure TTyGlyphMaskTest.TestAFontWithWrongNumbers;
const
  cFace = 'tygmbd';
  cIcons: array[0..2] of string = ('circle', 'heart', 'moon');
  cUnits = 1000;                     { of an em in this font }
var
  data, moved: RawByteString;
  codes: array of Cardinal;
  glyph, i, k, left, right, at: Integer;
  source: TTyIconFont;
begin
  data := RenamedLucide(cFace);
  AssertEquals('units', cUnits, BigEndian(data, TableAt(data, 'head') + 18, 2));
  codes := nil;
  SetLength(codes, 13);
  for i := 0 to 11 do codes[i] := LucideCode(100 + 7 * i);
  for k := 0 to High(cIcons) do
  begin
    codes[12] := TyLucideFont.CodepointOf(cIcons[k]);
    glyph := GlyphOf(TyLucideFont.FontFamily, codes[12]);
    at := TableAt(data, 'glyf') + Integer(BigEndian(data, TableAt(data, 'loca') + 4 * glyph, 4));
    left := SmallInt(BigEndian(data, at + 2, 2));
    right := SmallInt(BigEndian(data, at + 6, 2));
    for i := 0 to 11 do
    begin
      moved := data;
      if Odd(i) then MoveIcon(moved, glyph, cUnits - right + 18 * i)
      else MoveIcon(moved, glyph, -left - 46 - 3 * i);
      source := TTyIconFont.Create(nil);
      try
        source.LoadFontFromMemory(@moved[1], Length(moved), cFace);
        AssertTrue(source.LoadError, source.Available);
        CheckAsBgraDraws(cFace, codes, [12, 24], cBlack);
      finally
        source.Free;
      end;
    end;
  end;
end;

procedure TTyGlyphMaskTest.TestAFamilyThatComesAndGoes;
const
  cFace = 'tygm84';
var
  f, source: TTyIconFont;
  before, there, after, want: TBGRABitmap;
  data: RawByteString;
  code: Cardinal;
begin
  data := RenamedLucide(cFace);
  code := TyLucideFont.CodepointOf('house');
  before := nil;
  there := nil;
  after := nil;
  source := nil;
  f := TTyIconFont.Create(nil);
  want := Picture(TyLucideFont, code, 24, cBlack, gwBgra);
  try
    f.FontFamily := cFace;
    before := f.RenderCodepoint(code, 24, cBlack);
    AssertTrue('there is no such family', Differ(want, before) > 0);
    source := TTyIconFont.Create(nil);
    source.LoadFontFromMemory(@data[1], Length(data), cFace);
    AssertTrue('registered', source.Available);
    there := f.RenderCodepoint(code, 24, cBlack);
    AssertEquals('the icon', 0, Differ(want, there));
    FreeAndNil(source);
    after := f.RenderCodepoint(code, 24, cBlack);
    AssertEquals('and as before once it is gone: nothing here holds the font', 0,
      Differ(before, after));
  finally
    source.Free;
    f.Free;
    want.Free;
    before.Free;
    there.Free;
    after.Free;
  end;
end;

procedure TTyGlyphMaskTest.TestAnUnloadedFileIsNotInUse;
const
  cFace = 'tygmfi';
  cSizes: array[0..2] of Integer = (16, 24, 72);
var
  f: TTyIconFont;
  fileName: string;
  data: RawByteString;
  s: TFileStream;
  i, k: Integer;
begin
  { a program that replaces the file of its icons }
  data := RenamedLucide(cFace);
  fileName := GetTempDir(False) + cFace + '-' + IntToStr(GetProcessID) + '.ttf';
  f := TTyIconFont.Create(nil);
  try
    f.FontFamily := cFace;
    for i := 0 to High(cSizes) do
    begin
      s := TFileStream.Create(fileName, fmCreate);
      try
        s.WriteBuffer(data[1], Length(data));
      finally
        s.Free;
      end;
      f.FontFile := fileName;
      AssertTrue(f.LoadError, f.Available);
      k := TyWin32GlyphsAnswered;
      f.RenderCodepoint(LucideCode(3), cSizes[i], cBlack).Free;
      f.RenderCodepoint(LucideCode(9), cSizes[i], cBlack).Free;
      AssertEquals('drawn here', k + 2, TyWin32GlyphsAnswered);
      f.FontFile := '';
      AssertTrue(Format('icons of %d px: the file can be deleted', [cSizes[i]]), DeleteFile(fileName));
    end;
  finally
    f.Free;
    DeleteFile(fileName);
  end;
end;

procedure TTyGlyphMaskTest.TestFewFontsAreKeptAndTheOldestGoes;
var
  i: Integer;
  want, got: TBGRABitmap;
begin
  for i := 10 to 29 do TyLucideFont.RenderCodepoint(LucideCode(1), i, cBlack).Free;
  AssertEquals('fonts kept', 8, TyWin32GlyphFontsKept);
  i := TyWin32GlyphObjectsMade;
  TyLucideFont.RenderCodepoint(LucideCode(2), 22, cBlack).Free;
  TyLucideFont.RenderCodepoint(LucideCode(2), 29, cBlack).Free;
  AssertEquals('the last eight sizes', i, TyWin32GlyphObjectsMade);
  { 22 was used again: the next one that goes is 23 }
  TyLucideFont.RenderCodepoint(LucideCode(2), 30, cBlack).Free;
  i := TyWin32GlyphObjectsMade;
  TyLucideFont.RenderCodepoint(LucideCode(3), 22, cBlack).Free;
  AssertEquals('still there', i, TyWin32GlyphObjectsMade);
  TyLucideFont.RenderCodepoint(LucideCode(3), 23, cBlack).Free;
  AssertEquals('made again', i + 1, TyWin32GlyphObjectsMade);
  want := Picture(TyLucideFont, LucideCode(77), 10, cBlack, gwBgra);
  got := Picture(TyLucideFont, LucideCode(77), 10, cBlack, gwOutline);
  try
    AssertEquals('a size that had gone', 0, Differ(want, got));
  finally
    want.Free;
    got.Free;
  end;
end;

type
  TIconThread = class(TThread)
  public
    Got: TBGRABitmap;
    procedure Execute; override;
  end;

procedure TIconThread.Execute;
begin
  Got := TyLucideFont.RenderGlyph('moon', 16, cBlack);
end;

procedure TTyGlyphMaskTest.TestAnotherThreadKeepsToBgra;
var
  t: TIconThread;
  lines, texts: Integer;
  want: TBGRABitmap;
begin
  want := Picture(TyLucideFont, TyLucideFont.CodepointOf('moon'), 16, cBlack, gwBgra);
  TyInvalidateTextMeasureCache;        { nor is there a mask it could be made from }
  lines := TyWin32GlyphOutlines;
  texts := TyWin32GlyphTexts;
  t := TIconThread.Create(True);
  try
    t.Start;
    t.WaitFor;
    AssertTrue('it ran', (t.FatalException = nil) and (t.Got <> nil));
    AssertEquals('outlines', lines, TyWin32GlyphOutlines);
    AssertEquals('drawn large', texts, TyWin32GlyphTexts);
    AssertEquals('the same icon', 0, Differ(want, t.Got));
  finally
    t.Got.Free;
    t.Free;
    want.Free;
  end;
end;
{$ENDIF}

initialization
  {$IFDEF LCLWin32}
  RegisterTest(TTyGlyphMaskTest);
  {$ENDIF}
end.
