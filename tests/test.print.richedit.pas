unit test.print.richedit;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Controller, tyControls.RichEdit, tyControls.Print.RichEdit,
  tyControls.Print.RichEdit.Preview;

type
  TTyRichPrintTest = class(TTestCase)
  private
    C: TTyStyleController;
    R: TTyRichEdit;
    Count, InkPages, FirstInkY: Integer;
    Reds, Drawn: string;
    Sums: array of Int64;
    Stop, SelectionCopy: Boolean;
    FPage: TBGRABitmap;
    procedure MarkPage(Sender: TObject; ACanvas: TCanvas; const ASheet: TTyRichPrintSheet;
      APage, APageCount: Integer);
    procedure SheetPage(ANumber: Integer; APage: TBGRABitmap);
    procedure KeepPage(ANumber: Integer; APage: TBGRABitmap);
    procedure NoteDrawn(Sender: TTyRichPrintPages; ANumber: Integer; APage: TBGRABitmap);
    procedure FailingDraw(Sender: TObject; ACanvas: TCanvas; const ASheet: TTyRichPrintSheet;
      APage, APageCount: Integer);
    procedure Load(const ARtf: RawByteString);
    procedure Page(ANumber: Integer; APage: TBGRABitmap);
    procedure CheckLastCell(ANumber: Integer; APage: TBGRABitmap);
    procedure RedPage(ANumber: Integer; APage: TBGRABitmap);
    procedure SumPage(ANumber: Integer; APage: TBGRABitmap);
    { Pages of ARtf at 96 dpi, AWidth x AHeight, one letter a page: R where it has red ink,
      - where it has none. Also checks that the counted pages are what Render gives, whole
      and page by page. }
    function Paginate(const ARtf: RawByteString; AWidth, AHeight: Integer): string;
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
    procedure ManualPageBreakEndsThePage;
    procedure PageBreakBeforeStartsAPage;
    procedure KeepWithNextMovesTheParagraph;
    procedure KeepTogetherMovesTheParagraph;
    procedure PageBreaksAsWordPrintsThem;
    procedure PageBreakBeforeTallerThanAPage;
    procedure LongParagraphPrintsWhole;
    procedure NoPrinterRaisesBeforeAnyLayout;
    procedure CancelWhileCountingPrintsNothing;
    procedure CancelDuringTheJobAbortsIt;
    procedure DrawPageReachesPreviewAndPaper;
    procedure PageSettingsArePublished;
    procedure MarginsFollowTheDocument;
    procedure PaperWithoutSizeUsesTheDocumentsPaper;
    procedure NoRichEditHasItsOwnMessage;
    procedure CurrentPageAfterThePaperChanged;
    procedure CopiesTheDriverCannotMake;
    procedure WidePictureIsScaledToTheBody;
    procedure PrinterListThatRaises;
    procedure ReentryDuringProgressIsRefused;
    procedure SettingSideMarginsLeavesTheDocumentsMargins;
    procedure KeepWithNextBeforeAPageBreakBefore;
    procedure CopiesTheJobMakesFollowCollate;
    procedure DrawPageErrorInThePreviewShownOnce;
    procedure SelectionStartingAtTheBreak;
    procedure HugeParagraphRefusedBeforePrinting;
    procedure ProgressLeavesAModalsDisabledWindowsAlone;
    procedure WordsContinuousSectionBreak;
    procedure SectionBreakKindsBelongToTheirSection;
    procedure BreaksThatAreNoBreaksKeepTheirLine;
    procedure HiddenPageBreakIsNoBreak;
    procedure CancelledPageSetupChangesNothing;
    procedure LengthCheckOncePerContent;
    procedure PageSetupDialogThatRaises;
    procedure LengthCheckNotFooledByANewDocument;
    procedure ContinuousBreakInASelectionAndACopy;
    procedure WordFixtureLoadedOnDemand;
    procedure ProgressDisablesShowingFormsAndGivesThemBack;
    procedure ContinuousBreakWrittenAsWordWritesIt;
    procedure PreviewFormWithoutShowingIt;
    procedure PreviewFormWithoutPrinter;
    procedure PrintDialogRangeMapsToPages;
    procedure DarkThemeStillPrintsOnWhitePaper;
    procedure DocumentPageColourReachesThePage;
    procedure TallerThanAPageIsSliced;
    procedure PrintDrawsAtTheOutputRect;
  end;

implementation

uses
  Math, Forms, LCLIntf, tyControls.Dialogs.Progress, Printers, Types, Dialogs, TypInfo, tyControls.RichEdit.Layout,
  tyControls.Print.StrConsts, tyControls.BuiltinThemes, test.print.fakeprinter,
  test.designregistry, tyControls.RichEdit.RtfRead, tyControls.RichEdit.RtfWrite;

{ A picture of AWidthTwips x AHeightTwips, one colour. }
function PictureRtf(AWidthTwips, AHeightTwips: Integer; AColor: TBGRAPixel): RawByteString;
var
  png: TBGRABitmap;
  st: TMemoryStream;
  i: Integer;
begin
  png := TBGRABitmap.Create(2, 2, AColor);
  st := TMemoryStream.Create;
  try
    png.SaveToStreamAsPng(st);
    Result := Format('{\pict\pngblip\picw2\pich2\picwgoal%d\pichgoal%d ',
      [AWidthTwips, AHeightTwips]);
    for i := 0 to st.Size - 1 do Result := Result + IntToHex(PByte(st.Memory)[i], 2);
    Result := Result + '}';
  finally
    st.Free;
    png.Free;
  end;
end;

type
  { The printer component with its seams answered: no dialog, no progress window. }
  TProbePrinter = class(TTyRichEditPrinter)
  public
    Layouts, Dialogs, CancelAt: Integer;
    Landscape: Boolean;
    CancelWhen: TTyRichPrintStage;
    Cancels, Answer: Boolean;
    Range: TPrintRange;
    FromPage, ToPage: Integer;
    Seen: string;
    { Re-entry from inside a progress call, as a click in the progress window's message
      pump would: what happened is logged. }
    Reenter: Boolean;
    ReenterForm: TTyRichPreviewForm;
    WatchForm: TForm;
    Log: string;
    DrawFailures: Integer;
    function PrintShown(APages: TTyRichPrintPages; ACurrent: Integer): Boolean;
    function PagesFor(const ASheet: TTyRichPrintSheet): TTyRichPrintPages;
    function NewPreview: TTyRichPreviewForm;
  protected
    procedure DrawPageFailed(E: Exception); override;
    function NewPages(const ASheet: TTyRichPrintSheet; ASelection: Boolean): TTyRichPrintPages; override;
    function Progress(AStage: TTyRichPrintStage; ADone, ATotal: Integer): Boolean; override;
    function ExecutePrintDialog: Boolean; override;
  end;

procedure TProbePrinter.DrawPageFailed(E: Exception);
begin
  Inc(DrawFailures);
end;

function TProbePrinter.NewPages(const ASheet: TTyRichPrintSheet;
  ASelection: Boolean): TTyRichPrintPages;
begin
  Inc(Layouts);
  Result := inherited NewPages(ASheet, ASelection);
end;

function TProbePrinter.Progress(AStage: TTyRichPrintStage; ADone, ATotal: Integer): Boolean;
var
  page: Integer;
begin
  if AStage = rpsCounting then Seen := Seen + Format('C%d ', [ADone])
  else Seen := Seen + Format('P%d/%d ', [ADone, ATotal]);
  if Reenter then
  begin
    Reenter := False;
    DisableOtherForms(nil);
    try
      Print;
      Log := Log + 'printed;';
    except
      on E: EPrinter do Log := Log + 'busy;';
    end;
    if ReenterForm <> nil then
    begin
      page := ReenterForm.CurrentPage;
      ReenterForm.NextButton.OnClick(ReenterForm.NextButton);
      ReenterForm.GoToPage(page + 2);
      ReenterForm.SetZoomMode(rpzWidth);
      if (ReenterForm.CurrentPage = page) and (ReenterForm.ZoomMode = rpzPage) then
        Log := Log + 'ignored;';
    end;
    EndProgress;
    Log := Log + 'end;';
  end;
  Result := not (Cancels and (AStage = CancelWhen) and (ADone >= CancelAt));
end;

function TProbePrinter.PrintShown(APages: TTyRichPrintPages; ACurrent: Integer): Boolean;
begin
  Result := PrintFrom(Sheet, APages, ACurrent);
end;

function TProbePrinter.NewPreview: TTyRichPreviewForm;
begin
  Result := CreatePreviewForm;
end;

function TProbePrinter.PagesFor(const ASheet: TTyRichPrintSheet): TTyRichPrintPages;
begin
  Result := NewPages(ASheet, False);
end;

function TProbePrinter.ExecutePrintDialog: Boolean;
begin
  Inc(Dialogs);
  // what the dialog's printer properties can do: another orientation
  if Landscape then Printer.Orientation := poLandscape;
  PrintDialog.PrintRange := Range;
  if Range = prPageNums then
  begin
    PrintDialog.FromPage := FromPage;
    PrintDialog.ToPage := ToPage;
  end;
  Result := Answer;
end;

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
  scroll, caret: Int64;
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
  R.ScrollY := 40;
  R.Modified := False;
  scroll := R.ScrollY;
  caret := R.CaretIndex;
  AssertTrue('the view scrolled', scroll > 0);
  TyRichRenderPages(R, 320, 150, 96, @Page);
  AssertTrue('the last page beyond the view', Count > 1);
  AssertEquals('no blank page', Count, InkPages);
  AssertEquals('ne', R.SelText);
  AssertEquals(200, R.Zoom);
  AssertEquals('the scroll position stays', scroll, R.ScrollY);
  AssertEquals('the caret stays', caret, R.CaretIndex);
  AssertFalse('the document is not modified', R.Modified);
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
    job.DocumentMargins := False;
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

procedure TTyRichPrintTest.RedPage(ANumber: Integer; APage: TBGRABitmap);
var
  x, y: Integer;
  pixel: TBGRAPixel;
begin
  Inc(Count);
  AssertEquals('pages in order', Count, ANumber);
  for y := 0 to APage.Height - 1 do
    for x := 0 to APage.Width - 1 do
    begin
      pixel := APage.GetPixel(x, y);
      if (pixel.red > 180) and (pixel.green < 100) and (pixel.blue < 100) then
      begin
        Reds := Reds + 'R';
        Exit;
      end;
    end;
  Reds := Reds + '-';
end;

procedure TTyRichPrintTest.SumPage(ANumber: Integer; APage: TBGRABitmap);
var
  x, y: Integer;
  sum: Int64;
  pixel: TBGRAPixel;
begin
  sum := 0;
  for y := 0 to APage.Height - 1 do
    for x := 0 to APage.Width - 1 do
    begin
      pixel := APage.GetPixel(x, y);
      sum := sum + (y * 7 + x * 3 + 1) * (pixel.red + 2 * pixel.green + 3 * pixel.blue);
    end;
  if ANumber > Length(Sums) then SetLength(Sums, ANumber);
  Sums[ANumber - 1] := sum;
end;

function TTyRichPrintTest.Paginate(const ARtf: RawByteString; AWidth, AHeight: Integer): string;
var
  pages: TTyRichPrintPages;
  whole: array of Int64;
  i: Integer;
begin
  Load(ARtf);
  Count := 0;
  Reds := '';
  pages := TTyRichPrintPages.Create(R, AWidth, AHeight, 96);
  try
    pages.Render(1, pages.PageCount, @RedPage);
    AssertEquals('counted pages are the rendered pages', pages.PageCount, Count);
    Sums := nil;
    pages.Render(1, pages.PageCount, @SumPage);
    whole := Copy(Sums);
    for i := pages.PageCount downto 1 do
    begin
      Sums := nil;
      SetLength(Sums, pages.PageCount);
      pages.Render(i, i, @SumPage);
      AssertEquals(Format('page %d rendered alone', [i]), whole[i - 1], Sums[i - 1]);
    end;
  finally
    pages.Free;
  end;
  Result := Reds;
end;

const
  { 96 dpi: each line 32 pixels high; a page 200 high holds six. Red: \cf1. }
  CPageHead = '{\rtf1{\colortbl;\red255\green0\blue0;}\fs20\sl-480\slmult0 ';
  CLine = '\pard\fs20\sl-480\slmult0 ';

procedure TTyRichPrintTest.ManualPageBreakEndsThePage;
begin
  AssertEquals('one page without a break', 'R',
    Paginate(CPageHead + 'one\par\cf1 two\par three}', 320, 200));
  AssertEquals('the page ends after the line of the break', '-R',
    Paginate(CPageHead + 'one\page\par\cf1 two\par three}', 320, 200));
  AssertEquals('a break before the text of its line goes before the line', '-R',
    Paginate(CPageHead + 'one\par\page\cf1 two\par three}', 320, 200));
  AssertEquals('a break inside a paragraph, after a line', '-R',
    Paginate(CPageHead + 'one\page\line\cf1 two}', 320, 200));
  AssertEquals('a break inside a paragraph, before a line', '-R',
    Paginate(CPageHead + 'one\line\page\cf1 two}', 320, 200));
  AssertEquals('a paragraph of its own (Word: \par \page \par)', '-R',
    Paginate(CPageHead + 'one\par\page\par\cf1 two}', 320, 200));
  AssertEquals('before a table', '-R',
    Paginate(CPageHead + 'one\page\par\trowd\cellx3000\pard\intbl\cf1 a\cell\row}', 320, 200));
end;

procedure TTyRichPrintTest.PageBreakBeforeStartsAPage;
begin
  AssertEquals('\pagebb', '-R',
    Paginate(CPageHead + 'one\par\pagebb\cf1 two\par' + CLine + 'three}', 320, 200));
  AssertEquals('\pagebb0 asks nothing', 'R',
    Paginate(CPageHead + 'one\par\pagebb0\cf1 two}', 320, 200));
end;

procedure TTyRichPrintTest.KeepWithNextMovesTheParagraph;
const
  CFive = 'a\par b\par c\par d\par e\par ';
begin
  // the heading would be the last line of page 1, the body the first of page 2
  AssertEquals('without \keepn', 'R-',
    Paginate(CPageHead + CFive + '\cf1 heading\par' + CLine + '\cf0 body}', 320, 200));
  AssertEquals('\keepn: with the next paragraph', '-R',
    Paginate(CPageHead + CFive + '\keepn\cf1 heading\par' + CLine + '\cf0 body}', 320, 200));
  AssertEquals('a chain of \keepn moves together', '-R',
    Paginate(CPageHead + 'a\par b\par c\par d\par\keepn\cf1 h1\par h2\par' + CLine +
      '\cf0 body}', 320, 200));
  AssertEquals('it stays when the group fits', 'R',
    Paginate(CPageHead + 'a\par b\par c\par\keepn\cf1 heading\par' + CLine + '\cf0 body}',
      320, 200));
  AssertEquals('the last paragraph has no next one', 'R',
    Paginate(CPageHead + CFive + '\keepn\cf1 heading}', 320, 200));
end;

procedure TTyRichPrintTest.KeepTogetherMovesTheParagraph;
const
  CFive = 'a\par b\par c\par d\par e\par ';
begin
  AssertEquals('without \keep the paragraph is split', 'RR',
    Paginate(CPageHead + CFive + '\cf1 one\line two}', 320, 200));
  AssertEquals('\keep: whole on the next page', '-R',
    Paginate(CPageHead + CFive + '\keep\cf1 one\line two}', 320, 200));
  AssertEquals('taller than a page: split as before', 'RR',
    Paginate(CPageHead + 'a\par\keep\cf1 1\line 2\line 3\line 4\line 5\line 6\line 7}',
      320, 200));
end;

{ What Word 16 prints for the same RTF (measured): every \page is a page break of its own,
  also at the top of a page and at the document's ends; \pagebb is soft; a section break is
  a page break unless the next section is continuous (\sbknone). }
procedure TTyRichPrintTest.PageBreaksAsWordPrintsThem;
var
  pages: TTyRichPrintPages;
  s: RawByteString;
  i: Integer;
  t: QWord;
begin
  AssertEquals('two breaks in a row: an empty page between', '--R',
    Paginate(CPageHead + 'one\par\page\page \cf1 two}', 320, 200));
  AssertEquals('the document''s first thing: an empty first page', '-R',
    Paginate(CPageHead + '\page \cf1 one}', 320, 200));
  AssertEquals('the document''s last thing: an empty last page', 'R-',
    Paginate(CPageHead + '\cf1 one\page}', 320, 200));
  AssertEquals('text after the break in its paragraph starts the next page', '-R',
    Paginate(CPageHead + 'one\page \cf1 two}', 320, 200));
  AssertEquals('breaks in paragraphs of their own', '--R',
    Paginate(CPageHead + 'one\par\page\par\page\par\cf1 two}', 320, 200));
  AssertEquals('one break in a paragraph of its own', '-R',
    Paginate(CPageHead + 'one\par\page\par\cf1 two}', 320, 200));
  AssertEquals('\pagebb', '-R',
    Paginate(CPageHead + 'one\par' + CLine + '\pagebb\cf1 two}', 320, 200));
  AssertEquals('\pagebb on the first paragraph: no empty page', 'R',
    Paginate(CPageHead + '\pagebb\cf1 one\par' + CLine + 'two}', 320, 200));
  AssertEquals('ignored inside a table cell, as Word does', 'R',
    Paginate(CPageHead + '\trowd\cellx3000\pard\intbl\fs20\sl-480\slmult0\cf1 a\page b' +
      '\cell\row\trowd\cellx3000\pard\intbl\pagebb\fs20\sl-480\slmult0 c\cell\row}',
      320, 200));
  AssertEquals('a section break is a page break', '-R',
    Paginate(CPageHead + 'one\par\sect \cf1 two}', 320, 200));
  AssertEquals('a continuous section break is not', 'R',
    Paginate(CPageHead + 'one\par\sect\sectd\sbknone \cf1 two}', 320, 200));
  // a thousand breaks in one paragraph: a page each, counted at once
  s := CPageHead + 'a';
  for i := 1 to 1000 do s := s + '\page';
  Load(s + ' b}');
  t := GetTickCount64;
  pages := TTyRichPrintPages.Create(R, 320, 200, 96);
  try
    AssertEquals(1001, pages.PageCount);
  finally
    pages.Free;
  end;
  AssertTrue(Format('a thousand breaks counted in %d ms', [GetTickCount64 - t]),
    GetTickCount64 - t < 5000);
end;

procedure TTyRichPrintTest.PageBreakBeforeTallerThanAPage;
var
  s: RawByteString;
  i: Integer;
begin
  s := CPageHead + 'one\par\pagebb\cf1 ';
  for i := 1 to 13 do s := s + IntToStr(i) + '\line ';
  s := s + 'end}';
  // 14 lines of six a page after the first page
  AssertEquals('-RRR', Paginate(s, 320, 200));
end;

{ A paragraph longer than the view lays out (CRichMaxParaLayoutChars) prints whole: its red
  tail is on the last page, where a cut paragraph prints the "characters not shown" line. The
  view still cuts it. }
procedure TTyRichPrintTest.LongParagraphPrintsWhole;
var
  s: RawByteString;
  i: Integer;
  pages: TTyRichPrintPages;
  block: TTyBlockLayout;
begin
  s := '';
  for i := 1 to 30000 do s := s + 'abcd ';
  Load('{\rtf1{\colortbl;\red255\green0\blue0;}\fs20 ' + s + '\cf1 TAIL}');
  AssertTrue('longer than the view lays out',
    R.Document.Text.ParaLength(0) > CRichMaxParaLayoutChars + 40000);
  pages := TTyRichPrintPages.Create(R, 600, 2000, 96);
  try
    AssertTrue('several pages', pages.PageCount > 3);
    Count := pages.PageCount - 1;
    Reds := '';
    pages.Render(pages.PageCount, pages.PageCount, @RedPage);
    AssertEquals('the tail on the last page', 'R', Reds);
  finally
    pages.Free;
  end;
  block := R.Layouter.LayoutBlock(R.Document, 0, 600, 96, 1);
  try
    AssertTrue('the view still cuts it', block.Truncated);
    AssertEquals(CRichMaxParaLayoutChars, block.ShownChars);
  finally
    block.Release;
  end;
end;

const
  CFourPages = '{\rtf1 one\page\par two\page\par three\page\par four}';

procedure TTyRichPrintTest.NoPrinterRaisesBeforeAnyLayout;
var
  job: TProbePrinter;
  fake: TFakePrinter;
begin
  Load(CFourPages);
  fake := NewEmptyFakePrinter;
  UseFakePrinter(fake);
  job := TProbePrinter.Create(nil);
  try
    job.RichEdit := R;
    job.Answer := True;
    try
      job.Print;
      Fail('no printer');
    except
      on EPrinter do ;
    end;
    AssertEquals('no pages laid out', 0, job.Layouts);
    AssertEquals('no dialog', 0, job.Dialogs);
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

procedure TTyRichPrintTest.CancelWhileCountingPrintsNothing;
var
  job: TProbePrinter;
  fake: TFakePrinter;
  canvas: TMemoryPrinterCanvas;
begin
  Load(CFourPages);
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TProbePrinter.Create(nil);
  try
    fake.CanvasClass := TMemoryPrinterCanvas;
    canvas := TMemoryPrinterCanvas(fake.Canvas);
    job.RichEdit := R;
    job.Answer := True;
    job.Cancels := True;
    job.CancelWhen := rpsCounting;
    job.CancelAt := 2;
    AssertFalse('cancelled', job.Print);
    AssertEquals('counting reported', 'C1 C2 ', job.Seen);
    AssertEquals('no print dialog after a cancel', 0, job.Dialogs);
    AssertEquals('nothing printed', 0, canvas.Started);
    AssertFalse(fake.Printing);
    AssertFalse('the document is free again', R.Document.Saving);
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

procedure TTyRichPrintTest.CancelDuringTheJobAbortsIt;
var
  job: TProbePrinter;
  fake: TFakePrinter;
  canvas: TMemoryPrinterCanvas;
begin
  Load(CFourPages);
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TProbePrinter.Create(nil);
  try
    fake.CanvasClass := TMemoryPrinterCanvas;
    fake.Title := 'saved';
    canvas := TMemoryPrinterCanvas(fake.Canvas);
    job.RichEdit := R;
    job.Title := 'job';
    job.Answer := True;
    job.Range := prAllPages;
    job.Cancels := True;
    job.CancelWhen := rpsPrinting;
    job.CancelAt := 2;
    AssertFalse('cancelled', job.Print);
    AssertEquals('C1 C2 C3 C4 P1/4 P2/4 ', job.Seen);
    AssertEquals('two pages started', 2, canvas.Started);
    AssertTrue('the job aborted', canvas.WasAborted);
    AssertEquals(1, canvas.Finished);
    AssertFalse(fake.Printing);
    AssertEquals('title put back', 'saved', fake.Title);
    AssertFalse(R.Document.Saving);
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

{ In the top margin, 0.5 - 0.6 in from the left, 0.25 - 0.3 in from the top (300 PPI). }
procedure TTyRichPrintTest.MarkPage(Sender: TObject; ACanvas: TCanvas;
  const ASheet: TTyRichPrintSheet; APage, APageCount: Integer);
begin
  Drawn := Drawn + Format('%d/%d ', [APage, APageCount]);
  AssertEquals(300, ASheet.PPI);
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := clRed;
  ACanvas.FillRect(Rect(150, 75, 180, 90));
end;

procedure TTyRichPrintTest.KeepPage(ANumber: Integer; APage: TBGRABitmap);
begin
  FPage.Assign(APage);
end;

procedure TTyRichPrintTest.SheetPage(ANumber: Integer; APage: TBGRABitmap);
var
  pixel: TBGRAPixel;
begin
  Inc(Count);
  pixel := APage.GetPixel(165, 82);
  if (pixel.red > 200) and (pixel.green < 60) then Reds := Reds + 'R' else Reds := Reds + '-';
  // the body is at the sheet's content rectangle: its first line's ink below Content.Top
  Inc(InkPages, Ord(APage.Width > 2000));
end;

procedure TTyRichPrintTest.DrawPageReachesPreviewAndPaper;
var
  job: TProbePrinter;
  fake: TFakePrinter;
  canvas: TMemoryPrinterCanvas;
begin
  Load(CFourPages);
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TProbePrinter.Create(nil);
  try
    fake.CanvasClass := TMemoryPrinterCanvas;
    canvas := TMemoryPrinterCanvas(fake.Canvas);
    job.RichEdit := R;
    job.OnDrawPage := @MarkPage;
    // the preview's pages: whole sheets with the mark
    job.RenderPages(2, 3, @SheetPage);
    AssertEquals('the document''s page numbers', '2/4 3/4 ', Drawn);
    AssertEquals('the mark on the sheet', 'RR', Reds);
    AssertEquals('whole sheets (A4 at 300 PPI)', 2, InkPages);
    // on paper: 600 dpi, the printable area starts 100 px right and 120 px down
    Drawn := '';
    job.Answer := True;
    job.Range := prPageNums;
    job.FromPage := 3;
    job.ToPage := 4;
    AssertTrue(job.Print);
    AssertEquals('3/4 4/4 ', Drawn);
    AssertEquals('the mark on the printer''s canvas', ColorToRGB(clRed),
      ColorToRGB(canvas.Image.Canvas.Pixels[230, 45]));
    AssertEquals('nothing left of the mark', ColorToRGB(clWhite),
      ColorToRGB(canvas.Image.Canvas.Pixels[180, 45]));
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

{ The page settings can be set in the Object Inspector and are stored in the form file; the
  component is on the palette. }
procedure TTyRichPrintTest.PageSettingsArePublished;
const
  CNames: array[0..5] of string = ('MarginLeft', 'MarginTop', 'MarginRight', 'MarginBottom',
    'Units', 'DocumentMargins');
var
  job, back: TTyRichEditPrinter;
  info: PPropInfo;
  i: Integer;
  stream: TMemoryStream;
  palette: TStringList;
begin
  job := TTyRichEditPrinter.Create(nil);
  back := TTyRichEditPrinter.Create(nil);
  stream := TMemoryStream.Create;
  palette := TStringList.Create;
  try
    for i := 0 to High(CNames) do
    begin
      info := GetPropInfo(job, CNames[i]);
      AssertNotNull(CNames[i] + ' is published', info);
      AssertEquals(CNames[i] + ': the declared default is the constructor''s value',
        info^.Default, GetOrdProp(job, info));
    end;
    SetOrdProp(job, 'MarginTop', 1000);
    SetOrdProp(job, 'DocumentMargins', 0);
    SetOrdProp(job, 'MarginLeft', 1500);
    stream.WriteComponent(job);
    stream.Position := 0;
    stream.ReadComponent(back);
    AssertEquals('stored', 1000, GetOrdProp(back, 'MarginTop'));
    AssertEquals('stored', 1500, GetOrdProp(back, 'MarginLeft'));
    AssertEquals('stored', 0, GetOrdProp(back, 'DocumentMargins'));
    AssertEquals('the page dialog shows them', 1000, back.PageDialog.MarginTop);
    CollectPaletteClassNames(palette);
    AssertTrue('on the palette', palette.IndexOf('TTyRichEditPrinter') >= 0);
  finally
    palette.Free;
    stream.Free;
    back.Free;
    job.Free;
  end;
end;

{ The left and right margins are the document's, read each time: another document loaded, or
  the rich edit assigned after the page dialog was first used, gives its own. }
procedure TTyRichPrintTest.MarginsFollowTheDocument;
var
  job: TTyRichEditPrinter;
  fake: TFakePrinter;
begin
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TTyRichEditPrinter.Create(nil);
  try
    AssertEquals(2540, job.PageDialog.MarginTop);
    Load('{\rtf1\margl2880\margr720 x}');
    job.RichEdit := R;
    AssertEquals('2 in at 300 PPI', 600, job.Sheet.Content.Left);
    AssertEquals('0.5 in', job.Sheet.Width - 150, job.Sheet.Content.Right);
    Load('{\rtf1\margl1440\margr1440 x}');
    AssertEquals('the next document''s', 300, job.Sheet.Content.Left);
    AssertEquals(job.Sheet.Width - 300, job.Sheet.Content.Right);
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

{ A printer whose paper the driver cannot measure (Gamma PDF's Roll): the sheet is the
  document's paper, so the preview still opens. }
procedure TTyRichPrintTest.PaperWithoutSizeUsesTheDocumentsPaper;
var
  job: TTyRichEditPrinter;
  fake: TFakePrinter;
  sheet: TTyRichPrintSheet;
begin
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TTyRichEditPrinter.Create(nil);
  try
    fake.PrinterIndex := 2;
    fake.PaperSize.PaperName := 'Roll';
    Load('{\rtf1\paperw12240\paperh15840 x}');
    job.RichEdit := R;
    sheet := job.Sheet;
    AssertTrue(sheet.CanPrint);
    AssertEquals('8.5 in', Round(8.5 * sheet.PPI), sheet.Width);
    AssertEquals('11 in', 11 * sheet.PPI, sheet.Height);
    AssertEquals('the body on the device', Round(R.Document.MarginLeft / 1440 * fake.XDPI),
      sheet.OutputRect.Left);
    AssertEquals('the whole paper', Round(8.5 * fake.XDPI), sheet.PaperRect.Right);
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

procedure TTyRichPrintTest.NoRichEditHasItsOwnMessage;
var
  job: TTyRichEditPrinter;
begin
  job := TTyRichEditPrinter.Create(nil);
  try
    try
      job.Sheet;
      Fail('no rich edit');
    except
      on E: EArgumentException do
        AssertEquals(rsPrnNoRichEdit, E.Message);
    end;
  finally
    job.Free;
  end;
end;

{ "Current page" from the preview after the print dialog turned the paper: the page that now
  holds what the shown page began with. 40 lines of 1/3 in: two pages portrait, three
  landscape; a break puts the red paragraph at the top of page 3, then of page 4. }
procedure TTyRichPrintTest.CurrentPageAfterThePaperChanged;
var
  job: TProbePrinter;
  fake: TFakePrinter;
  pages: TTyRichPrintPages;
  s: RawByteString;
  i: Integer;
begin
  s := '{\rtf1{\colortbl;\red255\green0\blue0;}\fs20\sl-480\slmult0 ';
  for i := 1 to 40 do s := s + 'line ' + IntToStr(i) + '\par ';
  s := s + '\page\cf1 X\par\cf0 after}';
  Load(s);
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TProbePrinter.Create(nil);
  try
    fake.CanvasClass := TMemoryPrinterCanvas;
    job.RichEdit := R;
    job.OnDrawPage := @MarkPage;
    pages := job.PagesFor(job.Sheet);
    try
      AssertEquals('portrait', 3, pages.PageCount);
      job.Answer := True;
      job.Landscape := True;
      job.Range := prCurrentPage;
      AssertTrue(job.PrintShown(pages, 3));
      AssertEquals('the page that holds it now', '4/4 ', Drawn);
    finally
      pages.Free;
    end;
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

procedure TTyRichPrintTest.CopiesTheDriverCannotMake;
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
    canvas := TMemoryPrinterCanvas(fake.Canvas);
    fake.Copies := 3;
    pages := TTyRichPrintPages.Create(R, 320, 50, 96);
    try
      pages.Print('copies', 2, 3, Rect(10, 15, 330, 65));
      AssertEquals('the driver makes the copies', 2, canvas.Started);
      fake.CannotRenderCopies := True;
      pages.Print('copies', 2, 3, Rect(10, 15, 330, 65));
      AssertEquals('the job sends them', 2 + 6, canvas.Started);
    finally
      pages.Free;
    end;
  finally
    PutBackPrinter;
    fake.Free;
  end;
end;

{ A picture 10 in wide on a 3.3 in body: scaled as a wide table is, so its right half (blue)
  is on paper and it is a third of its height. }
procedure TTyRichPrintTest.WidePictureIsScaledToTheBody;
var
  png: TBGRABitmap;
  st: TMemoryStream;
  hex: string;
  i, x, y, rows, blue: Integer;
  pixel: TBGRAPixel;
  pages: TTyRichPrintPages;
begin
  png := TBGRABitmap.Create(2, 1);
  st := TMemoryStream.Create;
  try
    png.SetPixel(0, 0, BGRA(255, 0, 0));
    png.SetPixel(1, 0, BGRA(0, 0, 255));
    png.SaveToStreamAsPng(st);
    hex := '';
    for i := 0 to st.Size - 1 do hex := hex + IntToHex(PByte(st.Memory)[i], 2);
  finally
    st.Free;
    png.Free;
  end;
  Load('{\rtf1{\pict\pngblip\picw2\pich1\picwgoal14400\pichgoal1440 ' + hex + '}}');
  Count := 0;
  Sums := nil;
  pages := TTyRichPrintPages.Create(R, 320, 400, 96);
  try
    AssertEquals(1, pages.PageCount);
    FPage := TBGRABitmap.Create(1, 1);
    pages.Render(1, 1, @KeepPage);
    rows := 0;
    blue := 0;
    for y := 0 to FPage.Height - 1 do
      for x := 0 to FPage.Width - 1 do
      begin
        pixel := FPage.GetPixel(x, y);
        if (pixel.blue > 200) and (pixel.red < 60) then Inc(blue);
        if (x = 2) and (pixel.red > 200) and (pixel.blue < 60) then Inc(rows);
      end;
    AssertTrue('its right half is printed', blue > 100);
    AssertTrue(Format('a third of its height (%d rows)', [rows]), (rows > 20) and (rows < 45));
  finally
    FreeAndNil(FPage);
    pages.Free;
  end;
end;

type
  { A printer implementation whose printer list raises, as some do. }
  TRaisingPrinter = class(TFakePrinter)
  protected
    procedure DoEnumPrinters(Lst: TStrings); override;
  end;

procedure TRaisingPrinter.DoEnumPrinters(Lst: TStrings);
begin
  raise Exception.Create('the spooler is not running');
end;

procedure TTyRichPrintTest.PrinterListThatRaises;
var
  fake: TRaisingPrinter;
begin
  R.Lines.Text := 'abc';
  fake := TRaisingPrinter.Create;
  UseFakePrinter(fake);
  try
    try
      R.Print('job');
      Fail('no printer');
    except
      on E: EPrinter do AssertEquals(rsPrnNoPrinter, E.Message);
    end;
  finally
    PutBackPrinter;
    fake.Free;
  end;
end;

function ManyLines(ACount: Integer): RawByteString;
var
  i: Integer;
begin
  Result := '{\rtf1{\colortbl;\red255\green0\blue0;}\fs20\sl-480\slmult0 ';
  for i := 1 to ACount do Result := Result + 'line ' + IntToStr(i) + '\par ';
  Result := Result + 'end}';
end;

{ The preview window built and driven without being shown. }
procedure TTyRichPrintTest.PreviewFormWithoutShowingIt;
var
  job: TProbePrinter;
  fake: TFakePrinter;
  form: TTyRichPreviewForm;
  before, x, y: Integer;
  pixel: TBGRAPixel;
begin
  Load(ManyLines(90));
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TProbePrinter.Create(nil);
  try
    job.RichEdit := R;
    job.OnDrawPage := @MarkPage;
    R.CaretIndex := 0;
    form := job.NewPreview;
    try
      AssertFalse('never shown', form.Visible);
      before := form.PageCount;
      AssertTrue('several pages', before > 2);
      AssertEquals('opens at the caret''s page', 1, form.CurrentPage);
      AssertFalse(form.PreviousButton.Enabled);
      AssertTrue(form.PrintButton.Enabled);
      AssertNotNull('the page is shown', form.PageImage);
      // the mark OnDrawPage drew, where the sheet has it
      x := Round(165 * form.PageImage.Width / 2480);
      y := Round(82 * form.PageImage.Height / 3508);
      pixel := form.PageImage.GetPixel(x, y);
      AssertTrue('the handler''s mark in the preview', (pixel.red > 150) and (pixel.green < 150));
      form.NextButton.OnClick(form.NextButton);
      AssertEquals('next page', 2, form.CurrentPage);
      AssertTrue(form.PreviousButton.Enabled);
      form.PreviousButton.OnClick(form.PreviousButton);
      AssertEquals('previous page', 1, form.CurrentPage);
      form.GoToPage(1000);
      AssertEquals('the last page', before, form.CurrentPage);
      AssertFalse(form.NextButton.Enabled);
      AssertEquals('fit page at first', Ord(rpzPage), Ord(form.ZoomMode));
      form.SetZoomMode(rpzWidth);
      AssertEquals(Ord(rpzWidth), Ord(form.ZoomMode));
      form.ChangeZoom(0);
      AssertEquals(Ord(rpzPercent), Ord(form.ZoomMode));
      AssertEquals(100, form.ZoomPercent);
      form.ChangeZoom(10);
      AssertEquals(110, form.ZoomPercent);
      form.ChangeZoom(-1000);
      AssertEquals('at least 10 %', 10, form.ZoomPercent);
      // the page setup changed: three-inch top and bottom margins
      job.MarginTop := 3 * 2540;
      job.MarginBottom := 3 * 2540;
      form.RefreshPages;
      AssertTrue('laid out again', form.PageCount > before);
      AssertEquals('stays on a page that exists', before, form.CurrentPage);
    finally
      form.Free;
    end;
    AssertFalse(R.Document.Saving);
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

procedure TTyRichPrintTest.PreviewFormWithoutPrinter;
var
  job: TProbePrinter;
  fake: TFakePrinter;
  form: TTyRichPreviewForm;
begin
  Load(ManyLines(10));
  fake := NewEmptyFakePrinter;
  UseFakePrinter(fake);
  job := TProbePrinter.Create(nil);
  try
    job.RichEdit := R;
    form := job.NewPreview;
    try
      AssertEquals(1, form.PageCount);
      AssertFalse('no Print without a printer', form.PrintButton.Enabled);
      AssertFalse(form.PrinterButton.Enabled);
      AssertFalse(form.PageSetupButton.Enabled);
      AssertNotNull('still a preview', form.PageImage);
    finally
      form.Free;
    end;
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

{ What the print dialog answers becomes the pages printed: all, from - to, the current page
  (the caret's, or the one the preview shows), the selection. }
procedure TTyRichPrintTest.PrintDialogRangeMapsToPages;
var
  job: TProbePrinter;
  fake: TFakePrinter;
  pages: TTyRichPrintPages;
begin
  Load(CFourPages);
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TProbePrinter.Create(nil);
  try
    fake.CanvasClass := TMemoryPrinterCanvas;
    job.RichEdit := R;
    job.OnDrawPage := @MarkPage;
    job.Answer := True;
    job.Range := prAllPages;
    AssertTrue(job.Print);
    AssertEquals('all', '1/4 2/4 3/4 4/4 ', Drawn);
    Drawn := '';
    job.Range := prPageNums;
    job.FromPage := 2;
    job.ToPage := 3;
    AssertTrue(job.Print);
    AssertEquals('from - to', '2/4 3/4 ', Drawn);
    Drawn := '';
    job.Range := prCurrentPage;
    R.CaretIndex := 10;   // in "three"
    AssertTrue(job.Print);
    AssertEquals('the caret''s page', '3/4 ', Drawn);
    Drawn := '';
    pages := job.PagesFor(job.Sheet);
    try
      AssertTrue(job.PrintShown(pages, 2));
    finally
      pages.Free;
    end;
    AssertEquals('the page the preview shows', '2/4 ', Drawn);
    Drawn := '';
    R.SelStart := R.Document.Text.ParaStart(1);
    R.SelLength := 3;
    AssertEquals('two', R.SelText);
    job.Range := prSelection;
    AssertTrue(job.Print);
    AssertEquals('the selection on its own pages', '1/1 ', Drawn);
    job.Answer := False;
    Drawn := '';
    AssertFalse('the dialog cancelled', job.Print);
    AssertEquals('', Drawn);
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

{ #385: the theme, its dark mode, ColorMode = rcmTheme and a PaperColor tint are the view's:
  a page is white paper with black automatic text. }
procedure TTyRichPrintTest.DarkThemeStillPrintsOnWhitePaper;
var
  view: TBitmap;
  pages: TTyRichPrintPages;
  x, y, darkest: Integer;
  pixel: TBGRAPixel;
begin
  TyRegisterBuiltinThemes;
  C.ThemeName := 'default';
  C.Mode := 'dark';
  R.ColorMode := rcmTheme;
  R.PaperColor := $203040;
  Load('{\rtf1\fs40 Automatic text}');
  // the view really is dark: otherwise the page proves nothing
  view := TBitmap.Create;
  try
    view.PixelFormat := pf32bit;
    view.SetSize(R.Width, R.Height);
    view.Canvas.Brush.Color := clFuchsia;
    view.Canvas.FillRect(0, 0, R.Width, R.Height);
    R.RenderTo(view.Canvas, Rect(0, 0, R.Width, R.Height), 96);
    pixel := ColorToBGRA(ColorToRGB(view.Canvas.Pixels[R.Width - 20, R.Height - 10]));
    AssertTrue(Format('the view''s ground is dark (%d %d %d)', [pixel.red, pixel.green, pixel.blue]),
      Max(pixel.red, Max(pixel.green, pixel.blue)) < 110);
  finally
    view.Free;
  end;
  FPage := TBGRABitmap.Create(1, 1);
  pages := TTyRichPrintPages.Create(R, 320, 100, 96);
  try
    pages.Render(1, 1, @KeepPage);
    AssertTrue('a white ground', FPage.GetPixel(300, 90) = BGRAWhite);
    darkest := 255;
    for y := 0 to FPage.Height - 1 do
      for x := 0 to FPage.Width - 1 do
      begin
        pixel := FPage.GetPixel(x, y);
        darkest := Min(darkest, Max(pixel.red, Max(pixel.green, pixel.blue)));
      end;
    AssertTrue(Format('black text (darkest %d)', [darkest]), darkest < 60);
  finally
    pages.Free;
    FreeAndNil(FPage);
  end;
end;

procedure TTyRichPrintTest.DocumentPageColourReachesThePage;
var
  pages: TTyRichPrintPages;
begin
  Load('{\rtf1 text}');
  R.DocumentColor := RGBToColor($C0, $FF, $C0);
  FPage := TBGRABitmap.Create(1, 1);
  pages := TTyRichPrintPages.Create(R, 320, 100, 96);
  try
    pages.Render(1, 1, @KeepPage);
    AssertTrue('the document''s page colour', FPage.GetPixel(300, 90) = BGRA($C0, $FF, $C0));
  finally
    pages.Free;
    FreeAndNil(FPage);
  end;
end;

{ A picture, a line and a table row taller than the page are sliced, and the count agrees
  with what Render gives. }
procedure TTyRichPrintTest.TallerThanAPageIsSliced;
var
  pages: TTyRichPrintPages;
begin
  // 3 in high on pages 1 in high (96 px)
  AssertEquals('a picture', 'RRR',
    Paginate('{\rtf1 ' + PictureRtf(1440, 3 * 1440, BGRA(255, 0, 0)) + '}', 320, 96));
  AssertEquals('a table row', 'RR',
    Paginate(CPageHead + '\trowd\cellx3000\pard\intbl\fs20\sl-480\slmult0\cf1 ' +
      '1\line 2\line 3\line 4\line 5\line 6\line 7\line 8\line 9\line 10\cell\row}', 320, 200));
  Load('{\rtf1\fs800 X}');
  pages := TTyRichPrintPages.Create(R, 320, 60, 96);
  try
    AssertTrue('a 400 pt line', pages.PageCount > 2);
  finally
    pages.Free;
  end;
  Paginate('{\rtf1\fs800 X}', 320, 60);
end;

{ The job draws the body at the sheet's OutputRect: with no margins at the printable area's
  corner, with half an inch on the left 200 device pixels further (600 dpi, the device's
  unprintable left border is 1/6 in). }
procedure TTyRichPrintTest.PrintDrawsAtTheOutputRect;
var
  job: TProbePrinter;
  fake: TFakePrinter;
  canvas: TMemoryPrinterCanvas;
begin
  Load('{\rtf1 ' + PictureRtf(288, 288, BGRA(255, 0, 0)) + '}');
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TProbePrinter.Create(nil);
  try
    fake.CanvasClass := TMemoryPrinterCanvas;
    canvas := TMemoryPrinterCanvas(fake.Canvas);
    job.RichEdit := R;
    job.Answer := True;
    job.DocumentMargins := False;
    job.MarginLeft := 0;
    job.MarginTop := 0;
    AssertEquals(0, job.Sheet.OutputRect.Left);
    AssertTrue(job.Print);
    AssertEquals('the body at the printable corner', ColorToRGB(clRed),
      ColorToRGB(canvas.Image.Canvas.Pixels[5, 5]));
    job.MarginLeft := 1270;
    AssertEquals(200, job.Sheet.OutputRect.Left);
    AssertTrue(job.Print);
    AssertEquals('moved with the margin', ColorToRGB(clRed),
      ColorToRGB(canvas.Image.Canvas.Pixels[205, 5]));
    AssertEquals('white before it', ColorToRGB(clWhite),
      ColorToRGB(canvas.Image.Canvas.Pixels[150, 5]));
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

{ X1: while a progress call runs (the progress window pumps messages), Print, Preview and the
  preview's commands are refused or ignored, EndProgress waits for the outermost end, the
  other forms are disabled and enabled again afterwards. }
procedure TTyRichPrintTest.ReentryDuringProgressIsRefused;
var
  job: TProbePrinter;
  fake: TFakePrinter;
  form: TTyRichPreviewForm;
  watch: TForm;
begin
  Load(ManyLines(90));
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TProbePrinter.Create(nil);
  watch := TForm.CreateNew(nil);
  try
    fake.CanvasClass := TMemoryPrinterCanvas;
    watch.HandleNeeded;
    job.WatchForm := watch;
    job.RichEdit := R;
    job.Answer := True;
    // during a print job's counting
    job.Reenter := True;
    AssertTrue('the outer job completes', job.Print);
    AssertEquals('busy;end;', job.Log);
    AssertTrue('the other forms take input again', watch.Enabled);
    AssertFalse('job ended', fake.Printing);
    AssertFalse('unlocked', R.Document.Saving);
    // during the preview's recount after a page setup change
    job.Log := '';
    form := job.NewPreview;
    try
      job.ReenterForm := form;
      job.Reenter := True;
      job.MarginTop := 2 * 2540;
      form.RefreshPages;
      AssertEquals('busy;ignored;end;', job.Log);
      AssertTrue('enabled after the recount', watch.Enabled);
      form.NextButton.OnClick(form.NextButton);
      AssertEquals('commands work again afterwards', 2, form.CurrentPage);
    finally
      job.ReenterForm := nil;
      form.Free;
    end;
  finally
    watch.Free;
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

{ I1: a left or right margin set through the property or the page dialog (as TyWordpad
  restores its saved margins) is used: DocumentMargins turns off. Streaming keeps both. }
procedure TTyRichPrintTest.SettingSideMarginsLeavesTheDocumentsMargins;
var
  job, back: TTyRichEditPrinter;
  fake: TFakePrinter;
  stream: TMemoryStream;
begin
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TTyRichEditPrinter.Create(nil);
  back := nil;
  stream := TMemoryStream.Create;
  try
    Load('{\rtf1\margl2880 x}');
    job.RichEdit := R;
    AssertEquals('the document''s 2 in', 600, job.Sheet.Content.Left);
    job.PageDialog.MarginLeft := 1000;
    AssertEquals('10 mm, as set in the page dialog', Round(1000 / 2540 * 300),
      job.Sheet.Content.Left);
    AssertFalse('DocumentMargins off', job.DocumentMargins);
    job.DocumentMargins := True;
    AssertEquals('on again: the document''s', 600, job.Sheet.Content.Left);
    job.MarginRight := 1270;
    AssertFalse('the property turns it off too', job.DocumentMargins);
    AssertEquals(job.Sheet.Width - Round(1270 / 2540 * 300), job.Sheet.Content.Right);
    AssertEquals('the left margin set before', Round(1000 / 2540 * 300), job.Sheet.Content.Left);
    // stored: margins and DocumentMargins; True kept although the margins were changed
    job.DocumentMargins := True;
    stream.WriteComponent(job);
    stream.Position := 0;
    back := TTyRichEditPrinter.Create(nil);
    stream.ReadComponent(back);
    AssertEquals(1000, back.MarginLeft);
    AssertTrue('read back on', back.DocumentMargins);
    back.Free;
    job.DocumentMargins := False;
    stream.Clear;
    stream.WriteComponent(job);
    stream.Position := 0;
    back := TTyRichEditPrinter.Create(nil);
    stream.ReadComponent(back);
    AssertFalse('read back off', back.DocumentMargins);
    AssertEquals(1270, back.MarginRight);
  finally
    stream.Free;
    back.Free;
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

procedure TTyRichPrintTest.NoteDrawn(Sender: TTyRichPrintPages; ANumber: Integer;
  APage: TBGRABitmap);
begin
  Drawn := Drawn + IntToStr(ANumber) + ' ';
end;

procedure TTyRichPrintTest.FailingDraw(Sender: TObject; ACanvas: TCanvas;
  const ASheet: TTyRichPrintSheet; APage, APageCount: Integer);
begin
  raise Exception.Create('the handler failed');
end;

{ Minor 1: keep-with-next is moot before a paragraph that starts a page anyway: no page
  holding the heading alone. }
procedure TTyRichPrintTest.KeepWithNextBeforeAPageBreakBefore;
begin
  AssertEquals('-R', Paginate(CPageHead + 'a\par b\par c\par d\par e\par\keepn H\par' + CLine +
    '\pagebb\cf1 P}', 320, 200));
end;

{ Minor 5: copies the job makes itself are collated only when Collate says so; uncollated,
  each page is laid out once and sent Copies times. }
procedure TTyRichPrintTest.CopiesTheJobMakesFollowCollate;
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
    canvas := TMemoryPrinterCanvas(fake.Canvas);
    fake.Copies := 2;
    fake.CannotRenderCopies := True;
    pages := TTyRichPrintPages.Create(R, 320, 50, 96);
    try
      pages.OnDrawPage := @NoteDrawn;
      AssertTrue('collated by default', pages.Collate);
      pages.Print('copies', 2, 3, Rect(10, 15, 330, 65));
      AssertEquals('collated: the range twice', '2 3 2 3 ', Drawn);
      AssertEquals(4, canvas.Started);
      Drawn := '';
      pages.Collate := False;
      pages.Print('copies', 2, 3, Rect(10, 15, 330, 65));
      AssertEquals('uncollated: each page once, sent twice', '2 3 ', Drawn);
      AssertEquals(4 + 4, canvas.Started);
    finally
      pages.Free;
    end;
  finally
    PutBackPrinter;
    fake.Free;
  end;
end;

{ Minor 10: a handler of OnDrawPage that raises while the preview shows its pages is reported
  once, however often the preview lays its page out again; the page still shows. }
procedure TTyRichPrintTest.DrawPageErrorInThePreviewShownOnce;
var
  job: TProbePrinter;
  fake: TFakePrinter;
  form: TTyRichPreviewForm;
begin
  Load(ManyLines(90));
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TProbePrinter.Create(nil);
  try
    job.RichEdit := R;
    job.OnDrawPage := @FailingDraw;
    form := job.NewPreview;
    try
      AssertNotNull('the page shows', form.PageImage);
      form.SetZoomMode(rpzWidth);
      form.GoToPage(2);
      form.ChangeZoom(10);
      AssertNotNull(form.PageImage);
      AssertEquals('reported once', 1, job.DrawFailures);
    finally
      form.Free;
    end;
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

{ Named risk 2: a selection that starts at the \page object takes it along (its own page,
  then the text). A selection start put at the separator after it rests before the object
  (the caret's resting place before a run of objects with no width), so it is the same
  selection. }
procedure TTyRichPrintTest.SelectionStartingAtTheBreak;
var
  pages: TTyRichPrintPages;
  upTo, at: Int64;
begin
  Load(CFourPages);
  upTo := R.Document.Text.ParaStart(1) + 3;
  for at := R.Document.Text.ParaStart(1) - 2 to R.Document.Text.ParaStart(1) - 1 do
  begin
    R.SelStart := at;
    R.SelLength := upTo - R.SelStart;
    AssertEquals('the selection starts at the break', R.Document.Text.ParaStart(1) - 2,
      R.SelStart);
    SelectionCopy := True;
    pages := TTyRichPrintPages.Create(R, 320, 200, 96, True);
    try
      AssertEquals('the break''s page, then the text', 2, pages.PageCount);
    finally
      pages.Free;
    end;
  end;
end;

{ I2 (the fallback): a paragraph longer than printing lays out (CRichPrintMaxParaChars) is
  refused with a clear error before any page is laid out or printed, naming it and its
  length; nothing grows without bound. }
procedure TTyRichPrintTest.HugeParagraphRefusedBeforePrinting;
var
  s: RawByteString;
  i: Integer;
  pages: TTyRichPrintPages;
  t: QWord;
begin
  SetLength(s, 3000000);
  for i := 1 to Length(s) do
    if i mod 5 = 0 then s[i] := ' ' else s[i] := 'a';
  Load('{\rtf1 first\par ' + s + '}');
  AssertEquals(3000000, R.Document.Text.ParaLength(1));
  t := GetTickCount64;
  try
    pages := TTyRichPrintPages.Create(R, 600, 800, 96);
    pages.Free;
    Fail('a 3,000,000-character paragraph must be refused');
  except
    on E: EPrinter do
    begin
      AssertEquals(Format(rsPrnParagraphTooLong, [2, Int64(3000000), CRichPrintMaxParaChars]),
        E.Message);
    end;
  end;
  AssertTrue(Format('refused at once (%d ms), nothing laid out', [GetTickCount64 - t]),
    GetTickCount64 - t < 2000);
  AssertFalse('the document is free again', R.Document.Saving);
end;

type
  { The default Progress path, all of it but showing the window. }
  TQuietProgressPrinter = class(TTyRichEditPrinter)
  public
    Shown: Integer;
    WasDisabled, Built: Boolean;
    Watch: TForm;
    procedure DisableOtherFormsFor(AExcept: TCustomForm);
    procedure EndProgressNow;
  protected
    procedure ShowProgressWindow(ADialog: TTyProgressDialog); override;
    function ExecutePrintDialog: Boolean; override;
  end;

procedure TQuietProgressPrinter.DisableOtherFormsFor(AExcept: TCustomForm);
begin
  DisableOtherForms(AExcept);
end;

procedure TQuietProgressPrinter.EndProgressNow;
begin
  EndProgress;
end;

procedure TQuietProgressPrinter.ShowProgressWindow(ADialog: TTyProgressDialog);
begin
  Inc(Shown);
  Built := (ADialog.BuildForm <> nil) and ADialog.Cancelable and not ADialog.Cancelled;
  WasDisabled := not IsWindowEnabled(Watch.Handle);
end;

function TQuietProgressPrinter.ExecutePrintDialog: Boolean;
begin
  PrintDialog.PrintRange := prAllPages;
  Result := True;
end;

{ I-2 / m8: a modal form disables the other windows by window (EnableWindow), not by Enabled.
  The default progress path (window not shown) leaves such a window disabled when it ends;
  it never enables a window it did not disable. }
procedure TTyRichPrintTest.ProgressLeavesAModalsDisabledWindowsAlone;
var
  job: TQuietProgressPrinter;
  fake: TFakePrinter;
  watch: TForm;
begin
  Load(CFourPages);
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  watch := TForm.CreateNew(nil);
  job := TQuietProgressPrinter.Create(nil);
  try
    fake.CanvasClass := TMemoryPrinterCanvas;
    watch.HandleNeeded;
    EnableWindow(watch.Handle, False);   // what ShowModal does to the other windows
    AssertTrue('Enabled stays True', watch.Enabled);
    job.Watch := watch;
    job.RichEdit := R;
    job.ProgressDelay := 0;
    AssertTrue(job.Print);
    AssertEquals('the default path reached the window', 1, job.Shown);
    AssertTrue('a built, cancelable progress dialog', job.Built);
    AssertTrue('disabled while the progress shows', job.WasDisabled);
    AssertFalse('still disabled after it: the modal form''s', IsWindowEnabled(watch.Handle));
    // directly too
    job.DisableOtherFormsFor(nil);
    job.EndProgressNow;
    AssertFalse('still disabled', IsWindowEnabled(watch.Handle));
  finally
    job.Free;
    watch.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

{ I-3: a file Word wrote (tests/fixtures/rtf/word-sections-clean.rtf): "one", a continuous
  section break, "two", a next-page section break, "three". Word prints 2 pages, "two" on
  page 1, "three" on page 2. Word writes \pard\plain after each \sectd, which clears the
  character state. }
procedure TTyRichPrintTest.WordsContinuousSectionBreak;
var
  f: TMemoryStream;
  s: RawByteString;
  pages: TTyRichPrintPages;
begin
  f := TMemoryStream.Create;
  try
    f.LoadFromFile(RepoRoot + 'tests' + PathDelim + 'fixtures' + PathDelim + 'rtf' + PathDelim +
      'word-sections-clean.rtf');
    SetString(s, PAnsiChar(f.Memory), f.Size);
  finally
    f.Free;
  end;
  Load(s);
  AssertTrue('"two" in paragraph 2', Pos('two', R.Lines[1]) > 0);
  AssertTrue('"three" in paragraph 3', Pos('three', R.Lines[2]) > 0);
  pages := TTyRichPrintPages.Create(R, 600, 900, 96);
  try
    AssertEquals('Word: 2 pages', 2, pages.PageCount);
    AssertEquals('"two" on page 1', 1, pages.PageOfPos(R.Document.Text.ParaStart(1) + 1));
    AssertEquals('"three" on page 2', 2, pages.PageOfPos(R.Document.Text.ParaStart(2) + 1));
  finally
    pages.Free;
  end;
end;

{ I-3, m3: a section's break kind is its own: \plain after \sectd\sbknone keeps it
  continuous; a first section's \sbknone does not make a later next-page break continuous. }
procedure TTyRichPrintTest.SectionBreakKindsBelongToTheirSection;
begin
  AssertEquals('continuous, \plain after it', 'R',
    Paginate(CPageHead + 'one\par\sect\sectd\sbknone\pard\plain\cf1 two}', 320, 200));
  AssertEquals('continuous, no \plain', 'R',
    Paginate(CPageHead + 'one\par\sect\sectd\sbknone \cf1 two}', 320, 200));
  AssertEquals('a next-page break after a continuous first section', '-R',
    Paginate('{\rtf1{\colortbl;\red255\green0\blue0;}\sectd\sbknone\fs20\sl-480\slmult0 ' +
      'one\par\sect\sectd \cf1 two}', 320, 200));
  AssertEquals('continuous, then next page', '-R',
    Paginate(CPageHead + 'one\par\sect\sectd\sbknone\pard\plain two\par\sect\sectd\pard\plain' +
      '\cf1 three}', 320, 200));
end;

{ m4: in print, a continuous section break and a \page in a table cell are no breaks: they do
  not end their line (one line fits the page, two do not). }
procedure TTyRichPrintTest.BreaksThatAreNoBreaksKeepTheirLine;
begin
  AssertEquals('a continuous section break inside a line', 'R',
    Paginate(CPageHead + '\cf1 a\sect\sectd\sbknone b}', 320, 40));
  AssertEquals('a \page in a table cell', 'R',
    Paginate(CPageHead + '\trowd\cellx3000\pard\intbl\fs20\sl-480\slmult0\cf1 a\page b\cell\row}',
      320, 40));
end;

{ m5: a \page in hidden text is no page break. }
procedure TTyRichPrintTest.HiddenPageBreakIsNoBreak;
begin
  AssertEquals('R', Paginate(CPageHead + 'one{\v\page}\par\cf1 two}', 320, 200));
end;

type
  { The page dialog answered without a window: what DocumentMargins reads while it is up,
    then OK or Cancel, with a left margin given. }
  TPageSetupProbe = class(TTyRichEditPrinter)
  public
    Answer, Raises: Boolean;
    NewLeft: Integer;
    ReadWhileUp: string;
  protected
    function ExecutePageDialog: Boolean; override;
  end;

function TPageSetupProbe.ExecutePageDialog: Boolean;
begin
  ReadWhileUp := ReadWhileUp + BoolToStr(DocumentMargins, 'on', 'off') + ' ';
  if NewLeft > 0 then PageDialog.MarginLeft := NewLeft;
  if Raises then raise Exception.Create('the dialog failed');
  Result := Answer;
end;

{ m1: reading DocumentMargins while the page setup dialog is up does not turn it off, and a
  cancelled page setup leaves the margins and DocumentMargins as they were. }
procedure TTyRichPrintTest.CancelledPageSetupChangesNothing;
var
  job: TPageSetupProbe;
  fake: TFakePrinter;
begin
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TPageSetupProbe.Create(nil);
  try
    Load('{\rtf1\margl2880 x}');
    job.RichEdit := R;
    job.Answer := False;
    AssertFalse(job.PageSetup);
    AssertEquals('read while the dialog is up', 'on ', job.ReadWhileUp);
    AssertTrue('still on after Cancel', job.DocumentMargins);
    AssertEquals('the left margin as it was', 2540, job.MarginLeft);
    AssertEquals('the document''s margins print', 600, job.Sheet.Content.Left);
    // OK with the document's margins unchanged: still on
    job.Answer := True;
    AssertTrue(job.PageSetup);
    AssertTrue('OK without a change: still on', job.DocumentMargins);
    AssertEquals(2540, job.MarginLeft);
    // OK with another left margin: off, the user's margin
    job.NewLeft := 1000;
    AssertTrue(job.PageSetup);
    AssertFalse('a margin given: off', job.DocumentMargins);
    AssertEquals(1000, job.MarginLeft);
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

{ m6: the check for a paragraph too long to print walks the paragraphs once per content: a
  second set of pages for the same content does not walk them again; an edit does. }
procedure TTyRichPrintTest.LengthCheckOncePerContent;
var
  before: Int64;
begin
  Load(ManyLines(50));
  TTyRichPrintPages.Create(R, 320, 200, 96).Free;
  before := TyRichPrintParagraphScans;
  TTyRichPrintPages.Create(R, 320, 200, 96).Free;
  TTyRichPrintPages.Create(R, 320, 200, 96).Free;
  AssertEquals('the same content: not walked again', before, TyRichPrintParagraphScans);
  R.SelStart := 0;
  R.SelText := 'x';
  TTyRichPrintPages.Create(R, 320, 200, 96).Free;
  AssertEquals('changed content: walked once', before + 1, TyRichPrintParagraphScans);
end;

{ Fix round 4, item 1: a page dialog that raises leaves the margins and DocumentMargins as
  they were (the result PageSetup decides by is set before the dialog runs). }
procedure TTyRichPrintTest.PageSetupDialogThatRaises;
var
  job: TPageSetupProbe;
  fake: TFakePrinter;
begin
  fake := NewStandardFakePrinter;
  UseFakePrinter(fake);
  job := TPageSetupProbe.Create(nil);
  try
    Load('{\rtf1\margl2880 x}');
    job.RichEdit := R;
    job.Answer := True;
    job.Raises := True;
    job.NewLeft := 1000;
    try
      job.PageSetup;
      Fail('the dialog raised');
    except
      on E: Exception do AssertEquals('the dialog failed', E.Message);
    end;
    AssertTrue('still on', job.DocumentMargins);
    AssertEquals('the left margin as it was', 2540, job.MarginLeft);
  finally
    job.Free;
    PutBackPrinter;
    fake.Free;
  end;
end;

function TwoParagraphs(AFirst, ASecond: Integer): RawByteString;
var
  a, b: RawByteString;
  i: Integer;
begin
  SetLength(a, AFirst);
  for i := 1 to AFirst do
    if i mod 5 = 0 then a[i] := ' ' else a[i] := 'a';
  SetLength(b, ASecond);
  for i := 1 to ASecond do
    if i mod 5 = 0 then b[i] := ' ' else b[i] := 'b';
  Result := '{\rtf1 ' + a + '\par ' + b + '}';
end;

{ Item 2: a document checked once and freed, then a new one - same paragraph count, same
  length, loaded the same way, likely at the same address - with a paragraph over the cap:
  refused. }
procedure TTyRichPrintTest.LengthCheckNotFooledByANewDocument;
var
  st: TStringStream;
begin
  st := TStringStream.Create(TwoParagraphs(1500000, 1500000));
  try
    R.LoadFromStream(st, rfRtf);
    R.FinishLoading;
  finally
    st.Free;
  end;
  TTyRichPrintPages.Create(R, 320, 200, 96).Free;   // passes: two of 1,500,000
  FreeAndNil(R);
  R := TTyRichEdit.Create(nil);
  R.Controller := C;
  R.SetBounds(0, 0, 180, 80);
  st := TStringStream.Create(TwoParagraphs(2900000, 100000));
  try
    R.LoadFromStream(st, rfRtf);
    R.FinishLoading;
  finally
    st.Free;
  end;
  try
    TTyRichPrintPages.Create(R, 320, 200, 96).Free;
    Fail('a 2,900,000-character paragraph must be refused');
  except
    on E: EPrinter do ;
  end;
end;

{ Item 3: a selection that spans the continuous section break of Word's file prints the text
  after the break on the same page; so does that range copied (its RTF flavour) and pasted
  into a document of its own. }
procedure TTyRichPrintTest.ContinuousBreakInASelectionAndACopy;
var
  f: TMemoryStream;
  s: RawByteString;
  pages: TTyRichPrintPages;
  copy: TStringStream;
  other: TTyRichEdit;
begin
  f := TMemoryStream.Create;
  try
    f.LoadFromFile(RepoRoot + 'tests' + PathDelim + 'fixtures' + PathDelim + 'rtf' + PathDelim +
      'word-sections-clean.rtf');
    SetString(s, PAnsiChar(f.Memory), f.Size);
  finally
    f.Free;
  end;
  Load(s);
  // "one" through "two": the continuous break inside
  R.SelStart := 0;
  R.SelLength := R.Document.Text.ParaStart(1) + 4;
  SelectionCopy := True;
  pages := TTyRichPrintPages.Create(R, 600, 900, 96, True);
  try
    AssertEquals('the selection: one page', 1, pages.PageCount);
  finally
    pages.Free;
  end;
  copy := TStringStream.Create('');
  other := TTyRichEdit.Create(nil);
  try
    TyRichSaveRtfRange(R.Document, copy, R.SelStart, R.SelLength);
    copy.Position := 0;
    other.Controller := C;
    other.SetBounds(0, 0, 180, 80);
    other.LoadFromStream(copy, rfRtf);
    other.FinishLoading;
    pages := TTyRichPrintPages.Create(other, 600, 900, 96);
    try
      AssertEquals('the copy: one page', 1, pages.PageCount);
    finally
      pages.Free;
    end;
  finally
    other.Free;
    copy.Free;
  end;
end;

{ Item 4: the Word fixture read on demand (TyRichLoadRtf, paragraphs parsed when asked) gives
  the pages the whole parse gives. }
procedure TTyRichPrintTest.WordFixtureLoadedOnDemand;
var
  f: TMemoryStream;
  pages: TTyRichPrintPages;
  rtfLoad: TTyRtfLoad;
begin
  f := TMemoryStream.Create;
  try
    f.LoadFromFile(RepoRoot + 'tests' + PathDelim + 'fixtures' + PathDelim + 'rtf' + PathDelim +
      'word-sections-clean.rtf');
    f.Position := 0;
    TyRichLoadRtf(R.Document, f);
  finally
    f.Free;
  end;
  rtfLoad := TyRichRtfLoadOf(R.Document);
  AssertTrue('read on demand', (rtfLoad <> nil) and not rtfLoad.Whole);
  pages := TTyRichPrintPages.Create(R, 600, 900, 96);
  try
    AssertEquals('Word: 2 pages', 2, pages.PageCount);
    AssertEquals('"two" on page 1', 1, pages.PageOfPos(R.Document.Text.ParaStart(1) + 1));
    AssertEquals('"three" on page 2', 2, pages.PageOfPos(R.Document.Text.ParaStart(2) + 1));
  finally
    pages.Free;
  end;
end;

type
  { Which forms show is the test's: two forms with handles, never shown, taken as showing. }
  TShowingProbe = class(TQuietProgressPrinter)
  public
    Showing: TList;
  protected
    function WindowShowing(AForm: TCustomForm): Boolean; override;
  end;

function TShowingProbe.WindowShowing(AForm: TCustomForm): Boolean;
begin
  Result := (Showing <> nil) and (Showing.IndexOf(AForm) >= 0);
end;

{ Item 5: the progress window disables a showing, enabled form and enables it again; it
  leaves alone a form a modal one disabled, and the form it was told to keep. }
procedure TTyRichPrintTest.ProgressDisablesShowingFormsAndGivesThemBack;
var
  job: TShowingProbe;
  open, modal, keep: TForm;
begin
  open := TForm.CreateNew(nil);
  modal := TForm.CreateNew(nil);
  keep := TForm.CreateNew(nil);
  job := TShowingProbe.Create(nil);
  job.Showing := TList.Create;
  try
    open.HandleNeeded;
    modal.HandleNeeded;
    keep.HandleNeeded;
    job.Showing.Add(open);
    job.Showing.Add(modal);
    job.Showing.Add(keep);
    EnableWindow(modal.Handle, False);
    job.DisableOtherFormsFor(keep);
    AssertFalse('the showing form is disabled', IsWindowEnabled(open.Handle));
    AssertTrue('the kept form (the progress window) takes input', IsWindowEnabled(keep.Handle));
    AssertFalse(IsWindowEnabled(modal.Handle));
    job.EndProgressNow;
    AssertTrue('enabled again', IsWindowEnabled(open.Handle));
    AssertFalse('the modal form''s stays disabled', IsWindowEnabled(modal.Handle));
    AssertTrue(IsWindowEnabled(keep.Handle));
  finally
    job.Showing.Free;
    job.Free;
    keep.Free;
    modal.Free;
    open.Free;
  end;
end;

function WordSectionsFixture: RawByteString;
var
  f: TMemoryStream;
begin
  f := TMemoryStream.Create;
  try
    f.LoadFromFile(RepoRoot + 'tests' + PathDelim + 'fixtures' + PathDelim + 'rtf' + PathDelim +
      'word-sections-clean.rtf');
    SetString(Result, PAnsiChar(f.Memory), f.Size);
  finally
    f.Free;
  end;
end;

{ A paragraph written from the model writes a continuous section break as Word does:
  \sect\sectd\sbknone, no group (Word reads {\sectd\sbknone} as a next-page break), then
  \plain and the next run's formats, so the character state is clean after it. An edited
  paragraph saved, loaded and saved again is the same, and still continuous. }
procedure TTyRichPrintTest.ContinuousBreakWrittenAsWordWritesIt;
var
  ranged, first, second: TStringStream;
  s: RawByteString;
  i: Integer;
  other: TTyRichEdit;
  pages: TTyRichPrintPages;
begin
  Load(WordSectionsFixture);
  ranged := TStringStream.Create('');
  try
    TyRichSaveRtfRange(R.Document, ranged, 0, R.Document.Text.ParaStart(1) + 4);
    s := ranged.DataString;
  finally
    ranged.Free;
  end;
  i := Pos('\sectd\sbknone', s);
  AssertTrue('the section''s words are written', i > 0);
  Dec(i);
  while (i > 0) and (s[i] in [' ', #13, #10]) do Dec(i);
  AssertTrue('right after \sect, not in a group: ' + Copy(s, Max(1, i - 10), 40),
    (i >= 5) and (Copy(s, i - 4, 5) = '\sect'));
  // edited, saved, loaded, saved again
  R.SelStart := R.Document.Text.ParaStart(1) + 1;
  R.SelLength := 0;
  R.SelText := 'x';
  first := TStringStream.Create('');
  second := TStringStream.Create('');
  other := TTyRichEdit.Create(nil);
  try
    R.SaveToStream(first, rfRtf);
    first.Position := 0;
    other.Controller := C;
    other.SetBounds(0, 0, 180, 80);
    other.LoadFromStream(first, rfRtf);
    other.FinishLoading;
    other.SaveToStream(second, rfRtf);
    AssertTrue('stable: the second save is the first', first.DataString = second.DataString);
    pages := TTyRichPrintPages.Create(other, 600, 900, 96);
    try
      AssertEquals('still continuous: Word''s 2 pages', 2, pages.PageCount);
      AssertEquals('"xtwo" on page 1', 1, pages.PageOfPos(other.Document.Text.ParaStart(1) + 1));
    finally
      pages.Free;
    end;
  finally
    other.Free;
    second.Free;
    first.Free;
  end;
end;

initialization
  RegisterTest(TTyRichPrintTest);
end.
