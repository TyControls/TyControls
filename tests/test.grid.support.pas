unit test.grid.support;
{ A string grid that writes down everything it holds and shows, so that two grids, or one grid
  before and after an undo, can be compared as a whole. }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Math, fpcunit, Graphics, tyControls.Types, tyControls.Columns, tyControls.Grid.Layout, tyControls.Grid;

type
  TStateGrid = class(TTyStringGrid)
  public
    { one line a subject: the rows shown and their places, heights, hidden rows, cells with their
      attributes and ranges, footer, selection, tree, columns }
    procedure Write(ALines: TStrings);
    function State: string;
    { the cells, attributes and row states only, whatever is shown of them }
    function Data: string;
    { the display order is built again from nothing at the next question }
    procedure Reorder;
    function PosOf(ARow: Integer): Integer;
    function TopStep: Integer;
  end;

{ the first line in which two states differ; '' when they are equal }
function FirstDifference(const A, B: string): string;

implementation

procedure TStateGrid.Write(ALines: TStrings);
var
  p, r, c, g, cs, rs, bc, br: Integer;
  s: string;
  tops: TTyIntArray;
begin
  ALines.Add(Format('size %d x %d, shown %d, in data order %s', [ColCount, RowCount, DisplayRowCount,
    BoolToStr(DisplayOrderIsDataOrder, True)]));
  s := '';
  for p := 0 to DisplayRowCount - 1 do
    s := s + Format(' %d/%d', [DisplayToData(p), Ord(RowKindAt(p, g))]);
  ALines.Add('order' + s);
  s := '';
  for r := 0 to RowCount - 1 do s := s + ' ' + IntToStr(DataToDisplay(r));
  ALines.Add('places' + s);
  s := '';
  tops := RowTops;
  for p := 0 to High(tops) do s := s + ' ' + IntToStr(tops[p]);
  ALines.Add('tops' + s);
  s := '';
  if VScrollBar.Visible then      { one that is not shown is not kept up to date }
    s := Format(', bar %d of %d, page %d', [VScrollBar.Position, VScrollBar.Max, VScrollBar.PageSize]);
  ALines.Add(Format('height %d, top row %d%s', [GridHeight, TopRow, s]));
  ALines.Add(Format('groups %d', [GroupCount]));
  s := '';
  for c := 0 to ColCount - 1 do s := s + '|' + FooterText(c);
  ALines.Add('footer ' + s);
  ALines.Add(Format('filtered %d', [FilteredRowCount]));
  for r := 0 to RowCount - 1 do
  begin
    s := '';
    for c := 0 to ColCount - 1 do
    begin
      CellSpan(c, r, cs, rs);
      BaseCellOf(c, r, bc, br);
      s := s + Format(' %d*%d@%d:%d', [cs, rs, bc, br]);
      if IsCellSelected(c, r) then s := s + '+';
    end;
    ALines.Add(Format('ranges and selection of row %d%s', [r, s]));
  end;
  ALines.Add(Format('cursor %d, %d', [Col, Row]));
  if TreeColumn >= 0 then
  begin
    s := '';
    for r := 0 to RowCount - 1 do
      s := s + Format(' %d%s%s%s', [NodeLevelOf(r), BoolToStr(NodeCollapsedOf(r), '-', '+'),
        BoolToStr(TreeLineContinues(r, DataToDisplay(r)), '|', '.'), BoolToStr(NodeHasChildren(r), 'p', 'l')]);
    ALines.Add('tree' + s);
  end;
end;

function TStateGrid.Data: string;
var
  r, c: Integer;
  s: string;
  L: TStringList;
  col1: TTyGridColumn;
begin
  L := TStringList.Create;
  try
    L.Add(Format('size %d x %d, %d cells, %d with attributes, hidden %d, merged %s', [ColCount, RowCount,
      StoredCellCount, StoredCellAttrCount, NumHiddenRows, BoolToStr(HasMergedCells, True)]));
    for c := 0 to ColCount - 1 do
    begin
      col1 := TTyGridColumn(Header.Columns.Items[c]);
      L.Add(Format('column %d: %s, %d wide, at %d, sorted as %d', [c, col1.Text, col1.Width, col1.Position,
        Ord(col1.SortKind)]));
    end;
    for r := 0 to RowCount - 1 do
    begin
      s := Format('row %d: height %d', [r, RowHeights[r]]);
      if IsHiddenRow(r) then s := s + ' hidden';
      if TreeColumn >= 0 then
      begin
        s := s + Format(' node %s %d', [BoolToStr(NodeCollapsedOf(r), '-', '+'), Ord(NodeCheckState[r])]);
      end;
      for c := 0 to ColCount - 1 do
      begin
        s := s + '|' + Cells[c, r];
        if CellColors[c, r] <> 0 then s := s + Format(' bg%x', [CellColors[c, r]]);
        if CellTextColors[c, r] <> 0 then s := s + Format(' ink%x', [CellTextColors[c, r]]);
        if CellReadOnly[c, r] then s := s + ' ro';
        if CellComment[c, r] <> '' then s := s + ' "' + CellComment[c, r] + '"';
        if fsBold in CellFontStyles[c, r] then s := s + ' b';
        if CellDisplays[c, r] <> gcdText then s := s + ' d' + IntToStr(Ord(CellDisplays[c, r]));
      end;
      L.Add(s);
    end;
    Result := L.Text;
  finally
    L.Free;
  end;
end;

function TStateGrid.State: string;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    Write(L);
    Result := L.Text + Data;
  finally
    L.Free;
  end;
end;

procedure TStateGrid.Reorder;
begin
  InvalidateGridOrder;
end;

function TStateGrid.PosOf(ARow: Integer): Integer;
begin
  Result := DataToDisplay(ARow);
end;

function TStateGrid.TopStep: Integer;
begin
  Result := UndoTopStepSize;
end;

function FirstDifference(const A, B: string): string;
var
  x, y: TStringList;
  i: Integer;
  p, q: string;
begin
  Result := '';
  if A = B then Exit;
  x := TStringList.Create;
  y := TStringList.Create;
  try
    x.Text := A;
    y.Text := B;
    for i := 0 to Max(x.Count, y.Count) - 1 do
    begin
      if i < x.Count then p := x[i] else p := '(nothing)';
      if i < y.Count then q := y[i] else q := '(nothing)';
      if p <> q then Exit(LineEnding + '  ' + p + LineEnding + '  ' + q);
    end;
    Result := 'line ends';
  finally
    x.Free;
    y.Free;
  end;
end;

end.
