unit test.grid.alwaysshow;
{$mode objfpc}{$H+}

{ #462: goAlwaysShowEditor on the string grid and dgAlwaysShowEditor on the DB grid -- the cell
  editor stays open on the cursor's cell while the grid has the focus.

  TGridAlwaysShowTest runs headless. Without a shown form nothing holds the focus, so it covers
  what does not ask for one: an open edit that follows the cursor (it held the focus and
  closing it handed it away), Esc / Enter / Tab in the editor, the cells that get no editor,
  the ellipsis button left free, the option's bit. TGridAlwaysShowFocusTest shows the form
  (off screen) and drives the real focus: the editor opens when the focus comes to the grid,
  never takes it from outside, and follows a real click. TDBGridAlwaysShowTest: the DB grid
  maps the option, leaves a visited record browsing until the first change, and keeps the
  editor on the record a move ends on. }

interface

uses
  Classes, SysUtils, Types, LazUTF8, Controls, Forms, StdCtrls, LCLType, LCLIntf, LMessages, DB, DBGrids,
  fpcunit, testregistry,
  tyControls.Types, tyControls.Columns, tyControls.Edit, tyControls.MaskEdit, tyControls.Grid,
  tyControls.DB.Grid, dbfixtures;

type
  TAlwaysGrid = class(TTyStringGrid)
  public
    function EditorText: string;
    procedure TypeInEditor(const S: string);
    function KeyTo(AChild: TWinControl; AKey: Word): Boolean;
    function EditorBox: TRect;
    procedure PressInEditor(AKey: Word; AShift: TShiftState);
    function EllipsisBox(ACol, ARow: Integer): TRect;
    function CellBox(ACol, ARow: Integer): TRect;
    function GetEdgeSearches: Integer;
    procedure SetEdgeSearches(AValue: Integer);
    property EdgeSearches: Integer read GetEdgeSearches write SetEdgeSearches;
  end;

  { An editor that does not open on the cell's own value (as the DB grid's does when it brings
    back a refused value): EditUntouched never holds for it. }
  TDraftAlwaysGrid = class(TAlwaysGrid)
  protected
    function EditorOpensOnTheCell: Boolean; override;
  end;

  TGridAlwaysShowTest = class(TTestCase)
  private
    FForm: TForm;
    FGrid: TAlwaysGrid;
    procedure MaskColumn1(AGrid: TAlwaysGrid);
    procedure Build(ACols, ARows: Integer);
    procedure NoEditOnColumn2(Sender: TObject; ACol, ARow: Integer; var ACanEdit: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheOptionIsOffAndAppendedLast;
    procedure TestTheEditorFollowsTheCursor;
    procedure TestWithoutTheOptionTheEditorStaysClosed;
    procedure TestNoEditorWhereTheCellCannotBeEdited;
    procedure TestNoEditorOnACheckBoxCell;
    procedure TestReadOnlyTurnsItOff;
    procedure TestEscDropsTheTypingAndStaysOpen;
    procedure TestEnterWritesAndGoesOnEditing;
    procedure TestTabGoesOnEditingInTheNextCell;
    procedure TestTheEllipsisButtonStaysFree;
    procedure TestArrowsAtTheEndsOfTheTextMoveTheCell;
    procedure TestAMaskedCellLeftUntouchedLetsTheCursorGo;
    procedure TestAMaskedCellTypedShortStillRefuses;
    procedure TestRightToLeftArrowsLeaveAtTheEdgeOnScreen;
    procedure TestArrowsOnLongTextDoNoEdgeSearch;
    procedure TestLeftToRightSelectionRuleIsLcls;
    procedure TestTabLeavesAnUntouchedMaskedCell;
    procedure TestUpDownDoNotReportTheEditorTheMoveOpened;
  end;

  TGridAlwaysShowFocusTest = class(TTestCase)
  private
    FForm: TForm;
    FPark: TTyEdit;
    FGrid: TAlwaysGrid;
    procedure ClickCell(ACol, ARow: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheFocusComingInOpensTheEditor;
    procedure TestNoEditorWhileTheFocusIsOutside;
    procedure TestAClickOpensTheEditorOnTheClickedCell;
    procedure TestAnArrowOffAReadOnlyCellOpensTheNext;
    procedure TestTheFocusLeavingWritesAndCloses;
    procedure TestAClickLeavesAnUntouchedMaskedCell;
  end;

  TAlwaysDBGrid = class(TTyDBGrid)
  public
    function EditorText: string;
    procedure SetEditorText(const S: string);
    function ChildArrow(AKey: Word): Boolean;
    procedure PressKeyInEditor(AKey: Word);
    procedure OpenAlwaysShown;
    procedure MoveTheBar(APosition: Integer);
  end;

  TDBGridAlwaysShowTest = class(TTestCase)
  private
    FForm: TForm;
    FRows: TDbRowsFixture;
    FGrid: TAlwaysDBGrid;
    function DS: TDataSet;
    function NameCol: Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheOptionReachesTheStringGrid;
    procedure TestRowSelectDropsIt;
    procedure TestAVisitedRecordStaysBrowsing;
    procedure TestTheFirstChangeEditsTheRecord;
    procedure TestTheEditorFollowsTheRecord;
    procedure TestNoEditorWhenTheSourceDoesNotAutoEdit;
    procedure TestTheBarTakesTheEditorAlong;
    procedure TestAMoveFromCodeKeepsTheEditor;
    procedure TestAPostFromCodeBringsTheEditorBack;
    procedure TestAMaskedNullLeftUntouchedLetsTheRecordGo;
    procedure TestAMaskedFieldTypedShortStillRefuses;
    procedure TestASecondEscCancelsTheRecord;
    procedure TestEscOnAnUntouchedEditorCancelsTheRecord;
    procedure TestTypedThenErasedNeedsASecondEsc;
  end;

implementation

uses
  test.db.edits;

{ ---- TAlwaysGrid ---- }

function TAlwaysGrid.EditorText: string;
begin
  Result := '';
  if EditorControl is TTyEdit then Result := TTyEdit(EditorControl).Text;
end;

procedure TAlwaysGrid.TypeInEditor(const S: string);
begin
  if EditorControl is TTyEdit then TTyEdit(EditorControl).Text := S;
end;

function TAlwaysGrid.KeyTo(AChild: TWinControl; AKey: Word): Boolean;
begin
  Result := AChild.Perform(CN_KEYDOWN, AKey, 0) <> 0;
  if not Result then Result := AChild.Perform(LM_KEYDOWN, AKey, 0) <> 0;
end;

function TAlwaysGrid.EditorBox: TRect;
begin
  Result := Rect(0, 0, 0, 0);
  if EditorControl <> nil then Result := EditorControl.BoundsRect;
end;

procedure TAlwaysGrid.PressInEditor(AKey: Word; AShift: TShiftState);
var
  k: Word;
  ed: TWinControl;
begin
  k := AKey;
  ed := InplaceEditor;
  if (ed <> nil) and Assigned(TTyEdit(ed).OnKeyDown) then TTyEdit(ed).OnKeyDown(ed, k, AShift);
end;

function TAlwaysGrid.EllipsisBox(ACol, ARow: Integer): TRect;
begin
  Result := EllipsisRect(ACol, ARow);
end;

function TAlwaysGrid.CellBox(ACol, ARow: Integer): TRect;
begin
  Result := CellVisibleRect(ACol, ARow);
end;

function TAlwaysGrid.GetEdgeSearches: Integer;
begin
  Result := EditorEdgeSearchCount;
end;

procedure TAlwaysGrid.SetEdgeSearches(AValue: Integer);
begin
  EditorEdgeSearchCount := AValue;
end;

function TDraftAlwaysGrid.EditorOpensOnTheCell: Boolean;
begin
  Result := False;
end;

{ ---- TGridAlwaysShowTest ---- }

{ Column 1 masked '000;0;_', every cell filled ('123') but row 2, empty. }
procedure TGridAlwaysShowTest.MaskColumn1(AGrid: TAlwaysGrid);
var
  col: TTyGridColumn;
  i: Integer;
begin
  col := AGrid.Header.Columns.Items[1] as TTyGridColumn;
  col.EditorKind := gekMask;
  col.EditMask := '000;0;_';
  for i := 0 to AGrid.RowCount - 1 do AGrid.Cells[1, i] := '123';
  AGrid.Cells[1, 2] := '';
  AGrid.Options := AGrid.Options + [goAlwaysShowEditor];
end;

procedure TGridAlwaysShowTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 700, 500);
end;

procedure TGridAlwaysShowTest.TearDown;
begin
  FreeAndNil(FForm);
  FGrid := nil;
end;

procedure TGridAlwaysShowTest.Build(ACols, ARows: Integer);
var
  i, r: Integer;
  c: TTyColumn;
begin
  FGrid := TAlwaysGrid.Create(FForm);
  FGrid.Parent := FForm;
  FGrid.Font.PixelsPerInch := 96;
  FGrid.SetBounds(0, 0, 420, 240);
  for i := 0 to ACols - 1 do
  begin
    c := FGrid.Header.Columns.Add as TTyColumn;
    c.Width := 90;
    c.Text := 'C' + IntToStr(i);
  end;
  FGrid.RowCount := ARows;
  for r := 0 to ARows - 1 do
    for i := 0 to ACols - 1 do
      FGrid.Cells[i, r] := Format('%d.%d', [i, r]);
end;

procedure TGridAlwaysShowTest.NoEditOnColumn2(Sender: TObject; ACol, ARow: Integer;
  var ACanEdit: Boolean);
begin
  if ACol = 2 then ACanEdit := False;
end;

{ Off by default -- a form written before it behaves as before -- and appended at the end of
  the set, where an option has to go (test.grid.options pins every ordinal). }
procedure TGridAlwaysShowTest.TestTheOptionIsOffAndAppendedLast;
begin
  Build(2, 3);
  AssertFalse('off on a new grid', goAlwaysShowEditor in FGrid.Options);
  AssertFalse('not in the defaults', goAlwaysShowEditor in TyDefaultGridOptions);
  AssertFalse('so nothing keeps an editor open', FGrid.EditorAlwaysShown);
  AssertEquals('the last member', Ord(High(TTyGridOption)), Ord(goAlwaysShowEditor));
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  AssertTrue('on: it keeps one open', FGrid.EditorAlwaysShown);
  AssertTrue('and reads back', goAlwaysShowEditor in FGrid.Options);
end;

{ The edit open on a cell goes with the cursor: Row moves it, and the editor opens on the new
  cell with that cell's text. Mutation: MoveCursor without ShowAlwaysShownEditor. }
procedure TGridAlwaysShowTest.TestTheEditorFollowsTheCursor;
begin
  Build(3, 6);
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  AssertTrue('setup: editing', FGrid.BeginEdit(1, 1));
  FGrid.Row := 3;
  AssertTrue('still editing after the move', FGrid.Editing);
  AssertEquals('on the new row', 3, FGrid.Row);
  AssertEquals('the editor shows the new cell', '1.3', FGrid.EditorText);
  FGrid.Col := 0;
  AssertTrue('and after a move sideways', FGrid.Editing);
  AssertEquals('the editor shows that cell', '0.3', FGrid.EditorText);
  AssertTrue('the editor sits on its cell',
    EqualRect(FGrid.EditorBox, FGrid.CellBox(0, 3)));
end;

{ The option off, a move closes the edit as it always did. }
procedure TGridAlwaysShowTest.TestWithoutTheOptionTheEditorStaysClosed;
begin
  Build(3, 6);
  AssertTrue('setup: editing', FGrid.BeginEdit(1, 1));
  FGrid.Row := 3;
  AssertFalse('the move closed it', FGrid.Editing);
end;

{ A cell the host refuses (OnCanEditCell) and a read-only column get no editor; the edit that
  followed the cursor there ends. Mutation: ShowAlwaysShownEditor without the CanEditCell
  path (BeginEdit asks it) is covered by the refusal itself. }
procedure TGridAlwaysShowTest.TestNoEditorWhereTheCellCannotBeEdited;
begin
  Build(4, 6);
  (FGrid.Header.Columns.Items[3] as TTyGridColumn).ReadOnly := True;
  FGrid.OnCanEditCell := @NoEditOnColumn2;
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  AssertTrue('setup: editing', FGrid.BeginEdit(1, 1));
  FGrid.Col := 2;
  AssertFalse('a cell OnCanEditCell refuses: no editor', FGrid.Editing);
  AssertTrue('setup again', FGrid.BeginEdit(1, 1));
  FGrid.Col := 3;
  AssertFalse('a read-only column: no editor', FGrid.Editing);
end;

{ A check box toggles on a click; opening its "editor" would toggle it on every visit.
  Mutation: drop gekCheckBox from the kinds ShowAlwaysShownEditor leaves alone. }
procedure TGridAlwaysShowTest.TestNoEditorOnACheckBoxCell;
begin
  Build(3, 6);
  (FGrid.Header.Columns.Items[2] as TTyGridColumn).EditorKind := gekCheckBox;
  FGrid.Cells[2, 1] := '';
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  AssertTrue('setup: editing', FGrid.BeginEdit(1, 1));
  FGrid.Col := 2;
  AssertFalse('the check box cell: no editor', FGrid.Editing);
  AssertFalse('and it was not toggled by the visit', FGrid.CellChecked(2, 1));
end;

{ ReadOnly (= Options without goEditing) keeps nothing open. Mutation: EditorAlwaysShown
  without "not FReadOnly". }
procedure TGridAlwaysShowTest.TestReadOnlyTurnsItOff;
begin
  Build(3, 6);
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  FGrid.ReadOnly := True;
  AssertFalse('a read-only grid keeps no editor open', FGrid.EditorAlwaysShown);
  FGrid.ReadOnly := False;
  AssertTrue('editable again', FGrid.EditorAlwaysShown);
end;

{ Esc drops what was typed; the editor that stays shows the cell's value again. Mutation: the
  Esc branch of EditorKeyDown without ShowAlwaysShownEditor. }
procedure TGridAlwaysShowTest.TestEscDropsTheTypingAndStaysOpen;
var
  ed: TWinControl;
begin
  Build(3, 6);
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  AssertTrue('setup: editing', FGrid.BeginEdit(1, 1));
  ed := FGrid.InplaceEditor;
  FGrid.TypeInEditor('typed');
  FGrid.KeyTo(ed, VK_ESCAPE);
  AssertEquals('the cell kept its value', '1.1', FGrid.Cells[1, 1]);
  AssertTrue('the editor is open again', FGrid.Editing);
  AssertEquals('showing the cell', '1.1', FGrid.EditorText);
  AssertEquals('on the same cell', 1, FGrid.Row);
end;

{ Enter writes the cell and the edit goes on a row down; on the last row it stays there.
  Mutation: the Enter branch without its ShowAlwaysShownEditor (the last row). }
procedure TGridAlwaysShowTest.TestEnterWritesAndGoesOnEditing;
var
  ed: TWinControl;
begin
  Build(3, 3);
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  AssertTrue('setup: editing', FGrid.BeginEdit(1, 1));
  ed := FGrid.InplaceEditor;
  FGrid.TypeInEditor('new');
  FGrid.KeyTo(ed, VK_RETURN);
  AssertEquals('written', 'new', FGrid.Cells[1, 1]);
  AssertEquals('a row down', 2, FGrid.Row);
  AssertTrue('editing there', FGrid.Editing);
  AssertEquals('showing that cell', '1.2', FGrid.EditorText);
  ed := FGrid.InplaceEditor;
  FGrid.TypeInEditor('last');
  FGrid.KeyTo(ed, VK_RETURN);
  AssertEquals('the last row written', 'last', FGrid.Cells[1, 2]);
  AssertEquals('no row below: the cursor stays', 2, FGrid.Row);
  AssertTrue('and the editor is open on it again', FGrid.Editing);
end;

{ Tab writes and the edit goes on in the next cell. Mutation: ChildKey's Tab without its
  ShowAlwaysShownEditor (the grid has no focus here to open one by). }
procedure TGridAlwaysShowTest.TestTabGoesOnEditingInTheNextCell;
var
  ed: TWinControl;
begin
  Build(3, 3);
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  AssertTrue('setup: editing', FGrid.BeginEdit(0, 0));
  ed := FGrid.InplaceEditor;
  FGrid.TypeInEditor('a');
  AssertTrue('Tab is the grid''s', FGrid.KeyTo(ed, VK_TAB));
  AssertEquals('written', 'a', FGrid.Cells[0, 0]);
  AssertEquals('the next column', 1, FGrid.Col);
  AssertTrue('editing there', FGrid.Editing);
  AssertEquals('showing that cell', '1.0', FGrid.EditorText);
end;

{ The editor that stays open leaves a gekEllipsis cell its '…' button: covered, the button of
  the cell the user is on could never be clicked. Mutation: WidenEditorRect without the
  ellipsis carve-out. }
procedure TGridAlwaysShowTest.TestTheEllipsisButtonStaysFree;
var
  btn, box: TRect;
begin
  Build(3, 3);
  (FGrid.Header.Columns.Items[1] as TTyGridColumn).EditorKind := gekEllipsis;
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  AssertTrue('setup: editing', FGrid.BeginEdit(1, 1));
  btn := FGrid.EllipsisBox(1, 1);
  box := FGrid.EditorBox;
  AssertFalse('setup: the cell has a button', IsRectEmpty(btn));
  AssertTrue('the editor ends before the button', box.Right <= btn.Left);
  AssertEquals('and starts where the cell does', FGrid.CellBox(1, 1).Left, box.Left);
end;

{ The grid's moves come through the editor it keeps open, as VCL's in-place editor sends them
  on: Left at the start of the text and Right at its end move the cell, inside the text they
  move the caret; PgDn pages. Mutation: ForwardsToTheGrid answering False. }
procedure TGridAlwaysShowTest.TestArrowsAtTheEndsOfTheTextMoveTheCell;
var
  ed: TTyEdit;
begin
  Build(3, 30);
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  AssertTrue('setup: editing', FGrid.BeginEdit(1, 1));
  ed := FGrid.InplaceEditor as TTyEdit;
  ed.SelLength := 0;
  ed.SelStart := 1;
  FGrid.PressInEditor(VK_LEFT, []);
  AssertEquals('inside the text Left stays the editor''s', 1, FGrid.Col);
  ed.SelLength := 0;
  ed.SelStart := 0;
  FGrid.PressInEditor(VK_LEFT, []);
  AssertEquals('at its start Left moves the cell', 0, FGrid.Col);
  AssertTrue('editing there', FGrid.Editing);
  ed := FGrid.InplaceEditor as TTyEdit;
  ed.SelLength := 0;
  ed.SelStart := Length(ed.Text);
  FGrid.PressInEditor(VK_RIGHT, []);
  AssertEquals('at its end Right moves the cell', 1, FGrid.Col);
  AssertTrue('editing there too', FGrid.Editing);
  FGrid.PressInEditor(VK_NEXT, []);
  AssertTrue('PgDn pages', FGrid.Row > 1);
  AssertTrue('editing on the row it reached', FGrid.Editing);
  AssertEquals('that row''s cell', Format('1.%d', [FGrid.Row]), FGrid.EditorText);
end;

{ #531. A masked column, the editor kept open: the user only arrows down it. The editor the
  option opens on an empty cell (row 2) and on a short one (row 3) was refused for not filling
  the mask -- arriving raised, and the cursor could not leave. Untouched, they let it go and
  keep their values. Mutation: MaskUnfilled without the untouched-auto-opened exception, or
  ChildKey reporting an editor that the move reopened. }
procedure TGridAlwaysShowTest.TestAMaskedCellLeftUntouchedLetsTheCursorGo;
var
  col: TTyGridColumn;
  i: Integer;
  errors: string;
begin
  Build(3, 6);
  col := FGrid.Header.Columns.Items[1] as TTyGridColumn;
  col.EditorKind := gekMask;
  col.EditMask := '000;0;_';
  for i := 0 to 5 do FGrid.Cells[1, i] := '123';
  FGrid.Cells[1, 2] := '';
  FGrid.Cells[1, 3] := '12';
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  AssertTrue('setup: editing row 1', FGrid.BeginEdit(1, 1));
  errors := '';
  for i := 1 to 4 do
    try
      FGrid.KeyTo(FGrid.InplaceEditor, VK_DOWN);
    except
      on E: Exception do errors := errors + Format('[row %d: %s] ', [FGrid.Row, E.Message]);
    end;
  AssertEquals('no error on the way down', '', errors);
  AssertEquals('four Downs reached row 5', 5, FGrid.Row);
  AssertTrue('editing there', FGrid.Editing);
  AssertEquals('the empty cell kept its value', '', FGrid.Cells[1, 2]);
  AssertEquals('the short cell kept its value', '12', FGrid.Cells[1, 3]);
end;

{ #531. On a masked cell the option opened, a value the user typed that does not fill the
  mask is refused as before: the mask's error, and the cursor stays. Mutation: skip the mask
  check for every editor the option opened, typed into or not. }
procedure TGridAlwaysShowTest.TestAMaskedCellTypedShortStillRefuses;
var
  col: TTyGridColumn;
  i: Integer;
  raised: string;
begin
  Build(3, 6);
  col := FGrid.Header.Columns.Items[1] as TTyGridColumn;
  col.EditorKind := gekMask;
  col.EditMask := '000;0;_';
  for i := 0 to 5 do FGrid.Cells[1, i] := '123';
  FGrid.Cells[1, 2] := '';
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  AssertTrue('setup: editing row 1', FGrid.BeginEdit(1, 1));
  try
    FGrid.KeyTo(FGrid.InplaceEditor, VK_DOWN);
  except
  end;
  AssertEquals('setup: on the empty cell', 2, FGrid.Row);
  AssertTrue('setup: the option opened its editor', FGrid.InplaceEditor is TTyMaskEdit);
  TTyMaskEdit(FGrid.InplaceEditor).Text := '4';
  raised := '';
  try
    FGrid.KeyTo(FGrid.InplaceEditor, VK_DOWN);
  except
    on E: Exception do raised := E.ClassName;
  end;
  AssertEquals('the typed short value is reported', 'ETyMaskError', raised);
  AssertEquals('and the cursor stays', 2, FGrid.Row);
  AssertTrue('the edit stays open', FGrid.Editing);
  AssertEquals('nothing written', '', FGrid.Cells[1, 2]);
end;

{ #533. In a right-to-left grid the arrows the editor sends on are tested against where the
  caret is on screen, not against the text's logical start and end: TTyEdit moves its caret
  visually, and the grid mirrors the arrows. For Hebrew and for Latin text, with the caret at
  each visual edge: the arrow pointing into the text stays the editor's, the arrow pointing
  out moves the cell on that side. The edges are found from where the editor draws its caret,
  and the cell moved to from where it sits on screen. Mutation: ForwardsToTheGrid testing
  Left against the logical start and Right against the logical end. }
procedure TGridAlwaysShowTest.TestRightToLeftArrowsLeaveAtTheEdgeOnScreen;
const
  CHebrew = #$D7#$90#$D7#$91#$D7#$92#$D7#$93;   { alef bet gimel dalet }
var
  texts: array[0..1] of string;
  t, i, len, x, minX, maxX, leftIdx, rightIdx, before: Integer;
  ed: TTyEdit;
  what: string;

  procedure Arrive;
  begin
    FGrid.Col := 1;
    FGrid.Row := 1;
    if not FGrid.Editing then FGrid.BeginEdit(1, 1);
    AssertTrue(what + 'setup: editing the middle cell', FGrid.Editing and (FGrid.Col = 1));
    ed := FGrid.InplaceEditor as TTyEdit;
  end;

  procedure PlaceCaret(AIndex: Integer);
  begin
    ed.SelLength := 0;
    ed.SelStart := AIndex;
  end;

begin
  texts[0] := CHebrew;
  texts[1] := 'abcd';
  Build(3, 3);
  FGrid.BiDiMode := bdRightToLeft;
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  for t := 0 to 1 do
  begin
    if t = 0 then what := 'Hebrew: ' else what := 'Latin: ';
    FGrid.Cells[1, 1] := texts[t];
    if FGrid.Editing then FGrid.EndEdit(False);
    Arrive;
    AssertEquals(what + 'setup: the editor has the text', texts[t], ed.Text);
    AssertTrue(what + 'setup: the editor reads right to left', ed.BiDiMode = bdRightToLeft);
    len := UTF8Length(ed.Text);
    minX := MaxInt;
    maxX := -MaxInt;
    leftIdx := -1;
    rightIdx := -1;
    for i := 0 to len do
    begin
      PlaceCaret(i);
      x := ed.CaretDrawX(ed.Font.PixelsPerInch);
      if x < minX then begin minX := x; leftIdx := i; end;
      if x > maxX then begin maxX := x; rightIdx := i; end;
    end;
    AssertTrue(what + 'setup: two visual edges', (leftIdx >= 0) and (leftIdx <> rightIdx));

    { the caret at the right edge on screen }
    PlaceCaret(rightIdx);
    FGrid.PressInEditor(VK_LEFT, []);
    AssertEquals(what + 'at the right edge, Left goes into the text', 1, FGrid.Col);
    Arrive;
    PlaceCaret(rightIdx);
    before := FGrid.CellBox(1, 1).Left;
    FGrid.PressInEditor(VK_RIGHT, []);
    AssertTrue(what + 'at the right edge, Right leaves the cell', FGrid.Col <> 1);
    AssertTrue(what + 'for the cell on its right', FGrid.CellBox(FGrid.Col, 1).Left > before);

    { the caret at the left edge on screen }
    Arrive;
    PlaceCaret(leftIdx);
    FGrid.PressInEditor(VK_RIGHT, []);
    AssertEquals(what + 'at the left edge, Right goes into the text', 1, FGrid.Col);
    Arrive;
    PlaceCaret(leftIdx);
    before := FGrid.CellBox(1, 1).Left;
    FGrid.PressInEditor(VK_LEFT, []);
    AssertTrue(what + 'at the left edge, Left leaves the cell', FGrid.Col <> 1);
    AssertTrue(what + 'for the cell on its left', FGrid.CellBox(FGrid.Col, 1).Left < before);
  end;
end;

{ #533 review. Left/Right on long left-to-right text decide from the caret's index alone, as
  before: no search for the text's edges on screen (that walk was quadratic -- an 8000
  character cell took a second per key). Counted through EdgeSearches; the time bound is a
  backstop. Mutation: the screen-edge search for every text. }
procedure TGridAlwaysShowTest.TestArrowsOnLongTextDoNoEdgeSearch;
var
  ed: TTyEdit;
  t0: QWord;
begin
  Build(3, 3);
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  FGrid.Cells[1, 1] := StringOfChar('a', 8000);
  AssertTrue('setup: editing', FGrid.BeginEdit(1, 1));
  ed := FGrid.InplaceEditor as TTyEdit;
  ed.SelLength := 0;
  ed.SelStart := 4000;
  FGrid.EdgeSearches := 0;
  t0 := GetTickCount64;
  FGrid.PressInEditor(VK_RIGHT, []);
  FGrid.PressInEditor(VK_LEFT, []);
  AssertEquals('no edge search for left-to-right text', 0, FGrid.EdgeSearches);
  AssertEquals('inside the text the arrows stay the editor''s', 1, FGrid.Col);
  AssertTrue('and cost next to nothing', GetTickCount64 - t0 < 250);
end;

{ #533 review. In a left-to-right grid with left-to-right text, Left and Right go to the grid
  exactly as before the visual-edge change -- LCL's TStringCellEditor rule: Left whenever the
  selection starts at 0 (a part selected too), Right at the end with nothing selected or with
  all of it selected. The table is the base's behaviour, written out. Mutation: the VCL rule
  (a part selected keeps the arrow in the editor). }
procedure TGridAlwaysShowTest.TestLeftToRightSelectionRuleIsLcls;
type
  TCase = record SelStart, SelLength: Integer; LeftGoes, RightGoes: Boolean; end;
const
  Cases: array[0..7] of TCase = (
    (SelStart: 0; SelLength: 0; LeftGoes: True;  RightGoes: False),
    (SelStart: 2; SelLength: 0; LeftGoes: False; RightGoes: False),
    (SelStart: 4; SelLength: 0; LeftGoes: False; RightGoes: True),
    (SelStart: 0; SelLength: 2; LeftGoes: True;  RightGoes: False),
    (SelStart: 1; SelLength: 2; LeftGoes: False; RightGoes: False),
    (SelStart: 2; SelLength: 2; LeftGoes: False; RightGoes: False),
    (SelStart: 0; SelLength: 4; LeftGoes: True;  RightGoes: True),
    (SelStart: 1; SelLength: 3; LeftGoes: False; RightGoes: False));
var
  i, k: Integer;
  key: Word;
  goes: Boolean;
  ed: TTyEdit;
begin
  Build(3, 3);
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  for i := 0 to High(Cases) do
    for k := 0 to 1 do
    begin
      FGrid.Cells[1, 1] := 'abcd';
      FGrid.Col := 1;
      FGrid.Row := 1;
      if not FGrid.Editing then FGrid.BeginEdit(1, 1);
      ed := FGrid.InplaceEditor as TTyEdit;
      ed.SelLength := 0;
      ed.SelStart := Cases[i].SelStart;
      ed.SelLength := Cases[i].SelLength;
      if k = 0 then begin key := VK_LEFT; goes := Cases[i].LeftGoes; end
      else begin key := VK_RIGHT; goes := Cases[i].RightGoes; end;
      FGrid.PressInEditor(key, []);
      AssertEquals(Format('SelStart %d SelLength %d, %s: goes to the grid',
        [Cases[i].SelStart, Cases[i].SelLength, BoolToStr(k = 0, 'Left', 'Right')]),
        goes, FGrid.Col <> 1);
    end;
end;

{ #531 review. Tab off an untouched masked cell the option opened goes on to the next cell,
  without the mask's error. Mutation: MaskUnfilled without its untouched exception. }
procedure TGridAlwaysShowTest.TestTabLeavesAnUntouchedMaskedCell;
var
  raised: string;
begin
  Build(3, 6);
  MaskColumn1(FGrid);
  FGrid.Options := FGrid.Options + [goTabs];
  AssertTrue('setup: editing row 2, column 0', FGrid.BeginEdit(0, 2));
  FGrid.TypeInEditor('x');
  FGrid.KeyTo(FGrid.InplaceEditor, VK_TAB);
  AssertEquals('setup: Tab reached the empty masked cell', 1, FGrid.Col);
  AssertTrue('setup: its mask editor is open', FGrid.InplaceEditor is TTyMaskEdit);
  raised := '';
  try
    FGrid.KeyTo(FGrid.InplaceEditor, VK_TAB);
  except
    on E: Exception do raised := E.Message;
  end;
  AssertEquals('no mask error', '', raised);
  AssertEquals('Tab went on', 2, FGrid.Col);
  AssertEquals('the cell kept its value', '', FGrid.Cells[1, 2]);
end;

{ #531 review. Up/Down do not report the mask of the editor the move has just opened on the
  next cell. That editor is untouched, so MaskUnfilled already answers False for it -- except
  where the editor does not open on the cell's own value (EditorOpensOnTheCell False, as the
  DB grid's after a refused value): there arriving on an empty masked cell must not raise.
  Mutation: ChildKey taking any open edit after the move as the one refused. }
procedure TGridAlwaysShowTest.TestUpDownDoNotReportTheEditorTheMoveOpened;
var
  g: TDraftAlwaysGrid;
  i, r: Integer;
  c: TTyColumn;
  raised: string;
begin
  g := TDraftAlwaysGrid.Create(FForm);
  g.Parent := FForm;
  g.Font.PixelsPerInch := 96;
  g.SetBounds(0, 0, 420, 240);
  for i := 0 to 2 do
  begin
    c := g.Header.Columns.Add as TTyColumn;
    c.Width := 90;
  end;
  g.RowCount := 6;
  for r := 0 to 5 do
    for i := 0 to 2 do g.Cells[i, r] := Format('%d.%d', [i, r]);
  MaskColumn1(g);
  AssertTrue('setup: editing row 1', g.BeginEdit(1, 1));
  raised := '';
  try
    g.KeyTo(g.InplaceEditor, VK_DOWN);
  except
    on E: Exception do raised := E.Message;
  end;
  AssertEquals('arriving raised nothing', '', raised);
  AssertEquals('on the empty masked cell', 2, g.Row);
  AssertTrue('its editor open', g.Editing);
end;

{ ---- TGridAlwaysShowFocusTest: the real focus, on a shown form ---- }

procedure TGridAlwaysShowFocusTest.SetUp;
var
  i, r: Integer;
  c: TTyColumn;
begin
  Forms.Application.Initialize;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(-4000, -4000, 640, 480);
  FForm.Visible := True;
  FForm.HandleNeeded;
  FPark := TTyEdit.Create(FForm);
  FPark.Parent := FForm;
  FPark.SetBounds(8, 8, 160, 26);
  FPark.HandleNeeded;
  FGrid := TAlwaysGrid.Create(FForm);
  FGrid.Parent := FForm;
  FGrid.Font.PixelsPerInch := 96;
  FGrid.SetBounds(8, 60, 420, 260);
  for i := 0 to 2 do
  begin
    c := FGrid.Header.Columns.Add as TTyColumn;
    c.Width := 100;
    c.Text := 'C' + IntToStr(i);
  end;
  FGrid.RowCount := 5;
  for r := 0 to 4 do
    for i := 0 to 2 do
      FGrid.Cells[i, r] := Format('%d.%d', [i, r]);
  FGrid.HandleNeeded;
  FPark.SetFocus;
  Forms.Application.ProcessMessages;
end;

procedure TGridAlwaysShowFocusTest.TearDown;
begin
  FreeAndNil(FForm);
  FPark := nil;
  FGrid := nil;
end;

procedure TGridAlwaysShowFocusTest.ClickCell(ACol, ARow: Integer);
var
  r: TRect;
  lp: PtrInt;
begin
  r := FGrid.CellBox(ACol, ARow);
  lp := PtrInt((((r.Top + r.Bottom) div 2) shl 16) or (((r.Left + r.Right) div 2) and $FFFF));
  SendMessage(FGrid.Handle, LM_LBUTTONDOWN, MK_LBUTTON, lp);
  SendMessage(FGrid.Handle, LM_LBUTTONUP, 0, lp);
  Forms.Application.ProcessMessages;
end;

{ The focus coming to the grid opens the editor on the cursor's cell, and the editor takes it.
  Mutation: DoEnter without ShowAlwaysShownEditor. }
procedure TGridAlwaysShowFocusTest.TestTheFocusComingInOpensTheEditor;
begin
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  AssertTrue('setup: the park holds the focus', GetFocus = FPark.Handle);
  FGrid.Row := 2;
  FGrid.SetFocus;
  Forms.Application.ProcessMessages;
  AssertTrue('editing', FGrid.Editing);
  AssertEquals('on the cursor''s cell', '0.2', FGrid.EditorText);
  AssertTrue('the editor holds the focus', GetFocus = FGrid.InplaceEditor.Handle);
end;

{ Turned on, or the cursor moved, while the focus is elsewhere: nothing opens, and the focus
  stays where it is. Mutation: ShowAlwaysShownEditor without its focus test. }
procedure TGridAlwaysShowFocusTest.TestNoEditorWhileTheFocusIsOutside;
begin
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  FGrid.Row := 3;
  Forms.Application.ProcessMessages;
  AssertFalse('no editor while the focus is outside', FGrid.Editing);
  AssertTrue('the focus stayed outside', GetFocus = FPark.Handle);
end;

{ A real click on a cell from outside: the editor opens on the cell clicked (not on the one
  the cursor left) and holds the focus. Mutation: MouseUp without ShowAlwaysShownEditor. }
procedure TGridAlwaysShowFocusTest.TestAClickOpensTheEditorOnTheClickedCell;
begin
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  ClickCell(1, 3);
  AssertEquals('the cursor went to the cell', 3, FGrid.Row);
  AssertEquals('its column', 1, FGrid.Col);
  AssertTrue('editing', FGrid.Editing);
  AssertEquals('the cell clicked', '1.3', FGrid.EditorText);
  AssertTrue('the editor holds the focus', GetFocus = FGrid.InplaceEditor.Handle);
  ClickCell(2, 1);
  AssertTrue('a second click: still editing', FGrid.Editing);
  AssertEquals('on that cell', '2.1', FGrid.EditorText);
end;

{ On a read-only cell the grid holds the focus itself; an arrow off it opens the editor on
  the cell it reaches. Mutation: MoveCursor without ShowAlwaysShownEditor. }
procedure TGridAlwaysShowFocusTest.TestAnArrowOffAReadOnlyCellOpensTheNext;
var
  k: Word;
begin
  (FGrid.Header.Columns.Items[0] as TTyGridColumn).ReadOnly := True;
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  FGrid.Col := 0;
  FGrid.Row := 1;
  FGrid.SetFocus;
  Forms.Application.ProcessMessages;
  AssertFalse('setup: no editor on the read-only cell', FGrid.Editing);
  AssertTrue('setup: the grid holds the focus', GetFocus = FGrid.Handle);
  k := VK_RIGHT;
  SendMessage(FGrid.Handle, LM_KEYDOWN, k, 0);
  SendMessage(FGrid.Handle, LM_KEYUP, k, 0);
  Forms.Application.ProcessMessages;
  AssertEquals('the cursor went right', 1, FGrid.Col);
  AssertTrue('editing the cell it reached', FGrid.Editing);
  AssertEquals('that cell', '1.1', FGrid.EditorText);
end;

{ The focus leaving the grid writes the edit and closes it, as without the option. }
procedure TGridAlwaysShowFocusTest.TestTheFocusLeavingWritesAndCloses;
begin
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  FGrid.SetFocus;
  Forms.Application.ProcessMessages;
  AssertTrue('setup: editing', FGrid.Editing);
  FGrid.TypeInEditor('kept');
  FPark.SetFocus;
  Forms.Application.ProcessMessages;
  AssertFalse('closed', FGrid.Editing);
  AssertEquals('written', 'kept', FGrid.Cells[0, 0]);
  AssertTrue('the focus is where it went', GetFocus = FPark.Handle);
end;

{ #531 review. A real click away from an untouched masked cell the option opened: the cursor
  goes to the cell clicked, without the mask's error. Mutation: MaskUnfilled without its
  untouched exception. }
procedure TGridAlwaysShowFocusTest.TestAClickLeavesAnUntouchedMaskedCell;
var
  col: TTyGridColumn;
  raised: string;
begin
  col := FGrid.Header.Columns.Items[1] as TTyGridColumn;
  col.EditorKind := gekMask;
  col.EditMask := '000;0;_';
  FGrid.Cells[1, 2] := '';
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  ClickCell(1, 2);
  AssertEquals('setup: on the empty masked cell', 2, FGrid.Row);
  AssertTrue('setup: its mask editor is open', FGrid.InplaceEditor is TTyMaskEdit);
  raised := '';
  try
    ClickCell(2, 4);
  except
    on E: Exception do raised := E.Message;
  end;
  AssertEquals('no mask error', '', raised);
  AssertEquals('the click moved the cursor', 4, FGrid.Row);
  AssertEquals('to the column clicked', 2, FGrid.Col);
  AssertEquals('the cell kept its value', '', FGrid.Cells[1, 2]);
end;

{ ---- TAlwaysDBGrid ---- }

function TAlwaysDBGrid.EditorText: string;
begin
  Result := InlineEditor.Text;
end;

procedure TAlwaysDBGrid.SetEditorText(const S: string);
begin
  InlineEditor.Text := S;
end;

function TAlwaysDBGrid.ChildArrow(AKey: Word): Boolean;
var
  msg: TLMKey;
begin
  FillChar(msg{%H-}, SizeOf(msg), 0);
  msg.Msg := LM_KEYDOWN;
  msg.CharCode := AKey;
  Result := ChildKey(msg);
end;

{ The editor's own OnKeyDown, the wire a key pressed in it really takes. }
procedure TAlwaysDBGrid.PressKeyInEditor(AKey: Word);
var
  k: Word;
begin
  k := AKey;
  if Assigned(InlineEditor.OnKeyDown) then InlineEditor.OnKeyDown(InlineEditor, k, []);
end;

procedure TAlwaysDBGrid.MoveTheBar(APosition: Integer);
begin
  DoVScroll(APosition);
end;

{ What the focus coming to the grid does; headless nothing holds a focus to come in by. }
procedure TAlwaysDBGrid.OpenAlwaysShown;
begin
  ShowAlwaysShownEditor(True);
end;

{ ---- TDBGridAlwaysShowTest ---- }

procedure TDBGridAlwaysShowTest.SetUp;
begin
  NeedDBWidgetSet;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 600, 500);
  FRows := NewRowsFixture(nil);
  FGrid := TAlwaysDBGrid.Create(FForm);
  FGrid.Font.PixelsPerInch := 96;
  FGrid.Parent := FForm;
  FGrid.SetBounds(0, 0, 520, 260);
  FGrid.DataSource := FRows.Src;
end;

procedure TDBGridAlwaysShowTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FRows);
  FGrid := nil;
end;

function TDBGridAlwaysShowTest.DS: TDataSet;
begin
  Result := FRows.DS;
end;

function TDBGridAlwaysShowTest.NameCol: Integer;
var
  i: Integer;
begin
  for i := 0 to FGrid.Columns.Count - 1 do
    if SameText(FGrid.Columns[i].FieldName, 'Name') then Exit(i);
  Result := -1;
end;

{ dgAlwaysShowEditor is the string grid's goAlwaysShowEditor. Mutation: ApplyOptions without
  the Put. }
procedure TDBGridAlwaysShowTest.TestTheOptionReachesTheStringGrid;
begin
  AssertFalse('off by default', dgAlwaysShowEditor in FGrid.Options);
  AssertFalse('nothing kept open', FGrid.EditorAlwaysShown);
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  AssertTrue('on: the grid keeps an editor open', FGrid.EditorAlwaysShown);
  FGrid.Options := FGrid.Options - [dgAlwaysShowEditor];
  AssertFalse('off again', FGrid.EditorAlwaysShown);
end;

{ LCL: a row-select grid neither edits nor keeps an editor open. }
procedure TDBGridAlwaysShowTest.TestRowSelectDropsIt;
begin
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor, dgRowSelect];
  AssertFalse('dropped from Options', dgAlwaysShowEditor in FGrid.Options);
  AssertFalse('nothing kept open', FGrid.EditorAlwaysShown);
end;

{ The editor the option opens leaves the record browsing: a record is not put in edit for
  being visited. Mutation: CanEditCell without its OpeningAlwaysShownEditor branch. }
procedure TDBGridAlwaysShowTest.TestAVisitedRecordStaysBrowsing;
begin
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  FGrid.Col := NameCol;
  FGrid.OpenAlwaysShown;
  AssertTrue('editing', FGrid.EditorMode);
  AssertEquals('the field''s text', FixRowName(1), FGrid.EditorText);
  AssertTrue('the record still browses', DS.State = dsBrowse);
end;

{ The first change puts the record in edit, and leaving it posts what was typed. Mutation:
  EditedTextChanged without its Edit. }
procedure TDBGridAlwaysShowTest.TestTheFirstChangeEditsTheRecord;
begin
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  FGrid.Col := NameCol;
  FGrid.OpenAlwaysShown;
  FGrid.SetEditorText('Zed');
  AssertTrue('the change put the record in edit', DS.State = dsEdit);
  FGrid.ChildArrow(VK_DOWN);
  AssertTrue('the move posted it', DS.State = dsBrowse);
  AssertEquals('on the next record', 2, DS.FieldByName('ID').AsInteger);
  DS.First;
  AssertEquals('what was typed was saved', 'Zed', DS.FieldByName('Name').AsString);
end;

{ The editor follows the record a move ends on -- the editor's own Down, Row from code, PgDn
  sent on from the editor -- and leaves each record browsing. Mutations: TTyCustomDBGrid.
  MoveCursor without its ShowAlwaysShownEditor (Row); DataOp without its own (PgDn). }
procedure TDBGridAlwaysShowTest.TestTheEditorFollowsTheRecord;
var
  page: Integer;
begin
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  FGrid.Col := NameCol;
  FGrid.OpenAlwaysShown;
  FGrid.ChildArrow(VK_DOWN);
  AssertTrue('the editor''s Down: editing on', FGrid.EditorMode);
  AssertEquals('the second record', FixRowName(2), FGrid.EditorText);
  AssertTrue('browsing', DS.State = dsBrowse);
  FGrid.Row := 0;
  AssertTrue('Row from code: editing on', FGrid.EditorMode);
  AssertEquals('the first record', FixRowName(1), FGrid.EditorText);
  page := FGrid.RowCount;
  FGrid.PressKeyInEditor(VK_NEXT);
  AssertTrue('PgDn from the editor: editing on', FGrid.EditorMode);
  AssertEquals('a window further', 1 + page, DS.FieldByName('ID').AsInteger);
  AssertEquals('that record', FixRowName(1 + page), FGrid.EditorText);
  AssertTrue('browsing', DS.State = dsBrowse);
end;

{ A data source that does not AutoEdit would refuse the record's Edit: no editor is kept
  open (as a refused Edit opens none). Mutation: the AutoEdit test in CanEditCell. }
procedure TDBGridAlwaysShowTest.TestNoEditorWhenTheSourceDoesNotAutoEdit;
begin
  FRows.Src.AutoEdit := False;
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  FGrid.Col := NameCol;
  FGrid.OpenAlwaysShown;
  AssertFalse('no editor', FGrid.EditorMode);
  AssertTrue('browsing', DS.State = dsBrowse);
end;

{ The record bar moves the record, and the editor goes with it. Mutation: DataOp without its
  ShowAlwaysShownEditor. }
procedure TDBGridAlwaysShowTest.TestTheBarTakesTheEditorAlong;
begin
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  FGrid.Col := NameCol;
  FGrid.OpenAlwaysShown;
  FGrid.MoveTheBar(19);
  AssertEquals('the bar moved the record', 20, DS.FieldByName('ID').AsInteger);
  AssertTrue('editing on', FGrid.EditorMode);
  AssertEquals('that record', FixRowName(20), FGrid.EditorText);
end;

{ The dataset moved by code (or a control on the same source) while the editor is open: it
  follows the record, as LCL's OnDataSetScrolled reopens it. Mutation: LinkDataSetScrolled
  without its ShowAlwaysShownEditor. }
procedure TDBGridAlwaysShowTest.TestAMoveFromCodeKeepsTheEditor;
begin
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  FGrid.Col := NameCol;
  FGrid.OpenAlwaysShown;
  DS.Next;
  AssertTrue('editing on', FGrid.EditorMode);
  AssertEquals('the record moved to', FixRowName(2), FGrid.EditorText);
  AssertTrue('browsing', DS.State = dsBrowse);
end;

{ A Post from code (a shortcut, a menu) while typing: the text is written, the record posted,
  and the editor is back on the record. Mutation: LinkUpdateData without setting
  FEditorClosedForData. }
procedure TDBGridAlwaysShowTest.TestAPostFromCodeBringsTheEditorBack;
begin
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  FGrid.Col := NameCol;
  FGrid.OpenAlwaysShown;
  FGrid.SetEditorText('Zed');
  DS.Post;
  AssertTrue('posted', DS.State = dsBrowse);
  AssertEquals('what was typed', 'Zed', DS.FieldByName('Name').AsString);
  AssertTrue('editing again', FGrid.EditorMode);
  AssertEquals('showing the record', 'Zed', FGrid.EditorText);
end;

{ #531. A masked field with a NULL (record 2) and a short value (record 3): the user arrows
  down without typing. The editor the option opened was refused for not filling the mask and
  the record could not be left, silently. Untouched, it lets the record go, and the values and
  the records stay as they were. Mutation: MaskUnfilled without the untouched exception. }
procedure TDBGridAlwaysShowTest.TestAMaskedNullLeftUntouchedLetsTheRecordGo;
var
  i: Integer;
begin
  DS.RecNo := 2;
  DS.Edit;
  DS.FieldByName('Name').Clear;
  DS.Post;
  DS.RecNo := 3;
  DS.Edit;
  DS.FieldByName('Name').AsString := 'Ro';
  DS.Post;
  DS.First;
  DS.FieldByName('Name').EditMask := 'AAA AA;1;_';
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  FGrid.Col := NameCol;
  FGrid.OpenAlwaysShown;
  AssertTrue('setup: editing record 1', FGrid.EditorMode);
  for i := 1 to 4 do FGrid.ChildArrow(VK_DOWN);
  AssertEquals('four Downs reached record 5', 5, DS.FieldByName('ID').AsInteger);
  AssertTrue('editing there', FGrid.EditorMode);
  AssertTrue('browsing', DS.State = dsBrowse);
  DS.RecNo := 2;
  AssertTrue('the NULL stayed NULL', DS.FieldByName('Name').IsNull);
  DS.RecNo := 3;
  AssertEquals('the short value stayed', 'Ro', DS.FieldByName('Name').AsString);
end;

{ #531. A short value the user typed into the editor the option opened is refused as before:
  the record stays, in edit. Mutation: skip the check for every editor the option opened. }
procedure TDBGridAlwaysShowTest.TestAMaskedFieldTypedShortStillRefuses;
begin
  DS.RecNo := 2;
  DS.Edit;
  DS.FieldByName('Name').Clear;
  DS.Post;
  DS.First;
  DS.FieldByName('Name').EditMask := 'AAA AA;1;_';
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  FGrid.Col := NameCol;
  FGrid.OpenAlwaysShown;
  FGrid.ChildArrow(VK_DOWN);
  AssertEquals('setup: on record 2', 2, DS.FieldByName('ID').AsInteger);
  AssertTrue('setup: the option opened a mask editor', FGrid.InplaceEditor is TTyMaskEdit);
  TTyMaskEdit(FGrid.InplaceEditor).Text := 'x';
  try
    FGrid.ChildArrow(VK_DOWN);
  except
  end;
  AssertEquals('the record stays', 2, DS.FieldByName('ID').AsInteger);
  AssertTrue('the editor stays open', FGrid.EditorMode);
end;

{ #533. With the editor kept open, the first Esc drops what was typed and the editor shows the
  field again; the second, on an editor with nothing typed, cancels the record, as Esc does
  without the option once the editor has closed (VCL's TGridDataLink.Reset). Before, every Esc
  only reopened the editor and the record could not be cancelled from the keyboard. Mutation:
  the DB grid's EditorEscaped without its Cancel. }
procedure TDBGridAlwaysShowTest.TestASecondEscCancelsTheRecord;
begin
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  FGrid.Col := NameCol;
  FGrid.OpenAlwaysShown;
  FGrid.SetEditorText('Zed');
  AssertTrue('setup: the typing put the record in edit', DS.State = dsEdit);
  FGrid.PressKeyInEditor(VK_ESCAPE);
  AssertTrue('the first Esc: the editor is open again', FGrid.EditorMode);
  AssertEquals('showing the field', FixRowName(1), FGrid.EditorText);
  AssertTrue('the record is still in edit', DS.State = dsEdit);
  FGrid.PressKeyInEditor(VK_ESCAPE);
  AssertTrue('the second Esc cancelled the record', DS.State = dsBrowse);
  AssertEquals('which keeps its value', FixRowName(1), DS.FieldByName('Name').AsString);
  AssertTrue('the editor stays open', FGrid.EditorMode);
  AssertEquals('on the same record', 1, DS.FieldByName('ID').AsInteger);
end;

{ #533. A record in edit (a change made elsewhere, here from code) and the editor kept open with
  nothing typed: one Esc cancels the record. Mutation: EditorEscaped told "touched" for an
  editor nobody typed into. }
procedure TDBGridAlwaysShowTest.TestEscOnAnUntouchedEditorCancelsTheRecord;
begin
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  FGrid.Col := NameCol;
  DS.Edit;
  DS.FieldByName('Amount').AsFloat := 12345;
  FGrid.OpenAlwaysShown;
  AssertTrue('setup: editing', FGrid.EditorMode);
  AssertTrue('setup: the record is in edit', DS.State = dsEdit);
  FGrid.PressKeyInEditor(VK_ESCAPE);
  AssertTrue('Esc cancelled the record', DS.State = dsBrowse);
  AssertEquals('the change went', FixRowAmount(1), DS.FieldByName('Amount').AsFloat, 0.0001);
  AssertTrue('the editor stays open', FGrid.EditorMode);
end;

{ #533 review. Typed into and erased back to what it showed, the editor has still been
  changed: one Esc drops that (nothing to see) and keeps the record and the change made in
  another field; only a second Esc cancels the record -- as VCL's FModified, set on the first
  edit, makes it. Mutation: EditorEscaped told "untouched" from comparing the texts. }
procedure TDBGridAlwaysShowTest.TestTypedThenErasedNeedsASecondEsc;
begin
  FGrid.Options := FGrid.Options + [dgAlwaysShowEditor];
  FGrid.Col := NameCol;
  DS.Edit;
  DS.FieldByName('Amount').AsFloat := 12345;
  FGrid.OpenAlwaysShown;
  FGrid.SetEditorText('Zed');
  FGrid.SetEditorText(FixRowName(1));
  FGrid.PressKeyInEditor(VK_ESCAPE);
  AssertTrue('one Esc: the record is still in edit', DS.State = dsEdit);
  AssertEquals('with the other field''s change', 12345, DS.FieldByName('Amount').AsFloat, 0.0001);
  AssertTrue('the editor open again', FGrid.EditorMode);
  FGrid.PressKeyInEditor(VK_ESCAPE);
  AssertTrue('the second Esc cancels it', DS.State = dsBrowse);
  AssertEquals('and the change went', FixRowAmount(1), DS.FieldByName('Amount').AsFloat, 0.0001);
end;

initialization
  RegisterTest(TGridAlwaysShowTest);
  RegisterTest(TGridAlwaysShowFocusTest);
  RegisterTest(TDBGridAlwaysShowTest);
end.
