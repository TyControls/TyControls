unit test.toolbarex;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Controls, Graphics, Forms, StdCtrls, LCLType,
  fpcunit, testregistry,
  tyControls.ToolBar, tyControls.ToolBarEx, tyControls.Button, tyControls.Panel,
  tyControls.GlyphButtons, tyControls.PopupSurface, test.monitorscale, test.danglingrefs;   // BeginPoison
type
  { The pure fit/overflow decision — the headless-tested core. }
  TToolBarExOverflowTest = class(TTestCase)
  published
    procedure TestAllFitNoChevron;
    procedure TestExactFitNoChevron;
    procedure TestOverflowReservesChevron;
    procedure TestAlwaysAtLeastOne;
    procedure TestEmpty;
    procedure TestChevronEatsIntoAvail;
    procedure TestZeroChevronWidthClamped;
  end;

  { A probe that drives the protected AlignControls synchronously (headless has no message
    pump), mirroring TTyToolBarAccess.ForceLayout in test.toolbar. }
  TTyToolBarExAccess = class(TTyToolBarEx)
  public
    procedure ForceLayout;
    function StyleTypeKey: string;
    function PadY: Integer;
    function BorderPx: Integer;
    procedure PaintTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
  end;

  { A button that counts hidden->visible transitions, to prove a steady re-layout does not
    force overflow buttons back on (the old AlignControls re-showed EVERY candidate before
    measuring, so each pass toggled the overflow set on then off — that per-pass churn is what
    made LCL abort with an InvalidatePreferredSize loop in the real GUI). }
  TCountingButton = class(TTyButton)
  public
    ShowCount: Integer;
    procedure SetVisible(Value: Boolean); override;
  end;

  { The control: which-buttons-hidden set, the chevron show/hide, the wrapping passthrough. }
  TToolBarExControlTest = class(TTestCase)
  private
    FForm: TForm;
    function MakeBtn(ABar: TWinControl; AWidth: Integer): TTyButton;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestInheritsToolBarTypeKey;
    procedure TestNoOverflowWhenAllFit;
    procedure TestTrailingButtonsOverflow;
    procedure TestWiderBarRestoresHiddenButtons;
    procedure TestChevronIsNoDesignVisible;
    procedure TestChevronNotInOverflowSet;
    procedure TestWrapableSkipsOverflow;
    procedure TestWrapableGeometryIsTheBaseSolvers;
    procedure TestFreedChildDropsFromOverflow;
    procedure TestSteadyRelayoutDoesNotReshowOverflow;
    procedure TestSpaceHolderIsNotGivenTheGhostVariant;
    procedure TestOverflowFitUsesFlooredWidths;
    procedure TestNoToolReachesUnderTheChevronForTheSpacing;
    procedure TestNoToolReachesUnderTheChevronForTheIndent;
    procedure TestARowThatExactlyFitsNeedsNoChevron;
    procedure TestARowTooWideForItsSpacingOverflows;
    { The reported border overpaint, as two halves of one invariant: the PAINT side (the
      hairline really is the last BottomBorderPx rows) and the LAYOUT side (no child ever
      reaches into them). Split because each half has its own way of going wrong. }
    procedure TestBottomHairlineOccupiesTheEdgeRows;
    procedure TestTallButtonStaysOffTheBottomBorder;
    procedure TestChevronStaysOffTheBottomBorder;
    procedure TestRowIsUniformWhenAChildDemandsMoreHeight;
    procedure TestFittingRowIsUnmoved;
    { #777 }
    procedure TestTheDesignerLeavesVisibleAlone;
  end;

  { #668, #667: the overflow flyout opened and closed, on a window that lays itself out. }
  TToolBarExFlyoutTest = class(TTestCase)
  private
    FForm: TForm;
    FBar: TTyToolBarEx;
    FTools: array[0..7] of TTySpeedButton;
    FClicks: string;
    procedure MakeBar(AToolWidth: Integer);
    procedure FreeTheOther(Sender: TObject);
    procedure FreeTheBar(Sender: TObject);
    procedure RunTheOther(Sender: TObject);
    function Shown: string;
    function Flyout: TTyPopupSurface;
    procedure Open;
    procedure Close;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheBarIsAsBeforeOnceTheFlyoutIsClosed;
    procedure TestAWiderBarStillShowsTheToolsAfterwards;
    procedure TestTurnedToWrappingTheBarShowsAllTools;
    procedure TestTurnedToWrappingWhileTheFlyoutIsUp;
    procedure TestAToolFreedAsTheBarTurnsToWrapping;
    procedure TestClosedTwice;
    procedure TestAToolTheApplicationHidInTheFlyoutStaysHidden;
    procedure TestNoToolShowsOnTheBarAsItComesBack;
    procedure TestEachToolComesBackAtItsOwnWidth;
    procedure TestTheToolsKeepTheirOrder;
    procedure TestAToolTheApplicationMovedAwayStaysThere;
    procedure TestTheToolsKeepTheirSizeOnAMonitorOfAnotherScale;
    procedure TestTheFormScaledWhileTheFlyoutIsUp;
    procedure TestTheToolsFreedInTheFlyout;
    procedure TestAToolFreedInTheFlyoutLeavesTheOthersTheirClicks;
    procedure TestAToolNobodyOwnsFreedInTheFlyout;
    procedure TestToolsAsWideAsTheirCaptionsScaledWhileTheFlyoutIsUp;
    procedure TestATallLabelInTheFlyoutDoesNotCoverTheToolBelow;
    procedure TestAToolThatFreesTheBar;
  end;

implementation

{ TToolBarExOverflowTest }

procedure TToolBarExOverflowTest.TestAllFitNoChevron;
begin
  // 3x 40 = 120 <= 200 -> all fit, no chevron, count = 3.
  AssertEquals('all fit', 3, TyToolbarOverflowCount([40, 40, 40], 200, 30));
end;

procedure TToolBarExOverflowTest.TestExactFitNoChevron;
begin
  // total exactly equals avail -> still "all fit" (<= is inclusive), no chevron.
  AssertEquals('exact fit', 3, TyToolbarOverflowCount([50, 50, 50], 150, 30));
end;

procedure TToolBarExOverflowTest.TestOverflowReservesChevron;
begin
  // 4x 60 = 240 > 200 -> overflow. avail-chevron = 200-30 = 170 -> 2 lead buttons (120)
  // fit, a 3rd (180) would exceed 170.
  AssertEquals('overflow leaves 2', 2, TyToolbarOverflowCount([60, 60, 60, 60], 200, 30));
end;

procedure TToolBarExOverflowTest.TestAlwaysAtLeastOne;
begin
  // A single button wider than the whole bar still shows (never 0).
  AssertEquals('at least one', 1, TyToolbarOverflowCount([500], 100, 30));
  // Two huge buttons: still at least the first.
  AssertEquals('at least the first of two', 1, TyToolbarOverflowCount([500, 500], 100, 30));
end;

procedure TToolBarExOverflowTest.TestEmpty;
begin
  AssertEquals('no buttons -> 0', 0, TyToolbarOverflowCount([], 200, 30));
end;

procedure TToolBarExOverflowTest.TestChevronEatsIntoAvail;
begin
  // 3x 70 = 210 > 200 -> overflow. With chevron 30, avail = 170; only 2 (140) fit.
  AssertEquals('chevron reserved', 2, TyToolbarOverflowCount([70, 70, 70], 200, 30));
  // Widen the bar so all fit exactly at the total (210) -> no chevron, count 3.
  AssertEquals('all fit when wide', 3, TyToolbarOverflowCount([70, 70, 70], 210, 30));
end;

procedure TToolBarExOverflowTest.TestZeroChevronWidthClamped;
begin
  // A negative chevron width is clamped to 0 (no crash / no negative avail growth).
  // 3x 80 = 240 > 100 -> overflow; avail = 100 -> only 1 fits (2nd would be 160).
  AssertEquals('neg chevron clamped', 1, TyToolbarOverflowCount([80, 80, 80], 100, -5));
end;

{ TTyToolBarExAccess }

procedure TTyToolBarExAccess.ForceLayout;
var dummy: TRect;
begin
  // AlignControls uses ClientWidth internally (ignores ARect); in the headless runner
  // ClientWidth matches Width so positions are deterministic.
  dummy := Rect(0, 0, Width, Height);
  AlignControls(nil, dummy);
end;

procedure TCountingButton.SetVisible(Value: Boolean);
begin
  if Value and not Visible then Inc(ShowCount);
  inherited SetVisible(Value);
end;

function TTyToolBarExAccess.StyleTypeKey: string;
begin
  Result := GetStyleTypeKey;
end;

function TTyToolBarExAccess.PadY: Integer;
begin
  Result := ContentPadY;
end;

function TTyToolBarExAccess.BorderPx: Integer;
begin
  Result := BottomBorderPx(Font.PixelsPerInch);
end;

procedure TTyToolBarExAccess.PaintTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  RenderTo(ACanvas, ARect, APPI);
end;

{ TToolBarExControlTest }

procedure TToolBarExControlTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 500, 200);
end;

procedure TToolBarExControlTest.TearDown;
begin
  FForm.Free;
end;

function TToolBarExControlTest.MakeBtn(ABar: TWinControl; AWidth: Integer): TTyButton;
begin
  Result := TTyButton.Create(FForm);
  Result.Parent := ABar;
  Result.Width := AWidth;
end;

{ ── the bottom-border overpaint ────────────────────────────────────────────────
  Reported from the containers demo: the bar's bottom hairline vanished under the tool
  buttons and survived only in the gaps between them. The mechanism is NOT that the buttons
  are drawn over the line -- a tool button is a WINDOWED child, so it paints after its parent
  and ERASES its whole rect to the surface colour. Any child whose rect reaches the last
  BottomBorderPx rows wipes the line.

  The override made that reachable because it laid every child out at exactly ButtonHeight and
  SetBounds silently CLAMPS UP to Constraints.MinHeight -- so a caption that needs more height
  than ButtonHeight grew the button downward, out of the bar. It is font-dependent, which is
  why the suite never saw it: the headless fallback font measures 21 where the real CJK font
  measures 28. These force the condition with an explicit MinHeight instead of relying on the
  ambient font, or the guard would be green on this machine and blind on the user's. }

procedure TToolBarExControlTest.TestBottomHairlineOccupiesTheEdgeRows;
var
  TB: TTyToolBarExAccess;
  bmp: TBitmap;
  bw, H, W: Integer;
  edge, above: TColor;
begin
  { The PAINT half. Probes the two rows that matter -- the last one (must be border) and the
    one just above the strip (must not be) -- so the strip is pinned to be exactly BottomBorderPx
    tall, at the edge. A centre probe would be immune to every drift this can suffer. }
  W := 120; H := 32;
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.SetBounds(0, 0, W, H);
  bw := TB.BorderPx;
  AssertTrue('the bar really does stroke a bottom border -- without one every assertion '
    + 'below is vacuously true', bw >= 1);

  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(W, H);
    bmp.Canvas.Brush.Color := clBlack;
    bmp.Canvas.FillRect(0, 0, W, H);
    TB.PaintTo(bmp.Canvas, Rect(0, 0, W, H), 96);
    edge  := bmp.Canvas.Pixels[W div 2, H - 1];          // last row: the hairline
    above := bmp.Canvas.Pixels[W div 2, H - 1 - bw];     // first row the layout may use
    AssertTrue('the hairline is not the black ground -- something was painted', edge <> clBlack);
    AssertTrue('the row just above the strip is NOT the hairline, so the strip is exactly '
      + 'BottomBorderPx tall and BottomBorderPx is what RenderTo actually strokes',
      above <> edge);
  finally
    bmp.Free;
  end;
end;

{ A real TTyButton MEASURES its own caption and writes the answer into Constraints.MinHeight,
  overwriting anything a test assigns. So the defect's precondition -- "a child refuses to be as
  short as ButtonHeight" -- cannot be faked by assignment; it has to be created the way the
  reporter's machine created it, by asking the bar for a row shorter than the button's own
  measurement. Every guard below therefore ASSERTS the precondition it just set up: if the
  ambient font ever changes so the button no longer overflows, these fail loudly instead of
  passing while testing nothing. (On the reporter's machine the CJK font measured 28 against a
  ButtonHeight of 26; the headless fallback measures ~21, which is exactly why the suite was
  green while the demo was visibly broken.) }
function ShortRowBar(AOwner: TForm; AWidth: Integer): TTyToolBarExAccess;
begin
  Result := TTyToolBarExAccess.Create(AOwner);
  Result.Parent := AOwner;
  Result.Font.PixelsPerInch := 96;
  Result.Align := alNone;
  Result.Wrapable := False;
  Result.Width := AWidth;
  Result.ButtonHeight := 12;   // deliberately below any real caption's measured height
end;

procedure TToolBarExControlTest.TestTallButtonStaysOffTheBottomBorder;
var TB: TTyToolBarExAccess; b: TTyButton; i, bw, mh: Integer;
begin
  { The LAYOUT half, and the regression guard for the report. }
  TB := ShortRowBar(FForm, 560);
  b := nil;
  for i := 1 to 3 do
  begin
    b := MakeBtn(TB, 78);
    b.Caption := 'Command ' + IntToStr(i);
  end;
  mh := b.Constraints.MinHeight;
  AssertTrue(Format('precondition: the button refuses to be as short as ButtonHeight '
    + '(it measured %d against ButtonHeight %d). If this fails the guard below has stopped '
    + 'exercising the defect and is fake-green.', [mh, TB.ButtonHeight]),
    mh > TB.ButtonHeight);
  { Tall enough for the button, too short for padY + the button + the stroke: the row has to be
    pulled UP. (Squashing it would not work -- SetBounds clamps the height back up to MinHeight.) }
  TB.Height := mh + 3;
  bw := TB.BorderPx;
  AssertTrue('the bar really does stroke a bottom border -- else this guard is vacuous', bw >= 1);
  TB.ForceLayout;
  for i := 0 to TB.ControlCount - 1 do
    AssertTrue(Format('child %d (top=%d h=%d) must not reach into the bottom hairline '
      + '(clientH=%d, border=%d)',
      [i, TB.Controls[i].Top, TB.Controls[i].Height, TB.ClientHeight, bw]),
      TB.Controls[i].Top + TB.Controls[i].Height <= TB.ClientHeight - bw);
end;

procedure TToolBarExControlTest.TestChevronStaysOffTheBottomBorder;
var TB: TTyToolBarExAccess; b: TTyButton; i, bw, mh: Integer;
begin
  { The chevron is placed by its own SetBounds call, so it needs its own guard: it used to be
    pinned at (padY, ButtonHeight) while the tools beside it followed the row. }
  TB := ShortRowBar(FForm, 120);      // far too narrow for 4 x 78 -> the chevron appears
  b := nil;
  for i := 1 to 4 do
  begin
    b := MakeBtn(TB, 78);
    b.Caption := 'Command ' + IntToStr(i);
  end;
  mh := b.Constraints.MinHeight;
  AssertTrue('precondition: the row is taller than ButtonHeight', mh > TB.ButtonHeight);
  TB.Height := mh + 3;
  bw := TB.BorderPx;
  AssertTrue('there is a border strip to stay out of', bw >= 1);
  TB.ForceLayout;
  AssertTrue('the bar really is overflowing, so there IS a chevron to check',
    TB.OverflowVisible);
  for i := 0 to TB.ControlCount - 1 do
    if TB.Controls[i].Visible then
      AssertTrue(Format('visible child %d (incl. the chevron: top=%d h=%d) must clear the '
        + 'hairline (clientH=%d, border=%d)',
        [i, TB.Controls[i].Top, TB.Controls[i].Height, TB.ClientHeight, bw]),
        TB.Controls[i].Top + TB.Controls[i].Height <= TB.ClientHeight - bw);
end;

procedure TToolBarExControlTest.TestRowIsUniformWhenAChildDemandsMoreHeight;
var TB: TTyToolBarExAccess; tall: TTyPanel; short: TTyButton;
begin
  { The base bar takes the tallest floor in the row FIRST and lays out against it. The override
    kept the pre-fix line, so one clamped-taller child left the row ragged -- the second half of
    the same report. The tall child is a TTyPanel because, unlike TTyButton, it does not
    overwrite an assigned Constraints.MinHeight. }
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.ButtonHeight := 40;      // above every child's own measurement, so only the panel raises it
  TB.Width := 400;
  TB.Height := 80;
  tall := TTyPanel.Create(FForm);
  tall.Parent := TB;
  tall.Width := 60;
  tall.Constraints.MinHeight := 50;
  short := MakeBtn(TB, 60);
  TB.ForceLayout;
  AssertEquals('the row is as tall as its tallest child asked for', 50, tall.Height);
  AssertEquals('and every other child matches it, so the row is not ragged',
    tall.Height, short.Height);
  AssertEquals('they share one top', tall.Top, short.Top);
end;

procedure TToolBarExControlTest.TestFittingRowIsUnmoved;
var TB: TTyToolBarExAccess; b: TTyButton; i: Integer;
begin
  { The fix must engage ONLY when the row would otherwise overflow. A bar whose content fits
    has to be byte-identical to before, or every existing .lfm shifts. }
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.ButtonHeight := 26;
  TB.Width := 560;
  TB.Height := 32;
  for i := 1 to 3 do b := MakeBtn(TB, 78);
  TB.ForceLayout;
  for i := 0 to TB.ControlCount - 1 do
  begin
    AssertEquals('a fitting row still sits at ContentPadY', TB.PadY, TB.Controls[i].Top);
    AssertEquals('and is still exactly ButtonHeight tall', 26, TB.Controls[i].Height);
  end;
  if b = nil then ;   // silence the unused-assignment hint
end;

procedure TToolBarExControlTest.TestInheritsToolBarTypeKey;
var TB: TTyToolBarExAccess;
begin
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  AssertEquals('inherits TyToolBar typeKey', 'TyToolBar', TB.StyleTypeKey);
end;

procedure TToolBarExControlTest.TestNoOverflowWhenAllFit;
var TB: TTyToolBarExAccess;
begin
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.Indent := 4;
  TB.ButtonSpacing := 2;
  TB.ButtonHeight := 24;
  TB.Width := 300;

  MakeBtn(TB, 60);
  MakeBtn(TB, 60);
  TB.ForceLayout;

  AssertEquals('nothing overflows', 0, TB.OverflowCount);
  AssertFalse('no chevron shown', TB.OverflowVisible);
end;

procedure TToolBarExControlTest.TestTrailingButtonsOverflow;
var
  TB: TTyToolBarExAccess;
  B1, B2, B3, B4: TTyButton;
begin
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.Indent := 0;
  TB.ButtonSpacing := 0;
  TB.ButtonHeight := 24;
  TB.Width := 200;   // avail - chevron(30) = 170

  B1 := MakeBtn(TB, 60);
  B2 := MakeBtn(TB, 60);
  B3 := MakeBtn(TB, 60);   // 3rd (180) exceeds 170 -> overflow
  B4 := MakeBtn(TB, 60);
  TB.ForceLayout;

  // 4x60 = 240 > 200 -> overflow. 2 lead fit (120 <= 170), 2 go to overflow.
  AssertEquals('two overflow', 2, TB.OverflowCount);
  AssertTrue('chevron shown', TB.OverflowVisible);
  AssertTrue('B1 stays visible', B1.Visible);
  AssertTrue('B2 stays visible', B2.Visible);
  AssertFalse('B3 hidden into overflow', B3.Visible);
  AssertFalse('B4 hidden into overflow', B4.Visible);
end;

procedure TToolBarExControlTest.TestWiderBarRestoresHiddenButtons;
var
  TB: TTyToolBarExAccess;
  B1, B2, B3: TTyButton;
begin
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.Indent := 0;
  TB.ButtonSpacing := 0;
  TB.ButtonHeight := 24;

  B1 := MakeBtn(TB, 60);
  B2 := MakeBtn(TB, 60);
  B3 := MakeBtn(TB, 60);

  // Narrow first -> overflow.
  TB.Width := 120;
  TB.ForceLayout;
  AssertTrue('some overflow when narrow', TB.OverflowCount > 0);
  AssertFalse('B3 hidden when narrow', B3.Visible);

  // Widen so all three (180) fit -> the hidden button must come back.
  TB.Width := 400;
  TB.ForceLayout;
  AssertEquals('no overflow when wide', 0, TB.OverflowCount);
  AssertFalse('chevron gone', TB.OverflowVisible);
  AssertTrue('B1 visible', B1.Visible);
  AssertTrue('B2 visible', B2.Visible);
  AssertTrue('B3 restored visible', B3.Visible);
end;

procedure TToolBarExControlTest.TestChevronIsNoDesignVisible;
var
  TB: TTyToolBarExAccess;
  i: Integer;
  more: TControl;
begin
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.Width := 100;

  MakeBtn(TB, 80);
  MakeBtn(TB, 80);   // force overflow -> the chevron button is created
  TB.ForceLayout;
  AssertTrue('chevron shown', TB.OverflowVisible);

  // Find the chevron child (the one that is NOT a caption-less content button) — it is the
  // only child carrying csNoDesignVisible.
  more := nil;
  for i := 0 to TB.ControlCount - 1 do
    if csNoDesignVisible in TB.Controls[i].ControlStyle then
      more := TB.Controls[i];
  AssertNotNull('a csNoDesignVisible chevron exists', more);
end;

procedure TToolBarExControlTest.TestChevronNotInOverflowSet;
var
  TB: TTyToolBarExAccess;
begin
  // Even when many buttons overflow, the internal chevron must never be counted as an
  // overflow content button (it is skipped in the layout scan).
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.Indent := 0;
  TB.ButtonSpacing := 0;
  TB.ButtonHeight := 24;
  TB.Width := 100;

  MakeBtn(TB, 80);
  MakeBtn(TB, 80);
  MakeBtn(TB, 80);
  TB.ForceLayout;
  // 3 content buttons, avail-chevron = 70 -> only 1 lead fits -> 2 overflow (not 3, the
  // chevron is not a content button).
  AssertEquals('overflow excludes the chevron', 2, TB.OverflowCount);
end;

procedure TToolBarExControlTest.TestWrapableSkipsOverflow;
var
  TB: TTyToolBarExAccess;
begin
  // With Wrapable=True the base wrapping layout runs and NO chevron is used, exactly like
  // TTyToolBar (the overflow path is bypassed).
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := True;
  TB.Indent := 4;
  TB.ButtonSpacing := 2;
  TB.ButtonHeight := 24;
  TB.Width := 100;   // narrow enough that non-wrapping would overflow

  MakeBtn(TB, 60);
  MakeBtn(TB, 60);
  MakeBtn(TB, 60);
  TB.ForceLayout;

  AssertEquals('wrapping never overflows', 0, TB.OverflowCount);
  AssertFalse('wrapping shows no chevron', TB.OverflowVisible);
end;

procedure TToolBarExControlTest.TestWrapableGeometryIsTheBaseSolvers;
var
  TB: TTyToolBarExAccess;
  B1, B2, B3: TTyButton;
begin
  { TestWrapableSkipsOverflow proves the chevron path is BYPASSED when Wrapable=True. It does
    not prove what the buttons then do -- so a change to the base solver could move every tool
    on every Ex bar and nothing here would notice. This subclass overrides AlignControls
    WHOLESALE and reaches the base only through that one `inherited` call, which is exactly the
    seam that has been missed in this file before.

    The widths are chosen to land on the wrap rule's BOUNDARY, so this also pins the comparison
    itself through the subclass: bar 100, indent 4 -> the usable edge is 96. B2 ends at
    4+46+2+44 = 96 exactly. The rule is `>`, so 96 does NOT wrap and B2 stays on row 1 at
    x = 4+46+2 = 52; a rule of `>=` would drop it to row 2 at the indent. B3 then genuinely
    overflows (98+60 = 158) and opens row 2.

    Tops are asserted as a DIFFERENCE, never as an absolute: the first row starts at
    ContentPadY, a theme token (--toolbar-pad-y) whose value is not this test's business. The
    difference is ButtonHeight + ButtonSpacing = 26 and is pure layout arithmetic. }
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := True;
  TB.Indent := 4;
  TB.ButtonSpacing := 2;
  TB.ButtonHeight := 24;
  TB.Width := 100;

  B1 := MakeBtn(TB, 46);
  B2 := MakeBtn(TB, 44);
  B3 := MakeBtn(TB, 60);
  TB.ForceLayout;

  AssertEquals('b1 starts at the indent', 4, B1.Left);
  AssertEquals('b2 ends exactly ON the usable edge, so it does NOT wrap', 52, B2.Left);
  AssertEquals('b2 shares b1''s row', B1.Top, B2.Top);
  AssertEquals('b3 overflows and restarts at the indent', 4, B3.Left);
  AssertEquals('b3 is one row down: buttonHeight + spacing', 26, B3.Top - B1.Top);
  AssertEquals('wrapping still never overflows', 0, TB.OverflowCount);
end;

procedure TToolBarExControlTest.TestFreedChildDropsFromOverflow;
var
  TB: TTyToolBarExAccess;
  B3: TTyButton;
begin
  // A freed overflow child must be removed from the per-child overflow assignment
  // (Notification/opRemove), leaving no dangling pointer.
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.Indent := 0;
  TB.ButtonSpacing := 0;
  TB.ButtonHeight := 24;
  TB.Width := 100;

  MakeBtn(TB, 80);
  MakeBtn(TB, 80);
  B3 := MakeBtn(TB, 80);
  TB.ForceLayout;
  AssertTrue('B3 is in overflow', TB.OverflowCount >= 1);

  B3.Free;   // fires Notification(opRemove) on the bar
  AssertTrue('overflow count dropped by the freed child',
    TB.OverflowCount <= 1);   // was 2 (B2,B3); B3 removed -> 1
end;

procedure TToolBarExControlTest.TestSteadyRelayoutDoesNotReshowOverflow;
var
  TB: TTyToolBarExAccess;
  B3, B4: TCountingButton;
  i: Integer;
begin
  // A steady re-layout (nothing changed) must leave the overflow buttons hidden WITHOUT
  // toggling them back on first. Re-showing an overflow button every pass is what invalidated
  // the preferred size each time and made the real GUI abort with an InvalidatePreferredSize
  // loop. Here we count hidden->visible transitions on the two overflow buttons across a second
  // layout: it must be zero.
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.Indent := 0;
  TB.ButtonSpacing := 0;
  TB.ButtonHeight := 24;
  TB.Width := 200;   // avail - chevron(30) = 170

  // Two lead buttons fit (120 <= 170); the last two overflow.
  MakeBtn(TB, 60);
  MakeBtn(TB, 60);
  B3 := TCountingButton.Create(FForm); B3.Parent := TB; B3.Width := 60;
  B4 := TCountingButton.Create(FForm); B4.Parent := TB; B4.Width := 60;

  TB.ForceLayout;                       // initial: B3/B4 pushed to overflow (hidden)
  AssertFalse('B3 hidden after first layout', B3.Visible);
  AssertFalse('B4 hidden after first layout', B4.Visible);

  B3.ShowCount := 0;
  B4.ShowCount := 0;
  for i := 1 to 3 do TB.ForceLayout;    // steady re-layouts: overflow set is unchanged

  AssertEquals('B3 never re-shown during steady re-layout', 0, B3.ShowCount);
  AssertEquals('B4 never re-shown during steady re-layout', 0, B4.ShowCount);
  AssertFalse('B3 still hidden', B3.Visible);
  AssertFalse('B4 still hidden', B4.Visible);
end;

procedure TToolBarExControlTest.TestSpaceHolderIsNotGivenTheGhostVariant;
var
  TB: TTyToolBarExAccess;
  cmd, sep: TTyToolButton;
begin
  { This override keeps its OWN copy of the base's flat/ghost rule (it never calls
    ApplyToButton), so it needs its own copy of the space-holder exception too — a tbsSeparator
    resolves the 'TyToolSeparator' key, where a 'ghost' variant no skin defines is meaningless
    and leaves a StyleClass on a control the host never styled. The Ex bar has already been the
    place where one copy of this rule was fixed and the other was not. }
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.Width := 300;
  AssertTrue('the bar is flat (or this proves nothing)', TB.Flat);

  cmd := TTyToolButton.Create(FForm); cmd.Parent := TB; cmd.Width := 40;
  sep := TTyToolButton.Create(FForm); sep.Parent := TB; sep.Style := tbsSeparator;
  TB.ForceLayout;

  AssertEquals('a command tool button DOES take the flat variant', 'ghost', cmd.StyleClass);
  AssertEquals('a space holder is left alone', '', sep.StyleClass);
end;

procedure TToolBarExControlTest.TestOverflowFitUsesFlooredWidths;
var
  TB: TTyToolBarExAccess;
  B1, B2, B3: TTyToolButton;
  i: Integer;
begin
  { The base bar's ButtonWidth floor must reach the OVERFLOW fit too: the decision has to be
    made over the widths the buttons are actually laid out at, or a floored button would be
    judged to fit by its narrower natural width and then be drawn overlapping the chevron. }
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.Indent := 0;
  TB.ButtonSpacing := 0;
  TB.ButtonHeight := 24;
  TB.Width := 200;   // avail - chevron(30) = 170

  for i := 1 to 3 do
  begin
    with TTyToolButton.Create(FForm) do
    begin
      Parent := TB;
      Width := 30;
    end;
  end;
  B1 := TTyToolButton(TB.Controls[0]);
  B2 := TTyToolButton(TB.Controls[1]);
  B3 := TTyToolButton(TB.Controls[2]);

  TB.ForceLayout;
  AssertEquals('3x30 = 90 fits a 200 bar with room to spare', 0, TB.OverflowCount);

  TB.ButtonWidth := 80;   // floored: 3x80 = 240 > 200; 2 fit in avail-chevron (160 <= 170)
  TB.ForceLayout;
  AssertEquals('the fit is decided over the FLOORED widths', 1, TB.OverflowCount);
  AssertEquals('and the lead buttons are laid out at the floor', 80, B1.Width);
  AssertEquals('...both of them', 80, B2.Width);
  AssertFalse('the third went to the overflow', B3.Visible);

  TB.ButtonWidth := 0;    // floor off: everything fits again, widths restored
  TB.ForceLayout;
  AssertEquals('no overflow once the floor is lowered', 0, TB.OverflowCount);
  AssertEquals('and the natural width comes back', 30, B1.Width);
end;

{ ── #233: the fit counts what the row takes ────────────────────────────────────
  The tools are placed with ButtonSpacing between them and the chevron sits Indent in from
  the right edge. The fit added up the widths alone, so the last tool it kept could reach
  under the chevron. }
procedure TToolBarExControlTest.TestNoToolReachesUnderTheChevronForTheSpacing;
var
  TB: TTyToolBarExAccess;
  B: array[1..5] of TTyButton;
  i, chevronLeft, lastRight: Integer;
begin
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.Indent := 0;
  TB.ButtonSpacing := 10;
  TB.ButtonHeight := 24;
  TB.Width := 200;   // the chevron starts at 170
  for i := 1 to 5 do B[i] := MakeBtn(TB, 50);
  TB.ForceLayout;

  AssertTrue('setup: the bar overflows', TB.OverflowVisible);
  chevronLeft := TB.ClientWidth - 30;
  lastRight := 0;
  for i := 1 to 5 do
    if B[i].Visible then lastRight := B[i].Left + B[i].Width;
  AssertTrue(Format('the last tool ends before the chevron (%d against %d)', [lastRight, chevronLeft]),
    lastRight <= chevronLeft);
  // 50 + 10 + 50 + 10 + 50 = 170 fits exactly; the widths alone (150) had room to spare anyway
  AssertEquals('three stay, two overflow', 2, TB.OverflowCount);
  TB.ButtonSpacing := 11;   // now the third would end at 172
  TB.ForceLayout;
  AssertEquals('one px of spacing more: two stay, three overflow', 3, TB.OverflowCount);
end;

procedure TToolBarExControlTest.TestNoToolReachesUnderTheChevronForTheIndent;
var
  TB: TTyToolBarExAccess;
  B: array[1..5] of TTyButton;
  i, chevronLeft, lastRight: Integer;
begin
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.Indent := 8;
  TB.ButtonSpacing := 0;
  TB.ButtonHeight := 24;
  TB.Width := 180;   // the chevron starts at 180 - 30 - 8 = 142
  for i := 1 to 5 do B[i] := MakeBtn(TB, 46);
  TB.ForceLayout;

  AssertTrue('setup: the bar overflows', TB.OverflowVisible);
  chevronLeft := TB.ClientWidth - 30 - 8;
  lastRight := 0;
  for i := 1 to 5 do
    if B[i].Visible then lastRight := B[i].Left + B[i].Width;
  // three would end at 8 + 138 = 146, four px under the chevron
  AssertTrue(Format('the last tool ends before the chevron (%d against %d)', [lastRight, chevronLeft]),
    lastRight <= chevronLeft);
  AssertEquals('two stay, three overflow', 3, TB.OverflowCount);
end;

procedure TToolBarExControlTest.TestARowThatExactlyFitsNeedsNoChevron;
var
  TB: TTyToolBarExAccess;
  i: Integer;
begin
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.Indent := 0;
  TB.ButtonSpacing := 10;
  TB.ButtonHeight := 24;
  TB.Width := 200;
  for i := 1 to 3 do MakeBtn(TB, 60);   // 60 + 10 + 60 + 10 + 60 = 200
  TB.ForceLayout;
  AssertEquals('all three fit: the last one has no spacing after it', 0, TB.OverflowCount);
  AssertFalse('so no chevron', TB.OverflowVisible);
end;

procedure TToolBarExControlTest.TestARowTooWideForItsSpacingOverflows;
var
  TB: TTyToolBarExAccess;
  i: Integer;
begin
  TB := TTyToolBarExAccess.Create(FForm);
  TB.Parent := FForm;
  TB.Font.PixelsPerInch := 96;
  TB.Align := alNone;
  TB.Wrapable := False;
  TB.Indent := 0;
  TB.ButtonSpacing := 10;
  TB.ButtonHeight := 24;
  TB.Width := 199;
  for i := 1 to 3 do MakeBtn(TB, 60);   // the widths are 180, the row is 200
  TB.ForceLayout;
  AssertTrue('one px short of the row: it overflows', TB.OverflowVisible);
  AssertTrue('and a tool went into the overflow', TB.OverflowCount >= 1);
end;

{ ---- #777 ---- }

type
  TComponentAccess = class(TComponent);

{ What the form is written as, and which of the tools T1 to T4 it says are hidden. }
function WrittenHidden(AForm: TForm; out AText: string): string;
var
  bin: TMemoryStream;
  txt: TStringStream;
  lines: TStringList;
  i: Integer;
  name: string;
begin
  bin := TMemoryStream.Create;
  txt := TStringStream.Create('');
  lines := TStringList.Create;
  try
    bin.WriteComponent(AForm);
    bin.Position := 0;
    ObjectBinaryToText(bin, txt);
    AText := txt.DataString;
    lines.Text := AText;
    Result := '';
    name := '';
    for i := 0 to lines.Count - 1 do
      if Pos('object ', Trim(lines[i])) = 1 then name := Copy(Trim(lines[i]), 8, 2)
      else if Trim(lines[i]) = 'Visible = False' then Result := Result + name + ' ';
  finally
    lines.Free;
    txt.Free;
    bin.Free;
  end;
end;

{ A form with a bar of four tools of 60 px. }
function MakeToolForm(AForm: TForm; AWidth: Integer): TTyToolBarExAccess;
var
  i: Integer;
begin
  Result := TTyToolBarExAccess.Create(AForm);
  Result.Name := 'Bar';
  Result.Parent := AForm;
  Result.Font.PixelsPerInch := 96;
  Result.Align := alNone;
  Result.Indent := 0;
  Result.ButtonSpacing := 0;
  Result.Width := AWidth;
  for i := 1 to 4 do
    with TTyButton.Create(AForm) do
    begin
      Name := 'T' + IntToStr(i);
      Width := 60;
      Parent := Result;
    end;
  Result.ForceLayout;
end;

{ The bar hid the tools that do not fit by their Visible in the designer, too, and there that is
  written into the form: opened again they were gone. }
procedure TToolBarExControlTest.TestTheDesignerLeavesVisibleAlone;
var
  bar: TTyToolBarExAccess;
  first, txt: string;
  opened: TForm;
  bin: TMemoryStream;

  function Tool(AIndex: Integer): TControl;
  begin
    Result := FForm.FindComponent('T' + IntToStr(AIndex)) as TControl;
  end;

  procedure Resize_(AWidth: Integer);
  begin
    bar.Width := AWidth;
    bar.ForceLayout;
  end;

begin
  TComponentAccess(FForm).SetDesigning(True, True);
  bar := MakeToolForm(FForm, 200);
  AssertEquals('none is written as hidden', '', WrittenHidden(FForm, first));
  AssertTrue('the chevron says that some do not fit', bar.OverflowVisible);
  AssertEquals('those start at the end of the bar, not under the chevron', 200, Tool(3).Left);
  AssertEquals('one after the other', 260, Tool(4).Left);
  AssertEquals('on the same row', Tool(1).Top, Tool(4).Top);
  Resize_(500);
  AssertFalse('wide enough: no chevron', bar.OverflowVisible);
  AssertEquals('and they are on the bar', 120, Tool(3).Left);
  AssertEquals('both of them', 180, Tool(4).Left);
  Resize_(70);
  Resize_(200);
  WrittenHidden(FForm, txt);
  AssertEquals('there and back it is written as it was', first, txt);
  bar.Wrapable := True;
  bar.ForceLayout;
  AssertEquals('wrapping', '', WrittenHidden(FForm, txt));
  bar.Wrapable := False;
  bar.ForceLayout;

  Tool(3).Visible := False;   // in the Object Inspector
  Resize_(500);
  Resize_(200);
  AssertEquals('one hidden there is, and stays so', 'T3 ', WrittenHidden(FForm, txt));
  AssertEquals('it takes no place', 120, Tool(4).Left);

  RegisterClasses([TTyToolBarExAccess, TTyButton]);
  opened := TForm.CreateNew(nil);
  bin := TMemoryStream.Create;
  try
    bin.WriteComponent(FForm);
    bin.Position := 0;
    bin.ReadComponent(opened);
    bar := opened.FindComponent('Bar') as TTyToolBarExAccess;
    bar.Width := 150;
    bar.ForceLayout;
    AssertTrue('the program shows the chevron', bar.OverflowVisible);
    AssertEquals('with those that do not fit', 1, bar.OverflowCount);
    AssertFalse('as hidden there as ever', (opened.FindComponent('T4') as TControl).Visible);
  finally
    bin.Free;
    opened.Free;
  end;
end;

{ ---- TToolBarExFlyoutTest ---- }

type
  { Counts the times it was on the bar and showing while its parent changed. }
  TReturningTool = class(TTySpeedButton)
  protected
    procedure SetParent(NewParent: TWinControl); override;
  public
    ShownOnBar: Integer;
  end;

  { The OnClick of one tool: writes down that it ran. Not the tool's own, which may be freed. }
  TToolCommand = class(TComponent)
  public
    Log: ^string;
    procedure Run(Sender: TObject);
  end;

procedure TToolCommand.Run(Sender: TObject);
begin
  Log^ := Log^ + IntToStr(Tag);
end;

procedure TReturningTool.SetParent(NewParent: TWinControl);
begin
  inherited SetParent(NewParent);
  if (NewParent is TTyToolBarEx) and Visible then Inc(ShownOnBar);
end;

procedure TToolBarExFlyoutTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(20000, 100, 420, 200);
end;

procedure TToolBarExFlyoutTest.TearDown;
begin
  EndMonitorScale;
  FreeAndNil(FForm);
end;

{ 300 px with room for three of eight tools of 66 px. The fourth would fit where the overflow
  button is, which is what #668 took. }
procedure TToolBarExFlyoutTest.MakeBar(AToolWidth: Integer);
var
  i: Integer;
begin
  FBar := TTyToolBarEx.Create(FForm);
  FBar.Parent := FForm;
  FBar.Align := alNone;
  FBar.SetBounds(0, 50, 300, 32);
  for i := 0 to High(FTools) do
  begin
    FTools[i] := TReturningTool.Create(FForm);
    FTools[i].Parent := FBar;
    FTools[i].Left := i * 70;
    FTools[i].Width := AToolWidth;
    FTools[i].Caption := IntToStr(i);
  end;
  FForm.Show;
end;

function TToolBarExFlyoutTest.Shown: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(FTools) do
    if FTools[i].Visible then Result := Result + IntToStr(i);
  if FBar.OverflowVisible then Result := Result + ' and the button';
end;

function TToolBarExFlyoutTest.Flyout: TTyPopupSurface;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to FBar.ComponentCount - 1 do
    if FBar.Components[i] is TTyPopupSurface then Result := TTyPopupSurface(FBar.Components[i]);
end;

procedure TToolBarExFlyoutTest.Open;
var
  i: Integer;
begin
  for i := 0 to FBar.ControlCount - 1 do
    if FBar.Controls[i].ClassType = TTyGlyphButton then
    begin
      TTyGlyphButton(FBar.Controls[i]).Click;
      Break;
    end;
  AssertTrue('setup: the flyout is up', (Flyout <> nil) and Flyout.Visible);
end;

procedure TToolBarExFlyoutTest.Close;
begin
  Flyout.ClosePopup;
end;

procedure TToolBarExFlyoutTest.TestTheBarIsAsBeforeOnceTheFlyoutIsClosed;
var
  turn, i, w: Integer;
begin
  { 80 px is the width that never went wrong. }
  for w := 0 to 1 do
  begin
    if w = 0 then MakeBar(66) else MakeBar(80);
    AssertEquals('setup', '012 and the button', Shown);
    AssertEquals('setup: the others are in the overflow', 5, FBar.OverflowCount);
    for turn := 1 to 2 do
    begin
      Open;
      for i := 3 to 7 do
        AssertSame(Format('tool %d is in the flyout', [i]), TWinControl(Flyout), FTools[i].Parent);
      Close;
      AssertEquals(Format('closed %d time(s)', [turn]), '012 and the button', Shown);
      AssertEquals('the others are in the overflow again', 5, FBar.OverflowCount);
      for i := 3 to 7 do
        AssertSame(Format('tool %d is back', [i]), TWinControl(FBar), FTools[i].Parent);
    end;
    FreeAndNil(FBar);
    for i := 0 to High(FTools) do FreeAndNil(FTools[i]);
  end;
end;

procedure TToolBarExFlyoutTest.TestAWiderBarStillShowsTheToolsAfterwards;
begin
  MakeBar(66);
  Open;
  Close;
  FBar.Width := 700;
  AssertEquals('room for all of them', '01234567', Shown);
  FBar.Width := 300;
  AssertEquals('and as before', '012 and the button', Shown);
end;

{ #783: the bar knows the tools in the overflow as hidden by itself. Wrapping, it has no overflow: it
  forgot them, and nothing showed them again. }
procedure TToolBarExFlyoutTest.TestTurnedToWrappingTheBarShowsAllTools;
begin
  MakeBar(66);
  FTools[1].Visible := False;
  AssertEquals('setup', '023 and the button', Shown);
  FBar.Wrapable := True;
  AssertEquals('all but the one the application has hidden', '0234567', Shown);
  AssertTrue('in several rows', FTools[7].Top > FTools[0].Top);
  AssertEquals('none is in the overflow', 0, FBar.OverflowCount);
  FBar.Wrapable := False;
  AssertEquals('no longer wrapping', '023 and the button', Shown);
  AssertEquals('the others are in the overflow', 4, FBar.OverflowCount);
  FBar.Width := 700;
  AssertEquals('room for all of them', '0234567', Shown);
end;

procedure TToolBarExFlyoutTest.TestTurnedToWrappingWhileTheFlyoutIsUp;
begin
  MakeBar(66);
  Open;
  FTools[5].Visible := False;
  FBar.Wrapable := True;
  AssertSame('it is in use', TWinControl(Flyout), FTools[7].Parent);
  AssertFalse('one the application hid there stays hidden', FTools[5].Visible);
  Close;
  AssertSame('back on the bar', TWinControl(FBar), FTools[7].Parent);
  AssertEquals('they show there', '0123467', Shown);
  AssertTrue('in several rows', FTools[7].Top > FTools[0].Top);
  FBar.Wrapable := False;
  AssertEquals('no longer wrapping', '012 and the button', Shown);
end;

procedure TToolBarExFlyoutTest.FreeTheOther(Sender: TObject);
begin
  if Sender = FTools[7] then FreeAndNil(FTools[3]) else FreeAndNil(FTools[7]);
end;

procedure TToolBarExFlyoutTest.TestAToolFreedAsTheBarTurnsToWrapping;
var
  i: Integer;
begin
  MakeBar(66);
  FTools[3].AddHandlerOnVisibleChanged(@FreeTheOther);
  FTools[7].AddHandlerOnVisibleChanged(@FreeTheOther);
  FBar.Wrapable := True;
  AssertTrue('setup: one is gone', (FTools[3] = nil) <> (FTools[7] = nil));
  for i := 0 to High(FTools) do
    if FTools[i] <> nil then AssertTrue(Format('tool %d shows', [i]), FTools[i].Visible);
end;

{ Losing the focus closes it too, once more after a pick has. }
procedure TToolBarExFlyoutTest.TestClosedTwice;
begin
  MakeBar(66);
  Open;
  Close;
  Close;
  AssertEquals('the same', '012 and the button', Shown);
  AssertEquals('the overflow is still known', 5, FBar.OverflowCount);
end;

procedure TToolBarExFlyoutTest.TestAToolTheApplicationHidInTheFlyoutStaysHidden;
begin
  MakeBar(66);
  Open;
  FTools[5].Visible := False;
  Close;
  AssertEquals('the button is there for the others', '012 and the button', Shown);
  AssertEquals('which are four', 4, FBar.OverflowCount);
  FBar.Width := 700;
  AssertEquals('hidden by the application, so it stays hidden', '0123467', Shown);
end;

procedure TToolBarExFlyoutTest.TestNoToolShowsOnTheBarAsItComesBack;
var
  i: Integer;
begin
  MakeBar(66);
  Open;
  for i := 0 to High(FTools) do TReturningTool(FTools[i]).ShownOnBar := 0;
  Close;
  for i := 3 to 7 do
    AssertEquals(Format('tool %d', [i]), 0, TReturningTool(FTools[i]).ShownOnBar);
end;

procedure TToolBarExFlyoutTest.TestTheToolsKeepTheirSizeOnAMonitorOfAnotherScale;
var
  w, h, room: Integer;
begin
  { The flyout is made at the primary monitor's scale: it is made before it has a place. }
  if not BeginMonitorScale(96) then Exit;
  MakeBar(66);
  Open;
  Close;
  ChangeMonitorScale(144);
  ScaleFormToMonitor(FForm);
  AssertEquals('setup', '012 and the button', Shown);
  w := FTools[7].Width;
  h := FTools[0].Height;
  AssertEquals('setup: a tool at the form''s scale', 99, w);
  Open;
  AssertEquals('in the flyout', w, FTools[7].Width);
  AssertEquals('as high as on the bar', h, FTools[7].Height);
  AssertEquals('its font', 144, FTools[7].Font.PixelsPerInch);
  room := Flyout.ClientWidth - FTools[7].Width;
  AssertEquals('the flyout is as wide as the tool and its margins', 2 * 6, room);
  Close;
  AssertEquals('back on the bar', w, FTools[7].Width);
  AssertEquals('the bar is as before', '012 and the button', Shown);
end;

{ The flyout gives all of them the width of the widest. }
procedure TToolBarExFlyoutTest.TestEachToolComesBackAtItsOwnWidth;
var
  i: Integer;
begin
  MakeBar(66);
  for i := 3 to 7 do FTools[i].Width := 60 + i * 10;
  AssertEquals('setup', '012 and the button', Shown);
  Open;
  AssertEquals('setup: as wide as the widest', 130, FTools[3].Width);
  FTools[6].Width := 97;
  Close;
  for i := 3 to 7 do
    if i = 6 then AssertEquals('as wide as the application made it there', 97, FTools[i].Width)
    else AssertEquals(Format('tool %d', [i]), 60 + i * 10, FTools[i].Width);
end;

{ Two the application has hidden stay on the bar while the others leave it and come back. }
procedure TToolBarExFlyoutTest.TestTheToolsKeepTheirOrder;
var
  i, turn: Integer;
begin
  MakeBar(66);
  FBar.Width := 700;
  FTools[5].Visible := False;
  FTools[7].Visible := False;
  FBar.Width := 300;
  AssertEquals('setup: the two are not in the overflow', 3, FBar.OverflowCount);
  { The third time one of them is freed there, and the places after it move up. }
  for turn := 1 to 3 do
  begin
    Open;
    if turn = 3 then FreeAndNil(FTools[3]);
    Close;
  end;
  FTools[5].Visible := True;
  FTools[7].Visible := True;
  FBar.Width := 700;
  for i := 5 to 7 do
    AssertTrue(Format('tool %d is right of the one before it (%d, %d)',
      [i, FTools[i - 1].Left, FTools[i].Left]), FTools[i].Left > FTools[i - 1].Left);
  AssertTrue('and the first of them right of those that stayed', FTools[4].Left > FTools[2].Left);
end;

procedure TToolBarExFlyoutTest.TestAToolTheApplicationMovedAwayStaysThere;
begin
  MakeBar(66);
  Open;
  FTools[4].Parent := FForm;
  Close;
  AssertSame('where the application put it', TWinControl(FForm), FTools[4].Parent);
  AssertTrue('and showing there', FTools[4].Visible);
  AssertFalse('its OnClick is its own again', Assigned(FTools[4].OnClick));
  AssertEquals('the others are back', 4, FBar.OverflowCount);
end;

{ The tools in the flyout are not on the form that is scaled then. }
procedure TToolBarExFlyoutTest.TestTheFormScaledWhileTheFlyoutIsUp;
begin
  if not BeginMonitorScale(96) then Exit;
  MakeBar(66);
  Open;
  ChangeMonitorScale(144);
  ScaleFormToMonitor(FForm);
  Close;
  AssertEquals('one that stayed', 99, FTools[0].Width);
  AssertEquals('one that comes back', 99, FTools[7].Width);
  AssertEquals('its font', 144, FTools[7].Font.PixelsPerInch);
  AssertEquals('the bar is as before', '012 and the button', Shown);
  FBar.Width := 1000;
  AssertEquals('all of them', '01234567', Shown);
  AssertEquals('at that size', 99, FTools[7].Width);
end;

{ Nothing comes back that would make the bar lay itself out. }
procedure TToolBarExFlyoutTest.TestTheToolsFreedInTheFlyout;
var
  i: Integer;
begin
  MakeBar(66);
  Open;
  for i := 3 to 7 do FreeAndNil(FTools[i]);
  Close;
  AssertFalse('no overflow, no button', FBar.OverflowVisible);
  AssertEquals('nothing in it', 0, FBar.OverflowCount);
end;

{ #670: the flyout wraps the OnClick of the tools in it and gives each its own back. }
procedure TToolBarExFlyoutTest.TestAToolFreedInTheFlyoutLeavesTheOthersTheirClicks;
var
  i: Integer;
  c: TToolCommand;
begin
  MakeBar(66);
  for i := 0 to High(FTools) do
  begin
    c := TToolCommand.Create(FForm);
    c.Tag := i;
    c.Log := @FClicks;
    FTools[i].OnClick := @c.Run;
  end;
  Open;
  FreeAndNil(FTools[4]);
  FTools[5].Click;
  AssertEquals('clicked in the flyout', '5', FClicks);
  Close;
  FTools[3].Click;
  FTools[6].Click;
  FTools[7].Click;
  AssertEquals('and back on the bar', '5367', FClicks);
end;

{ Only the bar itself can hear of it then. }
procedure TToolBarExFlyoutTest.TestAToolNobodyOwnsFreedInTheFlyout;
var
  t: TTySpeedButton;
begin
  MakeBar(66);
  t := TTySpeedButton.Create(nil);
  t.Parent := FBar;
  t.Left := 1000;
  t.Width := 66;
  AssertEquals('setup: in the overflow with the others', 6, FBar.OverflowCount);
  Open;
  t.Free;
  Close;
  AssertEquals('the others', 5, FBar.OverflowCount);
  AssertEquals('are as before', '012 and the button', Shown);
end;

{ Their least width goes by the scale of their font, which they take from where they are put. }
procedure TToolBarExFlyoutTest.TestToolsAsWideAsTheirCaptionsScaledWhileTheFlyoutIsUp;
var
  i: Integer;
begin
  if not BeginMonitorScale(96) then Exit;
  MakeBar(10);
  for i := 0 to High(FTools) do FTools[i].Caption := 'Properties';
  FBar.Width := 301;
  AssertFalse('setup: they do not all fit', FTools[7].Visible);
  AssertTrue('setup: one does', FTools[0].Visible);
  Open;
  ChangeMonitorScale(144);
  ScaleFormToMonitor(FForm);
  Close;
  AssertEquals('as wide as one that stayed', FTools[0].Width, FTools[7].Width);
end;

{ #759: a control with AutoSize keeps its height in the flyout as on the bar. LCL's label, which
  unlike the library's has no Constraints.MinHeight to say how high it is. }
procedure TToolBarExFlyoutTest.TestATallLabelInTheFlyoutDoesNotCoverTheToolBelow;
var
  l: TLabel;
  i, after: Integer;
begin
  MakeBar(66);
  l := TLabel.Create(FForm);
  l.Font.Height := -40;
  l.Caption := 'Tall';
  { It has its size from the bar, where there is room for it at first. }
  FForm.Width := 1000;
  FBar.Width := 900;
  l.AutoSize := True;
  l.Parent := FBar;
  FBar.SetControlIndex(l, 5);
  Application.ProcessMessages;
  AssertTrue('setup: it is on the bar', l.Visible);
  FBar.Width := 300;
  Application.ProcessMessages;
  AssertFalse('setup: it is in the overflow', l.Visible);
  Open;
  Application.ProcessMessages;
  AssertSame('setup: and now in the flyout', TWinControl(Flyout), l.Parent);
  AssertTrue(Format('setup: higher than the tools (%d)', [l.Height]), l.Height > FBar.ButtonHeight);
  after := 0;
  for i := 0 to High(FTools) do
    if (FTools[i].Parent = Flyout) and (FTools[i].Top > l.Top) then
    begin
      Inc(after);
      AssertTrue(Format('tool %d starts at %d, the label ends at %d',
        [i, FTools[i].Top, l.Top + l.Height]), FTools[i].Top >= l.Top + l.Height);
    end;
  AssertTrue('setup: there are tools below it', after > 0);
end;

procedure TToolBarExFlyoutTest.FreeTheBar(Sender: TObject);
begin
  FClicks := FClicks + 'F';
  FreeAndNil(FBar);
end;

procedure TToolBarExFlyoutTest.RunTheOther(Sender: TObject);
begin
  FClicks := FClicks + 'O';
  FTools[5].Click;
end;

{ #770: the bar queued a call on itself after the tool's OnClick, freed by that or not. Also where
  one tool's OnClick runs another's. }
procedure TToolBarExFlyoutTest.TestAToolThatFreesTheBar;
var
  byAnother: Boolean;
begin
  for byAnother := False to True do
  begin
    TearDown;
    SetUp;
    FClicks := '';
    MakeBar(66);
    FTools[5].OnClick := @FreeTheBar;
    FTools[6].OnClick := @RunTheOther;
    Open;
    BeginPoison;
    try
      if byAnother then FTools[6].Click else FTools[5].Click;
      Application.ProcessMessages;
      AssertEquals('it ran', BoolToStr(byAnother, 'OF', 'F'), FClicks);
      AssertNull('and freed the bar', FBar);
      AssertSame('the tool is where the bar was', TWinControl(FForm), FTools[5].Parent);
    finally
      EndPoison;
    end;
  end;
end;

initialization
  RegisterTest(TToolBarExOverflowTest);
  RegisterTest(TToolBarExControlTest);
  RegisterTest(TToolBarExFlyoutTest);
end.
