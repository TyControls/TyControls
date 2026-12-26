unit test.toggleswitch;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, TypInfo, Graphics, Forms, Controls, LCLType, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Controller, tyControls.Base,
  ExtCtrls, ComCtrls, LCLIntf,
  tyControls.ToggleSwitch, tyControls.ToolBar, tyControls.FlowPanel, tyControls.StackPanel,
  tyControls.RelativePanel, tyControls.PageScroller;
type
  { Probe subclass: exposes protected CurrentStates and RenderTo }
  TTyToggleSwitchProbe = class(TTyToggleSwitch)
  public
    function ExposedCurrentStates: TTyStateSet;
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    procedure SimulateKeyDown(var Key: Word);
    procedure SimulateKeyUp(var Key: Word);
    // Expose the protected preferred-size calculation (what AutoSize resizes to).
    procedure CallPreferred(out AW, AH: Integer);
    // Expose the protected caption measurement the size floor is derived from.
    procedure CallMeasure(APPI: Integer; out AW, AH: Integer);
  protected
    procedure CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
      WithThemeSpace: Boolean); override;
    procedure DoConstraintsChange(Sender: TObject); override;
  public
    Measured: Integer;   // how often its texts were measured for a size
    { the least width it had when the widgetset was last told of one, and its height then }
    ToldWidth, ToldAt: Integer;
  end;

  TChangeCounter = class
  public
    Count: Integer;
    procedure Handle(Sender: TObject);
  end;

  TTyToggleSwitchAccess = class(TTyToggleSwitch)
  public
    procedure DoKeyDown(var Key: Word; Shift: TShiftState);
  end;

  TTyToggleSwitchTest = class(TTestCase)
  private
    FForm: TForm;
    FSw: TTyToggleSwitch;
    FCounter: TChangeCounter;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTypeKey;
    procedure TestToggleFlipsChecked;
    procedure TestToggleFiresOnChangeOnce;
    procedure TestSetSameValueNoChange;
    procedure TestClickCallsToggle;
    procedure TestSpaceKeyToggle;
    { #144: Enter is the form's default button's, as on a native check box. }
    procedure TestEnterGoesOnToTheDefaultButton;
    procedure TestCurrentStatesContainsActiveWhenChecked;
    procedure TestCurrentStatesNoActiveWhenUnchecked;
    procedure TestDisabledIgnoresToggle;
  end;

  { AutoSize / preferred-size suite. Every assertion goes through CalculatePreferredSize
    rather than through Width: LCL's AutoSizeDelayed suppresses auto-sizing while the parent
    form has no handle, and the headless runner never realises one — so reading Width here
    would measure nothing. }
  TTyToggleSwitchAutoSizeTest = class(TTestCase)
  published
    procedure TestAutoSizePublishedAndOffByDefault;
    procedure TestPreferredWidthIsTheSwitchSlotWhenCaptionless;
    procedure TestPreferredWidthIncludesTheGapAndTheCaption;
    procedure TestBiggerThemeFontWidensPreferredWidth;
    procedure TestAutoSizeSurvivesAHeightPinningParent;
  end;

  { A hand-set size and the theme's --control-height are REQUESTS; what is possible is decided
    by the font, and only the control knows it. On Linux/Qt6 the same 9pt CJK caption resolves
    a fallback face whose ink is taller than Windows', and the caption is drawn tlCenter WITH
    clipping — so a box shorter than the ink loses the BOTTOM of the text. These cover the
    floor the switch publishes for that, and the deliberate absence of one when there is no
    caption to protect. }
  TTyToggleSwitchSizeFloorTest = class(TTestCase)
  private
    { what the switch needs at the height it has }
    function Need(ASwitch: TTyToggleSwitchProbe): Integer;
  published
    procedure TestMinimumFitsTheCaption;
    procedure TestMinimumWidthIsThePreferredWidth;
    procedure TestNoCaptionNoFloor;
    procedure TestMinimumSurvivesAHeightPinningParent;
    procedure TestSmallerFontLowersTheMinimum;
    { #735: the track is as wide as the switch is high }
    procedure TestTheMinimumWidthGoesWithTheHeight;
    procedure TestAHeightItCannotHaveDoesNotCount;
    procedure TestNothingIsMeasuredForAnotherHeight;
    procedure TestWithoutATextAnyHeightLeavesTheWidthFree;
    procedure TestItsNeighbourInAFlowPanelMovesAtOnce;
    procedure TestScaleByTakesTheTextsShareAlong;
    procedure TestTheWidgetsetHearsOfItBeforeTheBounds;
  end;

  { #735: a switch with a caption whose height somebody else decides -- on a form that shows, off the
    screen, where LCL lays out as it does for a user, and on one that does not. }
  TToggleSwitchStretchTest = class(TTestCase)
  private
    FForm: TForm;
    FSw, FNext: TTyToggleSwitchProbe;
    procedure NewForm(AShow: Boolean);
    procedure Settle;
    procedure ToDensity(AFrom, ATo: Integer);
    { on AHost, a container that stretches FSw from edge to edge, with FNext beside it }
    procedure Stretched(AKind: Integer; AAlign: TAlign; AHeight: Integer; AHost: TWinControl);
    function Where: string;
  protected
    procedure TearDown; override;
  published
    procedure TheWidthIsTheSameAfterEveryMonitor;
    procedure AlsoOnAPageThatDoesNotShow;
    procedure AndWhenTheWindowWasHigher;
    procedure TheNextOneIsBesideItAtOnce;
    procedure AlignedByItselfToo;
    procedure ItGrowsAwayFromTheEdgeItIsAnchoredTo;
    procedure TheLastWidthAskedForIsTheOneItWasGiven;
    procedure ACaptionThatNeededMoreIsNoHeight;
    procedure AtItsLeastWidthItIsAsWideAsOutsideAPanel;
    procedure WhatItWasGivenIsScaledWithIt;
  end;

  TTyToggleSwitchPixelTest = class(TTestCase)
  published
    procedure TestOffKnobPixelWhite;
    procedure TestOnKnobPixelWhiteAndTrackBlue;
    { A1 regression: non-zero origin ARect must not displace knob relative to track }
    procedure TestOffsetOriginKnobPositionConsistent;
    { Batch4 Task 9: knob fill sourced from the dedicated TyToggleKnob typeKey }
    procedure TestKnobPixelUsesKnobTypeKey;
    { Task 14: Caption text label drawn beside the switch }
    procedure TestCaptionRendersBesideSwitch;
    { Task 14: empty Caption leaves the switch rendering unchanged }
    procedure TestNoCaptionUnchanged;
    { #47: a declared 0 radius squares the track; no radius at all keeps the pill }
    procedure TestADeclaredZeroRadiusSquaresTheTrack;
    { #47: the knob takes the edge its style gives }
    procedure TestTheKnobTakesTheFrameItsStyleGives;
  end;

implementation

procedure TTyToggleSwitchAccess.DoKeyDown(var Key: Word; Shift: TShiftState);
begin
  KeyDown(Key, Shift);
end;

procedure TChangeCounter.Handle(Sender: TObject);
begin
  Inc(Count);
end;

function TTyToggleSwitchProbe.ExposedCurrentStates: TTyStateSet;
begin
  Result := CurrentStates;
end;

procedure TTyToggleSwitchProbe.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  inherited RenderTo(ACanvas, ARect, APPI);
end;

procedure TTyToggleSwitchProbe.SimulateKeyUp(var Key: Word);
begin
  KeyUp(Key, []);
end;

procedure TTyToggleSwitchProbe.SimulateKeyDown(var Key: Word);
var
  Shift: TShiftState;
begin
  Shift := [];
  KeyDown(Key, Shift);
end;

procedure TTyToggleSwitchProbe.CallPreferred(out AW, AH: Integer);
begin
  AW := 0; AH := 0;
  CalculatePreferredSize(AW, AH, True);
end;

procedure TTyToggleSwitchProbe.CalculatePreferredSize(var PreferredWidth,
  PreferredHeight: Integer; WithThemeSpace: Boolean);
begin
  Inc(Measured);
  inherited CalculatePreferredSize(PreferredWidth, PreferredHeight, WithThemeSpace);
end;

procedure TTyToggleSwitchProbe.DoConstraintsChange(Sender: TObject);
begin
  ToldWidth := Constraints.EffectiveMinWidth;
  ToldAt := Height;
  inherited DoConstraintsChange(Sender);
end;

procedure TTyToggleSwitchProbe.CallMeasure(APPI: Integer; out AW, AH: Integer);
begin
  MeasureCaption(APPI, AW, AH);
end;

{ TTyToggleSwitchTest }

procedure TTyToggleSwitchTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 300, 100);
  FSw := TTyToggleSwitch.Create(FForm);
  FSw.Parent := FForm;
  FSw.SetBounds(0, 0, 44, 24);
  FCounter := TChangeCounter.Create;
  FSw.OnChange := @FCounter.Handle;
end;

procedure TTyToggleSwitchTest.TearDown;
begin
  FCounter.Free;
  FForm.Free;
end;

procedure TTyToggleSwitchTest.TestTypeKey;
begin
  AssertEquals('TyToggleSwitch', (FSw as ITyStyleable).GetStyleTypeKey);
end;

procedure TTyToggleSwitchTest.TestToggleFlipsChecked;
begin
  AssertFalse('starts unchecked', FSw.Checked);
  FSw.Toggle;
  AssertTrue('checked after Toggle', FSw.Checked);
  FSw.Toggle;
  AssertFalse('unchecked after second Toggle', FSw.Checked);
end;

procedure TTyToggleSwitchTest.TestToggleFiresOnChangeOnce;
begin
  FCounter.Count := 0;
  FSw.Toggle;
  AssertEquals('OnChange fired exactly once per Toggle', 1, FCounter.Count);
  FSw.Toggle;
  AssertEquals('OnChange fired again on second Toggle', 2, FCounter.Count);
end;

procedure TTyToggleSwitchTest.TestSetSameValueNoChange;
begin
  FSw.Checked := False;
  FCounter.Count := 0;
  FSw.Checked := False;  // set same value → no change event
  AssertEquals('no OnChange when setting same value', 0, FCounter.Count);
end;

procedure TTyToggleSwitchTest.TestClickCallsToggle;
begin
  AssertFalse('starts unchecked', FSw.Checked);
  FSw.Click;
  AssertTrue('Checked after Click', FSw.Checked);
  FSw.Click;
  AssertFalse('unchecked after second Click', FSw.Checked);
end;

procedure TTyToggleSwitchTest.TestSpaceKeyToggle;
var
  Probe: TTyToggleSwitchProbe;
  Key: Word;
begin
  Probe := TTyToggleSwitchProbe.Create(FForm);
  Probe.Parent := FForm;
  Probe.SetBounds(60, 0, 44, 24);
  try
    AssertFalse('probe starts unchecked', Probe.Checked);
    Key := VK_SPACE;
    Probe.SimulateKeyDown(Key);
    AssertEquals('Key should be set to 0 (consumed)', 0, Integer(Key));
    AssertFalse('#151: held down, not yet', Probe.Checked);
    Key := VK_SPACE;
    Probe.SimulateKeyUp(Key);
    AssertTrue('Checked after VK_SPACE is let go', Probe.Checked);
  finally
    Probe.Free;
  end;
end;

procedure TTyToggleSwitchTest.TestEnterGoesOnToTheDefaultButton;
var
  F: TCustomForm;
  T: TTyToggleSwitchAccess;
  K: Word;
begin
  F := TCustomForm.CreateNew(nil);
  try
    T := TTyToggleSwitchAccess.Create(F);
    T.Parent := F;
    AssertFalse('off', T.Checked);
    K := VK_RETURN;
    T.DoKeyDown(K, []);
    AssertFalse('Enter toggles nothing', T.Checked);
    AssertEquals('and is left for the default button', VK_RETURN, K);
  finally
    F.Free;
  end;
end;

procedure TTyToggleSwitchTest.TestCurrentStatesContainsActiveWhenChecked;
var
  Probe: TTyToggleSwitchProbe;
begin
  Probe := TTyToggleSwitchProbe.Create(FForm);
  Probe.Parent := FForm;
  Probe.SetBounds(60, 0, 44, 24);
  try
    Probe.Checked := True;
    AssertTrue('tysActive in CurrentStates when Checked',
      tysActive in Probe.ExposedCurrentStates);
  finally
    Probe.Free;
  end;
end;

procedure TTyToggleSwitchTest.TestCurrentStatesNoActiveWhenUnchecked;
var
  Probe: TTyToggleSwitchProbe;
begin
  Probe := TTyToggleSwitchProbe.Create(FForm);
  Probe.Parent := FForm;
  Probe.SetBounds(60, 0, 44, 24);
  try
    Probe.Checked := False;
    AssertFalse('tysActive NOT in CurrentStates when unchecked',
      tysActive in Probe.ExposedCurrentStates);
  finally
    Probe.Free;
  end;
end;

procedure TTyToggleSwitchTest.TestDisabledIgnoresToggle;
var
  Sw: TTyToggleSwitchProbe;
  Key: Word;
begin
  Sw := TTyToggleSwitchProbe.Create(FForm);
  Sw.Parent := FForm;
  Sw.SetBounds(120, 0, 44, 24);
  try
    Sw.Enabled := False;
    Sw.Checked := False;
    // Space key must NOT toggle when disabled
    Key := VK_SPACE;
    Sw.SimulateKeyDown(Key);
    AssertFalse('disabled space-key toggle ignored', Sw.Checked);
    // Click must NOT toggle when disabled
    Sw.Click;
    AssertFalse('disabled click toggle ignored', Sw.Checked);
  finally
    Sw.Free;
  end;
end;

{ TTyToggleSwitchAutoSizeTest }

procedure TTyToggleSwitchAutoSizeTest.TestAutoSizePublishedAndOffByDefault;
{ AutoSize has to be settable from a .lfm and from the object inspector, and it has to stay
  OFF by default — every existing layout keeps the width it was designed with. }
var
  Sw: TTyToggleSwitch;
begin
  Sw := TTyToggleSwitch.Create(nil);
  try
    AssertTrue('AutoSize is published so a .lfm / the OI can set it',
      IsPublishedProp(Sw, 'AutoSize'));
    AssertFalse('but it stays OFF by default — a designed switch keeps its width', Sw.AutoSize);
  finally
    Sw.Free;
  end;
end;

procedure TTyToggleSwitchAutoSizeTest.TestPreferredWidthIsTheSwitchSlotWhenCaptionless;
{ With no caption the switch is just its pill, and RenderTo derives the pill's width from the
  device HEIGHT (the 44:24 aspect). The preferred width must include that slot — a control that
  only reserved its text would collapse the pill to nothing. And it must propose NO height. }
var
  Ctl: TTyStyleController;
  Sw: TTyToggleSwitchProbe;
  w, h: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss('TyToggleSwitch { background: #444444; color: #000000; font-size: 12px; }');
    Sw := TTyToggleSwitchProbe.Create(nil);
    try
      Sw.Controller := Ctl;
      Sw.Font.PixelsPerInch := 96;
      Sw.Height := 24;
      Sw.CallPreferred(w, h);
      AssertEquals('a bare switch wants exactly its 44:24 pill', 44, w);
      { Height is deliberately UNSET (0 = "no preference on this axis" in LCL): the switch
        widens for its caption, but its height belongs to whoever lays out the row. Proposing
        one makes it fight any container that pins a height (TTyToolBar pins every child to its
        ButtonHeight) until LCL aborts with "TControl.ChangeBounds loop detected". }
      AssertEquals('height is left to the layout, not proposed', 0, h);

      // The slot really is height-derived, exactly as the paint computes it.
      Sw.Height := 48;
      Sw.CallPreferred(w, h);
      AssertEquals('a taller switch wants a proportionally wider pill', 88, w);
      AssertEquals('and still proposes no height', 0, h);
    finally
      Sw.Free;
    end;
  finally
    Ctl.Free;
  end;
end;

procedure TTyToggleSwitchAutoSizeTest.TestPreferredWidthIncludesTheGapAndTheCaption;
{ With a caption, RenderTo draws it into [pill right edge + TyCheckBoxGap, client right edge],
  left-justified and CLIPPED to that strip — so the preferred width must be pill + gap + text.
  A caption swapped in at runtime (the longer translation pushed in after the .lfm sized the
  control) must make the switch want more width, not lose its last glyphs. }
var
  Ctl: TTyStyleController;
  Sw: TTyToggleSwitchProbe;
  bare, short, long, plain, amp, h: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Ctl.LoadThemeCss('TyToggleSwitch { background: #444444; color: #000000; font-size: 12px; }');
    Sw := TTyToggleSwitchProbe.Create(nil);
    try
      Sw.Controller := Ctl;
      Sw.Font.PixelsPerInch := 96;
      Sw.Height := 24;
      Sw.AutoSize := True;
      Sw.CallPreferred(bare, h);          // no caption yet: pill only

      Sw.Caption := 'On';
      Sw.CallPreferred(short, h);
      AssertTrue(Format('a caption adds the %dpx gap AND its own ink (%d -> %d)',
        [TyCheckBoxGap, bare, short]), short > bare + TyCheckBoxGap);
      AssertEquals('still no height proposed', 0, h);

      Sw.Caption := 'Enable background synchronisation';
      Sw.CallPreferred(long, h);
      AssertTrue(Format('a longer caption wants more width (%d -> %d)', [short, long]),
        long > short);

      { The switch draws FCaption verbatim (it is not an accelerator target), so a '&' is a
        real character here and DOES cost width — the point of this pair is that measuring and
        drawing agree, whichever string the caption is. }
      Sw.Caption := 'Save';
      Sw.CallPreferred(plain, h);
      Sw.Caption := '&Save';
      Sw.CallPreferred(amp, h);
      AssertTrue('the measured string is the drawn string, character for character',
        amp >= plain);
    finally
      Sw.Free;
    end;
  finally
    Ctl.Free;
  end;
end;

procedure TTyToggleSwitchAutoSizeTest.TestBiggerThemeFontWidensPreferredWidth;
{ The reported bug in its cross-platform half: a skin (or another platform's default font)
  measures the SAME caption wider, and a fixed-width switch clips it. A theme switch reaches
  the control as a bare Invalidate, which is where the re-fit has to happen.
  Note what is NOT asserted here: padding. TyToggleSwitch's paint path never insets by the
  padding token (the theme does not give it one), so reserving padding would over-reserve and
  make AutoSize lie about where the caption starts — the preferred width mirrors the paint,
  and nothing else. TTyButtonGroup, whose cells ARE padded, carries that half of the story. }
var
  Ctl: TTyStyleController;
  Sw: TTyToggleSwitchProbe;
  small, big, padA, padB, h: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Sw := TTyToggleSwitchProbe.Create(nil);
    try
      Sw.Controller := Ctl;
      Sw.Font.PixelsPerInch := 96;
      Sw.Height := 24;
      Sw.AutoSize := True;
      Sw.Caption := 'Synchronise automatically';

      Ctl.LoadThemeCss('TyToggleSwitch { background: #444444; color: #000000; font-size: 9px; }');
      Sw.CallPreferred(small, h);
      Ctl.LoadThemeCss('TyToggleSwitch { background: #444444; color: #000000; font-size: 20px; }');
      Sw.CallPreferred(big, h);
      AssertTrue(Format('a bigger theme font widens the switch (%d -> %d)', [small, big]),
        big > small);
      AssertEquals('and still proposes no height', 0, h);

      // Padding is not part of this control's geometry: same font, wildly different padding,
      // same answer. If the paint ever starts honouring it, this pair fails and points here.
      Ctl.LoadThemeCss('TyToggleSwitch { background: #444444; color: #000000; font-size: 12px; padding: 0px 0px; }');
      Sw.CallPreferred(padA, h);
      Ctl.LoadThemeCss('TyToggleSwitch { background: #444444; color: #000000; font-size: 12px; padding: 0px 40px; }');
      Sw.CallPreferred(padB, h);
      AssertEquals('the toggle reserves what it draws: no padding in the paint, none reserved',
        padA, padB);
    finally
      Sw.Free;
    end;
  finally
    Ctl.Free;
  end;
end;

procedure TTyToggleSwitchAutoSizeTest.TestAutoSizeSurvivesAHeightPinningParent;
{ The regression that killed the demo at startup for TTyButton: a bar pins every child's
  height, the child proposes its own, and the two bounce until LCL aborts with
  "TControl.ChangeBounds loop detected". An AutoSize switch on a real TTyToolBar must simply
  settle — and settle at the BAR's height, not its own idea of one. }
var
  F: TForm;
  Bar: TTyToolBar;
  Sw: TTyToggleSwitch;
  hBefore: Integer;
begin
  F := TForm.CreateNew(nil);
  try
    Bar := TTyToolBar.Create(F);
    Bar.Parent := F;
    Bar.Align := alTop;
    Bar.ButtonHeight := 24;

    Sw := TTyToggleSwitch.Create(F);
    Sw.Parent := Bar;
    Sw.Font.PixelsPerInch := 96;
    Sw.Caption := 'Wrap';
    Sw.AutoSize := True;          // this is the shape that used to loop
    hBefore := Sw.Height;

    // Grow the caption the way a translation does: it must not start a bounds war.
    Sw.Caption := 'Wrap long lines in the editor pane';
    Bar.Realign;

    AssertEquals('the bar still owns the height', hBefore, Sw.Height);
    AssertTrue('and the switch is still a sane size', (Sw.Width > 0) and (Sw.Height > 0));
  finally
    F.Free;
  end;
end;

{ TTyToggleSwitchPixelTest }

{ Render a 44x24 switch under ACss onto a white ground. }
function RenderSwitch(const ACss: string; AChecked: Boolean): TBGRABitmap;
var
  Ctl: TTyStyleController;
  Form: TForm;
  Sw: TTyToggleSwitchProbe;
  Bmp: TBitmap;
begin
  Ctl := TTyStyleController.Create(nil);
  Form := TForm.CreateNew(nil);
  Bmp := TBitmap.Create;
  try
    Ctl.LoadThemeCss(ACss);
    Sw := TTyToggleSwitchProbe.Create(Form);
    Sw.Parent := Form;
    Sw.Controller := Ctl;
    Sw.Checked := AChecked;
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(44, 24);
    Bmp.Canvas.Brush.Color := clWhite;
    Bmp.Canvas.FillRect(0, 0, 44, 24);
    Sw.RenderTo(Bmp.Canvas, Rect(0, 0, 44, 24), 96);
    Result := TBGRABitmap.Create(Bmp);
  finally
    Bmp.Free;
    Form.Free;
    Ctl.Free;
  end;
end;

{ classic sets --radius-round to 0: nothing in that skin is round. The track read a 0 radius
  as "the theme said nothing" and drew a pill anyway, around a knob the same token had made
  square. Probed at the track's top-left pixel: track colour when square, the white ground
  when the corner is rounded off. }
procedure TTyToggleSwitchPixelTest.TestADeclaredZeroRadiusSquaresTheTrack;
var
  bmp: TBGRABitmap;
begin
  bmp := RenderSwitch('TyToggleSwitch { background: #444444; border-width: 0px; border-radius: 0px; }' +
    'TyToggleKnob { background: #FFFFFF; border-radius: 0px; }', False);
  try
    AssertTrue('a declared 0 radius: the corner is the track', bmp.GetPixel(0, 0).red < 100);
  finally
    bmp.Free;
  end;
  bmp := RenderSwitch('TyToggleSwitch { background: #444444; border-width: 0px; }' +
    'TyToggleKnob { background: #FFFFFF; }', False);
  try
    AssertTrue('no radius at all: still a pill (the corner is the ground)', bmp.GetPixel(0, 0).red > 200);
  finally
    bmp.Free;
  end;
end;

{ The knob was only ever filled: a border or render-style on TyToggleKnob did nothing, so
  classic could not raise it. One pixel inside the knob's top-left: the light half of the
  bevel, where the fill alone would be the grey face. }
procedure TTyToggleSwitchPixelTest.TestTheKnobTakesTheFrameItsStyleGives;
var
  bmp: TBGRABitmap;
  px: TBGRAPixel;
begin
  bmp := RenderSwitch('TyToggleSwitch { background: #444444; border-width: 0px; border-radius: 0px; }' +
    'TyToggleKnob { background: #C0C0C0; border-radius: 0px; render-style: bevel3d; }', False);
  try
    AssertTrue('setup: the knob is the grey face inside', bmp.GetPixel(12, 12).red = $C0);
    px := bmp.GetPixel(3, 3);   { the knob's top-left: margin 3 at 96 ppi }
    AssertTrue(Format('the raised edge is drawn (got %d)', [px.red]), px.red > $C0);
  finally
    bmp.Free;
  end;
end;

procedure TTyToggleSwitchPixelTest.TestOffKnobPixelWhite;
{ OFF state: knob is on the left side.
  Stylesheet: track gray, :active track blue, knob = TextColor white.
  44x24 bitmap @96ppi.
  Margin = Scale(3) = 3px at 96ppi.
  Knob side = 24 - 2*3 = 18px. Knob at left margin (x=3..21, y=3..21).
  Probe: (12, 12) should be knob → white-ish (R,G,B all > 200).
  Probe: (36, 12) should be right track side → dark (R < 100). }
var
  Ctl: TTyStyleController;
  Form: TForm;
  Sw: TTyToggleSwitchProbe;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  PxKnob, PxTrack: TBGRAPixel;
begin
  Ctl := TTyStyleController.Create(nil);
  Form := TForm.CreateNew(nil);
  Bmp := TBitmap.Create;
  try
    Ctl.LoadThemeCss(
      'TyToggleSwitch { background: #444444; color: #FFFFFF; border-width: 0px; }' +
      'TyToggleSwitch:active { background: #3B82F6; }');
    Sw := TTyToggleSwitchProbe.Create(Form);
    Sw.Parent := Form;
    Sw.Controller := Ctl;
    Sw.Checked := False;

    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(44, 24);
    Sw.RenderTo(Bmp.Canvas, Rect(0, 0, 44, 24), 96);

    Reread := TBGRABitmap.Create(Bmp);
    try
      PxKnob  := Reread.GetPixel(12, 12);  // left side: knob
      PxTrack := Reread.GetPixel(36, 12);  // right side: dark track

      AssertTrue('OFF knob R > 200 (white)', PxKnob.red > 200);
      AssertTrue('OFF knob G > 200 (white)', PxKnob.green > 200);
      AssertTrue('OFF knob B > 200 (white)', PxKnob.blue > 200);

      AssertTrue('OFF track right: R < 100 (dark)', PxTrack.red < 100);
    finally
      Reread.Free;
    end;
  finally
    Bmp.Free;
    Form.Free;
    Ctl.Free;
  end;
end;

procedure TTyToggleSwitchPixelTest.TestOnKnobPixelWhiteAndTrackBlue;
{ ON state: knob is on the right side.
  Same stylesheet. Checked := True → :active → blue track.
  Probe (32, 12): right side → knob white.
  Probe (12, 12): left side → blue track (B > 180, R < 120). }
var
  Ctl: TTyStyleController;
  Form: TForm;
  Sw: TTyToggleSwitchProbe;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  PxKnob, PxTrack: TBGRAPixel;
begin
  Ctl := TTyStyleController.Create(nil);
  Form := TForm.CreateNew(nil);
  Bmp := TBitmap.Create;
  try
    Ctl.LoadThemeCss(
      'TyToggleSwitch { background: #444444; color: #FFFFFF; border-width: 0px; }' +
      'TyToggleSwitch:active { background: #3B82F6; }');
    Sw := TTyToggleSwitchProbe.Create(Form);
    Sw.Parent := Form;
    Sw.Controller := Ctl;
    Sw.Checked := True;

    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(44, 24);
    Sw.RenderTo(Bmp.Canvas, Rect(0, 0, 44, 24), 96);

    Reread := TBGRABitmap.Create(Bmp);
    try
      PxKnob  := Reread.GetPixel(32, 12);  // right side: knob
      PxTrack := Reread.GetPixel(12, 12);  // left side: blue track

      AssertTrue('ON knob R > 200 (white)',   PxKnob.red > 200);
      AssertTrue('ON knob G > 200 (white)',   PxKnob.green > 200);
      AssertTrue('ON knob B > 200 (white)',   PxKnob.blue > 200);

      AssertTrue('ON track left: B > 180 (blue dominant)', PxTrack.blue > 180);
      AssertTrue('ON track left: R < 120 (not red)',       PxTrack.red < 120);
    finally
      Reread.Free;
    end;
  finally
    Bmp.Free;
    Form.Free;
    Ctl.Free;
  end;
end;

{ TestOffsetOriginKnobPositionConsistent
  Regression for the A1 split-bug: frame used ARect-absolute coords while knob
  used (0,0)-local coords, so a non-zero ARect.Left/Top would misplace the knob.

  Setup: ARect = Rect(10, 10, 54, 34) — a 44x24 control starting at (10,10).
  Render into a 64x44 bitmap.  BeginPaint creates a 44x24 local bitmap; EndPaint
  blits it at (10,10) on the 64x44 canvas.

  At 96 ppi, OFF state:
    Margin = Scale(3) = 3 dev-px  →  knob covers local x=3..21, y=3..21.
    Centre of knob in local bitmap: (12, 12).
    Centre of knob in destination  : (10+12, 10+12) = (22, 22).

  Assert (22, 22) is knob-white (R,G,B all > 200).
  Assert (10+36, 10+12) = (46, 22) is track-dark (R < 100).
  Before the fix, the frame would have been painted offset by +10,+10 inside the
  44x24 local bitmap (mostly outside it), so pixel (22,22) would be track-dark,
  not knob-white. }
procedure TTyToggleSwitchPixelTest.TestOffsetOriginKnobPositionConsistent;
var
  Ctl: TTyStyleController;
  Form: TForm;
  Sw: TTyToggleSwitchProbe;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  PxKnob, PxTrack: TBGRAPixel;
begin
  Ctl := TTyStyleController.Create(nil);
  Form := TForm.CreateNew(nil);
  Bmp := TBitmap.Create;
  try
    Ctl.LoadThemeCss(
      'TyToggleSwitch { background: #444444; color: #FFFFFF; border-width: 0px; }' +
      'TyToggleSwitch:active { background: #3B82F6; }');
    Sw := TTyToggleSwitchProbe.Create(Form);
    Sw.Parent := Form;
    Sw.Controller := Ctl;
    Sw.Checked := False;

    { Render into a 64x44 bitmap with ARect starting at (10,10). }
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(64, 44);
    Bmp.Canvas.Brush.Color := clBlack;
    Bmp.Canvas.FillRect(0, 0, 64, 44);
    Sw.RenderTo(Bmp.Canvas, Rect(10, 10, 54, 34), 96);

    Reread := TBGRABitmap.Create(Bmp);
    try
      { (10+12, 10+12) = (22,22): knob centre — must be white }
      PxKnob  := Reread.GetPixel(22, 22);
      { (10+36, 10+12) = (46,22): right-side track — must be dark }
      PxTrack := Reread.GetPixel(46, 22);

      AssertTrue(
        Format('offset-origin OFF knob R > 200 (white, got R=%d G=%d B=%d)',
          [PxKnob.red, PxKnob.green, PxKnob.blue]),
        PxKnob.red > 200);
      AssertTrue(
        Format('offset-origin OFF knob G > 200 (white, got R=%d G=%d B=%d)',
          [PxKnob.red, PxKnob.green, PxKnob.blue]),
        PxKnob.green > 200);
      AssertTrue(
        Format('offset-origin OFF knob B > 200 (white, got R=%d G=%d B=%d)',
          [PxKnob.red, PxKnob.green, PxKnob.blue]),
        PxKnob.blue > 200);

      AssertTrue(
        Format('offset-origin track right: R < 100 (dark, got R=%d G=%d B=%d)',
          [PxTrack.red, PxTrack.green, PxTrack.blue]),
        PxTrack.red < 100);
    finally
      Reread.Free;
    end;
  finally
    Bmp.Free;
    Form.Free;
    Ctl.Free;
  end;
end;

procedure TTyToggleSwitchPixelTest.TestKnobPixelUsesKnobTypeKey;
{ Batch4 Task 9: the knob fill comes from the dedicated TyToggleKnob typeKey,
  not the parent's TyToggleSwitch.color. Style TyToggleKnob to a distinct
  green (#00FF00) and assert the OFF knob centre is green-dominant. The track
  TextColor is set to red to prove it is NOT what paints the knob anymore. }
var
  Ctl: TTyStyleController;
  Form: TForm;
  Sw: TTyToggleSwitchProbe;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  PxKnob: TBGRAPixel;
begin
  Ctl := TTyStyleController.Create(nil);
  Form := TForm.CreateNew(nil);
  Bmp := TBitmap.Create;
  try
    Ctl.LoadThemeCss(
      'TyToggleSwitch { background: #444444; color: #FF0000; border-width: 0px; }' +
      'TyToggleKnob { background: #00FF00; border-radius: 12px; }');
    Sw := TTyToggleSwitchProbe.Create(Form);
    Sw.Parent := Form;
    Sw.Controller := Ctl;
    Sw.Checked := False;

    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(44, 24);
    Sw.RenderTo(Bmp.Canvas, Rect(0, 0, 44, 24), 96);

    Reread := TBGRABitmap.Create(Bmp);
    try
      PxKnob := Reread.GetPixel(12, 12);  // left side: knob centre
      AssertTrue('knob from TyToggleKnob: G > 200 (green-dominant)', PxKnob.green > 200);
      AssertTrue('knob from TyToggleKnob: R < 80 (not red TextColor)', PxKnob.red < 80);
    finally
      Reread.Free;
    end;
  finally
    Bmp.Free;
    Form.Free;
    Ctl.Free;
  end;
end;

procedure TTyToggleSwitchPixelTest.TestCaptionRendersBesideSwitch;
{ Task 14: with Caption set, the text label is drawn to the RIGHT of the
  fixed-width switch zone. The switch sits in a 44-wide zone on the left
  (default 24px height → 44px zone). Render a 140x24 control with a green
  caption colour and probe the caption zone (x > switch zone) for green ink.
  Also confirm the switch still toggles its Checked state. }
var
  Ctl: TTyStyleController;
  Form: TForm;
  Sw: TTyToggleSwitchProbe;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  X, Y: Integer;
  FoundInk: Boolean;
  Px: TBGRAPixel;
begin
  Ctl := TTyStyleController.Create(nil);
  Form := TForm.CreateNew(nil);
  Bmp := TBitmap.Create;
  try
    // Caption text colour bright green so ink is easy to detect against the
    // white default background. Track grey, knob white (irrelevant here).
    Ctl.LoadThemeCss(
      'TyToggleSwitch { background: #444444; color: #00FF00; border-width: 0px; font-size: 12px; }');
    Sw := TTyToggleSwitchProbe.Create(Form);
    Sw.Parent := Form;
    Sw.Controller := Ctl;
    Sw.Caption := 'On';
    Sw.Checked := False;

    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(140, 24);
    Bmp.Canvas.Brush.Color := clWhite;
    Bmp.Canvas.FillRect(0, 0, 140, 24);
    Sw.RenderTo(Bmp.Canvas, Rect(0, 0, 140, 24), 96);

    Reread := TBGRABitmap.Create(Bmp);
    try
      // Scan the caption zone (x from 50 onward, right of the ~44px switch zone)
      // for any green-dominant ink (the caption glyphs).
      FoundInk := False;
      for X := 50 to 139 do
        for Y := 0 to 23 do
        begin
          Px := Reread.GetPixel(X, Y);
          if (Px.green > 120) and (Px.red < 120) and (Px.blue < 120) then
          begin
            FoundInk := True;
            Break;
          end;
        end;
      AssertTrue('caption ink (green) present in the zone right of the switch', FoundInk);
    finally
      Reread.Free;
    end;

    // Switch still toggles.
    AssertFalse('starts unchecked', Sw.Checked);
    Sw.Toggle;
    AssertTrue('checked after Toggle', Sw.Checked);
  finally
    Bmp.Free;
    Form.Free;
    Ctl.Free;
  end;
end;

procedure TTyToggleSwitchPixelTest.TestNoCaptionUnchanged;
{ Task 14: with Caption empty, the switch renders exactly as before — the
  no-caption pixel layout (knob white at x=12, dark track right at x=36 on a
  44x24 control) must be identical to the pre-Caption baseline. }
var
  Ctl: TTyStyleController;
  Form: TForm;
  Sw: TTyToggleSwitchProbe;
  Bmp: TBitmap;
  Reread: TBGRABitmap;
  PxKnob, PxTrack: TBGRAPixel;
begin
  Ctl := TTyStyleController.Create(nil);
  Form := TForm.CreateNew(nil);
  Bmp := TBitmap.Create;
  try
    Ctl.LoadThemeCss(
      'TyToggleSwitch { background: #444444; color: #FFFFFF; border-width: 0px; }' +
      'TyToggleSwitch:active { background: #3B82F6; }');
    Sw := TTyToggleSwitchProbe.Create(Form);
    Sw.Parent := Form;
    Sw.Controller := Ctl;
    Sw.Caption := '';          // empty caption → unchanged layout
    Sw.Checked := False;

    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(44, 24);
    Sw.RenderTo(Bmp.Canvas, Rect(0, 0, 44, 24), 96);

    Reread := TBGRABitmap.Create(Bmp);
    try
      PxKnob  := Reread.GetPixel(12, 12);  // left side: knob, must be white
      PxTrack := Reread.GetPixel(36, 12);  // right side: dark track

      AssertTrue('no-caption OFF knob R > 200 (white)', PxKnob.red > 200);
      AssertTrue('no-caption OFF knob G > 200 (white)', PxKnob.green > 200);
      AssertTrue('no-caption OFF knob B > 200 (white)', PxKnob.blue > 200);
      AssertTrue('no-caption OFF track right: R < 100 (dark)', PxTrack.red < 100);
    finally
      Reread.Free;
    end;
  finally
    Bmp.Free;
    Form.Free;
    Ctl.Free;
  end;
end;

{ TTyToggleSwitchSizeFloorTest }

procedure TTyToggleSwitchSizeFloorTest.TestMinimumFitsTheCaption;
{ The floor covers the caption's ink, and an impossible request is clamped up instead of
  quietly cutting the bottom off the text. }
var
  F: TForm;
  Sw: TTyToggleSwitchProbe;
  tw, th: Integer;
begin
  F := TForm.CreateNew(nil);
  try
    Sw := TTyToggleSwitchProbe.Create(F);
    Sw.Parent := F;
    Sw.Font.PixelsPerInch := 96;
    Sw.Caption := '同步';
    Sw.CallMeasure(96, tw, th);

    AssertTrue('the height floor covers the caption ink', Sw.Constraints.EffectiveMinHeight >= th);
    AssertTrue('the width floor covers the caption too', Sw.Constraints.EffectiveMinWidth >= tw);

    Sw.Height := 3;
    Sw.Width := 3;
    AssertTrue('a too-short request is clamped up', Sw.Height >= th);
    AssertTrue('a too-narrow request is clamped up', Sw.Width >= tw);
  finally
    F.Free;
  end;
end;

procedure TTyToggleSwitchSizeFloorTest.TestMinimumWidthIsThePreferredWidth;
{ The floor must REUSE the preferred width, not re-derive it: the switch zone is height-
  derived (the 44:24 pill) and the caption sits beyond a gap, and two copies of that sum
  are two things that can drift — the drift would show as a caption cut by exactly the term
  one copy forgot. }
var
  Ctl: TTyStyleController;
  Sw: TTyToggleSwitchProbe;
  pw, ph: Integer;
begin
  Ctl := TTyStyleController.Create(nil);
  try
    Sw := TTyToggleSwitchProbe.Create(nil);
    try
      Sw.Controller := Ctl;
      Sw.Font.PixelsPerInch := 96;
      Sw.Height := 24;
      Ctl.LoadThemeCss('TyToggleSwitch { background: #444444; color: #000000; font-size: 12px; }');
      Sw.Caption := 'Synchronise automatically';
      Sw.Invalidate;                    // the seam a theme switch arrives on
      Sw.CallPreferred(pw, ph);
      AssertEquals('the width floor IS the preferred width', pw, Sw.Constraints.EffectiveMinWidth);
    finally Sw.Free; end;
  finally Ctl.Free; end;
end;

procedure TTyToggleSwitchSizeFloorTest.TestNoCaptionNoFloor;
{ With no caption there is no ink that can be clipped: the pill is drawn to the client rect
  and the knob is derived from the height, so a small bare switch is a small bare switch, not
  a broken one. Flooring it at its 44x24 default would invent a rule nobody asked for — and
  would silently resize every bare switch a host deliberately made small. }
var
  F: TForm;
  Sw: TTyToggleSwitch;
begin
  F := TForm.CreateNew(nil);
  try
    Sw := TTyToggleSwitch.Create(F);
    Sw.Parent := F;
    Sw.Caption := 'Something';          // floor goes up...
    Sw.Caption := '';                   // ...and must come back down with the caption
    AssertEquals('a bare switch publishes no width floor', 0, Sw.Constraints.EffectiveMinWidth);
    AssertEquals('nor a height one', 0, Sw.Constraints.EffectiveMinHeight);
    Sw.SetBounds(0, 0, 20, 14);
    AssertEquals('so a deliberately small bare switch keeps its width', 20, Sw.Width);
    AssertEquals('and its height', 14, Sw.Height);
  finally
    F.Free;
  end;
end;

procedure TTyToggleSwitchSizeFloorTest.TestMinimumSurvivesAHeightPinningParent;
{ The floor must not reopen the fight a proposed HEIGHT once started: a bar pins every child
  to its ButtonHeight, and a child that answers back bounced until LCL aborted with
  "ChangeBounds loop detected". Constraints clamp inside SetBounds with no negotiation.
  Reaching the end of this test IS the assertion. }
var
  F: TForm;
  Bar: TTyToolBar;
  Sw: TTyToggleSwitch;
begin
  F := TForm.CreateNew(nil);
  try
    Bar := TTyToolBar.Create(F);
    Bar.Parent := F;
    Bar.ButtonHeight := 40;
    Sw := TTyToggleSwitch.Create(Bar);
    Sw.Parent := Bar;
    Sw.Caption := '同步';
    Sw.AutoSize := True;
    Bar.ButtonHeight := 41;             // a loop would abort the process here
    AssertTrue('the bar asks for a height the floor can honour',
      Sw.Constraints.EffectiveMinHeight <= 40);
  finally
    F.Free;
  end;
end;

procedure TTyToggleSwitchSizeFloorTest.TestSmallerFontLowersTheMinimum;
{ The floor is DERIVED, not a wall: a theme with a smaller font lowers it, which is what
  makes "override the CSS if you want it smaller" a coherent answer instead of a refusal. }
var
  F: TForm;
  Ctl: TTyStyleController;
  Sw: TTyToggleSwitch;
  big, small: Integer;
begin
  F := TForm.CreateNew(nil);
  Ctl := TTyStyleController.Create(nil);
  try
    Sw := TTyToggleSwitch.Create(F);
    Sw.Parent := F;
    Sw.Controller := Ctl;
    Sw.Caption := '同步';

    Ctl.LoadThemeCss('TyToggleSwitch { background: #444444; color: #000000; font-size: 24px; }');
    Sw.Invalidate;
    big := Sw.Constraints.EffectiveMinHeight;

    Ctl.LoadThemeCss('TyToggleSwitch { background: #444444; color: #000000; font-size: 8px; }');
    Sw.Invalidate;
    small := Sw.Constraints.EffectiveMinHeight;

    AssertTrue(Format('a smaller theme font lowers the floor (%d -> %d)', [big, small]),
      small < big);
  finally
    Ctl.Free;
    F.Free;
  end;
end;

function NeededWidth(ASwitch: TTyToggleSwitchProbe): Integer;
var
  h: Integer;
begin
  ASwitch.CallPreferred(Result, h);
end;

function TTyToggleSwitchSizeFloorTest.Need(ASwitch: TTyToggleSwitchProbe): Integer;
begin
  Result := NeededWidth(ASwitch);
end;

{ No repaint in between: until one came the old least width was enforced, and that is the width a
  layout got. }
procedure TTyToggleSwitchSizeFloorTest.TestTheMinimumWidthGoesWithTheHeight;
const
  CHeights: array[0..4] of Integer = (60, 30, 100, 24, 41);
var
  F: TForm;
  Sw: TTyToggleSwitchProbe;
  texts, i: Integer;
  s: string;
begin
  F := TForm.CreateNew(nil);
  try
    for texts := 1 to 3 do   // the caption, the state's text, both
    begin
      Sw := TTyToggleSwitchProbe.Create(F);
      Sw.Parent := F;
      if texts and 1 <> 0 then Sw.Caption := 'Synchronise';
      Sw.ShowStateCaption := texts and 2 <> 0;
      for i := 0 to High(CHeights) do
      begin
        s := Format('texts %d, %d high: ', [texts, CHeights[i]]);
        Sw.SetBounds(0, 0, 10, CHeights[i]);
        AssertEquals(s + 'setup', CHeights[i], Sw.Height);
        AssertEquals(s + 'the least width', Need(Sw), Sw.Constraints.EffectiveMinWidth);
        AssertEquals(s + 'and no narrower, by the same call', Need(Sw), Sw.Width);
      end;
      Sw.Height := 80;
      AssertEquals('Height alone', Need(Sw), Sw.Width);
      Sw.Free;
    end;
  finally
    F.Free;
  end;
end;

procedure TTyToggleSwitchSizeFloorTest.TestAHeightItCannotHaveDoesNotCount;
var
  F: TForm;
  Sw: TTyToggleSwitchProbe;
begin
  F := TForm.CreateNew(nil);
  try
    Sw := TTyToggleSwitchProbe.Create(F);
    Sw.Parent := F;
    Sw.Caption := 'Synchronise';
    Sw.SetBounds(0, 0, 10, 1);
    AssertTrue('setup: no lower than its text', Sw.Height > 8);
    AssertEquals('as wide as that height needs', Need(Sw), Sw.Width);
    Sw.Constraints.MaxHeight := 50;
    Sw.SetBounds(0, 0, 10, 90);
    AssertEquals('setup: no higher than it may', 50, Sw.Height);
    AssertEquals('nor wider for it', Need(Sw), Sw.Width);
  finally
    F.Free;
  end;
end;

procedure TTyToggleSwitchSizeFloorTest.TestNothingIsMeasuredForAnotherHeight;
var
  F: TForm;
  Sw: TTyToggleSwitchProbe;
  w: Integer;
begin
  F := TForm.CreateNew(nil);
  try
    Sw := TTyToggleSwitchProbe.Create(F);
    Sw.Parent := F;
    Sw.Caption := 'Synchronise';
    w := Sw.Constraints.EffectiveMinWidth;
    Sw.Measured := 0;
    Sw.Height := 60;
    AssertTrue('setup: another least width', Sw.Constraints.EffectiveMinWidth > w);
    Sw.Height := 24;
    Sw.Width := 400;
    Sw.SetBounds(5, 5, 420, 24);
    AssertEquals('the text is the same', 0, Sw.Measured);
  finally
    F.Free;
  end;
end;

procedure TTyToggleSwitchSizeFloorTest.TestWithoutATextAnyHeightLeavesTheWidthFree;
var
  F: TForm;
  Sw: TTyToggleSwitchProbe;
begin
  F := TForm.CreateNew(nil);
  try
    Sw := TTyToggleSwitchProbe.Create(F);
    Sw.Parent := F;
    Sw.Caption := 'Synchronise';
    Sw.Caption := '';
    Sw.SetBounds(0, 0, 20, 60);
    AssertEquals('it has no least width', 0, Sw.Constraints.EffectiveMinWidth);
    AssertEquals('at any height', 20, Sw.Width);
  finally
    F.Free;
  end;
end;

procedure TTyToggleSwitchSizeFloorTest.TestItsNeighbourInAFlowPanelMovesAtOnce;
var
  F: TForm;
  P: TTyFlowPanel;
  Sw, Next: TTyToggleSwitchProbe;
begin
  F := TForm.CreateNew(nil);
  try
    P := TTyFlowPanel.Create(F);
    P.Parent := F;
    P.SetBounds(0, 0, 900, 200);
    Sw := TTyToggleSwitchProbe.Create(F);
    Sw.Parent := P;
    Sw.Caption := 'Synchronise';
    Sw.SetBounds(0, 0, 10, 24);
    Next := TTyToggleSwitchProbe.Create(F);
    Next.Parent := P;
    AssertEquals('setup: side by side', Sw.Left + Sw.Width, Next.Left);
    Sw.Height := 60;
    AssertEquals('wider by itself', Need(Sw), Sw.Width);
    AssertEquals('still side by side', Sw.Left + Sw.Width, Next.Left);
    Sw.SetBounds(Sw.Left, Sw.Top, 10, 30);
    AssertEquals('and narrower again', Need(Sw), Sw.Width);
    AssertEquals('the neighbour too', Sw.Left + Sw.Width, Next.Left);
  finally
    F.Free;
  end;
end;

{ ScaleBy sets bounds of another height too, and scales what the texts were measured to with them:
  held to the whole of it, the switch came out wider than the rest of the form. }
procedure TTyToggleSwitchSizeFloorTest.TestScaleByTakesTheTextsShareAlong;
var
  F: TForm;
  Sw: TTyToggleSwitchProbe;
  w: Integer;
begin
  F := TForm.CreateNew(nil);
  try
    Sw := TTyToggleSwitchProbe.Create(F);
    Sw.Parent := F;
    Sw.Caption := 'Synchronise';
    Sw.SetBounds(0, 0, 10, 48);
    w := Sw.Width;
    Sw.ScaleBy(1, 2);
    AssertEquals('setup: half as high', 24, Sw.Height);
    AssertTrue(Format('and half as wide (%d of %d)', [Sw.Width, w]), Abs(2 * Sw.Width - w) <= 2);
    { a font of its own is scaled first, and measured in the switch that is as high as it was }
    Sw.Font.Size := 24;
    Sw.SetBounds(0, 0, 10, 80);
    w := Sw.Width;
    Sw.ScaleBy(1, 2);
    AssertEquals('setup: half as high again', 40, Sw.Height);
    AssertTrue(Format('with a font of its own (%d of %d)', [Sw.Width, w]),
      Abs(2 * Sw.Width - w) <= 8);
  finally
    F.Free;
  end;
end;

{ Qt holds a widget to the limits it was last given: a switch that gets lower and narrower in one
  call would keep the old least width there. }
procedure TTyToggleSwitchSizeFloorTest.TestTheWidgetsetHearsOfItBeforeTheBounds;
var
  F: TForm;
  Sw: TTyToggleSwitchProbe;
begin
  F := TForm.CreateNew(nil);
  try
    Sw := TTyToggleSwitchProbe.Create(F);
    Sw.Parent := F;
    Sw.Caption := 'Synchronise';
    Sw.SetBounds(0, 0, 10, 60);
    Sw.ToldWidth := 0;
    Sw.SetBounds(0, 0, 10, 24);
    AssertEquals('the new least width', Need(Sw), Sw.ToldWidth);
    AssertEquals('while it was as high as before', 60, Sw.ToldAt);
  finally
    F.Free;
  end;
end;

{ TToggleSwitchStretchTest }

const
  CKinds: array[0..2] of string = ('stack', 'relative', 'page scroller');

procedure TToggleSwitchStretchTest.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TToggleSwitchStretchTest.NewForm(AShow: Boolean);
begin
  FreeAndNil(FForm);
  FForm := TForm.CreateNew(nil);
  FForm.Font.PixelsPerInch := 96;
  FForm.Position := poDesigned;
  FForm.BorderStyle := bsNone;
  FForm.SetBounds(-6000, -6000, 600, 300);
  FForm.Visible := AShow;
end;

procedure TToggleSwitchStretchTest.Settle;
begin
  if FForm.Visible then Application.ProcessMessages;
end;

procedure TToggleSwitchStretchTest.ToDensity(AFrom, ATo: Integer);
begin
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, FForm.Width,
    MulDiv(FForm.Width, ATo, AFrom));
  Settle;
end;

procedure TToggleSwitchStretchTest.Stretched(AKind: Integer; AAlign: TAlign; AHeight: Integer;
  AHost: TWinControl);
var
  p: TWinControl;
begin
  case AKind of
    0: begin
         p := TTyStackPanel.Create(FForm);
         TTyStackPanel(p).Orientation := spoHorizontal;
         TTyStackPanel(p).VerticalPositioning := spvpFill;
       end;
    1: p := TTyRelativePanel.Create(FForm);
  else
    p := TTyPageScroller.Create(FForm);
  end;
  p.SetBounds(0, 0, 600, AHeight);
  p.Parent := AHost;
  p.Align := AAlign;
  FSw := TTyToggleSwitchProbe.Create(FForm);
  FSw.Caption := 'Synchronise';
  FSw.Parent := p;
  FNext := nil;
  if AKind < 2 then
  begin
    FNext := TTyToggleSwitchProbe.Create(FForm);
    FNext.Parent := p;
  end;
  if AKind = 1 then
    with TTyRelativePanel(p).ControlCollection do
    begin
      ItemOf(FSw).AlignLeftWithPanel := True;
      ItemOf(FSw).AlignTopWithPanel := True;
      ItemOf(FSw).AlignBottomWithPanel := True;
      ItemOf(FNext).RightOf := FSw;
      ItemOf(FNext).AlignTopWithPanel := True;
    end;
  if AKind = 2 then TTyPageScroller(p).Control := FSw;
  Settle;
  { a little more than it needs, so that no rounding of a minimum counts }
  FSw.Width := FSw.Constraints.EffectiveMinWidth + 6;
  Settle;
end;

function TToggleSwitchStretchTest.Where: string;
begin
  Result := Format('%d wide, %d high', [FSw.Width, FSw.Height]);
  if FNext <> nil then Result := Result + Format(', the next at %d', [FNext.Left]);
end;

{ The panel scales the height it hands out, or gets another one when LCL lays the form out after the
  pass; until then it is the old one. Each of them made the switch as wide as it needs to be there. }
procedure TToggleSwitchStretchTest.TheWidthIsTheSameAfterEveryMonitor;
const
  CAligns: array[0..3] of TAlign = (alNone, alClient, alLeft, alTop);
  CTrip: array[0..5] of Integer = (144, 96, 192, 96, 120, 96);
var
  shown, kind, a, h, i, from: Integer;
  was, s: string;
begin
  for shown := 0 to 1 do
    for kind := 0 to High(CKinds) do
      for a := 0 to High(CAligns) do
        for h := 0 to 1 do
        begin
          NewForm(shown = 1);
          FForm.Height := 60 + 240 * h;
          Stretched(kind, CAligns[a], FForm.Height, FForm);
          s := Format('%s, align %d, %d high, shown %d: ', [CKinds[kind], Ord(CAligns[a]),
            FForm.Height, shown]);
          AssertTrue(s + 'setup: stretched', FSw.Height > FForm.Height div 2);
          AssertEquals(s + 'setup: hardly wider than it has to be',
            FSw.Constraints.EffectiveMinWidth + 6, FSw.Width);
          was := Where;
          from := 96;
          for i := 0 to High(CTrip) do
          begin
            ToDensity(from, CTrip[i]);
            from := CTrip[i];
            if from = 96 then AssertEquals(s + Format('after stop %d', [i]), was, Where);
          end;
        end;
end;

{ LCL lays a page out when it shows, however many monitors later. }
procedure TToggleSwitchStretchTest.AlsoOnAPageThatDoesNotShow;
var
  kind, i: Integer;
  pages: TPageControl;
  was: string;
begin
  for kind := 0 to High(CKinds) do
  begin
    NewForm(True);
    pages := TPageControl.Create(FForm);
    pages.Align := alClient;
    pages.Parent := FForm;
    pages.AddTabSheet;
    pages.AddTabSheet;
    pages.ActivePageIndex := 0;
    Stretched(kind, alClient, 200, pages.Pages[0]);
    was := Where;
    for i := 0 to 1 do
    begin
      ToDensity(96, 192);
      pages.ActivePageIndex := 1;
      Settle;
      ToDensity(192, 120);
      ToDensity(120, 96);
      pages.ActivePageIndex := 0;
      Settle;
      AssertEquals(CKinds[kind], was, Where);
    end;
  end;
end;

procedure TToggleSwitchStretchTest.AndWhenTheWindowWasHigher;
var
  kind: Integer;
  was: string;
begin
  for kind := 0 to High(CKinds) do
  begin
    NewForm(True);
    FForm.Height := 60;
    Stretched(kind, alClient, 60, FForm);
    was := Where;
    FForm.Height := 500;
    Settle;
    AssertTrue(CKinds[kind] + ', setup: wider in the higher window', FSw.Width > 400);
    FForm.Height := 60;
    Settle;
    AssertEquals(CKinds[kind], was, Where);
  end;
end;

{ On a form that does not show there is no second layout to put it right. }
procedure TToggleSwitchStretchTest.TheNextOneIsBesideItAtOnce;
var
  kind, h, gap: Integer;
begin
  for kind := 0 to 1 do
  begin
    NewForm(False);
    Stretched(kind, alNone, 60, FForm);
    gap := FNext.Left - FSw.Left - FSw.Width;
    for h := 1 to 3 do
    begin
      FSw.Parent.Height := 100 + 70 * (h mod 2);
      AssertTrue(CKinds[kind] + ', setup: stretched', FSw.Height > 80);
      AssertTrue(CKinds[kind] + ', setup: as wide as that takes',
        FSw.Width >= FSw.Constraints.EffectiveMinWidth);
      AssertEquals(Format('%s, %d high', [CKinds[kind], FSw.Parent.Height]), gap,
        FNext.Left - FSw.Left - FSw.Width);
    end;
    { stretched anew, in a panel that keeps its size }
    if kind = 0 then TTyStackPanel(FSw.Parent).VerticalPositioning := spvpCenter
    else TTyRelativePanel(FSw.Parent).ControlCollection.ItemOf(FSw).AlignBottomWithPanel := False;
    FSw.Height := 20;
    AssertTrue(CKinds[kind] + ', setup: low', FSw.Height < 30);
    if kind = 0 then TTyStackPanel(FSw.Parent).VerticalPositioning := spvpFill
    else TTyRelativePanel(FSw.Parent).ControlCollection.ItemOf(FSw).AlignBottomWithPanel := True;
    AssertTrue(CKinds[kind] + ', setup: high again', FSw.Height > 80);
    AssertEquals(CKinds[kind] + ', stretched anew', gap, FNext.Left - FSw.Left - FSw.Width);
  end;
end;

procedure TToggleSwitchStretchTest.AlignedByItselfToo;
const
  CAligns: array[0..3] of TAlign = (alLeft, alRight, alNone, alNone);
  CAnchors: array[0..3] of TAnchors = ([], [], [akLeft, akTop, akBottom],
    [akRight, akTop, akBottom]);
var
  i, w: Integer;
  s, was: string;
begin
  for i := 0 to High(CAligns) do
  begin
    NewForm(True);
    FForm.Height := 60;
    FSw := TTyToggleSwitchProbe.Create(FForm);
    FSw.Caption := 'Synchronise';
    FSw.SetBounds(0, 0, 10, 60);
    FSw.Parent := FForm;
    FSw.Width := FSw.Constraints.EffectiveMinWidth + 6;
    if i = 3 then FSw.Left := 600 - FSw.Width;
    if CAligns[i] <> alNone then FSw.Align := CAligns[i] else FSw.Anchors := CAnchors[i];
    Settle;
    w := FSw.Width;
    s := Format('case %d: ', [i]);
    AssertEquals(s + 'setup', FSw.Constraints.EffectiveMinWidth + 6, w);
    was := Format('%d %d %d', [FSw.Left, w, FSw.Height]);
    FForm.Height := 500;
    Settle;
    AssertEquals(s + 'as high as the window', 500, FSw.Height);
    AssertEquals(s + 'and as wide as that takes', FSw.Constraints.EffectiveMinWidth, FSw.Width);
    if Odd(i) then AssertEquals(s + 'at the right edge', 600, FSw.Left + FSw.Width)
    else AssertEquals(s + 'at the left edge', 0, FSw.Left);
    FForm.Height := 60;
    Settle;
    AssertEquals(s + 'and back', was, Format('%d %d %d', [FSw.Left, FSw.Width, FSw.Height]));
    ToDensity(96, 192);
    ToDensity(192, 96);
    AssertEquals(s + 'from another monitor too', was,
      Format('%d %d %d', [FSw.Left, FSw.Width, FSw.Height]));
  end;
end;

procedure TToggleSwitchStretchTest.ItGrowsAwayFromTheEdgeItIsAnchoredTo;
const
  CAnchors: array[0..4] of TAnchors = ([akRight, akTop], [akRight, akBottom], [akLeft, akTop],
    [akLeft, akTop, akRight], []);
var
  shown, i, auto, rtl, inPanel, edge, narrow: Integer;
  host: TWinControl;
  s: string;

  { the edge that stays where it is }
  function FixedEdge: Integer;
  begin
    Result := FSw.Left;
    if CAnchors[i] * [akLeft, akRight] = [akRight] then Result := FSw.Left + FSw.Width;
  end;

  procedure SetHigh(AHeight: Integer);
  begin
    FSw.Height := AHeight;
    Settle;
    AssertEquals(s + Format('%d high: the edge', [AHeight]), edge, FixedEdge);
    AssertTrue(s + Format('%d high: room for the caption', [AHeight]), FSw.Width >= NeededWidth(FSw));
  end;

begin
  for shown := 0 to 1 do
    for i := 0 to High(CAnchors) do
      for auto := 0 to 1 do
        for rtl := 0 to 1 do
          for inPanel := 0 to 1 do
          begin
            NewForm(shown = 1);
            if rtl = 1 then FForm.BiDiMode := bdRightToLeft;
            host := FForm;
            if inPanel = 1 then
            begin
              host := TPanel.Create(FForm);
              host.SetBounds(0, 0, 600, 300);
              host.Parent := FForm;
            end;
            FSw := TTyToggleSwitchProbe.Create(FForm);
            FSw.Caption := 'Synchronise';
            FSw.SetBounds(400, 100, 10, 24);
            FSw.Parent := host;
            FSw.Anchors := CAnchors[i];
            FSw.AutoSize := auto = 1;
            Settle;
            FSw.Left := 400;
            Settle;
            edge := FixedEdge;
            narrow := FSw.Width;
            s := Format('shown %d, anchors %d, AutoSize %d, right to left %d, in a panel %d, ',
              [shown, i, auto, rtl, inPanel]);
            SetHigh(60);
            AssertTrue(s + 'setup: wider', FSw.Width > narrow);
            SetHigh(24);
            AssertEquals(s + 'as wide as it was', narrow, FSw.Width);
            SetHigh(90);
            SetHigh(48);
          end;
end;

procedure TToggleSwitchStretchTest.TheLastWidthAskedForIsTheOneItWasGiven;
var
  low, high: Integer;
begin
  NewForm(False);
  FSw := TTyToggleSwitchProbe.Create(FForm);
  FSw.Caption := 'Synchronise';
  FSw.Parent := FForm;
  FSw.SetBounds(0, 0, 10, 24);
  low := FSw.Width;
  FSw.Height := 60;
  high := FSw.Width;
  AssertTrue('setup', high > low + 20);
  { asked for while it is high }
  FSw.Width := high + 7;
  FSw.Height := 24;
  AssertEquals('a width it can have at any height', high + 7, FSw.Width);
  FSw.Width := low + 5;
  FSw.Height := 60;
  AssertEquals('setup: as wide as it has to be', high, FSw.Width);
  FSw.Width := 3;
  AssertEquals('setup: refused', high, FSw.Width);
  FSw.Height := 24;
  AssertEquals('the one before', low + 5, FSw.Width);
  { moved, and set to the size it has: nobody asked for a width }
  FSw.Height := 60;
  FSw.SetBounds(30, 40, FSw.Width, FSw.Height);
  FSw.Height := 24;
  AssertEquals('the one before that', low + 5, FSw.Width);
end;

{ Only a height is taken back. What a caption needed stays, as with a button. }
procedure TToggleSwitchStretchTest.ACaptionThatNeededMoreIsNoHeight;
var
  w: Integer;
begin
  NewForm(True);
  FSw := TTyToggleSwitchProbe.Create(FForm);
  FSw.Caption := 'Sync';
  FSw.Parent := FForm;
  FSw.SetBounds(0, 0, 10, 24);
  Settle;
  w := FSw.Width;
  FSw.Caption := 'Synchronise everything there is';
  Settle;
  AssertTrue('setup: wider for its caption', FSw.Width > w + 20);
  w := FSw.Width;
  FSw.Caption := 'Sync';
  Settle;
  AssertEquals('setup: it does not shrink', w, FSw.Width);
  FSw.Height := 26;
  Settle;
  AssertEquals('nor at another height', w, FSw.Width);
  { nor what its first caption needed at the height it had without one }
  FSw.Caption := '';
  FSw.SetBounds(0, 0, 40, 24);
  FSw.Height := 60;
  FSw.Caption := 'Sync';
  Settle;
  w := FSw.Width;
  AssertTrue('setup: wider for it', w > 60);
  FSw.Height := 24;
  Settle;
  AssertEquals('the first caption', w, FSw.Width);
end;

{ To the pixel: nothing is given to it on the way that was not measured. }
procedure TToggleSwitchStretchTest.AtItsLeastWidthItIsAsWideAsOutsideAPanel;
const
  CTrip: array[0..5] of Integer = (144, 96, 192, 96, 120, 96);
var
  i, k, from: Integer;
  flow, beside: TWinControl;
  ins, outs: array[0..11] of TTyToggleSwitchProbe;
begin
  NewForm(True);
  flow := TTyFlowPanel.Create(FForm);
  flow.SetBounds(0, 0, 600, 140);
  flow.Parent := FForm;
  beside := TPanel.Create(FForm);
  beside.SetBounds(0, 140, 600, 140);
  beside.Parent := FForm;
  for i := 0 to High(ins) do
  begin
    ins[i] := TTyToggleSwitchProbe.Create(FForm);
    outs[i] := TTyToggleSwitchProbe.Create(FForm);
    ins[i].Caption := StringOfChar('e', i + 1);
    outs[i].Caption := ins[i].Caption;
    ins[i].Parent := flow;
    outs[i].Parent := beside;
    ins[i].SetBounds(0, 0, 10, 17 + i mod 3);
    outs[i].SetBounds(0, 0, 10, 17 + i mod 3);
  end;
  Settle;
  from := 96;
  for k := 0 to High(CTrip) do
  begin
    ToDensity(from, CTrip[k]);
    from := CTrip[k];
    for i := 0 to High(ins) do
      AssertEquals(Format('stop %d, letters %d', [k, i + 1]), outs[i].Width, ins[i].Width);
  end;
end;

procedure TToggleSwitchStretchTest.WhatItWasGivenIsScaledWithIt;
var
  i, low: Integer;
begin
  for i := 0 to 1 do
  begin
    NewForm(False);
    FSw := TTyToggleSwitchProbe.Create(FForm);
    FSw.Caption := 'Synchronise';
    FSw.Parent := FForm;
    FSw.SetBounds(0, 0, 10, 24);
    FSw.Width := FSw.Width + 20;
    low := FSw.Width;
    FSw.Height := 100;
    AssertTrue('setup: wider', FSw.Width > low);
    if i = 0 then ToDensity(96, 192) else FForm.ScaleBy(2, 1);
    AssertEquals('setup: scaled', 200, FSw.Height);
    FSw.Height := 48;
    AssertEquals(Format('case %d', [i]), 2 * low, FSw.Width);
    if i = 0 then ToDensity(192, 96) else FForm.ScaleBy(1, 2);
    AssertEquals(Format('case %d, and back', [i]), low, FSw.Width);
  end;
end;

initialization
  RegisterTest(TToggleSwitchStretchTest);
  RegisterTest(TTyToggleSwitchTest);
  RegisterTest(TTyToggleSwitchAutoSizeTest);
  RegisterTest(TTyToggleSwitchPixelTest);
  RegisterTest(TTyToggleSwitchSizeFloorTest);
end.
