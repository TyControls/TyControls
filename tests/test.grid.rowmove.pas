unit test.grid.rowmove;
{ #697: rows and columns that come and go in a string grid. Everything kept for a row goes with it
  as one piece -- cells, attributes, objects, height, hidden mark, tree marks -- and so does the
  undo of it. Compared with a plain model, and with what the grid held before, over random work. }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Math, StdCtrls, Controls, Forms, Graphics, fpcunit, testregistry,
  tyControls.Types, tyControls.Columns, tyControls.Grid, test.grid.support;

type
  TMoveGrid = class(TStateGrid)
  public
    Updates: Integer;
    procedure UpdateScrollBars; override;
    function EditorText: string;
    function AnyRange: Boolean;
  end;

  TTyGridRowMoveTest = class(TTestCase)
  private
    FForm: TForm;
    G: TMoveGrid;
    function NewGrid(ACols, ARows: Integer; AFill: Boolean = True): TMoveGrid;
    procedure RandomStep(ATree: Boolean; ADepth: Integer);
    procedure UndoAll(ATree: Boolean; ASeed: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestARowThatComesIsAFewEntriesToUndo;
    procedure TestARowThatGoesIsAFewEntriesToUndo;
    procedure TestRowsOfTheirOwnHeightMoveAtOnce;
    procedure TestAColumnThatComesIsAFewEntriesToUndo;
    procedure TestAnEmptyGridIsSmall;
    procedure TestAFarCellIsSmall;
    procedure TestTheGridAgainstAModel;
    procedure TestUndoAndRedoOfRandomWork;
    procedure TestUndoAndRedoOfRandomWorkInATree;
    procedure TestUndoBringsTheWholeRowBack;
    procedure TestObjectsGoWithTheirRowsOnUndo;
    procedure TestUndoOfTheLastRowsHeightAndMark;
    procedure TestSeveralRowsKeepWhatTheLastRowsHave;
    procedure TestTheScrollRangeFollowsAnUndo;
    procedure TestASortedGridStaysSortedAfterAnUndo;
    procedure TestRowsThatHoldTooMuchAreNotKept;
    procedure TestRowsJustBelowThatAre;
    procedure TestManyEmptyRowsAreKept;
    procedure TestTheOpenEditorShowsTheRowThatCameUnderIt;
    procedure TestUndoAfterCodeTookTheColumnsAway;
    procedure TestModifiedAfterAColumnCame;
    procedure TestRowsKeptPastTheEndMoveToo;
    procedure TestTheAttributeStoreByItself;
  end;

implementation

procedure TMoveGrid.UpdateScrollBars;
begin
  Inc(Updates);
  inherited UpdateScrollBars;
end;

function TMoveGrid.EditorText: string;
begin
  Result := InlineEditor.Text;
end;

function TMoveGrid.AnyRange: Boolean;
begin
  Result := HasMergedCells;
end;

procedure TTyGridRowMoveTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 500, 300);
end;

procedure TTyGridRowMoveTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TTyGridRowMoveTest.NewGrid(ACols, ARows: Integer; AFill: Boolean): TMoveGrid;
var
  c, r: Integer;
begin
  Result := TMoveGrid.Create(FForm);
  Result.Parent := FForm;
  Result.Font.PixelsPerInch := 96;
  Result.SetBounds(0, 0, 420, 220);
  Result.ColCount := ACols;
  Result.RowCount := ARows;
  if AFill then
    for r := 0 to ARows - 1 do
      for c := 0 to ACols - 1 do Result.Cells[c, r] := Format('%d:%d', [r mod 5, r * 100 + c]);
  Result.ClearUndo;
  Result.Modified := False;
end;

{ --- what it costs --- }

procedure TTyGridRowMoveTest.TestARowThatComesIsAFewEntriesToUndo;
begin
  G := NewGrid(8, 300);
  G.InsertRow(1);
  AssertTrue(Format('%d entries', [G.TopStep]), G.TopStep <= 3);
  G.InsertRows(1, 10);
  AssertTrue(Format('%d entries for ten rows', [G.TopStep]), G.TopStep <= 12);
end;

procedure TTyGridRowMoveTest.TestARowThatGoesIsAFewEntriesToUndo;
begin
  G := NewGrid(8, 300);
  G.DeleteRow(1);
  AssertTrue(Format('%d entries', [G.TopStep]), G.TopStep <= 3);
  G.RemoveRows(1, 10);
  AssertTrue(Format('%d entries for ten rows', [G.TopStep]), G.TopStep <= 12);
end;

procedure TTyGridRowMoveTest.TestRowsOfTheirOwnHeightMoveAtOnce;
var
  r: Integer;
begin
  { each height was cleared and written again, and each write set the scroll bars }
  G := NewGrid(2, 100);
  for r := 0 to 99 do G.RowHeights[r] := 20 + r mod 7;
  for r := 10 to 40 do G.HideRow(r);
  G.ClearUndo;
  G.Updates := 0;
  G.InsertRow(1);
  AssertTrue(Format('%d entries', [G.TopStep]), G.TopStep <= 3);
  AssertTrue(Format('the scroll bars were set %d times', [G.Updates]), G.Updates <= 4);
  AssertEquals(0, G.RowHeights[1]);
  AssertEquals(21, G.RowHeights[2]);
  AssertEquals(20 + 99 mod 7, G.RowHeights[100]);
  AssertFalse(G.IsHiddenRow(10));
  AssertTrue(G.IsHiddenRow(41));
end;

procedure TTyGridRowMoveTest.TestAColumnThatComesIsAFewEntriesToUndo;
begin
  G := NewGrid(8, 300);
  G.InsertColumn(1);
  AssertTrue(Format('%d entries', [G.TopStep]), G.TopStep <= 3);
  G.DeleteColumn(1);
  AssertTrue(Format('%d entries for an empty column that goes', [G.TopStep]), G.TopStep <= 3);
  G.DeleteColumn(1);
  AssertTrue(Format('%d entries for a full one', [G.TopStep]), G.TopStep <= 303);
end;

procedure TTyGridRowMoveTest.TestAnEmptyGridIsSmall;
var
  was: PtrUInt;
begin
  NewGrid(1, 1).Free;                      { what is made once for all grids }
  was := GetHeapStatus.TotalAllocated;
  G := TMoveGrid.Create(FForm);
  AssertTrue(Format('%d bytes', [GetHeapStatus.TotalAllocated - was]),
    GetHeapStatus.TotalAllocated - was < 600000);
end;

procedure TTyGridRowMoveTest.TestAFarCellIsSmall;
var
  was: PtrUInt;
  i: Integer;
begin
  G := NewGrid(3, 2000000, False);
  G.UndoLimit := 0;
  was := GetHeapStatus.TotalAllocated;
  for i := 0 to 9 do G.Cells[i mod 3, i * 200000] := 'x' + IntToStr(i);
  AssertTrue(Format('ten cells take %d bytes', [Int64(GetHeapStatus.TotalAllocated) - Int64(was)]),
    Int64(GetHeapStatus.TotalAllocated) - Int64(was) < 8192);
  G.InsertRow(1);
  AssertEquals('x0', G.Cells[0, 0]);
  AssertEquals('x9', G.Cells[0, 1800001]);
end;

{ --- against a model --- }

procedure TTyGridRowMoveTest.TestTheGridAgainstAModel;
const
  NC = 12;
  NR = 60;
var
  tx: array[0..NC, 0..NR] of string;
  bg: array[0..NC, 0..NR] of TTyColor;
  ob: array[0..NC, 0..NR] of TObject;
  ht: array[0..NR] of Integer;
  hd: array[0..NR] of Boolean;
  step, c, r, n, x, y, cols, rows: Integer;
  what: string;

  procedure MoveRows(AFrom, ADelta: Integer);
  var
    a, b: Integer;
  begin
    if ADelta > 0 then
      for b := NR downto AFrom + 1 do
      begin
        for a := 0 to NC do begin tx[a, b] := tx[a, b - 1]; bg[a, b] := bg[a, b - 1]; ob[a, b] := ob[a, b - 1]; end;
        ht[b] := ht[b - 1];
        hd[b] := hd[b - 1];
      end
    else
      for b := AFrom to NR - 1 do
      begin
        for a := 0 to NC do begin tx[a, b] := tx[a, b + 1]; bg[a, b] := bg[a, b + 1]; ob[a, b] := ob[a, b + 1]; end;
        ht[b] := ht[b + 1];
        hd[b] := hd[b + 1];
      end;
    if ADelta > 0 then b := AFrom else b := NR;
    for a := 0 to NC do begin tx[a, b] := ''; bg[a, b] := 0; ob[a, b] := nil; end;
    ht[b] := 0;
    hd[b] := False;
  end;

  procedure MoveCols(AFrom, ADelta: Integer);
  var
    a, b: Integer;
  begin
    for b := 0 to NR do
    begin
      if ADelta > 0 then
        for a := NC downto AFrom + 1 do begin tx[a, b] := tx[a - 1, b]; bg[a, b] := bg[a - 1, b]; ob[a, b] := ob[a - 1, b]; end
      else
        for a := AFrom to NC - 1 do begin tx[a, b] := tx[a + 1, b]; bg[a, b] := bg[a + 1, b]; ob[a, b] := ob[a + 1, b]; end;
      if ADelta > 0 then a := AFrom else a := NC;
      tx[a, b] := ''; bg[a, b] := 0; ob[a, b] := nil;
    end;
  end;

begin
  RandSeed := 6971;
  G := NewGrid(5, 20, False);
  G.UndoLimit := 3;
  cols := 5;
  rows := 20;
  for y := 0 to NR do
  begin
    for x := 0 to NC do begin bg[x, y] := 0; ob[x, y] := nil; end;
    ht[y] := 0;
    hd[y] := False;
  end;
  for step := 1 to 900 do
  begin
    c := Random(cols);
    r := Random(rows);
    n := 1 + Random(3);
    what := Format('step %d', [step]);
    case Random(16) of
      0..4:  begin tx[c, r] := IntToStr(step * Random(3)); if tx[c, r] = '0' then tx[c, r] := ''; G.Cells[c, r] := tx[c, r]; end;
      5:     begin bg[c, r] := TTyColor($FF000000 or Cardinal(step)); G.CellColors[c, r] := bg[c, r]; end;
      6:     begin ob[c, r] := G; G.Objects[c, r] := G; end;
      7:     begin ht[r] := 15 + n; G.RowHeights[r] := ht[r]; end;
      8:     begin hd[r] := not hd[r]; if hd[r] then G.HideRow(r) else G.UnHideRow(r); end;
      9, 10: if rows + n < NR - 5 then
             begin
               G.InsertRows(r, n);
               for x := 1 to n do MoveRows(r, 1);
               Inc(rows, n);
             end;
      11, 12: if rows > 8 then
             begin
               if r + n > rows then n := rows - r;
               G.RemoveRows(r, n);
               for x := 1 to n do MoveRows(r, -1);
               Dec(rows, n);
             end;
      13:    if cols < NC - 2 then begin G.InsertColumn(c); MoveCols(c, 1); Inc(cols); end;
      14:    if cols > 3 then begin G.DeleteColumn(c); MoveCols(c, -1); Dec(cols); end;
      15:    if rows > 1 then
             begin
               n := (r + n) mod rows;
               if n <> r then
               begin
                 { the row r and the row n change places }
                 G.SwapRows(r, n);
                 for x := 0 to NC do
                 begin
                   tx[x, NR] := tx[x, r]; tx[x, r] := tx[x, n]; tx[x, n] := tx[x, NR]; tx[x, NR] := '';
                   bg[x, NR] := bg[x, r]; bg[x, r] := bg[x, n]; bg[x, n] := bg[x, NR]; bg[x, NR] := 0;
                   ob[x, NR] := ob[x, r]; ob[x, r] := ob[x, n]; ob[x, n] := ob[x, NR]; ob[x, NR] := nil;
                 end;
                 y := ht[r]; ht[r] := ht[n]; ht[n] := y;
                 hd[NR] := hd[r]; hd[r] := hd[n]; hd[n] := hd[NR]; hd[NR] := False;
               end;
             end;
    end;
    AssertEquals(what, cols, G.ColCount);
    AssertEquals(what, rows, G.RowCount);
    n := 0;
    for y := 0 to rows - 1 do
    begin
      for x := 0 to cols - 1 do
      begin
        if G.Cells[x, y] <> tx[x, y] then Fail(Format('%s: cell %d, %d', [what, x, y]));
        if G.CellColors[x, y] <> bg[x, y] then Fail(Format('%s: colour of %d, %d', [what, x, y]));
        if G.Objects[x, y] <> ob[x, y] then Fail(Format('%s: object of %d, %d', [what, x, y]));
        if tx[x, y] <> '' then Inc(n);
      end;
      if G.RowHeights[y] <> ht[y] then Fail(Format('%s: height of row %d', [what, y]));
      if G.IsHiddenRow(y) <> hd[y] then Fail(Format('%s: row %d hidden', [what, y]));
    end;
    AssertEquals(what + ': cells kept', n, G.StoredCellCount);
  end;
end;

{ --- undo --- }

procedure TTyGridRowMoveTest.RandomStep(ATree: Boolean; ADepth: Integer);
var
  c, r, n, i: Integer;
begin
  c := Random(G.ColCount);
  { a tree is made of the first two columns; its shape stays }
  if ATree then c := 2 + c mod 3;
  r := Random(G.RowCount);
  n := 1 + Random(3);
  case Random(24 - 2 * Ord(ADepth > 0)) of
    0..3:   G.Cells[c, r] := IntToStr(Random(5)) + ':' + IntToStr(Random(1000));
    4:      G.Cells[c, r] := '';
    5:      G.CellColors[c, r] := TTyColor($FF000000 or Cardinal(Random(9999) + 1));
    6:      G.CellReadOnly[c, r] := not G.CellReadOnly[c, r];
    7:      G.CellComment[c, r] := Chr(Ord('a') + Random(20));
    8, 9:   G.MergeCells(c, r, 1 + Random(3), n);
    10:     G.RowHeights[r] := 15 + Random(20);
    11:     if G.IsHiddenRow(r) then G.UnHideRow(r) else G.HideRow(r);
    12, 13: if G.RowCount < 40 then G.InsertRow(r);
    14:     if G.RowCount < 40 then G.InsertRows(r, n);
    15, 16: if G.RowCount > 6 then G.DeleteRow(r);
    17:     if G.RowCount > 9 then G.RemoveRows(r, n);
    18:     if (G.ColCount < 8) and not ATree then G.InsertColumn(c);
    19:     if (G.ColCount > 3) and not ATree then G.DeleteColumn(c);
    20:     G.MoveRow(r, Random(G.RowCount));
    21:     if (Random(4) = 0) and not ATree then G.ClearCells else G.RowCount := Max(5, G.RowCount + Random(7) - 3);
    22, 23: begin
              { several of them as one step }
              G.BeginUpdate;
              try
                for i := 1 to 2 + Random(5) do RandomStep(ATree, ADepth + 1);
              finally
                G.EndUpdate;
              end;
            end;
  end;
end;

procedure TTyGridRowMoveTest.UndoAll(ATree: Boolean; ASeed: Integer);
var
  states: array of string;
  i, n, round, was: Integer;
begin
  RandSeed := ASeed;
  for round := 1 to 12 do
  begin
    FreeAndNil(G);
    G := NewGrid(5, 14);
    G.UndoLimit := 1000;
    if ATree then
    begin
      { row r is under row r div 3 }
      for i := 0 to 13 do
      begin
        G.Cells[0, i] := IntToStr(i + 1);
        if i > 0 then G.Cells[1, i] := IntToStr(i div 3 + 1) else G.Cells[1, i] := '';
      end;
      G.TreeKeyColumn := 0;
      G.TreeParentColumn := 1;
      G.TreeColumn := 0;
      G.TreeCheckBoxes := True;
      for i := 0 to 5 do
      begin
        G.ToggleNode(Random(5));
        G.NodeChecked[Random(14)] := True;
      end;
      G.ClearUndo;
    end;
    SetLength(states, 1);
    states[0] := G.Data;
    n := 0;
    for i := 1 to 40 do
    begin
      was := G.UndoCount;
      RandomStep(ATree, 0);
      if G.UndoCount = was then Continue;
      AssertEquals('one step to undo', was + 1, G.UndoCount);
      Inc(n);
      SetLength(states, n + 1);
      states[n] := G.Data;
    end;
    for i := n - 1 downto 0 do
    begin
      G.Undo;
      AssertEquals(Format('round %d, step %d undone', [round, i + 1]), '', FirstDifference(states[i], G.Data));
    end;
    AssertFalse(G.CanUndo);
    for i := 1 to n do
    begin
      G.Redo;
      AssertEquals(Format('round %d, step %d redone', [round, i]), '', FirstDifference(states[i], G.Data));
    end;
    { and to and fro }
    for i := 1 to 30 do
      if Odd(Random(100)) then
      begin
        if G.CanUndo then begin G.Undo; Dec(n); end;
        AssertEquals(Format('round %d, back at %d', [round, n]), '', FirstDifference(states[n], G.Data));
      end
      else
      begin
        if G.CanRedo then begin G.Redo; Inc(n); end;
        AssertEquals(Format('round %d, on at %d', [round, n]), '', FirstDifference(states[n], G.Data));
      end;
  end;
end;

procedure TTyGridRowMoveTest.TestUndoAndRedoOfRandomWork;
begin
  UndoAll(False, 6972);
end;

procedure TTyGridRowMoveTest.TestUndoAndRedoOfRandomWorkInATree;
begin
  UndoAll(True, 6973);
end;

procedure TTyGridRowMoveTest.TestUndoBringsTheWholeRowBack;
var
  cs, rs: Integer;
  before: string;
begin
  G := NewGrid(4, 10);
  G.Cells[2, 3] := '';
  G.CellColors[1, 3] := TyRGB(9, 8, 7);
  G.CellComment[2, 3] := 'note';
  G.CellFontStyles[0, 3] := [fsBold];
  G.MergeCells(0, 3, 2, 1);
  G.RowHeights[3] := 44;
  G.HideRow(3);
  G.ClearUndo;
  before := G.State;
  G.DeleteRow(3);
  AssertFalse('the range went with its row', G.CellSpan(0, 3, cs, rs));
  AssertFalse('and there is no other', G.AnyRange);
  AssertEquals(0, G.RowHeights[3]);
  AssertFalse(G.IsHiddenRow(3));
  G.Undo;
  AssertEquals('', FirstDifference(before, G.State));
  AssertEquals('note', G.CellComment[2, 3]);
  AssertEquals(44, G.RowHeights[3]);
  AssertTrue(G.IsHiddenRow(3));
  G.UnHideRow(3);
  AssertTrue(G.AnyRange);
  G.DeleteColumn(0);
  AssertFalse('nor when it went with its column', G.AnyRange);
  G.Undo;
  AssertTrue(G.CellSpan(0, 3, cs, rs));
end;

procedure TTyGridRowMoveTest.TestObjectsGoWithTheirRowsOnUndo;
begin
  { an object is the host's and is not kept by the undo: the row that went comes back without
    its own. Those of the rows that moved go back with their rows. }
  G := NewGrid(2, 5);
  G.Objects[0, 1] := FForm;
  G.Objects[1, 3] := G;
  G.DeleteRow(1);
  AssertSame(G, G.Objects[1, 2]);
  G.Undo;
  AssertTrue('not the one of the row that went', G.Objects[0, 1] = nil);
  AssertSame('with its row', G, G.Objects[1, 3]);
  AssertTrue(G.Objects[1, 2] = nil);
  AssertEquals('an empty slot is not kept', 1, G.StoredCellAttrCount);
  G.InsertRow(0);
  AssertSame(G, G.Objects[1, 4]);
  G.Undo;
  AssertSame('with its row', G, G.Objects[1, 3]);
  G.Redo;
  AssertSame('with its row', G, G.Objects[1, 4]);
end;

procedure TTyGridRowMoveTest.TestUndoOfTheLastRowsHeightAndMark;
begin
  { the row count goes back before the rows do: what the last row has is past the end then }
  G := NewGrid(2, 6);
  G.RowHeights[5] := 50;
  G.HideRow(5);
  G.InsertRow(2);
  AssertEquals(50, G.RowHeights[6]);
  G.Undo;
  AssertEquals(50, G.RowHeights[5]);
  AssertTrue(G.IsHiddenRow(5));
  G.RowCount := 9;
  AssertEquals('nothing is left past the end', 0, G.RowHeights[6]);
  AssertFalse(G.IsHiddenRow(6));
end;

procedure TTyGridRowMoveTest.TestSeveralRowsKeepWhatTheLastRowsHave;
begin
  { rows that come in one after the other push the last ones past the old end }
  G := NewGrid(2, 6);
  G.RowHeights[5] := 50;
  G.HideRow(4);
  G.InsertRows(0, 4);
  AssertEquals(50, G.RowHeights[9]);
  AssertTrue(G.IsHiddenRow(8));
  G.Undo;
  AssertEquals(50, G.RowHeights[5]);
  AssertTrue(G.IsHiddenRow(4));
end;

procedure TTyGridRowMoveTest.TestTheScrollRangeFollowsAnUndo;
var
  before, after: string;
begin
  G := NewGrid(3, 60);
  before := G.State;
  G.HideRow(3);
  after := G.State;
  G.Undo;
  AssertEquals('a hidden row back', '', FirstDifference(before, G.State));
  G.Redo;
  AssertEquals('and hidden again', '', FirstDifference(after, G.State));
  G.Undo;
  G.RowHeights[2] := 90;
  after := G.State;
  G.DeleteRow(2);
  G.Undo;
  AssertEquals('a tall row back', '', FirstDifference(after, G.State));
end;

procedure TTyGridRowMoveTest.TestASortedGridStaysSortedAfterAnUndo;
var
  shown: string;
begin
  { a height that is written while the rows are still on their way has the order built then }
  G := NewGrid(3, 40);
  G.RowHeights[20] := 30;
  G.SortByColumn(1, sdDescending);
  G.InsertRows(3, 3);
  G.Undo;
  shown := G.State;
  G.Reorder;
  AssertEquals('an insert undone', '', FirstDifference(G.State, shown));
  G.RemoveRows(5, 2);
  G.Undo;
  shown := G.State;
  G.Reorder;
  AssertEquals('a delete undone', '', FirstDifference(G.State, shown));
end;

procedure TTyGridRowMoveTest.TestRowsThatHoldTooMuchAreNotKept;
var
  r, c: Integer;
begin
  { a step holds 200,000 cells at the most, whatever the number of its entries }
  G := NewGrid(16, 13000, False);
  G.UndoLimit := 0;
  for r := 0 to 12999 do
    for c := 0 to 15 do G.Cells[c, r] := 'x';
  G.UndoLimit := 100;
  G.Cells[0, 12999] := 'before';
  AssertEquals(1, G.UndoCount);
  G.RemoveRows(0, 12800);
  AssertEquals('rows left', 200, G.RowCount);
  AssertFalse('204,800 cells: dropped whole, and what was before it', G.CanUndo);
  AssertEquals('before', G.Cells[0, 199]);
end;

procedure TTyGridRowMoveTest.TestRowsJustBelowThatAre;
var
  r, c: Integer;
begin
  G := NewGrid(16, 13000, False);
  G.UndoLimit := 0;
  for r := 0 to 12999 do
    for c := 0 to 15 do G.Cells[c, r] := 'x';
  G.UndoLimit := 100;
  G.RemoveRows(0, 12400);                  { 198,400 cells }
  AssertTrue(G.CanUndo);
  G.Undo;
  AssertEquals(13000, G.RowCount);
  AssertEquals(208000, G.StoredCellCount);
  AssertEquals('x', G.Cells[15, 0]);
end;

procedure TTyGridRowMoveTest.TestManyEmptyRowsAreKept;
begin
  G := NewGrid(2, 10);
  G.InsertRows(3, 150000);
  AssertTrue(G.CanUndo);
  AssertEquals('3:300', G.Cells[0, 150003]);
  G.Undo;
  AssertEquals(10, G.RowCount);
  AssertEquals('3:300', G.Cells[0, 3]);
end;

procedure TTyGridRowMoveTest.TestTheOpenEditorShowsTheRowThatCameUnderIt;
begin
  G := NewGrid(2, 8);
  G.InsertRow(1);
  G.MoveCursor(0, 4);
  AssertTrue(G.BeginEdit(0, 4));
  AssertEquals('3:300', G.EditorText);
  G.Undo;
  AssertEquals('the row under the editor is the one after it', '4:400', G.Cells[0, 4]);
  if G.EditorMode then
    AssertEquals('and the editor shows it', '4:400', G.EditorText);
  G.EndEdit(True);
  AssertEquals('4:400', G.Cells[0, 4]);
  AssertEquals('3:300', G.Cells[0, 3]);
end;

procedure TTyGridRowMoveTest.TestUndoAfterCodeTookTheColumnsAway;
var
  i: Integer;
begin
  { the columns a program removes itself are not on the undo stack; the cells are kept, and
    undoing what came before must find them where they were }
  G := NewGrid(5, 4);
  G.DeleteColumn(1);
  G.Header.Columns.Clear;
  G.Undo;
  while G.Header.Columns.Count > 0 do G.Header.Columns.Delete(0);
  for i := 0 to 4 do G.Header.Columns.Add;
  AssertEquals('0:0', G.Cells[0, 0]);
  AssertEquals('0:1', G.Cells[1, 0]);
  AssertEquals('0:2', G.Cells[2, 0]);
  AssertEquals('3:304', G.Cells[4, 3]);
  G.ClearUndo;
  G.InsertColumn(2);
  AssertEquals('0:2', G.Cells[3, 0]);
  G.Header.Columns.Clear;
  G.Undo;
  while G.Header.Columns.Count > 0 do G.Header.Columns.Delete(0);
  for i := 0 to 4 do G.Header.Columns.Add;
  AssertEquals('0:2', G.Cells[2, 0]);
  AssertEquals('3:304', G.Cells[4, 3]);
end;

procedure TTyGridRowMoveTest.TestModifiedAfterAColumnCame;
begin
  G := NewGrid(3, 4, False);
  G.InsertColumn(0);
  AssertFalse('no cell moved', G.Modified);
  G := NewGrid(3, 4);
  G.InsertColumn(3);
  AssertFalse('nor behind the last', G.Modified);
  G.InsertColumn(1);
  AssertTrue('cells moved', G.Modified);
  G.Modified := False;
  G.DeleteColumn(1);
  AssertTrue('and back', G.Modified);
  G.Modified := False;
  G.InsertRow(4);
  AssertTrue('a row', G.Modified);
end;

procedure TTyGridRowMoveTest.TestRowsKeptPastTheEndMoveToo;
begin
  { cells past a row count that shrank stay, as they always did, and a row that comes in at
    the end is an empty one }
  G := NewGrid(2, 6);
  G.RowCount := 4;
  G.InsertRow(4);
  AssertEquals('', G.Cells[0, 4]);
  G.RowCount := 7;
  AssertEquals('4:400', G.Cells[0, 5]);
  AssertEquals('0:500', G.Cells[0, 6]);
end;

procedure TTyGridRowMoveTest.TestTheAttributeStoreByItself;
var
  S: TTyGridCellAttrStore;
  keys: TStringList;
begin
  { made without a grid, and asked by the texts that name a cell }
  S := TTyGridCellAttrStore.Create;
  keys := TStringList.Create;
  try
    AssertTrue(S.IsEmpty);
    AssertTrue(S.Find('2:3') = nil);
    S.Ensure('2:3').Comment := 'x';
    S.Ensure('0:10').ReadOnly := True;
    AssertEquals('x', S.Find(2, 3).Comment);
    S.MoveEntry('2:3', '1:12');
    AssertTrue(S.Find('2:3') = nil);
    AssertEquals('x', S.Find('1:12').Comment);
    S.SnapshotKeys(keys);
    AssertEquals('by row', '0:10,1:12', keys.CommaText);
    S.Mutate('0:10').ReadOnly := False;
    S.DropIfDefault('0:10');
    AssertEquals(1, S.Count);
    AssertTrue('no cell', S.Find('x') = nil);
    S.Clear;
    AssertTrue(S.IsEmpty);
    S.SnapshotKeys(keys);
    AssertEquals(0, keys.Count);
  finally
    keys.Free;
    S.Free;
  end;
end;

initialization
  RegisterTest(TTyGridRowMoveTest);
end.
