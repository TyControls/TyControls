unit test.db.grid.edit;
{$mode objfpc}{$H+}

{ The data-aware grid, part three (issue #34 phase 2, plan Task 4): editing, inserting and
  deleting, through the user's own paths -- typing on the grid, F2, a double click, Enter and
  Esc in the editor, the arrows on the grid and in the editor (ChildKey), clicks on a check
  box, Insert, Ctrl+Del, the focus leaving (CM_EXIT).

  * typing puts the dataset in dsEdit; leaving the cell writes the field, leaving the record
    posts it, so does the dataset's own Post while the editor is open;
  * Esc drops the cell's edit, then (no editor) the record's;
  * Down past the last record appends (not with dgDisableInsert, not when the grid cannot
    modify); a new record nobody typed into is dropped by Up, by Down when inserted inside the
    dataset, by the focus leaving (dgCancelOnExit) -- and stays put while it is the appended one;
  * Insert inserts; Ctrl+Del deletes after ConfirmDeleteRecord (the probe answers), not at all
    when it says no, without asking when dgConfirmDelete is off, never with dgDisableDelete;
  * read-only: the grid, dgEditing, the data link, a data source that does not AutoEdit (Edit
    refused), the field, the column, a calculated, auto-increment or lookup field whose key
    cannot change, a memo without dgDisplayMemoText -- typing opens nothing and is swallowed;
  * a check box writes AsBoolean (a boolean field), or the column's words (a 'Y' / 'N' field);
  * a lookup field edits as a pick list of its LookupDataSet and writes its key field;
  * the edit mask is the field's, through OnFieldEditMask; a string field's editor takes no
    more than its Size;
  * a value the field (OnValidate) or the dataset (BeforePost) refuses keeps the editor on its
    cell with the user's text, and the exception reaches the caller.

  The records are read off the dataset, never through the grid.

  TDBGridTypedTextTest (#757): a text goes to the record it was typed for, or nowhere, whatever
  moves the dataset while its controls are disabled and the grid is not told. So does what is
  pasted into a row, and the check box that is pressed in it (#761). }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, StdCtrls, LCLType, LMessages, DB, BufDataset, memds,
  DBGrids, fpcunit, testregistry,
  dbfixtures, tyControls.Grid, tyControls.DB.Edits, tyControls.DB.Grid, test.db.grid.nav;

type
  TDBGridEditTest = class(TTestCase)
  private
    FForm: TForm;
    FRows: TDbRowsFixture;
    FPeople: TDbFixture;
    FKinds: TBufDataset;
    FKindsSrc: TDataSource;
    FGrid: TDBGridProbe;
    FMaskAsked: Integer;
    function DS: TDataSet;
    function ID: Integer;
    function NameOf: string;
    function ColOf(const AFieldName: string): Integer;
    function NameIn(ARecord: Integer): string;
    function ValueIn(ADataSet: TDataSet; const AKeyField: string; const AKey: Variant;
      const AFieldName: string): string;
    procedure GoToCell(const AFieldName: string);
    procedure BindKinds;
    procedure AssertCannotType(const AWhen, AFieldName: string);
    procedure RefuseBad(Sender: TField);
    procedure RefuseBadPost(DataSet: TDataSet);
    procedure MaskForName(Sender: TObject; const Field: TField; var Value: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    { #756 }
    procedure TestTheRecordBeingEditedStaysThroughAScaling;
    { typing, writing, posting }
    procedure TestTypingEntersEditAndLeavingTheRecordPosts;
    procedure TestLeavingTheCellWritesTheField;
    procedure TestF2OpensWithTheFieldText;
    procedure TestEnterInTheEditorWritesTheField;
    procedure TestDataSetPostTakesTheOpenEditor;
    procedure TestACharTheFieldRefusesStartsNothing;
    procedure TestStringEditorTakesNoMoreThanTheSize;
    { Esc }
    procedure TestEscDropsTheCellThenTheRecord;
    { appending and inserting }
    procedure TestDownPastTheLastRecordAppends;
    procedure TestPristineAppendedRecordIsDroppedByUp;
    procedure TestTypedAppendedRecordIsPostedByUp;
    procedure TestDownInTheEditorAppends;
    procedure TestDisableInsertStopsTheAppend;
    procedure TestAReadOnlyGridDoesNotAppend;
    procedure TestInsertKeyInserts;
    procedure TestFocusLeavingDropsAPristineRecord;
    { deleting }
    procedure TestCtrlDelAsksFirst;
    procedure TestCtrlDelWithoutConfirmDelete;
    procedure TestDisableDeleteStopsCtrlDel;
    { read-only }
    procedure TestReadOnlyGridAndOptions;
    procedure TestReadOnlyLinkAndRefusedEdit;
    procedure TestReadOnlyFieldAndColumn;
    procedure TestComputedFieldsAreReadOnly;
    procedure TestMemoEditsOnlyAsText;
    { check boxes, lookups, masks }
    procedure TestCheckBoxClickAndSpaceWriteTheBoolean;
    procedure TestCheckBoxOfAWordField;
    procedure TestReadOnlyCheckBoxDoesNotToggle;
    procedure TestLookupPicksFromItsDataSetAndWritesTheKey;
    procedure TestAnUnfilledMaskStopsThePost;
    procedure TestUpDownInAClosedPickListMoveTheRecord;
    procedure TestEditMaskIsTheField;
    { refusals }
    procedure TestFieldRefusalKeepsTheEditor;
    procedure TestPostRefusalKeepsTheEditor;
  end;

  { What a job does to the dataset, how the grid is sized meanwhile, and when the edit ends. }
  TJobMove = (jmNext, jmPrior, jmOn3, jmBack3, jmFirst, jmLast, jmLocateNext, jmLocatePrior,
    jmLocateFar, jmRecNo, jmDelete, jmInsert, jmAppend);
  TJobSize = (jsSame, jsSmaller, jsLarger, jsScaled);
  TJobEnd = (jeCommit, jeFocusLeaves, jeControlsOn);

  { #757 }
  TDBGridTypedTextTest = class(TTestCase)
  private
    FForm: TForm;
    FData: TDataSet;       // what the grid shows, freed with the test
    FSrc: TDataSource;
    FGrid: TDBGridProbe;
    FNoNames: Boolean;     // the records of the table have no name
    FGoOn: Boolean;        // what refuses the text moves the dataset too
    FNumber: Integer;      // the last one NumberIt gave
    FNext: TDataSet;       // what OnCellEdited puts in the place of the dataset
    FRoom: TDataLink;      // of another control, which gets or has more records
    FMoves: Integer;       // of the mouse, that were heard of
    { A grid on AData, which is freed later. }
    procedure Show(AData: TDataSet);
    function NewRows: TBufDataset;
    { Another kind of dataset: its bookmarks are places, and it makes its fields anew. All its
      records have the same Kind, and none a Phone or a Fax. }
    function NewTable: TDbMemDataset;
    function ID: Integer;
    function NameCol: Integer;
    procedure PaintNow;
    procedure TypeIn(const AText: string = 'typed');
    { In the middle of the table, in row ARow of the window: the record. }
    function TypeInRow(ARow: Integer): Integer;
    procedure MoveTheData(AMove: TJobMove);
    procedure SizeTheGrid(ASize: TJobSize);
    procedure ShowWindow(ARow: Integer; AFewer: Boolean);
    procedure CountTheMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure MoveTheWindow(AFewer: Boolean);
    procedure EndTheEdit(AEnd: TJobEnd);
    function NameOfRecord(AID: Integer): string;
    { The records with a text that is not theirs; AMine may have 'typed'. The grid lets go of
      the table first. }
    function Strays(AMine: Integer): string;
    procedure EditedGoesOn(Sender: TObject; ACol, ARow: Integer; const AOldText,
      ANewText: string; var AAccept: Boolean);
    procedure RefuseTyped(Sender: TField);
    procedure EndItNow(Sender: TObject);
    procedure NewKey(DataSet: TDataSet);
    procedure NumberIt(DataSet: TDataSet);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    { nowhere else }
    procedure TestTheRecordTheJobMovedTo;
    procedure TestTheStepsOfTheReport;
    procedure TestABlockRead;
    procedure TestTheEditDoesNotGoToAnotherRecord;
    procedure TestTheFirstCharacterTypedAfterTheMove;
    procedure TestANewRecordIsNotTheOneBefore;
    procedure TestANewRecordAfterAPost;
    procedure TestThePriceTheJobsNewRecordGetsTheText;
    procedure TestANewRecordWithAnotherNumber;
    procedure TestAnotherRecordUnderTheSameBookmark;
    procedure TestOpenedAgainMeanwhile;
    procedure TestItsRecordIsGoneAndNobodyTold;
    procedure TestSaveAndNew;
    procedure TestClosedMeanwhile;
    procedure TestItsFieldsAreFreedMeanwhile;
    procedure TestAHandlerThatMovesTheRecord;
    procedure TestAnEditorOpenedMeanwhile;
    procedure TestADataSetWithoutBookmarks;
    procedure TestARefusedTextIsTheSameEdit;
    procedure TestAPasteAndACheckBoxAfterTheMove;
    { and not lost }
    procedure TestTheSameRecordStillTakesIt;
    procedure TestNothingElseCountsAsAMove;
    procedure TestCodeWritesTheFieldFirst;
    procedure TestCodeWritesTheFieldOfABlankRecord;
    procedure TestCodeWritesTheFirstField;
    procedure TestANewRecordTakesIt;
    procedure TestANewRecordIsSavedByCode;
    procedure TestMoreRecordsAreNoMove;
    procedure TestMoreRecordsAndAnotherRow;
    procedure TestARecordTheGridWasNotToldOf;
    procedure TestTypingAfterAnotherDataset;
    procedure TestTypingAfterTheWindowMoved;
    procedure TestAKeyAfterTheWindowMoved;
    procedure TestAClickAfterTheWindowMoved;
    procedure TestAHandThatShakesAfterTheWindowMoved;
    procedure TestANewRecordWhileAFieldIsShownAnotherWay;
    procedure TestThePostChangesTheKeyOrTheOrder;
    procedure TestTheRowIsMarked;
    procedure TestAFieldShownAnotherWayKeepsTheEditor;
    procedure TestAnotherGridOnTheSameRecords;
    procedure TestAPasteAndACheckBoxByCodeThatSaves;
    procedure TestOneBookmarkAnEdit;
  end;

implementation

uses
  Graphics, tyControls.MaskEdit, test.db.edits;

type
  TPaintCrack = class(TCustomControl);

{ ================================================================== TDBGridEditTest ===== }

procedure TDBGridEditTest.SetUp;

  function AddField(AClass: TFieldClass; const AName: string; AKind: TFieldKind): TField;
  begin
    Result := AClass.Create(FKinds);
    Result.FieldName := AName;
    Result.FieldKind := AKind;
    if Result is TStringField then Result.Size := 20;
    Result.DataSet := FKinds;
  end;

var
  look: TField;
begin
  NeedDBWidgetSet;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 600, 500);
  FRows := NewRowsFixture(nil);
  FPeople := NewDbFixture(nil);
  { The field kinds a grid cannot edit, and a lookup into the fixture's cities. }
  FKinds := TBufDataset.Create(nil);
  AddField(TAutoIncField, 'Auto', fkData);
  AddField(TStringField, 'Name', fkData);
  AddField(TIntegerField, 'CityID', fkData);
  AddField(TStringField, 'Calc', fkCalculated);
  look := AddField(TStringField, 'City', fkLookup);
  look.LookupDataSet := FPeople.Cities;
  look.KeyFields := 'CityID';
  look.LookupKeyFields := 'ID';
  look.LookupResultField := 'Name';
  FKinds.CreateDataset;
  FKinds.Append;
  FKinds.FieldByName('Name').AsString := 'One';
  FKinds.FieldByName('CityID').AsInteger := 2;
  FKinds.Post;
  FKinds.Append;
  FKinds.FieldByName('Name').AsString := 'Two';
  FKinds.FieldByName('CityID').AsInteger := 1;
  FKinds.Post;
  FKinds.First;
  FKindsSrc := TDataSource.Create(nil);
  FKindsSrc.DataSet := FKinds;
  FGrid := TDBGridProbe.Create(FForm);
  FGrid.Font.PixelsPerInch := 96;
  FGrid.Parent := FForm;
  FGrid.SetBounds(0, 0, 520, 260);
  FGrid.DataSource := FRows.Src;
end;

{ Where fewer records fit, the window goes after the record being edited and its row is another
  one; at the end of the table a larger window goes back from it. The edit goes on there with
  what was typed: it was dropped with the rows that go. Across, the grid scrolls as far as the
  cell needs. Breaks when the edit stays on its row, or the column is left outside. }
procedure TDBGridEditTest.TestTheRecordBeingEditedStaysThroughAScaling;
var
  way, col, rec, row: Integer;
  first: string;

  procedure PaintNow;
  var
    bmp: TBitmap;
  begin
    bmp := TBitmap.Create;
    try
      bmp.SetSize(FGrid.Width, FGrid.Height);
      TPaintCrack(TCustomControl(FGrid)).PaintWindow(bmp.Canvas.Handle);
    finally
      bmp.Free;
    end;
  end;

  procedure Check(const AWhen: string);
  begin
    PaintNow;
    AssertTrue(AWhen + ': still editing', FGrid.Editing);
    AssertEquals(AWhen + ': with what was typed', 'typed', FGrid.EditorText);
    AssertEquals(AWhen + ': the record', rec, ID);
    AssertEquals(AWhen + ': on its row', FGrid.DataLink.ActiveRecord, FGrid.Row);
    AssertEquals(AWhen + ': and its column', col, FGrid.Col);
    AssertEquals(AWhen + ': the only one selected', FGrid.Row, FGrid.Selection.Top);
    AssertEquals(AWhen + ': down to it', FGrid.Row, FGrid.Selection.Bottom);
    AssertTrue(AWhen + ': all of the cell is in view', not IsRectEmpty(FGrid.CellRect(col,
      FGrid.Row)) and EqualRect(FGrid.CellRect(col, FGrid.Row), FGrid.CellVisibleRect(col,
      FGrid.Row)));
    AssertTrue(AWhen + ': the editor is on it', EqualRect(FGrid.InplaceEditor.BoundsRect,
      FGrid.CellVisibleRect(col, FGrid.Row)));
    AssertEquals(AWhen + ': the records are not between two rows', FGrid.HeaderBottom,
      FGrid.CellRect(col, 0).Top);
  end;

begin
  for way := 0 to 3 do
  begin
    TearDown;
    SetUp;
    FGrid.DefaultRowHeight := 20;
    FGrid.SetBounds(0, 0, 500, 300);
    FGrid.Columns[ColOf('ID')].Width := 200;
    FGrid.Columns[ColOf('Name')].Width := 200;
    col := ColOf('Name');
    { the last row of the window: at the end of the table, or in the middle of it }
    if Odd(way) then DS.Last else DS.MoveBy(FGrid.RowCount - 1);
    rec := ID;
    FGrid.Col := col;
    AssertTrue('setup: editing', FGrid.BeginEdit);
    FGrid.SetEditorText('typed');
    row := FGrid.Row;
    first := FGrid.Cell(ColOf('ID'), 0);
    Check('at first');
    AssertEquals('setup: on the last row', FGrid.RowCount - 1, row);
    if way < 2 then FGrid.Font.PixelsPerInch := 144 else FGrid.Height := 180;
    AssertEquals('before it is painted, too: it does not scroll by pixels', FGrid.HeaderBottom,
      FGrid.CellRect(col, 0).Top);
    Check(Format('way %d, fewer fit', [way]));
    AssertTrue('setup: they do', FGrid.Row < row);
    if way < 2 then FGrid.Font.PixelsPerInch := 96 else FGrid.Height := 300;
    Check(Format('way %d, back', [way]));
    if Odd(way) then
    begin
      AssertEquals('at the end the window goes back', row, FGrid.Row);
      AssertEquals('to the record it began with', first, FGrid.Cell(ColOf('ID'), 0));
    end;
    { not even one record fits: there is nothing to go to, and no part of a row to go by }
    FGrid.Height := FGrid.HeaderBottom + FGrid.HScrollBar.Height + 24;
    PaintNow;
    FGrid.Font.PixelsPerInch := 144;
    PaintNow;
    AssertEquals(Format('way %d: folded together, the records begin under the titles', [way]),
      FGrid.HeaderBottom, FGrid.CellRect(col, 0).Top);
    FGrid.Font.PixelsPerInch := 96;
    FGrid.Height := 300;
    Check(Format('way %d, unfolded', [way]));
    AssertTrue('it commits', FGrid.TryEndEdit(True));
    AssertEquals('into its record', 'typed', NameOf);
    AssertEquals(rec, ID);
    DS.Post;
  end;
end;

procedure TDBGridEditTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FKindsSrc);
  FreeAndNil(FKinds);
  FreeAndNil(FRows);
  FreeAndNil(FPeople);
  FGrid := nil;
end;

function TDBGridEditTest.DS: TDataSet;
begin
  Result := FGrid.DataLink.DataSet;
end;

function TDBGridEditTest.ID: Integer;
begin
  Result := DS.FieldByName('ID').AsInteger;
end;

function TDBGridEditTest.NameOf: string;
begin
  Result := DS.FieldByName('Name').AsString;
end;

function TDBGridEditTest.ColOf(const AFieldName: string): Integer;
var
  i: Integer;
begin
  for i := 0 to FGrid.Columns.Count - 1 do
    if SameText(FGrid.Columns[i].FieldName, AFieldName) then Exit(i);
  Fail('no column for ' + AFieldName);
  Result := -1;
end;

{ The Name of the record whose ID is ARecord, read off the table (the grid not involved). }
function TDBGridEditTest.NameIn(ARecord: Integer): string;
var
  bm: TBookmark;
begin
  bm := FRows.DS.GetBookmark;
  try
    if FRows.DS.Locate('ID', ARecord, []) then
      Result := FRows.DS.FieldByName('Name').AsString
    else
      Result := '<none>';
    FRows.DS.GotoBookmark(bm);
  finally
    FRows.DS.FreeBookmark(bm);
  end;
end;

{ AFieldName of ADataSet's record whose AKeyField is AKey, as a string; the table is put
  back where it was. Only while it browses (a Locate would post an edit). }
function TDBGridEditTest.ValueIn(ADataSet: TDataSet; const AKeyField: string;
  const AKey: Variant; const AFieldName: string): string;
var
  bm: TBookmark;
begin
  AssertTrue('read while browsing', ADataSet.State = dsBrowse);
  bm := ADataSet.GetBookmark;
  try
    if ADataSet.Locate(AKeyField, AKey, []) then
      Result := ADataSet.FieldByName(AFieldName).AsString
    else
      Result := '<none>';
    ADataSet.GotoBookmark(bm);
  finally
    ADataSet.FreeBookmark(bm);
  end;
end;

procedure TDBGridEditTest.GoToCell(const AFieldName: string);
begin
  FGrid.Col := ColOf(AFieldName);
  AssertEquals('on the ' + AFieldName + ' column', ColOf(AFieldName), FGrid.Col);
end;

procedure TDBGridEditTest.BindKinds;
begin
  FGrid.DataSource := FKindsSrc;
end;

{ Typing on AFieldName's cell opens no editor, leaves the dataset browsing and is swallowed. }
procedure TDBGridEditTest.AssertCannotType(const AWhen, AFieldName: string);
var
  before: string;
begin
  GoToCell(AFieldName);
  before := DS.FieldByName(AFieldName).AsString;
  AssertEquals(AWhen + ': the key is swallowed', #0, FGrid.TypeChar('7'));
  AssertFalse(AWhen + ': no editor', FGrid.EditorMode);
  AssertTrue(AWhen + ': still browsing', DS.State = dsBrowse);
  FGrid.PressKey(VK_F2);
  AssertFalse(AWhen + ': F2 opens no editor either', FGrid.EditorMode);
  AssertTrue(AWhen + ': still browsing after F2', DS.State = dsBrowse);
  AssertEquals(AWhen + ': the value', before, DS.FieldByName(AFieldName).AsString);
end;

procedure TDBGridEditTest.RefuseBad(Sender: TField);
begin
  if Sender.AsString = 'bad' then raise EDatabaseError.Create('not a name');
end;

procedure TDBGridEditTest.RefuseBadPost(DataSet: TDataSet);
begin
  if DataSet.FieldByName('Name').AsString = 'bad' then
    raise EDatabaseError.Create('not this name');
end;

procedure TDBGridEditTest.MaskForName(Sender: TObject; const Field: TField; var Value: string);
begin
  Inc(FMaskAsked);
  if Field.FieldName = 'Name' then Value := '>LLL;1;_';
end;

{ ----------------------------------------------------- typing, writing, posting ------ }

procedure TDBGridEditTest.TestTypingEntersEditAndLeavingTheRecordPosts;
begin
  GoToCell('Name');
  AssertTrue('browsing', DS.State = dsBrowse);
  AssertEquals('the key opened the editor', #0, FGrid.TypeChar('Z'));
  AssertTrue('the editor is open', FGrid.EditorMode);
  AssertEquals('with the key', 'Z', FGrid.EditorText);
  AssertTrue('typing put the dataset in dsEdit', DS.State = dsEdit);
  FGrid.SetEditorText('Zed');
  FGrid.PressKey(VK_DOWN);
  AssertEquals('Down: the next record', 2, ID);
  AssertTrue('the record left was posted', DS.State = dsBrowse);
  AssertEquals('with what was typed', 'Zed', NameIn(1));
  AssertEquals('nothing else changed', FixRowName(2), NameOf);
end;

procedure TDBGridEditTest.TestLeavingTheCellWritesTheField;
begin
  GoToCell('Name');
  FGrid.TypeChar('Q');
  FGrid.SetEditorText('Quux');
  FGrid.PressKey(VK_RIGHT);
  AssertFalse('the editor closed', FGrid.EditorMode);
  AssertEquals('the next column', ColOf('Name') + 1, FGrid.Col);
  AssertEquals('the field has the text', 'Quux', NameOf);
  AssertTrue('the record is still being edited', DS.State = dsEdit);
  AssertEquals('the cell shows it', 'Quux', FGrid.Cell(ColOf('Name'), FGrid.Row));
end;

procedure TDBGridEditTest.TestF2OpensWithTheFieldText;
var
  amount: TField;
begin
  DS.Next;
  amount := DS.FieldByName('Amount');
  TNumericField(amount).DisplayFormat := '0.000';
  TNumericField(amount).EditFormat := '0.0';
  GoToCell('Amount');
  AssertEquals('F2 consumed', 0, FGrid.PressKey(VK_F2));
  AssertTrue('the editor is open', FGrid.EditorMode);
  AssertEquals('the field''s Text, not its DisplayText', amount.Text, FGrid.EditorText);
  AssertTrue('the display format is not the edit text', amount.Text <> amount.DisplayText);
end;

procedure TDBGridEditTest.TestEnterInTheEditorWritesTheField;
begin
  GoToCell('Name');
  FGrid.PressKey(VK_F2);
  FGrid.SetEditorText('Entered');
  FGrid.PressKeyInEditor(VK_RETURN);
  AssertFalse('Enter closed the editor', FGrid.EditorMode);
  AssertEquals('and wrote the field', 'Entered', NameOf);
  AssertEquals('on the same record', 1, ID);
end;

procedure TDBGridEditTest.TestDataSetPostTakesTheOpenEditor;
begin
  GoToCell('Name');
  FGrid.TypeChar('P');
  FGrid.SetEditorText('Posted');
  DS.Post;                                 // a navigator's Post, say
  AssertTrue('posted', DS.State = dsBrowse);
  AssertEquals('with the open editor''s text', 'Posted', NameIn(1));
  AssertFalse('the editor closed', FGrid.EditorMode);
end;

procedure TDBGridEditTest.TestACharTheFieldRefusesStartsNothing;
begin
  GoToCell('Amount');
  AssertEquals('a letter in a number: swallowed', #0, FGrid.TypeChar('x'));
  AssertFalse('no editor', FGrid.EditorMode);
  AssertTrue('still browsing', DS.State = dsBrowse);
  FGrid.TypeChar('7');
  AssertTrue('a digit opens it', FGrid.EditorMode);
  AssertEquals('with the digit', '7', FGrid.EditorText);
end;

procedure TDBGridEditTest.TestStringEditorTakesNoMoreThanTheSize;
begin
  GoToCell('Name');
  FGrid.PressKey(VK_F2);
  AssertTrue('open', FGrid.EditorMode);
  AssertEquals('MaxLength: the field''s Size', DS.FieldByName('Name').Size,
    FGrid.EditorMaxLength);
end;

{ ---------------------------------------------------------------------- Esc ---------- }

procedure TDBGridEditTest.TestEscDropsTheCellThenTheRecord;
var
  amountText: string;
begin
  GoToCell('Name');
  FGrid.TypeChar('E');
  FGrid.SetEditorText('Edited');
  FGrid.PressKey(VK_RIGHT);                // Name written, still dsEdit
  AssertEquals('Name written', 'Edited', NameOf);
  GoToCell('Amount');
  amountText := DS.FieldByName('Amount').Text;
  FGrid.TypeChar('9');
  FGrid.PressKeyInEditor(VK_ESCAPE);
  AssertFalse('Esc in the editor closed it', FGrid.EditorMode);
  AssertEquals('the cell''s edit dropped', amountText, DS.FieldByName('Amount').Text);
  AssertTrue('the record still being edited', DS.State = dsEdit);
  AssertEquals('the other cell''s change still there', 'Edited', NameOf);
  AssertEquals('Esc on the grid consumed', 0, FGrid.PressKey(VK_ESCAPE));
  AssertTrue('the record cancelled', DS.State = dsBrowse);
  AssertEquals('the name back', FixRowName(1), NameOf);
  AssertEquals('Esc with nothing to cancel is left to the form', VK_ESCAPE,
    FGrid.PressKey(VK_ESCAPE));
end;

{ ------------------------------------------------------- appending and inserting ----- }

procedure TDBGridEditTest.TestDownPastTheLastRecordAppends;
var
  n: Integer;
begin
  DS.Last;
  n := FGrid.RowCount;
  FGrid.PressKey(VK_DOWN);
  AssertTrue('Down past the last record: a new one', DS.State = dsInsert);
  AssertTrue('an empty one', DS.FieldByName('ID').IsNull);
  AssertEquals('on the last row', FGrid.RowCount - 1, FGrid.Row);
  AssertEquals('the window kept its size', n, FGrid.RowCount);
  AssertEquals('the row before it is the old last record', FixRowName(CFixRowCount),
    FGrid.Cell(ColOf('Name'), FGrid.Row - 1));
  FGrid.PressKey(VK_DOWN);
  AssertTrue('Down on it again: it stays', DS.State = dsInsert);
  AssertEquals('no second record', CFixRowCount, FRows.DS.RecordCount);
end;

procedure TDBGridEditTest.TestPristineAppendedRecordIsDroppedByUp;
begin
  DS.Last;
  FGrid.PressKey(VK_DOWN);
  AssertTrue('appended', DS.State = dsInsert);
  FGrid.PressKey(VK_UP);
  AssertTrue('Up on a record nobody typed into: dropped', DS.State = dsBrowse);
  AssertEquals('no record added', CFixRowCount, FRows.DS.RecordCount);
  AssertEquals('back on the last record, not one above it', CFixRowCount, ID);
end;

procedure TDBGridEditTest.TestTypedAppendedRecordIsPostedByUp;
begin
  DS.Last;
  FGrid.PressKey(VK_DOWN);
  GoToCell('Name');
  FGrid.TypeChar('N');
  FGrid.SetEditorText('New');
  FGrid.PressKey(VK_UP);
  AssertTrue('typed into: posted', DS.State = dsBrowse);
  AssertEquals('one record more', CFixRowCount + 1, FRows.DS.RecordCount);
  AssertTrue('it is there', DS.Locate('Name', 'New', []));
end;

procedure TDBGridEditTest.TestDownInTheEditorAppends;
begin
  DS.Last;
  GoToCell('Name');
  FGrid.TypeChar('L');
  FGrid.SetEditorText('Last one');
  AssertTrue('the editor claims Down', FGrid.ChildArrow(VK_DOWN));
  AssertTrue('a new record appended', DS.State = dsInsert);
  AssertFalse('the editor closed', FGrid.EditorMode);
  { Reading the table drops the new record (nobody typed into it). }
  AssertEquals('the record left was posted', 'Last one', NameIn(CFixRowCount));
end;

procedure TDBGridEditTest.TestDisableInsertStopsTheAppend;
begin
  FGrid.Options := FGrid.Options + [dgDisableInsert];
  DS.Last;
  FGrid.PressKey(VK_DOWN);
  AssertTrue('no new record', DS.State = dsBrowse);
  AssertEquals('on the last one', CFixRowCount, ID);
  FGrid.PressKey(VK_INSERT);
  AssertTrue('Insert neither', DS.State = dsBrowse);
end;

procedure TDBGridEditTest.TestAReadOnlyGridDoesNotAppend;
begin
  FGrid.ReadOnly := True;
  DS.Last;
  FGrid.PressKey(VK_DOWN);
  AssertTrue('no new record', DS.State = dsBrowse);
  FGrid.ReadOnly := False;
  FGrid.Options := FGrid.Options - [dgEditing];
  FGrid.PressKey(VK_DOWN);
  AssertTrue('no new record without dgEditing', DS.State = dsBrowse);
end;

procedure TDBGridEditTest.TestInsertKeyInserts;
begin
  DS.MoveBy(2);
  AssertEquals('Insert consumed', 0, FGrid.PressKey(VK_INSERT));
  AssertTrue('a new record', DS.State = dsInsert);
  AssertEquals('on the row it was inserted at', 2, FGrid.Row);
  GoToCell('Name');
  FGrid.TypeChar('I');
  FGrid.SetEditorText('Inserted');
  FGrid.PressKey(VK_DOWN);
  AssertTrue('posted', DS.State = dsBrowse);
  AssertEquals('one more', CFixRowCount + 1, FRows.DS.RecordCount);
  { A pristine one inside the dataset: Down drops it. }
  FGrid.PressKey(VK_INSERT);
  AssertTrue('inserted again', DS.State = dsInsert);
  FGrid.PressKey(VK_DOWN);
  AssertTrue('Down dropped it', DS.State = dsBrowse);
  AssertEquals('still one more', CFixRowCount + 1, FRows.DS.RecordCount);
end;

procedure TDBGridEditTest.TestFocusLeavingDropsAPristineRecord;
begin
  DS.Last;
  FGrid.PressKey(VK_DOWN);
  AssertTrue('appended', DS.State = dsInsert);
  FGrid.Perform(CM_EXIT, 0, 0);
  AssertTrue('the focus left: dropped', DS.State = dsBrowse);
  AssertEquals('no record added', CFixRowCount, FRows.DS.RecordCount);
  FGrid.Options := FGrid.Options - [dgCancelOnExit];
  FGrid.PressKey(VK_DOWN);
  FGrid.Perform(CM_EXIT, 0, 0);
  AssertTrue('without dgCancelOnExit it stays', DS.State = dsInsert);
end;

{ ---------------------------------------------------------------------- deleting ----- }

procedure TDBGridEditTest.TestCtrlDelAsksFirst;
begin
  DS.Next;
  FGrid.ConfirmAnswer := False;
  FGrid.PressKey(VK_DELETE, [ssCtrl]);
  AssertEquals('asked', 1, FGrid.ConfirmCount);
  AssertEquals('"no": nothing deleted', CFixRowCount, FRows.DS.RecordCount);
  AssertEquals('still on it', 2, ID);
  FGrid.ConfirmAnswer := True;
  AssertEquals('consumed', 0, FGrid.PressKey(VK_DELETE, [ssCtrl]));
  AssertEquals('asked again', 2, FGrid.ConfirmCount);
  AssertEquals('"yes": deleted', CFixRowCount - 1, FRows.DS.RecordCount);
  AssertEquals('it is gone', '<none>', NameIn(2));
  FGrid.PressKey(VK_DELETE);
  AssertEquals('Del alone deletes nothing', CFixRowCount - 1, FRows.DS.RecordCount);
end;

procedure TDBGridEditTest.TestCtrlDelWithoutConfirmDelete;
begin
  FGrid.Options := FGrid.Options - [dgConfirmDelete];
  FGrid.ConfirmAnswer := False;
  FGrid.PressKey(VK_DELETE, [ssCtrl]);
  AssertEquals('not asked', 0, FGrid.ConfirmCount);
  AssertEquals('deleted', CFixRowCount - 1, FRows.DS.RecordCount);
end;

procedure TDBGridEditTest.TestDisableDeleteStopsCtrlDel;
begin
  FGrid.Options := FGrid.Options + [dgDisableDelete];
  FGrid.ConfirmAnswer := True;
  FGrid.PressKey(VK_DELETE, [ssCtrl]);
  AssertEquals('nothing deleted', CFixRowCount, FRows.DS.RecordCount);
  FGrid.Options := FGrid.Options - [dgDisableDelete];
  FGrid.ReadOnly := True;
  FGrid.PressKey(VK_DELETE, [ssCtrl]);
  AssertEquals('nor by a read-only grid', CFixRowCount, FRows.DS.RecordCount);
  AssertEquals('never asked', 0, FGrid.ConfirmCount);
end;

{ ---------------------------------------------------------------------- read-only ---- }

procedure TDBGridEditTest.TestReadOnlyGridAndOptions;
begin
  FGrid.ReadOnly := True;
  AssertCannotType('ReadOnly grid', 'Name');
  FGrid.ReadOnly := False;
  FGrid.Options := FGrid.Options - [dgEditing];
  AssertCannotType('no dgEditing', 'Name');
  FGrid.Options := FGrid.Options + [dgEditing];
  FGrid.TypeChar('o');
  AssertTrue('editable again', FGrid.EditorMode);
end;

procedure TDBGridEditTest.TestReadOnlyLinkAndRefusedEdit;
begin
  FGrid.DataLink.ReadOnly := True;
  AssertCannotType('a read-only data link', 'Name');
  FGrid.DataLink.ReadOnly := False;
  FRows.Src.AutoEdit := False;
  { The cell looks editable; the dataset refuses to edit, and that refusal is read-only. }
  AssertCannotType('a data source that does not AutoEdit', 'Name');
  GoToCell('Flag');
  FGrid.PressKey(VK_SPACE);
  AssertTrue('Space on a check box edits nothing either', DS.State = dsBrowse);
  AssertTrue('the flag unchanged', DS.FieldByName('Flag').AsBoolean);
  GoToCell('Name');
  FRows.Src.AutoEdit := True;
  FGrid.TypeChar('o');
  AssertTrue('editable again', FGrid.EditorMode);
end;

procedure TDBGridEditTest.TestReadOnlyFieldAndColumn;
begin
  DS.FieldByName('Name').ReadOnly := True;
  AssertCannotType('a read-only field', 'Name');
  DS.FieldByName('Name').ReadOnly := False;
  FGrid.Columns[ColOf('Name')].ReadOnly := True;
  AssertCannotType('a read-only column', 'Name');
  FGrid.Columns[ColOf('Name')].ReadOnly := False;
  FGrid.TypeChar('o');
  AssertTrue('editable again', FGrid.EditorMode);
end;

procedure TDBGridEditTest.TestComputedFieldsAreReadOnly;
begin
  BindKinds;
  AssertCannotType('an auto-increment field', 'Auto');
  AssertCannotType('a calculated field', 'Calc');
  FKinds.FieldByName('CityID').ReadOnly := True;
  AssertCannotType('a lookup whose key cannot change', 'City');
  FKinds.FieldByName('CityID').ReadOnly := False;
  GoToCell('City');
  FGrid.PressKey(VK_F2);
  AssertTrue('a lookup whose key can change edits', FGrid.EditorMode);
  AssertTrue('as a pick list', FGrid.EditKind(ColOf('City'), FGrid.Row) = gekPickList);
end;

procedure TDBGridEditTest.TestMemoEditsOnlyAsText;
begin
  AssertCannotType('a memo showing (MEMO)', 'Note');
  FGrid.Options := FGrid.Options + [dgDisplayMemoText];
  GoToCell('Note');
  FGrid.PressKey(VK_F2);
  AssertTrue('a memo showing its text edits', FGrid.EditorMode);
  AssertEquals('its content', 'Note 01', FGrid.EditorText);
  FGrid.SetEditorText('Changed note');
  FGrid.PressKey(VK_DOWN);
  AssertEquals('written as its content', 'Changed note', ValueIn(FRows.DS, 'ID', 1, 'Note'));
end;

{ ---------------------------------------------------- check boxes, lookups, masks ----- }

procedure TDBGridEditTest.TestCheckBoxClickAndSpaceWriteTheBoolean;
var
  flag: TField;
  col: Integer;
begin
  flag := DS.FieldByName('Flag');
  col := ColOf('Flag');
  AssertTrue('record 1 is flagged', flag.AsBoolean);
  FGrid.ClickCheckBox(col, 0);
  AssertTrue('the click edits the record', DS.State = dsEdit);
  AssertFalse('unchecked: False', flag.AsBoolean);
  AssertFalse('False, not NULL', flag.IsNull);
  AssertEquals('Space consumed', 0, FGrid.PressKey(VK_SPACE));
  AssertTrue('Space: True again', flag.AsBoolean);
  FGrid.PressKey(VK_SPACE);
  FGrid.PressKey(VK_DOWN);
  AssertEquals('posted False', 'False', ValueIn(FRows.DS, 'ID', 1, 'Flag'));
  AssertEquals('on the next record', 2, ID);
  FGrid.ClickCheckBox(col, 1);
  AssertTrue('record 2 (not flagged) checked', flag.AsBoolean);
end;

procedure TDBGridEditTest.TestCheckBoxOfAWordField;
var
  c: TTyDBGridColumn;
  flag: TField;
begin
  c := FGrid.Columns.Add;
  c.FieldName := 'Flag';
  c.EditorKind := gekCheckBox;
  c.ValueChecked := 'Y';
  c.ValueUnchecked := 'N';
  FGrid.DataSource := FPeople.Src;
  flag := DS.FieldByName('Flag');
  AssertEquals('row 1 is Y', 'Y', flag.AsString);
  AssertTrue('drawn checked', FGrid.CellCheckState(0, 0) = cbChecked);
  FGrid.Col := 0;
  FGrid.PressKey(VK_SPACE);
  AssertEquals('Space writes the unchecked word', 'N', flag.AsString);
  FGrid.ClickCheckBox(0, 0);
  AssertEquals('a click the checked word', 'Y', flag.AsString);
end;

procedure TDBGridEditTest.TestReadOnlyCheckBoxDoesNotToggle;
var
  flag: TField;
begin
  flag := DS.FieldByName('Flag');
  flag.ReadOnly := True;
  AssertTrue('still drawn as a check box', FGrid.EditKind(ColOf('Flag'), 0) = gekCheckBox);
  FGrid.ClickCheckBox(ColOf('Flag'), 0);
  FGrid.PressKey(VK_SPACE);
  AssertTrue('unchanged', flag.AsBoolean);
  AssertTrue('never edited', DS.State = dsBrowse);
end;

procedure TDBGridEditTest.TestLookupPicksFromItsDataSetAndWritesTheKey;
var
  items: TStrings;
begin
  BindKinds;
  AssertEquals('record 1 is in Tokyo', 'Tokyo', FKinds.FieldByName('City').AsString);
  GoToCell('City');
  FGrid.PressKey(VK_F2);
  AssertTrue('a pick list', FGrid.EditorMode);
  items := FGrid.PickEditorItems;
  AssertEquals('the lookup table''s three cities', 3, items.Count);
  AssertEquals('in its order', 'Paris,Tokyo,Lima', items.CommaText);
  AssertEquals('on the current one', 1, FGrid.PickEditorIndex);
  AssertEquals('the lookup table left where it was', 1, FPeople.Cities.RecNo);
  FGrid.SetPickEditorIndex(2);
  FGrid.EndEdit(True);
  AssertEquals('the key field written', 3, FKinds.FieldByName('CityID').AsInteger);
  AssertEquals('the cell shows the pick', 'Lima', FGrid.Cell(ColOf('City'), FGrid.Row));
  FGrid.PressKey(VK_DOWN);
  AssertEquals('posted', '3', ValueIn(FKinds, 'Name', 'One', 'CityID'));
end;

procedure TDBGridEditTest.TestUpDownInAClosedPickListMoveTheRecord;
begin
  { #59 hands a closed pick list's Up/Down to the grid; here that move is the dataset's. }
  BindKinds;
  GoToCell('City');
  FGrid.PressKey(VK_F2);
  AssertTrue('a pick list', FGrid.EditorMode);
  AssertEquals('on the first record', 1, FKinds.RecNo);
  FGrid.PressKeyInPickList(VK_DOWN);
  AssertEquals('Down moved the dataset', 2, FKinds.RecNo);
  AssertEquals('the grid row follows the record', 1, FGrid.Row);
  AssertEquals('the value under the key left alone', '2', ValueIn(FKinds, 'Name', 'One', 'CityID'));
  FGrid.PressKey(VK_F2);
  FGrid.PressKeyInPickList(VK_UP);
  AssertEquals('Up moved it back', 1, FKinds.RecNo);
  AssertEquals('the row too', 0, FGrid.Row);
  AssertEquals('that value left alone too', '1', ValueIn(FKinds, 'Name', 'Two', 'CityID'));
end;

{ #69 in a DB grid: a value the mask is not filled with is not saved -- and a post (the
  navigator's, or code's) does not save the record without it either. It stops, with the
  mask's own error, the record in edit and the editor open; a filled value then posts. }
procedure TDBGridEditTest.TestAnUnfilledMaskStopsThePost;
var
  raised: Boolean;
begin
  DS.FieldByName('Name').EditMask := '>LLLL;1;_';
  GoToCell('Name');
  FGrid.PressKey(VK_F2);
  AssertTrue('the mask editor', FGrid.MaskEditorShown);
  FGrid.SetMaskEditorText('AB');
  AssertTrue('editing', DS.State = dsEdit);
  raised := False;
  try
    DS.Post;
  except
    on E: Exception do raised := not (E is EAbort);
  end;
  AssertTrue('the post was stopped, with the mask''s error', raised);
  AssertTrue('the record still in edit', DS.State = dsEdit);
  AssertTrue('the editor still open', FGrid.EditorMode);
  AssertEquals('the half value not written', FixRowName(1), DS.FieldByName('Name').AsString);
  FGrid.SetMaskEditorText('ABCD');
  DS.Post;
  AssertTrue('a filled value posts', DS.State = dsBrowse);
  AssertEquals('and is saved', 'ABCD', NameIn(1));
end;

procedure TDBGridEditTest.TestEditMaskIsTheField;
begin
  DS.FieldByName('Name').EditMask := '>LLLL;1;_';
  GoToCell('Name');
  AssertTrue('a mask: the mask editor', FGrid.EditKind(ColOf('Name'), 0) = gekMask);
  FGrid.PressKey(VK_F2);
  AssertTrue('it opened', FGrid.MaskEditorShown);
  AssertEquals('the field''s mask', '>LLLL;1;_', FGrid.MaskOfEditor);
  FGrid.EndEdit(False);
  FGrid.OnFieldEditMask := @MaskForName;
  FGrid.PressKey(VK_F2);
  AssertTrue('the event was asked', FMaskAsked > 0);
  AssertEquals('the event''s mask', '>LLL;1;_', FGrid.MaskOfEditor);
  FGrid.EndEdit(False);
  { A field without a mask, given one by the event. }
  DS.FieldByName('Name').EditMask := '';
  AssertTrue('the current cell asks the event', FGrid.EditKind(ColOf('Name'), 0) = gekMask);
  FGrid.OnFieldEditMask := nil;
  AssertTrue('no mask: text', FGrid.EditKind(ColOf('Name'), 0) = gekText);
end;

{ ---------------------------------------------------------------------- refusals ----- }

procedure TDBGridEditTest.TestFieldRefusalKeepsTheEditor;
var
  raised: Boolean;
begin
  DS.FieldByName('Name').OnValidate := @RefuseBad;
  GoToCell('Name');
  FGrid.TypeChar('b');
  FGrid.SetEditorText('bad');
  raised := False;
  try
    FGrid.PressKeyInEditor(VK_RETURN);
  except
    on E: EDatabaseError do raised := True;
  end;
  AssertTrue('the field''s exception reaches the caller', raised);
  AssertTrue('the editor is open again', FGrid.EditorMode);
  AssertEquals('with what the user typed', 'bad', FGrid.EditorText);
  AssertEquals('on its cell', ColOf('Name'), FGrid.Col);
  AssertEquals('on its record', 1, ID);
  AssertEquals('the field keeps its value', FixRowName(1), NameOf);
  raised := False;
  try
    FGrid.PressKey(VK_DOWN);
  except
    on E: EDatabaseError do raised := True;
  end;
  AssertTrue('Down refused too', raised);
  AssertEquals('Down did not leave the record', 1, ID);
  AssertTrue('the editor still open', FGrid.EditorMode);
  AssertEquals('still the text', 'bad', FGrid.EditorText);
  FGrid.SetEditorText('good');
  FGrid.PressKeyInEditor(VK_RETURN);
  AssertEquals('a good value goes in', 'good', NameOf);
end;

procedure TDBGridEditTest.TestPostRefusalKeepsTheEditor;
var
  raised: Boolean;
begin
  FRows.DS.BeforePost := @RefuseBadPost;
  GoToCell('Name');
  FGrid.TypeChar('b');
  FGrid.SetEditorText('bad');
  raised := False;
  try
    FGrid.ChildArrow(VK_DOWN);
  except
    on E: EDatabaseError do raised := True;
  end;
  AssertTrue('the post''s exception reaches the caller', raised);
  AssertEquals('the record not left', 1, ID);
  AssertTrue('still being edited', DS.State = dsEdit);
  AssertTrue('the editor is open again', FGrid.EditorMode);
  AssertEquals('with what the user typed', 'bad', FGrid.EditorText);
  AssertEquals('on its cell', ColOf('Name'), FGrid.Col);
  FRows.DS.BeforePost := nil;
end;

{ ============================================================= TDBGridTypedTextTest ===== }

type
  { Counts how often it is asked for a bookmark, or has none to give, and how often to compare two.
    It does not follow those: the record of one may be gone. }
  TBookmarkSpyDataSet = class(TBufDataset)
  protected
    procedure GetBookmarkData(Buffer: TRecordBuffer; Data: Pointer); override;
  public
    Asked: Integer;
    Compared: Integer;
    procedure HaveNoBookmarks;
    function CompareBookmarks(Bookmark1, Bookmark2: TBookmark): Longint; override;
  end;

  TAlwaysCrack = class(TTyDBGrid);

procedure TBookmarkSpyDataSet.HaveNoBookmarks;
begin
  BookmarkSize := 0;
end;

function TBookmarkSpyDataSet.CompareBookmarks(Bookmark1, Bookmark2: TBookmark): Longint;
begin
  Inc(Compared);
  Result := 1;
end;

procedure TBookmarkSpyDataSet.GetBookmarkData(Buffer: TRecordBuffer; Data: Pointer);
begin
  Inc(Asked);
  if BookmarkSize > 0 then inherited GetBookmarkData(Buffer, Data);
end;

procedure TDBGridTypedTextTest.SetUp;
begin
  NeedDBWidgetSet;
  FNoNames := False;
  FGoOn := False;
  FNext := nil;
  Show(NewRows);
end;

procedure TDBGridTypedTextTest.TearDown;
begin
  FreeAndNil(FRoom);
  FreeAndNil(FForm);
  FGrid := nil;
  FreeAndNil(FSrc);
  FreeAndNil(FData);
end;

procedure TDBGridTypedTextTest.Show(AData: TDataSet);
begin
  TearDown;
  FData := AData;
  FSrc := TDataSource.Create(nil);
  FSrc.DataSet := FData;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 600, 500);
  FGrid := TDBGridProbe.Create(FForm);
  FGrid.Font.PixelsPerInch := 96;
  FGrid.Parent := FForm;
  FGrid.DefaultRowHeight := 20;
  FGrid.SetBounds(0, 0, 500, 300);
  FGrid.DataSource := FSrc;
end;

function TDBGridTypedTextTest.NewRows: TBufDataset;
begin
  Result := TBufDataset.Create(nil);
  FillRowsTable(Result);
  if not FNoNames then Exit;
  while not Result.EOF do
  begin
    Result.Edit;
    Result.FieldByName('Name').Clear;
    Result.Post;
    Result.Next;
  end;
  Result.First;
end;

function TDBGridTypedTextTest.NewTable: TDbMemDataset;
var
  r: Integer;
begin
  Result := TDbMemDataset.Create(nil);
  Result.FieldDefs.Add('ID', ftInteger);
  Result.FieldDefs.Add('Name', ftString, 20);
  Result.FieldDefs.Add('Amount', ftFloat);
  Result.FieldDefs.Add('Kind', ftString, 20);
  Result.FieldDefs.Add('Phone', ftString, 20);
  Result.FieldDefs.Add('Fax', ftString, 20);
  Result.CreateTable;
  Result.Open;
  for r := 1 to CFixRowCount do
    Result.AppendRecord([r, FixRowName(r), FixRowAmount(r), 'one kind']);
  Result.First;
end;

function TDBGridTypedTextTest.ID: Integer;
begin
  Result := FData.FieldByName('ID').AsInteger;
end;

function TDBGridTypedTextTest.NameCol: Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to FGrid.Columns.Count - 1 do
    if SameText(FGrid.Columns[i].FieldName, 'Name') then Result := i;
  AssertTrue('setup: the column of the names', Result >= 0);
end;

procedure TDBGridTypedTextTest.PaintNow;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.SetSize(FGrid.Width, FGrid.Height);
    TPaintCrack(TCustomControl(FGrid)).PaintWindow(bmp.Canvas.Handle);
  finally
    bmp.Free;
  end;
end;

procedure TDBGridTypedTextTest.TypeIn(const AText: string);
begin
  FGrid.Col := NameCol;
  AssertTrue('setup: editing', FGrid.BeginEdit);
  FGrid.SetEditorText(AText);
  AssertTrue('setup: the record is in edit', FData.State in dsEditModes);
end;

function TDBGridTypedTextTest.TypeInRow(ARow: Integer): Integer;
begin
  FData.First;
  FData.MoveBy(19);
  AssertEquals('setup: the window has moved down', FGrid.RowCount - 1, FGrid.Row);
  FData.MoveBy(ARow - FGrid.Row);
  AssertEquals('setup: the row', ARow, FGrid.Row);
  Result := ID;
  TypeIn;
end;

procedure TDBGridTypedTextTest.MoveTheData(AMove: TJobMove);
var
  was: Integer;
begin
  was := ID;
  case AMove of
    jmNext:        FData.Next;
    jmPrior:       FData.Prior;
    jmOn3:         FData.MoveBy(3);
    jmBack3:       FData.MoveBy(-3);
    jmFirst:       FData.First;
    jmLast:        FData.Last;
    jmLocateNext:  FData.Locate('ID', was + 1, []);
    jmLocatePrior: FData.Locate('ID', was - 1, []);
    jmLocateFar:   FData.Locate('ID', 38, []);
    jmRecNo:       FData.RecNo := was + 1;
    jmDelete:      FData.Delete;
    jmInsert:      FData.Insert;
    jmAppend:      FData.Append;
  end;
end;

procedure TDBGridTypedTextTest.SizeTheGrid(ASize: TJobSize);
begin
  case ASize of
    jsSmaller: FGrid.Height := 180;
    jsLarger:  FGrid.Height := 420;
    jsScaled:  FGrid.Font.PixelsPerInch := 144;
  end;
end;

procedure TDBGridTypedTextTest.EndTheEdit(AEnd: TJobEnd);
begin
  if (AEnd = jeFocusLeaves) and (FGrid.InplaceEditor <> nil) then
    FGrid.InplaceEditor.Perform(CM_EXIT, 0, 0)
  else
    FGrid.TryEndEdit(True);
end;

function TDBGridTypedTextTest.NameOfRecord(AID: Integer): string;
begin
  AssertTrue(Format('record %d is there', [AID]), FData.Locate('ID', AID, []));
  Result := FData.FieldByName('Name').AsString;
end;

function TDBGridTypedTextTest.Strays(AMine: Integer): string;
var
  n, own: string;
begin
  Result := '';
  FSrc.DataSet := nil;
  if FData.State in dsEditModes then FData.Post;
  FData.First;
  while not FData.EOF do
  begin
    n := FData.FieldByName('Name').AsString;
    if (ID in [1..CFixRowCount]) and not FNoNames then own := FixRowName(ID) else own := '';
    if (n <> own) and not ((ID = AMine) and (n = 'typed')) then
      Result := Result + Format(' %d has "%s"', [ID, n]);
    FData.Next;
  end;
end;

{ Every way of moving on, from the first row of the window, one in the middle and the last one --
  with and without the next record put in edit, the window left as it is or sized meanwhile,
  painted or not, the edit ended by code, by the focus or after the controls are enabled again,
  the names all different or all empty.
  Breaks when the current record is taken for the one the text was typed in: its row is the same
  one when the window has moved over the records. }
procedure TDBGridTypedTextTest.TestTheRecordTheJobMovedTo;
var
  way, mine, n, bad: Integer;
  mv: TJobMove;
  sz: TJobSize;
  put: Boolean;
  how: TJobEnd;
  wrong, list, what: string;
begin
  n := 0;
  bad := 0;
  list := '';
  for way := 0 to 2 do
    for mv := Low(TJobMove) to High(TJobMove) do
      for sz := Low(TJobSize) to High(TJobSize) do
        for put := False to True do
        begin
          { these two go round, so that each meets each of the others }
          how := TJobEnd((n + Ord(mv)) mod 3);
          FNoNames := Odd(n + way);
          Inc(n);
          Show(NewRows);
          mine := TypeInRow(way * (FGrid.RowCount - 1) div 2);
          wrong := '';
          FData.DisableControls;
          try
            try
              MoveTheData(mv);
              if put and not (FData.State in dsEditModes) then FData.Edit;
              SizeTheGrid(sz);
              if Odd(n div 2) then PaintNow;
              if how <> jeControlsOn then EndTheEdit(how);
            except
              on E: Exception do wrong := ' ' + E.ClassName + ': ' + E.Message;
            end;
          finally
            FData.EnableControls;
          end;
          if how = jeControlsOn then EndTheEdit(how);
          wrong := wrong + Strays(mine);
          if wrong = '' then Continue;
          Inc(bad);
          WriteStr(what, mv, ' ', sz, ' ', put, ' ', how);
          if bad <= 6 then list := list + LineEnding + Format('typed in %d (row %d), %s:%s',
            [mine, way, what, wrong]);
        end;
  AssertEquals(Format('of %d%s', [n, list]), 0, bad);
end;

procedure TDBGridTypedTextTest.TestTheStepsOfTheReport;
var
  mine: Integer;
begin
  mine := TypeInRow(FGrid.RowCount - 1);
  FData.DisableControls;
  try
    FData.Next;
    FData.Edit;
    EndTheEdit(jeFocusLeaves);
    FData.Post;
  finally
    FData.EnableControls;
  end;
  AssertEquals('the record the job was on', mine + 1, ID);
  AssertEquals('has its own text', '', Strays(mine));
end;

{ A block read (BlockReadSize) tells nobody anything, and after it only that the dataset browses.
  The controls were never disabled. }
procedure TDBGridTypedTextTest.TestABlockRead;
var
  way, mine: Integer;
begin
  for way := 0 to 2 do
  begin
    Show(NewRows);
    if way = 2 then
    begin
      FData.Append;
      FData.FieldByName('ID').AsInteger := 100;
      mine := 100;
      TypeIn;
    end
    else
      mine := TypeInRow(FGrid.RowCount - 1);
    FData.BlockReadSize := 1;
    if way = 2 then FData.First else FData.Next;
    if way = 1 then FData.Prior;
    FData.BlockReadSize := 0;
    AssertTrue('setup: still editing', FGrid.Editing);
    EndTheEdit(jeCommit);
    if way = 1 then
      AssertEquals('back on its record', 'typed', FData.FieldByName('Name').AsString);
    AssertEquals(Format('way %d', [way]), '', Strays(mine));
  end;
end;

{ The window is made smaller, and the edit goes along with its record in it (#756): not with the
  one the job is on. }
procedure TDBGridTypedTextTest.TestTheEditDoesNotGoToAnotherRecord;
var
  mine: Integer;
begin
  mine := TypeInRow(FGrid.RowCount - 1);
  FData.DisableControls;
  try
    FData.Next;
    SizeTheGrid(jsSmaller);
    AssertEquals('setup: on its row', FGrid.DataLink.ActiveRecord, FGrid.Row);
    AssertFalse('no editor there', FGrid.Editing);
  finally
    FData.EnableControls;
  end;
  AssertEquals('nowhere else', '', Strays(mine));
end;

{ The editor dgAlwaysShowEditor keeps open leaves the record browsing until the first change --
  which does not put the record in edit that the job is on by then. }
procedure TDBGridTypedTextTest.TestTheFirstCharacterTypedAfterTheMove;
var
  mine: Integer;
begin
  FData.First;
  FData.MoveBy(19);
  mine := ID;
  AssertEquals('setup: the last row', FGrid.RowCount - 1, FGrid.Row);
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  FGrid.Col := NameCol;
  TAlwaysCrack(TTyDBGrid(FGrid)).ShowAlwaysShownEditor(True);
  AssertTrue('setup: an editor', FGrid.Editing);
  AssertTrue('setup: only looking', FData.State = dsBrowse);
  FData.DisableControls;
  try
    FData.Next;
    FGrid.SetEditorText('typed');
    AssertTrue('the job''s record is not put in edit', FData.State = dsBrowse);
    EndTheEdit(jeCommit);
  finally
    FData.EnableControls;
  end;
  AssertEquals('and has its own text', '', Strays(mine));
end;

{ A new record has nothing of its own to be told by until it is posted. But another one shows: a
  record was posted, or what had been written in it is gone. Nor is it the one it was put before. }
procedure TDBGridTypedTextTest.TestANewRecordIsNotTheOneBefore;
var
  way: Integer;
  what: string;
begin
  FNoNames := True;
  for way := 0 to 7 do
  begin
    Show(NewRows);
    FData.RecNo := 20;
    if Odd(way) then FData.Insert else FData.Append;
    FData.FieldByName('ID').AsInteger := 100;
    TypeIn;
    FData.DisableControls;
    try
      if way and 2 = 0 then FData.Cancel else FData.Post;
      if way = 1 then
      begin
        AssertEquals('setup: the one it was put before', 20, ID);
        FData.Edit;
        EndTheEdit(jeCommit);
      end;
      if Odd(way) then FData.Insert else FData.Append;
      { the columns are read again: all the grid hears when the controls are on again }
      if way and 4 <> 0 then FData.FieldByName('Note').DisplayLabel := 'More'
      else EndTheEdit(jeCommit);
    finally
      FData.EnableControls;
    end;
    AssertFalse(Format('way %d: its editor is gone', [way]), FGrid.Editing);
    AssertTrue('setup: another new one', FData.State = dsInsert);
    FData.FieldByName('ID').AsInteger := 101;
    WriteStr(what, 'way ', way, ':');
    AssertEquals(what, what, what + Strays(100));
  end;
end;

{ A job that adds records: the first Append posted what the user was typing, and there is one record
  more. The next one has another row when there is room for both in the window. What it holds tells
  as long as the job has not written to it, and after that a value that is gone. }
procedure TDBGridTypedTextTest.TestANewRecordAfterAPost;
var
  way, i: Integer;
begin
  FNoNames := True;
  for way := 0 to 2 do
  begin
    Show(NewRows);
    FData.First;
    for i := 1 to CFixRowCount - 5 do FData.Delete;
    AssertTrue('setup: there is room', FData.RecordCount < FGrid.DataLink.BufferCount - 2);
    if way = 1 then FData.Append else FData.Insert;
    if way = 1 then FData.FieldByName('ID').AsInteger := 100;
    TypeIn;
    FData.DisableControls;
    try
      FData.Post;
      if way = 2 then FData.Last;
      FData.Append;
      if way > 0 then FData.FieldByName('ID').AsInteger := 101;
      EndTheEdit(jeCommit);
      AssertEquals(Format('room, way %d', [way]), '', FData.FieldByName('Name').AsString);
    finally
      FData.EnableControls;
    end;
  end;
  for way := 0 to 2 do
  begin
    Show(NewRows);
    FData.Append;
    if way < 2 then FData.FieldByName('ID').AsInteger := 100;
    if way = 1 then FData.FieldByName('Amount').AsFloat := 1;
    TypeIn;
    FData.DisableControls;
    try
      FData.Post;
      FData.Append;
      { of two values one is gone; or there were none, and the job writes the field of the text }
      if way = 1 then FData.FieldByName('ID').AsInteger := 101;
      if way = 2 then FData.FieldByName('Name').AsString := 'by code';
      EndTheEdit(jeCommit);
      AssertTrue(Format('no room, way %d', [way]), FData.FieldByName('Name').AsString <> 'typed');
    finally
      FData.EnableControls;
    end;
    if way = 0 then AssertEquals('nowhere else', '', Strays(100));
  end;
end;

{ NOT what is wanted: here the text goes to the wrong record, the one the job adds after it has
  posted the user's. It holds nothing that tells it from that: both are blank, or the job has
  written to it, as a button that saves may have done, with a record that others added meanwhile
  (#761). This is the price of not losing the text there (TestMoreRecordsAreNoMove). Should these go
  red because the text goes nowhere now, all the better. }
procedure TDBGridTypedTextTest.TestThePriceTheJobsNewRecordGetsTheText;
var
  way: Integer;
begin
  for way := 0 to 2 do
  begin
    Show(NewRows);
    FData.Append;
    if way = 2 then FData.FieldByName('ID').AsInteger := 100;
    TypeIn;
    FData.DisableControls;
    try
      FData.Post;
      FData.Append;
      if way > 0 then FData.FieldByName('ID').AsInteger := 101;
      EndTheEdit(jeCommit);
      AssertEquals(Format('way %d', [way]), 'typed', FData.FieldByName('Name').AsString);
    finally
      FData.EnableControls;
    end;
  end;
end;

{ As ever: the user leaves the cell, in a new record or another, and it is saved wherever the record
  is in the window by then. So it is by a button, when the record is not a new one. }
procedure TDBGridTypedTextTest.TestMoreRecordsAndAnotherRow;
var
  way: Integer;
  what: string;
  room: TDataLink;
  data: TDbPacketDataset;
begin
  room := TDataLink.Create;
  try
    for way := 0 to 2 do
    begin
      what := Format('way %d', [way]);
      room.DataSource := nil;
      data := TDbPacketDataset.Create(nil);
      data.FieldDefs.Add('ID', ftInteger);
      data.FieldDefs.Add('Name', ftString, 20);
      data.Total := 90;
      data.PacketRecords := 10;
      data.Open;
      Show(data);
      room.BufferCount := 60;
      room.DataSource := FSrc;
      data.MoveBy(45);
      data.MoveBy(-4);
      if way = 0 then data.Insert else data.Edit;
      TypeIn;
      { another grid gets larger and small again: more are read, and the record has another row }
      room.BufferCount := 85;
      AssertTrue(what + ': setup: more were read', data.RecordCount > 80);
      room.BufferCount := 5;
      AssertTrue(what + ': setup: another row', FGrid.DataLink.ActiveRecord <> FGrid.Row);
      if way = 2 then data.DisableControls;
      try
        EndTheEdit(jeCommit);
        AssertEquals(what, 'typed', data.FieldByName('Name').AsString);
        data.Post;
      finally
        if way = 2 then data.EnableControls;
      end;
    end;
  finally
    room.Free;
  end;
end;

{ A query has read more records, as a control got room for them, or a colleague has added one to a
  shared table: a button that ends the edit and posts saves the text all the same. }
procedure TDBGridTypedTextTest.TestMoreRecordsAreNoMove;
var
  way, had: Integer;
  what: string;
  writes: Boolean;
  room: TDataLink;
  data: TDbPacketDataset;
begin
  room := TDataLink.Create;
  try
    for writes := False to True do
    for way := 0 to 3 do
    begin
      room.DataSource := nil;
      data := TDbPacketDataset.Create(nil);
      data.FieldDefs.Add('ID', ftInteger);
      data.FieldDefs.Add('Name', ftString, 20);
      data.Total := 90;
      data.PacketRecords := 10;
      data.Open;
      Show(data);
      FNumber := 99;
      if Odd(way) then data.OnNewRecord := @NumberIt;
      room.BufferCount := 5;
      room.DataSource := FSrc;
      WriteStr(what, 'way ', way, ', the button writes ', writes);
      data.MoveBy(2);
      if way < 2 then data.Insert else data.Edit;
      TypeIn;
      had := data.RecordCount;
      room.BufferCount := 60;
      AssertTrue(what + ': setup: more were read', data.RecordCount > had);
      data.DisableControls;
      try
        if writes then data.FieldByName('ID').AsInteger := 57;
        EndTheEdit(jeCommit);
        AssertEquals(what, 'typed', data.FieldByName('Name').AsString);
        data.Post;
      finally
        data.EnableControls;
      end;
    end;
  finally
    room.Free;
  end;
end;

procedure TDBGridTypedTextTest.NumberIt(DataSet: TDataSet);
begin
  Inc(FNumber);
  DataSet.FieldByName('ID').AsInteger := FNumber;
end;

{ Nothing is written yet in either of the two, and none was posted: what they were made with
  (OnNewRecord) is not the same. Nor is the place, when they are put into the table. }
procedure TDBGridTypedTextTest.TestANewRecordWithAnotherNumber;
var
  way: Integer;
begin
  for way := 0 to 3 do
  begin
    Show(NewRows);
    FNumber := 99;
    if way < 2 then FData.OnNewRecord := @NumberIt;
    FData.RecNo := 20;
    if Odd(way) or (way = 2) then FData.Insert else FData.Append;
    TypeIn;
    FData.DisableControls;
    try
      FData.Cancel;
      if way >= 2 then FData.RecNo := 10;
      if way = 0 then FData.Append else FData.Insert;
      EndTheEdit(jeCommit);
      AssertTrue('setup: another new one', FData.State = dsInsert);
      AssertEquals(Format('way %d', [way]), '', FData.FieldByName('Name').AsString);
    finally
      FData.EnableControls;
    end;
    FData.Cancel;
  end;
end;

{ A bookmark can be the place of a record in the table. Another record may be there now: the one
  after a deleted one, or one of a table that was filled again. Neither is the one that was edited
  because code has written to it. }
procedure TDBGridTypedTextTest.TestAnotherRecordUnderTheSameBookmark;
var
  way, i, r, n: Integer;
  mem: TMemDataset;
begin
  for way := 0 to 3 do
  begin
    mem := NewTable;
    Show(mem);
    TypeInRow(5);
    i := mem.RecNo;
    mem.DisableControls;
    try
      if way in [0, 3] then
      begin
        mem.Cancel;
        mem.Delete;
        if way = 3 then
        begin
          mem.AppendRecord([99, 'Other']);     { as many as before }
          mem.RecNo := i;
        end;
      end
      else
      begin
        mem.Cancel;
        mem.Clear(False);
        n := 30;
        if way = 2 then n := CFixRowCount;   { as many as before }
        for r := 1 to n do mem.AppendRecord([r, 'Other', FixRowAmount(r), 'one kind']);
        mem.RecNo := i;
      end;
      mem.Edit;
      if way = 3 then mem.FieldByName('Name').AsString := 'by code';
      EndTheEdit(jeCommit);
      AssertTrue(Format('way %d: %s has another''s text', [way, mem.FieldByName('ID').AsString]),
        mem.FieldByName('Name').AsString <> 'typed');
    finally
      mem.EnableControls;
    end;
  end;
end;

{ A dataset opened while its controls are disabled tells the grid only that its fields may be
  others, and the editor of a grid stays open when they are just shown another way. The bookmark
  the grid has is of a record that is gone: not one to have compared, that follows its pointer. }
procedure TDBGridTypedTextTest.TestOpenedAgainMeanwhile;
var
  way, mine: Integer;
  data: TBookmarkSpyDataSet;
  rows: TBufDataset;
  saved: TMemoryStream;

  procedure AddField(AClass: TFieldClass; const AName: string);
  var
    f: TField;
  begin
    f := AClass.Create(data);
    f.FieldName := AName;
    if f is TStringField then f.Size := 20;
    f.DataSet := data;
  end;

begin
  for way := 0 to 3 do
  begin
    saved := TMemoryStream.Create;
    try
      rows := NewRows;
      try
        rows.MergeChangeLog;
        rows.SaveToStream(saved);
      finally
        rows.Free;
      end;
      data := TBookmarkSpyDataSet.Create(nil);
      { fields of the application's own, or those the table makes each time it opens }
      if way < 2 then
      begin
        AddField(TLongintField, 'ID');
        AddField(TStringField, 'Name');
        AddField(TFloatField, 'Amount');
        AddField(TBooleanField, 'Flag');
        AddField(TMemoField, 'Note');
      end;
      saved.Position := 0;
      data.LoadFromStream(saved);
      Show(data);
      mine := TypeInRow(FGrid.RowCount - 1);
      data.DisableControls;
      try
        data.Close;
        saved.Position := 0;
        data.LoadFromStream(saved);
        data.MoveBy(mine);
        data.Edit;
        if not Odd(way) then EndTheEdit(jeCommit);
      finally
        data.EnableControls;
      end;
      AssertFalse(Format('way %d: its editor is gone', [way]), FGrid.Editing);
      AssertEquals(Format('way %d: nothing compared', [way]), 0, data.Compared);
      AssertEquals(Format('way %d', [way]), '', Strays(mine));
    finally
      saved.Free;
    end;
  end;
end;

{ Its record is gone, and another control, which is told of it first, ends the edit: the grid has not
  been told, and its bookmark is a pointer to that record. }
procedure TDBGridTypedTextTest.TestItsRecordIsGoneAndNobodyTold;
var
  way: Integer;
  data: TBookmarkSpyDataSet;
  first: TTyDBEdit;
  own: string;
begin
  for way := 0 to 1 do
  begin
    data := TBookmarkSpyDataSet.Create(nil);
    FillRowsTable(data);
    data.MergeChangeLog;
    data.AppendRecord([100, 'New']);
    Show(data);
    FGrid.DataSource := nil;
    first := TTyDBEdit.Create(FForm);
    first.Parent := FForm;
    first.DataField := 'Name';
    first.DataSource := FSrc;
    FGrid.DataSource := FSrc;
    if way = 1 then data.RecNo := 20;
    TypeIn;
    first.OnChange := @EndItNow;
    data.DisableControls;
    try
      if way = 0 then data.CancelUpdates else data.Delete;
      data.RecNo := 5;
      data.Edit;
      own := FixRowName(5);
    finally
      data.EnableControls;
    end;
    first.OnChange := nil;
    AssertEquals(Format('way %d: nothing compared', [way]), 0, data.Compared);
    AssertEquals(Format('way %d', [way]), own, data.FieldByName('Name').AsString);
  end;
end;

procedure TDBGridTypedTextTest.EndItNow(Sender: TObject);
begin
  EndTheEdit(jeCommit);
end;

procedure TDBGridTypedTextTest.TestClosedMeanwhile;
begin
  TypeInRow(3);
  FData.DisableControls;
  try
    FData.Close;
    EndTheEdit(jeCommit);
  finally
    FData.EnableControls;
  end;
  AssertFalse('the edit is over', FGrid.Editing);
  AssertFalse('nothing opened the table', FData.Active);
end;

{ Some datasets free the fields they made when they close, and make others when they open: this
  one, or a query. The columns kept the freed ones until the controls were enabled. }
procedure TDBGridTypedTextTest.TestItsFieldsAreFreedMeanwhile;
var
  way, r: Integer;
  mem: TMemDataset;
begin
  for way := 0 to 2 do
  begin
    mem := NewTable;
    Show(mem);
    r := TypeInRow(FGrid.RowCount - 1);
    mem.DisableControls;
    try
      mem.Close;
      AssertNull(Format('way %d: the column has none', [way]), FGrid.Columns[NameCol].Field);
      mem.Open;
      mem.MoveBy(r);
      mem.Edit;
      case way of
        1: EndTheEdit(jeCommit);
        2: PaintNow;
      end;
    finally
      mem.EnableControls;
    end;
    EndTheEdit(jeCommit);
    AssertFalse(Format('way %d: the edit is over', [way]), FGrid.Editing);
    AssertSame(Format('way %d: its new field', [way]), mem.FieldByName('Name'),
      FGrid.Columns[NameCol].Field);
    AssertEquals(Format('way %d', [way]), '', Strays(r));
  end;
end;

procedure TDBGridTypedTextTest.EditedGoesOn(Sender: TObject; ACol, ARow: Integer;
  const AOldText, ANewText: string; var AAccept: Boolean);
begin
  if FNext <> nil then
    FSrc.DataSet := FNext
  else if FGoOn then
    FData.Next
  else
    FData.Delete;
end;

{ The controls are on here: the grid is told of the move, but between the end of the edit and the
  writing of its text. }
procedure TDBGridTypedTextTest.TestAHandlerThatMovesTheRecord;
var
  way, mine: Integer;
begin
  for way := 0 to 1 do
  begin
    Show(NewRows);
    mine := TypeInRow(FGrid.RowCount - 1);
    FGrid.OnCellEdited := @EditedGoesOn;
    FGoOn := way = 1;
    EndTheEdit(jeCommit);
    AssertEquals('setup: it moved', mine + 1, ID);
    AssertEquals(Format('way %d: its record has its own text', [way]), '', Strays(mine));
  end;
  { the same place in another table, and the same text there }
  Show(NewTable);
  FNext := NewTable;
  try
    AssertEquals('setup: the first one', 1, ID);
    TypeIn;
    FGrid.OnCellEdited := @EditedGoesOn;
    EndTheEdit(jeCommit);
    AssertSame('setup: the other table', FNext, FGrid.DataLink.DataSet);
    AssertEquals('its record has its own text', FixRowName(1), FNext.FieldByName('Name').AsString);
  finally
    FSrc.DataSet := nil;
    FreeAndNil(FNext);
  end;
end;

{ The grid is still on the row it was on: the editor shows that record, and the job is on the next
  one. }
procedure TDBGridTypedTextTest.TestAnEditorOpenedMeanwhile;
var
  mine: Integer;
begin
  FData.RecNo := 5;
  FGrid.Col := NameCol;
  FData.Edit;
  FData.DisableControls;
  try
    FData.Next;
    FData.Edit;
    mine := ID;
    AssertTrue('setup: an editor', FGrid.BeginEdit);
    AssertEquals('setup: on the record before', FixRowName(mine - 1), FGrid.EditorText);
    FGrid.SetEditorText('typed');
    EndTheEdit(jeCommit);
    AssertEquals('the job''s record', FixRowName(mine), FData.FieldByName('Name').AsString);
  finally
    FData.EnableControls;
  end;
  AssertEquals('nowhere else', '', Strays(mine - 1));
end;

procedure TDBGridTypedTextTest.TestADataSetWithoutBookmarks;
var
  way, mine: Integer;
  data: TBookmarkSpyDataSet;
begin
  for way := 0 to 3 do
  begin
    data := TBookmarkSpyDataSet.Create(nil);
    FillRowsTable(data);
    { two with the same name }
    data.RecNo := 21;
    data.Edit;
    data.FieldByName('Name').AsString := FixRowName(20);
    data.Post;
    data.HaveNoBookmarks;
    Show(data);
    mine := TypeInRow(FGrid.RowCount - 1);
    AssertTrue('setup: none', data.GetBookmark = nil);
    case way of
      0: EndTheEdit(jeCommit);
      1: data.Post;
      2: data.Next;
      3: begin
           data.DisableControls;
           try
             data.Next;
             data.Edit;
             EndTheEdit(jeCommit);
           finally
             data.EnableControls;
           end;
           AssertEquals('setup: the next one', 21, ID);
           AssertEquals('nowhere else', FixRowName(20), data.FieldByName('Name').AsString);
           Continue;
         end;
    end;
    AssertEquals(Format('way %d: nowhere else', [way]), ' 21 has "Row 20"', Strays(mine));
    AssertEquals(Format('way %d: not lost', [way]), 'typed', NameOfRecord(mine));
  end;
end;

procedure TDBGridTypedTextTest.RefuseTyped(Sender: TField);
begin
  if Sender.AsString <> 'typed' then Exit;
  if FGoOn then FData.Next;
  raise EDatabaseError.Create('not this one');
end;

{ The editor opens again on a value its field refused: for the record it was typed for, still. The
  handler that refuses it may have gone to another one, which is not to have the text. }
procedure TDBGridTypedTextTest.TestARefusedTextIsTheSameEdit;
var
  way, mine: Integer;
begin
  for way := 0 to 3 do
  begin
    Show(NewRows);
    mine := TypeInRow(FGrid.RowCount - 1);
    FGoOn := way = 2;
    FData.FieldByName('Name').OnValidate := @RefuseTyped;
    try
      EndTheEdit(jeCommit);
      Fail('setup: refused');
    except
      on E: EDatabaseError do;
    end;
    FData.FieldByName('Name').OnValidate := nil;
    if way = 2 then
    begin
      AssertEquals('setup: the handler went on', mine + 1, ID);
      EndTheEdit(jeCommit);
      AssertEquals('the handler went on', '', Strays(mine));
      Continue;
    end;
    AssertTrue('setup: open again', FGrid.Editing);
    AssertEquals('setup: with the text', 'typed', FGrid.EditorText);
    if way = 0 then
    begin
      EndTheEdit(jeCommit);
      AssertEquals('it goes in now', 'typed', FData.FieldByName('Name').AsString);
    end
    else
    begin
      FData.DisableControls;
      try
        if way = 1 then
        begin
          FData.Next;
          FData.Edit;
        end;
        EndTheEdit(jeCommit);
        if way = 3 then
          AssertEquals('it goes in, too', 'typed', FData.FieldByName('Name').AsString);
      finally
        FData.EnableControls;
      end;
    end;
    AssertEquals(Format('way %d', [way]), '', Strays(mine));
  end;
end;

{ Written while the controls are disabled, as code that saves does it; also when the job has been
  elsewhere and come back, or the grid was sized. }
procedure TDBGridTypedTextTest.TestTheSameRecordStillTakesIt;
var
  way, row, mine: Integer;
begin
  for way := 0 to 5 do
    for row := 0 to 2 do
    begin
      Show(NewRows);
      mine := TypeInRow(row * (FGrid.RowCount - 1) div 2);
      FData.DisableControls;
      try
        case way of
          1: begin FData.Next; FData.Prior; end;
          2: begin FData.First; FData.Locate('ID', mine, []); end;
          3: FData.Post;
          4: SizeTheGrid(jsSmaller);
          5: SizeTheGrid(jsScaled);
        end;
        if not (FData.State in dsEditModes) then FData.Edit;
        EndTheEdit(jeCommit);
        FData.Post;
      finally
        FData.EnableControls;
      end;
      AssertEquals(Format('way %d, row %d: nowhere else', [way, row]), '', Strays(mine));
      AssertEquals(Format('way %d, row %d', [way, row]), 'typed', NameOfRecord(mine));
    end;
end;

{ A button that saves writes the very field the user is typing in, before it ends the edit, and
  another one: the user has the last word there, as when the controls are not disabled. }
procedure TDBGridTypedTextTest.TestCodeWritesTheFieldFirst;
var
  way, mine: Integer;
  what: string;
begin
  for way := 0 to 7 do
  begin
    WriteStr(what, 'way ', way);
    if way < 4 then Show(NewRows) else Show(NewTable);
    if Odd(way) then
      mine := TypeInRow(4)
    else
    begin
      FData.Append;
      FData.FieldByName('ID').AsInteger := 100;
      FData.FieldByName('Amount').AsFloat := 1;
      mine := 100;
      TypeIn;
    end;
    FData.DisableControls;
    try
      FData.FieldByName('Name').AsString := 'by code';
      FData.FieldByName('Amount').AsFloat := 2;
      EndTheEdit(TJobEnd(way div 2 mod 2));
      AssertEquals(what, 'typed', FData.FieldByName('Name').AsString);
      FData.Post;
    finally
      FData.EnableControls;
    end;
    AssertEquals(what + ': nowhere else', '', Strays(mine));
  end;
end;

{ The same in a new record that holds nothing yet, which is the ordinary case, and in a table that
  has no other field, or only another one that is empty. }
procedure TDBGridTypedTextTest.TestCodeWritesTheFieldOfABlankRecord;
var
  fields, way: Integer;
  what: string;
  data: TBufDataset;
begin
  for fields := 1 to 3 do
    for way := 0 to 3 do
    begin
      WriteStr(what, fields, ' fields, way ', way);
      data := TBufDataset.Create(nil);
      if fields > 1 then data.FieldDefs.Add('ID', ftInteger);
      data.FieldDefs.Add('Name', ftString, 20);
      if fields > 2 then data.FieldDefs.Add('Phone', ftString, 20);
      data.CreateDataset;
      Show(data);
      if way > 1 then
      begin
        data.Append;
        data.FieldByName('Name').AsString := 'another';
        data.Post;
      end;
      if Odd(way) then data.Insert else data.Append;
      TypeIn;
      data.DisableControls;
      try
        data.FieldByName('Name').AsString := 'by code';
        EndTheEdit(TJobEnd(way mod 2));
        AssertEquals(what, 'typed', data.FieldByName('Name').AsString);
        data.Post;
      finally
        data.EnableControls;
      end;
    end;
end;

{ The key of a record is what comes first in it, but not the field that is being edited, nor one
  that is empty or a memo. }
procedure TDBGridTypedTextTest.TestCodeWritesTheFirstField;
var
  way: Integer;
  data: TBufDataset;
begin
  for way := 0 to 1 do
  begin
    data := TBufDataset.Create(nil);
    if way = 1 then
    begin
      data.FieldDefs.Add('Note', ftMemo);
      data.FieldDefs.Add('Fax', ftString, 20);
    end;
    data.FieldDefs.Add('Name', ftString, 20);
    data.FieldDefs.Add('Phone', ftString, 20);
    data.CreateDataset;
    data.Append;
    data.FieldByName('Name').AsString := 'mine';
    data.FieldByName('Phone').AsString := '123';
    if way = 1 then data.FieldByName('Note').AsString := 'note';
    data.Post;
    Show(data);
    TypeIn;
    data.DisableControls;
    try
      data.FieldByName('Name').AsString := 'by code';
      EndTheEdit(jeCommit);
      AssertEquals(Format('way %d', [way]), 'typed', data.FieldByName('Name').AsString);
    finally
      data.EnableControls;
    end;
  end;
end;

{ "Save and new" while the user types in a new record, and the control that hears of it first takes
  the focus from the grid, which has not heard of it: two new records follow one another. }
procedure TDBGridTypedTextTest.TestSaveAndNew;
var
  way: Integer;
  first: TTyDBEdit;
begin
  for way := 0 to 3 do
  begin
    Show(NewRows);
    FNumber := 99;
    FData.OnNewRecord := @NumberIt;
    FGrid.DataSource := nil;
    first := TTyDBEdit.Create(FForm);
    first.Parent := FForm;
    first.DataField := 'ID';
    first.DataSource := FSrc;
    FGrid.DataSource := FSrc;
    FData.Append;
    if way = 1 then FData.FieldByName('Amount').AsFloat := 1;
    TypeIn;
    first.OnChange := @EndItNow;
    FData.DisableControls;
    try
      if way = 3 then FData.Cancel else FData.Post;
      if way = 2 then FData.Insert else FData.Append;
    finally
      FData.EnableControls;
    end;
    first.OnChange := nil;
    AssertEquals('setup: another number', 101, ID);
    AssertEquals(Format('way %d', [way]), '', FData.FieldByName('Name').AsString);
  end;
end;

{ Nothing disables the controls or moves the dataset here. }
procedure TDBGridTypedTextTest.TestNothingElseCountsAsAMove;
var
  way, mine: Integer;
  data: TDbMemDataset;
begin
  for way := 0 to 1 do
  begin
    data := NewTable;
    if way = 0 then data.BeRestless;
    Show(data);
    mine := TypeInRow(4);
    { code writes the field that is being edited: the user has the last word }
    if way = 1 then data.FieldByName('Name').AsString := 'by code';
    EndTheEdit(jeCommit);
    AssertEquals(Format('way %d', [way]), 'typed', data.FieldByName('Name').AsString);
    AssertEquals(Format('way %d: nowhere else', [way]), '', Strays(mine));
  end;
end;

procedure TDBGridTypedTextTest.TestANewRecordTakesIt;
var
  way: Integer;
begin
  for way := 0 to 5 do
  begin
    Show(NewRows);
    FData.RecNo := 20;
    if Odd(way) then FData.Insert else FData.Append;
    FData.FieldByName('ID').AsInteger := 100;
    TypeIn;
    case way div 2 of
      0: EndTheEdit(jeCommit);
      1: FData.Post;
      2: FData.Prior;
    end;
    AssertEquals(Format('way %d: nowhere else', [way]), '', Strays(100));
    AssertEquals(Format('way %d', [way]), 'typed', NameOfRecord(100));
  end;
end;

{ A button that does not take the focus: it disables the controls, writes a field or two of its
  own, ends the edit and posts. What it writes may have been there from the start (OnNewRecord),
  or not. The grid may be sized meanwhile. }
procedure TDBGridTypedTextTest.TestANewRecordIsSavedByCode;
var
  way, put, mine: Integer;
  what: string;
begin
  for put := 0 to 2 do
    for way := 0 to 5 do
    begin
      Show(NewRows);
      FNumber := 99;
      FData.OnNewRecord := @NumberIt;
      FData.RecNo := 20;
      if put = 1 then FData.Insert else FData.Append;
      if put = 2 then FData.FieldByName('Amount').AsFloat := 1;
      TypeIn;
      FData.DisableControls;
      try
        case way of
          1: FData.FieldByName('Note').AsString := 'saved';
          2: FData.FieldByName('ID').AsInteger := 200;
          3: SizeTheGrid(jsSmaller);
          4: SizeTheGrid(jsScaled);
          5: begin
               FData.FieldByName('ID').AsInteger := 200;
               FData.FieldByName('Amount').AsFloat := 2;
             end;
        end;
        mine := ID;
        EndTheEdit(jeCommit);
        FData.Post;
      finally
        FData.EnableControls;
      end;
      what := Format('put %d, way %d', [put, way]);
      AssertEquals(what + ': nowhere else', '', Strays(mine));
      AssertEquals(what, 'typed', NameOfRecord(mine));
    end;
end;

{ Code posts the new record, which something has been written in, and goes on editing it; or it
  opens the editor on a record it has gone to. }
procedure TDBGridTypedTextTest.TestARecordTheGridWasNotToldOf;
var
  way, mine: Integer;
begin
  for way := 0 to 1 do
  begin
    Show(NewRows);
    if way = 0 then
    begin
      FData.Append;
      FData.FieldByName('ID').AsInteger := 100;
      TypeIn;
      FData.DisableControls;
      FData.Post;
      FData.Edit;
    end
    else
    begin
      FData.MoveBy(19);
      FData.Edit;
      FData.DisableControls;
      FData.Next;
      FData.Edit;
      TypeIn;
    end;
    try
      mine := ID;
      EndTheEdit(jeCommit);
      FData.Post;
    finally
      FData.EnableControls;
    end;
    AssertEquals(Format('way %d', [way]), 'typed', NameOfRecord(mine));
    AssertEquals(Format('way %d: nowhere else', [way]), '', Strays(mine));
  end;
end;

{ Four rows, on record 12 in row ARow, and painted. Another control gets more records, or it has
  them already and goes: the dataset moves the window of the grid and tells it nothing. }
procedure TDBGridTypedTextTest.ShowWindow(ARow: Integer; AFewer: Boolean);
begin
  FreeAndNil(FRoom);
  Show(NewRows);
  FGrid.Height := 120;
  AssertEquals('setup: four rows', 4, FGrid.RowCount);
  FRoom := TDataLink.Create;
  if AFewer then
  begin
    FRoom.DataSource := FSrc;
    FRoom.BufferCount := 20;
  end;
  FData.First;
  FData.MoveBy(11 + 3 - ARow);
  FData.MoveBy(ARow - 3);
  PaintNow;
  AssertEquals('setup: the record', 12, ID);
  AssertEquals('setup: the row', ARow, FGrid.Row);
end;

procedure TDBGridTypedTextTest.MoveTheWindow(AFewer: Boolean);
begin
  if AFewer then
    FRoom.DataSource := nil
  else
  begin
    FRoom.BufferCount := 20;
    FRoom.DataSource := FSrc;
  end;
end;

{ #780. Before the user types, while he does, and before the edit ends, painted meanwhile or not. }
procedure TDBGridTypedTextTest.TestTypingAfterTheWindowMoved;
var
  start, moment, moved: Integer;
  fewer, seen, put: Boolean;
  what: string;

  procedure Now(AMoment: Integer);
  begin
    if moment <> AMoment then Exit;
    MoveTheWindow(fewer);
    if FGrid.Row <> FGrid.DataLink.ActiveRecord then Inc(moved);
    if not seen then Exit;
    PaintNow;
    AssertEquals(what + 'the current row', FGrid.DataLink.ActiveRecord, FGrid.Row);
    AssertEquals(what + 'shows the current record', FixRowName(12),
      FGrid.Cell(NameCol, FGrid.Row));
  end;

begin
  moved := 0;
  for start := 0 to 3 do
    for moment := 0 to 2 do
      for fewer := False to True do
        for seen := False to True do
          for put := False to True do
          begin
            WriteStr(what, 'row ', start, ', moment ', moment, ', fewer ', fewer, ', painted ', seen,
              ', in edit ', put, ': ');
            ShowWindow(start, fewer);
            FGrid.Col := NameCol;
            if put then FData.Edit;
            Now(0);
            AssertTrue(what + 'an editor', FGrid.BeginEdit);
            AssertEquals(what + 'on the current record', FixRowName(12), FGrid.EditorText);
            Now(1);
            FGrid.SetEditorText('typed');
            Now(2);
            EndTheEdit(TJobEnd(Ord(put)));
            AssertEquals(what + 'nowhere else', '', Strays(12));
            AssertEquals(what + 'saved', 'typed', NameOfRecord(12));
          end;
  AssertTrue('setup: it does move', moved > 40);
end;

{ A key that means the current cell, on the grid as it was painted before: a character that opens the
  editor, and the space bar on a check box. The last way has no bookmarks. }
procedure TDBGridTypedTextTest.TestAKeyAfterTheWindowMoved;
var
  way, i: Integer;
  data: TBookmarkSpyDataSet;
begin
  for way := 0 to 2 do
  begin
    ShowWindow(1, False);
    if way = 2 then
    begin
      data := TBookmarkSpyDataSet.Create(nil);
      FillRowsTable(data);
      data.HaveNoBookmarks;
      FSrc.DataSet := data;
      FreeAndNil(FData);
      FData := data;
      FData.MoveBy(13);
      FData.MoveBy(-2);
      AssertEquals('setup: the record', 12, ID);
      AssertEquals('setup: the row', 1, FGrid.Row);
    end;
    FGrid.Col := NameCol;
    if way = 1 then
      for i := 0 to FGrid.Columns.Count - 1 do
        if SameText(FGrid.Columns[i].FieldName, 'Flag') then FGrid.Col := i;
    MoveTheWindow(False);
    AssertTrue('setup: it has moved', FGrid.Row <> FGrid.DataLink.ActiveRecord);
    if way = 1 then
    begin
      FGrid.PressKey(VK_SPACE);
      AssertTrue('the box of record 12', FData.FieldByName('Flag').AsBoolean);
    end
    else
    begin
      if way = 0 then FGrid.PressKey(VK_F2) else AssertTrue('an editor', FGrid.BeginEdit);
      AssertEquals(Format('way %d', [way]), FixRowName(12), FGrid.EditorText);
      FGrid.SetEditorText('typed');
      EndTheEdit(jeCommit);
      AssertEquals(Format('way %d: saved', [way]), 'typed', FData.FieldByName('Name').AsString);
    end;
    AssertEquals('on the same record', 12, ID);
  end;
end;

{ On the row the user sees, whether that was painted after the move or before. }
procedure TDBGridTypedTextTest.TestAClickAfterTheWindowMoved;
var
  start, click, want: Integer;
  fewer, seen: Boolean;
  what: string;
begin
  for start := 0 to 3 do
    for click := 0 to 3 do
      for fewer := False to True do
        for seen := False to True do
        begin
          WriteStr(what, 'row ', start, ', a click on ', click, ', fewer ', fewer, ', painted ',
            seen, ': ');
          ShowWindow(start, fewer);
          FGrid.Options := FGrid.Options + [dgMultiselect];
          want := 12 - start + click;
          MoveTheWindow(fewer);
          if seen then
          begin
            PaintNow;
            FGrid.DataLink.ActiveRecord := click;
            want := ID;
            FGrid.DataLink.ActiveRecord := FGrid.Row;
          end;
          FGrid.ClickCell(NameCol, click);
          AssertEquals(what + 'the record', want, ID);
          AssertEquals(what + 'its row', FGrid.DataLink.ActiveRecord, FGrid.Row);
          AssertEquals(what + 'one is marked', 1, FGrid.SelectedRows.Count);
          AssertTrue(what + 'this one', FGrid.SelectedRows.CurrentRowSelected);
          FGrid.SelectedRows.Delete;
          AssertFalse(what + 'deleted', FData.Locate('ID', want, []));
          AssertEquals(what + 'alone', CFixRowCount - 1, FData.RecordCount);
        end;
end;

procedure TDBGridTypedTextTest.CountTheMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  Inc(FMoves);
end;

{ The mouse moves before the button is let go. It is over another record than the one that was clicked
  on when the window has moved under it, and that is no drag. The next press may begin one, as any
  does that needs no such correction. }
procedure TDBGridTypedTextTest.TestAHandThatShakesAfterTheWindowMoved;
var
  start, click, slid, x, want: Integer;
  fewer: Boolean;
  what: string;

  function RowMiddle(ARow: Integer): Integer;
  var
    r: TRect;
  begin
    r := FGrid.CellRect(NameCol, ARow);
    Result := (r.Top + r.Bottom) div 2;
  end;

  procedure Check(const AWhen: string);
  begin
    AssertEquals(what + AWhen, want, ID);
    AssertEquals(what + AWhen + ', one is marked', 1, FGrid.SelectedRows.Count);
    AssertTrue(what + AWhen + ', this one', FGrid.SelectedRows.CurrentRowSelected);
  end;

begin
  slid := 0;
  for start := 0 to 3 do
    for click := 0 to 3 do
      for fewer := False to True do
      begin
        WriteStr(what, 'row ', start, ', a click on ', click, ', fewer ', fewer, ': ');
        ShowWindow(start, fewer);
        FGrid.Options := FGrid.Options + [dgMultiselect];
        x := FGrid.CellRect(NameCol, click).Left + 5;
        MoveTheWindow(fewer);
        want := 12 - start + click;
        FGrid.Press(x, RowMiddle(click));
        Check('pressed');
        FGrid.DragTo(x, RowMiddle(click) + 1);
        Check('it shakes');
        if FGrid.Row <> click then
        begin
          Inc(slid);
          FGrid.DragTo(x, RowMiddle(3 - click));
          Check('it goes on');
        end;
        FGrid.Release(x, RowMiddle(click) + 1);
        Check('let go');
        FMoves := 0;
        FGrid.OnMouseMove := @CountTheMove;
        FGrid.HoverAt(x, RowMiddle(click));
        AssertEquals(what + 'then it moves again', 1, FMoves);

        FGrid.Press(x, RowMiddle(1));
        want := ID + 1;
        FGrid.DragTo(x, RowMiddle(2));
        AssertEquals(what + 'a drag', want, ID);
        FGrid.Release(x, RowMiddle(2));
      end;
  AssertTrue('setup: it was over another record', slid > 8);
end;

{ #774: the grid gets another dataset, which is open already and stands on some record. Its window
  begins anew there: it does not go on from where the grid was scrolled to in the one before, and it
  goes down to the record when that is further away than the grid has rows. }
procedure TDBGridTypedTextTest.TestTypingAfterAnotherDataset;
const
  CDown: array[0..5] of Integer = (0, 4, 9, 25, 32, CFixRowCount - 1);
var
  size, was, down, way, r, mine: Integer;
  own: Boolean;
  what: string;
  before: TDataSet;
begin
  for size := 0 to 1 do
    for was := 0 to 2 do
      for down := 0 to High(CDown) do
        for own := False to True do
          for way := 0 to 3 do
          begin
            WriteStr(what, 'size ', size, ', was ', was, ', on ', CDown[down], ', its own source ',
              own, ', way ', way, ': ');
            Show(NewRows);
            if size = 1 then FGrid.Height := 120;      { fewer rows than a dataset has buffers }
            case was of
              1: FData.MoveBy(25);
              2: FData.Last;
            end;
            before := FData;
            try
              if own then FData := NewTable else FData := NewRows;
              FData.MoveBy(CDown[down]);
              mine := ID;
              { the controls of neither are disabled, of one, or of both }
              if Odd(way) then before.DisableControls;
              if way > 1 then FData.DisableControls;
              if own then
              begin
                FGrid.DataSource := nil;
                FSrc.DataSet := FData;
                FGrid.DataSource := FSrc;
              end
              else
                FSrc.DataSet := FData;
              if Odd(way) then before.EnableControls;
              if way > 1 then FData.EnableControls;

              AssertEquals(what + 'on the same record', mine, ID);
              AssertEquals(what + 'its row', FGrid.DataLink.ActiveRecord, FGrid.Row);
              for r := 0 to FGrid.RowCount - 1 do
                AssertEquals(what + 'a row', FixRowName(mine + r - FGrid.Row), FGrid.Cell(NameCol, r));
              AssertEquals(what + 'the bar', mine - 1, FGrid.VScrollBar.Position);
              TypeIn;
              EndTheEdit(TJobEnd(way mod 2));
              AssertEquals(what + 'nowhere else', '', Strays(mine));
              AssertEquals(what + 'saved', 'typed', NameOfRecord(mine));
              FreeAndNil(FData);
            finally
              if FData = nil then FData := before else before.Free;
            end;
            AssertEquals(what + 'nor in the one before', '', Strays(0));
          end;
end;

{ Another control sets a label or a width while somebody types in a new record, and code writes a
  field of it after that. }
procedure TDBGridTypedTextTest.TestANewRecordWhileAFieldIsShownAnotherWay;
var
  way: Integer;
  what: string;
begin
  for way := 0 to 7 do
  begin
    Show(NewRows);
    FNumber := 99;
    FData.OnNewRecord := @NumberIt;
    FData.RecNo := 20;
    if Odd(way) then FData.Insert else FData.Append;
    TypeIn;
    case way div 2 of
      0: FData.FieldByName('Note').DisplayLabel := 'More';
      1: FData.FieldByName('Amount').DisplayWidth := 25;
      2: FData.FieldByName('Amount').ReadOnly := True;
      3: FData.FieldByName('Note').Visible := False;
    end;
    what := Format('way %d', [way]);
    AssertTrue(what + ': still editing', FGrid.Editing);
    AssertEquals(what + ': with what was typed', 'typed', FGrid.EditorText);
    FData.FieldByName('ID').AsInteger := 100;
    FData.FieldByName('Name').AsString := 'by code';
    EndTheEdit(jeCommit);
    AssertEquals(what, 'typed', FData.FieldByName('Name').AsString);
    AssertEquals(what + ': nowhere else', '', Strays(100));
  end;
end;

procedure TDBGridTypedTextTest.NewKey(DataSet: TDataSet);
begin
  DataSet.FieldByName('ID').AsInteger := 100;
end;

procedure TDBGridTypedTextTest.TestThePostChangesTheKeyOrTheOrder;
var
  mine: Integer;
begin
  TypeInRow(4);
  FData.BeforePost := @NewKey;
  FData.Post;
  FData.BeforePost := nil;
  AssertEquals('the key: nowhere else', '', Strays(100));
  AssertEquals('the key', 'typed', NameOfRecord(100));

  Show(NewRows);
  TBufDataset(FData).IndexFieldNames := 'Name';
  mine := TypeInRow(4);
  FData.Post;
  AssertEquals('setup: the record has gone to the end', CFixRowCount, FData.RecNo);
  AssertEquals('the order: nowhere else', '', Strays(mine));
  AssertEquals('the order', 'typed', NameOfRecord(mine));
end;

{ #785: a mark is for a record that holds what it held. What the user types into it, and what is
  written when it is posted, is known. }
procedure TDBGridTypedTextTest.TestTheRowIsMarked;
var
  way: Integer;
begin
  for way := 0 to 1 do
  begin
    Show(NewRows);
    FGrid.Options := FGrid.Options + [dgMultiselect];
    FData.MoveBy(3);
    FGrid.SelectedRows.CurrentRowSelected := True;
    FGrid.Col := NameCol;
    AssertTrue('an editor', FGrid.BeginEdit);
    FGrid.SetEditorText('typed');
    if way = 1 then FData.BeforePost := @NewKey;
    FData.Post;
    AssertEquals('typed', FData.FieldByName('Name').AsString);
    AssertTrue(Format('way %d', [way]), FGrid.SelectedRows.CurrentRowSelected);
    FGrid.SelectedRows.Delete;
    AssertEquals('deleted', CFixRowCount - 1, FData.RecordCount);
  end;
end;

procedure TDBGridTypedTextTest.TestAFieldShownAnotherWayKeepsTheEditor;
var
  mine: Integer;
begin
  mine := TypeInRow(4);
  FData.FieldByName('Note').DisplayLabel := 'More';
  AssertTrue('still editing', FGrid.Editing);
  AssertEquals('with what was typed', 'typed', FGrid.EditorText);
  EndTheEdit(jeCommit);
  AssertEquals('nowhere else', '', Strays(mine));
  AssertEquals('typed', NameOfRecord(mine));
end;

{ The table has one window over its records for both; the rows of this grid may start elsewhere
  in it when the other one is made smaller. The record is the same. }
procedure TDBGridTypedTextTest.TestAnotherGridOnTheSameRecords;
var
  other: TDBGridProbe;
  mine, row: Integer;
begin
  other := TDBGridProbe.Create(FForm);
  other.Font.PixelsPerInch := 96;
  other.Parent := FForm;
  other.DefaultRowHeight := 20;
  other.SetBounds(0, 0, 500, 600);
  other.DataSource := FSrc;
  FData.First;
  FData.MoveBy(25);
  FData.MoveBy(-3);
  mine := ID;
  TypeIn;
  row := FGrid.Row;
  other.Height := 200;
  AssertEquals('setup: the same record', mine, ID);
  AssertTrue('setup: another row', FGrid.DataLink.ActiveRecord <> row);
  EndTheEdit(jeCommit);
  AssertEquals('nowhere else', '', Strays(mine));
  AssertEquals('typed', NameOfRecord(mine));
end;

{ The record is looked up when the editor opens and when it closes: not for each character, nor when
  the grid is painted. }
procedure TDBGridTypedTextTest.TestOneBookmarkAnEdit;
var
  data: TBookmarkSpyDataSet;
  i: Integer;
begin
  data := TBookmarkSpyDataSet.Create(nil);
  FillRowsTable(data);
  Show(data);
  data.RecNo := 5;
  PaintNow;
  data.Asked := 0;
  TypeIn('');
  AssertEquals('the editor opened', 1, data.Asked);
  for i := 1 to 10 do
  begin
    FGrid.SetEditorText(StringOfChar('x', i));
    PaintNow;
  end;
  AssertEquals('typing and painting', 1, data.Asked);
  EndTheEdit(jeCommit);
  AssertEquals('and writing', 2, data.Asked);
  AssertEquals('setup: written', StringOfChar('x', 10), data.FieldByName('Name').AsString);
end;

{ No editor holds these: they go straight into the record that is current, if that has the row they
  are meant for. In the last row of the window it has, after Next; and a second line that is pasted
  finds it in the next row, wherever that is. }
procedure TDBGridTypedTextTest.TestAPasteAndACheckBoxAfterTheMove;
var
  way, mine: Integer;
  put: Boolean;
  what, flag: string;
begin
  for way := 0 to 3 do
    for put := False to True do
    begin
      Show(NewRows);
      WriteStr(what, 'way ', way, ', in edit ', put, ': ');
      FData.First;
      if way < 2 then FData.MoveBy(19) else FData.MoveBy(5);
      if way < 2 then AssertEquals('setup: the last row', FGrid.RowCount - 1, FGrid.Row);
      FGrid.Col := NameCol;
      mine := ID;
      if put then FData.Edit;
      FData.DisableControls;
      try
        FData.Next;
        if put then FData.Edit;
        flag := FData.FieldByName('Flag').AsString;
        case way of
          0: FGrid.PasteFromText('typed');
          2: FGrid.PasteFromText('typed' + LineEnding + 'typed');
        else
          FGrid.ToggleCellChecked(FGrid.Columns.ColumnByFieldName('Flag').Index, FGrid.Row);
        end;
        AssertEquals(what + 'the name', FixRowName(mine + 1), FData.FieldByName('Name').AsString);
        AssertEquals(what + 'the check box', flag, FData.FieldByName('Flag').AsString);
        AssertEquals(what + 'put in edit by nobody else', put, FData.State = dsEdit);
      finally
        FData.EnableControls;
      end;
      AssertEquals(what + 'nowhere else', '', Strays(mine));
    end;
end;

procedure TDBGridTypedTextTest.TestAPasteAndACheckBoxByCodeThatSaves;
var
  way, mine: Integer;
  what: string;
begin
  for way := 0 to 3 do
  begin
    Show(NewRows);
    what := Format('way %d', [way]);
    case way of
      0: FData.RecNo := 5;
      1: FData.Append;
      2: FData.Insert;
      3: begin FData.Close; FData := nil; end;
    end;
    if way = 3 then
    begin
      { opened under the grid, and nothing has happened to it since }
      FSrc.DataSet.Free;
      FData := NewTable;
      FSrc.DataSet := FData;
    end;
    if way in [1, 2] then FData.FieldByName('ID').AsInteger := 100;
    mine := ID;
    FGrid.Col := NameCol;
    if way in [0, 3] then FData.Edit;
    FData.DisableControls;
    try
      FGrid.PasteFromText('typed');
      if way < 3 then
      begin
        FData.FieldByName('Flag').AsBoolean := False;
        FGrid.ToggleCellChecked(FGrid.Columns.ColumnByFieldName('Flag').Index, FGrid.Row);
      end;
      FData.Post;
    finally
      FData.EnableControls;
    end;
    if way < 3 then
      AssertTrue(what + ': the check box', FData.FieldByName('Flag').AsBoolean);
    AssertEquals(what, 'typed', NameOfRecord(mine));
    AssertEquals(what + ': nowhere else', '', Strays(mine));
  end;
end;

initialization
  RegisterTest(TDBGridEditTest);
  RegisterTest(TDBGridTypedTextTest);
end.
