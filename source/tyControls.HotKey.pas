unit tyControls.HotKey;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Controls, LCLType, LCLProc, LCLStrConsts,
  tyControls.Edit;

type
  { The modifiers a hot key carries: VCL's THKModifier, with Meta (LCL's scMeta, the Command
    key on macOS) where VCL has hkExt. }
  TTyHotKeyModifier = (hkShift, hkCtrl, hkAlt, hkMeta);
  TTyHotKeyModifiers = set of TTyHotKeyModifier;
  { A combination of Shift, Ctrl and Alt a hot key may not use on its own: VCL's THKInvalidKey.
    hcNone = no modifier at all. Meta is not part of the rule (Meta+key, Shift+Meta+key are
    judged by their Shift / Ctrl / Alt), though Meta alone is not "no modifier". }
  TTyHotKeyInvalidKey = (hcNone, hcShift, hcCtrl, hcAlt, hcShiftCtrl, hcShiftAlt, hcCtrlAlt,
    hcShiftCtrlAlt);
  TTyHotKeyInvalidKeys = set of TTyHotKeyInvalidKey;

  { #436. A field the user sets a keyboard shortcut in by pressing it -- VCL's THotKey. HotKey
    is the shortcut (a TShortCut, as an action's ShortCut), shown as LCL's ShortCutToText gives
    it, in the running language; "None" while it is 0.

    A key pressed with a combination of Shift / Ctrl / Alt that InvalidKeys lists gets
    Modifiers instead of the ones held (VCL's rule: by default a bare key or Shift+key becomes
    Alt+key). While only modifiers are held the field shows them ("Ctrl+"); letting go puts the
    shortcut back. Every key is taken, the form's own shortcuts too, as in VCL:
    - Tab and Shift+Tab move the focus on;
    - Enter and Esc with no modifier are offered on first, in VCL's order: to the parents
      (LCL's ChildKey: a TTyDBCtrlGrid leaves edit mode on Enter, any container may take them),
      then to the form when it has an enabled, visible default control (Enter) or cancel
      control (Esc) -- the checks LCL's TApplication.DoReturnKey and DoEscapeKey make; only
      when nobody takes them are they recorded as the bare key;
    - Space and Delete are recorded as the key with only the modifiers held, without the
      InvalidKeys rule (VCL's THotKey.KeyDown);
    - Backspace with no modifier clears the hot key: the one difference from VCL, which records
      "BkSp", and the only way to clear it from the keyboard;
    - the input method's process key (VK_PROCESSKEY) is ignored.
    ReadOnly takes nothing: the keys go on to the form.

    It looks like an edit ('TyEdit', no keys of its own) and is one underneath: the text can be
    selected and copied, never typed. OnChange fires when HotKey changes -- the user's key or
    code -- not for the modifiers shown on the way. }
  TTyCustomHotKey = class(TTyCustomEdit)
  private
    FHotKey: TShortCut;
    FInvalidKeys: TTyHotKeyInvalidKeys;
    FModifiers: TTyHotKeyModifiers;
    FPartial: Boolean;   // showing the modifiers held, no key yet
    FOnChange: TNotifyEvent;
    procedure SetHotKey(AValue: TShortCut);
    procedure SetUserHotKey(AValue: TShortCut);
    procedure ShowHotKey;
    procedure ShowModifiers(AShift: TShiftState);
    { Would the form act on a bare Enter (its default control) or Esc (its cancel control)? }
    function FormTakesKey(AKey: Word): Boolean;
  protected
    { The user never types here: the text is the shortcut's. }
    function UserInputLocked: Boolean; override;
    { #614: nor composes: with an input method on, a letter would start a composition and
      never arrive as a key. }
    function WantsInputMethod: Boolean; override;
    { The key: see the class comment. The application's OnKeyDown runs first; zeroing Key there
      keeps it out. }
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    { A bare Enter or Esc no parent took (ChildKey) and the form will not use: recorded. }
    procedure KeyDownAfterInterface(var Key: Word; Shift: TShiftState); override;
    { A modifier let go: the ones still held, or the shortcut again. }
    procedure KeyUp(var Key: Word; Shift: TShiftState); override;
    procedure UTF8KeyPress(var UTF8Key: TUTF8Char); override;
    procedure DoExit; override;
    procedure Loaded; override;
    { The shortcut AKey pressed with AShift sets: AShift's Shift / Ctrl / Alt replaced by
      Modifiers when InvalidKeys lists them. Virtual: a descendant may refuse a key (answer 0)
      or apply rules of its own. }
    function ApplyRules(AKey: Word; AShift: TShiftState): TShortCut; virtual;
    { HotKey changed: fires OnChange (not while the form is read or torn down). }
    procedure HotKeyChanged; virtual;
    property HotKey: TShortCut read FHotKey write SetHotKey default 0;
    property InvalidKeys: TTyHotKeyInvalidKeys read FInvalidKeys write FInvalidKeys
      default [hcNone, hcShift];
    property Modifiers: TTyHotKeyModifiers read FModifiers write FModifiers default [hkAlt];
    { The hot key's change -- not the edit's OnChange, which the text shown on the way would
      fire. }
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    { No selection band on the shortcut when the focus comes by Tab. }
    property AutoSelect default False;
  public
    constructor Create(AOwner: TComponent); override;
    { What the field shows for AShortCut: LCL's localized ShortCutToText, '' for 0. }
    class function ShortCutText(AShortCut: TShortCut): string;
  end;

  { TTyHotKey publishes TTyCustomHotKey's properties; everything lives in TTyCustomHotKey. }
  TTyHotKey = class(TTyCustomHotKey)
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
    property OnEnter;
    property OnExit;
    property StyleClass;
    property StyleOverride;
    property Controller;
    property ReadOnly;
    property Alignment;
    property Align;
    property Anchors;
    property HotKey;
    property InvalidKeys;
    property Modifiers;
    property OnChange;
  end;

implementation

uses
  Forms, tyControls.StrConsts;

const
  cModifierKeys = [VK_SHIFT, VK_CONTROL, VK_MENU, VK_LSHIFT, VK_RSHIFT, VK_LCONTROL, VK_RCONTROL,
    VK_LMENU, VK_RMENU, VK_LWIN, VK_RWIN];
  cWinProcessKey = $E5;

constructor TTyCustomHotKey.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHotKey := 0;
  FInvalidKeys := [hcNone, hcShift];
  FModifiers := [hkAlt];
  AutoSelect := False;
  TextHint := rsTyHotKeyNone;   // what an empty field shows, dimmed: no shortcut
  ShowHotKey;
end;

class function TTyCustomHotKey.ShortCutText(AShortCut: TShortCut): string;
begin
  if AShortCut and $FF = 0 then Exit('');
  Result := ShortCutToText(AShortCut);
end;

function TTyCustomHotKey.WantsInputMethod: Boolean;
begin
  Result := False;
end;

function TTyCustomHotKey.UserInputLocked: Boolean;
begin
  Result := True;
end;

procedure TTyCustomHotKey.ShowHotKey;
begin
  FPartial := False;
  if csLoading in ComponentState then Exit;
  TextHint := rsTyHotKeyNone;   // the running language's, every time it shows
  SetTextInternal(ShortCutText(FHotKey), True);
end;

procedure TTyCustomHotKey.ShowModifiers(AShift: TShiftState);
var
  s: string;
begin
  if AShift * [ssShift, ssCtrl, ssAlt, ssMeta] = [] then
  begin
    ShowHotKey;
    Exit;
  end;
  { ShortCutToText's order and words: LCL's own, translated with LCL. }
  s := '';
  if ssShift in AShift then s := s + SmkcShift;
  if ssCtrl in AShift then s := s + SmkcCtrl;
  if ssMeta in AShift then s := s + SmkcMeta;
  if ssAlt in AShift then s := s + SmkcAlt;
  FPartial := True;
  SetTextInternal(s, True);
end;

procedure TTyCustomHotKey.SetHotKey(AValue: TShortCut);
begin
  if FHotKey = AValue then Exit;
  FHotKey := AValue;
  ShowHotKey;
  HotKeyChanged;
end;

procedure TTyCustomHotKey.SetUserHotKey(AValue: TShortCut);
begin
  if FHotKey = AValue then
    ShowHotKey   // the modifiers shown on the way give way to it again
  else
    SetHotKey(AValue);
end;

procedure TTyCustomHotKey.HotKeyChanged;
begin
  if ComponentState * [csLoading, csDestroying] <> [] then Exit;
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TTyCustomHotKey.Loaded;
begin
  inherited Loaded;
  ShowHotKey;
end;

function TTyCustomHotKey.ApplyRules(AKey: Word; AShift: TShiftState): TShortCut;
var
  combo: TTyHotKeyInvalidKey;
  m: TShiftState;
begin
  m := AShift * [ssShift, ssCtrl, ssAlt, ssMeta];
  if ssShift in m then
  begin
    if ssCtrl in m then
    begin
      if ssAlt in m then combo := hcShiftCtrlAlt else combo := hcShiftCtrl;
    end
    else if ssAlt in m then combo := hcShiftAlt
    else combo := hcShift;
  end
  else if ssCtrl in m then
  begin
    if ssAlt in m then combo := hcCtrlAlt else combo := hcCtrl;
  end
  else if ssAlt in m then combo := hcAlt
  else combo := hcNone;
  { Meta takes no part in the rule, but a key held with Meta alone is no bare key. }
  if (combo in FInvalidKeys) and not ((combo = hcNone) and (ssMeta in m)) then
  begin
    m := m * [ssMeta];
    if hkShift in FModifiers then Include(m, ssShift);
    if hkCtrl in FModifiers then Include(m, ssCtrl);
    if hkAlt in FModifiers then Include(m, ssAlt);
    if hkMeta in FModifiers then Include(m, ssMeta);
  end;
  Result := AKey and $FF;
  if ssShift in m then Result := Result or scShift;
  if ssCtrl in m then Result := Result or scCtrl;
  if ssAlt in m then Result := Result or scAlt;
  if ssMeta in m then Result := Result or scMeta;
end;

{ AKey with the modifiers in AShift as they are held: no InvalidKeys rule. }
function HeldShortCut(AKey: Word; AShift: TShiftState): TShortCut;
begin
  Result := AKey and $FF;
  if ssShift in AShift then Result := Result or scShift;
  if ssCtrl in AShift then Result := Result or scCtrl;
  if ssAlt in AShift then Result := Result or scAlt;
  if ssMeta in AShift then Result := Result or scMeta;
end;

procedure TTyCustomHotKey.KeyDown(var Key: Word; Shift: TShiftState);
var
  mods: TShiftState;
begin
  if not IsEnabled then Exit;
  { Not the edit's handling -- Ctrl+C there copies, here it is a shortcut -- but the
    application's OnKeyDown, as every control raises it. }
  if Assigned(OnKeyDown) then OnKeyDown(Self, Key, Shift);
  if (Key = 0) or ReadOnly then Exit;
  mods := Shift * [ssShift, ssCtrl, ssAlt, ssMeta];
  if (Key = VK_TAB) and (mods - [ssShift] = []) then Exit;   // the focus moves on, as in VCL
  { #536: Enter and Esc on their own are offered on first, as VCL sends CM_CHILDKEY and asks the
    dialog manager before THotKey records them: LCL asks the parents (ChildKey) after KeyDown,
    so they go on from here and are recorded in KeyDownAfterInterface if nobody took them. }
  if ((Key = VK_RETURN) or (Key = VK_ESCAPE)) and (mods = []) then Exit;
  { #536: an input method at work, not a key the user pressed: Windows' VK_PROCESSKEY ($E5, as the
    terminal sees it) or LCL's. }
  if (Key = cWinProcessKey) or (Key = VK_PROCESSKEY) then Exit;
  if Key in cModifierKeys then
  begin
    ShowModifiers(mods);
    Key := 0;
    Exit;
  end;
  if (Key = VK_BACK) and (mods = []) then
    SetUserHotKey(0)   // the keyboard's way to clear it (VCL records "BkSp")
  else if (Key = VK_SPACE) or (Key = VK_DELETE) then
    SetUserHotKey(HeldShortCut(Key, mods))   // #536: as VCL, the modifiers held and no rule
  else
    SetUserHotKey(ApplyRules(Key, mods));
  Key := 0;   // the form's shortcuts do not see it: it is being set, not used
end;

procedure TTyCustomHotKey.KeyDownAfterInterface(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDownAfterInterface(Key, Shift);
  { Here the parents had the key (DoRemainingKeyDown asks ChildKey first) and passed on it. The
    form's default / cancel control acts on the key's release (TApplication.ControlKeyUp), so
    it is asked now and keeps the key when it would act. }
  if ((Key = VK_RETURN) or (Key = VK_ESCAPE)) and
    (Shift * [ssShift, ssCtrl, ssAlt, ssMeta] = []) and IsEnabled and not ReadOnly and
    not FormTakesKey(Key) then
  begin
    SetUserHotKey(Key);
    Key := 0;
  end;
end;

function TTyCustomHotKey.FormTakesKey(AKey: Word): Boolean;
var
  form: TCustomForm;
  c: TControl;
begin
  Result := False;
  form := GetParentForm(Self);
  if form = nil then Exit;
  if AKey = VK_RETURN then
  begin
    if not (anoReturnForDefaultControl in Application.Navigation) then Exit;
    c := form.ActiveDefaultControl;
    if c = nil then c := form.DefaultControl;
    Result := (c <> nil) and ((c.Parent = nil) or c.Parent.CanFocus) and c.Enabled and c.Visible;
  end
  else
  begin
    if not (anoEscapeForCancelControl in Application.Navigation) then Exit;
    c := form.CancelControl;
    Result := (c <> nil) and c.Enabled and c.Visible;
  end;
end;

procedure TTyCustomHotKey.KeyUp(var Key: Word; Shift: TShiftState);
var
  rest: TShiftState;
begin
  if FPartial and (Key in cModifierKeys) then
  begin
    rest := Shift * [ssShift, ssCtrl, ssAlt, ssMeta];
    case Key of
      VK_SHIFT, VK_LSHIFT, VK_RSHIFT: Exclude(rest, ssShift);
      VK_CONTROL, VK_LCONTROL, VK_RCONTROL: Exclude(rest, ssCtrl);
      VK_MENU, VK_LMENU, VK_RMENU: Exclude(rest, ssAlt);
      VK_LWIN, VK_RWIN: Exclude(rest, ssMeta);
    end;
    ShowModifiers(rest);
  end;
  inherited KeyUp(Key, Shift);
end;

procedure TTyCustomHotKey.UTF8KeyPress(var UTF8Key: TUTF8Char);
begin
  UTF8Key := '';   // the key went to KeyDown; nothing is typed
end;

procedure TTyCustomHotKey.DoExit;
begin
  if FPartial then ShowHotKey;
  inherited DoExit;
end;

end.
