unit test.print.richedit;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Controller, tyControls.RichEdit;

type
  TTyRichPrintTest = class(TTestCase)
  private
    C: TTyStyleController;
    R: TTyRichEdit;
    Count, InkPages, FirstInkY: Integer;
    Stop, SelectionCopy: Boolean;
    procedure Load(const ARtf: RawByteString);
    procedure Page(ANumber: Integer; APage: TBGRABitmap);
    procedure CheckLastCell(ANumber: Integer; APage: TBGRABitmap);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure WholeDocumentAcrossPages;
    procedure TableInkAndNoHiddenGlyphs;
    procedure PageBreakPreservesParagraphSpacing;
    procedure TrailingSpaceNeedsNoExtraPage;
    procedure FailedPageUnlocksDocument;
    procedure RenderOnlyRequestedPages;
    procedure CaretInsideWrappedParagraph;
    procedure SelectionHasItsOwnPages;
    procedure PrinterMarginsAndOrientation;
    procedure PreviewWithoutPrinter;
    procedure WideTableKeepsLastColumn;
    procedure SendOnlyRequestedPages;
  end;

implementation

uses
  Printers, Graphics, Types, tyControls.Print.RichEdit, tyControls.Print.RichEdit.Preview,
  test.print.fakeprinter;

procedure TTyRichPrintTest.SetUp;
begin
  C := TTyStyleController.Create(nil);
  R := TTyRichEdit.Create(nil);
  R.Controller := C;
  R.SetBounds(0, 0, 180, 80);
  Count := 0;
  InkPages := 0;
  Stop := False;
end;

procedure TTyRichPrintTest.TearDown;
begin
  R.Free;
  C.Free;
end;

procedure TTyRichPrintTest.Page(ANumber: Integer; APage: TBGRABitmap);
var
  x, y: Integer;
begin
  Inc(Count);
  AssertEquals(Count, ANumber);
  AssertEquals('lock applies to the rendered document', not SelectionCopy, R.Document.Saving);
  if Stop then raise EAbort.Create('stop');
  for y := 0 to APage.Height - 1 do
    for x := 0 to APage.Width - 1 do
      if APage.GetPixel(x, y) <> BGRAWhite then
      begin
        FirstInkY := y;
        Inc(InkPages);
        Exit;
      end;
end;

procedure TTyRichPrintTest.WholeDocumentAcrossPages;
var
  s: TStringList;
  i: Integer;
begin
  s := TStringList.Create;
  try
    for i := 1 to 30 do s.Add('line ' + IntToStr(i));
    R.Lines := s;
  finally
    s.Free;
  end;
  R.SelStart := 2;
  R.SelLength := 2;
  R.Zoom := 200;
  TyRichRenderPages(R, 320, 150, 96, @Page);
  AssertTrue('the last page beyond the view', Count > 1);
  AssertEquals('no blank page', Count, InkPages);
  AssertEquals('ne', R.SelText);
  AssertEquals(200, R.Zoom);
end;

procedure TTyRichPrintTest.Load(const ARtf: RawByteString);
var
  st: TStringStream;
begin
  st := TStringStream.Create(ARtf);
  try
    R.LoadFromStream(st, rfRtf);
    R.FinishLoading;
  finally
    st.Free;
  end;
end;

procedure TTyRichPrintTest.TableInkAndNoHiddenGlyphs;
begin
  Load('{\rtf1\v only hidden}');
  TyRichRenderPages(R, 320, 300, 96, @Page);
  AssertEquals('no ink', 0, InkPages);
  AssertEquals(1, Count);
  R.Lines.Clear;
  AssertTrue(R.InsertTable(2, 2));
  Count := 0;
  TyRichRenderPages(R, 640, 300, 96, @Page);
  AssertEquals('table borders', 1, InkPages);
end;

procedure TTyRichPrintTest.PageBreakPreservesParagraphSpacing;
var
  expectedY: Integer;
begin
  { At 96 dpi each line takes 32 pixels. There are only 18 pixels left
    for the second paragraph, which needs a 16-pixel gap and a full line. }
  Load('{\rtf1\fs20\sl-480\slmult0\sb240 second}');
  TyRichRenderPages(R, 320, 50, 96, @Page);
  AssertEquals(1, InkPages);
  expectedY := FirstInkY;
  Count := 0;
  InkPages := 0;
  Load('{\rtf1\fs20\sl-480\slmult0 first\par\sb240 second}');
  TyRichRenderPages(R, 320, 50, 96, @Page);
  AssertEquals(2, Count);
  AssertEquals(2, InkPages);
  AssertEquals('space before the second paragraph', expectedY, FirstInkY);
end;

procedure TTyRichPrintTest.TrailingSpaceNeedsNoExtraPage;
begin
  Load('{\rtf1\fs20\sl-480\slmult0\sa480 last}');
  TyRichRenderPages(R, 320, 50, 96, @Page);
  AssertEquals(1, Count);
  AssertEquals(1, InkPages);
end;

procedure TTyRichPrintTest.FailedPageUnlocksDocument;
begin
  R.Lines.Text := 'abc';
  Stop := True;
  try
    TyRichRenderPages(R, 200, 100, 96, @Page);
    Fail('a page must have been offered');
  except
    on EAbort do ;
  end;
  AssertFalse(R.Document.Saving);
  R.SelectAll;
  R.SelText := 'ok';
  AssertEquals('ok', R.Lines[0]);
end;

procedure TTyRichPrintTest.RenderOnlyRequestedPages;
var
  pages: TTyRichPrintPages;
begin
  Load('{\rtf1\fs20\sl-480\slmult0 one\par two\par three\par four}');
  R.CaretIndex := 9;
  pages := TTyRichPrintPages.Create(R, 320, 50, 96);
  try
    AssertEquals(4, pages.PageCount);
    AssertEquals(3, pages.CaretPage);
    Count := 1;  // callback expects page 2 first, never a leading blank page
    pages.Render(2, 3, @Page);
    AssertEquals(3, Count);
    AssertEquals(2, InkPages);
    Count := 0;
    pages.Render(1, 1, @Page);
    AssertEquals(1, Count);
    try
      pages.Render(1, 5, @Page);
      Fail('reject a stale range before output');
    except
      on EArgumentException do ;
    end;
    AssertEquals(1, Count);
  finally
    pages.Free;
  end;
  AssertFalse(R.Document.Saving);
end;

procedure TTyRichPrintTest.CaretInsideWrappedParagraph;
var
  pages: TTyRichPrintPages;
begin
  R.Lines.Text := StringOfChar('X', 200);
  R.CaretIndex := 199;
  pages := TTyRichPrintPages.Create(R, 110, 48, 96);
  try
    AssertTrue(pages.PageCount > 2);
    AssertEquals(pages.PageCount, pages.CaretPage);
    Count := pages.PageCount - 1;
    pages.Render(pages.PageCount, pages.PageCount, @Page);
    AssertEquals(1, InkPages);
  finally
    pages.Free;
  end;
end;

procedure TTyRichPrintTest.SelectionHasItsOwnPages;
var
  pages: TTyRichPrintPages;
begin
  Load('{\rtf1\fs20\sl-480\slmult0 one\par\b two\b0\par three}');
  R.SelStart := 4;
  R.SelLength := 3;
  SelectionCopy := True;
  pages := TTyRichPrintPages.Create(R, 320, 50, 96, True);
  try
    AssertEquals(1, pages.PageCount);
    pages.Render(1, 1, @Page);
    AssertEquals(1, InkPages);
  finally
    pages.Free;
  end;
  AssertEquals('two', R.SelText);
  AssertFalse(R.Document.Saving);
end;

procedure TTyRichPrintTest.PrinterMarginsAndOrientation;
var
  job: TTyRichEditPrinter;
  sheet: TTyRichPrintSheet;
  fake: TFakePrinter;
begin
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TTyRichEditPrinter.Create(nil);
  try
    job.RichEdit := R;
    sheet := job.Sheet;
    AssertTrue(sheet.Width < sheet.Height);
    AssertEquals(300, sheet.PPI);
    AssertEquals(300, sheet.Content.Top);
    AssertEquals('subtract device offset once', 600 - 120, sheet.OutputRect.Top);
    job.PageDialog.MarginLeft := 0;
    job.PageDialog.MarginTop := 0;
    sheet := job.Sheet;
    AssertEquals(0, sheet.OutputRect.Left);
    AssertEquals(0, sheet.OutputRect.Top);
    AssertEquals(50, sheet.Content.Left);
    AssertEquals(60, sheet.Content.Top);
    fake.Orientation := poLandscape;
    sheet := job.Sheet;
    AssertTrue(sheet.Width > sheet.Height);
    AssertTrue(sheet.OutputRect.Right <= fake.PageWidth);
    AssertTrue(sheet.OutputRect.Bottom <= fake.PageHeight);
    job.PageDialog.MarginLeft := 31000;
    try
      job.Sheet;
      Fail('margins cannot consume the whole page');
    except
      on EPrinter do ;
    end;
    AssertFalse(fake.Printing);
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

procedure TTyRichPrintTest.PreviewWithoutPrinter;
var
  job: TTyRichEditPrinter;
  sheet: TTyRichPrintSheet;
  fake: TFakePrinter;
begin
  fake := NewEmptyFakePrinter;
  UseFakePrinter(fake);
  job := TTyRichEditPrinter.Create(nil);
  try
    job.RichEdit := R;
    sheet := job.Sheet;
    AssertTrue(sheet.Width > 0);
    AssertTrue(sheet.Height > 0);
    AssertTrue(sheet.Content.Left > 0);
    AssertTrue(sheet.Content.Right < sheet.Width);
    AssertFalse(sheet.CanPrint);
    FreeAndNil(R);
    AssertNull(job.RichEdit);
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

procedure TTyRichPrintTest.CheckLastCell(ANumber: Integer; APage: TBGRABitmap);
var
  x, y: Integer;
  pixel: TBGRAPixel;
begin
  for y := 0 to APage.Height - 1 do
    for x := APage.Width div 2 to APage.Width - 1 do
    begin
      pixel := APage.GetPixel(x, y);
      if (pixel.red > 180) and (pixel.green < 100) then
      begin
        Inc(InkPages);
        Exit;
      end;
    end;
end;

procedure TTyRichPrintTest.WideTableKeepsLastColumn;
begin
  { The row shrinks to 45%. Give LAST a fixed size so even a thin font
    paints solid red pixels after scaling, independent of font fallback. }
  Load('{\rtf1{\colortbl;\red255\green0\blue0;}\trowd\cellx6000\cellx12000' +
    '\pard\intbl first\cell\pard\intbl\cf1\fs40 LAST\cell\row}');
  TyRichRenderPages(R, 360, 200, 96, @CheckLastCell);
  AssertEquals('right cell would be wholly outside the paper at 100%', 1, InkPages);
  AssertEquals('print layout does not edit the table', 12000,
    R.Document.CellAt(0).Row.Boundaries[1]);
end;

type
  { A real LCL printer canvas backed by a bitmap, never the system spooler. }
  TMemoryPrinterCanvas = class(TPrinterCanvas)
  public
    Image: TBitmap;
    Started, Finished: Integer;
    RejectPage, WasAborted: Boolean;
    procedure BeginDoc; override;
    procedure BeginPage; override;
    procedure EndDoc; override;
    destructor Destroy; override;
  end;

procedure TMemoryPrinterCanvas.BeginDoc;
begin
  inherited BeginDoc;
  if Image = nil then Image := TBitmap.Create;
  Image.SetSize(340, 80);
  Handle := Image.Canvas.Handle;
end;

procedure TMemoryPrinterCanvas.BeginPage;
begin
  inherited BeginPage;
  Inc(Started);
  if RejectPage then raise EAbort.Create('paper jam');
end;

procedure TMemoryPrinterCanvas.EndDoc;
begin
  Handle := 0;
  { LCL clears Aborted immediately after the driver finishes EndDoc. }
  WasAborted := Printer.Aborted;
  Inc(Finished);
  inherited EndDoc;
end;

destructor TMemoryPrinterCanvas.Destroy;
begin
  Handle := 0;
  Image.Free;
  inherited Destroy;
end;

procedure TTyRichPrintTest.SendOnlyRequestedPages;
var
  pages: TTyRichPrintPages;
  fake: TFakePrinter;
  canvas: TMemoryPrinterCanvas;
begin
  Load('{\rtf1\fs20\sl-480\slmult0 one\par two\par three\par four}');
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  try
    fake.CanvasClass := TMemoryPrinterCanvas;
    fake.Title := 'saved';
    canvas := TMemoryPrinterCanvas(fake.Canvas);
    pages := TTyRichPrintPages.Create(R, 320, 50, 96);
    try
      pages.Print('test', 2, 3, Rect(10, 15, 330, 65));
      AssertEquals('no empty leading sheet', 2, canvas.Started);
      AssertEquals(1, canvas.Finished);
      AssertFalse(fake.Printing);
      AssertEquals('saved', fake.Title);
      try
        pages.Print('stale', 3, 5, Rect(10, 15, 330, 65));
        Fail('page range invalid after paper change');
      except
        on EArgumentException do ;
      end;
      AssertEquals('invalid range starts no job', 2, canvas.Started);
      canvas.RejectPage := True;
      try
        pages.Print('rejected', 1, 1, Rect(10, 15, 330, 65));
        Fail('expected the printer to fail');
      except
        on EAbort do ;
      end;
      AssertTrue('job aborted on device failure', canvas.WasAborted);
      AssertEquals(2, canvas.Finished);
      AssertFalse(fake.Printing);
      AssertEquals('saved', fake.Title);
    finally
      pages.Free;
    end;
  finally
    PutBackPrinter;
    fake.Free;
  end;
end;

initialization
  RegisterTest(TTyRichPrintTest);
end.
