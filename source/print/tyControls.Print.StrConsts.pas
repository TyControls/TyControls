unit tyControls.Print.StrConsts;

{$mode objfpc}{$H+}

interface

{ The runtime package keeps printing strings in a separate unit. Load
  languages/tycontrols.print.strconsts.<lang>.po alongside the main catalogue.
  The .po suffix preserves the dotted base name in LCLTranslator.

    TranslateUnitResourceStringsEx('', LangDir, 'tycontrols.print.strconsts.po', 'tyControls.Print.StrConsts');

  The OK, Cancel and Help buttons are the main package's (rsMsgBtnOK and its neighbours). }
resourcestring
  // --- Window titles (a dialog's Title replaces them) ---
  rsPrnPrintTitle        = 'Print';
  rsPrnPrinterSetupTitle = 'Printer Setup';
  rsPrnPageSetupTitle    = 'Page Setup';
  // --- Section headings ---
  rsPrnPrinterSection     = 'Printer';
  rsPrnPageRangeSection   = 'Page range';
  rsPrnCopiesSection      = 'Copies';
  rsPrnPaperSection       = 'Paper';
  rsPrnOrientationSection = 'Orientation';
  rsPrnMarginsMmSection   = 'Margins (millimeters)';
  rsPrnMarginsInSection   = 'Margins (inches)';
  rsPrnPreviewSection     = 'Preview';
  // --- RichEdit print preview ---
  rsPrnInvalidRange = 'Page range is outside this document (1 to %d).';
  rsPrnPreviewTitle = 'Print Preview';
  rsPrnFitPage = 'Fit page';
  rsPrnFitWidth = 'Fit width';
  rsPrnNextPage = 'Next page';
  rsPrnPreviousPage = 'Previous page';
  rsPrnPageNumber = 'Page number';
  rsPrnPrintAction = 'Print...';
  rsPrnPrinterAction = 'Printer Setup...';
  rsPrnPageAction = 'Page Setup...';
  rsPrnNoDevicePreview = 'Preview only';
  rsPrnInvalidMargins = 'The margins leave no room for text. Check Page Setup.';
  rsPrnCancelled = 'Printing was cancelled.';
  rsPrnNoRichEdit = 'No rich edit is assigned to print.';
  { A paragraph too long to print: its number (from 1), its length, the longest that prints. }
  rsPrnParagraphTooLong = 'Paragraph %d has %d characters. Printing takes paragraphs of up to %d characters.';
  { The progress dialog while the pages are counted: the pages found so far. }
  rsPrnCountingPages = 'Counting pages... %d';
  { The progress dialog while printing: the page sent and the pages to send. }
  rsPrnPrintingPage = 'Printing page %d of %d';
  // --- Printer rows ---
  rsPrnName      = 'Name:';
  rsPrnStatus    = 'Status:';
  rsPrnType      = 'Type:';
  rsPrnNoPrinter = 'No printer is installed.';
  rsPrnBusy = 'A print job is already in progress.';
  rsPrnInvalidPage = 'Invalid page size, resolution or destination.';
  { A printer the system lists but that cannot be opened: its name, then the system's reason. }
  rsPrnCannotUse = 'The printer "%s" cannot be used. %s';
  rsPrnStateReady    = 'Ready';
  rsPrnStatePrinting = 'Printing';
  rsPrnStateStopped  = 'Stopped';
  rsPrnStateUnknown  = 'Unknown';
  rsPrnStateRejecting = 'Not accepting jobs';
  rsPrnTypeLocal   = 'Local printer';
  rsPrnTypeNetwork = 'Network printer';
  rsPrnProperties  = 'Properties...';
  // --- Print to file ---
  rsPrnPrintToFile = 'Print to file';
  rsPrnFileName    = 'File name:';
  rsPrnFileTitle   = 'Print to File';
  // --- Page range ---
  rsPrnRangeAll       = 'All';
  rsPrnRangeCurrent   = 'Current page';
  rsPrnRangeSelection = 'Selection';
  rsPrnRangePages     = 'Pages';
  rsPrnRangeFrom      = 'from:';
  rsPrnRangeTo        = 'to:';
  // --- Copies ---
  rsPrnNumCopies = 'Number of copies:';
  rsPrnCollate   = 'Collate';
  // --- Paper and orientation ---
  rsPrnPaperSize   = 'Size:';
  rsPrnPaperSource = 'Source:';
  rsPrnPortrait    = 'Portrait';
  rsPrnLandscape   = 'Landscape';
  // --- Margins ---
  rsPrnMarginLeft   = 'Left:';
  rsPrnMarginRight  = 'Right:';
  rsPrnMarginTop    = 'Top:';
  rsPrnMarginBottom = 'Bottom:';
  { The size under the page preview: width, height and the unit, e.g. "210 x 297 mm". }
  rsPrnPageSizeFmt = '%s x %s %s';
  rsPrnUnitMm      = 'mm';
  rsPrnUnitIn      = 'in';
  // --- Buttons ---
  rsPrnPrintButton   = 'Print';
  rsPrnPrinterButton = 'Printer...';

implementation

end.
