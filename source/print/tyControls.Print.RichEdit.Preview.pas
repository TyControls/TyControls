unit tyControls.Print.RichEdit.Preview;

{ Print UI for a RichEdit. One instance keeps an application's page margins
  across commands. The printer, paper and orientation follow LCL's Printer.
  Neither preview nor setup writes to the document or changes the editor view. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, Dialogs, PrintersDlgs, BGRABitmap,
  tyControls.Component,
  tyControls.RichEdit, tyControls.Painter, tyControls.Dialogs, tyControls.TyLabel,
  tyControls.Button, tyControls.SpinEdit, tyControls.ScrollBox, tyControls.GlyphButtons,
  tyControls.Dialogs.Progress, tyControls.Print.Dialogs, tyControls.Print.RichEdit;

type
  TTyRichPrintSheet = record
    { Whole sheet and body at PPI, measured from the paper's top left. }
    Width, Height, PPI: Integer;
    Content: TRect;
    { In printer pixels relative to the printable area's top left: the body (OutputRect) and
      the whole sheet (PaperRect, beyond the printable area where the printer cannot print). }
    OutputRect, PaperRect: TRect;
    CanPrint: Boolean;
    PrinterName, PaperName: string;
  end;

  { Draws on page APage of APageCount after its body was drawn: ACanvas is the whole sheet,
    ASheet.Width x ASheet.Height pixels at ASheet.PPI, origin at the paper's top left, the
    body at ASheet.Content - a header, a footer, a page number go in the margins. The preview
    shows what it draws and the printer prints it. Page numbers are the document's (1 ..
    APageCount), also when a range is printed. }
  TTyRichPrintPageEvent = procedure(Sender: TObject; ACanvas: TCanvas;
    const ASheet: TTyRichPrintSheet; APage, APageCount: Integer) of object;

  TTyRichPreviewForm = class;

  { Prints a rich edit: page setup, printer setup, print preview and print, with the page's
    margins kept across commands. TTyRichEditPrinter publishes it. }
  TTyCustomRichEditPrinter = class(TTyComponent)
  private
    FOnDrawPage: TTyRichPrintPageEvent;
    FDocumentMargins: Boolean;
    { The page dialog's left and right margins when DocumentMargins was last turned on: other
      values there mean somebody set them, which turns it off. }
    FFollowLeft, FFollowRight: Integer;
    FEdit: TTyCustomRichEdit;
    FTitle: TCaption;
    FPageDialog: TTyPageSetupDialog;
    FPrintDialog: TTyPrintDialog;
    FPrinterDialog: TTyPrinterSetupDialog;
    FProgress: TTyProgressDialog;
    FProgressTick: QWord;
    { Progress calls on the stack: above 0 the progress window's message pump is running, and
      nothing that lays the pages out or frees the window may start. }
    FInProgress: Integer;
    FDisabledForms: TList;
    FProgressDelay: Cardinal;
    // a preview is laying a page out (OnDrawPage failures are reported once, not raised)
    FPreviewing: Integer;
    FDrawFailed: Boolean;
    FDrawError: string;
    procedure CheckIdle;
    procedure ShowDrawError(AData: PtrInt);
    function GetDocumentMargins: Boolean;
    procedure SetDocumentMargins(AValue: Boolean);
    procedure CheckDocumentMargins;
    procedure SetRichEdit(AValue: TTyCustomRichEdit);
    procedure SheetPage(Sender: TTyRichPrintPages; ANumber: Integer; APage: TBGRABitmap);
    procedure PagesProgress(Sender: TObject; AStage: TTyRichPrintStage;
      ADone, ATotal: Integer; var ACancel: Boolean);
    function GetMargin(AIndex: Integer): Integer;
    procedure SetMargin(AIndex: Integer; AValue: Integer);
    function GetUnits: TPageMeasureUnits;
    procedure SetUnits(AValue: TPageMeasureUnits);
    { The dialog's measure: its units in an inch. }
    function UnitsPerInch: Double;
    function PrintPages(const ASheet: TTyRichPrintSheet; APages: TTyRichPrintPages;
      ACurrent: Integer): Boolean;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Loaded; override;
    { The pages of the rich edit (or of its selection) for ASheet's body. }
    function NewPages(const ASheet: TTyRichPrintSheet; ASelection: Boolean): TTyRichPrintPages; virtual;
    { Progress of counting the pages and of sending them (TTyRichPrintProgressEvent); False
      cancels. The default shows the package's progress dialog, with Cancel, once the work has
      taken half a second. }
    function Progress(AStage: TTyRichPrintStage; ADone, ATotal: Integer): Boolean; virtual;
    { Shows PrintDialog; True when the user chose to print. }
    function ExecutePrintDialog: Boolean; virtual;
    { Shows PageDialog for PageSetup; True when the user confirmed it. }
    function ExecutePageDialog: Boolean; virtual;
    { The end of counting or printing: the progress dialog goes and the other forms take
      input again. Called while a Progress call is still running (from inside its message
      pump), it waits for the outermost end. }
    procedure EndProgress;
    { Disables the application's forms but AExcept until EndProgress, as a modal form does:
      while the progress window shows, nothing else takes input. }
    procedure DisableOtherForms(AExcept: TCustomForm);
    { Shows the progress window the default Progress made: a seam for a test, which builds
      everything else without a window. }
    procedure ShowProgressWindow(ADialog: TTyProgressDialog); virtual;
    { Whether AForm's window shows (DisableOtherForms disables only those): a seam for a
      test, which may not show a window. }
    function WindowShowing(AForm: TCustomForm): Boolean; virtual;
    { How long counting or printing runs before the default Progress shows its window, in
      milliseconds (500). }
    property ProgressDelay: Cardinal read FProgressDelay write FProgressDelay;
    { The preview window Preview shows, built and not shown. }
    function CreatePreviewForm: TTyRichPreviewForm; virtual;
    { OnDrawPage raised while the preview showed a page: called once a preview window, after
      the paint; the default shows the message. }
    procedure DrawPageFailed(E: Exception); virtual;
    { Asks for the range in PrintDialog and prints APages (laid out for ASheet), laid out
      again when the dialog changed the paper. ACurrent: the page the preview shows, 0 for
      the caret's - "Current page" prints the page that holds its start after any reflow.
      False when the user cancelled. }
    function PrintFrom(const ASheet: TTyRichPrintSheet; APages: TTyRichPrintPages;
      ACurrent: Integer): Boolean;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { A progress call is running (its window pumps messages): Print, Preview, PrintFrom,
      PageSetup, PrinterSetup and RenderPages raise EPrinter (busy), the preview's commands
      do nothing. }
    function Busy: Boolean;
    function Sheet: TTyRichPrintSheet;
    function PrinterSetup: Boolean;
    function PageSetup: Boolean;
    { True only after a job has actually been sent. Print asks for a printer
      and range first. Current page means the caret page or the displayed page. }
    function Print: Boolean;
    function Preview: Boolean;
    { Pages AFirst .. ALast of the rich edit as the preview shows them and the printer prints
      them: whole sheets, OnDrawPage drawn. }
    procedure RenderPages(AFirst, ALast: Integer; APage: TTyRichPageEvent);
    { The page setup dialog: it holds the margins and their unit (the properties below are
      its values). }
    property PageDialog: TTyPageSetupDialog read FPageDialog;
    property PrintDialog: TTyPrintDialog read FPrintDialog;
    property PrinterDialog: TTyPrinterSetupDialog read FPrinterDialog;
    property RichEdit: TTyCustomRichEdit read FEdit write SetRichEdit;
    { A caption, so a form's translation reaches it as it reaches the print dialogs' titles. }
    property Title: TCaption read FTitle write FTitle;
    { The page's margins in Units (hundredths of a millimetre or thousandths of an inch, as
      the page setup dialog has them). Top and bottom always; left and right when
      DocumentMargins is False. }
    property MarginLeft: Integer index 0 read GetMargin write SetMargin default 2540;
    property MarginTop: Integer index 1 read GetMargin write SetMargin default 2540;
    property MarginRight: Integer index 2 read GetMargin write SetMargin default 2540;
    property MarginBottom: Integer index 3 read GetMargin write SetMargin default 2540;
    property Units: TPageMeasureUnits read GetUnits write SetUnits default pmMillimeters;
    { True: the left and right margins are the document's own (RTF \margl, \margr), read
      each time - another document loaded brings its margins. A left or right margin set
      through MarginLeft / MarginRight, PageDialog or Page Setup turns it off. }
    property DocumentMargins: Boolean read GetDocumentMargins write SetDocumentMargins
      default True;
    property OnDrawPage: TTyRichPrintPageEvent read FOnDrawPage write FOnDrawPage;
  end;

  TTyRichEditPrinter = class(TTyCustomRichEditPrinter)
  published
    property Version;
    property RichEdit;
    property Title;
    property MarginLeft;
    property MarginTop;
    property MarginRight;
    property MarginBottom;
    property Units;
    property DocumentMargins;
    property OnDrawPage;
  end;

  { The same paper, shadow and margin geometry as the page setup dialog.
    Cache only the visible page, at its display size. }
  TTyRichPreviewPaper = class(TTyPagePreview)
  private
    FImage: TBGRABitmap;
    procedure ReceivePage(ANumber: Integer; APage: TBGRABitmap);
  protected
    procedure Paint; override;
  public
    destructor Destroy; override;
    procedure Display(APages: TTyRichPrintPages; ANumber: Integer);
  end;

  { How the preview sizes the page: the whole page, its width, or a percentage. }
  TTyRichPreviewZoom = (rpzPage, rpzWidth, rpzPercent);

  TTyRichPreviewForm = class(TTyDialog)
  private
    FJob: TTyCustomRichEditPrinter;
    FSheet: TTyRichPrintSheet;
    FPages: TTyRichPrintPages;
    FBox: TTyScrollBox;
    FPaper: TTyRichPreviewPaper;
    FPrev, FNext, FMinus, FPlus: TTyGlyphButton;
    FNumber: TTySpinEdit;
    FTotal, FInfo: TTyLabel;
    FZoom, FFitPage, FFitWidth, FSetup, FPrinter, FPrint: TTyButton;
    FMode: TTyRichPreviewZoom;
    FPaperDirty: Boolean;
    FPercent, FCurrent: Integer;
    FUpdating: Boolean;
    procedure Command(Sender: TObject);
    procedure PageChanged(Sender: TObject);
    procedure Wheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint; var Handled: Boolean);
    procedure SizePaper;
    procedure ShowPage;
    function GetPageCount: Integer;
    function GetPageImage: TBGRABitmap;
  protected
    procedure LayoutContent; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor CreateFor(AJob: TTyCustomRichEditPrinter);
    destructor Destroy; override;
    { Lays the pages out again: after the page setup or the printer changed. }
    procedure RefreshPages;
    procedure GoToPage(ANumber: Integer);
    { ADelta percent larger or smaller; 0: 100 %. }
    procedure ChangeZoom(ADelta: Integer);
    procedure SetZoomMode(AMode: TTyRichPreviewZoom);
    property CurrentPage: Integer read FCurrent;
    property PageCount: Integer read GetPageCount;
    property ZoomMode: TTyRichPreviewZoom read FMode;
    property ZoomPercent: Integer read FPercent;
    { The page as the preview shows it (its display size); nil before the first. }
    property PageImage: TBGRABitmap read GetPageImage;
    property PreviousButton: TTyGlyphButton read FPrev;
    property NextButton: TTyGlyphButton read FNext;
    property PrintButton: TTyButton read FPrint;
    property PageSetupButton: TTyButton read FSetup;
    property PrinterButton: TTyButton read FPrinter;
  end;

implementation

uses
  Math, LCLType, LCLIntf, Printers, OSPrinters,
  BGRABitmapTypes, tyControls.StrConsts, tyControls.Print.StrConsts;

constructor TTyCustomRichEditPrinter.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FPrinterDialog := TTyPrinterSetupDialog.Create(Self);
  FPrintDialog := TTyPrintDialog.Create(Self);
  FPrintDialog.Options := [poWarning, poPageNums, poPrintToFile];
  FPageDialog := TTyPageSetupDialog.Create(Self);
  FPageDialog.Options := [psoMargins, psoDefaultMinMargins, psoWarning];
  FPageDialog.Units := pmMillimeters;
  FPageDialog.MarginLeft := 2540;
  FPageDialog.MarginTop := 2540;
  FPageDialog.MarginRight := 2540;
  FPageDialog.MarginBottom := 2540;
  FDocumentMargins := True;
  FFollowLeft := 2540;
  FFollowRight := 2540;
  FProgressDelay := 500;
end;

procedure TTyCustomRichEditPrinter.CheckDocumentMargins;
begin
  if FDocumentMargins and not (csLoading in ComponentState) and
    ((FPageDialog.MarginLeft <> FFollowLeft) or (FPageDialog.MarginRight <> FFollowRight)) then
    FDocumentMargins := False;
end;

function TTyCustomRichEditPrinter.GetDocumentMargins: Boolean;
begin
  CheckDocumentMargins;
  Result := FDocumentMargins;
end;

procedure TTyCustomRichEditPrinter.SetDocumentMargins(AValue: Boolean);
begin
  FDocumentMargins := AValue;
  FFollowLeft := FPageDialog.MarginLeft;
  FFollowRight := FPageDialog.MarginRight;
end;

procedure TTyCustomRichEditPrinter.Loaded;
begin
  inherited Loaded;
  // the margins were read before DocumentMargins: they do not turn it off
  if FDocumentMargins then SetDocumentMargins(True);
end;

function TTyCustomRichEditPrinter.GetMargin(AIndex: Integer): Integer;
begin
  case AIndex of
    0: Result := FPageDialog.MarginLeft;
    1: Result := FPageDialog.MarginTop;
    2: Result := FPageDialog.MarginRight;
  else
    Result := FPageDialog.MarginBottom;
  end;
end;

procedure TTyCustomRichEditPrinter.SetMargin(AIndex: Integer; AValue: Integer);
begin
  case AIndex of
    0: FPageDialog.MarginLeft := AValue;
    1: FPageDialog.MarginTop := AValue;
    2: FPageDialog.MarginRight := AValue;
  else
    FPageDialog.MarginBottom := AValue;
  end;
  CheckDocumentMargins;
end;

function TTyCustomRichEditPrinter.GetUnits: TPageMeasureUnits;
begin
  Result := FPageDialog.Units;
end;

procedure TTyCustomRichEditPrinter.SetUnits(AValue: TPageMeasureUnits);
begin
  FPageDialog.Units := AValue;
end;

function TTyCustomRichEditPrinter.UnitsPerInch: Double;
begin
  if (FPageDialog.Units = pmInches) or ((FPageDialog.Units = pmDefault) and TyLocaleUsesInches) then
    Result := 1000
  else Result := 2540;
end;

procedure TTyCustomRichEditPrinter.SetRichEdit(AValue: TTyCustomRichEdit);
begin
  if FEdit = AValue then Exit;
  if Assigned(FEdit) then FEdit.RemoveFreeNotification(Self);
  FEdit := AValue;
  if Assigned(FEdit) then FEdit.FreeNotification(Self);
end;

procedure TTyCustomRichEditPrinter.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FEdit) then FEdit := nil;
end;


type
  { Pages that know the sheet they were laid out for (OnDrawPage gets it). }
  TSheetPages = class(TTyRichPrintPages)
  public
    Sheet: TTyRichPrintSheet;
  end;

function TTyCustomRichEditPrinter.Sheet: TTyRichPrintSheet;
var
  setup: TTyPrintSetup;
  hw, m: TTyPageMargins;
  side: TTyPageSide;
  w, h, perInch: Double;
  dpi: Integer;
  dlg: TTyPageSetupDialog;
  docPaper: Boolean;
begin
  if FEdit = nil then raise EArgumentException.Create(rsPrnNoRichEdit);
  Result := Default(TTyRichPrintSheet);
  setup := TyReadPrintSetup(Printer);
  Result.CanPrint := setup.PrinterIndex >= 0;
  hw := Default(TTyPageMargins);
  docPaper := not Result.CanPrint;
  dpi := 300;
  if Result.CanPrint then
  begin
    Result.PrinterName := Printer.Printers[setup.PrinterIndex];
    Result.PaperName := setup.PaperName;
    { A paper the driver gives no size (a roll): the document's paper, printed from the
      paper's corner. Unknown unprintable borders: none. }
    if not TyPaperSizeInches(Printer, setup.PaperName, setup.Orientation, w, h) then
      docPaper := True
    else if not TyPrinterMinMarginsInches(Printer, setup.Orientation, hw) then
      hw := Default(TTyPageMargins);
    dpi := Min(Printer.XDPI, Printer.YDPI);
  end;
  if docPaper then
  begin
    { With no device installed, the document itself supplies the paper. }
    w := FEdit.Document.PaperWidth / 1440;
    h := FEdit.Document.PaperHeight / 1440;
    if w <= 0 then w := 210 / 25.4;
    if h <= 0 then h := 297 / 25.4;
  end;
  Result.PPI := TyRichPrintPPI(w, h, dpi);
  Result.Width := Round(w * Result.PPI);
  Result.Height := Round(h * Result.PPI);

  dlg := FPageDialog;
  perInch := UnitsPerInch;
  m[tpsLeft] := dlg.MarginLeft / perInch;
  m[tpsRight] := dlg.MarginRight / perInch;
  m[tpsTop] := dlg.MarginTop / perInch;
  m[tpsBottom] := dlg.MarginBottom / perInch;
  CheckDocumentMargins;
  if FDocumentMargins then
  begin
    m[tpsLeft] := FEdit.Document.MarginLeft / 1440;
    m[tpsRight] := FEdit.Document.MarginRight / 1440;
  end;
  for side := Low(side) to High(side) do m[side] := Max(hw[side], m[side]);
  Result.Content := Rect(Round(m[tpsLeft] * Result.PPI), Round(m[tpsTop] * Result.PPI),
    Round((w - m[tpsRight]) * Result.PPI), Round((h - m[tpsBottom]) * Result.PPI));
  if IsRectEmpty(Result.Content) then raise EPrinter.Create(rsPrnInvalidMargins);
  if Result.CanPrint and docPaper then
  begin
    Result.OutputRect := Rect(Round(m[tpsLeft] * Printer.XDPI), Round(m[tpsTop] * Printer.YDPI),
      Round((w - m[tpsRight]) * Printer.XDPI), Round((h - m[tpsBottom]) * Printer.YDPI));
    Result.PaperRect := Rect(0, 0, Round(w * Printer.XDPI), Round(h * Printer.YDPI));
  end
  else if Result.CanPrint then
  begin
    { LCL canvas (0,0) is already inside the unprintable border. }
    Result.OutputRect := Rect(Round((m[tpsLeft] - hw[tpsLeft]) * Printer.XDPI),
      Round((m[tpsTop] - hw[tpsTop]) * Printer.YDPI),
      Printer.PageWidth - Round((m[tpsRight] - hw[tpsRight]) * Printer.XDPI),
      Printer.PageHeight - Round((m[tpsBottom] - hw[tpsBottom]) * Printer.YDPI));
    if IsRectEmpty(Result.OutputRect) then raise EPrinter.Create(rsPrnInvalidMargins);
    Result.PaperRect.Left := -Round(hw[tpsLeft] * Printer.XDPI);
    Result.PaperRect.Top := -Round(hw[tpsTop] * Printer.YDPI);
    Result.PaperRect.Right := Result.PaperRect.Left + Round(w * Printer.XDPI);
    Result.PaperRect.Bottom := Result.PaperRect.Top + Round(h * Printer.YDPI);
  end;
end;

function TTyCustomRichEditPrinter.PrinterSetup: Boolean;
begin
  CheckIdle;
  if TyPrinterCount(Printer) = 0 then raise EPrinter.Create(rsPrnNoPrinter);
  Result := FPrinterDialog.Execute;
end;

function TTyCustomRichEditPrinter.PageSetup: Boolean;
var
  keptLeft, keptRight, keptFollowLeft, keptFollowRight, docLeft, docRight: Integer;
  following: Boolean;
begin
  CheckIdle;
  CheckDocumentMargins;
  keptLeft := FPageDialog.MarginLeft;
  keptRight := FPageDialog.MarginRight;
  keptFollowLeft := FFollowLeft;
  keptFollowRight := FFollowRight;
  following := FDocumentMargins and (FEdit <> nil);
  docLeft := keptLeft;
  docRight := keptRight;
  if following then
  begin
    { The dialog shows the margins the pages have: the document's. While it is up, those
      are what DocumentMargins follows, so a read of it changes nothing. }
    docLeft := Round(FEdit.Document.MarginLeft / 1440 * UnitsPerInch);
    docRight := Round(FEdit.Document.MarginRight / 1440 * UnitsPerInch);
    FPageDialog.MarginLeft := docLeft;
    FPageDialog.MarginRight := docRight;
    FFollowLeft := docLeft;
    FFollowRight := docRight;
  end;
  Result := False;   // before anything that can raise: the finally decides by it
  try
    Result := ExecutePageDialog;
  finally
    if following then
      if Result and ((FPageDialog.MarginLeft <> docLeft) or
        (FPageDialog.MarginRight <> docRight)) then
        FDocumentMargins := False   // the user's own margins from now on
      else
      begin
        // cancelled, or the document's margins kept: everything as it was
        FPageDialog.MarginLeft := keptLeft;
        FPageDialog.MarginRight := keptRight;
        FFollowLeft := keptFollowLeft;
        FFollowRight := keptFollowRight;
        FDocumentMargins := True;
      end;
  end;
end;

function TTyCustomRichEditPrinter.NewPages(const ASheet: TTyRichPrintSheet;
  ASelection: Boolean): TTyRichPrintPages;
begin
  Result := TSheetPages.Create(FEdit, ASheet.Content.Width, ASheet.Content.Height,
    ASheet.PPI, ASelection);
  try
    TSheetPages(Result).Sheet := ASheet;
    Result.SetSheet(ASheet.Width, ASheet.Height, ASheet.Content.Left, ASheet.Content.Top);
    Result.OnProgress := @PagesProgress;
    Result.OnDrawPage := @SheetPage;
  except
    Result.Free;
    raise;
  end;
end;

procedure TTyCustomRichEditPrinter.SheetPage(Sender: TTyRichPrintPages; ANumber: Integer;
  APage: TBGRABitmap);
begin
  if not Assigned(FOnDrawPage) or not (Sender is TSheetPages) then Exit;
  if FPreviewing = 0 then
  begin
    // on paper: the job aborts
    FOnDrawPage(Self, APage.Canvas, TSheetPages(Sender).Sheet, ANumber, Sender.PageCount);
    Exit;
  end;
  { In the preview the page is laid out again by every zoom, resize and page turn: report
    the first failure once, show the page without the handler's drawing. }
  try
    FOnDrawPage(Self, APage.Canvas, TSheetPages(Sender).Sheet, ANumber, Sender.PageCount);
  except
    on E: Exception do
      if not FDrawFailed then
      begin
        FDrawFailed := True;
        DrawPageFailed(E);
      end;
  end;
end;

procedure TTyCustomRichEditPrinter.ShowDrawError(AData: PtrInt);
begin
  TyMessageDlg(FDrawError, mtError, [mbOK]);
end;

procedure TTyCustomRichEditPrinter.PagesProgress(Sender: TObject; AStage: TTyRichPrintStage;
  ADone, ATotal: Integer; var ACancel: Boolean);
begin
  Inc(FInProgress);
  try
    ACancel := not Progress(AStage, ADone, ATotal);
  finally
    Dec(FInProgress);
  end;
end;

procedure TTyCustomRichEditPrinter.EndProgress;
var
  i, j: Integer;
begin
  // inside a progress call's message pump: the outermost end closes it
  if FInProgress > 0 then Exit;
  FProgressTick := 0;
  if FDisabledForms <> nil then
  begin
    // the windows disabled here that still are a form's
    for i := 0 to FDisabledForms.Count - 1 do
      for j := 0 to Screen.CustomFormCount - 1 do
        if Screen.CustomForms[j].HandleAllocated and
          (Screen.CustomForms[j].Handle = HWND(FDisabledForms[i])) then
          EnableWindow(HWND(FDisabledForms[i]), True);
    FreeAndNil(FDisabledForms);
  end;
  if FProgress = nil then Exit;
  FProgress.Close;
  FreeAndNil(FProgress);
end;

function TTyCustomRichEditPrinter.PrintFrom(const ASheet: TTyRichPrintSheet;
  APages: TTyRichPrintPages; ACurrent: Integer): Boolean;
begin
  CheckIdle;
  try
    Result := PrintPages(ASheet, APages, ACurrent);
  except
    on ETyRichPrintCancelled do Result := False;
  end;
  EndProgress;
end;

function TTyCustomRichEditPrinter.PrintPages(const ASheet: TTyRichPrintSheet;
  APages: TTyRichPrintPages; ACurrent: Integer): Boolean;
var
  target: TTyRichPrintSheet;
  pages: TTyRichPrintPages;
  first, last: Integer;
begin
  Result := False;
  if not ASheet.CanPrint then raise EPrinter.Create(rsPrnNoPrinter);
  if FEdit.SelLength > 0 then FPrintDialog.Options := FPrintDialog.Options + [poSelection]
  else FPrintDialog.Options := FPrintDialog.Options - [poSelection];
  FPrintDialog.MinPage := 1;
  FPrintDialog.MaxPage := APages.PageCount;
  FPrintDialog.FromPage := 1;
  FPrintDialog.ToPage := APages.PageCount;
  FPrintDialog.PrintRange := prAllPages;
  if not ExecutePrintDialog then Exit;
  { Properties in the print dialog can change paper or orientation. Reflow on
    that device, and check the chosen range again BEFORE opening a print job. }
  target := Sheet;
  if not target.CanPrint then raise EPrinter.Create(rsPrnNoPrinter);
  pages := APages;
  if (FPrintDialog.PrintRange = prSelection) or (target.PPI <> ASheet.PPI) or
    (target.Content.Width <> ASheet.Content.Width) or
    (target.Content.Height <> ASheet.Content.Height) then
    pages := NewPages(target, FPrintDialog.PrintRange = prSelection);
  try
    case FPrintDialog.PrintRange of
      prCurrentPage:
        begin
          { The caret's page, or the shown page's start found again on the pages as they
            are now (the dialog may have changed the paper). }
          if ACurrent = 0 then first := pages.CaretPage
          else if pages <> APages then first := pages.PageOfPos(APages.PagePos(ACurrent))
          else first := ACurrent;
          last := first;
        end;
      prPageNums:
        begin
          first := FPrintDialog.FromPage;
          last := FPrintDialog.ToPage;
        end;
    else
      first := 1;
      last := pages.PageCount;
    end;
    pages.Collate := FPrintDialog.Collate;
    pages.Print(FTitle, first, last, target.PaperRect);
    Result := True;
  finally
    if pages <> APages then pages.Free;
  end;
end;

procedure TTyCustomRichEditPrinter.RenderPages(AFirst, ALast: Integer; APage: TTyRichPageEvent);
var
  pages: TTyRichPrintPages;
begin
  CheckIdle;
  pages := NewPages(Sheet, False);
  try
    pages.Render(AFirst, ALast, APage);
  finally
    pages.Free;
    EndProgress;
  end;
end;

function TTyCustomRichEditPrinter.Progress(AStage: TTyRichPrintStage; ADone, ATotal: Integer): Boolean;
begin
  if FProgressTick = 0 then FProgressTick := GetTickCount64;
  if FProgress = nil then
  begin
    // short work shows no window
    if GetTickCount64 - FProgressTick < FProgressDelay then Exit(True);
    FProgress := TTyProgressDialog.Create(Self);
    if FTitle <> '' then FProgress.Caption := FTitle else FProgress.Caption := rsPrnPrintTitle;
    FProgress.Cancelable := True;
    // as a modal window: only the progress window takes input while it shows
    DisableOtherForms(FProgress.BuildForm);
    ShowProgressWindow(FProgress);
  end;
  if AStage = rpsPrinting then
  begin
    FProgress.Max := Max(1, ATotal);
    FProgress.SetProgress(ADone, Format(rsPrnPrintingPage, [ADone, ATotal]));
  end
  else
  begin
    FProgress.Max := 100;
    FProgress.SetProgress(0, Format(rsPrnCountingPages, [ADone]));
  end;
  Result := not FProgress.Cancelled;
end;

destructor TTyCustomRichEditPrinter.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  FInProgress := 0;
  EndProgress;
  inherited Destroy;
end;

function TTyCustomRichEditPrinter.Busy: Boolean;
begin
  Result := FInProgress > 0;
end;

procedure TTyCustomRichEditPrinter.CheckIdle;
begin
  if FInProgress > 0 then raise EPrinter.Create(rsPrnBusy);
end;

procedure TTyCustomRichEditPrinter.DisableOtherForms(AExcept: TCustomForm);
var
  i: Integer;
  f: TCustomForm;
begin
  { By window, as LCL's modal forms do (Screen.DisableForms' rule, WindowShowing for which
    windows show): a window already disabled - by
    a modal form such as the preview, or by the application - is left alone, and only the
    windows disabled here are enabled again. }
  if FDisabledForms <> nil then Exit;
  FDisabledForms := TList.Create;
  for i := 0 to Screen.CustomFormCount - 1 do
  begin
    f := Screen.CustomForms[i];
    if (f <> AExcept) and f.HandleAllocated and IsWindowEnabled(f.Handle) and
      WindowShowing(f) then
    begin
      EnableWindow(f.Handle, False);
      FDisabledForms.Add(Pointer(f.Handle));
    end;
  end;
end;

function TTyCustomRichEditPrinter.WindowShowing(AForm: TCustomForm): Boolean;
begin
  Result := IsWindowVisible(AForm.Handle);
end;

procedure TTyCustomRichEditPrinter.ShowProgressWindow(ADialog: TTyProgressDialog);
begin
  ADialog.Show;
end;

procedure TTyCustomRichEditPrinter.DrawPageFailed(E: Exception);
begin
  // after the paint, not from inside it
  FDrawError := E.Message;
  Application.QueueAsyncCall(@ShowDrawError, 0);
end;

function TTyCustomRichEditPrinter.CreatePreviewForm: TTyRichPreviewForm;
begin
  Result := TTyRichPreviewForm.CreateFor(Self);
end;

function TTyCustomRichEditPrinter.ExecutePageDialog: Boolean;
begin
  Result := FPageDialog.Execute;
end;

function TTyCustomRichEditPrinter.ExecutePrintDialog: Boolean;
begin
  Result := FPrintDialog.Execute;
end;

function TTyCustomRichEditPrinter.Print: Boolean;
var
  settings: TTyRichPrintSheet;
  pages: TTyRichPrintPages;
begin
  CheckIdle;
  settings := Sheet;
  { No printer: say so before any page is laid out. }
  if not settings.CanPrint then raise EPrinter.Create(rsPrnNoPrinter);
  pages := NewPages(settings, False);
  try
    Result := PrintFrom(settings, pages, 0);
  finally
    pages.Free;
    EndProgress;
  end;
end;

procedure TTyRichPreviewPaper.ReceivePage(ANumber: Integer; APage: TBGRABitmap);
var
  r: TRect;
begin
  r := PageRect;
  APage.ResampleFilter := rfLinear;
  FImage := APage.Resample(Max(1, r.Width), Max(1, r.Height), rmFineResample) as TBGRABitmap;
end;

procedure TTyRichPreviewPaper.Display(APages: TTyRichPrintPages; ANumber: Integer);
begin
  FreeAndNil(FImage);
  APages.Render(ANumber, ANumber, @ReceivePage);
  Invalidate;
end;

procedure TTyRichPreviewPaper.Paint;
begin
  inherited Paint;
  if FImage <> nil then FImage.Draw(Canvas, PageRect, True);
end;

destructor TTyRichPreviewPaper.Destroy;
begin
  FImage.Free;
  inherited Destroy;
end;

constructor TTyRichPreviewForm.CreateFor(AJob: TTyCustomRichEditPrinter);
  function ToolButton(AKind: TTyGlyphKind; const AHint: string;
    const ACaption: string = ''): TTyGlyphButton;
  begin
    Result := TTyGlyphButton.Create(Self);
    Result.Parent := Self;
    Result.StyleClass := 'ghost';
    Result.GlyphKind := AKind;
    Result.Caption := ACaption;
    Result.ShowCaption := ACaption <> '';
    Result.Hint := AHint;
    Result.ShowHint := True;
    Result.OnClick := @Command;
  end;

  function TextButton(const ACaption: string): TTyButton;
  begin
    Result := TTyButton.Create(Self);
    Result.Parent := Self;
    Result.StyleClass := 'ghost';
    Result.Caption := ACaption;
    Result.OnClick := @Command;
  end;

begin
  inherited CreateNew(Application, 0);
  FJob := AJob;
  FJob.FDrawFailed := False;
  Caption := rsPrnPreviewTitle;
  if AJob.Title <> '' then Caption := Caption + '  —  ' + AJob.Title;
  Resizable := True;
  BorderIcons := [biSystemMenu, biMaximize];
  Constraints.MinWidth := Px(640);
  Constraints.MinHeight := Px(360);
  ClientWidth := Min(Px(1000), Screen.WorkAreaWidth - Px(40));
  ClientHeight := Min(Px(800), Screen.WorkAreaHeight - Px(48));

  FPrev := ToolButton(tgChevronLeft, rsPrnPreviousPage);
  FNumber := TTySpinEdit.Create(Self);
  FNumber.Parent := Self;
  FNumber.MinValue := 1;
  FNumber.Hint := rsPrnPageNumber;
  FNumber.ShowHint := True;
  FNumber.OnChange := @PageChanged;
  FTotal := TTyLabel.Create(Self);
  FTotal.Parent := Self;
  FNext := ToolButton(tgChevronRight, rsPrnNextPage);

  FMinus := ToolButton(tgNone, rsRichActZoomOutHint, '−');
  FZoom := TextButton('100%');
  FZoom.Hint := rsRichActZoomResetHint;
  FZoom.ShowHint := True;
  FPlus := ToolButton(tgNone, rsRichActZoomInHint, '+');
  FFitPage := TextButton(rsPrnFitPage);
  FFitWidth := TextButton(rsPrnFitWidth);

  FBox := TTyScrollBox.Create(Self);
  FBox.Parent := Self;
  FBox.OnMouseWheel := @Wheel;
  FBox.VertScrollBar.Increment := Px(48);
  FBox.StyleOverride := 'background: var(--surface-sunk); border-radius: 0;';
  FPaper := TTyRichPreviewPaper.Create(Self);
  FPaper.Parent := FBox;
  FPaper.DrawsContent := False;

  FInfo := TTyLabel.Create(Self);
  FInfo.Parent := ButtonBar;
  FInfo.AutoSize := False;
  FInfo.ShowAccelChar := False;
  FInfo.ShowHint := True;
  FInfo.EllipsisPosition := tepEndEllipsis;
  FPrint := AddButton(rsPrnPrintAction, mrNone);
  AddButton(rsMsgBtnClose, mrCancel, False, True);
  FSetup := AddButton(rsPrnPageAction, mrNone);
  FPrinter := AddButton(rsPrnPrinterAction, mrNone);
  FPrint.StyleClass := 'primary';
  FPrinter.OnClick := @Command;
  FSetup.OnClick := @Command;
  FPrint.OnClick := @Command;
  ActiveControl := FFitPage;
  ApplyOwnerController;
  RefreshPages;
end;

destructor TTyRichPreviewForm.Destroy;
begin
  FreeAndNil(FPages);
  inherited Destroy;
end;

procedure TTyRichPreviewForm.RefreshPages;
var
  settings: TTyRichPrintSheet;
  pages: TTyRichPrintPages;
  count: Integer;
  m: TTyPageMargins;
  desc, orient: string;
begin
  if FJob.Busy then Exit;
  settings := FJob.Sheet;
  pages := FJob.NewPages(settings, False);
  try
    try
      count := pages.PageCount;
      if FCurrent = 0 then FCurrent := pages.CaretPage;
    except
      pages.Free;
      raise;
    end;
  finally
    FJob.EndProgress;
  end;
  FPages.Free;
  FPages := pages;
  FSheet := settings;
  FCurrent := EnsureRange(FCurrent, 1, count);
  FUpdating := True;
  try
    FNumber.MaxValue := count;
    FNumber.Value := FCurrent;
    FTotal.Caption := '/ ' + IntToStr(count);
    FPrev.Enabled := FCurrent > 1;
    FNext.Enabled := FCurrent < count;
    FPrint.Enabled := settings.CanPrint;
    FPrinter.Enabled := settings.CanPrint;
    FSetup.Enabled := settings.CanPrint;
    if settings.Width > settings.Height then orient := rsPrnLandscape else orient := rsPrnPortrait;
    desc := Format(rsPrnPageSizeFmt, [IntToStr(Round(settings.Width * 25.4 / settings.PPI)),
      IntToStr(Round(settings.Height * 25.4 / settings.PPI)), rsPrnUnitMm]);
    if settings.PaperName <> '' then desc := settings.PaperName + '   ' + desc;
    desc := desc + '   ·   ' + orient;
    if settings.CanPrint then desc := desc + '   ·   ' + settings.PrinterName
    else desc := desc + '   ·   ' + rsPrnNoDevicePreview;
    FInfo.Caption := desc;
    FInfo.Hint := desc;
    m[tpsLeft] := settings.Content.Left;
    m[tpsTop] := settings.Content.Top;
    m[tpsRight] := settings.Width - settings.Content.Right;
    m[tpsBottom] := settings.Height - settings.Content.Bottom;
    FPaper.SetPage(settings.Width, settings.Height, m);
    FPaperDirty := True;
  finally
    FUpdating := False;
  end;
  LayoutContent;
end;

procedure TTyRichPreviewForm.LayoutContent;
var
  r: TRect;
  x, y, h, gap, right: Integer;

  procedure Place(AControl: TControl; AWidth: Integer);
  begin
    AControl.SetBounds(x, y, AWidth, h);
    Inc(x, AWidth + gap);
  end;

  procedure PlaceRight(AControl: TControl; AWidth: Integer);
  begin
    Dec(right, AWidth);
    AControl.SetBounds(right, y, AWidth, h);
    Dec(right, gap);
  end;

begin
  if FUpdating or (FPages = nil) or (csDestroying in ComponentState) then Exit;
  FUpdating := True;
  try
    FPrinter.Constraints.MinWidth := WidthToShow(FPrinter, 104);
    FSetup.Constraints.MinWidth := WidthToShow(FSetup, 96);
    LayoutButtonBar;
    FInfo.SetBounds(Px(16), 0, Max(1, FPrinter.Left - Px(28)), ButtonBar.ClientHeight);
    r := ContentRect;
    x := Px(12);
    y := r.Top + Px(8);
    gap := Px(4);
    h := Max(Px(32), FFitPage.ComfortableHeight);
    Place(FPrev, h);
    Place(FNumber, WidthForDigits(FNumber, Max(3, Length(IntToStr(FPages.PageCount))), 76));
    Inc(x, Px(4));
    Place(FTotal, WidthToShow(FTotal, 32));
    Place(FNext, h);
    right := r.Right - Px(12);
    PlaceRight(FFitWidth, WidthToShow(FFitWidth, 84));
    PlaceRight(FFitPage, WidthToShow(FFitPage, 68));
    Dec(right, Px(12));
    PlaceRight(FPlus, h);
    PlaceRight(FZoom, Px(68));
    PlaceRight(FMinus, h);
    if right < x then
    begin
      FMinus.Top := y + h + gap;
      FPlus.Top := FMinus.Top;
      FZoom.Top := FMinus.Top;
      FFitPage.Top := FMinus.Top;
      FFitWidth.Top := FMinus.Top;
      Inc(y, h + gap);
    end;
    Inc(y, h + Px(8));
    FBox.SetBounds(Px(2), y, r.Width - Px(4), Max(1, r.Bottom - y));
    SizePaper;
  finally
    FUpdating := False;
  end;
end;

procedure TTyRichPreviewForm.SizePaper;
var
  w, h, pad, vw, vh, x, y: Integer;
  scale, base, limit: Double;
begin
  pad := Px(20);
  { ClientWidth changes again when the scrollbar appears. Reserve its gutter
    once, using the outer size, so the first scroll cannot change the zoom. }
  vw := Max(1, FBox.Width - 2 * pad);
  vh := Max(1, FBox.Height - 2 * pad);
  base := Px(96) / FSheet.PPI;
  case FMode of
    rpzPage: scale := Min(vw / FSheet.Width, vh / FSheet.Height);
    rpzWidth: scale := Max(1, vw - Px(18)) / FSheet.Width;
    rpzPercent: scale := base * FPercent / 100;
  end;
  { Bound the display bitmap too, especially with a plotter or a high-DPI screen. }
  limit := Sqrt((16.0 * 1024 * 1024) / FSheet.Width / FSheet.Height);
  scale := Min(scale, limit);
  FPercent := Max(1, Round(scale * 100 / base));
  FZoom.Caption := IntToStr(FPercent) + '%';
  FMinus.Enabled := FPercent > 10;
  FPlus.Enabled := (FPercent < 300) and (scale < limit);
  FFitPage.Down := FMode = rpzPage;
  FFitWidth.Down := FMode = rpzWidth;
  w := Round(FSheet.Width * scale) + Px(16);
  h := Round(FSheet.Height * scale) + Px(16);
  x := Max(0, (FBox.Width - w) div 2);
  y := Max(0, (FBox.Height - h) div 2);
  { A single zoom or resize can trigger many align passes as the bars and
    buttons settle. Reuse the image and preserve scrolling at the same size. }
  if (FPaper.Width <> w) or (FPaper.Height <> h) then FPaperDirty := True;
  if FPaperDirty then FBox.ScrollTo(0, 0);
  FPaper.SetBounds(x - FBox.ScrollX, y - FBox.ScrollY, w, h);
  // not while the pages are counted or printed: the page comes with the next layout
  if FPaperDirty and not FJob.Busy then
  begin
    FBox.UpdateScrollRange;
    ShowPage;
    FPaperDirty := False;
  end;
end;

function TTyRichPreviewForm.GetPageCount: Integer;
begin
  if FPages = nil then Result := 0 else Result := FPages.PageCount;
end;

function TTyRichPreviewForm.GetPageImage: TBGRABitmap;
begin
  Result := FPaper.FImage;
end;

procedure TTyRichPreviewForm.SetZoomMode(AMode: TTyRichPreviewZoom);
begin
  if FJob.Busy then Exit;
  if AMode = rpzPercent then
  begin
    ChangeZoom(0);
    Exit;
  end;
  FMode := AMode;
  LayoutContent;
end;

procedure TTyRichPreviewForm.ShowPage;
begin
  Inc(FJob.FPreviewing);
  try
    FPaper.Display(FPages, FCurrent);
  finally
    Dec(FJob.FPreviewing);
  end;
end;

procedure TTyRichPreviewForm.PageChanged(Sender: TObject);
begin
  if not FUpdating and not FJob.Busy then GoToPage(FNumber.Value);
end;

procedure TTyRichPreviewForm.Wheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint; var Handled: Boolean);
begin
  if (WheelDelta = 0) or (FPages = nil) or FJob.Busy then Exit;
  if ssCtrl in Shift then ChangeZoom(10 * Sign(WheelDelta))
  else if (FMode = rpzPage) and (Shift = []) then GoToPage(FCurrent - Sign(WheelDelta))
  else Exit;  // normal scrolling in the enlarged page
  Handled := True;
end;

procedure TTyRichPreviewForm.GoToPage(ANumber: Integer);
begin
  if FJob.Busy then Exit;
  ANumber := EnsureRange(ANumber, 1, FPages.PageCount);
  if ANumber = FCurrent then Exit;
  FCurrent := ANumber;
  if FNumber.Value <> ANumber then FNumber.Value := ANumber;
  FPrev.Enabled := FCurrent > 1;
  FNext.Enabled := FCurrent < FPages.PageCount;
  FBox.ScrollTo(FBox.ScrollX, 0);
  ShowPage;
end;

procedure TTyRichPreviewForm.ChangeZoom(ADelta: Integer);
begin
  if FJob.Busy then Exit;
  FMode := rpzPercent;
  if ADelta = 0 then FPercent := 100
  else FPercent := EnsureRange(FPercent + ADelta, 10, 300);
  LayoutContent;
end;

procedure TTyRichPreviewForm.Command(Sender: TObject);
begin
  // a click let through while the pages are counted or printed
  if FJob.Busy then Exit;
  try
    if Sender = FPrev then GoToPage(FCurrent - 1)
    else if Sender = FNext then GoToPage(FCurrent + 1)
    else if Sender = FMinus then ChangeZoom(-10)
    else if Sender = FPlus then ChangeZoom(10)
    else if Sender = FZoom then ChangeZoom(0)
    else if (Sender = FFitPage) or (Sender = FFitWidth) then
    begin
      if Sender = FFitPage then SetZoomMode(rpzPage) else SetZoomMode(rpzWidth);
    end
    else if Sender = FSetup then
    begin
      if FJob.PageSetup then RefreshPages;
    end
    else if Sender = FPrinter then
    begin
      if FJob.PrinterSetup then RefreshPages;
    end
    else if (Sender = FPrint) and FPrint.Enabled then
    begin
      if FJob.PrintFrom(FSheet, FPages, FCurrent) then ModalResult := mrOK;
    end;
  except
    on EAbort do FJob.EndProgress;   // cancelled: the pages before stay
    on E: Exception do
    begin
      FJob.EndProgress;
      TyMessageDlg(E.Message, mtError, [mbOK]);
    end;
  end;
  FJob.EndProgress;
end;

procedure TTyRichPreviewForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if FJob.Busy then
  begin
    Key := 0;
    Exit;
  end;
  if Shift = [ssCtrl] then
    case Key of
      VK_P: Command(FPrint);
      VK_ADD, VK_OEM_PLUS: ChangeZoom(10);
      VK_SUBTRACT, VK_OEM_MINUS: ChangeZoom(-10);
      VK_0: ChangeZoom(0);
    else
      inherited KeyDown(Key, Shift);
      Exit;
    end
  else if (Shift = []) and ((ActiveControl <> FNumber) or (Key in [VK_PRIOR, VK_NEXT])) then
    case Key of
      VK_PRIOR, VK_LEFT: GoToPage(FCurrent - 1);
      VK_NEXT, VK_RIGHT: GoToPage(FCurrent + 1);
      VK_HOME: GoToPage(1);
      VK_END: GoToPage(FPages.PageCount);
      VK_UP: FBox.ScrollByDelta(0, -Px(48));
      VK_DOWN: FBox.ScrollByDelta(0, Px(48));
    else
      inherited KeyDown(Key, Shift);
      Exit;
    end
  else
  begin
    inherited KeyDown(Key, Shift);
    Exit;
  end;
  Key := 0;
end;

function TTyCustomRichEditPrinter.Preview: Boolean;
var
  form: TTyRichPreviewForm;
begin
  CheckIdle;
  try
    try
      form := CreatePreviewForm;
    except
      on ETyRichPrintCancelled do Exit(False);
    end;
  finally
    EndProgress;
  end;
  try
    Result := form.ShowModal = mrOK;
  finally
    form.Free;
  end;
end;

end.
