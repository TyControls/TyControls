unit tyControls.Print.RichEdit;

{ The printer is optional. Only applications using this unit need Printer4Lazarus.
  Both preview and printing use the document layouter at a fixed scale, independently
  of the editor's scroll position, selection, zoom and in-progress composition. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, BGRABitmap, tyControls.RichEdit;

type
  { The page belongs to the renderer. Use it during the call or take a copy.
    Page numbers start at 1. The document is read-only for the duration. }
  TTyRichPageEvent = procedure(ANumber: Integer; APage: TBGRABitmap) of object;

  TTyRichEditPrintHelper = class helper for TTyCustomRichEdit
    procedure Print(const ACaption: string);
  end;

{ Width and height are the printable rectangle in pixels at APPI. }
procedure TyRichRenderPages(AEdit: TTyCustomRichEdit; AWidth, AHeight, APPI: Integer;
  APage: TTyRichPageEvent);

implementation

uses
  Math, Graphics, Printers, OSPrinters, BGRABitmapTypes, tyControls.RichEdit.Model,
  tyControls.RichEdit.Layout, tyControls.StrConsts, tyControls.Print.StrConsts;

const
  MaxPagePixels = 16 * 1024 * 1024;

procedure TyRichRenderPages(AEdit: TTyCustomRichEdit; AWidth, AHeight, APPI: Integer;
  APage: TTyRichPageEvent);
var
  doc: TTyRichDocument;
  layout: TTyRichLayouter;
  block: TTyBlockLayout;
  page: TBGRABitmap;
  style: TTyRichPaintStyle;
  para, number, y, offset, take, available: Integer;

  procedure StartPage;
  begin
    Inc(number);
    y := 0;
    page.Fill(ColorToBGRA(ColorToRGB(style.Ground)));
    layout.BeginPaintPass;
  end;

  procedure NextPage;
  begin
    APage(number, page);
    StartPage;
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
  if (AEdit = nil) or not Assigned(APage) or (AWidth <= 0) or (AHeight <= 0) or
    (APPI <= 0) or (Int64(AWidth) * AHeight > MaxPagePixels) then
    raise EArgumentException.Create(rsPrnInvalidPage);
  AEdit.FinishLoading;
  doc := AEdit.Document;
  if doc.Incomplete then raise ETyRichEdit.Create(rsRichEditRefusedIncomplete);
  AEdit.UpdateView;
  layout := TTyRichLayouter.Create(TTyRichBgraDevice.Create, True);
  page := nil;
  doc.BeginSave;
  try
    layout.BaseFontName := AEdit.Layouter.BaseFontName;
    layout.BaseFontSizeHalfPt := AEdit.Layouter.BaseFontSizeHalfPt;
    layout.BaseFontStyle := AEdit.Layouter.BaseFontStyle;
    layout.OnFallbackFont := AEdit.Layouter.OnFallbackFont;
    style := TyRichDefaultPaintStyle;
    style.HasGround := True;
    style.Ground := AEdit.DocumentColor;
    if (style.Ground = clNone) or (style.Ground = clDefault) then style.Ground := clWhite;
    style.TableBorder := TyRichAutoInk(style);
    page := TBGRABitmap.Create(AWidth, AHeight);
    number := 0;
    StartPage;
    para := 0;
    while para < doc.Text.ParaCount do
    begin
      block := layout.LayoutBlock(doc, para, AWidth, APPI, 1);
      try
        offset := 0;
        while offset < block.Height do
        begin
          available := AHeight - y;
          take := Fit(available);
          if take = 0 then
          begin
            NextPage;
            Continue;
          end;
          block.Paint(page, 0, y - offset, Rect(0, y, AWidth, y + take), style, 0, 0);
          Inc(offset, take);
          Inc(y, take);
          if (block is TTyParaLayout) and
            (offset >= block.Height - TTyParaLayout(block).SpaceAfter) then Break;
          if offset < block.Height then NextPage;
        end;
        para := block.LastPara + 1;
      finally
        block.Release;
      end;
    end;
    APage(number, page);
  finally
    doc.EndSave;
    page.Free;
    layout.Free;
  end;
end;

type
  TPrintJob = class
    Device: TPrinter;
    procedure Page(ANumber: Integer; APage: TBGRABitmap);
  end;

procedure TPrintJob.Page(ANumber: Integer; APage: TBGRABitmap);
begin
  if ANumber > 1 then Device.NewPage;
  APage.Draw(Device.Canvas, Rect(0, 0, Device.PageWidth, Device.PageHeight), True);
end;

procedure TTyRichEditPrintHelper.Print(const ACaption: string);
var
  job: TPrintJob;
  device: TPrinter;
  savedTitle: string;
  dpi, w, h: Integer;
begin
  device := Printer;
  if (device = nil) or (device.Printers.Count = 0) then
    raise EPrinter.Create(rsPrnNoPrinter);
  if device.Printing then raise EPrinter.Create(rsPrnBusy);
  job := TPrintJob.Create;
  savedTitle := device.Title;
  try
    job.Device := device;
    device.Title := ACaption;
    try
      device.BeginDoc;
      { Respect unequal X and Y resolutions. Bound memory to one raster page,
        even for a 1200 dpi printer. }
      if (device.XDPI <= 0) or (device.YDPI <= 0) then
        raise EPrinter.Create(rsPrnInvalidPage);
      dpi := Min(300, Min(device.XDPI, device.YDPI));
      repeat
        w := Round(device.PageWidth * Double(dpi) / device.XDPI);
        h := Round(device.PageHeight * Double(dpi) / device.YDPI);
        if (Int64(w) * h <= MaxPagePixels) or (dpi = 1) then Break;
        dpi := dpi div 2;
      until False;
      TyRichRenderPages(Self, w, h, dpi, @job.Page);
      device.EndDoc;
    except
      if device.Printing then device.Abort;
      raise;
    end;
  finally
    device.Title := savedTitle;
    job.Free;
  end;
end;

end.
