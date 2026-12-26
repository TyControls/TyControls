unit tyControls.Popover;
{$mode objfpc}{$H+}

{ TTyPopover — a themed popup that can HOST REAL CONTROLS.

  The gap it fills is functional, not cosmetic: TTyHint and TTyBalloonHint can only show
  TEXT. There is currently no way at all to pop a small panel with a couple of buttons in
  it beside a control — the "are you sure? [Yes] [No]" flyout, the little colour/format
  editor hanging off a toolbar button, the filter box. Popconfirm is that pattern, and it
  is built on this.

  It is a NON-VISUAL COMPONENT (the TTyBalloonHint / TTyNotification pattern): drop one on
  a form, point Content at the container you filled in the designer, point Target at the
  control it belongs to, and call Show. It cannot be an in-place control because it must
  float ABOVE everything — including windowed controls, which clip anything painted on the
  form's own canvas — so, exactly like TTyPopupSurface and TTyBalloonHint, it OWNS A WINDOW:
  a bare borderless fsStayOnTop form that paints the body + arrow with TTyPainter.

  Why Content is a control the app already owns, rather than a container this component
  creates: the whole point is that the app puts REAL controls inside, and the only place a
  developer can build those is the designer, on a form. So the popup ADOPTS an existing
  container into its window on Show and RELEASES it back to its original parent on Hide —
  TTyPopupSurface's battle-tested AdoptContent/ReleaseContent, which is how the ribbon
  already moves live control trees into a flyout. Every such move makes the content's window
  handles anew; with KeepContent on (#658) the popup keeps the content between two showings
  instead, and Prepare makes the handles before the first one.

  Everything that is a RULE — where the popup lands, which way it flips, what its frame
  holds — is a free function taking plain ints, so the whole geometry is exercisable with
  no window and no screen. Only putting the window up needs a real machine; verify the LOOK
  there. (Body and arrow are one outline -- TTyPainter.FillPointerShape -- so no border runs
  across the arrow's base, and the base is kept on the straight run between the body's
  rounded corners: TyPopoverTipMargin.) }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, Graphics, ExtCtrls, LCLType, LCLIntf,
  LCLVersion, LMessages,   // the user-input handler's signature differs by LCL version
  tyControls.Types, tyControls.Animation, tyControls.Component, tyControls.Painter, tyControls.Base,
  tyControls.Controller, tyControls.StyleModel;

const
  { Built-in logical-px defaults (96-PPI baseline) for the popover's own metrics. A skin
    retunes each through the named theme metric beside it (the v3/C convention); these are
    only what a theme that sets none of them falls back to. Every one is scaled to device px
    at its call site. }
  TyPopoverArrowSize = 8;   // the arrow's HALF-BASE and its strip thickness (TTyBalloonHint's
                            // pointer does both with one number, and the two must agree or
                            // the triangle stops being a right-angled 45 deg wedge)
  TyPopoverOffset    = 4;   // gap between the anchor's edge and the popup FRAME's near edge
  TyPopoverTitleGap  = 6;   // gap between the title line and the content
  TyPopoverMoveDistance = 8; // how far the popup travels in as it appears (MoveEffect)

  { The animation times' fallbacks, in MILLISECONDS (the scroll bar's fade times, 120/200,
    are the nearest relatives; a popover is a bigger, nearer surface, so a little quicker to
    leave). AnimationOptions.ShowingAnimationTime / HidingAnimationTime override them per
    instance; -1 there means "the theme's". }
  TyPopoverShowDuration = 150;
  TyPopoverHideDuration = 100;

  { #720. How long the pointer must have been away from both the target and the popover before
    CloseOnMouseLeave closes it, in ms (TyMenuHoverOpenDelay is its relative). }
  TyPopoverLeaveDelay = 300;

  { The metric token each constant backs. Named constants rather than inline literals because
    several call sites (the layout, the measurement, the tests) must agree on the spelling —
    a typo in one would silently fall back to the default and the geometry would drift from
    the measurement. }
  TyPopoverArrowSizeVar = '--popover-arrow-size';
  TyPopoverOffsetVar    = '--popover-offset';
  TyPopoverTitleGapVar  = '--popover-title-gap';
  TyPopoverMoveDistanceVar = '--popover-move-distance';
  TyPopoverShowDurationVar = '--popover-show-duration';   // unitless ms, like --scrollbar-auto-hide
  TyPopoverHideDurationVar = '--popover-hide-duration';

type
  { Which side OF THE ANCHOR the popup body sits on. psvTop means the body is ABOVE the
    anchor (and its arrow therefore hangs off its own BOTTOM edge). }
  TTyPopoverSide = (psvTop, psvBottom, psvLeft, psvRight);

  { Where the popup sits along the edge it shares with the anchor. palStart/palEnd line the
    popup's near/far edge up with the anchor's; palCenter centres it. }
  TTyPopoverAlign = (palStart, palCenter, palEnd);

  { The twelve placements, named as Ant Design names them: the side first, then the
    alignment along it. Deliberately a flat enum rather than a (side, align) pair of
    properties: this is the ONE thing a designer sets, and one drop-down of twelve reads
    better than two that can be combined into the same twelve. TyPopoverSide/TyPopoverAlign
    split it back apart for the rules. }
  TTyPopoverPlacement = (
    ppTop, ppTopLeft, ppTopRight,
    ppBottom, ppBottomLeft, ppBottomRight,
    ppLeft, ppLeftTop, ppLeftBottom,
    ppRight, ppRightTop, ppRightBottom);

  { The target's edge a flyout panel lies along (DevExpress TdxFlyoutPanelAlign, same names;
    nothing else in the library or the LCL spells them). }
  TTyFlyoutPanelAlign = (fpaTop, fpaBottom, fpaLeft, fpaRight);

  { What took a popover down.
      phrCode         -- the application: Hide, or anything that hides on its behalf (the
                         Content being freed or replaced while it is up; #720: what a popover
                         without the focus stands at going away or moving).
      phrClickOutside -- CloseOnClickOutside: the popup window lost the activation; #720: one
                         that never had it saw a press elsewhere, or its form lose it.
      phrEscape       -- CloseOnEscape: Escape in the popup window; #720: or, while it is up
                         without the focus, one the focused control had no use for.
      phrMouseLeave   -- #720. CloseOnMouseLeave: the pointer went away. }
  TTyPopoverHideReason = (phrCode, phrClickOutside, phrEscape, phrMouseLeave);

  { Where the popup window goes and where its arrow points. Frame/TipX/TipY are in the SAME
    coordinate space as the work area handed to TyPopoverPlace (screen px at runtime; the
    tests pass a synthetic rect, which is exactly why it is a parameter).
      Frame   — the whole popup window: the body PLUS the arrow strip on the anchor side.
      Side    — the side actually used, AFTER any flip. Never assume it is the requested one.
      Flipped — True when the requested side had no room and the opposite one did.
      TipX/Y  — the arrow's apex, ON the frame's near edge, aimed at the anchor's centre. }
  TTyPopoverGeometry = record
    Frame: TRect;
    Side: TTyPopoverSide;
    Flipped: Boolean;
    TipX, TipY: Integer;
  end;

  { The insides of the popup frame, in DEVICE px relative to the frame's top-left. Every rect
    may be EMPTY, and empty always means "there is nothing here" — never "it moved".
      BodyRect    — the rounded body (the frame minus the arrow strip). Empty => the strip
                    ate the whole frame, so there is no popup to draw at all.
      ArrowRect   — the triangle's bounding box (empty => no arrow).
      ArrowTip    — the triangle's apex, on the frame's near edge.
      TitleRect   — the title's line band (empty => no title, or nothing fits).
      ContentRect — where the hosted control is put (empty => nothing fits). }
  TTyPopoverLayout = record
    BodyRect: TRect;
    ArrowRect: TRect;
    ArrowTip: TPoint;
    TitleRect: TRect;
    ContentRect: TRect;
  end;

{ --- Pure rules / geometry (headless-testable; no component, no window, no theme) ------- }

{ The side of the anchor a placement puts the body on. }
function TyPopoverSide(APlacement: TTyPopoverPlacement): TTyPopoverSide;

{ The alignment a placement asks for along the shared edge. }
function TyPopoverAlign(APlacement: TTyPopoverPlacement): TTyPopoverAlign;

{ Re-compose a placement from its two halves — the inverse of the two functions above, and
  what a flip needs: flipping changes only the SIDE, and the user's alignment must survive
  it (a ppBottomLeft that flips is a ppTopLeft, never a ppTop). }
function TyPopoverPlacementOf(ASide: TTyPopoverSide; AAlign: TTyPopoverAlign): TTyPopoverPlacement;

{ The side a flip lands on. }
function TyPopoverOppositeSide(ASide: TTyPopoverSide): TTyPopoverSide;

{ True when the popup stacks along the Y axis (above/below the anchor), so its arrow strip
  eats HEIGHT and its alignment slides along X. A flip never changes this — that is the
  whole reason the frame can be measured before the flip is known. }
function TyPopoverSideIsVertical(ASide: TTyPopoverSide): Boolean;

{ Where an AFrameW x AFrameH popup goes, and which way its arrow points.
    AAnchor    — the control's rect, in the same space as AWorkArea.
    AFrameW/H  — the whole window, arrow strip included (TyPopoverFrameSize computes it).
    APlacement — what the user asked for.
    AOffset    — gap between the anchor's edge and the frame's near edge.
    AArrowSize — the arrow's half-base; needed here only to keep the tip far enough from the
                 frame's corners that the triangle's base still lands ON the frame.
    ACornerInset — how much further in from each end of the edge the base must stay: the
                 body's corner radius (plus its border), so the wedge leaves the outline on
                 the STRAIGHT run between two rounded corners rather than on a curve. 0 = the
                 old rule. A frame too short for both margins falls back to AArrowSize alone.

  Main axis (the side): the requested side is honoured when the frame fits between the anchor
  and the work-area edge. When it does not and the OPPOSITE side does, the popup FLIPS — that
  is the entire overflow strategy on this axis, and it is why a popover never covers the thing
  it belongs to. When NEITHER side fits, the requested side is kept: there is no right answer
  left, so the caller's own request wins rather than a second wrong one.
  The frame is deliberately NOT clamped along this axis: a popup that slides away from its
  anchor stops reading as belonging to it, and its arrow would be pointing at nothing.

  Cross axis (the alignment): aligned as asked, then CLAMPED into the work area — here sliding
  is exactly right, because the popup stays beside its anchor either way. The tip is aimed at
  the anchor's centre and then clamped into the frame, so a popup that had to slide keeps a
  well-formed arrow (it just no longer points at the middle).

  Headless-safe: no control state, no handle, no screen — the tests call it directly. }
function TyPopoverPlace(const AAnchor: TRect; AFrameW, AFrameH: Integer;
  const AWorkArea: TRect; APlacement: TTyPopoverPlacement;
  AOffset, AArrowSize: Integer; ACornerInset: Integer = 0): TTyPopoverGeometry;

{ How far from each end of an edge AExtent long the arrow's apex must stay: the half-base
  plus ACornerInset, or the half-base alone when the edge is too short for both. The one
  rule TyPopoverPlace and TyPopoverLayout share, so the tip the placement aims and the
  wedge the layout carves cannot disagree. }
function TyPopoverTipMargin(AExtent, AArrowSize, ACornerInset: Integer): Integer;

{ The tip's frame-local cross-axis coordinate — the one number TyPopoverLayout needs out of a
  geometry, and the only place the two coordinate spaces meet. }
function TyPopoverTipLocal(const AGeometry: TTyPopoverGeometry): Integer;

{ Pure geometry for the frame's insides. All inputs/outputs are DEVICE px.
    AFrameW/H  — the whole window.
    ASide      — the side the popup ACTUALLY landed on (post-flip); it decides which edge the
                 arrow strip is carved out of.
    ATipLocal  — the tip's cross-axis coordinate, frame-local (TyPopoverTipLocal).
    AShowArrow — carve the strip at all. Off => the body IS the frame.
    AHasTitle  — reserve the title's line at the top of the content band.
    APadL..B   — the themed padding (the content band's insets INSIDE the body).
    ATitleH    — the measured title line height.
    ATitleGap  — the gap between the title and the content; spent only when BOTH are there.
    AArrowSize — the arrow's half-base and the strip's thickness.
    ACornerInset — as TyPopoverPlace's: keeps the wedge on the straight run of the edge.

  The frame is carved in one order: strip, then body, then padding, then title, then content.
  The content is the only elastic part, and it collapses to empty rather than showing a sliver
  — a frame too small for its content is a mis-measured popover, not a layout to defend.
  A degenerate frame (zero/negative size, padding that eats the body, a strip thicker than the
  frame) leaves every rect empty rather than inverted. }
function TyPopoverLayout(AFrameW, AFrameH: Integer; ASide: TTyPopoverSide; ATipLocal: Integer;
  AShowArrow, AHasTitle: Boolean;
  APadL, APadT, APadR, APadB, ATitleH, ATitleGap, AArrowSize: Integer;
  ACornerInset: Integer = 0): TTyPopoverLayout;

{ The frame that holds AContentW x AContentH of content whole — the INVERSE of TyPopoverLayout:
  feed the result back in as AFrameW/AFrameH (same other arguments) and ContentRect comes out
  exactly AContentW x AContentH. Device px throughout; this is what Show measures to.
  Note the width is not a function of the title: the title is single-line and ellipsised (like
  every other text in this library), so a long one shows 'Confirm dele…' rather than stretching
  the popup out from under its content. }
function TyPopoverFrameSize(AContentW, AContentH: Integer; ASide: TTyPopoverSide;
  AShowArrow, AHasTitle: Boolean;
  APadL, APadT, APadR, APadB, ATitleH, ATitleGap, AArrowSize: Integer): TSize;

{ The arrow triangle's three points, frame-local: the apex plus its two base corners, derived
  from a layout's ArrowRect + ArrowTip. False (and untouched outs) when there is no arrow.
  Split out of the paint so the triangle the window fills is a rule the tests can read. }
function TyPopoverArrowPoints(const ALayout: TTyPopoverLayout; ASide: TTyPopoverSide;
  out ATip, ABase1, ABase2: TPoint): Boolean;

{ Where a flyout panel goes: INSIDE the target, lying along its AAlign edge -- an auto-hide
  tool bar sliding out over the control it belongs to. Its length is that edge's (the target's
  width for fpaTop/fpaBottom, its height for fpaLeft/fpaRight) and its thickness AThickness
  (the content's designed size, wrapped in the body's padding). It does not flip -- it is
  pinned to an edge -- but it is kept on the work area: slid in from the right/bottom first,
  then the left/top, so one bigger than the work area hugs the reading edge (TyPopoverPlace's
  cross-axis order). Same coordinate space as the inputs; headless-safe. }
function TyFlyoutPlace(const ATarget: TRect; AThickness: Integer; AAlign: TTyFlyoutPanelAlign;
  const AWorkArea: TRect): TRect;

{ A flyout's MoveEffect start: it slides out FROM its edge, so it starts ADistance further
  towards that edge (fpaTop: higher) and travels into the target. }
procedure TyFlyoutMoveOffset(AAlign: TTyFlyoutPanelAlign; ADistance: Integer;
  out ADX, ADY: Integer);

{ The side a flyout reports in its TTyPopoverGeometry: the body sits on the inner side of the
  edge (fpaTop -> psvBottom). It carries no arrow, so nothing is drawn from it; it is there
  for the code that reads a geometry's Side. }
function TyFlyoutSide(AAlign: TTyFlyoutPanelAlign): TTyPopoverSide;

{ MoveEffect's start: where the frame sits, relative to where it lands, when it begins to
  move in. It comes from the far side -- the opposite of the way its arrow points -- and
  travels towards the anchor: a popup below its anchor starts ADistance lower and rises. }
procedure TyPopoverMoveOffset(ASide: TTyPopoverSide; ADistance: Integer; out ADX, ADY: Integer);

{ Whether this widgetset can fade a top-level window: True where LCL's AlphaBlend reaches the
  window (Win32, Cocoa, Qt5/6 on X11, GTK2/GTK3 on X11 under a compositing window manager),
  False on Wayland (no client-side window opacity). Where it is False FadeEffect does nothing
  and the popup shows and hides at once; MoveEffect still plays. A GTK desktop without a
  compositor cannot be told apart from here: the fade is asked for and the window simply stays
  opaque. }
function TyPopoverFadeSupported: Boolean;

type
  TTyPopover = class;
  TTyCustomPopover = class;

  { #296. Something that drops a popover -- a tool button with a DropdownPopover -- and has to
    know about it without taking the host's OnShow / OnHide: it draws itself pressed while the
    popover is up, and a press on it is its own to answer, not a click outside. A component
    implements this and registers with TTyCustomPopover.AddObserver. }
  ITyPopoverObserver = interface
    ['{5B8E0F1C-7A2D-4E63-9C41-2F6D8A3B1E70}']
    { The popover went up or down: Showing has just changed (HideReason says why it went down).
      Called as the change happens -- before OnShow, and as a dismissal starts, not when a
      fade-out ends. }
    procedure PopoverShowingChanged(APopover: TTyCustomPopover);
    { The control a press on which the observer answers itself, as one on Target is answered
      by Target's own handler: when the popup window loses the activation to a press there,
      the popover stays up for that click (see CloseOnClickOutside). nil: none. }
    function PopoverPressAnchor(APopover: TTyCustomPopover): TControl;
  end;

  { #296. A component that can say whether it still holds a reference to another one -- what
    TyDropFreeNotificationLink asks both sides before it cuts the link between them. }
  ITyComponentReferrer = interface
    ['{8C2A61D4-3F57-4B9E-A0D2-71E5C93B4F18}']
    function RefersTo(AComponent: TComponent): Boolean;
  end;

  { DevExpress TdxCalloutPopupAnimationOptions, member for member: how a popover appears and
    goes away. Only consulted while the popover's AnimationsEnabled is True and its
    controller has animations on.
      FadeEffect           -- fade in on show, out on hide (where TyPopoverFadeSupported).
      MoveEffect           -- move in towards the anchor on show. Hiding does not move back:
                              it only fades, as DevExpress's does.
      ShowingAnimationTime -- ms for the show; -1 = the theme's --popover-show-duration.
      HidingAnimationTime  -- ms for the hide; -1 = the theme's --popover-hide-duration.
    A time of 0 is no animation for that half. }
  { DevExpress's FlyoutPanel, member for member: show the popover as a panel lying along one
    edge of its target instead of a bubble beside it.
      Active -- the flyout style. Off (the default) = the arrowed bubble.
      Align  -- which edge of the target (default fpaTop, as DevExpress's).
    With Active on, Placement and ShowArrow are not consulted: there is no arrow and no strip,
    the panel spans the edge's whole length and is as thick as the content's designed size
    (plus padding and title), and it does not flip. ShowAt's rect is the target. }
  TTyPopoverFlyoutPanel = class(TPersistent)
  private
    FOwner: TPersistent;
    FActive: Boolean;
    FAlign: TTyFlyoutPanelAlign;
  protected
    function GetOwner: TPersistent; override;
  public
    constructor Create(AOwner: TPersistent);
    procedure Assign(Source: TPersistent); override;
  published
    property Active: Boolean read FActive write FActive default False;
    property Align: TTyFlyoutPanelAlign read FAlign write FAlign default fpaTop;
  end;

  TTyPopoverAnimationOptions = class(TPersistent)
  private
    FOwner: TPersistent;
    FFadeEffect: Boolean;
    FMoveEffect: Boolean;
    FShowingAnimationTime: Integer;
    FHidingAnimationTime: Integer;
    procedure SetShowingAnimationTime(AValue: Integer);
    procedure SetHidingAnimationTime(AValue: Integer);
  protected
    function GetOwner: TPersistent; override;
  public
    constructor Create(AOwner: TPersistent);
    procedure Assign(Source: TPersistent); override;
  published
    property FadeEffect: Boolean read FFadeEffect write FFadeEffect default True;
    property MoveEffect: Boolean read FMoveEffect write FMoveEffect default True;
    property ShowingAnimationTime: Integer read FShowingAnimationTime
      write SetShowingAnimationTime default -1;
    property HidingAnimationTime: Integer read FHidingAnimationTime
      write SetHidingAnimationTime default -1;
  end;

  { The popover's window. A plain borderless TForm (TTyBalloonHint's shell) rather than a
    TTyPopupSurface, because a popover needs three things that surface does not offer: an
    arrow, a title, and a dismiss rule the app can turn OFF (CloseOnClickOutside). What it
    DOES borrow from TTyPopupSurface is the hard-won Color lesson — see TTyPopover.Show.

    It holds no state of its own: it paints by calling back into the component, so the card
    is fully renderable with no window at all. }
  TTyPopoverWindow = class(TForm)
  private
    FOwnerPop: TTyCustomPopover;
    FSide: TTyPopoverSide;
    FTipLocal: Integer;
    FNativeTransparency: Boolean;
    { Combine the rounded body and arrow on backends that support window regions. }
    procedure ApplyShape;
    procedure DoDeactivate(Sender: TObject);
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor CreateNew(AOwner: TComponent; Num: Integer = 0); reintroduce;
    { #658. Every scaling of the window to another DPI comes through here, and it scales what
      is in the window with it. A content that is only kept here is its own form's to scale,
      so it goes home first; the popover takes it back at the next showing. }
    procedure AutoAdjustLayout(AMode: TLayoutAdjustmentPolicy; const AFromPPI, AToPPI,
      AOldFormWidth, ANewFormWidth: Integer); override;
  end;

  TTyCustomPopover = class(TTyComponent, ITyComponentReferrer)
  private
    FTarget: TControl;
    FContent: TWinControl;
    FPlacement: TTyPopoverPlacement;
    FTitle: TCaption;
    FShowArrow: Boolean;
    FCloseOnClickOutside: Boolean;
    FCloseOnEscape: Boolean;
    FActivateOnPopup: Boolean;      // #720
    FCloseOnMouseLeave: Boolean;
    FStyleClass: string;
    FStyleOverride: string;
    { The StyleOverride block, resolved once per (text, model, theme version) -- the base
      controls' cache rule: var(--...) in it re-binds after a theme switch. }
    FOvrSet: TTyStyleSet;
    FOvrText: string;
    FOvrModel: TObject;
    FOvrVer: Cardinal;
    FOvrValid: Boolean;
    FController: TTyCustomStyleController;
    FOnShow: TNotifyEvent;
    FOnHide: TNotifyEvent;
    FWin: TTyPopoverWindow;
    FShowing: Boolean;
    { The content's own life before we borrowed it, restored verbatim on Hide. FAdopted is
      the guard rather than "FContent <> nil": Content is a published property that outlives
      the popup, so its being set says nothing about whether we currently hold it. }
    FAdopted: Boolean;
    FOrigParent: TWinControl;
    FOrigAlign: TAlign;
    FOrigBounds: TRect;
    FOrigVisible: Boolean;
    { #658. KeepContent, and FKept: the popup is closed and still has the content (FAdopted
      stays True). A kept content has its own size again, FOrigBounds', until the application
      gives it another. FHomePPI is the scale of its own form when it was taken, which
      FOrigBounds is in; FContentPPI the scale it is at itself -- another one once the popup
      window was scaled with the content in it. }
    FKeepContent: Boolean;
    FKept: Boolean;
    FHomePPI: Integer;
    FContentPPI: Integer;
    { Animation. Two animators, because the two effects do not run the same way: the fade
      goes 0 -> 1 on show and back to 0 on hide, while the move only ever goes in (a hide
      fades where the popup stands). Progress 1 = settled. FAnimActive: a show or hide is
      being animated right now (the timer is, or is about to be, ticking). FHiding: Hide was
      called and the window is fading out -- Showing is already False, the content is still
      adopted, OnHide has not fired yet. FFadeOn: we turned the window's AlphaBlend on and
      owe it a reset. }
    FFlyoutPanel: TTyPopoverFlyoutPanel;
    FAnimationsEnabled: Boolean;
    FAnimationOptions: TTyPopoverAnimationOptions;
    FFadeAnim: TTyAnimator;
    FMoveAnim: TTyAnimator;
    FAnimFade: Boolean;
    FAnimMove: Boolean;
    FAnimActive: Boolean;
    FHiding: Boolean;
    FFadeOn: Boolean;
    FAnimTimer: TTimer;
    FRestFrame: TRect;     // where the frame lands: the placement, untouched by the animation
    FMoveDX, FMoveDY: Integer;   // MoveEffect's start, relative to FRestFrame (device px)
    FHideReason: TTyPopoverHideReason;
    { A press on Target took the activation away and the popover let it through: it waits,
      still up, until that click is over (SettleTargetPress). FPressTimer polls the buttons in
      case the button-up never reaches LCL; FPressUpSeen: the last poll saw them all up;
      FSettleQueued: a button-up was announced and its settle may still be in the async
      queue. }
    FTargetPress: Boolean;
    FPressUpSeen: Boolean;
    FSettleQueued: Boolean;
    FPressTimer: TTimer;
    { #296. The components that registered as ITyPopoverObserver (AddObserver), in the order
      they did. Kept as components, each FreeNotification-tracked, so one that is freed leaves
      the list by itself. }
    FObservers: TFPList;
    { #296. The control ShowFor last put the popover up for (nil: shown by ShowAt alone), and
      the one a ShowFor under way passes down to BeginShowing. }
    FShownFor: TControl;
    FPendingFor: TControl;
    { #720. FPassive: the popover is up without the activation: the user has not clicked into it,
      or has gone on from it into a popover that came up over it. Nothing tells it to go then,
      so it watches: the application's input, the active form, and on a timer the pointer and
      what it stands at. FActiveSeen: the last look found the window active all the same. }
    FPassive: Boolean;
    FActiveSeen: Boolean;
    { #745. Of a passive one: a window opened from inside has the activation, or had it last -- the
      list of a combo box, a menu, another popover. It is an ordinary popover for all that, and
      does not go by what it stands at. FHandedFrom: the last window that had closed as the
      activation went on to a form that is not this popover's (only compared, it may be gone). }
    FLent: Boolean;
    FHandedFrom: TCustomForm;
    FInputHooked: Boolean;
    FPassiveHooked: Boolean;
    FWatchTimer: TTimer;
    { FHostForm: the form the popover was put up over (looked up before it is used, it may be
      gone). For a passive one: where that form was, and whether it and the control have been
      seen on screen. FActiveForm: the form that has the activation meanwhile. }
    FHostForm: TCustomForm;
    FHostBounds: TRect;
    FHostShown: Boolean;
    FAnchorShown: Boolean;
    FActiveForm: TCustomForm;
    { CloseOnMouseLeave: the rect the popover was put up at, whether the pointer has been over
      that or the popover since, and for how long it has been away from both. FUserInside: the
      user has clicked or typed in the popover. FModalLevel: the application's, at the showing. }
    FAnchorRect: TRect;
    FPointerSeen: Boolean;
    FOutsideMs: Integer;
    FUserInside: Boolean;
    FModalLevel: Integer;
    procedure SetShownFor(AValue: TControl);
    function GetShownFor: TControl;
    { Tell every observer that Showing changed. }
    procedure NotifyObservers;
    { True when the pointer is pressed on a control an observer answers presses on. }
    function PressedOnObserverAnchor: Boolean;
    { The hide, with its reason: Hide is Dismiss(phrCode). The reason is recorded when the
      dismissal starts (Showing drops), not when a fade-out ends. }
    procedure Dismiss(AReason: TTyPopoverHideReason);
    { The popup window lost the activation (its OnDeactivate). }
    procedure WindowDeactivated;
    { The user turned to something else: CloseOnClickOutside's dismissal, now or -- on a press
      on Target -- once the click is over. }
    procedure WentElsewhere;
    { #720. The control the popover is up for; Target when it was put up at a rect. }
    function AnchorControl: TControl;
    { Whether AForm is the popup window, or was opened from inside it: a drop-down, a menu,
      another popover. }
    function IsOwnWindow(AForm: TCustomForm): Boolean;
    { #745. Whether this ordinary popover has a dialog over it that came up while something of
      its own had the activation: that is something of its own as well. }
    function DialogOverLent: Boolean;
    { Whether something opened from inside has the focus: the popover that came up over this one
      and that the user clicked into. It depends on that, then, whether the user goes away. }
    function FocusInOpened: Boolean;
    { The popover goes up at AAnchorScreen: passive or not, and what there is to watch. }
    procedure StartWatch(const AAnchorScreen: TRect);
    { It is without the activation from here on. }
    procedure BeginPassive;
    { Hook and unhook what is watched, by what the popover is at the moment. }
    procedure SyncWatch;
    procedure WatchTimerTick(Sender: TObject);
    { It has the activation: from here on it is as one that was activated. }
    procedure EndPassive;
    { What a passive popover stands at is not there any more, or not where it was. }
    function AnchorGone: Boolean;
    { The pointer is over the target, over the popover, or in the gap between them. }
    function PointerOver: Boolean;
    { CloseOnMouseLeave waits: the user is working in the popover, or in something opened from
      inside it. }
    function HeldOpen: Boolean;
    { A mouse button went down on ASender / a key went to it. }
    procedure PressSeen(ASender: TObject);
    procedure KeySeen(ASender: TObject);
    { Whether an Escape that a control of AForm had no use for closes this passive popover. }
    function TakesEscapeFrom(AForm: TCustomForm): Boolean;
    { Whether a passive popover that came up over this one takes the Escape first. }
    function LeavesEscape: Boolean;
    { The hooks of a passive popover: the keys the focused control left, the active form, the
      application. }
    procedure AppUnhandledKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ActiveFormChanged(Sender: TObject; Form: TCustomForm);
    procedure FormVisibleChanged(Sender: TObject; Form: TCustomForm);
    procedure AppDeactivated(Sender: TObject);
    procedure SetCloseOnMouseLeave(AValue: Boolean);
    { Start / stop waiting for the press on Target to be over. Dropping it settles nothing. }
    procedure HoldForTargetPress;
    procedure DropTargetPress;
    procedure PressTimerTick(Sender: TObject);
    { LCL announces every mouse and key message here before the control gets it: a button
      coming up ends the press, and the settle is queued behind that message. The handler's
      type is LCL's and changed with Lazarus 5.0 (a message number before, the message
      itself from then on), so the handler only hands the number on. }
    {$IF LCL_FULLVERSION >= 4990000}
    procedure AppUserInput(Sender: TObject; var Msg: TLMessage);
    {$ELSE}
    procedure AppUserInput(Sender: TObject; Msg: Cardinal);
    {$ENDIF}
    procedure UserInputMessage(ASender: TObject; AMsg: Cardinal);
    procedure AsyncSettle(Data: PtrInt);
    procedure SetAnimationOptions(AValue: TTyPopoverAnimationOptions);
    procedure SetFlyoutPanel(AValue: TTyPopoverFlyoutPanel);
    { Whether the arrow (and its strip) is part of the frame: ShowArrow, and never in the
      flyout style. }
    function ArrowShown: Boolean;
    procedure SetAnimationsEnabled(AValue: Boolean);
    procedure AnimTimerTick(Sender: TObject);
    procedure StartAnimTimer;
    { Stop animating and put the window's opacity back; the window stays where it is. }
    procedure StopAnimation;
    { Paint the current animation frame onto the window: its opacity and its position. }
    procedure ApplyAnimFrame;
    { The animation reached its end: a show settles at FRestFrame, opaque; a hide finishes. }
    procedure AnimationFinished;
    { The hide's bookkeeping, done now: content home, window down, opacity reset, OnHide. }
    procedure FinishHide;
    { Times in ms and the move distance in device px: the options, else the theme. }
    function ShowDurationMs: Integer;
    function HideDurationMs: Integer;
    function MoveDistanceAt(APPI: Integer): Integer;
    function WantsFade: Boolean;
    function WantsMove: Boolean;
    procedure SetTarget(AValue: TControl);
    procedure SetContent(AValue: TWinControl);
    procedure SetKeepContent(AValue: Boolean);
    procedure SetPlacement(AValue: TTyPopoverPlacement);
    procedure SetTitle(const AValue: TCaption);
    procedure SetShowArrow(AValue: Boolean);
    procedure SetStyleClass(const AValue: string);
    procedure SetStyleOverride(const AValue: string);
    procedure SetController(AValue: TTyCustomStyleController);
    { A repaint after a style input changed: the window's own Color too, since it is the
      body's fill (EnsureWindow) and the corners/strip erase to it. }
    procedure Restyle;
    { The StyleOverride block as a style set (cached), EmptyStyleSet without one. }
    function OverrideSet: TTyStyleSet;
    { The theme metrics in LOGICAL px (each call site scales). Named helpers rather than
      inline Metric() calls so a typo cannot strand one call site on the default. }
    function ArrowSizeLogical: Integer;
    function OffsetLogical: Integer;
    function TitleGapLogical: Integer;
    { Adopt / release the Content control. The TTyPopupSurface contract: its original parent,
      align, bounds and visibility are remembered and restored, so a container the designer
      shows on the form (or, more usually, one left Visible=False there) comes back exactly
      as it was. }
    procedure AdoptContent;
    procedure ReleaseContent;
    { #658. The other end of a showing with KeepContent on: the content stays in the popup
      window, at its own size again. Nothing to do when it is stowed already. }
    procedure StowContent;
    { The size a kept content has now is its own: the application may have given it another. }
    procedure NoteOwnSize;
    { Whether the content, or the form it came from, is at another scale than when it was
      taken. It then goes home, to be scaled there and taken anew. }
    function ContentOutOfScale: Boolean;
    { Before a placement: take the content from another popover that has it, send home one that
      has to be taken anew, and note the size the application gave a kept one. }
    procedure ReadyContent;
    { The other popover the content is in: up with it, fading out with it or keeping it (nil:
      none). }
    function OtherHolder: TTyCustomPopover;
    { Down now, without a fade, and the content home. }
    procedure GiveUpContent;
    { The popup window is about to be scaled to another DPI / has been. }
    procedure WindowRescaling;
    procedure WindowRescaled(AFromPPI, AToPPI: Integer);
    procedure HideWindow;
    { Create the window (if this is the first Show) and paint it with the body's own surface
      colour. Split out of ShowAt so BeginShowing has somewhere to adopt the content INTO. }
    procedure EnsureWindow;
    { Place the window by rule and put the content in it: what BeginShowing and Prepare share. }
    function PlaceWindow(const AAnchorScreen, AWorkArea: TRect;
      APPI: Integer): TTyPopoverGeometry;
  protected
    { Everything a Show does EXCEPT putting the window on screen: place by rule, point the
      window's arrow, adopt the content and bound it to the frame's content rect. ShowAt does
      this and then shows. Split so the whole placement / adoption / lifetime rule set is
      drivable headlessly, which is exactly how the tests reach it — a real Show needs a
      handle the headless runner has not got. AWorkArea is a parameter for the same reason.
      Returns the geometry it placed to. }
    function BeginShowing(const AAnchorScreen, AWorkArea: TRect;
      APPI: Integer): TTyPopoverGeometry;
    { Set up the show animation for a popup BeginShowing just placed at AGeometry: the
      window's opacity to 0 and its position to MoveEffect's start, BEFORE it is shown (so
      the first frame on screen is the first frame of the animation, not a flash of the
      last). Does nothing -- leaves the window exactly as BeginShowing put it -- when
      animations are off (AnimationsEnabled, or the controller's), both effects are off or
      unavailable, or the time is 0.
      ShowAt calls it; split out so the tests can drive the animation with no window. }
    procedure ArmShowAnimation(const AGeometry: TTyPopoverGeometry; APPI: Integer);
    { A Show while the popup is still fading out. The same place: the fade turns round from
      where it is, no OnHide, no second OnShow -- the popup never went away -- and True is
      returned. Anywhere else: the dismissal completes now (content home, OnHide) and False
      is returned, for a fresh show to follow. }
    function TurnBackHide(const AAnchorScreen, AWorkArea: TRect; APPI: Integer): Boolean;
    { Whether a hide may be animated: the window is really up. The tests answer for a window
      that cannot be shown headlessly. }
    function CanDriveAnimation: Boolean; virtual;
    { Bring the popup window to the front and give it the activation: the last step of every
      Show, also of one that only turns a fade-out round, but not of a passive one (#720), whose
      window gets it when the user clicks into it. A popover that is up must have the
      activation, or no click away would ever reach CloseOnClickOutside; the passive one watches
      for them itself. }
    procedure ActivateWindow; virtual;
    { #296. Put the placed window on screen: raise it above a modal form it opens over, then
      show it, without the activation while PopupPassive (#720). The one step of ShowAt a headless
      caller cannot take; a test overrides it to take every other step of a real ShowFor with no
      window on the desktop. }
    procedure ShowPopupWindow; virtual;
    { Whether the pointer is pressed on AControl right now. The popover asks it about Target
      when its window loses the activation: a press there belongs to the Target, not to
      CloseOnClickOutside. The answer is by position -- the pointer is inside the control's
      screen rect (the one ShowFor anchors to), the control is visible, and the pointer is
      not on the popup itself -- and not by the buttons: the activation leaves before the
      press is delivered, and the widgetsets do not agree on whether a button already reads
      as down by then. A deactivation that was no press (the keyboard, the application's own
      code) while the pointer rests on Target is therefore held too, and dismissed a moment
      later by the settle. Override to exempt more than the Target's rect, or less. }
    function PointerPressedOn(AControl: TControl): Boolean; virtual;
    { Where the pointer is, on screen. }
    function PointerPos: TPoint; virtual;
    { #720. One look at what is watched, AMs milliseconds after the last: the timer's, every 50
      ms while the popover is passive or CloseOnMouseLeave is on. }
    procedure WatchTick(AMs: Integer);
    { #720. The popover is up without the activation: ActivateOnPopup was off, and the user has
      not clicked into it yet, or went on from it into something opened from inside it: another
      popover, a drop-down list, a menu (#745). }
    property PopupPassive: Boolean read FPassive;
    { Whether a mouse button is down. Only the safety net reads it (TargetPressTick). }
    function PointerButtonHeld: Boolean; virtual;
    { Whether the popup window has the activation, i.e. whether a click away would still
      reach CloseOnClickOutside: it is the form LCL will send the next deactivation to, and it
      has not lost the activation to a window LCL does not know, or to another application, of
      which that form is not told (#720). }
    function WindowActive: Boolean; virtual;
    { The click of the press that was let through is over. Whatever answered it -- a Hide
      (the toggle) or a Show -- has already dropped it and nothing happens here. Otherwise
      the popover stays if its window is active again, and is dismissed as a click away
      (phrClickOutside) if not: the Target was only an anchor. A running application gets
      here by itself, right after the button-up message has been handled. }
    procedure SettleTargetPress;
    { The safety net for a press whose button-up never reaches LCL (the pointer was only
      resting on Target, the release went to another application): polled by a timer while
      a press waits, it settles once the buttons have been up for two polls running -- two,
      because where the widgetset reports the physical buttons the first may come before the
      button-up message, and its click, are delivered. }
    procedure TargetPressTick;
    { True between a press on Target taking the activation away and its settle. }
    property TargetPressPending: Boolean read FTargetPress;
    { The window, for the tests (its opacity and bounds are what the animation drives). }
    property PopupWindow: TTyPopoverWindow read FWin;
    { How far in from each end of its edge the arrow's base must stay so it leaves the
      outline on a straight run: the body's largest corner radius (clamped the way the
      painter clamps it, to half the body's shorter side) plus its border width, device px.
      The largest of the four rather than the two on the arrow's edge, because the side is
      not known until the placement has decided whether to flip. }
    function CornerInsetAt(AFrameW, AFrameH, APPI: Integer): Integer;
    { The two typeKeys, resolved with the user's StyleClass, with StyleOverride laid on top:
      the whole block over the body, its text properties (color, font-*) over the title --
      the headline is the only text a popover draws, so that is where they show. }
    function PopoverStyle: TTyStyleSet;
    function TitleStyle: TTyStyleSet;
    { A theme length token as this popover reads it: a '--' declaration in its own
      StyleOverride wins, then the theme, then ADefault -- TTyCustomControl.StyleMetric's
      rule, for a component that is not a control. Logical px. }
    function StyleMetric(const AName: string; ADefault: Integer): Integer;
    { A non-visual component has no Font of its own, so the theme is the ONLY source: pass
      ParentFont=True / size 0 and let TyResolveFontSize fall through to --font-size-base. }
    function ResolveFontSize(const AStyle: TTyStyleSet): Integer;
    { The title's three text values, each falling back to the BODY's when TyPopoverTitle does
      not declare it — the graceful-degradation rule: an undefined title key inherits the
      popup's own ink/font, and never a hard-coded one. }
    procedure TitleFont(out AName: string; out ASize, AWeight: Integer);
    function TitleInk: TTyColor;
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; ASide: TTyPopoverSide;
      ATipLocal, APPI: Integer);
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    { The controller whose theme this popover resolves against — never FController directly:
      a popover themed by the global default has Controller = nil. }
    function ActiveController: TTyCustomStyleController;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { The typeKeys this component resolves. Not an ITyStyleable: the controller's styleable
      registry holds TControls, and a non-visual component is not one — so the keys are plain
      class functions, for the tests and for the theme docs. }
    class function StyleTypeKey: string;
    class function TitleStyleTypeKey: string;
    { Pop up beside Target. Inert with no Target (and at design time — a popover is a runtime
      gesture, not a preview). }
    procedure Show;
    { Pop up beside an arbitrary control. Does NOT change Target. }
    procedure ShowFor(AControl: TControl);
    { Pop up beside an arbitrary screen rect — the seam the two above funnel through, for a
      host that anchors to something that is not a control (a grid cell, a glyph). }
    procedure ShowAt(const AAnchorScreen: TRect);
    { Put it away: release the content back to its own form, hide the window, fire OnHide.
      Idempotent — OnHide fires once per dismissal, never for a Hide on a hidden popover. }
    procedure Hide;
    { #658. Make the popup window and the windows of everything in the content now, so that
      the first showing is as quick as the next. For KeepContent only: the content moves into
      the popup and stays there. With KeepContent off this does nothing, since the windows
      would be gone again by the time of the showing; nor does it at design time, while the
      form is loading, or while the popover is up. Nothing is shown, no focus moves, OnShow and
      OnHide do not fire and Showing stays False. The form need not be on screen yet: OnCreate
      is a good place. }
    procedure Prepare;
    { #296. Register / unregister AObserver, a component implementing ITyPopoverObserver (one
      that does not is ignored): it is told whenever Showing changes, and a press on the control
      it names (PopoverPressAnchor) is not a click outside. For a component that drops this
      popover -- TTyToolButton.DropdownPopover -- so it needs neither OnShow nor OnHide, which
      stay the host's. Adding twice registers once; an observer that is freed is dropped. }
    procedure AddObserver(AObserver: TComponent);
    procedure RemoveObserver(AObserver: TComponent);
    { #296. ITyComponentReferrer: True when this popover holds AComponent -- as its Target,
      Content or Controller, as a registered observer, or (#381) as the parent of the content
      it has borrowed. }
    function RefersTo(AComponent: TComponent): Boolean;
    { One line's height in device px at APPI in the TITLE's resolved font, from the stable
      reference glyph 'Ag' (so an empty title still measures a whole line). }
    function TitleHeightAt(APPI: Integer): Integer;
    { The frame's natural size in device px at APPI: the Content control's own size, wrapped
      in the themed padding, title and arrow strip. Content = nil measures to just the chrome
      — a titled, contentless popover is legal (if pointless), never a crash. }
    function MeasureFrameAtPPI(APPI: Integer): TSize;
    { Where this popover's window belongs beside AAnchorScreen. The work area is a PARAMETER
      (not Screen.WorkAreaRect) so the placement rules are testable without a screen; ShowAt
      passes the real one. }
    function GeometryIn(const AAnchorScreen, AWorkArea: TRect; APPI: Integer): TTyPopoverGeometry;
    { The frame's insides for a window of AFrameW x AFrameH landed on ASide — the exact rects
      the paint fills and the content is placed into. }
    function LayoutIn(AFrameW, AFrameH: Integer; ASide: TTyPopoverSide;
      ATipLocal, APPI: Integer): TTyPopoverLayout;
    { Step the running show / hide animation by AMs milliseconds; the window's timer calls it
      every ~16 ms. True when a frame changed. Public as the test seam the toggle switch has:
      the tests step time instead of waiting for a timer. }
    function AdvanceAnimation(AMs: Integer): Boolean;
    { Whether the popup is currently up. False from the moment Hide is called, even while
      the window is still fading out. }
    property Showing: Boolean read FShowing;
    { #296. The control the popover is up for: what ShowFor (or Show, for Target) was last
      called with while it is Showing; nil while it is not, or when it was put up by ShowAt
      alone. A component dropping a shared popover asks it whose it is. }
    property ShownFor: TControl read GetShownFor;
    { True while a show or hide animation is running. }
    property Animating: Boolean read FAnimActive;
    { What took the popover down the last time. Set when the dismissal starts, so it is
      there as soon as Showing drops, inside OnHide (even one a fade-out delays), and until
      the popover is shown again; phrCode before the first dismissal. }
    property HideReason: TTyPopoverHideReason read FHideReason;
    { The control the popover belongs to and points at. Show uses it; ShowFor/ShowAt override
      it for one call without disturbing it. A press on it is not a click outside (see
      CloseOnClickOutside), whichever of the three put the popover up. }
    property Target: TControl read FTarget write SetTarget;
    { The container whose controls the popup shows. Fill it in the designer (a TTyPanel with
      your buttons in it, typically left Visible=False on the form) and point this at it: on
      Show it is re-parented INTO the popup window at the frame's content rect, and on Hide it
      goes back to its own form exactly as it was. Its DESIGNED SIZE is what the popup measures
      to, so size the container, not the popover. }
    property Content: TWinControl read FContent write SetContent;
    { #658. Leave the content in the popup window between two showings, instead of giving it
      back to its own form each time. A control that changes parents loses its window handle,
      and so does everything on it; kept, the content keeps them, with whatever lives in them,
      and the popover opens again without making them anew.
      While the popover is closed the content is then still the popup's: its Parent is the
      popup window, Visible is False, Left and Top are its place in the popup, and what it takes
      from its parent (ParentFont, ParentColor, the controller, ParentBiDiMode) it takes from
      the popup, as it does while the popover is up. Its size is its own, and a new one counts
      at the next showing.
      It goes home, with the parent, place, Align and Visible it had there, when this is set to
      False (a popover that is up: when it goes down), when Content changes and when the
      popover is freed. A form written to a stream meanwhile is written without it. }
    property KeepContent: Boolean read FKeepContent write SetKeepContent default False;
    { Which side of Target the popup prefers, and how it lines up along that side. Only a
      PREFERENCE: a popup with no room on that side flips to the opposite one. }
    property Placement: TTyPopoverPlacement read FPlacement write SetPlacement default ppBottom;
    { An optional headline above the content, drawn with the resolved TyPopoverTitle style.
      Empty = no title, and the content takes the whole body. Single-line and ellipsised; no
      mnemonic parsing — a title activates nothing, so an '&' is literal text. }
    property Title: TCaption read FTitle write SetTitle;
    { Draw the arrow pointing at Target. Off = a plain floating card that still places and
      flips by the same rules, just without the strip (and without its thickness). }
    property ShowArrow: Boolean read FShowArrow write SetShowArrow default True;
    { Dismiss when the user clicks away (the popup's window deactivating). On by default: that
      is what a flyout does. Turn it OFF for a popover whose content the user must answer —
      it then stays until Hide, or Escape.
      What is opened from inside the popover belongs to it (#745): the list of a combo box, a
      calendar, a menu, another popover for a control in it, a dialog. Going there, and back, is
      not a click away; one elsewhere closes both.
      A press on Target is not a click away: the popover stays up for the Target's own
      handler, so `if P.Showing then P.Hide else P.Show` in the Target's OnClick toggles it.
      Once that click is over, a popover the handler did not touch -- and whose window did
      not get the activation back -- is dismissed like any other click away. }
    property CloseOnClickOutside: Boolean read FCloseOnClickOutside
      write FCloseOnClickOutside default True;
    { Dismiss on Escape. Kept separate from CloseOnClickOutside so a "must answer" popover can
      still have the keyboard way out that every user expects, without the accidental one. }
    property CloseOnEscape: Boolean read FCloseOnEscape write FCloseOnEscape default True;
    { #720. Whether the popover takes the focus as it opens. Off, for what appears while the
      user types or rests the mouse on something: the focus, the caret and the keyboard stay
      where they are and the form stays the active one, until the user clicks into the popover.
      That click activates it and goes to the control under the pointer, and from then on it is
      like any other. Read when the popup goes up, like Placement.
      Until then the popover never loses an activation, so CloseOnClickOutside closes it on a
      mouse press anywhere else in the application (one on Target is the Target's, as ever), and
      when its form is no longer the active one or the user goes to another application.
      CloseOnEscape closes it on an Escape in its form that the focused control has no use for.
      And whatever those two say, it closes when its form is moved, resized, minimised, hidden
      or freed, or the control it is up for is hidden or freed (HideReason phrCode).
      One that comes up over another popover, for a control in that, leaves that one up when it
      is clicked into. }
    property ActivateOnPopup: Boolean read FActivateOnPopup write FActivateOnPopup default True;
    { #720. Close when the mouse goes away: once the pointer has been over the target or the
      popover, and then away from both for TyPopoverLeaveDelay. The way across the gap between
      them counts as neither being left. A popover the pointer never was over stays. The target
      is the control or the rect it was put up for.
      It does not close while the user is in it -- has clicked or typed in it, and it has the
      focus still; a focus the application put there is not the user -- nor while a drop-down,
      a menu, a dialog or another popover opened from inside it is up. Works with
      ActivateOnPopup on and off. }
    property CloseOnMouseLeave: Boolean read FCloseOnMouseLeave write SetCloseOnMouseLeave
      default False;
    { The variant entry: a `TyPopover.danger` rule in the theme. Resolved for BOTH typeKeys,
      so TyPopoverTitle.danger tints a danger popover's headline. }
    property StyleClass: string read FStyleClass write SetStyleClass;
    { This popover's switch for animation (as on the toggle switch, the gauges...). Off, the
      popup shows and hides at once, exactly as it did before it could animate -- and so it
      does on, while its controller has animations off (AnimationMode, #657). Otherwise the
      AnimationOptions decide what plays. Turning it off mid-animation finishes it at once. }
    property AnimationsEnabled: Boolean read FAnimationsEnabled write SetAnimationsEnabled
      default True;
    { How the popup appears and goes away: fade, move, and their times. See
      TTyPopoverAnimationOptions. }
    property AnimationOptions: TTyPopoverAnimationOptions read FAnimationOptions
      write SetAnimationOptions;
    { Show as a panel along one edge of the target instead of an arrowed bubble. See
      TTyPopoverFlyoutPanel. Read when the popup goes up, like Placement. }
    property FlyoutPanel: TTyPopoverFlyoutPanel read FFlyoutPanel write SetFlyoutPanel;
    { This one popover's look, as a bare tycss declaration block laid over the theme and
      StyleClass -- the controls' StyleOverride, same parser and same merge:
        'background: #1F2937; color: #F9FAFB; border-color: #111827; border-radius: 0;'
      Background, border, radius, padding and opacity style the body (and the arrow, which
      is the body carried past its edge); color and font-* style the title. Its '--'
      declarations retune this popover's own tokens ('--popover-arrow-size: 12px;'). Like
      the controls' property it takes declarations only: a selector block is not parsed. }
    property StyleOverride: string read FStyleOverride write SetStyleOverride;
    property Controller: TTyCustomStyleController read FController write SetController;
    { Fired after the popup is on screen (and after the content has been adopted into it, so a
      handler may focus a control inside). With an animation it fires as the animation
      STARTS, not when it ends: the content is already live. }
    property OnShow: TNotifyEvent read FOnShow write FOnShow;
    { Fired once per dismissal, whatever caused it: a click away, Escape, or Hide (HideReason
      says which). NOT fired when the component is destroyed — a component going away is not
      a popover the user dismissed. With a fade-out it fires when the fade ENDS (the content
      is back home by then, unless KeepContent is on); a Show that catches the popup still
      fading turns it round and the OnHide never comes, because the popup never went away. }
    property OnHide: TNotifyEvent read FOnHide write FOnHide;
  end;

  { TTyPopover publishes TTyCustomPopover's properties; everything lives in TTyCustomPopover. }
  TTyPopover = class(TTyCustomPopover)
  published
    property Version;
    property Target;
    property Content;
    property KeepContent;
    property Placement;
    property Title;
    property ShowArrow;
    property CloseOnClickOutside;
    property CloseOnEscape;
    property ActivateOnPopup;
    property CloseOnMouseLeave;
    property AnimationsEnabled;
    property AnimationOptions;
    property FlyoutPanel;
    property StyleClass;
    property StyleOverride;
    property Controller;
    property OnShow;
    property OnHide;
  end;

{ #296. Cut the free-notification link between A and B -- unless one of them still refers to
  the other (each is asked through ITyComponentReferrer; a component that does not implement it
  refers to nothing). RemoveFreeNotification cuts the link in BOTH directions, so a setter that
  lets go of one reference with it can take away the notice the other side still needs, and that
  side is left holding a dangling pointer when the component is freed. Call it after the field
  that held the reference has been changed. }
procedure TyDropFreeNotificationLink(A, B: TComponent);

implementation

uses
  Math, Menus, BGRABitmapTypes, BGRACanvas2D,
  tyControls.PlatformWS,
  tyControls.Popup;        // TyPopupWorkArea (#148)

const
  { How often a press on Target that was let through polls the mouse buttons, in ms. Only
    the safety net runs on it (TTyCustomPopover.TargetPressTick): a click is settled by its
    own button-up message. }
  CTargetPressPollMs = 50;
  { #720. How often a popover that is watched looks at the pointer and at what it stands at. }
  CWatchMs = 50;

// ---------------------------------------------------------------------------
// Pure rules / geometry
// ---------------------------------------------------------------------------

function TyPopoverSide(APlacement: TTyPopoverPlacement): TTyPopoverSide;
begin
  case APlacement of
    ppTop, ppTopLeft, ppTopRight:          Result := psvTop;
    ppLeft, ppLeftTop, ppLeftBottom:       Result := psvLeft;
    ppRight, ppRightTop, ppRightBottom:    Result := psvRight;
  else
    // ppBottom* — and anything a future enum extension forgets: below is the neutral default.
    Result := psvBottom;
  end;
end;

function TyPopoverAlign(APlacement: TTyPopoverPlacement): TTyPopoverAlign;
begin
  case APlacement of
    ppTopLeft, ppBottomLeft, ppLeftTop, ppRightTop:       Result := palStart;
    ppTopRight, ppBottomRight, ppLeftBottom, ppRightBottom: Result := palEnd;
  else
    Result := palCenter;
  end;
end;

function TyPopoverPlacementOf(ASide: TTyPopoverSide; AAlign: TTyPopoverAlign): TTyPopoverPlacement;
begin
  case ASide of
    psvTop:
      case AAlign of
        palStart: Result := ppTopLeft;
        palEnd:   Result := ppTopRight;
      else        Result := ppTop;
      end;
    psvLeft:
      case AAlign of
        palStart: Result := ppLeftTop;
        palEnd:   Result := ppLeftBottom;
      else        Result := ppLeft;
      end;
    psvRight:
      case AAlign of
        palStart: Result := ppRightTop;
        palEnd:   Result := ppRightBottom;
      else        Result := ppRight;
      end;
  else
    case AAlign of
      palStart: Result := ppBottomLeft;
      palEnd:   Result := ppBottomRight;
    else        Result := ppBottom;
    end;
  end;
end;

function TyPopoverOppositeSide(ASide: TTyPopoverSide): TTyPopoverSide;
begin
  case ASide of
    psvTop:   Result := psvBottom;
    psvLeft:  Result := psvRight;
    psvRight: Result := psvLeft;
  else
    Result := psvTop;
  end;
end;

function TyPopoverSideIsVertical(ASide: TTyPopoverSide): Boolean;
begin
  Result := ASide in [psvTop, psvBottom];
end;

{ The room a side has for a frame ANeed thick, between the anchor's edge and the work area's.
  Negative rooms are meaningless (an anchor already off screen), so they read as none. }
function PopoverRoomOn(const AAnchor, AWorkArea: TRect; ASide: TTyPopoverSide): Integer;
begin
  case ASide of
    psvTop:    Result := AAnchor.Top - AWorkArea.Top;
    psvBottom: Result := AWorkArea.Bottom - AAnchor.Bottom;
    psvLeft:   Result := AAnchor.Left - AWorkArea.Left;
  else
    Result := AWorkArea.Right - AAnchor.Right;
  end;
  if Result < 0 then Result := 0;
end;

function TyPopoverTipMargin(AExtent, AArrowSize, ACornerInset: Integer): Integer;
begin
  if AArrowSize < 0 then AArrowSize := 0;
  if ACornerInset < 0 then ACornerInset := 0;
  Result := AArrowSize + ACornerInset;
  // An edge too short to keep the base clear of BOTH corners: the old rule (base on the
  // frame) is all that is left. The wedge then meets a curve, which beats no wedge at all.
  if 2 * Result > AExtent then Result := AArrowSize;
end;

function TyPopoverPlace(const AAnchor: TRect; AFrameW, AFrameH: Integer;
  const AWorkArea: TRect; APlacement: TTyPopoverPlacement;
  AOffset, AArrowSize: Integer; ACornerInset: Integer): TTyPopoverGeometry;
var
  chosen, other: TTyPopoverSide;
  algn: TTyPopoverAlign;
  need, x, y, lo, hi, margin: Integer;
begin
  if AFrameW < 0 then AFrameW := 0;
  if AFrameH < 0 then AFrameH := 0;
  if AOffset < 0 then AOffset := 0;
  if AArrowSize < 0 then AArrowSize := 0;

  chosen := TyPopoverSide(APlacement);
  algn := TyPopoverAlign(APlacement);
  other := TyPopoverOppositeSide(chosen);

  // --- main axis: honour, flip, or give up -----------------------------------
  if TyPopoverSideIsVertical(chosen) then need := AFrameH + AOffset
  else need := AFrameW + AOffset;
  Result.Flipped := (PopoverRoomOn(AAnchor, AWorkArea, chosen) < need)
    and (PopoverRoomOn(AAnchor, AWorkArea, other) >= need);
  if Result.Flipped then chosen := other;
  Result.Side := chosen;

  case chosen of
    psvTop:    y := AAnchor.Top - AOffset - AFrameH;
    psvBottom: y := AAnchor.Bottom + AOffset;
    psvLeft:   x := AAnchor.Left - AOffset - AFrameW;
  else
    x := AAnchor.Right + AOffset;
  end;

  // --- cross axis: align as asked, then slide into the work area --------------
  if TyPopoverSideIsVertical(chosen) then
  begin
    case algn of
      palStart: x := AAnchor.Left;
      palEnd:   x := AAnchor.Right - AFrameW;
    else
      x := (AAnchor.Left + AAnchor.Right) div 2 - AFrameW div 2;
    end;
    // Right edge first, then left: a frame wider than the work area hugs its LEFT edge (the
    // reading edge) rather than its right — TTyBalloonHint's clamp order, for that reason.
    if x + AFrameW > AWorkArea.Right then x := AWorkArea.Right - AFrameW;
    if x < AWorkArea.Left then x := AWorkArea.Left;
  end
  else
  begin
    case algn of
      palStart: y := AAnchor.Top;
      palEnd:   y := AAnchor.Bottom - AFrameH;
    else
      y := (AAnchor.Top + AAnchor.Bottom) div 2 - AFrameH div 2;
    end;
    if y + AFrameH > AWorkArea.Bottom then y := AWorkArea.Bottom - AFrameH;
    if y < AWorkArea.Top then y := AWorkArea.Top;
  end;

  Result.Frame := Rect(x, y, x + AFrameW, y + AFrameH);

  // --- the tip: the anchor's centre, clamped so its base still lands on the frame, on the
  //     straight run between the body's rounded corners ---
  if TyPopoverSideIsVertical(chosen) then
  begin
    Result.TipX := (AAnchor.Left + AAnchor.Right) div 2;
    margin := TyPopoverTipMargin(AFrameW, AArrowSize, ACornerInset);
    lo := Result.Frame.Left + margin;
    hi := Result.Frame.Right - margin;
    if Result.TipX < lo then Result.TipX := lo;
    if Result.TipX > hi then Result.TipX := hi;
    if chosen = psvBottom then Result.TipY := Result.Frame.Top
    else Result.TipY := Result.Frame.Bottom;
  end
  else
  begin
    Result.TipY := (AAnchor.Top + AAnchor.Bottom) div 2;
    margin := TyPopoverTipMargin(AFrameH, AArrowSize, ACornerInset);
    lo := Result.Frame.Top + margin;
    hi := Result.Frame.Bottom - margin;
    if Result.TipY < lo then Result.TipY := lo;
    if Result.TipY > hi then Result.TipY := hi;
    if chosen = psvRight then Result.TipX := Result.Frame.Left
    else Result.TipX := Result.Frame.Right;
  end;
end;

function TyPopoverTipLocal(const AGeometry: TTyPopoverGeometry): Integer;
begin
  if TyPopoverSideIsVertical(AGeometry.Side) then
    Result := AGeometry.TipX - AGeometry.Frame.Left
  else
    Result := AGeometry.TipY - AGeometry.Frame.Top;
end;

function TyPopoverLayout(AFrameW, AFrameH: Integer; ASide: TTyPopoverSide; ATipLocal: Integer;
  AShowArrow, AHasTitle: Boolean;
  APadL, APadT, APadR, APadB, ATitleH, ATitleGap, AArrowSize: Integer;
  ACornerInset: Integer): TTyPopoverLayout;
var
  strip, bandL, bandT, bandR, bandB, extent, aL, aR, y, margin: Integer;
begin
  Result.BodyRect := Rect(0, 0, 0, 0);
  Result.ArrowRect := Rect(0, 0, 0, 0);
  Result.ArrowTip := Point(0, 0);
  Result.TitleRect := Rect(0, 0, 0, 0);
  Result.ContentRect := Rect(0, 0, 0, 0);
  if (AFrameW <= 0) or (AFrameH <= 0) then Exit;
  // Clamp every negative input once, here, so the arithmetic below can be read straight.
  if APadL < 0 then APadL := 0;
  if APadT < 0 then APadT := 0;
  if APadR < 0 then APadR := 0;
  if APadB < 0 then APadB := 0;
  if ATitleH < 0 then ATitleH := 0;
  if ATitleGap < 0 then ATitleGap := 0;
  if AArrowSize < 0 then AArrowSize := 0;

  strip := 0;
  if AShowArrow then strip := AArrowSize;

  // --- the strip, carved out of the anchor-facing edge --------------------------
  case ASide of
    psvTop:    Result.BodyRect := Rect(0, 0, AFrameW, AFrameH - strip);   // arrow hangs below
    psvBottom: Result.BodyRect := Rect(0, strip, AFrameW, AFrameH);       // arrow sits above
    psvLeft:   Result.BodyRect := Rect(0, 0, AFrameW - strip, AFrameH);   // arrow on the right
  else
    Result.BodyRect := Rect(strip, 0, AFrameW, AFrameH);                  // arrow on the left
  end;
  if (Result.BodyRect.Right <= Result.BodyRect.Left)
    or (Result.BodyRect.Bottom <= Result.BodyRect.Top) then
  begin
    // The strip ate the whole frame: there is no popup here at all.
    Result.BodyRect := Rect(0, 0, 0, 0);
    Exit;
  end;

  // --- the arrow ---------------------------------------------------------------
  if AShowArrow and (AArrowSize > 0) then
  begin
    if TyPopoverSideIsVertical(ASide) then extent := AFrameW else extent := AFrameH;
    // The tip's base must land ON the frame, and on the straight run between the body's
    // rounded corners (ACornerInset): a base that starts inside a corner's curve makes the
    // outline run back along the edge and strokes a border line across the corner. A frame
    // narrower than the whole base simply clamps the box into it (the triangle degenerates
    // rather than spilling out).
    margin := TyPopoverTipMargin(extent, AArrowSize, ACornerInset);
    if ATipLocal < margin then ATipLocal := margin;
    if ATipLocal > extent - margin then ATipLocal := extent - margin;
    aL := ATipLocal - AArrowSize;
    aR := ATipLocal + AArrowSize;
    if aL < 0 then aL := 0;
    if aR > extent then aR := extent;
    case ASide of
      psvTop:
        begin
          Result.ArrowRect := Rect(aL, AFrameH - strip, aR, AFrameH);
          Result.ArrowTip := Point(ATipLocal, AFrameH);
        end;
      psvBottom:
        begin
          Result.ArrowRect := Rect(aL, 0, aR, strip);
          Result.ArrowTip := Point(ATipLocal, 0);
        end;
      psvLeft:
        begin
          Result.ArrowRect := Rect(AFrameW - strip, aL, AFrameW, aR);
          Result.ArrowTip := Point(AFrameW, ATipLocal);
        end;
    else
      Result.ArrowRect := Rect(0, aL, strip, aR);
      Result.ArrowTip := Point(0, ATipLocal);
    end;
  end;

  // --- the content band: the body inset by its themed padding -------------------
  bandL := Result.BodyRect.Left + APadL;
  bandT := Result.BodyRect.Top + APadT;
  bandR := Result.BodyRect.Right - APadR;
  bandB := Result.BodyRect.Bottom - APadB;
  // Padding that eats the whole body leaves nothing to lay out; the body itself still draws.
  if (bandR <= bandL) or (bandB <= bandT) then Exit;

  y := bandT;
  if AHasTitle and (ATitleH > 0) then
  begin
    if y + ATitleH > bandB then
      // No room for a whole line: the title takes what there is and the content collapses.
      Result.TitleRect := Rect(bandL, y, bandR, bandB)
    else
      Result.TitleRect := Rect(bandL, y, bandR, y + ATitleH);
    y := Result.TitleRect.Bottom + ATitleGap;   // the gap exists only BETWEEN the two
  end;

  if y < bandB then
    Result.ContentRect := Rect(bandL, y, bandR, bandB);
end;

function TyPopoverFrameSize(AContentW, AContentH: Integer; ASide: TTyPopoverSide;
  AShowArrow, AHasTitle: Boolean;
  APadL, APadT, APadR, APadB, ATitleH, ATitleGap, AArrowSize: Integer): TSize;
var
  strip, bandH: Integer;
begin
  if AContentW < 0 then AContentW := 0;
  if AContentH < 0 then AContentH := 0;
  if APadL < 0 then APadL := 0;
  if APadT < 0 then APadT := 0;
  if APadR < 0 then APadR := 0;
  if APadB < 0 then APadB := 0;
  if ATitleH < 0 then ATitleH := 0;
  if ATitleGap < 0 then ATitleGap := 0;
  if AArrowSize < 0 then AArrowSize := 0;

  strip := 0;
  if AShowArrow then strip := AArrowSize;

  bandH := AContentH;
  if AHasTitle and (ATitleH > 0) then
  begin
    Inc(bandH, ATitleH);
    // Mirrors TyPopoverLayout: the gap is spent only when there IS content under the title.
    if AContentH > 0 then Inc(bandH, ATitleGap);
  end;

  Result.cx := APadL + AContentW + APadR;
  Result.cy := APadT + bandH + APadB;
  if TyPopoverSideIsVertical(ASide) then Inc(Result.cy, strip)
  else Inc(Result.cx, strip);
  if Result.cx < 1 then Result.cx := 1;
  if Result.cy < 1 then Result.cy := 1;
end;

function TyPopoverArrowPoints(const ALayout: TTyPopoverLayout; ASide: TTyPopoverSide;
  out ATip, ABase1, ABase2: TPoint): Boolean;
begin
  Result := (ALayout.ArrowRect.Right > ALayout.ArrowRect.Left)
    and (ALayout.ArrowRect.Bottom > ALayout.ArrowRect.Top);
  if not Result then Exit;
  ATip := ALayout.ArrowTip;
  // The base is the strip's INNER edge — the one that meets the body — so the two slanted
  // sides run from there out to the apex on the frame's outer edge.
  case ASide of
    psvTop:
      begin
        ABase1 := Point(ALayout.ArrowRect.Left, ALayout.ArrowRect.Top);
        ABase2 := Point(ALayout.ArrowRect.Right, ALayout.ArrowRect.Top);
      end;
    psvBottom:
      begin
        ABase1 := Point(ALayout.ArrowRect.Left, ALayout.ArrowRect.Bottom);
        ABase2 := Point(ALayout.ArrowRect.Right, ALayout.ArrowRect.Bottom);
      end;
    psvLeft:
      begin
        ABase1 := Point(ALayout.ArrowRect.Left, ALayout.ArrowRect.Top);
        ABase2 := Point(ALayout.ArrowRect.Left, ALayout.ArrowRect.Bottom);
      end;
  else
    ABase1 := Point(ALayout.ArrowRect.Right, ALayout.ArrowRect.Top);
    ABase2 := Point(ALayout.ArrowRect.Right, ALayout.ArrowRect.Bottom);
  end;
end;

procedure TyPopoverMoveOffset(ASide: TTyPopoverSide; ADistance: Integer; out ADX, ADY: Integer);
begin
  ADX := 0;
  ADY := 0;
  if ADistance < 0 then ADistance := 0;
  case ASide of
    psvBottom: ADY := ADistance;    // below the anchor: start lower, rise towards it
    psvTop:    ADY := -ADistance;   // above: start higher, come down
    psvRight:  ADX := ADistance;    // to its right: start further right, come left
  else
    ADX := -ADistance;              // to its left: start further left, come right
  end;
end;

function TyFlyoutPlace(const ATarget: TRect; AThickness: Integer; AAlign: TTyFlyoutPanelAlign;
  const AWorkArea: TRect): TRect;
var
  w, h, x, y: Integer;
begin
  if AThickness < 0 then AThickness := 0;
  case AAlign of
    fpaBottom: Result := Rect(ATarget.Left, ATarget.Bottom - AThickness, ATarget.Right, ATarget.Bottom);
    fpaLeft:   Result := Rect(ATarget.Left, ATarget.Top, ATarget.Left + AThickness, ATarget.Bottom);
    fpaRight:  Result := Rect(ATarget.Right - AThickness, ATarget.Top, ATarget.Right, ATarget.Bottom);
  else
    Result := Rect(ATarget.Left, ATarget.Top, ATarget.Right, ATarget.Top + AThickness);
  end;
  w := Result.Right - Result.Left;
  h := Result.Bottom - Result.Top;
  if w < 0 then w := 0;
  if h < 0 then h := 0;
  x := Result.Left;
  y := Result.Top;
  if x + w > AWorkArea.Right then x := AWorkArea.Right - w;
  if x < AWorkArea.Left then x := AWorkArea.Left;
  if y + h > AWorkArea.Bottom then y := AWorkArea.Bottom - h;
  if y < AWorkArea.Top then y := AWorkArea.Top;
  Result := Rect(x, y, x + w, y + h);
end;

procedure TyFlyoutMoveOffset(AAlign: TTyFlyoutPanelAlign; ADistance: Integer;
  out ADX, ADY: Integer);
begin
  ADX := 0;
  ADY := 0;
  if ADistance < 0 then ADistance := 0;
  case AAlign of
    fpaBottom: ADY := ADistance;
    fpaLeft:   ADX := -ADistance;
    fpaRight:  ADX := ADistance;
  else
    ADY := -ADistance;   // fpaTop: out of the top edge, downwards
  end;
end;

function TyFlyoutSide(AAlign: TTyFlyoutPanelAlign): TTyPopoverSide;
begin
  case AAlign of
    fpaBottom: Result := psvTop;
    fpaLeft:   Result := psvRight;
    fpaRight:  Result := psvLeft;
  else
    Result := psvBottom;
  end;
end;

// ---------------------------------------------------------------------------
// TTyPopoverFlyoutPanel
// ---------------------------------------------------------------------------
constructor TTyPopoverFlyoutPanel.Create(AOwner: TPersistent);
begin
  inherited Create;
  FOwner := AOwner;
  FAlign := fpaTop;
end;

function TTyPopoverFlyoutPanel.GetOwner: TPersistent;
begin
  Result := FOwner;
end;

procedure TTyPopoverFlyoutPanel.Assign(Source: TPersistent);
begin
  if Source is TTyPopoverFlyoutPanel then
  begin
    FActive := TTyPopoverFlyoutPanel(Source).FActive;
    FAlign := TTyPopoverFlyoutPanel(Source).FAlign;
  end
  else
    inherited Assign(Source);
end;

function ReferrerRefersTo(A, B: TComponent): Boolean;
var
  r: ITyComponentReferrer;
begin
  Result := (A <> nil) and Supports(A, ITyComponentReferrer, r) and r.RefersTo(B);
end;

procedure TyDropFreeNotificationLink(A, B: TComponent);
begin
  if (A = nil) or (B = nil) or (A = B) then Exit;
  if ReferrerRefersTo(A, B) or ReferrerRefersTo(B, A) then Exit;
  A.RemoveFreeNotification(B);
end;

function TyPopoverFadeSupported: Boolean;
begin
  Result := not TyIsWayland;
end;

// ---------------------------------------------------------------------------
// TTyPopoverAnimationOptions
// ---------------------------------------------------------------------------
constructor TTyPopoverAnimationOptions.Create(AOwner: TPersistent);
begin
  inherited Create;
  FOwner := AOwner;
  FFadeEffect := True;
  FMoveEffect := True;
  FShowingAnimationTime := -1;
  FHidingAnimationTime := -1;
end;

function TTyPopoverAnimationOptions.GetOwner: TPersistent;
begin
  Result := FOwner;
end;

procedure TTyPopoverAnimationOptions.Assign(Source: TPersistent);
var
  src: TTyPopoverAnimationOptions;
begin
  if Source is TTyPopoverAnimationOptions then
  begin
    src := TTyPopoverAnimationOptions(Source);
    FFadeEffect := src.FFadeEffect;
    FMoveEffect := src.FMoveEffect;
    FShowingAnimationTime := src.FShowingAnimationTime;
    FHidingAnimationTime := src.FHidingAnimationTime;
  end
  else
    inherited Assign(Source);
end;

procedure TTyPopoverAnimationOptions.SetShowingAnimationTime(AValue: Integer);
begin
  if AValue < -1 then AValue := -1;   // anything negative means "the theme's"
  FShowingAnimationTime := AValue;
end;

procedure TTyPopoverAnimationOptions.SetHidingAnimationTime(AValue: Integer);
begin
  if AValue < -1 then AValue := -1;
  FHidingAnimationTime := AValue;
end;

// ---------------------------------------------------------------------------
// TTyPopoverWindow
// ---------------------------------------------------------------------------
constructor TTyPopoverWindow.CreateNew(AOwner: TComponent; Num: Integer);
begin
  inherited CreateNew(AOwner, Num);
  BorderStyle := bsNone;      // the body IS the chrome
  TyPreparePopupWindow(Self);   // GTK3: opt into a native POPUP window (switch, default off)
  FormStyle := fsStayOnTop;   // it floats above the form it belongs to
  ShowInTaskBar := stNever;   // a popover is not a window the user manages
  Position := poDesigned;     // Show must not re-centre a window we placed by rule
  KeyPreview := True;         // Escape must reach us past whatever the content focused
  OnDeactivate := @DoDeactivate;
  Visible := False;
end;

procedure TTyPopoverWindow.CreateWnd;
begin
  inherited CreateWnd;
  FNativeTransparency := TyEnablePopupTransparency(Self);
end;

procedure TTyPopoverWindow.AutoAdjustLayout(AMode: TLayoutAdjustmentPolicy; const AFromPPI,
  AToPPI, AOldFormWidth, ANewFormWidth: Integer);
var
  old: Integer;
begin
  old := PixelsPerInch;
  if FOwnerPop <> nil then FOwnerPop.WindowRescaling;
  inherited AutoAdjustLayout(AMode, AFromPPI, AToPPI, AOldFormWidth, ANewFormWidth);
  if FOwnerPop <> nil then FOwnerPop.WindowRescaled(old, PixelsPerInch);
end;

procedure TTyPopoverWindow.DoDeactivate(Sender: TObject);
begin
  // Lost focus -> the popover decides: a click outside dismisses it, like any flyout (unless
  // the app said not to); a press on its Target does not.
  if FOwnerPop <> nil then FOwnerPop.WindowDeactivated;
end;

procedure TTyPopoverWindow.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  { #720. Left alone for a newer one over it, the key goes on to the focused control first, and
    what that has no use for closes the newer one. }
  if (Key = VK_ESCAPE) and (FOwnerPop <> nil) and FOwnerPop.CloseOnEscape
     and ((Shift <> []) or not FOwnerPop.LeavesEscape) then
  begin
    Key := 0;
    FOwnerPop.Dismiss(phrEscape);
  end;
end;

procedure TTyPopoverWindow.Paint;
var
  R: TRect;
begin
  if FOwnerPop = nil then Exit;
  R := ClientRect;
  if FNativeTransparency then TyClearPopupCanvas(Canvas, R)
  else TyBeginPopupPaint(Self);
  FOwnerPop.RenderTo(Canvas, R, FSide, FTipLocal, Font.PixelsPerInch);
  if not FNativeTransparency then ApplyShape;
end;

procedure TTyPopoverWindow.ApplyShape;
var
  Lay: TTyPopoverLayout;
  S: TTyStyleSet;
  d: Integer;
  bodyRgn, triRgn: HRGN;
  tip, b1, b2: TPoint;
  pts: array[0..2] of TPoint;
begin
  if (FOwnerPop = nil) or not HandleAllocated then Exit;
  if TyIsWayland then Exit;
  Lay := FOwnerPop.LayoutIn(ClientWidth, ClientHeight, FSide, FTipLocal, Font.PixelsPerInch);
  if Lay.BodyRect.Right <= Lay.BodyRect.Left then Exit;
  S := FOwnerPop.PopoverStyle;
  d := MulDiv(TyEffectiveCorners(S).TL, Font.PixelsPerInch, 96) * 2;

  // +1 on the extents: CreateRoundRectRgn's right/bottom are exclusive.
  if d > 0 then
    bodyRgn := CreateRoundRectRgn(Lay.BodyRect.Left, Lay.BodyRect.Top,
      Lay.BodyRect.Right + 1, Lay.BodyRect.Bottom + 1, d, d)
  else
    bodyRgn := CreateRectRgn(Lay.BodyRect.Left, Lay.BodyRect.Top,
      Lay.BodyRect.Right + 1, Lay.BodyRect.Bottom + 1);

  if TyPopoverArrowPoints(Lay, FSide, tip, b1, b2) then
  begin
    pts[0] := tip;
    pts[1] := b1;
    pts[2] := b2;
    triRgn := CreatePolygonRgn(pts, 3, LCLType.WINDING);
    CombineRgn(bodyRgn, bodyRgn, triRgn, RGN_OR);
    DeleteObject(triRgn);
  end;

  // Qt6/X11 (QTSCROLLABLEFORMS): the top-level mask never reaches the scroll-area viewport
  // or the adopted content's own native widget — TTyDropdownPopup's deep mask does. No-op
  // off Qt, and it does NOT take the region (SetWindowRgn below does).
  TyMaskPopupWindow(Self, FOwnerPop.Content, bodyRgn);
  SetWindowRgn(Handle, bodyRgn, True);   // takes ownership of bodyRgn
end;

// ---------------------------------------------------------------------------
// TTyCustomPopover — construction / theming
// ---------------------------------------------------------------------------
constructor TTyCustomPopover.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FPlacement := ppBottom;
  FShowArrow := True;
  FCloseOnClickOutside := True;
  FCloseOnEscape := True;
  FActivateOnPopup := True;
  FAnimationsEnabled := True;
  FAnimationOptions := TTyPopoverAnimationOptions.Create(Self);
  FFlyoutPanel := TTyPopoverFlyoutPanel.Create(Self);
  FFadeAnim.SetTargetImmediate(1);
  FMoveAnim.SetTargetImmediate(1);
end;

destructor TTyCustomPopover.Destroy;
var
  i: Integer;
begin
  // Dismiss WITHOUT firing OnHide: a component being destroyed is not a popover the user
  // dismissed, and the handler's form may already be half torn down. The content still has
  // to go home — it belongs to that form, not to us. A popup caught mid-animation finishes
  // now (csDestroying keeps Hide from starting a fade), and the timer is stopped before
  // anything it would call into goes away.
  FOnHide := nil;
  FKeepContent := False;   // #658: whatever takes it down now sends the content home
  if FHiding then FinishHide;
  Hide;   // drops a press that was waiting too (its queued settle), and all that is hooked
  StopAnimation;
  FreeAndNil(FAnimTimer);
  FreeAndNil(FPressTimer);
  FreeAndNil(FWatchTimer);
  FreeAndNil(FWin);   // CreateNew(nil): owned by us, not by a form
  FreeAndNil(FAnimationOptions);
  FreeAndNil(FFlyoutPanel);
  { #296. Every observer hears of this popover's end through its own Notification, even one
    whose free-notification link another property's RemoveFreeNotification undid since. }
  if FObservers <> nil then
    for i := 0 to FObservers.Count - 1 do
      FreeNotification(TComponent(FObservers[i]));
  FreeAndNil(FObservers);
  inherited Destroy;
end;

procedure TTyCustomPopover.AddObserver(AObserver: TComponent);
begin
  if (AObserver = nil) or not Supports(AObserver, ITyPopoverObserver) then Exit;
  if FObservers = nil then FObservers := TFPList.Create;
  if FObservers.IndexOf(AObserver) >= 0 then Exit;
  FObservers.Add(AObserver);
  AObserver.FreeNotification(Self);
end;

procedure TTyCustomPopover.RemoveObserver(AObserver: TComponent);
begin
  if (FObservers = nil) or (AObserver = nil) then Exit;
  FObservers.Remove(AObserver);
  // The link stays while either side still refers to the other (its Target, say).
  TyDropFreeNotificationLink(Self, AObserver);
end;

function TTyCustomPopover.RefersTo(AComponent: TComponent): Boolean;
begin
  Result := (AComponent <> nil)
    and ((AComponent = FTarget) or (AComponent = FContent) or (AComponent = FController)
         or (AComponent = FShownFor)
         or (FAdopted and (AComponent = FOrigParent))   // #381: the borrowed content's parent
         or ((FObservers <> nil) and (FObservers.IndexOf(AComponent) >= 0)));
end;

procedure TTyCustomPopover.NotifyObservers;
var
  i: Integer;
  obs: ITyPopoverObserver;
begin
  if FObservers = nil then Exit;
  // Downwards: an observer may unregister itself from inside the call.
  for i := FObservers.Count - 1 downto 0 do
    if (i < FObservers.Count)
       and Supports(TComponent(FObservers[i]), ITyPopoverObserver, obs) then
      obs.PopoverShowingChanged(Self);
end;

function TTyCustomPopover.PressedOnObserverAnchor: Boolean;
var
  i: Integer;
  obs: ITyPopoverObserver;
  anchor: TControl;
begin
  Result := False;
  if FObservers = nil then Exit;
  for i := 0 to FObservers.Count - 1 do
    if Supports(TComponent(FObservers[i]), ITyPopoverObserver, obs) then
    begin
      anchor := obs.PopoverPressAnchor(Self);
      if (anchor <> nil) and PointerPressedOn(anchor) then Exit(True);
    end;
end;

class function TTyCustomPopover.StyleTypeKey: string;
begin
  Result := 'TyPopover';
end;

class function TTyCustomPopover.TitleStyleTypeKey: string;
begin
  Result := 'TyPopoverTitle';
end;

function TTyCustomPopover.ActiveController: TTyCustomStyleController;
begin
  if FController <> nil then
    Result := FController
  else
    Result := TyDefaultController;
end;

function TTyCustomPopover.OverrideSet: TTyStyleSet;
var
  model: TTyStyleModel;
begin
  if FStyleOverride = '' then Exit(EmptyStyleSet);
  model := ActiveController.Model;
  if (not FOvrValid) or (FOvrText <> FStyleOverride) or (FOvrModel <> model)
     or (FOvrVer <> model.ThemeVersion) then
  begin
    FOvrSet := model.ResolveOverride(FStyleOverride);
    FOvrText := FStyleOverride;
    FOvrModel := model;
    FOvrVer := model.ThemeVersion;
    FOvrValid := True;
  end;
  Result := FOvrSet;
end;

function TTyCustomPopover.PopoverStyle: TTyStyleSet;
begin
  Result := ActiveController.Model.ResolveStyle(StyleTypeKey, FStyleClass, []);
  if FStyleOverride <> '' then
    TyMergeStyleSet(Result, OverrideSet);   // the override wins per Present flag
end;

function TTyCustomPopover.TitleStyle: TTyStyleSet;
var
  ov: TTyStyleSet;
begin
  Result := ActiveController.Model.ResolveStyle(TitleStyleTypeKey, FStyleClass, []);
  if FStyleOverride <> '' then
  begin
    { Only the text properties reach the headline. The rest are the body's: a gradient
      background laid on the title too would restart the gradient inside the title band. }
    ov := OverrideSet;
    ov.Present := ov.Present * [tpTextColor, tpFontName, tpFontSize, tpFontWeight];
    TyMergeStyleSet(Result, ov);
  end;
end;

function TTyCustomPopover.StyleMetric(const AName: string; ADefault: Integer): Integer;
var
  found: Boolean;
begin
  if FStyleOverride <> '' then
  begin
    Result := ActiveController.Model.ResolveOverrideMetric(FStyleOverride, AName, ADefault,
      found);
    if found then Exit;
  end;
  Result := ActiveController.Metric(AName, ADefault);
end;

function TTyCustomPopover.ResolveFontSize(const AStyle: TTyStyleSet): Integer;
begin
  Result := TyResolveFontSize(AStyle, True, 0, ActiveController);
end;

procedure TTyCustomPopover.TitleFont(out AName: string; out ASize, AWeight: Integer);
var
  bodyS, tS: TTyStyleSet;
begin
  bodyS := PopoverStyle;
  tS := TitleStyle;
  // Each value INDIVIDUALLY falls back to the body's, so a theme that gives TyPopoverTitle
  // only a font-weight still gets the body's family and size — the ordinary per-property
  // degradation, never a hard-coded font.
  if tpFontName in tS.Present then AName := tS.FontName else AName := bodyS.FontName;
  if tpFontSize in tS.Present then ASize := ResolveFontSize(tS) else ASize := ResolveFontSize(bodyS);
  if tpFontWeight in tS.Present then AWeight := tS.FontWeight else AWeight := bodyS.FontWeight;
end;

function TTyCustomPopover.TitleInk: TTyColor;
var
  tS: TTyStyleSet;
begin
  tS := TitleStyle;
  if tpTextColor in tS.Present then Result := tS.TextColor
  else Result := PopoverStyle.TextColor;   // no title colour -> the popup's own ink
end;

// ---------------------------------------------------------------------------
// Theme metrics
// ---------------------------------------------------------------------------
function TTyCustomPopover.ArrowSizeLogical: Integer;
begin
  Result := StyleMetric(TyPopoverArrowSizeVar, TyPopoverArrowSize);
  if Result < 0 then Result := 0;
end;

function TTyCustomPopover.OffsetLogical: Integer;
begin
  Result := StyleMetric(TyPopoverOffsetVar, TyPopoverOffset);
  if Result < 0 then Result := 0;
end;

function TTyCustomPopover.TitleGapLogical: Integer;
begin
  Result := StyleMetric(TyPopoverTitleGapVar, TyPopoverTitleGap);
  if Result < 0 then Result := 0;
end;

// ---------------------------------------------------------------------------
// Measurement + geometry
// ---------------------------------------------------------------------------
function TTyCustomPopover.TitleHeightAt(APPI: Integer): Integer;
{ Measured with a CANVAS-LESS painter — the TTyBadge / TTyNotification idiom: BeginPaint(nil,
  ...) builds only the painter's internal bitmap and EndPaint frees it WITHOUT blitting, so
  this is safe outside a paint cycle and leaks nothing. It has to be the painter and not a
  TBitmap canvas: the title is drawn with BGRA text metrics, and only the same measurer
  reproduces the height those glyphs actually render at. }
var
  P: TTyPainter;
  nm: string;
  sz, wt: Integer;
begin
  if APPI <= 0 then APPI := 96;
  TitleFont(nm, sz, wt);
  P := TTyPainter.Create;
  try
    P.BeginPaint(nil, Rect(0, 0, 1, 1), APPI);   // 1x1: nothing is drawn, only measured
    // A stable reference glyph: an empty Title still measures a whole line.
    Result := P.MeasureText('Ag', nm, sz, wt).cy;
    P.EndPaint;                                  // nil canvas -> no blit, just frees the bitmap
  finally
    P.Free;
  end;
  if Result < 1 then Result := 1;
end;

function TTyCustomPopover.MeasureFrameAtPPI(APPI: Integer): TSize;
var
  S: TTyStyleSet;
  cw, ch: Integer;
begin
  if APPI <= 0 then APPI := 96;
  S := PopoverStyle;
  cw := 0;
  ch := 0;
  if FContent <> nil then
  begin
    // The container's DESIGNED size, taken as it stands: it is a real control on a real form,
    // already in that form's pixels. Nothing here re-scales it — the popup wraps what the
    // designer built, it does not second-guess it.
    cw := FContent.Width;
    ch := FContent.Height;
  end;
  // MulDiv(...,APPI,96) is the same logical->device conversion TTyPainter.Scale applies, so
  // the frame measured here is the frame the paint carves up.
  Result := TyPopoverFrameSize(cw, ch, TyPopoverSide(FPlacement), ArrowShown, FTitle <> '',
    MulDiv(S.Padding.Left, APPI, 96), MulDiv(S.Padding.Top, APPI, 96),
    MulDiv(S.Padding.Right, APPI, 96), MulDiv(S.Padding.Bottom, APPI, 96),
    TitleHeightAt(APPI), MulDiv(TitleGapLogical, APPI, 96),
    MulDiv(ArrowSizeLogical, APPI, 96));
end;

function TTyCustomPopover.GeometryIn(const AAnchorScreen, AWorkArea: TRect;
  APPI: Integer): TTyPopoverGeometry;
var
  sz: TSize;
begin
  if APPI <= 0 then APPI := 96;
  sz := MeasureFrameAtPPI(APPI);
  if FFlyoutPanel.Active then
  begin
    { Flyout: the anchor is the target, the panel lies inside it along the chosen edge. The
      measured frame (no strip) gives the thickness; the edge gives the length. }
    if FFlyoutPanel.Align in [fpaTop, fpaBottom] then
      Result.Frame := TyFlyoutPlace(AAnchorScreen, sz.cy, FFlyoutPanel.Align, AWorkArea)
    else
      Result.Frame := TyFlyoutPlace(AAnchorScreen, sz.cx, FFlyoutPanel.Align, AWorkArea);
    Result.Side := TyFlyoutSide(FFlyoutPanel.Align);
    Result.Flipped := False;
    Result.TipX := (Result.Frame.Left + Result.Frame.Right) div 2;
    Result.TipY := (Result.Frame.Top + Result.Frame.Bottom) div 2;
    Exit;
  end;
  Result := TyPopoverPlace(AAnchorScreen, sz.cx, sz.cy, AWorkArea, FPlacement,
    MulDiv(OffsetLogical, APPI, 96), MulDiv(ArrowSizeLogical, APPI, 96),
    CornerInsetAt(sz.cx, sz.cy, APPI));
end;

function TTyCustomPopover.CornerInsetAt(AFrameW, AFrameH, APPI: Integer): Integer;
var
  S: TTyStyleSet;
  c: TTyCorners;
  r, bodyW, bodyH, strip: Integer;
begin
  if APPI <= 0 then APPI := 96;
  S := PopoverStyle;
  c := TyEffectiveCorners(S);
  r := c.TL;
  if c.TR > r then r := c.TR;
  if c.BR > r then r := c.BR;
  if c.BL > r then r := c.BL;
  // The body, not the frame: the strip is no part of the curve.
  bodyW := AFrameW;
  bodyH := AFrameH;
  if ArrowShown then
  begin
    strip := MulDiv(ArrowSizeLogical, APPI, 96);
    if TyPopoverSideIsVertical(TyPopoverSide(FPlacement)) then Dec(bodyH, strip)
    else Dec(bodyW, strip);
  end;
  Result := TyClampRadiusPx(MulDiv(r, APPI, 96), bodyW, bodyH);
  if Result < 0 then Result := 0;
  // The stroke rides an inset centreline, so its curve starts that much further in.
  if TyBorderVisible(S) then Inc(Result, MulDiv(S.BorderWidth, APPI, 96));
end;

function TTyCustomPopover.LayoutIn(AFrameW, AFrameH: Integer; ASide: TTyPopoverSide;
  ATipLocal, APPI: Integer): TTyPopoverLayout;
var
  S: TTyStyleSet;
begin
  if APPI <= 0 then APPI := 96;
  S := PopoverStyle;
  // MulDiv(...,APPI,96) is the same logical->device conversion TTyPainter.Scale applies, so
  // the rects the content is placed into are the rects the paint drew.
  Result := TyPopoverLayout(AFrameW, AFrameH, ASide, ATipLocal, ArrowShown, FTitle <> '',
    MulDiv(S.Padding.Left, APPI, 96), MulDiv(S.Padding.Top, APPI, 96),
    MulDiv(S.Padding.Right, APPI, 96), MulDiv(S.Padding.Bottom, APPI, 96),
    TitleHeightAt(APPI), MulDiv(TitleGapLogical, APPI, 96),
    MulDiv(ArrowSizeLogical, APPI, 96), CornerInsetAt(AFrameW, AFrameH, APPI));
end;

// ---------------------------------------------------------------------------
// Content adoption
// ---------------------------------------------------------------------------
{ #380: hold the content's own form still while the content comes or goes. Each step (align,
  parent, bounds, visibility) is a change to that form, and a form on screen lays itself out
  again after every one -- the window jumping. Held, it lays out once, when it is released.
  Not on a parent being destroyed: nothing there is laid out again. }
function HoldLayout(AParent: TWinControl): Boolean;
begin
  Result := (AParent <> nil) and not (csDestroying in AParent.ComponentState);
  if Result then AParent.DisableAlign;
end;

{ The scale of the form AControl is on; 0 when it is on none. }
function FormPPIOf(AControl: TWinControl): Integer;
var
  f: TCustomForm;
begin
  Result := 0;
  if AControl = nil then Exit;
  f := GetParentForm(AControl);
  if f <> nil then Result := f.PixelsPerInch;
end;

procedure TTyCustomPopover.AdoptContent;
var
  held: Boolean;
begin
  if FKept then
  begin
    { #658: it is here already. An Align the application gave it meanwhile is for its form, not
      for the popup. }
    FKept := False;
    if FContent.Align <> alNone then
    begin
      FOrigAlign := FContent.Align;
      FContent.Align := alNone;
    end;
    FContent.Visible := True;
    Exit;
  end;
  if (FContent = nil) or FAdopted or (FWin = nil) then Exit;
  // Remember its whole life before we borrow it — TTyPopupSurface's contract.
  FOrigParent := FContent.Parent;
  FOrigAlign := FContent.Align;
  FOrigBounds := FContent.BoundsRect;
  FOrigVisible := FContent.Visible;
  FHomePPI := FormPPIOf(FOrigParent);
  FContentPPI := FHomePPI;
  FAdopted := True;
  // #381: watched while the content is away from it, so a parent freed in the meantime is let
  // go of (Notification) instead of being handed the content back.
  if FOrigParent <> nil then FOrigParent.FreeNotification(Self);
  held := HoldLayout(FOrigParent);
  try
    FContent.Align := alNone;   // the frame's content rect places it, not an align rule
    FContent.Parent := FWin;
  finally
    if held then FOrigParent.EnableAlign;
  end;
  // The window is not up yet while BeginShowing adopts, so showing it here shows nothing
  // before it is placed.
  FContent.Visible := True;
end;

procedure TTyCustomPopover.ReleaseContent;

  { FOrigBounds, in the scale APPI. }
  procedure PlaceAt(AControl: TWinControl; APPI: Integer);
  var
    f: Double;
  begin
    f := APPI / FHomePPI;
    AControl.SetBounds(Round(FOrigBounds.Left * f), Round(FOrigBounds.Top * f),
      Round((FOrigBounds.Right - FOrigBounds.Left) * f),
      Round((FOrigBounds.Bottom - FOrigBounds.Top) * f));
  end;

  { #658, #666: the content is back on a form that was scaled while it was away, or was scaled
    itself. Scale it as the form did what was on it, by LCL's own call, from the scale the
    content is at -- and at the size that goes with that one: what is held at its right is placed
    by the distance from there. Then its place, which for a content held at its form's right LCL
    would take from an edge that has moved since. And that place is what its anchors go by from
    now on: Lazarus 5.0 scales the form's size they go by as well, but the form has its new size
    already, and at the next layout the content went off to the left by the difference. }
  procedure ScaleToHome(AControl: TWinControl; APPI: Integer);
  begin
    PlaceAt(AControl, FContentPPI);
    AControl.AutoAdjustLayout(lapAutoAdjustForDPI, FContentPPI, APPI, 0, 0);
    PlaceAt(AControl, APPI);
    AControl.UpdateBaseBounds(True, True, False);
  end;

var
  c, home: TWinControl;
  held, wasKept: Boolean;
  toPPI: Integer;
begin
  if not FAdopted then Exit;
  FAdopted := False;   // clear FIRST: SetParent can re-enter through alignment
  wasKept := FKept;
  FKept := False;
  toPPI := 0;          // the scale to bring it to; 0 = it is at the right one
  if ContentOutOfScale then toPPI := FormPPIOf(FOrigParent);
  { #381: nil if the parent was freed meanwhile (Notification): the content is then left
    unparented. No longer watched -- unless this popover still refers to it otherwise (its
    Target, an observer...), or it to this popover. }
  home := FOrigParent;
  FOrigParent := nil;
  TyDropFreeNotificationLink(Self, home);
  c := FContent;
  if c = nil then Exit;
  if wasKept then
  begin
    { #658: the application gave it another parent meanwhile: it is where it is to be. }
    if c.Parent <> FWin then Exit;
    NoteOwnSize;
  end;
  held := HoldLayout(home);
  try
    { #380: hidden FIRST, and its own visibility given back LAST. Moved back while it still
      showed, it appeared on its form at the place it held in the popup -- for a moment, and
      even when the form had it hidden. }
    c.Visible := False;
    c.Align := alNone;
    c.Parent := home;
    c.BoundsRect := FOrigBounds;
    if toPPI > 0 then ScaleToHome(c, toPPI);
    c.Align := FOrigAlign;
    c.Visible := FOrigVisible;
  finally
    if held then home.EnableAlign;
  end;
end;

procedure TTyCustomPopover.StowContent;
begin
  // FShowing: hiding the window ran a handler that showed the popover again.
  if not FAdopted or FKept or FShowing or (FContent = nil) then Exit;
  FKept := True;
  if FContent.Parent = FWin then
  begin
    FContent.Visible := False;
    { Its own size again: a flyout stretched it, and one the application gives it before the
      next showing must stand out. }
    FContent.SetBounds(FContent.Left, FContent.Top, FOrigBounds.Right - FOrigBounds.Left,
      FOrigBounds.Bottom - FOrigBounds.Top);
    if not ContentOutOfScale then Exit;
  end;
  ReleaseContent;
end;

procedure TTyCustomPopover.NoteOwnSize;
begin
  if FContentPPI <> FHomePPI then Exit;   // it is not in the scale of FOrigBounds
  FOrigBounds.Right := FOrigBounds.Left + FContent.Width;
  FOrigBounds.Bottom := FOrigBounds.Top + FContent.Height;
end;

function TTyCustomPopover.ContentOutOfScale: Boolean;
var
  ppi: Integer;
begin
  ppi := FormPPIOf(FOrigParent);
  Result := (ppi > 0) and (FHomePPI > 0) and ((ppi <> FHomePPI) or (ppi <> FContentPPI));
end;

function TTyCustomPopover.OtherHolder: TTyCustomPopover;
begin
  Result := nil;
  if (FContent = nil) or FAdopted or not (FContent.Parent is TTyPopoverWindow) then Exit;
  Result := TTyPopoverWindow(FContent.Parent).FOwnerPop;
end;

procedure TTyCustomPopover.ReadyContent;
var
  holder: TTyCustomPopover;
begin
  if FContent = nil then Exit;
  { Taken out of that popover's window as it is, the content's own form would never be heard of
    again, and that popover would fetch the content back when it goes down (#665). }
  holder := OtherHolder;
  if holder <> nil then holder.GiveUpContent;
  if FKeepContent then StowContent;   // shown again out of its own hiding: not stowed yet
  if not FKept then Exit;
  if (FContent.Parent <> FWin) or ContentOutOfScale then
    ReleaseContent
  else
    NoteOwnSize;
end;

procedure TTyCustomPopover.GiveUpContent;
begin
  if FHiding then
    FinishHide
  else if FShowing then
  begin
    Dismiss(phrCode);
    if FHiding then FinishHide;
  end;
  ReleaseContent;
end;

procedure TTyCustomPopover.WindowRescaling;
begin
  if FKept then ReleaseContent;
end;

procedure TTyCustomPopover.WindowRescaled(AFromPPI, AToPPI: Integer);
begin
  FContentPPI := MulDiv(FContentPPI, AToPPI, AFromPPI);   // with no content in it: means nothing
end;

// ---------------------------------------------------------------------------
// Lifetime
// ---------------------------------------------------------------------------
procedure TTyCustomPopover.EnsureWindow;
var
  S: TTyStyleSet;
begin
  if FWin = nil then
  begin
    FWin := TTyPopoverWindow.CreateNew(nil);
    FWin.FOwnerPop := Self;
  end;
  { Use the body's surface colour for the fallback window background and for transparent or
    ghost children that resolve their parent background through the form's Color. }
  S := PopoverStyle;
  if (tpBackground in S.Present) and (S.Background.Kind = tfkSolid) then
    FWin.Color := TyColorToLCL(S.Background.Color);
end;

function TTyCustomPopover.PlaceWindow(const AAnchorScreen, AWorkArea: TRect;
  APPI: Integer): TTyPopoverGeometry;

  function PlaceFrame: TTyPopoverGeometry;
  begin
    Result := GeometryIn(AAnchorScreen, AWorkArea, APPI);
    FWin.FSide := Result.Side;
    FWin.FTipLocal := TyPopoverTipLocal(Result);
    FWin.SetBounds(Result.Frame.Left, Result.Frame.Top,
      Result.Frame.Right - Result.Frame.Left, Result.Frame.Bottom - Result.Frame.Top);
  end;

var
  Lay: TTyPopoverLayout;
  ppi: Integer;
begin
  EnsureWindow;
  ReadyContent;
  ppi := FWin.PixelsPerInch;
  Result := PlaceFrame;
  { The window comes to its monitor's scale now, before the content comes into it: its Show
    would scale it with all that is on it, and the content is at its form's scale already
    (#666). Scaling, here or by the system as the window was moved, changed its bounds, and sent
    a kept content home: measured anew. }
  if FWin.Monitor <> nil then FWin.AutoScale;   // nil: a session with no display attached
  if FWin.PixelsPerInch <> ppi then Result := PlaceFrame;

  AdoptContent;
  if FAdopted then
  begin
    // The frame was measured FROM this control, so the content rect is exactly its own size:
    // the round-trip between TyPopoverFrameSize and TyPopoverLayout is what stops a popover
    // from resizing its own content a little more on every Show.
    Lay := LayoutIn(Result.Frame.Right - Result.Frame.Left,
      Result.Frame.Bottom - Result.Frame.Top, Result.Side, FWin.FTipLocal, APPI);
    FContent.SetBounds(Lay.ContentRect.Left, Lay.ContentRect.Top,
      Lay.ContentRect.Right - Lay.ContentRect.Left,
      Lay.ContentRect.Bottom - Lay.ContentRect.Top);
  end;
end;

function TTyCustomPopover.BeginShowing(const AAnchorScreen, AWorkArea: TRect;
  APPI: Integer): TTyPopoverGeometry;
begin
  if APPI <= 0 then APPI := 96;
  DropTargetPress;   // a Show while a press on Target waits is that press's answer: it stays
  Result := PlaceWindow(AAnchorScreen, AWorkArea, APPI);
  FShowing := True;
  SetShownFor(FPendingFor);   // #296: whom it is up for (nil from ShowAt alone)
  StartWatch(AAnchorScreen);
  NotifyObservers;   // #296
end;

procedure TTyCustomPopover.Prepare;

  { As TWinControl.CreateWnd makes the handles of what is on a control, but also where some of
    them are there already: a control was added to a content that is kept. }
  procedure MakeHandles(AControl: TWinControl);
  var
    i: Integer;
  begin
    AControl.HandleNeeded;
    for i := 0 to AControl.ControlCount - 1 do
      if (AControl.Controls[i] is TWinControl) and AControl.Controls[i].IsControlVisible then
        MakeHandles(TWinControl(AControl.Controls[i]));
  end;

var
  anchor: TRect;
  f: TCustomForm;
begin
  if not FKeepContent or FShowing or FHiding then Exit;
  if [csDesigning, csLoading, csDestroying] * ComponentState <> [] then Exit;
  if (FContent <> nil) and (csLoading in FContent.ComponentState) then Exit;
  if (OtherHolder <> nil) and (OtherHolder.FShowing or OtherHolder.FHiding) then Exit;
  { On the monitor the popover will most likely open on, so that it need not be scaled again:
    the Target's form, by its bounds. Its handle may not exist yet and is not asked for. }
  f := nil;
  if FTarget <> nil then f := GetParentForm(FTarget);
  if f = nil then
  begin
    if FAdopted then f := GetParentForm(FOrigParent)
    else if FContent <> nil then f := GetParentForm(FContent);
  end;
  anchor := Rect(0, 0, 0, 0);
  if f <> nil then
  begin
    anchor := f.BoundsRect;
    if FTarget <> nil then   // a flyout is as long as its target
      anchor := Bounds(anchor.Left, anchor.Top, FTarget.Width, FTarget.Height);
  end;
  PlaceWindow(anchor, TyPopupWorkArea(anchor), TyMonitorPPI(anchor));
  StowContent;
  FWin.HandleNeeded;
  if FKept then MakeHandles(FContent);
end;

procedure TTyCustomPopover.Show;
begin
  if FTarget = nil then Exit;   // nothing to point at: a popover is always ABOUT something
  ShowFor(FTarget);
end;

{ A control's rect on screen: what ShowFor anchors to, and what counts as "on the Target". }
function ControlScreenRect(AControl: TControl): TRect;
var
  tl: TPoint;
begin
  tl := AControl.ClientToScreen(Point(0, 0));
  Result := Rect(tl.X, tl.Y, tl.X + AControl.Width, tl.Y + AControl.Height);
end;

procedure TTyCustomPopover.ShowFor(AControl: TControl);
begin
  if AControl = nil then Exit;
  FPendingFor := AControl;   // #296: ShownFor, set where the popover goes up
  try
    ShowAt(ControlScreenRect(AControl));
  finally
    FPendingFor := nil;
  end;
end;

procedure TTyCustomPopover.SetShownFor(AValue: TControl);
var
  old: TControl;
begin
  if FShownFor = AValue then Exit;
  old := FShownFor;
  FShownFor := AValue;
  TyDropFreeNotificationLink(Self, old);
  if FShownFor <> nil then FShownFor.FreeNotification(Self);
end;

function TTyCustomPopover.GetShownFor: TControl;
begin
  if FShowing then Result := FShownFor else Result := nil;
end;

procedure TTyCustomPopover.ShowPopupWindow;
begin
  if FPassive then
  begin
    TyRaisePopupWindow(FWin);   // macOS: above a modal dialog it opens in (#104)
    TyShowPassive(FWin, True);
    TySetPopupNoActivate(FWin, False);   // #720: only the show; a click into it activates it
  end
  else
  begin
    TyRaisePopupWindow(FWin);   // macOS: above a modal dialog it opens in (#104)
    FWin.Show;
  end;
end;

procedure TTyCustomPopover.ShowAt(const AAnchorScreen: TRect);
var
  geo: TTyPopoverGeometry;
  ppi: Integer;
  wasShowing: Boolean;
begin
  if csDesigning in ComponentState then Exit;   // a popover is a runtime gesture, not a preview
  ppi := TyMonitorPPI(AAnchorScreen);   // #666: the window paints itself at that scale
  // Still fading out from the last Hide: turn round in place, or finish that dismissal first.
  if FHiding and TurnBackHide(AAnchorScreen, TyPopupWorkArea(AAnchorScreen), ppi) then
  begin
    SetShownFor(FPendingFor);   // #296
    StartWatch(AAnchorScreen);
    { It never went away, but its window may have lost the activation before it began to
      fade -- a press on Target does that, and a quick second click on a toggle lands here.
      Up again, it must be a window a click away still reaches. }
    if not FPassive then ActivateWindow;
    Exit;
  end;
  wasShowing := FShowing;
  geo := BeginShowing(AAnchorScreen, TyPopupWorkArea(AAnchorScreen), ppi);   // #148: its monitor
  if not wasShowing then
    ArmShowAnimation(geo, ppi)   // before Show: the first frame on screen is the animation's
  else if FAnimActive then
    FRestFrame := geo.Frame;     // re-placed mid-animation: it now settles HERE
  ShowPopupWindow;
  if not FPassive then ActivateWindow;
  // A bsNone form can be re-placed by the WM on show (TTyBalloonHint / TTyNotification re-set
  // for the same reason), so assert the rect again once it is up -- the animation's current
  // frame while one runs.
  if FAnimActive then
    ApplyAnimFrame
  else
    FWin.SetBounds(geo.Frame.Left, geo.Frame.Top,
      geo.Frame.Right - geo.Frame.Left, geo.Frame.Bottom - geo.Frame.Top);
  FWin.Invalidate;
  if FAnimActive then StartAnimTimer;
  if Assigned(FOnShow) then FOnShow(Self);
end;

procedure TTyCustomPopover.ActivateWindow;
begin
  if FWin <> nil then FWin.BringToFront;
end;

procedure TTyCustomPopover.Hide;
begin
  Dismiss(phrCode);
end;

procedure TTyCustomPopover.Dismiss(AReason: TTyPopoverHideReason);
var
  dur: Integer;
begin
  if not FShowing then
  begin
    // Already fading out: that dismissal is under way and fires its own OnHide.
    if FHiding then Exit;
    // Not up, but the content may still be adopted if a Show never finished — put it back
    // regardless, then get out. A Hide on a hidden popover fires nothing (idempotent).
    if FKeepContent then StowContent else ReleaseContent;
    Exit;
  end;
  FShowing := False;   // set FIRST: hiding the window can fire OnDeactivate straight back here
  FHideReason := AReason;
  DropTargetPress;     // whatever hid it has answered a press on Target that was waiting
  FPassive := False;
  SyncWatch;           // #720: nothing to watch any more
  NotifyObservers;     // #296: as the dismissal starts, like HideReason
  dur := HideDurationMs;
  if WantsFade and (dur > 0) and CanDriveAnimation
     and not (csDestroying in ComponentState) then
  begin
    { Fade out from wherever the show got to; the move does not run backwards (DevExpress's
      hide is a fade too), so it stops where it is. The content stays adopted -- it fades
      with the window -- and goes home with OnHide when the fade ends. }
    FHiding := True;
    FAnimFade := True;
    FFadeAnim.DurationMs := dur;
    FFadeAnim.Target := 0;
    FMoveAnim.Target := FMoveAnim.Progress;
    FAnimActive := True;
    ApplyAnimFrame;
    StartAnimTimer;
    Exit;
  end;
  FinishHide;
end;

procedure TTyCustomPopover.FinishHide;
begin
  FHiding := False;
  FShowing := False;
  if FKeepContent then
  begin
    { #658. The content is hidden first, as when it goes home: it loses the focus while the
      window is still up, so the control that had it gets its OnExit now, and the next showing
      begins at the first control again. The window then goes down as it stands, before its
      opacity is put back. }
    if FAdopted and (FContent.Parent = FWin) then FContent.Visible := False;
    if not FShowing then HideWindow;
    if not FShowing then   // a handler that ran as it went down may have shown it again
    begin
      StopAnimation;
      StowContent;
    end;
  end
  else
  begin
    StopAnimation;
    ReleaseContent;
    HideWindow;
  end;
  if Assigned(FOnHide) then FOnHide(Self);
end;

procedure TTyCustomPopover.HideWindow;
begin
  if (FWin <> nil) and FWin.Visible then FWin.Hide;
end;

// ---------------------------------------------------------------------------
// Losing the activation: a click away, or a press on Target
// ---------------------------------------------------------------------------
procedure TTyCustomPopover.WindowDeactivated;
var
  f: TCustomForm;
begin
  { #720. A passive popover was not the active one. Where the widgetset cannot show a window
    without activating it, this is the focus going back to where it was. }
  if FPassive then Exit;
  { The user goes on into something opened from inside this one: it took the activation as it
    opened (#745), or it is a popover that did not, and was clicked into. That is not going
    elsewhere; but the next click away will not be told to this window. }
  f := Screen.ActiveCustomForm;
  if FShowing and FCloseOnClickOutside and (f <> FWin) and IsOwnWindow(f) then
  begin
    BeginPassive;
    FLent := not (f is TTyPopoverWindow) or TTyPopoverWindow(f).FOwnerPop.FActivateOnPopup;
    SyncWatch;
  end
  else
    WentElsewhere;
end;

procedure TTyCustomPopover.WentElsewhere;
begin
  if not FCloseOnClickOutside then Exit;
  { A press on Target is the Target's to answer -- its handler may be this popover's toggle,
    and must find it still showing. Hold the dismissal until that click is over. }
  if FShowing and (((FTarget <> nil) and PointerPressedOn(FTarget))
                   or PressedOnObserverAnchor) then
    HoldForTargetPress   // #296: the same for a control that dropped it (an observer's anchor)
  else
    Dismiss(phrClickOutside);
end;

function TTyCustomPopover.PointerPressedOn(AControl: TControl): Boolean;
var
  p: TPoint;
begin
  Result := False;
  if (AControl = nil) or not AControl.IsVisible then Exit;
  // A graphic control with no parent is nowhere on screen (and ClientToScreen would raise).
  if (AControl.Parent = nil) and not (AControl is TWinControl) then Exit;
  p := PointerPos;
  // On the popup itself (a flyout lies over its target): that is no press on the Target.
  if (FWin <> nil) and PtInRect(FWin.BoundsRect, p) then Exit;
  Result := PtInRect(ControlScreenRect(AControl), p);
end;

function TTyCustomPopover.PointerPos: TPoint;
begin
  Result := Mouse.CursorPos;
end;

function TTyCustomPopover.PointerButtonHeld: Boolean;
begin
  Result := (GetKeyState(VK_LBUTTON) < 0) or (GetKeyState(VK_RBUTTON) < 0)
    or (GetKeyState(VK_MBUTTON) < 0);
end;

function TTyCustomPopover.WindowActive: Boolean;
begin
  Result := (FWin <> nil) and (Screen.FocusedForm = FWin) and FWin.Active;
end;

procedure TTyCustomPopover.HoldForTargetPress;
begin
  // May be waiting already (the window came back and left again): the wait starts over.
  FPressUpSeen := False;
  FTargetPress := True;
  SyncWatch;
  if FPressTimer = nil then
  begin
    FPressTimer := TTimer.Create(nil);   // freed in Destroy
    FPressTimer.Interval := CTargetPressPollMs;
    FPressTimer.OnTimer := @PressTimerTick;
  end;
  FPressTimer.Enabled := True;
end;

procedure TTyCustomPopover.DropTargetPress;
begin
  if not FTargetPress then Exit;
  FTargetPress := False;
  if FPressTimer <> nil then FPressTimer.Enabled := False;
  SyncWatch;
  if FSettleQueued and (Application <> nil) then Application.RemoveAsyncCalls(Self);
  FSettleQueued := False;
end;

{$IF LCL_FULLVERSION >= 4990000}
procedure TTyCustomPopover.AppUserInput(Sender: TObject; var Msg: TLMessage);
begin
  UserInputMessage(Sender, Msg.Msg);
end;
{$ELSE}
procedure TTyCustomPopover.AppUserInput(Sender: TObject; Msg: Cardinal);
begin
  UserInputMessage(Sender, Msg);
end;
{$ENDIF}

procedure TTyCustomPopover.UserInputMessage(ASender: TObject; AMsg: Cardinal);
begin
  { Any button, on any control: the widgetset names the windowed control that got the
    message, which is not the Target when that is a graphic control. }
  case AMsg of
    LM_LBUTTONUP, LM_RBUTTONUP, LM_MBUTTONUP, LM_XBUTTONUP:
      if FTargetPress then
      begin
        // The click fires while the control handles this message: settle behind it.
        FSettleQueued := True;
        Application.QueueAsyncCall(@AsyncSettle, 0);
      end;
    LM_LBUTTONDOWN, LM_LBUTTONDBLCLK, LM_LBUTTONTRIPLECLK, LM_LBUTTONQUADCLK,
    LM_RBUTTONDOWN, LM_RBUTTONDBLCLK, LM_RBUTTONTRIPLECLK, LM_RBUTTONQUADCLK,
    LM_MBUTTONDOWN, LM_MBUTTONDBLCLK, LM_MBUTTONTRIPLECLK, LM_MBUTTONQUADCLK,
    LM_XBUTTONDOWN, LM_XBUTTONDBLCLK, LM_XBUTTONTRIPLECLK, LM_XBUTTONQUADCLK,
    LM_NCLBUTTONDOWN:
      PressSeen(ASender);
    LM_KEYDOWN, LM_SYSKEYDOWN, CN_KEYDOWN, CN_SYSKEYDOWN:
      KeySeen(ASender);
  end;
end;

procedure TTyCustomPopover.AsyncSettle(Data: PtrInt);
begin
  { Always this press's: dropping a press takes its queued settles out with it (and LCL takes
    each call off the queue before making it, so dropping from inside one is safe). }
  SettleTargetPress;
end;

procedure TTyCustomPopover.SettleTargetPress;
begin
  if not FTargetPress then Exit;
  DropTargetPress;
  { Still up, so nothing answered the press. With the activation back it stays, and the next
    click away finds it; without, nothing would ever dismiss it -- the Target was only an
    anchor, and the press was a click away after all. }
  if FShowing and FCloseOnClickOutside and not WindowActive then
    Dismiss(phrClickOutside);
end;

procedure TTyCustomPopover.TargetPressTick;
begin
  if not FTargetPress then Exit;
  if PointerButtonHeld then
    FPressUpSeen := False
  else if not FPressUpSeen then
    FPressUpSeen := True
  else
    SettleTargetPress;
end;

procedure TTyCustomPopover.PressTimerTick(Sender: TObject);
begin
  if FTargetPress then
    TargetPressTick
  else
    FPressTimer.Enabled := False;
end;

// ---------------------------------------------------------------------------
// #720: up without the focus, and closing when the mouse goes away
// ---------------------------------------------------------------------------
function TTyCustomPopover.AnchorControl: TControl;
begin
  Result := FShownFor;
  if Result = nil then Result := FTarget;
end;

{ The form AForm was opened from: for a popover the one it was put up over, for a menu the one it
  names (#745), otherwise the parent a drop-down is given, or the form of the control that owns it.
  nil: none. }
function OpenerOf(AForm: TCustomForm): TCustomForm;
var
  c: TControl;
begin
  if AForm is TTyPopoverWindow then
  begin
    Result := nil;
    { The LCL tells of a window while it is being made, before it knows its popover. }
    if TTyPopoverWindow(AForm).FOwnerPop <> nil then
      Result := TTyPopoverWindow(AForm).FOwnerPop.FHostForm;
    if Screen.CustomFormIndex(Result) < 0 then Result := nil;
    Exit;
  end;
  if (AForm is TTyOpenedForm) and (TTyOpenedForm(AForm).Opener <> nil) then
    Exit(TTyOpenedForm(AForm).Opener);
  c := nil;
  if AForm.PopupParent <> nil then
    c := AForm.PopupParent
  else if AForm.Owner is TControl then
    c := TControl(AForm.Owner);
  Result := nil;
  if c <> nil then Result := GetParentForm(c);
end;

function TTyCustomPopover.IsOwnWindow(AForm: TCustomForm): Boolean;
var
  i: Integer;
begin
  for i := 1 to 32 do   // bounded: nothing forbids two forms to name each other
  begin
    if (AForm = nil) or (FWin = nil) then Exit(False);
    if AForm = FWin then Exit(True);
    AForm := OpenerOf(AForm);
  end;
  Result := False;
end;

function TTyCustomPopover.DialogOverLent: Boolean;
begin
  Result := FPassive and FLent and (Application.ModalLevel > FModalLevel);
end;

function TTyCustomPopover.FocusInOpened: Boolean;
begin
  Result := (Screen.ActiveCustomForm <> FWin) and IsOwnWindow(Screen.ActiveCustomForm);
end;

{ Whether AForm, which may be gone, is there and visible. }
function FormIsUp(AForm: TCustomForm): Boolean;
begin
  Result := (Screen.CustomFormIndex(AForm) >= 0) and AForm.Visible;
end;

{ Whether AForm is on screen and not minimised, as the system has it: minimising the application
  hides a main form that shares its taskbar button, and the form still says it is visible. }
function FormOnScreen(AForm: TCustomForm): Boolean;
begin
  Result := AForm.HandleAllocated and IsWindowVisible(AForm.Handle)
    and not IsIconic(AForm.Handle);
end;

procedure TTyCustomPopover.StartWatch(const AAnchorScreen: TRect);
var
  inIt: Boolean;
  f: TCustomForm;
begin
  { A Show of a popover that is up, or fading out, with the user in it leaves the focus there.
    One that is only going up may still be on record as the form that had it last. }
  inIt := (FWin <> nil) and FWin.Visible and WindowActive;
  FUserInside := FUserInside and inIt;
  FModalLevel := Application.ModalLevel;
  f := nil;
  if AnchorControl <> nil then f := GetParentForm(AnchorControl);
  if f = nil then f := Screen.ActiveCustomForm;
  if not IsOwnWindow(f) then FHostForm := f;   // shown again from inside: over the same as before
  FPassive := False;
  if not FActivateOnPopup and not inIt then BeginPassive;
  FAnchorRect := AAnchorScreen;
  FOutsideMs := 0;
  FPointerSeen := PointerOver;   // it may be gone again by the first tick
  SyncWatch;
end;

procedure TTyCustomPopover.BeginPassive;
begin
  FPassive := True;
  FLent := False;
  FHandedFrom := nil;
  FActiveSeen := False;
  FActiveForm := Screen.ActiveCustomForm;
  FHostShown := False;
  FAnchorShown := False;
  AnchorGone;   // notes where they are
end;

procedure TTyCustomPopover.SyncWatch;
var
  watch, hold: Boolean;
begin
  hold := FShowing and FPassive;
  watch := hold or (FShowing and FCloseOnMouseLeave);
  if watch and (FWatchTimer = nil) then
  begin
    FWatchTimer := TTimer.Create(nil);   // freed in Destroy
    FWatchTimer.Enabled := False;
    FWatchTimer.Interval := CWatchMs;
    FWatchTimer.OnTimer := @WatchTimerTick;
  end;
  if FWatchTimer <> nil then FWatchTimer.Enabled := watch;
  if (Application = nil) or (Screen = nil) then Exit;
  { Only on a change: LCL moves a handler that is added again to the other end of its list, and
    this may be running from inside one of these lists. }
  watch := watch or FTargetPress;
  if watch <> FInputHooked then
  begin
    FInputHooked := watch;
    if watch then Application.AddOnUserInputHandler(@AppUserInput)
    else Application.RemoveOnUserInputHandler(@AppUserInput);
  end;
  if hold <> FPassiveHooked then
  begin
    FPassiveHooked := hold;
    if hold then
    begin
      // False = asked first: of several popovers the one that came up last goes first.
      Application.AddOnKeyDownHandler(@AppUnhandledKeyDown, False);
      Application.AddOnDeactivateHandler(@AppDeactivated);
      Screen.AddHandlerActiveFormChanged(@ActiveFormChanged);
      Screen.AddHandlerFormVisibleChanged(@FormVisibleChanged);
    end
    else
    begin
      Application.RemoveOnKeyDownHandler(@AppUnhandledKeyDown);
      Application.RemoveOnDeactivateHandler(@AppDeactivated);
      Screen.RemoveHandlerActiveFormChanged(@ActiveFormChanged);
      Screen.RemoveHandlerFormVisibleChanged(@FormVisibleChanged);
    end;
  end;
end;

procedure TTyCustomPopover.SetCloseOnMouseLeave(AValue: Boolean);
begin
  if FCloseOnMouseLeave = AValue then Exit;
  FCloseOnMouseLeave := AValue;
  SyncWatch;   // one that is up is watched from now on, or no more
end;

procedure TTyCustomPopover.EndPassive;
begin
  FPassive := False;
  SyncWatch;
end;

procedure TTyCustomPopover.PressSeen(ASender: TObject);
var
  f: TCustomForm;
begin
  if not FShowing then Exit;
  f := nil;
  if ASender is TControl then f := GetParentForm(TControl(ASender));
  if not IsOwnWindow(f) then
  begin
    // Without FPassive the window's deactivation says so.
    if FPassive and not DialogOverLent then WentElsewhere;
    Exit;
  end;
  if f <> FWin then Exit;   // in something opened from inside
  FUserInside := True;
  if not FPassive then Exit;
  EndPassive;
  // The system activates a window that is clicked, before it sends the press on.
  if not WindowActive then ActivateWindow;
end;

procedure TTyCustomPopover.KeySeen(ASender: TObject);
begin
  if not FShowing or (FUserInside and not FPassive) then Exit;
  if not (ASender is TControl) or (GetParentForm(TControl(ASender)) <> FWin) then Exit;
  // A key that comes here: the focus is in the popover already, put there by the application.
  FUserInside := True;
  if FPassive then EndPassive;
end;

function TTyCustomPopover.TakesEscapeFrom(AForm: TCustomForm): Boolean;
begin
  { Not from a dialog that came up since: that is no form the popover was put up over, or beside,
    even where it is the active one now. }
  Result := FShowing and FPassive and FCloseOnEscape and (AForm <> nil)
    and (Application.ModalLevel <= FModalLevel)
    and ((AForm = FHostForm) or (AForm = FActiveForm) or IsOwnWindow(AForm));
  { #745. What was opened from an ordinary one has its Escape to itself, with a use for it or not:
    the popover under it does not go first. }
  if FLent and (AForm <> FWin) and IsOwnWindow(AForm) then Result := False;
end;

function TTyCustomPopover.LeavesEscape: Boolean;
var
  i: Integer;
  f: TCustomForm;
begin
  for i := 0 to Screen.CustomFormCount - 1 do
  begin
    f := Screen.CustomForms[i];
    if (f <> FWin) and (f is TTyPopoverWindow) and IsOwnWindow(f)
       and TTyPopoverWindow(f).FOwnerPop.TakesEscapeFrom(FWin) then Exit(True);
  end;
  Result := False;
end;

procedure TTyCustomPopover.AppUnhandledKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
var
  k: Word;
begin
  { The focused control had the key first and had no use for it: TTySplitView closes its overlay
    pane the same way. One pressed in the popover itself is its window's (KeyDown). }
  if (Key <> VK_ESCAPE) or (Shift <> []) or not (Sender is TControl) then Exit;
  if not TakesEscapeFrom(GetParentForm(TControl(Sender))) then Exit;
  { The key is used up. LCL has it down as one to answer when it is let go, with the form's
    Cancel button; told now that it is up, for no control, it forgets it. }
  k := Key;
  Application.ControlKeyUp(nil, k, Shift);
  Key := 0;
  Dismiss(phrEscape);
end;

procedure TTyCustomPopover.ActiveFormChanged(Sender: TObject; Form: TCustomForm);
var
  old: TCustomForm;
begin
  if not (FShowing and FPassive) or (Form = nil) then Exit;
  if FLent then
  begin
    old := FActiveForm;
    FActiveForm := Form;
    if Form = FWin then
      EndPassive   // what was opened has closed, or the user has come back from it
    else if IsOwnWindow(Form) or DialogOverLent then
      // it goes on in there
    else if FormIsUp(old) then
      WentElsewhere   // the user left what was opened, or the application did
    else
      FHandedFrom := old;   // closed first: where the activation went was the system's choice
    Exit;
  end;
  if IsOwnWindow(Form) then Exit;
  { No form was active yet, or the one that was is gone (neither is in the list); or it has
    closed and handed on, as a drop-down does whose pick put the popover up; or it is the
    popover's own form that comes to the front. }
  if (Screen.CustomFormIndex(FActiveForm) < 0) or not FActiveForm.Visible
     or (Form = FHostForm) then
    FActiveForm := Form;
  if Form <> FActiveForm then WentElsewhere;
end;

{ #745. What had the activation from this popover closes: take it back, unless the user or the
  application has put it somewhere since. The system has passed it on already, and not always here:
  on Windows it goes to the window's owner, which is the popover for a list but not for a menu.
  Where the widgetset cannot give it back the popover goes on watching. }
procedure TTyCustomPopover.FormVisibleChanged(Sender: TObject; Form: TCustomForm);
begin
  if not (FShowing and FPassive and FLent) or Form.Visible or (OpenerOf(Form) <> FWin) then Exit;
  if DialogOverLent or not Application.Active then Exit;
  if (Form = FHandedFrom) or not FormIsUp(FActiveForm) then ActivateWindow;
end;

procedure TTyCustomPopover.AppDeactivated(Sender: TObject);
begin
  if FShowing and FPassive and not FocusInOpened and not DialogOverLent then WentElsewhere;
end;

function TTyCustomPopover.AnchorGone: Boolean;
var
  pop: TTyCustomPopover;
  c: TControl;
  up, coming: Boolean;
begin
  if FHostForm <> nil then
  begin
    if Screen.CustomFormIndex(FHostForm) < 0 then Exit(True);
    coming := False;
    if FHostForm is TTyPopoverWindow then
    begin
      pop := TTyPopoverWindow(FHostForm).FOwnerPop;
      if not pop.FShowing then Exit(True);
      coming := pop.FAnimActive;   // still moving in: its place counts once it is there
    end;
    up := FormOnScreen(FHostForm);
    if FHostShown and not (up and EqualRect(FHostForm.BoundsRect, FHostBounds)) then
      Exit(True);
    FHostShown := up and not coming;
    FHostBounds := FHostForm.BoundsRect;
  end;
  c := AnchorControl;
  if c <> nil then
  begin
    up := c.IsVisible;
    if FAnchorShown and not up then Exit(True);
    FAnchorShown := up;
  end;
  Result := False;
end;

{ Whether P is in the gap A and B face each other across, one above the other or side by side.
  Where there is no gap that way the rect comes out inverted, and holds no point. }
function InGap(const A, B: TRect; const P: TPoint): Boolean;
begin
  Result := PtInRect(Rect(Max(A.Left, B.Left), Min(A.Bottom, B.Bottom),
                          Min(A.Right, B.Right), Max(A.Top, B.Top)), P)
         or PtInRect(Rect(Min(A.Right, B.Right), Max(A.Top, B.Top),
                          Max(A.Left, B.Left), Min(A.Bottom, B.Bottom)), P);
end;

function TTyCustomPopover.PointerOver: Boolean;
var
  p: TPoint;
  r: TRect;
begin
  p := PointerPos;
  r := FWin.BoundsRect;
  Result := PtInRect(r, p) or PtInRect(FAnchorRect, p) or InGap(FAnchorRect, r, p);
end;

function TTyCustomPopover.HeldOpen: Boolean;
var
  i: Integer;
  f: TCustomForm;
begin
  if FUserInside and WindowActive then Exit(True);
  // A context menu does not say what window it was opened from. There is one at a time.
  if (ActivePopupMenu <> nil) or (Application.ModalLevel > FModalLevel) then Exit(True);
  for i := 0 to Screen.CustomFormCount - 1 do
  begin
    f := Screen.CustomForms[i];
    if (f <> FWin) and f.Visible and IsOwnWindow(f) then Exit(True);
  end;
  Result := False;
end;

procedure TTyCustomPopover.WatchTick(AMs: Integer);
var
  isActive: Boolean;
begin
  if not FShowing then Exit;
  if FPassive then
  begin
    if not FLent and AnchorGone then
    begin
      Hide;
      Exit;
    end;
    // A dialog of the system takes the activation too, and there is no form to tell of it.
    if FCloseOnClickOutside and not FLent and (Application.ModalLevel > FModalLevel)
       and not FocusInOpened then
    begin
      Dismiss(phrClickOutside);
      Exit;
    end;
    { The application put the focus into it, or the widgetset did not leave the focus where it
      was. Two looks running: some widgetsets take the activation back only a moment later. }
    isActive := WindowActive;
    if isActive and FActiveSeen then EndPassive;
    FActiveSeen := isActive;
  end;
  if not FCloseOnMouseLeave then Exit;
  if PointerOver then
  begin
    FPointerSeen := True;
    FOutsideMs := 0;
  end
  else if HeldOpen then
    FOutsideMs := 0
  else if FPointerSeen then
  begin
    Inc(FOutsideMs, AMs);
    if FOutsideMs >= TyPopoverLeaveDelay then Dismiss(phrMouseLeave);
  end;
end;

procedure TTyCustomPopover.WatchTimerTick(Sender: TObject);
begin
  WatchTick(FWatchTimer.Interval);
end;

// ---------------------------------------------------------------------------
// Animation
// ---------------------------------------------------------------------------
function TTyCustomPopover.ShowDurationMs: Integer;
begin
  Result := FAnimationOptions.ShowingAnimationTime;
  if Result < 0 then Result := StyleMetric(TyPopoverShowDurationVar, TyPopoverShowDuration);
  if Result < 0 then Result := 0;
end;

function TTyCustomPopover.HideDurationMs: Integer;
begin
  Result := FAnimationOptions.HidingAnimationTime;
  if Result < 0 then Result := StyleMetric(TyPopoverHideDurationVar, TyPopoverHideDuration);
  if Result < 0 then Result := 0;
end;

function TTyCustomPopover.MoveDistanceAt(APPI: Integer): Integer;
begin
  if APPI <= 0 then APPI := 96;
  Result := MulDiv(StyleMetric(TyPopoverMoveDistanceVar, TyPopoverMoveDistance), APPI, 96);
  if Result < 0 then Result := 0;
end;

function TTyCustomPopover.WantsFade: Boolean;
begin
  Result := FAnimationsEnabled and FAnimationOptions.FadeEffect and TyPopoverFadeSupported
    and ActiveController.AnimationsOn;
end;

function TTyCustomPopover.WantsMove: Boolean;
begin
  Result := FAnimationsEnabled and FAnimationOptions.MoveEffect and ActiveController.AnimationsOn;
end;

function TTyCustomPopover.CanDriveAnimation: Boolean;
begin
  Result := (FWin <> nil) and FWin.HandleAllocated and FWin.Visible;
end;

procedure TTyCustomPopover.ArmShowAnimation(const AGeometry: TTyPopoverGeometry; APPI: Integer);
var
  dur, dist: Integer;
begin
  StopAnimation;   // a stale opacity from an interrupted run must not leak into this one
  if FWin = nil then Exit;
  dur := ShowDurationMs;
  if dur <= 0 then Exit;
  dist := MoveDistanceAt(APPI);
  FAnimFade := WantsFade;
  FAnimMove := WantsMove and (dist > 0);
  if not (FAnimFade or FAnimMove) then Exit;
  FRestFrame := AGeometry.Frame;
  if FAnimMove and FFlyoutPanel.Active then
    TyFlyoutMoveOffset(FFlyoutPanel.Align, dist, FMoveDX, FMoveDY)
  else if FAnimMove then
    TyPopoverMoveOffset(AGeometry.Side, dist, FMoveDX, FMoveDY)
  else
  begin
    FMoveDX := 0;
    FMoveDY := 0;
  end;
  if FAnimFade then FFadeAnim := TyAnimatorInit(dur, teEaseOutCubic)
  else FFadeAnim.SetTargetImmediate(1);
  if FAnimMove then FMoveAnim := TyAnimatorInit(dur, teEaseOutCubic)
  else FMoveAnim.SetTargetImmediate(1);
  FAnimActive := True;
  ApplyAnimFrame;
end;

function TTyCustomPopover.TurnBackHide(const AAnchorScreen, AWorkArea: TRect;
  APPI: Integer): Boolean;
var
  geo: TTyPopoverGeometry;
begin
  Result := False;
  if not FHiding then Exit;
  geo := GeometryIn(AAnchorScreen, AWorkArea, APPI);
  if (FWin <> nil) and EqualRect(geo.Frame, FRestFrame) and (geo.Side = FWin.FSide) then
  begin
    FHiding := False;
    FShowing := True;
    FFadeAnim.DurationMs := ShowDurationMs;
    FFadeAnim.Target := 1;
    FMoveAnim.Target := 1;   // a move the hide froze carries on in
    FAnimActive := True;
    StartAnimTimer;
    NotifyObservers;   // #296: up again
    Exit(True);
  end;
  FinishHide;
end;

procedure TTyCustomPopover.ApplyAnimFrame;
var
  e: Single;
  v: Integer;
begin
  if FWin = nil then Exit;
  if FAnimFade then
  begin
    v := Round(255 * FFadeAnim.Eased);
    if v < 0 then v := 0 else if v > 255 then v := 255;
    FWin.AlphaBlendValue := v;   // value first: turning AlphaBlend on must not flash opaque
    FWin.AlphaBlend := True;
    FFadeOn := True;
  end;
  if FAnimMove then
  begin
    e := 1 - FMoveAnim.Eased;
    FWin.SetBounds(FRestFrame.Left + Round(FMoveDX * e), FRestFrame.Top + Round(FMoveDY * e),
      FRestFrame.Right - FRestFrame.Left, FRestFrame.Bottom - FRestFrame.Top);
  end;
end;

function TTyCustomPopover.AdvanceAnimation(AMs: Integer): Boolean;
var
  a, b: Boolean;
begin
  Result := False;
  if not FAnimActive then Exit;
  AMs := ActiveController.AnimationStepMs(True, AMs);   // AnimationsEnabled's setter stops it itself
  a := FFadeAnim.Advance(AMs);
  b := FMoveAnim.Advance(AMs);
  Result := a or b;
  if Result then ApplyAnimFrame;
  if not (FFadeAnim.Running or FMoveAnim.Running) then
    AnimationFinished;
end;

procedure TTyCustomPopover.AnimationFinished;
begin
  if FHiding then
    FinishHide
  else
  begin
    StopAnimation;
    // Settled: exactly the placement, whatever rounding the last frame did.
    if FWin <> nil then
      FWin.SetBounds(FRestFrame.Left, FRestFrame.Top,
        FRestFrame.Right - FRestFrame.Left, FRestFrame.Bottom - FRestFrame.Top);
  end;
end;

procedure TTyCustomPopover.StopAnimation;
begin
  if FAnimTimer <> nil then FAnimTimer.Enabled := False;
  FAnimActive := False;
  FFadeAnim.SetTargetImmediate(1);
  FMoveAnim.SetTargetImmediate(1);
  if FFadeOn then
  begin
    FFadeOn := False;
    { Opaque, and off the layered path again (Win32 drops WS_EX_LAYERED): a popup that is
      not fading paints exactly as one that never animated. }
    if (FWin <> nil) and not (csDestroying in FWin.ComponentState) then
    begin
      FWin.AlphaBlendValue := 255;
      FWin.AlphaBlend := False;
    end;
  end;
end;

procedure TTyCustomPopover.StartAnimTimer;
begin
  if FAnimTimer = nil then
  begin
    FAnimTimer := TTimer.Create(nil);   // freed in Destroy, after it is stopped
    FAnimTimer.Interval := 16;          // ~60 fps, the library's animation tick
    FAnimTimer.OnTimer := @AnimTimerTick;
  end;
  FAnimTimer.Enabled := True;
end;

procedure TTyCustomPopover.AnimTimerTick(Sender: TObject);
begin
  if not FAnimActive then
  begin
    FAnimTimer.Enabled := False;
    Exit;
  end;
  AdvanceAnimation(FAnimTimer.Interval);
end;

procedure TTyCustomPopover.SetAnimationsEnabled(AValue: Boolean);
begin
  if FAnimationsEnabled = AValue then Exit;
  FAnimationsEnabled := AValue;
  // Off mid-animation: no half-faded popup left behind -- finish it now.
  if (not AValue) and FAnimActive then AnimationFinished;
end;

procedure TTyCustomPopover.SetAnimationOptions(AValue: TTyPopoverAnimationOptions);
begin
  FAnimationOptions.Assign(AValue);
end;

procedure TTyCustomPopover.SetFlyoutPanel(AValue: TTyPopoverFlyoutPanel);
begin
  FFlyoutPanel.Assign(AValue);
end;

function TTyCustomPopover.ArrowShown: Boolean;
begin
  Result := FShowArrow and not FFlyoutPanel.Active;
end;

// ---------------------------------------------------------------------------
// Painting
// ---------------------------------------------------------------------------
procedure TTyCustomPopover.RenderTo(ACanvas: TCanvas; const ARect: TRect; ASide: TTyPopoverSide;
  ATipLocal, APPI: Integer);
var
  P: TTyPainter;
  S, tS: TTyStyleSet;
  R: TRect;
  Lay: TTyPopoverLayout;
  tip, b1, b2: TPoint;
  pside: TTyPointerSide;
  ptip, phalf, pdepth, bw: Integer;
  nm: string;
  sz, wt: Integer;
begin
  if APPI <= 0 then APPI := 96;
  S := PopoverStyle;
  P := TTyPainter.Create;
  try
    // A (0,0)-local rect: the painter builds a (W x H) bitmap and blits it at ARect's origin,
    // so a non-zero ARect origin would shift the popup.
    R := Rect(0, 0, ARect.Right - ARect.Left, ARect.Bottom - ARect.Top);
    P.BeginPaint(ACanvas, ARect, APPI);
    if not (tpBackground in S.Present) then
    begin
      // A theme that does not define TyPopover (or this variant of it) gets NO popup body at
      // all rather than a hard-coded one. Degrade, never crash, never invent a colour.
      P.EndPaint;
      Exit;
    end;
    if tpOpacity in S.Present then P.Opacity := S.Opacity;

    Lay := LayoutIn(R.Right - R.Left, R.Bottom - R.Top, ASide, ATipLocal, APPI);
    if Lay.BodyRect.Right <= Lay.BodyRect.Left then
    begin
      P.EndPaint;
      Exit;
    end;

    { The arrow is the body carried out past its own edge, so it takes the body's SOLID fill.
      A gradient / image / nine-slice body gets NO arrow: there is no one colour to carry out
      there, and inventing one is exactly what this library does not do. (The strip is still
      reserved, so nothing shifts — such a theme simply reads as a floating card. A theme that
      wants an arrow on a gradient popup should set ShowArrow off, or a solid TyPopover.)

      With an arrow, body and wedge are ONE path: drawn as two shapes the body's own border
      ran straight across the wedge's base, so the arrow read as a separate sliver stuck onto
      a closed box. One outline has no interior edge to stroke.

      No shadow either way: the window is cut to this silhouette, so a drop shadow would be
      cut off with everything else outside it. Elevation is the OS's business for a top-level. }
    bw := 0;
    if TyBorderVisible(S) then bw := S.BorderWidth;
    if (S.Background.Kind = tfkSolid) and TyPopoverArrowPoints(Lay, ASide, tip, b1, b2) then
    begin
      { ASide names the side OF THE ANCHOR the body sits on, so the wedge leaves the OPPOSITE
        edge of the body: a popup ABOVE its anchor points DOWN. }
      case ASide of
        psvTop:    pside := tpsBottom;
        psvBottom: pside := tpsTop;
        psvLeft:   pside := tpsRight;
      else
        pside := tpsLeft;
      end;
      if pside in [tpsTop, tpsBottom] then
      begin
        ptip := tip.X;
        phalf := (b2.X - b1.X) div 2;
        pdepth := Abs(tip.Y - b1.Y);
      end
      else
      begin
        ptip := tip.Y;
        phalf := (b2.Y - b1.Y) div 2;
        pdepth := Abs(tip.X - b1.X);
      end;
      P.FillPointerShape(Lay.BodyRect, TyEffectiveCorners(S), pside, ptip, phalf, pdepth,
        S.Background.Color, S.BorderColor, bw);
    end
    else
    begin
      P.FillBackground(Lay.BodyRect, S.Background, TyEffectiveCorners(S), bw > 0);
      if bw > 0 then
        P.StrokeBorder(Lay.BodyRect, TyEffectiveCorners(S), bw, S.BorderColor);
    end;

    if Lay.TitleRect.Right > Lay.TitleRect.Left then
    begin
      tS := TitleStyle;
      // An undefined TyPopoverTitle leaves no background -> no band, and the headline still
      // draws in the popup's own ink. A theme that fills it gets a header strip for free.
      if tpBackground in tS.Present then
        P.FillBackground(Lay.TitleRect, tS.Background, TyEffectiveCorners(tS));
      TitleFont(nm, sz, wt);
      // Left-aligned + ellipsised: a popup narrower than its headline shows 'Confirm dele…',
      // not a glyph sheared at the clip edge. No mnemonic parsing (see the property).
      P.DrawText(Lay.TitleRect, FTitle, nm, sz, wt, TitleInk, taLeftJustify, tlCenter, True);
    end;

    // ContentRect is not painted: a real control lives there, and it paints itself.
    P.EndPaint;
  finally
    P.Free;
  end;
end;

// ---------------------------------------------------------------------------
// Property setters
// ---------------------------------------------------------------------------
procedure TTyCustomPopover.SetTarget(AValue: TControl);
var
  old: TControl;
begin
  if FTarget = AValue then Exit;
  old := FTarget;
  FTarget := AValue;
  // #296: not when the old target still refers to us (a tool button dropping this popover).
  TyDropFreeNotificationLink(Self, old);
  if FTarget <> nil then FTarget.FreeNotification(Self);
end;

procedure TTyCustomPopover.SetContent(AValue: TWinControl);
var
  old: TWinControl;
begin
  if FContent = AValue then Exit;
  // Swapping the content out from under a live popup would strand the old one in our window:
  // put it home first, and let the caller re-Show with the new one. A popup still fading out
  // finishes now, and one that is up goes down without a fade (#664): the content it releases
  // is the one it adopted.
  if FHiding then FinishHide;
  if FAdopted then GiveUpContent;
  old := FContent;
  FContent := AValue;
  TyDropFreeNotificationLink(Self, old);   // #296: the one rule for every reference
  if FContent <> nil then FContent.FreeNotification(Self);
end;

procedure TTyCustomPopover.SetKeepContent(AValue: Boolean);
begin
  if FKeepContent = AValue then Exit;
  FKeepContent := AValue;
  // A popover that is up, or fading out, gives the content back when it is down.
  if not AValue and not (FShowing or FHiding) then ReleaseContent;
end;

procedure TTyCustomPopover.SetPlacement(AValue: TTyPopoverPlacement);
begin
  if FPlacement = AValue then Exit;
  FPlacement := AValue;
  // A live popup does not jump: the placement is read when it goes up. Moving it under the
  // pointer mid-gesture is how a user loses the button they were reaching for.
end;

procedure TTyCustomPopover.SetTitle(const AValue: TCaption);
begin
  if FTitle = AValue then Exit;
  FTitle := AValue;
  // '' <-> text is a SIZE change (the title's whole band), so a live popup would have to be
  // re-measured, re-placed and its content re-bounded. Repaint only: the new size lands on
  // the next Show, which is when a popover's geometry is decided.
  if (FWin <> nil) and FWin.Visible then FWin.Invalidate;
end;

procedure TTyCustomPopover.SetShowArrow(AValue: Boolean);
begin
  if FShowArrow = AValue then Exit;
  FShowArrow := AValue;
  if (FWin <> nil) and FWin.Visible then FWin.Invalidate;
end;

procedure TTyCustomPopover.Restyle;
begin
  if (FWin <> nil) and FWin.Visible then
  begin
    EnsureWindow;   // re-takes the body's fill as the window Color
    FWin.Invalidate;
  end;
end;

procedure TTyCustomPopover.SetStyleClass(const AValue: string);
begin
  if FStyleClass = AValue then Exit;
  FStyleClass := AValue;
  Restyle;
end;

procedure TTyCustomPopover.SetStyleOverride(const AValue: string);
begin
  if FStyleOverride = AValue then Exit;
  FStyleOverride := AValue;
  { A live popup repaints in the new look. Like Title, a change that would RESIZE it (a
    padding, a token) lands on the next Show -- that is when a popover's geometry is decided. }
  Restyle;
end;

procedure TTyCustomPopover.SetController(AValue: TTyCustomStyleController);
begin
  if FController = AValue then Exit;
  if FController <> nil then FController.RemoveFreeNotification(Self);
  FController := AValue;
  if FController <> nil then FController.FreeNotification(Self);
  Restyle;
end;

procedure TTyCustomPopover.Notification(AComponent: TComponent; Operation: TOperation);
var
  anchorFreed: Boolean;
begin
  inherited Notification(AComponent, Operation);
  if Operation <> opRemove then Exit;
  anchorFreed := FShowing and FPassive and (AComponent = AnchorControl);   // #720
  if FObservers <> nil then FObservers.Remove(AComponent);   // #296: an observer going away
  if AComponent = FShownFor then FShownFor := nil;
  { #381: the borrowed content's own parent, freed while the popup has the content. It is let
    go of, and the content is left unparented when it goes back: what LCL leaves of a freed
    control's children (it never frees them; their owner does). On its own, not in the chain
    below: the parent can be the Target as well. }
  if AComponent = FOrigParent then FOrigParent := nil;
  if AComponent = FController then
    FController := nil          // fall back to TyDefaultController rather than dangle
  else if AComponent = FTarget then
    FTarget := nil
  else if AComponent = FContent then
  begin
    // The container is being freed out from under a live popup. Drop the adoption WITHOUT
    // releasing (there is nothing left to hand back), then take the popup down: a popover
    // whose content just died has nothing left to show.
    FAdopted := False;
    FKept := False;
    FContent := nil;
    FOrigParent := nil;   // #381: nothing goes back to it now
    Hide;
  end;
  if anchorFreed then Hide;
end;

end.
