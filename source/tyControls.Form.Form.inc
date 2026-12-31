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
  FColorThemed := True;   // ThemedColor's declared default
  FChromeBarColor := clNone;
  { Registered with the controller it resolves from from the start, top-level or not (#568): a
    Controller streamed in later moves the registration (SetController). }
  RebindController;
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
  { Shut down after tyControls.Controller's finalization (a form without an owner, freed in a
    later finalization): the controller it is bound to may be the freed default one, and asking
    for the default one again would make a new one nobody frees. Let go, touch nothing. }
  if TyDefaultControllerFinalized then
    FStyleSource := nil
  else
    TyUpdateChildControllers(Self);
  {$IFDEF LCLCocoa}
  if FMenuBar <> nil then FMenuBar.RemoveHandlerOnMenuChange(@CocoaMenuBarChanged);
  FreeAndNil(FCocoaAppMenu);   // Form.Menu lets go of it by its free notification
  {$ENDIF}
  // FSurface is owned by the form (streamed) — the inherited destructor frees it; just drop our ref.
  FSurface := nil;
  TyReleaseController(Self, FStyleSource);   // off the controller it is registered with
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
  {$IFDEF LCLCocoa}
  EnsureCocoaAppMenu;
  {$ENDIF}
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
  EnsureCocoaAppMenu;
end;

{ #589. The application menu (Hide, Quit, Cmd+Q) is LCL-Cocoa's to add, and it adds it only to
  a menu that comes from a TMainMenu: for a form without one it installs an empty menu, and the
  program is left with the Apple menu alone. So the main form, when nothing has given it a
  menu, gets an empty one. LCL uses the main form's menu for windows that have none, so one
  form is enough. Any menu set later, by the program or by MenuBar, takes its place, and when
  that one is freed the empty one is back (Notification).
  With no main form yet, any form on show gets one: it may be the main form, which
  Application.CreateForm knows only once its constructor is through (Visible = True in the
  .lfm, a Show in OnCreate), or a splash or login window ahead of it. Nothing is done before
  the window exists: until then the .lfm may still bring a menu. }
procedure TTyForm.EnsureCocoaAppMenu;
begin
  if (Menu <> nil) or not HandleAllocated or IsEmbedded
     or ((Application.MainForm <> nil) and (Application.MainForm <> Self))
     or TyFormIsDesigning(Self) or (csDestroying in ComponentState) then Exit;
  if FCocoaAppMenu = nil then FCocoaAppMenu := TMainMenu.Create(nil);
  Menu := FCocoaAppMenu;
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

type
  TTyParentBgAccess = class(TControl);

{ #562. The LCL turns ParentBackground off in TControl.SetColor -- also when a ParentColor
  control is only copying its parent's colour. A colour the theme gives the form is not one the
  form paints (it paints its style), so a TGroupBox, a TPanel or a check box that showed its
  parent's background must keep doing so, nested in ParentColor containers too: the controls
  that have it before such a colour reaches them are given it back after (through the virtual
  setter, so a TGroupBox / TPanel updates csOpaque), and nothing new is written to the form
  file. TyParentBgControls lists them: AControl's own children, and their children while the
  colour goes on down (ParentColor). }
procedure TyAddParentBgControls(AControl: TWinControl; AList: TFPList);
var
  i: Integer;
  c: TControl;
begin
  for i := 0 to AControl.ControlCount - 1 do
  begin
    c := AControl.Controls[i];
    if csParentBackground in c.ControlStyle then AList.Add(c);
    if (c is TWinControl) and TTyParentBgAccess(c).ParentColor then
      TyAddParentBgControls(TWinControl(c), AList);
  end;
end;

function TyParentBgControls(AControl: TWinControl): TFPList;
begin
  Result := TFPList.Create;
  TyAddParentBgControls(AControl, Result);
end;

procedure TyGiveParentBgBack(AList: TFPList);
var
  i: Integer;
begin
  try
    for i := 0 to AList.Count - 1 do
      if not (csParentBackground in TControl(AList[i]).ControlStyle) then
        TTyParentBgAccess(AList[i]).ParentBackground := True;
  finally
    AList.Free;
  end;
end;

{ #562. The form's Loaded runs before its controls' own Loaded, and TControl.Loaded copies the
  parent's colour into a ParentColor control -- after the form was themed, that copy turns
  ParentBackground off. So the copy is made here, parents first, with ParentBackground given
  straight back: the controls' own Loaded then copies the colour they already have and changes
  nothing. }
procedure TyCopyColorKeepingParentBg(AControl: TWinControl);
var
  i: Integer;
  c: TControl;
  pb: Boolean;
begin
  for i := 0 to AControl.ControlCount - 1 do
  begin
    c := AControl.Controls[i];
    if not TTyParentBgAccess(c).ParentColor then Continue;
    if (csLoading in c.ComponentState) and (c.Color <> AControl.Color) then
    begin
      pb := csParentBackground in c.ControlStyle;
      TTyParentBgAccess(c).Color := AControl.Color;
      TTyParentBgAccess(c).ParentColor := True;
      if pb and not (csParentBackground in c.ControlStyle) then
        TTyParentBgAccess(c).ParentBackground := True;
    end;
    if c is TWinControl then TyCopyColorKeepingParentBg(TWinControl(c));
  end;
end;

procedure TTyForm.Loaded;
begin
  { Exactly one chrome application for a streamed form, whatever it streams (Controller,
    StyleOverride, StyleClass, a title bar): the Invalidates of the steps below re-apply
    nothing, ApplyTheme at the end does it once. }
  FThemeHold := True;
  try
    { TControl.Loaded copies the parent's colour into a ParentColor form (#564: not a colour the
      application set -- SetColor) }
    FCopyingParentColor := True;
    try
      inherited Loaded;
    finally
      FCopyingParentColor := False;
    end;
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
    // A Controller streamed from the .lfm: SetController only bound it during csLoading. The
    // title bar and every sub-component are assigned now: they get it, as ApplyChromeTheme
    // gives it to them.
    if FController <> nil then
    begin
      SetChromeControllers(FController);
      TyUpdateChildControllers(Self);
    end;
  finally
    FThemeHold := False;
  end;
  RebindController;
  { #564: the pair as read. ThemedColor = False with Color = clDefault is no colour of its own:
    an inherited form whose colour equalled its ancestor's (the themed one) gets only the flag
    written, the writer skipping a Color equal to the ancestor's -- it is themed, which is the
    colour that was picked. Otherwise a streamed colour of the application's. Code may still set
    ThemedColor := False with Color = clDefault at run time: only the read pair is repaired. }
  if not FColorThemed and (Color = clDefault) then
    FColorThemed := True
  else if not FColorThemed then
    FOwnColor := Color;
  ApplyTheme(True);     // colours, window effects, backdrop...; a form without a Controller too (#563)
  { #562: the themed colour reaches the controls still being read without costing them their
    ParentBackground (one the application set keeps the plain LCL behaviour) }
  if ColorIsThemed or (FEmbeddedChrome and (Color <> clDefault) and (Color = FThemedColor)) then
    TyCopyColorKeepingParentBg(Self);
  SyncCaptionButtons;   // streamed BorderIcons + bar: sync after all components loaded
end;

procedure TTyForm.InsertControl(AControl: TControl; Index: Integer);
var
  keep: TFPList;
begin
  { #562: the themed colour copied into a ParentColor control put on the form (and on down into
    its own ParentColor children) does not cost them their ParentBackground }
  keep := nil;
  if (AControl <> nil)
     and (ColorIsThemed or (FEmbeddedChrome and (Color <> clDefault) and (Color = FThemedColor))) then
  begin
    keep := TFPList.Create;
    if csParentBackground in AControl.ControlStyle then keep.Add(AControl);
    if (AControl is TWinControl) and TTyParentBgAccess(AControl).ParentColor then
      TyAddParentBgControls(TWinControl(AControl), keep);
  end;
  inherited InsertControl(AControl, Index);
  if keep <> nil then TyGiveParentBgBack(keep);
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
  sets Follow:=tfManual) disarms it and an Auto/System button (tfFollowSystem) re-arms it.
  #568: the controller the form is themed by (ActiveController), so a form without a Controller
  of its own follows the default controller's policy too -- a top-level one: an embedded form
  without one is themed through its host, whose poll serves it. Never in the designer. }
var
  ctrl: TTyCustomStyleController;
begin
  ctrl := nil;
  if not TyFormIsDesigning(Self) then
  begin
    if FController <> nil then
      ctrl := FController
    else if not IsEmbedded then
      ctrl := ActiveController;
  end;
  if (ctrl <> nil) and (ctrl.Follow = tfFollowSystem) then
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

function TTyForm.FollowWatchArmed: Boolean;
begin
  Result := (FFollowTimer <> nil) and FFollowTimer.Enabled;
end;

procedure TTyForm.DoFollowTick(Sender: TObject);
{ One poll tick. PollSystemTheme re-detects the OS scheme/accent and, only when it changed,
  re-applies it to the model + repaints registered controls, returning True. On True we also
  re-apply the form's OWN chrome (its solid Color / image backdrop / glass radius live in
  ApplyChromeTheme, which Changed does not touch). The whole effect is in PollSystemTheme so
  the logic stays headless-testable; this just drives it from the clock. }
begin
  { The change already reached the form as an Invalidate (it is registered with the controller);
    this only makes sure, and is a no-op when it did. }
  if ActiveController.PollSystemTheme then
    ApplyTheme(False);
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
  {$IFDEF LCLCocoa}
  { #589: LCL makes a TMainMenu the form owns its Form.Menu while it has none. The empty one
    does not count. }
  if (Operation = opInsert) and (FCocoaAppMenu <> nil) and (Menu = FCocoaAppMenu)
     and (AComponent is TMainMenu) and (AComponent.Owner = Self) then
    Menu := nil;
  {$ENDIF}
  inherited Notification(AComponent, Operation);
  {$IFDEF LCLCocoa}
  if (Operation = opRemove) and (AComponent is TMainMenu) and (AComponent <> FCocoaAppMenu) then
    EnsureCocoaAppMenu;
  {$ENDIF}
  if (Operation = opRemove) and (AComponent = FStyleSource) then
  begin
    { The controller the form resolves from is going -- its own, or the inherited one: back to
      the one it inherits, or the default one, registered with it and themed by it. }
    if AComponent = FController then FController := nil;
    TyReleaseController(Self, FStyleSource);   // it is going: nothing to unregister from
    { Not while the application shuts down (the default controller is being freed, or already
      is): a rebind would make a new default controller and re-theme a window on its way out. }
    if not (csDestroying in ComponentState) and not TyDefaultControllerFinalized then
      ParentControllerChanged;
  end;
  if (Operation = opInsert) and not (csLoading in ComponentState)
     and (FTitleBar = nil) and (AComponent.Owner = Self)
     and (AComponent is TTyCustomTitleBar) then
    TitleBar := TTyCustomTitleBar(AComponent)    // routes through SetTitleBar
  { #709: in the designer only -- a program that makes a second bar at run time would find its
    shortcuts and, on macOS, its bar taken over. A bar that is pasted, or comes back because its
    deletion is undone, counts. }
  else if (Operation = opInsert) and (csDesigning in ComponentState)
     and not (csLoading in ComponentState) and (FMenuBar = nil) and (AComponent.Owner = Self)
     and (AComponent is TTyCustomMenuBar) then
    MenuBar := TTyCustomMenuBar(AComponent)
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
    {$IFDEF LCLCocoa}
    EnsureCocoaAppMenu;
    {$ENDIF}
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
    FController := nil   // freed while not the one resolved from (cannot normally happen)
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

function TTyForm.ActiveController: TTyCustomStyleController;
begin
  { As TTyFrame.ActiveController: the controller the form is bound to; a dying one is passed
    over for what the parents give; a path through plain LCL containers is checked again (it
    can change without a message to the form). }
  Result := FStyleSource;
  if Result = nil then
  begin
    { not bound yet (the inherited constructor) or no longer (destroying) }
    if (FController <> nil) and not (csDestroying in FController.ComponentState) then
      Result := FController
    else
      Result := TyDefaultController;
  end
  else if csDestroying in Result.ComponentState then
    Result := TyParentController(Self)
  else if FNativeParentPath and not (csDestroying in ComponentState)
          and (TyParentController(Self) <> Result) then
  begin
    ParentControllerChanged;
    Result := FStyleSource;
    if Result = nil then Result := TyDefaultController;
  end;
end;

function TTyForm.RebindController: Boolean;
begin
  Result := TyBindController(Self, FController, FStyleSource, FNativeParentPath);
  if Result then
  begin
    FOvr.Drop;   // #543: another model, possibly with the same ThemeVersion
    FThemeKeyValid := False;
  end;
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
  if csDestroying in ComponentState then Exit;
  if not RebindController then Exit;   // the same controller: nothing to tell anyone
  TyUpdateChildControllers(Self);
  Invalidate;   // the theme key moved: re-themed from the new controller
end;

procedure TTyForm.SyncEmbedding;
var
  emb, hold: Boolean;
begin
  { The designer's form is never embedded; and a form being destroyed is taken off its parent by
    TControl.Destroy with half of itself already gone -- Destroy has let go of the listener. }
  if (csDestroying in ComponentState) or TyFormIsDesigning(Self) then Exit;
  emb := IsEmbedded;
  if emb <> FEmbeddedChrome then
  begin
    { No re-apply while the colours are taken or given back (a Color set below Invalidates):
      the one below, once it is all done. }
    hold := FThemeHold;
    FThemeHold := True;
    try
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
        if FOwnFullScreen then
        begin
          FOwnFullScreen := False;   // #575: back at the bounds from before it, as from a maximize
          BoundsRect := FFullScreenRestore;
        end;
        if FRolledUp then
        begin
          FRolledUp := False;
          Constraints.MinHeight := FSavedMinHeight;
        end;
        FFullScreen := False;
        if inherited WindowState <> wsNormal then inherited WindowState := wsNormal;
        FThemedColor := Color;
        if FTitleBar <> nil then FPreEmbedBarColor := FTitleBar.Color else FPreEmbedBarColor := clDefault;
        FThemedBarColor := FPreEmbedBarColor;
      end
      else
      begin
        if FEngine <> nil then
          FEngine.CaptureInstalledPPI;   // a window again: the monitor's PPI is the authority again
        { Its colour as a window (#564): the application's (FOwnColor) when ThemedColor is False
          -- set before it was embedded or while it was -- else the theme's, which the re-apply
          below gives. The bar's: the one it had before it was embedded, unless something else
          set it meanwhile. }
        if not FColorThemed then
        begin
          FSettingOwnColor := True;
          try
            Color := FOwnColor;
          finally
            FSettingOwnColor := False;
          end;
        end;
        if (FTitleBar <> nil) and (FTitleBar.Color = FThemedBarColor) then
          FTitleBar.Color := FPreEmbedBarColor;
      end;
      SyncCaptionButtons;              // embedded: close only; a window: what BorderIcons offers
      if FTitleBar <> nil then FTitleBar.SyncSystemButtons;
      { Bound to what it inherits now (the host's controller, or the default one again), then
        re-themed once from it. }
      if RebindController then TyUpdateChildControllers(Self);
    finally
      FThemeHold := hold;
    end;
    if not (csLoading in ComponentState) then ApplyTheme(True);
    { A window again: its frame, zone and effects come from the show of its new window (DoShow),
      straight away for a visible form taken out of its parent, at the next Show for a hidden
      one -- the way a form created top-level gets them. }
  end;
  if emb and HandleAllocated then
    ApplyResizeStrategy;   // the embedded branch: no frame, no subclass, no zone (idempotent)
end;

procedure TTyForm.UpdateShowing;
begin
  TyPrepareModalWindow(Self);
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

function TTyForm.ColorIsThemed: Boolean;
begin
  Result := FColorThemed;
end;

procedure TTyForm.SetThemedColor(AValue: Boolean);
begin
  if FColorThemed = AValue then Exit;
  FColorThemed := AValue;
  if not AValue then FOwnColor := Color;
  { True: the theme's colour at once. False: the colour it has now is the application's.
    While the form is read nothing moves: Loaded themes it once (a streamed Color stays only
    with ThemedColor = False). }
  if AValue and (FEngine <> nil) and ([csLoading, csDestroying] * ComponentState = []) then
    ThemeChromeColors(False);
end;

procedure TTyForm.CMParentColorChanged(var Message: TLMessage);
var
  was: Boolean;
begin
  { TControl.CMParentColorChanged sets Color := Parent.Color while ParentColor is True (an
    embedded form, ParentColor := True, or such a form put on a page): a copy, not the
    application's choice -- ThemedColor stays as it is. On a top-level form there is no parent
    and nothing is copied, as in the LCL. }
  was := FCopyingParentColor;
  FCopyingParentColor := True;
  try
    inherited;
  finally
    FCopyingParentColor := was;
  end;
end;

function TTyForm.ColorIsStored: Boolean;
begin
  { #564: a colour the theme gave is derived, not set: not written to the form file (at design
    time, where ThemeChromeColors gives it too, least of all). }
  Result := inherited ColorIsStored and not ColorIsThemed;
end;

procedure TTyForm.SetColor(Value: TColor);
var
  outside: Boolean;
begin
  { #564: a Color set from outside the form's own theming -- by the application, in the Object
    Inspector -- decides ThemedColor, as setting a control's Color clears its ParentColor: any
    colour is the application's (even one equal to the theme's: decided here, before the LCL's
    SetColor drops an unchanged value), clDefault is the theme's again, now and not at the next
    theme change. Not while the form itself moves its colour (its theming, SyncEmbedding, the
    LCL's ParentColor copy) nor while it is read (Loaded decides). }
  { Told apart by the form's own writes alone (FSettingOwnColor, FCopyingParentColor), not by the
    wider re-apply / hold windows: application events fire inside those too (the title bar's
    OnResize / OnChangeBounds when the theme changes its height), and a Color set there is the
    application's. }
  outside := not FSettingOwnColor and not FCopyingParentColor and (FEngine <> nil)
    and ([csLoading, csDestroying] * ComponentState = []);
  if outside and (Value <> clDefault) then
  begin
    FColorThemed := False;
    { the window's colour, also when it is set while the form is embedded: SyncEmbedding gives
      it back when the form is a window again (#564) }
    FOwnColor := Value;
  end;
  inherited SetColor(Value);
  if outside and (Value = clDefault) then
  begin
    FColorThemed := True;
    ThemeChromeColors(False);   // the colours only: the bar keeps its height
  end;
end;

procedure TTyForm.ThemeChromeColors(AWithBarHeight: Boolean);
var
  ctrl: TTyCustomStyleController;
  bg, tbBg: TTyStyleSet;
  emb, designing: Boolean;
  keep: TFPList;
  c: TColor;
  r: TRect;
begin
  ctrl := ActiveController;
  designing := TyFormIsDesigning(Self);
  { #564. The LCL colours follow the theme while they are not somebody else's: the form's while
    ThemedColor, the bar's while it is clDefault or still the one this gave last
    (FChromeBarColor). One the application set stays, with or without a Controller, and is
    written; the theme's is not (ColorIsStored). At design time too, so a plain LCL control with
    ParentColor previews right. Embedded (#314) the colours are always the host theme's: the
    form is a part of the page then, and SyncEmbedding gives its own colours back when it is a
    window again; ThemedColor does not change by embedding. }
  emb := IsEmbedded;
  bg := CurrentStyle;
  if FTitleBar <> nil then
  begin
    { Density axis: with no explicit TitleHeight, re-derive the bar height from the active
      controller -- classic keeps 32 (byte-identical no-op), modern grows to --titlebar-height.
      DPI-scaled the same way EffectiveButtonWidthPx scales its metric (MulDiv by
      Font.PixelsPerInch), so it agrees with the HandleChangeBounds cross-monitor rescale instead
      of clobbering it. #565: in the designer too, for the primary top bar, whose derived height
      is not written to the .lfm (TTyCustomTitleBar.IsHeightStored) -- the designer shows the
      height run time gives it. A bar aligned otherwise keeps its streamed height there. This is
      not a pin (FSettingBarHeight). Not for a change of the states (AWithBarHeight False): a
      height the application set in code stays. }
    if AWithBarHeight and (not FTitleHeightExplicit)
       and (not designing or FTitleBar.HeightIsTheForms) then
    begin
      FSettingBarHeight := True;
      try
        FTitleBar.Height := MulDiv(TyTitleBarHeightFor(ctrl), FTitleBar.Font.PixelsPerInch, 96);
      finally
        FSettingBarHeight := False;
      end;
    end;
    { Theme the title bar's OWN LCL Color, not just the form's. A windowed control hosted on
      the bar (a theme switcher, a light/dark toggle, a ghost button in its transparent state)
      erases its unpainted background to its PARENT's LCL Color -- if that stays the default
      clBtnFace the child shows a jarring OS-grey strip on top of the themed bar. Match it to the
      resolved title-bar surface (fall back to the form surface) so those areas read as themed. }
    tbBg := ctrl.Model.ResolveStyle('TyTitleBar', '', []);
    if not ((tpBackground in tbBg.Present) and (tbBg.Background.Kind = tfkSolid)) then
      // TyForm fallback: the form's OWN style -- StyleOverride included, so an overridden
      // window background carries into the bar's erase colour too.
      tbBg := bg;
    { At design time too: TTyTitleBar does not publish Color, and the bar does not store the
      colour given here where a descendant does (TTyCustomTitleBar.ColorIsStored). }
    if (tpBackground in tbBg.Present) and (tbBg.Background.Kind = tfkSolid) then
    begin
      c := TyColorToLCL(tbBg.Background.Color);
      if emb or (FTitleBar.Color = clDefault) or (FTitleBar.Color = FChromeBarColor) then
      begin
        FTitleBar.Color := c;
        FTitleBar.FChromeColor := c;
        if not emb then FChromeBarColor := c;
      end;
    end;
  end;
  { The form's: a solid background, the colour; a gradient, the colour at the centre of the
    client, as a TTyFrame takes it (TyFillCentreColor). A picture (image, nine-slice) has no
    colour of its own -- the parser leaves the fill's Color 0 there -- so it themes no Color, as
    before 4.0: handed back, as for no background at all. }
  if (tpBackground in bg.Present)
     and (bg.Background.Kind in [tfkSolid, tfkLinearGradient]) then
  begin
    r := Rect(0, 0, ClientWidth, ClientHeight);
    if (r.Right <= 0) or (r.Bottom <= 0) then r := Rect(0, 0, Width, Height);
    c := TyColorToLCL(TyFillCentreColor(bg.Background, r));
  end
  else
    c := clDefault;   // no background, or a picture: the theme gives no colour -- handed back
  { Only while the colour is the theme's (ThemedColor); one the application set stays. Embedded
    (#314) always the host's: SyncEmbedding gives the window's back when it is one again. }
  if (emb or FColorThemed) and (Color <> c) then
  begin
    keep := TyParentBgControls(Self);   // #562: they keep showing the form's background
    FSettingOwnColor := True;           // not a colour set from outside (CMColorChanged)
    try
      Color := c;
    finally
      FSettingOwnColor := False;
    end;
    TyGiveParentBgBack(keep);
  end;
  { #564. Font.Color is not touched: every native edit-type child (TEdit, TMemo, TComboBox...)
    inherits it through ParentFont while its background stays the system's clWindow, so a dark
    theme's light ink would be unreadable there. The theme's `color` on TyForm is not consumed
    by the form; plain LCL controls are themed, font and background together, by TTyNativeStyler. }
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
  // a fixed window can't maximize; the engine asks CanMaximize. It leaves a full screen (#575).
  if not FResizable and not FOwnFullScreen then Exit;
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
  { #575: the corners follow a window the application sized to its whole monitor -- applied only
    when the answer changes, not on every move. }
  { #575: and a window in its own full screen that no longer has the full screen's bounds is
    refitted (QueueRefit) -- its corners are square whatever it covers. }
  if HandleAllocated and not FSwitchingState then
  begin
    if FOwnFullScreen then
      QueueRefit
    else if CoversMonitorNow <> FCoversMonitor then
      ApplyWindowEffects;
  end;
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
    { #575: the form's own full screen is a plain SetBounds too -- and a minimized one comes back
      as it, the system restoring the window to the rect it had. Going in or out, the reports say
      nothing yet: the switch says the new state once it is done. }
    if (State = wsNormal) and FOwnFullScreen then
      reportedState := wsFullScreen;
    if not FSwitchingState then
    begin
      inherited Resizing(reportedState);
      {$IFDEF LCLWin32}
      // OnWindowStateChange can synchronously restore the window. Keep the newer state.
      if wasShowing and (inherited WindowState <> reportedState) then Exit;
      {$ENDIF}
    end;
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
  { #575: a full screen back from minimized may have to fit a monitor that changed meanwhile. }
  if FOwnFullScreen and (State = wsNormal) then QueueRefit;
  { The system's full screen gives its own title bar its own look back (TyApplyWindowFrame).
    The widgetset reports going in and coming out here and nowhere else. }
  if not FOwnFullScreen and ((State = wsFullScreen) <> FFullScreen) then   // #575: ours is not reported
  begin
    FFullScreen := State = wsFullScreen;
    ApplyWindowFrame;
    {$IF DEFINED(LCLGtk2) or DEFINED(LCLGtk3) or DEFINED(LCLQt5) or DEFINED(LCLQt6)}
    ApplyResizeEdges;   // #304: no resize zone in full screen
    {$ENDIF}
  end;
end;

procedure TTyForm.AllAutoSized;
begin
  inherited AllAutoSized;
  if not (csDesigning in ComponentState) then TyMoveChildrenTogether(Self);
end;

procedure TTyForm.DestroyWnd;
begin
  {$IF DEFINED(LCLGtk2) or DEFINED(LCLGtk3) or DEFINED(LCLQt5) or DEFINED(LCLQt6)}
  { Off the window while it is still there: the widgetset's hooks are on its widgets. }
  if HandleAllocated and not (csDesigning in ComponentState) then
    TySetResizeEdges(Self, 0, nil);
  FClientInset := 0;
  FEdgeGutter := False;   // #314: the next window answers for itself (ApplyResizeEdges)
  if FEngine <> nil then FEngine.EdgesByWidgetset := False;
  {$ENDIF}
  inherited DestroyWnd;
  { #567: an inactive window is gone with its window }
  if FWindowInactive then
  begin
    FWindowInactive := False;
    WindowActiveChanged;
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
  if FOwnFullScreen then Exit;   // #575: a full screen is not rolled up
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
  if AValue <= 0 then
  begin
    { #565: 0 (or less) un-pins: the height follows the theme again and is not stored. }
    FTitleHeightExplicit := False;
    FTitleHeightLogical := 0;
    if (FTitleBar <> nil) and ([csLoading, csDestroying] * ComponentState = [])
       and (not TyFormIsDesigning(Self) or FTitleBar.HeightIsTheForms) then
    begin
      FSettingBarHeight := True;
      try
        FTitleBar.Height := MulDiv(TyTitleBarHeightFor(ActiveController),
          FTitleBar.Font.PixelsPerInch, 96);
      finally
        FSettingBarHeight := False;
      end;
    end;
    Exit;
  end;
  FTitleHeightExplicit := True;   // an explicit set (code/.lfm) pins the height, overriding the density metric
  { a6256. Remember the pin in LOGICAL px so a later monitor crossing can DERIVE the device
    height from it (see TyTitleBarDeviceHeight) instead of multiplying the running value.
    At 96 PPI -- the designer, the .lfm, and every single-monitor 100% run -- this is the
    identity, so nothing about the existing behaviour moves. }
  ppi := 96;
  if FTitleBar <> nil then ppi := FTitleBar.Font.PixelsPerInch;
  if ppi <= 0 then ppi := 96;
  FTitleHeightLogical := MulDiv(AValue, 96, ppi);
  if (FTitleBar <> nil) and (FTitleBar.Height <> AValue) then
  begin
    FSettingBarHeight := True;   // #565: already the pin
    try
      FTitleBar.Height := AValue;
    finally
      FSettingBarHeight := False;
    end;
  end;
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
  Result := FResizable and not (FBorderStyleTy in [bsSingle, bsDialog, bsToolWindow])
    and not FOwnFullScreen;   // #575: no edges in full screen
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
var
  hold: Boolean;
  {$IFDEF LCLWin32}
  switchHold: Boolean;
  {$ENDIF}
begin
  { #314: an embedded form is not a window -- Windows maximized it over its parent's client and
    minimized it into an MDI-style icon. It stays wsNormal; a value streamed from the .lfm is
    dropped at its show (AdoptInitialWindowState). }
  if (AValue <> wsNormal) and IsEmbedded then Exit;
  {$IFDEF LCLWin32}
  { #575. LCL-Win32 maximizes for wsFullScreen: the form covers its monitor itself. Before the
    window is shown the value is only kept, as for wsMaximized (AdoptInitialWindowState). }
  if not (csDesigning in ComponentState) then
  begin
    if FSwitchingState then
    begin
      { Asked while a switch is under way (a control's OnResize on the way): done once the switch
        has said its own state (ApplyPendingState), not in the middle of it. }
      FPendingState := AValue;
      FHasPendingState := True;
      Exit;
    end;
    if FOwnFullScreen then
      case AValue of
        wsFullScreen:
          begin
            // a minimized full screen comes back as the form left it; its report says so
            if HandleAllocated and LCLIntf.IsIconic(Handle) then
            begin
              hold := FInSetWindowState;
              FInSetWindowState := True;
              try
                LCLIntf.ShowWindow(Handle, SW_RESTORE);
              finally
                FInSetWindowState := hold;
              end;
            end;
            Exit;
          end;
        wsNormal, wsMaximized:
          begin
            LeaveOwnFullScreen(AValue);
            Exit;
          end;
      end   // wsMinimized: below, as for any window
    else if (AValue = wsFullScreen) and Showing then
    begin
      EnterOwnFullScreen;
      Exit;
    end;
  end;
  {$ENDIF}
  hold := FInSetWindowState;
  FInSetWindowState := True;
  try
    // Let WM_SIZE report a native restore so LCL fires OnWindowStateChange. Assigning
    // the inherited property would write the new state before the report arrives.
    if (AValue = wsNormal) and (inherited WindowState = wsMaximized) and
       not (csDesigning in ComponentState) and TyToggleNativeMaximize(Self, True) then Exit;
    { #193: the system holds no maximize of the engine's to undo -- asked to show the window
      normal, it finds it normal already and does nothing -- so the engine undoes its own. }
    if (AValue = wsNormal) and EngineOwnsMaximize then
    begin
      {$IFDEF LCLWin32}
      if (inherited WindowState = wsMinimized) and Showing then
      begin
        { a minimized window is the system's to bring back first: as the engine left it,
          maximized. #575: one switch, told once -- the restore's report (wsMaximized) is not
          the state the application asked for. Windows only: LCL's SW_RESTORE does nothing on
          Qt and GTK3 and Cocoa, the setter below brings the window back everywhere. }
        switchHold := BeginStateSwitch;
        try
          LCLIntf.ShowWindow(Handle, SW_RESTORE);
          FEngine.RestoreFromWorkArea;
        finally
          EndStateSwitch(switchHold);
        end;
        if not switchHold then
        begin
          ApplyWindowEffects;
          OwnFullScreenStateChanged(wsNormal);
          ApplyPendingState;
        end;
      end
      else
      {$ENDIF}
      begin
        // a minimized window is the system's to bring back first: as the engine left it, maximized
        if inherited WindowState = wsMinimized then
          inherited WindowState := wsNormal;
        FEngine.RestoreFromWorkArea;
      end;
    end
    else
      inherited WindowState := AValue;
  finally
    FInSetWindowState := hold;
  end;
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
  if FSwitchingState then Exit;   // #575: the switch this maximize is part of says it itself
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
  if Showing and FOwnFullScreen and (inherited WindowState = wsNormal) then
  begin
    { #575, as for the engine's maximize above: a form that had wsFullScreen before its show
      changes without an event; one put in full screen during the show (OnShow) says so. }
    if FFullScreenAdopted then
    begin
      h := OnWindowStateChange;
      OnWindowStateChange := nil;
      try
        inherited Resizing(wsFullScreen);
      finally
        OnWindowStateChange := h;
      end;
    end
    else
      inherited Resizing(wsFullScreen);
  end;
  FFullScreenAdopted := False;
end;

class procedure TTyForm.WSRegisterClass;
begin
  inherited WSRegisterClass;
  TyRegisterFormWidgetset(TTyForm);
end;

procedure TTyForm.CMTyNcEnvironmentChanged(var Message: TLMessage);
begin
  TyForgetWindowFrame(Self);   // the window manager may have dropped it with the composition (#802)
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
    if FOwnFullScreen then capH := 0;   // #575: no caption band for the system to move it by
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
    eff := KeyedWindowEffect(TyResolveWindowEffect(CurrentStyle, False));   // #452
    // The NC subclass reads IsZoomed for native maximize, even before WM_SIZE reaches LCL.
    workAreaMaximized := (FEngine <> nil) and FEngine.Maximized and not FEngine.NativeMaximized;
    frame := TyNcFrameFor(TyOsFrameKind, TyDwmComposition, eff.Shadow, resiz,
      workAreaMaximized, eff.FrameMode);
    TyNcApplyResize(Self, resiz, zone, capH,
      workAreaMaximized,
      CanMaximize and not FRolledUp and not FOwnFullScreen,   // allow native maximize (WS_MAXIMIZEBOX): the button's presence; not Win+Up in full screen (#575)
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
  Result := CurrentStyle.BackgroundUnderTitlebar;
end;

procedure TTyForm.RebuildBackdrop;
var
  bg: TTyStyleSet;
  P: TTyPainter;
  blurDev: Integer;
  newKey: string;
  sc: TTyCanvasScale;
begin
  // Non-image: no photo backdrop -> drop any stale snapshot and bail.
  bg := CurrentStyle;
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
    Inc(FBackdropBuilds);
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
begin
  Result := False;
  { #563: with or without a Controller -- without one, the default theme's (as every Ty control
    on the form is themed), embedded (#314) or not. }
  if ABmp = nil then Exit;
  bg := CurrentStyle;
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
  ctrl: TTyCustomStyleController;
  st: TTyStateSet;
  s: TTyState;
begin
  ctrl := ActiveController;   // what PaintBackgroundInto renders from (CurrentStyle)
  Result := Format('%p|%p|%u|%d|%d|%s|%s|', [Pointer(ctrl), Pointer(ctrl.Model),
    ctrl.Model.ThemeVersion, Font.PixelsPerInch, Integer(Color), FStyleOverride, StyleClasses]);
  { The states the style last differed for, once the re-apply has seen the current ones: a state
    that changes nothing the form shows (no TyForm:disabled / :inactive rule) keeps the rendered
    background (A4). Before that, the current ones. }
  st := CurrentStates;
  if FThemeKeyValid and (st = FThemeKeyStates) then st := FChromeStates;
  for s := Low(TTyState) to High(TTyState) do
    if s in st then Result := Result + IntToStr(Ord(s)) + ',';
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

procedure TTyForm.ExcludeWindowedChildren(ADC: HDC);
var
  i: Integer;
  c: TControl;
  r: TRect;
begin
  for i := 0 to ControlCount - 1 do
  begin
    c := Controls[i];
    if not (c is TWinControl) then Continue;   // graphic: LCL paints it over the background
    { what the designer shows: a control with Visible = False too, unless it opts out }
    if not (c.Visible or ((csDesigning in c.ComponentState)
       and not (csNoDesignVisible in c.ControlStyle))) then Continue;
    r := c.BoundsRect;
    if (r.Right > r.Left) and (r.Bottom > r.Top) then
      LCLIntf.ExcludeClipRect(ADC, r.Left, r.Top, r.Right, r.Bottom);
  end;
end;

{$IFDEF LCLWin32}
function TyWindowFromDC(ADC: HDC): HWND; stdcall; external 'user32' name 'WindowFromDC';
{$ENDIF}

procedure TTyForm.WMPaint(var Msg: TLMPaint);
var
  was: Boolean;
begin
  was := FPaintForChild;
  {$IFDEF LCLWin32}
  { The widgetset hands the form's own paint the DC of the form's BeginPaint in the paint
    struct (the message's DC may be a memory DC of the double buffer); a WM_PRINTCLIENT from a
    child that shows its parent's background (DrawThemeParentBackground) hands the child's DC
    there -- the child's window, or a memory DC of its own double buffer. }
  FPaintForChild := HandleAllocated and (Msg.PaintStruct <> nil)
    and (TyWindowFromDC(Msg.PaintStruct^.hdc) <> Handle);
  {$ELSE}
  FPaintForChild := False;
  {$ENDIF}
  try
    inherited;
  finally
    FPaintForChild := was;
  end;
end;

procedure TTyForm.Paint;
begin
  { #562. THE DESIGN SURFACE paints the themed background too -- what the designer shows is what
    runs. History: in July 2026, on the Lazarus main (5.0) design surface, every control on a
    TTyForm vanished, a plain TButton included, and this full-client BGRA blit was blamed (the
    designer was thought to draw the children into the same DC first); Paint returned here at
    design time from then on (6ec64b492). A read of the LCL 4.4 and 5.0 sources (2026-12-14) found
    no such order -- the form has WS_CLIPCHILDREN in the designer too, and TWinControl.PaintHandler
    calls PaintWindow before it paints the graphic children -- so the cause is not known, and the
    fill is made safe whatever it was: in the form's own paint every windowed child's bounds are
    cut out of the clip before it draws, so it cannot land on one in any paint order. Graphic
    children are painted by the LCL after PaintWindow, over the background, as at run time.
    TyFormDesignBackground := False gives the old behaviour (the plain LCL Color erase) back.
    OnPaint is not fired in the designer (PaintWindow); nothing here touches DWM, the frame or a
    timer. The background comes from the same kept copy as at run time (PaintBackgroundCached). }
  if TyFormIsDesigning(Self) then
  begin
    if not TyFormDesignBackground then Exit;
    { SaveHandleState, not a bare SaveDC: TCanvas keeps its own record of the objects selected
      into the DC in step. A child that asked for its parent's background (FPaintForChild,
      WMPaint) gets it whole: the DC is that child's, cutting the child out would leave it
      nothing but the plain erase. }
    Canvas.SaveHandleState;
    try
      if not FPaintForChild then ExcludeWindowedChildren(Canvas.Handle);
      EnsureBackdrop;
      PaintBackgroundCached(Canvas, ClientWidth, ClientHeight);
    finally
      Canvas.RestoreHandleState;
    end;
    Exit;
  end;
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
  { #568: a theme change reaches the form only as this -- it is registered with the controller
    it resolves from, top-level or embedded, as a TTyFrame is. The key makes it cheap. }
  ApplyTheme(False);
end;

{ Whether two resolved form styles show the same chrome: what ThemeChromeColors, the window
  effects, the frame model, the backdrop and the background paint read. }
function TyChromeFillsEqual(const A, B: TTyFill): Boolean;
var
  i: Integer;
begin
  Result := (A.Kind = B.Kind) and (A.Color = B.Color) and (A.GradFrom = B.GradFrom)
    and (A.GradTo = B.GradTo) and (A.GradAngleDeg = B.GradAngleDeg)
    and (A.ImagePath = B.ImagePath) and EqualRect(A.SliceInsets, B.SliceInsets)
    and (A.SliceRepeat = B.SliceRepeat) and (A.ImageMode = B.ImageMode) and (A.Blur = B.Blur)
    and (A.GlassBlur = B.GlassBlur) and (A.GlassTint = B.GlassTint)
    and (Length(A.GradStops) = Length(B.GradStops));
  if not Result then Exit;
  for i := 0 to High(A.GradStops) do
    if (A.GradStops[i].Color <> B.GradStops[i].Color) or (A.GradStops[i].Pos <> B.GradStops[i].Pos) then
      Exit(False);
end;

function TyChromeStylesEqual(const A, B: TTyStyleSet): Boolean;
const
  cChrome = [tpBackground, tpTextColor, tpBorderColor, tpBorderWidth, tpBorderRadius, tpGlass,
    tpBgUnderTitle, tpWindowShadow, tpWindowFrame];
begin
  Result := (A.Present * cChrome = B.Present * cChrome)
    and TyChromeFillsEqual(A.Background, B.Background)
    and (A.BackgroundUnderTitlebar = B.BackgroundUnderTitlebar)
    and (A.WindowShadow = B.WindowShadow) and (A.WindowFrame = B.WindowFrame)
    and (A.TextColor = B.TextColor) and (A.BorderColor = B.BorderColor)
    and (A.BorderWidth = B.BorderWidth) and (A.BorderRadius = B.BorderRadius)
    and (A.Radius.TL = B.Radius.TL) and (A.Radius.TR = B.Radius.TR)
    and (A.Radius.BR = B.Radius.BR) and (A.Radius.BL = B.Radius.BL);
end;

function TTyForm.ApplyTheme(AForce: Boolean): Boolean;
var
  ctrl: TTyCustomStyleController;
  model: TObject;
  st, old: TTyStateSet;
  emb: Boolean;
begin
  Result := False;
  if FInChromeThemeChanged or FThemeHold or (FEngine = nil)
     or ([csLoading, csDestroying] * ComponentState <> []) or TyDefaultControllerFinalized then Exit;
  ctrl := ActiveController;
  model := ctrl.Model;
  st := CurrentStates;
  { the mode SyncEmbedding last set the chrome up for, not IsEmbedded: between a new Parent and
    SyncEmbedding the colours to give back are not taken yet }
  emb := FEmbeddedChrome;
  { the cheap parts first: pointers, the version, a flag the setters clear }
  if not AForce and FThemeKeyValid and (ctrl = FThemeKeyCtrl) and (model = FThemeKeyModel)
     and (ctrl.Model.ThemeVersion = FThemeKeyVer) and (emb = FThemeKeyEmbedded)
     and (ctrl.Follow = FThemeKeyFollow) then
  begin
    { The theme did not move. The states may have: what they change, no more (A4). }
    if st = FThemeKeyStates then Exit;
    Result := True;
    old := FThemeKeyStates;
    FThemeKeyStates := st;
    FInChromeThemeChanged := True;
    try
      ChromeStateChanged(old);
    finally
      FInChromeThemeChanged := False;
    end;
    Exit;
  end;
  FThemeKeyCtrl := ctrl;
  FThemeKeyModel := model;
  FThemeKeyVer := ctrl.Model.ThemeVersion;
  FThemeKeyStates := st;
  FThemeKeyEmbedded := emb;
  FThemeKeyFollow := ctrl.Follow;
  FThemeKeyValid := True;
  FChromeStates := st;
  Result := True;
  FInChromeThemeChanged := True;
  try
    ChromeThemeChanged;
  finally
    FInChromeThemeChanged := False;
  end;
end;

procedure TTyForm.InvalidateChildren(AParent: TWinControl);
var
  i: Integer;
begin
  for i := 0 to AParent.ControlCount - 1 do
  begin
    AParent.Controls[i].Invalidate;
    if AParent.Controls[i] is TWinControl then
      InvalidateChildren(TWinControl(AParent.Controls[i]));
  end;
end;

procedure TTyForm.ChromeStateChanged(const AOld: TTyStateSet);
var
  was, now: TTyStyleSet;
  bgMoved: Boolean;
begin
  was := StyleFor(AOld);
  now := CurrentStyle;
  { A state the theme has no rule for (a form disabled on a theme without TyForm:disabled, an
    inactive window on one without TyForm:inactive) shows nothing new on the form: no colours, no
    DWM call, no backdrop, no repaint, and the rendered background is kept (FChromeStates). }
  if TyChromeStylesEqual(was, now) then Exit;
  FChromeStates := CurrentStates;
  bgMoved := not TyChromeFillsEqual(was.Background, now.Background)
    or ((tpBackground in was.Present) <> (tpBackground in now.Present));
  ThemeChromeColors(False);   // never the bar height: one set in code stays
  if IsEmbedded then
  begin
    FThemedColor := Color;
    if FTitleBar <> nil then FThemedBarColor := FTitleBar.Color;
  end;
  ApplyWindowEffects;   // border colour, shadow, corners, light/dark may follow the state
  if bgMoved then
  begin
    if not IsEmbedded then ApplyResizeStrategy;   // the frame's edge band takes the background's colour
    FGlassKey := '';
    RebuildBackdrop;
  end;
  Invalidate;   // re-applies nothing from in here (ApplyTheme)
  if bgMoved then
  begin
    InvalidateChildren(Self);   // they take the form's background as theirs
    FChildrenRepainted := True;
  end;
end;

procedure TTyForm.ChromeThemeChanged;
begin
  FGlassBlurLogical := ActiveController.Model.MaxGlassBlur;   // theme-wide glass radius
  FGlassKey := '';             // force a backdrop rebuild for the new theme
  // the bar's height and colour, the form's colour
  ThemeChromeColors(True);
  if IsEmbedded then
  begin
    { #314: what the theme gave an embedded form, given back when it is a window again
      (SyncEmbedding) unless something else set its colours meanwhile }
    FThemedColor := Color;
    if FTitleBar <> nil then FThemedBarColor := FTitleBar.Color;
  end;
  // arm/disarm the OS-follow poll to match the controller's Follow policy. Never at design
  // time -- a polling timer has no place on the design surface; ApplyWindowEffects self-guards.
  if not (csDesigning in ComponentState) then
    UpdateFollowWatch;
  ApplyWindowEffects;  // re-apply corners + shadow (theme may have changed border-radius/window-shadow)
  SyncTitleBars;
  { refresh the NC subclass's edge-band fill colour to the new theme background (Win32
    borderless-WS_THICKFRAME stripe fix); self-guards csDesigning / no handle. An embedded form
    has no frame: SyncEmbedding set it up, and the theme changes nothing there (#314). }
  if not IsEmbedded then ApplyResizeStrategy;
  // Build the photo/glass snapshot NOW (offscreen, no paint needed) so it is ready BEFORE the
  // children repaint + re-sample it. A WS_CLIPCHILDREN form whose client is fully tiled by
  // windowed children gets an EMPTY update region from Invalidate -> no WM_PAINT -> Paint never
  // runs -> without this the backdrop would only build on a later full repaint (min/restore).
  RebuildBackdrop;
  Invalidate;             // re-applies nothing from in here (ApplyTheme)
  { Theme-switch glass-backdrop ordering: the form (parent) paints first and rebuilds the photo/
    glass backdrop that windowed children SAMPLE for their own glass corners; force the children
    to repaint too so they re-sample the FRESH backdrop. Without this, on a switch INTO an image
    theme the children repaint against the old/empty backdrop and the image only appears after a
    later full repaint (e.g. minimize/restore). }
  InvalidateChildren(Self);
end;

function TTyForm.PlainBackground(out AColor: TColor): Boolean;
var
  bg: TTyStyleSet;
begin
  { what PaintBackgroundInto would draw nothing but a rectangle for }
  bg := CurrentStyle;
  Result := (tpBackground in bg.Present) and (bg.Background.Kind = tfkSolid)
    and (TyAlphaOf(bg.Background.Color) = 255)
    and not ((tpBorderColor in bg.Present) and (bg.BorderWidth > 0));
  if Result then AColor := TyColorToLCL(bg.Background.Color) else AColor := clNone;
end;

procedure TTyForm.PaintBackgroundCached(ACanvas: TCanvas; AWidth, AHeight: Integer);
var
  plain, was: TColor;
  wasStyle: TBrushStyle;
  key: string;
  bmp: TBGRABitmap;
  themed: Boolean;
  sc: TTyCanvasScale;
begin
  { #562: the designer too -- it repaints the form at every step of a control dragged over it.
    The key holds everything the look depends on there as well (controller, theme version,
    StyleOverride, StyleClass, Color, PPI, states); a new size or scale renders again
    (NeedsRender), and every Invalidate lets the kept copy go. }
  if (AWidth <= 0) or (AHeight <= 0) then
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
  { #807. One colour, as the forms of most themes have: a picture of the window's size, made
    again at every step of a resize, would show nothing else. }
  if PlainBackground(plain) then
  begin
    { OnPaint draws on the same canvas after this, and finds its brush as it was }
    was := ACanvas.Brush.Color;
    wasStyle := ACanvas.Brush.Style;
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Brush.Color := plain;
    { a canvas that counts device pixels has the client S times as large (#83) }
    sc := TyCanvasDeviceScale(ACanvas);
    if not sc.DeviceUnits or (sc.Scale < 1) then sc.Scale := 1;
    ACanvas.FillRect(0, 0, AWidth * sc.Scale, AHeight * sc.Scale);
    ACanvas.Brush.Color := was;
    ACanvas.Brush.Style := wasStyle;
    Exit;
  end;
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
{ The form's themed background colour, for a child's parent-bg fill: CurrentStyle's when it is
  one colour -- so it is correct in the DESIGNER too, where the raw LCL Color is not themed. }
var
  bg: TTyStyleSet;
begin
  Result := False;
  bg := CurrentStyle;
  if (tpBackground in bg.Present) and (bg.Background.Kind = tfkSolid) then
  begin
    AColor := bg.Background.Color;
    Result := True;
  end;
end;

function TTyForm.OwnBackground(out AFill: TTyFill): Boolean;
var
  st: TTyStyleSet;
begin
  st := CurrentStyle;
  Result := tpBackground in st.Present;
  if Result then
    AFill := st.Background
  else
    AFill := Default(TTyFill);
end;

procedure TTyForm.ApplyChromeTheme(AController: TTyCustomStyleController);
var
  ChangedController: Boolean;
begin
  if AController = nil then Exit;
  ChangedController := FController <> AController;
  if ChangedController then
  begin
    FController := AController;
    AController.FreeNotification(Self);
    RebindController;
  end;
  SetChromeControllers(AController);
  TyUpdateChildControllers(Self);
  { A4: what moved, no more. A controller it did not have yet moved the key (RebindController); a
    form never themed has no key; a change made on the model directly moved the version. The same
    controller after a switch the form has followed by itself (applications call this after every
    switch) re-applies nothing heavy: two backdrop rebuilds per switch on an image theme otherwise.
    The colours and the bar height still are given again, which costs nothing: an application
    that handed a colour back with clDefault and calls this gets the theme's. }
  if not ApplyTheme(False) and FThemeKeyValid and not FInChromeThemeChanged and not FThemeHold
     and ([csLoading, csDestroying] * ComponentState = []) and not TyDefaultControllerFinalized then
  begin
    ThemeChromeColors(True);
    if IsEmbedded then
    begin
      FThemedColor := Color;
      if FTitleBar <> nil then FThemedBarColor := FTitleBar.Color;
    end;
  end;
  if ChangedController then ControllerChanged;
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
  FController := AValue;
  { the notification that clears FController should it go first -- also for the default
    controller, which TyBindController does not ask it of }
  if AValue <> nil then AValue.FreeNotification(Self);
  RebindController;   // registered with it (or, nil, with the inherited / default one) at once
  // During streaming the title bar / sub-components may not be assigned yet; Loaded themes
  // once the whole .lfm is in.
  if csLoading in ComponentState then Exit;
  SetChromeControllers(AValue);
  TyUpdateChildControllers(Self);
  ApplyTheme(True);
  ControllerChanged;
end;

procedure TTyForm.ControllerChanged;
begin
end;

procedure TTyForm.SetStyleOverride(const AValue: string);
begin
  if FStyleOverride = AValue then Exit;
  FStyleOverride := AValue;
  FOvr.Drop;                // parsed again on the next CurrentStyle
  FThemeKeyValid := False;  // the next Invalidate re-applies the whole chrome
  // Streaming: record only; Loaded themes once the .lfm is in.
  if csLoading in ComponentState then Exit;
  { The background, the LCL colours, the backdrop, the title-bar colour, the OS corners and
    shadow and the frame model (window-shadow / window-frame, #313) follow at once -- the forum
    use case is flipping window-shadow / border-radius live. At design time too: each step that
    would touch DWM, the frame or a timer refuses to in the designer. }
  Invalidate;
end;

procedure TTyForm.SetStyleClass(const AValue: string);
begin
  if FStyleClass = AValue then Exit;
  FStyleClass := AValue;
  StyleClassesChanged;
end;

procedure TTyForm.StyleClassesChanged;
begin
  FThemeKeyValid := False;   // the next Invalidate re-applies the whole chrome
  if csLoading in ComponentState then Exit;   // Loaded themes once the .lfm is in
  Invalidate;
end;

function TTyForm.CurrentStyle: TTyStyleSet;
begin
  Result := StyleFor(CurrentStates);
end;

function TTyForm.StyleFor(const AStates: TTyStateSet): TTyStyleSet;
var
  model: TTyStyleModel;
begin
  model := ActiveController.Model;
  Result := model.ResolveStyle(GetStyleTypeKey, StyleClasses, AStates);
  // A9 layer 2 -- the SAME layering as TTyCustomControl.CurrentStyle: the per-instance override
  // LAST, parsed again only when its text, the model or the theme version changed (#571).
  if FStyleOverride <> '' then
    TyMergeStyleSet(Result, FOvr.Resolve(model, FStyleOverride));
end;

function TTyForm.GetStyleTypeKey: string;
begin
  Result := 'TyForm';
end;

function TTyForm.StyleClasses: string;
begin
  Result := FStyleClass;
end;

function TTyForm.CurrentStates: TTyStateSet;
begin
  { disabled first: a disabled window that is also inactive is disabled only, as a control is }
  if not Enabled then Result := [tysDisabled]
  else if WindowInactive then Result := [tysInactive]
  else Result := [];
end;

function TTyForm.WindowInactive: Boolean;
var
  host: TCustomForm;
begin
  Result := False;
  if TyFormIsDesigning(Self) then Exit;
  if IsEmbedded then
  begin
    { no window activation of its own (its window is a child): the top-level form's }
    host := GetParentForm(Self, True);
    if (host <> nil) and (host <> Self) and (host is TTyForm) then
      Result := TTyForm(host).WindowInactive;
  end
  else
    Result := FWindowInactive;
end;

procedure TTyForm.LMActivate(var Message: TLMActivate);
var
  inactive: Boolean;
begin
  inherited;
  { The designer's form is deactivated whenever the Object Inspector takes the focus: never
    inactive there. An embedded form gets no activation of its own. }
  if TyFormIsDesigning(Self) or IsEmbedded then Exit;
  inactive := Message.Active = WA_INACTIVE;
  if inactive = FWindowInactive then Exit;
  FWindowInactive := inactive;
  WindowActiveChanged;
end;

procedure TTyForm.WindowActiveChanged;

  procedure TellEmbedded(AParent: TWinControl);
  var
    i: Integer;
    c: TControl;
  begin
    for i := 0 to AParent.ControlCount - 1 do
    begin
      c := AParent.Controls[i];
      if not (c is TWinControl) or (csDestroying in c.ComponentState) then Continue;
      if c is TTyForm then
        TTyForm(c).WindowActiveChanged   // it tells the ones inside it
      else
        TellEmbedded(TWinControl(c));
    end;
  end;

  { #577: the menu bars in a title bar dim with it. They are windowed children the bar's own
    Invalidate does not reach; nothing else in the bar takes part, so nothing else repaints. }
  procedure InvalidateMenuBars(AParent: TWinControl);
  var
    j: Integer;
    c: TControl;
  begin
    for j := 0 to AParent.ControlCount - 1 do
    begin
      c := AParent.Controls[j];
      if csDestroying in c.ComponentState then Continue;
      if c is TTyCustomMenuBar then
        c.Invalidate
      else if c is TWinControl then
        InvalidateMenuBars(TWinControl(c));
    end;
  end;

var
  i: Integer;
  bar: TTyCustomTitleBar;
begin
  if csDestroying in ComponentState then Exit;
  { The form's own states: a TyForm:inactive rule re-colours it (and repaints every control on
    it); without one this costs a resolve or two and nothing else -- no backdrop, no DWM call,
    no repaint of the form. }
  FChildrenRepainted := False;
  ApplyTheme(False);
  { The bars and their caption buttons, once each (already done when every control was). }
  if not FChildrenRepainted and (FBars <> nil) then
    for i := 0 to FBars.Count - 1 do
    begin
      bar := TTyCustomTitleBar(FBars[i]);
      if csDestroying in bar.ComponentState then Continue;
      bar.Invalidate;
      if bar.MinButton <> nil then bar.MinButton.Invalidate;
      if bar.MaxButton <> nil then bar.MaxButton.Invalidate;
      if bar.CloseButton <> nil then bar.CloseButton.Invalidate;
      InvalidateMenuBars(bar);
    end;
  TellEmbedded(Self);
end;

procedure TTyForm.ApplyWindowEffects;
var maximized: Boolean;
begin
  if TyFormIsDesigning(Self) then Exit;   // never poke DWM/Cocoa on the IDE design surface
  if not HandleAllocated then Exit;
  { #314: no corners, shadow or appearance for an embedded form: DWM attributes are for top-level
    windows (they fail on a child), and on macOS the window is the host's. }
  if IsEmbedded then Exit;
  if FSwitchingState then Exit;   // #575: the switch applies it once, at its end
  // TyResolveWindowEffect supplies the radius/shadow defaults whichever controller resolves
  // the style (CurrentStyle: the default one for a form without a Controller).
  // The chrome engine fakes maximize via BoundsRect, so read ITS flag (not WindowState).
  maximized := (FEngine <> nil) and FEngine.Maximized;
  { #575: a full screen of the form's own, and a normal window the application sized to its whole
    monitor, are square as a maximized one is (both Windows only: elsewhere the system's full
    screen keeps what the system gives it). }
  FCoversMonitor := CoversMonitorNow;
  maximized := maximized or FOwnFullScreen or FCoversMonitor;
  TyApplyWindowEffects(Self,
    KeyedWindowEffect(TyResolveWindowEffect(CurrentStyle, maximized)));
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
  { A form created in code may have had no Invalidate since it was made: it is themed before
    it is first seen (a no-op when nothing moved). }
  ApplyTheme(False);
  {$IFDEF LCLCOCOA}
  EnsureCocoaAppMenu;   // before the window is activated, which is when LCL installs its menu
  {$ENDIF}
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
  {$IFDEF LCLWin32}
  { #575. A wsFullScreen that reaches the show is the form's own full screen, for the reason the
    engine takes a wsMaximized (below): the widgetset would maximize the window. Any Resizable,
    as on the other widgetsets. An own full screen already on (a form shown again) is left as it
    is. Either way the widgetset finds wsNormal; CMShowingChanged says wsFullScreen afterwards. }
  if (inherited WindowState = wsFullScreen) and (FEngine <> nil) then
  begin
    FFullScreenAdopted := True;
    if not FOwnFullScreen then EnterOwnFullScreen;
    inherited WindowState := wsNormal;
    Exit;
  end;
  {$ENDIF}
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

{ #575. HOW. LCL-Win32 has no full screen, so the form puts the window there itself, the way the
  engine maximizes: a plain SetBounds to the monitor's whole rect, with ResizableInForce False
  (FOwnFullScreen) taking the sizing frame, the edge zone, the caption band and the maximize box
  off the window first (ApplyResizeStrategy) -- a borderless popup that covers its monitor is what
  the shell puts the taskbar under. The system's maximize is not used for it: its WM_NCCALCSIZE /
  WM_WINDOWPOSCHANGING handling pins a maximized window to the work area (#326 / #327), and Win+Up,
  Aero Snap and the restore rect would all treat the window as maximized.
  A switch holds back the size reports it causes and the window effect (FSwitchingState); at its
  end the effect is applied once and WindowState says the new state once
  (OwnFullScreenStateChanged), the window already where it goes. }

{ The whole rect of the monitor AForm's window is on (the primary one before it has a window). }
function TyFormMonitorRect(AForm: TCustomForm): TRect;
var wa: TRect;
begin
  TyMonitorRectsAt(AForm.BoundsRect, Result, wa);
end;

procedure TyMonitorRectsAt(const ARect: TRect; out ABounds, AWorkArea: TRect);
var
  i, n, best: Integer;
  area, bestArea: Int64;
  r: TRect;
  mon: TMonitor;
begin
  if TyTestMonitors.Active and (TyTestMonitors.Count > 0) then
  begin
    best := 0;
    bestArea := -1;
    n := TyTestMonitors.Count;
    if n > 2 then n := 2;
    for i := 0 to n - 1 do
      if IntersectRect(r, ARect, TyTestMonitors.Bounds[i]) then
      begin
        area := Int64(r.Right - r.Left) * (r.Bottom - r.Top);
        if area > bestArea then
        begin
          bestArea := area;
          best := i;
        end;
      end;
    ABounds := TyTestMonitors.Bounds[best];
    AWorkArea := TyTestMonitors.WorkArea[best];
    Exit;
  end;
  mon := Screen.MonitorFromRect(ARect, mdNearest);
  if mon = nil then mon := Screen.PrimaryMonitor;
  if mon <> nil then
  begin
    ABounds := mon.BoundsRect;
    AWorkArea := mon.WorkareaRect;
  end
  else
  begin
    ABounds := Screen.WorkAreaRect;
    AWorkArea := ABounds;
  end;
end;

function TTyForm.BeginStateSwitch: Boolean;
begin
  Result := FSwitchingState;
  if not Result then FPreSwitchState := inherited WindowState;
  FSwitchingState := True;
end;

procedure TTyForm.EndStateSwitch(AHold: Boolean);
begin
  FSwitchingState := AHold;
end;

procedure TTyForm.ApplyPendingState;
var s: TWindowState;
begin
  if FSwitchingState or not FHasPendingState then Exit;
  FHasPendingState := False;
  s := FPendingState;
  WindowState := s;
end;

function TTyForm.FullScreenBounds: TRect;
var
  mon: TRect;
  w, h: Integer;
begin
  mon := TyFormMonitorRect(Self);
  w := mon.Right - mon.Left;
  h := mon.Bottom - mon.Top;
  { As the system's maximize holds a constrained window (MaximizedWindowRect): that size, at the
    monitor's corner. }
  with Constraints do
  begin
    if (MaxWidth > 0) and (MaxWidth < w) then w := MaxWidth;
    if (MaxHeight > 0) and (MaxHeight < h) then h := MaxHeight;
    if MinWidth > w then w := MinWidth;
    if MinHeight > h then h := MinHeight;
  end;
  Result := Rect(mon.Left, mon.Top, mon.Left + w, mon.Top + h);
end;

procedure TTyForm.QueueRefit;
var r, target: TRect;
begin
  if not FOwnFullScreen or FSwitchingState or FRefitPosted or not HandleAllocated then Exit;
  {$IFDEF LCLWin32}
  if LCLIntf.IsIconic(Handle) then Exit;   // the restore asks again (Resizing)
  {$ENDIF}
  r := BoundsRect;
  target := FullScreenBounds;
  if EqualRect(r, target) then Exit;
  // the last refit could not get there (LCL held the window to something else): not again
  if EqualRect(r, FRefitBounds) and EqualRect(target, FRefitTarget) then Exit;
  FRefitPosted := True;
  LCLIntf.PostMessage(Handle, CM_TYMONITORCHANGED, 0, 0);
end;

procedure TTyForm.EnterOwnFullScreen;
var hold: Boolean;
begin
  if (FEngine = nil) or FOwnFullScreen or IsEmbedded or TyFormIsDesigning(Self) then Exit;
  hold := BeginStateSwitch;
  try
    {$IFDEF LCLWin32}
    { A minimized window comes back first, as it was (maximized included), as LCL brings back a
      minimized window asked to maximize. }
    if HandleAllocated and LCLIntf.IsIconic(Handle) then
      LCLIntf.ShowWindow(Handle, SW_RESTORE);
    {$ENDIF}
    if FRolledUp then ToggleRollUp;   // the bounds to come back to are the unrolled ones
    FPreFullScreenNative := False;
    if FEngine.Maximized then
    begin
      FPreFullScreenState := wsMaximized;
      if FEngine.NativeMaximized then
      begin
        { The system's maximize holds the normal bounds: it is undone through the system first
          -- a hidden window (a show adopting wsFullScreen) has its placement put back without
          being shown, the system restores only a visible one -- and the bounds read then. }
        FPreFullScreenNative := True;
        {$IFDEF LCLWin32}
        if not TyWin32LeaveZoomHidden(Self) then
        {$ENDIF}
          TyToggleNativeMaximize(Self, True);
        FEngine.SyncNativeMaximized(False);   // the chrome, whether or not a report came
        FFullScreenRestore := BoundsRect;
      end
      else
      begin
        { The engine's: its saved bounds are the normal ones. Ended without a word -- the full
          screen says the state. }
        FFullScreenRestore := FEngine.SavedBounds;
        FEngine.Maximized := False;
      end;
    end
    else
    begin
      FPreFullScreenState := wsNormal;
      FFullScreenRestore := BoundsRect;
    end;
    FFullScreenPPI := Font.PixelsPerInch;
    FOwnFullScreen := True;
    FFullScreen := True;
    ApplyResizeStrategy;   // no frame, zone, caption band or maximize box (ResizableInForce False)
    BoundsRect := FullScreenBounds;
    FRefitBounds := Rect(0, 0, 0, 0);
    if (FTitleBar <> nil) and (FTitleBar.MaxButton <> nil) then
      FTitleBar.MaxButton.Kind := cbkRestore;   // what a maximized window's bar shows
  finally
    EndStateSwitch(hold);
  end;
  if hold then Exit;   // nested: the outer switch says its state and applies the effect
  ApplyWindowEffects;
  OwnFullScreenStateChanged(wsFullScreen);
  ApplyPendingState;
end;

procedure TTyForm.LeaveOwnFullScreen(ATo: TWindowState);
var
  saved: TRect;
  native, hold: Boolean;
begin
  if not FOwnFullScreen then Exit;
  hold := BeginStateSwitch;
  try
    {$IFDEF LCLWin32}
    // a minimized full screen comes back first: its restore is part of this switch (one event)
    if HandleAllocated and LCLIntf.IsIconic(Handle) then
      LCLIntf.ShowWindow(Handle, SW_RESTORE);
    {$ENDIF}
    FOwnFullScreen := False;
    FFullScreen := False;
    ApplyResizeStrategy;   // the frame back first: the bounds below are the visible window's
    if (ATo = wsMaximized) and FResizable then
    begin
      { The kind of maximize the window had: the system's when it was the system's (its restore
        rect, Win+Down and Aero Snap are then the system's again), else the engine's. }
      native := False;
      if FPreFullScreenNative and Showing then
      begin
        BoundsRect := FFullScreenRestore;   // what the system's restore will come back to
        if (FTitleBar <> nil) and (GetCaptureControl = FTitleBar) then
          SetCaptureControl(nil);   // a double-click's press: the system ignores the command under it
        native := TyToggleNativeMaximize(Self);
      end;
      if not native then
      begin
        saved := FFullScreenRestore;
        FEngine.MaximizeToWorkArea;   // the restore glyph, the frame
        FEngine.SavedBounds := saved; // the normal bounds, not the monitor's
      end;
      ATo := wsMaximized;
    end
    else
    begin
      ATo := wsNormal;
      BoundsRect := FFullScreenRestore;
      if (FTitleBar <> nil) and (FTitleBar.MaxButton <> nil) then
        FTitleBar.MaxButton.Kind := cbkMax;
    end;
  finally
    EndStateSwitch(hold);
  end;
  if hold then Exit;
  ApplyWindowEffects;
  OwnFullScreenStateChanged(ATo);
  ApplyPendingState;
end;

procedure TTyForm.OwnFullScreenStateChanged(AState: TWindowState);
begin
  if FShowingUp then Exit;
  if Showing then
    inherited Resizing(AState)
  else
    inherited WindowState := AState;
end;

procedure TTyForm.SetStateSilently(AState: TWindowState);
var h: TNotifyEvent;
begin
  if inherited WindowState = AState then Exit;
  if Showing then
  begin
    h := OnWindowStateChange;
    OnWindowStateChange := nil;
    try
      inherited Resizing(AState);
    finally
      OnWindowStateChange := h;
    end;
  end
  else
    inherited WindowState := AState;   // hidden: the field alone
end;

{ #575. One rule for every way the window can stop covering its monitor while in its own full
  screen -- a move from code, the system moving it to another monitor (Win+Shift+Arrow), the LCL's
  own DPI resize, a display change, one that came while it was minimized: it is refitted to what
  the full screen gives on the monitor it is on now. The corners do not change for it (a full
  screen is square whatever it covers), so no effect is applied. }
procedure TTyForm.RefitOwnFullScreen;
var
  ppi: Integer;
  r, target, nb, nwa, ob, owa, tmp: TRect;
  hold: Boolean;
begin
  FRefitPosted := False;
  if not FOwnFullScreen or FSwitchingState or not HandleAllocated then Exit;
  { The normal bounds follow the PPI as LCL scales a normal window's: the size by the ratio, the
    position kept. }
  ppi := Font.PixelsPerInch;
  if (FFullScreenPPI > 0) and (ppi > 0) and (ppi <> FFullScreenPPI) then
  begin
    r := FFullScreenRestore;
    FFullScreenRestore := Rect(r.Left, r.Top,
      r.Left + MulDiv(r.Right - r.Left, ppi, FFullScreenPPI),
      r.Top + MulDiv(r.Bottom - r.Top, ppi, FFullScreenPPI));
  end;
  if ppi > 0 then FFullScreenPPI := ppi;
  {$IFDEF LCLWin32}
  if LCLIntf.IsIconic(Handle) then Exit;   // a minimized window has no bounds to fit; the restore asks again
  {$ENDIF}
  target := FullScreenBounds;
  { On another monitor now: the normal bounds go along when they are not on the new monitor's
    work area -- moved by the difference of the two monitors' origins. }
  TyMonitorRectsAt(target, nb, nwa);
  if not IntersectRect(tmp, FFullScreenRestore, nwa) then
  begin
    TyMonitorRectsAt(FFullScreenRestore, ob, owa);
    OffsetRect(FFullScreenRestore, nb.Left - ob.Left, nb.Top - ob.Top);
  end;
  if not EqualRect(BoundsRect, target) then
  begin
    hold := BeginStateSwitch;
    try
      BoundsRect := target;
    finally
      EndStateSwitch(hold);
    end;
    if not hold then ApplyPendingState;
  end;
  // what LCL made of it, when that is not the target: not refitted again for the same two
  FRefitBounds := BoundsRect;
  FRefitTarget := target;
end;

procedure TTyForm.CMTyMonitorChanged(var Message: TLMessage);
begin
  RefitOwnFullScreen;
end;

function TTyForm.CoversMonitorNow: Boolean;
{$IFDEF LCLWin32}
var
  wr, mr, wa: TRect;
{$ENDIF}
begin
  Result := False;
  {$IFDEF LCLWin32}
  if not HandleAllocated or IsEmbedded or TyFormIsDesigning(Self) then Exit;
  if LCLIntf.IsIconic(Handle) then Exit(FCoversMonitor);   // a minimized window keeps its answer
  { The bounds the form holds, not the window's rect: a change of bounds is told (DoOnChangeBounds)
    before the window has been moved there. They are the visible window, which the window rect
    contains -- covering the monitor with them, the window does. Whatever the state: a full
    screen covers its monitor too, so one transition flips the answer once. }
  wr := BoundsRect;
  TyMonitorRectsAt(wr, mr, wa);
  Result := (wr.Left <= mr.Left) and (wr.Top <= mr.Top)
    and (wr.Right >= mr.Right) and (wr.Bottom >= mr.Bottom);
  {$ENDIF}
end;

function TyFormShowWindow(AForm: TCustomForm; ACmd: Integer; out AShowAs: Integer): Boolean;
{$IFDEF LCLWin32}
var
  f: TTyForm;
  real: TWindowState;
  iconic: Boolean;
{$ENDIF}
begin
  Result := False;
  AShowAs := ACmd;
  {$IFDEF LCLWin32}
  if not (AForm is TTyForm) or TyFormIsDesigning(AForm) or TyFormIsEmbedded(AForm) then Exit;
  f := TTyForm(AForm);
  if (f.FEngine = nil) or not f.HandleAllocated then Exit;
  if (ACmd <> SW_SHOWFULLSCREEN) and (ACmd <> SW_SHOWNORMAL) and (ACmd <> SW_SHOWMAXIMIZED) then Exit;
  { The form's own show commands come only from a show (FShowingUp) and SetWindowStateTy; any
    other one of these three is TCustomForm's own WindowState setter (code holding the form as a
    TForm, SetRestoredBounds, ShowOnTop, TCustomForm.Show's repeat), which has written the state
    already. }
  if f.FShowingUp or f.FInSetWindowState then Exit(False);
  iconic := LCLIntf.IsIconic(f.Handle);
  if f.FSwitchingState then
  begin
    { Asked during a switch (a control's OnResize on the way): the field goes back to what it
      was, and the state asked for is done once the switch has said its own. }
    f.SetStateSilently(f.FPreSwitchState);
    case ACmd of
      SW_SHOWNORMAL: f.FPendingState := wsNormal;
      SW_SHOWMAXIMIZED: f.FPendingState := wsMaximized;
    else
      f.FPendingState := wsFullScreen;
    end;
    f.FHasPendingState := True;
    AShowAs := -1;
    Exit(True);
  end;
  if ACmd = SW_SHOWFULLSCREEN then
  begin
    Result := True;
    if f.FOwnFullScreen then
    begin
      { TCustomForm.Show's repeat, or a minimized full screen brought back: the field goes back to
        wsMinimized first, so that the restore's report tells the change (once). }
      if iconic then f.SetStateSilently(wsMinimized);
      AShowAs := SW_SHOWNORMAL;
      Exit;
    end;
    { Into the full screen: the field goes back to what the window is, and the full screen says
      it once. }
    if iconic then real := wsMinimized
    else if LCLIntf.IsZoomed(f.Handle) or f.FEngine.Maximized then real := wsMaximized
    else real := wsNormal;
    f.SetStateSilently(real);
    f.EnterOwnFullScreen;
    AShowAs := -1;
    Exit;
  end;
  { wsNormal / wsMaximized asked of a full screen: out of it, told once. A minimized one asked for
    wsNormal is only the system's restore (Application.Restore, ShowOnTop): it comes back full
    screen, its report says so. }
  if not f.FOwnFullScreen then Exit(False);
  if iconic and (ACmd = SW_SHOWNORMAL) then Exit(False);
  if iconic then f.SetStateSilently(wsMinimized) else f.SetStateSilently(wsFullScreen);
  if ACmd = SW_SHOWMAXIMIZED then f.LeaveOwnFullScreen(wsMaximized)
  else f.LeaveOwnFullScreen(wsNormal);
  AShowAs := -1;
  Result := True;
  {$ENDIF}
end;
