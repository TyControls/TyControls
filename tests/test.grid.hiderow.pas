unit test.grid.hiderow;
{ #700: HideRow in a sorted grid. It threw the display order away, and the scroll bars had it built
  again at once: every row filtered and sorted for each row hidden. A hidden row is now taken out
  of the order as it stands. What hangs on the order -- places, tops, footer, ranges, selection,
  scroll range -- is compared with a grid that builds its order anew, over random work. }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Forms, Graphics, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Columns, tyControls.Grid, test.grid.support;

type
  { counts the cell texts the grid reads: sorting and filtering read them, taking a row out
    does not }
  THideGrid = class(TStateGrid)
  public
    Reads: Integer;
    function GetCellText(ACol, ARow: Integer): string; override;
    function Shown: string;
    function Render: TBGRABitmap;
  end;

  TTyGridHideRowTest = class(TTestCase)
  private
    FForm: TForm;
    G: THideGrid;
    FLowest: Integer;        { OnFilterRow lets rows through from this one on }
    procedure FromLowest(Sender: TObject; ARow: Integer; var AVisible: Boolean);
    procedure TallRow(Sender: TObject; ARow: Integer; var AHeight: Integer);
    procedure LevelOf(Sender: TObject; ARow: Integer; var ALevel: Integer);
    procedure ByColumnTwo(Sender: TObject; ACol, ARow1, ARow2: Integer; var AResult: Integer);
    function NewGrid(ARows: Integer): THideGrid;
    procedure CheckNoReads(const AWhat: string);
    procedure SamePicture(const AWhat: string; A, B: THideGrid);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestHidingARowReadsNoOther;
    procedure TestNorInsideBeginUpdate;
    procedure TestNorWithAFilter;
    procedure TestHidingAHiddenRowReadsNothing;
    procedure TestShowingAShownRowReadsNothing;
    procedure TestAnEditOfTheSortedColumnIsSortedInAsBefore;
    procedure TestSoIsAnEditOfAFilteredColumn;
    procedure TestSoIsClearCells;
    procedure TestAnEditElsewhereLeavesTheOrderAlone;
    procedure TestOnFilterRowIsAskedAgainAsBefore;
    procedure TestTakingOnFilterRowAwayShowsItsRowsAsBefore;
    procedure TestSettingOnFilterRowTakesEffectAsBefore;
    procedure TestAnEditMatchesTheValuesTicked;
    procedure TestAnEditThatOnCompareCellsReads;
    procedure TestTheLastRowsOut;
    procedure TestUndoAndRedo;
    procedure TestAsAnOrderBuiltAnew;
    procedure TestAsAnOrderBuiltAnewInGroups;
    procedure TestAsAnOrderBuiltAnewInATree;
  private
    procedure RandomWork(AKind: Integer);
  end;

implementation

function THideGrid.GetCellText(ACol, ARow: Integer): string;
begin
  Inc(Reads);
  Result := inherited GetCellText(ACol, ARow);
end;

function THideGrid.Shown: string;
var
  p: Integer;
begin
  Result := '';
  for p := 0 to DisplayRowCount - 1 do Result := Result + ' ' + IntToStr(DisplayToData(p));
end;

function THideGrid.Render: TBGRABitmap;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.SetSize(Width, Height);
    RenderTo(bmp.Canvas, Rect(0, 0, Width, Height), 96);
    Result := TBGRABitmap.Create(bmp);
  finally
    bmp.Free;
  end;
end;

procedure TTyGridHideRowTest.FromLowest(Sender: TObject; ARow: Integer; var AVisible: Boolean);
begin
  if ARow < FLowest then AVisible := False;
end;

procedure TTyGridHideRowTest.TallRow(Sender: TObject; ARow: Integer; var AHeight: Integer);
begin
  if ARow mod 5 = 0 then AHeight := AHeight + 7;
end;

procedure TTyGridHideRowTest.LevelOf(Sender: TObject; ARow: Integer; var ALevel: Integer);
begin
  if ARow mod 6 = 0 then ALevel := 0 else ALevel := 1 + Ord(ARow mod 6 > 3);
end;

procedure TTyGridHideRowTest.ByColumnTwo(Sender: TObject; ACol, ARow1, ARow2: Integer; var AResult: Integer);
begin
  AResult := CompareStr(G.Cells[2, ARow1], G.Cells[2, ARow2]);
end;

procedure TTyGridHideRowTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 500, 300);
  FLowest := 0;
end;

procedure TTyGridHideRowTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TTyGridHideRowTest.NewGrid(ARows: Integer): THideGrid;
var
  c, r: Integer;
begin
  Result := THideGrid.Create(FForm);
  Result.Parent := FForm;
  Result.Font.PixelsPerInch := 96;
  Result.SetBounds(0, 0, 420, 220);
  Result.ColCount := 4;
  Result.RowCount := ARows;
  for r := 0 to ARows - 1 do
  begin
    Result.Cells[0, r] := Format('%.4d', [(r * 7919) mod 10007]);
    Result.Cells[1, r] := Chr(Ord('a') + (r * 5) mod 7);
    Result.Cells[2, r] := IntToStr((r * 31) mod 100);
    Result.Cells[3, r] := 'row ' + IntToStr(r);
  end;
  for c := 0 to 3 do Result.ColWidths[c] := 90;
  Result.ClearUndo;
  Result.Reads := 0;
end;

procedure TTyGridHideRowTest.CheckNoReads(const AWhat: string);
begin
  AssertEquals(AWhat, 0, G.Reads);
end;

procedure TTyGridHideRowTest.TestHidingARowReadsNoOther;
var
  i: Integer;
begin
  G := NewGrid(300);
  G.SortByColumn(0, sdAscending);
  AssertEquals('all shown', 300, G.DisplayRowCount);
  G.Reads := 0;
  for i := 1 to 20 do
  begin
    G.HideRow(i * 7);
    AssertEquals('one row less', 300 - i, G.DisplayRowCount);
  end;
  CheckNoReads('cells read to hide twenty rows');
end;

procedure TTyGridHideRowTest.TestNorInsideBeginUpdate;
var
  i: Integer;
begin
  G := NewGrid(300);
  G.SortByColumn(0, sdDescending);
  AssertEquals('all shown', 300, G.DisplayRowCount);
  G.Reads := 0;
  G.BeginUpdate;
  try
    for i := 1 to 20 do G.HideRow(i * 7);
  finally
    G.EndUpdate;
  end;
  AssertEquals('twenty rows less', 280, G.DisplayRowCount);
  CheckNoReads('cells read to hide twenty rows in one go');
  AssertEquals('one step to undo', 1, G.UndoCount);
end;

procedure TTyGridHideRowTest.TestNorWithAFilter;
var
  was: Integer;
begin
  G := NewGrid(300);
  G.SetFilterText(1, 'c');
  was := G.DisplayRowCount;
  AssertTrue('the filter leaves some', (was > 10) and (was < 100));
  G.Reads := 0;
  G.HideRow(1);                           { filtered out as it is }
  AssertEquals('none less', was, G.DisplayRowCount);
  G.HideRow(6);                           { 'c' }
  AssertEquals('one less', was - 1, G.DisplayRowCount);
  CheckNoReads('cells read');
end;

procedure TTyGridHideRowTest.TestHidingAHiddenRowReadsNothing;
begin
  G := NewGrid(50);
  G.SortByColumn(0, sdAscending);
  G.HideRow(3);
  AssertEquals(49, G.DisplayRowCount);
  G.Reads := 0;
  G.HideRow(3);
  AssertEquals(49, G.DisplayRowCount);
  CheckNoReads('cells read for nothing');
end;

procedure TTyGridHideRowTest.TestShowingAShownRowReadsNothing;
begin
  G := NewGrid(50);
  G.SortByColumn(0, sdAscending);
  AssertEquals(50, G.DisplayRowCount);
  G.Reads := 0;
  G.UnHideRow(3);
  AssertEquals(50, G.DisplayRowCount);
  CheckNoReads('cells read for nothing');
end;

procedure TTyGridHideRowTest.TestAnEditOfTheSortedColumnIsSortedInAsBefore;
begin
  { an edit does not move its row; the next build of the order does, and hiding a row was one }
  G := NewGrid(6);
  G.Cells[0, 0] := 'a'; G.Cells[0, 1] := 'b'; G.Cells[0, 2] := 'c';
  G.Cells[0, 3] := 'd'; G.Cells[0, 4] := 'e'; G.Cells[0, 5] := 'f';
  G.SortByColumn(0, sdAscending);
  AssertEquals(' 0 1 2 3 4 5', G.Shown);
  G.Cells[0, 1] := 'z';
  AssertEquals('the row stays where it is', ' 0 1 2 3 4 5', G.Shown);
  G.HideRow(3);
  AssertEquals('and goes to its place now', ' 0 2 4 5 1', G.Shown);
  G.Reads := 0;
  G.HideRow(4);
  AssertEquals(' 0 2 5 1', G.Shown);
  CheckNoReads('the order holds again: cells read');
end;

procedure TTyGridHideRowTest.TestSoIsAnEditOfAFilteredColumn;
begin
  G := NewGrid(6);
  G.Cells[1, 0] := 'x'; G.Cells[1, 1] := 'x'; G.Cells[1, 2] := 'x';
  G.Cells[1, 3] := 'y'; G.Cells[1, 4] := 'y'; G.Cells[1, 5] := 'x';
  G.SetFilterText(1, 'x');
  AssertEquals(' 0 1 2 5', G.Shown);
  G.Cells[1, 1] := 'y';
  G.Cells[1, 4] := 'x';
  AssertEquals(' 0 1 2 5', G.Shown);
  G.HideRow(0);
  AssertEquals(' 2 4 5', G.Shown);
end;

procedure TTyGridHideRowTest.TestSoIsClearCells;
begin
  G := NewGrid(4);
  G.Cells[0, 0] := 'd'; G.Cells[0, 1] := 'c'; G.Cells[0, 2] := 'b'; G.Cells[0, 3] := 'a';
  G.SortByColumn(0, sdAscending);
  AssertEquals(' 3 2 1 0', G.Shown);
  G.ClearCells;
  AssertEquals(' 3 2 1 0', G.Shown);
  G.HideRow(1);
  AssertEquals('empty cells are equal: the data order', ' 0 2 3', G.Shown);
end;

procedure TTyGridHideRowTest.TestAnEditElsewhereLeavesTheOrderAlone;
begin
  { "mark the row as done and hide it", over and over }
  G := NewGrid(300);
  G.SortByColumn(0, sdAscending);
  AssertEquals(300, G.DisplayRowCount);
  G.Reads := 0;
  G.Cells[2, 10] := 'done';
  G.HideRow(10);
  AssertEquals(299, G.DisplayRowCount);
  CheckNoReads('cells read');
end;

procedure TTyGridHideRowTest.TestOnFilterRowIsAskedAgainAsBefore;
begin
  { what OnFilterRow goes by is the host's; the grid cannot see that it changed }
  G := NewGrid(8);
  G.OnFilterRow := @FromLowest;
  G.Reorder;
  AssertEquals(' 0 1 2 3 4 5 6 7', G.Shown);
  FLowest := 3;
  G.HideRow(6);
  AssertEquals(' 3 4 5 7', G.Shown);
  FLowest := 1;
  G.HideRow(6);
  AssertEquals('also when the row is hidden already', ' 1 2 3 4 5 7', G.Shown);
  FLowest := 0;
  G.UnHideRow(1);
  AssertEquals('or shown', ' 0 1 2 3 4 5 7', G.Shown);
end;

procedure TTyGridHideRowTest.TestTakingOnFilterRowAwayShowsItsRowsAsBefore;
begin
  G := NewGrid(8);
  FLowest := 3;
  G.OnFilterRow := @FromLowest;
  G.Reorder;
  AssertEquals(' 3 4 5 6 7', G.Shown);
  G.OnFilterRow := nil;
  G.HideRow(6);
  AssertEquals(' 0 1 2 3 4 5 7', G.Shown);
end;

procedure TTyGridHideRowTest.TestSettingOnFilterRowTakesEffectAsBefore;
begin
  G := NewGrid(8);
  AssertEquals(' 0 1 2 3 4 5 6 7', G.Shown);
  FLowest := 3;
  G.OnFilterRow := @FromLowest;
  G.HideRow(6);
  AssertEquals(' 3 4 5 7', G.Shown);
end;

procedure TTyGridHideRowTest.TestAnEditMatchesTheValuesTicked;
var
  L: TStringList;
begin
  G := NewGrid(6);
  G.Cells[1, 0] := 'x'; G.Cells[1, 1] := 'x'; G.Cells[1, 2] := 'x';
  G.Cells[1, 3] := 'y'; G.Cells[1, 4] := 'y'; G.Cells[1, 5] := 'x';
  L := TStringList.Create;
  try
    L.Add('x');
    G.SetColumnValueFilter(1, L);
  finally
    L.Free;
  end;
  AssertEquals(' 0 1 2 5', G.Shown);
  G.Cells[1, 1] := 'y';
  G.Cells[1, 4] := 'x';
  AssertEquals(' 0 1 2 5', G.Shown);
  G.HideRow(0);
  AssertEquals(' 2 4 5', G.Shown);
end;

procedure TTyGridHideRowTest.TestAnEditThatOnCompareCellsReads;
begin
  { sorted by column 0, and the host goes by column 2 }
  G := NewGrid(4);
  G.Cells[2, 0] := 'a'; G.Cells[2, 1] := 'b'; G.Cells[2, 2] := 'c'; G.Cells[2, 3] := 'd';
  G.OnCompareCells := @ByColumnTwo;
  G.SortByColumn(0, sdAscending);
  AssertEquals(' 0 1 2 3', G.Shown);
  G.Cells[2, 0] := 'z';
  G.HideRow(2);
  AssertEquals(' 1 3 0', G.Shown);
end;

procedure TTyGridHideRowTest.TestTheLastRowsOut;
begin
  G := NewGrid(3);
  G.SortByColumn(0, sdDescending);
  G.HideRow(1);
  G.HideRow(0);
  AssertEquals(' 2', G.Shown);
  AssertFalse('row 2 in place 0', G.PosOf(2) = 2);
  G.HideRow(2);
  AssertEquals('', G.Shown);
  AssertEquals(0, G.DisplayRowCount);
  AssertEquals(-1, G.PosOf(2));
  G.UnHideAllRows;
  AssertEquals(3, G.DisplayRowCount);
end;

procedure TTyGridHideRowTest.TestUndoAndRedo;
var
  before, after: string;
begin
  G := NewGrid(40);
  G.SortByColumn(1, sdAscending);
  before := G.Shown + LineEnding + G.Data;
  G.HideRow(12);
  G.HideRow(3);
  after := G.Shown + LineEnding + G.Data;
  G.Undo;
  G.Undo;
  AssertEquals('undone', '', FirstDifference(before, G.Shown + LineEnding + G.Data));
  G.Redo;
  G.Redo;
  AssertEquals('redone', '', FirstDifference(after, G.Shown + LineEnding + G.Data));
end;

procedure TTyGridHideRowTest.SamePicture(const AWhat: string; A, B: THideGrid);
var
  x, y: TBGRABitmap;
begin
  x := A.Render;
  y := B.Render;
  try
    AssertTrue(AWhat + ': the same picture', x.Equals(y));
  finally
    x.Free;
    y.Free;
  end;
end;

{ The same work done on two grids, one of which builds its order anew after a row was hidden. }
procedure TTyGridHideRowTest.RandomWork(AKind: Integer);
var
  A, B, X: THideGrid;
  round, step, op, r, c, i, k, n, s: Integer;
  hid: Boolean;
  what, t: string;
begin
  RandSeed := 700 + AKind;
  for round := 1 to 10 do
  begin
    A := NewGrid(30);
    B := NewGrid(30);
    for i := 0 to 1 do
    begin
      if i = 0 then X := A else X := B;
      X.ShowFooter := True;
      X.SetColumnAggregate(2, gagSum);
      X.SetColumnAggregate(3, gagCount);
      if Odd(round) then X.OnGetRowHeight := @TallRow;
      if round mod 3 = 0 then X.FixedRows := 2;
      case AKind of
        1: X.GroupByColumns([1]);
        2: begin
             X.OnGetNodeLevel := @LevelOf;
             X.TreeColumn := 0;
             X.TreeSubtotals := gtsFooter;
           end;
      end;
    end;
    for step := 1 to 45 do
    begin
      op := Random(20);
      r := Random(A.RowCount);
      c := Random(4);
      k := Random(6);
      n := 1 + Random(4);
      s := Random(1000);
      hid := op <= 7;
      what := Format('kind %d, round %d, step %d, op %d', [AKind, round, step, op]);
      for i := 0 to 1 do
      begin
        if i = 0 then X := A else X := B;
        case op of
          0..5: X.HideRow(r);
          6:    begin
                  X.BeginUpdate;
                  for k := 0 to 4 do X.HideRow((r + k * 3) mod X.RowCount);
                  X.EndUpdate;
                end;
          7:    begin
                  t := IntToStr(s);
                  X.BeginUpdate;
                  X.Cells[c, r] := t;
                  X.HideRow(r);
                  X.EndUpdate;
                end;
          8:    X.UnHideRow(r);
          9:    if k = 0 then X.UnHideAllRows;
          10, 11: X.Cells[c, r] := IntToStr(s);
          12:   if k = 0 then X.SortByColumn(-1, sdAscending) else X.SortByColumn(c, TTySortDirection(k mod 2));
          13:   X.AddSortColumn(c, TTySortDirection(k mod 2));
          14:   if k < 3 then X.SetFilterText(c, IntToStr(k)) else X.ClearFilters;
          15:   X.InsertRows(r, n);
          16:   if X.RowCount > 12 then X.DeleteRow(r);
          17:   if k < 4 then X.Undo else X.Redo;
          18:   X.MergeCells(c, r, n, 1 + k mod 3);
          19:   if k < 3 then X.RowHeights[r] := 15 + 3 * n else X.SelectRange(c, r, 3, X.RowCount - 1);
        end;
      end;
      if hid then B.Reorder;
      AssertEquals(what, '', FirstDifference(B.State, A.State));
      if step mod 15 = 0 then SamePicture(what, A, B);
    end;
    A.Free;
    B.Free;
  end;
end;

procedure TTyGridHideRowTest.TestAsAnOrderBuiltAnew;
begin
  RandomWork(0);
end;

procedure TTyGridHideRowTest.TestAsAnOrderBuiltAnewInGroups;
begin
  RandomWork(1);
end;

procedure TTyGridHideRowTest.TestAsAnOrderBuiltAnewInATree;
begin
  RandomWork(2);
end;

initialization
  RegisterTest(TTyGridHideRowTest);
end.
