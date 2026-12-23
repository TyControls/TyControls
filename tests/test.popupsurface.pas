unit test.popupsurface;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Controls, Graphics, Forms, LCLType, LCLIntf, fpcunit, testregistry,
  tyControls.PopupSurface,
  test.monitorscale,   // #667
  test.adoptwatch,     // #380: the watched content and the form that counts its layout passes
  test.danglingrefs;   // #381: BeginPoison / EndPoison

type
  TPopupSurfaceTest = class(TTestCase)
  published
    procedure PlacesBelowWhenItFits;
    procedure FlipsAboveWhenOffBottom;
    procedure ClampsXIntoScreen;
  end;

  { #380 on the popup surface, the window the minimised ribbon flies its page out in: the
    content it borrowed goes home hidden and shows only where it belongs, and each window
    lays itself out once. Headless: the surface is never put on screen. }
  TPopupSurfaceAdoptTest = class(TTestCase)
  published
    procedure TestReleaseNeverShowsHiddenContentOnItsForm;
    procedure TestReleaseShowsContentOnlyWhereItBelongs;
    procedure TestAdoptLaysThePopupOutOnce;
    procedure TestCloseAfterTheParentIsFreedLeavesItUnparented;
    procedure TestFreeingTheBorrowedControlLetsGoOfIt;
  end;

  { #667: the form is on a monitor of another scale than the primary one. What the window borrows
    is at its form's scale already. }
  TPopupSurfaceScaleTest = class(TTestCase)
  private
    FForm, FTwin: TForm;
    FSurface: TTyPopupSurface;
    { A form with a panel on it held at its right, and on that a control and one held at ITS
      right. The twin is never lent: it is what the form has to look like. }
    function NewForm: TForm;
    procedure CheckLikeTwin(const AWhat: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestWhatItBorrowsKeepsItsSize;
    procedure TestAFormScaledMeanwhileGetsItsControlBackAtItsNewScale;
    procedure TestScaledMeanwhileInAWindowOfAnotherSize;
    procedure TestAFormThatIsNotScaled;
    procedure TestAnApplicationThatIsNotScaled;
    procedure TestControlsOfItsOwnAreScaledToTheMonitor;
  end;

implementation

type
  { A popup surface that counts its own layout passes, the way TLayoutCountForm does. }
  TCountSurface = class(TTyPopupSurface)
  protected
    procedure DoAllAutoSize; override;
  public
    Passes: Integer;
    procedure AdjustSize; override;
  end;

procedure TCountSurface.DoAllAutoSize;
begin
  Inc(Passes);
  inherited DoAllAutoSize;
end;

procedure TCountSurface.AdjustSize;
begin
  if AutoSizingLockCount = 0 then Inc(Passes);
  inherited AdjustSize;
end;

const
  CSurfaceW = 300;
  CSurfaceH = 160;

{ Where the content sits on its own form before the popup borrows it. }
function HomeRect: TRect;
begin
  Result := Rect(20, 30, 220, 130);
end;

procedure TPopupSurfaceTest.PlacesBelowWhenItFits;
var R: TRect;
begin
  // anchor bottom = 40; 200x100 popup fits within an 800-tall screen -> sits at y=40.
  R := TyPopupPlaceBelow(Rect(100, 20, 150, 40), 200, 100, Rect(0, 0, 1000, 800));
  AssertEquals('left', 100, R.Left);
  AssertEquals('top just below anchor', 40, R.Top);
  AssertEquals('right', 300, R.Right);
  AssertEquals('bottom', 140, R.Bottom);
end;

procedure TPopupSurfaceTest.FlipsAboveWhenOffBottom;
var R: TRect;
begin
  // anchor near the bottom; below would overflow -> flip above (top = anchorTop - height).
  R := TyPopupPlaceBelow(Rect(100, 700, 150, 720), 200, 100, Rect(0, 0, 1000, 768));
  AssertEquals('flipped top', 600, R.Top);
  AssertEquals('flipped bottom == anchor top', 700, R.Bottom);
end;

procedure TPopupSurfaceTest.ClampsXIntoScreen;
var R: TRect;
begin
  // would run off the right edge -> clamp so right == screen right.
  R := TyPopupPlaceBelow(Rect(900, 20, 950, 40), 200, 100, Rect(0, 0, 1000, 800));
  AssertEquals('clamped right', 1000, R.Right);
  AssertEquals('clamped left', 800, R.Left);
  // would run off the left edge -> clamp to 0.
  R := TyPopupPlaceBelow(Rect(-50, 20, 0, 40), 200, 100, Rect(0, 0, 1000, 800));
  AssertEquals('clamped to left 0', 0, R.Left);
end;

procedure TPopupSurfaceAdoptTest.TestReleaseNeverShowsHiddenContentOnItsForm;
var
  S: TTyPopupSurface;
  F: TLayoutCountForm;
  W: TWatchedContent;
begin
  // A content left hidden on its form must not show there while it is handed back, not even
  // for a moment. It used to go back still showing from the popup, and the form re-laid itself
  // out after every step (align, parent, bounds, visibility): on screen, the window jumping.
  F := NewWatchedHome(W, HomeRect, False, alNone);
  S := TTyPopupSurface.CreateNew(nil);
  try
    S.SetBounds(0, 0, CSurfaceW, CSurfaceH);
    S.AdoptContent(W);
    AssertTrue('shown in the popup', (W.Parent = S) and W.Visible);
    W.Watching := True;
    F.Passes := 0;
    S.ReleaseContent;
    AssertEquals('never shown on its form while it was handed back', 0, W.ShownOnHome);
    AssertEquals('the form lays itself out once, with the content home', 1, F.Passes);
    AssertSame('home', TWinControl(F), W.Parent);
    AssertTrue('where it was', EqualRect(HomeRect, W.BoundsRect));
    AssertFalse('and hidden, as it was', W.Visible);
  finally
    S.Free;
    F.Free;
  end;
end;

procedure TPopupSurfaceAdoptTest.TestReleaseShowsContentOnlyWhereItBelongs;
var
  S: TTyPopupSurface;
  F: TLayoutCountForm;
  W: TWatchedContent;
begin
  // A content its form shows too comes back showing, but only once it is back where it
  // belongs -- never at the place it held in the popup.
  F := NewWatchedHome(W, HomeRect, True, alNone);
  S := TTyPopupSurface.CreateNew(nil);
  try
    S.SetBounds(0, 0, CSurfaceW, CSurfaceH);
    S.AdoptContent(W);
    // On screen the popup's alignment makes it fill the popup; headless nothing is laid out,
    // so put it where alClient would.
    W.BoundsRect := Rect(0, 0, CSurfaceW, CSurfaceH);
    W.Watching := True;
    F.Passes := 0;
    S.ReleaseContent;
    AssertEquals('never shown on its form anywhere but its own place', 0, W.ShownMisplaced);
    AssertEquals('the form lays itself out once, with the content home', 1, F.Passes);
    AssertSame('home', TWinControl(F), W.Parent);
    AssertTrue('where it was', EqualRect(HomeRect, W.BoundsRect));
    AssertTrue('and showing, as it was', W.Visible);
  finally
    S.Free;
    F.Free;
  end;
end;

procedure TPopupSurfaceAdoptTest.TestAdoptLaysThePopupOutOnce;
var
  S: TCountSurface;
  F: TLayoutCountForm;
  W: TWatchedContent;
begin
  // The way in: the content arrives and is made to fill the popup. That is one change to the
  // popup, so one layout pass; with a pass in between, a popup already up (the ribbon flying
  // its page out again) would show it for a moment at the place it held on its form. The form
  // it leaves sees one change, its leaving, and lays out once.
  F := NewWatchedHome(W, HomeRect, True, alTop);
  S := TCountSurface.CreateNew(nil);
  try
    S.SetBounds(0, 0, CSurfaceW, CSurfaceH);
    S.Passes := 0;
    F.Passes := 0;
    S.AdoptContent(W);
    AssertTrue('in the popup', W.Parent = S);
    AssertEquals('the popup lays itself out once', 1, S.Passes);
    AssertEquals('and the form it came from once', 1, F.Passes);
    S.ReleaseContent;
    AssertSame('back home on release', TWinControl(F), W.Parent);
    AssertTrue('aligned as it was', W.Align = alTop);
  finally
    S.Free;
    F.Free;
  end;
end;

procedure TPopupSurfaceAdoptTest.TestCloseAfterTheParentIsFreedLeavesItUnparented;
var
  S: TTyPopupSurface;
  F: TForm;
  host, W: TWinControl;
begin
  // #381. The borrowed control's own parent is freed while the popup has the control.
  // Closing used to hand it back to the freed parent. It is let go of instead, and the control
  // is left unparented -- what LCL leaves of a freed control's children (it never frees them;
  // their owner does) -- with its own bounds and visibility given back.
  F := TForm.CreateNew(nil);
  S := TTyPopupSurface.CreateNew(nil);
  try
    host := TWinControl.Create(nil);   // owned by nobody, so the test can free it
    host.Parent := F;
    W := TWinControl.Create(F);        // owned by the form: it outlives its parent
    W.Parent := host;
    W.BoundsRect := HomeRect;
    S.AdoptContent(W);
    BeginPoison;   // a hand-back to the freed parent faults every time
    try
      host.Free;
      S.ClosePopup;
    finally
      EndPoison;
    end;
    AssertNull('left unparented', W.Parent);
    AssertTrue('at its own bounds', EqualRect(HomeRect, W.BoundsRect));
    AssertTrue('and showing, as it was', W.Visible);
  finally
    S.Free;
    F.Free;
  end;
end;

procedure TPopupSurfaceAdoptTest.TestFreeingTheBorrowedControlLetsGoOfIt;
var
  S: TTyPopupSurface;
  F: TForm;
  W: TWinControl;
begin
  // #381's other half here: the surface watched neither end. The borrowed control itself is
  // freed while the popup has it (a ribbon page deleted while it is flown out); closing the
  // popup used to hand the freed control back.
  F := TForm.CreateNew(nil);
  S := TTyPopupSurface.CreateNew(nil);
  try
    W := TWinControl.Create(F);
    W.Parent := F;
    S.AdoptContent(W);
    BeginPoison;
    try
      W.Free;
      S.ClosePopup;
    finally
      EndPoison;
    end;
    AssertEquals('nothing left in the popup', 0, S.ControlCount);
  finally
    S.Free;
    F.Free;
  end;
end;

{ ---- TPopupSurfaceScaleTest ---- }

const
  CFar = 20000;   // off every screen

function TPopupSurfaceScaleTest.NewForm: TForm;
var
  p, c: TWinControl;
begin
  Result := TForm.CreateNew(nil);
  Result.SetBounds(CFar, 100, 640, 480);
  p := TWinControl.Create(Result);
  p.Name := 'Lent';
  p.Parent := Result;
  p.SetBounds(400, 30, 200, 100);
  p.Anchors := [akTop, akRight];
  c := TWinControl.Create(Result);
  c.Name := 'Child';
  c.Parent := p;
  c.SetBounds(10, 12, 100, 50);
  c := TWinControl.Create(Result);
  c.Name := 'Pinned';
  c.Parent := p;
  c.SetBounds(150, 70, 40, 20);
  c.Anchors := [akTop, akRight];
  Result.Show;   // off every screen; a form that never showed does not lay itself out
end;

procedure TPopupSurfaceScaleTest.SetUp;
begin
  FForm := NewForm;
  FTwin := NewForm;
  FSurface := TTyPopupSurface.CreateNew(nil);
end;

procedure TPopupSurfaceScaleTest.TearDown;
begin
  EndMonitorScale;
  FreeAndNil(FSurface);
  FreeAndNil(FTwin);
  FreeAndNil(FForm);
end;

procedure TPopupSurfaceScaleTest.CheckLikeTwin(const AWhat: string);
const
  NAMES: array[0..2] of string = ('Lent', 'Child', 'Pinned');
var
  a, b: TControl;
  i: Integer;
begin
  for i := 0 to High(NAMES) do
  begin
    a := FForm.FindComponent(NAMES[i]) as TControl;
    b := FTwin.FindComponent(NAMES[i]) as TControl;
    AssertEquals(AWhat + ': ' + NAMES[i] + ', left', b.Left, a.Left);
    AssertEquals(AWhat + ': ' + NAMES[i] + ', top', b.Top, a.Top);
    AssertEquals(AWhat + ': ' + NAMES[i] + ', width', b.Width, a.Width);
    AssertEquals(AWhat + ': ' + NAMES[i] + ', height', b.Height, a.Height);
    AssertEquals(AWhat + ': ' + NAMES[i] + ', the scale of its font', b.Font.PixelsPerInch,
      a.Font.PixelsPerInch);
  end;
end;

{ Shown twice, and once more after the form went back to a monitor at the primary one's scale: the
  window is made once and used again. }
procedure TPopupSurfaceScaleTest.TestWhatItBorrowsKeepsItsSize;
var
  lent, child: TWinControl;
  turn, ppi, w, h: Integer;
begin
  if not BeginMonitorScale(144) then Exit;
  lent := FForm.FindComponent('Lent') as TWinControl;
  child := FForm.FindComponent('Child') as TWinControl;
  for turn := 0 to 2 do
  begin
    if turn = 2 then ppi := 96 else ppi := 144;
    ChangeMonitorScale(ppi);
    ScaleFormToMonitor(FForm);
    ScaleFormToMonitor(FTwin);
    w := lent.Width;
    h := lent.Height;
    AssertEquals('setup: the panel is at its form''s scale', MulDiv(200, ppi, 96), w);
    FSurface.AdoptContent(lent);
    FSurface.ShowAt(Rect(CFar, 100, CFar + w, 100 + h));
    AssertEquals(Format('showing %d: a control on it', [turn]), MulDiv(100, ppi, 96), child.Width);
    AssertEquals(Format('showing %d: as high', [turn]), MulDiv(50, ppi, 96), child.Height);
    AssertEquals(Format('showing %d: its font', [turn]), ppi, child.Font.PixelsPerInch);
    AssertEquals(Format('showing %d: the window is as wide as it was told to be', [turn]), w,
      FSurface.Width);
    AssertEquals(Format('showing %d: and paints at that scale', [turn]), ppi,
      FSurface.Font.PixelsPerInch);
    FSurface.ClosePopup;
    CheckLikeTwin(Format('showing %d: home', [turn]));
  end;
end;

{ The monitor's scale is changed, or a remote session comes back at another, with the window up:
  the form is scaled without the control it lent. }
procedure TPopupSurfaceScaleTest.TestAFormScaledMeanwhileGetsItsControlBackAtItsNewScale;
var
  lent: TWinControl;
begin
  if not BeginMonitorScale(96) then Exit;
  lent := FForm.FindComponent('Lent') as TWinControl;
  FSurface.AdoptContent(lent);
  FSurface.ShowAt(Rect(CFar, 100, CFar + 200, 200));
  ChangeMonitorScale(144);
  ScaleFormToMonitor(FForm);
  ScaleFormToMonitor(FTwin);
  FSurface.ClosePopup;
  CheckLikeTwin('home');
  { What is held at the form's right stays there at the next layout, too: Lazarus 5.0 scales the
    size of the form it goes by as well. }
  FForm.Width := FForm.Width + 60;
  FTwin.Width := FTwin.Width + 60;
  CheckLikeTwin('after the form was made wider');
end;

{ The window is not as large as the control was on its form, so what is held at the control's right
  has moved in it. }
procedure TPopupSurfaceScaleTest.TestScaledMeanwhileInAWindowOfAnotherSize;
begin
  if not BeginMonitorScale(96) then Exit;
  FSurface.AdoptContent(FForm.FindComponent('Lent') as TWinControl);
  FSurface.ShowAt(Rect(CFar, 100, CFar + 380, 420));
  ChangeMonitorScale(144);
  ScaleFormToMonitor(FForm);
  ScaleFormToMonitor(FTwin);
  FSurface.ClosePopup;
  CheckLikeTwin('home');
end;

{ Form.Scaled = False on a monitor at 150 %: the form stays as it was designed, and so does what
  it lends. }
procedure TPopupSurfaceScaleTest.TestAFormThatIsNotScaled;
var
  lent, child: TWinControl;
begin
  if not BeginMonitorScale(144) then Exit;
  FForm.Scaled := False;
  FTwin.Scaled := False;
  lent := FForm.FindComponent('Lent') as TWinControl;
  child := FForm.FindComponent('Child') as TWinControl;
  FSurface.AdoptContent(lent);
  FSurface.ShowAt(Rect(CFar, 100, CFar + 200, 200));
  AssertEquals('in the window', 100, child.Width);
  FSurface.ClosePopup;
  CheckLikeTwin('home');
  { One that was scaled before it was told not to be: the LCL puts the scale of its fonts back to
    the primary monitor's, not the sizes. }
  FForm.Scaled := True;
  FForm.Scaled := False;
  AssertEquals('setup: the sizes', 150, child.Width);
  AssertEquals('setup: the font', 96, child.Font.PixelsPerInch);
  FSurface.AdoptContent(lent);
  FSurface.ShowAt(Rect(CFar, 100, CFar + 300, 250));
  AssertEquals('that one in the window', 150, child.Width);
  AssertEquals('and its font', 96, child.Font.PixelsPerInch);
  FSurface.ClosePopup;
end;

{ Nothing is scaled there: the forms keep the sizes they were designed at, and only the fonts are
  at the primary monitor's scale. So does what they lend, whatever that scale is. }
procedure TPopupSurfaceScaleTest.TestAnApplicationThatIsNotScaled;
var
  lent, child, own: TWinControl;
  was, h: Integer;
begin
  if not BeginMonitorScale(144) then Exit;
  Application.Scaled := False;
  was := ScreenInfo.PixelsPerInchY;
  ScreenInfo.PixelsPerInchX := 144;
  ScreenInfo.PixelsPerInchY := 144;
  Screen.UpdateScreen;
  try
    TearDown;
    if not BeginMonitorScale(144) then Exit;
    Application.Scaled := False;
    SetUp;
    lent := FForm.FindComponent('Lent') as TWinControl;
    child := FForm.FindComponent('Child') as TWinControl;
    AssertEquals('setup: the font is at the primary monitor''s scale', 144,
      child.Font.PixelsPerInch);
    FForm.Font.Height := -20;
    FTwin.Font.Height := -20;
    h := child.Font.Height;
    FSurface.Font.Height := h;
    own := TWinControl.Create(FSurface);
    own.Parent := FSurface;
    own.SetBounds(10, 10, 100, 50);
    FSurface.AdoptContent(lent);
    FSurface.ShowAt(Rect(CFar, 100, CFar + 200, 200));
    AssertEquals('in the window', 100, child.Width);
    AssertEquals('beside a control of the window''s own', 100, own.Width);
    AssertEquals('its font', 144, child.Font.PixelsPerInch);
    AssertEquals('is no larger', h, child.Font.Height);
    FSurface.ClosePopup;
    CheckLikeTwin('home');
  finally
    ScreenInfo.PixelsPerInchX := was;
    ScreenInfo.PixelsPerInchY := was;
    Screen.UpdateScreen;
  end;
end;

{ A window that borrows nothing holds controls made for it, at the primary monitor's scale. The
  LCL scales those, as on any other form. }
procedure TPopupSurfaceScaleTest.TestControlsOfItsOwnAreScaledToTheMonitor;
var
  own: TWinControl;
begin
  if not BeginMonitorScale(144) then Exit;
  own := TWinControl.Create(FSurface);
  own.Parent := FSurface;
  own.SetBounds(10, 10, 100, 50);
  FSurface.ShowAt(Rect(CFar, 100, CFar + 200, 200));
  AssertEquals('scaled once', 150, own.Width);
  FSurface.ClosePopup;
  { Lent a control after that, it is at that scale already, its font too, which is what a control
    with ParentFont gets. }
  ScaleFormToMonitor(FForm);
  FSurface.AdoptContent(FForm.FindComponent('Lent') as TWinControl);
  FSurface.ShowAt(Rect(CFar, 100, CFar + 300, 250));
  AssertEquals('its own control stays as it is', 150, own.Width);
  AssertEquals('the lent one''s font', 144,
    (FForm.FindComponent('Lent') as TWinControl).Font.PixelsPerInch);
  FSurface.ClosePopup;
end;

initialization
  RegisterTest(TPopupSurfaceTest);
  RegisterTest(TPopupSurfaceAdoptTest);
  RegisterTest(TPopupSurfaceScaleTest);
end.
