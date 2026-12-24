unit tyControls.Win32Glyphs;
{$mode objfpc}{$H+}

{ Win32 only (#684): the picture of one icon of an icon font.

  BGRABitmap draws it as it draws any text: six times as large, white on black, and scaled down.
  Of the time that took only a part was the system drawing the glyph. The rest was bitmaps, device
  contexts and fonts made and given back for each icon, the glyph measured twice, and tens of
  thousands of pixels cleared and copied. This unit takes the same steps, with the same numbers at
  every one of them, on one device context and with the fonts kept, and the pixels are BGRA's.

  THE OUTLINE. The large glyph is not drawn at all where the system gives its coverage instead
  (GetGlyphOutline, 17 levels). It is what the system draws text from up to some 200 to 400 pixels a
  letter, so each level comes out as one certain shade. Which shade that is, and whether it is so
  for this font at this size on this system, is not taken for granted: a glyph with a level that
  has not been met yet is drawn as well, and the two are compared pixel by pixel. One pixel that
  does not fit, and the font at this size is drawn from then on (TGlyphFont.ByText).
  Some glyphs are drawn whatever the font. The system cuts the place, width and height it tells of an
  outline to the box that the font gives as large enough for all its glyphs, and then hands out the
  data of the whole glyph: read by the cut numbers, that is another picture. OutlineOf knows such an
  outline by the size of its data and by its left edge.

  THE TEXT. What cannot be had as an outline is drawn with ExtTextOut on one kept bitmap. Only what
  a glyph may have touched is cleared after it.

  Main thread only. On every other widgetset the unit is empty. }

interface

{$IFDEF LCLWin32}
{ The coverage, 0..255, of the icon AText in the font AFamily, centred in a square of ASizePx,
  row by row into AMask: what BGRA's TextOut with fqFineAntialiasing gives as alpha for an opaque
  colour. False, and nothing written, for everything else than one character of the private use
  area that the font has, and for sizes this is not made for. }
function TyWin32GlyphMask(const AFamily, AText: string; ASizePx: Integer; AMask: PByte): Boolean;

{ The fonts of the process are others than before, or will be: what is kept of them goes, and none of
  their files is in use for it. }
procedure TyWin32DropGlyphFonts;

{ What tells the font the system has for AFamily now from every other font (#687): the table of
  contents of its file, which has the length and a checksum of each part, and the part with its date
  and the checksum of it all, for the tools that get the others wrong. '' for a font without them. }
function TyWin32GlyphFontIdentity(const AFamily: string; ASizePx: Integer): string;

{ FOR THE TESTS }
type
  TTyWin32GlyphWay = (gwOutline, gwText, gwBgra);
var
  { gwText: draw every glyph large; gwBgra: leave them all to BGRA, as before #684. }
  TyWin32GlyphWay: TTyWin32GlyphWay = gwOutline;
  TyWin32GlyphOutlines: Integer = 0;     { masks made from an outline alone }
  TyWin32GlyphTexts: Integer = 0;        { glyphs drawn large, to compare or for good }
  TyWin32GlyphIdentitiesAsked: Integer = 0;
  TyWin32GlyphObjectsMade: Integer = 0;  { device contexts, bitmaps and fonts made for it }
function TyWin32GlyphFontsKept: Integer;
{$ENDIF}

implementation

{$IFDEF LCLWin32}
uses
  Windows, SysUtils, Math, Graphics, BGRABitmapTypes, BGRAText, tyControls.Win32WS;

const
  cScale = FontAntialiasingLevel;      { how many times larger BGRA draws }
  cSizeMin = 8;       { below, BGRA scales down with another filter }
  cSizeMax = 128;     { above, a picture is no list's icon, and the kept bitmap would be large }
  cFontsMax = 8;
  cLevelFull = 16;    { GGO_GRAY4_BITMAP: 0..16 }
  cUnknown = $10000;  { a level whose shade has not been seen: any sum with one in it shows it }

  GGO_GRAY4_BITMAP = 5;
  GGO_GLYPH_INDEX = $0080;
  ETO_GLYPH_INDEX = $0010;
  GGI_MARK_NONEXISTING_GLYPHS = 1;

type
  TShades = array[Byte] of LongWord;

  { A family at a size: its font at cScale times that size, and what has been learnt about it. }
  TGlyphFont = class
    Family: string;
    SizePx: Integer;
    Font: TFont;
    LineHeight, Ascent: Integer;   { in large pixels }
    BoxLeft: Integer;          { where the font's box for all its glyphs begins }
    Bytes: DWORD;              { enough for the outlines met so far }
    ByText: Boolean;           { the outline is not what the system draws }
    Shade: TShades;
    destructor Destroy; override;
  end;

  TOutline = record
    Metrics: GLYPHMETRICS;
    Stride: Integer;
  end;

  { Where the glyph stands in the square, as BGRA's TextOut works it out: the square's part that
    the text's box covers, and the pen's place in the large picture of that part. }
  TPlace = record
    Left, Top, Width, Height: Integer;   { in the square }
    PenX, PenY: Integer;                 { large pixels }
  end;

function GetGlyphOutlineW(DC: HDC; Ch, Format: UINT; out Metrics: GLYPHMETRICS; Size: DWORD;
  Buffer: Pointer; const Matrix: MAT2): DWORD; stdcall; external 'gdi32';
function GetGlyphIndicesW(DC: HDC; Str: PWideChar; Count: Integer; Glyphs: PWord;
  Flags: DWORD): DWORD; stdcall; external 'gdi32';
function GetTextExtentPointI(DC: HDC; Glyphs: PWord; Count: Integer; var Size: Windows.SIZE): BOOL;
  stdcall; external 'gdi32';
function GetFontData(DC: HDC; Table, Offset: DWORD; Buffer: Pointer; Size: DWORD): DWORD; stdcall;
  external 'gdi32';

var
  GFonts: array[0..cFontsMax - 1] of TGlyphFont;   { the one used last first }
  GFontCount: Integer = 0;
  GDc: HDC = 0;
  GBitmap: HBITMAP = 0;       { black, but while a glyph is drawn }
  GBits: PLongWord = nil;
  GSide: Integer = 0;
  GOutline: array of Byte;    { the outline at hand }
  GDrawn: array of Byte;      { the glyph at hand as drawn, without gaps between its rows }

destructor TGlyphFont.Destroy;
begin
  Font.Free;
  inherited Destroy;
end;

function TyWin32GlyphFontsKept: Integer;
begin
  Result := GFontCount;
end;

procedure TyWin32DropGlyphFonts;
var
  i: Integer;
  tm: TEXTMETRICW;
begin
  if GFontCount = 0 then Exit;
  for i := 0 to GFontCount - 1 do FreeAndNil(GFonts[i]);
  GFontCount := 0;
  { The context has the stock font by now, but works with the last one until it is asked about its
    font again. So long Windows keeps the file of that one open: a program that has unloaded it
    could not delete it. Not after every icon: finding the font again would cost each a third more. }
  GetTextMetricsW(GDc, @tm);
end;

function NewGlyphFont(const AFamily: string; ASizePx: Integer): TGlyphFont;
var
  i: Integer;
begin
  Result := TGlyphFont.Create;
  Result.Family := AFamily;
  Result.SizePx := ASizePx;
  Result.Bytes := (ASizePx * cScale + 4) * ASizePx * cScale;
  { the font BGRA's renderer asks LCL for }
  Result.Font := TFont.Create;
  Result.Font.Name := AFamily;
  Result.Font.Height := ASizePx * cScale * FontEmHeightSign;
  Result.Font.Quality := FontDefaultQuality;
  Result.Shade[0] := 0;
  for i := 1 to High(Result.Shade) do Result.Shade[i] := cUnknown;
  Inc(TyWin32GlyphObjectsMade);
end;

{ The numbers of the font that is selected into GDc. False when it has none: it is not one that is
  made of outlines. }
function ReadMetrics(AFont: TGlyphFont): Boolean;
var
  room: array[0..1023] of LongWord;    { the names of the font come after the record }
  m: OUTLINETEXTMETRICW absolute room;
begin
  Result := GetOutlineTextMetricsW(GDc, SizeOf(room), @m) <> 0;
  if not Result then Exit;
  AFont.LineHeight := m.otmTextMetrics.tmHeight;
  AFont.Ascent := m.otmTextMetrics.tmAscent;
  AFont.BoxLeft := m.otmrcFontBox.left;
end;

{ The font, selected into GDc. nil when the system gives none, or one without outlines. }
function UseFont(const AFamily: string; ASizePx: Integer): TGlyphFont;
var
  i, k: Integer;
begin
  Result := nil;
  if GDc = 0 then
  begin
    GDc := CreateCompatibleDC(0);
    if GDc = 0 then Exit;
    SetTextColor(GDc, $FFFFFF);
    SetBkMode(GDc, TRANSPARENT);
    Inc(TyWin32GlyphObjectsMade);
  end;
  i := 0;
  while (i < GFontCount) and ((GFonts[i].SizePx <> ASizePx) or (GFonts[i].Family <> AFamily)) do
    Inc(i);
  if i < GFontCount then
  begin
    Result := GFonts[i];
    if SelectObject(GDc, Result.Font.Reference.Handle) = 0 then Exit(nil);
  end
  else
  begin
    Result := NewGlyphFont(AFamily, ASizePx);
    if (SelectObject(GDc, Result.Font.Reference.Handle) = 0) or not ReadMetrics(Result) then
    begin
      SelectObject(GDc, GetStockObject(SYSTEM_FONT));
      FreeAndNil(Result);
      Exit;
    end;
    if GFontCount = cFontsMax then GFonts[cFontsMax - 1].Free else Inc(GFontCount);
    i := GFontCount - 1;
  end;
  for k := i downto 1 do GFonts[k] := GFonts[k - 1];
  GFonts[0] := Result;
end;

{ The kept bitmap, at least ASide square, selected into GDc. }
function NeedBitmap(ASide: Integer): Boolean;
var
  info: BITMAPINFO;
  bits: Pointer;
  bmp: HBITMAP;
begin
  if ASide <= GSide then Exit(True);
  FillChar(info, SizeOf(info), 0);
  info.bmiHeader.biSize := SizeOf(info.bmiHeader);
  info.bmiHeader.biWidth := ASide;
  info.bmiHeader.biHeight := -ASide;
  info.bmiHeader.biPlanes := 1;
  info.bmiHeader.biBitCount := 32;
  info.bmiHeader.biCompression := BI_RGB;
  bits := nil;
  bmp := CreateDIBSection(GDc, info, DIB_RGB_COLORS, bits, 0, 0);
  if (bmp = 0) or (bits = nil) then Exit(False);
  SelectObject(GDc, bmp);
  if GBitmap <> 0 then DeleteObject(GBitmap);
  GBitmap := bmp;
  GBits := bits;                 { the system hands a section out cleared }
  GSide := ASide;
  Inc(TyWin32GlyphObjectsMade);
  Result := True;
end;

{ False: the square does not show enough of the text for BGRA to scale it as this unit does. }
function PlaceOf(AFont: TGlyphFont; AAdvance: Integer; out APlace: TPlace): Boolean;
var
  w, h, x, y: Integer;
begin
  w := (AAdvance + cScale - 1) div cScale;
  h := (AFont.LineHeight + cScale - 1) div cScale;
  x := (AFont.SizePx - w) div 2;
  y := (AFont.SizePx - h) div 2;
  APlace.Left := Max(0, x);
  APlace.Top := Max(0, y);
  APlace.Width := Min(AFont.SizePx, x + w) - APlace.Left;
  APlace.Height := Min(AFont.SizePx, y + h) - APlace.Top;
  APlace.PenX := (x - APlace.Left) * cScale;
  APlace.PenY := (y - APlace.Top) * cScale;
  Result := (APlace.Width > 0) and (APlace.Height >= cSizeMin);
end;

{ The outline of a glyph into GOutline. False: there is none that can be used. }
function OutlineOf(AFont: TGlyphFont; AGlyph: Word; out AOutline: TOutline): Boolean;
const
  cAsItIs: MAT2 = (eM11: (fract: 0; value: 1); eM12: (fract: 0; value: 0);
    eM21: (fract: 0; value: 0); eM22: (fract: 0; value: 1));
var
  n: DWORD;
begin
  { The system takes its time over the size of the buffer, not of the glyph: it gets no more than
    the glyphs of this font have needed. }
  if DWORD(Length(GOutline)) < AFont.Bytes then SetLength(GOutline, AFont.Bytes);
  n := GetGlyphOutlineW(GDc, AGlyph, GGO_GRAY4_BITMAP or GGO_GLYPH_INDEX, AOutline.Metrics,
    AFont.Bytes, @GOutline[0], cAsItIs);
  if n = GDI_ERROR then
  begin                                { larger than the square of its size }
    n := GetGlyphOutlineW(GDc, AGlyph, GGO_GRAY4_BITMAP or GGO_GLYPH_INDEX, AOutline.Metrics,
      0, nil, cAsItIs);
    if (n = GDI_ERROR) or (n <= AFont.Bytes) or (n > 16 * AFont.Bytes) then Exit(False);
    AFont.Bytes := n;
    if DWORD(Length(GOutline)) < n then SetLength(GOutline, n);
    n := GetGlyphOutlineW(GDc, AGlyph, GGO_GRAY4_BITMAP or GGO_GLYPH_INDEX, AOutline.Metrics,
      n, @GOutline[0], cAsItIs);
  end;
  AOutline.Stride := (Integer(AOutline.Metrics.gmBlackBoxX) + 3) and not 3;
  { All of the glyph, or no use. Cut at any side, the metrics do not fit the data any more. But the
    data's rows are of whole fours: a few columns less may not show, and matter when they are missing
    on the left, because the data begins there. An outline cut on the left begins two or three
    pixels before the font's box.
    0 bytes: no ink, or none to be had this way. The text tells. }
  Result := (n <> GDI_ERROR) and (n > 0)
    and (n = DWORD(AOutline.Stride) * AOutline.Metrics.gmBlackBoxY)
    and (AOutline.Metrics.gmptGlyphOrigin.x >= AFont.BoxLeft - 1);
end;

{ Scales the levels in ABox -- AWidth by AHeight of them, their corner at AX, AY of the large
  picture -- down into the square and stretches them to 255, as BGRA does (DownSamplePutImage-
  Grayscale and what follows it in BGRAText). False, with nothing written, when a level's shade is
  not known. AFull is the level of solid ink. }
function ScaleDown(ABox: PByte; AStride, AWidth, AHeight, AX, AY: Integer; const APlace: TPlace;
  const AShade: TShades; AFull: Byte; ASizePx: Integer; AMask: PByte): Boolean;
var
  sums: array[0..cSizeMax - 1] of LongWord;
  small: array[0..cSizeMax * cSizeMax - 1] of Byte;
  y, x, yTo, xFrom, xTo, row, col, colFrom, colTo, k, most, v: Integer;
  p: PByte;
  s, solid: LongWord;
  out_: PByte;
begin
  FillChar(small, APlace.Width * APlace.Height, 0);
  FillChar(sums, SizeOf(sums), 0);
  solid := AFull * LongWord($01010101);
  most := 0;
  { the part of the box that is in the picture }
  xFrom := Max(0, -AX);
  xTo := Min(AWidth, APlace.Width * cScale - AX);
  y := Max(0, -AY);
  yTo := Min(AHeight, APlace.Height * cScale - AY);
  if (xFrom < xTo) and (y < yTo) then
  begin
    colFrom := (AX + xFrom) div cScale;
    colTo := (AX + xTo - 1) div cScale;
    while y < yTo do
    begin
      row := (AY + y) div cScale;
      p := ABox + PtrInt(y) * AStride + xFrom;
      x := AX + xFrom;
      for col := colFrom to colTo do
      begin
        k := Min((col + 1) * cScale, AX + xTo) - x;    { pixels of this row in this cell }
        Inc(x, k);
        if k = 6 then
        begin
          { mostly nothing or solid ink }
          s := PLongWord(p)^;
          if (s = 0) and (PWord(p + 4)^ = 0) then
          begin
            Inc(p, 6);
            Continue;
          end;
          if (s = solid) and (PWord(p + 4)^ = Word(solid)) then
          begin
            Inc(sums[col], 6 * AShade[AFull]);
            Inc(p, 6);
            Continue;
          end;
        end;
        s := 0;
        while k > 0 do
        begin
          Inc(s, AShade[p^]);
          Inc(p);
          Dec(k);
        end;
        Inc(sums[col], s);
      end;
      Inc(y);
      if (y = yTo) or ((AY + y) mod cScale = 0) then
      begin
        out_ := @small[row * APlace.Width];
        for col := colFrom to colTo do
        begin
          if sums[col] >= cUnknown then Exit(False);
          v := sums[col] div (cScale * cScale);
          out_[col] := v;
          if v > most then most := v;
          sums[col] := 0;
        end;
      end;
    end;
  end;
  if (most > 0) and (most < 255) then
    for k := 0 to APlace.Width * APlace.Height - 1 do small[k] := small[k] * 255 div most;
  FillChar(AMask^, ASizePx * ASizePx, 0);
  for y := 0 to APlace.Height - 1 do
    Move(small[y * APlace.Width], AMask[(APlace.Top + y) * ASizePx + APlace.Left], APlace.Width);
  Result := True;
end;

{ The glyph drawn large, one byte a pixel, into GDrawn. }
function DrawLarge(AGlyph: Word; const APlace: TPlace): Boolean;
var
  w, h, x, y: Integer;
  clip: Windows.RECT;
  p: PLongWord;
  q: PByte;
begin
  w := APlace.Width * cScale;
  h := APlace.Height * cScale;
  if not NeedBitmap(Max(w, h)) then Exit(False);
  clip.Left := 0;
  clip.Top := 0;
  clip.Right := w;
  clip.Bottom := h;
  Result := ExtTextOutW(GDc, APlace.PenX, APlace.PenY, ETO_GLYPH_INDEX or ETO_CLIPPED, @clip,
    PWideChar(@AGlyph), 1, nil);
  GdiFlush;
  Inc(TyWin32GlyphTexts);
  if Length(GDrawn) < w * h then SetLength(GDrawn, w * h);
  q := @GDrawn[0];
  for y := 0 to h - 1 do
  begin
    p := GBits + PtrInt(y) * GSide;
    for x := 0 to w - 1 do q[x] := (p[x] shr 8) and $FF;     { green, the channel BGRA reads }
    FillChar(p^, w * SizeOf(LongWord), 0);
    Inc(q, w);
  end;
end;

{ Compares the outline at hand with the glyph as it was drawn, and keeps the shades of the levels
  that were not known. False: the system draws something else. }
function Learn(AFont: TGlyphFont; const AOutline: TOutline; const APlace: TPlace): Boolean;
var
  w, x, y, bx, by: Integer;
  level: Byte;
  shade: LongWord;
  seen: TShades;
begin
  seen := AFont.Shade;
  w := APlace.Width * cScale;
  for y := 0 to APlace.Height * cScale - 1 do
    for x := 0 to w - 1 do
    begin
      bx := x - (APlace.PenX + AOutline.Metrics.gmptGlyphOrigin.x);
      by := y - (APlace.PenY + AFont.Ascent - AOutline.Metrics.gmptGlyphOrigin.y);
      level := 0;
      if (bx >= 0) and (by >= 0) and (bx < Integer(AOutline.Metrics.gmBlackBoxX))
         and (by < Integer(AOutline.Metrics.gmBlackBoxY)) then
        level := GOutline[by * AOutline.Stride + bx];
      shade := GDrawn[y * w + x];
      if seen[level] = cUnknown then seen[level] := shade
      else if seen[level] <> shade then Exit(False);
    end;
  { Every level a shade of its own, darker to lighter: a font whose text the system does not smooth
    may fit pixel by pixel in a plain glyph, with all levels on black and white. The lowest level
    may be black. }
  shade := 0;
  for level := 1 to cLevelFull do
    if seen[level] <> cUnknown then
    begin
      if (level > 1) and (seen[level] <= shade) then Exit(False);
      shade := seen[level];
    end;
  AFont.Shade := seen;
  Result := True;
end;

function MaskOf(AFont: TGlyphFont; AGlyph: Word; AMask: PByte): Boolean;
var
  line: TOutline;
  place: TPlace;
  size: Windows.SIZE;
  asDrawn: TShades;
  haveLine: Boolean;
  i: Integer;
begin
  Result := False;
  haveLine := (TyWin32GlyphWay = gwOutline) and not AFont.ByText and OutlineOf(AFont, AGlyph, line);
  if haveLine then size.cx := line.Metrics.gmCellIncX
  else if not GetTextExtentPointI(GDc, @AGlyph, 1, size) then Exit;
  if not PlaceOf(AFont, size.cx, place) then Exit;
  if haveLine and ScaleDown(@GOutline[0], line.Stride, line.Metrics.gmBlackBoxX,
      line.Metrics.gmBlackBoxY, place.PenX + line.Metrics.gmptGlyphOrigin.x,
      place.PenY + AFont.Ascent - line.Metrics.gmptGlyphOrigin.y,
      place, AFont.Shade, cLevelFull, AFont.SizePx, AMask) then
  begin
    Inc(TyWin32GlyphOutlines);
    Exit(True);
  end;
  if not DrawLarge(AGlyph, place) then Exit;
  if haveLine and not Learn(AFont, line, place) then AFont.ByText := True;
  for i := 0 to High(asDrawn) do asDrawn[i] := i;
  Result := ScaleDown(@GDrawn[0], place.Width * cScale, place.Width * cScale,
    place.Height * cScale, 0, 0, place, asDrawn, 255, AFont.SizePx, AMask);
end;

function TyWin32GlyphMask(const AFamily, AText: string; ASizePx: Integer; AMask: PByte): Boolean;
var
  fnt: TGlyphFont;
  ch: WideChar;
  glyph: Word;
begin
  Result := False;
  if (TyWin32GlyphWay = gwBgra) or not TyWin32GlyphsByIndex
     or (ASizePx < cSizeMin) or (ASizePx > cSizeMax)
     or not TyWin32IconChar(PChar(AText), Length(AText), ch)
     { the program has given BGRA another way to draw text (unit BGRATextFX) }
     or (BGRATextOutImproveReadabilityProc <> nil) then Exit;
  fnt := UseFont(AFamily, ASizePx);
  if fnt = nil then Exit;
  try
    if (GetGlyphIndicesW(GDc, @ch, 1, @glyph, GGI_MARK_NONEXISTING_GLYPHS) <> 1)
       or (glyph = $FFFF) then Exit;                  { another font has to help out }
    Result := MaskOf(fnt, glyph, AMask);
    if Result then Inc(TyWin32GlyphsAnswered);
  finally
    { a font that is still selected cannot be deleted }
    SelectObject(GDc, GetStockObject(SYSTEM_FONT));
  end;
end;

function TyWin32GlyphFontIdentity(const AFamily: string; ASizePx: Integer): string;
const
  cHead = $64616568;         { 'head' }
  cHeadBytes = 54;
var
  start: packed array[0..11] of Byte;
  n: DWORD;
begin
  Result := '';
  Inc(TyWin32GlyphIdentitiesAsked);
  if UseFont(AFamily, ASizePx) = nil then Exit;
  try
    { 12 bytes, the number of tables in the fifth and sixth of them, then 16 bytes a table }
    if GetFontData(GDc, 0, 0, @start, SizeOf(start)) <> SizeOf(start) then Exit;
    n := SizeOf(start) + 16 * (DWORD(start[4]) shl 8 or start[5]);
    if (n = SizeOf(start)) or (n > 4096) then Exit;
    SetLength(Result, n + cHeadBytes);
    if (GetFontData(GDc, 0, 0, @Result[1], n) <> n)
       or (GetFontData(GDc, cHead, 0, @Result[1 + n], cHeadBytes) <> cHeadBytes) then Result := '';
  finally
    SelectObject(GDc, GetStockObject(SYSTEM_FONT));
  end;
end;

finalization
  TyWin32DropGlyphFonts;
  if GDc <> 0 then DeleteDC(GDc);
  if GBitmap <> 0 then DeleteObject(GBitmap);
{$ENDIF}

end.
