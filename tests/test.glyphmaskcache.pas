unit test.glyphmaskcache;
{$mode objfpc}{$H+}

{ The masks an icon font keeps of the icons that were drawn (#627), and what makes them go (#687):
  a font file that came or went, more icons than are kept, and nothing else. An icon that is drawn
  again costs time; one that is not and should have been is the wrong picture. }

interface

uses
  Classes, SysUtils, Forms, LazUTF8, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.IconFont, tyControls.Icons.Lucide,
  test.win32.glyphmask
  {$IFDEF LCLWin32}, tyControls.Win32Glyphs{$ENDIF};

type
  TGlyphMaskCacheTest = class(TTestCase)
  private
    FMasksMax, FBytesMax: Integer;
    { how many icons the system was asked for while these were rendered }
    function Drawn(AFont: TTyCustomIconFont; const ACodes: array of Cardinal; ASize: Integer): Integer;
    function DrawnIcons(AFirst, ACount, ASize: Integer): Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TwoThousandIconsAtThreeSizesStay;
    procedure WhenFullTheOneUsedLongestAgoGoes;
    procedure TheBytesAreCountedToo;
    procedure AVeryLargePicturePushesNothingOut;
    procedure AFullTextMemoLeavesTheIcons;
    procedure AFontThatHoldsNoFileChangesNothing;
    procedure SomebodyElsesChangeDropsAll;
  {$IFDEF LCLWin32}
    procedure AFontFileLeavesTheIconsOfOtherFamilies;
    procedure BytesInMemoryDoToo;
    procedure AFileAndSomebodyElsesChangeDropAll;
    procedure AFileAfterSomebodyElsesChangeLeavesThemAgain;
    procedure AnotherVersionOfAFamilyIsSeen;
    procedure AFamilyThatWasMissingIsSeen;
    procedure WhatTheFontHasNotGotIsAskedForAgain;
    procedure AFontWithoutAnIdentityIsDrawnAgain;
  {$ENDIF}
  end;

implementation

const
  cBlack = TTyColor($FF000000);

var
  WidgetSetReady: Boolean = False;

procedure TGlyphMaskCacheTest.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  FMasksMax := TyGlyphMasksMax;
  FBytesMax := TyGlyphMaskBytesMax;
  TyLucideFont;                        { registered now, not in the middle of a count }
  TyInvalidateTextMeasureCache;
  DrawnIcons(0, 1, 9);                 { and that change is dealt with }
end;

procedure TGlyphMaskCacheTest.TearDown;
begin
  TyGlyphMasksMax := FMasksMax;
  TyGlyphMaskBytesMax := FBytesMax;
  TyInvalidateTextMeasureCache;
end;

function TGlyphMaskCacheTest.Drawn(AFont: TTyCustomIconFont; const ACodes: array of Cardinal;
  ASize: Integer): Integer;
var
  i: Integer;
begin
  Result := TyGlyphsDrawn;
  for i := 0 to High(ACodes) do AFont.RenderCodepoint(ACodes[i], ASize, cBlack).Free;
  Result := TyGlyphsDrawn - Result;
end;

{ Lucide's icons by their place in the pack, those with a second name left out }
var
  Codes: array of Cardinal;

procedure NeedCodes;
var
  i, n: Integer;
  known: TStringList;
  code: Cardinal;
begin
  if Codes <> nil then Exit;
  SetLength(Codes, TyLucideGlyphCount);
  known := TStringList.Create;
  try
    known.Sorted := True;
    n := 0;
    for i := 0 to TyLucideGlyphCount - 1 do
    begin
      code := TyLucideFont.CodepointOf(TyLucideGlyphName(i));
      if known.IndexOf(IntToStr(code)) >= 0 then Continue;
      known.Add(IntToStr(code));
      Codes[n] := code;
      Inc(n);
    end;
    SetLength(Codes, n);
  finally
    known.Free;
  end;
end;

function TGlyphMaskCacheTest.DrawnIcons(AFirst, ACount, ASize: Integer): Integer;
begin
  NeedCodes;
  Result := Drawn(TyLucideFont, Copy(Codes, AFirst, ACount), ASize);
end;

procedure TGlyphMaskCacheTest.TwoThousandIconsAtThreeSizesStay;
var
  size: Integer;
begin
  NeedCodes;
  for size := 10 to 12 do AssertEquals('drawn', Length(Codes), DrawnIcons(0, MaxInt, size));
  for size := 10 to 12 do AssertEquals('and not again', 0, DrawnIcons(0, MaxInt, size));
  AssertTrue('nor at the sizes of a form at 150 %',
    TyLucideGlyphCount * (24 * 24 + 36 * 36 + 48 * 48) <= TyGlyphMaskBytesMax);
  AssertTrue('and there is an end to it', TyGlyphMaskBytesMax < 16 * 1024 * 1024);
end;

procedure TGlyphMaskCacheTest.WhenFullTheOneUsedLongestAgoGoes;
begin
  TyInvalidateTextMeasureCache;
  TyGlyphMasksMax := 10;
  AssertEquals('ten', 10, DrawnIcons(0, 10, 16));
  AssertEquals('the first is used once more', 0, DrawnIcons(0, 1, 16));
  AssertEquals('an eleventh', 1, DrawnIcons(10, 1, 16));
  AssertEquals('kept', 10, TyGlyphMasksKept);
  AssertEquals('the first stayed', 0, DrawnIcons(0, 1, 16));
  AssertEquals('and the third to the eleventh', 0, DrawnIcons(2, 9, 16));
  AssertEquals('the second made room', 1, DrawnIcons(1, 1, 16));
  AssertEquals('which pushed out the one used longest ago by then', 1, DrawnIcons(0, 1, 16));
  { and to the end of the row: every link is right }
  AssertEquals(10, DrawnIcons(20, 10, 16));
  AssertEquals(10, TyGlyphMasksKept);
  AssertEquals(0, DrawnIcons(20, 10, 16));
end;

procedure TGlyphMaskCacheTest.TheBytesAreCountedToo;
begin
  TyInvalidateTextMeasureCache;
  TyGlyphMaskBytesMax := 10 * 20 * 20;
  AssertEquals(10, DrawnIcons(0, 10, 20));
  AssertEquals('one of half the height and width', 1, DrawnIcons(0, 1, 10));
  AssertEquals('takes the place of one', 10, TyGlyphMasksKept);
  AssertEquals('three more fit beside it', 3, DrawnIcons(1, 3, 10));
  AssertEquals(13, TyGlyphMasksKept);
  AssertEquals('the other nine are there', 0, DrawnIcons(1, 9, 20));
  AssertEquals('the first is not', 1, DrawnIcons(0, 1, 20));
end;

procedure TGlyphMaskCacheTest.AVeryLargePicturePushesNothingOut;
var
  kept: Integer;
begin
  TyInvalidateTextMeasureCache;
  TyGlyphMaskBytesMax := 100 * 16 * 16;
  DrawnIcons(0, 50, 16);
  kept := TyGlyphMasksKept;
  AssertEquals(50, kept);
  AssertEquals('drawn', 1, DrawnIcons(0, 1, 100));
  AssertEquals('not kept', kept, TyGlyphMasksKept);
  AssertEquals('the others are', 0, DrawnIcons(0, 50, 16));
end;

procedure TGlyphMaskCacheTest.AFullTextMemoLeavesTheIcons;
var
  memo, i, w, h: Integer;
begin
  { a grid that measures some thousand different texts. There are three memos, and one that is full
    empties the others as well: each by itself }
  for memo := 1 to 3 do
  begin
    TyInvalidateTextMeasureCache;
    DrawnIcons(0, 20, 16);
    for i := 1 to 4200 do
      case memo of
        1: TyMeasureTextBlock(IntToStr(i), 'Arial', 9, 400, 96, 0, 0, w, h);
        2: TyMeasureRenderedTextWidth(IntToStr(i), 'Arial', 9, 400, 96);
        3: TyWrapTextToWidth(IntToStr(i), 'Arial', 9, 400, 96, 100);
      end;
    AssertEquals(Format('memo %d: drawn again', [memo]), 0, DrawnIcons(0, 20, 16));
  end;
end;

procedure TGlyphMaskCacheTest.AFontThatHoldsNoFileChangesNothing;
var
  f: TTyLucideIconFont;
  g: TTyIconFont;
  gen: Cardinal;
begin
  DrawnIcons(0, 20, 16);
  gen := TyFontsGeneration;
  f := TTyLucideIconFont.Create(nil);
  f.Free;
  g := TTyIconFont.Create(nil);
  g.FontFamily := 'Arial';
  g.Free;
  AssertEquals('no font came or went', gen, TyFontsGeneration);
  AssertEquals('drawn again', 0, DrawnIcons(0, 20, 16));
end;

procedure TGlyphMaskCacheTest.SomebodyElsesChangeDropsAll;
begin
  DrawnIcons(0, 20, 16);
  TyInvalidateTextMeasureCache;
  AssertEquals('drawn again', 20, DrawnIcons(0, 20, 16));
end;

{$IFDEF LCLWin32}
const
  cFace = 'tygm87';

type
  { What the maker of the second file did: made the icons smaller and left the checksums as they
    were, or put them right; or moved them, and changed nothing that says of the file as a whole
    that it is another one. }
  TNewVersion = (nvSmallerSloppy, nvSmaller, nvMoved);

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

procedure PutWord(var AData: RawByteString; APos: Integer; AValue: Word);
begin
  AData[APos] := Chr(Hi(AValue));
  AData[APos + 1] := Chr(Lo(AValue));
end;

{ Where the font file says what it says of the table AName, counted from 1. }
function EntryOf(const AData: RawByteString; const AName: string): Integer;
var
  i: Integer;
begin
  for i := 0 to Integer(BigEndian(AData, 5, 2)) - 1 do
    if Copy(AData, 13 + i * 16, 4) = AName then Exit(13 + i * 16);
  raise Exception.Create('no table ' + AName);
end;

procedure PutChecksumRight(var AData: RawByteString; const AName: string);
var
  entry, at, i: Integer;
  sum: LongWord;
begin
  entry := EntryOf(AData, AName);
  at := BigEndian(AData, entry + 8, 4) + 1;
  sum := 0;
  i := 0;
  while i < Integer(BigEndian(AData, entry + 12, 4)) do
  begin
    { the checksum of the whole file, in 'head', does not count }
    if (AName <> 'head') or (i <> 8) then
      sum := LongWord((QWord(sum) + BigEndian(AData, at + i, 4)) and $FFFFFFFF);
    Inc(i, 4);
  end;
  PutWord(AData, entry + 4, sum shr 16);
  PutWord(AData, entry + 6, sum and $FFFF);
end;

function NewVersion(const AData: RawByteString; AKind: TNewVersion): RawByteString;
var
  at, i: Integer;
begin
  Result := AData;
  UniqueString(Result);
  if AKind = nvMoved then
  begin
    at := BigEndian(Result, EntryOf(Result, 'hmtx') + 8, 4) + 1;
    for i := 0 to Integer(BigEndian(Result, EntryOf(Result, 'hmtx') + 12, 4)) div 4 - 1 do
      PutWord(Result, at + 4 * i + 2, (BigEndian(Result, at + 4 * i + 2, 2) + 80) and $FFFF);
    PutChecksumRight(Result, 'hmtx');
    Exit;
  end;
  { the units of an em: more of them, and the same outlines come out smaller }
  PutWord(Result, BigEndian(Result, EntryOf(Result, 'head') + 8, 4) + 1 + 18, 1500);
  if AKind = nvSmaller then PutChecksumRight(Result, 'head');
end;

function Loaded(const AData: RawByteString; const AFamily: string): TTyIconFont;
begin
  Result := TTyIconFont.Create(nil);
  Result.LoadFontFromMemory(@AData[1], Length(AData), AFamily);
  if not Result.Available then raise Exception.Create(Result.LoadError);
end;

function Differ(A, B: TBGRABitmap): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to A.NbPixels - 1 do
    if PCardinal(A.Data + i)^ <> PCardinal(B.Data + i)^ then Inc(Result);
end;

procedure TGlyphMaskCacheTest.AFontFileLeavesTheIconsOfOtherFamilies;
var
  f: TTyIconFont;
  fileName: string;
  data: RawByteString;
  s: TFileStream;
  mdl: TTyIconFont;
  asked: Integer;
begin
  data := RenamedLucide(cFace);
  fileName := GetTempDir(False) + 'tygm87-' + IntToStr(GetProcessID) + '.ttf';
  s := TFileStream.Create(fileName, fmCreate);
  try
    s.WriteBuffer(data[1], Length(data));
  finally
    s.Free;
  end;
  mdl := TTyIconFont.Create(nil);
  f := TTyIconFont.Create(nil);
  try
    mdl.FontFamily := 'Wingdings';
    DrawnIcons(0, 60, 16);
    Drawn(mdl, [$F04A, $F028, $F0E0], 16);
    f.FontFile := fileName;
    AssertTrue('registered: ' + f.LoadError, f.Available or (f.LoadError = ''));
    AssertEquals('the icons on the screen are drawn again', 0, DrawnIcons(0, 60, 16));
    AssertEquals('nor those of a third font', 0, Drawn(mdl, [$F04A, $F028, $F0E0], 16));
    asked := TyWin32GlyphIdentitiesAsked;
    DrawnIcons(0, 60, 16);
    AssertEquals('looked into once', asked, TyWin32GlyphIdentitiesAsked);
    f.FontFamily := cFace;
    AssertEquals('one of its own', 1, Drawn(f, [Codes[7]], 16));
    f.FontFile := '';
    AssertTrue('it is given back whole: nothing holds the file', DeleteFile(fileName));
    AssertEquals('and the others are there', 0, DrawnIcons(0, 60, 16));
  finally
    f.Free;
    mdl.Free;
    DeleteFile(fileName);
  end;
end;

procedure TGlyphMaskCacheTest.BytesInMemoryDoToo;
var
  f: TTyIconFont;
begin
  DrawnIcons(0, 60, 16);
  f := Loaded(RenamedLucide(cFace), cFace);
  try
    AssertEquals('drawn again', 0, DrawnIcons(0, 60, 16));
    AssertEquals('its own are drawn', 5, Drawn(f, [Codes[0], Codes[1], Codes[2], Codes[3], Codes[4]], 16));
    AssertEquals('once', 0, Drawn(f, [Codes[0], Codes[1], Codes[2], Codes[3], Codes[4]], 16));
  finally
    f.Free;
  end;
  AssertEquals('it is gone', 0, DrawnIcons(0, 60, 16));
end;

procedure TGlyphMaskCacheTest.AFileAndSomebodyElsesChangeDropAll;
var
  f: TTyIconFont;
begin
  { who else changed them has not said what }
  DrawnIcons(0, 20, 16);
  f := Loaded(RenamedLucide(cFace), cFace);
  try
    TyInvalidateTextMeasureCache;
    AssertEquals('drawn again', 20, DrawnIcons(0, 20, 16));
  finally
    f.Free;
  end;
end;

procedure TGlyphMaskCacheTest.AFileAfterSomebodyElsesChangeLeavesThemAgain;
var
  f: TTyIconFont;
begin
  DrawnIcons(0, 20, 16);
  TyInvalidateTextMeasureCache;
  DrawnIcons(0, 20, 16);
  f := Loaded(RenamedLucide(cFace), cFace);
  try
    AssertEquals('that one is dealt with', 0, DrawnIcons(0, 20, 16));
  finally
    f.Free;
  end;
end;

procedure TGlyphMaskCacheTest.AnotherVersionOfAFamilyIsSeen;
var
  one, two: RawByteString;
  f, source: TTyIconFont;
  a, b, want: TBGRABitmap;
  kind: TNewVersion;
begin
  { the program loads a new file of the icon font it has been using: the family is there before
    and after, and it is another font }
  NeedCodes;
  one := RenamedLucide(cFace);
  for kind := Low(TNewVersion) to High(TNewVersion) do
  begin
    two := NewVersion(one, kind);
    a := nil;
    b := nil;
    want := nil;
    f := TTyIconFont.Create(nil);
    source := Loaded(one, cFace);
    try
      f.FontFamily := cFace;
      a := f.RenderCodepoint(Codes[7], 24, cBlack);
      FreeAndNil(source);
      source := Loaded(two, cFace);
      b := f.RenderCodepoint(Codes[7], 24, cBlack);
      AssertTrue(Format('version %d: the icon of the first file', [Ord(kind)]), Differ(a, b) > 0);
      TyInvalidateTextMeasureCache;
      TyWin32GlyphWay := gwBgra;
      want := f.RenderCodepoint(Codes[7], 24, cBlack);
      AssertEquals('it is the second one''s', 0, Differ(want, b));
    finally
      TyWin32GlyphWay := gwOutline;
      source.Free;
      f.Free;
      a.Free;
      b.Free;
      want.Free;
    end;
  end;
end;

procedure TGlyphMaskCacheTest.AFamilyThatWasMissingIsSeen;
var
  f, source: TTyIconFont;
  before, there: TBGRABitmap;
begin
  { the family of a theme's icons, named before its file is loaded: what the system gave for it
    was another font }
  NeedCodes;
  source := nil;
  there := nil;
  f := TTyIconFont.Create(nil);
  f.FontFamily := cFace;
  before := f.RenderCodepoint(Codes[7], 24, cBlack);
  try
    source := Loaded(RenamedLucide(cFace), cFace);
    there := f.RenderCodepoint(Codes[7], 24, cBlack);
    AssertTrue('what stood in for it', Differ(before, there) > 0);
    FreeAndNil(source);
    AssertEquals('and is asked for again when it has gone', 1, Drawn(f, [Codes[7]], 24));
  finally
    source.Free;
    f.Free;
    before.Free;
    there.Free;
  end;
end;

procedure TGlyphMaskCacheTest.WhatTheFontHasNotGotIsAskedForAgain;
var
  f: TTyIconFont;
begin
  { the system may find such a glyph in the font that has just come }
  AssertEquals(1, Drawn(TyLucideFont, [$F8F0], 16));
  AssertEquals(0, Drawn(TyLucideFont, [$F8F0], 16));
  f := Loaded(RenamedLucide(cFace), cFace);
  try
    AssertEquals('drawn again', 1, Drawn(TyLucideFont, [$F8F0], 16));
  finally
    f.Free;
  end;
end;

procedure TGlyphMaskCacheTest.AFontWithoutAnIdentityIsDrawnAgain;
begin
  AssertEquals('a font that is no TrueType font', '',
    TyWin32GlyphFontIdentity('Terminal', 16));
  AssertTrue('the pack', Length(TyWin32GlyphFontIdentity(TyLucideFont.FontFamily, 16)) > 100);
  AssertTrue('the size does not matter', TyWin32GlyphFontIdentity(TyLucideFont.FontFamily, 16)
    = TyWin32GlyphFontIdentity(TyLucideFont.FontFamily, 48));
  AssertTrue('two fonts', TyWin32GlyphFontIdentity('Arial', 16)
    <> TyWin32GlyphFontIdentity('Wingdings', 16));
end;
{$ENDIF}

initialization
  RegisterTest(TGlyphMaskCacheTest);
end.
