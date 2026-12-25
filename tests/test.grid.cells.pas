unit test.grid.cells;
{ #697: the store of a string grid's cells (tyControls.Grid.Cells), against a plain model: rows
  that come and go anywhere in lists of many blocks, and in very sparse ones. }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Math, fpcunit, testregistry, tyControls.Grid.Cells;

type
  { an attribute that says when it is freed }
  TMark = class
  public
    Id: Integer;
    constructor Create(AId: Integer);
    destructor Destroy; override;
  end;

  TTyGridCellsTest = class(TTestCase)
  private
    L: TTyGridRowList;
    S: TTyGridCellStore;
    FRows: array of Integer;      { the model of L: rows and their items, in order }
    FItems: array of PtrInt;
    function ModelAt(ARow: Integer; out AIndex: Integer): Boolean;
    procedure ModelPut(ARow: Integer; AValue: PtrInt);
    procedure ModelInsert(ARow: Integer);
    function ModelTake(ARow: Integer): PtrInt;
    procedure CheckList(const AWhat: string);
    procedure RandomRows(ARange, ASteps: Integer);
    function Dump: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestRowsUpwards;
    procedure TestRowsDownwards;
    procedure TestRowsAtRandomAmongFew;
    procedure TestRowsAtRandomAmongMany;
    procedure TestARowBetweenOthersDividesTheBlock;
    procedure TestTheLastRowsThereAre;
    procedure TestARowMovesNoMoreThanABlock;
    procedure TestRowsThatGoLeaveNoEmptyBlocks;
    procedure TestTextsAndCounts;
    procedure TestACellKeepsItsAttributeWithoutAText;
    procedure TestAttributesAreFreed;
    procedure TestCellsAgainstAModel;
    procedure TestAFarCellCostsOneRow;
  end;

implementation

var
  Alive: Integer = 0;

constructor TMark.Create(AId: Integer);
begin
  inherited Create;
  Id := AId;
  Inc(Alive);
end;

destructor TMark.Destroy;
begin
  Dec(Alive);
  inherited Destroy;
end;

procedure TTyGridCellsTest.SetUp;
begin
  L := TTyGridRowList.Create(False);
  S := TTyGridCellStore.Create;
  SetLength(FRows, 0);
  SetLength(FItems, 0);
  Alive := 0;
end;

procedure TTyGridCellsTest.TearDown;
begin
  FreeAndNil(L);
  FreeAndNil(S);
end;

{ --- the list of rows --- }

function TTyGridCellsTest.ModelAt(ARow: Integer; out AIndex: Integer): Boolean;
begin
  AIndex := 0;
  while (AIndex < Length(FRows)) and (FRows[AIndex] < ARow) do Inc(AIndex);
  Result := (AIndex < Length(FRows)) and (FRows[AIndex] = ARow);
end;

procedure TTyGridCellsTest.ModelPut(ARow: Integer; AValue: PtrInt);
var
  i: Integer;
begin
  if ModelAt(ARow, i) then
  begin
    FItems[i] := AValue;
    if AValue = 0 then
    begin
      Delete(FRows, i, 1);
      Delete(FItems, i, 1);
    end;
  end
  else if AValue <> 0 then
  begin
    Insert(ARow, FRows, i);
    Insert(AValue, FItems, i);
  end;
end;

procedure TTyGridCellsTest.ModelInsert(ARow: Integer);
var
  i: Integer;
begin
  for i := 0 to High(FRows) do
    if FRows[i] >= ARow then Inc(FRows[i]);
end;

function TTyGridCellsTest.ModelTake(ARow: Integer): PtrInt;
var
  i: Integer;
begin
  Result := 0;
  if ModelAt(ARow, i) then
  begin
    Result := FItems[i];
    Delete(FRows, i, 1);
    Delete(FItems, i, 1);
  end;
  for i := 0 to High(FRows) do
    if FRows[i] > ARow then Dec(FRows[i]);
end;

procedure TTyGridCellsTest.CheckList(const AWhat: string);
var
  i, r: Integer;
begin
  AssertEquals(AWhat + ': how many', Length(FRows), L.Count);
  r := L.Next(0);
  for i := 0 to High(FRows) do
  begin
    if r <> FRows[i] then
      Fail(Format('%s: row %d comes, should be %d', [AWhat, r, FRows[i]]));
    if PtrInt(L[r]) <> FItems[i] then
      Fail(Format('%s: row %d has %d, should have %d', [AWhat, r, PtrInt(L[r]), FItems[i]]));
    r := L.Next(r + 1);
  end;
  AssertEquals(AWhat + ': and no more', -1, r);
end;

procedure TTyGridCellsTest.TestRowsUpwards;
var
  r: Integer;
begin
  for r := 0 to 5 * TyGridRowBlockSize - 1 do
  begin
    L[r] := TObject(PtrInt(r + 1));
    Insert(r, FRows, r);
    Insert(PtrInt(r + 1), FItems, r);
  end;
  CheckList('upwards');
  AssertEquals('whole blocks', 5, L.BlockCount);
end;

procedure TTyGridCellsTest.TestRowsDownwards;
var
  r: Integer;
begin
  for r := 5 * TyGridRowBlockSize - 1 downto 0 do
  begin
    L[r] := TObject(PtrInt(r + 1));
    Insert(r, FRows, 0);
    Insert(PtrInt(r + 1), FItems, 0);
  end;
  CheckList('downwards');
  AssertEquals('whole blocks', 5, L.BlockCount);
end;

procedure TTyGridCellsTest.RandomRows(ARange, ASteps: Integer);
var
  i, r: Integer;
  v: PtrInt;
begin
  RandSeed := 697 + ARange;
  for i := 1 to ASteps do
  begin
    r := Random(ARange);
    { fills up for a while, empties for a while }
    case Random(10) of
      0..4: if Odd(i div 1500) and (Random(4) > 0) then v := 0 else v := i;
      5, 6: begin
              L.InsertRow(r);
              ModelInsert(r);
              Continue;
            end;
      7, 8: begin
              v := ModelTake(r);
              AssertEquals('taken out', v, PtrInt(L.TakeRow(r)));
              Continue;
            end;
    else v := 0;
    end;
    L[r] := TObject(v);
    ModelPut(r, v);
    if i mod 97 = 0 then CheckList(Format('step %d', [i]));
    AssertEquals('asked at once', v, PtrInt(L[r]));
  end;
  CheckList('at the end');
end;

procedure TTyGridCellsTest.TestRowsAtRandomAmongFew;
begin
  RandomRows(60, 4000);
end;

procedure TTyGridCellsTest.TestRowsAtRandomAmongMany;
var
  r: Integer;
begin
  { several blocks to begin with, with gaps }
  for r := 0 to 2999 do
    if r mod 7 <> 3 then
    begin
      L[r] := TObject(PtrInt(r + 1));
      Insert(r, FRows, Length(FRows));
      Insert(PtrInt(r + 1), FItems, Length(FItems));
    end;
  CheckList('to begin with');
  RandomRows(3100, 12000);
end;

procedure TTyGridCellsTest.TestARowBetweenOthersDividesTheBlock;
var
  at, r: Integer;
begin
  { a full block of the odd rows, and one even row more, at every place in it }
  for at := 0 to TyGridRowBlockSize do
  begin
    L.Clear;
    SetLength(FRows, 0);
    SetLength(FItems, 0);
    for r := 0 to TyGridRowBlockSize - 1 do
    begin
      L[2 * r + 1] := TObject(PtrInt(r + 1));
      Insert(2 * r + 1, FRows, r);
      Insert(PtrInt(r + 1), FItems, r);
    end;
    L[2 * at] := TObject(PtrInt(9999));
    ModelPut(2 * at, 9999);
    CheckList(Format('at %d', [at]));
    AssertEquals('two blocks', 2, L.BlockCount);
  end;
end;

procedure TTyGridCellsTest.TestTheLastRowsThereAre;
begin
  L[MaxInt - 1] := TObject(PtrInt(1));
  L[0] := TObject(PtrInt(2));
  AssertEquals(1, PtrInt(L[MaxInt - 1]));
  AssertEquals(2, PtrInt(L[0]));
  AssertEquals(0, PtrInt(L[1]));
  AssertEquals(0, PtrInt(L[MaxInt]));
  AssertEquals(MaxInt - 1, L.Next(1));
  AssertEquals(1, PtrInt(L.TakeRow(MaxInt - 1)));
  AssertEquals(-1, L.Next(1));
end;

procedure TTyGridCellsTest.TestARowMovesNoMoreThanABlock;
var
  r: Integer;
  row0, rowN: TTyGridStoredRow;
begin
  { a row that comes in moves the numbers of the rows below it, not the rows }
  for r := 0 to 1999 do S.Texts[0, r] := IntToStr(r);
  row0 := S.Rows[0];
  rowN := S.Rows[1999];
  S.InsertRow(0);
  AssertTrue(S.Rows[0] = nil);
  AssertSame('the first row', row0, S.Rows[1]);
  AssertSame('the last row', rowN, S.Rows[2000]);
  S.DeleteRow(0);
  AssertSame('and back', rowN, S.Rows[1999]);
end;

procedure TTyGridCellsTest.TestRowsThatGoLeaveNoEmptyBlocks;
var
  r: Integer;
begin
  for r := 0 to 20 * TyGridRowBlockSize - 1 do L[r] := TObject(PtrInt(1));
  AssertEquals('to begin with', 20, L.BlockCount);
  for r := 0 to 20 * TyGridRowBlockSize - 1 do
    if r mod 256 <> 0 then L[r] := nil;
  AssertEquals('forty rows are left', 40, L.Count);
  AssertTrue(Format('in %d blocks', [L.BlockCount]), L.BlockCount <= 2);
  for r := 0 to 39 do AssertEquals(1, PtrInt(L[r * 256]));
  for r := 0 to 39 do L[r * 256] := nil;
  AssertEquals('none', 0, L.BlockCount);
  AssertEquals(-1, L.Next(0));
end;

{ --- the cells --- }

function TTyGridCellsTest.Dump: string;
var
  r, i: Integer;
  row: TTyGridStoredRow;
begin
  Result := Format('%d/%d', [S.TextCount, S.AttrCount]);
  r := S.NextRow(0);
  while r >= 0 do
  begin
    row := S.Rows[r];
    for i := 0 to row.Count - 1 do
    begin
      Result := Result + Format(' %d,%d=%s', [row.Cells[i].Col, r, row.Cells[i].Text]);
      if row.Cells[i].Attr <> nil then Result := Result + '#' + IntToStr(TMark(row.Cells[i].Attr).Id);
    end;
    r := S.NextRow(r + 1);
  end;
end;

procedure TTyGridCellsTest.TestTextsAndCounts;
begin
  AssertEquals('', S.Texts[3, 4]);
  S.Texts[3, 4] := 'a';
  S.Texts[1, 4] := 'b';
  S.Texts[2, 0] := 'c';
  AssertEquals('3/0 2,0=c 1,4=b 3,4=a', Dump);
  S.Texts[1, 4] := 'B';
  S.Texts[3, 4] := '';
  S.Texts[7, 7] := '';
  AssertEquals('2/0 2,0=c 1,4=B', Dump);
  S.Texts[1, 4] := '';
  AssertEquals('1/0 2,0=c', Dump);
  AssertTrue('an empty row is not kept', S.Rows[4] = nil);
  S.Texts[5, 6] := 'd';
  S.DeleteCol(5);
  AssertTrue('nor one whose only column went', S.Rows[6] = nil);
  AssertEquals(-1, S.NextRow(1));
  S.ClearTexts;
  AssertEquals('0/0', Dump);
end;

procedure TTyGridCellsTest.TestACellKeepsItsAttributeWithoutAText;
begin
  S.Texts[1, 1] := 'a';
  S.Attrs[1, 1] := TMark.Create(5);
  S.Attrs[2, 1] := TMark.Create(6);
  AssertEquals('1/2 1,1=a#5 2,1=#6', Dump);
  S.ClearTexts;
  AssertEquals('0/2 1,1=#5 2,1=#6', Dump);
  S.Texts[2, 1] := 'b';
  S.ClearAttrs;
  AssertEquals('1/0 2,1=b', Dump);
  AssertEquals('both freed', 0, Alive);
end;

procedure TTyGridCellsTest.TestAttributesAreFreed;
begin
  S.Attrs[0, 0] := TMark.Create(1);
  S.Attrs[0, 0] := TMark.Create(2);
  AssertEquals('the one replaced', 1, Alive);
  S.Attrs[0, 0] := S.Attrs[0, 0];
  AssertEquals('put back where it is', 1, Alive);
  S.Attrs[1, 0] := TMark.Create(3);
  S.Attrs[0, 5] := TMark.Create(4);
  S.Attrs[1, 5] := TMark.Create(5);
  AssertEquals(4, Alive);
  S.DeleteCol(0);
  AssertEquals('those of a column', 2, Alive);
  S.DeleteRow(5);
  AssertEquals('those of a row', 1, Alive);
  S.Attrs[0, 0] := nil;
  AssertEquals(0, Alive);
  S.Attrs[4, 4] := TMark.Create(6);
  FreeAndNil(S);
  AssertEquals('those left', 0, Alive);
end;

procedure TTyGridCellsTest.TestCellsAgainstAModel;
const
  NC = 9;
  NR = 40;
var
  tx: array[0..NC, 0..NR] of string;
  at: array[0..NC, 0..NR] of Integer;
  i, c, r, op, moved, x, y, nText, nAttr: Integer;
  what: string;
  res: Boolean;
begin
  RandSeed := 6970;
  for x := 0 to NC do for y := 0 to NR do at[x, y] := 0;
  for i := 1 to 6000 do
  begin
    c := Random(NC);
    r := Random(NR);
    op := Random(20);
    what := Format('step %d, op %d at %d, %d', [i, op, c, r]);
    case op of
      0..9:   begin
                if Random(4) = 0 then tx[c, r] := '' else tx[c, r] := IntToStr(i);
                S.Texts[c, r] := tx[c, r];
              end;
      10..13: begin
                if Random(3) = 0 then at[c, r] := 0 else at[c, r] := i;
                if at[c, r] = 0 then S.Attrs[c, r] := nil else S.Attrs[c, r] := TMark.Create(i);
              end;
      14, 15: begin
                S.InsertRow(r);
                for x := 0 to NC do
                begin
                  for y := NR downto r + 1 do begin tx[x, y] := tx[x, y - 1]; at[x, y] := at[x, y - 1]; end;
                  tx[x, r] := '';
                  at[x, r] := 0;
                end;
                { nothing of the model may be pushed over its end }
                for x := 0 to NC do begin tx[x, NR] := ''; at[x, NR] := 0; S.Texts[x, NR] := ''; S.Attrs[x, NR] := nil; end;
              end;
      16, 17: begin
                S.DeleteRow(r);
                for x := 0 to NC do
                begin
                  for y := r to NR - 1 do begin tx[x, y] := tx[x, y + 1]; at[x, y] := at[x, y + 1]; end;
                  tx[x, NR] := '';
                  at[x, NR] := 0;
                end;
              end;
      18:     begin
                res := S.InsertCol(c);
                moved := 0;
                for y := 0 to NR do
                begin
                  for x := NC downto c + 1 do begin tx[x, y] := tx[x - 1, y]; at[x, y] := at[x - 1, y]; if tx[x, y] <> '' then Inc(moved); end;
                  tx[c, y] := '';
                  at[c, y] := 0;
                end;
                AssertEquals(what + ': says whether a text moved', moved > 0, res);
                for y := 0 to NR do begin tx[NC, y] := ''; at[NC, y] := 0; S.Texts[NC, y] := ''; S.Attrs[NC, y] := nil; end;
              end;
      19:     begin
                res := S.DeleteCol(c);
                moved := 0;
                for y := 0 to NR do
                begin
                  for x := c to NC do if tx[x, y] <> '' then Inc(moved);
                  for x := c to NC - 1 do begin tx[x, y] := tx[x + 1, y]; at[x, y] := at[x + 1, y]; end;
                  tx[NC, y] := '';
                  at[NC, y] := 0;
                end;
                AssertEquals(what + ': says whether a text moved or went', moved > 0, res);
              end;
    end;
    nText := 0;
    nAttr := 0;
    for x := 0 to NC do
      for y := 0 to NR do
      begin
        if tx[x, y] <> '' then Inc(nText);
        if at[x, y] <> 0 then Inc(nAttr);
        if S.Texts[x, y] <> tx[x, y] then
          Fail(Format('%s: cell %d, %d holds "%s", should hold "%s"', [what, x, y, S.Texts[x, y], tx[x, y]]));
        if (S.Attrs[x, y] <> nil) <> (at[x, y] <> 0) then Fail(Format('%s: attribute of %d, %d', [what, x, y]));
        if (at[x, y] <> 0) and (TMark(S.Attrs[x, y]).Id <> at[x, y]) then
          Fail(Format('%s: attribute of %d, %d is another', [what, x, y]));
      end;
    AssertEquals(what + ': texts', nText, S.TextCount);
    AssertEquals(what + ': attributes', nAttr, S.AttrCount);
    AssertEquals(what + ': attributes alive', nAttr, Alive);
  end;
end;

procedure TTyGridCellsTest.TestAFarCellCostsOneRow;
var
  was: PtrUInt;
begin
  was := GetHeapStatus.TotalAllocated;
  S.Texts[2, 5000000] := 'far';
  S.Texts[0, 2000000000] := 'farther';
  AssertEquals('far', S.Texts[2, 5000000]);
  AssertEquals('farther', S.Texts[0, 2000000000]);
  AssertTrue(Format('%d bytes', [GetHeapStatus.TotalAllocated - was]), GetHeapStatus.TotalAllocated - was < 4096);
  S.InsertRow(1);
  AssertEquals('far', S.Texts[2, 5000001]);
  AssertEquals('farther', S.Texts[0, 2000000001]);
end;

initialization
  RegisterTest(TTyGridCellsTest);
end.
