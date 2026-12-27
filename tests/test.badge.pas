unit test.badge;
{$mode objfpc}{$H+}
interface
uses
  {$IFDEF LCLWin32} Windows, {$ENDIF}
  Classes, SysUtils, Types, TypInfo, Graphics, Forms, Controls, ExtCtrls, StdCtrls, LMessages,
  fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Controller, tyControls.Badge, tyControls.Button, tyControls.Divider,
  tyControls.Types, tyControls.Panel, tyControls.ToolBar, tyControls.ToolBarEx,
  tyControls.ToolGroupPanel, tyControls.ControlBar, tyControls.CoolBar, tyControls.Accordion,
  tyControls.StackPanel, tyControls.FlowPanel, tyControls.TyLabel, tyControls.RelativePanel, tyControls.PageScroller, tyControls.StatusBar,
  tyControls.CheckBox, tyControls.Edit, tyControls.GroupBox;

type
  { Pure rules / geometry: plain integers in, plain values out — no control, no
    handle, no theme. }
  TTyBadgeRulesTest = class(TTestCase)
  published
    procedure TestTextMirrorsButtonCap;
    procedure TestTextNotClampedBelowZero;
    procedure TestDotHasNoText;
    procedure TestVisibleZeroRule;
    procedure TestSizeSingleGlyphIsCircle;
    procedure TestSizeWideTextKeepsPillHeight;
    procedure TestSizeFloorsDegenerateMeasure;
    procedure TestSizeDotIgnoresTextAndPadding;
    procedure TestCornerPositions;
  end;

  { Control behaviour: attachment (the reason this control exists), the theme-driven
    geometry, hit-transparency, and rendering. }
  TTyBadgeControlTest = class(TTestCase)
  private
    FForm: TForm;
    FMoves: Integer;
    procedure MoveTheTargetAlong(Sender: TObject);
    procedure ToTheOtherCorner(Sender: TObject);
    procedure Count(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTypeKeyIsButtonsBadgeKey;
    procedure TestDefaults;
    procedure TestAttachParentsIntoWindowedTarget;
    procedure TestAttachedFollowsTargetResize;
    procedure TestPositionMovesToTheOtherCorner;
    procedure TestAttachToGraphicTargetBecomesSibling;
    procedure TestTargetFreedDetachesSafely;
    procedure TestAttachedIsHitTransparent;
    procedure TestValueWidensBadge;
    procedure TestThemeChangeResizesBadge;
    procedure TestDotSizeComesFromThemeToken;
    procedure TestInsetComesFromThemeToken;
    procedure TestMinSizeComesFromThemeToken;
    procedure TestInsetTokenMovesBothBadgesTogether;
    procedure TestHiddenAtZeroDrawsNothing;
    procedure TestRendersThemedPill;
    procedure TestMatchesButtonBadgeGeometry;
    { #773 }
    procedure TestInAContainerItKeepsItsSize;
    procedure TestWithATargetItIsNotLaidOut;
    procedure TestWithATargetItIsNoBand;
    procedure TestAToolBarInARelativePanelIsStillStretched;
    procedure TestAlignedItTakesTheRoomOfItsSide;
    procedure TestAlignedThePillIsDrawnAtItsSize;
    procedure TestATargetGivenWhileItShows;
    procedure TestTheTargetTakenAway;
    procedure TestAHandlerThatMovesTheTargetAlong;
    { #782 }
    procedure TestOnATargetWithAutoSize;
    procedure TestAControlAnchoredToItHasItsPlace;
    procedure TestOnAGroupBoxInAPanelWithAutoSize;
    procedure TestMovedWhileItsTargetIsLaidOutItIsRepainted;
    procedure TestItIsThereSaveForTheLayout;
  end;

implementation

type
  TBadgeAccess = class(TTyBadge)
  public
    function StyleTypeKey: string;
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
  end;

  // TTyButton's RenderTo is protected; reach it to render its BUILT-IN badge, the
  // reference this control has to match.
  TButtonAccess = class(TTyButton)
  public
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
  end;

function TBadgeAccess.StyleTypeKey: string;
begin
  Result := GetStyleTypeKey;
end;

procedure TBadgeAccess.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  inherited RenderTo(ACanvas, ARect, APPI);
end;

procedure TButtonAccess.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  inherited RenderTo(ACanvas, ARect, APPI);
end;

{ Bounding box of the badge's accent-blue CORE pixels (#3B82F6 = 59,130,246: strong
  blue, weak red — a white button face and black padding are both excluded, and so are
  the pill's half-covered anti-aliased edges). Rect(0,0,0,0) when there is no such
  pixel. Two bitmaps measured this way over the SAME backdrop are directly comparable:
  the identical AA bias cancels out. }
function BlueCoreBBox(R: TBGRABitmap): TRect;
var
  x, y: Integer;
  px: TBGRAPixel;
  found: Boolean;
begin
  Result := Rect(0, 0, 0, 0);
  found := False;
  for y := 0 to R.Height - 1 do
    for x := 0 to R.Width - 1 do
    begin
      px := R.GetPixel(x, y);
      if (px.blue > 200) and (px.red < 128) then
      begin
        if not found then
        begin
          Result := Rect(x, y, x + 1, y + 1);
          found := True;
        end
        else
        begin
          if x < Result.Left then Result.Left := x;
          if y < Result.Top then Result.Top := y;
          if x + 1 > Result.Right then Result.Right := x + 1;
          if y + 1 > Result.Bottom then Result.Bottom := y + 1;
        end;
      end;
    end;
end;

function HasBlueCore(R: TBGRABitmap): Boolean;
var bb: TRect;
begin
  bb := BlueCoreBBox(R);
  Result := (bb.Right > bb.Left) and (bb.Bottom > bb.Top);
end;

{ Bounding box of every BLUE-DOMINANT pixel — the pill's full SHAPE, anti-aliased rim
  included. BlueCoreBBox deliberately drops half-covered edge pixels, which makes it the
  right tool for "is the accent really painted" and for comparing two pills over one
  backdrop (the bias cancels), but the WRONG tool for measuring how far the pill reaches:
  a badge whose radius is half its height is a circle/pill whose topmost and bottommost
  rows are ENTIRELY anti-aliased, so its core can never span the control's full height.
  Blue-dominance (blue clearly above red) accepts an accent pixel blended toward the
  black backdrop, while still rejecting the black backdrop and the white digit (r=g=b). }
function BluePillBBox(R: TBGRABitmap): TRect;
var
  x, y: Integer;
  px: TBGRAPixel;
  found: Boolean;
begin
  Result := Rect(0, 0, 0, 0);
  found := False;
  for y := 0 to R.Height - 1 do
    for x := 0 to R.Width - 1 do
    begin
      px := R.GetPixel(x, y);
      if px.blue > px.red + 40 then
      begin
        if not found then
        begin
          Result := Rect(x, y, x + 1, y + 1);
          found := True;
        end
        else
        begin
          if x < Result.Left then Result.Left := x;
          if y < Result.Top then Result.Top := y;
          if x + 1 > Result.Right then Result.Right := x + 1;
          if y + 1 > Result.Bottom then Result.Bottom := y + 1;
        end;
      end;
    end;
end;

// Drive the CM_HITTEST handler the way LCL's ControlAtPos does while routing a mouse
// message: a control that answers 0 is skipped, and the message falls through.
function AskHitTest(ACtl: TControl): Integer;
var Msg: TCMHitTest;
begin
  FillChar(Msg, SizeOf(Msg), 0);
  Msg.Msg := CM_HITTEST;
  Msg.Result := 1;
  ACtl.Dispatch(Msg);
  Result := Msg.Result;
end;

{ TTyBadgeRulesTest }

procedure TTyBadgeRulesTest.TestTextMirrorsButtonCap;
begin
  // Exactly TTyButton's rule: > 99 collapses to '99+', everything else is decimal.
  AssertEquals('0', TyBadgeText(0, False));
  AssertEquals('7', TyBadgeText(7, False));
  AssertEquals('99 is still a number', '99', TyBadgeText(99, False));
  AssertEquals('100 caps', '99+', TyBadgeText(100, False));
  AssertEquals('150 caps', '99+', TyBadgeText(150, False));
end;

procedure TTyBadgeRulesTest.TestTextNotClampedBelowZero;
begin
  // The built-in badge does not clamp a negative either — mirror it rather than invent.
  AssertEquals('-3', TyBadgeText(-3, False));
end;

procedure TTyBadgeRulesTest.TestDotHasNoText;
begin
  AssertEquals('a dot carries no number', '', TyBadgeText(42, True));
  AssertEquals('not even a capped one', '', TyBadgeText(500, True));
end;

procedure TTyBadgeRulesTest.TestVisibleZeroRule;
begin
  AssertFalse('0 hides by default', TyBadgeVisible(0, False));
  AssertTrue('0 shows when asked', TyBadgeVisible(0, True));
  AssertTrue('any count shows', TyBadgeVisible(1, False));
  AssertTrue('a negative is still "something"', TyBadgeVisible(-3, False));
end;

procedure TTyBadgeRulesTest.TestSizeSingleGlyphIsCircle;
var sz: TSize;
begin
  // Text 6 wide, no padding, glyph 12 tall: the pill would be 6x12, so it widens to
  // its own height — a single digit lands in a circle, never a thin sliver.
  sz := TyBadgeSize(6, 12, 0, 0, 8, False, 8);
  AssertEquals('height = glyph + 2*padY', 12, sz.cy);
  AssertEquals('narrow text widens to the height', 12, sz.cx);
end;

procedure TTyBadgeRulesTest.TestSizeWideTextKeepsPillHeight;
var sz: TSize;
begin
  // '99+' at 24 wide with padX 4 => 32 wide; height is unchanged by the wider text
  // (it is measured from the reference glyph, so '1' and '99+' are the same height).
  sz := TyBadgeSize(24, 12, 4, 0, 8, False, 8);
  AssertEquals('text + 2*padX', 32, sz.cx);
  AssertEquals('height untouched by width', 12, sz.cy);
  // padY still grows the height.
  sz := TyBadgeSize(24, 12, 4, 3, 8, False, 8);
  AssertEquals('height = glyph + 2*padY', 18, sz.cy);
end;

procedure TTyBadgeRulesTest.TestSizeFloorsDegenerateMeasure;
var sz: TSize;
begin
  // A measure that came back as nothing must not collapse the badge out of sight.
  sz := TyBadgeSize(0, 0, 0, 0, 8, False, 8);
  AssertEquals('height floors', 8, sz.cy);
  AssertEquals('and stays square', 8, sz.cx);
end;

procedure TTyBadgeRulesTest.TestSizeDotIgnoresTextAndPadding;
var sz: TSize;
begin
  // A dot is one themed diameter — text metrics and padding do not enter into it.
  sz := TyBadgeSize(99, 40, 10, 10, 8, True, 6);
  AssertEquals('dot width = diameter', 6, sz.cx);
  AssertEquals('dot height = diameter', 6, sz.cy);
  // A theme asking for a zero/negative diameter still leaves something drawable.
  sz := TyBadgeSize(0, 0, 0, 0, 8, True, 0);
  AssertEquals('dot never collapses', 1, sz.cx);
end;

procedure TTyBadgeRulesTest.TestCornerPositions;
var
  host: TRect;
  p: TPoint;
begin
  // A 16x10 badge inset by 2 in a 100x40 host.
  host := Rect(0, 0, 100, 40);
  p := TyBadgeCornerPos(host, 16, 10, 2, bpTopLeft);
  AssertEquals('top-left x', 2, p.X);
  AssertEquals('top-left y', 2, p.Y);
  p := TyBadgeCornerPos(host, 16, 10, 2, bpTopRight);
  AssertEquals('top-right x = right - inset - w', 82, p.X);
  AssertEquals('top-right y', 2, p.Y);
  p := TyBadgeCornerPos(host, 16, 10, 2, bpBottomLeft);
  AssertEquals('bottom-left x', 2, p.X);
  AssertEquals('bottom-left y = bottom - inset - h', 28, p.Y);
  p := TyBadgeCornerPos(host, 16, 10, 2, bpBottomRight);
  AssertEquals('bottom-right x', 82, p.X);
  AssertEquals('bottom-right y', 28, p.Y);
  // The host need not start at the origin (a windowless target's bounds do not).
  p := TyBadgeCornerPos(Rect(200, 100, 350, 124), 16, 10, 2, bpBottomRight);
  AssertEquals('offset host x', 332, p.X);
  AssertEquals('offset host y', 112, p.Y);
end;

{ TTyBadgeControlTest }

procedure TTyBadgeControlTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Font.PixelsPerInch := 96;
end;

procedure TTyBadgeControlTest.TearDown;
begin
  FForm.Free;
end;

procedure TTyBadgeControlTest.TestTypeKeyIsButtonsBadgeKey;
var Acc: TBadgeAccess;
begin
  Acc := TBadgeAccess.Create(FForm);
  Acc.Parent := FForm;
  try
    // The SAME key TTyButton.DrawBadge resolves: one theme rule drives both badges.
    AssertEquals('TyBadge', Acc.StyleTypeKey);
  finally
    Acc.Free;
  end;
end;

procedure TTyBadgeControlTest.TestDefaults;
var B: TTyBadge;
begin
  B := TTyBadge.Create(FForm);
  try
    AssertEquals('value defaults to 0', 0, B.Value);
    AssertFalse('ShowZero off', B.ShowZero);
    AssertFalse('Dot off', B.Dot);
    // Same default corner as TTyButton.BadgePosition.
    AssertTrue('position defaults bottom-right', B.Position = bpBottomRight);
    AssertTrue('standalone by default', B.Target = nil);
    AssertFalse('0 without ShowZero draws nothing', B.IsShowing);
    AssertTrue('props published', IsPublishedProp(B, 'Target') and IsPublishedProp(B, 'Value')
      and IsPublishedProp(B, 'ShowZero') and IsPublishedProp(B, 'Dot')
      and IsPublishedProp(B, 'Position'));
  finally
    B.Free;
  end;
end;

procedure TTyBadgeControlTest.TestAttachParentsIntoWindowedTarget;
var
  Btn: TTyButton;
  B: TTyBadge;
begin
  Btn := TTyButton.Create(FForm);
  Btn.Parent := FForm;
  Btn.SetBounds(10, 10, 100, 40);
  B := TTyBadge.Create(FForm);
  B.Parent := FForm;          // dropped on the form...
  B.Font.PixelsPerInch := 96;
  B.Value := 7;
  B.Target := Btn;            // ...and attached: it must MOVE onto the button
  // A windowless badge can only appear ON a control that owns a handle by painting on
  // that control's own canvas, i.e. by becoming its child.
  AssertTrue('badge reparents into the windowed target', B.Parent = Btn);
  AssertEquals('button client rect is its bounds', 100, Btn.ClientWidth);
  // Placed in the target's client corner, inset like TTyButton's own badge.
  AssertEquals('x = client right - inset - w', 100 - 2 - B.Width, B.Left);
  AssertEquals('y = client bottom - inset - h', 40 - 2 - B.Height, B.Top);
  AssertTrue('sized to the measured pill, not the drop size', (B.Width > 0) and (B.Height > 0));
end;

procedure TTyBadgeControlTest.TestAttachedFollowsTargetResize;
var
  Btn: TTyButton;
  B: TTyBadge;
  oldLeft: Integer;
begin
  Btn := TTyButton.Create(FForm);
  Btn.Parent := FForm;
  Btn.SetBounds(10, 10, 100, 40);
  B := TTyBadge.Create(FForm);
  B.Font.PixelsPerInch := 96;
  B.Value := 7;
  B.Target := Btn;
  oldLeft := B.Left;
  // The badge observes the target's bounds handler list, so it re-glues itself.
  Btn.SetBounds(10, 10, 160, 60);
  AssertTrue('badge moved with the target''s corner', B.Left <> oldLeft);
  AssertEquals('x tracks the new client width', 160 - 2 - B.Width, B.Left);
  AssertEquals('y tracks the new client height', 60 - 2 - B.Height, B.Top);
end;

procedure TTyBadgeControlTest.TestPositionMovesToTheOtherCorner;
var
  Btn: TTyButton;
  B: TTyBadge;
begin
  Btn := TTyButton.Create(FForm);
  Btn.Parent := FForm;
  Btn.SetBounds(10, 10, 100, 40);
  B := TTyBadge.Create(FForm);
  B.Font.PixelsPerInch := 96;
  B.Value := 7;
  B.Target := Btn;
  B.Position := bpTopLeft;
  AssertEquals('top-left x = inset', 2, B.Left);
  AssertEquals('top-left y = inset', 2, B.Top);
  B.Position := bpTopRight;
  AssertEquals('top-right x', 100 - 2 - B.Width, B.Left);
  AssertEquals('top-right y', 2, B.Top);
end;

procedure TTyBadgeControlTest.TestAttachToGraphicTargetBecomesSibling;
var
  Dv: TTyDivider;
  B: TTyBadge;
begin
  // A windowless target cannot be a parent, so the badge joins it as a sibling and
  // anchors to its BOUNDS in the parent they share.
  Dv := TTyDivider.Create(FForm);
  Dv.Parent := FForm;
  Dv.SetBounds(200, 100, 150, 24);
  B := TTyBadge.Create(FForm);
  B.Font.PixelsPerInch := 96;
  B.Value := 3;
  B.Target := Dv;
  AssertTrue('badge joins the target''s parent', B.Parent = FForm);
  AssertEquals('x = target right - inset - w', 350 - 2 - B.Width, B.Left);
  AssertEquals('y = target bottom - inset - h', 124 - 2 - B.Height, B.Top);
end;

procedure TTyBadgeControlTest.TestTargetFreedDetachesSafely;
var
  Dv: TTyDivider;
  B: TTyBadge;
begin
  Dv := TTyDivider.Create(FForm);
  Dv.Parent := FForm;
  Dv.SetBounds(200, 100, 150, 24);
  B := TTyBadge.Create(FForm);
  B.Font.PixelsPerInch := 96;
  B.Value := 3;
  B.Target := Dv;
  Dv.Free;   // the badge must drop the reference AND its bounds hook, without an AV
  AssertTrue('target reference cleared', B.Target = nil);
  // Still a live, usable, standalone control afterwards.
  B.Value := 9;
  AssertEquals('9', B.DisplayText);
  AssertEquals('detached badge takes the mouse again', 1, AskHitTest(B));
end;

procedure TTyBadgeControlTest.TestAttachedIsHitTransparent;
var
  Btn: TTyButton;
  B: TTyBadge;
begin
  Btn := TTyButton.Create(FForm);
  Btn.Parent := FForm;
  Btn.SetBounds(10, 10, 100, 40);
  B := TTyBadge.Create(FForm);
  B.Font.PixelsPerInch := 96;
  B.Value := 7;
  AssertEquals('standalone badge is a normal, clickable control', 1, AskHitTest(B));
  B.Target := Btn;
  // Sitting ON the button, it must not swallow the button's clicks: answering 0 makes
  // LCL's ControlAtPos skip it, so the mouse message reaches the button underneath.
  AssertEquals('attached badge is hit-transparent', 0, AskHitTest(B));
end;

procedure TTyBadgeControlTest.TestValueWidensBadge;
var
  B: TTyBadge;
  w1, h1: Integer;
begin
  B := TTyBadge.Create(FForm);
  B.Parent := FForm;
  B.Font.PixelsPerInch := 96;
  B.Value := 1;
  w1 := B.Width;
  h1 := B.Height;
  // TyBadgeSize only ever WIDENS a narrow pill to its own height (cx >= cy) — it never
  // narrows a wide one, so 'circle' is not the invariant: under a theme whose padding
  // makes text+2*padX exceed the pill height, one glyph is legitimately wider than tall.
  // What must hold is that a single glyph never comes out a thin sliver.
  AssertTrue(Format('a single glyph is never narrower than it is tall (%dx%d)', [w1, h1]),
    w1 >= h1);
  B.Value := 150;   // '99+'
  AssertTrue('three glyphs are wider than one', B.Width > w1);
  AssertEquals('but the pill height is unchanged', h1, B.Height);
end;

procedure TTyBadgeControlTest.TestThemeChangeResizesBadge;
var
  Ctl: TTyStyleController;
  B: TTyBadge;
  h1: Integer;
begin
  // The badge's geometry is ENTIRELY theme-derived, so a theme switch must resize it,
  // not merely repaint it.
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss('TyBadge { background: #3B82F6; color: #FFFFFF; font-size: 10px; padding: 0px 4px; }');
    B := TTyBadge.Create(FForm);
    B.Parent := FForm;
    B.Controller := Ctl;
    B.Font.PixelsPerInch := 96;
    B.Value := 8;
    h1 := B.Height;
    AssertTrue('measured something', h1 > 0);
    Ctl.LoadThemeCss('TyBadge { background: #3B82F6; color: #FFFFFF; font-size: 24px; padding: 0px 4px; }');
    AssertTrue('a bigger theme font grows the pill', B.Height > h1);
  finally
    Ctl.Free;
  end;
end;

procedure TTyBadgeControlTest.TestDotSizeComesFromThemeToken;
var
  Ctl: TTyStyleController;
  B: TTyBadge;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    B := TTyBadge.Create(FForm);
    B.Parent := FForm;
    B.Controller := Ctl;
    B.Font.PixelsPerInch := 96;
    B.Value := 1;
    B.Dot := True;
    // Unset token: the built-in fallback keeps the badge drawable.
    Ctl.LoadThemeCss('TyBadge { background: #3B82F6; }');
    AssertEquals('dot falls back to TyBadgeDotSize', TyBadgeDotSize, B.Width);
    AssertEquals('and is square', B.Width, B.Height);
    // A skin retunes the dot through the metric token, with no code change.
    Ctl.LoadThemeCss(':root { --badge-dot-size: 14px; }' + LineEnding
      + 'TyBadge { background: #3B82F6; }');
    AssertEquals('dot takes --badge-dot-size', 14, B.Width);
    AssertEquals('and stays square', 14, B.Height);
  finally
    Ctl.Free;
  end;
end;

procedure TTyBadgeControlTest.TestInsetComesFromThemeToken;
var
  Ctl: TTyStyleController;
  Btn: TTyButton;
  B: TTyBadge;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Btn := TTyButton.Create(FForm);
    Btn.Parent := FForm;
    Btn.Controller := Ctl;
    Btn.SetBounds(0, 0, 100, 40);
    B := TTyBadge.Create(FForm);
    B.Controller := Ctl;
    B.Font.PixelsPerInch := 96;
    B.Value := 7;
    B.Position := bpTopLeft;   // the corner where the inset IS the position
    B.Target := Btn;
    // Unset token: the built-in fallback keeps the badge where it has always sat.
    Ctl.LoadThemeCss('TyBadge { background: #3B82F6; }');
    AssertEquals('inset falls back to TyBadgeInset', TyBadgeInset, B.Left);
    AssertEquals('on both axes', TyBadgeInset, B.Top);
    // A skin pushes the badge off the corner through the token, with no code change.
    Ctl.LoadThemeCss(':root { --badge-inset: 6px; }' + LineEnding
      + 'TyBadge { background: #3B82F6; }');
    AssertEquals('inset takes --badge-inset', 6, B.Left);
    AssertEquals('on both axes', 6, B.Top);
  finally
    Ctl.Free;
  end;
end;

procedure TTyBadgeControlTest.TestMinSizeComesFromThemeToken;
var
  Ctl: TTyStyleController;
  B: TTyBadge;
begin
  // --badge-min-size is the floor a degenerate measure falls back to, so drive the
  // measure to nothing (empty text via Dot is a different path — use a 0-size font)
  // and watch the floor, not the text, decide the height.
  Ctl := TTyStyleController.Create(nil);
  try
    B := TTyBadge.Create(FForm);
    B.Parent := FForm;
    B.Controller := Ctl;
    B.Font.PixelsPerInch := 96;
    B.Value := 7;
    Ctl.LoadThemeCss('TyBadge { background: #3B82F6; font-size: 1px; padding: 0px 0px; }');
    AssertEquals('a degenerate measure floors at TyBadgeMinSize', TyBadgeMinSize, B.Height);
    Ctl.LoadThemeCss(':root { --badge-min-size: 20px; }' + LineEnding
      + 'TyBadge { background: #3B82F6; font-size: 1px; padding: 0px 0px; }');
    AssertEquals('the floor takes --badge-min-size', 20, B.Height);
    AssertEquals('and the pill stays at least as wide as it is tall', 20, B.Width);
  finally
    Ctl.Free;
  end;
end;

{ The REASON these two metrics became tokens: TTyButton's built-in badge and TTyBadge
  must retune TOGETHER. Tokenising only one call site would let an attached badge drift
  off the pixels the button's own badge uses — so assert they still coincide once a skin
  has moved the inset, not merely that each reads the token. }
procedure TTyBadgeControlTest.TestInsetTokenMovesBothBadgesTogether;
var
  Ctl: TTyStyleController;
  Btn: TButtonAccess;
  B: TBadgeAccess;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  boxA, boxB: TRect;
begin
  Ctl := TTyStyleController.Create(nil);
  Bmp := TBitmap.Create;
  try
    // A skin that moves the badge well off the corner: a drifting call site shows up as
    // a badge in a different place, not a subpixel rounding difference.
    Ctl.LoadThemeCss(':root { --badge-inset: 7px; }' + LineEnding
      + 'TyBadge { background: #3B82F6; color: #FFFFFF; font-size: 12px; padding: 0px 4px; }');
    Btn := TButtonAccess.Create(FForm);
    Btn.Parent := FForm;
    Btn.Controller := Ctl;
    Btn.Caption := '';
    Btn.Font.PixelsPerInch := 96;
    Btn.SetBounds(0, 0, 100, 40);
    Btn.BadgePosition := bpBottomRight;
    Btn.BadgeValue := 7;

    Btn.ShowBadge := True;
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(100, 40);
    Bmp.Canvas.Brush.Color := clBlack;
    Bmp.Canvas.FillRect(0, 0, 100, 40);
    Btn.RenderTo(Bmp.Canvas, Rect(0, 0, 100, 40), 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      boxA := BlueCoreBBox(Reread);
    finally
      Reread.Free;
    end;
    AssertTrue('the button drew its built-in badge', boxA.Right > boxA.Left);

    Btn.ShowBadge := False;
    B := TBadgeAccess.Create(FForm);
    B.Controller := Ctl;
    B.Font.PixelsPerInch := 96;
    B.Value := 7;
    B.Position := bpBottomRight;
    B.Target := Btn;
    Bmp.Canvas.Brush.Color := clBlack;
    Bmp.Canvas.FillRect(0, 0, 100, 40);
    Btn.RenderTo(Bmp.Canvas, Rect(0, 0, 100, 40), 96);
    B.RenderTo(Bmp.Canvas, Rect(B.Left, B.Top, B.Left + B.Width, B.Top + B.Height), 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      boxB := BlueCoreBBox(Reread);
    finally
      Reread.Free;
    end;
    AssertTrue('the attached badge drew a pill', boxB.Right > boxB.Left);
    AssertTrue(Format('both badges honoured --badge-inset: left (button %d, badge %d)',
      [boxA.Left, boxB.Left]), Abs(boxA.Left - boxB.Left) <= 1);
    AssertTrue(Format('both badges honoured --badge-inset: top (button %d, badge %d)',
      [boxA.Top, boxB.Top]), Abs(boxA.Top - boxB.Top) <= 1);
    // ...and actually MOVED: the default inset is 2, so a 7px inset must sit further in.
    AssertTrue(Format('the token really moved the pair (right edge %d of 100)', [boxA.Right]),
      boxA.Right < 100 - 5);
  finally
    Bmp.Free;
    Ctl.Free;
  end;
end;

procedure TTyBadgeControlTest.TestHiddenAtZeroDrawsNothing;
var
  Ctl: TTyStyleController;
  B: TBadgeAccess;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
begin
  Ctl := TTyStyleController.Create(nil);
  Bmp := TBitmap.Create;
  try
    Ctl.LoadThemeCss('TyBadge { background: #3B82F6; color: #FFFFFF; font-size: 12px; padding: 0px 4px; }');
    B := TBadgeAccess.Create(FForm);
    B.Parent := FForm;
    B.Controller := Ctl;
    B.Font.PixelsPerInch := 96;
    B.Value := 0;   // hidden: 0 without ShowZero
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(40, 24);
    Bmp.Canvas.Brush.Color := clBlack;
    Bmp.Canvas.FillRect(0, 0, 40, 24);
    B.RenderTo(Bmp.Canvas, Rect(0, 0, 40, 24), 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      AssertFalse('0 without ShowZero paints nothing at all', HasBlueCore(Reread));
    finally
      Reread.Free;
    end;
    // ShowZero flips exactly that decision, and nothing else.
    B.ShowZero := True;
    Bmp.Canvas.Brush.Color := clBlack;
    Bmp.Canvas.FillRect(0, 0, 40, 24);
    B.RenderTo(Bmp.Canvas, Rect(0, 0, 40, 24), 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      AssertTrue('ShowZero paints the 0 pill', HasBlueCore(Reread));
    finally
      Reread.Free;
    end;
  finally
    Bmp.Free;
    Ctl.Free;
  end;
end;

procedure TTyBadgeControlTest.TestRendersThemedPill;
var
  Ctl: TTyStyleController;
  B: TBadgeAccess;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  bb: TRect;
  px: TBGRAPixel;
  x, gotText: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  Bmp := TBitmap.Create;
  try
    Ctl.LoadThemeCss('TyBadge { background: #3B82F6; color: #FFFFFF; font-size: 12px;'
      + ' font-weight: 700; padding: 0px 4px; }');
    B := TBadgeAccess.Create(FForm);
    B.Parent := FForm;
    B.Controller := Ctl;
    B.Font.PixelsPerInch := 96;
    B.Value := 8;
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(40, 24);
    Bmp.Canvas.Brush.Color := clBlack;
    Bmp.Canvas.FillRect(0, 0, 40, 24);
    B.RenderTo(Bmp.Canvas, Rect(0, 0, B.Width, B.Height), 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      // Solid accent pixels prove the theme's background really landed (not just a rim
      // of anti-aliasing) — measured with the core predicate.
      AssertTrue('themed accent pill painted', HasBlueCore(Reread));
      // ...but the pill's EXTENT is measured on its shape, rim included: at this size a
      // single glyph makes the badge a circle, whose outermost rows/columns are wholly
      // anti-aliased. The pill is always exactly the control's natural size, so the
      // shape must reach every edge of it.
      bb := BluePillBBox(Reread);
      AssertEquals('pill spans the control width', B.Width, bb.Right - bb.Left);
      // Height tolerates 1px, for a measurement confound rather than a drawing flaw: the
      // digit is painted ON the pill, and at the circle's bottom the shape narrows to a
      // sliver a couple of px wide, which the glyph's own ink can cover outright. It shows
      // up headlessly because tytests.lpr disables the system-font fallback (for
      // determinism), leaving text to BGRA's default font, whose digits sit lower in the
      // line box than the UI font a real app resolves via TyFallbackFontName.
      AssertTrue(Format('pill spans the control height (%d of %d)',
        [bb.Bottom - bb.Top, B.Height]), (bb.Bottom - bb.Top) >= B.Height - 1);
      // The digit is drawn in the theme's text colour ON the pill: scan the middle row
      // for a white glyph pixel between the blue ends.
      gotText := 0;
      for x := bb.Left to bb.Right - 1 do
      begin
        px := Reread.GetPixel(x, (bb.Top + bb.Bottom) div 2);
        if (px.red > 200) and (px.green > 200) and (px.blue > 200) then Inc(gotText);
      end;
      AssertTrue('the count is drawn in the theme text colour', gotText > 0);
    finally
      Reread.Free;
    end;
  finally
    Bmp.Free;
    Ctl.Free;
  end;
end;

{ TestMatchesButtonBadgeGeometry
  The whole promise of this control: a TTyBadge attached to a button must land where
  that button's OWN badge would have. Render the button with its built-in badge, then
  render the same button WITHOUT it and paint an attached TTyBadge over that identical
  backdrop — measuring both pills with the same predicate on the same backdrop, so the
  anti-aliasing bias cancels and the boxes can be compared edge for edge. A drift in the
  padding / floor / font / radius / inset maths would move an edge by more than 1px. }
procedure TTyBadgeControlTest.TestMatchesButtonBadgeGeometry;
var
  Ctl: TTyStyleController;
  Btn: TButtonAccess;
  B: TBadgeAccess;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  boxA, boxB: TRect;
begin
  // A dedicated controller (built-in light theme: TyBadge background = var(--accent)
  // = #3B82F6), isolating from any theme another test left on the global controller.
  Ctl := TTyStyleController.Create(nil);
  Bmp := TBitmap.Create;
  try
    Btn := TButtonAccess.Create(FForm);
    Btn.Parent := FForm;
    Btn.Controller := Ctl;
    Btn.Caption := '';
    Btn.Font.PixelsPerInch := 96;
    Btn.SetBounds(0, 0, 100, 40);
    Btn.BadgePosition := bpBottomRight;
    Btn.BadgeValue := 7;

    // A: the button drawing its own built-in badge.
    Btn.ShowBadge := True;
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(100, 40);
    Bmp.Canvas.Brush.Color := clBlack;
    Bmp.Canvas.FillRect(0, 0, 100, 40);
    Btn.RenderTo(Bmp.Canvas, Rect(0, 0, 100, 40), 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      boxA := BlueCoreBBox(Reread);
    finally
      Reread.Free;
    end;
    AssertTrue('the button drew its built-in badge', boxA.Right > boxA.Left);

    // B: the same button WITHOUT its badge (an identical backdrop), plus an attached
    // TTyBadge painted at the place it glued itself to.
    Btn.ShowBadge := False;
    B := TBadgeAccess.Create(FForm);
    B.Controller := Ctl;
    B.Font.PixelsPerInch := 96;
    B.Value := 7;
    B.Position := bpBottomRight;
    B.Target := Btn;   // parents into the button and places itself in its corner
    AssertTrue('attached', B.Parent = Btn);
    Bmp.Canvas.Brush.Color := clBlack;
    Bmp.Canvas.FillRect(0, 0, 100, 40);
    Btn.RenderTo(Bmp.Canvas, Rect(0, 0, 100, 40), 96);
    // The button was rendered at the origin, so its client space IS the bitmap space:
    // the badge's own bounds are where its Paint would put the pill.
    B.RenderTo(Bmp.Canvas, Rect(B.Left, B.Top, B.Left + B.Width, B.Top + B.Height), 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      boxB := BlueCoreBBox(Reread);
    finally
      Reread.Free;
    end;

    AssertTrue('standalone badge drew a pill', boxB.Right > boxB.Left);
    // Same size AND same corner, within the 1px the two blend paths may round apart.
    AssertTrue(Format('left edge matches (button %d, badge %d)', [boxA.Left, boxB.Left]),
      Abs(boxA.Left - boxB.Left) <= 1);
    AssertTrue(Format('top edge matches (button %d, badge %d)', [boxA.Top, boxB.Top]),
      Abs(boxA.Top - boxB.Top) <= 1);
    AssertTrue(Format('right edge matches (button %d, badge %d)', [boxA.Right, boxB.Right]),
      Abs(boxA.Right - boxB.Right) <= 1);
    AssertTrue(Format('bottom edge matches (button %d, badge %d)', [boxA.Bottom, boxB.Bottom]),
      Abs(boxA.Bottom - boxB.Bottom) <= 1);
  finally
    Bmp.Free;
    Ctl.Free;
  end;
end;

{ #773. A badge sizes itself with AutoSize off, too. The container gave it the height of the row
  or the width of the stack, the badge took its own back at once, and LCL raised "ChangeBounds
  loop detected" when the form showed. }
procedure TTyBadgeControlTest.TestInAContainerItKeepsItsSize;
const
  Hosts: array[0..9] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyToolGroupPanel,
    TTyControlBar, TTyCoolBar, TTyAccordion, TTyStackPanel, TTyRelativePanel, TTyPageScroller,
    TTyStatusBar);
var
  i: Integer;
  h: TWinControl;
  B, own: TTyBadge;
  auto: Boolean;
  what: string;

  function SizeOf_(ABadge: TTyBadge): string;
  begin
    Application.ProcessMessages;
    Result := Format('%d x %d', [ABadge.Width, ABadge.Height]);
  end;

begin
  for i := 0 to High(Hosts) do
  for auto := False to True do
  begin
    FreeAndNil(FForm);
    SetUp;
    FForm.SetBounds(20000, 100, 500, 300);
    own := TTyBadge.Create(FForm);   // one the form leaves alone
    own.Parent := FForm;
    own.Top := 200;
    h := Hosts[i].Create(FForm);
    h.Parent := FForm;
    h.Align := alTop;
    if not (h is TTyStatusBar) then h.Height := 60;   // that one is lower than the large badge
    B := TTyBadge.Create(FForm);
    B.Parent := h;
    if h is TTyStackPanel then TTyStackPanel(h).HorizontalPositioning := sphpFill;
    if h is TTyRelativePanel then
      TTyRelativePanel(h).SetRules(B, [traAlignParentLeft, traAlignParentRight, traAlignParentTop,
        traAlignParentBottom]);
    if h is TTyStatusBar then
    begin
      TTyStatusBar(h).Panels.Add.Width := 24;
      TTyStatusBar(h).Panels[0].Control := B;
    end;
    B.AutoSize := auto;
    what := 'in ' + Hosts[i].ClassName + ', AutoSize ' + BoolToStr(auto, True);
    FForm.Show;
    AssertEquals(what, SizeOf_(own), SizeOf_(B));
    own.Value := 1234;
    B.Value := 1234;
    AssertEquals(what + ', another value', SizeOf_(own), SizeOf_(B));
    own.Font.Size := 20;
    B.Font.Size := 20;
    AssertEquals(what + ', another font', SizeOf_(own), SizeOf_(B));
    own.Dot := True;
    B.Dot := True;
    AssertEquals(what + ', a dot', SizeOf_(own), SizeOf_(B));
  end;
end;

{ A label is no window, so its badge has the parent of the label: a container that lays the badge out
  as well took it from the corner of the label again and again. The same on the container itself. }
procedure TTyBadgeControlTest.TestWithATargetItIsNotLaidOut;
const
  Hosts: array[0..8] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyToolGroupPanel,
    TTyControlBar, TTyCoolBar, TTyAccordion, TTyStackPanel, TTyFlowPanel, TTyRelativePanel);
var
  i, on_: Integer;
  h: TWinControl;
  l: TTyLabel;
  t: TTyButton;
  B: TTyBadge;
  what, without: string;

  function Others: string;
  begin
    Application.ProcessMessages;
    Result := Format('%d; %d,%d %dx%d; %d,%d %dx%d', [h.Height, l.Left, l.Top, l.Width, l.Height,
      t.Left, t.Top, t.Width, t.Height]);
  end;

begin
  for i := 0 to High(Hosts) do
    for on_ := 0 to 1 do
    begin
      FreeAndNil(FForm);
      SetUp;
      FForm.SetBounds(20000, 100, 500, 300);
      h := Hosts[i].Create(FForm);
      h.Parent := FForm;
      h.Align := alTop;
      h.Height := 90;
      l := TTyLabel.Create(FForm);
      l.Caption := 'A label';
      l.AutoSize := True;
      l.Parent := h;
      t := TTyButton.Create(FForm);
      t.Width := 60;
      t.Parent := h;
      FForm.Show;
      without := Others;
      B := TTyBadge.Create(FForm);
      if on_ = 0 then B.Target := l else B.Target := h;
      what := 'in ' + Hosts[i].ClassName + BoolToStr(on_ = 0, ', on the label', ', on it');
      AssertEquals(what + ': the others are where they were', without, Others);
      B.Value := 1234;
      AssertEquals(what + ', another value', without, Others);
      if on_ = 0 then
        AssertEquals(what + ': at the corner of the label', l.Left + l.Width - TyBadgeInset,
          B.Left + B.Width)
      else
        AssertEquals(what + ': at the corner', h.ClientWidth - TyBadgeInset, B.Left + B.Width);
    end;
end;

type
  TCoolBarAccess773 = class(TTyCoolBar);

procedure TTyBadgeControlTest.TestWithATargetItIsNoBand;
var
  h: TCoolBarAccess773;
  l: TTyLabel;
  B: TTyBadge;
  ctls: TTyCoolBandCtls;
  rects: TTyRectArray;
begin
  FForm.SetBounds(20000, 100, 500, 300);
  h := TCoolBarAccess773.Create(FForm);
  h.Parent := FForm;
  h.Align := alTop;
  l := TTyLabel.Create(FForm);
  l.Caption := 'A label that is long enough';
  l.AutoSize := True;
  l.Parent := h;
  B := TTyBadge.Create(FForm);
  B.Value := 8;
  B.Target := l;
  FForm.Show;
  Application.ProcessMessages;
  h.CollectLaidOutBands(ctls, rects);
  AssertEquals('one band', 1, Length(ctls));
  AssertTrue('the label', ctls[0] = l);
  B.Align := alTop;   // it is not at the corner of the label then
  Application.ProcessMessages;
  h.CollectLaidOutBands(ctls, rects);
  AssertEquals('aligned it is a band', 2, Length(ctls));
end;

{ A tool bar aligned to the top gives itself a height only. The panel goes by one answer for both
  axes, and a badge is the one that has it. }
procedure TTyBadgeControlTest.TestAToolBarInARelativePanelIsStillStretched;
var
  h: TTyRelativePanel;
  t: TTyToolBar;
begin
  FForm.SetBounds(20000, 100, 500, 300);
  h := TTyRelativePanel.Create(FForm);
  h.Parent := FForm;
  h.SetBounds(0, 0, 400, 200);
  t := TTyToolBar.Create(FForm);
  t.Width := 90;
  t.Parent := h;
  h.SetRules(t, [traAlignParentLeft, traAlignParentRight]);
  FForm.Show;
  Application.ProcessMessages;
  AssertTrue(Format('as wide as the panel, %d', [t.Width]), t.Width > 350);
end;

procedure TTyBadgeControlTest.TestAlignedItTakesTheRoomOfItsSide;
var
  p: TTyPanel;
  B: TTyBadge;
  w, h: Integer;

  procedure Check(const AWhat: string; AWidth, AHeight: Integer);
  begin
    Application.ProcessMessages;
    AssertEquals(AWhat, Format('%d x %d', [AWidth, AHeight]), Format('%d x %d', [B.Width, B.Height]));
  end;

begin
  FForm.SetBounds(20000, 100, 500, 300);
  p := TTyPanel.Create(FForm);
  p.Parent := FForm;
  p.SetBounds(0, 0, 200, 100);
  B := TTyBadge.Create(FForm);
  B.Value := 88;
  B.Parent := p;
  FForm.Show;
  Application.ProcessMessages;
  w := B.Width;
  h := B.Height;
  B.Align := alTop;
  Check('at the top', p.ClientWidth, h);
  B.Value := 8;
  B.Value := 88;
  Check('with another value', p.ClientWidth, h);
  B.Align := alLeft;
  Check('at the left', w, p.ClientHeight);
  B.Align := alClient;
  Check('in all of it', p.ClientWidth, p.ClientHeight);
  p.Width := 150;
  Check('in all of a narrower one', p.ClientWidth, p.ClientHeight);
  B.Align := alNone;
  B.Value := 8;
  B.Value := 88;
  Check('no longer aligned', w, h);
  B.Anchors := [akLeft, akTop, akRight];
  p.Width := 170;
  Check('anchored to both sides it is stretched', w + 20, h);
  B.Anchors := [akLeft, akTop];
  B.Target := p;
  Check('attached', w, h);
  AssertTrue('attached it is in its corner', B.Left > p.ClientWidth div 2);
  B.Align := alTop;
  Check('attached and aligned', p.ClientWidth, h);
end;

procedure TTyBadgeControlTest.TestAlignedThePillIsDrawnAtItsSize;
var
  Ctl: TTyStyleController;
  p: TPanel;
  B: TBadgeAccess;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  bb: TRect;
  w, h: Integer;
  rtl: Boolean;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss('TyBadge { background: #3B82F6; color: #3B82F6; font-size: 12px; padding: 0px 4px; }');
    FForm.SetBounds(20000, 100, 300, 200);
    p := TPanel.Create(FForm);
    p.BevelOuter := bvNone;
    p.Color := clBlack;
    p.SetBounds(0, 0, 200, 100);
    p.Parent := FForm;
    B := TBadgeAccess.Create(FForm);
    B.Controller := Ctl;
    B.Value := 88;
    B.Parent := p;
    w := B.Width;
    h := B.Height;
    B.Align := alClient;
    FForm.Show;
    for rtl := False to True do
    begin
      if rtl then B.BiDiMode := bdRightToLeft;
      Application.ProcessMessages;
      AssertEquals('setup: in all of the panel', 200, B.Width);
      Bmp := TBitmap.Create;
      try
        Bmp.PixelFormat := pf32bit;
        Bmp.SetSize(B.Width, B.Height);
        Bmp.Canvas.Brush.Color := clBlack;
        Bmp.Canvas.FillRect(0, 0, B.Width, B.Height);
        p.PaintTo(Bmp.Canvas, 0, 0);
        Reread := TBGRABitmap.Create(Bmp);
        try
          bb := BlueCoreBBox(Reread);
        finally
          Reread.Free;
        end;
      finally
        Bmp.Free;
      end;
      AssertEquals('as wide as the pill is', w, bb.Right - bb.Left, 2);
      AssertEquals('and as high', h, bb.Bottom - bb.Top, 2);
      if rtl then
        AssertTrue(Format('right to left: at the right, %d', [bb.Left]), bb.Left > 100)
      else
        AssertTrue(Format('at the start, %d', [bb.Left]), bb.Left < 20);
      AssertEquals('in the middle', 100, bb.Top + bb.Bottom, 3);
    end;
  finally
    FreeAndNil(FForm);
    Ctl.Free;
  end;
end;

{ The badge comes first in the container, which closes the gap when it leaves, and the target moves
  while the badge takes its place on it. On a button it was put in twice: the bars divided by zero,
  and a form with a stack panel raised as it was freed. On a label it stayed where that had been. }
procedure TTyBadgeControlTest.TestATargetGivenWhileItShows;
const
  Hosts: array[0..9] of TWinControlClass = (TTyPanel, TTyToolBar, TTyToolBarEx, TTyToolGroupPanel,
    TTyControlBar, TTyCoolBar, TTyAccordion, TTyStackPanel, TTyFlowPanel, TTyRelativePanel);
  Targets: array[0..1] of TControlClass = (TTyButton, TTyLabel);
var
  i, k: Integer;
  h: TWinControl;
  t: TControl;
  B: TTyBadge;
  what: string;

  procedure CheckCorner(const AWhen: string);
  begin
    Application.ProcessMessages;
    if t is TWinControl then
    begin
      AssertTrue(what + AWhen + ': it is in the target', B.Parent = t);
      AssertEquals(what + AWhen, Format('%d,%d', [TWinControl(t).ClientWidth - TyBadgeInset,
        TWinControl(t).ClientHeight - TyBadgeInset]), Format('%d,%d', [B.Left + B.Width, B.Top + B.Height]));
    end
    else
      AssertEquals(what + AWhen, Format('%d,%d', [t.Left + t.Width - TyBadgeInset,
        t.Top + t.Height - TyBadgeInset]), Format('%d,%d', [B.Left + B.Width, B.Top + B.Height]));
  end;

begin
  for i := 0 to High(Hosts) do
    for k := 0 to High(Targets) do
    begin
      FreeAndNil(FForm);
      SetUp;
      FForm.SetBounds(20000, 100, 500, 300);
      h := Hosts[i].Create(FForm);
      h.Parent := FForm;
      h.SetBounds(0, 0, 450, 70);
      B := TTyBadge.Create(FForm);
      B.Value := 5;
      B.Parent := h;
      t := Targets[k].Create(FForm);
      t.SetBounds(60, 10, 80, 28);
      t.Parent := h;
      FForm.Show;
      Application.ProcessMessages;
      what := Targets[k].ClassName + ' in ' + Hosts[i].ClassName;
      B.Target := t;
      CheckCorner('');
      B.Target := nil;
      B.Parent := h;
      B.SendToBack;
      Application.ProcessMessages;
      B.Target := t;
      CheckCorner(', once more');
    end;
end;

procedure TTyBadgeControlTest.TestTheTargetTakenAway;
const
  Hosts: array[0..7] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyToolGroupPanel,
    TTyControlBar, TTyCoolBar, TTyAccordion, TTyStackPanel, TTyFlowPanel);
var
  i, on_: Integer;
  h: TWinControl;
  l: TTyLabel;
  B: TTyBadge;
  what, at_: string;
  hit: TRect;

  function Places: string;
  begin
    Application.ProcessMessages;
    Result := Format('badge %d,%d, label %d,%d', [B.Left, B.Top, l.Left, l.Top]);
  end;

begin
  for i := 0 to High(Hosts) do
    for on_ := 0 to 1 do
    begin
      FreeAndNil(FForm);
      SetUp;
      FForm.SetBounds(20000, 100, 500, 300);
      h := Hosts[i].Create(FForm);
      h.Parent := FForm;
      h.SetBounds(0, 0, 450, 70);
      B := TTyBadge.Create(FForm);
      B.Value := 5;
      B.Parent := h;
      l := TTyLabel.Create(FForm);
      l.Caption := 'A label';
      l.AutoSize := True;
      l.Parent := h;
      FForm.Show;
      Places;
      if on_ = 0 then B.Target := l else B.Target := h;
      what := 'in ' + Hosts[i].ClassName + BoolToStr(on_ = 0, ', on the label', ', on it');
      at_ := Places;
      h.ReAlign;
      AssertEquals(what + ': the gap is closed', Places, at_);
      B.Target := nil;
      at_ := Places;
      h.ReAlign;
      AssertEquals(what + ': it has its place among the others at once', Places, at_);
      AssertFalse(what + ': beside the label', IntersectRect(hit, B.BoundsRect, l.BoundsRect));
    end;
end;

procedure TTyBadgeControlTest.MoveTheTargetAlong(Sender: TObject);
begin
  Inc(FMoves);
  if FMoves < 1000 then TTyBadge(Sender).Target.Left := TTyBadge(Sender).Target.Left + 1;
end;

procedure TTyBadgeControlTest.TestAHandlerThatMovesTheTargetAlong;
var
  l: TTyLabel;
  B: TTyBadge;
begin
  FForm.SetBounds(20000, 100, 500, 300);
  l := TTyLabel.Create(FForm);
  l.SetBounds(20, 20, 80, 28);
  l.Parent := FForm;
  B := TTyBadge.Create(FForm);
  B.Value := 5;
  B.OnChangeBounds := @MoveTheTargetAlong;
  FForm.Show;
  B.Target := l;
  FMoves := 0;
  l.Left := 40;
  Application.ProcessMessages;
  AssertTrue(Format('it does not run after it for ever, %d', [FMoves]), FMoves < 10);
end;

{ ---- #782 ---- }

type
  TTargetAccess = class(TWinControl);

{ To take its size a control with AutoSize has LCL move its children to its top left, and counts them.
  The badge went back to its corner: "ChangeBounds loop detected". }
procedure TTyBadgeControlTest.TestOnATargetWithAutoSize;
const
  Kinds: array[0..9] of TWinControlClass = (TTyButton, TTyCheckBox, TTyEdit, TButton, TTyGroupBox,
    TGroupBox, TTyPanel, TPanel, TTyStackPanel, TTyToolBar);
var
  i: Integer;
  pos_: TTyBadgePosition;
  anchored: Boolean;
  anchors_: TAnchors;
  t, twin: TWinControl;
  B: TTyBadge;
  what: string;

  function Make: TWinControl;
  begin
    Result := Kinds[i].Create(FForm);
    Result.Align := alNone;
    Result.SetBounds(20, 20, 120, 40);
    Result.Parent := FForm;
    TTargetAccess(Result).Caption := 'Messages';
    if i > 3 then
      with TTyButton.Create(FForm) do
      begin
        SetBounds(10, 10, 90, 28);
        Parent := Result;
      end;
    Result.AutoSize := True;
  end;

  function At_(AControl: TWinControl): string;
  var
    k: Integer;
  begin
    Result := Format('%d x %d', [AControl.Width, AControl.Height]);
    for k := 0 to AControl.ControlCount - 1 do
      if AControl.Controls[k] <> B then
        Result := Result + Format(', %d,%d %d x %d', [AControl.Controls[k].Left,
          AControl.Controls[k].Top, AControl.Controls[k].Width, AControl.Controls[k].Height]);
  end;

  procedure Check(const AWhen: string);
  var
    want: TPoint;
  begin
    Application.ProcessMessages;
    { LCL's group box knows the height of its caption one layout late. }
    TTargetAccess(t).InvalidatePreferredSize;
    TTargetAccess(t).AdjustSize;
    TTargetAccess(twin).InvalidatePreferredSize;
    TTargetAccess(twin).AdjustSize;
    Application.ProcessMessages;
    AssertEquals(what + AWhen + ': the target is as without a badge', At_(twin), At_(t));
    want := TyBadgeCornerPos(Rect(0, 0, t.ClientWidth, t.ClientHeight), B.Width, B.Height,
      MulDiv(TyBadgeInset, FForm.Font.PixelsPerInch, 96), pos_);
    AssertEquals(what + AWhen + ': the badge is in its corner', Format('%d,%d', [want.X, want.Y]),
      Format('%d,%d', [B.Left, B.Top]));
  end;

  procedure Both(const ACaption: string; AFontSize: Integer);
  begin
    TTargetAccess(t).Caption := ACaption;
    TTargetAccess(twin).Caption := ACaption;
    TTargetAccess(t).Font.Size := AFontSize;
    TTargetAccess(twin).Font.Size := AFontSize;
  end;

begin
  for i := 0 to High(Kinds) do
    for pos_ in TTyBadgePosition do
      for anchored := False to True do
      begin
        { All corners on a button, which goes by its caption, and on a group box, which goes by its
          children. One is enough for the others. }
        if ((pos_ <> bpBottomRight) or anchored) and (i <> 0) and (i <> 4) then Continue;
        FreeAndNil(FForm);
        SetUp;
        FForm.SetBounds(20000, 100, 500, 300);
        FForm.Font.PixelsPerInch := 96;
        B := nil;
        t := Make;
        twin := Make;
        B := TTyBadge.Create(FForm);
        B.Value := 5;
        B.Position := pos_;
        if anchored then B.Anchors := [akRight, akBottom];
        B.Target := t;
        anchors_ := B.Anchors;
        what := Format('%s, corner %d, anchored %s', [Kinds[i].ClassName, Ord(pos_),
          BoolToStr(anchored, True)]);
        FForm.Show;
        Check('');
        B.Value := 120;
        Check(', another value');
        Both('Many more messages', 9);
        Check(', a longer caption');
        Both('M', 9);
        Check(', a shorter one');
        Both('M', 20);
        Check(', a larger font');
        FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 144, 500, 750);
        Check(', at 144');
        FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 144, 96, 750, 500);
        Check(', back at 96');
        AssertTrue(what + ': its Anchors, which are saved, are as they were', B.Anchors = anchors_);
      end;
end;

{ The panel asks the group box for its size, which has no AutoSize itself. }
procedure TTyBadgeControlTest.TestOnAGroupBoxInAPanelWithAutoSize;
var
  k: Integer;
  p: array[0..1] of TTyPanel;
  g: array[0..1] of TTyGroupBox;
  B: TTyBadge;

  procedure Check(const AWhen: string);
  begin
    Application.ProcessMessages;
    AssertEquals('the panel is as without a badge' + AWhen, Format('%d x %d', [p[1].Width, p[1].Height]),
      Format('%d x %d', [p[0].Width, p[0].Height]));
    AssertEquals('the group box too' + AWhen, Format('%d x %d', [g[1].Width, g[1].Height]),
      Format('%d x %d', [g[0].Width, g[0].Height]));
    AssertEquals('the badge is in its corner' + AWhen, g[0].ClientWidth
      - MulDiv(TyBadgeInset, FForm.Font.PixelsPerInch, 96), B.Left + B.Width);
  end;

begin
  FForm.SetBounds(20000, 100, 500, 300);
  FForm.Font.PixelsPerInch := 96;
  for k := 0 to 1 do
  begin
    p[k] := TTyPanel.Create(FForm);
    p[k].Parent := FForm;
    p[k].SetBounds(10, 10, 200, 100);
    g[k] := TTyGroupBox.Create(FForm);
    g[k].Parent := p[k];
    g[k].Align := alTop;
    g[k].Height := 60;
    with TTyButton.Create(FForm) do
    begin
      SetBounds(10, 20, 90, 28);
      Parent := g[k];
    end;
    p[k].AutoSize := True;
  end;
  B := TTyBadge.Create(FForm);
  B.Value := 5;
  B.Target := g[0];
  FForm.Show;
  Check('');
  B.Value := 120;
  Check(', another value');
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 144, 500, 750);
  Check(', at 144');
end;

{ LCL passes over a control that says it is not visible when it places one that is anchored to it. }
procedure TTyBadgeControlTest.TestAControlAnchoredToItHasItsPlace;
var
  auto: Boolean;
  p: TPanel;
  B: TTyBadge;
  l: TLabel;
begin
  for auto := False to True do
  begin
    FreeAndNil(FForm);
    SetUp;
    FForm.SetBounds(20000, 100, 400, 200);
    p := TPanel.Create(FForm);
    p.SetBounds(10, 10, 200, 40);
    p.Parent := FForm;
    with TTyButton.Create(FForm) do
    begin
      SetBounds(0, 0, 200, 40);
      Parent := p;
    end;
    B := TTyBadge.Create(FForm);
    B.Value := 5;
    B.Target := p;
    l := TLabel.Create(FForm);
    l.Caption := 'new';
    l.Parent := p;
    l.Anchors := [akTop, akRight];
    l.AnchorSide[akRight].Control := B;
    l.AnchorSide[akRight].Side := asrLeft;
    l.BorderSpacing.Right := 4;
    p.AutoSize := auto;
    FForm.Show;
    Application.ProcessMessages;
    AssertEquals(Format('beside the badge, AutoSize %s', [BoolToStr(auto, True)]), B.Left - 4,
      l.Left + l.Width);
    B.Value := 120;
    Application.ProcessMessages;
    AssertEquals(Format('and with a wider one, AutoSize %s', [BoolToStr(auto, True)]), B.Left - 4,
      l.Left + l.Width);
  end;
end;

procedure TTyBadgeControlTest.ToTheOtherCorner(Sender: TObject);
begin
  (FForm.FindComponent('Badge') as TTyBadge).Position := bpTopLeft;
end;

{ The panel moves with the right side of the form, and has nothing to paint for that. Its handler,
  which runs in the midst of the layout, moves the badge from one corner to another. }
procedure TTyBadgeControlTest.TestMovedWhileItsTargetIsLaidOutItIsRepainted;
{$IFDEF LCLWin32}
var
  p: TPanel;
  B: TTyBadge;
  was, r: TRect;
begin
  FForm.SetBounds(20000, 100, 300, 200);
  p := TPanel.Create(FForm);
  p.SetBounds(50, 0, 200, 100);
  p.Anchors := [akTop, akRight];
  p.Parent := FForm;
  B := TTyBadge.Create(FForm);
  B.Name := 'Badge';
  B.Value := 5;
  B.Target := p;
  FForm.Show;
  Application.ProcessMessages;
  Windows.ValidateRect(p.Handle, nil);
  was := B.BoundsRect;
  FForm.Width := 320;
  AssertEquals('setup: the panel has moved', 70, p.Left);
  AssertFalse('setup: with nothing to paint', Windows.GetUpdateRect(p.Handle, @r, False));
  p.OnChangeBounds := @ToTheOtherCorner;
  FForm.Width := 340;
  AssertTrue('setup: the badge is in the other corner', B.Left < was.Left);
  AssertTrue('the panel has something to paint', Windows.GetUpdateRect(p.Handle, @r, False));
  AssertEquals('from where the badge is', Format('%d,%d', [B.Left, B.Top]),
    Format('%d,%d', [r.Left, r.Top]));
  AssertEquals('to where it was', Format('%d,%d', [was.Right, was.Bottom]),
    Format('%d,%d', [r.Right, r.Bottom]));
end;
{$ELSE}
begin
  Ignore('asks the Win32 window system for the update region');
end;
{$ENDIF}

procedure TTyBadgeControlTest.Count(Sender: TObject);
begin
  Inc(FMoves);
end;

procedure TTyBadgeControlTest.TestItIsThereSaveForTheLayout;
var
  p: TPanel;
  B: TTyBadge;
begin
  FForm.SetBounds(20000, 100, 300, 200);
  FForm.Font.PixelsPerInch := 96;
  p := TPanel.Create(FForm);
  p.SetBounds(0, 0, 200, 100);
  p.Parent := FForm;
  B := TTyBadge.Create(FForm);
  B.Value := 5;
  B.Target := p;
  FForm.Show;
  Application.ProcessMessages;
  B.OnResize := @Count;
  FMoves := 0;
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 144, 300, 450);
  Application.ProcessMessages;
  AssertEquals('its OnResize runs when the form is scaled', 1, FMoves);
  FForm.DisableAutoSizing;
  try
    AssertTrue('there while no layout can run', B.IsControlVisible);
  finally
    FForm.EnableAutoSizing;
  end;
  p.Visible := False;
  AssertTrue('its own Visible, not the panel''s', B.IsControlVisible);
  AssertFalse('it does not show with the panel', B.IsVisible);
  p.Visible := True;
  B.Visible := False;
  AssertFalse('nor by its own Visible', B.IsVisible or B.IsControlVisible);
end;

initialization
  RegisterTest(TTyBadgeRulesTest);
  RegisterTest(TTyBadgeControlTest);
end.
