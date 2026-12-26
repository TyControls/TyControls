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
  tyControls.Grid.Layout, tyControls.Grid;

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

  { A grid whose first row and column, bars and places can be read. }
  TScaleGrid = class(TTyStringGrid)
  public
    { what of the first row / column is scrolled away, and how large that is, px }
    procedure RowPart(out APart, AWhole: Integer);
    procedure ColPart(out APart, AWhole: Integer);
    procedure ScrollTo(AX, AY: Integer);
    function  OffsetX: Integer;
    function  OffsetY: Integer;
    function  MostX: Integer;
    function  MostY: Integer;
    procedure PaintNow;
    procedure BeginLoad;
    procedure EndLoad;
    function  BodyWidth: Integer;
    function  BodyHeight: Integer;
    function  FrozenH: Integer;
    { the first row and column that show whole, from the end }
    function  LastWholeRow: Integer;
    function  LastWholeCol: Integer;
    function  IsWhole(ACol, ARow: Integer): Boolean;
    { what is free between the cell and the end of the body, px }
    procedure SpaceAfter(ACol, ARow: Integer; out AAcross, ADown: Integer);
  end;

  { A grid that changes its font while it is made: before it has its bars, or its header. }
  TRestlessGrid = class(TTyStringGrid)
  protected
    function ColumnClass: TTyGridColumnClass; override;
  end;

  TScaleHeights = (shAlike, shStored, shAsked);

  { #756: a scrolled grid shows the same first row and column after a change of the scale. }
  TGridScrollScaleTest = class(TTestCase)
  private
    FForm: TForm;
    FPanel: TTyPanel;
    FGrid: TScaleGrid;
    FMoves: Integer;
    FAsked: Integer;
    procedure CountMove(Sender: TObject);
    procedure HeightOf(Sender: TObject; ARow: Integer; var AHeight: Integer);
    { a grid of 400 rows and 30 columns of different widths on a panel on a form }
    procedure Build(AHeights: TScaleHeights; ARtl, AFrozen: Boolean);
    procedure Drop;
    procedure ScaleForm(AFrom, ATo: Integer);
    { the bars agree with the grid }
    procedure CheckBars(const AMsg: string);
    { ARow and ACol are the first, and the same part of them is scrolled away as when it was
      ARowPart of ARowWhole, to a pixel }
    procedure CheckFirst(const AMsg: string; ARow, ACol, ARowPart, ARowWhole, AColPart,
      AColWhole, ASlack: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheFirstRowAndColumnStay;
    procedure TestTheyStayWhenItIsPaintedInBetween;
    procedure TestThePixelsAtTheEdgesOfARowAndAColumn;
    procedure TestTheEndStaysTheEndInAGridThatFollowsItsParent;
    procedure TestAGridThatKeepsItsSizeGetsItsBarsRight;
    procedure TestScalingALoadingAndAHiddenGrid;
    procedure TestTopLeftChangedOnlyWhenItDid;
    procedure TestTheEventWaitsAndTheGridMayGo;
    procedure TestTheEditorStaysOnItsCell;
    procedure TestTheEditedCellStaysInViewWhereLessFits;
    procedure TestEveryRowThatWasInViewIsWhole;
    procedure TestTheEditedCellMovesNothingInAGridThatGrows;
    procedure TestTheEditedCellAtTheEdgeCountsAsWhole;
    procedure TestAnEditedCellThatWasNotInViewIsLeft;
    procedure TestAColumnMovedInBetweenIsNotFollowed;
    procedure TestAScrollInBetweenCounts;
    procedure TestAPaintedClampCounts;
    procedure TestContentThatChangedInBetweenCounts;
    procedure TestColumnsThatFillTheGrid;
    procedure TestAFontChangedWhileTheGridIsMade;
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

{ ---- #756: the scroll position and the scale ---- }

const
  { there and back, over scales at which a row or a column is no whole number of pixels }
  CHAIN: array[0..6] of Integer = (96, 144, 120, 168, 192, 120, 96);

procedure TScaleGrid.RowPart(out APart, AWhole: Integer);
var
  r: TRect;
begin
  r := CellRect(FirstVisibleCol, DisplayToData(TopRow));
  APart := FrozenHeightPx - r.Top;
  AWhole := r.Bottom - r.Top;
end;

procedure TScaleGrid.ColPart(out APart, AWhole: Integer);
var
  r: TRect;
begin
  r := ToReadingRect(CellRect(LeftCol, DisplayToData(TopRow)));
  APart := FrozenWidthPx - r.Left;
  AWhole := r.Right - r.Left;
end;

procedure TScaleGrid.ScrollTo(AX, AY: Integer);
begin
  ScrollX := AX;
  ScrollY := AY;
end;

function TScaleGrid.OffsetX: Integer;
begin Result := ScrollX; end;
function TScaleGrid.OffsetY: Integer;
begin Result := ScrollY; end;
function TScaleGrid.MostX: Integer;
begin Result := MaxScrollX; end;
function TScaleGrid.MostY: Integer;
begin Result := MaxScrollY; end;
function TScaleGrid.BodyWidth: Integer;
begin Result := ViewportW - FrozenWidthPx; end;
function TScaleGrid.BodyHeight: Integer;
begin Result := ViewportH - FrozenHeightPx; end;

function TScaleGrid.FrozenH: Integer;
begin Result := FrozenHeightPx; end;

function TScaleGrid.IsWhole(ACol, ARow: Integer): Boolean;
begin
  Result := not IsRectEmpty(CellRect(ACol, ARow))
    and EqualRect(CellRect(ACol, ARow), CellVisibleRect(ACol, ARow));
end;

function TScaleGrid.LastWholeRow: Integer;
begin
  Result := TopRow + 1;
  while IsWhole(LeftCol + 1, Result + 1) do Inc(Result);
end;

function TScaleGrid.LastWholeCol: Integer;
begin
  Result := LeftCol + 1;
  while IsWhole(Result + 1, TopRow + 1) do Inc(Result);
end;

procedure TScaleGrid.SpaceAfter(ACol, ARow: Integer; out AAcross, ADown: Integer);
var
  body: TRect;
begin
  body := TyGridPaneRect(GridMetrics, gpBody);
  ADown := body.Bottom - CellRect(ACol, ARow).Bottom;
  AAcross := ToReadingRect(body).Right - ToReadingRect(CellRect(ACol, ARow)).Right;
end;

function TRestlessGrid.ColumnClass: TTyGridColumnClass;
begin
  Font.PixelsPerInch := 144;
  Result := inherited ColumnClass;
end;

procedure TScaleGrid.PaintNow;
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

procedure TScaleGrid.BeginLoad;
begin
  Loading;
end;

procedure TScaleGrid.EndLoad;
begin
  Loaded;
end;

procedure TGridScrollScaleTest.SetUp;
begin
  FMoves := 0;
  FAsked := 0;
end;

procedure TGridScrollScaleTest.TearDown;
begin
  Drop;
end;

procedure TGridScrollScaleTest.Drop;
begin
  FreeAndNil(FForm);
  FGrid := nil;
  FPanel := nil;
end;

procedure TGridScrollScaleTest.CountMove(Sender: TObject);
begin
  Inc(FMoves);
end;

procedure TGridScrollScaleTest.HeightOf(Sender: TObject; ARow: Integer; var AHeight: Integer);
begin
  if ARow = 17 then Inc(FAsked);     { one of those out of view: a fixed row is asked often }
  AHeight := 21 + 9 * (ARow mod 4);
end;

procedure TGridScrollScaleTest.Build(AHeights: TScaleHeights; ARtl, AFrozen: Boolean);
var
  i: Integer;
begin
  Drop;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 900, 700);
  FForm.Font.PixelsPerInch := 96;
  FPanel := TTyPanel.Create(FForm);
  FPanel.Parent := FForm;
  FPanel.SetBounds(10, 10, 800, 600);
  FGrid := TScaleGrid.Create(FForm);
  FGrid.Parent := FPanel;
  FGrid.SetBounds(10, 10, 640, 420);
  FGrid.DefaultRowHeight := 23;
  for i := 0 to 29 do
    TTyColumn(FGrid.Header.Columns.Add).Width := 61 + 17 * (i mod 5);
  FGrid.RowCount := 400;
  case AHeights of
    shStored: for i := 0 to 399 do if i mod 7 = 3 then FGrid.RowHeights[i] := 47;
    shAsked:  FGrid.OnGetRowHeight := @HeightOf;
  end;
  if ARtl then FGrid.BiDiMode := bdRightToLeft;
  if AFrozen then
  begin
    FGrid.FixedCols := 2;
    FGrid.FixedColsRight := 1;
    FGrid.FixedRows := 2;
    FGrid.FixedRowsBottom := 1;
    FGrid.ShowIndicator := True;
  end;
end;

procedure TGridScrollScaleTest.ScaleForm(AFrom, ATo: Integer);
begin
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, FForm.Width,
    MulDiv(FForm.Width, ATo, AFrom));
end;

procedure TGridScrollScaleTest.CheckBars(const AMsg: string);
begin
  AssertTrue(AMsg + ': no further than the end', (FGrid.OffsetX <= FGrid.MostX)
    and (FGrid.OffsetY <= FGrid.MostY));
  AssertEquals(AMsg + ': a vertical bar', FGrid.MostY > 0, FGrid.VScrollBar.Visible);
  AssertEquals(AMsg + ': a horizontal bar', FGrid.MostX > 0, FGrid.HScrollBar.Visible);
  if FGrid.MostY > 0 then
  begin
    AssertEquals(AMsg + ': its end', FGrid.MostY, FGrid.VScrollBar.Max);
    AssertEquals(AMsg + ': its page', FGrid.BodyHeight, FGrid.VScrollBar.PageSize);
    AssertEquals(AMsg + ': its place', FGrid.OffsetY, FGrid.VScrollBar.Position);
  end;
  if FGrid.MostX > 0 then
  begin
    AssertEquals(AMsg + ': the horizontal end', FGrid.MostX, FGrid.HScrollBar.Max);
    AssertEquals(AMsg + ': the horizontal page', FGrid.BodyWidth, FGrid.HScrollBar.PageSize);
    AssertEquals(AMsg + ': the horizontal place', FGrid.OffsetX, FGrid.HScrollBar.Position);
  end;
end;

procedure TGridScrollScaleTest.CheckFirst(const AMsg: string; ARow, ACol, ARowPart, ARowWhole,
  AColPart, AColWhole, ASlack: Integer);
var
  part, whole: Integer;
begin
  AssertEquals(AMsg + ': the first row', ARow, FGrid.TopRow);
  AssertEquals(AMsg + ': the first column', ACol, FGrid.LeftCol);
  FGrid.RowPart(part, whole);
  AssertTrue(Format('%s: %d of %d px of the row are gone, %d of %d were', [AMsg, part, whole,
    ARowPart, ARowWhole]), Abs(part * ARowWhole - ARowPart * whole) <= ASlack * ARowWhole);
  FGrid.ColPart(part, whole);
  AssertTrue(Format('%s: %d of %d px of the column are gone, %d of %d were', [AMsg, part, whole,
    AColPart, AColWhole]), Abs(part * AColWhole - AColPart * whole) <= ASlack * AColWhole);
end;

{ Breaks when the offsets are left as they are, or multiplied by the scale (a row is a whole
  number of pixels at every scale, so 200 rows on that is another row), or read by the new
  scale's rows. Uniform, stored and asked heights; both reading directions; with and without
  frozen columns and rows; the form's font and one of the grid's own; windows and none. }
procedure TGridScrollScaleTest.TestTheFirstRowAndColumnStay;
var
  h: TScaleHeights;
  v, s, row, col, rp, rw, cp, cw, x, y: Integer;
  msg: string;
begin
  for h := Low(TScaleHeights) to High(TScaleHeights) do
    for v := 0 to 15 do
    begin
      Build(h, v and 1 <> 0, v and 2 <> 0);
      if v and 4 <> 0 then FGrid.Font.Size := 11;
      if v and 8 <> 0 then FGrid.HandleNeeded;
      FGrid.ScrollTo(1003, 6011);
      x := FGrid.OffsetX;
      y := FGrid.OffsetY;
      AssertTrue('setup: scrolled', (x = 1003) and (y = 6011));
      row := FGrid.TopRow;
      col := FGrid.LeftCol;
      FGrid.RowPart(rp, rw);
      FGrid.ColPart(cp, cw);
      FAsked := 0;
      for s := 1 to High(CHAIN) do
      begin
        ScaleForm(CHAIN[s - 1], CHAIN[s]);
        msg := Format('heights %d, case %d, step %d at %d', [Ord(h), v, s, CHAIN[s]]);
        AssertEquals(msg + ': precondition: scaled', CHAIN[s], FGrid.Font.PixelsPerInch);
        CheckFirst(msg, row, col, rp, rw, cp, cw, 1);
        CheckBars(msg);
      end;
      AssertEquals(msg + ': back where it was, down', y, FGrid.OffsetY);
      AssertEquals(msg + ': and across', x, FGrid.OffsetX);
      AssertEquals(msg + ': the heights were not asked for again', 0, FAsked);
    end;
end;

{ What is on the screen is what stays: from one paint to the next no more than a pixel is lost,
  and never a row or a column. }
procedure TGridScrollScaleTest.TestTheyStayWhenItIsPaintedInBetween;
var
  h: TScaleHeights;
  i, s, row, col, rp, rw, cp, cw: Integer;
  msg: string;
begin
  for h := Low(TScaleHeights) to High(TScaleHeights) do
    for i := 0 to 23 do
    begin
      Build(h, Odd(i), False);
      { every part of a row and of a column, the last pixel too }
      FGrid.ScrollTo(900 + 3 * i, 5000 + i);
      FGrid.PaintNow;
      row := FGrid.TopRow;
      col := FGrid.LeftCol;
      for s := 1 to High(CHAIN) do
      begin
        FGrid.RowPart(rp, rw);
        FGrid.ColPart(cp, cw);
        ScaleForm(CHAIN[s - 1], CHAIN[s]);
        FGrid.PaintNow;
        msg := Format('heights %d, offset %d, step %d at %d', [Ord(h), i, s, CHAIN[s]]);
        CheckFirst(msg, row, col, rp, rw, cp, cw, 1);
        CheckBars(msg);
      end;
    end;
end;

{ Rounded the wrong way, the last pixel of a row is the first of the next at half the scale; and
  a column before the first one, rounded up, reaches a pixel into it and would be the first
  itself -- also when there are hidden columns between the two. }
procedure TGridScrollScaleTest.TestThePixelsAtTheEdgesOfARowAndAColumn;
var
  i, hidden, part, whole: Integer;
  r: TRect;
begin
  Build(shAlike, False, False);
  ScaleForm(96, 192);
  for i := 3 to 9 do
  begin
    FGrid.TopRow := 100 + i;
    FGrid.LeftCol := i;
    r := FGrid.CellRect(i, 100 + i);
    FGrid.ScrollTo(FGrid.OffsetX + r.Right - r.Left - 1, FGrid.OffsetY + r.Bottom - r.Top - 1);
    FGrid.PaintNow;
    FGrid.RowPart(part, whole);
    AssertTrue('setup: one pixel of the row is left', (FGrid.TopRow = 100 + i)
      and (part = whole - 1));
    FGrid.ColPart(part, whole);
    AssertTrue('setup: and of the column', (FGrid.LeftCol = i) and (part = whole - 1));
    ScaleForm(192, 96);
    AssertEquals('the row at half the scale', 100 + i, FGrid.TopRow);
    AssertEquals('the column at half the scale', i, FGrid.LeftCol);
    ScaleForm(96, 192);
  end;
  for hidden := 0 to 3 do
  begin
    Build(shAlike, Odd(hidden), False);
    for i := 0 to 29 do
      if (hidden >= 2) and (i mod 3 = 1) then
        FGrid.Header.Columns.Items[i].Options := FGrid.Header.Columns.Items[i].Options
          - [coVisible];
    for i := 1 to 20 do
      if coVisible in FGrid.Header.Columns.Items[i].Options then
      begin
        FGrid.LeftCol := i;
        FGrid.PaintNow;
        AssertEquals('setup: the first column', i, FGrid.LeftCol);
        ScaleForm(96, 144);
        AssertEquals(Format('case %d: the first column at 144', [hidden]), i, FGrid.LeftCol);
        ScaleForm(144, 120);
        AssertEquals(Format('case %d: the first column at 120', [hidden]), i, FGrid.LeftCol);
        ScaleForm(120, 96);
        AssertEquals(Format('case %d: and back', [hidden]), i, FGrid.LeftCol);
      end;
  end;
end;

{ While a form is scaled the grid passes through states that are not to be seen: the font at the
  new scale in the old size, the parent's old font again in the new size, and, held at all four
  sides, a size its parent will not leave it. In one of them the end of the grid is nearer.
  Breaks when the position is cut off there. }
procedure TGridScrollScaleTest.TestTheEndStaysTheEndInAGridThatFollowsItsParent;
var
  anchored, up, row, col, i: Integer;
  small, large: TRect;
  msg: string;

  { the parent gives the grid its place: without windows LCL does not align }
  procedure Settle(APPI: Integer);
  begin
    if APPI = 96 then FGrid.BoundsRect := small else FGrid.BoundsRect := large;
  end;

  procedure Check(const AWhen: string);
  begin
    AssertEquals(msg + AWhen + ': the first row', row, FGrid.TopRow);
    AssertEquals(msg + AWhen + ': the first column', col, FGrid.LeftCol);
    CheckBars(msg + AWhen);
  end;

begin
  for anchored := 0 to 1 do
    for up := 0 to 1 do
    begin
      Build(shAlike, False, False);
      { a row at the end, whole at every scale }
      FGrid.Height := FGrid.FrozenH + 23 * 15 + FGrid.HScrollBar.Height;
      small := FGrid.BoundsRect;
      large := Rect(small.Left * 2, small.Top * 2, small.Right * 2, small.Bottom * 2);
      if anchored = 1 then
      begin
        FPanel.Anchors := [akLeft, akTop, akRight, akBottom];
        FGrid.Anchors := [akLeft, akTop, akRight, akBottom];
      end;
      if up = 0 then
      begin
        ScaleForm(96, 192);
        Settle(192);
      end;
      FGrid.ScrollTo(MaxInt div 2, MaxInt div 2);
      AssertEquals('setup: at the end', FGrid.MostY, FGrid.OffsetY);
      row := FGrid.TopRow;
      col := FGrid.LeftCol;
      msg := Format('anchored %d, up %d', [anchored, up]);
      FMoves := 0;
      FGrid.OnTopLeftChanged := @CountMove;
      for i := 0 to 1 do
      begin
        if up = 1 then ScaleForm(96, 192) else ScaleForm(192, 96);
        if up = 1 then Settle(192) else Settle(96);
        Check(' there');
        if up = 1 then ScaleForm(192, 96) else ScaleForm(96, 192);
        if up = 1 then Settle(96) else Settle(192);
        Check(' back');
        FGrid.PaintNow;
      end;
      Application.ProcessMessages;
      AssertEquals(msg + ': and no word of what was in between', 0, FMoves);
    end;
end;

{ Nothing resizes the grid here, which is what used to give the bars their range. }
procedure TGridScrollScaleTest.TestAGridThatKeepsItsSizeGetsItsBarsRight;
var
  i, row, col, most: Integer;
  r: TRect;
begin
  Build(shStored, False, True);
  FGrid.ScrollTo(700, 4000);
  row := FGrid.TopRow;
  col := FGrid.LeftCol;
  r := FGrid.BoundsRect;
  most := FGrid.MostY;
  for i := 0 to 1 do
  begin
    if i = 0 then FGrid.Font.PixelsPerInch := 144
    else FGrid.AutoAdjustLayout(lapAutoAdjustWithoutHorizontalScrolling, 144, 192, 100, 100);
    if i = 1 then FGrid.BoundsRect := r;
    AssertEquals('the first row', row, FGrid.TopRow);
    AssertEquals('the first column', col, FGrid.LeftCol);
    AssertTrue('there is more to scroll', FGrid.VScrollBar.Max > most);
    most := FGrid.VScrollBar.Max;
    CheckBars(Format('pass %d', [i]));
  end;
  { smaller again: at the end there are fewer rows to the end, and the bars say so }
  FGrid.ScrollTo(MaxInt div 2, MaxInt div 2);
  FGrid.Font.PixelsPerInch := 96;
  AssertEquals('the end is the end', FGrid.MostY, FGrid.OffsetY);
  CheckBars('at the end');
  FGrid.Font.PixelsPerInch := 192;
  CheckBars('and twice as large');
end;

procedure TGridScrollScaleTest.TestScalingALoadingAndAHiddenGrid;
var
  i, row, col: Integer;
  msg: string;
begin
  for i := 0 to 3 do
  begin
    Build(shAlike, False, False);
    msg := Format('case %d', [i]);
    case i of
      0: FGrid.BeginLoad;
      1: FGrid.Visible := False;
      2: FPanel.Visible := False;
      3: FGrid.Height := 10;              { folded away: not even the header fits }
    end;
    FGrid.ScrollTo(1003, 6011);
    row := FGrid.TopRow;
    col := FGrid.LeftCol;
    if i = 3 then row := 6011 div 23;
    AssertTrue('setup: scrolled', (row > 200) and (col > 5) and (FGrid.OffsetY = 6011));
    if i = 0 then
    begin
      FGrid.Font.PixelsPerInch := 144;
      FGrid.EndLoad;
    end
    else
      ScaleForm(96, 144);
    if i = 3 then FGrid.Height := 600;
    AssertEquals(msg + ': the first row', row, FGrid.TopRow);
    AssertEquals(msg + ': the first column', col, FGrid.LeftCol);
    CheckBars(msg);
    if i = 0 then FGrid.Font.PixelsPerInch := 96 else ScaleForm(144, 96);
    AssertEquals(msg + ': back', 6011, FGrid.OffsetY);
    AssertEquals(msg + ': back across', 1003, FGrid.OffsetX);
    CheckBars(msg + ', back');
  end;
end;

procedure TGridScrollScaleTest.TestTopLeftChangedOnlyWhenItDid;
var
  s, row: Integer;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(1003, 6011);
  FGrid.OnTopLeftChanged := @CountMove;
  for s := 1 to High(CHAIN) do
  begin
    ScaleForm(CHAIN[s - 1], CHAIN[s]);
    Application.ProcessMessages;
    AssertEquals(Format('step %d', [s]), 0, FMoves);
  end;
  { in a grid that keeps its size more rows fit at the end of a smaller scale }
  FGrid.Font.PixelsPerInch := 192;
  FGrid.ScrollTo(0, MaxInt div 2);
  Application.ProcessMessages;
  FMoves := 0;
  row := FGrid.TopRow;
  FGrid.Font.PixelsPerInch := 96;
  AssertTrue('setup: another first row', FGrid.TopRow < row);
  Application.ProcessMessages;
  AssertEquals('it is told', 1, FMoves);
  Application.ProcessMessages;
  AssertEquals('once', 1, FMoves);
end;

{ The event waits for the messages: what the scaling passes through is not told, and a grid may
  go before that. }
procedure TGridScrollScaleTest.TestTheEventWaitsAndTheGridMayGo;
begin
  Build(shAlike, False, False);
  FGrid.Font.PixelsPerInch := 192;
  FGrid.ScrollTo(0, MaxInt div 2);
  FGrid.OnTopLeftChanged := @CountMove;
  FGrid.Font.PixelsPerInch := 96;
  FGrid.Font.PixelsPerInch := 192;
  Application.ProcessMessages;
  AssertEquals('there and back: nothing changed', 0, FMoves);
  FGrid.Font.PixelsPerInch := 96;
  Drop;
  Application.ProcessMessages;
  AssertEquals('gone', 0, FMoves);
end;

{ The issue's case: a cell near the bottom right in editing. }
procedure TGridScrollScaleTest.TestTheEditorStaysOnItsCell;
var
  col, row, s: Integer;
  r, box: TRect;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(1003, 6011);
  col := FGrid.LeftCol + 4;
  row := FGrid.TopRow + 12;
  AssertTrue('setup: editing', FGrid.BeginEdit(col, row));
  AssertEquals('setup: no scroll for it', 6011, FGrid.OffsetY);
  FGrid.Editor.Text := 'typed';
  for s := 1 to High(CHAIN) do
  begin
    ScaleForm(CHAIN[s - 1], CHAIN[s]);
    r := FGrid.CellVisibleRect(col, row);
    box := FGrid.InplaceEditor.BoundsRect;
    AssertTrue(Format('at %d: on its cell', [CHAIN[s]]), EqualRect(r, box));
    AssertTrue(Format('at %d: in view', [CHAIN[s]]), (box.Left >= 0) and (box.Top >= 0)
      and (box.Right <= FGrid.ClientWidth) and (box.Bottom <= FGrid.ClientHeight)
      and (box.Bottom - box.Top >= MulDiv(20, CHAIN[s], 96)));
    AssertTrue('still editing', FGrid.Editing);
    AssertEquals('what was typed', 'typed', FGrid.Editor.Text);
  end;
end;

{ A window that keeps its size -- a maximized one -- on a denser screen: fewer rows and columns
  fit, and the first ones stay where they are only as far as the cell being edited can stay in
  view with them. Just so far, both ways, and told once. Breaks when the editor is left outside,
  or the grid goes further than it has to. }
procedure TGridScrollScaleTest.TestTheEditedCellStaysInViewWhereLessFits;
var
  h: TScaleHeights;
  v, col, row, x, y, across, down, i: Integer;
  msg: string;
begin
  for h := Low(TScaleHeights) to High(TScaleHeights) do
    for v := 0 to 7 do
    begin
      Build(h, v and 1 <> 0, v and 2 <> 0);
      FGrid.Width := 900;             { room for the widest column beside the frozen ones }
      { from the start too, where nothing is scrolled yet }
      if v and 4 = 0 then FGrid.ScrollTo(1003, 6011);
      x := FGrid.OffsetX;
      y := FGrid.OffsetY;
      col := FGrid.LastWholeCol;
      row := FGrid.LastWholeRow;
      msg := Format('heights %d, case %d', [Ord(h), v]);
      AssertTrue(msg + ': setup: editing', FGrid.BeginEdit(col, row));
      AssertTrue(msg + ': setup: no scroll for it', (x = FGrid.OffsetX) and (y = FGrid.OffsetY));
      FGrid.Editor.Text := 'typed';
      FMoves := 0;
      FGrid.OnTopLeftChanged := @CountMove;
      for i := 0 to 1 do
      begin
        FGrid.Font.PixelsPerInch := 120;
        FGrid.Font.PixelsPerInch := 144;
        AssertTrue(msg + ': all of the cell is in view', FGrid.IsWhole(col, row));
        AssertTrue(msg + ': the editor is on it', EqualRect(FGrid.InplaceEditor.BoundsRect,
          FGrid.CellVisibleRect(col, row)));
        AssertTrue(msg + ': still editing', FGrid.Editing and (FGrid.Editor.Text = 'typed'));
        FGrid.SpaceAfter(col, row, across, down);
        AssertEquals(msg + ': no further down than that', 0, down);
        AssertEquals(msg + ': nor across', 0, across);
        CheckBars(msg);
        { nobody has seen it: back at the old scale it is where it was }
        if i = 0 then
        begin
          FGrid.Font.PixelsPerInch := 96;
          AssertEquals(msg + ': back, down', y, FGrid.OffsetY);
          AssertEquals(msg + ': back, across', x, FGrid.OffsetX);
        end;
      end;
      AssertEquals(msg + ': nothing told yet', 0, FMoves);
      Application.ProcessMessages;
      AssertEquals(msg + ': told once', 1, FMoves);
      { without the edit the first row and column have the say }
      FGrid.EndEdit(False);
      FGrid.PaintNow;
      col := FGrid.LeftCol;
      row := FGrid.TopRow;
      FGrid.Font.PixelsPerInch := 192;
      AssertEquals(msg + ': no editor: the first row', row, FGrid.TopRow);
      AssertEquals(msg + ': and column', col, FGrid.LeftCol);
    end;
end;

{ Every row that was all in view is all in view, also one that the end would only cut; and the
  first row moves for those alone that would not be. }
procedure TGridScrollScaleTest.TestEveryRowThatWasInViewIsWhole;
var
  row, last, held, moved: Integer;
begin
  held := 0;
  moved := 0;
  Build(shAlike, False, False);
  FGrid.ScrollTo(0, 100 * 23);
  last := FGrid.LastWholeRow;
  for row := 100 to last do
  begin
    Build(shAlike, False, False);
    FGrid.ScrollTo(0, 100 * 23);
    AssertTrue('setup: editing', FGrid.BeginEdit(1, row));
    FGrid.Font.PixelsPerInch := 144;
    AssertTrue(Format('row %d', [row]), FGrid.IsWhole(1, row));
    if (row - 100 + 1) * 35 <= FGrid.BodyHeight then
    begin
      Inc(held);
      AssertEquals(Format('row %d fits: nothing moves', [row]), 100 * 35, FGrid.OffsetY);
    end
    else
    begin
      Inc(moved);
      AssertTrue(Format('row %d does not', [row]), FGrid.OffsetY > 100 * 35);
    end;
  end;
  AssertTrue('setup: some do and some do not', (held > 3) and (moved > 3));
end;

{ The same cell in a grid that is as much larger as the scale: it is in view as it is, and what
  the scaling passes through -- the new scale in the old size, where it is not -- leaves no
  trace. Breaks when the grid scrolls for it there and does not come back. }
procedure TGridScrollScaleTest.TestTheEditedCellMovesNothingInAGridThatGrows;
var
  own, i, row, col: Integer;
begin
  for own := 0 to 1 do
  begin
    Build(shAlike, False, False);
    { all of the last row at every scale }
    FGrid.Height := FGrid.FrozenH + 22 * 15 + FGrid.HScrollBar.Height;
    FGrid.DefaultRowHeight := 22;
    if own = 1 then FGrid.Font.Size := 11;
    FGrid.ScrollTo(976, 100 * 22);
    row := FGrid.TopRow;
    col := FGrid.LeftCol;
    AssertEquals('setup', 100, row);
    AssertTrue('setup: editing', FGrid.BeginEdit(FGrid.LastWholeCol, FGrid.LastWholeRow));
    AssertEquals('setup: in the last row', 114, FGrid.Row);
    FGrid.OnTopLeftChanged := @CountMove;
    FMoves := 0;
    for i := 0 to 1 do
    begin
      ScaleForm(96, 192);
      AssertEquals('the first row', row, FGrid.TopRow);
      AssertEquals('to the pixel', 100 * 44, FGrid.OffsetY);
      AssertEquals('the first column', col, FGrid.LeftCol);
      if i = 1 then FGrid.PaintNow;
      ScaleForm(192, 96);
      AssertEquals('back', 100 * 22, FGrid.OffsetY);
      AssertEquals('and across', 976, FGrid.OffsetX);
    end;
    Application.ProcessMessages;
    AssertEquals('nothing to tell', 0, FMoves);
    { scrolled away, a few rows below the end. Both ways there is a state in which it shows, the
      small rows in the large grid, but that is not where it was }
    FGrid.TopRow := 97;
    FGrid.PaintNow;
    AssertTrue('setup: out of view', IsRectEmpty(FGrid.CellVisibleRect(FGrid.Col, 114)));
    ScaleForm(96, 192);
    AssertEquals('it is not fetched for that', 97 * 44, FGrid.OffsetY);
    FGrid.PaintNow;
    ScaleForm(192, 96);
    AssertEquals('nor on the way back', 97 * 22, FGrid.OffsetY);
  end;
end;

{ What the user had scrolled away stays away, and what only half showed need not show more. Nor
  is the grid pulled back to the cell once somebody has scrolled, or seen it. }
{ LCL scales what is on a control before the control, so the bars are thicker already when the grid
  looks how much of the cell shows. It ends where they began: all of it showed. Rounded, it may
  need a pixel or two more than the grid has grown. }
procedure TGridScrollScaleTest.TestTheEditedCellAtTheEdgeCountsAsWhole;
const
  Scales: array[0..5] of Integer = (96, 144, 120, 168, 192, 96);
var
  rowH, i, col, row, across, down: Integer;
begin
  for rowH := 17 to 28 do
  begin
    Build(shAlike, False, False);
    FGrid.DefaultRowHeight := rowH;
    FGrid.Height := FGrid.FrozenH + rowH * 12 + FGrid.HScrollBar.Height;
    FGrid.ScrollTo(976, 100 * rowH);
    row := FGrid.LastWholeRow;
    col := FGrid.LastWholeCol;
    FGrid.SpaceAfter(col, row, across, down);
    FGrid.ScrollTo(976 - across, 100 * rowH - down);
    FGrid.SpaceAfter(col, row, across, down);
    AssertEquals('setup: at the end, across', 0, across);
    AssertEquals('setup: and down', 0, down);
    AssertTrue('setup: editing', FGrid.BeginEdit(col, row));
    AssertTrue('setup: all of it', FGrid.IsWhole(col, row));
    for i := 1 to High(Scales) do
    begin
      ScaleForm(Scales[i - 1], Scales[i]);
      AssertTrue(Format('rows of %d, from %d to %d: all of the cell is in view',
        [rowH, Scales[i - 1], Scales[i]]), FGrid.IsWhole(col, row));
      CheckBars(Format('rows of %d at %d', [rowH, Scales[i]]));
    end;
  end;
end;

procedure TGridScrollScaleTest.TestAnEditedCellThatWasNotInViewIsLeft;
var
  row, col, y: Integer;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(0, 100 * 23);
  AssertTrue('setup: editing', FGrid.BeginEdit(1, 105));
  FGrid.ScrollTo(0, 200 * 23);
  FGrid.Font.PixelsPerInch := 144;
  AssertEquals('out of view: the first row stays', 200, FGrid.TopRow);
  AssertTrue('the edit is open', FGrid.Editing);

  { half of it was in view, and is }
  Build(shAlike, False, False);
  FGrid.ScrollTo(0, 100 * 23);
  AssertTrue('setup: editing', FGrid.BeginEdit(1, 100));
  FGrid.ScrollTo(0, 100 * 23 + 10);
  FGrid.Font.PixelsPerInch := 144;
  AssertEquals('half in view: the first row stays', 100, FGrid.TopRow);
  AssertEquals('as much of it', MulDiv(10, 35, 23), FGrid.OffsetY - 100 * 35);
  { half of the last one was, and none would be }
  FGrid.EndEdit(False);
  FGrid.Font.PixelsPerInch := 96;
  FGrid.ScrollTo(0, 100 * 23);
  row := FGrid.LastWholeRow + 1;
  AssertFalse('setup: the next one shows in part', IsRectEmpty(FGrid.CellVisibleRect(1, row)));
  FGrid.ScrollTo(0, FGrid.OffsetY + 23);
  AssertTrue('setup: editing it', FGrid.BeginEdit(1, row));
  FGrid.ScrollTo(0, FGrid.OffsetY - 23);
  AssertFalse('setup: in part again', FGrid.IsWhole(1, row));
  FGrid.Font.PixelsPerInch := 144;
  AssertTrue('it is in view', FGrid.IsWhole(1, row));

  { scrolled since: the user''s word }
  y := FGrid.OffsetY;
  FGrid.ScrollTo(0, 10 * 35);
  FGrid.Height := FGrid.Height - 1;
  AssertEquals('it is not pulled back', 10 * 35, FGrid.OffsetY);
  { one way alone, too }
  FGrid.ScrollTo(0, y);
  FGrid.Font.PixelsPerInch := 168;
  FGrid.TopRow := 10;
  FGrid.Height := FGrid.Height + 1;
  AssertEquals('down', 10, FGrid.TopRow);
  FGrid.Font.PixelsPerInch := 144;
  FGrid.ScrollTo(0, y);
  FGrid.Font.PixelsPerInch := 168;
  FGrid.LeftCol := 10;
  col := FGrid.OffsetX;
  FGrid.Height := FGrid.Height - 1;
  AssertEquals('across', col, FGrid.OffsetX);
  FGrid.Font.PixelsPerInch := 144;
  { and painted since: a smaller grid hides the cell, as it always did }
  FGrid.ScrollTo(0, y);
  FGrid.Font.PixelsPerInch := 168;
  FGrid.PaintNow;
  y := FGrid.OffsetY;
  FGrid.Height := FGrid.Height div 2;
  AssertEquals('nor for the size alone', y, FGrid.OffsetY);
end;

{ Not painted since the scaling, and the first column is moved to the front: the grid stays where
  it is and does not go along. }
procedure TGridScrollScaleTest.TestAColumnMovedInBetweenIsNotFollowed;
var
  x, col: Integer;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(1003, 0);
  FGrid.Font.PixelsPerInch := 144;
  x := FGrid.OffsetX;
  col := FGrid.LeftCol;
  FGrid.Header.Columns.Items[col].Position := 0;
  AssertEquals('setup: it is in front', 0, Integer(FGrid.Header.Columns.Items[col].Position));
  FGrid.Height := FGrid.Height - 1;
  AssertEquals('the grid stays', x, FGrid.OffsetX);
end;

{ The place is remembered from one scale to the next only as long as nobody goes elsewhere. }
procedure TGridScrollScaleTest.TestAScrollInBetweenCounts;
var
  row, col: Integer;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(1003, 6011);
  ScaleForm(96, 144);
  FGrid.TopRow := 50;
  col := FGrid.LeftCol;
  ScaleForm(144, 96);
  AssertEquals('the row gone to', 50, FGrid.TopRow);
  AssertEquals('the column as it was', col, FGrid.LeftCol);
  AssertEquals('to the pixel', 1003, FGrid.OffsetX);
  ScaleForm(96, 144);
  FGrid.LeftCol := 5;
  row := FGrid.TopRow;
  ScaleForm(144, 96);
  AssertEquals('the column gone to', 5, FGrid.LeftCol);
  AssertEquals('the row as it was', row, FGrid.TopRow);
  { gone to where the scaling left it: that is asking for it too }
  FGrid.Font.PixelsPerInch := 192;
  FGrid.ScrollTo(MaxInt div 2, MaxInt div 2);
  FGrid.Font.PixelsPerInch := 96;
  row := FGrid.TopRow;
  col := FGrid.LeftCol;
  FGrid.ScrollTo(FGrid.OffsetX, FGrid.OffsetY);
  FGrid.Font.PixelsPerInch := 192;
  AssertEquals('the row asked for', row, FGrid.TopRow);
  AssertEquals('the column asked for', col, FGrid.LeftCol);
end;

{ Resized so far that the end cuts the position off, and painted: that is what the user sees. }
procedure TGridScrollScaleTest.TestAPaintedClampCounts;
var
  row, was: Integer;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(0, MaxInt div 2);
  was := FGrid.TopRow;
  ScaleForm(96, 144);
  FGrid.Height := 2 * FGrid.Height;
  row := FGrid.TopRow;
  AssertTrue('setup: the end is nearer', row < was - 5);
  FGrid.PaintNow;
  FGrid.Font.PixelsPerInch := 168;
  AssertEquals('the row that was on top', row, FGrid.TopRow);
end;

{ Never painted: rows and columns that went have taken the position with them. }
procedure TGridScrollScaleTest.TestContentThatChangedInBetweenCounts;
var
  i: Integer;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(1003, 6011);
  ScaleForm(96, 144);
  FGrid.RowCount := 5;
  FGrid.RowCount := 400;
  AssertEquals('setup: at the top', 0, FGrid.TopRow);
  for i := 0 to 29 do FGrid.Header.Columns.Items[i].Width := 5;
  for i := 0 to 29 do FGrid.Header.Columns.Items[i].Width := 80;
  AssertEquals('setup: at the start', 0, FGrid.LeftCol);
  ScaleForm(144, 96);
  AssertEquals('still at the top', 0, FGrid.OffsetY);
  AssertEquals('still at the start', 0, FGrid.OffsetX);
  { a filter that is not taken in yet when the scale changes: there is no such row any more }
  FGrid.Cells[0, 3] := 'x';
  FGrid.ScrollTo(0, 6011);
  FGrid.PaintNow;
  ScaleForm(96, 144);
  FGrid.BeginUpdate;
  try
    FGrid.SetColumnFilter(0, 'x');
    FGrid.Font.PixelsPerInch := 192;
  finally
    FGrid.EndUpdate;
  end;
  AssertEquals('setup: one row', 1, FGrid.DisplayRowCount);
  AssertEquals('at the top', 0, FGrid.OffsetY);
  FGrid.SetColumnFilter(0, '');
  FGrid.Font.PixelsPerInch := 96;
  { rows and columns that are frozen by now do not scroll }
  FGrid.ScrollTo(200, 60);
  FGrid.Font.PixelsPerInch := 144;
  FGrid.FixedRows := 6;
  FGrid.FixedCols := 6;
  AssertTrue('nowhere before the start', (FGrid.OffsetX >= 0) and (FGrid.OffsetY >= 0));
  FGrid.Font.PixelsPerInch := 96;
  AssertTrue('nor at the next scale', (FGrid.OffsetX >= 0) and (FGrid.OffsetY >= 0));
  AssertEquals('the first row that scrolls', 6, FGrid.TopRow);
  CheckBars('and scaled');
end;

{ Breaks when the bars are laid out before there are any. LCL 5 tells the control of the font it
  is born with, too. }
procedure TGridScrollScaleTest.TestAFontChangedWhileTheGridIsMade;
var
  g: TRestlessGrid;
begin
  Build(shAlike, False, False);
  g := TRestlessGrid.Create(FForm);
  AssertEquals('it has the scale', 144, g.Font.PixelsPerInch);
  g.Parent := FPanel;
  g.DefaultRowHeight := 20;
  g.ColCount := 2;
  g.RowCount := 10;
  AssertEquals('and works by it', MulDiv(20, g.Font.PixelsPerInch, 96),
    g.CellRect(0, 1).Bottom - g.CellRect(0, 1).Top);
end;

{ Columns the grid fits to itself get other widths in the places the scaling passes through, and
  the position is not lost over that: columns that fill it, but do not all fit; one that takes
  the rest; and those that spring with its width, which rounds. At the end, where it is cut off
  first. }
procedure TGridScrollScaleTest.TestColumnsThatFillTheGrid;
var
  mode, i, col, x, y: Integer;
  msg, widths: string;

  function AllWidths: string;
  var
    k: Integer;
  begin
    Result := '';
    for k := 0 to 29 do
      Result := Result + IntToStr(FGrid.Header.Columns.Items[k].Width) + ' ';
  end;

begin
  for mode := 0 to 2 do
  begin
    Build(shAlike, False, False);
    msg := Format('mode %d', [mode]);
    case mode of
      0: begin
           FGrid.MinColWidth := 24;
           FGrid.AutoFillColumns := True;
         end;
      1: begin
           FGrid.Header.AutoSizeIndex := 4;
           FGrid.Header.Options := FGrid.Header.Options + [hoAutoResize];
         end;
      2: for i := 0 to 29 do
           FGrid.Header.Columns.Items[i].Options :=
             FGrid.Header.Columns.Items[i].Options + [coAutoSpring];
    end;
    FGrid.ScrollTo(MaxInt div 2, MaxInt div 2);
    x := FGrid.OffsetX;
    y := FGrid.OffsetY;
    AssertTrue(msg + ': setup: they do not all fit', x > 0);
    col := FGrid.LeftCol;
    widths := AllWidths;
    for i := 0 to 1 do
    begin
      ScaleForm(96, 192);
      AssertEquals(msg + ': the first column', col, FGrid.LeftCol);
      AssertEquals(msg + ': as wide as before', widths, AllWidths);
      CheckBars(msg + ', twice');
      ScaleForm(192, 96);
      AssertEquals(msg + ': back', x, FGrid.OffsetX);
      AssertEquals(msg + ': back, down', y, FGrid.OffsetY);
      AssertEquals(msg + ': as wide as at first', widths, AllWidths);
      CheckBars(msg + ', back');
    end;
  end;
  { the size is rounded one way and what the columns share the other: one of them gives a pixel }
  Build(shAlike, False, False);
  for i := 0 to 29 do
    FGrid.Header.Columns.Items[i].Options :=
      FGrid.Header.Columns.Items[i].Options + [coAutoSpring];
  ScaleForm(96, 192);
  FGrid.Width := 1281;
  FGrid.ScrollTo(MaxInt div 2, 0);
  FGrid.PaintNow;
  widths := AllWidths;
  col := FGrid.LeftCol;
  ScaleForm(192, 96);
  AssertTrue('setup: another width', widths <> AllWidths);
  AssertEquals('the first column all the same', col, FGrid.LeftCol);
end;

initialization
  RegisterTest(TGridHooksTest);
  RegisterTest(TGridHeaderHooksTest);
  RegisterTest(TGridEditorBirthTest);
  RegisterTest(TGridScrollScaleTest);
end.
