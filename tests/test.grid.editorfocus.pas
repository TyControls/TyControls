unit test.grid.editorfocus;
{$mode objfpc}{$H+}

{ #758: where the focus goes when a cell editor closes.

  The editor is hidden while it has the focus. LCL then gives the focus to the form, and the form
  to its first control: with another control before the grid in the tab order the grid was left
  and entered again at every commit. A TTyDBGrid that is left cancels a new record nobody typed
  into (dgCancelOnExit), and what was typed was not in its fields yet.

  * the focus goes from the editor to the grid, and nobody hears of a visit elsewhere: not by
    Enter, Esc, a key that moves, a Post or EndEdit from code, with an editor of the application's
    too, and with one that is always there;
  * it does not come back to a grid the user leaves, nor go to one that is hidden or disabled, nor
    bring a form to the front.

  The form is shown, off the screen, and the focus is the real one; the keys are posted to the
  window that has it. }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, StdCtrls, LCLType, LCLIntf, LMessages, DB, BufDataset,
  Grids, DBGrids, fpcunit, testregistry,
  tyControls.Edit, tyControls.Panel, tyControls.ListBox, tyControls.ComboBox, tyControls.Grid,
  tyControls.DB.Grid, test.db.edits;

type
  { How the edit ends. }
  TEndOfEdit = (eeEnter, eeEsc, eeUp, eeClick, eeCode, eePost);

  TGridEditorFocusTest = class(TTestCase)
  private
    FForm, FOther: TForm;
    FBefore: TTyEdit;            // before the grid in the tab order
    FPage: TTyPanel;             // the grid is on it
    FGrid: TTyCustomStringGrid;
    FData: TBufDataset;          // nil for the string grid
    FSrc: TDataSource;
    FLog: string;                // who was entered and left
    FTrapped: string;
    FPrevOnException: TExceptionEvent;
    FHost: TEdit;                // the application's own editor
    FLink: TTyGridEditLink;
    FCloseOnEnter: Boolean;
    procedure Trap(Sender: TObject; E: Exception);
    procedure Entered(Sender: TObject);
    procedure Left(Sender: TObject);
    procedure MakeForm;
    procedure DropForm;
    { a data grid on five records; AFull: its window has room for no more }
    procedure ShowDataGrid(AFull: Boolean);
    procedure ShowStringGrid;
    function DBGrid: TTyDBGrid;
    procedure Settle;
    procedure Key(AKey: Word);
    procedure TypeText(const AText: string);
    procedure ClickCell(ACol, ARow: Integer);
    procedure EndIt(AEnd: TEndOfEdit);
    function InTheGrid: Boolean;
    function Names: string;
    { what the string grid has where something was typed }
    function CellText: string;
    procedure GiveHost;
    procedure GiveEditor(Sender: TObject; Column: TTyDBGridColumn; var Editor: TWinControl);
    procedure GiveLink(Sender: TObject; ACol, ARow: Integer; var ALink: TTyGridEditLink);
    procedure Refuse(Sender: TObject; ACol, ARow: Integer; const AOldText, ANewText: string;
      var AValid: Boolean);
    procedure KeepIt(Sender: TObject; ACol, ARow: Integer; const AText: string;
      var AKeep: Boolean);
    procedure HostDone(Sender: TObject);
    procedure CancelIt(Sender: TObject; ACol, ARow: Integer; const AOldText, ANewText: string;
      var AAccept: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheNewRecordIsKept;
    procedure TestNobodyHearsOfIt;
    procedure TestAnEditorOfTheApplication;
    procedure TestAPickInANewRecord;
    procedure TestAnEditorThatIsAlwaysThere;
    procedure TestAGridTabPassesBy;
    procedure TestLeavingTheGridIsLeavingIt;
    procedure TestClosedByTheControlThatWasEntered;
    procedure TestClosedAsTheFocusLeaves;
    procedure TestHiddenAndDisabled;
    procedure TestAFormThatIsNotActive;
    procedure TestTheFormCloses;
    procedure TestACancelledInsertGivesItsTextToNobody;
  end;

implementation

type
  { Hands its text field to the grid in a panel, or frees it when the edit is over. }
  THostLink = class(TTyGridEditLink)
  public
    Host: TWinControl;
    Text: TEdit;
    function CreateEditor(AParent: TWinControl; ACol, ARow: Integer): TWinControl; override;
    procedure SetBounds(const ARect: TRect); override;
    function GetValue: string; override;
    procedure SetValue(const AValue: string); override;
    procedure FocusEditor; override;
    procedure ReleaseEditor; override;
  end;

  TGridCrack = class(TTyCustomStringGrid);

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
  Text := nil;
  FreeAndNil(Host);
end;

{ ============================================================= TGridEditorFocusTest ===== }

procedure TGridEditorFocusTest.SetUp;
begin
  NeedDBWidgetSet;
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
  FHost := nil;
  FreeAndNil(FOther);
  FreeAndNil(FForm);
  FGrid := nil;
  FreeAndNil(FSrc);
  FreeAndNil(FData);
end;

procedure TGridEditorFocusTest.ShowDataGrid(AFull: Boolean);
var
  g: TTyDBGrid;
  i: Integer;
begin
  MakeForm;
  FData := TBufDataset.Create(nil);
  FData.FieldDefs.Add('A', ftString, 20);
  FData.FieldDefs.Add('B', ftString, 20);
  FData.CreateDataset;
  for i := 1 to 5 do FData.AppendRecord(['a' + IntToStr(i), 'b' + IntToStr(i)]);
  FSrc := TDataSource.Create(nil);
  FSrc.DataSet := FData;
  g := TTyDBGrid.Create(FForm);
  FGrid := g;
  g.Parent := FPage;
  g.SetBounds(5, 5, 420, 300);
  g.OnEnter := @Entered;
  g.OnExit := @Left;
  g.DataSource := FSrc;
  if AFull then
    while g.DataLink.BufferCount > 5 do g.Height := g.Height - 5;
  FForm.Show;
  Settle;
  g.SetFocus;
  Settle;
  AssertTrue('setup: the form is active', FForm.Active);
  AssertTrue('setup: the grid has the focus', g.Focused);
  if AFull then AssertEquals('setup: the records fill it', 5, g.DataLink.BufferCount);
  FData.Last;
  g.Col := 0;
  Settle;
  FLog := '';
end;

procedure TGridEditorFocusTest.ShowStringGrid;
var
  g: TTyStringGrid;
begin
  MakeForm;
  g := TTyStringGrid.Create(FForm);
  FGrid := g;
  g.Parent := FPage;
  g.SetBounds(5, 5, 420, 300);
  g.ColCount := 3;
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

function TGridEditorFocusTest.DBGrid: TTyDBGrid;
begin
  Result := FGrid as TTyDBGrid;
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
    eePost:  FData.Post;
  end;
  Settle;
end;

function TGridEditorFocusTest.InTheGrid: Boolean;
begin
  Result := (FForm.ActiveControl <> nil) and FGrid.ContainsControl(FForm.ActiveControl)
    and FGrid.ContainsControl(FindOwnerControl(GetFocus));
end;

function TGridEditorFocusTest.Names: string;
begin
  Result := '';
  FSrc.DataSet := nil;
  if FData.State in dsEditModes then FData.Post;
  FData.First;
  while not FData.EOF do
  begin
    Result := Result + FData.Fields[0].AsString + ' ';
    FData.Next;
  end;
  Result := LowerCase(Result);   // Caps Lock may be on
end;

function TGridEditorFocusTest.CellText: string;
begin
  Result := LowerCase((FGrid as TTyStringGrid).Cells[0, 2]);
end;

{ The steps of the report: Down past the last record, a word, and Enter -- or any other way to have
  it written. }
procedure TGridEditorFocusTest.TestTheNewRecordIsKept;
var
  full, inside: Boolean;
  how: TEndOfEdit;
  what, log: string;
begin
  for full := False to True do
    for how := Low(TEndOfEdit) to High(TEndOfEdit) do
    begin
      if how = eeEsc then Continue;
      ShowDataGrid(full);
      WriteStr(what, 'full ', full, ', ', how);
      Key(VK_DOWN);
      AssertTrue(what + ': setup: a new record', FData.State = dsInsert);
      TypeText('xy');
      EndIt(how);
      log := FLog;
      inside := InTheGrid;
      AssertEquals(what, 'a1 a2 a3 a4 a5 xy ', Names);
      AssertEquals(what + ': no error', '', FTrapped);
      AssertEquals(what + ': nobody was visited', '', log);
      AssertTrue(what + ': the grid has the focus', inside);
    end;
end;

procedure TGridEditorFocusTest.TestNobodyHearsOfIt;
var
  db: Boolean;
  how: TEndOfEdit;
  what: string;
begin
  for db := False to True do
    for how := Low(TEndOfEdit) to High(TEndOfEdit) do
    begin
      if (how = eePost) and not db then Continue;
      if db then ShowDataGrid(False) else ShowStringGrid;
      WriteStr(what, 'data ', db, ', ', how);
      TypeText('xy');
      EndIt(how);
      AssertFalse(what + ': setup: it is over', FGrid.Editing);
      AssertEquals(what + ': no error', '', FTrapped);
      AssertEquals(what + ': nobody was visited', '', FLog);
      AssertTrue(what + ': the grid has the focus', InTheGrid);
      if db then
      begin
        if how = eeEsc then
          AssertEquals(what, 'a1 a2 a3 a4 a5 ', Names)
        else
          AssertEquals(what, 'a1 a2 a3 a4 xy ', Names);
      end
      else if how = eeEsc then
        AssertEquals(what, '', CellText)
      else
        AssertEquals(what, 'xy', CellText);
    end;
end;

procedure TGridEditorFocusTest.GiveEditor(Sender: TObject; Column: TTyDBGridColumn;
  var Editor: TWinControl);
begin
  Editor := FHost;
end;

procedure TGridEditorFocusTest.GiveHost;
begin
  FHost := TEdit.Create(FForm);
  FHost.Visible := False;
  FHost.Parent := FForm;
  DBGrid.OnSelectEditor := @GiveEditor;
end;

procedure TGridEditorFocusTest.GiveLink(Sender: TObject; ACol, ARow: Integer;
  var ALink: TTyGridEditLink);
begin
  ALink := FLink;
end;

{ A control of the form that the grid hides, and a panel with an edit on it that is freed. }
procedure TGridEditorFocusTest.TestAnEditorOfTheApplication;
begin
  ShowDataGrid(True);
  GiveHost;
  Key(VK_DOWN);
  AssertTrue('setup: the application''s editor', FGrid.BeginEdit and FHost.Focused);
  FHost.Text := 'xy';
  FGrid.EndEdit(True);
  Settle;
  AssertEquals('hidden: no error', '', FTrapped);
  AssertEquals('hidden: nobody was visited', '', FLog);
  AssertTrue('hidden: the grid has the focus', InTheGrid);
  AssertEquals('hidden', 'a1 a2 a3 a4 a5 xy ', Names);

  ShowStringGrid;
  FLink := THostLink.Create;
  try
    (FGrid as TTyStringGrid).OnCreateEditLink := @GiveLink;
    AssertTrue('setup: the panel''s edit', FGrid.BeginEdit and THostLink(FLink).Text.Focused);
    THostLink(FLink).Text.Text := 'xy';
    FGrid.EndEdit(True);
    Settle;
    AssertEquals('freed: no error', '', FTrapped);
    AssertEquals('freed: nobody was visited', '', FLog);
    AssertTrue('freed: the grid has the focus', InTheGrid);
    AssertEquals('freed', 'xy', CellText);
  finally
    DropForm;
    FreeAndNil(FLink);
  end;
end;

{ By its first letter, or from the open list. The list is a window of its own and has the
  activation: the form is left alone until it has closed (#59). }
procedure TGridEditorFocusTest.TestAPickInANewRecord;
var
  open: Boolean;
  what: string;
  pick: TTyComboBox;
  list: TTyCustomListBox;
  r: TRect;
  at: PtrInt;
begin
  for open := False to True do
  begin
    ShowDataGrid(True);
    WriteStr(what, 'open ', open);
    DBGrid.Columns[0].EditorKind := gekPickList;
    DBGrid.Columns[0].PickList.CommaText := 'ab,xy,yz';
    Key(VK_DOWN);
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
    AssertEquals(what, 'a1 a2 a3 a4 a5 xy ', Names);
  end;
end;

procedure TGridEditorFocusTest.TestAnEditorThatIsAlwaysThere;
var
  db: Boolean;
  how: TEndOfEdit;
  what: string;
begin
  for db := False to True do
    for how := Low(TEndOfEdit) to eeUp do
    begin
      if db then ShowDataGrid(True) else ShowStringGrid;
      if db then DBGrid.Options := DBGrid.Options + [dgAlwaysShowEditor]
      else (FGrid as TTyStringGrid).Options := (FGrid as TTyStringGrid).Options
        + [goAlwaysShowEditor];
      if db then Key(VK_DOWN) else FGrid.BeginEdit;
      WriteStr(what, 'data ', db, ', ', how);
      TypeText('xy');
      FLog := '';
      EndIt(how);
      AssertTrue(what + ': an editor', FGrid.Editing);
      AssertTrue(what + ': with the focus', FGrid.InplaceEditor.Focused);
      AssertEquals(what + ': no error', '', FTrapped);
      AssertEquals(what + ': nobody was visited', '', FLog);
      if db and (how <> eeEsc) then
        AssertEquals(what, 'a1 a2 a3 a4 a5 xy ', Names);
    end;
end;

{ It has been given the focus by code; a press on it gives it none. }
procedure TGridEditorFocusTest.TestAGridTabPassesBy;
var
  how: TEndOfEdit;
  what: string;
begin
  for how in [eeEnter, eeClick, eePost] do
  begin
    ShowDataGrid(True);
    FGrid.TabStop := False;
    WriteStr(what, how);
    Key(VK_DOWN);
    TypeText('xy');
    EndIt(how);
    AssertEquals(what + ': nobody was visited', '', FLog);
    AssertTrue(what + ': the grid has the focus', InTheGrid);
    AssertEquals(what, 'a1 a2 a3 a4 a5 xy ', Names);
  end;
end;

procedure TGridEditorFocusTest.TestLeavingTheGridIsLeavingIt;
var
  db: Boolean;
  what: string;
begin
  for db := False to True do
  begin
    if db then ShowDataGrid(True) else ShowStringGrid;
    WriteStr(what, 'data ', db);
    if db then Key(VK_DOWN);
    TypeText('xy');
    FBefore.SetFocus;
    Settle;
    AssertFalse(what + ': the edit is over', FGrid.Editing);
    AssertEquals(what + ': no error', '', FTrapped);
    AssertEquals(what + ': once', '-grid +other ', FLog);
    AssertTrue(what + ': the focus is where the user went', FBefore.Focused);
    AssertSame(what + ': for the form too', FBefore, FForm.ActiveControl);
    if db then AssertEquals(what, 'a1 a2 a3 a4 a5 xy ', Names)
    else AssertEquals(what, 'xy', CellText);
  end;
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
  ShowStringGrid;
  TypeText('xy');
  (FGrid as TTyStringGrid).OnValidateCell := @Refuse;
  (FGrid as TTyStringGrid).OnInvalidEditExit := @KeepIt;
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
  ShowDataGrid(True);
  GiveHost;
  AssertTrue('setup: the application''s editor', FGrid.BeginEdit and FHost.Focused);
  FHost.Text := 'xy';
  FHost.OnEditingDone := @HostDone;
  LCLIntf.SetFocus(FBefore.Handle);
  Settle;
  AssertFalse('closed', FGrid.Editing);
  AssertEquals('no error', '', FTrapped);
  AssertTrue('the focus is where the user went', FBefore.Focused);
  AssertEquals('on the way there', 'done -grid +other ', FLog);
  AssertEquals('a1 a2 a3 a4 xy ', Names);
end;

procedure TGridEditorFocusTest.TestHiddenAndDisabled;
var
  way: Integer;
  what: string;
begin
  for way := 0 to 3 do
  begin
    ShowDataGrid(True);
    what := Format('way %d', [way]);
    Key(VK_DOWN);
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
    AssertEquals(what, 'a1 a2 a3 a4 a5 xy ', Names);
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
  ShowDataGrid(True);
  Key(VK_DOWN);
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
  AssertEquals('a1 a2 a3 a4 a5 xy ', Names);

  { the user has gone from the grid before, and a refused text stayed in its editor }
  ShowStringGrid;
  TypeText('xy');
  (FGrid as TTyStringGrid).OnValidateCell := @Refuse;
  (FGrid as TTyStringGrid).OnInvalidEditExit := @KeepIt;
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
    ShowDataGrid(True);
    Key(VK_DOWN);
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

procedure TGridEditorFocusTest.CancelIt(Sender: TObject; ACol, ARow: Integer; const AOldText,
  ANewText: string; var AAccept: Boolean);
begin
  FData.Cancel;
end;

{ The other half of the report: the insert is cancelled between the end of the edit and the writing
  of its text, and in a full window the last record has the row of the new one. }
procedure TGridEditorFocusTest.TestACancelledInsertGivesItsTextToNobody;
var
  full: Boolean;
begin
  for full := False to True do
  begin
    ShowDataGrid(full);
    DBGrid.OnCellEdited := @CancelIt;
    Key(VK_DOWN);
    TypeText('xy');
    EndIt(eeEnter);
    AssertEquals('no error', '', FTrapped);
    AssertEquals('a1 a2 a3 a4 a5 ', Names);
  end;
end;

initialization
  RegisterTest(TGridEditorFocusTest);
end.
