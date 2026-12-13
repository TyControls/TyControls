unit tyControls.Print.RichEdit;

{ RichEdit printing uses Lazarus Printer4Lazarus. See
  tyControls.Print.RichEdit.Preview for the page setup and preview UI. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, BGRABitmap, tyControls.RichEdit,
  tyControls.RichEdit.Model, tyControls.RichEdit.Layout;

type
  { The page belongs to the renderer. Use it during the call or take a copy.
    Page numbers start at 1. The document is read-only for the duration. }
  TTyRichPageEvent = procedure(ANumber: Integer; APage: TBGRABitmap) of object;

  { Counting the pages, or sending them to the printer. }
  TTyRichPrintStage = (rpsCounting, rpsPrinting);
  { Asked after each page counted or sent: ADone pages so far, ATotal the pages a job sends
    (0 while counting). ACancel True stops: counting or the job ends with
    ETyRichPrintCancelled, a job aborted on the printer (Printer.Abort). }
  TTyRichPrintProgressEvent = procedure(Sender: TObject; AStage: TTyRichPrintStage;
    ADone, ATotal: Integer; var ACancel: Boolean) of object;
  { The user cancelled counting or printing (an EAbort: silent where nobody catches it). }
  ETyRichPrintCancelled = class(EAbort);

  TTyRichPrintPages = class;
  { Page ANumber, painted, before it is handed on: a whole sheet when the pages have one
    (TTyRichPrintPages.SetSheet). }
  TTyRichSheetPageEvent = procedure(Sender: TTyRichPrintPages; ANumber: Integer;
    APage: TBGRABitmap) of object;

  { A short-lived print layout. The editor must outlive it. Holds the document
    read-only, or owns an independent copy of just its selection. Only the
    paragraph and vertical offset at each page break are kept between calls. }
  TTyRichPrintPages = class
  private
    FDocument: TTyRichDocument;
    FSelection: Boolean;
    FLayout: TTyRichLayouter;
    FStyle: TTyRichPaintStyle;
    FWidth, FHeight, FPPI: Integer;
    FStarts: array of record
      Para, Offset: Integer;
    end;
    FCaretPos: Int64;
    FCaretPage, FPageCount: Integer;
    FTable: TTyRichTable;
    FTableZoom: Single;
    FOnProgress: TTyRichPrintProgressEvent;
    FOnDrawPage: TTyRichSheetPageEvent;
    FSheetWidth, FSheetHeight, FLeft, FTop: Integer;
    FCollate: Boolean;
    function PrintZoom(APara: Integer): Single;
    procedure PageBreaks(ABlock: TTyBlockLayout; out ABreaks: TIntegerDynArray;
      out AAfter: Boolean);
    function MovesWhole(ABlock: TTyBlockLayout; AY: Integer): Boolean;
    procedure Walk(AFirst, ALast: Integer; APage: TTyRichPageEvent);
    function GetPageCount: Integer;
    function GetCaretPage: Integer;
    procedure CheckRange(AFirst, ALast: Integer);
  public
    constructor Create(AEdit: TTyCustomRichEdit; AWidth, AHeight, APPI: Integer;
      ASelection: Boolean = False);
    destructor Destroy; override;
    { Inclusive, 1-based. Only the requested pages are painted. }
    procedure Render(AFirst, ALast: Integer; APage: TTyRichPageEvent);
    { Destination is relative to the printer's printable origin, in device pixels. }
    procedure Print(const ACaption: string; AFirst, ALast: Integer; const ADestination: TRect);
    property PageCount: Integer read GetPageCount;
    property CaretPage: Integer read GetCaretPage;
    { See TTyRichPrintProgressEvent. }
    property OnProgress: TTyRichPrintProgressEvent read FOnProgress write FOnProgress;
    { The document position at the top of page APage, and the page position APos is on
      (both after counting; positions of the printed document - the selection's copy for
      selection pages). }
    function PagePos(APage: Integer): Int64;
    function PageOfPos(APos: Int64): Integer;
    { Calls OnProgress; raises ETyRichPrintCancelled when it cancels. }
    procedure Report(AStage: TTyRichPrintStage; ADone, ATotal: Integer);
    { Pages are whole sheets AWidth x AHeight (white paper) with the body at (ALeft, ATop),
      instead of the body alone. }
    procedure SetSheet(AWidth, AHeight, ALeft, ATop: Integer);
    { Called with each painted page before the caller gets it: a header or a page number
      drawn here is on the page the caller shows or prints. }
    property OnDrawPage: TTyRichSheetPageEvent read FOnDrawPage write FOnDrawPage;
    { Copies the job sends itself (the driver cannot make them, Printer.CanRenderCopies
      False): True, the range again for each copy; False, each page Copies times. True by
      default; TTyRichEditPrinter sets the print dialog's Collate. }
    property Collate: Boolean read FCollate write FCollate;
  end;

  TTyRichEditPrintHelper = class helper for TTyCustomRichEdit
    procedure Print(const ACaption: string);
  end;

const
  { The longest paragraph that prints, in characters: a longer one is refused (EPrinter,
    rsPrnParagraphTooLong) before any page is laid out, so the memory a layout takes stays
    bounded (the view lays out CRichMaxParaLayoutChars and shows a notice line instead). }
  CRichPrintMaxParaChars = 2000000;

{ How many times a document's paragraphs were walked for one longer than
  CRichPrintMaxParaChars (for the tests: once per content). }
function TyRichPrintParagraphScans: Int64;

{ Width and height are the printable rectangle in pixels at APPI. }
procedure TyRichRenderPages(AEdit: TTyCustomRichEdit; AWidth, AHeight, APPI: Integer;
  APage: TTyRichPageEvent);
{ Resolution for a sheet measured in inches. Bound memory even for large paper. }
function TyRichPrintPPI(AWidth, AHeight: Double; ADevicePPI: Integer): Integer;

implementation

uses
  Math, Graphics, Printers, OSPrinters, BGRABitmapTypes, tyControls.Print.Dialogs,
  tyControls.RichEdit.RtfWrite,
  tyControls.RichEdit.RtfRead, tyControls.StrConsts, tyControls.Print.StrConsts;

const
  MaxPagePixels = 16 * 1024 * 1024;

var
  GParagraphScans: Int64;
  // the last whole document whose paragraphs passed the length check, and its content
  GCheckedDoc: Int64;
  GCheckedState: Int64;
  GCheckedParas: Integer;
  GCheckedLength: Int64;

function TyRichPrintParagraphScans: Int64;
begin
  Result := GParagraphScans;
end;

function TyRichPrintPPI(AWidth, AHeight: Double; ADevicePPI: Integer): Integer;
begin
  if (AWidth <= 0) or (AHeight <= 0) or (ADevicePPI <= 0) then
    raise EPrinter.Create(rsPrnInvalidPage);
  Result := Min(300, ADevicePPI);
  while AWidth * AHeight * Sqr(Result) > MaxPagePixels do
  begin
    Result := Result div 2;
    if Result = 0 then raise EPrinter.Create(rsPrnInvalidPage);
  end;
end;

constructor TTyRichPrintPages.Create(AEdit: TTyCustomRichEdit; AWidth, AHeight,
  APPI: Integer; ASelection: Boolean);
var
  stream: TMemoryStream;
  i: Integer;
begin
  inherited Create;
  FCollate := True;
  if (AEdit = nil) or (AWidth <= 0) or (AHeight <= 0) or (APPI <= 0) or
    (Int64(AWidth) * AHeight > MaxPagePixels) then
    raise EArgumentException.Create(rsPrnInvalidPage);
  AEdit.FinishLoading;
  if AEdit.Document.Incomplete then raise ETyRichEdit.Create(rsRichEditRefusedIncomplete);
  AEdit.UpdateView;
  FWidth := AWidth;
  FHeight := AHeight;
  FPPI := APPI;
  FSelection := ASelection;
  if FSelection then
  begin
    if AEdit.SelLength = 0 then raise EArgumentException.Create(rsPrnInvalidPage);
    FDocument := TTyRichDocument.Create;
    stream := TMemoryStream.Create;
    try
      TyRichSaveRtfRange(AEdit.Document, stream, AEdit.SelStart, AEdit.SelLength);
      stream.Position := 0;
      TyRichLoadRtfFull(FDocument, stream);
    finally
      stream.Free;
    end;
  end
  else
  begin
    FCaretPos := AEdit.CaretIndex;
    FDocument := AEdit.Document;
    FDocument.BeginSave;
  end;
  FLayout := TTyRichLayouter.Create(TTyRichBgraDevice.Create, True);
  FLayout.BaseFontName := AEdit.Layouter.BaseFontName;
  FLayout.BaseFontSizeHalfPt := AEdit.Layouter.BaseFontSizeHalfPt;
  FLayout.BaseFontStyle := AEdit.Layouter.BaseFontStyle;
  FLayout.OnFallbackFont := AEdit.Layouter.OnFallbackFont;
  { Paper shows every paragraph whole: no cut (the view's guard) and no notice line. A
    paragraph longer than printing lays out is refused here, before any page. }
  { The walk is one lookup a paragraph: a document's content that passed it once (the same
    document (its Serial), ContentState, paragraph count and length) is not walked again. A selection's copy is
    new each time and small. }
  if FSelection or (GCheckedDoc <> FDocument.Serial) or
    (GCheckedState <> FDocument.ContentState) or (GCheckedParas <> FDocument.Text.ParaCount) or
    (GCheckedLength <> FDocument.Text.Length) then
  begin
    Inc(GParagraphScans);
    for i := 0 to FDocument.Text.ParaCount - 1 do
      if FDocument.Text.ParaLength(i) > CRichPrintMaxParaChars then
        raise EPrinter.CreateFmt(rsPrnParagraphTooLong,
          [i + 1, Int64(FDocument.Text.ParaLength(i)), CRichPrintMaxParaChars]);
    if not FSelection then
    begin
      GCheckedDoc := FDocument.Serial;
      GCheckedState := FDocument.ContentState;
      GCheckedParas := FDocument.Text.ParaCount;
      GCheckedLength := FDocument.Text.Length;
    end;
  end;
  FLayout.MaxParaChars := CRichPrintMaxParaChars;
  { A page break ends its line: the text after it starts the next page. }
  FLayout.EndLinesAtPageBreaks := True;
  FStyle := TyRichDefaultPaintStyle;
  FStyle.HasGround := True;
  FStyle.Ground := AEdit.DocumentColor;
  if (FStyle.Ground = clNone) or (FStyle.Ground = clDefault) then FStyle.Ground := clWhite;
  FStyle.TableBorder := TyRichAutoInk(FStyle);
end;

destructor TTyRichPrintPages.Destroy;
begin
  FLayout.Free;
  if FSelection then FDocument.Free
  else if Assigned(FDocument) then FDocument.EndSave;
  inherited Destroy;
end;

{ A fixed-width table can be wider than the page body. Use ONE scale for
  every row, including merged cells and rows that start on another page.
  Text outside the table keeps its own font size and normal line wrapping. }
function TTyRichPrintPages.PrintZoom(APara: Integer): Single;
var
  cell: TTyRichCell;
  edges: TTyRichEdges;
  runs: TTyRunArray;
  pf: TTyParaFormat;
  i, widest, ow, oh: Integer;
  need: Int64;
begin
  cell := FDocument.CellAt(APara);
  if cell = nil then
  begin
    { A paragraph with an object (a picture) wider than the body: one scale for the
      paragraph, as for a wide table, so the picture is on paper whole. }
    Result := 1;
    widest := 0;
    runs := FDocument.RunsOf(APara);
    for i := 0 to High(runs) do
      if (runs[i].Obj <> nil) and runs[i].Obj.DisplaySize(ow, oh) then
        widest := Max(widest, ow);
    if widest = 0 then Exit;
    pf := FDocument.Formats.ParaFormat(FDocument.ParaFormatOf(APara));
    need := Int64(widest) + Max(0, pf.LeftIndent + Max(0, pf.FirstIndent)) +
      Max(0, pf.RightIndent);
    if TyRichTwipsToPx(need, FPPI, 1) > FWidth then
      Result := FWidth * 1440.0 / (Double(need) * FPPI);
    Exit;
  end;
  if cell.Row.Table <> FTable then
  begin
    FTable := cell.Row.Table;
    widest := 0;
    for i := 0 to FTable.RowCount - 1 do
    begin
      edges := FTable.Rows[i].CellEdges;
      if Length(edges) > 0 then widest := Max(widest, edges[High(edges)]);
    end;
    FTableZoom := 1;
    if TyRichTwipsToPx(widest, FPPI, 1) > FWidth then
      FTableZoom := FWidth * 1440.0 / (Double(widest) * FPPI);
  end;
  Result := FTableZoom;
end;

{ Where paragraph block ABlock asks for a new page (block offsets, rising), and whether it
  asks for one after its end, as Word 16 prints the same RTF. A table row asks nothing: breaks
  inside a cell are ignored, as Word ignores them. \pagebb: before the block. A manual page
  break (\page) or a section break (\sect, unless the section after it is continuous,
  \sbknone) ends its line (the print layouter's EndLinesAtPageBreaks): the page ends after
  that line, so each break is a page of its own. One pass over the paragraph's runs. }
procedure TTyRichPrintPages.PageBreaks(ABlock: TTyBlockLayout; out ABreaks: TIntegerDynArray;
  out AAfter: Boolean);
var
  p: TTyParaLayout;
  runs: TTyRunArray;
  i, line: Integer;

  procedure Add(AOffset: Integer);
  begin
    if (Length(ABreaks) > 0) and (ABreaks[High(ABreaks)] >= AOffset) then Exit;
    SetLength(ABreaks, Length(ABreaks) + 1);
    ABreaks[High(ABreaks)] := AOffset;
  end;

begin
  ABreaks := nil;
  AAfter := False;
  if not (ABlock is TTyParaLayout) or (FDocument.CellAt(ABlock.FirstPara) <> nil) then Exit;
  p := TTyParaLayout(ABlock);
  if rprPageBreakBefore in TyRichPaginationRules(
    FDocument.Formats.ParaFormat(FDocument.ParaFormatOf(ABlock.FirstPara))) then Add(0);
  runs := FDocument.RunsOf(ABlock.FirstPara);
  for i := 0 to High(runs) do
  begin
    if (runs[i].Obj = nil) or (runs[i].Start >= p.ShownChars) or
      not TyRichIsPrintBreak(runs[i].Obj) then Continue;
    // hidden text is not laid out: a break in it is none (as the print layouter has it)
    if FDocument.Formats.CharFormat(runs[i].Format).Hidden then Continue;
    line := p.LineOfPos(runs[i].Start);
    if line < p.LineCount - 1 then Add(p.Lines[line + 1].Top)
    else AAfter := True;
  end;
end;

{ Paragraph ABlock, at the top of a block on a page already holding something (AY > 0), goes
  to the next page whole: \keep - it would be split here and fits on a page; \keepn - it,
  the \keepn paragraphs right after it and the first line of the paragraph after those would
  not all fit here and fit on a page. }
function TTyRichPrintPages.MovesWhole(ABlock: TTyBlockLayout; AY: Integer): Boolean;
var
  rules: TTyRichPaginationRules;
  h, total, next: Integer;
  nb: TTyBlockLayout;
  more: Boolean;
begin
  Result := False;
  if (AY <= 0) or not (ABlock is TTyParaLayout) or
    (FDocument.CellAt(ABlock.FirstPara) <> nil) then Exit;
  rules := TyRichPaginationRules(
    FDocument.Formats.ParaFormat(FDocument.ParaFormatOf(ABlock.FirstPara)));
  if rprKeepTogether in rules then
  begin
    h := ABlock.Height - TTyParaLayout(ABlock).SpaceAfter;
    if (AY + h > FHeight) and (h <= FHeight) then Exit(True);
  end;
  if not (rprKeepWithNext in rules) then Exit;
  total := ABlock.Height;
  next := ABlock.LastPara + 1;
  more := True;
  while more and (total <= FHeight) do
  begin
    if next >= FDocument.Text.ParaCount then Exit;   // nothing to keep it with
    nb := FLayout.LayoutBlock(FDocument, next, FWidth, FPPI, PrintZoom(next));
    try
      { The next paragraph starts a page anyway (\pagebb): keeping with it is moot. }
      if (nb is TTyParaLayout) and (FDocument.CellAt(next) = nil) and
        (rprPageBreakBefore in TyRichPaginationRules(
          FDocument.Formats.ParaFormat(FDocument.ParaFormatOf(next)))) then Exit(False);
      more := (nb is TTyParaLayout) and (FDocument.CellAt(next) = nil) and
        (rprKeepWithNext in TyRichPaginationRules(
          FDocument.Formats.ParaFormat(FDocument.ParaFormatOf(next))));
      if more then Inc(total, nb.Height)
      else if nb is TTyParaLayout then
        Inc(total, TTyParaLayout(nb).Lines[0].Top + TTyParaLayout(nb).Lines[0].Height)
      else Inc(total, nb.Height);
      next := nb.LastPara + 1;
    finally
      nb.Release;
    end;
  end;
  Result := (total <= FHeight) and (AY + total > FHeight);
end;

procedure TTyRichPrintPages.Walk(AFirst, ALast: Integer; APage: TTyRichPageEvent);
var
  block: TTyBlockLayout;
  page: TBGRABitmap;
  para, number, y, offset, take, caretPara, caretY, next, i: Integer;
  breaks: TIntegerDynArray;
  breakAfter, pending: Boolean;

  procedure StartPage;
  begin
    Inc(number);
    y := 0;
    if Assigned(APage) then
    begin
      if FSheetWidth > 0 then
      begin
        page.Fill(BGRAWhite);
        page.FillRect(FLeft, FTop, FLeft + FWidth, FTop + FHeight,
          ColorToBGRA(ColorToRGB(FStyle.Ground)), dmSet);
      end
      else page.Fill(ColorToBGRA(ColorToRGB(FStyle.Ground)));
      FLayout.BeginPaintPass;
    end
    else
    begin
      if number > Length(FStarts) then SetLength(FStarts, Max(16, 2 * Length(FStarts)));
      FStarts[number - 1].Para := para;
      FStarts[number - 1].Offset := offset;
      if number > 1 then Report(rpsCounting, number - 1, 0);
    end;
  end;

  { A row that fits on a fresh page stays whole. Split a paragraph between lines.
    A single line or row taller than the page must be painted in slices. }
  function Fit(ASpace: Integer): Integer;
  var
    p: TTyParaLayout;
    line: TTyRichLine;
  begin
    if ASpace <= 0 then Exit(0);
    Result := block.Height - offset;
    if Result <= ASpace then Exit;
    if block is TTyParaLayout then
    begin
      p := TTyParaLayout(block);
      { Space after the last line ends at the page boundary. Space before
        the first line travels with it when we start a fresh page. }
      if Result - p.SpaceAfter <= ASpace then Exit(ASpace);
      line := p.Lines[p.LineAtY(offset + ASpace)];
      if (line.Top > offset) and (line.Top > p.SpaceBefore) then
        Exit(line.Top - offset);
    end;
    if y > 0 then Exit(0);
    Result := ASpace;
  end;

  function BreakAt(AOffset: Integer): Boolean;
  var
    k: Integer;
  begin
    for k := 0 to High(breaks) do
      if breaks[k] = AOffset then Exit(True);
    Result := False;
  end;

  procedure Emit;
  begin
    if Assigned(FOnDrawPage) then FOnDrawPage(Self, number, page);
    APage(number, page);
  end;

begin
  page := nil;
  number := AFirst - 1;
  para := 0;
  offset := 0;
  if AFirst > 1 then
  begin
    para := FStarts[AFirst - 1].Para;
    offset := FStarts[AFirst - 1].Offset;
  end;
  caretPara := -1;
  if not Assigned(APage) then
  begin
    caretPara := FDocument.Text.ParaOfPos(FCaretPos);
    FCaretPage := 1;
  end;
  pending := False;
  try
    if Assigned(APage) then
      if FSheetWidth > 0 then page := TBGRABitmap.Create(FSheetWidth, FSheetHeight)
      else page := TBGRABitmap.Create(FWidth, FHeight);
    StartPage;
    while para < FDocument.Text.ParaCount do
    begin
      block := FLayout.LayoutBlock(FDocument, para, FWidth, FPPI, PrintZoom(para));
      try
        PageBreaks(block, breaks, breakAfter);
        { A break the block before asked for after itself, or a paragraph that goes to the
          next page whole: a new page before this block (at the top of a page: nothing). }
        if (offset = 0) and (pending or MovesWhole(block, y)) and not BreakAt(0) then
        begin
          SetLength(breaks, Length(breaks) + 1);
          for i := High(breaks) downto 1 do breaks[i] := breaks[i - 1];
          breaks[0] := 0;
        end;
        pending := False;
        caretY := -1;
        if (caretPara >= para) and (caretPara <= block.LastPara) then
          caretY := block.CaretRect(FCaretPos - FDocument.Text.ParaStart(para)).Top;
        while offset < block.Height do
        begin
          if (y > 0) and BreakAt(offset) then
          begin
            if Assigned(APage) then Emit;
            if number = ALast then Exit;
            StartPage;
            Continue;
          end;
          { Up to the next break when that fits, else as much as fits. }
          next := MaxInt;
          for i := 0 to High(breaks) do
            if breaks[i] > offset then
            begin
              next := breaks[i];
              Break;
            end;
          if (next < MaxInt) and (next - offset <= FHeight - y) then take := next - offset
          else take := Fit(FHeight - y);
          if take > 0 then
          begin
            if (caretY >= offset) and (caretY < offset + take) then FCaretPage := number;
            if Assigned(APage) then
              block.Paint(page, FLeft, FTop + y - offset,
                Rect(FLeft, FTop + y, FLeft + FWidth, FTop + y + take), FStyle, 0, 0);
            Inc(offset, take);
            Inc(y, take);
            if (block is TTyParaLayout) and
              (offset >= block.Height - TTyParaLayout(block).SpaceAfter) then Break;
          end;
          if (offset < block.Height) and not BreakAt(offset) then
          begin
            if Assigned(APage) then Emit;
            if number = ALast then Exit;
            StartPage;
          end;
        end;
        pending := breakAfter;
        para := block.LastPara + 1;
        offset := 0;
      finally
        block.Release;
      end;
    end;
    { A break at the document's end: an empty last page, as Word prints it. }
    if pending then
    begin
      if Assigned(APage) then Emit;
      if number = ALast then Exit;
      StartPage;
    end;
    if Assigned(APage) then Emit
    else
    begin
      Report(rpsCounting, number, 0);
      FPageCount := number;
    end;
  finally
    page.Free;
  end;
end;

function TTyRichPrintPages.PagePos(APage: Integer): Int64;
var
  block: TTyBlockLayout;
  para: Integer;
begin
  CheckRange(APage, APage);
  para := FStarts[APage - 1].Para;
  if para >= FDocument.Text.ParaCount then Exit(FDocument.Text.Length);
  block := FLayout.LayoutBlock(FDocument, para, FWidth, FPPI, PrintZoom(para));
  try
    Result := FDocument.Text.ParaStart(para) + block.PosAtPoint(0, FStarts[APage - 1].Offset);
  finally
    block.Release;
  end;
end;

function TTyRichPrintPages.PageOfPos(APos: Int64): Integer;
var
  block: TTyBlockLayout;
  para, first, y, i: Integer;
begin
  GetPageCount;
  APos := EnsureRange(APos, 0, FDocument.Text.Length);
  para := FDocument.Text.ParaOfPos(APos);
  block := FLayout.LayoutBlock(FDocument, para, FWidth, FPPI, PrintZoom(para));
  try
    first := block.FirstPara;
    y := block.CaretRect(APos - FDocument.Text.ParaStart(first)).Top;
  finally
    block.Release;
  end;
  Result := 1;
  for i := 2 to FPageCount do
    if (FStarts[i - 1].Para < first) or
      ((FStarts[i - 1].Para = first) and (FStarts[i - 1].Offset <= y)) then
      Result := i
    else Break;
end;

procedure TTyRichPrintPages.SetSheet(AWidth, AHeight, ALeft, ATop: Integer);
begin
  if (ALeft < 0) or (ATop < 0) or (ALeft + FWidth > AWidth) or (ATop + FHeight > AHeight) or
    (Int64(AWidth) * AHeight > MaxPagePixels) then
    raise EArgumentException.Create(rsPrnInvalidPage);
  FSheetWidth := AWidth;
  FSheetHeight := AHeight;
  FLeft := ALeft;
  FTop := ATop;
end;

procedure TTyRichPrintPages.Report(AStage: TTyRichPrintStage; ADone, ATotal: Integer);
var
  cancel: Boolean;
begin
  if not Assigned(FOnProgress) then Exit;
  cancel := False;
  FOnProgress(Self, AStage, ADone, ATotal, cancel);
  if cancel then raise ETyRichPrintCancelled.Create(rsPrnCancelled);
end;

function TTyRichPrintPages.GetPageCount: Integer;
begin
  if FPageCount = 0 then Walk(1, MaxInt, nil);
  Result := FPageCount;
end;

function TTyRichPrintPages.GetCaretPage: Integer;
begin
  GetPageCount;
  Result := FCaretPage;
end;

procedure TTyRichPrintPages.CheckRange(AFirst, ALast: Integer);
begin
  if (AFirst < 1) or (ALast < AFirst) or (ALast > PageCount) then
    raise EArgumentException.CreateFmt(rsPrnInvalidRange, [PageCount]);
end;

procedure TTyRichPrintPages.Render(AFirst, ALast: Integer; APage: TTyRichPageEvent);
begin
  if not Assigned(APage) then raise EArgumentException.Create(rsPrnInvalidPage);
  CheckRange(AFirst, ALast);
  Walk(AFirst, ALast, APage);
end;

procedure TyRichRenderPages(AEdit: TTyCustomRichEdit; AWidth, AHeight, APPI: Integer;
  APage: TTyRichPageEvent);
var
  pages: TTyRichPrintPages;
begin
  if not Assigned(APage) then raise EArgumentException.Create(rsPrnInvalidPage);
  pages := TTyRichPrintPages.Create(AEdit, AWidth, AHeight, APPI);
  try
    { Streaming callers need no page index or counting pass. }
    pages.Walk(1, MaxInt, APage);
  finally
    pages.Free;
  end;
end;

type
  TPrintJob = class
    Device: TPrinter;
    Destination: TRect;
    FirstPage: Integer;
    Pages: TTyRichPrintPages;
    Done, Total: Integer;
    { Times each page is sent (copies the job makes, not collated). }
    Repeats: Integer;
    procedure Page(ANumber: Integer; APage: TBGRABitmap);
    procedure Run(const ACaption: string; AFirst, ALast: Integer;
      APages: TTyRichPrintPages; AEdit: TTyCustomRichEdit);
  end;

procedure TPrintJob.Page(ANumber: Integer; APage: TBGRABitmap);
var
  i: Integer;
begin
  for i := 1 to Max(1, Repeats) do
  begin
    if Done > 0 then Device.NewPage;
    APage.Draw(Device.Canvas, Destination, True);
    Inc(Done);
    { A cancel raises here, between pages: Run aborts the job. }
    if Assigned(Pages) then Pages.Report(rpsPrinting, Done, Total);
  end;
end;

procedure TPrintJob.Run(const ACaption: string; AFirst, ALast: Integer;
  APages: TTyRichPrintPages; AEdit: TTyCustomRichEdit);
var
  savedTitle: string;
  dpi: Integer;
  w, h: Double;
  copies, c: Integer;
begin
  Device := Printer;
  if TyPrinterCount(Device) = 0 then raise EPrinter.Create(rsPrnNoPrinter);
  if Device.Printing then raise EPrinter.Create(rsPrnBusy);
  { A driver that cannot make copies gets each one sent, collated. }
  copies := 1;
  if not Device.CanRenderCopies then copies := Max(1, Device.Copies);
  FirstPage := AFirst;
  Pages := APages;
  Done := 0;
  Total := (ALast - AFirst + 1) * copies;
  savedTitle := Device.Title;
  try
    Device.Title := ACaption;
    try
      Device.BeginDoc;
      if Assigned(APages) then
        if not APages.Collate then
        begin
          Repeats := copies;
          APages.Render(AFirst, ALast, @Page);
        end
        else
          for c := 1 to copies do APages.Render(AFirst, ALast, @Page)
      else
      begin
        { The original Print helper uses the whole printable rectangle. }
        if (Device.XDPI <= 0) or (Device.YDPI <= 0) then
          raise EPrinter.Create(rsPrnInvalidPage);
        Destination := Rect(0, 0, Device.PageWidth, Device.PageHeight);
        w := Destination.Right / Device.XDPI;
        h := Destination.Bottom / Device.YDPI;
        dpi := TyRichPrintPPI(w, h, Min(Device.XDPI, Device.YDPI));
        for c := 1 to copies do
          TyRichRenderPages(AEdit, Round(w * dpi), Round(h * dpi), dpi, @Page);
      end;
      Device.EndDoc;
    except
      if Device.Printing then Device.Abort;
      raise;
    end;
  finally
    Device.Title := savedTitle;
  end;
end;

procedure TTyRichPrintPages.Print(const ACaption: string; AFirst, ALast: Integer;
  const ADestination: TRect);
var
  job: TPrintJob;
begin
  CheckRange(AFirst, ALast);
  if IsRectEmpty(ADestination) then raise EArgumentException.Create(rsPrnInvalidPage);
  job := TPrintJob.Create;
  try
    job.Destination := ADestination;
    job.Run(ACaption, AFirst, ALast, Self, nil);
  finally
    job.Free;
  end;
end;

procedure TTyRichEditPrintHelper.Print(const ACaption: string);
var
  job: TPrintJob;
begin
  job := TPrintJob.Create;
  try
    job.Run(ACaption, 1, MaxInt, nil, Self);
  finally
    job.Free;
  end;
end;

end.
