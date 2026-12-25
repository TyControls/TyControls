{ #697. What a string grid keeps by row, without the grid: no control, no canvas, testable by
  itself.

  A row that comes or goes takes everything below it along. The rows are therefore kept as
  wholes, in order, and only those that hold something: a cell in row 5,000,000 costs one row. }
unit tyControls.Grid.Cells;

{$mode objfpc}{$H+}

interface

const
  { the rows of one block of a TTyGridRowList, at most }
  TyGridRowBlockSize = 512;

type
  { Consecutive items of a TTyGridRowList: the row of item i is Base + Offsets[i]. }
  TTyGridRowBlock = class
  private
    Base, Count: Integer;
    Offsets: array of Integer;
    Items: array of TObject;
    function  FirstRow: Integer;
    procedure MakeRoom(AAt: Integer);
    { items AFrom .. Count - 1 of this block to the end of ATo }
    procedure MoveTail(AFrom: Integer; ATo: TTyGridRowBlock);
  end;

  { Items by row number, nil for a row without one, which costs nothing. The items are in
    blocks, and each block counts its rows from a number of its own (Base): when a row comes or
    goes, only the rows of its block and the Base of the blocks after it change. }
  TTyGridRowList = class
  private
    FBlocks: array of TTyGridRowBlock;
    FBlockCount: Integer;
    FCount: Integer;
    FLast: Integer;            { the block the last question was about; the next mostly is, too }
    FOwnsItems: Boolean;
    { the last block that starts at ARow or before it (the first block when none does); -1: no
      blocks }
    function  BlockOf(ARow: Integer): Integer;
    { where ARow is in the block, or would go }
    function  FindIn(ABlock: TTyGridRowBlock; ARow: Integer; out AIndex: Integer): Boolean;
    procedure AddBlock(AAt, ABase: Integer);
    procedure RemoveBlock(AAt: Integer);
    procedure Remove(ABlock, AIndex: Integer);
    { little is left of block AAt and the one after it: they are one now }
    function  JoinedNext(AAt: Integer): Boolean;
    function  GetItem(ARow: Integer): TObject;
    procedure SetItem(ARow: Integer; AValue: TObject);
  public
    { AOwnsItems: an item is freed when it is replaced or cleared (not when it is taken) }
    constructor Create(AOwnsItems: Boolean);
    destructor Destroy; override;
    procedure Clear;
    { ARow and the rows after it move down by one }
    procedure InsertRow(ARow: Integer);
    { ARow goes and the rows after it move up by one; its item is the caller's now }
    function  TakeRow(ARow: Integer): TObject;
    { to go over the items, from row 0: the first row from ARow on that has one, -1 for none }
    function  Next(ARow: Integer): Integer;
    property  Items[ARow: Integer]: TObject read GetItem write SetItem; default;
    { how many rows have an item }
    property  Count: Integer read FCount;
    property  BlockCount: Integer read FBlockCount;
  end;

  { What one cell holds: a text, or an object the store owns (the grid's attributes), or both. }
  TTyGridStoredCell = record
    Col:  Integer;
    Text: string;
    Attr: TObject;
  end;

  { The cells of one row that hold something, by column. }
  TTyGridStoredRow = class
  public
    Count: Integer;
    Cells: array of TTyGridStoredCell;
    destructor Destroy; override;
    { where the cell of ACol is, or would go }
    function  Find(ACol: Integer; out AIndex: Integer): Boolean;
    { an empty cell of ACol at AIndex, as Find gave it }
    procedure Insert(AIndex, ACol: Integer);
    procedure Delete(AIndex: Integer);
  end;

  { The cells of a grid. A cell that holds neither a text nor an object is not kept, nor is a
    row without cells. }
  TTyGridCellStore = class
  private
    FRows: TTyGridRowList;
    FTextCount, FAttrCount: Integer;
    function  FindRow(ARow: Integer): TTyGridStoredRow;
    procedure DropIfEmpty(ARow: Integer; AStored: TTyGridStoredRow; AIndex: Integer);
    procedure Uncount(AStored: TTyGridStoredRow);
    function  GetText(ACol, ARow: Integer): string;
    procedure SetText(ACol, ARow: Integer; const AValue: string);
    function  GetAttr(ACol, ARow: Integer): TObject;
    procedure SetAttr(ACol, ARow: Integer; AValue: TObject);
  public
    constructor Create;
    destructor Destroy; override;
    procedure ClearTexts;
    procedure ClearAttrs;
    { an empty row comes in at ARow; ARow and the rows after it move down }
    procedure InsertRow(ARow: Integer);
    { ARow goes with all it holds; the rows after it move up }
    procedure DeleteRow(ARow: Integer);
    { the same for a column, in every row. True: a text moved, or went }
    function  InsertCol(ACol: Integer): Boolean;
    function  DeleteCol(ACol: Integer): Boolean;
    { to go over the cells, from row 0: the first row from ARow on that holds something (-1:
      none), and what it holds (nil: nothing) }
    function  NextRow(ARow: Integer): Integer;
    property  Rows[ARow: Integer]: TTyGridStoredRow read FindRow;
    property  Texts[ACol, ARow: Integer]: string read GetText write SetText;
    { the store frees the object that is replaced }
    property  Attrs[ACol, ARow: Integer]: TObject read GetAttr write SetAttr;
    { how many cells have a text, and an object }
    property  TextCount: Integer read FTextCount;
    property  AttrCount: Integer read FAttrCount;
  end;

implementation

{ ---- TTyGridRowBlock ------------------------------------------------------- }

function TTyGridRowBlock.FirstRow: Integer;
begin
  Result := Base + Offsets[0];
end;

procedure TTyGridRowBlock.MakeRoom(AAt: Integer);
var
  cap: Integer;
begin
  if Count = Length(Offsets) then
  begin
    cap := 2 * Count + 4;
    if cap > TyGridRowBlockSize then cap := TyGridRowBlockSize;
    SetLength(Offsets, cap);
    SetLength(Items, cap);
  end;
  if AAt < Count then
  begin
    Move(Offsets[AAt], Offsets[AAt + 1], (Count - AAt) * SizeOf(Integer));
    Move(Items[AAt], Items[AAt + 1], (Count - AAt) * SizeOf(TObject));
  end;
  Inc(Count);
end;

procedure TTyGridRowBlock.MoveTail(AFrom: Integer; ATo: TTyGridRowBlock);
var
  i, n: Integer;
begin
  n := Count - AFrom;
  if Length(ATo.Offsets) < ATo.Count + n then
  begin
    SetLength(ATo.Offsets, ATo.Count + n);
    SetLength(ATo.Items, ATo.Count + n);
  end;
  for i := 0 to n - 1 do
  begin
    ATo.Offsets[ATo.Count + i] := Base + Offsets[AFrom + i] - ATo.Base;
    ATo.Items[ATo.Count + i] := Items[AFrom + i];
  end;
  Inc(ATo.Count, n);
  Count := AFrom;
end;

{ ---- TTyGridRowList -------------------------------------------------------- }

constructor TTyGridRowList.Create(AOwnsItems: Boolean);
begin
  inherited Create;
  FOwnsItems := AOwnsItems;
end;

destructor TTyGridRowList.Destroy;
begin
  Clear;
  inherited Destroy;
end;

procedure TTyGridRowList.Clear;
var
  i, j: Integer;
begin
  for i := 0 to FBlockCount - 1 do
  begin
    if FOwnsItems then
      for j := 0 to FBlocks[i].Count - 1 do FBlocks[i].Items[j].Free;
    FBlocks[i].Free;
  end;
  SetLength(FBlocks, 0);
  FBlockCount := 0;
  FCount := 0;
  FLast := 0;
end;

function TTyGridRowList.BlockOf(ARow: Integer): Integer;
var
  lo, hi, mid: Integer;
begin
  if FBlockCount = 0 then Exit(-1);
  if (FBlocks[FLast].FirstRow <= ARow)
     and ((FLast = FBlockCount - 1) or (FBlocks[FLast + 1].FirstRow > ARow)) then Exit(FLast);
  lo := 0;
  hi := FBlockCount - 1;
  while lo < hi do
  begin
    mid := (lo + hi + 1) div 2;
    if FBlocks[mid].FirstRow <= ARow then lo := mid else hi := mid - 1;
  end;
  FLast := lo;
  Result := lo;
end;

function TTyGridRowList.FindIn(ABlock: TTyGridRowBlock; ARow: Integer;
  out AIndex: Integer): Boolean;
var
  lo, hi, mid, off, ahead: Integer;
begin
  { How far ARow is past the first row of the block. It is no further on in the list than that,
    and exactly there where every row has an item. }
  ahead := ARow - ABlock.FirstRow;
  AIndex := 0;
  if ahead < 0 then Exit(False);
  off := ABlock.Offsets[0] + ahead;
  lo := 0;
  hi := ABlock.Count;
  if ahead < hi then
  begin
    if ABlock.Offsets[ahead] = off then
    begin
      AIndex := ahead;
      Exit(True);
    end;
    hi := ahead;
  end;
  while lo < hi do
  begin
    mid := (lo + hi) div 2;
    if ABlock.Offsets[mid] < off then lo := mid + 1 else hi := mid;
  end;
  AIndex := lo;
  Result := (lo < ABlock.Count) and (ABlock.Offsets[lo] = off);
end;

procedure TTyGridRowList.AddBlock(AAt, ABase: Integer);
begin
  if FBlockCount = Length(FBlocks) then SetLength(FBlocks, 2 * FBlockCount + 1);
  if AAt < FBlockCount then
    Move(FBlocks[AAt], FBlocks[AAt + 1], (FBlockCount - AAt) * SizeOf(TTyGridRowBlock));
  FBlocks[AAt] := TTyGridRowBlock.Create;
  FBlocks[AAt].Base := ABase;
  Inc(FBlockCount);
end;

procedure TTyGridRowList.RemoveBlock(AAt: Integer);
begin
  FBlocks[AAt].Free;
  Dec(FBlockCount);
  if AAt < FBlockCount then
    Move(FBlocks[AAt + 1], FBlocks[AAt], (FBlockCount - AAt) * SizeOf(TTyGridRowBlock));
  FLast := 0;
end;

procedure TTyGridRowList.Remove(ABlock, AIndex: Integer);
var
  b: TTyGridRowBlock;
begin
  b := FBlocks[ABlock];
  Dec(b.Count);
  Dec(FCount);
  if AIndex < b.Count then
  begin
    Move(b.Offsets[AIndex + 1], b.Offsets[AIndex], (b.Count - AIndex) * SizeOf(Integer));
    Move(b.Items[AIndex + 1], b.Items[AIndex], (b.Count - AIndex) * SizeOf(TObject));
  end;
  if b.Count = 0 then RemoveBlock(ABlock)
  else if not JoinedNext(ABlock) then JoinedNext(ABlock - 1);
end;

function TTyGridRowList.JoinedNext(AAt: Integer): Boolean;
begin
  Result := (AAt >= 0) and (AAt < FBlockCount - 1)
    and (FBlocks[AAt].Count + FBlocks[AAt + 1].Count <= TyGridRowBlockSize div 4);
  if not Result then Exit;
  FBlocks[AAt + 1].MoveTail(0, FBlocks[AAt]);
  RemoveBlock(AAt + 1);
end;

function TTyGridRowList.GetItem(ARow: Integer): TObject;
var
  b, i: Integer;
begin
  Result := nil;
  b := BlockOf(ARow);
  if (b >= 0) and FindIn(FBlocks[b], ARow, i) then Result := FBlocks[b].Items[i];
end;

procedure TTyGridRowList.SetItem(ARow: Integer; AValue: TObject);
var
  b, i: Integer;
  found: Boolean;
  old: TObject;
begin
  b := BlockOf(ARow);
  i := 0;
  found := (b >= 0) and FindIn(FBlocks[b], ARow, i);
  if found then
  begin
    old := FBlocks[b].Items[i];
    if old = AValue then Exit;
    if AValue = nil then Remove(b, i) else FBlocks[b].Items[i] := AValue;
    if FOwnsItems then old.Free;
    Exit;
  end;
  if AValue = nil then Exit;
  if b < 0 then
  begin
    b := 0;
    AddBlock(b, ARow);
  end
  else if FBlocks[b].Count = TyGridRowBlockSize then
    { rows written one after the other, downwards or upwards, fill whole blocks; one that goes
      between others divides its block }
    if (i = 0) or (i = TyGridRowBlockSize) then
    begin
      if i > 0 then Inc(b);
      AddBlock(b, ARow);
      i := 0;
    end
    else
    begin
      AddBlock(b + 1, FBlocks[b].Base);
      FBlocks[b].MoveTail(TyGridRowBlockSize div 2, FBlocks[b + 1]);
      if i > TyGridRowBlockSize div 2 then
      begin
        Inc(b);
        Dec(i, TyGridRowBlockSize div 2);
      end;
    end;
  FBlocks[b].MakeRoom(i);
  FBlocks[b].Offsets[i] := ARow - FBlocks[b].Base;
  FBlocks[b].Items[i] := AValue;
  Inc(FCount);
end;

procedure TTyGridRowList.InsertRow(ARow: Integer);
var
  b, i, j: Integer;
begin
  b := BlockOf(ARow);
  if b < 0 then Exit;
  FindIn(FBlocks[b], ARow, i);
  for j := i to FBlocks[b].Count - 1 do Inc(FBlocks[b].Offsets[j]);
  for j := b + 1 to FBlockCount - 1 do Inc(FBlocks[j].Base);
end;

function TTyGridRowList.TakeRow(ARow: Integer): TObject;
var
  b, i, j: Integer;
  found: Boolean;
begin
  Result := nil;
  b := BlockOf(ARow);
  if b < 0 then Exit;
  found := FindIn(FBlocks[b], ARow, i);
  for j := i to FBlocks[b].Count - 1 do Dec(FBlocks[b].Offsets[j]);
  for j := b + 1 to FBlockCount - 1 do Dec(FBlocks[j].Base);
  if not found then Exit;
  Result := FBlocks[b].Items[i];
  Remove(b, i);
end;

function TTyGridRowList.Next(ARow: Integer): Integer;
var
  b, i: Integer;
begin
  Result := -1;
  b := BlockOf(ARow);
  if b < 0 then Exit;
  FindIn(FBlocks[b], ARow, i);
  if i < FBlocks[b].Count then Result := FBlocks[b].Base + FBlocks[b].Offsets[i]
  else if b < FBlockCount - 1 then Result := FBlocks[b + 1].FirstRow;
end;

{ ---- TTyGridStoredRow ------------------------------------------------------ }

destructor TTyGridStoredRow.Destroy;
var
  i: Integer;
begin
  for i := 0 to Count - 1 do Cells[i].Attr.Free;
  inherited Destroy;
end;

function TTyGridStoredRow.Find(ACol: Integer; out AIndex: Integer): Boolean;
var
  lo, hi, mid: Integer;
begin
  { a row filled from its first column has every cell at its column }
  if (ACol >= 0) and (ACol < Count) and (Cells[ACol].Col = ACol) then
  begin
    AIndex := ACol;
    Exit(True);
  end;
  lo := 0;
  hi := Count;
  while lo < hi do
  begin
    mid := (lo + hi) div 2;
    if Cells[mid].Col < ACol then lo := mid + 1 else hi := mid;
  end;
  AIndex := lo;
  Result := (lo < Count) and (Cells[lo].Col = ACol);
end;

procedure TTyGridStoredRow.Insert(AIndex, ACol: Integer);
begin
  if Count = Length(Cells) then SetLength(Cells, Count + 4 + Count div 4);
  if AIndex < Count then
  begin
    { the cells are moved as they are, and the one left behind forgets its text }
    Move(Cells[AIndex], Cells[AIndex + 1], (Count - AIndex) * SizeOf(TTyGridStoredCell));
    FillChar(Cells[AIndex], SizeOf(TTyGridStoredCell), 0);
  end;
  Cells[AIndex].Col := ACol;
  Inc(Count);
end;

procedure TTyGridStoredRow.Delete(AIndex: Integer);
begin
  Cells[AIndex].Text := '';
  Dec(Count);
  if AIndex < Count then
    Move(Cells[AIndex + 1], Cells[AIndex], (Count - AIndex) * SizeOf(TTyGridStoredCell));
  FillChar(Cells[Count], SizeOf(TTyGridStoredCell), 0);
end;

{ ---- TTyGridCellStore ------------------------------------------------------ }

constructor TTyGridCellStore.Create;
begin
  inherited Create;
  FRows := TTyGridRowList.Create(True);
end;

destructor TTyGridCellStore.Destroy;
begin
  FRows.Free;
  inherited Destroy;
end;

function TTyGridCellStore.FindRow(ARow: Integer): TTyGridStoredRow;
begin
  Result := TTyGridStoredRow(FRows[ARow]);
end;

function TTyGridCellStore.NextRow(ARow: Integer): Integer;
begin
  Result := FRows.Next(ARow);
end;

procedure TTyGridCellStore.DropIfEmpty(ARow: Integer; AStored: TTyGridStoredRow;
  AIndex: Integer);
begin
  if (AStored.Cells[AIndex].Text <> '') or (AStored.Cells[AIndex].Attr <> nil) then Exit;
  AStored.Delete(AIndex);
  if AStored.Count = 0 then FRows[ARow] := nil;
end;

{ AStored is about to go }
procedure TTyGridCellStore.Uncount(AStored: TTyGridStoredRow);
var
  i: Integer;
begin
  for i := 0 to AStored.Count - 1 do
  begin
    if AStored.Cells[i].Text <> '' then Dec(FTextCount);
    if AStored.Cells[i].Attr <> nil then Dec(FAttrCount);
  end;
end;

function TTyGridCellStore.GetText(ACol, ARow: Integer): string;
var
  s: TTyGridStoredRow;
  i: Integer;
begin
  s := FindRow(ARow);
  if (s <> nil) and s.Find(ACol, i) then Result := s.Cells[i].Text else Result := '';
end;

procedure TTyGridCellStore.SetText(ACol, ARow: Integer; const AValue: string);
var
  s: TTyGridStoredRow;
  i: Integer;
begin
  s := FindRow(ARow);
  if s = nil then
  begin
    if AValue = '' then Exit;
    s := TTyGridStoredRow.Create;
    FRows[ARow] := s;
  end;
  if not s.Find(ACol, i) then
  begin
    if AValue = '' then Exit;
    s.Insert(i, ACol);
  end;
  Inc(FTextCount, Ord(AValue <> '') - Ord(s.Cells[i].Text <> ''));
  s.Cells[i].Text := AValue;
  if AValue = '' then DropIfEmpty(ARow, s, i);
end;

function TTyGridCellStore.GetAttr(ACol, ARow: Integer): TObject;
var
  s: TTyGridStoredRow;
  i: Integer;
begin
  Result := nil;
  if FAttrCount = 0 then Exit;
  s := FindRow(ARow);
  if (s <> nil) and s.Find(ACol, i) then Result := s.Cells[i].Attr;
end;

procedure TTyGridCellStore.SetAttr(ACol, ARow: Integer; AValue: TObject);
var
  s: TTyGridStoredRow;
  i: Integer;
begin
  s := FindRow(ARow);
  if s = nil then
  begin
    if AValue = nil then Exit;
    s := TTyGridStoredRow.Create;
    FRows[ARow] := s;
  end;
  if not s.Find(ACol, i) then
  begin
    if AValue = nil then Exit;
    s.Insert(i, ACol);
  end;
  if s.Cells[i].Attr = AValue then Exit;
  Inc(FAttrCount, Ord(AValue <> nil) - Ord(s.Cells[i].Attr <> nil));
  s.Cells[i].Attr.Free;
  s.Cells[i].Attr := AValue;
  if AValue = nil then DropIfEmpty(ARow, s, i);
end;

procedure TTyGridCellStore.ClearTexts;
var
  r, i: Integer;
  s: TTyGridStoredRow;
begin
  if FAttrCount = 0 then
  begin
    FRows.Clear;
    FTextCount := 0;
    Exit;
  end;
  r := NextRow(0);
  while r >= 0 do
  begin
    s := FindRow(r);
    { from the last cell: the row goes with its first when nothing is left }
    for i := s.Count - 1 downto 0 do SetText(s.Cells[i].Col, r, '');
    r := NextRow(r + 1);
  end;
end;

procedure TTyGridCellStore.ClearAttrs;
var
  r, i: Integer;
  s: TTyGridStoredRow;
begin
  if FAttrCount = 0 then Exit;
  r := NextRow(0);
  while r >= 0 do
  begin
    s := FindRow(r);
    for i := s.Count - 1 downto 0 do SetAttr(s.Cells[i].Col, r, nil);
    r := NextRow(r + 1);
  end;
end;

procedure TTyGridCellStore.InsertRow(ARow: Integer);
begin
  FRows.InsertRow(ARow);
end;

procedure TTyGridCellStore.DeleteRow(ARow: Integer);
var
  s: TTyGridStoredRow;
begin
  s := TTyGridStoredRow(FRows.TakeRow(ARow));
  if s = nil then Exit;
  Uncount(s);
  s.Free;
end;

function TTyGridCellStore.InsertCol(ACol: Integer): Boolean;
var
  r, i, j: Integer;
  s: TTyGridStoredRow;
begin
  Result := False;
  r := NextRow(0);
  while r >= 0 do
  begin
    s := FindRow(r);
    s.Find(ACol, i);
    for j := i to s.Count - 1 do
    begin
      Inc(s.Cells[j].Col);
      if s.Cells[j].Text <> '' then Result := True;
    end;
    r := NextRow(r + 1);
  end;
end;

function TTyGridCellStore.DeleteCol(ACol: Integer): Boolean;
var
  r, i, j: Integer;
  s: TTyGridStoredRow;
begin
  Result := False;
  r := NextRow(0);
  while r >= 0 do
  begin
    s := FindRow(r);
    if s.Find(ACol, i) then
    begin
      if s.Cells[i].Text <> '' then
      begin
        Dec(FTextCount);
        Result := True;
      end;
      if s.Cells[i].Attr <> nil then Dec(FAttrCount);
      s.Cells[i].Attr.Free;
      s.Delete(i);
    end;
    for j := i to s.Count - 1 do
    begin
      Dec(s.Cells[j].Col);
      if s.Cells[j].Text <> '' then Result := True;
    end;
    if s.Count = 0 then FRows[r] := nil;
    r := NextRow(r + 1);
  end;
end;

end.
