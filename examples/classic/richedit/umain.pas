unit umain;

{ TyWordpad, the TTyRichEdit example (a self-drawn TTyForm with its title bar and menu bar):
  - two tool bars and the menus are made of tyControls.RichEdit.Actions - the clipboard, undo
    and redo, find and replace, a picture and a table, zoom; the font, its size and its
    colours, the character styles, clearing them; alignment, lists, indent, line spacing; the
    table's rows and columns - each action's Enabled and Checked are the rich edit's own
    answers, its run one undo step through the rich edit's door for the user;
  - the font box and the size box show the selection's font and size (empty when it has
    several) and apply what is chosen or typed; they are refreshed when the application is
    idle after the rich edit changed (the record the actions read), never per key;
  - text colour, highlight and shading are TTyColorToolButtons bound to the colour actions: the
    button applies the colour it shows (a bar under its glyph), the arrow drops a colour card -
    automatic (text) or no colour (highlight, shading), the theme colours with their lighter and
    darker rows, the standard colours, the recent ones, More Colors... which opens the package's
    colour dialog; a colour picked is the button's colour from then on. All set in umain.lfm;
    the button gives the action its colour before the action runs;
  - a TTyRichEditRuler above the text shows the paragraph's indents and tab stops, and
    dragging them formats the paragraphs;
  - the Table menu, grouped as Word groups it: Insert (a table, rows, columns), Delete (the
    table, columns, rows, the cells' contents), Select (the table, a column, a row, a cell),
    Merge Cells and Split Cells... (usplitform asks the columns and rows: 2 x 1, or what a
    merged cell covers, to split it back),
    AutoFit (a column to its contents, the table to the window, rows and columns evenly), the
    cells' vertical alignment, the table's alignment, the ten border presets, the shading and
    Table Properties (utableform: a form of the example's own that the action asks through its
    OnBeforeExecute); the first toolbar has line style and line colour selectors and keeps the preset
    used last, and has a shading split button, like the highlight's;
  - the editor's context menu: cut, copy, paste, select all, and in a table the table's
    commands (select, insert, delete, cell alignment, autofit, table properties) - each enabled
    as the tool bar's are, by the control's own answers;
  - the status bar shows what the rich edit refused (OnEditRefused: never a dialog), what was
    not found, what is selected in a table ("2 × 3 cells", "Row 4"), the line and column of the
    caret, the zoom, and a large file's load;
  - File opens and saves RTF, plain text, Markdown (umarkdown) and HTML (uhtmlformat).
    The Samples menu loads files from samples/ as streams so Save asks for a new name.
    It also offers a table built from code (utablesample, the documentation's example);
  - a click on a link (Word's table of contents has many) shows its address in the status bar;
    a place in the document (#name) is gone to by the rich edit itself, a web or mail address
    opens in the system's handler, any other target is only shown;
  - Insert > Link and Edit > Edit Link ask in a small form (ulinkform: the address, the text,
    or one of the document's bookmarks); Insert > Bookmark lists, adds, deletes, renames and
    goes to the bookmarks (ubookmarkform); a double click on a picture shows it at its own
    size (uviewerform);
  - Format > Line Spacing takes any multiple (1.08, 3), Paragraph Spacing the space before
    and after (0, 6, 12 pt);
  - Samples > A Page Built from Code opens upageform: a page made entirely with the builder
    (upagesample), shown as a help page and as a home page;
  - Settings covers recovery, history and editing. The example clipboard and
    spelling callbacks are opt-in under Samples. Format changes protection, visibility and baseline position.
    File > Page Setup, Printer Setup, Print Preview and Print share one TTyRichEditPrinter.
  - With --demo, open the editable sample (ufeaturesample) on startup. With --defaults, start
    from the default settings: no saved settings, recent files or recovery copy are read, and
    nothing is written (the gallery pictures are taken this way).
  - A logoff or shutdown closes no form: Application.OnQueryEndSession saves the preferences
    and keeps a recovery copy of unsaved changes (uwordpadsession's EndSession). The LCL
    reports a session end on Windows, Qt and Cocoa, not on GTK2 / GTK3.
  - View: zoom, wrap mode, read only, plain text, the ruler, the skins and their dark mode.
  - Help > About opens the TTyAboutDialog set up in the form file. On macOS the item moves to
    the application menu and Help, left empty, does not show (uwordpadmenu).
  The window, the menus, the tool bars and the actions are in umain.lfm; the code here is the
  application's part: files, the boxes, the status bar, the skin menu. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, LCLIntf, LCLType, Forms, Controls, Graphics, Dialogs, Menus,
  ActnList, ExtCtrls, uwordpadsession, uwordpadmenu, tyControls.Controller, tyControls.Types, tyControls.Form, tyControls.BuiltinThemes, tyControls.Menu,
  tyControls.ToolBar, tyControls.GlyphButtons, tyControls.IconFont, tyControls.Icons.Lucide,
  tyControls.ComboBox, tyControls.FontComboBox, tyControls.FontSizeComboBox,
  tyControls.ColorToolButton,
  tyControls.StatusBar, tyControls.Dialogs, tyControls.Dialogs.About,
  tyControls.Print.RichEdit.Preview,
  tyControls.Dialogs.FileDialog, tyControls.RichEdit.Model, tyControls.RichEdit.Attrs,
  tyControls.RichEdit.Layout, tyControls.ImageCollection,
  tyControls.RichEdit, tyControls.RichEdit.Ruler, tyControls.RichEdit.Actions,
  ulinkform, ubookmarkform, uviewerform, upageform, utableform, utablesample, usplitform;

type
  TMainForm = class(TTyForm)
    Bar: TTyTitleBar;
    MainMenuBar: TTyMenuBar;
    ToolsStd: TTyToolBar;
    BtnNew: TTySpeedButton;
    BtnOpen: TTySpeedButton;
    BtnSave: TTySpeedButton;
    BtnPrint: TTySpeedButton;
    SepChars: TTyToolSeparator;
    BtnProtect: TTySpeedButton;
    BtnHideText: TTySpeedButton;
    LineStyleBox: TTyComboBox;
    BtnBorderColor: TTyColorToolButton;
    Sep1: TTyToolSeparator;
    BtnCut: TTySpeedButton;
    BtnCopy: TTySpeedButton;
    BtnPaste: TTySpeedButton;
    Sep2: TTyToolSeparator;
    BtnUndo: TTySpeedButton;
    BtnRedo: TTySpeedButton;
    Sep3: TTyToolSeparator;
    BtnFind: TTySpeedButton;
    BtnReplace: TTySpeedButton;
    Sep4: TTyToolSeparator;
    BtnInsertPicture: TTySpeedButton;
    BtnInsertTable: TTySpeedButton;
    Sep5: TTyToolSeparator;
    BtnZoomOut: TTySpeedButton;
    BtnZoomIn: TTySpeedButton;
    ToolsFmt: TTyToolBar;
    FontBox: TTyFontComboBox;
    SizeBox: TTyFontSizeComboBox;
    Sep6: TTyToolSeparator;
    BtnBold: TTySpeedButton;
    BtnItalic: TTySpeedButton;
    BtnUnderline: TTySpeedButton;
    BtnStrikeOut: TTySpeedButton;
    BtnSuperscript: TTySpeedButton;
    BtnSubscript: TTySpeedButton;
    Sep7: TTyToolSeparator;
    BtnTextColor: TTyColorToolButton;
    BtnHighlight: TTyColorToolButton;
    Sep8: TTyToolSeparator;
    BtnAlignLeft: TTySpeedButton;
    BtnAlignCenter: TTySpeedButton;
    BtnAlignRight: TTySpeedButton;
    BtnJustify: TTySpeedButton;
    Sep9: TTyToolSeparator;
    BtnBullets: TTySpeedButton;
    BtnNumbering: TTySpeedButton;
    BtnIndentDecrease: TTySpeedButton;
    BtnIndentIncrease: TTySpeedButton;
    Sep10: TTyToolSeparator;
    Sep11: TTyToolSeparator;
    BtnSpacing: TTyToolButton;
    BtnClearFormat: TTySpeedButton;
    Ruler: TTyRichEditRuler;
    Status: TTyStatusBar;
    Editor: TTyRichEdit;
    LucideFont: TTyLucideIconFont;
    DlgOpen: TTyOpenDialog;
    DlgSave: TTySaveDialog;
    AboutDlg: TTyAboutDialog;
    ActPrinterSetup: TAction;
    ActPageSetup: TAction;
    ActPrintPreview: TAction;
    ActPrint: TAction;
    ActFeatures: TAction;
    ActProtect: TAction;
    ActHideText: TAction;
    ActSpell: TAction;
    Actions: TActionList;
    ActNew: TAction;
    ActOpen: TAction;
    ActSave: TAction;
    ActSaveAs: TAction;
    ActExit: TAction;
    ActTextAuto: TAction;
    ActTextChoose: TAction;
    ActHighlightNone: TAction;
    ActHighlightChoose: TAction;
    ActReadOnly: TAction;
    ActPlainText: TAction;
    ActShowRuler: TAction;
    ActCut: TTyRichEditCut;
    ActCopy: TTyRichEditCopy;
    ActPaste: TTyRichEditPaste;
    ActSelectAll: TTyRichEditSelectAll;
    ActDelete: TTyRichEditDelete;
    ActUndo: TTyRichEditUndo;
    ActRedo: TTyRichEditRedo;
    ActFind: TTyRichEditFind;
    ActReplace: TTyRichEditReplace;
    ActInsertPicture: TTyRichEditInsertPicture;
    ActInsertTable: TTyRichEditInsertTable;
    ActZoomIn: TTyRichEditZoomIn;
    ActZoomOut: TTyRichEditZoomOut;
    ActZoomReset: TTyRichEditZoomReset;
    ActBold: TTyRichEditBold;
    ActItalic: TTyRichEditItalic;
    ActUnderline: TTyRichEditUnderline;
    ActStrikeOut: TTyRichEditStrikeOut;
    ActSuperscript: TTyRichEditSuperscript;
    ActSubscript: TTyRichEditSubscript;
    ActTextColor: TTyRichEditTextColor;
    ActHighlight: TTyRichEditHighlightColor;
    ActFontGrow: TTyRichEditFontGrow;
    ActFontShrink: TTyRichEditFontShrink;
    ActClearFormat: TTyRichEditClearFormat;
    ActAlignLeft: TTyRichEditAlignLeft;
    ActAlignCenter: TTyRichEditAlignCenter;
    ActAlignRight: TTyRichEditAlignRight;
    ActJustify: TTyRichEditAlignJustify;
    ActBullets: TTyRichEditBullets;
    ActNumbering: TTyRichEditNumbering;
    ActIndentIncrease: TTyRichEditIndentIncrease;
    ActIndentDecrease: TTyRichEditIndentDecrease;
    ActSpacing1: TTyRichEditLineSpacing;
    ActSpacing15: TTyRichEditLineSpacing;
    ActSpacing2: TTyRichEditLineSpacing;
    ActSize8: TTyRichEditFontSize;
    ActSize10: TTyRichEditFontSize;
    ActSize12: TTyRichEditFontSize;
    ActSize14: TTyRichEditFontSize;
    ActSize18: TTyRichEditFontSize;
    ActSize24: TTyRichEditFontSize;
    ActSize36: TTyRichEditFontSize;
    ActRowAbove: TTyRichEditInsertRowAbove;
    ActRowBelow: TTyRichEditInsertRowBelow;
    ActColumnLeft: TTyRichEditInsertColumnLeft;
    ActColumnRight: TTyRichEditInsertColumnRight;
    ActDeleteRow: TTyRichEditDeleteRow;
    ActDeleteColumn: TTyRichEditDeleteColumn;
    ActDeleteTable: TTyRichEditDeleteTable;
    MainMenu1: TMainMenu;
    MnuFile: TMenuItem;
    MnuRecent, MnuReload, MnuExport, MnuRecover: TMenuItem;
    MnuRemember, MnuInterval, MnuMinute, MnuThreeMinutes, MnuFiveMinutes: TMenuItem;
    MnuNoRecovery, MnuAssociations, MnuRegister, MnuUnregister: TMenuItem;
    MnuSepPrefs, MnuSepDemo, MnuHelp, MnuAbout: TMenuItem;
    MnuNew: TMenuItem;
    MnuOpen: TMenuItem;
    MnuSave: TMenuItem;
    MnuSaveAs: TMenuItem;
    MnuPrintSep: TMenuItem;
    MnuPrinterSetup: TMenuItem;
    MnuPageSetup: TMenuItem;
    MnuPrintPreview: TMenuItem;
    MnuPrint: TMenuItem;
    MnuSampleFeatures: TMenuItem;
    MnuSep1: TMenuItem;
    MnuSamples: TMenuItem;
    MnuSampleFormats: TMenuItem;
    MnuSampleTable: TMenuItem;
    MnuSamplePictures: TMenuItem;
    MnuSampleToc: TMenuItem;
    MnuSampleMarkdown: TMenuItem;
    MnuSampleHTML: TMenuItem;
    MnuSep2: TMenuItem;
    MnuExit: TMenuItem;
    MnuEdit: TMenuItem;
    MnuUndo: TMenuItem;
    MnuRedo: TMenuItem;
    MnuSep3: TMenuItem;
    MnuCut: TMenuItem;
    MnuCopy: TMenuItem;
    MnuPaste: TMenuItem;
    MnuDelete: TMenuItem;
    MnuSep4: TMenuItem;
    MnuSelectAll: TMenuItem;
    MnuSep5: TMenuItem;
    MnuFind: TMenuItem;
    MnuReplace: TMenuItem;
    MnuFormat: TMenuItem;
    MnuFontSize: TMenuItem;
    MnuSize8: TMenuItem;
    MnuSize10: TMenuItem;
    MnuSize12: TMenuItem;
    MnuSize14: TMenuItem;
    MnuSize18: TMenuItem;
    MnuSize24: TMenuItem;
    MnuSize36: TMenuItem;
    MnuFontGrow: TMenuItem;
    MnuFontShrink: TMenuItem;
    MnuSep6: TMenuItem;
    MnuBold: TMenuItem;
    MnuItalic: TMenuItem;
    MnuUnderline: TMenuItem;
    MnuStrikeOut: TMenuItem;
    MnuSuperscript: TMenuItem;
    MnuSubscript: TMenuItem;
    MnuPosition: TMenuItem;
    MnuRaise: TMenuItem;
    MnuNormal: TMenuItem;
    MnuLower: TMenuItem;
    MnuProtect: TMenuItem;
    MnuHideText: TMenuItem;
    MnuSep7: TMenuItem;
    MnuTextColorMenu: TMenuItem;
    MnuTextColor: TMenuItem;
    MnuTextAuto: TMenuItem;
    MnuTextChoose: TMenuItem;
    MnuHighlightMenu: TMenuItem;
    MnuHighlight: TMenuItem;
    MnuHighlightNone: TMenuItem;
    MnuHighlightChoose: TMenuItem;
    MnuClearFormat: TMenuItem;
    MnuSep8: TMenuItem;
    MnuAlignLeft: TMenuItem;
    MnuAlignCenter: TMenuItem;
    MnuAlignRight: TMenuItem;
    MnuJustify: TMenuItem;
    MnuSep9: TMenuItem;
    MnuBullets: TMenuItem;
    MnuNumbering: TMenuItem;
    MnuIndentIncrease: TMenuItem;
    MnuIndentDecrease: TMenuItem;
    MnuSep10: TMenuItem;
    MnuLineSpacing: TMenuItem;
    MnuSpacing1: TMenuItem;
    MnuSpacing15: TMenuItem;
    MnuSpacing2: TMenuItem;
    MnuInsert: TMenuItem;
    MnuInsertPicture: TMenuItem;
    MnuInsertTable: TMenuItem;
    MnuTable: TMenuItem;
    MnuRowAbove: TMenuItem;
    MnuRowBelow: TMenuItem;
    MnuColumnLeft: TMenuItem;
    MnuColumnRight: TMenuItem;
    MnuDeleteRow: TMenuItem;
    MnuDeleteColumn: TMenuItem;
    MnuDeleteTable: TMenuItem;
    MnuOptions: TMenuItem;
    MnuLimit: TMenuItem;
    MnuReturns: TMenuItem;
    MnuHideSelection: TMenuItem;
    MnuURL: TMenuItem;
    MnuBlockClipboard: TMenuItem;
    MnuSpell: TMenuItem;
    MnuView: TMenuItem;
    MnuZoomIn: TMenuItem;
    MnuZoomOut: TMenuItem;
    MnuZoomReset: TMenuItem;
    MnuSep12: TMenuItem;
    MnuWrap: TMenuItem;
    MnuWrapWindow: TMenuItem;
    MnuWrapPage: TMenuItem;
    MnuWrapNone: TMenuItem;
    MnuReadOnly: TMenuItem;
    MnuPlainText: TMenuItem;
    MnuShowRuler: TMenuItem;
    MnuSep13: TMenuItem;
    MnuSkin: TMenuItem;
    MnuDark: TMenuItem;
    PopSpacing: TTyPopupMenu;
    PopItemSpacing1: TMenuItem;
    PopItemSpacing15: TMenuItem;
    PopItemSpacing2: TMenuItem;
    PopEditor: TTyPopupMenu;
    PopCut: TMenuItem;
    PopCopy: TMenuItem;
    PopPaste: TMenuItem;
    MnuSep14: TMenuItem;
    PopSelectAll: TMenuItem;
    PopSepTable: TMenuItem;
    PopRowAbove: TMenuItem;
    PopRowBelow: TMenuItem;
    PopColumnLeft: TMenuItem;
    PopColumnRight: TMenuItem;
    PopDeleteRow: TMenuItem;
    PopDeleteColumn: TMenuItem;
    PopDeleteTable: TMenuItem;
    MnuSepSamples: TMenuItem;
    MnuSamplePage: TMenuItem;
    BtnInsertLink: TTySpeedButton;
    ActSpacing108: TTyRichEditLineSpacing;
    ActSpacing115: TTyRichEditLineSpacing;
    ActSpacing3: TTyRichEditLineSpacing;
    ActBefore0: TTyRichEditParagraphSpacing;
    ActBefore6: TTyRichEditParagraphSpacing;
    ActBefore12: TTyRichEditParagraphSpacing;
    ActAfter0: TTyRichEditParagraphSpacing;
    ActAfter6: TTyRichEditParagraphSpacing;
    ActAfter12: TTyRichEditParagraphSpacing;
    ActInsertLink: TTyRichEditInsertLink;
    ActEditLink: TAction;
    ActRemoveLink: TTyRichEditRemoveLink;
    ActBookmarks: TAction;
    MnuSepLink: TMenuItem;
    MnuEditLink: TMenuItem;
    MnuRemoveLink: TMenuItem;
    MnuSpacing108: TMenuItem;
    MnuSpacing115: TMenuItem;
    MnuSpacing3: TMenuItem;
    MnuParaSpacing: TMenuItem;
    MnuBefore0: TMenuItem;
    MnuBefore6: TMenuItem;
    MnuBefore12: TMenuItem;
    MnuSepSpace: TMenuItem;
    MnuAfter0: TMenuItem;
    MnuAfter6: TMenuItem;
    MnuAfter12: TMenuItem;
    MnuSepInsert: TMenuItem;
    MnuInsertLink: TMenuItem;
    MnuInsertBookmark: TMenuItem;
    PopItemSpacing108: TMenuItem;
    PopItemSpacing115: TMenuItem;
    PopItemSpacing3: TMenuItem;
    PopSepSpace: TMenuItem;
    PopItemBefore0: TMenuItem;
    PopItemBefore12: TMenuItem;
    PopItemAfter0: TMenuItem;
    PopItemAfter12: TMenuItem;
    PopSepLink: TMenuItem;
    PopInsertLink: TMenuItem;
    PopEditLink: TMenuItem;
    PopRemoveLink: TMenuItem;
    Sep12: TTyToolSeparator;
    BtnBorders: TTyToolButton;
    BtnShading: TTyColorToolButton;
    BtnMergeCells: TTySpeedButton;
    BtnSplitCell: TTySpeedButton;
    ActMergeCells: TTyRichEditMergeCells;
    ActSplitCell: TTyRichEditSplitCell;
    MnuSepMerge: TMenuItem;
    MnuMergeCells: TMenuItem;
    MnuSplitCell: TMenuItem;
    PopMergeCells: TMenuItem;
    PopSplitCell: TMenuItem;
    ActSelectCell: TTyRichEditSelectCell;
    ActSelectRow: TTyRichEditSelectRow;
    ActSelectColumn: TTyRichEditSelectColumn;
    ActSelectTable: TTyRichEditSelectTable;
    ActClearCells: TTyRichEditClearCells;
    ActAutoFit: TTyRichEditAutoFitColumn;
    ActFitWindow: TTyRichEditFitTableToWindow;
    ActDistributeRows: TTyRichEditDistributeRows;
    ActDistributeColumns: TTyRichEditDistributeColumns;
    ActAlignTop: TTyRichEditCellVAlign;
    ActAlignMiddle: TTyRichEditCellVAlign;
    ActAlignBottom: TTyRichEditCellVAlign;
    ActTableLeft: TTyRichEditTableAlign;
    ActTableCenter: TTyRichEditTableAlign;
    ActTableRight: TTyRichEditTableAlign;
    ActBorderAll: TTyRichEditCellBorders;
    ActBorderOutside: TTyRichEditCellBorders;
    ActBorderInside: TTyRichEditCellBorders;
    ActBorderNone: TTyRichEditCellBorders;
    ActBorderTop: TTyRichEditCellBorders;
    ActBorderBottom: TTyRichEditCellBorders;
    ActBorderLeft: TTyRichEditCellBorders;
    ActBorderRight: TTyRichEditCellBorders;
    ActBorderInsideH: TTyRichEditCellBorders;
    ActBorderInsideV: TTyRichEditCellBorders;
    ActShading: TTyRichEditCellShading;
    ActShadingNone: TAction;
    ActShadingChoose: TAction;
    ActTableProperties: TTyRichEditTableProperties;
    MnuTblInsert: TMenuItem;
    MnuInsTable: TMenuItem;
    MnuSepIns1: TMenuItem;
    MnuSepIns2: TMenuItem;
    MnuTblDelete: TMenuItem;
    MnuClearCells: TMenuItem;
    MnuTblSelect: TMenuItem;
    MnuSelectTable: TMenuItem;
    MnuSelectColumn: TMenuItem;
    MnuSelectRow: TMenuItem;
    MnuSelectCell: TMenuItem;
    MnuSepTbl1: TMenuItem;
    MnuTblAutoFit: TMenuItem;
    MnuAutoFit: TMenuItem;
    MnuFitWindow: TMenuItem;
    MnuSepFit: TMenuItem;
    MnuDistributeRows: TMenuItem;
    MnuDistributeColumns: TMenuItem;
    MnuTblCellAlign: TMenuItem;
    MnuAlignTop: TMenuItem;
    MnuAlignMiddle: TMenuItem;
    MnuAlignBottom: TMenuItem;
    MnuTblAlign: TMenuItem;
    MnuTableLeft: TMenuItem;
    MnuTableCenter: TMenuItem;
    MnuTableRight: TMenuItem;
    MnuTblBorders: TMenuItem;
    MnuBorderAll: TMenuItem;
    MnuBorderOutside: TMenuItem;
    MnuBorderInside: TMenuItem;
    MnuBorderNone: TMenuItem;
    MnuBorderTop: TMenuItem;
    MnuBorderBottom: TMenuItem;
    MnuBorderLeft: TMenuItem;
    MnuBorderRight: TMenuItem;
    MnuBorderInsideH: TMenuItem;
    MnuBorderInsideV: TMenuItem;
    MnuTblShading: TMenuItem;
    MnuShading: TMenuItem;
    MnuShadingNone: TMenuItem;
    MnuShadingChoose: TMenuItem;
    MnuSepTbl2: TMenuItem;
    MnuTableProperties: TMenuItem;
    PopTblSelect: TMenuItem;
    PopSelectTable: TMenuItem;
    PopSelectColumn: TMenuItem;
    PopSelectRow: TMenuItem;
    PopSelectCell: TMenuItem;
    PopTblInsert: TMenuItem;
    PopSepIns: TMenuItem;
    PopTblDelete: TMenuItem;
    PopClearCells: TMenuItem;
    PopTblCellAlign: TMenuItem;
    PopAlignTop: TMenuItem;
    PopAlignMiddle: TMenuItem;
    PopAlignBottom: TMenuItem;
    PopTblAutoFit: TMenuItem;
    PopAutoFit: TMenuItem;
    PopFitWindow: TMenuItem;
    PopSepFit: TMenuItem;
    PopDistributeRows: TMenuItem;
    PopDistributeColumns: TMenuItem;
    PopTableProperties: TMenuItem;
    PopBorders: TTyImagesMenu;
    PopBBorderAll: TMenuItem;
    PopBBorderOutside: TMenuItem;
    PopBBorderInside: TMenuItem;
    PopBBorderNone: TMenuItem;
    PopBBorderTop: TMenuItem;
    PopBBorderBottom: TMenuItem;
    PopBBorderLeft: TMenuItem;
    PopBBorderRight: TMenuItem;
    PopBBorderInsideH: TMenuItem;
    PopBBorderInsideV: TMenuItem;
    BorderGlyphs: TTyVirtualImageList;
    procedure FormCreate(Sender: TObject);
    procedure EditorChange(Sender: TObject);
    procedure ReloadClick(Sender: TObject);
    procedure ExportClick(Sender: TObject);
    procedure RecoverClick(Sender: TObject);
    procedure IntervalClick(Sender: TObject);
    procedure HistoryClick(Sender: TObject);
    procedure AssociationsClick(Sender: TObject);
    procedure AboutClick(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormDropFiles(Sender: TObject; const FileNames: array of string);
    procedure EditorDropFiles(Sender: TObject; const AFileNames: array of string;
      var AHandled: Boolean);
    procedure ActNewExecute(Sender: TObject);
    procedure ActOpenExecute(Sender: TObject);
    procedure ActSaveExecute(Sender: TObject);
    procedure ActPrintExecute(Sender: TObject);
    procedure OptionClick(Sender: TObject);
    procedure LimitClick(Sender: TObject);
    procedure CharacterUpdate(Sender: TObject);
    procedure CharacterExecute(Sender: TObject);
    procedure PositionClick(Sender: TObject);
    procedure EditorCopy(Sender: TObject; var AHandled: Boolean);
    procedure EditorCut(Sender: TObject; var AHandled: Boolean);
    procedure EditorPaste(Sender: TObject; var AHandled: Boolean);
    procedure EditorSpellCheck(Sender: TObject; const AWord: string; var AMisspelled: Boolean);
    procedure SpellUpdate(Sender: TObject);
    procedure SpellExecute(Sender: TObject);
    procedure DrawLineStyle(Sender: TObject; ACanvas: TCanvas; Index: Integer;
      ARect: TRect; AState: TOwnerDrawState);
    procedure LineStyleSelect(Sender: TObject);
    procedure BorderColorPicked(Sender: TObject; AColor: TColor);
    procedure ActSaveAsExecute(Sender: TObject);
    procedure ActExitExecute(Sender: TObject);
    procedure ActTextAutoExecute(Sender: TObject);
    procedure ActTextChooseExecute(Sender: TObject);
    procedure ActHighlightNoneExecute(Sender: TObject);
    procedure ActHighlightChooseExecute(Sender: TObject);
    procedure ActReadOnlyExecute(Sender: TObject);
    procedure ActReadOnlyUpdate(Sender: TObject);
    procedure ActPlainTextExecute(Sender: TObject);
    procedure ActPlainTextUpdate(Sender: TObject);
    procedure ActShowRulerExecute(Sender: TObject);
    procedure ActShowRulerUpdate(Sender: TObject);
    procedure SampleClick(Sender: TObject);
    procedure PageSampleClick(Sender: TObject);
    procedure WrapClick(Sender: TObject);
    procedure DarkClick(Sender: TObject);
    procedure SkinClick(Sender: TObject);
    procedure FontBoxSelect(Sender: TObject);
    procedure FontBoxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure SizeBoxSelect(Sender: TObject);
    procedure SizeBoxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure PopEditorPopup(Sender: TObject);
    procedure ActInsertLinkGetLink(Sender: TObject; var AURL, AText: string; var AAllow: Boolean);
    procedure ActEditLinkExecute(Sender: TObject);
    procedure ActEditLinkUpdate(Sender: TObject);
    procedure ActBookmarksExecute(Sender: TObject);
    procedure EditorObjectDblClick(Sender: TObject; const AClick: TTyRichObjectClick;
      var AHandled: Boolean);
    procedure EditorEditRefused(Sender: TObject; const AReason: string);
    procedure EditorLinkClick(Sender: TObject; const AURL: string; AButton: TMouseButton);
    procedure EditorLoadProgress(Sender: TObject; ADone, ATotal: Int64; var ACancel: Boolean);
    procedure EditorModifiedChange(Sender: TObject);
    procedure EditorSelectionChange(Sender: TObject);
    procedure EditorZoomChange(Sender: TObject);
    procedure FindNotFound(Sender: TObject; const AText: string);
    procedure ReplaceReplaced(Sender: TObject; ACount: Integer);
    procedure TableChooseSize(Sender: TObject; var ARows, AColumns: Integer;
      var AInsert: Boolean);
    procedure SplitChooseSize(Sender: TObject; ACellColumns, ACellRows: Integer;
      var AColumns, ARows: Integer; var ASplit: Boolean);
    procedure BorderBeforeExecute(Sender: TObject; var APreset: TTyRichBorderPreset;
      var ABorder: TTyRichBorder; var AAllow: Boolean);
    procedure ActShadingNoneExecute(Sender: TObject);
    procedure ActShadingNoneUpdate(Sender: TObject);
    procedure ActShadingChooseExecute(Sender: TObject);
    procedure TablePropertiesBeforeExecute(Sender: TObject; var AProps: TTyRichTableProperties;
      var AAllow: Boolean);
  private
    { The actions' record of the rich edit, and how many times it had asked when the boxes
      were last filled from it. }
    FBoxesAt: Integer;
    FSession: TWordpadSession;
    FTimer: TTimer;
    FRevision: string;
    FNeedSnapshot, FWriting, FWarned: Boolean;
    FPrinter: TTyRichEditPrinter;
    { The same for the table's state: the caret is in a table (what the status bar shows). }
    FTableAt: Integer;
    FInTable: Boolean;
    { The file a drop or the command line asked to open, until the queued call has run; and
      whether that call is running (its question is a nested message loop). }
    FQueuedFile: string;
    FQueued: Boolean;
    FOpening: Boolean;
    FSaveTypePicked: Boolean;
    { The last WriteFile exported a copy: the document itself is still unsaved. }
    FExported: Boolean;
    procedure LoadPreferences;
    procedure AppQueryEndSession(var Cancel: Boolean);
    function AskUser(const AQuestion: string; ADefaultYes: Boolean): Boolean;
    procedure SavePreferences;
    procedure RefreshHistory;
    procedure RefreshAfterClear(AData: PtrInt);
    procedure RememberFile;
    procedure RecentClick(Sender: TObject);
    procedure Snapshot(Sender: TObject);
    procedure OfferRecovery(AData: PtrInt);
    procedure NewSession(const ARevision: string);
    function WriteFile(const APath, AFormat: string; ACopy: Boolean): Boolean;
    { Opens AFileName into the editor as File > Open does (no question, no dialog). }
    procedure OpenFile(const AFileName: string; const AFormatName: string = '');
    procedure SaveTypeChange(Sender: TObject);
    { True when no open may start now: the program is ending, a modal form (a dialog of the
      example) is up, or the main form is disabled. }
    function OpenBlocked: Boolean;
    { Asks for AFileName to be opened after the event that named it has returned. }
    procedure QueueOpen(const AFileName: string);
    procedure RunQueuedOpen(AData: PtrInt);
    { True when AName has an extension the Open dialog's first filter (the documents) lists. }
    function IsDocumentName(const AName: string): Boolean;
    { The first of AFiles that is a document the example opens ('' when none). }
    function FirstDocument(const AFiles: array of string): string;
    procedure AppIdle(Sender: TObject; var Done: Boolean);
    procedure ShowTableState;
    procedure ShowOptions;
    procedure ClipboardStatus(const AOperation: string; var AHandled: Boolean);
    procedure ShowFormatInBoxes;
    procedure ApplyFontName(const AName: string);
    procedure ApplyFontSize(const AText: string);
    procedure Tell(const AText: string);
    procedure ShowCaret;
    procedure ShowZoom;
    procedure ShowTitle;
    procedure SetSkin(const AName: string);
    { The theme's chrome on every window of the example (the page form is not modal). }
    procedure ApplyThemeEverywhere;
    { Asks to save a changed document first; False: the user cancelled. }
    function MaySetAside: Boolean;
    function SaveAs(ACopy: Boolean = False): Boolean;
    function SamplePath(const AFileName: string): string;
  end;

var
  MainForm: TMainForm;

implementation

uses
  Math, LazUTF8, uwordpadassociation, tyControls.RichEdit.Formats,
  umarkdown, uhtmlformat, ufeaturesample;

{$R *.lfm}

resourcestring
  rsLineColumn   = 'Line %d, column %d';
  rsZoomPercent  = '%d %%';
  rsNotFound     = 'Cannot find "%s".';
  rsReplaced     = '%d replaced.';
  rsLoading      = 'Loading: %d %%';
  rsLoaded       = 'Loaded.';
  rsSaved        = 'Saved: %s';
  rsUntitled     = 'Untitled';
  rsSaveChanges  = 'The document has changed. Save it first?';
  rsOpenFailed   = 'The file cannot be opened: %s';
  rsSaveFailed   = 'The file cannot be saved: %s';
  rsTableTitle   = 'Insert table';
  rsTablePrompt  = 'Rows x columns:';
  rsTableBadSize = 'Give the size as rows x columns, for example 3 x 4.';
  rsBadSize     = 'Give the size in points, for example 11 or 10.5.';
  rsPicture      = 'Picture';
  rsLimitTitle = 'Text length limit';
  rsLimitPrompt = 'Maximum document length (0 for unlimited)';
  rsLimitInvalid = 'Enter a whole number from 0 to 2147483647.';
  rsLimitCaption = 'Text length limit (%d)...';
  rsCount = '%d / %d characters';
  rsProtect = 'Protect text';
  rsUnprotect = 'Remove text protection';
  rsHide = 'Hide text';
  rsReveal = 'Reveal hidden text';
  rsHiddenHint = 'Select the surrounding text and click the eye again to reveal hidden text.';
  rsCopy = 'Copy';
  rsCut = 'Cut';
  rsPaste = 'Paste';
  rsBlocked = 'Clipboard operation blocked';
  rsStyleHint = '%s selected. Use the borders button to choose which edges to apply it to.';
  rsSampleReady = 'Try the lock, eye and border buttons or open Settings.';
  rsPrintFailed = 'Printing failed. %s';
  rsPrinted = 'Document sent to the printer.';

  rsClearRecent = 'Clear recent files';
  rsNoRecent = 'No recent files';
  rsConfirmClear = 'Clear the list of recent files? This leaves the documents on disk.';
  rsRecover = 'Recover the unsaved changes to "%s" as a new document? The original file will stay unchanged.';
  rsRecoverLater = 'Choose No to keep the copy for later.';
  rsDraftOptions = 'Choose No to delete the copy, or Cancel to keep it for later.';
  rsNoDraft = 'No recovery copies were found.';
  rsDeleteDraft = 'Permanently delete the recovery copy of "%s"?';
  rsBadRecovery = 'This recovery copy could not be read. %s';
  rsDraftError = 'Could not update the recovery copy. Please save your work. %s';
  rsPrefsError = 'Could not save your preferences. %s';
  rsExported = 'Copy exported to %s. The current document is unchanged.';
  rsCopyTitle = 'Export a copy';
  rsDifferentName = 'Choose a different file for the exported copy.';
  rsSaveTitle = 'Save the document';
  rsDifferentFormat = 'The file extension and the selected format differ. Write %s data to this file?';
  rsChanged = 'Another program changed or deleted "%s". Save your version under a different name?';
  rsOverwriteWarning = 'Choosing No will let you confirm replacing the file on disk. Cancel keeps your edits open.';
  rsConfirmReplace = 'Replace the version on disk with your edits? This will discard any external changes.';
  rsSaveProblem = 'Save under a different name?';
  rsLossy = 'This format may lose formatting, images or merged cells.';
  rsAsCopy = 'Export a copy and keep editing the original?';
  rsLossySave = 'Save to the original file anyway? Choose No to save as RTF instead.';
  rsRegistration = 'Add TyWordpad as an option for RTF, TXT, Markdown and HTML files for this Windows account? You can then choose defaults in Settings.';
  rsUnregister = 'Remove TyWordpad from the Windows list of available applications?';
  rsRemoved = 'TyWordpad was removed from the list.';
  rsLicense = 'Modified LGPL';
  rsRecentMissing = '"%s" no longer exists. Remove it from the recent files?';
  rsStillUnsaved = 'Only a copy was exported: the document itself still has unsaved changes. Save it as RTF to keep everything, or choose not to save it.';

procedure TMainForm.FormCreate(Sender: TObject);
var
  names: TStringArray;
  i: Integer;
  item: TMenuItem;
  cmdFile: string;
begin
  // the skins are compiled in: the menu lists them without a themes/ folder
  TyRegisterBuiltinThemes;
  names := TyBuiltinThemeNames;
  for i := 0 to High(names) do
  begin
    item := TMenuItem.Create(Self);
    item.Caption := names[i];
    item.RadioItem := True;
    item.GroupIndex := 1;
    item.OnClick := @SkinClick;
    MnuSkin.Add(item);
  end;
  FPrinter := TTyRichEditPrinter.Create(Self);
  FPrinter.RichEdit := Editor;
  DlgOpen.Filter := TyRichFormatFilter(False);
  DlgSave.Filter := TyRichFormatFilter(True);
  DlgSave.OnTypeChange := @SaveTypeChange;
  DlgSave.Options := DlgSave.Options + [ofOverwritePrompt, ofPathMustExist];
  FSession := TWordpadSession.Create(GetAppConfigDir(False), Application.HasOption('defaults'));
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.OnTimer := @Snapshot;
  {$IFNDEF MSWINDOWS}MnuAssociations.Visible := False;{$ENDIF}
  // what the form file cannot say: the library's own version and addresses, a translated name
  AboutDlg.Version := TyVersion;
  AboutDlg.License := rsLicense;
  AboutDlg.Homepage := TyHomepageUrl;
  AboutDlg.IssueURL := TyIssuesUrl;
  {$IFDEF DARWIN}
  // macOS keeps About in the application menu; Help, left with nothing, does not show
  WordpadAboutToApplicationMenu(MainMenu1, MnuAbout, MnuHelp);
  {$ENDIF}
  if wssLoadPreferences in FSession.StartSteps then LoadPreferences;
  RefreshHistory;
  for i := Low(LineStyles) to High(LineStyles) do
    LineStyleBox.Items.Add(BorderStyleName(LineStyles[i]));
  LineStyleBox.ItemIndex := 0;
  ShowOptions;
  FBoxesAt := -1;
  FTableAt := -1;
  Application.AddOnIdleHandler(@AppIdle);
  Application.AddOnQueryEndSessionHandler(@AppQueryEndSession);
  ShowCaret;
  ShowZoom;
  ShowTitle;
  // a file named on the command line (the first parameter that is an existing file; with
  // none, the first plain parameter, so that the open's own message tells it is not there)
  cmdFile := '';
  for i := 1 to ParamCount do
    if FileExists(ExpandFileName(ParamStr(i))) then
    begin
      cmdFile := ParamStr(i);
      Break;
    end;
  if (cmdFile = '') and (ParamCount >= 1) and (Copy(ParamStr(1), 1, 1) <> '-') then
    cmdFile := ParamStr(1);
  if cmdFile <> '' then QueueOpen(cmdFile)
  else if Application.HasOption('demo') then SampleClick(ActFeatures)
  else if wssOfferRecovery in FSession.StartSteps then Application.QueueAsyncCall(@OfferRecovery, 0);
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  // (a queued open must not run on a form that is gone)
  Application.RemoveAsyncCalls(Self);
  Application.RemoveOnIdleHandler(@AppIdle);
  Application.RemoveOnQueryEndSessionHandler(@AppQueryEndSession);
  if FTimer <> nil then FTimer.Enabled := False;
  FreeAndNil(FSession);
end;

procedure TMainForm.LoadPreferences;
var
  skin: string;
  i, interval, x, y, w, h: Integer;
  area: TRect;
begin
  with FSession.Prefs do
  begin
    skin := ReadString('View', 'Theme', 'default');
    i := 0;
    while (i < MnuSkin.Count) and not SameText(MnuSkin.Items[i].Caption, skin) do Inc(i);
    if i = MnuSkin.Count then skin := 'default';
    SetSkin(skin);
    if ReadBool('View', 'Dark', False) then DarkClick(nil);
    Ruler.Visible := ReadBool('View', 'Ruler', True);
    Editor.AutoURLDetect := ReadBool('Edit', 'Links', True);
    Editor.WantReturns := ReadBool('Edit', 'Returns', Editor.WantReturns);
    Editor.HideSelection := ReadBool('Edit', 'HideSelection', Editor.HideSelection);
    Editor.Zoom := EnsureRange(ReadInteger('View', 'Zoom', 100), 10, 500);
    case FSession.WrapIndex of
      1: WrapClick(MnuWrapPage);
      2: WrapClick(MnuWrapNone);
    else
      WrapClick(MnuWrapWindow);
    end;
    if ValueExists('Print', 'Left') then
      with FPrinter.PageDialog do
      begin
        MarginLeft := EnsureRange(ReadInteger('Print', 'Left', MarginLeft), 0, 100000);
        MarginTop := EnsureRange(ReadInteger('Print', 'Top', MarginTop), 0, 100000);
        MarginRight := EnsureRange(ReadInteger('Print', 'Right', MarginRight), 0, 100000);
        MarginBottom := EnsureRange(ReadInteger('Print', 'Bottom', MarginBottom), 0, 100000);
      end;
    // after the margins: whether the document's own left and right margins print
    if ValueExists('Print', 'DocumentMargins') then
      FPrinter.DocumentMargins := ReadBool('Print', 'DocumentMargins', True);
    MnuRemember.Checked := ReadBool('Files', 'History', True);
    interval := FSession.RecoveryMinutes;
    for i := 0 to MnuInterval.Count - 1 do
      if MnuInterval.Items[i].Tag = interval then IntervalClick(MnuInterval.Items[i]);
    if ValueExists('Window', 'Width') then
    begin
      x := EnsureRange(ReadInteger('Window', 'Left', Left), -100000, 100000);
      y := EnsureRange(ReadInteger('Window', 'Top', Top), -100000, 100000);
      w := EnsureRange(ReadInteger('Window', 'Width', Width), 580, 32000);
      h := EnsureRange(ReadInteger('Window', 'Height', Height), 400, 32000);
      area := Screen.MonitorFromRect(Rect(x, y, x + w, y + h), mdNearest).WorkareaRect;
      w := Min(w, area.Right - area.Left);
      h := Min(h, area.Bottom - area.Top);
      Position := poDesigned;
      SetBounds(EnsureRange(x, area.Left, area.Right - w),
        EnsureRange(y, area.Top, area.Bottom - h), w, h);
    end;
    if ReadBool('Window', 'Maximized', False) then WindowState := wsMaximized;
  end;
end;

procedure TMainForm.SavePreferences;
var
  r: TRect;
begin
  if FSession = nil then Exit;
  try
    with FSession.Prefs do
    begin
      if WindowState = wsNormal then r := BoundsRect
      else r := Bounds(RestoredLeft, RestoredTop, RestoredWidth, RestoredHeight);
      if (r.Right > r.Left) and (r.Bottom > r.Top) then
      begin
        WriteInteger('Window', 'Left', r.Left);
        WriteInteger('Window', 'Top', r.Top);
        WriteInteger('Window', 'Width', r.Right - r.Left);
        WriteInteger('Window', 'Height', r.Bottom - r.Top);
      end;
      WriteBool('Window', 'Maximized', WindowState = wsMaximized);
      WriteString('View', 'Theme', TyDefaultController.ThemeName);
      WriteBool('View', 'Dark', MnuDark.Checked);
      WriteBool('View', 'Ruler', Ruler.Visible);
      WriteInteger('View', 'Zoom', Editor.Zoom);
      WriteInteger('View', 'Wrap', Ord(MnuWrapPage.Checked) + 2 * Ord(MnuWrapNone.Checked));
      WriteBool('Edit', 'Links', Editor.AutoURLDetect);
      WriteBool('Edit', 'Returns', Editor.WantReturns);
      WriteBool('Edit', 'HideSelection', Editor.HideSelection);
      WriteBool('Files', 'History', MnuRemember.Checked);
      if FTimer.Enabled then WriteInteger('Files', 'RecoveryMinutes', FTimer.Interval div 60000)
      else WriteInteger('Files', 'RecoveryMinutes', 0);
      with FPrinter.PageDialog do
      begin
        WriteInteger('Print', 'Left', MarginLeft);
        WriteInteger('Print', 'Top', MarginTop);
        WriteInteger('Print', 'Right', MarginRight);
        WriteInteger('Print', 'Bottom', MarginBottom);
      end;
      WriteBool('Print', 'DocumentMargins', FPrinter.DocumentMargins);
    end;
    FSession.SavePreferences;
  except
    on E: Exception do Tell(Format(rsPrefsError, [E.Message]));
  end;
end;

procedure TMainForm.RefreshHistory;
var
  item: TMenuItem;
  i: Integer;
  path: string;
begin
  MnuRecent.Clear;
  MnuRecent.Visible := MnuRemember.Checked;
  if not MnuRemember.Checked then Exit;
  for i := 0 to FSession.Recent.Count - 1 do
  begin
    path := FSession.Recent[i];
    if UTF8Length(path) > 76 then path := '…' + UTF8Copy(path, UTF8Length(path) - 72, 73);
    item := TMenuItem.Create(MnuRecent);
    item.Caption := '&' + IntToStr((i + 1) mod 10) + '  ' +
      StringReplace(path, '&', '&&', [rfReplaceAll]);
    item.Tag := i;
    item.OnClick := @RecentClick;
    MnuRecent.Add(item);
  end;
  item := TMenuItem.Create(MnuRecent);
  if MnuRecent.Count = 0 then
  begin
    item.Caption := rsNoRecent;
    item.Enabled := False;
  end
  else
  begin
    item.Caption := '-';
    MnuRecent.Add(item);
    item := TMenuItem.Create(MnuRecent);
    item.Caption := rsClearRecent;
    item.OnClick := @HistoryClick;
  end;
  MnuRecent.Add(item);
end;

procedure TMainForm.HistoryClick(Sender: TObject);
begin
  if MnuRemember.Checked and (FSession.Recent.Count > 0) then
  begin
    if TyMessageDlg(rsConfirmClear, mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes then Exit;
    try
      FSession.ForgetAll;
    except
      on E: Exception do
      begin
        TyMessageDlg(Format(rsPrefsError, [E.Message]), mtError, [mbOK]);
        Exit;
      end;
    end;
  end;
  if Sender = MnuRemember then MnuRemember.Checked := not MnuRemember.Checked;
  // The Clear command itself belongs to the menu about to be rebuilt.
  if Sender = MnuRemember then RefreshHistory
  else Application.QueueAsyncCall(@RefreshAfterClear, 0);
  SavePreferences;
end;

procedure TMainForm.RefreshAfterClear(AData: PtrInt);
begin
  RefreshHistory;
end;

procedure TMainForm.RememberFile;
begin
  Tell('');
  if not MnuRemember.Checked then Exit;
  try
    FSession.Remember(Editor.SourceFile);
    RefreshHistory;
  except
    on E: Exception do Tell(Format(rsPrefsError, [E.Message]));
  end;
end;

procedure TMainForm.RecentClick(Sender: TObject);
var
  path: string;
begin
  if TMenuItem(Sender).Tag >= FSession.Recent.Count then Exit;
  path := FSession.Recent[TMenuItem(Sender).Tag];
  // (before the question about the current document: there is nothing to open)
  if not FileExists(path) then
  begin
    if TyMessageDlg(Format(rsRecentMissing, [path]), mtWarning, [mbYes, mbNo], 0, mbYes) <> mrYes then Exit;
    try
      FSession.Forget(path);
    except
      on E: Exception do Tell(Format(rsPrefsError, [E.Message]));
    end;
    // the clicked item belongs to the menu about to be rebuilt
    Application.QueueAsyncCall(@RefreshAfterClear, 0);
    Exit;
  end;
  QueueOpen(path);
end;

procedure TMainForm.ReloadClick(Sender: TObject);
var
  path, fmt: string;
begin
  path := Editor.SourceFile;
  fmt := Editor.SourceFormatName;
  if (path <> '') and MaySetAside then OpenFile(path, fmt);
end;

procedure TMainForm.IntervalClick(Sender: TObject);
var
  item: TMenuItem;
begin
  item := TMenuItem(Sender);
  item.Checked := True;
  FTimer.Enabled := False;
  FWarned := False;
  if item.Tag > 0 then
  begin
    FTimer.Interval := item.Tag * 60000;
    FTimer.Enabled := True;
    FNeedSnapshot := True;
  end;
  if Visible then SavePreferences;
end;

procedure TMainForm.NewSession(const ARevision: string);
begin
  FSession.Discard;
  FRevision := ARevision;
  FNeedSnapshot := Editor.Modified;
  FWarned := False;
end;

procedure TMainForm.EditorChange(Sender: TObject);
begin
  FNeedSnapshot := True;
end;

procedure TMainForm.Snapshot(Sender: TObject);
begin
  if FWriting or FOpening or (Application.ModalLevel > 0) or Editor.Loading or
    Editor.Incomplete or Editor.Document.Saving then Exit;
  if not Editor.Modified then
  begin
    FSession.Discard;
    Exit;
  end;
  if not FNeedSnapshot then Exit;
  try
    FSession.Snapshot(Editor, Editor.SourceFile);
    FNeedSnapshot := False;
    FWarned := False;
  except
    on E: Exception do
    begin
      if not FWarned then TyMessageDlg(Format(rsDraftError, [E.Message]), mtWarning, [mbOK]);
      FWarned := True;
    end;
  end;
end;

procedure TMainForm.OfferRecovery(AData: PtrInt);
begin
  if not OpenBlocked and not FOpening and not FQueued and
    (Editor.SourceFile = '') and not Editor.Modified then RecoverClick(nil);
end;

procedure TMainForm.RecoverClick(Sender: TObject);
var
  path, docName, msg: string;
  choice: TModalResult;
begin
  path := FSession.LastDraft;
  if path = '' then
  begin
    if Sender <> nil then TyMessageDlg(rsNoDraft, mtInformation, [mbOK]);
    Exit;
  end;
  try
    docName := FSession.DraftName(path);
    if docName = '' then docName := rsUntitled;
    msg := Format(rsRecover, [docName]);
    if Sender = nil then
      choice := TyMessageDlg(msg + LineEnding + rsRecoverLater, mtConfirmation, [mbYes, mbNo])
    else
      choice := TyMessageDlg(msg + LineEnding + rsDraftOptions, mtConfirmation, [mbYes, mbNo, mbCancel]);
    if choice = mrYes then
    begin
      if not MaySetAside then Exit;
      FSession.Restore(Editor, path);
      FRevision := '';
      FNeedSnapshot := True;
      ShowTitle;
      Tell(docName);
    end
    else if (choice = mrNo) and (Sender <> nil) and
        (TyMessageDlg(Format(rsDeleteDraft, [docName]), mtWarning, [mbYes, mbNo], 0, mbNo) = mrYes) then
      FSession.DeleteDraft(path);
  except
    on E: Exception do
    begin
      if Sender = nil then Tell(Format(rsBadRecovery, [E.Message]))
      else if TyMessageDlg(Format(rsBadRecovery, [E.Message]) + LineEnding +
        Format(rsDeleteDraft, [ExtractFileName(path)]), mtWarning, [mbYes, mbNo], 0, mbNo) = mrYes then
        try
          FSession.DeleteDraft(path);
        except
          on Err: Exception do TyMessageDlg(Err.Message, mtError, [mbOK]);
        end;
    end;
  end;
end;

procedure TMainForm.AssociationsClick(Sender: TObject);
begin
  {$IFDEF MSWINDOWS}
  try
    if Sender = MnuRegister then
    begin
      if TyMessageDlg(rsRegistration, mtConfirmation, [mbYes, mbNo], 0, mbNo) = mrYes then RegisterWordpad;
    end
    else if TyMessageDlg(rsUnregister, mtConfirmation, [mbYes, mbNo], 0, mbNo) = mrYes then
    begin
      UnregisterWordpad;
      Tell(rsRemoved);
    end;
  except
    on E: Exception do TyMessageDlg(E.Message, mtError, [mbOK]);
  end;
  {$ENDIF}
end;

procedure TMainForm.AboutClick(Sender: TObject);
begin
  AboutDlg.Execute;
end;

{ ---- the font box and the size box ---- }

procedure TMainForm.AppIdle(Sender: TObject; var Done: Boolean);
begin
  ShowFormatInBoxes;
  ShowTableState;
end;

{ The table's state, asked of the rich edit when the actions' record asked it again (after a
  move of the selection or a change), never per idle round: the caret in a table, cells
  selected, and what the status bar says about them. }
procedure TMainForm.ShowTableState;
var
  st: TTyRichEditActionState;
begin
  st := TTyRichEditActionState.Find(Editor);
  st.Check;
  if st.Refreshes = FTableAt then Exit;
  FTableAt := st.Refreshes;
  FInTable := Editor.InTable;
  if FInTable then Status.Panels[1].Text := TableSelectionText(Editor)
  else if Editor.MaxLength > 0 then
    Status.Panels[1].Text := Format(rsCount, [Editor.Document.Text.Length, Editor.MaxLength])
  else Status.Panels[1].Text := '';
end;

{ Filled from the record the actions read (asked of the rich edit once per change of its
  selection or content, never per idle), and only when it asked again since the last time; not
  while the user types in a box. }
procedure TMainForm.ShowFormatInBoxes;
var
  st: TTyRichEditActionState;
begin
  if FontBox.Focused or SizeBox.Focused then Exit;
  st := TTyRichEditActionState.Find(Editor);
  st.Check;
  if st.Refreshes = FBoxesAt then Exit;
  FBoxesAt := st.Refreshes;
  FontBox.Enabled := st.CanFormatCharacters;
  SizeBox.Enabled := st.CanFormatCharacters;
  MnuPosition.Enabled := st.CanFormatCharacters;
  if st.Readable and (caOffset in st.CharConsistent) then
  begin
    MnuRaise.Checked := Editor.SelAttributes.Offset = 60;
    MnuLower.Checked := Editor.SelAttributes.Offset = -60;
    MnuNormal.Checked := Editor.SelAttributes.Offset = 0;
  end
  else
  begin
    MnuRaise.Checked := False;
    MnuLower.Checked := False;
    MnuNormal.Checked := False;
  end;
  // several fonts (sizes) in the selection: an empty box
  if st.Readable and (caFace in st.CharConsistent) then FontBox.Text := st.FontName
  else FontBox.Text := '';
  if st.Readable and (caSize in st.CharConsistent) and (st.FontSize > 0) then
    SizeBox.Text := IntToStr(st.FontSize)
  else
    SizeBox.Text := '';
end;

procedure TMainForm.ApplyFontName(const AName: string);
var
  f: TTyCharFormat;
begin
  if Trim(AName) = '' then Exit;
  f := TyDefaultCharFormat;
  f.FontName := Trim(AName);
  Editor.ApplyCharacterFormat([cffFontName], f);
  if Editor.CanFocus then Editor.SetFocus;
end;

procedure TMainForm.ApplyFontSize(const AText: string);
var
  f: TTyCharFormat;
  v: Double;
  fs: TFormatSettings;
begin
  fs := DefaultFormatSettings;
  fs.DecimalSeparator := '.';
  // half points: the rich edit keeps sizes in half points (10.5 is 21)
  if not TryStrToFloat(Trim(StringReplace(AText, ',', '.', [])), v, fs) or (v < 1) or (v > 1638) then
  begin
    Tell(rsBadSize);
    Exit;
  end;
  f := TyDefaultCharFormat;
  f.SizeHalfPt := Round(v * 2);
  Editor.ApplyCharacterFormat([cffSize], f);
  if Editor.CanFocus then Editor.SetFocus;
end;

procedure TMainForm.FontBoxSelect(Sender: TObject);
begin
  ApplyFontName(FontBox.Text);
end;

procedure TMainForm.FontBoxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    ApplyFontName(FontBox.Text);
  end
  else if Key = VK_ESCAPE then
  begin
    Key := 0;
    FBoxesAt := -1;
    if Editor.CanFocus then Editor.SetFocus;
  end;
end;

procedure TMainForm.SizeBoxSelect(Sender: TObject);
begin
  ApplyFontSize(SizeBox.Text);
end;

procedure TMainForm.SizeBoxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    ApplyFontSize(SizeBox.Text);
  end
  else if Key = VK_ESCAPE then
  begin
    Key := 0;
    FBoxesAt := -1;
    if Editor.CanFocus then Editor.SetFocus;
  end;
end;

{ ---- the colours ---- }

{ The three colour buttons are TTyColorToolButtons bound to the colour actions in umain.lfm:
  a click applies the button's colour, the arrow drops its card, a pick applies at once, and the
  button writes its colour into the action before the action runs - no code here. The Format
  and Table menus' Automatic / No ... and More Colors... items act through the same buttons. }

procedure TMainForm.ActTextAutoExecute(Sender: TObject);
begin
  BtnTextColor.SelectedColor := clDefault;
  BtnTextColor.ApplyColor;
end;

procedure TMainForm.ActTextChooseExecute(Sender: TObject);
begin
  BtnTextColor.Palette.ChooseMoreColors;
end;

procedure TMainForm.ActHighlightNoneExecute(Sender: TObject);
begin
  BtnHighlight.SelectedColor := clNone;
  BtnHighlight.ApplyColor;
end;

procedure TMainForm.ActHighlightChooseExecute(Sender: TObject);
begin
  BtnHighlight.Palette.ChooseMoreColors;
end;

{ ---- View ---- }

procedure TMainForm.ShowOptions;
begin
  MnuURL.Checked := Editor.AutoURLDetect;
  MnuReturns.Checked := Editor.WantReturns;
  MnuHideSelection.Checked := Editor.HideSelection;
  if Editor.MaxLength = 0 then MnuLimit.Caption := rsLimitTitle + '...'
  else MnuLimit.Caption := Format(rsLimitCaption, [Editor.MaxLength]);
end;

procedure TMainForm.OptionClick(Sender: TObject);
begin
  if Sender = MnuURL then Editor.AutoURLDetect := not Editor.AutoURLDetect
  else if Sender = MnuReturns then Editor.WantReturns := not Editor.WantReturns
  else if Sender = MnuHideSelection then Editor.HideSelection := not Editor.HideSelection
  else if Sender = MnuBlockClipboard then
    MnuBlockClipboard.Checked := not MnuBlockClipboard.Checked;
  ShowOptions;
  Tell('');
end;

procedure TMainForm.LimitClick(Sender: TObject);
var
  value: string;
  n: Integer;
begin
  value := IntToStr(Editor.MaxLength);
  while TyInputQuery(rsLimitTitle, rsLimitPrompt, value) do
  begin
    if TryStrToInt(Trim(value), n) and (n >= 0) then
    begin
      Editor.MaxLength := n;
      ShowOptions;
      FTableAt := -1;
      ShowTableState;
      Tell('');
      Exit;
    end;
    TyMessageDlg(rsLimitInvalid, mtWarning, [mbOK]);
  end;
end;

procedure TMainForm.CharacterUpdate(Sender: TObject);
var
  st: TTyRichEditActionState;
  a: TAction;
  remove: Boolean;
begin
  a := TAction(Sender);
  st := TTyRichEditActionState.Find(Editor);
  st.Check;
  a.Enabled := st.Readable and not Editor.ReadOnly and not Editor.PlainText and
    not Editor.Loading and not Editor.Incomplete and (Editor.SelLength > 0);
  { A selection containing both kinds clears the flag. This makes an invisible
    note reachable by selecting its neighbours, and allows unlocking a range. }
  if a = ActProtect then
  begin
    remove := a.Enabled and (not (caProtected in st.CharConsistent) or
      Editor.SelAttributes.&Protected);
    if remove then a.Caption := rsUnprotect else a.Caption := rsProtect;
  end
  else
  begin
    remove := a.Enabled and (not (caHidden in st.CharConsistent) or
      Editor.SelAttributes.Hidden);
    if remove then a.Caption := rsReveal else a.Caption := rsHide;
  end;
  a.Checked := remove;
  if not ((a = ActProtect) and remove) then a.Enabled := a.Enabled and st.CanFormatCharacters;
end;

procedure TMainForm.CharacterExecute(Sender: TObject);
var
  a: TAction;
begin
  a := TAction(Sender);
  CharacterUpdate(a);
  if not a.Enabled then Exit;
  try
    if a = ActProtect then Editor.SelAttributes.&Protected := not a.Checked
    else Editor.SelAttributes.Hidden := not a.Checked;
    if (a = ActHideText) and not a.Checked then Tell(rsHiddenHint) else Tell('');
  except
    on E: ETyRichEdit do Tell(E.Message);
  end;
end;

procedure TMainForm.PositionClick(Sender: TObject);
var
  fmt: TTyCharFormat;
begin
  fmt := TyDefaultCharFormat;
  if Sender = MnuRaise then fmt.OffsetHalfPt := 6
  else if Sender = MnuLower then fmt.OffsetHalfPt := -6;
  Editor.ApplyCharacterFormat([cffOffset], fmt);
end;

{ Each hook runs before clipboard access. Blocking must leave the document
  and the clipboard intact. Only the name of the operation is displayed. }
procedure TMainForm.ClipboardStatus(const AOperation: string; var AHandled: Boolean);
begin
  AHandled := MnuBlockClipboard.Checked;
  if AHandled then Tell(rsBlocked) else Tell(AOperation);
end;

procedure TMainForm.EditorCopy(Sender: TObject; var AHandled: Boolean);
begin
  ClipboardStatus(rsCopy, AHandled);
end;

procedure TMainForm.EditorCut(Sender: TObject; var AHandled: Boolean);
begin
  ClipboardStatus(rsCut, AHandled);
end;

procedure TMainForm.EditorPaste(Sender: TObject; var AHandled: Boolean);
begin
  ClipboardStatus(rsPaste, AHandled);
end;

procedure TMainForm.EditorSpellCheck(Sender: TObject; const AWord: string; var AMisspelled: Boolean);
begin
  { Deliberately tiny. A real application can consult its own dictionary here. }
  AMisspelled := SameText(AWord, 'teh') or SameText(AWord, 'recieve') or SameText(AWord, 'adress');
end;

procedure TMainForm.SpellUpdate(Sender: TObject);
begin
  ActSpell.Checked := Assigned(Editor.OnSpellCheck);
end;

procedure TMainForm.SpellExecute(Sender: TObject);
begin
  if Assigned(Editor.OnSpellCheck) then Editor.OnSpellCheck := nil
  else Editor.OnSpellCheck := @EditorSpellCheck;
end;

procedure TMainForm.ActPrintExecute(Sender: TObject);
begin
  try
    FPrinter.Title := ExtractFileName(Editor.SourceFile);
    if FPrinter.Title = '' then FPrinter.Title := rsUntitled;
    if Sender = ActPrinterSetup then FPrinter.PrinterSetup
    else if Sender = ActPageSetup then FPrinter.PageSetup
    else if Sender = ActPrintPreview then
    begin
      if FPrinter.Preview then Tell(rsPrinted);
    end
    else if FPrinter.Print then Tell(rsPrinted);
  except
    on E: Exception do TyMessageDlg(Format(rsPrintFailed, [E.Message]), mtError, [mbOK]);
  end;
end;

{ Use the combo's themed ink in the field and in selected and unselected rows. }
procedure TMainForm.DrawLineStyle(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
var
  x, y, last, px, dash, gap: Integer;
  labelText: string;
  oldBrush: TBrushStyle;
begin
  if (Index < 0) or (Index > High(LineStyles)) then Exit;
  px := Max(1, (ARect.Bottom - ARect.Top) div 16);
  x := ARect.Left + 4;
  y := (ARect.Top + ARect.Bottom) div 2;
  last := x + (ARect.Right - ARect.Left) div 3;
  if BtnBorderColor.SelectedColor = clDefault then ACanvas.Pen.Color := ACanvas.Font.Color
  else ACanvas.Pen.Color := BtnBorderColor.SelectedColor;
  ACanvas.Pen.Width := px;
  case LineStyles[Index] of
    rbsSingle: ACanvas.Line(x, y, last, y);
    rbsDouble:
      begin
        ACanvas.Line(x, y - 2 * px, last, y - 2 * px);
        ACanvas.Line(x, y + 2 * px, last, y + 2 * px);
      end;
    rbsDashed, rbsDotted:
      begin
        if LineStyles[Index] = rbsDashed then dash := 6 * px else dash := px;
        gap := 3 * px;
        while x < last do
        begin
          ACanvas.Line(x, y, Min(x + dash, last), y);
          Inc(x, dash + gap);
        end;
      end;
  end;
  labelText := LineStyleBox.Items[Index];
  oldBrush := ACanvas.Brush.Style;
  ACanvas.Brush.Style := bsClear;
  ACanvas.TextOut(last + 7 * px, y - ACanvas.TextHeight(labelText) div 2, labelText);
  ACanvas.Brush.Style := oldBrush;
end;

procedure TMainForm.BorderColorPicked(Sender: TObject; AColor: TColor);
begin
  LineStyleBox.Invalidate;
  LineStyleSelect(Sender);
end;

procedure TMainForm.LineStyleSelect(Sender: TObject);
begin
  Tell(Format(rsStyleHint, [LineStyleBox.Text]));
  if Visible and Editor.CanFocus then Editor.SetFocus;
end;

procedure TMainForm.ActReadOnlyExecute(Sender: TObject);
begin
  Editor.ReadOnly := not Editor.ReadOnly;
end;

procedure TMainForm.ActReadOnlyUpdate(Sender: TObject);
begin
  ActReadOnly.Checked := Editor.ReadOnly;
end;

procedure TMainForm.ActPlainTextExecute(Sender: TObject);
begin
  // the document's state: a plain text document is saved as text, a paste takes text only
  Editor.PlainText := not Editor.PlainText;
end;

procedure TMainForm.ActPlainTextUpdate(Sender: TObject);
begin
  ActPlainText.Checked := Editor.PlainText;
end;

procedure TMainForm.ActShowRulerExecute(Sender: TObject);
begin
  Ruler.Visible := not Ruler.Visible;
end;

procedure TMainForm.ActShowRulerUpdate(Sender: TObject);
begin
  ActShowRuler.Checked := Ruler.Visible;
end;

{ The context menu: a new link where one may be made, the link's own items in a link, the
  table's commands only when the caret is in a table (each enabled by its action, as on the
  tool bar). }
procedure TMainForm.PopEditorPopup(Sender: TObject);
var
  t, inLink, newLink: Boolean;
begin
  inLink := Editor.CanEditLink;
  newLink := not inLink and Editor.CanInsertLink;
  PopSepLink.Visible := inLink or newLink;
  PopInsertLink.Visible := newLink;
  PopEditLink.Visible := inLink;
  PopRemoveLink.Visible := inLink;
  t := Editor.InTable;
  PopSepTable.Visible := t;
  PopTblSelect.Visible := t;
  PopTblInsert.Visible := t;
  PopTblDelete.Visible := t;
  PopTblCellAlign.Visible := t;
  PopTblAutoFit.Visible := t;
  PopMergeCells.Visible := t;
  PopSplitCell.Visible := t;
  PopTableProperties.Visible := t;
end;

{ ---- the table ---- }

{ A preset from the borders drop-down or the Borders menu: the drop-down's button keeps it, so
  a click on the button gives the same lines again (as Word's). }
procedure TMainForm.BorderBeforeExecute(Sender: TObject; var APreset: TTyRichBorderPreset;
  var ABorder: TTyRichBorder; var AAllow: Boolean);
begin
  if APreset <> rbpNone then
  begin
    if LineStyleBox.ItemIndex >= 0 then ABorder.Style := LineStyles[LineStyleBox.ItemIndex];
    ABorder.Color := BtnBorderColor.SelectedColor;
  end;
  if BtnBorders.Action <> Sender then
  begin
    BtnBorders.Action := TBasicAction(Sender);
    BtnBorders.GlyphName := BorderGlyphs.Names[Ord(APreset)];
  end;
end;

procedure TMainForm.ActShadingNoneExecute(Sender: TObject);
begin
  BtnShading.SelectedColor := clNone;
  BtnShading.ApplyColor;
end;

procedure TMainForm.ActShadingNoneUpdate(Sender: TObject);
var
  st: TTyRichEditActionState;
begin
  st := TTyRichEditActionState.Find(Editor);
  st.Check;
  TAction(Sender).Enabled := st.CanFormatCells;
end;

procedure TMainForm.ActShadingChooseExecute(Sender: TObject);
begin
  BtnShading.Palette.ChooseMoreColors;
end;

{ Table Properties: the example's form (utableform) asks; what it names as changed - the lines
  too - is applied by the action as one undo step (nothing changed: nothing). }
procedure TMainForm.TablePropertiesBeforeExecute(Sender: TObject;
  var AProps: TTyRichTableProperties; var AAllow: Boolean);
begin
  AAllow := AskTableProperties(Editor, AProps);
end;

{ ---- links, bookmarks, pictures ---- }

{ The link action asks here (a new link, or the one at the caret to change): the link form. }
procedure TMainForm.ActInsertLinkGetLink(Sender: TObject; var AURL, AText: string;
  var AAllow: Boolean);
begin
  AAllow := AskLink(Editor, AURL, AText);
end;

{ Edit Link: the link action on the link at the caret (it changes the one it stands in). }
procedure TMainForm.ActEditLinkExecute(Sender: TObject);
begin
  ActInsertLink.Execute;
end;

{ From the record the rich edit's actions read: no query of the control per idle round. }
procedure TMainForm.ActEditLinkUpdate(Sender: TObject);
var
  st: TTyRichEditActionState;
begin
  st := TTyRichEditActionState.Find(Editor);
  st.Check;
  ActEditLink.Enabled := st.CanEditLink;
end;

procedure TMainForm.ActBookmarksExecute(Sender: TObject);
begin
  ManageBookmarks(Editor);
end;

{ A double click on a picture, or on a block that shows one (an equation): the viewer. Any
  other object, or a picture the control draws as a frame: what a double click does. }
procedure TMainForm.EditorObjectDblClick(Sender: TObject; const AClick: TTyRichObjectClick;
  var AHandled: Boolean);
begin
  if AClick.Button <> mbLeft then Exit;
  AHandled := ViewPicture(AClick.RichObject, rsPicture);
end;

procedure TMainForm.SetSkin(const AName: string);
var
  i: Integer;
begin
  TyDefaultController.ThemeName := AName;
  ApplyThemeEverywhere;
  for i := 0 to MnuSkin.Count - 1 do
    MnuSkin.Items[i].Checked := SameText(MnuSkin.Items[i].Caption, AName);
end;

procedure TMainForm.SkinClick(Sender: TObject);
begin
  SetSkin(TMenuItem(Sender).Caption);
end;

procedure TMainForm.DarkClick(Sender: TObject);
begin
  MnuDark.Checked := not MnuDark.Checked;
  if MnuDark.Checked then TyDefaultController.Mode := 'dark'
  else TyDefaultController.Mode := 'light';
  ApplyThemeEverywhere;
end;

procedure TMainForm.ApplyThemeEverywhere;
var
  i: Integer;
begin
  for i := 0 to Screen.CustomFormCount - 1 do
    if Screen.CustomForms[i] is TTyForm then
    begin
      TTyForm(Screen.CustomForms[i]).ApplyChromeTheme(TyDefaultController);
      // the page's picture is drawn in the accent: the page is built again
      if Screen.CustomForms[i] is TPageForm then TPageForm(Screen.CustomForms[i]).ThemeChanged;
    end;
end;

{ The page made from code (upagesample), shown as a help page and as a home page. }
procedure TMainForm.PageSampleClick(Sender: TObject);
begin
  ShowPageForm;
end;

procedure TMainForm.Tell(const AText: string);
begin
  Status.Panels[0].Text := AText;
end;

procedure TMainForm.ShowCaret;
var
  p: TPoint;
begin
  p := Editor.CaretPos;
  Status.Panels[2].Text := Format(rsLineColumn, [p.Y + 1, p.X + 1]);
end;

procedure TMainForm.ShowZoom;
begin
  Status.Panels[3].Text := Format(rsZoomPercent, [Editor.Zoom]);
end;

procedure TMainForm.ShowTitle;
var
  s: string;
begin
  if (csLoading in ComponentState) or (csDestroying in ComponentState) then Exit;
  if Editor.SourceFile <> '' then s := ExtractFileName(Editor.SourceFile) else s := rsUntitled;
  if Editor.Modified then s := '* ' + s;
  Caption := s + '  · TyWordpad';
  Bar.Caption := Caption;
  MnuReload.Enabled := Editor.SourceFile <> '';
end;

procedure TMainForm.EditorEditRefused(Sender: TObject; const AReason: string);
begin
  // a refusal is the status bar's, never a dialog: the user goes on typing
  Tell(AReason);
end;

procedure TMainForm.EditorLinkClick(Sender: TObject; const AURL: string; AButton: TMouseButton);
begin
  // the address is shown; a place in this document (#name - Word's contents point at its
  // headings) the rich edit goes to itself after this (FollowBookmarkLinks)
  Tell(AURL);
  if AButton <> mbLeft then Exit;
  // a web or mail address: the system's handler; anything else (a file, "file#name") is
  // only shown - the control never opens one, and the example does not either
  if StartsText('http://', AURL) or StartsText('https://', AURL) or StartsText('mailto:', AURL) then
    OpenURL(AURL);
end;

procedure TMainForm.EditorLoadProgress(Sender: TObject; ADone, ATotal: Int64;
  var ACancel: Boolean);
begin
  if (ATotal > 0) and (ADone < ATotal) then Tell(Format(rsLoading, [ADone * 100 div ATotal]))
  else Tell(rsLoaded);
end;

procedure TMainForm.EditorModifiedChange(Sender: TObject);
begin
  ShowTitle;
end;

procedure TMainForm.EditorSelectionChange(Sender: TObject);
begin
  ShowCaret;
end;

procedure TMainForm.EditorZoomChange(Sender: TObject);
begin
  ShowZoom;
end;

procedure TMainForm.FindNotFound(Sender: TObject; const AText: string);
begin
  Tell(Format(rsNotFound, [AText]));
end;

procedure TMainForm.ReplaceReplaced(Sender: TObject; ACount: Integer);
begin
  Tell(Format(rsReplaced, [ACount]));
end;

procedure TMainForm.TableChooseSize(Sender: TObject; var ARows, AColumns: Integer;
  var AInsert: Boolean);
var
  s: string;
  p, r, c: Integer;
begin
  s := Format('%d x %d', [ARows, AColumns]);
  AInsert := TyInputQuery(rsTableTitle, rsTablePrompt, s);
  if not AInsert then Exit;
  s := LowerCase(StringReplace(s, ' ', '', [rfReplaceAll]));
  p := Pos('x', s);
  if (p > 0) and TryStrToInt(Copy(s, 1, p - 1), r) and TryStrToInt(Copy(s, p + 1, MaxInt), c) then
  begin
    ARows := r;
    AColumns := c;
  end
  else
  begin
    AInsert := False;
    Tell(rsTableBadSize);
  end;
end;

{ Split Cells asks here: the split form, starting from the numbers the action hands over (what a
  merged cell covers, else 2 x 1); for a cell over several rows it takes only numbers that
  divide them. What the control still refuses goes to the status bar (EditorEditRefused). }
procedure TMainForm.SplitChooseSize(Sender: TObject; ACellColumns, ACellRows: Integer;
  var AColumns, ARows: Integer; var ASplit: Boolean);
begin
  ASplit := AskSplit(ACellRows, AColumns, ARows);
end;

function TMainForm.MaySetAside: Boolean;
begin
  Result := True;
  if FWriting then Exit(False);
  if not Editor.Modified then Exit;
  case TyMessageDlg(rsSaveChanges, mtConfirmation, [mbYes, mbNo, mbCancel]) of
    mrYes:
      begin
        FExported := False;
        ActSaveExecute(nil);
        Result := not Editor.Modified;
        // an export to Markdown or HTML leaves the document unsaved: say why it stays open
        if not Result and FExported then TyMessageDlg(rsStillUnsaved, mtInformation, [mbOK]);
      end;
    mrNo: Result := True;
  else
    Result := False;
  end;
end;

{ A logoff or shutdown asks the application, not its forms (no CloseQuery runs): keep the
  preferences and the unsaved changes (a recovery copy, offered at the next start). }
procedure TMainForm.AppQueryEndSession(var Cancel: Boolean);
begin
  if FWriting then
  begin
    Cancel := True;  // a save is running: let it finish first
    Exit;
  end;
  SavePreferences;
  Cancel := not FSession.EndSession(Editor, Editor.SourceFile, FTimer.Enabled, @AskUser);
end;

function TMainForm.AskUser(const AQuestion: string; ADefaultYes: Boolean): Boolean;
var
  button: TMsgDlgBtn;
begin
  if ADefaultYes then button := mbYes else button := mbNo;
  Result := TyMessageDlg(AQuestion, mtWarning, [mbYes, mbNo], 0, button) = mrYes;
end;

procedure TMainForm.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // a close of the session end just answered (Cocoa closes the main form after it, within
  // seconds): no second question, and the recovery copy stays for the next start; a later
  // close (the system cancelled the end) asks as any close does
  if FSession.CloseFollowsEnd then
  begin
    CanClose := True;
    FTimer.Enabled := False;
    Exit;
  end;
  CanClose := MaySetAside;
  if CanClose then
  begin
    SavePreferences;
    FTimer.Enabled := False;
    FSession.Discard;
    // (the user has settled the document: an open queued before must not ask again)
    FQueued := False;
    Application.RemoveAsyncCalls(Self);
  end;
end;

procedure TMainForm.ActNewExecute(Sender: TObject);
begin
  if not MaySetAside then Exit;
  Editor.Clear;
  Editor.PlainText := False;
  NewSession('');
  Tell('');
  ShowTitle;
end;

procedure TMainForm.ActOpenExecute(Sender: TObject);
begin
  if not DlgOpen.Execute then Exit;
  if not MaySetAside then Exit;
  OpenFile(DlgOpen.FileName, TyRichFormatOfFilterIndex(False, DlgOpen.FilterIndex));
end;

procedure TMainForm.OpenFile(const AFileName: string; const AFormatName: string);
var
  rev: string;
begin
  try
    rev := FileRevision(AFileName);
    if AFormatName = '' then Editor.LoadFromFile(AFileName)
    else Editor.LoadFromFile(AFileName, AFormatName);
    NewSession(rev);
    RememberFile;
  except
    on E: Exception do TyMessageDlg(Format(rsOpenFailed, [E.Message]), mtError, [mbOK]);
  end;
  ShowTitle;
end;

function TMainForm.OpenBlocked: Boolean;
begin
  // (a close the user cancels leaves every flag as it was: drops go on working)
  Result := Application.Terminated or (csDestroying in ComponentState) or
    (Application.ModalLevel > 0) or not Enabled;
end;

procedure TMainForm.QueueOpen(const AFileName: string);
begin
  // (while the question of an open is on screen, a further drop is not taken)
  if FOpening or OpenBlocked then Exit;
  FQueuedFile := ExpandFileName(AFileName);
  if FQueued then Exit;
  FQueued := True;
  Application.QueueAsyncCall(@RunQueuedOpen, 0);
end;

procedure TMainForm.RunQueuedOpen(AData: PtrInt);
begin
  FQueued := False;
  if OpenBlocked then Exit;
  FOpening := True;
  try
    if MaySetAside then OpenFile(FQueuedFile);
  finally
    FOpening := False;
  end;
end;

function TMainForm.IsDocumentName(const AName: string): Boolean;
var
  parts, patterns: TStringArray;
  ext, p: string;
  i: Integer;
begin
  Result := False;
  ext := LowerCase(ExtractFileExt(AName));
  if ext = '' then Exit;
  // every group of the Open dialog's filter ('text|patterns|text|patterns...') but the
  // catch-all ones, so a translation may put the groups in another order
  parts := SplitString(DlgOpen.Filter, '|');
  i := 1;
  while i < Length(parts) do
  begin
    patterns := parts[i].Split([';']);
    for p in patterns do
      if (Copy(p, 1, 2) = '*.') and (p <> '*.*') and (LowerCase(Copy(p, 2, MaxInt)) = ext) then
        Exit(True);
    Inc(i, 2);
  end;
end;

function TMainForm.FirstDocument(const AFiles: array of string): string;
var
  i: Integer;
begin
  for i := 0 to High(AFiles) do
    if IsDocumentName(AFiles[i]) and FileExists(AFiles[i]) then Exit(AFiles[i]);
  Result := '';
end;

procedure TMainForm.FormDropFiles(Sender: TObject; const FileNames: array of string);
var
  doc: string;
begin
  doc := FirstDocument(FileNames);
  if doc <> '' then QueueOpen(doc);
end;

procedure TMainForm.EditorDropFiles(Sender: TObject; const AFileNames: array of string;
  var AHandled: Boolean);
begin
  // a document is the example's to open; pictures stay the rich edit's (it inserts them)
  if (Length(AFileNames) = 0) or not IsDocumentName(AFileNames[0]) then Exit;
  AHandled := True;
  FormDropFiles(Sender, AFileNames);
end;

procedure TMainForm.ActSaveExecute(Sender: TObject);
begin
  if (Editor.SourceFile = '') or ((Editor.SourceFormatName = 'text') and not Editor.PlainText) then
    SaveAs
  else
    WriteFile(Editor.SourceFile, Editor.SourceFormatName, False);
end;

procedure TMainForm.ExportClick(Sender: TObject);
begin
  SaveAs(True);
end;

function TMainForm.WriteFile(const APath, AFormat: string; ACopy: Boolean): Boolean;
var
  original, lossy: Boolean;
  rev: string;
  response: TModalResult;
begin
  Result := False;
  if FWriting then Exit;
  original := (Editor.SourceFile <> '') and SameFileName(ExpandFileName(APath), Editor.SourceFile);
  lossy := WordpadSaveIsLossy(AFormat, Editor.PlainText, Editor.SourceFile,
    Editor.SourceFormatName);
  if lossy then
  begin
    if WordpadLossyQuestion(original, ACopy, Editor.SourceFormatName, AFormat) = wlqSaveAnyway then
    begin
      response := TyMessageDlg(rsLossy + LineEnding + rsLossySave, mtWarning, [mbYes, mbNo, mbCancel], 0, mbNo);
      if response = mrNo then Exit(SaveAs);
      if response <> mrYes then Exit;
    end
    else
    begin
      if TyMessageDlg(rsLossy + LineEnding + rsAsCopy, mtWarning, [mbYes, mbNo]) <> mrYes then Exit;
      ACopy := True;
    end;
  end;
  if original and ACopy then
  begin
    TyMessageDlg(rsDifferentName, mtWarning, [mbOK]);
    Exit;
  end;
  try
    rev := FileRevision(APath);
    if original and (rev <> FRevision) then
    begin
      response := TyMessageDlg(Format(rsChanged, [APath]) + LineEnding +
        rsOverwriteWarning, mtWarning, [mbYes, mbNo, mbCancel], 0, mbCancel);
      if response = mrYes then Exit(SaveAs);
      if response <> mrNo then Exit;
      if TyMessageDlg(rsConfirmReplace, mtWarning, [mbYes, mbNo], 0, mbNo) <> mrYes then Exit;
    end;
    FSession.ExpectTarget(APath, rev);
    FWriting := True;
    try
      if ACopy then
      begin
        Editor.ExportToFile(APath, AFormat, @FSession.CheckTarget);
        FExported := True;
        Tell(Format(rsExported, [APath]));
      end
      else
      begin
        Editor.SaveToFile(APath, AFormat, @FSession.CheckTarget);
        // The new RTF should be immediately editable with the formatting tools.
        if AFormat = 'rtf' then Editor.PlainText := False;
        // A successful write stays successful even if the target vanishes
        // or becomes unreadable before we can establish the next baseline.
        NewSession('?');
        try
          rev := FileRevision(APath);
          if rev <> '' then FRevision := rev;
        except
          on E: EStreamError do ; // force the conflict prompt on the next save
        end;
        RememberFile;
        Tell(Format(rsSaved, [APath]));
      end;
      Result := True;
    finally
      FWriting := False;
    end;
  except
    on E: Exception do
      if TyMessageDlg(Format(rsSaveFailed, [E.Message]) + LineEnding + rsSaveProblem,
        mtError, [mbYes, mbNo]) = mrYes then Result := SaveAs(ACopy);
  end;
  ShowTitle;
end;

procedure TMainForm.ActSaveAsExecute(Sender: TObject);
begin
  SaveAs;
end;

{ The dialog resolves a bare name before checking whether it already exists.
  Give it the selected format's first extension, including for a change of
  file type while the dialog is open. Keep explicitly typed extensions. }
procedure TMainForm.SaveTypeChange(Sender: TObject);
var
  parts: TStringArray;
  i: Integer;
  mask: string;
begin
  FSaveTypePicked := Sender = DlgSave;
  parts := SplitString(DlgSave.Filter, '|');
  i := 2 * DlgSave.FilterIndex - 1;
  DlgSave.DefaultExt := '';
  if (i >= 0) and (i < Length(parts)) then
  begin
    mask := ExtractDelimited(1, parts[i], [';']);
    if Copy(mask, 1, 2) = '*.' then DlgSave.DefaultExt := Copy(mask, 2, MaxInt);
  end;
  if (Sender = DlgSave) and (Screen.ActiveCustomForm is TTyFileDialogForm) then
    TTyFileDialogForm(Screen.ActiveCustomForm).DefaultExt := DlgSave.DefaultExt;
end;

function TMainForm.SaveAs(ACopy: Boolean): Boolean;
var
  fmt, ext, fromExt, docName: string;
  handler: TTyRichFormatHandlerClass;
begin
  Result := False;
  if ACopy then DlgSave.Title := rsCopyTitle else DlgSave.Title := rsSaveTitle;
  if Editor.PlainText and ((Editor.SourceFormatName = 'text') or (Editor.SourceFile = '')) then
    DlgSave.FilterIndex := 2
  else DlgSave.FilterIndex := 1;
  SaveTypeChange(nil);
  docName := Editor.SourceFile;
  if docName <> '' then
  begin
    docName := ChangeFileExt(docName, '');
    if ACopy then docName := docName + '-copy';
    // A bare seed lets the dialog follow the selected type as the user changes it.
    if ExtractFileExt(docName) <> '' then docName := docName + '.' + DlgSave.DefaultExt;
  end;
  DlgSave.FileName := docName;
  if not DlgSave.Execute then Exit;
  fmt := TyRichFormatOfFilterIndex(True, DlgSave.FilterIndex);
  ext := ExtractFileExt(DlgSave.FileName);
  handler := TyRichFormatForSave(DlgSave.FileName);
  fromExt := '';
  if handler <> nil then fromExt := handler.Name
  else if SameText(ext, '.rtf') then fromExt := 'rtf'
  else if SameText(ext, '.txt') then fromExt := 'text';
  if (fromExt <> '') and (fromExt <> fmt) then
  begin
    if not FSaveTypePicked or (fmt = '') then fmt := fromExt
    else if TyMessageDlg(Format(rsDifferentFormat, [fmt]), mtWarning, [mbYes, mbNo], 0, mbNo) <> mrYes then Exit;
  end;
  if fmt = '' then fmt := 'rtf';
  Result := WriteFile(DlgSave.FileName, fmt, ACopy);
end;

procedure TMainForm.ActExitExecute(Sender: TObject);
begin
  Close;
end;

function TMainForm.SamplePath(const AFileName: string): string;
var
  dir: string;
  i: Integer;
begin
  // A build directory may contain only some samples. Look for this file up the tree.
  Result := 'samples' + PathDelim + AFileName;
  dir := ExtractFilePath(ExpandFileName(ParamStr(0)));
  for i := 1 to 8 do
  begin
    if FileExists(dir + Result) then Exit(dir + Result);
    dir := ExtractFilePath(ExcludeTrailingPathDelimiter(dir));
    if dir = '' then Break;
  end;
end;

procedure TMainForm.SampleClick(Sender: TObject);
var
  sample, fmt: string;
  f: TFileStream;
begin
  if not MaySetAside then Exit;
  if Sender = ActFeatures then
  begin
    ShowFeatureSample(Editor);
    NewSession('');
    Tell(rsSampleReady);
    ShowTitle;
    Exit;
  end;
  if Sender = MnuSampleTable then
  begin
    // made with the builder (utablesample): a new document, no file behind it
    ShowTableSample(Editor);
    NewSession('');
    Tell('');
    ShowTitle;
    Exit;
  end;
  fmt := 'rtf';
  if Sender = MnuSampleFormats then sample := 'wp-styles.rtf'
  else if Sender = MnuSamplePictures then sample := 're-zh-picture.rtf'
  else if Sender = MnuSampleToc then sample := 'word-toc.rtf'
  else if Sender = MnuSampleMarkdown then
  begin
    sample := 'tea.md';
    fmt := TMarkdownFormat.Name;
  end
  else if Sender = MnuSampleHTML then
  begin
    sample := 'tea.html';
    fmt := THTMLFormat.Name;
  end
  else Exit;
  try
    // read from a stream: the sample is not the document's file, so Save asks for a name
    f := TFileStream.Create(SamplePath(sample), fmOpenRead or fmShareDenyWrite);
    try
      Editor.LoadFromStream(f, fmt);
    finally
      f.Free;
    end;
    NewSession('');
    Tell(sample);
  except
    on E: Exception do TyMessageDlg(Format(rsOpenFailed, [E.Message]), mtError, [mbOK]);
  end;
  ShowTitle;
end;

procedure TMainForm.WrapClick(Sender: TObject);
begin
  TMenuItem(Sender).Checked := True;
  if Sender = MnuWrapPage then Editor.WrapMode := rwmPage
  else if Sender = MnuWrapNone then Editor.WrapMode := rwmNone
  else Editor.WrapMode := rwmWindow;
end;

initialization
  TyRegisterRichFormat(TMarkdownFormat);
  TyRegisterRichFormat(THTMLFormat);
finalization
  TyUnregisterRichFormat(THTMLFormat);
  TyUnregisterRichFormat(TMarkdownFormat);
end.
