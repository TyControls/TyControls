unit test.hotkey;
{$mode objfpc}{$H+}

{ #436: TTyHotKey, VCL's THotKey -- a field the user sets a shortcut in by pressing it. }

interface

uses
  Classes, SysUtils, TypInfo, LCLType, LCLProc, LCLStrConsts, LMessages, Controls, Forms, StdCtrls, ExtCtrls, fpcunit, testregistry,
  tyControls.Edit, tyControls.HotKey, tyControls.Panel, tyControls.StrConsts, tyControls.PlatformWS;

type
  THotKeyTest = class(TTestCase)
  private
    FChanges: Integer;
    procedure CountChange(Sender: TObject);
    procedure VetoKey(Sender: TObject; var Key: Word; Shift: TShiftState);
  protected
    procedure SetUp; override;
  published
    procedure TestDefaultsAreTheConstructorValues;
    procedure TestAShortcutIsTakenAsPressed;
    procedure TestAnInvalidCombinationGetsTheModifiers;
    procedure TestTabMovesOnAsInVcl;
    procedure TestBackspaceClears;
    { #536 }
    procedure TestEnterAndEscGoToTheForm;
    procedure TestEnterAndEscInAPlainPanelAreRecorded;
    procedure TestAParentThatTakesEnterOrEscGetsItFirst;
    procedure TestSpaceAndDeleteAreKeysAsInVcl;
    procedure TestAnInputMethodKeyIsIgnored;
    { #614: the box records keys, so it takes no input method: with one on, a letter would
      start a composition and never arrive as a key. Where the platform can say (Win32), the
      box's window is off the input method from the moment it exists, and stays off when the
      window is made again; an edit beside it keeps its own. }
    procedure TestTheBoxIsOffTheInputMethod;
    procedure TestModifiersShowWhileHeld;
    procedure TestNothingIsTyped;
    procedure TestReadOnlyAndAVetoTakeNothing;
    procedure TestHotKeyStreams;
  end;

implementation

type
  THkX = class(TTyHotKey)
  public
    function Press(AKey: Word; AShift: TShiftState = []): Word;
    function Release(AKey: Word; AShift: TShiftState = []): Word;
    procedure TypeChar(const C: TUTF8Char);
    function TypeKey: string;
    function ReadClipboardText: string; override;
    { The key as the widgetset delivers it: CN_KEYDOWN, then LM_KEYDOWN while it still stands --
      the parents' ChildKey and LCL's key handling in their places, not KeyDown alone. }
    procedure Deliver(AKey: Word);
    { The window destroyed and made again, as a style change that needs a new one does. }
    procedure Remake;
  end;

  { A container of the user's that takes a bare Enter and Esc from its children. }
  TKeyTaker = class(TPanel)
  public
    Taken: Integer;
    function ChildKey(var Message: TLMKey): Boolean; override;
  end;

  THolder = class(TComponent)
  public
    procedure GetChildren(Proc: TGetChildProc; Root: TComponent); override;
  end;

function THkX.Press(AKey: Word; AShift: TShiftState): Word;
begin
  Result := AKey;
  KeyDown(Result, AShift);
end;

function THkX.Release(AKey: Word; AShift: TShiftState): Word;
begin
  Result := AKey;
  KeyUp(Result, AShift);
end;

procedure THkX.TypeChar(const C: TUTF8Char);
var
  k: TUTF8Char;
begin
  k := C;
  UTF8KeyPress(k);
end;

function THkX.TypeKey: string;
begin
  Result := GetStyleTypeKey;
end;

function THkX.ReadClipboardText: string;
begin
  Result := 'pasted';   // never the real clipboard
end;

procedure THkX.Remake;
begin
  RecreateWnd(Self);
  HandleNeeded;
end;

procedure THkX.Deliver(AKey: Word);
begin
  if Perform(CN_KEYDOWN, AKey, 0) = 0 then
    Perform(LM_KEYDOWN, AKey, 0);
end;

function TKeyTaker.ChildKey(var Message: TLMKey): Boolean;
begin
  if (Message.CharCode = VK_RETURN) or (Message.CharCode = VK_ESCAPE) then
  begin
    Inc(Taken);
    Message.CharCode := VK_UNKNOWN;
    Exit(True);
  end;
  Result := inherited ChildKey(Message);
end;

procedure THolder.GetChildren(Proc: TGetChildProc; Root: TComponent);
var
  i: Integer;
begin
  for i := 0 to ComponentCount - 1 do Proc(Components[i]);
end;

{ THotKeyTest }

procedure THotKeyTest.SetUp;
begin
  FChanges := 0;
end;

procedure THotKeyTest.CountChange(Sender: TObject);
begin
  Inc(FChanges);
end;

procedure THotKeyTest.VetoKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  Key := 0;
end;

procedure THotKeyTest.TestDefaultsAreTheConstructorValues;
var
  h: THkX;
  pi: PPropInfo;
begin
  h := THkX.Create(nil);
  try
    pi := GetPropInfo(h, 'HotKey');
    AssertNotNull('HotKey is published', pi);
    AssertEquals('HotKey: declared default', pi^.Default, GetOrdProp(h, pi));
    AssertEquals('no shortcut', 0, h.HotKey);
    pi := GetPropInfo(h, 'InvalidKeys');
    AssertEquals('InvalidKeys: declared default', pi^.Default, GetOrdProp(h, pi));
    AssertTrue('InvalidKeys: VCL''s', h.InvalidKeys = [hcNone, hcShift]);
    pi := GetPropInfo(h, 'Modifiers');
    AssertEquals('Modifiers: declared default', pi^.Default, GetOrdProp(h, pi));
    AssertTrue('Modifiers: VCL''s', h.Modifiers = [hkAlt]);
    AssertNotNull('OnChange is published', GetPropInfo(h, 'OnChange'));
    AssertNull('Text is not: the shortcut is the value', GetPropInfo(h, 'Text'));
    AssertEquals('nothing set: the field is empty', '', h.Text);
    AssertEquals('and shows "None"', rsTyHotKeyNone, h.TextHint);
    AssertTrue('a tab stop', h.TabStop);
    AssertEquals('it looks like an edit', 'TyEdit', h.TypeKey);
  finally
    h.Free;
  end;
end;

procedure THotKeyTest.TestAShortcutIsTakenAsPressed;
var
  h: THkX;
begin
  h := THkX.Create(nil);
  try
    h.OnChange := @CountChange;
    AssertEquals('the key is taken: the form''s shortcuts do not see it', 0,
      h.Press(VK_S, [ssCtrl]));
    AssertEquals('Ctrl+S', scCtrl or VK_S, h.HotKey);
    AssertEquals('shown as LCL writes it, in the running language', ShortCutToText(scCtrl or VK_S),
      h.Text);
    AssertEquals('OnChange once', 1, FChanges);
    h.Press(VK_S, [ssCtrl]);
    AssertEquals('the same again is no change', 1, FChanges);
    h.Press(VK_F5, [ssCtrl, ssShift]);
    AssertEquals('Shift+Ctrl+F5', scShift or scCtrl or VK_F5, h.HotKey);
    h.Press(VK_Q, [ssMeta]);
    AssertEquals('Meta+Q (Meta is not in the rule)', scMeta or VK_Q, h.HotKey);
    h.HotKey := scAlt or VK_X;
    AssertEquals('from code: shown', ShortCutToText(scAlt or VK_X), h.Text);
    AssertEquals('and OnChange', 4, FChanges);
  finally
    h.Free;
  end;
end;

procedure THotKeyTest.TestAnInvalidCombinationGetsTheModifiers;
var
  h: THkX;
begin
  h := THkX.Create(nil);
  try
    h.Press(VK_A);
    AssertEquals('a bare key is invalid: it gets Modifiers (Alt)', scAlt or VK_A, h.HotKey);
    h.Press(VK_A, [ssShift]);
    AssertEquals('Shift alone too: Alt instead', scAlt or VK_A, h.HotKey);
    h.Press(VK_A, [ssCtrl, ssAlt]);
    AssertEquals('Ctrl+Alt is valid: kept', scCtrl or scAlt or VK_A, h.HotKey);
    h.Modifiers := [hkCtrl, hkShift];
    h.Press(VK_B);
    AssertEquals('other Modifiers', scShift or scCtrl or VK_B, h.HotKey);
    h.InvalidKeys := [];
    h.Press(VK_B);
    AssertEquals('nothing invalid: the bare key', VK_B, h.HotKey);
    h.InvalidKeys := [hcCtrlAlt];
    h.Modifiers := [hkCtrl];
    h.Press(VK_C, [ssCtrl, ssAlt]);
    AssertEquals('Ctrl+Alt listed: Ctrl instead', scCtrl or VK_C, h.HotKey);
    h.Press(VK_C, [ssCtrl, ssAlt, ssShift]);
    AssertEquals('Shift+Ctrl+Alt is not listed: kept', scShift or scCtrl or scAlt or VK_C, h.HotKey);
  finally
    h.Free;
  end;
end;

procedure THotKeyTest.TestTabMovesOnAsInVcl;
var
  h: THkX;
begin
  h := THkX.Create(nil);
  try
    h.HotKey := scCtrl or VK_S;
    AssertEquals('Tab is left to the form', VK_TAB, h.Press(VK_TAB));
    AssertEquals('Shift+Tab too', VK_TAB, h.Press(VK_TAB, [ssShift]));
    AssertEquals('the hot key stays', scCtrl or VK_S, h.HotKey);
    AssertEquals('Ctrl+Tab is a shortcut', 0, h.Press(VK_TAB, [ssCtrl]));
    AssertEquals('taken', scCtrl or VK_TAB, h.HotKey);
  finally
    h.Free;
  end;
end;

procedure THotKeyTest.TestBackspaceClears;
var
  h: THkX;
begin
  h := THkX.Create(nil);
  try
    h.HotKey := scCtrl or VK_S;
    h.OnChange := @CountChange;
    AssertEquals('Backspace is taken', 0, h.Press(VK_BACK));
    AssertEquals('and clears', 0, h.HotKey);
    AssertEquals('the field shows "None" again', '', h.Text);
    AssertEquals('OnChange', 1, FChanges);
    h.Press(VK_BACK, [ssCtrl]);
    AssertEquals('with a modifier it is a key', scCtrl or VK_BACK, h.HotKey);
    h.Press(VK_DELETE, [ssCtrl]);
    AssertEquals('Ctrl+Delete too', scCtrl or VK_DELETE, h.HotKey);
  finally
    h.Free;
  end;
end;

procedure THotKeyTest.TestEnterAndEscGoToTheForm;
var
  f: TForm;
  pnl: TPanel;
  h: THkX;
  ok, cancel: TButton;
begin
  f := TForm.CreateNew(nil);
  try
    h := THkX.Create(f);
    h.Parent := f;
    { The buttons on a panel: LCL asks the default control's parent CanFocus, and a panel on a
      form that is not shown can; the form itself cannot. }
    pnl := TPanel.Create(f);
    pnl.Parent := f;
    ok := TButton.Create(f);
    ok.Parent := pnl;
    cancel := TButton.Create(f);
    cancel.Parent := pnl;
    h.HotKey := scCtrl or VK_S;
    h.OnChange := @CountChange;
    { No default or cancel control: VCL records the bare key. }
    h.Deliver(VK_RETURN);
    AssertEquals('no default button: Enter is recorded as the bare key, no Alt rule', VK_RETURN,
      h.HotKey);
    h.Deliver(VK_ESCAPE);
    AssertEquals('no cancel button: Esc is recorded as the bare key', VK_ESCAPE, h.HotKey);
    AssertEquals('OnChange each time', 2, FChanges);
    { With them: the form's. }
    ok.Default := True;
    cancel.Cancel := True;
    AssertTrue('setup: the default control', f.DefaultControl = ok);
    AssertTrue('setup: the cancel control', f.CancelControl = cancel);
    h.HotKey := scCtrl or VK_S;
    FChanges := 0;
    AssertEquals('a default button: Enter is left to the form', VK_RETURN, h.Press(VK_RETURN));
    AssertEquals('a cancel button: Esc is left to the form', VK_ESCAPE, h.Press(VK_ESCAPE));
    h.Deliver(VK_RETURN);
    h.Deliver(VK_ESCAPE);
    AssertEquals('the hot key stays', scCtrl or VK_S, h.HotKey);
    AssertEquals('no OnChange', 0, FChanges);
    AssertEquals('the control does not ask for Enter itself', 0,
      h.Perform(CM_WANTSPECIALKEY, VK_RETURN, 0));
    AssertEquals('nor all keys from the dialog manager', 0,
      h.Perform(LM_GETDLGCODE, VK_RETURN, 0) and DLGC_WANTALLKEYS);
    AssertEquals('Ctrl+Enter is a shortcut even so', 0, h.Press(VK_RETURN, [ssCtrl]));
    AssertEquals('taken', scCtrl or VK_RETURN, h.HotKey);
    AssertEquals('Ctrl+Esc likewise', 0, h.Press(VK_ESCAPE, [ssCtrl]));
    AssertEquals('taken', scCtrl or VK_ESCAPE, h.HotKey);
    { A disabled or hidden one does not act: the key is recorded. }
    ok.Enabled := False;
    h.Deliver(VK_RETURN);
    AssertEquals('a disabled default button: Enter is recorded', VK_RETURN, h.HotKey);
    cancel.Visible := False;
    h.Deliver(VK_ESCAPE);
    AssertEquals('a hidden cancel button: Esc is recorded', VK_ESCAPE, h.HotKey);
    ok.Enabled := True;
    pnl.Enabled := False;
    h.Deliver(VK_RETURN);
    AssertEquals('a default button whose parent cannot take the focus: recorded', VK_RETURN,
      h.HotKey);
  finally
    f.Free;
  end;
end;

{ A container that does nothing with the keys: they come back and are recorded. }
procedure THotKeyTest.TestEnterAndEscInAPlainPanelAreRecorded;
var
  f: TForm;
  p: TTyPanel;
  h: THkX;
begin
  f := TForm.CreateNew(nil);
  try
    p := TTyPanel.Create(f);
    p.Parent := f;
    h := THkX.Create(f);
    h.Parent := p;
    h.HotKey := scCtrl or VK_S;
    h.OnChange := @CountChange;
    h.Deliver(VK_RETURN);
    AssertEquals('Enter recorded', VK_RETURN, h.HotKey);
    h.Deliver(VK_ESCAPE);
    AssertEquals('Esc recorded', VK_ESCAPE, h.HotKey);
    AssertEquals('OnChange each time', 2, FChanges);
  finally
    f.Free;
  end;
end;

{ VCL offers a key to the parents (CM_CHILDKEY) before THotKey records it; LCL's ChildKey is that
  offer. Mutation: recording the bare Enter / Esc in KeyDown, before DoRemainingKeyDown asks the
  parents, leaves Taken at 0 and records the key. }
procedure THotKeyTest.TestAParentThatTakesEnterOrEscGetsItFirst;
var
  f: TForm;
  outer: TKeyTaker;
  inner: TPanel;
  h: THkX;
begin
  f := TForm.CreateNew(nil);
  try
    outer := TKeyTaker.Create(f);
    outer.Parent := f;
    inner := TPanel.Create(f);   // not the direct parent: the whole chain is asked
    inner.Parent := outer;
    h := THkX.Create(f);
    h.Parent := inner;
    h.HotKey := scCtrl or VK_S;
    h.OnChange := @CountChange;
    h.Deliver(VK_RETURN);
    AssertEquals('the parent took Enter', 1, outer.Taken);
    h.Deliver(VK_ESCAPE);
    AssertEquals('and Esc', 2, outer.Taken);
    AssertEquals('the hot key recorded neither', scCtrl or VK_S, h.HotKey);
    AssertEquals('no OnChange', 0, FChanges);
    h.Deliver(VK_F5);
    AssertEquals('other keys are not offered first: recorded with the rule', scAlt or VK_F5,
      h.HotKey);
    AssertEquals('not offered to the parent', 2, outer.Taken);
  finally
    f.Free;
  end;
end;

procedure THotKeyTest.TestSpaceAndDeleteAreKeysAsInVcl;
var
  h: THkX;
begin
  h := THkX.Create(nil);
  try
    h.HotKey := scCtrl or VK_S;
    h.OnChange := @CountChange;
    AssertEquals('Space is taken', 0, h.Press(VK_SPACE));
    AssertEquals('as the bare key: no Alt rule', VK_SPACE, h.HotKey);
    AssertEquals('Delete is taken', 0, h.Press(VK_DELETE));
    AssertEquals('as the bare key', VK_DELETE, h.HotKey);
    AssertEquals('OnChange each time', 2, FChanges);
    h.Press(VK_SPACE, [ssShift]);
    AssertEquals('Shift+Space: only the held modifiers, no rule', scShift or VK_SPACE, h.HotKey);
    h.Press(VK_DELETE, [ssCtrl]);
    AssertEquals('Ctrl+Delete', scCtrl or VK_DELETE, h.HotKey);
    AssertEquals('Backspace still clears (the one difference from VCL)', 0, h.Press(VK_BACK));
    AssertEquals('cleared', 0, h.HotKey);
  finally
    h.Free;
  end;
end;

procedure THotKeyTest.TestTheBoxIsOffTheInputMethod;
var
  form: TForm;
  h: THkX;
  e: TTyEdit;
begin
  if not TyImeSwitchable then
  begin
    Ignore('this platform cannot say whether a control has an input method');
    Exit;
  end;
  form := TForm.CreateNew(nil);
  try
    e := TTyEdit.Create(form);
    e.Parent := form;
    h := THkX.Create(form);
    h.Parent := form;
    e.HandleNeeded;
    h.HandleNeeded;
    { A window nothing of ours has touched says whether the session has an input method. }
    if not TyImeEnabled(form) then
    begin
      Ignore('no input method in this session: nothing to take the box off');
      Exit;
    end;
    AssertTrue('an edit keeps its input method', TyImeEnabled(e));
    AssertFalse('the hot key box takes none', TyImeEnabled(h));
    h.Remake;
    AssertTrue('setup: its window was made again', h.HandleAllocated);
    AssertFalse('nor after its window was made again', TyImeEnabled(h));
  finally
    form.Free;
  end;
end;

procedure THotKeyTest.TestAnInputMethodKeyIsIgnored;
var
  h: THkX;
begin
  h := THkX.Create(nil);
  try
    h.HotKey := scCtrl or VK_S;
    h.OnChange := @CountChange;
    h.Press($E5);   // Windows' VK_PROCESSKEY, what an input method sends
    h.Press(VK_PROCESSKEY);   // LCL's
    AssertEquals('the input method''s key sets nothing', scCtrl or VK_S, h.HotKey);
    AssertEquals('shown as before', ShortCutToText(scCtrl or VK_S), h.Text);
    AssertEquals('no OnChange', 0, FChanges);
  finally
    h.Free;
  end;
end;

procedure THotKeyTest.TestModifiersShowWhileHeld;
var
  h: THkX;
begin
  h := THkX.Create(nil);
  try
    h.HotKey := scAlt or VK_X;
    h.OnChange := @CountChange;
    AssertEquals('a modifier alone is taken', 0, h.Press(VK_CONTROL, [ssCtrl]));
    AssertEquals('and shown', SmkcCtrl, h.Text);
    h.Press(VK_SHIFT, [ssCtrl, ssShift]);
    AssertEquals('both, in LCL''s order', SmkcShift + SmkcCtrl, h.Text);
    AssertEquals('the hot key is not changed by them', scAlt or VK_X, h.HotKey);
    AssertEquals('nor is OnChange fired', 0, FChanges);
    h.Release(VK_SHIFT, [ssCtrl, ssShift]);
    AssertEquals('Shift let go: Ctrl still held', SmkcCtrl, h.Text);
    h.Release(VK_CONTROL, [ssCtrl]);
    AssertEquals('all let go: the shortcut again', ShortCutToText(scAlt or VK_X), h.Text);
    h.Press(VK_CONTROL, [ssCtrl]);
    h.Press(VK_K, [ssCtrl]);
    AssertEquals('then a key: the shortcut', ShortCutToText(scCtrl or VK_K), h.Text);
    h.Release(VK_CONTROL, [ssCtrl]);
    AssertEquals('letting go after it keeps it', ShortCutToText(scCtrl or VK_K), h.Text);
  finally
    h.Free;
  end;
end;

procedure THotKeyTest.TestNothingIsTyped;
var
  h: THkX;
begin
  h := THkX.Create(nil);
  try
    h.HotKey := scCtrl or VK_S;
    h.TypeChar('a');
    AssertEquals('a character goes nowhere', ShortCutToText(scCtrl or VK_S), h.Text);
    h.SelectAll;
    h.PasteFromClipboard;
    AssertEquals('nor does a paste', ShortCutToText(scCtrl or VK_S), h.Text);
    AssertEquals('the value is untouched', scCtrl or VK_S, h.HotKey);
  finally
    h.Free;
  end;
end;

procedure THotKeyTest.TestReadOnlyAndAVetoTakeNothing;
var
  h: THkX;
begin
  h := THkX.Create(nil);
  try
    h.ReadOnly := True;
    AssertEquals('read-only: the key goes on to the form', VK_S, h.Press(VK_S, [ssCtrl]));
    AssertEquals('and sets nothing', 0, h.HotKey);
    h.ReadOnly := False;
    h.OnKeyDown := @VetoKey;
    h.Press(VK_S, [ssCtrl]);
    AssertEquals('an OnKeyDown that zeroes the key keeps it', 0, h.HotKey);
  finally
    h.Free;
  end;
end;

procedure THotKeyTest.TestHotKeyStreams;
var
  src, dst: THolder;
  h, r: TTyHotKey;
  ms: TMemoryStream;
  txt: TStringStream;
begin
  src := THolder.Create(nil);
  dst := THolder.Create(nil);
  ms := TMemoryStream.Create;
  txt := TStringStream.Create('');
  try
    src.Name := 'H';
    dst.Name := 'H';
    h := TTyHotKey.Create(src);
    h.Name := 'K';
    h.HotKey := scCtrl or scShift or VK_N;
    h.InvalidKeys := [hcNone];
    h.Modifiers := [hkCtrl];
    ms.WriteComponent(src);
    ms.Position := 0;
    ObjectBinaryToText(ms, txt);
    AssertEquals('no Text is written: ' + txt.DataString, 0, Pos('Text', txt.DataString));
    ms.Position := 0;
    ms.ReadComponent(dst);
    r := dst.FindComponent('K') as TTyHotKey;
    AssertEquals('HotKey read', scCtrl or scShift or VK_N, r.HotKey);
    AssertTrue('InvalidKeys read', r.InvalidKeys = [hcNone]);
    AssertTrue('Modifiers read', r.Modifiers = [hkCtrl]);
    AssertEquals('and shown once read', ShortCutToText(scCtrl or scShift or VK_N), r.Text);
  finally
    txt.Free;
    ms.Free;
    dst.Free;
    src.Free;
  end;
end;

initialization
  RegisterClass(TTyHotKey);
  RegisterTest(THotKeyTest);

end.
