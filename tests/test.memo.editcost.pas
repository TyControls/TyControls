unit test.memo.editcost;
{$mode objfpc}{$H+}
{ #680: an edit in TTyMemo works out the lines it changed and no others.

  An edit used to drop what the control knew about every line, twice per key, so the search
  for the widest line went over the whole text again for each character typed. What is kept of
  the other lines is only worth something if it is right, so there are two halves here: counts
  of the lines laid out, estimated and measured per edit, and long random sequences of edits
  after each of which the rows, the widest line and the scroll range have to be those of a memo
  that was given the same text just now. }
interface
uses
  Classes, SysUtils, Types, Controls, StdCtrls, LCLType, LazUTF8, fpcunit, testregistry,
  tyControls.Types, tyControls.ScrollBar, tyControls.Memo;
type
  TMemoEditProbe = class(TTyMemo)
  protected
    function ReadClipboardText: string; override;
    procedure WriteClipboardText(const S: string); override;
  public
    Clip: string;
    { What a paint asks for: the scroll bars, the rows, the widest line. }
    procedure Settle;
    function Rows: TTyVisualRowArray;
    function Room: Integer;
    function Widest: Integer;
    { The widest line found the slow way: every line measured whole. }
    function WidestByMeasuringAll: Integer;
    function MaxTop: Integer;
    function Bar(AKind: TTyScrollBarKind): TTyScrollBar;
    function CaretRow: Integer;
    function CaretX: Integer;
    procedure Select(ALine0, ACol0, ALine1, ACol1: Integer);
    procedure ScrollTo(ARow: Integer);
    function Top: Integer;
    procedure Key(AKey: Word; AShift: TShiftState = []);
    procedure TypeText(const S: string);
    { The diagnostics the control keeps. }
    function RowLinesBuilt: Integer;
    function LineEstimates: Integer;
    function WidestSearches: Integer;
    function WidestMeasured: Integer;
    function PrefixMeasures: Integer;
    function PrefixMeasured: Int64;
    function PrefixAt(const ALine: string; ACol: Integer): Integer;
    { How wide the columns are when they are drawn by themselves. }
    function Drawn(const ALine: string; AFrom, ATo: Integer): Integer;
    function EveryWidth(const ALine: string): TTyIntArray;
    function StatesCaptured: Integer;
    function ChangesKept: Integer;
    procedure Kept(out ALines, AWidths: Integer);
  end;

  { What has been counted since Start. }
  TCosts = record
    Laid, Estimated, Searched, Measured, Prefixes: Integer;
  end;

  TMemoEditCostTest = class(TTestCase)
  private
    FMemo: TMemoEditProbe;
    FFrom: TCosts;
    FChanges: Integer;
    procedure CountChange(Sender: TObject);
    procedure SwapLinesOnce(Sender: TObject);
    procedure Load(AWrap: Boolean; ALines: Integer);
    procedure Start;
    function Spent: TCosts;
    procedure CheckLines(const AWhat: string; ALines: Integer);
    procedure CheckSame(const AStep: string);
    procedure RunRandom(AWrap: Boolean; ASeed: Cardinal; ASteps: Integer; ARestyle: Boolean = False);
    procedure RunUndo(AWrap: Boolean; ASeed: Cardinal; ASteps: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TypingLooksAtTheTypedLine;
    procedure DeletingACharacterLooksAtItsLine;
    procedure EnterLooksAtTheTwoHalves;
    procedure JoiningLinesLooksAtTheJoinedLine;
    procedure DeletingASelectionLooksAtTheLineLeft;
    procedure InsertingLinesLooksAtThem;
    procedure PastingLooksAtTheLinesPasted;
    procedure UndoAndRedoLookAtTheLinesTheyChange;
    procedure UndoLeavesTheViewWhereItIs;
    procedure ATypingRunPutsTheTextTogetherOnce;
    procedure ChangingALineByCodeLooksAtIt;
    procedure ABatchLooksAtTheLinesItChanged;
    procedure ABatchAllOverTheTextIsStillRight;
    procedure ALogInABatchKeepsTheRest;
    procedure AnEditInsideABatchOfTheProgram;
    procedure AChangeMadeInOnChange;
    procedure TypingInTheWidestLineMeasuresIt;
    procedure ShrinkingTheWidestLineMeasuresTheOthersOnce;
    procedure RemovingTheWidestLineEstimatesNone;
    procedure WrappedTypingLaysOutTheTypedLine;
    procedure WrappedEnterAndJoin;
    procedure WrappedTypingKeepsNoOldWraps;
    procedure WrappedTypingInALongLineKeepsItsWidths;
    procedure WrappedLinesWithTheSameText;
    { #804 }
    procedure ALongLineIsWrappedInStepWithItsLength;
    procedure TypingAtTheStartOfALongLine;
    procedure ClicksAndSelectionsInALongLine;
    procedure TheRowsOfLongLinesAreAsWideAsTheyFit;
    procedure LettersThatMoveTogetherAreMeasuredTogether;
    procedure AFontChangeBeforeTheEdit;
    procedure MaxLengthCountsTheTextAsItIs;
    procedure OneOnChangeForEachEdit;
    procedure RandomEdits;
    procedure RandomEditsSecondSeed;
    procedure RandomEditsWrapped;
    procedure RandomEditsWrappedSecondSeed;
    procedure RandomEditsAndStyles;
    procedure RandomEditsAndStylesSecondSeed;
    procedure RandomUndoAndRedo;
    procedure RandomUndoAndRedoWrapped;
  end;

implementation

const
  Lorem = 'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor ';

{ ---- TMemoEditProbe ---- }

function TMemoEditProbe.ReadClipboardText: string;
begin
  Result := Clip;
end;

procedure TMemoEditProbe.WriteClipboardText(const S: string);
begin
  Clip := S;
end;

procedure TMemoEditProbe.Settle;
begin
  UpdateScrollBar;
  EnsureVisualRows(Font.PixelsPerInch);
  if not WordWrap then WidestLineWidth(Font.PixelsPerInch);
end;

function TMemoEditProbe.Rows: TTyVisualRowArray;
begin
  EnsureVisualRows(Font.PixelsPerInch);
  Result := Copy(RowsFor(ContentWidthFor(Font.PixelsPerInch), Font.PixelsPerInch));
end;

function TMemoEditProbe.Room: Integer;
begin
  Result := ContentWidthFor(Font.PixelsPerInch);
end;

function TMemoEditProbe.Widest: Integer;
begin
  Result := WidestLineWidth(Font.PixelsPerInch);
end;

function TMemoEditProbe.WidestByMeasuringAll: Integer;
var
  i, w: Integer;
begin
  Result := 0;
  for i := 0 to Lines.Count - 1 do
  begin
    w := MeasureLineTotalWidth(Lines[i], Font.PixelsPerInch);
    if w > Result then Result := w;
  end;
end;

function TMemoEditProbe.MaxTop: Integer;
begin
  Result := MaxTopLine;
end;

function TMemoEditProbe.Bar(AKind: TTyScrollBarKind): TTyScrollBar;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to ControlCount - 1 do
    if (Controls[i] is TTyScrollBar) and (TTyScrollBar(Controls[i]).Kind = AKind) then
      Exit(TTyScrollBar(Controls[i]));
end;

function TMemoEditProbe.CaretRow: Integer;
begin
  Result := CaretVisualRow(Font.PixelsPerInch);
end;

function TMemoEditProbe.CaretX: Integer;
begin
  Result := CaretDrawX(Font.PixelsPerInch);
end;

procedure TMemoEditProbe.Select(ALine0, ACol0, ALine1, ACol1: Integer);
begin
  SetCaret(ALine1, ACol1);
  SetSelAnchor(ALine0, ACol0);
end;

procedure TMemoEditProbe.ScrollTo(ARow: Integer);
begin
  SetTopLine(ARow);
end;

function TMemoEditProbe.Top: Integer;
begin
  Result := TopRow;
end;

procedure TMemoEditProbe.Key(AKey: Word; AShift: TShiftState);
begin
  InjectKey(AKey, AShift);
end;

procedure TMemoEditProbe.TypeText(const S: string);
var
  i, n: Integer;
begin
  i := 1;
  while i <= Length(S) do
  begin
    n := 1;
    while (i + n <= Length(S)) and (Ord(S[i + n]) and $C0 = $80) do Inc(n);
    InjectChar(Copy(S, i, n));
    Settle;   // painted after every character
    Inc(i, n);
  end;
end;

function TMemoEditProbe.RowLinesBuilt: Integer;
begin
  Result := FRowLinesBuilt;
end;

function TMemoEditProbe.LineEstimates: Integer;
begin
  Result := FLineEstimates;
end;

function TMemoEditProbe.WidestSearches: Integer;
begin
  Result := FWidestSearches;
end;

function TMemoEditProbe.WidestMeasured: Integer;
begin
  Result := FWidestMeasured;
end;

function TMemoEditProbe.PrefixMeasures: Integer;
begin
  Result := FPrefixMeasures;
end;

function TMemoEditProbe.PrefixMeasured: Int64;
begin
  Result := FPrefixMeasured;
end;

function TMemoEditProbe.PrefixAt(const ALine: string; ACol: Integer): Integer;
begin
  Result := PrefixWidthAt(ALine, ACol, Font.PixelsPerInch);
end;

function TMemoEditProbe.EveryWidth(const ALine: string): TTyIntArray;
begin
  Result := MeasureLineWidths(ALine, Font.PixelsPerInch);
end;

function TMemoEditProbe.Drawn(const ALine: string; AFrom, ATo: Integer): Integer;
begin
  Result := MeasureLineTotalWidth(UTF8Copy(ALine, AFrom + 1, ATo - AFrom), Font.PixelsPerInch);
end;

function TMemoEditProbe.StatesCaptured: Integer;
begin
  Result := FStatesCaptured;
end;

function TMemoEditProbe.ChangesKept: Integer;
begin
  Result := FLinesChangesKept;
end;

procedure TMemoEditProbe.Kept(out ALines, AWidths: Integer);
begin
  WrapsKept(ALines, AWidths);
end;

{ ---- counting ---- }

{ No two lines alike, so no width comes out of a cache by its text. }
function TextLine(N: Integer): string;
begin
  Result := Format('%.6d one line of the text, %d', [N, N * 13]);
end;

procedure TMemoEditCostTest.SetUp;
begin
  FMemo := TMemoEditProbe.Create(nil);
  FChanges := 0;
end;

procedure TMemoEditCostTest.TearDown;
begin
  FreeAndNil(FMemo);
end;

procedure TMemoEditCostTest.CountChange(Sender: TObject);
begin
  Inc(FChanges);
end;

procedure TMemoEditCostTest.SwapLinesOnce(Sender: TObject);
begin
  FMemo.OnChange := nil;
  FMemo.Lines.Exchange(0, FMemo.Lines.Count - 5);
end;

procedure TMemoEditCostTest.Load(AWrap: Boolean; ALines: Integer);
var
  i: Integer;
begin
  FMemo.SetBounds(0, 0, 400, 300);
  FMemo.ScrollBars := ssAutoBoth;
  FMemo.WordWrap := AWrap;
  FMemo.Lines.BeginUpdate;
  for i := 0 to ALines - 1 do FMemo.Lines.Add(TextLine(i));
  { One line far wider than the others, near the end: the widest is not where the edits are. }
  FMemo.Lines[ALines - 5] := TextLine(ALines - 5) + ' ' + Lorem + Lorem;
  FMemo.Lines.EndUpdate;
  FMemo.Settle;
end;

procedure TMemoEditCostTest.Start;
begin
  FFrom.Laid := FMemo.RowLinesBuilt;
  FFrom.Estimated := FMemo.LineEstimates;
  FFrom.Searched := FMemo.WidestSearches;
  FFrom.Measured := FMemo.WidestMeasured;
  FFrom.Prefixes := FMemo.PrefixMeasures;
end;

function TMemoEditCostTest.Spent: TCosts;
begin
  FMemo.Settle;
  Result.Laid := FMemo.RowLinesBuilt - FFrom.Laid;
  Result.Estimated := FMemo.LineEstimates - FFrom.Estimated;
  Result.Searched := FMemo.WidestSearches - FFrom.Searched;
  Result.Measured := FMemo.WidestMeasured - FFrom.Measured;
  Result.Prefixes := FMemo.PrefixMeasures - FFrom.Prefixes;
end;

procedure TMemoEditCostTest.CheckLines(const AWhat: string; ALines: Integer);
var
  c: TCosts;
begin
  c := Spent;
  AssertEquals(AWhat + ': lines laid out', ALines, c.Laid);
  AssertEquals(AWhat + ': lines estimated', ALines, c.Estimated);
  AssertEquals(AWhat + ': searches over all lines', 0, c.Searched);
  AssertEquals(AWhat + ': lines measured to find the widest', 0, c.Measured);
  CheckSame(AWhat);
  Start;
end;

procedure TMemoEditCostTest.TypingLooksAtTheTypedLine;
begin
  Load(False, 2000);
  FMemo.SetCaret(1000, 7);
  Start;
  FMemo.TypeText('a');
  CheckLines('one character', 1);
  FMemo.TypeText('bcdef');
  CheckLines('five more', 5);
  FMemo.SetCaret(1999, 0);
  FMemo.TypeText('x');
  CheckLines('in the last line', 1);
  FMemo.SetCaret(0, 3);
  FMemo.TypeText('y');
  CheckLines('in the first line', 1);
  AssertEquals('it was typed where the caret was', '001000 abcdefone', Copy(FMemo.Lines[1000], 1, 16));
end;

procedure TMemoEditCostTest.DeletingACharacterLooksAtItsLine;
begin
  Load(False, 2000);
  FMemo.SetCaret(1000, 12);
  Start;
  FMemo.Key(VK_BACK);
  CheckLines('backspace', 1);
  FMemo.Key(VK_DELETE);
  CheckLines('delete', 1);
  FMemo.Key(VK_BACK, [ssCtrl]);
  CheckLines('the word before', 1);
  FMemo.Key(VK_DELETE, [ssCtrl]);
  CheckLines('the word after', 1);
end;

procedure TMemoEditCostTest.EnterLooksAtTheTwoHalves;
begin
  Load(False, 2000);
  FMemo.SetCaret(1000, 12);
  Start;
  FMemo.Key(VK_RETURN);
  CheckLines('Enter', 2);
  AssertEquals('a line more', 2001, Length(FMemo.Rows));
end;

procedure TMemoEditCostTest.JoiningLinesLooksAtTheJoinedLine;
begin
  Load(False, 2000);
  FMemo.SetCaret(1000, 0);
  Start;
  FMemo.Key(VK_BACK);
  CheckLines('backspace at the start of a line', 1);
  FMemo.SetCaret(500, 1000);
  FMemo.Key(VK_DELETE);
  CheckLines('delete at the end of a line', 1);
  AssertEquals('two lines fewer', 1998, Length(FMemo.Rows));
end;

procedure TMemoEditCostTest.DeletingASelectionLooksAtTheLineLeft;
var
  was: Integer;
begin
  Load(False, 2000);
  FMemo.Select(300, 4, 700, 6);
  was := FMemo.ChangesKept;
  Start;
  FMemo.Key(VK_DELETE);
  CheckLines('delete 400 lines', 1);
  AssertEquals('one change of the lines, not one for each', was + 1, FMemo.ChangesKept);
  AssertEquals('they are gone', 1600, Length(FMemo.Rows));
  FMemo.Select(100, 4, 100, 9);
  FMemo.TypeText('z');
  CheckLines('type over a selection', 2);
end;

procedure TMemoEditCostTest.InsertingLinesLooksAtThem;
var
  s: string;
  i, was: Integer;
begin
  Load(False, 2000);
  was := FMemo.ChangesKept;
  s := '';
  for i := 1 to 10 do s := s + 'new ' + IntToStr(i) + #10;
  FMemo.SetCaret(1000, 5);
  Start;
  FMemo.SelText := s;
  CheckLines('SelText of ten lines', 11);
  AssertEquals('one change of the lines', was + 1, FMemo.ChangesKept);
  FMemo.Undo;
  CheckLines('undo of ten lines', 1);
  AssertEquals('one more', was + 2, FMemo.ChangesKept);
  FMemo.Redo;
  Start;
  AssertEquals('ten more', 2010, Length(FMemo.Rows));
end;

procedure TMemoEditCostTest.PastingLooksAtTheLinesPasted;
begin
  Load(False, 2000);
  FMemo.Clip := 'one' + LineEnding + 'two' + LineEnding + 'three';
  FMemo.SetCaret(1000, 5);
  Start;
  FMemo.PasteFromClipboard;
  CheckLines('paste of three lines', 3);
  FMemo.Select(1000, 0, 1002, 0);
  FMemo.CutToClipboard;
  CheckLines('cut', 1);
end;

procedure TMemoEditCostTest.UndoAndRedoLookAtTheLinesTheyChange;
begin
  Load(False, 2000);
  FMemo.SetCaret(1000, 5);
  FMemo.TypeText('abc');
  FMemo.SetCaret(1500, 5);
  FMemo.Key(VK_RETURN);
  Start;
  FMemo.Undo;
  CheckLines('undo of Enter', 1);
  AssertEquals('one line again', TextLine(1500), FMemo.Lines[1500]);
  FMemo.Undo;
  CheckLines('undo of the typing', 1);
  AssertEquals('as it was', TextLine(1000), FMemo.Lines[1000]);
  FMemo.Redo;
  CheckLines('redo of the typing', 1);
  FMemo.Redo;
  CheckLines('redo of Enter', 2);
  AssertEquals('and split again', 2001, FMemo.Lines.Count);
end;

procedure TMemoEditCostTest.UndoLeavesTheViewWhereItIs;
begin
  { The text is no longer emptied and filled again, which put the view back at the top. }
  Load(False, 2000);
  FMemo.SetCaret(1000, 5);
  FMemo.ScrollTo(998);
  FMemo.TypeText('abc');
  AssertEquals('typing in view scrolls nothing', 998, FMemo.Top);
  FMemo.Undo;
  AssertEquals('nor does its undo', 998, FMemo.Top);
  FMemo.ScrollTo(10);
  FMemo.Redo;
  AssertTrue('the caret comes into view when it is not', (FMemo.Top <= 1000)
    and (FMemo.Top + FMemo.VisibleRows > 1000));
end;

procedure TMemoEditCostTest.ATypingRunPutsTheTextTogetherOnce;
var
  was: Integer;
begin
  { An undo step holds the whole text. A run of typing is one step. }
  Load(False, 200);
  FMemo.SetCaret(100, 5);
  was := FMemo.StatesCaptured;
  FMemo.TypeText('abcdefgh');
  AssertEquals('for the first character', 1, FMemo.StatesCaptured - was);
  FMemo.Key(VK_RIGHT);
  FMemo.TypeText('ijk');
  AssertEquals('and the first after the caret moved', 2, FMemo.StatesCaptured - was);
  FMemo.Undo;
  AssertEquals('the second run', '000100', Copy(FMemo.Lines[100], 1, 5) + Copy(FMemo.Lines[100], 14, 1));
  AssertEquals('is one step', 0, Pos('ijk', FMemo.Lines[100]));
  FMemo.Undo;
  AssertEquals('so is the first', TextLine(100), FMemo.Lines[100]);
  FMemo.TypeText('l');
  AssertFalse('typing drops what could be redone', FMemo.CanRedo);
end;

procedure TMemoEditCostTest.ChangingALineByCodeLooksAtIt;
begin
  Load(False, 2000);
  Start;
  FMemo.Lines[700] := 'changed';
  CheckLines('Lines[i] :=', 1);
  FMemo.Lines.Insert(700, 'inserted');
  CheckLines('Lines.Insert', 1);
  FMemo.Lines.Insert(0, 'at the top');
  CheckLines('Lines.Insert(0)', 1);
  FMemo.Lines.Delete(900);
  CheckLines('Lines.Delete', 0);
  FMemo.Lines.Delete(FMemo.Lines.Count - 1);
  CheckLines('Lines.Delete of the last line', 0);
  FMemo.Lines.Objects[5] := FMemo;
  CheckLines('Lines.Objects[i] :=', 0);
end;

procedure TMemoEditCostTest.ABatchLooksAtTheLinesItChanged;
var
  i: Integer;
begin
  Load(False, 2000);
  Start;
  FMemo.Lines.BeginUpdate;
  FMemo.Lines.Insert(1200, 'b');          // not in the order of the lines
  FMemo.Lines[300] := 'a';
  FMemo.Lines.Delete(800);
  FMemo.Lines[301] := 'next to a';
  FMemo.Lines.Insert(1199, 'before b');
  FMemo.Lines.Delete(1201);               // the line after b
  for i := 1 to 4 do FMemo.Lines.Add('end ' + IntToStr(i));
  FMemo.Lines.Delete(FMemo.Lines.Count - 1);
  FMemo.Lines.EndUpdate;
  CheckLines('changes in four places', 7);
end;

procedure TMemoEditCostTest.ABatchAllOverTheTextIsStillRight;
var
  i: Integer;
begin
  { More places than are told apart. }
  Load(False, 2000);
  FMemo.Lines.BeginUpdate;
  for i := 1 to 99 do
    case i mod 3 of
      0: FMemo.Lines[i * 17] := 'every so often ' + IntToStr(i);
      1: FMemo.Lines.Insert(i * 17, 'inserted ' + IntToStr(i));
      2: FMemo.Lines.Delete(i * 17);
    end;
  FMemo.Lines.EndUpdate;
  FMemo.Settle;
  CheckSame('99 changes');
end;

procedure TMemoEditCostTest.ALogInABatchKeepsTheRest;
var
  i: Integer;
begin
  { Two places, however long it goes on. }
  Load(False, 2000);
  Start;
  FMemo.Lines.BeginUpdate;
  for i := 1 to 200 do
  begin
    FMemo.Lines.Delete(0);
    FMemo.Lines.Add('log ' + IntToStr(i));
  end;
  FMemo.Lines.EndUpdate;
  CheckLines('200 lines out, 200 in', 200);
end;

procedure TMemoEditCostTest.AnEditInsideABatchOfTheProgram;
begin
  { Nobody is told of a change until the batch ends, but the control's own edit shows at once. }
  Load(False, 2000);
  FMemo.SetCaret(1000, 5);
  Start;
  FMemo.Lines.BeginUpdate;
  FMemo.Lines[20] := 'by the program';
  FMemo.SelText := 'x';
  CheckLines('the edit, and the change before it', 2);
  FMemo.Lines[30] := 'by the program, after it';
  FMemo.Lines.EndUpdate;
  CheckLines('the change after it', 1);
end;

procedure TMemoEditCostTest.AChangeMadeInOnChange;
var
  how: Integer;
begin
  { OnChange comes while the list is still at the change before, whose place is not that of the
    new one. The lines that change places are as unlike as they can be. }
  for how := 0 to 2 do
  begin
    FreeAndNil(FMemo);
    FMemo := TMemoEditProbe.Create(nil);
    Load(True, 200);
    FMemo.OnChange := @SwapLinesOnce;
    case how of
      0: FMemo.Lines[100] := 'changed';
      1: FMemo.Lines.Insert(100, 'inserted');
      2: FMemo.Lines.Delete(100);
    end;
    AssertTrue('the lines changed places', Pos(Lorem, FMemo.Lines[0]) > 0);
    CheckSame('change ' + IntToStr(how));
  end;
end;

procedure TMemoEditCostTest.TypingInTheWidestLineMeasuresIt;
var
  c: TCosts;
  was: Integer;
begin
  Load(False, 2000);
  FMemo.SetCaret(1995, 10);
  was := FMemo.Widest;
  Start;
  FMemo.TypeText('wwwww');
  c := Spent;
  AssertEquals('laid out', 5, c.Laid);
  AssertEquals('estimated', 5, c.Estimated);
  AssertEquals('measured: the line itself, each time', 5, c.Measured);
  AssertTrue('it grew', FMemo.Widest > was);
  CheckSame('typing in the widest line');
end;

procedure TMemoEditCostTest.ShrinkingTheWidestLineMeasuresTheOthersOnce;
var
  c: TCosts;
  i: Integer;
begin
  Load(False, 2000);
  { One line a little wider than all the others, so that taking a character off it brings the
    others into question. }
  FMemo.Lines[1995] := TextLine(1995) + ' and';
  FMemo.Settle;
  FMemo.SetCaret(1995, 1000);
  Start;
  for i := 1 to 4 do FMemo.Key(VK_BACK);
  c := Spent;
  AssertEquals('no other line estimated again', 4, c.Estimated);
  AssertTrue('none measured twice, not ' + IntToStr(c.Measured), c.Measured <= 2000 + 4);
  CheckSame('as wide as the others');
  Start;
  for i := 1 to 4 do FMemo.Key(VK_BACK);
  c := Spent;
  AssertEquals('estimated from then on', 4, c.Estimated);
  AssertTrue('measured from then on, not ' + IntToStr(c.Measured), c.Measured <= 4);
  CheckSame('narrower than the others');
end;

procedure TMemoEditCostTest.RemovingTheWidestLineEstimatesNone;
var
  c: TCosts;
begin
  Load(False, 2000);
  FMemo.Lines[1000] := TextLine(1000) + ' the second widest';
  FMemo.Settle;
  Start;
  FMemo.Lines.Delete(1995);
  c := Spent;
  AssertEquals('no line laid out', 0, c.Laid);
  AssertEquals('no line estimated', 0, c.Estimated);
  AssertEquals('the widest one searched for once', 1, c.Searched);
  AssertTrue('measuring a few, not ' + IntToStr(c.Measured), c.Measured <= 5);
  CheckSame('without the widest line');
end;

procedure TMemoEditCostTest.WrappedTypingLaysOutTheTypedLine;
var
  c: TCosts;
begin
  Load(True, 2000);
  FMemo.Lines[1000] := Lorem + Lorem + Lorem;
  FMemo.SetCaret(1000, 7);
  FMemo.Settle;
  AssertTrue('a line of several rows', FMemo.CaretRow + 3 < Length(FMemo.Rows));
  Start;
  FMemo.TypeText('abcde');
  c := Spent;
  AssertEquals('laid out', 5, c.Laid);
  CheckSame('wrapped typing');
  FMemo.SetCaret(1996, 3);
  FMemo.Settle;
  Start;
  FMemo.Lines[400] := Lorem + Lorem;   // rows more than before: the ones below move
  c := Spent;
  AssertEquals('Lines[i] :=', 1, c.Laid);
  CheckSame('wrapped Lines[i] :=');
end;

procedure TMemoEditCostTest.WrappedEnterAndJoin;
var
  c: TCosts;
begin
  Load(True, 2000);
  FMemo.SetCaret(1000, 7);
  Start;
  FMemo.Key(VK_RETURN);
  c := Spent;
  AssertEquals('Enter', 2, c.Laid);
  CheckSame('wrapped Enter');
  Start;
  FMemo.Key(VK_BACK);
  c := Spent;
  AssertEquals('join', 1, c.Laid);
  CheckSame('wrapped join');
  Start;
  FMemo.Undo;
  FMemo.Undo;
  c := Spent;
  AssertEquals('undo of both', 3, c.Laid);
  CheckSame('wrapped undo');
end;

procedure TMemoEditCostTest.WrappedTypingKeepsNoOldWraps;
var
  c: TCosts;
  i, lineCount, widths, was: Integer;
begin
  { Every character makes another text of the line. The wraps of the ones before it are not
    kept, so nothing has to be laid out again to be rid of them. }
  Load(True, 100);
  FMemo.SetCaret(50, 5);
  FMemo.Settle;
  FMemo.Kept(was, widths);
  Start;
  for i := 1 to 400 do FMemo.TypeText(Chr(Ord('a') + i mod 26));
  c := Spent;
  AssertEquals('one line for each character', 400, c.Laid);
  FMemo.Kept(lineCount, widths);
  { WrapsKept counts the few lines asked about outside of a wrap too. }
  AssertTrue('wraps kept: ' + IntToStr(lineCount) + ', before ' + IntToStr(was), lineCount <= was + 1);
  CheckSame('after 400 characters');
end;

procedure TMemoEditCostTest.WrappedTypingInALongLineKeepsItsWidths;
var
  c, first: TCosts;
  i: Integer;
  s: string;
begin
  { The wraps keep the widths of a million characters. A paragraph of 3000 typed into 400 times
    is not 1.2 million of them: the widths of the text it replaced are given back. }
  s := '';
  while Length(s) < 3000 do s := s + Lorem;
  Load(True, 50);
  FMemo.Lines[25] := s;
  FMemo.SetCaret(25, 2900);
  FMemo.Settle;
  FMemo.TypeText('x');
  Start;
  FMemo.TypeText('y');
  first := Spent;
  { Of the 3000 characters only the last row's are looked at again. }
  AssertTrue('measured after one character: ' + IntToStr(first.Prefixes), first.Prefixes <= 20);
  for i := 1 to 400 do FMemo.TypeText('z');
  Start;
  FMemo.TypeText('y');
  c := Spent;
  AssertTrue(Format('measured %d after 400 characters, %d after one', [c.Prefixes, first.Prefixes]),
    c.Prefixes <= first.Prefixes + 8);
end;

{ words, numbers and Chinese, no two parts alike }
function LongLine(ALength: Integer; ASeed: Cardinal): string;
var
  i, n: Integer;
  was: Cardinal;
begin
  was := RandSeed;
  RandSeed := ASeed;
  Result := '';
  n := 0;
  while n < ALength do
    case Random(6) of
      0..3:
        begin
          for i := 1 to 1 + Random(9) do begin Result := Result + Chr(Ord('a') + Random(26)); Inc(n); end;
          Result := Result + ' '; Inc(n);
        end;
      4: begin Result := Result + IntToStr(Random(100000)) + ', '; n := UTF8Length(Result); end;
    else
      for i := 1 to 1 + Random(7) do begin Result := Result + UnicodeToUTF8($4E00 + Random(5000)); Inc(n); end;
    end;
  Result := UTF8Copy(Result, 1, ALength);
  RandSeed := was;
end;

{ the first place after AFrom where a row may end: after the spaces that follow a word, or
  beside a Chinese character }
function NextBreak(const S: string; AFrom: Integer): Integer;
var
  n: Integer;

  function Cjk(ACol: Integer): Boolean;
  begin
    Result := Length(UTF8Copy(S, ACol + 1, 1)) > 1;
  end;

  function Word(ACol: Integer): Boolean;
  begin
    Result := not Cjk(ACol) and (UTF8Copy(S, ACol + 1, 1)[1] in ['a'..'z', '0'..'9']);
  end;

begin
  n := UTF8Length(S);
  Result := AFrom;
  if Cjk(Result) then Exit(Result + 1);
  while (Result < n) and Word(Result) do Inc(Result);
  if (Result < n) and Cjk(Result) then Exit;
  while (Result < n) and not Word(Result) and not Cjk(Result) do Inc(Result);
end;

procedure TMemoEditCostTest.ALongLineIsWrappedInStepWithItsLength;
var
  was: Int64;
begin
  Load(True, 10);
  was := FMemo.PrefixMeasured;
  FMemo.Lines[5] := LongLine(6000, 1);
  FMemo.Settle;
  AssertTrue(Format('%d characters measured for a line of 6,000', [FMemo.PrefixMeasured - was]),
    FMemo.PrefixMeasured - was < 6 * 6000);
  was := FMemo.PrefixMeasured;
  FMemo.Width := 330;
  FMemo.Settle;
  AssertTrue(Format('and %d in a narrower memo', [FMemo.PrefixMeasured - was]),
    FMemo.PrefixMeasured - was < 6 * 6000);
end;

procedure TMemoEditCostTest.TypingAtTheStartOfALongLine;
var
  was: Int64;
begin
  Load(True, 10);
  FMemo.Lines[5] := LongLine(6000, 2);
  FMemo.SetCaret(5, 3);
  FMemo.Settle;
  was := FMemo.PrefixMeasured;
  FMemo.TypeText('x');
  AssertTrue(Format('%d characters measured', [FMemo.PrefixMeasured - was]), FMemo.PrefixMeasured - was < 6 * 6000);
  CheckSame('typed at the start');
end;

procedure TMemoEditCostTest.ClicksAndSelectionsInALongLine;
var
  s: string;
  r: TTyVisualRowArray;
  i, c, k: Integer;
  was: Int64;
begin
  Load(True, 10);
  s := LongLine(6000, 3);
  FMemo.Lines[5] := s;
  FMemo.Settle;
  r := FMemo.Rows;
  k := High(r);
  while r[k].Line <> 5 do Dec(k);
  was := FMemo.PrefixMeasured;
  { the last rows of it }
  for i := k - 3 to k do
    for c := r[i].StartCol to r[i].EndCol do
      AssertEquals(Format('row %d, column %d', [i, c - r[i].StartCol]), FMemo.Drawn(s, r[i].StartCol, c),
        FMemo.PrefixAt(s, c) - FMemo.PrefixAt(s, r[i].StartCol));
  AssertTrue(Format('%d characters measured', [FMemo.PrefixMeasured - was]),
    FMemo.PrefixMeasured - was < 4 * 200 * 200);
end;

procedure TMemoEditCostTest.LettersThatMoveTogetherAreMeasuredTogether;
var
  other: TMemoEditProbe;
  s: string;
  w: TTyIntArray;
  r: TTyVisualRowArray;
  i, c, differ: Integer;
begin
  { in one word without a break, which is cut anywhere: between an A and a V as well }
  s := '';
  for i := 1 to 120 do s := s + 'WAVEToAVYoP' + Chr(Ord('a') + i mod 26);
  other := TMemoEditProbe.Create(nil);
  try
    other.StyleOverride := 'font-family: Arial; font-size: 15px';
    FMemo.StyleOverride := other.StyleOverride;
    w := other.EveryWidth(s);
    differ := 0;
    for i := 1 to High(w) do
      if w[i] - w[i - 1] <> other.Drawn(s, i - 1, i) then Inc(differ);
    AssertTrue('setup: there are such letters', differ > 50);
    Load(True, 6);
    for i := 0 to 4 do
    begin
      FMemo.Width := 100 + i * 23;
      FMemo.Lines[3] := '';
      FMemo.Lines[3] := s;
      FMemo.Settle;
      r := FMemo.Rows;
      for c := 0 to High(r) do
      begin
        if r[c].Line <> 3 then Continue;
        AssertEquals(Format('width %d, the start of row %d', [FMemo.Width, c]), w[r[c].StartCol],
          FMemo.PrefixAt(s, r[c].StartCol));
        AssertEquals('in the row', w[(r[c].StartCol + r[c].EndCol) div 2],
          FMemo.PrefixAt(s, (r[c].StartCol + r[c].EndCol) div 2));
      end;
    end;
  finally
    other.Free;
  end;
end;

procedure TMemoEditCostTest.TheRowsOfLongLinesAreAsWideAsTheyFit;
var
  s, what: string;
  r: TTyVisualRowArray;
  i, seed, w: Integer;
begin
  { what a wrap is, said of what is drawn: no row is wider than the room, and the word or the
    character that begins the next one would not have fitted }
  Load(True, 6);
  for seed := 10 to 15 do
  begin
    s := LongLine(1500, seed);
    FMemo.Width := 260 + seed * 17;
    FMemo.Lines[2] := s;
    FMemo.Settle;
    r := FMemo.Rows;
    w := FMemo.Room;
    for i := 0 to High(r) - 1 do
    begin
      if r[i].Line <> 2 then Continue;
      what := Format('seed %d, row %d, %d to %d', [seed, i, r[i].StartCol, r[i].EndCol]);
      AssertTrue(what + ' fits', FMemo.Drawn(s, r[i].StartCol, r[i].EndCol) <= w);
      if r[i + 1].Line = 2 then
      begin
        AssertEquals(what + ': no gap', r[i].EndCol, r[i + 1].StartCol);
        AssertTrue(what + ' could not take the next row up to its first break',
          FMemo.Drawn(s, r[i].StartCol, NextBreak(s, r[i + 1].StartCol)) > w);
      end;
    end;
  end;
end;

procedure TMemoEditCostTest.WrappedLinesWithTheSameText;
var
  c: TCosts;
  s: string;
begin
  { They share what is known of the text, and one of them changing does not take it from the
    other. }
  s := '';
  while Length(s) < 3000 do s := s + Lorem;
  Load(True, 50);
  FMemo.Lines[10] := s;
  FMemo.Lines[20] := s;
  FMemo.SetCaret(10, 2900);
  FMemo.Settle;
  FMemo.TypeText('x');
  FMemo.SetCaret(20, 2900);
  FMemo.Settle;
  Start;
  FMemo.TypeText('y');   // not the text the other one has now
  c := Spent;
  AssertTrue('measured: ' + IntToStr(c.Prefixes), c.Prefixes <= 20);
  CheckSame('the same twice');
end;

procedure TMemoEditCostTest.AFontChangeBeforeTheEdit;
begin
  { The tab stop stays as it was, and nothing was painted or asked between the two: only the
    edit can find out that the rows are those of another font. }
  Load(True, 60);
  FMemo.Lines[30] := Lorem + Lorem;
  FMemo.StyleOverride := '--memo-tab-size: 40px';
  FMemo.Settle;
  FMemo.StyleOverride := '--memo-tab-size: 40px; font-weight: bold';
  FMemo.Lines[5] := Lorem;
  CheckSame('bold');
end;

procedure TMemoEditCostTest.MaxLengthCountsTheTextAsItIs;
var
  wrap: Boolean;

  function Content: Integer;
  var
    i: Integer;
  begin
    Result := 0;
    for i := 0 to FMemo.Lines.Count - 1 do Inc(Result, Length(FMemo.Lines[i]));   // ASCII
  end;

  procedure Room(const AWhat: string);
  var
    n: Integer;
  begin
    n := Content;
    FMemo.MaxLength := n + 1;
    FMemo.InjectChar('a');
    AssertEquals(AWhat + ': room for one', n + 1, Content);
    FMemo.InjectChar('b');
    AssertEquals(AWhat + ': and no more', n + 1, Content);
    FMemo.MaxLength := 0;
  end;

begin
  for wrap := False to True do
  begin
    FreeAndNil(FMemo);
    FMemo := TMemoEditProbe.Create(nil);
    Load(wrap, 60);
    FMemo.SetCaret(30, 4);
    Room('loaded');
    FMemo.Key(VK_RETURN);
    Room('after Enter');
    FMemo.Key(VK_BACK);
    Room('after a delete');
    FMemo.Lines[10] := '';
    Room('after a line was emptied');
    { In a batch the control has not been told: it counts the lines as they are, which have
      less in them than those it knows. }
    FMemo.Lines.BeginUpdate;
    FMemo.Lines[12] := 'x';
    FMemo.Lines.Delete(40);
    Room('in a batch');
    FMemo.Lines.EndUpdate;
    Room('after it');
    FMemo.Lines.Clear;
    Room('empty');
    FMemo.Lines.Clear;
    FMemo.Lines.Capacity := 0;
    Room('nothing there');
  end;
end;

procedure TMemoEditCostTest.OneOnChangeForEachEdit;
begin
  Load(False, 200);
  FMemo.SetCaret(100, 5);
  FMemo.OnChange := @CountChange;
  FMemo.TypeText('a');
  AssertEquals('a character', 1, FChanges);
  FMemo.SelText := 'one'#10'two'#10'three';
  AssertEquals('three lines', 2, FChanges);
  FMemo.Select(20, 0, 60, 0);
  FMemo.Key(VK_DELETE);
  AssertEquals('delete of forty', 3, FChanges);
  FMemo.Undo;
  AssertEquals('undo', 4, FChanges);
  FMemo.Redo;
  AssertEquals('redo', 5, FChanges);
end;

{ ---- the same as a memo with the same text ---- }

procedure TMemoEditCostTest.CheckSame(const AStep: string);
var
  ref: TMemoEditProbe;
  a, b: TTyVisualRowArray;
  i: Integer;
  mb, rb: TTyScrollBar;
  k: TTyScrollBarKind;
begin
  FMemo.Settle;
  a := FMemo.Rows;
  ref := TMemoEditProbe.Create(nil);
  try
    ref.SetBounds(0, 0, FMemo.Width, FMemo.Height);
    ref.Font.PixelsPerInch := FMemo.Font.PixelsPerInch;
    ref.StyleOverride := FMemo.StyleOverride;
    ref.TabWidth := FMemo.TabWidth;
    ref.ScrollBars := FMemo.ScrollBars;
    ref.WordWrap := FMemo.WordWrap;
    ref.Lines.Assign(FMemo.Lines);
    ref.Settle;
    b := ref.Rows;
    AssertEquals(AStep + ': row count', Length(b), Length(a));
    for i := 0 to High(a) do
      if (a[i].Line <> b[i].Line) or (a[i].StartCol <> b[i].StartCol)
        or (a[i].EndCol <> b[i].EndCol) then
        Fail(Format('%s: row %d is (%d,%d,%d), of a new memo (%d,%d,%d)',
          [AStep, i, a[i].Line, a[i].StartCol, a[i].EndCol, b[i].Line, b[i].StartCol, b[i].EndCol]));
    AssertEquals(AStep + ': widest line, of a new memo', ref.Widest, FMemo.Widest);
    AssertEquals(AStep + ': widest line, all measured', ref.WidestByMeasuringAll, FMemo.Widest);
    AssertEquals(AStep + ': MaxTopLine', ref.MaxTop, FMemo.MaxTop);
    for k := sbHorizontal to sbVertical do
    begin
      mb := FMemo.Bar(k);
      rb := ref.Bar(k);
      AssertEquals(AStep + ': bar visible', (rb <> nil) and rb.Visible, (mb <> nil) and mb.Visible);
      if (rb <> nil) and rb.Visible then
      begin
        AssertEquals(AStep + ': bar max', rb.Max, mb.Max);
        AssertEquals(AStep + ': bar page', rb.PageSize, mb.PageSize);
      end;
    end;
    { Where the caret is drawn comes out of the rows. }
    ref.SetCaret(FMemo.CaretLine, FMemo.CaretCol);
    AssertEquals(AStep + ': caret row', ref.CaretRow, FMemo.CaretRow);
    AssertEquals(AStep + ': caret x', ref.CaretX, FMemo.CaretX);
  finally
    ref.Free;
  end;
end;

type
  TRng = record
    S: Cardinal;
  end;

function Next(var R: TRng; N: Integer): Integer;
begin
  {$push}{$Q-}{$R-}
  R.S := R.S * 1103515245 + 12345;
  {$pop}
  Result := Integer((R.S shr 8) mod Cardinal(N));
end;

const
  { Alef, bet: right to left. Beh, seen: Arabic letters that join. Combining acute. }
  Alef = #$D7#$90;
  Bet = #$D7#$91;
  Beh = #$D8#$A8;
  Seen = #$D8#$B3;
  Acute = #$CC#$81;

function RandomLine(var R: TRng): string;
var
  i, n: Integer;
begin
  case Next(R, 14) of
    0, 1: Result := '';
    2: Result := 'short';
    3: begin
         Result := '';
         n := 2 + Next(R, 4);
         for i := 1 to n do Result := Result + Lorem;
       end;
    4: Result := '中文测试，一行中文' + IntToStr(Next(R, 1000));
    5: Result := 'tab' + #9 + 'separated' + #9 + IntToStr(Next(R, 100));
    6: Result := 'e' + Acute + ' combining mark ' + IntToStr(Next(R, 10));
    7: begin
         Result := 'Arabic ';
         n := 1 + Next(R, 30);
         for i := 1 to n do if Next(R, 2) = 0 then Result := Result + Beh else Result := Result + Seen;
       end;
    8: Result := 'ab' + Alef + Bet + 'cd ' + IntToStr(Next(R, 1000));
    9: Result := StringOfChar('W', 1 + Next(R, 60));
    10: Result := StringOfChar('i', 1 + Next(R, 120));
    11: Result := 'the same line twice';
  else
    Result := TextLine(Next(R, 1000000));
  end;
end;

procedure TMemoEditCostTest.RunRandom(AWrap: Boolean; ASeed: Cardinal; ASteps: Integer;
  ARestyle: Boolean);
var
  R: TRng;
  step, laid, lineCount: Integer;
  desc: string;

  function AnyLine: Integer;
  begin
    if FMemo.Lines.Count = 0 then Exit(0);
    Result := Next(R, FMemo.Lines.Count);
  end;

  function WidestIndex: Integer;
  var
    i, w, best: Integer;
  begin
    Result := 0;
    best := -1;
    for i := 0 to FMemo.Lines.Count - 1 do
    begin
      w := FMemo.MeasureLineTotalWidth(FMemo.Lines[i], FMemo.Font.PixelsPerInch);
      if w > best then
      begin
        best := w;
        Result := i;
      end;
    end;
  end;

  { Sometimes at the start or the end of the line, sometimes in the widest one. }
  procedure AnyCaret;
  var
    l: Integer;
  begin
    if Next(R, 5) = 0 then l := WidestIndex else l := AnyLine;
    case Next(R, 4) of
      0: FMemo.SetCaret(l, 0);
      1: FMemo.SetCaret(l, 100000);
    else
      FMemo.SetCaret(l, Next(R, 80));
    end;
  end;

  procedure AnySelection;
  var
    a: Integer;
  begin
    a := AnyLine;
    FMemo.Select(a, Next(R, 40), a + Next(R, 4), Next(R, 40));
  end;

  function AnyText: string;
  var
    i: Integer;
  begin
    Result := RandomLine(R);
    for i := 1 to Next(R, 5) do Result := Result + LineEnding + RandomLine(R);
  end;

  procedure TypeOne;
  const
    Chars: array[0..11] of string = ('a', 'W', 'i', ' ', '-', '中', '，', Alef, Beh, Acute, 'm', '9');
  begin
    if Next(R, 10) = 0 then FMemo.Key(VK_TAB)
    else FMemo.InjectChar(Chars[Next(R, Length(Chars))]);
  end;

  procedure ByCode;
  var
    n: Integer;
  begin
    n := FMemo.Lines.Count;
    case Next(R, 12) of
      0, 1: if n > 0 then FMemo.Lines[AnyLine] := RandomLine(R);
      2, 3: FMemo.Lines.Insert(Next(R, n + 1), RandomLine(R));
      4: if n > 0 then FMemo.Lines.Delete(AnyLine);
      5: if n > 0 then FMemo.Lines.Delete(n - 1);
      6: if n > 0 then FMemo.Lines.Delete(WidestIndex);
      7: if n > 0 then FMemo.Lines[WidestIndex] := RandomLine(R);
      8: if n > 0 then FMemo.Lines.Exchange(AnyLine, AnyLine);
      9: if n > 0 then FMemo.Lines.Move(AnyLine, AnyLine);
      10: FMemo.Lines.Add(RandomLine(R));
      11: if n > 0 then FMemo.Lines.Delete(0);
    end;
  end;

  procedure Batch(ADepth: Integer);
  var
    i: Integer;
  begin
    FMemo.Lines.BeginUpdate;
    for i := 0 to Next(R, 9) do
      case Next(R, 14) of
        0: if ADepth < 2 then Batch(ADepth + 1);
        1: FMemo.Settle;                              // painted in the middle of it
        2: begin AnyCaret; TypeOne; end;              // and edited
      else
        ByCode;
      end;
    FMemo.Lines.EndUpdate;
  end;

  procedure Restyle;
  begin
    case Next(R, 7) of
      0: FMemo.WordWrap := not FMemo.WordWrap;
      1: if FMemo.Font.PixelsPerInch = 96 then FMemo.Font.PixelsPerInch := 144
         else FMemo.Font.PixelsPerInch := 96;
      { Another font. Where that leaves the tab stop as it was, as the last two here do to each
        other, the memo hears of it at the next edit. }
      2: begin
           case Next(R, 4) of
             0: FMemo.StyleOverride := '';
             1: FMemo.StyleOverride := 'font-size: 15px';
             2: FMemo.StyleOverride := '--memo-tab-size: 40px';
             3: FMemo.StyleOverride := '--memo-tab-size: 40px; font-weight: bold';
           end;
           AnyCaret;
           TypeOne;
         end;
      3: FMemo.TabWidth := Next(R, 9);
      4: FMemo.Width := 200 + Next(R, 300);
      5: FMemo.Height := 100 + Next(R, 200);
      6: begin
           FMemo.WordWrap := not FMemo.WordWrap;
           ByCode;
           FMemo.WordWrap := not FMemo.WordWrap;
         end;
    end;
  end;

begin
  R.S := ASeed;
  FMemo.SetBounds(0, 0, 330, 200);
  { With WordWrap a bar that comes and goes changes the width, and whether it is there can
    depend on what was there before: always shown, there is one answer. }
  if AWrap or ARestyle then FMemo.ScrollBars := ssBoth else FMemo.ScrollBars := ssAutoBoth;
  FMemo.WordWrap := AWrap;
  FMemo.WantTabs := True;
  for step := 1 to 40 do FMemo.Lines.Add(RandomLine(R));
  FMemo.Settle;
  laid := FMemo.RowLinesBuilt;
  lineCount := 0;
  for step := 1 to ASteps do
  begin
    { From nothing to some hundred lines, and not near nothing for long. }
    if FMemo.Lines.Count > 130 then
    begin
      FMemo.Select(10, 3, 60, 2);
      FMemo.Key(VK_BACK);
    end
    else if (FMemo.Lines.Count < 20) and (Next(R, 4) = 0) then
    begin
      FMemo.Lines.BeginUpdate;
      while FMemo.Lines.Count < 60 do FMemo.Lines.Insert(FMemo.Lines.Count div 2, RandomLine(R));
      FMemo.Lines.EndUpdate;
    end;
    case Next(R, 40) of
      0..7: begin desc := 'type'; AnyCaret; TypeOne; if Next(R, 2) = 0 then TypeOne; end;
      8..10: begin desc := 'backspace'; AnyCaret; FMemo.Key(VK_BACK); end;
      11, 12: begin desc := 'delete'; AnyCaret; FMemo.Key(VK_DELETE); end;
      13: begin desc := 'delete a word'; AnyCaret; FMemo.Key(VK_BACK, [ssCtrl]); end;
      14, 15: begin desc := 'Enter'; AnyCaret; FMemo.Key(VK_RETURN); end;
      16: begin desc := 'delete a selection'; AnySelection; FMemo.Key(VK_DELETE); end;
      17: begin desc := 'type over a selection'; AnySelection; TypeOne; end;
      18: begin desc := 'cut'; AnySelection; FMemo.CutToClipboard; end;
      19, 20: begin desc := 'paste'; AnyCaret; FMemo.Clip := AnyText; FMemo.PasteFromClipboard; end;
      21: begin desc := 'SelText over a selection'; AnySelection; FMemo.SelText := AnyText; end;
      22, 23: begin desc := 'undo'; FMemo.Undo; end;
      24: begin desc := 'undo, undo, redo'; FMemo.Undo; FMemo.Undo; FMemo.Redo; end;
      25: begin desc := 'redo'; FMemo.Redo; end;
      26..31: begin desc := 'by code'; ByCode; end;
      32..36: begin desc := 'batch'; Batch(0); end;
      37: begin desc := 'edits not painted between'; AnyCaret; TypeOne; ByCode; ByCode; end;
      38:
        case Next(R, 4) of
          0: begin desc := 'Text :='; FMemo.Text := AnyText; end;
          1: begin desc := 'Clear'; FMemo.Lines.Clear; end;
          2: begin
               desc := 'fewer lines by Capacity';
               if FMemo.Lines.Count > 3 then FMemo.Lines.Capacity := FMemo.Lines.Count - 2;
               FMemo.SetCaret(AnyLine, 1);   // it is not told of the lines that went
               FMemo.SelText := 'x';
             end;
          3: begin desc := 'Sort'; TStringList(FMemo.Lines).Sort; end;
        end;
      39:
        if ARestyle then begin desc := 'style'; Restyle; end
        else begin desc := 'select all and type'; FMemo.SelectAll; TypeOne; FMemo.Undo; end;
    end;
    if ARestyle and (Next(R, 6) = 0) then begin desc := desc + ' + style'; Restyle; end;
    Inc(lineCount, FMemo.Lines.Count);
    CheckSame(Format('seed %d step %d (%s, %d lines)', [ASeed, step, desc, FMemo.Lines.Count]));
  end;
  { What was laid out is a part of the lines there were, or this proved nothing about keeping. }
  if not ARestyle then
    AssertTrue(Format('%d lines laid out, of %d', [FMemo.RowLinesBuilt - laid, lineCount]),
      FMemo.RowLinesBuilt - laid < lineCount div 2);
end;

procedure TMemoEditCostTest.RandomEdits;
begin
  RunRandom(False, 680, 400);
end;

procedure TMemoEditCostTest.RandomEditsSecondSeed;
begin
  RunRandom(False, 20261224, 400);
end;

procedure TMemoEditCostTest.RandomEditsWrapped;
begin
  RunRandom(True, 680, 400);
end;

procedure TMemoEditCostTest.RandomEditsWrappedSecondSeed;
begin
  RunRandom(True, 20261224, 400);
end;

procedure TMemoEditCostTest.RandomEditsAndStyles;
begin
  RunRandom(False, 6800, 300, True);
end;

procedure TMemoEditCostTest.RandomEditsAndStylesSecondSeed;
begin
  RunRandom(True, 6801, 300, True);
end;

{ Undo puts back only the lines that differ; what comes out is still the whole text before. }
procedure TMemoEditCostTest.RunUndo(AWrap: Boolean; ASeed: Cardinal; ASteps: Integer);
var
  R: TRng;
  states: TStringList;
  i, n, a: Integer;

  { The lines one by one, their number and the caret: Text does not tell an empty text from
    one empty line. }
  function State: string;
  var
    k: Integer;
  begin
    Result := IntToStr(FMemo.CaretLine) + ',' + IntToStr(FMemo.CaretCol) + ','
      + IntToStr(FMemo.SelStart) + ',' + IntToStr(FMemo.SelLength) + ','
      + IntToStr(FMemo.Lines.Count);
    for k := 0 to FMemo.Lines.Count - 1 do Result := Result + '|' + FMemo.Lines[k];
  end;

begin
  R.S := ASeed;
  FMemo.SetBounds(0, 0, 330, 200);
  FMemo.ScrollBars := ssBoth;
  FMemo.WordWrap := AWrap;
  states := TStringList.Create;
  try
    for i := 1 to 12 do FMemo.Lines.Add(RandomLine(R));
    for i := 1 to ASteps do
    begin
      n := FMemo.Lines.Count;
      a := Next(R, n + 1);
      case Next(R, 8) of
        0: begin FMemo.SelectAll; states.Add(State); FMemo.SelText := RandomLine(R) + #10 + RandomLine(R); end;
        1: begin FMemo.Select(a, 0, a + 3, 2); states.Add(State); FMemo.SelText := ''; end;
        2: begin FMemo.SetCaret(0, 0); states.Add(State); FMemo.SelText := RandomLine(R) + #10; end;
        3: begin FMemo.SetCaret(n, 1000); states.Add(State); FMemo.SelText := #10 + RandomLine(R) + #10; end;
        4: begin FMemo.SetCaret(a, 3); states.Add(State); FMemo.Key(VK_RETURN); end;
        5: begin FMemo.SetCaret(a, 2); FMemo.CollapseSelection; states.Add(State);   // a step of its own
             FMemo.InjectChar('q'); end;
        { The same line again next to itself: which of the two is new cannot be told. }
        6: begin FMemo.SetCaret(a, 0); states.Add(State);
             if a < n then FMemo.SelText := FMemo.Lines[a] + #10 else FMemo.SelText := 'end'; end;
        7: begin FMemo.SelectAll; states.Add(State); FMemo.SelText := 'all'; end;
      end;
      if FMemo.Lines.Count > 60 then
      begin
        FMemo.Select(3, 0, 50, 0);
        states.Add(State);
        FMemo.SelText := 'cut down';
      end;
    end;
    states.Add(State);
    for i := states.Count - 2 downto 0 do
    begin
      AssertTrue('something to undo at ' + IntToStr(i), FMemo.CanUndo);
      FMemo.Undo;
      AssertEquals(Format('seed %d, undo to %d', [ASeed, i]), states[i], State);
      if i mod 5 = 0 then CheckSame(Format('seed %d, undo to %d', [ASeed, i]));
    end;
    AssertFalse('nothing left to undo', FMemo.CanUndo);
    for i := 1 to states.Count - 1 do
    begin
      FMemo.Redo;
      { Redo gives the text after the edit; the caret and selection before the next one were
        put there by hand. }
      AssertEquals(Format('seed %d, redo to %d', [ASeed, i]), Copy(states[i], Pos('|', states[i]), MaxInt),
        Copy(State, Pos('|', State), MaxInt));
      if i mod 5 = 0 then CheckSame(Format('seed %d, redo to %d', [ASeed, i]));
    end;
  finally
    states.Free;
  end;
end;

procedure TMemoEditCostTest.RandomUndoAndRedo;
begin
  RunUndo(False, 680, 90);
  FreeAndNil(FMemo);
  FMemo := TMemoEditProbe.Create(nil);
  RunUndo(False, 681, 90);
end;

procedure TMemoEditCostTest.RandomUndoAndRedoWrapped;
begin
  RunUndo(True, 682, 90);
end;

initialization
  RegisterTest(TMemoEditCostTest);
end.
