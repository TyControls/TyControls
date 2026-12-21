unit test.combobox.suggest628;
{$mode objfpc}{$H+}

{ #628: the suggestion list an editable combo box (csDropDown) opens while the user types never
  takes the activation, and a press on it leaves the focus in the field.

  The keys go through the real field (the embedded TTyEdit's KeyDown / UTF8KeyPress / KeyUp), the
  order a widgetset delivers them in, and the presses through the list's window, so what is pinned
  is what a user's keystroke or click does -- not a seam that writes the text. }

interface

uses
  Classes, SysUtils, Types, Forms, Controls, LCLType, fpcunit, testregistry,
  tyControls.Edit, tyControls.ListBox, tyControls.ComboBox;

type
  { What holds on every widgetset: the list's tab stop, which is plain LCL state. }
  TComboSuggestTabStop628Test = class(TTestCase)
  private
    FForm: TForm;
    FListTabStopAtCloseUp: Boolean;
    procedure NoteListTabStop(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheSuggestionListIsNoTabStopWhileItShows;
  end;

implementation

{$IFDEF LCLWin32}
uses
  Windows, LMessages, tyControls.PlatformWS, tyControls.Popover, tyControls.ScrollBar;
{$ENDIF}

type
  TEditCrack = class(TTyEdit);
  TComboCrack = class(TTyComboBox);

var
  WidgetSetReady: Boolean = False;

function FieldOf(C: TTyComboBox): TTyEdit;
var i: Integer;
begin
  Result := nil;
  for i := 0 to C.ControlCount - 1 do
    if C.Controls[i] is TTyEdit then Exit(TTyEdit(C.Controls[i]));
end;

{ A character as a widgetset delivers it: the key going down, the character, the key coming up. }
procedure TypeInto(C: TTyComboBox; const AChar: TUTF8Char);
var
  k: Word;
  u: TUTF8Char;
begin
  k := VK_A;   // the key does not matter to the field: the character does
  TEditCrack(FieldOf(C)).KeyDown(k, []);
  u := AChar;
  TEditCrack(FieldOf(C)).UTF8KeyPress(u);
  k := VK_A;
  TEditCrack(FieldOf(C)).KeyUp(k, []);
end;

procedure TComboSuggestTabStop628Test.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(-4000, -4000, 300, 200);
  FForm.Visible := True;
end;

procedure TComboSuggestTabStop628Test.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TComboSuggestTabStop628Test.NoteListTabStop(Sender: TObject);
begin
  FListTabStopAtCloseUp := (Sender as TTyComboBox).PopupList.TabStop;
end;

{ #628: while the list serves the suggestion popup it is no tab stop, so a press on it leaves the
  focus in the field; this is plain LCL state and holds on every widgetset. It is one again when
  that popup has closed, already for an OnCloseUp handler (which may open the arrow's list).
  Red when the suggestion list stays a tab stop, or when what it was is given back late or never. }
procedure TComboSuggestTabStop628Test.TestTheSuggestionListIsNoTabStopWhileItShows;
var
  c: TTyComboBox;
  lst: TTyListBox;
begin
  c := TTyComboBox.Create(FForm);
  c.Parent := FForm;
  c.SetBounds(0, 0, 160, 26);
  c.Style := csDropDown;
  c.Items.Add('Banana');
  c.Items.Add('Apple');
  c.Items.Add('Apricot');
  { Typing happens in a focused field. The suggestion list puts the focus back into the field
    when it opens, and a field that did not have it yet takes it as a keyboard focus -- AutoSelect
    selects its text, which is not what a keystroke does. }
  if FieldOf(c).CanFocus then FieldOf(c).SetFocus;
  c.DroppedDown := True;
  lst := c.PopupList;
  AssertTrue('setup: the arrow''s list is a tab stop', lst.TabStop);
  c.CloseUp;
  TypeInto(c, 'a');
  AssertTrue('setup: the suggestion list is open', c.DroppedDown);
  AssertFalse('the suggestion list is no tab stop', lst.TabStop);
  TypeInto(c, 'p');
  AssertTrue('setup: it is still open', c.DroppedDown);
  AssertFalse('nor after the next character', lst.TabStop);
  FListTabStopAtCloseUp := False;
  c.OnCloseUp := @NoteListTabStop;
  c.CloseUp;
  AssertTrue('given back before OnCloseUp runs', FListTabStopAtCloseUp);
  AssertTrue('closed, it is a tab stop again', lst.TabStop);
  c.OnCloseUp := nil;
  c.DroppedDown := True;
  AssertTrue('setup: the arrow''s list is open', c.DroppedDown);
  AssertTrue('the arrow''s list after a suggestion list is a tab stop', lst.TabStop);
  c.CloseUp;
end;

{$IFDEF LCLWin32}
type
  { #628: the suggestion list an editable combo opens while the user types never takes the
    activation, not even for a moment. Its window used to be shown with the LCL's Show, which
    activated it; the field took the focus back right after, but the form the combo is on had
    been deactivated and activated again meanwhile, the field had lost the focus in the middle of
    the typing, and a popover the combo sat in took the deactivation for a click away and closed.
    These count it all: the owner form's OnDeactivate / OnActivate, every WM_ACTIVATE that
    reaches the owner's window, every WM_KILLFOCUS that reaches the field. Real windows and the
    thread's activation: keep it off the parallel runs. }
  TComboSuggestActivation628Test = class(TTestCase)
  private
    FForm: TForm;
    FCombos: TList;
    FDeactivations, FActivations: Integer;
    FOwner: TControl;
    FOwnerProc: TWndMethod;
    FOwnerInactive, FOwnerActive: Integer;
    FField: TControl;
    FFieldProc: TWndMethod;
    FKillFocus: Integer;
    FDialog: TForm;
    FDialogCombo: TTyComboBox;
    FModalFailure: string;
    FLog: string;
    procedure LogChange(Sender: TObject);
    procedure LogSelect(Sender: TObject);
    procedure LogCloseUp(Sender: TObject);
    procedure LogEnter(Sender: TObject);
    procedure LogExit(Sender: TObject);
    procedure FormDeactivate(Sender: TObject);
    procedure FormActivate(Sender: TObject);
    procedure OwnerProc(var AMessage: TLMessage);
    procedure FieldProc(var AMessage: TLMessage);
    procedure Watch(AOwner: TCustomForm; C: TTyComboBox);
    procedure Unwatch;
    function NewCombo(AParent: TWinControl): TTyComboBox;
    procedure TakeActive(AOwner: TCustomForm; C: TTyComboBox);
    procedure AssertPassive(const AMsg: string; AOwner: TCustomForm; C: TTyComboBox);
    procedure InModal(Data: PtrInt);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTypingOpensTheFilteredListWithoutDeactivatingTheForm;
    procedure TestTheListComesUpWhereAndAsShowPutIt;
    procedure TestTheSameWindowServesBothModes;
    procedure TestAClickOnARowKeepsTheFocusInTheField;
    procedure TestAPressReleasedOutsideKeepsTheFocusInTheField;
    procedure TestTheScrollBarAndTheWheelKeepTheFocusInTheField;
    procedure TestAClickInAPopoverKeepsThePopoverOpen;
    procedure TestTheArrowsListIsATabStopAgain;
    procedure TestTheArrowsListAfterTheSimpleStyleTakesTheFocus;
    procedure TestAComboInAPopoverKeepsThePopoverOpen;
    procedure TestOverAStayOnTopForm;
    procedure TestInAModalDialog;
  end;

var
  { One form for the whole suite, as TPassiveActivation615Test has it. }
  Suggest628Form: TForm = nil;

function PopupOf(C: TTyComboBox): TCustomForm;
begin
  Result := GetParentForm(C.PopupList);
end;

{ A few turns of the message loop: the application window hands the focus on one turn after it
  was shown, and the LCL focuses a form's control as it comes up. }
procedure Settle;
var i: Integer;
begin
  for i := 1 to 4 do
  begin
    Forms.Application.ProcessMessages;
    Sleep(15);
  end;
  Forms.Application.ProcessMessages;
end;

function Above(AUpper, ALower: HWND): Boolean;
var h: HWND;
begin
  h := Windows.GetWindow(ALower, GW_HWNDPREV);
  while h <> 0 do
  begin
    if h = AUpper then Exit(True);
    h := Windows.GetWindow(h, GW_HWNDPREV);
  end;
  Result := False;
end;

{ A press and a release as the widgetset delivers them: through the window, so the LCL's own
  callback runs on the way to the control. }
procedure ClickAt(AWin: TWinControl; X, Y: Integer);
begin
  Windows.SendMessage(AWin.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(X, Y));
  Windows.SendMessage(AWin.Handle, WM_LBUTTONUP, 0, MakeLParam(X, Y));
end;

function RowCenter(C: TTyComboBox; ARow: Integer): TPoint;
var r: TRect;
begin
  r := C.PopupList.ItemRect(ARow);
  Result := Types.Point((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
end;

function ScrollBarOf(AList: TWinControl): TTyScrollBar;
var i: Integer;
begin
  Result := nil;
  for i := 0 to AList.ControlCount - 1 do
    if (AList.Controls[i] is TTyScrollBar) and AList.Controls[i].Visible then
      Exit(TTyScrollBar(AList.Controls[i]));
end;

procedure TComboSuggestActivation628Test.LogChange(Sender: TObject);
begin
  FLog := FLog + 'change ';
end;

procedure TComboSuggestActivation628Test.LogSelect(Sender: TObject);
begin
  FLog := FLog + 'select ';
end;

procedure TComboSuggestActivation628Test.LogCloseUp(Sender: TObject);
begin
  FLog := FLog + 'closeup ';
end;

procedure TComboSuggestActivation628Test.LogEnter(Sender: TObject);
begin
  FLog := FLog + 'enter ';
end;

procedure TComboSuggestActivation628Test.LogExit(Sender: TObject);
begin
  FLog := FLog + 'exit ';
end;

procedure TComboSuggestActivation628Test.FormDeactivate(Sender: TObject);
begin
  Inc(FDeactivations);
end;

procedure TComboSuggestActivation628Test.FormActivate(Sender: TObject);
begin
  Inc(FActivations);
end;

{ The other window of a WM_ACTIVATE -- the one activated, or the one deactivated -- is one of this
  process's. Another process taking the foreground (a test run alongside) passes one of its own, or
  none, and is no doing of the list's. }
function OfThisProcess(AWnd: HWND): Boolean;
var pid: DWORD;
begin
  Result := False;
  if AWnd = 0 then Exit;
  pid := 0;
  Windows.GetWindowThreadProcessId(AWnd, @pid);
  Result := pid = Windows.GetCurrentProcessId;
end;

procedure TComboSuggestActivation628Test.OwnerProc(var AMessage: TLMessage);
begin
  if (AMessage.Msg = LM_ACTIVATE) and OfThisProcess(TLMActivate(AMessage).ActiveWindow) then
    if TLMActivate(AMessage).Active = WA_INACTIVE then Inc(FOwnerInactive)
    else Inc(FOwnerActive);
  FOwnerProc(AMessage);
end;

procedure TComboSuggestActivation628Test.FieldProc(var AMessage: TLMessage);
begin
  if AMessage.Msg = LM_KILLFOCUS then Inc(FKillFocus);
  FFieldProc(AMessage);
end;

procedure TComboSuggestActivation628Test.Watch(AOwner: TCustomForm; C: TTyComboBox);
begin
  Unwatch;
  FOwner := AOwner;
  FOwnerProc := AOwner.WindowProc;
  AOwner.WindowProc := @OwnerProc;
  FField := FieldOf(C);
  FFieldProc := FField.WindowProc;
  FField.WindowProc := @FieldProc;
end;

procedure TComboSuggestActivation628Test.Unwatch;
begin
  if FOwner <> nil then FOwner.WindowProc := FOwnerProc;
  if FField <> nil then FField.WindowProc := FFieldProc;
  FOwner := nil;
  FField := nil;
end;

{ An editable combo: on this line it always opens the list filtered to what was typed. }
function TComboSuggestActivation628Test.NewCombo(AParent: TWinControl): TTyComboBox;
begin
  Result := TTyComboBox.Create(nil);
  FCombos.Add(Result);
  Result.Parent := AParent;
  Result.SetBounds(10, 10, 160, 26);
  Result.Style := csDropDown;
  Result.Items.Add('Banana');
  Result.Items.Add('Apple');
  Result.Items.Add('Apricot');
  Result.OnChange := @LogChange;
  Result.OnSelect := @LogSelect;
  Result.OnCloseUp := @LogCloseUp;
  Result.OnEnter := @LogEnter;
  Result.OnExit := @LogExit;
end;

procedure TComboSuggestActivation628Test.TakeActive(AOwner: TCustomForm; C: TTyComboBox);
begin
  Watch(AOwner, C);
  Windows.SetForegroundWindow(AOwner.Handle);   // where the desktop gives it; not needed below
  Windows.SetActiveWindow(AOwner.Handle);
  Settle;
  if FieldOf(C).CanFocus then FieldOf(C).SetFocus;
  Settle;
  { The thread's active window, not the foreground: a disconnected remote session has no
    foreground to give, and a window is activated and deactivated there all the same. One that
    is not active cannot be deactivated, and every test would pass with the bug in it. }
  AssertTrue('precondition: the owner is the active window', Windows.GetActiveWindow = AOwner.Handle);
  AssertSame('precondition: and the active form', AOwner, Screen.ActiveCustomForm);
  AssertTrue('precondition: the field has the focus', Windows.GetFocus = FieldOf(C).Handle);
  FDeactivations := 0;
  FActivations := 0;
  FOwnerInactive := 0;
  FOwnerActive := 0;
  FKillFocus := 0;
  FLog := '';
end;

procedure TComboSuggestActivation628Test.AssertPassive(const AMsg: string; AOwner: TCustomForm;
  C: TTyComboBox);
var pop: TCustomForm;
begin
  pop := PopupOf(C);
  AssertTrue(AMsg + ': the list is open', C.DroppedDown and (pop <> nil) and pop.Visible
    and Windows.IsWindowVisible(pop.Handle));
  AssertEquals(AMsg + ': OnDeactivate', 0, FDeactivations);
  AssertEquals(AMsg + ': OnActivate', 0, FActivations);
  AssertEquals(AMsg + ': WM_ACTIVATE(WA_INACTIVE) to the owner', 0, FOwnerInactive);
  AssertEquals(AMsg + ': WM_ACTIVATE to the owner', 0, FOwnerActive);
  AssertEquals(AMsg + ': WM_KILLFOCUS to the field', 0, FKillFocus);
  AssertTrue(AMsg + ': the owner is still the active window', Windows.GetActiveWindow = AOwner.Handle);
  AssertSame(AMsg + ': and the active form', AOwner, Screen.ActiveCustomForm);
  AssertTrue(AMsg + ': the field has the focus', Windows.GetFocus = FieldOf(C).Handle);
  AssertTrue(AMsg + ': the list is above the owner', Above(pop.Handle, AOwner.Handle));
end;

procedure TComboSuggestActivation628Test.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  if Suggest628Form = nil then
  begin
    Suggest628Form := TForm.CreateNew(nil);
    Suggest628Form.SetBounds(-4000, -4000, 400, 300);
    Suggest628Form.Show;
    Settle;
  end;
  FForm := Suggest628Form;
  FForm.OnDeactivate := @FormDeactivate;
  FForm.OnActivate := @FormActivate;
  FCombos := TList.Create;
end;

procedure TComboSuggestActivation628Test.TearDown;
var i: Integer;
begin
  Unwatch;
  FForm.OnDeactivate := nil;
  FForm.OnActivate := nil;
  for i := FCombos.Count - 1 downto 0 do
    TObject(FCombos[i]).Free;
  FreeAndNil(FCombos);
  Settle;
end;

procedure TComboSuggestActivation628Test.TestTypingOpensTheFilteredListWithoutDeactivatingTheForm;
var c: TTyComboBox;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  TypeInto(c, 'A');
  Settle;
  AssertPassive('the first character', FForm, c);
  AssertEquals('the list is the filtered one', 2, c.PopupList.Items.Count);

  TypeInto(c, 'p');   // the list is up: resized in place
  Settle;
  AssertPassive('the next character', FForm, c);

  c.CloseUp;
  Settle;
  AssertFalse('setup: closed', c.DroppedDown or Windows.IsWindowVisible(PopupOf(c).Handle));
  TypeInto(c, 'r');   // the same window, shown again
  Settle;
  AssertPassive('opened again', FForm, c);
  AssertEquals('filtered by what was typed', 1, c.PopupList.Items.Count);
  AssertEquals('and the field holds it', 'Apr', c.Text);
end;

procedure TComboSuggestActivation628Test.TestTheListComesUpWhereAndAsShowPutIt;
var
  c: TTyComboBox;
  pop: TCustomForm;
  anchor: TPoint;
  r: Windows.RECT;
  rgn: HRGN;
  kind, ppi: Integer;
  wasScaled: Boolean;
  cover: TForm;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  TypeInto(c, 'A');
  Settle;
  pop := PopupOf(c);
  AssertPassive('setup', FForm, c);
  anchor := c.ClientToScreen(Types.Point(0, c.Height));
  AssertEquals('it drops from the field''s bottom edge', anchor.Y, pop.Top);
  AssertEquals('as wide as the field', c.Width, pop.Width);
  Windows.GetWindowRect(pop.Handle, r);
  AssertTrue('the window is where the form says',
    (r.Left = pop.Left) and (r.Top = pop.Top) and (r.Right - r.Left = pop.Width)
    and (r.Bottom - r.Top = pop.Height));
  AssertTrue('setup: the theme rounds the list', TComboCrack(c).ActiveController.Model.ResolveStyle(
    'TyListBox', '', []).BorderRadius > 0);
  rgn := Windows.CreateRectRgn(0, 0, 0, 0);
  try
    kind := Windows.GetWindowRgn(pop.Handle, rgn);
  finally
    Windows.DeleteObject(rgn);
  end;
  AssertTrue('its corners are rounded', (kind = SIMPLEREGION) or (kind = COMPLEXREGION));

  { Show raised it to the front; so does the passive show: over a stay-on-top window that came
    up since it was last open. }
  c.CloseUp;
  Settle;
  cover := TForm.CreateNew(nil);
  try
    cover.BorderStyle := bsNone;
    cover.FormStyle := fsStayOnTop;
    cover.SetBounds(pop.Left, pop.Top, 100, 60);
    TyShowPassive(cover, True);
    Settle;
    AssertTrue('setup: the cover is above where the list was', Above(cover.Handle, pop.Handle));
    c.Text := '';
    TypeInto(c, 'A');
    Settle;
    AssertPassive('over another stay-on-top window', FForm, c);
    AssertTrue('the list comes to the front', Above(pop.Handle, cover.Handle));
    AssertSame('in the LCL''s order too', pop, Screen.CustomFormsZOrdered[0]);
  finally
    cover.Free;
  end;

  { Show scales a form made for another DPI to its monitor's; the passive show does that too. }
  c.CloseUp;
  Settle;
  wasScaled := Forms.Application.Scaled;
  Forms.Application.Scaled := True;
  try
    ppi := pop.Monitor.PixelsPerInch;
    AssertTrue('setup: the monitor has a DPI', ppi > 0);
    pop.PixelsPerInch := 2 * ppi;
    c.Text := '';
    TypeInto(c, 'A');
    Settle;
    AssertPassive('a list made for another DPI', FForm, c);
    AssertEquals('scaled to its monitor, as Show scales it', ppi, pop.PixelsPerInch);
    AssertEquals('still where it drops', anchor.Y, pop.Top);
    AssertEquals('still as wide as the field', c.Width, pop.Width);
  finally
    Forms.Application.Scaled := wasScaled;
  end;
end;

procedure TComboSuggestActivation628Test.TestTheSameWindowServesBothModes;
var c: TTyComboBox; pop: TCustomForm;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  c.DropDown;   // the arrow's list: it takes the activation, as it always did
  Settle;
  pop := PopupOf(c);
  AssertTrue('the arrow''s list is open', c.DroppedDown and Windows.IsWindowVisible(pop.Handle));
  AssertTrue('and is the active window', Windows.GetActiveWindow = pop.Handle);
  AssertTrue('its list has the focus', Windows.GetFocus = c.PopupList.Handle);
  c.CloseUp;
  Settle;

  TakeActive(FForm, c);
  TypeInto(c, 'A');
  Settle;
  AssertPassive('a suggestion list after the arrow''s', FForm, c);
  c.CloseUp;
  Settle;

  TakeActive(FForm, c);
  c.DropDown;
  Settle;
  AssertTrue('the arrow''s list after a suggestion list takes the activation again',
    Windows.GetActiveWindow = pop.Handle);
  AssertTrue('its list has the focus again', Windows.GetFocus = c.PopupList.Handle);
  Windows.SetActiveWindow(FForm.Handle);
  Settle;
  AssertFalse('and it closes when it loses it', c.DroppedDown or Windows.IsWindowVisible(pop.Handle));
end;

{ A click on a row of the list that never took the activation picks the row and leaves the
  focus in the field: the list does not take it, so its window is not activated either. }
procedure TComboSuggestActivation628Test.TestAClickOnARowKeepsTheFocusInTheField;
var c: TTyComboBox; pt: TPoint;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  TypeInto(c, 'A');
  Settle;
  AssertPassive('setup', FForm, c);
  FLog := '';
  pt := RowCenter(c, 1);   // Apricot
  ClickAt(c.PopupList, pt.X, pt.Y);
  Settle;
  AssertEquals('the row is picked', 'Apricot', c.Text);
  AssertEquals('and is the item', 2, c.ItemIndex);
  AssertFalse('the list closes', c.DroppedDown or Windows.IsWindowVisible(PopupOf(c).Handle));
  AssertEquals('the events, as a pick has them', 'change select closeup ', FLog);
  AssertEquals('WM_ACTIVATE(WA_INACTIVE) to the owner', 0, FOwnerInactive);
  AssertEquals('WM_ACTIVATE to the owner', 0, FOwnerActive);
  AssertEquals('OnDeactivate', 0, FDeactivations);
  AssertEquals('WM_KILLFOCUS to the field', 0, FKillFocus);
  AssertTrue('the field has the focus', Windows.GetFocus = FieldOf(c).Handle);
  AssertTrue('the owner is the active window', Windows.GetActiveWindow = FForm.Handle);
end;

procedure TComboSuggestActivation628Test.TestAPressReleasedOutsideKeepsTheFocusInTheField;
var c: TTyComboBox; pt: TPoint;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  TypeInto(c, 'A');
  Settle;
  AssertPassive('setup', FForm, c);
  pt := RowCenter(c, 0);
  Windows.SendMessage(c.PopupList.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(pt.X, pt.Y));
  Windows.SendMessage(c.PopupList.Handle, WM_MOUSEMOVE, MK_LBUTTON,
    MakeLParam(pt.X, c.PopupList.Height + 40));
  Windows.SendMessage(c.PopupList.Handle, WM_LBUTTONUP, 0, MakeLParam(pt.X, c.PopupList.Height + 40));
  Settle;
  AssertEquals('WM_ACTIVATE(WA_INACTIVE) to the owner', 0, FOwnerInactive);
  AssertEquals('WM_KILLFOCUS to the field', 0, FKillFocus);
  AssertTrue('the field has the focus', Windows.GetFocus = FieldOf(c).Handle);
  AssertTrue('nothing holds the mouse', Windows.GetCapture = 0);
end;

procedure TComboSuggestActivation628Test.TestTheScrollBarAndTheWheelKeepTheFocusInTheField;
var c: TTyComboBox; sb: TTyScrollBar; i, top0, x: Integer; pt: TPoint;
begin
  c := NewCombo(FForm);
  for i := 1 to 40 do c.Items.Add(Format('Item %.2d', [i]));
  TakeActive(FForm, c);
  TypeInto(c, 'I');
  Settle;
  AssertPassive('setup', FForm, c);
  sb := ScrollBarOf(c.PopupList);
  AssertNotNull('setup: a long list has a scroll bar', sb);
  AssertTrue('setup: a window of its own', sb.HandleAllocated);
  top0 := c.PopupList.TopIndex;
  x := sb.Width div 2;
  // pressed, dragged down and released on the bar
  Windows.SendMessage(sb.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(x, sb.Height div 3));
  Windows.SendMessage(sb.Handle, WM_MOUSEMOVE, MK_LBUTTON, MakeLParam(x, sb.Height div 2));
  Windows.SendMessage(sb.Handle, WM_MOUSEMOVE, MK_LBUTTON, MakeLParam(x, sb.Height - 2));
  Windows.SendMessage(sb.Handle, WM_LBUTTONUP, 0, MakeLParam(x, sb.Height - 2));
  Settle;
  AssertTrue('the bar scrolls the list', c.PopupList.TopIndex > top0);
  AssertTrue('the list stays open', c.DroppedDown);
  AssertEquals('the bar: WM_ACTIVATE(WA_INACTIVE) to the owner', 0, FOwnerInactive);
  AssertEquals('the bar: WM_KILLFOCUS to the field', 0, FKillFocus);
  AssertTrue('the bar: the field has the focus', Windows.GetFocus = FieldOf(c).Handle);
  // the wheel, over the list
  top0 := c.PopupList.TopIndex;
  pt := c.PopupList.ClientToScreen(RowCenter(c, top0 + 1));
  Windows.SendMessage(c.PopupList.Handle, WM_MOUSEWHEEL, MakeWParam(0, WHEEL_DELTA),
    MakeLParam(Word(pt.X), Word(pt.Y)));
  Settle;
  AssertTrue('the wheel scrolls the list', c.PopupList.TopIndex < top0);
  AssertEquals('the wheel: WM_KILLFOCUS to the field', 0, FKillFocus);
  AssertTrue('the wheel: the field has the focus', Windows.GetFocus = FieldOf(c).Handle);
  // and the list moved under the pointer
  pt := RowCenter(c, c.PopupList.TopIndex);
  Windows.SendMessage(c.PopupList.Handle, WM_MOUSEMOVE, 0, MakeLParam(pt.X, pt.Y));
  Settle;
  AssertEquals('hovering: WM_KILLFOCUS to the field', 0, FKillFocus);
  AssertTrue('the list is still open', c.DroppedDown);
end;

procedure TComboSuggestActivation628Test.TestAClickInAPopoverKeepsThePopoverOpen;
var
  p: TTyPopover;
  panel: TWinControl;
  c: TTyComboBox;
  win: TCustomForm;
  pt: TPoint;
begin
  c := nil;
  panel := TWinControl.Create(nil);
  p := TTyPopover.Create(nil);
  try
    panel.Parent := FForm;
    panel.SetBounds(10, 50, 200, 60);
    panel.Visible := False;
    c := NewCombo(panel);
    p.Content := panel;
    p.CloseOnClickOutside := True;
    p.ShowAt(Types.Rect(FForm.Left + 20, FForm.Top + 60, FForm.Left + 120, FForm.Top + 84));
    Settle;
    win := GetParentForm(panel);
    AssertTrue('setup: the popover is up in a window of its own', p.Showing
      and (win <> nil) and (win <> TCustomForm(FForm)));
    TakeActive(win, c);
    TypeInto(c, 'A');
    Settle;
    AssertPassive('setup', win, c);
    pt := RowCenter(c, 1);
    ClickAt(c.PopupList, pt.X, pt.Y);
    Settle;
    AssertEquals('the row is picked', 'Apricot', c.Text);
    AssertTrue('the popover stays open', p.Showing);
    AssertEquals('WM_ACTIVATE(WA_INACTIVE) to the popover', 0, FOwnerInactive);
    AssertEquals('WM_KILLFOCUS to the field', 0, FKillFocus);
    AssertTrue('the field has the focus', Windows.GetFocus = FieldOf(c).Handle);
    p.Hide;
    Settle;
  finally
    Unwatch;
    FCombos.Remove(c);
    c.Free;
    p.Free;
    panel.Free;
  end;
end;

{ The list serves both modes: what the suggestion list switches off is switched back for the
  arrow's, in either order. }
procedure TComboSuggestActivation628Test.TestTheArrowsListIsATabStopAgain;
var c: TTyComboBox; pt: TPoint;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  c.DropDown;
  Settle;
  AssertTrue('the arrow''s list is a tab stop', c.PopupList.TabStop);
  c.CloseUp;
  Settle;
  TakeActive(FForm, c);
  TypeInto(c, 'A');
  Settle;
  AssertPassive('a suggestion list after the arrow''s', FForm, c);
  pt := RowCenter(c, 0);
  Windows.SendMessage(c.PopupList.Handle, WM_MOUSEMOVE, 0, MakeLParam(pt.X, pt.Y));
  c.CloseUp;
  Settle;
  AssertTrue('closed, it is a tab stop again', c.PopupList.TabStop);
  TakeActive(FForm, c);
  c.DropDown;
  Settle;
  AssertTrue('the arrow''s list after a suggestion list is a tab stop', c.PopupList.TabStop);
  AssertTrue('and has the focus', Windows.GetFocus = c.PopupList.Handle);
  pt := RowCenter(c, 2);   // Apricot, in the whole list
  ClickAt(c.PopupList, pt.X, pt.Y);
  Settle;
  AssertEquals('a click on its row picks it', 'Apricot', c.Text);
end;

procedure TComboSuggestActivation628Test.TestTheArrowsListAfterTheSimpleStyleTakesTheFocus;
var c: TTyComboBox;
begin
  c := NewCombo(FForm);
  c.Style := csSimple;
  c.Style := csDropDownList;
  Settle;
  Windows.SetActiveWindow(FForm.Handle);
  Settle;
  c.SetFocus;
  Settle;
  c.DropDown;
  Settle;
  AssertTrue('open', c.DroppedDown);
  AssertTrue('the arrow''s list is a tab stop', c.PopupList.TabStop);
  AssertTrue('and has the focus', Windows.GetFocus = c.PopupList.Handle);
  c.CloseUp;
  Settle;
end;

procedure TComboSuggestActivation628Test.TestAComboInAPopoverKeepsThePopoverOpen;
var
  p: TTyPopover;
  panel: TWinControl;
  c: TTyComboBox;
  win: TCustomForm;
begin
  panel := TWinControl.Create(nil);
  p := TTyPopover.Create(nil);
  try
    panel.Parent := FForm;
    panel.SetBounds(10, 50, 200, 60);
    panel.Visible := False;
    c := NewCombo(panel);
    p.Content := panel;
    p.CloseOnClickOutside := True;
    // No Target: a deactivation is a click away, with nothing to hold it for.
    p.ShowAt(Types.Rect(FForm.Left + 20, FForm.Top + 60, FForm.Left + 120, FForm.Top + 84));
    Settle;
    AssertTrue('setup: the popover is up', p.Showing);
    win := GetParentForm(panel);
    AssertTrue('setup: in a window of its own', (win <> nil) and (win <> TCustomForm(FForm)));
    TakeActive(win, c);
    TypeInto(c, 'A');
    Settle;
    AssertTrue('the popover stays open', p.Showing);
    AssertPassive('in a popover', win, c);
    c.CloseUp;
    p.Hide;
    Settle;
  finally
    Unwatch;
    FCombos.Remove(c);
    c.Free;
    p.Free;
    panel.Free;
  end;
end;

procedure TComboSuggestActivation628Test.TestOverAStayOnTopForm;
var top: TForm; c: TTyComboBox;
begin
  top := TForm.CreateNew(nil);
  try
    top.FormStyle := fsStayOnTop;
    top.SetBounds(-3500, -3500, 300, 200);
    c := NewCombo(top);
    top.Show;
    Settle;
    TakeActive(top, c);
    TypeInto(c, 'A');
    Settle;
    AssertPassive('over a stay-on-top form', top, c);
    AssertTrue('the list is in the topmost band',
      (Windows.GetWindowLong(PopupOf(c).Handle, GWL_EXSTYLE) and WS_EX_TOPMOST) <> 0);
    c.CloseUp;
    Settle;
  finally
    Unwatch;
    FCombos.Remove(c);
    c.Free;
    top.Free;
  end;
end;

procedure TComboSuggestActivation628Test.InModal(Data: PtrInt);
begin
  try
    try
      FModalFailure := '';
      TakeActive(FDialog, FDialogCombo);
      TypeInto(FDialogCombo, 'A');
      Settle;
      AssertPassive('in a modal dialog', FDialog, FDialogCombo);
    except
      on E: Exception do FModalFailure := E.Message;
    end;
  finally
    Unwatch;
    FDialogCombo.CloseUp;
    FDialog.ModalResult := mrOk;
  end;
end;

procedure TComboSuggestActivation628Test.TestInAModalDialog;
begin
  FDialog := TForm.CreateNew(nil);
  try
    FDialog.SetBounds(-3500, -3500, 300, 200);
    FDialog.PopupMode := pmExplicit;
    FDialog.PopupParent := FForm;
    FDialogCombo := NewCombo(FDialog);
    FModalFailure := 'the dialog never ran its test';
    Forms.Application.QueueAsyncCall(@InModal, 0);
    FDialog.ShowModal;
    Settle;
    if FModalFailure <> '' then Fail(FModalFailure);
  finally
    FCombos.Remove(FDialogCombo);
    FreeAndNil(FDialogCombo);
    FreeAndNil(FDialog);
  end;
end;
{$ENDIF}

initialization
  RegisterTest(TComboSuggestTabStop628Test);
  {$IFDEF LCLWin32}
  RegisterTest(TComboSuggestActivation628Test);
  {$ENDIF}
{$IFDEF LCLWin32}
finalization
  FreeAndNil(Suggest628Form);
{$ENDIF}
end.
