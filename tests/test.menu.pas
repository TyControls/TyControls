unit test.menu;
{$mode objfpc}{$H+}
interface
uses Classes, SysUtils, Types, Controls, Forms, Menus, LCLVersion, fpcunit, testregistry, tyControls.Menu, tyControls.Accel,
  LCLType, ActnList, tyControls.DropButtons, tyControls.Popup, test.danglingrefs;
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
    function ChildForTest: TTyMenuPopup;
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
    { #768 }
    procedure TestTheAccessKeysOfADisabledBarOpenNothing;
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

implementation

uses
  {$IFDEF LCLGTK3}tyControls.Form, tyControls.Types, LazGtk3, LazGdk3, LazGObject2, gtk3widgets, tyControls.PlatformWS, tyControls.Panel,{$ENDIF}
  LMessages, Graphics, BGRABitmap, BGRABitmapTypes, tyControls.Controller;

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

function TTyMenuPopupAccess.ChildForTest: TTyMenuPopup;
var
  i: Integer;
begin
  for i := 0 to ComponentCount - 1 do
    if Components[i] is TTyMenuPopup then Exit(TTyMenuPopup(Components[i]));
  Result := nil;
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
        { What the root points at, not what it owns: ChildForTest here finds the popup the
          root owns, and that one is kept while its click runs. -1: no child. }
        AssertEquals('the root let go of the submenu', -1, pop.ChildRowCountForTest);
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
        AssertEquals('the root let go of the submenu', -1, pop.ChildRowCountForTest);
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
        AssertEquals('the root let go of the cascade', -1, pop.ChildRowCountForTest);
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

type
  TForm768 = class(TForm);   // its DialogChar

{ The form hands Alt and a letter to every control on it, disabled ones too. }
procedure TMenuBarTest.TestTheAccessKeysOfADisabledBarOpenNothing;
var
  form: TForm;
  parent: TCustomControl;
  bar: TTyMenuBar;
  menu: TMainMenu;

  function AltE: Boolean;
  var
    m: TLMKey;
  begin
    FillChar(m, SizeOf(m), 0);
    m.Msg := LM_SYSCHAR;
    m.CharCode := Ord('e');
    m.KeyData := MK_ALT;
    Result := TForm768(form).DialogChar(m);
  end;

begin
  if not Menu175WidgetSet then
  begin
    Application.Initialize;
    Menu175WidgetSet := True;
  end;
  form := TForm.CreateNew(nil);
  try
    form.SetBounds(20000, 100, 400, 200);
    parent := TCustomControl.Create(form);
    parent.Align := alClient;
    parent.Parent := form;
    menu := TMainMenu.Create(form);
    menu.Items.Add(NewSubMenu('&File', 0, '', [NewItem('New', 0, False, True, nil, 0, '')]));
    menu.Items.Add(NewSubMenu('&Edit', 0, '', [NewItem('Cut', 0, False, True, nil, 0, '')]));
    bar := TTyMenuBar.Create(form);
    bar.Parent := parent;
    bar.Menu := menu;
    form.Show;
    bar.Enabled := False;
    AssertFalse('disabled: the key is left for others', AltE);
    AssertEquals('and no menu opens', -1, bar.OpenIndexForTest);
    bar.Enabled := True;
    parent.Enabled := False;
    AssertFalse('in a disabled parent', AltE);
    AssertEquals('no menu either', -1, bar.OpenIndexForTest);
    parent.Enabled := True;
    AssertTrue('enabled: the key is the bar''s', AltE);
    AssertEquals('and opens its menu', 1, bar.OpenIndexForTest);
  finally
    form.Free;
  end;
end;

initialization
  RegisterTest(TMenu175Test);
  RegisterTest(TMenuModelTest);
  RegisterTest(TMenuViewTest);
  RegisterTest(TMenuPopupTest);
  RegisterTest(TMenuBarTest);
  RegisterTest(TPopupMenuTest);
end.
