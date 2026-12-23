# Changelog

All notable changes to **ty-controls** are documented in this file. The project uses
3-part semantic versions (`MAJOR.MINOR.PATCH`). Every control is fully custom-drawn via
BGRABitmap and themed by lightweight `.tycss` text themes — pixel-identical on Windows,
Linux and macOS.

> 中文版见 [CHANGELOG.md](CHANGELOG.md)。

## [4.0.0-alpha2] — 2026-12-24

The second preview of 4.0: mostly speed and fixes, with a few additions. Only what differs from 4.0.0-alpha1 is listed here. Coming from 3.x, read "Changed" under 4.0.0-alpha1 below as well.

### Before you try

- Back up your projects first. 3.x cannot open a form that 4.0 has saved.
- The IDE's package list shows the version as 3.99.2, while the About dialog and every component's `Version` property show 4.0.0-alpha2. `TyFullVersion`, which code compares, is 3990200.
- The [release page](https://github.com/TyControls/TyControls/releases) has the example programs and the theme builder ready to run for Windows, Linux and macOS.
- The Online Package Manager still offers 3.0.x.

### Changed

Entries marked **BREAKING** stop code from compiling; the others compile as before but behave differently from alpha1.

- **BREAKING** A GTK3 program needs Lazarus 5.0 or newer; an older one stops with an error that says so. Windows, macOS, GTK2, Qt5 and Qt6 still work from Lazarus 3.0 on. ([#640](https://github.com/TyControls/TyControls/issues/640), [#641](https://github.com/TyControls/TyControls/issues/641))
- A glyph button places its glyph and caption as one, by `Alignment`, centred by default, so they stay together however wide the button is. For a glyph at the edge as before, set the new `Margin` to 0. ([#650](https://github.com/TyControls/TyControls/issues/650))
- A glyph button or speed button linked to an action, with no `Images` of its own, shows the action's image from the action list's `Images`. Buttons that had only a caption may gain an icon. Buttons on a `TTyToolBar` still use the bar's list only. ([#649](https://github.com/TyControls/TyControls/issues/649))
- Animations follow the system's setting by default: where the system or the remote desktop connection has them off, controls do not animate. Set the controller's `AnimationMode` to `tamAlways` to have them anyway. Without animations, `TTyPopover.OnHide` and `TTySplitView.OnOpened` and `OnClosed` fire before `Hide`, `Open` and `Close` return. ([#657](https://github.com/TyControls/TyControls/issues/657))
- The events of `TTyTreeView` and `TTyListView` that ask for texts and images or draw run only for the rows and columns being repainted, no longer for all in view. The same goes for `TTyToolWindowBar.OnBadgeDisplay`. ([#654](https://github.com/TyControls/TyControls/issues/654))
- `TTyVirtualImageList` renders a size when it is first asked for: `ResolutionCount`, `Resolutions` and `FindResolution` list only the sizes asked for so far. `Resolution[]` through a `TCustomImageList` variable, at a width nobody has asked for, gives the base picture stretched; use `ResolutionForPPI` or a `TTyVirtualImageList` variable. ([#627](https://github.com/TyControls/TyControls/issues/627))
- When two `TTyPopover`s share a `Content`, showing one hides the other. Setting another `Content` while a popover is up hides it at once, and `OnHide` fires before the assignment returns. ([#664](https://github.com/TyControls/TyControls/issues/664), [#665](https://github.com/TyControls/TyControls/issues/665))
- Clicking an icon of a `TTyToolWindowBar` no longer moves the focus to the icon strip, with `TabStop` on either. ([#619](https://github.com/TyControls/TyControls/issues/619))
- `--glyph-check` and `--glyph-radio` in a theme also replace the marks in menus. ([#672](https://github.com/TyControls/TyControls/issues/672))
- Derived controls, Windows: `Invalidate` is no longer called on a container with controls in it when the pointer or the focus enters or leaves and its background stays the same. A class that overrides `Invalidate` to notice this overrides `PointerStateChanged` or `InvalidateOwnSurface` instead. A class derived from a panel, scroll box, page, grid panel or the like that draws from the pointer state without overriding `Paint` overrides `LookIsItsStyle` to return False. ([#624](https://github.com/TyControls/TyControls/issues/624))
- Derived controls, Windows: at run time the canvas is the library's own buffer and holds only the part being repainted. Do not set the canvas's viewport origin or read pixels outside the clip, and move what you draw in `WndProc` after the paint message into `Paint` or `OnPaint`. ([#626](https://github.com/TyControls/TyControls/issues/626))
- Derived controls, Windows: `Focused` is no longer True while a window inside the control that is not an LCL control has the focus; override `Focused` if you need that. ([#626](https://github.com/TyControls/TyControls/issues/626))

### Added

- `TTyStyleController.AnimationMode`: one setting for the animations of all controls: follow the system, always or never. ([#657](https://github.com/TyControls/TyControls/issues/657))
- `TTyPopover.KeepContent` keeps the content's windows between two showings, so it opens faster the next time; `Prepare` makes them ahead of the first showing. ([#658](https://github.com/TyControls/TyControls/issues/658))
- `Margin` on the glyph buttons: the distance of the glyph from the edge; -1, the default, places it with the caption by `Alignment`. ([#650](https://github.com/TyControls/TyControls/issues/650))
- `TTyAlertAction.StyleClass`: each action of an alert can have a look of its own; the built-in themes have `primary` for the recommended one. ([#617](https://github.com/TyControls/TyControls/issues/617))
- Space opens the drop-down list of a combo box without typing, of `TTyCascader` and of `TTyTreeSelect`. ([#591](https://github.com/TyControls/TyControls/issues/591))
- `TTyScrollBar.SetPositionSnapped` takes `AWake`; with False it takes the position without bringing back a bar that has faded out. ([#613](https://github.com/TyControls/TyControls/issues/613))
- For control authors, `TTyPainter.Shows` and `TTyCustomControl.InvalidatePart`: work out and repaint only what shows. ([#654](https://github.com/TyControls/TyControls/issues/654))
- The theme builder's Linux archive has a script that adds it to the system's applications menu, and its icon on macOS is sharper. ([#587](https://github.com/TyControls/TyControls/issues/587))

### Performance

- Themes load more than ten times as fast, and the built-in theme is parsed once for all controllers. ([#623](https://github.com/TyControls/TyControls/issues/623), [#660](https://github.com/TyControls/TyControls/issues/660))
- Programs start faster: captions are no longer measured over and over while a form loads, image lists render only the sizes in use, and an icon is drawn faster the first time. ([#627](https://github.com/TyControls/TyControls/issues/627), [#659](https://github.com/TyControls/TyControls/issues/659))
- Controls repaint faster on Windows: rounded corners, borders, icons and text cost less, and a container its children cover completely is not painted. ([#626](https://github.com/TyControls/TyControls/issues/626), [#651](https://github.com/TyControls/TyControls/issues/651), [#652](https://github.com/TyControls/TyControls/issues/652), [#653](https://github.com/TyControls/TyControls/issues/653), [#662](https://github.com/TyControls/TyControls/issues/662))
- Dragging a window's edge is smoother. ([#625](https://github.com/TyControls/TyControls/issues/625), [#645](https://github.com/TyControls/TyControls/issues/645), [#661](https://github.com/TyControls/TyControls/issues/661))
- Moving the pointer in and out, switching tabs and scrolling repaint what changed, not every control inside. ([#620](https://github.com/TyControls/TyControls/issues/620), [#624](https://github.com/TyControls/TyControls/issues/624))
- The tree view, the list view, the tool window bar and the status bar repaint only the rows, cells and panels that changed. ([#654](https://github.com/TyControls/TyControls/issues/654), [#656](https://github.com/TyControls/TyControls/issues/656))
- Tab strips with many tabs and menu bars repaint and follow the mouse faster; one repaint of 30 tabs used to take about 0.4 seconds. ([#616](https://github.com/TyControls/TyControls/issues/616), [#655](https://github.com/TyControls/TyControls/issues/655))
- `TTyMemo` with word wrap no longer stalls on a long text or while editing it, and adding lines at the end through `Lines` takes no longer as the memo fills. ([#592](https://github.com/TyControls/TyControls/issues/592), [#622](https://github.com/TyControls/TyControls/issues/622))
- A theme change lays a form out once, and `TTyImage` no longer scales its picture at every repaint. ([#633](https://github.com/TyControls/TyControls/issues/633), [#635](https://github.com/TyControls/TyControls/issues/635))

### Fixed

- A button that is down (`Down`) and the selected segment of a `TTyButtonGroup` looked unpressed in the built-in themes. ([#611](https://github.com/TyControls/TyControls/issues/611))
- A modal window opened from a submenu raised an access violation when it closed. ([#612](https://github.com/TyControls/TyControls/issues/612))
- Windows: copy, cut and paste did nothing, without a word, while another program had the clipboard open. ([#632](https://github.com/TyControls/TyControls/issues/632))
- Windows: a notification card or a combo box's suggestion list closed an open popover as it appeared. ([#615](https://github.com/TyControls/TyControls/issues/615), [#628](https://github.com/TyControls/TyControls/issues/628))
- After switching to another program and back, a control's focus ring did not go or come back. ([#630](https://github.com/TyControls/TyControls/issues/630))
- `TTyHotKey` could not record a single letter with a Chinese input method on. Not solved yet on macOS and GTK3. ([#614](https://github.com/TyControls/TyControls/issues/614))
- A style sheet could not name a font in Chinese, a font name in quotes was not found, and `LoadThemeCss` failed on a text that starts with a byte order mark. ([#673](https://github.com/TyControls/TyControls/issues/673))
- The check mark of a menu item was stretched tall and thin in a high row. ([#672](https://github.com/TyControls/TyControls/issues/672))
- Wide characters in a terminal stood too low and lost their lower part when they came from another font. ([#671](https://github.com/TyControls/TyControls/issues/671))
- A grid showed two texts that differ only in case as the same text. ([#663](https://github.com/TyControls/TyControls/issues/663))
- A BMP picture lacked everything in the colour of its lower left pixel. ([#648](https://github.com/TyControls/TyControls/issues/648))
- The check boxes of `TTyCheckListBox` and `TTyCheckComboBox` grew with the row height; their size is `--checkbox-size` now. ([#590](https://github.com/TyControls/TyControls/issues/590))
- `TTyTrackBar`: `OnEditingDone` did not fire after a drag, a key or a wheel step; `--track-thickness` in `StyleOverride` had no effect; `AutoSize` did not follow the tick labels, the value display and the theme. ([#603](https://github.com/TyControls/TyControls/issues/603), [#604](https://github.com/TyControls/TyControls/issues/604), [#605](https://github.com/TyControls/TyControls/issues/605))
- Multi-thumb bars: a value set from code while the mouse button was held fired `OnEditingDone`; a colour picked in the colour dialog did not; a square bar kept its size when `Orientation` changed. ([#608](https://github.com/TyControls/TyControls/issues/608), [#609](https://github.com/TyControls/TyControls/issues/609), [#610](https://github.com/TyControls/TyControls/issues/610))
- `TTyListView`: when `OnEdited` added or removed items, the new name went to another item; `TTyShellListView` could rename another file on disk when the folder was read again meanwhile. ([#606](https://github.com/TyControls/TyControls/issues/606), [#607](https://github.com/TyControls/TyControls/issues/607))
- After a combo box's `Style` had been `csSimple`, its drop-down list never took the focus again. ([#631](https://github.com/TyControls/TyControls/issues/631))
- Tool window bar: clicking a tool window's title did not move the focus into the window, and coming back from a window left the keyboard on an old icon. ([#618](https://github.com/TyControls/TyControls/issues/618), [#629](https://github.com/TyControls/TyControls/issues/629))
- A control without a background in the header actions of a `TTyExPanel` showed the body's colour around it. ([#621](https://github.com/TyControls/TyControls/issues/621))
- The overflow button of `TTyToolBarEx` could disappear after it was opened once, with the tools behind it out of reach; freeing a tool in the open overflow window made the others run the wrong command. ([#668](https://github.com/TyControls/TyControls/issues/668), [#670](https://github.com/TyControls/TyControls/issues/670))
- On a monitor of another scale than the primary one, the controls in a popover, a ribbon's popup page and a tool bar's overflow window were enlarged once more, and a minimized ribbon had the wrong height. ([#666](https://github.com/TyControls/TyControls/issues/666), [#667](https://github.com/TyControls/TyControls/issues/667), [#669](https://github.com/TyControls/TyControls/issues/669))
- A scroll bar that had faded out left a strip of plain colour on a control the program paints. ([#643](https://github.com/TyControls/TyControls/issues/643))
- Projects made from the TyControls Application template were blurred on a scaled Windows desktop. For an existing project, turn DPI awareness on as [Getting started](docs/getting-started.en.md) describes. ([#644](https://github.com/TyControls/TyControls/issues/644))
- The StyleOverride editor left out some tokens of the ribbon, the list boxes and the check lists. ([#590](https://github.com/TyControls/TyControls/issues/590), [#593](https://github.com/TyControls/TyControls/issues/593))
- macOS: a program whose main form has no menu bar had no application menu, and Cmd+Q did nothing. ([#589](https://github.com/TyControls/TyControls/issues/589))
- GTK: text without a font of its own reported its font as "default", also in saved RTF. ([#634](https://github.com/TyControls/TyControls/issues/634))
- GTK: a window with a rich edit and a paste action used the processor while idle. ([#642](https://github.com/TyControls/TyControls/issues/642))
- GTK: the temporary file of an icon font was left behind when the program ended. ([#638](https://github.com/TyControls/TyControls/issues/638))
- GTK3: icons of an icon font were missing-glyph boxes; pictures were full of small holes; translucent controls showed the desktop; the background flashed as the pointer crossed tabs and lists; default-drawn rows of an owner-drawn `TTyListView` had no background. ([#594](https://github.com/TyControls/TyControls/issues/594), [#595](https://github.com/TyControls/TyControls/issues/595), [#602](https://github.com/TyControls/TyControls/issues/602), [#636](https://github.com/TyControls/TyControls/issues/636), [#646](https://github.com/TyControls/TyControls/issues/646))
- GTK3 on Wayland: a modal dialog could not be dragged; menus stayed open after a click elsewhere, opened on another monitor and had square corners; the menu bar swallowed clicks after a submenu item was chosen; the input method's candidate window was away from the caret. ([#596](https://github.com/TyControls/TyControls/issues/596), [#597](https://github.com/TyControls/TyControls/issues/597), [#598](https://github.com/TyControls/TyControls/issues/598), [#599](https://github.com/TyControls/TyControls/issues/599), [#600](https://github.com/TyControls/TyControls/issues/600), [#601](https://github.com/TyControls/TyControls/issues/601))

## [4.0.0-alpha1] — 2026-12-17

The first preview of 4.0. Alpha means the features are not frozen and the API may still change; this release is for trying out and reporting problems. Only what differs from 3.x and the main new features are listed here; the complete list comes with 4.0.0. The 3.0 line goes on with 3.0.x fix releases.

### Before you try

- Back up your projects first. A form saved by 4.0 gets new properties written into it, and 3.x cannot open it again.
- The IDE's package list shows the version as 3.99.1, while the About dialog and every component's `Version` property show 4.0.0-alpha1. The packages stay on 3.99.x until RC1, which becomes 4.0.0. Code that checks the version compares `TyFullVersion`, which is 3990100 for this release; see [Telling which version of the library you have](docs/subclassing.en.md#8-telling-which-version-of-the-library-you-have).
- The run-time package now also needs `Printer4Lazarus`, which comes with Lazarus. The data-aware controls are in a new package, `tycontrols_db`; installing the design-time package `tycontrols_dt` installs it too.
- The examples are in two folders: one per control in `examples/classic`, and complete demo applications in `examples/modern`. ([#312](https://github.com/TyControls/TyControls/issues/312))
- To look before installing anything, the [release page](https://github.com/TyControls/TyControls/releases) has the example programs and the theme builder ready to run for Windows, Linux and macOS; unpack and start them, no Lazarus needed. ([#584](https://github.com/TyControls/TyControls/issues/584))
- The Online Package Manager still offers 3.0.x.

### Changed

Watch for these when you open a 3.x project. Entries marked **BREAKING** stop code from compiling or a form from loading; the others compile as before but behave differently from 3.x.

- **BREAKING** Controls are split in two layers: `TTyCustomXxx` holds the implementation and `TTyXxx` only publishes properties. A control derived from another control now hangs under the Custom class and no longer descends from that control: `TTyMaskEdit` and `TTyNumericEdit` are no longer a `TTyEdit`, `TTyToolButton` and `TTyGlyphButton` no longer a `TTyButton`, `TTyCheckListBox` no longer a `TTyListBox`, `TTyStringGrid` no longer a `TTyDrawGrid`. `is` on them gives False and `as` raises `EInvalidCast`; to mean "any edit", test for `TTyCustomEdit`. The full table is in [Deriving from TyControls controls](docs/subclassing.en.md#7-upgrading-from-30). ([#8](https://github.com/TyControls/TyControls/issues/8))
- **BREAKING** Event parameters and property types are Custom classes now: the `Sender` of `TTyTreeView`'s events, `TTyHeaderControl`'s events, `TTyStatusBar.OnDrawPanel` and others is a `TTyCustomXxx`; every `Controller` is a `TTyCustomStyleController`, `IconFont` a `TTyCustomIconFont`, `TTyForm.TitleBar` a `TTyCustomTitleBar`, `TTyPageControl.ActivePage` a `TTyCustomTabSheet`. Change the declarations of your handlers and the types of the variables that take these values; the form files stay as they are. ([#8](https://github.com/TyControls/TyControls/issues/8))
- **BREAKING** `TTyCustomControl`, `TTyGraphicControl` and `TTyComponent` publish nothing. A custom control derived straight from them loses about 50 properties such as `Enabled`, `Visible`, `Font` and `OnClick`, so its old forms fail to load with Unknown property until the class publishes them again. Reaching members such as `OnMouseDown` or `DragMode` through a reference of these classes, or of any Custom class, no longer compiles. ([#8](https://github.com/TyControls/TyControls/issues/8))
- **BREAKING** The `Images`, `HotImages` and `DisabledImages` of the glyph button family (`TTyGlyphButton`, `TTySpeedButton`, `TTyToolButton` and the rest) and of `TTyToolBar`, and `TTyRibbonBackstage.Images`, take an image list (`TCustomImageList`) instead of a `TTyImageCollection`. A reference to a collection in an old form is dropped on load, and the designer says so: add a `TTyVirtualImageList` with its `Collection` set to the old collection and `AutoFill` on, and point the buttons at it. Assigning a collection to `Images` in code no longer compiles. ([#308](https://github.com/TyControls/TyControls/issues/308))
- **BREAKING** A grid's `Header` is a `TTyGridHeader`, which no longer descends from `TTyHeader`. Code that keeps it in a `TTyHeader` variable must change the type. ([#130](https://github.com/TyControls/TyControls/issues/130))
- **BREAKING** The grid's overridable `TreeLineFromAbove` is gone; a descendant that overrides it must drop the override. ([#350](https://github.com/TyControls/TyControls/issues/350))
- **BREAKING** `TTySpinEdit` derives from `TTyCustomEdit`. `FEditText`, `FCaret`, `SyncBufferToValue`, `CaretPixelX` and the other members of its old buffer are gone; use `Text`, `CaretPos`, `SyncTextToValue` and `CaretPixelXAt`. The full list is in [spinedit.md](docs/controls/spinedit.md). ([#190](https://github.com/TyControls/TyControls/issues/190))
- **BREAKING** `TTyHeaderControl.Sections` is a collection, and `Sections[i]` is the section itself. Code that builds a `TTyHeaderSection` record of its own and assigns it to `Sections[i]` must set the section's properties directly or call `Sections.Add`; `TTyHeaderSectionArray` is gone. ([#427](https://github.com/TyControls/TyControls/issues/427), [#428](https://github.com/TyControls/TyControls/issues/428))
- **BREAKING** `TTyIconFont.Version`, the glyph change counter, is renamed `ChangeStamp`; `Version` is now the library's version string, as on every other component. ([#8](https://github.com/TyControls/TyControls/issues/8))
- **BREAKING** `TyFontStylesOf` and `TyFontWeightWithStyle` moved from `tyControls.Types` to `tyControls.Painter`; a unit that calls them needs `tyControls.Painter` in its uses clause. ([#227](https://github.com/TyControls/TyControls/issues/227))
- **BREAKING** `TTyState` has a new last member, `tysInactive`. A constant array indexed by `TTyState` needs one more element, and a `case` on it without `else` gives a warning. ([#567](https://github.com/TyControls/TyControls/issues/567))
- **BREAKING** Windows: `TyNcFullFrameEat`, `TyWin32SetEdgePassthrough` and `TyNcSetEdgePassthrough` are gone, and `TyNcApplyResize` takes different parameters. ([#313](https://github.com/TyControls/TyControls/issues/313))
- Forms no longer need a `Surface`. `TTyFormSurface` is deprecated and goes in 5.0: a project that still uses it gets a compiler warning, and its forms load and run as before. New forms and all the examples come without one; to take it out of an old form, right-click the form in the designer and choose "Move controls out of the Surface", or run `scripts/remove-form-surface.py`. ([#300](https://github.com/TyControls/TyControls/issues/300), [#301](https://github.com/TyControls/TyControls/issues/301), [#302](https://github.com/TyControls/TyControls/issues/302))
- Windows: a top-level `TTyForm`'s `Width` and `Height` are the visible window; what you write is what you get and what you read back, so a size saved and set again no longer shrinks. A form with a shadow that can be resized is 14×7 px larger than in 3.x (a window designed at 420×300 showed as 406×293). Remove any code that made up for the drift, or the window grows on every start. ([#313](https://github.com/TyControls/TyControls/issues/313))
- On Windows 10 and older, a `TTyForm` has no system frame: no glass frame on Windows 7, no 1 px line on Windows 8 and 10. The window is resized from its own outer 6 px, so a press in that strip of a control at the edge resizes the window, and an edge covered by another process's window (an embedded browser, say) cannot be dragged. For the system frame, write `window-frame: system` in the theme. ([#313](https://github.com/TyControls/TyControls/issues/313))
- Every `TTyForm` fires `OnPaint` (3.x never did), after the whole form is painted. ([#314](https://github.com/TyControls/TyControls/issues/314), [#316](https://github.com/TyControls/TyControls/issues/316))
- A top-level form without a `Controller` paints the default theme's background instead of its LCL `Color`. To keep a colour, set `StyleOverride := 'background: #RRGGBB;'`. ([#563](https://github.com/TyControls/TyControls/issues/563))
- Whether a form's `Color` follows the theme is now up to a new property, `ThemedColor` (default True). The theme colour the 3.x designer wrote into the `.lfm` is read as following the theme and is gone at the next save; to keep a colour of your own, set `Color` once more in the Object Inspector, which also stores `ThemedColor = False`. ([#564](https://github.com/TyControls/TyControls/issues/564))
- A form updates its title bar height, colours and window effects itself when the theme changes; no `ApplyChromeTheme` call is needed. An application that kept the old frame by not calling it now follows the theme too. ([#568](https://github.com/TyControls/TyControls/issues/568))
- The main title bar's height is no longer written to the `.lfm` unless `TitleHeight` is set, and the designer shows the run-time height; dragging the bar's height in the designer snaps back. `TitleHeight := 0` means "follow the theme"; in 3.x it gave a bar 0 px high. ([#565](https://github.com/TyControls/TyControls/issues/565))
- Windows: `WindowState := wsFullScreen` is a real full screen that covers the taskbar, with square corners and no resize edges; 3.x only maximized. A normal window exactly the size of the monitor gets square corners too. ([#575](https://github.com/TyControls/TyControls/issues/575))
- On a form with a picture background, a title bar whose background is transparent, translucent or not set shows the picture, without `background-under-titlebar: true`; it used to be a black band. ([#576](https://github.com/TyControls/TyControls/issues/576))
- A button's minimum height drops to one line of content plus the border (17 to 19 px in the built-in themes); the old minimum is now called `ComfortableHeight`. A button stored lower than that shows at its stored height: forms saved by the IDE mostly carry the old `Constraints.MinHeight` and look the same, hand-written form files change. Under the modern density a button with a stored height is no longer stretched; to have it grow, set its height to `ComfortableHeight` or do not store one. Code that reads `Constraints.MinHeight` as a row height should read `ComfortableHeight`. ([#241](https://github.com/TyControls/TyControls/issues/241))
- A split tool button's arrow is a strip along its outer edge, 14 px by default (`--toolbar-drop-arrow-width`; it was 18 px inside the padding). The main part gets bigger and so does where it takes a click; `DropDownWidth` is measured from the outer edge; right to left, the arrow is on the left. ([#299](https://github.com/TyControls/TyControls/issues/299))
- A tool button linked to an action follows the action's `Checked` as its `Down`, overriding a `Down` set in code; 3.x ignored the action's `Checked`. ([#449](https://github.com/TyControls/TyControls/issues/449))
- `TTyControlBar.BandGrippers` defaults to True: every child has a gripper of its own, so the later children of a row each move right by one gripper. For the old single gripper per row, set it to False. ([#477](https://github.com/TyControls/TyControls/issues/477))
- A vertical `TTyCoolBar` no longer rewrites the `Align` of the controls in its bands; an `alTop` tool bar in a band without a set width is as long as its rows of buttons need. ([#549](https://github.com/TyControls/TyControls/issues/549))
- On closable tabs a middle click closes the tab (`MiddleClickClose`, default True); `OnTabClose` can still refuse, and pinned tabs stay. An application that handles the middle button itself sets it to False. ([#215](https://github.com/TyControls/TyControls/issues/215))
- Grid grouping: an expanded group ends with a subtotal row by default (`GroupFooters` defaults to `gfWhenExpanded`), the group's name fills its row, and a collapsed group shows its subtotals on its own row; group and footer rows have a light background and a semi-bold caption. For the 3.x look, set `GroupFooters := gfNone`. ([#349](https://github.com/TyControls/TyControls/issues/349))
- Grid grouping: a click on a group row puts the cursor on it, and a double-click or the expand mark toggles it (`GroupToggle := gtRowClick` brings back the single-click toggle). The arrow keys, Page Up/Down, Ctrl+Home and Ctrl+End stop on group rows; Enter on a group row toggles it and does not fire `OnReturn`. ([#346](https://github.com/TyControls/TyControls/issues/346))
- Grid grouping: the groups of each level are ordered by that column's `GroupDirection`; a click on a header sorts the rows inside the groups and no longer reorders the groups. ([#343](https://github.com/TyControls/TyControls/issues/343))
- A grid that has been grouped saves a layout string starting with `TYGRIDLAYOUT/2`, which 3.x cannot read; a grid never grouped still writes the `TYGRIDLAYOUT/1` that 3.x reads. ([#351](https://github.com/TyControls/TyControls/issues/351))
- A grid's tree column looks like `TTyTreeView` by default, with the skin's lines and expand marks, and lines between the roots. For the old indent-and-triangle look, set `TreeLines := tlNone`. ([#350](https://github.com/TyControls/TyControls/issues/350))
- With grouping and a tree column both on, grouping wins: the tree column shows as a plain column and collapsed nodes no longer hide their rows; the tree comes back as it was when the grouping is removed. ([#359](https://github.com/TyControls/TyControls/issues/359))
- A grid's tree column asks `OnGetHasChildren` only for a row with no rows under it. ([#352](https://github.com/TyControls/TyControls/issues/352))
- `TTySpinEdit` has a selection, the clipboard, undo and a context menu. A click puts the caret where you click instead of selecting everything; entering with the keyboard still selects all (`AutoSelect`). ([#190](https://github.com/TyControls/TyControls/issues/190))
- `TTyComboEdit` is now one of the edit buttons: its arrow shows hover and pressed backgrounds, is drawn disabled when the edit is read-only, and takes clicks over its full height; a click on the arrow no longer fires the edit's `OnClick` or `OnDblClick`. ([#334](https://github.com/TyControls/TyControls/issues/334))
- On a `TTyTrackBar` with `Reversed`, the arrow keys, the wheel, Page Up/Down, Home and End move the thumb the way the screen shows, so the value changes the other way from 3.x. ([#182](https://github.com/TyControls/TyControls/issues/182))
- A row of a `TTyCheckListBox` turned off with `ItemEnabled` has dimmed text (the new theme rule `TyListItem:disabled`). ([#211](https://github.com/TyControls/TyControls/issues/211))
- `TTyLinkLabel` is a windowed control, so its links can be reached and opened from the keyboard. Within a parent it is always above graphic controls and takes a window handle; it paints its parent's themed background itself, so what the parent draws in `OnPaint` no longer shows through; saving in the IDE adds a `TabOrder` line for each link label. ([#426](https://github.com/TyControls/TyControls/issues/426))
- A scroll bar never takes the focus. In 3.x `TabStop := True` gave a `TTyScrollBar` the focus back; in 4.0 the property is kept only so old forms load, and does nothing. To drive a stand-alone scroll bar from the keyboard, pass the keys to its `ScrollByKey` from the host. ([#55](https://github.com/TyControls/TyControls/issues/55), [#56](https://github.com/TyControls/TyControls/issues/56))
- `TTyRelativePanel` rules: a control aligned to both the left and the right edge is stretched, a rule that points at a sibling without rules uses the sibling's real position, a control with rules on one axis keeps its place on the other, and the rules apply on every automatic layout; children's `BorderSpacing` now counts. Layouts that use any of these move; the table is in [relativepanel.md](docs/controls/relativepanel.md). ([#473](https://github.com/TyControls/TyControls/issues/473), [#550](https://github.com/TyControls/TyControls/issues/550))
- The properties that can have no effect, which 3.0 only hid in the Object Inspector (the number edits' `CharCase`; `MaxLength`, `CharCase` and `ReadOnly` of the pick-only combo boxes; `ChildSizing` of the text inputs, and more), are no longer published. Old forms still open, and the lines are gone at the next save. ([#130](https://github.com/TyControls/TyControls/issues/130), [#192](https://github.com/TyControls/TyControls/issues/192))
- The left pane of the open and save dialogs is a places list by default, not the folder tree; for the 3.x tree, set `LeftPane` to `fdpFolderTree`. The dialog is 40 px taller by default. Code that builds the form itself with `TyBuildFileDialog`: `ShellTree` is nil unless the pane is the folder tree. ([#246](https://github.com/TyControls/TyControls/issues/246))
- On Linux and macOS, the `Directory` that `TTySelectPathDialog` returns has symbolic links resolved, as LCL's `TSelectDirectoryDialog` does. To keep the link, add `ofNoResolveLinks` to `Options`. ([#28](https://github.com/TyControls/TyControls/issues/28))
- A control without a `Controller` follows the nearest `Controller` up its parent chain; 3.x always used the global theme. In an old form with a local theme on a container, the controls inside may change their look; to keep one as it was, set its `Controller` to `TyDefaultController` in code. A popup menu without a `Controller` follows the control it pops up for, or else its `Owner`. ([#487](https://github.com/TyControls/TyControls/issues/487), [#543](https://github.com/TyControls/TyControls/issues/543))
- The `ghost` button of the built-in themes (tool bar buttons, calculator keys, the file dialog's Back and Forward and more) has no background, border or shadow at rest or when disabled. Under classic it is flat at rest, raised on hover and sunken when pressed; under bootstrap it is blue text with no background or border, and the old outlined button is the new variant `outline` (`StyleClass := 'outline'`). ([#578](https://github.com/TyControls/TyControls/issues/578), [#581](https://github.com/TyControls/TyControls/issues/581))
- In a menu bar inside a title bar, the top-level items take the `on-titlebar` variant: under office, classic, xp and showcase they turn light, with a tint on hover and when open. The menu bar's own `StyleClass` now reaches its top-level items as well. ([#577](https://github.com/TyControls/TyControls/issues/577))
- Under win10, win11, macos, adwaita, breeze, ubuntu and fluent, the caption of a window that is not active is dimmed (new token `--caption-ink-inactive`), and so is the text of a menu bar in its title bar. ([#567](https://github.com/TyControls/TyControls/issues/567))
- `TTyDialog` also takes the style of `TyForm.dialog` after `TyForm`; a theme that already has `.dialog` variant rules now applies them to dialogs. ([#566](https://github.com/TyControls/TyControls/issues/566))
- Calendars, including the drop-down calendar, show a hover background under the mouse. The themes have always had `TyCalendarCell:hover`, which 3.x never drew; to drop it, set its `background` to `none`. ([#457](https://github.com/TyControls/TyControls/issues/457), [#458](https://github.com/TyControls/TyControls/issues/458), [#459](https://github.com/TyControls/TyControls/issues/459))
- Gradients interpolate in plain sRGB, so the middle of a two-colour gradient is a little darker than in 3.x.
- Buttons no longer paint a collection's pictures over in the text colour; pictures keep their own colours, and single-colour mask icons that should follow the theme need `TintImages` on the image list. A set `ImageName` is looked up by name, and nothing is drawn when the list has no such name. A button linked to an action that draws no image of its own takes the action's `ImageIndex`, so a caption-only button may come up with an icon. ([#308](https://github.com/TyControls/TyControls/issues/308))
- `TTyGlyphImageList` is deprecated and goes in 5.0; use `TTyVirtualImageList` with `IconFont` and `Names`. A unit that uses it gets a compiler warning. ([#310](https://github.com/TyControls/TyControls/issues/310))
- In an application that uses TyControls, `TPicture` reads a `.gif` as a `TTyAnimatedGif` that keeps every frame instead of LCL's `TGIFImage`, so a GIF in a plain LCL `TImage` animates too; the same holds in an IDE with TyControls installed. A picture stored as `TGIFImage` in an old form still loads, as a still first frame. ([#454](https://github.com/TyControls/TyControls/issues/454))
- `TTyVirtualImageList` sends its change notification once its slots are filled again; 3.x sent it while clearing, with the list still empty. ([#309](https://github.com/TyControls/TyControls/issues/309))
- GTK2: the form keeps a 6 px resize ring along its edges, outside the client, so the window is 12 px larger than `Width`×`Height` each way; every control sits in the client, laid out as on Windows and macOS. ([#304](https://github.com/TyControls/TyControls/issues/304))
- Qt5, Qt6 and GTK3: the client fills the whole window, and the window's outer 6 px lie over the controls as the resize zone, so a click there does not reach them; on Qt, a 3.x form with a `Surface` loses the ring around it. ([#304](https://github.com/TyControls/TyControls/issues/304))

### Added

- `TTyRichEdit`: a custom-drawn rich text editor for character and paragraph formats, lists, tables and pictures. It reads and writes RTF and plain text, saves an untouched RTF file byte for byte, and takes file formats of your own. It comes with a ruler, `TTyRichEditRuler`, and a set of actions; the TyWordpad example is in `examples/classic/richedit`. ([#222](https://github.com/TyControls/TyControls/issues/222), [#251](https://github.com/TyControls/TyControls/issues/251))
- Printing: `TTyPrintDialog`, `TTyPrinterSetupDialog` and `TTyPageSetupDialog`; `TTyRichEditPrinter` prints rich text, with a preview, an event for headers, footers and page numbers, progress and cancel. ([#444](https://github.com/TyControls/TyControls/issues/444), [#518](https://github.com/TyControls/TyControls/issues/518), [#519](https://github.com/TyControls/TyControls/issues/519), [#520](https://github.com/TyControls/TyControls/issues/520))
- Data-aware controls, in a package of their own, `tycontrols_db`: edits, number edits, date pickers, combo and list boxes, lookup controls, check box, toggle switch, segmented control, rating, image, memo, rich edit, plus `TTyDBGrid`, `TTyDBNavigator` and `TTyDBCtrlGrid`. ([#34](https://github.com/TyControls/TyControls/issues/34), [#468](https://github.com/TyControls/TyControls/issues/468), [#469](https://github.com/TyControls/TyControls/issues/469))
- `TTyTerminalView`: a terminal that parses, buffers and draws; the host supplies the pseudo-terminal. ([#4](https://github.com/TyControls/TyControls/issues/4))
- Tool-window workbench: `TTyToolWindowBar` gives IDE-style side and bottom bars, and `TTyToolWindowManager` moves tool windows between them and saves the layout. ([#5](https://github.com/TyControls/TyControls/issues/5), [#217](https://github.com/TyControls/TyControls/issues/217))
- `TTyPropertyGrid` lists an object's published properties with an editor for each type and writes changes straight back; `TTyValueListEditor` can serve as the inspector of an object that is not in the process. ([#65](https://github.com/TyControls/TyControls/issues/65), [#219](https://github.com/TyControls/TyControls/issues/219))
- `TTyFrame`: a designer base class for embeddable views that shows the host's themed background through. ([#208](https://github.com/TyControls/TyControls/issues/208))
- Layout containers: `TTyFlowPanel`, `TTyStackPanel`, `TTySplitView`, `TTyNavigationView`, `TTyPageScroller` and `TTyAccordion`. ([#218](https://github.com/TyControls/TyControls/issues/218), [#470](https://github.com/TyControls/TyControls/issues/470), [#471](https://github.com/TyControls/TyControls/issues/471), [#474](https://github.com/TyControls/TyControls/issues/474), [#475](https://github.com/TyControls/TyControls/issues/475), [#479](https://github.com/TyControls/TyControls/issues/479))
- Edits: `TTyEditButton` (with a button on either side), `TTyFileNameEdit`, `TTyDirectoryEdit`, `TTyLabeledEdit`, `TTySearchBox` and `TTyHotKey`. ([#334](https://github.com/TyControls/TyControls/issues/334), [#335](https://github.com/TyControls/TyControls/issues/335), [#336](https://github.com/TyControls/TyControls/issues/336), [#434](https://github.com/TyControls/TyControls/issues/434), [#435](https://github.com/TyControls/TyControls/issues/435), [#436](https://github.com/TyControls/TyControls/issues/436))
- `TTyControlList`: a virtual list drawn from one item template, with columns and multi-select. ([#483](https://github.com/TyControls/TyControls/issues/483))
- Track bars: `TTyMultiTrackBar`, `TTyRangeTrackBar` and `TTyGradientTrackBar` for several values, ranges and gradient stops; `OnDrawThumb` to draw the thumb yourself; `TTyTrackBar` gains `SelStart`, `SelEnd` and `ShowSelRange`, and a value tip while dragging. ([#36](https://github.com/TyControls/TyControls/issues/36), [#37](https://github.com/TyControls/TyControls/issues/37), [#242](https://github.com/TyControls/TyControls/issues/242), [#425](https://github.com/TyControls/TyControls/issues/425))
- Colour: the colour card `TTyColorPalette` (automatic, theme colours with tints and shades, standard and recent colours); `TTyColorToolButton`, which applies its colour on a click and drops the card from its arrow; a colour bar under the glyph of tool and speed buttons; a popover as a tool button's drop-down. ([#294](https://github.com/TyControls/TyControls/issues/294), [#295](https://github.com/TyControls/TyControls/issues/295), [#296](https://github.com/TyControls/TyControls/issues/296), [#297](https://github.com/TyControls/TyControls/issues/297), [#298](https://github.com/TyControls/TyControls/issues/298))
- Dialogs: `TTyTaskDialog`; `TTyOpenTextFileDialog` and `TTySaveTextFileDialog` with an encoding choice; a default button for message boxes; the file dialogs get a places pane, browse events, their own button and label texts and custom controls, and the folder picker can pick several folders. ([#440](https://github.com/TyControls/TyControls/issues/440), [#441](https://github.com/TyControls/TyControls/issues/441), [#442](https://github.com/TyControls/TyControls/issues/442), [#443](https://github.com/TyControls/TyControls/issues/443), [#246](https://github.com/TyControls/TyControls/issues/246))
- Shell controls: `TTyShellChangeNotifier` watches folders, and the lists and trees refresh from it; system icons on Windows and macOS, and the Explorer context menu on Windows; renaming in place, custom columns, volume labels and an attribute filter. ([#445](https://github.com/TyControls/TyControls/issues/445), [#446](https://github.com/TyControls/TyControls/issues/446), [#447](https://github.com/TyControls/TyControls/issues/447), [#448](https://github.com/TyControls/TyControls/issues/448))
- Forms: the title bar and the controls sit right on a `TTyForm`, with no `Surface`; a `TTyForm` can be placed on a tab sheet as a page; the designer draws the themed background; forms have `StyleClass`, with `StyleOverride` and `StyleClass` editors in the Object Inspector; `BorderStyle` decides whether a form can be resized; a transparent colour key. ([#301](https://github.com/TyControls/TyControls/issues/301), [#314](https://github.com/TyControls/TyControls/issues/314), [#486](https://github.com/TyControls/TyControls/issues/486), [#452](https://github.com/TyControls/TyControls/issues/452), [#562](https://github.com/TyControls/TyControls/issues/562), [#566](https://github.com/TyControls/TyControls/issues/566), [#570](https://github.com/TyControls/TyControls/issues/570))
- Containers have `ParentBackground` (default False): when True they draw no background of their own, and the colour, gradient or picture behind them shows through. ([#582](https://github.com/TyControls/TyControls/issues/582))
- Themes: controllers are inherited from the parent; a derived control's type key keeps its parent class's rules; a new state `:inactive`; the theme engine compiles without the LCL, for hosts such as WebAssembly. ([#487](https://github.com/TyControls/TyControls/issues/487), [#14](https://github.com/TyControls/TyControls/issues/14), [#567](https://github.com/TyControls/TyControls/issues/567), [#227](https://github.com/TyControls/TyControls/issues/227))
- Theme Builder (`tools/themebuilder`): write a `.tycss` theme with a live preview and errors marked by line, or let a language model draft and revise it. ([#7](https://github.com/TyControls/TyControls/issues/7))
- Images: every control that shows icons uses `Images` with `ImageIndex` and `ImageName`; `TTyVirtualImageList` has `AutoFill` and `TintImages` and follows its collection; the Object Inspector picks `ImageName` from a list and previews `ImageIndex`; buttons can change pictures per state, and coloured pictures keep their colours; a disabled picture can turn grey or be a picture of its own. ([#308](https://github.com/TyControls/TyControls/issues/308), [#309](https://github.com/TyControls/TyControls/issues/309), [#311](https://github.com/TyControls/TyControls/issues/311), [#417](https://github.com/TyControls/TyControls/issues/417), [#418](https://github.com/TyControls/TyControls/issues/418), [#421](https://github.com/TyControls/TyControls/issues/421))
- `TTyImage` plays animated pictures. ([#454](https://github.com/TyControls/TyControls/issues/454))
- Buttons: `WordWrap`, the command-link style (`Style`, `CommandLinkHint`), `Kind` presets and images from actions. ([#419](https://github.com/TyControls/TyControls/issues/419), [#420](https://github.com/TyControls/TyControls/issues/420))
- Tool bars: `Display` for icons, text or both, which a theme can set for every bar; `IconSize`; a main menu shown as tool buttons; `Marked` and `Indeterminate` states for tool buttons. ([#234](https://github.com/TyControls/TyControls/issues/234), [#235](https://github.com/TyControls/TyControls/issues/235), [#449](https://github.com/TyControls/TyControls/issues/449), [#450](https://github.com/TyControls/TyControls/issues/450))
- Tabs: per-tab state (unsaved, preview, pinned, hint, colour), middle-click close, owner draw, fixed and maximum widths, caption wrap, a new-tab button and an all-tabs menu, multi-select, `CloseButton` in the Object Inspector; the empty part of a tab strip in a title bar drags the window; `TTyTabSet` can disable single tabs. ([#215](https://github.com/TyControls/TyControls/issues/215), [#226](https://github.com/TyControls/TyControls/issues/226), [#429](https://github.com/TyControls/TyControls/issues/429), [#430](https://github.com/TyControls/TyControls/issues/430), [#431](https://github.com/TyControls/TyControls/issues/431), [#432](https://github.com/TyControls/TyControls/issues/432), [#433](https://github.com/TyControls/TyControls/issues/433), [#498](https://github.com/TyControls/TyControls/issues/498))
- Grid grouping: a grouping panel above the headers and a header menu, `HideGroupedColumns`, built-in intervals (first letter, year, month, day), groups ordered by a subtotal, sticky group rows while scrolling, export and copy with group and footer rows, layouts that keep the grouping, and `GroupIndex` on the columns at design time. ([#343](https://github.com/TyControls/TyControls/issues/343), [#344](https://github.com/TyControls/TyControls/issues/344), [#345](https://github.com/TyControls/TyControls/issues/345), [#351](https://github.com/TyControls/TyControls/issues/351), [#353](https://github.com/TyControls/TyControls/issues/353), [#354](https://github.com/TyControls/TyControls/issues/354), [#355](https://github.com/TyControls/TyControls/issues/355), [#356](https://github.com/TyControls/TyControls/issues/356))
- Grid tree column: a tree built from an ID column and a parent ID column, node icons, tri-state check boxes, subtotals on parent or footer rows, properties for the lines and expand marks. Grids can also keep the cell editor shown, and gain `ColCount`, `ColWidths`, a column text colour and font style, and typed numbers in rating cells. ([#347](https://github.com/TyControls/TyControls/issues/347), [#348](https://github.com/TyControls/TyControls/issues/348), [#357](https://github.com/TyControls/TyControls/issues/357), [#358](https://github.com/TyControls/TyControls/issues/358), [#462](https://github.com/TyControls/TyControls/issues/462), [#488](https://github.com/TyControls/TyControls/issues/488), [#61](https://github.com/TyControls/TyControls/issues/61))
- Lists and trees: owner-draw events for list boxes, check lists, list views, tree views, header controls and tabs; list boxes gain a virtual mode, columns, tab stops and header items; state and overlay images in list and tree views; tree views save and load, and list view groups get images and footers. ([#409](https://github.com/TyControls/TyControls/issues/409), [#410](https://github.com/TyControls/TyControls/issues/410), [#411](https://github.com/TyControls/TyControls/issues/411), [#412](https://github.com/TyControls/TyControls/issues/412), [#413](https://github.com/TyControls/TyControls/issues/413), [#414](https://github.com/TyControls/TyControls/issues/414), [#415](https://github.com/TyControls/TyControls/issues/415), [#416](https://github.com/TyControls/TyControls/issues/416), [#427](https://github.com/TyControls/TyControls/issues/427))
- Input controls: number edits evaluate expressions and have small and large steps, wrap-around and an empty value; combo boxes can turn off filter-as-you-type and have inline auto-complete and `AutoDropDown`; the date-time picker has a time drop-down, a minute step and typing of a whole date; calendars select several dates and ranges, mark dates, show several months and let you draw the day cells. ([#437](https://github.com/TyControls/TyControls/issues/437), [#438](https://github.com/TyControls/TyControls/issues/438), [#491](https://github.com/TyControls/TyControls/issues/491), [#460](https://github.com/TyControls/TyControls/issues/460), [#461](https://github.com/TyControls/TyControls/issues/461), [#457](https://github.com/TyControls/TyControls/issues/457), [#458](https://github.com/TyControls/TyControls/issues/458), [#459](https://github.com/TyControls/TyControls/issues/459))
- Containers: `TTyButtonGroup` and `TTyListGroupPanel` can stand in for VCL's `TButtonGroup` and `TCategoryButtons`; `TTyCoolBar` has an overflow chevron and band images; `TTyControlBar` bands can be dragged; `TTyGridPanel` spans cells, sizes tracks to their content and places cells by itself; `TTyRelativePanel` keeps its rules in the form file; `TTyScrollBox` has `HorzScrollBar.Visible` and `VertScrollBar.Visible` and a scroll range without child controls; collapsible panels and `TTyAccordion` show images in their headers. ([#472](https://github.com/TyControls/TyControls/issues/472), [#473](https://github.com/TyControls/TyControls/issues/473), [#476](https://github.com/TyControls/TyControls/issues/476), [#477](https://github.com/TyControls/TyControls/issues/477), [#478](https://github.com/TyControls/TyControls/issues/478), [#480](https://github.com/TyControls/TyControls/issues/480), [#481](https://github.com/TyControls/TyControls/issues/481), [#482](https://github.com/TyControls/TyControls/issues/482), [#240](https://github.com/TyControls/TyControls/issues/240))
- Other controls: a marquee style and error and paused states for the progress bar; more busy animations; dashed pens and hatch fills for `TTyShape`; menu column breaks and automatic accelerators; panel clicks and controls in panels on the status bar; actions on `TTyAlert`; `TTyNotification` inside a form (`HostForm`); state text and read-only for the toggle switch; ellipsis for labels; word wrap for check boxes and radio buttons; a custom icon and delay for `TTyBalloonHint`. ([#492](https://github.com/TyControls/TyControls/issues/492), [#455](https://github.com/TyControls/TyControls/issues/455), [#453](https://github.com/TyControls/TyControls/issues/453), [#451](https://github.com/TyControls/TyControls/issues/451), [#212](https://github.com/TyControls/TyControls/issues/212), [#214](https://github.com/TyControls/TyControls/issues/214), [#216](https://github.com/TyControls/TyControls/issues/216), [#424](https://github.com/TyControls/TyControls/issues/424), [#423](https://github.com/TyControls/TyControls/issues/423), [#422](https://github.com/TyControls/TyControls/issues/422), [#456](https://github.com/TyControls/TyControls/issues/456))
- A guide to moving from Delphi's VCL: [vcl-migration.en.md](docs/vcl-migration.en.md).
- New full-page demos in `examples/modern`: admin, board, calendar, chat, an energy dashboard, files, mail, music, recipes and more. ([#370](https://github.com/TyControls/TyControls/issues/370), [#383](https://github.com/TyControls/TyControls/issues/383), [#500](https://github.com/TyControls/TyControls/issues/500))

### Fixed

- Tool bars, status bars and a scroll box's viewport paint the parent's background where their themed background does not cover them; they used to paint nothing there. ([#582](https://github.com/TyControls/TyControls/issues/582))
- On a form with a picture background, a control with `opacity` (a disabled button, say) fades toward the picture, and its corners are no longer washed out. ([#579](https://github.com/TyControls/TyControls/issues/579))
- On GTK2, the icons of an icon font no longer draw as missing-glyph boxes. ([#585](https://github.com/TyControls/TyControls/issues/585))

## [3.0.6] — 2026-12-24

A bug-fix release for 3.0. Themes load, controls repaint and long texts wrap much faster; popovers, menus, the tool bar, the ribbon, the track bar and the clipboard lose a batch of bugs; a GTK3 program now needs Lazarus 5.0.

### Added

- The title bar's `--titlebar-caption` token: with `own` the bar shows only a `Caption` of its own, and no title when that is empty. ([#557](https://github.com/TyControls/TyControls/issues/557))
- The reference list of the StyleOverride editor shows only the properties and tokens the selected control uses. ([#501](https://github.com/TyControls/TyControls/issues/501))
- `TyRepositoryUrl` and `TyIssuesUrl`: the addresses of the repository and of its issues. ([#552](https://github.com/TyControls/TyControls/issues/552))

### Changed

- **A GTK3 program needs Lazarus 5.0 or newer**; an older one stops with an error that says so. Windows, macOS, GTK2, Qt5 and Qt6 still work from Lazarus 3.0 on. ([#640](https://github.com/TyControls/TyControls/issues/640), [#641](https://github.com/TyControls/TyControls/issues/641))
- A form's primary title bar with an empty `Caption` shows the form's caption and follows it. To keep the title blank, write `--titlebar-caption: own` in the bar's `StyleOverride`. ([#485](https://github.com/TyControls/TyControls/issues/485), [#557](https://github.com/TyControls/TyControls/issues/557))
- `TTyTreeView`: a direction whose scroll bar `ScrollBars` does not allow still scrolls with the keyboard, the wheel and `ScrollIntoView`. A tree that relied on `ssNone` to stay still now scrolls when its content does not fit. ([#559](https://github.com/TyControls/TyControls/issues/559))
- `TTyTrackBar`: `OnEditingDone` fires after each drag, key or wheel step that changed the value; it used to fire only when the focus left. ([#604](https://github.com/TyControls/TyControls/issues/604))
- `TTyTrackBar`: `AutoSize` follows `ShowValue`, `Orientation` and the theme. A bar that shows its value has room for it from the start, so it is thicker than it used to be when first shown. ([#605](https://github.com/TyControls/TyControls/issues/605))
- A button that is down (`Down`), a selected `ghost` button and the selected segment of a `TTyButtonGroup` look different from an unpressed one in the built-in themes. ([#581](https://github.com/TyControls/TyControls/issues/581), [#611](https://github.com/TyControls/TyControls/issues/611))
- The check boxes of `TTyCheckListBox` and `TTyCheckComboBox` no longer grow with the row height; their size is `--checkbox-size`. ([#590](https://github.com/TyControls/TyControls/issues/590))
- `TTyImage` and `TTyImageView` draw a BMP picture whole unless `Transparent` is set; the colour of its lower left pixel is no longer left out. ([#648](https://github.com/TyControls/TyControls/issues/648))
- When two `TTyPopover`s share a `Content`, showing one hides the other. ([#665](https://github.com/TyControls/TyControls/issues/665))
- A font name in quotes now works in a style sheet: text that was shown in the default font because of the quotes changes to the font that is named. ([#673](https://github.com/TyControls/TyControls/issues/673))
- `--glyph-check` and `--glyph-radio` in a theme also replace the marks in menus. ([#672](https://github.com/TyControls/TyControls/issues/672))
- `TyHomepageUrl` is the address of the website. Code that builds an issue address from it should use `TyIssuesUrl`. ([#552](https://github.com/TyControls/TyControls/issues/552))

### Fixed

- A themed button, panel or the like on a `TImage` showed the form's colour outside its round corners and through its transparent parts, not the picture below. ([#394](https://github.com/TyControls/TyControls/issues/394))
- A modal window opened from a submenu raised an access violation when it closed. ([#612](https://github.com/TyControls/TyControls/issues/612))
- The check mark of a menu item was stretched tall and thin in a high row. ([#672](https://github.com/TyControls/TyControls/issues/672))
- Windows: copy, cut and paste did nothing, without a word, while another program had the clipboard open. They are tried again now, for about a second. ([#632](https://github.com/TyControls/TyControls/issues/632))
- Windows: a notification card, a balloon hint or a combo box's suggestion list closed an open popover as it appeared. ([#615](https://github.com/TyControls/TyControls/issues/615), [#628](https://github.com/TyControls/TyControls/issues/628))
- After switching to another program and back, a control's focus ring did not go or come back. ([#630](https://github.com/TyControls/TyControls/issues/630))
- A style sheet could not name a font in Chinese, a font name in quotes was not found, and `LoadThemeCss` failed on a text with a byte order mark. ([#673](https://github.com/TyControls/TyControls/issues/673))
- A grid showed two texts that differ only in case as the same text. ([#663](https://github.com/TyControls/TyControls/issues/663))
- The tree view cut off its last row when scrolled to the end, and with only the horizontal scroll bar allowed it could show one that had nothing to scroll. ([#556](https://github.com/TyControls/TyControls/issues/556), [#559](https://github.com/TyControls/TyControls/issues/559))
- `--track-thickness` in the `StyleOverride` of a `TTyTrackBar` had no effect. ([#603](https://github.com/TyControls/TyControls/issues/603))
- `TTyListView`: when `OnEdited` added or removed items, the new name went to another item; `TTyShellListView` could rename another file on disk when the folder was read again meanwhile. ([#606](https://github.com/TyControls/TyControls/issues/606), [#607](https://github.com/TyControls/TyControls/issues/607))
- Linux and macOS: renaming to an existing name in a `TTyShellListView` overwrote that file. ([#496](https://github.com/TyControls/TyControls/issues/496))
- The folder tree drew each node's icon twice. ([#493](https://github.com/TyControls/TyControls/issues/493))
- Header control: a divider being dragged kept following the mouse after the mouse capture was taken away. ([#495](https://github.com/TyControls/TyControls/issues/495))
- The calendar's Chinese weekday names touched at the modern density. ([#494](https://github.com/TyControls/TyControls/issues/494))
- After a combo box's `Style` had been `csSimple`, its drop-down list never took the focus again. ([#631](https://github.com/TyControls/TyControls/issues/631))
- The overflow button of `TTyToolBarEx` could disappear after it was opened once, with the tools behind it out of reach; freeing a tool in the open overflow window made the others run the wrong command. ([#668](https://github.com/TyControls/TyControls/issues/668), [#670](https://github.com/TyControls/TyControls/issues/670))
- On a monitor of another scale than the primary one, the controls in a popover, a ribbon's popup page and a tool bar's overflow window were enlarged once more, and a minimized ribbon had the wrong height. ([#666](https://github.com/TyControls/TyControls/issues/666), [#667](https://github.com/TyControls/TyControls/issues/667), [#669](https://github.com/TyControls/TyControls/issues/669))
- Projects made from the TyControls Application template were blurred on a scaled Windows desktop. For an existing project, turn DPI awareness on as [Getting started](docs/getting-started.en.md) describes. ([#644](https://github.com/TyControls/TyControls/issues/644))
- Formatting in the StyleOverride editor broke selectors such as `:root` and `:hover`. ([#503](https://github.com/TyControls/TyControls/issues/503))
- macOS: a program whose main form has no menu bar had no application menu, and Cmd+Q did nothing. ([#589](https://github.com/TyControls/TyControls/issues/589))
- GTK2: icons of an icon font were missing-glyph boxes. ([#585](https://github.com/TyControls/TyControls/issues/585))
- GTK: the temporary file of an icon font was left behind when the program ended. ([#638](https://github.com/TyControls/TyControls/issues/638))
- GTK3: icons of an icon font were missing-glyph boxes; pictures were full of small holes; translucent controls showed the desktop; the background flashed as the pointer crossed tabs and lists. ([#594](https://github.com/TyControls/TyControls/issues/594), [#595](https://github.com/TyControls/TyControls/issues/595), [#636](https://github.com/TyControls/TyControls/issues/636), [#646](https://github.com/TyControls/TyControls/issues/646))
- GTK3 on Wayland: a modal dialog could not be dragged; menus stayed open after a click elsewhere, opened on another monitor and had square corners; the menu bar swallowed clicks after a submenu item was chosen; the input method's candidate window was away from the caret. ([#596](https://github.com/TyControls/TyControls/issues/596), [#597](https://github.com/TyControls/TyControls/issues/597), [#598](https://github.com/TyControls/TyControls/issues/598), [#599](https://github.com/TyControls/TyControls/issues/599), [#600](https://github.com/TyControls/TyControls/issues/600), [#601](https://github.com/TyControls/TyControls/issues/601))

### Performance

- Themes load more than ten times as fast. ([#623](https://github.com/TyControls/TyControls/issues/623))
- Programs start faster: captions are no longer measured over and over while a form loads, and the system draws an icon only once. ([#627](https://github.com/TyControls/TyControls/issues/627))
- Controls repaint faster on Windows: rounded corners, borders and text cost less. ([#626](https://github.com/TyControls/TyControls/issues/626))
- Dragging a window larger is smoother. ([#625](https://github.com/TyControls/TyControls/issues/625))
- Tab strips with many tabs repaint and follow the mouse faster; one repaint of 30 tabs used to take about 0.4 seconds. ([#616](https://github.com/TyControls/TyControls/issues/616))
- `TTyMemo` with word wrap no longer stalls on a long text or while editing it, and adding lines at the end through `Lines` takes no longer as the memo fills. ([#592](https://github.com/TyControls/TyControls/issues/592), [#622](https://github.com/TyControls/TyControls/issues/622))
- A theme change lays a form out once, and `TTyImage` no longer scales its picture at every repaint. ([#633](https://github.com/TyControls/TyControls/issues/633), [#635](https://github.com/TyControls/TyControls/issues/635))

## [3.0.5] — 2026-12-08

A bug-fix release for 3.0. The grid's row grouping and tree column gain what other grids offer and lose a batch of bugs; the tool bar, the track bar, the dialogs and the About dialog improve; the package compiles with Lazarus 5.0.

### Added

- Grid grouping: a subtotal row at the end of each group (`GroupFooters`); a format for a column's total and subtotals (`AggregateFormat`, `OnGetGroupFooterText`); counting distinct and filled cells, and custom aggregates (`gagCountDistinct`, `gagCountFilled`, `gagCustom` with `OnAggregate`); a group caption that can carry the grouped column's caption and the subtotals (`GroupRowFormat`, `OnGetGroupText`), with "(blank)" for the group of empty values; grouping by something other than the cell's text (`OnGetGroupKey`). ([#274](https://github.com/TyControls/TyControls/issues/274), [#275](https://github.com/TyControls/TyControls/issues/275), [#276](https://github.com/TyControls/TyControls/issues/276), [#277](https://github.com/TyControls/TyControls/issues/277), [#278](https://github.com/TyControls/TyControls/issues/278))
- Grid groups and tree nodes can be expanded and collapsed from code, also down to a level, with events before and after (`ExpandGroup`, `ExpandNode`, `ExpandGroupsToLevel`, `OnGroupExpanding`, `OnNodeExpanding` and more). ([#279](https://github.com/TyControls/TyControls/issues/279))
- The grid's tree column can draw tree lines, and its expand mark can be a chevron or plus/minus (`--grid-tree-lines`, `--grid-tree-expander` and related tokens); Alt+Right, Alt+Left, the keypad's +, - and *, and a double-click expand and collapse nodes. ([#280](https://github.com/TyControls/TyControls/issues/280), [#281](https://github.com/TyControls/TyControls/issues/281))
- The grid's `InvalidateCell`, `InvalidateRow`, `InvalidateCol` and `InvalidateRange` repaint only the cells they name. ([#255](https://github.com/TyControls/TyControls/issues/255), [#252](https://github.com/TyControls/TyControls/issues/252))
- `TTyDrawGrid` has `OnDrawCell`, so the host can paint a cell. ([#266](https://github.com/TyControls/TyControls/issues/266))
- `TyFullVersion`: a version number code can compare, like LCL's `lcl_fullversion`. ([#206](https://github.com/TyControls/TyControls/issues/206))
- `--toolbar-icon-size`: one icon size for every button on a tool bar. ([#231](https://github.com/TyControls/TyControls/issues/231))
- The length, thickness and corner radius of a `TTyTrackBar` thumb are tokens (`--track-thumb-length`, `--track-thumb-thickness`, `--track-thumb-radius`), so a thumb can be round or square. ([#237](https://github.com/TyControls/TyControls/issues/237))
- `--scrollbox-bars`: a `TTyScrollBox` can leave out the scroll bar of one direction. ([#239](https://github.com/TyControls/TyControls/issues/239))
- A tab's close button can show on the current tab only (`--tab-close-show`), and its colours, background, radius and size are tokens. ([#223](https://github.com/TyControls/TyControls/issues/223))
- The file dialogs' folder tree and folder drop-down list the common folders (Desktop, Documents, Downloads ...). ([#245](https://github.com/TyControls/TyControls/issues/245))
- List group panel: groups and items can be hidden and disabled (`Visible`, `Enabled`); an item can be a separator line (`Kind = lgikSeparator`, its colour and width set by `TyListGroupSeparator`); the panel has `BeginUpdate` and `EndUpdate`. ([#386](https://github.com/TyControls/TyControls/issues/386))
- `TTyTreeView`, `TTyCascader` and `TTyValueListEditor` have `BeginUpdate` and `EndUpdate`. ([#387](https://github.com/TyControls/TyControls/issues/387))

### Changed

- Title bars: a right-click opens the window menu (Restore, Minimize, Maximize, Close), and so does Alt+Space; a bar with a `PopupMenu` of its own uses that. A bar can show an icon on its left (`ShowIcon`, `Icon`; off by default). ([#9](https://github.com/TyControls/TyControls/issues/9))
- A title bar on a `TTyForm` that is not the form's `TitleBar` is a secondary caption: it drags the window and maximizes it on a double-click, and has no window buttons. A second title bar that was only decorative loses its buttons; to keep it as it was, set its `AutoSecondary` to False. ([#388](https://github.com/TyControls/TyControls/issues/388))
- A focused page control draws its focus ring on the current tab, not around the whole page; the page frame is ringed only when no tab can show the focus. The page frame no longer overlaps the tab band, and its corners next to the tabs are square. ([#389](https://github.com/TyControls/TyControls/issues/389), [#324](https://github.com/TyControls/TyControls/issues/324))
- The About dialog is one centred page: icon, name, developer, version, description, then the web addresses and the release notes, credits and license as grouped rows; a long text opens on a page of its own in the same window, with Back. New properties `AppIcon`, `Build`, `Developer`, `SupportURL`, `IssueURL`, `ReleaseNotes`, `Credits` and `LicenseText`; one left empty leaves no trace. The About box the designer opens from `Version` looks the same. ([#332](https://github.com/TyControls/TyControls/issues/332), [#333](https://github.com/TyControls/TyControls/issues/333), [#337](https://github.com/TyControls/TyControls/issues/337), [#377](https://github.com/TyControls/TyControls/issues/377), [#378](https://github.com/TyControls/TyControls/issues/378), [#379](https://github.com/TyControls/TyControls/issues/379))
- Tool bars: an icon-only tool button with `AutoSize` no longer keeps the width of its hidden caption, so it gets narrower. `ButtonHeight` now also sizes the buttons and separators: on a bar whose `ButtonHeight` was set taller than its buttons, the buttons fill the row and icons with no size of their own grow with it. To make the buttons taller and keep the icons, set `--toolbar-icon-size`. ([#228](https://github.com/TyControls/TyControls/issues/228), [#230](https://github.com/TyControls/TyControls/issues/230))
- An icon button whose caption is not drawn (for example on a tool bar with `ShowCaptions = False`) offers the caption as its hint when `Hint` is empty. ([#232](https://github.com/TyControls/TyControls/issues/232))
- A dialog opens with the focus in its first field, and Tab reaches the buttons last. ([#243](https://github.com/TyControls/TyControls/issues/243))
- The open dialog's Back, Forward and Up buttons are thin arrows, as heavy as the other marks in the dialog. ([#264](https://github.com/TyControls/TyControls/issues/264))
- The folder tree, the folder drop-down and the folder picker name a drive `C:`, as the documentation does. ([#250](https://github.com/TyControls/TyControls/issues/250))
- An image list's `GlyphColor` defaults to `TyGlyphColorDefault`: a list left at the old black default draws its icon-font glyphs in the row's text colour, so they are no longer black on dark themes. ([#210](https://github.com/TyControls/TyControls/issues/210))
- Grid: the bottom fixed row is sized by its top edge, and dragging it up makes it taller; a column frozen on the right is sized by its inner edge, and dragging it outward makes it wider. ([#373](https://github.com/TyControls/TyControls/issues/373), [#374](https://github.com/TyControls/TyControls/issues/374))
- On Windows, a `TTyForm` with `window-shadow: false` that was maximized and restored reads its window less the frame in `Width` and `Height`, as it already did after any resize. ([#375](https://github.com/TyControls/TyControls/issues/375))

### Fixed

- Lazarus 5.0: the package did not compile for macOS, and controls stopped following their parent's font as soon as they were created. ([#205](https://github.com/TyControls/TyControls/issues/205), [#207](https://github.com/TyControls/TyControls/issues/207))
- Dragging a grid's scroll bar or a column edge ran out of memory. ([#252](https://github.com/TyControls/TyControls/issues/252))
- Grid tree column: after rows were inserted, deleted or moved, the collapsed state stayed on the old row numbers; sorting scattered children away from their parents; filtering hid a parent and left its children on their own; in a cell partly out of view, the expand mark and lines were misplaced. ([#268](https://github.com/TyControls/TyControls/issues/268), [#269](https://github.com/TyControls/TyControls/issues/269), [#270](https://github.com/TyControls/TyControls/issues/270), [#287](https://github.com/TyControls/TyControls/issues/287))
- Grid grouping: the group's caption was cut off where the first subtotal began; groups whose keys differed only in case or sat under an empty key were mixed up, and ungrouping left the old groups behind; a cursor moved onto a row inside a collapsed group or node left the row hidden; the footer band left out collapsed rows and counted group rows. ([#273](https://github.com/TyControls/TyControls/issues/273), [#289](https://github.com/TyControls/TyControls/issues/289), [#285](https://github.com/TyControls/TyControls/issues/285), [#288](https://github.com/TyControls/TyControls/issues/288))
- Grid grouping: a paste across a group heading or footer lost lines; the JSON export ended with a stray comma when a group row was last on screen; group headings and footers among the fixed rows were not drawn. ([#364](https://github.com/TyControls/TyControls/issues/364), [#365](https://github.com/TyControls/TyControls/issues/365), [#366](https://github.com/TyControls/TyControls/issues/366))
- A grid date column written as ISO 8601 did not sort as dates when the short date format does not use '-'. ([#367](https://github.com/TyControls/TyControls/issues/367))
- `OnDrawCell` handed the host only the visible part of a cell, so what it drew was squeezed when the cell was partly out of view. ([#267](https://github.com/TyControls/TyControls/issues/267))
- Column captions written in a form were not translated. ([#290](https://github.com/TyControls/TyControls/issues/290))
- A press on a selected row of a list view or tree collapsed a multi-selection, so dragging it carried only one item. ([#253](https://github.com/TyControls/TyControls/issues/253))
- A drag in one control (selecting text, a slider's thumb, a column edge) ended when an action update disabled another themed control. ([#265](https://github.com/TyControls/TyControls/issues/265))
- Value list editor and property grid: a colour row with no value showed a black swatch. ([#220](https://github.com/TyControls/TyControls/issues/220))
- Assigning another status bar's `Panels` to a `TTyStatusBar` raised. ([#221](https://github.com/TyControls/TyControls/issues/221))
- Tool bars: with `List` off, captions were not drawn unless every button had a `GlyphSize`; with icons stacked over captions, a tool without a caption drew a much larger icon than its neighbours; on a `TTyToolBarEx` the last tools before the overflow chevron could sit under it. ([#229](https://github.com/TyControls/TyControls/issues/229), [#238](https://github.com/TyControls/TyControls/issues/238), [#233](https://github.com/TyControls/TyControls/issues/233))
- `TTyTrackBar` drew its groove, thumb, ticks and value over the focus ring, and `padding` had no effect. ([#236](https://github.com/TyControls/TyControls/issues/236))
- Editable combo box: the end of the item text showed a second time between the edit box and the drop arrow. ([#244](https://github.com/TyControls/TyControls/issues/244))
- Editable combo boxes (font, font size, image, colour ...) and `TTyComboEdit` left a whole padding before the drop arrow, so a narrow field showed none of its text. ([#369](https://github.com/TyControls/TyControls/issues/369))
- A scrolled edit drew a sliver of its text over the left padding and border. ([#338](https://github.com/TyControls/TyControls/issues/338))
- At modern density, dialog labels, the view box and number boxes were narrower than what they show, and cut it off. ([#248](https://github.com/TyControls/TyControls/issues/248))
- The file list's column headers and type names, and the filter descriptions of the file dialogs and the filter combo box, were not translated. ([#249](https://github.com/TyControls/TyControls/issues/249), [#340](https://github.com/TyControls/TyControls/issues/340))
- At the root of a drive the folder drop-down listed the drive twice. ([#247](https://github.com/TyControls/TyControls/issues/247))
- The folder picker's expand arrow ignored hidden folders: a folder holding only hidden folders had no arrow. ([#341](https://github.com/TyControls/TyControls/issues/341))
- Word wrap could start a line with a closing CJK punctuation mark (memo, label, HTML label); a word wider than a label's line was cut off instead of broken. ([#339](https://github.com/TyControls/TyControls/issues/339), [#376](https://github.com/TyControls/TyControls/issues/376))
- A button at its preferred width cut its caption at 125 % and 175 %. ([#331](https://github.com/TyControls/TyControls/issues/331))
- The classic skin drew the tree view's lines and +/- boxes transparent. ([#362](https://github.com/TyControls/TyControls/issues/362))
- Plain LCL controls on a themed container were painted `clBtnFace` grey; at run time a themed container's `Color` is now its themed background. ([#209](https://github.com/TyControls/TyControls/issues/209))
- The control that opens a `TTyPopover` could not close it. ([#213](https://github.com/TyControls/TyControls/issues/213))
- `TTyPopover`: closing it showed the content on its form for a moment at the popup's coordinates, and the form jumped; closing it after the content's original parent was freed crashed. The page a minimized ribbon flies out had both problems too. ([#380](https://github.com/TyControls/TyControls/issues/380), [#381](https://github.com/TyControls/TyControls/issues/381))
- With two or more ribbon groups overflowing, the More fly-out showed only the last one. ([#382](https://github.com/TyControls/TyControls/issues/382))
- Steps: a finished step's check and a failed step's cross filled the whole marker. ([#371](https://github.com/TyControls/TyControls/issues/371))
- A segmented control a few pixels shorter than it wants (a fixed `Height` under the Modern density) cut off the bottom of its labels. ([#384](https://github.com/TyControls/TyControls/issues/384))
- Grids, list views and tree views that fill their width with columns showed a stray scroll bar at 125 % and 150 %, and a grid could loop its layout ("InvalidatePreferredSize loop detected"). ([#372](https://github.com/TyControls/TyControls/issues/372))
- Grid: the dividers of the rows covered by the bottom fixed band could be grabbed. ([#373](https://github.com/TyControls/TyControls/issues/373))
- After an image list moved to another owner, freeing a tab control, page control, ribbon or tree view that used it left the list calling into the freed control, which hung or crashed. ([#318](https://github.com/TyControls/TyControls/issues/318))
- `TTySizeBox` resized a form that cannot be resized (`Resizable = False`, maximized, a fixed border). ([#315](https://github.com/TyControls/TyControls/issues/315))
- A title bar moved to another form still closed the form it came from. ([#328](https://github.com/TyControls/TyControls/issues/328))
- Windows: a `TTyForm` with `window-shadow: false` maximized from code reached under the taskbar; a maximized form with a maximum size got a client larger than its window; a form with `window-shadow: false` came back 14 px larger after a maximize and restore; a form shown maximized restored to the wrong size; a maximized window hung off the right and bottom of the work area, over a neighbouring monitor. ([#326](https://github.com/TyControls/TyControls/issues/326), [#327](https://github.com/TyControls/TyControls/issues/327), [#375](https://github.com/TyControls/TyControls/issues/375))
- A list group panel's own `StyleOverride` could not set `--listgroup-item-indent` or `--listgroup-item-inset`. ([#386](https://github.com/TyControls/TyControls/issues/386))
- macOS: later changes to a `TTyMenuBar`'s menu did not reach the system menu bar; a `TTyPopover`'s corners and the strip beside its arrow were painted, not transparent. ([#391](https://github.com/TyControls/TyControls/issues/391), [#392](https://github.com/TyControls/TyControls/issues/392))
- When the focus moved straight between the tabs and a control on the page, a tab strip's focus ring stayed where it was. ([#393](https://github.com/TyControls/TyControls/issues/393))

### Performance

- Adding icons to an image list in a loop no longer repaints the whole list on every add. ([#202](https://github.com/TyControls/TyControls/issues/202))
- Grid scrolling and repaints are as fast as before 3.0.4 (3.0.4 cost about 5 ms more a frame). ([#203](https://github.com/TyControls/TyControls/issues/203))
- Trees and grids no longer look up the theme again for every expander, check mark and sort mark. ([#204](https://github.com/TyControls/TyControls/issues/204))
- A control's own `StyleOverride` is no longer parsed again on every token read; a grid parsed it over a hundred times per paint. ([#224](https://github.com/TyControls/TyControls/issues/224), [#225](https://github.com/TyControls/TyControls/issues/225))
- Working out which rows a grid's tree column has collapsed no longer grows with the square of the row count, and group subtotals are no longer computed on every paint. ([#271](https://github.com/TyControls/TyControls/issues/271), [#272](https://github.com/TyControls/TyControls/issues/272))
- Moving the mouse over a grid repaints only what the hover changes, not the whole grid. ([#390](https://github.com/TyControls/TyControls/issues/390))
- List views, tree views, check lists, the extended combo box, the transfer and the cascader apply the changes made inside `BeginUpdate` once, at `EndUpdate`. ([#387](https://github.com/TyControls/TyControls/issues/387))

## [3.0.4] — 2026-11-04

A bug-fix release for 3.0. Every control's properties and events were checked: settings that did nothing, crashes and lost data are fixed. Borders and text are sharper, and every part of the table can be themed.

### Added

- Every part of the table can be themed: grid lines (colour, width, style and hiding, per direction), the header (separators, the rule below it, padding, font size and weight, the sorted and filtered looks), the sort mark, the hover scope, the selected-hover colour, the focus frame, the frozen line and its shadow, the footer rule and the current row number. One grid takes them in its `StyleOverride`; see the [tycss reference](docs/tycss-reference.en.md). ([#197](https://github.com/TyControls/TyControls/issues/197))
- A control's `StyleOverride` can set `--` tokens, for that control only. ([#98](https://github.com/TyControls/TyControls/issues/98), [#99](https://github.com/TyControls/TyControls/issues/99))
- The gap from a list or tree icon to its caption, and the tree main column's leading inset, are tokens. ([#98](https://github.com/TyControls/TyControls/issues/98), [#99](https://github.com/TyControls/TyControls/issues/99))
- Tree lines and the expander can be themed. ([#101](https://github.com/TyControls/TyControls/issues/101))
- Text fields' side padding and the room around the drop arrow are the tokens `--pad-field` and `--field-drop-pad`. ([#102](https://github.com/TyControls/TyControls/issues/102), [#103](https://github.com/TyControls/TyControls/issues/103))
- `GlyphKind` has a new value `tgNone`, so a glyph can be removed in the designer. ([#129](https://github.com/TyControls/TyControls/issues/129))

### Changed

- Borders, rounded fills and scroll bar thumbs land on whole pixels, so every control with a border changes by some pixels: straight edges are thinner and solid. ([#196](https://github.com/TyControls/TyControls/issues/196))
- Latin text on Windows now matches LCL and ordinary GDI programs pixel for pixel, as Chinese already did. Latin captions are slightly narrower, so an `AutoSize` control can change by a few pixels. ([#199](https://github.com/TyControls/TyControls/issues/199))
- The default table header is a light band with regular weight, and the built-in skins have table looks of their own. ([#197](https://github.com/TyControls/TyControls/issues/197))
- Expand, drop-down and submenu arrows share one shape, with size and colour from the theme. ([#100](https://github.com/TyControls/TyControls/issues/100))
- Text in a field starts further from the left border, matching the drop arrow on the right. ([#103](https://github.com/TyControls/TyControls/issues/103))
- `TTyRibbonQuickAccess` honours `Indent` and `Spacing`. With the defaults, buttons move 3 px right and sit 2 px further apart. ([#117](https://github.com/TyControls/TyControls/issues/117))
- `OnClick` on `TTyCheckBox` and `TTyRadioButton` fires when `Checked` changes, from code too, as in LCL, and not for a click on a radio button already checked. `TTyRadioGroup.OnClick` fires when `ItemIndex` changes. ([#188](https://github.com/TyControls/TyControls/issues/188))
- `#` in a `TTyMaskEdit` mask is a digit or sign that may be left out, as in LCL. A `##` from 2.x is now optional; write `00` to require the digits. ([#193](https://github.com/TyControls/TyControls/issues/193))
- A `TTyForm` maximized from its title bar reports `wsMaximized` in `WindowState` and fires `OnWindowStateChange`. ([#193](https://github.com/TyControls/TyControls/issues/193))
- `TTyEdit`, `TTyMemo`: text set from code or loaded with the form is where undo starts, so Ctrl+Z no longer empties a pre-filled field. ([#156](https://github.com/TyControls/TyControls/issues/156))
- `TTyDateTimePicker`: moving with the arrow keys in the drop-down calendar no longer changes the value; a click or Enter does, and Esc after that still goes back. `MinDate` and `MaxDate` limit by date, so a time on the `MaxDate` day stays. ([#160](https://github.com/TyControls/TyControls/issues/160))
- Menus: a menu taller than the work area scrolls; `AutoLineReduction` (the default) drops separators at the ends and in a row, always on Lazarus 3.x, which has no such property; opening a submenu fires its item's `OnClick`. ([#175](https://github.com/TyControls/TyControls/issues/175))
- `TTyRibbon`: KeyTips show and hide on a single press of Alt, as in Office, and no longer touch the form's `KeyPreview` and `OnKeyDown`. The File tab has a KeyTip too. ([#177](https://github.com/TyControls/TyControls/issues/177))
- `TTyBalloonHint` and `TTyNotification` no longer take the keyboard focus when they appear. ([#178](https://github.com/TyControls/TyControls/issues/178))
- `TTyRating.Value` rounds to whole stars, or half stars with `AllowHalf`, with halves going up: 2.5 stars is 3. ([#181](https://github.com/TyControls/TyControls/issues/181))
- `TTyComboBox` takes one Tab stop. In the open list, Up and Down move the highlight, Enter, Tab and F4 pick it, and Esc does not. ([#161](https://github.com/TyControls/TyControls/issues/161))
- With `goTabs`, Tab at the last cell (Shift+Tab at the first) leaves the grid, as in LCL. ([#139](https://github.com/TyControls/TyControls/issues/139))
- Properties that cannot act on a control are hidden in the designer: `CharCase` on numeric edits, `MaxLength`, `CharCase` and `ReadOnly` on pick-only combo boxes, the shell views' `Items` and the like, `ChildSizing` on text inputs, and the generated `Items` of `TTyFilterComboBox` and `TTyShellComboBox`. Forms that set them still open. ([#130](https://github.com/TyControls/TyControls/issues/130), [#163](https://github.com/TyControls/TyControls/issues/163), [#167](https://github.com/TyControls/TyControls/issues/167), [#192](https://github.com/TyControls/TyControls/issues/192))
- A form saved with 3.0.4 may not open or read back fully in an earlier 3.0.x if a `TTyValueListEditor` has rows, a `TTyFontListBox` has a font selected, or the title bar pins its button width. ([#152](https://github.com/TyControls/TyControls/issues/152), [#167](https://github.com/TyControls/TyControls/issues/167))

### Fixed

- Crashes after freeing an image list, a scroll box's content, a ribbon group or a cool band's control. ([#136](https://github.com/TyControls/TyControls/issues/136))
- Crashes when `Items` change during a click, or under a node or line a control still holds (radio and check groups, tree select, tree, memo). ([#137](https://github.com/TyControls/TyControls/issues/137))
- Gauges and meters raised an exception on every paint when `ValueFormat` had no float specifier. ([#138](https://github.com/TyControls/TyControls/issues/138))
- `TTyTrackBar` hung while painting with a large range and `Frequency` = 1. ([#187](https://github.com/TyControls/TyControls/issues/187))
- On a sorted, filtered or grouped grid or one with hidden rows, the arrow and page keys, Enter and the fill handle landed on the wrong rows; Ctrl+Home and Ctrl+End missed the first and last row; Tab and Enter did not reach the next cell while editing. ([#139](https://github.com/TyControls/TyControls/issues/139))
- Grid cut, editors and `Cells` writes lost or changed data: Ctrl+X cleared cells it had not copied, opening an editor and leaving it rewrote the cell, and a `Cells` write outside the grid raised nothing. ([#140](https://github.com/TyControls/TyControls/issues/140))
- List views, tree views and shell lists lost or moved the selection and the user's changes when the items changed. ([#141](https://github.com/TyControls/TyControls/issues/141))
- Values set in the designer were lost or changed when the form was reopened (`Cursor`, `Alignment`, `ExpandedHeight`, a saved multi-selection, column `Position` and `Width` and others). ([#108](https://github.com/TyControls/TyControls/issues/108), [#152](https://github.com/TyControls/TyControls/issues/152))
- A control's `Font.Size` and a container's `Font` for its children lost to the theme. ([#112](https://github.com/TyControls/TyControls/issues/112))
- Text in list rows, grid cells, tabs, headers, segments, gauges and charts ignored the control's `Font` and `StyleOverride`. ([#113](https://github.com/TyControls/TyControls/issues/113))
- `AutoSize := True` did nothing on 67 controls, and some did not fit again after a theme change. ([#114](https://github.com/TyControls/TyControls/issues/114))
- `BorderWidth` only worked on `TTyPanel`. ([#115](https://github.com/TyControls/TyControls/issues/115))
- Disabled controls, and the children of a disabled container, looked enabled. ([#118](https://github.com/TyControls/TyControls/issues/118))
- Controls did not lay out again after a theme, font or `StyleOverride` change. ([#146](https://github.com/TyControls/TyControls/issues/146))
- A one-property additive rule erased a control the theme leaves to the built-in layer. ([#106](https://github.com/TyControls/TyControls/issues/106))
- Children covered the frame, rounded corners and separator lines of panels, page controls, cards, group boxes and others. ([#133](https://github.com/TyControls/TyControls/issues/133))
- Controls on hidden pages answered Alt+key, and a few controls handled it wrongly. ([#142](https://github.com/TyControls/TyControls/issues/142))
- Clicks took the focus with `TabStop = False`; the menu bar took the focus from an edit, and F10 now opens its first menu; some focusable controls ignored the keyboard. ([#143](https://github.com/TyControls/TyControls/issues/143))
- Enter and Esc were swallowed, so the form's default and cancel buttons did not respond. ([#144](https://github.com/TyControls/TyControls/issues/144))
- Events fired while a form was loading or being destroyed. ([#145](https://github.com/TyControls/TyControls/issues/145))
- Drags kept going after the mouse capture was lost. ([#147](https://github.com/TyControls/TyControls/issues/147))
- Pop-ups were placed against the primary monitor only, and opened off screen on another one. ([#148](https://github.com/TyControls/TyControls/issues/148))
- Animation timers kept running while hidden and in the designer, and `TTyAnalogClock.Time` was saved in the form. ([#149](https://github.com/TyControls/TyControls/issues/149))
- Text inputs: AltGr ran shortcuts instead of typing on Polish and similar keyboards, and `OnKeyPress` could not filter the typed character. ([#150](https://github.com/TyControls/TyControls/issues/150))
- Buttons and check boxes: a held Space or Enter clicked repeatedly, and a quick second click was lost. ([#151](https://github.com/TyControls/TyControls/issues/151))
- Right-to-left: drop-downs, list rows, panel headers, popup menus and some labels did not mirror. ([#153](https://github.com/TyControls/TyControls/issues/153))
- Controls overwrote the application's `Cursor`, `Hint` and `ShowHint`. ([#154](https://github.com/TyControls/TyControls/issues/154))
- `TTyMemo`: a tab had no width, so tab-separated text ran together. The width is the token `--memo-tab-size`. ([#97](https://github.com/TyControls/TyControls/issues/97))
- `TTyMemo` fired no `OnChange` for a change through `Lines`. ([#110](https://github.com/TyControls/TyControls/issues/110))
- Numeric edits accepted pasted letters, and `TTyEdit.Text :=` ignored `CharCase`. ([#122](https://github.com/TyControls/TyControls/issues/122))
- `TTyEdit`: Shift+Del, Shift+Ins, Ctrl+Ins, Ctrl+Home, Ctrl+End, undo while read-only, `CharCase`, and copy and cut in a password field differed from LCL. ([#156](https://github.com/TyControls/TyControls/issues/156))
- `TTyMemo`: `ClearSelection`, `Clear`, `MaxLength`, Page Up and Down, drag-select scrolling and the wheel's line count were wrong. ([#157](https://github.com/TyControls/TyControls/issues/157))
- `TTyMaskEdit`: cut, paste, `SelText` and the IME could break the mask, and the focus did not return after a failed validation. ([#158](https://github.com/TyControls/TyControls/issues/158))
- Numeric edits: malformed text became 0, `OnChange` fired on every focus change, and buttons, sliders and menus changed the value while read-only. ([#159](https://github.com/TyControls/TyControls/issues/159))
- `TTySpinEdit` stepped from the old value, not the one typed, and `TTyUpDown` fired `OnChange` twice for a click after typing. ([#160](https://github.com/TyControls/TyControls/issues/160))
- `TTySpinEdit`: tabbing in and typing added to the value instead of replacing it. ([#189](https://github.com/TyControls/TyControls/issues/189))
- `TTyCalcEdit` and `TTyCalcCurrencyEdit` wrote the value back however the calculator closed, so Esc and a click away set the field to 0. ([#191](https://github.com/TyControls/TyControls/issues/191))
- Buttons: `Default` and `Cancel` set in code had no effect and the default button did not look like one; `TTySpeedButton` groups and `AllowAllUp` differed from LCL; `TTyColorButton` closed the form even when its dialog was cancelled. ([#119](https://github.com/TyControls/TyControls/issues/119))
- Combo boxes: `ItemHeight` set back to 0 kept its height, `Text :=` did not select the matching item, renaming the selected item cleared the selection, and the list highlight did not follow `Text`. ([#120](https://github.com/TyControls/TyControls/issues/120))
- `TTyColorComboBox` lost its "More..." row on a form, and the swatch properties and `cbIncludeNone` did nothing. ([#121](https://github.com/TyControls/TyControls/issues/121))
- Combo boxes: keys in the list and the field, `CloseUp`, the selection after item changes and the text of derived combo boxes were wrong. ([#161](https://github.com/TyControls/TyControls/issues/161))
- `TTyTreeSelect` and `TTyCascader` showed no text after a pick, and a reopen guard blocked `DropDown` from code. ([#162](https://github.com/TyControls/TyControls/issues/162))
- `TTyColorComboBox` changed the value twice for "More...", `TTyFilterComboBox` did not filter after loading, and `TTyShellComboBox` was empty without a `Directory`. ([#163](https://github.com/TyControls/TyControls/issues/163))
- List view report rows: the icon ignored `--listview-text-margin`. ([#98](https://github.com/TyControls/TyControls/issues/98))
- The tree's main column had no leading inset. ([#99](https://github.com/TyControls/TyControls/issues/99))
- Tree lines ran through the expander. ([#101](https://github.com/TyControls/TyControls/issues/101))
- List boxes: `ItemIndex :=` selected nothing with `MultiSelect`, inserts and deletes moved the selection to other rows, and arrow keys cleared it with `ExtendedSelect = False`. `TTyOfficeListBox` could select header rows. ([#123](https://github.com/TyControls/TyControls/issues/123))
- `TTyValueListEditor`: `Sorted` lost rows, the splitter and editor did not follow `ScrollWidth`, and an open editor still committed after `ReadOnly` was set. ([#124](https://github.com/TyControls/TyControls/issues/124))
- `TTyListView`: `Header.SortColumn`, `SortDirection`, `AutoSizeIndex` and `RowSelect` did nothing, editing with `MainColumn` still used column 0, and `AutoSort` also stopped sorting after item changes. ([#125](https://github.com/TyControls/TyControls/issues/125))
- `TTyTreeView`: changing `EmptyListMessage` did not repaint, and `Header.AutoSizeIndex` applied only on resize. ([#126](https://github.com/TyControls/TyControls/issues/126))
- Header options on list views, trees and grids (hover, column drag, click, sort switches, auto-spring, images, alignment) did nothing, and a grid header click also fired for a drag or a filter button. ([#155](https://github.com/TyControls/TyControls/issues/155))
- List boxes: a keyboard selection fired no `OnClick`, and `ItemHeight` 0, type-to-find, drag-select and horizontal scrolling were wrong. ([#164](https://github.com/TyControls/TyControls/issues/164))
- `TTyListView`: a right-click did not select, hover hit the wrong row in groups, the cut and disabled looks, horizontal scrolling and rename events were wrong, and the shell tree and list were not in step. ([#165](https://github.com/TyControls/TyControls/issues/165))
- `TTyTreeView`: Insert collapsed the node, a node expanded unsorted, `OnPaintText` could not change the font, and a double-click on the expander toggled once too often. ([#166](https://github.com/TyControls/TyControls/issues/166))
- `TTyValueListEditor` lost its rows when the form was reopened, `TTyTransfer` dropped `Objects` on a move, and `TTyListGroupPanel` did not report a click on the selected item. ([#167](https://github.com/TyControls/TyControls/issues/167))
- `TTyDrawGrid`: `OnClickCell`, `OnRightClickCell`, `OnCellButtonClick` and `OnHeaderRightClick` never fired. ([#109](https://github.com/TyControls/TyControls/issues/109))
- `TTyStringGrid`, `TTyDrawGrid`: a dragged column stayed where it was on screen. ([#111](https://github.com/TyControls/TyControls/issues/111))
- Grids: `MainColumn`, `AutoSizeIndex`, `IndicatorWidth`, `ShowIndicator`, `HeaderGroups`, `DefaultColWidth`, sorting and width limits did nothing or did not update. ([#127](https://github.com/TyControls/TyControls/issues/127))
- Grids: double-click, keyboard selection, `OnScrollHint`, `OnEditChange`, `OnCanEditCell`, `OnCanSort` and the end-of-resize events fired wrongly or not at all. ([#168](https://github.com/TyControls/TyControls/issues/168))
- Grids: inserting or deleting columns and rows misplaced sort keys, the cursor and header groups; sort settings, footers, find and replace, CSV load, Esc in the filter row, Delete and `UndoLimit` were wrong. ([#169](https://github.com/TyControls/TyControls/issues/169))
- Grids: a read-only check cell showed 1, `FixedRows` counted twice in the scroll range, the horizontal wheel was wrong, and changing a column colour at run time did not repaint. ([#170](https://github.com/TyControls/TyControls/issues/170))
- Grid text did not match other controls': heavier on dark themes, lighter on light ones, and without ClearType. ([#198](https://github.com/TyControls/TyControls/issues/198))
- `TTyExPanel` and `TTyPaintPanel` captions ignored `Alignment`, `VerticalAlignment`, `WordWrap` and `ShowAccelChar`. ([#116](https://github.com/TyControls/TyControls/issues/116))
- `TTyStatusBar` did not draw `SimpleText`, a `TTyCoolBar` band without a control took no place, `TTyListGroupPanel` heights lost to the theme, and `TTyImageView` zoom limits did not hold. ([#128](https://github.com/TyControls/TyControls/issues/128))
- `TTyCoolBar`: vertical bands all came out `BandHeight` long. ([#131](https://github.com/TyControls/TyControls/issues/131))
- `TTyCoolBar`: band captions (`ShowText`) were never drawn. ([#132](https://github.com/TyControls/TyControls/issues/132))
- Radio, check and button groups moved the selection to other items when `Items` changed; `ItemIndex` on a multi-select button group was wrong; radio buttons did not update when moved to another group. ([#171](https://github.com/TyControls/TyControls/issues/171))
- Check boxes, radio buttons, toggle switches and speed buttons did not follow an Action's `Checked` and `GroupIndex`, and a toggle switch did not show the Action's caption. ([#172](https://github.com/TyControls/TyControls/issues/172))
- Page controls: moving a page changed the active page, a switch lost the focus, side and multi-line tabs did not reflow, and `ActivePage := nil` was wrong. A tab set did not report the removal of its selected tab. ([#173](https://github.com/TyControls/TyControls/issues/173))
- `TTyExPanel` kept collapsed children in the Tab order, a group box's `Text` was its name, and card hover, the splitter's range, `TTyGridPanel`, `TTyRelativePanel` and a scroll box's controller change were wrong. ([#174](https://github.com/TyControls/TyControls/issues/174))
- macOS: drop-downs, menus and popovers opened in a modal dialog showed behind it. ([#104](https://github.com/TyControls/TyControls/issues/104))
- Menus: menu bar updates, actions and `Close` were wrong. ([#175](https://github.com/TyControls/TyControls/issues/175))
- A menu's `BannerCaption` was off-centre and partly cut off. ([#201](https://github.com/TyControls/TyControls/issues/201))
- `TTyToolBarEx` brought hidden buttons back and clipped its rows; tool button menus and the status bar's size grip were wrong; control and cool bars used the control's name as a caption, and cool band width limits did not hold. ([#176](https://github.com/TyControls/TyControls/issues/176))
- Ribbon: the gallery's inline row missed an item picked in its pop-up, arrow keys were wrong in the backstage, and the application menu lost submenus. ([#177](https://github.com/TyControls/TyControls/issues/177))
- Hints ignored `MaxWidth` and the DPI of the monitor they were on. ([#178](https://github.com/TyControls/TyControls/issues/178))
- `TTyBalloonHint` and `TTyPopover`: the arrow slid into the rounded corner. ([#134](https://github.com/TyControls/TyControls/issues/134))
- `TTyBalloonHint.Controller` sized the balloon but did not paint it. ([#135](https://github.com/TyControls/TyControls/issues/135))
- Dialogs: the dialog took Enter before the focused control, so a memo could not start a new line and Enter on No or Cancel returned the default button's result; find and replace events and progress were wrong; file dialogs asked `OnCanClose` on cancel and did not return `FilterIndex`; folder and value dialogs could be accepted with nothing chosen. ([#179](https://github.com/TyControls/TyControls/issues/179))
- Scroll bars did not repeat while a button was held, sent no end-of-scroll event and kept their size when `Kind` changed; arrow keys across the axis leaked to the form from scroll and track bars; the calendar's arrow keys in its views, `MinDate` after `MaxDate`, the lightness bar's limits and the calculator's focus were wrong. ([#180](https://github.com/TyControls/TyControls/issues/180))
- Gauges did not clamp `Value` when `Min` or `Max` changed; level meter segments, the sparkline's last point and the pie legend were wrong; `TTyHtmlLabel` did not wrap CJK text; glow and shadow labels were clipped; several fixes to images, badges and link labels. ([#181](https://github.com/TyControls/TyControls/issues/181))
- The month arrows of `TTyCalendar` and the drop-down calendar are now the library's own. ([#194](https://github.com/TyControls/TyControls/issues/194))
- `TTyValueListEditor`: `OnEditingDone` fired when an edit started; Ctrl+Enter now opens the dialog, Alt+Left and Alt+Right expand and collapse, and one click on the ... button opens it. ([#195](https://github.com/TyControls/TyControls/issues/195))
- Scroll bars and bordered controls looked blurry, with borders and rounded fills spread across two pixels. ([#196](https://github.com/TyControls/TyControls/issues/196))
- The header and row fills covered the frame of grids and lists, the whole header turned hover when the mouse was anywhere on a grid, and grid lines covered the selection frame. ([#197](https://github.com/TyControls/TyControls/issues/197))
- On Windows, text in controls without a background (labels, links and others) had no ClearType and looked softer than the rest. ([#200](https://github.com/TyControls/TyControls/issues/200))
- Expand, drop-down and submenu arrows had wrong shapes, were oversized and blurred; a drop field's arrow sat too close to the border and lost part of its second arm. ([#100](https://github.com/TyControls/TyControls/issues/100), [#102](https://github.com/TyControls/TyControls/issues/102))
- Designer: switching off a title bar button hid the one next to it. ([#105](https://github.com/TyControls/TyControls/issues/105))

### Performance

- Text-heavy repaints on Windows are faster: a run of text no longer asks the system whether ClearType is on. ([#107](https://github.com/TyControls/TyControls/issues/107))

## [3.0.3] — 2026-10-20

A bug-fix release for 3.0, mostly for macOS: sharp drawing on Retina screens, the system's window frame, and building the macOS version with Lazarus 3.x.

### Changed

- On macOS a `TTyForm` window now uses the system's window frame: rounded corners, the shadow, the traffic-light buttons, resizing from the edges, tiling and zoom are all the system's. Set `TTyTitleBar.MacTrafficLights` to False for the title bar's own drawn buttons. ([#80](https://github.com/TyControls/TyControls/issues/80), [#89](https://github.com/TyControls/TyControls/issues/89))
- On a macOS Retina screen a `TTyPainter` layer is twice the control's size. Code that works on `Bitmap` directly (`FillRect`, `PutImage` and so on) in `OnPaintSurface`, `OnDrawCell` and the like converts control coordinates to layer pixels with `Dev()`; see the [events documentation](docs/events.en.md#drawing-on-the-layer-on-a-retina-screen). `TyDeviceScaleRendering := False` takes all drawing back to one times. Windows and Linux are not affected. ([#83](https://github.com/TyControls/TyControls/issues/83))
- The Online Package Manager no longer lists GTK3 as a supported widgetset: LCL-GTK3 still has problems the library cannot work around. Building for GTK3 from source still works; see the [known issues](docs/known-issues.en.md). ([#95](https://github.com/TyControls/TyControls/issues/95))

### Fixed

- Text and graphics were blurry on macOS Retina screens. ([#83](https://github.com/TyControls/TyControls/issues/83), [#93](https://github.com/TyControls/TyControls/issues/93))
- Dark text came out too heavy on macOS. ([#91](https://github.com/TyControls/TyControls/issues/91))
- On Windows, control text was greyer and softer than the system's own. ([#90](https://github.com/TyControls/TyControls/issues/90))
- A control's `Font` name, bold, italic, underline, strikeout and colour had no effect (with `ParentFont` False). They are now laid over the theme's style; `StyleOverride` still wins. ([#92](https://github.com/TyControls/TyControls/issues/92))
- A `TMainMenu` in a `TTyForm`'s `Menu` put a native menu bar on the window on Windows and made it taller. `TTyForm` no longer uses the inherited `Menu`: the Object Inspector does not show it, the designer does not set it when a `TMainMenu` is dropped, and one already set is taken out of it with its shortcuts still working. Use a `TTyMenuBar` and the form's `MenuBar` for the window's menu. ([#78](https://github.com/TyControls/TyControls/issues/78))
- The slider of `TTyTrackEdit` and the buttons of `TTyComboEdit`, `TTyURLEdit`, `TTyCalcEdit` and the like showed the text I-beam. ([#84](https://github.com/TyControls/TyControls/issues/84))
- Scrolling a grid left a gap in its left border. ([#86](https://github.com/TyControls/TyControls/issues/86))
- With `WordWrap` off, `TTyMemo` could fall short of the end of a line with Arabic, Devanagari, combining marks or other text shaped as a run when scrolled sideways. ([#77](https://github.com/TyControls/TyControls/issues/77))
- Building the macOS version with Lazarus 3.x failed, also for projects that compile the library from source. ([#81](https://github.com/TyControls/TyControls/issues/81), [#88](https://github.com/TyControls/TyControls/issues/88))
- Some examples failed to build on macOS with an FPC internal error (DWARF3). ([#87](https://github.com/TyControls/TyControls/issues/87))
- Building the GTK3 version with a released Lazarus (before 4.99) failed. ([#82](https://github.com/TyControls/TyControls/issues/82))

## [3.0.2] — 2026-10-13

A bug-fix release for 3.0.

### Changed

- A standalone `TTyScrollBar` no longer takes the keyboard focus by default: `TabStop` now defaults to False, so the bar is not in the Tab order and a click does not focus it; set `TabStop := True` for the previous behaviour (Tab stop, click to focus, arrow and page keys). ([#56](https://github.com/TyControls/TyControls/issues/56))

### Fixed

- The built-in skins restyled only a few controls such as buttons and edits; tabs, grids, lists, trees, menus, scroll bars and the rest kept the default theme's rounded shapes. ([#47](https://github.com/TyControls/TyControls/issues/47))
- `TTyPageControl` and `TTyTabSet` tabs at the bottom, left or right kept their rounded corners on top. ([#45](https://github.com/TyControls/TyControls/issues/45))
- A `linear-gradient` with two stops ignored their positions. ([#49](https://github.com/TyControls/TyControls/issues/49))
- A left-aligned title bar caption jumped past the controls after it when the window was widened. ([#50](https://github.com/TyControls/TyControls/issues/50))
- `TTyRibbonQuickAccess.AddButton` showed its buttons in reverse order, the last one added on the left. ([#51](https://github.com/TyControls/TyControls/issues/51))
- Selected `TTyStringGrid` cells kept the normal dark text, hard to read on a dark accent. ([#46](https://github.com/TyControls/TyControls/issues/46))
- The `TTyStringGrid` cell editor stayed where it was when the grid scrolled or a column or row was resized, and a header sort dropped a value that had failed `OnValidateCell`. ([#48](https://github.com/TyControls/TyControls/issues/48))
- Up/Down while editing a `TTyStringGrid` cell or a header filter moved the keyboard focus to the scroll bar. ([#52](https://github.com/TyControls/TyControls/issues/52))
- `TTyStringGrid` PageUp/PageDown always moved 10 rows instead of a page. ([#57](https://github.com/TyControls/TyControls/issues/57))
- Up/Down on a `TTyStringGrid` pick-list cell sent the focus out of the grid and changed the cell to the next item. ([#59](https://github.com/TyControls/TyControls/issues/59))
- With row selection, or a range selected, `TTyStringGrid` did not show which cell the cursor was on. ([#60](https://github.com/TyControls/TyControls/issues/60))
- `OnMouseWheel`, `OnMouseWheelUp` and `OnMouseWheelDown` never fired on `TTyStringGrid` and `TTyDrawGrid`, nor on `TTyImageView` with a picture loaded. ([#62](https://github.com/TyControls/TyControls/issues/62))
- Typing on a `TTyStringGrid` cell lost the first key in every editor but the text editor: spin, memo, calculator, mask, date and pick-list cells. ([#64](https://github.com/TyControls/TyControls/issues/64))
- A number typed into a `TTyStringGrid` spin cell was lost when the edit ended. ([#66](https://github.com/TyControls/TyControls/issues/66))
- Ending an edit in a `TTyStringGrid` mask cell raised an error, and a value that did not fill the mask, an untouched one included, was written anyway; it is now refused with a message and only Esc leaves the cell. ([#67](https://github.com/TyControls/TyControls/issues/67), [#69](https://github.com/TyControls/TyControls/issues/69))
- Grid columns moved through `Index` (Move Up / Move Down in the collection editor) left their cells behind and went back to the old order on the next load. ([#70](https://github.com/TyControls/TyControls/issues/70))
- Without `toFullRowSelect`, a selected `TTyTreeView` node highlighted the whole row over the expand button and tree lines; only the caption is highlighted now. ([#71](https://github.com/TyControls/TyControls/issues/71))
- In a multi-select `TTyTreeView`, PgUp/PgDn, Left/Right, type-to-find, a click in the indent and a right click moved the focus without updating the selection, and `SelectedCount` drifted; Shift extended the range with Up/Down only. ([#72](https://github.com/TyControls/TyControls/issues/72))
- `toAutoTristateTracking` in `TTyTreeView` missed children made later and ignored `CheckState` and `Checked` set from code. ([#73](https://github.com/TyControls/TyControls/issues/73))
- `SelectAll` on a single-select `TTyTreeView` selected every node. ([#74](https://github.com/TyControls/TyControls/issues/74))
- Existing `TTyTreeView` rows kept their height when `DefaultNodeHeight`, the density or `toVariableNodeHeight` changed. ([#75](https://github.com/TyControls/TyControls/issues/75))
- With rows of different heights, `TTyTreeView` PgUp/PgDn skipped several pages at once. ([#76](https://github.com/TyControls/TyControls/issues/76))
- The `TTyListView` rename box closed the moment it opened. ([#54](https://github.com/TyControls/TyControls/issues/54))
- The scroll bars that grids, list boxes, list views, trees, `TTyMemo` and scroll boxes create for themselves could take the keyboard focus, so one click took it from the control. ([#55](https://github.com/TyControls/TyControls/issues/55))
- `TTyMemo.Text` came back with an extra trailing line break, and `Lines.LoadFromFile` followed by `SaveToFile` changed the file's final line break and line-break style. ([#58](https://github.com/TyControls/TyControls/issues/58))
- The `TTyImageView` wheel zoom did not keep the pointer's spot in place, and the wheel did nothing in the `TTyCascader` drop-down. ([#63](https://github.com/TyControls/TyControls/issues/63))
- The "more…" row and colour dialog title of the `TTyValueListEditor` colour drop-down, and the `TTyRibbon` overflow button hint, showed Chinese in any language. ([#68](https://github.com/TyControls/TyControls/issues/68))

### Performance

- `TTyMemo` with `WordWrap` off loads large texts much faster: 57 000 lines in under half a second instead of about 50 seconds. ([#77](https://github.com/TyControls/TyControls/issues/77))

## [3.0.1] — 2026-10-07

A bug-fix release for 3.0.

### Added

- `TTySpinEdit` / `TTyFloatSpinEdit` up/down buttons: the pointer turns into an arrow over them, they light up on hover and press, and holding one keeps stepping. ([#12](https://github.com/TyControls/TyControls/issues/12))
- `OnHelpClicked` on `TTyFindDialog` / `TTyReplaceDialog`: with `frShowHelp` in `Options` the dialog shows a Help button that fires it. ([#30](https://github.com/TyControls/TyControls/issues/30))

### Changed

- `TTyColorButton.DialogCaption` and `TTyColorComboBox.MoreCaption` default to empty, meaning the library's own text, translated with the application; the new `DialogTitle` and `MoreText` return the text actually shown. ([#41](https://github.com/TyControls/TyControls/issues/41))
- `TTyColorBox` / `TTyColorListBox` no longer write `Items` to the form file and rebuild them from `Style` on load; for a palette of your own, use `cbCustomColors` with `OnGetColors`, or `AddColor` at run time. ([#20](https://github.com/TyControls/TyControls/issues/20))
- `TTyFontComboBox` / `TTyFontListBox` no longer write `Items` to the form file and refill them from this machine's fonts on load. ([#26](https://github.com/TyControls/TyControls/issues/26))
- `TyEdit.embedded` has no padding in the built-in themes; a custom theme that defines it should add `padding: 0` too. ([#39](https://github.com/TyControls/TyControls/issues/39))

### Fixed

- The packages failed to build on Lazarus 3.x. ([#3](https://github.com/TyControls/TyControls/issues/3))
- A project made from the "TyControls Application" template did not show at run time the built-in theme picked in the designer; a project made with 3.0.0 needs the two lines described in the issue. ([#10](https://github.com/TyControls/TyControls/issues/10))
- With `AutoSize` on, `TTyCheckBox`, `TTyRadioButton`, `TTyTag`, `TTyLabel` and `TTyColorButton` came out too narrow and cut off or ellipsised the end of their caption. ([#11](https://github.com/TyControls/TyControls/issues/11))
- `TTyFloatSpinEdit`'s up/down buttons were smaller than `TTySpinEdit`'s. ([#17](https://github.com/TyControls/TyControls/issues/17))
- An editable `TTyComboBox` at its default height cut off the descenders of g, y, p and the like, and set its text further right than a non-editable one. ([#39](https://github.com/TyControls/TyControls/issues/39))
- An editable `TTyComboBox` whose `ItemIndex` was set in code showed an empty field, and picking that row from the list did not fill it either. ([#43](https://github.com/TyControls/TyControls/issues/43))
- A read-only `TTyDateTimePicker` could still change its value through the dropdown calendar. ([#35](https://github.com/TyControls/TyControls/issues/35))
- `TTyCurrencyEdit` lost or corrupted its value when the currency symbol contained a dot or a digit (`Fr.`, `kr.`, `US$1`). ([#38](https://github.com/TyControls/TyControls/issues/38))
- After scrolling, `TTyTreeView` painted rows over its header, and the last rows could not be scrolled into view. ([#19](https://github.com/TyControls/TyControls/issues/19))
- Ellipsising a very long text (hundreds of lines) nearly froze; a multi-line text in a single-line place now shows its first line. ([#18](https://github.com/TyControls/TyControls/issues/18))
- Every `TTyStringGrid` leaked two string lists when freed. ([#16](https://github.com/TyControls/TyControls/issues/16))
- Freeing a `TTyCoolBar` while its form was open raised an access violation. ([#15](https://github.com/TyControls/TyControls/issues/15))
- A `TTyColorBox` / `TTyColorListBox` read back from a form showed black swatches and lost its selected colour. ([#20](https://github.com/TyControls/TyControls/issues/20))
- `TTyFontComboBox` / `TTyFontListBox` wrote the machine's whole font list into the form file, so another machine listed the first machine's fonts. ([#26](https://github.com/TyControls/TyControls/issues/26))
- On Windows the font combo box, font list box and font dialog listed every CJK font twice, once as a vertical '@' alias that draws its glyphs on their side. ([#31](https://github.com/TyControls/TyControls/issues/31))
- `TTyRibbon` / `TTyPageControl`: a page moved away, or freed by a different owner, stayed in the page list. ([#21](https://github.com/TyControls/TyControls/issues/21))
- A `TTyRibbon` saved minimised expanded to just its tab strip after being read back. ([#23](https://github.com/TyControls/TyControls/issues/23))
- A `TTyForm` lost its content surface after being read if the surface had been renamed. ([#22](https://github.com/TyControls/TyControls/issues/22))
- Changing an icon font after a `TTyCharImage` / `TTyRibbonGallery` that used it was freed raised an access violation. ([#24](https://github.com/TyControls/TyControls/issues/24))
- Hints, balloon hints, popup menus, grids and the native styler kept pointing at a referenced component after it was freed on another form. ([#25](https://github.com/TyControls/TyControls/issues/25))
- File dialogs ignored `fdoPathMustExist`, and checked `fdoFileMustExist` only for one name in an open dialog. ([#29](https://github.com/TyControls/TyControls/issues/29))
- File dialogs asked `OnCanClose` before checking the name, so the dialog could stay open after `OnCanClose` said yes. ([#32](https://github.com/TyControls/TyControls/issues/32))
- The `frHide*`, `frDisable*` and `frShowHelp` options of `TTyFindDialog` / `TTyReplaceDialog` had no effect. ([#30](https://github.com/TyControls/TyControls/issues/30))
- `Description`, `Prompt`, `EmptyText` and other text properties were never translated in a translated application. ([#33](https://github.com/TyControls/TyControls/issues/33))
- `TTyColorButton`'s dialog title and `TTyColorComboBox`'s "More…" row stayed in English in a translated application. ([#41](https://github.com/TyControls/TyControls/issues/41))
- In a Chinese UI, the messages for a broken theme were in English, and the font dialog's preview showed no Chinese characters. ([#44](https://github.com/TyControls/TyControls/issues/44))
- Gradient and nine-slice backgrounds left some fields uninitialised: the same rule could resolve differently twice, and glass with `glass-blur` but no `glass-tint` took a random tint. ([#40](https://github.com/TyControls/TyControls/issues/40))
- Glass lost its tint when a `.tycss` rule wrote `glass-tint` before `background`, or when a later rule or a `StyleOverride` changed only the background. ([#42](https://github.com/TyControls/TyControls/issues/42))
- The tycss reference described `padding`, `alpha()` and gradient stops wrongly. ([#13](https://github.com/TyControls/TyControls/issues/13))

## [3.0.0] — 2026-09-30

TyControls 3.0, the first stable release. Only the changes below since RC3; everything that changed from 2.2 to 3.0 is in the 3.0.0-Beta through 3.0.0-RC3 sections.

### Added

- A gallery ([docs/gallery.en.md](docs/gallery.en.md)): every example and every tab page in light and dark, and all built-in themes side by side.

### Fixed

- On Windows with a non-default ClearType contrast, light text on dark themes came out lighter than the text Windows draws.
- The grid example's tab captions lost their `&`.

### Performance

- Text draws faster on Windows: text-heavy controls such as the grid and the memo take about a third less time for their first paint.

## [3.0.0-RC3] — 2026-09-28

Fixes a batch of layout errors under high-DPI scaling (150%, 175%; [#2](https://github.com/TyControls/TyControls/issues/2)) and blurry text on Windows. Still a release candidate: if nothing new comes in, this content becomes 3.0.0 final.

### Changed

- Text on Windows advances by whole pixels: in a Chinese font with no bold face of its own, bold text is 1 px wider per character, so a button with a hardcoded width may need widening or `AutoSize`.

### Fixed

- Text in every control on Windows looked softer and lighter than the text Windows draws; it is now as crisp and as heavy as the system's ClearType, without the colour fringes.
- At 150% and 175% scaling, text was measured at twice the DPI: labels spread their lines too far apart and wrapped early, and buttons and other controls came out taller and wider than designed, so rows of them overlapped. Controls created in code were affected too.
- At high DPI, a control with `AutoSize` on scaled in one direction only: a button's height and a wrapping label's width stayed at 100%, and the label wrapped into twice as many lines.
- A tool bar's `Indent` / `ButtonSpacing` / `ButtonHeight` / `ButtonWidth`, `TTyToolBarEx`'s overflow button and flyout, the `Spacing` of tool group, grid and relative panels, a status panel's `Width` and a splitter's `MinSize` did not scale at high DPI, so children crowded together or ran into each other.
- `TTyCoolBar`: at high DPI a band snapped back to its 100% width as soon as its gripper was touched, the seam lagged behind the pointer while dragging, and `AutoMaxWidth` stopped a band at just over half its content.
- The built-in dialogs kept 100% margins, columns and gaps at high DPI: the file dialog's navigation buttons lay over its file list, the font dialog's check boxes over its colour button, the editors' buttons ran out of the window, and messages wrapped at half their width.
- `TTyStringGrid`: the column filter drop-down did not scale at high DPI, and under modern density the filter row's editor opened over the column captions.
- `TTyShellListView` gave most of its width to the first column at high DPI and pushed the last two out of view.
- At high DPI, the figure in a gauge or circular progress was too big and stood out of the ring, and the calendar's today ring, the colour grid's selection ring, the list view's sort arrow, the ribbon's key tips, the status bar's grip and the tree's radio mark were drawn too thick or too large.
- The window's resize border, the smallest size a manual resize leaves, the drag threshold on a title bar, and the tolerance of a triple click and of the date picker's check box were only a little over half as forgiving at 175% as at 100%.

## [3.0.0-RC2] — 2026-09-27

Every issue reported against the RC has been addressed. Still a release candidate: if nothing new comes in, this content becomes 3.0.0 final.

### Added

- `TTyStringGrid` input validation: when `OnValidateCell` refuses a value the editor stays on its cell until the value is fixed or abandoned with `Esc`; when focus leaves the grid altogether, `OnInvalidEditExit` decides whether to abandon or keep the edit (abandon by default). Demonstrated on the grid example's Events page.
- The `system` theme follows the desktop's light/dark scheme and accent on Qt5 / Qt6 builds; GTK builds do not probe and keep the default look.

### Changed

- `TTyTransfer`'s middle buttons now draw chevrons (`>` / `>>` / `<` / `<<`), the doubled mark reading as one glyph.

### Fixed

- Switching to the `system` theme on Linux raised `List index out of bounds`.
- Following the system appearance on macOS no longer spawns a subprocess every 750 ms.
- Under modern density and skins with taller buttons (aero, for one), a message dialog's buttons hung out of the bottom strip; the file dialog's navigation buttons overlapped; rows laid out at a fixed stride in the find, font, colour, path, image-collection and structure editors clipped or overlapped.
- `TTyDateTimePicker`'s dropdown calendar was hardcoded to the classic 240×220, cramped under modern density and at high DPI; it now follows the theme's row height.
- `TTySteps` centres a horizontal step's title under its own marker, and the connector runs marker to marker.
- `TTyRibbon`'s large tiles were only an edit box tall under modern density; they now have their own theme size, `--ribbon-tile-height`.
- Windows XP: the system's blue frame on the left, right and bottom edges is gone, and opening a menu or dropdown no longer flashes the system caption over the window.
- `TTyStringGrid`'s spin, slider, memo, calculator, pick-list and date editors can now be abandoned with `Esc` (only the text and mask editors could).
- On a controller with a `ThemeName`, clearing or replacing `StyleOverride` had no effect, and the modern density pack stayed after switching back to classic.
- `TTySparkline`'s baseline floated up when the minimum was a large positive value.
- `TTyStringGrid`: dragging a column divider through the body selected a block of cells; pressing on a divider, or double-clicking it, sorted as well. Sorting now fires on release, and a press on a divider, a release elsewhere, or a column drag does not count as a click.
- `TTyTreeView`: double-clicking a column header expanded, collapsed or edited the last node clicked; a header click now sorts only when pressed and released on the same section.
- `WindowState = wsMaximized` set in the designer had no effect at run time (on Windows it could fill the whole monitor over the taskbar; on Linux nothing happened); the first show now maximizes to the work area, exactly as the caption button does.
- A title bar's `ShowMinimize` / `ShowMaximize` / `ShowClose` set to False in the designer still showed the buttons at start-up; they are now a second gate beside the form's `BorderIcons`, either one hides the button, and the form's sync no longer overwrites the bar's setting.
- With the maximize button hidden, a title-bar double-click, Aero Snap to the top edge and Win+Up still maximized; if any of `Resizable`, `biMaximize` in `BorderIcons` or the bar's `ShowMaximize` is off, all of them are now off too, while a maximized window can still restore.

## [3.0.0-RC] — 2026-08-31

Every issue reported against the Beta has been addressed; this is the release candidate for 3.0. From here the 3.0 line takes bug fixes only (the `3.0-fixes` branch).

### Added

- Structure editors: double-click (or right-click) a `TTyTreeView`, `TTyCascader`, `TTyTreeSelect` or `TTyListGroupPanel` to open a dedicated tree editor — the whole model in one tree, add/delete at any depth, move whole blocks up and down, and edit the selected node's properties right in the Object Inspector.
- `TTyTreeSelect` gains published `Items`: the dropdown tree can now be authored at design time and streams with the `.lfm` (it used to be code-only).
- `TTyListGroupPanel`: a design-time `Groups` nested collection (groups first, items under each); an `OnItemDblClick` event; `Tag` on groups and items; whole-sider collapse to an icon rail (`Collapsed`, with an optional bottom trigger band via `ShowCollapseTrigger`).
- `TTyTabSheet.TabVisible`: hide a page's tab while keeping the page; hide them all and switch from code for the wizard pattern.
- `TTyImageCollection`: double-click opens a TImageList-style manager — add, replace, rename, reorder, preview.
- `TTyChart` image export: `SaveToFile` / `SaveToStream` with PNG / BMP / JPG / TIFF and an explicit-format option.
- Design-time tab clicks switch pages on `TTyPageControl`, `TTyTabSet` and `TTyRibbon`; the PageControl context menu gains a "Show Page" jump list.
- Icon browser multi-pick: opened from an image list, each double-click adds the icon and shows its index badge at once, with the window staying open.

### Changed

- The license is pinned to the Modified LGPL-2.1 (or later) with the linking exception, matching the LCL.
- `TTyLucideImageList` no longer shows the irrelevant `Collection` / `IconFont` properties in the Object Inspector.

### Fixed

- Under themes with padding, `TTyMemo` and the list/dropdown family mis-measured their scroll range and row hit-testing, clipping the last line.
- `TTyMemo` now wraps mixed Latin/CJK lines at CJK characters instead of spaces only.
- Clicking a tab at design time left the mouse in a rubber-band selection; the Object Inspector kept showing a stale `ActivePageIndex` after a switch.
- A `TTyTabSet.TabIndex` set at design time was lost at run time.
- A collapsed `TTyListGroupPanel` rail made groups and items indistinguishable: groups now separate with a rule and icon-less rows show their caption's first glyph.
- `TTyCascader` painted the hover fill over the currently selected option.

## [3.0.0-Beta] — 2026-08-14

3.0 is the first stable release line. This release adds a large number of controls and aligns many APIs with the LCL; some of these changes are not backward compatible, so please read the Changed section before upgrading.

### Added

- Data grid `TTyStringGrid` / `TTyDrawGrid`: frozen rows/columns, million-row virtualization, multi-column sorting, conditional filtering plus an inline filter row, multi-level grouping with subtotals, cell merging, a summary band, 16 built-in editors plus a custom-editor interface, per-cell styling and borders, tree columns, drag-reordering of rows and columns, layout persistence, CSV import/export, Excel-compatible clipboard, per-cell `Objects[]`, `TStrings` views via `Rows` / `Cols`, and undo/redo.
- 14 modern UI controls: `TTyCard`, `TTyTag`, `TTyBadge`, `TTyAlert`, `TTyNotification`, `TTyPopover`, `TTySegmented`, `TTyPagination`, `TTySteps`, `TTyBreadcrumb`, `TTyTransfer`, `TTyTreeSelect`, `TTyCascader`, `TTyEmpty`.
- New controls `TTyFloatSpinEdit` (decimal spinner), `TTyLucideImageList` (image list backed by the bundled Lucide icons), `TTyIconBrowserDialog` (searchable icon browser).
- `TTyVirtualImageList` now inherits from `TCustomImageList` and can be assigned to any LCL or third-party control.
- Icons can be referenced by name: `TTyImage`, header columns, tabs, tree nodes, `TTyComboBoxEx`, and list-view items gained `ImageName` properties, so reordering an image list no longer changes which icon shows.
- `OnPaint` on every control, fired after the control finishes painting.
- `TTyForm.StyleOverride`: override a single form's appearance at runtime with a CSS snippet.
- `TTyTreeView` gained an `Items` node collection, editable at design time; virtual mode is unaffected.
- Tab strip: `TabPosition` (top/bottom/left/right), per-tab icons, `MultiLine`.
- Combo box: owner-draw (`csOwnerDrawFixed`, …), the always-visible `csSimple` list, per-item heights, `ItemHeight` / `TextHint` / `ReadOnly`, writable `DroppedDown`, `SelStart` / `SelText`, `OnGetItems` lazy loading; list-box horizontal scrolling (`ScrollWidth`).
- `TTyToolBar`: six `TTyToolButton` styles, `Grouped` adjacency groups, `HotImages` / `DisabledImages`, `ShowCaptions`, `ButtonWidth` / `DropDownWidth` / `List`, `OnPaintButton`, explicit row breaks.
- Date-time picker: null-date support (`NullInputAllowed` / `NullDate` / `TextForNullDate`), two-digit years expanded via `CenturyFrom`, `LeadingZeros`, `Esc` reverts the whole edit, A / P keys set AM/PM, Space toggles the check box.
- `TTyUpDown`: two-way `Associate` binding, `OnChanging` / `OnChangingEx` veto events, a directional `OnArrowClick`, `MinRepeatInterval`.
- Text controls: `TTyMemo.Alignment` / `CharCase`, `TTyEdit.EchoMode`, `Modified`, multicast `OnChange`, public `CaretLine` / `CaretCol` / `SetCaret`, accessibility roles.
- Shapes: `TTyShape` covers all 15 LCL shapes plus custom polygons (`OnShapePoints`) and `OnShapeClick`; `TTyStarShape.PointDown`; triangular `TTyArrow` heads.
- `TTyImage`: shared image lists (`Images` / `ImageIndex`), `StretchInEnabled` / `StretchOutEnabled`, `KeepOriginXWhenClipped` / `KeepOriginYWhenClipped`, `AntialiasingMode`, `OnPictureChanged`.
- `TTyImageCollection.Images` streams to the `.lfm`, editable at design time; same-name entries form a multi-resolution set.
- Docking: `TTyPanel` / `TTyGroupBox` / `TTyPageControl` / `TTyControlBar` support `DockSite` and the full set of docking events.
- Track-bar ticks (`TickMarks` / `TickStyle` / `Reversed`); progress bar `Step` / `StepIt` / `StepBy`, on-bar text, four orientations.
- `TTyScrollBar.LiveTracking`; `TTySplitter.AutoSnap`; `TTyPanel.VerticalAlignment`; `TTyDivider.LeftIndent`.
- Status bar `AutoHint` and owner-drawn panels (`OnDrawPanel`); menu bar `RightJustify`; popup-menu owner-draw protocol, `TrackButton`, `SubMenuImages`, `GlyphShowMode`.
- Grid `Options` set: about 21 LCL behavior flags in one place.
- Calendar and date-picker month and weekday names follow the application language.
- Group controls: `Buttons[]` / `CheckEnabled[]` / `OnItemClick`, arrow-key navigation between items.
- List, combo, check, and color controls gained many LCL members: tri-state `State[]`, `ItemEnabled[]`, writable `Colors[]`, `OnSelectionChange`, `ExtendedSelect`, design-time-editable `TTyComboBoxEx.ItemsEx`, and more.
- Shell controls: `Root` / `Path` / `ObjectTypes` / `FileSortType` / `OnAddItem`, plus cross-linking between tree, list, and filter combo.
- Value list editor: `KeyOptions`, writable `Keys[]`.
- Themes: new semantic colors `--success` / `--warning`; badge tokens `--badge-inset` / `--badge-min-size`.
- New example antdesign: an Ant Design Pro-style admin with runtime theming.

### Changed

- A `TTyForm`'s visual controls now live on the content container `Surface` (`TTyFormSurface`); existing forms must move their controls into `Surface`. Non-visual components and `TTyDialog` are unaffected. See [docs/controls/ttyform.md](docs/controls/ttyform.md).
- `TTyMaskEdit` now uses the LCL / Delphi mask language (`0` / `9` / `L` / `A` / `C` / `H` / `B`, case sections, `;` parts); old-syntax `#` masks raise an exception. An empty masked edit now shows the placeholder (`SpaceChar`), `Text` returns the display string (use the new `MaskedValue` for the value), losing focus validates and raises `ETyMaskError` when incomplete (`ValidateEdit` can be called explicitly), and assigning `Text` goes through the mask like pasting does.
- `TTyMemo.SelStart` / `SelLength` count full line breaks, matching offsets into `Text`.
- `TTyEdit` / `TTyMemo` `ClearSelection` now deletes the selected text (LCL semantics); the old collapse-only behavior is renamed `CollapseSelection`.
- `TTyListBox.Items` changed type from `TStringList` to `TStrings`.
- All `Images` properties are now `TCustomImageList` and accept both the library's vector lists and plain LCL image lists.
- `TTyVirtualImageList` / `TTyGlyphImageList` `Draw` now uses the LCL parameter order `(Canvas, X, Y, Index, Enabled)`; the sized variant is renamed `DrawIndex`. Old four-integer calls fail to compile.
- Data grid: `VisibleRowCount` now means rows that fit the viewport (use `FilteredRowCount` for the filtered row count); `ClearRows` / `ClearCols` now delete rows/columns (use `ClearRowContents` / `ClearColContents` to clear contents); `SaveToStream` / `LoadFromStream` now store the full layout (use `SaveToCSVStream` / `LoadFromCSVStream` for CSV); `Selection` is writable; the new `Objects` / `Cols` / `Rows` may collide with same-named members in descendants (a compile-time duplicate-identifier error).
- `TTyValueListEditor`: `Values` is now keyed by name (use `ValueFromIndex` for row access) and `ValueOf` is gone; `VisibleRowCount` now means rows that fit the viewport (the old meaning is `DisplayRowCount`); `InsertRow` uses the LCL signature; `RowCount` is writable.
- `TTyTreeView`: `GetNodeAt(X, Y)` now has the LCL meaning (the old method is `GetNodeAtOffset`); `Selected` now returns the current node (use `NodeSelected[]` for by-index access); `OnDragOver` and the other LCL drag events belong to the application again (in-tree drag vetoing moved to `OnNodeDragOver`).
- `TTyListView` `OnChange` / `OnChanging` / `OnSelectItem` now use the LCL signatures; re-selecting an already-selected row no longer fires `OnSelectItem`.
- `TTyScrollBox.ScrollBy` and `TTyMemo.ScrollBy` now scroll the view / the text.
- `TTyImage`: `Proportional` no longer upscales; `Center` and `Transparent` default to `False` (matching `TImage`) — forms relying on the old defaults must set them explicitly.
- `TTySpinEdit`: `MaxValue` defaults to 0 (no limit); `MinValue = MaxValue` means unlimited; `OnChange` now fires on every keystroke, with committed-value changes reported by the new `OnValueChange`.
- `TTyDateTimePicker`: assigning `DateTime` from code no longer fires `OnChange` (opt back in with `dtpoDoChangeOnSetDateTime`); format strings are no longer silently doubled; clicking an adjacent month's gray cell selects it and flips the month (restore the old behavior with `dsNoMonthChange`).
- `TTyCalendar`: `FirstDayOfWeek` defaults to following the system; out-of-range `Date` assignments raise (use `SetDateClamped` to clamp).
- Out-of-range `TTyCheckGroup.Checked[]` and `TTyRadioGroup.ItemIndex` assignments raise.
- `TTyCheckGroup` / `TTyRadioGroup` multi-column layout defaults to row-major (new `ColumnLayout` property, LCL default); single-column groups are unaffected.
- `TTyToolBar.Indent` is horizontal-only; vertical padding moved to the new `ContentPadY`.
- Shell controls: `TTyShellListView.Refresh` renamed `UpdateView`; `TTyShellTreeView.SelectPath` is now a `Boolean` function and assigning an invalid `Directory` raises; directory expansion re-reads the disk by default (`ecmKeepChildren` restores the old behavior); the 7 published event slots (`OnGetText`, …) belong to the application again.
- `TTyScrollPanel.AutoScroll` renamed `AutoPan`.
- `TTyPanel` / `TTyTabSheet` / `TTyDivider` `Caption` and `Text` are unified.
- `TTyCheckComboBox`: `Objects[]` belongs to the application; the item state's `Checked` became `State: TCheckBoxState` plus a new `Enabled`.
- `TTyColorButton`: new LCL-compatible `ButtonColor` and `OnColorChanged`; `OnColorChange` now fires on any color change; `Caption` parses `&` mnemonics.
- `TTyEdit.PasswordChar := #0` now disables masking.
- `TTyGauge` no longer publishes `Caption`.
- `TTyTabStrip.TabHeight`: negative means automatic height; 0 still hides the strip.
- `TTyHeaderControl`: the three section events' first parameter is now typed `TTyHeaderControl`; `OnSectionResize` fires once on release, with the drag reported by the new `OnSectionTrack`.
- `TTyUpDown`: `OnArrowClick` fires after the value changes; `Wrap` carries over instead of discarding overflow.
- `TTyTrackBar`: `Frequency` defaults to 1; `Orientation` swaps width and height.
- `TTyPaintPanel` design-time default size is now 105×105.
- `TTyGlyphLayout` gained `glRight` / `glBottom` (appended at the end); `HasGlyphSource` renamed `CanShowGlyph` and made public.
- Theme tokens: the spin-button arrow override tokens renamed from `--glyph-arrow-up/down` to `--glyph-triangle-up/down`.

### Fixed

- Editable combo boxes no longer draw a double border.
- Spin buttons, scroll-bar ends, and tab-strip scroll keys now draw solid triangles; their oversized icon padding is fixed too.
- Menu-button and date-picker dropdown markers now match the combo box.
- Track bar: the track is now a centered groove (new theme key `TyTrackGroove`) and ticks no longer overlap it.
- Trailing widgets in the edit family sit at a consistent distance from the border.
- `window-shadow: false`: the shadow actually turns off; deactivating no longer reveals a classic system caption; edge resizing works; fixed-size windows now get a shadow too.
- At 250% scaling the title bar is no longer double height and the min/max/close glyphs are no longer overweight.
- Cross-monitor DPI (PerMonitorV2) round trips restore the layout exactly.
- The aero theme gained a real dark mode; classic is pinned light; the danger button works in all 15 built-in themes; black corner blocks under aero are gone.
- Windowed controls on gradient containers rebuild their background from the matching gradient slice instead of a flat color.
- Radio groups: clicking focuses the clicked item; rows no longer overlap; the whole group is a single tab stop.
- CoolBar / ToolBarEx / ControlBar: children no longer erase the container border; CoolBar grip dragging matches the native rebar and supports reordering.
- Scroll box: no more flicker while dragging; anchored children inside the viewport scroll along.
- Read-only grids block paste, cut, and the fill handle; per-cell/per-column locks apply to filling; Ctrl+X added.
- Grid: oversized pastes grow the grid instead of dropping data; CSV fields containing newlines parse correctly; the sort triangle shows; grouping no longer drops the sort column; merged ranges follow row/column insertion; `hoAutoResize` and header icons work; null rows keep their position when the sort direction flips.
- A batch of set-but-ignored members now work: `TTySplitter.ResizeStyle`, toolbar `ShowCaptions`, tree-node `Ghosted`, popup-menu `OnPopup` / `Close` / dynamic items, `TTyColorButton.Caption`, `TTyScrollBar.LargeChange`, `TTyColorBox.Style`, menu-item `ShowAlwaysCheckable`, `TTyPanel.BorderWidth`, and `ActivePage` and friends are now published.
- Masked edit: pasting and `InjectBackspace` / `InjectDelete` no longer bypass the mask; Delete no longer removes mask literals.
- Menus: disabled top-level menus draw gray and don't open; caption-only top-level items fire `OnClick`; item `Hint` reaches `Application.Hint`; unchecked `AutoCheck` items draw an empty check box; disabled item icons draw gray.
- `TTyShape` / `TTyStarShape` hit-test against the actual shape; `PtInShape` is public.
- The localized check-box true word applies immediately; toolbar captions measure and draw with the same engine, so English no longer truncates; the Ribbon File tab is translatable; ~740 strings across 43 examples are translatable.
- 42 examples gained application manifests (common-controls v6 and DPI declarations).
- `TTySpeedButton.Down := True` releases the rest of its group; single-select list-box `ClearSelection` works; assigning an off-palette color to the color combo no longer appends a row; `ShowHidden` applies immediately; the file list re-reads the disk after an F2 rename; `TTyShellListView.OnCompare` is called; file-size units are translatable.
- Header control: the last section reports its real width (new `EffectiveSectionWidth`); width constraints apply on all four resize paths; header icons draw.
- Drag-reordering tabs no longer desyncs headers from pages; a page moved to another `TTyPageControl` is released by its old owner.
- The File → New TyControls Dialog template no longer produces two title bars or an `EClassNotFound` error.
- The unpainted right/bottom edge line on borderless resizable windows is gone.
- macOS: Chinese text renders crisp and complete; the IME candidate window follows the caret (Edit / Memo).
- GTK2: container panels no longer render black; modal dialogs can be dragged.
- `TTyMemo`: the caret lands correctly after Backspace at a line's end and at the last line's start.

### Performance

- Grid cell text is cached across frames; scrolling a large grid spends about 1/20 of the previous paint time.
- Cross-monitor DPI synchronization is 42% faster.

## [2.2.0] — 2026-07-04

A large feature release. The headline is the **dialog subsystem**: **TTyForm** gains complete window chrome
(caption buttons), joined by **11 fully custom-drawn dialog components** with matching global functions, IDE
integration and a standalone example. It also adds **three small controls** (tri-state CheckBox, editable
ComboBox, TTyTabSet), completes the per-control API docs, and fixes many display issues that only surfaced on
a real machine (notably Windows 10).

### Added — Dialogs

- **TTyForm window chrome** — the title bar's minimize / maximize / close buttons are now controlled by
  `BorderIcons` (`BorderIcons:=[]` removes every button); whether the window is resizable is set by
  `Resizable`. The old `ShowMinimize` / `ShowMaximize` properties are removed.
- **11 fully custom-drawn dialog components** — LCL-parity, usable both as drop-in components and via global
  functions:
  - **Message box** (`TyShowMessage` / `TyMessageDlg`) with full button sets, results and type glyphs.
  - **Input / password / multi-line text** (`TyInputQuery` / `TyPasswordQuery` / `TyTextQuery`).
  - **List value picker** and **folder picker** (New Folder, expandable directory tree).
  - **Colour picker** (HSV + hue bar + RGB / CMYK / Alpha / Hex) and **font picker** (family / size / style /
    colour / preview).
  - **Find / Replace** (modeless, `OnFind` / `OnReplace`) and a cancelable **progress dialog**.
  - Every dialog supports `OnShow` / `OnClose` / `OnCanClose`.
- **IDE integration** — a new **TyControls Dialogs** palette group, palette icons for all 11 dialogs, a
  File > New **TyControls Dialog** template, and double-click-to-preview in the designer.
- **Examples** — a new standalone **dialogs example** demonstrating all 11 dialogs; the main demo gains a
  dialog grid too.

### Added — three small controls

- **Tri-state CheckBox** — `State` / `AllowGrayed`, with a grayed (indeterminate) glyph.
- **Editable ComboBox** — free text entry (`csDropDown`) with prefix autocomplete.
- **TTyTabSet** — a pure tab strip (not a page container).

### Added — Documentation

- **Per-control API docs for every control** (properties / events / states / theme variants / examples),
  including the previously-undocumented TreeView, Calendar, DateTimePicker, Splitter, StatusBar, ToolBar,
  TabSet, menus and NativeStyler, plus a controls index under `docs/controls/`.

### Added — example overhaul

- Every single-control example now uses the **TTyForm + TTyTitleBar** custom frame and shows more of each
  control's features.
- Seven new dedicated examples: tabset, calendar, datetimepicker, splitter, statusbar, toolbar, menu;
  the `tabcontrol` example now uses TTyPageControl + TTyTabSheet.

### Fixed

- **Windows 10 white / transparent windows** — windows and containers (dialogs, group boxes, tabs, disabled
  controls) no longer bleed glass or white on Windows 10, and no longer wash out white when the window loses
  focus.
- **Washed-out disabled controls** — disabled controls no longer look faded or show a white background.
- **Side stripes on resizable windows** — resizable windows no longer show accent / white vertical stripes on
  the left and right edges.
- **Editable ComboBox typing** — typing no longer loses focus or characters, the autocomplete popup no longer
  flickers, and clicking a suggestion fills in the correct value.
- **Tab scroll arrows** — with many tabs, the left / right scroll arrows no longer cover the first / last tab.
- **Date picker dropdown crash** — opening the calendar dropdown no longer crashes when using the global
  default theme.
- **Progress dialog flicker** — the progress dialog's text and bar no longer flicker.
- **Double-click-maximize crash** — double-clicking the title bar to maximize no longer crashes on
  multi-monitor / unusual setups.
- **Chinese UI** — on a Chinese OS, message-box buttons show 确定 / 取消 etc., and the dialogs and demo
  examples follow the system language.
- **Example fixes** — assorted example startup crashes and display glitches (radiobutton startup crash,
  GroupBox title overlap, splitter drag direction, etc.).

## [2.1.1] — 2026-06-30

A bug-fix release focused on the green image theme's on-device look and a few IDE design-time glitches.

### Fixed

- **green theme** — every container (toolbar, title bar, status bar, panel, group box, tab,
  separator, scrollbar) is now **100% transparent**, so the photo background shows through cleanly,
  with no frosting or solid fill.
- **TTyForm glass/photo backdrop** — rebuilt the instant a theme is applied: picking an image theme
  via Custom… now shows the photo **immediately** (no more minimize/restore to trigger it); the
  toolbar and status bar sample the photo too.
- **Minimize** — the main form minimizes to the taskbar (not a small box in a screen corner);
  minimizing a popup child window no longer minimizes the whole app.
- **TTyToolBar separator** — seamless with the toolbar background on solid themes (no odd fill
  patch), and shows the photo through on image themes.
- **IDE designer**
  - Switching **TTyPageControl** pages no longer leaves the old page's controls behind (set
    `csNoDesignVisible` before `Visible` so the shown-state re-evaluates immediately).
  - Internal sub-controls of **TTyTreeView / TTyListBox / TTyMemo** (scrollbars, and the
    TTyTreeView inline editor) no longer leak into the designer.

## [2.1.0] — 2026-06-30

A large feature release. The headline is **TTyTreeView**, a full VirtualTreeView-class virtual
tree, joined by five more new controls, native window resize and window effects for **TTyForm**,
and keyboard mnemonics across the whole library.

### Added — New controls

- **TTyTreeView** — a virtual, data-on-demand tree that scales to millions of nodes:
  - Lazy 3-stage node initialization; an incremental height/position cache with fast hit-testing.
  - Multi-column with a draggable header — column **resize**, **reorder**, **auto-size / spring**.
  - **Sorting** — `OnCompareNodes`, click-to-sort header with a direction glyph, lazy-aware merge sort.
  - **Checkboxes** with tri-state + automatic tri-state propagation, and **radio-button** nodes.
  - **Multi-selection** (Ctrl / Shift / Ctrl+A) and **full-row** select.
  - **Variable per-node row height** (`OnMeasureItem`).
  - **Incremental type-to-find** search.
  - **Per-cell owner-draw** (`OnDrawNode` / `OnAfterCellPaint`).
  - **Inline cell editing** (F2 / double-click; Enter commits, Esc cancels; `OnEditing` / `OnNewText`).
  - **Intra-tree node drag-drop** — reorder or reparent, accent drop-mark, circular-reparent guard.
- **TTySplitter** — drag to resize a neighbouring control.
- **TTyStatusBar** — paneled status bar.
- **TTyToolBar** — toolbar with separators.
- **TTyDateTimePicker** — segmented date/time editing with a drop-down calendar and a time spinner.
- **TTyCalendar** — calendar with day → month → year drill-down.

### Added — TTyForm

- Native window **resize** (Windows custom frame: `WS_THICKFRAME` + `WM_NCCALCSIZE` /
  `WM_NCHITTEST`) with a published **`Resizable`** property; maximize fills the monitor work area;
  title-bar drag and top-edge resize.
- OS **rounded corners + native drop shadow** (Windows 11 DWM / macOS), on by default, opt-out via CSS.

### Added — Interaction, theming, i18n

- **Mnemonics** — `&`-accelerators with Alt-underline display and Alt+letter activation across
  menus, buttons, check boxes, radio buttons, group boxes, labels and tabs.
- **TTyNativeStyler** — harmonizes native / third-party LCL controls with the active theme.
- **TTyComboBox** — shared themed drop-down popup.
- **Internationalization** — `resourcestring`s plus English and Simplified-Chinese `.po` catalogs
  for theme diagnostics, design-time strings and the demo (with a runtime language switcher).

### Fixed

- **TreeView** — node icons not painting (the ImageList draw was erased by the BGRA composite and
  is now drawn after it; the real root cause was `MainColumn` being assigned before columns
  existed); HiDPI vertical axis (scroll / hit-test / scroll-into-view); embedded scrollbars for
  huge ranges (minimum thumb size, 64-bit position mapping, constructor-time creation); expand
  chevron size; horizontal scrolling; a managed node-data leak on teardown; multi-select count
  integrity on delete / clear.
- **TTyForm** — maximize edge slipping under the taskbar; double-click-maximize "growing in place";
  top-edge resize; a too-thick top frame.
- **Theming** — crash when a dual-mode theme is loaded without a mode; `TTyNativeStyler` text colour
  on dark themes.
- **TTyEdit** — the caret height now tracks the font line-height (it was tied to the box height,
  which gave a stunted caret in tight hosts such as the tree's inline editor).
- **TTyMemo** — text-measurement performance (a per-line width cache).

### Platform

- **macOS** — compile + run fixes (a process unit for OS theme detection, `CGFloat`, multi-monitor
  startup positioning).
- **IME** support on custom-drawn edits (Qt6 / GTK2).

### Notes

- Native window resize is **Windows-only** in this release; GTK / Qt / Cocoa fall back to a manual
  resize gutter (a native handoff is planned).

## [2.0.0] — 2026-06-20

Initial 2.x baseline: the custom-drawn control set on the `.tycss` v2 theme engine (merge-then-
resolve, tiered tokens, dual `@mode`, OS light/dark + accent follow, hot-reload + lint), a 12-theme
built-in pack, per-component `About` metadata, and the release tooling.
