{ tyControls.Form, part of the unit's implementation (an include file, not a unit of its own):
  the standalone helper routines -- hit testing, edge zones, caption-button layout, the window
  menu's state, metrics. Included by tyControls.Form.pas; the declarations stay there. }

function TyTitleBarHeightFor(AController: TTyCustomStyleController): Integer;
begin
  Result := TyDensityMetric(AController, TyTitleBarClassicHeight, '--titlebar-height');
end;

function TyHitTestBorder(const AClient: TRect; const APt: TPoint; AZone: Integer): TTyBorderHit;
var
  OnLeft, OnRight, OnTop, OnBottom: Boolean;
begin
  Result := bhNone;
  if AZone <= 0 then
    Exit;
  if (APt.X < AClient.Left) or (APt.X >= AClient.Right) or
     (APt.Y < AClient.Top) or (APt.Y >= AClient.Bottom) then
    Exit;
  OnLeft := APt.X < (AClient.Left + AZone);
  OnRight := APt.X >= (AClient.Right - AZone);
  OnTop := APt.Y < (AClient.Top + AZone);
  OnBottom := APt.Y >= (AClient.Bottom - AZone);
  if OnTop and OnLeft then
    Result := bhTopLeft
  else if OnTop and OnRight then
    Result := bhTopRight
  else if OnBottom and OnLeft then
    Result := bhBottomLeft
  else if OnBottom and OnRight then
    Result := bhBottomRight
  else if OnLeft then
    Result := bhLeft
  else if OnRight then
    Result := bhRight
  else if OnTop then
    Result := bhTop
  else if OnBottom then
    Result := bhBottom
  else
    Result := bhNone;
end;

function TyResizeHitFor(AResizable: Boolean; const AClient: TRect;
  const APt: TPoint; AZone: Integer): TTyBorderHit;
begin
  if not AResizable then
    Result := bhNone
  else
    Result := TyHitTestBorder(AClient, APt, AZone);
end;

function TyResolveCaptionButtons(ABorderIcons: TBorderIcons; AResizable: Boolean): TTyCaptionButtonFlags;
begin
  Result := [];
  if biSystemMenu in ABorderIcons then Include(Result, cbfClose);
  if biMinimize in ABorderIcons then Include(Result, cbfMinimize);
  if (biMaximize in ABorderIcons) and AResizable then Include(Result, cbfMaximize);
end;

function TyOfferedCaptionButtons(ABorderIcons: TBorderIcons;
  AResizable, AEmbedded: Boolean): TTyCaptionButtonFlags;
begin
  Result := TyResolveCaptionButtons(ABorderIcons, AResizable);
  if AEmbedded then Result := Result * [cbfClose];
end;

function TyFormIsDesigning(AForm: TCustomForm): Boolean;
begin
  { Lazarus's docked designer briefly clears csDesigning on the root when parenting
    or resizing it. That form keeps csDesignInstance throughout the update. }
  Result := AForm.ComponentState * [csDesigning, csDesignInstance] <> [];
end;

function TyFormIsEmbedded(AForm: TCustomForm): Boolean;
begin
  Result := (AForm <> nil) and not TyFormIsDesigning(AForm)
    and ((AForm.Parent <> nil) or (AForm.ParentWindow <> 0));
end;

function TyCaptionLayoutFor(AShowMin, AShowMax, AShowClose: Boolean;
  ABarWidth, ABarHeight, AButtonWidthPx, AMarginXPx, AMarginYPx, AGapPx,
  ALeadPadPx: Integer; ARightToLeft: Boolean): TTyCaptionLayout;
begin
  Result := TyTitleBarLayoutFor(AShowMin, AShowMax, AShowClose, ABarWidth, ABarHeight,
    AButtonWidthPx, AMarginXPx, AMarginYPx, AGapPx, ALeadPadPx, 0, 0, ARightToLeft);
end;

function TyWindowMenuStateFor(ACanMinimize, ACanMaximize, ACanClose,
  AMaximized: Boolean): TTyWindowMenuState;
var
  sizing: Boolean;
begin
  Result := Default(TTyWindowMenuState);
  sizing := ACanMinimize or ACanMaximize or AMaximized;
  Result.RestoreVisible := sizing;
  Result.MinimizeVisible := sizing;
  Result.MaximizeVisible := sizing;
  Result.RestoreEnabled := AMaximized;
  Result.MinimizeEnabled := ACanMinimize;
  Result.MaximizeEnabled := ACanMaximize and not AMaximized;
  Result.CloseVisible := ACanClose;
end;

function TyIsWindowMenuKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := (AKey = VK_SPACE) and (AShift * [ssShift, ssCtrl, ssAlt, ssMeta] = [ssAlt]);
end;

function TyTitleBarLayoutFor(AShowMin, AShowMax, AShowClose: Boolean;
  ABarWidth, ABarHeight, AButtonWidthPx, AMarginXPx, AMarginYPx, AGapPx,
  ALeadPadPx, AIconPx, AIconGapPx: Integer; ARightToLeft: Boolean): TTyCaptionLayout;
begin
  Result := TySystemTitleBarLayoutFor(AShowMin, AShowMax, AShowClose, ABarWidth, ABarHeight,
    AButtonWidthPx, AMarginXPx, AMarginYPx, AGapPx, ALeadPadPx, AIconPx, AIconGapPx, 0, 0, 0,
    ARightToLeft);
end;

function TySystemCaptionLayoutFor(AShowMin, AShowMax, AShowClose: Boolean;
  ABarWidth, ABarHeight, AButtonWidthPx, AMarginXPx, AMarginYPx, AGapPx,
  ALeadPadPx, ASystemWidthPx, ASystemHeightPx, ASystemInsetPx: Integer;
  ARightToLeft: Boolean): TTyCaptionLayout;
begin
  Result := TySystemTitleBarLayoutFor(AShowMin, AShowMax, AShowClose, ABarWidth, ABarHeight,
    AButtonWidthPx, AMarginXPx, AMarginYPx, AGapPx, ALeadPadPx, 0, 0, ASystemWidthPx,
    ASystemHeightPx, ASystemInsetPx, ARightToLeft);
end;

function TySystemTitleBarLayoutFor(AShowMin, AShowMax, AShowClose: Boolean;
  ABarWidth, ABarHeight, AButtonWidthPx, AMarginXPx, AMarginYPx, AGapPx,
  ALeadPadPx, AIconPx, AIconGapPx, ASystemWidthPx, ASystemHeightPx, ASystemInsetPx: Integer;
  ARightToLeft: Boolean): TTyCaptionLayout;
var
  n, h, y, x, span, lead, s, m, sy: Integer;
  bar: TRect;

  { One slot, taken off the running x. The cluster PACKS: a hidden button consumes neither a
    slot nor a gap, so hiding the middle one slides the outer two together. }
  function TakeSlot(var AX: Integer): TRect;
  begin
    Dec(AX, AButtonWidthPx);
    Result := Rect(AX, y, AX + AButtonWidthPx, y + h);
    Dec(AX, AGapPx);
  end;

begin
  Result := Default(TTyCaptionLayout);
  h := ABarHeight - 2 * AMarginYPx;   // inset top+bottom by the vertical margin (0 = full height)
  if h < 1 then h := ABarHeight;
  y := AMarginYPx;
  { Always packed left-to-right first, close outermost; the mirror at the bottom turns that into
    the right-to-left picture in one step. }
  x := ABarWidth - AMarginXPx;
  if AShowClose then Result.CloseBtn := TakeSlot(x);
  if AShowMax   then Result.MaxBtn   := TakeSlot(x);
  if AShowMin   then Result.MinBtn   := TakeSlot(x);

  n := Ord(AShowMin) + Ord(AShowMax) + Ord(AShowClose);
  if n = 0 then
    span := 0                          // no buttons -> no reserved strip at all
  else
    // both margins + N buttons + (N-1) gaps: the left margin is the caption's gap before the group
    span := 2 * AMarginXPx + n * AButtonWidthPx + (n - 1) * AGapPx;
  Result.Band := Rect(ABarWidth - span, 0, ABarWidth, ABarHeight);
  { The reading start, in order: the system's button group with a margin either side (when the
    platform draws one), the lead pad, the icon and its gap, then the content zone. With neither
    slot this is the old single statement, to the pixel. }
  lead := ALeadPadPx;
  if ASystemWidthPx > 0 then
  begin
    m := AMarginXPx;
    if m < ASystemInsetPx then m := ASystemInsetPx;
    sy := (ABarHeight - ASystemHeightPx) div 2;
    if sy < 0 then sy := 0;
    Result.SystemButtons := Rect(m, sy, m + ASystemWidthPx, sy + ASystemHeightPx);
    lead := m + ASystemWidthPx + m + ALeadPadPx;
  end;
  if AIconPx > 0 then
  begin
    s := AIconPx;
    if s > ABarHeight then s := ABarHeight;   // never taller than the bar
    if s < 0 then s := 0;
    y := (ABarHeight - s) div 2;
    Result.Icon := Rect(lead, y, lead + s, y + s);
    lead := lead + s + AIconGapPx;
  end;
  Result.Content := Rect(lead, 0, ABarWidth - span, ABarHeight);
  if Result.Content.Right < Result.Content.Left then
    Result.Content.Right := Result.Content.Left;

  { MIRROR once, at the end, through LCL's own five-liner (controls.pp:2966) -- and over EVERY
    rect in the record, so the cluster, the strip it reserves and the zone left for the caption
    cannot end up on different sides of the bar. This one statement is the whole mirror: the
    side, the internal order, the margins and the gaps all follow from it. }
  if ARightToLeft then
  begin
    bar := Rect(0, 0, ABarWidth, 0);
    Result.MinBtn   := BidiFlipRect(Result.MinBtn, bar, True);
    Result.MaxBtn   := BidiFlipRect(Result.MaxBtn, bar, True);
    Result.CloseBtn := BidiFlipRect(Result.CloseBtn, bar, True);
    Result.Band     := BidiFlipRect(Result.Band, bar, True);
    Result.Content  := BidiFlipRect(Result.Content, bar, True);
    if not IsRectEmpty(Result.Icon) then
      Result.Icon   := BidiFlipRect(Result.Icon, bar, True);
    Result.SystemButtons := BidiFlipRect(Result.SystemButtons, bar, True);
  end;
end;

function TyResizeGutterRect(const AClient: TRect; AZone: Integer;
  AResizable, AMaximized, ANeedsGutter: Boolean): TRect;
begin
  Result := AClient;
  if ANeedsGutter and AResizable and not AMaximized then
  begin
    Inc(Result.Left, AZone);
    Inc(Result.Top, AZone);
    Dec(Result.Right, AZone);
    Dec(Result.Bottom, AZone);
    // A tiny client must not invert: clamp the far edges to the near ones.
    if Result.Right < Result.Left then Result.Right := Result.Left;
    if Result.Bottom < Result.Top then Result.Bottom := Result.Top;
  end;
end;

function TyEdgeZoneEffect(AZone: Integer; AMode: TTyEdgeZoneMode): TTyEdgeZoneEffect;
begin
  Result := Default(TTyEdgeZoneEffect);
  { The edges are the widgetset's whenever it keeps a zone at all -- also while none is wanted
    (maximized, fixed): the client's own edges are never for resizing then either. }
  Result.ByWidgetset := AMode <> ezmNone;
  Result.Gutter := (AZone > 0) and (AMode = ezmNone);
  if (AZone > 0) and (AMode = ezmOutsideClient) then
    Result.ClientInset := AZone;
end;

function TyResizeEdgeZone(AZone: Integer; AResizable, AMaximized, ARolledUp, AFullScreen: Boolean): Integer;
begin
  if AResizable and not (AMaximized or ARolledUp or AFullScreen) and (AZone > 0) then
    Result := AZone
  else
    Result := 0;
end;

function TyFormEdgeZone(AZone: Integer; AResizable, AMaximized, ARolledUp, AFullScreen,
  AEmbedded: Boolean): Integer;
begin
  if AEmbedded then
    Result := 0
  else
    Result := TyResizeEdgeZone(AZone, AResizable, AMaximized, ARolledUp, AFullScreen);
end;

function TyBorderHitEdges(AHit: TTyBorderHit): TTyWindowEdges;
begin
  case AHit of
    bhLeft: Result := [tweLeft];
    bhTop: Result := [tweTop];
    bhRight: Result := [tweRight];
    bhBottom: Result := [tweBottom];
    bhTopLeft: Result := [tweTop, tweLeft];
    bhTopRight: Result := [tweTop, tweRight];
    bhBottomLeft: Result := [tweBottom, tweLeft];
    bhBottomRight: Result := [tweBottom, tweRight];
  else
    Result := [];
  end;
end;

function TyEdgeResizeBounds(const AStart: TRect; AHit: TTyBorderHit; ADX, ADY,
  AMinWidth, AMinHeight: Integer): TRect;
var
  edges: TTyWindowEdges;
begin
  Result := AStart;
  edges := TyBorderHitEdges(AHit);
  if tweLeft in edges then Inc(Result.Left, ADX);
  if tweRight in edges then Inc(Result.Right, ADX);
  if tweTop in edges then Inc(Result.Top, ADY);
  if tweBottom in edges then Inc(Result.Bottom, ADY);
  if Result.Right - Result.Left < AMinWidth then
  begin
    if tweLeft in edges then
      Result.Left := Result.Right - AMinWidth
    else
      Result.Right := Result.Left + AMinWidth;
  end;
  if Result.Bottom - Result.Top < AMinHeight then
  begin
    if tweTop in edges then
      Result.Top := Result.Bottom - AMinHeight
    else
      Result.Bottom := Result.Top + AMinHeight;
  end;
end;

function TyEdgePassthrough(const ASurface: TRect; const APt: TPoint;
  AZone: Integer; AEnabled: Boolean): Boolean;
begin
  // The form's own mapper asks the same function, so the two agree on every pixel.
  Result := AEnabled and (TyHitTestBorder(ASurface, APt, AZone) <> bhNone);
end;

function TyNcHitTest(const AWinRect: TRect; const APt: TPoint;
  AZone, ACaptionH: Integer; AResizable: Boolean): Integer;
var
  Hit: TTyBorderHit;
begin
  // Edge zones first (the top edge must win over the caption band). TyResizeHitFor folds in
  // the Resizable gate, so a fixed window never yields an edge/corner code.
  Hit := TyResizeHitFor(AResizable, AWinRect, APt, AZone);
  case Hit of
    bhLeft:        Exit(TyHTLEFT);
    bhRight:       Exit(TyHTRIGHT);
    bhTop:         Exit(TyHTTOP);
    bhBottom:      Exit(TyHTBOTTOM);
    bhTopLeft:     Exit(TyHTTOPLEFT);
    bhTopRight:    Exit(TyHTTOPRIGHT);
    bhBottomLeft:  Exit(TyHTBOTTOMLEFT);
    bhBottomRight: Exit(TyHTBOTTOMRIGHT);
  end;
  // Not on a resize edge: the title-bar drag band (when a bar is associated -> ACaptionH>0),
  // else plain client. APt is window-relative, so the band is [AWinRect.Top .. +ACaptionH).
  if (ACaptionH > 0) and (APt.Y >= AWinRect.Top) and (APt.Y < AWinRect.Top + ACaptionH) then
    Result := TyHTCAPTION
  else
    Result := TyHTCLIENT;
end;

function TyResolveNcHit(ADefHit: Integer; const AWinRect: TRect; const APt: TPoint;
  AZone, ACaptionH: Integer; AResizable, AMaximized: Boolean): Integer;
var
  Sizable: Boolean;
begin
  // A maximized window has no sizing border (and a fixed one never had any), so in both cases
  // the OS's frame codes are dropped and the mapper runs with resizing off — leaving the caption
  // band and plain client, which is exactly what a maximized/fixed window should report.
  Sizable := AResizable and not AMaximized;
  if Sizable and (ADefHit >= TyHTLEFT) and (ADefHit <= TyHTBOTTOMRIGHT) then
    Exit(ADefHit);
  Result := TyNcHitTest(AWinRect, APt, AZone, ACaptionH, Sizable);
end;

function TyResizeCursor(AHit: TTyBorderHit): TCursor;
begin
  case AHit of
    bhLeft, bhRight: Result := crSizeWE;
    bhTop, bhBottom: Result := crSizeNS;
    bhTopLeft, bhBottomRight: Result := crSizeNWSE;
    bhTopRight, bhBottomLeft: Result := crSizeNESW;
  else
    Result := crDefault;
  end;
end;

function TyMaximizedBounds(const AWorkArea: TRect): TRect;
begin
  Result.Left := AWorkArea.Left;
  Result.Top := AWorkArea.Top;
  Result.Right := AWorkArea.Right;
  Result.Bottom := AWorkArea.Bottom;
end;

function TyRestoreDragBounds(const AMaxBounds, ANormalBounds: TRect; const ACursor: TPoint): TRect;
var
  W, H, MaxW, GripX: Integer;
begin
  W := ANormalBounds.Right - ANormalBounds.Left;
  H := ANormalBounds.Bottom - ANormalBounds.Top;
  MaxW := AMaxBounds.Right - AMaxBounds.Left;
  // No usable saved size (never maximized through the engine, or a zeroed rect): half the
  // maximized window is a sane, always-visible fallback.
  if W <= 0 then W := MaxW div 2;
  if H <= 0 then H := (AMaxBounds.Bottom - AMaxBounds.Top) div 2;
  if MaxW > 0 then
    GripX := ((ACursor.X - AMaxBounds.Left) * W) div MaxW
  else
    GripX := W div 2;   // degenerate maximized rect: centre the window on the pointer
  // Keep the pointer INSIDE the restored window even if it sat outside the maximized rect.
  if GripX < 0 then GripX := 0;
  if GripX > W then GripX := W;
  Result.Left := ACursor.X - GripX;
  // Vertically the pointer keeps its offset from the top edge, so it stays on the title bar:
  // the restored top is simply the maximized top.
  Result.Top := AMaxBounds.Top;
  Result.Right := Result.Left + W;
  Result.Bottom := Result.Top + H;
end;

function TyRescaleChromeMetric(AValue, AFromPPI, AToPPI: Integer): Integer;
begin
  if AFromPPI <= 0 then
  begin
    Result := AValue;
    Exit;
  end;
  Result := (AValue * AToPPI + AFromPPI div 2) div AFromPPI;
end;

function TyTitleBarDeviceHeight(AForm: TCustomForm; ABar: TTyCustomTitleBar; APPI: Integer): Integer;
{ a6256. The title bar's height in DEVICE px at APPI, derived from PPI-independent inputs
  only: either the height the host pinned (remembered as logical px) or the active theme's
  --titlebar-height under the current density. Because the answer is a pure function of
  (pin-or-metric, APPI), applying it twice is the same as applying it once and 96->250->96
  lands back on the 96 value exactly. That is the whole cure for "the layout is broken
  forever": nothing accumulates. }
var logical: Integer;
begin
  logical := 0;
  if (AForm is TTyForm) and TTyForm(AForm).FTitleHeightExplicit then
    logical := TTyForm(AForm).FTitleHeightLogical;
  if logical <= 0 then
    logical := TyTitleBarHeightFor(ABar.ActiveController);
  if APPI <= 0 then APPI := 96;
  Result := MulDiv(logical, APPI, 96);
end;
