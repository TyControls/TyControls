# TyControls

TyControls provides 222 components for Lazarus on Windows, Linux, and macOS. Its visual controls use BGRABitmap for drawing and `.tycss` themes for styling.

> [中文](README.md) · [Website](https://tycontrols.github.io/) · [GitHub](https://github.com/TyControls/TyControls) · [Changelog](CHANGELOG.en.md)

![The admin example: an admin panel's analytics page](docs/images/admin.png)

### Modern desktop apps

| | | |
|---|---|---|
| **mail** folders, message list, reading pane<br>![mail](docs/images/modern-mail.png) | **music** albums, play queue, progress and volume<br>![music player](docs/images/modern-music.png) | **files** folder tree, tabs, path bar, preview<br>![file manager](docs/images/modern-files.png) |
| **message** conversations and a chat<br>![messaging](docs/images/modern-message.png) | **calendar** week view with events<br>![calendar](docs/images/modern-calendar.png) | **recipes** servings-scaled ingredients, step-by-step method<br>![recipes](docs/images/modern-recipes.png) |

The ten desktop apps in `examples/modern/` use the Modern density (`tdModern`) and a style sheet of their own, and all switch between light and dark. Every app, every view, in light and dark: see the [gallery](docs/gallery.en.md).

### Same program, different theme name

| `classic` | `win11` | `material3` |
|---|---|---|
| ![classic theme](docs/images/skin-classic.png) | ![win11 theme](docs/images/skin-win11.png) | ![material3 theme](docs/images/skin-material3.png) |

The three are one window and one code base; only the theme name differs. Themes go beyond colors: under `classic`, buttons get 3D bevels, square corners, and a gradient header band. Every built-in theme side by side: see the [gallery](docs/gallery.en.md).

### Light / dark / image themes

| Light | Dark | `green` (image theme) |
|---|---|---|
| ![light](docs/images/demo-light.png) | ![dark](docs/images/demo-dark.png) | ![green image theme](docs/images/demo-green.png) |

Light and dark are two `@mode` value sets in one theme file and can follow the OS. `green` is an image theme: translucent controls over a photo background.

### A few of the controls

| | | |
|---|---|---|
| **[`TTyStringGrid`](docs/controls/grid.md#ttystringgrid)** per-column editors: check box, rating, colour, button<br>![data grid](docs/images/grid.png) | **[`TTyTreeView`](docs/controls/treeview.md)** virtual tree, multi-column, tri-state checks<br>![virtual tree](docs/images/treeview.png) | **Rich input controls** numeric / currency / mask / slider / calculator<br>![rich input](docs/images/inputs.png) |
| **[`TTyChart`](docs/controls/chart.md)** line, bar, pie, donut<br>![chart](docs/images/chart.png) | **[`TTyRibbon`](docs/controls/ribbon.md#ttyribbon)** ribbon, quick access toolbar, Alt key tips<br>![ribbon](docs/images/ribbon.png) | **[`TTyCalendar`](docs/controls/calendar.md)** week numbers, today highlight, selectable range<br>![calendar](docs/images/calendar.png) |
| **[`TTyDBGrid`](docs/controls/dbgrid.md)** a grid on a dataset: check boxes, lookup lists, formatted amounts, multiselect<br>![data-aware grid](docs/images/dbgrid.png) | **[`TTyPropertyGrid`](docs/controls/propertygrid.md)** inspects whichever control you click and writes edits back<br>![property grid](docs/images/propertygrid.png) | **Multi-thumb track bars** ranges, several values, gradient stops<br>![multi-thumb track bars](docs/images/trackbar.png) |

Every example, every tab page, in light and dark: see the [gallery](docs/gallery.en.md).

---

## Features

- **222 components** cover buttons, inputs, lists, grids, virtual trees, ribbons, calendars, and shell browsing. The Dialogs palette page has 26 components and Data Controls has 24.
- **Data-aware controls** in `tycontrols_db` connect to a dataset through `TDataSource`. Set `DataField` on field controls to choose a field. [`TTyDBGrid`](docs/controls/dbgrid.md) supports browsing and editing records much like LCL’s `TDBGrid`.
- **Print dialogs**: a separate package, `tycontrols_print`, with themed print, printer setup and page setup dialogs that work on Lazarus's `Printer`
- **Property grid**: [`TTyPropertyGrid`](docs/controls/propertygrid.md) lists any object's published properties at run time and writes edits straight back, with multiselect, a name filter and categories
- **Terminal**: [`TTyTerminalView`](docs/controls/terminal.md) parses output and encodes keys after xterm.js; in the example, hooked up to ConPTY / a PTY, it is a working shell window
- **Made to be subclassed**: most controls come in two layers, `TTyCustomXxx` (the implementation, nothing published) and `TTyXxx` (the one on the palette), so a wrapper shows only the properties you choose; a subclass keeps its parent's theme styling and can register a theme key of its own to be styled separately, see [subclassing.en.md](docs/subclassing.en.md)
- **Cross-platform forms** share code and themes across Windows, Linux, and macOS. The `system` theme can follow the operating system’s light or dark mode and accent color.
- **Runtime theming** lets you switch between 17 built-in themes or reload an external `.tycss` file after editing it.
- **Classic and modern looks**: from Win95 / XP bevels to Win11 / Material flat design, with a switchable control-density scale
- **HiDPI**: vector drawing stays crisp at any scale; DPI adapts automatically when dragging across monitors
- **Full designer support**: palette drag-and-drop, container controls you drop into directly, live theme preview at design time, File → New project templates
- **[Bundled Lucide icons](docs/controls/lucide.en.md)** have 2,022 names including aliases. The font is embedded only when you use its unit.
- **English and Chinese UI**, gettext `.po` translations
- **10,000+ unit tests**, whole suite leak-free

## Supported platforms

| Platform | Widgetset |
|---|---|
| Windows | Win32 / Win64 |
| Linux | GTK2, Qt5, Qt6, and GTK3. See [GTK3 limitations on Wayland and with older Lazarus versions](docs/known-issues.en.md) |
| macOS | Cocoa |

Requires Lazarus 3.0+, FPC 3.2.2+, and BGRABitmap (OPM package `BGRABitmapPack`).

---

## Quick start

**1. Install the package**

Open `tycontrols_dt.lpk` in Lazarus and click **Use → Install**; the IDE rebuilds and restarts. The runtime packages `tycontrols.lpk`, `tycontrols_db.lpk` (the data-aware controls) and `tycontrols_print.lpk` (the print dialogs) install automatically as dependencies.

**2. New project**

**File → New… → Project → TyControls Application**

The template creates a main form with a custom-drawn title bar and a style controller already wired up; put your controls straight on the form. Forms from 3.x keep their controls in a `Surface`; they still work in 4.x, and the [TTyForm docs](docs/controls/ttyform.md) say how to move them off it. To add a form to an existing project, use **File → New… → Form → TyControls Form**; for a view you embed elsewhere, use **TyControls Frame** ([`TTyFrame`](docs/controls/frame.md)).

**3. Switch themes**

Select the [`TTyStyleController`](docs/controls/stylecontroller.md) on the form and set `ThemeName` to any built-in theme name. The designer updates immediately; change the same property at runtime to hot-swap. The template's `.lpr` already calls `TyRegisterBuiltinThemes` at startup; a project set up another way needs that line too, or a built-in theme picked by name shows only in the designer.

Full walkthrough: [docs/getting-started.en.md](docs/getting-started.en.md).

---

## Control list

The 17 palette pages contain 222 controls. Select a control name to see its usage, properties, and events. Links open the English reference where available and the Chinese reference otherwise. You can also browse the [control index](docs/controls/README.md).

### Core · `TyControls` (2)

| Control | Description |
|---|---|
| [`TTyStyleController`](docs/controls/stylecontroller.md) | Style controller: loads themes, switches density, follows OS light/dark |
| [`TTyNativeStyler`](docs/controls/nativestyler.md) | Themes native / third-party LCL controls to match |

### Buttons · `TyControls Buttons` (8)

| Control | Description |
|---|---|
| [`TTyButton`](docs/controls/button.md) | Button with primary / danger / ghost variants and a numeric badge |
| [`TTyGlyphButton`](docs/controls/glyphbuttons.md) | Button with an icon |
| [`TTyGlyphContainerButton`](docs/controls/glyphbuttons.md#ttyglyphcontainerbutton) | Square icon-only button, typical on toolbars |
| [`TTySpeedButton`](docs/controls/glyphbuttons.md#32-ttyspeedbutton-额外新增) | Shortcut button that can stay pressed |
| [`TTyDropDownButton`](docs/controls/dropbuttons.md#ttydropdownbutton) | Split button with a main command and a dropdown arrow |
| [`TTyMenuButton`](docs/controls/dropbuttons.md#ttymenubutton) | The whole button is the dropdown trigger |
| [`TTyColorButton`](docs/controls/colorbutton.md) | Button that shows and picks a color |
| [`TTyButtonGroup`](docs/controls/buttongroup.md) | Segmented bar; adjacent segments share edges, one selected |

### Labels & marks · `TyControls Labels` (7)

| Control | Description |
|---|---|
| [`TTyLabel`](docs/controls/label.md) | Text label with word wrap (including per-glyph CJK breaking) and mnemonics |
| [`TTyHtmlLabel`](docs/controls/htmllabel.md) | Label supporting an inline HTML subset (bold / italic / link / color) |
| [`TTyLinkLabel`](docs/controls/linklabel.md) | Hyperlink text |
| [`TTyShadowLabel`](docs/controls/shadowlabel.md) | Label with a drop shadow |
| [`TTyGlowLabel`](docs/controls/glowlabel.md) | Label with a glow outline |
| [`TTyTag`](docs/controls/tag.md) | Closable tag pill |
| [`TTyBadge`](docs/controls/badge.md) | Numeric / dot badge that can attach to any control |

### Text & numeric input · `TyControls Edits` (23)

| Control | Description |
|---|---|
| [`TTyEdit`](docs/controls/edit.md) | Single-line edit: selection, clipboard, word navigation |
| [`TTyLabeledEdit`](docs/controls/labelededit.md) | Single-line edit with an attached label on any of its four sides |
| [`TTyMemo`](docs/controls/memo.md) | Multi-line edit |
| [`TTyRichEdit`](docs/controls/richedit.en.md) | Edit 100 MB RTF and plain text files with support for formatting, lists, tables, images, links, and bookmarks. Select cells, resize rows and columns, and set table backgrounds and borders. Build home or help pages with `TTyRichBuilder` |
| [`TTyRichEditRuler`](docs/controls/richedit.en.md#3-the-ruler-ttyricheditruler) | Ruler with draggable paragraph indents and tab stops |
| [`TTyTerminalView`](docs/controls/terminal.md) | Terminal: draws a program's output and encodes keys for the host, after xterm.js; its own colour scheme if wanted (reads and writes Windows Terminal's format); hooks for in-band protocols and for the parser (ZModem send and receive in the example) |
| [`TTySpinEdit`](docs/controls/spinedit.md) | Integer spinner |
| [`TTyFloatSpinEdit`](docs/controls/floatspinedit.md) | Decimal spinner; the step can be less than 1 |
| [`TTyNumericEdit`](docs/controls/numericedit.md) | Numeric field with support for negative values, decimals, and optional digit grouping |
| [`TTyCurrencyEdit`](docs/controls/currencyedit.md) | Currency field |
| [`TTyMaskEdit`](docs/controls/maskedit.md) | Masked input (phone, ID, date) |
| [`TTyURLEdit`](docs/controls/urledit.md) | URL field with a trailing open button |
| [`TTyEditButton`](docs/controls/editbutton.md) | Edit with buttons inside it, the usual "…" picker; the button on the left or the right, and an optional second one |
| [`TTyFileNameEdit`](docs/controls/filenameedit.md) | File name edit whose button opens the themed open / save dialog |
| [`TTyDirectoryEdit`](docs/controls/directoryedit.md) | Folder edit whose button opens the themed folder picker |
| [`TTyComboEdit`](docs/controls/comboedit.md) | Edit plus a dropdown arrow; you decide what drops down |
| [`TTySearchBox`](docs/controls/searchbox.md) | Search field: Enter or the magnifier searches, optionally after a typing pause; a clear button while there is text |
| [`TTyHotKey`](docs/controls/hotkey.md) | Shortcut field: press a key combination to set it; shown in the UI language |
| [`TTyTrackEdit`](docs/controls/trackedit.md) | Numeric field with an inline slider |
| [`TTyCalcEdit`](docs/controls/calcedit.md) | Field with an inline calculator |
| [`TTyCalcCurrencyEdit`](docs/controls/calcedit.md#ttycalccurrencyedit) | Currency calculator field |
| [`TTyCalculator`](docs/controls/calculator.md) | Standalone calculator panel |
| [`TTyUpDown`](docs/controls/updown.md) | Standalone up/down spinner, bindable to another control |

### Choices & switches · `TyControls Choices` (6)

| Control | Description |
|---|---|
| [`TTyCheckBox`](docs/controls/checkbox.md) | Check box, tri-state capable |
| [`TTyRadioButton`](docs/controls/radiobutton.md) | Radio button |
| [`TTyToggleSwitch`](docs/controls/toggleswitch.md) | Toggle switch |
| [`TTyRadioGroup`](docs/controls/radiogroup.md) | Titled radio group |
| [`TTyCheckGroup`](docs/controls/checkgroup.md) | Titled check-box group |
| [`TTySegmented`](docs/controls/segmented.md) | Segmented control |

### Lists & dropdowns · `TyControls Lists` (17)

| Control | Description |
|---|---|
| [`TTyComboBox`](docs/controls/combobox.md) | Combo box, editable, with prefix autocomplete |
| [`TTyControlList`](docs/controls/controllist.md) | Virtual list with a single reusable item template |
| [`TTyControlListButton`](docs/controls/controllist.md#条目内的按钮) | Button in a virtual list item |
| [`TTyListBox`](docs/controls/listbox.md) | List box |
| [`TTyCheckListBox`](docs/controls/checklistbox.en.md) | Three-state checkboxes, headers, and per-row enablement with initial states saved in the form designer |
| [`TTyMRUComboBox`](docs/controls/mrucombobox.md) | Combo box that remembers recent entries |
| [`TTyComboBoxEx`](docs/controls/comboboxex.md) | Combo box with a per-item image |
| [`TTyOfficeComboBox`](docs/controls/officecombobox.md) | Combo box with group headers |
| [`TTyOfficeListBox`](docs/controls/officelistbox.md) | List with group headers |
| [`TTyAdvancedComboBox`](docs/controls/advancedcombobox.md) | Combo box with a title, subtitle, and icon per item |
| [`TTyAdvancedListBox`](docs/controls/advancedlistbox.md) | Rich two-line list |
| [`TTyCheckComboBox`](docs/controls/checkcombobox.md) | Multi-select combo box |
| [`TTyValueListEditor`](docs/controls/valuelisteditor.md) | Name/value editor: key on the left, value on the right, editor kind per row |
| [`TTyPropertyGrid`](docs/controls/propertygrid.md) | Property grid: lists an object's published properties and writes edits straight back |
| [`TTyTransfer`](docs/controls/transfer.md) | Dual-list transfer |
| [`TTyTreeSelect`](docs/controls/treeselect.md) | Selector whose dropdown is a tree |
| [`TTyCascader`](docs/controls/cascader.md) | Cascading multi-column selector |

### Color / font / file pickers · `TyControls Pickers` (12)

| Control | Description |
|---|---|
| [`TTyColorBox`](docs/controls/colorbox.md) | Color dropdown |
| [`TTyColorComboBox`](docs/controls/colorcombobox.md) | Color dropdown with a trailing More… entry opening the color dialog |
| [`TTyColorListBox`](docs/controls/colorlistbox.md) | Color list |
| [`TTyColorGrid`](docs/controls/colorgrid.md) | Swatch grid palette |
| [`TTyColorPalette`](docs/controls/colorpalette.md) | Office-style colour card |
| [`TTyLColorPicker`](docs/controls/lcolorpicker.md) | Lightness bar picker |
| [`TTyHSColorPicker`](docs/controls/hscolorpicker.md) | Hue / saturation picker |
| [`TTyFontComboBox`](docs/controls/fontcombobox.md) | Font dropdown; each item previews in its own typeface |
| [`TTyFontListBox`](docs/controls/fontlistbox.md) | Font list |
| [`TTyFontSizeComboBox`](docs/controls/fontsizecombobox.md) | Font-size dropdown |
| [`TTyFilterComboBox`](docs/controls/filtercombobox.md) | File-type filter dropdown |
| [`TTyShellComboBox`](docs/controls/shellcombobox.md) | Directory dropdown |

### Gauges & indicators · `TyControls Gauges` (12)

| Control | Description |
|---|---|
| [`TTyGauge`](docs/controls/gauge.md) | Gauge: linear / arc / ring |
| [`TTyMeter`](docs/controls/meter.md) | Needle gauge |
| [`TTyLevelMeter`](docs/controls/levelmeter.md) | VU meter with lit segments and peak hold |
| [`TTyDial`](docs/controls/dial.md) | Rotary knob |
| [`TTyGearDial`](docs/controls/geardial.md) | Knob with a toothed rim |
| [`TTyAnalogClock`](docs/controls/analogclock.md) | Analog clock |
| [`TTyCircularProgress`](docs/controls/circularprogress.md) | Ring progress |
| [`TTyActivityIndicator`](docs/controls/activityindicator.md) | Spinning busy ring |
| [`TTyActivityBar`](docs/controls/activitybar.md) | Indeterminate progress bar |
| [`TTyGearActivityIndicator`](docs/controls/gearactivityindicator.md) | Gear-shaped busy indicator |
| [`TTySparkline`](docs/controls/sparkline.md) | Mini trend chart |
| [`TTyRating`](docs/controls/rating.md) | Star rating |

### Bars · `TyControls Bars` (19)

| Control | Description |
|---|---|
| [`TTyTrackBar`](docs/controls/trackbar.md) | Slider |
| [`TTyRangeTrackBar`](docs/controls/multitrackbar.md#ttyrangetrackbar) | Range slider: one or more draggable ranges on one track |
| [`TTyMultiTrackBar`](docs/controls/multitrackbar.md#ttymultitrackbar) | Multi-value slider: each thumb with its own colour, hint and style; the stretches between them can be coloured |
| [`TTyGradientTrackBar`](docs/controls/multitrackbar.md#ttygradienttrackbar) | Gradient stop editor: the track shows the gradient; click to add a stop, drag one off to remove it, double-click to change its colour |
| [`TTyProgressBar`](docs/controls/progressbar.md) | Progress bar |
| [`TTyScrollBar`](docs/controls/scrollbar.md) | Scroll bar; can fade out when idle, per theme or per control (`AutoHide`) |
| [`TTyStatusBar`](docs/controls/statusbar.md) | Status bar |
| [`TTyToolBar`](docs/controls/toolbar.md) | Toolbar |
| [`TTyToolButton`](docs/controls/toolbar.md#ttytoolbutton) | Toolbar button: six styles (command / toggle / dropdown / grouped / separator, …) |
| [`TTyColorToolButton`](docs/controls/colortoolbutton.md) | Colour tool button: a colour bar under the glyph, a click applies the colour, the arrow drops a colour card |
| [`TTyToolSeparator`](docs/controls/toolbar.md#ttytoolseparator) | Toolbar separator |
| [`TTyToolBarEx`](docs/controls/toolbarex.md) | Toolbar that folds overflow into a menu |
| [`TTyControlBar`](docs/controls/controlbar.md) | Container that wraps children into bands |
| [`TTyCoolBar`](docs/controls/coolbar.md) | Draggable band container |
| [`TTyAlert`](docs/controls/alert.md) | Inline alert: info / success / warning / error |
| [`TTyPagination`](docs/controls/pagination.md) | Pager |
| [`TTySteps`](docs/controls/steps.md) | Step bar |
| [`TTyBreadcrumb`](docs/controls/breadcrumb.md) | Breadcrumb trail |
| [`TTyHeaderControl`](docs/controls/headercontrol.md) | Standalone column header strip |

### Containers & layout · `TyControls Containers` (29)

| Control | Description |
|---|---|
| [`TTyPanel`](docs/controls/panel.md) | Panel |
| [`TTyGroupBox`](docs/controls/groupbox.md) | Group box |
| [`TTyCard`](docs/controls/card.md) | Card: title / content / actions |
| [`TTyExPanel`](docs/controls/expanel.md) | Collapsible panel |
| [`TTyExPanelActions`](docs/controls/expanel.md#标题栏操作区) | Action area in a collapsible panel's header, for that section's own buttons |
| [`TTyPageScroller`](docs/controls/pagescroller.md) | Scroll arrows at the ends of one child, shown only while it does not fit |
| [`TTyAccordion`](docs/controls/accordion.md) | Stacks collapsible panels as the sections of a side bar: height shared by weight, draggable boundaries, savable layout |
| [`TTyScrollBox`](docs/controls/scrollbox.md) | Scrollable container |
| [`TTyScrollPanel`](docs/controls/scrollpanel.md) | Container that auto-scrolls near its edges |
| [`TTyGridPanel`](docs/controls/gridpanel.md) | Designer grid container; drop controls straight into its cells; cells span columns and rows, tracks can fit their content |
| [`TTyRelativePanel`](docs/controls/relativepanel.md) | Layout by relative rules, set in the Object Inspector: several siblings per control, stretching between two edges |
| [`TTyFlowPanel`](docs/controls/flowpanel.md) | Flow panel: controls follow each other and wrap when a line is full, like `TFlowPanel` |
| [`TTyStackPanel`](docs/controls/stackpanel.md) | Stack panel: controls one after another, each placed at the start, centre or end or stretched, like VCL's `TStackPanel` |
| [`TTyPageControl`](docs/controls/pagecontrol.md) | Page container; drop controls straight onto its pages |
| [`TTyTabSheet`](docs/controls/pagecontrol.md#ttytabsheet) | One page of a [`TTyPageControl`](docs/controls/pagecontrol.md) |
| [`TTyTabSet`](docs/controls/tabset.en.md) | Standalone tab strip with per-tab visibility and enablement, plus multi-selection. The application manages the content |
| [`TTySplitter`](docs/controls/splitter.md) | Splitter |
| [`TTyBevel`](docs/controls/bevel.md) | Decorative bevel |
| [`TTyDivider`](docs/controls/divider.md) | Divider line, optionally captioned |
| [`TTyPaintPanel`](docs/controls/paintpanel.md) | Custom drawing panel whose `OnPaintSurface` event supplies a `TTyPainter` and the content rectangle |
| [`TTySizeBox`](docs/controls/sizebox.md) | Bottom-right size grip |
| [`TTyToolGroupPanel`](docs/controls/toolgrouppanel.md) | Tool group container |
| [`TTyListGroupPanel`](docs/controls/listgrouppanel.md) | Grouped list with collapsible groups, separators, batch updates, and visibility and enablement for groups and items |
| [`TTySplitView`](docs/controls/splitview.md) | Collapsible side pane: docked beside the content or floating over it, closed away or to a narrow strip, animated |
| [`TTyNavigationView`](docs/controls/navigationview.md) | Vertical navigation list: icon and caption, icon only, or icon over a short caption; a menu button collapses it, and in a split view it follows the pane |
| [`TTyTitleBar`](docs/controls/titlebar.md) | Custom-drawn title bar, pairs with [`TTyForm`](docs/controls/ttyform.md) |
| [`TTyEmpty`](docs/controls/empty.md) | Empty state: illustration + text + action button |
| [`TTyToolWindowBar`](docs/controls/toolwindows.md#ttytoolwindowbar) | IDE-style side or bottom bar; tool windows move between sides and the layout can be saved |
| [`TTyToolWindowManager`](docs/controls/toolwindows.md#ttytoolwindowmanager) | Links the bars: dragging windows across, saving and restoring the layout |

### Data views · `TyControls Data Views` (11)

| Control | Description |
|---|---|
| [`TTyStringGrid`](docs/controls/grid.md#ttystringgrid) | Data grid: freezing, virtualization, editing, filtering, grouping, undo/redo |
| [`TTyDrawGrid`](docs/controls/grid.md#ttydrawgrid) | Grid that requests text or custom drawing on demand and leaves data storage to the application |
| [`TTyTreeView`](docs/controls/treeview.md) | Virtual tree, million-node capable; multi-column, tri-state checks, inline edit, drag-drop |
| [`TTyListView`](docs/controls/listview.md) | Five views including report, icon, and tile, with grouping and virtual mode |
| [`TTyShellChangeNotifier`](docs/controls/shellchangenotifier.md) | Notify the application of changes in a directory |
| [`TTyShellTreeView`](docs/controls/shelltreeview.md) | File-system directory tree |
| [`TTyShellListView`](docs/controls/shelllistview.md) | File-system file list |
| [`TTyCalendar`](docs/controls/calendar.md) | Calendar with day, month, year, and decade views |
| [`TTyDateTimePicker`](docs/controls/datetimepicker.md) | Date-time picker with null-date support |
| [`TTyImageView`](docs/controls/imageview.md) | Image viewer: pan, zoom, filters |
| [`TTyPreviewBox`](docs/controls/previewbox.md) | File preview pane |

### Data-aware · `TyControls Data Controls` (24)

See the [data binding guide](docs/controls/dbcontrols.md) for field binding, null values, and when controls in `tycontrols_db` write changes back.

| Control | Description |
|---|---|
| [`TTyDBNavigator`](docs/controls/dbcontrols.md#ttydbnavigator) | Record navigator: first / prior / next / last, insert, delete, edit, post, cancel, refresh |
| [`TTyDBText`](docs/controls/dbcontrols.md#ttydbtext) | Label showing a field's value |
| [`TTyDBEdit`](docs/controls/dbcontrols.md#ttydbedit) | Single-line edit bound to a field |
| [`TTyDBMaskEdit`](docs/controls/dbcontrols.md#ttydbmaskedit) | Masked edit; takes the field's `EditMask` by default |
| [`TTyDBNumericEdit`](docs/controls/dbcontrols.md#ttydbnumericedit) | Number edit that reads and writes the field as a number |
| [`TTyDBCurrencyEdit`](docs/controls/dbcontrols.md#ttydbcurrencyedit) | Currency edit that reads and writes the field as a number |
| [`TTyDBSpinEdit`](docs/controls/dbcontrols.md#ttydbspinedit) | Integer spin edit |
| [`TTyDBFloatSpinEdit`](docs/controls/dbcontrols.md#ttydbfloatspinedit) | Decimal spin edit |
| [`TTyDBMemo`](docs/controls/dbcontrols.md#ttydbmemo) | Multi-line edit bound to a memo field |
| [`TTyDBCheckBox`](docs/controls/dbcontrols.md#ttydbcheckbox) | Check box; `ValueChecked` / `ValueUnchecked` map the field, NULL shows grayed |
| [`TTyDBToggleSwitch`](docs/controls/dbcontrols.md#ttydbtoggleswitch) | Switch, mapped like the check box |
| [`TTyDBRadioGroup`](docs/controls/dbcontrols.md#ttydbradiogroup) | Radio group; `Values` map the field |
| [`TTyDBSegmented`](docs/controls/dbcontrols.md#ttydbsegmented) | Segmented control; `Values` map the field |
| [`TTyDBRating`](docs/controls/dbcontrols.md#ttydbrating) | Star rating bound to a number field |
| [`TTyDBComboBox`](docs/controls/dbcontrols.md#ttydbcombobox) | Combo box: pick or type the field's value |
| [`TTyDBLookupComboBox`](docs/controls/dbcontrols.md#ttydblookupcombobox) | Lookup combo: lists another table's rows, writes the key |
| [`TTyDBListBox`](docs/controls/dbcontrols.md#ttydblistbox) | List box; the selected item is the field's value |
| [`TTyDBLookupListBox`](docs/controls/dbcontrols.md#ttydblookuplistbox) | Lookup list |
| [`TTyDBImage`](docs/controls/dbcontrols.md#ttydbimage) | Picture bound to a blob field; reads and writes LCL `TDBImage`'s format |
| [`TTyDBDateTimePicker`](docs/controls/dbcontrols.md#ttydbdatetimepicker) | Date-time picker with null-date support |
| [`TTyDBCalendar`](docs/controls/dbcontrols.md#ttydbcalendar) | Calendar whose picked day is written back to the field |
| [`TTyDBRichEdit`](docs/controls/dbcontrols.md#ttydbrichedit) | Edit formatted or plain text in a field |
| [`TTyDBCtrlGrid`](docs/controls/dbctrlgrid.md) | Repeat one panel of data-aware controls for each record |
| [`TTyDBGrid`](docs/controls/dbgrid.md) | Data grid: a row per record, in-place editing, insert, delete, multiselect; behaves like LCL's `TDBGrid` |

### Menus · `TyControls Menus` (4)

| Control | Description |
|---|---|
| [`TTyMenuBar`](docs/controls/menu.md#ttymenubar) | Main menu bar |
| [`TTyPopupMenu`](docs/controls/menu.md#ttypopupmenu) | Context menu |
| [`TTyImagesMenu`](docs/controls/menu.md#ttyimagesmenu) | Context menu with an icon column fed by an image list |
| [`TTyMenuEx`](docs/controls/menu.md#ttymenuex) | Enhanced context menu: section headers and a side banner on top of the icon column |

### Ribbon · `TyControls Ribbon` (7)

| Control | Description |
|---|---|
| [`TTyRibbon`](docs/controls/ribbon.md#ttyribbon) | The ribbon itself |
| [`TTyRibbonPage`](docs/controls/ribbon.md#ttyribbonpage) | Ribbon page |
| [`TTyRibbonGroup`](docs/controls/ribbon.md#ttyribbongroup) | Group within a page |
| [`TTyRibbonAppMenu`](docs/controls/ribbonappmenu.md) | Application (File) button |
| [`TTyRibbonQuickAccess`](docs/controls/ribbonquickaccess.md) | Quick access toolbar |
| [`TTyRibbonGallery`](docs/controls/ribbongallery.md) | Gallery that expands into a popup grid |
| [`TTyRibbonBackstage`](docs/controls/ribbonbackstage.md) | Full-window backstage view |

### Images & hints · `TyControls Images` (11)

| Control | Description |
|---|---|
| [`TTyIconFont`](docs/controls/iconfont.md) | Icon font: vector icons by codepoint or name, themed |
| [`TTyLucideIconFont`](docs/controls/lucide.en.md#ttylucideiconfont) | The bundled Lucide icon font, ready to use |
| [`TTyCharImage`](docs/controls/charimage.md) | Uses one icon-font glyph as an image |
| [`TTyImage`](docs/controls/image.md) | Image control |
| [`TTyGlyphImageList`](docs/controls/glyphimagelist.md) | Image list driven by an icon font (deprecated in 4.0: use [`TTyVirtualImageList`](docs/controls/imagecollection.md#4-ttyvirtualimagelist-api) with `IconFont`) |
| [`TTyImageCollection`](docs/controls/imagecollection.md#3-ttyimagecollection-api) | Multi-resolution image set, picked per DPI |
| [`TTyLucideImageList`](docs/controls/lucide.en.md#ttylucideimagelist) | Image list of the bundled Lucide icons, picked by name |
| [`TTyVirtualImageList`](docs/controls/imagecollection.md#4-ttyvirtualimagelist-api) | Renders any size on demand; it is a standard `TCustomImageList`, assignable to any control, addressable by image name; can list every image of its collection and follows edits to it |
| [`TTyHint`](docs/controls/hint.md) | Themed tooltip |
| [`TTyBalloonHint`](docs/controls/balloonhint.md) | Balloon tooltip with a pointer |
| [`TTyPopover`](docs/controls/popover.md) | Popover that hosts controls |

**[Bundled Lucide icons](docs/controls/lucide.en.md)** provide 2,022 names including aliases. Add `tyControls.Icons.Lucide` to your `uses` clause to select icons by name.

```pascal
CharImage1.IconFont  := TyLucideFont;
CharImage1.GlyphName := 'house';
```

The font is embedded in the unit — nothing to ship or install, and it costs nothing if you don't use it. [`TTyLucideImageList`](docs/controls/lucide.en.md#ttylucideimagelist) on the palette works as a drop-in image list. Licensed ISC / MIT with no attribution required at runtime; just ship [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) with your release.

### Shapes & charts · `TyControls Shapes & Charts` (4)

| Control | Description |
|---|---|
| [`TTyShape`](docs/controls/shape.md) | Vector shape: 15 kinds (rectangle / circle / triangle / diamond / star, …) plus custom polygons |
| [`TTyStarShape`](docs/controls/starshape.md) | Star with a configurable point count |
| [`TTyArrow`](docs/controls/arrow.md) | Directional arrow |
| [`TTyChart`](docs/controls/chart.md) | Line, bar, pie, and doughnut charts |

The advanced chart is in a separate project, [TyAdvanceChart](https://github.com/ACTom/TyAdvanceChart).

### Dialogs · `TyControls Dialogs` (26)

| Control | Description |
|---|---|
| [`TTyMessage`](docs/controls/dialogs.md#ttymessage) | Message box |
| [`TTyInputDialog`](docs/controls/dialogs.md#ttyinputdialog) | Text input dialog |
| [`TTyPasswordDialog`](docs/controls/dialogs.md#ttypassworddialog) | Password dialog |
| [`TTyTextDialog`](docs/controls/dialogs.md#ttytextdialog) | Multi-line text dialog |
| [`TTySelectValueDialog`](docs/controls/dialogs.md#ttyselectvaluedialog) | Pick-from-a-list dialog |
| [`TTySelectPathDialog`](docs/controls/dialogs.md#ttyselectpathdialog) | Folder picker |
| [`TTyColorDialog`](docs/controls/dialogs.md#ttycolordialog) | Color picker: HSV / RGB / CMYK / alpha |
| [`TTyFontDialog`](docs/controls/dialogs.md#ttyfontdialog) | Font dialog with live preview |
| [`TTyFindDialog`](docs/controls/dialogs.md#ttyfinddialog) | Find dialog |
| [`TTyReplaceDialog`](docs/controls/dialogs.md#ttyreplacedialog) | Find-and-replace dialog |
| [`TTyProgressDialog`](docs/controls/dialogs.md#ttyprogressdialog) | Progress dialog |
| [`TTyAboutDialog`](docs/controls/dialogs.md#ttyaboutdialog) | About box |
| [`TTyOpenDialog`](docs/controls/filedialog.md#ttyopendialog) | Open a file with optional [`AutoRefresh`](docs/controls/filedialog.md#自动刷新) for the current folder, off by default |
| [`TTySaveDialog`](docs/controls/filedialog.md#ttysavedialog) | Save a file with optional [`AutoRefresh`](docs/controls/filedialog.md#自动刷新) for the current folder, off by default |
| [`TTyOpenPictureDialog`](docs/controls/filedialog.md#ttyopenpicturedialog) | Open an image with a preview on the right |
| [`TTySavePictureDialog`](docs/controls/filedialog.md#ttysavepicturedialog) | Save an image with a preview on the right |
| [`TTyOpenPreviewDialog`](docs/controls/filedialog.md#ttyopenpreviewdialog) | Open dialog with a custom preview pane |
| [`TTySavePreviewDialog`](docs/controls/filedialog.md#ttysavepreviewdialog) | Save dialog with a custom preview pane |
| [`TTyOpenTextFileDialog`](docs/controls/filedialog.md#ttyopentextfiledialog) | Open a text file and choose its encoding |
| [`TTySaveTextFileDialog`](docs/controls/filedialog.md#ttysavetextfiledialog) | Save a text file with the chosen encoding |
| [`TTyTaskDialog`](docs/controls/taskdialog.md) | Task dialog with command links, radio buttons, expandable details, and progress |
| [`TTyNotification`](docs/controls/notification.md) | Notification that appears in a screen corner and closes automatically |
| [`TTyIconBrowserDialog`](docs/controls/dialogs.md#ttyiconbrowserdialog) | Icon browser |
| [`TTyPrintDialog`](docs/controls/printdialog.md) | Print dialog (`tycontrols_print` package) |
| [`TTyPrinterSetupDialog`](docs/controls/printersetupdialog.md) | Printer setup dialog (`tycontrols_print` package) |
| [`TTyPageSetupDialog`](docs/controls/pagesetupdialog.md) | Page setup dialog with a page preview (`tycontrols_print` package) |

Use the Lazarus New dialog to create a [`TTyForm`](docs/controls/ttyform.md) or [`TTyFrame`](docs/controls/frame.md).

---

## Themes

Built-in themes are compiled into the binary, so apps switch by name without shipping a `themes/` folder:

| Theme | Description |
|---|---|
| `default` | Neutral base, light and dark in one file |
| `system` | Follows the OS light/dark and accent color |
| `win11` `win10` `xp` `classic` `aero` | Windows generations |
| `macos` `adwaita` `breeze` `ubuntu` | macOS and Linux desktops |
| `material3` `fluent` `antdesign` `bootstrap` | Common design systems |
| `office` | Office style |
| `showcase` | Showcase theme |

The [`green` image theme](themes/green.tycss) and the [color palettes](themes/palettes/) are available as separate files. All themes share the same semantic variables. Set `--accent` at runtime to use your own brand color.

The [theme guide](docs/themes.en.md) covers switching between built-in themes and writing your own. See the [TyCSS reference](docs/tycss-reference.en.md) for syntax and properties.

The repository also has a theme editor, `tools/themebuilder`: the preview follows as you type, and a language model can draft or change a theme from a sentence. See [docs/themebuilder.en.md](docs/themebuilder.en.md).

---

## Examples

Build any of the 63 examples with `lazbuild examples/<group>/<name>/<project>.lpi`. There are 53 classic examples under `examples/classic/` and ten desktop apps using the Modern density (`tdModern`) under `examples/modern/`. They show English or Chinese text to match the OS. Each classic example has a theme picker and a dark mode switch in its title bar. The modern apps have their own stylesheets and also support dark mode.

**Modern desktop apps** (`examples/modern/`)

| Example | Contents |
|---|---|
| [admin](examples/modern/admin/) | Admin console: grouped side navigation (analytics, system management, logs, monitoring, workflow and more), user and role tables, paging, charts, record and deactivation dialogs, accent colours; a step-by-step new request form (tree select, cascader, transfer), my requests with approval progress, tags and ratings, and an alerts page (alert bars, pop-up notifications, popover confirmations, a notification bell with a badge) |
| [board](examples/modern/board/) | Project board: to do, in progress, in review and done columns; filter by tag, search, edit a task and its checklist |
| [calendar](examples/modern/calendar/) | Calendar: month and week views, calendars shown or hidden by check box; create, edit and delete events (all day, start and end, location, notes) |
| [chat](examples/modern/chat/) | Chat and contacts with a conversation list, grouped contacts, and an emoji menu. Choose Enter or Ctrl+Enter in the settings window to send messages |
| [energy](examples/modern/energy/) | Campus energy dashboard with live power flow, supply mix, zone loads and daily, weekly and monthly comparisons. Pause the simulation or press F11 for full screen |
| [files](examples/modern/files/) | File manager: folder tree, tabs, a breadcrumb path, details and icon views, image and text preview on the right; ships a sample folder |
| [mail](examples/modern/mail/) | Mail: folders, message list, reading pane; star, read and unread, archive, delete and restore; compose and reply ("sent" locally only) |
| [message](examples/modern/message/) | Messaging: chats, contacts, favourites and discover pages; add friends, contact notes and permissions, preview and save photo and PDF attachments |
| [music](examples/modern/music/) | Music player: albums and all tracks, search, play queue, progress and volume; plays its bundled WAV tracks on Windows and opens local WAV files |
| [recipes](examples/modern/recipes/) | Recipes: recipe cards, search and category filters, ingredients scaled to the servings, step-by-step method, shopping list |

**Showcases**

| Example | Contents |
|---|---|
| [dbcontrols](examples/classic/dbcontrols/) | Browse and edit fields, lookups, photos, repeating record cards ([`TTyDBCtrlGrid`](docs/controls/dbctrlgrid.md)) and rich text ([`TTyDBRichEdit`](docs/controls/dbcontrols.md#ttydbrichedit)) on one in-memory table |
| [dbgrid](examples/classic/dbgrid/) | Data grid: a thousand orders, design-time columns (check box, lookup, memo, formatted amount), sorting by title click, deleting a multiselection, a read-only switch |
| [demo](examples/classic/demo/) | Overview: fifty-odd everyday controls in one window; the toolbar switches theme, light/dark, accent colour and density, and can watch the theme file for changes |
| [dialogs](examples/classic/dialogs/) | Messages, input, colour, font, find and replace, progress, About, icon browser and a task dialog with command links and expandable details |
| [grid](examples/classic/grid/) | Data grid: freezing / million rows / sort-filter-group / 15 editors / undo-redo |
| [listview](examples/classic/listview/) | Five views, groups, 100,000 virtual rows and an interactive [`TTyControlList`](docs/controls/controllist.md) with one reusable row template |
| [propertygrid](examples/classic/propertygrid/) | Property grid: click a control to inspect it (Ctrl+click for several) and edit it in place; a name filter, categories, writable-only and show-events switches, adding and deleting a string grid's columns |
| [ribbon](examples/classic/ribbon/) | A text editor built on the Ribbon: tabs, the application menu, the quick access toolbar, a contextual tab, Alt key tips |
| [rtl](examples/classic/rtl/) | Right-to-left mirroring and bidirectional text |
| [terminal](examples/classic/terminal/) | Terminal: asciicast replay, a real shell (ConPTY / PTY / pipes), ZModem send and receive, skins, colour schemes, a key-code panel |
| [theming](examples/classic/theming/) | The theme system: a custom theme file, accent colour, following the OS, density, hot reload, an overlay style layer |
| [toolwindows](examples/classic/toolwindows/) | IDE-style workbench: side bars and a bottom panel, drag windows across, save and restore the layout |
| [transitions](examples/classic/transitions/) | Slide / fade transitions |
| [treeview](examples/classic/treeview/) | Virtual tree: million nodes / multi-column / checks / inline edit / drag-drop |

**Examples by control and task**

| Example | Contents |
|---|---|
| [button](examples/classic/button/) | [`TTyButton`](docs/controls/button.md): primary / danger / ghost variants, default and cancel keys, a numeric badge, AutoSize |
| [buttons](examples/classic/buttons/) | The other buttons: icon buttons, group toggles, split and menu buttons, the colour button, the segmented bar |
| [calendar](examples/classic/calendar/) | [`TTyCalendar`](docs/controls/calendar.md): week numbers, read-only, a selectable date range |
| [chart](examples/classic/chart/) | [`TTyChart`](docs/controls/chart.md): line, bar, pie, donut; legend, value labels, hover tooltip, click hit-testing |
| [checkbox](examples/classic/checkbox/) | [`TTyCheckBox`](docs/controls/checkbox.md): tri-state, disabled, `OnClick` versus `OnChange`, mnemonics |
| [chromeoverlay](examples/classic/chromeoverlay/) | A container's frame stays on top of its children: cards, panels, group boxes, scroll boxes, expandable panels, page controls; before/after switch and redraw timing |
| [combobox](examples/classic/combobox/) | [`TTyComboBox`](docs/controls/combobox.md): read-only list, editable with prefix autocomplete, opening and closing from code |
| [containers](examples/classic/containers/) | Flow and stack layouts, grid spans, relative layout, a collapsible sidebar, a navigation view, dividers, separator rows in [`TTyListGroupPanel`](docs/controls/listgrouppanel.md), and [`TTyCoolBar`](docs/controls/coolbar.md) |
| [datetimepicker](examples/classic/datetimepicker/) | Date, time, nullable and read-only modes, range limits, system formatting and a 12-hour time wheel with 15-minute steps |
| [edit](examples/classic/edit/) | Labeled edits, passwords, selection and undo, filtering with [`TTySearchBox`](docs/controls/searchbox.md), shortcut capture, edits with two buttons, and numeric expressions |
| [filedialog](examples/classic/filedialog/) | Open and save files and pictures, use custom previews, watch the folder and round-trip text in a chosen encoding |
| [gauge](examples/classic/gauge/) | The gauge family: arc / ring / linear gauges, needle meter, level meter, knobs, clock, sparkline, rating, busy indicators |
| [groupbox](examples/classic/groupbox/) | [`TTyGroupBox`](docs/controls/groupbox.md): caption alignment, the untitled style, mnemonics |
| [hint](examples/classic/hint/) | Themed and balloon hints: four icons, fading out, a sticky popover, flipping at the screen edge |
| [htmllabel](examples/classic/htmllabel/) | [`TTyHtmlLabel`](docs/controls/htmllabel.md): inline markup and links, word wrap, AutoSize |
| [icons](examples/classic/icons/) | Icons and images: icon fonts, the bundled Lucide icons, image lists, [`TTyImage`](docs/controls/image.md) scaling modes |
| [imageview](examples/classic/imageview/) | [`TTyImageView`](docs/controls/imageview.md): pan and zoom, fit to window, non-destructive filters |
| [inputs](examples/classic/inputs/) | Rich inputs: numeric, currency, masked, URL, edit with a button, file and folder name, slider field, colour and font pickers, assorted dropdowns and lists, a value list editor |
| [label](examples/classic/label/) | [`TTyLabel`](docs/controls/label.md): alignment, transparency, AutoSize, word wrap, vertical layout, mnemonics |
| [labels](examples/classic/labels/) | Link, shadow and glow labels |
| [listbox](examples/classic/listbox/) | [`TTyListBox`](docs/controls/listbox.md): multiselect, sorting, row height, selecting and scrolling from code |
| [memo](examples/classic/memo/) | [`TTyMemo`](docs/controls/memo.md): word wrap, read-only, undo/redo, clipboard, Tab and Enter handling, a length cap, scroll bars |
| [richedit](examples/classic/richedit/) | A small word processor built with [`TTyRichEdit`](docs/controls/richedit.en.md), with menu and toolbar actions, a ruler, a status bar, links, bookmarks, table properties, and sample documents. It reads and writes RTF and plain text. The example also registers Markdown and HTML formats and builds help and home pages in code |
| [menu](examples/classic/menu/) | Menu bar, enhanced context menu, plain themed menu, and rolling the window up by double-clicking the title bar |
| [panel](examples/classic/panel/) | [`TTyPanel`](docs/controls/panel.md): nesting, caption alignment, `StyleOverride`, hints and clicks |
| [printdialogs](examples/classic/printdialogs/) | Print, printer setup and page setup dialogs using the optional `tycontrols_print` package. The example sends no print job |
| [progressbar](examples/classic/progressbar/) | [`TTyProgressBar`](docs/controls/progressbar.md): animation, vertical, any range, click to seek, disabled |
| [radiobutton](examples/classic/radiobutton/) | [`TTyRadioButton`](docs/controls/radiobutton.md): grouping, `GroupIndex`, mnemonics, `StyleOverride` |
| [scrollbar](examples/classic/scrollbar/) | [`TTyScrollBar`](docs/controls/scrollbar.md): every scrolling gesture, `OnScroll` overruling the target, thumb animation, fading out when idle |
| [shapes](examples/classic/shapes/) | Shape controls + `StyleOverride` |
| [shell](examples/classic/shell/) | Directory tree, file list, location bar, filtering, automatic refresh and [`TTyShellChangeNotifier`](docs/controls/shellchangenotifier.md) in a private temporary folder |
| [spinedit](examples/classic/spinedit/) | Integer and decimal spin edits: range, step, alignment, read-only, what happens out of range |
| [splitter](examples/classic/splitter/) | [`TTySplitter`](docs/controls/splitter.md): splits in four directions, capping a pane's size, resizing only on mouse-up |
| [statusbar](examples/classic/statusbar/) | [`TTyStatusBar`](docs/controls/statusbar.md): several panels, size grip, simple mode, adding and removing panels at run time |
| [tabcontrol](examples/classic/tabcontrol/) | [`TTyPageControl`](docs/controls/pagecontrol.md): adding and removing pages, close buttons, hiding the tab strip |
| [tabset](examples/classic/tabset/) | [`TTyTabSet`](docs/controls/tabset.en.md): drag to reorder, closing, a tab that refuses selection, overflow scrolling, mnemonics |
| [toggleswitch](examples/classic/toggleswitch/) | [`TTyToggleSwitch`](docs/controls/toggleswitch.md): disabled, `OnChange` versus `OnClick`, no animation, keyboard use |
| [toolbar](examples/classic/toolbar/) | Wrapping, flat and framed bars, six button styles, dropdown menus, owner drawing and a wide toolbar inside [`TTyPageScroller`](docs/controls/pagescroller.md) |
| [trackbar](examples/classic/trackbar/) | Sliders: ticks, value display and keyboard use on the single slider, then the range slider, multi-value slider and gradient stop editor |

---

## Documentation

| Doc | Contents |
|---|---|
| [getting-started.en.md](docs/getting-started.en.md) | Install, first form, themes, HiDPI |
| [Control index](docs/controls/README.md) | Control APIs and examples by category, with links to English pages where available |
| [themes.en.md](docs/themes.en.md) | Built-in themes and writing your own |
| [tycss-reference.en.md](docs/tycss-reference.en.md) | The `.tycss` language reference |
| [themebuilder.en.md](docs/themebuilder.en.md) | Using the theme editor |
| [events.en.md](docs/events.en.md) | Common event conventions |
| [subclassing.en.md](docs/subclassing.en.md) | Deriving your own controls from `TTyCustomXxx`; upgrading from 3.0 |
| [rtl.md](docs/rtl.md) | Bidirectional text and right-to-left layout (Chinese) |
| [vcl-migration.en.md](docs/vcl-migration.en.md) | Port Delphi VCL forms and replace MDI child windows with document tabs |
| [lcl-differences.en.md](docs/lcl-differences.en.md) | Deliberate differences from LCL (worth a look when porting) |
| [known-issues.en.md](docs/known-issues.en.md) | Known issues |
| [CHANGELOG.en.md](CHANGELOG.en.md) | Changelog |
| [CONTRIBUTING.en.md](CONTRIBUTING.en.md) | Bug reports, feature requests, pull requests, roadmap |

---

## UI language

The library ships with English and Chinese UI strings. LCL's `SetDefaultLang` only loads your app's `.po`, so add one line for the library:

```pascal
uses ..., LCLTranslator;

SetDefaultLang('', LangDir);                                                        // your app
TranslateUnitResourceStringsEx('', LangDir, 'tycontrols', 'tyControls.StrConsts');  // the library
```

Deploy `languages/tycontrols.<lang>.po` next to your own `.po` files. A few notes:

- The deployed file name is `tycontrols.<lang>.po`, renamed from the source's `tycontrols.strconsts.<lang>.po`. The third argument must be `'tycontrols'` (no dot — LCL strips everything after a dot as an extension); the real unit name `tyControls.StrConsts` goes in the fourth.
- English deployments should ship `tycontrols.en.po` too; it is the switch that makes the calendar's and date picker's month and weekday names follow the app language.
- If you use the data-aware controls (`tycontrols_db`), add `TranslateUnitResourceStringsEx('', LangDir, 'tycontrols_db', 'tyControls.DB.StrConsts')` and deploy `tycontrols.db.strconsts.<lang>.po` renamed to `tycontrols_db.<lang>.po`.
- If you use the print dialogs (`tycontrols_print`), add `TranslateUnitResourceStringsEx('', LangDir, 'tycontrols_print', 'tyControls.Print.StrConsts')` and deploy `tycontrols.print.strconsts.<lang>.po` renamed to `tycontrols_print.<lang>.po`.

Full example: [examples/classic/demo](examples/classic/demo/).

---

## License

Modified LGPL, the same license as the FPC RTL, LCL, and BGRABitmap: you may statically link the library into closed-source commercial applications; modifications to the library's own source must be released under the same license.

Full terms: [COPYING.modifiedLGPL.txt](COPYING.modifiedLGPL.txt) and [COPYING.LGPL.txt](COPYING.LGPL.txt).
