unit test.iconfont;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Forms, fpcunit, testregistry, LazUTF8, BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.Controller, tyControls.IconFont;

type
  TIconFontTest = class(TTestCase)
  published
    procedure ParseBareHex;
    procedure ParsePrefixes;
    procedure ParseInvalid;
    procedure ParseOutOfRange;
    procedure ParseRejectsSurrogate;
    procedure MapAndLookup;
    procedure GlyphTextMatchesUtf8;
    procedure HasGlyphReflectsMap;
    procedure GlyphsFromText;
    { Slice 0 of the bundled-icon-font work: the capability seam. Every one of these covers a
      state the component previously had no way to report, or a change no consumer could see. }
    procedure AvailableIsTrueWithJustAFamily;
    procedure AvailableIsFalseAndLoadErrorNamesTheMissingFile;
    procedure LoadErrorClearsWhenTheFileIsCleared;
    procedure ChangeStampBumpsOnMapFamilyAndFile;
    procedure FaceStampMovesWithTheFontAlone;
    procedure ANameIsFoundAsTheListWouldFindIt;
    procedure ChangeHandlerFiresAndCanBeRemoved;
    procedure ChangeHandlersDropAFreedObject;
    procedure LookupIsCaseInsensitive;
    procedure FirstDuplicateWinsLikeValues;
    procedure UnparseableLineIsNotAGlyph;
    procedure ResolverSuppliesNamesNotInTheMap;
    procedure OwnMapBeatsTheResolver;
    procedure ResolverRegistrationIsIdempotentAndRemovable;
    { #627: a glyph is drawn by the system once, then from its mask. }
    procedure AMaskGivesThePixelsTheTextCallDraws;
    procedure TheSecondRenderDrawsNoText;
    procedure SizeFamilyAndGlyphAreEachTheirOwn;
    procedure WhatIsHandedOutIsTheCallersOwn;
    procedure AChangeOfTheFontsDropsTheMasks;
    procedure AChangeOfTheThemeDoesNot;
    procedure AThemesGlyphTokenComesFromTheMaskToo;
    procedure NothingToDrawIsAnEmptySquare;
    procedure TheMasksKeptAreLimited;
    procedure OffTheMainThreadItIsDrawn;
  end;

  { An object with a method to hand to AddHandlerOnChange, so the multicast list has something
    real to call and to forget. }
  TChangeSpy = class
  public
    Hits: Integer;
    procedure OnChanged(Sender: TObject);
  end;

implementation

var
  WidgetSetReady: Boolean = False;

{ see test.virtualimagelist.iconfont: without a widgetset a named font draws nothing }
procedure NeedWidgetSet;
begin
  if WidgetSetReady then Exit;
  Forms.Application.Initialize;
  WidgetSetReady := True;
end;

{ what RenderGlyph did before it kept anything }
function DrawnByText(const AFamily, AText: string; ASizePx: Integer; AColor: TTyColor): TBGRABitmap;
var
  sz: TSize;
begin
  Result := TBGRABitmap.Create(ASizePx, ASizePx, BGRAPixelTransparent);
  Result.FontName := AFamily;
  Result.FontHeight := ASizePx;
  Result.FontQuality := fqFineAntialiasing;
  Result.FontStyle := [];
  sz := Result.TextSize(AText);
  Result.TextOut((ASizePx - sz.cx) div 2, (ASizePx - sz.cy) div 2, AText, TyColorToBGRA(AColor));
end;

function Differ(A, B: TBGRABitmap): Integer;
var
  x, y: Integer;
begin
  Result := 0;
  if (A.Width <> B.Width) or (A.Height <> B.Height) then Exit(-1);
  for y := 0 to A.Height - 1 do
    for x := 0 to A.Width - 1 do
      if PLongWord(A.ScanLine[y] + x)^ <> PLongWord(B.ScanLine[y] + x)^ then Inc(Result);
end;

function NewFont(const AFamily: string = 'Arial'): TTyIconFont;
begin
  Result := TTyIconFont.Create(nil);
  Result.FontFamily := AFamily;
  Result.MapGlyph('w', Ord('W'));
  Result.MapGlyph('g', Ord('g'));
end;

procedure TIconFontTest.AMaskGivesThePixelsTheTextCallDraws;
const
  cSizes: array[0..4] of Integer = (12, 16, 24, 32, 57);
  cColours: array[0..4] of TTyColor = ($FF000000, $FF2060C0, $80FFFFFF, $38C01020, $01123456);
var
  f: TTyIconFont;
  i, c, pass: Integer;
  want, got: TBGRABitmap;
begin
  NeedWidgetSet;
  f := NewFont;
  try
    for pass := 1 to 2 do
      for i := 0 to High(cSizes) do
        for c := 0 to High(cColours) do
        begin
          want := DrawnByText('Arial', 'g', cSizes[i], cColours[c]);
          got := f.RenderGlyph('g', cSizes[i], cColours[c]);
          try
            AssertEquals(Format('pass %d, %d px, colour %d: pixels that differ', [pass, cSizes[i], c]), 0,
              Differ(want, got));
          finally
            want.Free;
            got.Free;
          end;
        end;
  finally
    f.Free;
  end;
end;

procedure TIconFontTest.TheSecondRenderDrawsNoText;
var
  f: TTyIconFont;
  drawn: Integer;
begin
  NeedWidgetSet;
  TyInvalidateTextMeasureCache;
  f := NewFont;
  try
    drawn := TyGlyphsDrawn;
    f.RenderGlyph('w', 20, $FF000000).Free;
    AssertEquals('drawn', drawn + 1, TyGlyphsDrawn);
    f.RenderGlyph('w', 20, $FF000000).Free;
    f.RenderGlyph('w', 20, $FFFF0000).Free;      { the colour only fills the mask in }
    f.RenderCodepoint(Ord('W'), 20, $FF00FF00).Free;
    AssertEquals('and not again', drawn + 1, TyGlyphsDrawn);
  finally
    f.Free;
  end;
end;

procedure TIconFontTest.SizeFamilyAndGlyphAreEachTheirOwn;
var
  f, other: TTyIconFont;
  drawn: Integer;
  a, b: TBGRABitmap;
begin
  NeedWidgetSet;
  TyInvalidateTextMeasureCache;
  { two names of one length: the length alone does not tell them apart }
  f := NewFont('Verdana');
  other := NewFont('Georgia');
  try
    drawn := TyGlyphsDrawn;
    a := f.RenderGlyph('w', 20, $FF000000);
    f.RenderGlyph('w', 21, $FF000000).Free;
    f.RenderGlyph('g', 20, $FF000000).Free;
    f.RenderGlyph('w', 20, $80000000).Free;
    b := other.RenderGlyph('w', 20, $FF000000);
    try
      AssertEquals('five pictures', drawn + 5, TyGlyphsDrawn);
      AssertTrue('of two faces', Differ(a, b) > 0);
    finally
      a.Free;
      b.Free;
    end;
  finally
    f.Free;
    other.Free;
  end;
end;

procedure TIconFontTest.WhatIsHandedOutIsTheCallersOwn;
var
  f: TTyIconFont;
  a, b, want: TBGRABitmap;
begin
  NeedWidgetSet;
  f := NewFont;
  want := DrawnByText('Arial', 'W', 20, $FF000000);
  try
    a := f.RenderGlyph('w', 20, $FF000000);
    a.Fill(BGRAWhite);
    a.Free;
    a := f.RenderGlyph('w', 20, $FF000000);
    a.Fill(BGRAWhite);
    a.Free;
    b := f.RenderGlyph('w', 20, $FF000000);
    try
      AssertEquals('nobody else''s ink', 0, Differ(want, b));
    finally
      b.Free;
    end;
  finally
    want.Free;
    f.Free;
  end;
end;

procedure TIconFontTest.AChangeOfTheFontsDropsTheMasks;
var
  f: TTyIconFont;
  drawn: Integer;
begin
  { a file registered under the family makes the same letters another picture }
  NeedWidgetSet;
  f := NewFont;
  try
    f.RenderGlyph('w', 20, $FF000000).Free;
    drawn := TyGlyphsDrawn;
    TyInvalidateTextMeasureCache;
    f.RenderGlyph('w', 20, $FF000000).Free;
    AssertEquals('drawn again', drawn + 1, TyGlyphsDrawn);
  finally
    f.Free;
  end;
end;

procedure TIconFontTest.AChangeOfTheThemeDoesNot;
var
  f: TTyIconFont;
  c: TTyStyleController;
  drawn: Integer;
begin
  { a program sets a theme several times before its first form shows }
  NeedWidgetSet;
  f := NewFont;
  c := TTyStyleController.Create(nil);
  try
    f.RenderGlyph('w', 20, $FF000000).Free;
    drawn := TyGlyphsDrawn;
    c.StyleOverride := ':root { --accent: #ff0000; }';
    f.RenderGlyph('w', 20, $FF000000).Free;
    AssertEquals('the mask stands', drawn, TyGlyphsDrawn);
  finally
    c.Free;
    f.Free;
  end;
end;

procedure TIconFontTest.AThemesGlyphTokenComesFromTheMaskToo;
var
  a, want: TBGRABitmap;
  drawn: Integer;
begin
  NeedWidgetSet;
  a := TyRenderGlyphToken('"Arial" "\57"', 18, $FF000000);
  AssertTrue('the token parses', a <> nil);
  a.Free;
  drawn := TyGlyphsDrawn;
  a := TyRenderGlyphToken('"Arial" "\57"', 18, $FF0000FF);
  want := DrawnByText('Arial', 'W', 18, $FF0000FF);
  try
    AssertEquals('drawn', drawn, TyGlyphsDrawn);
    AssertEquals('pixels that differ', 0, Differ(want, a));
  finally
    a.Free;
    want.Free;
  end;
end;

procedure TIconFontTest.NothingToDrawIsAnEmptySquare;
var
  f: TTyIconFont;
  a: TBGRABitmap;
  drawn: Integer;
begin
  NeedWidgetSet;
  f := NewFont;
  try
    drawn := TyGlyphsDrawn;
    a := f.RenderGlyph('no such glyph', 20, $FF000000);
    AssertTrue('empty', a.Empty and (a.Width = 20) and (a.Height = 20));
    a.Free;
    a := f.RenderCodepoint(0, 0, $FF000000);
    AssertTrue('one pixel at least', a.Empty and (a.Width = 1) and (a.Height = 1));
    a.Free;
    AssertEquals('and no text call', drawn, TyGlyphsDrawn);
  finally
    f.Free;
  end;
end;

procedure TIconFontTest.TheMasksKeptAreLimited;
var
  f: TTyIconFont;
  i: Integer;
begin
  { 512 x 512 is a quarter of a megabyte: forty of them are over the limit }
  NeedWidgetSet;
  f := NewFont;
  try
    TyInvalidateTextMeasureCache;
    for i := 1 to 40 do f.RenderGlyph('w', 512 + i, $FF000000).Free;
    AssertTrue(Format('%d kept', [TyGlyphMasksKept]), (TyGlyphMasksKept > 0) and (TyGlyphMasksKept < 32));
  finally
    f.Free;
  end;
end;

type
  TGlyphThread = class(TThread)
  public
    Font: TTyIconFont;
    Got: TBGRABitmap;
    procedure Execute; override;
  end;

procedure TGlyphThread.Execute;
begin
  Got := Font.RenderGlyph('nothing', 9, $FF000000);
  Got.Free;
  Got := nil;
end;

procedure TIconFontTest.OffTheMainThreadItIsDrawn;
var
  t: TGlyphThread;
  kept: Integer;
begin
  { the kept masks are the main thread's: a thread leaves them alone }
  NeedWidgetSet;
  t := TGlyphThread.Create(True);
  t.Font := NewFont;
  try
    t.Font.MapGlyph('nothing', Ord(' '));
    t.Font.HasGlyph('nothing');
    kept := TyGlyphMasksKept;
    t.Start;
    t.WaitFor;
    AssertEquals('masks', kept, TyGlyphMasksKept);
    AssertTrue('it ran', (t.FatalException = nil) and (t.Got = nil));
  finally
    t.Font.Free;
    t.Free;
  end;
end;

procedure TIconFontTest.ParseBareHex;
begin
  AssertEquals('F0C7', $F0C7, TyParseCodepoint('F0C7'));
  AssertEquals('lower', $F0C7, TyParseCodepoint('f0c7'));
end;

procedure TIconFontTest.ParsePrefixes;
begin
  AssertEquals('0x', $F0C7, TyParseCodepoint('0xF0C7'));
  AssertEquals('$', $F0C7, TyParseCodepoint('$F0C7'));
  AssertEquals('U+', $F0C7, TyParseCodepoint('U+F0C7'));
  AssertEquals('spaces', $F0C7, TyParseCodepoint('  F0C7 '));
end;

procedure TIconFontTest.ParseInvalid;
begin
  AssertEquals('empty', 0, TyParseCodepoint(''));
  AssertEquals('garbage', 0, TyParseCodepoint('ZZZ'));
  AssertEquals('prefix only', 0, TyParseCodepoint('0x'));
end;

procedure TIconFontTest.ParseOutOfRange;
begin
  // Above the Unicode ceiling U+10FFFF.
  AssertEquals('too big', 0, TyParseCodepoint('110000'));
end;

procedure TIconFontTest.ParseRejectsSurrogate;
begin
  // Lone UTF-16 surrogates (U+D800..U+DFFF) are not valid scalar values.
  AssertEquals('low surrogate start', 0, TyParseCodepoint('D800'));
  AssertEquals('high surrogate end', 0, TyParseCodepoint('DFFF'));
  // Just outside the surrogate gap stays valid.
  AssertEquals('below gap', $D7FF, TyParseCodepoint('D7FF'));
  AssertEquals('above gap', $E000, TyParseCodepoint('E000'));
end;

procedure TIconFontTest.MapAndLookup;
var
  f: TTyIconFont;
begin
  f := TTyIconFont.Create(nil);
  try
    f.MapGlyph('save', $F0C7);
    AssertEquals('save', $F0C7, f.CodepointOf('save'));
    AssertEquals('unmapped', 0, f.CodepointOf('nope'));
    f.MapGlyph('save', $F1F8);   // re-map wins
    AssertEquals('remap', $F1F8, f.CodepointOf('save'));
  finally
    f.Free;
  end;
end;

procedure TIconFontTest.GlyphTextMatchesUtf8;
var
  f: TTyIconFont;
begin
  f := TTyIconFont.Create(nil);
  try
    f.MapGlyph('save', $F0C7);
    AssertEquals('utf8', UnicodeToUTF8($F0C7), f.GlyphText('save'));
    AssertEquals('unmapped empty', '', f.GlyphText('nope'));
  finally
    f.Free;
  end;
end;

procedure TIconFontTest.HasGlyphReflectsMap;
var
  f: TTyIconFont;
begin
  f := TTyIconFont.Create(nil);
  try
    f.MapGlyph('save', $F0C7);
    AssertTrue('has', f.HasGlyph('save'));
    AssertFalse('missing', f.HasGlyph('nope'));
  finally
    f.Free;
  end;
end;

procedure TIconFontTest.GlyphsFromText;
var
  f: TTyIconFont;
begin
  f := TTyIconFont.Create(nil);
  try
    f.Glyphs.Text := 'trash=F1F8' + LineEnding + 'gear=F013';
    AssertEquals('trash', $F1F8, f.CodepointOf('trash'));
    AssertEquals('gear', $F013, f.CodepointOf('gear'));
  finally
    f.Free;
  end;
end;

procedure TChangeSpy.OnChanged(Sender: TObject);
begin
  Inc(Hits);
end;

{ A resolver that knows exactly one name, for exactly one family. }
function TestResolver(const AFamily, AName: string; out ACodepoint: Cardinal): Boolean;
begin
  ACodepoint := 0;
  Result := (AFamily = 'TestIcons') and (AName = 'from-resolver');
  if Result then ACodepoint := $E123;
end;

procedure TIconFontTest.AvailableIsTrueWithJustAFamily;
var f: TTyIconFont;
begin
  f := TTyIconFont.Create(nil);
  try
    AssertFalse('no family yet -> nothing can render', f.Available);
    f.FontFamily := 'Segoe MDL2 Assets';
    AssertTrue('an OS-installed family needs no file', f.Available);
    AssertEquals('and nothing failed', '', f.LoadError);
  finally f.Free; end;
end;

procedure TIconFontTest.AvailableIsFalseAndLoadErrorNamesTheMissingFile;
var f: TTyIconFont;
begin
  f := TTyIconFont.Create(nil);
  try
    f.FontFamily := 'TestIcons';
    f.FontFile := 'Z:' + PathDelim + 'definitely-not-here' + PathDelim + 'icons.ttf';
    { THE point of this property. Before it existed the family stayed set, RenderGlyph passed
      its own guard, and the caller got a bitmap of tofu that looked exactly like an unmapped
      glyph name. }
    AssertFalse('a font file that did not load means nothing can render', f.Available);
    AssertTrue('and the reason names the file: ' + f.LoadError,
      Pos('icons.ttf', f.LoadError) > 0);
  finally f.Free; end;
end;

procedure TIconFontTest.LoadErrorClearsWhenTheFileIsCleared;
var f: TTyIconFont;
begin
  f := TTyIconFont.Create(nil);
  try
    f.FontFamily := 'TestIcons';
    f.FontFile := 'Z:' + PathDelim + 'nope.ttf';
    AssertTrue('failed', f.LoadError <> '');
    f.FontFile := '';
    AssertEquals('asking for no file is not an error', '', f.LoadError);
    AssertTrue('and the family alone is enough again', f.Available);
  finally f.Free; end;
end;

procedure TIconFontTest.FaceStampMovesWithTheFontAlone;
var
  f: TTyIconFont;
  was: Integer;
begin
  { #682: the map says which glyph a name is, the font what the glyph looks like. }
  f := TTyIconFont.Create(nil);
  try
    f.MapGlyph('a', $41);
    f.FontFamily := 'Arial';
    AssertEquals('the family', f.ChangeStamp, f.FaceStamp);
    was := f.FaceStamp;
    f.MapGlyph('a', $42);
    f.Glyphs.Add('b=43');
    f.ClearGlyphs;
    AssertEquals('the map is not the font', was, f.FaceStamp);
    AssertTrue('though it is a change', f.ChangeStamp > was);
    f.FontFile := 'no-such-file.ttf';
    AssertEquals('the file', f.ChangeStamp, f.FaceStamp);
    f.MapGlyph('a', $42);
    f.LoadFontFromMemory(nil, 0);
    AssertEquals('bytes', f.ChangeStamp, f.FaceStamp);
  finally
    f.Free;
  end;
end;

procedure TIconFontTest.ANameIsFoundAsTheListWouldFindIt;
const
  { ASCII with letters of both cases, signs, umlauts and their capitals, Cyrillic, CJK }
  Names: array[0..15] of string = ('save', 'Save', 'SAVE-as', 'save-as', 'save_as', 'a', 'B',
    'z9', '-x', #$C3#$A4'x', #$C3#$84'X', #$C3#$B6, #$D0#$B4#$D0#$B0, #$D0#$94#$D0#$90,
    #$E4#$BF#$9D#$E5#$AD#$98, 'zz');
var
  f: TTyIconFont;
  step, i, k: Integer;
  want: Cardinal;
begin
  { Whatever order the index is in: the first line with that name, but for the case of its
    letters, which is what TStringList.Values goes by. }
  RandSeed := 6821;
  f := TTyIconFont.Create(nil);
  try
    for step := 1 to 300 do
    begin
      if (f.Glyphs.Count > 0) and (Random(3) = 0) then
        f.Glyphs.Delete(Random(f.Glyphs.Count))
      else
        f.Glyphs.Insert(Random(f.Glyphs.Count + 1),
          Names[Random(Length(Names))] + '=' + IntToHex(64 + step, 4));
      for i := 0 to High(Names) do
      begin
        want := 0;
        for k := 0 to f.Glyphs.Count - 1 do
          if AnsiCompareText(f.Glyphs.Names[k], Names[i]) = 0 then
          begin
            want := TyParseCodepoint(f.Glyphs.ValueFromIndex[k]);
            Break;
          end;
        AssertEquals(Format('step %d: %s in %s', [step, Names[i], f.Glyphs.CommaText]),
          Int64(want), Int64(f.CodepointOf(Names[i])));
      end;
    end;
  finally
    f.Free;
  end;
end;

procedure TIconFontTest.ChangeStampBumpsOnMapFamilyAndFile;
var f: TTyIconFont; v0, v1, v2: Integer;
begin
  f := TTyIconFont.Create(nil);
  try
    v0 := f.ChangeStamp;
    f.MapGlyph('save', $F0C7);
    v1 := f.ChangeStamp;
    AssertTrue('the map changed', v1 > v0);
    f.FontFamily := 'TestIcons';
    v2 := f.ChangeStamp;
    AssertTrue('the family changed', v2 > v1);
    f.FontFile := 'Z:' + PathDelim + 'nope.ttf';
    AssertTrue('the file changed', f.ChangeStamp > v2);
  finally f.Free; end;
end;

procedure TIconFontTest.ChangeHandlerFiresAndCanBeRemoved;
var f: TTyIconFont; spy: TChangeSpy;
begin
  f := TTyIconFont.Create(nil);
  spy := TChangeSpy.Create;
  try
    f.AddHandlerOnChange(@spy.OnChanged);
    f.MapGlyph('save', $F0C7);
    AssertEquals('a map edit reaches the observer', 1, spy.Hits);
    f.FontFamily := 'TestIcons';
    AssertEquals('so does a family change', 2, spy.Hits);
    f.RemoveHandlerOnChange(@spy.OnChanged);
    f.MapGlyph('gear', $F013);
    AssertEquals('and removal really removes', 2, spy.Hits);
  finally spy.Free; f.Free; end;
end;

procedure TIconFontTest.ChangeHandlersDropAFreedObject;
var f: TTyIconFont; spy: TChangeSpy;
begin
  f := TTyIconFont.Create(nil);
  spy := TChangeSpy.Create;
  try
    f.AddHandlerOnChange(@spy.OnChanged);
    { What a control must do on the way out. Without it the next change calls a method on
      freed memory -- the reason LCL's own multicast lists carry this. }
    f.RemoveAllHandlersOfObject(spy);
    FreeAndNil(spy);
    f.MapGlyph('save', $F0C7);   { must not touch the dead observer }
    AssertTrue('survived a change after the observer was freed', f.ChangeStamp > 0);
  finally spy.Free; f.Free; end;
end;

procedure TIconFontTest.LookupIsCaseInsensitive;
var f: TTyIconFont;
begin
  f := TTyIconFont.Create(nil);
  try
    f.Glyphs.Text := 'Save=F0C7';
    AssertEquals('exact', $F0C7, f.CodepointOf('Save'));
    AssertEquals('lower', $F0C7, f.CodepointOf('save'));
    AssertEquals('upper', $F0C7, f.CodepointOf('SAVE'));
  finally f.Free; end;
end;

procedure TIconFontTest.FirstDuplicateWinsLikeValues;
var f: TTyIconFont;
begin
  f := TTyIconFont.Create(nil);
  try
    { The index has to answer what TStringList.Values would have answered, or swapping the
      lookup for a hash silently changes behaviour on a hand-edited map. }
    f.Glyphs.Text := 'save=F0C7' + LineEnding + 'save=E001';
    AssertEquals('first entry wins', $F0C7, f.CodepointOf('save'));
    AssertEquals('...which is what Values does', 'F0C7', f.Glyphs.Values['save']);
  finally f.Free; end;
end;

procedure TIconFontTest.UnparseableLineIsNotAGlyph;
var f: TTyIconFont;
begin
  f := TTyIconFont.Create(nil);
  try
    f.Glyphs.Text := 'save=nothex' + LineEnding + 'gear=F013';
    AssertEquals('a bad value is no glyph', 0, f.CodepointOf('save'));
    AssertFalse('and HasGlyph agrees', f.HasGlyph('save'));
    AssertEquals('its neighbour is unaffected', $F013, f.CodepointOf('gear'));
  finally f.Free; end;
end;

procedure TIconFontTest.ResolverSuppliesNamesNotInTheMap;
var f: TTyIconFont;
begin
  TyRegisterGlyphResolver(@TestResolver);
  f := TTyIconFont.Create(nil);
  try
    f.FontFamily := 'TestIcons';
    { Nothing in Glyphs at all -- this is the whole point of the seam. A bundled font unit
      registers one function and every name it knows resolves. }
    AssertEquals('resolved without a map entry', $E123, f.CodepointOf('from-resolver'));
    AssertTrue('HasGlyph sees it too', f.HasGlyph('from-resolver'));
    AssertEquals('a name nobody knows is still 0', 0, f.CodepointOf('no-such-glyph'));
    f.FontFamily := 'SomethingElse';
    AssertEquals('a resolver may decline by family', 0, f.CodepointOf('from-resolver'));
  finally
    f.Free;
    TyUnregisterGlyphResolver(@TestResolver);
  end;
end;

procedure TIconFontTest.OwnMapBeatsTheResolver;
var f: TTyIconFont;
begin
  TyRegisterGlyphResolver(@TestResolver);
  f := TTyIconFont.Create(nil);
  try
    f.FontFamily := 'TestIcons';
    f.MapGlyph('from-resolver', $E999);
    AssertEquals('the map on the component is authoritative', $E999,
      f.CodepointOf('from-resolver'));
  finally
    f.Free;
    TyUnregisterGlyphResolver(@TestResolver);
  end;
end;

procedure TIconFontTest.ResolverRegistrationIsIdempotentAndRemovable;
var n: Integer;
begin
  n := TyGlyphResolverCount;
  TyRegisterGlyphResolver(@TestResolver);
  AssertEquals('registered', n + 1, TyGlyphResolverCount);
  TyRegisterGlyphResolver(@TestResolver);
  AssertEquals('a second registration of the same function is a no-op', n + 1,
    TyGlyphResolverCount);
  TyUnregisterGlyphResolver(@TestResolver);
  AssertEquals('and one unregister is enough', n, TyGlyphResolverCount);
end;

initialization
  RegisterTest(TIconFontTest);
end.
