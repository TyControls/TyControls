unit test.form.fullscreen;

{$mode objfpc}{$H+}

{ #575: WindowState := wsFullScreen on a TTyForm is a real full screen on Windows -- the whole
  monitor, taskbar area included, square corners, no resize zone, no title-bar drag -- where
  LCL-Win32 used to maximize; and a normal window the application sized to its whole monitor
  gets the square corners too.

  Real windows: the forms are shown on the work area (the suites run on a hidden desktop), so
  the widgetset reports their size changes and LCL fires OnWindowStateChange as it would on a
  desktop. The window effect is read through TyLastWindowEffect (the effect the form last
  applied): its corner preference -- TyRadiusToCornerPref, what DWM is given -- is 1 (square) for
  a maximized window and 2 (round) for a normal one with the StyleOverride's 8 px radius, so the
  quantity varies between the two states. }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, ExtCtrls, fpcunit, testregistry
  {$IFDEF LCLWin32}, LCLType, LCLIntf, Windows, tyControls.Types, tyControls.Form, tyControls.WindowEffects,
  tyControls.PlatformWS{$ENDIF};

{$IFDEF LCLWin32}
type
  TFormFullScreenTest = class(TTestCase)
  private
    FForms: TList;
    FChanges: Integer;
    FSeen: TWindowState;
    FSeenBounds: TRect;
    FModalForm: TTyForm;
    FModalState: TWindowState;
    FModalBounds: TRect;
    procedure StateChanged(Sender: TObject);
    procedure FullScreenOnShow(Sender: TObject);
    procedure NormalWhenFullScreen(Sender: TObject);
    procedure ModalOnShow(Sender: TObject);
    procedure CloseModal(Data: PtrInt);
    function NewForm: TTyForm;
    function NewShownForm: TTyForm;
    procedure AssertRect(const AMsg: string; const AExpected, AActual: TRect);
    procedure AssertFullScreen(const AMsg: string; AForm: TTyForm);
    procedure NativeMaximize(AForm: TTyForm);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestFullScreenCoversTheWholeMonitor;
    procedure TestTheTaskbarAreaIsCoveredToo;
    procedure TestNormalToFullScreenToNormal;
    procedure TestEngineMaximizedToFullScreenAndBack;
    procedure TestNativeMaximizedToFullScreenAndBack;
    procedure TestMaximizedToFullScreenToNormalGivesTheBoundsFromBeforeTheMaximize;
    procedure TestOnWindowStateChangeFiresOnceEachWay;
    procedure TestMinimizedFullScreenComesBackFullScreen;
    procedure TestFullScreenBeforeTheFirstShow;
    procedure TestFullScreenFromOnShow;
    procedure TestAFixedFormGoesFullScreen;
    procedure TestNoResizeZoneAndNoDragInFullScreen;
    procedure TestTheMaximizeButtonAndDoubleClickLeaveFullScreen;
    procedure TestThroughATFormReference;
    procedure TestAMonitorSizedNormalWindowHasSquareCorners;
    procedure TestTheDesignerAndAnEmbeddedFormAreUntouched;
    // the review of #575
    procedure TestNativeMaximizedHiddenThenFullScreen;
    procedure TestATFormReferenceMaximizeLeavesFullScreen;
    procedure TestATFormReferenceNormalLeavesFullScreen;
    procedure TestSetRestoredBoundsInFullScreen;
    procedure TestFullScreenOnAMinimizedWindow;
    procedure TestAMinimizedFullScreenLeavesWithOneEvent;
    procedure TestAMinimizedEngineMaximizeRestoresWithOneEvent;
    procedure TestTheSystemsMaximizeComesBackAsTheSystems;
    procedure TestADisplayChangeRefitsTheWindow;
    procedure TestADpiChangeRefitsAndScalesTheRestore;
    procedure TestOneEffectApplyPerTransition;
    procedure TestMaxConstraintsAsTheSystemsMaximize;
    procedure TestADialogLeavesByDoubleClick;
    procedure TestSetInOnCreate;
    procedure TestSetTwice;
    procedure TestAHandlerThatSetsItAgain;
    procedure TestShowModal;
    procedure TestRollUpAndFullScreen;
    procedure TestStyleChangesInAndAfterFullScreen;
    procedure TestFreedInFullScreen;
    procedure TestMinimizeAndRestoreThroughTheWidgetset;
    procedure TestHideAndShow;
    procedure TestRecreateWnd;
  end;
{$ENDIF}

implementation

{$IFDEF LCLWin32}
type
  TFsForm = class(TTyForm)
  public
    function Engine: TTyChromeEngine;
  end;

  { Sets wsFullScreen where an OnCreate handler would (TCustomForm.AfterConstruction -> DoCreate). }
  TCreateFsForm = class(TFsForm)
  protected
    procedure DoCreate; override;
  end;

  { A form being designed, with a window: the designer's (see test.form.design). }
  TDesignFsForm = class(TFsForm)
  public
    procedure ForceDesigning(AValue: Boolean);
  end;

  TBarAccess = class(TTyCustomTitleBar);
  TFormAccess = class(TCustomForm);

function TFsForm.Engine: TTyChromeEngine;
begin
  Result := FEngine;
end;

procedure TCreateFsForm.DoCreate;
begin
  inherited DoCreate;
  WindowState := wsFullScreen;
end;

procedure TDesignFsForm.ForceDesigning(AValue: Boolean);
begin
  SetDesigning(AValue, False);
end;

var
  WidgetSetReady: Boolean = False;

procedure NeedWidgetSet;
begin
  if WidgetSetReady then Exit;
  Forms.Application.Initialize;
  WidgetSetReady := True;
end;

function RectStr(const R: TRect): string;
begin
  Result := Format('(%d,%d %d,%d)', [R.Left, R.Top, R.Right, R.Bottom]);
end;

function CornerPref: Integer;
begin
  Result := TyRadiusToCornerPref(TyLastWindowEffect.RadiusPx, TyLastWindowEffect.Maximized);
end;

function WindowRectOf(AForm: TCustomForm): TRect;
var r: Windows.RECT;
begin
  GetWindowRect(AForm.Handle, @r);
  Result := Types.Rect(r.Left, r.Top, r.Right, r.Bottom);
end;

function HasThickFrame(AForm: TCustomForm): Boolean;
begin
  Result := (GetWindowLongPtr(AForm.Handle, GWL_STYLE) and WS_THICKFRAME) <> 0;
end;

function FsEngine(AForm: TTyForm): TTyChromeEngine;
begin
  Result := TFsForm(AForm).Engine;
end;

procedure TFormFullScreenTest.SetUp;
begin
  NeedWidgetSet;
  FForms := TList.Create;
  FChanges := 0;
  FSeen := wsNormal;
end;

procedure TFormFullScreenTest.TearDown;
var i: Integer;
begin
  TyResetTestPlatform;
  for i := FForms.Count - 1 downto 0 do
    TObject(FForms[i]).Free;
  FForms.Free;
end;

procedure TFormFullScreenTest.StateChanged(Sender: TObject);
begin
  Inc(FChanges);
  FSeen := TCustomForm(Sender).WindowState;
  FSeenBounds := TCustomForm(Sender).BoundsRect;
end;

procedure TFormFullScreenTest.FullScreenOnShow(Sender: TObject);
begin
  TTyForm(Sender).OnShow := nil;
  TTyForm(Sender).WindowState := wsFullScreen;   // what the energy example's --fullscreen does
end;

procedure TFormFullScreenTest.NormalWhenFullScreen(Sender: TObject);
begin
  StateChanged(Sender);
  if FSeen = wsFullScreen then TTyForm(Sender).WindowState := wsNormal;
end;

procedure TFormFullScreenTest.ModalOnShow(Sender: TObject);
begin
  TTyForm(Sender).OnShow := nil;
  TTyForm(Sender).WindowState := wsFullScreen;
  Application.QueueAsyncCall(@CloseModal, 0);   // the modal loop's first idle closes it
end;

procedure TFormFullScreenTest.CloseModal(Data: PtrInt);
begin
  FModalState := FModalForm.WindowState;
  FModalBounds := FModalForm.BoundsRect;
  FModalForm.ModalResult := mrOk;
end;

{ A form with a title bar on top, 400 x 300 on the primary work area, round corners asked for. }
function TFormFullScreenTest.NewForm: TTyForm;
var
  bar: TTyTitleBar;
  wa: TRect;
begin
  Result := TFsForm.CreateNew(nil);
  FForms.Add(Result);
  bar := TTyTitleBar.Create(Result);
  bar.Parent := Result;
  bar.Align := alTop;
  wa := Screen.PrimaryMonitor.WorkareaRect;
  Result.SetBounds(wa.Left + 64, wa.Top + 64, 400, 300);
  Result.StyleOverride := 'border-radius: 8px; window-shadow: true';
end;

function TFormFullScreenTest.NewShownForm: TTyForm;
begin
  Result := NewForm;
  Result.Visible := True;
  Application.ProcessMessages;
end;

procedure TFormFullScreenTest.AssertRect(const AMsg: string; const AExpected, AActual: TRect);
begin
  AssertTrue(AMsg + ': expected ' + RectStr(AExpected) + ', got ' + RectStr(AActual),
    Types.EqualRect(AExpected, AActual));
end;

procedure TFormFullScreenTest.AssertFullScreen(const AMsg: string; AForm: TTyForm);
var mon: TRect;
begin
  mon := AForm.Monitor.BoundsRect;
  AssertEquals(AMsg + ': WindowState', Ord(wsFullScreen), Ord(AForm.WindowState));
  AssertRect(AMsg + ': BoundsRect is the monitor', mon, AForm.BoundsRect);
  AssertRect(AMsg + ': so is the window', mon, WindowRectOf(AForm));
  AssertFalse(AMsg + ': not the system''s maximize', IsZoomed(AForm.Handle));
  AssertFalse(AMsg + ': not minimized', IsIconic(AForm.Handle));
  AssertEquals(AMsg + ': square corners', 1, CornerPref);
end;

{ The system's own maximize, through the caption button (Aero Snap's path), as the window-state
  suite does it; ignored where the desktop gives the window no native maximize styles. }
procedure TFormFullScreenTest.NativeMaximize(AForm: TTyForm);
begin
  AForm.TitleBar.MaxButton.OnClick(AForm.TitleBar.MaxButton);
  if not IsZoomed(AForm.Handle) then
    Ignore('The desktop did not maximize the window natively');
end;

procedure TFormFullScreenTest.TestFullScreenCoversTheWholeMonitor;
var
  f: TTyForm;
begin
  // Red: LCL-Win32 maximizes for wsFullScreen (SW_SHOWMAXIMIZED) -- the work area, wsMaximized.
  f := NewShownForm;
  AssertEquals('setup: round corners while normal', 2, CornerPref);
  f.WindowState := wsFullScreen;
  AssertFullScreen('full screen', f);
  AssertTrue('the effect is the maximized one', TyLastWindowEffect.Maximized);
  AssertTrue('the title bar shows the restore button',
    f.TitleBar.MaxButton.Kind = cbkRestore);
end;

procedure TFormFullScreenTest.TestTheTaskbarAreaIsCoveredToo;
var
  f: TTyForm;
  mon, wa: TRect;
begin
  f := NewShownForm;
  f.WindowState := wsFullScreen;
  mon := f.Monitor.BoundsRect;
  wa := f.Monitor.WorkareaRect;
  // A monitor without a taskbar area (no work area cut off) cannot tell: said so, not passed
  // silently.
  if Types.EqualRect(mon, wa) then
    Ignore('This monitor has no area outside its work area: "the monitor, not the work area" '
      + 'cannot be told apart here');
  AssertFalse('the monitor, not the work area', Types.EqualRect(wa, f.BoundsRect));
end;

procedure TFormFullScreenTest.TestNormalToFullScreenToNormal;
var
  f: TTyForm;
  b0: TRect;
begin
  // Red: the window stays at the work area / the restore loses the bounds.
  f := NewShownForm;
  b0 := f.BoundsRect;
  f.WindowState := wsFullScreen;
  AssertFullScreen('in', f);
  f.WindowState := wsNormal;
  AssertEquals('state', Ord(wsNormal), Ord(f.WindowState));
  AssertRect('back where it was', b0, f.BoundsRect);
  AssertEquals('round corners again', 2, CornerPref);
  AssertTrue('resizable again', f.ResizableInForce);
  AssertTrue('the sizing frame is back', HasThickFrame(f));
  AssertTrue('the maximize button again', f.TitleBar.MaxButton.Kind = cbkMax);
end;

procedure TFormFullScreenTest.TestEngineMaximizedToFullScreenAndBack;
var
  f: TTyForm;
  b0, bMax: TRect;
begin
  // Red: leaving to wsMaximized must give the maximized window, and its restore the normal one.
  f := NewShownForm;
  b0 := f.BoundsRect;
  FsEngine(f).MaximizeToWorkArea;   // the engine's own maximize (a form shown maximized)
  bMax := f.BoundsRect;
  AssertEquals('setup: maximized', Ord(wsMaximized), Ord(f.WindowState));
  f.WindowState := wsFullScreen;
  AssertFullScreen('in, from maximized', f);
  f.WindowState := wsMaximized;
  AssertEquals('maximized again', Ord(wsMaximized), Ord(f.WindowState));
  AssertTrue('by the chrome', FsEngine(f).Maximized);
  AssertRect('the maximized rect', bMax, f.BoundsRect);
  AssertEquals('square corners (maximized)', 1, CornerPref);
  f.WindowState := wsNormal;
  AssertEquals('then normal', Ord(wsNormal), Ord(f.WindowState));
  AssertRect('the bounds from before the maximize', b0, f.BoundsRect);
end;

procedure TFormFullScreenTest.TestNativeMaximizedToFullScreenAndBack;
var
  f: TTyForm;
  b0, bMax: TRect;
begin
  // Red: the system's maximize must give way to the full screen, and its normal bounds survive.
  f := NewShownForm;
  b0 := f.BoundsRect;
  NativeMaximize(f);
  bMax := f.BoundsRect;
  f.WindowState := wsFullScreen;
  AssertFullScreen('in, from the system''s maximize', f);
  f.WindowState := wsMaximized;
  AssertEquals('maximized again', Ord(wsMaximized), Ord(f.WindowState));
  AssertRect('as the system maximized it', bMax, f.BoundsRect);
  f.WindowState := wsNormal;
  AssertEquals('then normal', Ord(wsNormal), Ord(f.WindowState));
  AssertRect('the bounds from before the maximize', b0, f.BoundsRect);
end;

procedure TFormFullScreenTest.TestMaximizedToFullScreenToNormalGivesTheBoundsFromBeforeTheMaximize;
var
  f: TTyForm;
  b0: TRect;
begin
  // Red: the bounds saved on entering are the maximized ones.
  f := NewShownForm;
  b0 := f.BoundsRect;
  FsEngine(f).MaximizeToWorkArea;
  f.WindowState := wsFullScreen;
  f.WindowState := wsNormal;
  AssertEquals('engine maximize: normal', Ord(wsNormal), Ord(f.WindowState));
  AssertRect('engine maximize: from before it', b0, f.BoundsRect);
  AssertFalse('not maximized any more', FsEngine(f).Maximized);
  NativeMaximize(f);
  f.WindowState := wsFullScreen;
  f.WindowState := wsNormal;
  AssertEquals('system maximize: normal', Ord(wsNormal), Ord(f.WindowState));
  AssertRect('system maximize: from before it', b0, f.BoundsRect);
end;

procedure TFormFullScreenTest.TestOnWindowStateChangeFiresOnceEachWay;
var
  f: TTyForm;
  b0, bMax: TRect;
begin
  // Red: no event (the size reports say wsNormal), or one per size report.
  f := NewShownForm;
  b0 := f.BoundsRect;
  f.OnWindowStateChange := @StateChanged;
  f.WindowState := wsFullScreen;
  AssertEquals('entering: once', 1, FChanges);
  AssertEquals('with the new state in', Ord(wsFullScreen), Ord(FSeen));
  AssertRect('and the window already there', f.Monitor.BoundsRect, FSeenBounds);
  f.WindowState := wsNormal;
  AssertEquals('leaving: once', 2, FChanges);
  AssertEquals('wsNormal in it', Ord(wsNormal), Ord(FSeen));
  AssertRect('back where it was by then', b0, FSeenBounds);
  FsEngine(f).ToggleMaximize;   // the caption button: the system's or the engine's maximize
  AssertEquals('setup: maximized', Ord(wsMaximized), Ord(f.WindowState));
  bMax := f.BoundsRect;
  FChanges := 0;
  f.WindowState := wsFullScreen;
  AssertEquals('from maximized: once', 1, FChanges);
  AssertEquals('wsFullScreen in it', Ord(wsFullScreen), Ord(FSeen));
  f.WindowState := wsMaximized;
  AssertEquals('back to maximized: once', 2, FChanges);
  AssertEquals('wsMaximized in it', Ord(wsMaximized), Ord(FSeen));
  AssertRect('maximized by then', bMax, FSeenBounds);
end;

procedure TFormFullScreenTest.TestMinimizedFullScreenComesBackFullScreen;
var
  f: TTyForm;
begin
  // Red: the restore brings back a window the chrome no longer calls full screen.
  f := NewShownForm;
  f.WindowState := wsFullScreen;
  f.WindowState := wsMinimized;
  AssertTrue('setup: minimized', IsIconic(f.Handle));
  AssertEquals('minimized state', Ord(wsMinimized), Ord(f.WindowState));
  f.WindowState := wsFullScreen;   // restored from code
  AssertFullScreen('restored from code', f);
  f.WindowState := wsMinimized;
  ShowWindow(f.Handle, SW_RESTORE);   // restored by the system (the taskbar button)
  AssertFullScreen('restored by the system', f);
end;

procedure TFormFullScreenTest.TestFullScreenBeforeTheFirstShow;
var
  f: TTyForm;
  b0: TRect;
begin
  // Red: the widgetset shows it maximized (SW_SHOWMAXIMIZED for wsFullScreen).
  f := NewForm;
  b0 := f.BoundsRect;
  f.WindowState := wsFullScreen;   // as the .lfm leaves it
  f.OnWindowStateChange := @StateChanged;
  f.Visible := True;
  Application.ProcessMessages;
  AssertFullScreen('shown full screen', f);
  AssertEquals('it was wsFullScreen all along: no OnWindowStateChange', 0, FChanges);
  f.WindowState := wsNormal;
  AssertRect('normal: the designed bounds', b0, f.BoundsRect);
end;

procedure TFormFullScreenTest.TestFullScreenFromOnShow;
var
  f: TTyForm;
begin
  // Red: the widgetset's ShowHide, right after OnShow, maximizes the window.
  f := NewForm;
  f.OnShow := @FullScreenOnShow;
  f.Visible := True;
  Application.ProcessMessages;
  AssertFullScreen('full screen from OnShow', f);
end;

procedure TFormFullScreenTest.TestAFixedFormGoesFullScreen;
var
  f: TTyForm;
  b0: TRect;
begin
  // Red: a Resizable = False form is not maximized by the system either, so it stays put.
  f := NewForm;
  f.Resizable := False;
  f.Visible := True;
  b0 := f.BoundsRect;
  f.WindowState := wsFullScreen;
  AssertFullScreen('fixed, full screen', f);
  f.WindowState := wsNormal;
  AssertRect('and back', b0, f.BoundsRect);
  AssertFalse('still fixed', f.ResizableInForce);
end;

procedure TFormFullScreenTest.TestNoResizeZoneAndNoDragInFullScreen;
var
  f: TTyForm;
  p: TPoint;
  mon: TRect;
begin
  // Red: the window keeps its sizing frame, its edge answers HTLEFT, its title bar's top strip
  // resizes, a press on the title bar arms a drag that the system's move loop takes.
  f := NewShownForm;
  AssertTrue('setup: resizable', f.ResizableInForce);
  AssertTrue('setup: the bar''s top strip resizes', TBarAccess(f.TitleBar).OnTopEdge(0));
  f.WindowState := wsFullScreen;
  mon := f.BoundsRect;
  AssertFalse('no edge resize (TTySizeBox asks this)', f.ResizableInForce);
  AssertFalse('no sizing frame', HasThickFrame(f));
  AssertFalse('no OS-resizable window (the status bar grip asks this)', TyWindowResizable(f));
  AssertFalse('no maximize box (Win+Up)',
    (GetWindowLongPtr(f.Handle, GWL_STYLE) and WS_MAXIMIZEBOX) <> 0);
  AssertFalse('no top strip on the title bar', TBarAccess(f.TitleBar).OnTopEdge(0));
  p := Types.Point(mon.Left + 1, mon.Top + 200);
  AssertEquals('the left edge is client', HTCLIENT,
    SendMessage(f.Handle, WM_NCHITTEST, 0, MAKELPARAM(Word(p.X), Word(p.Y))));
  p := Types.Point(mon.Left + 200, mon.Top + 2);
  AssertFalse('no caption band to drag by',
    SendMessage(f.Handle, WM_NCHITTEST, 0, MAKELPARAM(Word(p.X), Word(p.Y))) = HTCAPTION);
  TyTestPlatform.Active := True;
  TyTestPlatform.Traits := [ftrModalMove, ftrNativeResize];   // Win32's
  TyTestPlatform.SystemMoveStarts := True;
  p := Types.Point(mon.Left + 200, mon.Top + 10);
  FsEngine(f).TitleBarDragBegin(p);
  AssertFalse('no drag armed', FsEngine(f).Dragging);
  FsEngine(f).TitleBarDragUpdate(Types.Point(p.X + 60, p.Y + 40));
  AssertEquals('no system move', 0, TyTestPlatform.SystemMoves);
  f.BorderIcons := f.BorderIcons;   // re-applies the frame (TyApplyWindowFrame records it)
  AssertTrue('the frame says full screen', TyTestPlatform.LastFrame.FullScreen);
  AssertFalse('and not resizable', TyTestPlatform.LastFrame.Resizable);
  TyResetTestPlatform;
  AssertFullScreen('still full screen', f);
end;

procedure TFormFullScreenTest.TestTheMaximizeButtonAndDoubleClickLeaveFullScreen;
var
  f: TTyForm;
  b0, bMax: TRect;
begin
  // Red: the button / double-click maximizes (or restores) instead of leaving full screen.
  f := NewShownForm;
  b0 := f.BoundsRect;
  f.WindowState := wsFullScreen;
  f.TitleBar.MaxButton.OnClick(f.TitleBar.MaxButton);
  AssertEquals('the button: back to normal', Ord(wsNormal), Ord(f.WindowState));
  AssertRect('the button: where it was', b0, f.BoundsRect);
  f.WindowState := wsFullScreen;
  FsEngine(f).TitleBarDblClick;
  AssertEquals('double-click: back to normal', Ord(wsNormal), Ord(f.WindowState));
  AssertRect('double-click: where it was', b0, f.BoundsRect);
  FsEngine(f).MaximizeToWorkArea;
  bMax := f.BoundsRect;
  f.WindowState := wsFullScreen;
  FsEngine(f).TitleBarDblClick;
  AssertEquals('from maximized: back to maximized', Ord(wsMaximized), Ord(f.WindowState));
  AssertRect('the maximized rect', bMax, f.BoundsRect);
end;

procedure TFormFullScreenTest.TestThroughATFormReference;
var
  f: TTyForm;
  b0: TRect;
begin
  // Red: TCustomForm's setter shows the window with SW_SHOWFULLSCREEN, which LCL-Win32
  // turns into SW_SHOWMAXIMIZED; and it writes the state before, so nothing is told.
  f := NewShownForm;
  b0 := f.BoundsRect;
  f.OnWindowStateChange := @StateChanged;
  TCustomForm(f).WindowState := wsFullScreen;
  AssertFullScreen('through a TForm reference', f);
  AssertEquals('told once', 1, FChanges);
  AssertEquals('with wsFullScreen in it', Ord(wsFullScreen), Ord(FSeen));
  TCustomForm(f).WindowState := wsNormal;
  AssertEquals('left through it: normal', Ord(wsNormal), Ord(f.WindowState));
  AssertRect('where it was', b0, f.BoundsRect);
  AssertTrue('the sizing frame is back', HasThickFrame(f));
  AssertEquals('told once more', 2, FChanges);
  AssertEquals('round corners', 2, CornerPref);
end;

procedure TFormFullScreenTest.TestAMonitorSizedNormalWindowHasSquareCorners;
var
  f: TTyForm;
  b0: TRect;
  n: Cardinal;
begin
  // Red: the corners follow the maximize only (#575, the BoundsRect := Monitor.BoundsRect idiom).
  f := NewShownForm;
  b0 := f.BoundsRect;
  AssertEquals('setup: round', 2, CornerPref);
  n := TyWindowEffectApplies;
  f.Left := f.Left + 10;   // a move that changes nothing
  Application.ProcessMessages;
  AssertEquals('a plain move applies nothing', n, TyWindowEffectApplies);
  f.BoundsRect := f.Monitor.BoundsRect;
  Application.ProcessMessages;
  AssertEquals('covering its monitor: square', 1, CornerPref);
  AssertEquals('still a normal window', Ord(wsNormal), Ord(f.WindowState));
  AssertTrue('still resizable', f.ResizableInForce);
  AssertTrue('still its sizing frame', HasThickFrame(f));
  n := TyWindowEffectApplies;
  f.BoundsRect := f.Monitor.BoundsRect;   // again: the answer has not changed
  Application.ProcessMessages;
  AssertEquals('not applied again', n, TyWindowEffectApplies);
  f.BoundsRect := b0;
  Application.ProcessMessages;
  AssertEquals('smaller again: round', 2, CornerPref);
  AssertTrue('applied once more', TyWindowEffectApplies > n);
end;

procedure TFormFullScreenTest.TestTheDesignerAndAnEmbeddedFormAreUntouched;
var
  f: TTyForm;
  df: TDesignFsForm;
  host: TPanel;
  b0: TRect;
  n: Cardinal;
begin
  // Red if the full screen reaches past an embedded form (its host) or the design surface.
  f := NewForm;   // the host window, shown
  f.Visible := True;
  host := TPanel.Create(f);
  host.BevelOuter := bvNone;
  host.Align := alClient;
  host.Parent := f;
  f := NewForm;
  f.Parent := host;
  f.SetBounds(10, 10, 300, 200);
  f.Visible := True;
  b0 := f.BoundsRect;
  f.WindowState := wsFullScreen;
  AssertEquals('embedded: stays normal', Ord(wsNormal), Ord(f.WindowState));
  AssertRect('embedded: bounds untouched', b0, f.BoundsRect);
  n := TyWindowEffectApplies;
  f.BoundsRect := Types.Rect(-100, -100, 4000, 4000);   // larger than any monitor
  Application.ProcessMessages;
  AssertEquals('embedded: no window effect of its own', n, TyWindowEffectApplies);

  df := TDesignFsForm.CreateNew(nil);
  FForms.Add(df);
  TTyTitleBar.Create(df).Parent := df;
  df.SetBounds(64, 64, 400, 300);
  df.ForceDesigning(True);
  df.HandleNeeded;
  df.WindowState := wsFullScreen;
  AssertEquals('designer: the value is kept for the form file', Ord(wsFullScreen),
    Ord(df.WindowState));
  AssertTrue('designer: still resizable', df.ResizableInForce);
  // what the full screen's widgetset hook would take over: the designer's window is the LCL's
  LCLIntf.ShowWindow(df.Handle, SW_SHOWFULLSCREEN);
  AssertTrue('designer: not the form''s own full screen', df.ResizableInForce);
  AssertTrue('designer: the LCL showed it as it does (maximized)', IsZoomed(df.Handle));
  df.WindowState := wsNormal;
  df.ForceDesigning(False);
end;

{ ===== the review of #575 ===== }

procedure TFormFullScreenTest.TestNativeMaximizedHiddenThenFullScreen;
var
  f: TTyForm;
  b0: TRect;
begin
  // Red (R1): entered while hidden, the system's maximize is not undone (its restore needs a
  // visible window): a "full screen" at the old normal bounds once shown.
  f := NewShownForm;
  b0 := f.BoundsRect;
  NativeMaximize(f);
  f.Visible := False;
  f.WindowState := wsFullScreen;
  f.Visible := True;
  Application.ProcessMessages;
  AssertFullScreen('shown full screen', f);
  f.WindowState := wsNormal;
  AssertRect('normal: the bounds from before the maximize', b0, f.BoundsRect);
  f.WindowState := wsFullScreen;
  f.WindowState := wsMaximized;
  AssertEquals('maximized', Ord(wsMaximized), Ord(f.WindowState));
  AssertRect('the work area', f.Monitor.WorkareaRect, f.BoundsRect);
end;

procedure TFormFullScreenTest.TestATFormReferenceMaximizeLeavesFullScreen;
var
  f: TTyForm;
  b0: TRect;
begin
  // Red (R2): the hook let SW_SHOWMAXIMIZED through: maximized by the system AND in its own
  // full screen, no frame.
  f := NewShownForm;
  b0 := f.BoundsRect;
  f.WindowState := wsFullScreen;
  f.OnWindowStateChange := @StateChanged;
  TCustomForm(f).WindowState := wsMaximized;
  AssertEquals('maximized', Ord(wsMaximized), Ord(f.WindowState));
  AssertEquals('told once', 1, FChanges);
  AssertRect('the work area', f.Monitor.WorkareaRect, f.BoundsRect);
  AssertTrue('the sizing frame is back', HasThickFrame(f));
  f.TitleBar.MaxButton.OnClick(f.TitleBar.MaxButton);
  AssertEquals('the button restores it', Ord(wsNormal), Ord(f.WindowState));
  AssertFalse('not left maximized by the system', IsZoomed(f.Handle));
  AssertRect('where it was', b0, f.BoundsRect);
end;

procedure TFormFullScreenTest.TestATFormReferenceNormalLeavesFullScreen;
var
  f: TTyForm;
  b0: TRect;
begin
  // Red (R4): wsNormal through TCustomForm's setter said wsNormal and left the window covering
  // the monitor without a frame; a wsFullScreen after it did nothing.
  f := NewShownForm;
  b0 := f.BoundsRect;
  f.WindowState := wsFullScreen;
  TCustomForm(f).WindowState := wsNormal;
  AssertEquals('normal', Ord(wsNormal), Ord(f.WindowState));
  AssertRect('where it was', b0, f.BoundsRect);
  AssertTrue('resizable again', f.ResizableInForce);
  f.WindowState := wsFullScreen;
  AssertFullScreen('and in again', f);
end;

procedure TFormFullScreenTest.TestSetRestoredBoundsInFullScreen;
var
  f: TTyForm;
begin
  // Red (R3): LCL's SetRestoredBounds (wsNormal, SetBounds, back) put the window at the rect it
  // was handed while still saying wsFullScreen, with no frame.
  f := NewShownForm;
  f.WindowState := wsFullScreen;
  TFormAccess(f).SetRestoredBounds(100, 100, 500, 400, False);
  AssertFullScreen('still full screen', f);
  f.WindowState := wsNormal;
  AssertRect('normal: the bounds it was handed', Types.Rect(100, 100, 600, 500), f.BoundsRect);
end;

procedure TFormFullScreenTest.TestFullScreenOnAMinimizedWindow;
var
  f: TTyForm;
begin
  // Red (R5): it read wsFullScreen while still minimized, and a later wsFullScreen did nothing.
  f := NewShownForm;
  f.WindowState := wsMinimized;
  AssertTrue('setup: minimized', IsIconic(f.Handle));
  f.OnWindowStateChange := @StateChanged;
  f.WindowState := wsFullScreen;
  AssertFullScreen('restored, full screen', f);
  AssertEquals('told once', 1, FChanges);
end;

procedure TFormFullScreenTest.TestAMinimizedFullScreenLeavesWithOneEvent;
var
  f: TTyForm;
  b0: TRect;
begin
  // Red (R6): a transient wsFullScreen from the restore's size report, then the target.
  f := NewShownForm;
  b0 := f.BoundsRect;
  f.WindowState := wsFullScreen;
  f.WindowState := wsMinimized;
  f.OnWindowStateChange := @StateChanged;
  f.WindowState := wsNormal;
  AssertEquals('normal', Ord(wsNormal), Ord(f.WindowState));
  AssertFalse('on the screen', IsIconic(f.Handle));
  AssertRect('where it was', b0, f.BoundsRect);
  AssertEquals('told once', 1, FChanges);
  AssertEquals('with wsNormal in it', Ord(wsNormal), Ord(FSeen));
end;

procedure TFormFullScreenTest.TestAMinimizedEngineMaximizeRestoresWithOneEvent;
var
  f: TTyForm;
  b0: TRect;
begin
  // Red (R6, the engine's maximize): the same pattern -- wsMaximized from the restore, then wsNormal.
  f := NewShownForm;
  b0 := f.BoundsRect;
  FsEngine(f).MaximizeToWorkArea;
  f.WindowState := wsMinimized;
  f.OnWindowStateChange := @StateChanged;
  f.WindowState := wsNormal;
  AssertEquals('normal', Ord(wsNormal), Ord(f.WindowState));
  AssertRect('where it was', b0, f.BoundsRect);
  AssertEquals('told once', 1, FChanges);
end;

procedure TFormFullScreenTest.TestTheSystemsMaximizeComesBackAsTheSystems;
var
  f: TTyForm;
  b0: TRect;
begin
  // Red (R7): leaving to wsMaximized gave the engine's maximize after the system's.
  f := NewShownForm;
  b0 := f.BoundsRect;
  NativeMaximize(f);
  f.WindowState := wsFullScreen;
  f.OnWindowStateChange := @StateChanged;
  f.WindowState := wsMaximized;
  AssertTrue('the system''s maximize again', IsZoomed(f.Handle));
  AssertTrue('the chrome knows it is the system''s', FsEngine(f).NativeMaximized);
  AssertEquals('told once', 1, FChanges);
  AssertEquals('maximized', Ord(wsMaximized), Ord(f.WindowState));
  f.WindowState := wsNormal;
  AssertRect('the system restores the bounds from before', b0, f.BoundsRect);
end;

procedure TFormFullScreenTest.TestADisplayChangeRefitsTheWindow;
var
  f: TTyForm;
begin
  // Red (R8): nothing re-fits the window when the display changes under it. (No real display
  // change is possible here: the window is moved off the monitor rect, then told.)
  f := NewShownForm;
  f.WindowState := wsFullScreen;
  f.BoundsRect := Types.Rect(0, 0, 800, 600);   // what a resolution change leaves
  SendMessage(f.Handle, WM_DISPLAYCHANGE, 32, MAKELPARAM(1920, 1080));
  Application.ProcessMessages;
  AssertFullScreen('covering its monitor again', f);
end;

procedure TFormFullScreenTest.TestADpiChangeRefitsAndScalesTheRestore;
var
  f: TTyForm;
  b0: TRect;
  ppi: Integer;
begin
  // Red (R8): the DPI change rescales the bounds (the window shrinks off the monitor) and the
  // normal bounds come back at the old scale.
  f := NewShownForm;
  b0 := f.BoundsRect;
  ppi := f.Font.PixelsPerInch;
  f.WindowState := wsFullScreen;
  { What TCustomForm.WMDPIChanged does for a move to a monitor at 1.5 x the PPI, then the
    message the window gets with it. }
  f.AutoAdjustLayout(lapAutoAdjustForDPI, ppi, ppi * 3 div 2, f.Width, f.Width * 3 div 2);
  SendMessage(f.Handle, WM_DPICHANGED, MAKEWPARAM(ppi * 3 div 2, ppi * 3 div 2), 0);
  Application.ProcessMessages;
  AssertFullScreen('covering its monitor again', f);
  f.WindowState := wsNormal;
  AssertEquals('normal: the width at the new scale', b0.Width * 3 div 2, f.Width);
  AssertEquals('normal: the height at the new scale', b0.Height * 3 div 2, f.Height);
  AssertEquals('normal: where it was', b0.Left, f.Left);
end;

procedure TFormFullScreenTest.TestOneEffectApplyPerTransition;
var
  f: TTyForm;
  n: Cardinal;
begin
  // Red (R9): entering applied the effect twice, and the next move once more.
  f := NewShownForm;
  n := TyWindowEffectApplies;
  f.WindowState := wsFullScreen;
  AssertEquals('entering: once', n + 1, TyWindowEffectApplies);
  f.Left := f.Left;   // a no-op
  f.BoundsRect := f.Monitor.BoundsRect;
  Application.ProcessMessages;
  AssertEquals('nothing after it', n + 1, TyWindowEffectApplies);
  f.WindowState := wsNormal;
  AssertEquals('leaving: once', n + 2, TyWindowEffectApplies);
  NativeMaximize(f);
  n := TyWindowEffectApplies;
  f.WindowState := wsFullScreen;   // the system's maximize undone on the way in: still one
  AssertEquals('entering from the system''s maximize: once', n + 1, TyWindowEffectApplies);
  f.WindowState := wsMaximized;
  AssertEquals('back to it: once', n + 2, TyWindowEffectApplies);
end;

procedure TFormFullScreenTest.TestMaxConstraintsAsTheSystemsMaximize;
var
  f: TTyForm;
  mon, maxed: TRect;
begin
  { Settled: a maximum size keeps the window that size, as the system's maximize does
    (MaximizedWindowRect): at the monitor's corner. The state says wsFullScreen. }
  f := NewShownForm;
  f.Constraints.MaxWidth := 800;
  f.Constraints.MaxHeight := 600;
  NativeMaximize(f);
  maxed := f.BoundsRect;
  f.WindowState := wsNormal;
  f.WindowState := wsFullScreen;
  mon := f.Monitor.BoundsRect;
  AssertEquals('state', Ord(wsFullScreen), Ord(f.WindowState));
  AssertRect('at the monitor''s corner, at its maximum size',
    Types.Rect(mon.Left, mon.Top, mon.Left + 800, mon.Top + 600), f.BoundsRect);
  AssertEquals('as the system''s maximize sizes it: width', maxed.Width, f.Width);
  AssertEquals('height', maxed.Height, f.Height);
end;

procedure TFormFullScreenTest.TestADialogLeavesByDoubleClick;
var
  f: TTyForm;
  b0: TRect;
begin
  // Red if a window without a maximize button cannot leave by the double-click.
  f := NewShownForm;
  f.BorderStyle := bsDialog;
  b0 := f.BoundsRect;
  f.WindowState := wsFullScreen;
  AssertFullScreen('a dialog, full screen', f);
  FsEngine(f).TitleBarDblClick;
  AssertEquals('double-click: normal', Ord(wsNormal), Ord(f.WindowState));
  AssertRect('where it was', b0, f.BoundsRect);
  AssertFalse('a dialog is still fixed', f.ResizableInForce);
end;

procedure TFormFullScreenTest.TestSetInOnCreate;
var
  f: TTyForm;
  wa: TRect;
begin
  f := TCreateFsForm.CreateNew(nil);
  FForms.Add(f);
  TTyTitleBar.Create(f).Parent := f;
  wa := Screen.PrimaryMonitor.WorkareaRect;
  f.SetBounds(wa.Left + 64, wa.Top + 64, 400, 300);
  AssertEquals('kept until the show', Ord(wsFullScreen), Ord(f.WindowState));
  f.Visible := True;
  Application.ProcessMessages;
  AssertFullScreen('set in OnCreate', f);
end;

procedure TFormFullScreenTest.TestSetTwice;
var
  f: TTyForm;
  b0: TRect;
begin
  f := NewShownForm;
  b0 := f.BoundsRect;
  f.OnWindowStateChange := @StateChanged;
  f.WindowState := wsFullScreen;
  f.WindowState := wsFullScreen;
  AssertFullScreen('twice', f);
  AssertEquals('told once', 1, FChanges);
  f.WindowState := wsNormal;
  AssertRect('the first entry''s bounds', b0, f.BoundsRect);
end;

procedure TFormFullScreenTest.TestAHandlerThatSetsItAgain;
var
  f: TTyForm;
  b0: TRect;
begin
  f := NewShownForm;
  b0 := f.BoundsRect;
  f.OnWindowStateChange := @NormalWhenFullScreen;
  f.WindowState := wsFullScreen;
  AssertEquals('the handler''s wsNormal stands', Ord(wsNormal), Ord(f.WindowState));
  AssertRect('where it was', b0, f.BoundsRect);
  AssertTrue('the sizing frame is back', HasThickFrame(f));
  AssertEquals('in and out: two', 2, FChanges);
end;

procedure TFormFullScreenTest.TestShowModal;
begin
  FModalForm := NewForm;
  FModalForm.OnShow := @ModalOnShow;
  AssertEquals('closed', Ord(mrOk), FModalForm.ShowModal);
  AssertEquals('it was full screen in the modal loop', Ord(wsFullScreen), Ord(FModalState));
  AssertRect('covering its monitor', FModalForm.Monitor.BoundsRect, FModalBounds);
end;

procedure TFormFullScreenTest.TestRollUpAndFullScreen;
var
  f: TTyForm;
  b0: TRect;
begin
  // Settled: a rolled-up window is unrolled for the full screen; a full screen does not roll up.
  f := NewShownForm;
  b0 := f.BoundsRect;
  f.ToggleRollUp;
  AssertTrue('setup: rolled up', f.RolledUp);
  f.WindowState := wsFullScreen;
  AssertFalse('unrolled', f.RolledUp);
  AssertFullScreen('rolled up, then full screen', f);
  f.ToggleRollUp;
  AssertFalse('no roll-up in full screen', f.RolledUp);
  AssertFullScreen('still', f);
  f.WindowState := wsNormal;
  AssertRect('back at the unrolled bounds', b0, f.BoundsRect);
end;

procedure TFormFullScreenTest.TestStyleChangesInAndAfterFullScreen;
var
  f: TTyForm;
begin
  f := NewShownForm;
  f.WindowState := wsFullScreen;
  f.Resizable := False;
  f.Resizable := True;
  f.BorderIcons := [biSystemMenu];
  f.BorderStyle := bsSizeable;
  AssertFalse('in full screen: still no sizing frame', HasThickFrame(f));
  AssertFullScreen('still full screen', f);
  f.WindowState := wsNormal;
  AssertTrue('after: resizable', f.ResizableInForce);
  AssertTrue('after: the sizing frame', HasThickFrame(f));
  AssertFalse('after: no maximize box (BorderIcons said so)',
    (GetWindowLongPtr(f.Handle, GWL_STYLE) and WS_MAXIMIZEBOX) <> 0);
  f.BorderIcons := [biSystemMenu, biMinimize, biMaximize];
  AssertTrue('the maximize box back',
    (GetWindowLongPtr(f.Handle, GWL_STYLE) and WS_MAXIMIZEBOX) <> 0);
end;

procedure TFormFullScreenTest.TestFreedInFullScreen;
var
  f: TTyForm;
begin
  f := NewShownForm;
  f.WindowState := wsFullScreen;
  FForms.Remove(f);
  f.Free;
  Application.ProcessMessages;   // a posted message for a window that is gone
  AssertTrue('no exception', True);
end;

procedure TFormFullScreenTest.TestMinimizeAndRestoreThroughTheWidgetset;
var
  f: TTyForm;
begin
  { Application.Minimize / Restore reach the window as SW_MINIMIZE / SW_RESTORE through the
    widgetset's ShowWindow; the full screen's hook must let them through. (Not
    Application.Minimize itself: it minimizes the test runner's whole application.) }
  f := NewShownForm;
  f.WindowState := wsFullScreen;
  LCLIntf.ShowWindow(f.Handle, SW_MINIMIZE);
  AssertTrue('minimized', IsIconic(f.Handle));
  AssertEquals('minimized state', Ord(wsMinimized), Ord(f.WindowState));
  LCLIntf.ShowWindow(f.Handle, SW_RESTORE);
  AssertFullScreen('restored', f);
  { ShowOnTop restores a minimized form through TCustomForm's own setter (wsNormal, so
    SW_SHOWNORMAL on a minimized window): the system's restore, the full screen comes back. }
  LCLIntf.ShowWindow(f.Handle, SW_MINIMIZE);
  TFormAccess(f).ShowOnTop;
  Application.ProcessMessages;
  AssertFullScreen('ShowOnTop', f);
end;

procedure TFormFullScreenTest.TestHideAndShow;
var
  f: TTyForm;
begin
  f := NewShownForm;
  f.WindowState := wsFullScreen;
  f.OnWindowStateChange := @StateChanged;
  f.Visible := False;
  f.Visible := True;
  Application.ProcessMessages;
  AssertFullScreen('hidden and shown', f);
  AssertEquals('nothing told', 0, FChanges);
end;

procedure TFormFullScreenTest.TestRecreateWnd;
var
  f: TTyForm;
begin
  f := NewShownForm;
  f.WindowState := wsFullScreen;
  f.OnWindowStateChange := @StateChanged;
  Controls.RecreateWnd(f);
  Application.ProcessMessages;
  AssertFullScreen('a new window', f);
  AssertFalse('no sizing frame on it', HasThickFrame(f));
  AssertEquals('nothing told', 0, FChanges);
end;

{$ENDIF}

initialization
  {$IFDEF LCLWin32}
  RegisterTest(TFormFullScreenTest);
  {$ENDIF}
end.
