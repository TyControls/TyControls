unit tyControls.Popup;
{$mode objfpc}{$H+}

{ Shared dropdown-popup helpers used by TTyComboBox, TTyDateTimePicker, etc.

  TyPopupRect   — pure function: compute a screen rect for a dropdown,
                  dropping below the anchor and flipping above when there
                  isn't room below within the screen height.

  TTyDropdownPopup — reusable borderless popup-window host.  Extracted from
                     TTyComboBox.DoDropDown / ApplyPopupRegion / PopupResize /
                     PopupDeactivate so multiple controls can share the same
                     battle-tested mechanics.
}

interface
uses
  Classes, SysUtils, Types, Controls, Forms, ExtCtrls, LCLType, LCLIntf, LMessages, LCLVersion,
  tyControls.Types, tyControls.Controller, tyControls.PlatformWS;

// ---------------------------------------------------------------------------
// TyPopupRect — screen rect for a dropdown of (AContentW x AContentH)
// anchored to AAnchorScreen (screen coordinates).
// Drops below the anchor; flips above when there isn't AContentH room below
// within AScreenH.
//
// ARightToLeft moves the ALIGNMENT EDGE, not the drop direction: a mirrored
// dropdown lines its RIGHT edge up with the anchor's right edge, because that is
// the edge a right-to-left reader's eye starts from and the edge the host's own
// button now sits at the far side of. The vertical flip is untouched -- up/down
// is an axis the reading direction does not reach.
// ---------------------------------------------------------------------------
function TyPopupRect(const AAnchorScreen: TRect;
  AContentW, AContentH, AScreenH: Integer;
  ARightToLeft: Boolean = False): TRect; overload;

{ #148: the same, inside AWorkArea -- the work area of the monitor the anchor is on. It flips
  above when the work area has no room below, and moves sideways to stay in it. The one above
  reads a screen whose top-left is 0, 0 and is only that tall: on a monitor left of or above
  the primary one, or of another size, a drop-down opened partly off screen or flipped the
  wrong way. }
function TyPopupRect(const AAnchorScreen: TRect; AContentW, AContentH: Integer;
  const AWorkArea: TRect; ARightToLeft: Boolean = False): TRect; overload;

{ #148: the work area of the monitor AAnchorScreen is on, the nearest one when it is on none,
  or the primary screen when there is no monitor to ask. Drop-downs, the balloon hint and the
  popover are placed against it, as the menus are. }
function TyMonitorWorkArea(const AAnchorScreen: TRect): TRect;
{ The scale a pop-up window at AAnchorScreen has once it shows, which is what it has to be
  measured at (#666): that of the monitor there where the LCL scales the application's windows to
  their monitor, Screen.PixelsPerInch otherwise. }
function TyMonitorPPI(const AAnchorScreen: TRect): Integer;

var
  { What the pop-ups ask for that work area: TyMonitorWorkArea. A test stands up a second
    monitor with it. }
  TyPopupWorkArea: function(const AAnchorScreen: TRect): TRect = @TyMonitorWorkArea;

// ---------------------------------------------------------------------------
// TTyDropdownPopup — borderless popup-window host.
// ---------------------------------------------------------------------------
type
  { #745. A window of this library that is opened from another one and takes the activation: a
    drop-down list, a calendar, a menu, an overflow window. It names the form it came from, so that
    a popover or an overflow window can tell what belongs to it. }
  TTyOpenedForm = class(TForm)
  private
    FOpener: TCustomForm;
    function GetOpener: TCustomForm;
  public
    { nil when that form is gone, too. }
    property Opener: TCustomForm read GetOpener write FOpener;
  end;

  { #745, #766. A fly-out closes when it loses the activation. The list of a combo box in it is a
    window that takes the activation, so the fly-out went as the list opened, and the list was left
    on the screen alone; a calendar and a menu did the same. What is opened from inside belongs to
    the fly-out: it lends the activation and stays.

    It is not told any more, then, that the user goes elsewhere. This watches for it: OnLeft comes
    when another form becomes the active one, when the application loses the activation, and on a
    press or a key in another form. When what was opened closes by itself the fly-out gets the
    activation back; where the desktop does not give it the watching goes on. }
  TTyLentActivation = class
  private
    FWindow: TCustomForm;
    FLent: Boolean;
    FLentTo: TCustomForm;     // the form that has it meanwhile; looked up before use, it may be gone
    FModalLevel: Integer;     // the application's, as it was lent
    FOnLeft: TNotifyEvent;
    procedure SetLent(AValue: Boolean);
    function OpenedIsActive: Boolean;
    procedure Left;
    procedure ActiveFormChanged(Sender: TObject; Form: TCustomForm);
    procedure FormVisibleChanged(Sender: TObject; Form: TCustomForm);
    procedure AppDeactivated(Sender: TObject);
    procedure CheckApplication(Data: PtrInt);
    { LCL's type for this handler changed with Lazarus 5.0. }
    {$IF LCL_FULLVERSION >= 4990000}
    procedure AppUserInput(Sender: TObject; var Msg: TLMessage);
    {$ELSE}
    procedure AppUserInput(Sender: TObject; Msg: Cardinal);
    {$ENDIF}
    procedure InputSeen(ASender: TObject; AMsg: Cardinal);
  protected
    { Ask for the activation. Nothing says that the desktop gives it. }
    procedure TakeActivation; virtual;
  public
    constructor Create(AWindow: TCustomForm; AOnLeft: TNotifyEvent);
    destructor Destroy; override;
    { The window has lost the activation. True: to something opened from inside it, and it is to
      stay. False: the user went elsewhere. }
    function Lend: Boolean;
    { The window goes, whoever asked for it: what is still open over it goes along. Before it is
      hidden. }
    procedure Finish;
    property Lent: Boolean read FLent;
  end;

  TTyDropdownPopup = class
  private
    FForm        : TForm;
    FContent     : TControl;
    FAnchor      : TControl;        // anchor control of the last Popup (for in-place Resize)
    FRect        : TRect;           // last computed screen rect (for deferred Qt re-apply)
    FCornerRadiusLogical: Integer;
    FOnClose     : TNotifyEvent;
    FController  : TTyStyleController; // for resolving themed corner-radius in ApplyRegion
    FClosing     : Boolean;         // guard: prevents re-entrant deactivate→close→deactivate loops
    FCloseUpTick : QWord;           // tick when popup last closed (deactivate-reopen-race guard)
    FNoActivate  : Boolean;         // show without stealing activation (autocomplete popups)
    FRightToLeft : Boolean;         // alignment edge of the last Popup (Resize re-uses it)
    { #789. A NoActivate popup never has the activation, so nothing tells it that the user has gone
      elsewhere. While one is up it is watched for: another form becomes the active one, the
      application loses the activation, a mouse button goes down anywhere but on the popup and the
      anchor. The timer looks for what sends no notice (AnchorGone). }
    FWatching    : Boolean;
    FWatchTimer  : TTimer;
    FHost        : TCustomForm;     // the anchor's form; may be gone, so only compared
    FAnchorPos   : TPoint;          // where the anchor was on the screen as the popup was put there
    { What was typed may move the anchor: OnChange comes after the popup, and a window manager moves
      a form later still. So the popup goes with the anchor for these looks of the timer yet. }
    FSettling    : Integer;
    procedure Watch(AOn: Boolean);
    function AnchorMoved: Boolean;
    { The anchor is not where the popup is any more: it has moved, with its form or on it, or it is
      on another form. Or that form is hidden, minimized, or disabled, as by a dialog of the
      system. }
    function AnchorGone: Boolean;
    { Close, once what the user did there is through. }
    procedure WentElsewhere(Sender: TObject);
    procedure ActiveFormChanged(Sender: TObject; Form: TCustomForm);
    {$IF LCL_FULLVERSION >= 4990000}
    procedure AppUserInput(Sender: TObject; var Msg: TLMessage);
    {$ELSE}
    procedure AppUserInput(Sender: TObject; Msg: Cardinal);
    {$ENDIF}
    procedure InputSeen(ASender: TObject; AMsg: Cardinal);
    procedure WatchTick(Sender: TObject);

    procedure FormDeactivate(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure DeferredReapplyGeometry(Data: PtrInt);
    procedure ApplyRegion(AWidth, AHeight: Integer);
    { GTK3/Wayland: the compositor dismissed our grabbing xdg_popup (a click outside, even on a bare
      panel) and GDK unmapped it. Sync the LCL side. Deferred so we never re-enter teardown from
      inside GDK's own hide; idempotent because the signal also fires when we hide ourselves. }
    procedure HandleCompositorDismiss(Sender: TObject);
    procedure DeferredClose(Data: PtrInt);
  public
    constructor Create;
    destructor Destroy; override;

    { Parent AControl into the form with Align=alClient.  Call before Popup.
      May be called repeatedly to SWAP content (e.g. a text list vs a colour list);
      the previous content is un-parented (NOT freed) first. Passing the same control
      again is a no-op. The helper only PARENTS the content; the caller retains
      ownership (unless AControl.Owner = the form) and is responsible for freeing it. }
    procedure SetContent(AControl: TControl);

    { Compute the screen rect via TyPopupRect, size/show the form non-activating,
      apply the rounded region.  AAnchor is the control the popup drops from
      (its ClientToScreen(Rect(0,0,Width,Height)) is used as the anchor rect).
      ARightToLeft aligns the popup's RIGHT edge to the anchor's right edge; it is
      remembered so a later Resize re-anchors to the same edge. }
    procedure Popup(AAnchor: TControl; AContentWidth, AContentHeight: Integer;
      ARightToLeft: Boolean = False);

    { Re-anchor + resize an ALREADY-open popup in place — recomputes the drop rect
      from the last anchor and re-applies the region, but does NOT re-Show and does
      NOT activate. Used to refresh an autocomplete popup as the filtered row count
      changes without stealing focus back from the owner's editor. No-op if closed. }
    procedure Resize(AContentWidth, AContentHeight: Integer);

    { Hide the popup and fire OnClose (guarded against re-entrancy). }
    procedure Close;

    { True while the popup form is visible. }
    function IsOpen: Boolean;

    { Logical corner radius for the popup window's rounded region (matches the
      hosted content control's theme; 0 = rectangular). }
    property CornerRadiusLogical: Integer
      read FCornerRadiusLogical write FCornerRadiusLogical;

    { Optional style controller used in ApplyRegion to resolve the background
      color for the popup form (fills the corner gaps).  When nil the form
      Color is left at its default.  Set before calling Popup. }
    property Controller: TTyStyleController
      read FController write FController;

    { When True the popup is shown WITHOUT taking activation, so the owner control
      (e.g. an editable ComboBox's embedded edit) keeps focus and keystrokes keep
      flowing. On Win32 the window is never activated, not even for a moment (#628);
      elsewhere it is shown as usual and the owner puts the focus back. Either way the
      popup does not close on OnDeactivate: it closes by itself when the user goes elsewhere
      (#789), and the OWNER must drive Close for the rest (focus-out within the form /
      row-click / Escape). Default False (list-mode popups activate and auto-close on
      deactivate, unchanged). Set before Popup. }
    property NoActivate: Boolean read FNoActivate write FNoActivate;

    { Fired when the popup closes (user click-away, Escape, or programmatic Close). }
    property OnClose: TNotifyEvent read FOnClose write FOnClose;

    { The hosted TForm.  Callers may set KeyPreview / OnKeyDown on it. }
    property Form: TForm read FForm;

    { Tick value (GetTickCount64) recorded at the moment the popup last closed.
      The owner can use this to guard against the click-while-open reopen race:
      PopupDeactivate fires Close BEFORE the owner control's Click handler runs,
      so Click sees IsOpen=False and would reopen.  Guard: reopen only when
      (GetTickCount64 - CloseUpTick > 200). }
    property CloseUpTick: QWord read FCloseUpTick;
  end;

{ A popup's content is parented to the popup's own form, not under its anchor, so a font set on
  the anchor -- or on a container the anchor sits in -- would never reach it. This hands it
  down so the content's walk reads what the anchor's does (TyApplyControlFont, #113): the
  popup form takes the anchor's form's font, the content the anchor's own. }
procedure TyHandPopupFont(APopupForm: TCustomForm; AContent, AAnchor: TControl);

{ #745. Whether AForm is AWindow, or was opened from inside it, in however many steps: a menu, and
  its submenu. A popover or a dialog that is opened from inside is a window of its own. }
function TyOpenedFrom(AForm, AWindow: TCustomForm): Boolean;
{ Whether something that was opened from inside AWindow is up. }
function TyHasOpened(AWindow: TCustomForm): Boolean;

implementation

const
  { #789. How often a passive popup looks whether its anchor is there, in ms (TTyPopover's), and for
    how many looks after it was put there it goes with an anchor that moves. }
  CWatchMs = 50;
  CSettleLooks = 4;

{ ---- #745: what was opened from a fly-out ---- }

function TTyOpenedForm.GetOpener: TCustomForm;
begin
  Result := FOpener;
  if (Screen = nil) or (Screen.CustomFormIndex(Result) < 0) then Result := nil;
end;

function TyOpenedFrom(AForm, AWindow: TCustomForm): Boolean;
var
  i: Integer;
begin
  for i := 1 to 32 do   // bounded: nothing forbids two forms to name each other
  begin
    if (AForm = nil) or (AWindow = nil) then Exit(False);
    if AForm = AWindow then Exit(True);
    if not (AForm is TTyOpenedForm) then Exit(False);
    AForm := TTyOpenedForm(AForm).Opener;
  end;
  Result := False;
end;

function TyHasOpened(AWindow: TCustomForm): Boolean;
var
  i: Integer;
  f: TCustomForm;
begin
  for i := 0 to Screen.CustomFormCount - 1 do
  begin
    f := Screen.CustomForms[i];
    if (f <> AWindow) and f.Visible and TyOpenedFrom(f, AWindow) then Exit(True);
  end;
  Result := False;
end;

{ Whether AForm, which may be gone, is there and visible. }
function FormIsUp(AForm: TCustomForm): Boolean;
begin
  Result := (Screen.CustomFormIndex(AForm) >= 0) and AForm.Visible;
end;

constructor TTyLentActivation.Create(AWindow: TCustomForm; AOnLeft: TNotifyEvent);
begin
  inherited Create;
  FWindow := AWindow;
  FOnLeft := AOnLeft;
end;

destructor TTyLentActivation.Destroy;
begin
  SetLent(False);
  inherited Destroy;
end;

{ The one place the handlers come and go. }
procedure TTyLentActivation.SetLent(AValue: Boolean);
begin
  if FLent = AValue then Exit;
  FLent := AValue;
  // At the end of the program these are gone before the last forms.
  if (Application = nil) or (Screen = nil) then Exit;
  if AValue then
  begin
    FModalLevel := Application.ModalLevel;
    Application.AddOnUserInputHandler(@AppUserInput);
    Application.AddOnDeactivateHandler(@AppDeactivated);
    Screen.AddHandlerActiveFormChanged(@ActiveFormChanged);
    Screen.AddHandlerFormVisibleChanged(@FormVisibleChanged);
  end
  else
  begin
    Application.RemoveOnUserInputHandler(@AppUserInput);
    Application.RemoveOnDeactivateHandler(@AppDeactivated);
    Application.RemoveAsyncCalls(Self);
    Screen.RemoveHandlerActiveFormChanged(@ActiveFormChanged);
    Screen.RemoveHandlerFormVisibleChanged(@FormVisibleChanged);
  end;
end;

function TTyLentActivation.OpenedIsActive: Boolean;
var
  f: TCustomForm;
begin
  f := Screen.ActiveCustomForm;
  Result := (f <> FWindow) and FormIsUp(f) and TyOpenedFrom(f, FWindow);
end;

procedure TTyLentActivation.TakeActivation;
begin
  { Not BringToFront: that does nothing for a window over a modal dialog, and asks for more than
    the activation. }
  if FWindow.Visible and FWindow.HandleAllocated then SetActiveWindow(FWindow.Handle);
end;

function TTyLentActivation.Lend: Boolean;
begin
  Result := OpenedIsActive;
  if Result then FLentTo := Screen.ActiveCustomForm;
  SetLent(Result);
end;

procedure TTyLentActivation.Finish;
var
  along: Boolean;
begin
  if (Screen = nil) or (Application = nil) then Exit;
  along := OpenedIsActive;
  if along and Application.Active then TakeActivation;   // what loses it closes, as ever
  SetLent(False);
  { It did not lose it: the user is in another application, say. A list whose window goes with this
    one would count as open for ever. }
  if along and OpenedIsActive then Screen.ActiveCustomForm.Perform(CM_DEACTIVATE, 0, 0);
end;

procedure TTyLentActivation.Left;
begin
  if not FLent then Exit;
  SetLent(False);   // the user went there: the activation is not to be taken back
  if Assigned(FOnLeft) then FOnLeft(Self);
end;

procedure TTyLentActivation.ActiveFormChanged(Sender: TObject; Form: TCustomForm);
var
  old: TCustomForm;
begin
  if Form = nil then Exit;
  old := FLentTo;
  FLentTo := Form;
  if Form = FWindow then
    SetLent(False)   // what was opened has closed, or the user has come back from it
  else if TyOpenedFrom(Form, FWindow) then
    // it goes on in there
  else if FormIsUp(old) then
    Left;   // the user left what was opened
  { Otherwise that closed first: where the activation went was the system's choice. }
end;

{ What had the activation closes: take it back. The system has passed it on already, and not always
  here: on Windows it goes to the window's owner, which is the fly-out for a list but not for a menu.
  Not where the user leaves: the active form is another one than the last that was heard of. }
procedure TTyLentActivation.FormVisibleChanged(Sender: TObject; Form: TCustomForm);
begin
  if Form.Visible or not (Form is TTyOpenedForm) or (TTyOpenedForm(Form).Opener <> FWindow) then Exit;
  if OpenedIsActive or not Application.Active or (Application.ModalLevel > FModalLevel) then Exit;
  if (Screen.ActiveCustomForm = nil) or (Screen.ActiveCustomForm = FLentTo) then TakeActivation;
end;

{ Some widgetsets say so for a moment as one of the application's own windows comes up. }
procedure TTyLentActivation.AppDeactivated(Sender: TObject);
begin
  Application.QueueAsyncCall(@CheckApplication, 0);
end;

procedure TTyLentActivation.CheckApplication(Data: PtrInt);
begin
  if not Application.Active then Left;
end;

{$IF LCL_FULLVERSION >= 4990000}
procedure TTyLentActivation.AppUserInput(Sender: TObject; var Msg: TLMessage);
begin
  InputSeen(Sender, Msg.Msg);
end;
{$ELSE}
procedure TTyLentActivation.AppUserInput(Sender: TObject; Msg: Cardinal);
begin
  InputSeen(Sender, Msg);
end;
{$ENDIF}

{ A press on another form, or a key in it. For where the activation did not come back: that form may
  have it already, and nothing else tells then that the user went there. }
procedure TTyLentActivation.InputSeen(ASender: TObject; AMsg: Cardinal);
begin
  case AMsg of
    LM_LBUTTONDOWN, LM_RBUTTONDOWN, LM_MBUTTONDOWN, LM_XBUTTONDOWN, LM_NCLBUTTONDOWN: ;
    LM_KEYDOWN, LM_SYSKEYDOWN, CN_KEYDOWN, CN_SYSKEYDOWN:
      if OpenedIsActive then Exit;   // for that one, by way of the form maybe
  else
    Exit;
  end;
  if (ASender is TControl) and not TyOpenedFrom(GetParentForm(TControl(ASender)), FWindow) then Left;
end;

procedure TyHandPopupFont(APopupForm: TCustomForm; AContent, AAnchor: TControl);
var
  top: TCustomForm;
begin
  if AAnchor = nil then Exit;
  top := GetParentForm(AAnchor);
  if (top <> nil) and (APopupForm <> nil) then
    APopupForm.Font.Assign(top.Font);
  if AContent <> nil then
    AContent.Font.Assign(AAnchor.Font);
end;

// ---------------------------------------------------------------------------
// TyPopupRect
// ---------------------------------------------------------------------------
function TyPopupRect(const AAnchorScreen: TRect;
  AContentW, AContentH, AScreenH: Integer;
  ARightToLeft: Boolean): TRect;
begin
  { no sideways bound: what this one always did }
  Result := TyPopupRect(AAnchorScreen, AContentW, AContentH,
    Types.Rect(-MaxInt div 2, 0, MaxInt div 2, AScreenH), ARightToLeft);
end;

function TyMonitorWorkArea(const AAnchorScreen: TRect): TRect;
var
  mon: TMonitor;
begin
  Result := Types.Rect(0, 0, Screen.Width, Screen.Height);   // no monitor to ask
  mon := Screen.MonitorFromRect(AAnchorScreen, mdNearest);
  if mon <> nil then Result := mon.WorkareaRect;
end;

function TyMonitorPPI(const AAnchorScreen: TRect): Integer;
var
  mon: TMonitor;
begin
  Result := 0;
  if Application.Scaled then
  begin
    mon := Screen.MonitorFromRect(AAnchorScreen, mdNearest);
    if mon <> nil then Result := mon.PixelsPerInch;
  end;
  if Result <= 0 then Result := Screen.PixelsPerInch;
  if Result <= 0 then Result := 96;
end;

function TyPopupRect(const AAnchorScreen: TRect; AContentW, AContentH: Integer;
  const AWorkArea: TRect; ARightToLeft: Boolean): TRect;
var
  belowTop: Integer;
begin
  belowTop := AAnchorScreen.Bottom;
  if (belowTop + AContentH > AWorkArea.Bottom) and
     (AAnchorScreen.Top - AContentH >= AWorkArea.Top) then
  begin
    // Flip above: not enough room below, and there IS room above.
    Result.Top    := AAnchorScreen.Top - AContentH;
    Result.Bottom := AAnchorScreen.Top;
  end
  else
  begin
    // Drop below the anchor (default).
    Result.Top    := belowTop;
    Result.Bottom := belowTop + AContentH;
  end;
  if ARightToLeft then
  begin
    Result.Right := AAnchorScreen.Right;
    Result.Left  := AAnchorScreen.Right - AContentW;
  end
  else
  begin
    Result.Left  := AAnchorScreen.Left;
    Result.Right := AAnchorScreen.Left + AContentW;
  end;
  { on the anchor's monitor sideways too: the far edge first, so a pop-up wider than the work
    area keeps its start edge in it }
  if Result.Right > AWorkArea.Right then
    OffsetRect(Result, AWorkArea.Right - Result.Right, 0);
  if Result.Left < AWorkArea.Left then
    OffsetRect(Result, AWorkArea.Left - Result.Left, 0);
end;

// ---------------------------------------------------------------------------
// TTyDropdownPopup
// ---------------------------------------------------------------------------

constructor TTyDropdownPopup.Create;
begin
  inherited Create;
  FCornerRadiusLogical := 0;
  FClosing := False;
  FCloseUpTick := 0;
  FController := nil;
  FNoActivate := False;
  FAnchor := nil;
  FRightToLeft := False;

  FForm := TTyOpenedForm.CreateNew(nil);
  FForm.BorderStyle  := bsNone;
  FForm.ShowInTaskBar := stNever;
  FForm.FormStyle    := fsStayOnTop;
  FForm.KeyPreview   := True;
  FForm.OnDeactivate := @FormDeactivate;
  FForm.OnResize     := @FormResize;
end;

destructor TTyDropdownPopup.Destroy;
begin
  // Detach handlers before freeing the form to prevent callbacks into a
  // half-destroyed object during TForm's own destruction.
  Watch(False);
  FWatchTimer.Free;
  if FForm <> nil then
  begin
    FForm.OnDeactivate := nil;
    FForm.OnResize     := nil;
    Application.RemoveAsyncCalls(Self);
    FreeAndNil(FForm);
    FContent := nil;  // only parented here; freed by its own owner, not us
  end;
  inherited Destroy;
end;

procedure TTyDropdownPopup.SetContent(AControl: TControl);
begin
  if FContent = AControl then Exit;               // no change
  if FContent <> nil then FContent.Parent := nil; // un-host the previous content (do NOT free — caller owns it)
  FContent := AControl;
  if FContent <> nil then
  begin
    FContent.Parent := FForm;
    FContent.Align  := alClient;
  end;
end;

function TTyDropdownPopup.IsOpen: Boolean;
begin
  Result := (FForm <> nil) and FForm.Visible;
end;

procedure TTyDropdownPopup.Popup(AAnchor: TControl;
  AContentWidth, AContentHeight: Integer; ARightToLeft: Boolean);
var
  AnchorTL: TPoint;
  AnchorScreen: TRect;
  ParentForm: TCustomForm;
  PopupW, PopupH: Integer;
begin
  FAnchor := AAnchor;   // remembered so Resize can re-anchor an already-open popup
  FRightToLeft := ARightToLeft;   // and to the same EDGE
  TyHandPopupFont(FForm, FContent, AAnchor);   // #113
  // Resolve the anchor control's screen rectangle.
  AnchorTL := AAnchor.ClientToScreen(Types.Point(0, 0));
  AnchorScreen := Types.Rect(AnchorTL.X, AnchorTL.Y,
    AnchorTL.X + AAnchor.Width, AnchorTL.Y + AAnchor.Height);

  // Compute drop/flip rect.
  FRect := TyPopupRect(AnchorScreen, AContentWidth, AContentHeight,
             TyPopupWorkArea(AnchorScreen), FRightToLeft);   // #148: its monitor
  PopupW := FRect.Right - FRect.Left;
  PopupH := FRect.Bottom - FRect.Top;

  // Wire PopupParent so the popup is modal-stacked above the owner form (and
  // stays in front when focus returns to the owner).
  ParentForm := GetParentForm(AAnchor);
  if ParentForm <> nil then
  begin
    FForm.PopupParent := ParentForm;
    FForm.PopupMode   := pmExplicit;
  end;
  TTyOpenedForm(FForm).Opener := ParentForm;   // #745

  // Qt: re-type as Qt::Popup BEFORE Show (app-positioned, no top-left flash,
  // correct grab behaviour).  No-op on Win32/GTK2/Cocoa.
  TyPreparePopupNative(FForm);

  // Toggle WS_EX_NOACTIVATE per NoActivate so the (reused) form matches the current mode: set, a
  // click on the list does not activate it; cleared for ordinary activating popups. It does not
  // keep Show from activating the window: TyShowPopupNoActivate below does that (#628). Win32-only;
  // a no-op (and needs no handle) elsewhere.
  TySetPopupNoActivate(FForm, FNoActivate);

  FForm.SetBounds(FRect.Left, FRect.Top, PopupW, PopupH);
  { GTK3/Wayland: a top-level can't be placed by screen coords, so anchor the dropdown to its
    trigger control (no-op off GTK3-Wayland). Fixes every TTyPopup consumer -- combobox, calc,
    cascader, datetime picker, gallery, tree-select, value-list -- in one place. }
  TyAnchorPopupBelow(FForm, AAnchor);
  if FNoActivate then
  begin
    TyRaisePopupWindow(FForm);   // macOS: above a modal dialog it opens in (#104)
    TyShowPopupNoActivate(FForm);   // #628: Show would activate it on Win32, if only for a moment
  end
  else
  begin
    TyRaisePopupWindow(FForm);   // macOS: above a modal dialog it opens in (#104)
    FForm.Show;
  end;

  // Qt/X11 may re-place + un-mask a frameless window at MAP time; re-assert
  // NOW and again next event-loop turn.
  FForm.SetBounds(FRect.Left, FRect.Top, PopupW, PopupH);

  { GTK3/Wayland: focus the list AFTER the re-assert (the menu's Show->SetBounds->SetFocus order),
    so the popup becomes the active form and an outside click deactivates it -> FormDeactivate
    closes it, exactly like the menu. Skip in NoActivate (autocomplete) mode, where the editor
    keeps focus. No-op off GTK3-Wayland. }
  if TyIsGtk3Wayland and (not FNoActivate)
     and (FContent is TWinControl) and TWinControl(FContent).CanFocus then
    TWinControl(FContent).SetFocus;

  ApplyRegion(PopupW, PopupH);
  Application.QueueAsyncCall(@DeferredReapplyGeometry, 0);

  FHost := ParentForm;
  FAnchorPos := AnchorTL;
  FSettling := CSettleLooks;
  Watch(FNoActivate);
end;

procedure TTyDropdownPopup.Resize(AContentWidth, AContentHeight: Integer);
var
  AnchorTL: TPoint;
  AnchorScreen: TRect;
  W, H: Integer;
begin
  if (FForm = nil) or (not FForm.Visible) or (FAnchor = nil) then Exit;
  // Recompute the drop/flip rect from the same anchor (position may shift when the
  // row count changes), then reposition WITHOUT re-Show — no activation, so the
  // owner's editor keeps focus while the suggestion list refreshes.
  AnchorTL := FAnchor.ClientToScreen(Types.Point(0, 0));
  AnchorScreen := Types.Rect(AnchorTL.X, AnchorTL.Y,
    AnchorTL.X + FAnchor.Width, AnchorTL.Y + FAnchor.Height);
  FRect := TyPopupRect(AnchorScreen, AContentWidth, AContentHeight,
             TyPopupWorkArea(AnchorScreen), FRightToLeft);   // #148: its monitor
  W := FRect.Right - FRect.Left;
  H := FRect.Bottom - FRect.Top;
  FForm.SetBounds(FRect.Left, FRect.Top, W, H);
  ApplyRegion(W, H);
  FAnchorPos := AnchorTL;
  FSettling := CSettleLooks;
end;

procedure TTyDropdownPopup.Close;
var WasVisible: Boolean;
begin
  if FClosing then Exit;
  FClosing := True;
  try
    { Watched, it was open: Qt hides a popup by itself when the mouse is pressed outside. }
    WasVisible := FWatching or IsOpen;
    Watch(False);
    { A close that is still to come was for this popup, not for the next one. }
    if Application <> nil then Application.RemoveAsyncCalls(Self);
    if WasVisible then
    begin
      // Detach deactivate to prevent re-entering Close from TForm.Hide.
      FForm.OnDeactivate := nil;
      FForm.Hide;
      // GTK3/Wayland: this Hide often runs at idle (deferred close), not during the click that
      // would have released the popup's seat grab -- so the pointer stays captured by the vanished
      // surface (no hover elsewhere; the next click is swallowed and re-picks). Drop the grab now.
      TyReleasePopupGrab(FForm);
      FForm.OnDeactivate := @FormDeactivate;
    end;
    { Only stamp the reopen-race tick and notify when a genuinely-open popup closed. A Close on
      an already-hidden popup is a true no-op — this makes Close idempotent, so a pick that both
      commits and closes cannot fire OnClose twice (commit→Close, then a trailing deactivate
      →Close) or re-run cleanup on a stale state. }
    if WasVisible then
    begin
      FCloseUpTick := GetTickCount64;
      if Assigned(FOnClose) then
        FOnClose(Self);
    end;
  finally
    FClosing := False;
  end;
end;

// ---------------------------------------------------------------------------
// Private implementation
// ---------------------------------------------------------------------------

{ Reapply the popup corners on every open so they follow size, PPI and theme. }
procedure TTyDropdownPopup.ApplyRegion(AWidth, AHeight: Integer);
var
  S : TTyStyleSet;
  d : Integer;
  Rgn: HRGN;
begin
  if (FForm = nil) or (not FForm.HandleAllocated) then Exit;

  // Paint the window background with the popup's surface color so the corner
  // gaps outside the rounded region are not the default dark form Color on
  // Linux ('black corners') where a widgetset region is a no-op.
  if (FController <> nil) then
  begin
    S := FController.Model.ResolveStyle('TyListBox', '', []);
    if S.Background.Kind = tfkSolid then
      FForm.Color := TyColorToLCL(S.Background.Color);
  end;

  d := MulDiv(FCornerRadiusLogical, FForm.Font.PixelsPerInch, 96);
  if TyApplyPopupCorners(FForm, d) then Exit;
  d := d * 2;   // CreateRoundRectRgn takes a diameter
  if d <= 0 then
  begin
    // Radius 0: leave rectangular (clear any stale mask from a prior show).
    // Qt: SetWindowRgn(..,0) is a no-op; clear deep first.
    if FContent is TWinControl then
      TyClearPopupWindowMask(FForm, TWinControl(FContent))
    else
      TyClearPopupWindowMask(FForm, nil);
    SetWindowRgn(FForm.Handle, 0, True);
    Exit;
  end;

  // +1 on extents: CreateRoundRectRgn right/bottom are exclusive.
  // SetWindowRgn takes ownership of Rgn; do not delete it.
  Rgn := CreateRoundRectRgn(0, 0, AWidth + 1, AHeight + 1, d, d);
  // Qt6/X11 (QTSCROLLABLEFORMS): also mask the scroll-area viewport and the
  // alClient content control's own native widget, which the top-level mask
  // never reaches.  No-op off Qt.
  if FContent is TWinControl then
    TyMaskPopupWindow(FForm, TWinControl(FContent), Rgn)
  else
    TyMaskPopupWindow(FForm, nil, Rgn);
  SetWindowRgn(FForm.Handle, Rgn, True);
end;

{ Qt drops a window's mask on every resize (layout-driven resize after Show
  wipes the region → opaque corners).  Re-assert it on every resize event so
  the rounded corners survive.  Idempotent on Win32/GTK2. }
procedure TTyDropdownPopup.FormResize(Sender: TObject);
begin
  if (FForm <> nil) and FForm.Visible and FForm.HandleAllocated then
    ApplyRegion(FForm.Width, FForm.Height);
end;

{ Popup lost focus (user clicked away) → close. }
procedure TTyDropdownPopup.FormDeactivate(Sender: TObject);
begin
  { A NoActivate (autocomplete) popup never legitimately takes activation, so a
    deactivate here is spurious -- on a widgetset that activates it on show anyway,
    the owner re-focusing its embedded editor right after Show -- the OWNER drives
    close in that mode, not deactivate. }
  if FNoActivate then Exit;
  Close;
end;

procedure TTyDropdownPopup.Watch(AOn: Boolean);
begin
  if AOn = FWatching then Exit;
  FWatching := AOn;
  if AOn and (FWatchTimer = nil) then
  begin
    FWatchTimer := TTimer.Create(nil);
    FWatchTimer.Interval := CWatchMs;
    FWatchTimer.OnTimer := @WatchTick;
  end;
  FWatchTimer.Enabled := AOn;
  // At the end of the program these are gone before the popup.
  if (Application = nil) or (Screen = nil) then Exit;
  if AOn then
  begin
    Application.AddOnDeactivateHandler(@WentElsewhere);
    Application.AddOnUserInputHandler(@AppUserInput);
    Screen.AddHandlerActiveFormChanged(@ActiveFormChanged);
  end
  else
  begin
    Application.RemoveOnDeactivateHandler(@WentElsewhere);
    Application.RemoveOnUserInputHandler(@AppUserInput);
    Screen.RemoveHandlerActiveFormChanged(@ActiveFormChanged);
  end;
end;

function TTyDropdownPopup.AnchorMoved: Boolean;
begin
  Result := FAnchor.ClientToScreen(Types.Point(0, 0)) <> FAnchorPos;   // LCL makes no window for it
end;

function TTyDropdownPopup.AnchorGone: Boolean;
begin
  if GetParentForm(FAnchor) <> FHost then Exit(True);
  Result := (FHost <> nil) and (not FHost.HandleAllocated or not IsWindowVisible(FHost.Handle)
    or IsIconic(FHost.Handle) or not IsWindowEnabled(FHost.Handle)) or AnchorMoved;
end;

procedure TTyDropdownPopup.WentElsewhere(Sender: TObject);
begin
  Application.QueueAsyncCall(@DeferredClose, 0);
end;

procedure TTyDropdownPopup.ActiveFormChanged(Sender: TObject; Form: TCustomForm);
begin
  { Its own window has the activation for a moment where the widgetset gives it to every window
    that shows. }
  if (Form <> FForm) and (Form <> FHost) then WentElsewhere(nil);
end;

{$IF LCL_FULLVERSION >= 4990000}
procedure TTyDropdownPopup.AppUserInput(Sender: TObject; var Msg: TLMessage);
begin
  InputSeen(Sender, Msg.Msg);
end;
{$ELSE}
procedure TTyDropdownPopup.AppUserInput(Sender: TObject; Msg: Cardinal);
begin
  InputSeen(Sender, Msg);
end;
{$ENDIF}

procedure TTyDropdownPopup.InputSeen(ASender: TObject; AMsg: Cardinal);
begin
  case AMsg of
    LM_LBUTTONDOWN, LM_RBUTTONDOWN, LM_MBUTTONDOWN, LM_XBUTTONDOWN, LM_NCLBUTTONDOWN: ;
  else
    Exit;
  end;
  // A press on the frame of a window names no control.
  if (ASender is TControl) and ((GetParentForm(TControl(ASender)) = FForm)
     or (FAnchor is TWinControl) and TWinControl(FAnchor).ContainsControl(TControl(ASender))) then Exit;
  WentElsewhere(nil);
end;

procedure TTyDropdownPopup.WatchTick(Sender: TObject);
begin
  { Resize starts the looks again, so it follows an anchor that is still moving, a popover that
    slides in say, until that rests. }
  Dec(FSettling);
  if (FSettling > 0) and AnchorMoved then Resize(FForm.Width, FForm.Height);
  if not IsOpen or AnchorGone then WentElsewhere(nil);
end;

{ One event-loop turn after Show, once Qt's map-time reparent/flag churn has
  settled — re-assert bounds and region so they stick on Qt/X11. }
procedure TTyDropdownPopup.DeferredReapplyGeometry(Data: PtrInt);
begin
  if (FForm = nil) or (not FForm.Visible) then Exit;
  FForm.SetBounds(FRect.Left, FRect.Top,
    FRect.Right - FRect.Left, FRect.Bottom - FRect.Top);
  ApplyRegion(FRect.Right - FRect.Left, FRect.Bottom - FRect.Top);
  { GTK3/Wayland: LCL already put an app-level GTK grab on the popup (which routes every app click
    to it -- that is what made it feel modal). KEEP that grab and add a compositor seat grab, then
    wire a button-press handler that dismisses only when the click lands OUTSIDE the popup's widget
    tree -- exactly how LCL's own GtkMenu dismisses. HandleCompositorDismiss syncs the LCL side.
    No-op off GTK3-Wayland. }
  TyGrabPopup(FForm, @HandleCompositorDismiss);
end;

procedure TTyDropdownPopup.HandleCompositorDismiss(Sender: TObject);
begin
  if not FClosing then
    Application.QueueAsyncCall(@DeferredClose, 0);
end;

procedure TTyDropdownPopup.DeferredClose(Data: PtrInt);
begin
  Close;
end;

end.
