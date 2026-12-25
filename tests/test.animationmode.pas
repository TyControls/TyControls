unit test.animationmode;

{ #657: one place to say whether controls animate. TTyStyleController.AnimationMode follows the
  system (the default), or says always or never, and every control that moves from one state to
  the next asks it (AnimationsOn, AnimationStepMs).

  TAnimationModeQuestionTest is about the question and who answers it. TAnimationModeControlsTest
  puts the same demands to every control that has an animation: a TAnimCase each, which knows how
  to start a change, whether what is painted has got there, and how to let a frame pass. The
  controls get real window handles (nothing animates without one) on a form that is never shown.
  The timers are not waited for: a frame is their OnTimer, called. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, TypInfo, Graphics, Forms, Controls, ExtCtrls, ComCtrls,
  fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Controller, tyControls.Base, tyControls.PlatformWS,
  tyControls.Panel, tyControls.Button, tyControls.ToggleSwitch, tyControls.CircularProgress,
  tyControls.Gauge, tyControls.LevelMeter, tyControls.Meter, tyControls.ProgressBar,
  tyControls.TrackBar, tyControls.ScrollBar, tyControls.TabSet, tyControls.ExPanel,
  tyControls.Accordion, tyControls.SplitView, tyControls.ImageView, tyControls.Popover,
  tyControls.Transitions, tyControls.ActivityBar, tyControls.ActivityIndicator,
  tyControls.GearActivityIndicator;

type
  { What every test here leaves as it found it. }
  TAnimationModeTestCase = class(TTestCase)
  private
    FSavedHook: TTySystemAnimationsHook;
    FSavedMode: TTyAnimationMode;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  end;

  TAnimationModeQuestionTest = class(TAnimationModeTestCase)
  published
    procedure TestFollowingTheSystemIsTheDefault;
    procedure TestAControllerThatFollowsAnswersAsTheSystemDoes;
    procedure TestAlwaysAndNeverDoNotAskTheSystem;
    procedure TestTheDefaultControllerSpeaksForThoseThatFollow;
    procedure TestAControllersOwnWordGoesFirst;
    procedure TestTheAnswerIsKeptAndAChangeIsNoticed;
    procedure TestAClockThatGoesBackAsksAgain;
    procedure TestWithNobodyToAskAnimationsAreOn;
    procedure TestAFailingQuestionMeansOn;
    procedure TestTheStepOfAnAnimation;
    procedure TestTheModeIsSavedInAForm;
    procedure TestTheSystemsAnswerIsTheOneOfItsSetting;
    procedure TestTheLibraryAsksTheSystem;
  end;

  TAnimCase = class;
  TAnimCaseClass = class of TAnimCase;

  { One control and one animation of it. }
  TAnimCase = class
  protected
    FCtl: TTyStyleController;
    FHost: TForm;
    FPanel: TTyPanel;
    FLog: TStringList;
    procedure Note(const AWhat: string);   // the same thing again and again is noted once
    procedure NoteChange(Sender: TObject);
    procedure Build; virtual; abstract;
    function TimerOwner: TComponent; virtual; abstract;
    function Timer: TTimer; virtual;       // the animation's; nil before there is one
  public
    constructor Create;
    destructor Destroy; override;
    procedure SetMode(AMode: TTyAnimationMode);
    { Starts the change. }
    procedure Change; virtual; abstract;
    { What is painted is the state the change leads to. }
    function AtEnd: Boolean; virtual; abstract;
    { A frame is on its way. }
    function Running: Boolean; virtual;
    procedure Frame; virtual;
    { The control's own switch. }
    function HasOwnSwitch: Boolean; virtual;
    procedure SetOwnSwitch(AOn: Boolean); virtual;
    property Log: TStringList read FLog;
  end;

  TAnimationModeControlsTest = class(TAnimationModeTestCase)
  private
    FFailed: TStringList;
    { Every control is looked at, and those that fail are named together at the end. }
    procedure Expect(AOk: Boolean; ACase: TAnimCase; const AWhat: string);
    procedure NobodyFailed;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestNeverIsThereAtOnce;
    procedure TestFollowingASystemWithoutAnimationsIsThereAtOnce;
    procedure TestAlwaysAnimatesWhateverTheSystemSays;
    procedure TestAControlsOwnSwitchTurnsItsAnimationOff;
    procedure TestTurnedOffUnderWayItGoesToTheEnd;
    procedure TestTheOwnSwitchTurnedOffUnderWayDoesTheSame;
    procedure TestTheEventsAreTheSame;
    procedure TestTurnedOnAgainItAnimatesAgain;
  end;

  { What is particular to one control. }
  TAnimationModeSpecialsTest = class(TAnimationModeTestCase)
  published
    procedure TestTheMarqueeGoesOn;
    procedure TestTheActivityIndicatorsGoOn;
    procedure TestAControlWithoutAControllerAsksTheDefaultOne;
    procedure TestAControlAsksItsFormsController;
    procedure TestAScrollBarWithoutThumbGlideStillAsksForItsFade;
    procedure TestAScrollBarStillWaitsBeforeItGoes;
    procedure TestASlideThatDoesNotPlayNeverLeavesItsPlace;
    procedure TestAPlainControlSlidesAsItsThemedParentSays;
    procedure TestAPanelFoldedAtOnceRemembersItsHeight;
    procedure TestEveryUnitWithAnAnimatorAsks;
  end;

implementation

uses
  Math;

{$IFDEF WINDOWS}
{ The unit Windows would hide Rect and more. }
function SystemParametersInfoW(uiAction, uiParam: LongWord; pvParam: Pointer;
  fWinIni: LongWord): LongBool; stdcall; external 'user32.dll' name 'SystemParametersInfoW';
{$ENDIF}

const
  Theme =
    ':root { --popover-move-distance: 12; }' +
    'TyButton { background: #202020; color: #FFFFFF; border-width: 0px; }' +
    'TyButton:hover { background: #F0F0F0; }' +
    'TyScrollBar { background: #202020; border-width: 0px; }' +
    'TyExPanel { background: #FFFFFF; border-width: 0px; }';

var
  GWanted: Boolean;      // what the stub system answers
  GAsked: Integer;       // how often it was asked
  GClock: QWord;
  GFromTheStart: TTySystemAnimationsHook;   // what the library has set, before the test program

function StubSystem: Boolean;
begin
  Inc(GAsked);
  Result := GWanted;
end;

function BrokenSystem: Boolean;
begin
  Inc(GAsked);
  raise Exception.Create('no answer');
  Result := False;
end;

function StubClock: QWord;
begin
  Result := GClock;
end;

{ ---- TAnimationModeTestCase ---- }

procedure TAnimationModeTestCase.SetUp;
begin
  FSavedHook := TySystemAnimationsHook;
  FSavedMode := TyDefaultController.AnimationMode;
  GAsked := 0;
  GWanted := True;
  { Far from any answer an earlier test left behind. }
  GClock := GClock + 10 * cTySystemAnimationsKeepMs;
  TySystemAnimationsClock := @StubClock;
end;

procedure TAnimationModeTestCase.TearDown;
begin
  TySystemAnimationsHook := FSavedHook;
  TySystemAnimationsClock := nil;
  TyDefaultController.AnimationMode := FSavedMode;
end;

{ ---- the question ---- }

procedure TAnimationModeQuestionTest.TestFollowingTheSystemIsTheDefault;
var
  c: TTyStyleController;
  info: PPropInfo;
begin
  c := TTyStyleController.Create(nil);
  try
    AssertTrue('a new controller follows the system', c.AnimationMode = tamFollowSystem);
    AssertTrue('and so does the default one', TyDefaultController.AnimationMode = tamFollowSystem);
    info := GetPropInfo(c, 'AnimationMode');
    AssertTrue('the Object Inspector shows it', info <> nil);
    AssertEquals('its declared default is what a new one has', Ord(tamFollowSystem), info^.Default);
  finally
    c.Free;
  end;
end;

procedure TAnimationModeQuestionTest.TestAControllerThatFollowsAnswersAsTheSystemDoes;
var
  c: TTyStyleController;
begin
  TySystemAnimationsHook := @StubSystem;
  c := TTyStyleController.Create(nil);
  try
    GWanted := False;
    AssertFalse('the system says no', c.AnimationsOn);
    GClock := GClock + 10 * cTySystemAnimationsKeepMs;
    GWanted := True;
    AssertTrue('the system says yes', c.AnimationsOn);
  finally
    c.Free;
  end;
end;

procedure TAnimationModeQuestionTest.TestAlwaysAndNeverDoNotAskTheSystem;
var
  c: TTyStyleController;
begin
  TySystemAnimationsHook := @StubSystem;
  c := TTyStyleController.Create(nil);
  try
    GWanted := False;
    c.AnimationMode := tamAlways;
    AssertTrue('always', c.AnimationsOn);
    GWanted := True;
    c.AnimationMode := tamNever;
    AssertFalse('never', c.AnimationsOn);
    AssertEquals('the system was not asked', 0, GAsked);
  finally
    c.Free;
  end;
end;

procedure TAnimationModeQuestionTest.TestTheDefaultControllerSpeaksForThoseThatFollow;
var
  c: TTyStyleController;
begin
  TySystemAnimationsHook := @StubSystem;
  c := TTyStyleController.Create(nil);
  try
    TyDefaultController.AnimationMode := tamNever;
    AssertFalse('its never is everybody''s', c.AnimationsOn);
    AssertFalse('and its own', TyDefaultController.AnimationsOn);
    GWanted := False;
    TyDefaultController.AnimationMode := tamAlways;
    AssertTrue('its always as well', c.AnimationsOn);
    AssertEquals('the system was not asked', 0, GAsked);
    TyDefaultController.AnimationMode := tamFollowSystem;
    AssertFalse('it says nothing: the system does', c.AnimationsOn);
  finally
    c.Free;
  end;
end;

procedure TAnimationModeQuestionTest.TestAControllersOwnWordGoesFirst;
var
  c: TTyStyleController;
begin
  c := TTyStyleController.Create(nil);
  try
    TyDefaultController.AnimationMode := tamNever;
    c.AnimationMode := tamAlways;
    AssertTrue('always, though the default controller says never', c.AnimationsOn);
    TyDefaultController.AnimationMode := tamAlways;
    c.AnimationMode := tamNever;
    AssertFalse('never, though the default controller says always', c.AnimationsOn);
    AssertTrue('which changes nothing for the others', TyDefaultController.AnimationsOn);
  finally
    c.Free;
  end;
end;

procedure TAnimationModeQuestionTest.TestTheAnswerIsKeptAndAChangeIsNoticed;
begin
  TySystemAnimationsHook := @StubSystem;
  AssertTrue('on', TySystemAnimationsOn);
  AssertEquals('asked once', 1, GAsked);
  GWanted := False;   // the user turns it off
  GClock := GClock + cTySystemAnimationsKeepMs - 1;
  AssertTrue('the answer stands for a while', TySystemAnimationsOn);
  AssertTrue('for every question', TySystemAnimationsOn);
  AssertEquals('a frame does not ask the system', 1, GAsked);
  GClock := GClock + 1;
  AssertFalse('then the change is noticed', TySystemAnimationsOn);
  AssertEquals('with one more question', 2, GAsked);
  GWanted := True;
  GClock := GClock + cTySystemAnimationsKeepMs - 1;
  AssertFalse('the new answer stands as long', TySystemAnimationsOn);
  GClock := GClock + 1;
  AssertTrue('and is asked for again', TySystemAnimationsOn);
  AssertEquals('three in all', 3, GAsked);
end;

{ GetTickCount64 of FPC 3.2.2 is the time of day on macOS: it can be put back. }
procedure TAnimationModeQuestionTest.TestAClockThatGoesBackAsksAgain;
begin
  TySystemAnimationsHook := @StubSystem;
  AssertTrue('on', TySystemAnimationsOn);
  GWanted := False;
  GClock := GClock - 5 * cTySystemAnimationsKeepMs;
  AssertFalse('an answer from the future does not count', TySystemAnimationsOn);
end;

procedure TAnimationModeQuestionTest.TestWithNobodyToAskAnimationsAreOn;
begin
  TySystemAnimationsHook := @StubSystem;
  GWanted := False;
  AssertFalse('there is somebody, who says no', TySystemAnimationsOn);
  TySystemAnimationsHook := nil;
  AssertTrue('nobody: on, and at once', TySystemAnimationsOn);
end;

procedure TAnimationModeQuestionTest.TestAFailingQuestionMeansOn;
begin
  TySystemAnimationsHook := @StubSystem;
  GWanted := False;
  AssertFalse('an answer is kept', TySystemAnimationsOn);
  TySystemAnimationsHook := @BrokenSystem;
  GAsked := 0;
  AssertTrue('no answer: on', TySystemAnimationsOn);
  AssertTrue('still', TySystemAnimationsOn);
  AssertEquals('and it is not asked again at every frame', 1, GAsked);
end;

procedure TAnimationModeQuestionTest.TestTheStepOfAnAnimation;
var
  c: TTyStyleController;
begin
  c := TTyStyleController.Create(nil);
  try
    c.AnimationMode := tamAlways;
    AssertEquals('on: the time that has passed', 16, c.AnimationStepMs(True, 16));
    AssertEquals('the control''s own switch off: all the way', High(Integer),
      c.AnimationStepMs(False, 16));
    c.AnimationMode := tamNever;
    AssertEquals('never: all the way', High(Integer), c.AnimationStepMs(True, 16));
    AssertEquals('its own switch cannot turn it on', High(Integer), c.AnimationStepMs(False, 16));
  finally
    c.Free;
  end;
end;

procedure TAnimationModeQuestionTest.TestTheModeIsSavedInAForm;

  function TextOf(AComponent: TComponent): string;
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

var
  a, b: TTyStyleController;
  bin: TMemoryStream;
begin
  a := TTyStyleController.Create(nil);
  b := TTyStyleController.Create(nil);
  bin := TMemoryStream.Create;
  try
    AssertEquals('the default is not written', 0, Pos('AnimationMode', TextOf(a)));
    a.AnimationMode := tamNever;
    AssertTrue('never is', Pos('AnimationMode = tamNever', TextOf(a)) > 0);
    bin.WriteComponent(a);
    bin.Position := 0;
    bin.ReadComponent(b);
    AssertTrue('and read back', b.AnimationMode = tamNever);
  finally
    bin.Free;
    b.Free;
    a.Free;
  end;
end;

{ Whatever this machine is set to: the library reads the setting the system names for it. }
procedure TAnimationModeQuestionTest.TestTheSystemsAnswerIsTheOneOfItsSetting;
{$IFDEF WINDOWS}
const
  CLIENT_AREA_ANIMATION = $1042;   // SPI_GETCLIENTAREAANIMATION
var
  expected: LongBool;
begin
  expected := False;
  AssertTrue('the system answers', SystemParametersInfoW(CLIENT_AREA_ANIMATION, 0,
    @expected, 0));
  AssertEquals('Show animations in Windows', Boolean(expected), TySystemWantsAnimations);
end;
{$ELSE}
begin
  { What the answer is depends on the desktop; that asking it does no harm does not. }
  TySystemWantsAnimations;
end;
{$ENDIF}

{ The test program takes the hook out, so nothing else here would notice that nobody set it. }
procedure TAnimationModeQuestionTest.TestTheLibraryAsksTheSystem;
begin
  AssertTrue('the platform answers the hook',
    GFromTheStart = TTySystemAnimationsHook(@TySystemWantsAnimations));
end;

{ ---- TAnimCase ---- }

constructor TAnimCase.Create;
begin
  inherited Create;
  FLog := TStringList.Create;
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(Theme);
  FCtl.AnimationMode := tamNever;   // what is needed to get ready is not animated
  FHost := TForm.CreateNew(nil);
  FHost.SetBounds(0, 0, 400, 300);
  FPanel := TTyPanel.Create(FHost);
  FPanel.Parent := FHost;
  FPanel.Controller := FCtl;
  FPanel.SetBounds(0, 0, 400, 300);
  Build;
  FHost.HandleNeeded;
  FPanel.HandleNeeded;
end;

destructor TAnimCase.Destroy;
begin
  FreeAndNil(FHost);
  FreeAndNil(FCtl);
  FreeAndNil(FLog);
  inherited Destroy;
end;

procedure TAnimCase.SetMode(AMode: TTyAnimationMode);
begin
  FCtl.AnimationMode := AMode;
end;

procedure TAnimCase.Note(const AWhat: string);
begin
  if (FLog.Count = 0) or (FLog[FLog.Count - 1] <> AWhat) then FLog.Add(AWhat);
end;

procedure TAnimCase.NoteChange(Sender: TObject);
begin
  Note('change');
end;

function TAnimCase.Timer: TTimer;
var
  i: Integer;
  o: TComponent;
begin
  Result := nil;
  o := TimerOwner;
  if o = nil then Exit;
  for i := 0 to o.ComponentCount - 1 do
    if o.Components[i] is TTimer then Exit(TTimer(o.Components[i]));
end;

function TAnimCase.Running: Boolean;
begin
  Result := (Timer <> nil) and Timer.Enabled;
end;

procedure TAnimCase.Frame;
var
  t: TTimer;
begin
  t := Timer;
  if t <> nil then t.OnTimer(t);
end;

function TAnimCase.HasOwnSwitch: Boolean;
begin
  Result := False;
end;

procedure TAnimCase.SetOwnSwitch(AOn: Boolean);
begin
end;

{ ---- the controls, and what of them is protected ---- }

type
  TButtonAccess = class(TTyButton);
  TToggleAccess = class(TTyToggleSwitch);
  TCircularAccess = class(TTyCircularProgress);
  TGaugeAccess = class(TTyGauge);
  TLevelAccess = class(TTyLevelMeter);
  TMeterAccess = class(TTyMeter);
  TTrackAccess = class(TTyTrackBar);
  TTabAccess = class(TTyTabSet);
  TExPanelAccess = class(TTyExPanel);

  TProgressAccess = class(TTyProgressBar)
  protected
    { On a form that is not shown, for the marquee. }
    function IsVisible: Boolean; override;
  end;

  { A bar whose frames are 16 ms apart, whenever they are called. }
  TBarAccess = class(TTyScrollBar)
  protected
    function TickElapsedMs: Integer; override;
    function FadeTickElapsedMs: Integer; override;
  end;

  TSplitAccess = class(TTySplitView)
  protected
    function IsVisible: Boolean; override;   // the form is not shown, the pane is asked for all the same
  end;

  TPopoverAccess = class(TTyPopover)
  protected
    function CanDriveAnimation: Boolean; override;
  end;

  { Notes every place it is put at. }
  TSliding = class(TTyPanel)
  public
    Leftmost, Rightmost: Integer;
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Integer); override;
  end;

function TProgressAccess.IsVisible: Boolean;
begin
  Result := Visible;
end;

function TBarAccess.TickElapsedMs: Integer;
begin
  Result := 16;
end;

function TBarAccess.FadeTickElapsedMs: Integer;
begin
  Result := 16;
end;

function TSplitAccess.IsVisible: Boolean;
begin
  Result := Visible;
end;

function TPopoverAccess.CanDriveAnimation: Boolean;
begin
  Result := True;
end;

procedure TSliding.SetBounds(ALeft, ATop, AWidth, AHeight: Integer);
begin
  if ALeft < Leftmost then Leftmost := ALeft;
  if ALeft > Rightmost then Rightmost := ALeft;
  inherited SetBounds(ALeft, ATop, AWidth, AHeight);
end;

type
  { One control on the panel, its timer its own. }
  TOneControl = class(TAnimCase)
  protected
    function Subject: TControl; virtual; abstract;
    procedure Place(AControl: TControl; AWidth, AHeight: Integer);
    function TimerOwner: TComponent; override;
  end;

  TWithSwitch = class(TOneControl)
  public
    function HasOwnSwitch: Boolean; override;
  end;

  TButtonHoverCase = class(TWithSwitch)
  protected
    B: TButtonAccess;
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure SetOwnSwitch(AOn: Boolean); override;
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TButtonLeaveCase = class(TButtonHoverCase)
  protected
    procedure Build; override;
  public
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TToggleCase = class(TWithSwitch)
  protected
    T: TToggleAccess;
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure SetOwnSwitch(AOn: Boolean); override;
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TCircularCase = class(TWithSwitch)
  protected
    C: TCircularAccess;
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure SetOwnSwitch(AOn: Boolean); override;
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TGaugeCase = class(TWithSwitch)
  protected
    G: TGaugeAccess;
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure SetOwnSwitch(AOn: Boolean); override;
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TLevelCase = class(TWithSwitch)
  protected
    L: TLevelAccess;
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure SetOwnSwitch(AOn: Boolean); override;
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TMeterCase = class(TWithSwitch)
  protected
    M: TMeterAccess;
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure SetOwnSwitch(AOn: Boolean); override;
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TProgressCase = class(TWithSwitch)
  protected
    P: TProgressAccess;
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure SetOwnSwitch(AOn: Boolean); override;
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TTrackCase = class(TWithSwitch)
  protected
    T: TTrackAccess;
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure SetOwnSwitch(AOn: Boolean); override;
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TTabCase = class(TWithSwitch)
  protected
    T: TTabAccess;
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure SetOwnSwitch(AOn: Boolean); override;
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TThumbCase = class(TWithSwitch)
  protected
    S: TBarAccess;
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure SetOwnSwitch(AOn: Boolean); override;
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  { A scroll bar that comes back, and one that goes. Its hide timer runs on through the delay:
    what is under way is the level. }
  TFadeInCase = class(TOneControl)
  protected
    S: TBarAccess;
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure Change; override;
    function AtEnd: Boolean; override;
    function Running: Boolean; override;
    procedure Frame; override;
  end;

  TFadeOutCase = class(TFadeInCase)
  protected
    procedure Build; override;
  public
    procedure Change; override;
    function AtEnd: Boolean; override;
    function Running: Boolean; override;
  end;

  TExPanelCase = class(TOneControl)
  protected
    P: TExPanelAccess;
    procedure NoteCollapse(Sender: TObject);
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TAccordionCase = class(TOneControl)
  protected
    A: TTyAccordion;
    P, Q: TExPanelAccess;
    procedure NoteCollapse(Sender: TObject);
    procedure NoteLayout(Sender: TObject);
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TSplitCase = class(TWithSwitch)
  protected
    V: TSplitAccess;
    procedure NoteClosing(Sender: TObject; var AllowChange: Boolean);
    procedure NoteClosed(Sender: TObject);
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure SetOwnSwitch(AOn: Boolean); override;
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TImageViewCase = class(TOneControl)
  protected
    V: TTyImageView;
    Target: Double;
    procedure NoteZoom(Sender: TObject);
    procedure Build; override;
    function Subject: TControl; override;
  public
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  { The popover's timer belongs to nobody a test could ask: its public step is the frame. }
  TPopoverShowCase = class(TAnimCase)
  protected
    P: TPopoverAccess;
    Content: TTyPanel;
    Geo: TTyPopoverGeometry;
    procedure NoteHide(Sender: TObject);
    procedure Build; override;
    function TimerOwner: TComponent; override;
    procedure Up;
  public
    destructor Destroy; override;
    procedure Change; override;
    function AtEnd: Boolean; override;
    function Running: Boolean; override;
    procedure Frame; override;
    function HasOwnSwitch: Boolean; override;
    procedure SetOwnSwitch(AOn: Boolean); override;
  end;

  TPopoverHideCase = class(TPopoverShowCase)
  protected
    procedure Build; override;
  public
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  TSlideCase = class(TAnimCase)
  protected
    P: TSliding;
    procedure Build; override;
    function TimerOwner: TComponent; override;
  public
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;

  {$IFDEF MSWINDOWS}
  { A form fades; this one sits on the panel, so nothing comes up on the screen. }
  TFadeFormCase = class(TAnimCase)
  protected
    F: TForm;
    procedure Build; override;
    function TimerOwner: TComponent; override;
  public
    procedure Change; override;
    function AtEnd: Boolean; override;
  end;
  {$ENDIF}

const
  { Every animation of the library. }
  CCases: array[0..{$IFDEF MSWINDOWS}20{$ELSE}19{$ENDIF}] of TAnimCaseClass = (
    TButtonHoverCase, TButtonLeaveCase, TToggleCase, TCircularCase, TGaugeCase, TLevelCase,
    TMeterCase, TProgressCase, TTrackCase, TTabCase, TThumbCase, TFadeInCase, TFadeOutCase,
    TExPanelCase, TAccordionCase, TSplitCase, TImageViewCase, TPopoverShowCase, TPopoverHideCase,
    TSlideCase {$IFDEF MSWINDOWS}, TFadeFormCase{$ENDIF});

{ TOneControl }

procedure TOneControl.Place(AControl: TControl; AWidth, AHeight: Integer);
begin
  AControl.Parent := FPanel;
  AControl.SetBounds(10, 10, AWidth, AHeight);
  if AControl is TWinControl then TWinControl(AControl).HandleNeeded;
end;

function TOneControl.TimerOwner: TComponent;
begin
  Result := Subject;
end;

{ TWithSwitch }

function TWithSwitch.HasOwnSwitch: Boolean;
begin
  Result := True;
end;

{ the button }

procedure TButtonHoverCase.Build;
begin
  B := TButtonAccess.Create(FHost);
  Place(B, 80, 28);
end;

function TButtonHoverCase.Subject: TControl;
begin
  Result := B;
end;

procedure TButtonHoverCase.SetOwnSwitch(AOn: Boolean);
begin
  B.AnimationsEnabled := AOn;
end;

procedure TButtonHoverCase.Change;
begin
  B.MouseEnter;
end;

function TButtonHoverCase.AtEnd: Boolean;
begin
  Result := B.BgAnimProgress = 1;
end;

procedure TButtonLeaveCase.Build;
begin
  inherited Build;
  B.MouseEnter;
end;

procedure TButtonLeaveCase.Change;
begin
  B.MouseLeave;
end;

function TButtonLeaveCase.AtEnd: Boolean;
begin
  Result := B.BgAnimProgress = 0;
end;

{ the toggle switch }

procedure TToggleCase.Build;
begin
  T := TToggleAccess.Create(FHost);
  T.OnChange := @NoteChange;
  Place(T, 44, 24);
end;

function TToggleCase.Subject: TControl;
begin
  Result := T;
end;

procedure TToggleCase.SetOwnSwitch(AOn: Boolean);
begin
  T.AnimationsEnabled := AOn;
end;

procedure TToggleCase.Change;
begin
  T.Toggle;   // a Checked that is set does not slide (#711)
end;

function TToggleCase.AtEnd: Boolean;
begin
  Result := T.KnobAnimProgress = 1;
end;

{ the instruments }

procedure TCircularCase.Build;
begin
  C := TCircularAccess.Create(FHost);
  Place(C, 80, 80);
end;

function TCircularCase.Subject: TControl;
begin
  Result := C;
end;

procedure TCircularCase.SetOwnSwitch(AOn: Boolean);
begin
  C.AnimationsEnabled := AOn;
end;

procedure TCircularCase.Change;
begin
  C.Position := 50;
end;

function TCircularCase.AtEnd: Boolean;
begin
  Result := SameValue(C.DisplayFrac, 0.5, 1e-6);
end;

procedure TGaugeCase.Build;
begin
  G := TGaugeAccess.Create(FHost);
  Place(G, 80, 80);
end;

function TGaugeCase.Subject: TControl;
begin
  Result := G;
end;

procedure TGaugeCase.SetOwnSwitch(AOn: Boolean);
begin
  G.AnimationsEnabled := AOn;
end;

procedure TGaugeCase.Change;
begin
  G.Value := 50;
end;

function TGaugeCase.AtEnd: Boolean;
begin
  Result := SameValue(G.DisplayFrac, 0.5, 1e-6);
end;

procedure TLevelCase.Build;
begin
  L := TLevelAccess.Create(FHost);
  Place(L, 80, 20);
end;

function TLevelCase.Subject: TControl;
begin
  Result := L;
end;

procedure TLevelCase.SetOwnSwitch(AOn: Boolean);
begin
  L.AnimationsEnabled := AOn;
end;

procedure TLevelCase.Change;
begin
  L.Value := 50;
end;

function TLevelCase.AtEnd: Boolean;
begin
  Result := SameValue(L.DisplayFrac, 0.5, 1e-6);
end;

procedure TMeterCase.Build;
begin
  M := TMeterAccess.Create(FHost);
  Place(M, 80, 80);
end;

function TMeterCase.Subject: TControl;
begin
  Result := M;
end;

procedure TMeterCase.SetOwnSwitch(AOn: Boolean);
begin
  M.AnimationsEnabled := AOn;
end;

procedure TMeterCase.Change;
begin
  M.Value := 50;
end;

function TMeterCase.AtEnd: Boolean;
begin
  Result := SameValue(M.DisplayFrac, 0.5, 1e-6);
end;

procedure TProgressCase.Build;
begin
  P := TProgressAccess.Create(FHost);
  P.OnChange := @NoteChange;
  Place(P, 200, 20);
end;

function TProgressCase.Subject: TControl;
begin
  Result := P;
end;

procedure TProgressCase.SetOwnSwitch(AOn: Boolean);
begin
  P.AnimationsEnabled := AOn;
end;

procedure TProgressCase.Change;
begin
  P.Position := 50;
end;

function TProgressCase.AtEnd: Boolean;
begin
  Result := SameValue(P.DisplayPos, 50, 1e-4);
end;

procedure TTrackCase.Build;
begin
  T := TTrackAccess.Create(FHost);
  T.OnChange := @NoteChange;
  Place(T, 200, 30);
end;

function TTrackCase.Subject: TControl;
begin
  Result := T;
end;

procedure TTrackCase.SetOwnSwitch(AOn: Boolean);
begin
  T.AnimationsEnabled := AOn;
end;

procedure TTrackCase.Change;
begin
  T.Position := T.Max;
end;

function TTrackCase.AtEnd: Boolean;
begin
  Result := SameValue(T.DisplayPos, T.Max, 1e-4);
end;

{ the tab headers }

procedure TTabCase.Build;
begin
  T := TTabAccess.Create(FHost);
  Place(T, 300, 30);
  T.Tabs.Add('one');
  T.Tabs.Add('two');
  T.TabIndex := 0;
  T.OnChange := @NoteChange;
end;

function TTabCase.Subject: TControl;
begin
  Result := T;
end;

procedure TTabCase.SetOwnSwitch(AOn: Boolean);
begin
  T.AnimationsEnabled := AOn;
end;

procedure TTabCase.Change;
begin
  T.TabIndex := 1;
end;

function TTabCase.AtEnd: Boolean;
begin
  Result := (T.TabIndex = 1) and (T.GetTabFadeEased = 1);
end;

{ the scroll bar }

procedure TThumbCase.Build;
begin
  S := TBarAccess.Create(FHost);
  S.OnChange := @NoteChange;
  Place(S, 12, 200);
end;

function TThumbCase.Subject: TControl;
begin
  Result := S;
end;

procedure TThumbCase.SetOwnSwitch(AOn: Boolean);
begin
  S.AnimationsEnabled := AOn;
end;

procedure TThumbCase.Change;
begin
  S.Position := 60;
end;

function TThumbCase.AtEnd: Boolean;
begin
  Result := S.DisplayPos = 60;
end;

procedure TFadeInCase.Build;
begin
  S := TBarAccess.Create(FHost);
  S.AutoHide := sbahAuto;
  Place(S, 12, 200);
  S.AutoHideTick(S.EffectiveAutoHideMs);   // nobody used it for that long: gone
end;

function TFadeInCase.Subject: TControl;
begin
  Result := S;
end;

procedure TFadeInCase.Change;
begin
  S.NoteActivity;
end;

function TFadeInCase.AtEnd: Boolean;
begin
  Result := S.FadeLevel = 1;
end;

function TFadeInCase.Running: Boolean;
begin
  Result := S.AutoHideClockArmed and (S.FadeLevel < 1);
end;

procedure TFadeInCase.Frame;
begin
  S.HandleHideTimerTick;
end;

procedure TFadeOutCase.Build;
begin
  inherited Build;
  S.NoteActivity;                          // and back
end;

procedure TFadeOutCase.Change;
begin
  S.AutoHideTick(S.EffectiveAutoHideMs);
end;

function TFadeOutCase.AtEnd: Boolean;
begin
  Result := S.FadeLevel = 0;
end;

function TFadeOutCase.Running: Boolean;
begin
  Result := S.AutoHideClockArmed and (S.FadeLevel > 0);
end;

{ the folding panels }

procedure TExPanelCase.NoteCollapse(Sender: TObject);
begin
  Note('collapse');
end;

procedure TExPanelCase.Build;
begin
  P := TExPanelAccess.Create(FHost);
  P.OnCollapse := @NoteCollapse;
  Place(P, 200, 180);
end;

function TExPanelCase.Subject: TControl;
begin
  Result := P;
end;

procedure TExPanelCase.Change;
begin
  P.Collapsed := True;
end;

function TExPanelCase.AtEnd: Boolean;
begin
  Result := P.Height = P.HeaderHeight;
end;

procedure TAccordionCase.NoteCollapse(Sender: TObject);
begin
  Note('collapse');
end;

procedure TAccordionCase.NoteLayout(Sender: TObject);
begin
  Note('layout');
end;

procedure TAccordionCase.Build;
begin
  A := TTyAccordion.Create(FHost);
  Place(A, 200, 260);
  P := TExPanelAccess.Create(FHost);
  P.Parent := A;
  Q := TExPanelAccess.Create(FHost);
  Q.Parent := A;
  A.MoveSection(Q, 1);   // which lays the stack out
  P.OnCollapse := @NoteCollapse;
  A.OnLayoutChanged := @NoteLayout;
end;

function TAccordionCase.Subject: TControl;
begin
  Result := A;
end;

procedure TAccordionCase.Change;
begin
  P.Collapsed := True;
end;

function TAccordionCase.AtEnd: Boolean;
begin
  Result := P.Height = P.HeaderHeight;
end;

procedure TSplitCase.NoteClosing(Sender: TObject; var AllowChange: Boolean);
begin
  Note('closing');
end;

procedure TSplitCase.NoteClosed(Sender: TObject);
begin
  { Whoever waits for the pane to be gone finds it gone. }
  Note('closed at ' + IntToStr(V.Width) + ' ' + GetEnumName(TypeInfo(TTySplitViewState), Ord(V.State)));
end;

procedure TSplitCase.Build;
begin
  V := TSplitAccess.Create(FHost);
  Place(V, 200, 260);
  V.OnClosing := @NoteClosing;
  V.OnClosed := @NoteClosed;
end;

function TSplitCase.Subject: TControl;
begin
  Result := V;
end;

procedure TSplitCase.SetOwnSwitch(AOn: Boolean);
begin
  V.UseAnimation := AOn;
end;

procedure TSplitCase.Change;
begin
  V.Close;
end;

function TSplitCase.AtEnd: Boolean;
begin
  Result := V.State = svsClosed;
end;

{ the picture }

procedure TImageViewCase.NoteZoom(Sender: TObject);
begin
  Note('zoom');
end;

procedure TImageViewCase.Build;
var
  bmp: TBGRABitmap;
begin
  V := TTyImageView.Create(FHost);
  Place(V, 200, 200);
  bmp := TBGRABitmap.Create(20, 20, BGRA(255, 0, 0));
  try
    V.AssignBitmap(bmp);
  finally
    bmp.Free;
  end;
  V.ZoomToActual;
  V.OnZoomChange := @NoteZoom;
end;

function TImageViewCase.Subject: TControl;
begin
  Result := V;
end;

procedure TImageViewCase.Change;
begin
  V.ZoomAt(2, 100, 100);
end;

function TImageViewCase.AtEnd: Boolean;
begin
  Result := SameValue(V.Zoom, 2, 1e-6);
end;

{ the popover }

procedure TPopoverShowCase.NoteHide(Sender: TObject);
begin
  Note('hide');
end;

procedure TPopoverShowCase.Build;
begin
  Content := TTyPanel.Create(FHost);
  Content.Parent := FPanel;
  Content.SetBounds(0, 0, 120, 60);
  P := TPopoverAccess.Create(nil);
  P.Controller := FCtl;
  P.Content := Content;
  P.OnHide := @NoteHide;
end;

destructor TPopoverShowCase.Destroy;
begin
  FreeAndNil(P);
  inherited Destroy;
end;

function TPopoverShowCase.TimerOwner: TComponent;
begin
  Result := nil;
end;

{ All of a Show but putting the window up. }
procedure TPopoverShowCase.Up;
begin
  Geo := P.BeginShowing(Rect(300, 300, 360, 324), Rect(0, 0, 1000, 800), 96);
  P.ArmShowAnimation(Geo, 96);
end;

procedure TPopoverShowCase.Change;
begin
  Up;
end;

function TPopoverShowCase.AtEnd: Boolean;
begin
  Result := (P.PopupWindow <> nil) and EqualRect(P.PopupWindow.BoundsRect, Geo.Frame)
    and not P.PopupWindow.AlphaBlend;
end;

function TPopoverShowCase.Running: Boolean;
begin
  Result := P.Animating;
end;

procedure TPopoverShowCase.Frame;
begin
  P.AdvanceAnimation(16);
end;

function TPopoverShowCase.HasOwnSwitch: Boolean;
begin
  { Its setter finishes a running animation by itself; that stays so. }
  Result := True;
end;

procedure TPopoverShowCase.SetOwnSwitch(AOn: Boolean);
begin
  P.AnimationsEnabled := AOn;
end;

procedure TPopoverHideCase.Build;
begin
  inherited Build;
  Up;
end;

procedure TPopoverHideCase.Change;
begin
  P.Hide;
end;

function TPopoverHideCase.AtEnd: Boolean;
begin
  Result := (Content.Parent = FPanel) and (Log.IndexOf('hide') >= 0);
end;

{ the transitions }

procedure TSlideCase.Build;
begin
  P := TSliding.Create(FHost);
  P.Parent := FPanel;
  P.Controller := FCtl;
  P.Visible := False;
  P.SetBounds(100, 50, 120, 60);
  P.HandleNeeded;
  P.Leftmost := P.Left;
  P.Rightmost := P.Left;
end;

function DriverOf(AControl: TControl): TComponent;
var
  i, k: Integer;
begin
  for i := 0 to AControl.ComponentCount - 1 do
    for k := 0 to AControl.Components[i].ComponentCount - 1 do
      if AControl.Components[i].Components[k] is TTimer then Exit(AControl.Components[i]);
  Result := nil;
end;

function TSlideCase.TimerOwner: TComponent;
begin
  Result := DriverOf(P);
end;

procedure TSlideCase.Change;
begin
  TySlideIn(P, ttSlideLeft);
end;

function TSlideCase.AtEnd: Boolean;
begin
  Result := P.Visible and (P.Left = 100) and (P.Top = 50);
end;

{$IFDEF MSWINDOWS}
procedure TFadeFormCase.Build;
begin
  F := TForm.CreateNew(FHost);
  F.BorderStyle := bsNone;
  F.Parent := FPanel;
  F.SetBounds(10, 10, 100, 80);
  F.HandleNeeded;
end;

function TFadeFormCase.TimerOwner: TComponent;
begin
  Result := DriverOf(F);
end;

procedure TFadeFormCase.Change;
begin
  TyFadeIn(F);
end;

function TFadeFormCase.AtEnd: Boolean;
begin
  Result := F.Visible and not F.AlphaBlend;
end;
{$ENDIF}

{ ---- every control ---- }

procedure TAnimationModeControlsTest.SetUp;
begin
  inherited SetUp;
  FFailed := TStringList.Create;
end;

procedure TAnimationModeControlsTest.TearDown;
begin
  FreeAndNil(FFailed);
  inherited TearDown;
end;

procedure TAnimationModeControlsTest.Expect(AOk: Boolean; ACase: TAnimCase; const AWhat: string);
begin
  if not AOk then FFailed.Add(ACase.ClassName + ': ' + AWhat);
end;

procedure TAnimationModeControlsTest.NobodyFailed;
begin
  AssertEquals('what should be and is not', '', Trim(FFailed.Text));
end;

procedure Settle(ACase: TAnimCase);
var
  n: Integer;
begin
  n := 0;
  while ACase.Running and (n < 1000) do
  begin
    ACase.Frame;
    Inc(n);
  end;
end;

procedure TAnimationModeControlsTest.TestNeverIsThereAtOnce;
var
  k: TAnimCaseClass;
  c: TAnimCase;
begin
  for k in CCases do
  begin
    c := k.Create;
    try
      c.SetMode(tamNever);
      Expect(not c.AtEnd, c, 'there is something to change');
      c.Change;
      Expect(c.AtEnd, c, 'there at once');
      Expect(not c.Running, c, 'and nothing left to do');
    finally
      c.Free;
    end;
  end;
  NobodyFailed;
end;

procedure TAnimationModeControlsTest.TestFollowingASystemWithoutAnimationsIsThereAtOnce;
var
  k: TAnimCaseClass;
  c: TAnimCase;
begin
  TySystemAnimationsHook := @StubSystem;
  GWanted := False;
  for k in CCases do
  begin
    c := k.Create;
    try
      c.SetMode(tamFollowSystem);
      c.Change;
      Expect(c.AtEnd, c, 'there at once');
      Expect(not c.Running, c, 'and nothing left to do');
    finally
      c.Free;
    end;
  end;
  NobodyFailed;
end;

procedure TAnimationModeControlsTest.TestAlwaysAnimatesWhateverTheSystemSays;
var
  k: TAnimCaseClass;
  c: TAnimCase;
begin
  TySystemAnimationsHook := @StubSystem;
  GWanted := False;
  for k in CCases do
  begin
    c := k.Create;
    try
      c.SetMode(tamAlways);
      c.Change;
      Expect(not c.AtEnd, c, 'not there yet');
      Expect(c.Running, c, 'under way');
      c.Frame;
      Expect(not c.AtEnd, c, 'a frame later neither');
      Expect(c.Running, c, 'still under way');
      Settle(c);
      Expect(c.AtEnd, c, 'there in the end');
      Expect(not c.Running, c, 'and done');
    finally
      c.Free;
    end;
  end;
  NobodyFailed;
end;

procedure TAnimationModeControlsTest.TestAControlsOwnSwitchTurnsItsAnimationOff;
var
  k: TAnimCaseClass;
  c: TAnimCase;
  n: Integer;
begin
  n := 0;
  for k in CCases do
  begin
    c := k.Create;
    try
      if not c.HasOwnSwitch then Continue;
      Inc(n);
      c.SetMode(tamAlways);
      c.SetOwnSwitch(False);
      c.Change;
      Expect(c.AtEnd, c, 'there at once');
      Expect(not c.Running, c, 'and nothing left to do');
    finally
      c.Free;
    end;
  end;
  AssertEquals('the controls with a switch of their own', 14, n);
  NobodyFailed;
end;

procedure TAnimationModeControlsTest.TestTurnedOffUnderWayItGoesToTheEnd;
var
  k: TAnimCaseClass;
  c: TAnimCase;
begin
  for k in CCases do
  begin
    c := k.Create;
    try
      c.SetMode(tamAlways);
      c.Change;
      c.Frame;
      Expect(not c.AtEnd, c, 'under way');
      c.SetMode(tamNever);
      c.Frame;
      Expect(c.AtEnd, c, 'the next frame is the last');
      Expect(not c.Running, c, 'and nothing left to do');
    finally
      c.Free;
    end;
  end;
  NobodyFailed;
end;

procedure TAnimationModeControlsTest.TestTheOwnSwitchTurnedOffUnderWayDoesTheSame;
var
  k: TAnimCaseClass;
  c: TAnimCase;
begin
  for k in CCases do
  begin
    c := k.Create;
    try
      if not c.HasOwnSwitch then Continue;
      c.SetMode(tamAlways);
      c.Change;
      c.Frame;
      Expect(not c.AtEnd, c, 'under way');
      c.SetOwnSwitch(False);
      if c.Running then c.Frame;   // the popover does not wait for one
      Expect(c.AtEnd, c, 'the next frame is the last');
      Expect(not c.Running, c, 'and nothing left to do');
    finally
      c.Free;
    end;
  end;
  NobodyFailed;
end;

procedure TAnimationModeControlsTest.TestTheEventsAreTheSame;
var
  k: TAnimCaseClass;
  c: TAnimCase;
  animated: string;
  n: Integer;
begin
  n := 0;
  for k in CCases do
  begin
    c := k.Create;
    try
      c.SetMode(tamAlways);
      c.Change;
      Settle(c);
      Expect(c.AtEnd, c, 'there in the end');
      animated := c.Log.CommaText;
    finally
      c.Free;
    end;
    if animated <> '' then Inc(n);
    c := k.Create;
    try
      c.SetMode(tamNever);
      c.Change;
      Expect(c.Log.CommaText = animated, c, 'the events, ' + c.Log.CommaText + ', not ' + animated);
    finally
      c.Free;
    end;
  end;
  { toggle, progress, track, tabs, thumb, both panels, split view, picture, popover's hide }
  AssertEquals('controls that fired something', 10, n);
  NobodyFailed;
end;

procedure TAnimationModeControlsTest.TestTurnedOnAgainItAnimatesAgain;
var
  c: TProgressCase;
begin
  c := TProgressCase.Create;
  try
    c.SetMode(tamNever);
    c.Change;
    AssertTrue('there at once', c.AtEnd);
    c.SetMode(tamAlways);
    c.P.Position := 100;
    AssertTrue('under way', c.Running);
    AssertTrue('from where it was', SameValue(c.P.DisplayPos, 50, 1e-4));
  finally
    c.Free;
  end;
end;

{ ---- one control ---- }

{ An indeterminate bar that stands still says nothing. }
procedure TAnimationModeSpecialsTest.TestTheMarqueeGoesOn;
var
  c: TProgressCase;
begin
  c := TProgressCase.Create;
  try
    c.SetMode(tamNever);
    c.P.Style := pbstMarquee;
    AssertTrue('it runs', c.P.MarqueeRunning);
    c.P.MarqueeTick(nil);
    AssertTrue('and goes on', c.P.MarqueeRunning);
    c.P.AnimationsEnabled := False;
    AssertFalse('its own switch still stops it', c.P.MarqueeRunning);
  finally
    c.Free;
  end;
end;

type
  TBarOfActivity = class(TTyActivityBar)
  protected
    function IsVisible: Boolean; override;
  end;

  TSpinner = class(TTyActivityIndicator)
  protected
    function IsVisible: Boolean; override;
  end;

  TGears = class(TTyGearActivityIndicator)
  protected
    function IsVisible: Boolean; override;
  end;

function TBarOfActivity.IsVisible: Boolean;
begin
  Result := Visible;
end;

function TSpinner.IsVisible: Boolean;
begin
  Result := Visible;
end;

function TGears.IsVisible: Boolean;
begin
  Result := Visible;
end;

procedure TAnimationModeSpecialsTest.TestTheActivityIndicatorsGoOn;
var
  f: TForm;
  c: TTyStyleController;

  procedure Check(AControl: TTyGraphicControl);
  var
    i: Integer;
    t: TTimer;
  begin
    AControl.Controller := c;
    AControl.Parent := f;
    SetOrdProp(AControl, 'Active', Ord(False));
    SetOrdProp(AControl, 'Active', Ord(True));
    t := nil;
    for i := 0 to AControl.ComponentCount - 1 do
      if AControl.Components[i] is TTimer then t := TTimer(AControl.Components[i]);
    AssertTrue(AControl.ClassName + ' moves', (t <> nil) and t.Enabled);
    t.OnTimer(t);
    AssertTrue(AControl.ClassName + ' goes on', t.Enabled);
  end;

begin
  c := TTyStyleController.Create(nil);
  f := TForm.CreateNew(nil);
  try
    c.AnimationMode := tamNever;
    f.HandleNeeded;
    Check(TBarOfActivity.Create(f));
    Check(TSpinner.Create(f));
    Check(TGears.Create(f));
  finally
    f.Free;
    c.Free;
  end;
end;

procedure TAnimationModeSpecialsTest.TestAControlWithoutAControllerAsksTheDefaultOne;
var
  f: TForm;
  b: TButtonAccess;
begin
  f := TForm.CreateNew(nil);
  try
    b := TButtonAccess.Create(f);
    b.Parent := f;
    b.HandleNeeded;
    TyDefaultController.AnimationMode := tamNever;
    b.MouseEnter;
    AssertEquals('never: hot at once', 1, b.BgAnimProgress, 0);
    TyDefaultController.AnimationMode := tamAlways;
    b.MouseLeave;
    AssertEquals('always: it fades', 1, b.BgAnimProgress, 0);
  finally
    f.Free;
  end;
end;

{ A form's controller answers for all that is on the form. }
procedure TAnimationModeSpecialsTest.TestAControlAsksItsFormsController;
var
  c: TProgressCase;
begin
  c := TProgressCase.Create;
  try
    AssertTrue('the bar has none of its own', c.P.Controller = nil);
    c.FPanel.Controller.AnimationMode := tamNever;
    TyDefaultController.AnimationMode := tamAlways;
    c.Change;
    AssertTrue('there at once', c.AtEnd);
  finally
    c.Free;
  end;
end;

{ The bars inside lists and grids have AnimationsEnabled off, so that their thumb never lags
  what it scrolls. They still fade, and that asks too. }
procedure TAnimationModeSpecialsTest.TestAScrollBarWithoutThumbGlideStillAsksForItsFade;
var
  c: TFadeInCase;
begin
  c := TFadeInCase.Create;
  try
    c.S.AnimationsEnabled := False;
    c.SetMode(tamAlways);
    c.Change;
    c.Frame;
    AssertTrue('it fades in', (c.S.FadeLevel > 0) and (c.S.FadeLevel < 1));
    c.SetMode(tamNever);
    c.Frame;
    AssertEquals('and is there', 1, c.S.FadeLevel, 0);
  finally
    c.Free;
  end;
end;

procedure TAnimationModeSpecialsTest.TestAScrollBarStillWaitsBeforeItGoes;
var
  c: TFadeInCase;
  delay: Integer;
begin
  c := TFadeInCase.Create;
  try
    c.SetMode(tamNever);
    c.Change;
    delay := c.S.EffectiveAutoHideMs;
    AssertTrue('there is a delay', delay > 1);
    c.S.AutoHideTick(delay - 1);
    AssertEquals('all there until it is over', 1, c.S.FadeLevel, 0);
    AssertTrue('the clock runs', c.S.AutoHideClockArmed);
    c.S.AutoHideTick(1);
    AssertEquals('then gone', 0, c.S.FadeLevel, 0);
    c.Frame;
    AssertFalse('and the clock stops', c.S.AutoHideClockArmed);
  finally
    c.Free;
  end;
end;

procedure TAnimationModeSpecialsTest.TestASlideThatDoesNotPlayNeverLeavesItsPlace;
var
  c: TSlideCase;
begin
  c := TSlideCase.Create;
  try
    c.SetMode(tamNever);
    c.Change;
    AssertTrue('shown', c.AtEnd);
    AssertEquals('it was never to the right', 100, c.P.Rightmost);
    AssertEquals('nor to the left', 100, c.P.Leftmost);
  finally
    c.Free;
  end;
  c := TSlideCase.Create;
  try
    c.SetMode(tamAlways);
    c.Change;
    AssertEquals('one that plays comes from the side', 220, c.P.Rightmost);
  finally
    c.Free;
  end;
end;

procedure TAnimationModeSpecialsTest.TestAPlainControlSlidesAsItsThemedParentSays;
var
  c: TSlideCase;
  plain: TPanel;
begin
  c := TSlideCase.Create;
  try
    plain := TPanel.Create(c.FHost);
    plain.Parent := c.FPanel;
    plain.Visible := False;
    plain.SetBounds(100, 50, 120, 60);
    plain.HandleNeeded;
    TyDefaultController.AnimationMode := tamAlways;
    c.SetMode(tamNever);
    TySlideIn(plain, ttSlideLeft);
    AssertEquals('never: in its place', 100, plain.Left);
    c.SetMode(tamAlways);
    TySlideIn(plain, ttSlideLeft);
    AssertEquals('always: on its way', 220, plain.Left);
  finally
    c.Free;
  end;
end;

{ SetCollapsed takes the height for the expanded one unless a height is on its way, and asks the
  timer that: one left running by an animation that was cut short would lose the new height. }
procedure TAnimationModeSpecialsTest.TestAPanelFoldedAtOnceRemembersItsHeight;
var
  c: TExPanelCase;
begin
  c := TExPanelCase.Create;
  try
    c.SetMode(tamAlways);
    c.P.Collapsed := True;
    c.Frame;
    c.SetMode(tamNever);
    c.P.Collapsed := False;
    AssertEquals('open again, as high as before', 180, c.P.Height);
    c.P.Height := 150;
    c.P.Collapsed := True;
    AssertTrue('folded', c.AtEnd);
    c.P.Collapsed := False;
    AssertEquals('the height it was given since', 150, c.P.Height);
  finally
    c.Free;
  end;
end;

{ A control that gets an animation later has to ask as well, and to stop one under way. }
procedure TAnimationModeSpecialsTest.TestEveryUnitWithAnAnimatorAsks;
var
  dir, name, text: string;
  sr: TSearchRec;
  sl: TStringList;
  n: Integer;
begin
  dir := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'source' + PathDelim;
  n := 0;
  sl := TStringList.Create;
  try
    if FindFirst(dir + 'tyControls.*.pas', faAnyFile, sr) = 0 then
    try
      repeat
        name := sr.Name;
        if SameText(name, 'tyControls.Animation.pas') then Continue;   // the kernel itself
        sl.LoadFromFile(dir + name);
        text := StringReplace(sl.Text, ' ', '', [rfReplaceAll]);
        if Pos(':TTyAnimator;', text) = 0 then Continue;   // declares one
        Inc(n);
        AssertTrue(name + ' asks before it animates', Pos('.AnimationsOn', text) > 0);
        AssertTrue(name + ' asks at every step', Pos('.AnimationStepMs(', text) > 0);
      until FindNext(sr) <> 0;
    finally
      SysUtils.FindClose(sr);
    end;
  finally
    sl.Free;
  end;
  AssertEquals('units with an animation', 16, n);
end;

initialization
  GFromTheStart := TySystemAnimationsHook;
  RegisterTests([TAnimationModeQuestionTest, TAnimationModeControlsTest,
    TAnimationModeSpecialsTest]);

end.
