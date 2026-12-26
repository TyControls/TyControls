unit test.grid.editorfocus;
{$mode objfpc}{$H+}

{ #758: where the focus goes when a cell editor closes.

  The editor is hidden while it has the focus. LCL then gives the focus to the form, and the form
  to its first control: with another control before the grid in the tab order the grid was left
  and entered again at every commit.

  * the focus goes from the editor to the grid, and nobody hears of a visit elsewhere: not by
    Enter, Esc, a key that moves, a click or EndEdit from code, with an editor of the
    application's too;
  * it does not come back to a grid the user leaves, nor go to one that is hidden or disabled, nor
    bring a form to the front.

  The form is shown, off the screen, and the focus is the real one; the keys are posted to the
  window that has it. }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, StdCtrls, LCLType, LCLIntf, LMessages,
  fpcunit, testregistry,
  tyControls.Edit, tyControls.Panel, tyControls.ListBox, tyControls.ComboBox, tyControls.Grid;

type
  { How the edit ends. }
  TEndOfEdit = (eeEnter, eeEsc, eeUp, eeClick, eeCode);

  TGridEditorFocusTest = class(TTestCase)
  private
    FForm, FOther: TForm;
    FBefore: TTyEdit;            // before the grid in the tab order
    FPage: TTyPanel;             // the grid is on it
    FGrid: TTyStringGrid;
    FLog: string;                // who was entered and left
    FTrapped: string;
    FPrevOnException: TExceptionEvent;
    FLink: TTyGridEditLink;
    FCloseOnEnter: Boolean;
    procedure Trap(Sender: TObject; E: Exception);
    procedure Entered(Sender: TObject);
    procedure Left(Sender: TObject);
    procedure MakeForm;
    procedure DropForm;
    procedure ShowGrid;
    procedure Settle;
    procedure Key(AKey: Word);
    procedure TypeText(const AText: string);
    procedure ClickCell(ACol, ARow: Integer);
    procedure EndIt(AEnd: TEndOfEdit);
    function InTheGrid: Boolean;
    { what the grid has where something was typed }
    function CellText: string;
    procedure GiveLink(Sender: TObject; ACol, ARow: Integer; var ALink: TTyGridEditLink);
    procedure Refuse(Sender: TObject; ACol, ARow: Integer; const AOldText, ANewText: string;
      var AValid: Boolean);
    procedure KeepIt(Sender: TObject; ACol, ARow: Integer; const AText: string;
      var AKeep: Boolean);
    procedure HostDone(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestNobodyHearsOfIt;
    procedure TestAnEditorOfTheApplication;
    procedure TestAPick;
    procedure TestAGridTabPassesBy;
    procedure TestLeavingTheGridIsLeavingIt;
    procedure TestClosedByTheControlThatWasEntered;
    procedure TestClosedAsTheFocusLeaves;
    procedure TestHiddenAndDisabled;
    procedure TestAFormThatIsNotActive;
    procedure TestTheFormCloses;
  end;

implementation

type
  { Hands its text field to the grid in a panel, and frees it when the edit is over; or, with
    Hides, hides it, as an application does whose own code in the editor's event ends the edit. }
  THostLink = class(TTyGridEditLink)
  public
    Host: TWinControl;
    Text: TEdit;
    Hides: Boolean;
    destructor Destroy; override;
    function CreateEditor(AParent: TWinControl; ACol, ARow: Integer): TWinControl; override;
    procedure SetBounds(const ARect: TRect); override;
    function GetValue: string; override;
    procedure SetValue(const AValue: string); override;
    procedure FocusEditor; override;
    procedure ReleaseEditor; override;
  end;

  TGridCrack = class(TTyStringGrid);

function THostLink.CreateEditor(AParent: TWinControl; ACol, ARow: Integer): TWinControl;
begin
  Host := TTyPanel.Create(nil);
  Host.Parent := AParent;
  Text := TEdit.Create(Host);
  Text.Parent := Host;
  Text.Align := alClient;
  Result := Host;
end;

procedure THostLink.SetBounds(const ARect: TRect);
begin
  Host.BoundsRect := ARect;
end;

function THostLink.GetValue: string;
begin
  Result := Text.Text;
end;

procedure THostLink.SetValue(const AValue: string);
begin
  Text.Text := AValue;
end;

procedure THostLink.FocusEditor;
begin
  Text.SetFocus;
end;

procedure THostLink.ReleaseEditor;
begin
  if Hides then
  begin
    Host.Visible := False;
    Exit;
  end;
  Text := nil;
  FreeAndNil(Host);
end;

destructor THostLink.Destroy;
begin
  FreeAndNil(Host);
  inherited Destroy;
end;

{ ============================================================= TGridEditorFocusTest ===== }

procedure TGridEditorFocusTest.SetUp;
begin
  { a real handle and focus need the widgetset }
  if (Application <> nil) and not (AppInitialized in Application.Flags) then
    Application.Initialize;
  FTrapped := '';
  FPrevOnException := Application.OnException;
  Application.OnException := @Trap;
end;

procedure TGridEditorFocusTest.TearDown;
begin
  DropForm;
  Application.OnException := FPrevOnException;
end;

procedure TGridEditorFocusTest.Trap(Sender: TObject; E: Exception);
begin
  FTrapped := FTrapped + ' ' + E.ClassName + ': ' + E.Message;
end;

procedure TGridEditorFocusTest.Entered(Sender: TObject);
begin
  if Sender = FGrid then FLog := FLog + '+grid ' else FLog := FLog + '+other ';
  if FCloseOnEnter and (Sender = FBefore) then FGrid.EndEdit(True);
end;

procedure TGridEditorFocusTest.Left(Sender: TObject);
begin
  if Sender = FGrid then FLog := FLog + '-grid ' else FLog := FLog + '-other ';
end;

procedure TGridEditorFocusTest.MakeForm;
begin
  DropForm;
  FLog := '';
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(-4000, -4000, 600, 400);
  FBefore := TTyEdit.Create(FForm);
  FBefore.Parent := FForm;
  FBefore.SetBounds(5, 5, 200, 26);
  FBefore.OnEnter := @Entered;
  FBefore.OnExit := @Left;
  FPage := TTyPanel.Create(FForm);
  FPage.Parent := FForm;
  FPage.SetBounds(0, 40, 600, 340);
end;

procedure TGridEditorFocusTest.DropForm;
begin
  FCloseOnEnter := False;
  FreeAndNil(FOther);
  FreeAndNil(FForm);
  FGrid := nil;
end;

procedure TGridEditorFocusTest.ShowGrid;
var
  g: TTyStringGrid;
  i: Integer;
begin
  MakeForm;
  g := TTyStringGrid.Create(FForm);
  FGrid := g;
  g.Parent := FPage;
  g.SetBounds(5, 5, 420, 300);
  for i := 0 to 2 do (g.Header.Columns.Add as TTyGridColumn).Width := 100;
  g.RowCount := 6;
  g.OnEnter := @Entered;
  g.OnExit := @Left;
  FForm.Show;
  Settle;
  g.SetFocus;
  g.Col := 0;
  g.Row := 2;
  Settle;
  AssertTrue('setup: the form is active', FForm.Active);
  AssertTrue('setup: the grid has the focus', g.Focused);
  FLog := '';
end;

procedure TGridEditorFocusTest.Settle;
var
  i: Integer;
begin
  for i := 0 to 3 do Application.ProcessMessages;
end;

procedure TGridEditorFocusTest.Key(AKey: Word);
var
  w: HWND;
begin
  w := GetFocus;
  AssertTrue('setup: somebody has the focus', w <> 0);
  PostMessage(w, LM_KEYDOWN, AKey, 1);
  Settle;
  PostMessage(w, LM_KEYUP, AKey, PtrInt($C0000001));
  Settle;
end;

procedure TGridEditorFocusTest.TypeText(const AText: string);
var
  c: Char;
begin
  for c in AText do Key(Ord(UpCase(c)));
  AssertTrue('setup: an editor', FGrid.Editing);
end;

procedure TGridEditorFocusTest.ClickCell(ACol, ARow: Integer);
var
  r: TRect;
  at: PtrInt;
begin
  r := TGridCrack(FGrid).CellRect(ACol, ARow);
  at := PtrInt(((r.Top + 4) shl 16) or (r.Left + 4));
  PostMessage(FGrid.Handle, LM_LBUTTONDOWN, 1, at);
  PostMessage(FGrid.Handle, LM_LBUTTONUP, 0, at);
  Settle;
end;

procedure TGridEditorFocusTest.EndIt(AEnd: TEndOfEdit);
begin
  case AEnd of
    eeEnter: Key(VK_RETURN);
    eeEsc:   Key(VK_ESCAPE);
    eeUp:    Key(VK_UP);
    eeClick: ClickCell(1, FGrid.Row);
    eeCode:  FGrid.EndEdit(True);
  end;
  Settle;
end;

function TGridEditorFocusTest.InTheGrid: Boolean;
begin
  Result := (FForm.ActiveControl <> nil) and FGrid.ContainsControl(FForm.ActiveControl)
    and FGrid.ContainsControl(FindOwnerControl(GetFocus));
end;

function TGridEditorFocusTest.CellText: string;
begin
  Result := LowerCase(FGrid.Cells[0, 2]);
end;

procedure TGridEditorFocusTest.TestNobodyHearsOfIt;
var
  how: TEndOfEdit;
  what: string;
begin
  for how := Low(TEndOfEdit) to High(TEndOfEdit) do
  begin
    ShowGrid;
    WriteStr(what, how);
    TypeText('xy');
    EndIt(how);
    AssertFalse(what + ': setup: it is over', FGrid.Editing);
    AssertEquals(what + ': no error', '', FTrapped);
    AssertEquals(what + ': nobody was visited', '', FLog);
    AssertTrue(what + ': the grid has the focus', InTheGrid);
    if how = eeEsc then
      AssertEquals(what, '', CellText)
    else
      AssertEquals(what, 'xy', CellText);
  end;
end;

procedure TGridEditorFocusTest.GiveLink(Sender: TObject; ACol, ARow: Integer;
  var ALink: TTyGridEditLink);
begin
  ALink := FLink;
end;

{ A panel with an edit on it, which its link frees. }
procedure TGridEditorFocusTest.TestAnEditorOfTheApplication;
begin
  ShowGrid;
  FLink := THostLink.Create;
  try
    FGrid.OnCreateEditLink := @GiveLink;
    AssertTrue('setup: the panel''s edit', FGrid.BeginEdit and THostLink(FLink).Text.Focused);
    THostLink(FLink).Text.Text := 'xy';
    FGrid.EndEdit(True);
    Settle;
    AssertEquals('no error', '', FTrapped);
    AssertEquals('nobody was visited', '', FLog);
    AssertTrue('the grid has the focus', InTheGrid);
    AssertEquals('xy', CellText);
  finally
    DropForm;
    FreeAndNil(FLink);
  end;
end;

{ By its first letter, or from the open list. The list is a window of its own and has the
  activation: the form is left alone until it has closed (#59). }
procedure TGridEditorFocusTest.TestAPick;
var
  open: Boolean;
  what: string;
  pick: TTyComboBox;
  list: TTyListBox;
  r: TRect;
  at: PtrInt;
begin
  for open := False to True do
  begin
    ShowGrid;
    WriteStr(what, 'open ', open);
    with FGrid.Header.Columns[0] as TTyGridColumn do
    begin
      EditorKind := gekPickList;
      PickList.CommaText := 'ab,xy,yz';
    end;
    AssertTrue(what + ': setup: a pick list', FGrid.BeginEdit
      and (TGridCrack(FGrid).EditorControl is TTyComboBox));
    pick := TTyComboBox(TGridCrack(FGrid).EditorControl);
    if open then
    begin
      pick.DropDown;
      Settle;
      AssertTrue(what + ': setup: open', pick.DroppedDown);
      list := pick.PopupList;
      r := list.ItemRect(1);
      at := PtrInt(((r.Top + 3) shl 16) or (r.Left + 5));
      PostMessage(list.Handle, LM_LBUTTONDOWN, 1, at);
      PostMessage(list.Handle, LM_LBUTTONUP, 0, at);
      Settle;
      AssertFalse(what + ': setup: closed', pick.DroppedDown);
    end
    else
      Key(Ord('X'));
    AssertFalse(what + ': setup: picked', FGrid.Editing);
    AssertEquals(what + ': no error', '', FTrapped);
    AssertEquals(what + ': nobody was visited', '', FLog);
    AssertTrue(what + ': the grid has the focus', InTheGrid);
    AssertEquals(what, 'xy', CellText);
  end;
end;

{ It has been given the focus by code; a press on it gives it none. }
procedure TGridEditorFocusTest.TestAGridTabPassesBy;
var
  how: TEndOfEdit;
  what: string;
begin
  for how in [eeEnter, eeClick, eeCode] do
  begin
    ShowGrid;
    FGrid.TabStop := False;
    WriteStr(what, how);
    TypeText('xy');
    EndIt(how);
    AssertEquals(what + ': nobody was visited', '', FLog);
    AssertTrue(what + ': the grid has the focus', InTheGrid);
    AssertEquals(what, 'xy', CellText);
  end;
end;

procedure TGridEditorFocusTest.TestLeavingTheGridIsLeavingIt;
begin
  ShowGrid;
  TypeText('xy');
  FBefore.SetFocus;
  Settle;
  AssertFalse('the edit is over', FGrid.Editing);
  AssertEquals('no error', '', FTrapped);
  AssertEquals('once', '-grid +other ', FLog);
  AssertTrue('the focus is where the user went', FBefore.Focused);
  AssertSame('for the form too', FBefore, FForm.ActiveControl);
  AssertEquals('xy', CellText);
end;

procedure TGridEditorFocusTest.Refuse(Sender: TObject; ACol, ARow: Integer; const AOldText,
  ANewText: string; var AValid: Boolean);
begin
  AValid := False;
end;

procedure TGridEditorFocusTest.KeepIt(Sender: TObject; ACol, ARow: Integer; const AText: string;
  var AKeep: Boolean);
begin
  AKeep := True;
end;

{ A refused text can stay in its editor when the grid is left (OnInvalidEditExit). }
procedure TGridEditorFocusTest.TestClosedByTheControlThatWasEntered;
begin
  ShowGrid;
  TypeText('xy');
  FGrid.OnValidateCell := @Refuse;
  FGrid.OnInvalidEditExit := @KeepIt;
  FCloseOnEnter := True;
  FBefore.SetFocus;
  Settle;
  AssertFalse('closed by OnEnter', FGrid.Editing);
  AssertEquals('no error', '', FTrapped);
  AssertEquals('once', '-grid +other ', FLog);
  AssertTrue('the focus stays', FBefore.Focused);
end;

procedure TGridEditorFocusTest.HostDone(Sender: TObject);
begin
  if FGrid.Editing then
  begin
    FLog := FLog + 'done ';
    FGrid.EndEdit(True);
  end;
end;

{ OnEditingDone comes when the focus leaves a control. A click on a native control moves the focus
  before LCL knows of it (SetFocus of the widgetset): the application's editor is still the form's
  ActiveControl when it ends the edit, and the grid must not call the focus back. }
procedure TGridEditorFocusTest.TestClosedAsTheFocusLeaves;
begin
  ShowGrid;
  FLink := THostLink.Create;
  THostLink(FLink).Hides := True;
  try
    FGrid.OnCreateEditLink := @GiveLink;
    AssertTrue('setup: the application''s editor', FGrid.BeginEdit and THostLink(FLink).Text.Focused);
    THostLink(FLink).Text.Text := 'xy';
    THostLink(FLink).Text.OnEditingDone := @HostDone;
    LCLIntf.SetFocus(FBefore.Handle);
    Settle;
    AssertFalse('closed', FGrid.Editing);
    AssertEquals('no error', '', FTrapped);
    AssertTrue('the focus is where the user went', FBefore.Focused);
    AssertEquals('on the way there', 'done -grid +other ', FLog);
    AssertEquals('xy', CellText);
  finally
    DropForm;
    FreeAndNil(FLink);
  end;
end;

procedure TGridEditorFocusTest.TestHiddenAndDisabled;
var
  way: Integer;
  what: string;
begin
  for way := 0 to 3 do
  begin
    ShowGrid;
    what := Format('way %d', [way]);
    TypeText('xy');
    case way of
      0: FPage.Visible := False;
      1: FPage.Enabled := False;
      2: FGrid.Visible := False;
      3: FGrid.Enabled := False;
    end;
    Settle;
    AssertFalse(what + ': the edit is over', FGrid.Editing);
    AssertEquals(what + ': no error', '', FTrapped);
    AssertFalse(what + ': the focus is not in the grid', InTheGrid);
    AssertEquals(what, 'xy', CellText);
  end;
end;

{ The edit ends, by a timer say, while another form is active: that one stays it. }
procedure TGridEditorFocusTest.TestAFormThatIsNotActive;

  procedure ShowOther;
  var
    e: TTyEdit;
  begin
    FOther := TForm.CreateNew(nil);
    FOther.SetBounds(-3000, -4000, 200, 100);
    e := TTyEdit.Create(FOther);
    e.Parent := FOther;
    FOther.Show;
    Settle;
    e.SetFocus;
    Settle;
    AssertTrue('setup: the other one is active', FOther.Active and not FForm.Active);
  end;

begin
  ShowGrid;
  TypeText('xy');
  ShowOther;
  AssertTrue('setup: still editing', FGrid.Editing);
  FGrid.EndEdit(True);
  Settle;
  AssertTrue('it stays active', FOther.Active and not FForm.Active);
  AssertTrue('with the focus', FOther.ActiveControl.Focused);
  AssertSame('the grid has it when its form is active again', FGrid, FForm.ActiveControl);
  FForm.SetFocus;
  Settle;
  AssertTrue('setup: active again', FForm.Active);
  AssertTrue('it has', FGrid.Focused);
  AssertEquals('nobody was visited', '', FLog);
  AssertEquals('no error', '', FTrapped);
  AssertEquals('xy', CellText);

  { the user has gone from the grid before, and a refused text stayed in its editor }
  ShowGrid;
  TypeText('xy');
  FGrid.OnValidateCell := @Refuse;
  FGrid.OnInvalidEditExit := @KeepIt;
  FBefore.SetFocus;
  Settle;
  ShowOther;
  AssertTrue('setup: the editor is open', FGrid.Editing);
  FGrid.EndEdit(True);
  Settle;
  AssertTrue('the other one stays active', FOther.Active);
  AssertSame('and the control it was left with has the form', FBefore, FForm.ActiveControl);
end;

procedure TGridEditorFocusTest.TestTheFormCloses;
var
  way: Integer;
begin
  for way := 0 to 3 do
  begin
    ShowGrid;
    TypeText('xy');
    case way of
      0: FForm.Close;
      1: FForm.Hide;
      2: FreeAndNil(FForm);
      3: FreeAndNil(FGrid);
    end;
    Settle;
    AssertEquals(Format('way %d: no error', [way]), '', FTrapped);
  end;
end;

initialization
  RegisterTest(TGridEditorFocusTest);
end.
