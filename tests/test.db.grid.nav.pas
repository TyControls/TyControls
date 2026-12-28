unit test.db.grid.nav;
{$mode objfpc}{$H+}

{ The data-aware grid, part two (issue #34 phase 2, plan Task 3): every move the user makes
  moves the dataset, and the grid's row only follows it.

  * the keys: Up / Down, PgUp / PgDn by the window's rows (LCL's VisibleRowCount, no overlap
    row), Ctrl+Home / Ctrl+End to the first / last record, Home / End between the columns;
  * the wheel (a real LM_MOUSEWHEEL), one record per notch;
  * a click on another row, Row := from code, Enter: the dataset moves by the row difference;
  * the vertical bar, driven through its public API (ScrollByKey, Position -- a scroll bar never
    takes the focus): for a sequenced dataset its range is the records, its position RecNo - 1
    and moving it sets RecNo; for one that is not sequenced (TNonSeqDataSet says so) it is
    LCL's three positions and moves by direction; no bar when every record fits.

  The records are read off the dataset itself (its ID), never through the grid. }

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, Forms, LCLType, LMessages, DB, BufDataset, memds, dbf,
  sdfdata, DBGrids,
  fpcunit, testregistry,
  DBCtrls, dbfixtures, tyControls.Grid, tyControls.ScrollBar, tyControls.DB.Grid;

type
  { A table that says it cannot be counted or reached by RecNo (a server cursor would). }
  TNonSeqDataSet = class(TBufDataset)
  public
    function IsSequenced: Boolean; override;
  end;

  { A table that counts the RecNo it is sent to (a big jump of the thumb should be one, not a
    walk of MoveBy). }
  TRecNoSpyDataSet = class(TBufDataset)
  protected
    procedure SetRecNo(Value: Longint); override;
  public
    RecNoSets: Integer;
  end;

  { What the suites reach that is protected: the key, mouse and focus paths. }
  TDBGridProbe = class(TTyDBGrid)
  public
    ConfirmAnswer: Boolean;
    ConfirmCount: Integer;
    function PressKey(AKey: Word; AShift: TShiftState = []): Word;
    function TypeChar(AChar: Char): Char;
    procedure ClickAt(X, Y: Integer; AShift: TShiftState = []);
    procedure Press(X, Y: Integer);
    procedure DragTo(X, Y: Integer);
    procedure Release(X, Y: Integer);
    procedure HoverAt(X, Y: Integer);
    procedure ClickCell(ACol, ARow: Integer);
    procedure ClickCheckBox(ACol, ARow: Integer);
    procedure DblClickCell(ACol, ARow: Integer);
    function ChildArrow(AKey: Word): Boolean;
    function DoCommit: Boolean;
    function Cell(ACol, ARow: Integer): string;
    function EditKind(ACol, ARow: Integer): TTyGridEditorKind;
    { where the first row begins }
    function HeaderBottom: Integer;
    function EditorText: string;
    procedure SetEditorText(const AText: string);
    procedure PressKeyInEditor(AKey: Word);
    function MaskOfEditor: string;
    procedure SetMaskEditorText(const AText: string);
    function EditorMaxLength: Integer;
    function MaskEditorShown: Boolean;
    function PickEditorItems: TStrings;
    { A key in the pick list as the system delivers it, the list closed. }
    procedure PressKeyInPickList(AKey: Word);
    function PickEditorIndex: Integer;
    procedure SetPickEditorIndex(AIndex: Integer);
  protected
    function ConfirmDeleteRecord: Boolean; override;
  end;

  TDBGridNavTest = class(TTestCase)
  private
    FForm: TForm;
    FRows: TDbRowsFixture;
    FPeople: TDbFixture;
    FNonSeq: TNonSeqDataSet;
    FNonSeqSrc: TDataSource;
    FGrid: TDBGridProbe;
    FWheelSeen: Integer;
    procedure TakeWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint; var Handled: Boolean);
    function ID: Integer;
    function NonSeqID: Integer;
    function ColOf(const AFieldName: string): Integer;
    procedure AssertRowShowsTheRecord(const AWhen: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    { the keys }
    procedure TestDownAndUpMoveTheRecord;
    procedure TestDownOutOfTheWindowScrollsIt;
    procedure TestPageKeysMoveByTheWindow;
    procedure TestCtrlHomeAndEndAreFirstAndLast;
    procedure TestHomeAndEndMoveBetweenColumns;
    procedure TestTheRecordsShownStayThroughAScaling;
    procedure TestEnterMovesToTheNextRecord;
    { the end of a small table }
    procedure TestNoRecordIsShownTwice;
    { the wheel }
    procedure TestWheelMovesOneRecordPerNotch;
    procedure TestWheelHandlerCanTakeTheWheel;
    { the mouse and code }
    procedure TestClickOnAnotherRowMovesByTheDifference;
    procedure TestClickOnTheSameRowMovesOnlyTheColumn;
    procedure TestRowFromCodeMovesTheDataSet;
    { the bar }
    procedure TestSequencedBarIsTheRecords;
    procedure TestSequencedBarSetsRecNo;
    procedure TestTheThumbJumpsByRecNo;
    procedure TestNonSequencedBarHasThreePositions;
    procedure TestNonSequencedBarMovesByDirection;
    procedure TestNoBarWhenEveryRecordFits;
    procedure TestAutoFillKeepsTheRecordBarOnResize;
  end;

  { The datasets #788 is tried on. A record that is posted goes where it was put in a TBufDataset,
    to its place in the order when that is sorted, and to the end in the others. When a new one is
    cancelled TDbf goes to its first record. }
  TTableKind = (tkBuf, tkSorted, tkFiltered, tkMem, tkDbf);

  { #788: a new record is showing, and the user goes to another one. }
  TDBGridNewRecordTest = class(TTestCase)
  private
    FForm: TForm;
    FData: TDataSet;
    FSrc: TDataSource;
    FGrid: TDBGridProbe;
    FClicks: string;      // the records of OnCellClick, and the rows of OnClickCell
    FScrolls: Integer;
    FStraight: Boolean;       // GoToIt goes to no other row first
    FHeard: string;           // where AfterScroll was called
    FDetail: TDataSet;        // which follows in AfterScroll
    FLink: TFieldDataLink;    // of another control, which holds a text for the record
    procedure Show(AKind: TTableKind; ARows: Integer = 6; ARecords: Integer = 20);
    procedure ShowOther(AData: TDataSet);
    procedure PutNew(AOn, ARow: Integer; AAppend: Boolean);
    function ID: Integer;
    function Seen(ARow: Integer): Integer;
    procedure HearClick(Column: TTyDBGridColumn);
    procedure HearCell(Sender: TObject; ACol, ARow: Integer);
    procedure Refuse(ADataSet: TDataSet);
    procedure RefuseError(ADataSet: TDataSet; E: EDatabaseError; var AAction: TDataAction);
    procedure DropIt(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure GoToIt(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure DeleteSeven(ADataSet: TDataSet);
    procedure BeginAnother(ADataSet: TDataSet);
    procedure CloseIt(ADataSet: TDataSet);
    procedure CountScroll(ADataSet: TDataSet);
    procedure HearScroll(ADataSet: TDataSet);
    procedure CloseOnPress(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure SkipOne(ADataSet: TDataSet);
    procedure HearFromNow(ADataSet: TDataSet);
    procedure HearNoMore(ADataSet: TDataSet);
    procedure EditAgain(Sender: TObject);
    procedure StampAgain(ADataSet: TDataSet);
    procedure EditOnce(ADataSet: TDataSet);
    procedure Veto(Sender: TObject; ACol, ARow: Integer; var AAllow: Boolean);
    procedure EditIt(Sender: TObject; ACol, ARow: Integer);
    procedure HearButton(Sender: TObject; ACol, ARow: Integer);
    procedure WriteText(Sender: TObject);
    procedure FillIt(ADataSet: TDataSet);
  protected
    procedure TearDown; override;
  published
    procedure TestAClickGoesToTheRecordThatIsSeen;
    procedure TestAClickAfterSomethingWasTyped;
    procedure TestAClickAfterAKeyWasChanged;
    procedure TestTheEventsAndTheMarkOfAClick;
    procedure TestTheCheckBoxOfTheRecordThatIsSeen;
    procedure TestADoubleClickAndADrag;
    procedure TestKeysTheWheelAndCode;
    procedure TestPastTheWindow;
    procedure TestARefusalKeepsTheRecord;
    procedure TestItIsDroppedDuringTheClick;
    procedure TestAHandlerGoesThereItself;
    procedure TestTheRecordIsGone;
    procedure TestAHandlerBeginsAnotherOrCloses;
    procedure TestTheWindowStays;
    procedure TestATextOfAnotherControl;
    procedure TestAStepOfTheBar;
    procedure TestTheProgramHearsOfTheRecord;
    procedure TestTheProgramChangesItsHandlerInTheMove;
    procedure TestTheDetailsAreThoseOfTheRecord;
    procedure TestARecordThatIsEditedAgainIsLeft;
    procedure TestAHandlerClosesDuringTheMove;
    procedure TestTheNextPressAndMove;
    procedure TestAHandlerGoesOnFromThere;
    procedure TestUpGoesToTheRecordAbove;
    procedure TestTheMarkAfterAKey;
    procedure TestTheButtonThatWasPressed;
    procedure TestAnEditorOnAnotherRow;
    procedure TestWithoutBookmarks;
    { #793 }
    procedure TestTheBarIsWhereTheNewRecordIs;
    procedure TestTheRecordGoesWhereItWasPut;
    procedure TestTheBarOfAnEmptyTable;
    procedure TestAStepOfTheBarIsThatOfTheKeys;
    procedure TestTheThumbGoesToTheRecordUnderIt;
    procedure TestTheBarAndOtherNumbers;
    procedure TestTheBarAsksOnlyWhenARecordIsNew;
  end;

  { What it says to RecNo while there is a new record, or always. }
  TNumberDataSet = class(TBufDataset)
  protected
    function GetRecNo: Longint; override;
  public
    OfANewOne, OfAll: Integer;     { 0: as TBufDataset }
    Asked: Integer;
  end;

  { So its new records have no place but the end. }
  TMarklessDataSet = class(TMemDataset)
  public
    function GetBookmark: TBookmark; override;
  end;

{ #788: ARecords records, ID from 1 on. Freed by the caller. }
function NewTableOfKind(AKind: TTableKind; ARecords: Integer): TDataSet;
{ The numbered rows (dbfixtures' TDbRowsFixture layout), into ADS, which is created here. }
procedure FillRowsTable(ADS: TBufDataset);
{ A real wheel notch: LM_MOUSEWHEEL through TControl.WMMouseWheel. }
procedure WheelTick(ATarget: TControl; ADelta: Integer);

implementation

uses
  tyControls.Columns, tyControls.ComboBox, tyControls.MaskEdit, test.db.edits;

type
  THeldBar = class(TTyScrollBar);
  TPaintCrack = class(TCustomControl);

function TNonSeqDataSet.IsSequenced: Boolean;
begin
  Result := False;
end;

procedure TRecNoSpyDataSet.SetRecNo(Value: Longint);
begin
  Inc(RecNoSets);
  inherited SetRecNo(Value);
end;

function TNumberDataSet.GetRecNo: Longint;
begin
  Inc(Asked);
  Result := inherited GetRecNo;
  if (OfANewOne <> 0) and (State = dsInsert) then Result := OfANewOne;
  if OfAll <> 0 then Result := OfAll;
end;

function TMarklessDataSet.GetBookmark: TBookmark;
begin
  Result := nil;
end;

procedure FillRowsTable(ADS: TBufDataset);
var
  r: Integer;
begin
  with ADS.FieldDefs do
  begin
    Add('ID', ftInteger);
    Add('Name', ftString, 20);
    Add('Amount', ftFloat);
    Add('Flag', ftBoolean);
    Add('Note', ftMemo);
  end;
  ADS.CreateDataset;
  for r := 1 to CFixRowCount do
  begin
    ADS.Append;
    ADS.FieldByName('ID').AsInteger := r;
    ADS.FieldByName('Name').AsString := FixRowName(r);
    ADS.FieldByName('Amount').AsFloat := FixRowAmount(r);
    ADS.FieldByName('Flag').AsBoolean := Odd(r);
    ADS.FieldByName('Note').AsString := Format('Note %.2d', [r]);
    ADS.Post;
  end;
  ADS.First;
end;

procedure WheelTick(ATarget: TControl; ADelta: Integer);
var
  msg: TLMMouseEvent;
begin
  FillChar(msg{%H-}, SizeOf(msg), 0);
  msg.Msg := LM_MOUSEWHEEL;
  msg.WheelDelta := ADelta;
  ATarget.Dispatch(msg);
end;

{ ===================================================================== TDBGridProbe ===== }

function TDBGridProbe.PressKey(AKey: Word; AShift: TShiftState): Word;
begin
  Result := AKey;
  KeyDown(Result, AShift);
end;

function TDBGridProbe.TypeChar(AChar: Char): Char;
begin
  Result := AChar;
  KeyPress(Result);
end;

procedure TDBGridProbe.ClickAt(X, Y: Integer; AShift: TShiftState);
begin
  MouseDown(mbLeft, AShift, X, Y);
  MouseUp(mbLeft, AShift, X, Y);
end;

procedure TDBGridProbe.Press(X, Y: Integer);
begin
  MouseDown(mbLeft, [ssLeft], X, Y);
end;

procedure TDBGridProbe.DragTo(X, Y: Integer);
begin
  MouseMove([ssLeft], X, Y);
end;

procedure TDBGridProbe.Release(X, Y: Integer);
begin
  MouseUp(mbLeft, [], X, Y);
end;

procedure TDBGridProbe.HoverAt(X, Y: Integer);
begin
  MouseMove([], X, Y);
end;

procedure TDBGridProbe.ClickCell(ACol, ARow: Integer);
var
  r: TRect;
begin
  r := CellRect(ACol, ARow);
  ClickAt((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
end;

procedure TDBGridProbe.ClickCheckBox(ACol, ARow: Integer);
var
  r: TRect;
begin
  r := CheckBoxRect(ACol, ARow);
  ClickAt((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
end;

procedure TDBGridProbe.DblClickCell(ACol, ARow: Integer);
begin
  ClickCell(ACol, ARow);
  DblClick;
end;

function TDBGridProbe.ChildArrow(AKey: Word): Boolean;
var
  msg: TLMKey;
begin
  FillChar(msg{%H-}, SizeOf(msg), 0);
  msg.Msg := LM_KEYDOWN;
  msg.CharCode := AKey;
  Result := ChildKey(msg);
end;

function TDBGridProbe.DoCommit: Boolean;
begin
  Result := CommitEditor;
end;

function TDBGridProbe.HeaderBottom: Integer;
begin
  Result := FrozenHeightPx;
end;

function TDBGridProbe.Cell(ACol, ARow: Integer): string;
begin
  Result := GetCellText(ACol, ARow);
end;

function TDBGridProbe.EditKind(ACol, ARow: Integer): TTyGridEditorKind;
begin
  Result := EditorKindFor(ACol, ARow);
end;

function TDBGridProbe.EditorText: string;
begin
  Result := InlineEditor.Text;
end;

procedure TDBGridProbe.SetEditorText(const AText: string);
begin
  InlineEditor.Text := AText;
end;

{ The editor's own OnKeyDown, the wire a key pressed in it really takes. }
procedure TDBGridProbe.PressKeyInEditor(AKey: Word);
var
  k: Word;
begin
  k := AKey;
  if Assigned(InlineEditor.OnKeyDown) then InlineEditor.OnKeyDown(InlineEditor, k, []);
end;

procedure TDBGridProbe.SetMaskEditorText(const AText: string);
begin
  MaskEditor.Text := AText;
end;

function TDBGridProbe.MaskOfEditor: string;
begin
  Result := MaskEditor.Mask;
end;

function TDBGridProbe.EditorMaxLength: Integer;
begin
  Result := InlineEditor.MaxLength;
end;

function TDBGridProbe.MaskEditorShown: Boolean;
begin
  Result := MaskEditor.Visible;
end;

procedure TDBGridProbe.PressKeyInPickList(AKey: Word);
var
  k: Word;
  cb: TTyComboBox;
begin
  k := AKey;
  cb := InplaceEditor as TTyComboBox;
  if Assigned(cb.OnKeyDown) then cb.OnKeyDown(cb, k, []);
end;

function TDBGridProbe.PickEditorItems: TStrings;
begin
  Result := (InplaceEditor as TTyComboBox).Items;
end;

function TDBGridProbe.PickEditorIndex: Integer;
begin
  Result := (InplaceEditor as TTyComboBox).ItemIndex;
end;

procedure TDBGridProbe.SetPickEditorIndex(AIndex: Integer);
begin
  (InplaceEditor as TTyComboBox).ItemIndex := AIndex;
end;

function TDBGridProbe.ConfirmDeleteRecord: Boolean;
begin
  Inc(ConfirmCount);
  Result := ConfirmAnswer;
end;

{ =================================================================== TDBGridNavTest ===== }

procedure TDBGridNavTest.SetUp;
begin
  NeedDBWidgetSet;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 600, 500);
  FRows := NewRowsFixture(nil);
  FPeople := NewDbFixture(nil);
  FNonSeq := TNonSeqDataSet.Create(nil);
  FillRowsTable(FNonSeq);
  FNonSeqSrc := TDataSource.Create(nil);
  FNonSeqSrc.DataSet := FNonSeq;
  FGrid := TDBGridProbe.Create(FForm);
  FGrid.Font.PixelsPerInch := 96;
  FGrid.Parent := FForm;
  FGrid.SetBounds(0, 0, 520, 260);
end;

procedure TDBGridNavTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FNonSeqSrc);
  FreeAndNil(FNonSeq);
  FreeAndNil(FRows);
  FreeAndNil(FPeople);
  FGrid := nil;
end;

function TDBGridNavTest.ID: Integer;
begin
  Result := FRows.DS.FieldByName('ID').AsInteger;
end;

function TDBGridNavTest.NonSeqID: Integer;
begin
  Result := FNonSeq.FieldByName('ID').AsInteger;
end;

function TDBGridNavTest.ColOf(const AFieldName: string): Integer;
var
  i: Integer;
begin
  for i := 0 to FGrid.Columns.Count - 1 do
    if SameText(FGrid.Columns[i].FieldName, AFieldName) then Exit(i);
  Fail('no column for ' + AFieldName);
  Result := -1;
end;

{ The cursor row is the dataset's current record (its row shows the record's name). }
procedure TDBGridNavTest.AssertRowShowsTheRecord(const AWhen: string);
begin
  AssertEquals(AWhen + ': the row is the active record', FGrid.DataLink.ActiveRecord, FGrid.Row);
  AssertEquals(AWhen + ': the row shows the current record',
    FGrid.DataLink.DataSet.FieldByName('Name').DisplayText, FGrid.Cell(ColOf('Name'), FGrid.Row));
end;

{ ---------------------------------------------------------------------- the keys ----- }

procedure TDBGridNavTest.TestDownAndUpMoveTheRecord;
begin
  FGrid.DataSource := FRows.Src;
  AssertEquals('Down consumed', 0, FGrid.PressKey(VK_DOWN));
  FGrid.PressKey(VK_DOWN);
  FGrid.PressKey(VK_DOWN);
  AssertEquals('three Downs: the fourth record', 4, ID);
  AssertEquals('on the fourth row', 3, FGrid.Row);
  AssertRowShowsTheRecord('Down');
  FGrid.PressKey(VK_UP);
  AssertEquals('Up: the third record', 3, ID);
  AssertRowShowsTheRecord('Up');
  FGrid.DataLink.DataSet.First;
  FGrid.PressKey(VK_UP);
  AssertEquals('Up on the first record stays', 1, ID);
  AssertEquals('nothing appended or inserted', CFixRowCount, FRows.DS.RecordCount);
end;

procedure TDBGridNavTest.TestDownOutOfTheWindowScrollsIt;
var
  n, i: Integer;
begin
  FGrid.DataSource := FRows.Src;
  n := FGrid.RowCount;
  AssertTrue('a window smaller than the table', n < CFixRowCount);
  for i := 1 to n do FGrid.PressKey(VK_DOWN);
  AssertEquals('n Downs: record n + 1', n + 1, ID);
  AssertEquals('on the last row of the window', n - 1, FGrid.Row);
  AssertRowShowsTheRecord('past the window');
  AssertEquals('the first row is the second record', FixRowName(2), FGrid.Cell(ColOf('Name'), 0));
end;

procedure TDBGridNavTest.TestPageKeysMoveByTheWindow;
var
  page: Integer;
begin
  FGrid.DataSource := FRows.Src;
  page := FGrid.DataLink.BufferCount;
  AssertEquals('a page is the window''s rows', FGrid.RowCount, page);
  AssertEquals('PgDn consumed', 0, FGrid.PressKey(VK_NEXT));
  AssertEquals('PgDn: a whole window down, no overlap row', 1 + page, ID);
  FGrid.PressKey(VK_NEXT);
  AssertEquals('PgDn again', 1 + 2 * page, ID);
  AssertRowShowsTheRecord('PgDn');
  FGrid.PressKey(VK_PRIOR);
  AssertEquals('PgUp: a whole window up', 1 + page, ID);
  AssertRowShowsTheRecord('PgUp');
  FGrid.PressKey(VK_PRIOR);
  FGrid.PressKey(VK_PRIOR);
  AssertEquals('PgUp stops at the first record', 1, ID);
end;

procedure TDBGridNavTest.TestCtrlHomeAndEndAreFirstAndLast;
begin
  FGrid.DataSource := FRows.Src;
  FGrid.PressKey(VK_DOWN);
  AssertEquals('Ctrl+End consumed', 0, FGrid.PressKey(VK_END, [ssCtrl]));
  AssertEquals('Ctrl+End: the last record', CFixRowCount, ID);
  AssertEquals('on the last row', FGrid.RowCount - 1, FGrid.Row);
  AssertRowShowsTheRecord('Ctrl+End');
  FGrid.PressKey(VK_HOME, [ssCtrl]);
  AssertEquals('Ctrl+Home: the first record', 1, ID);
  AssertEquals('on the first row', 0, FGrid.Row);
  AssertEquals('the first window', FixRowName(1), FGrid.Cell(ColOf('Name'), 0));
end;

{ #756. The grid moves by records: a scaling leaves the window of them where it is, wherever the
  current record stands in it, and the first column with it. Breaks when the buffer follows the
  sizes a scaling passes through: made smaller it is pulled to the current record, and larger at
  the end of the table back from it. }
procedure TDBGridNavTest.TestTheRecordsShownStayThroughAScaling;
const
  SCALES: array[0..4] of Integer = (96, 144, 192, 144, 96);
var
  own, start, s, i, rec, rows, col: Integer;
  first, msg: string;
begin
  for own := 0 to 1 do
    for start := 0 to 3 do
    begin
      TearDown;
      SetUp;
      FForm.Font.PixelsPerInch := 96;
      { rows of 20 and a body of 200: ten records at every scale }
      FGrid.DefaultRowHeight := 20;
      FGrid.DataSource := FRows.Src;
      for i := 0 to FGrid.Header.Columns.Count - 1 do
        TTyColumn(FGrid.Header.Columns.Items[i]).Width := 160;
      if own = 1 then FGrid.Font.Size := 11;
      case start of
        0: FRows.DS.RecNo := 1;
        1: FRows.DS.RecNo := 25;
        2: FRows.DS.Last;
        3: begin FRows.DS.Last; FRows.DS.MoveBy(-5); end;
      end;
      FGrid.LeftCol := 1;
      rec := ID;
      rows := FGrid.RowCount;
      first := FGrid.Cell(ColOf('Name'), 0);
      col := FGrid.LeftCol;
      AssertEquals('setup: scrolled across', 1, col);
      for s := 1 to High(SCALES) do
      begin
        FForm.AutoAdjustLayout(lapAutoAdjustForDPI, SCALES[s - 1], SCALES[s], FForm.Width,
          MulDiv(FForm.Width, SCALES[s], SCALES[s - 1]));
        msg := Format('own font %d, start %d, step %d', [own, start, s]);
        AssertEquals(msg + ': precondition: scaled', SCALES[s], FGrid.Font.PixelsPerInch);
        AssertEquals(msg + ': the current record', rec, ID);
        AssertEquals(msg + ': as many rows', rows, FGrid.RowCount);
        AssertEquals(msg + ': the first record shown', first, FGrid.Cell(ColOf('Name'), 0));
        AssertEquals(msg + ': the first column', col, FGrid.LeftCol);
        AssertRowShowsTheRecord(msg);
      end;
    end;
end;

procedure TDBGridNavTest.TestHomeAndEndMoveBetweenColumns;
begin
  FGrid.DataSource := FRows.Src;
  FGrid.PressKey(VK_DOWN);
  FGrid.Col := 2;
  FGrid.PressKey(VK_HOME);
  AssertEquals('Home: the first column', 0, FGrid.Col);
  AssertEquals('Home: the same record', 2, ID);
  FGrid.PressKey(VK_END);
  AssertEquals('End: the last column', FGrid.Columns.Count - 1, FGrid.Col);
  AssertEquals('End: the same record', 2, ID);
end;

procedure TDBGridNavTest.TestEnterMovesToTheNextRecord;
begin
  FGrid.DataSource := FRows.Src;
  FGrid.PressKey(VK_RETURN);
  AssertEquals('Enter: the next record', 2, ID);
  AssertRowShowsTheRecord('Enter');
end;

{ #786. Several records go at once, or the grid has room for more rows, on the last record: a dataset
  moves the window over its records up by one, and the rows below had an earlier record again. }
procedure TDBGridNavTest.TestNoRecordIsShownTwice;
var
  way, total, goes, i, left, rows, first: Integer;
  what: string;
begin
  for way := 0 to 2 do
    for total := 5 to 9 do
      for goes := 2 to 4 do
      begin
        TearDown;
        SetUp;
        FGrid.Height := FGrid.HeaderBottom + 4 * 24 + 4;
        FGrid.DefaultRowHeight := 24;
        FRows.DS.Filter := 'ID <= ' + IntToStr(total);
        FRows.DS.Filtered := True;
        FGrid.DataSource := FRows.Src;
        FGrid.Options := FGrid.Options + [dgMultiselect];
        rows := FGrid.RowCount;
        AssertTrue('setup: more records than rows', rows < total);
        FRows.DS.Last;
        left := total - goes;
        case way of
          0:
            begin
              FRows.DS.DisableControls;
              for i := 1 to goes do FRows.DS.Delete;
              FRows.DS.EnableControls;
            end;
          1:
            begin
              for i := 1 to goes do
              begin
                FGrid.SelectedRows.CurrentRowSelected := True;
                FRows.DS.Prior;
              end;
              FGrid.SelectedRows.Delete;
            end;
          2:
            begin
              FGrid.DefaultRowHeight := 24 div goes;
              left := total;
              rows := FGrid.RowCount;
            end;
        end;
        what := Format('way %d, %d records, %d: ', [way, total, goes]);
        AssertEquals(what + 'the current one', left, ID);
        if left < rows then rows := left;
        AssertEquals(what + 'the rows', rows, FGrid.RowCount);
        first := left - rows + 1;
        for i := 0 to rows - 1 do
          AssertEquals(what + Format('row %d of %d', [i, rows]), FixRowName(first + i),
            FGrid.Cell(ColOf('Name'), i));
        AssertRowShowsTheRecord(what);
        FGrid.ClickCell(ColOf('Name'), 0);
        AssertEquals(what + 'a click goes to the record that is shown', first, ID);
      end;
end;

{ --------------------------------------------------------------------- the wheel ----- }

procedure TDBGridNavTest.TestWheelMovesOneRecordPerNotch;
begin
  FGrid.DataSource := FRows.Src;
  WheelTick(FGrid, -120);
  AssertEquals('a notch down: the next record', 2, ID);
  AssertRowShowsTheRecord('a notch');
  WheelTick(FGrid, -240);
  AssertEquals('two notches in one message: two records', 4, ID);
  WheelTick(FGrid, 120);
  AssertEquals('a notch up', 3, ID);
  AssertRowShowsTheRecord('a notch up');
end;

procedure TDBGridNavTest.TakeWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint; var Handled: Boolean);
begin
  Inc(FWheelSeen);
  Handled := True;
end;

{ LCL's TControl.DoMouseWheel order: the application's OnMouseWheel first; Handled, the grid
  does nothing more. }
procedure TDBGridNavTest.TestWheelHandlerCanTakeTheWheel;
begin
  FGrid.DataSource := FRows.Src;
  FGrid.OnMouseWheel := @TakeWheel;
  WheelTick(FGrid, -120);
  AssertEquals('the handler saw it', 1, FWheelSeen);
  AssertEquals('handled: the record stays', 1, ID);
  FGrid.OnMouseWheel := nil;
  WheelTick(FGrid, -120);
  AssertEquals('no handler: moved', 2, ID);
end;

{ ------------------------------------------------------------- the mouse and code ----- }

procedure TDBGridNavTest.TestClickOnAnotherRowMovesByTheDifference;
var
  moved: Integer;
begin
  FGrid.DataSource := FRows.Src;
  FGrid.PressKey(VK_DOWN);
  FGrid.PressKey(VK_DOWN);   // record 3, row 2
  FGrid.ClickCell(ColOf('Name'), 5);
  moved := ID;
  AssertEquals('the record three rows down', 6, moved);
  AssertEquals('on the clicked row', 5, FGrid.Row);
  AssertRowShowsTheRecord('click');
  FGrid.ClickCell(ColOf('Amount'), 1);
  AssertEquals('a click higher up', 2, ID);
  AssertEquals('and that column', ColOf('Amount'), FGrid.Col);
end;

procedure TDBGridNavTest.TestClickOnTheSameRowMovesOnlyTheColumn;
begin
  FGrid.DataSource := FRows.Src;
  FGrid.PressKey(VK_DOWN);
  FGrid.ClickCell(ColOf('Amount'), 1);
  AssertEquals('the same record', 2, ID);
  AssertEquals('the clicked column', ColOf('Amount'), FGrid.Col);
end;

procedure TDBGridNavTest.TestRowFromCodeMovesTheDataSet;
begin
  FGrid.DataSource := FRows.Src;
  FGrid.Row := 4;
  AssertEquals('Row := 4: the fifth record', 5, ID);
  AssertRowShowsTheRecord('Row :=');
end;

{ ----------------------------------------------------------------------- the bar ----- }

procedure TDBGridNavTest.TestSequencedBarIsTheRecords;
var
  bar: TTyScrollBar;
begin
  FGrid.DataSource := FRows.Src;
  bar := FGrid.VScrollBar;
  AssertTrue('more records than rows: a bar', bar.Visible);
  AssertEquals('from the first record', 0, bar.Min);
  AssertEquals('to the last', CFixRowCount - 1, bar.Max);
  AssertEquals('a page of the window', FGrid.DataLink.BufferCount, bar.PageSize);
  AssertEquals('on the first', 0, bar.Position);
  FRows.DS.MoveBy(5);
  AssertEquals('RecNo - 1', 5, bar.Position);
  FRows.DS.Last;
  AssertEquals('on the last', CFixRowCount - 1, bar.Position);
  FRows.DS.First;
  AssertEquals('back on the first', 0, bar.Position);
end;

procedure TDBGridNavTest.TestSequencedBarSetsRecNo;
var
  bar: TTyScrollBar;
  k: Word;
  page: Integer;
begin
  FGrid.DataSource := FRows.Src;
  bar := FGrid.VScrollBar;
  page := FGrid.DataLink.BufferCount;
  bar.Position := 19;                     // the thumb put there
  AssertEquals('the thumb: RecNo = position + 1', 20, ID);
  AssertRowShowsTheRecord('thumb');
  k := VK_DOWN;
  AssertTrue('a line down', bar.ScrollByKey(k));
  AssertEquals('a line: the next record', 21, ID);
  AssertEquals('the bar says so', 20, bar.Position);
  k := VK_NEXT;
  bar.ScrollByKey(k);
  AssertEquals('a page: a window of records', 21 + page, ID);
  AssertRowShowsTheRecord('page');
  k := VK_UP;
  bar.ScrollByKey(k);
  AssertEquals('a line up', 20 + page, ID);
  k := VK_END;
  bar.ScrollByKey(k);
  AssertEquals('the end: the last record', CFixRowCount, ID);
  k := VK_HOME;
  bar.ScrollByKey(k);
  AssertEquals('the start: the first record', 1, ID);
  AssertRowShowsTheRecord('the start');
end;

{ The same moves as RecNo would make could be walked with MoveBy; a sequenced dataset is told
  where to go (LCL sets RecNo), which is one jump whatever the distance. }
procedure TDBGridNavTest.TestTheThumbJumpsByRecNo;
var
  spy: TRecNoSpyDataSet;
  src: TDataSource;
  k: Word;
begin
  spy := TRecNoSpyDataSet.Create(nil);
  src := TDataSource.Create(nil);
  try
    FillRowsTable(spy);
    src.DataSet := spy;
    FGrid.DataSource := src;
    spy.RecNoSets := 0;
    FGrid.VScrollBar.Position := 29;
    AssertEquals('the thumb: one RecNo', 1, spy.RecNoSets);
    AssertEquals('to position + 1', 30, spy.FieldByName('ID').AsInteger);
    k := VK_DOWN;
    FGrid.VScrollBar.ScrollByKey(k);
    AssertEquals('a line: RecNo too', 2, spy.RecNoSets);
    AssertEquals('the next record', 31, spy.FieldByName('ID').AsInteger);
  finally
    FGrid.DataSource := nil;
    src.Free;
    spy.Free;
  end;
end;

procedure TDBGridNavTest.TestNonSequencedBarHasThreePositions;
var
  bar: TTyScrollBar;
begin
  FGrid.DataSource := FNonSeqSrc;
  bar := FGrid.VScrollBar;
  AssertTrue('a full window: a bar', bar.Visible);
  AssertEquals('three positions: 0, 2, 4', 4, bar.Max);
  AssertEquals('a page of two', 2, bar.PageSize);
  AssertEquals('at the start', 0, bar.Position);
  FNonSeq.Next;
  AssertEquals('inside', 2, bar.Position);
  FNonSeq.MoveBy(20);
  AssertEquals('still inside, wherever', 2, bar.Position);
  FNonSeq.Last;
  AssertEquals('at the end', 4, bar.Position);
  FNonSeq.First;
  AssertEquals('at the start again', 0, bar.Position);
end;

procedure TDBGridNavTest.TestNonSequencedBarMovesByDirection;
var
  bar: TTyScrollBar;
  k: Word;
  page: Integer;
begin
  FGrid.DataSource := FNonSeqSrc;
  bar := FGrid.VScrollBar;
  page := FGrid.DataLink.BufferCount;
  k := VK_DOWN;
  bar.ScrollByKey(k);                      // 0 -> 1: one step
  AssertEquals('a line: MoveBy(1)', 2, NonSeqID);
  AssertEquals('the bar back inside', 2, bar.Position);
  AssertRowShowsTheRecord('line');
  k := VK_NEXT;
  bar.ScrollByKey(k);                      // 2 -> 4: more than a step
  AssertEquals('a page: MoveBy(the window)', 2 + page, NonSeqID);
  AssertEquals('inside again', 2, bar.Position);
  bar.Position := 0;                       // the thumb to the top: more than a step up
  AssertEquals('the thumb up: MoveBy(-the window), not the first record', 2, NonSeqID);
  k := VK_UP;
  bar.ScrollByKey(k);                      // 2 -> 1
  AssertEquals('a line up', 1, NonSeqID);
  AssertRowShowsTheRecord('line up');
end;

procedure TDBGridNavTest.TestNoBarWhenEveryRecordFits;
begin
  FGrid.DataSource := FPeople.Src;
  AssertTrue('three records in the window', FGrid.RowCount = 3);
  AssertFalse('no bar', FGrid.VScrollBar.Visible);
  FGrid.DataSource := FRows.Src;
  AssertTrue('forty: a bar', FGrid.VScrollBar.Visible);
  FGrid.DataSource := nil;
  AssertFalse('no dataset: no bar', FGrid.VScrollBar.Visible);
end;

procedure TDBGridNavTest.TestAutoFillKeepsTheRecordBarOnResize;
var
  i: Integer;
begin
  { Design columns, auto-fill and then an active dataset, as in the DBGrid example. }
  FGrid.SetBounds(0, 0, 1000, 572);
  for i := 0 to FRows.DS.FieldCount - 1 do
    FGrid.Columns.Add.FieldName := FRows.DS.Fields[i].FieldName;
  FGrid.AutoFillColumns := True;
  FGrid.DataSource := FRows.Src;
  AssertTrue('more records than the window', FGrid.VScrollBar.Visible);
  AssertFalse('no horizontal bar at startup', FGrid.HScrollBar.Visible);
  FGrid.Width := 950;
  AssertTrue('the records still need the bar', FGrid.VScrollBar.Visible);
  AssertFalse('the columns fit beside the record bar', FGrid.HScrollBar.Visible);
  AssertEquals('full height for the record bar', FGrid.ClientHeight, FGrid.VScrollBar.Height);
  AssertEquals('range in records', CFixRowCount - 1, FGrid.VScrollBar.Max);
  AssertEquals('page in records', FGrid.DataLink.BufferCount, FGrid.VScrollBar.PageSize);
  AssertEquals('room for the indicator and record bar',
    FGrid.ClientWidth - FGrid.VScrollBar.Width - TyDBGridIndicatorWidth, FGrid.Columns.TotalWidth);
end;

{ ============================================================= TDBGridNewRecordTest ===== }

function NewTableOfKind(AKind: TTableKind; ARecords: Integer): TDataSet;
var
  i: Integer;
  defs: TFieldDefs;
begin
  case AKind of
    tkMem: Result := TMemDataset.Create(nil);
    tkDbf: Result := TDbf.Create(nil);
  else
    Result := TBufDataset.Create(nil);
  end;
  defs := Result.FieldDefs;
  defs.Add('ID', ftInteger);
  defs.Add('Name', ftString, 20);
  defs.Add('Flag', ftBoolean);
  defs.Add('Key', ftInteger);
  case AKind of
    tkMem: TMemDataset(Result).CreateTable;
    tkDbf:
      begin
        TDbf(Result).Storage := stoMemory;
        TDbf(Result).TableLevel := 7;
        TDbf(Result).CreateTable;
      end;
  else
    TBufDataset(Result).CreateDataset;
  end;
  Result.Open;
  for i := 1 to ARecords do
    Result.AppendRecord([i, 'Name ' + IntToStr(i), False, i * 10]);
  if AKind = tkSorted then TBufDataset(Result).IndexFieldNames := 'Key';
  if AKind = tkFiltered then
  begin
    Result.Filter := 'ID<>9';
    Result.Filtered := True;
  end;
  Result.First;
end;

procedure TDBGridNewRecordTest.Show(AKind: TTableKind; ARows, ARecords: Integer);
begin
  TearDown;
  NeedDBWidgetSet;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 600, 500);
  FData := NewTableOfKind(AKind, ARecords);
  FSrc := TDataSource.Create(nil);
  FSrc.DataSet := FData;
  FGrid := TDBGridProbe.Create(FForm);
  FGrid.Font.PixelsPerInch := 96;
  FGrid.Parent := FForm;
  FGrid.DefaultRowHeight := 20;
  FGrid.SetBounds(0, 0, 500, 100);
  { How wide the columns are is a matter of the font, and that bar would take a row. }
  FGrid.HorzScrollBarMode := gsbNever;
  FGrid.DataSource := FSrc;
  FGrid.Options := FGrid.Options + [dgMultiselect];
  FGrid.Height := FGrid.HeaderBottom + 20 * ARows + 5;
  FClicks := '';
end;

{ AData, which is freed later, in the place of the table. }
procedure TDBGridNewRecordTest.ShowOther(AData: TDataSet);
begin
  FSrc.DataSet := nil;
  FData.Free;
  FData := AData;
  FSrc.DataSet := AData;
end;

procedure TDBGridNewRecordTest.TearDown;
begin
  FreeAndNil(FLink);
  FreeAndNil(FDetail);
  FreeAndNil(FForm);
  FreeAndNil(FSrc);
  FreeAndNil(FData);
end;

{ Record AOn in row ARow, as far as the table allows, and a new one before it or at the end. The rows
  may go down by one then: a dataset holds ten records, and TDataLink moves a smaller window. }
procedure TDBGridNewRecordTest.PutNew(AOn, ARow: Integer; AAppend: Boolean);
begin
  FData.First;
  FData.MoveBy(AOn - 1 + FGrid.RowCount - 1 - ARow);
  FData.MoveBy(ARow - FGrid.RowCount + 1);
  if AAppend then FData.Append else FData.Insert;
  AssertTrue('setup: a new record', FData.State = dsInsert);
end;

function TDBGridNewRecordTest.ID: Integer;
begin
  Result := FData.FieldByName('ID').AsInteger;
end;

{ The record a row shows. }
function TDBGridNewRecordTest.Seen(ARow: Integer): Integer;
begin
  Result := StrToIntDef(FGrid.Cell(0, ARow), 0);
end;

procedure TDBGridNewRecordTest.HearClick(Column: TTyDBGridColumn);
begin
  FClicks := FClicks + ' ' + IntToStr(ID);
end;

procedure TDBGridNewRecordTest.HearCell(Sender: TObject; ACol, ARow: Integer);
begin
  FClicks := FClicks + ' row' + IntToStr(Seen(ARow));
end;

procedure TDBGridNewRecordTest.Refuse(ADataSet: TDataSet);
begin
  Abort;
end;

procedure TDBGridNewRecordTest.RefuseError(ADataSet: TDataSet; E: EDatabaseError;
  var AAction: TDataAction);
begin
  AAction := daAbort;
end;

procedure TDBGridNewRecordTest.DropIt(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  FData.Cancel;
end;

procedure TDBGridNewRecordTest.GoToIt(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  other: Integer;
begin
  if not FStraight then
  begin
    other := Seen(FGrid.Row - 1);
    FGrid.Row := FGrid.Row - 1;
    AssertEquals('the one the handler wants', other, ID);
  end;
  FGrid.Row := FGrid.CellAt(X, Y).Row;
end;

procedure TDBGridNewRecordTest.DeleteSeven(ADataSet: TDataSet);
begin
  ADataSet.AfterCancel := nil;
  if ADataSet.Locate('ID', 7, []) then ADataSet.Delete;
end;

procedure TDBGridNewRecordTest.BeginAnother(ADataSet: TDataSet);
begin
  ADataSet.AfterCancel := nil;
  ADataSet.Insert;
end;

procedure TDBGridNewRecordTest.CloseIt(ADataSet: TDataSet);
begin
  ADataSet.Close;
end;

procedure TDBGridNewRecordTest.CountScroll(ADataSet: TDataSet);
begin
  Inc(FScrolls);
end;

procedure TDBGridNewRecordTest.HearScroll(ADataSet: TDataSet);
begin
  if ADataSet.State = dsInsert then FHeard := FHeard + ' new'
  else FHeard := FHeard + ' ' + ADataSet.FieldByName('ID').AsString;
  if FDetail = nil then Exit;
  FDetail.Filtered := False;
  FDetail.Filter := 'Key=' + IntToStr(ADataSet.FieldByName('ID').AsInteger);
  FDetail.Filtered := True;
  FDetail.First;
end;

procedure TDBGridNewRecordTest.CloseOnPress(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FData.Close;
end;

procedure TDBGridNewRecordTest.SkipOne(ADataSet: TDataSet);
begin
  ADataSet.AfterScroll := nil;
  ADataSet.Next;
end;

procedure TDBGridNewRecordTest.HearFromNow(ADataSet: TDataSet);
begin
  ADataSet.AfterScroll := @HearScroll;
end;

procedure TDBGridNewRecordTest.HearNoMore(ADataSet: TDataSet);
begin
  ADataSet.AfterScroll := nil;
end;

procedure TDBGridNewRecordTest.EditAgain(Sender: TObject);
begin
  if FData.State = dsBrowse then FData.Edit;
end;

procedure TDBGridNewRecordTest.EditOnce(ADataSet: TDataSet);
begin
  ADataSet.AfterCancel := nil;
  ADataSet.Edit;
end;

procedure TDBGridNewRecordTest.Veto(Sender: TObject; ACol, ARow: Integer; var AAllow: Boolean);
begin
  AAllow := False;
end;

procedure TDBGridNewRecordTest.EditIt(Sender: TObject; ACol, ARow: Integer);
begin
  FGrid.BeginEdit;
end;

procedure TDBGridNewRecordTest.StampAgain(ADataSet: TDataSet);
begin
  ADataSet.Edit;
  ADataSet.FieldByName('Name').AsString := 'stamped';
end;

procedure TDBGridNewRecordTest.HearButton(Sender: TObject; ACol, ARow: Integer);
begin
  FClicks := FClicks + ' ' + IntToStr(Seen(ARow));
end;

procedure TDBGridNewRecordTest.WriteText(Sender: TObject);
begin
  FLink.Field.AsString := 'elsewhere';
end;

procedure TDBGridNewRecordTest.FillIt(ADataSet: TDataSet);
begin
  ADataSet.FieldByName('Name').AsString := 'filled';
end;

{ Every row, from every row a new one can be in: at the top of the table, in the middle, in a window
  that has been scrolled, and at the end; the editor open, or not. Breaks when the rows are counted
  from the new record, and in a TDbf when they are counted at all. }
procedure TDBGridNewRecordTest.TestAClickGoesToTheRecordThatIsSeen;
var
  kind: TTableKind;
  way, row, click, want: Integer;
  what: string;
begin
  for kind in TTableKind do
    for way := 0 to 4 do
      for row := 0 to 5 do
        for click := 0 to 5 do
        begin
          WriteStr(what, kind, ', way ', way, ', from row ', row, ' to ', click, ': ');
          Show(kind);
          case way of
            0: PutNew(row + 1, row, False);     { the window at the top of the table }
            1: PutNew(10, row, False);
            2: PutNew(10, row, True);
            3: begin PutNew(10, row, False); FGrid.Col := 1; FGrid.BeginEdit; end;
            4: begin FData.Last; FData.MoveBy(row - 5); FData.Insert; end;
          end;
          if click = FGrid.Row then Continue;
          want := Seen(click);
          AssertTrue(what + 'setup: a record', want > 0);
          FGrid.ClickCell(3 * (click and 1), click);
          AssertEquals(what + 'the record', want, ID);
          AssertTrue(what + 'the new one is gone', FData.State = dsBrowse);
          AssertEquals(what + 'nothing is added', 20, FData.RecordCount);
          AssertEquals(what + 'its row', want, Seen(FGrid.Row));
          AssertEquals(what + 'its column', 3 * (click and 1), FGrid.Col);
        end;
end;

{ What was typed, or put in by AfterInsert, is posted. Where to differs. }
procedure TDBGridNewRecordTest.TestAClickAfterSomethingWasTyped;
var
  kind: TTableKind;
  way, row, click, want: Integer;
  what: string;
begin
  for kind in TTableKind do
    for way := 0 to 3 do
      for row := 0 to 5 do
        for click := 0 to 5 do
        begin
          WriteStr(what, kind, ', way ', way, ', from row ', row, ' to ', click, ': ');
          Show(kind);
          if way = 3 then FData.AfterInsert := @FillIt;
          PutNew(10, row, way = 1);
          FGrid.Col := 1;
          if way < 2 then FGrid.BeginEdit;
          if way < 2 then FGrid.SetEditorText('typed');
          if way = 2 then FData.FieldByName('Name').AsString := 'typed';
          if (way = 2) and (kind = tkSorted) then FData.FieldByName('Key').AsInteger := 175;
          if click = FGrid.Row then Continue;
          want := Seen(click);
          FGrid.ClickCell(click and 1, click);
          AssertEquals(what + 'the record', want, ID);
          AssertEquals(what + 'with its name', 'Name ' + IntToStr(want), FData.FieldByName('Name').AsString);
          AssertEquals(what + 'its row', want, Seen(FGrid.Row));
          AssertEquals(what + 'one more', 21, FData.RecordCount);
          AssertTrue(what + 'with the text', FData.Locate('Name', BoolToStr(way = 3, 'filled', 'typed'), []));
          AssertTrue(what + 'the new one has it', FData.FieldByName('ID').IsNull or (ID = 0));
        end;
end;

{ No new one, but the record goes away from its row all the same. }
procedure TDBGridNewRecordTest.TestAClickAfterAKeyWasChanged;
var
  click, want: Integer;
begin
  for click := 0 to 5 do
  begin
    Show(tkSorted);
    FData.MoveBy(2);
    if click = 2 then Continue;
    want := Seen(click);
    FData.Edit;
    FData.FieldByName('Key').AsInteger := 155;
    FGrid.ClickCell(1, click);
    AssertEquals('a click on ' + IntToStr(click), want, ID);
    AssertTrue(FData.Locate('ID', 3, []));
    AssertEquals('it went to its place', 16, FData.RecNo - 1 + 2);
  end;
end;

{ The rows go up by one under the mouse. All that comes of the click is about the clicked record. }
procedure TDBGridNewRecordTest.TestTheEventsAndTheMarkOfAClick;

  procedure Click(const AHow: string; ARows: Integer; AShift: TShiftState; AMarks: Integer);
  var
    want: string;
  begin
    want := IntToStr(Seen(FGrid.Row + ARows));
    FClicks := '';
    FGrid.ClickAt(FGrid.CellRect(1, 0).Left + 5, FGrid.CellRect(1, FGrid.Row + ARows).Top + 5, AShift);
    AssertEquals(AHow + ': its events', ' row' + want + ' ' + want, FClicks);
    AssertEquals(AHow + ': marked', AMarks, FGrid.SelectedRows.Count);
    AssertTrue(AHow + ': this one, too', FGrid.SelectedRows.CurrentRowSelected);
  end;

begin
  Show(tkBuf, 9);
  FGrid.OnCellClick := @HearClick;
  FGrid.OnClickCell := @HearCell;
  PutNew(10, 1, False);
  Click('a click', 2, [], 1);
  FData.Insert;
  Click('Ctrl', 2, [ssCtrl], 2);
  FData.Append;
  Click('Shift', -1, [ssShift], 1);
end;

procedure TDBGridNewRecordTest.TestTheCheckBoxOfTheRecordThatIsSeen;
var
  kind: TTableKind;
  want, checked: Integer;
  what: string;
begin
  for kind in TTableKind do
  begin
    WriteStr(what, kind, ': ');
    Show(kind);
    PutNew(10, 1, False);
    want := Seen(4);
    FGrid.ClickCheckBox(2, 4);
    AssertEquals(what + 'the record', want, ID);
    AssertTrue(what + 'its box', FData.FieldByName('Flag').AsBoolean);
    FData.Post;
    checked := 0;
    FData.First;
    while not FData.EOF do
    begin
      if FData.FieldByName('Flag').AsBoolean then Inc(checked);
      FData.Next;
    end;
    AssertEquals(what + 'and no other', 1, checked);
  end;
end;

{ The second press finds the next record under the mouse, and so does a hand that shakes. }
procedure TDBGridNewRecordTest.TestADoubleClickAndADrag;
var
  typed: Boolean;
  x, y: Integer;
begin
  for typed := False to True do
  begin
    Show(tkBuf);
    PutNew(2, 1, False);
    if typed then FData.FieldByName('Name').AsString := 'typed';
    x := FGrid.CellRect(1, 0).Left + 5;
    y := FGrid.CellRect(1, FGrid.Row + 2).Top + 10;
    AssertEquals('setup', 3, Seen(FGrid.Row + 2));
    FGrid.Press(x, y);
    FGrid.DragTo(x, y + 1);
    AssertEquals('the hand shakes', 3, ID);
    FGrid.Release(x, y + 1);
    FGrid.ClickAt(x, y, [ssDouble]);
    FGrid.DblClick;
    AssertEquals('twice', 3, ID);
    AssertTrue('its editor', FGrid.EditorMode);
    AssertEquals('with its text', 'Name 3', FGrid.EditorText);
    FGrid.ClickAt(x, y);
    { one that was typed into stays there, and nothing goes up }
    AssertEquals('then what is there now', 4 - Ord(typed), ID);
  end;

  Show(tkBuf);
  PutNew(2, 1, False);
  FGrid.Press(x, FGrid.CellRect(1, FGrid.Row).Top + 10);
  FGrid.DragTo(x, y);
  AssertEquals('a drag from the new one', 3, ID);
  FGrid.DragTo(x, y + 1);
  AssertEquals('it goes on', 3, ID);
  FGrid.Release(x, y + 1);
end;

{ So many rows on, as the user counts them: the new record is where he is. }
procedure TDBGridNewRecordTest.TestKeysTheWheelAndCode;
var
  kind: TTableKind;
  what: string;

  procedure Check(const AHow: string; AWant: Integer);
  begin
    AssertEquals(what + AHow, AWant, ID);
    AssertTrue(what + AHow + ': gone', FData.State = dsBrowse);
    Show(kind);
    PutNew(8, 1, False);
  end;

begin
  for kind in [tkBuf, tkSorted, tkMem, tkDbf] do
  begin
    WriteStr(what, kind, ': ');
    Show(kind);
    PutNew(8, 1, False);
    FGrid.PressKey(VK_DOWN);
    Check('Down', 8);
    FGrid.PressKey(VK_RETURN);
    Check('Enter', 8);
    FGrid.Col := FGrid.Columns.Count - 1;
    FGrid.PressKey(VK_TAB);
    AssertEquals(what + 'Tab goes to the first column', 0, FGrid.Col);
    Check('Tab', 8);
    WheelTick(FGrid, -120);
    Check('a notch down', 8);
    WheelTick(FGrid, -360);
    Check('three notches', 10);
    WheelTick(FGrid, 120);
    Check('a notch up', 7);
    FGrid.Row := FGrid.Row + 2;
    Check('Row := below', 9);
    FGrid.Row := FGrid.Row - 1;
    Check('Row := above', 7);
    FGrid.PressKey(VK_UP);
    Check('Up', 7);
    FData.Cancel;
    FData.Append;
    FGrid.PressKey(VK_UP);
    Check('Up from an appended one', 20);
    FData.Cancel;
    FData.Append;
    WheelTick(FGrid, 120);
    Check('a notch up from it', 20);
    FData.Cancel;
    FData.Append;
    FGrid.Row := FGrid.Row - 4;
    Check('Row := from it', 17);
  end;
end;

{ Nothing of the target is seen: the rows are counted, without the new one. Neither TDbf, which is on
  its first record then, nor a sorted table are in this. }
procedure TDBGridNewRecordTest.TestPastTheWindow;
var
  kind: TTableKind;
  what: string;

  procedure Check(const AHow: string; AWant: Integer);
  begin
    AssertEquals(what + AHow, AWant, ID);
    Show(kind);
    PutNew(8, 5, False);
  end;

begin
  for kind in [tkBuf, tkMem] do
  begin
    WriteStr(what, kind, ': ');
    Show(kind);
    PutNew(8, 5, False);
    AssertEquals('setup: on the last row', 5, FGrid.Row);
    FGrid.PressKey(VK_DOWN);
    Check('Down', 8);
    WheelTick(FGrid, -120);
    Check('a notch', 8);
    FGrid.PressKey(VK_NEXT);
    Check('PgDn', 13);
    FGrid.PressKey(VK_PRIOR);
    Check('PgUp', 2);
    FData.Cancel;
    FData.Append;
    FGrid.PressKey(VK_PRIOR);
    Check('PgUp from an appended one', 15);
    { EOF stays True here, and it is not at the end }
    FData.Cancel;
    FData.Last;
    FData.Insert;
    FGrid.PressKey(VK_PRIOR);
    Check('PgUp from one before the last', 14);
  end;
end;

{ Nothing moves, and what was typed is still there. }
procedure TDBGridNewRecordTest.TestARefusalKeepsTheRecord;
var
  kind: TTableKind;
  way, row, click, raised: Integer;
  what: string;
begin
  for kind in TTableKind do
    for way := 0 to 3 do
      for click := 0 to 5 do
        begin
          WriteStr(what, kind, ', way ', way, ', a click on ', click, ': ');
          Show(kind);
          PutNew(10, 2, False);
          row := FGrid.Row;
          if click = row then Continue;
          if way > 0 then FData.FieldByName('Name').AsString := 'typed';
          case way of
            0: FData.BeforeCancel := @Refuse;
            1: FData.BeforePost := @Refuse;
            2: FData.FieldByName('Key').Required := True;
            3:
              begin
                FData.FieldByName('Key').Required := True;
                FData.OnPostError := @RefuseError;
              end;
          end;
          raised := 0;
          FGrid.OnCellClick := @HearClick;
          try
            FGrid.ClickCell(1, click);
          except
            on E: Exception do Inc(raised);
          end;
          AssertEquals(what + 'it is told', 1, raised);
          AssertTrue(what + 'the new one is there', FData.State = dsInsert);
          AssertEquals(what + 'in its row', row, FGrid.Row);
          AssertEquals(what + 'with its text', BoolToStr(way > 0, 'typed', ''),
            FData.FieldByName('Name').AsString);
          AssertEquals(what + 'no click', '', FClicks);
          FData.BeforeCancel := nil;
          FData.Cancel;
        end;
end;

{ What loses the focus to the grid may drop it, as another grid does (dgCancelOnExit). That is after
  the press has begun, and before the grid looks what is under the mouse. When all the records are
  shown the last row is gone by then. }
procedure TDBGridNewRecordTest.TestItIsDroppedDuringTheClick;
var
  kind: TTableKind;
  few: Boolean;
  click, want: Integer;
  what: string;
begin
  for kind in TTableKind do
    for few := False to True do
      for click := 0 to 5 do
        begin
          WriteStr(what, kind, ', few ', few, ', a click on ', click, ': ');
          if few then
          begin
            Show(kind, 8, 5);
            PutNew(3, 2, False);
          end
          else
          begin
            Show(kind);
            PutNew(10, 2, False);
          end;
          if click = FGrid.Row then Continue;
          want := Seen(click);
          FGrid.OnMouseDown := @DropIt;
          FGrid.OnCellClick := @HearClick;
          FGrid.ClickCell(1, click);
          AssertEquals(what + 'the record', want, ID);
          AssertEquals(what + 'its row', want, Seen(FGrid.Row));
          AssertEquals(what + 'told', ' ' + IntToStr(want), FClicks);
          AssertTrue(what + 'marked', FGrid.SelectedRows.CurrentRowSelected);
        end;
end;

procedure TDBGridNewRecordTest.TestAHandlerGoesThereItself;
var
  way, click, want: Integer;
begin
  for way := 0 to 1 do
    for click := 0 to 5 do
    begin
      FStraight := way = 1;
      Show(tkBuf);
      PutNew(10, 2, False);
      if click = FGrid.Row then Continue;
      want := Seen(click);
      FGrid.OnMouseDown := @GoToIt;
      FGrid.OnCellClick := @HearClick;
      FScrolls := 0;
      FData.AfterScroll := @CountScroll;
      FGrid.ClickCell(1, click);
      AssertEquals('a click on ' + IntToStr(click), want, ID);
      AssertEquals('told once', ' ' + IntToStr(want), FClicks);
      { it was there already when the grid came to it }
      if FStraight then AssertTrue('one move, or none', FScrolls <= 1);
    end;
end;

{ A handler deletes the record that was clicked on. The click is nobody's: least of all does it check
  the box of the one that is there now. }
procedure TDBGridNewRecordTest.TestTheRecordIsGone;
begin
  Show(tkBuf);
  PutNew(5, 1, False);
  AssertEquals('setup', 7, Seen(FGrid.Row + 3));
  FData.AfterCancel := @DeleteSeven;
  FGrid.OnCellClick := @HearClick;
  FGrid.ClickCheckBox(2, FGrid.Row + 3);
  AssertFalse('it is gone', FData.Locate('ID', 7, []));
  AssertFalse('no box is checked', FData.Locate('Flag', True, []));
  AssertEquals('no click', '', FClicks);
end;

procedure TDBGridNewRecordTest.TestAHandlerBeginsAnotherOrCloses;
begin
  Show(tkBuf);
  PutNew(5, 1, False);
  FData.AfterCancel := @BeginAnother;
  FGrid.OnCellClick := @HearClick;
  FGrid.ClickCell(1, FGrid.Row + 2);
  AssertTrue('the other new one stays', FData.State = dsInsert);
  AssertEquals('in its row', FGrid.DataLink.ActiveRecord, FGrid.Row);
  AssertEquals('no click', '', FClicks);

  Show(tkBuf);
  PutNew(5, 1, False);
  FData.AfterCancel := @CloseIt;
  FGrid.OnCellClick := @HearClick;
  FGrid.ClickCell(1, FGrid.Row + 2);
  AssertFalse('closed', FData.Active);
  AssertEquals('no click', '', FClicks);
end;

{ The dataset goes there in one move. If it is made to go there once more the window jumps: that is
  for a dataset that is somewhere else. }
procedure TDBGridNewRecordTest.TestTheWindowStays;
var
  way, click, want, below: Integer;
  what: string;
begin
  for way := 0 to 4 do
    for click := 0 to 9 do
    begin
      WriteStr(what, 'way ', way, ', a click on ', click, ': ');
      Show(tkBuf, 10, 40);
      if way < 3 then PutNew(20, 4, way = 2)
      else
      begin
        FData.MoveBy(24);
        FData.MoveBy(-5);
        FData.Edit;
      end;
      if way in [1, 3] then FData.FieldByName('Name').AsString := 'typed';
      if click = FGrid.Row then Continue;
      want := Seen(click);
      FScrolls := 0;
      FData.AfterScroll := @CountScroll;
      FGrid.ClickCell(1, click);
      AssertEquals(what + 'the record', want, ID);
      AssertTrue(what + 'one move, or none', FScrolls <= 1);
      { a row that is gone lets the others move by one }
      AssertTrue(what + 'about where it was', Abs(FGrid.Row - click) <= Ord(way in [0, 2]));
      { that press is over }
      FData.First;
      if click = 0 then Continue;
      want := Seen(click);
      FGrid.Row := click;
      AssertEquals(what + 'Row := to the same row later', want, ID);
    end;

  { What is not seen is counted, and there one too few would show. }
  for way := 0 to 2 do
  begin
    Show(tkBuf, 10, 40);
    FData.MoveBy(11);
    if way = 2 then FData.Insert else FData.Edit;
    if way > 0 then FData.FieldByName('Name').AsString := 'typed';
    FGrid.PressKey(VK_NEXT);
    AssertEquals('PgDn, way ' + IntToStr(way), 22 - Ord(way = 2), ID);
  end;
end;

{ The text of another control is written when the record is left, as the dataset asks for it: then the
  new record is not one that nobody has typed into. }
procedure TDBGridNewRecordTest.TestATextOfAnotherControl;
var
  append: Boolean;
  want: Integer;
begin
  for append := False to True do
  begin
    Show(tkBuf);
    PutNew(10, 2, append);
    FLink := TFieldDataLink.Create;
    FLink.DataSource := FSrc;
    FLink.FieldName := 'Name';
    FLink.OnUpdateData := @WriteText;
    FLink.Edit;
    FLink.Modified;
    AssertFalse('setup: the dataset does not know', FData.Modified);
    want := Seen(FGrid.Row - 1);
    FGrid.ClickCell(1, FGrid.Row - 1);
    AssertEquals('the record', want, ID);
    AssertEquals('the new one is kept', 21, FData.RecordCount);
    AssertTrue('with the text', FData.Locate('Name', 'elsewhere', []));
    AssertTrue('and no other has it', FData.FieldByName('ID').IsNull);
  end;
end;

{ A dataset that cannot be counted: a step of the bar is a row. }
procedure TDBGridNewRecordTest.TestAStepOfTheBar;
begin
  Show(tkBuf);
  ShowOther(TNonSeqDataSet.Create(nil));
  FillRowsTable(TBufDataset(FData));
  PutNew(10, 2, False);
  FGrid.VScrollBar.Position := FGrid.VScrollBar.Position + 1;
  AssertEquals('down', 10, ID);
  FData.Insert;
  FGrid.VScrollBar.Position := FGrid.VScrollBar.Position - 1;
  AssertEquals('up', 9, ID);
end;

{ Cancel tells of no scroll, and neither does Post. A program that shows something about the record in
  AfterScroll would go on with the new one, which is gone. It is told once. }
procedure TDBGridNewRecordTest.TestTheProgramHearsOfTheRecord;
var
  kind: TTableKind;
  way: Integer;
  what: string;
begin
  for kind in TTableKind do
    for way := 0 to 12 do
    begin
      WriteStr(what, kind, ', way ', way);
      Show(kind);
      if way in [1, 2] then PutNew(5, 1, True)
      else if way > 10 then PutNew(8, 5, False)      { and nothing is seen of the next one }
      else if way = 8 then PutNew(1, 0, False)
      else PutNew(5, 1, False);
      if (way = 9) and (kind <> tkFiltered) then Continue;
      if way = 9 then
      begin
        { it goes out of the filter when it is posted, and leaves the dataset on the next one }
        FData.Cancel;
        FData.First;
        FData.MoveBy(4);
        FData.Edit;
        FData.FieldByName('ID').AsInteger := 9;
      end;
      FHeard := '';
      FScrolls := 0;
      FData.AfterScroll := @HearScroll;
      FData.BeforeScroll := @CountScroll;
      case way of
        0: FGrid.ClickCell(1, FGrid.Row + 1);
        1: FGrid.ClickCell(1, FGrid.Row - 1);
        2: FGrid.PressKey(VK_UP);
        3: FGrid.PressKey(VK_DOWN);
        4: FGrid.PressKey(VK_RETURN);
        5: WheelTick(FGrid, -120);
        6: FGrid.Row := FGrid.Row + 1;
        7:
          begin
            FGrid.OnMouseDown := @DropIt;
            FGrid.ClickCell(1, FGrid.Row + 1);
          end;
        8: FGrid.ClickCell(1, 1);      { in a TDbf this is where a Cancel goes }
        9: FGrid.ClickCell(1, FGrid.Row + 1);
        10: FGrid.ClickCell(1, FGrid.Row + 2);
        11: FGrid.PressKey(VK_DOWN);
        12: WheelTick(FGrid, -120);
      end;
      AssertTrue(what + ': setup, it is left', FData.State = dsBrowse);
      AssertEquals(what, ' ' + IntToStr(ID), FHeard);
      { BeforeScroll only when it scrolls, and once: a TDbf has to come back from its first record }
      if (way in [0, 3..7]) or (way = 9) or (way = 10) then
        AssertEquals(what + ': before', Ord((way = 10) or (kind = tkDbf)), FScrolls)
      else
        AssertTrue(what + ': before', FScrolls <= 1);
    end;
end;

{ AfterScroll is the program's: what BeforeScroll puts there is what is called, and it stays there. }
procedure TDBGridNewRecordTest.TestTheProgramChangesItsHandlerInTheMove;
var
  kind: TTableKind;
  what: string;
begin
  for kind in TTableKind do
  begin
    WriteStr(what, kind);
    Show(kind);
    PutNew(5, 1, False);
    FHeard := '';
    FScrolls := 0;
    FData.AfterScroll := @CountScroll;
    FData.BeforeScroll := @HearFromNow;
    FGrid.ClickCell(1, FGrid.Row + 2);
    AssertEquals(what + ': the new one', ' ' + IntToStr(ID), FHeard);
    AssertEquals(what + ': the old one', 0, FScrolls);
    FGrid.ClickCell(1, FGrid.Row + 1);
    AssertEquals(what + ': it stays', 0, FScrolls);

    Show(kind);
    PutNew(5, 1, False);
    FScrolls := 0;
    FData.AfterScroll := @CountScroll;
    FData.BeforeScroll := @HearNoMore;
    FGrid.ClickCell(1, FGrid.Row + 2);
    AssertEquals(what + ': none', 0, FScrolls);
    AssertFalse(what + ': and none stays', Assigned(FData.AfterScroll));
  end;
end;

{ Details that a program filters in AfterScroll, and a real master and detail. }
procedure TDBGridNewRecordTest.TestTheDetailsAreThoseOfTheRecord;
var
  detail: TDbf;
  i, rows: Integer;
begin
  Show(tkBuf);
  FDetail := NewTableOfKind(tkBuf, 20);
  FDetail.First;
  while not FDetail.EOF do
  begin
    FDetail.Edit;
    FDetail.FieldByName('Key').AsInteger := (FDetail.FieldByName('ID').AsInteger + 1) div 2;
    FDetail.Post;
    FDetail.Next;
  end;
  FData.AfterScroll := @HearScroll;
  PutNew(5, 1, False);
  AssertTrue('setup: a new one has none', FDetail.IsEmpty);
  FGrid.ClickCell(1, FGrid.Row + 1);
  AssertEquals('setup: the record', 5, ID);
  AssertEquals('filtered', 5, FDetail.FieldByName('Key').AsInteger);

  for rows := 1 to 2 do
  begin
    Show(tkDbf);
    detail := TDbf.Create(nil);
    FDetail := detail;
    detail.Storage := stoMemory;
    detail.TableLevel := 4;
    detail.TableName := 'detail.dbf';
    detail.FieldDefs.Add('N', ftInteger);
    detail.FieldDefs.Add('M', ftInteger);
    detail.CreateTable;
    detail.Open;
    for i := 1 to 40 do detail.AppendRecord([i, (i + 1) div 2]);
    detail.AddIndex('BYM', 'M', []);
    detail.IndexName := 'BYM';
    detail.MasterFields := 'ID';
    detail.MasterSource := FSrc;
    PutNew(5, 1, False);
    AssertTrue('setup: no details of a new one', detail.EOF and detail.BOF);
    FGrid.ClickCell(1, FGrid.Row + rows);
    AssertEquals('setup: the record', 4 + rows, ID);
    AssertEquals('MasterSource', 4 + rows, detail.FieldByName('M').AsInteger);
    detail.MasterSource := nil;
    FreeAndNil(FDetail);
  end;
end;

{ A form that stays in edit: the user has to be able to go on, whatever state the dataset is in. }
procedure TDBGridNewRecordTest.TestARecordThatIsEditedAgainIsLeft;
var
  way, i, want: Integer;
  what: string;
begin
  for way := 0 to 3 do
  begin
    what := 'way ' + IntToStr(way) + ', click ';
    Show(tkBuf, 9);
    if way < 2 then FSrc.OnStateChange := @EditAgain else FData.AfterPost := @StampAgain;
    FData.Edit;
    if Odd(way) then FData.FieldByName('Name').AsString := 'typed';
    for i := 1 to 4 do
    begin
      want := Seen(FGrid.Row + 1);
      FGrid.ClickCell(1, FGrid.Row + 1);
      AssertEquals(what + IntToStr(i), want, ID);
    end;
    FSrc.OnStateChange := nil;
    FData.AfterPost := nil;
    { TDbf is on its first record after the Cancel. In edit there it would write the next Post to it. }
    if way = 3 then
    begin
      Show(tkDbf);
      PutNew(5, 1, False);
      FData.AfterCancel := @EditOnce;
      FGrid.ClickCell(1, FGrid.Row + 1);
      AssertEquals('TDbf: the record', 5, ID);
      FData.Edit;
      FData.FieldByName('Name').AsString := 'typed';
      FData.Post;
      FData.First;
      AssertEquals('TDbf: the first one is as it was', 'Name 1', FData.FieldByName('Name').AsString);
      AssertTrue('TDbf: this one was written', FData.Locate('Name', 'typed', []) and (ID = 5));
    end;
    FData.Insert;
    if way = 0 then
    begin
      FSrc.OnStateChange := @EditAgain;
      want := Seen(FGrid.Row + 1);
      FGrid.ClickCell(1, FGrid.Row + 1);
      AssertEquals('from a new one', want, ID);
      FSrc.OnStateChange := nil;
    end;
    FData.Cancel;
  end;
end;

procedure TDBGridNewRecordTest.TestAHandlerClosesDuringTheMove;
var
  kind: TTableKind;
  way, rows: Integer;
  typed: Boolean;
  what: string;
begin
  for kind in TTableKind do
    for typed := False to True do
      for way := 0 to 4 do
        for rows := 1 to 2 do
        begin
          WriteStr(what, kind, ', typed ', typed, ', way ', way, ', rows ', rows, ': ');
          Show(kind);
          PutNew(5, 1, False);
          if typed then FData.FieldByName('Key').AsInteger := 175;
          FGrid.OnCellClick := @HearClick;
          case way of
            0: FData.BeforeScroll := @CloseIt;
            1: FData.AfterScroll := @CloseIt;
            2: FData.AfterCancel := @CloseIt;
            3: FData.AfterPost := @CloseIt;
            4: FData.AfterScroll := @CloseIt;
          end;
          { nothing is raised }
          if way < 4 then FGrid.ClickCell(1, FGrid.Row + rows)
          else if rows = 1 then FGrid.PressKey(VK_DOWN)
          else FGrid.PressKey(VK_UP);
          if FData.Active then
            AssertTrue(what + 'setup: it was not heard', (way = 0) or (typed = (way = 2)))
          else
            AssertEquals(what + 'no click', '', FClicks);
        end;
  { and before it, when all the rows are shown and the last one is pressed }
  Show(tkBuf, 9, 5);
  PutNew(3, 2, False);
  FGrid.OnMouseDown := @CloseOnPress;
  FGrid.OnCellClick := @HearClick;
  FGrid.ClickCell(1, FGrid.RowCount - 1);
  AssertFalse('setup: closed', FData.Active);
  AssertEquals('no click', '', FClicks);
  AssertTrue('the cursor is not sent out of the grid', FGrid.Row >= 0);
  { BeforeScroll closes it: there is no record AfterScroll could be told of }
  for kind in [tkBuf, tkDbf] do
  begin
    Show(kind);
    PutNew(5, 1, False);
    FData.BeforeScroll := @CloseIt;
    FData.AfterScroll := @CountScroll;
    FScrolls := 0;
    FGrid.ClickCell(1, FGrid.Row + 1 + Ord(kind = tkBuf));
    AssertFalse('setup: closed by BeforeScroll', FData.Active);
    AssertEquals('not told', 0, FScrolls);
  end;
end;

{ What was noted of one press is not taken for the next. }
procedure TDBGridNewRecordTest.TestTheNextPressAndMove;
var
  row, want: Integer;
begin
  { a press goes to another row than the one that was pressed; one that is vetoed there is none }
  Show(tkBuf, 9);
  PutNew(2, 1, False);
  row := FGrid.Row + 2;
  FGrid.ClickCell(1, row);
  AssertEquals('setup: it went up', row - 1, FGrid.Row);
  want := ID;
  FGrid.OnCanClickCell := @Veto;
  FGrid.OnCellClick := @HearClick;
  FGrid.ClickCell(1, row);
  AssertEquals('vetoed: no click', '', FClicks);
  AssertEquals('vetoed: it stays', want, ID);

  { and an editor opens in that row later }
  Show(tkBuf, 9);
  PutNew(2, 1, False);
  row := FGrid.Row + 2;
  FGrid.Row := row;
  AssertEquals('setup: it went up, too', row - 1, FGrid.Row);
  want := Seen(row);
  AssertTrue('the editor opens', FGrid.BeginEdit(1, row));
  AssertEquals('on that record', want, ID);

  { a handler opens the editor on the last row of a small table, which goes with the new record }
  Show(tkBuf, 9, 5);
  PutNew(3, 2, False);
  FGrid.Col := 1;
  FGrid.OnClickCell := @EditIt;
  FGrid.ClickCell(1, FGrid.RowCount - 1);
  AssertEquals('setup: the last one', 5, ID);
  AssertTrue('the editor stays open', FGrid.EditorMode);
end;

{ AfterScroll goes on to another record. The click was on the one it came from: the other one, which is
  in the row that was pressed now, is neither marked nor checked. }
procedure TDBGridNewRecordTest.TestAHandlerGoesOnFromThere;
begin
  Show(tkBuf);
  PutNew(5, 1, False);
  FGrid.OnCellClick := @HearClick;
  FGrid.OnClickCell := @HearCell;
  FData.AfterScroll := @SkipOne;
  FGrid.ClickCheckBox(2, FGrid.Row + 2);
  AssertTrue('setup: it went on', ID > 6);
  AssertEquals('no click', '', FClicks);
  AssertTrue('nothing is written', FData.State = dsBrowse);
  AssertEquals('nothing is marked', 0, FGrid.SelectedRows.Count);
  { and the next press on that row is one }
  FGrid.ClickCell(1, FGrid.Row);
  AssertEquals('then a click', ' row' + IntToStr(ID) + ' ' + IntToStr(ID), FClicks);
end;

procedure TDBGridNewRecordTest.TestUpGoesToTheRecordAbove;
var
  kind: TTableKind;
  what: string;
begin
  for kind in TTableKind do
  begin
    WriteStr(what, kind, ': ');
    Show(kind);
    PutNew(5, 2, False);
    FGrid.PressKey(VK_UP);
    AssertEquals(what + 'above', 4, ID);
    PutNew(5, 2, True);
    FGrid.PressKey(VK_UP);
    AssertEquals(what + 'above the end', 20, ID);
    { EOF is True here and this is not the end }
    FData.Last;
    FData.Insert;
    FGrid.PressKey(VK_UP);
    AssertEquals(what + 'before the last', 19, ID);
    FData.First;
    FData.Insert;
    FGrid.PressKey(VK_UP);
    AssertEquals(what + 'nothing is above the first', 1, ID);
    AssertTrue(what + 'and it is gone', FData.State = dsBrowse);
    PutNew(5, 2, False);
    FGrid.Col := 0;
    AssertTrue(what + 'the editor claims it', FGrid.BeginEdit and FGrid.ChildArrow(VK_UP));
    AssertEquals(what + 'from its editor', 4, ID);
  end;
end;

{ LCL marks no record when a new one is dropped by a key, and with Shift there is none that was left. A
  posted one is left like any other, also when the dataset does not come to the next by itself. }
procedure TDBGridNewRecordTest.TestTheMarkAfterAKey;
var
  key: Word;
begin
  for key in [VK_UP, VK_DOWN] do
  begin
    Show(tkBuf);
    PutNew(5, 2, False);
    FGrid.PressKey(key, [ssShift]);
    AssertTrue('setup: gone', FData.State = dsBrowse);
    AssertEquals('dropped', 0, FGrid.SelectedRows.Count);
  end;
  Show(tkMem);
  PutNew(5, 2, False);
  FData.FieldByName('Name').AsString := 'typed';
  FGrid.PressKey(VK_DOWN);
  AssertEquals('setup: from the end to the one below', 5, ID);
  AssertEquals('posted', 1, FGrid.SelectedRows.Count);
  AssertTrue('this one is marked', FGrid.SelectedRows.CurrentRowSelected);
end;

procedure TDBGridNewRecordTest.TestTheButtonThatWasPressed;
var
  rows, want: Integer;
begin
  for rows := 1 to 3 do
  begin
    Show(tkBuf, 9);
    FGrid.Columns[1].CellDisplay := gcdButton;
    FGrid.OnCellButtonClick := @HearButton;
    PutNew(2, 1, False);
    want := Seen(FGrid.Row + rows);
    with FGrid.CellButtonRect(1, FGrid.Row + rows) do
      FGrid.ClickAt((Left + Right) div 2, (Top + Bottom) div 2);
    AssertEquals('the record', want, ID);
    AssertEquals('its button', ' ' + IntToStr(want), FClicks);
  end;
  { a handler has gone on to another record: that is in the row, and its button was not pressed }
  Show(tkBuf, 9);
  FGrid.Columns[1].CellDisplay := gcdButton;
  FGrid.OnCellButtonClick := @HearButton;
  PutNew(5, 1, False);
  FData.AfterScroll := @SkipOne;
  with FGrid.CellButtonRect(1, FGrid.Row + 2) do
    FGrid.ClickAt((Left + Right) div 2, (Top + Bottom) div 2);
  AssertEquals('nobody''s', '', FClicks);
end;

procedure TDBGridNewRecordTest.TestAnEditorOnAnotherRow;
var
  kind: TTableKind;
  row, want: Integer;
  what: string;
begin
  for kind in TTableKind do
    for row := 0 to 5 do
    begin
      WriteStr(what, kind, ', row ', row, ': ');
      Show(kind);
      PutNew(5, 2, False);
      if row = FGrid.Row then Continue;
      want := Seen(row);
      AssertTrue(what + 'it opens', FGrid.BeginEdit(1, row));
      AssertEquals(what + 'on the record', want, ID);
      AssertEquals(what + 'with its text', 'Name ' + IntToStr(want), FGrid.EditorText);
      FGrid.SetEditorText('edited');
      FGrid.EndEdit(True);
      AssertEquals(what + 'which goes there', 'edited', FData.FieldByName('Name').AsString);
      AssertEquals(what + 'and only there', want, ID);
    end;
  { not where a handler has gone on to }
  Show(tkBuf);
  PutNew(5, 1, False);
  FData.AfterScroll := @SkipOne;
  AssertFalse('no editor', FGrid.BeginEdit(1, FGrid.Row + 2));
  AssertFalse('none is open', FGrid.EditorMode);
end;

{ Above an appended record: the dataset is on the last one then, and that is known without them. }
procedure TDBGridNewRecordTest.TestWithoutBookmarks;
var
  few: Boolean;
  i, want: Integer;
  data: TMarklessDataSet;
begin
  for few := False to True do
    for i := 1 to 3 do
    begin
      Show(tkBuf, 12);
      data := TMarklessDataSet.Create(nil);
      ShowOther(data);
      data.FieldDefs.Add('ID', ftInteger);
      data.CreateTable;
      data.Open;
      while data.RecordCount < 30 - 24 * Ord(few) do data.AppendRecord([data.RecordCount + 1]);
      data.Append;
      AssertTrue('setup: it has none', data.GetBookmark = nil);
      want := Seen(FGrid.Row - i);
      FGrid.ClickCell(0, FGrid.Row - i);
      AssertEquals('the record ' + IntToStr(i) + ' above', want, ID);
      AssertTrue('the new one is gone', data.State = dsBrowse);
    end;
end;

{ ------------------------------------------------ the bar beside a new record, #793 ----- }

{ The bar shows the place of the record, and a new one has that of the one it is put before. In the last
  row of a grid of ten rows or more the dataset does not hold that one. }
procedure TDBGridNewRecordTest.TestTheBarIsWhereTheNewRecordIs;
const
  CPlaces: array[0..6] of Integer = (1, 2, 11, 12, 20, 39, 40);
var
  kind: TTableKind;
  rows, i, place: Integer;
  what: string;
begin
  for kind in TTableKind do
    for rows := 1 to 13 do
      for i := 0 to High(CPlaces) do
      begin
        WriteStr(what, kind, ', rows ', rows, ', before ', CPlaces[i], ': ');
        Show(kind, rows, 40);
        FData.First;
        FData.MoveBy(CPlaces[i] - 1);
        place := FGrid.VScrollBar.Position;
        if kind = tkFiltered then AssertTrue(what + 'three positions', place in [0, 2, 4])
        else AssertEquals(what + 'setup', CPlaces[i] - 1, place);
        FData.Insert;
        { in the middle, also when it is before the first: that is not the start any more }
        if (kind = tkFiltered) and (place = 0) then place := 2;
        AssertEquals(what + 'inserted', place, FGrid.VScrollBar.Position);
        FData.FieldByName('Name').AsString := 'typed';
        AssertEquals(what + 'typed', place, FGrid.VScrollBar.Position);
        FData.Cancel;
        FData.First;
        FData.MoveBy(CPlaces[i] - 1);
        FData.Append;
        AssertEquals(what + 'appended', FGrid.VScrollBar.Max, FGrid.VScrollBar.Position);
      end;
end;

{ Asking for the numbers leaves the dataset where it was, for a Cancel and for a Post. TSdfDataSet
  has a cursor that goes along with what it is asked. }
procedure TDBGridNewRecordTest.TestTheRecordGoesWhereItWasPut;
var
  sdf: TSdfDataSet;
  lines: TStringList;
  name, what: string;
  post: Boolean;
  rows, i: Integer;
begin
  name := GetTempDir(False) + 'ty_newrecord_' + IntToStr(GetProcessID) + '.csv';
  lines := TStringList.Create;
  try
    for post := False to True do
      for rows := 6 to 13 do
      begin
        WriteStr(what, 'post ', post, ', rows ', rows, ', ');
        Show(tkBuf, rows, 40);
        FData.MoveBy(14);
        FData.Insert;
        if post then FData.FieldByName('Name').AsString := 'typed';
        if post then FData.Post else FData.Cancel;
        AssertEquals(what + 'TBufDataset', 15, FData.RecNo);
        AssertEquals(what + 'with its text', BoolToStr(post, 'typed', 'Name 15'),
          FData.FieldByName('Name').AsString);

        Show(tkBuf, rows);
        lines.Clear;
        lines.Add('ID,Name');
        for i := 1 to 40 do lines.Add(IntToStr(i) + ',n');
        lines.SaveToFile(name);
        sdf := TSdfDataSet.Create(nil);
        ShowOther(sdf);
        sdf.FileName := name;
        sdf.FirstLineAsSchema := True;
        sdf.Open;
        sdf.MoveBy(14);
        sdf.Insert;
        AssertEquals(what + 'setup: the bar', 14, FGrid.VScrollBar.Position);
        if post then sdf.FieldByName('Name').AsString := 'typed';
        if post then sdf.Post else sdf.Cancel;
        AssertEquals(what + 'TSdfDataSet', 15, sdf.RecNo);
        AssertEquals(what + 'the same record', BoolToStr(post, 'typed', 'n'),
          sdf.FieldByName('Name').AsString);
        TearDown;
      end;
  finally
    lines.Free;
    DeleteFile(name);
  end;
end;

procedure TDBGridNewRecordTest.TestTheBarOfAnEmptyTable;
var
  kind: TTableKind;
  append: Boolean;
  what: string;
begin
  for kind in TTableKind do
    for append := False to True do
    begin
      WriteStr(what, kind, ', append ', append, ': ');
      Show(kind, 6, 0);
      FGrid.VertScrollBarMode := gsbAlways;
      if append then FData.Append else FData.Insert;
      if kind <> tkFiltered then AssertEquals(what + 'the bar', 0, FGrid.VScrollBar.Position);
      FGrid.PressKey(VK_UP);
      AssertTrue(what + 'empty again', FData.IsEmpty);
    end;
end;

procedure TDBGridNewRecordTest.TestAStepOfTheBarIsThatOfTheKeys;
const
  CSteps: array[0..3] of Integer = (1, -1, 9, -9);
  CWant: array[0..3] of Integer = (20, 19, 28, 11);
  CKeys: array[0..3] of Word = (VK_DOWN, VK_UP, VK_NEXT, VK_PRIOR);
var
  kind: TTableKind;
  typed, bar: Boolean;
  i: Integer;
  what: string;
begin
  for kind in [tkBuf, tkSorted, tkMem, tkDbf] do
    for typed := False to True do
      for bar := False to True do
        for i := 0 to 3 do
        begin
          { past the window: TestPastTheWindow }
          if (i > 1) and ((kind = tkDbf) or (typed and (kind <> tkBuf))) then Continue;
          WriteStr(what, kind, ', typed ', typed, ', bar ', bar, ', step ', CSteps[i]);
          Show(kind, 9, 60);
          PutNew(20, 4, False);
          if typed then FData.FieldByName('Name').AsString := 'typed';
          if bar then FGrid.VScrollBar.Position := FGrid.VScrollBar.Position + CSteps[i]
          else FGrid.PressKey(CKeys[i]);
          AssertEquals(what, CWant[i], ID);
          AssertTrue(what + ': left', FData.State = dsBrowse);
          AssertEquals(what + ': and the bar', FData.RecNo - 1, FGrid.VScrollBar.Position);
        end;
  { and up from the end }
  Show(tkBuf, 9, 60);
  FData.Append;
  FGrid.VScrollBar.Position := FGrid.VScrollBar.Position - 1;
  AssertEquals('up from an appended one', 60, ID);
end;

procedure TDBGridNewRecordTest.TestTheThumbGoesToTheRecordUnderIt;
var
  kind: TTableKind;
  what: string;
begin
  for kind in [tkBuf, tkSorted, tkMem, tkDbf] do
  begin
    WriteStr(what, kind, ': ');
    Show(kind, 9, 60);
    PutNew(20, 4, False);
    FGrid.VScrollBar.Position := 49;
    AssertEquals(what + 'far away', 50, ID);
    PutNew(20, 4, False);
    { the mouse holds the thumb, and the first step drops the record }
    THeldBar(FGrid.VScrollBar).FDragging := True;
    FGrid.VScrollBar.Position := 20;
    AssertEquals(what + 'held, one on', 21, ID);
    AssertEquals(what + 'the thumb stays in the hand', 20, FGrid.VScrollBar.Position);
    FGrid.VScrollBar.Position := 21;
    AssertEquals(what + 'and one more', 22, ID);
    THeldBar(FGrid.VScrollBar).FDragging := False;
  end;
end;

procedure TDBGridNewRecordTest.TestTheBarAndOtherNumbers;
var
  data: TNumberDataSet;
  asked: Integer;
begin
  Show(tkBuf, 12);
  data := TNumberDataSet.Create(nil);
  ShowOther(data);
  FillRowsTable(data);
  data.MoveBy(19);
  data.OfANewOne := 8;
  data.Insert;
  AssertEquals('it has a number for a new one', 7, FGrid.VScrollBar.Position);
  data.Cancel;
  data.OfANewOne := 0;
  data.OfAll := -1;
  data.Asked := 0;
  data.MoveBy(1);
  asked := data.Asked;
  data.OfAll := 0;
  data.MoveBy(-1);
  AssertEquals('without a new one it is not asked twice', asked, data.Asked - asked);
  data.OfAll := -1;
  data.Insert;
  AssertEquals('it has none for any', 0, FGrid.VScrollBar.Position);
  data.Cancel;
  AssertEquals('and is where it was', 20, ID);
end;

{ Nothing more than before is asked without a new record, and nothing for a paint. }
procedure TDBGridNewRecordTest.TestTheBarAsksOnlyWhenARecordIsNew;
var
  data: TNumberDataSet;
  bmp: TBitmap;
  way, updates: Integer;
begin
  Show(tkBuf, 12);
  data := TNumberDataSet.Create(nil);
  ShowOther(data);
  FillRowsTable(data);
  data.MoveBy(19);
  data.Asked := 0;
  data.MoveBy(1);
  updates := data.Asked;
  AssertTrue('setup: once for each time the bar is set', updates in [1, 2]);
  data.Edit;
  data.Asked := 0;
  data.Post;
  AssertTrue('nor in edit', data.Asked <= 2 * updates);
  bmp := TBitmap.Create;
  try
    bmp.SetSize(FGrid.Width, FGrid.Height);
    for way := 0 to 2 do
    begin
      if way = 1 then data.Insert;
      if way = 2 then data.Append;
      data.Asked := 0;
      TPaintCrack(TCustomControl(FGrid)).PaintWindow(bmp.Canvas.Handle);
      AssertEquals('a paint', 0, data.Asked);
    end;
  finally
    bmp.Free;
  end;
end;

initialization
  RegisterTest(TDBGridNavTest);
  RegisterTest(TDBGridNewRecordTest);
end.
