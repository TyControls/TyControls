unit test.grid.merges;
{ #699: how a cell finds the merged range it lies in. A paint looked up every cell up and to the
  left of it, as far as the largest range reaches, in the grid's attributes, several times a cell.
  The ranges are now read once and a cell is looked up among them. Counted here, and compared with
  the plain search over random ranges, sorts, filters, hidden rows and moved columns. }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Forms, Graphics, fpcunit, testregistry, tyControls.Types, tyControls.Columns, tyControls.Grid;

type
  TMergeGrid = class(TTyStringGrid)
  public
    { lookups of cell attributes in one whole paint }
    function PaintLookups: Cardinal;
    function PosOf(ARow: Integer): Integer;
    function RowAt(APos: Integer): Integer;
    function PlaceOf(ACol: Integer): Integer;
    function OneRange(ACol1, ARow1, ACol2, ARow2: Integer): Boolean;
    function AnyRange: Boolean;
  end;

  TTyGridMergesTest = class(TTestCase)
  private
    FForm: TForm;
    G: TMergeGrid;
    FSpans: array of TRect;      { the ranges as they were set: Left, Top = the base; Right, Bottom = the spans }
    function NewGrid(ACols, ARows: Integer): TMergeGrid;
    procedure SetSpan(ACol, ARow, AColSpan, ARowSpan: Integer);
    function PlainSpan(ACol, ARow: Integer; out AColSpan, ARowSpan: Integer): Boolean;
    procedure PlainBase(ACol, ARow: Integer; out ABaseCol, ABaseRow: Integer);
    procedure CheckAll(const AWhat: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAPaintLooksUpNoMoreAttributesWithMergedCells;
    procedure TestNorWithRangesThatReachFar;
    procedure TestTheRangesAreFoundAsByAPlainSearch;
    procedure TestTheRangesFollowUndoAndRedo;
    procedure TestUndoOfARangeOnACellWithAnObject;
    procedure TestTheRangesFollowRowsThatComeAndGo;
    procedure TestTheRangesFollowAPhysicalSort;
    procedure TestARangeAcrossRowsThatWereTakenApart;
  end;

implementation

function TMergeGrid.PaintLookups: Cardinal;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.SetSize(Width, Height);
    Result := AttrLookups;
    RenderTo(bmp.Canvas, Rect(0, 0, Width, Height), 96);
    Result := AttrLookups - Result;
  finally
    bmp.Free;
  end;
end;

function TMergeGrid.PosOf(ARow: Integer): Integer;
begin
  Result := DataToDisplay(ARow);
end;

function TMergeGrid.RowAt(APos: Integer): Integer;
begin
  Result := DisplayToData(APos);
end;

function TMergeGrid.PlaceOf(ACol: Integer): Integer;
begin
  Result := ColumnPlace(ACol);
end;

function TMergeGrid.OneRange(ACol1, ARow1, ACol2, ARow2: Integer): Boolean;
begin
  Result := SameMergedCell(ACol1, ARow1, ACol2, ARow2);
end;

function TMergeGrid.AnyRange: Boolean;
begin
  Result := HasMergedCells;
end;

procedure TTyGridMergesTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 900, 640);
  SetLength(FSpans, 0);
end;

procedure TTyGridMergesTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TTyGridMergesTest.NewGrid(ACols, ARows: Integer): TMergeGrid;
var
  c, r: Integer;
begin
  Result := TMergeGrid.Create(FForm);
  Result.Parent := FForm;
  Result.Font.PixelsPerInch := 96;
  Result.SetBounds(0, 0, 860, 600);
  Result.ColCount := ACols;
  Result.RowCount := ARows;
  for r := 0 to ARows - 1 do
    for c := 0 to ACols - 1 do
      Result.Cells[c, r] := Format('%.4d', [(r * 7919 + c * 31) mod 10000]);
  Result.ClearUndo;
end;

procedure TTyGridMergesTest.TestAPaintLooksUpNoMoreAttributesWithMergedCells;
var
  i: Integer;
  plain, merged: Cardinal;
  P: TMergeGrid;
begin
  { the same cells have an attribute in both grids; in one of them it is a range of 2 x 2 }
  P := NewGrid(8, 200);
  G := NewGrid(8, 200);
  for i := 0 to 49 do
  begin
    P.CellTextColors[(i mod 4) * 2, i * 3] := TyRGB(1, 2, 3);
    G.CellTextColors[(i mod 4) * 2, i * 3] := TyRGB(1, 2, 3);
    G.MergeCells((i mod 4) * 2, i * 3, 2, 2);
  end;
  plain := P.PaintLookups;
  merged := G.PaintLookups;
  AssertTrue(Format('without ranges %d lookups', [plain]), plain > 0);
  AssertTrue(Format('without ranges %d lookups, with them %d', [plain, merged]), merged <= plain);
end;

procedure TTyGridMergesTest.TestNorWithRangesThatReachFar;
var
  plain, merged: Cardinal;
  P: TMergeGrid;
begin
  { a title across the columns and a label down the rows: how far a cell looked for its range
    was set by the widest one times the highest one, for every cell }
  P := NewGrid(8, 200);
  G := NewGrid(8, 200);
  P.CellTextColors[0, 0] := TyRGB(1, 2, 3);
  P.CellTextColors[0, 1] := TyRGB(1, 2, 3);
  G.CellTextColors[0, 0] := TyRGB(1, 2, 3);
  G.CellTextColors[0, 1] := TyRGB(1, 2, 3);
  G.MergeCells(0, 0, 8, 1);
  G.MergeCells(0, 1, 1, 150);
  plain := P.PaintLookups;
  merged := G.PaintLookups;
  AssertTrue(Format('without ranges %d lookups, with them %d', [plain, merged]), merged <= plain);
end;

{ --- the ranges against a plain search --- }

procedure TTyGridMergesTest.SetSpan(ACol, ARow, AColSpan, ARowSpan: Integer);
var
  i, n: Integer;
begin
  if ACol + AColSpan > G.ColCount then AColSpan := G.ColCount - ACol;
  if ARow + ARowSpan > G.RowCount then ARowSpan := G.RowCount - ARow;
  n := 0;
  for i := 0 to High(FSpans) do
    if (FSpans[i].Left <> ACol) or (FSpans[i].Top <> ARow) then
    begin
      FSpans[n] := FSpans[i];
      Inc(n);
    end;
  SetLength(FSpans, n);
  if (AColSpan > 1) or (ARowSpan > 1) then
  begin
    SetLength(FSpans, n + 1);
    FSpans[n] := Rect(ACol, ARow, AColSpan, ARowSpan);
  end;
end;

function TTyGridMergesTest.PlainSpan(ACol, ARow: Integer; out AColSpan, ARowSpan: Integer): Boolean;
var
  i, k: Integer;
begin
  AColSpan := 1;
  ARowSpan := 1;
  for i := 0 to High(FSpans) do
    if (FSpans[i].Left = ACol) and (FSpans[i].Top = ARow) then
    begin
      AColSpan := FSpans[i].Right;
      ARowSpan := FSpans[i].Bottom;
    end;
  { a range holds while its rows, and its columns, stand together on the screen in their order }
  if ARowSpan > 1 then
    for k := 0 to ARowSpan - 1 do
      if (G.PosOf(ARow) < 0) or (G.PosOf(ARow + k) <> G.PosOf(ARow) + k) then
      begin
        ARowSpan := 1;
        Break;
      end;
  if AColSpan > 1 then
    for k := 1 to AColSpan - 1 do
      if G.PlaceOf(ACol + k) <> G.PlaceOf(ACol) + k then
      begin
        AColSpan := 1;
        Break;
      end;
  Result := (AColSpan > 1) or (ARowSpan > 1);
end;

{ from the cell up through the rows shown, then the next column to the left: the first range that
  covers the cell is its own }
procedure TTyGridMergesTest.PlainBase(ACol, ARow: Integer; out ABaseCol, ABaseRow: Integer);
var
  c, p, r, cs, rs: Integer;
begin
  ABaseCol := ACol;
  ABaseRow := ARow;
  if G.PosOf(ARow) < 0 then Exit;
  for c := ACol downto 0 do
    for p := G.PosOf(ARow) downto 0 do
    begin
      r := G.RowAt(p);
      if r < 0 then Continue;
      if PlainSpan(c, r, cs, rs) and (ACol < c + cs) and (G.PosOf(ARow) < p + rs) then
      begin
        ABaseCol := c;
        ABaseRow := r;
        Exit;
      end;
    end;
end;

procedure TTyGridMergesTest.CheckAll(const AWhat: string);
var
  c, r, cs, rs, cs2, rs2, bc, br, bc2, br2, nc, nr: Integer;
  same: Boolean;
begin
  for r := 0 to G.RowCount - 1 do
    for c := 0 to G.ColCount - 1 do
    begin
      if G.CellSpan(c, r, cs, rs) <> PlainSpan(c, r, cs2, rs2) then
        Fail(Format('%s: cell %d, %d: is it the base of a range?', [AWhat, c, r]));
      if (cs <> cs2) or (rs <> rs2) then
        Fail(Format('%s: cell %d, %d spans %d x %d, should be %d x %d', [AWhat, c, r, cs, rs, cs2, rs2]));
      G.BaseCellOf(c, r, bc, br);
      PlainBase(c, r, bc2, br2);
      if (bc <> bc2) or (br <> br2) then
        Fail(Format('%s: cell %d, %d belongs to %d, %d, should be %d, %d', [AWhat, c, r, bc, br, bc2, br2]));
      { and with a neighbour, as the grid lines ask }
      nc := c + 1;
      nr := r;
      if Odd(c + r) then begin nc := c; nr := G.RowAt(G.PosOf(r) + 1); end;
      if (nc < G.ColCount) and (nr >= 0) and (G.PosOf(r) >= 0) then
      begin
        PlainBase(nc, nr, cs, rs);
        same := (cs = bc2) and (rs = br2) and PlainSpan(bc2, br2, cs2, rs2);
        if G.OneRange(c, r, nc, nr) <> same then
          Fail(Format('%s: cells %d, %d and %d, %d in one range?', [AWhat, c, r, nc, nr]));
      end;
    end;
end;

procedure TTyGridMergesTest.TestTheRangesAreFoundAsByAPlainSearch;
var
  i, round, c, r, cs, rs: Integer;
begin
  RandSeed := 699;
  for round := 1 to 20 do
  begin
    FreeAndNil(G);
    SetLength(FSpans, 0);
    G := NewGrid(7, 26);
    for i := 1 to 40 do
    begin
      c := Random(7);
      r := Random(26);
      cs := 1 + Random(3) * Random(3);
      rs := 1 + Random(4) * Random(4);
      case Random(12) of
        0..4: begin G.MergeCells(c, r, cs, rs); SetSpan(c, r, cs, rs); end;     { they may overlap }
        5:    begin G.UnmergeCells(c, r); SetSpan(c, r, 1, 1); end;
        6:    G.SortByColumn(c, sdAscending);
        7:    G.SortByColumn(-1, sdAscending);
        8:    if G.IsHiddenRow(r) then G.UnHideRow(r) else G.HideRow(r);
        9:    G.MoveColumn(c, Random(7));
        10:   if Odd(i) then G.SetFilterText(c, IntToStr(Random(10))) else G.ClearFilters;
        11:   if Random(4) = 0 then begin G.ClearMerges; SetLength(FSpans, 0); end
              else G.CellColors[c, r] := TyRGB(1, 2, 3);
      end;
      AssertEquals('any range at all', Length(FSpans) > 0, G.AnyRange);
      CheckAll(Format('round %d, step %d', [round, i]));
    end;
  end;
end;

procedure TTyGridMergesTest.TestTheRangesFollowUndoAndRedo;
begin
  G := NewGrid(5, 12);
  G.MergeCells(1, 2, 2, 3);
  SetSpan(1, 2, 2, 3);
  CheckAll('merged');
  G.MergeCells(0, 6, 4, 2);
  SetSpan(0, 6, 4, 2);
  CheckAll('a second range');
  G.Undo;
  SetSpan(0, 6, 1, 1);
  CheckAll('the second undone');
  G.Undo;
  SetSpan(1, 2, 1, 1);
  CheckAll('both undone');
  G.Redo;
  SetSpan(1, 2, 2, 3);
  CheckAll('the first redone');
  G.UnmergeCells(1, 2);
  SetSpan(1, 2, 1, 1);
  CheckAll('unmerged');
  G.Undo;
  SetSpan(1, 2, 2, 3);
  CheckAll('that undone');
end;

procedure TTyGridMergesTest.TestUndoOfARangeOnACellWithAnObject;
begin
  { the attributes stay for the object, and lose the range; another range is left, or nobody
    would look }
  G := NewGrid(5, 12);
  G.MergeCells(3, 8, 2, 2);
  SetSpan(3, 8, 2, 2);
  G.MergeCells(1, 2, 2, 3);
  SetSpan(1, 2, 2, 3);
  G.Objects[1, 2] := Self;
  CheckAll('merged');
  G.Undo;
  SetSpan(1, 2, 1, 1);
  CheckAll('undone');
  AssertSame('the object is still there', Self, G.Objects[1, 2]);
end;

procedure TTyGridMergesTest.TestTheRangesFollowRowsThatComeAndGo;
begin
  G := NewGrid(5, 12);
  G.MergeCells(1, 4, 2, 3);
  G.MergeCells(3, 0, 2, 2);
  SetSpan(1, 4, 2, 3);
  SetSpan(3, 0, 2, 2);
  CheckAll('merged');
  G.InsertRow(3);                       { above the first range, below the second }
  SetSpan(1, 4, 1, 1);
  SetSpan(1, 5, 2, 3);
  CheckAll('a row above');
  G.InsertRow(6);                       { inside it }
  SetSpan(1, 5, 2, 4);
  CheckAll('a row inside');
  G.DeleteRow(5);                       { its first row, and the range with it }
  SetSpan(1, 5, 1, 1);
  CheckAll('its first row gone');
  G.Undo;
  SetSpan(1, 5, 2, 4);
  CheckAll('undone');
  G.InsertColumn(0);
  SetSpan(1, 5, 1, 1);
  SetSpan(3, 0, 1, 1);
  SetSpan(2, 5, 2, 4);
  SetSpan(4, 0, 2, 2);
  CheckAll('a column in front');
  G.SwapRows(0, 9);
  SetSpan(4, 0, 1, 1);
  SetSpan(4, 9, 2, 2);
  CheckAll('two rows swapped');
end;

procedure TTyGridMergesTest.TestTheRangesFollowAPhysicalSort;
var
  r: Integer;
begin
  G := NewGrid(4, 10);
  for r := 0 to 9 do G.Cells[0, r] := IntToStr(9 - r);
  G.SortMode := gsmData;
  G.MergeCells(1, 2, 2, 1);
  SetSpan(1, 2, 2, 1);
  CheckAll('merged');
  G.SortByColumn(0, sdAscending);
  AssertEquals('the data moved', '0', G.Cells[0, 0]);
  SetSpan(1, 2, 1, 1);
  SetSpan(1, 7, 2, 1);
  CheckAll('sorted');
end;

procedure TTyGridMergesTest.TestARangeAcrossRowsThatWereTakenApart;
var
  cs, rs, bc, br: Integer;
begin
  G := NewGrid(4, 10);
  G.MergeCells(0, 2, 2, 3);
  AssertTrue(G.CellSpan(0, 2, cs, rs));
  AssertEquals('three rows', 3, rs);
  G.HideRow(3);
  AssertTrue(G.CellSpan(0, 2, cs, rs));
  AssertEquals('its rows no longer stand together', 1, rs);
  AssertEquals('its columns do', 2, cs);
  G.BaseCellOf(1, 4, bc, br);
  AssertEquals('a row of it is by itself', 4, br);
  G.UnHideRow(3);
  AssertTrue(G.CellSpan(0, 2, cs, rs));
  AssertEquals('and together again', 3, rs);
  G.BaseCellOf(1, 4, bc, br);
  AssertEquals(2, br);
end;

initialization
  RegisterTest(TTyGridMergesTest);
end.
