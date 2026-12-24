unit test.grid.fillcost;
{ #679: filling a TTyStringGrid from code inside BeginUpdate / EndUpdate. All of it is one undo
  step, and the step used to grow by one entry -- a copy of the whole array -- for every cell: 30,000
  rows took half a minute. What it holds, and what undo makes of it, is as it was. }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, fpcunit, testregistry, tyControls.Grid;

type
  TFillGrid = class(TTyStringGrid)
  public
    function Room: Integer;
    function TopStep: Integer;
  end;

  TTyGridFillCostTest = class(TTestCase)
  private
    G: TFillGrid;
    procedure FillRows(ARows: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAFillMakesRoomInFewSteps;
    procedure TestTheStepHoldsTheCellsWrittenAndNoMore;
    procedure TestUndoAndRedoOfAFill;
    procedure TestACellWrittenTwiceGoesBackToWhatItWas;
    procedure TestAGroupInsideAnotherIsPartOfIt;
    procedure TestTheNextFillStartsEmpty;
    procedure TestNothingIsKeptAfterTheGroup;
    procedure TestClearUndoInAGroupDropsWhatItHeld;
    procedure TestAFillTooLargeToKeepIsDroppedWhole;
    procedure TestAFillJustBelowThatIsKept;
    procedure TestAFillEndsWhatCouldBeRedone;
  end;

implementation

const
  Cols = 8;

function TFillGrid.Room: Integer;
begin
  Result := UndoGroupRoom;
end;

function TFillGrid.TopStep: Integer;
begin
  Result := UndoTopStepSize;
end;

procedure TTyGridFillCostTest.SetUp;
var
  c: Integer;
begin
  G := TFillGrid.Create(nil);
  for c := 1 to Cols do G.Header.Columns.Add;
  G.RowCount := 3000;
  G.ClearUndo;
end;

procedure TTyGridFillCostTest.TearDown;
begin
  FreeAndNil(G);
end;

procedure TTyGridFillCostTest.FillRows(ARows: Integer);
var
  r, c: Integer;
begin
  for r := 0 to ARows - 1 do
    for c := 0 to Cols - 1 do
      G.Cells[c, r] := IntToStr(r) + ':' + IntToStr(c);
end;

procedure TTyGridFillCostTest.TestAFillMakesRoomInFewSteps;
var
  r, c, was, steps: Integer;
begin
  steps := 0;
  G.BeginUpdate;
  try
    was := G.Room;
    for r := 0 to G.RowCount - 1 do
      for c := 0 to Cols - 1 do
      begin
        G.Cells[c, r] := 'x';
        if G.Room <> was then Inc(steps);
        was := G.Room;
      end;
  finally
    G.EndUpdate;
  end;
  AssertTrue(Format('24000 cells, and room was made %d times', [steps]), (steps > 0) and (steps <= 40));
end;

procedure TTyGridFillCostTest.TestTheStepHoldsTheCellsWrittenAndNoMore;
begin
  G.BeginUpdate;
  try
    FillRows(50);
    FillRows(50);   // the same values again: nothing changes, nothing is noted
  finally
    G.EndUpdate;
  end;
  AssertEquals('one step', 1, G.UndoCount);
  AssertEquals('of the cells that changed', 50 * Cols, G.TopStep);
end;

procedure TTyGridFillCostTest.TestUndoAndRedoOfAFill;
begin
  G.Cells[2, 5] := 'before';
  G.BeginUpdate;
  try
    FillRows(100);
  finally
    G.EndUpdate;
  end;
  G.Undo;
  AssertEquals('what was there is back', 'before', G.Cells[2, 5]);
  AssertEquals('the first cell', '', G.Cells[0, 0]);
  AssertEquals('the last cell', '', G.Cells[Cols - 1, 99]);
  G.Redo;
  AssertEquals('redone, the first cell', '0:0', G.Cells[0, 0]);
  AssertEquals('redone', '5:2', G.Cells[2, 5]);
  AssertEquals('redone, the last cell', '99:7', G.Cells[Cols - 1, 99]);
end;

procedure TTyGridFillCostTest.TestACellWrittenTwiceGoesBackToWhatItWas;
var
  i: Integer;
begin
  G.Cells[1, 1] := 'first';
  G.BeginUpdate;
  try
    for i := 1 to 300 do G.Cells[1, 1] := IntToStr(i);
  finally
    G.EndUpdate;
  end;
  AssertEquals('every write is noted', 300, G.TopStep);
  G.Undo;
  AssertEquals('undone to the first', 'first', G.Cells[1, 1]);
end;

procedure TTyGridFillCostTest.TestAGroupInsideAnotherIsPartOfIt;
begin
  G.BeginUpdate;
  try
    FillRows(10);
    G.BeginUpdate;
    try
      G.Cells[0, 20] := 'inner';
    finally
      G.EndUpdate;
    end;
    AssertEquals('nothing is finished yet', 0, G.UndoCount);
    G.Cells[0, 21] := 'outer';
  finally
    G.EndUpdate;
  end;
  AssertEquals('one step', 1, G.UndoCount);
  AssertEquals('of both', 10 * Cols + 2, G.TopStep);
end;

procedure TTyGridFillCostTest.TestTheNextFillStartsEmpty;
begin
  G.BeginUpdate;
  FillRows(200);
  G.EndUpdate;
  G.BeginUpdate;
  G.Cells[3, 3] := 'only this';
  G.EndUpdate;
  AssertEquals('two steps', 2, G.UndoCount);
  AssertEquals('the second of one cell', 1, G.TopStep);
  G.Undo;
  AssertEquals('and only that is undone', '3:3', G.Cells[3, 3]);
  AssertEquals('the fill stays', '199:0', G.Cells[0, 199]);
end;

procedure TTyGridFillCostTest.TestNothingIsKeptAfterTheGroup;
begin
  G.BeginUpdate;
  FillRows(500);
  AssertTrue('in the group there is room for it', G.Room >= 500 * Cols);
  G.EndUpdate;
  AssertEquals('after it the room is given back', 0, G.Room);
end;

procedure TTyGridFillCostTest.TestClearUndoInAGroupDropsWhatItHeld;
begin
  G.BeginUpdate;
  FillRows(30);
  G.ClearUndo;
  G.Cells[0, 50] := 'after';
  G.EndUpdate;
  AssertEquals('only what came after it', 1, G.TopStep);
end;

procedure TTyGridFillCostTest.TestAFillTooLargeToKeepIsDroppedWhole;
var
  i: Integer;
begin
  G.Cells[0, 0] := 'a';
  G.BeginUpdate;
  try
    for i := 1 to 200001 do G.Cells[0, 1] := IntToStr(i);
    AssertEquals('the room is given back at once', 0, G.Room);
  finally
    G.EndUpdate;
  end;
  AssertFalse('neither half of it nor what came before can be undone', G.CanUndo);
  G.BeginUpdate;
  G.Cells[0, 2] := 'small';
  G.EndUpdate;
  AssertEquals('the next step is a step again', 1, G.TopStep);
end;

procedure TTyGridFillCostTest.TestAFillJustBelowThatIsKept;
var
  i: Integer;
begin
  { By what it holds, not by the room made for it, which is larger. }
  G.Cells[0, 1] := 'a';
  G.BeginUpdate;
  for i := 1 to 199999 do G.Cells[0, 1] := IntToStr(i);
  G.EndUpdate;
  AssertEquals('every write is kept', 199999, G.TopStep);
  G.Undo;
  AssertEquals('and undone', 'a', G.Cells[0, 1]);
end;

procedure TTyGridFillCostTest.TestAFillEndsWhatCouldBeRedone;
begin
  G.Cells[0, 0] := 'a';
  G.Undo;
  AssertTrue('there is something to redo', G.CanRedo);
  G.BeginUpdate;
  G.EndUpdate;
  AssertTrue('an empty group leaves it', G.CanRedo);
  G.BeginUpdate;
  FillRows(3);
  G.EndUpdate;
  AssertFalse('a fill does not', G.CanRedo);
end;

initialization
  RegisterTest(TTyGridFillCostTest);
end.
