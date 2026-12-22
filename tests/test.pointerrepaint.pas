unit test.pointerrepaint;
{$mode objfpc}{$H+}

{ #624: what a change of the pointer or focus state repaints. A control whose look is the same
  in the new state as when it was last painted leaves the windows inside it alone, and a
  control that draws nothing but its style is not repainted at all. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ELSE}LCLIntf,{$ENDIF}   { MakeLParam; first: every unit after it wins a name they share }
  Classes, SysUtils, Controls, Forms, Graphics, ExtCtrls, LCLType, LMessages, fpcunit,
  testregistry, BGRABitmap, BGRABitmapTypes, tyControls.Form, tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.Panel,
  tyControls.Button, tyControls.Card, tyControls.TyLabel, tyControls.TabSheet,
  tyControls.PageControl, tyControls.ScrollBox, tyControls.ScrollContent, tyControls.GridPanel,
  tyControls.Image, test.dpi.support;

type
  { A container a program derives itself: it may draw from the pointer state in ways its
    style does not tell, so it is repainted, but the windows inside it are not. }
  THostProbe = class(TTyCustomControl)
  protected
    function GetStyleTypeKey: string; override;
    procedure InvalidateOwnSurface; override;
  public
    NWhole, NOwn: Integer;
    constructor Create(AOwner: TComponent); override;
    procedure Invalidate; override;
  end;

  TPanelProbe = class(TTyPanel)
  protected
    procedure InvalidateOwnSurface; override;
  public
    NWhole, NOwn: Integer;
    procedure Invalidate; override;
  end;

  { a panel a program derives and paints itself: what it draws from, nobody knows }
  TOwnPaintPanel = class(TPanelProbe)
  protected
    procedure Paint; override;
  end;

  TCardProbe = class(TTyCard)
  protected
    procedure InvalidateOwnSurface; override;
  public
    NWhole, NOwn: Integer;
    procedure Invalidate; override;
  end;

  TButtonProbe = class(TTyButton)
  public
    NInvalidate: Integer;
    procedure Invalidate; override;
  end;

  { a child that draws a stretch of its parent's frame, as a scroll bar inside a list does }
  TFramePainterProbe = class(TButtonProbe)
  protected
    function PaintsParentFrame: Boolean; override;
  end;

  TPagerProbe = class(TTyPageControl)
  protected
    procedure InvalidateOwnSurface; override;
  public
    NWhole, NOwn: Integer;
    procedure Invalidate; override;
    { the timer that drives the fade of the tab headers fires }
    procedure FadeTick;
  end;

  { a graphic control a program derives: it may draw from the pointer in its own way }
  TGraphicProbe = class(TTyGraphicControl)
  protected
    function GetStyleTypeKey: string; override;
    procedure Paint; override;
  public
    NInvalidate: Integer;
    procedure Invalidate; override;
  end;

  TLabelProbe = class(TTyLabel)
  public
    NInvalidate: Integer;
    procedure Invalidate; override;
  end;

  TScrollProbe = class(TTyScrollBox)
  public
    NWhole: Integer;
    procedure Invalidate; override;
  end;

  { boxes, contents and grids a program derives and paints itself }
  TOwnPaintBox = class(TScrollProbe)
  protected
    procedure Paint; override;
  end;

  TOwnPaintContent = class(TTyScrollContent)
  protected
    procedure Paint; override;
  end;

  TGridProbe = class(TTyGridPanel)
  public
    NWhole: Integer;
    procedure Invalidate; override;
    { what LCL calls at the end of every layout pass, moved or not }
    procedure LayoutPass;
    procedure Designing;
  end;

  TTyPointerRepaintTest = class(TTestCase)
  private
    FForm: TForm;
    FCtl: TTyStyleController;
    function NewPanel: TPanelProbe;
    function NewHost: THostProbe;
    function NewCard: TCardProbe;
    function NewButton(AParent: TWinControl): TButtonProbe;
    function NewLabel(AParent: TWinControl): TLabelProbe;
    { two pages, a button on each, the first one active }
    function NewPager(out AOnFirst, AOnSecond: TButtonProbe): TPagerProbe;
    { paints AControl and what is in it, as a paint message does }
    procedure PaintOnce(AControl: TControl);
    procedure PanelPaint(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAPanelThatLooksTheSameHoveredIsNotRepainted;
    procedure TestAnEmptyPanelIsNotRepaintedEither;
    procedure TestAPanelWithAHoverLookIsRepaintedWhole;
    procedure TestTheFocusPassingAPanelRepaintsNothing;
    procedure TestAControlNotPaintedYetIsRepaintedWhole;
    procedure TestAThemeLoadedSinceThePaintRepaintsWhole;
    procedure TestAnotherContainerRepaintsItsOwnSurfaceOnly;
    procedure TestAHostWhoseBorderFollowsThePointerRepaintsItsOwnSurface;
    procedure TestAHostWhoseBackgroundFollowsThePointerIsRepaintedWhole;
    procedure TestAChildThatPaintsTheFrameIsToldWithTheSurface;
    procedure TestAContainerWithNoWindowInsideIsInvalidatedAsBefore;
    procedure TestALeafWhoseBorderFollowsThePointerIsInvalidatedAsBefore;
    procedure TestAHostOfLabelsWhoseBorderFollowsThePointerIsInvalidatedAsBefore;
    procedure TestWhatWasPaintedBeforeTheLastPaintIsNotCompared;
    procedure TestTheWindowsInsideAreNotInvalidated;
    procedure TestALabelThatLooksTheSameHoveredIsNotRepainted;
    procedure TestALabelWithAHoverLookIsRepainted;
    procedure TestAnotherGraphicControlKeepsItsRepaint;
    procedure TestTheControlsThatDrawNothingButTheirStyle;
    procedure TestAPanelThatPaintsItselfKeepsItsRepaint;
    procedure TestAPanelWithAnOnPaintHandlerKeepsItsRepaint;
    procedure TestThePointerOverAChildOfACardLeavesTheCardAlone;
    procedure TestACardWithAHeaderRepaintsItsOwnSurface;
    procedure TestACardWithAHoverLookIsRepaintedWhole;
    procedure TestAStepOfTheTabFadeRepaintsTheTabsOnly;
    procedure TestThePointerOverAnotherTabRepaintsTheTabsOnly;
    procedure TestAStepOfTheTabFadeLeavesThePageAlone;
  end;

  { #624: scrolling and laying out repaint what moved into view, not everything. }
  TOwnPaintGrid = class(TGridProbe)
  protected
    procedure Paint; override;
  end;

  TTyScrollRepaintTest = class(TTestCase)
  private
    FForm: TForm;
    FCtl: TTyStyleController;
    FPaints: Integer;
    procedure AppPaints(Sender: TObject);
    function NewBox(out AChild: TButtonProbe): TScrollProbe;
    procedure CheckScrollRepaints(ABox: TScrollProbe; const AWhat: string; AExpected: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestScrollingOverAPlainGroundDoesNotRepaintTheBox;
    procedure TestScrollingOverAGradientRepaintsTheBox;
    procedure TestScrollingOverAPictureRepaintsTheBox;
    procedure TestScrollingLeavesTheWindowsInViewAlone;
    procedure TestALayoutPassThatMovesNothingLeavesAGridPanelAlone;
    procedure TestTheDesignerRepaintsAGridPanelWithItsGuides;
    { #637: what the application paints depends on more than the library knows of }
    procedure TestABoxPaintedInOnPaintIsRepaintedAsItScrolls;
    procedure TestABoxThatPaintsItselfIsRepaintedAsItScrolls;
    procedure TestAContentPaintedByTheApplicationIsRepaintedAsItScrolls;
    procedure TestTheHandlerRunsForAScrollStep;
    procedure TestAGridPaintedInOnPaintFollowsItsTracks;
    procedure TestAGridThatPaintsItselfFollowsItsTracks;
  end;

implementation

const
  { No look of its own for the pointer anywhere. }
  CPlain =
    'TyPanel { background: #FFFFFF; color: #000000; border-width: 0px; }' +
    'TyProbeHost { background: #F0F0F0; color: #000000; border-width: 0px; }' +
    'TyCard { background: #FFFFFF; color: #000000; border-width: 1px; border-color: #808080; }' +
    'TyLabel { color: #000000; }' +
    'TyButton { background: #E0E0E0; color: #000000; }';

{ THostProbe }

constructor THostProbe.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csAcceptsControls];
end;

function THostProbe.GetStyleTypeKey: string;
begin
  Result := 'TyProbeHost';
end;

procedure THostProbe.Invalidate;
begin
  Inc(NWhole);
  inherited Invalidate;
end;

procedure THostProbe.InvalidateOwnSurface;
begin
  Inc(NOwn);
  inherited InvalidateOwnSurface;
end;

{ TPanelProbe }

procedure TPanelProbe.Invalidate;
begin
  Inc(NWhole);
  inherited Invalidate;
end;

procedure TPanelProbe.InvalidateOwnSurface;
begin
  Inc(NOwn);
  inherited InvalidateOwnSurface;
end;

procedure TOwnPaintPanel.Paint;
begin
  inherited Paint;
end;

{ TCardProbe }

procedure TCardProbe.Invalidate;
begin
  Inc(NWhole);
  inherited Invalidate;
end;

procedure TCardProbe.InvalidateOwnSurface;
begin
  Inc(NOwn);
  inherited InvalidateOwnSurface;
end;

{ TButtonProbe }

procedure TButtonProbe.Invalidate;
begin
  Inc(NInvalidate);
  inherited Invalidate;
end;

function TFramePainterProbe.PaintsParentFrame: Boolean;
begin
  Result := True;
end;

{ TPagerProbe }

procedure TPagerProbe.Invalidate;
begin
  Inc(NWhole);
  inherited Invalidate;
end;

procedure TPagerProbe.InvalidateOwnSurface;
begin
  Inc(NOwn);
  inherited InvalidateOwnSurface;
end;

procedure TPagerProbe.FadeTick;
var
  i: Integer;
begin
  for i := 0 to ComponentCount - 1 do
    if (Components[i] is TTimer) and TTimer(Components[i]).Enabled
       and Assigned(TTimer(Components[i]).OnTimer) then
    begin
      TTimer(Components[i]).OnTimer(Components[i]);
      Exit;
    end;
  raise Exception.Create('no fade is running');
end;

{ TScrollProbe }

procedure TScrollProbe.Invalidate;
begin
  Inc(NWhole);
  inherited Invalidate;
end;

{ TGridProbe }

procedure TGridProbe.Invalidate;
begin
  Inc(NWhole);
  inherited Invalidate;
end;

procedure TGridProbe.LayoutPass;
begin
  Resize;
end;

procedure TGridProbe.Designing;
begin
  SetDesigning(True);
end;

{ TGraphicProbe }

function TGraphicProbe.GetStyleTypeKey: string;
begin
  Result := 'TyProbeGraphic';
end;

procedure TGraphicProbe.Paint;
begin
end;

procedure TGraphicProbe.Invalidate;
begin
  Inc(NInvalidate);
  inherited Invalidate;
end;

{ TLabelProbe }

procedure TLabelProbe.Invalidate;
begin
  Inc(NInvalidate);
  inherited Invalidate;
end;

{ TTyPointerRepaintTest }

procedure TTyPointerRepaintTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Font.PixelsPerInch := 96;
  FForm.SetBounds(0, 0, 400, 300);
  { its own controller: read from the process-wide theme, a test is green alone and red in a
    full run }
  FCtl := TTyStyleController.Create(FForm);
  FCtl.LoadThemeCss(CPlain);
end;

procedure TTyPointerRepaintTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TTyPointerRepaintTest.NewPanel: TPanelProbe;
begin
  Result := TPanelProbe.Create(FForm);
  Result.Parent := FForm;
  Result.Controller := FCtl;
  Result.SetBounds(10, 10, 200, 120);
end;

function TTyPointerRepaintTest.NewHost: THostProbe;
begin
  Result := THostProbe.Create(FForm);
  Result.Parent := FForm;
  Result.Controller := FCtl;
  Result.SetBounds(10, 10, 200, 120);
end;

function TTyPointerRepaintTest.NewCard: TCardProbe;
begin
  Result := TCardProbe.Create(FForm);
  Result.Parent := FForm;
  Result.Controller := FCtl;
  Result.SetBounds(10, 10, 200, 120);
end;

function TTyPointerRepaintTest.NewButton(AParent: TWinControl): TButtonProbe;
begin
  Result := TButtonProbe.Create(FForm);
  Result.Parent := AParent;
  Result.Controller := FCtl;
  Result.SetBounds(20, 20, 80, 28);
end;

function TTyPointerRepaintTest.NewLabel(AParent: TWinControl): TLabelProbe;
begin
  Result := TLabelProbe.Create(FForm);
  Result.Parent := AParent;
  Result.Controller := FCtl;
  Result.AutoSize := False;
  Result.Caption := 'Label';
  Result.SetBounds(20, 60, 80, 20);
end;

function TTyPointerRepaintTest.NewPager(out AOnFirst, AOnSecond: TButtonProbe): TPagerProbe;
begin
  Result := TPagerProbe.Create(FForm);
  Result.Parent := FForm;
  Result.Controller := FCtl;
  Result.Font.PixelsPerInch := 96;
  Result.SetBounds(0, 0, 300, 200);
  AOnFirst := NewButton(Result.AddPage('First'));
  AOnSecond := NewButton(Result.AddPage('Second'));
  Result.ActivePageIndex := 0;
end;

procedure TTyPointerRepaintTest.PaintOnce(AControl: TControl);
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf24bit;
    bmp.SetSize(AControl.Width, AControl.Height);
    TyTestPaintTree(AControl, bmp, nil);
  finally
    bmp.Free;
  end;
end;

procedure TTyPointerRepaintTest.TestAPanelThatLooksTheSameHoveredIsNotRepainted;
var
  panel: TPanelProbe;
  btn: TButtonProbe;
begin
  panel := NewPanel;
  btn := NewButton(panel);
  PaintOnce(panel);
  panel.NWhole := 0;
  panel.NOwn := 0;
  btn.NInvalidate := 0;
  panel.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('pointer in: no whole repaint', 0, panel.NWhole);
  AssertEquals('pointer in: nor of its own surface', 0, panel.NOwn);
  panel.Perform(CM_MOUSELEAVE, 0, 0);
  AssertEquals('pointer out: no whole repaint', 0, panel.NWhole);
  AssertEquals('pointer out: nor of its own surface', 0, panel.NOwn);
  AssertEquals('the button inside was not asked to repaint', 0, btn.NInvalidate);
end;

procedure TTyPointerRepaintTest.TestAnEmptyPanelIsNotRepaintedEither;
var
  panel: TPanelProbe;
begin
  panel := NewPanel;
  PaintOnce(panel);
  panel.NWhole := 0;
  panel.NOwn := 0;
  panel.Perform(CM_MOUSEENTER, 0, 0);
  panel.Perform(CM_MOUSELEAVE, 0, 0);
  AssertEquals('no whole repaint', 0, panel.NWhole);
  AssertEquals('nor of its own surface', 0, panel.NOwn);
end;

procedure TTyPointerRepaintTest.TestAPanelWithAHoverLookIsRepaintedWhole;
var
  panel: TPanelProbe;
begin
  FCtl.LoadThemeCss(CPlain + 'TyPanel:hover { background: #E0FFE0; }');
  panel := NewPanel;
  NewButton(panel);
  PaintOnce(panel);
  panel.NWhole := 0;
  panel.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('pointer in: the panel changes, and the corners of what is in it', 1, panel.NWhole);
  PaintOnce(panel);
  panel.NWhole := 0;
  panel.Perform(CM_MOUSELEAVE, 0, 0);
  AssertEquals('pointer out: and back', 1, panel.NWhole);
end;

procedure TTyPointerRepaintTest.TestTheFocusPassingAPanelRepaintsNothing;
var
  panel: TPanelProbe;
begin
  panel := NewPanel;
  NewButton(panel);
  PaintOnce(panel);
  panel.NWhole := 0;
  panel.NOwn := 0;
  panel.Perform(CM_ENTER, 0, 0);
  panel.Perform(CM_EXIT, 0, 0);
  AssertEquals('no whole repaint', 0, panel.NWhole);
  AssertEquals('nor of its own surface', 0, panel.NOwn);
end;

procedure TTyPointerRepaintTest.TestAControlNotPaintedYetIsRepaintedWhole;
var
  panel: TPanelProbe;
begin
  panel := NewPanel;
  NewButton(panel);
  panel.NWhole := 0;
  panel.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('nothing is known of what is on the screen', 1, panel.NWhole);
end;

procedure TTyPointerRepaintTest.TestAThemeLoadedSinceThePaintRepaintsWhole;
var
  panel: TPanelProbe;
begin
  panel := NewPanel;
  NewButton(panel);
  PaintOnce(panel);
  { the panel has not been painted since: what is on the screen is the old look }
  FCtl.LoadThemeCss(CPlain + 'TyPanel { background: #202020; }');
  panel.NWhole := 0;
  panel.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('the look differs from the one painted', 1, panel.NWhole);
end;

procedure TTyPointerRepaintTest.TestAnotherContainerRepaintsItsOwnSurfaceOnly;
var
  host: THostProbe;
  btn: TButtonProbe;
begin
  host := NewHost;
  btn := NewButton(host);
  PaintOnce(host);
  host.NWhole := 0;
  host.NOwn := 0;
  btn.NInvalidate := 0;
  host.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('pointer in: no whole repaint', 0, host.NWhole);
  AssertEquals('pointer in: its own surface', 1, host.NOwn);
  host.Perform(CM_MOUSELEAVE, 0, 0);
  AssertEquals('pointer out: no whole repaint', 0, host.NWhole);
  AssertEquals('pointer out: its own surface', 2, host.NOwn);
  AssertEquals('the button inside was not asked to repaint', 0, btn.NInvalidate);
end;

procedure TTyPointerRepaintTest.TestAHostWhoseBorderFollowsThePointerRepaintsItsOwnSurface;
var
  host: THostProbe;
  btn: TButtonProbe;
begin
  { what the windows inside take from the host is its background, behind their corners: a
    border of another colour is the host's own picture (the built-in TyPageControl:hover) }
  FCtl.LoadThemeCss(CPlain +
    'TyProbeHost { border-width: 1px; border-color: #808080; }' +
    'TyProbeHost:hover { border-color: #FF0000; }');
  host := NewHost;
  btn := NewButton(host);
  PaintOnce(host);
  host.NWhole := 0;
  host.NOwn := 0;
  btn.NInvalidate := 0;
  host.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('pointer in: no whole repaint', 0, host.NWhole);
  AssertEquals('pointer in: its own surface', 1, host.NOwn);
  PaintOnce(host);
  host.Perform(CM_MOUSELEAVE, 0, 0);
  AssertEquals('pointer out: no whole repaint', 0, host.NWhole);
  AssertEquals('pointer out: its own surface', 2, host.NOwn);
  AssertEquals('the button inside was not asked to repaint', 0, btn.NInvalidate);
end;

procedure TTyPointerRepaintTest.TestAHostWhoseBackgroundFollowsThePointerIsRepaintedWhole;
var
  host: THostProbe;
begin
  FCtl.LoadThemeCss(CPlain + 'TyProbeHost:hover { background: #FFE0E0; }');
  host := NewHost;
  NewButton(host);
  PaintOnce(host);
  host.NWhole := 0;
  host.NOwn := 0;
  host.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('pointer in: the corners of what is in it change too', 1, host.NWhole);
  AssertEquals('so not just its own surface', 0, host.NOwn);
end;

procedure TTyPointerRepaintTest.TestAChildThatPaintsTheFrameIsToldWithTheSurface;
var
  host: THostProbe;
  strip: TFramePainterProbe;
  btn: TButtonProbe;
begin
  host := NewHost;
  btn := NewButton(host);
  strip := TFramePainterProbe.Create(FForm);
  strip.Parent := host;
  strip.Controller := FCtl;
  strip.SetBounds(180, 0, 20, 120);
  PaintOnce(host);
  host.NWhole := 0;
  strip.NInvalidate := 0;
  btn.NInvalidate := 0;
  host.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('no whole repaint', 0, host.NWhole);
  AssertEquals('the child that draws a stretch of the frame repaints with it', 1,
    strip.NInvalidate);
  AssertEquals('the other one does not', 0, btn.NInvalidate);
end;

procedure TTyPointerRepaintTest.TestAContainerWithNoWindowInsideIsInvalidatedAsBefore;
var
  host: THostProbe;
begin
  host := NewHost;
  NewLabel(host);
  PaintOnce(host);
  host.NWhole := 0;
  host.NOwn := 0;
  host.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('a plain Invalidate, which a derived control may count on', 1, host.NWhole);
  AssertEquals('and no other way', 0, host.NOwn);
end;

procedure TTyPointerRepaintTest.TestALeafWhoseBorderFollowsThePointerIsInvalidatedAsBefore;
var
  host: THostProbe;
begin
  FCtl.LoadThemeCss(CPlain +
    'TyProbeHost { border-width: 1px; border-color: #808080; }' +
    'TyProbeHost:hover { border-color: #FF0000; }');
  host := NewHost;
  PaintOnce(host);
  host.NWhole := 0;
  host.NOwn := 0;
  host.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('nothing inside to spare: a plain Invalidate', 1, host.NWhole);
  AssertEquals('and no other way', 0, host.NOwn);
end;

procedure TTyPointerRepaintTest.TestAHostOfLabelsWhoseBorderFollowsThePointerIsInvalidatedAsBefore;
var
  host: THostProbe;
begin
  FCtl.LoadThemeCss(CPlain +
    'TyProbeHost { border-width: 1px; border-color: #808080; }' +
    'TyProbeHost:hover { border-color: #FF0000; }');
  host := NewHost;
  NewLabel(host);   // drawn with the host, no window of its own
  PaintOnce(host);
  host.NWhole := 0;
  host.NOwn := 0;
  host.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('no window inside to spare: a plain Invalidate', 1, host.NWhole);
  AssertEquals('and no other way', 0, host.NOwn);
end;

procedure TTyPointerRepaintTest.TestWhatWasPaintedBeforeTheLastPaintIsNotCompared;
var
  host: THostProbe;
  btn: TButtonProbe;
begin
  FCtl.LoadThemeCss(CPlain + 'TyProbeHost:hover { background: #FFE0E0; }');
  host := NewHost;
  btn := NewButton(host);
  PaintOnce(host);                      // at rest, with a window inside: remembered
  btn.Free;
  host.Perform(CM_MOUSEENTER, 0, 0);
  PaintOnce(host);                      // hovered, with nothing inside: not remembered
  NewButton(host);                      // its corners take the hovered background
  host.NWhole := 0;
  host.NOwn := 0;
  host.Perform(CM_MOUSELEAVE, 0, 0);
  { at rest again: the look of two paints ago, not the one on the screen }
  AssertEquals('the button''s corners change: a whole repaint', 1, host.NWhole);
  AssertEquals('not just the host''s own surface', 0, host.NOwn);
end;

procedure TTyPointerRepaintTest.TestTheWindowsInsideAreNotInvalidated;
{$IFDEF LCLWin32}
var
  host: THostProbe;
  btn: TButtonProbe;
  r: TRect;

  procedure Settle;
  begin
    Windows.RedrawWindow(FForm.Handle, nil, 0, RDW_VALIDATE or RDW_ALLCHILDREN);
  end;

begin
  { Asked of the window system itself: on Win32 LCL's InvalidateRect invalidates the child
    windows too, so a hover on a container reached every window inside it. }
  host := NewHost;
  btn := NewButton(host);
  FForm.HandleNeeded;
  host.HandleNeeded;
  btn.HandleNeeded;
  { A hidden window keeps no update region: shown, far off the screen and not activated. }
  Windows.SetWindowPos(FForm.Handle, 0, -6000, -6000, 0, 0,
    SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE or SWP_SHOWWINDOW);
  Windows.ShowWindow(host.Handle, SW_SHOWNA);
  Windows.ShowWindow(btn.Handle, SW_SHOWNA);
  PaintOnce(host);
  { what the fix is about: a whole Invalidate reaches the button }
  host.Invalidate;
  AssertTrue('setup: a whole repaint of the host reaches the button inside',
    Windows.GetUpdateRect(btn.Handle, @r, False));
  Settle;
  AssertFalse('setup: nothing to paint in the button', Windows.GetUpdateRect(btn.Handle, @r, False));
  AssertFalse('setup: nor in the host', Windows.GetUpdateRect(host.Handle, @r, False));
  host.Perform(CM_MOUSEENTER, 0, 0);
  AssertTrue('pointer in: the host has something to paint',
    Windows.GetUpdateRect(host.Handle, @r, False));
  AssertFalse('pointer in: the button inside has not',
    Windows.GetUpdateRect(btn.Handle, @r, False));
  Settle;
  host.Perform(CM_MOUSELEAVE, 0, 0);
  AssertTrue('pointer out: the host has', Windows.GetUpdateRect(host.Handle, @r, False));
  AssertFalse('pointer out: the button has not', Windows.GetUpdateRect(btn.Handle, @r, False));
end;
{$ELSE}
begin
  { only Win32 repaints the windows inside a window with it }
end;
{$ENDIF}

procedure TTyPointerRepaintTest.TestALabelThatLooksTheSameHoveredIsNotRepainted;
var
  panel: TPanelProbe;
  lbl: TLabelProbe;
begin
  panel := NewPanel;
  lbl := NewLabel(panel);
  PaintOnce(panel);
  lbl.NInvalidate := 0;
  panel.NWhole := 0;
  lbl.Perform(CM_MOUSEENTER, 0, 0);
  lbl.Perform(CM_MOUSELEAVE, 0, 0);
  AssertEquals('the label is not repainted', 0, lbl.NInvalidate);
  AssertEquals('nor the panel it is on', 0, panel.NWhole);
end;

procedure TTyPointerRepaintTest.TestALabelWithAHoverLookIsRepainted;
var
  panel: TPanelProbe;
  lbl: TLabelProbe;
begin
  FCtl.LoadThemeCss(CPlain + 'TyLabel:hover { color: #0000FF; }');
  panel := NewPanel;
  lbl := NewLabel(panel);
  PaintOnce(panel);
  lbl.NInvalidate := 0;
  lbl.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('pointer in', 1, lbl.NInvalidate);
  PaintOnce(panel);
  lbl.NInvalidate := 0;
  lbl.Perform(CM_MOUSELEAVE, 0, 0);
  AssertEquals('pointer out', 1, lbl.NInvalidate);
end;

procedure TTyPointerRepaintTest.TestAnotherGraphicControlKeepsItsRepaint;
var
  panel: TPanelProbe;
  g: TGraphicProbe;
begin
  panel := NewPanel;
  g := TGraphicProbe.Create(FForm);
  g.Parent := panel;
  g.Controller := FCtl;
  g.SetBounds(20, 60, 80, 20);
  PaintOnce(panel);
  g.NInvalidate := 0;
  g.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('pointer in: repainted, as it always was', 1, g.NInvalidate);
  g.Perform(CM_MOUSELEAVE, 0, 0);
  AssertEquals('pointer out', 2, g.NInvalidate);
end;

type
  TWinAccess = class(TTyCustomControl);
  TGraphicAccess = class(TTyGraphicControl);

procedure TTyPointerRepaintTest.TestTheControlsThatDrawNothingButTheirStyle;
var
  panel: TTyPanel;
  box: TTyScrollBox;
  content: TTyScrollContent;
  grid: TTyGridPanel;
  pager: TTyPageControl;
  card: TTyCard;
  img: TTyImage;
  lbl: TTyLabel;
  btn: TTyButton;
begin
  panel := TTyPanel.Create(FForm);
  box := TTyScrollBox.Create(FForm);
  content := TTyScrollContent.Create(FForm);
  grid := TTyGridPanel.Create(FForm);
  pager := TTyPageControl.Create(FForm);
  card := TTyCard.Create(FForm);
  img := TTyImage.Create(FForm);
  lbl := TTyLabel.Create(FForm);
  btn := TTyButton.Create(FForm);
  pager.Parent := FForm;
  grid.Parent := FForm;
  grid.ColumnCount := 2;
  grid.RowCount := 1;
  AssertTrue('a panel', TWinAccess(panel).LookIsItsStyle);
  AssertTrue('a scroll box', TWinAccess(box).LookIsItsStyle);
  AssertTrue('the viewport of a scroll box', TWinAccess(content).LookIsItsStyle);
  AssertTrue('a grid panel', TWinAccess(grid).LookIsItsStyle);
  AssertTrue('setup: the grid has cells', grid.ControlCount > 0);
  AssertTrue('a cell of a grid panel', TWinAccess(grid.Controls[0] as TTyCustomControl).LookIsItsStyle);
  AssertTrue('a page of a pager', TWinAccess(pager.AddPage('Page')).LookIsItsStyle);
  AssertTrue('an image', TGraphicAccess(img).LookIsItsStyle);
  AssertTrue('a label', TGraphicAccess(lbl).LookIsItsStyle);
  { and those that draw more than that }
  AssertFalse('a pager draws the tab under the pointer', TWinAccess(pager).LookIsItsStyle);
  AssertFalse('a button', TWinAccess(btn).LookIsItsStyle);
  AssertFalse('a card with its header strip', TWinAccess(card).LookIsItsStyle);
  card.ShowHeader := False;
  AssertTrue('a card without strips', TWinAccess(card).LookIsItsStyle);
  card.ShowActions := True;
  AssertFalse('a card with its action strip', TWinAccess(card).LookIsItsStyle);
end;

procedure TTyPointerRepaintTest.PanelPaint(Sender: TObject);
begin
end;

procedure TTyPointerRepaintTest.TestAPanelThatPaintsItselfKeepsItsRepaint;
var
  panel: TOwnPaintPanel;
  btn: TButtonProbe;
begin
  panel := TOwnPaintPanel.Create(FForm);
  panel.Parent := FForm;
  panel.Controller := FCtl;
  panel.SetBounds(10, 10, 200, 120);
  btn := NewButton(panel);
  PaintOnce(panel);
  panel.NWhole := 0;
  panel.NOwn := 0;
  btn.NInvalidate := 0;
  panel.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('its own surface is repainted', 1, panel.NOwn);
  AssertEquals('not the whole of it', 0, panel.NWhole);
  AssertEquals('nor the button inside', 0, btn.NInvalidate);
end;

procedure TTyPointerRepaintTest.TestAPanelWithAnOnPaintHandlerKeepsItsRepaint;
var
  panel: TPanelProbe;
begin
  panel := NewPanel;
  NewButton(panel);
  panel.OnPaint := @PanelPaint;
  PaintOnce(panel);
  panel.NWhole := 0;
  panel.NOwn := 0;
  panel.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('the handler may draw from the pointer: its surface is repainted', 1, panel.NOwn);
  AssertEquals('not the whole of it', 0, panel.NWhole);
end;

procedure TTyPointerRepaintTest.TestThePointerOverAChildOfACardLeavesTheCardAlone;
var
  card: TCardProbe;
  btn: TButtonProbe;
begin
  card := NewCard;
  card.ShowHeader := False;
  btn := NewButton(card);
  PaintOnce(card);
  card.NWhole := 0;
  card.NOwn := 0;
  { the pointer comes onto the button from outside the card: LCL passes the button's enter
    up to the card, which is hovered while the pointer is over anything on it }
  btn.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('onto the child: the card is not repainted', 0, card.NWhole);
  AssertEquals('nor its own surface', 0, card.NOwn);
  btn.Perform(CM_MOUSELEAVE, 0, 0);
  AssertEquals('off it: the card is not repainted', 0, card.NWhole);
  AssertEquals('nor its own surface', 0, card.NOwn);
end;

procedure TTyPointerRepaintTest.TestACardWithAHeaderRepaintsItsOwnSurface;
var
  card: TCardProbe;
  btn: TButtonProbe;
begin
  { the header strip has a style of its own that follows the card's state }
  card := NewCard;
  AssertTrue('setup: a card shows its header unless told not to', card.ShowHeader);
  btn := NewButton(card);
  PaintOnce(card);
  card.NWhole := 0;
  card.NOwn := 0;
  btn.NInvalidate := 0;
  btn.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('the card is not repainted whole', 0, card.NWhole);
  AssertEquals('its own surface is', 1, card.NOwn);
end;

procedure TTyPointerRepaintTest.TestACardWithAHoverLookIsRepaintedWhole;
var
  card: TCardProbe;
  btn: TButtonProbe;
begin
  FCtl.LoadThemeCss(CPlain + 'TyCard:hover { background: #F0F8FF; }');
  card := NewCard;
  btn := NewButton(card);
  PaintOnce(card);
  card.NWhole := 0;
  btn.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('onto the child: the card shows its hover look', 1, card.NWhole);
  PaintOnce(card);
  card.NWhole := 0;
  btn.Perform(CM_MOUSELEAVE, 0, 0);
  AssertEquals('off it: and its look at rest', 1, card.NWhole);
  { a frame of another colour is the card's own picture }
  FCtl.LoadThemeCss(CPlain + 'TyCard:hover { border-color: #0000FF; }');
  PaintOnce(card);
  card.NWhole := 0;
  card.NOwn := 0;
  btn.Perform(CM_MOUSEENTER, 0, 0);
  AssertEquals('a hover frame: not the whole card', 0, card.NWhole);
  AssertEquals('its own surface', 1, card.NOwn);
end;

procedure TTyPointerRepaintTest.TestAStepOfTheTabFadeRepaintsTheTabsOnly;
var
  pager: TPagerProbe;
  b1, b2: TButtonProbe;
begin
  pager := NewPager(b1, b2);
  pager.HandleNeeded;   // the fade runs only in a window
  pager.ActivePageIndex := 1;
  AssertTrue('the switch itself repaints the whole control', pager.NWhole > 0);
  pager.NWhole := 0;
  pager.NOwn := 0;
  b2.NInvalidate := 0;
  pager.FadeTick;
  AssertEquals('a step of the fade: no whole repaint', 0, pager.NWhole);
  AssertEquals('the tabs are repainted', 1, pager.NOwn);
  pager.FadeTick;
  AssertEquals('the next step: no whole repaint', 0, pager.NWhole);
  AssertEquals('the tabs again', 2, pager.NOwn);
  AssertEquals('the button on the page was not asked to repaint', 0, b2.NInvalidate);
end;

procedure TTyPointerRepaintTest.TestThePointerOverAnotherTabRepaintsTheTabsOnly;
var
  pager: TPagerProbe;
  b1, b2: TButtonProbe;
  r: TRect;
begin
  pager := NewPager(b1, b2);
  PaintOnce(pager);
  r := pager.TabRect(1);
  AssertTrue('setup: the second tab has a header', r.Right > r.Left);
  pager.NWhole := 0;
  pager.NOwn := 0;
  pager.Perform(LM_MOUSEMOVE, 0, MakeLParam((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2));
  AssertEquals('onto the other tab: no whole repaint', 0, pager.NWhole);
  AssertTrue('the tabs are repainted', pager.NOwn > 0);
  pager.NOwn := 0;
  r := pager.TabRect(0);
  pager.Perform(LM_MOUSEMOVE, 0, MakeLParam((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2));
  AssertEquals('back onto the first: no whole repaint', 0, pager.NWhole);
  AssertTrue('the tabs are repainted', pager.NOwn > 0);
end;

procedure TTyPointerRepaintTest.TestAStepOfTheTabFadeLeavesThePageAlone;
{$IFDEF LCLWin32}
var
  pager: TPagerProbe;
  b1, b2: TButtonProbe;
  r: TRect;
begin
  { Asked of the window system: a tab switch painted the new page once for the switch and
    once more for every step of the fade of its tab. }
  pager := NewPager(b1, b2);
  FForm.HandleNeeded;
  pager.HandleNeeded;
  Windows.SetWindowPos(FForm.Handle, 0, -6000, -6000, 0, 0,
    SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE or SWP_SHOWWINDOW);
  Windows.ShowWindow(pager.Handle, SW_SHOWNA);
  pager.ActivePageIndex := 1;
  TyTestSettle(FForm);   // the page gets its place in the pager
  pager.ActivePage.HandleNeeded;
  b2.HandleNeeded;
  Windows.ShowWindow(pager.ActivePage.Handle, SW_SHOWNA);
  Windows.ShowWindow(b2.Handle, SW_SHOWNA);
  Windows.RedrawWindow(FForm.Handle, nil, 0, RDW_VALIDATE or RDW_ALLCHILDREN);
  AssertFalse('setup: nothing to paint on the page', Windows.GetUpdateRect(b2.Handle, @r, False));
  AssertTrue('setup: the page''s window is showing', Windows.IsWindowVisible(pager.ActivePage.Handle));
  AssertTrue('setup: and the button''s', Windows.IsWindowVisible(b2.Handle));
  Windows.GetClientRect(pager.ActivePage.Handle, @r);
  AssertTrue('setup: the page''s window has its size', (r.Right > 100) and (r.Bottom > 100));
  { what the fix is about: a whole Invalidate reaches the button }
  pager.Invalidate;
  AssertTrue('setup: a whole repaint of the pager reaches the button on its page',
    Windows.GetUpdateRect(b2.Handle, @r, False));
  Windows.RedrawWindow(FForm.Handle, nil, 0, RDW_VALIDATE or RDW_ALLCHILDREN);
  pager.FadeTick;
  AssertTrue('a step of the fade: the pager has something to paint',
    Windows.GetUpdateRect(pager.Handle, @r, False));
  AssertFalse('the page has not',
    Windows.GetUpdateRect(pager.ActivePage.Handle, @r, False));
  AssertFalse('nor the button on it', Windows.GetUpdateRect(b2.Handle, @r, False));
end;
{$ELSE}
begin
  { only Win32 repaints the windows inside a window with it }
end;
{$ENDIF}

{ TTyScrollRepaintTest }

procedure TOwnPaintBox.Paint;
begin
  inherited Paint;
end;

procedure TOwnPaintContent.Paint;
begin
  inherited Paint;
end;

procedure TOwnPaintGrid.Paint;
begin
  inherited Paint;
end;

procedure TTyScrollRepaintTest.AppPaints(Sender: TObject);
begin
  Inc(FPaints);
end;

procedure TTyScrollRepaintTest.SetUp;
begin
  FPaints := 0;
  FForm := TForm.CreateNew(nil);
  FForm.Font.PixelsPerInch := 96;
  FForm.SetBounds(0, 0, 400, 300);
  FCtl := TTyStyleController.Create(FForm);
  FCtl.LoadThemeCss(CPlain + 'TyScrollBox { background: #FFFFFF; border-width: 0px; }');
end;

procedure TTyScrollRepaintTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TTyScrollRepaintTest.NewBox(out AChild: TButtonProbe): TScrollProbe;
begin
  Result := TScrollProbe.Create(FForm);
  Result.Parent := FForm;
  Result.Controller := FCtl;
  Result.Font.PixelsPerInch := 96;
  Result.SetBounds(0, 0, 300, 200);
  AChild := TButtonProbe.Create(FForm);
  AChild.Parent := Result.ContentHost;
  AChild.Controller := FCtl;
  AChild.SetBounds(20, 60, 80, 28);
  { something far down, so that the box has a range to scroll }
  with TButtonProbe.Create(FForm) do
  begin
    Parent := Result.ContentHost;
    Controller := FCtl;
    SetBounds(20, 560, 80, 28);
  end;
  Result.UpdateScrollRange;
end;

procedure TTyScrollRepaintTest.TestScrollingOverAPlainGroundDoesNotRepaintTheBox;
var
  box: TScrollProbe;
  btn: TButtonProbe;
begin
  box := NewBox(btn);
  box.NWhole := 0;
  box.ScrollTo(0, 40);
  AssertEquals('setup: it scrolled', 40, box.ScrollY);
  AssertEquals('the button moved with the content', 20, btn.Top);
  AssertEquals('the box is not repainted: what moved is repainted where it came into view',
    0, box.NWhole);
  box.ScrollTo(0, 0);
  AssertEquals('nor on the way back', 0, box.NWhole);
end;

procedure TTyScrollRepaintTest.TestScrollingOverAGradientRepaintsTheBox;
var
  box: TScrollProbe;
  btn: TButtonProbe;
begin
  { what is behind a control's corners is another stretch of the gradient once it has moved }
  FCtl.LoadThemeCss(CPlain +
    'TyScrollBox { background: linear-gradient(180deg, #FFFFFF, #404040); border-width: 0px; }');
  box := NewBox(btn);
  box.NWhole := 0;
  box.ScrollTo(0, 40);
  AssertEquals('setup: it scrolled', 40, box.ScrollY);
  AssertTrue('the box and everything in it is repainted', box.NWhole > 0);
end;

procedure TTyScrollRepaintTest.TestScrollingOverAPictureRepaintsTheBox;
var
  form: TTyForm;
  ctl: TTyStyleController;
  box: TScrollProbe;
  btn: TButtonProbe;
  pic: TBGRABitmap;
  fn: string;
begin
  { a box that shows the form's picture through: every control in it has another stretch of
    the picture behind its corners once it has moved }
  fn := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'tyscrollpic' + IntToStr(GetProcessID) + '.png';
  if Pos(' ', fn) > 0 then
    Ignore('the temp folder has a space in its name: url() cannot name the picture');
  pic := TBGRABitmap.Create(64, 32, BGRA(255, 0, 0));
  try
    pic.FillRect(32, 0, 64, 32, BGRA(0, 0, 255), dmSet);
    pic.SaveToFile(fn);
  finally
    pic.Free;
  end;
  ctl := TTyStyleController.Create(nil);
  form := TTyForm.CreateNew(nil);
  try
    ctl.LoadThemeCss(CPlain + 'TyForm { background: #00C000; background-image: url('
      + StringReplace(fn, '\', '/', [rfReplaceAll]) + '); background-size: stretch; } '
      + 'TyScrollBox { border-width: 0px; }');
    form.SetBounds(0, 0, 400, 300);
    form.Controller := ctl;
    box := TScrollProbe.Create(form);
    box.Parent := form;
    box.Controller := ctl;
    box.ParentBackground := True;
    box.SetBounds(0, 0, 300, 200);
    btn := TButtonProbe.Create(form);
    btn.Parent := box.ContentHost;
    btn.Controller := ctl;
    btn.SetBounds(20, 60, 80, 28);
    with TButtonProbe.Create(form) do
    begin
      Parent := box.ContentHost;
      Controller := ctl;
      SetBounds(20, 560, 80, 28);
    end;
    box.UpdateScrollRange;
    { the picture is there once the form has a window, as it is when it paints }
    form.HandleNeeded;
    box.HandleNeeded;
    btn.HandleNeeded;
    form.EnsureBackdrop;
    box.NWhole := 0;
    box.ScrollTo(0, 40);
    AssertEquals('setup: it scrolled', 40, box.ScrollY);
    AssertTrue('the box and everything in it is repainted', box.NWhole > 0);
  finally
    form.Free;
    ctl.Free;
    DeleteFile(fn);
  end;
end;

procedure TTyScrollRepaintTest.TestScrollingLeavesTheWindowsInViewAlone;
{$IFDEF LCLWin32}
var
  box: TScrollProbe;
  btn: TButtonProbe;
  r: TRect;
begin
  { Asked of the window system: the button stays in view, so the system moves its pixels and
    there is nothing for it to paint. }
  box := NewBox(btn);
  FForm.HandleNeeded;
  Windows.SetWindowPos(FForm.Handle, 0, -6000, -6000, 0, 0,
    SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE or SWP_SHOWWINDOW);
  TyTestSettle(FForm);
  box.HandleNeeded;
  btn.HandleNeeded;
  Windows.ShowWindow(box.Handle, SW_SHOWNA);
  Windows.ShowWindow(btn.Handle, SW_SHOWNA);
  box.UpdateScrollRange;
  Windows.RedrawWindow(FForm.Handle, nil, 0, RDW_VALIDATE or RDW_ALLCHILDREN);
  AssertTrue('setup: the button''s window is showing', Windows.IsWindowVisible(btn.Handle));
  AssertFalse('setup: nothing to paint in the button', Windows.GetUpdateRect(btn.Handle, @r, False));
  box.Invalidate;
  AssertTrue('setup: a whole repaint of the box reaches the button',
    Windows.GetUpdateRect(btn.Handle, @r, False));
  Windows.RedrawWindow(FForm.Handle, nil, 0, RDW_VALIDATE or RDW_ALLCHILDREN);
  box.ScrollTo(0, 40);
  AssertEquals('setup: it scrolled', 40, box.ScrollY);
  AssertFalse('the button, still in view, has nothing to paint',
    Windows.GetUpdateRect(btn.Handle, @r, False));
end;
{$ELSE}
begin
  { only Win32 repaints the windows inside a window with it }
end;
{$ENDIF}

procedure TTyScrollRepaintTest.TestALayoutPassThatMovesNothingLeavesAGridPanelAlone;
var
  grid: TGridProbe;
begin
  grid := TGridProbe.Create(FForm);
  grid.Parent := FForm;
  grid.Controller := FCtl;
  grid.SetBounds(0, 0, 300, 200);
  grid.ColumnCount := 3;
  grid.RowCount := 2;
  grid.LayoutPass;
  grid.NWhole := 0;
  grid.LayoutPass;
  grid.LayoutPass;
  AssertEquals('LCL ends every layout pass with Resize: nothing moved, nothing to repaint',
    0, grid.NWhole);
end;

procedure TTyScrollRepaintTest.TestTheDesignerRepaintsAGridPanelWithItsGuides;
var
  grid: TGridProbe;
begin
  grid := TGridProbe.Create(FForm);
  grid.Designing;
  grid.Parent := FForm;
  grid.Controller := FCtl;
  grid.SetBounds(0, 0, 300, 200);
  grid.ColumnCount := 3;
  grid.RowCount := 2;
  grid.NWhole := 0;
  grid.LayoutPass;
  AssertTrue('the guides are drawn from the tracks', grid.NWhole > 0);
end;

procedure TTyScrollRepaintTest.CheckScrollRepaints(ABox: TScrollProbe; const AWhat: string;
  AExpected: Boolean);
var
  before: Integer;
begin
  before := ABox.ScrollY;
  ABox.NWhole := 0;
  ABox.ScrollTo(0, before + 40);
  AssertEquals(AWhat + ', setup: it scrolled', before + 40, ABox.ScrollY);
  AssertEquals(AWhat + ': repainted', AExpected, ABox.NWhole > 0);
end;

procedure TTyScrollRepaintTest.TestABoxPaintedInOnPaintIsRepaintedAsItScrolls;
var
  box: TScrollProbe;
  btn: TButtonProbe;
begin
  { no child and a range: the canvas of #476, drawn from ScrollX / ScrollY }
  box := TScrollProbe.Create(FForm);
  box.Parent := FForm;
  box.Controller := FCtl;
  box.SetBounds(0, 0, 300, 200);
  box.VertScrollBar.Range := 2000;
  CheckScrollRepaints(box, 'nobody draws in it', False);
  box.OnPaint := @AppPaints;
  CheckScrollRepaints(box, 'a canvas', True);
  { with children too: the picture is under them }
  box := NewBox(btn);
  box.OnPaint := @AppPaints;
  CheckScrollRepaints(box, 'a picture under the children', True);
  box.OnPaint := nil;
  CheckScrollRepaints(box, 'and without the handler as before', False);
end;

procedure TTyScrollRepaintTest.TestABoxThatPaintsItselfIsRepaintedAsItScrolls;
var
  box: TOwnPaintBox;
begin
  box := TOwnPaintBox.Create(FForm);
  box.Parent := FForm;
  box.Controller := FCtl;
  box.SetBounds(0, 0, 300, 200);
  box.VertScrollBar.Range := 2000;
  CheckScrollRepaints(box, 'a box of the application''s', True);
end;

procedure TTyScrollRepaintTest.TestAContentPaintedByTheApplicationIsRepaintedAsItScrolls;

  function BoxWith(AContent: TTyScrollContent): TScrollProbe;
  var
    b: TButtonProbe;
  begin
    Result := TScrollProbe.Create(FForm);
    Result.Parent := FForm;
    Result.Controller := FCtl;
    Result.SetBounds(0, 0, 300, 200);
    AContent.Controller := FCtl;
    AContent.Parent := Result;
    b := TButtonProbe.Create(FForm);
    b.Controller := FCtl;
    b.Parent := AContent;
    b.SetBounds(20, 900, 80, 28);
    Result.UpdateScrollRange;
    AssertTrue('setup: the content is the viewport', Result.ContentHost = AContent);
  end;

var
  c: TTyScrollContent;
begin
  { the children stand on the content, and so does what is painted under them }
  CheckScrollRepaints(BoxWith(TTyScrollContent.Create(FForm)), 'the library''s own', False);
  c := TTyScrollContent.Create(FForm);
  c.OnPaint := @AppPaints;
  CheckScrollRepaints(BoxWith(c), 'a handler on the content', True);
  CheckScrollRepaints(BoxWith(TOwnPaintContent.Create(FForm)), 'a content of the application''s', True);
end;

procedure TTyScrollRepaintTest.TestTheHandlerRunsForAScrollStep;
{$IFDEF LCLWin32}
var
  box: TScrollProbe;
  r: Windows.RECT;
begin
  { in a window: the system is asked for all of the box, and the handler runs }
  box := TScrollProbe.Create(FForm);
  box.Parent := FForm;
  box.Controller := FCtl;
  box.SetBounds(0, 0, 300, 200);
  box.VertScrollBar.Range := 2000;
  box.OnPaint := @AppPaints;
  FForm.HandleNeeded;
  box.HandleNeeded;
  Windows.SetWindowPos(FForm.Handle, 0, -6000, -6000, 0, 0,
    SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE or SWP_SHOWWINDOW);
  Windows.ShowWindow(box.Handle, SW_SHOWNA);
  Windows.RedrawWindow(FForm.Handle, nil, 0, RDW_VALIDATE or RDW_ALLCHILDREN);
  AssertFalse('setup: nothing to paint', Windows.GetUpdateRect(box.Handle, @r, False));
  box.ScrollTo(0, 40);
  AssertTrue('something to paint', Windows.GetUpdateRect(box.Handle, @r, False));
  AssertTrue('the whole height of it', r.Bottom - r.Top >= 199);
  FPaints := 0;
  Windows.UpdateWindow(box.Handle);
  AssertEquals('and the application paints it once', 1, FPaints);
  Windows.ShowWindow(FForm.Handle, SW_HIDE);
end;
{$ELSE}
begin
  { the update region is Win32's to ask for }
end;
{$ENDIF}

procedure TTyScrollRepaintTest.TestAGridPaintedInOnPaintFollowsItsTracks;
var
  grid: TGridProbe;
begin
  grid := TGridProbe.Create(FForm);
  grid.Parent := FForm;
  grid.Controller := FCtl;
  grid.SetBounds(0, 0, 300, 200);
  grid.ColumnCount := 3;
  grid.RowCount := 2;
  grid.OnPaint := @AppPaints;
  grid.NWhole := 0;
  grid.ColumnSizes := '50,*,2*';
  AssertTrue('the columns moved', grid.NWhole > 0);
  grid.NWhole := 0;
  grid.RowCount := 5;
  AssertTrue('another number of rows', grid.NWhole > 0);
end;

procedure TTyScrollRepaintTest.TestAGridThatPaintsItselfFollowsItsTracks;
var
  grid: TOwnPaintGrid;
begin
  grid := TOwnPaintGrid.Create(FForm);
  grid.Parent := FForm;
  grid.Controller := FCtl;
  grid.SetBounds(0, 0, 300, 200);
  grid.ColumnCount := 3;
  grid.NWhole := 0;
  grid.ColumnSizes := '50,*,2*';
  AssertTrue('a grid of the application''s', grid.NWhole > 0);
end;

initialization
  RegisterTest(TTyPointerRepaintTest);
  RegisterTest(TTyScrollRepaintTest);

end.
