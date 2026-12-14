{ tyControls.Form, part of the unit's implementation (an include file, not a unit of its own):
  TTyForm. Included by tyControls.Form.pas; the declarations stay there. }

{ TTyForm }

procedure TTyForm.SetupChrome;
begin
  BorderStyle := bsNone;
  FResizable := True;
  // Seed the standard caption-button set so SyncCaptionButtons shows min/max/close by default.
  // A CreateNew form does not inherit the full default set, and a streamed .lfm only overrides it.
  BorderIcons := [biSystemMenu, biMinimize, biMaximize];
  FEngine := TTyChromeEngine.Create;
  FEngine.Form := Self;
  { TCustomForm points Icon.OnChange at its own (non-virtual) IconChanged; going through
    CM_ICONCHANGED instead runs that same IconChanged (TCustomForm.CMIconChanged) and lets the
    title bars hear of it too. }
  Icon.OnChange := @FormIconChanged;
  // No content host is created here: a 4.0 form has none, its controls sit on the form itself
  // (#300–#303). A form designed with 3.x may still stream `object Surface: TTyFormSurface` with
  // its controls nested under it (deprecated, opt-in, kept until 5.0); Notification(opInsert)
  // wires FSurface as the reader creates it. Creating one here (a second, code-side instance)
  // would collide with the streamed one.
end;

function TTyForm.GetVersion: string;
begin
  Result := TyVersion;
end;

constructor TTyForm.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  if FEngine = nil then SetupChrome;
end;

constructor TTyForm.CreateNew(AOwner: TComponent; Num: Integer);
begin
  inherited CreateNew(AOwner, Num);
  if FEngine = nil then SetupChrome;
end;

destructor TTyForm.Destroy;
begin
  TyUpdateChildControllers(Self);
  {$IFDEF LCLCocoa}
  if FMenuBar <> nil then FMenuBar.RemoveHandlerOnMenuChange(@CocoaMenuBarChanged);
  {$ENDIF}
  // FSurface is owned by the form (streamed) — the inherited destructor frees it; just drop our ref.
  FSurface := nil;
  if FThemeListener <> nil then   // #314: off the controller an embedded form listened to
  begin
    FThemeListener.UnregisterStyleable(Self);
    if FThemeListener <> FController then FThemeListener.RemoveFreeNotification(Self);
    FThemeListener := nil;
  end;
  FreeAndNil(FFollowTimer);   // disarm the OS-follow poll
  FreeAndNil(FSharpBackdrop);
  FreeAndNil(FGlassBackdrop);
  FreeAndNil(FBgCache);       // nil: a Surface freed below drops it through DropBackgroundCache
  DetachTitleBars;
  if FTitleBar <> nil then FTitleBar.Unbind;
  // NIL it, don't just free it: the window is still alive until inherited Destroy, so a late
  // size message (-> Resizing -> the engine) must find no engine rather than a dangling one.
  FreeAndNil(FEngine);
  inherited Destroy;
end;

procedure TTyForm.DetachTitleBars;
var
  i: Integer;
begin
  if FBars = nil then Exit;
  for i := 0 to FBars.Count - 1 do
    TTyCustomTitleBar(FBars[i]).FBarHost := nil;
  FreeAndNil(FBars);
end;

procedure TTyForm.SyncTitleBars;
var
  i: Integer;
  bar: TTyCustomTitleBar;
begin
  if (FBars = nil) or FSyncingBars or (csDestroying in ComponentState) then Exit;
  FSyncingBars := True;
  try
    for i := FBars.Count - 1 downto 0 do
    begin
      bar := TTyCustomTitleBar(FBars[i]);
      if csDestroying in bar.ComponentState then Continue;
      bar.ApplyButtonVisibility;
      if (bar.FLocalSystemSlot.Width > 0) or ((FTitleBar <> nil)
        and FTitleBar.UsesSystemButtons) then bar.LayoutButtons;
      if bar.Secondary and (FTitleBar <> nil) and not bar.InDesigner
        and not (csLoading in ComponentState) then
      begin
        bar.Height := FTitleBar.Height;
        if FController <> nil then bar.Controller := FController;
      end;
    end;
  finally
    FSyncingBars := False;
  end;
end;

{ Keep the native cluster at the window's leading corner even when its
  primary bar lives in the right pane. Hidden peers still count: collapsing
  the left pane must never change the window's choice of layout. }
function TTyForm.SplitSystemSlot(out Slot: TRect): Boolean;
var
  i, x, y: Integer;
  g: TTySystemButtonGroup;
begin
  Result := False;
  if (FTitleBar = nil) or (FBars = nil) or (FBars.Count < 2)
    or (FTitleBar.FBarHost <> Self) or not FTitleBar.UsesSystemButtons then Exit;
  g := FTitleBar.FSystemGroup;
  if (g.Size.cx <= 0) or (g.Size.cy <= 0) then Exit;
  for i := 0 to FBars.Count - 1 do
    if TTyCustomTitleBar(FBars[i]).Secondary then
    begin
      x := g.Inset;
      if x < FTitleBar.CapMarginPx then x := FTitleBar.CapMarginPx;
      y := (FTitleBar.Height - g.Size.cy) div 2;
      if y < 0 then y := 0;
      Slot := Rect(x, y, x + g.Size.cx, y + g.Size.cy);
      Exit(True);
    end;
end;

procedure TTyForm.SetTitleBar(AValue: TTyCustomTitleBar);
var
  host: TCustomForm;
begin
  if AValue = FTitleBar then Exit;
  if AValue <> nil then
  begin
    host := GetParentForm(AValue, False);
    if ((host <> nil) and (host <> Self)) or ((host = nil) and (AValue.Owner <> Self)) then
      raise EInvalidOperation.Create('TTyTitleBar can only be associated with the form it belongs to');
    // An ancestor may have moved without calling SetParent on the bar itself.
    if (AValue.FPrimaryForm <> nil) and (AValue.FPrimaryForm <> Self) then
      AValue.FPrimaryForm.TitleBar := nil;
  end;
  if FTitleBar <> nil then
  begin
    FTitleBar.Unbind;
    { The window's buttons stood in for this bar's; without an engine it shows its own again. }
    if not (csDestroying in FTitleBar.ComponentState) then
      FTitleBar.SyncSystemButtons;
  end;
  FTitleBar := AValue;
  if FEngine <> nil then FEngine.TitleBar := AValue;
  if AValue <> nil then
  begin
    AValue.FPrimaryForm := Self;
    AValue.HostCaptionChanged;   // #485: a bar that shows the form's Caption shows this form's
    AValue.UpdateBarHost;
    AValue.FreeNotification(Self);
    SyncCaptionButtons;   // reflect current BorderIcons onto the bar immediately
    // Arm the live engine ONLY at runtime — never in the designer (dragging the
    // title bar would move/maximize the window instead of selecting it), and not
    // mid-load: when the bar comes from the .lfm this setter runs at fixup time
    // while csLoading is still set, and ArmEngine touches Monitor (premature handle
    // realization). Loaded arms it once streaming has finished.
    if not (csDesigning in ComponentState) and not (csLoading in ComponentState) then
      ArmEngine;
  end;
  // An unassigned bar takes the system's buttons with it; an assigned one gets them through
  // ArmEngine -> ApplyResizeStrategy.
  if AValue = nil then ApplyWindowFrame;
  SyncTitleBars;
end;

{ Designate (or clear) the primary application menu bar. The cross-platform split:
  on macOS the bar's TMainMenu becomes the inherited Form.Menu (LCL renders it as
  the global top-of-screen bar) and the in-window bar is hidden; everywhere else the
  in-window bar stays visible and owns shortcut dispatch via IsShortcut. }
procedure TTyForm.SetMenuBar(AValue: TTyCustomMenuBar);
begin
  if AValue = FMenuBar then Exit;
  {$IFDEF DARWIN}
  // Detach the previous bar's menu from the global bar before switching.
  if (FMenuBar <> nil) and (Menu = FMenuBar.Menu) then
    Menu := nil;
  {$ENDIF}
  {$IFDEF LCLCocoa}
  if FMenuBar <> nil then FMenuBar.RemoveHandlerOnMenuChange(@CocoaMenuBarChanged);
  FCocoaBarMenu := nil;
  {$ENDIF}
  FMenuBar := AValue;
  if AValue <> nil then
  begin
    AValue.FreeNotification(Self);
    {$IFDEF DARWIN}
    // Hand the bar's TMainMenu to the inherited Form.Menu (the global bar) and hide
    // the in-window bar; the OS draws the menu at the top of the screen.
    {$IFDEF LCLCocoa}
    CocoaMenuBarChanged(AValue);
    AValue.AddHandlerOnMenuChange(@CocoaMenuBarChanged);
    {$ELSE}
    Menu := AValue.Menu;
    {$ENDIF}
    AValue.Visible := False;
    {$ENDIF}
  end;
end;

{$IFDEF LCLCocoa}
procedure TTyForm.CocoaMenuBarChanged(Sender: TObject);
var
  barMenu: TMainMenu;
begin
  if (Sender <> FMenuBar) or (csDestroying in ComponentState) then Exit;
  barMenu := FMenuBar.Menu;
  { LCL manages native menu installation and its shortcuts through Form.Menu. An empty bar
    only clears a menu that this association supplied. }
  if (barMenu <> nil) or (Menu = FCocoaBarMenu) then Menu := barMenu;
  FCocoaBarMenu := barMenu;
end;
{$ENDIF}

function TTyForm.IsShortcut(var Message: TLMKey): Boolean;
begin
  {$IFNDEF DARWIN}
  { #9. Alt+Space opens the window menu, as it opens the system menu of a native window on
    Windows and on most Linux desktops (a window manager that binds the key itself gets it
    first, and then it never arrives here). Not on macOS: Option+Space types a no-break space
    there, and a mac window has no window menu to open. }
  if TyIsWindowMenuKey(Message.CharCode, KeyDataToShiftState(Message.KeyData))
     and (FTitleBar <> nil) and FTitleBar.Visible
     and not (csDesigning in ComponentState)
     and not IsEmbedded   // #314: Alt+Space is the window's -- the host's, not a panel's
     and FTitleBar.ShowWindowMenu then
    Exit(True);
  // Non-mac: the in-window menu bar owns dispatch. Let its TMainMenu try to match
  // and fire the shortcut first; on mac the inherited path already consults the
  // global Form.Menu (assigned in SetMenuBar), so we skip straight to inherited.
  if (FMenuBar <> nil) and (FMenuBar.Menu <> nil)
     and FMenuBar.Menu.IsShortCut(Message) then
    Exit(True);
  // #78: a menu taken out of Form.Menu keeps serving the shortcuts it served from there.
  if (FTakenMenu <> nil) and FTakenMenu.IsShortCut(Message) then
    Exit(True);
  {$ENDIF}
  Result := inherited IsShortcut(Message);
end;

{ Connect the title bar to the live engine: back-reference so the bar's mouse
  events reach the engine, capture the install DPI, and wire the caption buttons.
  Safe to call repeatedly; never runs in the designer or before load completes. }
procedure TTyForm.ArmEngine;
begin
  if (FTitleBar = nil) or TyFormIsDesigning(Self) then Exit;
  FTitleBar.FEngine := FEngine;
  if FEngine <> nil then FEngine.CaptureInstalledPPI;
  WireTitleBarButtons;
  // A bar that associated AFTER the window was shown changes the caption-drag band height,
  // so refresh the native NC strategy (no-op without a handle / off Windows).
  ApplyResizeStrategy;
end;

procedure TTyForm.Loaded;
begin
  inherited Loaded;
  // A form has no content host unless a 3.x .lfm streams one (`object Surface: TTyFormSurface`,
  // deprecated, kept until 5.0, hosting that form's controls as its children). When it does, it
  // is already wired: Notification(opInsert) took it as
  // the reader created it -- by CLASS, so a renamed or third-party surface counts and a control
  // that merely has the name does not. Every component the form owns passes through that insert,
  // so there is nothing left to look up here. (Re-finding it with FindComponent('Surface') used to
  // overwrite the wiring: a surface called anything else was dropped, and another control called
  // Surface was cast to one.)
  // A title bar associated from the .lfm had its engine-arming deferred (see
  // SetTitleBar); now that streaming has finished, wire it to the live engine.
  ArmEngine;
  SyncTitleBars;
  // A Controller streamed from the .lfm: SetController deferred during csLoading; apply now
  // that the title bar + every sub-component is assigned. (ApplyChromeTheme calls
  // ApplyWindowEffects itself, so the no-controller case still gets effects just below.)
  if FController <> nil then
    ApplyChromeTheme(FController);
  ApplyWindowEffects;   // handle exists post-load -> apply corners + shadow
  SyncCaptionButtons;   // streamed BorderIcons + bar: sync after all components loaded
end;

procedure TTyForm.InsertControl(AControl: TControl; Index: Integer);
begin
  inherited InsertControl(AControl, Index);
  // A control just became a DIRECT child of the form (bypassing the Surface). We do NOT block it —
  // library users must be free to parent to the form in code — but at DESIGN time a GRAPHIC control
  // there paints onto the form's canvas and is hidden behind the alClient Surface, so warn. Gated on
  // csDesigning + not loading (don't nag while an existing .lfm streams) + FSurface present (a
  // Surface-less form has no occlusion). The fired case is "form selected + double-click" — never a
  // live drag (which lands in the Surface), so a modal hint here is safe.
  if (csDesigning in ComponentState) and not (csLoading in ComponentState)
     and not FMovingSurfaceControls
     and (FSurface <> nil) and (AControl <> nil) and (AControl <> FSurface)
     and (AControl is TGraphicControl) then
    ShowDesignWarning(Format(rsTyGraphicControlOnForm, [AControl.ClassName]));
end;

procedure TTyForm.ShowDesignWarning(const AText: string);
begin
  MessageDlg('TyControls', AText, mtWarning, [mbOK], 0);
end;

procedure TTyForm.DoWarnSurfaceDeleted(Data: PtrInt);
begin
  ShowDesignWarning(rsTySurfaceDeleted);
end;

procedure TTyForm.UpdateFollowWatch;
{ P4 (D8 / §3.7) LIVE FOLLOW. Arm a low-frequency poll timer exactly while the bound
  controller is following the OS; free it otherwise. We POLL rather than hook a window
  message because LCL-Win32 swallows WM_SETTINGCHANGE in its own callback (it calls
  Application.IntfSettingsChange and never DeliverMessage's it to a control's WndProc) and
  drops WM_DWMCOLORIZATIONCOLORCHANGED (< WM_USER) outright — so an overridden WndProc can
  never see either. The tick is cheap (PollSystemTheme no-ops until the OS scheme/accent
  actually moves), and re-evaluated on every ApplyChromeTheme so a Light/Dark button (which
  sets Follow:=tfManual) disarms it and an Auto/System button (tfFollowSystem) re-arms it. }
begin
  if (FController <> nil) and (FController.Follow = tfFollowSystem) then
  begin
    if FFollowTimer = nil then
    begin
      FFollowTimer := TTimer.Create(nil);   // no Owner: kept off the form's component list
      FFollowTimer.Enabled := False;
      FFollowTimer.Interval := 750;          // ≤0.75s latency on an OS toggle — imperceptible
      FFollowTimer.OnTimer := @DoFollowTick;
    end;
    FFollowTimer.Enabled := True;
  end
  else
    FreeAndNil(FFollowTimer);
end;

procedure TTyForm.DoFollowTick(Sender: TObject);
{ One poll tick. PollSystemTheme re-detects the OS scheme/accent and, only when it changed,
  re-applies it to the model + repaints registered controls, returning True. On True we also
  re-apply the form's OWN chrome (its solid Color / image backdrop / glass radius live in
  ApplyChromeTheme, which Changed does not touch). The whole effect is in PollSystemTheme so
  the logic stays headless-testable; this just drives it from the clock. }
begin
  if (FController <> nil) and FController.PollSystemTheme then
    ApplyChromeTheme(FController);
end;

{ Wire the caption-button click handlers. Split out so it can run both from
  SetTitleBar and from the title bar's own ctor tail — because when the bar is
  auto-assigned via Notification(opInsert) its buttons aren't created yet. }
procedure TTyForm.WireTitleBarButtons;
begin
  if FTitleBar = nil then Exit;
  SyncCaptionButtons;                               // visibility: design-time too
  { The window's own buttons, where it has them: the whole frame, not just the bar. A bar
    created in code is armed from Notification before its constructor body has set its
    switches, so the frame applied then saw every button off; this call, from the end of that
    constructor, is the first that sees them. }
  ApplyWindowFrame;
  if csDesigning in ComponentState then Exit;       // click handlers: runtime only
  if FTitleBar.MinButton <> nil then FTitleBar.MinButton.OnClick := @DoMinimizeClick;
  if FTitleBar.MaxButton <> nil then FTitleBar.MaxButton.OnClick := @DoMaxRestoreClick;
  if FTitleBar.CloseButton <> nil then FTitleBar.CloseButton.OnClick := @DoCloseClick;
end;

procedure TTyForm.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FThemeListener) then
  begin
    FThemeListener := nil;   // #314: it is going; nothing to unregister from
    if FController = nil then ParentControllerChanged;
  end;
  if (Operation = opInsert) and not (csLoading in ComponentState)
     and (FTitleBar = nil) and (AComponent.Owner = Self)
     and (AComponent is TTyCustomTitleBar) then
    TitleBar := TTyCustomTitleBar(AComponent)    // routes through SetTitleBar
  else if (Operation = opRemove) and (AComponent = FTitleBar) then
  begin
    FTitleBar.Unbind;
    FTitleBar := nil;
    if FEngine <> nil then FEngine.TitleBar := nil;
    SyncTitleBars;
    // the window's own buttons go with the bar (a window without a bar shows none)
    if not (csDestroying in ComponentState) then ApplyWindowFrame;
  end
  else if (Operation = opRemove) and (AComponent = FMenuBar) then
  begin
    {$IFDEF DARWIN}
    if Menu = FMenuBar.Menu then Menu := nil;
    {$ENDIF}
    {$IFDEF LCLCocoa}
    FCocoaBarMenu := nil;
    {$ENDIF}
    FMenuBar := nil;
  end
  else if (Operation = opInsert) and (FSurface = nil) and (AComponent.Owner = Self)
     and (AComponent is TTyCustomFormSurface) then
    FSurface := TTyCustomFormSurface(AComponent)   // wire the content host (streamed or designer-added)
  else if (Operation = opRemove) and (AComponent = FSurface) then
  begin
    FSurface := nil;   // dropped ref: the one-surface guard relaxes so undo can paste it back in
    { Deleting the host takes every control it hosted with it, so say so — but NEVER from inside this
      notification (a modal loop there breaks the designer's delete/undo bookkeeping). Queue it to run
      once the delete has finished. Undo restores by PASTING, which fires opInsert, not opRemove, so
      this cannot pop spuriously on Ctrl+Z. }
    if (csDesigning in ComponentState) and not (csDestroying in ComponentState)
       and not (csLoading in ComponentState) and not FMovingSurfaceControls then
      Application.QueueAsyncCall(@DoWarnSurfaceDeleted, 0);
  end
  else if (Operation = opRemove) and (AComponent = FController) then
  begin
    FController := nil;   // the bound controller was freed: drop the dangling ref
    // #314: an embedded form goes back to the default controller, as a Ty control does
    if not (csDestroying in ComponentState) then
    begin
      UpdateThemeListener;
      KeepEmbeddedThemed(True);
    end;
  end
  else if (Operation = opInsert) and (AComponent is TMainMenu) and (Menu = AComponent) then
  begin
    { #78: LCL has just made a TMainMenu the form owns its Form.Menu -- TCustomForm.Notification
      does that for one created at run time, and for one dropped on the form in the designer,
      which then writes Menu = ... into the .lfm. Undo it in the designer; take it out at run
      time. }
    if csDesigning in ComponentState then
      Menu := nil
    else
      TakeFormMenu;
  end
  else if (Operation = opRemove) and (AComponent = FTakenMenu) then
    FTakenMenu := nil;
end;

{ #78. A TTyForm does not use Form.Menu, LCL's native menu bar -- except on macOS, where it is the
  system menu bar MenuBar hands over. On Windows the window has no native caption area to show it
  in (the title bar is a control and the client covers the top): the bar stayed hidden until LCL
  redrew it, which it does whenever a menu item changes, and Windows then painted it over the
  form. LCL also sizes a window whose Form.Menu is set a menu bar's height taller. So a menu that
  lands in Form.Menu -- streamed from the .lfm, put there by LCL for a TMainMenu the form owns, or
  set in code before the window exists -- is taken out of it before the window is made, and keeps
  serving its shortcuts (IsShortcut): a form that relied on Form.Menu for them keeps them.
  The reference is dropped in Notification when the menu is freed: TCustomForm.SetMenu asked the
  menu for that free notification when it was assigned (Lazarus 3.0 onwards), and clearing Menu
  does not take it back. }
procedure TTyForm.TakeFormMenu;
begin
  {$IFNDEF DARWIN}
  if (Menu = nil) or TyFormIsDesigning(Self) then Exit;
  FTakenMenu := Menu;
  Menu := nil;
  {$ENDIF}
end;

procedure TTyForm.CreateWnd;
begin
  TakeFormMenu;   { #78: before LCL sizes the window and attaches the menu to it }
  inherited CreateWnd;
  {$IF DEFINED(LCLGtk2) or DEFINED(LCLGtk3) or DEFINED(LCLQt5) or DEFINED(LCLQt6)}
  ApplyResizeEdges;   { #304: before the first layout in the new window, and on every recreate }
  {$ENDIF}
  SyncEmbedding;      { #314: an embedded form's new window is a plain child from the start }
  { #452: after LCL's InitializeWnd has set AlphaBlend on the new window -- which would drop the
    key -- and on every recreate. }
  if FTransparentColor then ApplyTransparentColor;
end;

{ ---- #452: the colour key ---- }

{ #452 (review): the opacity tyControls.Transitions' fade sets, through TTyForm's own AlphaBlend
  setters when it is one -- LCL's would drop the colour key (the alpha alone, then no layered
  style at all). }
procedure TyFormSetOpacity(AForm: TCustomForm; AOn: Boolean; AValue: Byte);
begin
  if AForm is TTyForm then
  begin
    if AOn then
    begin
      TTyForm(AForm).AlphaBlend := True;
      TTyForm(AForm).AlphaBlendValue := AValue;
    end
    else
    begin
      TTyForm(AForm).AlphaBlendValue := AValue;
      TTyForm(AForm).AlphaBlend := False;
    end;
  end
  else if AOn then
  begin
    AForm.AlphaBlend := True;
    AForm.AlphaBlendValue := AValue;
  end
  else
  begin
    AForm.AlphaBlendValue := AValue;
    AForm.AlphaBlend := False;
  end;
end;

function TTyForm.ApplyTransparentColor: Boolean;
begin
  Result := False;
  if TyFormIsDesigning(Self) then Exit;   // as LCL's AlphaBlend: never on the design surface
  if not HandleAllocated then Exit;
  if IsEmbedded then Exit;                 // a layered child window is a different thing
  Result := TyApplyWindowColorKey(Self, FTransparentColor, FTransparentColorValue,
    inherited AlphaBlend, inherited AlphaBlendValue);
end;

function TTyForm.KeyedWindowEffect(const AEffect: TTyWindowEffect): TTyWindowEffect;
begin
  Result := AEffect;
  if FTransparentColor then
  begin
    Result.Shadow := False;
    Result.RadiusPx := 0;
  end;
end;

procedure TTyForm.SetTransparentColor(AValue: Boolean);
begin
  if FTransparentColor = AValue then Exit;
  FTransparentColor := AValue;
  ApplyTransparentColor;
  { the shadow and the corners follow (KeyedWindowEffect), and the frame model with them }
  if HandleAllocated and not TyFormIsDesigning(Self) then
  begin
    ApplyResizeStrategy;
    ApplyWindowEffects;
  end;
end;

procedure TTyForm.SetTransparentColorValue(AValue: TColor);
begin
  if FTransparentColorValue = AValue then Exit;
  FTransparentColorValue := AValue;
  if FTransparentColor then ApplyTransparentColor;
end;

function TTyForm.GetAlphaBlendTy: Boolean;
begin
  Result := inherited AlphaBlend;
end;

procedure TTyForm.SetAlphaBlendTy(AValue: Boolean);
begin
  if inherited AlphaBlend = AValue then Exit;
  inherited AlphaBlend := AValue;
  if FTransparentColor then ApplyTransparentColor;   // LCL's set dropped the key
end;

function TTyForm.GetAlphaBlendValueTy: Byte;
begin
  Result := inherited AlphaBlendValue;
end;

procedure TTyForm.SetAlphaBlendValueTy(AValue: Byte);
begin
  if inherited AlphaBlendValue = AValue then Exit;
  inherited AlphaBlendValue := AValue;
  if FTransparentColor then ApplyTransparentColor;
end;

procedure TTyForm.SetParent(NewParent: TWinControl);
begin
  { TCustomForm.SetParent destroys the window first and, for a visible form left without a
    parent, makes a new top-level one (CreateWnd syncs that one); what has no window -- the
    offered buttons, the engine's state, the theme registration -- follows here. }
  inherited SetParent(NewParent);
  SyncEmbedding;
  ParentControllerChanged;
end;

function TTyForm.IsEmbedded: Boolean;
begin
  Result := TyFormIsEmbedded(Self);
end;

procedure TTyForm.RestoreEmbeddedWindow(Data: PtrInt);
begin
  if IsEmbedded then TyRestoreEmbeddedWindow(Self);
end;

function TTyForm.ThemeController: TTyCustomStyleController;
begin
  if (FController <> nil) and not (csDestroying in FController.ComponentState) then
    Result := FController
  else if IsEmbedded then
    Result := TyParentController(Self)
  else
    Result := nil;
end;

procedure TTyForm.CMControlChange(var Msg: TLMessage);
begin
  inherited;
  TyControllerHostMessage(Msg);
end;

procedure TTyForm.CMControlListChange(var Msg: TLMessage);
begin
  inherited;
  TyControllerHostMessage(Msg);
end;

function TTyForm.LocalController: TTyCustomStyleController;
begin
  Result := FController;
end;

procedure TTyForm.ParentControllerChanged;
begin
  if (FController <> nil) or (csDestroying in ComponentState) then Exit;
  FOvrCacheValid := False;   // #543: the inherited controller may have changed
  UpdateThemeListener;
  KeepEmbeddedThemed(False);
  TyUpdateChildControllers(Self);
end;

procedure TTyForm.SyncEmbedding;
var
  emb: Boolean;
begin
  { The designer's form is never embedded; and a form being destroyed is taken off its parent by
    TControl.Destroy with half of itself already gone -- Destroy has let go of the listener. }
  if (csDestroying in ComponentState) or TyFormIsDesigning(Self) then Exit;
  emb := IsEmbedded;
  UpdateThemeListener;
  if emb <> FEmbeddedChrome then
  begin
    FEmbeddedChrome := emb;
    if emb then
    begin
      { What a top-level window may have been left in has no meaning on a control: the engine's
        maximize (its saved bounds are screen coordinates), a roll-up, a window state. A
        maximized window is put back at the bounds it had before, first: those are the bounds
        an Align on the page falls back to, and the ones it has when it is a window again --
        not the work area's. }
      if FEngine <> nil then
      begin
        if FEngine.Maximized and not FEngine.NativeMaximized then
          BoundsRect := FEngine.SavedBounds
        else if (FEngine.Maximized or (inherited WindowState = wsMaximized))
                and (RestoredWidth > 0) and (RestoredHeight > 0) then
          SetBounds(RestoredLeft, RestoredTop, RestoredWidth, RestoredHeight);   // the system's
        FEngine.Maximized := False;
        if (FTitleBar <> nil) and (FTitleBar.MaxButton <> nil) then
          FTitleBar.MaxButton.Kind := cbkMax;
      end;
      if FRolledUp then
      begin
        FRolledUp := False;
        Constraints.MinHeight := FSavedMinHeight;
      end;
      FFullScreen := False;
      if inherited WindowState <> wsNormal then inherited WindowState := wsNormal;
      FPreEmbedColor := Color;
      FThemedColor := Color;
      if FTitleBar <> nil then FPreEmbedBarColor := FTitleBar.Color else FPreEmbedBarColor := clDefault;
      FThemedBarColor := FPreEmbedBarColor;
    end
    else
    begin
      if FEngine <> nil then
        FEngine.CaptureInstalledPPI;   // a window again: the monitor's PPI is the authority again
      { Its colours as a window: the Controller's, as ApplyChromeTheme gives them; without one,
        the ones it had before it was embedded -- unless something else set them meanwhile. }
      if FController <> nil then
        ThemeChromeColors(FController)
      else
      begin
        if Color = FThemedColor then Color := FPreEmbedColor;
        if (FTitleBar <> nil) and (FTitleBar.Color = FThemedBarColor) then
          FTitleBar.Color := FPreEmbedBarColor;
      end;
      FEmbeddedThemeKey := '';
    end;
    SyncCaptionButtons;              // embedded: close only; a window: what BorderIcons offers
    if FTitleBar <> nil then FTitleBar.SyncSystemButtons;
    if not (csLoading in ComponentState) then KeepEmbeddedThemed(True);
    { A window again: its frame, zone and effects come from the show of its new window (DoShow),
      straight away for a visible form taken out of its parent, at the next Show for a hidden
      one -- the way a form created top-level gets them. }
  end;
  if emb and HandleAllocated then
    ApplyResizeStrategy;   // the embedded branch: no frame, no subclass, no zone (idempotent)
end;

procedure TTyForm.UpdateThemeListener;
var
  want: TTyCustomStyleController;
begin
  if IsEmbedded and not (csDestroying in ComponentState) then
    want := ThemeController
  else
    want := nil;
  if want <> FThemeListener then
  begin
    if FThemeListener <> nil then
    begin
      FThemeListener.UnregisterStyleable(Self);
      { the Controller's own notification stays: it is what drops FController }
      if FThemeListener <> FController then FThemeListener.RemoveFreeNotification(Self);
    end;
    FThemeListener := want;
    if want <> nil then want.RegisterStyleable(Self);
  end;
  { The free notification is what clears FThemeListener if the controller goes first (the
    default one too, at shutdown). Asked again even when nothing changed: SetController lets go
    of the notification of the Controller it replaces, which can be the one still listened to. }
  if FThemeListener <> nil then FThemeListener.FreeNotification(Self);
end;

procedure TTyForm.UpdateShowing;
begin
  inherited UpdateShowing;
  QueueEmbeddedCheck;
end;

procedure TTyForm.AdjustSize;
begin
  inherited AdjustSize;
  QueueEmbeddedCheck;
end;

procedure TTyForm.QueueEmbeddedCheck;
begin
  if FEmbedCheckQueued or TyFormIsDesigning(Self)
     or ([csDestroying, csLoading] * ComponentState <> []) then Exit;
  if (IsEmbedded <> FEmbeddedChrome)
     or (HandleAllocated and IsEmbedded and not TyEmbeddedWindowIsChild(Self)) then
  begin
    FEmbedCheckQueued := True;
    Application.QueueAsyncCall(@CheckEmbeddedWindow, 0);
  end;
end;

procedure TTyForm.CheckEmbeddedWindow(Data: PtrInt);
begin
  FEmbedCheckQueued := False;
  if (csDestroying in ComponentState) or TyFormIsDesigning(Self) then Exit;
  if HandleAllocated and IsEmbedded and not TyEmbeddedWindowIsChild(Self) then
    RecreateWnd(Self)   // CreateWnd makes a child window and syncs the chrome to it
  else
    SyncEmbedding;
end;

procedure TTyForm.PaintWindow(DC: HDC);
begin
  { TCustomForm.PaintWindow, which calls no inherited either, with OnPaint after Paint. }
  Canvas.Handle := DC;
  try
    Paint;
    if not TyFormIsDesigning(Self) and Assigned(OnPaint) then
      OnPaint(Self);
    if Designer <> nil then Designer.PaintGrid;
  finally
    Canvas.Handle := 0;
  end;
end;

procedure TTyForm.ThemeChromeColors(ACtrl: TTyCustomStyleController);
var
  bg, tbBg: TTyStyleSet;
begin
  if FTitleBar <> nil then
  begin
    { Density axis: with no explicit TitleHeight, re-derive the bar height from the active
      controller -- classic keeps 32 (byte-identical no-op), modern grows to --titlebar-height.
      Runtime only (the designer must not mutate the streamed bar's Height). DPI-scaled the same way
      EffectiveButtonWidthPx scales its metric (MulDiv by Font.PixelsPerInch), so it agrees with the
      HandleChangeBounds cross-monitor rescale instead of clobbering it. }
    if (not FTitleHeightExplicit) and not TyFormIsDesigning(Self) then
      FTitleBar.Height := MulDiv(TyTitleBarHeightFor(ACtrl), FTitleBar.Font.PixelsPerInch, 96);
    { Theme the title bar's OWN LCL Color, not just the form's. A windowed control hosted on
      the bar (a theme switcher, a light/dark toggle, a ghost button in its transparent state)
      erases its unpainted background to its PARENT's LCL Color -- if that stays the default
      clBtnFace the child shows a jarring OS-grey strip on top of the themed bar. Match it to the
      resolved title-bar surface (fall back to the form surface) so those areas read as themed. }
    tbBg := ACtrl.Model.ResolveStyle('TyTitleBar', '', []);
    if (tpBackground in tbBg.Present) and (tbBg.Background.Kind = tfkSolid) then
      FTitleBar.Color := TyColorToLCL(tbBg.Background.Color)
    else
    begin
      // TyForm fallback: the form's OWN style — StyleOverride included, so an overridden
      // window background carries into the bar's erase colour too.
      tbBg := ResolveChromeStyle(ACtrl);
      if (tpBackground in tbBg.Present) and (tbBg.Background.Kind = tfkSolid) then
        FTitleBar.Color := TyColorToLCL(tbBg.Background.Color);
    end;
  end;
  bg := ResolveChromeStyle(ACtrl);
  if (tpBackground in bg.Present) and (bg.Background.Kind = tfkSolid) then
    Color := TyColorToLCL(bg.Background.Color);
end;

procedure TTyForm.KeepEmbeddedThemed(AForce: Boolean);
var
  ctrl: TTyCustomStyleController;
  key: string;
begin
  if FInEmbeddedTheme or not IsEmbedded
     or ([csLoading, csDestroying, csDesigning] * ComponentState <> []) then Exit;
  { Only when what the background is resolved from moved (or the form was just embedded): the
    controller -- its own, or the default one -- its theme, the StyleOverride. Most Invalidates
    are none of these, and re-deriving the bar's height on each would undo a TitleBar.Height set
    in code long before the next theme switch would, as ApplyChromeTheme does for a top-level
    form. A theme change made on its own Controller reaches a top-level form only through
    ApplyChromeTheme; an embedded one follows it here, as it follows the default theme. }
  ctrl := ThemeController;
  key := Format('%p|%u|%s', [Pointer(ctrl), ctrl.Model.ThemeVersion, FStyleOverride]);
  if (key = FEmbeddedThemeKey) and not AForce then Exit;
  FEmbeddedThemeKey := key;
  FInEmbeddedTheme := True;
  try
    ThemeChromeColors(ctrl);
    FThemedColor := Color;
    if FTitleBar <> nil then FThemedBarColor := FTitleBar.Color;
  finally
    FInEmbeddedTheme := False;
  end;
end;

{ The minimize button's action, and the double-click's when the platform says minimize. }
procedure TTyForm.MinimizeWindow;
begin
  { #314: nothing to minimize on a control -- Windows made the embedded form an iconic MDI-style
    child, macOS would send the HOST window to the Dock. }
  if IsEmbedded then Exit;
  { The platform's own minimize first: macOS sends THIS window to the Dock. (LCL-Cocoa's
    Application.Minimize is NSApp.hide -- the whole application.) }
  if TyMinimizeWindow(Self) then Exit;
  // A borderless (bsNone) window minimized via WindowState shrinks to the legacy bottom-left
  // desktop box, NOT the taskbar. For the main form, minimize the whole app (LCL routes it to the
  // taskbar button); a secondary form falls back to the plain window state.
  if Application.MainForm = Self then
    Application.Minimize
  else
    WindowState := wsMinimized;
end;

procedure TTyForm.DoMinimizeClick(Sender: TObject);
begin
  MinimizeWindow;
end;

procedure TTyForm.DoMaxRestoreClick(Sender: TObject);
begin
  if not FResizable then Exit;   // a fixed window can't maximize; the engine asks CanMaximize
  if FEngine <> nil then FEngine.ToggleMaximize;
end;

procedure TTyForm.DoCloseClick(Sender: TObject);
begin Close; end;

procedure TTyForm.FormIconChanged(Sender: TObject);
begin
  Perform(CM_ICONCHANGED, 0, 0);
end;

procedure TTyForm.CMIconChanged(var Message: TLMessage);
var
  i: Integer;
begin
  inherited;
  if FBars <> nil then
    for i := 0 to FBars.Count - 1 do
      TTyCustomTitleBar(FBars[i]).HostIconChanged;
  if (FTitleBar <> nil) and (FTitleBar.FBarHost <> Self) then
    FTitleBar.HostIconChanged;
end;

procedure TTyForm.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if (FEngine <> nil) and not (csDesigning in ComponentState) then
    FEngine.FormMouseDown(Button, Shift, X, Y);
end;

procedure TTyForm.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);
  if (FEngine <> nil) and not (csDesigning in ComponentState) then
    FEngine.FormMouseMove(Shift, X, Y);
end;

procedure TTyForm.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  if (FEngine <> nil) and not (csDesigning in ComponentState) then
    FEngine.FormMouseUp(Button, Shift, X, Y);
end;

procedure TTyForm.DoOnChangeBounds;
begin
  inherited DoOnChangeBounds;
  FGlassKey := '';   // client size changed -> next Paint resnapshots the backdrop
  if (FEngine <> nil) and not TyFormIsDesigning(Self) then
    FEngine.HandleChangeBounds;
end;

procedure TTyForm.Resizing(State: TWindowState);
var
  reportedState: TWindowState;
  {$IFDEF LCLWin32}
  wasShowing: Boolean;
  {$ENDIF}
begin
  if IsEmbedded then
  begin
    { #314. Code that holds the form as a TForm (or TCustomForm) sets WindowState past
      SetWindowStateTy -- a property is bound to the type it is read through -- and the LCL
      shows the child maximized over its parent's client, or as an iconic MDI-style box. The
      window reports it here; it is put back to normal at once, so WindowState stays wsNormal
      and OnWindowStateChange does not fire. }
    if (State <> wsNormal) and not FRestoringEmbedded and not (csDesigning in ComponentState) then
    begin
      FRestoringEmbedded := True;
      try
        inherited WindowState := wsNormal;   // the field, and the window shown normal again
      finally
        FRestoringEmbedded := False;
      end;
      { A minimize is still under way while it reports itself, and overrides a restore asked
        for from inside it: the window is looked at again once the message is done with. }
      Application.QueueAsyncCall(@RestoreEmbeddedWindow, 0);
    end;
    inherited Resizing(wsNormal);
    Exit;   // a child's size reports say nothing of a window state (the engine is not told)
  end;
  { #193: the engine's maximize is a plain SetBounds, so the widgetset reports every size change
    of the maximized window as wsNormal; WindowState stays wsMaximized through them, as it does
    through the system's own. Nor does a show change it: the window is shown as WindowState
    says, and the wsNormal heard in it is the engine adopting a wsMaximized (its SetBounds,
    before the maximize is its own) -- it used to turn WindowState wsNormal and fire
    OnWindowStateChange at the start of every form designed maximized. The engine below hears
    the report as it came. }
  if not (FShowingUp and (State = wsNormal)) then
  begin
    {$IFDEF LCLWin32}
    wasShowing := Showing;
    {$ENDIF}
    reportedState := State;
    if (State = wsNormal) and EngineOwnsMaximize then
      reportedState := wsMaximized;
    inherited Resizing(reportedState);
    {$IFDEF LCLWin32}
    // OnWindowStateChange can synchronously restore the window. Keep the newer state.
    if wasShowing and (inherited WindowState <> reportedState) then Exit;
    {$ENDIF}
  end;
  if (FEngine = nil) or TyFormIsDesigning(Self) then Exit;
  {$IFDEF LCLGtk2}
  { LCL-GTK2 does not ask the window which state it is in: every size report carries the form's
    own WindowState back (SendSizeNotificationToLCL). A wsMaximized while the engine owns the
    maximize is that echo -- the window manager has maximized nothing -- and taking it for the
    system's maximize handed the way back to a window manager that had none to undo (#304: the
    ring taken off for the maximize resizes the window once more, and its report came back
    so). }
  if (State = wsMaximized) and EngineOwnsMaximize then Exit;
  {$ENDIF}
  { wsMinimized / wsFullScreen are deliberately NOT forwarded: minimizing a maximized window
    must not make the chrome forget it was maximized (Windows restores it straight back to
    maximized, and reports wsMaximized again when it does). }
  case State of
    wsMaximized: FEngine.SyncNativeMaximized(True);
    wsNormal:    FEngine.SyncNativeMaximized(False);
  end;
  { The system's full screen gives its own title bar its own look back (TyApplyWindowFrame).
    The widgetset reports going in and coming out here and nowhere else. }
  if (State = wsFullScreen) <> FFullScreen then
  begin
    FFullScreen := State = wsFullScreen;
    ApplyWindowFrame;
    {$IF DEFINED(LCLGtk2) or DEFINED(LCLGtk3) or DEFINED(LCLQt5) or DEFINED(LCLQt6)}
    ApplyResizeEdges;   // #304: no resize zone in full screen
    {$ENDIF}
  end;
end;

procedure TTyForm.DoConstraintsChange(Sender: TObject);
begin
  inherited DoConstraintsChange(Sender);
  if not (csLoading in ComponentState) then ApplyWindowFrame;   // Loaded applies it once streaming is done
end;

{$IF DEFINED(LCLGtk2) or DEFINED(LCLGtk3) or DEFINED(LCLQt5) or DEFINED(LCLQt6)}
procedure TTyForm.AdjustClientRect(var ARect: TRect);
var
  zone: Integer;
  maxed: Boolean;
begin
  inherited AdjustClientRect(ARect);
  // The resize gutter (zone + maximized state live on the chrome engine), only where the
  // widgetset does not keep the zone (FEdgeGutter, set by ApplyResizeEdges).
  if FEngine <> nil then
  begin
    zone := FEngine.BorderZonePx;
    maxed := FEngine.Maximized;
  end
  else
  begin
    zone := MulDiv(6, Font.PixelsPerInch, 96);
    maxed := False;
  end;
  // #314: never on an embedded form, whatever the last window's answer was
  ARect := TyResizeGutterRect(ARect, zone, ResizableInForce, maxed, FEdgeGutter and not IsEmbedded);
end;

procedure TTyForm.ApplyResizeEdges(AMaximizing: Boolean);
var
  zone: Integer;
  mode: TTyEdgeZoneMode;
  eff: TTyEdgeZoneEffect;
  wasGutter: Boolean;
begin
  { Not in the designer: the design surface is the IDE's window, and the form it shows is the
    client -- coordinates and anchors are relative to it there as they are at run time, and
    ClientWidth / ClientHeight stream as on every other platform. }
  if TyFormIsDesigning(Self) then Exit;
  if not HandleAllocated then Exit;   // CreateWnd applies it once there is a window
  { #314: none for an embedded form. Its widget is no window, so the widgetset refuses the zone
    (ezmNone) -- which used to switch the gutter on and inset the form 6 px inside its page,
    with a band that resized it there. }
  if FEngine <> nil then
    zone := TyFormEdgeZone(FEngine.BorderZonePx, ResizableInForce, FEngine.Maximized or AMaximizing,
      FRolledUp, FFullScreen, IsEmbedded)
  else
    zone := 0;
  if zone > 0 then
    mode := TySetResizeEdges(Self, zone, @FEngine.EdgeMouse)
  else
    mode := TySetResizeEdges(Self, 0, nil);
  eff := TyEdgeZoneEffect(zone, mode);
  wasGutter := FEdgeGutter;
  FEdgeGutter := eff.Gutter;
  if FEngine <> nil then FEngine.EdgesByWidgetset := eff.ByWidgetset;
  if eff.ClientInset <> FClientInset then
  begin
    { The client is a different size inside the same window: LCL hears of a window resize, not
      of this, so the cached client rect is dropped and the children aligned anew. }
    FClientInset := eff.ClientInset;
    InvalidateClientRectCache(True);
    DoAdjustClientRectChange;
  end
  else if FEdgeGutter <> wasGutter then
    ReAlign;
end;

{$IFDEF LCLGtk2}
function TTyForm.GetClientOrigin: TPoint;
begin
  Result := inherited GetClientOrigin;
  if (FClientInset > 0) and (Result.X = Left) and (Result.Y = Top) then
  begin
    Inc(Result.X, FClientInset);
    Inc(Result.Y, FClientInset);
  end;
end;
{$ENDIF}

procedure TTyForm.DestroyWnd;
begin
  { Off the window while it is still there: the widgetset's hooks are on its widgets. }
  if HandleAllocated and not (csDesigning in ComponentState) then
    TySetResizeEdges(Self, 0, nil);
  FClientInset := 0;
  FEdgeGutter := False;   // #314: the next window answers for itself (ApplyResizeEdges)
  if FEngine <> nil then FEngine.EdgesByWidgetset := False;
  inherited DestroyWnd;
end;

procedure TTyForm.CMMouseEnter(var Message: TLMessage);
begin
  inherited;
  if (FEngine <> nil) and not (csDesigning in ComponentState) then
    FEngine.ClearResizeCursor;   // #15: drop a resize cursor left stuck by a closed popup menu
end;

procedure TTyForm.Activate;
begin
  inherited Activate;
  if (FEngine <> nil) and not (csDesigning in ComponentState) then
    FEngine.ClearResizeCursor;   // #15: same, for a menu that briefly took window activation
end;
{$ENDIF}

function TTyForm.GetTitleHeight: Integer;
begin
  if FTitleBar <> nil then Result := FTitleBar.Height else Result := 0;
end;

procedure TTyForm.ToggleRollUp;
var
  th: Integer;
begin
  if IsEmbedded then Exit;   // #314: its height is its parent's to give (Align, anchors)
  th := GetTitleHeight;
  if th <= 0 then Exit;   // no title bar -> nothing to roll up to
  if FRolledUp then
  begin
    FRolledUp := False;
    ApplyResizeStrategy;                        // restore WS_THICKFRAME BEFORE growing back
    Constraints.MinHeight := FSavedMinHeight;
    if FUnrolledHeight > th then Height := FUnrolledHeight;
  end
  else
  begin
    if Height <= th then Exit;   // already at/under the title bar height -> nothing to collapse
    FUnrolledHeight := Height;
    // A shown WS_THICKFRAME window won't shrink below the OS sizing-border minimum, which leaves a
    // content sliver under the title bar (Constraints can't override it). Drop the thick frame
    // while rolled (via ApplyResizeStrategy reading FRolledUp) so it collapses to exactly the title
    // bar; also lower Constraints.MinHeight. Both restored on unroll.
    FSavedMinHeight := Constraints.MinHeight;
    Constraints.MinHeight := th;
    FRolledUp := True;
    ApplyResizeStrategy;                        // strip WS_THICKFRAME BEFORE shrinking
    Height := th;
  end;
  ApplyWindowEffects;   // OS corners follow the new height
end;

procedure TTyForm.SetTitleHeight(AValue: Integer);
var ppi: Integer;
begin
  FTitleHeightExplicit := True;   // an explicit set (code/.lfm) pins the height, overriding the density metric
  { a6256. Remember the pin in LOGICAL px so a later monitor crossing can DERIVE the device
    height from it (see TyTitleBarDeviceHeight) instead of multiplying the running value.
    At 96 PPI -- the designer, the .lfm, and every single-monitor 100% run -- this is the
    identity, so nothing about the existing behaviour moves. }
  ppi := 96;
  if FTitleBar <> nil then ppi := FTitleBar.Font.PixelsPerInch;
  if ppi <= 0 then ppi := 96;
  FTitleHeightLogical := MulDiv(AValue, 96, ppi);
  if (FTitleBar <> nil) and (FTitleBar.Height <> AValue) then FTitleBar.Height := AValue;
end;

procedure TTyForm.SetResizable(AValue: Boolean);
begin
  if FResizable = AValue then Exit;
  FResizable := AValue;
  SyncCaptionButtons;   // Resizable gates the maximize button (hide, not just disable)
  ApplyResizeStrategy;   // per-platform style toggle (Windows: WS_THICKFRAME + NC subclass)
end;

function TTyForm.GetBorderStyleTy: TFormBorderStyle;
begin
  Result := FBorderStyleTy;
end;

procedure TTyForm.SetBorderStyleTy(AValue: TFormBorderStyle);
begin
  // the window itself is borderless whatever is asked; the style is the chrome's (#486)
  if inherited BorderStyle <> bsNone then inherited BorderStyle := bsNone;
  if FBorderStyleTy = AValue then Exit;
  FBorderStyleTy := AValue;
  SyncCaptionButtons;    // the buttons it offers
  ApplyResizeStrategy;   // the sizing frame, as SetResizable
end;

function TTyForm.ResizableInForce: Boolean;
begin
  Result := FResizable and not (FBorderStyleTy in [bsSingle, bsDialog, bsToolWindow]);
end;

function TTyForm.BorderIconsInForce: TBorderIcons;
begin
  Result := BorderIcons;
  if FBorderStyleTy in [bsDialog, bsToolWindow, bsSizeToolWin] then
    Result := Result - [biMinimize, biMaximize];
end;

procedure TTyForm.TextChanged;
begin
  inherited TextChanged;
  if FTitleBar <> nil then FTitleBar.HostCaptionChanged;   // #485
end;

function TTyForm.GetBorderIconsTy: TBorderIcons;
begin Result := inherited BorderIcons; end;

function TTyForm.GetWindowStateTy: TWindowState;
begin
  { #314: wsNormal for an embedded form, whatever the field holds -- TCustomForm's setter, which
    a TForm reference reaches, writes it; a hidden form has no window to report it back
    through, and the field is set right only at its show (AdoptInitialWindowState). }
  if IsEmbedded then
    Result := wsNormal
  else
    Result := inherited WindowState;
end;

procedure TTyForm.SetWindowStateTy(AValue: TWindowState);
begin
  { #314: an embedded form is not a window -- Windows maximized it over its parent's client and
    minimized it into an MDI-style icon. It stays wsNormal; a value streamed from the .lfm is
    dropped at its show (AdoptInitialWindowState). }
  if (AValue <> wsNormal) and IsEmbedded then Exit;
  // Let WM_SIZE report a native restore so LCL fires OnWindowStateChange. Assigning
  // the inherited property would write the new state before the report arrives.
  if (AValue = wsNormal) and (inherited WindowState = wsMaximized) and
     not (csDesigning in ComponentState) and TyToggleNativeMaximize(Self, True) then Exit;
  { #193: the system holds no maximize of the engine's to undo -- asked to show the window
    normal, it finds it normal already and does nothing -- so the engine undoes its own. }
  if (AValue = wsNormal) and EngineOwnsMaximize then
  begin
    // a minimized window is the system's to bring back first: as the engine left it, maximized
    if inherited WindowState = wsMinimized then
      inherited WindowState := wsNormal;
    FEngine.RestoreFromWorkArea;
  end
  else
    inherited WindowState := AValue;
end;

function TTyForm.EngineOwnsMaximize: Boolean;
begin
  Result := (FEngine <> nil) and not (csDesigning in ComponentState)
    and FEngine.Maximized and not FEngine.NativeMaximized;
end;

procedure TTyForm.EngineMaximizeChanged(AMaximized: Boolean);
const
  States: array[Boolean] of TWindowState = (wsNormal, wsMaximized);
begin
  { Not while a show is under way: the widgetset is about to read WindowState and would maximize
    the window itself (AdoptInitialWindowState). CMShowingChanged says it afterwards. }
  if FShowingUp then Exit;
  if Showing then
    inherited Resizing(States[AMaximized])   // what the widgetset calls for the system's maximize
  else
    inherited WindowState := States[AMaximized];   // hidden: the field alone, as LCL keeps it
end;

procedure TTyForm.CMShowingChanged(var Message: TLMessage);
var
  h: TNotifyEvent;
begin
  FShowingUp := Showing and not TyFormIsDesigning(Self);
  try
    inherited CMShowingChanged(Message);
  finally
    FShowingUp := False;
  end;
  if Showing and EngineOwnsMaximize and (inherited WindowState = wsNormal) then
  begin
    { The window is up, maximized by the engine. WindowState was wsMaximized all along to the
      application -- it was wsNormal only for the widgetset to read -- so it changes without an
      OnWindowStateChange, as a form LCL shows maximized changes without one. }
    h := OnWindowStateChange;
    OnWindowStateChange := nil;
    try
      inherited Resizing(wsMaximized);
    finally
      OnWindowStateChange := h;
    end;
  end;
end;

class procedure TTyForm.WSRegisterClass;
begin
  inherited WSRegisterClass;
  TyRegisterFormWidgetset(TTyForm);
end;

procedure TTyForm.CMTyNcEnvironmentChanged(var Message: TLMessage);
begin
  ApplyWindowEffects;    // the shadow's frame extension asks for composition too
  ApplyResizeStrategy;
end;

procedure TTyForm.SetBorderIconsTy(AValue: TBorderIcons);
begin
  inherited BorderIcons := AValue;
  SyncCaptionButtons;
  // biMaximize also drives the window's WS_MAXIMIZEBOX — which is what lets the OS maximize it
  // (Aero Snap to the top edge, Win+Up). The inherited setter recomputes that bit from BorderIcons
  // ALONE, ignoring Resizable, so re-assert our own combination on top of it.
  ApplyResizeStrategy;
end;

procedure TTyForm.SyncCaptionButtons;
begin
  if FTitleBar = nil then Exit;
  { OFFER, do not write the switches. The bar's ShowMinimize/ShowMaximize/ShowClose are the
    user's -- a designer-set False streams into the bar before Loaded runs this -- and writing
    them from here is exactly what used to throw that False away on every start. }
  { Maximize is offered by Resizable and the icons in force, not by the edges: a bsSingle form
    keeps its maximize button (review of #486). }
  FTitleBar.OfferedButtons := TyOfferedCaptionButtons(BorderIconsInForce, FResizable,
    IsEmbedded);
end;

function TTyForm.CanMaximize: Boolean;
begin
  Result := FResizable and (biMaximize in BorderIconsInForce)
    and ((FTitleBar = nil) or FTitleBar.ShowMaximize)
    and not IsEmbedded;   // #314
end;

procedure TTyForm.ApplyResizeStrategy;
{$IFDEF LCLWin32}
var
  capH, zone: Integer;
  resiz, workAreaMaximized: Boolean;
  ctrl: TTyCustomStyleController;
  eff: TTyWindowEffect;
  frame: TTyNcFrame;
{$ENDIF}
begin
  if TyFormIsDesigning(Self) then Exit;   // never poke the window on the design surface
  if IsEmbedded then
  begin
    { #314. A form on another control is a child window like any Ty container's: no frame or
      caption styles, no NC subclass (the host's edge passthrough adopts its window as any other
      child), no resize zone or gutter on GTK / Qt, no frame of the system's (macOS: the window
      there is the host's). }
    TyNcApplyEmbedded(Self);
    {$IF DEFINED(LCLGtk2) or DEFINED(LCLGtk3) or DEFINED(LCLQt5) or DEFINED(LCLQt6)}
    ApplyResizeEdges;   // zone 0 (TyFormEdgeZone)
    {$ENDIF}
    if FTitleBar <> nil then FTitleBar.SyncSystemButtons;
    Exit;
  end;
  {$IFDEF LCLWin32}
  // Win32 widgetset native NC resize: assert/clear WS_THICKFRAME per FResizable + (re)install the HWND
  // subclass that handles WM_NCCALCSIZE/WM_NCHITTEST (see tyControls.Win32WS / the B1 note).
  // Caption-drag band height = the title bar's height when one is associated, else 0 (no caption
  // zone). Guarded by HandleAllocated (the helper also no-ops without a handle).
  if HandleAllocated then
  begin
    if FTitleBar <> nil then capH := FTitleBar.Height else capH := 0;
    if FEngine <> nil then zone := FEngine.BorderZonePx
    else zone := MulDiv(6, Font.PixelsPerInch, 96);
    // A rolled-up (window-shade) window drops WS_THICKFRAME: its sizing border enforces an OS
    // minimum window height that would otherwise leave a content sliver under the title bar, and
    // a collapsed window needs no edge-resize anyway. Restored when unrolled.
    resiz := ResizableInForce and not FRolledUp;
    { The frame model (#313) -- TyNcFrameFor holds the whole rule and why: no system frame on
      Windows 10 and older, the top-only frame on 11 or when a theme asks for it
      (window-frame: system), none and no WS_CAPTION with window-shadow: false, on XP, or with
      composition off. The shadow and window-frame come from the same resolve (chrome style incl.
      StyleOverride) and the same controller fallback as ApplyWindowEffects, so the two stay in
      lock-step across first show / theme switch / live override flip / maximize-restore. }
    if FController <> nil then ctrl := FController else ctrl := TyDefaultController;
    eff := KeyedWindowEffect(TyResolveWindowEffect(ResolveChromeStyle(ctrl), False));   // #452
    // The NC subclass reads IsZoomed for native maximize, even before WM_SIZE reaches LCL.
    workAreaMaximized := (FEngine <> nil) and FEngine.Maximized and not FEngine.NativeMaximized;
    frame := TyNcFrameFor(TyOsFrameKind, TyDwmComposition, eff.Shadow, resiz,
      workAreaMaximized, eff.FrameMode);
    TyNcApplyResize(Self, resiz, zone, capH,
      workAreaMaximized,
      CanMaximize and not FRolledUp,            // allow native maximize (WS_MAXIMIZEBOX): the button's presence
      frame.Model, frame.Caption, frame.ZoneInClient);
    { LCL sets WS_MINIMIZEBOX from the raw BorderIcons, so Windows (Win+Down, the taskbar button)
      could minimize a dialog that offers no minimize button (review of #486). }
    TyApplyMinimizeBox(Self, biMinimize in BorderIconsInForce);
  end;
  {$ENDIF}
  {$IF DEFINED(LCLGtk2) or DEFINED(LCLGtk3) or DEFINED(LCLQt5) or DEFINED(LCLQt6)}
  ApplyResizeEdges;   // #304: GTK/Qt draw no frame; the window's own zone holds the edges
  {$ENDIF}
  // Every platform: the frame the system draws, where it draws one for us -- on macOS a titled
  // window with a transparent, full-size title bar (TyApplyWindowFrame). GTK/Qt draw none.
  ApplyWindowFrame;
end;

function TTyForm.WindowFrame: TTyWindowFrame;
var
  offered: TTyCaptionButtonFlags;
begin
  Result := Default(TTyWindowFrame);
  Result.Resizable := ResizableInForce and not FRolledUp;
  if FTitleBar <> nil then
  begin
    Result.CanClose := FTitleBar.WantsButton(cbfClose);
    Result.CanMinimize := FTitleBar.WantsButton(cbfMinimize);
    Result.SystemButtons := FTitleBar.UsesSystemButtons;
  end
  else
  begin
    offered := TyResolveCaptionButtons(BorderIconsInForce, FResizable);
    Result.CanClose := cbfClose in offered;
    Result.CanMinimize := cbfMinimize in offered;
  end;
  Result.CanMaximize := CanMaximize and not FRolledUp;
  Result.FullScreen := FFullScreen;
  { No narrower than the title bar's content needs -- or than Constraints ask, if that is more. }
  Result.MinSize.cx := Constraints.MinWidth;
  Result.MinSize.cy := Constraints.MinHeight;
  if (FTitleBar <> nil) and (FTitleBar.MinFormWidth > Result.MinSize.cx) then
    Result.MinSize.cx := FTitleBar.MinFormWidth;
end;

procedure TTyForm.ApplyWindowFrame;
begin
  if TyFormIsDesigning(Self) then Exit;   // never restyle the IDE's design surface
  { #314: an embedded form's view is in the HOST's window, whose frame is the host's. }
  if not IsEmbedded then TyApplyWindowFrame(Self, WindowFrame);
  if FTitleBar <> nil then FTitleBar.SyncSystemButtons;
end;

function TTyForm.GlassBackdrop: TBGRABitmap;
begin
  Result := FGlassBackdrop;
end;

function TTyForm.GlassSharpBackdrop: TBGRABitmap;
begin
  Result := FSharpBackdrop;
end;

function TTyForm.GlassClientOrigin: TPoint;
begin
  Result := ClientOrigin;
end;

function TTyForm.GlassUnderTitlebar: Boolean;
begin
  Result := (FController <> nil)
    and ResolveChromeStyle(FController).BackgroundUnderTitlebar;
end;

procedure TTyForm.RebuildBackdrop;
var
  bg: TTyStyleSet;
  P: TTyPainter;
  blurDev: Integer;
  newKey: string;
  sc: TTyCanvasScale;
  ctrl: TTyCustomStyleController;
begin
  // Non-image (or no controller): no photo backdrop -> drop any stale snapshot and bail.
  ctrl := ThemeController;   // #314: an embedded form's background comes from the default one
  if ctrl = nil then
  begin
    FreeAndNil(FSharpBackdrop);
    FreeAndNil(FGlassBackdrop);
    FGlassKey := '';
    Exit;
  end;
  bg := ResolveChromeStyle(ctrl);
  if not ((tpBackground in bg.Present) and (bg.Background.Kind = tfkImage)) then
  begin
    FreeAndNil(FSharpBackdrop);   // non-image theme: drop any stale backdrop
    FreeAndNil(FGlassBackdrop);
    FGlassKey := '';
    Exit;
  end;
  if (ClientWidth <= 0) or (ClientHeight <= 0) then Exit;   // not laid out yet — nothing to snapshot
  // FSharpBackdrop is the photo base EVERY control samples for its corners, so build it for
  // ANY image theme; the once-blurred FGlassBackdrop is built only when the theme uses glass.
  // Keyed on image+client-size+blur so it rebuilds only when something changes (the blur
  // dev-px is in the key, so an image->image switch that drops glass rebuilds + frees the old
  // blurred backdrop). When the key is unchanged the snapshot is already current — skip.
  blurDev := MulDiv(FGlassBlurLogical, Font.PixelsPerInch, 96);
  { The controls sample the backdrops in DEVICE pixels, at S times their layout offset (#83), so
    the snapshot is taken at the device scale of the form's own canvas -- the screen it is on --
    and the blur is S times as wide, for the same frost in layout pixels. A change of S (the
    window moved to another screen) is in the key. }
  sc := TyCanvasDeviceScale(Canvas);
  if sc.Scale < 1 then sc.Scale := 1;
  newKey := bg.Background.ImagePath + '|' + IntToStr(ClientWidth) + 'x'
    + IntToStr(ClientHeight) + '|' + IntToStr(blurDev) + '|' + IntToStr(sc.Scale);
  if (FSharpBackdrop <> nil) and (newKey = FGlassKey) then Exit;
  // Build the snapshot OFFSCREEN. CRITICAL: pass a NIL canvas so EndPaint does NOT blit to
  // any DC (the form is WS_CLIPCHILDREN — drawing the photo here, outside a WM_PAINT, would
  // be erased or clobber the children); it still frees the painter's internal bitmap, which
  // TTyPainter only releases in EndPaint (no destructor), so this also avoids a leak. We
  // Duplicate the composited image BEFORE EndPaint frees P.Bitmap.
  P := TTyPainter.Create;
  try
    P.BeginPaintScaled(nil, Rect(0, 0, ClientWidth, ClientHeight), Font.PixelsPerInch, sc);
    P.FillBackground(Rect(0, 0, ClientWidth, ClientHeight), bg.Background, 0);
    FreeAndNil(FSharpBackdrop);
    FreeAndNil(FGlassBackdrop);
    FSharpBackdrop := P.Bitmap.Duplicate as TBGRABitmap;  // photo base (all controls)
    if FGlassBlurLogical > 0 then
    begin
      if blurDev > 0 then
        FGlassBackdrop := FSharpBackdrop.FilterBlurRadial(blurDev * sc.Scale, rbFast) as TBGRABitmap
      else
        FGlassBackdrop := FSharpBackdrop.Duplicate as TBGRABitmap;
    end;
    FGlassKey := newKey;
    P.EndPaint;   // nil canvas -> no blit, just frees P.Bitmap (avoids the leak)
  finally
    P.Free;
  end;
end;

procedure TTyForm.EnsureBackdrop;
begin
  RebuildBackdrop;
end;

function TTyForm.PaintBackgroundInto(ABmp: TBGRABitmap; AScale: Integer): Boolean;
var
  bg: TTyStyleSet;
  P: TTyPainter;
  r: TRect;
  sc: TTyCanvasScale;
  ctrl: TTyCustomStyleController;
begin
  Result := False;
  { #314: an embedded form without a Controller is themed by the default controller, as every
    Ty control on it is; a top-level one without one keeps its LCL Color. }
  ctrl := ThemeController;
  if (ABmp = nil) or (ctrl = nil) then Exit;
  bg := ResolveChromeStyle(ctrl);
  if not (tpBackground in bg.Present) then Exit;
  if AScale < 1 then AScale := 1;
  { no canvas to ask: the scale is the caller's, the rectangle the layout one (#83) }
  sc.Scale := AScale;
  sc.DeviceUnits := False;
  r := Rect(0, 0, ABmp.Width div AScale, ABmp.Height div AScale);
  P := TTyPainter.Create;
  try
    P.BeginPaintOnScaled(nil, r, Font.PixelsPerInch, ABmp, sc);
    P.FillBackground(r, bg.Background, 0);
    // Themed window frame (non-image themes; e.g. the XP Luna blue border). The title bar
    // covers the top run; the side + bottom runs show in the client margins.
    if (bg.Background.Kind <> tfkImage)
       and (tpBorderColor in bg.Present) and (bg.BorderWidth > 0) then
      P.StrokeBorder(r, bg.BorderRadius, bg.BorderWidth, bg.BorderColor);
    P.EndPaint;   // no canvas: nothing is drawn, the bitmap stays the caller's
  finally
    P.Free;
  end;
  Result := True;
end;

function TTyForm.BackgroundCacheKey: string;
var
  ver: Cardinal;
  ctrl: TTyCustomStyleController;
begin
  ctrl := ThemeController;   // #314: what PaintBackgroundInto renders from
  if ctrl <> nil then ver := ctrl.Model.ThemeVersion else ver := 0;
  Result := Format('%p|%u|%d|%d|%s', [Pointer(ctrl), ver, Font.PixelsPerInch,
    Integer(Color), FStyleOverride]);
end;

procedure TTyForm.RenderBackgroundTo(ACanvas: TCanvas; const ARect: TRect);
var
  bmp: TBGRABitmap;
  s: Integer;
begin
  // Paint the themed `form` background (image / solid / gradient) OPAQUELY across ARect. Called by
  // the form's own Paint and, on a 3.x form that still streams the deprecated TTyFormSurface, by
  // TTyFormSurface.Paint too (onto the surface's edge-reaching canvas, so the WS_THICKFRAME dead
  // band is covered). The glass backdrop snapshot is kept current separately via EnsureBackdrop.
  // App controls paint on top in their own windows.
  if (ARect.Right > ARect.Left) and (ARect.Bottom > ARect.Top) then
  begin
    { rendered at the canvas's device scale, S times the layout size (#83) }
    s := TyCanvasDeviceScale(ACanvas).Scale;
    if s < 1 then s := 1;
    bmp := TBGRABitmap.Create((ARect.Right - ARect.Left) * s, (ARect.Bottom - ARect.Top) * s,
      BGRAPixelTransparent);
    try
      if PaintBackgroundInto(bmp, s) then
      begin
        TyDrawRasterBitmap(ACanvas, ARect, bmp, False);   // as the painter's EndPaint lays it down
        Exit;
      end;
    finally
      bmp.Free;
    end;
  end;
  // No controller / no bg token: opaque LCL Color fill (still covers the band with the fallback colour).
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := Color;
  ACanvas.FillRect(ARect);
end;

procedure TTyForm.Paint;
begin
  { DESIGN SURFACE: skip the full-client fill. On the Lazarus main IDE design surface the designer
    ends up drawing the form's children into the SAME DC before this runs, and this fill is a BGRA
    blit that overwrites whatever is already on the DC — so it painted OVER every child. The symptom
    was brutal and misleading: EVERY control inside a TTyForm vanished in the designer, including
    plain LCL ones (a bare TButton), while the identical form rendered perfectly at run time and
    under a headless csDesigning render, and TTy controls dropped on a plain TForm were fine.
    (Lazarus 4.4's designer paints in an order where this was harmless, which is why it only showed
    up on main.) At run time children are separate HWNDs clipped out of the parent DC, so the fill
    can't reach them and the themed background is still painted normally. The design-time background
    then comes from the form's ordinary LCL Color erase, which participates in child clipping. }
  { OnPaint is not fired there either (PaintWindow), for the same reason: what a handler draws
    would land in the same DC over the children the designer has just drawn. }
  if TyFormIsDesigning(Self) then Exit;
  // Keep the glass snapshot current and paint the themed background on the form's own DC, from
  // the kept copy when nothing it depends on changed (#301). Only a 3.x form that still streams the
  // deprecated TTyFormSurface has one; it covers the client and paints the same background through
  // the same cache.
  EnsureBackdrop;
  PaintBackgroundCached(Canvas, ClientWidth, ClientHeight);
  { No inherited: TCustomControl.Paint would fire OnPaint here, under whatever a descendant draws
    after calling this. #314: PaintWindow fires it once the whole Paint chain is done. }
end;

procedure TTyForm.DropBackgroundCache;
begin
  if FBgCache <> nil then FBgCache.Drop;
end;

procedure TTyForm.Invalidate;
begin
  DropBackgroundCache;   // as a container's own Invalidate does (TTyPanel)
  inherited Invalidate;
  { #314: a theme change reaches an embedded form only as this (it is registered with its
    controller as a styleable, as a TTyFrame is): its LCL colours follow, as ApplyChromeTheme
    makes a top-level form's follow. }
  KeepEmbeddedThemed;
end;

procedure TTyForm.PaintBackgroundCached(ACanvas: TCanvas; AWidth, AHeight: Integer);
var
  key: string;
  bmp: TBGRABitmap;
  themed: Boolean;
  sc: TTyCanvasScale;
begin
  { The designer repaints rarely and streams while it does, so the cache is for run time only. }
  if TyFormIsDesigning(Self) or (AWidth <= 0) or (AHeight <= 0) then
  begin
    RenderBackgroundTo(ACanvas, Rect(0, 0, AWidth, AHeight));
    Exit;
  end;
  {$IFDEF LCLWin32}
  { No pixel of the form is in this paint: its controls cover it, as they do on most forms at
    every step of a resize. Rendering the background at the new size would be work nobody sees
    (#303); the first paint that shows a part of the form renders it. Win32 only -- the one
    widgetset whose clip box for a window's canvas has been checked. }
  if IsRectEmpty(ACanvas.ClipRect) then Exit;
  {$ENDIF}
  key := BackgroundCacheKey;
  if FBgCache = nil then FBgCache := TTyPaintCache.Create;
  if key <> FBgKey then
  begin
    FBgCache.Drop;
    FBgKey := key;
  end;
  { At the device scale of the canvas it is copied to the cache holds S times the pixels; a
    change of S is a change of size and renders again (TTyPaintCache.NeedsRender, #83). }
  sc := TyCanvasDeviceScale(ACanvas);
  if sc.Scale < 1 then sc.Scale := 1;
  if FBgCache.NeedsRender(AWidth, AHeight, sc) then
  begin
    Inc(FBgRenders);
    bmp := TBGRABitmap.Create(AWidth * sc.Scale, AHeight * sc.Scale, BGRAPixelTransparent);
    try
      themed := PaintBackgroundInto(bmp, sc.Scale);
      if themed and TyBitmapIsOpaque(bmp) then
        bmp.Draw(FBgCache.Canvas, 0, 0, True)
      else
      begin
        FBgCache.Drop;   // nothing to keep: this paint is rendered the way every paint was
        if themed then
          TyDrawRasterBitmap(ACanvas, Rect(0, 0, AWidth, AHeight), bmp, False)
        else
          RenderBackgroundTo(ACanvas, Rect(0, 0, AWidth, AHeight));
        Exit;
      end;
    finally
      bmp.Free;
    end;
  end;
  FBgCache.BlitClipBox(ACanvas);
end;

function TTyForm.ThemedBgColor(out AColor: TTyColor): Boolean;
{ The form's themed TyForm background colour, for a child's parent-bg fill. Resolves from
  the form's own controller when themed (= the LCL Color ApplyChromeTheme set), else from
  TyDefaultController (the built-in theme) — so it is correct in the DESIGNER too, where
  ApplyChromeTheme has not run and the raw LCL Color is the dark default. }
var
  ctrl: TTyCustomStyleController;
  bg: TTyStyleSet;
begin
  Result := False;
  ctrl := ThemeController;
  if ctrl = nil then ctrl := TyDefaultController;
  bg := ResolveChromeStyle(ctrl);
  if (tpBackground in bg.Present) and (bg.Background.Kind = tfkSolid) then
  begin
    AColor := bg.Background.Color;
    Result := True;
  end;
end;

procedure TTyForm.ApplyChromeTheme(AController: TTyCustomStyleController);
var
  ChangedController: Boolean;

  { Theme-switch glass-backdrop ordering: the form (parent) paints first and rebuilds the photo/
    glass backdrop that windowed children SAMPLE for their own glass corners; force the children
    to repaint too so they re-sample the FRESH backdrop. Without this, on a switch INTO an image
    theme the children repaint against the old/empty backdrop and the image only appears after a
    later full repaint (e.g. minimize/restore). }
  procedure InvalidateKids(AParent: TWinControl);
  var i: Integer;
  begin
    for i := 0 to AParent.ControlCount - 1 do
    begin
      AParent.Controls[i].Invalidate;
      if AParent.Controls[i] is TWinControl then
        InvalidateKids(TWinControl(AParent.Controls[i]));
    end;
  end;

begin
  if AController = nil then Exit;
  ChangedController := FController <> AController;
  if ChangedController then BindController(AController);
  FGlassBlurLogical := AController.Model.MaxGlassBlur;  // theme-wide glass radius
  FGlassKey := '';             // force a backdrop rebuild for the new theme
  SetChromeControllers(AController);
  TyUpdateChildControllers(Self);
  // the bar's height and colour, the form's colour (shared with an embedded form, #314)
  ThemeChromeColors(AController);
  UpdateThemeListener;   // #314: an embedded form listens to the controller it now has
  // arm/disarm the OS-follow poll to match the controller's Follow policy. Never at design
  // time (this can now run in the IDE designer, via the Controller property / Loaded) — a
  // polling timer has no place on the design surface; ApplyWindowEffects self-guards already.
  if not (csDesigning in ComponentState) then
    UpdateFollowWatch;
  ApplyWindowEffects;  // re-apply corners + shadow (theme may have changed border-radius/window-shadow)
  SyncTitleBars;
  ApplyResizeStrategy; // refresh the NC subclass's edge-band fill colour to the new theme background
                       // (Win32 borderless-WS_THICKFRAME stripe fix); self-guards csDesigning/no-handle
  // Build the photo/glass snapshot NOW (offscreen, no paint needed) so it is ready BEFORE the
  // children repaint + re-sample it. A WS_CLIPCHILDREN form whose client is fully tiled by
  // windowed children gets an EMPTY update region from Invalidate -> no WM_PAINT -> Paint never
  // runs -> without this the backdrop would only build on a later full repaint (min/restore).
  RebuildBackdrop;
  Invalidate;
  InvalidateKids(Self);   // children re-sample the freshly-rebuilt glass/photo backdrop
  if ChangedController then ControllerChanged;
end;

procedure TTyForm.BindController(AValue: TTyCustomStyleController);
begin
  { An embedded form can still be listening to its previous controller until
    UpdateThemeListener moves its subscription. }
  if (FController <> nil) and (FController <> FThemeListener) then
    FController.RemoveFreeNotification(Self);
  FController := AValue;
  if AValue <> nil then AValue.FreeNotification(Self);
end;

procedure TTyForm.SetChromeControllers(AValue: TTyCustomStyleController);
begin
  { These explicit assignments are part of ApplyChromeTheme's existing
    contract. Clearing the form controller must release them as well. }
  if FSurface <> nil then FSurface.Controller := AValue;
  if FTitleBar <> nil then
  begin
    FTitleBar.Controller := AValue;
    FTitleBar.MinButton.Controller := AValue;
    FTitleBar.MaxButton.Controller := AValue;
    FTitleBar.CloseButton.Controller := AValue;
  end;
end;

procedure TTyForm.SetController(AValue: TTyCustomStyleController);
begin
  if FController = AValue then Exit;
  BindController(AValue);
  // During streaming the title bar / sub-components may not be assigned yet; Loaded re-applies
  // once the whole .lfm is in. ApplyChromeTheme re-sets FController (harmless) + themes everything.
  if csLoading in ComponentState then Exit;
  if AValue <> nil then
    ApplyChromeTheme(AValue)
  else
  begin
    SetChromeControllers(nil);
    TyUpdateChildControllers(Self);
    if not (csDesigning in ComponentState) then UpdateFollowWatch;   // disarm any follow timer
    UpdateThemeListener;   // #314: an embedded form goes back to the default controller
    KeepEmbeddedThemed(True);   // ... and to its colours
    Invalidate;
  end;
  ControllerChanged;
end;

procedure TTyForm.ControllerChanged;
begin
end;

procedure TTyForm.SetStyleOverride(const AValue: string);
begin
  if FStyleOverride = AValue then Exit;
  FStyleOverride := AValue;
  FOvrCacheValid := False;   // force a re-parse on the next resolve
  // Streaming: record only; Loaded runs ApplyChromeTheme/ApplyWindowEffects once the .lfm is in.
  if csLoading in ComponentState then Exit;
  // Design surface: preview via repaint only (children's parent-bg resolves through
  // ThemedBgColor -> ResolveChromeStyle); never poke DWM / the NC strategy in the IDE.
  if csDesigning in ComponentState then
  begin
    Invalidate;
    Exit;
  end;
  // Runtime: re-apply the WHOLE chrome so the override lands immediately — background + LCL
  // Color + backdrop + title-bar colour + OS corner/shadow (the forum use case is flipping
  // window-shadow / border-radius live). Without a controller there is no themed background to
  // rebuild, but the OS effects still resolve via the built-in default controller.
  if FController <> nil then
    ApplyChromeTheme(FController)
  else
  begin
    ApplyWindowEffects;
    ApplyResizeStrategy;   // window-shadow / window-frame change the NC frame model too (#313)
    Invalidate;
  end;
end;

function TTyForm.ResolveChromeStyle(ACtrl: TTyCustomStyleController): TTyStyleSet;
begin
  Result := ACtrl.Model.ResolveStyle('TyForm', '', []);
  // A9 layer 2 — the SAME layering as TTyCustomControl.CurrentStyle: overlay the per-instance
  // override LAST, re-parsing only when stale (text changed, or the theme version bumped so a
  // var(--x) re-binds). One parser (TTyStyleModel.ResolveOverride), one merge (TyMergeStyleSet);
  // the form forks nothing.
  if FStyleOverride <> '' then
  begin
    if (not FOvrCacheValid) or (FOvrCacheText <> FStyleOverride)
       or (FOvrCacheModel <> TObject(ACtrl.Model))
       or (FOvrCacheVer <> ACtrl.Model.ThemeVersion) then
    begin
      FOvrCache := ACtrl.Model.ResolveOverride(FStyleOverride);
      FOvrCacheText := FStyleOverride;
      FOvrCacheModel := TObject(ACtrl.Model);
      FOvrCacheVer := ACtrl.Model.ThemeVersion;
      FOvrCacheValid := True;
    end;
    TyMergeStyleSet(Result, FOvrCache);
  end;
end;

function TTyForm.CurrentStyle: TTyStyleSet;
begin
  if FController <> nil then
    Result := ResolveChromeStyle(FController)
  else
    Result := ResolveChromeStyle(TyDefaultController);
end;

procedure TTyForm.ApplyWindowEffects;
var maximized: Boolean; ctrl: TTyCustomStyleController;
begin
  if TyFormIsDesigning(Self) then Exit;   // never poke DWM/Cocoa on the IDE design surface
  if not HandleAllocated then Exit;
  { #314: no corners, shadow or appearance for an embedded form: DWM attributes are for top-level
    windows (they fail on a child), and on macOS the window is the host's. }
  if IsEmbedded then Exit;
  // Default-on must work even when ApplyChromeTheme was never called: fall back to the
  // always-available built-in controller (mirrors ThemedBgColor). TyResolveWindowEffect
  // supplies the radius/shadow defaults regardless of which controller resolves the style.
  if FController <> nil then ctrl := FController else ctrl := TyDefaultController;
  // The chrome engine fakes maximize via BoundsRect, so read ITS flag (not WindowState).
  maximized := (FEngine <> nil) and FEngine.Maximized;
  TyApplyWindowEffects(Self,
    KeyedWindowEffect(TyResolveWindowEffect(ResolveChromeStyle(ctrl), maximized)));
end;

procedure TTyForm.DoAutoAdjustLayout(const AMode: TLayoutAdjustmentPolicy;
  const AXProportion, AYProportion: Double);
var
  ppi: Integer;
begin
  inherited DoAutoAdjustLayout(AMode, AXProportion, AYProportion);
  if TyFormIsDesigning(Self) then Exit;
  if (FTitleBar = nil) or (FEngine = nil) then Exit;
  if AMode <> lapAutoAdjustForDPI then Exit;
  { LCL has just multiplied every alTop child's bounds by the DPI ratio, this bar included.
    Derive the height back from (pinned logical height or theme metric, current PPI) -- see the
    declaration for why the engine's own correction is not enough on its own. }
  { Font.PixelsPerInch, NOT Monitor's: LCL has just finished its own pass and has already
    updated the font PPI (ScaleFontsPPI runs inside AutoAdjustLayout), whereas Monitor still
    answers for wherever the window physically is -- which during a WM_DPICHANGED is not
    reliably the monitor being scaled TO. Font.PixelsPerInch is what every other control in
    this library treats as the live PPI, for the same reason. }
  ppi := Font.PixelsPerInch;
  if ppi <= 0 then
  begin
    if Monitor <> nil then ppi := Monitor.PixelsPerInch else ppi := Screen.PixelsPerInch;
  end;
  FTitleBar.Height := TyTitleBarDeviceHeight(Self, FTitleBar, ppi);
  FTitleBar.LayoutButtons;
  FEngine.NoteInstalledPPI(ppi);
  {$IF DEFINED(LCLGtk2) or DEFINED(LCLGtk3) or DEFINED(LCLQt5) or DEFINED(LCLQt6)}
  ApplyResizeEdges;   // #304: the zone is BorderZonePx wide, which follows the PPI
  {$ENDIF}
end;

procedure TTyForm.DoShow;
begin
  { Before inherited: TCustomForm.DoShow reads WindowState (it skips OnShow on a first show
    that is still maximized), and the widgetset reads it the moment this returns. }
  AdoptInitialWindowState;
  inherited DoShow;
  {$IFDEF LCLCOCOA}
  // macOS multi-monitor fix. LCL's (0,0) is the top-left of the virtual-desktop UNION (the top of
  // the TALLEST screen, via NSGlobalScreenBottom), NOT the primary screen's corner. A poDesigned
  // form (the default) is placed at its raw streamed Left/Top with NO visibility clamp — so on a
  // bottom-aligned mixed-height layout (e.g. a portrait screen beside a shorter landscape one) the
  // designed Top can land in the dead zone above the shorter monitor, off-screen. MakeFullyVisible
  // clamps the window back onto its nearest visible monitor's work area; it no-ops if already
  // visible, so single-monitor / normal setups are unaffected. First show only (DoShow can re-fire,
  // and we must not yank a window the user has since dragged). Cocoa-gated -> Windows/Linux untouched.
  { #314: not for an embedded form -- its Left / Top are its parent's, not the screen's, and the
    clamp would move it inside its page. }
  if not TyFormIsDesigning(Self) and HandleAllocated and (not FDidInitialClamp)
     and not IsEmbedded then
  begin
    FDidInitialClamp := True;
    MakeFullyVisible(nil);
  end;
  {$ENDIF}
  // After the handle exists, apply the per-platform resize strategy so the window honours
  // Resizable from first show. Windows (Phase B): WS_THICKFRAME + the WM_NCCALCSIZE/NCHITTEST
  // subclass. GTK/Qt + Cocoa bodies land in Phase C; the call site is wired now.
  if not TyFormIsDesigning(Self) and HandleAllocated then
    ApplyResizeStrategy;
  ApplyWindowEffects;
end;

procedure TTyForm.AdoptInitialWindowState;
begin
  { Design time keeps the streamed value: the Object Inspector shows it, the .lfm saves it,
    and the design surface must not be maximized. }
  if TyFormIsDesigning(Self) then Exit;
  { #314. An embedded form shows as it is placed: a streamed wsMaximized (or wsMinimized) is
    dropped, or the widgetset would maximize the child over its parent's client. Before the
    inherited DoShow, so that OnShow is not held back as for a first show that is maximized. }
  if IsEmbedded then
  begin
    if inherited WindowState <> wsNormal then inherited WindowState := wsNormal;
    Exit;
  end;
  if WindowState <> wsMaximized then Exit;
  if FEngine = nil then Exit;
  if ftrNativeZoom in TyFrameTraits then
  begin
    { macOS zooms a titled window itself. Leave wsMaximized for the widgetset's ShowHide, which
      runs right after DoShow (customform.inc:585): by then the ApplyResizeStrategy at the end
      of DoShow has made the window titled and resizable, so its zoom (cocoawinapi.inc,
      SW_MAXIMIZE) is the system's real one, heard back through Resizing like any other. A
      fixed window still cannot maximize. }
    if not FResizable then WindowState := wsNormal;   // any BorderStyle maximizes, as in VCL
    Exit;
  end;
  { WHY THE ENGINE. This is a borderless window, and the maximize the widgetset would do
    (ShowHide -> ShowWindow(SW_SHOWMAXIMIZED); TCustomForm.Show repeats it) is aimed at a
    plain WS_POPUP at this moment -- the thick frame only arrives in ApplyResizeStrategy.
    Windows then fills the whole monitor, taskbar included; GTK/Qt window managers ignore
    the request for an undecorated window altogether; and the chrome learns of it only if an
    OS size report happens to come back. The engine's maximize is the caption button's:
    work-area bounds, a rect to restore to, the restore glyph, square corners.
    WHY THIS ORDER. SetWindowState shows the window at once while Showing is True
    (customform.inc:1813), so the bounds are applied first and the window appears maximized
    rather than flashing at the designed size. And the state must be normal before DoShow
    returns: CMShowingChanged runs inherited -- the widgetset's ShowHide, which reads it --
    right after (customform.inc:585).
    A fixed (Resizable=False) window cannot maximize, the same answer the caption button and
    the double-click give; it is only put back to normal. An already-maximized engine (DoShow
    re-fires on every show) is left alone so the saved rect survives. }
  { Any BorderStyle: VCL's SetWindowState maximizes whatever the border (review of #486). }
  if FResizable and not FEngine.Maximized then
    FEngine.MaximizeToWorkArea;
  inherited WindowState := wsNormal;   // not ours: that would undo the engine's maximize (#193)
end;
