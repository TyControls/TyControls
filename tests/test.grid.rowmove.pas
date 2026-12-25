unit test.grid.rowmove;
{ What goes along when rows come, go and come back by an undo: the heights and hidden marks kept by
  row. }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Forms, fpcunit, testregistry, tyControls.Types, tyControls.Columns, tyControls.Grid;

type
  TTyGridRowMoveTest = class(TTestCase)
  private
    FForm: TForm;
    G: TTyStringGrid;
    function NewGrid(ACols, ARows: Integer): TTyStringGrid;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestSeveralRowsKeepWhatTheLastRowsHave;
  end;

implementation

procedure TTyGridRowMoveTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 500, 300);
end;

procedure TTyGridRowMoveTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TTyGridRowMoveTest.NewGrid(ACols, ARows: Integer): TTyStringGrid;
var
  c, r: Integer;
begin
  Result := TTyStringGrid.Create(FForm);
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

initialization
  RegisterTest(TTyGridRowMoveTest);
end.
