{ tyControls.Form, part of the unit's implementation (an include file, not a unit of its own):
  TTyCustomTitleBar, its window menu included. Included by tyControls.Form.pas; the declarations
  stay there. }

{ TTyCustomTitleBar }

constructor TTyCustomTitleBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Act as a real container: the designer drops controls INTO the bar (a menubar,
  // a button, …) instead of as siblings, and they lay out in the content zone that
  // AdjustClientRect carves out (left pad .. start of the caption buttons).
  { #787, the KeepChild flags: with AutoSize LCL moves the children of a control to its top left.
    LayoutButtons put the caption buttons back, and that ended in "ChangeBounds loop detected". }
  ControlStyle := ControlStyle + [csAcceptsControls, csAutoSizeKeepChildLeft, csAutoSizeKeepChildTop];
  FButtonWidth := TyTitleButtonWidth;
  FButtonWidthPPI := 96;   // a6256: the un-pinned default is a LOGICAL constant
  FParentCaption := True;  // #485: the form's Caption until the bar gets one of its own
  FTitleAlignment := taLeftJustify;
  // A title bar belongs at the top of the window by default. (The streaming default stays
  // alNone, so existing .lfm files keep writing `Align = alTop` explicitly — no change for
  // them — but a freshly dropped/created bar now snaps to the top strip on its own.)
  Align := alTop;
  // Height follows the density axis: classic 32 (byte-identical); modern --titlebar-height when a
  // modern controller is already active at construction. Streamed forms associate the controller AFTER
  // this ctor, so TTyForm.ApplyChromeTheme re-derives the bar height once its controller is applied.
  { All switched on and all offered: the buttons are created visible below, so this state and
    theirs agree without a visibility pass. }
  FShowMinimize := True;
  FShowMaximize := True;
  FShowClose := True;
  FOffered := [cbfMinimize, cbfMaximize, cbfClose];
  FIcon := TIcon.Create;
  FAutoSecondary := True;
  FIcon.OnChange := @IconChanged;
  FMacTrafficLights := True;
  FChromeColor := clNone;
  SetBounds(0, 0, 200, TyTitleBarHeightFor(ActiveController));
  { csNoDesignVisible on each: the designer still draws a control whose Visible is False unless
    it opts out, and a switched-off button left on screen covers the one that moved into its
    slot (#105). Set before any Visible change -- the designer re-reads it only on one. }
  FMinButton := TTyCaptionButton.Create(Self);
  FMinButton.ControlStyle := FMinButton.ControlStyle + [csNoDesignVisible];
  FMinButton.Kind := cbkMin;
  FMinButton.Parent := Self;
  FMaxButton := TTyCaptionButton.Create(Self);
  FMaxButton.ControlStyle := FMaxButton.ControlStyle + [csNoDesignVisible];
  FMaxButton.Kind := cbkMax;
  FMaxButton.Parent := Self;
  FCloseButton := TTyCaptionButton.Create(Self);
  FCloseButton.ControlStyle := FCloseButton.ControlStyle + [csNoDesignVisible];
  FCloseButton.Kind := cbkClose;
  FCloseButton.Parent := Self;
  LayoutButtons;
  { If the owner form auto-assigned this bar during InsertComponent (which fires
    BEFORE this ctor body, so the buttons were nil then), wire them now that they
    exist. The TTyForm-side method is design-time/nil guarded. }
  if (AOwner is TTyForm) and (TTyForm(AOwner).TitleBar = Self) then
    TTyForm(AOwner).WireTitleBarButtons;
end;

destructor TTyCustomTitleBar.Destroy;
begin
  UpdateBarHost;   // csDestroying unregisters this bar before the children go
  FreeAndNil(FWindowMenu);
  inherited Destroy;
  FreeAndNil(FIcon);   // after inherited: a late paint during teardown still finds it
  FreeAndNil(FIconCache);
end;

procedure TTyCustomTitleBar.Unbind;
begin
  FPrimaryForm := nil;
  FEngine := nil;
  if csDestroying in ComponentState then Exit;
  // Notification(opInsert) can precede construction of the buttons.
  if MinButton <> nil then MinButton.OnClick := nil;
  if MaxButton <> nil then MaxButton.OnClick := nil;
  if CloseButton <> nil then CloseButton.OnClick := nil;
end;

{ #787. What AutoSize asks for: the height without it, the theme's or the TitleHeight its form pins,
  and more where a control on the bar needs it. LCL's own answer went by the caption buttons, too,
  which are as high as the bar. A secondary bar asks for nothing, the form gives it the height of the
  primary one. No width: that is the parent's.
  Nothing here may go by the height the bar has now. So a control that is as high as the bar counts
  with what it needs itself, and Top only where it is the distance to the upper edge. Not for one
  anchored to another control: that one counts with its height alone. }
procedure TTyCustomTitleBar.CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
  WithThemeSpace: Boolean);
var
  i, w, h: Integer;
  c: TControl;
begin
  PreferredWidth := 0;
  PreferredHeight := 0;
  if Secondary then Exit;
  PreferredHeight := TyTitleBarDeviceHeight(FPrimaryForm, Self, Font.PixelsPerInch);
  for i := 0 to ControlCount - 1 do
  begin
    c := Controls[i];
    if not c.IsControlVisible or (c is TTyCaptionButton) then Continue;
    h := c.Height;
    if [akTop, akBottom] <= c.Anchors then   // alLeft, alRight and alClient have these
    begin
      h := 0;
      if c.AutoSize then c.GetPreferredSize(w, h, True, True);
      h := c.Constraints.MinMaxHeight(h);
    end;
    if (akTop in c.Anchors) and (c.AnchorSide[akTop].Control = nil) then
      Inc(h, c.Top)
    else
      Inc(h, c.BorderSpacing.GetSideSpace(akTop));
    Inc(h, c.BorderSpacing.GetSideSpace(akBottom));
    if h > PreferredHeight then PreferredHeight := h;
  end;
end;

function TTyCustomTitleBar.HeightIsTheForms: Boolean;
begin
  Result := (FPrimaryForm <> nil) and (FPrimaryForm.TitleBar = Self) and (Align = alTop);
end;

function TTyCustomTitleBar.IsHeightStored: Boolean;
begin
  Result := not HeightIsTheForms or FPrimaryForm.FTitleHeightExplicit;
end;

procedure TTyCustomTitleBar.SetBounds(ALeft, ATop, AWidth, AHeight: Integer);
begin
  { #565. In the designer the height of the bar whose height is the form's IS the form's
    TitleHeight, as at run time: the theme's (density, PPI) while TitleHeight is not explicit,
    the pinned one when it is. A height typed or dragged on the bar -- or drawn when it is
    dropped from the palette, or given by AutoSize or an Undo -- goes back to it, as the width of
    an alTop control goes back to its parent's; pinning is done with the form's TitleHeight. Not
    while anything is read or freed, not in a DPI pass (LCL scales the bar there), not when the
    form itself sets the height (FSettingBarHeight). }
  if (csDesigning in ComponentState) and HeightIsTheForms
     and ([csLoading, csDestroying] * ComponentState = []) and not InDpiAdjust
     and not FPrimaryForm.FSettingBarHeight
     and ([csLoading, csDestroying] * FPrimaryForm.ComponentState = []) then
  begin
    if FPrimaryForm.FTitleHeightExplicit then
      AHeight := Height   // the pin stands
    else
      AHeight := MulDiv(TyTitleBarHeightFor(FPrimaryForm.ActiveController), Font.PixelsPerInch, 96);
  end;
  inherited SetBounds(ALeft, ATop, AWidth, AHeight);
end;

function TTyCustomTitleBar.ColorIsStored: Boolean;
begin
  Result := inherited ColorIsStored
    and not ((FChromeColor <> clNone) and (Color = FChromeColor));
end;

function TTyCustomTitleBar.GetStyleTypeKey: string;
begin
  Result := 'TyTitleBar';
end;

function TTyCustomTitleBar.HostGlyphSize(AFor: TControl): Integer;
begin
  Result := StyleMetric(TyTitleBarButtonIconSizeVar, TyTitleBarIconSizeDef);
  if Result < 0 then Result := 0;
end;

procedure TTyCustomTitleBar.Invalidate;
var
  cur: Integer;
begin
  inherited Invalidate;
  if [csDestroying, csLoading] * ComponentState <> [] then Exit;
  cur := HostGlyphSize(nil);
  if cur = FSeenGlyphSize then Exit;
  FSeenGlyphSize := cur;   // before the buttons are told: one that re-fits comes back in here
  TyGlyphSizeOfHostChanged(Self);
end;

function TTyCustomTitleBar.FormWindowInactive: Boolean;
var
  f: TTyForm;
begin
  f := FBarHost;
  if f = nil then f := FPrimaryForm;
  Result := (f <> nil) and not (csDestroying in f.ComponentState) and f.WindowInactive;
end;

function TTyCustomTitleBar.TitleBarInactive: Boolean;
begin
  Result := tysInactive in CurrentStates;
end;

function TTyCustomTitleBar.CurrentStates: TTyStateSet;
begin
  Result := inherited CurrentStates;
  if not (tysDisabled in Result) and FormWindowInactive then
  begin
    Exclude(Result, tysNormal);
    Include(Result, tysInactive);
  end;
end;

{ The engine belongs to the form. Only the primary stores a pointer to it.
  Resolve through the nearest form, including when a bar is inside a frame. }
function TTyCustomTitleBar.ActionBar: TTyCustomTitleBar;
var
  host, primaryHost: TCustomForm;
  primary: TTyCustomTitleBar;
begin
  Result := Self;
  if not FAutoSecondary or (FPrimaryForm <> nil) then Exit;
  host := GetParentForm(Self, False);
  if not (host is TTyForm) or (csDestroying in host.ComponentState) then Exit;
  primary := TTyForm(host).TitleBar;
  if (primary = nil) or (csDestroying in primary.ComponentState) then Exit;
  // A containing panel can move before its bars get their next layout pass.
  primaryHost := GetParentForm(primary, False);
  if (primaryHost = nil) or (primaryHost = host) then Result := primary;
end;

function TTyCustomTitleBar.GetSecondary: Boolean;
begin
  Result := ActionBar <> Self;
end;

function TTyCustomTitleBar.InDesigner: Boolean;
var
  host: TCustomForm;
begin
  host := GetParentForm(Self, False);
  Result := (csDesigning in ComponentState) or ((host <> nil)
    and (host.ComponentState * [csDesigning, csDesignInstance] <> []));
end;

function TTyCustomTitleBar.ActionEngine: TTyChromeEngine;
begin
  Result := ActionBar.FEngine;
  if (Result <> nil) and (InDesigner or (csDestroying in ComponentState)
    or ((Parent <> nil) and (GetParentForm(Self, False) <> Result.Form))) then
    Result := nil;
end;

procedure TTyCustomTitleBar.SetAutoSecondary(AValue: Boolean);
begin
  if FAutoSecondary = AValue then Exit;
  FAutoSecondary := AValue;
  if FBarHost <> nil then FBarHost.SyncTitleBars;
end;

procedure TTyCustomTitleBar.SetParent(AParent: TWinControl);
begin
  inherited SetParent(AParent);
  UpdateBarHost;
end;

procedure TTyCustomTitleBar.Loaded;
begin
  inherited Loaded;
  UpdateBarHost;
end;

{ Keep a list of just the caption bars to notify on association, height
  and icon changes. A parent change can also be higher up the tree. }
procedure TTyCustomTitleBar.UpdateBarHost;
var
  host: TCustomForm;
  prev, next: TTyForm;
  moved: Boolean;
begin
  next := nil;
  moved := False;
  if not (csDestroying in ComponentState) then
  begin
    host := GetParentForm(Self, False);
    // A nil host can be temporary during streaming, designer switches or a move.
    if (host <> nil) and (FPrimaryForm <> nil) and (FPrimaryForm <> host) then
    begin
      FPrimaryForm.TitleBar := nil;
      moved := True;
    end;
    if (host is TTyForm) and not (csDestroying in host.ComponentState) then
      next := TTyForm(host);
  end;
  { #328: a window's bar that moved to a form without one is that form's bar now -- its buttons
    act on the window they are in. (A form that has a bar keeps it; this one is then a secondary
    there, or independent.) Its UpdateBarHost, from SetTitleBar, moves the host. }
  if moved and (next <> nil) and (next.TitleBar = nil) and not InDesigner
     and not (csLoading in next.ComponentState) then
  begin
    next.TitleBar := Self;
    Exit;
  end;
  prev := FBarHost;
  if prev = next then Exit;
  FBarHost := next;
  if prev <> nil then prev.FBars.Remove(Self);
  if next <> nil then
  begin
    if next.FBars = nil then next.FBars := TFPList.Create;
    next.FBars.Add(Self);
  end;
  if prev <> nil then prev.SyncTitleBars;
  if next <> nil then next.SyncTitleBars
  else if not (csDestroying in ComponentState) then ApplyButtonVisibility;
end;

function TTyCustomTitleBar.FormOrigin: TPoint;
var
  c: TControl;
begin
  Result := Point(0, 0);
  c := Self;
  while (c <> nil) and not (c is TCustomForm) do
  begin
    Inc(Result.X, c.Left);
    Inc(Result.Y, c.Top);
    c := c.Parent;
  end;
end;

function TTyCustomTitleBar.OnTopEdge(Y: Integer): Boolean;
var
  e: TTyChromeEngine;
begin
  e := ActionEngine;
  Result := (e <> nil) and e.FormResizable and not e.Maximized;
  if not Result then Exit;
  Inc(Y, FormOrigin.Y);
  Result := (Y >= 0) and (Y < e.BorderZonePx);
end;

procedure TTyCustomTitleBar.SetShowIcon(AValue: Boolean);
begin
  if FShowIcon = AValue then Exit;
  FShowIcon := AValue;
  { The content zone moved: the aligned children follow it through AdjustClientRect, which
    only runs on a realign; the caption follows it on the repaint. }
  ReAlign;
  Invalidate;
end;

procedure TTyCustomTitleBar.SetIcon(AValue: TIcon);
begin
  if AValue = nil then
    FIcon.Clear
  else
    FIcon.Assign(AValue);   // OnChange repaints
end;

procedure TTyCustomTitleBar.IconChanged(Sender: TObject);
begin
  Inc(FIconVersion);
  if FShowIcon then Invalidate;
end;

procedure TTyCustomTitleBar.HostIconChanged;
begin
  { Only the fallbacks changed; a bar with its own Icon draws the same picture, but the
    version is cheap and the next paint simply finds the cache still keyed to its own Icon. }
  Inc(FIconVersion);
  if FShowIcon and FIcon.Empty then Invalidate;
end;

function TTyCustomTitleBar.IsIconStored: Boolean;
begin
  Result := (FIcon <> nil) and not FIcon.Empty;
end;

function TTyCustomTitleBar.IconSizePx: Integer;
begin
  Result := MulDiv(ActiveController.Metric(TyTitleBarIconSizeVar, TyTitleBarIconSizeDef),
    Font.PixelsPerInch, 96);
end;

function TTyCustomTitleBar.IconGapPx: Integer;
begin
  Result := MulDiv(ActiveController.Metric(TyTitleBarIconGapVar, TyTitleBarIconGapDef),
    Font.PixelsPerInch, 96);
end;

procedure TTyCustomTitleBar.SetCaption(const AValue: TCaption);
begin
  { #485: a Caption set here is the bar's own, even an empty one or one equal to the form's --
    as a Font set on a control is its own. }
  if (FCaption = AValue) and not FParentCaption then
    Exit;
  FParentCaption := False;
  FCaption := AValue;
  Invalidate;
end;

function TTyCustomTitleBar.GetCaption: TCaption;
begin
  { #557: unless the bar, or the theme, says it shows a Caption of its own only. }
  if FParentCaption and (FPrimaryForm <> nil)
     and not SameText(Trim(StyleToken(TyTitleBarCaptionVar, 'form')), 'own') then
    Result := FPrimaryForm.Caption
  else
    Result := FCaption;
end;

procedure TTyCustomTitleBar.SetParentCaption(AValue: Boolean);
begin
  if FParentCaption = AValue then Exit;
  FParentCaption := AValue;
  Invalidate;
end;

function TTyCustomTitleBar.IsCaptionStored: Boolean;
begin
  Result := not FParentCaption;
end;

function TTyCustomTitleBar.IsParentCaptionStored: Boolean;
begin
  { A Caption of its own reads back with ParentCaption False (SetCaption), so the switch is
    written only when there is no text to say it: a form saved before the switch existed and
    saved again is byte for byte the same. }
  Result := (not FParentCaption) and (FCaption = '');
end;

procedure TTyCustomTitleBar.HostCaptionChanged;
begin
  if FParentCaption then Invalidate;
end;

procedure TTyCustomTitleBar.SetButtonWidth(AValue: Integer);
begin
  { 3.0.0..3.0.3 wrote the starting 46 into every form; read back, it is not a pin. }
  if (csLoading in ComponentState) and (AValue = TyTitleButtonWidth) and not FButtonWidthExplicit then
  begin
    FButtonWidth := AValue;
    Exit;
  end;
  FButtonWidthExplicit := True;   // an explicit set pins the width, overriding the theme metric
  { a6256: stamp the PPI the pin was taken at, so a later monitor change can derive from
    (value, PPI) instead of multiplying the field. Stamped even when the value is unchanged
    -- re-pinning the same number on a different monitor is a legitimate re-anchor. }
  FButtonWidthPPI := Font.PixelsPerInch;
  if FButtonWidthPPI <= 0 then FButtonWidthPPI := 96;
  if FButtonWidth = AValue then
    Exit;
  FButtonWidth := AValue;
  LayoutButtons;
  Invalidate;
end;

procedure TTyCustomTitleBar.DefineProperties(Filer: TFiler);
begin
  inherited DefineProperties(Filer);
  Filer.DefineProperty('ButtonWidthPinned', @ReadButtonWidthPinned, @WriteButtonWidthPinned,
    FButtonWidthExplicit and (FButtonWidth = TyTitleButtonWidth));
end;

procedure TTyCustomTitleBar.ReadButtonWidthPinned(Reader: TReader);
begin
  if not Reader.ReadBoolean then Exit;
  FButtonWidthExplicit := True;      // read after ButtonWidth, which let the 46 through unpinned
  SetButtonWidth(FButtonWidth);      // the pin, with its PPI stamp
end;

procedure TTyCustomTitleBar.WriteButtonWidthPinned(Writer: TWriter);
begin
  Writer.WriteBoolean(True);
end;

function TTyCustomTitleBar.EffectiveButtonWidthPx: Integer;
begin
  if FButtonWidthPPI <= 0 then
    FButtonWidthPPI := 96;   // a pin taken before the stamp existed reads as logical px
  if FButtonWidthExplicit then
    { a6256: derive from the pinned (width @ PPI) pair. At the PPI it was pinned at this is
      the identity -- so ButtonWidth := 50 still measures exactly 50 -- and on another
      monitor it scales once, from the pin, never from the last scaled value. }
    Result := MulDiv(FButtonWidth, Font.PixelsPerInch, FButtonWidthPPI)
  else
    // Theme-driven default: --caption-button-width is logical px; scale to the current PPI. A skin
    // (e.g. classic's small Win9x caption buttons) sets it; unset falls back to TyTitleButtonWidth.
    Result := MulDiv(ActiveController.Metric('--caption-button-width', TyTitleButtonWidth),
                     Font.PixelsPerInch, 96);
end;

procedure TTyCustomTitleBar.SetTitleAlignment(AValue: TAlignment);
begin
  if FTitleAlignment = AValue then
    Exit;
  FTitleAlignment := AValue;
  Invalidate;
end;

{ The getters answer with the SWITCH, not with the button on screen. A button the window does
  not offer is hidden while its switch stays True; echoing the visibility instead would make the
  switch read False, the .lfm would save that False, and offering the button again later would
  find it still hidden by a switch nobody set. }
function TTyCustomTitleBar.GetShowMinimize: Boolean;
begin Result := FShowMinimize; end;

function TTyCustomTitleBar.GetShowMaximize: Boolean;
begin Result := FShowMaximize; end;

function TTyCustomTitleBar.GetShowClose: Boolean;
begin Result := FShowClose; end;

procedure TTyCustomTitleBar.SetShowMinimize(AValue: Boolean);
begin
  if FShowMinimize = AValue then Exit;
  FShowMinimize := AValue;
  ApplyButtonVisibility;
  { The window's own button greys with this switch (TTyForm.WindowFrame). }
  if (FEngine <> nil) and (FEngine.Form is TTyForm) then
    TTyForm(FEngine.Form).ApplyWindowFrame;
end;

procedure TTyCustomTitleBar.SetShowMaximize(AValue: Boolean);
begin
  if FShowMaximize = AValue then Exit;
  FShowMaximize := AValue;
  ApplyButtonVisibility;
  { This switch feeds the window's WS_MAXIMIZEBOX (TTyForm.CanMaximize), so a flip at run time
    refreshes the native NC strategy. FEngine is nil while streaming and at design time; the
    first show applies the strategy then, with the streamed value. }
  if (FEngine <> nil) and (FEngine.Form is TTyForm) then
    TTyForm(FEngine.Form).ApplyResizeStrategy;
end;

procedure TTyCustomTitleBar.SetShowClose(AValue: Boolean);
begin
  if FShowClose = AValue then Exit;
  FShowClose := AValue;
  ApplyButtonVisibility;
  { The window's own button greys with this switch (TTyForm.WindowFrame). }
  if (FEngine <> nil) and (FEngine.Form is TTyForm) then
    TTyForm(FEngine.Form).ApplyWindowFrame;
end;

procedure TTyCustomTitleBar.SetOfferedButtons(AValue: TTyCaptionButtonFlags);
begin
  if FOffered = AValue then Exit;
  FOffered := AValue;
  ApplyButtonVisibility;
end;

{ Whether the window wants this button: the bar's switch AND the window offering it. }
function TTyCustomTitleBar.WantsButton(AFlag: TTyCaptionButtonFlag): Boolean;
begin
  case AFlag of
    cbfMinimize: Result := FShowMinimize;
    cbfMaximize: Result := FShowMaximize;
  else
    Result := FShowClose;
  end;
  Result := Result and (AFlag in FOffered);
end;

{ The window's own buttons stand in for this bar's: the platform draws them, the developer has
  not switched them off, and this is the bar of a live TTyForm -- FEngine is set only while one
  is associated and armed, which never happens at design time. }
function TTyCustomTitleBar.UsesSystemButtons: Boolean;
begin
  { #314: not on an embedded form -- the window's buttons are the host's. }
  Result := FMacTrafficLights and (FEngine <> nil) and (FEngine.Form is TTyForm)
    and not FEngine.FormEmbedded and (ftrSystemButtons in TyFrameTraits);
end;

{ Re-read the window's button group and give our buttons, the slot and the host's children
  their places again. Called whenever the answer may have changed: the bar is (un)associated,
  the switch flips, or the form applies a frame. Off macOS it finds nothing to do and costs one
  visibility pass. }
procedure TTyCustomTitleBar.SyncSystemButtons;
var
  group: TTySystemButtonGroup;
  regrouped: Boolean;   { not "changed": that name is already taken up the inheritance chain }
begin
  if UsesSystemButtons then
    group := TySystemButtonGroup(FEngine.Form)
  else
    group := Default(TTySystemButtonGroup);
  ApplyButtonVisibility;
  regrouped := (group.Size.cx <> FSystemGroup.Size.cx) or (group.Size.cy <> FSystemGroup.Size.cy)
    or (group.Inset <> FSystemGroup.Inset);
  if regrouped then
  begin
    FSystemGroup := group;
    ReAlign;       // the host's children start after the slot (AdjustClientRect)
    Invalidate;    // and so does the caption
  end;
  if regrouped or UsesSystemButtons then
    LayoutButtons;   // which also puts the system's buttons into the slot
  if regrouped and (FBarHost <> nil) then FBarHost.SyncTitleBars;
end;

procedure TTyCustomTitleBar.SetMacTrafficLights(AValue: Boolean);
begin
  if FMacTrafficLights = AValue then Exit;
  FMacTrafficLights := AValue;
  { On a live TTyForm the window shows or hides its own buttons, and the form then re-syncs
    this bar; anywhere else there is only the bar. }
  if (FEngine <> nil) and (FEngine.Form is TTyForm) then
    TTyForm(FEngine.Form).ApplyWindowFrame
  else
    SyncSystemButtons;
end;

{ visible = switch AND offered, for each button; the cluster is re-laid only when something
  actually changed (a re-sync with the same answer must not cost a layout pass). }
procedure TTyCustomTitleBar.ApplyButtonVisibility;
var
  touched: Boolean;   { not "changed": that name is already taken up the inheritance chain }
  hideCluster: Boolean;

  procedure Put(ABtn: TTyCaptionButton; AWanted: Boolean);
  begin
    if ABtn = nil then Exit;
    if ABtn.Visible = AWanted then Exit;
    ABtn.Visible := AWanted;
    touched := True;
  end;

begin
  touched := False;
  { The window's own buttons stand in for all three of ours when it draws them. }
  hideCluster := Secondary or UsesSystemButtons;
  Put(FMinButton,   WantsButton(cbfMinimize) and not hideCluster);
  Put(FMaxButton,   WantsButton(cbfMaximize) and not hideCluster);
  Put(FCloseButton, WantsButton(cbfClose) and not hideCluster);
  if touched then LayoutButtons;
end;

function TTyCustomTitleBar.CapMarginPx: Integer;
begin
  Result := MulDiv(ActiveController.Metric('--caption-button-margin', 0), Font.PixelsPerInch, 96);
end;

function TTyCustomTitleBar.CapMarginYPx: Integer;
{ Vertical (top/bottom) inset. --caption-button-margin-y if set, else the uniform margin. }
var my: Integer;
begin
  my := ActiveController.Metric('--caption-button-margin-y', -1);
  if my < 0 then my := ActiveController.Metric('--caption-button-margin', 0);
  Result := MulDiv(my, Font.PixelsPerInch, 96);
end;

function TTyCustomTitleBar.CapGapPx: Integer;
begin
  Result := MulDiv(ActiveController.Metric('--caption-button-gap', 0), Font.PixelsPerInch, 96);
end;

function TTyCustomTitleBar.RightInset: Integer;
begin
  { The cluster's width, taken from the band the layout reserved -- not restated here. That
    restatement was the second, independent claim about the caption buttons' x, and it is what
    made a mirror a two-place change. }
  with CaptionLayout.Band do Result := Right - Left;
end;

function TTyCustomTitleBar.LeftInsetPx: Integer;
begin
  Result := MulDiv(ActiveController.Metric('--titlebar-padding', TyTitleBarPad), Font.PixelsPerInch, 96);
end;

function TTyCustomTitleBar.CaptionLayoutAt(AWidth, AHeight: Integer): TTyCaptionLayout;
var
  sMin, sMax, sClose: Boolean;
  iconPx, gapPx, inset: Integer;
  slot, overlap: TRect;
  org: TPoint;
begin
  { The ctor sets the bar's bounds BEFORE it builds the three buttons, so this can be reached
    with all of them still nil -- reserve nothing then, exactly as the VisibleButtonCount rule
    this replaced did. (GetShowMinimize & co. answer True for a nil button, which is right for
    the published property and wrong here.) }
  sMin := False; sMax := False; sClose := False;
  if (FMinButton <> nil) and (FMaxButton <> nil) and (FCloseButton <> nil) then
  begin
    sMin := FMinButton.Visible;
    sMax := FMaxButton.Visible;
    sClose := FCloseButton.Visible;
  end;
  { #9. No icon -> 0/0, which is TyCaptionLayoutFor exactly: ShowIcon = False lays the bar out
    as it always was. The slot is reserved whether or not an icon resolves, so the layout never
    jumps with the image. }
  iconPx := 0; gapPx := 0;
  if FShowIcon then
  begin
    iconPx := IconSizePx;
    gapPx := IconGapPx;
  end;
  if (FBarHost <> nil) and (ActionBar = FBarHost.TitleBar)
    and FBarHost.SplitSystemSlot(slot) then
  begin
    org := FormOrigin;
    inset := 0;
    overlap := Rect(0, 0, 0, 0);
    Types.OffsetRect(slot, -org.X, -org.Y);
    if IntersectRect(overlap, slot, Rect(0, 0, ClientWidth, AHeight)) then
    begin
      inset := slot.Right + FBarHost.TitleBar.FSystemGroup.Inset;
      if inset > AWidth then inset := AWidth;
    end;
    // The free rectangle may start partway across either pane. Mirror
    // the contents inside that rectangle, leaving the native buttons alone.
    Result := TySystemTitleBarLayoutFor(False, False, False,
      AWidth - inset, AHeight, EffectiveButtonWidthPx,
      CapMarginPx, CapMarginYPx, CapGapPx, LeftInsetPx, iconPx, gapPx,
      0, 0, 0, IsRightToLeft);
    Types.OffsetRect(Result.Content, inset, 0);
    if Result.Content.Left < inset then Result.Content.Left := inset;
    if Result.Content.Right < inset then Result.Content.Right := inset;
    if Result.Content.Left > AWidth then Result.Content.Left := AWidth;
    if Result.Content.Right > AWidth then Result.Content.Right := AWidth;
    if not IsRectEmpty(Result.Icon) then
    begin
      Types.OffsetRect(Result.Icon, inset, 0);
      if (Result.Icon.Left < inset) or (Result.Icon.Right > AWidth) then
        Result.Icon := Rect(0, 0, 0, 0);
    end;
    Result.SystemButtons := overlap;
    Exit;
  end;
  Result := TySystemTitleBarLayoutFor(sMin, sMax, sClose,
    AWidth, AHeight, EffectiveButtonWidthPx,
    CapMarginPx, CapMarginYPx, CapGapPx, LeftInsetPx, iconPx, gapPx,
    FSystemGroup.Size.cx, FSystemGroup.Size.cy, FSystemGroup.Inset, IsRightToLeft);
end;

function TTyCustomTitleBar.CaptionLayout: TTyCaptionLayout;
begin
  Result := CaptionLayoutAt(ClientWidth, ClientHeight);
end;

procedure TTyCustomTitleBar.LayoutButtons;
var
  lay: TTyCaptionLayout;
  org: TPoint;
  slot: TRect;

  procedure Place(ABtn: TTyCaptionButton; const R: TRect);
  begin
    if ABtn.Visible then
      ABtn.SetBounds(R.Left, R.Top, R.Right - R.Left, R.Bottom - R.Top);
  end;

begin
  if (FCloseButton = nil) or (FMaxButton = nil) or (FMinButton = nil) then
    Exit;
  { These three SetBounds are also the buttons' hit test, their hover zone and their pressed
    zone: they are windowed children, so LCL routes every one of those by the bounds written
    here. That is why the cluster's geometry only ever needs to be right in ONE place. }
  UpdateBarHost;
  lay := CaptionLayout;
  Place(FCloseButton, lay.CloseBtn);
  Place(FMaxButton, lay.MaxBtn);
  Place(FMinButton, lay.MinBtn);
  if not EqualRect(FLocalSystemSlot, lay.SystemButtons) then
  begin
    FLocalSystemSlot := lay.SystemButtons;
    ReAlign;
    Invalidate;
  end;
  // Only the primary may place native buttons, even if it reserves no space.
  if (FSystemGroup.Size.cx > 0) and UsesSystemButtons and (FBarHost <> nil)
    and (FBarHost.TitleBar = Self) then
  begin
    if not FBarHost.SplitSystemSlot(slot) then
    begin
      org := FormOrigin;
      slot := lay.SystemButtons;
      Types.OffsetRect(slot, org.X, org.Y);
    end;
    TyPlaceSystemButtons(FBarHost, slot);
  end;
end;

procedure TTyCustomTitleBar.Resize;
begin
  inherited Resize;
  LayoutButtons;
  if (FBarHost <> nil) and (FBarHost.TitleBar = Self) and (FBarHost.FBars.Count > 1) then
    FBarHost.SyncTitleBars;
end;

{ How narrow the host window may get. Shrinking it, everything on the bar that is fixed to the
  RIGHT edge (alRight, or anchored right only -- the way the examples place their pickers)
  slides left, and LCL lets it run on past whatever is on the left: the left-hand controls and,
  on macOS, the traffic lights. So the window stops where the two groups would meet: the left
  group's reach (the reserved strip at that edge, then each control fixed to the left edge, by
  its right edge) plus the right group's (the strip at that edge, then each control fixed to the
  right edge, by its distance from it). A control fixed to both edges (alClient, or anchored
  left and right) shrinks instead, down to the least width it can have. The strips are measured
  on a bar wide enough that nothing in the layout clamps, so this holds in either reading
  direction; whatever the window has beside the bar is added on top. }
function TTyCustomTitleBar.MinFormWidth: Integer;
const
  Wide = 100000;
var
  lay: TTyCaptionLayout;
  i, leftReach, rightReach, w, around: Integer;
  c: TControl;
  toLeft, toRight: Boolean;
begin
  { A bar owned by its form is associated and armed from the form's Notification, which runs
    inside TComponent.Create -- before TControl.Create has even made the Font this layout
    reads. Nothing to report until the constructor has built the buttons. }
  Result := 0;
  if (FMinButton = nil) or (FMaxButton = nil) or (FCloseButton = nil) then Exit;
  lay := CaptionLayoutAt(Wide, ClientHeight);
  leftReach := lay.Content.Left;
  rightReach := Wide - lay.Content.Right;
  w := ClientWidth;
  for i := 0 to ControlCount - 1 do
  begin
    c := Controls[i];
    if (c = FMinButton) or (c = FMaxButton) or (c = FCloseButton) or not c.Visible then Continue;
    case c.Align of
      alLeft:  begin toLeft := True;  toRight := False; end;
      alRight: begin toLeft := False; toRight := True;  end;
      alNone, alCustom:
        begin
          toRight := akRight in c.Anchors;
          toLeft := (akLeft in c.Anchors) or not toRight;
        end;
    else
      begin toLeft := True; toRight := True; end;   // alClient, alTop, alBottom span the bar
    end;
    if c.Align = alNone then around := 0
    else around := c.BorderSpacing.Around;
    if toLeft and toRight then
    begin
      if c.Left + c.Constraints.EffectiveMinWidth > leftReach then
        leftReach := c.Left + c.Constraints.EffectiveMinWidth;
      if w - (c.Left + c.Width) > rightReach then rightReach := w - (c.Left + c.Width);
    end
    else if toRight then
    begin
      if w - c.Left + c.BorderSpacing.Left + around > rightReach then
        rightReach := w - c.Left + c.BorderSpacing.Left + around;
    end
    else if c.Left + c.Width + c.BorderSpacing.Right + around > leftReach then
      leftReach := c.Left + c.Width + c.BorderSpacing.Right + around;
  end;
  Result := leftReach + rightReach;
  if (FEngine <> nil) and (FEngine.Form <> nil) and (FEngine.Form.ClientWidth > Width) then
    Inc(Result, FEngine.Form.ClientWidth - Width);
end;

procedure TTyCustomTitleBar.AlignControls(AControl: TControl; var RemainingClientRect: TRect);
var
  w: Integer;
begin
  inherited AlignControls(AControl, RemainingClientRect);
  if (FEngine = nil) or not (FEngine.Form is TTyForm) then Exit;
  w := MinFormWidth;
  if w = FMinWidthReported then Exit;
  FMinWidthReported := w;
  TTyForm(FEngine.Form).ApplyWindowFrame;
end;

procedure TTyCustomTitleBar.AdjustClientRect(var ARect: TRect);
var
  w: Integer;
  lay: TTyCaptionLayout;
begin
  inherited AdjustClientRect(ARect);
  { Applied as INSETS rather than as absolute edges, so an ancestor that had already narrowed
    ARect keeps its narrowing. The content zone comes from the same layout that places the
    buttons, so the side this gives up can never be the side they are not on. }
  w := ARect.Right - ARect.Left;
  lay := CaptionLayoutAt(w, ARect.Bottom - ARect.Top);
  Dec(ARect.Right, w - lay.Content.Right);
  Inc(ARect.Left, lay.Content.Left);
  if ARect.Right < ARect.Left then ARect.Right := ARect.Left;
end;

{ A title bar is a CONTAINER: hosts drop theme pickers, appearance buttons and menu bars on
  it. The caption used to be drawn across the whole bar (minus only the caption-button inset)
  regardless, so with TitleAlignment = taRightJustify it ran leftwards UNDER those children
  and they painted over it -- the demo's title read "ntrols Demo" as soon as a skin with
  roomier buttons (xp) pushed the cluster further right. Clipping is not the answer either;
  the caption simply has to live in the space the children leave.

  So the caption takes one of the gaps the children leave. Which one follows TitleAlignment, read
  in reading order: a start-aligned caption takes the FIRST gap that holds it, an end-aligned one
  the LAST, a centred one the widest. It used to be the widest gap for every alignment, and that
  moved the caption whenever the window was resized: the ribbon example glues its quick access
  toolbar right after the caption, and once the window was wide enough for the gap past the
  toolbar to win, the caption jumped over it (#50). When no gap holds the whole caption it is cut
  wherever it goes, and the widest gap shows the most of it. An empty caption has nothing to fit
  and keeps the widest gap too. Scanning gaps rather than assuming children sit on the left keeps
  this correct for a host that anchors something to the right instead. }
procedure TTyCustomTitleBar.CaptionSpan(AWidth: Integer; out ALeft, ARight: Integer);
begin
  CaptionSpanFor(AWidth, CaptionTextWidth(Font.PixelsPerInch), ALeft, ARight);
end;

function TTyCustomTitleBar.CaptionTextWidth(APPI: Integer): Integer;
var
  S: TTyStyleSet;
begin
  if Caption = '' then Exit(0);
  if APPI <= 0 then APPI := 96;
  S := CurrentStyle;
  Result := TyMeasureRenderedTextWidth(Caption, S.FontName, ResolveFontSize(S), S.FontWeight,
    APPI);
end;

procedure TTyCustomTitleBar.CaptionSpanFor(AWidth, ATextWidth: Integer; out ALeft, ARight: Integer);
var
  i, bl, br, scan, g, best, k, kStep, cx, lo, hi: Integer;
  c: TControl;
  edges, gapL, gapR: array of Integer;
  n, j, tmp: Integer;
  lay: TTyCaptionLayout;
begin
  { The zone comes from the layout that places the buttons -- so on a mirrored bar the scan
    below starts AFTER the cluster instead of ending before it, and the gap-scanning logic
    itself needs no direction of its own: it takes the widest gap in whatever band it is given. }
  lay := CaptionLayoutAt(AWidth, ClientHeight);
  ALeft := lay.Content.Left;
  ARight := lay.Content.Right;
  if ARight < ALeft then ARight := ALeft;

  { Collect the children's spans, clipped to the caption band. }
  n := 0;
  SetLength(edges, ControlCount * 2);
  for i := 0 to ControlCount - 1 do
  begin
    c := Controls[i];
    if (c = nil) or not c.Visible then Continue;
    bl := c.Left;
    br := c.Left + c.Width;
    if br <= ALeft then Continue;
    if bl >= ARight then Continue;
    if bl < ALeft then bl := ALeft;
    if br > ARight then br := ARight;
    edges[n] := bl; edges[n + 1] := br; Inc(n, 2);
  end;

  { A centred caption is centred on the whole bar, as macOS and GNOME centre a window title,
    when it fits there: the widest span symmetric about the middle of the bar that stays clear of
    the children, the icon and the caption buttons. Centred in a gap instead, it sat off the
    middle of the window whenever what is on either side differs in width -- the icon on one side
    and the buttons on the other already do. Only when it does not fit there (a child across the
    middle, or one too close to it) does it fall back to the gaps below. }
  if (ATextWidth > 0) and (FTitleAlignment = taCenter) then
  begin
    cx := AWidth div 2;
    lo := ALeft;
    hi := ARight;
    i := 0;
    while i < n do
    begin
      if edges[i + 1] <= cx then
      begin
        if edges[i + 1] > lo then lo := edges[i + 1];
      end
      else if edges[i] >= cx then
      begin
        if edges[i] < hi then hi := edges[i];
      end
      else
      begin
        lo := cx; hi := cx;       { a child across the middle }
      end;
      Inc(i, 2);
    end;
    if hi - cx < cx - lo then lo := cx - (hi - cx) else hi := cx + (cx - lo);
    if hi - lo >= ATextWidth then
    begin
      ALeft := lo;
      ARight := hi;
      Exit;
    end;
  end;
  if n = 0 then Exit;

  { Sort the spans by left edge (few children: an insertion sort is plenty). }
  for i := 2 to n - 2 do
    if (i mod 2) = 0 then
    begin
      j := i;
      while (j >= 2) and (edges[j - 2] > edges[j]) do
      begin
        tmp := edges[j - 2]; edges[j - 2] := edges[j]; edges[j] := tmp;
        tmp := edges[j - 1]; edges[j - 1] := edges[j + 1]; edges[j + 1] := tmp;
        Dec(j, 2);
      end;
    end;

  { The gaps between the covered spans, left to right. Spans can overlap, so a gap can come out
    negative; it then holds nothing and is never the widest. }
  SetLength(gapL, n div 2 + 1);
  SetLength(gapR, n div 2 + 1);
  g := 0;
  scan := ALeft;
  i := 0;
  while i < n do
  begin
    gapL[g] := scan;
    gapR[g] := edges[i];
    Inc(g);
    if edges[i + 1] > scan then scan := edges[i + 1];
    Inc(i, 2);
  end;
  gapL[g] := scan;
  gapR[g] := ARight;
  Inc(g);

  best := -1;
  { A start- or end-aligned caption: the first gap from its own side that holds it. Reading
    order, like the alignment itself -- on a mirrored bar taLeftJustify starts from the right. }
  if (ATextWidth > 0) and (FTitleAlignment <> taCenter) then
  begin
    if (FTitleAlignment = taLeftJustify) <> IsRightToLeft then
    begin k := 0; kStep := 1; end
    else
    begin k := g - 1; kStep := -1; end;
    while (k >= 0) and (k < g) do
    begin
      if gapR[k] - gapL[k] >= ATextWidth then begin best := k; Break; end;
      Inc(k, kStep);
    end;
  end;
  { Otherwise the widest; the leftmost of equals, and nothing at all if every gap is empty. }
  if best < 0 then
  begin
    tmp := 0;
    for k := 0 to g - 1 do
      if gapR[k] - gapL[k] > tmp then begin best := k; tmp := gapR[k] - gapL[k]; end;
  end;

  if best < 0 then
    ARight := ALeft
  else
  begin
    ALeft := gapL[best];
    ARight := gapR[best];
  end;
  if ARight < ALeft then ARight := ALeft;
end;

procedure TTyCustomTitleBar.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
var
  P: TTyPainter;
  S: TTyStyleSet;
  R, TextRect: TRect;
  W, H, tl, tr: Integer;
begin
  W := ARect.Right - ARect.Left;
  H := ARect.Bottom - ARect.Top;
  P := TTyPainter.Create;
  try
    R := Rect(0, 0, W, H);
    { Opt into the painter's alignment lever: TitleAlignment is a READING-ORDER alignment, so on
      a mirrored bar taLeftJustify has to resolve to the right-hand edge of the span. The span
      itself has already changed ends (CaptionSpan reads the mirrored layout), so both halves --
      which side the text box is on, and which side the text hugs inside it -- move together. }
    P.BeginPaint(ACanvas, ARect, APPI, IsRightToLeft);
    S := CurrentStyle;
    DrawFrame(P, R, S);
    if FShowIcon then
      DrawIcon(P, CaptionLayoutAt(W, H).Icon);
    CaptionSpanFor(W, CaptionTextWidth(APPI), tl, tr);
    TextRect := Rect(R.Left + tl, R.Top, R.Left + tr, R.Top + H);
    P.DrawText(TextRect, Caption, S.FontName, ResolveFontSize(S), S.FontWeight,
      S.TextColor, FTitleAlignment, tlCenter, True);
    P.EndPaint;
  finally
    P.Free;
  end;
end;

function TTyCustomTitleBar.EffectiveIcon: TIcon;
var
  f: TCustomForm;
begin
  if (FIcon <> nil) and not FIcon.Empty then Exit(FIcon);
  f := GetParentForm(Self, False);
  if (f <> nil) and (f.Icon <> nil) and not f.Icon.Empty then Exit(f.Icon);
  if (Application <> nil) and (Application.Icon <> nil) and not Application.Icon.Empty then
    Exit(Application.Icon);
  Result := nil;
end;

{ ASrc at ASide x ASide, or nil when it holds no picture. }
function TyIconBitmapAt(ASrc: TIcon; ASide: Integer): TBGRABitmap;
var
  ico: TIcon;
  bmp: TBGRABitmap;
  want: TSize;
begin
  Result := nil;
  ico := TIcon.Create;
  bmp := nil;
  try
    { A COPY, because picking the size moves Current -- and the source may be
      Application.Icon or the form's, whose change notifications re-set the window icons. }
    ico.Assign(ASrc);
    if ico.Count > 1 then
    begin
      want.cx := ASide;
      want.cy := ASide;
      ico.Current := ico.GetBestIndexForSize(want);
    end;
    bmp := TyBitmapOfGraphic(ico);
    if bmp = nil then Exit;
    if (bmp.Width <> ASide) or (bmp.Height <> ASide) then
      Result := bmp.Resample(ASide, ASide, rmFineResample) as TBGRABitmap
    else
    begin
      Result := bmp;
      bmp := nil;
    end;
  finally
    bmp.Free;
    ico.Free;
  end;
end;

procedure TTyCustomTitleBar.DrawIcon(P: TTyPainter; const ARect: TRect);
var
  src: TIcon;
  side: Integer;
begin
  { The icon is made for the raster: its side in raster pixels, so at a device scale it is
    picked and resampled at S times the layout side and lands 1:1. The cached side is that raster
    side, so a change of S makes the icon again (#83). }
  side := P.Dev(ARect.Right - ARect.Left);
  if (side <= 0) or (ARect.Bottom - ARect.Top <= 0) then Exit;
  src := EffectiveIcon;
  if src = nil then Exit;
  if (src <> FIconCacheSrc) or (side <> FIconCacheSide) or (FIconVersion <> FIconCacheVer) then
  begin
    FreeAndNil(FIconCache);
    FIconCache := TyIconBitmapAt(src, side);
    FIconCacheSrc := src;
    FIconCacheSide := side;
    FIconCacheVer := FIconVersion;
  end;
  if FIconCache <> nil then P.DrawGlyphBitmap(ARect, FIconCache);
end;

{ ---- #9: the window menu ---------------------------------------------------- }

procedure TTyCustomTitleBar.BuildWindowMenu;

  { Each item carries the glyph of the caption button it stands for, under the same theme
    token, so a theme that redraws the Close button redraws the menu's Close with it. }
  function Add(AHandler: TNotifyEvent; AGlyph: TTyGlyphKind;
    const AToken: string): TMenuItem;
  var
    it: TTyGlyphMenuItem;
  begin
    it := TTyGlyphMenuItem.Create(FWindowMenu);
    it.OnClick := AHandler;
    it.GlyphKind := AGlyph;
    it.GlyphToken := AToken;
    FWindowMenu.Items.Add(it);
    Result := it;
  end;

var
  sep, closeItem: TMenuItem;
begin
  if FWindowMenu <> nil then Exit;
  FWindowMenu := TTyPopupMenu.Create(nil);
  FWindowMenu.OnClose := @WindowMenuClosed;     // the bar's own menu: nobody else's handler
  Add(@WindowMenuRestoreClick, tgRestore, '--glyph-restore');     // TyWindowMenuRestoreIndex
  Add(@WindowMenuMinimizeClick, tgMinimize, '--glyph-minimize');  // TyWindowMenuMinimizeIndex
  Add(@WindowMenuMaximizeClick, tgMaximize, '--glyph-maximize');  // TyWindowMenuMaximizeIndex
  sep := TMenuItem.Create(FWindowMenu);                           // TyWindowMenuSeparatorIndex
  sep.Caption := cLineCaption;
  FWindowMenu.Items.Add(sep);
  closeItem := Add(@WindowMenuCloseClick, tgClose, '--glyph-close');  // TyWindowMenuCloseIndex
  {$IFNDEF DARWIN}
  closeItem.ShortCut := Menus.ShortCut(VK_F4, [ssAlt]);   // a mac window closes with Cmd+W
  {$ENDIF}
  {$IFDEF WINDOWS}
  { Bold, as in the Windows system menu: Close is what double-clicking the icon does. }
  closeItem.Default := True;
  {$ENDIF}
end;

procedure TTyCustomTitleBar.WindowMenuClosed(Sender: TObject);
begin
  FWindowMenuClosedAt := GetTickCount64;
end;

function TTyCustomTitleBar.WindowMenuJustShown(AMenu: TPopupMenu): Boolean;
const
  cReopenGuardMs = 200;   // the combo box's guard against the click that closed it reopening it
begin
  if Secondary then Exit(ActionBar.WindowMenuJustShown(AMenu));
  Result := (AMenu <> nil) and ((ActivePopupMenu = AMenu)
    or ((AMenu = FWindowMenu) and (FWindowMenuClosedAt <> 0)
        and (GetTickCount64 - FWindowMenuClosedAt < cReopenGuardMs)));
end;

function TTyCustomTitleBar.IsWindowMaximized: Boolean;
var
  f: TCustomForm;
begin
  Result := (FMaxButton <> nil) and (FMaxButton.Kind = cbkRestore);
  if not Result then
  begin
    f := GetParentForm(Self);
    Result := (f <> nil) and (f.WindowState = wsMaximized);
  end;
end;

{ The same switch-AND-offered test that decides whether each caption button is on the bar. }
function TTyCustomTitleBar.CanMinimizeNow: Boolean;
begin Result := FShowMinimize and (cbfMinimize in FOffered); end;

function TTyCustomTitleBar.CanMaximizeNow: Boolean;
begin Result := FShowMaximize and (cbfMaximize in FOffered); end;

function TTyCustomTitleBar.CanCloseNow: Boolean;
begin Result := FShowClose and (cbfClose in FOffered); end;

function TTyCustomTitleBar.DefaultWindowMenu: TPopupMenu;
var
  st: TTyWindowMenuState;

  procedure Put(AIndex: Integer; const ACaption: string; AVisible, AEnabled: Boolean);
  var it: TMenuItem;
  begin
    it := FWindowMenu.Items[AIndex];
    it.Caption := ACaption;   // re-read every time: the resourcestring may have been translated
    it.Visible := AVisible;
    it.Enabled := AEnabled;
  end;

begin
  if Secondary then Exit(ActionBar.DefaultWindowMenu);
  BuildWindowMenu;
  st := TyWindowMenuStateFor(CanMinimizeNow, CanMaximizeNow, CanCloseNow, IsWindowMaximized);
  Put(TyWindowMenuRestoreIndex, rsTyWindowMenuRestore, st.RestoreVisible, st.RestoreEnabled);
  Put(TyWindowMenuMinimizeIndex, rsTyWindowMenuMinimize, st.MinimizeVisible, st.MinimizeEnabled);
  Put(TyWindowMenuMaximizeIndex, rsTyWindowMenuMaximize, st.MaximizeVisible, st.MaximizeEnabled);
  // A separator only between two groups that are both there.
  Put(TyWindowMenuSeparatorIndex, cLineCaption, st.CloseVisible and st.RestoreVisible, True);
  Put(TyWindowMenuCloseIndex, rsTyWindowMenuClose, st.CloseVisible, True);
  { Themed like the bar it drops from: the bar's controller, not the global default. }
  TTyPopupMenu(FWindowMenu).Controller := ActiveController;
  Result := FWindowMenu;
end;

function TTyCustomTitleBar.WindowMenu: TPopupMenu;
var
  i: Integer;
begin
  Result := PopupMenu;
  if Result <> nil then Exit;
  if Secondary then Exit(ActionBar.WindowMenu);
  Result := DefaultWindowMenu;
  for i := 0 to Result.Items.Count - 1 do
    if Result.Items[i].Visible and not Result.Items[i].IsLine then Exit;
  Result := nil;   // a window that offers nothing at all: no empty menu
end;

function TTyCustomTitleBar.WindowMenuAnchor: TPoint;
var
  lay: TTyCaptionLayout;
  pt: TPoint;
begin
  lay := CaptionLayout;
  if FShowIcon and not IsRectEmpty(lay.Icon) then
  begin
    if IsRightToLeft then pt := Point(lay.Icon.Right, ClientHeight)
    else pt := Point(lay.Icon.Left, ClientHeight);
  end
  else if IsRightToLeft then
    pt := Point(ClientWidth, ClientHeight)
  else
    pt := Point(0, ClientHeight);
  Result := ClientToScreen(pt);
end;

procedure TTyCustomTitleBar.PopupWindowMenu(AMenu: TPopupMenu; const AScreenPt: TPoint);
begin
  if AMenu = nil then Exit;
  AMenu.PopupComponent := Self;   // TTyPopupMenu mirrors with the control it drops from
  AMenu.PopUp(AScreenPt.X, AScreenPt.Y);
end;

function TTyCustomTitleBar.ShowWindowMenu: Boolean;
var
  m: TPopupMenu;
begin
  Result := False;
  if InDesigner then Exit;
  m := WindowMenu;
  if m = nil then Exit;
  PopupWindowMenu(m, WindowMenuAnchor);
  Result := True;
end;

function TTyCustomTitleBar.HostChildAt(const APt: TPoint): Boolean;
var
  c: TControl;
  childPoint: TPoint;
begin
  c := ControlAtPos(APt, [capfAllowWinControls, capfOnlyWinControls, capfAllowDisabled,
    capfRecursive]);
  if (c = nil) or (c = FMinButton) or (c = FMaxButton) or (c = FCloseButton) then Exit(False);
  if c is TTyCustomTabStrip then
  begin
    childPoint := c.ScreenToClient(ClientToScreen(APt));
    if TTyTabStripContextAccess(c).TitleBarHandlesContextAt(Self, childPoint) then Exit(False);
  end;
  Result := True;
end;

function TTyCustomTitleBar.HostChildHasFocus: Boolean;
var
  f: TCustomForm;
  c: TControl;
begin
  Result := False;
  f := GetParentForm(Self);
  if f = nil then Exit;
  c := f.ActiveControl;
  while (c <> nil) and (c.Parent <> Self) do c := c.Parent;
  Result := (c <> nil) and (c <> FMinButton) and (c <> FMaxButton) and (c <> FCloseButton);
end;

procedure TTyCustomTitleBar.DoContextPopup(MousePos: TPoint; var Handled: Boolean);
var
  m: TPopupMenu;
  keyboard: Boolean;
  pt: TPoint;
begin
  inherited DoContextPopup(MousePos, Handled);   // the user's OnContextPopup speaks first
  if Handled or InDesigner then Exit;
  if PopupMenu <> nil then Exit;                 // LCL pops the user's own menu right after this
  keyboard := (MousePos.X = -1) and (MousePos.Y = -1);   // the menu key (control.inc:2480)
  if (not keyboard) and HostChildAt(MousePos) then Exit;
  { The menu key goes to the focused control and bubbles up from there, so here it came from
    a control the host put on the bar -- the same rule as a right-click on one. }
  if keyboard and HostChildHasFocus then Exit;
  m := WindowMenu;
  if m = nil then Exit;
  if keyboard then pt := WindowMenuAnchor else pt := ClientToScreen(MousePos);
  PopupWindowMenu(m, pt);
  Handled := True;
end;

procedure TTyCustomTitleBar.WindowMenuRestoreClick(Sender: TObject);
begin
  { Only reachable while maximized (the item is disabled otherwise), when the max button IS
    the restore button. }
  if FMaxButton <> nil then FMaxButton.Click;
end;

procedure TTyCustomTitleBar.WindowMenuMinimizeClick(Sender: TObject);
begin
  if FMinButton <> nil then FMinButton.Click;
end;

procedure TTyCustomTitleBar.WindowMenuMaximizeClick(Sender: TObject);
begin
  if FMaxButton <> nil then FMaxButton.Click;
end;

procedure TTyCustomTitleBar.WindowMenuCloseClick(Sender: TObject);
begin
  if FCloseButton <> nil then FCloseButton.Click;
end;

procedure TTyCustomTitleBar.Paint;
begin
  // Re-apply the (theme-metric) button width on every repaint, so switching to a skin that sets
  // --caption-button-width resizes the caption buttons live. LayoutButtons no-ops when the bounds
  // are already correct, so a normal repaint costs a var lookup + three unchanged SetBounds.
  LayoutButtons;
  RenderTo(Canvas, ClientRect, Font.PixelsPerInch);
end;

procedure TTyCustomTitleBar.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  {$IFDEF LCLWin32}
  // Top-edge resize hot-zone: the bar sits flush at the window top (no NC strip there — that
  // would be an ugly thick frame), so the OS can't resize from the top edge. Grab the top
  // FBorderZone px ourselves and hand a NATIVE top-resize to the OS instead of starting a drag.
  // The ENGINE's form, not GetParentForm (the topmost form): on a form embedded in another
  // (#314) that was the host window -- though FormResizable already answers False there.
  if (Button = mbLeft) and OnTopEdge(Y) then
  begin
    FIconPressed := False;   // this press is not the icon's: the DblClick after it is the bar's
    TyNcBeginTopResize(ActionEngine.Form);
    Exit;
  end;
  {$ENDIF}
  { #9. The icon is not part of the drag band: a click opens the window menu and the second
    press of a double-click closes the window, as on a native caption. Neither arms the drag. }
  FIconPressed := (Button = mbLeft) and FShowIcon and not InDesigner
    and not (ftrSystemButtons in TyFrameTraits) and (EffectiveIcon <> nil)
    and PtInRect(CaptionLayout.Icon, Point(X, Y));
  inherited MouseDown(Button, Shift, X, Y);
  if FIconPressed then
  begin
    if ssDouble in Shift then
    begin
      if ActionBar.CanCloseNow then ActionBar.WindowMenuCloseClick(Self);
    end
    else if not WindowMenuJustShown(WindowMenu) then
      ShowWindowMenu;   // with the menu up, the click on the icon only closes it
    Exit;
  end;
  if ActionEngine <> nil then
    ActionEngine.TitleBarMouseDown(Button, Shift, X, Y);
end;

procedure TTyCustomTitleBar.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);
  {$IFDEF LCLWin32}
  // Show the N-S resize cursor over the top hot-zone (matches the MouseDown top-resize above).
  TyLendCursor(Self, FTopEdgeCursor, OnTopEdge(Y), crSizeNS);   { #154: the bar's own Cursor given back off the zone }
  {$ENDIF}
  if ActionEngine <> nil then
    ActionEngine.TitleBarMouseMove(Shift, X, Y);
end;

procedure TTyCustomTitleBar.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  if ActionEngine <> nil then
    ActionEngine.TitleBarMouseUp(Button, Shift, X, Y);
end;

procedure TTyCustomTitleBar.DblClick;
begin
  inherited DblClick;
  if FIconPressed then Exit;   // the icon's double-click closed the window in MouseDown
  if ActionEngine = nil then Exit;
  {$IFDEF LCLWin32}
  // A native maximize must release capture on the actual originating control.
  if GetCaptureControl = Self then SetCaptureControl(nil);
  {$ENDIF}
  ActionEngine.TitleBarDblClick;
end;

procedure TTyCustomTitleBar.CMBiDiModeChanged(var Message: TLMessage);
begin
  inherited;         // LCL invalidates, tells the children, and calls AdjustSize
  LayoutButtons;     // and then the caption buttons have to actually change sides
end;
