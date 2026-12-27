unit tyControls.RelativePanel;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Math, Controls, LCLType,
  tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.Panel;

type
  { A single relative-layout rule flag. A child's rule set is a SET of these;
    the solver reads them to compute the child's Left/Top from siblings + parent.

      Sibling-relative POSITION (place this child just past that sibling, offset by spacing):
        trRightOf   — this child's LEFT edge = sibling.Right + spacing
        trLeftOf    — this child's RIGHT edge = sibling.Left - spacing (so Left = that - Width)
        trBelow     — this child's TOP edge = sibling.Bottom + spacing
        trAbove     — this child's BOTTOM edge = sibling.Top - spacing (so Top = that - Height)

      Sibling EDGE-ALIGN (share an edge with that sibling, no spacing):
        traAlignLeftOf   — this.Left  = sibling.Left
        traAlignRightOf  — this.Right = sibling.Right (Left = sibling.Right - Width)
        traAlignTopOf    — this.Top   = sibling.Top
        traAlignBottomOf — this.Bottom= sibling.Bottom (Top = sibling.Bottom - Height)

      PARENT-ALIGN (pin to the parent's content edge):
        traAlignParentLeft / Right / Top / Bottom

      CENTERING (in the parent):
        traCenterHorizontal / traCenterVertical / traCenterInParent (= both) }
  TTyRelativeRule = (
    trRightOf, trLeftOf, trBelow, trAbove,
    traAlignLeftOf, traAlignRightOf, traAlignTopOf, traAlignBottomOf,
    traAlignParentLeft, traAlignParentRight, traAlignParentTop, traAlignParentBottom,
    traCenterHorizontal, traCenterVertical, traCenterInParent);
  TTyRelativeRules = set of TTyRelativeRule;

  { The four rules that reference a SIBLING for horizontal position/edge. }
  { The four rules that reference a SIBLING for vertical position/edge. }

  { A resolved rule set for ONE item: its own desired size, the set of rule flags,
    and the sibling it anchors to (a control id; -1 = no sibling / parent-only rules).
    Used both by the control (keyed by TControl) and the pure solver (keyed by an
    integer id so the solver is testable with no controls at all). }
  TTyRelativeItem = record
    Id: Integer;        // this item's own id (>= 0). Unique within the items array.
    W, H: Integer;      // this item's desired width/height (kept as-is by the solver)
    Rules: TTyRelativeRules;
    AnchorId: Integer;  // the sibling this item's sibling-rules reference (-1 = none)
  end;
  TTyRelativeItemArray = array of TTyRelativeItem;

  { The solved position of ONE item (its computed Left/Top; W/H are unchanged). }
  TTyRelativePos = record
    Left, Top: Integer;
  end;
  TTyRelativePosArray = array of TTyRelativePos;
  TTyRelativeControls = array of TControl;

{ --- Pure, headless-tested relative-layout solver -------------------------------- }

{ Solve the relative layout for AItems inside AParent (the content rect: usually the
  padded interior), separating siblings by ASpacing px on the position rules.

  For each item it returns a resolved (Left, Top). Rules are applied in this precedence
  (later wins within an axis, matching Android/WinUI): start at the parent origin, then
  parent-align, then center, then sibling edge-align, then sibling position.

  DETERMINISTIC and CYCLE-SAFE:
    * Items are placed in DEPENDENCY (topological) order: an item that references a
      sibling is solved AFTER that sibling, so the sibling's box is already known.
    * A dependency CYCLE (A anchors B, B anchors A) cannot be ordered — every item still
      in a cycle is placed at the parent origin (its parent-align/center rules still apply;
      only its unresolvable sibling rules are dropped). Never infinite-loops.
    * An AnchorId that matches no item id is treated as NO sibling (the sibling rules for
      that item are ignored; parent/center rules still apply).

  The result array is parallel to AItems (same length, same order). }
function TyRelativeSolve(const AItems: TTyRelativeItemArray; const AParent: TRect;
  ASpacing: Integer): TTyRelativePosArray;

type
  { TTyRelativePanel — an anchor-to-sibling relative-layout container.

    Subclasses TTyPanel (reuses the 'TyPanel' typeKey; NO new .tycss — the themed
    frame/border/radius/padding all come from TyPanel). Hosts arbitrary design/code
    child controls; each child may be given a rule set via SetRules(child, rules[, anchor]).

    On Resize (and after any rule change) it runs the pure TyRelativeSolve over its
    children and SetBounds each — every child keeps its OWN current Width/Height; the
    panel only computes Left/Top from the rules. Children without rules keep their own
    position (they are solved with an empty rule set = parent origin only, which for an
    unruled child would move it to (0,0); to preserve a plain child's designed position,
    an item with NO rules at all is left where it is — see PerformLayout).

    Per-child rule data lives in an internal list keyed by the child TControl; a freed
    child drops its entry via Notification(opRemove). }
  TTyRelativePanel = class(TTyPanel)
  private
    FItems: TFPList;          // of PRelChildRec (owned)
    FSpacing: Integer;        // px between siblings on the position rules
    FSpacingExplicit: Boolean;// True once a host/.lfm pins Spacing; False = follow --spacing
    FInLayout: Boolean;       // reentrancy guard (SetBounds -> Resize -> PerformLayout)
    function FindRec(AControl: TControl): Pointer;   // PRelChildRec or nil
    function RemoveRec(AControl: TControl): Boolean;  // True if one was removed
    function GetSpacing: Integer;
    procedure SetSpacing(AValue: Integer);
    function ContentRect: TRect;   // interior after theme padding, in client coords
    function ContentRectOf(AWidth, AHeight: Integer): TRect;   // that of a panel of this size
    { The ruled children that are on the panel, and where the rules put them in a panel of this
      size. False when there is none. }
    function SolveRules(AWidth, AHeight: Integer; out AControls: TTyRelativeControls;
      out APositions: TTyRelativePosArray): Boolean;
    { #760. LCL's AutoSize moves the children of a panel to its top-left and takes their size. The
      rules moved them back to where they belong, after the padding at least, LCL moved them again,
      and the form ended in "ChangeBounds loop detected" instead of showing.

      True when the panel is sized by the rules instead: they place every child that shows. These
      start where the content starts then, also where a hidden one has the edge, and the panel ends
      a padding after them. LCL's way is kept where it did work: with a child that has no rules,
      which is the one it moves, and with nothing but children that are centred both ways. }
    function SizedByRules: Boolean;
    { The size of a panel that just holds the shown children as the rules place them in one of
      AWidth x AHeight; AStart is where they start in that. }
    function SizeForRules(AWidth, AHeight: Integer; out AStart: TPoint): TSize;
  protected
    procedure Resize; override;
    procedure DoAutoSize; override;
    procedure SetAutoSize(AValue: Boolean); override;
    procedure CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
      WithThemeSpace: Boolean); override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function GetStyleTypeKey: string; override;

    { Assign (or replace) the rule set for AControl. AAnchor is the SIBLING control the
      sibling-relative rules (RightOf/LeftOf/Above/Below/AlignLeftOf/…) reference; pass
      nil when only parent/center rules are used. AControl must be a child of this panel.
      Re-runs the layout. Passing an empty rule set clears the child's rules (it then
      keeps its own position). }
    procedure SetRules(AControl: TControl; ARules: TTyRelativeRules; AAnchor: TControl = nil);
    { The current rule set for AControl (empty set if it has none). }
    function GetRules(AControl: TControl): TTyRelativeRules;
    { The current anchor sibling for AControl (nil if none / no rules). }
    function GetAnchor(AControl: TControl): TControl;
    { Remove AControl's rules entirely (it then keeps its own position). }
    procedure ClearRules(AControl: TControl);
    { Re-solve and reposition all ruled children. Called automatically on Resize and on
      every rule change; call manually after you move/resize children in code. }
    procedure PerformLayout;
    { Number of children that currently carry a rule set. Exposed for tests. }
    function RuledChildCount: Integer;
  published
    { Gap in LOGICAL px inserted between siblings on the position rules (RightOf/LeftOf/
      Above/Below); the layout scales it by the panel's PPI, like the padding beside it.
      Edge-align and parent-align rules are NOT offset by it. }
    property Spacing: Integer read GetSpacing write SetSpacing stored FSpacingExplicit;
    property Align;
    property Anchors;
    property StyleClass;
    property Controller;
  end;

implementation

const
  SiblingHRules = [trRightOf, trLeftOf, traAlignLeftOf, traAlignRightOf];
  SiblingVRules = [trBelow, trAbove, traAlignTopOf, traAlignBottomOf];
  AllSiblingRules = SiblingHRules + SiblingVRules;

type
  PRelChildRec = ^TRelChildRec;
  TRelChildRec = record
    Control: TControl;
    Rules: TTyRelativeRules;
    Anchor: TControl;   // sibling reference (nil = none)
  end;

{ --- Pure solver ----------------------------------------------------------------- }

{ Find the array INDEX of the item whose Id = AId, or -1. }
function IndexOfId(const AItems: TTyRelativeItemArray; AId: Integer): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to High(AItems) do
    if AItems[i].Id = AId then Exit(i);
end;

{ Does this item have any sibling rule whose anchor actually resolves to a real item?
  (An unknown anchor id, or no sibling rules, means it does NOT depend on a sibling.) }
function DependsOnSibling(const AItems: TTyRelativeItemArray; AIdx: Integer): Boolean;
begin
  Result := (AItems[AIdx].Rules * AllSiblingRules <> [])
    and (AItems[AIdx].AnchorId >= 0)
    and (IndexOfId(AItems, AItems[AIdx].AnchorId) >= 0)
    and (AItems[AIdx].AnchorId <> AItems[AIdx].Id);   // self-anchor never depends
end;

function TyRelativeSolve(const AItems: TTyRelativeItemArray; const AParent: TRect;
  ASpacing: Integer): TTyRelativePosArray;
var
  n, i, idx, anchorIdx, guard: Integer;
  placed: array of Boolean;
  inCycle: array of Boolean;   // True for items force-placed (their sibling rule is dropped)
  order: array of Integer;
  orderCount: Integer;
  progressed: Boolean;
  pW, pH: Integer;
  r: TTyRelativeRules;
  aPos: TTyRelativePos;
  aItem: TTyRelativeItem;

  { Is item AI ready to place? (No sibling dependency, or its sibling is already placed.) }
  function Ready(AI: Integer): Boolean;
  var ai2: Integer;
  begin
    if not DependsOnSibling(AItems, AI) then Exit(True);
    ai2 := IndexOfId(AItems, AItems[AI].AnchorId);
    Result := (ai2 >= 0) and placed[ai2];
  end;

begin
  n := Length(AItems);
  SetLength(Result, n);
  if n = 0 then Exit;

  pW := AParent.Right - AParent.Left;
  pH := AParent.Bottom - AParent.Top;

  SetLength(placed, n);
  SetLength(inCycle, n);
  SetLength(order, n);
  orderCount := 0;
  for i := 0 to n - 1 do
  begin
    placed[i] := False;
    inCycle[i] := False;
  end;

  { Topological ordering by repeated ready-sweeps. Each pass places every item whose
    sibling (if any) is already placed. If a full pass places NOTHING but items remain,
    the rest form a cycle (or chain into one) — force-place them at the parent origin in
    array order so the loop always terminates. }
  guard := 0;
  while (orderCount < n) and (guard <= n) do
  begin
    progressed := False;
    for i := 0 to n - 1 do
      if (not placed[i]) and Ready(i) then
      begin
        order[orderCount] := i;
        Inc(orderCount);
        placed[i] := True;
        progressed := True;
      end;
    Inc(guard);
    if not progressed then Break;   // remaining items are in a cycle
  end;
  { Force-place any still-unplaced (cycle) items in array order — their sibling rules are
    dropped (inCycle), but parent-align/center still apply below. }
  for i := 0 to n - 1 do
    if not placed[i] then
    begin
      order[orderCount] := i;
      Inc(orderCount);
      placed[i] := True;
      inCycle[i] := True;
    end;

  { Solve in dependency order. }
  for i := 0 to orderCount - 1 do
  begin
    idx := order[i];
    aItem := AItems[idx];
    r := aItem.Rules;

    { Base: parent content origin. }
    Result[idx].Left := AParent.Left;
    Result[idx].Top := AParent.Top;

    { Parent-align (each edge pins to the parent's corresponding content edge). }
    if traAlignParentLeft in r then
      Result[idx].Left := AParent.Left;
    if traAlignParentTop in r then
      Result[idx].Top := AParent.Top;
    if traAlignParentRight in r then
      Result[idx].Left := AParent.Right - aItem.W;
    if traAlignParentBottom in r then
      Result[idx].Top := AParent.Bottom - aItem.H;

    { Center (in parent). CenterInParent = both axes. }
    if (traCenterHorizontal in r) or (traCenterInParent in r) then
      Result[idx].Left := AParent.Left + (pW - aItem.W) div 2;
    if (traCenterVertical in r) or (traCenterInParent in r) then
      Result[idx].Top := AParent.Top + (pH - aItem.H) div 2;

    { Sibling rules — only when this item was placed in TOPOLOGICAL order (not a dropped
      cycle item) AND the anchor resolves to a REAL, already-placed item that is not this
      item itself. A cycle item's sibling rule is dropped entirely (inCycle) so it stays at
      the parent-origin/parent-align/center fallback and never chains off an unordered peer. }
    anchorIdx := IndexOfId(AItems, aItem.AnchorId);
    if (not inCycle[idx]) and (r * AllSiblingRules <> [])
       and (anchorIdx >= 0) and (anchorIdx <> idx) and placed[anchorIdx] then
    begin
      aPos := Result[anchorIdx];   // the anchor's resolved position
      { Horizontal sibling rules. Edge-align first, then position (position wins). }
      if traAlignLeftOf in r then
        Result[idx].Left := aPos.Left;
      if traAlignRightOf in r then
        Result[idx].Left := (aPos.Left + AItems[anchorIdx].W) - aItem.W;
      if trRightOf in r then
        Result[idx].Left := aPos.Left + AItems[anchorIdx].W + ASpacing;
      if trLeftOf in r then
        Result[idx].Left := aPos.Left - ASpacing - aItem.W;
      { Vertical sibling rules. }
      if traAlignTopOf in r then
        Result[idx].Top := aPos.Top;
      if traAlignBottomOf in r then
        Result[idx].Top := (aPos.Top + AItems[anchorIdx].H) - aItem.H;
      if trBelow in r then
        Result[idx].Top := aPos.Top + AItems[anchorIdx].H + ASpacing;
      if trAbove in r then
        Result[idx].Top := aPos.Top - ASpacing - aItem.H;
    end;
  end;
end;

{ --- TTyRelativePanel ------------------------------------------------------------ }

constructor TTyRelativePanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TFPList.Create;
  FSpacing := 8;               { fallback; unused while FSpacingExplicit=False }
  FSpacingExplicit := False;   { follow --spacing (density-aware) until pinned }
  Width := 240;
  Height := 160;
end;

destructor TTyRelativePanel.Destroy;
var
  i: Integer;
begin
  if FItems <> nil then
  begin
    for i := 0 to FItems.Count - 1 do
      Dispose(PRelChildRec(FItems[i]));
    FItems.Free;
    FItems := nil;
  end;
  inherited Destroy;
end;

function TTyRelativePanel.GetStyleTypeKey: string;
begin
  Result := 'TyPanel';   // reuse the TyPanel theme; NO new .tycss selector
end;

function TTyRelativePanel.FindRec(AControl: TControl): Pointer;
var
  i: Integer;
  rec: PRelChildRec;
begin
  Result := nil;
  if (FItems = nil) or (AControl = nil) then Exit;
  for i := 0 to FItems.Count - 1 do
  begin
    rec := PRelChildRec(FItems[i]);
    if rec^.Control = AControl then Exit(rec);
  end;
end;

function TTyRelativePanel.RemoveRec(AControl: TControl): Boolean;
var
  i: Integer;
  rec: PRelChildRec;
begin
  Result := False;
  if FItems = nil then Exit;
  for i := FItems.Count - 1 downto 0 do
  begin
    rec := PRelChildRec(FItems[i]);
    if rec^.Control = AControl then
    begin
      Dispose(rec);
      FItems.Delete(i);
      Result := True;
    end;
  end;
end;

function TTyRelativePanel.GetSpacing: Integer;
begin
  if FSpacingExplicit then
    Result := FSpacing
  else
    Result := ActiveController.Metric('--spacing', 8);
end;

procedure TTyRelativePanel.SetSpacing(AValue: Integer);
var
  was: Integer;
begin
  if AValue < 0 then AValue := 0;
  { #146: compared with the spacing in use -- the theme's, until it is pinned -- not with the
    field, whose 8 under a theme of another --spacing made Spacing := 8 change nothing. }
  was := GetSpacing;
  FSpacingExplicit := True;   { even if the value equals the fallback, the host meant to pin it }
  FSpacing := AValue;
  if was = AValue then Exit;
  PerformLayout;
end;

function TTyRelativePanel.ContentRect: TRect;
begin
  Result := ContentRectOf(Width, Height);
end;

function TTyRelativePanel.ContentRectOf(AWidth, AHeight: Integer): TRect;
var
  S: TTyStyleSet;
  padL, padT, padR, padB, ppi: Integer;
begin
  // The interior after the theme's padding (same inset TTyPanel.RenderTo uses), scaled
  // to the control's DPI exactly like TTyPainter.Scale (MulDiv(logical, ppi, 96)).
  S := CurrentStyle;
  ppi := Font.PixelsPerInch;
  if ppi <= 0 then ppi := 96;
  if tpPadding in S.Present then
  begin
    padL := MulDiv(S.Padding.Left, ppi, 96);
    padT := MulDiv(S.Padding.Top, ppi, 96);
    padR := MulDiv(S.Padding.Right, ppi, 96);
    padB := MulDiv(S.Padding.Bottom, ppi, 96);
  end
  else
  begin
    padL := 0; padT := 0; padR := 0; padB := 0;
  end;
  Result := Rect(padL, padT, AWidth - padR, AHeight - padB);
  InflateRect(Result, -BorderInsetPx, -BorderInsetPx);   // and the BorderWidth band (#115)
  // Never let padding invert the rect (tiny panel + big padding).
  if Result.Right < Result.Left then Result.Right := Result.Left;
  if Result.Bottom < Result.Top then Result.Bottom := Result.Top;
end;

procedure TTyRelativePanel.SetRules(AControl: TControl; ARules: TTyRelativeRules;
  AAnchor: TControl);
var
  rec: PRelChildRec;
begin
  if AControl = nil then Exit;
  // An empty rule set = clear (a child with no rules keeps its own position).
  if ARules = [] then
  begin
    ClearRules(AControl);
    Exit;
  end;
  rec := PRelChildRec(FindRec(AControl));
  if rec = nil then
  begin
    New(rec);
    rec^.Control := AControl;
    FItems.Add(rec);
    // Track the child (and its anchor) so a Free drops the entry.
    AControl.FreeNotification(Self);
  end;
  rec^.Rules := ARules;
  rec^.Anchor := AAnchor;
  if AAnchor <> nil then
    AAnchor.FreeNotification(Self);
  PerformLayout;
end;

function TTyRelativePanel.GetRules(AControl: TControl): TTyRelativeRules;
var
  rec: PRelChildRec;
begin
  rec := PRelChildRec(FindRec(AControl));
  if rec = nil then Result := []
  else Result := rec^.Rules;
end;

function TTyRelativePanel.GetAnchor(AControl: TControl): TControl;
var
  rec: PRelChildRec;
begin
  rec := PRelChildRec(FindRec(AControl));
  if rec = nil then Result := nil
  else Result := rec^.Anchor;
end;

procedure TTyRelativePanel.ClearRules(AControl: TControl);
begin
  if RemoveRec(AControl) then
    PerformLayout;
end;

function TTyRelativePanel.RuledChildCount: Integer;
begin
  if FItems = nil then Result := 0
  else Result := FItems.Count;
end;

function TTyRelativePanel.SolveRules(AWidth, AHeight: Integer; out AControls: TTyRelativeControls;
  out APositions: TTyRelativePosArray): Boolean;
var
  items: TTyRelativeItemArray;
  i, n, m, a: Integer;
  rec: PRelChildRec;
  ctl: TControl;
  slot: array of Integer;    { FItems index -> items index, -1 when not laid out }
begin
  Result := False;
  AControls := nil;
  APositions := nil;
  if FItems = nil then Exit;
  n := FItems.Count;
  if n = 0 then Exit;

  { #174: only the children that are ours now. A control with rules that moved to another parent
    went on being placed by them, in the other parent; its rules stay, and apply again if it
    comes back. A rule anchored to it has no sibling meanwhile. }
  SetLength(slot, n);
  m := 0;
  for i := 0 to n - 1 do
    if PRelChildRec(FItems[i])^.Control.Parent = Self then
    begin
      slot[i] := m;
      Inc(m);
    end
    else
      slot[i] := -1;
  if m = 0 then Exit;

  // Build the solver input from the ruled children. Each item's id = its index in items;
  // the anchor id = the item of the anchor's rec (or -1 when the anchor is nil / not a
  // ruled child of ours — the solver then treats it as no sibling).
  SetLength(items, m);
  SetLength(AControls, m);
  for i := 0 to n - 1 do
  begin
    if slot[i] < 0 then Continue;
    rec := PRelChildRec(FItems[i]);
    ctl := rec^.Control;
    AControls[slot[i]] := ctl;
    items[slot[i]].Id := slot[i];
    items[slot[i]].W := ctl.Width;
    items[slot[i]].H := ctl.Height;
    items[slot[i]].Rules := rec^.Rules;
    items[slot[i]].AnchorId := -1;
    if rec^.Anchor <> nil then
    begin
      a := FItems.IndexOf(FindRec(rec^.Anchor));
      if a >= 0 then items[slot[i]].AnchorId := slot[a];
    end;
  end;

  { Spacing is logical px (it follows the theme's --spacing until pinned); the children's
    sizes and the content rect it is solved with are device px. ContentRect scales its
    padding the same way. }
  APositions := TyRelativeSolve(items, ContentRectOf(AWidth, AHeight),
    MulDiv(GetSpacing, Font.PixelsPerInch, 96));
  Result := True;
end;

function TTyRelativePanel.SizedByRules: Boolean;
var
  i: Integer;
  rec: PRelChildRec;
  centred: Boolean;
begin
  Result := False;
  if not AutoSize then Exit;
  centred := not (WidthIsAnchored or HeightIsAnchored);
  for i := 0 to ControlCount - 1 do
    if Controls[i].IsControlVisible and not TyPlacesItself(Controls[i]) then
    begin
      rec := PRelChildRec(FindRec(Controls[i]));
      if (rec = nil) or (Controls[i].Align <> alNone) then Exit(False);
      Result := True;
      centred := centred and (rec^.Rules * AllSiblingRules = [])
        and (rec^.Rules * [traCenterHorizontal, traCenterInParent] <> [])
        and (rec^.Rules * [traCenterVertical, traCenterInParent] <> []);
    end;
  if centred then Result := False;
end;

function TTyRelativePanel.SizeForRules(AWidth, AHeight: Integer; out AStart: TPoint): TSize;
const
  Ample = 10000;   // px: a panel in which the padding does not eat all of the content
var
  ruled: TTyRelativeControls;
  positions: TTyRelativePosArray;
  i, right, bottom: Integer;
  content: TRect;
begin
  Result := Size(AWidth, AHeight);
  content := ContentRectOf(Ample, Ample);
  AStart := content.TopLeft;
  if not SolveRules(AWidth, AHeight, ruled, positions) then Exit;
  AStart := Point(MaxInt, MaxInt);
  right := -MaxInt;
  bottom := -MaxInt;
  for i := 0 to High(ruled) do
    if ruled[i].IsControlVisible then
    begin
      AStart.X := Min(AStart.X, positions[i].Left);
      AStart.Y := Min(AStart.Y, positions[i].Top);
      right := Max(right, positions[i].Left + ruled[i].Width);
      bottom := Max(bottom, positions[i].Top + ruled[i].Height);
    end;
  Result.cx := right - AStart.X + Ample - (content.Right - content.Left);
  Result.cy := bottom - AStart.Y + Ample - (content.Bottom - content.Top);
end;

procedure TTyRelativePanel.PerformLayout;
var
  ruled: TTyRelativeControls;
  positions: TTyRelativePosArray;
  i, dx, dy: Integer;
  start: TPoint;
  fits: TSize;
begin
  if FInLayout then Exit;
  if not SolveRules(Width, Height, ruled, positions) then Exit;

  { #760: a panel that is as large as they are, and no more, holds all that show: they start where
    the content does. On an axis on which it has another size, by its Align or its Constraints, the
    rules count from its edges. }
  dx := 0;
  dy := 0;
  if SizedByRules then
  begin
    fits := SizeForRules(Width, Height, start);
    if not WidthIsAnchored and (fits.cx = Width) then dx := ContentRect.Left - start.X;
    if not HeightIsAnchored and (fits.cy = Height) then dy := ContentRect.Top - start.Y;
  end;

  FInLayout := True;
  try
    for i := 0 to High(ruled) do
      // Keep each child's own Width/Height; only place its Left/Top.
      ruled[i].SetBounds(positions[i].Left + dx, positions[i].Top + dy, ruled[i].Width,
        ruled[i].Height);
  finally
    FInLayout := False;
  end;
end;

procedure TTyRelativePanel.DoAutoSize;
const
  Kept = [csAutoSizeKeepChildLeft, csAutoSizeKeepChildTop];
begin
  if not SizedByRules then
  begin
    inherited DoAutoSize;
    Exit;
  end;
  ControlStyle := ControlStyle + Kept;
  try
    inherited DoAutoSize;
  finally
    ControlStyle := ControlStyle - Kept;
  end;
end;

procedure TTyRelativePanel.SetAutoSize(AValue: Boolean);
begin
  if AutoSize = AValue then Exit;
  inherited SetAutoSize(AValue);
  if not AValue then PerformLayout;   // the rules count from the panel's edges again
end;

procedure TTyRelativePanel.CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
  WithThemeSpace: Boolean);
var
  fits, again: TSize;
  start: TPoint;
begin
  if not SizedByRules then
  begin
    inherited CalculatePreferredSize(PreferredWidth, PreferredHeight, WithThemeSpace);
    Exit;
  end;
  { As large as the children are, but only when they fit into a panel of that size. One beside a
    child at the right end is past the end of a panel of any width, and it would grow without end. }
  fits := SizeForRules(Width, Height, start);
  again := SizeForRules(fits.cx, fits.cy, start);
  if again.cx > fits.cx then PreferredWidth := Width else PreferredWidth := fits.cx;
  if again.cy > fits.cy then PreferredHeight := Height else PreferredHeight := fits.cy;
end;

procedure TTyRelativePanel.Resize;
begin
  inherited Resize;
  PerformLayout;
end;

procedure TTyRelativePanel.Notification(AComponent: TComponent; Operation: TOperation);
var
  i: Integer;
  rec: PRelChildRec;
  didChange: Boolean;
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent is TControl) then
  begin
    didChange := False;
    // Drop the removed control's own rec.
    if RemoveRec(TControl(AComponent)) then didChange := True;
    // Any rec that anchored to it loses its anchor (its sibling rules then fall back to
    // parent origin in the solver; keep the rec so parent/center rules still apply).
    if FItems <> nil then
      for i := 0 to FItems.Count - 1 do
      begin
        rec := PRelChildRec(FItems[i]);
        if rec^.Anchor = AComponent then
        begin
          rec^.Anchor := nil;
          didChange := True;
        end;
      end;
    if didChange and not (csDestroying in ComponentState) then
      PerformLayout;
  end;
end;

end.
