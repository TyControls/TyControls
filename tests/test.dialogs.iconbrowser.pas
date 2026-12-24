unit test.dialogs.iconbrowser;
{$mode objfpc}{$H+}

{ The icon browser.

  Construct-only, like every dialog test here: never Show, never ShowModal. That is not a
  limitation to work around, it is what keeps the assertions honest -- a form that was never
  shown never ran the LCL align engine, so anything asserted about Align/Anchors would be a
  fiction. Geometry goes through ContentRect arithmetic, which IS real on an unshown form.

  The font is hand-mapped rather than the bundled pack, deliberately: the browser must work for
  ANY TTyIconFont, and referencing tyControls.Icons.Lucide here would make these tests pass for
  a reason the product does not have.

  What is pinned that a screenshot cannot pin:
  - the filter is a SUBSTRING match, not a prefix. Icon names are hyphenated compounds
    ('arrow-down-left'), and prefix matching would answer nothing for the word a user actually
    types.
  - GlyphName round-trips in AND out, because that is the whole contract of the var-parameter
    entry point.
  - the grid's cell hit test, including the two places it must say "nothing": the trailing gap
    of a partly filled last row, and past the end of the list. }

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes, tyControls.Types, tyControls.Controller, tyControls.Dialogs, tyControls.Button, tyControls.IconFont,
  tyControls.ImageCollection, tyControls.Dialogs.IconBrowser;

type
  TIconBrowserTest = class(TTestCase)
  private
    FFont: TTyIconFont;
    function NewDialog: TTyIconBrowserForm;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TheDialogOffersOkAndCancel;
    procedure PickWithHandlerAddsAndStaysOpen;
    procedure PickRefreshesTheIndexBadgesAtOnce;
    procedure OkButtonSetsModalResult;
    procedure ClosingGivesCancel;
    procedure EveryGlyphOfTheFontIsListed;
    procedure TheFilterMatchesAnywhereInTheNameNotJustTheStart;
    procedure AnEmptyFilterRestoresEverything;
    procedure AFilterThatMatchesNothingLeavesAnEmptyGrid;
    procedure GlyphNameRoundTripsInAndOut;
    procedure SeedingAnUnknownNameSelectsNothing;
    procedure NoFontMeansAnEmptyGridNotACrash;
    procedure LayoutFillsTheContentRect;
    procedure LayoutReflowsWhenTheDialogGrows;
    procedure TheIndexShownIsTheListPositionNotTheGridPosition;
    procedure AGlyphTheListDoesNotHoldHasNoIndex;
    procedure WithoutAnIndexSourceThereIsNoIndexToShow;
    procedure TheComponentWrapperCarriesItsOwnState;
    procedure TheComponentDropsAFreedFont;
    procedure AnotherFontForTheSameNamesIsDrawn;
    { #687 }
    procedure ASelectedIconCostsNothingAtTheNextPaint;
    procedure TheSelectedIconIsInTheInkOfTheSelection;
  end;

implementation

type
  { LayoutContent is protected, and rightly so -- it is the form's own business. A same-unit
    descendant is the standard way to reach it for a test without widening the real API. }
  TBrowserAccess = class(TTyIconBrowserForm);

const
  { Names chosen so 'arrow' appears at the START of some and in the MIDDLE of others -- that is
    the difference between a substring and a prefix filter, and it is the whole point. }
  TestNames: array[0..5] of string = (
    'arrow-down', 'arrow-up', 'circle-arrow-left', 'house', 'search', 'settings');

function TIconBrowserTest.NewDialog: TTyIconBrowserForm;
begin
  Result := TyBuildIconBrowserDialog('', FFont);
end;

procedure TIconBrowserTest.SetUp;
var i: Integer;
begin
  FFont := TTyIconFont.Create(nil);
  FFont.FontFamily := 'Arial';
  for i := Low(TestNames) to High(TestNames) do
    FFont.MapGlyph(TestNames[i], $E000 + i);
end;

procedure TIconBrowserTest.TearDown;
begin
  FFont.Free;
end;

procedure TIconBrowserTest.TheDialogOffersOkAndCancel;
var d: TTyIconBrowserForm;
begin
  d := NewDialog;
  try
    AssertEquals('two buttons', 2, TyDialogButtonCount(d));
    AssertEquals('OK first', Ord(mrOK), Ord(TyDialogButton(d, 0).ModalResult));
    AssertEquals('then Cancel', Ord(mrCancel), Ord(TyDialogButton(d, 1).ModalResult));
  finally d.Free; end;
end;

type
  TPickCapture = class
  public
    Count: Integer;
    Last: string;
    Target: TTyVirtualImageList;   // when set, Handle adds the pick to its Names
    procedure Handle(Sender: TObject; const AName: string);
  end;

procedure TPickCapture.Handle(Sender: TObject; const AName: string);
begin
  Inc(Count);
  Last := AName;
  if (Target <> nil) and (Target.Names.IndexOf(AName) < 0) then
    Target.Names.Add(AName);
end;

procedure TIconBrowserTest.PickWithHandlerAddsAndStaysOpen;
// The design-time Names editor's multi-add (QQ-group report): with OnPickName assigned, a
// pick hands the name over and the dialog STAYS OPEN -- ten icons cost one browse, not
// ten. Without the handler a pick closes with mrOK, the runtime Execute contract.
var
  d: TTyIconBrowserForm;
  cap: TPickCapture;
begin
  cap := TPickCapture.Create;
  d := NewDialog;
  try
    d.SelectGlyph(d.GlyphNameAt(0));
    d.OnPickName := @cap.Handle;
    d.PickSelected;
    AssertEquals('the handler received the pick', 1, cap.Count);
    AssertEquals('with the selected name', d.GlyphNameAt(0), cap.Last);
    AssertEquals('and the dialog stayed open', Ord(mrNone), Ord(d.ModalResult));

    d.SelectGlyph(d.GlyphNameAt(1));
    d.PickSelected;
    AssertEquals('second pick, same window', 2, cap.Count);
    AssertEquals('still open', Ord(mrNone), Ord(d.ModalResult));

    d.OnPickName := nil;
    d.PickSelected;
    AssertEquals('without a handler the pick closes with OK', Ord(mrOK), Ord(d.ModalResult));
  finally
    d.Free;
    cap.Free;
  end;
end;

procedure TIconBrowserTest.PickRefreshesTheIndexBadgesAtOnce;
// Real-machine report: the pick added the name but the cell's ImageIndex badge did not
// appear -- the grid's badge data is a SNAPSHOT taken when the dialog was built, so a
// live addition never reached it and the user could not tell the pick worked. After the
// handler runs, PickSelected must re-snapshot from the live list.
var
  d: TTyIconBrowserForm;
  cap: TPickCapture;
  lst: TTyVirtualImageList;
begin
  cap := TPickCapture.Create;
  lst := TTyVirtualImageList.Create(nil);
  d := nil;
  try
    lst.IconFont := FFont;
    cap.Target := lst;
    d := TyBuildIconBrowserDialogFor('', FFont, lst);
    d.OnPickName := @cap.Handle;
    d.SelectGlyph(d.GlyphNameAt(0));
    AssertEquals('fixture: no badge before the pick', -1, d.SelectedImageIndex);

    d.PickSelected;
    AssertEquals('the handler put the name into the list', 1, lst.Names.Count);
    AssertEquals('and the badge data sees it at once', 0, d.SelectedImageIndex);
  finally
    d.Free;
    lst.Free;
    cap.Free;
  end;
end;

procedure TIconBrowserTest.OkButtonSetsModalResult;
var d: TTyIconBrowserForm;
begin
  d := NewDialog;
  try
    TyDialogButton(d, 0).Click;
    AssertEquals('OK closed with mrOK', Ord(mrOK), Ord(d.ModalResult));
  finally d.Free; end;
end;

procedure TIconBrowserTest.ClosingGivesCancel;
var d: TTyIconBrowserForm;
begin
  d := NewDialog;
  try
    d.CancelDialog;
    AssertEquals('dismissed = cancelled', Ord(mrCancel), Ord(d.ModalResult));
  finally d.Free; end;
end;

procedure TIconBrowserTest.EveryGlyphOfTheFontIsListed;
var d: TTyIconBrowserForm; i, found: Integer;
begin
  d := NewDialog;
  try
    AssertEquals('all six', Length(TestNames), d.GlyphCount);
    found := 0;
    for i := 0 to d.GlyphCount - 1 do
      if d.GlyphNameAt(i) <> '' then Inc(found);
    AssertEquals('every slot names something', d.GlyphCount, found);
  finally d.Free; end;
end;

procedure TIconBrowserTest.TheFilterMatchesAnywhereInTheNameNotJustTheStart;
var d: TTyIconBrowserForm; i: Integer; sawMiddle: Boolean;
begin
  d := NewDialog;
  try
    d.ApplyFilter('arrow');
    { arrow-down, arrow-up AND circle-arrow-left. A prefix match would find two. }
    AssertEquals('three names contain "arrow"', 3, d.GlyphCount);
    sawMiddle := False;
    for i := 0 to d.GlyphCount - 1 do
      if d.GlyphNameAt(i) = 'circle-arrow-left' then sawMiddle := True;
    AssertTrue('including the one where "arrow" is not at the start', sawMiddle);
    { Case-insensitive: a user types lower case regardless of how the pack spells things. }
    d.ApplyFilter('ARROW');
    AssertEquals('case does not matter', 3, d.GlyphCount);
  finally d.Free; end;
end;

procedure TIconBrowserTest.AnEmptyFilterRestoresEverything;
var d: TTyIconBrowserForm;
begin
  d := NewDialog;
  try
    d.ApplyFilter('house');
    AssertEquals('narrowed', 1, d.GlyphCount);
    d.ApplyFilter('   ');   { whitespace only is "no filter", not "match spaces" }
    AssertEquals('restored', Length(TestNames), d.GlyphCount);
  finally d.Free; end;
end;

procedure TIconBrowserTest.AFilterThatMatchesNothingLeavesAnEmptyGrid;
var d: TTyIconBrowserForm;
begin
  d := NewDialog;
  try
    d.ApplyFilter('no-such-icon-anywhere');
    AssertEquals('nothing shown', 0, d.GlyphCount);
    AssertEquals('and nothing selected', '', d.SelectedGlyphName);
  finally d.Free; end;
end;

procedure TIconBrowserTest.GlyphNameRoundTripsInAndOut;
var d: TTyIconBrowserForm;
begin
  d := NewDialog;
  try
    { The contract of the var-parameter entry point: seed in, read out. }
    d.GlyphName := 'search';
    AssertEquals('the seed was selected', 'search', d.GlyphName);
    d.SelectGlyph('settings');
    AssertEquals('and a later pick replaces it', 'settings', d.SelectedGlyphName);
  finally d.Free; end;
end;

procedure TIconBrowserTest.SeedingAnUnknownNameSelectsNothing;
var d: TTyIconBrowserForm;
begin
  d := NewDialog;
  try
    { A name the font does not have must not select an arbitrary neighbour -- the caller would
      get back a glyph it never asked for and never noticed changing. }
    d.GlyphName := 'not-in-this-font';
    AssertEquals('', d.SelectedGlyphName);
  finally d.Free; end;
end;

procedure TIconBrowserTest.NoFontMeansAnEmptyGridNotACrash;
var d: TTyIconBrowserForm;
begin
  d := TyBuildIconBrowserDialog('', nil);
  try
    AssertEquals('no font, no glyphs', 0, d.GlyphCount);
    AssertEquals('and nothing selected', '', d.SelectedGlyphName);
    d.ApplyFilter('anything');          { must not raise }
    AssertEquals('still nothing', 0, d.GlyphCount);
  finally d.Free; end;
end;

procedure TIconBrowserTest.LayoutFillsTheContentRect;
var d: TTyIconBrowserForm; r: TRect;
begin
  d := NewDialog;
  try
    TBrowserAccess(d).LayoutContent;
    r := d.ContentRect;
    { Asserted through ContentRect arithmetic, which is real on a form that was never shown --
      unlike anything that would need the align engine. }
    AssertTrue('the dialog has a content area', (r.Right > r.Left) and (r.Bottom > r.Top));
  finally d.Free; end;
end;

procedure TIconBrowserTest.LayoutReflowsWhenTheDialogGrows;
var d: TTyIconBrowserForm; before, after: Integer;
begin
  d := NewDialog;
  try
    TBrowserAccess(d).LayoutContent;
    before := d.ContentRect.Right - d.ContentRect.Left;
    d.ClientWidth := d.ClientWidth + 160;
    TBrowserAccess(d).LayoutContent;                       { Resize calls this for real }
    after := d.ContentRect.Right - d.ContentRect.Left;
    AssertTrue('the content area widened with the dialog', after > before);
  finally d.Free; end;
end;

procedure TIconBrowserTest.TheIndexShownIsTheListPositionNotTheGridPosition;
var
  d: TTyIconBrowserForm;
  lst: TTyVirtualImageList;
begin
  { THE property that makes the badge worth showing. A consumer writes ImageIndex, which counts
    positions in the LIST. The grid is filtered, so its own positions move as soon as anyone
    types in the search box -- showing those would be a number that is right until the user
    touches the keyboard. }
  lst := TTyVirtualImageList.Create(nil);
  d := nil;
  try
    lst.IconFont := FFont;
    lst.Names.Text := 'house' + LineEnding + 'search' + LineEnding + 'settings';
    d := TyBuildIconBrowserDialogFor('', FFont, lst);
    d.GlyphName := 'settings';
    AssertEquals('index 2 in the list', 2, d.SelectedImageIndex);

    { Now filter so 'settings' is the ONLY thing in the grid: grid position 0, list index 2. }
    d.ApplyFilter('settings');
    AssertEquals('only one cell', 1, d.GlyphCount);
    d.SelectGlyph('settings');
    AssertEquals('still the LIST index, not the grid position',
      2, d.SelectedImageIndex);
  finally
    d.Free;
    lst.Free;
  end;
end;

procedure TIconBrowserTest.AGlyphTheListDoesNotHoldHasNoIndex;
var
  d: TTyIconBrowserForm;
  lst: TTyVirtualImageList;
begin
  { Browsing a font from a list shows every glyph the FONT has, most of which the list does not
    hold. Those must show no number at all -- inventing one would hand the user an ImageIndex
    that points at a different icon. }
  lst := TTyVirtualImageList.Create(nil);
  d := nil;
  try
    lst.IconFont := FFont;
    lst.Names.Text := 'house';
    d := TyBuildIconBrowserDialogFor('', FFont, lst);
    d.GlyphName := 'house';
    AssertEquals('in the list', 0, d.SelectedImageIndex);
    d.SelectGlyph('search');
    AssertEquals('offered by the font, absent from the list', -1, d.SelectedImageIndex);
  finally
    d.Free;
    lst.Free;
  end;
end;

procedure TIconBrowserTest.WithoutAnIndexSourceThereIsNoIndexToShow;
var d: TTyIconBrowserForm;
begin
  { Opened on a plain font -- from a GlyphName property, say. A font has no indices, and the
    cell's position in the grid is not one. }
  d := NewDialog;
  try
    d.GlyphName := 'house';
    AssertEquals('house', d.SelectedGlyphName);
    AssertEquals('no list, no index', -1, d.SelectedImageIndex);
  finally d.Free; end;
end;

{ The dialog's grid by itself, on a form of its own: only a window that is there can be painted, and
  it is there outside the screen. The form owns it. }
function NewGrid(AFont: TTyCustomIconFont): TTyIconGrid;
var
  form: TForm;
  names: TStringList;
  i: Integer;
begin
  form := TForm.CreateNew(nil);
  form.Position := poDesigned;
  form.SetBounds(-6000, 0, 320, 220);
  Result := TTyIconGrid.Create(form);
  Result.Parent := form;
  Result.SetBounds(0, 0, 300, 200);
  Result.IconFont := AFont;
  names := TStringList.Create;
  try
    for i := Low(TestNames) to High(TestNames) do names.Add(TestNames[i]);
    Result.SetNames(names);
  finally
    names.Free;
  end;
  form.Show;
end;

function PaintedGrid(AGrid: TTyIconGrid): TBGRABitmap;
var bmp: Graphics.TBitmap;
begin
  bmp := Graphics.TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(AGrid.Width, AGrid.Height);
    AGrid.PaintTo(bmp.Canvas, 0, 0);
    Result := TBGRABitmap.Create(bmp);
  finally
    bmp.Free;
  end;
end;

function SamePicture(A, B: TBGRABitmap): Boolean;
var x, y: Integer; p, q: PBGRAPixel;
begin
  if (A.Width <> B.Width) or (A.Height <> B.Height) then Exit(False);
  for y := 0 to A.Height - 1 do
  begin
    p := A.ScanLine[y];
    q := B.ScanLine[y];
    for x := 1 to A.Width do
    begin
      if (p^.red <> q^.red) or (p^.green <> q^.green) or (p^.blue <> q^.blue) then Exit(False);
      Inc(p);
      Inc(q);
    end;
  end;
  Result := True;
end;

procedure TIconBrowserTest.AnotherFontForTheSameNamesIsDrawn;
var
  g, fresh: TTyIconGrid;
  other: TTyIconFont;
  i: Integer;
  want, got, first: TBGRABitmap;
begin
  { letters, which every system has }
  FFont.ClearGlyphs;
  other := TTyIconFont.Create(nil);
  other.FontFamily := 'Arial';
  for i := Low(TestNames) to High(TestNames) do
  begin
    FFont.MapGlyph(TestNames[i], Ord('M') + i);
    other.MapGlyph(TestNames[i], Ord('a') + i);
  end;
  got := nil;
  want := nil;
  fresh := nil;
  g := NewGrid(FFont);
  first := PaintedGrid(g);
  try
    g.IconFont := other;
    got := PaintedGrid(g);
    fresh := NewGrid(other);
    want := PaintedGrid(fresh);
    AssertFalse('two fonts, two pictures', SamePicture(first, want));
    AssertTrue('the icons of the second one', SamePicture(want, got));
  finally
    if fresh <> nil then fresh.Owner.Free;
    g.Owner.Free;
    first.Free;
    want.Free;
    got.Free;
    other.Free;
  end;
end;

procedure TIconBrowserTest.ASelectedIconCostsNothingAtTheNextPaint;
var g: TTyIconGrid; n: Integer;
begin
  g := NewGrid(FFont);
  try
    PaintedGrid(g).Free;
    AssertEquals('every icon once', Length(TestNames), g.GlyphsRendered);
    g.SelectedIndex := 2;
    PaintedGrid(g).Free;
    n := g.GlyphsRendered;
    AssertEquals('the selected one in its own ink', Length(TestNames) + 1, n);
    PaintedGrid(g).Free;
    PaintedGrid(g).Free;
    AssertEquals('and nothing after that', n, g.GlyphsRendered);
    g.SelectedIndex := 3;
    PaintedGrid(g).Free;
    AssertEquals('another one is one more', n + 1, g.GlyphsRendered);
    g.SelectedIndex := -1;
    PaintedGrid(g).Free;
    AssertEquals('none is none', n + 1, g.GlyphsRendered);
  finally g.Owner.Free; end;
end;

procedure TIconBrowserTest.TheSelectedIconIsInTheInkOfTheSelection;

  procedure Check(AGrid: TTyIconGrid; ANone: TBGRABitmap; AFont: TTyCustomIconFont;
    const AWhat: string);
  var fresh: TTyIconGrid; want, got: TBGRABitmap;
  begin
    want := nil;
    fresh := nil;
    got := PaintedGrid(AGrid);
    try
      fresh := NewGrid(AFont);
      fresh.CellSize := AGrid.CellSize;
      fresh.Font.PixelsPerInch := AGrid.Font.PixelsPerInch;
      fresh.Controller := AGrid.Controller;
      fresh.SelectedIndex := AGrid.SelectedIndex;
      want := PaintedGrid(fresh);
      AssertTrue(AWhat, SamePicture(want, got));
      AssertFalse(AWhat + ': a selection shows', SamePicture(ANone, got));
    finally
      if fresh <> nil then fresh.Owner.Free;
      want.Free;
      got.Free;
    end;
  end;

var
  g: TTyIconGrid;
  other: TTyIconFont;
  theme: TTyStyleController;
  i: Integer;
  none: TBGRABitmap;
begin
  { letters, which every system has: two pictures of nothing would be the same }
  FFont.ClearGlyphs;
  for i := Low(TestNames) to High(TestNames) do FFont.MapGlyph(TestNames[i], Ord('M') + i);
  other := TTyIconFont.Create(nil);
  theme := TTyStyleController.Create(nil);
  g := NewGrid(FFont);
  none := PaintedGrid(g);
  try
    { whatever was selected and painted before }
    for i := High(TestNames) downto 0 do
    begin
      g.SelectedIndex := i;
      Check(g, none, FFont, Format('icon %d', [i]));
    end;
    g.CellSize := g.CellSize + 6;
    Check(g, none, FFont, 'in larger cells');
    g.Font.PixelsPerInch := g.Font.PixelsPerInch * 3 div 2;
    Check(g, none, FFont, 'on another monitor');
    g.Controller := theme;
    Check(g, none, FFont, 'under a controller of its own');
    theme.StyleOverride := 'TyListItem:active { color: #20c040; }';
    Check(g, none, FFont, 'in another ink');
    other.FontFamily := 'Arial';
    for i := Low(TestNames) to High(TestNames) do other.MapGlyph(TestNames[i], Ord('a') + i);
    g.IconFont := other;
    Check(g, none, other, 'of another font');
  finally
    none.Free;
    g.Owner.Free;
    theme.Free;
    other.Free;
  end;
end;

procedure TIconBrowserTest.TheComponentWrapperCarriesItsOwnState;
var c: TTyIconBrowserDialog;
begin
  { Execute needs a window, so it is not called here. What IS assertable is that the wrapper
    holds the state Execute would seed and read back. }
  c := TTyIconBrowserDialog.Create(nil);
  try
    c.IconFont := FFont;
    c.GlyphName := 'house';
    c.Caption := 'Pick one';
    AssertTrue('font held', c.IconFont = FFont);
    AssertEquals('house', c.GlyphName);
    AssertEquals('Pick one', c.Caption);
  finally c.Free; end;
end;

procedure TIconBrowserTest.TheComponentDropsAFreedFont;
var c: TTyIconBrowserDialog; f: TTyIconFont;
begin
  f := TTyIconFont.Create(nil);
  c := TTyIconBrowserDialog.Create(nil);
  try
    c.IconFont := f;
    AssertTrue('held', c.IconFont = f);
    FreeAndNil(f);
    { Without the FreeNotification this is a dangling pointer Execute would hand to the form. }
    AssertTrue('the reference was nil-ed', c.IconFont = nil);
  finally
    c.Free;
    f.Free;
  end;
end;

initialization
  RegisterTest(TIconBrowserTest);

end.
