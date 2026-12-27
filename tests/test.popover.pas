unit test.popover;
{$mode objfpc}{$H+}
{$IFDEF LCLCocoa}
{$modeswitch objectivec1}
{$ENDIF}
interface
uses
  Classes, SysUtils, Types, Graphics, Forms, Controls, LCLType, LCLVersion, LMessages, fpcunit,
  testregistry,
  {$IFDEF LCLWin32}
  StdCtrls, ExtCtrls, tyControls.Edit,   // #720: a form with the focus in it, and a Cancel button
  tyControls.ComboBox, tyControls.DateTimePicker, tyControls.Menu,  // #745: what opens a window
  {$ENDIF}
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Controller, tyControls.Popover,
  tyControls.Popup,    // TyPopupWorkArea: the work area ShowAt places in
  test.danglingrefs,   // BeginPoison / EndPoison: freeing a popover mid-animation
  test.adoptwatch;     // #380: the watched content and the form that counts its layout passes

type
  { Pure-rules tests: every function here takes plain integers / enums, so they run with no
    component, no window, no screen and no theme at all. This is the popover's testable
    heart — where it lands, which way it flips, and what its frame holds. }
  TTyPopoverRulesTest = class(TTestCase)
  published
    procedure TestSidePerPlacement;
    procedure TestAlignPerPlacement;
    procedure TestPlacementOfRoundTripsEveryPlacement;
    procedure TestOppositeSideIsItsOwnInverse;
    procedure TestSideIsVertical;
    procedure TestPlaceBelowSitsAtOffsetUnderAnchor;
    procedure TestPlaceCentresOnAnchor;
    procedure TestPlaceStartAndEndAlignTheEdges;
    procedure TestPlaceKeepsPreferredSideWhenItFits;
    procedure TestPlaceFlipsWhenPreferredHasNoRoom;
    procedure TestFlipKeepsTheAlignment;
    procedure TestPlaceKeepsPreferredSideWhenNeitherFits;
    procedure TestPlaceDoesNotClampTheMainAxis;
    procedure TestPlaceClampsCrossAxisIntoWorkArea;
    procedure TestPlaceOnTheRightAndItsFlip;
    procedure TestTipAimsAtAnchorCentre;
    procedure TestTipClampedIntoFrame;
    procedure TestTipLocalIsFrameRelative;
    procedure TestLayoutCarvesTheStripOnTheAnchorSide;
    procedure TestLayoutNoArrowGivesBodyTheWholeFrame;
    procedure TestLayoutArrowBoxStraddlesTheTip;
    procedure TestLayoutClampsTheTipIntoTheFrame;
    procedure TestLayoutTitleTakesTopOfBandContentTheRest;
    procedure TestLayoutNoTitleGivesContentTheWholeBand;
    procedure TestLayoutPaddingEatsBandButNotBody;
    procedure TestLayoutStripEatsWholeFrame;
    procedure TestLayoutZeroSizeEmpty;
    procedure TestFrameSizeRoundTripsVertical;
    procedure TestFrameSizeRoundTripsWithTitle;
    procedure TestFrameSizeRoundTripsHorizontal;
    procedure TestFrameSizeSpendsNoGapWithoutContent;
    procedure TestArrowPointsPerSide;
    procedure TestArrowPointsNoneWithoutArrow;
    procedure TestTipMarginAddsTheCornerInset;
    procedure TestPlaceKeepsTheTipOffTheCorners;
    procedure TestLayoutKeepsTheArrowOffTheCorners;
    procedure TestMoveOffsetComesFromTheFarSide;
    procedure TestFlyoutLiesInsideAlongEachEdge;
    procedure TestFlyoutIsKeptOnTheWorkArea;
    procedure TestFlyoutSlidesOutOfItsEdge;
  end;

  { Headless component behaviour: typeKeys, defaults, theme-driven measurement + placement,
    the content adopt/release contract, the dismissal rules and the paint — all with no
    window on screen (a real Show needs a handle the headless runner has not got; the LOOK
    is a real-machine check). }
  TTyPopoverComponentTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    FPanel: TWinControl;   // the "container the designer filled" this popover hosts
    FHidden: Integer;      // OnHide fire count
    FShown: Integer;       // OnShow fire count
    procedure HandleHide(Sender: TObject);
    procedure HandleShow(Sender: TObject);
    function NewPopover: TTyPopover;   // wired to the test controller + the test panel
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTypeKeys;
    procedure TestDefaults;
    procedure TestMeasureWrapsContentInPaddingAndStrip;
    procedure TestMeasureAddsTitleLineAndGap;
    procedure TestMeasureNoArrowDropsTheStrip;
    procedure TestMeasureHorizontalPutsTheStripOnTheWidth;
    procedure TestMeasureWithoutContentIsChromeOnly;
    procedure TestArrowSizeMetricRetunesTheFrame;
    procedure TestTitleGapMetricGrowsTheFrame;
    procedure TestOffsetMetricMovesTheFrame;
    procedure TestGeometryPlacesBelowTarget;
    procedure TestGeometryFlipsNearTheWorkAreaBottom;
    procedure TestGeometryTipAimsAtTheTarget;
    procedure TestAdoptedContentLandsInTheContentRect;
    procedure TestHideReleasesContentExactlyAsItWas;
    procedure TestReleaseNeverShowsHiddenContentOnItsForm;
    procedure TestReleaseShowsContentOnlyWhereItBelongs;
    procedure TestAdoptLaysTheFormOutOnce;
    procedure TestHideIsIdempotent;
    procedure TestShowWithoutTargetIsInert;
    procedure TestDesignTimeShowIsInert;
    procedure TestFreeingContentTakesThePopoverDown;
    procedure TestHideAfterTheContentsParentIsFreedLeavesItUnparented;
    procedure TestAParentThatIsAlsoTheTargetStaysWatched;
    procedure TestFreeingControllerFallsBackToTheDefault;
    procedure TestTitleInkFallsBackToTheBodyInk;
    procedure TestTitleInkUsesItsOwnTypeKey;
    procedure TestBodyRendersThemeBackground;
    procedure TestArrowCarriesTheBodyFillPastItsEdge;
    {$IFDEF LCLCocoa}
    procedure TestCocoaArrowStripIsTransparent;
    {$ENDIF}
    procedure TestNoBorderRunsAcrossTheArrowBase;
    procedure TestNoArrowLeavesNoStrip;
    procedure TestGradientBodyDrawsNoArrow;
    procedure TestTitleBandFillsItsThemeBackground;
    procedure TestNoThemedBackgroundDrawsNothing;
    procedure TestGeometryKeepsTheTipOnTheStraightRun;
    procedure TestBorderlessInsetIsTheRadiusAlone;
    procedure TestRoundedCornerBesideTheArrowStaysACurve;
    procedure TestArrowSidesCarryTheBorder;
    procedure TestStyleOverrideRestylesOneInstance;
    procedure TestClearingStyleOverrideReturnsToTheTheme;
    procedure TestStyleOverrideRetunesThisPopoversTokens;
    procedure TestStyleOverrideTextReachesTheTitleAndNothingElse;
    procedure TestAnimationDefaults;
    procedure TestShowFadesAndMovesIn;
    procedure TestHideFadesOutThenFiresOnHide;
    procedure TestAnimationsOffIsTheUnanimatedPopover;
    procedure TestNoEffectsOrZeroTimesIsTheUnanimatedPopover;
    procedure TestFadeOnlyAndMoveOnly;
    procedure TestTimesComeFromOptionsThenTheTheme;
    procedure TestShowDuringTheFadeOutTurnsItBack;
    procedure TestShowElsewhereDuringTheFadeOutFinishesItFirst;
    procedure TestAnimationsOffMidFadeFinishesNow;
    procedure TestFreeingMidFadeSendsTheContentHome;
    procedure TestFreeingWhileUpDoesNotStartAFade;
    procedure TestFlyoutDefaults;
    procedure TestFlyoutSpansTheTargetEdge;
    procedure TestFlyoutHasNoArrow;
    procedure TestFlyoutIgnoresPlacementAndOffBringsTheBubbleBack;
    procedure TestFlyoutStretchesTheContentAlongTheEdge;
    procedure TestFlyoutMovesInFromItsEdge;
  end;

  { How a popover goes away: the press on its Target that it lets through and settles once the
    click is over, the reason it reports, and OnHide's count. Headless: where the pointer is,
    which buttons are down and whether the window has the activation are answered by the test
    (TPopAccess), and the window's own OnDeactivate / KeyDown are what the tests call. }
  TTyPopoverDismissTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    FPanel: TWinControl;    // the content
    FButton: TWinControl;   // the popover's Target
    FOther: TWinControl;    // somewhere else on the form
    FPop: TTyPopover;       // a TPopAccess
    FHidden: Integer;       // OnHide fire count
    FReasonInOnHide: TTyPopoverHideReason;   // HideReason as OnHide saw it
    procedure HandleHide(Sender: TObject);
    { The docs' toggle idiom, as the Target's OnClick. }
    procedure ToggleClick(Sender: TObject);
    procedure ShowIt;        // the headless show
    procedure Deactivate;    // the popup window loses the activation
    procedure PressEscape;   // Escape reaches the popup window
    procedure Pump(AMs: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestPressElsewhereDismissesAtOnce;
    procedure TestPressOnTheTargetIsNotAnOutsideClick;
    procedure TestTheTargetsClickClosesItAndItStaysClosed;
    procedure TestAnUntouchedPopoverDismissesWhenTheClickIsOver;
    procedure TestShownAgainByTheTargetItStays;
    procedure TestActiveAgainItStaysAndCanStillBeDismissed;
    procedure TestWithoutATargetEveryDeactivationDismisses;
    procedure TestCloseOnClickOutsideOffNothingDismisses;
    procedure TestHideReasonNamesEachWayOfHiding;
    procedure TestHideReasonIsTheOneThatStartedTheFade;
    procedure TestEscapeDismissesOnlyWhenAllowed;
    procedure TestButtonUpSettlesAfterTheClickNotInsideIt;
    procedure TestButtonUpThenTheToggleHidesOnce;
    procedure TestTicksSettleOnceTheButtonsStayUp;
    procedure TestTheTimerRunsWhileAPressWaits;
    procedure TestShowDuringTheFadeOutTakesTheActivationBack;
    procedure TestFreeingWithAPressWaitingLeavesNothingBehind;
    procedure TestTargetFreedMidPressStillSettles;
    procedure TestPointerIsOnAControlByItsScreenRect;
  end;

  { #720. A popover that opens without taking the focus (ActivateOnPopup off), and one that
    closes when the mouse goes away (CloseOnMouseLeave). Headless, as the dismissal tests are:
    the pointer, the buttons and whether the window has the activation are answered by the test,
    and the messages are announced the way the widgetsets announce them. }
  TTyPopoverPassiveTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    FPanel: TWinControl;    // the content
    FInside: TWinControl;   // a control in it
    FButton: TWinControl;   // the popover's Target
    FOther: TWinControl;    // somewhere else on the form
    FPop: TTyPopover;       // a TPopAccess
    FHidden: Integer;
    FReasonInOnHide: TTyPopoverHideReason;
    procedure HandleHide(Sender: TObject);
    { Up at CAnchor, headless; the pointer at AX, AY. }
    procedure ShowIt(AX, AY: Integer);
    procedure MoveTo(AX, AY: Integer);
    { The pointer stays where it is for AMs milliseconds. }
    procedure Wait(AMs: Integer);
    { What reaches the application's key handlers: AKey, which no control used. }
    function SendKey(AKey: Word; AShift: TShiftState = []): Word;
    procedure CheckLeaving(const AMsg: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestDefaultsAndStreaming;
    procedure TestOnlyAnActivatedShowTakesTheActivation;
    procedure TestTurnedBackFromAFadeItStaysPassive;
    procedure TestLosingAnActivationItNeverHadDoesNotCloseIt;
    procedure TestAPressAnywhereElseClosesIt;
    procedure TestAnActivatedPopoverIsNotClosedByThePressItself;
    procedure TestCloseOnClickOutsideOffAPressElsewhereLeavesIt;
    procedure TestAClickIntoItMakesItAnOrdinaryPopover;
    procedure TestAKeyInItMakesItAnOrdinaryPopover;
    procedure TestFocusedByTheApplicationItBecomesAnOrdinaryPopover;
    procedure TestAPressOnTheTargetIsTheTargets;
    procedure TestAPressOnTheTargetThatDoesNothingClosesItAfterTheClick;
    procedure TestAPressOnTheToolButtonThatDroppedIt;
    procedure TestAnEscapeNobodyUsedClosesIt;
    procedure TestAnEscapeInAnotherFormIsNotIts;
    procedure TestTheLastOneUpTakesTheEscape;
    procedure TestTheWindowsOwnEscapeAsksOnlyForOnesOverIt;
    procedure TestAPressInAnotherOneOpenedFromInside;
    procedure TestShownAgainWithTheUserInItItKeepsTheFocus;
    procedure TestTheApplicationGoingAwayClosesIt;
    procedure TestADialogOfTheSystemClosesIt;
    procedure TestTheTargetFreedClosesIt;
    procedure TestHiddenItListensToNothing;
    procedure TestLeavingTheTargetClosesIt;
    procedure TestLeavingThePopoverClosesIt;
    procedure TestTheGapBetweenThemIsNotOutside;
    procedure TestThePointerThatWasNeverThereDoesNotCloseIt;
    procedure TestBackInTimeItStays;
    procedure TestLeavingWorksForAnActivatedPopover;
    procedure TestLeavingAFlyoutAndAPopoverAtTheSide;
    procedure TestWithTheUserInItLeavingDoesNotCloseIt;
    procedure TestTheApplicationsFocusIsNotTheUser;
    procedure TestWithAMenuOrADialogUpLeavingDoesNotCloseIt;
    procedure TestShownAgainThePointerHasToComeAgain;
    procedure TestLeavingOffAndOnWhileUp;
    procedure TestTheTimerWatchesThePointer;
  end;

{$IFDEF LCLWin32}
const
  CFar720 = -12000;   // off any screen

type
  { Every form these tests make. Counts being deactivated for another window of this process.
    Another process that takes the foreground (a test run alongside) or gives it back is no doing
    of the popover's. }
  TForm720 = class(TForm)
  protected
    procedure WMActivate(var Message: TLMActivate); message LM_ACTIVATE;
  public
    Inactive: Integer;
  end;

  { #720 with real windows, as TPassiveActivation615Test has them: a window that never takes the
    activation, a click that gives it one, and what a popover without it stands at going away.
    All of it off any screen, and nothing here asks for the foreground but the modal dialog: the
    form is made the active window of this thread, which is what is activated and deactivated.
    Another process that takes the foreground meanwhile takes the activation from this one, and
    one that gives it up may hand it to a window of this one that the test did not mean. Such a
    test says nothing, and is run again. Keep it off the parallel runs. }
  TPopoverWindow720Case = class(TTestCase)
  protected
    FForm: TForm;
    FEdit, FFirst, FSecond: TTyEdit;   // on the form; in the content
    FHolder: TWinControl;              // on the form, with the Target in it
    FTarget: TWinControl;
    FPanel: TWinControl;
    FCancel: TButton;
    FPop: TTyPopover;                  // a TPopWindowed
    FDialog: TForm;
    FDialogTime: TTimer;
    FDialogEdit: TTyEdit;
    FInModal: TThreadMethod;
    FStay: Boolean;   // the popover is not hidden as the dialog closes
    FDeactivations: Integer;
    FCancelled: Integer;
    FFailure: string;
    FStranger: HWND;   // a window the LCL does not know
    procedure FormDeactivate(Sender: TObject);
    procedure CancelClick(Sender: TObject);
    procedure MakeActive;
    procedure ShowPassive;
    procedure CheckUntouched(const AMsg: string);
    procedure ClickAt(AControl: TWinControl; AX: Integer = 4);
    { A click on ACombo opens its list; then the next row of a list or a menu that is open. }
    procedure OpenListOf(ACombo: TTyComboBox);
    procedure PickTheNext;
    { A window the LCL does not know becomes the active one; for the LCL, what was opened still
      is. The system activates another window when the active one closes, but only in the program
      the user is in: a test run may be that one, or not, or on a locked desktop. What closes
      after this is not the active window, so the system leaves it to the test who is next. }
    procedure LeaveItToAStranger;
    { For Application.OnException, where one may be raised inside a message: into FFailure, and
      not into a dialog that waits for the user. }
    procedure NoteException(Sender: TObject; E: Exception);
    { Run ATest inside the loop of a modal dialog that has an edit, FDialogEdit, and a Cancel
      button; the Target is on it when ATargetOnIt. }
    procedure RunInModal(ATest: TThreadMethod; ATargetOnIt: Boolean);
    procedure InModal(Data: PtrInt);
    procedure DialogTimeUp(Sender: TObject);
    procedure PressEscape(AControl: TWinControl);
    { Another popover, with a box as its content; both the caller's. }
    function NewInner(out ABox: TWinControl): TTyPopover;
    procedure AppDeactivated(Sender: TObject);
    procedure SetUp; override;
    procedure TearDown; override;
    procedure RunTest; override;
  end;

  TPopoverPassiveWindow720Test = class(TPopoverWindow720Case)
  private
    procedure ClickInModal;
    procedure EscapeInModal;
  published
    procedure TestTheFocusStaysWhereItIs;
    procedure TestWithEffectsAndKeptContentToo;
    procedure TestAClickIntoItGivesTheFocusToWhatWasClicked;
    procedure TestAPressOnItsTargetWaitsForTheClick;
    procedure TestInAModalDialogAClickIntoItActivatesIt;
    procedure TestEscapeClosesItAndLeavesTheCancelButtonAlone;
    procedure TestEscapeInAModalDialogIsTheDialogs;
    procedure TestEscapeClosesTheOneThatCameOverAnOrdinaryOneFirst;
    procedure TestAnotherFormTakingTheActivationClosesIt;
    procedure TestShownBeforeItsFormIsActiveItStays;
    procedure TestItsFormMovedOrResizedClosesIt;
    procedure TestWithNoTargetItIsTheActiveFormsThen;
    procedure TestItsFormMinimisedOrHiddenClosesIt;
    procedure TestItsTargetHiddenClosesIt;
    procedure TestAWindowOpenedFromInsideHoldsItOpen;
    procedure TestAnotherPopoverOverIt;
    procedure TestAnotherPopoverOverOneThatIsComingIn;
    procedure TestAClickIntoOneOverAnOrdinaryOneKeepsBoth;
    procedure TestAWindowTheLCLDoesNotKnowTakesTheActivation;
  end;

  { #745: an ordinary popover, one that takes the focus as it opens, and what is opened from inside
    it: a list, a calendar, a menu, a dialog, another popover. Each is a window that takes the
    activation from it. Off any screen, as above. }
  TPopoverOpened745Test = class(TPopoverWindow720Case)
  private
    FCombo: TTyComboBox;
    FItemClicks: Integer;
    FMenu: TTyPopupMenu;
    FListProc: TWndMethod;
    FGiveTo: HWND;          // who gets the activation as the list is hidden, 0: nobody
    FInner: TTyPopover;     // a TPopWindowed; ShowInner's
    procedure ShowInner(Sender: TObject);
    procedure HideOuter(Sender: TObject);
    procedure ListMessage(var AMessage: TLMessage);
    procedure ShowOrdinary;
    procedure OpenList;
    procedure OpenCalendar(AField: TTyDateTimePicker);
    { The window that has the activation: what was opened. }
    function Opened: TCustomForm;
    function OpenedContent: TWinControl;
    { The popover is up, and what was opened from it has the activation. }
    procedure CheckUnder(const AMsg: string);
    { The popover is up, has the activation, and a click away closes it. }
    procedure CheckOrdinary(const AMsg: string);
    procedure CheckClosed(const AMsg: string);
    procedure ItemClick(Sender: TObject);
    procedure NewMenu;
    procedure ClickRow(AView: TTyMenuView; ARow: Integer);
    procedure ShowDialogNow(Sender: TObject);
    procedure ResizeTheForm(Sender: TObject);
    procedure UseTheDialog;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheListOfAComboBox;
    procedure TestEscapeClosesTheListFirst;
    procedure TestAClickElsewhereClosesBoth;
    procedure TestAClickIntoThePopoverClosesTheList;
    procedure TestTheSystemHandsTheActivationOnToTheForm;
    procedure TestItHasTheActivationAgainWhoeverGotIt;
    procedure TestAPressOnItsTarget;
    procedure TestWithCloseOnClickOutsideOff;
    procedure TestTheCalendarOfADateField;
    procedure TestTheListOfAValueListEditor;
    procedure TestOneThatCameUpWithoutTheFocus;
    procedure TestAMenuAndItsSubmenu;
    procedure TestAMenuOfTheFormIsNotIts;
    procedure TestAnotherPopover;
    procedure TestAnotherPopoverInItsPlace;
    procedure TestAListInAnotherPopover;
    procedure TestAPickShowsAnotherPopover;
    procedure TestThreePopoversOneFromTheOther;
    procedure TestAnotherPopoverIsPreparedMeanwhile;
    procedure TestADialog;
    procedure TestADialogFromAMenu;
    procedure TestAnotherApplication;
    procedure TestItsFormIsResizedByWhatWasPicked;
    procedure TestShownAgainWhileTheListIsOpen;
    procedure TestWithKeptContentAndAnimation;
    procedure TestAWindowThatIsNotItsOwn;
    procedure TestTwoWindowsOpenedFromIt;
    procedure TestADialogOfTheSystemFromTheList;
  end;

{ For the other windows that hold on to what was opened from inside them (#766). }
procedure Activate720(AWnd: HWND);
procedure Pump720(AMs: Integer);
procedure LoseTheUser;
{$ENDIF}

implementation

uses
  {$IFDEF LCLCocoa}
  CocoaAll,
  {$ENDIF}
  {$IFDEF LCLWin32}
  LCLIntf, tyControls.PlatformWS, tyControls.ValueListEditor,
  {$ENDIF}
  Menus,   // ActivePopupMenu
  tyControls.ToolBar;

{ What a widgetset does for every mouse and key message before the control gets it. LCL's
  own call takes the message number up to Lazarus 4.x and the message itself from 5.0. }
procedure AnnounceInput(ASender: TObject; AMsg: Cardinal);
{$IF LCL_FULLVERSION >= 4990000}
var
  m: TLMessage;
begin
  m := Default(TLMessage);
  m.Msg := AMsg;
  Application.NotifyUserInputHandler(ASender, m);
end;
{$ELSE}
begin
  Application.NotifyUserInputHandler(ASender, AMsg);
end;
{$ENDIF}

const
  { The content the component tests wrap, and a work area of round numbers so a frame rect is
    checkable by hand. }
  CContentW = 200;
  CContentH = 100;
  CPanelL   = 20;    // where the panel sits on its own form before we borrow it
  CPanelT   = 30;
  CWorkL = 0;
  CWorkT = 0;
  CWorkR = 1920;
  CWorkB = 1040;

  { The themed body. Flat values, so every expected number below is arithmetic and not a font
    measurement (the headless runner's default font measures nothing like a UI font's). }
  CPadL = 12;
  CPadT = 10;
  CPadR = 12;
  CPadB = 10;
  CBody = 'TyPopover { background: #FFFFFF; color: #111111; border-radius: 6px;'
        + ' padding: 10px 12px; font-size: 12px; }';

  { Every one of the popover's metrics, PINNED. They must be spelled out rather than left to
    the built-in fallbacks: theme :root vars ALWAYS merge under a loaded theme, so a shipped
    theme that retunes any of these would silently move every expected number below. Pinning
    them also makes each test assert the WIRING (a themed metric moves the geometry), which is
    the claim that matters — the fallback constants are only what a theme that sets none gets. }
  CRootFmt = ':root { --popover-arrow-size: %dpx; --popover-offset: %dpx;'
           + ' --popover-title-gap: %dpx; }';

{ The test theme. The defaults reproduce the built-in fallbacks, so the hand-computed geometry
  below reads the same as the shipped defaults; a test that retunes one passes it here. }
function ThemeCss(AArrow: Integer = TyPopoverArrowSize; AOffset: Integer = TyPopoverOffset;
  ATitleGap: Integer = TyPopoverTitleGap; const ABody: string = CBody;
  const AExtra: string = ''): string;
begin
  Result := Format(CRootFmt, [AArrow, AOffset, ATitleGap]) + ABody + AExtra;
end;

type
  { Reaches the protected placement / paint / style seams. BeginShowing is everything a real
    Show does EXCEPT putting the window up, which is precisely the part a headless runner
    cannot do — so the whole placement + adoption rule set is drivable from here. }
  TPopAccess = class(TTyPopover)
  public
    function BeginShowing(const AAnchorScreen, AWorkArea: TRect;
      APPI: Integer): TTyPopoverGeometry;
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; ASide: TTyPopoverSide;
      ATipLocal, APPI: Integer);
    function TitleInk: TTyColor;
    function PopoverStyle: TTyStyleSet;
    function TitleStyle: TTyStyleSet;
    procedure ArmShowAnimation(const AGeometry: TTyPopoverGeometry; APPI: Integer);
    function TurnBackHide(const AAnchorScreen, AWorkArea: TRect; APPI: Integer): Boolean;
    function CanDriveAnimation: Boolean; override;
    function PointerPressedOn(AControl: TControl): Boolean; override;
    function PointerButtonHeld: Boolean; override;
    function WindowActive: Boolean; override;
    procedure ActivateWindow; override;
    procedure ShowPopupWindow; override;
    function PointerPos: TPoint; override;
    procedure SettleTargetPress;
    procedure TargetPressTick;
    procedure WatchTick(AMs: Integer);
    function PressWaiting: Boolean;
    function IsPassive: Boolean;
    function Win: TForm;
  public
    { The headless runner cannot put the window on screen, so it answers "the window is up"
      for the hide animation by this switch. Off (the default) = what a hidden window says. }
    Drive: Boolean;
    { Where the pointer is, for the dismissal tests: on PressOn (nil = on no control), or on
      whatever the popover asks about when PressAnywhere is set. }
    PressOn: TControl;
    PressAnywhere: Boolean;
    Held: Boolean;     // a mouse button is down
    Active: Boolean;   // the popup window has the activation
    Activations: Integer;   // how often a Show gave the window the activation
    Pointer: TPoint;        // #720: where the pointer is
    Shows: Integer;         // how often the window was put up, when NoWindow leaves it out
    NoWindow: Boolean;
  end;

  { The seams' own answers: nothing overridden. }
  TPopDefaults = class(TTyPopover)
  public
    function BeginShowing(const AAnchorScreen, AWorkArea: TRect;
      APPI: Integer): TTyPopoverGeometry;
    function PointerPressedOn(AControl: TControl): Boolean; override;
    function Win: TForm;
  end;

  TFormAccess = class(TForm);

  { The mouse, as LCL hands it to the button. }
  TToolCrack720 = class(TTyToolButton)
  public
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  end;

procedure TToolCrack720.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
end;

procedure TToolCrack720.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
end;

function TPopAccess.BeginShowing(const AAnchorScreen, AWorkArea: TRect;
  APPI: Integer): TTyPopoverGeometry;
begin
  Result := inherited BeginShowing(AAnchorScreen, AWorkArea, APPI);
end;

procedure TPopAccess.RenderTo(ACanvas: TCanvas; const ARect: TRect; ASide: TTyPopoverSide;
  ATipLocal, APPI: Integer);
begin
  inherited RenderTo(ACanvas, ARect, ASide, ATipLocal, APPI);
end;

function TPopAccess.TitleInk: TTyColor;
begin
  Result := inherited TitleInk;
end;

function TPopAccess.PopoverStyle: TTyStyleSet;
begin
  Result := inherited PopoverStyle;
end;

function TPopAccess.TitleStyle: TTyStyleSet;
begin
  Result := inherited TitleStyle;
end;

procedure TPopAccess.ArmShowAnimation(const AGeometry: TTyPopoverGeometry; APPI: Integer);
begin
  inherited ArmShowAnimation(AGeometry, APPI);
end;

function TPopAccess.TurnBackHide(const AAnchorScreen, AWorkArea: TRect; APPI: Integer): Boolean;
begin
  Result := inherited TurnBackHide(AAnchorScreen, AWorkArea, APPI);
end;

function TPopAccess.CanDriveAnimation: Boolean;
begin
  Result := Drive;
end;

function TPopAccess.PointerPressedOn(AControl: TControl): Boolean;
begin
  Result := PressAnywhere or ((AControl <> nil) and (AControl = PressOn));
end;

function TPopAccess.PointerButtonHeld: Boolean;
begin
  Result := Held;
end;

function TPopAccess.WindowActive: Boolean;
begin
  Result := Active;
end;

procedure TPopAccess.ActivateWindow;
begin
  Inc(Activations);   // counted, not done: there is no window to bring to the front
end;

procedure TPopAccess.ShowPopupWindow;
begin
  Inc(Shows);
  if not NoWindow then inherited ShowPopupWindow;
end;

function TPopAccess.PointerPos: TPoint;
begin
  Result := Pointer;
end;

procedure TPopAccess.WatchTick(AMs: Integer);
begin
  inherited WatchTick(AMs);
end;

function TPopAccess.IsPassive: Boolean;
begin
  Result := PopupPassive;
end;

procedure TPopAccess.SettleTargetPress;
begin
  inherited SettleTargetPress;
end;

procedure TPopAccess.TargetPressTick;
begin
  inherited TargetPressTick;
end;

function TPopAccess.PressWaiting: Boolean;
begin
  Result := TargetPressPending;
end;

function TPopAccess.Win: TForm;
begin
  Result := PopupWindow;
end;

function TPopDefaults.BeginShowing(const AAnchorScreen, AWorkArea: TRect;
  APPI: Integer): TTyPopoverGeometry;
begin
  Result := inherited BeginShowing(AAnchorScreen, AWorkArea, APPI);
end;

function TPopDefaults.PointerPressedOn(AControl: TControl): Boolean;
begin
  Result := inherited PointerPressedOn(AControl);
end;

function TPopDefaults.Win: TForm;
begin
  Result := PopupWindow;
end;

{ ============================== TTyPopoverRulesTest ============================== }

procedure TTyPopoverRulesTest.TestSidePerPlacement;
begin
  // The side is the popup's half of a placement: all three top-ish placements are psvTop.
  AssertTrue('top', TyPopoverSide(ppTop) = psvTop);
  AssertTrue('top-left', TyPopoverSide(ppTopLeft) = psvTop);
  AssertTrue('top-right', TyPopoverSide(ppTopRight) = psvTop);
  AssertTrue('bottom', TyPopoverSide(ppBottom) = psvBottom);
  AssertTrue('bottom-left', TyPopoverSide(ppBottomLeft) = psvBottom);
  AssertTrue('bottom-right', TyPopoverSide(ppBottomRight) = psvBottom);
  AssertTrue('left', TyPopoverSide(ppLeft) = psvLeft);
  AssertTrue('left-top', TyPopoverSide(ppLeftTop) = psvLeft);
  AssertTrue('left-bottom', TyPopoverSide(ppLeftBottom) = psvLeft);
  AssertTrue('right', TyPopoverSide(ppRight) = psvRight);
  AssertTrue('right-top', TyPopoverSide(ppRightTop) = psvRight);
  AssertTrue('right-bottom', TyPopoverSide(ppRightBottom) = psvRight);
end;

procedure TTyPopoverRulesTest.TestAlignPerPlacement;
begin
  // The alignment is the other half: the bare side name means centred, and the compound
  // names say which pair of edges line up.
  AssertTrue('top is centred', TyPopoverAlign(ppTop) = palCenter);
  AssertTrue('bottom is centred', TyPopoverAlign(ppBottom) = palCenter);
  AssertTrue('left is centred', TyPopoverAlign(ppLeft) = palCenter);
  AssertTrue('right is centred', TyPopoverAlign(ppRight) = palCenter);
  AssertTrue('top-left starts', TyPopoverAlign(ppTopLeft) = palStart);
  AssertTrue('bottom-left starts', TyPopoverAlign(ppBottomLeft) = palStart);
  AssertTrue('left-top starts', TyPopoverAlign(ppLeftTop) = palStart);
  AssertTrue('right-top starts', TyPopoverAlign(ppRightTop) = palStart);
  AssertTrue('top-right ends', TyPopoverAlign(ppTopRight) = palEnd);
  AssertTrue('bottom-right ends', TyPopoverAlign(ppBottomRight) = palEnd);
  AssertTrue('left-bottom ends', TyPopoverAlign(ppLeftBottom) = palEnd);
  AssertTrue('right-bottom ends', TyPopoverAlign(ppRightBottom) = palEnd);
end;

procedure TTyPopoverRulesTest.TestPlacementOfRoundTripsEveryPlacement;
var
  p: TTyPopoverPlacement;
begin
  // Splitting a placement and re-composing it must give back the SAME placement, for all
  // twelve — this is what a flip relies on to keep the user's alignment.
  for p := Low(TTyPopoverPlacement) to High(TTyPopoverPlacement) do
    AssertTrue('round-trips ' + IntToStr(Ord(p)),
      TyPopoverPlacementOf(TyPopoverSide(p), TyPopoverAlign(p)) = p);
end;

procedure TTyPopoverRulesTest.TestOppositeSideIsItsOwnInverse;
var
  s: TTyPopoverSide;
begin
  AssertTrue('top <-> bottom', TyPopoverOppositeSide(psvTop) = psvBottom);
  AssertTrue('bottom <-> top', TyPopoverOppositeSide(psvBottom) = psvTop);
  AssertTrue('left <-> right', TyPopoverOppositeSide(psvLeft) = psvRight);
  AssertTrue('right <-> left', TyPopoverOppositeSide(psvRight) = psvLeft);
  // Flipping twice is not flipping: a side that flips must be able to flip back.
  for s := Low(TTyPopoverSide) to High(TTyPopoverSide) do
    AssertTrue('double flip is identity',
      TyPopoverOppositeSide(TyPopoverOppositeSide(s)) = s);
end;

procedure TTyPopoverRulesTest.TestSideIsVertical;
begin
  // Above/below stack along Y (so the strip eats height); beside stacks along X.
  AssertTrue('top is vertical', TyPopoverSideIsVertical(psvTop));
  AssertTrue('bottom is vertical', TyPopoverSideIsVertical(psvBottom));
  AssertFalse('left is not', TyPopoverSideIsVertical(psvLeft));
  AssertFalse('right is not', TyPopoverSideIsVertical(psvRight));
end;

procedure TTyPopoverRulesTest.TestPlaceBelowSitsAtOffsetUnderAnchor;
var
  g: TTyPopoverGeometry;
begin
  // Anchor 100..180 x 100..124, frame 224x128, offset 4: the frame's TOP edge sits the
  // offset below the anchor's bottom — the strip inside it then spans down to the tip.
  g := TyPopoverPlace(Rect(100, 100, 180, 124), 224, 128,
    Rect(CWorkL, CWorkT, CWorkR, CWorkB), ppBottom, 4, 8);
  AssertTrue('below the anchor', g.Side = psvBottom);
  AssertEquals('frame top = anchor bottom + offset', 128, g.Frame.Top);
  AssertEquals('frame bottom', 256, g.Frame.Bottom);
  AssertEquals('frame is the size we asked for', 224, g.Frame.Right - g.Frame.Left);
end;

procedure TTyPopoverRulesTest.TestPlaceCentresOnAnchor;
var
  g: TTyPopoverGeometry;
begin
  // Anchor centre 140, frame 224 wide -> left = 140 - 112.
  g := TyPopoverPlace(Rect(100, 100, 180, 124), 224, 128,
    Rect(CWorkL, CWorkT, CWorkR, CWorkB), ppBottom, 4, 8);
  AssertEquals('centred on the anchor', 28, g.Frame.Left);
  AssertEquals('and therefore ends here', 252, g.Frame.Right);
end;

procedure TTyPopoverRulesTest.TestPlaceStartAndEndAlignTheEdges;
var
  g: TTyPopoverGeometry;
begin
  // A 300-wide anchor, so both alignments have room to be told apart from centring.
  g := TyPopoverPlace(Rect(100, 100, 400, 124), 224, 128,
    Rect(CWorkL, CWorkT, CWorkR, CWorkB), ppBottomLeft, 4, 8);
  AssertEquals('left-aligned: shared left edge', 100, g.Frame.Left);
  g := TyPopoverPlace(Rect(100, 100, 400, 124), 224, 128,
    Rect(CWorkL, CWorkT, CWorkR, CWorkB), ppBottomRight, 4, 8);
  AssertEquals('right-aligned: shared right edge', 400, g.Frame.Right);
  g := TyPopoverPlace(Rect(100, 100, 400, 124), 224, 128,
    Rect(CWorkL, CWorkT, CWorkR, CWorkB), ppBottom, 4, 8);
  AssertEquals('centred is neither', 138, g.Frame.Left);
end;

procedure TTyPopoverRulesTest.TestPlaceKeepsPreferredSideWhenItFits;
var
  g: TTyPopoverGeometry;
begin
  g := TyPopoverPlace(Rect(100, 100, 180, 124), 224, 128,
    Rect(CWorkL, CWorkT, CWorkR, CWorkB), ppBottom, 4, 8);
  AssertFalse('room below: no flip', g.Flipped);
  AssertTrue('side is the one asked for', g.Side = psvBottom);
end;

procedure TTyPopoverRulesTest.TestPlaceFlipsWhenPreferredHasNoRoom;
var
  g: TTyPopoverGeometry;
begin
  // 16px of work area under the anchor, but 1000 above it: the popup must go ABOVE rather
  // than off the bottom — the whole point of the flip, and why a popover never covers the
  // thing it belongs to.
  g := TyPopoverPlace(Rect(100, 1000, 180, 1024), 224, 128,
    Rect(CWorkL, CWorkT, CWorkR, CWorkB), ppBottom, 4, 8);
  AssertTrue('flipped', g.Flipped);
  AssertTrue('now above the anchor', g.Side = psvTop);
  AssertEquals('frame bottom = anchor top - offset', 996, g.Frame.Bottom);
  AssertEquals('frame top', 868, g.Frame.Top);
end;

procedure TTyPopoverRulesTest.TestFlipKeepsTheAlignment;
var
  g: TTyPopoverGeometry;
begin
  // A ppBottomLeft with no room below is a ppTopLeft — never a ppTop. The flip changes the
  // SIDE and nothing else; the alignment is the user's and survives it.
  g := TyPopoverPlace(Rect(100, 1000, 400, 1024), 224, 128,
    Rect(CWorkL, CWorkT, CWorkR, CWorkB), ppBottomLeft, 4, 8);
  AssertTrue('flipped to the top', g.Side = psvTop);
  AssertEquals('still left-aligned', 100, g.Frame.Left);
end;

procedure TTyPopoverRulesTest.TestPlaceKeepsPreferredSideWhenNeitherFits;
var
  g: TTyPopoverGeometry;
begin
  // A 200-tall work area cannot hold a 128 frame either side of an anchor in the middle of
  // it. There is no right answer left, so the caller's own request wins rather than a
  // second wrong one.
  g := TyPopoverPlace(Rect(100, 90, 180, 114), 224, 128,
    Rect(0, 0, 1920, 200), ppBottom, 4, 8);
  AssertFalse('no flip: the other side is no better', g.Flipped);
  AssertTrue('kept the requested side', g.Side = psvBottom);
end;

procedure TTyPopoverRulesTest.TestPlaceDoesNotClampTheMainAxis;
var
  g: TTyPopoverGeometry;
begin
  // Deliberate: a popup that slides along its main axis stops reading as belonging to its
  // anchor, and its arrow would point at nothing. The flip is the whole overflow strategy
  // on this axis — when it cannot help, the frame stays glued and overhangs.
  g := TyPopoverPlace(Rect(100, 90, 180, 114), 224, 128,
    Rect(0, 0, 1920, 200), ppBottom, 4, 8);
  AssertEquals('still glued to the anchor edge', 118, g.Frame.Top);
  AssertTrue('and therefore overhangs the work area', g.Frame.Bottom > 200);
end;

procedure TTyPopoverRulesTest.TestPlaceClampsCrossAxisIntoWorkArea;
var
  g: TTyPopoverGeometry;
begin
  // Cross-axis sliding IS right: the popup stays beside its anchor either way.
  // Anchor hard against a 300-wide work area's right edge.
  g := TyPopoverPlace(Rect(280, 100, 300, 124), 224, 128,
    Rect(0, 0, 300, 1040), ppBottom, 4, 8);
  AssertEquals('slid in off the right edge', 76, g.Frame.Left);
  AssertEquals('right edge on the work area', 300, g.Frame.Right);
  // A frame WIDER than the work area hugs the LEFT (reading) edge, not the right.
  g := TyPopoverPlace(Rect(80, 100, 120, 124), 224, 128,
    Rect(0, 0, 200, 1040), ppBottom, 4, 8);
  AssertEquals('oversized frame hugs the left edge', 0, g.Frame.Left);
end;

procedure TTyPopoverRulesTest.TestPlaceOnTheRightAndItsFlip;
var
  g: TTyPopoverGeometry;
begin
  // Beside the anchor: the main axis is X and the strip eats WIDTH, so the fit test is on
  // the frame's width.
  g := TyPopoverPlace(Rect(100, 100, 180, 124), 232, 120,
    Rect(CWorkL, CWorkT, CWorkR, CWorkB), ppRight, 4, 8);
  AssertTrue('to the right', g.Side = psvRight);
  AssertEquals('frame left = anchor right + offset', 184, g.Frame.Left);
  AssertEquals('cross-axis centred on the anchor', 52, g.Frame.Top);
  // No room to the right, plenty to the left -> flip.
  g := TyPopoverPlace(Rect(250, 100, 280, 124), 232, 120,
    Rect(0, 0, 300, 1040), ppRight, 4, 8);
  AssertTrue('flipped', g.Flipped);
  AssertTrue('now to the left', g.Side = psvLeft);
  AssertEquals('frame right = anchor left - offset', 246, g.Frame.Right);
end;

procedure TTyPopoverRulesTest.TestTipAimsAtAnchorCentre;
var
  g: TTyPopoverGeometry;
begin
  g := TyPopoverPlace(Rect(100, 100, 180, 124), 224, 128,
    Rect(CWorkL, CWorkT, CWorkR, CWorkB), ppBottom, 4, 8);
  AssertEquals('tip on the anchor centre', 140, g.TipX);
  AssertEquals('tip on the frame near edge', 128, g.TipY);
  // Beside: the tip is on the frame's LEFT edge, aimed at the anchor's vertical centre.
  g := TyPopoverPlace(Rect(100, 100, 180, 124), 232, 120,
    Rect(CWorkL, CWorkT, CWorkR, CWorkB), ppRight, 4, 8);
  AssertEquals('tip on the frame left edge', 184, g.TipX);
  AssertEquals('tip on the anchor centre', 112, g.TipY);
end;

procedure TTyPopoverRulesTest.TestTipClampedIntoFrame;
var
  g: TTyPopoverGeometry;
begin
  // The frame had to slide right off the anchor's centre (work area 200 wide, anchor at its
  // far left): the tip is clamped so the triangle's base still lands ON the frame, an
  // arrow-size in from its corner. It no longer points at the anchor's middle — a well-formed
  // arrow beats a correct one that spills outside the window.
  g := TyPopoverPlace(Rect(0, 100, 16, 124), 224, 128,
    Rect(0, 0, 200, 1040), ppBottom, 4, 8);
  AssertEquals('frame hugs the work area left', 0, g.Frame.Left);
  AssertEquals('tip clamped an arrow-size in', 8, g.TipX);
end;

procedure TTyPopoverRulesTest.TestTipLocalIsFrameRelative;
var
  g: TTyPopoverGeometry;
begin
  // The one number that crosses from screen space into frame space.
  g := TyPopoverPlace(Rect(100, 100, 180, 124), 224, 128,
    Rect(CWorkL, CWorkT, CWorkR, CWorkB), ppBottom, 4, 8);
  AssertEquals('tipX - frame.Left', 112, TyPopoverTipLocal(g));
  g := TyPopoverPlace(Rect(100, 100, 180, 124), 232, 120,
    Rect(CWorkL, CWorkT, CWorkR, CWorkB), ppRight, 4, 8);
  AssertEquals('beside: tipY - frame.Top', 60, TyPopoverTipLocal(g));
end;

procedure TTyPopoverRulesTest.TestLayoutCarvesTheStripOnTheAnchorSide;
var
  L: TTyPopoverLayout;
begin
  // Below the anchor -> the arrow hangs off the popup's TOP edge, so the strip is carved
  // from the top and the body is everything under it.
  L := TyPopoverLayout(224, 128, psvBottom, 112, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('body starts below the strip', 8, L.BodyRect.Top);
  AssertEquals('body ends at the frame', 128, L.BodyRect.Bottom);
  // Above the anchor -> the strip is at the BOTTOM.
  L := TyPopoverLayout(224, 128, psvTop, 112, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('body starts at the frame', 0, L.BodyRect.Top);
  AssertEquals('body ends above the strip', 120, L.BodyRect.Bottom);
  // Right of the anchor -> the strip is on the popup's LEFT.
  L := TyPopoverLayout(232, 120, psvRight, 60, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('body starts right of the strip', 8, L.BodyRect.Left);
  // Left of the anchor -> the strip is on the popup's RIGHT.
  L := TyPopoverLayout(232, 120, psvLeft, 60, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('body ends before the strip', 224, L.BodyRect.Right);
end;

procedure TTyPopoverRulesTest.TestLayoutNoArrowGivesBodyTheWholeFrame;
var
  L: TTyPopoverLayout;
begin
  L := TyPopoverLayout(224, 128, psvBottom, 112, False, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('no strip carved', 0, L.BodyRect.Top);
  AssertEquals('body is the frame', 128, L.BodyRect.Bottom);
  AssertEquals('and there is no arrow', 0, L.ArrowRect.Right - L.ArrowRect.Left);
end;

procedure TTyPopoverRulesTest.TestLayoutArrowBoxStraddlesTheTip;
var
  L: TTyPopoverLayout;
begin
  // The box is the tip plus/minus a half-base, and it is exactly the strip deep.
  L := TyPopoverLayout(224, 128, psvBottom, 112, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('box left', 104, L.ArrowRect.Left);
  AssertEquals('box right', 120, L.ArrowRect.Right);
  AssertEquals('box top', 0, L.ArrowRect.Top);
  AssertEquals('box is the strip deep', 8, L.ArrowRect.Bottom);
  AssertEquals('apex X', 112, L.ArrowTip.X);
  AssertEquals('apex on the frame edge', 0, L.ArrowTip.Y);
end;

procedure TTyPopoverRulesTest.TestLayoutClampsTheTipIntoTheFrame;
var
  L: TTyPopoverLayout;
begin
  // A tip nearer the corner than a half-base would put the triangle's base off the frame.
  L := TyPopoverLayout(224, 128, psvBottom, 2, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('tip pushed in to an arrow-size', 8, L.ArrowTip.X);
  AssertEquals('box now starts at the frame edge', 0, L.ArrowRect.Left);
  L := TyPopoverLayout(224, 128, psvBottom, 300, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('and pulled in from the far edge', 216, L.ArrowTip.X);
  AssertEquals('box ends at the frame edge', 224, L.ArrowRect.Right);
end;

procedure TTyPopoverRulesTest.TestLayoutTitleTakesTopOfBandContentTheRest;
var
  L: TTyPopoverLayout;
begin
  // Frame 224 x 150 = strip 8 + pad 10 + title 16 + gap 6 + content 100 + pad 10.
  L := TyPopoverLayout(224, 150, psvBottom, 112, True, True, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('title starts at the padded band', 12, L.TitleRect.Left);
  AssertEquals('title top = strip + top padding', 18, L.TitleRect.Top);
  AssertEquals('title is one line tall', 34, L.TitleRect.Bottom);
  AssertEquals('content starts a gap under it', 40, L.ContentRect.Top);
  AssertEquals('content ends at the bottom padding', 140, L.ContentRect.Bottom);
  AssertEquals('content spans the padded band', 200, L.ContentRect.Right - L.ContentRect.Left);
end;

procedure TTyPopoverRulesTest.TestLayoutNoTitleGivesContentTheWholeBand;
var
  L: TTyPopoverLayout;
begin
  L := TyPopoverLayout(224, 128, psvBottom, 112, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('no title band', 0, L.TitleRect.Bottom - L.TitleRect.Top);
  AssertEquals('content takes the band top', 18, L.ContentRect.Top);
  AssertEquals('and its whole height', 100, L.ContentRect.Bottom - L.ContentRect.Top);
end;

procedure TTyPopoverRulesTest.TestLayoutPaddingEatsBandButNotBody;
var
  L: TTyPopoverLayout;
begin
  // 20 wide, padded 12 each side: nothing is left to lay out INSIDE the body — but the body
  // itself is still there and still draws. Empty means "nothing here", never "inverted".
  L := TyPopoverLayout(20, 128, psvBottom, 10, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertTrue('the body survives', L.BodyRect.Right > L.BodyRect.Left);
  AssertEquals('but no content fits', 0, L.ContentRect.Right - L.ContentRect.Left);
  AssertEquals('nor a title', 0, L.TitleRect.Right - L.TitleRect.Left);
end;

procedure TTyPopoverRulesTest.TestLayoutStripEatsWholeFrame;
var
  L: TTyPopoverLayout;
begin
  // A frame shorter than its own arrow strip: there is no popup here at all.
  L := TyPopoverLayout(224, 6, psvBottom, 112, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('no body', 0, L.BodyRect.Bottom - L.BodyRect.Top);
  AssertEquals('no arrow', 0, L.ArrowRect.Right - L.ArrowRect.Left);
  AssertEquals('no content', 0, L.ContentRect.Right - L.ContentRect.Left);
end;

procedure TTyPopoverRulesTest.TestLayoutZeroSizeEmpty;
var
  L: TTyPopoverLayout;
begin
  L := TyPopoverLayout(0, 128, psvBottom, 112, True, True, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('zero width: no body', 0, L.BodyRect.Right - L.BodyRect.Left);
  AssertEquals('zero width: no content', 0, L.ContentRect.Right - L.ContentRect.Left);
  L := TyPopoverLayout(224, 0, psvBottom, 112, True, True, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('zero height: no body', 0, L.BodyRect.Bottom - L.BodyRect.Top);
  AssertEquals('zero height: no content', 0, L.ContentRect.Bottom - L.ContentRect.Top);
end;

procedure TTyPopoverRulesTest.TestFrameSizeRoundTripsVertical;
var
  sz: TSize;
  L: TTyPopoverLayout;
begin
  // The contract: a frame of TyPopoverFrameSize(w, h) holds exactly w x h of content.
  sz := TyPopoverFrameSize(200, 100, psvBottom, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('pad + content + pad', 224, sz.cx);
  AssertEquals('strip + pad + content + pad', 128, sz.cy);
  L := TyPopoverLayout(sz.cx, sz.cy, psvBottom, 112, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('content fits exactly (w)', 200, L.ContentRect.Right - L.ContentRect.Left);
  AssertEquals('content fits exactly (h)', 100, L.ContentRect.Bottom - L.ContentRect.Top);
end;

procedure TTyPopoverRulesTest.TestFrameSizeRoundTripsWithTitle;
var
  sz: TSize;
  L: TTyPopoverLayout;
begin
  sz := TyPopoverFrameSize(200, 100, psvBottom, True, True, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('width is not a function of the title', 224, sz.cx);
  AssertEquals('grew by the title line and its gap', 150, sz.cy);
  L := TyPopoverLayout(sz.cx, sz.cy, psvBottom, 112, True, True, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('content still fits exactly', 100, L.ContentRect.Bottom - L.ContentRect.Top);
  AssertEquals('and the title got its whole line', 16, L.TitleRect.Bottom - L.TitleRect.Top);
end;

procedure TTyPopoverRulesTest.TestFrameSizeRoundTripsHorizontal;
var
  sz: TSize;
  L: TTyPopoverLayout;
begin
  // Beside the anchor the strip is spent on the WIDTH, not the height.
  sz := TyPopoverFrameSize(200, 100, psvRight, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('strip + pad + content + pad', 232, sz.cx);
  AssertEquals('height carries no strip', 120, sz.cy);
  L := TyPopoverLayout(sz.cx, sz.cy, psvRight, 60, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('content fits exactly (w)', 200, L.ContentRect.Right - L.ContentRect.Left);
  AssertEquals('content fits exactly (h)', 100, L.ContentRect.Bottom - L.ContentRect.Top);
  // And with the arrow off, the strip is not spent at all.
  sz := TyPopoverFrameSize(200, 100, psvRight, False, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('no arrow: no strip', 224, sz.cx);
end;

procedure TTyPopoverRulesTest.TestFrameSizeSpendsNoGapWithoutContent;
var
  sz: TSize;
begin
  // The gap exists only BETWEEN the title and the content: with nothing under it, a titled
  // popup must not carry a gap to nowhere. (Mirrors what TyPopoverLayout does.)
  sz := TyPopoverFrameSize(200, 0, psvBottom, True, True, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('strip + pad + title + pad, no gap', 44, sz.cy);
  // Nor does an untitled one carry a title line.
  sz := TyPopoverFrameSize(200, 0, psvBottom, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('strip + pad + pad', 28, sz.cy);
end;

procedure TTyPopoverRulesTest.TestArrowPointsPerSide;
var
  L: TTyPopoverLayout;
  tip, b1, b2: TPoint;
begin
  // The two base corners are on the strip's INNER edge — the one that meets the body — so
  // the triangle's two slanted sides run from there out to the apex.
  L := TyPopoverLayout(224, 128, psvBottom, 112, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertTrue('has an arrow', TyPopoverArrowPoints(L, psvBottom, tip, b1, b2));
  AssertEquals('apex on the top edge', 0, tip.Y);
  AssertEquals('base is on the body edge', 8, b1.Y);
  AssertEquals('base spans the box (left)', 104, b1.X);
  AssertEquals('base spans the box (right)', 120, b2.X);

  L := TyPopoverLayout(224, 128, psvTop, 112, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertTrue('has an arrow', TyPopoverArrowPoints(L, psvTop, tip, b1, b2));
  AssertEquals('apex on the bottom edge', 128, tip.Y);
  AssertEquals('base is on the body edge', 120, b1.Y);

  L := TyPopoverLayout(232, 120, psvRight, 60, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertTrue('has an arrow', TyPopoverArrowPoints(L, psvRight, tip, b1, b2));
  AssertEquals('apex on the left edge', 0, tip.X);
  AssertEquals('base is on the body edge', 8, b1.X);
  AssertEquals('base spans the box (top)', 52, b1.Y);
  AssertEquals('base spans the box (bottom)', 68, b2.Y);

  L := TyPopoverLayout(232, 120, psvLeft, 60, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertTrue('has an arrow', TyPopoverArrowPoints(L, psvLeft, tip, b1, b2));
  AssertEquals('apex on the right edge', 232, tip.X);
  AssertEquals('base is on the body edge', 224, b1.X);
end;

procedure TTyPopoverRulesTest.TestArrowPointsNoneWithoutArrow;
var
  L: TTyPopoverLayout;
  tip, b1, b2: TPoint;
begin
  L := TyPopoverLayout(224, 128, psvBottom, 112, False, False, 12, 10, 12, 10, 16, 6, 8);
  AssertFalse('no arrow, no points', TyPopoverArrowPoints(L, psvBottom, tip, b1, b2));
  // And nothing to draw when the strip could not be carved at all.
  L := TyPopoverLayout(224, 6, psvBottom, 112, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertFalse('degenerate frame, no points', TyPopoverArrowPoints(L, psvBottom, tip, b1, b2));
end;

procedure TTyPopoverRulesTest.TestTipMarginAddsTheCornerInset;
begin
  // The base stays a half-base PLUS the corner's curve in from each end of the edge...
  AssertEquals('half-base + corner', 14, TyPopoverTipMargin(224, 8, 6));
  AssertEquals('no corner: the old rule', 8, TyPopoverTipMargin(224, 8, 0));
  // ...unless the edge cannot hold both margins: then the old rule is all that is left.
  AssertEquals('too short for both margins', 8, TyPopoverTipMargin(27, 8, 6));
  AssertEquals('exactly long enough', 14, TyPopoverTipMargin(28, 8, 6));
end;

procedure TTyPopoverRulesTest.TestPlaceKeepsTheTipOffTheCorners;
var
  g: TTyPopoverGeometry;
begin
  // TestTipClampedIntoFrame's frame, but with a 6px corner: the tip slides in past the curve
  // as well as the half-base, at both ends of the edge.
  g := TyPopoverPlace(Rect(0, 100, 16, 124), 224, 128,
    Rect(0, 0, 200, 1040), ppBottom, 4, 8, 6);
  AssertEquals('frame hugs the work area left', 0, g.Frame.Left);
  AssertEquals('tip clamped past the corner', 14, g.TipX);
  g := TyPopoverPlace(Rect(1900, 100, 1920, 124), 224, 128,
    Rect(0, 0, 1920, 1040), ppBottom, 4, 8, 6);
  AssertEquals('and at the far end', g.Frame.Right - 14, g.TipX);
  // The horizontal axis follows the same rule.
  g := TyPopoverPlace(Rect(100, 0, 180, 10), 224, 128,
    Rect(0, 0, 1920, 1040), ppRight, 4, 8, 6);
  AssertEquals('beside: tip clamped past the corner', g.Frame.Top + 14, g.TipY);
end;

procedure TTyPopoverRulesTest.TestLayoutKeepsTheArrowOffTheCorners;
var
  L: TTyPopoverLayout;
begin
  // A tip asked for at the very corner: the wedge's base starts after the 6px curve.
  L := TyPopoverLayout(224, 128, psvBottom, 0, True, False, 12, 10, 12, 10, 16, 6, 8, 6);
  AssertEquals('apex past the corner', 14, L.ArrowTip.X);
  AssertEquals('base starts where the straight run does', 6, L.ArrowRect.Left);
  L := TyPopoverLayout(224, 128, psvBottom, 224, True, False, 12, 10, 12, 10, 16, 6, 8, 6);
  AssertEquals('base ends where the straight run does', 224 - 6, L.ArrowRect.Right);
  // No inset: exactly the old clamp.
  L := TyPopoverLayout(224, 128, psvBottom, 0, True, False, 12, 10, 12, 10, 16, 6, 8);
  AssertEquals('old rule without an inset', 8, L.ArrowTip.X);
end;

procedure TTyPopoverRulesTest.TestMoveOffsetComesFromTheFarSide;
var
  dx, dy: Integer;
begin
  // The popup travels TOWARDS its anchor: it starts on the side away from it.
  TyPopoverMoveOffset(psvBottom, 8, dx, dy);
  AssertTrue('below: starts lower', (dx = 0) and (dy = 8));
  TyPopoverMoveOffset(psvTop, 8, dx, dy);
  AssertTrue('above: starts higher', (dx = 0) and (dy = -8));
  TyPopoverMoveOffset(psvRight, 8, dx, dy);
  AssertTrue('right: starts further right', (dx = 8) and (dy = 0));
  TyPopoverMoveOffset(psvLeft, 8, dx, dy);
  AssertTrue('left: starts further left', (dx = -8) and (dy = 0));
  TyPopoverMoveOffset(psvBottom, -3, dx, dy);
  AssertTrue('a negative distance is none', (dx = 0) and (dy = 0));
end;

procedure TTyPopoverRulesTest.TestFlyoutLiesInsideAlongEachEdge;
var
  T, W, R: TRect;
begin
  // Target 100..500 x 100..400 on a big work area; a 60 px thick panel inside each edge,
  // spanning that edge's whole length.
  T := Rect(100, 100, 500, 400);
  W := Rect(0, 0, 1920, 1040);
  R := TyFlyoutPlace(T, 60, fpaTop, W);
  AssertTrue('top: along the top edge, inside', EqualRect(Rect(100, 100, 500, 160), R));
  R := TyFlyoutPlace(T, 60, fpaBottom, W);
  AssertTrue('bottom: along the bottom edge, inside', EqualRect(Rect(100, 340, 500, 400), R));
  R := TyFlyoutPlace(T, 60, fpaLeft, W);
  AssertTrue('left: along the left edge, inside', EqualRect(Rect(100, 100, 160, 400), R));
  R := TyFlyoutPlace(T, 60, fpaRight, W);
  AssertTrue('right: along the right edge, inside', EqualRect(Rect(440, 100, 500, 400), R));
  AssertTrue('the side it reports: below the top edge', TyFlyoutSide(fpaTop) = psvBottom);
  AssertTrue('above the bottom edge', TyFlyoutSide(fpaBottom) = psvTop);
  AssertTrue('right of the left edge', TyFlyoutSide(fpaLeft) = psvRight);
  AssertTrue('left of the right edge', TyFlyoutSide(fpaRight) = psvLeft);
end;

procedure TTyPopoverRulesTest.TestFlyoutIsKeptOnTheWorkArea;
var
  R: TRect;
begin
  // A target hanging off the work area's right/bottom: the panel slides back on, whole; it is
  // pinned to its edge, so it never flips to another one.
  R := TyFlyoutPlace(Rect(1800, 1000, 2000, 1100), 60, fpaTop, Rect(0, 0, 1920, 1040));
  AssertTrue('slid left and up onto the work area', EqualRect(Rect(1720, 980, 1920, 1040), R));
  // Longer than the work area: it hugs the reading (left) edge.
  R := TyFlyoutPlace(Rect(-100, 10, 2100, 300), 60, fpaTop, Rect(0, 0, 1920, 1040));
  AssertEquals('wider than the work area: hugs the left', 0, R.Left);
  AssertEquals('keeps its length', 2200, R.Right - R.Left);
end;

procedure TTyPopoverRulesTest.TestFlyoutSlidesOutOfItsEdge;
var
  dx, dy: Integer;
begin
  TyFlyoutMoveOffset(fpaTop, 8, dx, dy);
  AssertTrue('top: starts higher, slides down', (dx = 0) and (dy = -8));
  TyFlyoutMoveOffset(fpaBottom, 8, dx, dy);
  AssertTrue('bottom: starts lower, slides up', (dx = 0) and (dy = 8));
  TyFlyoutMoveOffset(fpaLeft, 8, dx, dy);
  AssertTrue('left: starts further left', (dx = -8) and (dy = 0));
  TyFlyoutMoveOffset(fpaRight, 8, dx, dy);
  AssertTrue('right: starts further right', (dx = 8) and (dy = 0));
end;

{ ============================ TTyPopoverComponentTest ============================ }

procedure TTyPopoverComponentTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FForm := TForm.CreateNew(nil);
  // The container a designer would have filled with buttons and left hidden on the form.
  FPanel := TWinControl.Create(FForm);
  FPanel.Parent := FForm;
  FPanel.SetBounds(CPanelL, CPanelT, CContentW, CContentH);
  FPanel.Visible := False;
  FHidden := 0;
  FShown := 0;
end;

procedure TTyPopoverComponentTest.TearDown;
begin
  FForm.Free;   // takes the panel with it
  FCtl.Free;
end;

procedure TTyPopoverComponentTest.HandleHide(Sender: TObject);
begin
  Inc(FHidden);
end;

procedure TTyPopoverComponentTest.HandleShow(Sender: TObject);
begin
  Inc(FShown);
end;

function TTyPopoverComponentTest.NewPopover: TTyPopover;
begin
  Result := TPopAccess.Create(nil);
  Result.Controller := FCtl;
  Result.Content := FPanel;
end;

procedure TTyPopoverComponentTest.TestTypeKeys;
begin
  AssertEquals('TyPopover', TTyPopover.StyleTypeKey);
  AssertEquals('TyPopoverTitle', TTyPopover.TitleStyleTypeKey);
end;

procedure TTyPopoverComponentTest.TestDefaults;
var
  P: TTyPopover;
begin
  P := TTyPopover.Create(nil);
  try
    AssertTrue('drops below its target by default', P.Placement = ppBottom);
    AssertTrue('arrow on by default', P.ShowArrow);
    AssertTrue('a flyout dismisses on a click away', P.CloseOnClickOutside);
    AssertTrue('and on Escape', P.CloseOnEscape);
    AssertEquals('no title', '', P.Title);
    AssertNull('no target', P.Target);
    AssertNull('no content', P.Content);
    AssertFalse('not showing', P.Showing);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestMeasureWrapsContentInPaddingAndStrip;
var
  P: TTyPopover;
  sz: TSize;
begin
  FCtl.LoadThemeCss(ThemeCss);
  P := NewPopover;
  try
    sz := P.MeasureFrameAtPPI(96);
    AssertEquals('themed padding both sides of the content',
      CPadL + CContentW + CPadR, sz.cx);
    AssertEquals('themed arrow strip + padding + the content',
      TyPopoverArrowSize + CPadT + CContentH + CPadB, sz.cy);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestMeasureAddsTitleLineAndGap;
var
  P: TPopAccess;
  plain, titled: TSize;
begin
  // The title's line is measured in the THEME's font, so it cannot be a literal here — but
  // the DIFFERENCE a title makes must be exactly that line plus the themed gap.
  FCtl.LoadThemeCss(ThemeCss);
  P := TPopAccess(NewPopover);
  try
    plain := P.MeasureFrameAtPPI(96);
    P.Title := 'Confirm';
    titled := P.MeasureFrameAtPPI(96);
    AssertEquals('grew by one measured line + the themed gap',
      plain.cy + P.TitleHeightAt(96) + TyPopoverTitleGap, titled.cy);
    AssertEquals('the width is not a function of the title', plain.cx, titled.cx);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestMeasureNoArrowDropsTheStrip;
var
  P: TTyPopover;
  sz: TSize;
begin
  FCtl.LoadThemeCss(ThemeCss);
  P := NewPopover;
  try
    P.ShowArrow := False;
    sz := P.MeasureFrameAtPPI(96);
    AssertEquals('no strip in the height', CPadT + CContentH + CPadB, sz.cy);
    AssertEquals('width untouched', CPadL + CContentW + CPadR, sz.cx);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestMeasureHorizontalPutsTheStripOnTheWidth;
var
  P: TTyPopover;
  sz: TSize;
begin
  FCtl.LoadThemeCss(ThemeCss);
  P := NewPopover;
  try
    P.Placement := ppRight;
    sz := P.MeasureFrameAtPPI(96);
    AssertEquals('the strip is spent on the width',
      TyPopoverArrowSize + CPadL + CContentW + CPadR, sz.cx);
    AssertEquals('and not on the height', CPadT + CContentH + CPadB, sz.cy);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestMeasureWithoutContentIsChromeOnly;
var
  P: TTyPopover;
  sz: TSize;
begin
  // A contentless popover is legal (if pointless) — never a crash, and never a guessed size.
  FCtl.LoadThemeCss(ThemeCss);
  P := NewPopover;
  try
    P.Content := nil;
    sz := P.MeasureFrameAtPPI(96);
    AssertEquals('just the padding', CPadL + CPadR, sz.cx);
    AssertEquals('just the strip and the padding', TyPopoverArrowSize + CPadT + CPadB, sz.cy);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestArrowSizeMetricRetunesTheFrame;
var
  P: TTyPopover;
  sz: TSize;
begin
  // --popover-arrow-size is a skin-tunable metric: a theme that sets it moves the frame,
  // proving the strip is not baked into the control.
  FCtl.LoadThemeCss(ThemeCss(14));
  P := NewPopover;
  try
    sz := P.MeasureFrameAtPPI(96);
    AssertEquals('the themed strip, not the built-in one',
      14 + CPadT + CContentH + CPadB, sz.cy);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestTitleGapMetricGrowsTheFrame;
var
  P: TPopAccess;
  tight, loose: Integer;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, 6));
  P := TPopAccess(NewPopover);
  try
    P.Title := 'Confirm';
    tight := P.MeasureFrameAtPPI(96).cy;
  finally
    P.Free;
  end;
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, 20));
  P := TPopAccess(NewPopover);
  try
    P.Title := 'Confirm';
    loose := P.MeasureFrameAtPPI(96).cy;
    AssertEquals('exactly the extra themed gap', tight + 14, loose);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestOffsetMetricMovesTheFrame;
var
  P: TTyPopover;
  g: TTyPopoverGeometry;
begin
  // --popover-offset is the gap between the anchor and the frame: a theme that widens it
  // pushes the whole popup away, hit-test/paint and all.
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, 20));
  P := NewPopover;
  try
    g := P.GeometryIn(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertEquals('anchor bottom + the themed offset', 144, g.Frame.Top);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestGeometryPlacesBelowTarget;
var
  P: TTyPopover;
  g: TTyPopoverGeometry;
begin
  FCtl.LoadThemeCss(ThemeCss);
  P := NewPopover;
  try
    g := P.GeometryIn(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertTrue('below', g.Side = psvBottom);
    AssertFalse('room to spare: no flip', g.Flipped);
    AssertEquals('anchor bottom + offset', 124 + TyPopoverOffset, g.Frame.Top);
    AssertEquals('the measured frame width',
      CPadL + CContentW + CPadR, g.Frame.Right - g.Frame.Left);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestGeometryFlipsNearTheWorkAreaBottom;
var
  P: TTyPopover;
  g: TTyPopoverGeometry;
begin
  // The whole reason the placement is a PREFERENCE: a target near the bottom gets its
  // popover above it rather than off the screen.
  FCtl.LoadThemeCss(ThemeCss);
  P := NewPopover;
  try
    g := P.GeometryIn(Rect(100, 1000, 180, 1024), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertTrue('flipped', g.Flipped);
    AssertTrue('above the target', g.Side = psvTop);
    AssertEquals('frame bottom = target top - offset', 1000 - TyPopoverOffset, g.Frame.Bottom);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestGeometryTipAimsAtTheTarget;
var
  P: TTyPopover;
  g: TTyPopoverGeometry;
begin
  FCtl.LoadThemeCss(ThemeCss);
  P := NewPopover;
  try
    g := P.GeometryIn(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertEquals('tip on the target centre', 140, g.TipX);
    AssertEquals('tip on the frame edge nearest the target', g.Frame.Top, g.TipY);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestAdoptedContentLandsInTheContentRect;
var
  P: TPopAccess;
begin
  // The point of the whole component: the app's own container, with its own live controls in
  // it, ends up INSIDE the popup at the frame's content rect — and at its designed size,
  // because the frame was measured from it (the round-trip is what stops it drifting).
  FCtl.LoadThemeCss(ThemeCss);
  P := TPopAccess(NewPopover);
  try
    P.BeginShowing(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertTrue('the popover is up', P.Showing);
    AssertTrue('the container left its own form', FPanel.Parent <> FForm);
    AssertTrue('it is visible in the popup', FPanel.Visible);
    AssertEquals('placed at the band left', CPadL, FPanel.Left);
    AssertEquals('placed under the strip + top padding',
      TyPopoverArrowSize + CPadT, FPanel.Top);
    AssertEquals('at its designed width', CContentW, FPanel.Width);
    AssertEquals('at its designed height', CContentH, FPanel.Height);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestHideReleasesContentExactlyAsItWas;
var
  P: TPopAccess;
begin
  // We only BORROW the container: its parent, bounds and visibility all come back, so the
  // form the designer built is exactly as it was between two Shows.
  FCtl.LoadThemeCss(ThemeCss);
  P := TPopAccess(NewPopover);
  try
    P.BeginShowing(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    P.Hide;
    AssertFalse('down', P.Showing);
    AssertSame('back on its own form', FForm, FPanel.Parent);
    AssertEquals('original left', CPanelL, FPanel.Left);
    AssertEquals('original top', CPanelT, FPanel.Top);
    AssertEquals('original width', CContentW, FPanel.Width);
    AssertEquals('original height', CContentH, FPanel.Height);
    AssertFalse('and hidden again, as it was', FPanel.Visible);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestReleaseNeverShowsHiddenContentOnItsForm;
var
  P: TPopAccess;
  F: TLayoutCountForm;
  W: TWatchedContent;
begin
  // #380. The usual content: a container left hidden on the form. Handing it back must not
  // show it there, not even for a moment -- it used to arrive still visible from the popup,
  // at the popup's coordinates, and the form re-laid itself out after every step (Parent,
  // bounds, align, visibility), which on screen is the window jumping.
  FCtl.LoadThemeCss(ThemeCss);
  F := NewWatchedHome(W, Rect(CPanelL, CPanelT, CPanelL + CContentW, CPanelT + CContentH),
    False, alNone);
  P := TPopAccess.Create(nil);
  try
    P.Controller := FCtl;
    P.Content := W;
    P.BeginShowing(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertTrue('shown in the popup', W.Visible and (W.Parent <> F));
    W.Watching := True;
    F.Passes := 0;
    P.Hide;
    AssertEquals('never shown on its form while it was handed back', 0, W.ShownOnHome);
    AssertEquals('the form lays itself out once, with the content home', 1, F.Passes);
    AssertSame('home', F, W.Parent);
    AssertTrue('where it was', EqualRect(W.HomeBounds, W.BoundsRect));
    AssertFalse('and hidden, as it was', W.Visible);
  finally
    P.Free;
    F.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestReleaseShowsContentOnlyWhereItBelongs;
var
  P: TPopAccess;
  F: TLayoutCountForm;
  W: TWatchedContent;
begin
  // #380, a content the form shows too: it comes back showing, but only once it is back
  // where it belongs -- never at the place it held in the popup (the user's patch, giving
  // back the visibility first, only helped a content that was hidden).
  FCtl.LoadThemeCss(ThemeCss);
  F := NewWatchedHome(W, Rect(CPanelL, CPanelT, CPanelL + CContentW, CPanelT + CContentH),
    True, alNone);
  P := TPopAccess.Create(nil);
  try
    P.Controller := FCtl;
    P.Content := W;
    P.BeginShowing(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertFalse('the popup holds it somewhere else', EqualRect(W.HomeBounds, W.BoundsRect));
    W.Watching := True;
    F.Passes := 0;
    P.Hide;
    AssertEquals('never shown on its form anywhere but its own place', 0, W.ShownMisplaced);
    AssertEquals('the form lays itself out once, with the content home', 1, F.Passes);
    AssertSame('home', F, W.Parent);
    AssertTrue('where it was', EqualRect(W.HomeBounds, W.BoundsRect));
    AssertTrue('and showing, as it was', W.Visible);
  finally
    P.Free;
    F.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestAdoptLaysTheFormOutOnce;
var
  P: TPopAccess;
  F: TLayoutCountForm;
  W: TWatchedContent;
begin
  // #380, the other way: a content aligned on its form, taken into the popup. Dropping its
  // align and taking it off the form are one change to the form, so one layout pass, not one
  // for each step.
  FCtl.LoadThemeCss(ThemeCss);
  F := NewWatchedHome(W, Rect(CPanelL, CPanelT, CPanelL + CContentW, CPanelT + CContentH),
    True, alTop);
  P := TPopAccess.Create(nil);
  try
    P.Controller := FCtl;
    P.Content := W;
    F.Passes := 0;
    P.BeginShowing(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertTrue('taken into the popup', W.Parent <> F);
    AssertEquals('the form lays itself out once', 1, F.Passes);
    P.Hide;
    AssertSame('and back home on Hide', F, W.Parent);
    AssertTrue('aligned as it was', W.Align = alTop);
  finally
    P.Free;
    F.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestHideIsIdempotent;
var
  P: TPopAccess;
begin
  FCtl.LoadThemeCss(ThemeCss);
  P := TPopAccess(NewPopover);
  try
    P.OnHide := @HandleHide;
    P.BeginShowing(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    P.Hide;
    AssertEquals('OnHide fired once per dismissal', 1, FHidden);
    P.Hide;
    AssertEquals('a Hide on a hidden popover fires nothing', 1, FHidden);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestShowWithoutTargetIsInert;
var
  P: TTyPopover;
begin
  // A popover is always ABOUT something: with nothing to point at there is nowhere to put it.
  FCtl.LoadThemeCss(ThemeCss);
  P := NewPopover;
  try
    P.Show;
    AssertFalse('nothing happened', P.Showing);
    AssertSame('and the container never moved', FForm, FPanel.Parent);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestDesignTimeShowIsInert;
var
  P: TTyPopover;
begin
  // A popover is a runtime gesture, not a designer preview: the IDE must never end up with
  // the form's container re-parented into a stray popup window.
  FCtl.LoadThemeCss(ThemeCss);
  P := NewPopover;
  try
    TPopAccess(P).SetDesigning(True, False);   // protected in TComponent; reach it via the access class
    P.ShowAt(Rect(100, 100, 180, 124));
    AssertFalse('inert', P.Showing);
    AssertSame('the container stayed put', FForm, FPanel.Parent);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestFreeingContentTakesThePopoverDown;
var
  P: TPopAccess;
begin
  // The container is being freed out from under a live popup: there is nothing left to show
  // and nothing left to hand back, so the popover goes down rather than dangle.
  FCtl.LoadThemeCss(ThemeCss);
  P := TPopAccess(NewPopover);
  try
    P.BeginShowing(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertTrue('up', P.Showing);
    FreeAndNil(FPanel);
    AssertNull('the reference is dropped, not dangled', P.Content);
    AssertFalse('and the popup came down', P.Showing);
  finally
    P.Free;
  end;
end;

{ #381's set-up: a content on a parent of its own (Host, owned by nobody, so the test can free
  it), with the content owned by the form so it outlives that parent. }
procedure NewHostedContent(AForm: TForm; out AHost, AContent: TWinControl);
begin
  AHost := TWinControl.Create(nil);
  AHost.Parent := AForm;
  AHost.SetBounds(0, 0, 300, 200);
  AContent := TWinControl.Create(AForm);
  AContent.Parent := AHost;
  AContent.SetBounds(CPanelL, CPanelT, CContentW, CContentH);
  AContent.Visible := False;
end;

procedure TTyPopoverComponentTest.TestHideAfterTheContentsParentIsFreedLeavesItUnparented;
var
  P: TPopAccess;
  host, W: TWinControl;
begin
  // #381. The content's own parent is freed while the popup has the content. Hide used to
  // hand the content back to it -- to freed memory. It is let go of instead, and the content
  // is left unparented: what LCL leaves of a freed control's children (it never frees them;
  // their owner does), with its own bounds, align and visibility given back.
  FCtl.LoadThemeCss(ThemeCss);
  NewHostedContent(FForm, host, W);
  P := TPopAccess.Create(nil);
  try
    P.Controller := FCtl;
    P.Content := W;
    P.BeginShowing(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertTrue('in the popup', W.Parent <> host);
    BeginPoison;   // a hand-back to the freed parent faults every time
    try
      host.Free;
      P.Hide;
    finally
      EndPoison;
    end;
    AssertFalse('down', P.Showing);
    AssertNull('left unparented', W.Parent);
    AssertEquals('its own left', CPanelL, W.Left);
    AssertEquals('its own top', CPanelT, W.Top);
    AssertFalse('and hidden, as it was', W.Visible);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestAParentThatIsAlsoTheTargetStaysWatched;
var
  P: TPopAccess;
  host, W: TWinControl;
begin
  // #381. The content's parent can be the Target too, and then the two share one watch:
  // letting go of the Target while the popup is up must leave the parent watched.
  FCtl.LoadThemeCss(ThemeCss);
  NewHostedContent(FForm, host, W);
  P := TPopAccess.Create(nil);
  try
    P.Controller := FCtl;
    P.Content := W;
    P.Target := host;
    P.BeginShowing(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    P.Target := nil;
    BeginPoison;
    try
      host.Free;
      P.Hide;
    finally
      EndPoison;
    end;
    AssertNull('left unparented, not handed to the freed parent', W.Parent);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestFreeingControllerFallsBackToTheDefault;
var
  P: TPopAccess;
  c: TTyStyleController;
begin
  // The ActiveController rule: a popover whose controller went away resolves against the
  // global default rather than dereferencing a freed one.
  c := TTyStyleController.Create(nil);
  P := TPopAccess(NewPopover);
  try
    P.Controller := c;
    AssertSame('wired', c, P.Controller);
    c.Free;
    AssertNull('dropped, not dangled', P.Controller);
    // Still resolvable — via TyDefaultController, which is what ActiveController falls to.
    P.MeasureFrameAtPPI(96);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestTitleInkFallsBackToTheBodyInk;
var
  P: TPopAccess;
begin
  // NOTE the TyPopoverTitle rule is PRESENT-but-colourless rather than simply omitted: with
  // the property cascade off (the default) the engine applies its built-in base layer to any
  // typeKey the loaded theme leaves untouched, so an omitted rule would resolve the SHIPPED
  // title and this would test the engine, not the control.
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    'TyPopoverTitle { font-weight: 700; }'));
  P := TPopAccess(NewPopover);
  try
    P.Title := 'Confirm';
    AssertEquals('no title colour -> the popup''s own ink',
      Int64(P.PopoverStyle.TextColor), Int64(P.TitleInk));
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestTitleInkUsesItsOwnTypeKey;
var
  P: TPopAccess;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    'TyPopoverTitle { color: #10B981; }'));
  P := TPopAccess(NewPopover);
  try
    P.Title := 'Confirm';
    AssertTrue('the title takes TyPopoverTitle''s colour, not the body''s',
      P.TitleInk <> P.PopoverStyle.TextColor);
    AssertEquals('and it is the one the theme named', Int64(TyRGB($10, $B9, $81)),
      Int64(P.TitleInk));
  finally
    P.Free;
  end;
end;

{ TestBodyRendersThemeBackground
  Theme: a strongly blue TyPopover fill. Probe the body's centre and assert it is the themed
  fill — i.e. the popup paints from the token, not from an LCL colour. }
procedure TTyPopoverComponentTest.TestBodyRendersThemeBackground;
var
  P: TPopAccess;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  Px: TBGRAPixel;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap,
    'TyPopover { background: #3B82F6; color: #FFFFFF; border-radius: 6px;'
    + ' padding: 10px 12px; font-size: 12px; }'));
  Bmp := TBitmap.Create;
  P := TPopAccess(NewPopover);
  try
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(224, 128);
    Bmp.Canvas.Brush.Color := clRed;
    Bmp.Canvas.FillRect(0, 0, 224, 128);
    P.RenderTo(Bmp.Canvas, Rect(0, 0, 224, 128), psvBottom, 112, 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      Px := Reread.GetPixel(112, 64);   // well inside the body, clear of its rounded corners
      AssertTrue('body painted in the themed fill',
        (Px.blue > 180) and (Px.red < 120));
    finally
      Reread.Free;
    end;
  finally
    P.Free;
    Bmp.Free;
  end;
end;

{ TestNoBorderRunsAcrossTheArrowBase
  A balloon is ONE shape. Drawn as a rounded rect plus a triangle, the body's own border ran
  straight across the wedge's base, so the arrow read as a separate sliver stuck onto a closed
  box -- reported from the real machine against TTyBalloonHint, and TTyPopover shared the code
  shape and the defect.

  The fixture is deliberate: border-radius 0 so the top edge is straight all the way (a radius
  would make "is this row border?" depend on the corner arc), a 4px border so there is an
  opaque core rather than one antialiased hairline (StrokeBorder centres on an inset line, so
  a 1px border lands as a ~50% blend and proves nothing), and colours that are neither the
  clRed sentinel nor each other: lime body, blue border.

  The claim: on the row just inside the body's top edge, the pixel under the APEX is body
  fill, not border. Away from the wedge that same row IS border -- asserted too, so the test
  cannot pass by the border having vanished everywhere. }
procedure TTyPopoverComponentTest.TestNoBorderRunsAcrossTheArrowBase;
var
  P: TPopAccess;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  Px: TBGRAPixel;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap,
    'TyPopover { background: #00FF00; color: #111111; border-radius: 0px;'
    + ' border: 4px solid #0000FF; padding: 10px 12px; font-size: 12px; }'));
  Bmp := TBitmap.Create;
  P := TPopAccess(NewPopover);
  try
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(224, 128);
    Bmp.Canvas.Brush.Color := clRed;
    Bmp.Canvas.FillRect(0, 0, 224, 128);
    { psvBottom: the body hangs below the anchor, so its wedge is on TOP. Arrow size 8 =>
      the strip is rows 0..7 and the body starts at y=8; the apex is at (112,0). }
    P.RenderTo(Bmp.Canvas, Rect(0, 0, 224, 128), psvBottom, 112, 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      { Row 9 is inside the 4px border band (rows 8..11) of the body's top edge. Under the
        apex it must be the body's fill: the outline goes UP the wedge here, not across. }
      Px := Reread.GetPixel(112, 9);
      AssertTrue(Format('no border across the arrow base (got %d,%d,%d)',
        [Px.red, Px.green, Px.blue]), (Px.green > 180) and (Px.blue < 120));
      { The same row well clear of the wedge is the border -- otherwise the assertion above
        would also pass on a popover that simply lost its border. }
      Px := Reread.GetPixel(40, 9);
      AssertTrue(Format('the body still has its top border away from the wedge (got %d,%d,%d)',
        [Px.red, Px.green, Px.blue]), (Px.blue > 180) and (Px.green < 120));
      { And the wedge itself still carries the fill out past the body edge -- sampled at y=6,
        not at the apex: the two slanted sides converge there, so the tip is mostly stroke. }
      Px := Reread.GetPixel(112, 6);
      AssertTrue(Format('the wedge is still filled (got %d,%d,%d)',
        [Px.red, Px.green, Px.blue]), (Px.green > 180) and (Px.blue < 120));
    finally
      Reread.Free;
    end;

    { The SAME claim on a horizontal wedge. This is not redundancy: the side the wedge leaves
      is the OPPOSITE of the side of the anchor the body sits on, so psvRight must produce a
      pointer on the body's LEFT edge. A mapping that mixed the axes up would still look
      plausible on psvBottom and be wrong here. }
    Bmp.Canvas.Brush.Color := clRed;
    Bmp.Canvas.FillRect(0, 0, 224, 128);
    P.RenderTo(Bmp.Canvas, Rect(0, 0, 224, 128), psvRight, 64, 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      { Strip is columns 0..7, body starts at x=8, border band is columns 8..11. }
      Px := Reread.GetPixel(9, 64);
      AssertTrue(Format('no border across the horizontal arrow base (got %d,%d,%d)',
        [Px.red, Px.green, Px.blue]), (Px.green > 180) and (Px.blue < 120));
      Px := Reread.GetPixel(9, 110);
      AssertTrue(Format('the left border survives away from the wedge (got %d,%d,%d)',
        [Px.red, Px.green, Px.blue]), (Px.blue > 180) and (Px.green < 120));
      Px := Reread.GetPixel(6, 64);
      AssertTrue(Format('the horizontal wedge is filled (got %d,%d,%d)',
        [Px.red, Px.green, Px.blue]), (Px.green > 180) and (Px.blue < 120));
    finally
      Reread.Free;
    end;
  finally
    P.Free;
    Bmp.Free;
  end;
end;

{ TestArrowCarriesTheBodyFillPastItsEdge
  The arrow is the body carried out past its own edge, so it must be the body's colour — and
  only WHERE the triangle is: the rest of the strip stays untouched, which is what makes the
  window's shaped silhouette read as a wedge rather than a bar. }
procedure TTyPopoverComponentTest.TestArrowCarriesTheBodyFillPastItsEdge;
var
  P: TPopAccess;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  Px: TBGRAPixel;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap,
    'TyPopover { background: #3B82F6; color: #FFFFFF; border-radius: 6px;'
    + ' padding: 10px 12px; font-size: 12px; }'));
  Bmp := TBitmap.Create;
  P := TPopAccess(NewPopover);
  try
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(224, 128);
    Bmp.Canvas.Brush.Color := clRed;
    Bmp.Canvas.FillRect(0, 0, 224, 128);
    P.RenderTo(Bmp.Canvas, Rect(0, 0, 224, 128), psvBottom, 112, 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      // Apex (112,0), base (104,8)..(120,8): at y=4 the wedge spans x 108..116.
      Px := Reread.GetPixel(112, 4);
      AssertTrue('the wedge is the body fill', (Px.blue > 180) and (Px.red < 120));
      // Same strip, far from the wedge: nothing drawn, so the canvas shows through.
      Px := Reread.GetPixel(20, 3);
      AssertTrue('the rest of the strip is untouched',
        (Px.red > 200) and (Px.green < 60) and (Px.blue < 60));
    finally
      Reread.Free;
    end;
  finally
    P.Free;
    Bmp.Free;
  end;
end;

{$IFDEF LCLCocoa}
procedure TTyPopoverComponentTest.TestCocoaArrowStripIsTransparent;
var
  P: TPopAccess;
  Popup: TForm;
  View: NSView;
  Image: NSBitmapImageRep;
  Bounds: NSRect;
  ArrowX, BodyX: NSInteger;
begin
  FCtl.LoadThemeCss(ThemeCss);
  P := TPopAccess(NewPopover);
  try
    P.Placement := ppRight;
    P.BeginShowing(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    Popup := TForm(FPanel.Parent);
    Popup.HandleNeeded;
    View := NSView(NSScrollView(Popup.Handle).documentView);
    AssertTrue('the popup has a native document view', View <> nil);

    // Cache the actual Cocoa paint, including the LCL background pass, without showing a window.
    Bounds := View.bounds;
    Image := View.bitmapImageRepForCachingDisplayInRect(Bounds);
    AssertTrue('the captured canvas has an alpha channel', (Image <> nil) and Image.hasAlpha);
    View.cacheDisplayInRect_toBitmapImageRep(Bounds, Image);

    ArrowX := Round(Image.pixelsWide * 3 / Bounds.size.width);
    BodyX := Round(Image.pixelsWide * 12 / Bounds.size.width);
    AssertEquals('the strip away from the arrow is transparent', 0.0,
      Image.colorAtX_y(ArrowX, Image.pixelsHigh div 4).alphaComponent, 0.0);
    AssertEquals('the arrow is opaque', 1.0,
      Image.colorAtX_y(ArrowX, Image.pixelsHigh div 2).alphaComponent, 0.0);
    AssertEquals('the body is opaque', 1.0,
      Image.colorAtX_y(BodyX, Image.pixelsHigh div 2).alphaComponent, 0.0);
    AssertFalse('the window composites the captured alpha', View.window.isOpaque);
    AssertEquals('the window background is clear', 0.0, View.window.backgroundColor.alphaComponent, 0.0);
  finally
    P.Free;
  end;
end;
{$ENDIF}

{ TestNoArrowLeavesNoStrip
  ShowArrow off: the body IS the frame, so the pixels the strip would have occupied are body. }
procedure TTyPopoverComponentTest.TestNoArrowLeavesNoStrip;
var
  P: TPopAccess;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  Px: TBGRAPixel;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap,
    'TyPopover { background: #3B82F6; color: #FFFFFF; border-radius: 0px;'
    + ' padding: 10px 12px; font-size: 12px; }'));
  Bmp := TBitmap.Create;
  P := TPopAccess(NewPopover);
  try
    P.ShowArrow := False;
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(224, 128);
    Bmp.Canvas.Brush.Color := clRed;
    Bmp.Canvas.FillRect(0, 0, 224, 128);
    P.RenderTo(Bmp.Canvas, Rect(0, 0, 224, 128), psvBottom, 112, 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      Px := Reread.GetPixel(20, 3);   // where the strip WOULD be
      AssertTrue('the body reaches the frame edge', (Px.blue > 180) and (Px.red < 120));
    finally
      Reread.Free;
    end;
  finally
    P.Free;
    Bmp.Free;
  end;
end;

{ TestGradientBodyDrawsNoArrow
  Graceful degradation: the arrow is the body's SOLID fill carried out past its edge, so a
  gradient body has no one colour to carry — and this library never invents one. The strip is
  still reserved (nothing shifts); the popup simply reads as a floating card. }
procedure TTyPopoverComponentTest.TestGradientBodyDrawsNoArrow;
var
  P: TPopAccess;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  Px: TBGRAPixel;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap,
    'TyPopover { background: linear-gradient(90deg, #3B82F6, #1D4ED8); color: #FFFFFF;'
    + ' border-radius: 0px; padding: 10px 12px; font-size: 12px; }'));
  Bmp := TBitmap.Create;
  P := TPopAccess(NewPopover);
  try
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(224, 128);
    Bmp.Canvas.Brush.Color := clRed;
    Bmp.Canvas.FillRect(0, 0, 224, 128);
    P.RenderTo(Bmp.Canvas, Rect(0, 0, 224, 128), psvBottom, 112, 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      Px := Reread.GetPixel(112, 64);
      AssertTrue('the gradient body still paints', (Px.blue > 140) and (Px.red < 120));
      Px := Reread.GetPixel(112, 3);   // dead centre of where the wedge would be
      AssertTrue('but no wedge was invented in the strip',
        (Px.red > 200) and (Px.green < 60) and (Px.blue < 60));
    finally
      Reread.Free;
    end;
  finally
    P.Free;
    Bmp.Free;
  end;
end;

{ TestTitleBandFillsItsThemeBackground
  TyPopoverTitle sets its own background: the header strip must take THAT fill (not the
  body's), proving the band resolves from its own typeKey. }
procedure TTyPopoverComponentTest.TestTitleBandFillsItsThemeBackground;
var
  P: TPopAccess;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  Px: TBGRAPixel;
  L: TTyPopoverLayout;
  h: Integer;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    'TyPopoverTitle { background: #10B981; color: #FFFFFF; }'));
  Bmp := TBitmap.Create;
  P := TPopAccess(NewPopover);
  try
    P.Title := 'Confirm';
    h := P.MeasureFrameAtPPI(96).cy;
    L := P.LayoutIn(224, h, psvBottom, 112, 96);
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(224, h);
    Bmp.Canvas.Brush.Color := clRed;
    Bmp.Canvas.FillRect(0, 0, 224, h);
    P.RenderTo(Bmp.Canvas, Rect(0, 0, 224, h), psvBottom, 112, 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      // The band's left edge, clear of the headline's glyphs.
      Px := Reread.GetPixel(L.TitleRect.Right - 2,
        (L.TitleRect.Top + L.TitleRect.Bottom) div 2);
      AssertTrue('the band is the TyPopoverTitle fill',
        (Px.green > 120) and (Px.green > Px.red + 30) and (Px.green > Px.blue + 30));
    finally
      Reread.Free;
    end;
  finally
    P.Free;
    Bmp.Free;
  end;
end;

{ TestNoThemedBackgroundDrawsNothing
  A theme whose TyPopover rule declares no background gets NO popup — not a hard-coded one.
  NOTE the rule must be PRESENT-but-backgroundless rather than simply omitted: with the
  property cascade off (the default) the engine applies its built-in base layer to any typeKey
  the loaded theme leaves untouched, so an omitted rule would resolve the SHIPPED body and this
  would test the engine, not the control. }
procedure TTyPopoverComponentTest.TestNoThemedBackgroundDrawsNothing;
var
  P: TPopAccess;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  Px: TBGRAPixel;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap,
    'TyPopover { color: #111111; padding: 10px 12px; font-size: 12px; }'));
  Bmp := TBitmap.Create;
  P := TPopAccess(NewPopover);
  try
    P.Title := 'Confirm';
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(224, 150);
    Bmp.Canvas.Brush.Color := clRed;
    Bmp.Canvas.FillRect(0, 0, 224, 150);
    P.RenderTo(Bmp.Canvas, Rect(0, 0, 224, 150), psvBottom, 112, 96);
    Reread := TBGRABitmap.Create(Bmp);
    try
      // Not the body, not the arrow, not the title: nothing at all.
      Px := Reread.GetPixel(112, 75);
      AssertTrue('nothing painted in the middle',
        (Px.red > 200) and (Px.green < 60) and (Px.blue < 60));
      Px := Reread.GetPixel(112, 4);
      AssertTrue('nor a wedge in the strip',
        (Px.red > 200) and (Px.green < 60) and (Px.blue < 60));
    finally
      Reread.Free;
    end;
  finally
    P.Free;
    Bmp.Free;
  end;
end;

const
  { D4 fixtures: a rounded body with an opaque 4px border (StrokeBorder centres on an inset
    line, so a 1px border is a ~50% blend that proves nothing), lime fill, blue border, on
    the clRed sentinel ground. }
  CRoundBordered = 'TyPopover { background: #00FF00; color: #111111; border-radius: 8px;'
    + ' border: 4px solid #0000FF; padding: 10px 12px; font-size: 12px; }';
  CRoundBorderless = 'TyPopover { background: #00FF00; color: #111111; border-radius: 8px;'
    + ' padding: 10px 12px; font-size: 12px; }';
  CSquareBordered = 'TyPopover { background: #00FF00; color: #111111; border-radius: 0px;'
    + ' border: 4px solid #0000FF; padding: 10px 12px; font-size: 12px; }';

function IsSentinel(const APx: TBGRAPixel): Boolean;
begin
  Result := (APx.red > 200) and (APx.green < 60) and (APx.blue < 60);
end;

function IsBorderBlue(const APx: TBGRAPixel): Boolean;
begin
  Result := (APx.blue > 150) and (APx.green < 120) and (APx.red < 120);
end;

{ Paint P into a fresh AW x AH sentinel ground and hand back a readable copy. }
function RenderOnSentinel(P: TPopAccess; AW, AH: Integer; ASide: TTyPopoverSide;
  ATipLocal: Integer): TBGRABitmap;
var
  Bmp: TBitmap;
begin
  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(AW, AH);
    Bmp.Canvas.Brush.Color := clRed;
    Bmp.Canvas.FillRect(0, 0, AW, AH);
    P.RenderTo(Bmp.Canvas, Rect(0, 0, AW, AH), ASide, ATipLocal, 96);
    Result := TBGRABitmap.Create(Bmp);
  finally
    Bmp.Free;
  end;
end;

{ TestGeometryKeepsTheTipOnTheStraightRun
  The anchor sits at the work area's far left, so the frame hugs that edge and the tip is
  clamped. With an 8px corner and a 4px border it must come to rest a half-base (8) + the
  corner (8) + the border (4) in -- the wedge's base then starts where the outline's straight
  run does. Placement and layout agree on it. }
procedure TTyPopoverComponentTest.TestGeometryKeepsTheTipOnTheStraightRun;
var
  P: TTyPopover;
  g: TTyPopoverGeometry;
  L: TTyPopoverLayout;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap,
    CRoundBordered));
  P := NewPopover;
  try
    g := P.GeometryIn(Rect(0, 100, 10, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertEquals('frame hugs the work area', 0, g.Frame.Left);
    AssertEquals('tip = half-base + corner + border in', 8 + 8 + 4, g.TipX - g.Frame.Left);
    L := P.LayoutIn(g.Frame.Right - g.Frame.Left, g.Frame.Bottom - g.Frame.Top, g.Side, 0, 96);
    AssertEquals('the layout clamps to the same place', 20, L.ArrowTip.X);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestBorderlessInsetIsTheRadiusAlone;
var
  P: TTyPopover;
  g: TTyPopoverGeometry;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap,
    CRoundBorderless));
  P := NewPopover;
  try
    g := P.GeometryIn(Rect(0, 100, 10, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertEquals('no border: half-base + corner', 8 + 8, g.TipX - g.Frame.Left);
  finally
    P.Free;
  end;
end;

{ TestRoundedCornerBesideTheArrowStaysACurve
  Asked for a tip at the very corner (0), a wedge whose base started inside the 8px curve
  sent the outline back along the top edge: the stroke drew a border bar straight across the
  rounded corner. Pixel (1,9) is just inside the body's top edge (y=8) and well outside the
  corner's arc, so on a correct balloon it is the sentinel ground -- neither border nor fill. }
procedure TTyPopoverComponentTest.TestRoundedCornerBesideTheArrowStaysACurve;
var
  P: TPopAccess;
  R: TBGRABitmap;
  Px: TBGRAPixel;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap,
    CRoundBordered));
  P := TPopAccess(NewPopover);
  try
    R := RenderOnSentinel(P, 224, 128, psvBottom, 0);
    try
      Px := R.GetPixel(1, 9);
      AssertTrue(Format('the corner outside the curve is untouched (got %d,%d,%d)',
        [Px.red, Px.green, Px.blue]), IsSentinel(Px));
      // And the balloon is still there: the body's middle is the fill.
      Px := R.GetPixel(112, 64);
      AssertTrue('the body still paints', (Px.green > 180) and (Px.red < 120));
    finally
      R.Free;
    end;
  finally
    P.Free;
  end;
end;

{ TestArrowSidesCarryTheBorder
  One outline: the two slanted sides of the wedge are stroked with the border colour (which a
  wedge pasted onto a box never had), while the base under the apex stays fill. }
procedure TTyPopoverComponentTest.TestArrowSidesCarryTheBorder;
var
  P: TPopAccess;
  R: TBGRABitmap;
  Px: TBGRAPixel;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap,
    CSquareBordered));
  P := TPopAccess(NewPopover);
  try
    R := RenderOnSentinel(P, 224, 128, psvBottom, 112);
    try
      // The stroke's centreline runs (104,10)-(112,2)-(120,10): both pixels sit on it.
      Px := R.GetPixel(106, 8);
      AssertTrue(Format('left slant is border (got %d,%d,%d)', [Px.red, Px.green, Px.blue]),
        IsBorderBlue(Px));
      Px := R.GetPixel(118, 8);
      AssertTrue(Format('right slant is border (got %d,%d,%d)', [Px.red, Px.green, Px.blue]),
        IsBorderBlue(Px));
      Px := R.GetPixel(112, 9);
      AssertTrue(Format('the base under the apex is fill (got %d,%d,%d)',
        [Px.red, Px.green, Px.blue]), (Px.green > 180) and (Px.blue < 120));
    finally
      R.Free;
    end;
  finally
    P.Free;
  end;
end;

const
  { D2: the theme's popover is a square blue card; the override makes one instance a rounded
    lime one with a 4px magenta border. All three colours are far from each other and from
    the clRed sentinel. }
  CThemeBlueSquare = 'TyPopover { background: #3B82F6; color: #111111; border-radius: 0px;'
    + ' padding: 10px 12px; font-size: 12px; }';
  COverrideLime = 'background: #00FF00; border: 4px solid #FF00FF; border-radius: 12px;';

function IsThemeBlue(const APx: TBGRAPixel): Boolean;
begin
  Result := (APx.blue > 180) and (APx.red < 120) and (APx.green < 170);
end;

function IsLime(const APx: TBGRAPixel): Boolean;
begin
  Result := (APx.green > 180) and (APx.red < 120) and (APx.blue < 120);
end;

function IsMagenta(const APx: TBGRAPixel): Boolean;
begin
  Result := (APx.red > 180) and (APx.blue > 180) and (APx.green < 100);
end;

{ TestStyleOverrideRestylesOneInstance
  cx's Color / BorderColor / Rounded / RoundRadius, the library's way: two popovers on one
  theme, one with a StyleOverride. Each paints its own fill, border and corner. }
procedure TTyPopoverComponentTest.TestStyleOverrideRestylesOneInstance;
var
  Plain, Styled: TPopAccess;
  R1, R2: TBGRABitmap;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap,
    CThemeBlueSquare));
  Plain := TPopAccess(NewPopover);
  Styled := TPopAccess(NewPopover);
  R1 := nil;
  R2 := nil;
  try
    Styled.StyleOverride := COverrideLime;
    R1 := RenderOnSentinel(Plain, 224, 128, psvBottom, 112);
    R2 := RenderOnSentinel(Styled, 224, 128, psvBottom, 112);
    AssertTrue('the plain one keeps the theme fill', IsThemeBlue(R1.GetPixel(112, 64)));
    AssertTrue('the styled one takes its own fill', IsLime(R2.GetPixel(112, 64)));
    // Row 9 is inside the body's top edge (y=8): border on the styled one, fill on the plain.
    AssertTrue('the styled one has its own border', IsMagenta(R2.GetPixel(60, 9)));
    AssertTrue('the plain one has none', IsThemeBlue(R1.GetPixel(60, 9)));
    // (2,10) is inside a square corner but outside a 12px rounded one.
    AssertTrue('square corner on the plain one', IsThemeBlue(R1.GetPixel(2, 10)));
    AssertTrue('rounded corner on the styled one', IsSentinel(R2.GetPixel(2, 10)));
  finally
    R1.Free;
    R2.Free;
    Plain.Free;
    Styled.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestClearingStyleOverrideReturnsToTheTheme;
var
  P: TPopAccess;
  R: TBGRABitmap;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap,
    CThemeBlueSquare));
  P := TPopAccess(NewPopover);
  try
    P.StyleOverride := COverrideLime;
    R := RenderOnSentinel(P, 224, 128, psvBottom, 112);
    try
      AssertTrue('overridden', IsLime(R.GetPixel(112, 64)));
    finally
      R.Free;
    end;
    // A new text is a new look, not the cached old one.
    P.StyleOverride := 'background: #FF00FF;';
    R := RenderOnSentinel(P, 224, 128, psvBottom, 112);
    try
      AssertTrue('the new override, not the cached one', IsMagenta(R.GetPixel(112, 64)));
    finally
      R.Free;
    end;
    P.StyleOverride := '';
    R := RenderOnSentinel(P, 224, 128, psvBottom, 112);
    try
      AssertTrue('cleared: the theme again', IsThemeBlue(R.GetPixel(112, 64)));
      AssertTrue('and its square corner', IsThemeBlue(R.GetPixel(2, 10)));
    finally
      R.Free;
    end;
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestStyleOverrideRetunesThisPopoversTokens;
var
  Plain, Tuned: TTyPopover;
begin
  // The '--popover-*' tokens are per-instance too: only the tuned popover's strip grows.
  FCtl.LoadThemeCss(ThemeCss);
  Plain := NewPopover;
  Tuned := NewPopover;
  try
    Tuned.StyleOverride := '--popover-arrow-size: 14px;';
    AssertEquals('the tuned strip', 14 + CPadT + CContentH + CPadB,
      Tuned.MeasureFrameAtPPI(96).cy);
    AssertEquals('the other keeps the theme''s', TyPopoverArrowSize + CPadT + CContentH + CPadB,
      Plain.MeasureFrameAtPPI(96).cy);
    Tuned.StyleOverride := '--popover-offset: 20px;';
    AssertEquals('the offset token too', 144,
      Tuned.GeometryIn(Rect(100, 100, 180, 124), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96).Frame.Top);
  finally
    Plain.Free;
    Tuned.Free;
  end;
end;

{ TestStyleOverrideTextReachesTheTitleAndNothingElse
  The headline is the only text a popover draws, so the override's colour reaches it even
  though the theme gives TyPopoverTitle a colour of its own; its background does NOT (laid on
  the title band too, a gradient would restart inside the band). }
procedure TTyPopoverComponentTest.TestStyleOverrideTextReachesTheTitleAndNothingElse;
var
  P: TPopAccess;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    'TyPopoverTitle { color: #10B981; }'));
  P := TPopAccess(NewPopover);
  try
    P.Title := 'Confirm';
    P.StyleOverride := 'color: #FF0000; background: #000080; font-weight: 300;';
    AssertEquals('the override colours the title', Int64(TyRGB($FF, $00, $00)),
      Int64(P.TitleInk));
    AssertEquals('and sets its weight', 300, P.TitleStyle.FontWeight);
    AssertFalse('but lays no band behind it', tpBackground in P.TitleStyle.Present);
    AssertEquals('the body takes the background', Int64(TyRGB($00, $00, $80)),
      Int64(P.PopoverStyle.Background.Color));
  finally
    P.Free;
  end;
end;

const
  { D1: the animation tokens, pinned (round numbers so every frame is arithmetic). }
  CAnimRoot = ':root { --popover-show-duration: 160; --popover-hide-duration: 80;'
    + ' --popover-move-distance: 8px; }';
  CAnchor: TRect = (Left: 100; Top: 100; Right: 180; Bottom: 124);
  CWork: TRect = (Left: CWorkL; Top: CWorkT; Right: CWorkR; Bottom: CWorkB);

procedure TTyPopoverComponentTest.TestAnimationDefaults;
var
  P: TTyPopover;
begin
  P := TTyPopover.Create(nil);
  try
    AssertTrue('animates by default', P.AnimationsEnabled);
    AssertTrue('fades by default', P.AnimationOptions.FadeEffect);
    AssertTrue('moves by default', P.AnimationOptions.MoveEffect);
    AssertEquals('show time follows the theme', -1, P.AnimationOptions.ShowingAnimationTime);
    AssertEquals('hide time follows the theme', -1, P.AnimationOptions.HidingAnimationTime);
    P.AnimationOptions.ShowingAnimationTime := -7;
    AssertEquals('any negative time means the theme''s', -1,
      P.AnimationOptions.ShowingAnimationTime);
    AssertFalse('nothing running', P.Animating);
  finally
    P.Free;
  end;
end;

{ TestShowFadesAndMovesIn
  Armed before the window goes up: transparent, and MoveEffect's distance BELOW where it lands
  (it sits below its anchor, so it rises in). Stepped 16 ms at a time over the pinned 160 ms
  the opacity only climbs and the frame only rises, and the end is the placement, opaque, with
  the window off the layered path again. The midpoint is the ease-out curve's: 1-(1-t)^3. }
procedure TTyPopoverComponentTest.TestShowFadesAndMovesIn;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
  i, lastA, lastTop: Integer;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  P := TPopAccess(NewPopover);
  try
    g := P.BeginShowing(CAnchor, CWork, 96);
    P.ArmShowAnimation(g, 96);
    AssertTrue('animating', P.Animating);
    AssertTrue('fading', P.Win.AlphaBlend);
    AssertEquals('starts transparent', 0, P.Win.AlphaBlendValue);
    AssertEquals('starts the move distance below', g.Frame.Top + 8, P.Win.Top);
    AssertEquals('no sideways move', g.Frame.Left, P.Win.Left);
    lastA := 0;
    lastTop := P.Win.Top;
    for i := 1 to 4 do
    begin
      AssertTrue('a frame changed', P.AdvanceAnimation(20));
      AssertTrue('opacity only climbs', P.Win.AlphaBlendValue >= lastA);
      AssertTrue('the frame only rises', P.Win.Top <= lastTop);
      lastA := P.Win.AlphaBlendValue;
      lastTop := P.Win.Top;
    end;
    // 80 of 160 ms: eased 1 - 0.5^3 = 0.875.
    AssertEquals('midpoint opacity', Round(255 * 0.875), P.Win.AlphaBlendValue);
    AssertEquals('midpoint position', g.Frame.Top + Round(8 * 0.125), P.Win.Top);
    for i := 1 to 4 do P.AdvanceAnimation(20);
    AssertFalse('done', P.Animating);
    AssertFalse('off the layered path again', P.Win.AlphaBlend);
    AssertEquals('opaque', 255, P.Win.AlphaBlendValue);
    AssertEquals('settled on the placement', g.Frame.Top, P.Win.Top);
    AssertEquals('settled on the placement (x)', g.Frame.Left, P.Win.Left);
    AssertTrue('still up', P.Showing);
  finally
    P.Free;
  end;
end;

{ TestHideFadesOutThenFiresOnHide
  Hide on a popup that is up: Showing drops at once, but the content stays in the window and
  fades with it; OnHide fires once, when the fade ends, with the content back home. The frame
  does not move back out (DevExpress's hide is a fade only). }
procedure TTyPopoverComponentTest.TestHideFadesOutThenFiresOnHide;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  P := TPopAccess(NewPopover);
  try
    P.Drive := True;
    P.OnHide := @HandleHide;
    g := P.BeginShowing(CAnchor, CWork, 96);
    P.ArmShowAnimation(g, 96);
    P.AdvanceAnimation(160);
    AssertFalse('shown and settled', P.Animating);
    P.Hide;
    AssertFalse('Showing drops at once', P.Showing);
    AssertTrue('fading out', P.Animating);
    AssertEquals('no OnHide yet', 0, FHidden);
    AssertTrue('the content fades with the window', FPanel.Parent <> FForm);
    AssertTrue('on the layered path', P.Win.AlphaBlend);
    P.AdvanceAnimation(40);
    // 40 of 80 ms back down: eased 0.875 of the way from 0, i.e. alpha 223.
    AssertEquals('half way out', Round(255 * 0.875), P.Win.AlphaBlendValue);
    P.Hide;
    AssertEquals('a second Hide mid-fade adds nothing', 0, FHidden);
    P.AdvanceAnimation(40);
    AssertFalse('done', P.Animating);
    AssertEquals('OnHide once, at the end', 1, FHidden);
    AssertSame('the content is home', FForm, FPanel.Parent);
    AssertFalse('and hidden again, as it was', FPanel.Visible);
    AssertFalse('opacity reset', P.Win.AlphaBlend);
    AssertEquals('it faded where it stood', g.Frame.Top, P.Win.Top);
  finally
    P.Free;
  end;
end;

{ TestAnimationsOffIsTheUnanimatedPopover
  The switch off: the window is never touched -- no AlphaBlend, bounds exactly the placement
  -- there is nothing to step, and Hide is immediate: OnHide and the content's return happen
  inside the call, as before the popover could animate. Drive is on, so it is the switch and
  not a missing window that keeps it still. }
procedure TTyPopoverComponentTest.TestAnimationsOffIsTheUnanimatedPopover;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  P := TPopAccess(NewPopover);
  try
    P.Drive := True;
    P.OnHide := @HandleHide;
    P.AnimationsEnabled := False;
    g := P.BeginShowing(CAnchor, CWork, 96);
    P.ArmShowAnimation(g, 96);
    AssertFalse('not animating', P.Animating);
    AssertFalse('never layered', P.Win.AlphaBlend);
    AssertEquals('opacity untouched', 255, P.Win.AlphaBlendValue);
    AssertTrue('exactly the placement', EqualRect(g.Frame, P.Win.BoundsRect));
    AssertFalse('nothing to step', P.AdvanceAnimation(16));
    P.Hide;
    AssertEquals('OnHide inside the call', 1, FHidden);
    AssertSame('content home inside the call', FForm, FPanel.Parent);
    AssertFalse('not animating', P.Animating);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestNoEffectsOrZeroTimesIsTheUnanimatedPopover;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
  pass: Integer;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  for pass := 0 to 1 do
  begin
    FHidden := 0;
    P := TPopAccess(NewPopover);
    try
      P.Drive := True;
      P.OnHide := @HandleHide;
      if pass = 0 then
      begin
        P.AnimationOptions.FadeEffect := False;
        P.AnimationOptions.MoveEffect := False;
      end
      else
      begin
        P.AnimationOptions.ShowingAnimationTime := 0;
        P.AnimationOptions.HidingAnimationTime := 0;
      end;
      g := P.BeginShowing(CAnchor, CWork, 96);
      P.ArmShowAnimation(g, 96);
      AssertFalse(Format('pass %d: not animating', [pass]), P.Animating);
      AssertFalse(Format('pass %d: never layered', [pass]), P.Win.AlphaBlend);
      AssertTrue(Format('pass %d: exactly the placement', [pass]),
        EqualRect(g.Frame, P.Win.BoundsRect));
      P.Hide;
      AssertEquals(Format('pass %d: OnHide inside the call', [pass]), 1, FHidden);
      AssertSame(Format('pass %d: content home', [pass]), FForm, FPanel.Parent);
    finally
      P.Free;
    end;
  end;
end;

procedure TTyPopoverComponentTest.TestFadeOnlyAndMoveOnly;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  P := TPopAccess(NewPopover);
  try
    // Move only: never layered, but it starts below and rises.
    P.Drive := True;
    P.OnHide := @HandleHide;
    P.AnimationOptions.FadeEffect := False;
    g := P.BeginShowing(CAnchor, CWork, 96);
    P.ArmShowAnimation(g, 96);
    AssertTrue('animating', P.Animating);
    AssertFalse('no fade', P.Win.AlphaBlend);
    AssertEquals('but the move', g.Frame.Top + 8, P.Win.Top);
    P.AdvanceAnimation(160);
    AssertEquals('settled', g.Frame.Top, P.Win.Top);
    // The hide is a fade; with no fade there is nothing to play: immediate.
    P.Hide;
    AssertEquals('immediate OnHide', 1, FHidden);
  finally
    P.Free;
  end;
  P := TPopAccess(NewPopover);
  try
    // Fade only: transparent at the placement itself.
    P.AnimationOptions.MoveEffect := False;
    g := P.BeginShowing(CAnchor, CWork, 96);
    P.ArmShowAnimation(g, 96);
    AssertEquals('transparent', 0, P.Win.AlphaBlendValue);
    AssertTrue('where it lands', EqualRect(g.Frame, P.Win.BoundsRect));
  finally
    P.Free;
  end;
end;

{ TestTimesComeFromOptionsThenTheTheme
  The pinned theme says 160 ms. Without an option the show is still running at 144 ms and done
  at 160; ShowingAnimationTime = 32 is done at 32; a StyleOverride token is this popover's own
  theme value. }
procedure TTyPopoverComponentTest.TestTimesComeFromOptionsThenTheTheme;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  P := TPopAccess(NewPopover);
  try
    g := P.BeginShowing(CAnchor, CWork, 96);
    P.ArmShowAnimation(g, 96);
    P.AdvanceAnimation(144);
    AssertTrue('the theme''s 160 ms: still running at 144', P.Animating);
    P.AdvanceAnimation(16);
    AssertFalse('done at 160', P.Animating);
    P.AnimationOptions.ShowingAnimationTime := 32;
    P.ArmShowAnimation(g, 96);
    P.AdvanceAnimation(31);
    AssertTrue('the option''s 32 ms: running at 31', P.Animating);
    P.AdvanceAnimation(1);
    AssertFalse('done at 32', P.Animating);
    P.AnimationOptions.ShowingAnimationTime := -1;
    P.StyleOverride := '--popover-show-duration: 48; --popover-move-distance: 20px;';
    P.ArmShowAnimation(g, 96);
    AssertEquals('the override''s move distance', g.Frame.Top + 20, P.Win.Top);
    P.AdvanceAnimation(47);
    AssertTrue('the override''s 48 ms: running at 47', P.Animating);
    P.AdvanceAnimation(1);
    AssertFalse('done at 48', P.Animating);
  finally
    P.Free;
  end;
end;

{ TestShowDuringTheFadeOutTurnsItBack
  A Show for the same place while the popup is fading out: it turns round from the opacity it
  had reached -- no jump to 0, no flash to 255 -- and since it never went away there is no
  OnHide (and the content never left). }
procedure TTyPopoverComponentTest.TestShowDuringTheFadeOutTurnsItBack;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
  a: Integer;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  P := TPopAccess(NewPopover);
  try
    P.Drive := True;
    P.OnHide := @HandleHide;
    g := P.BeginShowing(CAnchor, CWork, 96);
    P.ArmShowAnimation(g, 96);
    P.AdvanceAnimation(160);
    P.Hide;
    P.AdvanceAnimation(40);
    a := P.Win.AlphaBlendValue;
    AssertTrue('part way out', (a > 0) and (a < 255));
    AssertTrue('turned back', P.TurnBackHide(CAnchor, CWork, 96));
    AssertTrue('up again', P.Showing);
    AssertEquals('from where it was: no jump', a, P.Win.AlphaBlendValue);
    P.AdvanceAnimation(16);
    AssertTrue('and climbing', P.Win.AlphaBlendValue > a);
    P.AdvanceAnimation(160);
    AssertFalse('settled', P.Animating);
    AssertFalse('opaque again', P.Win.AlphaBlend);
    AssertEquals('the dismissal never completed: no OnHide', 0, FHidden);
    AssertTrue('the content never left', FPanel.Parent <> FForm);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestShowElsewhereDuringTheFadeOutFinishesItFirst;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  P := TPopAccess(NewPopover);
  try
    P.Drive := True;
    P.OnHide := @HandleHide;
    g := P.BeginShowing(CAnchor, CWork, 96);
    P.ArmShowAnimation(g, 96);
    P.AdvanceAnimation(160);
    P.Hide;
    P.AdvanceAnimation(40);
    // Somewhere else: the old dismissal completes first (its OnHide, its content home), and
    // the caller goes on to a fresh show.
    AssertFalse('not turned back', P.TurnBackHide(Rect(600, 400, 680, 424), CWork, 96));
    AssertEquals('the old dismissal''s OnHide', 1, FHidden);
    AssertSame('its content home', FForm, FPanel.Parent);
    AssertFalse('nothing running', P.Animating);
    AssertFalse('opacity reset', P.Win.AlphaBlend);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestAnimationsOffMidFadeFinishesNow;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  P := TPopAccess(NewPopover);
  try
    P.Drive := True;
    P.OnHide := @HandleHide;
    g := P.BeginShowing(CAnchor, CWork, 96);
    P.ArmShowAnimation(g, 96);
    P.AdvanceAnimation(160);
    P.Hide;
    P.AdvanceAnimation(20);
    P.AnimationsEnabled := False;
    AssertFalse('finished at once', P.Animating);
    AssertEquals('its OnHide', 1, FHidden);
    AssertSame('content home', FForm, FPanel.Parent);
    AssertFalse('not left half transparent', P.Win.AlphaBlend);
  finally
    P.Free;
  end;
end;

{ TestFreeingMidFadeSendsTheContentHome
  The popover is freed while its fade-out runs on a REAL timer. The content goes home (it
  belongs to the form), OnHide does not fire (a component going away is not a dismissal), and
  nothing reads the freed popover afterwards: its memory is poisoned and the message queue is
  pumped past a timer tick, so a timer left running into it would fault. }
procedure TTyPopoverComponentTest.TestFreeingMidFadeSendsTheContentHome;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
  t0: QWord;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    ':root { --popover-show-duration: 160; --popover-hide-duration: 5000; }'));
  P := TPopAccess(NewPopover);
  P.Drive := True;
  P.OnHide := @HandleHide;
  g := P.BeginShowing(CAnchor, CWork, 96);
  P.ArmShowAnimation(g, 96);
  P.AdvanceAnimation(160);
  P.Hide;
  AssertTrue('fading', P.Animating);
  BeginPoison;
  try
    P.Free;
    t0 := GetTickCount64;
    repeat
      Application.ProcessMessages;
      Sleep(5);
    until GetTickCount64 - t0 > 80;
  finally
    EndPoison;
  end;
  AssertSame('the content is home', FForm, FPanel.Parent);
  AssertEquals('original bounds', CPanelL, FPanel.Left);
  AssertEquals('destroying is not a dismissal: no OnHide', 0, FHidden);
end;

{ TestFreeingWhileUpDoesNotStartAFade
  Freed while up (and with a window that could fade): the destructor's Hide must not start a
  fade-out that outlives the component -- the content goes home inside the Free. }
procedure TTyPopoverComponentTest.TestFreeingWhileUpDoesNotStartAFade;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  P := TPopAccess(NewPopover);
  P.Drive := True;
  g := P.BeginShowing(CAnchor, CWork, 96);
  P.ArmShowAnimation(g, 96);
  P.AdvanceAnimation(40);
  AssertTrue('mid-show', P.Animating);
  P.Free;
  AssertSame('the content is home', FForm, FPanel.Parent);
  AssertFalse('hidden again, as it was', FPanel.Visible);
end;

const
  { D3: a target well inside the work area. }
  CTarget: TRect = (Left: 100; Top: 100; Right: 500; Bottom: 400);

procedure TTyPopoverComponentTest.TestFlyoutDefaults;
var
  P: TTyPopover;
begin
  P := TTyPopover.Create(nil);
  try
    AssertFalse('the bubble by default', P.FlyoutPanel.Active);
    AssertTrue('top edge by default, as DevExpress''s', P.FlyoutPanel.Align = fpaTop);
  finally
    P.Free;
  end;
end;

{ TestFlyoutSpansTheTargetEdge
  Each edge: the panel lies inside the target along it, as long as that edge, as thick as the
  content's designed size in its padding -- with no arrow strip in the thickness. }
procedure TTyPopoverComponentTest.TestFlyoutSpansTheTargetEdge;
var
  P: TTyPopover;
  g: TTyPopoverGeometry;
  thickV, thickH: Integer;
begin
  FCtl.LoadThemeCss(ThemeCss);
  P := NewPopover;
  try
    P.FlyoutPanel.Active := True;
    thickV := CPadT + CContentH + CPadB;   // 120
    thickH := CPadL + CContentW + CPadR;   // 224
    P.FlyoutPanel.Align := fpaTop;
    g := P.GeometryIn(CTarget, Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertTrue('top', EqualRect(Rect(100, 100, 500, 100 + thickV), g.Frame));
    AssertFalse('never flips', g.Flipped);
    P.FlyoutPanel.Align := fpaBottom;
    g := P.GeometryIn(CTarget, Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertTrue('bottom', EqualRect(Rect(100, 400 - thickV, 500, 400), g.Frame));
    P.FlyoutPanel.Align := fpaLeft;
    g := P.GeometryIn(CTarget, Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertTrue('left', EqualRect(Rect(100, 100, 100 + thickH, 400), g.Frame));
    P.FlyoutPanel.Align := fpaRight;
    g := P.GeometryIn(CTarget, Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertTrue('right', EqualRect(Rect(500 - thickH, 100, 500, 400), g.Frame));
    // The length follows the target, not the content.
    P.FlyoutPanel.Align := fpaTop;
    g := P.GeometryIn(Rect(100, 100, 900, 400), Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertEquals('a wider target, a longer panel', 800, g.Frame.Right - g.Frame.Left);
  finally
    P.Free;
  end;
end;

{ TestFlyoutHasNoArrow
  ShowArrow stays True, yet the flyout has no arrow: no strip in the layout, and the frame's
  top rows -- where a bubble's strip would be -- are the body's fill, not the ground. }
procedure TTyPopoverComponentTest.TestFlyoutHasNoArrow;
var
  P: TPopAccess;
  L: TTyPopoverLayout;
  R: TBGRABitmap;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap,
    CThemeBlueSquare));
  P := TPopAccess(NewPopover);
  try
    P.FlyoutPanel.Active := True;
    AssertTrue('ShowArrow itself untouched', P.ShowArrow);
    L := P.LayoutIn(400, 120, TyFlyoutSide(fpaTop), 200, 96);
    AssertTrue('no arrow box', L.ArrowRect.Right <= L.ArrowRect.Left);
    AssertTrue('the body is the frame', EqualRect(Rect(0, 0, 400, 120), L.BodyRect));
    R := RenderOnSentinel(P, 400, 120, TyFlyoutSide(fpaTop), 200);
    try
      AssertTrue('body where a strip would be', IsThemeBlue(R.GetPixel(20, 3)));
      AssertTrue('and under where an apex would be', IsThemeBlue(R.GetPixel(200, 1)));
    finally
      R.Free;
    end;
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestFlyoutIgnoresPlacementAndOffBringsTheBubbleBack;
var
  P: TTyPopover;
  bubble, a, b, back: TTyPopoverGeometry;
begin
  FCtl.LoadThemeCss(ThemeCss);
  P := NewPopover;
  try
    bubble := P.GeometryIn(CTarget, Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    P.FlyoutPanel.Active := True;
    a := P.GeometryIn(CTarget, Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    P.Placement := ppTopRight;
    b := P.GeometryIn(CTarget, Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertTrue('Placement does not move a flyout', EqualRect(a.Frame, b.Frame));
    P.Placement := ppBottom;
    P.FlyoutPanel.Active := False;
    back := P.GeometryIn(CTarget, Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertTrue('off again: the bubble, exactly', EqualRect(bubble.Frame, back.Frame));
    AssertTrue('on the same side', bubble.Side = back.Side);
    AssertEquals('pointing at the same place', bubble.TipX, back.TipX);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestFlyoutStretchesTheContentAlongTheEdge;
var
  P: TPopAccess;
begin
  FCtl.LoadThemeCss(ThemeCss);
  P := TPopAccess(NewPopover);
  try
    P.FlyoutPanel.Active := True;
    P.BeginShowing(CTarget, Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    AssertEquals('stretched to the edge, inside the padding', 400 - CPadL - CPadR, FPanel.Width);
    AssertEquals('its designed thickness', CContentH, FPanel.Height);
    AssertEquals('no strip above it', CPadT, FPanel.Top);
    P.Hide;
    AssertEquals('and home at its own size', CContentW, FPanel.Width);
  finally
    P.Free;
  end;
end;

procedure TTyPopoverComponentTest.TestFlyoutMovesInFromItsEdge;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  P := TPopAccess(NewPopover);
  try
    P.FlyoutPanel.Active := True;
    P.FlyoutPanel.Align := fpaTop;
    g := P.BeginShowing(CTarget, Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    P.ArmShowAnimation(g, 96);
    AssertEquals('starts out of the top edge', g.Frame.Top - 8, P.Win.Top);
    P.AdvanceAnimation(160);
    AssertEquals('lands on the edge', g.Frame.Top, P.Win.Top);
    P.FlyoutPanel.Align := fpaRight;
    g := P.GeometryIn(CTarget, Rect(CWorkL, CWorkT, CWorkR, CWorkB), 96);
    P.ArmShowAnimation(g, 96);
    AssertEquals('starts out of the right edge', g.Frame.Left + 8, P.Win.Left);
  finally
    P.Free;
  end;
end;

{ ============================== TTyPopoverDismissTest ============================== }

procedure TTyPopoverDismissTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(ThemeCss);
  FForm := TForm.CreateNew(nil);
  FPanel := TWinControl.Create(FForm);
  FPanel.Parent := FForm;
  FPanel.SetBounds(CPanelL, CPanelT, CContentW, CContentH);
  FPanel.Visible := False;
  FButton := TWinControl.Create(FForm);
  FButton.Parent := FForm;
  FButton.SetBounds(100, 100, 80, 24);
  FOther := TWinControl.Create(FForm);
  FOther.Parent := FForm;
  FOther.SetBounds(400, 300, 80, 24);
  FPop := TPopAccess.Create(nil);
  FPop.Controller := FCtl;
  FPop.Content := FPanel;
  FPop.Target := FButton;
  FPop.OnHide := @HandleHide;
  FHidden := 0;
  FReasonInOnHide := phrCode;
end;

procedure TTyPopoverDismissTest.TearDown;
begin
  FPop.Free;
  FForm.Free;
  FCtl.Free;
end;

procedure TTyPopoverDismissTest.HandleHide(Sender: TObject);
begin
  Inc(FHidden);
  FReasonInOnHide := FPop.HideReason;
end;

procedure TTyPopoverDismissTest.ToggleClick(Sender: TObject);
begin
  // BeginShowing stands in for Show: the headless runner cannot put the window up.
  if FPop.Showing then
    FPop.Hide
  else
    TPopAccess(FPop).BeginShowing(CAnchor, CWork, 96);
end;

procedure TTyPopoverDismissTest.ShowIt;
begin
  TPopAccess(FPop).BeginShowing(CAnchor, CWork, 96);
end;

procedure TTyPopoverDismissTest.Deactivate;
var
  w: TForm;
begin
  // What LCL does when another form takes the focus: the window's OnDeactivate.
  w := TPopAccess(FPop).Win;
  AssertTrue('the window listens for its deactivation', Assigned(w.OnDeactivate));
  w.OnDeactivate(w);
end;

procedure TTyPopoverDismissTest.PressEscape;
var
  k: Word;
begin
  k := VK_ESCAPE;
  TFormAccess(TPopAccess(FPop).Win).KeyDown(k, []);
end;

procedure TTyPopoverDismissTest.Pump(AMs: Integer);
var
  t0: QWord;
begin
  t0 := GetTickCount64;
  repeat
    Application.ProcessMessages;
    Sleep(5);
  until GetTickCount64 - t0 > QWord(AMs);
end;

{ TestPressElsewhereDismissesAtOnce
  The rule that was always there, and the contrast for every test below: the window loses the
  activation with the pointer somewhere else, and the popover is down before the call returns. }
procedure TTyPopoverDismissTest.TestPressElsewhereDismissesAtOnce;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt;
  P.PressOn := FOther;
  Deactivate;
  AssertFalse('down at once', P.Showing);
  AssertEquals('its OnHide', 1, FHidden);
  AssertTrue('a click away', P.HideReason = phrClickOutside);
  AssertFalse('nothing left waiting', P.PressWaiting);
  AssertSame('the content is home', FForm, FPanel.Parent);
end;

{ TestPressOnTheTargetIsNotAnOutsideClick
  The same deactivation with the pointer pressed on Target: the press belongs to the Target,
  so the popover is still up -- and still holds its content -- when the Target sees it. }
procedure TTyPopoverDismissTest.TestPressOnTheTargetIsNotAnOutsideClick;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt;
  P.PressOn := FButton;
  Deactivate;
  AssertTrue('still up for the Target to see', P.Showing);
  AssertEquals('no OnHide', 0, FHidden);
  AssertTrue('the press waits to be settled', P.PressWaiting);
  AssertTrue('the content stays in the popup', FPanel.Parent <> FForm);
end;

{ TestTheTargetsClickClosesItAndItStaysClosed
  The toggle: the Target's OnClick finds the popover showing and hides it; settling the press
  afterwards changes nothing; and the next click opens it. One OnHide, and the reason is the
  handler's Hide, not a click away. }
procedure TTyPopoverDismissTest.TestTheTargetsClickClosesItAndItStaysClosed;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt;
  P.PressOn := FButton;
  Deactivate;
  ToggleClick(FButton);
  AssertFalse('the click on its own trigger closed it', P.Showing);
  AssertEquals('one OnHide', 1, FHidden);
  AssertTrue('hidden by the handler', P.HideReason = phrCode);
  AssertFalse('the handler answered the press', P.PressWaiting);
  Deactivate;   // a window going down may report its deactivation once more
  AssertFalse('a hidden popover holds no press', P.PressWaiting);
  P.SettleTargetPress;
  P.TargetPressTick;
  P.TargetPressTick;
  AssertFalse('and it stays closed', P.Showing);
  AssertEquals('still one OnHide', 1, FHidden);
  AssertTrue('nor is that a second dismissal with a reason of its own', P.HideReason = phrCode);
  AssertSame('the content is home', FForm, FPanel.Parent);
  ToggleClick(FButton);
  AssertTrue('the next click opens it', P.Showing);
end;

{ TestAnUntouchedPopoverDismissesWhenTheClickIsOver
  The Target is only an anchor: its click does nothing to the popover, the window does not get
  the activation back, and so the press was a click away after all -- once it is settled. }
procedure TTyPopoverDismissTest.TestAnUntouchedPopoverDismissesWhenTheClickIsOver;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt;
  P.PressOn := FButton;
  Deactivate;
  AssertTrue('up until the click is over', P.Showing);
  P.SettleTargetPress;
  AssertFalse('then it goes, like any click away', P.Showing);
  AssertEquals('one OnHide', 1, FHidden);
  AssertTrue('the reason OnHide saw', FReasonInOnHide = phrClickOutside);
  AssertTrue('and the one that stays', P.HideReason = phrClickOutside);
  AssertFalse('settled', P.PressWaiting);
  P.SettleTargetPress;
  AssertEquals('settling twice adds nothing', 1, FHidden);
end;

{ TestShownAgainByTheTargetItStays
  The Target's handler shows the popover again (an "open" button rather than a toggle). That
  answers the press: settling it does not take the popover down, active window or not. }
procedure TTyPopoverDismissTest.TestShownAgainByTheTargetItStays;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt;
  P.PressOn := FButton;
  Deactivate;
  ShowIt;
  AssertFalse('a Show answers the press', P.PressWaiting);
  P.Active := False;
  P.SettleTargetPress;
  P.TargetPressTick;
  P.TargetPressTick;
  AssertTrue('it stays', P.Showing);
  AssertEquals('no OnHide', 0, FHidden);
end;

{ TestActiveAgainItStaysAndCanStillBeDismissed
  Nothing hid or showed it, but its window has the activation again when the click is over
  (the handler put the focus into the content): it stays -- and, being active, the next click
  away still takes it down. The same settle with the window inactive is the previous test's
  dismissal, so it is the activation that decides. }
procedure TTyPopoverDismissTest.TestActiveAgainItStaysAndCanStillBeDismissed;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt;
  P.PressOn := FButton;
  Deactivate;
  P.Active := True;
  P.SettleTargetPress;
  AssertTrue('active again: it stays', P.Showing);
  AssertEquals('no OnHide', 0, FHidden);
  AssertFalse('settled', P.PressWaiting);
  P.Active := False;
  P.PressOn := FOther;
  Deactivate;
  AssertFalse('the next click away dismisses it', P.Showing);
  AssertEquals('one OnHide', 1, FHidden);
end;

{ TestWithoutATargetEveryDeactivationDismisses
  No Target (a popover shown at a rect): nothing is exempt, wherever the pointer is -- exactly
  as before. With the Target set, the same pointer keeps it up. }
procedure TTyPopoverDismissTest.TestWithoutATargetEveryDeactivationDismisses;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.PressAnywhere := True;
  P.Target := nil;
  ShowIt;
  Deactivate;
  AssertFalse('no Target: down at once', P.Showing);
  AssertEquals('its OnHide', 1, FHidden);
  AssertFalse('nothing waiting', P.PressWaiting);
  P.Target := FButton;
  ShowIt;
  Deactivate;
  AssertTrue('with the Target the same press keeps it up', P.Showing);
end;

{ TestCloseOnClickOutsideOffNothingDismisses
  A "must answer" popover: no deactivation takes it down, on the Target or off it, and no
  press is left waiting to take it down later. Switched off while a press waits, the settle
  leaves it up too. }
procedure TTyPopoverDismissTest.TestCloseOnClickOutsideOffNothingDismisses;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.CloseOnClickOutside := False;
  ShowIt;
  P.PressOn := FOther;
  Deactivate;
  AssertTrue('a click away leaves it up', P.Showing);
  P.PressOn := FButton;
  Deactivate;
  AssertTrue('so does one on the Target', P.Showing);
  AssertFalse('and nothing waits', P.PressWaiting);
  P.SettleTargetPress;
  P.TargetPressTick;
  P.TargetPressTick;
  AssertTrue('still up', P.Showing);
  AssertEquals('no OnHide', 0, FHidden);

  P.CloseOnClickOutside := True;
  Deactivate;
  AssertTrue('a press waits', P.PressWaiting);
  P.CloseOnClickOutside := False;
  P.SettleTargetPress;
  AssertTrue('switched off meanwhile: it stays', P.Showing);
  AssertEquals('no OnHide', 0, FHidden);
end;

{ TestHideReasonNamesEachWayOfHiding
  Three dismissals in a row, each by a different way, each read inside OnHide and afterwards. }
procedure TTyPopoverDismissTest.TestHideReasonNamesEachWayOfHiding;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt;
  P.PressOn := FOther;
  Deactivate;
  AssertEquals('hidden', 1, FHidden);
  AssertTrue('click away, inside OnHide', FReasonInOnHide = phrClickOutside);
  AssertTrue('click away, afterwards', P.HideReason = phrClickOutside);

  ShowIt;
  PressEscape;
  AssertEquals('hidden', 2, FHidden);
  AssertTrue('Escape, inside OnHide', FReasonInOnHide = phrEscape);
  AssertTrue('Escape, afterwards', P.HideReason = phrEscape);

  ShowIt;
  P.Hide;
  AssertEquals('hidden', 3, FHidden);
  AssertTrue('Hide, inside OnHide', FReasonInOnHide = phrCode);
  AssertTrue('Hide, afterwards', P.HideReason = phrCode);

  P.Hide;
  AssertEquals('a Hide on a hidden popover is not a dismissal', 3, FHidden);
end;

{ TestHideReasonIsTheOneThatStartedTheFade
  With a fade-out the reason is known as soon as Showing drops, and it is the one OnHide sees
  when the fade ends -- a Hide called meanwhile does not rename a dismissal already under way. }
procedure TTyPopoverDismissTest.TestHideReasonIsTheOneThatStartedTheFade;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  P := TPopAccess(FPop);
  P.Drive := True;
  g := P.BeginShowing(CAnchor, CWork, 96);
  P.ArmShowAnimation(g, 96);
  P.AdvanceAnimation(160);
  P.PressOn := FOther;
  Deactivate;
  AssertFalse('Showing drops at once', P.Showing);
  AssertTrue('fading out', P.Animating);
  AssertEquals('no OnHide yet', 0, FHidden);
  AssertTrue('the reason is already there', P.HideReason = phrClickOutside);
  P.Hide;
  P.AdvanceAnimation(80);
  AssertEquals('OnHide once, at the end', 1, FHidden);
  AssertTrue('the reason that started it', FReasonInOnHide = phrClickOutside);

  // And the other way round: a Hide's fade is not renamed by Escape.
  g := P.BeginShowing(CAnchor, CWork, 96);
  P.ArmShowAnimation(g, 96);
  P.AdvanceAnimation(160);
  P.Hide;
  PressEscape;
  P.AdvanceAnimation(80);
  AssertEquals('the second dismissal', 2, FHidden);
  AssertTrue('hidden by code', FReasonInOnHide = phrCode);
end;

procedure TTyPopoverDismissTest.TestEscapeDismissesOnlyWhenAllowed;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.CloseOnEscape := False;
  ShowIt;
  PressEscape;
  AssertTrue('Escape switched off: it stays', P.Showing);
  AssertEquals('no OnHide', 0, FHidden);
  P.CloseOnEscape := True;
  PressEscape;
  AssertFalse('Escape takes it down', P.Showing);
  AssertEquals('one OnHide', 1, FHidden);
  AssertTrue('by Escape', P.HideReason = phrEscape);
end;

{ TestButtonUpSettlesAfterTheClickNotInsideIt
  The wiring that settles a press in a running application: LCL announces every mouse message
  before the control gets it. A move or a button going down settles nothing; a button coming
  up -- any button, whichever control the widgetset names -- does, but only once that message
  has been handled, because the click fires inside it. Held is on throughout, so it is not
  the timer that settles. }
procedure TTyPopoverDismissTest.TestButtonUpSettlesAfterTheClickNotInsideIt;
const
  CUps: array[0..3] of Cardinal = (LM_LBUTTONUP, LM_RBUTTONUP, LM_MBUTTONUP, LM_XBUTTONUP);
  CDowns: array[0..3] of Cardinal = (LM_LBUTTONDOWN, LM_RBUTTONDOWN, LM_MBUTTONDOWN,
    LM_XBUTTONDOWN);
var
  P: TPopAccess;
  i: Integer;
  tag: string;
begin
  P := TPopAccess(FPop);
  P.Held := True;
  P.PressOn := FButton;
  for i := 0 to High(CUps) do
  begin
    tag := Format('button %d: ', [i]);
    FHidden := 0;
    ShowIt;
    Deactivate;
    AnnounceInput(FButton, LM_MOUSEMOVE);
    AnnounceInput(FButton, CDowns[i]);
    Application.ProcessMessages;
    AssertTrue(tag + 'a move and a button down settle nothing', P.Showing);
    AssertTrue(tag + 'still waiting', P.PressWaiting);
    AnnounceInput(FForm, CUps[i]);
    AssertTrue(tag + 'not inside the notification: the click is not delivered yet', P.Showing);
    AssertTrue(tag + 'still waiting', P.PressWaiting);
    Application.ProcessMessages;
    AssertFalse(tag + 'settled once the message is done', P.Showing);
    AssertEquals(tag + 'one OnHide', 1, FHidden);
    AssertTrue(tag + 'a click away', P.HideReason = phrClickOutside);
    AssertFalse(tag + 'nothing waiting', P.PressWaiting);
  end;
end;

{ TestButtonUpThenTheToggleHidesOnce
  The whole toggle in the order a running application sees it: deactivation, the button-up
  announcement, the Target's OnClick, then the queue. One OnHide, by the handler. }
procedure TTyPopoverDismissTest.TestButtonUpThenTheToggleHidesOnce;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.Held := True;
  ShowIt;
  P.PressOn := FButton;
  Deactivate;
  AnnounceInput(FButton, LM_LBUTTONUP);
  ToggleClick(FButton);
  Application.ProcessMessages;
  AssertFalse('closed', P.Showing);
  AssertEquals('one OnHide', 1, FHidden);
  AssertTrue('by the handler', P.HideReason = phrCode);
  // The popover no longer listens: a later button-up is nobody's business.
  ShowIt;
  AnnounceInput(FButton, LM_LBUTTONUP);
  Application.ProcessMessages;
  AssertTrue('a click that deactivated nothing settles nothing', P.Showing);
end;

{ TestTicksSettleOnceTheButtonsStayUp
  The safety net for a press whose button-up never reaches LCL: the popover polls the buttons.
  Nothing settles while one is down, nor on the first tick that sees them up (its click may
  not be delivered yet); a button seen down again starts that over. }
procedure TTyPopoverDismissTest.TestTicksSettleOnceTheButtonsStayUp;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt;
  P.PressOn := FButton;
  // An earlier press, answered after one tick had seen the buttons up, leaves nothing over.
  Deactivate;
  P.TargetPressTick;
  ShowIt;
  Deactivate;
  P.TargetPressTick;
  AssertTrue('a new press waits its own two ticks', P.Showing);
  ShowIt;

  P.Held := True;
  Deactivate;
  P.TargetPressTick;
  P.TargetPressTick;
  P.TargetPressTick;
  AssertTrue('held: nothing settles', P.Showing);
  P.Held := False;
  P.TargetPressTick;
  AssertTrue('up for one tick: not yet', P.Showing);
  P.Held := True;
  P.TargetPressTick;
  P.Held := False;
  P.TargetPressTick;
  AssertTrue('down again in between: the wait starts over', P.Showing);
  P.TargetPressTick;
  AssertFalse('up for two ticks: settled', P.Showing);
  AssertEquals('one OnHide', 1, FHidden);
  AssertTrue('a click away', P.HideReason = phrClickOutside);
  AssertFalse('nothing waiting', P.PressWaiting);
end;

{ TestTheTimerRunsWhileAPressWaits
  The polling is really running: with no button-up announced and the buttons up, a waiting
  press is settled by the popover's own timer. With a button held it waits however long. }
procedure TTyPopoverDismissTest.TestTheTimerRunsWhileAPressWaits;
var
  P: TPopAccess;
  t0: QWord;
begin
  P := TPopAccess(FPop);
  ShowIt;
  P.PressOn := FButton;
  P.Held := True;
  Deactivate;
  Pump(250);
  AssertTrue('held: the timer settles nothing', P.Showing);
  P.Held := False;
  t0 := GetTickCount64;
  while P.PressWaiting and (GetTickCount64 - t0 < 3000) do
    Pump(20);
  AssertFalse('the timer settled it', P.PressWaiting);
  AssertFalse('as a click away', P.Showing);
  AssertEquals('one OnHide', 1, FHidden);

  // And the next press gets the timer too: settling the first one stopped it.
  ShowIt;
  Deactivate;
  t0 := GetTickCount64;
  while P.PressWaiting and (GetTickCount64 - t0 < 3000) do
    Pump(20);
  AssertFalse('the timer settled the second press', P.PressWaiting);
  AssertEquals('a second OnHide', 2, FHidden);
end;

{ TestShowDuringTheFadeOutTakesTheActivationBack
  A quick second click on a toggle: the first click's Hide is still fading out when the
  second one calls Show. The popup turns round where it is -- and since the press on Target
  took the activation from its window before the fade began, the Show gives it back. Without
  that the popover would be up, inactive, and out of reach of any click away.
  This is ShowAt itself, with the work area and PPI it uses, so the turn-round is the same
  place and no window is ever put up; a Hide that finished (no fade) would be a fresh show
  instead, which the Visible check rules out. }
procedure TTyPopoverDismissTest.TestShowDuringTheFadeOutTakesTheActivationBack;
var
  P: TPopAccess;
  g: TTyPopoverGeometry;
  ppi: Integer;
begin
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  P := TPopAccess(FPop);
  P.Drive := True;
  ppi := Screen.PixelsPerInch;
  if ppi <= 0 then ppi := 96;
  g := P.BeginShowing(CAnchor, TyPopupWorkArea(CAnchor), ppi);
  P.ArmShowAnimation(g, ppi);
  P.AdvanceAnimation(160);
  P.PressOn := FButton;
  Deactivate;
  P.Hide;
  AssertTrue('fading out', P.Animating);
  AssertFalse('down for now', P.Showing);
  AssertEquals('a Hide activates nothing', 0, P.Activations);
  P.ShowAt(CAnchor);
  AssertTrue('turned round', P.Showing);
  AssertEquals('it never went away: no OnHide', 0, FHidden);
  AssertFalse('nor was a window put up', P.Win.Visible);
  AssertEquals('and the Show gave its window the activation back', 1, P.Activations);
end;

{ TestFreeingWithAPressWaitingLeavesNothingBehind
  Freed while a press waits: no OnHide, the content goes home, and neither the input handler,
  the queued settle nor the timer reaches the freed popover -- its memory is poisoned, so one
  that did would fault. }
procedure TTyPopoverDismissTest.TestFreeingWithAPressWaitingLeavesNothingBehind;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.Held := True;   // the timer settles nothing before the Free
  ShowIt;
  P.PressOn := FButton;
  Deactivate;
  Deactivate;   // the window came back and left again while the press waited
  AnnounceInput(FButton, LM_LBUTTONUP);   // a settle is queued
  AssertTrue('waiting', P.PressWaiting);
  BeginPoison;
  try
    FPop.Free;
    FPop := nil;
    AnnounceInput(FButton, LM_LBUTTONUP);
    Pump(150);
  finally
    EndPoison;
  end;
  AssertEquals('destroying is not a dismissal: no OnHide', 0, FHidden);
  AssertSame('the content is home', FForm, FPanel.Parent);
end;

procedure TTyPopoverDismissTest.TestTargetFreedMidPressStillSettles;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt;
  P.PressOn := FButton;
  Deactivate;
  FreeAndNil(FButton);
  AssertNull('the Target reference is dropped', P.Target);
  AssertTrue('still up', P.Showing);
  P.SettleTargetPress;
  AssertFalse('settled as a click away', P.Showing);
  AssertEquals('one OnHide', 1, FHidden);
end;

{ TestPointerIsOnAControlByItsScreenRect
  The popover's own answer to "is the pointer pressed on this control": the pointer is inside
  the control's screen rect, the control is visible, and the pointer is not on the popup's own
  window. The host has no handle, so its client origin is (0,0) and the child's screen rect is
  its bounds; the rects are laid around wherever the real pointer happens to be. }
procedure TTyPopoverDismissTest.TestPointerIsOnAControlByItsScreenRect;
var
  D: TPopDefaults;
  host, btn: TWinControl;
  loose: TGraphicControl;
  pos: TPoint;
begin
  host := TWinControl.Create(nil);
  D := TPopDefaults.Create(nil);
  try
    btn := TWinControl.Create(host);
    btn.Parent := host;
    D.Controller := FCtl;
    D.Target := btn;
    pos := Mouse.CursorPos;
    btn.SetBounds(pos.X - 4000, pos.Y - 4000, 8000, 8000);
    AssertTrue('the pointer is inside its rect', D.PointerPressedOn(btn));
    btn.SetBounds(pos.X + 9000, pos.Y - 4000, 8000, 8000);
    AssertFalse('the pointer is beside it', D.PointerPressedOn(btn));
    btn.SetBounds(pos.X - 4000, pos.Y - 4000, 8000, 8000);
    btn.Visible := False;
    AssertFalse('a hidden control is not under the pointer', D.PointerPressedOn(btn));
    btn.Visible := True;
    AssertTrue('visible again', D.PointerPressedOn(btn));
    // A flyout lies over its target: a pointer on the popup itself is not on the target.
    D.BeginShowing(CAnchor, CWork, 96);
    D.Win.SetBounds(pos.X - 4000, pos.Y - 4000, 8000, 8000);
    AssertFalse('the pointer is on the popup window', D.PointerPressedOn(btn));
    D.Win.SetBounds(pos.X + 9000, pos.Y - 4000, 100, 100);
    AssertTrue('the popup is elsewhere', D.PointerPressedOn(btn));
    AssertFalse('no control, no press', D.PointerPressedOn(nil));
    // A graphic control that is on no parent is nowhere on screen: no press, and no raise.
    loose := TGraphicControl.Create(nil);
    try
      loose.SetBounds(pos.X - 4000, pos.Y - 4000, 8000, 8000);
      AssertFalse('a control with no parent', D.PointerPressedOn(loose));
      loose.Parent := host;
      AssertTrue('the same control once it is on the host', D.PointerPressedOn(loose));
    finally
      loose.Free;
    end;
  finally
    D.Free;
    host.Free;
  end;
end;

{ ============================== TTyPopoverPassiveTest ============================== }

const
  { Where the pointer is put: on the anchor the popover stands at, on the popover itself (its
    frame is 28..252 x 128..256 below CAnchor), in the 4 px between them, and away from all. }
  COnTarget: TPoint = (X: 120; Y: 110);
  COnPopover: TPoint = (X: 60; Y: 200);
  CInGap: TPoint = (X: 120; Y: 126);
  CAway: TPoint = (X: 700; Y: 600);

{ The user goes to another application, as the widgetset reports it. LCL passes that on from an
  application that is active only, and it is not afterwards: what the desktop does meanwhile,
  where an earlier suite left a window on it, is no news to the tests that follow. }
procedure AppLosesTheUser;
begin
  Application.IntfAppActivate;
  Application.IntfAppDeactivate;
end;

{ The message loop for AMs milliseconds. }
procedure Pump720(AMs: Integer);
var
  t0: QWord;
begin
  t0 := GetTickCount64;
  repeat
    Application.ProcessMessages;
    Sleep(5);
  until GetTickCount64 - t0 > QWord(AMs);
end;

procedure TTyPopoverPassiveTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(ThemeCss(TyPopoverArrowSize, TyPopoverOffset, TyPopoverTitleGap, CBody,
    CAnimRoot));
  FForm := TForm.CreateNew(nil);
  FPanel := TWinControl.Create(FForm);
  FPanel.Parent := FForm;
  FPanel.SetBounds(CPanelL, CPanelT, CContentW, CContentH);
  FPanel.Visible := False;
  FInside := TWinControl.Create(FForm);
  FInside.Parent := FPanel;
  FInside.SetBounds(10, 10, 80, 24);
  FButton := TWinControl.Create(FForm);
  FButton.Parent := FForm;
  FButton.SetBounds(100, 100, 80, 24);
  FOther := TWinControl.Create(FForm);
  FOther.Parent := FForm;
  FOther.SetBounds(400, 300, 80, 24);
  FPop := TPopAccess.Create(nil);
  FPop.Controller := FCtl;
  FPop.Content := FPanel;
  FPop.Target := FButton;
  FPop.ActivateOnPopup := False;
  FPop.OnHide := @HandleHide;
  FHidden := 0;
  FReasonInOnHide := phrCode;
  AppLosesTheUser;
end;

procedure TTyPopoverPassiveTest.TearDown;
begin
  FPop.Free;
  FForm.Free;
  FCtl.Free;
end;

procedure TTyPopoverPassiveTest.HandleHide(Sender: TObject);
begin
  Inc(FHidden);
  FReasonInOnHide := TTyPopover(Sender).HideReason;
end;

procedure TTyPopoverPassiveTest.ShowIt(AX, AY: Integer);
begin
  TPopAccess(FPop).Pointer := Point(AX, AY);
  TPopAccess(FPop).BeginShowing(CAnchor, CWork, 96);
end;

procedure TTyPopoverPassiveTest.MoveTo(AX, AY: Integer);
begin
  TPopAccess(FPop).Pointer := Point(AX, AY);
  TPopAccess(FPop).WatchTick(50);
end;

procedure TTyPopoverPassiveTest.Wait(AMs: Integer);
begin
  while AMs > 0 do
  begin
    TPopAccess(FPop).WatchTick(50);
    Dec(AMs, 50);
  end;
end;

function TTyPopoverPassiveTest.SendKey(AKey: Word; AShift: TShiftState): Word;
begin
  Result := AKey;
  Application.NotifyKeyDownHandler(FOther, Result, AShift);
end;

{ TestDefaultsAndStreaming
  Both properties are there to be set in the Object Inspector, and a form made before them
  neither says nor sees anything of them. }
procedure TTyPopoverPassiveTest.TestDefaultsAndStreaming;
var
  p, q: TTyPopover;
  bin, txt: TMemoryStream;
  s: string;

  function AsText(APopover: TTyPopover): string;
  begin
    bin.Clear;
    txt.Clear;
    bin.WriteComponent(APopover);
    bin.Position := 0;
    ObjectBinaryToText(bin, txt);
    SetString(Result, PChar(txt.Memory), txt.Size);
  end;

begin
  p := TTyPopover.Create(nil);
  q := TTyPopover.Create(nil);
  bin := TMemoryStream.Create;
  txt := TMemoryStream.Create;
  try
    AssertTrue('activated by default', p.ActivateOnPopup);
    AssertFalse('and the mouse may leave', p.CloseOnMouseLeave);
    s := AsText(p);
    AssertEquals('ActivateOnPopup is not written', 0, Pos('ActivateOnPopup', s));
    AssertEquals('nor is CloseOnMouseLeave', 0, Pos('CloseOnMouseLeave', s));
    p.ActivateOnPopup := False;
    p.CloseOnMouseLeave := True;
    s := AsText(p);
    AssertTrue('off is written', Pos('ActivateOnPopup = False', s) > 0);
    AssertTrue('on is written', Pos('CloseOnMouseLeave = True', s) > 0);
    bin.Position := 0;
    bin.ReadComponent(q);
    AssertFalse('off is read', q.ActivateOnPopup);
    AssertTrue('on is read', q.CloseOnMouseLeave);
  finally
    txt.Free;
    bin.Free;
    q.Free;
    p.Free;
  end;
end;

{ TestOnlyAnActivatedShowTakesTheActivation
  ShowAt itself, with the one step left out that puts the window on the desktop. }
procedure TTyPopoverPassiveTest.TestOnlyAnActivatedShowTakesTheActivation;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.NoWindow := True;
  P.ShowAt(CAnchor);
  AssertTrue('it is up', P.Showing);
  AssertEquals('its window was put up', 1, P.Shows);
  AssertTrue('passive', P.IsPassive);
  AssertEquals('and was not given the activation', 0, P.Activations);
  P.Hide;
  AssertFalse('down, it is neither', P.IsPassive);
  P.ActivateOnPopup := True;
  P.ShowAt(CAnchor);
  AssertFalse('the contrast: as ever', P.IsPassive);
  AssertEquals('activated', 1, P.Activations);
  P.Hide;
  P.ActivateOnPopup := False;
  P.ShowAt(CAnchor);
  P.ActivateOnPopup := True;
  P.ShowAt(CAnchor);
  AssertFalse('switched on while it is up, the next Show is as ever too', P.IsPassive);
  AssertEquals('activated again', 2, P.Activations);
end;

{ TestTurnedBackFromAFadeItStaysPassive
  A Show that catches the popover fading out: the fade turns round, and that activates a
  popover that is to be activated and leaves the other one as it was. }
procedure TTyPopoverPassiveTest.TestTurnedBackFromAFadeItStaysPassive;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.NoWindow := True;
  P.Drive := True;
  P.ShowAt(CAnchor);
  P.AdvanceAnimation(160);
  AnnounceInput(FOther, LM_LBUTTONDOWN);
  AssertFalse('setup: closed by a press', P.Showing);
  AssertTrue('setup: and fading', P.Animating);
  P.ShowAt(CAnchor);
  AssertTrue('up again', P.Showing);
  AssertEquals('by turning round', 1, P.Shows);
  AssertEquals('no OnHide', 0, FHidden);
  AssertTrue('passive', P.IsPassive);
  AssertEquals('not activated', 0, P.Activations);
  AnnounceInput(FOther, LM_LBUTTONDOWN);
  AssertFalse('and watching again', P.Showing);
  P.ActivateOnPopup := True;
  P.ShowAt(CAnchor);
  AssertTrue('up once more', P.Showing);
  AssertEquals('by turning round', 1, P.Shows);
  AssertEquals('activated this time', 1, P.Activations);
  AssertFalse('and not passive', P.IsPassive);
end;

{ TestLosingAnActivationItNeverHadDoesNotCloseIt
  Where a widgetset activates the window all the same, the focus is put back at once and the
  window reports that it lost it. That is not the user clicking away. }
procedure TTyPopoverPassiveTest.TestLosingAnActivationItNeverHadDoesNotCloseIt;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt(CAway.X, CAway.Y);
  P.Win.OnDeactivate(P.Win);
  AssertTrue('it stays', P.Showing);
  AssertTrue('and is what it was', P.IsPassive);
end;

{ TestAPressAnywhereElseClosesIt
  Any button, also the second press of a double click and one on a window's own title bar.
  Moves and wheel turns are no press. }
procedure TTyPopoverPassiveTest.TestAPressAnywhereElseClosesIt;
const
  CDowns: array[0..6] of Cardinal = (LM_LBUTTONDOWN, LM_RBUTTONDOWN, LM_MBUTTONDOWN,
    LM_XBUTTONDOWN, LM_LBUTTONDBLCLK, LM_RBUTTONDBLCLK, LM_NCLBUTTONDOWN);
var
  i: Integer;
  tag: string;
begin
  for i := 0 to High(CDowns) do
  begin
    tag := Format('button %d: ', [i]);
    FHidden := 0;
    ShowIt(CAway.X, CAway.Y);
    AnnounceInput(FOther, LM_MOUSEMOVE);
    AnnounceInput(FOther, LM_MOUSEWHEEL);
    AnnounceInput(FOther, LM_LBUTTONUP);
    Application.ProcessMessages;
    AssertTrue(tag + 'no press yet', FPop.Showing);
    AnnounceInput(FOther, CDowns[i]);
    AssertFalse(tag + 'closed', FPop.Showing);
    AssertEquals(tag + 'one OnHide', 1, FHidden);
    AssertTrue(tag + 'a click away', FReasonInOnHide = phrClickOutside);
    AssertSame(tag + 'the content is home', FForm, FPanel.Parent);
  end;
  ShowIt(CAway.X, CAway.Y);
  AnnounceInput(FForm, LM_LBUTTONDOWN);
  AssertFalse('on the bare form', FPop.Showing);
end;

{ TestAnActivatedPopoverIsNotClosedByThePressItself
  An ordinary popover hears of a click away from its window's deactivation, as ever, and only
  from that: a press that takes nothing from it (a tool window that is not activated) leaves
  it up. }
procedure TTyPopoverPassiveTest.TestAnActivatedPopoverIsNotClosedByThePressItself;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.ActivateOnPopup := True;
  P.CloseOnMouseLeave := True;   // it is watched, but not for this
  P.Active := True;
  ShowIt(COnTarget.X, COnTarget.Y);
  AnnounceInput(FOther, LM_LBUTTONDOWN);
  AssertTrue('it stays', P.Showing);
  AssertEquals('an Escape elsewhere is not its own', VK_ESCAPE, SendKey(VK_ESCAPE));
  AssertTrue('it still stays', P.Showing);
  P.Win.OnDeactivate(P.Win);
  AssertFalse('losing the activation closes it', P.Showing);
end;

procedure TTyPopoverPassiveTest.TestCloseOnClickOutsideOffAPressElsewhereLeavesIt;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.CloseOnClickOutside := False;
  ShowIt(CAway.X, CAway.Y);
  AnnounceInput(FOther, LM_LBUTTONDOWN);
  P.PressOn := FButton;
  AnnounceInput(FButton, LM_LBUTTONDOWN);
  AssertFalse('no press of the Target''s to wait for', P.PressWaiting);
  AppLosesTheUser;
  AssertTrue('it stays', P.Showing);
  AssertTrue('passive', P.IsPassive);
  AssertEquals('Escape is still a way out', 0, SendKey(VK_ESCAPE));
  AssertFalse('closed', P.Showing);
end;

{ TestAClickIntoItMakesItAnOrdinaryPopover
  The press in it activates it, before the control gets the press; from then on it closes when
  it loses the activation, and only then. }
procedure TTyPopoverPassiveTest.TestAClickIntoItMakesItAnOrdinaryPopover;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt(COnPopover.X, COnPopover.Y);
  AnnounceInput(FInside, LM_LBUTTONDOWN);
  AssertTrue('still up', P.Showing);
  AssertFalse('not passive any more', P.IsPassive);
  AssertEquals('activated', 1, P.Activations);
  P.Active := True;
  AnnounceInput(FInside, LM_LBUTTONUP);
  AnnounceInput(FPanel, LM_LBUTTONDOWN);
  AssertEquals('once', 1, P.Activations);
  AnnounceInput(FOther, LM_LBUTTONDOWN);
  AssertTrue('a press that does not deactivate it closes nothing', P.Showing);
  P.Win.OnDeactivate(P.Win);
  AssertFalse('a click away does', P.Showing);
  AssertTrue('as one', FReasonInOnHide = phrClickOutside);
end;

{ TestAKeyInItMakesItAnOrdinaryPopover
  The application put the focus into it (its shortcut for that, OnShow): a key that comes to
  the content says so. One that goes elsewhere does not. }
procedure TTyPopoverPassiveTest.TestAKeyInItMakesItAnOrdinaryPopover;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt(CAway.X, CAway.Y);
  AnnounceInput(FOther, CN_KEYDOWN);
  AssertTrue('typing elsewhere leaves it alone', P.Showing and P.IsPassive);
  AnnounceInput(FInside, CN_KEYDOWN);
  AssertTrue('up', P.Showing);
  AssertFalse('and ordinary', P.IsPassive);
  AssertEquals('it has the activation already', 0, P.Activations);
end;

{ TestFocusedByTheApplicationItBecomesAnOrdinaryPopover
  The same without a key: its window is found active. Not at the first look: some widgetsets
  activate a window as it is shown, and only give the activation back a moment later. }
procedure TTyPopoverPassiveTest.TestFocusedByTheApplicationItBecomesAnOrdinaryPopover;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt(CAway.X, CAway.Y);
  P.Active := True;
  P.WatchTick(50);
  P.Active := False;
  P.WatchTick(50);
  P.Active := True;
  P.WatchTick(50);
  AssertTrue('active for a moment: passive', P.IsPassive);
  P.WatchTick(50);
  AssertFalse('active and staying so', P.IsPassive);
  AssertTrue('up', P.Showing);
  P.Win.OnDeactivate(P.Win);
  AssertFalse('it closes like any other', P.Showing);
end;

{ TestAPressOnTheTargetIsTheTargets
  #296's rule: the Target's own handler finds the popover up and toggles it. }
procedure TTyPopoverPassiveTest.TestAPressOnTheTargetIsTheTargets;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt(COnTarget.X, COnTarget.Y);
  P.PressOn := FButton;
  P.Held := True;
  AnnounceInput(FButton, LM_LBUTTONDOWN);
  AssertTrue('up for the Target to see', P.Showing);
  AssertTrue('the press waits', P.PressWaiting);
  AnnounceInput(FButton, LM_LBUTTONUP);
  P.Hide;   // the Target's OnClick
  Application.ProcessMessages;
  AssertEquals('one OnHide', 1, FHidden);
  AssertTrue('the handler''s', FReasonInOnHide = phrCode);
  AssertFalse('nothing waits', P.PressWaiting);

  // A handler that shows it: it stays, passive as before.
  ShowIt(COnTarget.X, COnTarget.Y);
  AnnounceInput(FButton, LM_LBUTTONDOWN);
  AnnounceInput(FButton, LM_LBUTTONUP);
  ShowIt(COnTarget.X, COnTarget.Y);
  Application.ProcessMessages;
  AssertTrue('it stays', P.Showing and P.IsPassive);
  AnnounceInput(FOther, LM_LBUTTONDOWN);
  AssertTrue('the pointer is on the Target still, says the test', P.PressWaiting);
  P.PressOn := nil;
  ShowIt(COnTarget.X, COnTarget.Y);
  AnnounceInput(FOther, LM_LBUTTONDOWN);
  AssertFalse('and a press elsewhere still closes it', P.Showing);
end;

procedure TTyPopoverPassiveTest.TestAPressOnTheTargetThatDoesNothingClosesItAfterTheClick;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt(COnTarget.X, COnTarget.Y);
  P.PressOn := FButton;
  P.Held := True;
  AnnounceInput(FButton, LM_LBUTTONDOWN);
  Application.ProcessMessages;
  AssertTrue('up until the click is over', P.Showing);
  AnnounceInput(FButton, LM_LBUTTONUP);
  AssertTrue('the click is not delivered yet', P.Showing);
  Application.ProcessMessages;
  AssertFalse('then it goes', P.Showing);
  AssertEquals('one OnHide', 1, FHidden);
  AssertTrue('a click away', FReasonInOnHide = phrClickOutside);
end;

{ TestAPressOnTheToolButtonThatDroppedIt
  TTyToolButton.DropdownPopover, with no Target: the button closes it and does not open it
  again. }
procedure TTyPopoverPassiveTest.TestAPressOnTheToolButtonThatDroppedIt;
var
  P: TPopAccess;
  b: TToolCrack720;
begin
  P := TPopAccess(FPop);
  P.NoWindow := True;
  P.Target := nil;
  b := TToolCrack720.Create(FForm);
  b.Parent := FForm;
  b.SetBounds(300, 10, 60, 24);
  b.Style := tbsButtonDrop;
  b.DropdownPopover := P;
  P.ShowFor(b);
  AssertTrue('setup: up for the button', P.IsPassive and (P.ShownFor = b));
  P.PressOn := b;
  AnnounceInput(FForm, LM_LBUTTONDOWN);
  AssertTrue('up for the button to see', P.Showing and P.PressWaiting);
  b.MouseDown(mbLeft, [ssLeft], 5, 5);
  AnnounceInput(FForm, LM_LBUTTONUP);
  b.MouseUp(mbLeft, [], 5, 5);
  b.Click;
  Application.ProcessMessages;
  AssertFalse('the button closed it', P.Showing);
  AssertTrue('by its own doing', FReasonInOnHide = phrCode);
  AssertEquals('and did not open it again', 1, P.Shows);
end;

{ TestAnEscapeNobodyUsedClosesIt
  The keyboard is the focused control's. An Escape it has a use for never gets to the
  application's handlers; one that does closes the popover, which takes the key. }
procedure TTyPopoverPassiveTest.TestAnEscapeNobodyUsedClosesIt;
begin
  ShowIt(CAway.X, CAway.Y);
  AssertEquals('another key is let through', VK_RETURN, SendKey(VK_RETURN));
  AssertEquals('Shift+Escape too', VK_ESCAPE, SendKey(VK_ESCAPE, [ssShift]));
  AssertTrue('and nothing closed', FPop.Showing);
  AssertEquals('Escape is taken', 0, SendKey(VK_ESCAPE));
  AssertFalse('it closed', FPop.Showing);
  AssertTrue('for that reason', FReasonInOnHide = phrEscape);
  AssertEquals('the next one is the application''s', VK_ESCAPE, SendKey(VK_ESCAPE));

  FPop.CloseOnEscape := False;
  ShowIt(CAway.X, CAway.Y);
  AssertEquals('switched off, the key is let through', VK_ESCAPE, SendKey(VK_ESCAPE));
  AssertTrue('and the popover stays', FPop.Showing);
end;

{ TestAnEscapeInAnotherFormIsNotIts
  With CloseOnClickOutside off it stays up while the user works elsewhere. The keyboard is that
  form's then. What was opened from inside the popover is no other form. }
procedure TTyPopoverPassiveTest.TestAnEscapeInAnotherFormIsNotIts;
var
  other: TForm;
  there, c: TWinControl;
  inner: TPopAccess;

  function EscapeIn(AControl: TWinControl): Word;
  begin
    Result := VK_ESCAPE;
    Application.NotifyKeyDownHandler(AControl, Result, []);
  end;

begin
  FPop.CloseOnClickOutside := False;
  inner := nil;
  other := TForm.CreateNew(nil);
  try
    there := TWinControl.Create(other);
    there.Parent := other;
    ShowIt(CAway.X, CAway.Y);
    AssertEquals('the key is that form''s', VK_ESCAPE, EscapeIn(there));
    AssertTrue('and the popover stays', FPop.Showing);
    Application.ModalStarted;
    try
      AssertEquals('under a dialog no key is meant for it', VK_ESCAPE, EscapeIn(FOther));
    finally
      Application.ModalFinished;
    end;
    AssertEquals('in its own form it is taken', 0, EscapeIn(FOther));
    AssertFalse('closed', FPop.Showing);

    c := TWinControl.Create(FForm);
    c.Parent := FForm;
    inner := TPopAccess.Create(nil);
    inner.Controller := FCtl;
    inner.Content := c;
    inner.Target := FInside;
    inner.CloseOnEscape := False;
    ShowIt(CAway.X, CAway.Y);
    inner.BeginShowing(CAnchor, CWork, 96);
    AssertEquals('left over by what was opened from inside', 0, EscapeIn(c));
    AssertFalse('it is taken too', FPop.Showing);
  finally
    inner.Free;
    other.Free;
  end;
end;

procedure TTyPopoverPassiveTest.TestTheLastOneUpTakesTheEscape;
var
  second: TPopAccess;
begin
  second := TPopAccess.Create(nil);
  try
    second.Controller := FCtl;
    second.Target := FOther;
    second.ActivateOnPopup := False;
    ShowIt(CAway.X, CAway.Y);
    second.BeginShowing(CAnchor, CWork, 96);
    SendKey(VK_ESCAPE);
    AssertFalse('the last one up closes', second.Showing);
    AssertTrue('and only that', FPop.Showing);
    SendKey(VK_ESCAPE);
    AssertFalse('then the other', FPop.Showing);
  finally
    second.Free;
  end;
end;

{ TestTheWindowsOwnEscapeAsksOnlyForOnesOverIt
  A popover that has the focus leaves its Escape to a passive one over it. Shift+Escape, which
  the passive one does not take, closes it as it always did; and a popover whose own has gone
  meanwhile is asked nothing. }
procedure TTyPopoverPassiveTest.TestTheWindowsOwnEscapeAsksOnlyForOnesOverIt;
var
  P, over, third: TPopAccess;

  function EscapeInWindow(APop: TPopAccess; AShift: TShiftState): Word;
  begin
    Result := VK_ESCAPE;
    TFormAccess(APop.Win).KeyDown(Result, AShift);
  end;

begin
  P := TPopAccess(FPop);
  P.ActivateOnPopup := True;
  over := TPopAccess.Create(nil);
  third := TPopAccess.Create(nil);
  try
    over.Controller := FCtl;
    over.Target := FInside;
    over.ActivateOnPopup := False;
    third.Controller := FCtl;
    third.Target := FOther;
    ShowIt(CAway.X, CAway.Y);
    over.BeginShowing(CAnchor, CWork, 96);
    AssertEquals('the key is left alone', VK_ESCAPE, EscapeInWindow(P, []));
    AssertTrue('nothing closed yet', P.Showing and over.Showing);
    AssertEquals('Shift+Escape is taken', 0, EscapeInWindow(P, [ssShift]));
    AssertFalse('closed', P.Showing);
    over.Hide;

    ShowIt(CAway.X, CAway.Y);
    over.BeginShowing(CAnchor, CWork, 96);
    third.BeginShowing(CAnchor, CWork, 96);
    BeginPoison;
    try
      FreeAndNil(FPop);
      AssertEquals('the third one takes its own', 0, EscapeInWindow(third, []));
    finally
      EndPoison;
    end;
    AssertFalse('closed', third.Showing);
  finally
    third.Free;
    over.Free;
  end;
end;

{ TestAPressInAnotherOneOpenedFromInside
  A second popover whose Target is in the first one's content belongs to it: a press there is
  not outside of the first. A press in the first is outside of the second. }
procedure TTyPopoverPassiveTest.TestAPressInAnotherOneOpenedFromInside;
var
  P, inner: TPopAccess;
  c, stranger: TWinControl;
begin
  P := TPopAccess(FPop);
  c := TWinControl.Create(FForm);
  c.Parent := FForm;
  c.SetBounds(0, 0, 50, 20);
  inner := TPopAccess.Create(nil);
  try
    inner.Controller := FCtl;
    inner.Content := c;
    inner.Target := FInside;
    inner.ActivateOnPopup := False;
    ShowIt(CAway.X, CAway.Y);
    inner.BeginShowing(CAnchor, CWork, 96);
    AnnounceInput(c, LM_LBUTTONDOWN);
    AssertFalse('the inner one takes the click', inner.IsPassive);
    AssertTrue('the outer one is up', P.Showing);
    AssertTrue('and left alone', P.IsPassive);
    AssertEquals('not activated', 0, P.Activations);
    inner.Hide;

    inner.BeginShowing(CAnchor, CWork, 96);
    AnnounceInput(FInside, LM_LBUTTONDOWN);
    AssertFalse('a press in the outer one closes the inner', inner.Showing);
    AssertFalse('and is the outer one''s', P.IsPassive);
    P.Hide;

    // The contrast: a popover that has nothing to do with it.
    stranger := FOther;
    inner.Target := stranger;
    ShowIt(CAway.X, CAway.Y);
    inner.BeginShowing(CAnchor, CWork, 96);
    AnnounceInput(c, LM_LBUTTONDOWN);
    AssertFalse('a press in it is outside', P.Showing);
  finally
    inner.Free;
  end;
end;

{ TestShownAgainWithTheUserInItItKeepsTheFocus
  Show of a popover the user has clicked into (the application follows a caret with it, say):
  the user stays in it. The window has to be up for that: one that is hidden may still be on
  record as the last one that had the focus, and is shown passive all the same. }
procedure TTyPopoverPassiveTest.TestShownAgainWithTheUserInItItKeepsTheFocus;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.Active := True;
  ShowIt(CAway.X, CAway.Y);
  AssertTrue('a window that is not up has no user in it', P.IsPassive);
end;

procedure TTyPopoverPassiveTest.TestTheApplicationGoingAwayClosesIt;
begin
  ShowIt(CAway.X, CAway.Y);
  AppLosesTheUser;
  AssertFalse('closed', FPop.Showing);
  AssertTrue('the user turned elsewhere', FReasonInOnHide = phrClickOutside);
end;

{ TestADialogOfTheSystemClosesIt
  A message box takes the activation from the form, and is no form itself: LCL only counts it.
  One that is up already when the popover opens (over a modal form) is not news. }
procedure TTyPopoverPassiveTest.TestADialogOfTheSystemClosesIt;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  ShowIt(CAway.X, CAway.Y);
  Application.ModalStarted;
  try
    P.WatchTick(50);
    AssertFalse('closed', P.Showing);
    AssertTrue('the user turned elsewhere', FReasonInOnHide = phrClickOutside);
    ShowIt(CAway.X, CAway.Y);
    Wait(200);
    AssertTrue('shown over it, it stays', P.Showing);
    P.Hide;
  finally
    Application.ModalFinished;
  end;
  P.CloseOnClickOutside := False;
  ShowIt(CAway.X, CAway.Y);
  Application.ModalStarted;
  try
    Wait(200);
    AssertTrue('with CloseOnClickOutside off it stays', P.Showing);
  finally
    Application.ModalFinished;
  end;
end;

procedure TTyPopoverPassiveTest.TestTheTargetFreedClosesIt;
var
  P: TPopAccess;
  c: TWinControl;
begin
  P := TPopAccess(FPop);
  ShowIt(CAway.X, CAway.Y);
  FreeAndNil(FButton);
  AssertFalse('put up at a rect: its Target', P.Showing);
  AssertEquals('one OnHide', 1, FHidden);
  AssertTrue('the application''s doing', FReasonInOnHide = phrCode);
  AssertSame('the content is home', FForm, FPanel.Parent);

  // Put up for another control: that one counts, and Target does not.
  c := TWinControl.Create(FForm);
  c.Parent := FForm;
  FButton := TWinControl.Create(FForm);
  FButton.Parent := FForm;
  P.Target := FButton;
  P.NoWindow := True;
  P.ShowFor(c);
  FreeAndNil(FButton);
  AssertTrue('its Target is not what it stands at', P.Showing);
  c.Free;
  AssertFalse('this is', P.Showing);

  // An ordinary popover stays, as ever.
  FButton := TWinControl.Create(FForm);
  FButton.Parent := FForm;
  P.Target := FButton;
  P.ActivateOnPopup := True;
  ShowIt(CAway.X, CAway.Y);
  FreeAndNil(FButton);
  AssertTrue('activated, it stays', P.Showing);
end;

{ TestHiddenItListensToNothing
  Down, or freed while up, nothing of it is left with the application or the screen. }
procedure TTyPopoverPassiveTest.TestHiddenItListensToNothing;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.CloseOnMouseLeave := True;
  ShowIt(COnTarget.X, COnTarget.Y);
  P.Hide;
  AssertEquals('one OnHide', 1, FHidden);
  AnnounceInput(FOther, LM_LBUTTONDOWN);
  AnnounceInput(FInside, LM_LBUTTONDOWN);
  AppLosesTheUser;
  AssertEquals('Escape is not taken', VK_ESCAPE, SendKey(VK_ESCAPE));
  MoveTo(CAway.X, CAway.Y);
  Wait(1000);
  AssertEquals('still one', 1, FHidden);
  AssertTrue('and the reason stays', P.HideReason = phrCode);
  AssertEquals('nothing was activated', 0, P.Activations);

  ShowIt(COnTarget.X, COnTarget.Y);
  AnnounceInput(FOther, LM_LBUTTONUP);   // of a press it knows nothing of: nothing is queued
  BeginPoison;
  try
    FreeAndNil(FPop);
    AnnounceInput(FOther, LM_LBUTTONDOWN);
    AnnounceInput(FOther, CN_KEYDOWN);
    AppLosesTheUser;
    AssertEquals('Escape is not taken', VK_ESCAPE, SendKey(VK_ESCAPE));
    Application.ProcessMessages;
  finally
    EndPoison;
  end;
  AssertSame('the content is home', FForm, FPanel.Parent);
end;

{ The pointer is over the target or the popover, and goes. }
procedure TTyPopoverPassiveTest.CheckLeaving(const AMsg: string);
begin
  FHidden := 0;
  Wait(1000);
  AssertTrue(AMsg + ': up as long as it is there', FPop.Showing);
  MoveTo(CAway.X, CAway.Y);
  Wait(TyPopoverLeaveDelay - 100);
  AssertTrue(AMsg + ': up for a moment more', FPop.Showing);
  Wait(50);
  AssertFalse(AMsg + ': then it closes', FPop.Showing);
  AssertEquals(AMsg + ': one OnHide', 1, FHidden);
  AssertTrue(AMsg + ': with a reason of its own', FReasonInOnHide = phrMouseLeave);
end;

procedure TTyPopoverPassiveTest.TestLeavingTheTargetClosesIt;
begin
  FPop.CloseOnMouseLeave := True;
  ShowIt(COnTarget.X, COnTarget.Y);
  CheckLeaving('from the target');
  { Gone before the first look at it: a pointer that only brushes the target must not leave a
    popover behind. }
  FHidden := 0;
  ShowIt(COnTarget.X, COnTarget.Y);
  MoveTo(CAway.X, CAway.Y);
  Wait(TyPopoverLeaveDelay - 100);
  AssertTrue('a time of its own, not the last showing''s', FPop.Showing);
  Wait(50);
  AssertFalse('a pointer that was only there for the showing', FPop.Showing);

  FPop.CloseOnMouseLeave := False;
  ShowIt(COnTarget.X, COnTarget.Y);
  Wait(200);
  MoveTo(CAway.X, CAway.Y);
  Wait(2000);
  AssertTrue('switched off, it stays', FPop.Showing);
end;

procedure TTyPopoverPassiveTest.TestLeavingThePopoverClosesIt;
begin
  FPop.CloseOnMouseLeave := True;
  ShowIt(CAway.X, CAway.Y);
  MoveTo(COnPopover.X, COnPopover.Y);
  CheckLeaving('from the popover');
end;

{ TestTheGapBetweenThemIsNotOutside
  From the target to the popover, however slowly; and back. }
procedure TTyPopoverPassiveTest.TestTheGapBetweenThemIsNotOutside;
begin
  FPop.CloseOnMouseLeave := True;
  ShowIt(COnTarget.X, COnTarget.Y);
  MoveTo(CInGap.X, CInGap.Y);
  Wait(2000);
  AssertTrue('resting in the gap', FPop.Showing);
  MoveTo(COnPopover.X, COnPopover.Y);
  Wait(1000);
  MoveTo(CInGap.X, CInGap.Y);
  Wait(2000);
  AssertTrue('and on the way back', FPop.Showing);
  MoveTo(CInGap.X + 400, CInGap.Y);
  Wait(TyPopoverLeaveDelay);
  AssertFalse('at its height, but beside them: outside', FPop.Showing);
end;

procedure TTyPopoverPassiveTest.TestThePointerThatWasNeverThereDoesNotCloseIt;
begin
  FPop.CloseOnMouseLeave := True;
  ShowIt(CAway.X, CAway.Y);
  Wait(3000);
  MoveTo(CAway.X + 50, CAway.Y);
  Wait(3000);
  AssertTrue('up at the caret, the mouse elsewhere', FPop.Showing);
  MoveTo(CInGap.X, CInGap.Y);
  CheckLeaving('once it has been there');
end;

procedure TTyPopoverPassiveTest.TestBackInTimeItStays;
var
  i: Integer;
begin
  FPop.CloseOnMouseLeave := True;
  ShowIt(COnTarget.X, COnTarget.Y);
  for i := 1 to 5 do
  begin
    MoveTo(CAway.X, CAway.Y);
    Wait(TyPopoverLeaveDelay - 100);
    MoveTo(COnPopover.X, COnPopover.Y);
  end;
  AssertTrue('each time away counts for itself', FPop.Showing);
end;

procedure TTyPopoverPassiveTest.TestLeavingWorksForAnActivatedPopover;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.CloseOnMouseLeave := True;
  P.ActivateOnPopup := True;
  P.CloseOnClickOutside := False;
  ShowIt(COnTarget.X, COnTarget.Y);
  P.Active := True;   // it has the focus as it opens: that is not the user being in it
  CheckLeaving('an activated popover');
end;

{ TestLeavingAFlyoutAndAPopoverAtTheSide
  A flyout lies over its target: leaving it for the rest of the target is not leaving. And a
  popover beside its target has the gap at its side. }
procedure TTyPopoverPassiveTest.TestLeavingAFlyoutAndAPopoverAtTheSide;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.CloseOnMouseLeave := True;
  P.FlyoutPanel.Active := True;
  P.Pointer := Point(400, 200);
  P.BeginShowing(CTarget, CWork, 96);
  MoveTo(CTarget.Left + 10, CTarget.Bottom - 5);
  AssertTrue('setup: below the flyout, on its target',
    P.Win.BoundsRect.Bottom <= CTarget.Bottom - 5);
  CheckLeaving('a flyout');

  P.FlyoutPanel.Active := False;
  P.Placement := ppRight;
  ShowIt(COnTarget.X, COnTarget.Y);
  AssertEquals('setup: it is at the side', CAnchor.Right + TyPopoverOffset, P.Win.Left);
  MoveTo(CAnchor.Right + 1, COnTarget.Y);
  Wait(2000);
  AssertTrue('the gap at the side', P.Showing);
  MoveTo(CAnchor.Right + 1, P.Win.BoundsRect.Bottom - 2);
  Wait(TyPopoverLeaveDelay);
  AssertFalse('beside the popover, not across from the target', P.Showing);
end;

{ TestWithTheUserInItLeavingDoesNotCloseIt
  The user has clicked or typed in it and its window has the focus: the mouse may go. Once the
  focus is elsewhere, it goes as it would have. }
procedure TTyPopoverPassiveTest.TestWithTheUserInItLeavingDoesNotCloseIt;
var
  P: TPopAccess;
  i: Integer;
  tag: string;
begin
  P := TPopAccess(FPop);
  P.CloseOnMouseLeave := True;
  P.CloseOnClickOutside := False;
  for i := 0 to 3 do
  begin
    tag := Format('case %d: ', [i]);
    P.Active := False;
    P.ActivateOnPopup := i >= 2;
    ShowIt(COnPopover.X, COnPopover.Y);
    if not Odd(i) then
      AnnounceInput(FInside, LM_LBUTTONDOWN)
    else
      AnnounceInput(FInside, CN_KEYDOWN);
    P.Active := True;
    MoveTo(CAway.X, CAway.Y);
    Wait(3000);
    AssertTrue(tag + 'the user is in it', P.Showing);
    P.Active := False;
    Wait(TyPopoverLeaveDelay - 50);
    AssertTrue(tag + 'the time counts from here', P.Showing);
    Wait(50);
    AssertFalse(tag + 'and has left it', P.Showing);
  end;
  // The next showing starts without: this user has not touched it yet.
  P.ActivateOnPopup := True;
  ShowIt(COnPopover.X, COnPopover.Y);
  P.Active := True;
  CheckLeaving('shown again');
end;

{ TestTheApplicationsFocusIsNotTheUser
  A handler put the focus into it (an OnShow does that): it is an ordinary popover from then
  on, but the user has not touched it, and it still goes with the mouse. A key ends that. }
procedure TTyPopoverPassiveTest.TestTheApplicationsFocusIsNotTheUser;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.CloseOnMouseLeave := True;
  ShowIt(COnPopover.X, COnPopover.Y);
  P.Active := True;
  Wait(100);
  AssertFalse('setup: the focus was found in it', P.IsPassive);
  CheckLeaving('focused by the application');

  P.Active := False;
  ShowIt(COnPopover.X, COnPopover.Y);
  P.Active := True;
  Wait(100);
  AnnounceInput(FInside, CN_KEYDOWN);
  MoveTo(CAway.X, CAway.Y);
  Wait(3000);
  AssertTrue('the user is typing in it', P.Showing);
end;

{ TestWithAMenuOrADialogUpLeavingDoesNotCloseIt
  Opened from inside it, the mouse being on that now. Once it is gone the time starts anew. }
procedure TTyPopoverPassiveTest.TestWithAMenuOrADialogUpLeavingDoesNotCloseIt;
var
  P: TPopAccess;
  m: TPopupMenu;
  dialog: Boolean;
  tag: string;
begin
  P := TPopAccess(FPop);
  P.CloseOnMouseLeave := True;
  m := TPopupMenu.Create(nil);
  try
    for dialog := False to True do
    begin
      WriteStr(tag, 'dialog ', dialog);
      // One that opened a dialog has the focus, or had: a passive one would close by itself.
      P.ActivateOnPopup := dialog;
      ShowIt(COnPopover.X, COnPopover.Y);
      MoveTo(CAway.X, CAway.Y);
      Wait(TyPopoverLeaveDelay - 150);   // away for a while before it opens
      if dialog then Application.ModalStarted else ActivePopupMenu := m;
      try
        Wait(3000);
        AssertTrue(tag + ': up while it is', P.Showing);
      finally
        if dialog then Application.ModalFinished else ActivePopupMenu := nil;
      end;
      Wait(TyPopoverLeaveDelay - 50);
      AssertTrue(tag + ': the time counts from here', P.Showing);
      Wait(50);
      AssertFalse(tag + ': and then it goes', P.Showing);
    end;
    // Put up in a dialog itself, that one holds nothing.
    Application.ModalStarted;
    try
      ShowIt(COnPopover.X, COnPopover.Y);
      CheckLeaving('in a dialog');
    finally
      Application.ModalFinished;
    end;
  finally
    m.Free;
  end;
end;

{ TestShownAgainThePointerHasToComeAgain
  An application that moves the popover along with the caret: the pointer that happened to be
  over the old place has not left the new one. }
procedure TTyPopoverPassiveTest.TestShownAgainThePointerHasToComeAgain;
var
  P: TPopAccess;
begin
  P := TPopAccess(FPop);
  P.CloseOnMouseLeave := True;
  ShowIt(COnTarget.X, COnTarget.Y);
  P.BeginShowing(Rect(900, 500, 910, 520), CWork, 96);
  Wait(3000);
  AssertTrue('it has not been here yet', P.Showing);
  MoveTo(905, 510);
  CheckLeaving('the new place');
end;

procedure TTyPopoverPassiveTest.TestLeavingOffAndOnWhileUp;
var
  P: TPopAccess;
  t0: QWord;
begin
  P := TPopAccess(FPop);
  P.ActivateOnPopup := True;
  ShowIt(COnTarget.X, COnTarget.Y);
  P.CloseOnMouseLeave := True;   // the timer runs from now on
  P.Pointer := CAway;
  t0 := GetTickCount64;
  while P.Showing and (GetTickCount64 - t0 < 20000) do Pump720(20);
  AssertFalse('switched on while it is up', P.Showing);
  AssertTrue('it is watched', P.HideReason = phrMouseLeave);

  ShowIt(COnTarget.X, COnTarget.Y);
  P.CloseOnMouseLeave := False;
  P.Pointer := CAway;
  Pump720(700);
  AssertTrue('switched off again, it is not', P.Showing);
end;

{ TestTheTimerWatchesThePointer
  The looks are really taken, with nothing announced and nothing called by the test. }
procedure TTyPopoverPassiveTest.TestTheTimerWatchesThePointer;
var
  P: TPopAccess;
  t0: QWord;
begin
  P := TPopAccess(FPop);
  P.CloseOnMouseLeave := True;
  ShowIt(COnTarget.X, COnTarget.Y);
  Pump720(700);
  AssertTrue('over the target it stays', P.Showing);
  t0 := GetTickCount64;
  P.Pointer := CAway;
  while P.Showing and (GetTickCount64 - t0 < 20000) do Pump720(20);
  AssertFalse('away it closes', P.Showing);
  AssertTrue('not at once', GetTickCount64 - t0 >= 200);
  AssertTrue('for that reason', P.HideReason = phrMouseLeave);
end;

{$IFDEF LCLWin32}
{ ====================== TPopoverWindow720Case, TPopoverPassiveWindow720Test ====================== }

const
  GW_HWNDPREV = 3;
  WS_EX_NOACTIVATE = $08000000;

type
  { Puts its window up for real. The pointer is where the test says, and the activation is taken
    within this thread only: BringToFront would ask for the foreground as well. }
  TPopWindowed = class(TTyPopover)
  private
    FWinProc: TWndMethod;
    procedure WinMessage(var AMessage: TLMessage);
  protected
    function PointerPos: TPoint; override;
    procedure ActivateWindow; override;
    procedure ShowPopupWindow; override;
  public
    Pointer: TPoint;
    Activations: Integer;
    Refused: Boolean;   // the desktop does not give it the activation
    procedure WatchTick(AMs: Integer);
    function IsPassive: Boolean;
    function Win: TForm;
  end;

  { As TForm720, for the focus. }
  TEdit720 = class(TTyEdit)
  protected
    procedure WMKillFocus(var Message: TLMKillFocus); message LM_KILLFOCUS;
  public
    Lost: Integer;
  end;

function GetWindow(AWnd: HWND; ACmd: LongWord): HWND; stdcall; external 'user32.dll' name 'GetWindow';
function CreateWindowEx720(AExStyle: DWORD; AClass, AName: PChar; AStyle: DWORD;
  X, Y, AWidth, AHeight: LongInt; AParent: HWND; AMenu: HMENU; AInstance: HINST;
  AParam: Pointer): HWND; stdcall; external 'user32.dll' name 'CreateWindowExA';
function DestroyWindow(AWnd: HWND): LongBool; stdcall; external 'user32.dll' name 'DestroyWindow';
function GetWindowThreadProcessId(AWnd: HWND; AProcess: PDWORD): DWORD; stdcall;
  external 'user32.dll' name 'GetWindowThreadProcessId';

var
  { Another process took the activation from a window of this one, or gave it to one. }
  Disturbed720: Boolean = False;
  Activating720: Boolean = False;   // the test, or its popover, is doing it

function FarArea720(const AAnchorScreen: TRect): TRect;
begin
  Result := Rect(CFar720 - 2000, CFar720 - 2000, CFar720 + 2000, CFar720 + 2000);
end;

function WindowAbove720(AUpper, ALower: HWND): Boolean;
var
  h: HWND;
begin
  h := GetWindow(ALower, GW_HWNDPREV);
  while h <> 0 do
  begin
    if h = AUpper then Exit(True);
    h := GetWindow(h, GW_HWNDPREV);
  end;
  Result := False;
end;

function OfThisProcess720(AWnd: HWND): Boolean;
var
  pid: DWORD;
begin
  pid := 0;
  if AWnd <> 0 then GetWindowThreadProcessId(AWnd, @pid);
  Result := pid = DWORD(GetProcessID);
end;

{ Make AWnd the active window of this thread: what a click or a switch to it does. Never
  SetForegroundWindow: the desktop is the user's. }
procedure Activate720(AWnd: HWND);
begin
  Activating720 := True;
  try
    SetActiveWindow(AWnd);
  finally
    Activating720 := False;
  end;
end;

{ A window of ours was activated or deactivated. The other window of the two is one of this
  process's, unless it was another process's doing: there is none then, or a stranger's. }
procedure NoteActivation720(const AMessage: TLMActivate);
begin
  if OfThisProcess720(AMessage.ActiveWindow) then Exit;
  if (AMessage.Active = WA_INACTIVE) or not Activating720 then Disturbed720 := True;
end;

procedure TForm720.WMActivate(var Message: TLMActivate);
begin
  NoteActivation720(Message);
  if (Message.Active = WA_INACTIVE) and OfThisProcess720(Message.ActiveWindow) then
    Inc(Inactive);
  inherited;
end;

procedure TEdit720.WMKillFocus(var Message: TLMKillFocus);
begin
  if OfThisProcess720(Message.FocusedWnd) then Inc(Lost) else Disturbed720 := True;
  inherited;
end;

procedure TPopWindowed.WinMessage(var AMessage: TLMessage);
begin
  if AMessage.Msg = LM_ACTIVATE then NoteActivation720(TLMActivate(AMessage));
  FWinProc(AMessage);
end;

function TPopWindowed.PointerPos: TPoint;
begin
  Result := Pointer;
end;

procedure TPopWindowed.ActivateWindow;
begin
  Inc(Activations);
  if not Refused then Activate720(PopupWindow.Handle);
end;

procedure TPopWindowed.ShowPopupWindow;
begin
  if not Assigned(FWinProc) then
  begin
    FWinProc := PopupWindow.WindowProc;
    PopupWindow.WindowProc := @WinMessage;
  end;
  if PopupPassive then
    inherited ShowPopupWindow
  else
  begin
    TyShowPassive(PopupWindow, True);
    TySetPopupNoActivate(PopupWindow, False);
  end;
end;

procedure TPopWindowed.WatchTick(AMs: Integer);
begin
  inherited WatchTick(AMs);
end;

function TPopWindowed.IsPassive: Boolean;
begin
  Result := PopupPassive;
end;

function TPopWindowed.Win: TForm;
begin
  Result := PopupWindow;
end;

{ AppLosesTheUser by the test itself: that is no disturbance. }
procedure LoseTheUser;
var
  was: Boolean;
begin
  was := Disturbed720;
  AppLosesTheUser;
  Disturbed720 := was;
end;

procedure TPopoverWindow720Case.AppDeactivated(Sender: TObject);
begin
  Disturbed720 := True;
end;

procedure TPopoverWindow720Case.RunTest;
var
  i: Integer;
begin
  for i := 1 to 20 do
  begin
    Disturbed720 := False;
    try
      inherited RunTest;
      Exit;
    except
      Pump720(50);   // the news of it is queued
      if not Disturbed720 or (i = 20) then raise;
    end;
    TearDown;
    Pump720(200);
    SetUp;
  end;
end;

procedure TPopoverWindow720Case.FormDeactivate(Sender: TObject);
begin
  Inc(FDeactivations);
end;

procedure TPopoverWindow720Case.CancelClick(Sender: TObject);
begin
  Inc(FCancelled);
end;

procedure TPopoverWindow720Case.SetUp;
begin
  Application.AddOnDeactivateHandler(@AppDeactivated);
  FForm := TForm720.CreateNew(nil);
  FForm.SetBounds(CFar720, CFar720, 500, 300);
  FForm.OnDeactivate := @FormDeactivate;
  TyShowPassive(FForm);
  TySetPopupNoActivate(FForm, False);
  FEdit := TEdit720.Create(FForm);
  FEdit.Parent := FForm;
  FEdit.SetBounds(10, 10, 150, 24);
  FHolder := TWinControl.Create(FForm);
  FHolder.Parent := FForm;
  FHolder.SetBounds(200, 10, 200, 60);
  FTarget := TWinControl.Create(FForm);
  FTarget.Parent := FHolder;
  FTarget.SetBounds(10, 10, 80, 24);
  FCancel := TButton.Create(FForm);
  FCancel.Parent := FForm;
  FCancel.SetBounds(10, 100, 75, 25);
  FCancel.Cancel := True;
  FCancel.OnClick := @CancelClick;
  FPanel := TWinControl.Create(FForm);
  FPanel.Visible := False;
  FPanel.Parent := FForm;
  FPanel.SetBounds(10, 150, 220, 80);
  FFirst := TTyEdit.Create(FForm);
  FFirst.Parent := FPanel;
  FFirst.SetBounds(5, 5, 100, 24);
  FSecond := TTyEdit.Create(FForm);
  FSecond.Parent := FPanel;
  FSecond.SetBounds(5, 40, 100, 24);
  FPop := TPopWindowed.Create(nil);
  FPop.Content := FPanel;
  FPop.Target := FTarget;
  FPop.ActivateOnPopup := False;
  FPop.AnimationsEnabled := False;
  TyPopupWorkArea := @FarArea720;
  FStranger := CreateWindowEx720(0, 'STATIC', '', LongInt(WS_POPUP), CFar720 + 600, CFar720, 100,
    50, 0, 0, HInstance, nil);
  AssertTrue('setup: a window', FStranger <> 0);
end;

procedure TPopoverWindow720Case.TearDown;
begin
  TyPopupWorkArea := @TyMonitorWorkArea;
  Application.RemoveOnDeactivateHandler(@AppDeactivated);
  DestroyWindow(FStranger);
  FreeAndNil(FPop);
  FreeAndNil(FForm);
  Pump720(10);
end;

procedure TPopoverWindow720Case.MakeActive;
begin
  Activate720(FForm.Handle);
  Pump720(20);
  FEdit.SetFocus;
  Pump720(20);
  AssertTrue('precondition: the form is the active window', GetActiveWindow = FForm.Handle);
  AssertSame('precondition: and the active form', FForm, Screen.ActiveCustomForm);
  AssertTrue('precondition: the edit has the focus', GetFocus = FEdit.Handle);
  FDeactivations := 0;
  FCancelled := 0;
  TPopWindowed(FPop).Activations := 0;
  TForm720(FForm).Inactive := 0;
  TEdit720(FEdit).Lost := 0;
end;

procedure TPopoverWindow720Case.ShowPassive;
begin
  MakeActive;
  FPop.Show;
  Pump720(60);
  CheckUntouched('setup');
end;

procedure TPopoverWindow720Case.CheckUntouched(const AMsg: string);
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  AssertTrue(AMsg + ': the popover is on screen', P.Showing and P.Win.Visible
    and IsWindowVisible(P.Win.Handle));
  AssertTrue(AMsg + ': with its content', FPanel.IsVisible and (FPanel.Parent = P.Win));
  AssertTrue(AMsg + ': above the form', WindowAbove720(P.Win.Handle, FForm.Handle));
  AssertTrue(AMsg + ': passive', P.IsPassive);
  AssertEquals(AMsg + ': never activated', 0, P.Activations);
  AssertEquals(AMsg + ': the form''s OnDeactivate', 0, FDeactivations);
  AssertEquals(AMsg + ': its window deactivated', 0, TForm720(FForm).Inactive);
  AssertEquals(AMsg + ': the edit lost the focus', 0, TEdit720(FEdit).Lost);
  AssertTrue(AMsg + ': the form is the active window', GetActiveWindow = FForm.Handle);
  AssertSame(AMsg + ': and the active form', FForm, Screen.ActiveCustomForm);
  AssertTrue(AMsg + ': the edit has the focus', GetFocus = FEdit.Handle);
end;

procedure TPopoverWindow720Case.PressEscape(AControl: TWinControl);
begin
  SendMessage(AControl.Handle, LM_KEYDOWN, VK_ESCAPE, 1);
  SendMessage(AControl.Handle, LM_KEYUP, VK_ESCAPE, PtrInt($C0000001));
  Pump720(10);
end;

function TPopoverWindow720Case.NewInner(out ABox: TWinControl): TTyPopover;
begin
  ABox := TWinControl.Create(FForm);
  ABox.Visible := False;
  ABox.Parent := FForm;
  ABox.SetBounds(300, 200, 60, 30);
  Result := TPopWindowed.Create(nil);
  Result.Content := ABox;
  Result.Target := FSecond;
  Result.AnimationsEnabled := False;
  Result.ActivateOnPopup := False;
end;

{ A click as the system has it: the window under the pointer is activated, unless it is one that
  is not to be, and then come the press and the release. }
procedure TPopoverWindow720Case.ClickAt(AControl: TWinControl; AX: Integer);
var
  top: HWND;
begin
  top := GetParentForm(AControl).Handle;
  if GetWindowLong(top, GWL_EXSTYLE) and WS_EX_NOACTIVATE = 0 then Activate720(top);
  SendMessage(AControl.Handle, LM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(AX, 4));
  SendMessage(AControl.Handle, LM_LBUTTONUP, 0, MakeLParam(AX, 4));
  Pump720(20);
end;

type
  TComboAccess = class(TTyComboBox);   // FCloseUpTick

procedure TPopoverWindow720Case.OpenListOf(ACombo: TTyComboBox);
begin
  { It does not open again right after it has closed; as if that were long ago. The LCL takes a
    second click that soon for a double click, unless another button was pressed in between. }
  TComboAccess(ACombo).FCloseUpTick := 0;
  SendMessage(ACombo.Handle, LM_MBUTTONDOWN, 0, MakeLParam(4, 4));
  SendMessage(ACombo.Handle, LM_MBUTTONUP, 0, MakeLParam(4, 4));
  ClickAt(ACombo);
  AssertTrue('setup: the list is open', ACombo.DroppedDown);
end;

procedure TPopoverWindow720Case.PickTheNext;
var
  list: TWinControl;
begin
  list := Screen.ActiveCustomForm.Controls[0] as TWinControl;
  SendMessage(list.Handle, LM_KEYDOWN, VK_DOWN, 1);
  SendMessage(list.Handle, LM_KEYDOWN, VK_RETURN, 1);
  Pump720(30);
end;

procedure TPopoverWindow720Case.NoteException(Sender: TObject; E: Exception);
begin
  FFailure := E.ClassName + ': ' + E.Message;
end;

procedure TPopoverWindow720Case.LeaveItToAStranger;
begin
  ShowWindow(FStranger, SW_SHOWNA);
  Activate720(FStranger);
  AssertTrue('setup: the stranger is the active window', GetActiveWindow = FStranger);
end;

procedure TPopoverPassiveWindow720Test.TestTheFocusStaysWhereItIs;
var
  cover: TForm;
begin
  ShowPassive;
  cover := TForm720.CreateNew(nil);
  try
    cover.BorderStyle := bsNone;
    cover.FormStyle := fsStayOnTop;
    cover.SetBounds(FForm.Left, FForm.Top, 300, 200);
    TyShowPassive(cover, True);
    AssertTrue('setup: another window came over it',
      WindowAbove720(cover.Handle, TPopWindowed(FPop).Win.Handle));
    FPop.Show;   // again while it is up
    Pump720(20);
    CheckUntouched('shown again');
    AssertTrue('on top, as a Show puts it',
      WindowAbove720(TPopWindowed(FPop).Win.Handle, cover.Handle));
  finally
    cover.Free;
  end;
  Pump720(250);   // the watching goes on, and finds nothing
  CheckUntouched('a while later');
  FPop.Hide;
  Pump720(20);
  AssertFalse('it goes', IsWindowVisible(TPopWindowed(FPop).Win.Handle));
  AssertEquals('taking nothing with it', 0, FDeactivations + TForm720(FForm).Inactive
    + TEdit720(FEdit).Lost);
  FPop.Show;   // the same window once more
  Pump720(20);
  CheckUntouched('and comes up');
end;

procedure TPopoverPassiveWindow720Test.TestWithEffectsAndKeptContentToo;
var
  P: TPopWindowed;
  i: Integer;
begin
  P := TPopWindowed(FPop);
  P.AnimationsEnabled := True;
  P.AnimationOptions.ShowingAnimationTime := 200;
  P.AnimationOptions.HidingAnimationTime := 5000;
  P.KeepContent := True;
  P.Prepare;
  MakeActive;
  for i := 1 to 2 do
  begin
    P.Show;
    if (i = 1) and TyPopoverFadeSupported then
      AssertTrue('setup: it is coming in', P.Animating or not TyDefaultController.AnimationsOn);
    P.AdvanceAnimation(400);
    Pump720(20);
    CheckUntouched('shown');
    P.Hide;
    P.Show;   // caught fading out
    P.AdvanceAnimation(400);
    CheckUntouched('turned back');
    P.Hide;
    P.AdvanceAnimation(10000);
    Pump720(20);
    AssertFalse('gone', IsWindowVisible(P.Win.Handle));
    AssertSame('the content is kept', P.Win, FPanel.Parent);
  end;
end;

{ TestAClickIntoItGivesTheFocusToWhatWasClicked
  The click goes to the second edit, not to the first tab stop; the popover is then a window
  like any other, and closes when the form takes the activation back. }
procedure TPopoverPassiveWindow720Test.TestAClickIntoItGivesTheFocusToWhatWasClicked;
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  ShowPassive;
  ClickAt(FSecond);
  AssertTrue('it stays', P.Showing);
  AssertFalse('no longer passive', P.IsPassive);
  AssertTrue('it is the active window', GetActiveWindow = P.Win.Handle);
  AssertEquals('the system saw to that', 0, P.Activations);
  AssertSame('and the active form', P.Win, Screen.ActiveCustomForm);
  AssertTrue('the clicked control has the focus', GetFocus = FSecond.Handle);
  Pump720(250);
  AssertTrue('it stays up', P.Showing);
  P.Show;
  Pump720(20);
  AssertTrue('shown again, the focus stays in it', GetFocus = FSecond.Handle);
  AssertFalse('and it is what it was', P.IsPassive);
  Activate720(FForm.Handle);
  Pump720(20);
  AssertFalse('going back to the form closes it', P.Showing);
  AssertTrue('as a click away', P.HideReason = phrClickOutside);

  ShowPassive;   // and the next time it is passive again
end;

{ TestAPressOnItsTargetWaitsForTheClick
  The pointer is on the Target by its rect on screen, as PointerPos has it. }
procedure TPopoverPassiveWindow720Test.TestAPressOnItsTargetWaitsForTheClick;
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  ShowPassive;
  P.Pointer := FTarget.ClientToScreen(Point(4, 4));
  SendMessage(FTarget.Handle, LM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(4, 4));
  AssertTrue('up for the Target to see', P.Showing);
  SendMessage(FTarget.Handle, LM_LBUTTONUP, 0, MakeLParam(4, 4));
  Pump720(20);
  AssertFalse('it did nothing: closed', P.Showing);
  AssertTrue('as a click away', P.HideReason = phrClickOutside);

  ShowPassive;
  P.Pointer := FEdit.ClientToScreen(Point(4, 4));
  SendMessage(FEdit.Handle, LM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(4, 4));
  AssertFalse('anywhere else it does not wait', P.Showing);
  SendMessage(FEdit.Handle, LM_LBUTTONUP, 0, MakeLParam(4, 4));
end;

procedure TPopoverWindow720Case.InModal(Data: PtrInt);
begin
  FFailure := '';
  try
    try
      Activate720(FDialog.Handle);
      Pump720(20);
      FInModal();
    except
      on E: Exception do FFailure := E.Message;
    end;
  finally
    if not FStay then FPop.Hide;
    FDialog.ModalResult := mrOk;
  end;
end;

procedure TPopoverWindow720Case.DialogTimeUp(Sender: TObject);
begin
  FDialog.ModalResult := mrAbort;   // whatever happened, the run goes on
end;

procedure TPopoverWindow720Case.RunInModal(ATest: TThreadMethod; ATargetOnIt: Boolean);
begin
  FDialog := TForm720.CreateNew(nil);
  FDialogTime := TTimer.Create(nil);
  try
    FDialog.SetBounds(CFar720 + 100, CFar720 + 100, 300, 200);
    FDialog.PopupMode := pmExplicit;
    FDialog.PopupParent := FForm;
    FDialogEdit := TTyEdit.Create(FDialog);
    FDialogEdit.Parent := FDialog;
    FDialogEdit.SetBounds(10, 100, 100, 24);
    with TButton.Create(FDialog) do
    begin
      Parent := FDialog;
      SetBounds(10, 140, 75, 25);
      Cancel := True;
      OnClick := @CancelClick;
    end;
    if ATargetOnIt then FHolder.Parent := FDialog;
    FDialogTime.Interval := 10000;
    FDialogTime.OnTimer := @DialogTimeUp;
    FInModal := ATest;
    FFailure := 'the dialog never ran its test';
    Application.QueueAsyncCall(@InModal, 0);
    FDialog.ShowModal;
    Pump720(20);
    if FFailure <> '' then Fail(FFailure);
  finally
    FHolder.Parent := FForm;
    FreeAndNil(FDialogTime);
    FreeAndNil(FDialog);
  end;
end;

procedure TPopoverPassiveWindow720Test.ClickInModal;
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  P.Show;
  Pump720(20);
  AssertTrue('up over the dialog', P.Showing and P.IsPassive);
  AssertTrue('which is still active', GetActiveWindow = FDialog.Handle);
  ClickAt(P.Win);   // nothing there takes the focus by itself
  AssertTrue('clicked: up', P.Showing and not P.IsPassive);
  AssertTrue('and active', GetActiveWindow = P.Win.Handle);
  Activate720(FDialog.Handle);
  Pump720(20);
  AssertFalse('back to the dialog: closed', P.Showing);
end;

{ TestInAModalDialogAClickIntoItActivatesIt
  Over a modal form, where LCL's BringToFront does nothing for another one. }
procedure TPopoverPassiveWindow720Test.TestInAModalDialogAClickIntoItActivatesIt;
begin
  MakeActive;
  RunInModal(@ClickInModal, True);
end;

procedure TPopoverPassiveWindow720Test.EscapeInModal;
begin
  FDialogEdit.SetFocus;
  Pump720(20);
  AssertTrue('setup: the popover is still up', FPop.Showing and TPopWindowed(FPop).IsPassive);
  FCancelled := 0;
  PressEscape(FDialogEdit);
  AssertEquals('the dialog is cancelled by the first Escape', 1, FCancelled);
  AssertTrue('the popover behind it is left alone', FPop.Showing);
end;

{ TestEscapeInAModalDialogIsTheDialogs
  The popover stays up under it, CloseOnClickOutside being off. Also where the form that was
  active when it came up has closed, and the dialog is the next one to be active. }
procedure TPopoverPassiveWindow720Test.TestEscapeInAModalDialogIsTheDialogs;
var
  list: TForm;
begin
  FPop.CloseOnClickOutside := False;
  ShowPassive;
  RunInModal(@EscapeInModal, False);

  list := TForm720.CreateNew(nil);
  try
    list.BorderStyle := bsNone;
    list.SetBounds(CFar720 + 600, CFar720, 50, 50);
    TyShowPassive(list);
    TySetPopupNoActivate(list, False);
    Activate720(list.Handle);
    Pump720(20);
    FPop.Show;
    AssertTrue('setup: up', FPop.Showing);
    list.Hide;
    RunInModal(@EscapeInModal, False);
  finally
    list.Free;
  end;
end;

{ TestEscapeClosesItAndLeavesTheCancelButtonAlone
  The key goes to the edit, which has no use for it. LCL presses the form's Cancel button when
  an Escape nobody used is let go: not this one, but the next. }
procedure TPopoverPassiveWindow720Test.TestEscapeClosesItAndLeavesTheCancelButtonAlone;
begin
  ShowPassive;
  PressEscape(FEdit);
  AssertFalse('closed', FPop.Showing);
  AssertTrue('for that reason', FPop.HideReason = phrEscape);
  AssertEquals('the form is not cancelled', 0, FCancelled);
  AssertTrue('the edit has the focus', GetFocus = FEdit.Handle);
  PressEscape(FEdit);
  AssertEquals('the next one is the form''s', 1, FCancelled);

  FPop.CloseOnEscape := False;
  FPop.Show;
  PressEscape(FEdit);
  AssertTrue('switched off, it stays', FPop.Showing);
  AssertEquals('and the key is the form''s', 2, FCancelled);
end;

{ TestEscapeClosesTheOneThatCameOverAnOrdinaryOneFirst
  An edit in a popover that has the focus, and over it a passive one, a hint for what is being
  typed. The newer one goes first, as with several passive ones. }
procedure TPopoverPassiveWindow720Test.TestEscapeClosesTheOneThatCameOverAnOrdinaryOneFirst;
var
  P: TPopWindowed;
  inner: TTyPopover;
  box: TWinControl;
begin
  P := TPopWindowed(FPop);
  inner := NewInner(box);
  try
    ShowPassive;
    ClickAt(FSecond);
    inner.Show;
    AssertTrue('setup: the focus is in the outer one, with the other over it',
      not P.IsPassive and inner.Showing and (GetFocus = FSecond.Handle));
    PressEscape(FSecond);
    AssertFalse('the newer one', inner.Showing);
    AssertTrue('by the key', inner.HideReason = phrEscape);
    AssertTrue('and that only', P.Showing);
    PressEscape(FSecond);
    AssertFalse('then the other', P.Showing);
    AssertTrue('by the key as well', P.HideReason = phrEscape);

    // One that does not close on Escape is no reason to hold the key back.
    ShowPassive;
    ClickAt(FSecond);
    inner.CloseOnEscape := False;
    inner.Show;
    PressEscape(FSecond);
    AssertFalse('the outer one takes it', P.Showing);
    inner.Hide;
    inner.CloseOnEscape := True;

    // Nor is one that stands on the form.
    ShowPassive;
    ClickAt(FSecond);
    inner.Target := FEdit;
    inner.Show;
    PressEscape(FSecond);
    AssertFalse('the one with the focus', P.Showing);
    AssertTrue('not the one elsewhere', inner.Showing);
  finally
    inner.Free;
    box.Free;
  end;
end;

{ TestAnotherFormTakingTheActivationClosesIt
  Its own form coming to the front does not: the popover is over that one. }
procedure TPopoverPassiveWindow720Test.TestAnotherFormTakingTheActivationClosesIt;
var
  other: TForm;
  e: TTyEdit;
begin
  other := TForm720.CreateNew(nil);
  try
    other.SetBounds(CFar720 + 600, CFar720, 200, 100);
    TyShowPassive(other);
    TySetPopupNoActivate(other, False);
    ShowPassive;
    Activate720(other.Handle);
    Pump720(20);
    AssertFalse('closed', FPop.Showing);
    AssertTrue('the user turned elsewhere', FPop.HideReason = phrClickOutside);

    e := TTyEdit.Create(other);
    e.Parent := other;
    e.SetFocus;
    FPop.Show;   // over a form that is not the active one: hovering does that
    PressEscape(e);
    AssertFalse('an Escape where the focus was as it opened closes it', FPop.Showing);
    FPop.Show;
    Pump720(20);
    AssertTrue('setup: up', FPop.Showing);
    Activate720(FForm.Handle);
    Pump720(20);
    AssertTrue('its own form', FPop.Showing);
    Activate720(other.Handle);
    Pump720(20);
    AssertFalse('and away from it', FPop.Showing);

    FPop.CloseOnClickOutside := False;
    ShowPassive;
    Activate720(other.Handle);
    Pump720(150);
    AssertTrue('with CloseOnClickOutside off it stays', FPop.Showing);
  finally
    other.Free;
  end;
end;

{ TestShownBeforeItsFormIsActiveItStays
  Put up by a handler of the form that is only coming up, or by a pick from a drop-down that
  is closing: the form that takes the activation then does not take it from anyone. }
procedure TPopoverPassiveWindow720Test.TestShownBeforeItsFormIsActiveItStays;
var
  list, other: TForm;
begin
  MakeActive;
  list := TForm720.CreateNew(nil);
  other := TForm720.CreateNew(nil);
  try
    list.BorderStyle := bsNone;
    list.SetBounds(CFar720 + 600, CFar720, 50, 50);
    TyShowPassive(list);
    Activate720(list.Handle);
    Pump720(20);
    AssertSame('setup: the list is the active form', list, Screen.ActiveCustomForm);
    // Over a form that is neither of the two.
    other.SetBounds(CFar720 + 700, CFar720, 200, 200);
    TyShowPassive(other);
    FHolder.Parent := other;
    FPop.Show;
    Pump720(20);
    AssertTrue('setup: up', FPop.Showing);
    list.Hide;
    Activate720(FForm.Handle);
    Pump720(150);
    AssertTrue('the list handed on', FPop.Showing);
    Activate720(other.Handle);
    Pump720(150);
    AssertTrue('its own form', FPop.Showing);
    Activate720(FForm.Handle);
    Pump720(150);
    AssertFalse('and now it is left', FPop.Showing);

    // The same with a list that is freed when it closes.
    TyShowPassive(list);
    Activate720(list.Handle);
    Pump720(20);
    AssertSame('setup: the list is the active form', list, Screen.ActiveCustomForm);
    FPop.Show;
    BeginPoison;
    try
      FreeAndNil(list);
      Activate720(FForm.Handle);
      Pump720(20);
    finally
      EndPoison;
    end;
    AssertTrue('gone, it was left by nobody', FPop.Showing);
  finally
    FHolder.Parent := FForm;
    list.Free;
    other.Free;
  end;
end;

procedure TPopoverPassiveWindow720Test.TestItsFormMovedOrResizedClosesIt;
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  P.CloseOnClickOutside := False;   // whatever that says
  P.CloseOnEscape := False;
  ShowPassive;
  P.WatchTick(50);
  AssertTrue('where it was', P.Showing);
  FForm.Left := FForm.Left + 5;
  P.WatchTick(50);
  AssertFalse('moved', P.Showing);
  AssertTrue('no click', P.HideReason = phrCode);
  ShowPassive;
  FForm.Width := FForm.Width + 5;
  P.WatchTick(50);
  AssertFalse('resized', P.Showing);
  FForm.SetBounds(CFar720, CFar720, 500, 300);

  // An activated one stays, as ever.
  P.ActivateOnPopup := True;
  P.CloseOnMouseLeave := True;
  MakeActive;
  P.Show;
  FForm.Left := FForm.Left + 5;
  P.WatchTick(50);
  AssertTrue('activated, it stays', P.Showing);
  FForm.SetBounds(CFar720, CFar720, 500, 300);
end;

{ TestWithNoTargetItIsTheActiveFormsThen
  Put up at a rect, with no Target: the form that is active then is the one it belongs to. }
procedure TPopoverPassiveWindow720Test.TestWithNoTargetItIsTheActiveFormsThen;
var
  P: TPopWindowed;
  other: TForm;
begin
  P := TPopWindowed(FPop);
  P.Target := nil;
  P.CloseOnClickOutside := False;
  MakeActive;
  P.ShowAt(Rect(CFar720 + 20, CFar720 + 50, CFar720 + 22, CFar720 + 66));
  Pump720(60);
  CheckUntouched('at the caret');
  P.WatchTick(50);
  AssertTrue('it stays', P.Showing);
  FForm.Top := FForm.Top + 5;
  P.WatchTick(50);
  AssertFalse('until the form moves', P.Showing);

  other := TForm720.CreateNew(nil);
  try
    other.SetBounds(CFar720 + 600, CFar720, 200, 100);
    TyShowPassive(other);
    TySetPopupNoActivate(other, False);
    Activate720(other.Handle);
    Pump720(20);
    AssertSame('setup: another form is active', other, Screen.ActiveCustomForm);
    P.ShowAt(Rect(CFar720 + 620, CFar720 + 50, CFar720 + 622, CFar720 + 66));
    P.WatchTick(50);
    AssertTrue('setup: up', P.Showing);
  finally
    other.Free;
  end;
  P.WatchTick(50);
  AssertFalse('or is freed', P.Showing);
  AssertTrue('no click', P.HideReason = phrCode);
end;

procedure TPopoverPassiveWindow720Test.TestItsFormMinimisedOrHiddenClosesIt;
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  P.CloseOnClickOutside := False;
  ShowPassive;
  FForm.WindowState := wsMinimized;
  P.WatchTick(50);
  AssertFalse('minimised', P.Showing);
  FForm.WindowState := wsNormal;
  Pump720(30);
  FForm.SetBounds(CFar720, CFar720, 500, 300);
  ShowPassive;
  FForm.Hide;
  P.WatchTick(50);
  AssertFalse('hidden', P.Showing);
  TyShowPassive(FForm);
  TySetPopupNoActivate(FForm, False);
  Pump720(20);
  { As the LCL hides the main form when the application is minimised: the window goes, and the
    form does not hear of it. }
  ShowPassive;
  ShowWindow(FForm.Handle, SW_HIDE);
  P.WatchTick(50);
  AssertFalse('hidden by the system', P.Showing);
  ShowWindow(FForm.Handle, SW_SHOWNA);
  Pump720(20);
end;

procedure TPopoverPassiveWindow720Test.TestItsTargetHiddenClosesIt;
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  P.CloseOnClickOutside := False;
  ShowPassive;
  FHolder.Left := FHolder.Left + 10;
  P.WatchTick(50);
  AssertTrue('a layout that shifts leaves it', P.Showing);
  FTarget.Visible := False;
  P.WatchTick(50);
  AssertFalse('hidden', P.Showing);
  AssertTrue('no click', P.HideReason = phrCode);
  FTarget.Visible := True;
  ShowPassive;
  FHolder.Visible := False;   // a page that is turned
  P.WatchTick(50);
  AssertFalse('hidden with what it is on', P.Showing);
  FHolder.Visible := True;
end;

{ TestAWindowOpenedFromInsideHoldsItOpen
  The mouse leaves for a window that belongs to the content: a combo box's list, or one that a
  control in the content owns, as a tool bar owns its overflow. The form itself, on screen all
  the time, holds nothing. }
procedure TPopoverPassiveWindow720Test.TestAWindowOpenedFromInsideHoldsItOpen;
var
  P: TPopWindowed;
  c: TTyComboBox;
  f: TForm;
  hint: THintWindow;
begin
  P := TPopWindowed(FPop);
  P.CloseOnMouseLeave := True;
  P.CloseOnClickOutside := False;
  c := TTyComboBox.Create(FForm);
  c.Parent := FPanel;
  c.SetBounds(110, 5, 100, 24);
  c.Items.Add('One');
  c.Items.Add('Two');
  ShowPassive;
  P.Pointer := P.Win.BoundsRect.CenterPoint;
  P.WatchTick(50);
  P.Pointer := Point(0, 0);
  c.DropDown;
  Pump720(20);
  AssertTrue('setup: the list is open', c.DroppedDown);
  P.WatchTick(5000);
  AssertTrue('up while the list is', P.Showing);
  c.CloseUp;
  Activate720(FForm.Handle);
  P.WatchTick(5000);
  AssertFalse('and not after', P.Showing);
  AssertTrue('for that reason', P.HideReason = phrMouseLeave);

  P.Pointer := FForm.BoundsRect.TopLeft;
  ShowPassive;
  P.Pointer := P.Win.BoundsRect.CenterPoint;
  P.WatchTick(50);
  P.Pointer := Point(0, 0);
  f := TForm720.CreateNew(FFirst);
  try
    f.BorderStyle := bsNone;
    f.SetBounds(CFar720 + 600, CFar720, 50, 50);
    TyShowPassive(f);
    P.WatchTick(5000);
    AssertTrue('up while a window of a control in it is', P.Showing);
    f.Hide;
    { The value beside the thumb of a track bar in it: the mouse is dragging that, then. }
    hint := THintWindow.Create(FFirst);
    try
      hint.SetBounds(CFar720 + 600, CFar720, 50, 20);
      TyShowPassive(hint);
      P.WatchTick(5000);
      AssertTrue('and while a hint of a control in it is', P.Showing);
    finally
      hint.Free;
    end;
    P.WatchTick(5000);
    AssertFalse('and not after', P.Showing);
  finally
    f.Free;
  end;
end;

{ TestAnotherPopoverOverIt
  One on a control inside the first: activating it does not close the first, which is what it
  stands on; and it goes when the first does. }
procedure TPopoverPassiveWindow720Test.TestAnotherPopoverOverIt;
var
  P, inner: TPopWindowed;
  box: TWinControl;
begin
  P := TPopWindowed(FPop);
  box := TWinControl.Create(FForm);
  box.Visible := False;
  box.Parent := FForm;
  box.SetBounds(300, 200, 60, 30);
  inner := TPopWindowed.Create(nil);
  try
    inner.Content := box;
    inner.Target := FSecond;
    inner.AnimationsEnabled := False;
    inner.ActivateOnPopup := False;
    ShowPassive;
    inner.Show;
    Pump720(60);
    CheckUntouched('two of them');
    AssertTrue('both up', inner.Showing and inner.IsPassive);
    ClickAt(box);
    AssertTrue('the click is the inner one''s', inner.Showing and not inner.IsPassive);
    AssertTrue('the outer one stays', P.Showing);
    AssertTrue('as it was', P.IsPassive);
    inner.Hide;
    Pump720(20);

    MakeActive;
    if not P.Showing then P.Show;
    inner.Show;
    Pump720(20);
    P.Hide;
    inner.WatchTick(50);
    AssertFalse('it goes with what it stands on', inner.Showing);
    AssertSame('its content is home', FForm, box.Parent);
  finally
    inner.Free;
    box.Free;
  end;
end;

{ TestAnotherPopoverOverOneThatIsComingIn
  The first is still moving to its place: that is not its being moved. Once it is there, it is. }
procedure TPopoverPassiveWindow720Test.TestAnotherPopoverOverOneThatIsComingIn;
var
  P, inner: TPopWindowed;
begin
  if not TyDefaultController.AnimationsOn then Exit;
  P := TPopWindowed(FPop);
  P.AnimationsEnabled := True;
  P.AnimationOptions.ShowingAnimationTime := 5000;
  P.StyleOverride := '--popover-move-distance: 100px;';
  inner := TPopWindowed.Create(nil);
  try
    inner.Target := FSecond;
    inner.AnimationsEnabled := False;
    inner.ActivateOnPopup := False;
    MakeActive;
    P.Show;
    AssertTrue('setup: it is coming in', P.Animating);
    inner.Show;
    P.AdvanceAnimation(1000);
    inner.WatchTick(50);
    AssertTrue('on its way', inner.Showing);
    P.AdvanceAnimation(10000);
    AssertFalse('setup: it has arrived', P.Animating);
    inner.WatchTick(50);
    AssertTrue('arrived', inner.Showing);

    // Going, it takes the other along, and not only when it has faded.
    P.AnimationOptions.HidingAnimationTime := 5000;
    P.Hide;
    AssertTrue('setup: it is on its way out', P.Animating and P.Win.Visible);
    inner.WatchTick(50);
    AssertFalse('on its way out', inner.Showing);

    P.Show;
    P.AdvanceAnimation(10000);
    inner.Show;
    inner.WatchTick(50);
    AssertTrue('setup: both up again', P.Showing and inner.Showing);
    P.Win.Left := P.Win.Left + 5;
    inner.WatchTick(50);
    AssertFalse('moved', inner.Showing);
  finally
    inner.Free;
  end;
end;

{ TestAClickIntoOneOverAnOrdinaryOneKeepsBoth
  The user is in the outer popover, a passive one comes up over it, and the user clicks into
  that. The outer one loses the activation to something of its own: it stays, and as nothing
  tells it to go from then on, it watches like one that never had the activation. }
procedure TPopoverPassiveWindow720Test.TestAClickIntoOneOverAnOrdinaryOneKeepsBoth;
var
  P, inner: TPopWindowed;
  box: TWinControl;

  { Both up, the user in the inner one. }
  procedure Both(const AMsg: string; ATarget: Boolean);
  begin
    P.ActivateOnPopup := False;
    ShowPassive;
    ClickAt(FSecond);
    AssertFalse(AMsg + ': setup: the user is in the outer one', P.IsPassive);
    if ATarget then
      inner.Show
    else
      inner.ShowAt(Rect(P.Win.Left + 10, P.Win.Top + 10, P.Win.Left + 12, P.Win.Top + 26));
    Pump720(20);
    AssertTrue(AMsg + ': setup: and the other one over it', inner.Showing and inner.IsPassive);
    ClickAt(box);
    AssertTrue(AMsg + ': the user is in the inner one', inner.Showing and not inner.IsPassive
      and (GetActiveWindow = inner.Win.Handle));
    AssertTrue(AMsg + ': the outer one stays', P.Showing);
    Pump720(250);
    AssertTrue(AMsg + ': both of them', P.Showing and inner.Showing);
  end;

begin
  P := TPopWindowed(FPop);
  inner := TPopWindowed(NewInner(box));
  try
    Both('back to the form', True);
    ClickAt(FEdit);
    AssertFalse('the form: the inner one goes', inner.Showing);
    AssertFalse('and the outer one', P.Showing);
    AssertTrue('as a click away', P.HideReason = phrClickOutside);

    Both('back to the outer one', True);
    ClickAt(FFirst);
    AssertFalse('the outer one: the inner one goes', inner.Showing);
    AssertTrue('the outer one has the user again', P.Showing and not P.IsPassive
      and (GetFocus = FFirst.Handle));
    Activate720(FForm.Handle);
    Pump720(20);
    AssertFalse('and closes like any other', P.Showing);

    // A dialog, or another application, takes the activation from the inner one, which has it.
    Both('something else', True);
    Application.ModalStarted;
    try
      P.WatchTick(50);
    finally
      Application.ModalFinished;
    end;
    AssertTrue('a dialog of the system leaves both', P.Showing and inner.Showing);
    LoseTheUser;
    AssertTrue('so does another application', P.Showing and inner.Showing);
    PressEscape(box);
    AssertFalse('Escape closes the inner one', inner.Showing);
    AssertTrue('and that only', P.Showing);
    P.Hide;

    Both('shown at a rect, with no Target', False);
    P.Hide;
    inner.Hide;

    // Told that it lost the activation while no other form got it: gone elsewhere, not inside.
    ShowPassive;
    ClickAt(FSecond);
    P.Win.OnDeactivate(P.Win);
    AssertFalse('nowhere of its own', P.Showing);

    // A popover that stands on the form is not its own.
    ShowPassive;
    ClickAt(FSecond);
    inner.Target := FEdit;
    inner.Show;
    Activate720(inner.Win.Handle);   // before any press tells it so
    Pump720(20);
    AssertFalse('into one that is not over it: it goes', P.Showing);
    AssertTrue('that one stays', inner.Showing);
    inner.Hide;
    inner.Target := FSecond;

    // With CloseOnClickOutside off it does not go by the activation, so there is nothing to
    // watch either: it stays an ordinary one.
    P.CloseOnClickOutside := False;
    ShowPassive;
    ClickAt(FSecond);
    inner.Show;
    ClickAt(box);
    AssertTrue('with the switch off: both stay', P.Showing and inner.Showing);
    AssertFalse('and it is what it was', P.IsPassive);
    inner.Hide;
    P.Hide;
    P.CloseOnClickOutside := True;

    // Shown again with the user in it, and no Target to tell its form by: still over the form.
    P.Target := nil;
    MakeActive;
    P.ShowAt(Rect(CFar720 + 20, CFar720 + 50, CFar720 + 22, CFar720 + 66));
    ClickAt(FSecond);
    P.ShowAt(Rect(CFar720 + 20, CFar720 + 50, CFar720 + 22, CFar720 + 66));
    inner.Show;
    ClickAt(box);
    AssertTrue('setup: both up', P.Showing and P.IsPassive and inner.Showing);
    FForm.Left := FForm.Left + 5;
    P.WatchTick(50);
    AssertFalse('it goes when the form is moved', P.Showing);
    FForm.SetBounds(CFar720, CFar720, 500, 300);
    P.Target := FTarget;
    inner.Hide;

    // On its way out already, it is nobody's any more.
    P.AnimationsEnabled := True;
    P.AnimationOptions.HidingAnimationTime := 5000;
    ShowPassive;
    ClickAt(FSecond);
    inner.Show;
    P.Hide;
    if P.Animating then
    begin
      ClickAt(box);
      AssertFalse('fading out: not passive', P.IsPassive);
    end;
    P.AnimationsEnabled := False;
    P.Hide;
    inner.Hide;

    // The outer one activated from the start. An inner one that takes the activation as it opens
    // belongs to it just the same (#745; it closed the outer one before).
    P.ActivateOnPopup := True;
    MakeActive;
    P.Show;
    Activate720(P.Win.Handle);
    Pump720(20);
    inner.Show;
    ClickAt(box);
    AssertTrue('activated from the start: both stay', P.Showing and inner.Showing);
    P.Hide;
    inner.Hide;
    MakeActive;
    P.Show;
    Activate720(P.Win.Handle);
    Pump720(20);
    inner.ActivateOnPopup := True;
    inner.Show;
    Activate720(inner.Win.Handle);
    Pump720(20);
    AssertTrue('one that takes the activation as it opens: both stay', P.Showing and inner.Showing);
    P.Hide;
  finally
    inner.Free;
    box.Free;
  end;
end;

{ TestAWindowTheLCLDoesNotKnowTakesTheActivation
  A window of the system, or of a library. No form of the LCL's gets the focus then, and the
  popover's stays on record as the one that has it. }
procedure TPopoverPassiveWindow720Test.TestAWindowTheLCLDoesNotKnowTakesTheActivation;
var
  P: TPopWindowed;
  raw: HWND;
  i: Integer;

  procedure RawTakesOver;
  begin
    Activate720(raw);
    Pump720(10);
    AssertTrue('setup: the window is the active one', GetActiveWindow = raw);
    AssertSame('setup: and the LCL has not noticed', P.Win, Screen.FocusedForm);
  end;

begin
  P := TPopWindowed(FPop);
  P.CloseOnMouseLeave := True;
  P.CloseOnClickOutside := False;
  raw := CreateWindowEx720(0, 'STATIC', '', LongInt(WS_POPUP) or WS_VISIBLE, CFar720 + 600,
    CFar720, 100, 50, 0, 0, HInstance, nil);
  AssertTrue('setup: a window', raw <> 0);
  try
    ShowPassive;
    P.Pointer := P.Win.BoundsRect.CenterPoint;
    P.WatchTick(50);
    ClickAt(FSecond);
    P.Pointer := Point(0, 0);
    P.WatchTick(5000);
    AssertTrue('the user is in it', P.Showing);
    RawTakesOver;
    P.WatchTick(5000);
    AssertFalse('and not any more', P.Showing);
    AssertTrue('gone with the mouse', P.HideReason = phrMouseLeave);

    // Shown again while that window is active: nobody is in it, and nobody comes into it.
    P.Show;
    for i := 1 to 4 do P.WatchTick(50);
    AssertTrue('passive, and staying so', P.Showing and P.IsPassive);
    P.Hide;

    // The form coming back leaves nobody, also where there is no Target to tell it by.
    P.CloseOnClickOutside := True;
    P.Target := nil;
    P.ShowAt(Rect(CFar720 + 20, CFar720 + 50, CFar720 + 22, CFar720 + 66));
    Activate720(FForm.Handle);
    Pump720(20);
    AssertTrue('back in the form', P.Showing);

    // Shown there once more, and the user goes to another application: that is going away.
    ClickAt(FSecond);
    RawTakesOver;
    P.Hide;
    P.ShowAt(Rect(CFar720 + 20, CFar720 + 50, CFar720 + 22, CFar720 + 66));
    AssertTrue('setup: up, with nobody in it', P.Showing and P.IsPassive);
    AssertSame('setup: and still on record', P.Win, Screen.ActiveCustomForm);
    LoseTheUser;
    AssertFalse('to another application', P.Showing);
  finally
    DestroyWindow(raw);
  end;
end;
{ ============================== TPopoverOpened745Test ============================== }

procedure TPopoverOpened745Test.SetUp;
begin
  inherited SetUp;
  FPop.ActivateOnPopup := True;
  FCombo := TTyComboBox.Create(FForm);
  FCombo.Parent := FPanel;
  FCombo.SetBounds(110, 5, 100, 24);
  FCombo.Items.CommaText := 'One,Two,Three';
  FItemClicks := 0;
  FFailure := '';
end;

procedure TPopoverOpened745Test.TearDown;
begin
  FreeAndNil(FMenu);
  inherited TearDown;
  FCombo := nil;
end;

procedure TPopoverOpened745Test.ShowOrdinary;
begin
  MakeActive;
  FPop.Show;
  Pump720(20);
  AssertTrue('setup: up, and the active window', FPop.Showing
    and (GetActiveWindow = TPopWindowed(FPop).Win.Handle));
  AssertFalse('setup: an ordinary one', TPopWindowed(FPop).IsPassive);
end;

{ A combo box does not open again right after it has closed; as if that were long ago. }
procedure ClickCombo(ACase: TPopoverOpened745Test; ACombo: TTyComboBox);
begin
  TComboAccess(ACombo).FCloseUpTick := 0;
  ACase.ClickAt(ACombo);
end;

procedure TPopoverOpened745Test.OpenList;
begin
  ShowOrdinary;
  ClickCombo(Self, FCombo);
  AssertTrue('setup: the list is open', FCombo.DroppedDown);
end;

{ Nor does a date field, and it does not let a test say otherwise. }
procedure TPopoverOpened745Test.OpenCalendar(AField: TTyDateTimePicker);
begin
  ShowOrdinary;
  Pump720(210);
  AField.DroppedDown := True;
  Pump720(20);
  AssertTrue('setup: the calendar is open', AField.DroppedDown);
  CheckUnder('the calendar');
end;

function TPopoverOpened745Test.Opened: TCustomForm;
begin
  Result := Screen.ActiveCustomForm;
end;

function TPopoverOpened745Test.OpenedContent: TWinControl;
begin
  Result := Opened.Controls[0] as TWinControl;
end;

procedure TPopoverOpened745Test.CheckUnder(const AMsg: string);
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  AssertTrue(AMsg + ': the popover stays', P.Showing);
  AssertTrue(AMsg + ': on screen', IsWindowVisible(P.Win.Handle));
  AssertTrue(AMsg + ': with its content', FPanel.IsVisible and (FPanel.Parent = P.Win));
  AssertTrue(AMsg + ': what was opened has the activation',
    (Opened <> nil) and (Opened <> P.Win) and (Opened <> FForm) and IsWindowVisible(Opened.Handle)
    and (GetActiveWindow = Opened.Handle));
end;

procedure TPopoverOpened745Test.CheckOrdinary(const AMsg: string);
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  AssertTrue(AMsg + ': the popover is up', P.Showing);
  AssertTrue(AMsg + ': the active window again', GetActiveWindow = P.Win.Handle);
  AssertSame(AMsg + ': and the active form', P.Win, Screen.ActiveCustomForm);
  AssertFalse(AMsg + ': an ordinary one', P.IsPassive);
  Pump720(60);
  AssertTrue(AMsg + ': it stays', P.Showing);
  ClickAt(FEdit);
  CheckClosed(AMsg + ', then a click elsewhere');
end;

procedure TPopoverOpened745Test.CheckClosed(const AMsg: string);
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  AssertFalse(AMsg + ': the popover is closed', P.Showing);
  AssertFalse(AMsg + ': and gone', IsWindowVisible(P.Win.Handle));
  AssertTrue(AMsg + ': as a click away', P.HideReason = phrClickOutside);
  AssertSame(AMsg + ': its content is home', FForm, FPanel.Parent);
  AssertFalse(AMsg + ': no list is left', FCombo.DroppedDown);
end;

{ The issue: the popover went as the list opened, and the list stood there alone. }
procedure TPopoverOpened745Test.TestTheListOfAComboBox;
begin
  OpenList;
  CheckUnder('open');
  Pump720(250);
  CheckUnder('a while later');
  AssertTrue('and the list is still open', FCombo.DroppedDown);
  ClickAt(OpenedContent);   // the first row
  AssertFalse('a pick closes the list', FCombo.DroppedDown);
  AssertEquals('the one that was clicked', 0, FCombo.ItemIndex);
  CheckOrdinary('picked with the mouse');

  OpenList;
  SendMessage(OpenedContent.Handle, LM_KEYDOWN, VK_DOWN, 1);
  SendMessage(OpenedContent.Handle, LM_KEYDOWN, VK_RETURN, 1);
  Pump720(20);
  AssertFalse('a pick with the keyboard closes it too', FCombo.DroppedDown);
  AssertEquals('the next one', 1, FCombo.ItemIndex);
  CheckOrdinary('picked with the keyboard');
end;

procedure TPopoverOpened745Test.TestEscapeClosesTheListFirst;
begin
  OpenList;
  PressEscape(OpenedContent);
  AssertFalse('the list closes', FCombo.DroppedDown);
  AssertTrue('and that only', FPop.Showing);
  AssertTrue('the popover has the keyboard', GetActiveWindow = TPopWindowed(FPop).Win.Handle);
  PressEscape(FCombo);
  AssertFalse('then the popover', FPop.Showing);
  AssertTrue('as Escape closes it', FPop.HideReason = phrEscape);
  AssertEquals('the form''s Cancel button had no part in it', 0, FCancelled);
end;

procedure TPopoverOpened745Test.TestAClickElsewhereClosesBoth;
var
  other: TForm;
begin
  OpenList;
  ClickAt(FEdit);
  CheckClosed('a click on the form');
  AssertTrue('which has the focus', GetFocus = FEdit.Handle);

  OpenList;
  Activate720(FForm.Handle);
  Pump720(20);
  CheckClosed('no click, but the form is the active one');

  other := TForm720.CreateNew(nil);
  try
    other.SetBounds(CFar720 + 600, CFar720, 100, 100);
    TyShowPassive(other);
    TySetPopupNoActivate(other, False);
    OpenList;
    ClickAt(other);
    CheckClosed('another form');
  finally
    other.Free;
  end;
end;

procedure TPopoverOpened745Test.TestAClickIntoThePopoverClosesTheList;
begin
  OpenList;
  ClickAt(FFirst);
  AssertFalse('the list closes', FCombo.DroppedDown);
  AssertTrue('the clicked control has the focus', GetFocus = FFirst.Handle);
  CheckOrdinary('the popover');
end;

{ When the list closes, a desktop may not let the popover have the activation back, but give it to
  the form. Nobody went there, so the popover stays, and nothing would tell it of the next click but
  what it watches for. The list closes while a window the LCL does not know is the active one: this
  thread's activation is then no news to the LCL until the form gets it. }
procedure TPopoverOpened745Test.TestTheSystemHandsTheActivationOnToTheForm;
var
  P: TPopWindowed;

  procedure ListGoesAndTheFormIsActive;
  begin
    P.Refused := False;
    OpenList;
    LeaveItToAStranger;
    P.Refused := True;
    P.Activations := 0;
    FCombo.CloseUp;
    Pump720(10);
    AssertFalse('setup: the list is closed', FCombo.DroppedDown);
    AssertEquals('it asked for the activation', 1, P.Activations);
    Activate720(FForm.Handle);
    Pump720(250);
    AssertSame('setup: the form is the active one', FForm, Screen.ActiveCustomForm);
    AssertTrue('nobody clicked: it stays', P.Showing);
    P.WatchTick(5000);
    AssertTrue('for as long as it takes', P.Showing);
  end;

begin
  P := TPopWindowed(FPop);
  ListGoesAndTheFormIsActive;
  ClickAt(FEdit);
  CheckClosed('the next click elsewhere');

  ListGoesAndTheFormIsActive;
  PressEscape(FEdit);
  AssertFalse('Escape closes it from there', P.Showing);
  AssertTrue('as Escape', P.HideReason = phrEscape);

  ListGoesAndTheFormIsActive;
  ClickAt(FFirst);
  CheckOrdinary('a click into it');
end;

procedure TPopoverOpened745Test.ListMessage(var AMessage: TLMessage);
begin
  FListProc(AMessage);
  if (AMessage.Msg = CM_VISIBLECHANGED) and (AMessage.WParam = 0) and (FGiveTo <> 0) then
    Activate720(FGiveTo);
end;

{ As the list is hidden the system activates another window: the popover, as the owner of the list;
  for a menu, which it does not own, the one that was active before; or none, where the user is in
  another program. In the end the popover has the activation, and asks for it only where it was not
  given it. }
procedure TPopoverOpened745Test.TestItHasTheActivationAgainWhoeverGotIt;
type
  TGiven = (gvNobody, gvThePopover, gvTheForm);
const
  CNames: array[TGiven] of string = ('nobody', 'the popover', 'the form');
var
  P: TPopWindowed;
  f: TCustomForm;
  given: TGiven;
begin
  P := TPopWindowed(FPop);
  for given := Low(TGiven) to High(TGiven) do
  begin
    OpenList;
    f := Opened;
    FListProc := f.WindowProc;
    f.WindowProc := @ListMessage;
    try
      case given of
        gvNobody: FGiveTo := 0;
        gvThePopover: FGiveTo := P.Win.Handle;
        gvTheForm: FGiveTo := FForm.Handle;
      end;
      LeaveItToAStranger;
      TForm720(FForm).Inactive := 0;
      P.Activations := 0;
      PressEscape(OpenedContent);
    finally
      f.WindowProc := FListProc;
    end;
    AssertFalse(CNames[given] + ', setup: the list is closed', FCombo.DroppedDown);
    AssertEquals(CNames[given] + ', setup: the form was the active window meanwhile',
      Ord(given = gvTheForm), TForm720(FForm).Inactive);
    AssertEquals(CNames[given] + ': the popover has asked for the activation',
      Ord(given <> gvThePopover), P.Activations);
    CheckOrdinary(CNames[given]);
  end;
end;

procedure TPopoverOpened745Test.TestAPressOnItsTarget;
var
  P: TPopWindowed;
  answer: Boolean;
begin
  P := TPopWindowed(FPop);
  for answer := False to True do
  begin
    P.Pointer := Point(0, 0);
    OpenList;
    P.Pointer := FTarget.ClientToScreen(Point(4, 4));
    Activate720(FForm.Handle);
    AssertFalse('the list closes', FCombo.DroppedDown);
    AssertTrue('the popover is there for the Target to see', P.Showing);
    AssertSame('and leaves the form the activation', FForm, Screen.ActiveCustomForm);
    SendMessage(FTarget.Handle, LM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(4, 4));
    AssertTrue('all through the click', P.Showing);
    if answer then P.Hide;   // the toggle in its OnClick
    SendMessage(FTarget.Handle, LM_LBUTTONUP, 0, MakeLParam(4, 4));
    Pump720(20);
    AssertFalse('closed after it', P.Showing);
    AssertEquals('by the one or the other', answer, P.HideReason = phrCode);
  end;
end;

procedure TPopoverOpened745Test.TestWithCloseOnClickOutsideOff;
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  P.CloseOnClickOutside := False;
  OpenList;
  CheckUnder('open');
  AssertFalse('it does not go by the activation: nothing to watch', P.IsPassive);
  ClickAt(FEdit);
  AssertFalse('the list closes', FCombo.DroppedDown);
  AssertTrue('the popover does not', P.Showing);
end;

procedure TPopoverOpened745Test.TestTheCalendarOfADateField;
var
  d: TTyDateTimePicker;
begin
  d := TTyDateTimePicker.Create(FForm);
  d.Parent := FPanel;
  d.SetBounds(110, 40, 100, 24);
  OpenCalendar(d);
  PressEscape(OpenedContent);
  AssertFalse('Escape closes the calendar', d.DroppedDown);
  CheckOrdinary('and that only');
  OpenCalendar(d);
  ClickAt(FEdit);
  AssertFalse('a click elsewhere: the calendar goes', d.DroppedDown);
  CheckClosed('with it');
end;

procedure TPopoverOpened745Test.TestTheListOfAValueListEditor;
var
  v: TTyValueListEditor;

  procedure Drop;
  var
    r: TRect;
  begin
    ShowOrdinary;
    r := v.ItemRect(0);
    SendMessage(v.Handle, LM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(v.ClientWidth - 30, r.CenterPoint.Y));
    SendMessage(v.Handle, LM_LBUTTONUP, 0, MakeLParam(v.ClientWidth - 30, r.CenterPoint.Y));
    Pump720(20);
    AssertEquals('setup: the row is edited', 0, v.EditingRow);
    CheckUnder('its list');
  end;

begin
  v := TTyValueListEditor.Create(FForm);
  v.Parent := FPanel;
  v.SetBounds(0, 0, 220, 80);
  v.KeyColumnWidth := 80;
  v.AddRow('Visible', 'True').EditorKind := vekBoolean;
  Drop;
  ClickAt(OpenedContent);
  AssertEquals('a pick is written', 'False', v.Values['Visible']);
  CheckOrdinary('a pick');
  Drop;
  PressEscape(OpenedContent);
  if v.EditingRow >= 0 then
    CheckUnder('a list that does nothing on Escape: the popover does not go in its place')
  else
    CheckOrdinary('Escape closes the list');
  FPop.Hide;
  Pump720(20);
  Drop;
  ClickAt(FEdit);
  AssertEquals('a click elsewhere ends the edit', -1, v.EditingRow);
  CheckClosed('with it');
end;

{ ActivateOnPopup off: once the user has clicked into it, it is a popover like any other, with a
  list open too. }
procedure TPopoverOpened745Test.TestOneThatCameUpWithoutTheFocus;
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  P.ActivateOnPopup := False;
  ShowPassive;
  ClickAt(FCombo);
  AssertTrue('setup: the list is open', FCombo.DroppedDown);
  CheckUnder('open');
  FForm.Left := FForm.Left + 5;
  P.WatchTick(50);
  P.WatchTick(50);
  AssertTrue('its form has moved: that is nothing to it any more', P.Showing);
  ClickAt(OpenedContent);
  AssertEquals('a pick', 0, FCombo.ItemIndex);
  CheckOrdinary('picked');

  ShowPassive;
  FForm.Left := FForm.Left + 5;
  P.WatchTick(50);
  AssertFalse('the next time it goes with its form again', P.Showing);
end;

procedure TPopoverOpened745Test.ItemClick(Sender: TObject);
begin
  Inc(FItemClicks);
end;

procedure TPopoverOpened745Test.NewMenu;

  function Add(AParent: TMenuItem; const ACaption: string): TMenuItem;
  begin
    Result := TMenuItem.Create(FMenu);
    Result.Caption := ACaption;
    Result.OnClick := @ItemClick;
    AParent.Add(Result);
  end;

begin
  FMenu := TTyPopupMenu.Create(nil);
  Add(FMenu.Items, 'First');
  Add(Add(FMenu.Items, 'More'), 'Inner');
end;

type
  TMenuViewAccess = class(TTyMenuView);   // RowBounds

procedure TPopoverOpened745Test.ClickRow(AView: TTyMenuView; ARow: Integer);
var
  c: TPoint;
begin
  c := TMenuViewAccess(AView).RowBounds(ARow, AView.Font.PixelsPerInch).CenterPoint;
  SendMessage(AView.Handle, LM_MOUSEMOVE, 0, MakeLParam(c.X, c.Y));
  SendMessage(AView.Handle, LM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(c.X, c.Y));
  SendMessage(AView.Handle, LM_LBUTTONUP, 0, MakeLParam(c.X, c.Y));
  Pump720(30);
end;

procedure TPopoverOpened745Test.TestAMenuAndItsSubmenu;

  procedure Pop;
  begin
    ShowOrdinary;
    FMenu.PopUp(CFar720 + 100, CFar720 + 100);
    Pump720(20);
    CheckUnder('the menu');
  end;

begin
  NewMenu;
  Pop;
  ClickRow(OpenedContent as TTyMenuView, 0);
  AssertEquals('its item is clicked', 1, FItemClicks);
  AssertNull('the menu is closed', ActivePopupMenu);
  CheckOrdinary('an item');

  FItemClicks := 0;
  Pop;
  ClickRow(OpenedContent as TTyMenuView, 1);
  CheckUnder('the submenu');
  FItemClicks := 0;
  ClickRow(OpenedContent as TTyMenuView, 0);
  AssertEquals('an item of that', 1, FItemClicks);
  AssertNull('the menu is closed again', ActivePopupMenu);
  CheckOrdinary('an item of the submenu');

  Pop;
  PressEscape(OpenedContent);
  AssertNull('Escape closes the menu', ActivePopupMenu);
  CheckOrdinary('and that only');

  Pop;
  ClickRow(OpenedContent as TTyMenuView, 1);
  ClickAt(FEdit);
  AssertNull('a click elsewhere closes the menu', ActivePopupMenu);
  CheckClosed('and the popover');
end;

{ The user is in the form, and the popover over it has not got the focus. A menu that comes up now is
  not from inside the popover. }
procedure TPopoverOpened745Test.TestAMenuOfTheFormIsNotIts;
begin
  NewMenu;
  FPop.ActivateOnPopup := False;
  ShowPassive;
  FMenu.PopUp(CFar720 + 100, CFar720 + 100);
  Pump720(20);
  AssertTrue('setup: the menu is up', ActivePopupMenu = FMenu);
  AssertFalse('the popover is closed', FPop.Showing);
end;

procedure TPopoverOpened745Test.TestAnotherPopover;
var
  inner: TPopWindowed;
  box: TWinControl;

  procedure Both;
  begin
    ShowOrdinary;
    inner.Show;
    Pump720(60);
    AssertTrue('setup: the other one is up', inner.Showing and not inner.IsPassive);
    AssertSame('setup: and has the activation', inner.Win, Opened);
    CheckUnder('another one');
  end;

begin
  inner := TPopWindowed(NewInner(box));
  try
    inner.ActivateOnPopup := True;
    Both;
    PressEscape(box);
    AssertFalse('Escape closes the inner one', inner.Showing);
    CheckOrdinary('and that only');
    Both;
    inner.Hide;
    CheckOrdinary('closed by the application');
    Both;
    ClickAt(FFirst);
    AssertFalse('a click into the outer one closes the inner', inner.Showing);
    CheckOrdinary('the outer one');
    Both;
    ClickAt(FEdit);
    AssertFalse('a click elsewhere closes the inner', inner.Showing);
    CheckClosed('and the outer one');
    { One that came up without the focus and was clicked into: as #720 has it. }
    inner.ActivateOnPopup := False;
    ShowOrdinary;
    inner.Show;
    ClickAt(box);
    AssertTrue('clicked into: both are up', inner.Showing and FPop.Showing);
    TPopWindowed(FPop).Activations := 0;
    LeaveItToAStranger;
    inner.Hide;
    AssertEquals('the outer one does not take the activation', 0, TPopWindowed(FPop).Activations);
    AssertTrue('and stays', FPop.Showing);
  finally
    inner.Free;
    box.Free;
  end;
end;

procedure TPopoverOpened745Test.HideOuter(Sender: TObject);
begin
  FPop.Hide;
end;

{ An application that wants the first one gone, as it was before, says so. }
procedure TPopoverOpened745Test.TestAnotherPopoverInItsPlace;
var
  box: TWinControl;
begin
  FInner := NewInner(box);
  try
    FInner.ActivateOnPopup := True;
    FInner.OnShow := @HideOuter;
    ShowOrdinary;
    FInner.Show;
    Pump720(150);
    AssertFalse('the first one is hidden', FPop.Showing);
    AssertTrue('by the application', FPop.HideReason = phrCode);
    AssertTrue('the other one is up, with the activation', FInner.Showing
      and (GetActiveWindow = TPopWindowed(FInner).Win.Handle));
    ClickAt(FEdit);
    AssertFalse('and closes on a click elsewhere', FInner.Showing);
  finally
    FreeAndNil(FInner);
    box.Free;
  end;
end;

procedure TPopoverOpened745Test.TestAListInAnotherPopover;
var
  inner: TPopWindowed;
  box: TWinControl;
  c: TTyComboBox;

  procedure All;
  begin
    ShowOrdinary;
    inner.Show;
    Pump720(20);
    ClickCombo(Self, c);
    AssertTrue('setup: the list is open', c.DroppedDown);
    CheckUnder('the list of the inner one');
    AssertTrue('which stays as well', inner.Showing);
  end;

begin
  inner := TPopWindowed(NewInner(box));
  try
    inner.ActivateOnPopup := True;
    box.SetBounds(300, 200, 150, 40);
    c := TTyComboBox.Create(FForm);
    c.Parent := box;
    c.SetBounds(5, 5, 100, 24);
    c.Items.Add('One');
    All;
    TPopWindowed(FPop).Activations := 0;
    PressEscape(OpenedContent);
    AssertTrue('Escape: the list', not c.DroppedDown and inner.Showing and FPop.Showing);
    AssertTrue('the inner one has the keyboard again', GetActiveWindow = inner.Win.Handle);
    AssertEquals('and the outer one has not asked for it', 0, TPopWindowed(FPop).Activations);
    PressEscape(c);
    AssertTrue('Escape: the inner one', not inner.Showing and FPop.Showing);
    CheckOrdinary('the outer one is next');
    All;
    ClickAt(FFirst);
    AssertTrue('into the outer one: the others go', not c.DroppedDown and not inner.Showing);
    CheckOrdinary('it stays');
    All;
    ClickAt(FEdit);
    AssertTrue('elsewhere: all go', not c.DroppedDown and not inner.Showing);
    CheckClosed('it too');
    { Where the inner one does not get the activation back, the outer one does not take it. }
    All;
    inner.Refused := True;
    TPopWindowed(FPop).Activations := 0;
    LeaveItToAStranger;
    PressEscape(OpenedContent);
    AssertTrue('refused: both stay', not c.DroppedDown and inner.Showing and FPop.Showing);
    AssertEquals('refused: the list was not the outer one''s', 0, TPopWindowed(FPop).Activations);
    ClickAt(FEdit);
    AssertFalse('refused: a click elsewhere, and the inner one goes', inner.Showing);
    CheckClosed('refused: and the outer one');
  finally
    inner.Free;
    box.Free;
  end;
end;

procedure TPopoverOpened745Test.ShowInner(Sender: TObject);
begin
  try
    FInner.Show;
  except
    on E: Exception do FFailure := E.ClassName + ': ' + E.Message;   // this runs inside a message
  end;
end;

{ The next popover is shown from the handler of a pick, while the list or the calendar is still
  open. It is its first showing: its window is made then, and the LCL announces that to everybody
  before the window knows what popover it is of. }
procedure TPopoverOpened745Test.TestAPickShowsAnotherPopover;
var
  box: TWinControl;
  d: TTyDateTimePicker;
  calendar, takesFocus: Boolean;
  msg: string;
begin
  d := TTyDateTimePicker.Create(FForm);
  d.Parent := FPanel;
  d.SetBounds(110, 40, 100, 24);
  for calendar := False to True do
    for takesFocus := False to True do
    begin
      msg := Format('calendar %s, takes the focus %s', [BoolToStr(calendar, True),
        BoolToStr(takesFocus, True)]);
      FFailure := '';
      FCombo.OnChange := nil;
      FCombo.ItemIndex := -1;
      FInner := NewInner(box);
      try
        FInner.ActivateOnPopup := takesFocus;
        if calendar then
        begin
          d.OnChange := nil;
          OpenCalendar(d);
          d.OnChange := @ShowInner;
          SendMessage(OpenedContent.Handle, LM_KEYDOWN, VK_RIGHT, 1);   // the next day
          SendMessage(OpenedContent.Handle, LM_KEYDOWN, VK_RETURN, 1);  // is picked
        end
        else
        begin
          OpenList;
          FCombo.OnChange := @ShowInner;
          ClickAt(OpenedContent);
        end;
        Pump720(20);
        AssertEquals(msg + ': the handler', '', FFailure);
        AssertTrue(msg + ': the other one is up', FInner.Showing
          and IsWindowVisible(TPopWindowed(FInner).Win.Handle));
        AssertTrue(msg + ': and the first one', FPop.Showing);
        AssertFalse(msg + ': what was picked from is closed', FCombo.DroppedDown or d.DroppedDown);
        ClickAt(FEdit);
        AssertFalse(msg + ': a click elsewhere, and it goes', FInner.Showing);
        CheckClosed(msg);
      finally
        FreeAndNil(FInner);
        box.Free;
      end;
    end;
end;

{ A popover from a popover from a popover, the third for the first time. }
procedure TPopoverOpened745Test.TestThreePopoversOneFromTheOther;
var
  p: array[1..2] of TTyPopover;
  box: array[1..2] of TWinControl;
  i: Integer;
begin
  for i := 1 to 2 do
  begin
    p[i] := NewInner(box[i]);
    p[i].ActivateOnPopup := True;
  end;
  try
    p[2].Target := box[1];   // in the second one
    ShowOrdinary;
    p[1].Show;
    Pump720(20);
    p[2].Show;
    Pump720(20);
    AssertSame('the third one has the activation', TPopWindowed(p[2]).Win, Opened);
    CheckUnder('the first one');
    AssertTrue('and the second', p[1].Showing);
    PressEscape(box[2]);
    AssertTrue('Escape: the third', not p[2].Showing and p[1].Showing and FPop.Showing);
    PressEscape(box[1]);
    AssertTrue('the second', not p[1].Showing);
    CheckOrdinary('the first is next');
  finally
    for i := 2 downto 1 do
    begin
      p[i].Free;
      box[i].Free;
    end;
  end;
end;

{ One that has nothing to do with this one, and is not shown. }
procedure TPopoverOpened745Test.TestAnotherPopoverIsPreparedMeanwhile;
var
  other: TTyPopover;
  box: TWinControl;
begin
  other := NewInner(box);
  try
    other.Target := FEdit;
    other.KeepContent := True;
    OpenList;
    TPopWindowed(FPop).Activations := 0;
    other.Prepare;
    AssertTrue('its window is made', TPopWindowed(other).Win.HandleAllocated);
    AssertFalse('it is not shown', other.Showing);
    CheckUnder('nothing to this one');
    AssertTrue('nor to its list', FCombo.DroppedDown);
    AssertEquals('it has not asked for the activation', 0, TPopWindowed(FPop).Activations);
    ClickAt(OpenedContent);
    CheckOrdinary('a pick');
  finally
    other.Free;
    box.Free;
  end;
end;

{ In the loop of the dialog, with the user in it. }
procedure TPopoverOpened745Test.UseTheDialog;
begin
  AssertTrue('the popover stays under the dialog', FPop.Showing);
  ClickAt(FDialogEdit);
  Pump720(250);
  AssertTrue('and while that is used', FPop.Showing);
  AssertTrue('on screen', IsWindowVisible(TPopWindowed(FPop).Win.Handle));
  PressEscape(FDialogEdit);
  AssertTrue('Escape is the dialog''s', FPop.Showing);
  LoseTheUser;
  AssertTrue('to another application and back', FPop.Showing);
  Activate720(FDialog.Handle);
end;

procedure TPopoverOpened745Test.ShowDialogNow(Sender: TObject);
begin
  FCombo.OnChange := nil;
  FStay := True;
  try
    RunInModal(@UseTheDialog, False);
  except
    on E: Exception do FFailure := E.Message;   // this may be running inside a message
  end;
  FStay := False;
end;

{ From a button in it, say. }
procedure TPopoverOpened745Test.TestADialog;
begin
  ShowOrdinary;
  ShowDialogNow(nil);
  if FFailure <> '' then Fail(FFailure);
  CheckOrdinary('the dialog is over');
end;

{ From an item of a menu, and from a pick while the list is still open. }
procedure TPopoverOpened745Test.TestADialogFromAMenu;
begin
  NewMenu;
  FMenu.Items[0].OnClick := @ShowDialogNow;
  ShowOrdinary;
  FMenu.PopUp(CFar720 + 100, CFar720 + 100);
  Pump720(20);
  ClickRow(OpenedContent as TTyMenuView, 0);
  if FFailure <> '' then Fail(FFailure);
  AssertTrue('the popover is still up', FPop.Showing);
  Pump720(150);
  ClickAt(FEdit);
  CheckClosed('a click elsewhere');

  FCombo.OnChange := @ShowDialogNow;
  OpenList;
  ClickAt(OpenedContent);
  if FFailure <> '' then Fail(FFailure);
  AssertTrue('from the list: the popover is still up', FPop.Showing);
  Pump720(150);
  ClickAt(FEdit);
  CheckClosed('from the list: a click elsewhere');
end;

{ The LCL does not tell the active form that the user goes to another application, so an ordinary
  popover is still there when the user comes back. With its list open it is no different. }
procedure TPopoverOpened745Test.TestAnotherApplication;
begin
  ShowOrdinary;
  LoseTheUser;
  AssertTrue('without a list', FPop.Showing);
  FPop.Hide;
  OpenList;
  LoseTheUser;
  AssertTrue('with a list', FPop.Showing and FCombo.DroppedDown);
  ClickAt(FEdit);   // back, and elsewhere
  CheckClosed('back');

  OpenList;
  LeaveItToAStranger;
  LoseTheUser;
  TPopWindowed(FPop).Activations := 0;
  FCombo.CloseUp;
  AssertEquals('the list closes meanwhile: it does not come to the front', 0,
    TPopWindowed(FPop).Activations);
  AssertTrue('nor go', FPop.Showing);
end;

procedure TPopoverOpened745Test.ResizeTheForm(Sender: TObject);
begin
  FForm.Width := FForm.Width + 40;
  FTarget.Visible := False;
end;

{ An ordinary popover does not go by the form it is on or by its Target, and does not begin to
  because a list was opened in it. }
procedure TPopoverOpened745Test.TestItsFormIsResizedByWhatWasPicked;
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  OpenList;
  FForm.Left := FForm.Left + 5;
  P.WatchTick(50);
  P.WatchTick(50);
  AssertTrue('the form moves while the list is open', P.Showing);
  FCombo.OnChange := @ResizeTheForm;
  ClickAt(OpenedContent);
  P.WatchTick(50);
  Pump720(150);
  AssertFalse('setup: the Target went with it', FTarget.Visible);
  CheckOrdinary('the pick changed the form');
end;

procedure TPopoverOpened745Test.TestShownAgainWhileTheListIsOpen;
begin
  OpenList;
  FPop.Show;
  Pump720(30);
  AssertFalse('the list closes', FCombo.DroppedDown);
  CheckOrdinary('shown again');
end;

procedure TPopoverOpened745Test.TestWithKeptContentAndAnimation;
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  P.KeepContent := True;
  P.AnimationsEnabled := True;
  P.AnimationOptions.ShowingAnimationTime := 40;
  P.AnimationOptions.HidingAnimationTime := 5000;
  P.Prepare;
  OpenList;
  CheckUnder('open');
  ClickAt(OpenedContent);
  AssertEquals('a pick', 0, FCombo.ItemIndex);
  AssertTrue('it stays, the active one', P.Showing and (GetActiveWindow = P.Win.Handle));
  ClickCombo(Self, FCombo);
  AssertTrue('setup: open again', FCombo.DroppedDown);
  ClickAt(FEdit);
  AssertFalse('a click elsewhere closes the list', FCombo.DroppedDown);
  AssertFalse('and the popover', P.Showing);
  AssertFalse('which has nothing to watch as it fades', P.IsPassive);
  P.AdvanceAnimation(10000);
  AssertFalse('it is gone', IsWindowVisible(P.Win.Handle));
  AssertSame('with its content', P.Win, FPanel.Parent);
end;

{ One of them closes, and the user is in the other. }
procedure TPopoverOpened745Test.TestTwoWindowsOpenedFromIt;
var
  P: TPopWindowed;
  f: array[0..1] of TForm;
  i: Integer;
begin
  P := TPopWindowed(FPop);
  ShowOrdinary;
  for i := 0 to 1 do f[i] := TForm720.CreateNew(nil);
  try
    for i := 0 to 1 do
    begin
      f[i].SetBounds(CFar720 + 600, CFar720 + i * 150, 100, 100);
      f[i].PopupMode := pmExplicit;
      f[i].PopupParent := P.Win;
      TyShowPassive(f[i]);
      TySetPopupNoActivate(f[i], False);
    end;
    Activate720(f[0].Handle);
    Pump720(20);
    CheckUnder('both open');
    P.Activations := 0;
    f[1].Hide;
    Pump720(20);
    CheckUnder('the other one closed');
    AssertTrue('the user is left where he is', GetActiveWindow = f[0].Handle);
    AssertEquals('undisturbed', 0, P.Activations);
    P.Refused := True;
    LeaveItToAStranger;
    f[0].Hide;
    AssertEquals('that one closed: it asks for the activation', 1, P.Activations);
    TyShowPassive(f[1]);
    AssertEquals('not as the other one shows', 1, P.Activations);
    P.Refused := False;
    f[1].Hide;
    CheckOrdinary('all closed');
  finally
    f[0].Free;
    f[1].Free;
  end;
end;

{ A pick opens a dialog of the system, and the list closes with that up: there is no form of the
  LCL's to tell of it, and the popover is not to come before the dialog. }
procedure TPopoverOpened745Test.TestADialogOfTheSystemFromTheList;
var
  P: TPopWindowed;
begin
  P := TPopWindowed(FPop);
  OpenList;
  P.Activations := 0;
  Application.ModalStarted;
  try
    LeaveItToAStranger;   // the dialog
    FCombo.CloseUp;
    P.WatchTick(50);
    AssertFalse('setup: the list is closed', FCombo.DroppedDown);
    AssertTrue('it stays', P.Showing);
    AssertEquals('where it is', 0, P.Activations);
    AssertTrue('and the user in the dialog', GetActiveWindow = FStranger);
  finally
    Application.ModalFinished;
  end;
  ClickAt(FEdit);
  CheckClosed('a click elsewhere, the dialog being over');
end;

{ A form the application shows from inside, and does not say so, is a form like any other. }
procedure TPopoverOpened745Test.TestAWindowThatIsNotItsOwn;
var
  other: TForm;
begin
  other := TForm720.CreateNew(nil);
  try
    other.SetBounds(CFar720 + 600, CFar720, 100, 100);
    ShowOrdinary;
    TyShowPassive(other);
    TySetPopupNoActivate(other, False);
    Activate720(other.Handle);
    Pump720(20);
    CheckClosed('the popover goes');
    other.Hide;

    ShowOrdinary;
    other.PopupMode := pmExplicit;
    other.PopupParent := TPopWindowed(FPop).Win;
    TyShowPassive(other);
    TySetPopupNoActivate(other, False);
    Activate720(other.Handle);
    Pump720(20);
    CheckUnder('one that names it as its parent');
    other.Hide;
    Pump720(20);
    CheckOrdinary('and closes');
  finally
    other.Free;
  end;
end;
{$ENDIF}

initialization
  RegisterTest(TTyPopoverRulesTest);
  RegisterTest(TTyPopoverComponentTest);
  RegisterTest(TTyPopoverDismissTest);
  RegisterTest(TTyPopoverPassiveTest);
  {$IFDEF LCLWin32}
  RegisterTest(TPopoverPassiveWindow720Test);
  RegisterTest(TPopoverOpened745Test);
  {$ENDIF}
end.
