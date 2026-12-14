{ tyControls.Form, part of the unit's implementation (an include file, not a unit of its own):
  TTyChromeEngine, the window's drag, resize and maximize behaviour. Included by
  tyControls.Form.pas; the declarations stay there. }

{ TTyChromeEngine }

constructor TTyChromeEngine.Create;
begin
  inherited Create;
  FBorderZone := 6;
  FMaximized := False;
end;

function TTyChromeEngine.ScalePx(ALogical: Integer): Integer;
var
  ppi: Integer;
begin
  ppi := 96;
  if FForm <> nil then ppi := FForm.Font.PixelsPerInch;
  if ppi <= 0 then ppi := 96;
  Result := MulDiv(ALogical, ppi, 96);
end;

function TTyChromeEngine.BorderZonePx: Integer;
begin
  Result := ScalePx(FBorderZone);
end;

function TTyChromeEngine.FormEmbedded: Boolean;
begin
  Result := TyFormIsEmbedded(FForm);
end;

function TTyChromeEngine.FormOwnFullScreen: Boolean;
begin
  Result := (FForm is TTyForm) and TTyForm(FForm).FOwnFullScreen;
end;

function TTyChromeEngine.FormResizable: Boolean;
begin
  if FormEmbedded then
    Result := False   // #314: no window edges -- and no top strip on its title bar
  else if FForm is TTyForm then
    Result := TTyForm(FForm).ResizableInForce   // #486: BorderStyle too
  else
    Result := True;
end;

function TTyChromeEngine.FormMaximizable: Boolean;
begin
  if FForm is TTyForm then
    Result := TTyForm(FForm).CanMaximize   // False when embedded (#314)
  else
    Result := not FormEmbedded;
end;

function TTyChromeEngine.ManualResizeEnabled: Boolean;
begin
  { Off where the system resizes from the window edges itself -- Win32's WS_THICKFRAME +
    WM_NCHITTEST (see tyControls.Win32WS), macOS's titled window. Elsewhere (Qt, GTK) the
    engine drives it through the edge gutter + FormMouse*. }
  Result := FormResizable and not (ftrNativeResize in TyFrameTraits);
end;

procedure TTyChromeEngine.CaptureInstalledPPI;
begin
  if (FForm <> nil) and (FForm.Monitor <> nil) then
    FInstalledPPI := FForm.Monitor.PixelsPerInch
  else
    FInstalledPPI := Screen.PixelsPerInch;
end;

procedure TTyChromeEngine.StartPlatformDrag(const ACursor: TPoint);
var
  WasDragging: Boolean;
begin
  if FForm = nil then Exit;
  WasDragging := FDragging;
  FDragging := False;   // clear BEFORE the (blocking, modal) Win32 loop — see the declaration
  if TyStartSystemMove(FForm) then
  begin
    SetCaptureControl(nil);   // don't let LCL's capture fight the WM's move grab
    { A modal move has run to the button coming up by now. On macOS it can leave a zoomed window
      no longer zoomed without any resize for the chrome to hear of (a move is not a resize), so
      ask. }
    if ftrNativeZoom in TyFrameTraits then
      SyncNativeMaximized(TyIsWindowZoomed(FForm));
    Exit;
  end;
  // No system move on this widgetset: keep dragging by hand from where we are now.
  FDragging := WasDragging;
  FDragStart := ACursor;
  FDragFormStart := Point(FForm.Left, FForm.Top);
end;

procedure TTyChromeEngine.TitleBarMouseDown(Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if (Button = mbLeft) and (FForm <> nil) then
    TitleBarDragBegin(Mouse.CursorPos);
end;

procedure TTyChromeEngine.TitleBarDragBegin(const ACursor: TPoint);
begin
  { #314: an embedded form's bar is a plain header. Every move below would reach past the form:
    Win32's caption loop and GTK2's begin_move_drag take the TOPMOST window, the manual move
    writes screen coordinates into a child's bounds. }
  if (FForm = nil) or FormEmbedded then Exit;
  { #575: a window in full screen stays where it is -- the system's move loop would carry it off
    its monitor, and a full screen is not torn loose as a maximize is. }
  if FormOwnFullScreen then Exit;
  { A MAXIMIZED window has no position to drag, so nothing is handed to the WM on the press —
    it only ARMS the drag. TitleBarDragUpdate tears the window loose (restore under the pointer,
    then carry on dragging) once the pointer has actually travelled, so a plain click and the
    double-click-to-restore on a maximized caption still behave. }
  if not FMaximized then
  begin
    // Linux: hand the drag to the window manager — a programmatic move() is ignored mid-grab on
    // Qt/X11, and gtk_window_move() gets clamped to the whole-screen bounds on GTK2 (so a window on
    // a non-bottom-aligned second monitor can't be dragged past mid-screen). Qt6 -> startSystemMove,
    // GTK2 -> begin_move_drag; both let the WM cross monitors freely. When a system move starts we
    // release LCL's just-set mouse capture so it doesn't fight the WM's move grab (else after one
    // drag the capture leaks -> the whole window stays in move-mode). No per-move repositioning then
    // (FDragging stays False -> TitleBarDragUpdate no-ops). Win32/Qt5 -> False -> fallback below.
    // Qt6 -> startSystemMove, GTK2 -> begin_move_drag: both are NON-BLOCKING (the WM takes the drag
    // asynchronously), so they can start on the press. Win32's caption move (WM_NCLBUTTONDOWN) is a
    // BLOCKING modal loop that would swallow a double-click's second press -> it is deferred to
    // TitleBarDragUpdate and armed only past a small drag threshold (so plain click / double-click to
    // maximize still work). Win32 therefore falls through here to the manual-drag setup below.
    if TyStartSystemMove(FForm, {AIncludeBlocking:}False) then
    begin
      SetCaptureControl(nil);
      Exit;
    end;
  end;
  FDragging := True;
  // Use the GLOBAL cursor + the form's start origin, not client-relative deltas: on Qt/X11 a
  // programmatic move during a mouse grab is flaky, so we set the ABSOLUTE target each move
  // (mathematically identical to the old delta on Win32/GTK2, so those are unaffected).
  FDragStart := ACursor;
  FDragFormStart := Point(FForm.Left, FForm.Top);
end;

procedure TTyChromeEngine.TitleBarMouseMove(Shift: TShiftState; X, Y: Integer);
begin
  TitleBarDragUpdate(Mouse.CursorPos);
end;

procedure TTyChromeEngine.TitleBarDragUpdate(const ACursor: TPoint);
const
  DragThreshold = 4;   // LOGICAL px the pointer must travel before the drag leaves the press site
var
  Moved: Boolean;
begin
  if (not FDragging) or (FForm = nil) then Exit;
  Moved := (Abs(ACursor.X - FDragStart.X) > ScalePx(DragThreshold))
        or (Abs(ACursor.Y - FDragStart.Y) > ScalePx(DragThreshold));
  if FMaximized then
  begin
    { Tearing a maximized window loose — what every native title bar does, and what this window
      could not do before (the press used to be ignored outright, leaving a maximized window
      undraggable). Gated on real pointer travel so a click / double-click still only toggles. }
    if not Moved then Exit;
    if FNativeMaximize then
    begin
      if not (ftrModalMove in TyFrameTraits) then
      begin
        // No system move loop to carry it: put the window back through the WM (which holds the
        // restore rect) first, then drag the restored window.
        FForm.WindowState := wsNormal;
        ApplyMaximizedState(False, False);
      end;
      // Otherwise the system's move loop owns this maximize AND its restore rect -- Win32
      // restores a zoomed window under the cursor and keeps dragging, macOS moves it -- so the
      // gesture is handed over untouched; the chrome hears back through TTyForm.Resizing and
      // StartPlatformDrag.
    end
    else
    begin
      // The engine's own work-area maximize: WE hold the restore rect, so place the window back
      // under the pointer ourselves (it keeps its relative grip along the title bar).
      FForm.BoundsRect := TyRestoreDragBounds(FForm.BoundsRect, FSavedBounds, ACursor);
      ApplyMaximizedState(False, False);
    end;
    StartPlatformDrag(ACursor);
    Exit;
  end;
  if ftrModalMove in TyFrameTraits then
  begin
    // Win32 / macOS: once the pointer has actually moved (so a plain click / double-click never
    // triggers it), hand the rest of the drag to the system's move loop -> snapping and tiling.
    // A sub-threshold jiggle keeps the window still (no manual move).
    if Moved then
      StartPlatformDrag(ACursor);
  end
  else
    // Qt5, and a MODAL GTK2 dialog (the WM refuses to interactively move its managed dialog),
    // reposition by hand each move. Qt6 and a NON-modal GTK2 window never reach here (they took
    // the async WM move on the press -> FDragging stayed False). TyDragMoveForm keeps the
    // widgetset detail in the facade: it moves immediately everywhere except GTK2, where it
    // rate-limits the moves so an animating compositor doesn't crawl; TyDragMoveFlush (on
    // MouseUp) lands the final position.
    TyDragMoveForm(FForm, FDragFormStart.X + (ACursor.X - FDragStart.X),
                          FDragFormStart.Y + (ACursor.Y - FDragStart.Y));
end;

procedure TTyChromeEngine.TitleBarMouseUp(Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  TyDragMoveFlush(FForm);   // land the final position (GTK2 drag throttle); no-op on every other widgetset
  FDragging := False;
end;

procedure TTyChromeEngine.TitleBarDblClick;
begin
  FDragging := False;   // the double-click's press armed a drag; cancel it before we resize
  if FormEmbedded then Exit;   // #314: no maximize, roll-up or minimize for an embedded form
  if FForm is TTyForm then
    case TTyForm(FForm).CaptionAction of
      tcaRollUp: begin TTyForm(FForm).ToggleRollUp; Exit; end;
      tcaNone:   Exit;
    end;
  { tcaMaximize is "what the platform's own title bar does": Windows and Linux maximize, macOS
    follows the user's "Double-click a window's title bar to" setting. }
  case TyTitleDoubleClickAction of
    tdcMinimize:
      begin
        if FForm is TTyForm then
        begin
          { as the system's own title bar does: a window without a minimize button stays put }
          if TTyForm(FForm).WindowFrame.CanMinimize then
            TTyForm(FForm).MinimizeWindow;
        end
        else if not TyMinimizeWindow(FForm) then
          FForm.WindowState := wsMinimized;
        Exit;
      end;
    tdcNone: Exit;
  end;
  ToggleMaximize;
end;

procedure TTyChromeEngine.FormMouseDown(Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  hit: TTyBorderHit;
begin
  if (Button <> mbLeft) or (FForm = nil) or FMaximized then
    Exit;
  hit := TyResizeHitFor(ManualResizeEnabled and not FEdgesByWidgetset,
    Rect(0, 0, FForm.Width, FForm.Height), Point(X, Y), BorderZonePx);
  if hit <> bhNone then
    BeginEdgeResize(hit, FForm.ClientToScreen(Point(X, Y)));
end;

procedure TTyChromeEngine.BeginEdgeResize(AHit: TTyBorderHit; const AScreenPt: TPoint);
begin
  FResizeHit := AHit;
  FResizing := True;
  FResizeStartBounds := FForm.BoundsRect;
  FResizeStartMouse := AScreenPt;
end;

procedure TTyChromeEngine.UpdateEdgeResize(const AScreenPt: TPoint);
begin
  { The smallest window a drag may leave, 80 x 60 LOGICAL px. }
  FForm.BoundsRect := TyEdgeResizeBounds(FResizeStartBounds, FResizeHit,
    AScreenPt.X - FResizeStartMouse.X, AScreenPt.Y - FResizeStartMouse.Y,
    ScalePx(80), ScalePx(60));
end;

function TTyChromeEngine.EdgeMouse(AKind: TTyEdgeMouse; const AWindowPt,
  AScreenPt: TPoint; const AWindowSize: TSize): TTyWindowEdges;
var
  hit: TTyBorderHit;
begin
  Result := [];
  if FForm = nil then Exit;
  case AKind of
    emHover, emPress:
      begin
        if FResizing then Exit(TyBorderHitEdges(FResizeHit));   // the edge being dragged keeps its cursor
        hit := bhNone;
        if not FMaximized then
          hit := TyResizeHitFor(ManualResizeEnabled, Rect(0, 0, AWindowSize.cx, AWindowSize.cy),
            AWindowPt, BorderZonePx);
        Result := TyBorderHitEdges(hit);
        if (AKind = emPress) and (hit <> bhNone) then
          BeginEdgeResize(hit, AScreenPt);
      end;
    emDrag:
      if FResizing then
      begin
        UpdateEdgeResize(AScreenPt);
        Result := TyBorderHitEdges(FResizeHit);
      end;
    emRelease:
      begin
        FResizing := False;
        FResizeHit := bhNone;
      end;
  end;
end;

procedure TTyChromeEngine.FormMouseMove(Shift: TShiftState; X, Y: Integer);
var
  hit: TTyBorderHit;
begin
  if FForm = nil then
    Exit;
  { Hover path (not actively resizing): reflect the border zone under the cursor
    so the user sees the native resize cursor before pressing. While FResizing is
    True the cursor was already set on the hit press and the form is being sized,
    so we leave it alone and fall through to the resize-drag logic below. }
  if not FResizing then
  begin
    { #154: lent, and given back off the edges -- every move wrote crDefault over the form's
      own Cursor, which on Win32 (no edge zone of ours) was every move over the form. }
    hit := TyResizeHitFor(ManualResizeEnabled and not FEdgesByWidgetset,
      Rect(0, 0, FForm.Width, FForm.Height), Point(X, Y), BorderZonePx);
    TyLendCursor(FForm, FEdgeCursor, hit <> bhNone, TyResizeCursor(hit));
    Exit;
  end;
  UpdateEdgeResize(FForm.ClientToScreen(Point(X, Y)));
end;

procedure TTyChromeEngine.FormMouseUp(Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FResizing := False;
  FResizeHit := bhNone;
end;

procedure TTyChromeEngine.ClearResizeCursor;
begin
  if (FForm <> nil) and not FResizing then
    TyLendCursor(FForm, FEdgeCursor, False, crDefault);   { #154: the form's own back }
end;

procedure TTyChromeEngine.NoteInstalledPPI(APPI: Integer);
begin
  if APPI > 0 then FInstalledPPI := APPI;
end;

procedure TTyChromeEngine.HandleChangeBounds;
var
  CurPPI: Integer;
begin
  if FForm = nil then Exit;
  if FTitleBar = nil then Exit;
  { #314. An embedded form crosses no monitor of its own: the host is scaled for a new PPI and
    scales it with itself (TTyForm.DoAutoAdjustLayout re-derives the bar from the PPI it was
    scaled to). The monitor's PPI is no authority for it -- an embedded form scaled to its
    host's PPI while the monitor answered another had its bar set back to the monitor's height
    here, by the size change the scaling itself caused (measured: 32 px under a 48 px host bar
    at 144 PPI). }
  if FormEmbedded then Exit;
  if FForm.Monitor <> nil then
    CurPPI := FForm.Monitor.PixelsPerInch
  else
    CurPPI := Screen.PixelsPerInch;
  if (FInstalledPPI > 0) and (CurPPI <> FInstalledPPI) then
  begin
    { ===== a6256: DERIVED, not MUTATED ======================================
      This used to read

        FTitleBar.Height       := TyRescaleChromeMetric(FTitleBar.Height, From, To);
        FTitleBar.FButtonWidth := TyRescaleChromeMetric(FTitleBar.FButtonWidth, From, To);

      i.e. it multiplied the CURRENT height by To/From on every monitor crossing.

      THE DEFECT IS DOUBLE APPLICATION, not rounding. LCL already scales this bar:
      WM_DPICHANGED -> TCustomForm.WMDPIChanged -> AutoAdjustLayout ->
      TControl.DoAutoAdjustLayout multiplies the bounds of every alTop,
      AutoSize=False child by To/From (control.inc:3168). Crossing a monitor then
      fired ChangeBounds, and THIS method multiplied the already-scaled height a
      second time. Measured on the reporter's 100% -> 250% pair, a 32 px bar came
      out at 216 px instead of 83 -- 6.75x rather than 2.6x. That is exactly the
      "TyTitleBar is far too tall at high DPI" half of the report.

      Rounding was NOT a contributor, and the original suspicion that it was is
      recorded here so nobody re-derives it: TyRescaleChromeMetric rounds half-up,
      and over 16..120 px against 120/144/240/250 PPI, three there-and-back trips
      return the exact starting value for EVERY height. (scripts were run; see
      TTitleBarDpiTest.TestAccumulatingRescaleSquares for the shape that does bite.)
      The "layout broken forever" half of the report is a DIFFERENT defect, in the
      controls rather than the chrome -- see the FOLLOW-UP note at the end of this
      comment.

      Deriving the height from the theme metric at the current PPI removes the
      double application: the value is a pure function of (metric, CurPPI), so
      running it twice is the same as running it once, and it can no longer compose
      with LCL's pass into a squared factor. It is the same expression
      ApplyChromeTheme already uses, which is why the two no longer fight.

      FOLLOW-UP (measured, NOT fixed here -- the files belong to other controls):
      TTyButton/TTyCheckBox/TTyToggleSwitch/TTyButtonGroup write a DEVICE-px floor
      into Constraints.MinHeight (e.g. tyControls.Button.pas:697) that they derive
      from the live PPI, while LCL independently scales both Constraints and Height
      in its own pass. The two compose the same way this one did, and that one does
      NOT come back: a TTyButton measured 29 px at 96, 175 px at 240, and 70 px on
      return to 96. A plain LCL TButton in the same form round-tripped exactly.

      An EXPLICIT TitleHeight is honoured by scaling the LOGICAL value the user
      pinned (captured at its own PPI), not the running device value -- derived
      again, so it round-trips too.

      FButtonWidth is deliberately NOT touched any more: when the width is not
      pinned, EffectiveButtonWidthPx already derives it from --caption-button-width
      at the live Font.PixelsPerInch, so there is no state here to rescale; when it
      IS pinned, TTyTitleBar.SetButtonWidth records the logical value and
      EffectiveButtonWidthPx scales that. Rescaling the field as well was the third
      multiplication in the same chain. }
    FTitleBar.Height := TyTitleBarDeviceHeight(FForm, FTitleBar, CurPPI);
    FTitleBar.LayoutButtons;
    FInstalledPPI := CurPPI;
    FForm.Invalidate;
    // The rescaled caption height (and possibly the border zone) feed the native NC hit-test
    // on Windows, so refresh the strategy with the new metrics (no-op off Windows / no handle).
    if FForm is TTyForm then TTyForm(FForm).ApplyResizeStrategy;
  end;
end;

procedure TTyChromeEngine.ApplyMaximizedState(AMaximized, ANative: Boolean);
var
  WasOwn: Boolean;
begin
  WasOwn := FMaximized and not FNativeMaximize;
  FMaximized := AMaximized;
  FNativeMaximize := AMaximized and ANative;
  if FTitleBar <> nil then
  begin
    if AMaximized then
      FTitleBar.MaxButton.Kind := cbkRestore
    else
      FTitleBar.MaxButton.Kind := cbkMax;
  end;
  if FForm is TTyForm then
  begin
    {$IF DEFINED(LCLQt5) or DEFINED(LCLQt6)}
    // Qt's resize zone overlays the client. Update it once, after the state
    // changes, for both work-area and window-manager transitions.
    TTyForm(FForm).ApplyResizeEdges;
    {$ELSE}
    // AppKit owns the corners during Cocoa zoom. The frame, appearance and shadow
    // settings are independent of the zoom state.
    if not (ftrNativeZoom in TyFrameTraits) then
    begin
      TTyForm(FForm).ApplyWindowEffects;   // update the corners
      TTyForm(FForm).ApplyResizeStrategy;  // update the resize insets or edge zones
    end;
    {$ENDIF}
    { #193: the engine's own maximize is a SetBounds the system knows nothing of, so nothing but
      this tells WindowState: wsMaximized from the maximize to the restore, as for the system's
      own maximize -- which the system reports itself, and a restore of it too. }
    if AMaximized and not ANative and not WasOwn then
      TTyForm(FForm).EngineMaximizeChanged(True)
    else if WasOwn and not AMaximized then
      TTyForm(FForm).EngineMaximizeChanged(False);
  end;
end;

procedure TTyChromeEngine.SyncNativeMaximized(AMaximized: Boolean);
begin
  { Reconcile the chrome with a maximize/restore the ENGINE did not perform — Aero Snap to the
    top edge, Win+Up, the taskbar's system menu, a WM keybinding. Without this the window sits
    at maximized size while the chrome still believes it is normal: rounded corners on a
    full-screen window, a "maximize" glyph that maximizes AGAIN instead of restoring, and a
    saved-bounds rect that has been overwritten with the maximized rect — i.e. maximized but
    not restorable.

    Only the OS's own transitions count. A "restored" report that arrives while the ENGINE's
    work-area maximize is active means nothing: that maximize is a plain SetBounds, so every
    resize it causes is reported as restored, and honouring it would cancel the maximize the
    instant it happened. }
  if FForm = nil then Exit;
  if AMaximized then
  begin
    if FMaximized and FNativeMaximize then Exit;
    ApplyMaximizedState(True, True);
  end
  else
  begin
    if not (FMaximized and FNativeMaximize) then Exit;
    ApplyMaximizedState(False, False);
  end;
end;

procedure TTyChromeEngine.ToggleMaximize;
begin
  if (FForm = nil) or FormEmbedded then   // #314: an embedded form is never maximized
    Exit;
  // A double-click that maximizes presses the title bar first (arming a drag); cancel it so a
  // trailing MouseMove can't move the just-maximized window.
  FDragging := False;
  { #575: in full screen the restore button and the double-click leave it, back to what the
    window was before (a maximize included), whether or not the window may maximize. }
  if FormOwnFullScreen then
  begin
    TTyForm(FForm).LeaveOwnFullScreen(TTyForm(FForm).FPreFullScreenState);
    Exit;
  end;
  // A window that offers no maximize button can't be maximized by a gesture either. This gates
  // BOTH entry points (the title-bar double-click via TitleBarDblClick and the max button) on
  // TTyForm.CanMaximize -- Resizable, biMaximize, the bar's ShowMaximize -- the three
  // conditions that put the button there, so the gesture and the button never disagree (it
  // used to look at Resizable alone, and a window with its button hidden still maximized on a
  // double-click). When already maximized, still allow the restore branch so a window can't
  // get stuck maximized.
  if (not FormMaximizable) and (not FMaximized) then
    Exit;
  if ftrNativeZoom in TyFrameTraits then
  begin
    { The system's zoom (macOS). The WINDOW knows whether it is zoomed, the chrome only what it
      last heard: the system can leave the zoom without a resize report -- a move is not a
      resize, and performWindowDrag need not block until the drag is over -- and a toggle that
      went by FMaximized would then be a dead click. The chrome is reconciled first; the
      system's own resize report (TTyForm.Resizing) brings the rest. }
    if TyIsWindowZoomed(FForm) then
    begin
      ApplyMaximizedState(False, False);
      TySetWindowZoomed(FForm, False);
    end
    else
    begin
      if FMaximized then ApplyMaximizedState(False, False);   // the way out the chrome missed
      if FormMaximizable then TySetWindowZoomed(FForm, True);
    end;
    Exit;
  end;

  // Win32 can move the frame before the client layout runs. An existing work-area
  // maximize still restores from the bounds saved by the engine.
  if (FForm is TTyForm) and ((not FMaximized) or FNativeMaximize) then
  begin
    {$IFDEF LCLWin32}
    // LCL still holds capture on the second press. Windows ignores the system
    // command until the title bar releases it.
    if (FTitleBar <> nil) and (GetCaptureControl = FTitleBar) then
      SetCaptureControl(nil);
    {$ENDIF}
    if TyToggleNativeMaximize(FForm) then Exit;
  end;

  if FMaximized then
  begin
    if FNativeMaximize then
    begin
      // The window manager owns this maximize and the restore rect that goes with it, so restore
      // THROUGH it — it puts the window back exactly where it came from (with the native restore
      // animation), which no rect we could invent would match. The chrome is reconciled first so
      // the size change this triggers finds SyncNativeMaximized with nothing left to do.
      ApplyMaximizedState(False, False);
      FForm.WindowState := wsNormal;
    end
    else
      RestoreFromWorkArea;
  end
  else
    MaximizeToWorkArea;
end;

procedure TTyChromeEngine.MaximizeToWorkArea;
var
  Wa, MonR: TRect;
  Mon: TMonitor;
  Inv: TPoint;
begin
  { #314: the work area is in screen coordinates, an embedded form's bounds in its parent's. }
  if (FForm = nil) or FormEmbedded then
    Exit;
  FSavedBounds := FForm.BoundsRect;
  { Screen.MonitorFromWindow can return nil (an off-screen / not-yet-mapped handle,
    or a multi-monitor edge case); guard it so double-click-to-maximize can't AV —
    fall back to the primary monitor's work area. Asked before the handle exists
    (headless), the primary work area is all there is; asking for the Handle would
    create one as a side effect. }
  Mon := nil;
  if FForm.HandleAllocated then
    Mon := Screen.MonitorFromWindow(FForm.Handle);
  if Mon <> nil then
    Wa := Mon.WorkareaRect
  else
    Wa := Screen.WorkAreaRect;
  if TyTestMonitors.Active then   // #575: the test seam's monitors
    TyMonitorRectsAt(FForm.BoundsRect, MonR, Wa);
  {$IFDEF LCLGtk2}
  { #304: the resize zone off first. LCL-GTK2 sizes the window around the client, so with its
    ring still on the window would come out 2 * zone larger than the work area -- larger than the
    screen, which a window manager may take for a full-screen window (xfwm4 did, and the restore
    after it then did nothing). }
  if FForm is TTyForm then TTyForm(FForm).ApplyResizeEdges(True);
  {$ENDIF}
  { The VISIBLE rect on the work area (#313): Left / Top are the window's, which on the top-only
    model reaches past the visible rect by the invisible frame -- at the work area's own corner
    the visible window overhung it by that frame (1927 x 1201 on a 1920 x 1200 work area). }
  Inv := TyFormInvisibleLeftTop(FForm);
  FForm.BoundsRect := Rect(Wa.Left - Inv.X, Wa.Top - Inv.Y,
    Wa.Left - Inv.X + (Wa.Right - Wa.Left), Wa.Top - Inv.Y + (Wa.Bottom - Wa.Top));
  ApplyMaximizedState(True, False);
end;

procedure TTyChromeEngine.RestoreFromWorkArea;
begin
  if FForm = nil then
    Exit;
  FForm.BoundsRect := FSavedBounds;
  ApplyMaximizedState(False, False);
end;
