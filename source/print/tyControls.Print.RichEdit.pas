unit tyControls.Print.RichEdit;

{ Only users of this optional package need Printer4Lazarus. See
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
    function PrintZoom(APara: Integer): Single;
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
  end;

  TTyRichEditPrintHelper = class helper for TTyCustomRichEdit
    procedure Print(const ACaption: string);
  end;

{ Width and height are the printable rectangle in pixels at APPI. }
procedure TyRichRenderPages(AEdit: TTyCustomRichEdit; AWidth, AHeight, APPI: Integer;
  APage: TTyRichPageEvent);
{ Resolution for a sheet measured in inches. Bound memory even for large paper. }
function TyRichPrintPPI(AWidth, AHeight: Double; ADevicePPI: Integer): Integer;

implementation

uses
  Math, Graphics, Printers, OSPrinters, BGRABitmapTypes, tyControls.RichEdit.RtfWrite,
  tyControls.RichEdit.RtfRead, tyControls.StrConsts, tyControls.Print.StrConsts;

const
  MaxPagePixels = 16 * 1024 * 1024;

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
begin
  inherited Create;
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
  i, widest: Integer;
begin
  cell := FDocument.CellAt(APara);
  if cell = nil then Exit(1);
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

procedure TTyRichPrintPages.Walk(AFirst, ALast: Integer; APage: TTyRichPageEvent);
var
  block: TTyBlockLayout;
  page: TBGRABitmap;
  para, number, y, offset, take, caretPara, caretY: Integer;

  procedure StartPage;
  begin
    Inc(number);
    y := 0;
    if Assigned(APage) then
    begin
      page.Fill(ColorToBGRA(ColorToRGB(FStyle.Ground)));
      FLayout.BeginPaintPass;
    end
    else
    begin
      if number > Length(FStarts) then SetLength(FStarts, Max(16, 2 * Length(FStarts)));
      FStarts[number - 1].Para := para;
      FStarts[number - 1].Offset := offset;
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
  try
    if Assigned(APage) then page := TBGRABitmap.Create(FWidth, FHeight);
    StartPage;
    while para < FDocument.Text.ParaCount do
    begin
      block := FLayout.LayoutBlock(FDocument, para, FWidth, FPPI, PrintZoom(para));
      try
        caretY := -1;
        if (caretPara >= para) and (caretPara <= block.LastPara) then
          caretY := block.CaretRect(FCaretPos - FDocument.Text.ParaStart(para)).Top;
        while offset < block.Height do
        begin
          take := Fit(FHeight - y);
          if take > 0 then
          begin
            if (caretY >= offset) and (caretY < offset + take) then FCaretPage := number;
            if Assigned(APage) then
              block.Paint(page, 0, y - offset, Rect(0, y, FWidth, y + take), FStyle, 0, 0);
            Inc(offset, take);
            Inc(y, take);
            if (block is TTyParaLayout) and
              (offset >= block.Height - TTyParaLayout(block).SpaceAfter) then Break;
          end;
          if offset < block.Height then
          begin
            if Assigned(APage) then APage(number, page);
            if number = ALast then Exit;
            StartPage;
          end;
        end;
        para := block.LastPara + 1;
        offset := 0;
      finally
        block.Release;
      end;
    end;
    if Assigned(APage) then APage(number, page)
    else FPageCount := number;
  finally
    page.Free;
  end;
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
    procedure Page(ANumber: Integer; APage: TBGRABitmap);
    procedure Run(const ACaption: string; AFirst, ALast: Integer;
      APages: TTyRichPrintPages; AEdit: TTyCustomRichEdit);
  end;

procedure TPrintJob.Page(ANumber: Integer; APage: TBGRABitmap);
begin
  if ANumber > FirstPage then Device.NewPage;
  APage.Draw(Device.Canvas, Destination, True);
end;

procedure TPrintJob.Run(const ACaption: string; AFirst, ALast: Integer;
  APages: TTyRichPrintPages; AEdit: TTyCustomRichEdit);
var
  savedTitle: string;
  dpi: Integer;
  w, h: Double;
begin
  Device := Printer;
  if (Device = nil) or (Device.Printers.Count = 0) then
    raise EPrinter.Create(rsPrnNoPrinter);
  if Device.Printing then raise EPrinter.Create(rsPrnBusy);
  FirstPage := AFirst;
  savedTitle := Device.Title;
  try
    Device.Title := ACaption;
    try
      Device.BeginDoc;
      if Assigned(APages) then
        APages.Render(AFirst, ALast, @Page)
      else
      begin
        { The original Print helper uses the whole printable rectangle. }
        if (Device.XDPI <= 0) or (Device.YDPI <= 0) then
          raise EPrinter.Create(rsPrnInvalidPage);
        Destination := Rect(0, 0, Device.PageWidth, Device.PageHeight);
        w := Destination.Right / Device.XDPI;
        h := Destination.Bottom / Device.YDPI;
        dpi := TyRichPrintPPI(w, h, Min(Device.XDPI, Device.YDPI));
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
