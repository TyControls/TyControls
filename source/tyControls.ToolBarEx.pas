unit tyControls.ToolBarEx;
{$mode objfpc}{$H+}

{ TTyToolBarEx — a tool bar (on TTyCustomToolBar, so no TTyToolBar descendant since 4.0) that
  adds an OVERFLOW chevron.

  When the bar is NOT wrapping (Wrapable = False) and its tool buttons are wider than
  the bar, the trailing buttons that don't fit are hidden and a "»" chevron button
  (csNoDesignVisible, docked at the right edge) appears. Clicking it opens a
  TTyPopupSurface hosting those overflow buttons in a vertical stack; picking one still
  fires its own OnClick (the button is only re-parented, never re-created).

  On resize the overflow set is recomputed (via the pure TyToolbarOverflowCount solver,
  which mirrors the ribbon's TyRibbonOverflowCount style) and the chevron is shown/hidden
  automatically — there is no published toggle for it.

  Wrapable = True behaves EXACTLY like the base TTyToolBar (the chevron path is skipped
  entirely and the base wrapping layout runs); only the non-wrapping overflow path is new.

  The fit decision + the which-buttons-are-hidden set are the pure/thin-shell seam that is
  headless-unit-tested; the on-screen popup adopt/show + click routing need a real machine. }

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, LCLType, Forms,
  tyControls.Base, tyControls.Button, tyControls.GlyphButtons, tyControls.Painter,
  tyControls.StrConsts, tyControls.PopupSurface, tyControls.ToolBar;

type
  { A tool in the open flyout, and what it was on the bar. }
  TTyFlyoutTool = record
    Control: TControl;
    Click: TNotifyEvent;   // its own OnClick: in the flyout it is wrapped, to dismiss that
    Index: Integer;        // its place among the bar's controls, which is the order of the tools
    Width: Integer;        // its width on the bar, and the one the flyout gave it
    Given: Integer;
  end;

  TTyCustomToolBarEx = class(TTyCustomToolBar)
  private
    FMoreBtn: TTyGlyphButton;            // the overflow chevron, drawn as a vector glyph
    FPopup: TTyPopupSurface;             // hosts the overflow buttons while open
    FOverflow: array of TControl;        // the buttons currently hidden into the overflow set
    FPopupItems: array of TTyFlyoutTool; // authoritative copy of the buttons adopted into the OPEN
                                         // flyout — restore (PopupClosed/Destroy) uses THIS, not the
                                         // FOverflow that relayouts rebuild underneath us
    FInExLayout: Boolean;                // re-entrancy guard for the overflow relayout
    FPopupOpen: Boolean;                 // flyout is open/opening: freeze the fit-relayout so the
                                         // reparent-into-popup pass can't rebuild FOverflow mid-loop
    FGone: PBoolean;                     // #770: set when the bar is freed while a tool's OnClick runs
    procedure EnsureMoreButton;
    procedure MoreClick(Sender: TObject);
    procedure PopupItemClick(Sender: TObject);
    procedure DeferredClosePopup(Data: PtrInt);
    procedure PopupClosed(Sender: TObject);
    procedure ClearOverflow;
    function ChevronWidthPx: Integer;
    function IsInternalChild(AControl: TControl): Boolean;
  protected
    { The overflow flyout, made on first use. Protected so that a test reaches it without
      putting a window on the screen. }
    function EnsureFlyout: TTyPopupSurface;
    procedure AlignControls(AControl: TControl; var ARect: TRect); override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { The count of buttons currently pushed into the overflow popup (0 = all fit / the bar
      is wrapping). Exposed for tests + host code that wants to reflect the overflow state. }
    function OverflowCount: Integer;
    { True when the "»" chevron is currently shown. }
    function OverflowVisible: Boolean;
    { #231: the chevron is a part of the bar, not one of its tools -- it keeps the size it
      takes from its cell, whatever --toolbar-icon-size says. }
    function HostGlyphSize(AFor: TControl): Integer; override;
    { The height of one item of the overflow flyout, device px: ButtonHeight, or the
      comfortable height of the tallest overflowed tool when that is more (#241). }
    function FlyoutItemHeight: Integer;
    { #108: the value the constructor sets, so the designer can store the other ones. }
    property Wrapable default False;
  end;

  { TTyToolBarEx publishes TTyCustomToolBarEx's properties; everything lives in TTyCustomToolBarEx. }
  TTyToolBarEx = class(TTyCustomToolBarEx)
  published
    property Version;
    property Enabled;
    property Visible;
    property Font;
    property ShowHint;
    property TabOrder;
    property TabStop;
    property OnClick;
    property OnDblClick;
    property OnMouseDown;
    property OnMouseUp;
    property OnMouseMove;
    property OnMouseEnter;
    property OnMouseLeave;
    property OnMouseWheel;
    property OnMouseWheelUp;
    property OnMouseWheelDown;
    property OnContextPopup;
    property OnResize;
    property OnChangeBounds;
    property AutoSize;
    property BorderWidth;
    property ChildSizing;
    property DragMode;
    property DragKind;
    property DragCursor;
    property OnDragOver;
    property OnDragDrop;
    property OnStartDrag;
    property OnEndDrag;
    property OnMouseWheelHorz;
    property OnMouseWheelLeft;
    property OnMouseWheelRight;
    property OnShowHint;
    property PopupMenu;
    property Constraints;
    property BorderSpacing;
    property ParentShowHint;
    property Action;
    property OnPaint;
    property OnKeyDown;
    property OnKeyUp;
    property OnKeyPress;
    property OnUTF8KeyPress;
    property OnEnter;
    property OnExit;
    property OnEditingDone;
    property StyleClass;
    property StyleOverride;
    property Controller;
    property ButtonHeight;
    property ButtonWidth;
    property ButtonSpacing;
    property DropDownWidth;
    property Indent;
    property List;
    property Wrapable;
    property ShowCaptions;
    property Display;
    property IconSize;
    property Flat;
    property Images;
    property HotImages;
    property DisabledImages;
    property Align;
    property Anchors;
    property OnPaintButton;
  end;

{ Pure overflow decision (device px, left-to-right): given each lead button's width and the
  available bar width, return how many LEADING buttons fit before the "»" chevron is needed.
  When every button fits (their total <= AAvailPx) the result is Length(AButtonWidths) and NO
  chevron is required. Otherwise the chevron (AChevronW wide) is reserved at the right and the
  result is how many lead buttons fit in the remaining space — ALWAYS at least 1 (the first
  button shows even if it alone overflows). Headless-testable; mirrors TyRibbonOverflowCount. }
function TyToolbarOverflowCount(const AButtonWidths: array of Integer;
  AAvailPx, AChevronW: Integer): Integer;

implementation

uses
  Menus,   // ActivePopupMenu
  tyControls.Popover;

// ---------------------------------------------------------------------------
// Pure fit decision
// ---------------------------------------------------------------------------
function TyToolbarOverflowCount(const AButtonWidths: array of Integer;
  AAvailPx, AChevronW: Integer): Integer;
var
  n, i, total, avail: Integer;
begin
  n := Length(AButtonWidths);
  if n = 0 then Exit(0);
  if AChevronW < 0 then AChevronW := 0;

  // Everything fits with no chevron?
  total := 0;
  for i := 0 to n - 1 do Inc(total, AButtonWidths[i]);
  if total <= AAvailPx then Exit(n);

  // Overflowing: reserve the chevron on the right, then count the lead buttons that fit in
  // the remaining space. Always show at least the first button.
  avail := AAvailPx - AChevronW;
  Result := 0;
  total := 0;
  for i := 0 to n - 1 do
  begin
    if (Result > 0) and (total + AButtonWidths[i] > avail) then Exit;
    Inc(total, AButtonWidths[i]);
    Inc(Result);
  end;
end;

// ===========================================================================
// The overflow flyout
// ===========================================================================
type
  { The tools moved into the flyout are still the bar's tools, and a glyph button asks its
    PARENT for the icon size (ITyGlyphSizeHost) -- so the flyout answers with the bar's.
    Without this a tool lost --toolbar-icon-size for as long as it sat in the flyout (#231). }
  TTyToolFlyout = class(TTyPopupSurface, ITyGlyphSizeHost, ITyGlyphDisplayHost, ITyGlyphColumnHost)
  private
    FBar: TTyCustomToolBar;
  public
    function HostGlyphSize(AFor: TControl): Integer;
    { #234: and with the bar's word on text only. }
    function HostHidesGlyph(AFor: TControl): Boolean;
    { #650: the tools stand under each other, all as wide as the widest. }
    function HostLinesUpGlyphs(AFor: TControl): Boolean;
  end;

function TTyToolFlyout.HostHidesGlyph(AFor: TControl): Boolean;
begin
  Result := (FBar <> nil) and FBar.HostHidesGlyph(AFor);
end;

function TTyToolFlyout.HostLinesUpGlyphs(AFor: TControl): Boolean;
begin
  Result := True;
end;

function TTyToolFlyout.HostGlyphSize(AFor: TControl): Integer;
begin
  if FBar <> nil then
    Result := FBar.HostGlyphSize(AFor)
  else
    Result := 0;
end;

// ===========================================================================
// TTyCustomToolBarEx
// ===========================================================================
constructor TTyCustomToolBarEx.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Overflow is the differentiator, so default to the non-wrapping mode where it applies.
  Wrapable := False;
end;

destructor TTyCustomToolBarEx.Destroy;
var i: Integer;
begin
  if FGone <> nil then FGone^ := True;
  Application.RemoveAsyncCalls(Self);   // drop any queued DeferredClosePopup before we go
  // If we're freed while the overflow popup is still open, its adopted buttons (form-owned but
  // re-parented INTO the popup) would be left orphaned: freeing the popup only un-parents them
  // (Parent := nil) — it neither frees them (the form owns them) nor restores them, and the
  // normal PopupClosed restore is skipped under csDestroying. Re-home them to OUR parent (the
  // surviving container) first so they stay reachable/freeable and never dangle invisible.
  if (FPopup <> nil) and FPopup.Visible and (Parent <> nil) then
    for i := 0 to High(FPopupItems) do
      if FPopupItems[i].Control <> nil then
      begin
        if FPopupItems[i].Control is TTyCustomButton then
          TTyCustomButton(FPopupItems[i].Control).OnClick := FPopupItems[i].Click;
        FPopupItems[i].Control.Parent := Parent;
        FPopupItems[i].Control.Visible := False;   // they were hidden overflow — don't leave strays showing
      end;
  FreeAndNil(FPopup);
  inherited Destroy;
end;

function TTyCustomToolBarEx.ChevronWidthPx: Integer;
begin
  // The chevron's cell width in DEVICE px, as its name says: 30 logical, a compact fixed
  // cell like the ribbon's "more" button. It used to be the bare 30, on the grounds that
  // the layout "matches device px at PPI 96" -- which is the only PPI it matched at.
  Result := MulDiv(30, LayoutPPI, 96);
end;

function TTyCustomToolBarEx.IsInternalChild(AControl: TControl): Boolean;
begin
  Result := (AControl <> nil) and (AControl = FMoreBtn);
end;

function TTyCustomToolBarEx.HostGlyphSize(AFor: TControl): Integer;
begin
  if IsInternalChild(AFor) then
    Result := 0
  else
    Result := inherited HostGlyphSize(AFor);
end;

function TTyCustomToolBarEx.FlyoutItemHeight: Integer;
var
  i: Integer;
begin
  Result := MulDiv(ButtonHeight, LayoutPPI, 96);
  for i := 0 to High(FOverflow) do
    if (FOverflow[i] <> nil) and (TyComfortableHeight(FOverflow[i]) > Result) then
      Result := TyComfortableHeight(FOverflow[i]);
end;

function TTyCustomToolBarEx.EnsureFlyout: TTyPopupSurface;
begin
  if FPopup = nil then
  begin
    FPopup := TTyToolFlyout.CreateNew(Self);
    TTyToolFlyout(FPopup).FBar := Self;
    FPopup.StyleKey := 'TyToolBar';          // reuse the bar's themed surface/border
    FPopup.OnPopupClose := @PopupClosed;
  end;
  Result := FPopup;
end;

procedure TTyCustomToolBarEx.EnsureMoreButton;
begin
  if FMoreBtn <> nil then Exit;
  FMoreBtn := TTyGlyphButton.Create(Self);  // owned by Self -> freed with the bar
  FMoreBtn.Parent := Self;
  // Not a tab stop: this chevron only exists while the bar overflows, and a stop that
  // appears and disappears with the window width is worse than no stop at all. (TTyButton
  // is a tab stop by default; the bar's own speed buttons are not either.)
  FMoreBtn.TabStop := False;
  { A DRAWN chevron, not the '»' character: the vector glyph paints identically on every
    widgetset, whereas the non-ASCII '»' fell back to an unrecognisable glyph in the Qt font
    (the ASCII button captions were fine). }
  FMoreBtn.ShowCaption := False;
  FMoreBtn.GlyphKind := tgChevronRight;
  FMoreBtn.Hint := rsToolBarMoreCommands;
  FMoreBtn.ShowHint := True;
  FMoreBtn.StyleClass := 'ghost';            // match the flat toolbar look
  FMoreBtn.OnClick := @MoreClick;
  // Internal helper: keep it out of the IDE designer's child list.
  FMoreBtn.ControlStyle := FMoreBtn.ControlStyle + [csNoDesignVisible];
  FMoreBtn.Visible := False;
end;

procedure TTyCustomToolBarEx.ClearOverflow;
begin
  SetLength(FOverflow, 0);
end;

procedure TTyCustomToolBarEx.AlignControls(AControl: TControl; var ARect: TRect);
var
  i, j, n, visCount, x, chevW, padY, rowH, rowTop, bottomBorder, newH, limitH: Integer;
  ppi, indentPx, spacingPx, w, h: Integer;
  ours, ownWidth, ownHeight: Boolean;
  kids: array of TControl;
  widths, steps: array of Integer;
  ctl: TControl;
begin
  // Wrapping path is 100% the base behaviour — the chevron is not used.
  if Wrapable then
  begin
    if FMoreBtn <> nil then FMoreBtn.Visible := False;
    { #783: there is no overflow any more, and nobody else shows the tools in it. Those in the flyout
      come back when it closes, and pass here then. A handler may free one, so one by one. }
    if not FPopupOpen then
      while Length(FOverflow) > 0 do
      begin
        ctl := FOverflow[High(FOverflow)];
        SetLength(FOverflow, High(FOverflow));
        ctl.Visible := True;
      end;
    inherited AlignControls(AControl, ARect);
    Exit;
  end;
  // Flyout open/opening: FREEZE the layout. MoreClick sets FPopupOpen BEFORE reparenting the
  // overflow buttons OUT, and each reparent fires AlignControls; doing nothing here keeps the
  // remaining lead buttons AND the chevron exactly where the last closed-state layout put them
  // (no re-flow, no chevron shift), and leaves FOverflow intact for MoreClick's loop.
  if FPopupOpen then Exit;

  if FInExLayout then Exit;
  FInExLayout := True;
  try
    // Collect content children (everything except the chevron) in child order. Our own
    // overflow-hidden buttons remain candidates: they are re-shown below so the fit is
    // re-computed over the FULL set every layout (a wider bar restores hidden buttons).
    SetLength(kids, ControlCount);
    n := 0;
    for i := 0 to ControlCount - 1 do
    begin
      ctl := Controls[i];
      // the chevron is placed by us, not laid out, and a badge with a Target by itself
      if IsInternalChild(ctl) or TyPlacesItself(ctl) then Continue;
      { #176: a child the application hid is not a tool on the bar -- it was counted, took
        its width, and was shown again by the placement below. Only the ones WE hid into the
        overflow come back. }
      if not ctl.Visible then
      begin
        ours := False;
        for j := 0 to High(FOverflow) do
          if FOverflow[j] = ctl then ours := True;
        if not ours then Continue;
      end;
      kids[n] := ctl;
      Inc(n);
    end;
    SetLength(kids, n);
    { #759: LCL sizes no hidden control. One in the overflow with AutoSize gets the size it asks
      for now, or the fit and the row go by the one it had when it was last on the bar. }
    for i := 0 to n - 1 do
      if kids[i].AutoSize and not kids[i].Visible then
      begin
        TyKeepsSize(kids[i], ownWidth, ownHeight);
        if not (ownWidth or ownHeight) then Continue;
        w := 0;
        h := 0;
        kids[i].GetPreferredSize(w, h);
        if not ownWidth then w := kids[i].Width;
        if not ownHeight then h := kids[i].Height;
        kids[i].SetBounds(kids[i].Left, kids[i].Top, w, h);
      end;

    if n = 0 then
    begin
      ClearOverflow;
      if FMoreBtn <> nil then FMoreBtn.Visible := False;
      Exit;
    end;

    // Gather widths + apply ghost/flat. DON'T force Visible:=True here — a hidden overflow
    // button's Width is still valid to measure, and toggling Visible every layout pass (shown
    // here, hidden below) invalidates the preferred size each time and never converges (LCL then
    // aborts with an InvalidatePreferredSize loop). The placement loop below sets each button's
    // FINAL Visible state, which is a no-op once it matches — so the layout settles.
    SetLength(widths, n);
    for i := 0 to n - 1 do
    begin
      { A tbsSeparator / tbsDivider tool button is a SPACE HOLDER: it resolves the
        'TyToolSeparator' key, so the button-family 'ghost' variant would ask the theme for a
        rule no skin defines AND leave a StyleClass on a control the host never styled. The
        base's ApplyToButton skips them for the same reason; this override has its own copy of
        the flat rule and so needs its own copy of the exception. }
      if (kids[i] is TTyCustomButton)
         and not ((kids[i] is TTyCustomToolButton)
                  and (TTyCustomToolButton(kids[i]).Style in [tbsSeparator, tbsDivider])) then
      begin
        { Only manage a class the bar itself put there -- the same rule TTyToolBar's
          ApplyToButton follows. Assigning unconditionally (which is what this did) wiped
          a caller's StyleClass := 'primary' on every relayout, and a relayout runs on any
          metric change, so the styling vanished at an unpredictable moment. The base was
          fixed for this and the Ex subclass, which overrides AlignControls and never calls
          ApplyToButton, kept the old line. }
        if Flat then
        begin
          if TTyCustomButton(kids[i]).StyleClass = '' then
            TTyCustomButton(kids[i]).StyleClass := 'ghost';
        end
        else
          if TTyCustomButton(kids[i]).StyleClass = 'ghost' then
            TTyCustomButton(kids[i]).StyleClass := '';
      end;
    end;
    { The row's height first, then the widths: a button's width floor can depend on its
      height (see TTyToolBar.SettleRowHeight). }
    SettleRowHeight(kids, RowHeightPx(kids));
    { The base bar's ButtonWidth floor, through the base's own arbitration — the overflow
      fit must be decided over the widths the buttons will actually be laid out at, or a
      floored button would be judged to fit by its narrower natural width. With ButtonWidth
      unset this is exactly kids[i].Width. (For a button this pass then HIDES, the recorded
      lend self-heals — see EffectiveToolWidth.) }
    for i := 0 to n - 1 do
      widths[i] := EffectiveToolWidth(kids[i]);

    { The same scaling the base layout does, for the same reason: Indent, ButtonSpacing,
      ButtonHeight and the pad are logical px, the widths and ClientWidth beside them are
      device px. }
    ppi := LayoutPPI;
    indentPx := MulDiv(Indent, ppi, 96);
    spacingPx := MulDiv(ButtonSpacing, ppi, 96);

    chevW := ChevronWidthPx;
    { #233. The fit is decided over what the row really takes. The tools are placed with the
      spacing between them, and the chevron sits an indent in from the right edge; adding up
      the widths alone let the last tool that "fitted" reach under the chevron. So each tool
      counts with the spacing after it -- the room is one spacing more, for the last tool,
      which has none after it -- and the chevron counts with its indent. }
    SetLength(steps, n);
    for i := 0 to n - 1 do steps[i] := widths[i] + spacingPx;
    visCount := TyToolbarOverflowCount(steps, ClientWidth - indentPx + spacingPx,
      chevW + indentPx);
    if visCount > n then visCount := n;

    // Place the lead (fitting) buttons; hide + record the overflow set.
    ClearOverflow;
    { Indent is the LEADING gap, ContentPadY the vertical one -- the base stopped conflating
      the two and this override has to stop too, or a bar with a non-default Indent would sit
      its tools at one height here and another there. }
    padY := MulDiv(ContentPadY, ppi, 96);

    { ROW HEIGHT — ButtonHeight is what the bar ASKS for; a child may refuse to be that short.
      A control whose caption decides its size has a floor (TTySizeFloor) and SetBounds
      CLAMPS UP to it, silently. The base bar takes the tallest floor in the row first and lays
      out against that; this override kept the old, pre-fix line (SetBounds(.., ButtonHeight))
      and so re-opened the very defect the base closed -- a clamped-taller button overflowed its
      slot downward and left the row ragged. Same bug shape as the StyleClass one above: the
      base was fixed, the override that duplicates its layout was not. }
    rowH := MulDiv(ButtonHeight, ppi, 96);
    for i := 0 to n - 1 do
      if TyComfortableHeight(kids[i]) > rowH then rowH := TyComfortableHeight(kids[i]);   // #241

    { ROW TOP — keep the row OUT of the strip RenderTo strokes the bottom hairline into.
      A tool button is a windowed child: it paints after the bar and erases its whole rect to
      the surface colour, so a row reaching into that strip WIPES the line rather than drawing
      over it. (The containers demo showed exactly this: the hairline survived only in the gaps
      between buttons.) Pull the row up rather than squash it -- the child's own MinHeight would
      defeat a squash anyway, since SetBounds clamps back up. When the row already fits, padY is
      unchanged and no existing bar moves a pixel. }
    bottomBorder := BottomBorderPx(Font.PixelsPerInch);
    { #176: a top or bottom bar grows to its row, as the base bar does -- the modern density's
      taller buttons were clipped. The row is placed against the height this pass is about to
      give the bar, so it does not move up for one frame and back the next. }
    newH := padY * 2 + rowH;
    limitH := ClientHeight;
    if (Align in [alTop, alBottom]) and not HostSizesHeight then Inc(limitH, newH - Height);
    rowTop := padY;
    if rowTop + rowH > limitH - bottomBorder then
      rowTop := limitH - bottomBorder - rowH;
    if rowTop < 0 then rowTop := 0;

    x := indentPx;
    for i := 0 to n - 1 do
    begin
      kids[i].Align := alNone;
      { #777: Visible is written into the form. In the designer the tools that do not fit go on past
        the end of the bar, where they are cut off, and the chevron says so. None of them starts
        before the end: the chevron has no window there, and one that has would cover it. }
      if i = visCount then x := ClientWidth;
      if (i < visCount) or (csDesigning in ComponentState) then
      begin
        // The FLOORED width the fit was decided over, not kids[i].Width — same rule as the
        // base bar's SetBounds, and the two are equal until ButtonWidth is set.
        // #759: a tool that sizes itself keeps that size, in the middle of the row.
        kids[i].BoundsRect := TyBoundsInSlot(kids[i], Bounds(x, rowTop, widths[i], rowH), False);
        kids[i].Visible := True;
        Inc(x, widths[i] + spacingPx);
      end
      else
      begin
        kids[i].Visible := False;
        SetLength(FOverflow, Length(FOverflow) + 1);
        FOverflow[High(FOverflow)] := kids[i];
      end;
    end;

    if visCount < n then
    begin
      EnsureMoreButton;
      { The chevron shares the row's box, not its own -- it sat at (padY, ButtonHeight) while
        the tools beside it could be taller, so it drifted off the row's centre line the moment
        a caption forced the row up. }
      FMoreBtn.SetBounds(ClientWidth - chevW - indentPx, rowTop, chevW, rowH);
      FMoreBtn.Visible := True;
      FMoreBtn.BringToFront;
    end
    else if FMoreBtn <> nil then
      FMoreBtn.Visible := False;
    if (Align in [alTop, alBottom]) and not HostSizesHeight and (Height <> newH) then
      Height := newH;
  finally
    FInExLayout := False;
  end;
  { #772: on this one row, those in the overflow too. }
  w := 2 * indentPx - spacingPx;
  for i := 0 to n - 1 do Inc(w, steps[i]);
  AskFor(w, newH);
end;

procedure TTyCustomToolBarEx.MoreClick(Sender: TObject);
var
  i, x, y, w, maxW, itemH, pad, gap, ppi: Integer;
  tl: TPoint;
  ctl: TControl;
begin
  if Length(FOverflow) = 0 then Exit;
  // Freeze the fit-relayout FIRST: every reparent below yanks a button out of the bar, which
  // fires AlignControls — without this it would ClearOverflow + rebuild FOverflow mid-loop, so
  // most buttons never made it into the flyout (only the last one showed) and stale pointers
  // later AV'd. Snapshot the set into FPopupItems so the loop + restore never read a mutating field.
  FPopupOpen := True;
  SetLength(FPopupItems, Length(FOverflow));
  for i := 0 to High(FOverflow) do
  begin
    FPopupItems[i].Control := FOverflow[i];
    FPopupItems[i].Click := nil;
    FPopupItems[i].Index := GetControlIndex(FOverflow[i]);
    FPopupItems[i].Width := FOverflow[i].Width;
    { #670: also one that neither the bar nor its form owns tells the bar when it is freed. }
    FOverflow[i].FreeNotification(Self);
  end;

  EnsureFlyout;
  FPopup.TakeScaleOf(Self);   // #667: before the first tool comes into it

  { Device px, like the row they came from. The stride has to be the height the items will
    really HAVE: SetBounds clamps a button up to its own floor, so a flyout pitched at the
    bare ButtonHeight stacked its items on top of one another as soon as the floor was the
    taller of the two -- which at 175% it always is. }
  ppi := LayoutPPI;
  pad := MulDiv(4, ppi, 96);
  gap := MulDiv(ButtonSpacing, ppi, 96);
  itemH := FlyoutItemHeight;

  // Stack the overflow buttons vertically in the popup; keep their own OnClick intact.
  maxW := 0;
  for i := 0 to High(FPopupItems) do
    if FPopupItems[i].Width > maxW then maxW := FPopupItems[i].Width;
  if maxW <= 0 then maxW := MulDiv(80, ppi, 96);

  x := pad;
  y := pad;
  for i := 0 to High(FPopupItems) do
  begin
    ctl := FPopupItems[i].Control;
    if ctl = nil then Continue;
    ctl.Parent := FPopup;          // move into the flyout (live control keeps working)
    ctl.Align := alNone;
    ctl.SetBounds(x, y, maxW, itemH);
    ctl.Visible := True;
    FPopupItems[i].Given := ctl.Width;
    // Wrap the button's OnClick so picking an item runs its own handler THEN dismisses the flyout
    // (menu semantics). The original is stashed + restored on close.
    if ctl is TTyCustomButton then
    begin
      FPopupItems[i].Click := TTyCustomButton(ctl).OnClick;
      TTyCustomButton(ctl).OnClick := @PopupItemClick;
    end;
    Inc(y, itemH + gap);
  end;

  w := maxW + pad * 2;
  tl := FMoreBtn.ClientToScreen(Point(0, FMoreBtn.Height));
  { FMoreBtn is the anchor: on GTK3/Wayland the screen rect is meaningless, so the popup is
    positioned relative to the chevron instead (no-op elsewhere). }
  FPopup.ShowAt(Rect(tl.x, tl.y, tl.x + w, tl.y + y + pad - gap), FMoreBtn);
end;

procedure TTyCustomToolBarEx.PopupItemClick(Sender: TObject);
var
  i: Integer;
  orig: TNotifyEvent;
  gone: Boolean;
  keep: PBoolean;
begin
  orig := nil;
  for i := 0 to High(FPopupItems) do
    if FPopupItems[i].Control = Sender then
    begin
      orig := FPopupItems[i].Click;
      Break;
    end;
  { Run the app's command first. #770: which may free the bar, and with it goes the flyout; the
    command of another tool may be what has run this one. }
  gone := False;
  keep := FGone;
  FGone := @gone;
  try
    if Assigned(orig) then orig(Sender);
  finally
    if not gone then
      FGone := keep
    else if keep <> nil then
      keep^ := True;
  end;
  if gone then Exit;
  // Defer the dismiss to the next message-loop turn: closing now would re-parent + hide THIS button
  // while it is still mid-click (inside its own OnClick), which is fragile. QueueAsyncCall runs
  // after the click fully unwinds.
  Application.QueueAsyncCall(@DeferredClosePopup, 0);
end;

procedure TTyCustomToolBarEx.DeferredClosePopup(Data: PtrInt);
begin
  { #766: not under the menu, or the popover, that the click has opened. }
  if (FPopup <> nil) and FPopup.Visible and (ActivePopupMenu = nil)
     and not TTyToolFlyout(FPopup).OpenedIsActive and not TyPopoverShowingIn(FPopup) then
    FPopup.ClosePopup;
end;

procedure TTyCustomToolBarEx.PopupClosed(Sender: TObject);
var
  i, was, ppi: Integer;
  t: TTyFlyoutTool;
begin
  if not FPopupOpen then Exit;   // losing the focus closes it once more
  if csDestroying in ComponentState then
  begin
    FPopupOpen := False;
    Exit;
  end;
  { Every adopted button goes back to the bar, from the authoritative snapshot, as it was: with
    its own OnClick, at its own width and in its own place among the others.

    #668: the bar stays frozen (FPopupOpen) and holds its layout until all of them are back, and
    lays out once then. It used to lay out after each: the first one back can fit where the
    chevron is, and with that all seemed to fit, the chevron went and the overflow set with it.
    That button and those after it were then hidden without being in the set, which is how the bar
    knows a tool the application has hidden.

    Each is hidden before it goes back, so that it never shows on the bar at the place it had in
    the flyout, and noted as hidden by us. One that is hidden already the application hid while
    it was in the flyout: that one is not ours. Nor is one it moved elsewhere. }
  DisableAlign;
  try
    was := FPopup.PixelsPerInch;
    FPopup.TakeScaleOf(Self);   // #667: the form may have been scaled meanwhile
    ppi := FPopup.PixelsPerInch;
    ClearOverflow;
    for i := 0 to High(FPopupItems) do
    begin
      t := FPopupItems[i];
      if t.Control = nil then Continue;
      if t.Control is TTyCustomButton then
        TTyCustomButton(t.Control).OnClick := t.Click;
      if t.Control.Parent <> FPopup then Continue;
      if t.Control.Visible then
      begin
        t.Control.Visible := False;
        SetLength(FOverflow, Length(FOverflow) + 1);
        FOverflow[High(FOverflow)] := t.Control;
      end;
      t.Control.Parent := Self;
      { Unless the application gave it another width in the flyout. }
      if (ppi <> was) or (t.Control.Width = t.Given) then
        t.Control.Width := MulDiv(t.Width, ppi, was);
      if t.Index < ControlCount then SetControlIndex(t.Control, t.Index);
    end;
    SetLength(FPopupItems, 0);
  finally
    FPopupOpen := False;
    Realign;    // recompute the fit now the popup is gone
    EnableAlign;
  end;
end;

procedure TTyCustomToolBarEx.Notification(AComponent: TComponent; Operation: TOperation);
var
  i, j: Integer;
begin
  inherited Notification(AComponent, Operation);
  if Operation = opRemove then
  begin
    if AComponent = FMoreBtn then FMoreBtn := nil;
    // Drop a freed child from BOTH the overflow set and the open-flyout snapshot, so neither
    // restore loop can dereference a dangling pointer.
    for i := High(FOverflow) downto 0 do
      if FOverflow[i] = AComponent then
      begin
        for j := i to High(FOverflow) - 1 do FOverflow[j] := FOverflow[j + 1];
        SetLength(FOverflow, Length(FOverflow) - 1);
      end;
    { #670: with its OnClick, which was kept in a list of its own by the same index and stayed:
      every tool after this one ran, and was given back, the command of the one before it. }
    for i := High(FPopupItems) downto 0 do
      if FPopupItems[i].Control = AComponent then
      begin
        for j := i to High(FPopupItems) - 1 do
        begin
          FPopupItems[j] := FPopupItems[j + 1];
          Dec(FPopupItems[j].Index);
        end;
        SetLength(FPopupItems, Length(FPopupItems) - 1);
      end;
  end;
end;

function TTyCustomToolBarEx.OverflowCount: Integer;
begin
  Result := Length(FOverflow);
end;

function TTyCustomToolBarEx.OverflowVisible: Boolean;
begin
  Result := (FMoreBtn <> nil) and FMoreBtn.Visible;
end;

end.
