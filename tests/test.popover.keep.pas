unit test.popover.keep;
{$mode objfpc}{$H+}

{ #658. TTyPopover.KeepContent: the content stays in the popup window between two showings, with
  its window handles; and Prepare, which makes the handles before the first one. What a kept
  content must not lose is everything a content that goes home at each hiding gets for free: a
  way back whatever is freed first, its own size, the scale of its form, a fresh start for the
  focus. Where a content that is not kept had the same to lose, it is tested here beside it.

  Nothing is put on the desktop, except in the few tests that need a window to go down: those
  show it passively, far off the screen. }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, fpcunit, testregistry,
  tyControls.Controller, tyControls.Popover, tyControls.PlatformWS,
  tyControls.Popup,    // TyPopupWorkArea
  test.danglingrefs,   // BeginPoison / EndPoison
  test.adoptwatch;     // TLayoutCountForm

type
  { A container that counts the window handles it was given, and tells when it is hidden. }
  TCountedPanel = class(TWinControl)
  protected
    procedure CreateWnd; override;
    procedure VisibleChanged; override;
  public
    Made: Integer;
    OnHidden: TNotifyEvent;
    procedure SetLoading(AValue: Boolean);
  end;

  { The popover, with the steps a test takes or answers for. Up is every step of a showing but
    the window on the desktop; Passive puts that up too, off the screen and not activated. }
  TKeepPopover = class(TTyPopover)
  protected
    procedure ShowPopupWindow; override;
    procedure ActivateWindow; override;
    function CanDriveAnimation: Boolean; override;
  public
    Drive: Boolean;      // a hide may fade although the window is not up
    Passive: Boolean;
    Fits: Boolean;       // the window is scaled to its monitor, as TCustomForm.Show begins with
    function Up(AWidth: Integer = 80): TTyPopoverGeometry;   // beside an anchor that wide
    procedure SetDesignTime(AValue: Boolean);
    procedure SetLoading(AValue: Boolean);
    function Win: TForm;
  end;

  { Counts what an observer is told. }
  TCountingObserver = class(TComponent, ITyPopoverObserver)
  public
    Told: Integer;
    procedure PopoverShowingChanged(APopover: TTyCustomPopover);
    function PopoverPressAnchor(APopover: TTyCustomPopover): TControl;
  end;

  TPopoverKeepTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TLayoutCountForm;
    FPanel: TCountedPanel;   // the content
    FChild: TCountedPanel;   // on it
    FDeep: TCountedPanel;    // on that, with a font of its own
    FTwin, FTwinChild, FTwinDeep: TCountedPanel;   // NewTwin
    FPinned, FTwinPinned: TCountedPanel;   // on the content, held at its right and bottom
    FPop: TKeepPopover;
    FShown, FHidden: Integer;
    FAgain: Integer;         // HideHandler shows the popover again this often
    { What the popup window was like as it went down (NoteDown); FOpacity -1: it did not. }
    FOpacity: Integer;
    FContentShowing: Boolean;
    procedure HandleShow(Sender: TObject);
    procedure HandleHide(Sender: TObject);
    procedure HideHandler(Sender: TObject);
    procedure NoteDown(Sender: TObject);
    function InPopup(AControl: TControl): Boolean;
    procedure CheckHome(const AWhat: string);
    procedure CheckSize(const AWhat: string; AWidth, AHeight: Integer);
    procedure NewTwin;
    procedure CheckLikeTwin(const AWhat: string; AHome: Boolean);
    procedure ScaleForm(AForm: TCustomForm; AToPPI: Integer);
    procedure Pump(AMs: Integer);
    { The bodies of tests that hold with KeepContent and without it. }
    procedure CheckFitsItsMonitor;
    {$IFDEF LCLWin32}
    procedure CheckOnAMonitorOfAnotherScale;
    {$ENDIF}
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    // the property
    procedure TestOffIsTheDefaultAndNotWritten;
    procedure TestOnIsWrittenAndRead;
    procedure TestAKeptContentStaysInThePopup;
    procedure TestShownAgainItKeepsItsWindows;
    procedure TestItsFormIsLeftAloneByLaterShowings;
    procedure TestOffTheContentStillGoesHome;
    procedure TestTurnedOffWhileClosedItGoesHomeAtOnce;
    procedure TestTurnedOffWhileUpItGoesHomeWhenItIsHidden;
    procedure TestTurnedOffWhileFadingItGoesHomeWhenTheFadeEnds;
    procedure TestTurnedOnWhileUpItStays;
    // Prepare
    procedure TestPrepareMakesTheWindows;
    procedure TestPrepareTellsNobody;
    procedure TestPrepareLeavesTheFormWithoutAHandle;
    procedure TestPrepareWithoutKeepContentDoesNothing;
    procedure TestPrepareIsInertInTheDesignerAndWhileLoading;
    procedure TestPrepareIsInertWhileTheFormGoes;
    procedure TestPrepareAsksForTheMonitorOfTheForm;
    procedure TestPrepareWhileUpDoesNothing;
    procedure TestPrepareAgainMakesWhatIsNew;
    procedure TestPrepareWithoutContentMakesThePopupWindow;
    procedure TestPrepareAFlyoutAtTheLengthOfItsTarget;
    // letting go of the content
    procedure TestAnotherContentSendsTheKeptOneHome;
    procedure TestAnotherContentWhileUpSendsTheOldOneHome;
    procedure TestNotKeptAnotherContentWhileUpSendsTheOldOneHome;
    procedure TestNotKeptNoContentWhileUpSendsTheOldOneHome;
    procedure TestFreeingThePopoverSendsTheKeptContentHome;
    procedure TestFreeingTheKeptContent;
    procedure TestFreeingTheParentOfAKeptContent;
    procedure TestFreeingTheFormOfAKeptContent;
    procedure TestTheContentGoesHomeAlignedAndVisibleAsItWas;
    procedure TestAContentTheApplicationMovedIsNotFetchedBack;
    procedure TestAContentTheApplicationTookWhileUpIsLeftAlone;
    procedure TestAContentAlignedMeanwhileIsShownInPlace;
    // two popovers
    procedure TestTwoPopoversTakeTheContentFromEachOther;
    procedure TestAnotherPopoverTakesTheContentFromOneThatIsUp;
    procedure TestNotKeptAnotherPopoverTakesItFromOneThatFades;
    procedure TestNotKeptAnotherPopoverTakesItFromOneThatIsUp;
    procedure TestPrepareDoesNotTakeTheContentFromOneThatIsUp;
    // size
    procedure TestASizeGivenBetweenShowingsCounts;
    procedure TestAFlyoutsStretchIsNotKept;
    procedure TestAnchorsDoNotStretchAKeptContent;
    // scale
    procedure TestScaledWithItsFormWhileKept;
    procedure TestHeldAtTheRightOfAFormThatIsScaled;
    procedure TestNotKeptHeldAtTheRightOfAFormScaledWhileUp;
    procedure TestThePopupsScalingLeavesAKeptContentAlone;
    procedure TestScaledTogetherWhileKeptIsScaledOnce;
    procedure TestScaledTogetherWhileUpIsScaledOnce;
    procedure TestAFlyoutWhoseFormIsScaledWhileUp;
    procedure TestScaledWithThePopupAloneItGoesBackToItsForm;
    procedure TestNotKeptScaledWithThePopupAloneItGoesBackToItsForm;
    procedure TestNotKeptScaledTogetherWhileUpIsScaledOnce;
    procedure TestNotKeptScaledWithItsFormAloneWhileUp;
    procedure TestThePopupFitsItsMonitorBeforeTheContentComes;
    procedure TestNotKeptThePopupFitsItsMonitorBeforeTheContentComes;
    {$IFDEF LCLWin32}
    procedure TestOnAMonitorOfAnotherScale;
    procedure TestNotKeptOnAMonitorOfAnotherScale;
    procedure TestPreparedForAMonitorOfAnotherScale;
    procedure TestShownOnAMonitorOfAnotherScaleWhileUp;
    procedure TestAnApplicationThatIsNotScaled;
    {$ENDIF}
    procedure TestAFormThatComesLaterScalesNothing;
    // focus, animation
    procedure TestTheNextShowingStartsAtTheFirstControl;
    procedure TestShownElsewhereWhileUpTheFocusStays;
    procedure TestAFadeOutKeepsTheContent;
    procedure TestTheWindowIsDownBeforeItsOpacityIsBack;
    procedure TestShownAgainOutOfItsOwnHiding;
    // a form written at run time
    procedure TestAFormIsWrittenWholeOnceTheContentIsHome;
  end;

implementation

{$IFDEF LCLWin32}
uses
  LCLType, LCLIntf, InterfaceBase, Win32Int;   // a widgetset with another scale
{$ENDIF}

const
  CW = 200;    // the content's own size and place
  CH = 100;
  CL = 20;
  CT = 30;
  CTheme = ':root { --popover-arrow-size: 8px; --popover-offset: 4px; --popover-title-gap: 6px;'
         + ' --popover-show-duration: 150; --popover-hide-duration: 100;'
         + ' --popover-move-distance: 8px; }'
         + ' TyPopover { background: #FFFFFF; color: #111111; border-radius: 6px;'
         + ' padding: 10px 12px; font-size: 12px; }';
  CPadX = 12;
  CPadY = 10;
  CArrow = 8;
  CFar = 20000;   // off any screen

{ ------------------------------------------------------------------ helpers }

procedure TCountedPanel.CreateWnd;
begin
  Inc(Made);
  inherited CreateWnd;
end;

procedure TCountedPanel.VisibleChanged;
begin
  inherited VisibleChanged;
  if not Visible and Assigned(OnHidden) then OnHidden(Self);
end;

procedure TCountedPanel.SetLoading(AValue: Boolean);
begin
  if AValue then Loading else Loaded;
end;

procedure TKeepPopover.ShowPopupWindow;
begin
  if Fits then Win.AutoScale;
  if Passive then TyShowPassive(Win);
end;

procedure TKeepPopover.ActivateWindow;
begin
end;

function TKeepPopover.CanDriveAnimation: Boolean;
begin
  Result := Drive;
end;

function TKeepPopover.Up(AWidth: Integer): TTyPopoverGeometry;
begin
  Result := BeginShowing(Rect(CFar + 100, 100, CFar + 100 + AWidth, 124),
    Rect(CFar, 0, CFar + 1920, 1040), 96);
  ShowPopupWindow;
end;

procedure TKeepPopover.SetDesignTime(AValue: Boolean);
begin
  SetDesigning(AValue, False);
end;

procedure TKeepPopover.SetLoading(AValue: Boolean);
begin
  if AValue then Loading else Loaded;
end;

function TKeepPopover.Win: TForm;
begin
  Result := PopupWindow;
end;

procedure TCountingObserver.PopoverShowingChanged(APopover: TTyCustomPopover);
begin
  Inc(Told);
end;

function TCountingObserver.PopoverPressAnchor(APopover: TTyCustomPopover): TControl;
begin
  Result := nil;
end;

function NewPanel(AOwner: TComponent; AParent: TWinControl; const ABounds: TRect): TCountedPanel;
begin
  Result := TCountedPanel.Create(AOwner);
  Result.Parent := AParent;
  Result.BoundsRect := ABounds;
end;

procedure TPopoverKeepTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(CTheme);
  FForm := TLayoutCountForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 640, 480);
  FPanel := NewPanel(FForm, FForm, Rect(CL, CT, CL + CW, CT + CH));
  FPanel.Name := 'Kept';
  FPanel.Visible := False;
  FChild := NewPanel(FForm, FPanel, Rect(10, 12, 110, 62));
  FChild.TabStop := True;
  FDeep := NewPanel(FForm, FChild, Rect(4, 6, 44, 26));
  FDeep.Font.Height := -20;
  FPop := TKeepPopover.Create(nil);
  FPop.Controller := FCtl;
  FPop.AnimationsEnabled := False;
  FPop.Content := FPanel;
  FPop.KeepContent := True;
  FPop.OnShow := @HandleShow;
  FPop.OnHide := @HandleHide;
  FShown := 0;
  FHidden := 0;
  FAgain := 0;
end;

procedure TPopoverKeepTest.TearDown;
begin
  FreeAndNil(FPop);
  FreeAndNil(FForm);
  FreeAndNil(FCtl);
end;

procedure TPopoverKeepTest.HandleShow(Sender: TObject);
begin
  Inc(FShown);
end;

procedure TPopoverKeepTest.HandleHide(Sender: TObject);
begin
  Inc(FHidden);
end;

procedure TPopoverKeepTest.HideHandler(Sender: TObject);
begin
  if FAgain = 0 then Exit;
  Dec(FAgain);
  FPop.FlyoutPanel.Align := fpaLeft;
  if FPop.AnimationsEnabled then
    FPop.ShowAt(Rect(CFar + 100, 100, CFar + 180, 124))   // the whole of it
  else
    FPop.Up;
end;

procedure TPopoverKeepTest.NoteDown(Sender: TObject);
begin
  FOpacity := 255;
  if TForm(Sender).AlphaBlend then FOpacity := TForm(Sender).AlphaBlendValue;
  FContentShowing := FPanel.Visible;
end;

function TPopoverKeepTest.InPopup(AControl: TControl): Boolean;
begin
  Result := (FPop.Win <> nil) and (AControl.Parent = FPop.Win);
end;

procedure TPopoverKeepTest.CheckHome(const AWhat: string);
begin
  AssertSame(AWhat + ': on its own form', FForm, FPanel.Parent);
  AssertEquals(AWhat + ': its left', CL, FPanel.Left);
  AssertEquals(AWhat + ': its top', CT, FPanel.Top);
  CheckSize(AWhat, CW, CH);
  AssertFalse(AWhat + ': hidden, as it was', FPanel.Visible);
end;

procedure TPopoverKeepTest.CheckSize(const AWhat: string; AWidth, AHeight: Integer);
begin
  AssertEquals(AWhat + ': its width', AWidth, FPanel.Width);
  AssertEquals(AWhat + ': its height', AHeight, FPanel.Height);
end;

{ A second content of the same make that never leaves the form: what the form's scaling does to
  it is what it has to come to for the kept one. }
procedure TPopoverKeepTest.NewTwin;
begin
  FTwin := NewPanel(FForm, FForm, FPanel.BoundsRect);
  FTwin.Visible := False;
  FTwin.Anchors := FPanel.Anchors;
  FTwinChild := NewPanel(FForm, FTwin, FChild.BoundsRect);
  FTwinDeep := NewPanel(FForm, FTwinChild, FDeep.BoundsRect);
  FTwinDeep.Font.Height := FDeep.Font.Height;
  FTwinPinned := NewPanel(FForm, FTwin, Rect(130, 40, 190, 90));
  FTwinPinned.Anchors := [akRight, akBottom];
  FPinned := NewPanel(FForm, FPanel, Rect(130, 40, 190, 90));
  FPinned.Anchors := [akRight, akBottom];
end;

procedure TPopoverKeepTest.CheckLikeTwin(const AWhat: string; AHome: Boolean);
begin
  CheckSize(AWhat, FTwin.Width, FTwin.Height);
  AssertTrue(AWhat + ': what is on it', EqualRect(FTwinChild.BoundsRect, FChild.BoundsRect));
  AssertTrue(AWhat + ': and on that', EqualRect(FTwinDeep.BoundsRect, FDeep.BoundsRect));
  AssertEquals(AWhat + ': the font set there', FTwinDeep.Font.Height, FDeep.Font.Height);
  AssertEquals(AWhat + ': its scale', FTwinDeep.Font.PixelsPerInch, FDeep.Font.PixelsPerInch);
  if not AHome then Exit;
  { What is held at a right or bottom edge LCL puts there when it lays out what shows. }
  FTwin.Visible := True;
  FPanel.Visible := True;
  FForm.Left := CFar;
  TyShowPassive(FForm);
  AssertTrue(AWhat + ': its place', EqualRect(FTwin.BoundsRect, FPanel.BoundsRect));
  AssertTrue(AWhat + ': what is held at its edges, laid out',
    EqualRect(FTwinPinned.BoundsRect, FPinned.BoundsRect));
  AssertTrue(AWhat + ': on the content', FPinned.Left + FPinned.Width < FPanel.Width);
end;

procedure TPopoverKeepTest.ScaleForm(AForm: TCustomForm; AToPPI: Integer);
begin
  AForm.AutoAdjustLayout(lapAutoAdjustForDPI, AForm.PixelsPerInch, AToPPI, 0, 0);
end;

procedure TPopoverKeepTest.Pump(AMs: Integer);
begin
  while FPop.Animating and (AMs > 0) do
  begin
    FPop.AdvanceAnimation(10);
    Dec(AMs, 10);
  end;
end;

function AsText(AComponent: TComponent): string;
var
  bin: TMemoryStream;
  txt: TStringStream;
begin
  bin := TMemoryStream.Create;
  txt := TStringStream.Create('');
  try
    bin.WriteComponent(AComponent);
    bin.Position := 0;
    ObjectBinaryToText(bin, txt);
    Result := txt.DataString;
  finally
    txt.Free;
    bin.Free;
  end;
end;

{ ------------------------------------------------------------------ the property }

procedure TPopoverKeepTest.TestOffIsTheDefaultAndNotWritten;
var
  p: TTyPopover;
begin
  p := TTyPopover.Create(nil);
  try
    AssertFalse('off by default', p.KeepContent);
    AssertEquals('and not in the form file', 0, Pos('KeepContent', AsText(p)));
  finally
    p.Free;
  end;
end;

procedure TPopoverKeepTest.TestOnIsWrittenAndRead;
var
  p: TTyPopover;
  bin: TMemoryStream;
begin
  p := TTyPopover.Create(nil);
  bin := TMemoryStream.Create;
  try
    p.KeepContent := True;
    AssertTrue('written', Pos('KeepContent = True', AsText(p)) > 0);
    bin.WriteComponent(p);
    bin.Position := 0;
    p.KeepContent := False;
    bin.ReadComponent(p);
    AssertTrue('and read', p.KeepContent);
  finally
    bin.Free;
    p.Free;
  end;
end;

procedure TPopoverKeepTest.TestAKeptContentStaysInThePopup;
begin
  FPop.Up;
  AssertTrue('taken into the popup', InPopup(FPanel));
  FPop.Hide;
  AssertFalse('down', FPop.Showing);
  AssertEquals('OnHide as ever', 1, FHidden);
  AssertTrue('and still in the popup', InPopup(FPanel));
  AssertFalse('hidden, as on its form', FPanel.Visible);
  AssertFalse('in a window that is down', FPop.Win.Visible);
  CheckSize('closed', CW, CH);
  FPop.Hide;
  AssertEquals('a Hide on a closed popover fires nothing', 1, FHidden);
  AssertTrue('nor does it send the content home', InPopup(FPanel));
  FPop.Up;
  AssertTrue('up again with it', InPopup(FPanel) and FPanel.Visible);
  AssertEquals('at the band left', CPadX, FPanel.Left);
  AssertEquals('under the strip and the padding', CArrow + CPadY, FPanel.Top);
  CheckSize('up again', CW, CH);
end;

procedure TPopoverKeepTest.TestShownAgainItKeepsItsWindows;
var
  h1, h2, h3: THandle;
  i: Integer;
begin
  { The point of the property. Passive: the windows are really made and shown. }
  FPop.Passive := True;
  FPop.Up;
  AssertTrue('setup: the windows are there', FDeep.HandleAllocated);
  h1 := FPanel.Handle;
  h2 := FChild.Handle;
  h3 := FDeep.Handle;
  for i := 1 to 3 do
  begin
    FPop.Hide;
    AssertFalse('setup: the window went down', FPop.Win.Visible);
    AssertTrue('the content keeps its window while closed',
      FPanel.HandleAllocated and (FPanel.Handle = h1));
    FPop.Up;
    AssertTrue('setup: and up again', FPop.Win.Visible);
  end;
  AssertEquals('the content''s window was made once', 1, FPanel.Made);
  AssertEquals('and the one on it', 1, FChild.Made);
  AssertEquals('and the one on that', 1, FDeep.Made);
  AssertTrue('and they are the same ones',
    (FPanel.Handle = h1) and (FChild.Handle = h2) and (FDeep.Handle = h3));
end;

procedure TPopoverKeepTest.TestItsFormIsLeftAloneByLaterShowings;
begin
  FPop.Up;
  FForm.Passes := 0;
  FPop.Hide;
  FPop.Up;
  FPop.Hide;
  AssertEquals('the form it came from lays nothing out', 0, FForm.Passes);
end;

procedure TPopoverKeepTest.TestOffTheContentStillGoesHome;
begin
  FPop.KeepContent := False;
  FPop.Up;
  FPop.Hide;
  CheckHome('off');
end;

procedure TPopoverKeepTest.TestTurnedOffWhileClosedItGoesHomeAtOnce;
begin
  FPop.Up;
  FPop.Hide;
  FPop.KeepContent := False;
  CheckHome('at once');
  AssertEquals('that is no hiding', 1, FHidden);
end;

procedure TPopoverKeepTest.TestTurnedOffWhileUpItGoesHomeWhenItIsHidden;
begin
  FPop.Up;
  FPop.KeepContent := False;
  AssertTrue('it stays while the popover is up', InPopup(FPanel) and FPop.Showing);
  FPop.Hide;
  CheckHome('hidden');
end;

procedure TPopoverKeepTest.TestTurnedOffWhileFadingItGoesHomeWhenTheFadeEnds;
begin
  FPop.AnimationsEnabled := True;
  FPop.Drive := True;
  FPop.Up;
  FPop.Hide;
  AssertTrue('setup: fading', FPop.Animating);
  FPop.KeepContent := False;
  AssertTrue('it fades with the window', InPopup(FPanel));
  Pump(200);
  CheckHome('faded');
end;

procedure TPopoverKeepTest.TestTurnedOnWhileUpItStays;
begin
  FPop.KeepContent := False;
  FPop.Up;
  FPop.KeepContent := True;
  FPop.Hide;
  AssertTrue('kept from this hiding on', InPopup(FPanel));
end;

{ ------------------------------------------------------------------ Prepare }

procedure TPopoverKeepTest.TestPrepareMakesTheWindows;
var
  covered: TCountedPanel;
  h: THandle;
begin
  covered := NewPanel(FForm, FPanel, Rect(0, 0, 10, 10));
  covered.Visible := False;
  FPop.Prepare;
  AssertTrue('the popup window has its handle', (FPop.Win <> nil) and FPop.Win.HandleAllocated);
  AssertTrue('the content has', FPanel.HandleAllocated);
  AssertTrue('and what is on it', FChild.HandleAllocated);
  AssertTrue('and on that', FDeep.HandleAllocated);
  AssertFalse('what does not show gets none, as at a showing', covered.HandleAllocated);
  AssertFalse('the content itself is hidden, as after a hiding', FPanel.Visible);
  CheckSize('its own size', CW, CH);
  h := FDeep.Handle;
  FPop.Passive := True;
  FPop.Up;
  AssertEquals('the first showing makes no window: the content', 1, FPanel.Made);
  AssertEquals('what is on it', 1, FChild.Made);
  AssertTrue('they are the ones it prepared', FDeep.Handle = h);
end;

procedure TPopoverKeepTest.TestPrepareTellsNobody;
var
  obs: TCountingObserver;
  wasForm: TCustomForm;
  wasControl: TWinControl;
begin
  obs := TCountingObserver.Create(nil);
  try
    FPop.AddObserver(obs);
    wasForm := Screen.ActiveCustomForm;
    wasControl := Screen.ActiveControl;
    FPop.Prepare;
    AssertTrue('setup: it did something', InPopup(FPanel));
    AssertFalse('not showing', FPop.Showing);
    AssertFalse('no window on screen', FPop.Win.Visible or FPop.Win.Showing);
    AssertFalse('nothing moves', FPop.Animating);
    AssertNull('up for nobody', FPop.ShownFor);
    AssertEquals('no OnShow', 0, FShown);
    AssertEquals('no OnHide', 0, FHidden);
    AssertEquals('no observer is told', 0, obs.Told);
    AssertSame('the active form is the same', wasForm, Screen.ActiveCustomForm);
    AssertSame('and the active control', wasControl, Screen.ActiveControl);
    FPop.Hide;
    AssertEquals('a Hide after it has nothing to say', 0, FHidden);
  finally
    obs.Free;
  end;
end;

procedure TPopoverKeepTest.TestPrepareLeavesTheFormWithoutAHandle;
begin
  { From OnCreate the form has no handle yet, and must not get one from here. }
  FPop.Target := NewPanel(FForm, FForm, Rect(0, 0, 80, 24));
  AssertFalse('setup', FForm.HandleAllocated);
  FPop.Prepare;
  AssertTrue('prepared', FDeep.HandleAllocated);
  AssertFalse('the form still has none', FForm.HandleAllocated);
end;

procedure TPopoverKeepTest.TestPrepareWithoutKeepContentDoesNothing;
begin
  FPop.KeepContent := False;
  FPop.Prepare;
  CheckHome('untouched');
  AssertNull('no popup window either', FPop.Win);
end;

procedure TPopoverKeepTest.TestPrepareIsInertInTheDesignerAndWhileLoading;
begin
  FPop.SetDesignTime(True);
  FPop.Prepare;
  CheckHome('in the designer');
  AssertNull('in the designer: no window', FPop.Win);
  FPop.SetDesignTime(False);
  FPop.SetLoading(True);
  FPop.Prepare;
  CheckHome('while loading');
  AssertNull('while loading: no window', FPop.Win);
  FPop.SetLoading(False);
  FPanel.SetLoading(True);
  FPop.Prepare;
  CheckHome('while the content is loading');
  FPanel.SetLoading(False);
  FPop.Prepare;
  AssertTrue('and then it works', InPopup(FPanel));
end;

procedure TPopoverKeepTest.TestPrepareIsInertWhileTheFormGoes;
begin
  FPop.Destroying;   // as the form's Destroying tells every component it owns
  FPop.Prepare;
  CheckHome('going');
  AssertNull('no window for that', FPop.Win);
end;

var
  GAsked: TRect;   // the anchor a work area was last asked for

function NotedWorkArea(const AAnchorScreen: TRect): TRect;
begin
  GAsked := AAnchorScreen;
  Result := Rect(CFar, 0, CFar + 1920, 1040);
end;

procedure TPopoverKeepTest.TestPrepareAsksForTheMonitorOfTheForm;
var
  f: TForm;

  procedure Check(const AWhat: string; ALeft, ATop: Integer);
  begin
    GAsked := Rect(0, 0, 0, 0);
    FPop.Prepare;
    AssertEquals(AWhat + ': its left', ALeft, GAsked.Left);
    AssertEquals(AWhat + ': its top', ATop, GAsked.Top);
  end;

begin
  { The popup is scaled to the monitor it is put on: best the one it will open on. }
  TyPopupWorkArea := @NotedWorkArea;
  f := TForm.CreateNew(nil);
  try
    FForm.SetBounds(310, 220, 640, 480);
    f.SetBounds(130, 140, 300, 200);
    Check('the content''s form', 310, 220);
    Check('the same once it is kept', 310, 220);
    FPop.Target := NewPanel(f, f, Rect(5, 6, 85, 30));
    Check('the Target''s form comes first', 130, 140);
  finally
    f.Free;
    TyPopupWorkArea := @TyMonitorWorkArea;
  end;
end;

procedure TPopoverKeepTest.TestPrepareWhileUpDoesNothing;
var
  place: TRect;
begin
  FPop.Up;
  place := FPop.Win.BoundsRect;
  FPop.Prepare;
  AssertTrue('still up', FPop.Showing);
  AssertTrue('where it was', EqualRect(place, FPop.Win.BoundsRect));
  FPop.AnimationsEnabled := True;
  FPop.Drive := True;
  FPop.Hide;
  AssertTrue('setup: fading', FPop.Animating);
  FPop.Prepare;
  AssertTrue('nor does it touch one that fades', FPop.Animating
    and EqualRect(place, FPop.Win.BoundsRect));
end;

procedure TPopoverKeepTest.TestPrepareAgainMakesWhatIsNew;
var
  extra: TCountedPanel;
begin
  FPop.Prepare;
  extra := NewPanel(FForm, FChild, Rect(0, 0, 10, 10));
  FPop.Prepare;
  AssertTrue('the new control has its window', extra.HandleAllocated);
  AssertEquals('the others keep theirs', 1, FPanel.Made);
  AssertEquals('all of them', 1, FDeep.Made);
end;

procedure TPopoverKeepTest.TestPrepareWithoutContentMakesThePopupWindow;
begin
  FPop.Content := nil;
  FPop.Prepare;
  AssertTrue('the popup window', (FPop.Win <> nil) and FPop.Win.HandleAllocated);
  FPop.Content := FPanel;
  CheckHome('a content set after that is taken at the showing');
  FPop.Up;
  AssertTrue('as ever', InPopup(FPanel));
end;

procedure TPopoverKeepTest.TestPrepareAFlyoutAtTheLengthOfItsTarget;
begin
  { So that the first showing lays nothing out anew. The content itself has its own size again. }
  FPop.FlyoutPanel.Active := True;
  FPop.Target := NewPanel(FForm, FForm, Rect(0, 0, 333, 24));
  FPop.Prepare;
  AssertEquals('the window spans the target', 333, FPop.Win.Width);
  CheckSize('prepared', CW, CH);
end;

{ ------------------------------------------------------------------ letting go }

procedure TPopoverKeepTest.TestAnotherContentSendsTheKeptOneHome;
var
  other: TCountedPanel;
begin
  other := NewPanel(FForm, FForm, Rect(1, 2, 51, 42));
  FPop.Up;
  FPop.Hide;
  FPop.Content := other;
  CheckHome('replaced');
  AssertSame('the new one is where it was', FForm, other.Parent);
  FPop.Up;
  AssertTrue('until the next showing', InPopup(other));
  AssertEquals('which measures to it', 50, other.Width);
  FPop.Hide;
  FPop.Content := nil;
  AssertSame('nil sends it home too', FForm, other.Parent);
end;

procedure TPopoverKeepTest.TestAnotherContentWhileUpSendsTheOldOneHome;
var
  other: TCountedPanel;
begin
  { Also when the hiding would fade: the content that goes home is the one it had. }
  other := NewPanel(FForm, FForm, Rect(1, 2, 51, 42));
  FPop.AnimationsEnabled := True;
  FPop.Drive := True;
  FPop.Up;
  FPop.Content := other;
  AssertFalse('down', FPop.Showing or FPop.Animating);
  AssertEquals('OnHide, once', 1, FHidden);
  CheckHome('the old one');
  AssertSame('the new one stays on the form', FForm, other.Parent);
  AssertTrue('at its place', EqualRect(Rect(1, 2, 51, 42), other.BoundsRect));
end;

procedure TPopoverKeepTest.TestNotKeptAnotherContentWhileUpSendsTheOldOneHome;
var
  other: TCountedPanel;
begin
  { It went home at the end of a fade, and by then Content was the new one: that was put where
    the old one had been, and the old one stayed in the popup window. }
  FPop.KeepContent := False;
  other := NewPanel(FForm, FForm, Rect(1, 2, 51, 42));
  FPop.AnimationsEnabled := True;
  FPop.Drive := True;
  FPop.Up;
  FPop.Content := other;
  AssertFalse('down', FPop.Showing or FPop.Animating);
  AssertEquals('OnHide, once', 1, FHidden);
  CheckHome('the old one');
  AssertSame('the new one stays on the form', FForm, other.Parent);
  AssertTrue('at its place', EqualRect(Rect(1, 2, 51, 42), other.BoundsRect));
  FPop.Up;
  AssertTrue('and is shown the next time', InPopup(other));
  FPop.Hide;
  Pump(200);
  AssertSame('it goes home as well', FForm, other.Parent);
  AssertTrue('to its place', EqualRect(Rect(1, 2, 51, 42), other.BoundsRect));
end;

procedure TPopoverKeepTest.TestNotKeptNoContentWhileUpSendsTheOldOneHome;
begin
  FPop.KeepContent := False;
  FPop.AnimationsEnabled := True;
  FPop.Drive := True;
  FPop.Up;
  FPop.Content := nil;
  Pump(200);
  AssertFalse('down', FPop.Showing or FPop.Animating);
  CheckHome('the old one');
end;

procedure TPopoverKeepTest.TestFreeingThePopoverSendsTheKeptContentHome;
begin
  FPop.Up;
  FPop.Hide;
  FHidden := 0;
  FreeAndNil(FPop);
  CheckHome('freed');
  AssertEquals('without an OnHide', 0, FHidden);
end;

procedure TPopoverKeepTest.TestFreeingTheKeptContent;
begin
  FPop.Up;
  FPop.Hide;
  BeginPoison;
  try
    FreeAndNil(FPanel);
    AssertNull('let go of', FPop.Content);
    FPop.Up;
    AssertTrue('it still opens, without one', FPop.Showing);
    FPop.Hide;
    FPop.KeepContent := False;
    FreeAndNil(FPop);
  finally
    EndPoison;
  end;
end;

procedure TPopoverKeepTest.TestFreeingTheParentOfAKeptContent;
var
  host: TWinControl;
  w: TCountedPanel;
begin
  { #381's case, with the popover closed. }
  host := TWinControl.Create(nil);
  host.Parent := FForm;
  w := NewPanel(FForm, host, Rect(CL, CT, CL + CW, CT + CH));
  FPop.Content := w;
  FPop.Prepare;
  BeginPoison;
  try
    host.Free;
    FPop.Up;
    AssertTrue('it still opens with the content', InPopup(w));
    AssertTrue('which kept its window', w.HandleAllocated);
    FPop.Hide;
    AssertTrue('and keeps it', InPopup(w));
    FPop.KeepContent := False;
  finally
    EndPoison;
  end;
  AssertNull('home is gone: left unparented', w.Parent);
  AssertTrue('at its own place', EqualRect(Rect(CL, CT, CL + CW, CT + CH), w.BoundsRect));
end;

procedure TPopoverKeepTest.TestFreeingTheFormOfAKeptContent;
var
  f: TForm;
  host, w: TWinControl;
  p: TKeepPopover;
  order: Integer;
begin
  { A form goes, and takes the popover and the kept content with it: the popover first, the
    content first, the content's parent first (owned components go last in, first out). And a
    popover of somebody else's, which stays. }
  for order := 0 to 3 do
  begin
    f := TForm.CreateNew(nil);
    p := nil;
    host := nil;
    w := nil;
    if order = 1 then p := TKeepPopover.Create(f);
    if order = 3 then p := TKeepPopover.Create(nil);
    if order <> 2 then host := TWinControl.Create(f);
    w := TWinControl.Create(f);
    if host = nil then host := TWinControl.Create(f);
    if p = nil then p := TKeepPopover.Create(f);
    host.Parent := f;
    w.Parent := host;
    w.SetBounds(CL, CT, CW, CH);
    p.Controller := FCtl;
    p.AnimationsEnabled := False;
    p.Content := w;
    p.KeepContent := True;
    p.Prepare;
    AssertTrue('setup: kept', w.Parent = p.Win);
    BeginPoison;
    try
      f.Free;
      if order = 3 then
      begin
        AssertNull('the one that stays let go of it', p.Content);
        p.Up;
        p.Hide;
        p.Free;
      end;
    finally
      EndPoison;
    end;
  end;
end;

procedure TPopoverKeepTest.TestTheContentGoesHomeAlignedAndVisibleAsItWas;
var
  place: TRect;
begin
  FPanel.Align := alBottom;
  FPanel.Visible := True;
  place := FPanel.BoundsRect;
  FPop.Prepare;
  AssertTrue('setup: kept', InPopup(FPanel) and (FPanel.Align = alNone));
  FPop.KeepContent := False;
  AssertSame('home', FForm, FPanel.Parent);
  AssertTrue('aligned', FPanel.Align = alBottom);
  AssertTrue('and showing', FPanel.Visible);
  AssertTrue('where it was', EqualRect(place, FPanel.BoundsRect));
end;

procedure TPopoverKeepTest.TestAContentTheApplicationMovedIsNotFetchedBack;
var
  other: TWinControl;
begin
  { The application may give a content another parent between two showings. While it is kept it
    comes out of the popup by that; the popover must not take it from there for its old form. }
  other := NewPanel(FForm, FForm, Rect(300, 0, 600, 300));
  FPop.Up;
  FPop.Hide;
  FPanel.Parent := other;
  FPanel.SetBounds(3, 4, CW, CH);
  FPop.Up;
  AssertTrue('taken from its new parent', InPopup(FPanel));
  FPop.Hide;
  FPop.KeepContent := False;
  AssertSame('and given back to that', other, FPanel.Parent);
  AssertEquals('at its place there', 3, FPanel.Left);

  FPop.KeepContent := True;
  FPop.Up;
  FPop.Hide;
  FPanel.Parent := FForm;
  FPanel.SetBounds(5, 6, CW, CH);
  FPop.KeepContent := False;
  AssertSame('not fetched when it is turned off either', FForm, FPanel.Parent);
  AssertEquals('nor moved', 5, FPanel.Left);
end;

procedure TPopoverKeepTest.TestAContentTheApplicationTookWhileUpIsLeftAlone;
var
  other: TWinControl;
  place: TRect;
begin
  { The same, but it is taken while the popover shows it. }
  place := Rect(3, 4, 153, 84);
  other := NewPanel(FForm, FForm, Rect(300, 0, 600, 300));
  FPop.Up;
  FPanel.Parent := other;
  FPanel.BoundsRect := place;
  FPop.Hide;
  AssertSame('it stays where it was put', other, FPanel.Parent);
  AssertTrue('showing', FPanel.Visible);
  AssertTrue('at that size and place', EqualRect(place, FPanel.BoundsRect));
  FPop.Up;
  AssertTrue('and is taken from there the next time', InPopup(FPanel));
  FPop.Hide;
  FPop.KeepContent := False;
  AssertSame('and given back there', other, FPanel.Parent);
  AssertTrue('as it was', FPanel.Visible and EqualRect(place, FPanel.BoundsRect));
end;

procedure TPopoverKeepTest.TestAContentAlignedMeanwhileIsShownInPlace;
begin
  FPop.Up;
  FPop.Hide;
  FPanel.Align := alBottom;
  FPop.Up;
  AssertTrue('it shows', FPanel.Visible);
  AssertTrue('and is placed by the popover', FPanel.Align = alNone);
  AssertEquals('in the content band', CPadX, FPanel.Left);
  FPop.Hide;
  FPop.KeepContent := False;
  AssertTrue('the Align is the one it has on its form from now on', FPanel.Align = alBottom);
end;

{ ------------------------------------------------------------------ two popovers }

procedure TPopoverKeepTest.TestTwoPopoversTakeTheContentFromEachOther;
var
  b: TKeepPopover;
begin
  b := TKeepPopover.Create(nil);
  try
    b.Controller := FCtl;
    b.AnimationsEnabled := False;
    b.Content := FPanel;
    FPop.Up;
    FPop.Hide;
    b.Up;
    AssertSame('the other one has it now', b.Win, FPanel.Parent);
    b.Hide;
    CheckHome('that one does not keep it');
    FPop.Up;
    AssertTrue('and the first takes it again', InPopup(FPanel));
    CheckSize('at its own size', CW, CH);
    FPop.Hide;
    b.KeepContent := True;
    b.Up;
    b.Hide;
    AssertSame('kept by the other', b.Win, FPanel.Parent);
    FPop.Up;
    AssertTrue('and back', InPopup(FPanel));
    FPop.Hide;
    FreeAndNil(b);
    AssertTrue('the other''s end is nothing to it', InPopup(FPanel));
    FPop.KeepContent := False;
    CheckHome('home was never lost');
  finally
    b.Free;
  end;
end;

procedure TPopoverKeepTest.TestAnotherPopoverTakesTheContentFromOneThatIsUp;
var
  b: TKeepPopover;
begin
  { A press on the second popover's button dismisses the first, which is still fading out when
    the second goes up; or the first stays up (CloseOnClickOutside = False). }
  b := TKeepPopover.Create(nil);
  try
    b.Controller := FCtl;
    b.Content := FPanel;
    b.AnimationsEnabled := False;
    FPop.AnimationsEnabled := True;
    FPop.Drive := True;
    FPop.Up;
    FPop.Hide;
    AssertTrue('setup: fading', FPop.Animating);
    b.Up;
    AssertFalse('the fade is over', FPop.Animating);
    AssertEquals('with its OnHide', 1, FHidden);
    AssertSame('the content is in the one that is up', b.Win, FPanel.Parent);
    FPop.Drive := False;
    FPop.AnimationsEnabled := False;
    FPop.Up;
    AssertFalse('it takes the content from one that is up, which goes down', b.Showing);
    AssertTrue('and has it', InPopup(FPanel));
    FPop.AnimationsEnabled := True;
    FPop.Drive := True;
    b.Up;
    AssertFalse('the same with a fade: down at once', FPop.Showing or FPop.Animating);
    AssertEquals('OnHide again', 2, FHidden);
    b.Hide;
    CheckHome('home was never lost');
  finally
    b.Free;
  end;
end;

procedure TPopoverKeepTest.TestNotKeptAnotherPopoverTakesItFromOneThatFades;
var
  b: TKeepPopover;
begin
  { Two buttons, each with its popover, and one content for both. The press on the second
    button dismisses the first popover, which is still fading out when the second goes up. The
    second took the first one's window for the content's home, and the end of the fade fetched
    the content out of the second. }
  FPop.KeepContent := False;
  b := TKeepPopover.Create(nil);
  try
    b.Controller := FCtl;
    b.Content := FPanel;
    b.AnimationsEnabled := False;
    FPop.AnimationsEnabled := True;
    FPop.Drive := True;
    FPop.Up;
    FPop.Hide;
    AssertTrue('setup: fading', FPop.Animating);
    b.Up;
    Pump(200);
    AssertFalse('the fade is over', FPop.Animating);
    AssertEquals('with its OnHide, once', 1, FHidden);
    AssertSame('the content is in the one that is up', b.Win, FPanel.Parent);
    AssertTrue('and shows', FPanel.Visible);
    CheckSize('at its own size', CW, CH);
    b.Hide;
    CheckHome('home was never lost');
  finally
    b.Free;
  end;
end;

procedure TPopoverKeepTest.TestNotKeptAnotherPopoverTakesItFromOneThatIsUp;
var
  b: TKeepPopover;
begin
  { The first one stays up (CloseOnClickOutside = False), or the second is shown by code. }
  FPop.KeepContent := False;
  b := TKeepPopover.Create(nil);
  try
    b.Controller := FCtl;
    b.Content := FPanel;
    b.AnimationsEnabled := False;
    FPop.Up;
    b.Up;
    AssertFalse('it goes down', FPop.Showing);
    AssertEquals('with its OnHide', 1, FHidden);
    AssertTrue('hidden by code, not by the user', FPop.HideReason = phrCode);
    AssertSame('the content is in the second', b.Win, FPanel.Parent);
    AssertTrue('and shows', FPanel.Visible);
    FPop.Up;
    AssertFalse('and the other way round', b.Showing);
    AssertTrue('back in the first', InPopup(FPanel));
    FreeAndNil(b);
    AssertTrue('the other''s end is nothing to it', InPopup(FPanel));
    FPop.Hide;
    CheckHome('home was never lost');
  finally
    b.Free;
  end;
end;

procedure TPopoverKeepTest.TestPrepareDoesNotTakeTheContentFromOneThatIsUp;
var
  b: TKeepPopover;
begin
  b := TKeepPopover.Create(nil);
  try
    b.Controller := FCtl;
    b.AnimationsEnabled := False;
    b.Content := FPanel;
    b.KeepContent := True;
    FPop.Up;
    b.Prepare;
    AssertTrue('the first is still up', FPop.Showing);
    AssertTrue('with its content', InPopup(FPanel));
    FPop.AnimationsEnabled := True;
    FPop.Drive := True;
    FPop.Hide;
    b.Prepare;
    AssertTrue('nor from one that is fading out', FPop.Animating and InPopup(FPanel));
    Pump(200);
    b.Prepare;
    AssertSame('from one that only keeps it, it does', b.Win, FPanel.Parent);
  finally
    b.Free;
  end;
  CheckHome('home was never lost');
end;

{ ------------------------------------------------------------------ size }

procedure TPopoverKeepTest.TestASizeGivenBetweenShowingsCounts;
var
  geo: TTyPopoverGeometry;
begin
  FPop.Up;
  FPop.Hide;
  FPanel.Width := 260;
  FPanel.Height := 140;
  geo := FPop.Up;
  AssertEquals('the popup is measured to it', 260 + 2 * CPadX, geo.Frame.Right - geo.Frame.Left);
  AssertEquals('the height too', 140 + 2 * CPadY + CArrow, geo.Frame.Bottom - geo.Frame.Top);
  CheckSize('up', 260, 140);
  FPop.Hide;
  CheckSize('closed', 260, 140);
  FPanel.Width := 270;
  FPop.KeepContent := False;
  CheckSize('it goes home with the size it has', 270, 140);
  AssertEquals('to its place', CL, FPanel.Left);
end;

procedure TPopoverKeepTest.TestAFlyoutsStretchIsNotKept;
var
  geo: TTyPopoverGeometry;
begin
  FPop.FlyoutPanel.Active := True;
  FPop.Up(600);
  AssertEquals('setup: stretched along the edge', 600 - 2 * CPadX, FPanel.Width);
  FPop.Hide;
  CheckSize('closed it has its own size again', CW, CH);
  FPop.FlyoutPanel.Align := fpaLeft;
  geo := FPop.Up(600);
  AssertEquals('so the panel at the other edge is as thick as it should be',
    CW + 2 * CPadX, geo.Frame.Right - geo.Frame.Left);
  FPop.Hide;
  FPop.KeepContent := False;
  CheckHome('home');
end;

procedure TPopoverKeepTest.TestAnchorsDoNotStretchAKeptContent;
var
  tall: Integer;
begin
  { Anchored to all four sides of its form, and now in a window that changes its size. }
  FPop.Passive := True;
  FPanel.Anchors := [akLeft, akTop, akRight, akBottom];
  FPop.Up;
  CheckSize('first', CW, CH);
  tall := FPop.Win.Height;
  FPop.Hide;
  FPop.Title := 'A title';
  FPop.Up;
  AssertTrue('setup: the popup grew', FPop.Win.Height > tall);
  CheckSize('second', CW, CH);
  FPop.Hide;
  FPop.Title := '';
  FPop.Up;
  AssertEquals('setup: and shrank', tall, FPop.Win.Height);
  CheckSize('third', CW, CH);
end;

{ ------------------------------------------------------------------ scale }

procedure TPopoverKeepTest.TestScaledWithItsFormWhileKept;
var
  geo: TTyPopoverGeometry;
begin
  { The form moves to a monitor with another DPI while the popover is closed. The content is
    not on it, so LCL's scaling passes it by. }
  NewTwin;
  FPop.Up;
  FPop.Hide;
  ScaleForm(FForm, FForm.PixelsPerInch * 3 div 2);
  AssertTrue('setup: the twin was scaled', FTwin.Width > CW);
  geo := FPop.Up;
  CheckLikeTwin('up', False);
  AssertEquals('and the popup is measured to it', FTwin.Width + 2 * CPadX,
    geo.Frame.Right - geo.Frame.Left);
  FPop.Hide;
  FPop.Up;
  CheckLikeTwin('up again', False);
  FPop.Hide;
  ScaleForm(FForm, FForm.PixelsPerInch * 2);
  FPop.KeepContent := False;
  CheckLikeTwin('home, on a form scaled once more', True);
end;

procedure TPopoverKeepTest.TestHeldAtTheRightOfAFormThatIsScaled;
begin
  { A control on the form would keep its distance from the right edge. The content comes back
    when that edge has moved. }
  FPanel.Anchors := [akTop, akRight];
  NewTwin;
  FPop.Up;
  FPop.Hide;
  ScaleForm(FForm, FForm.PixelsPerInch * 3 div 2);
  FPop.KeepContent := False;
  CheckLikeTwin('home', True);
end;

procedure TPopoverKeepTest.TestNotKeptHeldAtTheRightOfAFormScaledWhileUp;
begin
  { As above, for a content that comes home when the popover is hidden. }
  FPanel.Anchors := [akTop, akRight];
  NewTwin;
  FPop.KeepContent := False;
  FPop.Passive := True;
  FPop.Up;
  ScaleForm(FForm, FForm.PixelsPerInch * 3 div 2);
  FPop.Hide;
  CheckLikeTwin('home', True);
end;

procedure TPopoverKeepTest.TestThePopupsScalingLeavesAKeptContentAlone;
begin
  { The popup window is scaled while it is closed: it is placed on another monitor, or the
    system scale is changed. That scales what is on the window; a kept content is not the
    window's to scale. }
  FPop.Up;
  FPop.Hide;
  ScaleForm(FPop.Win, FPop.Win.PixelsPerInch * 3 div 2);
  CheckSize('closed', CW, CH);
  AssertTrue('what is on it too', EqualRect(Rect(10, 12, 110, 62), FChild.BoundsRect));
  FPop.Up;
  AssertTrue('up', InPopup(FPanel));
  CheckSize('up', CW, CH);
  AssertTrue('and what is on it', EqualRect(Rect(10, 12, 110, 62), FChild.BoundsRect));
  FPop.Hide;
  FPop.KeepContent := False;
  CheckHome('home');
end;

procedure TPopoverKeepTest.TestScaledTogetherWhileKeptIsScaledOnce;
var
  ppi, order: Integer;
begin
  { Form and popup window follow the same monitor, in either order. }
  NewTwin;
  FPop.Up;
  FPop.Hide;
  for order := 0 to 1 do
  begin
    if order = 0 then ppi := FForm.PixelsPerInch * 3 div 2 else ppi := FForm.PixelsPerInch * 2;
    if order = 0 then ScaleForm(FForm, ppi);
    ScaleForm(FPop.Win, ppi);
    if order = 1 then ScaleForm(FForm, ppi);
    FPop.Up;
    CheckLikeTwin(Format('up, order %d', [order]), False);
    FPop.Hide;
  end;
  FPop.KeepContent := False;
  CheckLikeTwin('home', True);
end;

procedure TPopoverKeepTest.TestScaledTogetherWhileUpIsScaledOnce;
var
  ppi: Integer;
begin
  { The system scale is changed while the popover is up: the popup window scales the content in
    it, and the form everything else. }
  NewTwin;
  FPop.Passive := True;
  FPop.Up;
  ppi := FForm.PixelsPerInch * 3 div 2;
  ScaleForm(FPop.Win, ppi);
  ScaleForm(FForm, ppi);
  AssertTrue('setup: the popup scaled it', EqualRect(FTwinChild.BoundsRect, FChild.BoundsRect));
  FPop.Hide;
  FPop.Up;
  CheckLikeTwin('up again', False);
  FPop.Hide;
  FPop.KeepContent := False;
  CheckLikeTwin('home', True);
end;

procedure TPopoverKeepTest.TestAFlyoutWhoseFormIsScaledWhileUp;
begin
  { The form alone, with the content stretched along an edge: it is its own size that is
    scaled, not the one it is stretched to. }
  NewTwin;
  FPop.FlyoutPanel.Active := True;
  FPop.Up(600);
  ScaleForm(FForm, FForm.PixelsPerInch * 3 div 2);
  FPop.Hide;
  FPop.KeepContent := False;
  CheckLikeTwin('home', True);
end;

procedure TPopoverKeepTest.TestScaledWithThePopupAloneItGoesBackToItsForm;
begin
  { The popup window alone comes to another scale while it is up. Between showings the content
    is its form's: back at that scale. Passive: a window that is up lays its controls out. The
    least width is scaled along, and is then more than the content's own width. }
  NewTwin;
  FPanel.Constraints.MinWidth := 150;
  FPop.Passive := True;
  FPop.Up;
  ScaleForm(FPop.Win, FPop.Win.PixelsPerInch * 2);
  AssertEquals('setup: scaled in the popup', 200, FChild.Width);
  AssertEquals('setup: and laid out there', 260, FPinned.Left);
  AssertEquals('setup: with its least width', 300, FPanel.Constraints.MinWidth);
  FPop.Hide;
  CheckHome('home');
  CheckLikeTwin('home', True);
end;

procedure TPopoverKeepTest.TestNotKeptScaledWithThePopupAloneItGoesBackToItsForm;
begin
  { The popup window comes to another scale while it is up, with the content on it. That went
    home at its old size with everything on it at the new one. }
  NewTwin;
  FPop.KeepContent := False;
  FPop.Passive := True;
  FPop.Up;
  ScaleForm(FPop.Win, FPop.Win.PixelsPerInch * 2);
  AssertEquals('setup: scaled in the popup', 200, FChild.Width);
  FPop.Hide;
  CheckHome('home');
  CheckLikeTwin('home', True);
end;

procedure TPopoverKeepTest.TestNotKeptScaledTogetherWhileUpIsScaledOnce;
var
  ppi: Integer;
begin
  NewTwin;
  FPop.KeepContent := False;
  FPop.Passive := True;
  FPop.Up;
  ppi := FForm.PixelsPerInch * 3 div 2;
  ScaleForm(FPop.Win, ppi);
  ScaleForm(FForm, ppi);
  FPop.Hide;
  CheckLikeTwin('home', True);
end;

procedure TPopoverKeepTest.TestNotKeptScaledWithItsFormAloneWhileUp;
begin
  { The form is dragged to a monitor of another scale while the popover stays where it is. }
  NewTwin;
  FPop.KeepContent := False;
  FPop.Passive := True;
  FPop.Up;
  ScaleForm(FForm, FForm.PixelsPerInch * 3 div 2);
  FPop.Hide;
  CheckLikeTwin('home', True);
end;

procedure TPopoverKeepTest.CheckFitsItsMonitor;
var
  was: Boolean;
  ppi: Integer;
  geo: TTyPopoverGeometry;
  child: TRect;
begin
  { TCustomForm.Show scales a form to its monitor with everything on it. The content is at its
    form's scale already, so by then the popup window must be at its monitor's. }
  was := Application.Scaled;
  Application.Scaled := True;
  try
    child := FChild.BoundsRect;
    FPop.Up;
    FPop.Hide;
    if FPop.Win.Monitor = nil then Exit;   // a session with no display attached
    ppi := FPop.Win.Monitor.PixelsPerInch;
    AssertEquals('the first time', ppi, FPop.Win.PixelsPerInch);
    ScaleForm(FPop.Win, ppi * 2);          // as it would be after a monitor of twice the DPI
    geo := FPop.Up;
    AssertEquals('at its monitor''s scale again', ppi, FPop.Win.PixelsPerInch);
    AssertTrue('and still where it is placed', EqualRect(geo.Frame, FPop.Win.BoundsRect));
    FPop.Win.AutoScale;                    // what TCustomForm.Show begins with
    CheckSize('the content is as it was', CW, CH);
    AssertTrue('and what is on it', EqualRect(child, FChild.BoundsRect));
    FPop.Hide;
    FPop.KeepContent := False;
    CheckHome('home');
    AssertTrue('what is on it too', EqualRect(child, FChild.BoundsRect));
  finally
    Application.Scaled := was;
  end;
end;

procedure TPopoverKeepTest.TestThePopupFitsItsMonitorBeforeTheContentComes;
begin
  CheckFitsItsMonitor;
end;

procedure TPopoverKeepTest.TestNotKeptThePopupFitsItsMonitorBeforeTheContentComes;
begin
  FPop.KeepContent := False;
  CheckFitsItsMonitor;
end;

{$IFDEF LCLWin32}
var
  GMonitorPPI: Integer;

type
  { Every monitor has GMonitorPPI dots to the inch. In place of the application's widgetset. }
  TOneScaleWidgetSet = class(TWin32WidgetSet)
  public
    function GetDpiForMonitor(hmonitor: HMONITOR; dpiType: TMonitorDpiType; out dpiX: UINT;
      out dpiY: UINT): HRESULT; override;
  end;

function TOneScaleWidgetSet.GetDpiForMonitor(hmonitor: HMONITOR; dpiType: TMonitorDpiType;
  out dpiX: UINT; out dpiY: UINT): HRESULT;
begin
  dpiX := GMonitorPPI;
  dpiY := GMonitorPPI;
  Result := S_OK;
end;

procedure TPopoverKeepTest.CheckOnAMonitorOfAnotherScale;
var
  was: Boolean;
  real: Pointer;
  turn, keeps: Integer;

  function Px(ALogical: Integer): Integer;
  begin
    Result := MulDiv(ALogical, GMonitorPPI, 96);
  end;

begin
  { The form goes to a monitor of another scale than the primary's, which Screen.PixelsPerInch
    is, and the popover is shown there; then the form comes back. ShowAt itself, and the scaling
    TCustomForm.Show begins with. }
  NewTwin;
  was := Application.Scaled;
  real := PPointer(WidgetSet)^;
  keeps := Ord(FPop.KeepContent);
  Application.Scaled := True;
  GMonitorPPI := Screen.PixelsPerInch;
  PPointer(WidgetSet)^ := Pointer(TOneScaleWidgetSet);
  try
    FPop.Fits := True;
    for turn := 0 to 2 do
    begin
      if turn = 1 then GMonitorPPI := Screen.PixelsPerInch * 3 div 2
      else GMonitorPPI := Screen.PixelsPerInch;
      ScaleForm(FForm, GMonitorPPI);
      FPop.ShowAt(Rect(CFar + 100, 100, CFar + 180, 124));
      AssertEquals(Format('showing %d: the popup is at its monitor''s scale', [turn]), GMonitorPPI,
        FPop.Win.PixelsPerInch);
      AssertEquals(Format('showing %d: and paints at it', [turn]), GMonitorPPI,
        FPop.Win.Font.PixelsPerInch);
      CheckLikeTwin(Format('showing %d: up', [turn]), False);
      { laid out in the pixels it is painted in }
      AssertEquals(Format('showing %d: the padding', [turn]), Px(CPadX), FPanel.Left);
      AssertEquals(Format('showing %d: so wide', [turn]), FTwin.Width + 2 * Px(CPadX),
        FPop.Win.Width);
      AssertEquals(Format('showing %d: so high', [turn]),
        FTwin.Height + 2 * Px(CPadY) + Px(CArrow), FPop.Win.Height);
      FPop.Hide;
      if keeps = 0 then
      begin
        CheckLikeTwin(Format('showing %d: home', [turn]), False);
        AssertSame(Format('showing %d: on its form', [turn]), FForm, FPanel.Parent);
      end;
    end;
    FPop.KeepContent := False;
    CheckHome('home in the end');
  finally
    PPointer(WidgetSet)^ := real;
    Application.Scaled := was;
  end;
end;

procedure TPopoverKeepTest.TestOnAMonitorOfAnotherScale;
begin
  CheckOnAMonitorOfAnotherScale;
end;

procedure TPopoverKeepTest.TestNotKeptOnAMonitorOfAnotherScale;
begin
  FPop.KeepContent := False;
  CheckOnAMonitorOfAnotherScale;
end;

procedure TPopoverKeepTest.TestPreparedForAMonitorOfAnotherScale;
var
  was: Boolean;
  real: Pointer;
  size: TPoint;
begin
  { So that the first showing lays nothing out anew. }
  was := Application.Scaled;
  real := PPointer(WidgetSet)^;
  Application.Scaled := True;
  GMonitorPPI := Screen.PixelsPerInch * 3 div 2;
  PPointer(WidgetSet)^ := Pointer(TOneScaleWidgetSet);
  try
    FPop.Fits := True;
    ScaleForm(FForm, GMonitorPPI);
    FPop.Prepare;
    size := Point(FPop.Win.Width, FPop.Win.Height);
    AssertEquals('the padding is at the monitor''s scale',
      FPanel.Width + 2 * MulDiv(CPadX, GMonitorPPI, 96), size.X);
    FPop.ShowAt(Rect(CFar + 100, 100, CFar + 180, 124));
    AssertEquals('as wide as it was prepared', size.X, FPop.Win.Width);
    AssertEquals('and as high', size.Y, FPop.Win.Height);
  finally
    PPointer(WidgetSet)^ := real;
    Application.Scaled := was;
  end;
end;

procedure TPopoverKeepTest.TestShownOnAMonitorOfAnotherScaleWhileUp;
var
  was: Boolean;
  real: Pointer;
begin
  { Up beside one control, and then beside another whose form is on another monitor, without
    going down between: it is the popup that scales the content then. Its own form was not.
    Passive: a window that is up lays its controls out. }
  NewTwin;
  FPop.KeepContent := False;
  FPop.Passive := True;
  was := Application.Scaled;
  real := PPointer(WidgetSet)^;
  Application.Scaled := True;
  GMonitorPPI := Screen.PixelsPerInch;
  PPointer(WidgetSet)^ := Pointer(TOneScaleWidgetSet);
  try
    FPop.Fits := True;
    FPop.ShowAt(Rect(CFar + 100, 100, CFar + 180, 124));
    GMonitorPPI := Screen.PixelsPerInch * 2;
    FPop.ShowAt(Rect(CFar + 300, 100, CFar + 380, 124));
    AssertEquals('scaled with the popup', 200, FChild.Width);
    CheckSize('the whole of it', 2 * CW, 2 * CH);
    AssertEquals('and laid out there', 260, FPinned.Left);
    AssertEquals('which is as wide', 2 * CW + 2 * MulDiv(CPadX, GMonitorPPI, 96), FPop.Win.Width);
    FPop.Hide;
    CheckHome('home');
    GMonitorPPI := Screen.PixelsPerInch;   // the form is on its own monitor
    CheckLikeTwin('home', True);
  finally
    PPointer(WidgetSet)^ := real;
    Application.Scaled := was;
  end;
end;

procedure TPopoverKeepTest.TestAnApplicationThatIsNotScaled;
var
  was: Boolean;
  real: Pointer;
begin
  { The LCL scales no window of it, so the popup paints at the screen's scale wherever it is. }
  FPop.KeepContent := False;
  was := Application.Scaled;
  real := PPointer(WidgetSet)^;
  Application.Scaled := False;
  GMonitorPPI := Screen.PixelsPerInch * 2;
  PPointer(WidgetSet)^ := Pointer(TOneScaleWidgetSet);
  try
    FPop.Fits := True;
    FPop.ShowAt(Rect(CFar + 100, 100, CFar + 180, 124));
    AssertEquals('it paints at', Screen.PixelsPerInch, FPop.Win.Font.PixelsPerInch);
    AssertEquals('and is laid out at the same', MulDiv(CPadX, Screen.PixelsPerInch, 96), FPanel.Left);
    CheckSize('the content is left alone', CW, CH);
  finally
    PPointer(WidgetSet)^ := real;
    Application.Scaled := was;
  end;
end;
{$ENDIF}

procedure TPopoverKeepTest.TestAFormThatComesLaterScalesNothing;
var
  host, w: TWinControl;
begin
  { The content was taken from a panel that was on no form: there is no scale to compare the
    form's with that the panel is put on later. }
  host := TCountedPanel.Create(FForm);
  host.SetBounds(0, 0, 300, 200);
  w := NewPanel(FForm, host, Rect(CL, CT, CL + CW, CT + CH));
  FPop.Content := w;
  FPop.Prepare;
  AssertTrue('setup', InPopup(w));
  host.Parent := FForm;
  FPop.Up;
  AssertEquals('up', CW, w.Width);
  FPop.Hide;
  FPop.KeepContent := False;
  AssertSame('home', host, w.Parent);
  AssertTrue('at its place', EqualRect(Rect(CL, CT, CL + CW, CT + CH), w.BoundsRect));
end;

{ ------------------------------------------------------------------ focus, animation }

procedure TPopoverKeepTest.TestTheNextShowingStartsAtTheFirstControl;
var
  second: TCountedPanel;
begin
  { As a showing without KeepContent does: the popup window has no active control, and the form
    then gives the focus to the first one. }
  second := NewPanel(FForm, FPanel, Rect(0, 70, 50, 90));
  second.TabStop := True;
  FPop.Up;
  FPop.Win.ActiveControl := second;
  FPop.Hide;
  AssertNull('no control is the active one', FPop.Win.ActiveControl);
  { It leaves the content before the window goes down: the control that has it gets its OnExit
    in time for OnHide. A content that still showed would get it straight back. }
  FPop.Passive := True;
  FPop.Up;
  FPop.Win.OnHide := @NoteDown;
  FOpacity := -1;
  FPop.Hide;
  AssertEquals('setup: the window went down', 255, FOpacity);
  AssertFalse('the content was hidden before it', FContentShowing);
end;

procedure TPopoverKeepTest.TestShownElsewhereWhileUpTheFocusStays;
begin
  { A Show while it is up moves it; to the content that is no new showing. }
  FPop.Up;
  FPop.Win.ActiveControl := FChild;
  FPop.Up(160);
  AssertSame('the control still has it', FChild, FPop.Win.ActiveControl);
end;

procedure TPopoverKeepTest.TestAFadeOutKeepsTheContent;
begin
  FPop.AnimationsEnabled := True;
  FPop.Drive := True;
  FPop.Up;
  FPop.Hide;
  AssertTrue('setup: fading', FPop.Animating);
  AssertEquals('OnHide waits for the end of it', 0, FHidden);
  Pump(200);
  AssertFalse('faded', FPop.Animating);
  AssertEquals('OnHide', 1, FHidden);
  AssertTrue('the content stayed', InPopup(FPanel));
  AssertFalse('the window is opaque again', FPop.Win.AlphaBlend);
  AssertEquals('all of it', 255, FPop.Win.AlphaBlendValue);
  FPop.Up;
  AssertTrue('and up again', InPopup(FPanel) and FPop.Showing);
end;

procedure TPopoverKeepTest.TestTheWindowIsDownBeforeItsOpacityIsBack;
begin
  { A content that goes home is out of the window by the time it is made opaque again; a kept
    one is in it, and would flash up at the end of every fade-out. }
  FPop.Passive := True;
  FPop.AnimationsEnabled := True;
  FPop.Drive := True;
  FPop.Up;
  FPop.Win.OnHide := @NoteDown;
  FOpacity := -1;
  FPop.Hide;
  Pump(200);
  AssertEquals('it went down as the fade left it', 0, FOpacity);
  AssertFalse('and is opaque for the next time', FPop.Win.AlphaBlend);
end;

procedure TPopoverKeepTest.TestShownAgainOutOfItsOwnHiding;
begin
  { Hiding the window activates another one, and that one's handlers may show the popover
    again. It is then up, and measured to the content's own size, not to the one it was
    stretched to a moment ago. }
  FPop.Passive := True;
  FPop.FlyoutPanel.Active := True;
  FPop.Up(600);
  FPop.Win.OnHide := @HideHandler;
  FAgain := 1;
  FPop.Hide;
  AssertEquals('setup: shown again', 0, FAgain);
  AssertTrue('up', FPop.Showing);
  AssertTrue('with the content showing', FPanel.Visible);
  AssertEquals('as thick as the content', CW + 2 * CPadX, FPop.Win.Width);
  AssertEquals('which is as wide as ever', CW, FPanel.Width);
  { Its animation is not the ended showing's to stop: it would stand still where it began. }
  FPop.AnimationsEnabled := True;
  FAgain := 1;
  FPop.Hide;
  AssertEquals('setup: once more', 0, FAgain);
  AssertTrue('up, and coming in', FPop.Showing and FPop.Animating);
  FPop.AnimationsEnabled := False;
  { Or the content is hidden, and an OnExit in it does. }
  FPop.Win.OnHide := nil;
  FPanel.OnHidden := @HideHandler;
  FAgain := 1;
  FPop.Hide;
  AssertEquals('setup: again', 0, FAgain);
  AssertTrue('up, and its window with it', FPop.Showing and FPop.Win.Visible);
  AssertTrue('and its content', FPanel.Visible);
  FPanel.OnHidden := nil;
  FPop.Hide;
  FPop.KeepContent := False;
  CheckHome('home');
end;

{ ------------------------------------------------------------------ a form written at run time }

procedure TPopoverKeepTest.TestAFormIsWrittenWholeOnceTheContentIsHome;
begin
  { LCL writes what is on a form, and a kept content is not. Documented: turn KeepContent off
    around the saving. }
  FPop.Prepare;
  FPop.KeepContent := False;
  AssertTrue('the content is written', Pos('object Kept: TCountedPanel', AsText(FForm)) > 0);
end;

initialization
  RegisterClass(TCountedPanel);
  RegisterTest(TPopoverKeepTest);
end.
