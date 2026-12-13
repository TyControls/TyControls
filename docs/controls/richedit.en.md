# TTyRichEdit — rich text editing

[中文](richedit.md)

## 1. What it is, and what it is not

`TTyRichEdit` is a rich text editor that draws itself; it can also be used only to show a document. It reads and writes RTF and plain text, edits formatted text, paragraphs, lists, tables and pictures, and follows the theme and the skin (by default as a white-paper "document look", or as a theme look; see §6.1, it holds for every rich edit, the editor too). It uses no rich text control of the platform, so it looks and works the same on Windows, macOS and Linux (GTK2, GTK3, Qt5, Qt6).

What it does not do:

- **Continuous editing.** The editor has no paginated view, headers or footers. The `tyControls.Print.RichEdit.Preview` unit in the main package provides print preview. Text wraps at the window's width, at the document's paper width and margins (`WrapMode = rwmPage`, WordPad's "wrap to ruler"), or not at all.
- **The application supplies the spelling dictionary.** `OnSpellCheck` lets it mark misspellings for the control to underline (§2.1).
- **Fields are read-only.** Links, a table of contents, page numbers and cross references show the result the file stores, as ordinary text and paragraphs. The control does not recalculate them, and the text of a result cannot be changed (select the whole field to delete it). A change there is refused, and the reason comes through `OnEditRefused`.
- **Right-to-left text is not laid out.** A paragraph's right-to-left flag is read and written back, but the paragraph is still laid out from the left.
- What the control does not understand in a file (comments, footnotes, tracked changes, equations, shapes, embedded objects ...) is not lost: it is kept as hidden content or as one object and written back as it was.

Unit `tyControls.RichEdit`; on the component palette, page `TyControls Edits`, are `TTyRichEdit` and its ruler `TTyRichEditRuler`. The theme's type key is `TyRichEdit` (a rule it does not set comes from `TyMemo`).

```pascal
uses tyControls.RichEdit, tyControls.RichEdit.Ruler, tyControls.RichEdit.Actions;
```

The smallest use:

```pascal
RichEdit1.LoadFromFile('notes.rtf');    // RTF or text: the file decides
RichEdit1.SelStart := 0;
RichEdit1.SelLength := 5;
RichEdit1.SelAttributes.Bold := True;   // one undo step
RichEdit1.SaveToFile('notes.rtf');
```

**TyWordpad** is the RichEdit example. Build `examples/classic/richedit/TyWordpad.lpi` like the other examples. Open a document by dropping it on the window or running `TyWordpad.exe file.rtf`. Dropping an image inserts it at the drop position. The menus, toolbars and context menu use the actions in §4. The examples in File → Samples include tables, pictures, a Word table of contents, Markdown, HTML and the page built with the document builder (§5–6).

- **Open recent** remembers up to ten paths. The menu can clear the list. Disable history under Settings to stop recording paths.
- **Save** checks the file before writing and again before replacing it. If another program changed or removed the file, save under a new name, explicitly replace it, or cancel. File → Reload from disk reads the current version after asking about unsaved edits.
- **Export a copy** keeps the working file and its unsaved edits. Rich documents default to RTF. Conversion to a less expressive format can drop details. Saving an opened Markdown or HTML file in place requires confirmation.
- **Recovery** saves a private RTF copy of changed documents every minute by default. Settings offers one, three or five minutes, or Off. After an abnormal exit, start without a file to see the recovery prompt, or choose File → Recover a draft. Restored documents open as unsaved copies. Other running instances retain their own drafts.
- **Preferences** include window bounds, zoom, wrap, ruler, theme and print margins. Settings and recovery copies live in the per-user application directory (`%LOCALAPPDATA%\TyWordpad` on Windows). Drafts contain document data.
- **Windows file associations** are opt-in under Settings → File associations. After confirmation the program adds itself to the current user's application list and opens Windows Settings. Choose each default there. The same submenu removes the registration. Startup never registers the application or asks about associations.

Start with `TyWordpad.exe --defaults` to ignore what earlier runs saved: the default settings, no recent files, no recovery copy offered, and nothing written for the next run (the gallery pictures are taken this way). Unsaved changes survive a logoff or shutdown as a recovery copy, offered at the next start; with recovery turned off TyWordpad keeps the copy and then asks whether to let the logoff go on (No cancels it). The LCL reports a logoff on Windows, Qt and Cocoa; on GTK2 and GTK3 it does not, so there only the timed recovery copies help.

Start with `TyWordpad.exe --demo` or choose **File → Samples → Editing and borders** to open an editable sample. Select the highlighted text and click the lock to unlock it. Select both brackets and click the eye to reveal the note. Use **Format → Character position** to raise or lower text. **Settings** controls typing and automatic links. Under File → Samples you can enable clipboard blocking and spelling marks for the three demonstration words `teh`, `recieve` and `adress`. Both switches start off.

Select cells and choose a line style on the first toolbar. Pick a color with the pen beside it, check the preview, then use the borders button to choose the edges. The toolbar remembers the style, color and edges. File offers Printer Setup, Page Setup, Print Preview (Ctrl+F2) and Print (Ctrl+P).

## 2. Two layers of API

### 2.1 Delphi's shape (and RichMemo's methods)

Most code written for Delphi's `TRichEdit` or Lazarus' RichMemo compiles as it is:

- Text and selection: `Lines`, `Text`, `SelStart`, `SelLength`, `SelText`, `CaretPos`, `SelectAll`, `Clear`. Positions count characters (Unicode code points), a paragraph's end is one character, the type is `TTyRichPos` (`Int64`).
- Formats: `SelAttributes` (the selection's character format), `DefAttributes` (what text without a format of its own is shown in), `Paragraph` (the format of the paragraphs the selection touches), and RichMemo's `SetTextAttributes`, `GetTextAttributes`, `SetRangeParams`, `SetParaAlignment`, `SetParaMetric`, `SetParaNumbering`, `GetParaRange`, `SetParaTabs`. A range equal to the selection follows the selection's rule - selected cells are formatted cell by cell, and when one end of the selection is outside a table the rows it shows selected are formatted whole - while any other range is taken as it is. When read, `ConsistentAttributes` says which attributes the whole selection shares. Beyond Delphi's: `SelAttributes.SizeF` (half points), `Paragraph.ListLevel`, `ListStart` and `BulletText` (a list's level, start and bullet), `SetTab` with an alignment and a leader (a dot leader for a contents line), `LineSpacingMultiple` (any multiple: 1.08, 3), `SpaceBefore` / `SpaceAfter`, `Shading` (a paragraph's ground); and on the control `ApplyParagraphSpacing` (the user's space before and after), `SetPageSetup` (the paper's width and margins), `SetDefaultFormats` and `DocumentColor` (the document's own ground). A list's start: a number written to `Paragraph.NumberingStart` (`ListStart`) makes the selection's first list item begin a new list at that number and its other items go on from it; 0 makes them go on again, and 0 read means the item goes on from the one before it.
- Find and replace: `FindText`, RichMemo's `Search`, and the control's own `FindNext` and `ReplaceAll`, with `FindNextAsync` and `ReplaceAllAsync` running in the background.
- Files: `LoadFromFile`, `LoadFromStream`, `SaveToFile`, `SaveToStream`, `PlainText`.
- The rest: `Zoom`, `ReadOnly`, `Modified`, `Undo`, `Redo`, `CanUndo`, `CanPaste`, the clipboard methods.

Units: the character and paragraph members (sizes, indents, spacing, tab stops) are in points, as Delphi's; the page and table geometry (`SetPageSetup`, the builder's `PageSetup` and `Table` widths, `Document.Settings`) is in twips, 1440 an inch, as the file has it.

Each write of this layer is one command of the document, so one undo step. It is the program's layer: `ReadOnly` stops the user, not these calls. A write while the document loads or is being saved raises `ETyRichEdit`.

What compiles but does something else than in Delphi or RichMemo is listed item by item in the last section of [LCL differences](../lcl-differences.en.md). The ones met most:

- positions are characters, not UTF-16 units, and a line break counts one;
- `Lines` is not published: a form file holds no content;
- `Text :=`, `Clear` and a load clear the undo history;
- sizes and indents are in points, as in Delphi; inside they are twips (1/20 point).

#### Input, selection and character attributes

`MaxLength` defaults to 0 (unlimited). Each Unicode code point, paragraph separator, object or field mark counts as one document position. Typing, pasting and dropping check the length after replacing the selection. An over-limit edit is refused as a whole, preserving the selection and undo history. Lowering the limit keeps existing content and still allows shortening it. Loading, assigning `Lines` or `SelText` from code, undo and redo are unrestricted.

`WantReturns` defaults to True. Turn it off to leave Enter and Shift+Enter to the form. Ctrl+Enter still starts a new paragraph, as in the VCL and LCL memo. With WantReturns True, Enter starts a paragraph and Shift+Enter a line, while Ctrl+Enter is left to the form (a default button, for example), unlike the native memo. `HideSelection` defaults to False. When enabled, it hides the highlight on focus loss and keeps the range selected. `AutoURLDetect` defaults to False. Enable it to convert a typed `http://`, `https://`, `ftp://` or `www.` address into a rich text link (§7) on space, tab or a line or paragraph break. Common Chinese punctuation and trailing ASCII punctuation stay outside the link. One undo removes the delimiter and the conversion together.

```pascal
RichEdit1.SelAttributes.&Protected := True;
RichEdit1.SelAttributes.Hidden := True;
RichEdit1.SelAttributes.Offset := 60;
```

Set these independently. `ConsistentAttributes` reports `caProtected`, `caHidden` and `caOffset`. Users can copy protected text. Edits to it are refused and Replace All skips it. Clear `SelAttributes.&Protected` from code to allow editing again. To allow single user edits, handle `OnProtectChange(Sender: TObject; AStart, ALength: TTyRichPos; var AAllow: Boolean)`. When a user's edit would change protected text, the control asks once before refusing it. This covers typing, deleting, pasting, cutting, dropping and an input method's commit. `AStart` and `ALength` give the stretch the edit changes; a length of 0 is an insertion at `AStart`. Set `AAllow` to True to let that one edit through. It is still one undo step, the rest of the text stays protected, and text typed inside a protected run is protected too. Assigning `SelText` or `Lines` from code, undo, redo and formatting never ask. Without a handler, every such edit is refused. One action asks once: for a drag-move, the question covers the moved (source) stretch, and the drop position is not asked again. When the text is dragged into another rich edit, the source control asks before the target takes anything; if the handler refuses, both controls stay as they were and the drop reports no move. The automatic link conversion (`AutoURLDetect`) never asks: an address that touches protected text is left unconverted, and the typed character is handled as usual. The handler may run in the middle of a user command (a move, a table action), so it must not edit the document; if it does, the edit is refused. Hidden text takes no space but remains addressable, copyable and saved. Do not use it to redact sensitive data. `Offset` is in twips (1/20 pt), rounded to the nearest RTF half-point. A value of 60 raises text by 3 pt, a negative value lowers it, and the font size stays the same. The RTF words are `\protect`, `\v`, `\upN` and `\dnN`.

**Protected ranges in other editors.** The control preserves `\protect` when saving and loading RTF. In a round trip through Word 16.0, saving as RTF removed this marker, leaving the text editable. Applications that require protection should keep the ranges separately and reapply them after loading.

#### Clipboard, spelling and printing

`OnCopy`, `OnCut` and `OnPaste` run before the default action. All three take `(Sender: TObject; var AHandled: Boolean)`. Set `AHandled` to True to take over the operation, including any change to the selection. Calling the same operation from its handler runs the control's default without firing the event again. Any other operation still fires its own event. For example, to paste plain text only:

```pascal
procedure TForm1.RichEdit1Paste(Sender: TObject; var AHandled: Boolean);
begin
  AHandled := True;
  RichEdit1.PasteFromClipboard(rpaText);
end;
```

`OnSpellCheck(Sender: TObject; const AWord: string; var AMisspelled: Boolean)` checks words on the line being painted. Supply your own dictionary and set the flag for a wavy underline. Only answer the query during painting. The marks stay out of undo, RTF and print. Words are split by a spelling rule. An apostrophe (`'` or `’`) between two letters stays in the word, so `isn't` and `I’m` are one word each. The joiners U+200C (ZWNJ, common in Persian) and U+200D, U+2060, the middle dot U+00B7 (Catalan `col·lecció`) and the soft hyphen U+00AD count as part of a word. Scripts written without spaces, such as Chinese, Japanese and Korean, are split at their punctuation, which is left out: `你好，世界。` gives `你好` and `世界`. Double-click selection and whole-word find keep their own rule. Call `SpellingChanged` after a dictionary change to repaint and ask again. If the handler raises, the paint finishes without marks, and the control reports the exception once through `Application.HandleException` from a queued call after the paint. It then stops asking until you call `SpellingChanged` or assign the event again. The theme token `--richedit-spelling` (default `var(--danger)`) colours the marks in both looks.

For page setup, preview and printing, drop a `TTyRichEditPrinter` (TyControls Dialogs page of the palette, next to the print dialogs) on the form and set its `RichEdit`. The menu commands then share its settings. Created in code, it needs the main package's `tyControls.Print.RichEdit.Preview` unit in `uses`.

```pascal
// RichEditPrinter1 dropped on the form, RichEdit = RichEdit1 in the Object Inspector.
procedure TForm1.PreviewClick(Sender: TObject);
begin
  RichEditPrinter1.Title := 'Document title';
  RichEditPrinter1.Preview;
end;
```

- The Object Inspector sets `MarginLeft`, `MarginTop`, `MarginRight`, `MarginBottom` and `Units`, as the page setup dialog has them: 2540 hundredths of a millimetre (25.4 mm) each by default. The margins are numbers in `Units`. Changing `Units` does not convert them, so set the margins after it. With `DocumentMargins` (the default) the left and right margins are the document's own, read each time, so a document loaded later brings its margins. Setting `MarginLeft` or `MarginRight` (through the component, `PageDialog` or `PageSetup`) turns `DocumentMargins` off. Margins belong to the printer component and leave the RTF unchanged. The device's unprintable border is the least margin.
- `PrinterSetup` selects the printer, paper, tray and orientation. A paper the driver gives no size for (a roll) prints on the document's paper.
- `Preview` offers fit page, fit width, zoom, page entry, Page Up / Page Down and Esc. The wheel turns pages in fit-page mode. Ctrl+wheel zooms. Changing paper, orientation or margins repaginates. Without a printer the preview uses the document's paper size.
- `Print` says at once when no printer is installed. It opens the print dialog for all pages, the current page, a range or a selection. The current page follows the caret when printing directly and the displayed page when printing from preview, found again when the dialog changed the paper. The selection keeps its formatting and paginates separately. When the driver cannot make copies, the job sends each copy, collated or not as the print dialog says. Both `Preview` and `Print` return True only after sending a job.
- Counting the pages and printing show a progress window with Cancel once they take longer than half a second. Cancel while counting prints nothing. Cancel while printing aborts the job between pages. Override the virtual `Progress` to show progress your own way.
- `OnDrawPage(Sender; ACanvas; const ASheet; APage, APageCount)` draws on each page after its body: `ACanvas` is the whole sheet (`ASheet.Width` x `ASheet.Height` pixels at `ASheet.PPI`, origin at the paper's top left, the body at `ASheet.Content`). The preview shows what it draws and the printer prints it. Page numbers are the document's, also when a range is printed. A printed selection is numbered by its own pages. The canvas reaches into the device's unprintable border: the preview shows what is drawn there, and the printer clips it. The document's own headers and footers (RTF `\header`, `\footer`) are kept in the file but not printed. Use this event instead.

```pascal
procedure TForm1.RichEditPrinter1DrawPage(Sender: TObject; ACanvas: TCanvas;
  const ASheet: TTyRichPrintSheet; APage, APageCount: Integer);
var
  s: string;
begin
  s := Format('Page %d of %d', [APage, APageCount]);
  ACanvas.Font.Height := -Round(9 * ASheet.PPI / 72);
  ACanvas.Brush.Style := bsClear;
  ACanvas.TextOut((ASheet.Width - ACanvas.TextWidth(s)) div 2,
    ASheet.Content.Bottom + (ASheet.Height - ASheet.Content.Bottom - ACanvas.TextHeight(s)) div 2, s);
end;
```

- Pagination follows the document like a word processor. Every manual page break (RTF `\page`, Ctrl+Enter in Word) starts a new page, as Word prints it. The text after it in the same paragraph starts that page. Two breaks in a row leave an empty page between them. A break that is the document's first thing gives an empty first page, and one that is the document's last thing gives an empty last page. A section break (`\sect`) is a page break unless the section after it is continuous (`\sbknone`). A paragraph with "page break before" (`\pagebb`) starts a page. A "keep with next" paragraph (`\keepn`) moves to the next page when it, the keep-with-next paragraphs right after it and the first line of the paragraph after those do not fit. A "keep lines together" paragraph (`\keep`) moves whole when it fits on one page. "Page break before" and the keep rules never make an empty page: `\pagebb` on the first paragraph does nothing. A keep-with-next paragraph followed by a page-break-before paragraph stays where it is. Breaks inside a table cell are ignored, as Word ignores them, and so is a break in hidden text. Widow and orphan control is not done. Paragraphs break between lines. Table rows that fit on a fresh page stay together. A line, picture or row taller than a page is drawn in slices. A paragraph longer than the view lays out (100,000 characters) prints whole, up to 2,000,000 characters (`CRichPrintMaxParaChars`). A longer paragraph is refused with an `EPrinter` that names it and its length before anything prints.
- Preview and output share pagination and painting. Tables, and paragraphs with a picture, wider than the text area scale as a whole. Preview caches only the displayed page image.
- Output is raster: every page is one bitmap of the whole sheet at up to 300 dpi (less for very large paper), not text and lines drawn on the printer. On printers finer than 300 dpi, text is a little softer than a word processor prints it. A print to PDF gives pages as images, with no text to select or search. Each page goes to the spooler as an image, so print jobs are large.

For direct printing of the whole document, include `tyControls.Print.RichEdit` in `uses`. Select a printer and call `RichEdit1.Print('Document title')`. It lays out the whole document in the printable rectangle and rasterises one page at a time at up to 300 dpi, independently of the view, selection and zoom. To receive pages yourself use `TyRichRenderPages(RichEdit1, Width, Height, PPI, @Page)` with dimensions in pixels. The callback `Page(ANumber: Integer; APage: TBGRABitmap)` receives a one-based page number and a bitmap valid for the call. The pagination is the same as above.

### 2.2 The document and its commands

Below is the document model `Document` (`TTyRichDocument`, unit `tyControls.RichEdit.Model`). Every change of it is a command object given to `Document.Execute`: `TTyRichInsertText`, `TTyRichDelete`, `TTyRichSetCharFormat`, `TTyRichSetParaFormat`, `TTyRichInsertObject`, the tables' `TTyRichInsertTable`, `TTyRichInsertRow` and the others (unit `tyControls.RichEdit.Commands`). A command keeps the change (piece references, old values), never a copy of the document. The commands between `Document.BeginUpdate` and `EndUpdate` are one undo step; the control's `BeginEdit` / `EndEdit` do the same and also put the selection back.

The user's actions are another set of methods: `ApplyCharacterFormat` (a toolbar's Bold, a font box), `ApplyParagraphFormat` (alignment, indents; the ruler uses it too), `InsertTable`, `InsertRow`, `DeleteColumn`, `InsertPictureFromFile`. They behave as keys do: with `ReadOnly` or disabled they do nothing, a refusal is told once through `OnEditRefused`, nothing is raised. `FindNext` (the user's Find Next) belongs with them but edits nothing, so it works with `ReadOnly` too. That is what sets them apart from the format API: `SelAttributes` is the program's write, ignores `ReadOnly` and raises `ETyRichEdit` when refused. Each action has its `Can…` (`CanFormatCharacters`, `CanFormatParagraphs`, `CanInsertTable`, `CanInsertPicture`, `CanUndo` ...) that says whether it would be taken now, for a toolbar to grey a button with. They need no layout, and what they read is bounded: at most `CRichFormatQueryParas` of the selection's paragraphs from its first, each one's field depth and cell.

## 3. The ruler, `TTyRichEditRuler`

Put it above the rich edit and point `RichEdit` at it. It shows the caret paragraph's first-line indent, the indent of its other lines (the hanging indent), the right indent and the tab stops, on a scale of centimetres or inches (`MeasureUnit`, the system's by default) that follows the zoom, the screen's PPI and the horizontal scroll. With the caret in a table, the zero is the cell's text edge.

While a marker is dragged a line through the text shows where the text will go; the marker snaps to a quarter of the unit (Alt held: no snap); Esc cancels. The release is one command, one undo step (through `ApplyParagraphFormat`). A double click on empty ruler space adds a left tab stop; a stop dragged off the ruler goes. The ruler shows the paragraph a paragraph format change begins at (the one `Paragraph` reads and a drag changes): the caret's with nothing selected, the first one with several selected, and a drag gives that one value to every selected paragraph. Read-only, disabled, loading, with no rich edit linked, or where `CanFormatParagraphs` says no (a field's result, a row that holds a nested table), the markers are grey and do not move. The ruler never takes the focus.

## 4. The actions, `tyControls.RichEdit.Actions`

Ready-made actions for a `TActionList` (the IDE's action list editor shows them under "TyControls Rich Edit"); link menu items, `TTySpeedButton`s or any other control to them:

| Action | Caption | Shortcut | Enabled asks | Checked asks |
|---|---|---|---|---|
| `TTyRichEditCut` / `Copy` / `Paste` | Cut / Copy / Paste | Ctrl+X / C / V | `CanCut` / a selection / the clipboard holds something it can paste | — |
| `TTyRichEditSelectAll` / `Delete` | Select All / Delete | Ctrl+A / — | the document has text / a selection, not read-only | — |
| `TTyRichEditBold` / `Italic` / `Underline` | Bold / Italic / Underline | Ctrl+B / I / U | may the user format here | the whole selection has the style |
| `TTyRichEditStrikeOut` | Strikethrough | — | the same | the same |
| `TTyRichEditSuperscript` / `Subscript` | Superscript / Subscript | — | the same | the whole selection is superscript / subscript |
| `TTyRichEditFontName` | Font | — | the same | the whole selection is in `FontName` |
| `TTyRichEditFontSize` | Font Size | — | the same, and `Size` is above 0 | the whole selection is `Size` points |
| `TTyRichEditFontGrow` / `FontShrink` | Grow Font / Shrink Font | Ctrl+Shift+. / , | the same, and there is a next size | — |
| `TTyRichEditTextColor` / `HighlightColor` | Text Color / Highlight | — | the same | — |
| `TTyRichEditClearFormat` | Clear Formatting | Ctrl+Space | the same | — |
| `TTyRichEditAlignLeft` / `Center` / `Right` / `Justify` | Align Left / Center / Align Right / Justify | Ctrl+L / E / R / J | the same | every paragraph the selection touches has that alignment |
| `TTyRichEditBullets` / `Numbering` | Bullets / Numbering | Ctrl+Shift+L / — | the same | those paragraphs are that kind of list |
| `TTyRichEditIndentIncrease` / `Decrease` | Increase / Decrease Indent (on list items only: a level deeper / shallower) | — | the same | — |
| `TTyRichEditLineSpacing` | Line Spacing | — | the same | those paragraphs have `Spacing`, or `Multiple` when it is set |
| `TTyRichEditParagraphSpacing` | Paragraph Spacing | — | the same, and `Before` or `After` is set | those paragraphs have the space `Before` / `After` given |
| `TTyRichEditInsertPicture` | Picture... | — | `CanInsertPicture` | — |
| `TTyRichEditInsertTable` | Table | — | `CanInsertTable` | — |
| `TTyRichEditInsertLink` / `RemoveLink` | Link... / Remove Link | — | `CanInsertLink` or `CanEditLink` / `CanEditLink` | — |
| `TTyRichEditInsertRowAbove` / `RowBelow` | Insert Row Above / Below | — | `CanInsertRow` | — |
| `TTyRichEditInsertColumnLeft` / `ColumnRight` | Insert Column Left / Right | — | `CanInsertColumn` | — |
| `TTyRichEditDeleteRow` / `DeleteColumn` / `DeleteTable` | Delete Row / Column / Table | — | `CanDeleteRow` / `CanDeleteColumn` / `CanDeleteTable` | — |
| `TTyRichEditSelectCell` / `SelectRow` / `SelectColumn` / `SelectTable` | Select Cell / Row / Column / Table | — | `CanSelectCells` | — |
| `TTyRichEditClearCells` | Clear Cell Contents | — | `CanClearCells` | — |
| `TTyRichEditMergeCells` / `SplitCell` | Merge Cells / Split Cells... (into what a merged cell covers, else `Columns` x `Rows`; `OnChooseSize` first, with the cell's own columns and rows) | — | `CanMergeCells` / `CanSplitCell` | — |
| `TTyRichEditCellShading` | Shading | — | `CanFormatCells` | — |
| `TTyRichEditCellBorders` | Borders | — | `CanFormatCells` | — |
| `TTyRichEditCellPadding` | Cell Padding | — | `CanFormatCells` | — |
| `TTyRichEditCellVAlign` | Cell Alignment | — | `CanFormatCells` | every selected cell (else the caret's) has `Align` |
| `TTyRichEditTableAlign` | Table Alignment | — | `CanFormatCells` | the table's rows have `Align` |
| `TTyRichEditTableProperties` | Table Properties... | — | `CanFormatCells` | — |
| `TTyRichEditAutoFitColumn` / `FitTableToWindow` / `DistributeColumns` | Fit Column to Contents / Fit Table to Window / Distribute Columns | — | `CanResizeColumns` | — |
| `TTyRichEditDistributeRows` | Distribute Rows | — | `CanResizeRows` | — |
| `TTyRichEditFind` | Find... | Ctrl+F | the control is enabled | — |
| `TTyRichEditReplace` | Replace... | Ctrl+H | may the user edit here | — |
| `TTyRichEditUndo` / `Redo` | Undo / Redo | Ctrl+Z / Y | `CanUndo` / `CanRedo` | — |
| `TTyRichEditZoomIn` / `ZoomOut` / `ZoomReset` | Zoom In / Zoom Out / 100% | Ctrl+plus / minus / 0 | the zoom is below its upper / above its lower limit | 100%: the zoom is 100 |

"May the user format here" is the control's own answer (`CanFormatCharacters`, `CanFormatParagraphs`: not read-only, enabled, the document not loading or being saved, not inside an update, and the selection not wholly inside a field's result or a row that holds a nested table). The actions add no rule of their own: what they show is the control's answer, and what they do goes through the control's door for the user. So each action is one undo step, named as the format API names it, and a refusal is told by the control through `OnEditRefused`, as for a key.

- **The ruler** can be dragged only where `CanFormatParagraphs` says yes: in a field's result or a row that holds a nested table its markers are grey and a press starts no drag.
- **Which rich edit**: the one `RichEdit` names when it is set (on another form too); else the focused `TTyCustomRichEdit`; else none, and the action is grey.
- **The character styles** are written through `ApplyCharacterFormat`: with nothing selected they set the format of the text typed next, which is no undo step. In a field's result and in a row that holds a nested table the format actions are grey, and so is Insert picture.
- **The clipboard actions** are the text menu's (`CutToClipboard`, `CopyToClipboard`, `PasteFromClipboard`, `SelectAll`, `ClearSelection`), with the answers the edit's own context menu gives.
- **Font and size**: `TTyRichEditFontName` sets `FontName`, `TTyRichEditFontSize` sets `Size` in whole points (a font size box can give half points through `ApplyCharacterFormat`, `SizeHalfPt`). Grow and Shrink go to the next size of the usual list (8, 9, 10, 11, 12, 14 ... 72) from the selection's size.
- **Colours**: `TTyRichEditTextColor` and `TTyRichEditHighlightColor` apply their `Color` (red and yellow by default; `clDefault` is the "automatic" colour: the ink on the paper (`--paper-ink`) in the document look, the theme's text colour in the theme look, see §6.1; `clNone` no highlight). `OnChooseColor` comes first: the program can ask the user there (the package's `TySelectColor`), change the colour or cancel; the chosen colour is kept for the next time.
- **Clear Formatting** gives the selection's characters the default format back: font, size, styles, position and colours; the paragraph formats stay.
- **Line Spacing** sets `Spacing` (single, 1.15, 1.5, double), or `Multiple` when it is above 0 (any multiple, 1.08 or 3), on the paragraphs the selection touches; one action per spacing, as with the alignments. **Paragraph Spacing** sets the space `Before` and `After` (points, to the twip - 7.5 as well; -1, the default, leaves that side), either or both - 0, 6 and 12 as in Word's menu; it is checked when the paragraph has exactly those points. Lines are measured as Word measures them: single spacing is the font's own line height (for a Western font its height plus the gap it asks for between lines, the gap above the text; for an East Asian font such as SimSun or Microsoft YaHei 1.3 times its height, the extra split above and below), 1.15, 1.5 and double are multiples of it with the extra below the text, a multiple below 1 shrinks the whole line from above and below alike while the glyphs are drawn whole over the line above (0.1 at the least), an "at least" spacing adds what is missing above the text, and an exact spacing is exact, with the baseline four fifths of the way down. Space before and after a paragraph stays outside its lines. Each line's height is whole device pixels, so a long text can come out about one per cent shorter than in Word.
- **Links**: `TTyRichEditInsertLink` asks through `OnGetLink` for the address and the text (with no handler it does nothing: the program asks the user); in a link it changes that link (`SetLink`), elsewhere it makes one (`InsertLink`). `TTyRichEditRemoveLink` is `RemoveLink`. See §7.
- **The table operations** insert a row above or below the caret's, a column left or right of it - with cells selected, as many as they cover - or delete the rows, the columns or the whole table; the caret goes into the new row or column. Each is grey where the control says no (outside a table, in a table that holds a nested table).
- **A table's formats and sizes** (§8): `TTyRichEditCellShading` gives the selected cells (else the caret's) its `Color` (`clNone`: none); `TTyRichEditCellBorders` its `Preset` with a line of `LineStyle`, `LineWidth` (twips; Word's ½ pt is 10) and `LineColor` (`clDefault`: automatic) - `OnBeforeExecute` comes first, where a program may change the preset and the line or cancel; `TTyRichEditCellPadding` its `PadLeft` … `PadBottom` (twips, -1 a side as it is); `TTyRichEditCellVAlign` its `Align`; `TTyRichEditTableAlign` the table's `Align`, its indent as it is. One action per value, as with the alignments: the example has three of `TTyRichEditCellVAlign`, three of `TTyRichEditTableAlign` and one `TTyRichEditCellBorders` per preset. `TTyRichEditTableProperties` does nothing by itself: its `OnBeforeExecute` gets the selection's values (`GetTableProperties`) - its lines too - with `Uniform`, the fields alike over all of it (the others are mixed); it shows the program's form (the package has none; the example's `utableform.pas` is one to copy), sets the values the person changed and names them in `Changed`, and the action applies only those, lines and all, as one undo step; nothing changed, nothing is done. `TTyRichEditAutoFitColumn`, `FitTableToWindow`, `DistributeColumns` and `DistributeRows` are the control's members of the same names, and `TTyRichEditSelectCell`, `SelectRow`, `SelectColumn` and `SelectTable` the four Select methods (§8). The alignment actions are checked when the selection has their alignment, so a menu shows the current one.
- **Indent** moves the caret paragraph's first line to the next (previous) half inch, never left of the margin; with several paragraphs selected each goes to that place, keeping its own hanging offset (the ruler's rule). When every paragraph the selection touches is a list item, it changes the list level instead: Increase a level deeper, Decrease a level shallower (levels 0 to 8, the indent half an inch with it, one undo step), and the numbers follow - an inner item starts at 1, the outer list goes on after it. At level 0 Decrease does nothing, as in Word. With cells of a table selected, the paragraphs are those of the selected cells (the rectangle, as the paragraph formats take them); Tab in a table still goes from cell to cell and never changes a list level.
- **Insert table** inserts `Rows` × `Columns` (3 × 3 by default). `OnChooseSize` comes first: the program can ask the user there, change the size or cancel.
- **Insert picture** uses the package's own open dialog (`Dialog`, a `TTyOpenPictureDialog`) with a filter of the formats the control reads (`TyRichPictureFilter`: every picture the LCL reads; PNG and JPEG keep their bytes, the others become PNG; no WMF, no EMF).
- **Find and Replace** show the package's own find and replace dialogs (`Dialog`). Find Next is the control's `FindNext` (match case, whole word, up or down, going on from the other end); Replace replaces the selected match and finds the next; Replace All is `ReplaceAll`, one undo step, and `OnReplaced` says how many it replaced. Nothing found: `OnNotFound`, else the package's message box. The replace methods are the program's layer and do not stop at `ReadOnly`, so the action replaces only where the user may edit.
- **Shortcuts** are the actions' defaults and can be changed. One key is never handled twice: LCL gives a key to the focused control first; the rich edit handles Ctrl+Z and Ctrl+Y itself (undo, redo), so the actions' Ctrl+Z and Ctrl+Y only act with the focus elsewhere and `RichEdit` set; keys the rich edit leaves, such as Ctrl+B, are the actions'.

**What an update costs.** When the program is idle LCL updates every action, more than once when an action has a menu item and a button. The actions do not ask the control each time: each rich edit has one record (`TTyRichEditActionState`) that asks it once after its selection, content, format, view, read-only or enabled state changed - it hears the notification the ruler hears (`AddHandlerOnParagraphView`), not the program's events - and every action reads that record. So an idle round of updates asks the control nothing, whatever the selection's length or the document's size - except the five clipboard actions, which ask the control's text answers (`TeHasSelection`, `TeHasText`, `TeIsReadOnly`) at every update, as LCL's own edit actions do; Paste asks `CanPaste`, which looks at the formats on the system's clipboard. The one asking after a change asks the format API whether the whole selection is consistent: the control bounds that walk (about 30 ms; what lies beyond counts as "not the same") and remembers the answer for the selection and the content. The figures for a whole 100 MB selection are in §10.

## 5. Building content from code

A page that is not a file - a home page, a help page, a "what's new" note - is written with a builder, `TTyRichBuilder` (unit `tyControls.RichEdit.Builder`). Its calls read in the order the page does, and each one returns the builder, so they chain:

```pascal
uses tyControls.RichEdit, tyControls.RichEdit.Builder, Graphics;

procedure ShowWelcome(Rich: TTyRichEdit);
var
  B: TTyRichBuilder;
begin
  B := Rich.NewBuilder;              // the document's own defaults; yours to free
  try
    B.Font('', 20).Bold.Text('Welcome');
    B.Paragraph.Reset.Text('Read the ').Link('guide', '#guide')
      .Text(' or visit ').Link('the Lazarus site', 'https://www.lazarus-ide.org/').Text('.');
    B.Paragraph.Bullet.Text('A point');
    B.Paragraph.Bullet(1).Text('a point under it');
    B.Paragraph.Shading(TColor($00D7F4FF)).Text('A note on a light yellow ground.');
    B.Table([2160, 5040]);
    B.Cell.Bold.Text('Name').Cell.Text('What it is').Reset;
    B.Row.Cell.Text('Builder').Cell.Text('Content made from code');
    B.EndTable;
    B.Paragraph.SpaceBefore(12).Bookmark('guide').Bold.Text('The guide').Reset;
    B.Paragraph.Text('A "#guide" link jumps here by itself.');
    Rich.SetContent(B);              // a new content; AppendContent, InsertContent add to it
  finally
    B.Free;
  end;
end;
```

This procedure is in `examples/classic/richedit/upagesample.pas` word for word, so it is compiled with the example. The rest of that unit builds a longer page - a picture, a contents list of links, lists with a second level, tab stops with a dot leader, a shaded note, a table - and the example's Samples > A Page Built from Code shows it.

**How the builder thinks.** It keeps a current character format and the format of the paragraph being built. A character call (`Font`, `Bold`, `Italic`, `Underline`, `StrikeOut`, `Superscript`, `Subscript`, `Color`, `Highlight`) changes the format of what is added after it; `Reset` goes back to the document's default. A paragraph call (`Align`, `Indent`, `Spacing`, `SpaceBefore`, `SpaceAfter`, `LineSpacing`, `LineSpacingExact`, `Tab`, `Bullet`, `Numbered`, `Shading`) changes the paragraph being built. The first paragraph is there from the start; `Paragraph` ends it and begins the next in the default paragraph format, keeping the character format. Sizes, indents and spacing are points; table columns are twips (1440 an inch).

- **Text**: `Text` (`#9` a tab, `#10` a line break inside the paragraph).
- **Lists**: `Bullet(level, text)` and `Numbered(level, start)`; level 0 is the outermost (8 the deepest), each level its own hanging indent. An item given a start begins a new list at that number; with none (0) it goes on from the item before it on its level: `Numbered(0, 5)`, `Numbered`, `Numbered` are 5, 6, 7, and a `Numbered(0, 1)` after them is 1 again; an inner item after an outer one starts at 1.
- **Tab stops**: `Tab(pos, align, leader)`, for example `Tab(300, rtaRight, rtlDot)` for a contents line.
- **Links and bookmarks**: `Link(text, url)` - the text first, in the order the page reads, as `Text`; the control's `InsertLink(url, text)` takes the address first, because its text is optional - `Bookmark(name)` (a point), `BookmarkStart` / `BookmarkEnd` (a range). A link to `'#name'` jumps to that bookmark when clicked, with no code of yours (§7). For a link over more than one piece of text, or over a picture (a badge), put the content between `LinkStart(url)` and `LinkEnd`: every text run in it is underlined, a picture in it follows the link when clicked, and after `LinkEnd` the format is the one before `LinkStart`; nothing between the two shows the address. A link ends in the paragraph it began in and holds no other link: a `Paragraph`, `Cell`, `Row`, `EndTable` or `MakeDocument` while one is open, a `LinkEnd` without `LinkStart`, or a `Link` / `LinkStart` inside a link raises.
- **Pictures**: `Picture` from a `TGraphic`, a file, a stream or an image list and index, `PictureResource` from the application's resources; a size in points, or 0 for its own (its pixels at 96 dpi). PNG and JPEG keep their bytes, anything else becomes PNG.
- **Tables**: `Table(widths)` (empty: equal columns over the text width), `Cell` before each cell's content - `Cell(colSpan, rowSpan)` for a merged cell -, `Row` for the next row (its height and its rule too), `EndTable`; inside a cell `Shading`, `CellBorders`, `CellPadding` and `CellVAlign`, and `TableAlign` for the table (§8, with an example). Each row's cells and the places spans cover must fill the table's columns. A `Paragraph` right after `EndTable` is the paragraph after the table, not one more.
- **Styles**: `DefineStyle(name)` keeps the current character and paragraph format under a name, `Style(name)` applies both. They are a convenience of the build: nothing of them goes into the document.
- **The document's own values**: `PageSetup(width, left, right)` and `DocumentColor(color)` are taken by `SetContent` only.

A call in the wrong place - a `Cell` outside a table, a table inside a cell, an address or a bookmark name Word does not take, a picture that cannot be read - raises `ETyRichEdit`, its message naming the call ("TTyRichBuilder.Cell: …").

**Three ways in.** All three are edits from code: they do not ask `ReadOnly`, so they work on a read-only page. The builder stays yours, unchanged, and can be put in again. `SetContent` on a document still loading ends the load and replaces the document; one being saved raises `ETyRichEdit`. `AppendContent` and `InsertContent` raise `ETyRichEdit` on a document that is loading or being saved.

| Call | What it does |
|---|---|
| `SetContent(B)` | A new content, as a load: the undo history goes, `Modified` is False, the caret is at the start, and `PageSetup` / `DocumentColor` are taken. |
| `AppendContent(B)` | The content after the last paragraph, one undo step. A last paragraph that holds something stays as it is; an empty one takes the content's first paragraph. |
| `InsertContent(Pos, B)` | The content at `Pos`, one undo step. At a paragraph's start its paragraphs go in before that paragraph; inside a paragraph they go in as a paste does; in a table cell they become the cell's paragraphs (a table of the builder becomes its text). |

**What it costs.** The builder only records: formats are kept once each in a pool, nothing is measured or laid out while you build. Putting the content in lays out nothing either; the next paint lays the view out once and paints once. Ten thousand formatted paragraphs (bold words, a link every tenth paragraph) are built and put in with `SetContent` in about 100 ms on the development machine.

**What it cannot make.** A table inside a cell is refused.

## 6. As a display page

A rich edit can show a page instead of editing one: a home page, a navigation page, a help page, without an HTML viewer. These properties make it one:

| Property | What it does |
|---|---|
| `ReadOnly` | True: nothing can be typed or changed by the user; code still writes. |
| `CaretWhenReadOnly` | False: no caret while `ReadOnly`. The selection is still drawn. |
| `AllowSelection` | False: the user selects nothing - no drag, no double click, no Shift+arrow, Ctrl+A and Copy do nothing; the pointer is the arrow over text and the hand over a link. With `ReadOnly` as well, a right click shows no menu of the control's own (every item would be grey); `PopupMenu` and `OnContextPopup` work as on any control. |
| `FocusOnClick` | False: a click never takes the focus (the wheel and the links still work); with `TabStop` False the control is never focused at all. |
| `ScrollBars` | `ssNone`: never a bar of its own; the keys still scroll, the wheel goes to the parent. Any other value shows a bar only when the content needs it. The wheel is the control's only in a direction it can scroll (a bar may show there and the content does not fit) - then also at its end; otherwise it goes on to the parent, so a page in a scroll box scrolls with the box. Ctrl + wheel always zooms. |
| `AutoHeight` | True: `Height` follows `ContentHeight` (within `Constraints`) whenever the content, the width, the zoom, the PPI or the theme change. It does nothing while `Align` (`alClient`, `alLeft`, `alRight`) or the top and bottom anchors decide the height, and nothing while the content's size is an estimate (`ContentSizeIsEstimate`: a file still loading, more paragraphs than are measured whole) - the control keeps the height it has. It never sets more than `CRichAutoHeightLimit` (32,000 pixels): a window fails far above that. It is for pages, not files: the control keeps a drawing surface of its own size, so a page costs its width × height × 4 bytes; a document longer than the limit belongs in a control that scrolls itself. |

`ContentHeight` and `ContentWidth` are the client pixels the content needs at the current width, zoom and theme; `ContentSizeIsEstimate` says when they are an estimate (a large document not laid out whole). `OnContentSizeChange` fires once per change.

The two usual combinations, as in the example's page form (`examples/classic/richedit/upageform.lfm`):

- **A help page** - read, select and copy, scroll by itself: `ReadOnly := True; CaretWhenReadOnly := False;` with `Align := alClient`. `AllowSelection` and `ScrollBars` stay at their defaults (True, `ssBoth`).
- **A home page** - as tall as its content inside a `TTyScrollBox`, which scrolls it as one page among other controls: `ReadOnly := True; CaretWhenReadOnly := False; AllowSelection := False; FocusOnClick := False; TabStop := False; ScrollBars := ssNone; AutoHeight := True;` with `Align := alTop` in the scroll box. `FocusOnClick` False keeps a click from taking the focus; `TabStop` False keeps Tab from stopping there - a home page wants both. The wheel over the page scrolls the box, and a right click brings no menu of the page's own. `AcceptDrops` is still True: a file dropped on the page is the control's (and nothing happens, it is read-only) and does not reach the form - set it False when the form takes dropped files.

**Links on a page.** On a read-only page, or one with `AllowSelection` False, a plain left click (or a middle click) on a link fires `OnLinkClick`; on an editable one it takes Ctrl+click, as in Word. The control never opens an address itself: open a web address in `OnLinkClick` (`OpenURL`). A link to `'#name'` is followed by the control (`FollowBookmarkLinks`, True by default): the line the bookmark starts on comes to the top of the view, unless it is already in the top third. On a home page the rich edit is as tall as its content and has nothing to scroll; the scroll box around it must move, which `OnFollowLink` can do:

```pascal
procedure TPageForm.HomeFollowLink(Sender: TObject; const AName: string; var AAllow: Boolean);
var
  s, e: TTyRichPos;
  r: TRect;
begin
  AAllow := False;
  if not HomeRich.FindBookmark(AName, s, e) then Exit;
  r := HomeRich.PositionRect(s);
  HomeBox.ScrollTo(0, HomeBox.ScrollY + HomeRich.Top + r.Top);
end;
```

**Theme.** This paragraph describes the theme look (`ColorMode = rcmTheme`, see §6.1; the default document look is black on white paper and does not follow the theme). Text in the automatic colour is drawn in the theme's text colour and links without a colour of their own in the theme's link colour, so a page built with the builder follows the skin and its dark mode. Colours the page gives itself (a red word, a shaded paragraph, `DocumentColor`) stay; automatic text over them takes whichever of the theme's text colour and its opposite stands out.

### 6.1 Document look and theme look

A rich edit has two looks. The default is the **document look**: whatever the theme and its dark mode, the text sits on white paper and the "automatic" colour is black, as when you view a document in Word; the frame, the focus frame, the scroll bars and the ruler still follow the theme. The **theme look** is for a rich edit used as interface text: ground, text, selection and links all take the theme's colours (the "Theme" paragraph in §6 describes it).

| What is drawn | Document look | Theme look |
|---|---|---|
| Ground of the text area and padding | The paper, filling everything inside the frame (padding included) | The theme's background; the file's page colour or `PaperColor`, when there is one |
| "Automatic" text, automatic table borders | `--paper-ink`; the control's own font colour (`Font.Color`, which is `DefAttributes.Color`; set on it or on a parent below the form, `clDefault` and `clWindowText` counting as not set) wins when set. An ink with poor contrast against the paper is drawn in its opposite, so text stays readable on dark paper | The theme's text colour (a font colour, when set, wins here too) |
| Caret, column-drag line | The colour automatic text gets on the paper (visible on a dark page colour too) | The same |
| Input-method underline | The composed text's own colour | The theme's `TyRichEditComposition` |
| Selection | `--paper-selection` | The theme's selection |
| "Automatic" links | `--paper-link` | The theme's link colour |
| Picture handles | Filled with the paper | The theme's |
| Spelling marks | `--richedit-spelling` | The same |

| Property | Effect |
|---|---|
| `ColorMode` | `rcmDefault`: this control says nothing and follows `--richedit-colors` of the theme layer; where none is written, the document look. `rcmDocument`: always the document look. `rcmTheme`: always the theme look. |
| `PaperColor` | The ground under the text; it changes the display only and is **never saved to the file**. `clDefault` (the default) and `clNone` both mean not set; a system colour is written into the token as its RGB at the moment it is set and does not follow the system afterwards. When not set, the document look uses the theme's `--paper`, the theme look the theme's background. Works in both looks. The file's own page colour (`DocumentColor`) wins over it: the page colour is the document's content and is always shown; `PaperColor` tints only documents without one, for easier viewing. |

Both properties are another way of writing a token in the control's own `StyleOverride` (`ColorMode` is `--richedit-colors`, `PaperColor` is `--paper`), so the form file holds only a `StyleOverride` line; setting the value a property already shows changes nothing.

**For a whole application.** Write in the controller's `StyleOverride`:

```css
:root { --richedit-colors: theme; }
```

Every rich edit that does not set its own `ColorMode` then follows the theme. Likewise `:root { --paper: #F4ECD8; }` gives every document-look rich edit another paper; the theme look reads only the `--paper` in the control's own `StyleOverride`, so the ones used as interface text are not tinted.

**A skin changes the colours on the paper** through these six tokens; it needs no rules for parts:

| Token | Default | What it sets |
|---|---|---|
| `--richedit-colors` | `document` | The look, `document` or `theme` |
| `--paper` | `#FFFFFF` | The paper |
| `--paper-ink` | `#000000` | "Automatic" text |
| `--paper-selection` | `alpha(var(--accent), 0.30)` | The selection's ground |
| `--paper-link` | `#0563C1` | "Automatic" links |
| `--richedit-spelling` | `var(--danger)` | Spelling marks (in both looks) |

A `--richedit-colors` word other than `document` or `theme` is ignored and the layer above (theme, controller) decides; with none written, the document look. A fully transparent `--paper` (alpha 0) counts as not set: the control's own falls back to the theme layer's, the theme layer's gives white.

For dark paper (a dark `--paper` or `PaperColor`) change `--paper-link` too, to a colour that reads on the dark ground: text, caret and borders switch to light by contrast on their own; links and the selection do not. When the control is disabled the paper fades with the text, as the frame does.

## 7. Links and bookmarks

A link is a Word HYPERLINK field; its address is one of `'target'`, `'#name'` (a bookmark of this document) or `'target#name'`. The user's methods:

- `InsertLink(url, text)`: a selection becomes the link's text as it is; `text` given goes in its place; neither, the address itself is the text. The address comes first because the text is optional; the builder's `Link(text, url)` takes the text first, in reading order - mind the order when moving code between them.
- `SetLink(url, text)`: the link the caret or the selection is in gets the new address; with `text`, its text is replaced too. The rest of what the link says stays as it was: a ScreenTip (`\o`), a target frame (`\t`) and any other switch.
- `RemoveLink`: the link stops being one; its text stays, without the link's look.
- `CanInsertLink`, `CanEditLink` say whether these would be taken now; `LinkAtSelection` gives the link's place and address.

They are the user's actions: `ReadOnly` refuses them, each is one undo step, a refusal is told through `OnEditRefused`. A link's text is a field's result and cannot be typed in; `SetLink` changes it. The actions `TTyRichEditInsertLink` (its `OnGetLink` asks for the address and the text; in a link it changes that link) and `TTyRichEditRemoveLink` do the same from a menu (§4).

**Two looks.** `InsertLink` gives a new link Word's look: underlined, in Word's link blue where the text has no colour of its own, as Word makes one. The builder's `Link` makes it underlined in the automatic colour, drawn in the theme's link colour, so it follows the skin. Text with a colour of its own keeps it in both.

**Bookmarks.** `BookmarkCount` and `BookmarkName(index)` list them in the order of their places; the hidden ones (names beginning with "_", Word's own for a table of contents' headings) only when asked (`AIncludeHidden`). `FindBookmark` gives a bookmark's start and end, `GoToBookmark` puts the caret there and its line at the top of the view (a move, not an edit, so it works on a read-only page). `AddBookmark(name)` marks the selection or the caret's place, `DeleteBookmark`, `RenameBookmark`; these three are the user's actions, as `InsertLink`, and `CanEditBookmarks` says whether they would be taken. A name follows Word's rule (`TyRichBookmarkNameValid`: a letter first, then letters, digits or "_", at most 40) and is compared without regard to case. In a large RTF read on demand, a bookmark is found by reading only the paragraphs its two ends are in.

**Typing and pasting at a bookmark.** As in Word, text typed right at a bookmark's start goes into the bookmark, and text typed right at its end goes after it; at a bookmark that is a single point, the text goes after the point. A paste and an input method's text do the same. A pasted, dropped or inserted bookmark (`InsertContent`, `AppendContent`) whose name the document already has is left out: its text comes in, and the bookmark already there stays. So is one that comes in with only one of its two ends. A cut and a paste, or a drag that moves the text, takes the bookmark along.

**Following a link.** A click on a link fires `OnLinkClick(Sender, URL, Button)`, as in Delphi. A `'#name'` link is then followed: `OnFollowLink(Sender, Name, var Allow)` comes first, and `Allow := False` stops it; then `GoToBookmark`. A bookmark that is not there: nothing happens. `'target#name'` and any other address are never followed by the control.

**Objects.** `OnObjectClick` and `OnObjectDblClick` fire for a picture or a block that shows one (an equation, an embedded object): `procedure(Sender: TObject; const AClick: TTyRichObjectClick; var AHandled: Boolean)`. The record holds the object (`RichObject`), its position (`Pos`), the button, the keys (`Shift`), the point in client pixels (`Point`) and the object's box in client pixels (`Bounds`); `PointInPicture(Width, Height)` gives the point inside a picture of that size - an image map on a home page. It is a record so that a member added later breaks no handler. `AHandled := True` stops what the click would do next. `ObjectAtPoint(X, Y, Pos)` finds the object under a point. A picture hands itself to a `TPicture` or a `TBitmap` (`Picture.Assign(TheObject)`) at its own size, and `TTyRichPicture.SaveImageToStream` writes its file's bytes. The example's picture viewer (`uviewerform.pas`) is a double click handled that way.

## 8. Tables

A table is made with Insert > Table (`InsertTable(Rows, Cols)`, Word's limits: 32767 rows, 63 columns), pasted from Word, Excel or another rich edit, read from a file, or built in code (below). Its rows, columns, sizes and look can then be changed by the user - with the mouse, the keys, the actions of §4 - and by code through the same doors. The example's Table menu, the borders drop-down and shading button on its second tool bar row, its context menu and its Table Properties form (`examples/classic/richedit/utableform.pas`) reach all of it; Samples > A Table opens a table built with the builder (`utablesample.pas`).

**Selecting.** Inside one cell a selection is text, as anywhere. A selection's cells are counted by its selected characters, and a cell's end mark (the end of its last paragraph) is one of them: from a cell's start to past its end mark is the cell whole, highlighted whole; stopping before the end mark is the cell's text. With the two ends in two cells of one table the cells between them are a rectangle (in each row, the cells under the span of the two corner cells); with one end outside the table its rows are selected whole. Shift+arrows, Shift+click and dragging across a cell's edge grow the rectangle. With the mouse:

- just inside a cell's left edge (the pointer turns to a small black arrow pointing up and to the right) a click selects the cell, a drag selects cells;
- in the margin left of the table (a white arrow pointing up and to the right) a click selects the row, a drag up or down selects rows (for a table at the text's left edge, where that margin is too narrow, the zone reaches a few pixels into the first cell);
- just above the first row (a small black arrow pointing down) a click selects the column, a drag across selects columns;
- while the pointer is over the table a small handle shows at its top-left corner; a click on it selects the whole table.

From code: `SelectCell`, `SelectRow`, `SelectColumn` and `SelectTable` (the caret's cell, row, column or table); `SelectedCells` gives the range (`TTyRichCellRange`: `InTable`, the table's position `TablePos`, `Row0`, `Col0`, `Row1`, `Col1`, `WholeTable`, `LeftTwips`, `RightTwips`; the rows are the table's, grown over merged cells; `Col0` and `Col1` are cell indexes, each counted in the row of the end cell it comes from - in a table with merged cells they are not grid columns, and `LeftTwips` .. `RightTwips` is the cells' extent across, to find the grid's columns at with `TableGrid`), `CaretCell(TablePos, Row, Col)` the caret's cell. Selecting is no edit: with `ReadOnly` the zones still select; there is no handle and nothing can be dragged. With `AllowSelection` False there are no zones and no handle. The actions `TTyRichEditSelectCell`, `SelectRow`, `SelectColumn` and `SelectTable` run them, enabled by `CanSelectCells`.

**What the keys do to selected cells.** Delete empties them, the cells stay (one step) - from code `ClearCells` does the same, `CanClearCells` says whether it may now, and the action `TTyRichEditClearCells` runs it; Backspace deletes what is selected whole - the rows when whole rows are selected, the columns when whole columns are, the table when all of it is - and otherwise empties the cells as Delete; Cut copies the cells and then does what Backspace does (a rectangle is copied and emptied, whole columns are copied and deleted, whole rows and the table are cut as rows); with one end of the selection outside the table, typing, Delete, Backspace and Cut are refused; typing replaces the first cell's content, the others keep theirs (as in Word); a character or paragraph format reaches every selected cell - all of each, its last character too, and no cell outside the selection, even one that lies between them in reading order - as one undo step; with one end outside the table, a format reaches what shows selected: the text selected outside and every cell of the rows the selection touches; Bold, the font box and the other buttons show the state of the selected cells, taken from the first of them. A copy is a small table plus the cells' text separated by tabs, a row per line. A paste of a table - the control's own, Word's, or text with tabs from a spreadsheet - with the caret in a cell fills cell by cell from it, adds rows at the bottom when there are too few and leaves out what passes the last column, saying so once. Text with no size of its own (the control's default) is copied, cut and saved at the size it is shown in, as its font is named: pasted into this control or into another of a different size, cells or text, it is as big as it was; a size, a font or a colour of the text's own arrives as it is.

**Rows and columns by the selection.** Insert Row Above / Below and Insert Column Left / Right insert as many rows (columns) as the selected cells cover - three rows selected, three rows inserted - above the first or below the last (left of the first, right of the last); with nothing selected, one at the caret. Delete Row and Delete Column delete the rows (columns) the selection covers, counted as the selection is drawn (a rectangle over every column is the table); Delete Table the table. Each is one undo step.

**Enter before a table.** A table that is the first thing in the document has no paragraph before it to put the caret in. Enter with the caret at the very start of its first cell (nothing selected, whatever the cell holds) puts an empty paragraph before the table and the caret into it, as Word does, in one undo step; anywhere else Enter makes a paragraph in the cell as before, and a read-only editor does nothing.

**Sizes.** On a column's edge the pointer becomes ↔: a drag moves that edge; only a guide line follows the pointer, and the release is one undo step. The two cells either side trade width and the table keeps its width; with Shift the cell to its left changes and everything right of it moves with the edge, so the table's width changes. The table's right edge changes the last column and the table's width; its left edge moves the table's start, the first column following. With cells selected only their rows change, as in Word; otherwise every row that has an edge there (edges within 15 twips of each other are one). A cell is never narrower than its padding plus one average character of the document's font (half its size); the guide stops there. A double click on a column's edge makes the column left of it as wide as its cells' longest line plus the padding (up to the text's width): every paragraph of a cell is laid out on one line (only a forced line break starts another; indents and tabs count) and the widest one decides, so no cell wraps. With cells selected only their rows are measured, and only they change, as in Word. On a row's bottom line, and the few pixels just below it (not above it, where the row's text is), the pointer becomes ↕: a drag makes the row - the selected rows - at least that high, never lower than its content. Esc during a drag, or a release where nothing moved, changes nothing. With the caret in a table the ruler (§3) shows the caret row's column edges, which can be dragged there too.

The members: `SetColumnWidth(Twips)` (the selected columns, else the caret's; the columns right of them shift, as Word's Table Properties do), `SetRowHeight(Twips, Exact)` (the caret's row, the selected rows; 0 and not exact: as high as its content), `AutoFitColumn` (the selected columns, else the caret's), `DistributeColumns` (each row's cells equally wide), `DistributeRows` (the rows as high as their average, "at least"), `FitTableToWindow` (the table as wide as the text); `CanResizeColumns` and `CanResizeRows` say whether they would run now. For a ruler of your own: `CaretRowEdges` and `MoveCaretRowEdge`.

**Cell formats.** Each acts on the selected cells (both ends of the selection in one table), else on the caret's cell, and is one undo step: `SetCellShading(Color)` (`clNone`: none), `SetCellBorders(Preset, Border)`, `SetCellPadding(Left, Top, Right, Bottom)` (twips; -1 leaves a side as it is), `SetCellVAlign(rcvTop / rcvCenter / rcvBottom)`, and for the whole table `SetTableAlign(Align)` (its indent stays) or `SetTableAlign(Align, IndentTwips)`; `CanFormatCells` says whether they would run now. `GetTableProperties` gives the selection's row height and rule, the caret's column width, the table's alignment and indent, the padding, the alignment, the shading and its lines (`Lines`: the outline's left, top, right and bottom side and the inner horizontal and vertical lines, `rclLeft` … `rclInsideV`), with `Uniform` naming the fields alike over the whole selection; `ApplyTableProperties` sets the fields its `Changed` names, together, as one undo step - what a Table Properties form calls. A border (`TyRichBorder(Style, WidthTwips, Color)`) is a style - `rbsNone`, `rbsSingle`, `rbsDouble`, `rbsDotted`, `rbsDashed`; a file's other styles read as `rbsOther`, drawn single and written back as the file had them - a width in twips (Word's ½ pt is 10) and a colour (`clDefault`: automatic, the text's colour where it is drawn; on a shaded cell inside the table it takes the colour that stands out from the shading, the table's outline has the colour automatic text has: the ink on the paper in the document look, the theme's text colour in the theme look). The presets set:

| Preset | The lines it sets |
|---|---|
| `rbpAll`, `rbpNone` | every side of every selected cell (`rbpNone`: no line) |
| `rbpOutside` | the outline of the selected rectangle |
| `rbpInside` | the lines between the selected cells |
| `rbpInsideH`, `rbpInsideV` | the lines between the selected rows / columns |
| `rbpTop`, `rbpBottom`, `rbpLeft`, `rbpRight` | that one side of the rectangle |

**One line, one definition.** A line two cells share is written in the file twice: as the one cell's side and as the other's facing side. Word keeps the two alike and shows one line; so does the control for every line it writes. A border given to a cell's side, through `SetCellBorders` (every preset, "none" too) or the builder's `CellBorders`, goes to the facing side of the cell beside it in the same undo step (in the row below or above: a cell whose whole edge lies under the cells given the border; one that only partly does keeps its own); rows and columns inserted or deleted leave both sides alike. Only a file made elsewhere can give one line two definitions: the control then draws the wider of the two (at the same width, the right or lower cell's), and that is the one case where it may show another line than Word.

**Built in code.** The builder's table members (§5): `Table(widths)` - the columns' widths in twips, empty for equal columns over the text width - opens the first row; `Row(height, exact)` the next row, as high as its content (0), at least or exactly that many twips high; `Cell` before each cell's content, `Cell(colSpan, rowSpan)` for one that covers more columns or rows - the builder fills the places a span covers itself, so `Cell` is not called for a place a span from above covers, and the table is the one `MergeCells` makes (the same file); inside a cell `Shading(color)` is the cell's shading, `CellBorders(sides, style, width, color)` its lines on those sides, `CellPadding(left, top, right, bottom)` its padding in twips (a negative side raises; a cell without it takes the row's), `CellVAlign` where its content sits; `TableAlign(align)` or `TableAlign(align, indent)` the table's alignment and start; `EndTable` closes it. Every row's cells and covered places must fill the table's columns. The price table of the example's Samples > A Table, word for word from `examples/classic/richedit/utablesample.pas`:

```pascal
procedure AddPriceTable(B: TTyRichBuilder);
const
  Outline = 30;                         // 1½ pt, in twips; the lines inside stay ½ pt
  Shade = TColor($00F7EBDD);            // a light blue ($BBGGRR)
var
  r, c: Integer;
  cells: array[0..4, 0..3] of string;

  // the open cell's sides on the table's edge get the thicker line
  procedure Edge(ARow, ACol: Integer);
  var
    sides: TTyRowCellSides;
  begin
    sides := [];
    if ARow = 0 then Include(sides, rcsTop);
    if ARow = 4 then Include(sides, rcsBottom);
    if ACol = 0 then Include(sides, rcsLeft);
    if ACol = 3 then Include(sides, rcsRight);
    if sides <> [] then B.CellBorders(sides, rbsSingle, Outline);
  end;

begin
  cells[0, 0] := rsTsItem;   cells[0, 1] := rsTsCount; cells[0, 2] := rsTsPrice; cells[0, 3] := rsTsAmount;
  cells[1, 0] := rsTsPencil; cells[1, 1] := '12';      cells[1, 2] := '1.50';    cells[1, 3] := '18.00';
  cells[2, 0] := rsTsEraser; cells[2, 1] := '5';       cells[2, 2] := '2.00';    cells[2, 3] := '10.00';
  cells[3, 0] := rsTsNotes;  cells[3, 1] := '3';       cells[3, 2] := '8.50';    cells[3, 3] := '25.50';
  cells[4, 0] := rsTsTotal;  cells[4, 1] := '';        cells[4, 2] := '';        cells[4, 3] := '53.50';
  B.Table([2400, 1300, 1500, 1800]).TableAlign(rraCenter);
  for r := 0 to 4 do
  begin
    if r = 4 then B.Row(480, True)      // exactly 480 twips (24 points) high
    else if r > 0 then B.Row;
    for c := 0 to 3 do
    begin
      B.Cell;
      Edge(r, c);
      if r = 0 then B.Shading(Shade).Bold;
      if r = 4 then B.CellVAlign(rcvCenter).Bold;
      if c > 0 then B.Align(paraRight);
      B.Text(cells[r, c]).Reset;
    end;
  end;
  B.EndTable;
end;
```

**Merged cells.** A table is a grid: its columns are the union of every cell's edges, and a cell covers one or more of those columns and one or more rows. Word writes cells merged across as one wide cell and cells merged down with merge marks; both, and the older marks for cells merged across, read as that one grid, and `TableGrid(TablePos)` gives it (made on demand by one walk of the table's rows; the caller frees it). Edges a few twips apart are one: an edge belongs to a grid edge while it is within 15 twips of the first edge of its group (15 is the same, 16 is another), and groups do not chain. A cell marked to continue the merge above is covered only when its left and right edges are the cell's above; one of another width, or with nothing above to continue, is a cell of its own, as Word shows it. `TyRichCellVMerge` and `TyRichCellHMerge` give a cell's merge marks (`rcmNone`, `rcmFirst`, `rcmContinue`); `TyRichCellContinuesAbove(RowAbove, Row, Cell)` says, without a grid, whether a cell continues the one above it by that rule. An empty cell that continues a merge down is covered: it shows nothing, Tab and Shift+Tab pass it, Left and Right step over it, Up and Down go through the span by position (from the span, Down goes to the row below it), and a click anywhere in the span lands in its cell. A cell merged down shows its content over all its rows, placed there by its vertical alignment; each row is as tall as its own cells make it, and when the merged cell needs more, its last row grows (as in Word; a row of exact height does not, and the content is cut off at its bottom). A cell selection that touches a merged cell grows to hold it whole, so the formats, a copy and Delete take merged cells whole: what is highlighted is what a door takes. A caret in a merged cell stands for the cell, as a selection of it does: the formats (shading, lines, padding, alignment) go to every row's cell of it, `InsertRow` puts as many rows as it covers below its last row or above its first, `InsertColumn` as many columns as it covers at its outer edge, and `DeleteRow` / `DeleteColumn` take every row / column it covers. `SelectRow` on a row a merge crosses highlights the grown rows, and Backspace, Cut and `DeleteRow` take those rows.

`MergeCells` merges the selected cells (at least two, of one table, making a rectangle: every row it covers meets its left and right edges with its cells - Word's irregular rows may not): the top-left cell takes the others' paragraphs in reading order - an empty cell adds nothing -, keeps its shading, padding and alignment, and keeps the lines that were on the rectangle's outline; across it becomes one wide cell, down a merge (Word's own forms). `SplitCell(Columns, Rows)` splits the caret's cell: a merged cell split into as many columns as it covers gets the grid's own columns back, any other number divides its width equally; over several rows, `Rows` must divide them; a cell of one row split into rows adds rows below it, and the row's other cells reach down over them. The content stays in the first cell. Each is one undo step; `CanMergeCells` and `CanSplitCell` say whether they may run (one cell selected whole, merged or not, is nothing to merge), and the actions `TTyRichEditMergeCells` and `TTyRichEditSplitCell` run them. Every refusal of either is told through `OnEditRefused` in its own words: no cells of one table, cells that form no rectangle, a table that holds a nested table, numbers below 1 or 1 x 1, rows that do not divide the rows a cell covers, a row past its 63 cells (`CRichMaxTableCols`) or a table past its rows (`CRichMaxTableRows`; both in `tyControls.RichEdit.Model`). The split action asks first through `OnChooseSize(Sender, CellColumns, CellRows, var Columns, var Rows, var Split)`: the grid columns and rows the cell covers (read once, when the action runs), then the numbers to split into - prefilled with those when the cell is merged (Word's), else with the action's `Columns` x `Rows`; columns first, as `SplitCell` takes them. `CaretCellSpan` gives the same spans to an application's own dialog. A cell split into rows has one line between its parts, its top line; the last part keeps its bottom. Rows the edit does not touch keep their bytes when saved.

**Rows and columns of a table with merged cells.** Merged cells forbid no edit of rows and columns (only a nested table does): a row put in inside a merge down makes it a row longer, one deleted from it a row shorter; the first row of one deleted moves its content down into the row that begins it now; a merge left over one cell is an ordinary cell again. A column put in at an edge a merged cell crosses makes that cell wider; columns deleted take the cells wholly inside them, and a merged cell reaching out of them keeps its content, narrower. Tab in the last cell, Backspace and Cut over whole rows or columns work as on any table. These go by the grid on any table that is no plain grid - one with merged cells, or whose rows have different cells (Word's). A column's width (`SetColumnWidth`, `AutoFitColumn`, a double click on its edge, a drag of the edge) moves its edge by one amount in every row that has the edge, no further left than every such row's cell allows (fitting: and its content needs), so the table's right edge stays straight; with the caret in a cell merged across, the last grid column it covers takes the difference. No door makes a table wider than Word's 22 inches (31,680 twips, `CRichMaxTableTwips`): a drag or a width stops there, and a column put in that would pass it is refused through `OnEditRefused` ("A table can be at most 22 inches wide"); with the rest following or not, a drag leaves no cell narrower than its narrowest (its padding and a character), in any row that has the edge. `DistributeColumns` goes by the grid too: the grid's columns under the selection (else all) become as wide as each other, every cell keeping the columns it covered. A copy of cells keeps their merges (a table of the grid's columns, merged as they were; its text has as many tab-separated fields a row as there are grid columns, a merged cell's text in its first place), and a paste into cells fills them by the grid: row by row, each cell of what is pasted into the next cell no merge covers, from the selection's left. Every cell of a row the control writes says its own width in Word's preferred width, so Word lays it out as shown.

**Merged cells from code.** The builder's `Cell(ColSpan, RowSpan)` opens a cell that covers that many columns and rows from its place; the places it covers in the rows below get no `Cell` of their own - the builder skips them. A span's borders, padding, shading and alignment are given once, on the cell that opens it. The second table of the example's Samples > A Table, word for word from `examples/classic/richedit/utablesample.pas` - a header cell over three columns and a side cell over two rows:

```pascal
procedure AddMergedTable(B: TTyRichBuilder);
const
  Shade = TColor($00F7EBDD);            // the price table's light blue
begin
  B.Table([1700, 2000, 2000, 2000]).TableAlign(rraCenter);
  // the first row: a cell, then one cell over the other three columns
  B.Cell.Shading(Shade).Bold.Text(rsTsTime).Reset;
  B.Cell(3).Shading(Shade).Bold.Align(paraCenter).Text(rsTsDays).Reset;
  // "Morning" covers this row and the next; the next row's Cell calls skip its place
  B.Row.Cell(1, 2).CellVAlign(rcvCenter).Text(rsTsMorning);
  B.Cell.Text(rsTsReading).Cell.Text(rsTsWriting).Cell.Text(rsTsDrawing);
  B.Row.Cell.Text(rsTsMusic).Cell.Text(rsTsSport).Cell.Text(rsTsScience);
  B.Row.Cell.Text(rsTsAfternoon).Cell(3).Align(paraCenter).Text(rsTsFree);
  B.EndTable;
end;
```

In the example, Table > Merge Cells merges the selected cells and Table > Split Cells... asks for the columns and rows in a small form (`usplitform.pas`): the action starts it from 2 × 1, and for a merged cell from the columns and rows it covers, so OK splits it back; both are in the table's context menu and on the second tool bar row too.

**What is refused, and why.** Each refusal is told once through `OnEditRefused`, nothing raised, nothing changed.

- A row that holds a nested table: the nested table is kept as the file's bytes, so that row's look, widths and height cannot change. A format, a size or the rows' distribution over several rows changes the others and leaves that one, saying so; distributing the columns, and inserting or deleting rows and columns, refuse the whole table.
- A table in a large RTF file read on demand that is too big to read whole (about a megabyte of the file): what needs the whole table - a column's width, a column inserted or deleted, the table's alignment, a column or the whole table selected - is refused; cells and rows of the part read can be selected and formatted.
- A plain text document has no tables to edit; a read-only control or one disabled does nothing and says nothing.

**What it costs on a large table.** A cell's format, a row's height and Tab in the last cell are within a keystroke on a table of 10,000 rows; a column's width changed in all 10,000 rows takes about 130 ms; selecting a column highlights only the rows on the screen; merging cells costs the rows they are in (a few milliseconds), and splitting one reads the table's grid once (about 35 ms); the keys through a span read no grid. `DistributeRows` lays out every row to measure it and is synchronous: on 10,000 rows of three cells about half a second (460 to 500 ms to the end of its paint in the performance suite), with the wait cursor.

## 9. Files

- **RTF**: read and written. A document saved without a change is byte for byte the file it came from; a changed one writes the parts that did not change as they were. What the control does not understand is kept on its paragraph, its text or as one object, and written back as it was. Chinese: reading decodes by the font's `\fcharset`, else by `\ansicpgN`; a double-byte `\'xx\'xx` joins into one character; `\uN` and `\ucN` are understood. Writing puts every non-ASCII character as `\uN` with fallback bytes, and Chinese fonts as `\fcharset134`. A large RTF file is parsed on demand: an index first, each paragraph when it is first needed.
- **Lists** are written as Word's list table (`\listtable`, `\listoverridetable`, `\lsN\ilvlM` on the paragraph), with a `{\*\pn ...}` beside it for programs that know no list table, such as the system's RichEdit; Word shows the numbers the control draws. There is one rule: an item given a start begins a new list at it (the builder's `Numbered(0, 5)`), one without (`Numbered`, start 0) goes on from the item before it on its level; an outer item, a paragraph that is no item or another kind on the level ends a list, and the next item is 1. So `Numbered(0, 5)`, `Numbered`, `Numbered` are 5, 6, 7, and a `Numbered(0, 1)` right after them is 1 again; an inner item after an outer one always starts at 1. Levels are 0 to 8 (RTF and Word have nine).
- **Plain text**: the encoding comes from the BOM, then from whether the bytes are valid UTF-8, then from the system's ANSI code page (`TextEncoding`, `TextCodePage` can set it). A save keeps the encoding, the BOM and the line breaks.
- **Automatic choice** An explicit `PlainText := True` selects text. Otherwise opening checks the RTF signature, then registered readers, then falls back to text. An in-place save remembers a named choice. For a new name the built-in suffixes `.rtf` and `.txt` take priority over registered writers. With no match the document's current plain or rich state decides.
- **Pictures** keep their bytes (PNG, JPEG); WordPad's pictures (a WMF holding one bitmap) are drawn too, and a metafile the control cannot draw is shown as a frame, its bytes kept. Tables, merged cells and tables inside cells are read, shown and saved back as they were; in a table that holds a nested table, rows and columns cannot be inserted or deleted.

### 9.1 Adding a file format of your own

The RichEdit example opens and saves Markdown (`.md`, `.markdown`) and HTML (`.html`, `.htm`). File → Samples has a tea party checklist in both formats. Each sample opens as a new document. Open an existing file and Ctrl+S writes it in the format you opened it as. In Save As, typing a recognized extension selects the format unless you explicitly pick a file type.

The example keeps its Markdown support in [umarkdown.pas](../../examples/classic/richedit/umarkdown.pas). Add its directory to your unit path and include `umarkdown` and `tyControls.RichEdit.Formats` in the application's `uses` clause. Register the handler at initialization as shown in `umain.pas`. The package has no Markdown dependency.

```pascal
Editor.LoadFromFile('notes.txt', 'markdown');
Editor.SaveToFile(Editor.SourceFile);
Editor.LoadFromFile('readme.md', 'text');
Editor.LoadFromStream(Input, 'markdown');
Editor.SaveToStream(Output, 'rtf');
Editor.LoadFromFile('tea.htm');
Editor.SaveToFile('tea.md', 'markdown');
Editor.SaveToFile('tea.html', 'html');
```

`ExportToFile(Path, 'markdown')` gives a format handler the destination path so it can save adjacent images. It preserves `SourceFile`, `SourceFormatName`, `Modified` and the undo save point. Both `ExportToFile` and the named-format overload of `SaveToFile` accept a third argument of type `TTyRichFileCheck`. The callback runs after the temporary file has been flushed and immediately before replacement. Raise an exception to abort. TyWordpad uses this hook to check for concurrent edits.

The first two calls edit a Markdown document with a .txt suffix and write it back as Markdown. The third opens Markdown source for editing as plain text. All four methods accept names. A name takes priority over detection and the control's `CustomFormats` switch. An empty name means automatic detection, as in the overloads without a name. `rfCustom` passed to an overload that takes the enumeration raises `ETyRichEdit`: name the format instead. An unknown name or an unsupported direction raises `ETyRichEdit`. Inspect `SourceFormatName` for the chosen format. `SourceFormat = rfCustom` distinguishes an application format from the built-ins `'text'` and `'rtf'`.

#### Getting into the Open dialog

Derive a class from `TTyRichFormatHandler` in `tyControls.RichEdit.Formats`. This is the declaration in the example.

```pascal
  TMarkdownFormat = class(TTyRichFormatHandler)
  public
    class function Name: string; override;
    class function DisplayName: string; override;
    class function Extensions: string; override;
    procedure Load(AStream: TStream; ABuilder: TTyRichBuilder;
      AContext: TTyRichFormatContext); override;
    procedure Save(ASource: TTyRichContent; AStream: TStream;
      AContext: TTyRichFormatContext); override;
  end;
```

Give the handler a stable `Name`, a dialog label in `DisplayName` and a semicolon-separated list of suffixes such as `.md;.markdown` in `Extensions`. Override `CanSave` or `CanLoad` to return False for a direction you do not implement. Call `TyRegisterRichFormat(TMarkdownFormat)` once and `TyUnregisterRichFormat(TMarkdownFormat)` at shutdown. Registration is application-wide. Names are case insensitive. A new class under a registered name replaces the old one; registering the same class again changes nothing, not even its place. An empty name, `'rtf'` and `'text'` raise `ETyRichEdit`. An extension written without its dot (`'md'`) is taken as `.md`. Each operation gets a fresh instance, made through the class reference: override the virtual constructor `Create` to set up the handler's fields.

Saving in most formats loses something: Markdown has no colours, plain text has no formatting. `Lossless` says whether a handler keeps everything the editor holds; it is False unless the handler overrides it. `TyRichFormatLossless(AName)` answers for any format name: True for `'rtf'`, False for `'text'` and for an unknown name, and the handler's own answer otherwise. An application asks it before it replaces a document's file in another format, as TyWordpad does with its lossy-save question.

`TyRichFormatFilter(False)` builds an Open filter and `TyRichFormatFilter(True)` builds a Save filter. Pass the same Boolean and the dialog's one-based filter index to `TyRichFormatOfFilterIndex`. For an empty result, call the overload without a format. A specific filter returns the name to pass to the editor.

For automatic input the editor checks the RTF signature first. Each reader's `Sniff` can inspect up to 4096 bytes at the current position. The newest registration is consulted first. A definite `rsnYes` wins over a matching extension. `rsnMaybe` needs a matching extension and `rsnNo` rules the handler out. For an unnamed stream, supply a name unless the reader can identify the bytes with certainty. Set `CustomFormats := False` to disable automatic use on one editor.

#### Importing a document

`Load` writes into a `TTyRichBuilder`. The example gets UTF-8 text from `AContext.ReadAllText(AStream)` using the BOM, UTF-8 validity and the ANSI fallback. It maps heading levels to font sizes, indents quotes and turns two trailing spaces or a trailing backslash into `Text(#10)` within the paragraph.

- `PictureBytes(Data, WidthPt, HeightPt)` keeps the PNG or JPEG bytes. Dimensions are in points.
- `PictureBytes(Data, rpfEmf, WidthPt, HeightPt)` keeps the bytes of a BMP, DIB, EMF or WMF without decoding them, also a metafile the control can only show as a placeholder.
- `Numbered(lkUpperRoman, 0, 4)` starts at IV. Decimal, upper and lower case letters and both cases of Roman numerals are available.
- `LineSpacingAtLeast(14)` requests a minimum of fourteen points. `RightToLeft` records paragraph direction. Full bidirectional layout remains outside the engine's capabilities.
- `DefaultFont('Cambria', 11)` and `PageSetup(11906, 16838, 1440, 1440)` set the base font and the paper width, height and horizontal margins in twips. Only a whole-document replacement takes these settings.

The builder starts from the defaults of a cleared document (the control's font, the default page), whatever was loaded before. The editor adopts the result on successful return, clears the undo stack and resets `Modified`. An exception leaves the previous contents and history available. Call `AContext.Progress(Done, Total)` during long operations and call `Abort` on False. The editor routes progress to the existing load and save events and handles `EAbort` during import. Handlers run synchronously. Use the built-in readers for large files that need on-demand loading or byte-preserving round trips.

#### Exporting a selection or a file

Derive a visitor from `TTyRichVisitor` in `tyControls.RichEdit.Visitor`. The Markdown handler uses a visitor to write the document. If the walk fails or is cancelled, the handler tries to remove only the images it created that are still unchanged.

```pascal
procedure TMarkdownFormat.Save(ASource: TTyRichContent; AStream: TStream;
  AContext: TTyRichFormatContext);
var
  writer: TMarkdownWriter;
  i: Integer;
begin
  writer := TMarkdownWriter.Create;
  try
    writer.FOutput := AStream;
    writer.FFileName := AContext.FileName;
    writer.FNewImages := TStringList.Create;
    writer.FNewImages.OwnsObjects := True;
    try
      ASource.Walk(writer);
      if AContext.Cancelled then Abort;
    except
      for i := 0 to writer.FNewImages.Count - 1 do
        if writer.FNewImages.Objects[i] <> nil then
          TImageData(writer.FNewImages.Objects[i]).Rollback(writer.FNewImages[i]);
      raise;
    end;
  finally
    writer.FNewImages.Free;
    writer.Free;
  end;
end;
```

`BeginParagraph` supplies the level, the computed `ListNumber` and the displayed `ListMarker`: the file's own marker while the control shows it, the counted one once an edit has renumbered the list (a save does not bring the file's markers back). `Text` delivers one formatted run. Other callbacks delimit links, bookmarks, tables, rows and cells, and report line breaks and pictures. Use points for text and paragraph metrics and twips for table dimensions. Copy a picture with `SaveToStream` during its callback. The document is read-only throughout the walk.

```pascal
Editor.WalkContent(Visitor);
Editor.WalkContent(Editor.SelStart, Editor.SelLength, Visitor);
```

The second form includes the whole link or cell touched by the range. A merged cell appears once with its spans. To build another document, walk into a `TTyRichBuilderVisitor.Create(Builder)` and call the target editor's `SetContent(Builder)`. A regression test compares the RTF bytes before and after a walk of a document made with the builder. Pictures are copied as their bytes, whatever their format. The builder supports hidden text through `Hidden(True)`. It drops protection and baseline offsets and uses one text style per link.

Saving to a file through a handler replaces the target only after a successful write, adopts the file and clears `Modified`. `SaveToFile(Editor.SourceFile)` without a format keeps the format a handler loaded the file in, however that handler was chosen: by a signature, by an extension such as `.txt` that a built-in format also has, or with `CustomFormats` switched off since. If the final replace fails after the original file is already gone, the new content is not deleted: the temporary file stays and the exception names it. Export to a stream leaves the source and modification state alone. Exporting rich content as plain text keeps its previous behaviour.

#### HTML documents

The application registers [THTMLFormat](../../examples/classic/richedit/uhtmlformat.pas) alongside Markdown. The reader uses Free Pascal's HTML parser and recognizes common headings, paragraphs, inline styles, links, lists, merged cells, shading and the style, width and color of each cell border. Adjacent cells share an edge. Embedded PNG and JPEG images and relative image paths under the document directory are supported. The reader never runs scripts or fetches images over the network. Missing images use their alternative text.

The [writer](../../examples/classic/richedit/uhtmlwrite.pas) embeds PNG and JPEG images in a standalone UTF-8 HTML file. It rebuilds the markup from the edited content. Use Save As to keep the original if it contains style sheets, scripts or page layouts that the editor cannot represent.

#### Markdown documents

The reader and writer agree on conventions for headings, emphasis, strikeout, inline and fenced code, links, images, nested lists, block quotes and GFM tables. Font size and bold identify headings on export. The code convention uses a monospace font and shading. The sample normalizes spelling and drops cell merges. It resolves relative images under the document directory and keeps missing references as text. File output writes images alongside the document. Stream output uses the placeholder `[image]`. If the final file replacement fails after the handler returns, the image files remain on disk.

Choose a fallback for objects your format cannot represent. `Opaque` includes display text where available. A cell marked `HoldsNestedTable` exposes the inner text as paragraphs of the outer cell. The builder cannot create nested tables, headers, footers, sections, notes, comments, shapes, equations or fields other than links. File registration leaves clipboard and drag formats alone.

## 10. Large files

What is promised: a 100 MB txt and a 100 MB RTF open and edit without lag - the first screen within 1 s, any scroll position within 100 ms, a keystroke within 30 ms, memory at most three times the file's size. The one thing on the user interface's thread that grows with the document is the scan at load time; everything else touches only what is visible, or runs in the background in slices that can be cancelled (`OnLoadProgress`, `CancelLoad`, `FindNextAsync`, `ReplaceAllAsync`, `CancelFind`).

The figures of the performance suite (`TTyRichEditPerfTest`) on this machine:

| What | Time |
|---|---|
| 100 MB txt: load and first screen painted (the file just written, in the system's cache) | 338 ms |
| 100 MB txt: jump to the middle and paint | 52 ms |
| 100 MB txt: a character typed in the middle, to the end of its paint | 2.1 ms |
| 100 MB RTF: first slice loaded and first screen painted | 330 ms |
| 100 MB RTF: the rest indexed in the background (the interface stays free) | 1.5 s |
| 100 MB RTF: a character typed in the middle, to the end of its paint | 1.6 ms |
| the process's peak memory after a 100 MB load | about 180 MB |
| Tab in a table of 10,000 rows | 1.1 ms |
| all of a 100 MB txt / RTF selected: the 23 actions' first round of updates (the one asking) | 50 / 70 ms |
| an idle round after it | 0.0 ms |
| moving a selection of 50 Mi characters (drag and drop) | 314 ms |
| pasting 10 MB of RTF | 3.6 s |

(Windows 10; the machine's load during the run 3 to 5 %.)

To hold the promise on a machine of your own there is a tool beside the tests: `tools/richedit-bench` makes the 100 MB files (UTF-8 and GBK text, an RTF of text, lists and tables, an RTF of 200 pictures, one of 200,000 links, one of 2,000 equations), takes every figure five times, each in a process of its own, and prints the medians against the promise; its README lists the switches. On the machine above, with the control as it is now, none of its 94 figures is over the line: the first screen comes in 270 to 563 ms (the slowest is the GBK text, converted as it loads), any place in at most 73 ms, a keystroke in at most 2.3 ms, and the peak memory is 2.0 to 2.5 times the file for text and RTF and 1.5 times for the RTF of pictures.

What is slow - what grows with the range it changes:

- A format written over the whole document (Select All, then Bold): the command touches every paragraph, and an RTF file read on demand is parsed whole by it; over a large range the wait cursor shows.
- Copying or cutting everything, or pasting a lot: in proportion to the content.
- The synchronous `FindText`, `FindNext` and `ReplaceAll` search to the end; for a long document use `FindNextAsync` and `ReplaceAllAsync`, which run in the background in slices.
- Saving a changed large file writes all of it.

## 11. How it differs from Delphi's TRichEdit and RichMemo

The full list is the last section of [LCL differences](../lcl-differences.en.md). In short:

- it is not Windows' RichEdit: there are no `EM_` messages, `Perform(EM_…)` does nothing, and that page names what to use for each;
- positions are code points, not UTF-16 units;
- `ReadOnly` stops the user only, a program's writes still change the document; the user's actions called by code (`CutToClipboard`, `Undo` ...) do nothing with it, as in Delphi;
- `PlainText` is the document's state, and loading a text file makes it `True`;
- `OnEditRefused` reports attempts to edit protected text. `OnProtectChange` can let a single edit through. Its second and third parameters are a start and a length, not Delphi's start and end positions (§2.1). Clipboard writes are immediate. Use `OnCopy`, `OnCut` or `OnPaste` to take over an operation. There is no delayed `OnSaveClipboard` event. For `OnResizeRequest`, use `OnContentSizeChange` and `ContentHeight` (§6).
- RichMemo's `Search` goes backward by the rule of RichMemo's back ends; `ZoomFactor` is `Zoom / 100`.

## 12. Extension points

- **Events**: `OnEditRefused` (a user's action was refused; the reason is a sentence the user can be shown), `OnObjectResize` (before a picture is resized by its handles; change or refuse it), `OnDropFiles` (files dropped on the control: handle them or leave them to it), `OnFallbackFont` (a character was shown in another font), `OnLinkClick` and `OnFollowLink` (a link clicked, a bookmark about to be followed), `OnObjectClick` and `OnObjectDblClick` (a picture clicked), `OnContentSizeChange` (the content's size changed), `OnLoadProgress`, `OnSaveProgress`, `OnFindProgress`, `OnFindDone`, `OnReplaceDone`.
- **Virtual methods of `TTyCustomRichEdit`**: `CreateDocument`, `CreateDevice`, `CreateLayouter` (another document, measuring and drawing device, layouter); `RunUserEdit` (see every edit of the user); `CommandRefusal`, `EditRefused` (how a refusal is told); `PlainTextDocument`; `ShowTextMenu` (the context menu); `DoChange`, `DoSelectionChange`, `DoZoomChange`; the clipboard's reading and writing.
- **Commands**: a descendant of `TTyRichCommand` given to `Document.Execute` is one undo step.
- **The ruler**: `DrawMarker`, `DrawTickLabel` and `Snap` are virtual; `OnMarkerChanging` (can refuse a change) and `OnMarkerChanged`.
- **The actions**: a descendant overrides `UpdateOn` and `ExecuteOn`; the picture's `AskFileName` and find and replace's `ShowDialog` and `ShowNotFound` are virtual, for a program's own interface.
- **A toolbar of your own**: without these actions, `ApplyCharacterFormat`, `ApplyParagraphFormat`, the `Can…` functions, `AddHandlerOnParagraphView` (when to ask again) and `ParagraphView` are public; the ruler and the actions use only public calls like these.
