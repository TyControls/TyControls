unit test.grid.tokens;

{ #197: every part of the table can be themed. Each test reads pixels: a token nobody draws by is
  the failure this guards against, and only the picture can tell. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Forms, Controls, Graphics, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes, LMessages,
  tyControls.Types, tyControls.Controller, tyControls.Columns, tyControls.Grid, tyControls.Grid.Layout,
  tyControls.ListView,
  tyControls.ListView.Layout, tyControls.TreeView, tyControls.Panel, tyControls.Painter,
  tyControls.StyleModel, tyControls.BuiltinThemes, test.devicescale.support;

type
  TGridTokensTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    FBmp: TBitmap;
    FRe: TBGRABitmap;
    procedure Theme(const ACss: string);
    function MakeGrid(AHeader: Boolean = True): TTyStringGrid;
    procedure Render(AGrid: TTyStringGrid);
    procedure RenderList(AList: TTyListView);
    function Px(X, Y: Integer): TBGRAPixel;
    function IsColor(X, Y: Integer; R, G, B: Byte): Boolean;
    function CountRow(Y, X0, X1: Integer; R, G, B: Byte): Integer;
    function CountCol(X, Y0, Y1: Integer; R, G, B: Byte): Integer;
    function CountBox(const ABox: TRect; R, G, B: Byte): Integer;
    function FirstColor(const ABox: TRect; R, G, B: Byte): TPoint;
    function Reddish(const ABox: TRect): Integer;
    procedure CheckScrollAgainstAFullRepaint(AGrid: TTyStringGrid; ADy: Integer; const AWhat: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    { the frame }
    procedure TestTheHeaderDoesNotCoverTheFrame;
    procedure TestTheHeaderKeepsToTheRoundedCorners;
    procedure TestARowFillDoesNotCoverTheFrame;
    procedure TestAnEmptyGridsFrameIsAPlainFrame;
    procedure TestAScrollKeepsTheBottomBorderAndCorners;
    procedure TestAListViewHeaderDoesNotCoverTheFrame;
    { grid lines }
    procedure TestAWidthOfZeroHidesOneDirection;
    procedure TestTheLinesHaveTheirOwnWidthAndColour;
    procedure TestALineCanBeDashed;
    procedure TestATranslucentLineBlendsAndLeavesNoHole;
    procedure TestTheHostsLineStyleBeatsASkinThatHidesThatDirection;
    procedure TestTheHostsLineWidthBeatsTheTheme;
    procedure TestLinesCanStopWithTheColumns;
    procedure TestOneGridTakesTheTokensInItsOverride;
    procedure TestAScrollWithDashedLinesMatchesAFullRepaint;
    { the header }
    procedure TestTheSeparatorHasWidthHeightColourAndStyle;
    procedure TestASeparatorOfZeroWidthIsGone;
    procedure TestTheRuleUnderTheHeader;
    procedure TestThePointerOverTheTableDoesNotLightEverySection;
    procedure TestTheSectionUnderThePointerLights;
    procedure TestASortedAndAFilteredSectionHaveTheirLook;
    procedure TestHeaderTextPadding;
    procedure TestOneGridsHeaderFromItsOverride;
    procedure TestABackgroundOfNoneInAnOverride;
    procedure TestRaisedSections;
    { the sort mark }
    procedure TestTheSortMarkCanBeHidden;
    procedure TestTheSortMarksColourAndShape;
    procedure TestTheUnsortedHint;
    procedure TestTheListViewHasTheSameMark;
    { rows and cells }
    procedure TestHoverCanLightARowAColumnOrNothing;
    procedure TestSelectedAndHovered;
    procedure TestASortedColumnsBody;
    procedure TestTheSelectionFrameIsOverTheGridLines;
    procedure TestTheFillHandleSize;
    procedure TestTheFocusRing;
    { bands }
    procedure TestTheFrozenEdge;
    procedure TestTheFrozenShadowOnlyOnceScrolled;
    procedure TestTheFootersRule;
    procedure TestTheCursorsRowNumber;
    { the theme engine }
    procedure TestAVarMayNameNoneOrAnotherVar;
    procedure TestAGridsOverrideIsNotParsedAgainOnEveryPaint;
    procedure TestOneGridsHeaderBorderColourFromItsOverride;
    procedure TestOneGridsSelectionFrameWidthFromItsOverride;
    procedure TestOneGridsHeaderFontFromItsOverride;
  end;

  { #742: a disabled grid is faded as a whole, by the theme's TyGrid:disabled. }
  TGridDisabledTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    FHost: TTyPanel;
    FGrid: TTyStringGrid;
    procedure DrawIcon(Sender: TObject; ACol, ARow: Integer; const ARect: TRect;
      APainter: TTyPainter; var AHandled: Boolean);
    { The grid through its own paint, on what its surface holds; Whole: after an Invalidate. }
    function Paint: TBGRABitmap;
    function Whole: TBGRABitmap;
    function Differ(A, B: TBGRABitmap): Integer;
    { AOff is AOn, every pixel of it, mixed with the ground behind the grid. }
    procedure CheckFaded(const AWhat: string; AOn, AOff: TBGRABitmap; AOpacity: Double);
    function GridOpacity: Double;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure InEveryThemeEveryPartIsFadedOnce;
    procedure TheSelectionLosesTheFullAccent;
    procedure ItsBoxesLoseTheAccent;
    procedure ADisabledParentCounts;
    procedure TurningItOffAndOnRepaintsEverything;
    procedure ScrollingItDoesNotFadeItAgain;
    procedure PaintingACellOfItDoesNotFadeItAgain;
    procedure AThemeDecidesHowMuch;
    procedure WhereTheThemeFadesNothingItsBoxesStillLookDisabled;
    procedure ATranslucentGroundIsFadedOnce;
    procedure WithoutAnyAreaItIsNoError;
  end;

implementation

type
  TGridAccess = class(TTyStringGrid)
  public
    procedure DoRender(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    procedure HoverAt(X, Y: Integer);
    procedure EnterControl;
    function Metrics: TTyGridMetrics;
    function ColLeft(ACol: Integer): Integer;
    procedure ScrollTo(AValue: Integer);
    procedure ScrollBy(ADy: Integer);
    procedure ForgetSurface;
    function FastFrames: Integer;
    function BoxRect(ACol, ARow: Integer): TRect;
    function Repaints: Integer;
    function Fresh: Boolean;
    function Waiting: Integer;
  end;

  TListAccess = class(TTyListView)
  public
    procedure DoRender(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
  end;

  TPanelAccess = class(TTyPanel)
  public
    procedure DoRender(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
  end;

procedure TGridAccess.DoRender(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  RenderTo(ACanvas, ARect, APPI);
end;

procedure TGridAccess.HoverAt(X, Y: Integer);
begin
  MouseMove([], X, Y);
end;

function TGridAccess.BoxRect(ACol, ARow: Integer): TRect;
begin
  Result := CheckBoxRect(ACol, ARow);
end;

function TGridAccess.Repaints: Integer;
begin
  Result := RealInvalidateCount;
end;

function TGridAccess.Fresh: Boolean;
begin
  Result := SurfaceFresh;
end;

function TGridAccess.Waiting: Integer;
begin
  Result := PendingCellPaints;
end;

procedure TGridAccess.EnterControl;
var
  msg: TLMessage;
begin
  msg := Default(TLMessage);
  msg.Msg := CM_MOUSEENTER;
  Dispatch(msg);
end;

function TGridAccess.Metrics: TTyGridMetrics;
begin
  Result := GridMetrics;
end;

function TGridAccess.ColLeft(ACol: Integer): Integer;
begin
  Result := ColumnLeftPx(ACol);
end;

procedure TGridAccess.ScrollTo(AValue: Integer);
begin
  ScrollY := AValue;
end;

procedure TGridAccess.ScrollBy(ADy: Integer);
begin
  ScrollVerticallyBy(ADy);
end;

procedure TGridAccess.ForgetSurface;
begin
  InvalidateSurface;
end;

function TGridAccess.FastFrames: Integer;
begin
  Result := FastScrollFrames;
end;

procedure TListAccess.DoRender(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  RenderTo(ACanvas, ARect, APPI);
end;

procedure TPanelAccess.DoRender(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  RenderTo(ACanvas, ARect, APPI);
end;

const
  BASE_THEME =
    'TyGrid { background: #FFFFFF; color: #000000; border-width: 0px; }' +
    'TyGridLine { background: #C0C0C0; }' +
    'TyGridHeader { background: #E0E0E0; color: #000000; }' +
    'TyGridHeaderSection { background: none; color: #000000; }';
  W = 400;
  H = 300;

procedure TGridTokensTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(-4000, -4000, 600, 500);
  FBmp := TBitmap.Create;
  FBmp.PixelFormat := pf32bit;
  FBmp.SetSize(W, H);
end;

procedure TGridTokensTest.TearDown;
begin
  FreeAndNil(FRe);
  FreeAndNil(FBmp);
  FreeAndNil(FForm);
  FreeAndNil(FCtl);
end;

procedure TGridTokensTest.Theme(const ACss: string);
begin
  FCtl.LoadThemeCss(BASE_THEME + ACss);
end;

function TGridTokensTest.MakeGrid(AHeader: Boolean): TTyStringGrid;
var
  i: Integer;
  c: TTyColumn;
begin
  Result := TGridAccess.Create(FForm);
  Result.Parent := FForm;
  Result.Controller := FCtl;
  Result.Font.PixelsPerInch := 96;
  Result.SetBounds(0, 0, W, H);
  for i := 0 to 3 do
  begin
    c := Result.Header.Columns.Add as TTyColumn;
    c.Width := 80;
  end;
  if not AHeader then
    Result.Header.Options := Result.Header.Options - [hoVisible];
  Result.Header.Height := 24;
  Result.DefaultRowHeight := 20;
  Result.RowCount := 6;
  { No selection frame or cursor fill to step around unless a test asks for them. }
  Result.ShowFocusCell := False;
  Result.SelectionMode := gsmRow;
end;

procedure TGridTokensTest.Render(AGrid: TTyStringGrid);
begin
  FBmp.Canvas.Brush.Color := clWhite;
  FBmp.Canvas.FillRect(Rect(0, 0, W, H));
  TGridAccess(AGrid).DoRender(FBmp.Canvas, Rect(0, 0, W, H), 96);
  FreeAndNil(FRe);
  FRe := TBGRABitmap.Create(FBmp);
end;

procedure TGridTokensTest.RenderList(AList: TTyListView);
begin
  FBmp.Canvas.Brush.Color := clWhite;
  FBmp.Canvas.FillRect(Rect(0, 0, W, H));
  TListAccess(AList).DoRender(FBmp.Canvas, Rect(0, 0, W, H), 96);
  FreeAndNil(FRe);
  FRe := TBGRABitmap.Create(FBmp);
end;

function TGridTokensTest.Px(X, Y: Integer): TBGRAPixel;
begin
  Result := FRe.GetPixel(X, Y);
end;

function TGridTokensTest.IsColor(X, Y: Integer; R, G, B: Byte): Boolean;
var
  c: TBGRAPixel;
begin
  c := Px(X, Y);
  Result := (c.red = R) and (c.green = G) and (c.blue = B);
end;

function TGridTokensTest.CountRow(Y, X0, X1: Integer; R, G, B: Byte): Integer;
var
  x: Integer;
begin
  Result := 0;
  for x := X0 to X1 do
    if IsColor(x, Y, R, G, B) then Inc(Result);
end;

function TGridTokensTest.CountCol(X, Y0, Y1: Integer; R, G, B: Byte): Integer;
var
  y: Integer;
begin
  Result := 0;
  for y := Y0 to Y1 do
    if IsColor(X, y, R, G, B) then Inc(Result);
end;

function TGridTokensTest.Reddish(const ABox: TRect): Integer;
var
  x, y: Integer;
  c: TBGRAPixel;
begin
  { A chevron is antialiased and drawn lighter than its ink: red against a grey band, not #FF0000. }
  Result := 0;
  for y := ABox.Top to ABox.Bottom - 1 do
    for x := ABox.Left to ABox.Right - 1 do
    begin
      c := Px(x, y);
      if c.red > c.green + 60 then Inc(Result);
    end;
end;

function TGridTokensTest.CountBox(const ABox: TRect; R, G, B: Byte): Integer;
var
  y: Integer;
begin
  Result := 0;
  for y := ABox.Top to ABox.Bottom - 1 do
    Inc(Result, CountRow(y, ABox.Left, ABox.Right - 1, R, G, B));
end;

function TGridTokensTest.FirstColor(const ABox: TRect; R, G, B: Byte): TPoint;
var
  x, y: Integer;
begin
  for x := ABox.Left to ABox.Right - 1 do
    for y := ABox.Top to ABox.Bottom - 1 do
      if IsColor(x, y, R, G, B) then Exit(Point(x, y));
  Result := Point(-1, -1);
end;

{ ---- the frame ---- }

procedure TGridTokensTest.TestTheHeaderDoesNotCoverTheFrame;
var
  g: TTyStringGrid;
begin
  Theme('TyGrid { border-width: 1px; border-color: #0000FF; }');
  g := MakeGrid;
  Render(g);
  { The band runs from y = 0 and went over the frame's top edge and the sides beside it. }
  AssertTrue('the top border is over the header', IsColor(150, 0, 0, 0, 255));
  AssertTrue('the left border is beside the header', IsColor(0, 12, 0, 0, 255));
  AssertTrue('and under it, the header', IsColor(150, 1, $E0, $E0, $E0));
end;

procedure TGridTokensTest.TestTheHeaderKeepsToTheRoundedCorners;
var
  g: TTyStringGrid;
begin
  Theme('TyGrid { border-width: 1px; border-color: #0000FF; border-radius: 8px; }' +
    'TyGridHeader { background: #FF0000; }');
  g := MakeGrid;
  Render(g);
  { Outside the arc the band's square corner showed. }
  AssertFalse('the corner pixel is not the band''s', IsColor(0, 0, 255, 0, 0));
  AssertFalse('nor the one inside it', IsColor(1, 1, 255, 0, 0));
  AssertTrue('the corner shows what lay under the control', Px(0, 0).red > 200);
  AssertTrue('and it does on the right', Px(W - 1, 0).green > 200);
  AssertTrue('inside the arc the band goes on', IsColor(4, 4, 255, 0, 0));
end;

procedure TGridTokensTest.TestARowFillDoesNotCoverTheFrame;
var
  g: TTyStringGrid;
  y: Integer;
begin
  Theme('TyGrid { border-width: 1px; border-color: #0000FF; }' +
    'TyGridCell:selected { background: #00FF00; }');
  g := MakeGrid;
  g.Row := 1;
  Render(g);
  y := 24 + 20 + 10;
  AssertTrue('precondition: the row is selected', IsColor(40, y, 0, 255, 0));
  AssertTrue('its fill stops at the left border', IsColor(0, y, 0, 0, 255));
end;

procedure TGridTokensTest.CheckScrollAgainstAFullRepaint(AGrid: TTyStringGrid; ADy: Integer; const AWhat: string);
var
  g: TGridAccess;
  moved: TBGRABitmap;
  x, y, diff, before: Integer;
  a, b: TBGRAPixel;
begin
  g := TGridAccess(AGrid);
  before := g.FastFrames;
  g.ScrollBy(ADy);
  Render(g);
  AssertTrue(AWhat + ': precondition: the scroll took the fast path', g.FastFrames > before);
  moved := TBGRABitmap.Create(FBmp);
  try
    g.ForgetSurface;
    Render(g);
    diff := 0;
    for y := 0 to H - 1 do
      for x := 0 to W - 1 do
      begin
        a := Px(x, y);
        b := moved.GetPixel(x, y);
        if (a.red <> b.red) or (a.green <> b.green) or (a.blue <> b.blue) then Inc(diff);
      end;
    AssertEquals(AWhat, 0, diff);
  finally
    moved.Free;
  end;
end;

procedure TGridTokensTest.TestAnEmptyGridsFrameIsAPlainFrame;
const
  RULE = '{ background: #F0F0F0; color: #000000; border-width: 2px; border-color: #0000FF; border-radius: 8px; padding: 0px; }';
var
  g: TTyStringGrid;
  pn: TPanelAccess;
  plain: TBGRABitmap;
  x, y, diff: Integer;
  a, b: TBGRAPixel;
begin
  { The frame goes under the content and back over it, and where the content did not touch it has
    to come out as if it had never been apart: the fill cut once, the border stroked once. }
  FCtl.LoadThemeCss('TyGrid ' + RULE + ' TyPanel ' + RULE);
  pn := TPanelAccess.Create(FForm);
  pn.Parent := FForm;
  pn.Controller := FCtl;
  pn.SetBounds(0, 0, W, H);
  FBmp.Canvas.Brush.Color := clWhite;
  FBmp.Canvas.FillRect(Rect(0, 0, W, H));
  pn.DoRender(FBmp.Canvas, Rect(0, 0, W, H), 96);
  plain := TBGRABitmap.Create(FBmp);
  try
    g := MakeGrid(False);
    g.GridLineStyle := glsNone;
    g.RowCount := 0;
    Render(g);
    diff := 0;
    for y := 0 to 11 do
      for x := 0 to 11 do
      begin
        a := Px(x, y);
        b := plain.GetPixel(x, y);
        if (Abs(a.red - b.red) > 1) or (Abs(a.green - b.green) > 1) or (Abs(a.blue - b.blue) > 1) then
          Inc(diff);
      end;
    AssertEquals('the top left corner, pixel for pixel', 0, diff);
    AssertTrue('and the corner is there to compare', plain.GetPixel(5, 1).blue > plain.GetPixel(5, 1).red);
  finally
    plain.Free;
  end;
end;

procedure TGridTokensTest.TestAScrollKeepsTheBottomBorderAndCorners;
var
  g: TTyStringGrid;
begin
  { No header and no H bar: the frame's top and bottom edges and all four corners lie across rows
    that scroll. Moved with the rest, the bottom border would stay behind as a line. }
  Theme('TyGrid { border-width: 2px; border-color: #0000FF; border-radius: 8px; }' +
    'TyGridCellAlt { background: #F0F0D0; }');
  g := MakeGrid(False);
  g.RowCount := 200;
  g.AlternateRows := True;
  Render(g);
  CheckScrollAgainstAFullRepaint(g, 7, 'down by less than a row');
  CheckScrollAgainstAFullRepaint(g, 45, 'down by a few rows');
  CheckScrollAgainstAFullRepaint(g, -13, 'up');
  { and with a header in the top band }
  g.Header.Options := g.Header.Options + [hoVisible];
  TGridAccess(g).ForgetSurface;
  Render(g);
  CheckScrollAgainstAFullRepaint(g, 9, 'with a header, down');
  CheckScrollAgainstAFullRepaint(g, -5, 'with a header, up');
end;

procedure TGridTokensTest.TestAListViewHeaderDoesNotCoverTheFrame;
var
  l: TTyListView;
  c: TTyColumn;
begin
  FCtl.LoadThemeCss('TyListView { background: #FFFFFF; border-width: 1px; border-color: #0000FF; border-radius: 8px; }' +
    'TyListViewHeader { background: #FF0000; color: #000000; }');
  l := TListAccess.Create(FForm);
  l.Parent := FForm;
  l.Controller := FCtl;
  l.SetBounds(0, 0, W, H);
  l.ViewStyle := lvsReport;
  c := l.Header.Columns.Add as TTyColumn;
  c.Width := 300;
  RenderList(l);
  AssertTrue('the top border is over the band', IsColor(150, 0, 0, 0, 255));
  AssertFalse('the band keeps to the rounded corner', IsColor(0, 0, 255, 0, 0));
  AssertTrue('inside the arc the band goes on', IsColor(150, 5, 255, 0, 0));
end;

{ ---- grid lines ---- }

procedure TGridTokensTest.TestAWidthOfZeroHidesOneDirection;
var
  g: TTyStringGrid;
begin
  Theme(':root { --grid-line-v-width: 0; }');
  g := MakeGrid(False);
  Render(g);
  AssertEquals('no vertical line in a row''s middle', 0, CountRow(10, 0, 330, $C0, $C0, $C0));
  AssertTrue('the horizontal lines stay', CountRow(19, 0, 100, $C0, $C0, $C0) > 90);
  Theme(':root { --grid-line-h-width: 0; }');
  Render(g);
  AssertEquals('no horizontal line', 0, CountRow(19, 2, 70, $C0, $C0, $C0));
  AssertTrue('the vertical lines stay', IsColor(79, 10, $C0, $C0, $C0));
end;

procedure TGridTokensTest.TestTheLinesHaveTheirOwnWidthAndColour;
var
  g: TTyStringGrid;
begin
  Theme(':root { --grid-line-h-width: 3px; --grid-line-h-color: #FF0000; --grid-line-v-color: #00FF00; }');
  g := MakeGrid(False);
  Render(g);
  AssertEquals('a horizontal line 3 thick, on its boundary', 3, CountCol(40, 17, 22, 255, 0, 0));
  AssertTrue('the vertical line has its own colour', IsColor(79, 10, 0, 255, 0));
end;

procedure TGridTokensTest.TestALineCanBeDashed;
var
  g: TTyStringGrid;
begin
  Theme(':root { --grid-line-h-style: 2px 3px; --grid-line-v-style: dotted; --grid-line-v-color: #00FF00; }');
  g := MakeGrid(False);
  Render(g);
  { 2 on, 3 off from x = 0: 40% of the row, a little over at the ends. }
  AssertEquals('a dashed line, 2 on 3 off', 20, CountRow(19, 0, 49, $C0, $C0, $C0));
  AssertTrue('on', IsColor(5, 19, $C0, $C0, $C0));
  AssertFalse('off', IsColor(7, 19, $C0, $C0, $C0));
  AssertEquals('a dotted line: every other pixel in a row of 20', 9, CountCol(79, 0, 18, 0, 255, 0) - 1);
end;

procedure TGridTokensTest.TestATranslucentLineBlendsAndLeavesNoHole;
var
  g: TTyStringGrid;
  c: TBGRAPixel;
begin
  Theme('TyGrid { background: #0000FF; } TyGridLine { background: rgba(255, 0, 0, 0.5); }');
  g := MakeGrid(False);
  Render(g);
  c := Px(40, 39);   { row 1's line: row 0 has the cursor, and its fill }
  AssertTrue(Format('the line lies over the grid''s blue: %d,%d,%d', [c.red, c.green, c.blue]),
    (c.red > 60) and (c.blue > 60));
  AssertTrue(Format('and did not write through to the white under the control: %d', [c.green]), c.green < 40);
end;

procedure TGridTokensTest.TestTheHostsLineStyleBeatsASkinThatHidesThatDirection;
var
  g: TTyStringGrid;
begin
  Theme(':root { --grid-line-v-width: 0; }');
  g := MakeGrid(False);
  g.GridLineStyle := glsVertical;
  Render(g);
  AssertTrue('asked for by the host, shown', IsColor(79, 10, $C0, $C0, $C0));
  AssertEquals('and the other direction is off', 0, CountRow(19, 2, 70, $C0, $C0, $C0));
  g.GridLineStyle := glsNone;
  Render(g);
  AssertFalse('none is none', IsColor(79, 10, $C0, $C0, $C0));
end;

procedure TGridTokensTest.TestTheHostsLineWidthBeatsTheTheme;
var
  g: TTyStringGrid;
begin
  Theme(':root { --grid-line-h-width: 3px; }');
  g := MakeGrid(False);
  g.GridLineWidth := 2;
  Render(g);
  AssertEquals('the property''s width', 2, CountCol(40, 16, 22, $C0, $C0, $C0));
end;

procedure TGridTokensTest.TestLinesCanStopWithTheColumns;
var
  g: TTyStringGrid;
begin
  Theme('');
  g := MakeGrid(False);
  Render(g);
  AssertTrue('by default a row''s line crosses the empty part', IsColor(360, 19, $C0, $C0, $C0));
  Theme(':root { --grid-line-extend: columns; }');
  Render(g);
  AssertFalse('stopped with the columns', IsColor(360, 19, $C0, $C0, $C0));
  AssertTrue('the columns keep theirs', IsColor(300, 19, $C0, $C0, $C0));
end;

procedure TGridTokensTest.TestOneGridTakesTheTokensInItsOverride;
var
  g: TTyStringGrid;
begin
  Theme('');
  g := MakeGrid(False);
  g.StyleOverride := '--grid-line-v-width: 0; --grid-line-color: #FF0000';
  Render(g);
  AssertFalse('no vertical line on this grid', IsColor(79, 10, 255, 0, 0));
  AssertTrue('its lines have its colour', IsColor(40, 19, 255, 0, 0));
end;

procedure TGridTokensTest.TestAScrollWithDashedLinesMatchesAFullRepaint;
var
  g: TTyStringGrid;
begin
  Theme(':root { --grid-line-v-style: dashed; --grid-line-h-style: dotted; }');
  g := MakeGrid(False);
  g.RowCount := 200;
  Render(g);
  CheckScrollAgainstAFullRepaint(g, 13, 'the pattern moves with its row');
  CheckScrollAgainstAFullRepaint(g, -7, 'and back');
end;

{ ---- the header ---- }

procedure TGridTokensTest.TestTheSeparatorHasWidthHeightColourAndStyle;
var
  g: TTyStringGrid;
begin
  Theme(':root { --grid-header-rule-width: 0; --grid-header-separator-width: 2px; --grid-header-separator-height: 50%; }' +
    'TyGridHeader { border-color: #FF0000; }');
  g := MakeGrid;
  Render(g);
  { The band is 24 high and the first column ends at 80. }
  AssertEquals('half the band''s height', 12, CountCol(79, 0, 23, 255, 0, 0));
  AssertTrue('centred', IsColor(79, 12, 255, 0, 0));
  AssertFalse('not at the top', IsColor(79, 2, 255, 0, 0));
  AssertEquals('two pixels wide', 2, CountRow(12, 76, 82, 255, 0, 0));
  g.StyleOverride := '--grid-header-separator-height: 10px; --grid-header-separator-width: 1px';
  Render(g);
  AssertEquals('or in pixels', 10, CountCol(79, 0, 23, 255, 0, 0));
  g.StyleOverride := '--grid-header-separator-width: 1px; --grid-header-separator-style: 1px 1px';
  Render(g);
  AssertEquals('and dotted: half of its 12', 6, CountCol(79, 0, 23, 255, 0, 0));
  g.StyleOverride := '--grid-header-separator-color: #00FF00';
  Render(g);
  AssertTrue('its own colour', CountCol(79, 0, 23, 0, 255, 0) > 0);
end;

procedure TGridTokensTest.TestASeparatorOfZeroWidthIsGone;
var
  g: TTyStringGrid;
begin
  Theme(':root { --grid-header-rule-width: 0; --grid-header-separator-width: 0; } TyGridHeader { border-color: #FF0000; }');
  g := MakeGrid;
  Render(g);
  AssertEquals('no separator', 0, CountCol(79, 0, 23, 255, 0, 0));
end;

procedure TGridTokensTest.TestTheRuleUnderTheHeader;
var
  g: TTyStringGrid;
begin
  Theme(':root { --grid-header-rule-width: 2px; --grid-header-rule-color: #FF0000; }');
  g := MakeGrid;
  Render(g);
  AssertEquals('two rows, the last of the band', 2, CountCol(40, 20, 26, 255, 0, 0));
  AssertTrue('at its foot', IsColor(40, 23, 255, 0, 0));
  AssertTrue('across the whole width', IsColor(370, 23, 255, 0, 0));
  g.StyleOverride := '--grid-header-rule-width: 0';
  Render(g);
  AssertEquals('none', 0, CountCol(40, 20, 26, 255, 0, 0));
end;

procedure TGridTokensTest.TestThePointerOverTheTableDoesNotLightEverySection;
var
  g: TGridAccess;
begin
  Theme('TyGridHeaderSection:hover { background: #FF0000; }');
  g := TGridAccess(MakeGrid);
  g.EnterControl;
  g.HoverAt(40, 100);   { in the body }
  Render(g);
  AssertTrue('the band keeps its colour', IsColor(40, 5, $E0, $E0, $E0));
end;

procedure TGridTokensTest.TestTheSectionUnderThePointerLights;
var
  g: TGridAccess;
begin
  Theme('TyGridHeaderSection:hover { background: #FF0000; } :root { --grid-header-rule-width: 0; }');
  g := TGridAccess(MakeGrid);
  g.Header.Options := g.Header.Options + [hoHotTrack];
  g.EnterControl;
  g.HoverAt(120, 10);   { the second section }
  Render(g);
  AssertTrue('the one under the pointer', IsColor(120, 5, 255, 0, 0));
  AssertTrue('not its neighbour', IsColor(40, 5, $E0, $E0, $E0));
end;

procedure TGridTokensTest.TestASortedAndAFilteredSectionHaveTheirLook;
var
  g: TTyStringGrid;
begin
  Theme('TyGridHeaderSorted { background: #FF0000; } TyGridHeaderFiltered { background: #00FF00; }');
  g := MakeGrid;
  Render(g);
  AssertTrue('nothing sorted yet', IsColor(120, 5, $E0, $E0, $E0));
  g.Header.SortColumn := 1;
  Render(g);
  AssertTrue('the sorted section', IsColor(100, 5, 255, 0, 0));
  AssertTrue('not the next', IsColor(200, 5, $E0, $E0, $E0));
end;

procedure TGridTokensTest.TestHeaderTextPadding;
var
  g: TTyStringGrid;
  a, b: TPoint;
begin
  Theme(':root { --grid-header-rule-width: 0; --grid-header-separator-width: 0; }');
  g := MakeGrid;
  TTyColumn(g.Header.Columns.Items[0]).Text := 'III';
  Render(g);
  a := FirstColor(Rect(0, 2, 40, 22), 0, 0, 0);
  g.StyleOverride := '--grid-header-padding-start: 16px';
  Render(g);
  b := FirstColor(Rect(0, 2, 40, 22), 0, 0, 0);
  AssertTrue('there is a caption', a.X >= 0);
  AssertEquals('it moves with the padding', a.X + 10, b.X);
end;

procedure TGridTokensTest.TestOneGridsHeaderFromItsOverride;
var
  g, other: TTyStringGrid;
begin
  Theme('');
  g := MakeGrid;
  other := MakeGrid;
  g.StyleOverride := '--grid-header-bg: #FF0000; --grid-header-color: #00FF00';
  TTyColumn(g.Header.Columns.Items[0]).Text := 'HHHH';
  Render(g);
  AssertTrue('this grid''s band', IsColor(200, 5, 255, 0, 0));
  AssertTrue('its caption''s ink', CountBox(Rect(0, 0, 60, 22), 0, 255, 0) > 0);
  Render(other);
  AssertTrue('the other grid keeps the theme''s', IsColor(200, 5, $E0, $E0, $E0));
end;

procedure TGridTokensTest.TestABackgroundOfNoneInAnOverride;
var
  g: TTyStringGrid;
begin
  Theme('');
  g := MakeGrid;
  g.StyleOverride := '--grid-header-bg: none';
  Render(g);
  AssertTrue('the band shows the grid''s own surface', IsColor(200, 5, 255, 255, 255));
end;

procedure TGridTokensTest.TestRaisedSections;
var
  g: TTyStringGrid;
begin
  Theme(':root { --grid-header-bevel: raised; --grid-header-bevel-light: #FF0000; --grid-header-bevel-dark: #00FF00;' +
    ' --grid-header-separator-width: 0; --grid-header-rule-width: 0; }');
  g := MakeGrid;
  Render(g);
  AssertTrue('the section''s top edge is light', IsColor(40, 0, 255, 0, 0));
  AssertTrue('its left edge', IsColor(0, 12, 255, 0, 0));
  AssertTrue('its bottom edge is dark', IsColor(40, 23, 0, 255, 0));
  AssertTrue('its right edge', IsColor(79, 12, 0, 255, 0));
end;

{ ---- the sort mark ---- }

procedure TGridTokensTest.TestTheSortMarkCanBeHidden;
var
  g: TTyStringGrid;
begin
  Theme(':root { --sort-glyph-color: #FF0000; --grid-header-rule-width: 0; }');
  g := MakeGrid;
  g.Header.SortColumn := 0;
  Render(g);
  AssertTrue('the mark', Reddish(Rect(60, 2, 78, 22)) > 0);
  g.StyleOverride := '--sort-glyph: none';
  Render(g);
  AssertEquals('none', 0, Reddish(Rect(60, 2, 78, 22)));
end;

procedure TGridTokensTest.TestTheSortMarksColourAndShape;
var
  g: TTyStringGrid;
  chevron, triangle: Integer;

  function Inked: Integer;
  begin
    Result := Reddish(Rect(60, 2, 78, 22));
  end;

begin
  Theme(':root { --sort-glyph-color: #FF0000; --grid-header-rule-width: 0; }');
  g := MakeGrid;
  g.Header.SortColumn := 0;
  Render(g);
  chevron := Inked;
  g.StyleOverride := '--sort-glyph: triangle';
  Render(g);
  triangle := Inked;
  AssertTrue(Format('a chevron is a line (%d), a triangle is solid (%d)', [chevron, triangle]),
    triangle > chevron);
  g.StyleOverride := '--sort-glyph: triangle; --sort-glyph-size: 16px';
  Render(g);
  AssertTrue('and the size is the token''s', Inked > triangle);
end;

procedure TGridTokensTest.TestTheUnsortedHint;
var
  g: TGridAccess;
begin
  Theme(':root { --sort-glyph-unsorted-color: #FF0000; --grid-header-rule-width: 0; --sort-glyph-color: #00FF00; }');
  g := TGridAccess(MakeGrid);
  Render(g);
  AssertEquals('none by default', 0, Reddish(Rect(60, 2, 78, 22)));
  g.StyleOverride := '--sort-glyph-unsorted: always; --sort-glyph: triangle';
  Render(g);
  AssertTrue('on a column that is not sorted', Reddish(Rect(60, 2, 78, 22)) > 0);
  g.StyleOverride := '--sort-glyph-unsorted: hover; --sort-glyph: triangle';
  Render(g);
  AssertEquals('hover, with the pointer elsewhere', 0, Reddish(Rect(60, 2, 78, 22)));
  g.EnterControl;
  g.HoverAt(40, 10);
  Render(g);
  AssertTrue('hover, with the pointer on the section', Reddish(Rect(60, 2, 78, 22)) > 0);
end;

procedure TGridTokensTest.TestTheListViewHasTheSameMark;
var
  l: TTyListView;
  c: TTyColumn;

  function Red: Integer;
  begin
    Result := Reddish(Rect(0, 0, 200, 24));
  end;

begin
  FCtl.LoadThemeCss('TyListView { background: #FFFFFF; border-width: 0px; }' +
    'TyListViewHeader { background: #E0E0E0; color: #000000; } :root { --sort-glyph-color: #FF0000; }');
  l := TListAccess.Create(FForm);
  l.Parent := FForm;
  l.Controller := FCtl;
  l.SetBounds(0, 0, W, H);
  l.ViewStyle := lvsReport;
  c := l.Header.Columns.Add as TTyColumn;
  c.Width := 200;
  l.Header.SortColumn := 0;
  l.SortColumn := 0;
  RenderList(l);
  AssertTrue('the family''s mark, in the family''s colour', Red > 0);
  l.StyleOverride := '--sort-glyph: none';
  RenderList(l);
  AssertEquals('and its switch', 0, Red);
end;

{ ---- rows and cells ---- }

procedure TGridTokensTest.TestHoverCanLightARowAColumnOrNothing;
var
  g: TGridAccess;
  y0, y1: Integer;
begin
  Theme('TyGridCell:hover { background: #FF0000; } TyGridLine { background: transparent; }');
  g := TGridAccess(MakeGrid(False));
  g.GridLineStyle := glsNone;
  g.EnterControl;
  g.HoverAt(120, 50);   { column 1, row 2 }
  y0 := 50;
  y1 := 90;
  Render(g);
  AssertTrue('by default, the cell', IsColor(120, y0, 255, 0, 0));
  AssertFalse('not the rest of its row', IsColor(40, y0, 255, 0, 0));
  g.StyleOverride := '--grid-hover: row';
  Render(g);
  AssertTrue('row: its neighbour on the row', IsColor(40, y0, 255, 0, 0));
  AssertFalse('row: not the next row', IsColor(120, y1, 255, 0, 0));
  g.StyleOverride := '--grid-hover: column';
  Render(g);
  AssertTrue('column: its neighbour in the column', IsColor(120, y1, 255, 0, 0));
  AssertFalse('column: not along the row', IsColor(40, y0, 255, 0, 0));
  g.StyleOverride := '--grid-hover: cross';
  Render(g);
  AssertTrue('cross: along the row', IsColor(40, y0, 255, 0, 0));
  AssertTrue('cross: down the column', IsColor(120, y1, 255, 0, 0));
  AssertFalse('cross: not elsewhere', IsColor(40, y1, 255, 0, 0));
  g.StyleOverride := '--grid-hover: none';
  Render(g);
  AssertFalse('none', IsColor(120, y0, 255, 0, 0));
end;

procedure TGridTokensTest.TestSelectedAndHovered;
var
  g: TGridAccess;
begin
  Theme('TyGridCell:selected { background: #00FF00; color: #000000; }' +
    ' :root { --grid-selected-hover-bg: #FF0000; --grid-hover: row; }');
  FCtl.LoadThemeCss(BASE_THEME + 'TyGridCell:selected { background: #00FF00; color: #000000; }' +
    ' TyGridCellSelectedHover { background: #FF0000; } :root { --grid-hover: row; }');
  g := TGridAccess(MakeGrid(False));
  g.GridLineStyle := glsNone;
  g.Row := 2;
  Render(g);
  AssertTrue('selected', IsColor(40, 50, 0, 255, 0));
  g.EnterControl;
  g.HoverAt(120, 50);
  Render(g);
  AssertTrue('selected and under the pointer', IsColor(40, 50, 255, 0, 0));
end;

procedure TGridTokensTest.TestASortedColumnsBody;
var
  g: TTyStringGrid;
begin
  Theme('TyGridCellSorted { background: #FF0000; }');
  g := MakeGrid;
  g.GridLineStyle := glsNone;
  g.Row := 5;
  Render(g);
  AssertFalse('nothing sorted', IsColor(120, 60, 255, 0, 0));
  g.Header.SortColumn := 1;
  Render(g);
  AssertTrue('the sorted column', IsColor(120, 60, 255, 0, 0));
  AssertFalse('not its neighbour', IsColor(40, 60, 255, 0, 0));
end;

procedure TGridTokensTest.TestTheSelectionFrameIsOverTheGridLines;
var
  g: TTyStringGrid;
begin
  Theme('TyGridSelectionFrame { border-color: #FF0000; border-width: 1px; }');
  g := MakeGrid(False);
  g.SelectionMode := gsmCell;
  g.Col := 0;
  g.Row := 1;
  Render(g);
  { Its right and bottom edges are on the pixel of the cell's grid lines. }
  AssertTrue('the right edge', IsColor(79, 30, 255, 0, 0));
  AssertTrue('the bottom edge', IsColor(40, 39, 255, 0, 0));
end;

procedure TGridTokensTest.TestTheFillHandleSize;
var
  g: TTyStringGrid;
  small, big: Integer;
begin
  Theme('TyGridSelectionFrame { border-color: #FF0000; border-width: 1px; background: #00FF00; color: #0000FF; }');
  g := MakeGrid(False);
  g.SelectionMode := gsmCell;
  g.Col := 0;
  g.Row := 1;
  Render(g);
  small := CountBox(Rect(60, 20, 90, 50), 0, 255, 0);
  g.StyleOverride := '--grid-fill-handle-size: 12px';
  Render(g);
  big := CountBox(Rect(60, 20, 90, 50), 0, 255, 0);
  AssertTrue(Format('the handle grows, %d to %d', [small, big]), big > small);
end;

procedure TGridTokensTest.TestTheFocusRing;
var
  g: TTyStringGrid;
begin
  Theme(':root { --grid-focus-ring-color: #FF0000; }');
  g := MakeGrid(False);
  g.ShowFocusCell := True;
  g.HideSelectionWhenInactive := False;
  g.Col := 1;
  g.Row := 1;
  Render(g);
  AssertEquals('none by default', 0, CountRow(20, 80, 160, 255, 0, 0));
  g.StyleOverride := '--grid-focus-ring-width: 2px';
  Render(g);
  AssertTrue('round the cursor''s cell: the top', CountRow(20, 80, 159, 255, 0, 0) > 70);
  AssertTrue('two thick', CountRow(21, 80, 159, 255, 0, 0) > 70);
  AssertTrue('the left', IsColor(80, 30, 255, 0, 0));
  g.StyleOverride := '--grid-focus-ring-width: 1px; --grid-focus-ring-style: 2px 2px';
  Render(g);
  AssertEquals('dashed', 40, CountRow(20, 80, 159, 255, 0, 0));
  g.ShowFocusCell := False;
  g.StyleOverride := '--grid-focus-ring-width: 2px';
  Render(g);
  AssertEquals('ShowFocusCell turns it off', 0, CountRow(20, 80, 160, 255, 0, 0));
end;

{ ---- bands ---- }

procedure TGridTokensTest.TestTheFrozenEdge;
var
  g: TTyStringGrid;
begin
  Theme(':root { --grid-frozen-line-color: #FF0000; --grid-frozen-line-width: 2px; }');
  g := MakeGrid;
  Render(g);
  AssertEquals('nothing frozen, no edge', 0, CountRow(60, 0, 200, 255, 0, 0));
  g.FixedCols := 1;
  g.FixedRows := 1;
  Render(g);
  AssertEquals('the frozen column''s edge, 2 wide', 2, CountRow(70, 70, 90, 255, 0, 0));
  AssertTrue('on its own side of the boundary', IsColor(79, 70, 255, 0, 0));
  AssertTrue('the frozen row''s edge', CountCol(200, 24, 60, 255, 0, 0) = 2);
  g.StyleOverride := '--grid-frozen-line-width: 0';
  Render(g);
  AssertEquals('width 0, none', 0, CountRow(70, 70, 90, 255, 0, 0));
end;

procedure TGridTokensTest.TestTheFrozenShadowOnlyOnceScrolled;
var
  g: TTyStringGrid;
begin
  Theme('TyGrid { background: #FFFFFF; } :root { --grid-frozen-line-width: 0; --grid-frozen-shadow-size: 6px;' +
    ' --grid-frozen-shadow-color: rgba(255, 0, 0, 0.8); }');
  g := MakeGrid;
  g.GridLineStyle := glsNone;
  g.RowCount := 100;
  g.FixedRows := 1;
  Render(g);
  AssertTrue('not scrolled: no shadow', Px(200, 44 + 2).green = 255);
  TGridAccess(g).ScrollTo(30);
  Render(g);
  AssertTrue('scrolled: under the frozen row', Px(200, 44).green < 200);
  AssertTrue('fading', Px(200, 44).green < Px(200, 48).green);
  AssertTrue('and gone past its size', Px(200, 52).green = 255);
end;

procedure TGridTokensTest.TestTheFootersRule;
var
  g: TGridAccess;
  y: Integer;
begin
  Theme(':root { --grid-footer-rule-color: #FF0000; --grid-footer-rule-width: 2px; }');
  g := TGridAccess(MakeGrid);
  g.ShowFooter := True;
  Render(g);
  y := g.Metrics.ClientH;
  AssertTrue('along the footer''s top', IsColor(200, y, 255, 0, 0));
  AssertTrue('2 thick', IsColor(200, y + 1, 255, 0, 0));
  AssertFalse('no more', IsColor(200, y + 2, 255, 0, 0));
  g.StyleOverride := '--grid-footer-rule-width: 0';
  Render(g);
  AssertFalse('width 0, none', IsColor(200, y, 255, 0, 0));
end;

procedure TGridTokensTest.TestTheCursorsRowNumber;
var
  g: TTyStringGrid;
begin
  Theme('TyGridIndicator { background: #E0E0E0; color: #000000; }' +
    ' TyGridIndicatorActive { background: #FF0000; color: #000000; }');
  g := MakeGrid;
  g.ShowIndicator := True;
  g.ShowRowNumbers := True;
  g.Row := 1;
  Render(g);
  AssertTrue('the cursor''s row', IsColor(2, 24 + 20 + 2, 255, 0, 0));
  AssertFalse('not another', IsColor(2, 24 + 2, 255, 0, 0));
end;

{ ---- the theme engine ---- }

procedure TGridTokensTest.TestAVarMayNameNoneOrAnotherVar;
var
  s: TTyStyleSet;
begin
  FCtl.LoadThemeCss(':root { --a: none; --b: var(--c); --c: 17px; --d: linear-gradient(90deg, #FF0000, #0000FF); }' +
    'TyX { background: var(--a); font-size: var(--b); } TyY { background: var(--d); }');
  s := FCtl.Model.ResolveStyle('TyX', '', []);
  AssertTrue('a background of var(--none) is none', s.Background.Kind = tfkNone);
  AssertEquals('a length through two names', 17, s.FontSize);
  s := FCtl.Model.ResolveStyle('TyY', '', []);
  AssertTrue('a gradient through a name', s.Background.Kind <> tfkSolid);
end;

{ #225. A grid with --grid- tokens in its own StyleOverride parsed that override about 130
  times a paint -- every part style asked the model directly, seven tokens at a time -- and
  painted in 6.8 ms where 2.6 would do. What the override answers is the control's to keep. }
procedure TGridTokensTest.TestAGridsOverrideIsNotParsedAgainOnEveryPaint;
var
  g: TTyStringGrid;
  before: Integer;
begin
  Theme('');
  g := MakeGrid;
  g.StyleOverride := '--grid-header-bg: #FF0000; --grid-cell-bg: #00FF00; --grid-line-v-width: 0; --grid-hover: row;';
  Render(g);
  AssertTrue('setup: the header takes the override''s fill', IsColor(40, 10, 255, 0, 0));
  AssertTrue('setup: and so do the cells', IsColor(40, 24 + 3 * 20 + 10, 0, 255, 0));
  before := FCtl.Model.OverrideParsesForTest;
  Render(g);
  Render(g);
  AssertEquals('a second and a third paint parse the override no more', 0,
    FCtl.Model.OverrideParsesForTest - before);
  AssertTrue('and still paint by it', IsColor(40, 10, 255, 0, 0));

  g.StyleOverride := '--grid-header-bg: #0000FF;';
  Render(g);
  AssertTrue('a new override is read: the header', IsColor(40, 10, 0, 0, 255));
  AssertFalse('a new override is read: the cells are the theme''s again', IsColor(40, 24 + 3 * 20 + 10, 0, 255, 0));
end;

{ #225. A part's -border-color, -border-width, -font-size and -font-weight in one grid's own
  StyleOverride (the reference promises them beside -bg and -color): each is seen in the
  picture. The header's border colour is what its separators are drawn in. }
procedure TGridTokensTest.TestOneGridsHeaderBorderColourFromItsOverride;
var
  g: TTyStringGrid;
begin
  Theme(':root { --grid-header-rule-width: 0; --grid-header-separator-width: 2px; --grid-header-separator-height: 50%; }');
  g := MakeGrid;
  Render(g);
  AssertEquals('the theme''s separator is not red', 0, CountCol(79, 0, 23, 255, 0, 0));
  g.StyleOverride := '--grid-header-border-color: #FF0000';
  Render(g);
  AssertEquals('the separator is drawn in the override''s colour', 12, CountCol(79, 0, 23, 255, 0, 0));
end;

procedure TGridTokensTest.TestOneGridsSelectionFrameWidthFromItsOverride;
var
  g: TTyStringGrid;
  thin, thick: Integer;
begin
  Theme('TyGridSelectionFrame { border-color: #FF0000; border-width: 1px; }');
  g := MakeGrid(False);
  g.SelectionMode := gsmCell;
  g.Col := 0;
  g.Row := 1;
  Render(g);
  { across the frame's right edge, half way down the cell }
  thin := CountRow(30, 60, 90, 255, 0, 0);
  g.StyleOverride := '--grid-selection-frame-border-width: 3px';
  Render(g);
  thick := CountRow(30, 60, 90, 255, 0, 0);
  AssertEquals('the theme''s frame is one pixel', 1, thin);
  AssertEquals('the override''s is three', 3, thick);
end;

procedure TGridTokensTest.TestOneGridsHeaderFontFromItsOverride;
var
  g: TTyStringGrid;
  plain, bold, large: Integer;
begin
  Theme('');
  g := MakeGrid;
  TTyColumn(g.Header.Columns.Items[0]).Text := 'HHHH';
  g.StyleOverride := '--grid-header-color: #FF0000';
  Render(g);
  plain := Reddish(Rect(0, 0, 80, 24));
  g.StyleOverride := '--grid-header-color: #FF0000; --grid-header-font-weight: 700';
  Render(g);
  bold := Reddish(Rect(0, 0, 80, 24));
  g.StyleOverride := '--grid-header-color: #FF0000; --grid-header-font-size: 20px';
  Render(g);
  large := Reddish(Rect(0, 0, 80, 24));
  AssertTrue('setup: the caption is drawn', plain > 20);
  AssertTrue(Format('a bold caption has more ink: %d against %d', [bold, plain]), bold > plain + 5);
  AssertTrue(Format('a larger caption has more ink: %d against %d', [large, plain]), large > plain + 20);
end;

{ ---- #742: a disabled grid ---- }

procedure TGridDisabledTest.SetUp;
var
  i: Integer;
begin
  TyRegisterBuiltinThemes;
  FCtl := TTyStyleController.Create(nil);
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 440, 240);
  FHost := TTyPanel.Create(FForm);
  FHost.Parent := FForm;
  FHost.Controller := FCtl;
  FHost.SetBounds(0, 0, 420, 220);
  FGrid := TTyStringGrid.Create(FForm);
  FGrid.Parent := FHost;
  FGrid.Controller := FCtl;
  FGrid.Font.PixelsPerInch := 96;
  FGrid.DoubleBuffered := False;
  FGrid.SetBounds(10, 10, 400, 200);
  for i := 0 to 4 do
  begin
    FGrid.Header.Columns.Add.Width := 60;
    FGrid.Header.Columns.Items[i].Text := 'Col ' + IntToStr(i);
  end;
  FGrid.RowCount := 60;
  for i := 0 to 59 do
  begin
    FGrid.Cells[0, i] := 'row ' + IntToStr(i);
    FGrid.Cells[2, i] := IntToStr(i * 7);
    if Odd(i) then FGrid.Cells[1, i] := '1';
  end;
  with TTyGridColumn(FGrid.Header.Columns.Items[1]) do
  begin
    UseEditorKind := True;
    EditorKind := gekCheckBox;
  end;
  FGrid.OnDrawCell := @DrawIcon;
  FGrid.SelectRange(0, 1, 2, 3);        // the cursor's cell stands out of it, and it has a frame
end;

procedure TGridDisabledTest.TearDown;
begin
  FForm.Free;
  FCtl.Free;
end;

{ An application's icon, in the last column: a colour no theme has. }
procedure TGridDisabledTest.DrawIcon(Sender: TObject; ACol, ARow: Integer; const ARect: TRect;
  APainter: TTyPainter; var AHandled: Boolean);
var
  fill: TTyFill;
begin
  if ACol <> 4 then Exit;
  fill := Default(TTyFill);
  fill.Kind := tfkSolid;
  fill.Color := TyRGB(230, 20, 200);
  APainter.FillBackground(Rect(ARect.Left + 4, ARect.Top + 4, ARect.Left + 20, ARect.Bottom - 4),
    fill, 0);
end;

function TGridDisabledTest.Paint: TBGRABitmap;
begin
  Result := TyPaintOwnSurface(FGrid, 1);
end;

function TGridDisabledTest.Whole: TBGRABitmap;
begin
  FGrid.Invalidate;
  Result := Paint;
end;

function TGridDisabledTest.Differ(A, B: TBGRABitmap): Integer;
var
  x, y: Integer;
begin
  Result := 0;
  for y := 0 to A.Height - 1 do
    for x := 0 to A.Width - 1 do
      if A.GetPixel(x, y) <> B.GetPixel(x, y) then Inc(Result);
end;

function TGridDisabledTest.GridOpacity: Double;
var
  s: TTyStyleSet;
begin
  s := FCtl.Model.ResolveStyle('TyGrid', '', [tysDisabled]);
  if tpOpacity in s.Present then Result := s.Opacity else Result := 1;
end;

procedure TGridDisabledTest.CheckFaded(const AWhat: string; AOn, AOff: TBGRABitmap;
  AOpacity: Double);
var
  x, y, wrong: Integer;
  ground, a, b: TBGRAPixel;
  first: string;

  function Off(AEnabled, AGround, ADisabled: Byte): Boolean;
  begin
    Result := Abs(AGround + (AEnabled - AGround) * AOpacity - ADisabled) > 3;
  end;

begin
  ground := TyColorToBGRA(FCtl.Model.ResolveStyle('TyPanel', '', []).Background.Color);
  wrong := 0;
  first := '';
  for y := 0 to AOn.Height - 1 do
    for x := 0 to AOn.Width - 1 do
    begin
      a := AOn.GetPixel(x, y);
      b := AOff.GetPixel(x, y);
      if Off(a.red, ground.red, b.red) or Off(a.green, ground.green, b.green)
         or Off(a.blue, ground.blue, b.blue) then
      begin
        Inc(wrong);
        if first = '' then
          first := Format('%d,%d: %d %d %d became %d %d %d', [x, y, a.red, a.green, a.blue,
            b.red, b.green, b.blue]);
      end;
    end;
  AssertEquals(AWhat + ': pixels that are not the enabled ones faded once; the first at ' + first,
    0, wrong);
end;

function SomeAccent: string;
begin
  Result := '#0067C0';
end;

{ The header and its captions, the text, the lines, the selection, its frame and the cursor's
  cell, what the application draws, the grid's own frame: the whole picture. No boxes here: they
  change their look too (ItsBoxesLoseTheAccent). }
procedure TGridDisabledTest.InEveryThemeEveryPartIsFadedOnce;
var
  themes: TStringArray;
  theme, mode, where: string;
  a, b: TBGRABitmap;
  saved: TTySystemAccentHook;
begin
  TTyGridColumn(FGrid.Header.Columns.Items[1]).EditorKind := gekText;
  themes := TyBuiltinThemeNames;
  for theme in TStringArray.Create('light.tycss', 'dark.tycss', 'auto.tycss', 'green.tycss') do
  begin
    SetLength(themes, Length(themes) + 1);
    themes[High(themes)] := theme;
  end;
  saved := TySystemAccentHook;
  TySystemAccentHook := @SomeAccent;
  try
    for theme in themes do
      for mode in TStringArray.Create('light', 'dark') do
      begin
        if Pos('.tycss', theme) > 0 then
          FCtl.LoadTheme(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'themes'
            + PathDelim + theme)
        else
          FCtl.ThemeName := theme;
        FCtl.Mode := mode;
        where := theme + ' ' + mode;
        AssertTrue(Format('%s: the theme fades it, %.2f', [where, GridOpacity]),
          (GridOpacity > 0.2) and (GridOpacity < 0.8));
        FGrid.Enabled := True;
        a := Whole;
        FGrid.Enabled := False;
        b := Paint;
        try
          { a panel of glass, or of a gradient, has no one colour to compare with }
          if FCtl.Model.ResolveStyle('TyPanel', '', []).Background.Kind = tfkSolid then
            if TyAlphaOf(FCtl.Model.ResolveStyle('TyPanel', '', []).Background.Color) = 255 then
              CheckFaded(where, a, b, GridOpacity);
          AssertTrue(where + ': it can be told from the enabled one', Differ(a, b) > 5000);
        finally
          a.Free;
          b.Free;
        end;
      end;
  finally
    TySystemAccentHook := saved;
  end;
end;

procedure TGridDisabledTest.TheSelectionLosesTheFullAccent;
var
  img: TBGRABitmap;
  r: TRect;
  p, accent: TBGRAPixel;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  accent := TyColorToBGRA(FCtl.Model.ResolveColorToken('--accent', 0));
  r := FGrid.CellRect(2, 2);
  img := Whole;
  try
    p := img.GetPixel(r.Right - 4, r.Top + 4);
    AssertTrue('setup: a selected cell has the accent', p = accent);
  finally
    img.Free;
  end;
  FGrid.Enabled := False;
  img := Paint;
  try
    p := img.GetPixel(r.Right - 4, r.Top + 4);
    AssertTrue(Format('it is paler, %d %d %d', [p.red, p.green, p.blue]), p.red > accent.red + 60);
    AssertTrue('and still a selection', p.red < p.blue - 40);
  finally
    img.Free;
  end;
end;

{ As a check box that is disabled (#714): no accent, and faded once, with the grid -- not made
  faint by a rule of its own first. The empty one is the enabled one faded; the checked one is an
  empty one with a mark, on a selected row too. In a check box cell and in the tree column. }
procedure TGridDisabledTest.ItsBoxesLoseTheAccent;
var
  a, b: TBGRABitmap;
  empty, on_, sel: TRect;
  x, y, marks, size: Integer;
  p, q: TBGRAPixel;
  tree: Boolean;
  what: string;

  function BoxOf(ARow: Integer): TRect;
  begin
    if not tree then Exit(TGridAccess(FGrid).BoxRect(1, ARow));
    Result := FGrid.TreeCheckRect(ARow);
    Result := Bounds((Result.Left + Result.Right) div 2 - 6, (Result.Top + Result.Bottom) div 2 - 6,
      12, 12);
  end;

begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  FGrid.TreeColumn := 0;
  FGrid.TreeCheckBoxes := True;
  FGrid.NodeChecked[1] := True;
  FGrid.NodeChecked[5] := True;
  a := Whole;
  FGrid.Enabled := False;
  b := Paint;
  try
    for tree := False to True do
    begin
      if tree then what := 'the tree column' else what := 'a check box cell';
      empty := BoxOf(4);        // neither is on a selected row
      on_ := BoxOf(5);
      sel := BoxOf(1);
      size := empty.Right - empty.Left;
      marks := 0;
      for y := 0 to size - 1 do
        for x := 0 to size - 1 do
        begin
          p := a.GetPixel(empty.Left + x, empty.Top + y);
          q := b.GetPixel(empty.Left + x, empty.Top + y);
          AssertTrue(Format('%s: the empty one at %d,%d: %d became %d', [what, x, y, p.red, q.red]),
            Abs(Integer(p.red + 255) div 2 - q.red) <= 3);
          p := q;
          q := b.GetPixel(on_.Left + x, on_.Top + y);
          AssertTrue(Format('%s: the checked one at %d,%d has no accent, %d %d %d', [what, x, y,
            q.red, q.green, q.blue]), q.blue - q.red < 25);
          if p <> q then Inc(marks);
          if ((x >= 4) and (x < size - 4)) or ((y >= 4) and (y < size - 4)) then   // not the corners
            AssertTrue(Format('%s: on a selected row it is the same, at %d,%d', [what, x, y]),
              b.GetPixel(sel.Left + x, sel.Top + y) = q);
        end;
      AssertTrue(Format('%s: it has its mark, %d', [what, marks]), marks > 10);
    end;
  finally
    a.Free;
    b.Free;
  end;
end;

procedure TGridDisabledTest.ADisabledParentCounts;
var
  own, parents: TBGRABitmap;
  n: Integer;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'dark';
  FGrid.Enabled := False;
  own := Whole;
  FGrid.Enabled := True;
  Paint.Free;
  n := TGridAccess(FGrid).Repaints;
  AssertTrue('setup: its picture is good', TGridAccess(FGrid).Fresh);
  FHost.Enabled := False;
  AssertTrue('it is told, and paints all of it again', (TGridAccess(FGrid).Repaints > n)
    and not TGridAccess(FGrid).Fresh);
  parents := Paint;
  try
    AssertEquals('as if it were disabled itself', 0, Differ(own, parents));
  finally
    parents.Free;
    own.Free;
  end;
end;

procedure TGridDisabledTest.TurningItOffAndOnRepaintsEverything;
var
  before, off, again: TBGRABitmap;
  n: Integer;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  before := Whole;
  n := TGridAccess(FGrid).Repaints;
  FGrid.Enabled := False;
  AssertTrue('off: asked for', (TGridAccess(FGrid).Repaints > n) and not TGridAccess(FGrid).Fresh);
  off := Paint;
  n := TGridAccess(FGrid).Repaints;
  FGrid.Enabled := True;
  AssertTrue('on: asked for', (TGridAccess(FGrid).Repaints > n) and not TGridAccess(FGrid).Fresh);
  again := Paint;
  try
    AssertTrue('off it is another picture', Differ(before, off) > 5000);
    AssertEquals('on again it is the first one', 0, Differ(before, again));
  finally
    before.Free;
    off.Free;
    again.Free;
  end;
end;

{ A program may scroll a disabled grid. The pixels that move are those of the last frame: were
  they the faded ones, they would be fainter with every step. }
procedure TGridDisabledTest.ScrollingItDoesNotFadeItAgain;
var
  moved, whole_: TBGRABitmap;
  frames, i, dy: Integer;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  { a box in a row that the header cuts is centred in what is left of the row: it moves }
  TTyGridColumn(FGrid.Header.Columns.Items[1]).EditorKind := gekText;
  FGrid.Enabled := False;
  Whole.Free;
  for i := 1 to 4 do
  begin
    if i = 3 then dy := -20 else dy := 33;
    frames := TGridAccess(FGrid).FastFrames;
    TGridAccess(FGrid).ScrollBy(dy);
    moved := Paint;
    try
      AssertEquals(Format('step %d: the rows were moved', [i]), frames + 1,
        TGridAccess(FGrid).FastFrames);
      TGridAccess(FGrid).ForgetSurface;
      whole_ := Paint;
      try
        AssertEquals(Format('step %d: pixels that differ from a whole repaint', [i]), 0,
          Differ(moved, whole_));
      finally
        whole_.Free;
      end;
    finally
      moved.Free;
    end;
  end;
end;

procedure TGridDisabledTest.PaintingACellOfItDoesNotFadeItAgain;
var
  before, after, whole_: TBGRABitmap;
  i: Integer;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  FGrid.Enabled := False;
  before := Whole;
  try
    for i := 1 to 3 do
    begin
      FGrid.InvalidateCell(2, 5);
      AssertEquals('setup: one cell waits', 1, TGridAccess(FGrid).Waiting);
      after := Paint;
      whole_ := Whole;
      try
        AssertEquals(Format('time %d: pixels that differ from the picture before', [i]), 0,
          Differ(before, after));
        AssertEquals(Format('time %d: and from a whole repaint', [i]), 0, Differ(whole_, after));
      finally
        whole_.Free;
        after.Free;
      end;
    end;
  finally
    before.Free;
  end;
end;

procedure TGridDisabledTest.AThemeDecidesHowMuch;
var
  a, b: TBGRABitmap;
  opacity: Double;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  TTyGridColumn(FGrid.Header.Columns.Items[1]).EditorKind := gekText;
  for opacity in TDoubleDynArray.Create(0.25, 0.8) do
  begin
    FCtl.StyleOverride := Format('TyGrid:disabled { opacity: 0.%d; }', [Round(opacity * 100)]);
    FGrid.Enabled := True;
    a := Whole;
    FGrid.Enabled := False;
    b := Paint;
    try
      CheckFaded(Format('%.2f', [opacity]), a, b, opacity);
    finally
      a.Free;
      b.Free;
    end;
  end;
end;

{ Then the boxes have only their own rule to say it with, TyGridCheckBox:disabled. }
procedure TGridDisabledTest.WhereTheThemeFadesNothingItsBoxesStillLookDisabled;
var
  img: TBGRABitmap;
  r: TRect;
  p: TBGRAPixel;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  FCtl.StyleOverride := 'TyGrid:disabled { opacity: 1; } '
    + 'TyGridCheckBox:disabled { border-color: #FF0000; } TyTreeCheckBox:disabled { border-color: #FF0000; }';
  FGrid.TreeColumn := 0;
  FGrid.TreeCheckBoxes := True;
  FGrid.Enabled := False;
  img := Whole;
  try
    r := TGridAccess(FGrid).BoxRect(1, 5);
    p := img.GetPixel(r.Left, (r.Top + r.Bottom) div 2);
    AssertTrue(Format('a check box cell, %d %d %d', [p.red, p.green, p.blue]),
      (p.red > 200) and (p.green < 60));
    r := FGrid.TreeCheckRect(5);
    p := img.GetPixel((r.Left + r.Right) div 2 - 6, (r.Top + r.Bottom) div 2);
    AssertTrue(Format('the box of the tree column, %d %d %d', [p.red, p.green, p.blue]),
      (p.red > 200) and (p.green < 60));
  finally
    img.Free;
  end;
end;

{ A theme may let the ground behind the grid through its body. }
procedure TGridDisabledTest.ATranslucentGroundIsFadedOnce;
var
  first, moved, whole_: TBGRABitmap;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  FCtl.StyleOverride := ':root { --grid-bg: alpha(#3B82F6, 0.2); }';
  TTyGridColumn(FGrid.Header.Columns.Items[1]).EditorKind := gekText;
  FGrid.Enabled := False;
  first := Whole;
  TGridAccess(FGrid).ScrollBy(40);
  moved := Paint;
  TGridAccess(FGrid).ForgetSurface;
  whole_ := Paint;
  try
    AssertTrue('setup: it scrolled', Differ(first, moved) > 100);
    AssertEquals('pixels that differ from a whole repaint', 0, Differ(moved, whole_));
  finally
    first.Free;
    moved.Free;
    whole_.Free;
  end;
end;

{ A layout may leave a grid no width or no height, disabled or not. }
procedure TGridDisabledTest.WithoutAnyAreaItIsNoError;
const
  cSizes: array[0..2] of TPoint = ((X: 0; Y: 100), (X: 100; Y: 0), (X: 0; Y: 0));
var
  bmp: TBitmap;
  shot: TBGRABitmap;
  size: TPoint;
  on_: Boolean;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(120, 120);
    for on_ in [True, False] do
      for size in cSizes do
      begin
        bmp.Canvas.Brush.Color := RGBToColor(1, 2, 3);
        bmp.Canvas.FillRect(0, 0, 120, 120);
        FGrid.Enabled := on_;
        FGrid.Invalidate;
        TGridAccess(FGrid).DoRender(bmp.Canvas, Rect(0, 0, size.X, size.Y), 96);
        shot := TBGRABitmap.Create(bmp);
        try
          AssertTrue(Format('%d x %d: nothing is painted', [size.X, size.Y]),
            shot.GetPixel(50, 50) = BGRA(1, 2, 3));
        finally
          shot.Free;
        end;
      end;
  finally
    bmp.Free;
  end;
end;

initialization
  RegisterTest(TGridTokensTest);
  RegisterTest(TGridDisabledTest);

end.
