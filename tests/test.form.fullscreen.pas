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
  {$IFDEF LCLWin32}, Windows, tyControls.Types, tyControls.Form, tyControls.WindowEffects,
  tyControls.PlatformWS{$ENDIF};

{$IFDEF LCLWin32}
type
  TFormFullScreenTest = class(TTestCase)
  private
    FForms: TList;
    FChanges: Integer;
    FSeen: TWindowState;
    FSeenBounds: TRect;
    procedure StateChanged(Sender: TObject);
    procedure FullScreenOnShow(Sender: TObject);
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
  end;
{$ENDIF}

implementation

{$IFDEF LCLWin32}
type
  TFsForm = class(TTyForm)
  public
    function Engine: TTyChromeEngine;
  end;

  TBarAccess = class(TTyCustomTitleBar);
  TComponentAccess = class(TComponent);

function TFsForm.Engine: TTyChromeEngine;
begin
  Result := FEngine;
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
  mon, wa: TRect;
begin
  // Red: LCL-Win32 maximizes for wsFullScreen (SW_SHOWMAXIMIZED) -- the work area, wsMaximized.
  f := NewShownForm;
  AssertEquals('setup: round corners while normal', 2, CornerPref);
  f.WindowState := wsFullScreen;
  AssertFullScreen('full screen', f);
  AssertTrue('the effect is the maximized one', TyLastWindowEffect.Maximized);
  AssertTrue('the title bar shows the restore button',
    f.TitleBar.MaxButton.Kind = cbkRestore);
  mon := f.Monitor.BoundsRect;
  wa := f.Monitor.WorkareaRect;
  // The taskbar area is covered too. A monitor without one (no work area cut off) cannot tell.
  if not Types.EqualRect(mon, wa) then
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
  b0: TRect;
begin
  // Red: the system's maximize must give way to the full screen, and its normal bounds survive.
  f := NewShownForm;
  b0 := f.BoundsRect;
  NativeMaximize(f);
  f.WindowState := wsFullScreen;
  AssertFullScreen('in, from the system''s maximize', f);
  f.WindowState := wsMaximized;
  AssertEquals('maximized again', Ord(wsMaximized), Ord(f.WindowState));
  AssertRect('the work area', f.Monitor.WorkareaRect, f.BoundsRect);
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
begin
  // Red: no event (the size reports say wsNormal), or one per size report.
  f := NewShownForm;
  f.OnWindowStateChange := @StateChanged;
  f.WindowState := wsFullScreen;
  AssertEquals('entering: once', 1, FChanges);
  AssertEquals('with the new state in', Ord(wsFullScreen), Ord(FSeen));
  AssertRect('and the window already there', f.Monitor.BoundsRect, FSeenBounds);
  f.WindowState := wsNormal;
  AssertEquals('leaving: once', 2, FChanges);
  AssertEquals('wsNormal in it', Ord(wsNormal), Ord(FSeen));
  AssertRect('back where it was by then', f.BoundsRect, FSeenBounds);
  FsEngine(f).ToggleMaximize;   // the caption button: the system's or the engine's maximize
  AssertEquals('setup: maximized', Ord(wsMaximized), Ord(f.WindowState));
  FChanges := 0;
  f.WindowState := wsFullScreen;
  AssertEquals('from maximized: once', 1, FChanges);
  AssertEquals('wsFullScreen in it', Ord(wsFullScreen), Ord(FSeen));
  f.WindowState := wsMaximized;
  AssertEquals('back to maximized: once', 2, FChanges);
  AssertEquals('wsMaximized in it', Ord(wsMaximized), Ord(FSeen));
  AssertRect('maximized by then', f.BoundsRect, FSeenBounds);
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
begin
  // Red: TCustomForm's setter shows the window with SW_SHOWFULLSCREEN, which LCL-Win32
  // turns into SW_SHOWMAXIMIZED.
  f := NewShownForm;
  TCustomForm(f).WindowState := wsFullScreen;
  AssertRect('the monitor', f.Monitor.BoundsRect, f.BoundsRect);
  AssertFalse('not the system''s maximize', IsZoomed(f.Handle));
  AssertEquals('square corners', 1, CornerPref);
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

  f := NewForm;
  b0 := f.BoundsRect;
  TComponentAccess(f).SetDesigning(True, False);
  f.WindowState := wsFullScreen;
  AssertEquals('designer: the value is kept for the form file', Ord(wsFullScreen),
    Ord(f.WindowState));
  AssertRect('designer: bounds untouched', b0, f.BoundsRect);
  AssertTrue('designer: still resizable', f.ResizableInForce);
  f.WindowState := wsNormal;
  TComponentAccess(f).SetDesigning(False, False);
end;
{$ENDIF}

initialization
  {$IFDEF LCLWin32}
  RegisterTest(TFormFullScreenTest);
  {$ENDIF}
end.
