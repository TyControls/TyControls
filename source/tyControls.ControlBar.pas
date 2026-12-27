unit tyControls.ControlBar;
{$mode objfpc}{$H+}

{ Phase-5 containers — TTyControlBar: a dockable BAND host.

  A TTyControlBar arranges its child controls (typically toolbars / small panels) into
  horizontal BANDS (rows). Each child sits on a band; a band may hold several children
  side by side; when the current row runs out of width the next child wraps down to a new
  band. Each band draws a left GRIPPER (a couple of vertical dotted rails, theme-derived)
  and every child on the band is indented past that gripper. The gripper is DECORATIVE:
  there are no mouse handlers in this unit, so nothing can be grabbed by it yet. This
  mirrors the layout of the classic Delphi/VCL TControlBar / an Office rebar, not its drag.
  (TTyCoolBar is the one that does implement band dragging.)

  It subclasses TTyPanel (GetStyleTypeKey='TyPanel') — reusing the panel's themed frame —
  and adds the band packing. A child that sets its own height -- one with AutoSize, a tool bar with
  Align alTop or alBottom -- keeps it, and the rows are as high as the tallest of those (#759).
  The PACKING is a pure unit-level function (TyControlBarPack)
  the tests exercise directly with no window handle; the control is a thin shell that runs
  the solver in AlignControls and SetBounds()s each child. Live drag-to-reband is a
  real-machine follow-up (the drag interaction), but a per-child band assignment (which
  band index a child ends up on) is stored keyed by the child TControl and dropped when the
  child is freed (via Notification), so it survives across relayouts.

  HARD RULE: reuse the 'TyPanel' typeKey — no new .tycss. Colours (gripper rails, band
  separators) come from the resolved TyPanel style (BorderColor / TextColor). }

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, LCLType, LMessages,
  tyControls.Types, tyControls.Painter, tyControls.Base, tyControls.Controller,
  tyControls.Panel;

type
  { TTyControlBar — a dockable band host (subclass of TTyPanel). }
  TTyControlBar = class(TTyPanel)
  private
    FBandHeight: Integer;
    { True once a host/.lfm pins BandHeight; False = follow the theme's --header-control-height
      token (density-aware: classic 26 == the original constant, modern raises it). }
    FBandHeightExplicit: Boolean;
    FGripperWidth: Integer;
    FBandSpacing: Integer;
    FInLayout: Boolean;
    FAsksFor: TSize;   // #772: the bar that just holds the bands, for AutoSize; see AskFor
    { Per-child band assignment, keyed by the child control. A parallel pair of arrays
      (FAssignCtl[i] -> FAssignBand[i]); dropped in Notification(opRemove). This is what a
      live drag-to-reband would update. NOTE it is currently write-only from the layout's
      point of view: AlignControls rebuilds it FROM the packing result, and TyControlBarPack
      takes no preferred-band parameter, so setting it does not steer the packer. }
    FAssignCtl: array of TControl;
    FAssignBand: array of Integer;
    { #759: the room the band has in its row, for one that is lower than that; empty for one that
      is as the packer placed it. See BandSlot. }
    FAssignSlot: array of TRect;
    function GetBandHeight: Integer;
    procedure SetBandHeight(AValue: Integer);
    procedure SetGripperWidth(AValue: Integer);
    procedure SetBandSpacing(AValue: Integer);
  protected
    { Reachable by a subclass now that packing and gripper placement are overridable seams --
      an override cannot re-lay-out or draw a grip without them. }
    procedure Relayout;
    function BandCount: Integer;
    { The device-px strip the PAINTED frame owns on each edge. TTyPanel's DrawFrame strokes
      CurrentStyle.BorderWidth INSIDE the client rect, so a band laid out at (0,0) sits on that
      stroke -- and a band is a windowed child, which paints after its parent AND erases its own
      rect, so the stroke is wiped rather than merely covered. Derived from the same theme token
      the painter strokes: nothing is hardcoded, and a padding-heavier skin (xp/classic) widens
      its border with the bands stepping in to match. }
    function FrameInsetPx: Integer;
    { The box the bands live in: the client rect minus that frame strip. ONE definition, read by
      the packer, by the gripper painter, by the auto-grow height and by TTyCoolBar -- four
      places that each used to assume the whole client rect, which is why the containers demo
      showed the rebar's top edge drawn in the corner arc and then nothing. }
    function BandContentRect: TRect;
    procedure DrawGripper(P: TTyPainter; const ABandRect: TRect; const AStyle: TTyStyleSet);
    { Packing and gripper placement are the ONE thing a CoolBar does differently from a
      ControlBar -- a grip per BAND rather than one per row -- so they are the seam a subclass
      overrides instead of duplicating the whole layout. }
    function PackBands(const ABands: array of TControl; const ASizes: array of TSize;
      AAvail, ABandHeight, AGripperW, ASpacing: Integer): TTyRectArray; virtual;
    procedure PaintGrippers(APainter: TTyPainter; const AStyle: TTyStyleSet;
      ABandCount, ABandHeight, AGripperW, ASpacing: Integer); virtual;
    { The height of every row, in device px: BandHeight, raised to the tallest band that has a
      height of its own (#759) -- a control with AutoSize, a tool bar that grows to its rows. The
      bar cannot give such a band BandHeight: LCL or the tool bar sets its height back in the
      same layout, and the two end in "ChangeBounds loop detected". }
    function RowHeightPx: Integer; virtual;
    { #759: AControl's bounds along the row, and its row's across it: what the gripper is as high
      as and the rows are read off. A band that fills its row, or sits at the row's top at a height
      of its own, answers its bounds. }
    function BandSlot(AControl: TControl): TRect;
    { AControl is laid out as a band: it shows, and is no badge at another control (#773). }
    function IsBand(AControl: TControl): Boolean;
    { A bar on a bar, with Align alTop or alBottom: it sets its own height, as a tool bar does. }
    function GrowsToItsRows: Boolean; override;
    function LaysOutBy(AHeights: Boolean): Boolean; override;
    { #772: a layout tells AutoSize what size just holds the bands. As LCL's TCoolBar: the answer
      is what the last layout found, and one that finds another has LCL size the bar, which lays
      it out again. Only the height is asked for: the rows wrap at the width the bar has. A bar
      with columns (AsksForWidth) asks for their width instead. }
    procedure AskFor(AWidth, AHeight: Integer);
    procedure CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
      WithThemeSpace: Boolean); override;
    function AsksForWidth: Boolean; virtual;
    procedure Paint; override;
    procedure AlignControls(AControl: TControl; var ARect: TRect); override;
    { The bands are placed with SetBounds, and LCL's own CM_BIDIMODECHANGED handling only
      invalidates and calls AdjustSize -- neither of which re-runs a SetBounds layout. Without
      this, switching direction would move the gripper column and leave every child where it
      was. (Same hole TTyCheckGroup/TTyRadioGroup had to plug.) }
    procedure CMBiDiModeChanged(var Message: TLMessage); message CM_BIDIMODECHANGED;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    function GetStyleTypeKey: string; override;
    { The band index a child currently sits on (-1 when the control is not a child / not yet
      laid out). Read-only view of the packer's result. }
    function BandIndexOf(AControl: TControl): Integer;
  published
    { The uniform pixel height of each band (row). Every child is forced to this height when
      packed, save one that sets its own height, which the rows grow to (#759). Changing it
      re-lays the bands. RowSize is a VCL-familiar alias. Left unset it follows the theme's
      --header-control-height token, so bands pack denser at classic density (26) and roomier
      at modern automatically; set it explicitly and that value wins and is streamed (stored
      FBandHeightExplicit). }
    property BandHeight: Integer read GetBandHeight write SetBandHeight stored FBandHeightExplicit;
    property RowSize: Integer read GetBandHeight write SetBandHeight stored FBandHeightExplicit;
    { The left gripper rail width reserved on each band; children start past it. }
    property GripperWidth: Integer read FGripperWidth write SetGripperWidth default 12;
    { Vertical gap between consecutive bands. }
    property BandSpacing: Integer read FBandSpacing write SetBandSpacing default 3;
  end;

{ Pure packing: place each child (widths+heights in AChildSizes, device px) left-to-right
  into horizontal bands of height ABandHeight, each band indented past a AGripperW gripper,
  with ASpacing between children on a row and between bands. Wrap to a new band when the
  next child would overflow AAvail. A child WIDER than the usable row still gets its own
  band (clamped to the usable width) rather than looping forever. Returns each child's rect
  (device px, (0,0)-local). AChildSizes[i].cy is honoured only for centring within the
  band; every returned rect is exactly ABandHeight tall.

  - avail <= gripperW  -> degenerate: children pinned at the gripper edge, zero usable width.
  - zero children      -> empty result.
  Headless-testable; the control just feeds it the child list and applies the rects.

  ARightToLeft MIRRORS the finished packing about the bar's vertical centre: the gripper
  column moves to the RIGHT edge, children fill leftwards from it, and a row that overflows
  still wraps to the next band. The wrap RULE inverts with it -- "would run off the left end"
  -- and it does so for free, because reflecting the whole result is the same layout read
  the other way. Written that way rather than as a second, decrementing loop for the reason
  every mirrored geometry in this library is: a reflection of a gapless row is gapless, and
  a hand-written `contentRight - x - w` is where the one-pixel seam comes from. }
function TyControlBarPack(const AChildSizes: array of TSize;
  AAvail, ABandHeight, AGripperW, ASpacing: Integer;
  ARightToLeft: Boolean = False): TTyRectArray;

implementation

// ---------------------------------------------------------------------------
// Pure packing
// ---------------------------------------------------------------------------
function TyControlBarPack(const AChildSizes: array of TSize;
  AAvail, ABandHeight, AGripperW, ASpacing: Integer;
  ARightToLeft: Boolean = False): TTyRectArray;
var
  N, I, contentLeft, x, y, w, usable: Integer;
  firstOnBand: Boolean;
  span: TRect;
begin
  Result := nil;
  N := Length(AChildSizes);
  SetLength(Result, N);
  if N = 0 then Exit;
  if ABandHeight < 0 then ABandHeight := 0;
  if AGripperW < 0 then AGripperW := 0;
  if ASpacing < 0 then ASpacing := 0;

  contentLeft := AGripperW;              // children start just past the band gripper
  usable := AAvail - AGripperW;          // width available to children on one band
  if usable < 0 then usable := 0;

  x := contentLeft;
  y := 0;
  firstOnBand := True;
  for I := 0 to N - 1 do
  begin
    w := AChildSizes[I].cx;
    if w < 0 then w := 0;
    // Wrap: this child (past the first on the band) would overflow the usable row width.
    if (not firstOnBand) and (x + w > contentLeft + usable) then
    begin
      Inc(y, ABandHeight + ASpacing);
      x := contentLeft;
      firstOnBand := True;
    end;
    // A child wider than the usable row is clamped so it fits its own band exactly.
    if w > usable then w := usable;
    Result[I].Left := x;
    Result[I].Top := y;
    Result[I].Right := x + w;
    Result[I].Bottom := y + ABandHeight;
    Inc(x, w + ASpacing);
    firstOnBand := False;
  end;
  { MIRROR once, at the end, through LCL's BidiFlipRect (controls.pp:2966). Bands (the y
    axis) are untouched: top-to-bottom is not a reading direction this library mirrors. }
  if ARightToLeft then
  begin
    span := Rect(0, 0, AAvail, 0);
    for I := 0 to N - 1 do
      Result[I] := BidiFlipRect(Result[I], span, True);
  end;
end;

// ===========================================================================
// TTyControlBar
// ===========================================================================
constructor TTyControlBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  { #176: a band host has no caption -- dropped in the designer it showed its own Name in the
    middle, as a panel does. TTyCoolBar inherits this. }
  ControlStyle := ControlStyle - [csSetCaption];
  { #772: it places its children itself. With AutoSize LCL moved them to the top-left, the bar moved
    them back, and LCL raised "ChangeBounds loop detected". }
  ControlStyle := ControlStyle + [csAutoSizeKeepChildLeft, csAutoSizeKeepChildTop];
  // TTyPanel already sets csAcceptsControls; keep the band host a designer container.
  FBandHeight := 26;             { classic fallback; unused while FBandHeightExplicit=False }
  FBandHeightExplicit := False;  { follow --header-control-height (density-aware) until set }
  FGripperWidth := 12;
  FBandSpacing := 3;
  Width := 320;
  Height := TyDensityHeight(ActiveController, 32);
end;

function TTyControlBar.GetStyleTypeKey: string;
begin
  { Own key rather than the borrowed 'TyPanel': the per-band grippers are marks a panel never draws.
    Added to 'TyPanel's rule block as an extra selector, so every resolved value is
    unchanged — this opens a hook, it does not restyle anything. }
  Result := 'TyControlBar';
end;

{ Effective band height in logical px: an explicit BandHeight wins; otherwise follow the
  theme's --header-control-height token, whose classic value (26) equals the original constant
  byte-for-byte and which the density pack raises for modern density. Resolved live (not
  cached) so toggling Controller.Density re-heights the bands on the next layout. }
function TTyControlBar.GetBandHeight: Integer;
begin
  if FBandHeightExplicit then
    Result := FBandHeight
  else
    Result := ActiveController.Metric('--header-control-height', 26);
end;

procedure TTyControlBar.SetBandHeight(AValue: Integer);
begin
  if AValue < 1 then AValue := 1;
  FBandHeightExplicit := True;   { even if it equals the classic default, the host pinned it }
  if FBandHeight = AValue then Exit;
  FBandHeight := AValue;
  Relayout;
end;

procedure TTyControlBar.SetGripperWidth(AValue: Integer);
begin
  if AValue < 0 then AValue := 0;
  if FGripperWidth = AValue then Exit;
  FGripperWidth := AValue;
  Relayout;
end;

procedure TTyControlBar.SetBandSpacing(AValue: Integer);
begin
  if AValue < 0 then AValue := 0;
  if FBandSpacing = AValue then Exit;
  FBandSpacing := AValue;
  Relayout;
end;

function TTyControlBar.PackBands(const ABands: array of TControl; const ASizes: array of TSize;
  AAvail, ABandHeight, AGripperW, ASpacing: Integer): TTyRectArray;
begin
  { A ControlBar reserves ONE gripper per row, at the row's LEADING edge -- its left, or its
    right when the bar reads right-to-left. ABands is unused here and passed only so a
    subclass keying on per-band state can reach it. }
  Result := TyControlBarPack(ASizes, AAvail, ABandHeight, AGripperW, ASpacing, IsRightToLeft);
end;

procedure TTyControlBar.PaintGrippers(APainter: TTyPainter; const AStyle: TTyStyleSet;
  ABandCount, ABandHeight, AGripperW, ASpacing: Integer);
var
  i, bandTop: Integer;
  strip, content: TRect;
begin
  { The SAME box AlignControls packed into. Drawn from ClientRect instead, every gripper sat one
    frame-inset up and to the left of the band it belongs to. }
  content := BandContentRect;
  for i := 0 to ABandCount - 1 do
  begin
    bandTop := content.Top + i * (ABandHeight + ASpacing);
    strip := Rect(content.Left, bandTop, content.Left + AGripperW, bandTop + ABandHeight);
    { MIRRORING: the gripper column is the strip TyControlBarPack indented the children past,
      so it moves with them. Reflected about the same content span the packer was handed --
      restating it as `ClientWidth - AGripperW` would be a second copy of the same fact. }
    if IsRightToLeft then
      strip := BidiFlipRect(strip, Rect(content.Left, 0, content.Right, 0), True);
    DrawGripper(APainter, strip, AStyle);
  end;
end;

procedure TTyControlBar.AskFor(AWidth, AHeight: Integer);
begin
  if not AutoSize or ((FAsksFor.cx = AWidth) and (FAsksFor.cy = AHeight)) then Exit;
  FAsksFor := Size(AWidth, AHeight);
  InvalidatePreferredSize;
  AdjustSize;
end;

procedure TTyControlBar.CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
  WithThemeSpace: Boolean);
begin
  inherited CalculatePreferredSize(PreferredWidth, PreferredHeight, WithThemeSpace);
  if AutoSize then
  begin
    PreferredWidth := FAsksFor.cx;
    PreferredHeight := FAsksFor.cy;
  end
  else
    FAsksFor := Size(0, 0);   // LCL keeps this answer; the next layout asks anew
end;

function TTyControlBar.AsksForWidth: Boolean;
begin
  Result := False;
end;

procedure TTyControlBar.Relayout;
begin
  if csDestroying in ComponentState then Exit;
  Realign;
  Invalidate;
end;

function TTyControlBar.FrameInsetPx: Integer;
var
  S: TTyStyleSet;
begin
  S := CurrentStyle;
  { TyBorderVisible is DrawFrame's own guard -- ask the same question, so "no frame is stroked"
    and "no strip is reserved" cannot disagree. }
  if not TyBorderVisible(S) then Exit(0);
  Result := MulDiv(S.BorderWidth, Font.PixelsPerInch, 96);   // == TTyPainter.Scale at this PPI
  if Result < 0 then Result := 0;
end;

function TTyControlBar.BandContentRect: TRect;
var
  ins: Integer;
begin
  { NOTE ClientRect is LCL's RAW rect -- it is NOT inset by AdjustClientRect, so a control that
    positions children itself has to apply its own inset. That is this function: the frame,
    and BorderWidth as TTyCustomControl.AdjustClientRect insets it (#115). }
  Result := ClientRect;
  ins := FrameInsetPx + BorderInsetPx;
  InflateRect(Result, -ins, -ins);
  if Result.Right < Result.Left then Result.Right := Result.Left;
  if Result.Bottom < Result.Top then Result.Bottom := Result.Top;
end;

function TTyControlBar.BandIndexOf(AControl: TControl): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FAssignCtl) do
    if FAssignCtl[I] = AControl then Exit(FAssignBand[I]);
end;

// The number of distinct bands currently occupied (derived from the stored assignments).
function TTyControlBar.BandCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(FAssignBand) do
    if FAssignBand[I] + 1 > Result then Result := FAssignBand[I] + 1;
end;

function TTyControlBar.GrowsToItsRows: Boolean;
begin
  Result := (Align in [alTop, alBottom]) and (BandCount > 0);
end;

function TTyControlBar.LaysOutBy(AHeights: Boolean): Boolean;
begin
  Result := not AHeights;
end;

{ AControl has AutoSize and sizes its height by it. }
function SizesItsHeight(AControl: TControl): Boolean;
var
  ownWidth: Boolean;
begin
  TyKeepsSize(AControl, ownWidth, Result);
end;

function TTyControlBar.RowHeightPx: Integer;
var
  I: Integer;
begin
  Result := MulDiv(GetBandHeight, Font.PixelsPerInch, 96);
  for I := 0 to ControlCount - 1 do
    if IsBand(Controls[I]) and (Controls[I].Height > Result)
       and (TyGrowsToItsRows(Controls[I]) or SizesItsHeight(Controls[I])) then
      Result := Controls[I].Height;
end;

function TTyControlBar.IsBand(AControl: TControl): Boolean;
begin
  Result := (AControl <> nil) and AControl.Visible and not TyPlacesItself(AControl);
end;

function TTyControlBar.BandSlot(AControl: TControl): TRect;
var
  I: Integer;
begin
  Result := AControl.BoundsRect;
  for I := 0 to High(FAssignCtl) do
    if (FAssignCtl[I] = AControl) and (FAssignSlot[I].Bottom > FAssignSlot[I].Top) then
    begin
      Result.Top := FAssignSlot[I].Top;
      Result.Bottom := FAssignSlot[I].Bottom;
    end;
end;

procedure TTyControlBar.AlignControls(AControl: TControl; var ARect: TRect);
var
  I, N, bands: Integer;
  list: array of TControl;
  sizes: array of TSize;
  rects: TTyRectArray;
  spacing, gripW, bandH: Integer;
  ppi: Integer;
  ctl: TControl;
  newH, extra: Integer;
  content, slot, r, held: TRect;
begin
  // Re-entrancy guard: the trailing Height assignment triggers another AlignControls.
  if FInLayout then Exit;
  FInLayout := True;
  newH := 0;
  extra := 0;
  held := Rect(0, 0, 0, 0);
  try
    ppi := Font.PixelsPerInch;
    // Scale the logical band metrics to device px (headless PPI=96 -> identity).
    bandH := RowHeightPx;
    gripW := MulDiv(FGripperWidth, ppi, 96);
    spacing := MulDiv(FBandSpacing, ppi, 96);

    // Collect the visible child controls in child order.
    SetLength(list, ControlCount);
    N := 0;
    for I := 0 to ControlCount - 1 do
    begin
      ctl := Controls[I];
      if IsBand(ctl) then begin list[N] := ctl; Inc(N); end;
    end;
    SetLength(list, N);
    SetLength(sizes, N);
    for I := 0 to N - 1 do
    begin
      sizes[I].cx := list[I].Width;
      sizes[I].cy := list[I].Height;
    end;

    { Pack into the CONTENT box, not the raw client rect: the packer works in a (0,0)-local
      space, so it is handed the content WIDTH and its results are translated by the content
      origin below. Keeping the mirror inside the packer (one reflection, about the content
      width) is what stops a mirrored bar acquiring a one-pixel seam at the frame. }
    content := BandContentRect;
    rects := PackBands(list, sizes, content.Right - content.Left, bandH, gripW, spacing);

    // Rebuild the per-child band assignment from the packed rects (band index = the row
    // ordinal, derived from Top / (bandH + spacing)). Keyed by the child control so it
    // survives relayouts and is dropped on free.
    SetLength(FAssignCtl, N);
    SetLength(FAssignBand, N);
    SetLength(FAssignSlot, N);
    for I := 0 to N - 1 do
    begin
      FAssignCtl[I] := list[I];
      { The band ordinal is read off the CONTENT-local Top, which is what the packer returned --
        translating first would make every row index drift by the frame inset. }
      if (bandH + spacing) > 0 then
        FAssignBand[I] := rects[I].Top div (bandH + spacing)
      else
        FAssignBand[I] := 0;
      { The packed rect's own height, not bandH: the two are the same across a row, but a
        packer that runs bands DOWN a column (TTyCoolBar.Vertical) hands back each band's
        length there, and bandH made every one of them a band-height long. }
      slot := rects[I];
      OffsetRect(slot, content.Left, content.Top);
      { #759: a band with a height of its own keeps it -- a tool bar at the top of its row, a
        control with AutoSize in the middle. }
      if TyGrowsToItsRows(list[I]) then slot.Bottom := slot.Top + list[I].Height;
      r := TyBoundsInSlot(list[I], slot, IsRightToLeft);
      list[I].BoundsRect := r;
      r.Right := r.Left + list[I].Width;   // a button is no narrower than its caption
      if I = 0 then held := r else UnionRect(held, held, r);
      if SizesItsHeight(list[I]) and (list[I].Height < slot.Bottom - slot.Top) then
        FAssignSlot[I] := slot
      else
        FAssignSlot[I] := Rect(0, 0, 0, 0);
    end;
    bands := BandCount;

    // Grow the bar to fit the bands when top/bottom-docked (like the toolbar auto-grow).
    if bands > 0 then
    begin
      newH := bands * bandH + (bands - 1) * spacing;
      // Breathing room below the last band, plus the frame strip on BOTH edges -- the bands now
      // start at the content top, so the frame has to be paid for twice or the bar would be one
      // inset too short and the bottom stroke would land back under the last band. BorderWidth
      // is paid for on both edges too: the bands start inside it (#115).
      extra := 2 * spacing + 2 * (FrameInsetPx + BorderInsetPx);
      Inc(newH, extra);
      if (Align in [alTop, alBottom]) and (Height <> newH) then
        Height := newH;   // re-lays via a fresh AlignControls once FInLayout clears
    end;
  finally
    FInLayout := False;
  end;
  if AsksForWidth then AskFor(held.Right - held.Left + extra, 0) else AskFor(0, newH);
end;

procedure TTyControlBar.CMBiDiModeChanged(var Message: TLMessage);
var
  r: TRect;
begin
  inherited;
  { The bands have to actually change sides, not merely repaint. Relayout would be the
    idiomatic call and is what every other setter here uses -- but it routes through
    Realign -> AdjustSize, which the LCL DELAYS for a control whose form is not showing, so a
    bar mirrored before it is shown would keep its old child positions until something else
    happened to lay it out. Run the packing directly instead: it is idempotent, FInLayout
    guards the re-entry, and it is the only form of this that is observable at all. }
  r := Rect(0, 0, Width, Height);
  AlignControls(nil, r);
  Invalidate;
end;

procedure TTyControlBar.Notification(AComponent: TComponent; Operation: TOperation);
var
  I, J: Integer;
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent is TControl) then
  begin
    // Drop the freed child's band assignment (compact the parallel arrays).
    I := 0;
    while I <= High(FAssignCtl) do
      if FAssignCtl[I] = AComponent then
      begin
        for J := I to High(FAssignCtl) - 1 do
        begin
          FAssignCtl[J] := FAssignCtl[J + 1];
          FAssignBand[J] := FAssignBand[J + 1];
          FAssignSlot[J] := FAssignSlot[J + 1];
        end;
        SetLength(FAssignCtl, Length(FAssignCtl) - 1);
        SetLength(FAssignBand, Length(FAssignBand) - 1);
        SetLength(FAssignSlot, Length(FAssignSlot) - 1);
      end
      else
        Inc(I);
  end;
end;

{ Draw a band gripper: a couple of vertical dotted rails centred in ABandRect -- the reserved
  gripper column, which the caller has already placed on the band's leading edge (its left, or
  its right on a mirrored bar) -- in the theme's border colour (falls back to text colour).
  Symmetric within the column, so this function has nothing of its own to mirror. }
procedure TTyControlBar.DrawGripper(P: TTyPainter; const ABandRect: TRect;
  const AStyle: TTyStyleSet);
var
  railColor: TTyColor;
  fill: TTyFill;
  gw, cx, railGap, inset, railW, y0, y1: Integer;
begin
  gw := ABandRect.Right - ABandRect.Left;   // = gripper column width (device px)
  if gw <= 0 then Exit;
  if tpBorderColor in AStyle.Present then railColor := AStyle.BorderColor
  else railColor := AStyle.TextColor;
  fill := Default(TTyFill);
  fill.Kind := tfkSolid;
  fill.Color := railColor;

  railW := P.Scale(1); if railW < 1 then railW := 1;
  railGap := P.Scale(3); if railGap < railW + 1 then railGap := railW + 1;
  inset := P.Scale(3);
  y0 := ABandRect.Top + inset;
  y1 := ABandRect.Bottom - inset;
  if y1 <= y0 then Exit;

  // Two rails centred in the gripper column.
  cx := ABandRect.Left + gw div 2 - (railGap div 2);
  P.FillBackground(Rect(cx, y0, cx + railW, y1), fill, 0);
  P.FillBackground(Rect(cx + railGap, y0, cx + railGap + railW, y1), fill, 0);
end;

procedure TTyControlBar.Paint;
var
  P: TTyPainter;
  S: TTyStyleSet;
  ppi, bandH, gripW, spacing, bandTop, I, bands: Integer;
begin
  // Draw the TyPanel frame first (reuses the inherited RenderTo via CurrentStyle).
  inherited Paint;
  // Then overlay a gripper rail per occupied band.
  ppi := Font.PixelsPerInch;
  bandH := RowHeightPx;
  gripW := MulDiv(FGripperWidth, ppi, 96);
  spacing := MulDiv(FBandSpacing, ppi, 96);
  if (gripW <= 0) or (bandH <= 0) then Exit;
  bands := BandCount;
  if bands <= 0 then Exit;
  P := TTyPainter.Create;
  try
    { Armed for the same reason TTyPanel's pass is: a CoolBar band caption goes out through
      this painter (TTyCoolBar.PaintGrippers), and its taLeftJustify has to mean "the reading
      start". The grippers themselves are marks, not text, and are placed by geometry. }
    P.BeginPaint(Canvas, ClientRect, ppi, IsRightToLeft);
    S := CurrentStyle;
    PaintGrippers(P, S, bands, bandH, gripW, spacing);
    P.EndPaint;
  finally
    P.Free;
  end;
end;

initialization
  RegisterClass(TTyControlBar);
end.
