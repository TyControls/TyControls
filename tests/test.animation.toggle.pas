unit test.animation.toggle;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, ActnList, ExtCtrls, LCLType, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Controller,
  tyControls.ToggleSwitch;
type
  { Pure-geometry tests for TyToggleKnobX (no LCL controls, no wall-clock).
    Geometry constants taken from the existing 44x24 @96ppi toggle pixel tests:
      TrackWidthDev = 44, MarginDev = 3, KnobSideDev = 18.
      OffX = MarginDev = 3.
      OnX  = TrackWidthDev - MarginDev - KnobSideDev = 44 - 3 - 18 = 23. }
  TTyToggleKnobXTest = class(TTestCase)
  published
    procedure TestKnobXOffAtProgressZero;
    procedure TestKnobXOnAtProgressOne;
    procedure TestKnobXMidpointAtProgressHalf;
    procedure TestKnobXClampsBelowZeroToOff;
    procedure TestKnobXClampsAboveOneToOn;
  end;

  { Probe subclass re-exposes RenderTo, lets tests force-enable animations
    (no wall-clock), step the knob animator a fixed number of milliseconds, and
    read back the raw knob progress. }
  TTyToggleAnimProbe = class(TTyToggleSwitch)
  protected
    procedure ChangeChecked(AValue: Boolean); override;
  public
    Refuses: Boolean;
    procedure SetAnimationsEnabled(AValue: Boolean);
    procedure Key(ADown: Boolean);
    function Ticking: Boolean;   // its timer runs
    { what a descendant does that changes the switch itself, or lets no click through }
    procedure ChangeItself(AValue: Boolean);
    function StepAnimation(AMs: Integer): Boolean;
    procedure ArmTo(ATarget: Single);
    function KnobProgress: Single;
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
  end;

  { Steppable knob-slide tests (deterministic, no real timers). }
  TTyToggleKnobAnimTest = class(TTestCase)
  published
    procedure TestAnimatedCheckDoesNotSnap;
    procedure TestAnimatedAdvanceHalfwayMovesKnob;
    procedure TestAnimatedAdvanceFullReachesOnPosition;
    procedure TestHeadlessDefaultSnapsImmediately;
    procedure TestAnimationsEnabledDefaultsTrue;
  end;

  { #711: who moves the knob. The user's click or key (and Toggle, which is a click in code)
    slides it over; a Checked that is set puts it there at once. Every switch here has a window,
    without which nothing slides; the form is never shown. }
  TTyToggleSlideTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    FSw: TTyToggleAnimProbe;
    FChanges: Integer;
    procedure Changed(Sender: TObject);
    procedure SetBack(Sender: TObject);
    procedure CheckKnob(const AWhat: string; AProgress: Single);
    procedure PressSpace;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAClickSlides;
    procedure TestSpaceSlides;
    procedure TestToggleSlides;
    procedure TestCheckedIsThereAtOnce;
    procedure TestCheckedStopsASlideToTheOtherSide;
    procedure TestTheValueItAlreadyHasLetsTheSlideGoOn;
    procedure TestAnActionIsCode;
    procedure TestCheckedSetBackInOnChangeIsCode;
    procedure TestAClickSlidesAgainAfterCode;
    procedure TestSwitchedOffAClickIsThereAtOnce;
    procedure TestOnChangeComesOnceEitherWay;
    procedure TestADescendantsOwnChangeIsCode;
    procedure TestARefusedClickLeavesNothingBehind;
  end;

implementation

const
  TrackWidthDev = 44;
  MarginDev     = 3;
  KnobSideDev   = 18;
  OffX          = MarginDev;                                   // 3
  OnX           = TrackWidthDev - MarginDev - KnobSideDev;     // 23

procedure TTyToggleKnobXTest.TestKnobXOffAtProgressZero;
begin
  AssertEquals('Progress=0 → OffX (=Margin)', OffX,
    TyToggleKnobX(TrackWidthDev, MarginDev, KnobSideDev, 0.0));
end;

procedure TTyToggleKnobXTest.TestKnobXOnAtProgressOne;
begin
  AssertEquals('Progress=1 → OnX (=44-3-18)', OnX,
    TyToggleKnobX(TrackWidthDev, MarginDev, KnobSideDev, 1.0));
end;

procedure TTyToggleKnobXTest.TestKnobXMidpointAtProgressHalf;
begin
  // Lerp(3, 23, 0.5) = 13
  AssertEquals('Progress=0.5 → midpoint 13', 13,
    TyToggleKnobX(TrackWidthDev, MarginDev, KnobSideDev, 0.5));
end;

procedure TTyToggleKnobXTest.TestKnobXClampsBelowZeroToOff;
begin
  AssertEquals('Progress<0 clamps to OffX', OffX,
    TyToggleKnobX(TrackWidthDev, MarginDev, KnobSideDev, -0.5));
end;

procedure TTyToggleKnobXTest.TestKnobXClampsAboveOneToOn;
begin
  AssertEquals('Progress>1 clamps to OnX', OnX,
    TyToggleKnobX(TrackWidthDev, MarginDev, KnobSideDev, 1.5));
end;

{ TTyToggleAnimProbe }

procedure TTyToggleAnimProbe.SetAnimationsEnabled(AValue: Boolean);
begin
  AnimationsEnabled := AValue;
end;

procedure TTyToggleAnimProbe.Key(ADown: Boolean);
var
  k: Word;
begin
  k := VK_SPACE;
  if ADown then KeyDown(k, []) else KeyUp(k, []);
end;

procedure TTyToggleAnimProbe.ChangeItself(AValue: Boolean);
begin
  ChangeChecked(AValue);
end;

procedure TTyToggleAnimProbe.ChangeChecked(AValue: Boolean);
begin
  if not Refuses then inherited ChangeChecked(AValue);
end;

function TTyToggleAnimProbe.Ticking: Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to ComponentCount - 1 do
    if (Components[i] is TTimer) and TTimer(Components[i]).Enabled then Result := True;
end;

function TTyToggleAnimProbe.StepAnimation(AMs: Integer): Boolean;
begin
  Result := AdvanceAnimation(AMs);
end;

procedure TTyToggleAnimProbe.ArmTo(ATarget: Single);
begin
  ArmKnobAnim(ATarget);
end;

function TTyToggleAnimProbe.KnobProgress: Single;
begin
  Result := KnobAnimProgress;
end;

procedure TTyToggleAnimProbe.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  inherited RenderTo(ACanvas, ARect, APPI);
end;

{ Helper: build a probe with the standard test stylesheet, parented to AForm,
  with the supplied controller. Caller owns nothing extra (Form owns probe). }

function RenderKnobBitmap(ASw: TTyToggleAnimProbe): TBGRABitmap;
var
  Bmp: TBitmap;
begin
  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(44, 24);
    ASw.RenderTo(Bmp.Canvas, Rect(0, 0, 44, 24), 96);
    Result := TBGRABitmap.Create(Bmp);
  finally
    Bmp.Free;
  end;
end;

{ TTyToggleKnobAnimTest }

procedure TTyToggleKnobAnimTest.TestAnimatedCheckDoesNotSnap;
{ Arming the knob slide toward the on-position (the runtime animate path, modeled
  here by ArmTo) must NOT snap: raw progress stays at 0 until the animation is
  advanced. (ArmTo is the test seam for the SetChecked+timer path, which only
  animates when the control has a window handle.) }
var
  Ctl: TTyStyleController;
  Sw: TTyToggleAnimProbe;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Sw := TTyToggleAnimProbe.Create(nil);
    try
      Sw.Controller := Ctl;
      Sw.SetAnimationsEnabled(True);
      AssertTrue('progress starts at 0', Abs(Sw.KnobProgress - 0.0) < 1e-6);
      Sw.ArmTo(1);  // arm toward on-position without snapping
      AssertTrue('armed slide does NOT snap (progress still ~0)',
        Abs(Sw.KnobProgress - 0.0) < 1e-6);
    finally
      Sw.Free;
    end;
  finally
    Ctl.Free;
  end;
end;

procedure TTyToggleKnobAnimTest.TestAnimatedAdvanceHalfwayMovesKnob;
{ Advancing 60ms of the 120ms slide takes raw progress to ~0.5 and moves the
  knob off the left margin (it has visibly slid toward the on-position). }
var
  Ctl: TTyStyleController;
  Sw: TTyToggleAnimProbe;
  Reread: TBGRABitmap;
  PxLeft: TBGRAPixel;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss(
      'TyToggleSwitch { background: #444444; color: #FFFFFF; border-width: 0px; }' +
      'TyToggleSwitch:active { background: #3B82F6; }');
    Sw := TTyToggleAnimProbe.Create(nil);
    try
      Sw.Controller := Ctl;
      Sw.SetAnimationsEnabled(True);
      Sw.ArmTo(1);           // arm toward on-position without snapping
      Sw.StepAnimation(60);  // half of 120ms
      AssertTrue('raw progress ~0.5 after 60ms',
        Abs(Sw.KnobProgress - 0.5) < 1e-6);

      { The off-position knob centre is at x=12 (covers x=3..21). After sliding
        halfway the knob has left the far-left, so the formerly-knob-edge pixel
        at x=5 is no longer white (the track shows through there). }
      Reread := RenderKnobBitmap(Sw);
      try
        PxLeft := Reread.GetPixel(5, 12);
        AssertFalse('knob has slid off the far-left (x=5 no longer white)',
          (PxLeft.red > 200) and (PxLeft.green > 200) and (PxLeft.blue > 200));
      finally
        Reread.Free;
      end;
    finally
      Sw.Free;
    end;
  finally
    Ctl.Free;
  end;
end;

procedure TTyToggleKnobAnimTest.TestAnimatedAdvanceFullReachesOnPosition;
{ Advancing the full 120ms lands raw progress exactly on 1.0 and the knob sits
  at the on-position: the right side (x=32) is knob-white. }
var
  Ctl: TTyStyleController;
  Sw: TTyToggleAnimProbe;
  Reread: TBGRABitmap;
  PxRight: TBGRAPixel;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss(
      'TyToggleSwitch { background: #444444; color: #FFFFFF; border-width: 0px; }' +
      'TyToggleSwitch:active { background: #3B82F6; }');
    Sw := TTyToggleAnimProbe.Create(nil);
    try
      Sw.Controller := Ctl;
      Sw.SetAnimationsEnabled(True);
      Sw.ArmTo(1);           // arm toward on-position without snapping
      Sw.StepAnimation(60);
      Sw.StepAnimation(60);  // total 120ms -> 1.0
      AssertTrue('raw progress exactly 1.0 after 120ms',
        Abs(Sw.KnobProgress - 1.0) < 1e-9);

      Reread := RenderKnobBitmap(Sw);
      try
        PxRight := Reread.GetPixel(32, 12);
        AssertTrue('ON-position knob R > 200 (white)',   PxRight.red > 200);
        AssertTrue('ON-position knob G > 200 (white)',   PxRight.green > 200);
        AssertTrue('ON-position knob B > 200 (white)',   PxRight.blue > 200);
      finally
        Reread.Free;
      end;
    finally
      Sw.Free;
    end;
  finally
    Ctl.Free;
  end;
end;

procedure TTyToggleKnobAnimTest.TestHeadlessDefaultSnapsImmediately;
{ Headless (no window handle): setting Checked True snaps raw progress to 1.0
  immediately, so RenderTo draws the on-position right away. Animations now
  default ON, but the snap is gated on HandleAllocated, so handle-less render
  tests still settle to the final state — this keeps the existing pixel tests
  green. }
var
  Ctl: TTyStyleController;
  Sw: TTyToggleAnimProbe;
  Reread: TBGRABitmap;
  PxRight: TBGRAPixel;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss(
      'TyToggleSwitch { background: #444444; color: #FFFFFF; border-width: 0px; }' +
      'TyToggleSwitch:active { background: #3B82F6; }');
    Sw := TTyToggleAnimProbe.Create(nil);
    try
      Sw.Controller := Ctl;
      // animations default ON now; with no window handle SetChecked snaps
      Sw.Checked := True;
      AssertTrue('headless snap: raw progress = 1.0 immediately',
        Abs(Sw.KnobProgress - 1.0) < 1e-9);

      Reread := RenderKnobBitmap(Sw);
      try
        PxRight := Reread.GetPixel(32, 12);
        AssertTrue('snapped ON knob R > 200', PxRight.red > 200);
        AssertTrue('snapped ON knob G > 200', PxRight.green > 200);
        AssertTrue('snapped ON knob B > 200', PxRight.blue > 200);
      finally
        Reread.Free;
      end;
    finally
      Sw.Free;
    end;
  finally
    Ctl.Free;
  end;
end;

procedure TTyToggleKnobAnimTest.TestAnimationsEnabledDefaultsTrue;
{ Motion is on out of the box: a freshly-created toggle switch has
  AnimationsEnabled True by default. (Headless render tests stay green because
  the state-change path still snaps when there is no window handle.) }
var
  Sw: TTyToggleSwitch;
begin
  Sw := TTyToggleSwitch.Create(nil);
  try
    AssertTrue('AnimationsEnabled defaults to True', Sw.AnimationsEnabled);
  finally
    Sw.Free;
  end;
end;

{ TTyToggleSlideTest }

procedure TTyToggleSlideTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.AnimationMode := tamAlways;
  FForm := TForm.CreateNew(nil);
  FSw := TTyToggleAnimProbe.Create(FForm);
  FSw.Parent := FForm;
  FSw.Controller := FCtl;
  FSw.HandleNeeded;
  FSw.OnChange := @Changed;
  FChanges := 0;
  AssertTrue('setup: it has a window', FSw.HandleAllocated);
end;

procedure TTyToggleSlideTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FCtl);
end;

procedure TTyToggleSlideTest.Changed(Sender: TObject);
begin
  Inc(FChanges);
end;

procedure TTyToggleSlideTest.SetBack(Sender: TObject);
begin
  Inc(FChanges);
  if FChanges = 1 then FSw.Checked := False;
end;

procedure TTyToggleSlideTest.CheckKnob(const AWhat: string; AProgress: Single);
begin
  AssertEquals(AWhat, AProgress, FSw.KnobProgress, 1e-6);
end;

procedure TTyToggleSlideTest.PressSpace;
begin
  FSw.Key(True);
  FSw.Key(False);
end;

procedure TTyToggleSlideTest.TestAClickSlides;
begin
  FSw.Click;
  AssertTrue('on', FSw.Checked);
  CheckKnob('not there yet', 0);
  AssertTrue('on its way', FSw.Ticking);
  FSw.StepAnimation(60);
  CheckKnob('half way', 0.5);
  FSw.StepAnimation(60);
  CheckKnob('there', 1);
end;

procedure TTyToggleSlideTest.TestSpaceSlides;
begin
  PressSpace;
  AssertTrue('on', FSw.Checked);
  CheckKnob('not there yet', 0);
  AssertTrue('on its way', FSw.Ticking);
end;

procedure TTyToggleSlideTest.TestToggleSlides;
begin
  FSw.Toggle;
  AssertTrue('on', FSw.Checked);
  CheckKnob('not there yet', 0);
  AssertTrue('on its way', FSw.Ticking);
end;

procedure TTyToggleSlideTest.TestCheckedIsThereAtOnce;
begin
  FSw.Checked := True;
  CheckKnob('on', 1);
  AssertFalse('and nothing moves', FSw.Ticking);
  FSw.Checked := False;
  CheckKnob('off', 0);
  AssertFalse('nor now', FSw.Ticking);
end;

procedure TTyToggleSlideTest.TestCheckedStopsASlideToTheOtherSide;
begin
  FSw.Click;
  FSw.StepAnimation(60);
  CheckKnob('setup: half way to on', 0.5);
  FSw.Checked := False;
  CheckKnob('off, at once', 0);
  AssertFalse('the slide is over', FSw.Ticking);
  FSw.StepAnimation(60);
  CheckKnob('for good', 0);
end;

procedure TTyToggleSlideTest.TestTheValueItAlreadyHasLetsTheSlideGoOn;
begin
  FSw.Click;
  FSw.StepAnimation(60);
  FSw.Checked := True;   // a form that writes back what it was just told
  CheckKnob('where it was', 0.5);
  AssertTrue('still on its way', FSw.Ticking);
end;

procedure TTyToggleSlideTest.TestAnActionIsCode;
var
  a: TAction;
begin
  a := TAction.Create(FForm);
  FSw.Action := a;
  a.Checked := True;
  AssertTrue('setup: the switch follows the action', FSw.Checked);
  CheckKnob('there at once', 1);
  AssertFalse('nothing moves', FSw.Ticking);
end;

procedure TTyToggleSlideTest.TestCheckedSetBackInOnChangeIsCode;
begin
  { a handler that refuses the user's click }
  FSw.OnChange := @SetBack;
  FSw.Click;
  AssertFalse('off again', FSw.Checked);
  AssertEquals('both changes were told', 2, FChanges);
  CheckKnob('where it came from', 0);
  AssertFalse('and does not move', FSw.Ticking);
end;

procedure TTyToggleSlideTest.TestAClickSlidesAgainAfterCode;
begin
  FSw.Checked := True;
  FSw.Click;
  AssertFalse('off', FSw.Checked);
  CheckKnob('not there yet', 1);
  AssertTrue('on its way', FSw.Ticking);
end;

procedure TTyToggleSlideTest.TestSwitchedOffAClickIsThereAtOnce;
begin
  FSw.SetAnimationsEnabled(False);
  FSw.Click;
  CheckKnob('its own switch', 1);
  FSw.SetAnimationsEnabled(True);
  FCtl.AnimationMode := tamNever;
  FSw.Click;
  CheckKnob('the controller''s', 0);
end;

{ ChangeChecked is protected and virtual: a descendant may call it as well as override it. }
procedure TTyToggleSlideTest.TestADescendantsOwnChangeIsCode;
begin
  FSw.Click;
  FSw.StepAnimation(120);
  CheckKnob('setup: a click, slid over', 1);
  FSw.ChangeItself(False);
  AssertFalse('off', FSw.Checked);
  CheckKnob('there at once', 0);
  AssertFalse('nothing moves', FSw.Ticking);
end;

procedure TTyToggleSlideTest.TestARefusedClickLeavesNothingBehind;
begin
  FSw.Refuses := True;
  FSw.Click;
  AssertFalse('setup: refused', FSw.Checked);
  FSw.Refuses := False;
  FSw.Checked := True;
  CheckKnob('set by code, there at once', 1);
  AssertFalse('nothing moves', FSw.Ticking);
end;

procedure TTyToggleSlideTest.TestOnChangeComesOnceEitherWay;
begin
  FSw.Checked := True;
  AssertEquals('code', 1, FChanges);
  FSw.Checked := True;
  AssertEquals('nothing changed', 1, FChanges);
  FSw.Click;
  AssertEquals('a click', 2, FChanges);
  FSw.Toggle;
  AssertEquals('Toggle', 3, FChanges);
end;

initialization
  RegisterTest(TTyToggleKnobXTest);
  RegisterTest(TTyToggleKnobAnimTest);
  RegisterTest(TTyToggleSlideTest);
end.
