unit test.calcedit;
{$mode objfpc}{$H+}
interface
uses Classes, SysUtils, Forms, fpcunit, testregistry,
  tyControls.NumericEdit, tyControls.CurrencyEdit,
  tyControls.CalcEdit, tyControls.CalcCurrencyEdit, tyControls.Calculator;
type
  { Access subclasses to reach the protected RightReserve. }
  TCalcEditAccess = class(TTyCalcEdit)
  public function Reserve: Integer;
  end;
  TCalcCurrAccess = class(TTyCalcCurrencyEdit)
  public function Reserve: Integer;
  end;

  TCalcEditTest = class(TTestCase)
  published
    procedure TestCalcEditIsNumeric;
    procedure TestCalcEditReservesButton;
    procedure TestCalcCurrencyIsCurrency;
    procedure TestCalcCurrencyReservesButton;
    procedure TestOnlyAnAcceptedResultIsWrittenBack;
    procedure TestAReadOnlyEditKeepsTheCalculatorShut;
  end;

  {$IFDEF LCLWin32}
  { #796, #797: with real activation, which Windows gives the windows of a thread also where the
    desktop has no foreground to give. Both edits. }
  TCalcEditFocusTest = class(TTestCase)
  private
    FForm, FOther: TForm;
    FEdit: TTyNumericEdit;
    FNext: TTyCalcEdit;
    FRaised: string;
    FCancels: Integer;
    procedure NoteException(Sender: TObject; E: Exception);
    procedure CountCancel(Sender: TObject);
    procedure ActivateTheOther(Sender: TObject);
    procedure HideItsForm(Sender: TObject);
    procedure Pump;
    { The calculator is up, opened with a click on the button, and has the activation. }
    procedure Open(ACurrency: Boolean);
    function CalcForm: TCustomForm;
    procedure Key(AKey: Word);
    procedure Shut(const AMsg: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestEscClosesIt;
    procedure TestAResultGivesTheFocusBack;
    procedure TestTheDesktopsChoiceIsNotTheUsers;
    procedure TestTheUserStaysOnAnotherForm;
    procedure TestTheEditHasTheFocusWhenTheUserComesBack;
    procedure TestAClickOnItsOwnFormGivesTheFocusBack;
    procedure TestAnotherFieldKeepsTheFocus;
    procedure TestNothingIsRaisedWhereItsFormIsGone;
    procedure TestNothingIsRaisedWhereTheResultHidesTheForm;
    procedure TestNothingIsRaisedFromTheOverflowWindow;
  end;
  {$ENDIF}
implementation

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}
  Controls, tyControls.Button, tyControls.ToolBarEx;

var
  WidgetSetReady: Boolean = False;

procedure NeedWidgetSet;
begin
  if WidgetSetReady then Exit;
  Forms.Application.Initialize;
  WidgetSetReady := True;
end;

{ #191: the calculator writes its value into the edit when it is accepted ('=' or Enter), as
  LCL's TCalcEdit writes back on OK alone. Put away any other way it leaves the edit be: Esc
  first clears it, so writing back on every close set the field to 0. }
procedure TCalcEditTest.TestOnlyAnAcceptedResultIsWrittenBack;
var
  f: TForm;
  e: TTyCalcEdit;
  d: TTyCalcDropdown;
  c: TTyCalculator;
begin
  NeedWidgetSet;
  f := TForm.CreateNew(nil);
  try
    f.SetBounds(-4000, -4000, 300, 200);
    f.Visible := True;
    e := TTyCalcEdit.Create(f);
    e.Parent := f;
    e.SetBounds(0, 0, 160, 26);
    e.Value := 42;
    d := TTyCalcDropdown.Create(e);
    d.Toggle;
    c := d.CalculatorForTest;
    AssertNotNull('setup: the calculator is up', c);
    AssertEquals('seeded from the edit', 42, c.Value, 1e-9);
    c.Value := 99;
    d.Toggle;   // put away with no '='
    AssertFalse('setup: closed', d.IsOpen);
    AssertEquals('the edit keeps its value', 42, e.Value, 1e-9);
    d := TTyCalcDropdown.Create(e);
    d.Toggle;
    c := d.CalculatorForTest;
    c.Value := 7;
    c.PressKey('=');
    AssertEquals('''='' writes the result back', 7, e.Value, 1e-9);
  finally
    f.Free;
  end;
end;

{ #159: with ReadOnly the button opens no calculator, as LCL's TCalcEdit disables it -- for the
  currency edit too -- and a calculator already up when the edit turned read-only writes nothing
  back. }
procedure TCalcEditTest.TestAReadOnlyEditKeepsTheCalculatorShut;
var
  f: TForm;
  e: TTyCalcEdit;
  cc: TTyCalcCurrencyEdit;
  d: TTyCalcDropdown;
  c: TTyCalculator;
begin
  NeedWidgetSet;
  f := TForm.CreateNew(nil);
  try
    f.SetBounds(-4000, -4000, 300, 200);
    f.Visible := True;
    e := TTyCalcEdit.Create(f);
    e.Parent := f;
    e.SetBounds(0, 0, 160, 26);
    e.Value := 42;
    e.ReadOnly := True;
    d := TTyCalcDropdown.Create(e);
    d.Toggle;
    AssertFalse('the button opens nothing', d.IsOpen);
    cc := TTyCalcCurrencyEdit.Create(f);
    cc.Parent := f;
    cc.SetBounds(0, 40, 160, 26);
    cc.ReadOnly := True;
    d := TTyCalcDropdown.Create(cc);
    d.Toggle;
    AssertFalse('nor on the currency edit', d.IsOpen);
    e.ReadOnly := False;
    d := TTyCalcDropdown.Create(e);
    d.Toggle;
    c := d.CalculatorForTest;
    AssertNotNull('setup: the calculator is up', c);
    e.ReadOnly := True;
    c.Value := 7;
    c.PressKey('=');
    AssertEquals('a read-only edit takes no result', 42, e.Value, 1e-9);
  finally
    f.Free;
  end;
end;

function TCalcEditAccess.Reserve: Integer;
begin
  Result := RightReserve(96);
end;

function TCalcCurrAccess.Reserve: Integer;
begin
  Result := RightReserve(96);
end;

procedure TCalcEditTest.TestCalcEditIsNumeric;
var e: TTyCalcEdit;
begin
  e := TTyCalcEdit.Create(nil);
  try
    AssertTrue('is a numeric edit', e is TTyNumericEdit);
    e.Value := 42.5;
    AssertEquals('value round-trips', 42.5, e.Value, 1e-9);
  finally e.Free; end;
end;

procedure TCalcEditTest.TestCalcEditReservesButton;
var e: TCalcEditAccess;
begin
  e := TCalcEditAccess.Create(nil);
  try
    AssertTrue('reserves space for the calc button', e.Reserve > 0);
  finally e.Free; end;
end;

procedure TCalcEditTest.TestCalcCurrencyIsCurrency;
var e: TTyCalcCurrencyEdit;
begin
  e := TTyCalcCurrencyEdit.Create(nil);
  try
    AssertTrue('is a currency edit', e is TTyCurrencyEdit);
    e.Value := 1234.5;
    AssertEquals('value round-trips', 1234.5, e.Value, 1e-9);
  finally e.Free; end;
end;

procedure TCalcEditTest.TestCalcCurrencyReservesButton;
var e: TCalcCurrAccess;
begin
  e := TCalcCurrAccess.Create(nil);
  try
    AssertTrue('reserves space for the calc button', e.Reserve > 0);
  finally e.Free; end;
end;

{$IFDEF LCLWin32}
procedure TCalcEditFocusTest.SetUp;
begin
  NeedWidgetSet;
  FRaised := '';
  FCancels := 0;
  Forms.Application.OnException := @NoteException;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(-4000, -4000, 300, 200);
  FOther := TForm.CreateNew(nil);
  FOther.SetBounds(-3500, -4000, 200, 100);
  FNext := TTyCalcEdit.Create(FForm);
  FNext.Parent := FForm;
  FNext.SetBounds(0, 60, 160, 26);
end;

procedure TCalcEditFocusTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FOther);
  Forms.Application.OnException := nil;
end;

procedure TCalcEditFocusTest.NoteException(Sender: TObject; E: Exception);
begin
  FRaised := E.Message;
end;

procedure TCalcEditFocusTest.CountCancel(Sender: TObject);
begin
  Inc(FCancels);
end;

procedure TCalcEditFocusTest.Pump;
var
  t: QWord;
begin
  t := GetTickCount64 + 60;
  repeat
    try
      Forms.Application.ProcessMessages;
    except
      on E: Exception do NoteException(nil, E);
    end;
    Sleep(2);
  until GetTickCount64 > t;
end;

function TCalcEditFocusTest.CalcForm: TCustomForm;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to Screen.CustomFormCount - 1 do
    if Screen.CustomForms[i].Visible and (Screen.CustomForms[i].ControlCount = 1)
       and (Screen.CustomForms[i].Controls[0] is TTyCalculator) then
      Exit(Screen.CustomForms[i]);
end;

procedure TCalcEditFocusTest.Open(ACurrency: Boolean);
var
  p: LPARAM;
begin
  if FEdit = nil then
  begin
    if ACurrency then FEdit := TTyCalcCurrencyEdit.Create(FForm) else FEdit := TTyCalcEdit.Create(FForm);
    FEdit.Parent := FForm;
    FEdit.SetBounds(0, 0, 160, 26);
  end;
  FEdit.Value := 42;
  FOther.Show;
  FForm.Show;
  Pump;
  if FEdit.Parent = FForm then Windows.SetActiveWindow(FForm.Handle);
  Pump;
  p := MakeLParam(FEdit.Width - 6, FEdit.Height div 2);
  Windows.SendMessage(FEdit.Handle, WM_LBUTTONDOWN, MK_LBUTTON, p);
  Windows.SendMessage(FEdit.Handle, WM_LBUTTONUP, 0, p);
  Pump;
  AssertNotNull('setup: the calculator is up', CalcForm);
  AssertTrue('setup: and has the activation', Screen.ActiveCustomForm = CalcForm);
end;

procedure TCalcEditFocusTest.Key(AKey: Word);
var
  w: HWND;
begin
  w := Windows.GetFocus;
  Windows.PostMessage(w, WM_KEYDOWN, AKey, 0);
  Pump;
  if Windows.IsWindow(w) then Windows.PostMessage(w, WM_KEYUP, AKey, LPARAM($C0000000));
  Pump;
end;

procedure TCalcEditFocusTest.Shut(const AMsg: string);
begin
  AssertEquals(AMsg + ': nothing is raised', '', FRaised);
  AssertNull(AMsg + ': the calculator is closed', CalcForm);
end;

{ Breaks when Esc clears the calculator, which the C key does, and leaves it up; when it does more
  than that, with a Cancel button on the form; when the value is written back. }
procedure TCalcEditFocusTest.TestEscClosesIt;
var
  cur: Boolean;
  b: TTyButton;
begin
  b := TTyButton.Create(FForm);
  b.Parent := FForm;
  b.SetBounds(0, 100, 60, 26);
  b.Cancel := True;
  b.OnClick := @CountCancel;
  for cur in Boolean do
  begin
    FEdit.Free;
    FEdit := nil;
    Open(cur);
    TTyCalculator(CalcForm.Controls[0]).PressKey('+');
    TTyCalculator(CalcForm.Controls[0]).PressKey('1');
    Key(VK_ESCAPE);
    Shut('Esc');
    AssertEquals('the edit keeps its value', 42, FEdit.Value, 1e-9);
    AssertTrue('and has the focus', FEdit.Focused);
    AssertEquals('the form is not cancelled', 0, FCancels);
  end;
end;

procedure TCalcEditFocusTest.TestAResultGivesTheFocusBack;
begin
  Open(False);
  TTyCalculator(CalcForm.Controls[0]).PressKey('+');
  TTyCalculator(CalcForm.Controls[0]).PressKey('1');
  Key(VK_RETURN);
  Shut('Enter');
  AssertEquals('the result', 43, FEdit.Value, 1e-9);
  AssertTrue('the edit has the focus', FEdit.Focused);
end;

procedure TCalcEditFocusTest.HideItsForm(Sender: TObject);
begin
  FForm.Hide;
end;

procedure TCalcEditFocusTest.ActivateTheOther(Sender: TObject);
begin
  Windows.SetActiveWindow(FOther.Handle);
end;

{ As the calculator goes the desktop makes another window active, and that can be another form of the
  program. The user is done with the calculator and has not gone there. (Windows does so only with
  the foreground, which a test need not have.) }
procedure TCalcEditFocusTest.TestTheDesktopsChoiceIsNotTheUsers;
const
  cKey: array[0..1] of Word = (VK_ESCAPE, VK_RETURN);
var
  k: Word;
begin
  for k in cKey do
  begin
    Open(False);
    CalcForm.OnHide := @ActivateTheOther;
    Key(k);
    Shut(Format('key %d', [k]));
    AssertTrue(Format('key %d: the edit has the focus', [k]), FEdit.Focused);
    AssertTrue(Format('key %d: its form is active', [k]), Screen.ActiveCustomForm = FForm);
    FreeAndNil(FEdit);
  end;
end;

{ The user goes to another program: the calculator closes and no other form of this one is active. }
procedure TCalcEditFocusTest.TestTheEditHasTheFocusWhenTheUserComesBack;
begin
  FForm.ActiveControl := FNext;
  Open(False);
  CalcForm.Perform(CM_DEACTIVATE, 0, 0);
  Pump;
  Shut('another program');
  AssertTrue('the edit has the focus', FEdit.Focused);
end;

{ Breaks when the calculator that closes takes the user back to its edit. }
procedure TCalcEditFocusTest.TestTheUserStaysOnAnotherForm;
begin
  Open(False);
  Windows.SetActiveWindow(FOther.Handle);
  Pump;
  Shut('another form');
  AssertTrue('it stays the active form', Screen.ActiveCustomForm = FOther);
  AssertTrue('and the active window', Windows.GetActiveWindow = FOther.Handle);
end;

procedure TCalcEditFocusTest.TestAClickOnItsOwnFormGivesTheFocusBack;
begin
  FForm.ActiveControl := FNext;       // the button takes no focus: this one has it before
  Open(False);
  Windows.SetActiveWindow(FForm.Handle);
  Pump;
  Shut('its own form');
  AssertTrue('the edit has the focus', FEdit.Focused);
end;

procedure TCalcEditFocusTest.TestAnotherFieldKeepsTheFocus;
var
  p: LPARAM;
begin
  Open(False);
  p := MakeLParam(5, 5);
  Windows.SetActiveWindow(FForm.Handle);
  Windows.SendMessage(FNext.Handle, WM_LBUTTONDOWN, MK_LBUTTON, p);
  Windows.SendMessage(FNext.Handle, WM_LBUTTONUP, 0, p);
  Pump;
  Shut('another field');
  AssertTrue('the field that was clicked has the focus', FNext.Focused);
end;

{ Breaks when the focus is given back without asking the form: it raises "Can not focus". }
procedure TCalcEditFocusTest.TestNothingIsRaisedWhereItsFormIsGone;
const
  cHow: array[0..2] of string = ('hidden', 'closed', 'disabled');
var
  i: Integer;
begin
  for i := 0 to High(cHow) do
  begin
    Open(False);
    case i of
      0: FForm.Hide;
      1: FForm.Close;
      2: FForm.Enabled := False;
    end;
    Pump;
    Windows.SetActiveWindow(FOther.Handle);
    Pump;
    Shut('its form ' + cHow[i]);
    FForm.Enabled := True;
    Sleep(220);                         // right after it closed the button does not open it again
  end;
end;

{ The edit is to have the focus after a result, but its OnChange may have hidden or closed the form.
  Breaks when that is not asked. }
procedure TCalcEditFocusTest.TestNothingIsRaisedWhereTheResultHidesTheForm;
begin
  Open(False);
  FEdit.OnChange := @HideItsForm;
  TTyCalculator(CalcForm.Controls[0]).PressKey('+');
  TTyCalculator(CalcForm.Controls[0]).PressKey('1');
  Key(VK_RETURN);
  Shut('the form is hidden');
  AssertEquals('the result', 43, FEdit.Value, 1e-9);
  AssertFalse('setup: the form is hidden', FForm.Visible);
end;

{ The edit goes into a window of its own there, which closes first. }
procedure TCalcEditFocusTest.TestNothingIsRaisedFromTheOverflowWindow;
var
  bar: TTyToolBarEx;
  i, j: Integer;
  b: TTyButton;
  more: TControl;
begin
  for i := 0 to 3 do
  begin
    if FForm = nil then
    begin
      FForm := TForm.CreateNew(nil);
      FForm.SetBounds(-4000, -4000, 300, 200);
    end;
    FEdit := TTyCalcEdit.Create(FForm);
    bar := TTyToolBarEx.Create(FForm);
    bar.Parent := FForm;
    bar.Align := alTop;
    bar.Height := 34;
    for j := 1 to 3 do
    begin
      b := TTyButton.Create(FForm);
      b.Width := 100;
      b.Parent := bar;
    end;
    FEdit.Width := 120;
    FEdit.Parent := bar;
    FForm.Show;
    Pump;
    Windows.SetActiveWindow(FForm.Handle);
    AssertFalse('setup: the edit is in the overflow', FEdit.Visible);
    more := nil;
    for j := 0 to bar.ControlCount - 1 do
      if bar.Controls[j].Owner = bar then more := bar.Controls[j];
    AssertNotNull('setup: the chevron', more);
    Windows.SendMessage(TWinControl(more).Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(5, 5));
    Windows.SendMessage(TWinControl(more).Handle, WM_LBUTTONUP, 0, MakeLParam(5, 5));
    Pump;
    AssertFalse('setup: the edit is in a window', FEdit.Parent = bar);
    Open(False);
    case i of
      0: Windows.SetActiveWindow(FForm.Handle);
      1: Windows.SetActiveWindow(FOther.Handle);
    else
      { also while the user is in another program: this one takes no activation back then }
      if i = 3 then Forms.Application.IntfAppDeactivate else Forms.Application.IntfAppActivate;
      try
        FreeAndNil(FForm);
      except
        on E: Exception do NoteException(nil, E);
      end;
      Forms.Application.IntfAppActivate;
      FEdit := nil;
    end;
    Pump;
    Shut('from the overflow window, ' + IntToStr(i));
    if i < 2 then
    begin
      if i = 0 then AssertTrue('the user is on the form', Screen.ActiveCustomForm = FForm)
      else AssertTrue('the user is on the other form', Screen.ActiveCustomForm = FOther);
      FreeAndNil(FEdit);
      bar.Free;
    end;
  end;
end;
{$ENDIF}

initialization
  RegisterTest(TCalcEditTest);
  {$IFDEF LCLWin32}
  RegisterTest(TCalcEditFocusTest);
  {$ENDIF}
end.
