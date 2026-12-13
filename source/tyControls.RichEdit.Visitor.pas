unit tyControls.RichEdit.Visitor;

{ A read-only walk of the document, in the order in which a builder makes it.
  The document, visitor and builder stay with their callers. A picture view is
  borrowed for the duration of Picture only. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, tyControls.RichEdit.Text, tyControls.RichEdit.Model,
  tyControls.RichEdit.Attrs, tyControls.RichEdit.RowFormat, tyControls.RichEdit.TableProps,
  tyControls.RichEdit.Builder;

type
  TTyRichCharInfo = record
    FontName: string;
    Charset: Integer;
    SizePt: Double;
    Bold, Italic, Underline, StrikeOut, Superscript, Subscript: Boolean;
    ProtectedText, Hidden: Boolean;
    PositionPt: Double;   // baseline displacement, positive upwards
    Color, Highlight: TColor;  // clDefault when unset
  end;

  TTyRichDocInfo = record
    PaperWidthTwips, PaperHeightTwips, MarginLeftTwips, MarginRightTwips: Integer;
    DocumentColor: TColor;
    DefaultFontName: string;
    DefaultSizePt: Double;
    DefaultChar: TTyRichCharInfo;
  end;

  TTyLineSpacingRule = TTyLineSpacing;

  TTyRichParaInfo = record
    Align: TTyParaAlign;
    LeftPt, FirstPt, RightPt, SpaceBeforePt, SpaceAfterPt: Double;
    LineSpacing: TTyLineSpacingRule;
    LineSpacingValue: Double;  // points for exact / at least, otherwise a multiple
    Shading: TColor;
    RightToLeft: Boolean;
    Tabs: TTyTabStopList;
    TabLeaders: array of TTyRichTabLeader;  // one per stop
    ListKind: TTyListKind;
    ListLevel, ListStart, ListNumber: Integer;
    ListBullet, ListMarker: string;
    Index: Integer;   // zero-based in the document, also for WalkRange
  end;

  TTyRichTableInfo = record
    ColWidthsTwips: array of Integer;
    Align: TTyRowAlign;
    IndentTwips: Integer;
  end;

  TTyRichCellInfo = record
    Col: Integer;   // zero-based column in the table grid
    ColSpan, RowSpan, WidthTwips: Integer;
    Props: TTyRichCellProps;
    OwnPadding: Boolean;   // otherwise Props.Pad is the row's default
    HoldsNestedTable: Boolean;
  end;

  TTyRichOpaqueKind = (rokOther, rokFootnote, rokAnnotation, rokShape, rokEquation,
    rokObject, rokField);

  TTyRichOpaqueInfo = record
    Kind: TTyRichOpaqueKind;
    DisplayText: string;
    HasPicture: Boolean;
  end;

  TTyRichPictureView = class
  private
    FPicture: TTyRichPicture;
    function GetPictureFormat: TTyRichPictureFormat;
    function GetWidthPt: Double;
    function GetHeightPt: Double;
  public
    procedure SaveToStream(AStream: TStream);
    procedure AssignTo(APicture: TPicture);
    property PictureFormat: TTyRichPictureFormat read GetPictureFormat;
    property WidthPt: Double read GetWidthPt;
    property HeightPt: Double read GetHeightPt;
  end;

  TTyRichVisitor = class
  private
    FCurrentChar: TTyRichCharInfo;
  public
    { The paragraph's first run at BeginParagraph, the current run for a
      line break, bookmark, field mark or other inline object. }
    property CurrentChar: TTyRichCharInfo read FCurrentChar;
    procedure BeginDocument(const AInfo: TTyRichDocInfo); virtual;
    procedure EndDocument; virtual;
    procedure BeginParagraph(const APara: TTyRichParaInfo); virtual;
    procedure EndParagraph; virtual;
    procedure Text(const S: string; const AChar: TTyRichCharInfo); virtual;
    procedure LineBreak; virtual;
    procedure Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo); virtual;
    procedure BeginLink(const AURL: string); virtual;
    procedure EndLink; virtual;
    procedure BookmarkStart(const AName: string); virtual;
    procedure BookmarkEnd(const AName: string); virtual;
    procedure Opaque(const AInfo: TTyRichOpaqueInfo); virtual;
    procedure BeginTable(const ATable: TTyRichTableInfo); virtual;
    procedure BeginRow(const ARow: TTyRichRowProps); virtual;
    procedure BeginCell(const ACell: TTyRichCellInfo); virtual;
    procedure EndCell; virtual;
    procedure EndRow; virtual;
    procedure EndTable; virtual;
  end;

  TTyRichWalkProgress = function(ADone, ATotal: Int64): Boolean of object;

  TTyRichContent = class
  private
    FDocument: TTyRichDocument;
    FOnProgress: TTyRichWalkProgress;
    FMarkersBefore: Integer;
  public
    constructor Create(ADocument: TTyRichDocument);
    procedure Walk(AVisitor: TTyRichVisitor);
    { Character positions in the document. A nonempty range takes the whole
      of each link and table cell it touches. }
    procedure WalkRange(AFrom, ALength: TTyRichPos; AVisitor: TTyRichVisitor);
    function ParagraphCount: Integer;
    property OnProgress: TTyRichWalkProgress read FOnProgress write FOnProgress;
    { ListMarker gives a paragraph's file marker (Word's {\listtext}) only before this
      paragraph; from it on the counted marker. A control's walk sets it to what its view
      shows; -1 (the default): the file's markers while the document is unmodified. }
    property FileMarkersBefore: Integer read FMarkersBefore write FMarkersBefore;
  end;

  TTyRichBuilderVisitor = class(TTyRichVisitor)
  private
    FBuilder: TTyRichBuilder;
    FNextParagraph, FInTable: Boolean;
    FListLevels: set of 0..CTyMaxListLevel;
    FRow, FCol: Integer;
    FOccupiedUntil: array of Integer;
    { The link being walked, its format outside, and whether its part in this paragraph has
      been opened in the builder (at its first content, so an empty part makes no link). }
    FLinkURL: string;
    FLinkChar: TTyRichCharInfo;
    FLinkBuilt: Boolean;
    procedure SetChar(const AChar: TTyRichCharInfo);
    procedure OpenLink;
    procedure CloseLink;
    procedure FillCells(ATo: Integer);
  public
    constructor Create(ABuilder: TTyRichBuilder);
    procedure BeginDocument(const AInfo: TTyRichDocInfo); override;
    procedure BeginParagraph(const APara: TTyRichParaInfo); override;
    procedure EndParagraph; override;
    procedure Text(const S: string; const AChar: TTyRichCharInfo); override;
    procedure LineBreak; override;
    procedure Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo); override;
    procedure BeginLink(const AURL: string); override;
    procedure EndLink; override;
    procedure BookmarkStart(const AName: string); override;
    procedure BookmarkEnd(const AName: string); override;
    procedure Opaque(const AInfo: TTyRichOpaqueInfo); override;
    procedure BeginTable(const ATable: TTyRichTableInfo); override;
    procedure BeginRow(const ARow: TTyRichRowProps); override;
    procedure BeginCell(const ACell: TTyRichCellInfo); override;
    procedure EndRow; override;
    procedure EndTable; override;
  end;

{ The address of a HYPERLINK instruction, including its optional bookmark. }
function TyRichLinkTarget(const AInstruction: string; out AURL: string): Boolean;

implementation

uses
  Math, tyControls.RichEdit.RtfRead, tyControls.RichEdit.RtfWrite, tyControls.RichEdit.Layout,
  tyControls.RichEdit.Grid;

{ As for a link click: the first argument and the place named by \l.
  Quoted arguments can contain escaped quotes or backslashes. }
function TyRichLinkTarget(const AInstruction: string; out AURL: string): Boolean;
var
  i, n: Integer;
  tok, arg, target, name: string;
  quoted, q2, bad, hasTarget, hasName: Boolean;
  sw: Char;

  function NextToken(out AText: string; out AQuoted: Boolean): Boolean;
  begin
    AText := '';
    AQuoted := False;
    while (i <= n) and (AInstruction[i] in [' ', #9, #10, #13]) do Inc(i);
    if i > n then Exit(False);
    if AInstruction[i] = '"' then
    begin
      AQuoted := True;
      Inc(i);
      while (i <= n) and (AInstruction[i] <> '"') do
      begin
        if (AInstruction[i] = '\') and (i < n) and (AInstruction[i + 1] in ['\', '"']) then Inc(i);
        AText := AText + AInstruction[i];
        Inc(i);
      end;
      if i > n then bad := True;
      Inc(i);
    end
    else
      while (i <= n) and not (AInstruction[i] in [' ', #9, #10, #13]) do
      begin
        AText := AText + AInstruction[i];
        Inc(i);
      end;
    Result := True;
  end;

begin
  Result := False;
  AURL := '';
  i := 1;
  n := Length(AInstruction);
  bad := False;
  if not NextToken(tok, quoted) or quoted or not SameText(tok, 'HYPERLINK') then Exit;
  target := '';
  name := '';
  hasTarget := False;
  hasName := False;
  while NextToken(tok, quoted) do
  begin
    if bad then Exit;
    if not quoted and (Length(tok) >= 2) and (tok[1] = '\') then
    begin
      sw := LowerCase(Copy(tok, 2, 1))[1];
      if sw in ['l', 'o', 't'] then
      begin
        if not NextToken(arg, q2) or bad then Exit;
        if sw = 'l' then
        begin
          name := arg;
          hasName := True;
        end;
      end;
      Continue;
    end;
    if not hasTarget then
    begin
      target := tok;
      hasTarget := True;
    end;
  end;
  if bad then Exit;
  if target <> '' then
  begin
    AURL := target;
    if hasName and (name <> '') then AURL := AURL + '#' + name;
  end
  else if hasName and (name <> '') then
    AURL := '#' + name
  else
    Exit;
  Result := True;
end;

function TTyRichPictureView.GetPictureFormat: TTyRichPictureFormat;
begin
  Result := FPicture.PictureFormat;
end;

function TTyRichPictureView.GetWidthPt: Double;
begin
  Result := FPicture.WidthTwips / 20;
end;

function TTyRichPictureView.GetHeightPt: Double;
begin
  Result := FPicture.HeightTwips / 20;
end;

procedure TTyRichPictureView.SaveToStream(AStream: TStream);
begin
  FPicture.SaveImageToStream(AStream);
end;

procedure TTyRichPictureView.AssignTo(APicture: TPicture);
begin
  APicture.Assign(FPicture);
end;

procedure TTyRichVisitor.BeginDocument(const AInfo: TTyRichDocInfo);
begin
end;

procedure TTyRichVisitor.EndDocument;
begin
end;

procedure TTyRichVisitor.BeginParagraph(const APara: TTyRichParaInfo);
begin
end;

procedure TTyRichVisitor.EndParagraph;
begin
end;

procedure TTyRichVisitor.Text(const S: string; const AChar: TTyRichCharInfo);
begin
end;

procedure TTyRichVisitor.LineBreak;
begin
end;

procedure TTyRichVisitor.Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo);
begin
end;

procedure TTyRichVisitor.BeginLink(const AURL: string);
begin
end;

procedure TTyRichVisitor.EndLink;
begin
end;

procedure TTyRichVisitor.BookmarkStart(const AName: string);
begin
end;

procedure TTyRichVisitor.BookmarkEnd(const AName: string);
begin
end;

procedure TTyRichVisitor.Opaque(const AInfo: TTyRichOpaqueInfo);
begin
end;

procedure TTyRichVisitor.BeginTable(const ATable: TTyRichTableInfo);
begin
end;

procedure TTyRichVisitor.BeginRow(const ARow: TTyRichRowProps);
begin
end;

procedure TTyRichVisitor.BeginCell(const ACell: TTyRichCellInfo);
begin
end;

procedure TTyRichVisitor.EndCell;
begin
end;

procedure TTyRichVisitor.EndRow;
begin
end;

procedure TTyRichVisitor.EndTable;
begin
end;

{ ---- one walk ---- }

type
  // the builder's PictureBytesAsIs: a copy of what the document holds
  TBuilderAccess = class(TTyRichBuilder)
  end;

  TContentWalk = class(TTyRichDocBuilder)
  private
    FDoc: TTyRichDocument;
    FVisitor: TTyRichVisitor;
    FProgress: TTyRichWalkProgress;
    FFirst, FLast: Integer;
    FFrom, FStop: TTyRichPos;  // offsets within the first and last paragraphs
    FKind: array[0..CTyMaxListLevel] of TTyListKind;
    FNumber: array[0..CTyMaxListLevel] of Integer;
    FKnown: set of 0..CTyMaxListLevel;
    FIsLink: array of Boolean;
    FDepth: Integer;
    FWhole: Boolean;
    FTable: TTyRichTable;
    FRow: TTyRichRow;
    FCell: TTyRichCell;
    FGrid: TTyRichGrid;
    FOriginalEdges: TTyRichEdges;
    FOriginalCols: array of TTyRichEdges;
    FSelectedFirst: Integer;
    FEarlier: array of TTyRichGridCell;
    FMarkersBefore: Integer;
    // the file's list marker of paragraph AIndex is not what is shown (FileMarkersBefore)
    function FileMarkerGone(AIndex: Integer): Boolean;
    procedure ExpandCells;
    procedure FindOwners(AFirstCell, ALastCell: TTyRichCell);
    function Selected(AIndex: Integer; ACell: TTyRichCell): Boolean;
    procedure UseTable(ATable: TTyRichTable);
    procedure OriginalColumns;
    procedure CloseTable;
    function VisitCell(AIndex: Integer; ACell: TTyRichCell): Boolean;
    procedure ExpandLink(APos: TTyRichPos; var AFrom, ATo: TTyRichPos);
    procedure SetRange(AFrom, ALength: TTyRichPos);
    function PreviousNumber(AIndex: Integer; const AList: TTyListFormat): Integer;
    function NextNumber(AIndex: Integer; const AList: TTyListFormat): Integer;
    procedure InlineObject(AObject: TTyRichObject);
    procedure Runs(const ARuns: TTyRunArray; AText: PByte; ALen: PtrInt;
      AFrom, AStop: TTyRichPos);
    procedure Paragraph(AIndex: Integer; AData: Pointer; AText: PByte; ALen: PtrInt;
      var AContinue: Boolean);
    procedure Progress(ADone: Integer);
  public
    procedure Run(AContent: TTyRichContent; AVisitor: TTyRichVisitor;
      AWhole: Boolean; AFrom, ALength: TTyRichPos);
    destructor Destroy; override;
  end;

function CharInfo(const F: TTyCharFormat): TTyRichCharInfo;
begin
  Result.FontName := F.FontName;
  Result.Charset := F.Charset;
  Result.SizePt := F.SizeHalfPt / 2;
  Result.Bold := fsBold in F.Style;
  Result.Italic := fsItalic in F.Style;
  Result.Underline := fsUnderline in F.Style;
  Result.StrikeOut := F.Strike or (fsStrikeOut in F.Style);
  Result.Superscript := F.VertAlign = vaSuper;
  Result.Subscript := F.VertAlign = vaSub;
  Result.ProtectedText := F.ProtectedText;
  Result.Hidden := F.Hidden;
  Result.PositionPt := F.OffsetHalfPt / 2;
  Result.Color := F.Color;
  Result.Highlight := F.HighlightColor;
  if Result.Highlight = clNone then Result.Highlight := clDefault;
end;

function DocInfo(ADoc: TTyRichDocument): TTyRichDocInfo;
begin
  Result.PaperWidthTwips := ADoc.PaperWidth;
  Result.PaperHeightTwips := ADoc.PaperHeight;
  Result.MarginLeftTwips := ADoc.MarginLeft;
  Result.MarginRightTwips := ADoc.MarginRight;
  Result.DocumentColor := ADoc.DocumentColor;
  Result.DefaultChar := CharInfo(ADoc.DefaultCharFormat);
  Result.DefaultFontName := Result.DefaultChar.FontName;
  Result.DefaultSizePt := Result.DefaultChar.SizePt;
end;

function ParaInfo(AIndex: Integer; const F: TTyParaFormat; ANumber: Integer;
  const AMarker: string): TTyRichParaInfo;
var
  i: Integer;
begin
  Result.Index := AIndex;
  Result.Align := F.Align;
  Result.LeftPt := F.LeftIndent / 20;
  Result.FirstPt := F.FirstIndent / 20;
  Result.RightPt := F.RightIndent / 20;
  Result.SpaceBeforePt := F.SpaceBefore / 20;
  Result.SpaceAfterPt := F.SpaceAfter / 20;
  Result.LineSpacing := F.LineSpacing;
  if F.LineSpacing in [lsExact, lsAtLeast] then
    Result.LineSpacingValue := F.LineSpacingValue / 20
  else
    Result.LineSpacingValue := TyRichLineMultiple(F);
  Result.Shading := F.Shading;
  Result.RightToLeft := F.RtlPar;
  Result.Tabs := TyRichTabListOf(F.Tabs);
  SetLength(Result.TabLeaders, Length(F.Tabs));
  for i := 0 to High(F.Tabs) do Result.TabLeaders[i] := F.Tabs[i].Leader;
  Result.ListKind := F.List.Kind;
  Result.ListLevel := F.List.Level;
  Result.ListStart := F.List.StartAt;
  Result.ListBullet := F.List.Bullet;
  Result.ListNumber := ANumber;
  if F.List.Kind = lkNone then Result.ListMarker := ''
  else if (F.List.Kind = lkBullet) and (F.List.Bullet <> '') then
    Result.ListMarker := F.List.Bullet
  else if (F.List.Kind <> lkBullet) and (AMarker <> '') then Result.ListMarker := AMarker
  else Result.ListMarker := TyRichListMarkerText(F.List.Kind, F.List.Level, ANumber);
end;

{ A range can start in a list. Look back only for a level whose preceding
  item we have not visited. An outer item resets all deeper counters. }
function TContentWalk.PreviousNumber(AIndex: Integer; const AList: TTyListFormat): Integer;
const
  BatchSize = 64;
var
  i, first, last: Integer;
  prev: TTyListFormat;
begin
  Result := 0;
  // This level is still unknown: any items already visited were deeper.
  last := FFirst - 1;
  while last >= 0 do
  begin
    first := Max(0, last - BatchSize + 1);
    FDoc.BeginRead;
    try
      for i := last downto first do
      begin
        prev := FDoc.Formats.ParaFormat(FDoc.ParaFormatOf(i)).List;
        if (prev.Kind = lkNone) or (prev.Level < AList.Level) then Exit;
        if prev.Level > AList.Level then Continue;
        if prev.Kind <> AList.Kind then Exit;
        if prev.StartAt > 0 then
          Exit(Min(Int64(High(Integer)), Int64(Result) + prev.StartAt));
        Inc(Result);
      end;
    finally
      FDoc.EndRead;
    end;
    last := first - 1;
    // Looking back does not advance the number of selected paragraphs delivered.
    if last >= 0 then Progress(AIndex - FFirst);
  end;
end;

function TContentWalk.NextNumber(AIndex: Integer; const AList: TTyListFormat): Integer;
var
  k, i: Integer;
begin
  if AList.Kind = lkNone then
  begin
    FKnown := [0..CTyMaxListLevel];
    FillChar(FKind, SizeOf(FKind), 0);
    Exit(0);
  end;
  k := EnsureRange(AList.Level, 0, CTyMaxListLevel);
  for i := k + 1 to CTyMaxListLevel do
  begin
    Include(FKnown, i);
    FKind[i] := lkNone;
  end;
  if AList.Kind = lkBullet then Result := 0
  else if AList.StartAt > 0 then Result := AList.StartAt
  else
  begin
    if not (k in FKnown) then Result := PreviousNumber(AIndex, AList)
    else if FKind[k] = AList.Kind then Result := FNumber[k]
    else Result := 0;
    if Result < High(Integer) then Inc(Result);
  end;
  Include(FKnown, k);
  FKind[k] := AList.Kind;
  FNumber[k] := Result;
end;

{ Inside a nested field, walk out to the outermost hyperlink. Other fields
  can have a long result of their own, only part of which was selected. }
procedure TContentWalk.ExpandLink(APos: TTyRichPos; var AFrom, ATo: TTyRichPos);
var
  left, right: TTyRichPos;
  obj: TTyRichObject;
  url: string;
begin
  while FDoc.FieldRangeAt(APos, left, right) do
  begin
    obj := FDoc.ObjectAt(left);
    if (obj is TTyRichFieldMark) and
      TyRichLinkTarget(TyRichFieldInstruction(FDoc, TTyRichFieldMark(obj)), url) then
    begin
      if left < AFrom then AFrom := left;
      if right >= ATo then ATo := right + 1;
    end;
    APos := left;
  end;
end;

procedure TContentWalk.SetRange(AFrom, ALength: TTyRichPos);
var
  stop: TTyRichPos;
begin
  FLast := -1;
  if (ALength <= 0) or (AFrom >= FDoc.Text.Length) then Exit;
  if AFrom < 0 then
  begin
    Inc(ALength, AFrom);
    if ALength <= 0 then Exit;
    AFrom := 0;
  end;
  stop := AFrom + Min(ALength, FDoc.Text.Length - AFrom);
  ExpandLink(AFrom, AFrom, stop);
  ExpandLink(stop, AFrom, stop);
  FFirst := FDoc.Text.ParaOfPos(AFrom);
  FLast := FDoc.Text.ParaOfPos(stop - 1);
  FFrom := AFrom - FDoc.Text.ParaStart(FFirst);
  FStop := stop - FDoc.Text.ParaStart(FLast);
  ExpandCells;
end;

{ Keep the current table across the temporary paragraph values, never
  the values themselves. Build one grid, including the wide cells Word uses
  in place of horizontal merge marks. }
procedure TContentWalk.UseTable(ATable: TTyRichTable);
var
  rows: TTyRichRowList;
  i: Integer;
begin
  FTable := ATable;
  FTable.AddRef;
  rows := nil;
  SetLength(rows, FTable.RowCount);
  for i := 0 to High(rows) do rows[i] := FTable.Rows[i];
  FGrid := TyRichBuildGrid(rows);
  if FTable.ColBoundaryCount > FGrid.ColCount then OriginalColumns;
end;

{ A builder keeps its original column edges on the table. An edge can
  disappear from the display grid when every row spans it, or two edges
  are within the display's rounding tolerance. Use the original columns
  only if the rows still fit them exactly (a table edit may have moved them). }
procedure TContentWalk.OriginalColumns;
var
  edges, row: TTyRichEdges;
  i, j, k, n, left, shift: Integer;
begin
  n := FTable.ColBoundaryCount;
  left := FTable.Rows[0].Format.Row.LeftTwips;
  row := FTable.Rows[0].CellEdges;
  if Length(row) = 0 then Exit;
  shift := 0;
  if FTable.ColBoundaries[n - 1] <> row[High(row)] then shift := left;
  edges := nil;
  SetLength(edges, n + 1);
  edges[0] := left;
  for i := 1 to n do
  begin
    edges[i] := FTable.ColBoundaries[i - 1] + shift;
    if edges[i] <= edges[i - 1] then Exit;
  end;
  SetLength(FOriginalCols, FTable.RowCount);
  for i := 0 to FTable.RowCount - 1 do
  begin
    if FTable.Rows[i].Format.Row.LeftTwips <> left then Exit;
    row := FTable.Rows[i].CellEdges;
    SetLength(FOriginalCols[i], Length(row) + 1);
    k := 0;
    for j := 0 to High(row) do
    begin
      Inc(k);
      while (k <= n) and (edges[k] < row[j]) do Inc(k);
      if (k > n) or (edges[k] <> row[j]) then Exit;
      FOriginalCols[i][j + 1] := k;
    end;
    if k <> n then Exit;
  end;
  FOriginalEdges := edges;
end;

procedure TContentWalk.CloseTable;
begin
  if FTable = nil then Exit;
  if FCell <> nil then FVisitor.EndCell;
  if FRow <> nil then
  begin
    FVisitor.EndRow;
    FVisitor.EndTable;
  end;
  FCell := nil;
  FRow := nil;
  FreeAndNil(FGrid);
  FOriginalEdges := nil;
  FOriginalCols := nil;
  FTable.Release;
  FTable := nil;
end;

destructor TContentWalk.Destroy;
begin
  // If a callback raised, release our references without more callbacks.
  FGrid.Free;
  if FTable <> nil then FTable.Release;
  inherited Destroy;
end;

{ A selection may touch a continuation without touching its owner. Only
  the first selected row and the beginning of the next can add an earlier
  owner: every span continuing beyond those also crosses one of them. }
procedure TContentWalk.FindOwners(AFirstCell, ALastCell: TTyRichCell);
var
  r, c, firstRow, lastRow, first, last, n, p, q: Integer;
  g: TTyRichGridCell;
  owner, earliest: TTyRichCell;
begin
  firstRow := AFirstCell.Row.Index;
  lastRow := Min(FTable.RowCount - 1, firstRow + 1);
  if (ALastCell <> nil) and (ALastCell.Table = FTable) then
    lastRow := Min(lastRow, ALastCell.Row.Index);
  earliest := AFirstCell;
  for r := firstRow to lastRow do
  begin
    first := 0;
    if r = firstRow then first := AFirstCell.Index;
    last := FTable.Rows[r].CellCount - 1;
    if (ALastCell <> nil) and (ALastCell.Row = FTable.Rows[r]) then last := ALastCell.Index;
    for c := first to last do
    begin
      g := FGrid.CellOf(r, c);
      if not g.Covered or (g.Cell < 0) then Continue;
      if (g.Row > firstRow) or ((g.Row = firstRow) and (g.Cell >= AFirstCell.Index)) then Continue;
      n := Length(FEarlier);
      SetLength(FEarlier, n + 1);
      FEarlier[n] := g;
      owner := FTable.Rows[g.Row].Cells[g.Cell];
      if (g.Row < earliest.Row.Index) or
        ((g.Row = earliest.Row.Index) and (g.Cell < earliest.Index)) then earliest := owner;
    end;
  end;
  if (earliest <> AFirstCell) and FDoc.CellParas(FFirst, earliest, p, q) then FFirst := p;
end;

procedure TContentWalk.ExpandCells;
var
  first, last: TTyRichCell;
  p, q: Integer;
begin
  FDoc.BeginRead;
  try
    first := FDoc.CellAt(FFirst);
    last := FDoc.CellAt(FLast);
    if (first <> nil) and FDoc.CellParas(FFirst, first, p, q) then
    begin
      FFirst := p;
      FFrom := 0;
      FSelectedFirst := p;
      UseTable(first.Table);
      FindOwners(first, last);
    end;
    if (last <> nil) and FDoc.CellParas(FLast, last, p, q) then
    begin
      FLast := q;
      FStop := High(TTyRichPos);
    end;
  finally
    FDoc.EndRead;
  end;
end;

function TContentWalk.Selected(AIndex: Integer; ACell: TTyRichCell): Boolean;
var
  i: Integer;
begin
  if AIndex >= FSelectedFirst then Exit(True);
  for i := 0 to High(FEarlier) do
    if (ACell.Row.Index = FEarlier[i].Row) and (ACell.Index = FEarlier[i].Cell) then Exit(True);
  Result := False;
end;

function TContentWalk.VisitCell(AIndex: Integer; ACell: TTyRichCell): Boolean;
var
  t: TTyRichTableInfo;
  g: TTyRichGridCell;
  c: TTyRichCellInfo;
  fmt: TTyRichRowFormat;
  i: Integer;

  { On a merge in marks the last place carries the outer border.
    Inside a single wide cell there is no continuation to read. }
  procedure OuterBorder(ARow, ACol: Integer; ASide: TTyRichCellSide);
  var
    last: Integer;
    f: TTyRichRowFormat;
  begin
    last := FGrid.Cell(ARow, ACol).CoveredCell;
    f := FTable.Rows[ARow].Format;
    if (last >= 0) and (last < f.CellCount) then
      c.Props.Borders[ASide] := f.Cells[last].Props.Borders[ASide];
  end;

begin
  if ACell = nil then
  begin
    CloseTable;
    Exit(True);
  end;
  if ACell = FCell then Exit(True);
  if not Selected(AIndex, ACell) then Exit(False);
  if ACell.Table <> FTable then
  begin
    CloseTable;
    UseTable(ACell.Table);
  end;
  g := FGrid.CellOf(ACell.Row.Index, ACell.Index);
  { A range ending partway through a continuation needs only its owner.
    At the end of a covered row, still deliver the row and its properties
    so the next row starts below the span. }
  if g.Covered and not FWhole and (ACell.Index < ACell.Row.CellCount - 1) then Exit(False);
  if FCell <> nil then
  begin
    FVisitor.EndCell;
    FCell := nil;
  end;
  if FRow = nil then
  begin
    t := Default(TTyRichTableInfo);
    if FOriginalEdges = nil then
    begin
      SetLength(t.ColWidthsTwips, FGrid.ColCount);
      for i := 0 to FGrid.ColCount - 1 do t.ColWidthsTwips[i] := FGrid.ColWidth(i);
    end
    else
    begin
      SetLength(t.ColWidthsTwips, High(FOriginalEdges));
      for i := 0 to High(t.ColWidthsTwips) do
        t.ColWidthsTwips[i] := FOriginalEdges[i + 1] - FOriginalEdges[i];
    end;
    t.Align := FTable.Rows[0].Format.Row.Align;
    t.IndentTwips := FTable.Rows[0].Format.Row.LeftTwips;
    FVisitor.BeginTable(t);
  end;
  if FRow <> ACell.Row then
  begin
    if FRow <> nil then
    begin
      FVisitor.EndRow;
      { Starting in a continuation can bring in an owner several rows
        earlier. Preserve the intervening rows without unselected cells. }
      if not FWhole then
        for i := FRow.Index + 1 to ACell.Row.Index - 1 do
        begin
          FVisitor.BeginRow(FTable.Rows[i].Format.Row);
          FVisitor.EndRow;
        end;
    end;
    FRow := ACell.Row;
    FVisitor.BeginRow(FRow.Format.Row);
  end;
  if g.Covered then Exit(False);
  FCell := ACell;
  fmt := FRow.Format;
  c.Col := g.Col;
  c.ColSpan := Max(1, g.ColSpan);
  c.RowSpan := Max(1, g.RowSpan);
  c.WidthTwips := FGrid.Edge(g.Col + g.ColSpan) - FGrid.Edge(g.Col);
  if FOriginalEdges <> nil then
  begin
    i := ACell.Index;
    if g.ColSpan > 1 then i := Max(i, FGrid.Cell(g.Row, g.Col + g.ColSpan - 1).CoveredCell);
    c.Col := FOriginalCols[g.Row][ACell.Index];
    c.ColSpan := FOriginalCols[g.Row][i + 1] - c.Col;
    c.WidthTwips := FOriginalEdges[c.Col + c.ColSpan] - FOriginalEdges[c.Col];
  end;
  c.Props := TyRichEffectiveCellProps(fmt, ACell.Index, c.WidthTwips);
  if g.RowSpan > 1 then OuterBorder(g.Row + g.RowSpan - 1, g.Col, rcsBottom);
  if g.ColSpan > 1 then OuterBorder(g.Row, g.Col + g.ColSpan - 1, rcsRight);
  c.OwnPadding := (ACell.Index < fmt.CellCount) and
    (fmt.Cells[ACell.Index].Props.Valid * [rcpPadLeft..rcpPadBottom] <> []);
  c.HoldsNestedTable := FRow.HoldsNestedTable;
  FVisitor.BeginCell(c);
  Result := True;
end;

{ Only the destination word of a kept group determines its kind. In
  particular, a picture or field inside it is part of the same block. }
function OpaqueKind(const ABytes: RawByteString): TTyRichOpaqueKind;
var
  lex: TTyRtfLexer;
  token: TTyRtfToken;
  name: RawByteString;
begin
  Result := rokOther;
  lex.Init(PByte(Pointer(ABytes)), 0, Length(ABytes));
  while lex.Next(token) do
    case token.Kind of
      rtkGroupStart, rtkSymbol: Continue;
      rtkWord:
        begin
          name := Copy(ABytes, token.NameStart + 1, token.NameLen);
          case name of
            'footnote': Result := rokFootnote;
            'annotation', 'atrfstart', 'atrfend', 'atnid', 'atnauthor', 'atnref',
            'atndate', 'atnparent', 'atntime', 'atnicn': Result := rokAnnotation;
            'shp', 'shpgrp', 'do': Result := rokShape;
            'mmath': Result := rokEquation;
            'object': Result := rokObject;
            'field': Result := rokField;
          end;
          Exit;
        end;
    else
      Exit;
    end;
end;

procedure TContentWalk.InlineObject(AObject: TTyRichObject);
var
  field: TTyRichFieldMark;
  url: string;
  mark: TTyRichBookmarkMark;
  view: TTyRichPictureView;
  kept: TTyRichOpaque;
  info: TTyRichOpaqueInfo;
begin
  if AObject is TTyRichFieldMark then
  begin
    field := TTyRichFieldMark(AObject);
    if field.Kind = rfmOpen then
    begin
      if FDepth = Length(FIsLink) then SetLength(FIsLink, FDepth * 2 + 4);
      FIsLink[FDepth] := TyRichLinkTarget(TyRichFieldInstruction(FDoc, field), url);
      if FIsLink[FDepth] then FVisitor.BeginLink(url);
      Inc(FDepth);
    end
    else if FDepth > 0 then
    begin
      Dec(FDepth);
      if FIsLink[FDepth] then FVisitor.EndLink;
    end;
  end
  else if AObject is TTyRichBookmarkMark then
  begin
    mark := TTyRichBookmarkMark(AObject);
    if mark.Kind = rbmStart then FVisitor.BookmarkStart(mark.Name)
    else FVisitor.BookmarkEnd(mark.Name);
  end
  else if AObject is TTyRichPicture then
  begin
    view := TTyRichPictureView.Create;
    try
      view.FPicture := TTyRichPicture(AObject);
      FVisitor.Picture(view, FVisitor.FCurrentChar);
    finally
      view.Free;
    end;
  end
  else
  begin
    info := Default(TTyRichOpaqueInfo);
    if AObject is TTyRichOpaque then
    begin
      kept := TTyRichOpaque(AObject);
      info.Kind := OpaqueKind(kept.Bytes);
      info.DisplayText := kept.DisplayText;
      info.HasPicture := kept.DisplayPicture <> nil;
    end;
    FVisitor.Opaque(info);
  end;
end;

{ Runs use character positions. Move a byte cursor forward only, handing
  whole contiguous pieces of each run to Text between soft line breaks. }
procedure TContentWalk.Runs(const ARuns: TTyRunArray; AText: PByte; ALen: PtrInt;
  AFrom, AStop: TTyRichPos);
var
  i: Integer;
  pos, stop: TTyRichPos;
  p, start: PtrInt;
  code: Cardinal;

  procedure GiveText;
  var
    s: string;
  begin
    if p <= start then Exit;
    SetString(s, PAnsiChar(AText + start), p - start);
    FVisitor.Text(s, FVisitor.FCurrentChar);
  end;

begin
  pos := 0;
  p := 0;
  while (p < ALen) and (pos < AFrom) do
  begin
    Inc(p, TyRichNextChar(AText + p, ALen - p, code));
    Inc(pos);
  end;
  for i := 0 to High(ARuns) do
  begin
    if (p >= ALen) or (pos >= AStop) then Break;
    stop := AStop;
    if i < High(ARuns) then stop := Min(stop, ARuns[i + 1].Start);
    if pos >= stop then Continue;
    FVisitor.FCurrentChar := CharInfo(FDoc.Formats.CharFormat(ARuns[i].Format));
    if ARuns[i].Obj <> nil then
    begin
      InlineObject(ARuns[i].Obj);
      Inc(p, TyRichNextChar(AText + p, ALen - p, code));
      Inc(pos);
      Continue;
    end;
    start := p;
    while (p < ALen) and (pos < stop) do
    begin
      if AText[p] = 11 then
      begin
        GiveText;
        FVisitor.LineBreak;
        start := p + 1;
      end;
      if AText[p] < 128 then Inc(p)
      else Inc(p, TyRichNextChar(AText + p, ALen - p, code));
      Inc(pos);
    end;
    GiveText;
  end;
end;

procedure TContentWalk.Progress(ADone: Integer);
begin
  if Assigned(FProgress) and not FProgress(ADone, FLast - FFirst + 1) then Abort;
end;

function TContentWalk.FileMarkerGone(AIndex: Integer): Boolean;
begin
  if FMarkersBefore >= 0 then Result := AIndex >= FMarkersBefore
  else Result := FDoc.Modified;
end;

procedure TContentWalk.Paragraph(AIndex: Integer; AData: Pointer; AText: PByte;
  ALen: PtrInt; var AContinue: Boolean);
var
  fmt, number: Integer;
  chars: TTyRunArray;
  cell: TTyRichCell;
  pf: TTyParaFormat;
  first, stop: TTyRichPos;
  marker: string;
begin
  if not FDoc.ReadValue(AData, fmt, chars, cell) then
  begin
    FDoc.EnsureParsed(AIndex);
    AData := ParagraphValue(FDoc, AIndex);
    FDoc.ReadValue(AData, fmt, chars, cell);
  end;
  pf := FDoc.Formats.ParaFormat(fmt);
  marker := FDoc.ValueListText(AData);
  { A range may need earlier list items. Hold just this value across that
    lookup, so each batch can release the intervals it read. }
  if not FWhole then HoldValue(FDoc, AData);
  try
    number := NextNumber(AIndex, pf.List);
    FDoc.BeginRead;
    try
      if VisitCell(AIndex, cell) then
      begin
        if (marker <> '') and FileMarkerGone(AIndex) then marker := '';
        first := 0;
        stop := High(TTyRichPos);
        if AIndex = FFirst then first := FFrom;
        if AIndex = FLast then stop := FStop;
        FVisitor.FCurrentChar := CharInfo(FDoc.Formats.CharFormat(chars[0].Format));
        FVisitor.BeginParagraph(ParaInfo(AIndex, pf, number, marker));
        Runs(chars, AText, ALen, first, stop);
        FVisitor.EndParagraph;
      end;
    finally
      FDoc.EndRead;
    end;
  finally
    if not FWhole then ReleaseValue(FDoc, AData);
  end;
  Progress(AIndex - FFirst + 1);
end;

procedure TContentWalk.Run(AContent: TTyRichContent; AVisitor: TTyRichVisitor;
  AWhole: Boolean; AFrom, ALength: TTyRichPos);
begin
  FDoc := AContent.FDocument;
  FMarkersBefore := AContent.FileMarkersBefore;
  FProgress := AContent.OnProgress;
  FVisitor := AVisitor;
  FWhole := AWhole;
  FDoc.BeginSave;
  try
    if AWhole then
    begin
      FLast := AContent.ParagraphCount - 1;
      FStop := High(TTyRichPos);
    end
    else SetRange(AFrom, ALength);
    Progress(0);
    FVisitor.BeginDocument(DocInfo(FDoc));
    if FLast >= FFirst then FDoc.Text.WalkParaTexts(FFirst, FLast, @Paragraph, True);
    CloseTable;
    FVisitor.EndDocument;
  finally
    FDoc.EndSave;
  end;
end;

constructor TTyRichContent.Create(ADocument: TTyRichDocument);
begin
  inherited Create;
  FDocument := ADocument;
  FMarkersBefore := -1;
end;

function TTyRichContent.ParagraphCount: Integer;
begin
  Result := FDocument.Text.ParaCount;
end;

procedure TTyRichContent.Walk(AVisitor: TTyRichVisitor);
var
  w: TContentWalk;
begin
  w := TContentWalk.Create;
  try
    w.Run(Self, AVisitor, True, 0, 0);
  finally
    w.Free;
  end;
end;

procedure TTyRichContent.WalkRange(AFrom, ALength: TTyRichPos; AVisitor: TTyRichVisitor);
var
  w: TContentWalk;
begin
  w := TContentWalk.Create;
  try
    w.Run(Self, AVisitor, False, AFrom, ALength);
  finally
    w.Free;
  end;
end;

constructor TTyRichBuilderVisitor.Create(ABuilder: TTyRichBuilder);
begin
  inherited Create;
  FBuilder := ABuilder;
end;

procedure TTyRichBuilderVisitor.BeginDocument(const AInfo: TTyRichDocInfo);
begin
  FNextParagraph := False;
  FInTable := False;
  FListLevels := [];
  FLinkURL := '';
  FLinkBuilt := False;
  FBuilder.DefaultFont(AInfo.DefaultFontName, AInfo.DefaultSizePt);
  FBuilder.DocumentColor(AInfo.DocumentColor);
  FBuilder.PageSetup(AInfo.PaperWidthTwips, AInfo.PaperHeightTwips,
    AInfo.MarginLeftTwips, AInfo.MarginRightTwips);
end;

procedure TTyRichBuilderVisitor.SetChar(const AChar: TTyRichCharInfo);
begin
  FBuilder.Reset.Font(AChar.FontName, AChar.SizePt).Bold(AChar.Bold).Italic(AChar.Italic);
  FBuilder.Underline(AChar.Underline).StrikeOut(AChar.StrikeOut).Hidden(AChar.Hidden);
  FBuilder.Superscript(AChar.Superscript).Subscript(AChar.Subscript);
  FBuilder.Color(AChar.Color).Highlight(AChar.Highlight);
end;

procedure TTyRichBuilderVisitor.BeginParagraph(const APara: TTyRichParaInfo);
var
  i, start: Integer;
  tabs: TTyTabStops;
begin
  { A new builder and each Cell have already opened their first paragraph.
    A Paragraph immediately after EndTable takes the one it opened. }
  if FNextParagraph then
  begin
    SetChar(CurrentChar);
    FBuilder.Paragraph;
  end;
  FNextParagraph := True;
  if APara.ListKind = lkBullet then FBuilder.Bullet(APara.ListLevel, APara.ListBullet)
  else if APara.ListKind <> lkNone then
  begin
    start := APara.ListStart;
    // The preceding item on this level may be outside a range.
    if (start = 0) and (APara.ListNumber > 1) and not (APara.ListLevel in FListLevels) then
      start := APara.ListNumber;
    FBuilder.Numbered(APara.ListKind, APara.ListLevel, start);
    Include(FListLevels, APara.ListLevel);
  end;
  // A list gives a hanging indent of its own. The paragraph can override it.
  FBuilder.Align(APara.Align).Indent(APara.LeftPt, APara.FirstPt, APara.RightPt);
  FBuilder.Spacing(APara.SpaceBeforePt, APara.SpaceAfterPt).RightToLeft(APara.RightToLeft);
  case APara.LineSpacing of
    lsAtLeast: FBuilder.LineSpacingAtLeast(APara.LineSpacingValue);
    lsExact: FBuilder.LineSpacingExact(APara.LineSpacingValue);
  else
    FBuilder.LineSpacing(APara.LineSpacingValue);
  end;
  if not FInTable then FBuilder.Shading(APara.Shading);
  tabs := TyRichTabsOf(APara.Tabs, nil);
  for i := 0 to High(tabs) do
    FBuilder.Tab(APara.Tabs.Tabs[i].Offset, tabs[i].Align, APara.TabLeaders[i]);
end;

procedure TTyRichBuilderVisitor.EndParagraph;
begin
  CloseLink;  // a field across paragraphs: one link per part, the next opened at its content
end;

procedure TTyRichBuilderVisitor.Text(const S: string; const AChar: TTyRichCharInfo);
begin
  OpenLink;
  SetChar(AChar);
  FBuilder.Text(S);
end;

procedure TTyRichBuilderVisitor.LineBreak;
begin
  Text(#10, CurrentChar);
end;

procedure TTyRichBuilderVisitor.Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo);
begin
  OpenLink;  // a picture in a link's result stays in it
  SetChar(AChar);
  // the image file's bytes as they are, whatever its format: nothing decoded or re-encoded
  TBuilderAccess(FBuilder).PictureBytesAsIs(APicture.FPicture.MakeImageData,
    APicture.PictureFormat, APicture.WidthPt, APicture.HeightPt);
end;

procedure TTyRichBuilderVisitor.BeginLink(const AURL: string);
begin
  CloseLink;
  FLinkURL := AURL;
  FLinkChar := CurrentChar;
end;

procedure TTyRichBuilderVisitor.OpenLink;
begin
  if (FLinkURL = '') or FLinkBuilt then Exit;
  SetChar(FLinkChar);
  FBuilder.LinkStart(FLinkURL);
  FLinkBuilt := True;
end;

procedure TTyRichBuilderVisitor.CloseLink;
begin
  if not FLinkBuilt then Exit;
  FBuilder.LinkEnd;
  FLinkBuilt := False;
end;

procedure TTyRichBuilderVisitor.EndLink;
begin
  CloseLink;
  FLinkURL := '';
end;

procedure TTyRichBuilderVisitor.BookmarkStart(const AName: string);
begin
  CloseLink;
  SetChar(CurrentChar);
  FBuilder.BookmarkStart(AName);
end;

procedure TTyRichBuilderVisitor.BookmarkEnd(const AName: string);
begin
  CloseLink;
  SetChar(CurrentChar);
  FBuilder.BookmarkEnd(AName);
end;

procedure TTyRichBuilderVisitor.Opaque(const AInfo: TTyRichOpaqueInfo);
begin
  if AInfo.DisplayText <> '' then Text(AInfo.DisplayText, CurrentChar);
end;

procedure TTyRichBuilderVisitor.BeginTable(const ATable: TTyRichTableInfo);
begin
  if FNextParagraph then FBuilder.Paragraph;
  FBuilder.Table(ATable.ColWidthsTwips);
  if (ATable.Align <> rraLeft) or (ATable.IndentTwips <> 0) then
    FBuilder.TableAlign(ATable.Align, ATable.IndentTwips);
  FOccupiedUntil := nil;
  SetLength(FOccupiedUntil, Length(ATable.ColWidthsTwips));
  FRow := -1;
  FInTable := True;
end;

procedure TTyRichBuilderVisitor.BeginRow(const ARow: TTyRichRowProps);
begin
  Inc(FRow);
  FCol := 0;
  if FRow > 0 then FBuilder.Row(Abs(ARow.HeightTwips), ARow.HeightTwips < 0);
end;

{ A range gives only the cells touched. Supply empty places for missing
  columns, leaving the continuation of a span to the builder itself. }
procedure TTyRichBuilderVisitor.FillCells(ATo: Integer);
begin
  while FCol < ATo do
  begin
    if FOccupiedUntil[FCol] <= FRow then FBuilder.Cell;
    Inc(FCol);
  end;
end;

procedure TTyRichBuilderVisitor.BeginCell(const ACell: TTyRichCellInfo);
var
  i: Integer;
  side: TTyRichCellSide;
  border: TTyRichBorder;
begin
  FillCells(ACell.Col);
  FBuilder.Cell(ACell.ColSpan, ACell.RowSpan);
  for i := FCol to FCol + ACell.ColSpan - 1 do FOccupiedUntil[i] := FRow + ACell.RowSpan;
  Inc(FCol, ACell.ColSpan);
  FNextParagraph := False;
  with ACell.Props do
  begin
    if Shading <> clNone then FBuilder.Shading(Shading);
    if VAlign <> rcvTop then FBuilder.CellVAlign(VAlign);
    if ACell.OwnPadding then
      FBuilder.CellPadding(Pad[rcsLeft], Pad[rcsTop], Pad[rcsRight], Pad[rcsBottom]);
    for side := Low(TTyRichCellSide) to High(TTyRichCellSide) do
    begin
      border := Borders[side];
      if not TyRichSameBorder(border, TyRichBorder(rbsSingle, 10, clDefault)) then
        FBuilder.CellBorders([side], border.Style, border.WidthTwips, border.Color);
    end;
  end;
end;

procedure TTyRichBuilderVisitor.EndRow;
begin
  FillCells(Length(FOccupiedUntil));
end;

procedure TTyRichBuilderVisitor.EndTable;
var
  i, rows: Integer;
begin
  // A selected cell may extend below the last selected row.
  rows := 0;
  for i := 0 to High(FOccupiedUntil) do rows := Max(rows, FOccupiedUntil[i]);
  while FRow + 1 < rows do
  begin
    Inc(FRow);
    FCol := 0;
    FBuilder.Row;
    FillCells(Length(FOccupiedUntil));
  end;
  FBuilder.EndTable;
  FOccupiedUntil := nil;
  FInTable := False;
  FNextParagraph := True;
end;

end.
