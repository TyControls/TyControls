unit test.parity.menu;
{$mode objfpc}{$H+}

{ API-parity guards for the four members TTyPopupMenu inherits, publishes and used to
  ignore: TrackButton, TMenuItem.GlyphShowMode, TMenuItem.SubMenuImages(+Width) and the
  OwnerDraw / OnDrawItem / OnMeasureItem protocol.

  All four were settable from the Object Inspector and read by nothing -- the same defect
  class as a published Caption that is never painted. The tests below pin the wiring that
  replaced them, and most of them are PAINT tests on purpose: a flag that flips without
  changing a pixel would be the same lie in a new place. }

interface
uses
  Classes, SysUtils, Math, Types, Controls, Graphics, Forms, Menus, ImgList,
  LCLType, LCLIntf, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Controller, tyControls.ImageCollection, tyControls.Menu,
  tyControls.Painter, tyControls.Base;

type
  { Probe subclass: exposes the protected render/geometry seams plus a mouse-up injector,
    so the whole row pipeline is exercised headlessly against a bitmap canvas. }
  TMenuViewProbe = class(TTyMenuView)
  public
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    function RowTop(AIndex, APPI: Integer): Integer;
    function RowHeight(AIndex, APPI: Integer): Integer;
    function RowAtY(AY, APPI: Integer): Integer;
    function MeasureHeight(APPI: Integer): Integer;
    function MeasureWidth(APPI: Integer): Integer;
    procedure SetHighlight(AIndex: Integer);
    { A button release over the row at device-Y AY. TControl.Click (the LEFT path) is
      public and driven directly; the right button only ever arrives through MouseUp. }
    procedure SimulateMouseUp(AButton: TMouseButton; AY: Integer);
  end;

  { Shared fixture: a controller with a black popup surface and white row text, so a
    coloured icon (or an owner-drawn block) is separable from everything else. }
  TMenuParityFixture = class(TTestCase)
  protected
    FCtl: TTyStyleController;
    FMenu: TPopupMenu;
    FView: TMenuViewProbe;
    procedure SetUp; override;
    procedure TearDown; override;
    { Render FView into a WxH bitmap and read it back. Caller frees the result. }
    function Render(AWidth, AHeight: Integer): TBGRABitmap;
  end;

  TMenuGlyphShowModeTest = class(TMenuParityFixture)
  private
    FColl: TTyImageCollection;
    FImages: TTyVirtualImageList;
    { One item captioned 'Save' with ImageIndex 0 and the given glyph mode, rendered. }
    function RenderItemWithMode(AMode: TGlyphShowMode): TBGRABitmap;
  protected
    procedure SetUp; override;
  published
    procedure TestAlwaysDrawsTheIcon;
    procedure TestNeverDrawsNoIcon;
    procedure TestGlyphVisibleFollowsTheModeAndTheApplication;
    procedure TestBuildRowsCarriesGlyphVisible;
  end;

  { TTyGlyphMenuItem: a library vector glyph in the icon slot, in the row's text colour.
    The rows ink GREEN here, so glyph ink left of the caption is countable. }
  TMenuThemeGlyphTest = class(TMenuParityFixture)
  private
    { One item captioned 'Close' -- a TTyGlyphMenuItem (tgClose) when AGlyph, else a plain
      TMenuItem -- with the given glyph mode, rendered. }
    function RenderOne(AGlyph: Boolean; AMode: TGlyphShowMode): TBGRABitmap;
  protected
    procedure SetUp; override;
  published
    procedure TestThemeGlyphPaintsInTheIconSlot;
    procedure TestThemeGlyphHonoursGlyphShowMode;
    procedure TestBuildRowsCarriesTheThemeGlyph;
  end;

  TMenuSubMenuImagesTest = class(TMenuParityFixture)
  private
    FList: TCustomImageList;      // 16px, RED
    FWide: TCustomImageList;      // 48px, RED -- for the slot/row floor
    FSub: TMenuItem;
    FColl: TTyImageCollection;
    FTyImages: TTyVirtualImageList;   // GREEN, the library's own icon column
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestSubMenuImagesDrawsTheSubmenuIcon;
    procedure TestNearestAncestorWins;
    procedure TestBuildRowsCarriesTheResolvedListAndWidth;
    procedure TestSubMenuImagesBeatsTheLibraryIconColumn;
    procedure TestWideIconsWidenTheSlotAndTheRow;
    procedure TestDisabledRowGetsTheGreyedIcon;
  end;

  { #713: the space between a menu's icons and its captions (--menu-icon-gap), and the size a
    theme gives the icons (--menu-icon-size). Every item is captioned 'Hlp', so the first white
    pixel of a row says where its caption starts; the icons are red squares. }
  TMenuIconLayoutTest = class(TMenuParityFixture)
  private
    FList: TCustomImageList;          // an LCL list, 16px
    FWide: TCustomImageList;          // an LCL list, 48px
    FColl: TTyImageCollection;
    FOwn: TTyVirtualImageList;        // the library's list: draws any size
    procedure Theme(const ATokens: string);
    function AddItem(AImageIndex: Integer = -1): TMenuItem;
    procedure Show;
    { The menu at its own size, at APPI and, for a Retina window, a device scale. }
    function Picture(APPI: Integer = 96; AScale: Integer = 1): TBGRABitmap;
    { The box round the pixels of row ARow in the caption's white (AIcon False) or the icon's
      red (True), layout px at APPI, x from the popup's edge. }
    function InkBox(ARow: Integer; AIcon: Boolean; APPI: Integer = 96;
      AScale: Integer = 1): TRect;
    function CaptionX(ARow: Integer; APPI: Integer = 96): Integer;
    function Pictures(AItems: Boolean): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure AnIconStandsAGapBeforeTheCaption;
    procedure AWideIconKeepsTheWholeGap;
    procedure TheThemeSetsTheGap;
    procedure TheGapIsPartOfTheMenusWidth;
    procedure AMenuWithoutIconsIsTheSamePictureWhateverTheTokens;
    procedure TheCaptionsOfOneMenuStayInLine;
    procedure AnIconThatIsNotShownBringsNoGap;
    procedure AnItemThatShowsABoxInsteadOfItsIconBringsNoGap;
    procedure TheGapStaysWhenTheItemWithTheIconIsChecked;
    procedure RightToLeftItIsTheMirrorImage;
    procedure TheGapScalesWithTheDpi;
    procedure ModernDensityHasAWiderGap;
    procedure AThemesGlyphHasTheGapToo;
    procedure TheThemeSizesTheIconsOfAVirtualList;
    procedure AnLCLListKeepsItsOwnSize;
    procedure AWidthSetOnTheMenuWinsOverTheTheme;
    procedure AWidthSetForASubmenuWinsOverTheTheme;
    procedure TheThemeSizesTheIconsOfAnImagesMenu;
    procedure AnImagesMenuKeepsAnLCLListsSize;
    procedure AWidthSetOnAnImagesMenuWinsToo;
    procedure AWidthSetOnAnImagesMenuNeedsNoToken;
    procedure WithoutAWidthAnImagesMenuMeasuresAsBefore;
    procedure ImagesGivenAfterTheRowsWereMeasuredCount;
    procedure TheThemeSizesAThemesGlyph;
    procedure TheIconSizeScalesWithTheDpi;
    procedure ADisabledIconHasTheSameSize;
    procedure AtADeviceScaleTheIconIsAsLarge;
    procedure AMenuBarsDropDownHasBoth;
    procedure ASubmenuOfAPopupMenuHasBoth;
  end;

  TMenuTrackButtonTest = class(TMenuParityFixture)
  private
    FActivated: Integer;
    procedure HandleActivate(Sender: TObject; AIndex: Integer);
    { One enabled row, wired to HandleActivate, with FActivated reset to -1. }
    procedure OneRow;
  published
    procedure TestRightButtonActivatesByDefault;
    procedure TestLeftButtonOnlyUnderTbLeftButton;
    procedure TestTrackButtonReachesTheRendererView;
  end;

  { The owner-draw protocol: OwnerDraw gates it, OnMeasureItem sizes each row and
    OnDrawItem paints it (per item, falling back to the menu's own handlers). }
  TMenuOwnerDrawTest = class(TMenuParityFixture)
  private
    FDrawCalls: Integer;
    FLastState: TOwnerDrawState;
    FLastRect: TRect;
    FMeasureCalls: Integer;
    FMeasureHeight: Integer;
    FStaleInkRows: Integer;      // rows whose DC ink was NOT the one the handler asked for
    FProbeRect: array of TRect;  // each call's own ARect, in canvas coords
    FProbeCount: Integer;
    procedure HandleDrawItem(Sender: TObject; ACanvas: TCanvas; ARect: TRect;
      AState: TOwnerDrawState);
    procedure HandleMeasureItem(Sender: TObject; ACanvas: TCanvas;
      var AWidth, AHeight: Integer);
    { OnDrawItem: ask for the SAME pen + ink on EVERY call -- the shape that catches a
      canvas whose cached state no longer describes its DC. Strokes the row's own edge
      pixels and records the rect it was handed. }
    procedure HandleDrawItemSameStateEveryCall(Sender: TObject; ACanvas: TCanvas;
      ARect: TRect; AState: TOwnerDrawState);
    { Three plain rows on FMenu; returns the middle one. }
    function ThreeRows: TMenuItem;
  published
    procedure TestOwnerDrawPaintsTheRowAndSuppressesTheDefaultContent;
    procedure TestNothingHappensWhileOwnerDrawIsOff;
    procedure TestMenuLevelHandlerCoversItemsWithoutOne;
    procedure TestDrawRectIsTheRowAndStateReportsSelected;
    procedure TestStateReportsDisabledAndCheckedAndDefault;
    procedure TestMeasureItemSetsTheRowHeight;
    procedure TestMeasuredRowsStillHitTestWhereTheyPaint;
    procedure TestMeasureItemIgnoredWhileOwnerDrawIsOff;
    procedure TestMeasureItemIsAskedOncePerRow;
    procedure TestOwnerDrawReachesTheRendererView;
    procedure TestOwnerDrawReachesAMenuBarDropdown;
    { EVERY owner-drawn row inks with what its handler asked for -- not with what the
      previous row left in the DC. The view brackets each callback in a DC save/restore;
      if that restore is not one the LCL canvas knows about, the canvas keeps believing
      its Pen/Font are still selected and a handler that re-assigns the SAME value draws
      with the restored (foreign) object instead. Renders an icon row alongside, so both
      post-EndPaint GDI passes are live on the one popup. }
    procedure TestOwnerDrawStateSurvivesEveryRow;
  end;

implementation

const
  { Paint canvas. Wide enough that the caption never reaches the icon slot. }
  ViewW = 220;
  ViewH = 120;

{ ---- ink probes ---------------------------------------------------------- }

function IsGreenInk(const P: TBGRAPixel): Boolean;
begin
  Result := (P.green > 100) and (P.green > P.red + 40) and (P.green > P.blue + 40);
end;

function IsRedInk(const P: TBGRAPixel): Boolean;
begin
  Result := (P.red > 100) and (P.red > P.green + 40) and (P.red > P.blue + 40);
end;

function IsBlueInk(const P: TBGRAPixel): Boolean;
begin
  Result := (P.blue > 100) and (P.blue > P.red + 40) and (P.blue > P.green + 40);
end;

{ A one-image LCL list holding an opaque square of ASize px in AColor. Built through BGRA
  so the alpha channel is genuinely opaque -- a GDI-filled pf32bit TBitmap can arrive with
  alpha 0 and vanish when the image list composites it. }
function MakeImageList(ASize: Integer; const AColor: TBGRAPixel): TCustomImageList;
var
  Src: TBGRABitmap;
begin
  Result := TImageList.Create(nil);
  Result.Width := ASize;
  Result.Height := ASize;
  Src := TBGRABitmap.Create(ASize, ASize, AColor);
  try
    Result.Add(Src.Bitmap, nil);
  finally
    Src.Free;
  end;
end;

{ White pixels inside a horizontal band, left of AMaxX. The popup surface is black and
  the row text is white, so this counts CAPTION ink -- i.e. default row content that an
  owner-draw handler was supposed to have replaced. }
function CountCaptionInkInBand(ABmp: TBGRABitmap; ATop, ABottom, AMaxX: Integer): Integer;
var
  x, y: Integer;
  P: TBGRAPixel;
begin
  Result := 0;
  for y := Max(0, ATop) to Min(ABmp.Height - 1, ABottom - 1) do
    for x := 0 to Min(ABmp.Width, AMaxX) - 1 do
    begin
      P := ABmp.GetPixel(x, y);
      if (P.red > 200) and (P.green > 200) and (P.blue > 200) then Inc(Result);
    end;
end;

function CountInk(ABmp: TBGRABitmap; AProbe: Integer): Integer;
var
  x, y: Integer;
  hit: Boolean;
begin
  Result := 0;
  for y := 0 to ABmp.Height - 1 do
    for x := 0 to ABmp.Width - 1 do
    begin
      case AProbe of
        0: hit := IsGreenInk(ABmp.GetPixel(x, y));
        2: hit := IsBlueInk(ABmp.GetPixel(x, y));
      else
        hit := IsRedInk(ABmp.GetPixel(x, y));
      end;
      if hit then Inc(Result);
    end;
end;

{ ---- TMenuViewProbe ------------------------------------------------------ }

procedure TMenuViewProbe.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  inherited RenderTo(ACanvas, ARect, APPI);
end;

function TMenuViewProbe.RowTop(AIndex, APPI: Integer): Integer;
begin
  Result := inherited RowTop(AIndex, APPI);
end;

function TMenuViewProbe.RowHeight(AIndex, APPI: Integer): Integer;
begin
  Result := inherited RowHeight(AIndex, APPI);
end;

function TMenuViewProbe.RowAtY(AY, APPI: Integer): Integer;
begin
  Result := inherited RowAtY(AY, APPI);
end;

function TMenuViewProbe.MeasureHeight(APPI: Integer): Integer;
begin
  Result := inherited MeasureHeight(APPI);
end;

function TMenuViewProbe.MeasureWidth(APPI: Integer): Integer;
begin
  Result := inherited MeasureWidth(APPI);
end;

procedure TMenuViewProbe.SetHighlight(AIndex: Integer);
begin
  inherited SetHighlight(AIndex);
end;

procedure TMenuViewProbe.SimulateMouseUp(AButton: TMouseButton; AY: Integer);
begin
  MouseUp(AButton, [], 4, AY);
end;

{ ---- TMenuParityFixture -------------------------------------------------- }

procedure TMenuParityFixture.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  // Black popup plate, transparent rows, white text: any coloured pixel in the render
  // came from an icon or from an owner-draw handler, never from the chrome.
  FCtl.LoadThemeCss(
    'TyMenuView { background: #000000; color: #FFFFFF; padding: 4px; '
    + 'border-width: 0px; border-radius: 0px; }'
    + 'TyMenuPopup { background: #000000; border-radius: 0px; }'
    + 'TyMenuItem { background: alpha(#FFFFFF, 0); color: #FFFFFF; '
    + 'border-color: #FFFFFF; border-radius: 0px; padding: 4px; font-size: 12px; }');
  FMenu := TPopupMenu.Create(nil);
  FView := TMenuViewProbe.Create(nil);
  FView.Controller := FCtl;
  FView.Font.PixelsPerInch := 96;   // Scale() 1:1, so logical px == device px
end;

procedure TMenuParityFixture.TearDown;
begin
  FreeAndNil(FView);
  FreeAndNil(FMenu);
  FreeAndNil(FCtl);
end;

function TMenuParityFixture.Render(AWidth, AHeight: Integer): TBGRABitmap;
var
  Bmp: TBitmap;
begin
  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(AWidth, AHeight);
    // Pre-fill white: neither probe matches white, so a blank render reads as "no ink".
    Bmp.Canvas.Brush.Color := clWhite;
    Bmp.Canvas.FillRect(0, 0, AWidth, AHeight);
    FView.RenderTo(Bmp.Canvas, Rect(0, 0, AWidth, AHeight), 96);
    Result := TBGRABitmap.Create(Bmp);
  finally
    Bmp.Free;
  end;
end;

{ ---- TMenuGlyphShowModeTest ---------------------------------------------- }

procedure TMenuGlyphShowModeTest.SetUp;
var
  Master: TBGRABitmap;
begin
  inherited SetUp;
  FColl := TTyImageCollection.Create(FView);
  FImages := TTyVirtualImageList.Create(FView);
  FImages.Collection := FColl;
  FImages.Names.Text := 'ico';
  // A fully opaque GREEN square: the icon draws as a solid block of known colour, so
  // "was the glyph painted" is a pixel question, not a property question.
  Master := TBGRABitmap.Create(16, 16, BGRA(0, 255, 0, 255));
  try
    FColl.AddBitmap('ico', Master);
  finally
    Master.Free;
  end;
  FView.Images := FImages;
end;

function TMenuGlyphShowModeTest.RenderItemWithMode(AMode: TGlyphShowMode): TBGRABitmap;
var
  it: TMenuItem;
begin
  FMenu.Items.Clear;
  it := TMenuItem.Create(FMenu);
  it.Caption := 'Save';
  it.ImageIndex := 0;
  it.GlyphShowMode := AMode;
  FMenu.Items.Add(it);
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
  Result := Render(ViewW, ViewH);
end;

procedure TMenuGlyphShowModeTest.TestAlwaysDrawsTheIcon;
var
  Img: TBGRABitmap;
begin
  Img := RenderItemWithMode(gsmAlways);
  try
    AssertTrue('gsmAlways must paint the item icon', CountInk(Img, 0) > 20);
  finally
    Img.Free;
  end;
end;

procedure TMenuGlyphShowModeTest.TestNeverDrawsNoIcon;
var
  Img: TBGRABitmap;
begin
  // The whole point of gsmNever: this item opts out of the icon column while its
  // siblings keep theirs. Drawing it anyway makes the setting a decoration.
  Img := RenderItemWithMode(gsmNever);
  try
    AssertEquals('gsmNever must paint no icon at all', 0, CountInk(Img, 0));
  finally
    Img.Free;
  end;
end;

procedure TMenuGlyphShowModeTest.TestGlyphVisibleFollowsTheModeAndTheApplication;
var
  it: TMenuItem;
  saved: TApplicationShowGlyphs;
  viaApp: Boolean;
begin
  it := TMenuItem.Create(FMenu);
  it.Caption := 'Save';
  FMenu.Items.Add(it);
  saved := Application.ShowMenuGlyphs;   // global; every branch below restores it
  try
    it.GlyphShowMode := gsmAlways;
    Application.ShowMenuGlyphs := sbgNever;
    AssertTrue('gsmAlways overrides the application setting', TyMenuGlyphVisible(it));

    it.GlyphShowMode := gsmNever;
    Application.ShowMenuGlyphs := sbgAlways;
    AssertFalse('gsmNever overrides the application setting', TyMenuGlyphVisible(it));

    // gsmApplication is the TMenuItem DEFAULT, so this branch is what most menus take.
    it.GlyphShowMode := gsmApplication;
    Application.ShowMenuGlyphs := sbgAlways;
    AssertTrue('gsmApplication + sbgAlways shows', TyMenuGlyphVisible(it));
    Application.ShowMenuGlyphs := sbgNever;
    AssertFalse('gsmApplication + sbgNever hides -- one app-wide switch, every menu',
      TyMenuGlyphVisible(it));

    { The two system-driven paths must agree: whatever the desktop says, gsmSystem and
      gsmApplication-with-sbgSystem are the same question. Asserting the OS value itself
      would only pin this machine. }
    Application.ShowMenuGlyphs := sbgSystem;
    it.GlyphShowMode := gsmApplication;
    viaApp := TyMenuGlyphVisible(it);
    it.GlyphShowMode := gsmSystem;
    AssertEquals('gsmSystem and gsmApplication+sbgSystem ask the same thing',
      viaApp, TyMenuGlyphVisible(it));
  finally
    Application.ShowMenuGlyphs := saved;
  end;
  AssertFalse('a nil item has no glyph (and must not crash)', TyMenuGlyphVisible(nil));
end;

procedure TMenuGlyphShowModeTest.TestBuildRowsCarriesGlyphVisible;
var
  a, b: TMenuItem;
  rows: TTyMenuRowArray;
begin
  // Per ITEM, not per menu: one row opting out must not take the others with it.
  a := TMenuItem.Create(FMenu); a.Caption := 'Shown';  a.GlyphShowMode := gsmAlways;
  FMenu.Items.Add(a);
  b := TMenuItem.Create(FMenu); b.Caption := 'Hidden'; b.GlyphShowMode := gsmNever;
  FMenu.Items.Add(b);
  rows := TyBuildMenuRows(FMenu.Items);
  AssertTrue ('gsmAlways row carries GlyphVisible', rows[0].GlyphVisible);
  AssertFalse('gsmNever row does not', rows[1].GlyphVisible);
end;

{ ---- TMenuThemeGlyphTest ------------------------------------------------- }

const
  { The icon slot ends at view pad 4 + row pad 4 + check slot 18 = 26; the caption starts
    there. Anything green left of this is the glyph, never the caption. }
  GlyphSlotRight = 25;

function CountGreenLeftOf(ABmp: TBGRABitmap; AMaxX: Integer): Integer;
var
  x, y: Integer;
begin
  Result := 0;
  for y := 0 to ABmp.Height - 1 do
    for x := 0 to Min(ABmp.Width, AMaxX) - 1 do
      if IsGreenInk(ABmp.GetPixel(x, y)) then Inc(Result);
end;

procedure TMenuThemeGlyphTest.SetUp;
begin
  inherited SetUp;
  FCtl.LoadThemeCss(
    'TyMenuView { background: #000000; color: #00FF00; padding: 4px; '
    + 'border-width: 0px; border-radius: 0px; }'
    + 'TyMenuPopup { background: #000000; border-radius: 0px; }'
    + 'TyMenuItem { background: alpha(#FFFFFF, 0); color: #00FF00; '
    + 'border-color: #00FF00; border-radius: 0px; padding: 4px; font-size: 12px; }');
end;

function TMenuThemeGlyphTest.RenderOne(AGlyph: Boolean; AMode: TGlyphShowMode): TBGRABitmap;
var
  it: TMenuItem;
begin
  FMenu.Items.Clear;
  if AGlyph then
  begin
    it := TTyGlyphMenuItem.Create(FMenu);
    TTyGlyphMenuItem(it).GlyphKind := tgClose;
    TTyGlyphMenuItem(it).GlyphToken := '--glyph-close';
  end
  else
    it := TMenuItem.Create(FMenu);
  it.Caption := 'Close';
  it.GlyphShowMode := AMode;
  FMenu.Items.Add(it);
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
  Result := Render(ViewW, ViewH);
end;

procedure TMenuThemeGlyphTest.TestThemeGlyphPaintsInTheIconSlot;
var
  Img: TBGRABitmap;
begin
  Img := RenderOne(False, gsmAlways);
  try
    AssertEquals('a plain item leaves the icon slot empty', 0,
      CountGreenLeftOf(Img, GlyphSlotRight));
    AssertTrue('...while its caption does ink (the probe sees this colour)', CountInk(Img, 0) > 20);
  finally
    Img.Free;
  end;
  Img := RenderOne(True, gsmAlways);
  try
    AssertTrue('a glyph item draws its mark in the icon slot',
      CountGreenLeftOf(Img, GlyphSlotRight) > 8);
  finally
    Img.Free;
  end;
end;

procedure TMenuThemeGlyphTest.TestThemeGlyphHonoursGlyphShowMode;
var
  Img: TBGRABitmap;
begin
  // The window menu has no icons on a desktop that turns menu icons off; same switch.
  Img := RenderOne(True, gsmNever);
  try
    AssertEquals('gsmNever: no glyph', 0, CountGreenLeftOf(Img, GlyphSlotRight));
  finally
    Img.Free;
  end;
end;

procedure TMenuThemeGlyphTest.TestBuildRowsCarriesTheThemeGlyph;
var
  g: TTyGlyphMenuItem;
  plain: TMenuItem;
  rows: TTyMenuRowArray;
begin
  g := TTyGlyphMenuItem.Create(FMenu);
  g.Caption := 'Minimize';
  g.GlyphKind := tgMinimize;
  g.GlyphToken := '--glyph-minimize';
  FMenu.Items.Add(g);
  plain := TMenuItem.Create(FMenu);
  plain.Caption := 'Other';
  FMenu.Items.Add(plain);
  rows := TyBuildMenuRows(FMenu.Items);
  AssertTrue('glyph item row carries a glyph', rows[0].HasThemeGlyph);
  AssertEquals('the kind', Ord(tgMinimize), Ord(rows[0].ThemeGlyph));
  AssertEquals('the token', '--glyph-minimize', rows[0].ThemeGlyphToken);
  AssertFalse('a plain row has none', rows[1].HasThemeGlyph);
end;

{ ---- TMenuSubMenuImagesTest ---------------------------------------------- }

procedure TMenuSubMenuImagesTest.SetUp;
var
  Master: TBGRABitmap;
  leaf: TMenuItem;
begin
  inherited SetUp;
  FList := MakeImageList(16, BGRA(255, 0, 0, 255));   // RED
  FWide := MakeImageList(48, BGRA(255, 0, 0, 255));   // RED, three times the check slot

  // The library's own icon column, in GREEN, so a precedence clash is separable.
  FColl := TTyImageCollection.Create(FView);
  FTyImages := TTyVirtualImageList.Create(FView);
  FTyImages.Collection := FColl;
  FTyImages.Names.Text := 'ico';
  Master := TBGRABitmap.Create(16, 16, BGRA(0, 255, 0, 255));
  try
    FColl.AddBitmap('ico', Master);
  finally
    Master.Free;
  end;

  FSub := TMenuItem.Create(FMenu);
  FSub.Caption := 'Recent';
  FMenu.Items.Add(FSub);
  leaf := TMenuItem.Create(FMenu);
  leaf.Caption := 'doc.txt';
  leaf.ImageIndex := 0;
  FSub.Add(leaf);
end;

procedure TMenuSubMenuImagesTest.TearDown;
begin
  FreeAndNil(FList);
  FreeAndNil(FWide);
  inherited TearDown;
end;

procedure TMenuSubMenuImagesTest.TestSubMenuImagesDrawsTheSubmenuIcon;
var
  Img: TBGRABitmap;
begin
  // Without it the cascade inherits whatever the level above had, so a submenu could
  // never carry its own icon set -- which is the only thing SubMenuImages is for.
  FSub.SubMenuImages := FList;
  FView.SetRows(TyBuildMenuRows(FSub));
  Img := Render(ViewW, ViewH);
  try
    AssertTrue('a submenu row draws from its parent item''s SubMenuImages',
      CountInk(Img, 1) > 20);
  finally
    Img.Free;
  end;
end;

procedure TMenuSubMenuImagesTest.TestNearestAncestorWins;
var
  rows: TTyMenuRowArray;
  other: TCustomImageList;
begin
  { LCL's rule (TMenuItem.GetImageList): walk up for the NEAREST SubMenuImages, and only
    when there is none fall back to the menu's own Images. A per-submenu override that the
    top level's list could outrank would be no override at all. }
  other := MakeImageList(16, BGRA(0, 0, 255, 255));
  try
    FMenu.Images := other;            // the menu-wide fallback
    rows := TyBuildMenuRows(FMenu.Items);
    AssertSame('with no SubMenuImages anywhere, the menu''s own Images is the source',
      other, rows[0].LCLImages);

    FSub.SubMenuImages := FList;      // ...now the submenu declares its own
    rows := TyBuildMenuRows(FSub);
    AssertSame('a submenu row prefers its parent item''s SubMenuImages',
      FList, rows[0].LCLImages);
    rows := TyBuildMenuRows(FMenu.Items);
    AssertSame('...and the level ABOVE keeps the menu-wide list', other, rows[0].LCLImages);
  finally
    FMenu.Images := nil;
    other.Free;
  end;
end;

procedure TMenuSubMenuImagesTest.TestBuildRowsCarriesTheResolvedListAndWidth;
var
  rows: TTyMenuRowArray;
begin
  FSub.SubMenuImages := FList;
  FSub.SubMenuImagesWidth := 24;      // the 96-PPI width the LCL contract asks for
  rows := TyBuildMenuRows(FSub);
  AssertSame  ('list carried onto the row', FList, rows[0].LCLImages);
  AssertEquals('width carried onto the row', 24, rows[0].LCLImagesWidth);

  { GetImageList leaves its width OUT parameter untouched on the nil path, so a row with
    no list at all must still report 0 rather than whatever was on the stack. }
  FSub.SubMenuImages := nil;
  rows := TyBuildMenuRows(FSub);
  AssertTrue  ('no list resolved', rows[0].LCLImages = nil);
  AssertEquals('and no stale width with it', 0, rows[0].LCLImagesWidth);
end;

procedure TMenuSubMenuImagesTest.TestSubMenuImagesBeatsTheLibraryIconColumn;
var
  Img: TBGRABitmap;
begin
  { Documented precedence: an explicitly resolved LCL list wins over the library's own
    TTyVirtualImageList, because SubMenuImages is a deliberate per-submenu statement.
    (They cannot collide from the designer: TTyImagesMenu.Images shadows TMenu.Images.) }
  FView.Images := FTyImages;          // GREEN
  FSub.SubMenuImages := FList;        // RED
  FView.SetRows(TyBuildMenuRows(FSub));
  Img := Render(ViewW, ViewH);
  try
    AssertTrue ('the submenu''s own list is what gets drawn', CountInk(Img, 1) > 20);
    AssertEquals('and the library icon column stands down', 0, CountInk(Img, 0));
  finally
    Img.Free;
  end;
end;

procedure TMenuSubMenuImagesTest.TestWideIconsWidenTheSlotAndTheRow;
var
  narrowW, narrowH, wideW, wideH: Integer;
begin
  { The themed --menu-check-slot is 18px and the row is text-height. A 48px image list
    would paint straight over the caption and be clipped top and bottom, so the theme
    value is the FLOOR: the icon's own size pushes both out. }
  FSub.SubMenuImages := FList;
  FView.SetRows(TyBuildMenuRows(FSub));
  narrowW := FView.MeasureWidth(96);
  narrowH := FView.MeasureHeight(96);

  FSub.SubMenuImages := FWide;
  FView.SetRows(TyBuildMenuRows(FSub));
  wideW := FView.MeasureWidth(96);
  wideH := FView.MeasureHeight(96);

  AssertEquals('a 48px icon widens the left slot by exactly the extra 30px it needs',
    narrowW + 30, wideW);
  AssertTrue('...and the row grows tall enough to hold it',
    (wideH >= 48) and (wideH > narrowH));
end;

procedure TMenuSubMenuImagesTest.TestDisabledRowGetsTheGreyedIcon;
var
  Img: TBGRABitmap;
begin
  { The 5th argument of TScaledImageListResolution.Draw is AEnabled, not "greyed" -- and
    the same call has a TGraphicsDrawEffect overload, so the inverted sense compiles
    cleanly and simply draws every icon the wrong way round. An enabled row keeps its
    colour; a disabled one is greyed, which is what "unavailable" has to look like. }
  FSub.SubMenuImages := FList;                  // RED
  FView.SetRows(TyBuildMenuRows(FSub));
  Img := Render(ViewW, ViewH);
  try
    AssertTrue('an enabled row keeps its icon''s colour', CountInk(Img, 1) > 20);
  finally
    Img.Free;
  end;

  FSub.Items[0].Enabled := False;
  FView.SetRows(TyBuildMenuRows(FSub));
  Img := Render(ViewW, ViewH);
  try
    AssertEquals('a disabled row''s icon is greyed, so no red survives',
      0, CountInk(Img, 1));
  finally
    Img.Free;
  end;
end;

{ ---- TMenuIconLayoutTest (#713) ------------------------------------------- }

const
  { The slot begins at the view's 4 px and the row's 4 px of padding. }
  SlotX = 8;
  CheckSlot = 18;

procedure TMenuIconLayoutTest.SetUp;
var
  master: TBGRABitmap;
begin
  inherited SetUp;
  FList := MakeImageList(16, BGRA(255, 0, 0, 255));
  FWide := MakeImageList(48, BGRA(255, 0, 0, 255));
  FColl := TTyImageCollection.Create(FView);
  master := TBGRABitmap.Create(64, 64, BGRA(255, 0, 0, 255));
  try
    FColl.AddBitmap('ico', master);
  finally
    master.Free;
  end;
  FOwn := TTyVirtualImageList.Create(FView);
  FOwn.Collection := FColl;
  FOwn.Names.Text := 'ico';
end;

procedure TMenuIconLayoutTest.TearDown;
begin
  FMenu.Images := nil;
  FreeAndNil(FWide);
  FreeAndNil(FList);
  inherited TearDown;
end;

{ The fixture's look with ATokens in :root. }
procedure TMenuIconLayoutTest.Theme(const ATokens: string);
begin
  FCtl.LoadThemeCss(':root { ' + ATokens + ' }'
    + 'TyMenuView { background: #000000; color: #FFFFFF; padding: 4px; '
    + 'border-width: 0px; border-radius: 0px; }'
    + 'TyMenuPopup { background: #000000; border-radius: 0px; }'
    + 'TyMenuItem { background: alpha(#FFFFFF, 0); color: #FFFFFF; '
    + 'border-color: #FFFFFF; border-radius: 0px; padding: 4px; font-size: 12px; }');
end;

function TMenuIconLayoutTest.AddItem(AImageIndex: Integer): TMenuItem;
begin
  Result := TMenuItem.Create(FMenu);
  Result.Caption := 'Hlp';
  Result.GlyphShowMode := gsmAlways;
  Result.ImageIndex := AImageIndex;
  FMenu.Items.Add(Result);
end;

procedure TMenuIconLayoutTest.Show;
begin
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
end;

function TMenuIconLayoutTest.Picture(APPI, AScale: Integer): TBGRABitmap;
var
  bmp: TBitmap;
  w, h: Integer;
begin
  w := FView.MeasureWidth(APPI) + 20;
  h := FView.MeasureHeight(APPI);
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(w * AScale, h * AScale);
    bmp.Canvas.Brush.Color := clBlack;
    bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
    if AScale > 1 then TyForceDeviceScaleForTest(AScale, True, False);
    try
      FView.RenderTo(bmp.Canvas, Rect(0, 0, w, h), APPI);
    finally
      if AScale > 1 then TyForceDeviceScaleForTest(0, False);
    end;
    Result := TBGRABitmap.Create(bmp);
  finally
    bmp.Free;
  end;
end;

function TMenuIconLayoutTest.InkBox(ARow: Integer; AIcon: Boolean; APPI, AScale: Integer): TRect;
var
  img: TBGRABitmap;
  x, y: Integer;
  p: TBGRAPixel;
  hit: Boolean;
begin
  Result := Rect(MaxInt, MaxInt, -1, -1);
  img := Picture(APPI, AScale);
  try
    for y := FView.RowTop(ARow, APPI) * AScale
      to (FView.RowTop(ARow, APPI) + FView.RowHeight(ARow, APPI)) * AScale - 1 do
      for x := 0 to img.Width - 1 do
      begin
        p := img.GetPixel(x, y);
        { pure red only: the letters have coloured fringes where the text is smoothed so }
        if AIcon then hit := (p.red > 200) and (p.green < 30) and (p.blue < 30)
        else hit := (p.red > 60) and (Abs(p.red - p.green) < 30) and (Abs(p.red - p.blue) < 30);
        if not hit then Continue;
        if x < Result.Left then Result.Left := x;
        if y < Result.Top then Result.Top := y;
        if x + 1 > Result.Right then Result.Right := x + 1;
        if y + 1 > Result.Bottom then Result.Bottom := y + 1;
      end;
  finally
    img.Free;
  end;
  if Result.Right < 0 then
    Fail(Format('row %d: nothing of that colour was drawn', [ARow]));
  Result := Rect(Result.Left div AScale, Result.Top div AScale,
    Result.Right div AScale, Result.Bottom div AScale);
end;

function TMenuIconLayoutTest.CaptionX(ARow, APPI: Integer): Integer;
begin
  Result := InkBox(ARow, False, APPI).Left;
end;

procedure TMenuIconLayoutTest.AnIconStandsAGapBeforeTheCaption;
var
  bare: Integer;
begin
  AddItem;
  Show;
  bare := CaptionX(0);          // where the slot ends, and the letter's own left margin
  FMenu.Images := FList;
  FMenu.Items[0].ImageIndex := 0;
  Show;
  AssertEquals('the icon keeps its place in the slot', SlotX + 1, InkBox(0, True).Left);
  AssertEquals('and the caption moves on by the gap', bare + 4, CaptionX(0));
end;

procedure TMenuIconLayoutTest.AWideIconKeepsTheWholeGap;
var
  bare: Integer;
begin
  AddItem;
  Show;
  bare := CaptionX(0) - (SlotX + CheckSlot);
  FMenu.Images := FWide;
  FMenu.Items[0].ImageIndex := 0;
  Show;
  AssertEquals('the icon fills the slot it widened', SlotX + 48, InkBox(0, True).Right);
  AssertEquals('and the caption still stands the gap away', SlotX + 48 + 4 + bare, CaptionX(0));
end;

procedure TMenuIconLayoutTest.TheThemeSetsTheGap;
var
  bare: Integer;
begin
  FMenu.Images := FList;
  AddItem(0);
  Theme('--menu-icon-gap: 0px;');
  Show;
  bare := CaptionX(0);
  Theme('--menu-icon-gap: 11px;');
  Show;
  AssertEquals('as wide as the theme says', bare + 11, CaptionX(0));
  Theme('--menu-icon-gap: -5px;');
  Show;
  AssertEquals('less than none is none', bare, CaptionX(0));
end;

procedure TMenuIconLayoutTest.TheGapIsPartOfTheMenusWidth;
var
  bare: Integer;
begin
  FMenu.Images := FList;
  AddItem(0);
  Theme('--menu-icon-gap: 0px;');
  Show;
  bare := FView.MeasureWidth(96);
  Theme('--menu-icon-gap: 11px;');
  Show;
  AssertEquals('wider by the gap, so no caption is cut', bare + 11, FView.MeasureWidth(96));
end;

{ Every kind of row a menu without icons has. As text, so that a difference can be shown. }
function TMenuIconLayoutTest.Pictures(AItems: Boolean): string;
var
  img: TBGRABitmap;
  it: TMenuItem;
  ms: TStringStream;
begin
  if AItems then
  begin
    AddItem.Checked := True;
    it := AddItem; it.Checked := True; it.RadioItem := True;
    AddItem.ShowAlwaysCheckable := True;
    AddItem.ShortCut := ShortCut(VK_S, [ssCtrl]);
    AddItem.Add(TMenuItem.Create(FMenu));
    AddItem.Enabled := False;
    it := AddItem; it.Caption := '-';
    AddItem(7);                      // an index nothing answers to
  end;
  Show;
  img := Picture;
  ms := TStringStream.Create('');
  try
    ms.WriteBuffer(img.Data^, img.NbPixels * SizeOf(TBGRAPixel));
    Result := Format('%dx%d ', [img.Width, img.Height]) + ms.DataString;
  finally
    ms.Free;
    img.Free;
  end;
end;

procedure TMenuIconLayoutTest.AMenuWithoutIconsIsTheSamePictureWhateverTheTokens;
var
  before, after: string;
begin
  Theme('--menu-icon-gap: 0px;');
  before := Pictures(True);
  Theme('');
  after := Pictures(False);
  AssertTrue('the default gap moves nothing', before = after);
  Theme('--menu-icon-gap: 25px; --menu-icon-size: 40px;');
  after := Pictures(False);
  AssertTrue('nor does any other', before = after);
end;

procedure TMenuIconLayoutTest.TheCaptionsOfOneMenuStayInLine;
begin
  FMenu.Images := FWide;
  AddItem(0);
  AddItem;
  AddItem.Checked := True;
  AddItem.ShowAlwaysCheckable := True;
  Show;
  AssertEquals('an item without an icon', CaptionX(0), CaptionX(1));
  { a check mark and an empty box are drawn in the caption's colour: compare the ends }
  AssertEquals('a checked one', InkBox(0, False).Right, InkBox(2, False).Right);
  AssertEquals('one that can be checked', InkBox(0, False).Right, InkBox(3, False).Right);
end;

procedure TMenuIconLayoutTest.AnIconThatIsNotShownBringsNoGap;
var
  bare: Integer;
begin
  AddItem;
  Show;
  bare := CaptionX(0);
  FMenu.Images := FList;
  FMenu.Items[0].ImageIndex := 5;
  Show;
  AssertEquals('an index past the end of the list', bare, CaptionX(0));
  FMenu.Items[0].ImageIndex := 0;
  FMenu.Items[0].GlyphShowMode := gsmNever;
  Show;
  AssertEquals('an item that shows no icon', bare, CaptionX(0));
end;

{ An item that can be ticked shows its box, or its tick, where the icon would be. }
procedure TMenuIconLayoutTest.AnItemThatShowsABoxInsteadOfItsIconBringsNoGap;
var
  bare, w: Integer;
begin
  AddItem;
  Show;
  bare := CaptionX(0);
  w := FView.MeasureWidth(96);
  AddItem(0).AutoCheck := True;
  AddItem(0).ShowAlwaysCheckable := True;
  FMenu.Images := FOwn;
  Theme('--menu-icon-size: 32px;');
  Show;
  AssertEquals('no icon is drawn, so no gap', bare, CaptionX(0));
  AssertEquals('nor room for one', w, FView.MeasureWidth(96));
  AddItem(0);
  Theme('');
  Show;
  AssertEquals('with one that is drawn: the gap', bare + 4, CaptionX(0));
end;

{ Ticking an item must not move the captions. }
procedure TMenuIconLayoutTest.TheGapStaysWhenTheItemWithTheIconIsChecked;
var
  x: Integer;
begin
  FMenu.Images := FList;
  AddItem(0);
  AddItem;
  Show;
  x := CaptionX(1);
  FMenu.Items[0].Checked := True;
  Show;
  AssertEquals('the item under it stays where it was', x, CaptionX(1));
end;

procedure TMenuIconLayoutTest.RightToLeftItIsTheMirrorImage;
var
  bare, w: Integer;
  icon: TRect;
begin
  FView.BiDiMode := bdRightToLeft;
  FMenu.Images := FWide;
  AddItem(0);
  Theme('--menu-icon-gap: 0px;');
  Show;
  bare := InkBox(0, True).Left - InkBox(0, False).Right;
  Theme('--menu-icon-gap: 9px;');
  Show;
  w := FView.MeasureWidth(96) + 20;
  icon := InkBox(0, True);
  AssertEquals('the icon is at the right', w - SlotX, icon.Right);
  AssertEquals('and the caption ends the gap before it', bare + 9,
    icon.Left - InkBox(0, False).Right);
end;

procedure TMenuIconLayoutTest.TheGapScalesWithTheDpi;
var
  bare: Integer;
begin
  FMenu.Images := FList;
  AddItem(0);
  Theme('--menu-icon-gap: 0px;');
  Show;
  bare := CaptionX(0, 144);
  Theme('');
  Show;
  AssertEquals('four at 150%', bare + 6, CaptionX(0, 144));
end;

procedure TMenuIconLayoutTest.ModernDensityHasAWiderGap;
var
  c: TTyStyleController;
begin
  c := TTyStyleController.Create(nil);
  try
    AssertEquals('classic', TyMenuIconGapDef, c.Metric(TyMenuIconGapVar, -1));
    c.Density := tdModern;
    AssertEquals('modern', 6, c.Metric(TyMenuIconGapVar, -1));
    AssertEquals('and no size of its own', 0, c.Metric(TyMenuIconSizeVar, -1));
  finally
    c.Free;
  end;
end;

procedure TMenuIconLayoutTest.AThemesGlyphHasTheGapToo;
var
  g: TTyGlyphMenuItem;
  bare: Integer;
begin
  AddItem;
  g := TTyGlyphMenuItem.Create(FMenu);
  g.Caption := 'Hlp';
  g.GlyphShowMode := gsmAlways;
  g.GlyphKind := tgClose;
  FMenu.Items.Add(g);
  Theme('--menu-icon-gap: 0px;');
  Show;
  bare := CaptionX(0);
  Theme('--menu-icon-gap: 7px;');
  Show;
  AssertEquals('a window menu''s marks are icons', bare + 7, CaptionX(0));
end;

procedure TMenuIconLayoutTest.TheThemeSizesTheIconsOfAVirtualList;
var
  bare, natural: Integer;
  box: TRect;
begin
  AddItem;
  Show;
  bare := CaptionX(0) - (SlotX + CheckSlot);
  FMenu.Images := FOwn;
  FMenu.Items[0].ImageIndex := 0;
  Show;
  box := InkBox(0, True);
  AssertEquals('unset: the list''s own size', 16, box.Right - box.Left);
  natural := FView.RowHeight(0, 96);
  Theme('--menu-icon-size: 32px;');
  Show;
  box := InkBox(0, True);
  AssertEquals('as wide as the theme says', 32, box.Right - box.Left);
  AssertEquals('and as high', 32, box.Bottom - box.Top);
  AssertEquals('the slot is as wide, and the gap is kept', SlotX + 32 + 4 + bare, CaptionX(0));
  AssertTrue(Format('the row makes room (%d, was %d)', [FView.RowHeight(0, 96), natural]),
    (FView.RowHeight(0, 96) = 32) and (natural < 32));
end;

procedure TMenuIconLayoutTest.AnLCLListKeepsItsOwnSize;
var
  box: TRect;
begin
  Theme('--menu-icon-size: 32px;');
  FMenu.Images := FList;
  AddItem(0);
  Show;
  box := InkBox(0, True);
  AssertEquals('a list of fixed pictures is not stretched', 16, box.Right - box.Left);
  AssertTrue('nor is its row', FView.RowHeight(0, 96) < 32);
end;

procedure TMenuIconLayoutTest.AWidthSetOnTheMenuWinsOverTheTheme;
var
  box: TRect;
begin
  Theme('--menu-icon-size: 32px;');
  FMenu.Images := FOwn;
  FMenu.ImagesWidth := 24;
  AddItem(0);
  Show;
  box := InkBox(0, True);
  AssertEquals('ImagesWidth', 24, box.Right - box.Left);
end;

procedure TMenuIconLayoutTest.AWidthSetForASubmenuWinsOverTheTheme;
var
  top, leaf: TMenuItem;
  box: TRect;
begin
  Theme('--menu-icon-size: 32px;');
  top := AddItem;
  leaf := TMenuItem.Create(FMenu);
  leaf.Caption := 'Hlp';
  leaf.GlyphShowMode := gsmAlways;
  leaf.ImageIndex := 0;
  top.Add(leaf);
  top.SubMenuImages := FOwn;
  FView.SetRows(TyBuildMenuRows(top));
  box := InkBox(0, True);
  AssertEquals('setup: the theme''s without one', 32, box.Right - box.Left);
  top.SubMenuImagesWidth := 20;
  FView.SetRows(TyBuildMenuRows(top));
  box := InkBox(0, True);
  AssertEquals('SubMenuImagesWidth', 20, box.Right - box.Left);
end;

procedure TMenuIconLayoutTest.TheThemeSizesTheIconsOfAnImagesMenu;
var
  box: TRect;
begin
  FView.Images := FOwn;             // what TTyImagesMenu hands its view
  AddItem(0);
  Show;
  box := InkBox(0, True);
  AssertEquals('unset: the slot less a pixel on either side', CheckSlot - 2, box.Right - box.Left);
  Theme('--menu-icon-size: 32px;');
  Show;
  box := InkBox(0, True);
  AssertEquals('as wide as the theme says', 32, box.Right - box.Left);
  AssertEquals('in a slot as wide', SlotX, box.Left);
  AssertEquals('in a row as high', 32, FView.RowHeight(0, 96));
  Theme('--menu-icon-size: 10px;');
  Show;
  box := InkBox(0, True);
  AssertEquals('smaller than the slot too', 10, box.Right - box.Left);
  AssertEquals('in the middle of it', SlotX + 4, box.Left);
end;

procedure TMenuIconLayoutTest.AnImagesMenuKeepsAnLCLListsSize;
var
  box: TRect;
begin
  FView.Images := FList;
  AddItem(0);
  Show;
  box := InkBox(0, True);
  Theme('--menu-icon-size: 32px;');
  Show;
  AssertEquals('as without the token', box.Right - box.Left,
    InkBox(0, True).Right - InkBox(0, True).Left);
  AssertTrue('the row too', FView.RowHeight(0, 96) < 32);
end;

procedure TMenuIconLayoutTest.AWidthSetOnAnImagesMenuWinsToo;
var
  box: TRect;
begin
  FView.Images := FOwn;
  FMenu.ImagesWidth := 24;
  AddItem(0);
  Theme('--menu-icon-size: 32px;');
  Show;
  box := InkBox(0, True);
  AssertEquals('ImagesWidth', 24, box.Right - box.Left);
end;

{ ImagesWidth is a property of every menu; the images of a TTyImagesMenu did not follow it. }
procedure TMenuIconLayoutTest.AWidthSetOnAnImagesMenuNeedsNoToken;
var
  before, box: TRect;
  h: Integer;
begin
  AssertEquals('setup: not set', 0, FMenu.ImagesWidth);
  FView.Images := FOwn;
  AddItem(0);
  Show;
  before := InkBox(0, True);
  h := FView.RowHeight(0, 96);
  FMenu.ImagesWidth := 24;
  Show;
  box := InkBox(0, True);
  AssertEquals('as wide as it says', 24, box.Right - box.Left);
  AssertEquals('in a slot as wide', SlotX, box.Left);
  AssertEquals('in a row as high', 24, FView.RowHeight(0, 96));
  FView.Font.PixelsPerInch := 144;
  Show;
  box := InkBox(0, True, 144);
  AssertEquals('at 150%', 36, box.Right - box.Left);
  FView.Font.PixelsPerInch := 96;
  FView.Images := FList;
  Show;
  box := InkBox(0, True);
  AssertEquals('an LCL list gives it too', 24, box.Right - box.Left);
  FMenu.ImagesWidth := 0;
  FView.Images := FOwn;
  Show;
  AssertTrue('taken away: as before', EqualRect(before, InkBox(0, True)));
  AssertEquals('the row too', h, FView.RowHeight(0, 96));
end;

{ 0, the default, asks for nothing: the images of the menu itself have never made its slot or
  its rows larger, whatever size an LCL list has. }
procedure TMenuIconLayoutTest.WithoutAWidthAnImagesMenuMeasuresAsBefore;
var
  large: TCustomImageList;
  w, h: Integer;
begin
  large := MakeImageList(32, BGRA(255, 0, 0, 255));
  try
    FView.Images := FList;
    AddItem(0);
    Show;
    w := FView.MeasureWidth(96);
    h := FView.MeasureHeight(96);
    FView.Images := large;
    Show;
    AssertEquals('as wide', w, FView.MeasureWidth(96));
    AssertEquals('as high', h, FView.MeasureHeight(96));
    FMenu.ImagesWidth := 32;
    Show;
    AssertTrue('and with one it does', FView.MeasureWidth(96) > w);
    AssertEquals('the row too', 32, FView.RowHeight(0, 96));
  finally
    FView.Images := nil;
    large.Free;
  end;
end;

procedure TMenuIconLayoutTest.ImagesGivenAfterTheRowsWereMeasuredCount;
var
  w: Integer;
begin
  AddItem(0);
  Show;
  w := FView.MeasureWidth(96);
  FView.Images := FOwn;
  AssertEquals('the icons bring the gap', w + 4, FView.MeasureWidth(96));
end;

procedure TMenuIconLayoutTest.TheThemeSizesAThemesGlyph;
var
  g: TTyGlyphMenuItem;
  small, large: Integer;

  { how wide the mark comes out: the ink of the row left of its caption }
  function MarkWidth: Integer;
  var
    img: TBGRABitmap;
    x, y, x0, x1: Integer;
  begin
    x0 := MaxInt; x1 := -1;
    img := Picture;
    try
      for y := 0 to img.Height - 1 do
        for x := 0 to InkBox(1, False).Left - 1 do
          if img.GetPixel(x, y).red > 60 then
          begin
            if x < x0 then x0 := x;
            if x > x1 then x1 := x;
          end;
    finally
      img.Free;
    end;
    Result := x1 - x0 + 1;
  end;

begin
  g := TTyGlyphMenuItem.Create(FMenu);
  g.Caption := 'Hlp';
  g.GlyphShowMode := gsmAlways;
  g.GlyphKind := tgClose;
  FMenu.Items.Add(g);
  AddItem;
  Theme('');
  Show;
  small := MarkWidth;
  Theme('--menu-icon-size: 32px;');
  Show;
  large := MarkWidth;
  AssertTrue(Format('twice the size (%d, was %d)', [large, small]), large > small + 10);
  AssertEquals('and the row makes room', 32, FView.RowHeight(0, 96));
  Theme('--menu-icon-size: 10px;');
  Show;
  large := MarkWidth;
  AssertTrue(Format('smaller than the slot too (%d, was %d)', [large, small]), large < small);
end;

procedure TMenuIconLayoutTest.TheIconSizeScalesWithTheDpi;
var
  box: TRect;
begin
  Theme('--menu-icon-size: 24px;');
  FMenu.Images := FOwn;
  AddItem(0);
  Show;
  box := InkBox(0, True, 144);
  AssertEquals('the menu''s own list', 36, box.Right - box.Left);
  FMenu.Images := nil;
  FView.Images := FOwn;
  Show;
  box := InkBox(0, True, 144);
  AssertEquals('an images menu''s', 36, box.Right - box.Left);
end;

{ A disabled icon of a virtual list goes another way through the paint. }
procedure TMenuIconLayoutTest.ADisabledIconHasTheSameSize;
var
  box: TRect;
  img: TBGRABitmap;
  x, y, x0, x1: Integer;
begin
  Theme('--menu-icon-size: 32px;');
  FMenu.Images := FOwn;
  AddItem(0).Enabled := False;
  FMenu.Items[0].Caption := '';
  Show;
  box := Rect(0, 0, 0, 0);
  x0 := MaxInt; x1 := -1;
  img := Picture;
  try
    for y := 0 to img.Height - 1 do
      for x := 0 to img.Width - 1 do
        if img.GetPixel(x, y).red > 40 then
        begin
          if x < x0 then x0 := x;
          if x > x1 then x1 := x;
        end;
  finally
    img.Free;
  end;
  box.Left := x0; box.Right := x1 + 1;
  AssertEquals('as wide as an enabled one', 32, box.Right - box.Left);
  AssertEquals('at the same place', SlotX, box.Left);
end;

procedure TMenuIconLayoutTest.AtADeviceScaleTheIconIsAsLarge;
var
  box: TRect;
begin
  Theme('--menu-icon-size: 32px;');
  FMenu.Images := FOwn;
  AddItem(0);
  Show;
  box := InkBox(0, True, 96, 2);
  AssertEquals('at two pixels a unit', 32, box.Right - box.Left);
  AssertEquals('at its place', SlotX, box.Left);
end;

procedure TMenuIconLayoutTest.AMenuBarsDropDownHasBoth;
var
  main: TMainMenu;
  bar: TTyMenuBar;
  top, leaf: TMenuItem;
  view: TTyMenuView;
  bare: Integer;
begin
  main := TMainMenu.Create(nil);
  bar := TTyMenuBar.Create(nil);
  try
    bar.Controller := FCtl;
    top := TMenuItem.Create(main);
    top.Caption := 'File';
    main.Items.Add(top);
    leaf := TMenuItem.Create(main);
    leaf.Caption := 'Hlp';
    leaf.GlyphShowMode := gsmAlways;
    leaf.ImageIndex := 0;
    top.Add(leaf);
    main.Images := FOwn;
    bar.Menu := main;
    Theme('--menu-icon-gap: 0px;');
    bar.OpenTopForTest(0);
    AssertTrue('setup: a drop-down', bar.PopupForTest <> nil);
    view := bar.PopupForTest.ViewForTest;
    bare := TMenuViewProbe(view).MeasureWidth(96);
    Theme('--menu-icon-gap: 9px; --menu-icon-size: 30px;');
    AssertEquals('the gap and the wider slot', bare + 9 + (30 - CheckSlot),
      TMenuViewProbe(view).MeasureWidth(96));
  finally
    bar.Free;
    main.Free;
  end;
end;

type
  TPopupCrack = class(TTyMenuPopup);   { reach ChildForTest }

procedure TMenuIconLayoutTest.ASubmenuOfAPopupMenuHasBoth;
var
  pm: TTyImagesMenu;
  top, leaf: TMenuItem;
  view: TTyMenuView;
  bare, bareTop: Integer;
begin
  pm := TTyImagesMenu.Create(nil);
  try
    pm.Controller := FCtl;
    pm.Images := FOwn;
    top := TMenuItem.Create(pm);
    top.Caption := 'More';
    pm.Items.Add(top);
    leaf := TMenuItem.Create(pm);
    leaf.Caption := 'Hlp';
    leaf.GlyphShowMode := gsmAlways;
    leaf.ImageIndex := 0;
    top.Add(leaf);
    Theme('--menu-icon-gap: 0px;');
    bareTop := TMenuViewProbe(pm.RendererForTest.ViewForTest).MeasureWidth(96);
    pm.ActivateRowForTest(0);
    AssertTrue('setup: the submenu', TPopupCrack(pm.RendererForTest).ChildForTest <> nil);
    view := TPopupCrack(pm.RendererForTest).ChildForTest.ViewForTest;
    bare := TMenuViewProbe(view).MeasureWidth(96);
    Theme('--menu-icon-gap: 9px; --menu-icon-size: 30px;');
    AssertEquals('the gap and the wider slot', bare + 9 + (30 - CheckSlot),
      TMenuViewProbe(view).MeasureWidth(96));
    AssertEquals('the level above shows no icon and stays as it was', bareTop,
      TMenuViewProbe(pm.RendererForTest.ViewForTest).MeasureWidth(96));
  finally
    pm.Free;
  end;
end;

{ ---- TMenuTrackButtonTest ------------------------------------------------ }

procedure TMenuTrackButtonTest.HandleActivate(Sender: TObject; AIndex: Integer);
begin
  FActivated := AIndex;
end;

procedure TMenuTrackButtonTest.OneRow;
var
  it: TMenuItem;
begin
  it := TMenuItem.Create(FMenu);
  it.Caption := 'Refresh';
  FMenu.Items.Add(it);
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
  FView.OnActivateRow := @HandleActivate;
  FActivated := -1;
end;

procedure TMenuTrackButtonTest.TestRightButtonActivatesByDefault;
begin
  // tbRightButton is the LCL default and means what TPM_RIGHTBUTTON means on Win32:
  // BOTH buttons select. Press-right / drag / release-on-a-row is how a right-click
  // menu is normally driven, and it did nothing at all.
  OneRow;
  AssertEquals('the default is tbRightButton', Ord(tbRightButton), Ord(FView.TrackButton));
  AssertTrue('both buttons select under tbRightButton', FView.ActivatesOn(mbRight));
  FView.SimulateMouseUp(mbRight, FView.RowTop(0, 96) + 2);
  AssertEquals('the right button activates the row under it', 0, FActivated);
end;

procedure TMenuTrackButtonTest.TestLeftButtonOnlyUnderTbLeftButton;
begin
  // tbLeftButton is the narrower claim: left only. That is the whole content of the
  // property, so it has to actually turn the right button off.
  OneRow;
  FView.TrackButton := tbLeftButton;
  AssertTrue ('the left button always selects', FView.ActivatesOn(mbLeft));
  AssertFalse('the right button does not, under tbLeftButton', FView.ActivatesOn(mbRight));
  FView.SimulateMouseUp(mbRight, FView.RowTop(0, 96) + 2);
  AssertEquals('a right release must not activate anything', -1, FActivated);
  // ...while the left path (TControl.Click) is untouched by either setting.
  FView.SetHighlight(0);
  FView.Click;
  AssertEquals('the left button still activates', 0, FActivated);
end;

procedure TMenuTrackButtonTest.TestTrackButtonReachesTheRendererView;
var
  pm: TTyPopupMenu;
begin
  // The property lives on TPopupMenu and the decision lives in the view: pin the wiring
  // between them, not merely that the field was stored.
  pm := TTyPopupMenu.Create(nil);
  try
    pm.Controller := FCtl;
    AssertEquals('TTyPopupMenu starts at the LCL default',
      Ord(tbRightButton), Ord(pm.RendererForTest.ViewForTest.TrackButton));
    pm.TrackButton := tbLeftButton;
    AssertEquals('setting it on the menu reaches the view that reads it',
      Ord(tbLeftButton), Ord(pm.RendererForTest.ViewForTest.TrackButton));
  finally
    pm.Free;
  end;
end;

{ ---- TMenuOwnerDrawTest -------------------------------------------------- }

procedure TMenuOwnerDrawTest.HandleDrawItem(Sender: TObject; ACanvas: TCanvas;
  ARect: TRect; AState: TOwnerDrawState);
begin
  Inc(FDrawCalls);
  FLastState := AState;
  FLastRect := ARect;
  { A narrow GREEN marker at the row's right edge, NOT a full fill: the caption would
    be hidden under a full fill whether or not the default content was suppressed, so
    the left of the row is deliberately left for the white-ink probe to inspect. }
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := clLime;
  ACanvas.FillRect(Rect(ARect.Right - 12, ARect.Top, ARect.Right, ARect.Bottom));
end;

procedure TMenuOwnerDrawTest.HandleMeasureItem(Sender: TObject; ACanvas: TCanvas;
  var AWidth, AHeight: Integer);
begin
  Inc(FMeasureCalls);
  AHeight := FMeasureHeight;
end;

function TMenuOwnerDrawTest.ThreeRows: TMenuItem;
var
  i: Integer;
  it: TMenuItem;
begin
  Result := nil;
  for i := 0 to 2 do
  begin
    it := TMenuItem.Create(FMenu);
    it.Caption := 'Row' + IntToStr(i);
    FMenu.Items.Add(it);
    if i = 1 then Result := it;
  end;
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
end;

procedure TMenuOwnerDrawTest.TestOwnerDrawPaintsTheRowAndSuppressesTheDefaultContent;
var
  mid: TMenuItem;
  Img: TBGRABitmap;
begin
  mid := ThreeRows;
  mid.OnDrawItem := @HandleDrawItem;
  FView.OwnerDraw := True;
  FView.SetRows(TyBuildMenuRows(FMenu.Items));   // re-snapshot with the handler attached
  FDrawCalls := 0;
  Img := Render(ViewW, ViewH);
  try
    AssertEquals('the handler ran once, for the one row that has it', 1, FDrawCalls);
    AssertTrue('and its pixels are on the canvas', CountInk(Img, 0) > 50);
    // The row is the app's now: OUR caption must not still be under the handler's work.
    AssertEquals('the default row content is suppressed where the app draws', 0,
      CountCaptionInkInBand(Img, FView.RowTop(1, 96), FView.RowTop(1, 96)
        + FView.RowHeight(1, 96), ViewW - 12));
    // ...and only that row: a sibling without a handler keeps its ordinary caption.
    AssertTrue('a row with no handler is untouched',
      CountCaptionInkInBand(Img, FView.RowTop(0, 96), FView.RowTop(0, 96)
        + FView.RowHeight(0, 96), ViewW - 12) > 0);
  finally
    Img.Free;
  end;
end;

procedure TMenuOwnerDrawTest.TestNothingHappensWhileOwnerDrawIsOff;
var
  mid: TMenuItem;
  Img: TBGRABitmap;
begin
  // OwnerDraw is the gate. An OnDrawItem left on an item must not silently take over
  // the row -- that is what "default False" promises.
  mid := ThreeRows;
  mid.OnDrawItem := @HandleDrawItem;
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
  FDrawCalls := 0;
  Img := Render(ViewW, ViewH);
  try
    AssertEquals('OnDrawItem is not called while OwnerDraw is False', 0, FDrawCalls);
    AssertEquals('...and nothing of it is painted', 0, CountInk(Img, 0));
  finally
    Img.Free;
  end;
end;

procedure TMenuOwnerDrawTest.TestMenuLevelHandlerCoversItemsWithoutOne;
var
  Img: TBGRABitmap;
begin
  // TMenuItem.DoDrawItem falls back to the parent MENU's handler, which is how one
  // handler owner-draws a whole menu. Honouring only per-item handlers would leave
  // TMenu.OnDrawItem as the next dead property.
  ThreeRows;
  FMenu.OnDrawItem := @HandleDrawItem;   // on the menu, on no item
  FView.OwnerDraw := True;
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
  FDrawCalls := 0;
  Img := Render(ViewW, ViewH);
  try
    AssertEquals('one menu-level handler covers every row', 3, FDrawCalls);
    AssertTrue('and paints them', CountInk(Img, 0) > 50);
  finally
    Img.Free;
  end;
end;

procedure TMenuOwnerDrawTest.TestDrawRectIsTheRowAndStateReportsSelected;
var
  mid: TMenuItem;
  Img: TBGRABitmap;
begin
  mid := ThreeRows;
  mid.OnDrawItem := @HandleDrawItem;
  FView.OwnerDraw := True;
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
  FView.SetHighlight(1);
  Img := Render(ViewW, ViewH);
  try
    AssertEquals('the handler is given its own row''s top',
      FView.RowTop(1, 96), FLastRect.Top);
    AssertEquals('...and its own row''s height',
      FView.RowHeight(1, 96), FLastRect.Bottom - FLastRect.Top);
    AssertTrue('a highlighted row is reported odSelected', odSelected in FLastState);
    { The themed background goes down first so a handler that only writes text still
      lands on the right highlight -- and the handler has to be told, or it will paint
      one of its own over ours. }
    AssertTrue('and odBackgroundPainted says the background is already there',
      odBackgroundPainted in FLastState);
  finally
    Img.Free;
  end;
end;

procedure TMenuOwnerDrawTest.TestStateReportsDisabledAndCheckedAndDefault;
var
  mid: TMenuItem;
  Img: TBGRABitmap;
begin
  mid := ThreeRows;
  mid.OnDrawItem := @HandleDrawItem;
  mid.Enabled := False;
  mid.Checked := True;
  mid.Default := True;
  FView.OwnerDraw := True;
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
  Img := Render(ViewW, ViewH);
  try
    // Everything the default renderer would have expressed in pixels, handed over as flags.
    AssertTrue('disabled', odDisabled in FLastState);
    AssertTrue('greyed travels with disabled', odGrayed in FLastState);
    AssertTrue('checked', odChecked in FLastState);
    AssertTrue('default item', odDefault in FLastState);
    AssertFalse('a disabled row is never reported selected', odSelected in FLastState);
  finally
    Img.Free;
  end;
end;

procedure TMenuOwnerDrawTest.TestMeasureItemSetsTheRowHeight;
var
  defaultH: Integer;
begin
  ThreeRows;
  defaultH := FView.RowHeight(0, 96);
  FMenu.OnMeasureItem := @HandleMeasureItem;
  FMeasureHeight := defaultH + 25;
  FView.OwnerDraw := True;
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
  AssertEquals('OnMeasureItem decides the row height', defaultH + 25, FView.RowHeight(1, 96));
  AssertEquals('and the rows stack on the measured height, not the themed one',
    FView.RowTop(0, 96) + defaultH + 25, FView.RowTop(1, 96));
  AssertTrue('so the popup is measured tall enough to hold them',
    FView.MeasureHeight(96) >= 3 * (defaultH + 25));
end;

procedure TMenuOwnerDrawTest.TestMeasuredRowsStillHitTestWhereTheyPaint;
var
  defaultH: Integer;
begin
  // A menu that paints rows at one height and hit-tests them at another activates the
  // wrong command, which is worse than not honouring OnMeasureItem at all.
  ThreeRows;
  defaultH := FView.RowHeight(0, 96);
  FMenu.OnMeasureItem := @HandleMeasureItem;
  FMeasureHeight := defaultH + 25;
  FView.OwnerDraw := True;
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
  AssertEquals('top of row 2 hits row 2', 2, FView.RowAtY(FView.RowTop(2, 96), 96));
  AssertEquals('bottom of row 2 hits row 2',
    2, FView.RowAtY(FView.RowTop(2, 96) + defaultH + 24, 96));
  AssertEquals('one past it hits nothing',
    -1, FView.RowAtY(FView.RowTop(2, 96) + defaultH + 25, 96));
end;

procedure TMenuOwnerDrawTest.TestMeasureItemIgnoredWhileOwnerDrawIsOff;
var
  defaultH: Integer;
begin
  ThreeRows;
  defaultH := FView.RowHeight(0, 96);
  FMenu.OnMeasureItem := @HandleMeasureItem;
  FMeasureHeight := defaultH + 25;
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
  FMeasureCalls := 0;
  AssertEquals('the themed height stands while OwnerDraw is False',
    defaultH, FView.RowHeight(1, 96));
  AssertEquals('and the handler is never asked', 0, FMeasureCalls);
end;

procedure TMenuOwnerDrawTest.TestMeasureItemIsAskedOncePerRow;
begin
  { RowTop walks every earlier row, so an un-memoised measure would call the app's
    handler O(n^2) times per layout -- on every mouse move. }
  ThreeRows;
  FMenu.OnMeasureItem := @HandleMeasureItem;
  FMeasureHeight := 30;
  FView.OwnerDraw := True;
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
  FMeasureCalls := 0;
  FView.MeasureHeight(96);
  FView.RowTop(2, 96);
  FView.RowAtY(50, 96);
  AssertEquals('three rows, three measure calls, however often geometry is asked',
    3, FMeasureCalls);
end;

procedure TMenuOwnerDrawTest.TestOwnerDrawReachesTheRendererView;
var
  pm: TTyPopupMenu;
begin
  pm := TTyPopupMenu.Create(nil);
  try
    pm.Controller := FCtl;
    AssertFalse('TTyPopupMenu starts at the LCL default (False)',
      pm.RendererForTest.ViewForTest.OwnerDraw);
    pm.OwnerDraw := True;
    AssertTrue('setting it on the menu reaches the view that reads it',
      pm.RendererForTest.ViewForTest.OwnerDraw);
  finally
    pm.Free;
  end;
end;

procedure TMenuOwnerDrawTest.TestOwnerDrawReachesAMenuBarDropdown;
var
  bar: TTyMenuBar;
  mm: TMainMenu;
  top, leaf: TMenuItem;
begin
  { A TMainMenu publishes the very same owner-draw protocol, and its dropdown is rendered
    by the very same view. Honouring it only in context menus would leave the property
    half-dead in the other half of the library. }
  mm := TMainMenu.Create(nil);
  bar := TTyMenuBar.Create(nil);
  try
    top := TMenuItem.Create(mm); top.Caption := 'File'; mm.Items.Add(top);
    leaf := TMenuItem.Create(mm); leaf.Caption := 'Open'; top.Add(leaf);
    mm.OwnerDraw := True;
    bar.Controller := FCtl;
    bar.Menu := mm;
    bar.OpenTopForTest(0);   // the single door into a top item (click / hover / Alt)
    AssertTrue('the bar built a dropdown host', bar.PopupForTest <> nil);
    AssertTrue('the main menu''s OwnerDraw reaches the dropdown''s view',
      bar.PopupForTest.ViewForTest.OwnerDraw);
  finally
    bar.Free;
    mm.Free;
  end;
end;

{ The shape that catches a canvas whose cached state no longer describes its DC: the SAME
  pen colour and the SAME ink on every call. An LCL TCanvas only re-selects an object when
  one of its properties actually CHANGES, so from the second row on nothing is re-selected
  and the stroke lands with whatever object the DC is currently holding.

  Brush + FillRect is deliberately NOT used -- LCL hands FillRect the brush handle
  explicitly, so it is the one primitive this defect cannot bite, and a guard written
  around it passes against the broken code. (TestOwnerDrawPaintsTheRowAndSuppressesThe-
  DefaultContent above is exactly that shape, which is why it never saw any of this.)

  The strokes run along the row's own top and bottom edges, never across it: the four
  corner pixels are what gets probed, because a probe in the middle of a row survives any
  drift that leaves SOME of the row green. }
procedure TMenuOwnerDrawTest.HandleDrawItemSameStateEveryCall(Sender: TObject;
  ACanvas: TCanvas; ARect: TRect; AState: TOwnerDrawState);
const
  Probe = TColor($00C800);   // GREEN, identical on every call
begin
  Inc(FDrawCalls);
  if FProbeCount = Length(FProbeRect) then
    SetLength(FProbeRect, Length(FProbeRect) + 8);
  FProbeRect[FProbeCount] := ARect;
  Inc(FProbeCount);

  ACanvas.Pen.Color   := Probe;
  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Color  := Probe;

  { LineTo stops one short of its end point, so these two strokes cover exactly the four
    corners: (Left,Top), (Right-1,Top), (Left,Bottom-1) and (Right-1,Bottom-1). }
  ACanvas.MoveTo(ARect.Left, ARect.Top);
  ACanvas.LineTo(ARect.Right, ARect.Top);
  ACanvas.MoveTo(ARect.Left, ARect.Bottom - 1);
  ACanvas.LineTo(ARect.Right, ARect.Bottom - 1);

  { The same question asked of the text path, which is what an owner-drawn caption
    actually rides on: after a text op the DC must hold the ink we asked for. LCL sets
    the DC's text colour inside the FONT selection, so a cached-valid font means
    SetTextColor is never reached and the ink is whatever the restore put back. }
  ACanvas.TextOut(ARect.Left + 2, ARect.Top + 2, 'x');
  if LCLIntf.GetTextColor(ACanvas.Handle) <> Probe then Inc(FStaleInkRows);
end;

{ Every owner-drawn row must ink with what ITS handler asked for. The view brackets each
  callback in a DC save/restore so one handler cannot leak its clip into the next; the
  restore has to be one the LCL canvas knows about, or the canvas goes on believing its
  Pen/Font are still selected into the DC while the restore has swapped them out -- and
  the second row onwards paints with the previous DC state instead of the app's.

  Non-vacuous by construction: the canvas's pen and ink are seeded RED and driven into the
  DC first, so a row that skips the re-select strokes red, not green.

  An icon row rides along on the same popup. Unlike the tree -- where an owner-drawn cell
  can never also collect an icon -- the menu's owner-draw gate is PER ITEM, so a row with
  no OnDrawItem keeps its ordinary icon and both post-EndPaint GDI passes are live at
  once. This is the case that makes the icon pass a neighbour of the callback pass. }
procedure TMenuOwnerDrawTest.TestOwnerDrawStateSurvivesEveryRow;
const
  SeedRed  = TColor($0000DC);   // BGR literal: pure red
  CanvasH  = 240;
var
  i, k, xr: Integer;
  it: TMenuItem;
  list: TCustomImageList;
  Bmp: TBitmap;
  Img: TBGRABitmap;
  R: TRect;

  procedure AssertGreenAt(const AWhere: string; x, y: Integer);
  var P: TBGRAPixel;
  begin
    P := Img.GetPixel(x, y);
    AssertTrue(Format('%s at (%d,%d) drew with the DC''s pen, not the handler''s ' +
      '(got R%d G%d B%d, seeded red)', [AWhere, x, y, P.red, P.green, P.blue]),
      (P.green > 160) and (P.red < 96) and (P.blue < 96));
  end;

begin
  { Rows 0-1 carry an LCL icon and NO handler; rows 2-4 are owner-drawn. Three callbacks
    is the point -- the defect starts at the second one. }
  list := MakeImageList(16, BGRA(0, 0, 255, 255));   // BLUE, distinct from seed and probe
  Bmp := TBitmap.Create;
  try
    FMenu.Images := list;
    for i := 0 to 4 do
    begin
      it := TMenuItem.Create(FMenu);
      it.Caption := 'Row' + IntToStr(i);
      if i < 2 then it.ImageIndex := 0
      else it.OnDrawItem := @HandleDrawItemSameStateEveryCall;
      FMenu.Items.Add(it);
    end;
    FView.OwnerDraw := True;
    FView.SetRows(TyBuildMenuRows(FMenu.Items));
    FDrawCalls := 0; FProbeCount := 0; FStaleInkRows := 0;

    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(ViewW, CanvasH);
    Bmp.Canvas.Brush.Style := bsSolid;
    Bmp.Canvas.Brush.Color := clWhite;
    Bmp.Canvas.FillRect(0, 0, ViewW, CanvasH);
    { Seed the canvas's PEN and INK red and drive BOTH into the DC, so "whatever the DC is
      currently holding" is a colour the handler never asks for. Off-surface, so the seed
      strokes themselves cannot be mistaken for a probe. }
    Bmp.Canvas.Pen.Color  := SeedRed;
    Bmp.Canvas.Font.Color := SeedRed;
    Bmp.Canvas.MoveTo(-8, -8);
    Bmp.Canvas.LineTo(-4, -8);
    Bmp.Canvas.TextOut(-40, -40, 'x');

    FView.RenderTo(Bmp.Canvas, Rect(0, 0, ViewW, CanvasH), 96);
    Img := TBGRABitmap.Create(Bmp);
    try
      AssertEquals('three rows were owner-drawn', 3, FDrawCalls);
      AssertTrue('...and the icon rows kept their own pass alive on the same popup',
        CountInk(Img, 2) > 50);

      for k := 0 to FProbeCount - 1 do
      begin
        R := FProbeRect[k];
        xr := Min(R.Right - 1, ViewW - 1);
        AssertTrue('the probed row has room to stroke', (R.Left < xr) and (R.Bottom - R.Top >= 4));
        AssertGreenAt(Format('row %d: top-left', [k]),     R.Left, R.Top);
        AssertGreenAt(Format('row %d: top-right', [k]),    xr,     R.Top);
        AssertGreenAt(Format('row %d: bottom-left', [k]),  R.Left, R.Bottom - 1);
        AssertGreenAt(Format('row %d: bottom-right', [k]), xr,     R.Bottom - 1);
      end;
      AssertEquals('every row inked with the colour its handler set', 0, FStaleInkRows);
    finally
      Img.Free;
    end;
  finally
    FMenu.Images := nil;
    Bmp.Free;
    list.Free;
  end;
end;

initialization
  RegisterTest(TMenuGlyphShowModeTest);
  RegisterTest(TMenuThemeGlyphTest);
  RegisterTest(TMenuSubMenuImagesTest);
  RegisterTest(TMenuIconLayoutTest);
  RegisterTest(TMenuTrackButtonTest);
  RegisterTest(TMenuOwnerDrawTest);
end.
