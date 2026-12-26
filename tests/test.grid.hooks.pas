unit test.grid.hooks;
{ The hooks a subclass of the string grid builds on (#34, the data-aware grid):
  GetEditText / SetEditText, ColumnClass, DoVScroll and CursorMoved; and (TGridHeaderHooksTest)
  the header gestures a subclass hears about -- HeaderSectionClicked, ColumnSized,
  ColumnMoved -- and the CanToggleCellCheck veto.

  A probe subclass keeps its own values next to the cell store and answers GetEditText
  from them, so every assertion can tell "came through the hook" from "came from the
  store": the two always hold different strings. SetEditText is logged and never passed
  on, so the store staying as it was proves a write did not go round the hook.

  The defaults (read and write Cells) are pinned by every other grid suite passing
  unchanged; this unit pins that the hooks are where the grid actually reads and writes.

  TGridEditorBirthTest: the editors a subclass sees through SpinEditor, MemoEditor ... are made
  when they are first needed (#717). }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, TypInfo, Graphics, Controls, Forms, LCLType, LMessages,
  fpcunit, testregistry,
  tyControls.Types, tyControls.Controller, tyControls.BuiltinThemes, tyControls.Base,
  tyControls.Button,
  tyControls.Panel, tyControls.Columns, tyControls.Edit, tyControls.ScrollBar,
  tyControls.ComboBox, tyControls.DateTimePicker, tyControls.SpinEdit,
  tyControls.TrackBar, tyControls.Memo, tyControls.MaskEdit, tyControls.CalcEdit,
  tyControls.Grid;

type
  TProbeColumn = class(TTyGridColumn);

  { A host editor that only records what the grid hands it. }
  TProbeLink = class(TTyGridEditLink)
  public
    Edit: TTyEdit;
    GivenValue: string;
    function  CreateEditor(AParent: TWinControl; ACol, ARow: Integer): TWinControl; override;
    procedure SetBounds(const ARect: TRect); override;
    function  GetValue: string; override;
    procedure SetValue(const AValue: string); override;
    procedure FocusEditor; override;
    procedure ReleaseEditor; override;
  end;

  THookGrid = class(TTyStringGrid)
  protected
    function  GetEditText(ACol, ARow: Integer): string; override;
    procedure SetEditText(ACol, ARow: Integer; const AText: string); override;
    procedure CursorMoved(AOldCol, AOldRow: Integer); override;
    procedure DoVScroll(APosition: Integer); override;
    function  ColumnClass: TTyGridColumnClass; override;
  public
    { 'col:row=text' -- what GetEditText answers for that cell. A cell not listed falls
      back to the store. }
    Probe: TStringList;
    { One 'col:row=text' line per SetEditText call, in order. }
    Writes: TStringList;
    { One 'oldcol:oldrow>col:row' line per CursorMoved call. }
    Moves: TStringList;
    { The positions DoVScroll was handed. }
    VScrolls: TStringList;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetProbe(ACol, ARow: Integer; const AText: string);
    function  PressKey(AKey: Word): Boolean;
    procedure ClickCell(ACol, ARow: Integer);
    procedure ClickStar(ACol, ARow, AStar: Integer);
    procedure Ellipsis(ACol, ARow: Integer);
    function  ScrollPos: Integer;
    function  TextEd: TTyEdit;
    function  Spin: TTySpinEdit;
    function  Slider: TTyTrackBar;
    function  Memo: TTyMemo;
    function  Mask: TTyMaskEdit;
    function  Calc: TTyCalcEdit;
    function  Picker: TTyDateTimePicker;
    function  Pick: TTyComboBox;
  end;

  { Logs the header hooks; CanToggleCellCheck answers Allow. }
  THeaderHookGrid = class(TTyStringGrid)
  protected
    procedure HeaderSectionClicked(ACol: Integer); override;
    procedure ColumnSized(ACol: Integer); override;
    procedure ColumnMoved(AFromPos, AToPos: Integer); override;
    function CanToggleCellCheck(ACol, ARow: Integer): Boolean; override;
  public
    Log: TStringList;
    Allow: Boolean;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function TitlePoint(ACol: Integer): TPoint;
    function DividerPoint(ACol: Integer): TPoint;
    procedure Press(const APt: TPoint);
    procedure DragTo(const APt: TPoint);
    procedure Release(const APt: TPoint);
    function PressKey(AKey: Word): Word;
  end;

  TGridHeaderHooksTest = class(TTestCase)
  private
    FForm: TForm;
    FGrid: THeaderHookGrid;
    FChanges, FEdits: Integer;
    procedure CountChange(Sender: TObject; ACol, ARow: Integer; AChecked: Boolean);
    procedure CountEdit(Sender: TObject; ACol, ARow: Integer; const AOldText,
      ANewText: string; var AAccept: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestATitleClickReachesHeaderSectionClicked;
    procedure TestADividerDragReachesColumnSizedOnly;
    procedure TestAColumnDragReachesColumnMovedOnly;
    procedure TestCanToggleCellCheckVetoesTheWholeToggle;
  end;

  TGridHooksTest = class(TTestCase)
  private
    FForm: TForm;
    FGrid: THookGrid;
    FLink: TProbeLink;
    FVeto: Boolean;
    procedure Build(ACols, ARows: Integer);
    function  Col1: TTyGridColumn;
    procedure CreateLink(Sender: TObject; ACol, ARow: Integer; var ALink: TTyGridEditLink);
    procedure PickedByHost(Sender: TObject; ACol, ARow: Integer;
      var ANewText: string; var AAccept: Boolean);
    procedure VetoMove(Sender: TObject; ACol, ARow: Integer; var ACanSelect: Boolean);
    { Opens (1, 2) with AKind, store AStore and probe AProbe; answers what the editor shows. }
    function  OpenWith(AKind: TTyGridEditorKind; const AStore, AProbe: string): string;
    procedure AssertWroteOnly(const AMsg, AExpectedLine: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestEveryEditorOpensWithGetEditText;
    procedure TestAHostEditLinkOpensWithGetEditText;
    procedure TestEveryEditorCommitsThroughSetEditText;
    procedure TestAnUnchangedEditIsComparedWithGetEditText;
    procedure TestTheCheckBoxToggleWritesThroughSetEditText;
    procedure TestRatingAndEllipsisWriteThroughSetEditText;
    procedure TestPasteWritesThroughSetEditText;
    procedure TestFillHandleWritesThroughSetEditText;
    procedure TestReplaceAndBandClearWriteThroughSetEditText;
    procedure TestNoUserEditWritesTheStoreDirectly;
    procedure TestColumnClassIsWhatTheHeaderCreates;
    procedure TestDoVScrollSeesTheBarAndNotTheGridsOwnPush;
    procedure TestCursorMovedAfterKeyboardAndMouseMoves;
    procedure TestCursorMovedNotAfterAVetoOrANoOp;
  end;

  { A grid that notes what a control looks like at the moment it joins, and can make every
    editor at once, as the grid's constructor did before #717. }
  TBirthGrid = class(TTyStringGrid)
  protected
    procedure WndProc(var AMessage: TLMessage); override;
  public
    { one line per control that joined after Joined was made: 'class visible|hidden
      designer|kept out' }
    Joined: TStringList;
    { read an editor in the destructor, while the grid goes }
    TouchWhenDying: Boolean;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure MakeAllEditors;
    procedure SetDesignTime;
    function  FilterEd: TTyEdit;
    function  SpinEd: TTySpinEdit;
    procedure PaintIt;
    { paints as the widgetset has it paint, by Paint }
    procedure PaintWindow_;
    { where the first row begins }
    function  RowsTop: Integer;
    procedure Press(AKey: Word; AShift: TShiftState = []);
    procedure TypeText(const AText: string);
    { the kinds of editor the grid has, sorted }
    function  Editors: string;
  end;

  TGridEditorBirthTest = class(TTestCase)
  private
    FForm: TForm;
    FPanel: TTyPanel;
    FTheme: TTyStyleController;
    FGrid: TBirthGrid;
    FEdits: Integer;
    FLink: TProbeLink;
    { a grid with a column per editor kind (EditorKinds), on a panel on a form }
    procedure BuildForm(AAllAtOnce: Boolean);
    procedure DropForm;
    { what may happen to a grid between its creation and its first edit; '' past the last }
    function  Happens(AIndex: Integer): string;
    { everything there is to see of the open editor }
    function  LookAt(AEditor: TWinControl): TStringList;
    procedure AssertSameEditor(const AMsg: string; AWant, AGot: TStringList);
    procedure CountEdit(Sender: TObject; ACol, ARow: Integer; const AText: string);
    procedure GiveLink(Sender: TObject; ACol, ARow: Integer; var ALink: TTyGridEditLink);
    procedure HeightOf(Sender: TObject; ARow: Integer; var AHeight: Integer);
    { the form goes to another screen: AFrom and ATo in dots per inch }
    procedure ScaleForm(AFrom, ATo: Integer);
    procedure CheckRect(const AWhat: string; const AExpected, AGot: TRect);
    { what the open editor holds }
    function  Pending: string;
    { where cell (ACol, ARow), ARow > 0, is at APPI dots per inch }
    function  CellAt(ACol, ARow, APPI: Integer): TRect;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAFreshGridHasNoEditors;
    procedure TestUsingTheGridMakesNone;
    procedure TestEachKindIsMadeOnItsFirstEditAndUsedAgain;
    procedure TestEveryEditorReportsBack;
    procedure TestTheFilterRowMakesOnlyItsOwn;
    procedure TestALateEditorIsLikeAnEarlyOne;
    procedure TestALateEditorStandsWhereTheEarlyOneStood;
    procedure TestAnEditorJoinsHiddenAndKeptFromTheDesigner;
    procedure TestTheFirstKeyReachesTheNewEditor;
    procedure TestReadingAnEditorMakesTheOneTheGridUses;
    procedure TestReadingAnEditorWhileTheGridDies;
    procedure TestAGridAsTheRootOfAStream;
    procedure TestAnOpenEditorCoversItsCellAtEveryScaling;
    procedure TestAHostEditorCoversItsCellAtEveryScaling;
    procedure TestAnEditorOutOfViewWhileTheScalingChanges;
    procedure TestTheHostIsNotAskedForTheHeightsAgain;
  end;

implementation

uses
  StrUtils, Math, ExtCtrls;

var
  ColumnClassCalls: Integer = 0;

function Key(ACol, ARow: Integer): string;
begin
  Result := IntToStr(ACol) + ':' + IntToStr(ARow);
end;

{ ---- TProbeLink ---- }

function TProbeLink.CreateEditor(AParent: TWinControl; ACol, ARow: Integer): TWinControl;
begin
  Edit := TTyEdit.Create(nil);
  Edit.Parent := AParent;
  Result := Edit;
end;

procedure TProbeLink.SetBounds(const ARect: TRect);
begin
  Edit.BoundsRect := ARect;
end;

function TProbeLink.GetValue: string;
begin
  Result := Edit.Text;
end;

procedure TProbeLink.SetValue(const AValue: string);
begin
  GivenValue := AValue;
  Edit.Text := AValue;
end;

procedure TProbeLink.FocusEditor;
begin
end;

procedure TProbeLink.ReleaseEditor;
begin
  FreeAndNil(Edit);
end;

{ ---- THookGrid ---- }

constructor THookGrid.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Probe := TStringList.Create;
  Writes := TStringList.Create;
  Moves := TStringList.Create;
  VScrolls := TStringList.Create;
end;

destructor THookGrid.Destroy;
begin
  inherited Destroy;
  Probe.Free;
  Writes.Free;
  Moves.Free;
  VScrolls.Free;
end;

function THookGrid.GetEditText(ACol, ARow: Integer): string;
var
  i: Integer;
begin
  i := Probe.IndexOfName(Key(ACol, ARow));
  if i >= 0 then Result := Probe.ValueFromIndex[i]
  else Result := inherited GetEditText(ACol, ARow);
end;

procedure THookGrid.SetEditText(ACol, ARow: Integer; const AText: string);
begin
  { Logged and kept on the probe side; the store is never touched. }
  Writes.Add(Key(ACol, ARow) + '=' + AText);
  Probe.Values[Key(ACol, ARow)] := AText;
end;

procedure THookGrid.CursorMoved(AOldCol, AOldRow: Integer);
begin
  Moves.Add(Key(AOldCol, AOldRow) + '>' + Key(Col, Row));
end;

procedure THookGrid.DoVScroll(APosition: Integer);
begin
  VScrolls.Add(IntToStr(APosition));
  inherited DoVScroll(APosition);
end;

function THookGrid.ColumnClass: TTyGridColumnClass;
begin
  { Runs inside the inherited constructor: no field of this class exists yet. }
  Inc(ColumnClassCalls);
  Result := TProbeColumn;
end;

procedure THookGrid.SetProbe(ACol, ARow: Integer; const AText: string);
begin
  Probe.Values[Key(ACol, ARow)] := AText;
end;

function THookGrid.PressKey(AKey: Word): Boolean;
var
  k: Word;
begin
  k := AKey;
  KeyDown(k, []);
  Result := k = 0;
end;

procedure THookGrid.ClickCell(ACol, ARow: Integer);
var
  r: TRect;
begin
  r := CellVisibleRect(ACol, ARow);
  MouseDown(mbLeft, [], (r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
  MouseUp(mbLeft, [], (r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
end;

procedure THookGrid.ClickStar(ACol, ARow, AStar: Integer);
var
  r: TRect;
begin
  r := RatingStarRect(ACol, ARow, AStar);
  SetRatingByPoint(ACol, ARow, (r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
end;

procedure THookGrid.Ellipsis(ACol, ARow: Integer);
begin
  InvokeEllipsis(ACol, ARow);
end;

function THookGrid.ScrollPos: Integer;
begin Result := ScrollY; end;
function THookGrid.TextEd: TTyEdit;
begin Result := InlineEditor; end;
function THookGrid.Spin: TTySpinEdit;
begin Result := SpinEditor; end;
function THookGrid.Slider: TTyTrackBar;
begin Result := SliderEditor; end;
function THookGrid.Memo: TTyMemo;
begin Result := MemoEditor; end;
function THookGrid.Mask: TTyMaskEdit;
begin Result := MaskEditor; end;
function THookGrid.Calc: TTyCalcEdit;
begin Result := CalcEditor; end;
function THookGrid.Picker: TTyDateTimePicker;
begin Result := DateEditor; end;
function THookGrid.Pick: TTyComboBox;
begin Result := PickEditor; end;

{ ---- fixture ---- }

procedure TGridHooksTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 700, 500);
  FVeto := False;
end;

procedure TGridHooksTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FLink);
  FGrid := nil;
end;

procedure TGridHooksTest.Build(ACols, ARows: Integer);
var
  i: Integer;
  c: TTyColumn;
begin
  FGrid := THookGrid.Create(FForm);
  FGrid.Parent := FForm;
  FGrid.Font.PixelsPerInch := 96;
  FGrid.SetBounds(0, 0, 400, 240);
  for i := 0 to ACols - 1 do
  begin
    c := FGrid.Header.Columns.Add as TTyColumn;
    c.Width := 80;
    c.Text := 'C' + IntToStr(i);
  end;
  FGrid.DefaultRowHeight := 20;
  FGrid.RowCount := ARows;
end;

function TGridHooksTest.Col1: TTyGridColumn;
begin
  Result := FGrid.Header.Columns.Items[1] as TTyGridColumn;
end;

procedure TGridHooksTest.CreateLink(Sender: TObject; ACol, ARow: Integer;
  var ALink: TTyGridEditLink);
begin
  if FLink = nil then FLink := TProbeLink.Create;
  ALink := FLink;
end;

procedure TGridHooksTest.PickedByHost(Sender: TObject; ACol, ARow: Integer;
  var ANewText: string; var AAccept: Boolean);
begin
  ANewText := 'from the dialog';
end;

procedure TGridHooksTest.VetoMove(Sender: TObject; ACol, ARow: Integer;
  var ACanSelect: Boolean);
begin
  if FVeto then ACanSelect := False;
end;

function TGridHooksTest.OpenWith(AKind: TTyGridEditorKind;
  const AStore, AProbe: string): string;
var
  kindName: string;
begin
  FGrid.EndEdit(False);
  FGrid.Probe.Clear;
  FGrid.Writes.Clear;
  Col1.EditorKind := AKind;
  Col1.MinValue := 0;
  Col1.MaxValue := 100;
  Col1.PickList.CommaText := 'a,b,c,d';
  FGrid.Cells[1, 2] := AStore;
  FGrid.SetProbe(1, 2, AProbe);
  kindName := IntToStr(Ord(AKind));
  AssertTrue('setup: an editor opens for kind ' + kindName, FGrid.BeginEdit(1, 2));
  case AKind of
    gekPickList:
      if FGrid.Pick.ItemIndex >= 0 then Result := FGrid.Pick.Items[FGrid.Pick.ItemIndex]
      else Result := '';
    gekDate:       Result := DateToStr(FGrid.Picker.Date);
    gekTime:       Result := FormatDateTime('hh:nn', FGrid.Picker.DateTime);
    gekSpin:       Result := IntToStr(FGrid.Spin.Value);
    gekSlider:     Result := IntToStr(FGrid.Slider.Position);
    { TTyMemo.Text answers with a trailing line break (a TStrings habit); not what is
      being pinned here. }
    gekMemo:       Result := TrimRight(FGrid.Memo.Text);
    gekMask:       Result := FGrid.Mask.Text;
    gekCalculator: Result := FGrid.Calc.Text;
    else           Result := FGrid.TextEd.Text;
  end;
end;

procedure TGridHooksTest.AssertWroteOnly(const AMsg, AExpectedLine: string);
begin
  AssertEquals(AMsg + ': one write through SetEditText', 1, FGrid.Writes.Count);
  AssertEquals(AMsg + ': and it is this one', AExpectedLine, FGrid.Writes[0]);
end;

{ ================= edit text ================= }

procedure TGridHooksTest.TestEveryEditorOpensWithGetEditText;
{ Red if any one editor kind reads Cells[] when it opens: the store holds a different,
  equally valid value, so the editor would show that one. }
var
  d1, d2: string;
begin
  Build(4, 10);
  d1 := DateToStr(EncodeDate(2020, 1, 2));
  d2 := DateToStr(EncodeDate(2021, 5, 6));
  AssertEquals('text',       'probe', OpenWith(gekText,       'store', 'probe'));
  AssertEquals('numeric',    '22',    OpenWith(gekNumeric,    '1',     '22'));
  AssertEquals('password',   'probe', OpenWith(gekPassword,   'store', 'probe'));
  AssertEquals('ellipsis',   'probe', OpenWith(gekEllipsis,   'store', 'probe'));
  AssertEquals('pick list',  'c',     OpenWith(gekPickList,   'a',     'c'));
  AssertEquals('date',       d2,      OpenWith(gekDate,       d1,      d2));
  AssertEquals('time',       '13:45', OpenWith(gekTime,       '08:10', '13:45'));
  AssertEquals('spin',       '7',     OpenWith(gekSpin,       '3',     '7'));
  AssertEquals('slider',     '85',    OpenWith(gekSlider,     '40',    '85'));
  AssertEquals('memo',       'probe', OpenWith(gekMemo,       'store', 'probe'));
  AssertEquals('mask',       'probe', OpenWith(gekMask,       'store', 'probe'));
  AssertEquals('calculator', '42',    OpenWith(gekCalculator, '1',     '42'));
  FGrid.EndEdit(False);
end;

procedure TGridHooksTest.TestAHostEditLinkOpensWithGetEditText;
begin
  Build(4, 10);
  FGrid.OnCreateEditLink := @CreateLink;
  FGrid.Cells[1, 2] := 'store';
  FGrid.SetProbe(1, 2, 'probe');
  AssertTrue('setup: the host editor opens', FGrid.BeginEdit(1, 2));
  AssertEquals('the host editor is handed GetEditText', 'probe', FLink.GivenValue);
  FLink.Edit.Text := 'typed';
  FGrid.EndEdit(True);
  AssertWroteOnly('the host editor''s commit', '1:2=typed');
  AssertEquals('the store is untouched', 'store', FGrid.Cells[1, 2]);
end;

procedure TGridHooksTest.TestEveryEditorCommitsThroughSetEditText;
{ Every kind's commit lands in SetEditText and nowhere else: the store keeps its value. }
const
  STORE = 'store';
var
  d1, d2: string;

  procedure Commit(const AMsg, AExpected, AStore: string);
  begin
    FGrid.EndEdit(True);
    AssertWroteOnly(AMsg, '1:2=' + AExpected);
    AssertEquals(AMsg + ': the store is untouched', AStore, FGrid.Cells[1, 2]);
  end;

begin
  Build(4, 10);
  d1 := DateToStr(EncodeDate(2020, 1, 2));
  d2 := DateToStr(EncodeDate(2021, 5, 6));

  OpenWith(gekText, STORE, 'probe');
  FGrid.TextEd.Text := 'new';
  Commit('text', 'new', STORE);

  OpenWith(gekNumeric, '1', '22');
  FGrid.TextEd.Text := '333';
  Commit('numeric', '333', '1');

  OpenWith(gekPickList, 'a', 'c');
  FGrid.Pick.ItemIndex := 1;
  Commit('pick list', 'b', 'a');

  OpenWith(gekDate, d1, d2);
  FGrid.Picker.Date := EncodeDate(2022, 3, 4);
  Commit('date', DateToStr(EncodeDate(2022, 3, 4)), d1);

  OpenWith(gekTime, '08:10', '13:45');
  FGrid.Picker.DateTime := EncodeTime(9, 30, 0, 0);
  Commit('time', '09:30', '08:10');

  OpenWith(gekSpin, '3', '7');
  FGrid.Spin.Value := 9;
  Commit('spin', '9', '3');

  OpenWith(gekSlider, '40', '85');
  FGrid.Slider.Position := 60;
  Commit('slider', '60', '40');

  OpenWith(gekMemo, STORE, 'probe');
  FGrid.Memo.Text := 'new';
  Commit('memo', 'new', STORE);   { the memo's text as it is, no line break added (#58) }

  OpenWith(gekMask, STORE, 'probe');
  FGrid.Mask.Text := 'new';
  Commit('mask', 'new', STORE);

  OpenWith(gekCalculator, '1', '42');
  FGrid.Calc.Text := '99';
  Commit('calculator', '99', '1');
end;

procedure TGridHooksTest.TestAnUnchangedEditIsComparedWithGetEditText;
{ The commit decides "changed or not" against GetEditText. Compared with the store, an edit
  the user did not touch would look changed (store 'store' vs editor 'probe') and be
  written back. }
begin
  Build(4, 10);
  OpenWith(gekText, 'store', 'probe');
  FGrid.EndEdit(True);
  AssertEquals('nothing changed, nothing written', 0, FGrid.Writes.Count);

  { The pick list's "nothing chosen" answer is GetEditText too. }
  OpenWith(gekPickList, 'a', 'not in the list');
  AssertEquals('setup: nothing is chosen', -1, FGrid.Pick.ItemIndex);
  FGrid.EndEdit(True);
  AssertEquals('nothing chosen, nothing written', 0, FGrid.Writes.Count);
end;

procedure TGridHooksTest.TestTheCheckBoxToggleWritesThroughSetEditText;
begin
  Build(4, 10);
  Col1.EditorKind := gekCheckBox;
  FGrid.ToggleCellChecked(1, 3);
  AssertWroteOnly('the check box toggle', '1:3=1');
  AssertEquals('the store is untouched', '', FGrid.Cells[1, 3]);

  { The gesture, not just the method: Space on a check box cell. }
  FGrid.Writes.Clear;
  FGrid.MoveCursor(1, 4);
  FGrid.PressKey(VK_SPACE);
  AssertWroteOnly('Space on a check box', '1:4=1');
end;

procedure TGridHooksTest.TestRatingAndEllipsisWriteThroughSetEditText;
begin
  Build(4, 10);
  Col1.EditorKind := gekRating;
  FGrid.ClickStar(1, 2, 3);
  AssertWroteOnly('a star', '1:2=3');
  AssertEquals('the store is untouched', '', FGrid.Cells[1, 2]);

  FGrid.Writes.Clear;
  Col1.EditorKind := gekEllipsis;
  FGrid.OnEllipsisClick := @PickedByHost;
  FGrid.Ellipsis(1, 3);
  AssertWroteOnly('the ellipsis', '1:3=from the dialog');
  AssertEquals('the store is untouched', '', FGrid.Cells[1, 3]);
end;

procedure TGridHooksTest.TestPasteWritesThroughSetEditText;
begin
  Build(4, 10);
  FGrid.MoveCursor(1, 2);
  FGrid.PasteFromText('x'#9'y'#13#10'z'#13#10);
  AssertEquals('three cells pasted, three writes', 3, FGrid.Writes.Count);
  AssertEquals('1:2=x', FGrid.Writes[0]);
  AssertEquals('2:2=y', FGrid.Writes[1]);
  AssertEquals('1:3=z', FGrid.Writes[2]);
  AssertEquals('the store is untouched', 0, FGrid.StoredCellCount);
end;

procedure TGridHooksTest.TestFillHandleWritesThroughSetEditText;
begin
  Build(4, 10);
  FGrid.Cells[0, 0] := '1';
  FGrid.Cells[0, 1] := '2';
  FGrid.SelectRange(0, 0, 0, 1);
  FGrid.FillFromSelectionTo(0, 4);
  AssertEquals('three cells filled, three writes', 3, FGrid.Writes.Count);
  AssertEquals('0:2=3', FGrid.Writes[0]);
  AssertEquals('0:3=4', FGrid.Writes[1]);
  AssertEquals('0:4=5', FGrid.Writes[2]);
  AssertEquals('the store holds only the source', 2, FGrid.StoredCellCount);
end;

procedure TGridHooksTest.TestReplaceAndBandClearWriteThroughSetEditText;
begin
  Build(4, 10);
  FGrid.Cells[1, 1] := 'foo';
  AssertEquals('one replaced', 1, FGrid.ReplaceCells('foo', 'bar', False, True, True));
  AssertWroteOnly('find and replace', '1:1=bar');
  AssertEquals('the store is untouched', 'foo', FGrid.Cells[1, 1]);

  FGrid.Writes.Clear;
  FGrid.ClearRowContents(1, 1);
  AssertEquals('a row of four cells, four writes', 4, FGrid.Writes.Count);
  AssertEquals('1:1=', FGrid.Writes[1]);
  AssertEquals('the store is untouched', 'foo', FGrid.Cells[1, 1]);

  FGrid.Writes.Clear;
  FGrid.ClearColContents(1, 1);
  AssertEquals('a column of ten cells, ten writes', 10, FGrid.Writes.Count);
end;

{ Strip Pascal comments -- braces NEST in FPC, so do (* *) -- and string literals'
  contents; line breaks are kept so line structure survives. }
function StripCode(const S: string): string;
var
  i, n, depth, o: Integer;
begin
  SetLength(Result, Length(S));
  o := 0;
  i := 1;
  n := Length(S);
  while i <= n do
  begin
    if S[i] = '{' then
    begin
      depth := 1;
      Inc(i);
      while (i <= n) and (depth > 0) do
      begin
        if S[i] = '{' then Inc(depth)
        else if S[i] = '}' then Dec(depth)
        else if S[i] in [#10, #13] then begin Inc(o); Result[o] := S[i]; end;
        Inc(i);
      end;
    end
    else if (S[i] = '(') and (i < n) and (S[i + 1] = '*') then
    begin
      Inc(i, 2);
      while (i < n) and not ((S[i] = '*') and (S[i + 1] = ')')) do
      begin
        if S[i] in [#10, #13] then begin Inc(o); Result[o] := S[i]; end;
        Inc(i);
      end;
      Inc(i, 2);
    end
    else if (S[i] = '/') and (i < n) and (S[i + 1] = '/') then
    begin
      while (i <= n) and not (S[i] in [#10, #13]) do Inc(i);
    end
    else if S[i] = '''' then
    begin
      Inc(i);
      while (i <= n) and (S[i] <> '''') and not (S[i] in [#10, #13]) do Inc(i);
      Inc(i);
      Inc(o); Result[o] := '''';
      Inc(o); Result[o] := '''';
    end
    else
    begin
      Inc(o);
      Result[o] := S[i];
      Inc(i);
    end;
  end;
  SetLength(Result, o);
end;

procedure TGridHooksTest.TestNoUserEditWritesTheStoreDirectly;
{ The colour toggle opens a modal dialog, so it cannot be driven here; this guard covers it
  and every path to come. A `Cells[..] :=` is allowed only in the routines that ARE
  operations on the store. Anything else is a user edit that went round SetEditText. }
const
  ALLOWED: array[0..6] of string = (
    'TTyCustomStringGrid.SetEditText',      { the default itself }
    'TTyCustomStringGrid.ApplyUndoStep',    { undo / redo replay the store's own record }
    'TTyCustomStringGrid.ShiftCells',       { inserting / deleting rows and columns }
    'TTyCustomStringGrid.SwapRows',         { a physical row exchange }
    'TTyCustomStringGrid.ApplyOrderToData', { a physical sort rewrites the store }
    'TTyCustomStringGrid.LoadFromCSVText',  { loading the store }
    'TTyGridStrings.Put');                  { the Cols / Rows TStrings view }
var
  src: TStringList;
  lines: TStringList;
  i, j, p, q, depth, seen: Integer;
  ln, routine, bad, tail: string;
  inImpl, ok: Boolean;
begin
  src := TStringList.Create;
  lines := TStringList.Create;
  try
    src.LoadFromFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'source'
      + PathDelim + 'tyControls.Grid.pas');
    lines.Text := StripCode(src.Text);
    bad := '';
    seen := 0;
    routine := '';
    inImpl := False;
    for i := 0 to lines.Count - 1 do
    begin
      ln := lines[i];
      if Trim(ln) = 'implementation' then inImpl := True;
      if not inImpl then Continue;
      if AnsiStartsStr('procedure ', ln) or AnsiStartsStr('function ', ln)
         or AnsiStartsStr('constructor ', ln) or AnsiStartsStr('destructor ', ln) then
      begin
        routine := Copy(ln, Pos(' ', ln) + 1, MaxInt);
        p := 1;
        while (p <= Length(routine)) and (routine[p] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) do
          Inc(p);
        routine := Copy(routine, 1, p - 1);
      end;
      p := Pos('Cells[', ln);
      while p > 0 do
      begin
        { find the matching ']' }
        q := p + Length('Cells[');
        depth := 1;
        while (q <= Length(ln)) and (depth > 0) do
        begin
          if ln[q] = '[' then Inc(depth) else if ln[q] = ']' then Dec(depth);
          Inc(q);
        end;
        tail := TrimLeft(Copy(ln, q, MaxInt));
        { The property itself, alone or behind a dot. FDirtyCells[n] := (#255) is a field of
          another name that ends the same way, and no write to the store. }
        if AnsiStartsStr(':=', tail)
           and not ((p > 1) and (ln[p - 1] in ['A'..'Z', 'a'..'z', '0'..'9', '_'])) then
        begin
          ok := False;
          for j := Low(ALLOWED) to High(ALLOWED) do
            if routine = ALLOWED[j] then ok := True;
          if ok then Inc(seen)
          else bad := bad + LineEnding + '  ' + routine + ': ' + Trim(ln);
        end;
        p := PosEx('Cells[', ln, q);
      end;
    end;
    AssertEquals('user edits that write Cells[] instead of SetEditText:', '', bad);
    { The guard must see something, or it guards nothing. }
    AssertTrue('the guard found the routines it allows', Pos('ShiftCells', src.Text) > 0);
    AssertTrue('and the writes in them: it reads Cells[] := where it stands', seen > 0);
  finally
    lines.Free;
    src.Free;
  end;
end;

{ ================= column class ================= }

procedure TGridHooksTest.TestColumnClassIsWhatTheHeaderCreates;
var
  before: Integer;
  plain: TTyStringGrid;
begin
  before := ColumnClassCalls;
  Build(2, 3);
  AssertEquals('asked once, while constructing', before + 1, ColumnClassCalls);
  AssertEquals('the header creates the subclass''s column class', TProbeColumn.ClassName,
    FGrid.Header.Columns.Add.ClassName);
  AssertTrue('every column is one', FGrid.Header.Columns.Items[0] is TProbeColumn);

  plain := TTyStringGrid.Create(nil);
  try
    AssertEquals('a plain grid still makes TTyGridColumn', TTyGridColumn.ClassName,
      plain.Header.Columns.Add.ClassName);
  finally
    plain.Free;
  end;
end;

{ ================= vertical scroll ================= }

procedure TGridHooksTest.TestDoVScrollSeesTheBarAndNotTheGridsOwnPush;
var
  k: Word;
  before: Integer;
begin
  Build(4, 60);
  AssertTrue('setup: the bar has a range', FGrid.VScrollBar.Max > 0);

  { The grid scrolling itself (the cursor followed) pushes into the bar: not a user scroll. }
  FGrid.MoveCursor(0, 40);
  AssertTrue('setup: the grid did scroll', FGrid.VScrollBar.Position > 0);
  AssertEquals('the grid''s own push is not reported', 0, FGrid.VScrolls.Count);

  { The bar moved by the user (here a key routed to it, the way a host does since #56). }
  before := FGrid.VScrollBar.Position;
  k := VK_UP;
  AssertTrue('setup: the bar took the key', FGrid.VScrollBar.ScrollByKey(k));
  AssertEquals('the bar''s move reaches DoVScroll once', 1, FGrid.VScrolls.Count);
  AssertEquals('with the bar''s new position', IntToStr(FGrid.VScrollBar.Position),
    FGrid.VScrolls[0]);
  AssertTrue('setup: it did move', FGrid.VScrollBar.Position < before);
  AssertEquals('and the default still scrolls the grid there',
    FGrid.VScrollBar.Position, FGrid.ScrollPos);
end;

{ ================= cursor moved ================= }

procedure TGridHooksTest.TestCursorMovedAfterKeyboardAndMouseMoves;
begin
  Build(4, 10);
  AssertEquals('setup: the cursor starts at the origin', '0:0', Key(FGrid.Col, FGrid.Row));
  AssertTrue('setup: Down was handled', FGrid.PressKey(VK_DOWN));
  AssertEquals('a key move is reported once', 1, FGrid.Moves.Count);
  AssertEquals('from where to where', '0:0>0:1', FGrid.Moves[0]);

  FGrid.ClickCell(2, 3);
  AssertEquals('setup: the click moved the cursor', '2:3', Key(FGrid.Col, FGrid.Row));
  AssertEquals('a click is reported once', 2, FGrid.Moves.Count);
  AssertEquals('from where to where', '0:1>2:3', FGrid.Moves[1]);

  FGrid.Row := 5;
  AssertEquals('so is a host setting Row', '2:3>2:5', FGrid.Moves[2]);
end;

procedure TGridHooksTest.TestCursorMovedNotAfterAVetoOrANoOp;
begin
  Build(4, 10);
  FGrid.OnSelectCell := @VetoMove;
  FVeto := True;
  FGrid.PressKey(VK_DOWN);
  FGrid.ClickCell(2, 3);
  AssertEquals('setup: the veto held', '0:0', Key(FGrid.Col, FGrid.Row));
  AssertEquals('a vetoed move is not reported', 0, FGrid.Moves.Count);

  FVeto := False;
  FGrid.MoveCursor(0, 0);
  FGrid.PressKey(VK_UP);    { already on the first row }
  AssertEquals('a move to where the cursor already is is not reported', 0, FGrid.Moves.Count);
end;

{ ---- THeaderHookGrid ---- }

constructor THeaderHookGrid.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Log := TStringList.Create;
  Allow := True;
end;

destructor THeaderHookGrid.Destroy;
begin
  inherited Destroy;
  Log.Free;
end;

procedure THeaderHookGrid.HeaderSectionClicked(ACol: Integer);
begin
  inherited HeaderSectionClicked(ACol);
  Log.Add('clicked ' + IntToStr(ACol));
end;

procedure THeaderHookGrid.ColumnSized(ACol: Integer);
begin
  inherited ColumnSized(ACol);
  Log.Add('sized ' + IntToStr(ACol));
end;

procedure THeaderHookGrid.ColumnMoved(AFromPos, AToPos: Integer);
begin
  inherited ColumnMoved(AFromPos, AToPos);
  Log.Add(Format('moved %d %d', [AFromPos, AToPos]));
end;

function THeaderHookGrid.CanToggleCellCheck(ACol, ARow: Integer): Boolean;
begin
  Result := inherited CanToggleCellCheck(ACol, ARow) and Allow;
  Log.Add('asked ' + Key(ACol, ARow));
end;

function THeaderHookGrid.TitlePoint(ACol: Integer): TPoint;
var
  r: TRect;
begin
  r := CellRect(ACol, 0);
  Result := Point((r.Left + r.Right) div 2, HeaderHeightPx div 2);
end;

function THeaderHookGrid.DividerPoint(ACol: Integer): TPoint;
begin
  Result := Point(ColumnResizeEdgeX(ACol), HeaderHeightPx div 2);
end;

procedure THeaderHookGrid.Press(const APt: TPoint);
begin
  MouseDown(mbLeft, [], APt.X, APt.Y);
end;

procedure THeaderHookGrid.DragTo(const APt: TPoint);
begin
  MouseMove([ssLeft], APt.X, APt.Y);
end;

procedure THeaderHookGrid.Release(const APt: TPoint);
begin
  MouseUp(mbLeft, [], APt.X, APt.Y);
end;

function THeaderHookGrid.PressKey(AKey: Word): Word;
begin
  Result := AKey;
  KeyDown(Result, []);
end;

{ ---- TGridHeaderHooksTest ---- }

procedure TGridHeaderHooksTest.SetUp;
var
  i: Integer;
  c: TTyColumn;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 700, 500);
  FGrid := THeaderHookGrid.Create(FForm);
  FGrid.Parent := FForm;
  FGrid.Font.PixelsPerInch := 96;
  FGrid.SetBounds(0, 0, 500, 240);
  for i := 0 to 3 do
  begin
    c := FGrid.Header.Columns.Add as TTyColumn;
    c.Width := 90;
    c.Text := 'C' + IntToStr(i);
  end;
  FGrid.RowCount := 5;
  FChanges := 0;
  FEdits := 0;
end;

procedure TGridHeaderHooksTest.TearDown;
begin
  FreeAndNil(FForm);
  FGrid := nil;
end;

procedure TGridHeaderHooksTest.CountChange(Sender: TObject; ACol, ARow: Integer;
  AChecked: Boolean);
begin
  Inc(FChanges);
end;

procedure TGridHeaderHooksTest.CountEdit(Sender: TObject; ACol, ARow: Integer;
  const AOldText, ANewText: string; var AAccept: Boolean);
begin
  Inc(FEdits);
end;

{ M: the hook not called, or called for a release on another title. }
procedure TGridHeaderHooksTest.TestATitleClickReachesHeaderSectionClicked;
begin
  FGrid.Press(FGrid.TitlePoint(2));
  AssertEquals('not on the press', 0, FGrid.Log.Count);
  FGrid.Release(FGrid.TitlePoint(2));
  AssertEquals('on the release', 'clicked 2', Trim(FGrid.Log.Text));
  FGrid.Log.Clear;
  FGrid.Press(FGrid.TitlePoint(2));
  FGrid.Release(FGrid.TitlePoint(1));
  AssertEquals('released on another title: nothing', 0, FGrid.Log.Count);
end;

procedure TGridHeaderHooksTest.TestADividerDragReachesColumnSizedOnly;
var
  pt: TPoint;
begin
  pt := FGrid.DividerPoint(1);
  FGrid.Press(pt);
  FGrid.DragTo(Point(pt.X + 15, pt.Y));
  AssertEquals('nothing while dragging', 0, FGrid.Log.Count);
  FGrid.Release(Point(pt.X + 15, pt.Y));
  AssertEquals('the width', 105, (FGrid.Header.Columns.Items[1] as TTyColumn).Width);
  AssertEquals('sized, no click', 'sized 1', Trim(FGrid.Log.Text));
end;

procedure TGridHeaderHooksTest.TestAColumnDragReachesColumnMovedOnly;
begin
  FGrid.Press(FGrid.TitlePoint(0));
  FGrid.DragTo(FGrid.TitlePoint(2));
  FGrid.Release(FGrid.TitlePoint(2));
  AssertEquals('moved from position 0 to 2, no click', 'moved 0 2', Trim(FGrid.Log.Text));
  AssertEquals('it is at 2', 2, (FGrid.Header.Columns.Items[0] as TTyColumn).Position);
end;

{ M: the veto asked after the write, or not at all. }
procedure TGridHeaderHooksTest.TestCanToggleCellCheckVetoesTheWholeToggle;
begin
  (FGrid.Header.Columns.Items[1] as TTyGridColumn).EditorKind := gekCheckBox;
  FGrid.Cells[1, 0] := '';
  FGrid.OnCheckBoxChange := @CountChange;
  FGrid.OnCellEdited := @CountEdit;
  FGrid.Col := 1;
  FGrid.Allow := False;
  FGrid.PressKey(VK_SPACE);
  AssertEquals('asked', 'asked 1:0', Trim(FGrid.Log.Text));
  AssertEquals('vetoed: not written', '', FGrid.Cells[1, 0]);
  AssertEquals('no OnCellEdited', 0, FEdits);
  AssertEquals('no OnCheckBoxChange', 0, FChanges);
  FGrid.Allow := True;
  FGrid.PressKey(VK_SPACE);
  AssertEquals('allowed: written', '1', FGrid.Cells[1, 0]);
  AssertEquals('OnCellEdited', 1, FEdits);
  AssertEquals('OnCheckBoxChange', 1, FChanges);
end;

{ ---- #717: the editors are made when they are first needed ---- }

const
  EditorKinds: array[0..10] of TTyGridEditorKind = (gekText, gekNumeric, gekPassword, gekSpin,
    gekSlider, gekMemo, gekMask, gekCalculator, gekPickList, gekDate, gekTime);
  EditorClasses: array[0..10] of string = ('TTyEdit', 'TTyEdit', 'TTyEdit', 'TTySpinEdit',
    'TTyTrackBar', 'TTyMemo', 'TTyGridMaskEdit', 'TTyCalcEdit', 'TTyComboBox',
    'TTyDateTimePicker', 'TTyDateTimePicker');
  FilterCol = High(EditorKinds) + 1;    { not a column: the filter row's editor }

type
  TCtlCrack = class(TControl);
  TWinCrack = class(TWinControl);
  TEditCrack = class(TTyCustomEdit);
  TTrackCrack = class(TTyCustomTrackBar);
  TMemoCrack = class(TTyCustomMemo);
  TComboCrack = class(TTyCustomComboBox);
  TPickerCrack = class(TTyCustomDateTimePicker);

constructor TBirthGrid.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Joined := TStringList.Create;
end;

destructor TBirthGrid.Destroy;
begin
  if TouchWhenDying then
  begin
    InlineEditor.OnKeyDown := nil;
    FilterEditor.OnExit := nil;
  end;
  FreeAndNil(Joined);
  inherited Destroy;
end;

procedure TBirthGrid.WndProc(var AMessage: TLMessage);
var
  c: TControl;
begin
  if (AMessage.Msg = CM_CONTROLLISTCHANGE) and (AMessage.LParam <> 0) and (Joined <> nil) then
  begin
    c := TControl(AMessage.WParam);
    Joined.Add(c.ClassName + BoolToStr(c.Visible, ' visible', ' hidden')
      + BoolToStr(csNoDesignVisible in c.ControlStyle, ' kept out', ' designer'));
  end;
  inherited WndProc(AMessage);
end;

procedure TBirthGrid.MakeAllEditors;
var
  all: array[0..8] of TWinControl;
  i: Integer;
begin
  all[0] := InlineEditor;
  all[1] := FilterEditor;
  all[2] := SpinEditor;
  all[3] := SliderEditor;
  all[4] := MemoEditor;
  all[5] := CalcEditor;
  all[6] := MaskEditor;
  all[7] := PickEditor;
  all[8] := DateEditor;
  for i := 0 to High(all) do
    if all[i] = nil then raise Exception.CreateFmt('editor %d is nil', [i]);
end;

procedure TBirthGrid.SetDesignTime;
begin
  SetDesigning(True, True);
end;

function TBirthGrid.FilterEd: TTyEdit;
begin
  Result := FilterEditor;
end;

function TBirthGrid.SpinEd: TTySpinEdit;
begin
  Result := SpinEditor;
end;

procedure TBirthGrid.PaintIt;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(Width, Height);
    RenderTo(bmp.Canvas, Rect(0, 0, Width, Height), Font.PixelsPerInch);
  finally
    bmp.Free;
  end;
end;

procedure TBirthGrid.PaintWindow_;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(Width, Height);
    PaintWindow(bmp.Canvas.Handle);
  finally
    bmp.Free;
  end;
end;

function TBirthGrid.RowsTop: Integer;
begin
  Result := FrozenHeightPx;
end;

procedure TBirthGrid.Press(AKey: Word; AShift: TShiftState);
begin
  KeyDown(AKey, AShift);
end;

procedure TBirthGrid.TypeText(const AText: string);
var
  u: TUTF8Char;
  c: Char;
begin
  { as LCL hands a key over: the whole character first, then its byte }
  u := AText;
  UTF8KeyPress(u);
  if Length(u) <> 1 then Exit;
  c := u[1];
  KeyPress(c);
end;

function TBirthGrid.Editors: string;
var
  l: TStringList;
  i: Integer;
begin
  l := TStringList.Create;
  try
    l.Sorted := True;
    l.Duplicates := dupAccept;
    for i := 0 to ControlCount - 1 do
      if (Controls[i].Owner = Self) and not (Controls[i] is TTyScrollBar) then
        l.Add(Controls[i].ClassName);
    Result := l.CommaText;
  finally
    l.Free;
  end;
end;

procedure TGridEditorBirthTest.SetUp;
begin
  FEdits := 0;
end;

procedure TGridEditorBirthTest.TearDown;
begin
  DropForm;
  FreeAndNil(FLink);
end;

procedure TGridEditorBirthTest.GiveLink(Sender: TObject; ACol, ARow: Integer;
  var ALink: TTyGridEditLink);
begin
  if FLink = nil then FLink := TProbeLink.Create;
  ALink := FLink;
end;

function TGridEditorBirthTest.Pending: string;
var
  ed: TWinControl;
begin
  ed := FGrid.InplaceEditor;
  if ed is TTyTrackBar then Result := IntToStr(TTyTrackBar(ed).Position)
  else if ed is TTyDateTimePicker then
    Result := FormatDateTime('yyyymmddhhnn', TTyDateTimePicker(ed).DateTime)
  else if ed is TTyComboBox then Result := IntToStr(TTyComboBox(ed).ItemIndex)
  else Result := TCtlCrack(TControl(ed)).Text;
end;

procedure TGridEditorBirthTest.HeightOf(Sender: TObject; ARow: Integer; var AHeight: Integer);
begin
  Inc(FEdits);
  AHeight := 20 + 10 * (ARow mod 3);
end;

procedure TGridEditorBirthTest.ScaleForm(AFrom, ATo: Integer);
begin
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, FForm.Width,
    MulDiv(FForm.Width, ATo, AFrom));
end;

procedure TGridEditorBirthTest.CheckRect(const AWhat: string; const AExpected, AGot: TRect);
begin
  AssertEquals(AWhat, Format('%d,%d,%d,%d', [AExpected.Left, AExpected.Top, AExpected.Right,
    AExpected.Bottom]), Format('%d,%d,%d,%d', [AGot.Left, AGot.Top, AGot.Right, AGot.Bottom]));
end;

procedure TGridEditorBirthTest.DropForm;
begin
  FreeAndNil(FForm);
  FreeAndNil(FTheme);
  FGrid := nil;
  FPanel := nil;
end;

procedure TGridEditorBirthTest.CountEdit(Sender: TObject; ACol, ARow: Integer;
  const AText: string);
begin
  Inc(FEdits);
end;

procedure TGridEditorBirthTest.BuildForm(AAllAtOnce: Boolean);
const
  CValue: array[0..High(EditorKinds)] of string = ('alpha', '12.5', 'secret', '42', '30',
    'one two', '123', '77', 'two', '', '13:45');
var
  i, r: Integer;
  c: TTyGridColumn;
begin
  DropForm;
  TyRegisterBuiltinThemes;
  FTheme := TTyStyleController.Create(nil);
  FTheme.ThemeName := 'default';
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 1300, 600);
  FForm.Font.PixelsPerInch := 96;
  FPanel := TTyPanel.Create(FForm);
  FPanel.Parent := FForm;
  FPanel.SetBounds(0, 0, 1250, 500);
  FGrid := TBirthGrid.Create(FForm);
  if AAllAtOnce then FGrid.MakeAllEditors;
  FGrid.Parent := FPanel;
  FGrid.SetBounds(0, 0, 1200, 300);
  for i := 0 to High(EditorKinds) do
  begin
    c := FGrid.Header.Columns.Add as TTyGridColumn;
    c.Width := 90;
    c.Text := 'C' + IntToStr(i);
    c.EditorKind := EditorKinds[i];
    c.MinValue := 0;
    c.MaxValue := 100;
  end;
  (FGrid.Header.Columns.Items[6] as TTyGridColumn).EditMask := '000;0;_';
  (FGrid.Header.Columns.Items[8] as TTyGridColumn).PickList.CommaText := 'one,two,three';
  FGrid.ShowFilterRow := True;
  FGrid.RowCount := 6;
  for r := 0 to 5 do
    for i := 0 to High(EditorKinds) do
      if EditorKinds[i] = gekDate then
        FGrid.Cells[i, r] := DateToStr(EncodeDate(2021, 5, 6 + r))
      else
        FGrid.Cells[i, r] := CValue[i];
end;

procedure TGridEditorBirthTest.TestAFreshGridHasNoEditors;
var
  draw: TTyDrawGrid;
  g: TTyStringGrid;
begin
  draw := TTyDrawGrid.Create(nil);
  g := TTyStringGrid.Create(nil);
  try
    AssertEquals('the controls on it are a draw grid''s', draw.ControlCount, g.ControlCount);
    AssertEquals('so are the components it owns', draw.ComponentCount, g.ComponentCount);
  finally
    g.Free;
    draw.Free;
  end;
end;

{ Everything but an edit. Mutation: a Get function where the grid only asks (is one open,
  hide it): the count goes up. }
procedure TGridEditorBirthTest.TestUsingTheGridMakesNone;
var
  controls, components: Integer;

  procedure Still(const AMsg: string);
  begin
    AssertEquals(AMsg + ': no editor', '', FGrid.Editors);
    AssertEquals(AMsg + ': no other control', controls, FGrid.ControlCount);
    AssertEquals(AMsg + ': no other component', components, FGrid.ComponentCount);
  end;

begin
  BuildForm(False);
  controls := FGrid.ControlCount;
  components := FGrid.ComponentCount;
  Still('filled');
  FForm.HandleNeeded;
  FGrid.HandleNeeded;
  Still('with a window');
  FGrid.PaintIt;
  Still('painted');
  FGrid.SetBounds(0, 0, 300, 120);
  FGrid.TopRow := 3;
  FGrid.ScrollIntoView(8, 5);
  Still('scrolled');
  FGrid.SortByColumn(0, sdDescending);
  FGrid.HideRow(2);
  FGrid.UnhideRow(2);
  Still('sorted and hidden');
  FGrid.Row := 1;
  FGrid.Col := 3;
  FGrid.Press(VK_DOWN);
  FGrid.Press(VK_RIGHT, [ssShift]);
  FGrid.SelectAll;
  AssertTrue('there is text to copy', FGrid.SelectionAsText <> '');
  Still('moved and selected');
  AssertFalse('nothing is being edited', FGrid.Editing);
  AssertTrue('no editor is in use', (FGrid.EditorControl = nil) and (FGrid.InplaceEditor = nil));
  FGrid.EndEdit(True);
  FGrid.EndEdit(False);
  AssertTrue('nothing holds the cursor', FGrid.TryEndEdit(True));
  FGrid.EndFilterEdit(True);
  Still('asked about the edit');
  FTheme.Mode := 'dark';
  FGrid.Controller := FTheme;
  FTheme.Density := tdModern;
  FGrid.PaintIt;
  Still('another theme and density');
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 144, FForm.Width, MulDiv(FForm.Width, 144, 96));
  FGrid.Font.Size := 14;
  FForm.BiDiMode := bdRightToLeft;
  FGrid.PaintIt;
  Still('another scale, font and reading direction');
  FGrid.Enabled := False;
  FGrid.Enabled := True;
  FGrid.ReadOnly := True;
  AssertFalse('a read-only grid opens nothing', FGrid.BeginEdit(0, 1));
  FGrid.ReadOnly := False;
  FGrid.Options := FGrid.Options + [goAlwaysShowEditor];
  FGrid.Options := FGrid.Options - [goAlwaysShowEditor];
  FGrid.InsertRow(1);
  FGrid.DeleteRow(1);
  Still('disabled, read-only, a row in and out');
end;

{ Every column is edited more than once: the first edit makes one editor, the others none. Text,
  numbers and passwords share one, dates and times another. Mutations: a Get function for the
  field anywhere the grid only asks (EditorControl, PendingEditText, TypeIntoCell, EndEdit ...):
  an editor of another kind appears. }
procedure TGridEditorBirthTest.TestEachKindIsMadeOnItsFirstEditAndUsedAgain;
var
  i, had: Integer;
  first: TWinControl;
  msg: string;
begin
  { on a grid of its own, each kind makes its editor and no other }
  for i := 0 to High(EditorKinds) do
  begin
    BuildForm(False);
    msg := Format('kind %d', [Ord(EditorKinds[i])]);
    AssertTrue(msg + ': opens', FGrid.BeginEdit(i, 1));
    AssertEquals(msg + ': this one and no other', EditorClasses[i], FGrid.Editors);
    first := FGrid.InplaceEditor;
    AssertTrue(msg + ': it is the one in use', first <> nil);
    AssertEquals(msg + ': of its class', EditorClasses[i], first.ClassName);
    AssertTrue(msg + ': open', first.Visible);
    { the edit goes on: whatever the grid asks about its editors makes none of them. The cell
      scrolls, the edit is committed, another cell is emptied into the editor and typed into. }
    FGrid.TopRow := 2;
    FGrid.TopRow := 0;
    AssertTrue(msg + ': Esc works', FGrid.EditorCanCancelForTest);
    AssertTrue(msg + ': committed', FGrid.TryEndEdit(True));
    AssertFalse(msg + ': closed', first.Visible);
    AssertTrue(msg + ': none in use', FGrid.InplaceEditor = nil);
    FGrid.Row := 2;
    FGrid.Col := i;
    FGrid.Press(VK_DELETE);
    AssertTrue(msg + ': Delete opens it', FGrid.Editing);
    FGrid.EndEdit(False);
    FGrid.TypeText('1');
    FGrid.EndEdit(False);
    AssertEquals(msg + ': still this one and no other', EditorClasses[i], FGrid.Editors);
    had := FGrid.ComponentCount;
    AssertTrue(msg + ': opens again', FGrid.BeginEdit(i, 3));
    AssertSame(msg + ': the same editor', first, FGrid.InplaceEditor);
    AssertEquals(msg + ': nothing new', had, FGrid.ComponentCount);
    FGrid.EndEdit(False);
  end;
  { all of them on one grid }
  for i := 0 to High(EditorKinds) do
  begin
    AssertTrue(FGrid.BeginEdit(i, 2));
    AssertEquals('each kind in turn', EditorClasses[i], FGrid.InplaceEditor.ClassName);
    FGrid.EndEdit(False);
  end;
  AssertEquals('one editor of each', 'TTyCalcEdit,TTyComboBox,TTyDateTimePicker,TTyEdit,'
    + 'TTyGridMaskEdit,TTyMemo,TTySpinEdit,TTyTrackBar', FGrid.Editors);
  { an editor the application hid during the edit: no other is made to ask it instead }
  BuildForm(False);
  AssertTrue(FGrid.BeginEdit(3, 1));
  FGrid.InplaceEditor.Visible := False;
  FGrid.EndEdit(True);
  AssertFalse('the edit ends', FGrid.Editing);
  AssertEquals('the spin edit alone', 'TTySpinEdit', FGrid.Editors);
end;

{ Each editor as it is made is tied to the grid: what is typed is told to OnEditChange, leaving
  it commits, Esc drops it. Mutations: any handler a Get function assigns, left out. }
procedure TGridEditorBirthTest.TestEveryEditorReportsBack;
const
  { '': whatever Up makes of the date or the time }
  CNew: array[0..High(EditorKinds)] of string = ('beta', '7.5', 'open', '43', '31', 'three',
    '456', '78', 'three', '', '');

  procedure Change(AEditor: TWinControl; const AText: string);
  var
    up: Word;
  begin
    if AEditor is TTyTrackBar then TTyTrackBar(AEditor).Position := StrToInt(AText)
    else if AEditor is TTySpinEdit then TTySpinEdit(AEditor).Value := StrToInt(AText)
    else if AEditor is TTyComboBox then
      TTyComboBox(AEditor).ItemIndex := TTyComboBox(AEditor).Items.IndexOf(AText)
    else if AEditor is TTyDateTimePicker then
    begin
      { a value set from code is not a change to it: only a key is }
      up := VK_UP;
      TWinCrack(AEditor).KeyDown(up, []);
    end
    else TCtlCrack(TControl(AEditor)).Text := AText;
  end;

var
  k: Integer;
  ed: TWinControl;
  esc: Word;
  want, was, msg: string;
begin
  for k := 0 to High(EditorKinds) do
  begin
    BuildForm(False);
    msg := Format('column %d', [k]);
    want := CNew[k];
    FGrid.OnEditChange := @CountEdit;

    FEdits := 0;
    was := FGrid.Cells[k, 1];
    AssertTrue(msg + ': editing', FGrid.BeginEdit(k, 1));
    AssertEquals(msg + ': opening it is no change', 0, FEdits);
    ed := FGrid.InplaceEditor;
    Change(ed, want);
    AssertTrue(msg + ': the change is told', FEdits > 0);
    if EditorKinds[k] = gekDate then want := DateToStr((ed as TTyDateTimePicker).Date)
    else if EditorKinds[k] = gekTime then
      want := FormatDateTime('hh:nn', (ed as TTyDateTimePicker).DateTime);
    AssertTrue(msg + ': it is a change', want <> was);
    { a pick commits at once }
    if EditorKinds[k] <> gekPickList then ed.OnExit(ed);
    AssertFalse(msg + ': left', FGrid.Editing);
    AssertEquals(msg + ': committed', want, TrimRight(FGrid.Cells[k, 1]));

    was := FGrid.Cells[k, 3];
    AssertTrue(msg + ': editing again', FGrid.BeginEdit(k, 3));
    if EditorKinds[k] <> gekPickList then Change(ed, want);
    esc := VK_ESCAPE;
    ed.OnKeyDown(ed, esc, []);
    AssertFalse(msg + ': Esc closes it', FGrid.Editing);
    AssertEquals(msg + ': and drops the change', was, FGrid.Cells[k, 3]);
  end;
  { the drop-down left without a pick }
  AssertTrue(FGrid.BeginEdit(8, 1));
  ed := FGrid.InplaceEditor;
  ed.OnExit(ed);
  AssertFalse('leaving the drop-down closes it', FGrid.Editing);
  AssertTrue('the grid hears of its list closing',
    Assigned((ed as TTyComboBox).OnCloseUp));
  { and the filter's: Enter, Esc and leaving end it }
  FGrid.BeginFilterEdit(0);
  FGrid.FilterEd.Text := 'alp';
  esc := VK_ESCAPE;
  FGrid.FilterEd.OnKeyDown(FGrid.FilterEd, esc, []);
  AssertFalse('Esc closes the filter box', FGrid.FilterEd.Visible);
  AssertEquals('and filters nothing', '', FGrid.FilterText(0));
  FGrid.BeginFilterEdit(0);
  FGrid.FilterEd.Text := 'alp';
  FGrid.FilterEd.OnExit(FGrid.FilterEd);
  AssertFalse('leaving it closes it', FGrid.FilterEd.Visible);
  AssertEquals('and filters', 'alp', FGrid.FilterText(0));
end;

procedure TGridEditorBirthTest.TestTheFilterRowMakesOnlyItsOwn;
var
  components, i: Integer;
  first: TTyEdit;
  pause: TTimer;
begin
  BuildForm(False);
  components := FGrid.ComponentCount;
  FGrid.BeginFilterEdit(0);
  AssertEquals('one edit', 'TTyEdit', FGrid.Editors);
  AssertEquals('and the timer that waits for the typing to stop', components + 2,
    FGrid.ComponentCount);
  first := FGrid.FilterEd;
  AssertTrue('it is open', first.Visible);
  pause := nil;
  for i := 0 to FGrid.ComponentCount - 1 do
    if FGrid.Components[i] is TTimer then pause := TTimer(FGrid.Components[i]);
  AssertTrue('the timer is there and rests', (pause <> nil) and not pause.Enabled);
  AssertEquals('it waits 300 ms', 300, pause.Interval);
  first.Text := 'al';
  AssertTrue('typing starts it', pause.Enabled);
  pause.OnTimer(pause);
  AssertEquals('and when it is over, the text filters', 'al', FGrid.FilterText(0));
  AssertFalse('once', pause.Enabled);
  AssertTrue('with the box still open', first.Visible);
  first.Text := 'alp';
  FGrid.EndFilterEdit(True);
  AssertEquals('what was typed filters', 'alp', FGrid.FilterText(0));
  AssertFalse('closed', first.Visible);
  FGrid.BeginFilterEdit(1);
  AssertSame('the same edit for the next column', first, FGrid.FilterEd);
  AssertEquals('nothing new', components + 2, FGrid.ComponentCount);
  FGrid.EndFilterEdit(False);
  FGrid.SetFilterText(0, '');
  AssertTrue('a cell', FGrid.BeginEdit(0, 1));
  AssertEquals('has an edit of its own', 'TTyEdit,TTyEdit', FGrid.Editors);
  AssertTrue('which is not the filter''s', FGrid.InplaceEditor <> TWinControl(first));
end;

function TGridEditorBirthTest.Happens(AIndex: Integer): string;

  procedure Scale(AFrom, ATo: Integer);
  begin
    FForm.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, FForm.Width,
      MulDiv(FForm.Width, ATo, AFrom));
  end;

begin
  Result := '';
  case AIndex of
    0: Result := 'nothing';
    1:
      begin
        Result := 'scaled to 150%';
        Scale(96, 144);
      end;
    2:
      begin
        Result := 'scaled, back, and to 200%';
        Scale(96, 144);
        Scale(144, 96);
        Scale(96, 192);
      end;
    3:
      begin
        Result := 'a dark theme on the grid';
        FTheme.Mode := 'dark';
        FGrid.Controller := FTheme;
      end;
    4:
      begin
        Result := 'a dark theme on the panel';
        FTheme.Mode := 'dark';
        FPanel.Controller := FTheme;
      end;
    5:
      begin
        Result := 'another density';
        FPanel.Controller := FTheme;
        FTheme.Density := tdModern;
      end;
    6:
      begin
        Result := 'its theme changed';
        FGrid.Controller := FTheme;
        FTheme.LoadThemeCssAdditive('TyEdit { font-size: 15px; background: #ddeeff; } '
          + 'TyComboBox { background: #ffddee; } TyMemo { color: #112233; }');
      end;
    7:
      begin
        Result := 'right to left';
        FForm.BiDiMode := bdRightToLeft;
      end;
    8:
      begin
        Result := 'a font of the grid''s own';
        FGrid.Font.Name := 'Courier New';
        FGrid.Font.Size := 14;
        FGrid.Font.Style := [fsBold];
      end;
    9:
      begin
        Result := 'the form''s font';
        FForm.Font.Size := 13;
        FForm.Font.Color := clRed;
      end;
    10:
      begin
        Result := 'hint, cursor, colour';
        FForm.ShowHint := True;
        FGrid.Hint := 'h';
        FGrid.Cursor := crHandPoint;
        FGrid.Color := clYellow;
      end;
    11:
      begin
        Result := 'disabled and enabled';
        FGrid.Enabled := False;
        FGrid.Enabled := True;
        FGrid.TabStop := False;
      end;
    12:
      begin
        Result := 'a style of the grid''s own';
        FGrid.StyleClass := 'danger';
        FGrid.StyleOverride := '--row-height: 40px;';
      end;
    13:
      begin
        Result := 'a font, a theme, then scaled';
        FGrid.Font.Size := 11;
        FPanel.Controller := FTheme;
        Scale(96, 144);
        FTheme.Mode := 'dark';
      end;
    14:
      begin
        Result := 'moved to another parent';
        FGrid.Parent := FForm;
      end;
    15:
      begin
        Result := 'in the designer';
        FGrid.SetDesignTime;
      end;
    16:
      begin
        Result := 'a PPI of the grid''s own';
        FGrid.Font.PixelsPerInch := 120;
      end;
  end;
end;

function TGridEditorBirthTest.LookAt(AEditor: TWinControl): TStringList;
var
  l: TStringList;

  procedure Published_(const APrefix: string; AObject: TObject; ADepth: Integer);
  var
    list: PPropList;
    i, n: Integer;
    info: PPropInfo;
    sub: TObject;
    v: string;
  begin
    n := GetPropList(AObject, list);
    try
      for i := 0 to n - 1 do
      begin
        info := list^[i];
        { TabOrder: TestALateEditorStandsWhereTheEarlyOneStood }
        if (info^.GetProc = nil) or (info^.Name = 'TabOrder') then Continue;
        { a picker that shows a date keeps the time of day it was made, and shows it nowhere }
        if (AObject is TTyDateTimePicker) and (TTyDateTimePicker(AObject).Kind = dtkDate)
           and ((info^.Name = 'DateTime') or (info^.Name = 'Time')) then Continue;
        case info^.PropType^.Kind of
          tkInteger, tkChar, tkWChar, tkBool: v := IntToStr(GetOrdProp(AObject, info));
          tkEnumeration: v := GetEnumProp(AObject, info);
          tkSet: v := GetSetProp(AObject, info, True);
          tkInt64, tkQWord: v := IntToStr(GetInt64Prop(AObject, info));
          tkFloat: v := FloatToStr(GetFloatProp(AObject, info));
          tkSString, tkLString, tkAString, tkWString, tkUString: v := GetStrProp(AObject, info);
          tkMethod: v := BoolToStr(GetMethodProp(AObject, info).Code <> nil, 'set', 'nil');
          tkClass:
            begin
              sub := GetObjectProp(AObject, info);
              if sub = nil then v := 'nil'
              else if sub is TStrings then v := TStrings(sub).CommaText
              else if (sub is TPersistent) and not (sub is TComponent) and (ADepth < 2) then
              begin
                Published_(APrefix + info^.Name + '.', sub, ADepth + 1);
                Continue;
              end
              else if sub = TObject(FTheme) then v := 'the theme'
              else v := sub.ClassName;
            end;
        else
          v := '?';
        end;
        l.Add(APrefix + info^.Name + ' = ' + v);
      end;
    finally
      FreeMem(list);
    end;
  end;

  procedure Drawn;
  var
    bmp: TBitmap;
    r: TRect;
    x, y, ppi: Integer;
    sum: Cardinal;
    p: PByte;
  begin
    bmp := TBitmap.Create;
    try
      bmp.PixelFormat := pf32bit;
      bmp.SetSize(AEditor.Width, AEditor.Height);
      bmp.Canvas.Brush.Color := clFuchsia;
      bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
      r := Rect(0, 0, bmp.Width, bmp.Height);
      ppi := AEditor.Font.PixelsPerInch;
      if AEditor is TTyCustomEdit then TEditCrack(AEditor).RenderTo(bmp.Canvas, r, ppi)
      else if AEditor is TTyCustomTrackBar then TTrackCrack(AEditor).RenderTo(bmp.Canvas, r, ppi)
      else if AEditor is TTyCustomMemo then TMemoCrack(AEditor).RenderTo(bmp.Canvas, r, ppi)
      else if AEditor is TTyCustomComboBox then TComboCrack(AEditor).RenderTo(bmp.Canvas, r, ppi)
      else if AEditor is TTyCustomDateTimePicker then
        TPickerCrack(AEditor).RenderTo(bmp.Canvas, r, ppi)
      else
        raise Exception.Create('no way to draw ' + AEditor.ClassName);
      for y := 0 to bmp.Height - 1 do
      begin
        p := bmp.RawImage.GetLineStart(y);
        sum := 0;
        for x := 0 to bmp.Width * 4 - 1 do
        begin
          sum := ((QWord(sum) * 16777619) and $FFFFFFFF) xor p^;
          Inc(p);
        end;
        l.Add(Format('pixels of line %d: %.8x', [y, sum]));
      end;
    finally
      bmp.Free;
    end;
  end;

var
  c: TCtlCrack;
  i: Integer;
begin
  l := TStringList.Create;
  Result := l;
  c := TCtlCrack(TControl(AEditor));
  l.Add('class ' + AEditor.ClassName);
  Published_('', AEditor, 0);
  l.Add(Format('place %d %d %d %d', [c.Left, c.Top, c.Width, c.Height]));
  l.Add(Format('size limits %d %d %d %d', [c.Constraints.MinWidth, c.Constraints.MinHeight,
    c.Constraints.MaxWidth, c.Constraints.MaxHeight]));
  l.Add(Format('font %s %d at %d, colour %x, style %d', [c.Font.Name, c.Font.Height,
    c.Font.PixelsPerInch, c.Font.Color, Integer(c.Font.Style)]));
  l.Add(Format('colour %x, cursor %d, hint "%s"', [c.Color, c.Cursor, c.Hint]));
  l.Add('follows the parent: ' + BoolToStr(c.ParentFont, 'font ', '')
    + BoolToStr(c.ParentColor, 'colour ', '') + BoolToStr(c.ParentShowHint, 'hint ', '')
    + BoolToStr(c.ParentBidiMode, 'direction ', '')
    + BoolToStr(TWinCrack(AEditor).ParentDoubleBuffered, 'buffer', ''));
  l.Add('enabled ' + BoolToStr(c.Enabled, True) + ', hint ' + BoolToStr(c.ShowHint, True)
    + ', direction ' + IntToStr(Ord(c.BiDiMode)) + ', buffered '
    + BoolToStr(TWinCrack(AEditor).DoubleBuffered, True)
    + ', tab stop ' + BoolToStr(AEditor.TabStop, True));
  l.Add('style ' + SetToString(PTypeInfo(TypeInfo(TControlStyle)), LongInt(c.ControlStyle), True));
  l.Add('designing ' + BoolToStr(csDesigning in c.ComponentState, True));
  l.Add('themed by ' + BoolToStr(TyEffectiveController(AEditor) = FTheme, 'the theme',
    'the default'));
  for i := 0 to AEditor.ControlCount - 1 do
    l.Add('holds ' + AEditor.Controls[i].ClassName + BoolToStr(AEditor.Controls[i].Visible,
      ' shown', ' hidden'));
  Drawn;
end;

procedure TGridEditorBirthTest.AssertSameEditor(const AMsg: string; AWant, AGot: TStringList);
var
  i: Integer;
begin
  for i := 0 to AWant.Count - 1 do
    if i < AGot.Count then
      AssertEquals(AMsg, AWant[i], AGot[i]);
  AssertEquals(AMsg + ': as much to say', AWant.Count, AGot.Count);
end;

{ Two grids go through the same, one after the other; one had every editor from the start, as
  every grid had before #717. The editors that open afterwards must be the same in both. }
procedure TGridEditorBirthTest.TestALateEditorIsLikeAnEarlyOne;
var
  i, k, t: Integer;
  what: string;
  looks: array[Boolean, 0..FilterCol] of TStringList;
  early: Boolean;
begin
  FillChar(looks, SizeOf(looks), 0);
  i := 0;
  repeat
    try
      for early := False to True do
      begin
        BuildForm(early);
        what := Happens(i);
        if what = '' then Break;
        for k := 0 to High(EditorKinds) do
        begin
          { numbers, passwords and times: in the editors for text and dates }
          if EditorKinds[k] in [gekNumeric, gekPassword, gekTime] then Continue;
          { the second edit finds an editor that has been used }
          for t := 1 to 2 do
          begin
            AssertTrue(Format('%s, column %d: an edit opens', [what, k]), FGrid.BeginEdit(k, t));
            if t = 1 then FGrid.EndEdit(False);
          end;
          looks[early, k] := LookAt(FGrid.InplaceEditor);
          FGrid.EndEdit(False);
        end;
        FGrid.BeginFilterEdit(1);
        looks[early, FilterCol] := LookAt(FGrid.FilterEd);
        FGrid.EndFilterEdit(False);
      end;
      for k := 0 to FilterCol do
        if looks[False, k] <> nil then
          AssertSameEditor(Format('%s, column %d', [what, k]), looks[True, k], looks[False, k]);
    finally
      for k := 0 to FilterCol do
      begin
        FreeAndNil(looks[False, k]);
        FreeAndNil(looks[True, k]);
      end;
    end;
    Inc(i);
  until what = '';
  AssertEquals('all of it was tried', 18, i);
end;

{ Above the scroll bars, which a memo hangs over at the bottom of the grid; under a control the
  application put on the grid, and before it for the Tab key. Mutations: AdoptEditor without
  SetControlIndex, without TabOrder. }
procedure TGridEditorBirthTest.TestALateEditorStandsWhereTheEarlyOneStood;
var
  b: TTyButton;
  k, i, place: Integer;
  ed: TWinControl;
  tabs: TFPList;
begin
  for k := 0 to FilterCol - 1 do
  begin
    BuildForm(False);
    b := TTyButton.Create(FForm);
    b.Parent := FGrid;
    b.SetBounds(400, 200, 80, 25);
    AssertTrue(FGrid.BeginEdit(k, 1));
    ed := FGrid.InplaceEditor;
    place := FGrid.GetControlIndex(ed);
    AssertTrue(Format('column %d: under the button', [k]), place < FGrid.GetControlIndex(b));
    for i := 0 to FGrid.ControlCount - 1 do
      if FGrid.Controls[i] is TTyScrollBar then
        AssertTrue(Format('column %d: above the scroll bars', [k]), place > i);
    tabs := TFPList.Create;
    try
      FGrid.GetTabOrderList(tabs);
      AssertTrue(Format('column %d: both take the Tab key', [k]),
        (tabs.IndexOf(ed) >= 0) and (tabs.IndexOf(b) >= 0));
      AssertTrue(Format('column %d: before the button', [k]), tabs.IndexOf(ed) < tabs.IndexOf(b));
    finally
      tabs.Free;
    end;
  end;
end;

{ A visible control that joins a grid on the screen gets its window there and then, and shows
  for a moment at 0, 0; one the designer may show stays there for good. Mutation: either line
  of AdoptEditor after the Parent. }
procedure TGridEditorBirthTest.TestAnEditorJoinsHiddenAndKeptFromTheDesigner;
var
  i: Integer;
begin
  BuildForm(False);
  FGrid.Joined.Clear;
  FGrid.MakeAllEditors;
  AssertEquals('all of them', 9, FGrid.Joined.Count);
  for i := 0 to FGrid.Joined.Count - 1 do
    AssertTrue(FGrid.Joined[i], AnsiEndsStr(' hidden kept out', FGrid.Joined[i]));
end;

{ The key that opens the edit is in the editor, on a grid that had none. }
procedure TGridEditorBirthTest.TestTheFirstKeyReachesTheNewEditor;
const
  { '' is not tried: a slider takes no text, and in a date or a time the 5 is the start of a
    field, which the picker shows only when the field is complete }
  CGot: array[0..High(EditorKinds)] of string = ('5', '5', '5', '5', '', '5', '5__', '5', 'two',
    '', '');
var
  k: Integer;
  got: string;
begin
  for k := 0 to High(EditorKinds) do
  begin
    if CGot[k] = '' then Continue;
    BuildForm(False);
    FGrid.Row := 1;
    FGrid.Col := k;
    AssertEquals('setup: no editor', '', FGrid.Editors);
    if EditorKinds[k] = gekPickList then
    begin
      { the letter picks the item, and a pick commits at once }
      FGrid.Cells[k, 1] := 'one';
      FGrid.TypeText('t');
      AssertEquals('picked by its letter', 'two', FGrid.Cells[k, 1]);
      Continue;
    end;
    FGrid.TypeText('5');
    AssertTrue(Format('column %d: editing', [k]), FGrid.Editing);
    got := TrimRight(TCtlCrack(TControl(FGrid.InplaceEditor)).Text);
    AssertEquals(Format('column %d', [k]), CGot[k], got);
  end;
  { a character an input method sends }
  BuildForm(False);
  FGrid.Row := 1;
  FGrid.TypeText(#$E4#$B8#$AD);
  AssertTrue('editing', FGrid.Editing);
  AssertEquals('the character', #$E4#$B8#$AD, FGrid.Editor.Text);
end;

{ Editor and PickEditor are public: a host sets them up when the form is created. }
procedure TGridEditorBirthTest.TestReadingAnEditorMakesTheOneTheGridUses;
var
  ed: TTyEdit;
begin
  BuildForm(False);
  FGrid.OnEditChange := @CountEdit;
  ed := FGrid.Editor;
  AssertTrue('there is one', ed <> nil);
  AssertFalse('not open', ed.Visible);
  AssertFalse('without a window', ed.HandleAllocated);
  AssertFalse('nothing is being edited', FGrid.Editing);
  AssertTrue('nor in use', FGrid.InplaceEditor = nil);
  AssertEquals('it alone', 'TTyEdit', FGrid.Editors);
  ed.Hint := 'mine';
  ed.Text := 'left over';
  AssertEquals('no edit, nothing to tell', 0, FEdits);
  FGrid.PickEditor.DropDownCount := 20;
  AssertEquals('and the drop-down', 'TTyComboBox,TTyEdit', FGrid.Editors);
  AssertTrue(FGrid.BeginEdit(0, 1));
  AssertSame('the edit opens that one', TWinControl(ed), FGrid.InplaceEditor);
  AssertEquals('as the host left it', 'mine', ed.Hint);
  AssertEquals('on the cell', 'alpha', ed.Text);
  FGrid.EndEdit(False);
  AssertTrue(FGrid.BeginEdit(8, 1));
  AssertEquals('the drop-down too', 20, (FGrid.InplaceEditor as TTyComboBox).DropDownCount);
  FGrid.EndEdit(False);
  AssertEquals('a subclass''s editor', 'TTySpinEdit', FGrid.SpinEd.ClassName);
  AssertEquals('made by the reading', 'TTyComboBox,TTyEdit,TTySpinEdit', FGrid.Editors);
end;

{ A subclass that clears a handler of its own in its destructor, on a grid never edited. }
procedure TGridEditorBirthTest.TestReadingAnEditorWhileTheGridDies;
var
  g: TBirthGrid;
begin
  g := TBirthGrid.Create(nil);
  g.TouchWhenDying := True;
  g.Free;
  BuildForm(False);
  FGrid.TouchWhenDying := True;
  FForm.HandleNeeded;
  FGrid.HandleNeeded;
  FreeAndNil(FGrid);
  AssertEquals('gone from the panel', 0, FPanel.ControlCount);
end;

{ A grid written as the root of a stream writes the controls it owns along with it. A fresh one
  has no editors to write; one that has been edited has, and a stream written before #717 has
  all of them: both must still load -- the mask editor is a class of the grid's own. }
procedure TGridEditorBirthTest.TestAGridAsTheRootOfAStream;
var
  bin: TMemoryStream;
  txt: TStringStream;
  g: TBirthGrid;

  function Written(AGrid: TBirthGrid): string;
  begin
    bin.Clear;
    bin.WriteComponent(AGrid);
    bin.Position := 0;
    txt.Size := 0;
    ObjectBinaryToText(bin, txt);
    Result := txt.DataString;
    bin.Position := 0;
  end;

begin
  RegisterClasses([TTyEdit, TTySpinEdit, TTyTrackBar, TTyMemo, TTyCalcEdit, TTyComboBox,
    TTyDateTimePicker, TTyScrollBar]);
  bin := TMemoryStream.Create;
  txt := TStringStream.Create('');
  g := TBirthGrid.Create(nil);
  try
    AssertEquals('a fresh grid writes no edit', 0, Pos('TTyEdit', Written(g)));
    AssertEquals('nor a mask edit', 0, Pos('MaskEdit', txt.DataString));
    g.MakeAllEditors;
    AssertTrue('one with editors writes them', Pos('TTyGridMaskEdit', Written(g)) > 0);
    g.Free;
    g := nil;
    g := TBirthGrid.Create(nil);
    bin.ReadComponent(g);
    AssertTrue('read back', Pos('TTyGridMaskEdit', g.Editors) > 0);
    g.Header.Columns.Add;
    g.RowCount := 2;
    g.Cells[0, 1] := 'x';
    g.SetBounds(0, 0, 200, 100);
    AssertTrue('and it edits', g.BeginEdit(0, 1));
    AssertEquals('in an editor of its own', 'x', g.Editor.Text);
  finally
    g.Free;
    txt.Free;
    bin.Free;
  end;
end;

{ ---- #739: the scaling changes while an editor is open ---- }

const
  SCALES: array[0..4] of Integer = (96, 144, 120, 192, 96);

function TGridEditorBirthTest.CellAt(ACol, ARow, APPI: Integer): TRect;
var
  top: Integer;
begin
  { not the grid's answer, which is what may be out of date: the columns are 90 wide, the rows
    30 and the first one 50 }
  top := FGrid.RowsTop + MulDiv(50, APPI, 96) + (ARow - 1) * MulDiv(30, APPI, 96);
  Result := Rect(MulDiv(ACol * 90, APPI, 96), top, 0, top + MulDiv(30, APPI, 96));
  Result.Right := Result.Left + MulDiv(90, APPI, 96);
end;

{ Breaks when the grid goes on working with the columns or the rows of the old scale: they are
  kept in pixels, and the editor was put over where its cell had been. For every kind, with the
  form's font and with one of the grid's own, with windows and without. }
procedure TGridEditorBirthTest.TestAnOpenEditorCoversItsCellAtEveryScaling;
var
  k, s, own, windows: Integer;
  ed: TWinControl;
  want: TRect;
  msg, typed: string;
begin
  for windows := 0 to 1 do
    for own := 0 to 1 do
      for k := 0 to High(EditorKinds) do
      begin
        BuildForm(False);
        FGrid.DefaultRowHeight := 30;
        FGrid.RowHeights[0] := 50;
        if own = 1 then FGrid.Font.Size := 11;
        FGrid.PaintWindow_;
        AssertTrue('setup: editing', FGrid.BeginEdit(k, 3));
        ed := FGrid.InplaceEditor;
        if windows = 1 then ed.HandleNeeded;   { and with it the grid's and the form's }
        if ed is TTyTrackBar then TTyTrackBar(ed).Position := 55
        else if (ed is TTyCustomEdit) or (ed is TTyMemo) then TCtlCrack(TControl(ed)).Text := '7';
        typed := Pending;
        for s := 0 to High(SCALES) do
        begin
          if s > 0 then ScaleForm(SCALES[s - 1], SCALES[s]);
          FGrid.PaintWindow_;
          msg := Format('kind %d, own font %d, windows %d, step %d at %d',
            [Ord(EditorKinds[k]), own, windows, s, SCALES[s]]);
          AssertEquals(msg + ': precondition: scaled', SCALES[s], FGrid.Font.PixelsPerInch);
          want := CellAt(k, 3, SCALES[s]);
          CheckRect(msg + ', the cell', want, FGrid.CellRect(k, 3));
          if EditorKinds[k] = gekMemo then
            want.Bottom := Max(want.Bottom, want.Top + MulDiv(72, SCALES[s], 96));
          CheckRect(msg, want, ed.BoundsRect);
          AssertTrue(msg + ': still editing', FGrid.Editing and (FGrid.InplaceEditor = ed));
          AssertEquals(msg + ': what was typed', typed, Pending);
        end;
      end;
end;

procedure TGridEditorBirthTest.TestAHostEditorCoversItsCellAtEveryScaling;
var
  s: Integer;
begin
  BuildForm(False);
  FGrid.DefaultRowHeight := 30;
  FGrid.RowHeights[0] := 50;
  FGrid.OnCreateEditLink := @GiveLink;
  FGrid.PaintWindow_;
  AssertTrue('editing', FGrid.BeginEdit(1, 3));
  FLink.Edit.Text := 'typed';
  for s := 1 to High(SCALES) do
  begin
    ScaleForm(SCALES[s - 1], SCALES[s]);
    FGrid.PaintWindow_;
    CheckRect(Format('at %d', [SCALES[s]]), CellAt(1, 3, SCALES[s]), FLink.Edit.BoundsRect);
    AssertTrue('still editing', FGrid.Editing);
    AssertEquals('with what was typed', 'typed', FLink.Edit.Text);
  end;
end;

{ Breaks when a change of the font, of the scale or not, drops the rows' heights: the host is
  asked for each of them again (OnGetRowHeight), and a form that is scaled passes through more
  than one scale. }
procedure TGridEditorBirthTest.TestTheHostIsNotAskedForTheHeightsAgain;
var
  before: TRect;
begin
  BuildForm(False);
  FGrid.RowCount := 500;
  FGrid.OnGetRowHeight := @HeightOf;
  before := FGrid.CellRect(0, 4);
  AssertTrue('setup: the host is asked', FEdits > 0);
  FEdits := 0;
  FGrid.Font.Color := clRed;
  FGrid.Font.Size := 13;
  FGrid.Font.Style := [fsBold];
  FForm.Font.Color := clBlue;
  CheckRect('the font alone', before, FGrid.CellRect(0, 4));
  AssertEquals('nobody is asked again', 0, FEdits);
  FGrid.Font.PixelsPerInch := 192;
  AssertEquals('another scale: twice as high', 2 * (before.Bottom - before.Top),
    FGrid.CellRect(0, 4).Bottom - FGrid.CellRect(0, 4).Top);
  AssertEquals('as far down', 2 * (before.Top - FGrid.CellRect(0, 0).Top div 2),
    FGrid.CellRect(0, 4).Top - FGrid.CellRect(0, 0).Top);
  AssertEquals('nor then', 0, FEdits);
  FGrid.RowCount := 501;
  AssertTrue('setup: for other rows it is', (FGrid.CellRect(0, 4).Top > 0) and (FEdits > 0));
end;

{ An editor whose cell is scrolled away waits outside the grid (EditorTargetRect), and has to be
  as large as its cell when that is back. }
procedure TGridEditorBirthTest.TestAnEditorOutOfViewWhileTheScalingChanges;
var
  ed: TWinControl;
begin
  BuildForm(False);
  FGrid.DefaultRowHeight := 30;
  FGrid.RowHeights[0] := 50;
  FGrid.RowCount := 100;
  FGrid.PaintWindow_;
  AssertTrue('editing', FGrid.BeginEdit(1, 1));
  ed := FGrid.InplaceEditor;
  FGrid.TopRow := 50;
  AssertTrue('setup: out of view', ed.BoundsRect.Bottom <= 0);
  ScaleForm(96, 144);
  FGrid.PaintWindow_;
  AssertTrue('still out of view', ed.BoundsRect.Bottom <= 0);
  AssertTrue('and open', FGrid.Editing);
  FGrid.TopRow := 0;
  CheckRect('back on its cell', CellAt(1, 1, 144), ed.BoundsRect);
end;

initialization
  RegisterTest(TGridHooksTest);
  RegisterTest(TGridHeaderHooksTest);
  RegisterTest(TGridEditorBirthTest);
end.
