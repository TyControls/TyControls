unit tyControls.PopupSurface;
{$mode objfpc}{$H+}

{ TTyPopupSurface — a borderless, themed floating window used as a transient flyout by the
  ribbon: the collapsed-group popup (F3), the minimized-ribbon tab flyout (F4) and the
  KeyTip overlay (F5). Ribbon pages / groups / command buttons are WINDOWED controls, so a
  flyout that must appear ABOVE them cannot be painted on the ribbon's own canvas — it needs
  a real top-level window. This is that window.

  It can ADOPT an existing control (temporarily re-parent it into the popup so its live child
  controls keep working), and RELEASE it back to its original parent on close — the LCL-native
  way Office moves a group's content into a flyout. It closes on Escape or when it loses focus
  (a click outside). What is opened from inside it, the list of a combo box, a menu, a popover,
  takes the focus as well, and belongs to it: it stays for that (#766), as TTyPopover does.

  What it borrows is laid out at the scale of the form it comes from. The window takes that scale
  over (TakeScaleOf), so a borrowed control looks as it does on its form, also where the form is
  on a monitor of another scale than the primary one.

  Colours come from TyDefaultController's resolved StyleKey style (default 'TyRibbon'); the
  window has no OS chrome. Pure placement (TyPopupPlaceBelow) is headless-unit-tested; the
  on-screen popup + re-parenting need a real machine. }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, Graphics, LCLType,
  LCLVersion, LMessages,   // the user-input handler's signature differs by LCL version
  tyControls.Types, tyControls.Painter, tyControls.Controller, tyControls.PlatformWS;

type
  TTyPopupSurface = class(TForm)
  private
    FContent: TControl;
    FOrigParent: TWinControl;
    FOrigAlign: TAlign;
    FOrigBounds: TRect;
    FOrigVisible: Boolean;
    FStyleKey: string;
    FOnPopupClose: TNotifyEvent;
    { #766. FLent: a window opened from inside has the activation, or had it last. This one is not
      told any more, then, that the user goes elsewhere, and watches for it (Lend). FLentTo: the
      form that has the activation meanwhile; looked up before it is used, it may be gone.
      FHost, FModalLevel: the form this window came from (only compared) and the application's
      level, as it came up. }
    FLent: Boolean;
    FLentTo: TCustomForm;
    FHost: TCustomForm;
    FModalLevel: Integer;
    procedure DoDeactivate(Sender: TObject);
    { Begin and end the watching: the one place its handlers come and go. }
    procedure Lend(AValue: Boolean);
    { It goes, and not because the user went elsewhere: what is open over it goes along. }
    procedure EndLent;
    procedure ActiveFormChanged(Sender: TObject; Form: TCustomForm);
    procedure FormVisibleChanged(Sender: TObject; Form: TCustomForm);
    { LCL's type for this handler changed with Lazarus 5.0. }
    {$IF LCL_FULLVERSION >= 4990000}
    procedure AppUserInput(Sender: TObject; var Msg: TLMessage);
    {$ELSE}
    procedure AppUserInput(Sender: TObject; Msg: Cardinal);
    {$ENDIF}
    procedure InputSeen(ASender: TObject; AMsg: Cardinal);
    { A dialog is up that was not as this window came up: it was shown from inside. }
    function DialogUp: Boolean;
  protected
    { Whether a window that was opened from inside this one has the activation. }
    function OpenedIsActive: Boolean;
    { Get the activation back: what had it was opened from inside, and has closed. }
    procedure TakeActivation; virtual;
    procedure VisibleChanged; override;
    procedure Paint; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor CreateNew(AOwner: TComponent; Num: Integer = 0); reintroduce;
    { This window at the scale of AControl's form from now on, in place of the scale of the
      monitor it comes up on. AdoptContent and ReleaseContent call it. For controls that are lent
      to it by setting their Parent it is called
      - BEFORE the first one comes in: they are at that scale already, and showing the window
        would scale them once more (#667);
      - before the first one goes back, with a control that stayed on the form: a form that was
        scaled meanwhile gets them back at the scale it has now. They are scaled here, in the
        place and at the size they have in the window.
      A window that is lent nothing is scaled to its monitor with the controls on it, as every
      form is. }
    procedure TakeScaleOf(AControl: TControl);
    { Re-parent AControl into this popup (fills it, alClient), remembering its original
      parent/align/bounds/visible so ReleaseContent (called by ClosePopup) restores it. Only
      one control is adopted at a time; adopting a second releases the first. }
    procedure AdoptContent(AControl: TControl);
    { Restore a previously adopted control to its original parent/align/bounds/visibility.
      No-op when nothing was adopted. }
    procedure ReleaseContent;
    { Position at AScreenRect (screen px) and show on top. AAnchor (optional) is the control the
      popup drops from -- used ONLY on GTK3/Wayland, where a top-level cannot be placed by screen
      coords and the popup must be anchored to it (see TyGtk3MakePopup). Win/Qt/X11 ignore it. }
    procedure ShowAt(const AScreenRect: TRect; AAnchor: TControl = nil);
    { Release any adopted content and hide. Fires OnPopupClose. Idempotent. }
    procedure ClosePopup;
    { The token whose resolved style paints the popup background/border. Default 'TyRibbon'. }
    property StyleKey: string read FStyleKey write FStyleKey;
    { Fired after the popup hides (Escape / lost focus / ClosePopup). }
    property OnPopupClose: TNotifyEvent read FOnPopupClose write FOnPopupClose;
  end;

{ Pure placement (screen px): put a AW x AH popup directly BELOW AAnchor; if it would run off
  the bottom of the AScreen work area, flip it ABOVE the anchor; clamp X into AScreen. }
function TyPopupPlaceBelow(const AAnchor: TRect; AW, AH: Integer; const AScreen: TRect): TRect;

implementation

uses
  LCLIntf,
  tyControls.Popup;        // what was opened from inside (#766)

function TyPopupPlaceBelow(const AAnchor: TRect; AW, AH: Integer; const AScreen: TRect): TRect;
var
  x, y: Integer;
begin
  x := AAnchor.Left;
  y := AAnchor.Bottom;
  if y + AH > AScreen.Bottom then
  begin
    y := AAnchor.Top - AH;               // flip above
    if y < AScreen.Top then y := AScreen.Top;
  end;
  if x + AW > AScreen.Right then x := AScreen.Right - AW;
  if x < AScreen.Left then x := AScreen.Left;
  Result := Rect(x, y, x + AW, y + AH);
end;

constructor TTyPopupSurface.CreateNew(AOwner: TComponent; Num: Integer);
begin
  inherited CreateNew(AOwner, Num);
  BorderStyle := bsNone;
  TyPreparePopupWindow(Self);   // GTK3: opt into a native POPUP window (switch, default off)
  FormStyle := fsStayOnTop;
  ShowInTaskBar := stNever;
  Position := poDesigned;
  KeyPreview := True;
  FStyleKey := 'TyRibbon';
  OnDeactivate := @DoDeactivate;
  Visible := False;
end;

procedure TTyPopupSurface.DoDeactivate(Sender: TObject);
begin
  // Lost focus (a click outside) -> dismiss, like a menu/flyout. Not to what was opened from
  // inside: the user goes on in there.
  if Visible and OpenedIsActive then
    Lend(True)
  else
    ClosePopup;
end;

function TTyPopupSurface.OpenedIsActive: Boolean;
var
  f: TCustomForm;
begin
  f := Screen.ActiveCustomForm;
  Result := (f <> Self) and TyFormIsUp(f) and TyOpenedFrom(f, Self);
end;

function TTyPopupSurface.DialogUp: Boolean;
begin
  Result := Application.ModalLevel > FModalLevel;
end;

procedure TTyPopupSurface.TakeActivation;
begin
  { Not BringToFront: that does nothing for a window over a modal dialog, and asks for more than
    the activation. }
  SetActiveWindow(Handle);
end;

procedure TTyPopupSurface.Lend(AValue: Boolean);
begin
  if FLent = AValue then Exit;
  FLent := AValue;
  if AValue then
  begin
    FLentTo := Screen.ActiveCustomForm;
    Application.AddOnUserInputHandler(@AppUserInput);
    Screen.AddHandlerActiveFormChanged(@ActiveFormChanged);
    Exit;
  end;
  // At the end of the program Application is nil already as the forms go.
  if Application <> nil then Application.RemoveOnUserInputHandler(@AppUserInput);
  if Screen <> nil then Screen.RemoveHandlerActiveFormChanged(@ActiveFormChanged);
end;

procedure TTyPopupSurface.EndLent;
var
  along: Boolean;
begin
  along := FLent and OpenedIsActive;
  if along and Visible and Application.Active then TakeActivation;
  Lend(False);
  { It did not lose the activation: this window is gone already, or the user is in another
    application. A list whose window goes with this one would count as open for ever. }
  if along and OpenedIsActive then Screen.ActiveCustomForm.Perform(CM_DEACTIVATE, 0, 0);
end;

procedure TTyPopupSurface.VisibleChanged;
begin
  inherited VisibleChanged;
  if not Visible then EndLent;   // whoever hid it, or freed it
  if Screen = nil then Exit;
  if Visible then
    Screen.AddHandlerFormVisibleChanged(@FormVisibleChanged)
  else
    Screen.RemoveHandlerFormVisibleChanged(@FormVisibleChanged);
end;

{ Only while lent. }
procedure TTyPopupSurface.ActiveFormChanged(Sender: TObject; Form: TCustomForm);
var
  old: TCustomForm;
begin
  if Form = nil then Exit;
  old := FLentTo;
  FLentTo := Form;
  if Form = Self then
    Lend(False)   // what was opened has closed, or the user has come back from it
  else if OpenedIsActive or DialogUp then
    // it goes on in there
  else if TyFormIsUp(old) then
    ClosePopup;   // the user left what was opened
  { Otherwise that closed first: where the activation went was the system's choice. }
end;

{ The form this window came from is hidden, by the item picked in a menu say: it does not stay
  behind on its own. Or what had the activation closes: take it back. The system has passed it on
  already, and not always here: on Windows it goes to the window's owner, which is this one for a
  list but not for a menu. Where the widgetset does not give it back, the watching goes on.
  Not while the user leaves: with two of these open the inner one closes before this one has heard
  of the form he went to (FLentTo is the one before, still), and ActiveFormChanged closes this. }
procedure TTyPopupSurface.FormVisibleChanged(Sender: TObject; Form: TCustomForm);
begin
  if Form.Visible or (csDestroying in ComponentState) then Exit;
  if Form = FHost then
    ClosePopup
  else if FLent and (TyOpenerOf(Form) = Self) and not (OpenedIsActive or DialogUp)
    and Application.Active
    and ((Screen.ActiveCustomForm = nil) or (Screen.ActiveCustomForm = FLentTo)) then
    TakeActivation;
end;

{$IF LCL_FULLVERSION >= 4990000}
procedure TTyPopupSurface.AppUserInput(Sender: TObject; var Msg: TLMessage);
begin
  InputSeen(Sender, Msg.Msg);
end;
{$ELSE}
procedure TTyPopupSurface.AppUserInput(Sender: TObject; Msg: Cardinal);
begin
  InputSeen(Sender, Msg);
end;
{$ENDIF}

{ A press on another form, or a key in it. For where the activation did not come back: the form may
  have it already, and nothing else tells then that the user went there. Only while lent. }
procedure TTyPopupSurface.InputSeen(ASender: TObject; AMsg: Cardinal);
begin
  case AMsg of
    LM_LBUTTONDOWN, LM_RBUTTONDOWN, LM_MBUTTONDOWN, LM_XBUTTONDOWN, LM_NCLBUTTONDOWN: ;
    LM_KEYDOWN, LM_SYSKEYDOWN, CN_KEYDOWN, CN_SYSKEYDOWN:
      if OpenedIsActive then Exit;   // for that one, by way of the form maybe
    else
      Exit;
  end;
  if not (ASender is TControl) or DialogUp
     or TyOpenedFrom(GetParentForm(TControl(ASender)), Self) then Exit;
  Lend(False);   // the user went there: the activation is not to be taken back
  ClosePopup;
end;

{ #380: hold a window's layout while a control comes or goes. Each step (parent, align,
  bounds, visibility) is a change to it, and a window on screen lays itself out again after
  every one -- the window jumping, or the control showing for a moment where it is not yet
  placed. Held, it lays out once, when it is released. Not on a parent being destroyed:
  nothing there is laid out again. TTyPopover holds its content's form the same way. }
function HoldLayout(AParent: TWinControl): Boolean;
begin
  Result := (AParent <> nil) and not (csDestroying in AParent.ComponentState);
  if Result then AParent.DisableAlign;
end;

{ The scale the controls on AControl's form are at, 0 when it is on none. The form's font has it: a
  form with Scaled off can have another PixelsPerInch, that it was designed at or last scaled to.
  0 as well in an application that is not scaled: the LCL scales nothing there, this window as
  little as the form. }
function FormScale(AControl: TControl): Integer;
var
  f: TCustomForm;
begin
  Result := 0;
  if (AControl = nil) or not Application.Scaled then Exit;
  f := GetParentForm(AControl);
  if f <> nil then Result := f.Font.PixelsPerInch;
end;

procedure TTyPopupSurface.TakeScaleOf(AControl: TControl);
var
  ppi: Integer;
begin
  ppi := FormScale(AControl);
  if ppi <= 0 then Exit;
  if Scaled then
  begin
    { Neither Show nor a message of the system scales it to its monitor any more. This brings the
      font, and only that, to the primary monitor's scale; it goes back to the window's. }
    Scaled := False;
    Font.PixelsPerInch := PixelsPerInch;
  end;
  if ppi <> PixelsPerInch then
    AutoAdjustLayout(lapAutoAdjustForDPI, PixelsPerInch, ppi, Width, Width);
end;

procedure TTyPopupSurface.AdoptContent(AControl: TControl);
var
  held: Boolean;
begin
  if AControl = nil then Exit;
  if FContent <> nil then ReleaseContent;
  TakeScaleOf(AControl);
  FContent := AControl;
  FOrigParent := AControl.Parent;
  FOrigAlign := AControl.Align;
  FOrigBounds := AControl.BoundsRect;
  FOrigVisible := AControl.Visible;
  { #381: both ends watched while the control is borrowed, so one freed meanwhile is let go of
    (Notification) instead of being handed the control, or handed back. }
  AControl.FreeNotification(Self);
  if FOrigParent <> nil then FOrigParent.FreeNotification(Self);
  { #380: taken in and made to fill this popup in one layout pass of its own. The parent it
    leaves sees one change, the leaving (Parent goes first), so it lays out once as it is. }
  held := HoldLayout(Self);
  try
    AControl.Parent := Self;
    AControl.Align := alClient;
    AControl.Visible := True;
  finally
    if held then EnableAlign;
  end;
end;

procedure TTyPopupSurface.ReleaseContent;
var
  c: TControl;
  home: TWinControl;
  held: Boolean;
  was: Integer;
begin
  if FContent = nil then Exit;
  c := FContent;
  was := PixelsPerInch;
  if (FormScale(FOrigParent) > 0) and (FormScale(FOrigParent) <> was) then
  begin
    { The form was scaled meanwhile: so is the control, before it goes back. At the size it had
      there, so that what it holds at its right and bottom is where it was: the LCL scales what
      it finds, and Lazarus 5.0 counts that from the size the parent had at first. }
    c.Align := alNone;
    c.SetBounds(0, 0, FOrigBounds.Right - FOrigBounds.Left, FOrigBounds.Bottom - FOrigBounds.Top);
    TakeScaleOf(FOrigParent);
  end;
  FContent := nil;                 // clear first (SetParent can re-enter via alignment)
  { #381: nil if the parent was freed meanwhile -- the control is then left unparented. The
    watches are not taken off: this is a form, and a form keeps free-notification links of its
    own to controls on it (ActiveControl, DefaultControl...) that RemoveFreeNotification would
    cut too. One left over is harmless: Notification acts only on what is borrowed now. }
  home := FOrigParent;
  FOrigParent := nil;
  held := HoldLayout(home);
  try
    { #380: hidden FIRST, and its own visibility given back LAST. Moved back while it still
      showed, it appeared on its parent at this popup's coordinates for a moment, even when
      the parent had it hidden, and the parent laid itself out after every step. }
    c.Visible := False;
    c.Align := alNone;
    c.Parent := home;
    c.SetBounds(MulDiv(FOrigBounds.Left, PixelsPerInch, was),
      MulDiv(FOrigBounds.Top, PixelsPerInch, was),
      MulDiv(FOrigBounds.Right - FOrigBounds.Left, PixelsPerInch, was),
      MulDiv(FOrigBounds.Bottom - FOrigBounds.Top, PixelsPerInch, was));
    c.Align := FOrigAlign;
    c.Visible := FOrigVisible;
  finally
    if held then home.EnableAlign;
  end;
end;

procedure TTyPopupSurface.ShowAt(const AScreenRect: TRect; AAnchor: TControl = nil);
var
  S: TTyStyleSet;
begin
  // Set the form's Color to the resolved surface bg BEFORE showing. Windowed children with a
  // transparent/ghost fill erase to their parent's Color (TyResolveParentBg's last resort); without
  // this the popup keeps the OS default clBtnFace — which is DARK on a dark-mode OS — so flat/ghost
  // child buttons would render on a dark plate even under a light theme.
  S := TyDefaultController.Model.ResolveStyle(FStyleKey, '', []);
  if (tpBackground in S.Present) and (S.Background.Kind = tfkSolid) then
    Color := TyColorToLCL(S.Background.Color);
  SetBounds(AScreenRect.Left, AScreenRect.Top,
    AScreenRect.Right - AScreenRect.Left, AScreenRect.Bottom - AScreenRect.Top);
  // Qt6: re-type as a Qt::Popup BEFORE Show so it maps app-positioned (no WM centering / top-left
  // flash) and grabs the mouse like a menu -- the same call the themed menus + Popup make. No-op
  // off Qt. Without it a plain top-level TTyPopupSurface is centred by the WM: the ribbon flyout
  // and the toolbar/coolbar overflow flyout both hit this on Qt6.
  TyPreparePopupNative(Self);
  // GTK3/Wayland: a top-level can't be placed by screen coords, so anchor the popup to the
  // control it drops from (no-op off GTK3, and off GTK3-Wayland; harmless when AAnchor is nil).
  TyAnchorPopupBelow(Self, AAnchor);
  FHost := TyOpenerOf(Self);
  FModalLevel := Application.ModalLevel;
  TyRaisePopupWindow(Self);   // macOS: above a modal dialog it opens in (#104)
  Show;
  BringToFront;
end;

procedure TTyPopupSurface.ClosePopup;
begin
  EndLent;
  ReleaseContent;
  if Visible then Hide;
  if Assigned(FOnPopupClose) then FOnPopupClose(Self);
end;

procedure TTyPopupSurface.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if Operation <> opRemove then Exit;
  { #381: an end of the borrowing freed while the control is borrowed. The control itself:
    there is nothing left to hand back. Its parent: the control is left unparented when it goes
    back -- what LCL leaves of a freed control's children (it never frees them; their owner
    does). }
  if AComponent = FContent then FContent := nil;
  if AComponent = FOrigParent then FOrigParent := nil;
end;

procedure TTyPopupSurface.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  { #766: what is open over it goes first. A list that leaves the focus here gets the key next. }
  if (Key = VK_ESCAPE) and not TyHasOpened(Self, False) then
  begin
    Key := 0;
    ClosePopup;
  end;
end;

procedure TTyPopupSurface.Paint;
var
  P: TTyPainter;
  S: TTyStyleSet;
  W, H: Integer;
begin
  S := TyDefaultController.Model.ResolveStyle(FStyleKey, '', []);
  W := ClientWidth;
  H := ClientHeight;
  P := TTyPainter.Create;
  try
    P.BeginPaint(Canvas, Rect(0, 0, W, H), Font.PixelsPerInch);
    if tpBackground in S.Present then
      P.FillBackground(Rect(0, 0, W, H), S.Background, S.BorderRadius, True);
    // A visible edge even when the theme's ribbon surface has no border of its own.
    if (tpBorderColor in S.Present) and (S.BorderWidth > 0) then
      P.StrokeBorder(Rect(0, 0, W, H), S.BorderRadius, S.BorderWidth, S.BorderColor)
    else
      P.StrokeBorder(Rect(0, 0, W, H), S.BorderRadius, 1, S.TextColor);
    P.EndPaint;
  finally
    P.Free;
  end;
end;

end.
