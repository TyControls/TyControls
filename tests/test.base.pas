unit test.base;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Controls, Forms, ExtCtrls, StdCtrls, LCLIntf, LCLType, TypInfo, fpcunit,
  testregistry,
  tyControls.Types, tyControls.Base,
  tyControls.Panel, tyControls.GroupBox, tyControls.ComboBox, tyControls.Button, tyControls.TyLabel,
  tyControls.Edit, tyControls.ToolBar, tyControls.ToolBarEx, tyControls.ToolGroupPanel,
  tyControls.ControlBar, tyControls.CoolBar, tyControls.Accordion, tyControls.ExPanel,
  tyControls.PageScroller, tyControls.Controller, tyControls.Form;
type
  TTestStyleControl = class(TTyCustomControl)
  protected
    function GetStyleTypeKey: string; override;
  public
    procedure SetHover(AValue: Boolean);
    procedure SetPressed(AValue: Boolean);
    function PublicCurrentStates: TTyStateSet;
  end;

  TBaseTest = class(TTestCase)
  published
    procedure TestNormalState;
    procedure TestHoverState;
    procedure TestPressedAddsActive;
    procedure TestDisabledState;
    procedure TestStyleTypeKey;
    procedure TestBaselinePropertiesPublished;
    procedure TestEnabledReachesTheWidgetset;
    procedure TestDisabledReachesTheWidgetset;
  end;

  { A control with AutoSize that asks for the size it is told to ask for: 60 x 17 at first. }
  TAskingControl = class(TGraphicControl)
  private
    FWant: TSize;
  protected
    procedure CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
      WithThemeSpace: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Ask(AWidth, AHeight: Integer);
  end;

  { #759: controls with AutoSize in the containers that lay their children out themselves. LCL
    sizes a control only on a form that shows, so these forms do, off the screen. }
  TAutoSizeChildTest = class(TTestCase)
  private
    FForm: TForm;
    FHost: TWinControl;
    FChild: TAskingControl;
    FLeaving: TControl;
    FWidthAsItLeft: Integer;
    procedure LetItGo(Sender: TObject);
    procedure Host(AClass: TWinControlClass; AAlign: TAlign = alTop);
    function Beside: TTyButton;
    procedure Check(const AWhat: string; AWidth, AHeight: Integer);
    procedure CheckMiddle(const AWhat: string; AOther: TControl);
    procedure Rescale(AFrom, ATo: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheAxesAControlSizesItselfOn;
    procedure TestTheBoundsInASlot;
    procedure TestToolBarEx;
    procedure TestToolBar;
    procedure TestAToolThatIsNotYetAsHighAsItMustBe;
    procedure TestAWrappingButtonOnAToolBar;
    procedure TestAToolInTheOverflowGoesByTheSizeItAsksForNow;
    procedure TestToolGroupPanel;
    procedure TestAToolInTheOverflowKeepsWhatIsNotItsToAsk;
    procedure TestToolGroupPanelWithAnAutoSizeOfItsOwn;
    procedure TestToolGroupPanelScalesAnAnchoredToolOnce;
    procedure TestAToolBarAsLongAsItsBand;
    procedure TestControlBar;
    procedure TestControlBarWithoutRowSnap;
    procedure TestCoolBar;
    procedure TestVerticalCoolBar;
    procedure TestAccordion;
    procedure TestAnAccordionSection;
    procedure TestPageScroller;
    procedure TestRealControlsInEveryContainer;
    procedure TestABarAsHighAsItsRowsInAnotherBar;
    procedure TestABarAlignedToTheTopIsScaledWithItsTools;
    procedure TestHeightsAreScaledWhereTheContainerGoesByThem;
    procedure TestAPageScrollerScalesItsContent;
    procedure TestAChildThatLeavesWhileItsContainerIsScaled;
    procedure TestOneWiderThanItsRoom;
  end;

  { #772: the bars with an AutoSize of their own. }
  TAutoSizeBarTest = class(TTestCase)
  private
    FForm: TForm;
    FBar, FTwin: TWinControl;
    FChild: TAskingControl;
    FButton: TTyButton;
    procedure Bars(AClass: TWinControlClass; AAlign: TAlign; ATwin: Boolean = True);
    procedure Check(const AWhat: string; AWidth, AHeight: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAlignedToTheTop;
    procedure TestAToolBarAsWideAsItsTools;
    procedure TestAToolBarAtTheSide;
    procedure TestAToolBarWithAnOverflow;
    procedure TestABandHost;
    procedure TestAVerticalCoolBar;
    procedure TestAVerticalCoolBarRightToLeft;
    procedure TestAVerticalCoolBarHoldsAWideButton;
    procedure TestAToolBarWithTheLengthOfItsBand;
    procedure TestABarInABar;
    procedure TestSavedAndRead;
    procedure TestTurnedOnAndOff;
  end;

  { #790: which of the two classes for a title bar a control gets, and when. }
  TOnTitleBarClassTest = class(TTestCase)
  private
    FForm: TForm;
    FCtl: TTyStyleController;
    FBar: TTyTitleBar;
    FButton: TTyButton;
    function Ink(const AStates: TTyStateSet = []): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAFaceKeepsItsInkAndNoFaceTakesTheBars;
    procedure TestAWashOrAPlateInTheBarsColourIsNoFace;
    procedure TestTheStyleOverrideGivesAndTakesTheFace;
    procedure TestOffTheBarNothingChanges;
    procedure TestTheUsersOnTitleBarRuleWins;
    procedure TestAClassForTheMomentStaysLast;
    procedure TestABareRuleThatPaintsAFaceStands;
    procedure TestAGraphicControl;
    procedure TestWhatIsAFace;
    procedure TestABarOfNoOneColour;
    { A background somebody gave without an ink for it -- the way round #790 -- takes the ink that
      can be read on it. }
    procedure TestABackgroundWithoutAnInkTakesTheOneThatReads;
    procedure TestTheSecondLookIsAskedForOnlyWhenItIsNeeded;
  end;

  { A title bar that is not the active window's, for TyTitleBarInactive. }
  TInactiveBar = class(TTyTitleBar, ITyTitleBarState)
  public
    function TitleBarInactive: Boolean;
  end;

  { A container of another lineage that says what its background is, as TTyFrame does. }
  THostBox = class(TCustomControl, ITyBackgroundHost)
  public
    Fill: TTyFill;
    function OwnBackground(out AFill: TTyFill): Boolean;
  end;

  { #790: a control in a container on the bar. What lies behind it is the container's face, if
    that has one. }
  TOnTitleBarContainerTest = class(TTestCase)
  private
    FForm: TForm;
    FCtl: TTyStyleController;
    FBar: TInactiveBar;
    FButton: TTyButton;
    function Panel(AParent: TWinControl; const AOverride: string): TTyPanel;
    procedure Check(const AWhat: string; AParent: TWinControl; AOnTheBar: Boolean);
    procedure CheckDark(const AWhat: string; AParent: TWinControl; const AInk: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAContainerWithAFaceIsNoTitleBar;
    procedure TestOneWithoutAFaceLeavesTheBar;
    { ... but not where its own ink cannot be read: an application made the panel dark. }
    procedure TestADarkContainerTakesTheInkThatReads;
    procedure TestAContainersOwnClass;
    procedure TestContainersInContainers;
    procedure TestTheBarsOwnSweepIsNoFace;
    procedure TestContainersOfTheLCLAndHosts;
    procedure TestALabelInAPanel;
    procedure TestTheWalkAsksEachContainerOnce;
  end;

implementation

function TTestStyleControl.GetStyleTypeKey: string;
begin
  Result := 'TyButton';
end;

procedure TTestStyleControl.SetHover(AValue: Boolean);
begin
  FHover := AValue;
end;

procedure TTestStyleControl.SetPressed(AValue: Boolean);
begin
  FPressed := AValue;
end;

function TTestStyleControl.PublicCurrentStates: TTyStateSet;
begin
  Result := CurrentStates;
end;

procedure TBaseTest.TestNormalState;
var
  ctl: TTestStyleControl;
begin
  ctl := TTestStyleControl.Create(nil);
  try
    AssertTrue('normal present', tysNormal in ctl.PublicCurrentStates);
    AssertFalse('hover absent', tysHover in ctl.PublicCurrentStates);
  finally
    ctl.Free;
  end;
end;

procedure TBaseTest.TestHoverState;
var
  ctl: TTestStyleControl;
begin
  ctl := TTestStyleControl.Create(nil);
  try
    ctl.SetHover(True);
    AssertTrue('hover present', tysHover in ctl.PublicCurrentStates);
  finally
    ctl.Free;
  end;
end;

procedure TBaseTest.TestPressedAddsActive;
var
  ctl: TTestStyleControl;
begin
  ctl := TTestStyleControl.Create(nil);
  try
    ctl.SetPressed(True);
    AssertTrue('active present', tysActive in ctl.PublicCurrentStates);
  finally
    ctl.Free;
  end;
end;

procedure TBaseTest.TestDisabledState;
var
  ctl: TTestStyleControl;
begin
  ctl := TTestStyleControl.Create(nil);
  try
    ctl.Enabled := False;
    AssertTrue('disabled present', tysDisabled in ctl.PublicCurrentStates);
    AssertFalse('normal absent when disabled', tysNormal in ctl.PublicCurrentStates);
  finally
    ctl.Free;
  end;
end;

procedure TBaseTest.TestStyleTypeKey;
var
  ctl: TTestStyleControl;
begin
  ctl := TTestStyleControl.Create(nil);
  try
    AssertEquals('typekey', 'TyButton', ctl.GetStyleTypeKey);
  finally
    ctl.Free;
  end;
end;

procedure TBaseTest.TestBaselinePropertiesPublished;
{ Baseline props must be PUBLISHED (streamable + Object Inspector) on controls
  that previously omitted them. RTTI: GetPropInfo returns nil for a non-published
  property. }
var P: TTyPanel; G: TTyGroupBox; C: TTyComboBox;
begin
  P := TTyPanel.Create(nil);
  G := TTyGroupBox.Create(nil);
  C := TTyComboBox.Create(nil);
  try
    AssertTrue('Panel.Font published',     GetPropInfo(P, 'Font') <> nil);
    AssertTrue('Panel.Hint published',     GetPropInfo(P, 'Hint') <> nil);
    AssertTrue('Panel.ShowHint published', GetPropInfo(P, 'ShowHint') <> nil);
    AssertTrue('GroupBox.Font published',  GetPropInfo(G, 'Font') <> nil);
    AssertTrue('ComboBox.Font published',  GetPropInfo(C, 'Font') <> nil);
    AssertTrue('Panel.TabOrder published (TWinControl)', GetPropInfo(P, 'TabOrder') <> nil);
  finally P.Free; G.Free; C.Free; end;
end;

{ These two are the only tests in the suite that need a REAL native window. The console
  runner never calls Application.Initialize, so the widgetset's window classes are
  unregistered and CreateHandle fails with 1407 (cannot find window class). Do it once,
  lazily, so the other ~3960 handle-less tests keep starting as fast as they do now. }
var
  WidgetSetReady: Boolean = False;

procedure NeedWidgetSet;
begin
  if WidgetSetReady then Exit;
  Forms.Application.Initialize;
  WidgetSetReady := True;
end;

{ Both of these guard ONE bug, from its two sides: TTyCustomControl used to answer
  CM_ENABLEDCHANGED with a bare Invalidate and no `inherited`, which swallowed the message
  before TWinControl could run EnableWindow(Handle, Enabled).

  What that produced is nastier than "the control looks wrong", which is why a repaint test
  would never have caught it: the control repainted in the RIGHT state every time. Only the
  native window disagreed. A control whose handle was created while disabled — the normal
  case for anything a form arms after streaming, e.g. TTyTransfer's rail — stayed
  input-DEAD forever: it drew itself enabled, the user clicked it, and Windows dropped the
  message because the HWND was still disabled.

  So the assertion has to be about the WINDOW, not the control's own field. It needs a real
  handle, hence the form; LCLIntf.IsWindowEnabled is the LCL-wide spelling, so this is not a
  Win32-only test. }
procedure TBaseTest.TestEnabledReachesTheWidgetset;
var
  F: TForm;
  ctl: TTestStyleControl;
begin
  NeedWidgetSet;
  F := TForm.CreateNew(nil);
  try
    ctl := TTestStyleControl.Create(F);
    ctl.Parent := F;
    ctl.Enabled := False;
    F.HandleNeeded;
    ctl.HandleNeeded;
    AssertFalse('a control disabled BEFORE its handle exists must come up disabled',
      IsWindowEnabled(ctl.Handle));

    ctl.Enabled := True;
    AssertTrue('enabling after the handle exists must reach EnableWindow',
      IsWindowEnabled(ctl.Handle));
  finally
    F.Free;
  end;
end;

procedure TBaseTest.TestDisabledReachesTheWidgetset;
var
  F: TForm;
  ctl: TTestStyleControl;
begin
  NeedWidgetSet;
  F := TForm.CreateNew(nil);
  try
    ctl := TTestStyleControl.Create(F);
    ctl.Parent := F;
    F.HandleNeeded;
    ctl.HandleNeeded;
    AssertTrue('sanity: it starts enabled', IsWindowEnabled(ctl.Handle));

    ctl.Enabled := False;
    AssertFalse('disabling must reach EnableWindow too, or a "disabled" control still '
      + 'takes clicks', IsWindowEnabled(ctl.Handle));
  finally
    F.Free;
  end;
end;

{ ---- #759 ---- }

constructor TAskingControl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FWant.cx := 60;
  FWant.cy := 17;
  AutoSize := True;
end;

procedure TAskingControl.CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
  WithThemeSpace: Boolean);
begin
  PreferredWidth := FWant.cx;
  PreferredHeight := FWant.cy;
end;

procedure TAskingControl.Ask(AWidth, AHeight: Integer);
begin
  FWant.cx := AWidth;
  FWant.cy := AHeight;
  InvalidatePreferredSize;
  AdjustSize;
  Application.ProcessMessages;
end;

procedure TAutoSizeChildTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Position := poDesigned;
  FForm.SetBounds(20000, 100, 600, 400);
  FForm.Font.PixelsPerInch := 96;
  FHost := nil;
  FChild := nil;
end;

procedure TAutoSizeChildTest.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TAutoSizeChildTest.Host(AClass: TWinControlClass; AAlign: TAlign);
begin
  FHost := AClass.Create(FForm);
  FHost.Parent := FForm;
  FHost.SetBounds(0, 0, 300, 60);
  FHost.Align := AAlign;
  FChild := TAskingControl.Create(FForm);
  FChild.Parent := FHost;
end;

function TAutoSizeChildTest.Beside: TTyButton;
begin
  Result := TTyButton.Create(FForm);
  Result.Width := 80;
  Result.Parent := FHost;
end;

procedure TAutoSizeChildTest.Check(const AWhat: string; AWidth, AHeight: Integer);
begin
  AssertEquals(AWhat + ': its size', Format('%d x %d', [AWidth, AHeight]),
    Format('%d x %d', [FChild.Width, FChild.Height]));
end;

procedure TAutoSizeChildTest.CheckMiddle(const AWhat: string; AOther: TControl);
begin
  AssertTrue(AWhat + ': the row is as high as it', AOther.Height >= FChild.Height);
  AssertTrue(Format('%s: in the middle of the row, %d..%d beside %d..%d', [AWhat, FChild.Top,
    FChild.Top + FChild.Height, AOther.Top, AOther.Top + AOther.Height]),
    Abs(2 * FChild.Top + FChild.Height - 2 * AOther.Top - AOther.Height) <= 1);
end;

procedure TAutoSizeChildTest.Rescale(AFrom, ATo: Integer);
begin
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, FForm.Width, MulDiv(FForm.Width, ATo, AFrom));
  Application.ProcessMessages;
end;

procedure TAutoSizeChildTest.TestTheAxesAControlSizesItselfOn;
var
  p: TPanel;

  function Axes(AControl: TControl): string;
  var
    w, h: Boolean;
  begin
    TyKeepsSize(AControl, w, h);
    Result := '';
    if w then Result := 'width ';
    if h then Result := Result + 'height';
    Result := Trim(Result);
  end;

begin
  Host(TPanel);
  AssertEquals('it asks for both', 'width height', Axes(FChild));
  FChild.Ask(60, 0);
  AssertEquals('it asks for no height, as a push button', 'width', Axes(FChild));
  FChild.Ask(60, 17);
  FChild.Anchors := [akLeft, akTop, akRight];
  AssertEquals('anchored left and right', 'height', Axes(FChild));
  FChild.Anchors := [akLeft, akTop, akBottom];
  AssertEquals('anchored top and bottom', 'width', Axes(FChild));
  FChild.Anchors := [akLeft, akTop];
  FChild.Align := alTop;
  AssertEquals('aligned to the top', 'height', Axes(FChild));
  FChild.Align := alNone;
  FChild.AutoSize := False;
  AssertEquals('without AutoSize', '', Axes(FChild));
  { LCL's panel goes down to nothing without children (csAutoSize0x0). }
  p := TPanel.Create(FForm);
  p.Parent := FHost;
  p.AutoSize := True;
  AssertEquals('a control that may be 0 x 0', 'width height', Axes(p));
end;

procedure TAutoSizeChildTest.TestTheBoundsInASlot;

  function Got(ARightToLeft: Boolean): string;
  begin
    with TyBoundsInSlot(FChild, Rect(10, 20, 110, 61), ARightToLeft) do
      Result := Format('%d,%d %dx%d', [Left, Top, Right - Left, Bottom - Top]);
  end;

begin
  Host(TPanel);
  FChild.SetBounds(0, 0, 60, 17);
  AssertEquals('its size, at the start, in the middle', '10,32 60x17', Got(False));
  AssertEquals('right to left', '50,32 60x17', Got(True));
  FChild.Anchors := [akLeft, akTop, akRight];
  AssertEquals('the width of the slot', '10,32 100x17', Got(False));
  FChild.Anchors := [akLeft, akTop, akBottom];
  AssertEquals('the height of the slot', '10,20 60x41', Got(False));
  FChild.Anchors := [akLeft, akTop];
  FChild.SetBounds(0, 0, 200, 90);
  AssertEquals('larger than the slot: from its top', '10,20 200x90', Got(False));
  AssertEquals('and from its right', '-90,20 200x90', Got(True));
  FChild.AutoSize := False;
  AssertEquals('without AutoSize the slot', '10,20 100x41', Got(False));
end;

procedure TAutoSizeChildTest.TestToolBarEx;
var
  b: TTyButton;
begin
  Host(TTyToolBarEx);
  TTyToolBarEx(FHost).ButtonHeight := 30;
  b := Beside;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  CheckMiddle('shown', b);
  AssertEquals('the button has the row''s height', 30, b.Height);
  AssertTrue('the button after it', b.Left >= FChild.Left + 60);
  FChild.Ask(90, 50);
  Check('grown', 90, 50);
  CheckMiddle('grown', b);
  AssertEquals('the row grows with it', 50, b.Height);
  AssertTrue('and so does the bar', FHost.Height >= 50);
  FChild.Ask(20, 8);
  Check('smaller again', 20, 8);
  AssertEquals('and the row', 30, b.Height);
  FForm.Width := 400;
  FChild.Visible := False;
  Application.ProcessMessages;
  FChild.Visible := True;
  Application.ProcessMessages;
  Check('hidden and shown', 20, 8);
end;

procedure TAutoSizeChildTest.TestToolBar;
var
  b: TTyButton;
begin
  Host(TTyToolBar);
  TTyToolBar(FHost).ButtonHeight := 30;
  b := Beside;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  CheckMiddle('shown', b);
  { Higher than ButtonHeight the bar cut it to that, and AutoSize undid it. }
  FChild.Ask(90, 50);
  Check('grown', 90, 50);
  AssertEquals('the row grows with it', 50, b.Height);
  CheckMiddle('grown', b);
end;

{ LCL gives a control its Constraints.MinHeight with its next bounds. The first layout took the
  height from before that for the row, and cut a higher tool to it for good. }
procedure TAutoSizeChildTest.TestAToolThatIsNotYetAsHighAsItMustBe;
var
  high: TTyPanel;
begin
  Host(TTyToolBar);
  TTyToolBar(FHost).ButtonHeight := 30;
  high := TTyPanel.Create(FForm);
  high.SetBounds(100, 0, 50, 45);
  high.Parent := FHost;
  FChild.Constraints.MinHeight := 50;
  AssertTrue('setup: not yet', FChild.Height < 50);
  FForm.Show;
  Check('shown', 60, 50);
  AssertEquals('the other one keeps its height', 45, high.Height);
end;

procedure TAutoSizeChildTest.TestAWrappingButtonOnAToolBar;
var
  b: TTyButton;
  h: Integer;
begin
  { The one button that asks for a height: its caption wraps. }
  Host(TTyToolBar);
  TTyToolBar(FHost).ButtonHeight := 90;
  b := Beside;
  b.WordWrap := True;
  b.Caption := 'One';
  b.AutoSize := True;
  FForm.Show;
  Application.ProcessMessages;
  h := b.Height;
  AssertTrue(Format('its own height, %d, not the row''s', [h]), h < 90);
  AssertEquals('in the middle of the row', FHost.ClientHeight div 2, b.Top + h div 2, 3);
end;

{ LCL sizes no hidden control: the tool had the size it was last on the bar with, and the row was
  as high as that, and it was taken not to fit. }
procedure TAutoSizeChildTest.TestAToolInTheOverflowGoesByTheSizeItAsksForNow;
var
  b: TTyButton;
begin
  Host(TTyToolBarEx);
  TTyToolBarEx(FHost).ButtonHeight := 30;
  b := Beside;
  FHost.RemoveControl(FChild);
  FHost.InsertControl(FChild);
  FForm.Show;
  FChild.Ask(200, 50);
  AssertEquals('setup: the row is as high as it', 50, b.Height);
  FForm.Width := 200;
  Application.ProcessMessages;
  AssertFalse('setup: it is in the overflow', FChild.Visible);
  AssertEquals('it counts for the row there too', 50, b.Height);
  FChild.Ask(200, 8);
  FHost.Realign;
  Application.ProcessMessages;
  AssertFalse('setup: it is still in the overflow', FChild.Visible);
  AssertEquals('lower, it leaves the row its height', 30, b.Height);
  FChild.Ask(20, 8);
  FHost.Realign;
  Application.ProcessMessages;
  AssertEquals('the row goes by the height it asks for now', 30, b.Height);
  AssertTrue('and the fit by the width', FChild.Visible);
  Check('back on the bar', 20, 8);
end;

{ The width of a tool that is anchored left and right is not for it to ask for, nor the height of one
  that is anchored at the top and the bottom. }
procedure TAutoSizeChildTest.TestAToolInTheOverflowKeepsWhatIsNotItsToAsk;
var
  b: TAskingControl;
begin
  Host(TTyToolBarEx);
  TTyToolBarEx(FHost).ButtonHeight := 30;
  Beside;
  FHost.RemoveControl(FChild);
  FHost.InsertControl(FChild);
  FChild.Anchors := [akLeft, akTop, akRight];
  FChild.Width := 200;
  b := TAskingControl.Create(FForm);
  b.Anchors := [akLeft, akTop, akBottom];
  b.Parent := FHost;
  FForm.Show;
  Application.ProcessMessages;
  AssertTrue('setup: all on the bar', FChild.Visible and b.Visible);
  FForm.Width := 200;
  FHost.Realign;
  Application.ProcessMessages;
  AssertFalse('setup: in the overflow', FChild.Visible or b.Visible);
  AssertEquals('the width it was given', 200, FChild.Width);
  AssertEquals('the height of the row', 30, b.Height);
end;

{ This panel leaves anchors to LCL: a tool that is anchored left and right gets its width from there,
  and every tool the height of the row. It is not scaled besides, as on a tool bar. }
procedure TAutoSizeChildTest.TestToolGroupPanelScalesAnAnchoredToolOnce;
var
  tool: TTyPanel;
  i: Integer;

  function Size_: string;
  begin
    Result := Format('%d x %d', [tool.Width, tool.Height]);
  end;

begin
  for i := 0 to 1 do
  begin
    FreeAndNil(FForm);
    SetUp;
    Host(TTyToolGroupPanel);
    FChild.Visible := False;
    FHost.SetBounds(0, 0, 600, 200);
    tool := TTyPanel.Create(FForm);
    tool.SetBounds(130, 0, 340, 20);
    tool.Anchors := [akLeft, akTop, akRight];
    if i = 1 then tool.Anchors := [akLeft, akTop, akRight, akBottom];
    tool.Parent := FHost;
    FForm.Show;
    Application.ProcessMessages;
    AssertEquals('setup', '340 x 26', Size_);
    Rescale(96, 144);
    AssertEquals('at 144', '510 x 39', Size_);
    Rescale(144, 96);
    AssertEquals('and back at 96', '340 x 26', Size_);
  end;
end;

{ In a vertical cool bar a band with a length has its tool bar as long as that: the bar does not
  size itself then. }
procedure TAutoSizeChildTest.TestAToolBarAsLongAsItsBand;
var
  t: TTyToolBar;
begin
  Host(TTyCoolBar, alLeft);
  TTyCoolBar(FHost).Vertical := True;
  t := TTyToolBar.Create(FForm);
  t.Parent := FHost;
  with TTyButton.Create(FForm) do Parent := t;
  FForm.Show;
  Application.ProcessMessages;
  AssertTrue('setup: as high as its row', t.Height < 100);
  TTyCoolBar(FHost).SetBandWidth(t, 120);
  Application.ProcessMessages;
  AssertEquals('as long as its band', 120, t.Height);
  TTyCoolBar(FHost).SetBandWidth(t, 90);
  Application.ProcessMessages;
  AssertEquals('and shorter', 90, t.Height);
  TTyCoolBar(FHost).SetBandWidth(t, 900);
  Application.ProcessMessages;
  AssertTrue(Format('longer than the bar it is cut to it, %d in %d', [t.Top + t.Height,
    FHost.ClientHeight]), t.Top + t.Height <= FHost.ClientHeight);
end;

procedure TAutoSizeChildTest.TestToolGroupPanelWithAnAutoSizeOfItsOwn;
var
  b: TTyButton;
begin
  Host(TTyToolGroupPanel, alNone);
  FHost.AutoSize := True;
  FForm.Show;
  Application.ProcessMessages;
  Check('alone in it', 60, 17);
  AssertTrue('the panel holds it', FHost.ClientHeight >= FChild.Top + 17);
  AssertTrue('and no more than its row and the frame', FHost.Height < 60);
  b := Beside;
  Application.ProcessMessages;
  AssertEquals('one beside or below it has the row''s height', 26, b.Height, 6);
  AssertTrue('the panel holds both', FHost.ClientHeight >= b.Top + b.Height);
end;

procedure TAutoSizeChildTest.TestToolGroupPanel;
var
  b: TTyButton;
begin
  Host(TTyToolGroupPanel, alNone);
  FHost.Height := 120;
  b := Beside;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  CheckMiddle('shown', b);
  FChild.Ask(90, 50);
  Check('grown', 90, 50);
  AssertEquals('the row grows with it', 50, b.Height);
end;

procedure TAutoSizeChildTest.TestControlBar;
var
  b: TTyButton;
begin
  Host(TTyControlBar);
  TTyControlBar(FHost).RowSize := 40;
  b := Beside;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  AssertEquals('the button fills the row', 40, b.Height);
  CheckMiddle('shown', b);
  FChild.Ask(90, 70);
  Check('grown', 90, 70);
  AssertEquals('the row grows with it', 70, b.Height);
  { Wider than the bar: a band was cut to the row, and AutoSize undid it. }
  FChild.Ask(900, 17);
  Check('wider than the bar', 900, 17);
end;

procedure TAutoSizeChildTest.TestControlBarWithoutRowSnap;
begin
  Host(TTyControlBar);
  TTyControlBar(FHost).RowSnap := False;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  FChild.Ask(900, 50);
  Check('wider than the bar', 900, 50);
end;

procedure TAutoSizeChildTest.TestCoolBar;
var
  b: TTyButton;
begin
  Host(TTyCoolBar);
  TTyCoolBar(FHost).RowSize := 40;
  b := Beside;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  AssertEquals('the button fills the row', 40, b.Height);
  CheckMiddle('shown', b);
  FChild.Ask(90, 70);
  Check('grown', 90, 70);
  AssertEquals('the row grows with it', 70, b.Height);
  FChild.Ask(900, 17);
  Check('wider than the bar', 900, 17);
end;

procedure TAutoSizeChildTest.TestVerticalCoolBar;
begin
  Host(TTyCoolBar, alLeft);
  TTyCoolBar(FHost).Vertical := True;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  FChild.Ask(20, 900);
  Check('longer than the column', 20, 900);
end;

procedure TAutoSizeChildTest.TestAccordion;
begin
  Host(TTyAccordion, alClient);
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  AssertEquals('at the start', 0, FChild.Left);
  FHost.BiDiMode := bdRightToLeft;
  Application.ProcessMessages;
  Check('right to left', 60, 17);
  AssertEquals('at the right', FHost.ClientWidth, FChild.Left + FChild.Width);
  FHost.BiDiMode := bdLeftToRight;
  FChild.Anchors := [akLeft, akTop, akRight];
  Application.ProcessMessages;
  Check('anchored left and right it fills the width', FHost.ClientWidth, 17);
  FChild.Ask(60, 40);
  Check('and has its own height', FHost.ClientWidth, 40);
end;

{ A section with AutoSize is as high as its content. It had a share of the room like the others,
  and floated in the middle of that; collapsed it covered the next one. }
procedure TAutoSizeChildTest.TestAnAccordionSection;
var
  s: array[0..2] of TTyExPanel;
  i, h: Integer;
  c: TAskingControl;
  acc: TTyAccordion;

  procedure Stacked(const AWhat: string);
  begin
    Application.ProcessMessages;
    AssertEquals(AWhat + ': the first section is at the top', 0, s[0].Top);
    AssertEquals(AWhat + ': it is as high as its content', h, s[0].Height);
    AssertEquals(AWhat + ': the second follows it', h, s[1].Top);
    AssertEquals(AWhat + ': the third follows that', h + s[1].Height, s[2].Top, 4);
  end;

begin
  FHost := TTyAccordion.Create(FForm);
  acc := TTyAccordion(FHost);
  FHost.Parent := FForm;
  FHost.Align := alClient;
  for i := 0 to 2 do
  begin
    s[i] := TTyExPanel.Create(FForm);
    s[i].AnimationDuration := 0;
    c := TAskingControl.Create(FForm);
    c.Parent := s[i];
    s[i].Parent := FHost;
  end;
  s[0].AutoSize := True;
  FForm.Show;
  Application.ProcessMessages;
  h := s[0].Height;
  AssertTrue('setup: it is lower than a third of the room', h < FHost.ClientHeight div 3);
  Stacked('open');
  AssertEquals('the others share what is left', FHost.ClientHeight, s[2].Top + s[2].Height);
  s[1].Collapsed := True;
  Stacked('another one collapsed');
  s[1].Collapsed := False;
  s[0].Collapsed := True;
  Application.ProcessMessages;
  AssertEquals('collapsed: it does not cover the next one', s[0].Top + s[0].Height, s[1].Top);
  s[0].Collapsed := False;
  Stacked('open again');
  acc.Spacing := 6;
  Application.ProcessMessages;
  AssertEquals('with a gap: only that between the two that share the room can be dragged', 1,
    acc.SplitterCount);
  s[0].AutoSize := False;
  FHost.Realign;
  Application.ProcessMessages;
  AssertTrue('without AutoSize it has its share', s[0].Height > h);
end;

procedure TAutoSizeChildTest.TestPageScroller;
begin
  Host(TTyPageScroller);
  TTyPageScroller(FHost).Orientation := psoHorizontal;
  TTyPageScroller(FHost).Control := FChild;
  FForm.Show;
  Application.ProcessMessages;
  Check('across', 60, 17);
  AssertEquals('in the middle', (FHost.ClientHeight - 17) div 2, FChild.Top, 1);
  TTyPageScroller(FHost).Orientation := psoVertical;
  Application.ProcessMessages;
  Check('down', 60, 17);
  FChild.Ask(90, 500);
  Check('longer than the scroller', 90, 500);
end;

type
  TCaptionAccess = class(TControl);

{ The library's and LCL's own controls, through what makes them ask for another size. }
procedure TAutoSizeChildTest.TestRealControlsInEveryContainer;
const
  Hosts: array[0..7] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyToolGroupPanel,
    TTyControlBar, TTyCoolBar, TTyAccordion, TTyPageScroller, TTyPanel);
  Kids: array[0..4] of TControlClass = (TTyLabel, TTyEdit, TTyButton, TLabel, TButton);
var
  i, k: Integer;
  c: TControl;
  what, first: string;

  function Size: string;
  begin
    Application.ProcessMessages;
    Result := Format('%d x %d', [c.Width, c.Height]);
  end;

begin
  for i := 0 to High(Hosts) do
    for k := 0 to High(Kids) do
    begin
      FreeAndNil(FForm);
      SetUp;
      FHost := Hosts[i].Create(FForm);
      FHost.Parent := FForm;
      FHost.Align := alTop;
      c := Kids[k].Create(FForm);
      TCaptionAccess(c).Caption := 'Caption';
      c.Parent := FHost;
      c.AutoSize := True;
      what := Kids[k].ClassName + ' in ' + Hosts[i].ClassName;
      FForm.Show;
      first := Size;
      TCaptionAccess(c).Caption := 'A caption that is much longer than that';
      TCaptionAccess(c).Font.Size := 24;
      Size;
      FForm.Width := 200;
      Size;
      FForm.Width := 600;
      TCaptionAccess(c).Caption := 'Caption';
      TCaptionAccess(c).Font.Size := 0;
      Size;
      AssertEquals(what + ': as before', first, Size);
      Rescale(96, 144);
      Rescale(144, 96);
      FHost.Visible := False;
      Size;
      FHost.Visible := True;
      AssertEquals(what + ': there and back', first, Size);
    end;
end;

{ A bar aligned to the top is as high as its rows, with AutoSize off as well. A tool bar, and a
  page scroller, gave it the height of their own row. }
procedure TAutoSizeChildTest.TestABarAsHighAsItsRowsInAnotherBar;
const
  Outer: array[0..3] of TWinControlClass = (TTyToolBar, TTyPageScroller, TTyControlBar, TTyCoolBar);
  Inner: array[0..3] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyControlBar, TTyCoolBar);
var
  i, k, h: Integer;
  bar: TWinControl;
  t: TTyButton;
  what: string;
begin
  for i := 0 to High(Outer) do
    for k := 0 to High(Inner) do
    begin
      FreeAndNil(FForm);
      SetUp;
      FHost := Outer[i].Create(FForm);
      FHost.Parent := FForm;
      FHost.Align := alTop;
      FHost.Height := 100;
      bar := Inner[k].Create(FForm);
      bar.Align := alTop;
      bar.Width := 150;
      t := TTyButton.Create(FForm);
      t.Width := 40;
      t.Parent := bar;
      bar.Parent := FHost;
      what := Inner[k].ClassName + ' in ' + Outer[i].ClassName;
      FForm.Show;
      Application.ProcessMessages;
      h := bar.Height;
      AssertTrue(what + ': it holds its row', bar.ClientHeight >= t.Top + t.Height);
      AssertTrue(what + ': it is held', FHost.ClientHeight >= bar.Top + h);
      AssertEquals(what + ': its width', 150, bar.Width);
      if bar is TTyCustomToolBar then TTyCustomToolBar(bar).ButtonHeight := 60
      else TTyCustomControlBar(bar).RowSize := 60;
      Application.ProcessMessages;
      AssertTrue(what + ': it grows with its row', bar.Height >= 60);
      AssertTrue(what + ': and is held', (FHost is TTyPageScroller)
        or (FHost.ClientHeight >= bar.Top + bar.Height));
    end;
end;

{ LCL leaves the height of a control aligned to the left to its parent when it scales a form, and
  gives one that is anchored at the top and the bottom the height the parent has left. A container
  that goes by that height has none of its own to give: it stayed as it was, or was 0. }
procedure TAutoSizeChildTest.TestHeightsAreScaledWhereTheContainerGoesByThem;
const
  Ppis: array[0..5] of Integer = (96, 144, 96, 192, 120, 96);
  Names: array[0..4] of string = ('vertical cool bar', 'vertical page scroller', 'accordion',
    'control bar without RowSnap', 'tool bar');
var
  i, k, s, tall: Integer;
  p: TTyPanel;
  first, what: string;

  function Bounds_: string;
  begin
    Result := Format('%d,%d %dx%d', [p.Left, p.Top, p.Width, p.Height]);
  end;

begin
  for i := 0 to High(Names) do
    for k := 0 to 3 do
    begin
      FreeAndNil(FForm);
      SetUp;
      case i of
        0: FHost := TTyCoolBar.Create(FForm);
        1: FHost := TTyPageScroller.Create(FForm);
        2: FHost := TTyAccordion.Create(FForm);
        3: FHost := TTyControlBar.Create(FForm);
      else
        FHost := TTyToolBar.Create(FForm);
      end;
      FHost.Parent := FForm;
      FHost.Align := alNone;
      FHost.SetBounds(0, 0, 400, 300);
      if i = 0 then TTyCoolBar(FHost).Vertical := True;
      if i = 1 then TTyPageScroller(FHost).Orientation := psoVertical;
      if i = 3 then TTyControlBar(FHost).RowSnap := False;
      if i = 4 then tall := 20 else tall := 60;   // no higher than the row of the tool bar
      p := TTyPanel.Create(FForm);
      p.SetBounds(0, 0, 140, tall);
      case k of
        0: p.Align := alLeft;
        1: p.Align := alRight;
        2: p.Align := alClient;
      else
        p.Anchors := [akLeft, akTop, akBottom];
      end;
      if (i in [0, 3]) and (k < 3) then p.Anchors := [akLeft, akTop];   // the Align is what counts
      p.Parent := FHost;
      if i = 1 then TTyPageScroller(FHost).Control := p;
      FForm.Show;
      Application.ProcessMessages;
      first := Bounds_;
      what := Format('%s, case %d', [Names[i], k]);
      AssertEquals('setup: ' + what, tall, p.Height);
      for s := 1 to High(Ppis) do
      begin
        Rescale(Ppis[s - 1], Ppis[s]);
        AssertEquals(Format('%s, at %d', [what, Ppis[s]]), MulDiv(tall, Ppis[s], 96), p.Height);
        if i = 3 then
          AssertEquals(Format('%s, the width at %d', [what, Ppis[s]]), MulDiv(140, Ppis[s], 96),
            p.Width);
      end;
      AssertEquals(what + ', back again', first, Bounds_);
    end;
end;

{ LCL leaves the width of a control aligned to the top to its parent when it scales a form. On a
  control bar nobody gave it: the tools of a tool bar got larger, and wrapped. }
procedure TAutoSizeChildTest.TestABarAlignedToTheTopIsScaledWithItsTools;
const
  Outer: array[0..3] of TWinControlClass = (TTyControlBar, TTyCoolBar, TTyToolBar, TTyPageScroller);
var
  i, j: Integer;
  bar: TTyToolBar;
  low: TTyPanel;
  first, what: string;

  function Bounds_: string;
  begin
    Result := Format('%d,%d %dx%d in %d', [bar.Left, bar.Top, bar.Width, bar.Height, FHost.Height]);
    if low <> nil then
      Result := Result + Format(', %d,%d %dx%d', [low.Left, low.Top, low.Width, low.Height]);
  end;

begin
  for i := 0 to High(Outer) do
  begin
    FreeAndNil(FForm);
    SetUp;
    FHost := Outer[i].Create(FForm);
    FHost.Parent := FForm;
    FHost.Align := alTop;
    FHost.Height := 60;
    bar := TTyToolBar.Create(FForm);
    if i = 1 then bar.Anchors := [akLeft, akTop];   // it is the Align that LCL goes by
    bar.Width := 140;
    for j := 1 to 3 do
      with TTyButton.Create(FForm) do
      begin
        Width := 40;
        Parent := bar;
      end;
    bar.Parent := FHost;
    low := nil;
    if i < 3 then
    begin
      low := TTyPanel.Create(FForm);
      low.SetBounds(200, 0, 101, 20);
      low.Anchors := [akLeft, akTop, akRight];
      low.Parent := FHost;
    end;
    if FHost is TTyCoolBar then TTyCoolBar(FHost).SetBandWidth(bar, 170);   // as dragged
    what := 'in ' + Outer[i].ClassName;
    FForm.Show;
    Application.ProcessMessages;
    first := Bounds_;
    j := bar.Width;
    Rescale(96, 144);
    AssertEquals(what + ': its width is scaled', MulDiv(j, 144, 96), bar.Width);
    AssertEquals(what + ': its tools are on one row', bar.Controls[0].Top, bar.Controls[2].Top);
    if low <> nil then
      AssertEquals(what + ': one that is anchored left and right too', 152, low.Width);
    Rescale(144, 96);
    AssertEquals(what + ': there and back', first, Bounds_);
    Rescale(96, 192);
    AssertEquals(what + ': twice the width', 2 * j, bar.Width);
    Rescale(192, 96);
    AssertEquals(what + ': there and back once more', first, Bounds_);
  end;
end;

{ The content fits at 96 and no longer at 144. The scroller shows an arrow then, and has it before
  the content, which got the size of an arrow. }
procedure TAutoSizeChildTest.TestAPageScrollerScalesItsContent;
var
  bar: TTyToolBar;
  i: Integer;
begin
  Host(TTyPageScroller, alNone);
  FHost.SetBounds(0, 0, 600, 40);
  TTyPageScroller(FHost).Orientation := psoHorizontal;
  bar := TTyToolBar.Create(FForm);
  bar.Width := 500;
  bar.Parent := FHost;
  TTyPageScroller(FHost).Control := bar;
  FForm.Show;
  Application.ProcessMessages;
  for i := 1 to 2 do
  begin
    Rescale(96, 144);
    AssertEquals('at 144', 750, bar.Width);
    Rescale(144, 96);
    AssertEquals('and back at 96', 500, bar.Width);
  end;
end;

procedure TAutoSizeChildTest.LetItGo(Sender: TObject);
begin
  if FLeaving = nil then Exit;
  FLeaving.Parent := FForm.FindComponent('Other') as TWinControl;
  FWidthAsItLeft := FLeaving.Width;
  FLeaving := nil;
end;

{ A handler takes a control off the bar while the bar is scaled. It is not the bar's to scale then,
  nor to touch, for it may as well be freed. }
procedure TAutoSizeChildTest.TestAChildThatLeavesWhileItsContainerIsScaled;
var
  other, goes, last: TTyPanel;
begin
  Host(TTyControlBar);
  other := TTyPanel.Create(FForm);
  other.Name := 'Other';
  other.SetBounds(0, 200, 300, 100);
  other.Parent := FForm;
  goes := TTyPanel.Create(FForm);
  goes.SetBounds(0, 0, 100, 20);
  goes.Anchors := [akLeft, akTop, akRight];
  goes.Parent := FHost;
  last := TTyPanel.Create(FForm);
  last.SetBounds(150, 0, 60, 20);
  last.Parent := FHost;
  FForm.Show;
  Application.ProcessMessages;
  FLeaving := goes;
  last.OnChangeBounds := @LetItGo;
  FHost.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 144, 0, 0);
  AssertTrue('setup: it has left', goes.Parent = other);
  AssertEquals('it is as wide as it left', FWidthAsItLeft, goes.Width);
  AssertEquals('the other one is scaled', 90, last.Width);
end;

{ A button without AutoSize that cannot be as narrow as the accordion or the column of the cool bar.
  Right to left it went out at the right, where its start is, and was cut off there. }
procedure TAutoSizeChildTest.TestOneWiderThanItsRoom;
var
  wide, other: TTyButton;
  i: Integer;
  rtl: Boolean;
  what: string;
begin
  for i := 0 to 1 do
    for rtl := False to True do
    begin
      FreeAndNil(FForm);
      SetUp;
      if rtl then FForm.BiDiMode := bdRightToLeft;
      if i = 0 then FHost := TTyAccordion.Create(FForm) else FHost := TTyCoolBar.Create(FForm);
      if i = 1 then TTyCoolBar(FHost).Vertical := True;
      if i = 1 then TTyCoolBar(FHost).RowSize := 80;
      FHost.Parent := FForm;
      FHost.Align := alNone;
      FHost.SetBounds(0, 0, 100, 300);
      other := Beside;
      wide := Beside;
      wide.Constraints.MinWidth := 180;
      FForm.Show;
      Application.ProcessMessages;
      what := FHost.ClassName + BoolToStr(rtl, ', right to left', ', left to right');
      AssertEquals('setup: ' + what, 180, wide.Width);
      AssertTrue('setup: the other fits, ' + what, other.Width <= 100);
      if rtl then AssertEquals(what, other.Left + other.Width, wide.Left + wide.Width)
      else AssertEquals(what, other.Left, wide.Left);
    end;
end;

{ ---- #772 ---- }

procedure TAutoSizeBarTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Position := poDesigned;
  FForm.SetBounds(20000, 100, 600, 400);
  FForm.Font.PixelsPerInch := 96;
end;

procedure TAutoSizeBarTest.TearDown;
begin
  FreeAndNil(FForm);
end;

{ A bar with AutoSize and, to compare with, one without it that grows to its rows since it is
  aligned to the top: each with a control that sizes itself and a button. }
procedure TAutoSizeBarTest.Bars(AClass: TWinControlClass; AAlign: TAlign; ATwin: Boolean);

  function Bar(AAt: TAlign): TWinControl;
  begin
    Result := AClass.Create(FForm);
    Result.Parent := FForm;
    Result.SetBounds(0, 0, 300, 90);
    Result.Align := AAt;
    if Result is TTyCustomToolBar then TTyCustomToolBar(Result).ButtonHeight := 30
    else TTyCustomControlBar(Result).RowSize := 40;
    FChild := TAskingControl.Create(FForm);
    FChild.Parent := Result;
    FButton := TTyButton.Create(FForm);
    FButton.Width := 80;
    FButton.Parent := Result;
  end;

begin
  FTwin := nil;
  if ATwin then FTwin := Bar(alTop);
  FBar := Bar(AAlign);
  FBar.AutoSize := True;
  FForm.Show;
  Application.ProcessMessages;
end;

procedure TAutoSizeBarTest.Check(const AWhat: string; AWidth, AHeight: Integer);
begin
  Application.ProcessMessages;
  AssertEquals(AWhat, Format('%d x %d', [AWidth, AHeight]),
    Format('%d x %d', [FBar.Width, FBar.Height]));
end;

procedure TAutoSizeBarTest.TestAlignedToTheTop;
const
  Classes_: array[0..3] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyControlBar, TTyCoolBar);
var
  i: Integer;
begin
  for i := 0 to High(Classes_) do
  begin
    Bars(Classes_[i], alTop);
    Check(FBar.ClassName + ': as high as one without AutoSize', FForm.ClientWidth, FTwin.Height);
    FForm.Width := 100;
    Check(FBar.ClassName + ': on a narrow form', FForm.ClientWidth, FTwin.Height);
    FForm.Width := 600;
    FChild.Ask(60, 70);
    AssertTrue(FBar.ClassName + ': it grows with a tool', FBar.Height > FTwin.Height);
    AssertTrue(FBar.ClassName + ': and holds it', FBar.ClientHeight >= FChild.Top + 70);
    FChild.Ask(60, 17);
    Check(FBar.ClassName + ': and back', FForm.ClientWidth, FTwin.Height);
    TearDown;
    SetUp;
  end;
end;

procedure TAutoSizeBarTest.TestAToolBarAsWideAsItsTools;
var
  h: Integer;
begin
  Bars(TTyToolBar, alNone);
  h := FTwin.Height;
  Check('the tools on one row', 4 + 60 + 2 + 80 + 4, h);
  FChild.Ask(90, 17);
  Check('a wider one', 180, h);
  TTyToolBar(FBar).Indent := 10;
  Check('another indent', 192, h);
  { 31 px, and then 32: a tool in the middle of the row does not move for each of them. }
  TTyToolBar(FBar).ButtonHeight := 31;
  Check('a pixel higher', 192, h + 1);
  FButton.Free;
  Check('one tool', 110, h + 1);
  TTyToolBar(FBar).ButtonHeight := 32;
  Check('a pixel higher, and no tool that moves', 110, h + 2);
  TTyToolBar(FBar).ButtonHeight := 33;
  Check('and once more', 110, h + 3);
end;

procedure TAutoSizeBarTest.TestAToolBarAtTheSide;
begin
  Bars(TTyToolBar, alLeft, False);
  Check('as wide as the widest tool', 4 + 80 + 4, FForm.ClientHeight);
  AssertTrue('the tools below each other', FButton.Top >= FChild.Top + FChild.Height);
  FChild.Ask(120, 17);
  Check('a wider one', 128, FForm.ClientHeight);
end;

procedure TAutoSizeBarTest.TestAToolBarWithAnOverflow;
var
  h: Integer;
begin
  Bars(TTyToolBarEx, alNone);
  h := FTwin.Height;
  Check('the tools on its row', 150, h);
  AssertEquals('none in the overflow', 0, TTyToolBarEx(FBar).OverflowCount);
  FBar.Constraints.MaxWidth := 110;
  Check('kept narrower', 110, h);
  AssertEquals('one in the overflow', 1, TTyToolBarEx(FBar).OverflowCount);
  FBar.Constraints.MaxWidth := 0;
  FBar.AdjustSize;
  Check('it still asks for the width of all', 150, h);
  AssertEquals('and has none in the overflow', 0, TTyToolBarEx(FBar).OverflowCount);
end;

procedure TAutoSizeBarTest.TestABandHost;
var
  i, h, pass: Integer;
begin
  for i := 0 to 1 do
  begin
    if i = 0 then Bars(TTyControlBar, alNone) else Bars(TTyCoolBar, alNone);
    Check(FBar.ClassName + ': its width, and the height of its rows', 300, FTwin.Height);
    FBar.Width := 100;
    Check(FBar.ClassName + ': two rows', 100, FBar.Height);
    AssertTrue(FBar.ClassName + ': two rows', FBar.Height > FTwin.Height + 30);
    FBar.Width := 300;
    { A gap below the row moves no band. }
    h := FBar.Height;
    for pass := 1 to 2 do
    begin
      TTyCustomControlBar(FBar).BandSpacing := TTyCustomControlBar(FBar).BandSpacing + 5;
      FBar.Width := 301 - pass;
      Application.ProcessMessages;
    end;
    AssertTrue(FBar.ClassName + ': a larger gap', FBar.Height > FTwin.Height);
    AssertTrue(FBar.ClassName + ': setup', h >= FTwin.Height);
    TearDown;
    SetUp;
  end;
end;

procedure TAutoSizeBarTest.TestAVerticalCoolBar;
var
  w: Integer;
begin
  FForm.Show;
  Bars(TTyCoolBar, alNone, False);
  FBar.Align := alLeft;
  TTyCoolBar(FBar).Vertical := True;
  Application.ProcessMessages;
  w := FBar.Width;
  AssertTrue(Format('it holds the column, %d', [w]), (w >= 60) and (w < 90));
  AssertEquals('as high as the form', FForm.ClientHeight, FBar.Height);
  FChild.Ask(100, 17);
  Check('a wider control', w + 40, FForm.ClientHeight);
  FBar.Align := alNone;
  FBar.Height := 200;
  Check('its height is its own', w + 40, 200);
end;

{ Right to left a control that is wider than its column goes out at the left, and a button that is
  no narrower than its caption is at the one or the other place in turn: the bar asked for another
  width each time. }
procedure TAutoSizeBarTest.TestAVerticalCoolBarRightToLeft;
begin
  FForm.BiDiMode := bdRightToLeft;
  Bars(TTyCoolBar, alNone, False);
  FButton.Free;
  FChild.Ask(200, 17);
  FBar.Align := alLeft;
  TTyCoolBar(FBar).Vertical := True;
  Application.ProcessMessages;
  FButton := TTyButton.Create(FForm);
  FButton.Caption := 'A long caption';
  FButton.Parent := FBar;
  Application.ProcessMessages;
  AssertTrue('setup: the button is wider than its column', FButton.Width > 60);
  AssertTrue(Format('it holds the wide one, %d in %d', [FChild.Left, FBar.Width]),
    (FChild.Left >= 0) and (FBar.Width >= 200));
end;

{ A button is no narrower than its caption, whatever the width of its column. Right to left it was
  cut off at the right of the bar. }
procedure TAutoSizeBarTest.TestAVerticalCoolBarHoldsAWideButton;
var
  rtl: Boolean;
  what: string;
begin
  for rtl := False to True do
  begin
    if rtl then FForm.BiDiMode := bdRightToLeft;
    Bars(TTyCoolBar, alNone, False);
    FChild.Free;
    FButton.Free;
    FBar.Align := alLeft;
    TTyCoolBar(FBar).Vertical := True;
    FButton := TTyButton.Create(FForm);
    FButton.Caption := 'A long caption';
    FButton.Parent := FBar;
    Application.ProcessMessages;
    what := Format('right to left %s: %d..%d in %d', [BoolToStr(rtl, True), FButton.Left,
      FButton.Left + FButton.Width, FBar.ClientWidth]);
    AssertTrue('setup: wider than its column, ' + what, FButton.Width > 60);
    AssertTrue(what, (FButton.Left >= 0) and (FButton.Left + FButton.Width <= FBar.ClientWidth));
    AssertTrue('and no wider than that, ' + what, FBar.Width < FButton.Width + 20);
    TearDown;
    SetUp;
  end;
end;

{ With a length given to its band the cool bar lays the height of a tool bar out. }
procedure TAutoSizeBarTest.TestAToolBarWithTheLengthOfItsBand;
var
  t: TTyToolBar;
  b: TTyButton;
begin
  Bars(TTyCoolBar, alNone, False);
  FBar.AutoSize := False;
  FBar.SetBounds(0, 0, 200, 300);
  TTyCoolBar(FBar).Vertical := True;
  t := TTyToolBar.Create(FForm);
  t.Parent := FBar;
  b := TTyButton.Create(FForm);
  b.Parent := t;
  t.AutoSize := True;
  TTyCoolBar(FBar).SetBandWidth(t, 120);
  Application.ProcessMessages;
  AssertEquals('as long as its band', 120, t.Height);
end;

procedure TAutoSizeBarTest.TestABarInABar;
const
  Classes_: array[0..3] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyControlBar, TTyCoolBar);
var
  i, k: Integer;
  inner: TWinControl;
  t: TAskingControl;
  what: string;
begin
  for i := 0 to High(Classes_) do
    for k := 0 to High(Classes_) do
    begin
      Bars(Classes_[i], alTop, False);
      inner := Classes_[k].Create(FForm);
      inner.Width := 150;
      inner.AutoSize := True;
      inner.Parent := FBar;
      t := TAskingControl.Create(FForm);
      t.Parent := inner;
      Application.ProcessMessages;
      what := Classes_[k].ClassName + ' in ' + Classes_[i].ClassName;
      AssertTrue(what + ': it holds its tool', inner.ClientHeight >= t.Top + t.Height);
      AssertTrue(what + ': and is held', FBar.ClientHeight >= inner.Top + inner.Height);
      t.Ask(60, 70);
      AssertTrue(what + ': grown it holds its tool', inner.ClientHeight >= t.Top + 70);
      AssertTrue(what + ': grown it is held', FBar.ClientHeight >= inner.Top + inner.Height);
      TearDown;
      SetUp;
    end;
end;

procedure TAutoSizeBarTest.TestSavedAndRead;
const
  Classes_: array[0..3] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyControlBar, TTyCoolBar);
var
  i: Integer;
  saved: TMemoryStream;
  form: TForm;
  bar: TWinControl;
begin
  for i := 0 to High(Classes_) do
  begin
    RegisterClasses([Classes_[i], TTyButton]);
    Bars(Classes_[i], alNone, False);
    FChild.Free;
    FBar.Name := 'Bar';
    Application.ProcessMessages;
    saved := TMemoryStream.Create;
    form := TForm.CreateNew(nil);
    try
      saved.WriteComponent(FForm);
      saved.Position := 0;
      saved.ReadComponent(form);
      form.Show;
      Application.ProcessMessages;
      bar := form.FindComponent('Bar') as TWinControl;
      AssertTrue(FBar.ClassName + ': AutoSize is kept', bar.AutoSize);
      AssertEquals(FBar.ClassName + ': the size it had', Format('%d x %d', [FBar.Width, FBar.Height]),
        Format('%d x %d', [bar.Width, bar.Height]));
    finally
      form.Free;
      saved.Free;
    end;
    TearDown;
    SetUp;
  end;
end;

procedure TAutoSizeBarTest.TestTurnedOnAndOff;
const
  Classes_: array[0..2] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyControlBar);
  Widths: array[0..2] of Integer = (150, 150, 400);   // a control bar keeps the width it has
var
  i, h, asksW, asksH: Integer;
begin
  for i := 0 to High(Classes_) do
  begin
    Bars(Classes_[i], alNone);
    h := FTwin.Height;
    FBar.AutoSize := False;
    FBar.SetBounds(0, 100, 400, 200);
    Check(FBar.ClassName + ', off: the size it is given', 400, 200);
    { LCL keeps the answer. The one from while it was off is not the one for AutoSize. }
    FBar.GetPreferredSize(asksW, asksH);
    FBar.AutoSize := True;
    Check(FBar.ClassName + ', on again', Widths[i], h);
    { One that grows to its rows by itself was sized in turn by that answer and by the bar. }
    FBar.AutoSize := False;
    FBar.Align := alTop;
    Application.ProcessMessages;
    FBar.InvalidatePreferredSize;
    FBar.GetPreferredSize(asksW, asksH);
    FBar.AutoSize := True;
    Check(FBar.ClassName + ', aligned to the top', FForm.ClientWidth, h);
    TearDown;
    SetUp;
  end;
end;

{ TOnTitleBarClassTest }

type
  TBarButton = class(TTyButton);   // StyleInState
  TBarLabel = class(TTyLabel);

  { Counts the looks it is asked for: each one reads the type key once. }
  TCountingButton = class(TTyButton)
  protected
    function GetStyleTypeKey: string; override;
  end;
  TCountingPanel = class(TTyPanel)
  protected
    function GetStyleTypeKey: string; override;
  end;

var
  GLooks: Integer;

function TCountingButton.GetStyleTypeKey: string;
begin
  Inc(GLooks);
  Result := inherited GetStyleTypeKey;
end;

function TCountingPanel.GetStyleTypeKey: string;
begin
  Inc(GLooks);
  Result := inherited GetStyleTypeKey;
end;

const
  cBarCss = 'TyTitleBar { background: #204080; color: #F0F0F0; } '
    + 'TyButton { background: #FFFFFF; color: #101010; } '
    + 'TyButton.flat { background: transparent; } '
    + 'TyButton.flat:hover { background: alpha(#FFFFFF, 0.2); } '
    + 'TyButton.flat:active { background: #DDDDDD; } '
    + 'TyButton.fade { background: linear-gradient(90deg, #FFFFFF, #CCCCCC); } '
    + 'TyButton.on-titlebar-bare { color: #B0E0F0; } ';
  cFaceInk = 'FF101010';
  cBarInk = 'FFB0E0F0';

procedure TOnTitleBarClassTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FCtl := TTyStyleController.Create(FForm);
  FCtl.LoadThemeCss(cBarCss);
  FBar := TTyTitleBar.Create(FForm);
  FBar.Controller := FCtl;
  FBar.Parent := FForm;
  FButton := TTyButton.Create(FForm);
  FButton.Controller := FCtl;
  FButton.Parent := FBar;
end;

procedure TOnTitleBarClassTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TOnTitleBarClassTest.Ink(const AStates: TTyStateSet): string;
begin
  Result := IntToHex(TBarButton(FButton).StyleInState(AStates).TextColor, 8);
end;

procedure TOnTitleBarClassTest.TestAFaceKeepsItsInkAndNoFaceTakesTheBars;
begin
  AssertEquals('a button with a face', cFaceInk, Ink);
  FButton.StyleClass := 'flat';
  AssertEquals('one without', cBarInk, Ink);
  AssertEquals('... that gets a face when pressed', cFaceInk, Ink([tysHover, tysActive]));
  FButton.StyleClass := 'fade';
  AssertEquals('a gradient is a face', cFaceInk, Ink);
end;

procedure TOnTitleBarClassTest.TestAWashOrAPlateInTheBarsColourIsNoFace;
begin
  FButton.StyleClass := 'flat';
  AssertEquals('a fifth of white', cBarInk, Ink([tysHover]));
  FCtl.LoadThemeCssAdditive('TyButton.flat:hover { background: alpha(#FFFFFF, 0.4); }');
  AssertEquals('two fifths', cFaceInk, Ink([tysHover]));
  { what reads on the bar reads on this }
  FCtl.LoadThemeCssAdditive('TyButton.flat:hover { background: #28488A; }');
  AssertEquals('hardly another colour than the bar''s', cBarInk, Ink([tysHover]));
end;

procedure TOnTitleBarClassTest.TestTheStyleOverrideGivesAndTakesTheFace;
begin
  FButton.StyleOverride := 'background: none';
  AssertEquals('taken away', cBarInk, Ink);
  FButton.StyleClass := 'flat';
  FButton.StyleOverride := 'background: #FFFFFF';
  AssertEquals('given', cFaceInk, Ink);
  FButton.StyleOverride := 'color: #445566';
  AssertEquals('its own ink comes last', 'FF445566', Ink);
end;

procedure TOnTitleBarClassTest.TestOffTheBarNothingChanges;
begin
  FButton.Parent := FForm;
  FButton.StyleClass := 'flat';
  AssertEquals('on the form', cFaceInk, Ink);
  AssertEquals('no class added', 'flat', TyStyleClassFor(FButton, 'flat'));
end;

procedure TOnTitleBarClassTest.TestTheUsersOnTitleBarRuleWins;
{ What a user's theme says of .on-titlebar goes on for every control of the key, as it is
  documented: it comes after the control's own classes and after the bare one. }
begin
  FCtl.LoadThemeCssAdditive('TyButton.on-titlebar { color: #445566; }');
  AssertEquals('with a face', 'FF445566', Ink);
  FButton.StyleClass := 'flat';
  AssertEquals('without', 'FF445566', Ink);
end;

procedure TOnTitleBarClassTest.TestAClassForTheMomentStaysLast;
begin
  FCtl.LoadThemeCssAdditive('TyButton.moment { color: #445566; }');
  FButton.StyleClass := 'flat';
  AssertEquals('after the bar''s', 'FF445566',
    IntToHex(TBarButton(FButton).StyleInState([], 'moment').TextColor, 8));
end;

procedure TOnTitleBarClassTest.TestABareRuleThatPaintsAFaceStands;
begin
  FCtl.LoadThemeCssAdditive('TyButton.on-titlebar-bare { background: #335577; }');
  FButton.StyleClass := 'flat';
  AssertEquals('the rule''s ink', cBarInk, Ink);
  AssertEquals('and its background', 'FF335577',
    IntToHex(TBarButton(FButton).StyleInState([]).Background.Color, 8));
end;

procedure TOnTitleBarClassTest.TestAGraphicControl;
var
  lbl: TTyLabel;
begin
  FCtl.LoadThemeCss(cBarCss + 'TyLabel { color: #101010; } TyLabel.chip { background: #FFFFFF; } '
    + 'TyLabel.on-titlebar-bare { color: #B0E0F0; }');
  lbl := TTyLabel.Create(FForm);
  lbl.Controller := FCtl;
  lbl.Parent := FBar;
  AssertEquals('no face', cBarInk, IntToHex(TBarLabel(lbl).StyleInState([]).TextColor, 8));
  lbl.StyleClass := 'chip';
  AssertEquals('a face', cFaceInk, IntToHex(TBarLabel(lbl).StyleInState([]).TextColor, 8));
end;

procedure TOnTitleBarClassTest.TestWhatIsAFace;

  procedure Check(const AWhat, ABackground: string; AFace: Boolean);
  begin
    FButton.StyleOverride := 'background' + ABackground;
    if AFace then AssertEquals(AWhat, cFaceInk, Ink) else AssertEquals(AWhat, cBarInk, Ink);
  end;

begin
  Check('white', ': #FFFFFF', True);
  Check('none', ': none', False);
  Check('less than a third of white', ': #FFFFFF54', False);
  Check('a third', ': #FFFFFF55', True);
  Check('the bar''s colour', ': #204080', False);
  Check('1.4:1', ': #30559A', False);
  Check('1.6:1', ': #355DA5', True);
  Check('a gradient from white', ': linear-gradient(90deg, #FFFFFF, #204080)', True);
  Check('a gradient to white', ': linear-gradient(90deg, #204080, #FFFFFF)', True);
  Check('a gradient of washes', ': linear-gradient(90deg, #FFFFFF54, #FFFFFF00)', False);
  Check('a picture', '-image: url(nowhere.png)', True);
end;

procedure TOnTitleBarClassTest.TestABarOfNoOneColour;
begin
  FCtl.LoadThemeCssAdditive('TyTitleBar { background: linear-gradient(90deg, #204080, #FFFFFF); }');
  AssertEquals('white: apart from one end of the bar', cFaceInk, Ink);
  FCtl.LoadThemeCssAdditive('TyTitleBar { background: linear-gradient(90deg, #FFFFFF, #204080); }');
  AssertEquals('whichever it is', cFaceInk, Ink);
  { a picture under the bar, the green theme's: nothing to compare with }
  FCtl.LoadThemeCssAdditive('TyTitleBar { background: alpha(#FFFFFF, 0); }');
  AssertEquals('a clear bar', cFaceInk, Ink);
  { a face on which the ink of the bar would do as well }
  FButton.StyleOverride := 'background: #8090A0';
  AssertEquals('a clear bar, a middle grey', cFaceInk, Ink);
  FButton.StyleOverride := '';
  FButton.StyleClass := 'flat';
  AssertEquals('and a wash on it', cBarInk, Ink([tysHover]));
end;

procedure TOnTitleBarClassTest.TestABackgroundWithoutAnInkTakesTheOneThatReads;
begin
  { dark ground, dark ink of the button's own: 1.2:1 }
  FButton.StyleOverride := 'background: #14284D';
  AssertEquals('from a StyleOverride', cBarInk, Ink);
  FButton.StyleOverride := 'background: linear-gradient(90deg, #081020, #304878)';
  AssertEquals('a gradient on which it reads at one end only', cBarInk, Ink);
  FButton.StyleOverride := 'background: linear-gradient(90deg, #304878, #081020)';
  AssertEquals('at the other end', cBarInk, Ink);
  FButton.StyleOverride := '';
  FCtl.LoadThemeCssAdditive('TyButton.navy { background: #14284D; }');
  FButton.StyleClass := 'navy';
  AssertEquals('from a class of the application''s', cBarInk, Ink);
  AssertEquals('which keeps its background', 'FF14284D',
    IntToHex(TBarButton(FButton).StyleInState([]).Background.Color, 8));
  FButton.StyleClass := '';
  FCtl.LoadThemeCssAdditive('TyButton.on-titlebar { background: #14284D; }');
  AssertEquals('from a theme''s rule for the title bar', cBarInk, Ink);
  FButton.StyleOverride := 'color: #202020';
  AssertEquals('an ink that somebody did give stays', 'FF202020', Ink);
  { a translucent ink is what it looks like there: white, but nearly nothing of it }
  FCtl.LoadThemeCssAdditive('TyButton { color: #FFFFFF18; }');
  FButton.StyleOverride := 'background: #081020';
  AssertEquals('a ghost of an ink', cBarInk, Ink);
  { the other way round: the bar made white, its ink still made for a dark one }
  FCtl.LoadThemeCss(StringReplace(cBarCss, '#B0E0F0', '#FFFFFF', []));
  FButton.StyleOverride := '';
  FBar.StyleOverride := 'background: #FFFFFF';
  AssertEquals('a white button on a white bar', cFaceInk, Ink);
  { neither can be read: no reason to change }
  FCtl.LoadThemeCss(StringReplace(cBarCss, '#B0E0F0', '#181818', []));
  FBar.StyleOverride := '';
  FButton.StyleOverride := 'background: #000000';
  AssertEquals('black on black either way', cFaceInk, Ink);
end;

procedure TOnTitleBarClassTest.TestTheSecondLookIsAskedForOnlyWhenItIsNeeded;
var
  b: TCountingButton;

  function Looks(AParent: TWinControl; const AClass: string): Integer;
  begin
    b.Parent := AParent;
    b.StyleClass := AClass;
    GLooks := 0;
    TBarButton(b).StyleInState([]);
    Result := GLooks;
  end;

begin
  b := TCountingButton.Create(FForm);
  b.Controller := FCtl;
  AssertEquals('on the form', 1, Looks(FForm, ''));
  AssertEquals('with a face its ink reads on', 1, Looks(FBar, ''));
  AssertEquals('without a face', 2, Looks(FBar, 'flat'));
end;

{ TInactiveBar, THostBox }

function TInactiveBar.TitleBarInactive: Boolean;
begin
  Result := True;
end;

function THostBox.OwnBackground(out AFill: TTyFill): Boolean;
begin
  AFill := Fill;
  Result := Fill.Kind <> tfkNone;
end;

{ TOnTitleBarContainerTest }

procedure TOnTitleBarContainerTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FCtl := TTyStyleController.Create(FForm);
  FCtl.LoadThemeCss(cBarCss + 'TyPanel { background: #F0F0F0; } TyPanel.clear { background: none; } '
    + 'TyLabel { color: #101010; } TyLabel.on-titlebar { color: #B0E0F0; } ');
  FBar := TInactiveBar.Create(FForm);
  FBar.Controller := FCtl;
  FBar.Parent := FForm;
  FButton := TTyButton.Create(FForm);
  FButton.Controller := FCtl;
  FButton.StyleClass := 'flat';
end;

procedure TOnTitleBarContainerTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TOnTitleBarContainerTest.Panel(AParent: TWinControl; const AOverride: string): TTyPanel;
begin
  Result := TTyPanel.Create(FForm);
  Result.Controller := FCtl;
  Result.Parent := AParent;
  Result.StyleOverride := AOverride;
end;

procedure TOnTitleBarContainerTest.Check(const AWhat: string; AParent: TWinControl;
  AOnTheBar: Boolean);
const
  cInks: array[Boolean] of string = (cFaceInk, cBarInk);
  cClasses: array[Boolean] of string = ('x', 'x on-titlebar');
begin
  FButton.Parent := AParent;
  AssertEquals(AWhat + ': on the bar', AOnTheBar, TyOnTitleBar(FButton));
  AssertEquals(AWhat + ': the ink', cInks[AOnTheBar],
    IntToHex(TBarButton(FButton).StyleInState([]).TextColor, 8));
  AssertEquals(AWhat + ': the classes', cClasses[AOnTheBar], TyStyleClassFor(FButton, 'x'));
  AssertEquals(AWhat + ': the bar''s inactive state', AOnTheBar, TyTitleBarInactive(FButton));
end;

procedure TOnTitleBarContainerTest.TestAContainerWithAFaceIsNoTitleBar;
begin
  Check('the bar itself', FBar, True);
  Check('a light panel', Panel(FBar, ''), False);
  Check('a card in the bar''s own colour', Panel(FBar, 'background: #204080'), True);
end;

procedure TOnTitleBarContainerTest.CheckDark(const AWhat: string; AParent: TWinControl; const AInk: string);
begin
  FButton.Parent := AParent;
  AssertFalse(AWhat + ': not on the bar', TyOnTitleBar(FButton));
  AssertEquals(AWhat + ': no class for it', 'x', TyStyleClassFor(FButton, 'x'));
  AssertEquals(AWhat + ': the ink', AInk, IntToHex(TBarButton(FButton).StyleInState([]).TextColor, 8));
end;

procedure TOnTitleBarContainerTest.TestADarkContainerTakesTheInkThatReads;
var
  p: ExtCtrls.TPanel;
  lbl: TTyLabel;
begin
  CheckDark('a black panel', Panel(FBar, 'background: #000000'), cBarInk);
  FButton.StyleOverride := 'background: #FFFFFF';
  CheckDark('a white button on it', FButton.Parent, cFaceInk);
  FButton.StyleOverride := '';
  p := ExtCtrls.TPanel.Create(FForm);
  p.Parent := FBar;
  p.Color := 0;
  CheckDark('a black panel of the LCL', p, cBarInk);
  lbl := TTyLabel.Create(FForm);
  lbl.Controller := FCtl;
  lbl.Parent := p;
  AssertEquals('a label', cBarInk, IntToHex(TBarLabel(lbl).StyleInState([]).TextColor, 8));
  { each lies on the one before: this one is dark on a light one, though no other than the bar }
  CheckDark('the bar''s colour in light', Panel(Panel(FBar, ''), 'background: #204080'), cBarInk);
  FBar.Color := $804020;
  p.Color := $804020;
  p.Parent := Panel(FBar, '');
  CheckDark('the bar''s colour in light, of the LCL', p, cBarInk);
  CheckDark('light in black', Panel(Panel(FBar, 'background: #000000'), ''), cFaceInk);
  CheckDark('clear in black', Panel(Panel(FBar, 'background: #000000'), 'background: none'), cBarInk);
  { the limit is 2:1; a light bar, so that these stand out }
  FBar.StyleOverride := 'background: #FFFFFF';
  CheckDark('1.6:1', Panel(FBar, 'background: #283850'), cBarInk);
  CheckDark('2.1:1', Panel(FBar, 'background: #3A4A62'), cFaceInk);
end;

procedure TOnTitleBarContainerTest.TestOneWithoutAFaceLeavesTheBar;
var
  p: TTyPanel;
begin
  Check('transparent', Panel(FBar, 'background: none'), True);
  Check('a wash', Panel(FBar, 'background: #FFFFFF20'), True);
  p := Panel(FBar, '');
  p.ParentBackground := True;
  Check('ParentBackground', p, True);
end;

procedure TOnTitleBarContainerTest.TestContainersInContainers;
begin
  Check('clear in light', Panel(Panel(FBar, ''), 'background: none'), False);
  Check('light in clear', Panel(Panel(FBar, 'background: none'), ''), False);
  Check('clear in clear', Panel(Panel(FBar, 'background: none'), 'background: none'), True);
end;

procedure TOnTitleBarContainerTest.TestAContainersOwnClass;
var
  p: TTyPanel;
begin
  p := Panel(FBar, '');
  p.StyleClass := 'clear';
  Check('a panel its class makes clear', p, True);
end;

procedure TOnTitleBarContainerTest.TestTheBarsOwnSweepIsNoFace;
const
  cSweep = 'background: linear-gradient(90deg, #6D9AE9, #204080)';
begin
  { a quick access bar under xp: its ends are far apart, but each lies on its like }
  FBar.StyleOverride := cSweep;
  Check('the same sweep', Panel(FBar, cSweep), True);
  Check('another direction', Panel(FBar, StringReplace(cSweep, '90', '0', [])), False);
  Check('one colour', Panel(FBar, 'background: #F0F0F0'), False);
end;

procedure TOnTitleBarContainerTest.TestContainersOfTheLCLAndHosts;
var
  p: ExtCtrls.TPanel;
  h: THostBox;
begin
  p := ExtCtrls.TPanel.Create(FForm);
  p.Parent := FBar;
  p.Color := $F0F0F0;
  Check('a panel of the LCL, light', p, False);
  p.Color := $804020;     // #204080
  Check('in the bar''s colour', p, True);
  { a bar with a gradient hands down one colour, which stands out from the other end }
  FBar.StyleOverride := 'background: linear-gradient(90deg, #FFFFFF, #204080)';
  FBar.Color := $804020;
  p.ParentColor := True;
  Check('in the colour the bar hands down', p, True);
  h := THostBox.Create(FForm);
  h.Parent := FBar;
  Check('a frame without a background', h, True);
  h.Fill.Kind := tfkSolid;
  h.Fill.Color := TyRGB(255, 255, 255);
  Check('a frame with one', h, False);
end;

procedure TOnTitleBarContainerTest.TestALabelInAPanel;
var
  lbl: TTyLabel;
begin
  lbl := TTyLabel.Create(FForm);
  lbl.Controller := FCtl;
  lbl.Parent := FBar;
  AssertEquals('on the bar', cBarInk, IntToHex(TBarLabel(lbl).StyleInState([]).TextColor, 8));
  lbl.Parent := Panel(FBar, '');
  AssertEquals('in a panel', cFaceInk, IntToHex(TBarLabel(lbl).StyleInState([]).TextColor, 8));
end;

procedure TOnTitleBarContainerTest.TestTheWalkAsksEachContainerOnce;
var
  p: TWinControl;
  i: Integer;
  c: TCountingPanel;
begin
  p := FBar;
  for i := 1 to 8 do
  begin
    c := TCountingPanel.Create(FForm);
    c.Controller := FCtl;
    c.Parent := p;
    c.StyleOverride := 'background: none';
    p := c;
  end;
  FButton.Parent := p;
  GLooks := 0;
  AssertTrue('setup: on the bar', TyOnTitleBar(FButton));
  AssertEquals('eight clear panels, each in its two looks', 16, GLooks);
end;

initialization
  RegisterTest(TOnTitleBarClassTest);
  RegisterTest(TOnTitleBarContainerTest);
  RegisterTest(TBaseTest);
  RegisterTest(TAutoSizeChildTest);
  RegisterTest(TAutoSizeBarTest);
end.
