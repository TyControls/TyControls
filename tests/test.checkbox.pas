unit test.checkbox;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Math, StdCtrls, TypInfo, fpcunit, testregistry, Forms, Controls, Graphics, LCLType,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Controller, tyControls.Base, tyControls.CheckBox,
  tyControls.ToolBar, tyControls.Painter, tyControls.Accel, test.captionfit,
  ActnList, tyControls.ToggleSwitch, tyControls.GlyphButtons, tyControls.TreeView, tyControls.Columns,
  tyControls.ListView, tyControls.ListView.Layout, tyControls.StyleModel, tyControls.BuiltinThemes,
  tyControls.CheckListBox, tyControls.CheckComboBox, tyControls.HeaderControl, tyControls.Grid,
  tyControls.Form;
type
  TTyCheckBoxAccess = class(TTyCheckBox)
  public
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    procedure DoKeyDown(var Key: Word; Shift: TShiftState);
    procedure DoKeyUp(var Key: Word; Shift: TShiftState);
    function States: TTyStateSet;
    { CalculatePreferredSize is protected; the AutoSize tests must ask it DIRECTLY.
      Going through Width would measure nothing: LCL's AutoSizeDelayed suppresses every
      auto-size while the parent form has no handle, and the headless runner never
      realises one. }
    procedure CallPreferred(out AW, AH: Integer);
    { Expose the protected caption measurement the size floor is derived from. }
    procedure CallMeasure(APPI: Integer; out AW, AH: Integer);
    { The measurement as it was before it went through the memo: a fresh canvas, the
      caption measured as ONE string, the 'Ag' line box, the renderer's width when larger.
      The oracle TCheckBoxMeasureMemoTest compares MeasureCaption against. }
    procedure DirectMeasure(APPI: Integer; out AW, AH: Integer);
  end;

  TTyRadioAccess = class(TTyRadioButton)
  public
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    procedure CallPreferred(out AW, AH: Integer);
    procedure CallMeasure(APPI: Integer; out AW, AH: Integer);
    procedure DirectMeasure(APPI: Integer; out AW, AH: Integer);
  end;

  TCheckBoxFontAccess = class(TTyCheckBox)
  public
    function RFS: Integer;        // ResolveFontSize(CurrentStyle)
    function StyleFontSize: Integer; // CurrentStyle.FontSize
  end;

  TCheckBoxTest = class(TTestCase)
  private
    FChangeCount: Integer;       // generic OnChange counter (checkbox)
    FRadioACount: Integer;       // radio A OnChange counter
    FRadioBCount: Integer;       // radio B OnChange counter
    procedure HChange(Sender: TObject);
    procedure HRadioA(Sender: TObject);
    procedure HRadioB(Sender: TObject);
  published
    procedure TestTypeKey;
    procedure TestDefaultSize;
    procedure TestClickTogglesChecked;
    procedure TestPaintSmoke;
    procedure TestDrawFrameOpacityApplied;
    procedure TestDisabledClickIgnored;
    procedure TestCheckBoxShadowLocalRectAtOffset;
    procedure TestSpaceTogglesChecked;
    procedure TestDisabledSpaceNoToggle;
    procedure TestFontSizeResolvesReadableWhenThemeOmitsIt;
    procedure TestFontSizeHonorsControlFontWhenThemeOmitsIt;
    procedure TestCheckedEntersActiveState;
    procedure TestCheckedBoxAccentWhiteGlyphCaptionNormal;
    procedure TestBoxPaddingShiftsBoxRight;
    procedure TestCheckBoxOnChangeFires;
    procedure TestRadioOnChangeAndSiblings;
  end;

  { #790: on a title bar the caption stands on the bar, and the mark in the box. }
  TCheckBoxOnTitleBarTest = class(TTestCase)
  private
    FForm: TForm;
    FCtl: TTyStyleController;
    FBox: TTyCheckBoxAccess;
    FRadio: TTyRadioAccess;
    { How many pixels of the box, or right of it, are close to AInk; ABox 0 is the check box. A
      radio button's dot has no more than four of them. }
    function Ink(ABox: Integer; AInk: TColor; AInTheBox: Boolean): Integer;
    procedure Load(const ACss: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheCaptionTakesTheBarsInk;
    procedure TestTheMarkKeepsTheInkOfTheBox;
    procedure TestATintedBoxHasTheBarBehindItsMark;
    procedure TestTheUsersOnTitleBarRuleReachesTheCaption;
  end;

  TCheckBoxTriStateTest = class(TTestCase)
  private
    FChangeCount: Integer;
    procedure HChange(Sender: TObject);
  published
    procedure TestClickCycleNoGrayed;
    procedure TestClickCycleAllowGrayed;
    procedure TestCheckedDerivedFromState;
    procedure TestSetCheckedMapsState;
    procedure TestGrayedEntersActiveState;
    procedure TestOnChangeFiresOnDirectStateSet;
    procedure TestGrayedRendersIndeterminateGlyph;
    procedure TestAllowGrayedFalseStillAllowsProgrammaticGrayed;
  end;

  { A skin may legitimately change the font AND the padding, and the checkbox/radio
    indicator size and caption gap are themable metrics too — so a control whose Width
    was hand-fitted to one skin clips its caption under another. These cover the way
    out: AutoSize + a preferred width that mirrors what RenderTo actually lays out. }
  TCheckBoxAutoSizeTest = class(TTestCase)
  published
    procedure TestAutoSizeIsPublished;
    procedure TestPreferredWidthGrowsWithCaption;
    procedure TestPreferredWidthIncludesIndicatorAndGap;
    procedure TestRoomierThemeWidensPreferredWidth;
    procedure TestBiggerIndicatorMetricWidensPreferredWidth;
    procedure TestPreferredHeightIsAlwaysZero;
    procedure TestMnemonicMarkerAddsNoWidth;
    procedure TestRadioPreferredWidthGrowsWithCaption;
    procedure TestRadioPreferredWidthIncludesDotAndGap;
    procedure TestRadioRoomierThemeWidensPreferredWidth;
    procedure TestRadioUsesItsOwnIndicatorMetrics;
    procedure TestRadioPreferredHeightIsAlwaysZero;
    procedure TestAutoSizedCheckBoxDrawsItsWholeCaption;
    procedure TestAutoSizedRadioDrawsItsWholeCaption;
  end;

  { A hand-set Height and the theme's --control-height are REQUESTS; what is actually
    possible is decided by the font, the padding and the indicator size, and only the control
    knows all three. On Linux/Qt6 the same 9pt CJK caption resolves a fallback face whose ink
    is taller than Windows', and RenderTo draws the caption tlCenter WITH clipping — so a box
    shorter than the ink loses the BOTTOM of it, which is exactly what the demo's toolbar did
    to 新建/打开. These cover the floor the control publishes so that cannot happen. }
  TCheckBoxSizeFloorTest = class(TTestCase)
  published
    procedure TestMinimumHeightFitsTheCaption;
    procedure TestMinimumWidthIsThePreferredWidth;
    procedure TestMinimumCoversTheIndicatorToo;
    procedure TestMinimumSurvivesAHeightPinningParent;
    procedure TestSmallerFontAndPaddingLowerTheMinimum;
    procedure TestRadioMinimumHeightFitsTheCaption;
    procedure TestRadioMinimumSurvivesAHeightPinningParent;
  end;

  { Every Invalidate re-measures a check box or radio button (that is how a theme switch
    reaches its size floor), so a form re-measures each of them twenty-odd times between
    the first streamed property and the first paint. The measurement used to build a fresh
    TBitmap -- a DIB section, a DC and a font -- every time (about 280 times for the eight
    check boxes and three radio buttons of the containers example), around the caption
    memo the button and the label already went through. These pin that a repeat
    measurement is served from the memo, and that going through the memo changed no
    measured size. }
  TCheckBoxMeasureMemoTest = class(TTestCase)
  private
    FSavedEnabled: Boolean;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestRepeatedCheckBoxMeasureNeverReachesTheFontEngine;
    procedure TestRepeatedRadioMeasureNeverReachesTheFontEngine;
    procedure TestCheckBoxMeasureMatchesTheDirectMeasure;
    procedure TestRadioMeasureMatchesTheDirectMeasure;
    procedure TestMeasureMatchesTheDirectMeasureWhereTheRendererIsWider;
  end;
type
  TOutlinePaint = procedure(AControl: TControl; ACanvas: TCanvas; const R: TRect; APPI: Integer);
  { AOff: what has the box is disabled; AOn: the box is checked. }
  TOutlineSetUp = procedure(AControl: TControl; AOff, AOn: Boolean);

  { #714: the outline of a box that is not checked, one token (--checkbox-border) for every
    control that draws such a box. The keys are resolved as the controls resolve them. }
  TCheckBoxOutlineTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    function Resolve(const AKey: string; const AStates: TTyStateSet): TTyStyleSet;
    procedure CheckStandsOut(const AWhere, AKey, AGround: string);
    { How much the outline that is PAINTED differs from the pixel ADepth px outside it and from
      the inside of the box; the smaller of the two contrasts. }
    function PaintedContrast(ABmp: TBGRABitmap; const ABox: TRect): Double;
    procedure CheckDisabled(const AName, AKey: string; AControl: TControl; APaint: TOutlinePaint;
      ASetUp: TOutlineSetUp; AFrom, AY, ASize: Integer; AWin10Dark: Double = 3);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure AnEmptyBoxStandsOutInTheDefaultTheme;
    procedure AnEmptyBoxStandsOutInTheThemeFiles;
    procedure TheOutlineStandsOutAsPaintedOnACheckBox;
    procedure TheOutlineStandsOutAsPaintedOnARadioButton;
    procedure TheOutlineStandsOutAsPaintedInATree;
    procedure TheOutlineStandsOutAsPaintedInAList;
    procedure OneTokenSetsEveryBoxUnderEveryTheme;
    procedure TheSkinsKeepTheOutlineOfTheirCheckBox;
    procedure TheseSkinsOutlinesStandOutToo;
    procedure HoverStillShowsTheAccent;
    procedure ACheckedBoxHasTheAccentsEdge;
    procedure ADisabledCheckBoxIsFaint;
    procedure ADisabledTreesBoxIsFaint;
    procedure ADisabledListsBoxIsFaint;
    procedure ADisabledCheckListRowsBoxIsFaint;
    procedure ADisabledPartLooksLikeADisabledCheckBox;
    procedure ADisabledRowOfADisabledListIsFadedOnce;
    procedure ADisabledCheckComboRowsBoxIsFaint;
    procedure ADisabledHeadersBoxIsFaint;
    procedure ADisabledGridsBoxIsFaint;
  end;

  { #749: a radio button is round, also in a skin whose other corners are square. }
  TRoundRadioTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure EveryThemesRadiusMakesACircle;
    procedure RoundAsPaintedInEveryTheme;
  end;

  { #752: a control with a checked box in its first rows. }
  TBoxHost = class
  protected
    FCtl: TTyStyleController;
    FControl: TWinControl;
    FPaint: TOutlinePaint;
  public
    constructor Create(ACtl: TTyStyleController); virtual;
    destructor Destroy; override;
    function Name: string; virtual;
    function Rows: Integer; virtual;
    { Row ARow selected, and no other (-1: none). }
    procedure Select(ARow: Integer); virtual; abstract;
    { The selection is there and its highlight is not, or is a pale one. False: this control has
      no such state. }
    function Fade(AOn: Boolean): Boolean; virtual;
    { The pointer over row ARow. }
    procedure Hover(ARow: Integer); virtual;
    function Box(ARow: Integer): TRect; virtual; abstract;
    function Picture: TBGRABitmap;
  end;
  TBoxHostClass = class of TBoxHost;

  TBoxHostStep = procedure(AHost: TBoxHost; const ATheme, AWhere: string) of object;

  { #752: a checked box on a row that is filled with the selection colour. In every control that
    has one, painted, under every theme. }
  TCheckedBoxOnSelectionTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    { Calls AStep for every control under every built-in theme and theme file, light and dark. }
    procedure EachHost(AStep: TBoxHostStep);
    procedure CanBeSeen(AHost: TBoxHost; const ATheme, AWhere: string);
    procedure LooksAsOnAnyRow(AHost: TBoxHost; const ATheme, AWhere: string);
    procedure CheckUnchanged(const AWhat, ACss: string);
    procedure PaleGround(Sender: TObject; ACanvas: TCanvas; AIndex: Integer; ARect: TRect;
      AState: TOwnerDrawState; var ADefaultDraw: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ACheckedBoxCanBeSeen;
    procedure WithoutTheHighlightItLooksAsOnAnyRow;
    procedure ACellWithItsOwnColourKeepsThePlainBox;
    procedure TheCursorsCellKeepsThePlainBox;
    procedure ATreeThatHighlightsTheCaptionKeepsThePlainBox;
    procedure AThemeChangesItWithOneRule;
    procedure OnlyABoxOnTheHighlightChanges;
    procedure UnderThePointerItCanBeSeenToo;
    procedure APaleSelectionOfAUsersThemeKeepsThePlainBox;
    procedure AStrongSelectionThatIsNotTheAccentKeepsThePlainBox;
    procedure ATranslucentSelectionIsMeasuredOverItsGround;
    procedure ARuleOfTheThemeAppliesAsItStands;
    procedure AnItemThatTheProgramFillsKeepsThePlainBox;
    procedure ABoxWhoseFillCanBeSeenKeepsItsEdge;
    procedure OnAGradientTheEdgeIsThere;
    procedure AColumnsColourUnderAPaleSelectionCounts;
    procedure ATranslucentFillIsReckonedAsItIsPainted;
    procedure SoIsATranslucentEdge;
  end;

implementation

var
  { How many DirectCaptionMeasure calls the renderer's width won: the cases that tell a
    measurement keeping the renderer max from one that dropped it. }
  GDirectRendererWins: Integer;

{ The pre-memo body of MeasureCaption, shared by both access classes (the two controls
  measured with identical code). }
procedure DirectCaptionMeasure(const ACaption, AFontName: string;
  AFontSize, AWeight, APPI: Integer; out AW, AH: Integer);
var
  Meas: TBitmap;
  disp: string;
  mp, rw: Integer;
begin
  TyParseMnemonic(ACaption, disp, mp);
  Meas := TBitmap.Create;
  try
    Meas.SetSize(1, 1);
    TyConfigureMeasureFont(Meas.Canvas, AFontName, AFontSize, AWeight, APPI);
    AW := Meas.Canvas.TextWidth(disp);
    rw := TyMeasureRenderedTextWidth(disp, AFontName, AFontSize, AWeight, APPI);
    if rw > AW then Inc(GDirectRendererWins);
    if rw > AW then AW := rw;
    AH := Meas.Canvas.TextHeight('Ag');
    if AW < 0 then AW := 0;
    if AH < 1 then AH := 1;
  finally
    Meas.Free;
  end;
end;

procedure TTyCheckBoxAccess.DirectMeasure(APPI: Integer; out AW, AH: Integer);
var S: TTyStyleSet;
begin
  S := CurrentStyle;
  DirectCaptionMeasure(Caption, S.FontName, ResolveFontSize(S), S.FontWeight, APPI, AW, AH);
end;

procedure TTyRadioAccess.DirectMeasure(APPI: Integer; out AW, AH: Integer);
var S: TTyStyleSet;
begin
  S := CurrentStyle;
  DirectCaptionMeasure(Caption, S.FontName, ResolveFontSize(S), S.FontWeight, APPI, AW, AH);
end;

procedure TTyCheckBoxAccess.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  inherited RenderTo(ACanvas, ARect, APPI);
end;

procedure TTyCheckBoxAccess.CallPreferred(out AW, AH: Integer);
begin
  AW := 0; AH := 0;
  CalculatePreferredSize(AW, AH, True);
end;

procedure TTyCheckBoxAccess.CallMeasure(APPI: Integer; out AW, AH: Integer);
begin
  MeasureCaption(APPI, AW, AH);
end;

procedure TTyRadioAccess.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  inherited RenderTo(ACanvas, ARect, APPI);
end;

procedure TTyRadioAccess.CallPreferred(out AW, AH: Integer);
begin
  AW := 0; AH := 0;
  CalculatePreferredSize(AW, AH, True);
end;

procedure TTyRadioAccess.CallMeasure(APPI: Integer; out AW, AH: Integer);
begin
  MeasureCaption(APPI, AW, AH);
end;

procedure TTyCheckBoxAccess.DoKeyDown(var Key: Word; Shift: TShiftState);
begin
  KeyDown(Key, Shift);
end;

procedure TTyCheckBoxAccess.DoKeyUp(var Key: Word; Shift: TShiftState);
begin
  KeyUp(Key, Shift);
end;

function TTyCheckBoxAccess.States: TTyStateSet;
begin
  Result := CurrentStates;
end;

function TCheckBoxFontAccess.RFS: Integer; begin Result := ResolveFontSize(CurrentStyle); end;
function TCheckBoxFontAccess.StyleFontSize: Integer; begin Result := CurrentStyle.FontSize; end;

procedure TCheckBoxTest.HChange(Sender: TObject); begin Inc(FChangeCount); end;
procedure TCheckBoxTest.HRadioA(Sender: TObject); begin Inc(FRadioACount); end;
procedure TCheckBoxTest.HRadioB(Sender: TObject); begin Inc(FRadioBCount); end;

procedure TCheckBoxTest.TestTypeKey;
var
  C: TTyCheckBox;
begin
  C := TTyCheckBox.Create(nil);
  try
    AssertEquals('TyCheckBox', (C as ITyStyleable).GetStyleTypeKey);
  finally
    C.Free;
  end;
end;

procedure TCheckBoxTest.TestClickTogglesChecked;
var
  F: TCustomForm;
  C: TTyCheckBox;
begin
  F := TCustomForm.CreateNew(nil);
  try
    C := TTyCheckBox.Create(F);
    C.Parent := F;
    AssertFalse('starts unchecked', C.Checked);
    C.Click;
    AssertTrue('checked after first click', C.Checked);
    C.Click;
    AssertFalse('unchecked after second click', C.Checked);
  finally
    F.Free;
  end;
end;

procedure TCheckBoxTest.TestPaintSmoke;
var
  F: TCustomForm;
  C: TTyCheckBoxAccess;
  Bmp: TBitmap;
begin
  F := TCustomForm.CreateNew(nil);
  Bmp := TBitmap.Create;
  try
    C := TTyCheckBoxAccess.Create(F);
    C.Parent := F;
    C.Caption := 'Accept';
    C.Checked := True;
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(120, 22);
    C.RenderTo(Bmp.Canvas, Rect(0, 0, 120, 22), 96);
    AssertTrue('checkbox RenderTo executed without exception', True);
  finally
    Bmp.Free;
    F.Free;
  end;
end;

procedure TCheckBoxTest.TestDrawFrameOpacityApplied;
{ Stylesheet: background #FF0000, opacity 0.5. Render over white.
  The theme background styles the BOX (not the whole control), so:
  - a BOX-interior pixel must be a ~50% blend of red over white
    (G and B between 100 and 160 — opacity applied via DrawFrame);
  - a CAPTION-area pixel must stay pure white (no control-wide fill —
    guards the regression where DrawFrame painted S.Background full-width).
  If DrawFrame was not called at all, opacity would not apply and the
  box pixel would be full red (G=0, B=0). }
var
  Ctl: TTyStyleController;
  C: TTyCheckBoxAccess;
  Form: TForm;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  Px: TBGRAPixel;
begin
  Ctl := TTyStyleController.Create(nil);
  Form := TForm.CreateNew(nil);
  // The control composites onto its parent's background, so the parent must match
  // the white backdrop we render over (in a real app they're the same surface).
  Form.Color := clWhite;
  Bmp := TBitmap.Create;
  try
    Ctl.LoadThemeCss(
      'TyCheckBox { opacity: 0.5; background: #FF0000; border-width: 0px; }');
    C := TTyCheckBoxAccess.Create(Form);
    C.Parent := Form;
    C.Controller := Ctl;
    C.Caption := '';
    C.Checked := False;

    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(120, 22);
    // White backdrop
    Bmp.Canvas.Brush.Color := clWhite;
    Bmp.Canvas.FillRect(0, 0, 120, 22);
    C.RenderTo(Bmp.Canvas, Rect(0, 0, 120, 22), 96);

    Reread := TBGRABitmap.Create(Bmp);
    try
      // Box interior: box is 16px @96ppi at the left edge, vertically
      // centered in 22px -> spans (0,3)-(16,19); probe its middle.
      Px := Reread.GetPixel(8, 11);
      AssertTrue('box opacity: green > 100 (white bleeds through)',  Px.green > 100);
      AssertTrue('box opacity: green < 160 (not fully white)',       Px.green < 160);
      AssertTrue('box opacity: blue > 100 (white bleeds through)',   Px.blue > 100);
      AssertTrue('box opacity: blue < 160 (not fully white)',        Px.blue < 160);
      // Caption area: must remain untouched white (no control-wide fill).
      Px := Reread.GetPixel(60, 11);
      AssertTrue('caption area stays white (R)', Px.red >= 250);
      AssertTrue('caption area stays white (G)', Px.green >= 250);
      AssertTrue('caption area stays white (B)', Px.blue >= 250);
    finally
      Reread.Free;
    end;
  finally
    Bmp.Free;
    Form.Free;
    Ctl.Free;
  end;
end;

procedure TCheckBoxTest.TestDisabledClickIgnored;
var
  C: TTyCheckBox;
  R: TTyRadioButton;
begin
  C := TTyCheckBox.Create(nil);
  try
    C.Enabled := False;
    C.Click;
    AssertFalse('disabled checkbox click ignored', C.Checked);
  finally
    C.Free;
  end;
  R := TTyRadioButton.Create(nil);
  try
    R.Enabled := False;
    R.Click;
    AssertFalse('disabled radiobutton click ignored', R.Checked);
  finally
    R.Free;
  end;
end;

procedure TCheckBoxTest.TestCheckBoxShadowLocalRectAtOffset;
{ Offset-origin regression: RenderTo must pass a (0,0)-local rect to DrawFrame,
  not the caller's absolute ARect. The painter builds a (W x H) bitmap and blits
  it at ARect.Left/Top; if DrawFrame receives the absolute rect, the shadow is
  drawn at (ARect.Left, ARect.Top) inside the W x H bitmap, shifting it off the
  control and clipping it.

  Theme: zero-blur, zero-offset, opaque red shadow that fills the rounded box
  rect; background fully transparent and border-width 0 (so only the shadow
  paints). Render an 80x28 checkbox at Rect(20,5,100,33) into a 120x40 white
  bitmap.
  - With the bug: shadow shifted by (20,5) and clipped, so the control's local
    interior (host pixels just inside (20,5)) stays white.
  - With the fix: shadow fills the local box rect, so those pixels are red. }
var
  Ctl: TTyStyleController;
  C: TTyCheckBoxAccess;
  Form: TForm;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  Px: TBGRAPixel;
  X, Y, MaxRedInside: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  Form := TForm.CreateNew(nil);
  Bmp := TBitmap.Create;
  try
    Ctl.LoadThemeCss(
      'TyCheckBox { shadow: 0px 0px 0px #FF0000FF; border-width: 0px; ' +
      'background: alpha(#000000, 0); }');
    C := TTyCheckBoxAccess.Create(Form);
    C.Parent := Form;
    C.Controller := Ctl;
    C.Font.PixelsPerInch := 96;
    C.Caption := '';
    C.Checked := False;

    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(120, 40);
    Bmp.Canvas.Brush.Color := clWhite;
    Bmp.Canvas.FillRect(0, 0, 120, 40);
    { Render an 80x28 control at a non-zero origin. }
    C.RenderTo(Bmp.Canvas, Rect(20, 5, 100, 33), 96);

    Reread := TBGRABitmap.Create(Bmp);
    try
      { The 16px box sits at the control's left edge, vertically centred in 28px.
        Probe a host pixel 4px inside the control origin -> (24, 9). The shadow
        fills the box rect, so with the fix this is red; with the bug it is the
        white backdrop. }
      Px := Reread.GetPixel(24, 9);
      AssertTrue('local box interior must be red-dominant (shadow at local rect)',
        (Px.red > 200) and (Px.green < 80) and (Px.blue < 80));

      { Robustness: scan the control rect's interior for the maximum red and
        assert a clearly-red pixel exists somewhere inside the box area. }
      MaxRedInside := 0;
      for Y := 6 to 31 do
        for X := 21 to 99 do
        begin
          Px := Reread.GetPixel(X, Y);
          if (Px.green < 80) and (Px.blue < 80) and (Px.red > MaxRedInside) then
            MaxRedInside := Px.red;
        end;
      AssertTrue('max red intensity inside the control rect > 200', MaxRedInside > 200);

      { The shadow must NOT be translated past the control's right/bottom edge:
        no red pixels should appear beyond x=100 or y=33 (the control's extent),
        which is where a shifted-and-clipped shadow could never reach anyway, but
        more importantly the fill stays within the local box, not pushed outside. }
      AssertTrue('no red leak below the control (host y=37)',
        not ((Reread.GetPixel(24, 37).red > 200) and
             (Reread.GetPixel(24, 37).green < 80)));
    finally
      Reread.Free;
    end;
  finally
    Bmp.Free;
    Form.Free;
    Ctl.Free;
  end;
end;

procedure TCheckBoxTest.TestSpaceTogglesChecked;
var F: TCustomForm; C: TTyCheckBoxAccess; K: Word;
begin
  F := TCustomForm.CreateNew(nil);
  try
    C := TTyCheckBoxAccess.Create(F); C.Parent := F;
    AssertFalse('starts unchecked', C.Checked);
    K := VK_SPACE; C.DoKeyDown(K, []);
    AssertEquals('space consumed', 0, Integer(K));
    AssertFalse('#151: held down, not yet', C.Checked);
    K := VK_SPACE; C.DoKeyUp(K, []);
    AssertTrue('let go, space checked it', C.Checked);
  finally F.Free; end;
end;

procedure TCheckBoxTest.TestDisabledSpaceNoToggle;
var F: TCustomForm; C: TTyCheckBoxAccess; K: Word;
begin
  F := TCustomForm.CreateNew(nil);
  try
    C := TTyCheckBoxAccess.Create(F); C.Parent := F; C.Enabled := False;
    K := VK_SPACE; C.DoKeyDown(K, []);
    AssertFalse('disabled: not toggled', C.Checked);
  finally F.Free; end;
end;

procedure TCheckBoxTest.TestFontSizeResolvesReadableWhenThemeOmitsIt;
var C: TCheckBoxFontAccess;
begin
  C := TCheckBoxFontAccess.Create(nil);
  try
    C.Font.PixelsPerInch := 96;
    // Built-in/default skin has no font-size for TyCheckBox -> style size 0 (the bug source).
    AssertEquals('default skin TyCheckBox font-size is 0', 0, C.StyleFontSize);
    // The control must NOT draw with size 0 -> resolves a readable size.
    AssertTrue('effective font size is readable (>0)', C.RFS > 0);
  finally C.Free; end;
end;

procedure TCheckBoxTest.TestFontSizeHonorsControlFontWhenThemeOmitsIt;
var C: TCheckBoxFontAccess;
begin
  C := TCheckBoxFontAccess.Create(nil);
  try
    C.Font.Size := 14;   // OI-set font, theme has no font-size for checkbox
    AssertEquals('control Font.Size honored when theme omits font-size', 14, C.RFS);
  finally C.Free; end;
end;

procedure TCheckBoxTest.TestCheckedEntersActiveState;
{ A checked checkbox must enter tysActive so the theme's :active rule
  (accent fill + white glyph) actually resolves. Unchecked: no active. }
var
  F: TCustomForm;
  C: TTyCheckBoxAccess;
begin
  F := TCustomForm.CreateNew(nil);
  try
    C := TTyCheckBoxAccess.Create(F); C.Parent := F;
    AssertFalse('unchecked: not active', tysActive in C.States);
    C.Checked := True;
    AssertTrue('checked: enters active', tysActive in C.States);
    C.Checked := False;
    AssertFalse('unchecked again: not active', tysActive in C.States);
  finally
    F.Free;
  end;
end;

procedure TCheckBoxTest.TestCheckedBoxAccentWhiteGlyphCaptionNormal;
{ Stylesheet gives TyCheckBox a known base (white box, dark caption text) and
  :active accent fill + white glyph (mirrors the shipped theme). When checked,
  the :active state must dye ONLY the box:
  - box interior fill -> accent (#3B82F6);
  - check glyph inside the box -> a near-white pixel exists;
  - the CAPTION text colour stays DARK (NOT white) and the CAPTION background
    stays the white backdrop (NOT accent) -> proves box-only. }
var
  Ctl: TTyStyleController;
  C: TTyCheckBoxAccess;
  Form: TForm;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  Px: TBGRAPixel;
  X, Y: Integer;
  WhiteGlyphFound, DarkCaptionInkFound: Boolean;
begin
  Ctl := TTyStyleController.Create(nil);
  Form := TForm.CreateNew(nil);
  Bmp := TBitmap.Create;
  try
    // Base: white box, dark (#101010) caption/glyph ink, no padding, no border.
    // :active: accent (#3B82F6) box fill + white glyph.
    Ctl.LoadThemeCss(
      'TyCheckBox { background: #FFFFFF; color: #101010; border-width: 0px; padding: 0px; font-size: 12px; }' +
      'TyCheckBox:active { background: #3B82F6; color: #FFFFFF; }');
    C := TTyCheckBoxAccess.Create(Form);
    C.Parent := Form;
    C.Controller := Ctl;
    C.Font.PixelsPerInch := 96;
    C.Caption := 'XXXX';
    C.Checked := True;

    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(120, 22);
    Bmp.Canvas.Brush.Color := clWhite;
    Bmp.Canvas.FillRect(0, 0, 120, 22);
    C.RenderTo(Bmp.Canvas, Rect(0, 0, 120, 22), 96);

    Reread := TBGRABitmap.Create(Bmp);
    try
      // Box is 16px @96ppi at the left edge, vertically centered in 22px ->
      // spans (0,3)-(16,19). Probe near a corner that the glyph does not cover.
      Px := Reread.GetPixel(2, 5);
      AssertTrue('box fill is accent: blue-dominant',
        (Px.blue > 180) and (Px.red < 120) and (Px.green > 100) and (Px.green < 200));
      AssertEquals('box fill red = accent #3B', $3B, Px.red);
      AssertEquals('box fill green = accent #82', $82, Px.green);
      AssertEquals('box fill blue = accent #F6', $F6, Px.blue);

      // White glyph: somewhere inside the box there must be a near-white pixel
      // (the check mark), which only exists if the glyph ink is white-on-accent.
      WhiteGlyphFound := False;
      for Y := 4 to 18 do
        for X := 2 to 14 do
        begin
          Px := Reread.GetPixel(X, Y);
          if (Px.red > 230) and (Px.green > 230) and (Px.blue > 230) then
            WhiteGlyphFound := True;
        end;
      AssertTrue('white check glyph present inside accent box', WhiteGlyphFound);

      // Caption area (x >= box.Right + gap). The caption background must stay
      // the white backdrop (NOT accent) and the caption text ink must stay DARK
      // (NOT white) -> :active did not bleed into the caption.
      for X := 24 to 119 do
        for Y := 0 to 21 do
        begin
          Px := Reread.GetPixel(X, Y);
          // No accent-blue fill anywhere in the caption strip.
          AssertFalse('caption strip free of accent fill',
            (Px.blue > 180) and (Px.red < 120) and (Px.green < 200) and (Px.green > 100));
        end;
      // The dark caption ink must still render (text not whitened away).
      DarkCaptionInkFound := False;
      for X := 24 to 119 do
        for Y := 0 to 21 do
        begin
          Px := Reread.GetPixel(X, Y);
          if (Px.red < 80) and (Px.green < 80) and (Px.blue < 80) then
            DarkCaptionInkFound := True;
        end;
      AssertTrue('dark caption text ink present (caption NOT whitened)', DarkCaptionInkFound);
    finally
      Reread.Free;
    end;
  finally
    Bmp.Free;
    Form.Free;
    Ctl.Free;
  end;
end;

procedure TCheckBoxTest.TestBoxPaddingShiftsBoxRight;
{ padding:4px must inset the box's left edge by ~Scale(4). With a coloured box
  fill and a transparent left margin, the leftmost coloured column moves from
  x=0 (no padding) to x=4 (padding:4px @96ppi). }
var
  Ctl: TTyStyleController;
  C: TTyCheckBoxAccess;
  Form: TForm;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  Px: TBGRAPixel;
  X, Y, FirstFillX: Integer;
  RowHasFill: Boolean;
begin
  Ctl := TTyStyleController.Create(nil);
  Form := TForm.CreateNew(nil);
  Bmp := TBitmap.Create;
  try
    // Solid accent box (checked -> :active fill), padding 4px, no border.
    Ctl.LoadThemeCss(
      'TyCheckBox { background: #FFFFFF; color: #101010; border-width: 0px; padding: 4px; }' +
      'TyCheckBox:active { background: #3B82F6; color: #FFFFFF; }');
    C := TTyCheckBoxAccess.Create(Form);
    C.Parent := Form;
    C.Controller := Ctl;
    C.Font.PixelsPerInch := 96;
    C.Caption := '';
    C.Checked := True;

    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(120, 30);
    Bmp.Canvas.Brush.Color := clWhite;
    Bmp.Canvas.FillRect(0, 0, 120, 30);
    C.RenderTo(Bmp.Canvas, Rect(0, 0, 120, 30), 96);

    Reread := TBGRABitmap.Create(Bmp);
    try
      // Find the leftmost column that contains any accent-blue fill pixel.
      FirstFillX := -1;
      for X := 0 to 40 do
      begin
        RowHasFill := False;
        for Y := 0 to 29 do
        begin
          Px := Reread.GetPixel(X, Y);
          if (Px.blue > 180) and (Px.red < 120) then
            RowHasFill := True;
        end;
        if RowHasFill then
        begin
          FirstFillX := X;
          Break;
        end;
      end;
      AssertTrue('box fill found', FirstFillX >= 0);
      // padding:4px @96ppi -> box left inset ~4 (allow 1px AA tolerance).
      AssertTrue('box left edge shifted right by ~Scale(4)',
        (FirstFillX >= 3) and (FirstFillX <= 5));
    finally
      Reread.Free;
    end;
  finally
    Bmp.Free;
    Form.Free;
    Ctl.Free;
  end;
end;

procedure TCheckBoxTest.TestCheckBoxOnChangeFires;
{ OnChange fires once when Checked actually changes; setting the SAME value does
  NOT fire (the early-out guard); Click toggles and fires. }
var
  F: TCustomForm;
  C: TTyCheckBox;
begin
  F := TCustomForm.CreateNew(nil);
  try
    C := TTyCheckBox.Create(F);
    C.Parent := F;
    C.OnChange := @HChange;        // fails to compile until OnChange is published

    FChangeCount := 0;
    C.Checked := True;
    AssertEquals('Checked:=True fires once', 1, FChangeCount);

    FChangeCount := 0;
    C.Checked := True;             // same value -> no change, no fire
    AssertEquals('Checked:=True again (same) does not fire', 0, FChangeCount);

    FChangeCount := 0;
    C.Click;                       // True -> False, fires once
    AssertEquals('Click toggled off fires once', 1, FChangeCount);
    AssertFalse('Click toggled it off', C.Checked);
  finally
    F.Free;
  end;
end;

procedure TCheckBoxTest.TestRadioOnChangeAndSiblings;
{ Checking radio B fires B.OnChange AND the previously-checked sibling A fires its
  own OnChange (it became unchecked via UncheckSiblings). }
var
  F: TCustomForm;
  A, B: TTyRadioButton;
begin
  F := TCustomForm.CreateNew(nil);
  try
    A := TTyRadioButton.Create(F); A.Parent := F;
    B := TTyRadioButton.Create(F); B.Parent := F;
    A.OnChange := @HRadioA;        // fails to compile until OnChange is published
    B.OnChange := @HRadioB;

    FRadioACount := 0;
    A.Checked := True;
    AssertEquals('A checked fires A.OnChange once', 1, FRadioACount);

    FRadioACount := 0;
    FRadioBCount := 0;
    B.Checked := True;             // checks B, unchecks A
    AssertTrue('A unchecked by B', not A.Checked);
    AssertTrue('B checked', B.Checked);
    AssertEquals('B checked fires B.OnChange once', 1, FRadioBCount);
    AssertEquals('A unchecked (sibling) fires A.OnChange once', 1, FRadioACount);
  finally
    F.Free;
  end;
end;

procedure TCheckBoxTest.TestDefaultSize;
var C: TTyCheckBox;
begin
  C := TTyCheckBox.Create(nil);
  try
    AssertEquals('default width', 130, C.Width);
    AssertEquals('default height', 22, C.Height);
  finally
    C.Free;
  end;
end;

procedure TCheckBoxTriStateTest.TestClickCycleNoGrayed;
var cb: TTyCheckBox;
begin
  cb := TTyCheckBox.Create(nil);
  try
    cb.AllowGrayed := False;
    AssertEquals('init', Ord(cbUnchecked), Ord(cb.State));
    cb.Click; AssertEquals('->checked', Ord(cbChecked), Ord(cb.State));
    cb.Click; AssertEquals('->unchecked', Ord(cbUnchecked), Ord(cb.State));
  finally cb.Free; end;
end;

procedure TCheckBoxTriStateTest.TestClickCycleAllowGrayed;
var cb: TTyCheckBox;
begin
  cb := TTyCheckBox.Create(nil);
  try
    cb.AllowGrayed := True;
    cb.Click; AssertEquals('->checked', Ord(cbChecked), Ord(cb.State));
    cb.Click; AssertEquals('->grayed', Ord(cbGrayed), Ord(cb.State));
    cb.Click; AssertEquals('->unchecked', Ord(cbUnchecked), Ord(cb.State));
  finally cb.Free; end;
end;

procedure TCheckBoxTriStateTest.TestCheckedDerivedFromState;
var cb: TTyCheckBox;
begin
  cb := TTyCheckBox.Create(nil);
  try
    cb.State := cbChecked;   AssertTrue('checked', cb.Checked);
    cb.State := cbGrayed;    AssertFalse('grayed not Checked', cb.Checked);
    cb.State := cbUnchecked; AssertFalse('unchecked', cb.Checked);
  finally cb.Free; end;
end;

procedure TCheckBoxTriStateTest.TestSetCheckedMapsState;
var cb: TTyCheckBox;
begin
  cb := TTyCheckBox.Create(nil);
  try
    cb.Checked := True;  AssertEquals('True->cbChecked', Ord(cbChecked), Ord(cb.State));
    cb.Checked := False; AssertEquals('False->cbUnchecked', Ord(cbUnchecked), Ord(cb.State));
  finally cb.Free; end;
end;

procedure TCheckBoxTriStateTest.HChange(Sender: TObject); begin Inc(FChangeCount); end;

procedure TCheckBoxTriStateTest.TestGrayedEntersActiveState;
{ Mirrors TestCheckedEntersActiveState: a grayed checkbox must also enter
  tysActive (CurrentStates branches on FState in [cbChecked, cbGrayed]). }
var
  F: TCustomForm;
  C: TTyCheckBoxAccess;
begin
  F := TCustomForm.CreateNew(nil);
  try
    C := TTyCheckBoxAccess.Create(F); C.Parent := F;
    AssertFalse('unchecked: not active', tysActive in C.States);
    C.State := cbGrayed;
    AssertTrue('grayed: enters active', tysActive in C.States);
    C.State := cbUnchecked;
    AssertFalse('unchecked again: not active', tysActive in C.States);
  finally
    F.Free;
  end;
end;

procedure TCheckBoxTriStateTest.TestOnChangeFiresOnDirectStateSet;
{ OnChange must fire when State is set directly (SetState is the notify point);
  the existing OnChange test only exercised the Checked-setter path. Setting the
  same State value must NOT fire (early-out guard). }
var
  F: TCustomForm;
  C: TTyCheckBox;
begin
  F := TCustomForm.CreateNew(nil);
  try
    C := TTyCheckBox.Create(F); C.Parent := F;
    C.OnChange := @HChange;

    FChangeCount := 0;
    C.State := cbGrayed;
    AssertEquals('State:=cbGrayed fires once', 1, FChangeCount);

    FChangeCount := 0;
    C.State := cbGrayed;             // same value -> no change, no fire
    AssertEquals('State:=cbGrayed again (same) does not fire', 0, FChangeCount);
  finally
    F.Free;
  end;
end;

procedure TCheckBoxTriStateTest.TestGrayedRendersIndeterminateGlyph;
{ A cbGrayed checkbox must draw the indeterminate glyph into the box, so its
  box region must differ from a cbUnchecked one (which draws no glyph). Mirrors
  the pixel-sampling render tests: RenderTo into a TBitmap, reread via
  TBGRABitmap, and compare ink inside the 16px box region (0,3)-(16,19). }
var
  F: TCustomForm;
  C: TTyCheckBoxAccess;
  BmpG, BmpU: TBitmap;
  RG, RU: TBGRABitmap;
  X, Y: Integer;
  DiffFound, GrayedHasInk: Boolean;
  PgPx, PuPx: TBGRAPixel;
begin
  F := TCustomForm.CreateNew(nil);
  BmpG := TBitmap.Create;
  BmpU := TBitmap.Create;
  try
    C := TTyCheckBoxAccess.Create(F);
    C.Parent := F;
    C.Font.PixelsPerInch := 96;
    C.Caption := '';

    BmpG.PixelFormat := pf32bit; BmpG.SetSize(120, 22);
    BmpG.Canvas.Brush.Color := clWhite; BmpG.Canvas.FillRect(0, 0, 120, 22);
    C.State := cbGrayed;
    C.RenderTo(BmpG.Canvas, Rect(0, 0, 120, 22), 96);

    BmpU.PixelFormat := pf32bit; BmpU.SetSize(120, 22);
    BmpU.Canvas.Brush.Color := clWhite; BmpU.Canvas.FillRect(0, 0, 120, 22);
    C.State := cbUnchecked;
    C.RenderTo(BmpU.Canvas, Rect(0, 0, 120, 22), 96);

    RG := TBGRABitmap.Create(BmpG);
    RU := TBGRABitmap.Create(BmpU);
    try
      // Scan the box region: the grayed render must have at least one pixel that
      // differs from the unchecked render (the glyph), and non-background ink.
      DiffFound := False;
      GrayedHasInk := False;
      for Y := 3 to 18 do
        for X := 0 to 15 do
        begin
          PgPx := RG.GetPixel(X, Y);
          PuPx := RU.GetPixel(X, Y);
          if (PgPx.red <> PuPx.red) or (PgPx.green <> PuPx.green) or
             (PgPx.blue <> PuPx.blue) then
            DiffFound := True;
          if (PgPx.red < 230) or (PgPx.green < 230) or (PgPx.blue < 230) then
            GrayedHasInk := True;
        end;
      AssertTrue('grayed box differs from unchecked box (glyph drawn)', DiffFound);
      AssertTrue('grayed box region has ink (not blank white)', GrayedHasInk);
    finally
      RG.Free;
      RU.Free;
    end;
  finally
    BmpG.Free;
    BmpU.Free;
    F.Free;
  end;
end;

procedure TCheckBoxTriStateTest.TestAllowGrayedFalseStillAllowsProgrammaticGrayed;
{ LCL parity: AllowGrayed only gates the Click cycle, not programmatic State
  assignment. cbGrayed must stick even with AllowGrayed=False. }
var cb: TTyCheckBox;
begin
  cb := TTyCheckBox.Create(nil);
  try
    cb.AllowGrayed := False;
    cb.State := cbGrayed;
    AssertEquals('programmatic cbGrayed sticks', Ord(cbGrayed), Ord(cb.State));
  finally cb.Free; end;
end;

{ TCheckBoxAutoSizeTest }

const
  { A fully-specified skin so the numbers below are exact: no padding, a known font size,
    and the two indicator metrics pinned to their built-in values. }
  cCbTightCss =
    ':root { --checkbox-size: 16px; --checkbox-gap: 6px; }' +
    'TyCheckBox { background: #FFFFFF; color: #000000; border-width: 0px; padding: 0px; font-size: 12px; }';
  cRbTightCss =
    ':root { --radio-size: 16px; --radio-gap: 6px; }' +
    'TyRadioButton { background: #FFFFFF; color: #000000; border-width: 0px; padding: 0px; font-size: 12px; }';

procedure TCheckBoxAutoSizeTest.TestAutoSizeIsPublished;
{ AutoSize must be PUBLISHED on both, or it cannot be switched on from a .lfm or the
  object inspector — which is the whole point of the opt-in. }
var
  C: TTyCheckBox;
  R: TTyRadioButton;
begin
  C := TTyCheckBox.Create(nil);
  try
    AssertTrue('TTyCheckBox.AutoSize is published', IsPublishedProp(C, 'AutoSize'));
    AssertFalse('and still defaults to False (purely additive)', C.AutoSize);
  finally C.Free; end;
  R := TTyRadioButton.Create(nil);
  try
    AssertTrue('TTyRadioButton.AutoSize is published', IsPublishedProp(R, 'AutoSize'));
    AssertFalse('and still defaults to False (purely additive)', R.AutoSize);
  finally R.Free; end;
end;

procedure TCheckBoxAutoSizeTest.TestPreferredWidthGrowsWithCaption;
{ The reported case: a caption swapped at RUNTIME (a longer translation pushed in after the
  .lfm sized the control) must make the checkbox want more width, not get ellipsised. }
var
  Ctl: TTyStyleController;
  C: TTyCheckBoxAccess;
  short, long, h1, h2: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss(cCbTightCss);
    C := TTyCheckBoxAccess.Create(nil);
    try
      C.Controller := Ctl;
      C.Font.PixelsPerInch := 96;
      C.AutoSize := True;
      C.Caption := 'On';
      C.CallPreferred(short, h1);
      C.Caption := 'Send me the whole newsletter every single morning';
      C.CallPreferred(long, h2);
      AssertTrue(Format('a longer caption wants more width (%d -> %d)', [short, long]),
        long > short);
      AssertEquals('and never proposes a height', 0, h2);
    finally C.Free; end;
  finally Ctl.Free; end;
end;

procedure TCheckBoxAutoSizeTest.TestPreferredWidthIncludesIndicatorAndGap;
{ The preferred width must cover the control's OWN slots, not just the text: RenderTo lays
  out padding | box | gap | caption, so with zero padding and an empty caption the width is
  exactly box + gap. A preferred size that forgot the box would make AutoSize lie and the
  caption would still clip. }
var
  Ctl: TTyStyleController;
  C: TTyCheckBoxAccess;
  wEmpty, wText, h: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss(cCbTightCss);
    C := TTyCheckBoxAccess.Create(nil);
    try
      C.Controller := Ctl;
      C.Font.PixelsPerInch := 96;
      C.Caption := '';
      C.CallPreferred(wEmpty, h);
      AssertEquals('empty caption still reserves box(16) + gap(6)', 22, wEmpty);
      // And the caption is added on top of that slot, never instead of it.
      C.Caption := 'Yes';
      C.CallPreferred(wText, h);
      AssertTrue(Format('a caption adds to the slot (%d -> %d)', [wEmpty, wText]),
        wText > wEmpty);
    finally C.Free; end;
  finally Ctl.Free; end;
end;

procedure TCheckBoxAutoSizeTest.TestRoomierThemeWidensPreferredWidth;
{ THE ACTUAL BUG. The 'xp' skin asks for padding 5px 12px where the default asks 6px, so a
  control hand-fitted to one skin clips under the other. Same control, same caption, two
  themes through one controller: the roomier padding must yield a wider preferred width,
  and the delta must be exactly the extra padding (nothing else changed). }
var
  Ctl: TTyStyleController;
  C: TTyCheckBoxAccess;
  tight, roomy, h: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    C := TTyCheckBoxAccess.Create(nil);
    try
      C.Controller := Ctl;
      C.Font.PixelsPerInch := 96;
      C.AutoSize := True;
      C.Caption := 'Remember me';

      Ctl.LoadThemeCss(':root { --checkbox-size: 16px; --checkbox-gap: 6px; }' +
        'TyCheckBox { background: #FFFFFF; color: #000000; border-width: 0px; padding: 4px 4px; font-size: 12px; }');
      C.CallPreferred(tight, h);

      Ctl.LoadThemeCss(':root { --checkbox-size: 16px; --checkbox-gap: 6px; }' +
        'TyCheckBox { background: #FFFFFF; color: #000000; border-width: 0px; padding: 4px 30px; font-size: 12px; }');
      C.CallPreferred(roomy, h);

      AssertTrue(Format('a roomier theme widens the checkbox (%d -> %d)', [tight, roomy]),
        roomy > tight);
      // 26px more padding per side = 52px more width.
      AssertEquals('the extra width is exactly the extra padding', tight + 52, roomy);
    finally C.Free; end;
  finally Ctl.Free; end;
end;

procedure TCheckBoxAutoSizeTest.TestBiggerIndicatorMetricWidensPreferredWidth;
{ The box and the gap are skin-tunable (--checkbox-size / --checkbox-gap), so a skin that
  enlarges them must enlarge the preferred width by the same amount — proof the measure
  reads the SAME metrics the paint does instead of the built-in constants. }
var
  Ctl: TTyStyleController;
  C: TTyCheckBoxAccess;
  small, big, h: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    C := TTyCheckBoxAccess.Create(nil);
    try
      C.Controller := Ctl;
      C.Font.PixelsPerInch := 96;
      C.Caption := 'Enable';

      Ctl.LoadThemeCss(cCbTightCss);
      C.CallPreferred(small, h);

      // box 16 -> 30 (+14), gap 6 -> 10 (+4) = +18, caption untouched.
      Ctl.LoadThemeCss(':root { --checkbox-size: 30px; --checkbox-gap: 10px; }' +
        'TyCheckBox { background: #FFFFFF; color: #000000; border-width: 0px; padding: 0px; font-size: 12px; }');
      C.CallPreferred(big, h);

      AssertEquals('a bigger indicator + gap widens by exactly their delta', small + 18, big);
    finally C.Free; end;
  finally Ctl.Free; end;
end;

procedure TCheckBoxAutoSizeTest.TestPreferredHeightIsAlwaysZero;
{ WIDTH ONLY. 0 is LCL's "no preference on this axis"; proposing a height makes the control
  fight any container that pins one (that is what aborted the demo with
  "TControl.ChangeBounds loop detected"). }
var
  Ctl: TTyStyleController;
  C: TTyCheckBoxAccess;
  w, h: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss(cCbTightCss);
    C := TTyCheckBoxAccess.Create(nil);
    try
      C.Controller := Ctl;
      C.Font.PixelsPerInch := 96;
      C.Caption := '';
      C.CallPreferred(w, h);
      AssertEquals('empty caption: no height preference', 0, h);
      C.Caption := 'A rather long caption indeed';
      C.CallPreferred(w, h);
      AssertEquals('long caption: still no height preference', 0, h);
      // A vertically-padded theme must not start proposing one either.
      Ctl.LoadThemeCss('TyCheckBox { background: #FFFFFF; color: #000000; padding: 20px 4px; font-size: 12px; }');
      C.CallPreferred(w, h);
      AssertEquals('tall padding: still no height preference', 0, h);
    finally C.Free; end;
  finally Ctl.Free; end;
end;

procedure TCheckBoxAutoSizeTest.TestMnemonicMarkerAddsNoWidth;
{ '&' is drawn as an underline, not as a character, so measuring it would over-reserve. }
var
  Ctl: TTyStyleController;
  C: TTyCheckBoxAccess;
  R: TTyRadioAccess;
  plain, marked, h: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss(
      ':root { --checkbox-size: 16px; --checkbox-gap: 6px; --radio-size: 16px; --radio-gap: 6px; }' +
      'TyCheckBox { background: #FFFFFF; color: #000000; border-width: 0px; padding: 0px; font-size: 12px; }' +
      'TyRadioButton { background: #FFFFFF; color: #000000; border-width: 0px; padding: 0px; font-size: 12px; }');
    C := TTyCheckBoxAccess.Create(nil);
    try
      C.Controller := Ctl;
      C.Font.PixelsPerInch := 96;
      C.Caption := 'Save';
      C.CallPreferred(plain, h);
      C.Caption := '&Save';
      C.CallPreferred(marked, h);
      AssertEquals('checkbox: a mnemonic marker adds no width', plain, marked);
    finally C.Free; end;
    R := TTyRadioAccess.Create(nil);
    try
      R.Controller := Ctl;
      R.Font.PixelsPerInch := 96;
      R.Caption := 'Save';
      R.CallPreferred(plain, h);
      R.Caption := '&Save';
      R.CallPreferred(marked, h);
      AssertEquals('radio: a mnemonic marker adds no width', plain, marked);
    finally R.Free; end;
  finally Ctl.Free; end;
end;

procedure TCheckBoxAutoSizeTest.TestRadioPreferredWidthGrowsWithCaption;
var
  Ctl: TTyStyleController;
  R: TTyRadioAccess;
  short, long, h1, h2: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss(cRbTightCss);
    R := TTyRadioAccess.Create(nil);
    try
      R.Controller := Ctl;
      R.Font.PixelsPerInch := 96;
      R.AutoSize := True;
      R.Caption := 'A';
      R.CallPreferred(short, h1);
      R.Caption := 'Deliver on the first working day of every month';
      R.CallPreferred(long, h2);
      AssertTrue(Format('a longer caption wants more width (%d -> %d)', [short, long]),
        long > short);
      AssertEquals('and never proposes a height', 0, h2);
    finally R.Free; end;
  finally Ctl.Free; end;
end;

procedure TCheckBoxAutoSizeTest.TestRadioPreferredWidthIncludesDotAndGap;
{ Same slot rule as the checkbox: padding | dot | gap | caption. }
var
  Ctl: TTyStyleController;
  R: TTyRadioAccess;
  wEmpty, wText, h: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss(cRbTightCss);
    R := TTyRadioAccess.Create(nil);
    try
      R.Controller := Ctl;
      R.Font.PixelsPerInch := 96;
      R.Caption := '';
      R.CallPreferred(wEmpty, h);
      AssertEquals('empty caption still reserves dot(16) + gap(6)', 22, wEmpty);
      R.Caption := 'Yes';
      R.CallPreferred(wText, h);
      AssertTrue(Format('a caption adds to the slot (%d -> %d)', [wEmpty, wText]),
        wText > wEmpty);
    finally R.Free; end;
  finally Ctl.Free; end;
end;

procedure TCheckBoxAutoSizeTest.TestRadioRoomierThemeWidensPreferredWidth;
var
  Ctl: TTyStyleController;
  R: TTyRadioAccess;
  tight, roomy, h: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    R := TTyRadioAccess.Create(nil);
    try
      R.Controller := Ctl;
      R.Font.PixelsPerInch := 96;
      R.AutoSize := True;
      R.Caption := 'Monthly';

      Ctl.LoadThemeCss(':root { --radio-size: 16px; --radio-gap: 6px; }' +
        'TyRadioButton { background: #FFFFFF; color: #000000; border-width: 0px; padding: 4px 4px; font-size: 12px; }');
      R.CallPreferred(tight, h);

      Ctl.LoadThemeCss(':root { --radio-size: 16px; --radio-gap: 6px; }' +
        'TyRadioButton { background: #FFFFFF; color: #000000; border-width: 0px; padding: 4px 30px; font-size: 12px; }');
      R.CallPreferred(roomy, h);

      AssertTrue(Format('a roomier theme widens the radio (%d -> %d)', [tight, roomy]),
        roomy > tight);
      AssertEquals('the extra width is exactly the extra padding', tight + 52, roomy);
    finally R.Free; end;
  finally Ctl.Free; end;
end;

procedure TCheckBoxAutoSizeTest.TestRadioUsesItsOwnIndicatorMetrics;
{ The radio has its OWN tokens (--radio-size / --radio-gap); it must not borrow the
  checkbox's. Bumping only the checkbox tokens must leave the radio's width alone,
  and bumping the radio tokens must move it. }
var
  Ctl: TTyStyleController;
  R: TTyRadioAccess;
  base, cbOnly, rbBig, h: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    R := TTyRadioAccess.Create(nil);
    try
      R.Controller := Ctl;
      R.Font.PixelsPerInch := 96;
      R.Caption := 'Weekly';

      Ctl.LoadThemeCss(cRbTightCss);
      R.CallPreferred(base, h);

      // Only the CHECKBOX tokens move -> the radio must be unaffected.
      Ctl.LoadThemeCss(':root { --radio-size: 16px; --radio-gap: 6px; --checkbox-size: 40px; --checkbox-gap: 20px; }' +
        'TyRadioButton { background: #FFFFFF; color: #000000; border-width: 0px; padding: 0px; font-size: 12px; }');
      R.CallPreferred(cbOnly, h);
      AssertEquals('checkbox metrics do not move the radio', base, cbOnly);

      // dot 16 -> 30 (+14), gap 6 -> 10 (+4) = +18.
      Ctl.LoadThemeCss(':root { --radio-size: 30px; --radio-gap: 10px; }' +
        'TyRadioButton { background: #FFFFFF; color: #000000; border-width: 0px; padding: 0px; font-size: 12px; }');
      R.CallPreferred(rbBig, h);
      AssertEquals('its own metrics widen it by exactly their delta', base + 18, rbBig);
    finally R.Free; end;
  finally Ctl.Free; end;
end;

procedure TCheckBoxAutoSizeTest.TestRadioPreferredHeightIsAlwaysZero;
var
  Ctl: TTyStyleController;
  R: TTyRadioAccess;
  w, h: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss(cRbTightCss);
    R := TTyRadioAccess.Create(nil);
    try
      R.Controller := Ctl;
      R.Font.PixelsPerInch := 96;
      R.Caption := '';
      R.CallPreferred(w, h);
      AssertEquals('empty caption: no height preference', 0, h);
      R.Caption := 'A rather long caption indeed';
      R.CallPreferred(w, h);
      AssertEquals('long caption: still no height preference', 0, h);
      Ctl.LoadThemeCss('TyRadioButton { background: #FFFFFF; color: #000000; padding: 20px 4px; font-size: 12px; }');
      R.CallPreferred(w, h);
      AssertEquals('tall padding: still no height preference', 0, h);
    finally R.Free; end;
  finally Ctl.Free; end;
end;

{ TCheckBoxSizeFloorTest }

procedure TCheckBoxSizeFloorTest.TestMinimumHeightFitsTheCaption;
{ The floor covers the ink, and an impossible request is clamped up instead of silently
  cutting the bottom off the caption. }
var
  F: TForm;
  C: TTyCheckBoxAccess;
  tw, th: Integer;
begin
  F := TForm.CreateNew(nil);
  try
    C := TTyCheckBoxAccess.Create(F);
    C.Parent := F;
    C.Font.PixelsPerInch := 96;
    C.Caption := '新建';
    C.CallMeasure(96, tw, th);

    AssertTrue('the height floor covers the measured caption',
      C.Constraints.EffectiveMinHeight >= th);
    AssertTrue('the width floor covers it too', C.Constraints.EffectiveMinWidth >= tw);

    { Ask for something impossible; the clamp must win. }
    C.Height := 4;
    C.Width := 4;
    AssertTrue('a too-short request is clamped up', C.Height >= th);
    AssertTrue('a too-narrow request is clamped up', C.Width >= tw);
  finally
    F.Free;
  end;
end;

procedure TCheckBoxSizeFloorTest.TestMinimumWidthIsThePreferredWidth;
{ The floor must REUSE the preferred width rather than re-derive it: two copies of
  "padding + indicator + gap + caption" are two things that can drift apart, and the drift
  would show up as a caption clipped by exactly the term one of them forgot. }
var
  Ctl: TTyStyleController;
  C: TTyCheckBoxAccess;
  pw, ph: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    C := TTyCheckBoxAccess.Create(nil);
    try
      C.Controller := Ctl;
      C.Font.PixelsPerInch := 96;
      Ctl.LoadThemeCss(cCbTightCss);
      C.Caption := 'Enable background sync';
      C.Invalidate;                       // the seam a theme switch arrives on
      C.CallPreferred(pw, ph);
      AssertEquals('the width floor IS the preferred width', pw, C.Constraints.EffectiveMinWidth);
    finally C.Free; end;
  finally Ctl.Free; end;
end;

procedure TCheckBoxSizeFloorTest.TestMinimumCoversTheIndicatorToo;
{ A checkbox draws a box as well as a caption, and the box is centred on the control — so a
  control shorter than the box clips the box. With the caption's ink deliberately tiny, the
  indicator metric is what has to hold the floor up, and it is a THEME metric, so growing it
  must grow the floor. }
var
  Ctl: TTyStyleController;
  C: TTyCheckBox;
  small, big: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    C := TTyCheckBox.Create(nil);
    try
      C.Controller := Ctl;
      C.Font.PixelsPerInch := 96;
      C.Caption := 'x';
      Ctl.LoadThemeCss(':root { --checkbox-size: 16px; }' +
        'TyCheckBox { background: #FFFFFF; color: #000000; padding: 0px; font-size: 6px; }');
      C.Invalidate;
      small := C.Constraints.EffectiveMinHeight;
      AssertTrue(Format('the box (16) holds the floor up when the text is tiny (%d)', [small]),
        small >= 16);

      Ctl.LoadThemeCss(':root { --checkbox-size: 40px; }' +
        'TyCheckBox { background: #FFFFFF; color: #000000; padding: 0px; font-size: 6px; }');
      C.Invalidate;
      big := C.Constraints.EffectiveMinHeight;
      AssertTrue(Format('a bigger indicator raises the floor (%d -> %d)', [small, big]),
        big > small);
    finally C.Free; end;
  finally Ctl.Free; end;
end;

procedure TCheckBoxSizeFloorTest.TestMinimumSurvivesAHeightPinningParent;
{ The floor must NOT reopen the fight that a proposed HEIGHT once started: a child on a
  TTyToolBar proposed its own height, the bar pinned its ButtonHeight back, and LCL aborted
  with "ChangeBounds loop detected" — the demo died at startup. Constraints clamp inside
  SetBounds with no negotiation, so the bar keeps owning the height whenever the height it
  asks for is possible at all. Reaching the end of this test IS the assertion. }
var
  F: TForm;
  Bar: TTyToolBar;
  C: TTyCheckBox;
begin
  F := TForm.CreateNew(nil);
  try
    Bar := TTyToolBar.Create(F);
    Bar.Parent := F;
    Bar.ButtonHeight := 40;            // comfortably above any caption's needs
    C := TTyCheckBox.Create(Bar);
    C.Parent := Bar;
    C.Caption := '新建';
    C.AutoSize := True;
    Bar.ButtonHeight := 41;            // a loop would abort the process here
    AssertTrue('the bar asks for a height the floor can honour',
      C.Constraints.EffectiveMinHeight <= 40);
  finally
    F.Free;
  end;
end;

procedure TCheckBoxSizeFloorTest.TestSmallerFontAndPaddingLowerTheMinimum;
{ The floor is DERIVED, not a wall: shrink the font, the padding and the indicator and the
  minimum shrinks with them. That is what makes "override the CSS if you want a smaller
  checkbox" a coherent answer instead of a refusal. }
var
  F: TForm;
  Ctl: TTyStyleController;
  C: TTyCheckBox;
  big, small: Integer;
begin
  F := TForm.CreateNew(nil);
  Ctl := TTyStyleController.Create(nil);
  try
    C := TTyCheckBox.Create(F);
    C.Parent := F;
    C.Controller := Ctl;
    C.Caption := '新建';

    Ctl.LoadThemeCss(':root { --checkbox-size: 30px; }' +
      'TyCheckBox { font-size: 20px; padding: 8px; }');
    C.Invalidate;                      // the seam a theme switch arrives on
    big := C.Constraints.EffectiveMinHeight;

    Ctl.LoadThemeCss(':root { --checkbox-size: 4px; }' +
      'TyCheckBox { font-size: 8px; padding: 1px; }');
    C.Invalidate;
    small := C.Constraints.EffectiveMinHeight;

    AssertTrue(Format('a smaller font + padding + indicator lowers the floor (%d -> %d)',
      [big, small]), small < big);
  finally
    Ctl.Free;
    F.Free;
  end;
end;

procedure TCheckBoxSizeFloorTest.TestRadioMinimumHeightFitsTheCaption;
{ Same story on the radio button, whose indicator reads its own --radio-* metrics. }
var
  F: TForm;
  R: TTyRadioAccess;
  tw, th: Integer;
begin
  F := TForm.CreateNew(nil);
  try
    R := TTyRadioAccess.Create(F);
    R.Parent := F;
    R.Font.PixelsPerInch := 96;
    R.Caption := '新建';
    R.CallMeasure(96, tw, th);

    AssertTrue('the height floor covers the measured caption',
      R.Constraints.EffectiveMinHeight >= th);
    R.Height := 4;
    R.Width := 4;
    AssertTrue('a too-short request is clamped up', R.Height >= th);
    AssertTrue('a too-narrow request is clamped up', R.Width >= tw);
  finally
    F.Free;
  end;
end;

procedure TCheckBoxSizeFloorTest.TestRadioMinimumSurvivesAHeightPinningParent;
{ See TestMinimumSurvivesAHeightPinningParent: reaching the end is the assertion. }
var
  F: TForm;
  Bar: TTyToolBar;
  R: TTyRadioButton;
begin
  F := TForm.CreateNew(nil);
  try
    Bar := TTyToolBar.Create(F);
    Bar.Parent := F;
    Bar.ButtonHeight := 40;
    R := TTyRadioButton.Create(Bar);
    R.Parent := Bar;
    R.Caption := '新建';
    R.AutoSize := True;
    Bar.ButtonHeight := 41;
    AssertTrue('the bar asks for a height the floor can honour',
      R.Constraints.EffectiveMinHeight <= 40);
  finally
    F.Free;
  end;
end;

{ The caption an AutoSize checkbox measured is the caption it draws, whole: see
  test.captionfit for why the canvas alone answered short ("Try it in the previ..."). }
procedure TCheckBoxAutoSizeTest.TestAutoSizedCheckBoxDrawsItsWholeCaption;
var
  Ctl: TTyStyleController;
  Form: TForm;
  C: TTyCheckBoxAccess;
begin
  Ctl := TTyStyleController.Create(nil);
  Form := TForm.CreateNew(nil);
  try
    Form.Color := clWhite;   // the control composites onto its parent: match the white ground
    C := TTyCheckBoxAccess.Create(Form);
    C.Parent := Form;
    C.Controller := Ctl;
    C.Font.PixelsPerInch := 96;
    C.AutoSize := True;
    CheckAutoSizeDrawsWholeCaption(Ctl, C, 'TyCheckBox', @C.RenderTo, False);
  finally
    Form.Free;
    Ctl.Free;
  end;
end;

procedure TCheckBoxAutoSizeTest.TestAutoSizedRadioDrawsItsWholeCaption;
var
  Ctl: TTyStyleController;
  Form: TForm;
  R: TTyRadioAccess;
begin
  Ctl := TTyStyleController.Create(nil);
  Form := TForm.CreateNew(nil);
  try
    Form.Color := clWhite;
    R := TTyRadioAccess.Create(Form);
    R.Parent := Form;
    R.Controller := Ctl;
    R.Font.PixelsPerInch := 96;
    R.AutoSize := True;
    CheckAutoSizeDrawsWholeCaption(Ctl, R, 'TyRadioButton', @R.RenderTo, False);
  finally
    Form.Free;
    Ctl.Free;
  end;
end;

{ TCheckBoxMeasureMemoTest }

const
  { Break-free captions take the memo; the one with an authored break keeps the direct
    measure (the control draws a single line, which the block measure is not) and is here
    so that path is pinned too. '' still measures one line tall; '&&' is a literal '&'. }
  MEMO_CAPTIONS: array[0..5] of string = (
    'Remember me', 'Remember &me', '', '记住我', 'A && B', 'Two'#13#10'Lines');
  MEMO_PPIS: array[0..2] of Integer = (96, 144, 240);
  MEMO_OVERRIDES: array[0..2] of string = (
    '', 'font-family: Times New Roman; font-weight: 700', 'font-size: 20px');

procedure TCheckBoxMeasureMemoTest.SetUp;
begin
  FSavedEnabled := TyTextMeasureCacheEnabled;
  TyTextMeasureCacheEnabled := True;
  TyInvalidateTextMeasureCache;
  TyResetTextMeasureCacheStats;
end;

procedure TCheckBoxMeasureMemoTest.TearDown;
begin
  TyTextMeasureCacheEnabled := FSavedEnabled;
  TyInvalidateTextMeasureCache;
end;

procedure TCheckBoxMeasureMemoTest.TestRepeatedCheckBoxMeasureNeverReachesTheFontEngine;
{ After the first measurement, each repeat is exactly two memo lookups (the canvas block
  and the renderer width), both hits. The pre-memo body did the canvas half itself, so it
  showed ONE hit per call and no miss: misses alone cannot tell the two apart, the hit
  count can. }
var
  F: TForm;
  C: TTyCheckBoxAccess;
  w0, h0, w, h, i: Integer;
  hits, misses: Int64;
  entries: Integer;
begin
  F := TForm.CreateNew(nil);
  try
    C := TTyCheckBoxAccess.Create(F);
    C.Parent := F;
    C.Caption := 'Remember &me';
    C.CallMeasure(96, w0, h0);
    TyResetTextMeasureCacheStats;
    for i := 1 to 10 do
      C.CallMeasure(96, w, h);
    TyTextMeasureCacheStats(hits, misses, entries);
    AssertEquals('a repeat measurement must not reach the font engine', 0, misses);
    AssertEquals('both halves of every repeat come from the memo', 20, hits);
    AssertEquals('same width every time', w0, w);
    AssertEquals('same height every time', h0, h);
  finally
    F.Free;
  end;
end;

procedure TCheckBoxMeasureMemoTest.TestRepeatedRadioMeasureNeverReachesTheFontEngine;
{ The radio button's twin of the test above -- it carried its own copy of the body. }
var
  F: TForm;
  R: TTyRadioAccess;
  w0, h0, w, h, i: Integer;
  hits, misses: Int64;
  entries: Integer;
begin
  F := TForm.CreateNew(nil);
  try
    R := TTyRadioAccess.Create(F);
    R.Parent := F;
    R.Caption := 'Medium &size';
    R.CallMeasure(96, w0, h0);
    TyResetTextMeasureCacheStats;
    for i := 1 to 10 do
      R.CallMeasure(96, w, h);
    TyTextMeasureCacheStats(hits, misses, entries);
    AssertEquals('a repeat measurement must not reach the font engine', 0, misses);
    AssertEquals('both halves of every repeat come from the memo', 20, hits);
    AssertEquals('same width every time', w0, w);
    AssertEquals('same height every time', h0, h);
  finally
    F.Free;
  end;
end;

procedure TCheckBoxMeasureMemoTest.TestCheckBoxMeasureMatchesTheDirectMeasure;
{ Three readings per configuration against the direct measure: memo off, the memo's miss,
  and the memo's hit -- the hit is the only one a wrong cache entry could corrupt. }
var
  F: TForm;
  C: TTyCheckBoxAccess;
  ci, ki, oi, ew, eh, w, h: Integer;
  tag: string;
begin
  F := TForm.CreateNew(nil);
  try
    C := TTyCheckBoxAccess.Create(F);
    C.Parent := F;
    for oi := Low(MEMO_OVERRIDES) to High(MEMO_OVERRIDES) do
      for ci := Low(MEMO_CAPTIONS) to High(MEMO_CAPTIONS) do
        for ki := Low(MEMO_PPIS) to High(MEMO_PPIS) do
        begin
          C.StyleOverride := MEMO_OVERRIDES[oi];
          C.Caption := MEMO_CAPTIONS[ci];
          tag := Format('[%s] %s @%d', [MEMO_OVERRIDES[oi], MEMO_CAPTIONS[ci], MEMO_PPIS[ki]]);
          C.DirectMeasure(MEMO_PPIS[ki], ew, eh);

          TyTextMeasureCacheEnabled := False;
          C.CallMeasure(MEMO_PPIS[ki], w, h);
          AssertEquals(tag + ': width, memo off', ew, w);
          AssertEquals(tag + ': height, memo off', eh, h);

          TyTextMeasureCacheEnabled := True;
          TyInvalidateTextMeasureCache;
          C.CallMeasure(MEMO_PPIS[ki], w, h);
          AssertEquals(tag + ': width, memo miss', ew, w);
          AssertEquals(tag + ': height, memo miss', eh, h);
          C.CallMeasure(MEMO_PPIS[ki], w, h);
          AssertEquals(tag + ': width, memo hit', ew, w);
          AssertEquals(tag + ': height, memo hit', eh, h);
        end;
  finally
    F.Free;
  end;
end;

procedure TCheckBoxMeasureMemoTest.TestRadioMeasureMatchesTheDirectMeasure;
var
  F: TForm;
  R: TTyRadioAccess;
  ci, ki, oi, ew, eh, w, h: Integer;
  tag: string;
begin
  F := TForm.CreateNew(nil);
  try
    R := TTyRadioAccess.Create(F);
    R.Parent := F;
    for oi := Low(MEMO_OVERRIDES) to High(MEMO_OVERRIDES) do
      for ci := Low(MEMO_CAPTIONS) to High(MEMO_CAPTIONS) do
        for ki := Low(MEMO_PPIS) to High(MEMO_PPIS) do
        begin
          R.StyleOverride := MEMO_OVERRIDES[oi];
          R.Caption := MEMO_CAPTIONS[ci];
          tag := Format('[%s] %s @%d', [MEMO_OVERRIDES[oi], MEMO_CAPTIONS[ci], MEMO_PPIS[ki]]);
          R.DirectMeasure(MEMO_PPIS[ki], ew, eh);

          TyTextMeasureCacheEnabled := False;
          R.CallMeasure(MEMO_PPIS[ki], w, h);
          AssertEquals(tag + ': width, memo off', ew, w);
          AssertEquals(tag + ': height, memo off', eh, h);

          TyTextMeasureCacheEnabled := True;
          TyInvalidateTextMeasureCache;
          R.CallMeasure(MEMO_PPIS[ki], w, h);
          AssertEquals(tag + ': width, memo miss', ew, w);
          AssertEquals(tag + ': height, memo miss', eh, h);
          R.CallMeasure(MEMO_PPIS[ki], w, h);
          AssertEquals(tag + ': width, memo hit', ew, w);
          AssertEquals(tag + ': height, memo hit', eh, h);
        end;
  finally
    F.Free;
  end;
end;

const
  { The faces, sizes and short Latin captions test.captionfit sweeps: where the canvas and
    the renderer round apart, so the renderer's width is the one the measurement must keep.
    Under the runner's empty fallback font the two never disagree. }
  WIDER_FONTS: array[0..3] of string = ('Arial', 'Tahoma', 'Segoe UI', 'Microsoft YaHei UI');
  WIDER_CAPTIONS: array[0..9] of string = (
    'Try it in the preview', '&New', 'Open', 'Reset', 'Accent', 'Density', 'Remember me',
    'Show hidden files', 'Whole words only', 'Read only');
  WIDER_PPIS: array[0..1] of Integer = (96, 144);

procedure TCheckBoxMeasureMemoTest.TestMeasureMatchesTheDirectMeasureWhereTheRendererIsWider;
{ The captions above at the fonts captionfit probes, on both controls, against the direct
  measure (which keeps the renderer's width when it is larger). The direct measure counts
  the configurations the renderer won; with none, nothing here could tell a measurement
  that dropped the renderer max from one that kept it, and the test fails saying so. On Windows
  the two have measured alike since #199, so the renderer is put back in the quality it won in;
  Cocoa, Qt and GTK still disagree. }
var
  F: TForm;
  C: TTyCheckBoxAccess;
  R: TTyRadioAccess;
  fi, sz, wt, ci, ki, ctl, ew, eh, w, h: Integer;
  tag: string;
begin
  F := TForm.CreateNew(nil);
  {$IFDEF LCLWin32}
  TyGdiTextQualityForTest(fqCleartypeNatural);
  TyInvalidateTextMeasureCache;
  {$ENDIF}
  try
    C := TTyCheckBoxAccess.Create(F);
    C.Parent := F;
    R := TTyRadioAccess.Create(F);
    R.Parent := F;
    GDirectRendererWins := 0;
    for fi := Low(WIDER_FONTS) to High(WIDER_FONTS) do
      for sz := 9 to 13 do
        for wt := 0 to 1 do
          for ci := Low(WIDER_CAPTIONS) to High(WIDER_CAPTIONS) do
            for ki := Low(WIDER_PPIS) to High(WIDER_PPIS) do
              for ctl := 0 to 1 do
              begin
                tag := Format('%s %s %dpx weight %d "%s" @%d', [
                  BoolToStr(ctl = 0, 'check box', 'radio'), WIDER_FONTS[fi], sz,
                  400 + 300 * wt, WIDER_CAPTIONS[ci], WIDER_PPIS[ki]]);
                if ctl = 0 then
                begin
                  C.StyleOverride := Format('font-family: %s; font-size: %dpx; font-weight: %d',
                    [WIDER_FONTS[fi], sz, 400 + 300 * wt]);
                  C.Caption := WIDER_CAPTIONS[ci];
                  C.DirectMeasure(WIDER_PPIS[ki], ew, eh);
                end
                else
                begin
                  R.StyleOverride := Format('font-family: %s; font-size: %dpx; font-weight: %d',
                    [WIDER_FONTS[fi], sz, 400 + 300 * wt]);
                  R.Caption := WIDER_CAPTIONS[ci];
                  R.DirectMeasure(WIDER_PPIS[ki], ew, eh);
                end;

                TyTextMeasureCacheEnabled := True;
                TyInvalidateTextMeasureCache;
                if ctl = 0 then C.CallMeasure(WIDER_PPIS[ki], w, h)
                else R.CallMeasure(WIDER_PPIS[ki], w, h);
                AssertEquals(tag + ': width, memo miss', ew, w);
                AssertEquals(tag + ': height, memo miss', eh, h);
                if ctl = 0 then C.CallMeasure(WIDER_PPIS[ki], w, h)
                else R.CallMeasure(WIDER_PPIS[ki], w, h);
                AssertEquals(tag + ': width, memo hit', ew, w);
                AssertEquals(tag + ': height, memo hit', eh, h);
              end;
    AssertTrue('precondition: the renderer measures some caption wider than the canvas ' +
      'in at least one of the probed fonts', GDirectRendererWins > 0);
  finally
    {$IFDEF LCLWin32}
    TyGdiTextQualityForTest(fqDefault);
    TyInvalidateTextMeasureCache;
    {$ENDIF}
    F.Free;
  end;
end;

type
  { #172: an action drives Checked and GroupIndex on the check box, the radio button, the
    toggle switch and the speed button; the switch shows the action's caption and runs it from
    the keyboard. }
  TActionCheck172Test = class(TTestCase)
  private
    FForm: TForm;
    FAct: TAction;
    FRuns: Integer;
    procedure Run(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAnActionChecksTheCheckBox;
    procedure TestAnActionChecksAndGroupsTheRadioButton;
    procedure TestAnActionDrivesTheToggleSwitch;
    procedure TestTheSwitchRunsItsActionFromTheKeyboard;
    procedure TestANewSwitchHasNoCaption;
    procedure TestAnActionDrivesTheSpeedButton;
    procedure TestAControlThatWentItsOwnWayIsLeftAlone;
  end;

  TSwitch172Access = class(TTyToggleSwitch);

procedure TActionCheck172Test.Run(Sender: TObject);
begin
  Inc(FRuns);
end;

procedure TActionCheck172Test.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FAct := TAction.Create(FForm);
  FAct.ActionList := TActionList.Create(FForm);   // a grouped action unchecks the rest of its list
  FAct.Caption := 'Act';
  FAct.OnExecute := @Run;
  FRuns := 0;
end;

procedure TActionCheck172Test.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TActionCheck172Test.TestAnActionChecksTheCheckBox;
var cb: TTyCheckBox;
begin
  cb := TTyCheckBox.Create(FForm);
  cb.Parent := FForm;
  FAct.Checked := True;
  cb.Action := FAct;
  AssertTrue('the action''s Checked when it is assigned', cb.Checked);
  FAct.Checked := False;
  AssertFalse('and when it changes', cb.Checked);
  FAct.Checked := True;
  AssertTrue('back', cb.Checked);
  AssertEquals('pushing its state does not run the action', 0, FRuns);
end;

procedure TActionCheck172Test.TestAnActionChecksAndGroupsTheRadioButton;
var rb: TTyRadioButton;
begin
  rb := TTyRadioButton.Create(FForm);
  rb.Parent := FForm;
  FAct.GroupIndex := 3;
  rb.Action := FAct;
  AssertEquals('the action''s GroupIndex', 3, rb.GroupIndex);
  FAct.Checked := True;
  AssertTrue('its Checked', rb.Checked);
  FAct.GroupIndex := 4;
  AssertEquals('a new GroupIndex too', 4, rb.GroupIndex);
  AssertEquals('pushing its state does not run the action', 0, FRuns);
end;

procedure TActionCheck172Test.TestAnActionDrivesTheToggleSwitch;
var ts: TTyToggleSwitch;
begin
  ts := TTyToggleSwitch.Create(FForm);
  ts.Parent := FForm;
  ts.Action := FAct;
  AssertEquals('the action''s caption shows', 'Act', ts.Caption);
  FAct.Caption := 'Wi-Fi';
  AssertEquals('and follows it', 'Wi-Fi', ts.Caption);
  FAct.Checked := True;
  AssertTrue('the action''s Checked', ts.Checked);
  FAct.Checked := False;
  AssertFalse('both ways', ts.Checked);
  AssertEquals('pushing its state does not run the action', 0, FRuns);
end;

procedure TActionCheck172Test.TestTheSwitchRunsItsActionFromTheKeyboard;
var ts: TSwitch172Access; k: Word;
begin
  ts := TSwitch172Access.Create(FForm);
  ts.Parent := FForm;
  FAct.AutoCheck := True;
  ts.Action := FAct;
  k := VK_SPACE;
  ts.KeyDown(k, []);
  k := VK_SPACE;
  ts.KeyUp(k, []);
  AssertTrue('Space toggles it', ts.Checked);
  AssertEquals('and runs the action, as a click does', 1, FRuns);
  AssertTrue('whose AutoCheck follows', FAct.Checked);
  ts.Click;
  AssertFalse('a click toggles back', ts.Checked);
  AssertFalse('and so does the action', FAct.Checked);
end;

procedure TActionCheck172Test.TestANewSwitchHasNoCaption;
var ts: TTyToggleSwitch;
begin
  ts := TTyToggleSwitch.Create(FForm);
  ts.Name := 'Switch1';
  AssertEquals('a named switch does not take its Name as caption', '', ts.Caption);
  ts.Caption := 'On';
  AssertEquals('Caption is the control''s', 'On', TSwitch172Access(ts).Text);
end;

procedure TActionCheck172Test.TestAnActionDrivesTheSpeedButton;
var sb, sb2: TTySpeedButton;
begin
  sb := TTySpeedButton.Create(FForm);
  sb.Parent := FForm;
  sb.AllowAllUp := True;
  FAct.GroupIndex := 2;
  sb.Action := FAct;
  AssertEquals('the action''s GroupIndex', 2, sb.GroupIndex);
  FAct.Checked := True;
  AssertTrue('its Checked is Down', sb.Down);
  FAct.Checked := False;
  AssertFalse('up again', sb.Down);
  sb2 := TTySpeedButton.Create(FForm);
  sb2.Parent := FForm;
  sb2.GroupIndex := 2;
  sb2.Down := True;            // the group's pressed one
  sb.AllowAllUp := False;
  AssertFalse('setup: sb is up', sb.Down);
  FAct.Checked := True;
  AssertFalse('a button that cannot come up again is not linked, as in LCL', sb.Down);
  AssertTrue('the group keeps its pressed one', sb2.Down);
end;

procedure TActionCheck172Test.TestAControlThatWentItsOwnWayIsLeftAlone;
var cb: TTyCheckBox;
begin
  cb := TTyCheckBox.Create(FForm);
  cb.Parent := FForm;
  cb.Action := FAct;
  cb.Checked := True;          // the user's, not the action's
  FAct.Checked := True;        // the action catches up: now they agree again
  FAct.Checked := False;
  AssertFalse('agreeing again, it follows', cb.Checked);
  cb.Checked := True;
  FAct.Caption := 'x';         // some other change of the action
  AssertTrue('a change that is not Checked leaves its Checked alone', cb.Checked);
end;

{ ---- #714: the outline of an empty box ---- }

const
  { The controls' keys, and the ground each one's box stands on. }
  cBoxKeys: array[0..4] of string =
    ('TyCheckBox', 'TyRadioButton', 'TyTreeCheckBox', 'TyListViewCheckBox', 'TyGridCheckBox');
  cBoxGrounds: array[0..4] of string =
    ('TyForm', 'TyForm', 'TyTreeView', 'TyListView', 'TyGrid');

{ WCAG 2: the relative luminance of a colour, and the contrast of two. }
function Luminance(R, G, B: Byte): Double;

  function Lin(C: Byte): Double;
  begin
    Result := C / 255;
    if Result <= 0.04045 then Result := Result / 12.92
    else Result := Exp(2.4 * Ln((Result + 0.055) / 1.055));
  end;

begin
  Result := 0.2126 * Lin(R) + 0.7152 * Lin(G) + 0.0722 * Lin(B);
end;

function ContrastOf(LA, LB: Double): Double;
begin
  if LA < LB then Result := (LB + 0.05) / (LA + 0.05)
  else Result := (LA + 0.05) / (LB + 0.05);
end;

function ColorLum(C: TTyColor): Double;
begin
  Result := Luminance(TyRedOf(C), TyGreenOf(C), TyBlueOf(C));
end;

function PixelLum(const P: TBGRAPixel): Double;
begin
  Result := Luminance(P.red, P.green, P.blue);
end;

type
  TOutlineTree = class(TTyTreeView);
  TOutlineList = class(TTyListView);

procedure TCheckBoxOutlineTest.SetUp;
begin
  TyRegisterBuiltinThemes;
  FCtl := TTyStyleController.Create(nil);
end;

procedure TCheckBoxOutlineTest.TearDown;
begin
  FreeAndNil(FCtl);
end;

function TCheckBoxOutlineTest.Resolve(const AKey: string; const AStates: TTyStateSet): TTyStyleSet;
begin
  Result := FCtl.Model.ResolveStyle(AKey, '', AStates);
end;

{ At least 3:1, WCAG's measure for a control's outline, against the box's own fill and against
  what the box stands on. }
procedure TCheckBoxOutlineTest.CheckStandsOut(const AWhere, AKey, AGround: string);
var
  box, ground: TTyStyleSet;
  c: Double;
begin
  box := Resolve(AKey, []);
  ground := Resolve(AGround, []);
  AssertTrue(AWhere + ', ' + AKey + ': an outline', (tpBorderColor in box.Present)
    and (box.BorderWidth >= 1));
  { What it is painted as must not depend on how a translucent stroke is blended. }
  AssertEquals(AWhere + ', ' + AKey + ': opaque', 255, TyAlphaOf(box.BorderColor));
  c := ContrastOf(ColorLum(box.BorderColor), ColorLum(box.Background.Color));
  AssertTrue(Format('%s, %s: against the box %.2f:1', [AWhere, AKey, c]), c >= 3);
  c := ContrastOf(ColorLum(box.BorderColor), ColorLum(ground.Background.Color));
  AssertTrue(Format('%s, %s: against the %s %.2f:1', [AWhere, AKey, AGround, c]), c >= 3);
end;

procedure TCheckBoxOutlineTest.AnEmptyBoxStandsOutInTheDefaultTheme;
const
  cThemes: array[0..1] of string = ('default', 'system');
var
  i, k: Integer;
  mode: string;
begin
  for k := 0 to High(cBoxKeys) do      // no theme at all: the look compiled in
    CheckStandsOut('no theme', cBoxKeys[k], cBoxGrounds[k]);
  for i := 0 to High(cThemes) do
    for mode in TStringArray.Create('light', 'dark') do
    begin
      FCtl.ThemeName := cThemes[i];
      FCtl.Mode := mode;
      for k := 0 to High(cBoxKeys) do
        CheckStandsOut(cThemes[i] + ' ' + mode, cBoxKeys[k], cBoxGrounds[k]);
    end;
end;

procedure TCheckBoxOutlineTest.AnEmptyBoxStandsOutInTheThemeFiles;
var
  m: TTyStyleModel;
  k: Integer;
  mode, name: string;
  box: TTyStyleSet;
  c: Double;

  function ThemeFile(const AName: string): string;
  begin
    Result := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + SetDirSeparators(AName);
  end;

begin
  m := TTyStyleModel.Create;
  try
    m.LoadFromFile(ThemeFile('themes/dark.tycss'));
    for k := 0 to High(cBoxKeys) do
    begin
      box := m.ResolveStyle(cBoxKeys[k], '', []);
      c := ContrastOf(ColorLum(box.BorderColor), ColorLum(box.Background.Color));
      AssertTrue(Format('dark.tycss, %s: %.2f:1', [cBoxKeys[k], c]), c >= 3);
    end;
    { green's trees show a photo through their rows: measured against its own surface. The
      theming example has a copy of it. }
    for name in TStringArray.Create('themes/green.tycss', 'examples/classic/theming/green.tycss') do
    begin
      m.LoadFromFile(ThemeFile(name));
      for mode in TStringArray.Create('light', 'dark') do
      begin
        m.SetMode(mode);
        for k := 0 to High(cBoxKeys) do
        begin
          box := m.ResolveStyle(cBoxKeys[k], '', []);
          c := ContrastOf(ColorLum(box.BorderColor),
            ColorLum(m.ResolveColorToken('--surface', 0)));
          AssertTrue(Format('%s %s, %s: %.2f:1', [name, mode, cBoxKeys[k], c]), c >= 3);
        end;
      end;
    end;
  finally
    m.Free;
  end;
end;

function TCheckBoxOutlineTest.PaintedContrast(ABmp: TBGRABitmap; const ABox: TRect): Double;
var
  y, x: Integer;
  edge: TBGRAPixel;
  c: Double;
begin
  { half way down the left edge, where no corner rounds it off }
  y := (ABox.Top + ABox.Bottom) div 2;
  x := ABox.Left;
  edge := ABmp.GetPixel(x, y);
  Result := ContrastOf(PixelLum(edge), PixelLum(ABmp.GetPixel(x - 1, y)));
  c := ContrastOf(PixelLum(edge), PixelLum(ABmp.GetPixel((ABox.Left + ABox.Right) div 2, y)));
  if c < Result then Result := c;
end;

procedure PaintCheck(AControl: TControl; ACanvas: TCanvas; const R: TRect; APPI: Integer);
begin
  TTyCheckBoxAccess(AControl).RenderTo(ACanvas, R, APPI);
end;

procedure PaintRadio(AControl: TControl; ACanvas: TCanvas; const R: TRect; APPI: Integer);
begin
  TTyRadioAccess(AControl).RenderTo(ACanvas, R, APPI);
end;

procedure PaintTree(AControl: TControl; ACanvas: TCanvas; const R: TRect; APPI: Integer);
begin
  TOutlineTree(AControl).RenderTo(ACanvas, R, APPI);
end;

procedure PaintList(AControl: TControl; ACanvas: TCanvas; const R: TRect; APPI: Integer);
begin
  TOutlineList(AControl).RenderTo(ACanvas, R, APPI);
end;

{ AControl's picture, painted through APaint into a bitmap filled with ABack. }
function PictureOf(AControl: TControl; APaint: TOutlinePaint; ABack: TTyColor;
  APPI: Integer): TBGRABitmap;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(AControl.Width, AControl.Height);
    bmp.Canvas.Brush.Color := TyColorToLCL(ABack);
    bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
    APaint(AControl, bmp.Canvas, Rect(0, 0, bmp.Width, bmp.Height), APPI);
    Result := TBGRABitmap.Create(bmp);
  finally
    bmp.Free;
  end;
end;

{ The first box on ABmp's row AY: from where the picture stops being its ground, and as wide as
  AWidth. }
function BoxOnRow(ABmp: TBGRABitmap; AY, AFrom, AWidth: Integer): TRect;
var
  x: Integer;
  ground: TBGRAPixel;
begin
  ground := ABmp.GetPixel(AFrom, AY);
  x := AFrom;
  while (x < ABmp.Width - 1) and (ABmp.GetPixel(x, AY) = ground) do Inc(x);
  Result := Rect(x, AY - AWidth div 2, x + AWidth, AY + AWidth div 2);
end;

procedure TCheckBoxOutlineTest.TheOutlineStandsOutAsPaintedOnACheckBox;
var
  cb: TTyCheckBoxAccess;
  img: TBGRABitmap;
  mode: string;
  ppi, size: Integer;
  c: Double;
begin
  cb := TTyCheckBoxAccess.Create(nil);
  try
    cb.Controller := FCtl;
    FCtl.ThemeName := 'default';
    for mode in TStringArray.Create('light', 'dark') do
      for ppi in TIntegerDynArray.Create(96, 144) do
      begin
        FCtl.Mode := mode;
        cb.Font.PixelsPerInch := ppi;
        size := MulDiv(FCtl.Metric('--checkbox-size', 16), ppi, 96);
        cb.SetBounds(0, 0, 120, MulDiv(30, ppi, 96));
        img := PictureOf(cb, @PaintCheck, Resolve('TyForm', []).Background.Color, ppi);
        try
          c := PaintedContrast(img, BoxOnRow(img, img.Height div 2, 0, size));
          AssertTrue(Format('%s at %d ppi: %.2f:1', [mode, ppi, c]), c >= 3);
        finally
          img.Free;
        end;
      end;
  finally
    cb.Free;
  end;
end;

procedure TCheckBoxOutlineTest.TheOutlineStandsOutAsPaintedOnARadioButton;
var
  rb: TTyRadioAccess;
  img: TBGRABitmap;
  mode: string;
  c: Double;
begin
  rb := TTyRadioAccess.Create(nil);
  try
    rb.Controller := FCtl;
    rb.Font.PixelsPerInch := 144;     // a circle's edge is a whole pixel wide only from here on
    rb.SetBounds(0, 0, 120, 45);
    FCtl.ThemeName := 'default';
    for mode in TStringArray.Create('light', 'dark') do
    begin
      FCtl.Mode := mode;
      img := PictureOf(rb, @PaintRadio, Resolve('TyForm', []).Background.Color, 144);
      try
        c := PaintedContrast(img, BoxOnRow(img, img.Height div 2, 0,
          MulDiv(FCtl.Metric('--radio-size', 16), 144, 96)));
        AssertTrue(Format('%s: %.2f:1', [mode, c]), c >= 3);
      finally
        img.Free;
      end;
    end;
  finally
    rb.Free;
  end;
end;

procedure TCheckBoxOutlineTest.TheOutlineStandsOutAsPaintedInATree;
var
  t: TTyTreeView;
  img: TBGRABitmap;
  mode: string;
  c: Double;
  y: Integer;
begin
  t := TTyTreeView.Create(nil);
  try
    t.Controller := FCtl;
    t.Font.PixelsPerInch := 96;
    t.SetBounds(0, 0, 200, 80);
    t.Options := t.Options + [toCheckSupport];
    t.RootNodeCount := 1;
    t.CheckType[t.GetFirst] := ctCheckBox;
    y := t.DefaultNodeHeight div 2 + 3;       // the middle of the first row, under the frame
    FCtl.ThemeName := 'default';
    for mode in TStringArray.Create('light', 'dark') do
    begin
      FCtl.Mode := mode;
      img := PictureOf(t, @PaintTree, Resolve('TyForm', []).Background.Color, 96);
      try
        c := PaintedContrast(img, BoxOnRow(img, y, 8, 12));
        AssertTrue(Format('%s: %.2f:1', [mode, c]), c >= 3);
      finally
        img.Free;
      end;
    end;
  finally
    t.Free;
  end;
end;

procedure TCheckBoxOutlineTest.TheOutlineStandsOutAsPaintedInAList;
var
  lv: TTyListView;
  img: TBGRABitmap;
  mode: string;
  c: Double;
begin
  lv := TTyListView.Create(nil);
  try
    lv.Controller := FCtl;
    lv.Font.PixelsPerInch := 96;
    lv.SetBounds(0, 0, 200, 80);
    lv.ViewStyle := lvsList;
    lv.Checkboxes := True;
    lv.Items.Add.Caption := '';
    FCtl.ThemeName := 'default';
    for mode in TStringArray.Create('light', 'dark') do
    begin
      FCtl.Mode := mode;
      img := PictureOf(lv, @PaintList, Resolve('TyForm', []).Background.Color, 96);
      try
        c := PaintedContrast(img, BoxOnRow(img, 13, 4, 14));
        AssertTrue(Format('%s: %.2f:1', [mode, c]), c >= 3);
      finally
        img.Free;
      end;
    end;
  finally
    lv.Free;
  end;
end;

procedure TCheckBoxOutlineTest.OneTokenSetsEveryBoxUnderEveryTheme;
var
  names: TStringArray;
  i, k: Integer;
  mode: string;
begin
  names := TyBuiltinThemeNames;
  FCtl.StyleOverride := ':root { --checkbox-border: #12AB34; }';
  for i := 0 to High(names) do
    for mode in TStringArray.Create('light', 'dark') do
    begin
      FCtl.ThemeName := names[i];
      FCtl.Mode := mode;
      for k := 0 to High(cBoxKeys) do
        AssertEquals(Format('%s %s, %s', [names[i], mode, cBoxKeys[k]]), IntToHex($FF12AB34, 8),
          IntToHex(Resolve(cBoxKeys[k], []).BorderColor, 8));
    end;
end;

{ The skins imitate systems, and their check boxes had the outline of those systems: the token
  is that outline, not the text-coloured one of the default theme. }
procedure TCheckBoxOutlineTest.TheSkinsKeepTheOutlineOfTheirCheckBox;
const
  cOutlines: array[0..13, 0..2] of string = (
    ('adwaita',   'FFC0C0C0', 'FF5A5A5A'),
    ('aero',      'FF7DA2CE', 'FF46648A'),
    ('antdesign', 'FFD9D9D9', 'FF424242'),
    ('bootstrap', 'FFCED4DA', 'FF495057'),   // light: the field's frame, see the skin
    ('breeze',    'FF9DA1A5', 'FF5A5F63'),
    ('classic',   'FF808080', 'FF808080'),
    ('fluent',    'FF616161', 'FFADADAD'),
    ('macos',     'FFB0B0B0', 'FF565658'),
    ('material3', 'FF79747E', 'FF938F99'),
    ('office',    'FF8A8886', 'FF979693'),   // dark: Fluent's own counterpart of the light one
    ('ubuntu',    'FFB0B0B0', 'FF5A5A5A'),
    ('win10',     'FF333333', 'FFD5D5D5'),   // 80% black in light, 80% white in dark
    ('win11',     'FF8A8A8A', 'FF9A9A9A'),
    ('xp',        'FF7B9EBD', 'FF7B9EBD'));
var
  i, m: Integer;
begin
  for i := 0 to High(cOutlines) do
    for m := 1 to 2 do
    begin
      FCtl.ThemeName := cOutlines[i, 0];
      if m = 1 then FCtl.Mode := 'light' else FCtl.Mode := 'dark';
      AssertEquals(cOutlines[i, 0] + ' ' + FCtl.Mode + ', the check box', cOutlines[i, m],
        IntToHex(Resolve('TyCheckBox', []).BorderColor, 8));
      AssertEquals(cOutlines[i, 0] + ' ' + FCtl.Mode + ', the radio button', cOutlines[i, m],
        IntToHex(Resolve('TyRadioButton', []).BorderColor, 8));
    end;
end;

{ The systems these skins imitate give an empty box an outline of 3:1 and more. The others
  (adwaita, aero, antdesign, bootstrap, breeze, macos, ubuntu, xp) have a fainter one, as their
  systems have; --checkbox-border is what a program raises there. }
procedure TCheckBoxOutlineTest.TheseSkinsOutlinesStandOutToo;
var
  skin, mode, key: string;
  box: TTyStyleSet;
  c: Double;
begin
  for skin in TStringArray.Create('classic', 'fluent', 'material3', 'office', 'win10', 'win11',
    'showcase') do
    for mode in TStringArray.Create('light', 'dark') do
    begin
      FCtl.ThemeName := skin;
      FCtl.Mode := mode;
      for key in cBoxKeys do
      begin
        box := Resolve(key, []);
        c := ContrastOf(ColorLum(box.BorderColor), ColorLum(box.Background.Color));
        AssertTrue(Format('%s %s, %s: %.2f:1', [skin, mode, key, c]), c >= 3);
      end;
    end;
end;

procedure TCheckBoxOutlineTest.HoverStillShowsTheAccent;
var
  mode: string;
  k: Integer;
begin
  FCtl.ThemeName := 'default';
  for mode in TStringArray.Create('light', 'dark') do
  begin
    FCtl.Mode := mode;
    for k := 0 to 1 do
      AssertEquals(mode + ', ' + cBoxKeys[k],
        IntToHex(FCtl.Model.ResolveColorToken('--accent', 0), 8),
        IntToHex(Resolve(cBoxKeys[k], [tysHover]).BorderColor, 8));
  end;
end;

{ The grey of an empty box would be a rim round the accent's fill. Without a theme it is the
  look compiled in, which the skins fall back to. }
procedure TCheckBoxOutlineTest.ACheckedBoxHasTheAccentsEdge;
var
  theme, mode, where, accent: string;
begin
  for theme in TStringArray.Create('', 'default') do
    for mode in TStringArray.Create('light', 'dark') do
    begin
      if theme <> '' then FCtl.ThemeName := theme;
      FCtl.Mode := mode;
      where := '"' + theme + '" ' + mode;
      accent := IntToHex(FCtl.Model.ResolveColorToken('--accent', 0), 8);
      AssertEquals(where + ', a check box', accent,
        IntToHex(Resolve('TyCheckBox', [tysActive]).BorderColor, 8));
      AssertEquals(where + ', a radio button', accent,
        IntToHex(Resolve('TyRadioButton', [tysActive]).BorderColor, 8));
      AssertEquals(where + ', a tree', accent,
        IntToHex(Resolve('TyTreeCheckBox', [tysActive]).BorderColor, 8));
      AssertEquals(where + ', a list', accent,
        IntToHex(Resolve('TyListViewCheckBox', [tysActive]).BorderColor, 8));
      AssertEquals(where + ', a grid', accent,
        IntToHex(Resolve('TyGridCheckBox', [tysSelected]).BorderColor, 8));
    end;
end;

{ ---- the box of something disabled, as it is painted ---- }

type
  TOutlineChecks = class(TTyCheckListBox);
  TOutlineHeader = class(TTyHeaderControl);
  TOutlineGrid = class(TTyStringGrid);

{ A few pixels in: in some skins the box begins at the very edge of the control. }
procedure PaintCheckInset(AControl: TControl; ACanvas: TCanvas; const R: TRect; APPI: Integer);
begin
  TTyCheckBoxAccess(AControl).RenderTo(ACanvas, Rect(R.Left + 4, R.Top, R.Right, R.Bottom), APPI);
end;

procedure PaintRadioInset(AControl: TControl; ACanvas: TCanvas; const R: TRect; APPI: Integer);
begin
  TTyRadioAccess(AControl).RenderTo(ACanvas, Rect(R.Left + 4, R.Top, R.Right, R.Bottom), APPI);
end;

procedure PaintChecks(AControl: TControl; ACanvas: TCanvas; const R: TRect; APPI: Integer);
begin
  TOutlineChecks(AControl).RenderTo(ACanvas, R, APPI);
end;

procedure PaintHeader(AControl: TControl; ACanvas: TCanvas; const R: TRect; APPI: Integer);
begin
  TOutlineHeader(AControl).RenderTo(ACanvas, R, APPI);
end;

procedure PaintGrid(AControl: TControl; ACanvas: TCanvas; const R: TRect; APPI: Integer);
begin
  TOutlineGrid(AControl).RenderTo(ACanvas, R, APPI);
end;

procedure SetCheckBox(AControl: TControl; AOff, AOn: Boolean);
begin
  TTyCheckBox(AControl).Checked := AOn;
  AControl.Enabled := not AOff;
end;

procedure SetTree(AControl: TControl; AOff, AOn: Boolean);
const
  cState: array[Boolean] of TTyCheckState = (csUnchecked, csChecked);
begin
  with TTyTreeView(AControl) do CheckState[GetFirst] := cState[AOn];
  AControl.Enabled := not AOff;
end;

procedure SetList(AControl: TControl; AOff, AOn: Boolean);
begin
  TTyListView(AControl).Checked[0] := AOn;
  AControl.Enabled := not AOff;
end;

procedure SetListItem(AControl: TControl; AOff, AOn: Boolean);
var
  st: TTyListItemStates;
begin
  st := [];
  if AOff then Include(st, lisDisabled);
  if AOn then Include(st, lisChecked);
  TTyListView(AControl).Items[0].States := st;
end;

procedure SetCheckRow(AControl: TControl; AOff, AOn: Boolean);
begin
  TTyCheckListBox(AControl).Checked[0] := AOn;
  TTyCheckListBox(AControl).ItemEnabled[0] := not AOff;
end;

procedure SetComboRow(AControl: TControl; AOff, AOn: Boolean);
begin
  with TTyCheckComboBox(AControl.Owner) do
  begin
    Checked[0] := AOn;
    ItemEnabled[0] := not AOff;
  end;
end;

procedure SetHeader(AControl: TControl; AOff, AOn: Boolean);
begin
  TTyHeaderControl(AControl).Sections[0].Checked := AOn;
  AControl.Enabled := not AOff;
end;

procedure SetGrid(AControl: TControl; AOff, AOn: Boolean);
begin
  with TTyStringGrid(AControl) do
    if AOn then Cells[1, 1] := '1' else Cells[1, 1] := '';
  AControl.Enabled := not AOff;
end;

{ An empty box that can be clicked stands out more than one that cannot -- which is under 3:1,
  as TTyCheckBox shows its own -- and a disabled one that is checked loses the accent. In every
  theme; where the enabled outline is faint as it is (TheSkinsKeepTheOutlineOfTheirCheckBox) the
  disabled one just stays under 3:1. AKey: the box's style. The box is looked for on the
  picture's row AY, from AFrom on, and is ASize wide. AWin10Dark: what
  it stays under in that skin, where not 3:1 as in the others. }
procedure TCheckBoxOutlineTest.CheckDisabled(const AName, AKey: string; AControl: TControl;
  APaint: TOutlinePaint; ASetUp: TOutlineSetUp; AFrom, AY, ASize: Integer; AWin10Dark: Double);
var
  theme, mode, where: string;
  on_, off, most: Double;
  img: TBGRABitmap;
  box: TRect;
  ground: TTyColor;

  function Contrast(AOff: Boolean): Double;
  begin
    ASetUp(AControl, AOff, False);
    img := PictureOf(AControl, APaint, ground, 96);
    try
      box := BoxOnRow(img, AY, AFrom, ASize);
      Result := PaintedContrast(img, box);
    finally
      img.Free;
    end;
  end;

begin
  for theme in TyBuiltinThemeNames do
    for mode in TStringArray.Create('light', 'dark') do
    begin
      FCtl.ThemeName := theme;
      FCtl.Mode := mode;
      where := Format('%s, %s %s', [AName, theme, mode]);
      { a form of glass or with a picture has no colour: on the colour of the box's own well }
      ground := Resolve('TyForm', []).Background.Color;
      if TyAlphaOf(ground) < 255 then ground := Resolve('TyCheckBox', []).Background.Color;
      on_ := Contrast(False);
      off := Contrast(True);
      if (theme = 'win10') and (mode = 'dark') then most := AWin10Dark else most := 3;
      if on_ >= 3 then
        AssertTrue(Format('%s: disabled %.2f:1, enabled %.2f:1', [where, off, on_]),
          (off < most) and (off < on_ * 0.75))
      else
        AssertTrue(Format('%s: disabled %.2f:1, enabled %.2f:1', [where, off, on_]),
          off < 3);
      { checked: the fill just inside the edge -- above the middle, where no mark is --
        against the ground beside the box }
      ASetUp(AControl, True, True);
      img := PictureOf(AControl, APaint, ground, 96);
      try
        on_ := ContrastOf(PixelLum(img.GetPixel(box.Left + ASize * 5 div 12, box.Top + 3)),
          PixelLum(img.GetPixel(box.Left - 1, AY)));
        AssertTrue(Format('%s: a checked one is not filled with the accent, %.2f:1', [where, on_]),
          on_ < 1.35);
      finally
        img.Free;
      end;
    end;
end;

procedure TCheckBoxOutlineTest.ADisabledCheckBoxIsFaint;
var
  cb: TTyCheckBoxAccess;
begin
  cb := TTyCheckBoxAccess.Create(nil);
  try
    cb.Controller := FCtl;
    cb.Font.PixelsPerInch := 96;
    cb.SetBounds(0, 0, 120, 30);
    CheckDisabled('a check box', 'TyCheckBox', cb, @PaintCheckInset, @SetCheckBox, 0, 15, 16);
  finally
    cb.Free;
  end;
end;

procedure TCheckBoxOutlineTest.ADisabledTreesBoxIsFaint;
var
  t: TTyTreeView;
begin
  t := TTyTreeView.Create(nil);
  try
    t.Controller := FCtl;
    t.Font.PixelsPerInch := 96;
    t.SetBounds(0, 0, 200, 80);
    t.Options := t.Options + [toCheckSupport];
    t.RootNodeCount := 1;
    t.CheckType[t.GetFirst] := ctCheckBox;
    CheckDisabled('a tree', 'TyTreeCheckBox', t, @PaintTree, @SetTree, 8, t.DefaultNodeHeight div 2 + 3, 12);
  finally
    t.Free;
  end;
end;

{ The list itself, and one item of a list that is not. }
procedure TCheckBoxOutlineTest.ADisabledListsBoxIsFaint;
var
  lv: TTyListView;
begin
  lv := TTyListView.Create(nil);
  try
    lv.Controller := FCtl;
    lv.Font.PixelsPerInch := 96;
    lv.SetBounds(0, 0, 200, 80);
    lv.Checkboxes := True;
    lv.Items.Add.Caption := '';
    lv.ViewStyle := lvsList;
    { from the pixel beside the box: in the box, the other side of its edge was taken for the box }
    CheckDisabled('a list view', 'TyListViewCheckBox', lv, @PaintList, @SetList, 2, 11, 14);
    lv.Enabled := True;
    CheckDisabled('an item of a list view', 'TyListViewCheckBox', lv, @PaintList,
      @SetListItem, 2, 11, 14);
    lv.Header.Columns.Add.Width := 100;        // a report draws its boxes elsewhere
    lv.ViewStyle := lvsReport;
    lv.ShowColumnHeaders := False;
    CheckDisabled('an item of a report', 'TyListViewCheckBox', lv, @PaintList,
      @SetListItem, 2, 11, 14);
  finally
    lv.Free;
  end;
end;

procedure TCheckBoxOutlineTest.ADisabledCheckListRowsBoxIsFaint;
var
  l: TTyCheckListBox;
begin
  l := TTyCheckListBox.Create(nil);
  try
    l.Controller := FCtl;
    l.Font.PixelsPerInch := 96;
    l.SetBounds(0, 0, 200, 80);
    l.Items.Add('');
    CheckDisabled('a row of a check list', 'TyCheckBox', l, @PaintChecks, @SetCheckRow, 3, 13, 16);
  finally
    l.Free;
  end;
end;

{ The part and the control are one picture: the part fades by itself what the control's painter
  fades for it. On a ground that is painted in the same layer, on one that lies under it, and at
  a device scale. }
procedure TCheckBoxOutlineTest.ADisabledPartLooksLikeADisabledCheckBox;
const
  cGround: array[0..2] of TTyColor = ($FFFFFFFF, $FF202020, $FF3B82F6);
var
  cb: TTyCheckBoxAccess;
  whole, part: TBGRABitmap;
  bmp: TBitmap;
  P: TTyPainter;
  box: TRect;
  st: TCheckBoxState;
  ground: TTyColor;
  fill: TTyFill;
  scale, x, y, near: Integer;
  under: Boolean;
  a, b: TBGRAPixel;
begin
  cb := TTyCheckBoxAccess.Create(nil);
  P := TTyPainter.Create;
  try
    cb.Controller := FCtl;
    cb.Font.PixelsPerInch := 96;
    cb.SetBounds(0, 0, 40, 30);
    cb.AllowGrayed := True;
    cb.Enabled := False;
    FCtl.ThemeName := 'default';
    FCtl.Mode := 'light';
    fill := Default(TTyFill);
    fill.Kind := tfkSolid;
    for ground in cGround do
      for st in TCheckBoxState do
        for scale := 1 to 2 do
          for under := False to True do
          begin
            cb.State := st;
            fill.Color := ground;
            { the smoothed corners are blended with a ground in the layer before the fade, and
              with one under it after it }
            if under then near := 2 else near := 8;
            bmp := TBitmap.Create;
            try
              bmp.PixelFormat := pf32bit;
              bmp.SetSize(40 * scale, 30 * scale);
              bmp.Canvas.Brush.Color := TyColorToLCL(ground);
              bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
              if scale > 1 then TyForceDeviceScaleForTest(scale, True, False);
              try
                cb.RenderTo(bmp.Canvas, Rect(0, 0, 40, 30), 96);
                whole := TBGRABitmap.Create(bmp);
                box := BoxOnRow(whole, whole.Height div 2, 0, 16 * scale);
                box := Bounds(box.Left div scale, box.Top div scale, 16, 16);
                { what lies under a layer that is painted all over does not show }
                if not under then bmp.Canvas.Brush.Color := clFuchsia;
                bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
                P.BeginPaint(bmp.Canvas, Rect(0, 0, 40, 30), 96);
                if not under then P.FillBackground(Rect(0, 0, 40, 30), fill, 0);
                TyPaintCheckBoxPart(P, FCtl, box, st, False);
                P.EndPaint;
              finally
                if scale > 1 then TyForceDeviceScaleForTest(0, False);
              end;
              part := TBGRABitmap.Create(bmp);
              try
                for y := 0 to whole.Height - 1 do
                  for x := 0 to (box.Right + 2) * scale - 1 do
                  begin
                    a := whole.GetPixel(x, y);
                    b := part.GetPixel(x, y);
                    if (Abs(a.red - b.red) > near) or (Abs(a.green - b.green) > near)
                      or (Abs(a.blue - b.blue) > near) then
                      Fail(Format('%s, state %d, scale %d, under the layer %s: %d,%d is %d,%d,%d,'
                        + ' of the check box %d,%d,%d', [IntToHex(ground, 8), Ord(st), scale,
                        BoolToStr(under, True), x, y, b.red, b.green, b.blue, a.red, a.green,
                        a.blue]));
                  end;
              finally
                part.Free;
                whole.Free;
              end;
            finally
              bmp.Free;
            end;
          end;
  finally
    P.Free;
    cb.Free;
  end;
end;

{ A list that is disabled as a whole fades its rows, and a disabled row's box with them: once. }
procedure TCheckBoxOutlineTest.ADisabledRowOfADisabledListIsFadedOnce;
var
  l: TTyCheckListBox;
  img: TBGRABitmap;
  box: TRect;
  c: array[Boolean] of Double;
  off: Boolean;
begin
  l := TTyCheckListBox.Create(nil);
  try
    l.Controller := FCtl;
    l.Font.PixelsPerInch := 96;
    l.SetBounds(0, 0, 200, 80);
    l.Items.Add('');
    l.Enabled := False;
    FCtl.ThemeName := 'default';
    FCtl.Mode := 'light';
    for off := False to True do
    begin
      l.ItemEnabled[0] := not off;
      img := PictureOf(l, @PaintChecks, Resolve('TyForm', []).Background.Color, 96);
      try
        box := BoxOnRow(img, 13, 3, 16);
        c[off] := PaintedContrast(img, box);
      finally
        img.Free;
      end;
    end;
    AssertTrue(Format('faint: %.2f:1', [c[False]]), c[False] < 2.6);
    AssertEquals('no fainter with the row disabled too', c[False], c[True], 0.02);
  finally
    l.Free;
  end;
end;

procedure TCheckBoxOutlineTest.ADisabledCheckComboRowsBoxIsFaint;
var
  combo: TTyCheckComboBox;
  l: TTyCheckComboPopupList;
begin
  combo := TTyCheckComboBox.Create(nil);
  try
    combo.Controller := FCtl;
    combo.Items.Add('');
    l := TTyCheckComboPopupList.Create(combo);     // what the combo drops down
    l.Controller := FCtl;
    l.Font.PixelsPerInch := 96;
    l.SetBounds(0, 0, 200, 80);
    l.Items.Add('');
    CheckDisabled('a row of a check combo', 'TyCheckBox', l, @PaintChecks, @SetComboRow, 3, 13, 16);
  finally
    combo.Free;
  end;
end;

procedure TCheckBoxOutlineTest.ADisabledHeadersBoxIsFaint;
var
  h: TTyHeaderControl;
  r: TRect;
begin
  h := TTyHeaderControl.Create(nil);
  try
    h.Controller := FCtl;
    h.Font.PixelsPerInch := 96;
    h.SetBounds(0, 0, 200, 26);
    h.CheckBoxes := True;
    h.Sections.Add.CheckBox := True;
    h.Sections[0].Width := 120;
    r := h.SectionCheckBoxRect(0);
    CheckDisabled('a header section', 'TyCheckBox', h, @PaintHeader, @SetHeader, r.Left - 3,
      (r.Top + r.Bottom) div 2, r.Right - r.Left);
  finally
    h.Free;
  end;
end;

procedure TCheckBoxOutlineTest.ADisabledGridsBoxIsFaint;
var
  g: TTyStringGrid;
  r: TRect;
begin
  g := TTyStringGrid.Create(nil);
  try
    g.Controller := FCtl;
    g.Font.PixelsPerInch := 96;
    g.DoubleBuffered := False;
    g.SetBounds(0, 0, 240, 120);
    g.Header.Columns.Add.Width := 80;
    g.Header.Columns.Add.Width := 80;
    g.RowCount := 3;
    g.DefaultEditorKind := gekCheckBox;
    r := TOutlineGrid(g).CheckBoxRect(1, 1);        // not the cursor's cell
    { #742: a disabled grid is faded as a whole, its boxes with everything else in it. win10's
      dark outline is 80% white; at half strength that is 3.4:1. }
    CheckDisabled('a grid cell', 'TyGridCheckBox', g, @PaintGrid, @SetGrid, r.Left - 3,
      (r.Top + r.Bottom) div 2, r.Right - r.Left, 3.5);
  finally
    g.Free;
  end;
end;

{ ---- #749: radio buttons are round ---- }

procedure TRoundRadioTest.SetUp;
begin
  TyRegisterBuiltinThemes;
  FCtl := TTyStyleController.Create(nil);
end;

procedure TRoundRadioTest.TearDown;
begin
  FreeAndNil(FCtl);
end;

{ In every state, the theme files that are not built in and the denser pack included: the corner
  is at least half of the dot, which is what the control caps it at. }
procedure TRoundRadioTest.EveryThemesRadiusMakesACircle;
const
  cStates: array[0..6] of TTyStateSet = ([], [tysHover], [tysFocused], [tysActive],
    [tysActive, tysHover], [tysSelected], [tysDisabled]);
  cFiles: array[0..3] of string = ('themes/light.tycss', 'themes/dark.tycss', 'themes/green.tycss',
    'examples/classic/theming/green.tycss');
var
  square, name: string;

  procedure Check(const AWhere: string);
  var
    mode: string;
    i, r, half: Integer;
  begin
    for mode in TStringArray.Create('light', 'dark') do
    begin
      FCtl.Mode := mode;
      half := FCtl.Metric('--radio-size', 16) div 2;
      for i := 0 to High(cStates) do
      begin
        r := FCtl.Model.ResolveStyle('TyRadioButton', '', cStates[i]).BorderRadius;
        if r < half then
          square := square + Format('%s %s, state %d: %d of %d', [AWhere, mode, i, r, half])
            + LineEnding;
      end;
    end;
  end;

begin
  square := '';
  for name in TyBuiltinThemeNames do
  begin
    FCtl.ThemeName := name;
    Check(name);
  end;
  FCtl.Density := tdModern;
  Check('modern');
  FCtl.Density := tdClassic;
  for name in cFiles do
  begin
    FCtl.LoadTheme(ExtractFilePath(ParamStr(0)) + SetDirSeparators('../' + name));
    Check(name);
  end;
  AssertEquals('not round', '', square);
end;

procedure TRoundRadioTest.RoundAsPaintedInEveryTheme;
const
  cGround = TTyColor($FFFF00FF);     // no theme draws in it
  cLooks: array[0..3] of string = ('empty', 'under the pointer', 'checked', 'disabled');
var
  rb: TTyRadioAccess;
  img: TBGRABitmap;
  box: TRect;
  ground: TBGRAPixel;
  name, mode, square: string;
  look, ppi, size, d: Integer;
begin
  square := '';
  rb := TTyRadioAccess.Create(nil);
  try
    rb.Controller := FCtl;
    for name in TyBuiltinThemeNames do
      for mode in TStringArray.Create('light', 'dark') do
      begin
        FCtl.ThemeName := name;
        FCtl.Mode := mode;
        for ppi in TIntegerDynArray.Create(96, 144) do
        begin
          rb.Font.PixelsPerInch := ppi;
          rb.SetBounds(0, 0, 100, MulDiv(30, ppi, 96));
          size := MulDiv(FCtl.Metric('--radio-size', 16), ppi, 96);
          for look := 0 to High(cLooks) do
          begin
            rb.Enabled := look <> 3;
            rb.Checked := look = 2;
            if look = 1 then rb.MouseEnter else rb.MouseLeave;
            img := PictureOf(rb, @PaintRadioInset, cGround, ppi);
            try
              ground := img.GetPixel(0, 0);
              box := BoxOnRow(img, img.Height div 2, 0, size);
              AssertTrue(name + ': there is a dot', box.Left < size);
              { where a square has its corner, and one with its corners a little rounded too }
              d := size div 12;
              if (img.GetPixel(box.Left + d, box.Top + d) <> ground)
                or (img.GetPixel(box.Right - 1 - d, box.Top + d) <> ground)
                or (img.GetPixel(box.Left + d, box.Bottom - 1 - d) <> ground)
                or (img.GetPixel(box.Right - 1 - d, box.Bottom - 1 - d) <> ground) then
                square := square + Format('%s %s at %d ppi, %s', [name, mode, ppi, cLooks[look]])
                  + LineEnding;
              { and it does reach the middle of its sides }
              AssertTrue(name + ': as high as it is wide',
                (img.GetPixel(box.Left + size div 2, box.Top) <> ground)
                and (img.GetPixel(box.Left + size div 2, box.Bottom - 1) <> ground));
            finally
              img.Free;
            end;
          end;
        end;
      end;
  finally
    rb.Free;
  end;
  AssertEquals('not round', '', square);
end;

{ ---- #752: a checked box on a selected row ---- }

const
  cHostPPI = 144;     // from here on a circle's edge is a whole pixel wide too

type
  TCheckListHost = class(TBoxHost)            // checked, mixed
  protected
    function List: TTyCustomCheckListBox;
  public
    constructor Create(ACtl: TTyStyleController); override;
    function Rows: Integer; override;
    procedure Select(ARow: Integer); override;
    function Box(ARow: Integer): TRect; override;
  end;

  TDropDownHost = class(TCheckListHost)       // the list a check combo drops down
  private
    FCombo: TTyCheckComboBox;
  public
    constructor Create(ACtl: TTyStyleController); override;
    destructor Destroy; override;
  end;

  TTreeHost = class(TBoxHost)                 // a check box, a radio node
  public
    constructor Create(ACtl: TTyStyleController); override;
    function Rows: Integer; override;
    procedure Select(ARow: Integer); override;
    function Fade(AOn: Boolean): Boolean; override;
    function Box(ARow: Integer): TRect; override;
  end;

  TColumnTreeHost = class(TTreeHost)          // painted by a branch of its own
  public
    constructor Create(ACtl: TTyStyleController); override;
  end;

  TListHost = class(TBoxHost)
  public
    constructor Create(ACtl: TTyStyleController); override;
    procedure Select(ARow: Integer); override;
    function Fade(AOn: Boolean): Boolean; override;
    function Box(ARow: Integer): TRect; override;
  end;

  TReportHost = class(TListHost)
  public
    constructor Create(ACtl: TTyStyleController); override;
  end;

  TGridCellHost = class(TBoxHost)             // a check box cell
  public
    constructor Create(ACtl: TTyStyleController); override;
    procedure Select(ARow: Integer); override;
    function Fade(AOn: Boolean): Boolean; override;
    function Box(ARow: Integer): TRect; override;
  end;

  TGridTreeHost = class(TGridCellHost)        // the box of the tree column
  public
    function Box(ARow: Integer): TRect; override;
  end;

const
  cHosts: array[0..7] of TBoxHostClass = (TCheckListHost, TDropDownHost, TTreeHost,
    TColumnTreeHost, TListHost, TReportHost, TGridCellHost, TGridTreeHost);

constructor TBoxHost.Create(ACtl: TTyStyleController);
begin
  inherited Create;
  FCtl := ACtl;
end;

destructor TBoxHost.Destroy;
begin
  FControl.Free;
  inherited Destroy;
end;

function TBoxHost.Name: string;
begin
  Result := ClassName;
end;

function TBoxHost.Rows: Integer;
begin
  Result := 1;
end;

function TBoxHost.Fade(AOn: Boolean): Boolean;
begin
  Result := False;
end;

type
  THostControl = class(TWinControl);

procedure TBoxHost.Hover(ARow: Integer);
var
  r: TRect;
begin
  r := Box(ARow);
  THostControl(FControl).MouseMove([], r.Right + 4, (r.Top + r.Bottom) div 2);
end;

function TBoxHost.Picture: TBGRABitmap;
begin
  Result := PictureOf(FControl, FPaint,
    FCtl.Model.ResolveStyle('TyForm', '', []).Background.Color, cHostPPI);
end;

{ ASize wide and tall, in the middle of ARect. }
function CentredBox(const ARect: TRect; ASize: Integer): TRect;
begin
  Result.Left := ARect.Left + (ARect.Right - ARect.Left - ASize) div 2;
  Result.Top := ARect.Top + (ARect.Bottom - ARect.Top - ASize) div 2;
  Result.Right := Result.Left + ASize;
  Result.Bottom := Result.Top + ASize;
end;

constructor TCheckListHost.Create(ACtl: TTyStyleController);
begin
  inherited Create(ACtl);
  FControl := TTyCheckListBox.Create(nil);
  FPaint := @PaintChecks;
  FControl.Font.PixelsPerInch := cHostPPI;
  FControl.SetBounds(0, 0, 200, 120);
  List.Controller := ACtl;
  List.Items.Add('');
  List.Items.Add('');
  List.Items.Add('');
  List.AllowGrayed := True;
  List.State[0] := cbChecked;
  List.State[1] := cbGrayed;
end;

function TCheckListHost.List: TTyCustomCheckListBox;
begin
  Result := TTyCustomCheckListBox(FControl);
end;

function TCheckListHost.Rows: Integer;
begin
  Result := 2;
end;

procedure TCheckListHost.Select(ARow: Integer);
begin
  List.ItemIndex := ARow;
end;

function TCheckListHost.Box(ARow: Integer): TRect;
begin
  Result := TyCheckBoxSlotRect(TOutlineChecks(FControl).ItemContentRect(ARow),
    MulDiv(4, cHostPPI, 96), False, MulDiv(TOutlineChecks(FControl).CheckBoxSize, cHostPPI, 96));
end;

constructor TDropDownHost.Create(ACtl: TTyStyleController);
begin
  inherited Create(ACtl);
  FControl.Free;
  FCombo := TTyCheckComboBox.Create(nil);
  FCombo.Controller := ACtl;
  FCombo.AddItem('', cbChecked);
  FCombo.AddItem('', cbGrayed);
  FCombo.AddItem('', cbUnchecked);
  FControl := TTyCheckComboPopupList.Create(FCombo);
  FControl.Font.PixelsPerInch := cHostPPI;
  FControl.SetBounds(0, 0, 200, 120);
  List.Controller := ACtl;
  List.Items.Add('');
  List.Items.Add('');
  List.Items.Add('');
end;

destructor TDropDownHost.Destroy;
begin
  FreeAndNil(FControl);
  FCombo.Free;
  inherited Destroy;
end;

constructor TTreeHost.Create(ACtl: TTyStyleController);
var
  t: TTyTreeView;
  i: Integer;
const
  cType: array[0..1] of TTyCheckType = (ctCheckBox, ctRadioButton);
begin
  inherited Create(ACtl);
  t := TTyTreeView.Create(nil);
  FControl := t;
  FPaint := @PaintTree;
  t.Controller := ACtl;
  t.Font.PixelsPerInch := cHostPPI;
  t.SetBounds(0, 0, 200, 120);
  t.Options := t.Options + [toCheckSupport, toFullRowSelect];
  for i := 0 to 1 do
    with t.Items.Add(nil, '') do
    begin
      CheckType := cType[i];
      CheckState := csChecked;
    end;
  Fade(False);
end;

function TTreeHost.Rows: Integer;
begin
  Result := 2;
end;

function NodeAt(ATree: TTyTreeView; ARow: Integer): PTyTreeNode;
begin
  Result := ATree.GetFirst;
  if ARow > 0 then Result := ATree.GetNext(Result);
end;

procedure TTreeHost.Select(ARow: Integer);
var
  i: Integer;
begin
  with TTyTreeView(FControl) do
    for i := 0 to 1 do
      NodeSelected[NodeAt(TTyTreeView(FControl), i)] := i = ARow;
end;

function TTreeHost.Fade(AOn: Boolean): Boolean;
begin
  TTyTreeView(FControl).HideSelection := AOn;     // nothing has the focus here
  Result := True;
end;

function TTreeHost.Box(ARow: Integer): TRect;
var
  t: TTyTreeView;
  row, zone: TRect;
  part: TTyTreeHitPart;
  x, y: Integer;
begin
  t := TTyTreeView(FControl);
  if t.Header.Columns.Count > 0 then x := 0 else x := -1;
  t.GetCellRect(NodeAt(t, ARow), x, row);
  zone := Rect(-1, row.Top, -1, row.Bottom);
  y := (row.Top + row.Bottom) div 2;
  for x := row.Left to row.Right - 1 do
    if (t.GetNodeAtPoint(x, y, part) = NodeAt(t, ARow)) and (part = hpCheckBox) then
    begin
      if zone.Left < 0 then zone.Left := x;
      zone.Right := x + 1;
    end;
  Result := CentredBox(zone, MulDiv(12, cHostPPI, 96));
end;

constructor TColumnTreeHost.Create(ACtl: TTyStyleController);
begin
  inherited Create(ACtl);
  TTyTreeView(FControl).Header.Columns.Add.Width := 120;
end;

constructor TListHost.Create(ACtl: TTyStyleController);
var
  l: TTyListView;
begin
  inherited Create(ACtl);
  l := TTyListView.Create(nil);
  FControl := l;
  FPaint := @PaintList;
  l.Controller := ACtl;
  l.Font.PixelsPerInch := cHostPPI;
  l.SetBounds(0, 0, 240, 120);
  l.ViewStyle := lvsList;
  l.Checkboxes := True;
  l.Items.Add;
  l.Items.Add;
  l.Checked[0] := True;
end;

procedure TListHost.Select(ARow: Integer);
var
  i: Integer;
begin
  for i := 0 to 1 do
    TTyListView(FControl).Selected[i] := i = ARow;
end;

function TListHost.Fade(AOn: Boolean): Boolean;
begin
  TTyListView(FControl).HideSelection := AOn;
  Result := True;
end;

function TListHost.Box(ARow: Integer): TRect;
begin
  Result := TOutlineList(FControl).CheckRectForCell(TOutlineList(FControl).ItemCellRect(ARow));
end;

constructor TReportHost.Create(ACtl: TTyStyleController);
begin
  inherited Create(ACtl);
  TTyListView(FControl).ViewStyle := lvsReport;
  TTyListView(FControl).Header.Columns.Add.Width := 120;
end;

constructor TGridCellHost.Create(ACtl: TTyStyleController);
var
  g: TTyStringGrid;
  i: Integer;
begin
  inherited Create(ACtl);
  g := TTyStringGrid.Create(nil);
  FControl := g;
  FPaint := @PaintGrid;
  g.Controller := ACtl;
  g.Font.PixelsPerInch := cHostPPI;
  g.DoubleBuffered := False;
  g.SetBounds(0, 0, 300, 160);
  for i := 0 to 2 do
    g.Header.Columns.Add.Width := 60;
  g.RowCount := 4;
  with TTyGridColumn(g.Header.Columns.Items[1]) do
  begin
    UseEditorKind := True;
    EditorKind := gekCheckBox;
  end;
  g.TreeColumn := 0;
  g.TreeCheckBoxes := True;
  for i := 0 to 3 do
  begin
    g.Cells[1, i] := '1';
    g.NodeChecked[i] := True;
  end;
  g.SelectionMode := gsmRow;
  g.Col := 2;                    // the cursor's own cell keeps its look
end;

procedure TGridCellHost.Select(ARow: Integer);
begin
  if ARow < 0 then ARow := 3;    // a grid always has a selected row: one nobody looks at
  TTyStringGrid(FControl).SelectRows(ARow, ARow);
end;

function TGridCellHost.Fade(AOn: Boolean): Boolean;
begin
  TTyStringGrid(FControl).HideSelectionWhenInactive := AOn;
  Result := True;
end;

function TGridCellHost.Box(ARow: Integer): TRect;
begin
  Result := TOutlineGrid(FControl).CheckBoxRect(1, ARow);
end;

function TGridTreeHost.Box(ARow: Integer): TRect;
begin
  Result := CentredBox(TTyStringGrid(FControl).TreeCheckRect(ARow), MulDiv(12, cHostPPI, 96));
end;

{ How much ABox stands out from the row it is on, half way down its left side and half way along its
  top: the better of its edge, two pixels here, and the fill behind it. A check mark is further in. }
function EdgeAgainstRow(ABmp: TBGRABitmap; const ABox: TRect): Double;
var
  mx, my, d: Integer;
  row, left, top: Double;
begin
  mx := (ABox.Left + ABox.Right) div 2;
  my := (ABox.Top + ABox.Bottom) div 2;
  row := PixelLum(ABmp.GetPixel(ABox.Right + 2, my));      // where nothing else is drawn
  left := 1;
  top := 1;
  for d := 0 to 2 do
  begin
    left := Max(left, ContrastOf(PixelLum(ABmp.GetPixel(ABox.Left + d, my)), row));
    top := Max(top, ContrastOf(PixelLum(ABmp.GetPixel(mx, ABox.Top + d)), row));
  end;
  Result := Min(left, top);
end;

{ How much the mark in the middle of ABox stands out from what is round it there. }
function MarkAgainstBox(ABmp: TBGRABitmap; const ABox: TRect): Double;
var
  x, y, q: Integer;
  l, low, high: Double;
begin
  q := (ABox.Right - ABox.Left) div 4;
  low := 1;
  high := 0;
  for y := ABox.Top + q to ABox.Bottom - 1 - q do
    for x := ABox.Left + q to ABox.Right - 1 - q do
    begin
      l := PixelLum(ABmp.GetPixel(x, y));
      low := Min(low, l);
      high := Max(high, l);
    end;
  Result := ContrastOf(low, high);
end;

{ The pixels of ABox that differ. Its corners, where the row shows through the rounding -- all but
  a cross through a circle --, are left out. }
function BoxPixelsThatDiffer(A, B: TBGRABitmap; const ABox: TRect): Integer;
var
  x, y, q: Integer;
begin
  Result := 0;
  q := (ABox.Right - ABox.Left) div 3;
  for y := ABox.Top to ABox.Bottom - 1 do
    for x := ABox.Left to ABox.Right - 1 do
      if ((x >= ABox.Left + q) and (x < ABox.Right - q))
         or ((y >= ABox.Top + q) and (y < ABox.Bottom - q)) then
        if A.GetPixel(x, y) <> B.GetPixel(x, y) then Inc(Result);
end;

function WindowsAccent: string;
begin
  Result := '#0067C0';      // a dark one in the dark mode too; not what this machine is set to
end;

procedure TCheckedBoxOnSelectionTest.SetUp;
begin
  TyRegisterBuiltinThemes;
  FCtl := TTyStyleController.Create(nil);
end;

procedure TCheckedBoxOnSelectionTest.TearDown;
begin
  FreeAndNil(FCtl);
end;

procedure TCheckedBoxOnSelectionTest.EachHost(AStep: TBoxHostStep);
var
  themes: TStringArray;
  theme, mode: string;
  k: Integer;
  host: TBoxHost;
  saved: TTySystemAccentHook;
begin
  themes := TyBuiltinThemeNames;
  for theme in TStringArray.Create('light.tycss', 'dark.tycss', 'auto.tycss', 'green.tycss') do
  begin
    SetLength(themes, Length(themes) + 1);
    themes[High(themes)] := theme;
  end;
  saved := TySystemAccentHook;
  TySystemAccentHook := @WindowsAccent;
  try
    for k := 0 to High(cHosts) do
    begin
      host := cHosts[k].Create(FCtl);
      try
        for theme in themes do
        begin
          if Pos('.tycss', theme) > 0 then
            FCtl.LoadTheme(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'themes'
              + PathDelim + theme)
          else
            FCtl.ThemeName := theme;
          for mode in TStringArray.Create('light', 'dark') do
          begin
            FCtl.Mode := mode;
            AStep(host, theme, theme + ' ' + mode + ', ' + host.Name);
          end;
        end;
      finally
        host.Free;
      end;
    end;
  finally
    TySystemAccentHook := saved;
  end;
end;

{ At least 3:1 between the box and the row, WCAG's measure for a control's outline; the mark is
  still there. }
procedure TCheckedBoxOnSelectionTest.CanBeSeen(AHost: TBoxHost; const ATheme, AWhere: string);
var
  plain, sel: TBGRABitmap;
  row: Integer;
  box: TRect;
  c: Double;
begin
  AHost.Select(-1);
  plain := AHost.Picture;
  try
    for row := 0 to AHost.Rows - 1 do
    begin
      AHost.Select(row);
      box := AHost.Box(row);
      sel := AHost.Picture;
      try
        AssertTrue(AWhere + ': setup: the row is highlighted',
          sel.GetPixel(box.Right + 2, box.Top + 4) <> plain.GetPixel(box.Right + 2, box.Top + 4));
        c := EdgeAgainstRow(sel, box);
        AssertTrue(Format('%s, row %d: the box against the row, %.2f:1', [AWhere, row, c]), c >= 3);
        c := MarkAgainstBox(sel, box);
        AssertTrue(Format('%s, row %d: the mark in the box, %.2f:1', [AWhere, row, c]), c >= 2);
      finally
        sel.Free;
      end;
    end;
  finally
    plain.Free;
  end;
end;

procedure TCheckedBoxOnSelectionTest.LooksAsOnAnyRow(AHost: TBoxHost; const ATheme, AWhere: string);
var
  plain, sel: TBGRABitmap;
  row: Integer;
begin
  if not AHost.Fade(True) then Exit;
  AHost.Select(-1);
  plain := AHost.Picture;
  try
    for row := 0 to AHost.Rows - 1 do
    begin
      AHost.Select(row);
      sel := AHost.Picture;
      try
        AssertEquals(Format('%s, row %d', [AWhere, row]), 0,
          BoxPixelsThatDiffer(sel, plain, AHost.Box(row)));
      finally
        sel.Free;
      end;
    end;
  finally
    plain.Free;
  end;
end;

procedure TCheckedBoxOnSelectionTest.ACheckedBoxCanBeSeen;
begin
  EachHost(@CanBeSeen);
end;

{ The selection hidden, or paler, because something else has the focus. }
procedure TCheckedBoxOnSelectionTest.WithoutTheHighlightItLooksAsOnAnyRow;
begin
  EachHost(@LooksAsOnAnyRow);
end;

{ The selection is a wash over a cell the program has coloured, not a fill. }
procedure TCheckedBoxOnSelectionTest.ACellWithItsOwnColourKeepsThePlainBox;
var
  k: Integer;
  host: TBoxHost;
  plain, sel: TBGRABitmap;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  for k := 0 to High(cHosts) do
    if cHosts[k].InheritsFrom(TGridCellHost) then
    begin
      host := cHosts[k].Create(FCtl);
      try
        TTyStringGrid(host.FControl).CellColors[0, 0] := TyRGB(255, 240, 180);
        TTyStringGrid(host.FControl).CellColors[1, 0] := TyRGB(255, 240, 180);
        host.Select(-1);
        plain := host.Picture;
        host.Select(0);
        sel := host.Picture;
        try
          AssertTrue('setup: the wash is there', sel.GetPixel(host.Box(0).Right + 2, host.Box(0).Top)
            <> plain.GetPixel(host.Box(0).Right + 2, host.Box(0).Top));
          AssertEquals(host.Name, 0, BoxPixelsThatDiffer(sel, plain, host.Box(0)));
        finally
          sel.Free;
          plain.Free;
        end;
      finally
        host.Free;
      end;
    end;
end;

{ The cell of the cursor stands out of a selected row by taking none of the fill (#60). }
procedure TCheckedBoxOnSelectionTest.TheCursorsCellKeepsThePlainBox;
var
  k: Integer;
  host: TBoxHost;
  plain, sel: TBGRABitmap;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  for k := 0 to High(cHosts) do
    if cHosts[k].InheritsFrom(TGridCellHost) then
    begin
      host := cHosts[k].Create(FCtl);
      try
        host.Select(-1);
        plain := host.Picture;
        if host is TGridTreeHost then
          TTyStringGrid(host.FControl).Col := 0
        else
          TTyStringGrid(host.FControl).Col := 1;
        TTyStringGrid(host.FControl).Row := 0;       // selects the row with it
        sel := host.Picture;
        try
          AssertTrue('setup: the row is selected',
            TTyStringGrid(host.FControl).IsCellSelected(2, 0));
          AssertEquals(host.Name, 0, BoxPixelsThatDiffer(sel, plain, host.Box(0)));
        finally
          sel.Free;
          plain.Free;
        end;
      finally
        host.Free;
      end;
    end;
end;

{ Without toFullRowSelect the box is not on the highlight (#71). }
procedure TCheckedBoxOnSelectionTest.ATreeThatHighlightsTheCaptionKeepsThePlainBox;
var
  k, row: Integer;
  host: TBoxHost;
  plain, sel: TBGRABitmap;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  for k := 0 to High(cHosts) do
    if cHosts[k].InheritsFrom(TTreeHost) then
    begin
      host := cHosts[k].Create(FCtl);
      try
        with TTyTreeView(host.FControl) do Options := Options - [toFullRowSelect];
        for row := 0 to host.Rows - 1 do
        begin
          host.Select(-1);
          plain := host.Picture;
          host.Select(row);
          sel := host.Picture;
          try
            AssertEquals(Format('%s, row %d', [host.Name, row]), 0,
              BoxPixelsThatDiffer(sel, plain, host.Box(row)));
          finally
            sel.Free;
            plain.Free;
          end;
        end;
      finally
        host.Free;
      end;
    end;
end;

{ One rule for all of them, in a style sheet of the program, over a theme that says something else;
  and it changes what it names, no more. }
procedure TCheckedBoxOnSelectionTest.AThemeChangesItWithOneRule;
var
  k, row: Integer;
  host: TBoxHost;
  before, after: TBGRABitmap;
  box: TRect;
  p: TBGRAPixel;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  for k := 0 to High(cHosts) do
  begin
    host := cHosts[k].Create(FCtl);
    try
      for row := 0 to host.Rows - 1 do
      begin
        host.Select(row);
        box := host.Box(row);
        FCtl.StyleOverride := '';
        before := host.Picture;
        FCtl.StyleOverride := 'TyCheckBoxOnSelection:active, TyTreeCheckBoxOnSelection:active, '
          + 'TyListViewCheckBoxOnSelection:active, TyGridCheckBoxOnSelection:selected '
          + '{ border-color: #FF00FF; }';
        after := host.Picture;
        try
          p := after.GetPixel((box.Left + box.Right) div 2, box.Top + 1);
          AssertTrue(Format('%s, row %d: the edge, %d %d %d', [host.Name, row, p.red, p.green, p.blue]),
            (p.red > 180) and (p.green < 100) and (p.blue > 180));
          AssertEquals(host.Name + ': the mark is left alone', MarkAgainstBox(before, box),
            MarkAgainstBox(after, box), 0.001);
        finally
          after.Free;
          before.Free;
        end;
      end;
    finally
      host.Free;
    end;
  end;
end;

{ The hovered cell of a selection has a fill of its own (TyGridCellSelectedHover): in antdesign,
  whose selection is pale, the full accent. And with the whole row hovered. }
procedure TCheckedBoxOnSelectionTest.UnderThePointerItCanBeSeenToo;
var
  k: Integer;
  theme, mode, where, wide: string;
  host: TBoxHost;
  img: TBGRABitmap;
  c: Double;
begin
  for k := 0 to High(cHosts) do
  begin
    host := cHosts[k].Create(FCtl);
    try
      for theme in TStringArray.Create('default', 'antdesign', 'breeze', 'macos') do
        for mode in TStringArray.Create('light', 'dark') do
          for wide in TStringArray.Create('', '--grid-hover: row;') do
          begin
            if (wide <> '') and not (host is TGridCellHost) then Continue;
            FCtl.ThemeName := theme;
            FCtl.Mode := mode;
            if host is TGridCellHost then TTyStringGrid(host.FControl).StyleOverride := wide;
            host.Select(0);
            host.Hover(0);
            img := host.Picture;
            try
              where := Format('%s %s, %s %s', [theme, mode, host.Name, wide]);
              c := EdgeAgainstRow(img, host.Box(0));
              AssertTrue(Format('%s: the box against the row, %.2f:1', [where, c]), c >= 3);
            finally
              img.Free;
            end;
          end;
    finally
      host.Free;
    end;
  end;
end;

const
  cSelections = 'TyListItem:active { background: %0:s; color: %1:s; } '
    + 'TyTreeNode:selected { background: %0:s; color: %1:s; } '
    + 'TyListViewItem:selected { background: %0:s; color: %1:s; } '
    + 'TyGridCell:selected { background: %0:s; color: %1:s; } ';
  { a checked box that is white with an edge and a mark in the accent }
  cWhiteBoxes = 'TyCheckBox:active { background: #FFFFFF; color: #3B82F6; border-color: #3B82F6; } '
    + 'TyTreeCheckBox:active { background: #FFFFFF; color: #3B82F6; border-color: #3B82F6; } '
    + 'TyListViewCheckBox:active { background: #FFFFFF; color: #3B82F6; border-color: #3B82F6; } '
    + 'TyGridCheckBox:selected { background: #FFFFFF; color: #3B82F6; border-color: #3B82F6; } ';

{ The style sheet of a program written before the rule existed, over a theme that does not write it:
  every checked box on a selected row looks as on any other one. }
procedure TCheckedBoxOnSelectionTest.CheckUnchanged(const AWhat, ACss: string);
var
  k, row: Integer;
  host: TBoxHost;
  plain, sel: TBGRABitmap;
  box: TRect;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  FCtl.StyleOverride := ACss;
  for k := 0 to High(cHosts) do
  begin
    host := cHosts[k].Create(FCtl);
    try
      host.Select(-1);
      plain := host.Picture;
      try
        for row := 0 to host.Rows - 1 do
        begin
          host.Select(row);
          sel := host.Picture;
          try
            AssertTrue(AWhat + ': setup: the row is selected',
              sel.GetPixel(host.Box(row).Right + 2, host.Box(row).Top + 4)
              <> plain.GetPixel(host.Box(row).Right + 2, host.Box(row).Top + 4));
            box := host.Box(row);
            { the outermost pixels of a radio node's ring are half the row's }
            if (host is TTreeHost) and (row = 1) then
              box := Rect(box.Left + 1, (box.Top + box.Bottom) div 2 - 2, box.Right - 1,
                (box.Top + box.Bottom) div 2 + 2);
            AssertEquals(Format('%s, %s, row %d', [AWhat, host.Name, row]), 0,
              BoxPixelsThatDiffer(sel, plain, box));
          finally
            sel.Free;
          end;
        end;
      finally
        plain.Free;
      end;
    finally
      host.Free;
    end;
  end;
end;

{ The edge that reads on the accent is white: on a pale row it takes away the edge the box has. }
procedure TCheckedBoxOnSelectionTest.APaleSelectionOfAUsersThemeKeepsThePlainBox;
begin
  CheckUnchanged('boxes filled with the accent', Format(cSelections, ['#DBEAFE', '#1E3A8A']));
  CheckUnchanged('white boxes', Format(cSelections, ['#DBEAFE', '#1E3A8A']) + cWhiteBoxes);
  { under 3:1, and a white edge would be less still }
  CheckUnchanged('a stronger selection', Format(cSelections, ['#BFDBFE', '#1E3A8A']));
end;

{ An edge in white would stand out even more here, but the box needs none. }
procedure TCheckedBoxOnSelectionTest.AStrongSelectionThatIsNotTheAccentKeepsThePlainBox;
begin
  CheckUnchanged('a dark selection', Format(cSelections, ['#101828', '#FFFFFF']));
end;

{ A selection that is a wash of the accent is as strong as its alpha makes it on the ground of the
  control: at 0.10 the box is as anywhere, at 0.9 it needs its edge. }
procedure TCheckedBoxOnSelectionTest.ATranslucentSelectionIsMeasuredOverItsGround;
var
  k: Integer;
  host: TBoxHost;
  img: TBGRABitmap;
  c: Double;
begin
  CheckUnchanged('a light wash', Format(cSelections, ['alpha(#3B82F6, 0.10)', '#1E3A8A']));
  FCtl.StyleOverride := Format(cSelections, ['alpha(#3B82F6, 0.92)', '#FFFFFF']);
  for k := 0 to High(cHosts) do
  begin
    host := cHosts[k].Create(FCtl);
    try
      host.Select(0);
      img := host.Picture;
      try
        c := EdgeAgainstRow(img, host.Box(0));
        AssertTrue(Format('a strong wash, %s: the box against the row, %.2f:1', [host.Name, c]), c >= 3);
      finally
        img.Free;
      end;
    finally
      host.Free;
    end;
  end;
end;

{ Also where the box could do without it. }
procedure TCheckedBoxOnSelectionTest.ARuleOfTheThemeAppliesAsItStands;
var
  k: Integer;
  host: TBoxHost;
  img: TBGRABitmap;
  box: TRect;
  p: TBGRAPixel;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  FCtl.StyleOverride := Format(cSelections, ['#DBEAFE', '#1E3A8A'])
    + 'TyCheckBoxOnSelection:active, TyTreeCheckBoxOnSelection:active, '
    + 'TyListViewCheckBoxOnSelection:active, TyGridCheckBoxOnSelection:selected '
    + '{ border-color: #FFF0F0; }';
  for k := 0 to High(cHosts) do
  begin
    host := cHosts[k].Create(FCtl);
    try
      host.Select(0);
      box := host.Box(0);
      img := host.Picture;
      try
        p := img.GetPixel((box.Left + box.Right) div 2, box.Top + 1);
        AssertTrue(Format('%s: %d %d %d', [host.Name, p.red, p.green, p.blue]),
          (p.red > 245) and (p.green > 225) and (p.blue > 225) and (p.blue < 250));
      finally
        img.Free;
      end;
    finally
      host.Free;
    end;
  end;
end;

{ classic's checked box is white with a black mark in a grey edge, on navy: no edge has to help. }
procedure TCheckedBoxOnSelectionTest.ABoxWhoseFillCanBeSeenKeepsItsEdge;
var
  host: TBoxHost;
  plain, sel: TBGRABitmap;
begin
  FCtl.ThemeName := 'classic';
  FCtl.Mode := 'light';
  host := TCheckListHost.Create(FCtl);
  try
    host.Select(-1);
    plain := host.Picture;
    host.Select(0);
    sel := host.Picture;
    try
      AssertEquals('pixels that differ', 0, BoxPixelsThatDiffer(sel, plain, host.Box(0)));
    finally
      plain.Free;
      sel.Free;
    end;
  finally
    host.Free;
  end;
end;

{ There is no one colour to measure against, so the rule applies. }
procedure TCheckedBoxOnSelectionTest.OnAGradientTheEdgeIsThere;
var
  k: Integer;
  host: TBoxHost;
  img: TBGRABitmap;
  box: TRect;
  p: TBGRAPixel;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  FCtl.StyleOverride := Format(cSelections, ['linear-gradient(90deg, #3B82F6, #2563EB)', '#FFFFFF']);
  for k := 0 to High(cHosts) do
  begin
    host := cHosts[k].Create(FCtl);
    try
      host.Select(0);
      box := host.Box(0);
      img := host.Picture;
      try
        p := img.GetPixel((box.Left + box.Right) div 2, box.Top + 1);
        AssertTrue(Format('%s: the edge, %d %d %d', [host.Name, p.red, p.green, p.blue]),
          (p.red > 200) and (p.green > 200) and (p.blue > 200));
      finally
        img.Free;
      end;
    finally
      host.Free;
    end;
  end;
end;

{ A wash of 10% over a column in the accent: the row is as good as the accent there. }
procedure TCheckedBoxOnSelectionTest.AColumnsColourUnderAPaleSelectionCounts;
var
  k: Integer;
  host: TBoxHost;
  img: TBGRABitmap;
  c: Double;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  FCtl.StyleOverride := Format(cSelections, ['alpha(#3B82F6, 0.10)', '#1E3A8A']);
  for k := 0 to High(cHosts) do
    if cHosts[k].InheritsFrom(TGridCellHost) then
    begin
      host := cHosts[k].Create(FCtl);
      try
        TTyGridColumn(TTyStringGrid(host.FControl).Header.Columns.Items[0]).Color := TyRGB($3B, $82, $F6);
        TTyGridColumn(TTyStringGrid(host.FControl).Header.Columns.Items[1]).Color := TyRGB($3B, $82, $F6);
        host.Select(0);
        img := host.Picture;
        try
          c := EdgeAgainstRow(img, host.Box(0));
          AssertTrue(Format('%s: the box against the row, %.2f:1', [host.Name, c]), c >= 3);
        finally
          img.Free;
        end;
      finally
        host.Free;
      end;
    end;
end;

procedure TCheckedBoxOnSelectionTest.PaleGround(Sender: TObject; ACanvas: TCanvas; AIndex: Integer;
  ARect: TRect; AState: TOwnerDrawState; var ADefaultDraw: Boolean);
begin
  if odSelected in AState then ACanvas.Brush.Color := RGBToColor(219, 234, 254);
end;

{ A list view whose OnCustomDrawItem gives a selected item a ground of its own: it is that ground
  the box stands on, and not the theme's highlight. }
procedure TCheckedBoxOnSelectionTest.AnItemThatTheProgramFillsKeepsThePlainBox;
var
  k: Integer;
  host: TBoxHost;
  plain, sel: TBGRABitmap;
  p: TBGRAPixel;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  for k := 0 to High(cHosts) do
    if cHosts[k].InheritsFrom(TListHost) then
    begin
      host := cHosts[k].Create(FCtl);
      try
        TTyListView(host.FControl).OnCustomDrawItem := @PaleGround;
        host.Select(-1);
        plain := host.Picture;
        host.Select(0);
        sel := host.Picture;
        try
          p := sel.GetPixel(host.Box(0).Right + 2, host.Box(0).Top + 4);
          AssertTrue(Format('setup: the ground is the program''s, %d %d %d', [p.red, p.green, p.blue]),
            p = BGRA(219, 234, 254));
          AssertEquals(host.Name, 0, BoxPixelsThatDiffer(sel, plain, host.Box(0)));
        finally
          plain.Free;
          sel.Free;
        end;
      finally
        host.Free;
      end;
    end;
end;

{ With the rule for every state: a checked box on a row that is not selected does not take it, nor
  does one in a control that is off. }
procedure TCheckedBoxOnSelectionTest.OnlyABoxOnTheHighlightChanges;
var
  k, step: Integer;
  host: TBoxHost;
  before, after: TBGRABitmap;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  for k := 0 to High(cHosts) do
  begin
    host := cHosts[k].Create(FCtl);
    try
      for step := 0 to 1 do
      begin
        host.Select(step - 1);
        host.FControl.Enabled := step = 0;
        { a check list that is off fades as a whole, highlight and all }
        if (step = 1) and (host is TCheckListHost) then Continue;
        FCtl.StyleOverride := '';
        before := host.Picture;
        FCtl.StyleOverride := 'TyCheckBoxOnSelection:active, TyTreeCheckBoxOnSelection:active, '
          + 'TyListViewCheckBoxOnSelection:active, TyGridCheckBoxOnSelection:selected '
          + '{ border-color: #FF00FF; }';
        after := host.Picture;
        try
          AssertEquals(Format('%s, step %d', [host.Name, step]), 0,
            BoxPixelsThatDiffer(before, after, host.Box(0)));
        finally
          after.Free;
          before.Free;
        end;
      end;
    finally
      host.Free;
    end;
  end;
end;

{ The painter blends in linear light, where white at 0.2 makes a dark ground much lighter than the
  plain mean of the two does. }
procedure TCheckedBoxOnSelectionTest.ATranslucentFillIsReckonedAsItIsPainted;
const
  cGrounds: array[0..3] of TTyColor = ($FF252526, $FFFFFFFF, $FF3B82F6, $FF000000);
  cWashes: array[0..2] of TTyColor = ($FFFFFF, $3B82F6, $000000);
var
  bmp: TBitmap;
  img: TBGRABitmap;
  p: TTyPainter;
  ground, wash: TTyFill;
  g, over: TTyColor;
  px: TBGRAPixel;
  a: Integer;
begin
  ground := Default(TTyFill);
  ground.Kind := tfkSolid;
  wash := ground;
  for g in cGrounds do
    for over in cWashes do
      for a := 0 to 5 do
      begin
        ground.Color := g;
        wash.Color := TyRGBA(TyRedOf(over), TyGreenOf(over), TyBlueOf(over), a * 51);
        img := nil;
        bmp := TBitmap.Create;
        p := TTyPainter.Create;
        try
          bmp.PixelFormat := pf32bit;
          bmp.SetSize(8, 8);
          p.BeginPaint(bmp.Canvas, Rect(0, 0, 8, 8), 96);
          p.FillBackground(Rect(0, 0, 8, 8), ground, 0);
          p.FillBackground(Rect(0, 0, 8, 8), wash, 0);
          p.EndPaint;
          img := TBGRABitmap.Create(bmp);
          px := img.GetPixel(4, 4);
          AssertEquals(Format('%s over %s', [IntToHex(wash.Color, 8), IntToHex(g, 8)]),
            IntToHex(TyRGB(px.red, px.green, px.blue), 8), IntToHex(TyFillOver(wash, g), 8));
        finally
          img.Free;
          p.Free;
          bmp.Free;
        end;
      end;
end;

{ An edge of white at 0.25 makes 3.4:1 on a dark row as it is painted, and 2.3:1 by the plain mean:
  the rule of the base layer is not needed. At 0.1 it is. }
procedure TCheckedBoxOnSelectionTest.SoIsATranslucentEdge;
const
  cRow = TTyColor($FF252526);

  function EdgeAfter(AAlpha: Integer): string;
  var
    box: TTyStyleSet;
  begin
    box := FCtl.Model.ResolveStyle('TyCheckBox', '', [tysActive]);
    box.Background.Kind := tfkNone;
    box.BorderColor := TyRGBA(255, 255, 255, AAlpha);
    TyStyleOnSelection(box, FCtl, 'TyCheckBoxOnSelection', '', [tysActive], cRow);
    Result := IntToHex(box.BorderColor, 8);
  end;

begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  AssertEquals('it can be seen', IntToHex(TyRGBA(255, 255, 255, 64), 8), EdgeAfter(64));
  AssertEquals('it cannot', IntToHex(TyRGB(255, 255, 255), 8), EdgeAfter(26));
end;

{ TCheckBoxOnTitleBarTest }

procedure TCheckBoxOnTitleBarTest.Load(const ACss: string);
var
  key: string;
begin
  FCtl.LoadThemeCss('TyTitleBar { background: #204080; } '
    + StringReplace(ACss, 'Box', 'TyCheckBox', [rfReplaceAll])
    + StringReplace(ACss, 'Box', 'TyRadioButton', [rfReplaceAll]));
  for key in TStringArray.Create('TyCheckBox', 'TyRadioButton') do
    AssertTrue('setup: ' + key, FCtl.Model.ThemeWrites(key));
end;

procedure TCheckBoxOnTitleBarTest.SetUp;
var
  bar: TTyTitleBar;
begin
  FForm := TForm.CreateNew(nil);
  FCtl := TTyStyleController.Create(FForm);
  bar := TTyTitleBar.Create(FForm);
  bar.Controller := FCtl;
  bar.Parent := FForm;
  FBox := TTyCheckBoxAccess.Create(FForm);
  FBox.Parent := bar;
  FBox.Controller := FCtl;
  FBox.Caption := 'MMM';
  FRadio := TTyRadioAccess.Create(FForm);
  FRadio.Parent := bar;
  FRadio.Controller := FCtl;
  FRadio.Caption := 'MMM';
end;

procedure TCheckBoxOnTitleBarTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TCheckBoxOnTitleBarTest.Ink(ABox: Integer; AInk: TColor; AInTheBox: Boolean): Integer;
var
  bmp: TBitmap;
  pic: TBGRABitmap;
  p: TBGRAPixel;
  x, y, from, till: Integer;
begin
  Result := 0;
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(140, 40);
    if ABox = 0 then FBox.RenderTo(bmp.Canvas, Rect(0, 0, 140, 40), 96)
    else FRadio.RenderTo(bmp.Canvas, Rect(0, 0, 140, 40), 96);
    pic := TBGRABitmap.Create(bmp);
    try
      from := 16;          // the box is 16 px at the left edge
      till := 139;
      if AInTheBox then
      begin
        from := 1;
        till := 14;
      end;
      for y := 0 to 39 do
        for x := from to till do
        begin
          p := pic.GetPixel(x, y);
          if Abs(p.red - Red(AInk)) + Abs(p.green - Green(AInk)) + Abs(p.blue - Blue(AInk)) < 45 then
            Inc(Result);
        end;
    finally
      pic.Free;
    end;
  finally
    bmp.Free;
  end;
end;

const
  cTheBox = 'Box { background: #FFFFFF; color: #101010; padding: 0px; font-size: 18; '
    + 'font-weight: 700; } Box:active { color: #A00000; } '
    + 'Box.on-titlebar-bare { color: #F0E000; } ';

procedure TCheckBoxOnTitleBarTest.TestTheCaptionTakesTheBarsInk;
var
  i: Integer;
begin
  Load(cTheBox + 'Box:hover { border-color: #FFFFFF; } ');
  for i := 0 to 1 do
  begin
    AssertTrue(IntToStr(i) + ': the caption', Ink(i, RGBToColor($F0, $E0, 0), False) > 20);
    AssertEquals(IntToStr(i) + ': none of it in the ink of the box', 0,
      Ink(i, RGBToColor($10, $10, $10), False));
  end;
  FBox.Checked := True;
  FRadio.Checked := True;
  for i := 0 to 1 do
    AssertTrue(IntToStr(i) + ', ticked: the caption', Ink(i, RGBToColor($F0, $E0, 0), False) > 20);
end;

procedure TCheckBoxOnTitleBarTest.TestTheMarkKeepsTheInkOfTheBox;
var
  i: Integer;
begin
  Load(cTheBox);
  FBox.Checked := True;
  FRadio.Checked := True;
  for i := 0 to 1 do
    AssertTrue(IntToStr(i) + ': ticked', Ink(i, RGBToColor($A0, 0, 0), True) > 0);
  { disabled, the box is no longer :active and its mark is in its plain ink }
  FBox.Enabled := False;
  FRadio.Enabled := False;
  for i := 0 to 1 do
  begin
    AssertTrue(IntToStr(i) + ': ticked and disabled', Ink(i, RGBToColor($10, $10, $10), True) > 0);
    AssertEquals(IntToStr(i) + ': not in the bar''s', 0, Ink(i, RGBToColor($F0, $E0, 0), True));
  end;
end;

procedure TCheckBoxOnTitleBarTest.TestATintedBoxHasTheBarBehindItsMark;
{ The office theme's: the ticked box is a tint of the accent, and the bar shows through it. }
var
  i: Integer;
begin
  Load(cTheBox + 'Box:active { background: alpha(#204080, 0.1); } '
    + 'Box.on-titlebar-bare:active { color: #F0E000; } ');
  FBox.Checked := True;
  FRadio.Checked := True;
  for i := 0 to 1 do
    AssertTrue(IntToStr(i), Ink(i, RGBToColor($F0, $E0, 0), True) > 0);
end;

procedure TCheckBoxOnTitleBarTest.TestTheUsersOnTitleBarRuleReachesTheCaption;
var
  i: Integer;
begin
  Load(cTheBox + 'Box.on-titlebar { color: #00E0F0; } ');
  for i := 0 to 1 do
    AssertTrue(IntToStr(i), Ink(i, RGBToColor(0, $E0, $F0), False) > 20);
end;

initialization
  RegisterTest(TCheckBoxOnTitleBarTest);
  RegisterTest(TRoundRadioTest);
  RegisterTest(TCheckBoxOutlineTest);
  RegisterTest(TCheckedBoxOnSelectionTest);
  RegisterTest(TActionCheck172Test);
  RegisterTest(TCheckBoxTest);
  RegisterTest(TCheckBoxTriStateTest);
  RegisterTest(TCheckBoxAutoSizeTest);
  RegisterTest(TCheckBoxSizeFloorTest);
  RegisterTest(TCheckBoxMeasureMemoTest);
end.
