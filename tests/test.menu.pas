unit test.menu;
{$mode objfpc}{$H+}
interface
uses Classes, SysUtils, Types, Controls, Forms, Menus, LCLVersion, fpcunit, testregistry, tyControls.Menu, tyControls.Accel,
  LCLType, ActnList, tyControls.DropButtons, tyControls.Popup, test.danglingrefs,
  Graphics, BGRABitmap, tyControls.Controller, tyControls.Form, tyControls.Panel;
type
  TMenuModelTest = class(TTestCase)
  published
    procedure TestBuildRowsMapsFields;
    procedure TestParseMnemonic;
    procedure TestBuildRowsParsesMnemonic;
    procedure TestHeaderRowWhenAllowed;
    procedure TestNoHeaderByDefault;
    procedure TestBareDashStaysSeparator;
    procedure TestBuildRowsCarriesImageIndex;
  end;

  { Probe subclass: exposes TTyMenuView's protected geometry + navigation seams so
    the pure measure/hit-test/highlight logic is exercised headlessly (no window). }
  TTyMenuViewAccess = class(TTyMenuView)
  public
    function RowCount: Integer;
    function MeasureHeight(APPI: Integer): Integer;
    function MeasureWidth(APPI: Integer): Integer;
    function RowTop(AIndex, APPI: Integer): Integer;
    function RowAtY(AY, APPI: Integer): Integer;
    procedure SetHighlight(AIndex: Integer);
    procedure MoveHighlight(ADelta: Integer);
    function Highlight: Integer;
    // Hover-open seams: SimulateHoverOnto highlights a row and arms the lazy hover-open
    // exactly as a mouse-move onto a new row does; TickHover runs the timer fire.
    procedure SimulateHoverOnto(AIndex: Integer);
    procedure TickHover;
  end;

  TMenuViewTest = class(TTestCase)
  private
    FOpenedIndex: Integer;
    procedure HandleOpenSubmenu(Sender: TObject; AIndex: Integer);
  published
    procedure TestMeasureAndHitTest;
    procedure TestKeyboardHighlightSkipsSeparatorsAndDisabled;
    procedure TestHoverOnSubmenuRowFiresOpenAfterTick;
    procedure TestHeaderRowNotSelectable;
    procedure TestBannerWidensPopup;
    procedure TestTheBannerCaptionIsCentredInItsStrip;
  end;

  { Probe subclass: exposes TTyMenuPopup's protected ComputeBounds seam so the
    anchor->screen-rect placement (with edge flipping) is testable without a real
    win32 popup form (the GUI window itself raises 1407 headless). }
  TTyMenuPopupAccess = class(TTyMenuPopup)
  public
    function ComputeBounds(const AAnchor: TRect; AWidth, AHeight, APPI: Integer;
      AToRight: Boolean): TRect;
    function ChildRowCountForTest: Integer;
  end;

  { Verifies TTyMenuPopup (Task 4): the borderless TForm host + cascade. The window
    itself needs a GUI loop, so we exercise the headless seams: ComputeBounds (anchor
    -> screen rect with screen-edge flipping) and that activating a leaf row fires the
    source item's OnClick (the activation path a real click runs). FFired is set by
    the leaf's OnClick handler. }
  TMenuPopupTest = class(TTestCase)
  private
    FFired: Boolean;
    {$IFDEF LCLGTK3}
    FCloseCount: Integer;
    procedure MenuClosed(Sender: TObject);
    {$ENDIF}
    procedure LeafClick(Sender: TObject);
  private
    FRoot: TTyMenuPopup;        // DismissClick: the cascade it dismisses
    FCloses: Integer;           // the root's OnClose
    FMid: TTyMenuPopup;         // DropThenDismissClick: the level whose child it drops first
    procedure DismissClick(Sender: TObject);
    procedure DropThenDismissClick(Sender: TObject);
    procedure ClickAboveClick(Sender: TObject);
    procedure RootClosed(Sender: TObject);
    function PopupsUnder(APopup: TTyMenuPopup): Integer;
  published
    procedure TestActivateLeafFiresItemOnClick;
    procedure TestComputeBoundsFlipsNearScreenEdges;
    procedure TestOpenSubmenuParentDoesNotRaiseAndPopulatesChild;
    { #612: an item of a submenu whose OnClick shows a modal window. The window takes the
      activation, the root dismisses the cascade from the modal message loop, and the popup
      that is running the click -- with its view and form -- must outlive it: nothing reads a
      freed popup, and it goes once the click has returned to the message loop. }
    procedure TestASubmenuItemThatDismissesTheMenuKeepsItsPopupUntilTheClickReturns;
    procedure TestTheViewThatWasClickedIsStillThereWhenTheClickReturns;
    procedure TestASubmenuParentWhoseOnClickDismissesTheMenuOpensNothing;
    { Three levels: the root lets go of the middle one, which is not clicking itself but owns
      the one that is. }
    procedure TestTheLevelsAboveAClickAreKeptWithIt;
    { The middle level drops the clicking one first (the pointer moved to another of its rows
      while a handler ran the message loop), then the root dismisses the middle one: the
      clicking popup is no longer anyone's child, and still must not go with its owner. }
    procedure TestAPopupLetGoOfTwiceOverIsStillKept;
    { A handler that runs the message loop, and the user clicks an item of the level above
      meanwhile, which dismisses the menu: the level above is not freed under the first click. }
    procedure TestAClickInsideAClickFreesNothingUnderTheOuterOne;
    { With real windows: the cascade that is let go of is hidden at once. }
    procedure TestACascadeLetGoOfIsHidden;
    {$IFDEF LCLGTK3}
    procedure TestWaylandPanelPressDismissesMenuAndCascade;
    procedure TestWaylandKeepsParentAnchorAtMap;
    procedure TestWaylandSubmenuReleasesBarCapture;
    procedure TestWaylandContextMenuUsesPopupComponent;
    {$ENDIF}
  end;

  { Probe subclass: exposes TTyMenuBar's protected top-cell geometry seams so the
    horizontal cell layout + hit-test (which top item an X falls in) is testable
    headlessly, without a real bar window (the GUI window raises 1407 headless). }
  TTyMenuBarAccess = class(TTyMenuBar)
  public
    function TopCount: Integer;
    function TopCaption(AIndex: Integer): string;
    function TopCellWidth(AIndex, APPI: Integer): Integer;
    function TopLeft(AIndex, APPI: Integer): Integer;
    function TopAtX(AX, APPI: Integer): Integer;
    function FitWidth(APPI: Integer): Integer;
  end;

  { Verifies TTyMenuBar (Task 5): an associated TMainMenu rendered as horizontal top
    cells. The cell layout + hit-test are pure geometry (TopCount/TopCaption/TopLeft/
    TopAtX), exercised here with no window. }
  TMenuBarTest = class(TTestCase)
  published
    procedure TestTopCellsAndHitTest;
    procedure TestAutoSizeWidthFitsContentExceptAlignTopBottom;
  end;

  { Verifies TTyPopupMenu (Task 7): a themed context menu over the LCL TPopupMenu
    model. PopUp(X,Y) routes to our themed TTyMenuPopup renderer instead of the native
    menu; choosing a row fires the source item's OnClick. The window itself needs a GUI
    loop, so we drive the activation path through the ActivateRowForTest seam (mirrors
    choosing the row in the themed popup). FFired is set by the leaf's OnClick handler. }
  TPopupMenuTest = class(TTestCase)
  private
    FFired: Boolean;
    procedure LeafClick(Sender: TObject);
  published
    procedure TestPopupRoutesToThemedRendererAndFires;
  end;

  { #577. A menu bar in a title bar: its top-level items resolve with the bar's style classes,
    'on-titlebar' included, as a control's own style does; the rows of its drop-downs do not. }
  TMenuBarOnTitleBarTest = class(TTestCase)
  published
    procedure TestTopItemsPaintTheTitleBarInk;
    { #790: the panel is what lies behind them then. }
    procedure TestInAPanelWithAFaceTheItemsKeepThePlainInk;
    procedure TestAPlainBarAndTheDropDownRowsKeepThePlainInk;
    procedure TestTheBarsStyleClassReachesItsItems;
    procedure TestEveryBuiltinThemeReadsOnItsTitleBar;
  end;

  { #763: a menu bar that is disabled looks it. }
  TMenuBarDisabledTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TTyForm;
    FPanel: TTyPanel;
    FTitleBar: TTyTitleBar;
    FMenu: TMainMenu;
    FBar: TTyCustomMenuBar;
    procedure Build(AParent: TWinControl; const ACss: string = '');
    function  Shot: TBGRABitmap;
    function  Inked(AInk: TColor): Integer;
    procedure CheckSame(const AWhat: string; A, B: TBGRABitmap);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ADisabledBarGreysAllItsItems;
    procedure ItLooksDisabledInADisabledParent;
    procedure OnATitleBarItTakesTheTitleBarsDisabledInk;
    procedure ItShowsNothingOfThePointer;
    procedure AThemeThatSaysNothingGetsTheBaseLook;
    procedure AnOpacityOfTheBarFadesItOnce;
    procedure AnOpacityOfTheRestingBarDoesNotCount;
    { #768 }
    procedure ItsAccessKeysOpenNothing;
  end;

implementation

uses
  {$IFDEF LCLGTK3}LazGtk3, LazGdk3, LazGObject2, gtk3widgets, tyControls.PlatformWS,{$ENDIF}
  LMessages, BGRABitmapTypes, ExtCtrls, tyControls.Types, tyControls.Base, tyControls.BuiltinThemes;

procedure TMenuModelTest.TestBuildRowsMapsFields;
var mm: TMainMenu; top, sub: TMenuItem; rows: TTyMenuRowArray;
begin
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); top.Caption := 'File';        mm.Items.Add(top);
    // children of 'File': an item with a shortcut, a separator, a checked item, a submenu
    sub := TMenuItem.Create(mm); sub.Caption := 'Open'; sub.ShortCut := ShortCut(Ord('O'), [ssCtrl]);
    top.Add(sub);
    top.Add(NewLine);                                          // separator ('-')
    sub := TMenuItem.Create(mm); sub.Caption := 'Word Wrap'; sub.Checked := True; top.Add(sub);
    sub := TMenuItem.Create(mm); sub.Caption := 'Recent';
    sub.Add(NewItem('doc.txt', 0, False, True, nil, 0, ''));   // makes 'Recent' a submenu
    top.Add(sub);
    sub := TMenuItem.Create(mm); sub.Caption := 'Hidden'; sub.Visible := False; top.Add(sub);

    rows := TyBuildMenuRows(top);                              // rows for File's dropdown
    AssertEquals('visible rows', 4, Length(rows));             // Open, sep, Word Wrap, Recent (Hidden skipped)
    AssertEquals('open caption', 'Open', rows[0].Caption);
    AssertTrue ('open has shortcut text', rows[0].ShortcutText <> '');
    AssertTrue ('row1 is separator', rows[1].Kind = mrkSeparator);
    AssertTrue ('word wrap checked', rows[2].Checked);
    AssertEquals('no-shortcut item has EMPTY shortcut text (not "Unknown")', '', rows[2].ShortcutText);
    AssertTrue ('recent has submenu', rows[3].HasSubmenu);
  finally
    mm.Free;
  end;
end;

procedure TMenuModelTest.TestParseMnemonic;
var disp: string; pos: Integer; m: Char;
begin
  // single '&' -> mnemonic on the NEXT char, '&' removed from display
  m := TyParseMnemonic('&File', disp, pos);
  AssertEquals('display strips &', 'File', disp);
  AssertEquals('mnemonic char', 'F', m);
  AssertEquals('mnemonic pos (1-based)', 1, pos);

  // mid-word mnemonic
  m := TyParseMnemonic('Save &As', disp, pos);
  AssertEquals('display', 'Save As', disp);
  AssertEquals('mnemonic char', 'A', m);
  AssertEquals('mnemonic pos', 6, pos);

  // '&&' -> literal '&', no mnemonic
  m := TyParseMnemonic('Fish && Chips', disp, pos);
  AssertEquals('display keeps one &', 'Fish & Chips', disp);
  AssertEquals('no mnemonic', #0, m);
  AssertEquals('no mnemonic pos', 0, pos);

  // no '&' at all
  m := TyParseMnemonic('Edit', disp, pos);
  AssertEquals('display unchanged', 'Edit', disp);
  AssertEquals('no mnemonic', #0, m);

  // mnemonic is upper-cased
  m := TyParseMnemonic('e&xit', disp, pos);
  AssertEquals('display', 'exit', disp);
  AssertEquals('mnemonic upper-cased', 'X', m);
  AssertEquals('pos', 2, pos);
end;

procedure TMenuModelTest.TestBuildRowsParsesMnemonic;
var mm: TMainMenu; top, it: TMenuItem; rows: TTyMenuRowArray;
begin
  // TyBuildMenuRows must populate Display + Mnemonic from each item's '&' caption
  // (the letter-jump + underline rely on these per-row fields).
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); top.Caption := 'File'; mm.Items.Add(top);
    it := TMenuItem.Create(mm); it.Caption := '&Open'; top.Add(it);
    it := TMenuItem.Create(mm); it.Caption := 'E&xit'; top.Add(it);
    rows := TyBuildMenuRows(top);
    AssertEquals('open display', 'Open', rows[0].Display);
    AssertEquals('open mnemonic', 'O', rows[0].Mnemonic);
    AssertEquals('open mnemonic pos', 1, rows[0].MnemonicPos);
    AssertEquals('exit display', 'Exit', rows[1].Display);
    AssertEquals('exit mnemonic', 'X', rows[1].Mnemonic);
    AssertEquals('exit mnemonic pos', 2, rows[1].MnemonicPos);
  finally mm.Free; end;
end;

procedure TMenuModelTest.TestHeaderRowWhenAllowed;
var mm: TMainMenu; top, it: TMenuItem; rows: TTyMenuRowArray;
begin
  // With AAllowHeaders, a '-Text' caption builds as a non-item SECTION HEADER captioned 'Text'.
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); top.Caption := 'File'; mm.Items.Add(top);
    it := TMenuItem.Create(mm); it.Caption := '- File Operations'; top.Add(it);
    it := TMenuItem.Create(mm); it.Caption := '&Open'; top.Add(it);
    rows := TyBuildMenuRows(top, True);
    AssertEquals('row 0 is a header', Ord(mrkHeader), Ord(rows[0].Kind));
    AssertEquals('header display trimmed', 'File Operations', rows[0].Display);
    AssertEquals('row 1 is a normal item', Ord(mrkItem), Ord(rows[1].Kind));
  finally mm.Free; end;
end;

procedure TMenuModelTest.TestNoHeaderByDefault;
var mm: TMainMenu; top, it: TMenuItem; rows: TTyMenuRowArray;
begin
  // Default (AAllowHeaders=False): '-Text' stays a plain clickable item — the base menu is unchanged.
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); top.Caption := 'File'; mm.Items.Add(top);
    it := TMenuItem.Create(mm); it.Caption := '-Not A Header'; top.Add(it);
    rows := TyBuildMenuRows(top);
    AssertEquals('stays a normal item', Ord(mrkItem), Ord(rows[0].Kind));
  finally mm.Free; end;
end;

procedure TMenuModelTest.TestBareDashStaysSeparator;
var mm: TMainMenu; top: TMenuItem; rows: TTyMenuRowArray;
begin
  // A bare '-' is a plain separator in BOTH modes (headers need text after the dash).
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    { Between two items: a line alone is dropped by AutoLineReduction (#175). }
    top.Add(NewItem('A', 0, False, True, nil, 0, ''));
    top.Add(NewLine);
    top.Add(NewItem('B', 0, False, True, nil, 0, ''));
    rows := TyBuildMenuRows(top, True);
    AssertEquals('bare dash is a separator even with headers on', Ord(mrkSeparator), Ord(rows[1].Kind));
  finally mm.Free; end;
end;

procedure TMenuModelTest.TestBuildRowsCarriesImageIndex;
var mm: TMainMenu; top, it: TMenuItem; rows: TTyMenuRowArray;
begin
  // Items carry their ImageIndex (for the icon column); non-items default to -1.
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    it := TMenuItem.Create(mm); it.Caption := 'Save'; it.ImageIndex := 3; top.Add(it);
    top.Add(NewLine);
    rows := TyBuildMenuRows(top);
    AssertEquals('item keeps its image index', 3, rows[0].ImageIndex);
    AssertEquals('separator has no image', -1, rows[1].ImageIndex);
  finally mm.Free; end;
end;

{ TTyMenuViewAccess }

function TTyMenuViewAccess.RowCount: Integer;
begin
  Result := inherited RowCount;
end;

function TTyMenuViewAccess.MeasureHeight(APPI: Integer): Integer;
begin
  Result := inherited MeasureHeight(APPI);
end;

function TTyMenuViewAccess.MeasureWidth(APPI: Integer): Integer;
begin
  Result := inherited MeasureWidth(APPI);
end;

function TTyMenuViewAccess.RowTop(AIndex, APPI: Integer): Integer;
begin
  Result := inherited RowTop(AIndex, APPI);
end;

function TTyMenuViewAccess.RowAtY(AY, APPI: Integer): Integer;
begin
  Result := inherited RowAtY(AY, APPI);
end;

procedure TTyMenuViewAccess.SetHighlight(AIndex: Integer);
begin
  inherited SetHighlight(AIndex);
end;

procedure TTyMenuViewAccess.MoveHighlight(ADelta: Integer);
begin
  inherited MoveHighlight(ADelta);
end;

function TTyMenuViewAccess.Highlight: Integer;
begin
  Result := inherited Highlight;
end;

procedure TTyMenuViewAccess.SimulateHoverOnto(AIndex: Integer);
begin
  // Mirror a mouse-move onto a NEW row: set the highlight, then arm the lazy
  // hover-open exactly as TTyMenuView.MouseMove does when the highlight changes.
  inherited SetHighlight(AIndex);
  inherited UpdateHoverOpen;
end;

procedure TTyMenuViewAccess.TickHover;
begin
  inherited TickHoverForTest;
end;

{ TTyMenuPopupAccess }

function TTyMenuPopupAccess.ComputeBounds(const AAnchor: TRect;
  AWidth, AHeight, APPI: Integer; AToRight: Boolean): TRect;
begin
  Result := inherited ComputeBounds(AAnchor, AWidth, AHeight, APPI, AToRight);
end;

function TTyMenuPopupAccess.ChildRowCountForTest: Integer;
begin
  Result := inherited ChildRowCountForTest;
end;

{ TTyMenuBarAccess }

function TTyMenuBarAccess.TopCount: Integer;
begin
  Result := inherited TopCount;
end;

function TTyMenuBarAccess.TopCaption(AIndex: Integer): string;
begin
  Result := inherited TopCaption(AIndex);
end;

function TTyMenuBarAccess.TopCellWidth(AIndex, APPI: Integer): Integer;
begin
  Result := inherited TopCellWidth(AIndex, APPI);
end;

function TTyMenuBarAccess.TopLeft(AIndex, APPI: Integer): Integer;
begin
  Result := inherited TopLeft(AIndex, APPI);
end;

function TTyMenuBarAccess.TopAtX(AX, APPI: Integer): Integer;
begin
  Result := inherited TopAtX(AX, APPI);
end;

function TTyMenuBarAccess.FitWidth(APPI: Integer): Integer;
begin
  Result := inherited FitWidth(APPI);
end;

{ TMenuViewTest }

procedure TMenuViewTest.HandleOpenSubmenu(Sender: TObject; AIndex: Integer);
begin
  FOpenedIndex := AIndex;
end;

procedure TMenuViewTest.TestHoverOnSubmenuRowFiresOpenAfterTick;
var v: TTyMenuViewAccess; mm: TMainMenu; top, sub: TMenuItem;
begin
  FOpenedIndex := -1;
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); top.Caption := 'File'; mm.Items.Add(top);
    // row 0: a plain leaf; row 1: a submenu parent (has a child item).
    top.Add(NewItem('Open', 0, False, True, nil, 0, ''));
    sub := TMenuItem.Create(mm); sub.Caption := 'Recent';
    sub.Add(NewItem('doc.txt', 0, False, True, nil, 0, ''));   // makes 'Recent' a submenu
    top.Add(sub);

    v := TTyMenuViewAccess.Create(nil);
    try
      v.SetRows(TyBuildMenuRows(top));
      v.OnOpenSubmenu := @HandleOpenSubmenu;

      // Hover the plain leaf (row 0): a tick must NOT fire OnOpenSubmenu (no submenu).
      v.SimulateHoverOnto(0);
      v.TickHover;
      AssertEquals('leaf hover does not open a submenu', -1, FOpenedIndex);

      // Hover the submenu row (row 1): arms the lazy hover-open; the tick fires it.
      v.SimulateHoverOnto(1);
      AssertEquals('not opened until the timer ticks', -1, FOpenedIndex);
      v.TickHover;
      AssertEquals('hover tick opens the submenu row', 1, FOpenedIndex);

      // Moving the highlight off the submenu row before a tick cancels the pending open.
      FOpenedIndex := -1;
      v.SimulateHoverOnto(1);   // re-arm on the submenu row
      v.SimulateHoverOnto(0);   // then move onto the leaf (disarms)
      v.TickHover;
      AssertEquals('moving off the submenu row cancels the pending open', -1, FOpenedIndex);
    finally v.Free; end;
  finally mm.Free; end;
end;

procedure TMenuViewTest.TestMeasureAndHitTest;
var v: TTyMenuViewAccess; mm: TMainMenu; top: TMenuItem;
begin
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); top.Caption := 'Edit'; mm.Items.Add(top);
    top.Add(NewItem('Cut',  0, False, True, nil, 0, ''));
    top.Add(NewLine);
    top.Add(NewItem('Copy', 0, False, True, nil, 0, ''));
    v := TTyMenuViewAccess.Create(nil);
    try
      v.SetRows(TyBuildMenuRows(top));
      AssertEquals('3 rows', 3, v.RowCount);
      // height = item rows * itemH + separators * sepH (+ vertical padding); just assert > 0 + monotonic
      AssertTrue('height positive', v.MeasureHeight(96) > 0);
      // hit-test: y inside row 0 maps to 0; the separator row reports -1 (not selectable)
      AssertEquals('row 0 hit', 0, v.RowAtY(v.RowTop(0, 96) + 1, 96));
      AssertEquals('separator not selectable', -1, v.RowAtY(v.RowTop(1, 96) + 1, 96));
    finally v.Free; end;
  finally mm.Free; end;
end;

procedure TMenuViewTest.TestKeyboardHighlightSkipsSeparatorsAndDisabled;
var v: TTyMenuViewAccess; mm: TMainMenu; top: TMenuItem;
begin
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    top.Add(NewItem('A', 0, False, True,  nil, 0, ''));
    top.Add(NewLine);
    top.Add(NewItem('B', 0, False, False, nil, 0, ''));  // disabled (Enabled=False)
    top.Add(NewItem('C', 0, False, True,  nil, 0, ''));
    v := TTyMenuViewAccess.Create(nil);
    try
      v.SetRows(TyBuildMenuRows(top));
      v.SetHighlight(-1);
      v.MoveHighlight(+1); AssertEquals('first selectable A', 0, v.Highlight);
      v.MoveHighlight(+1); AssertEquals('skip sep+disabled to C', 3, v.Highlight);
      v.MoveHighlight(+1); AssertEquals('wraps to A', 0, v.Highlight);
      v.MoveHighlight(-1); AssertEquals('prev wraps to C', 3, v.Highlight);
    finally v.Free; end;
  finally mm.Free; end;
end;

procedure TMenuViewTest.TestHeaderRowNotSelectable;
var v: TTyMenuViewAccess; mm: TMainMenu; top, it: TMenuItem;
begin
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    it := TMenuItem.Create(mm); it.Caption := '-Section'; top.Add(it);   // header  (row 0)
    it := TMenuItem.Create(mm); it.Caption := 'A';        top.Add(it);   // item    (row 1)
    it := TMenuItem.Create(mm); it.Caption := 'B';        top.Add(it);   // item    (row 2)
    v := TTyMenuViewAccess.Create(nil);
    try
      v.SetRows(TyBuildMenuRows(top, True));
      v.SetHighlight(-1);
      v.MoveHighlight(+1);
      AssertEquals('keyboard highlight skips the header onto the first item', 1, v.Highlight);
      AssertEquals('header row does not hit-test as selectable',
        -1, v.RowAtY(v.RowTop(0, 96) + 2, 96));
      AssertEquals('the item row below it does', 1, v.RowAtY(v.RowTop(1, 96) + 2, 96));
    finally v.Free; end;
  finally mm.Free; end;
end;

procedure TMenuViewTest.TestBannerWidensPopup;
var v: TTyMenuViewAccess; mm: TMainMenu; top: TMenuItem; w0, w1: Integer;
begin
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    top.Add(NewItem('Item', 0, False, True, nil, 0, ''));
    v := TTyMenuViewAccess.Create(nil);
    try
      v.SetRows(TyBuildMenuRows(top));
      w0 := v.MeasureWidth(96);
      v.BannerWidth := 30;            // 30 logical px @ 96 PPI
      w1 := v.MeasureWidth(96);
      AssertEquals('the banner reserves its width in the popup', w0 + 30, w1);
    finally v.Free; end;
  finally mm.Free; end;
end;

procedure TMenuViewTest.TestTheBannerCaptionIsCentredInItsStrip;
const
  Strip = 26;
var
  Blue: TBGRAPixel;
  v: TTyMenuViewAccess;
  mm: TMainMenu;
  top: TMenuItem;
  ctl: TTyStyleController;
  host: TBitmap;
  shot: TBGRABitmap;
  i, x, y, first, last, h: Integer;
  ink: Boolean;
begin
  Blue := BGRA(0, 0, 255);  // TBGRAPixel field order depends on the widgetset
  ctl := TTyStyleController.Create(nil);
  mm := TMainMenu.Create(nil);
  host := TBitmap.Create;
  shot := nil;
  v := nil;
  try
    ctl.LoadThemeCss('TyMenuView { background: #FFFFFF; border-width: 0px; }' +
      'TyMenuItem:active { background: #0000FF; color: #FFFFFF; font-size: 9px; }');
    top := TMenuItem.Create(mm);
    mm.Items.Add(top);
    for i := 0 to 7 do
      top.Add(NewItem('Item', 0, False, True, nil, 0, ''));
    v := TTyMenuViewAccess.Create(nil);
    v.Controller := ctl;
    v.BannerWidth := Strip;
    v.BannerCaption := 'TyControls';
    v.SetRows(TyBuildMenuRows(top));
    h := v.MeasureHeight(96);
    host.PixelFormat := pf24bit;
    host.SetSize(200, h);
    v.RenderTo(host.Canvas, Rect(0, 0, 200, h), 96);
    shot := TBGRABitmap.Create(host);
    first := Strip;
    last := -1;
    for x := 0 to Strip - 1 do
    begin
      ink := False;
      for y := 2 to h - 3 do
        if shot.GetPixel(x, y) <> Blue then ink := True;
      if ink then
      begin
        if x < first then first := x;
        if x > last then last := x;
      end;
    end;
    AssertTrue('precondition: the caption drew', last >= first);
    AssertTrue(Format('the caption ends inside the strip, its last column is %d of %d', [last, Strip]),
      last < Strip - 1);
    { Not to the pixel: the line is what is centred, and its ink sits a little off inside it. }
    AssertTrue(Format('as much strip each side: %d left, %d right', [first, Strip - 1 - last]),
      Abs(first - (Strip - 1 - last)) <= 3);
  finally
    shot.Free;
    host.Free;
    v.Free;
    mm.Free;
    ctl.Free;
  end;
end;

{ TMenuPopupTest }

{$IFDEF LCLGTK3}
procedure TMenuPopupTest.MenuClosed(Sender: TObject);
begin
  Inc(FCloseCount);
end;

procedure AnchorApplied(window: PGdkWindow; flipped, placed: PGdkRectangle;
  flipX, flipY: LongBool; data: Pointer); cdecl;
begin
  if placed <> nil then PBoolean(data)^ := True;
end;

procedure WaitForAnchor(win: PGdkWindow; var anchored: Boolean);
var
  i: Integer;
begin
  for i := 1 to 5 do
  begin
    gdk_display_sync(gdk_window_get_display(win));
    Application.ProcessMessages;
    if anchored then Break;
  end;
end;

procedure TMenuPopupTest.TestWaylandKeepsParentAnchorAtMap;
var
  host: TTyForm;
  child: TForm;
  win: PGdkWindow;
  anchored: Boolean;
begin
  if not TyIsGtk3Wayland then Exit;
  host := TTyForm.CreateNew(nil);
  try
    host.SetBounds(20, 20, 320, 200);
    host.Show;
    Application.ProcessMessages;
    child := TForm.CreateNew(host);
    child.BorderStyle := bsNone;
    child.Position := poDesigned;
    { Deliberately disagree with the parent-relative row, as when the
      screen-based placement clamps a submenu to a second monitor. }
    child.SetBounds(2560, 172, 109, 48);
    TyAnchorPopupRect(child, host, Rect(0, 24, 159, 44), pamRightOf);
    win := gtk_widget_get_window(TGtk3Widget(child.Handle).Widget);
    anchored := False;
    { GDK only emits moved-to-rect for a rectangle placement. A last
      minute window move from GtkWindow.show silently cancels it. }
    g_signal_connect_data(PGObject(win), 'moved-to-rect', TGCallback(@AnchorApplied),
      @anchored, nil, []);
    child.Show;
    WaitForAnchor(win, anchored);
    AssertTrue('the compositor positioned the child from the row', anchored);
    child.Hide;
  finally
    host.Free;
  end;
end;

procedure TMenuPopupTest.TestWaylandSubmenuReleasesBarCapture;
var
  host: TTyForm;
  bar: TTyMenuBar;
  menu: TMainMenu;
  pop: TTyMenuPopupAccess;
begin
  if not TyIsGtk3Wayland then Exit;
  host := TTyForm.CreateNew(nil);
  try
    bar := TTyMenuBar.Create(host);
    bar.Parent := host;
    bar.Align := alTop;
    menu := TMainMenu.Create(host);
    menu.Items.Add(NewSubMenu('View', 0, '', [NewSubMenu('More', 0, '',
      [NewItem('Item', 0, False, True, @LeafClick, 0, '')])]));
    bar.Menu := menu;
    host.Show;
    Application.ProcessMessages;
    { LCL captures the bar on mouse-down, before it opens the dropdown.
      GTK routes the release to the dropdown. }
    SetCaptureControl(bar);
    AssertTrue('the bar captured the press', GetCaptureControl = bar);
    bar.OpenTopForTest(0);
    pop := TTyMenuPopupAccess(bar.PopupForTest);
    AssertNotNull('dropdown', pop);
    pop.ActivateRowForTest(0);
    AssertNotNull('submenu', pop.ChildForTest);
    { The leaf takes a fresh capture on press and releases it before Click. }
    SetCaptureControl(pop.ChildForTest.ViewForTest);
    SetCaptureControl(nil);
    FFired := False;
    pop.ChildForTest.ActivateRowForTest(0);
    Application.ProcessMessages;
    AssertTrue('the submenu item ran', FFired);
    AssertFalse('the full cascade closed', pop.IsOpen);
    AssertFalse('the bar must not intercept the next click',
      gtk_widget_has_grab(TGtk3Widget(bar.Handle).Widget));
  finally
    host.Free;
  end;
end;

procedure TMenuPopupTest.TestWaylandContextMenuUsesPopupComponent;
var
  host: TTyForm;
  title: TTyTitleBar;
  menu: TTyPopupMenu;
  popup: TCustomForm;
  win: PGdkWindow;
  pt: TPoint;
  anchored: Boolean;
begin
  if not TyIsGtk3Wayland then Exit;
  host := TTyForm.CreateNew(nil);
  try
    host.SetBounds(20, 20, 420, 220);
    title := TTyTitleBar.Create(host);
    title.Parent := host;
    title.Align := alTop;
    menu := TTyPopupMenu.Create(host);
    menu.Items.Add(NewItem('Item', 0, False, True, nil, 0, ''));
    menu.PopupComponent := title;
    host.Show;
    Application.ProcessMessages;
    popup := GetParentForm(menu.RendererForTest.ViewForTest);
    win := gtk_widget_get_window(TGtk3Widget(popup.Handle).Widget);
    anchored := False;
    g_signal_connect_data(PGObject(win), 'moved-to-rect', TGCallback(@AnchorApplied),
      @anchored, nil, []);
    pt := title.ClientToScreen(Point(120, 12));
    menu.PopUp(pt.X, pt.Y);
    WaitForAnchor(win, anchored);
    AssertTrue('a title-bar context menu uses a parent-relative anchor', anchored);
    menu.Close;
  finally
    host.Free;
  end;
end;

procedure TMenuPopupTest.TestWaylandPanelPressDismissesMenuAndCascade;
var
  host: TTyForm;
  panel: TTyPanel;
  bar: TTyMenuBar;
  pop: TTyMenuPopupAccess;
  menu: TMainMenu;
  anchor: TRect;

  procedure OpenMenu;
  begin
    pop.SetWaylandAnchor(host, anchor, pamBelow);
    pop.Popup(anchor);
    Application.ProcessMessages;
    AssertTrue('the menu opened', pop.IsOpen);
  end;

  { Dispatch through GTK, including the grab and the LCL event handler. A bare
    panel has no focus change to help the popup decide where the press went. }
  procedure Press(target: TWinControl);
  var
    win: PGdkWindow;
    ev: PGdkEvent;
  begin
    win := gtk_widget_get_window(TGtk3Widget(target.Handle).GetContainerWidget);
    ev := gdk_event_new(GDK_BUTTON_PRESS);
    try
      ev^.button.window := PGdkWindow(g_object_ref(PGObject(win)));
      ev^.button.button := 1;
      gdk_event_set_device(ev, gdk_seat_get_pointer(gdk_display_get_default_seat(gdk_window_get_display(win))));
      gtk_main_do_event(ev);
    finally
      gdk_event_free(ev);
    end;
    Application.ProcessMessages;
  end;

begin
  if not TyIsGtk3Wayland then Exit;
  host := TTyForm.CreateNew(nil);
  try
    bar := TTyMenuBar.Create(host);
    bar.Parent := host;
    bar.Align := alTop;
    panel := TTyPanel.Create(host);
    panel.Parent := host;
    panel.Align := alClient;
    menu := TMainMenu.Create(host);
    menu.Items.Add(NewSubMenu('File', 0, '', [NewItem('Open', 0, False, True, nil, 0, '')]));
    bar.Menu := menu;
    host.Show;
    Application.ProcessMessages;
    anchor := Rect(0, 0, 60, bar.Height);
    pop := TTyMenuPopupAccess.Create(bar);
    pop.SetRoot(menu.Items);
    FCloseCount := 0;
    pop.OnClose := @MenuClosed;
    OpenMenu;
    TTyMenuViewAccess(pop.ViewForTest).SimulateHoverOnto(0);
    Press(panel);
    AssertFalse('one press on the panel dismisses the menu', pop.IsOpen);
    TTyMenuViewAccess(pop.ViewForTest).TickHover;
    AssertEquals('a pending hover cannot reopen a child', -1, pop.ChildRowCountForTest);
    AssertEquals('one close notification', 1, FCloseCount);
    OpenMenu;
    OpenMenu;   // the bar reuses the popup across a hover switch
    Press(bar);
    AssertTrue('switching on the bar keeps the reused popup', pop.IsOpen);
    pop.ActivateRowForTest(0);
    Application.ProcessMessages;
    AssertEquals('submenu opened', 1, pop.ChildRowCountForTest);
    Press(pop.ViewForTest);
    AssertTrue('the parent menu belongs to the cascade', pop.IsOpen);
    AssertEquals('the press stayed inside the cascade', 1, pop.ChildRowCountForTest);
    Press(panel);
    AssertFalse('a press outside the cascade dismisses its root', pop.IsOpen);
    AssertEquals('the child is gone too', -1, pop.ChildRowCountForTest);
    AssertEquals('one notification per dismissal', 2, FCloseCount);
  finally
    host.Free;
  end;
end;
{$ENDIF}

procedure TMenuPopupTest.LeafClick(Sender: TObject);
begin
  FFired := True;
end;

{ What a modal window shown from OnClick does to the menu: the root popup, deactivated,
  dismisses the whole cascade (DeferredDismiss -> CloseAll) while the click is still running. }
procedure TMenuPopupTest.DismissClick(Sender: TObject);
begin
  FFired := True;
  FRoot.CloseAll;
end;

procedure TMenuPopupTest.DropThenDismissClick(Sender: TObject);
var
  v: TTyMenuView;
begin
  FFired := True;
  { What a hover onto a row without a submenu makes the view ask of its popup. }
  v := FMid.ViewForTest;
  v.OnCloseChild(v);
  FRoot.CloseAll;
end;

{ A handler that runs the message loop: the user chooses row 1 of the level above, whose own
  handler dismisses the menu, and what that queued is run before this click returns. }
procedure TMenuPopupTest.ClickAboveClick(Sender: TObject);
begin
  FMid.ActivateRowForTest(1);
  Application.ProcessMessages;
end;

procedure TMenuPopupTest.RootClosed(Sender: TObject);
begin
  Inc(FCloses);
end;

function TMenuPopupTest.PopupsUnder(APopup: TTyMenuPopup): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to APopup.ComponentCount - 1 do
    if APopup.Components[i] is TTyMenuPopup then Inc(Result);
end;

procedure TMenuPopupTest.TestASubmenuItemThatDismissesTheMenuKeepsItsPopupUntilTheClickReturns;
var
  pop: TTyMenuPopupAccess;
  mm: TMainMenu;
  top, sub: TMenuItem;
begin
  FFired := False;
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    sub := TMenuItem.Create(mm); sub.Caption := 'More';
    sub.Add(NewItem('About', 0, False, True, @DismissClick, 0, ''));
    top.Add(sub);
    pop := TTyMenuPopupAccess.Create(nil);
    try
      FRoot := pop;
      FCloses := 0;
      pop.OnClose := @RootClosed;
      pop.SetRoot(top);
      pop.ActivateRowForTest(0);
      AssertNotNull('setup: the submenu is open', pop.ChildForTest);
      BeginPoison;
      try
        pop.ChildForTest.ActivateRowForTest(0);
        AssertTrue('the item ran', FFired);
        AssertNull('the root let go of the submenu', pop.ChildForTest);
        AssertEquals('the submenu''s popup is kept while its click is on the stack', 1,
          PopupsUnder(pop));
        Application.ProcessMessages;
        AssertEquals('and freed once the click has returned to the message loop', 0,
          PopupsUnder(pop));
        AssertEquals('the root closed once: nothing closes it again afterwards', 1, FCloses);
      finally
        EndPoison;
      end;
    finally
      pop.Free;
    end;
  finally
    mm.Free;
  end;
end;

procedure TMenuPopupTest.TestTheViewThatWasClickedIsStillThereWhenTheClickReturns;
var
  pop: TTyMenuPopupAccess;
  mm: TMainMenu;
  top, sub: TMenuItem;
  view: TTyMenuViewAccess;
begin
  FFired := False;
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    sub := TMenuItem.Create(mm); sub.Caption := 'More';
    sub.Add(NewItem('About', 0, False, True, @DismissClick, 0, ''));
    top.Add(sub);
    pop := TTyMenuPopupAccess.Create(nil);
    try
      FRoot := pop;
      pop.SetRoot(top);
      pop.ActivateRowForTest(0);
      view := TTyMenuViewAccess(pop.ChildForTest.ViewForTest);
      AssertNotNull('setup: the submenu''s view', view);
      BeginPoison;
      try
        { As the view does on a click or Enter; LCL goes on in the control after it. }
        view.SetHighlight(0);
        view.Click;
        AssertTrue('the item ran', FFired);
        AssertEquals('the view that was clicked is still a view', 1, view.RowCount);
        Application.ProcessMessages;
      finally
        EndPoison;
      end;
    finally
      pop.Free;
    end;
  finally
    mm.Free;
  end;
end;

procedure TMenuPopupTest.TestASubmenuParentWhoseOnClickDismissesTheMenuOpensNothing;
var
  pop: TTyMenuPopupAccess;
  mm: TMainMenu;
  top, sub, deeper: TMenuItem;
  child: TTyMenuPopup;
begin
  FFired := False;
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    sub := TMenuItem.Create(mm); sub.Caption := 'More';
    deeper := TMenuItem.Create(mm); deeper.Caption := 'Deeper';
    deeper.OnClick := @DismissClick;
    deeper.Add(NewItem('Leaf', 0, False, True, nil, 0, ''));
    sub.Add(deeper);
    top.Add(sub);
    pop := TTyMenuPopupAccess.Create(nil);
    try
      FRoot := pop;
      pop.SetRoot(top);
      pop.ActivateRowForTest(0);
      child := pop.ChildForTest;
      AssertNotNull('setup: the submenu is open', child);
      BeginPoison;
      try
        { A row with a submenu: its item's OnClick runs before the submenu opens. }
        child.ActivateRowForTest(0);
        AssertTrue('the item ran', FFired);
        AssertNull('the root let go of the submenu', pop.ChildForTest);
        AssertNull('and the dismissed submenu opened nothing',
          TTyMenuPopupAccess(child).ChildForTest);
        Application.ProcessMessages;
        AssertEquals('it is freed once the click has returned', 0, PopupsUnder(pop));
      finally
        EndPoison;
      end;
    finally
      pop.Free;
    end;
  finally
    mm.Free;
  end;
end;

procedure TMenuPopupTest.TestTheLevelsAboveAClickAreKeptWithIt;
var
  pop: TTyMenuPopupAccess;
  mm: TMainMenu;
  top, sub, deeper: TMenuItem;
  mid, leafLevel: TTyMenuPopup;
begin
  FFired := False;
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    sub := TMenuItem.Create(mm); sub.Caption := 'More';
    deeper := TMenuItem.Create(mm); deeper.Caption := 'Deeper';
    deeper.Add(NewItem('About', 0, False, True, @DismissClick, 0, ''));
    sub.Add(deeper);
    top.Add(sub);
    pop := TTyMenuPopupAccess.Create(nil);
    try
      FRoot := pop;
      pop.SetRoot(top);
      pop.ActivateRowForTest(0);
      mid := pop.ChildForTest;
      mid.ActivateRowForTest(0);
      leafLevel := TTyMenuPopupAccess(mid).ChildForTest;
      AssertNotNull('setup: three levels open', leafLevel);
      BeginPoison;
      try
        leafLevel.ActivateRowForTest(0);
        AssertTrue('the item ran', FFired);
        AssertNull('the root let go of the cascade', pop.ChildForTest);
        AssertEquals('the middle level is kept: it owns the one that is clicking', 1,
          PopupsUnder(pop));
        AssertEquals('with that one under it', 1, PopupsUnder(mid));
        Application.ProcessMessages;
        AssertEquals('both go once the click has returned', 0, PopupsUnder(pop));
      finally
        EndPoison;
      end;
    finally
      pop.Free;
    end;
  finally
    mm.Free;
  end;
end;

procedure TMenuPopupTest.TestAPopupLetGoOfTwiceOverIsStillKept;
var
  pop: TTyMenuPopupAccess;
  mm: TMainMenu;
  top, sub, deeper: TMenuItem;
  leafLevel: TTyMenuPopup;
begin
  FFired := False;
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    sub := TMenuItem.Create(mm); sub.Caption := 'More';
    deeper := TMenuItem.Create(mm); deeper.Caption := 'Deeper';
    deeper.Add(NewItem('About', 0, False, True, @DropThenDismissClick, 0, ''));
    sub.Add(deeper);
    top.Add(sub);
    pop := TTyMenuPopupAccess.Create(nil);
    try
      FRoot := pop;
      pop.SetRoot(top);
      pop.ActivateRowForTest(0);
      FMid := pop.ChildForTest;
      FMid.ActivateRowForTest(0);
      leafLevel := TTyMenuPopupAccess(FMid).ChildForTest;
      AssertNotNull('setup: three levels open', leafLevel);
      BeginPoison;
      try
        leafLevel.ActivateRowForTest(0);
        AssertTrue('the item ran', FFired);
        AssertEquals('the middle level is kept though the clicking one is not its child now',
          1, PopupsUnder(pop));
        Application.ProcessMessages;
        AssertEquals('both go once the click has returned', 0, PopupsUnder(pop));
      finally
        EndPoison;
      end;
    finally
      pop.Free;
    end;
  finally
    mm.Free;
  end;
end;

procedure TMenuPopupTest.TestAClickInsideAClickFreesNothingUnderTheOuterOne;
var
  pop: TTyMenuPopupAccess;
  mm: TMainMenu;
  top, sub, deeper: TMenuItem;
  leafLevel: TTyMenuPopup;
begin
  FFired := False;
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    sub := TMenuItem.Create(mm); sub.Caption := 'More';
    deeper := TMenuItem.Create(mm); deeper.Caption := 'Deeper';
    deeper.Add(NewItem('Slow', 0, False, True, @ClickAboveClick, 0, ''));
    sub.Add(deeper);
    sub.Add(NewItem('About', 0, False, True, @DismissClick, 0, ''));
    top.Add(sub);
    pop := TTyMenuPopupAccess.Create(nil);
    try
      FRoot := pop;
      pop.SetRoot(top);
      pop.ActivateRowForTest(0);
      FMid := pop.ChildForTest;
      FMid.ActivateRowForTest(0);
      leafLevel := TTyMenuPopupAccess(FMid).ChildForTest;
      AssertNotNull('setup: three levels open', leafLevel);
      BeginPoison;
      try
        leafLevel.ActivateRowForTest(0);
        AssertTrue('the item of the level above ran inside the first click', FFired);
        AssertEquals('the level above is kept until the outer click has returned', 1,
          PopupsUnder(pop));
        Application.ProcessMessages;
        AssertEquals('then both go', 0, PopupsUnder(pop));
      finally
        EndPoison;
      end;
    finally
      pop.Free;
    end;
  finally
    mm.Free;
  end;
end;

procedure TMenuPopupTest.TestACascadeLetGoOfIsHidden;
var
  pop: TTyMenuPopupAccess;
  mm: TMainMenu;
  top, sub, deeper: TMenuItem;
  child: TTyMenuPopup;
begin
  FFired := False;
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    sub := TMenuItem.Create(mm); sub.Caption := 'More';
    deeper := TMenuItem.Create(mm); deeper.Caption := 'Deeper';
    deeper.OnClick := @DismissClick;
    deeper.Add(NewItem('Leaf', 0, False, True, nil, 0, ''));
    sub.Add(deeper);
    top.Add(sub);
    pop := TTyMenuPopupAccess.Create(nil);
    try
      FRoot := pop;
      pop.SetRoot(top);
      pop.Popup(Rect(200, 200, 300, 220));
      pop.ActivateRowForTest(0);
      child := pop.ChildForTest;
      if (child = nil) or not child.IsOpen then
      begin
        pop.CloseAll;
        Ignore('no popup window can be shown here');
      end;
      { A row with a submenu: its level is still showing when its OnClick runs. }
      child.ActivateRowForTest(0);
      AssertTrue('the item ran', FFired);
      AssertFalse('the submenu that was let go of is hidden', child.IsOpen);
      Application.ProcessMessages;
    finally
      pop.Free;
    end;
  finally
    mm.Free;
  end;
end;

procedure TMenuPopupTest.TestActivateLeafFiresItemOnClick;
var pop: TTyMenuPopup; mm: TMainMenu; top, leaf: TMenuItem;
begin
  FFired := False;
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    leaf := TMenuItem.Create(mm); leaf.Caption := 'Go';
    leaf.OnClick := @LeafClick;     // sets FFired := True
    top.Add(leaf);
    pop := TTyMenuPopup.Create(nil);
    try
      pop.SetRoot(top);
      pop.ActivateRowForTest(0);    // test seam: activate row 0 as if clicked
      AssertTrue('leaf OnClick fired', FFired);
    finally pop.Free; end;
  finally mm.Free; end;
end;

procedure TMenuPopupTest.TestOpenSubmenuParentDoesNotRaiseAndPopulatesChild;
var
  pop: TTyMenuPopupAccess; mm: TMainMenu; top, sub: TMenuItem;
begin
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    // row 0 is a submenu parent with two visible children.
    sub := TMenuItem.Create(mm); sub.Caption := 'Recent';
    sub.Add(NewItem('a.txt', 0, False, True, nil, 0, ''));
    sub.Add(NewItem('b.txt', 0, False, True, nil, 0, ''));
    top.Add(sub);

    pop := TTyMenuPopupAccess.Create(nil);
    try
      pop.SetRoot(top);
      // Before opening there is no child cascade.
      AssertEquals('no child before opening', -1, pop.ChildRowCountForTest);
      // Activating the submenu-parent row must NOT raise (the old FView nil-deref bug)
      // and must create + POPULATE the child with the submenu's two rows.
      pop.ActivateRowForTest(0);
      AssertEquals('child created and populated with 2 rows', 2, pop.ChildRowCountForTest);
    finally pop.Free; end;
  finally mm.Free; end;
end;

procedure TMenuPopupTest.TestComputeBoundsFlipsNearScreenEdges;
var
  pop: TTyMenuPopupAccess; mm: TMainMenu; top: TMenuItem;
  anchor: TRect; r: TRect; w, h, sw, sh: Integer;
begin
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    top.Add(NewItem('One', 0, False, True, nil, 0, ''));
    top.Add(NewItem('Two', 0, False, True, nil, 0, ''));
    pop := TTyMenuPopupAccess.Create(nil);
    try
      pop.SetRoot(top);
      w := 120; h := 80;
      sw := Screen.Width; sh := Screen.Height;

      // Anchor near top-left: popup hangs below the anchor, left edge aligned.
      anchor := Rect(40, 40, 160, 64);
      r := pop.ComputeBounds(anchor, w, h, 96, False);
      AssertEquals('drops below anchor bottom', anchor.Bottom, r.Top);
      AssertEquals('aligns to anchor left', anchor.Left, r.Left);
      AssertEquals('width preserved', w, r.Right - r.Left);
      AssertEquals('height preserved', h, r.Bottom - r.Top);

      // Anchor near the BOTTOM edge: not enough room below, flips ABOVE the anchor.
      anchor := Rect(40, sh - 10, 160, sh - 2);
      r := pop.ComputeBounds(anchor, w, h, 96, False);
      AssertTrue('flips above when no room below', r.Bottom <= anchor.Top + 1);

      // Anchor near the RIGHT edge: popup would overflow, flips LEFT of the anchor.
      anchor := Rect(sw - 6, 40, sw - 2, 64);
      r := pop.ComputeBounds(anchor, w, h, 96, True);   // AToRight submenu placement
      AssertTrue('flips left when no room right', r.Right <= anchor.Left + 1);
    finally pop.Free; end;
  finally mm.Free; end;
end;

{ TMenuBarTest }

procedure TMenuBarTest.TestTopCellsAndHitTest;
var bar: TTyMenuBarAccess; mm: TMainMenu;
begin
  mm := TMainMenu.Create(nil);
  try
    // NOTE: this LCL's NewSubMenu signature is
    //   NewSubMenu(const ACaption; hCtx; const AName; const Items: array of TMenuItem; ...)
    // so the children pass as an open array and the 3rd arg is the component Name
    // (not a single child item as the plan sketch assumed).
    mm.Items.Add(NewSubMenu('File', 0, '', [NewItem('New', 0, False, True, nil, 0, '')]));
    mm.Items.Add(NewSubMenu('Edit', 0, '', [NewItem('Cut', 0, False, True, nil, 0, '')]));
    bar := TTyMenuBarAccess.Create(nil);
    try
      bar.Menu := mm;
      AssertEquals('2 top cells', 2, bar.TopCount);
      AssertEquals('cell0 caption', 'File', bar.TopCaption(0));
      AssertEquals('hit inside cell1 -> 1', 1, bar.TopAtX(bar.TopLeft(1, 96) + 1, 96));
    finally bar.Free; end;
  finally mm.Free; end;
end;

procedure TMenuBarTest.TestAutoSizeWidthFitsContentExceptAlignTopBottom;
var
  bar: TTyMenuBarAccess; mm: TMainMenu; ppi, fit: Integer;
begin
  mm := TMainMenu.Create(nil);
  try
    // A 3-top-item menu so the fit-width is the sum of three cells + the bar padding.
    mm.Items.Add(NewSubMenu('File', 0, '', [NewItem('New', 0, False, True, nil, 0, '')]));
    mm.Items.Add(NewSubMenu('Edit', 0, '', [NewItem('Cut', 0, False, True, nil, 0, '')]));
    mm.Items.Add(NewSubMenu('View', 0, '', [NewItem('Zoom', 0, False, True, nil, 0, '')]));

    // Flag ON + Align=alNone: Width shrinks to exactly the content fit, which equals
    // TopLeft(last) + TopCellWidth(last) + the bar's right padding (== FitWidth).
    bar := TTyMenuBarAccess.Create(nil);
    try
      ppi := bar.Font.PixelsPerInch;
      if ppi <= 0 then ppi := 96;
      bar.Align := alNone;
      bar.AutoSizeWidth := True;
      bar.Menu := mm;
      AssertEquals('3 top cells', 3, bar.TopCount);
      // Content fit == last cell's right edge (TopLeft(last)+TopCellWidth(last)) plus
      // the bar's own right padding, so it must be at least that right edge.
      fit := bar.TopLeft(2, ppi) + bar.TopCellWidth(2, ppi);   // last cell right edge
      AssertTrue('content width is positive', fit > 0);
      AssertTrue('FitWidth covers the last cell right edge', bar.FitWidth(ppi) >= fit);
      AssertEquals('alNone Width fits the content', bar.FitWidth(ppi), bar.Width);
    finally bar.Free; end;

    // Flag ON but Align=alLeft (still not alTop/alBottom): also fits the content.
    bar := TTyMenuBarAccess.Create(nil);
    try
      ppi := bar.Font.PixelsPerInch;
      if ppi <= 0 then ppi := 96;
      bar.Align := alLeft;
      bar.AutoSizeWidth := True;
      bar.Menu := mm;
      AssertEquals('alLeft Width fits the content', bar.FitWidth(ppi), bar.Width);
    finally bar.Free; end;

    // Flag ON but Align=alTop: width is NOT force-fit (the LCL stretches it instead).
    bar := TTyMenuBarAccess.Create(nil);
    try
      bar.Align := alTop;
      bar.Width := 500;          // a deliberately non-fit width
      bar.AutoSizeWidth := True;
      bar.Menu := mm;
      AssertEquals('alTop width is left at its set value (not fit)', 500, bar.Width);
    finally bar.Free; end;
  finally mm.Free; end;
end;

{ TPopupMenuTest }

procedure TPopupMenuTest.LeafClick(Sender: TObject);
begin
  FFired := True;
end;

procedure TPopupMenuTest.TestPopupRoutesToThemedRendererAndFires;
var pm: TTyPopupMenu; it: TMenuItem;
begin
  FFired := False;
  pm := TTyPopupMenu.Create(nil);
  try
    it := TMenuItem.Create(pm); it.Caption := 'Paste';
    it.OnClick := @LeafClick;     // sets FFired := True
    pm.Items.Add(it);
    pm.ActivateRowForTest(0);     // test seam mirrors choosing the row in the themed popup
    AssertTrue('paste fired', FFired);
  finally pm.Free; end;
end;


type
  { #175: a submenu opening clicks its item, a tall menu scrolls, the bar follows its menu,
    Close from code, AutoLineReduction, the drop-down button's keys. }
  TMenu175Test = class(TTestCase)
  private
    FClicks, FCloses: Integer;
    procedure FillOnClick(Sender: TObject);
    procedure DisableOnUpdate(Sender: TObject);
    procedure Closed(Sender: TObject);
  published
    procedure TestOpeningASubmenuClicksItsItem;
    procedure TestTheBarFollowsItsMenu;
    procedure TestTheBarFollowsItsMenuWhenIdle;
    procedure TestABarDropDownClicksItsItem;
    procedure TestATallMenuFitsTheScreenAndScrolls;
    procedure TestAutoLineReductionDropsSpareLines;
    procedure TestTheDropDownButtonOpensFromTheKeyboard;
    procedure TestCloseFromCodeTakesThePopupDown;
  end;

  TMenuBar175 = class(TTyMenuBar);
  TMenuView175 = class(TTyMenuView);
  TDropDown175 = class(TTyDropDownButton);

var
  Menu175WidgetSet: Boolean = False;

procedure TMenu175Test.FillOnClick(Sender: TObject);
var mi: TMenuItem; i: Integer;
begin
  Inc(FClicks);
  mi := TMenuItem(Sender);
  mi.Clear;
  for i := 1 to 3 do
    mi.Add(NewItem('Item ' + IntToStr(i), 0, False, True, nil, 0, ''));
end;

procedure TMenu175Test.DisableOnUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := False;
end;

procedure TMenu175Test.Closed(Sender: TObject);
begin
  Inc(FCloses);
end;

procedure TMenu175Test.TestOpeningASubmenuClicksItsItem;
var pop: TTyMenuPopupAccess; mm: TMainMenu; top, sub, acted: TMenuItem; act: TAction;
begin
  FClicks := 0;
  mm := TMainMenu.Create(nil);
  try
    top := TMenuItem.Create(mm); mm.Items.Add(top);
    sub := TMenuItem.Create(mm); sub.Caption := 'Recent';
    sub.Add(NewItem('(empty)', 0, False, True, nil, 0, ''));
    sub.OnClick := @FillOnClick;
    top.Add(sub);
    acted := TMenuItem.Create(mm); acted.Caption := 'Acted';
    act := TAction.Create(mm);
    act.ActionList := TActionList.Create(mm);
    act.Caption := 'Acted';
    act.OnUpdate := @DisableOnUpdate;
    acted.Action := act;
    top.Add(acted);
    pop := TTyMenuPopupAccess.Create(nil);
    try
      pop.SetRoot(mm.Items);
      pop.ActivateRowForTest(0);
      AssertEquals('only the item opened is clicked, not the ones it shows', 0, FClicks);
      AssertTrue('and refreshes the actions of what it shows', not acted.Enabled);
    finally pop.Free; end;
    pop := TTyMenuPopupAccess.Create(nil);
    try
      pop.SetRoot(top);
      pop.ActivateRowForTest(0);
      AssertEquals('opening a submenu clicks its item', 1, FClicks);
      AssertEquals('so what it fills in shows', 3, pop.ChildRowCountForTest);
    finally pop.Free; end;
  finally mm.Free; end;
end;

procedure TMenu175Test.TestTheBarFollowsItsMenu;
var bar: TMenuBar175; mm: TMainMenu; w0: Integer;
begin
  mm := TMainMenu.Create(nil);
  bar := TMenuBar175.Create(nil);
  try
    mm.Items.Add(NewItem('&File', 0, False, True, nil, 0, ''));
    mm.Items.Add(NewItem('&Edit', 0, False, True, nil, 0, ''));
    mm.Items.Add(NewItem('&View', 0, False, True, nil, 0, ''));
    bar.Align := alNone;
    bar.Menu := mm;
    bar.AutoSizeWidth := True;
    w0 := bar.Width;
    bar.CheckMenuChanged;
    AssertEquals('nothing changed: nothing done', w0, bar.Width);
    mm.Items[1].Visible := False;
    bar.CheckMenuChanged;
    AssertTrue(Format('a top item hidden at run time leaves the bar (%d < %d)', [bar.Width, w0]),
      bar.Width < w0);
  finally
    bar.Free;
    mm.Free;
  end;
end;

procedure TMenu175Test.TestTheBarFollowsItsMenuWhenIdle;
var bar: TMenuBar175; mm: TMainMenu; w0: Integer;
begin
  mm := TMainMenu.Create(nil);
  bar := TMenuBar175.Create(nil);
  try
    mm.Items.Add(NewItem('&File', 0, False, True, nil, 0, ''));
    mm.Items.Add(NewItem('&Edit', 0, False, True, nil, 0, ''));
    bar.Align := alNone;
    bar.Menu := mm;
    bar.AutoSizeWidth := True;
    w0 := bar.Width;
    mm.Items[1].Visible := False;
    Forms.Application.Idle(False);
    AssertTrue('the application going idle is when the bar catches up', bar.Width < w0);
  finally
    bar.Free;
    mm.Free;
  end;
end;

procedure TMenu175Test.TestABarDropDownClicksItsItem;
var bar: TMenuBar175; mm: TMainMenu; top: TMenuItem;
begin
  FClicks := 0;
  mm := TMainMenu.Create(nil);
  bar := TMenuBar175.Create(nil);
  try
    top := NewItem('&Recent', 0, False, True, nil, 0, '');
    top.Add(NewItem('(empty)', 0, False, True, nil, 0, ''));
    top.OnClick := @FillOnClick;
    mm.Items.Add(top);
    bar.Menu := mm;
    bar.OpenTopForTest(0);
    AssertEquals('a drop-down opening clicks its top item', 1, FClicks);
    AssertEquals('which filled it', 3, top.Count);
  finally
    bar.Free;
    mm.Free;
  end;
end;

procedure TMenu175Test.TestATallMenuFitsTheScreenAndScrolls;
var pop: TTyMenuPopupAccess; v: TMenuView175; root: TMenuItem; i, wa: Integer; r: TRect;
begin
  pop := TTyMenuPopupAccess.Create(nil);
  try
    r := pop.ComputeBounds(Rect(10, 10, 10, 10), 200, 100000, 96, False);
    wa := TyPopupWorkArea(Rect(10, 10, 10, 10)).Bottom - TyPopupWorkArea(Rect(10, 10, 10, 10)).Top;
    AssertTrue(Format('no taller than the work area (%d <= %d)', [r.Bottom - r.Top, wa]),
      r.Bottom - r.Top <= wa);
    AssertTrue('and on it', r.Bottom <= TyPopupWorkArea(Rect(10, 10, 10, 10)).Bottom);
  finally pop.Free; end;
  root := TMenuItem.Create(nil);
  v := TMenuView175.Create(nil);
  try
    for i := 1 to 60 do
      root.Add(NewItem('Row ' + IntToStr(i), 0, False, True, nil, 0, ''));
    v.SetBounds(0, 0, 200, 150);
    v.SetRows(TyBuildMenuRows(root));
    AssertTrue('setup: taller than its window', v.MaxScrollY > 0);
    v.SetHighlight(59);
    AssertTrue('the highlight moved to the last row brings it into view',
      v.RowTop(59, 96) + v.RowHeight(59, 96) <= v.ClientHeight);
    AssertTrue('by scrolling', v.ScrollY > 0);
    v.SetHighlight(0);
    AssertEquals('back to the first, back to the top', 0, v.ScrollY);
    AssertTrue('the wheel scrolls it', v.DoMouseWheel([], -120, Point(5, 5)));
    AssertTrue('down', v.ScrollY > 0);
  finally
    v.Free;
    root.Free;
  end;
end;

procedure TMenu175Test.TestAutoLineReductionDropsSpareLines;
var root: TMenuItem; rows: TTyMenuRowArray;
begin
  root := TMenuItem.Create(nil);
  try
    root.Add(NewLine);
    root.Add(NewItem('A', 0, False, True, nil, 0, ''));
    root.Add(NewLine);
    root.Add(NewLine);
    root.Add(NewItem('B', 0, False, True, nil, 0, ''));
    root.Add(NewLine);
    rows := TyBuildMenuRows(root);
    AssertEquals('a line at either end or after a line is dropped', 3, Length(rows));
    AssertEquals('A', 'A', rows[0].Caption);
    AssertTrue('one line between', rows[1].Kind = mrkSeparator);
    AssertEquals('B', 'B', rows[2].Caption);
    {$IF LCL_FULLVERSION >= 4000000}   // AutoLineReduction came with Lazarus 4.0
    root.AutoLineReduction := maManual;
    rows := TyBuildMenuRows(root);
    AssertEquals('manual: every line is shown', 6, Length(rows));
    {$ENDIF}
  finally
    root.Free;
  end;
end;

procedure TMenu175Test.TestTheDropDownButtonOpensFromTheKeyboard;
var b: TDropDown175; pm: TTyPopupMenu; k: Word;
begin
  b := TDropDown175.Create(nil);
  pm := TTyPopupMenu.Create(nil);
  try
    pm.Items.Add(NewItem('One', 0, False, True, nil, 0, ''));
    b.DropDownMenu := pm;
    k := VK_DOWN;
    b.KeyDown(k, []);
    AssertFalse('Down alone does not', b.RequestedPopup);
    k := VK_F4;
    b.KeyDown(k, []);
    AssertTrue('F4 drops the menu', b.RequestedPopup);
    AssertEquals('and takes the key', 0, k);
  finally
    b.Free;
    pm.Free;
  end;
  b := TDropDown175.Create(nil);
  pm := TTyPopupMenu.Create(nil);
  try
    pm.Items.Add(NewItem('One', 0, False, True, nil, 0, ''));
    b.DropDownMenu := pm;
    k := VK_DOWN;
    b.KeyDown(k, [ssAlt]);
    AssertTrue('Alt+Down too', b.RequestedPopup);
  finally
    b.Free;
    pm.Free;
  end;
end;

procedure TMenu175Test.TestCloseFromCodeTakesThePopupDown;
var f: TForm; pm: TTyPopupMenu;
begin
  if not Menu175WidgetSet then
  begin
    Forms.Application.Initialize;
    Menu175WidgetSet := True;
  end;
  FCloses := 0;
  f := TForm.CreateNew(nil);
  pm := TTyPopupMenu.Create(f);
  try
    f.SetBounds(-4000, -4000, 300, 200);
    f.Visible := True;
    pm.Items.Add(NewItem('One', 0, False, True, nil, 0, ''));
    pm.OnClose := @Closed;
    pm.PopUp(-3900, -3900);
    AssertTrue('setup: the themed pop-up is up', pm.RendererForTest.IsOpen);
    pm.Close;
    AssertFalse('Close from code takes it down', pm.RendererForTest.IsOpen);
    AssertEquals('with one OnClose', 1, FCloses);
  finally
    f.Free;
  end;
end;

{ ===== #577: TMenuBarOnTitleBarTest ============================================ }

type
  { Reaches the bar's protected paint, mouse and geometry. }
  TBar577 = class(TTyMenuBar);
  TView577 = class(TTyMenuView);

const
  { Every ink is distinct, so the one painted names the rule it came from. The bar and the
    items are transparent at rest: the backdrop is the parent's. }
  c577Css =
    'TyTitleBar { background: #202020; color: #FFFFFF; } ' +
    'TyMenuBar { background: transparent; padding: 0px; } ' +
    'TyMenuView { background: #F0F0F0; border-width: 0px; } ' +
    'TyMenuItem { background: transparent; color: #102030; padding: 2px 6px; font-size: 14px; font-weight: 700; } ' +
    'TyMenuItem:hover { background: #C8C8C8; color: #203040; } ' +
    'TyMenuItem:active { background: #A0A0A0; color: #304050; } ' +
    'TyMenuItem.on-titlebar { color: #E0F0A0; } ' +
    'TyMenuItem.on-titlebar:hover { background: #405060; color: #F0E0B0; } ' +
    'TyMenuItem.on-titlebar:active { background: #506070; color: #F0D0C0; } ' +
    'TyMenuItem.compact { color: #A01010; }';
  c577Sentinel = TColor($FF00FF);   // magenta: no rule above paints it

function NewMenu577: TMainMenu;
begin
  Result := TMainMenu.Create(nil);
  Result.Items.Add(NewSubMenu('MMMM', 0, '', [NewItem('WWWW', 0, False, True, nil, 0, '')]));
  Result.Items.Add(NewSubMenu('Edit', 0, '', [NewItem('Cut', 0, False, True, nil, 0, '')]));
end;

{ How many pixels of ABmp's columns AX0..AX1-1 are within a small distance of AInk. }
function InkPixels(ABmp: TBitmap; AX0, AX1: Integer; AInk: TColor): Integer;
var
  x, y, r, g, b: Integer;
  c: TColor;
begin
  Result := 0;
  for y := 0 to ABmp.Height - 1 do
    for x := AX0 to AX1 - 1 do
    begin
      c := ColorToRGB(ABmp.Canvas.Pixels[x, y]);
      r := Abs(Red(c) - Red(AInk));
      g := Abs(Green(c) - Green(AInk));
      b := Abs(Blue(c) - Blue(AInk));
      if r + g + b <= 24 then Inc(Result);
    end;
end;

function NewSentinel577(AW, AH: Integer): TBitmap;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf24bit;
  Result.SetSize(AW, AH);
  Result.Canvas.Brush.Color := c577Sentinel;
  Result.Canvas.FillRect(Rect(0, 0, AW, AH));
end;

{ Paint ABar into a fresh sentinel bitmap: how many pixels of its first top cell carry AInk. }
function CellPixels577(ABar: TBar577; AInk: TColor): Integer;
var
  bmp: TBitmap;
  x0, x1: Integer;
begin
  bmp := NewSentinel577(ABar.Width, ABar.Height);
  try
    ABar.RenderTo(bmp.Canvas, Rect(0, 0, ABar.Width, ABar.Height), 96);
    x0 := ABar.TopLeft(0, 96);
    x1 := x0 + ABar.TopCellWidth(0, 96);
    if x1 > bmp.Width then x1 := bmp.Width;
    Result := InkPixels(bmp, x0, x1, AInk);
  finally
    bmp.Free;
  end;
end;

{ How many pixels of the first top cell carry AInk, and how many AWrong. }
procedure PaintCell577(ABar: TBar577; AInk, AWrong: TColor; out AGot, AGotWrong: Integer);
begin
  AGot := CellPixels577(ABar, AInk);
  AGotWrong := CellPixels577(ABar, AWrong);
end;

procedure TMenuBarOnTitleBarTest.TestTopItemsPaintTheTitleBarInk;
var
  c: TTyStyleController;
  frm: TTyForm;
  tb: TTyTitleBar;
  bar: TBar577;
  mm: TMainMenu;
  got, wrong: Integer;
begin
  { Red when the bar resolves its top items with an empty class (the cell is painted in the
    plain TyMenuItem ink). Mutation: RenderTo back to ResolveStyle('TyMenuItem', '', ...). }
  c := TTyStyleController.Create(nil);
  mm := NewMenu577;
  frm := TTyForm.CreateNew(nil);
  try
    c.LoadThemeCss(c577Css);
    tb := TTyTitleBar.Create(frm);
    tb.Controller := c;
    tb.Parent := frm;
    tb.Align := alTop;
    bar := TBar577.Create(frm);
    bar.Controller := c;
    bar.Parent := tb;
    bar.Menu := mm;
    bar.SetBounds(0, 0, 200, 30);
    AssertTrue('setup: the bar is on a title bar', TyOnTitleBar(bar));

    PaintCell577(bar, $A0F0E0 {#E0F0A0}, $302010 {#102030}, got, wrong);
    AssertTrue(Format('at rest: the on-titlebar ink is painted (%d px)', [got]), got > 0);
    AssertEquals('at rest: no pixel of the plain ink', 0, wrong);

    bar.MouseMove([], bar.TopLeft(0, 96) + 2, 5);
    PaintCell577(bar, $B0E0F0 {#F0E0B0}, $403020 {#203040}, got, wrong);
    AssertTrue(Format('hovered: the on-titlebar:hover ink is painted (%d px)', [got]), got > 0);
    AssertEquals('hovered: no pixel of the plain :hover ink', 0, wrong);
    AssertTrue('hovered: the on-titlebar:hover background is painted',
      CellPixels577(bar, $605040 {#405060}) > 0);

    bar.OpenTopForTest(0);
    AssertEquals('setup: the first menu is open', 0, bar.OpenIndexForTest);
    PaintCell577(bar, $C0D0F0 {#F0D0C0}, $504030 {#304050}, got, wrong);
    AssertTrue(Format('open: the on-titlebar:active ink is painted (%d px)', [got]), got > 0);
    AssertEquals('open: no pixel of the plain :active ink', 0, wrong);
  finally
    frm.Free;
    mm.Free;
    c.Free;
  end;
end;

procedure TMenuBarOnTitleBarTest.TestInAPanelWithAFaceTheItemsKeepThePlainInk;
var
  c: TTyStyleController;
  frm: TTyForm;
  tb: TTyTitleBar;
  pnl: TTyPanel;
  bar: TBar577;
  mm: TMainMenu;
  got, wrong: Integer;
begin
  c := TTyStyleController.Create(nil);
  mm := NewMenu577;
  frm := TTyForm.CreateNew(nil);
  try
    c.LoadThemeCss(c577Css + ' TyPanel { background: #F0F0F0; }');
    tb := TTyTitleBar.Create(frm);
    tb.Controller := c;
    tb.Parent := frm;
    tb.Align := alTop;
    pnl := TTyPanel.Create(frm);
    pnl.Controller := c;
    pnl.Parent := tb;
    pnl.SetBounds(0, 0, 250, 30);
    bar := TBar577.Create(frm);
    bar.Controller := c;
    bar.Parent := pnl;
    bar.Menu := mm;
    bar.SetBounds(0, 0, 200, 30);
    PaintCell577(bar, $302010 {#102030}, $A0F0E0 {#E0F0A0}, got, wrong);
    AssertTrue(Format('the plain ink is painted (%d px)', [got]), got > 0);
    AssertEquals('no pixel of the on-titlebar ink', 0, wrong);
    pnl.StyleOverride := 'background: none';
    PaintCell577(bar, $A0F0E0 {#E0F0A0}, $302010 {#102030}, got, wrong);
    AssertTrue(Format('a clear panel: the on-titlebar ink (%d px)', [got]), got > 0);
    { dark, and no title bar: the ink of the bar all the same, the plain one cannot be read }
    pnl.StyleOverride := 'background: #0C1420';
    c.LoadThemeCssAdditive('TyTitleBar { background: #A0B0C0; }');
    AssertFalse('setup: not on the bar', TyOnTitleBar(bar));
    PaintCell577(bar, $A0F0E0 {#E0F0A0}, $302010 {#102030}, got, wrong);
    AssertTrue(Format('a dark panel: the on-titlebar ink (%d px)', [got]), got > 0);
    AssertEquals('a dark panel: none of the plain one', 0, wrong);
  finally
    frm.Free;
    mm.Free;
    c.Free;
  end;
end;

procedure TMenuBarOnTitleBarTest.TestAPlainBarAndTheDropDownRowsKeepThePlainInk;
var
  c: TTyStyleController;
  frm: TTyForm;
  tb: TTyTitleBar;
  pnl: TPanel;
  bar, onBar: TBar577;
  mm: TMainMenu;
  view: TView577;
  bmp: TBitmap;
  got, wrong, h: Integer;
begin
  { Red when every menu bar, or the drop-down rows, take 'on-titlebar' (a class appended
    without asking where the bar is, or handed on to the popup). Mutation: TopItemStyle always
    appending 'on-titlebar'. }
  c := TTyStyleController.Create(nil);
  mm := NewMenu577;
  frm := TTyForm.CreateNew(nil);
  try
    c.LoadThemeCss(c577Css);
    pnl := TPanel.Create(frm);
    pnl.Parent := frm;
    pnl.SetBounds(0, 40, 250, 40);
    bar := TBar577.Create(frm);
    bar.Controller := c;
    bar.Parent := pnl;
    bar.Menu := mm;
    bar.SetBounds(0, 0, 200, 30);
    AssertFalse('setup: this bar is not on a title bar', TyOnTitleBar(bar));
    PaintCell577(bar, $302010 {#102030}, $A0F0E0 {#E0F0A0}, got, wrong);
    AssertTrue(Format('a plain bar: the plain ink is painted (%d px)', [got]), got > 0);
    AssertEquals('a plain bar: no pixel of the on-titlebar ink', 0, wrong);

    { The drop-down of a bar that IS on a title bar: its rows are a menu of their own. }
    tb := TTyTitleBar.Create(frm);
    tb.Controller := c;
    tb.Parent := frm;
    tb.Align := alTop;
    onBar := TBar577.Create(frm);
    onBar.Controller := c;
    onBar.Parent := tb;
    onBar.Menu := mm;
    onBar.SetBounds(0, 0, 200, 30);
    onBar.OpenTopForTest(0);
    AssertTrue('setup: the drop-down exists', onBar.PopupForTest <> nil);
    view := TView577(onBar.PopupForTest.ViewForTest);
    h := view.MeasureHeight(96);
    bmp := NewSentinel577(200, h);
    try
      view.RenderTo(bmp.Canvas, Rect(0, 0, 200, h), 96);
      { Whichever state the row is in (a drop-down may open with its first row picked out),
        its ink is one of the plain TyMenuItem inks and none of the on-titlebar ones. }
      got := InkPixels(bmp, 0, 200, $302010 {#102030}) + InkPixels(bmp, 0, 200, $403020 {#203040})
        + InkPixels(bmp, 0, 200, $504030 {#304050});
      wrong := InkPixels(bmp, 0, 200, $A0F0E0 {#E0F0A0}) + InkPixels(bmp, 0, 200, $B0E0F0 {#F0E0B0})
        + InkPixels(bmp, 0, 200, $C0D0F0 {#F0D0C0});
      AssertTrue(Format('a drop-down row: a plain ink is painted (%d px)', [got]), got > 0);
      AssertEquals('a drop-down row: no pixel of an on-titlebar ink', 0, wrong);
    finally
      bmp.Free;
    end;
  finally
    frm.Free;
    mm.Free;
    c.Free;
  end;
end;

procedure TMenuBarOnTitleBarTest.TestTheBarsStyleClassReachesItsItems;
var
  c: TTyStyleController;
  frm: TTyForm;
  bar: TBar577;
  mm: TMainMenu;
  got, wrong: Integer;
begin
  { The bar's own StyleClass is a class of its items too, as on a control. Red when the items
    resolve with an empty class. Mutation: TopItemStyle passing only 'on-titlebar'. }
  c := TTyStyleController.Create(nil);
  mm := NewMenu577;
  frm := TTyForm.CreateNew(nil);
  try
    c.LoadThemeCss(c577Css);
    bar := TBar577.Create(frm);
    bar.Controller := c;
    bar.Parent := frm;
    bar.Menu := mm;
    bar.StyleClass := 'compact';
    bar.SetBounds(0, 0, 200, 30);
    PaintCell577(bar, $1010A0 {#A01010}, $302010 {#102030}, got, wrong);
    AssertTrue(Format('the .compact ink is painted (%d px)', [got]), got > 0);
    AssertEquals('no pixel of the plain ink', 0, wrong);
  finally
    frm.Free;
    mm.Free;
    c.Free;
  end;
end;

{ WCAG contrast of AFg (alpha composited over ABg) on ABg; ABg is opaque. }
function Lin577(AByte: Byte): Double;
var
  v: Double;
begin
  v := AByte / 255;
  if v <= 0.03928 then Result := v / 12.92
  else Result := Exp(2.4 * Ln((v + 0.055) / 1.055));
end;

function Over577(AFg, ABg: TTyColor): TTyColor;
var
  a: Double;
begin
  a := TyAlphaOf(AFg) / 255;
  Result := TyRGBA(Round(TyRedOf(AFg) * a + TyRedOf(ABg) * (1 - a)),
    Round(TyGreenOf(AFg) * a + TyGreenOf(ABg) * (1 - a)),
    Round(TyBlueOf(AFg) * a + TyBlueOf(ABg) * (1 - a)), 255);
end;

function Contrast577(AFg, ABg: TTyColor): Double;
var
  f: TTyColor;
  l1, l2, t: Double;
begin
  f := Over577(AFg, ABg);
  l1 := 0.2126 * Lin577(TyRedOf(f)) + 0.7152 * Lin577(TyGreenOf(f)) + 0.0722 * Lin577(TyBlueOf(f));
  l2 := 0.2126 * Lin577(TyRedOf(ABg)) + 0.7152 * Lin577(TyGreenOf(ABg)) + 0.0722 * Lin577(TyBlueOf(ABg));
  if l1 < l2 then begin t := l1; l1 := l2; l2 := t; end;
  Result := (l1 + 0.05) / (l2 + 0.05);
end;

{ AStyle's fill over ABg (a gradient by its first stop; the title bar's stops are walked by the
  caller). }
function FillOver577(const AStyle: TTyStyleSet; ABg: TTyColor): TTyColor;
begin
  Result := ABg;
  if not (tpBackground in AStyle.Present) then Exit;
  if AStyle.Background.Kind in [tfkSolid, tfkImage, tfkNineSlice] then
    Result := Over577(AStyle.Background.Color, ABg)
  else if AStyle.Background.Kind = tfkLinearGradient then
    Result := Over577(AStyle.Background.GradFrom, ABg);
end;

{ The colour of gradient AFill at APos (0..1 along its axis). }
function GradAt577(const AFill: TTyFill; APos: Double): TTyColor;
var
  k: Integer;
  a, b: TTyGradStop;
  t: Double;
begin
  Result := AFill.GradStops[0].Color;
  if APos <= AFill.GradStops[0].Pos then Exit;
  for k := 1 to High(AFill.GradStops) do
  begin
    a := AFill.GradStops[k - 1];
    b := AFill.GradStops[k];
    if APos <= b.Pos then
    begin
      if b.Pos <= a.Pos then Exit(b.Color);
      t := (APos - a.Pos) / (b.Pos - a.Pos);
      Exit(TyRGBA(Round(TyRedOf(a.Color) + (TyRedOf(b.Color) - TyRedOf(a.Color)) * t),
        Round(TyGreenOf(a.Color) + (TyGreenOf(b.Color) - TyGreenOf(a.Color)) * t),
        Round(TyBlueOf(a.Color) + (TyBlueOf(b.Color) - TyBlueOf(a.Color)) * t),
        Round(TyAlphaOf(a.Color) + (TyAlphaOf(b.Color) - TyAlphaOf(a.Color)) * t)));
    end;
  end;
  Result := AFill.GradStops[High(AFill.GradStops)].Color;
end;

procedure TMenuBarOnTitleBarTest.TestEveryBuiltinThemeReadsOnItsTitleBar;
const
  cModes: array[0..1] of string = ('light', 'dark');
  cStates: array[0..1] of string = ('at rest', 'hovered');
var
  c: TTyStyleController;
  names: TStringArray;
  stops: array of TTyColor;
  i, m, s, k: Integer;
  bar, mbar, item: TTyStyleSet;
  st: TTyStateSet;
  back, formBg: TTyColor;
  cr: Double;
  bad, tag: string;
begin
  { Every built-in theme, both modes: a menu bar's top item on that theme's title bar, at rest and
    hovered, is 3:1 or better against what is behind its text -- the item's own fill over the
    bar's over the title bar's. A title bar gradient is sampled where the text is: a top-to-bottom
    one across the middle half of its height, a left-to-right one at its leading end, where a menu
    bar sits after the icon. Red when a theme's title bar ink differs from its surface ink and the
    items do not follow it (office: dark ink on the blue bar), or when they follow it onto a hover
    fill made for the surface. Mutation: a theme's TyMenuItem.on-titlebar rules removed (the
    regenerated data then lacks them). }
  TyRegisterBuiltinThemes;
  names := TyBuiltinThemeNames;
  bad := '';
  c := TTyStyleController.Create(nil);
  try
    for i := 0 to High(names) do
      for m := 0 to High(cModes) do
      begin
        c.ThemeName := names[i];
        c.Mode := cModes[m];
        bar := c.Model.ResolveStyle('TyTitleBar', '', []);
        SetLength(stops, 0);
        if (tpBackground in bar.Present) and (bar.Background.Kind = tfkLinearGradient)
          and (Length(bar.Background.GradStops) > 0) then
        begin
          if Abs(Sin(bar.Background.GradAngleDeg * Pi / 180)) > 0.5 then
          begin
            SetLength(stops, 3);
            stops[0] := GradAt577(bar.Background, 0.25);
            stops[1] := GradAt577(bar.Background, 0.5);
            stops[2] := GradAt577(bar.Background, 0.75);
          end
          else
          begin
            SetLength(stops, 1);
            if Cos(bar.Background.GradAngleDeg * Pi / 180) >= 0 then
              stops[0] := GradAt577(bar.Background, 0)
            else
              stops[0] := GradAt577(bar.Background, 1);
          end;
        end
        else
        begin
          SetLength(stops, 1);
          stops[0] := bar.Background.Color;
        end;
        mbar := c.Model.ResolveStyle('TyMenuBar', 'on-titlebar', []);
        { A translucent title bar shows the window behind it. }
        formBg := Over577(c.Model.ResolveStyle('TyForm', '', []).Background.Color,
          TyRGBA(255, 255, 255, 255));
        for s := 0 to High(cStates) do
        begin
          if s = 0 then st := [tysNormal] else st := [tysHover];
          item := c.Model.ResolveStyle('TyMenuItem', 'on-titlebar', st);
          for k := 0 to High(stops) do
          begin
            back := FillOver577(item, FillOver577(mbar, Over577(stops[k], formBg)));
            cr := Contrast577(item.TextColor, back);
            if cr < 3.0 then
            begin
              tag := Format('%s/%s %s: %.2f (ink %s on %s)', [names[i], cModes[m], cStates[s], cr,
                IntToHex(item.TextColor, 8), IntToHex(back, 8)]);
              if Pos(names[i] + '/' + cModes[m] + ' ' + cStates[s] + ':', bad) = 0 then
                bad := bad + LineEnding + tag;
            end;
          end;
        end;
      end;
  finally
    c.Free;
  end;
  AssertEquals('menu bar items under 3:1 on their title bar:' + bad, '', bad);
end;

{ ===== #763: TMenuBarDisabledTest ============================================== }

const
  c763Css = c577Css +
    'TyPanel { background: #E0F0C0; border-width: 0px; } ' +
    'TyMenuItem:disabled { color: #C01010; } ' +
    'TyMenuItem.on-titlebar:disabled { color: #10C010; } ';

procedure TMenuBarDisabledTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FForm := TTyForm.CreateNew(nil);
  FTitleBar := TTyTitleBar.Create(FForm);
  FTitleBar.Controller := FCtl;
  FTitleBar.Parent := FForm;
  FTitleBar.Align := alTop;
  FPanel := TTyPanel.Create(FForm);
  FPanel.Controller := FCtl;
  FPanel.Parent := FForm;
  FPanel.SetBounds(0, 60, 250, 40);
  FMenu := NewMenu577;
end;

procedure TMenuBarDisabledTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FMenu);
  FreeAndNil(FCtl);
end;

procedure TMenuBarDisabledTest.Build(AParent: TWinControl; const ACss: string);
begin
  FCtl.LoadThemeCss(c763Css + ACss);
  FBar := TBar577.Create(FForm);
  FBar.Controller := FCtl;
  FBar.Parent := AParent;
  FBar.Menu := FMenu;
  FBar.SetBounds(0, 0, 200, 30);
end;

function TMenuBarDisabledTest.Shot: TBGRABitmap;
var
  bmp: TBitmap;
begin
  bmp := NewSentinel577(FBar.Width, FBar.Height);
  try
    TBar577(FBar).RenderTo(bmp.Canvas, Rect(0, 0, FBar.Width, FBar.Height), 96);
    Result := TBGRABitmap.Create(bmp);
  finally
    bmp.Free;
  end;
end;

{ How many pixels of the whole bar carry AInk. }
function TMenuBarDisabledTest.Inked(AInk: TColor): Integer;
var
  bmp: TBitmap;
begin
  bmp := NewSentinel577(FBar.Width, FBar.Height);
  try
    TBar577(FBar).RenderTo(bmp.Canvas, Rect(0, 0, FBar.Width, FBar.Height), 96);
    Result := InkPixels(bmp, 0, bmp.Width, AInk);
  finally
    bmp.Free;
  end;
end;

procedure TMenuBarDisabledTest.CheckSame(const AWhat: string; A, B: TBGRABitmap);
var
  x, y, n: Integer;
  p, q: TBGRAPixel;
begin
  n := 0;
  for y := 0 to A.Height - 1 do
    for x := 0 to A.Width - 1 do
    begin
      p := A.GetPixel(x, y);
      q := B.GetPixel(x, y);
      if (p.red <> q.red) or (p.green <> q.green) or (p.blue <> q.blue) then Inc(n);
    end;
  AssertEquals(AWhat + ': pixels that differ', 0, n);
end;

procedure TMenuBarDisabledTest.ADisabledBarGreysAllItsItems;
var
  on_, back: TBGRABitmap;
  one: Integer;
begin
  Build(FPanel);
  back := nil;
  on_ := Shot;
  try
    AssertTrue('enabled: the ink of the items', Inked($302010 {#102030}) > 0);
    AssertEquals('enabled: none is grey', 0, Inked($1010C0 {#C01010}));
    FMenu.Items[0].Enabled := False;
    one := Inked($1010C0);
    AssertTrue('setup: one item disabled', one > 0);
    FMenu.Items[0].Enabled := True;
    FBar.Enabled := False;
    AssertEquals('disabled: nothing in the ink of an enabled item', 0, Inked($302010));
    AssertTrue('disabled: every item is grey, not the first alone', Inked($1010C0) > one);
    FBar.Enabled := True;
    back := Shot;
    CheckSame('enabled again', on_, back);
  finally
    on_.Free;
    back.Free;
  end;
end;

procedure TMenuBarDisabledTest.ItLooksDisabledInADisabledParent;
var
  own, by: TBGRABitmap;
begin
  Build(FPanel);
  by := nil;
  FBar.Enabled := False;
  own := Shot;
  try
    FBar.Enabled := True;
    FPanel.Enabled := False;
    by := Shot;
    CheckSame('as when it is disabled itself', own, by);
    AssertEquals('nothing in the ink of an enabled item', 0, Inked($302010 {#102030}));
  finally
    own.Free;
    by.Free;
  end;
end;

procedure TMenuBarDisabledTest.OnATitleBarItTakesTheTitleBarsDisabledInk;
var
  i: Integer;
begin
  Build(FTitleBar);
  AssertTrue('setup: the bar is on a title bar', TyOnTitleBar(FBar));
  for i := 0 to 1 do
  begin
    FBar.Enabled := i = 1;
    FTitleBar.Enabled := i = 0;
    AssertTrue('the ink of a disabled item there', Inked($10C010) > 0);
    AssertEquals('no enabled one', 0, Inked($A0F0E0 {#E0F0A0}));
    AssertEquals('nor the plain disabled one', 0, Inked($1010C0 {#C01010}));
  end;
end;

procedure TMenuBarDisabledTest.ItShowsNothingOfThePointer;
var
  hot, back: TBGRABitmap;
begin
  Build(FPanel);
  back := nil;
  TBar577(FBar).MouseMove([], TBar577(FBar).TopLeft(0, 96) + 2, 5);
  hot := Shot;
  try
    AssertTrue('setup: hovered', Inked($C8C8C8) > 0);
    FBar.Enabled := False;
    AssertEquals('no highlight on a disabled bar', 0, Inked($C8C8C8));
    FBar.Enabled := True;
    back := Shot;
    CheckSame('enabled again under the pointer', hot, back);
  finally
    hot.Free;
    back.Free;
  end;
end;

{ A theme with a rule for the bar itself and none for it disabled: the items take their own look,
  which is the base layer's here. }
procedure TMenuBarDisabledTest.AThemeThatSaysNothingGetsTheBaseLook;
var
  items, whole: TBGRABitmap;
  ink: TColor;
  i: Integer;
begin
  Build(FPanel);
  FCtl.LoadThemeCss('TyMenuBar { background: #FFFFFF; padding: 2px; }');
  ink := TyColorToLCL(FCtl.Model.ResolveStyle('TyMenuItem', '', [tysNormal]).TextColor);
  AssertTrue('enabled', Inked(ink) > 0);
  for i := 0 to 1 do FMenu.Items[i].Enabled := False;
  whole := nil;
  items := Shot;
  try
    for i := 0 to 1 do FMenu.Items[i].Enabled := True;
    FBar.Enabled := False;
    AssertEquals('disabled: none in the ink of an enabled one', 0, Inked(ink));
    whole := Shot;
    CheckSame('as when every item is disabled', items, whole);
  finally
    items.Free;
    whole.Free;
  end;
end;

{ Then the items are drawn as at rest, and the bar is faded with them: one that is disabled
  itself is no paler than the rest. }
procedure TMenuBarDisabledTest.AnOpacityOfTheBarFadesItOnce;
var
  on_, off, one: TBGRABitmap;
  x, y, n, changed: Integer;
  p, q: TBGRAPixel;

  function Wrong(AEnabled, APanel, AIs: Integer): Boolean;
  begin
    Result := Abs((AEnabled + APanel) div 2 - AIs) > 3;   // two times rounded to a byte
  end;

begin
  Build(FPanel, 'TyMenuBar:disabled { opacity: 0.5; }');
  off := nil;
  one := nil;
  on_ := Shot;
  try
    FBar.Enabled := False;
    off := Shot;
    n := 0;
    changed := 0;
    for y := 0 to on_.Height - 1 do
      for x := 0 to on_.Width - 1 do
      begin
        p := on_.GetPixel(x, y);
        q := off.GetPixel(x, y);
        if Wrong(p.red, $E0, q.red) or Wrong(p.green, $F0, q.green) or Wrong(p.blue, $C0, q.blue) then
          Inc(n);
        if Abs(p.red - q.red) > 24 then Inc(changed);
      end;
    AssertTrue('the captions are paler', changed > 50);
    AssertEquals('pixels not half way to the panel', 0, n);
    FMenu.Items[0].Enabled := False;
    one := Shot;
    CheckSame('a disabled item in the disabled bar', off, one);
  finally
    on_.Free;
    off.Free;
    one.Free;
  end;
end;

{ A bar that is as faint when it is enabled is not told from it by that. }
procedure TMenuBarDisabledTest.AnOpacityOfTheRestingBarDoesNotCount;
var
  on_, off, items: TBGRABitmap;
  i: Integer;
begin
  Build(FPanel, 'TyMenuBar, TyMenuBar:disabled { opacity: 0.8; }');
  off := nil;
  items := nil;
  on_ := Shot;
  try
    for i := 0 to 1 do FMenu.Items[i].Enabled := False;
    items := Shot;
    for i := 0 to 1 do FMenu.Items[i].Enabled := True;
    FBar.Enabled := False;
    off := Shot;
    AssertFalse('told from an enabled one', off.Equals(on_));
    CheckSame('as when every item is disabled', items, off);
  finally
    on_.Free;
    off.Free;
    items.Free;
  end;
end;

type
  TForm768 = class(TTyForm);   // its DialogChar

{ The form hands Alt and a letter to every control on it, disabled ones too. }
procedure TMenuBarDisabledTest.ItsAccessKeysOpenNothing;

  function AltE: Boolean;
  var
    m: TLMKey;
  begin
    FillChar(m, SizeOf(m), 0);
    m.Msg := LM_SYSCHAR;
    m.CharCode := Ord('e');
    m.KeyData := MK_ALT;
    Result := TForm768(FForm).DialogChar(m);
  end;

begin
  Build(FPanel);
  FMenu.Items[1].Caption := '&Edit';
  FBar.Enabled := False;
  AssertFalse('disabled: the key is left for others', AltE);
  AssertEquals('and no menu opens', -1, FBar.OpenIndexForTest);
  FBar.Enabled := True;
  FPanel.Enabled := False;
  AssertFalse('in a disabled parent', AltE);
  AssertEquals('no menu either', -1, FBar.OpenIndexForTest);
  FPanel.Enabled := True;
  AssertTrue('enabled: the key is the bar''s', AltE);
  AssertEquals('and opens its menu', 1, FBar.OpenIndexForTest);
end;

initialization
  RegisterTest(TMenu175Test);
  RegisterTest(TMenuModelTest);
  RegisterTest(TMenuViewTest);
  RegisterTest(TMenuPopupTest);
  RegisterTest(TMenuBarTest);
  RegisterTest(TPopupMenuTest);
  RegisterTest(TMenuBarOnTitleBarTest);
  RegisterTest(TMenuBarDisabledTest);
end.
