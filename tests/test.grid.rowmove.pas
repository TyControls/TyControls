unit test.grid.rowmove;
{ What goes along when rows come, go and come back by an undo: the heights and hidden marks kept by
  row, the range of the scroll bars. }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Forms, fpcunit, testregistry, tyControls.Types, tyControls.Columns, tyControls.Grid;

type
  TMoveGrid = class(TTyStringGrid)
  public
    function VRange: Integer;
    function HRange: Integer;
  end;

  TTyGridRowMoveTest = class(TTestCase)
  private
    FForm: TForm;
    G: TMoveGrid;
    function NewGrid(ACols, ARows: Integer): TMoveGrid;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestSeveralRowsKeepWhatTheLastRowsHave;
    procedure TestTheScrollRangeFollowsAnUndo;
    procedure TestTheScrollRangeFollowsAnUndoneColumn;
  end;

implementation

function TMoveGrid.VRange: Integer;
begin
  Result := VScrollBar.Max;
end;

function TMoveGrid.HRange: Integer;
begin
  Result := HScrollBar.Max;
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

function TTyGridRowMoveTest.NewGrid(ACols, ARows: Integer): TMoveGrid;
var
  c, r: Integer;
begin
  Result := TMoveGrid.Create(FForm);
  Result.Parent := FForm;
  Result.Font.PixelsPerInch := 96;
  Result.SetBounds(0, 0, 420, 220);
  for c := 0 to ACols - 1 do Result.Header.Columns.Add;
  Result.RowCount := ARows;
  for r := 0 to ARows - 1 do
    for c := 0 to ACols - 1 do Result.Cells[c, r] := Format('%d:%d', [r mod 5, r * 100 + c]);
  Result.ClearUndo;
end;

procedure TTyGridRowMoveTest.TestSeveralRowsKeepWhatTheLastRowsHave;
var
  r: Integer;
begin
  { rows that come in one after the other push the last ones past the old end }
  G := NewGrid(2, 6);
  G.RowHeights[3] := 40;
  G.RowHeights[5] := 50;
  G.HideRow(4);
  G.InsertRows(0, 4);
  for r := 0 to 9 do
  begin
    case r of
      7: AssertEquals('height of row 7', 40, G.RowHeights[r]);
      9: AssertEquals('height of row 9', 50, G.RowHeights[r]);
    else
      AssertEquals(Format('height of row %d', [r]), 0, G.RowHeights[r]);
    end;
    AssertEquals(Format('row %d hidden', [r]), r = 8, G.IsHiddenRow(r));
  end;
  G.Undo;
  AssertEquals(6, G.RowCount);
  AssertEquals(40, G.RowHeights[3]);
  AssertEquals(50, G.RowHeights[5]);
  AssertTrue(G.IsHiddenRow(4));
  AssertEquals(1, G.NumHiddenRows);
end;

procedure TTyGridRowMoveTest.TestTheScrollRangeFollowsAnUndo;
var
  all, less: Integer;
begin
  G := NewGrid(3, 60);
  all := G.VRange;
  G.HideRow(3);
  less := G.VRange;
  AssertTrue('a hidden row makes the range shorter', less < all);
  G.Undo;
  AssertEquals('the row back', all, G.VRange);
  G.Redo;
  AssertEquals('and hidden again', less, G.VRange);
end;

procedure TTyGridRowMoveTest.TestTheScrollRangeFollowsAnUndoneColumn;
var
  narrow, wide: Integer;
begin
  G := NewGrid(6, 60);
  narrow := G.HRange;
  G.InsertColumn(1);
  wide := G.HRange;
  AssertTrue('a column more makes the range longer', wide > narrow);
  G.Undo;
  AssertEquals('the column gone', narrow, G.HRange);
  G.Redo;
  AssertEquals('and there again', wide, G.HRange);
end;

initialization
  RegisterTest(TTyGridRowMoveTest);
end.
