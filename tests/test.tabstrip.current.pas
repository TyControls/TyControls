unit test.tabstrip.current;
{$mode objfpc}{$H+}

{ #794. How the current tab stands out: the line along one of its edges (--tab-line-size,
  --tab-line-color, --tab-line-edge) and, in the built-in themes, its background and text. }

interface

uses
  Classes, SysUtils, Types, Math, Controls, Forms, Graphics, ComCtrls, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Css.Values, tyControls.StyleModel, tyControls.Controller,
  tyControls.BuiltinThemes, tyControls.TabStrip, tyControls.TabSet, tyControls.PageControl,
  tyControls.Ribbon, tyControls.Panel, tyControls.Form;

type
  { Red is the line and nothing else; a resting tab is white like the strip, the tab under the
    pointer aqua, the current one yellow. }
  TTabLineTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    FStrip: TTyTabSet;
    FTarget: TTyCustomTabStrip;
    FInkCap: Integer;             // the tab OnGetTabState colours, -1 = none
    FPreview: Boolean;
    FDefaultDraw: Boolean;
    procedure Theme(const ARoot: string = ''; const AMore: string = '');
    procedure StateOf(Sender: TObject; AIndex: Integer; var AState: TTyTabState);
    procedure DrawNothing(Sender: TObject; ACanvas: TCanvas; AIndex: Integer; ARect: TRect;
      AState: TTyTabDrawState);
    procedure DrawTheStripsOwn(Sender: TObject; ACanvas: TCanvas; AIndex: Integer; ARect: TRect;
      AState: TTyTabDrawState);
    procedure DrawContent(Sender: TObject; ACanvas: TCanvas; AIndex: Integer; ARect: TRect;
      AState: TTyTabDrawState; var DefaultDraw: Boolean);
    function Shot: TBGRABitmap;
    function Edges(AIndex: Integer = -1): string;
    function Ground(ADx: Integer = 4): TBGRAPixel;
    function InkIn(AIndex: Integer; const AInk: TBGRAPixel): Boolean;
    function TitleBar: TTyTitleBar;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TheLineIsOnTheOuterEdgeWhereverTheTabsAre;
    procedure OnThePageEdgeItIsOnTheOtherSide;
    procedure ItsSizeGrowsWithTheResolution;
    procedure ASizeOfZeroOrLessDrawsNone;
    procedure OneStripChangesItsLineOnItsOwn;
    procedure ATabsRoundedCornersCutTheLine;
    procedure TheLineChangesNoTabsPlace;
    procedure ADisabledTabHasNoneAndADisabledStripKeepsIt;
    procedure APageControlAndARibbonDrawItToo;
    procedure NoStripNoLine;
    procedure TheLineStaysBetweenTheArrows;
    procedure APreviewTabHasItToo;
    { whose line it is }
    procedure AThemeWithTabRulesOfItsOwnHasALineOnlyIfItAsks;
    procedure ATokenForOneModeCountsInThatMode;
    procedure WithoutAPlainTabRuleTheBuiltInLookStands;
    procedure APatchLeavesTheLineOfTheThemeAlone;
    procedure APatchMayAskForTheLineAndTakeItAway;
    procedure WhatAThemeLeavesOutWithThePropertyCascadeIsBuiltIn;
    { the fade }
    procedure TheLineFadesInWithTheBackground;
    procedure FromNoBackgroundTheFadeShowsNoOtherColour;
    procedure TheFadeStartsFromWhatTheTabWas;
    procedure ASeeThroughBackgroundLetsTheOldOneGo;
    procedure AClickedTabShowsBeforeTheTimerComes;
    { drawn by the application }
    procedure ATabTheApplicationDrawsHasNoneOfOurs;
    procedure TheLineBelongsToTheBackgroundUnderTheContent;
    { the text }
    procedure TheApplicationsColourStaysOnTheCurrentTab;
    procedure ASelectedTabTakesTheTextOfTheSelectedRule;
    procedure TheStripsOwnColourIsForTheTabsAtRest;
    procedure OnATitleBarATabWithoutABackgroundTakesTheTextOfTheBar;
    procedure InAPanelOnATitleBarThePanelIsWhatLiesBehindTheTabs;
    procedure ALookIsWorkedOutOnceForAllTabsOfAKind;
    procedure ASelectedTabStandsOutFromTheTitleBar;
  end;

  { Every built-in theme as it is painted: light and dark, on the form, on a page and at both ends
    of a title bar. }
  TTabThemesTest = class(TTestCase)
  private
    FBad: string;
    procedure EachTheme(ACheck: TNotifyEvent);
    procedure CheckLook(Sender: TObject);
    procedure CheckInk(Sender: TObject);
    procedure CheckLine(Sender: TObject);
    procedure CheckFade(Sender: TObject);
  published
    procedure TheCurrentTabStandsOut;
    procedure TheTextsCanBeReadAndToldApart;
    procedure TheLineCanBeSeen;
    procedure NoStepOfTheFadeLeavesTheTwoLooks;
    procedure APatchsTextColourStaysUnderThePointer;
    procedure ACurrentTabInTheColourOfTheBarCanBeRead;
    procedure ClassicRaisesOnlyTheCurrentTab;
    procedure TheTabTokensOfOldThemesKeepTheirValues;
  end;

implementation

type
  TStripCrack = class(TTyCustomTabStrip);

const
  LineCss =
    'TyTabSet, TyPageControl, TyRibbon { background: #FFFFFF; border: 0px solid #FFFFFF; border-radius: 0px; } ' +
    'TyTab { background: #FFFFFF; color: #0000FF; font-size: 12px; border-radius: 0px; } ' +
    'TyTab:hover { background: #00FFFF; } ' +
    'TyTab:active { background: #FFFF00; } ';
  Asks = '--tab-line-size: 3px; --tab-line-color: #FF0000; ';

function IsRed(const P: TBGRAPixel): Boolean;
begin
  Result := (P.red > 240) and (P.green < 20) and (P.blue < 20);
end;

function Near(const P, Q: TBGRAPixel; ATol: Integer = 6): Boolean;
begin
  Result := (Abs(P.red - Q.red) <= ATol) and (Abs(P.green - Q.green) <= ATol) and (Abs(P.blue - Q.blue) <= ATol);
end;

{ TTabLineTest }

procedure TTabLineTest.SetUp;
begin
  FInkCap := -1;
  FPreview := False;
  FDefaultDraw := True;
  FCtl := TTyStyleController.Create(nil);
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 480, 200);
  FForm.Color := clWhite;
  FStrip := TTyTabSet.Create(FForm);
  FStrip.Parent := FForm;
  FStrip.Controller := FCtl;
  FStrip.Font.PixelsPerInch := 96;
  FStrip.Tabs.AddStrings(['Alpha', 'Beta', 'Gamma']);
  FStrip.SetBounds(0, 0, 420, 110);
  FStrip.TabIndex := 1;
  FStrip.OnGetTabState := @StateOf;
  FTarget := FStrip;
  Theme(Asks);
end;

procedure TTabLineTest.TearDown;
begin
  FForm.Free;
  FCtl.Free;
end;

procedure TTabLineTest.Theme(const ARoot, AMore: string);
begin
  FCtl.LoadThemeCss(':root { ' + ARoot + ' } ' + LineCss + AMore);
end;

procedure TTabLineTest.StateOf(Sender: TObject; AIndex: Integer; var AState: TTyTabState);
begin
  AState.Preview := FPreview;
  if AIndex = FInkCap then AState.TextColor := TyRGB(0, 160, 0);
end;

procedure TTabLineTest.DrawNothing(Sender: TObject; ACanvas: TCanvas; AIndex: Integer;
  ARect: TRect; AState: TTyTabDrawState);
begin
end;

procedure TTabLineTest.DrawTheStripsOwn(Sender: TObject; ACanvas: TCanvas; AIndex: Integer;
  ARect: TRect; AState: TTyTabDrawState);
begin
  FTarget.DefaultDrawTab(ACanvas, AIndex, ARect, AState);
end;

procedure TTabLineTest.DrawContent(Sender: TObject; ACanvas: TCanvas; AIndex: Integer;
  ARect: TRect; AState: TTyTabDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := FDefaultDraw;
end;

function TTabLineTest.Shot: TBGRABitmap;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(FTarget.Width, FTarget.Height);
    bmp.Canvas.Brush.Color := TColor($808080);
    bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
    TStripCrack(FTarget).RenderTo(bmp.Canvas, Rect(0, 0, bmp.Width, bmp.Height),
      FTarget.Font.PixelsPerInch);
    Result := TBGRABitmap.Create(bmp);
  finally
    bmp.Free;
  end;
end;

{ How deep the red goes in from the middle of each edge of a tab (the current one):
  'left top right bottom'. }
function TTabLineTest.Edges(AIndex: Integer): string;
var
  img: TBGRABitmap;
  r: TRect;

  function Depth(X, Y, DX, DY: Integer): Integer;
  begin
    Result := 0;
    while (Result < 20) and IsRed(img.GetPixel(X + Result * DX, Y + Result * DY)) do Inc(Result);
  end;

begin
  if AIndex < 0 then AIndex := FTarget.TabIndex;
  img := Shot;
  try
    r := FTarget.HeaderRectShifted(AIndex);
    AssertTrue('the tab is there', (r.Right > r.Left + 20) and (r.Bottom > r.Top + 12));
    { past the line of an edge that meets this one }
    Result := Format('%d %d %d %d', [Depth(r.Left, r.Top + 12, 1, 0), Depth(r.Left + 12, r.Top, 0, 1),
      Depth(r.Right - 1, r.Top + 12, -1, 0), Depth(r.Left + 12, r.Bottom - 1, 0, -1)]);
  finally
    img.Free;
  end;
end;

{ The current tab's background, in from its left end and clear of the caption and the line. }
function TTabLineTest.Ground(ADx: Integer): TBGRAPixel;
var
  img: TBGRABitmap;
  r: TRect;
begin
  img := Shot;
  try
    r := FTarget.HeaderRectShifted(FTarget.TabIndex);
    Result := img.GetPixel(r.Left + ADx, r.Bottom - 5);
  finally
    img.Free;
  end;
end;

function TTabLineTest.InkIn(AIndex: Integer; const AInk: TBGRAPixel): Boolean;
var
  img: TBGRABitmap;
  r: TRect;
  x, y: Integer;
begin
  Result := False;
  img := Shot;
  try
    r := FTarget.HeaderRectShifted(AIndex);
    for y := r.Top + 4 to r.Bottom - 5 do
      for x := r.Left + 2 to r.Right - 3 do
        if Near(img.GetPixel(x, y), AInk, 40) then Exit(True);
  finally
    img.Free;
  end;
end;

procedure TTabLineTest.TheLineIsOnTheOuterEdgeWhereverTheTabsAre;
begin
  AssertEquals('top', '0 3 0 0', Edges);
  FStrip.TabPosition := tpBottom;
  AssertEquals('bottom', '0 0 0 3', Edges);
  FStrip.TabPosition := tpLeft;
  AssertEquals('left', '3 0 0 0', Edges);
  FStrip.TabPosition := tpRight;
  AssertEquals('right', '0 0 3 0', Edges);
  { right to left the band of tpRight is on the left, and the other way round }
  FStrip.BiDiMode := bdRightToLeft;
  AssertEquals('right, right to left', '3 0 0 0', Edges);
  FStrip.TabPosition := tpLeft;
  AssertEquals('left, right to left', '0 0 3 0', Edges);
  FStrip.TabPosition := tpTop;
  AssertEquals('top, right to left', '0 3 0 0', Edges);
  AssertEquals('the first tab', '0 0 0 0', Edges(0));
  AssertEquals('the last tab', '0 0 0 0', Edges(2));
end;

procedure TTabLineTest.OnThePageEdgeItIsOnTheOtherSide;
begin
  Theme(Asks + '--tab-line-edge: page;');
  AssertEquals('top', '0 0 0 3', Edges);
  FStrip.TabPosition := tpBottom;
  AssertEquals('bottom', '0 3 0 0', Edges);
  FStrip.TabPosition := tpLeft;
  AssertEquals('left', '0 0 3 0', Edges);
  FStrip.TabPosition := tpRight;
  AssertEquals('right', '3 0 0 0', Edges);
  FStrip.BiDiMode := bdRightToLeft;
  AssertEquals('right, right to left', '0 0 3 0', Edges);
end;

procedure TTabLineTest.ItsSizeGrowsWithTheResolution;
begin
  Theme('--tab-line-size: 2px; --tab-line-color: #FF0000;');
  AssertEquals('100%', '0 2 0 0', Edges);
  FStrip.Font.PixelsPerInch := 144;
  AssertEquals('150%', '0 3 0 0', Edges);
  FStrip.TabPosition := tpLeft;
  AssertEquals('150%, at the left', '3 0 0 0', Edges);
end;

procedure TTabLineTest.ASizeOfZeroOrLessDrawsNone;
begin
  Theme('--tab-line-size: 0px; --tab-line-color: #FF0000;');
  AssertEquals('0px', '0 0 0 0', Edges);
  Theme('--tab-line-size: -3px; --tab-line-color: #FF0000;');
  AssertEquals('-3px', '0 0 0 0', Edges);
  AssertTrue('the background stays', Near(Ground, BGRA(255, 255, 0)));
end;

procedure TTabLineTest.OneStripChangesItsLineOnItsOwn;
begin
  FStrip.StyleOverride := '--tab-line-size: 6px;';
  AssertEquals('its size', '0 6 0 0', Edges);
  FStrip.StyleOverride := '--tab-line-edge: page;';
  AssertEquals('its edge', '0 0 0 3', Edges);
  FStrip.StyleOverride := '--tab-line-color: #00FF00;';
  AssertEquals('its colour', '0 0 0 0', Edges);
  FStrip.StyleOverride := '--tab-line-size: 0px;';
  AssertEquals('none', '0 0 0 0', Edges);
  { a theme with tab rules of its own that says nothing of a line }
  Theme('--tab-line-color: #FF0000;');
  FStrip.StyleOverride := '';
  AssertEquals('no line there', '0 0 0 0', Edges);
  FStrip.StyleOverride := '--tab-line-size: 4px;';
  AssertEquals('one strip has it all the same', '0 4 0 0', Edges);
end;

procedure TTabLineTest.ATabsRoundedCornersCutTheLine;
var
  img: TBGRABitmap;
  r: TRect;
begin
  Theme(Asks, 'TyTab { border-radius: 8px 8px 0 0; }');
  img := Shot;
  try
    r := FTarget.HeaderRectShifted(1);
    AssertFalse('the left corner', IsRed(img.GetPixel(r.Left, r.Top)));
    AssertFalse('the right corner', IsRed(img.GetPixel(r.Right - 1, r.Top)));
    AssertTrue('between them', IsRed(img.GetPixel(r.Left + 9, r.Top)));
    AssertTrue('down to its size', IsRed(img.GetPixel(r.Left + 9, r.Top + 2)));
    AssertTrue('and no further', Near(img.GetPixel(r.Left + 9, r.Top + 3), BGRA(255, 255, 0)));
  finally
    img.Free;
  end;
end;

procedure TTabLineTest.TheLineChangesNoTabsPlace;
var
  before: string;

  function Places: string;
  var
    i: Integer;
  begin
    Result := '';
    for i := 0 to 2 do
      with FStrip.HeaderRectShifted(i) do
        Result := Result + Format('%d,%d,%d,%d ', [Left, Top, Right, Bottom]);
    with FStrip.DisplayRect do
      Result := Result + Format('%d,%d,%d,%d', [Left, Top, Right, Bottom]);
  end;

begin
  Theme('--tab-line-size: 0px;');
  before := Places;
  Theme('--tab-line-size: 12px;');
  AssertEquals('the tabs and the page', before, Places);
end;

procedure TTabLineTest.ADisabledTabHasNoneAndADisabledStripKeepsIt;
begin
  FStrip.Enabled := False;
  AssertEquals('all of the strip', '0 3 0 0', Edges);
  FStrip.Enabled := True;
  FStrip.TabItems[2].Enabled := False;
  AssertEquals('the disabled tab', '0 0 0 0', Edges(2));
end;

procedure TTabLineTest.APageControlAndARibbonDrawItToo;
var
  p: TTyPageControl;
  r: TTyRibbon;
begin
  p := TTyPageControl.Create(FForm);
  p.Parent := FForm;
  p.Controller := FCtl;
  p.Font.PixelsPerInch := 96;
  p.SetBounds(0, 0, 420, 110);
  p.AddPage('Alpha');
  p.AddPage('Beta');
  p.TabIndex := 1;
  FTarget := p;
  AssertEquals('a page control', '0 3 0 0', Edges);
  AssertEquals('its other tab', '0 0 0 0', Edges(0));

  r := TTyRibbon.Create(FForm);
  r.Parent := FForm;
  r.Controller := FCtl;
  r.Font.PixelsPerInch := 96;
  r.SetBounds(0, 0, 420, 110);
  r.AddPage('Alpha');
  r.AddPage('Beta');
  r.TabIndex := 1;
  FTarget := r;
  AssertEquals('a ribbon', '0 3 0 0', Edges);
  r.StyleOverride := '--tab-line-size: 0px;';
  AssertEquals('a ribbon that wants none', '0 0 0 0', Edges);
end;

procedure TTabLineTest.NoStripNoLine;
var
  p: TTyPageControl;
  img: TBGRABitmap;
  x, y, n: Integer;
begin
  p := TTyPageControl.Create(FForm);
  p.Parent := FForm;
  p.Controller := FCtl;
  p.SetBounds(0, 0, 200, 60);
  p.AddPage('Alpha');
  p.TabHeight := 0;
  FTarget := p;
  n := 0;
  img := Shot;
  try
    for y := 0 to img.Height - 1 do
      for x := 0 to img.Width - 1 do
        if IsRed(img.GetPixel(x, y)) then Inc(n);
  finally
    img.Free;
  end;
  AssertEquals('red pixels', 0, n);
end;

{ Too narrow for its tabs, the strip has arrows and cuts a tab off beside them. }
procedure TTabLineTest.TheLineStaysBetweenTheArrows;
var
  img: TBGRABitmap;
  tab, arrow: TRect;
  x, y, n: Integer;
begin
  Theme(Asks, 'TyTab { background: transparent; }');
  FStrip.Tabs[1] := 'A tab that is far wider than the strip';
  FStrip.Width := 120;
  FStrip.ScrollTabs(-3);
  tab := FStrip.HeaderRectShifted(1);
  arrow := FStrip.TyTabScrollRightRect;
  AssertTrue('the current tab goes on under the arrow', (arrow.Right > arrow.Left)
    and (tab.Left < arrow.Left) and (tab.Right > arrow.Right));
  n := 0;
  img := Shot;
  try
    AssertTrue('the line, up to the arrow', IsRed(img.GetPixel(arrow.Left - 1, tab.Top)));
    for y := arrow.Top to arrow.Bottom - 1 do
      for x := arrow.Left to arrow.Right - 1 do
        if IsRed(img.GetPixel(x, y)) then Inc(n);
  finally
    img.Free;
  end;
  AssertEquals('red pixels behind the arrow', 0, n);
end;

procedure TTabLineTest.APreviewTabHasItToo;
begin
  FPreview := True;
  AssertEquals('0 3 0 0', Edges);
end;

{ The tabs of other people's themes look as they did. }
procedure TTabLineTest.AThemeWithTabRulesOfItsOwnHasALineOnlyIfItAsks;
begin
  Theme('--tab-line-color: #FF0000;');
  AssertEquals('it says nothing', '0 0 0 0', Edges);
  Theme('--tab-line-color: #FF0000; --tab-line-size: 2px;');
  AssertEquals('it asks', '0 2 0 0', Edges);
end;

procedure TTabLineTest.ATokenForOneModeCountsInThatMode;
begin
  Theme('--tab-line-color: #FF0000;', '@mode light { :root { --x: 1px; } } @mode dark { :root { --tab-line-size: 4px; } }');
  FCtl.Mode := 'light';
  AssertEquals('light', '0 0 0 0', Edges);
  FCtl.Mode := 'dark';
  AssertEquals('dark', '0 4 0 0', Edges);
end;

procedure TTabLineTest.WithoutAPlainTabRuleTheBuiltInLookStands;
begin
  FCtl.LoadThemeCss(':root { --tab-line-color: #FF0000; --radius: 0px; }');
  AssertEquals('no tab rule at all', '0 2 0 0', Edges);
  AssertEquals('at rest a tab has no background', 0,
    TyAlphaOf(FCtl.Model.ResolveStyle('TyTab', '', []).Background.Color));
  FCtl.LoadThemeCss(':root { --tab-line-color: #FF0000; --radius: 0px; } TyTab:active { color: #00AA00; }');
  AssertEquals('one for the current tab only', '0 2 0 0', Edges);
  AssertTrue('which it follows', InkIn(1, BGRA(0, 170, 0)));
end;

{ A padding or a colour from a StyleOverride does not take the built-in line away, and does not
  give a line to a theme that has none. }
procedure TTabLineTest.APatchLeavesTheLineOfTheThemeAlone;
begin
  FCtl.LoadThemeCss(':root { --tab-line-color: #FF0000; --radius: 0px; }');
  FCtl.LoadThemeCssAdditive('TyTab { color: #0000AA; }');
  AssertEquals('on the built-in tabs', '0 2 0 0', Edges);
  Theme('--tab-line-color: #FF0000;');
  FCtl.LoadThemeCssAdditive('TyTab { color: #0000AA; }');
  AssertEquals('on tabs of the theme''s own', '0 0 0 0', Edges);
end;

procedure TTabLineTest.APatchMayAskForTheLineAndTakeItAway;
begin
  Theme('--tab-line-color: #FF0000;');
  FCtl.LoadThemeCssAdditive(':root { --tab-line-size: 5px; }');
  AssertEquals('asks', '0 5 0 0', Edges);
  FCtl.LoadThemeCss(':root { --tab-line-color: #FF0000; --radius: 0px; }');
  FCtl.LoadThemeCssAdditive(':root { --tab-line-size: 0px; }');
  AssertEquals('takes it away', '0 0 0 0', Edges);
end;

procedure TTabLineTest.WhatAThemeLeavesOutWithThePropertyCascadeIsBuiltIn;
begin
  Theme('--tab-line-color: #FF0000;');
  AssertEquals('off', '0 0 0 0', Edges);
  FCtl.Model.PropertyCascade := True;
  AssertEquals('on', '0 2 0 0', Edges);
end;

procedure TTabLineTest.TheLineFadesInWithTheBackground;
var
  img: TBGRABitmap;
  r: TRect;

  function Line: TBGRAPixel;
  begin
    r := FStrip.HeaderRectShifted(1);
    img := Shot;
    try
      Result := img.GetPixel(r.Left + 12, r.Top);
    finally
      img.Free;
    end;
  end;

begin
  TStripCrack(FStrip).ArmTabFade;
  AssertTrue('at the start the tab is as it was', Near(Line, BGRA(255, 255, 255)));
  AssertTrue('... all of it', Near(Ground, BGRA(255, 255, 255)));
  TStripCrack(FStrip).AdvanceAnimation(20);
  AssertTrue('the fade is under way', (TStripCrack(FStrip).GetTabFadeEased > 0.1)
    and (TStripCrack(FStrip).GetTabFadeEased < 0.9));
  AssertTrue('on the way it is neither', (Line.green < 240) and (Line.green > 15) and (Line.red > 240));
  AssertTrue('nor is the background', (Ground.blue < 240) and (Ground.blue > 15));
  TStripCrack(FStrip).AdvanceAnimation(1000);
  AssertTrue('in the end it is there', IsRed(Line));
  AssertTrue('and so is the background', Near(Ground, BGRA(255, 255, 0)));
end;

{ 'transparent' is a black that does not show. Halfway to yellow it would. }
procedure TTabLineTest.FromNoBackgroundTheFadeShowsNoOtherColour;
var
  p: TBGRAPixel;
begin
  Theme(Asks, 'TyTab { background: transparent; }');
  TStripCrack(FStrip).ArmTabFade;
  TStripCrack(FStrip).AdvanceAnimation(20);
  p := Ground;
  AssertTrue(Format('white to yellow, not by way of a grey: %d %d %d', [p.red, p.green, p.blue]),
    (p.red > 250) and (p.green > 250) and (p.blue < 240) and (p.blue > 15));
end;

procedure TTabLineTest.TheFadeStartsFromWhatTheTabWas;
var
  r: TRect;
begin
  r := FStrip.HeaderRectShifted(1);
  TStripCrack(FStrip).MouseMove([], r.Left + 5, r.Top + 5);
  TStripCrack(FStrip).ArmTabFade;
  AssertTrue('a clicked tab: from the look under the pointer', Near(Ground, BGRA(0, 255, 255)));
  TStripCrack(FStrip).MouseLeave;
  AssertTrue('any other: from the look at rest', Near(Ground, BGRA(255, 255, 255)));
end;

{ The old background stays under the new one until that covers it. One that never does must not
  leave the old one there to vanish with the last step. }
procedure TTabLineTest.ASeeThroughBackgroundLetsTheOldOneGo;
var
  last, settled: TBGRAPixel;
begin
  Theme(Asks, 'TyTab { background: #000080; } TyTab:active { background: alpha(#FFFF00, 0.5); }');
  settled := Ground;
  TStripCrack(FStrip).ArmTabFade;
  TStripCrack(FStrip).AdvanceAnimation(110);
  last := Ground;
  AssertTrue('the last step but one', TStripCrack(FStrip).GetTabFadeEased < 1);
  AssertTrue(Format('is all but the end: %d %d %d', [last.red, last.green, last.blue]),
    Near(last, settled, 12));
end;

{ What the first paint after a switch shows, however long the new page takes to paint. }
procedure TTabLineTest.AClickedTabShowsBeforeTheTimerComes;
var
  eased: Single;
begin
  FCtl.AnimationMode := tamAlways;
  FStrip.TabIndex := 0;
  FStrip.HandleNeeded;
  FStrip.TabIndex := 1;
  eased := TStripCrack(FStrip).GetTabFadeEased;
  AssertTrue(Format('part of the way already: %.2f', [eased]), (eased > 0.2) and (eased < 0.6));
end;

procedure TTabLineTest.ATabTheApplicationDrawsHasNoneOfOurs;
begin
  FStrip.OnDrawTab := @DrawNothing;
  AssertEquals('it draws nothing', '0 0 0 0', Edges);
  FStrip.OnDrawTab := @DrawTheStripsOwn;
  AssertEquals('it calls DefaultDrawTab', '0 3 0 0', Edges);
  FStrip.TabPosition := tpRight;
  AssertEquals('... at the right', '0 0 3 0', Edges);
end;

procedure TTabLineTest.TheLineBelongsToTheBackgroundUnderTheContent;
begin
  FStrip.OnDrawTabContent := @DrawContent;
  FDefaultDraw := False;
  AssertEquals('the application draws the content', '0 3 0 0', Edges);
  FDefaultDraw := True;
  AssertEquals('it leaves that to the strip', '0 3 0 0', Edges);
end;

procedure TTabLineTest.TheApplicationsColourStaysOnTheCurrentTab;
begin
  FInkCap := 1;
  AssertTrue('the current tab', InkIn(1, BGRA(0, 160, 0)));
  AssertFalse('and not the theme''s', InkIn(1, BGRA(0, 0, 255)));
end;

procedure TTabLineTest.ASelectedTabTakesTheTextOfTheSelectedRule;
begin
  FStrip.MultiSelect := True;
  FStrip.Selected[2] := True;
  Theme(Asks, 'TyTabSelection { background: #FFFFFF; }');
  AssertTrue('a theme without the rule: as at rest', InkIn(2, BGRA(0, 0, 255)));
  Theme(Asks, 'TyTabSelection { background: #FFFFFF; } TyTab:selected { color: #AA0000; }');
  AssertTrue('the selected tab', InkIn(2, BGRA(170, 0, 0)));
  AssertFalse('... and no longer the text at rest', InkIn(2, BGRA(0, 0, 255)));
  AssertFalse('the current tab is not one of them', InkIn(1, BGRA(170, 0, 0)));
  AssertFalse('nor is a tab at rest', InkIn(0, BGRA(170, 0, 0)));
  FInkCap := 2;
  AssertTrue('a colour of the application''s wins', InkIn(2, BGRA(0, 160, 0)));
  FInkCap := -1;
  FStrip.Font.Color := clFuchsia;
  AssertTrue('and so does the strip''s Font', InkIn(2, BGRA(255, 0, 255)));
end;

{ The strip's Font and the color of its StyleOverride: the current tab and a disabled one keep
  what the theme gives them. }
procedure TTabLineTest.TheStripsOwnColourIsForTheTabsAtRest;
var
  pink: TBGRAPixel;

  procedure Check(const AWhat: string);
  begin
    AssertTrue(AWhat + ': at rest', InkIn(0, pink));
    AssertFalse(AWhat + ': the current tab', InkIn(1, pink));
    AssertFalse(AWhat + ': a disabled one', InkIn(2, pink));
  end;

begin
  pink := BGRA(255, 0, 255);
  Theme(Asks, 'TyTab:disabled { color: #806000; }');
  FStrip.TabItems[2].Enabled := False;
  FStrip.StyleOverride := 'color: #FF00FF;';
  Check('StyleOverride');
  FStrip.StyleOverride := '';
  FStrip.Font.Color := clFuchsia;
  Check('Font');
end;

const
  { a dark bar with an ink of its own; no tab's text can be read on it }
  BarCss = 'TyTitleBar { background: #204080; } TyTab.on-titlebar-bare { color: #FFB0B0; } ';

type
  { Counts the looks it is asked for: each one reads the type key once. }
  TCountingPanel = class(TTyPanel)
  protected
    function GetStyleTypeKey: string; override;
  end;

var
  GPanelLooks: Integer;

function TCountingPanel.GetStyleTypeKey: string;
begin
  Inc(GPanelLooks);
  Result := inherited GetStyleTypeKey;
end;

function TTabLineTest.TitleBar: TTyTitleBar;
begin
  Result := TTyTitleBar.Create(FForm);
  Result.Parent := FForm;
  Result.Controller := FCtl;
  Result.Align := alNone;
  Result.SetBounds(0, 0, 440, 120);
end;

procedure TTabLineTest.OnATitleBarATabWithoutABackgroundTakesTheTextOfTheBar;
var
  inkOfBar, own: TBGRAPixel;
  r: TRect;

  function ArrowInk: Boolean;
  var
    img: TBGRABitmap;
    x, y: Integer;
  begin
    Result := False;
    r := FStrip.TyTabScrollRightRect;
    img := Shot;
    try
      for y := r.Top to r.Bottom - 1 do
        for x := r.Left to r.Right - 1 do
          if Near(img.GetPixel(x, y), inkOfBar, 20) then Exit(True);
    finally
      img.Free;
    end;
  end;

begin
  inkOfBar := BGRA(255, 176, 176);
  own := BGRA(0, 0, 255);
  FStrip.Parent := TitleBar;
  Theme(Asks, BarCss);
  AssertTrue('a tab with a background keeps its text', InkIn(0, own));
  AssertFalse('... and takes none', InkIn(0, inkOfBar));
  Theme(Asks, BarCss + 'TyTab { background: #284888; }');
  AssertTrue('a background hardly another colour than the bar''s is none', InkIn(0, inkOfBar));
  Theme(Asks, BarCss + 'TyTab { background: none; }');
  AssertTrue('nor is "none"', InkIn(0, inkOfBar));
  Theme(Asks, BarCss + 'TyTab { background: transparent; }');
  AssertTrue('nor is "transparent"', InkIn(0, inkOfBar));
  AssertTrue('the current tab has its own', InkIn(1, own));
  FStrip.Width := 100;
  AssertTrue('the arrows of a strip too narrow for its tabs', ArrowInk);
  FStrip.Width := 420;
  r := FStrip.HeaderRectShifted(0);
  TStripCrack(FStrip).MouseMove([], r.Left + 4, r.Top + 12);
  Theme(Asks, BarCss + 'TyTab:hover { background: alpha(#FFFF00, 0.3); }');
  AssertTrue('a wash is no background', InkIn(0, inkOfBar));
  Theme(Asks, BarCss + 'TyTab:hover { background: #C0C000; }');
  AssertTrue('under the pointer a tab may get one', InkIn(0, own));
  FStrip.Parent := FForm;
  Theme(Asks, BarCss + 'TyTab { background: transparent; }');
  AssertFalse('off the bar nothing of it', InkIn(2, inkOfBar));
end;

procedure TTabLineTest.InAPanelOnATitleBarThePanelIsWhatLiesBehindTheTabs;
var
  panel: TTyPanel;
begin
  panel := TTyPanel.Create(FForm);
  panel.Controller := FCtl;
  panel.Parent := TitleBar;
  panel.SetBounds(0, 0, 430, 116);
  FStrip.Parent := panel;
  Theme(Asks, BarCss + 'TyTab { background: transparent; } TyPanel { background: #FFFFFF; border-width: 0; }');
  AssertTrue('the text for the panel', InkIn(0, BGRA(0, 0, 255)));
  AssertFalse('not the bar''s', InkIn(0, BGRA(255, 176, 176)));
  Theme(Asks, BarCss + 'TyTab { background: transparent; } TyPanel { background: transparent; border-width: 0; }');
  AssertTrue('a panel one looks through does not count', InkIn(0, BGRA(255, 176, 176)));
end;

{ What lies behind the strip is asked for with each look, down from the title bar. A hundred tabs
  of the same look must not ask a hundred times. }
procedure TTabLineTest.ALookIsWorkedOutOnceForAllTabsOfAKind;
var
  panel: TCountingPanel;
  few, i: Integer;

  function LooksOfOnePaint: Integer;
  begin
    Shot.Free;        // what a changed strip works out once, for its layout
    GPanelLooks := 0;
    Shot.Free;
    Result := GPanelLooks;
  end;

begin
  panel := TCountingPanel.Create(FForm);
  panel.Controller := FCtl;
  panel.Parent := TitleBar;
  panel.SetBounds(0, 0, 430, 116);
  FStrip.Parent := panel;
  FStrip.Width := 100;      // with its arrows, however many tabs there are
  FStrip.MultiSelect := True;
  Theme(Asks, BarCss + 'TyTab { background: transparent; } TyPanel { background: transparent; border-width: 0; }');
  FStrip.Selected[2] := True;
  few := LooksOfOnePaint;
  AssertTrue('the panel is asked', few > 0);
  for i := 4 to 40 do FStrip.Tabs.Add('T' + IntToStr(i));
  for i := 3 to 20 do FStrip.Selected[i] := True;
  AssertEquals('forty tabs, no more often than three', few, LooksOfOnePaint);
end;

{ The selection is a tint of the accent, which may be the colour of the bar. }
procedure TTabLineTest.ASelectedTabStandsOutFromTheTitleBar;
const
  Selection = 'TyTabSelection { background: #808080; } TyTabSelection.on-titlebar { background: #00FF00; } ';

  function GroundOf(AIndex: Integer): TBGRAPixel;
  var
    img: TBGRABitmap;
    r: TRect;
  begin
    img := Shot;
    try
      r := FStrip.HeaderRectShifted(AIndex);
      Result := img.GetPixel(r.Left + 4, r.Bottom - 5);
    finally
      img.Free;
    end;
  end;

var
  r: TRect;
begin
  FStrip.MultiSelect := True;
  FStrip.Selected[2] := True;
  Theme(Asks, BarCss + Selection + 'TyTab { background: transparent; }');
  AssertTrue('off the bar', Near(GroundOf(2), BGRA(128, 128, 128)));
  FStrip.Parent := TitleBar;
  AssertTrue('with the bar behind it', Near(GroundOf(2), BGRA(0, 255, 0)));
  r := FStrip.HeaderRectShifted(2);
  TStripCrack(FStrip).MouseMove([], r.Left + 4, r.Top + 12);
  Theme(Asks, BarCss + Selection + 'TyTab { background: transparent; } TyTab:hover { background: alpha(#FFFFFF, 0.2); }');
  AssertTrue('under the pointer as well', Near(GroundOf(2), BGRA(0, 255, 0)));
  TStripCrack(FStrip).MouseLeave;
  Theme(Asks, BarCss + Selection);
  AssertTrue('over a tab with a background of its own', Near(GroundOf(2), BGRA(128, 128, 128)));
end;

{ TTabThemesTest }

type
  TShownTab = (stHot, stCurrent, stRest, stDisabled, stSelected);

  { One theme in one mode, painted: a strip with one tab of each kind. All of them show the dot of
    a modified tab, a patch of plain colour in the ink of the text. Gap is what lies behind the
    strip. }
  TThemeShot = class
  public
    Name, Where: string;
    Controller: TTyStyleController;
    Strip: TTyTabSet;
    Ground, Ink: array[TShownTab] of TTyColor;
    Gap, Line, Page: TTyColor;
    procedure AllModified(Sender: TObject; AIndex: Integer; var AState: TTyTabState);
    procedure Take;
    function OnTheBar: Boolean;
    function Reads(ATab: TShownTab): Double;
  end;

const
  OnPage   = 'on a page';
  OnForm   = 'on the form';
  BarLeft  = 'at the left end of a title bar';
  BarRight = 'at the right end of a title bar';

function SolidOf(const AFill: TTyFill): TTyColor;
begin
  if AFill.Kind = tfkLinearGradient then
    Result := TyMix(AFill.GradFrom, AFill.GradTo, 50)
  else
    Result := AFill.Color;
end;

function ColorOf(const P: TBGRAPixel): TTyColor;
begin
  Result := TyRGB(P.red, P.green, P.blue);
end;

procedure TThemeShot.AllModified(Sender: TObject; AIndex: Integer; var AState: TTyTabState);
begin
  AState.Modified := True;
end;

function TThemeShot.OnTheBar: Boolean;
begin
  Result := (Where = BarLeft) or (Where = BarRight);
end;

function TThemeShot.Reads(ATab: TShownTab): Double;
begin
  Result := TyContrast(Ink[ATab], Ground[ATab]);
end;

procedure TThemeShot.Take;
var
  bmp: TBitmap;
  img: TBGRABitmap;
  r, slot: TRect;
  t: TShownTab;
  mid: Integer;
begin
  bmp := TBitmap.Create;
  img := nil;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(Strip.Width, Strip.Height);
    TStripCrack(Strip).RenderTo(bmp.Canvas, Rect(0, 0, bmp.Width, bmp.Height), 96);
    img := TBGRABitmap.Create(bmp);
    for t in TShownTab do
    begin
      r := Strip.HeaderRectShifted(Ord(t));
      slot := Strip.TabSlotRect(Ord(t));
      mid := (r.Top + r.Bottom) div 2;
      Ground[t] := ColorOf(img.GetPixel(r.Left + 5, mid));
      Ink[t] := ColorOf(img.GetPixel((slot.Left + slot.Right) div 2, (slot.Top + slot.Bottom) div 2));
      if t = stCurrent then Line := ColorOf(img.GetPixel((r.Left + r.Right) div 2, r.Top));
    end;
    Gap := ColorOf(img.GetPixel(r.Right + 8, mid));
  finally
    img.Free;
    bmp.Free;
  end;
end;

procedure TTabThemesTest.EachTheme(ACheck: TNotifyEvent);
var
  form: TForm;
  bar: TTyTitleBar;
  shot: TThemeShot;
  name, mode, where: string;
  r: TRect;
begin
  FBad := '';
  form := TForm.CreateNew(nil);
  shot := TThemeShot.Create;
  try
    shot.Controller := TTyStyleController.Create(form);
    shot.Controller.AnimationMode := tamAlways;
    shot.Strip := TTyTabSet.Create(form);
    shot.Strip.Parent := form;
    shot.Strip.Controller := shot.Controller;
    shot.Strip.Font.PixelsPerInch := 96;
    shot.Strip.Tabs.AddStrings(['A', 'B', 'C', 'D', 'E']);
    shot.Strip.MultiSelect := True;
    shot.Strip.TabIndex := Ord(stCurrent);
    shot.Strip.Selected[Ord(stSelected)] := True;
    shot.Strip.TabItems[Ord(stDisabled)].Enabled := False;
    shot.Strip.OnGetTabState := @shot.AllModified;
    bar := TTyTitleBar.Create(form);
    bar.Parent := form;
    bar.Controller := shot.Controller;
    bar.Align := alNone;
    bar.SetBounds(0, 0, 900, 40);
    for name in TyBuiltinThemeNames do
      for mode in TStringArray.Create('light', 'dark') do
      begin
        shot.Controller.LoadThemeCss(TyBuiltinThemeCss(name));
        shot.Controller.Mode := mode;
        shot.Page := SolidOf(shot.Controller.Model.ResolveStyle('TyTabSheet', '', []).Background);
        for where in TStringArray.Create(OnPage, OnForm, BarLeft, BarRight) do
        begin
          shot.Name := name + ' ' + mode;
          shot.Where := where;
          if shot.OnTheBar then shot.Strip.Parent := bar else shot.Strip.Parent := form;
          shot.Strip.SetBounds(0, 0, 400, 40);
          if where = BarRight then shot.Strip.Left := 500;
          if where = OnPage then
            form.Color := TyColorToLCL(shot.Page)
          else
            form.Color := TyColorToLCL(SolidOf(
              shot.Controller.Model.ResolveStyle('TyForm', '', []).Background));
          r := shot.Strip.HeaderRectShifted(Ord(stHot));
          TStripCrack(shot.Strip).MouseMove([], r.Left + 4, (r.Top + r.Bottom) div 2);
          shot.Take;
          ACheck(shot);
        end;
      end;
  finally
    shot.Free;
    form.Free;
  end;
  AssertEquals('', FBad);
end;

procedure TTabThemesTest.CheckLook(Sender: TObject);
var
  s: TThemeShot;
  rest, cur: TTyStyleSet;
  c: Double;

  procedure Bad(const AText: string);
  begin
    FBad := FBad + LineEnding + '  ' + s.Name + ' ' + s.Where + ': ' + AText;
  end;

begin
  s := TThemeShot(Sender);
  rest := s.Controller.Model.ResolveStyle('TyTab', '', []);
  cur := s.Controller.Model.ResolveStyle('TyTab', '', [tysActive]);
  if cur.FontWeight <> rest.FontWeight then Bad('the current tab''s text gets another weight');
  if TyAlphaOf(SolidOf(rest.Background)) <> 0 then Bad('a tab at rest has a background');
  if s.Ground[stHot] = s.Ground[stRest] then Bad('no wash under the pointer');
  { the page's white is seldom 1.15:1 away from the form, and the selection may be the accent }
  if TyContrast(s.Ground[stSelected], s.Ground[stRest]) < 1.15 then
    Bad(Format('the selection: %.2f:1', [TyContrast(s.Ground[stSelected], s.Ground[stRest])]));
  if cur.RenderStyle <> trsFlat then Exit;   // classic: see ClassicRaisesOnlyTheCurrentTab
  c := TyContrast(s.Ground[stCurrent], s.Gap);
  if s.OnTheBar then
  begin
    if c < 1.1 then Bad(Format('the background: %.2f:1', [c]));
    Exit;
  end;
  { A page that is another colour than the form keeps the tab: joined to it, the tab is as far
    from the form as the page is. On that page it has the line, and the text. }
  if (s.Ground[stCurrent] = s.Page) and ((s.Where = OnPage) or (s.Page <> s.Gap)) then
  begin
    if (s.Where = OnForm) and (c < 1.03) then Bad(Format('the page: %.2f:1', [c]));
  end
  else
    if c < 1.15 then Bad(Format('the background: %.2f:1', [c]));
  c := TyContrast(s.Ground[stCurrent], s.Ground[stHot]);
  if c < 1.05 then Bad(Format('against the tab under the pointer: %.2f:1', [c]));
end;

procedure TTabThemesTest.CheckInk(Sender: TObject);
var
  s: TThemeShot;
  least: Double;
begin
  s := TThemeShot(Sender);
  least := 4.5;
  { on the bar no more is to be had than its own caption has }
  if s.OnTheBar then
    least := Min(least, 0.8 * TyContrast(
      s.Controller.Model.ResolveStyle('TyTitleBar', '', []).TextColor, s.Gap));
  if (s.Reads(stCurrent) < 6.9) or (s.Reads(stRest) < least) or (s.Reads(stHot) < least)
    or (s.Reads(stSelected) < 4.5) or (s.Reads(stDisabled) > s.Reads(stRest) * 0.7)
    or (not s.OnTheBar and (s.Reads(stRest) > s.Reads(stCurrent) * 0.75)) then
    FBad := FBad + LineEnding + Format('  %s %s: current %.1f, at rest %.1f, under the pointer '
      + '%.1f, selected %.1f, disabled %.1f', [s.Name, s.Where, s.Reads(stCurrent),
      s.Reads(stRest), s.Reads(stHot), s.Reads(stSelected), s.Reads(stDisabled)]);
end;

procedure TTabThemesTest.CheckLine(Sender: TObject);
var
  s: TThemeShot;
begin
  s := TThemeShot(Sender);
  { the first has no line, the accent of the other is the system's }
  if (Pos('classic', s.Name) = 1) or (Pos('system', s.Name) = 1) then Exit;
  if s.OnTheBar then Exit;   // a bar in the accent colour has the line against the tab only
  if (TyContrast(s.Line, s.Ground[stCurrent]) < 3) or (TyContrast(s.Line, s.Gap) < 3) then
    FBad := FBad + LineEnding + Format('  %s %s: %.2f:1 against the tab, %.2f:1 against the strip',
      [s.Name, s.Where, TyContrast(s.Line, s.Ground[stCurrent]), TyContrast(s.Line, s.Gap)]);
end;

{ The tab under the pointer becomes the current one, and back again without it. }
procedure TTabThemesTest.CheckFade(Sender: TObject);
var
  s: TThemeShot;
  pointer, i: Integer;
  steps: string;
  from, till: TTyColor;
  outside: Boolean;

  function Between(AOne, ATwo, AStep: Byte): Boolean;
  begin
    Result := (AStep >= Min(AOne, ATwo) - 1) and (AStep <= Max(AOne, ATwo) + 1);
  end;

  function Face: TTyColor;
  begin
    s.Take;
    Result := s.Ground[stHot];
  end;

var
  c: TTyColor;
begin
  s := TThemeShot(Sender);
  for pointer := 0 to 1 do
  begin
    if pointer = 0 then TStripCrack(s.Strip).MouseLeave;
    from := Face;
    s.Strip.TabIndex := Ord(stHot);
    till := Face;
    TStripCrack(s.Strip).ArmTabFade;
    steps := '';
    outside := False;
    for i := 0 to 12 do
    begin
      c := Face;
      steps := steps + ' ' + IntToHex(c and $FFFFFF, 6);
      outside := outside or not (Between(TyRedOf(from), TyRedOf(till), TyRedOf(c))
        and Between(TyGreenOf(from), TyGreenOf(till), TyGreenOf(c))
        and Between(TyBlueOf(from), TyBlueOf(till), TyBlueOf(c)));
      TStripCrack(s.Strip).AdvanceAnimation(10);
    end;
    if outside or (c <> till) then
      FBad := FBad + LineEnding + Format('  %s %s, %s: from %s to %s by%s', [s.Name, s.Where,
        BoolToStr(pointer = 1, 'clicked', 'by key'), IntToHex(from and $FFFFFF, 6),
        IntToHex(till and $FFFFFF, 6), steps]);
    s.Strip.TabIndex := Ord(stCurrent);
    with s.Strip.HeaderRectShifted(Ord(stHot)) do
      TStripCrack(s.Strip).MouseMove([], Left + 4, (Top + Bottom) div 2);
  end;
end;

procedure TTabThemesTest.NoStepOfTheFadeLeavesTheTwoLooks;
begin
  EachTheme(@CheckFade);
end;

{ An application that colours the tabs by a patch gives the text one colour, for all of them. }
procedure TTabThemesTest.APatchsTextColourStaysUnderThePointer;
var
  m: TTyStyleModel;
  name, mode: string;
begin
  m := TTyStyleModel.Create;
  try
    for name in TyBuiltinThemeNames do
    begin
      m.LoadFromCss(TyBuiltinThemeCss(name));
      m.LoadFromCssAdditive('TyTab { background: #203040; color: #FFFFFF; } TyTab:hover { background: #304860; }');
      for mode in TStringArray.Create('light', 'dark') do
      begin
        m.SetMode(mode);
        AssertEquals(name + ' ' + mode, 'FFFFFFFF',
          IntToHex(m.ResolveStyle('TyTab', '', [tysHover]).TextColor, 8));
      end;
    end;
  finally
    m.Free;
  end;
end;

{ Office's bar is the accent: a current tab in the accent has the bar behind its text. }
procedure TTabThemesTest.ACurrentTabInTheColourOfTheBarCanBeRead;
var
  form: TForm;
  bar: TTyTitleBar;
  shot: TThemeShot;
begin
  form := TForm.CreateNew(nil);
  shot := TThemeShot.Create;
  try
    shot.Controller := TTyStyleController.Create(form);
    shot.Controller.LoadThemeCss(TyBuiltinThemeCss('office'));
    shot.Controller.Mode := 'light';
    shot.Controller.LoadThemeCssAdditive('TyTab:active { background: var(--accent); }');
    bar := TTyTitleBar.Create(form);
    bar.Parent := form;
    bar.Controller := shot.Controller;
    bar.Align := alNone;
    bar.SetBounds(0, 0, 900, 40);
    shot.Strip := TTyTabSet.Create(form);
    shot.Strip.Parent := bar;
    shot.Strip.Controller := shot.Controller;
    shot.Strip.Font.PixelsPerInch := 96;
    shot.Strip.Tabs.AddStrings(['A', 'B', 'C', 'D', 'E']);
    shot.Strip.TabIndex := Ord(stCurrent);
    shot.Strip.OnGetTabState := @shot.AllModified;
    shot.Strip.SetBounds(0, 0, 400, 40);
    shot.Take;
    AssertTrue(Format('%.1f:1', [shot.Reads(stCurrent)]), shot.Reads(stCurrent) > 4.5);
  finally
    shot.Free;
    form.Free;
  end;
end;

procedure TTabThemesTest.TheCurrentTabStandsOut;
begin
  EachTheme(@CheckLook);
end;

procedure TTabThemesTest.TheTextsCanBeReadAndToldApart;
begin
  EachTheme(@CheckInk);
end;

procedure TTabThemesTest.TheLineCanBeSeen;
begin
  EachTheme(@CheckLine);
end;

procedure TTabThemesTest.ClassicRaisesOnlyTheCurrentTab;
var
  m: TTyStyleModel;
  mode: string;
  st: TTyState;
begin
  m := TTyStyleModel.Create;
  try
    m.LoadFromCss(TyBuiltinThemeCss('classic'));
    for mode in TStringArray.Create('light', 'dark') do
    begin
      m.SetMode(mode);
      AssertTrue(mode + ': the current tab', m.ResolveStyle('TyTab', '', [tysActive]).RenderStyle = trsBevel3D);
      for st in [tysNormal, tysHover, tysSelected, tysDisabled] do
        AssertTrue(mode + ': any other', m.ResolveStyle('TyTab', '', [st]).RenderStyle = trsFlat);
      AssertEquals(mode + ': no line', 0, m.ResolveLookMetric('TyTab', '--tab-line-size', 9));
    end;
  finally
    m.Free;
  end;
end;

{ A theme that draws its tabs by rules of its own often takes these two from the built-in layer. }
procedure TTabThemesTest.TheTabTokensOfOldThemesKeepTheirValues;
var
  m: TTyStyleModel;
begin
  m := TTyStyleModel.Create;
  try
    m.LoadFromCss('TyTab { background: var(--surface-tab-rest); } '
      + 'TyTab:hover { background: var(--surface-tab-hover); }');
    AssertEquals('at rest', 'FFF2F2F2',
      IntToHex(m.ResolveStyle('TyTab', '', []).Background.Color, 8));
    AssertEquals('under the pointer', 'FFFAFAFA',
      IntToHex(m.ResolveStyle('TyTab', '', [tysHover]).Background.Color, 8));
  finally
    m.Free;
  end;
end;

initialization
  RegisterTest(TTabLineTest);
  RegisterTest(TTabThemesTest);
end.
