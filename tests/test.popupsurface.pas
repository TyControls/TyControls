unit test.popupsurface;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Controls, Graphics, Forms, LCLType, LCLIntf, fpcunit, testregistry,
  {$IFDEF LCLWin32}
  Menus, LMessages,
  tyControls.ComboBox, tyControls.CalcEdit, tyControls.Menu, tyControls.Popover, tyControls.PlatformWS,
  test.popover,        // #766: forms off any screen, and who has the activation
  {$ENDIF}
  tyControls.Popup, tyControls.PopupSurface,
  test.monitorscale,   // #667
  test.adoptwatch,     // #380: the watched content and the form that counts its layout passes
  test.danglingrefs;   // #381: BeginPoison / EndPoison

type
  TPopupSurfaceTest = class(TTestCase)
  published
    procedure PlacesBelowWhenItFits;
    procedure FlipsAboveWhenOffBottom;
    procedure ClampsXIntoScreen;
    { Asked of no form, as of a control that is on none: #766. }
    procedure NobodyOpenedNoForm;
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

  {$IFDEF LCLWin32}
  { #766: what is opened from inside takes the activation: a list, a menu, a popover, a dialog.
    Real windows, as TPopoverOpened745Test has them: off any screen, and the test gives the
    activation where it goes. Whom the system gives it to when a window closes is never asked. }
  TPopupSurfaceOpened766Test = class(TPopoverWindow720Case)
  private
    FSurface: TTyPopupSurface;   // a TOwnSurface766 that has borrowed FPanel
    FCombo: TTyComboBox;
    FClosed: Integer;            // OnPopupClose calls
    FMenu: TTyPopupMenu;
    FPicks: Integer;
    FListProc: TWndMethod;
    FGiveTo: HWND;
    procedure SurfaceClosed(Sender: TObject);
    procedure Pick(Sender: TObject);
    procedure ListMessage(var AMessage: TLMessage);
    procedure ShowSurface;
    procedure OpenList;
    procedure OpenMenu;
    procedure PressRow(ARow: Integer);
    function Opened: TCustomForm;
    { Up, with its content; what was opened from it has the activation, or it has it again. }
    procedure CheckUp(const AMsg: string);
    procedure CheckUnder(const AMsg: string);
    procedure CheckBack(const AMsg: string);
    { Closed, once, its content at home, and no list left behind. }
    procedure CheckClosed(const AMsg: string);
    { It listens to nothing any more: whatever happens now does not close it another time. }
    procedure CheckDeaf(const AMsg: string);
    procedure ShowDialogNow(Sender: TObject);
    procedure UseTheDialog;
    procedure HideTheForm(Sender: TObject);
    procedure OnTheDialog;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheListOfAComboBox;
    procedure TestEscapeClosesTheListFirst;
    procedure TestEscapeClosesASuggestionListFirst;
    procedure TestLeavingClosesBoth;
    procedure TestLeavingTwoOfThem;
    procedure TestAClickIntoItClosesTheListOnly;
    procedure TestItHasTheActivationAgainWhoeverGotIt;
    procedure TestWhereTheActivationDoesNotComeBack;
    procedure TestAMenuAndItsSubmenu;
    procedure TestASubmenuWhoeverGetsTheActivation;
    procedure TestAPopover;
    procedure TestTwoWindowsOpenedFromIt;
    procedure TestADialog;
    procedure TestOnAModalForm;
    procedure TestAnotherApplication;
    procedure TestClosedByTheProgram;
    procedure TestItGoesWithItsForm;
    procedure TestHiddenOrFreedItListensToNothing;
  end;
  {$ENDIF}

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

procedure TPopupSurfaceTest.NobodyOpenedNoForm;
begin
  AssertNull('who opened it', TyOpenerOf(nil));
  AssertFalse('from no window', TyOpenedFrom(nil, nil));
  AssertFalse('nor is anything open over it', TyHasOpened(nil));
  AssertFalse('nor is it up', TyFormIsUp(nil));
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

{$IFDEF LCLWin32}
{ ---- TPopupSurfaceOpened766Test ---- }

type
  { Notes when it asks for the activation, and can be refused it, as a desktop may. }
  TOwnSurface766 = class(TTyPopupSurface)
  protected
    procedure TakeActivation; override;
  public
    Asked: Integer;
    Refused: Boolean;
  end;
  TMenuViewAccess766 = class(TTyMenuView);  // RowBounds

procedure TOwnSurface766.TakeActivation;
begin
  Inc(Asked);
  if not Refused then inherited TakeActivation;
end;

procedure TPopupSurfaceOpened766Test.SetUp;
begin
  inherited SetUp;
  FCombo := TTyComboBox.Create(FForm);
  FCombo.Parent := FPanel;
  FCombo.SetBounds(110, 5, 100, 24);
  FCombo.Items.CommaText := 'One,Two,Three';
  FCombo.OnChange := @Pick;
  FSurface := TOwnSurface766.CreateNew(FHolder);   // of a control on the form, as a tool bar's
  FSurface.OnPopupClose := @SurfaceClosed;
  FMenu := nil;
  FFailure := '';
end;

procedure TPopupSurfaceOpened766Test.TearDown;
begin
  FreeAndNil(FMenu);
  inherited TearDown;   // the form, and with it the rest
end;

procedure TPopupSurfaceOpened766Test.SurfaceClosed(Sender: TObject);
begin
  Inc(FClosed);
end;

procedure TPopupSurfaceOpened766Test.Pick(Sender: TObject);
begin
  Inc(FPicks);
end;

procedure TPopupSurfaceOpened766Test.ShowSurface;
begin
  MakeActive;
  FSurface.AdoptContent(FPanel);
  FSurface.ShowAt(Rect(CFar720 + 20, CFar720 + 60, CFar720 + 240, CFar720 + 140));
  Activate720(FSurface.Handle);
  Pump720(20);
  TOwnSurface766(FSurface).Asked := 0;
  TOwnSurface766(FSurface).Refused := False;
  FClosed := 0;
  FPicks := 0;
  CheckBack('setup');
end;

procedure TPopupSurfaceOpened766Test.OpenList;
begin
  OpenListOf(FCombo);
end;

procedure TPopupSurfaceOpened766Test.OpenMenu;

  function Add(AParent: TMenuItem; const ACaption: string): TMenuItem;
  begin
    Result := TMenuItem.Create(FMenu);
    Result.Caption := ACaption;
    Result.OnClick := @Pick;
    AParent.Add(Result);
  end;

begin
  if FMenu = nil then
  begin
    FMenu := TTyPopupMenu.Create(nil);
    Add(FMenu.Items, 'First');
    Add(Add(FMenu.Items, 'More'), 'Inner');
  end;
  FMenu.PopUp(CFar720 + 100, CFar720 + 100);
  Pump720(20);
end;

procedure TPopupSurfaceOpened766Test.PressRow(ARow: Integer);
var
  v: TTyMenuView;
  c: TPoint;
begin
  v := Opened.Controls[0] as TTyMenuView;
  c := TMenuViewAccess766(v).RowBounds(ARow, v.Font.PixelsPerInch).CenterPoint;
  SendMessage(v.Handle, LM_MOUSEMOVE, 0, MakeLParam(c.X, c.Y));
  SendMessage(v.Handle, LM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(c.X, c.Y));
  SendMessage(v.Handle, LM_LBUTTONUP, 0, MakeLParam(c.X, c.Y));
  Pump720(30);
end;

function TPopupSurfaceOpened766Test.Opened: TCustomForm;
begin
  Result := Screen.ActiveCustomForm;
end;

procedure TPopupSurfaceOpened766Test.CheckUp(const AMsg: string);
begin
  AssertTrue(AMsg + ': the window stays', FSurface.Visible and IsWindowVisible(FSurface.Handle));
  AssertSame(AMsg + ': with what it has borrowed', TWinControl(FSurface), FPanel.Parent);
  AssertEquals(AMsg + ': it has not closed', 0, FClosed);
end;

procedure TPopupSurfaceOpened766Test.CheckUnder(const AMsg: string);
begin
  CheckUp(AMsg);
  AssertTrue(AMsg + ': what was opened has the activation', (Opened <> nil)
    and (Opened <> FSurface) and (Opened <> FForm) and IsWindowVisible(Opened.Handle)
    and (GetActiveWindow = Opened.Handle));
end;

procedure TPopupSurfaceOpened766Test.CheckBack(const AMsg: string);
begin
  CheckUp(AMsg);
  AssertTrue(AMsg + ': it is the active window', GetActiveWindow = FSurface.Handle);
  AssertSame(AMsg + ': and the active form', FSurface, Opened);
end;

procedure TPopupSurfaceOpened766Test.CheckClosed(const AMsg: string);
begin
  AssertFalse(AMsg + ': the window is closed', FSurface.Visible or IsWindowVisible(FSurface.Handle));
  AssertTrue(AMsg + ': it says so', FClosed > 0);
  AssertSame(AMsg + ': what it had borrowed is home', FForm, FPanel.Parent);
  AssertFalse(AMsg + ': no list is left', FCombo.DroppedDown);
  AssertFalse(AMsg + ': nothing else either', TyHasOpened(FSurface));
  CheckDeaf(AMsg);
end;

procedure TPopupSurfaceOpened766Test.CheckDeaf(const AMsg: string);
var
  other: TForm;
begin
  { Closed with the focus in it, it hears that go, and says so once more. }
  ClickAt(FEdit);
  FClosed := 0;
  other := TForm720.CreateNew(nil);
  try
    other.SetBounds(CFar720 + 600, CFar720, 100, 100);
    TyShowPassive(other);
    TySetPopupNoActivate(other, False);
    ClickAt(other);
    ClickAt(FEdit);
    other.Hide;
  finally
    other.Free;
  end;
  AssertEquals(AMsg + ': it listens to nothing any more', 0, FClosed);
end;

{ The issue: the window went as the list opened, and the list stood there alone. }
procedure TPopupSurfaceOpened766Test.TestTheListOfAComboBox;
var
  turn: Integer;
begin
  ShowSurface;
  for turn := 1 to 2 do
  begin
    OpenList;
    CheckUnder('open');
    Pump720(100);
    CheckUnder('a while later');
    AssertTrue('and the list is still open', FCombo.DroppedDown);
    PickTheNext;
    AssertFalse('a pick closes the list', FCombo.DroppedDown);
    AssertEquals('it is picked', turn, FPicks);
    CheckBack('picked');
  end;
  ClickAt(FFirst);
  CheckBack('what else is in it can be used');
  AssertTrue('and has the focus', GetFocus = FFirst.Handle);
  ClickAt(FEdit);
  CheckClosed('a click elsewhere');
end;

procedure TPopupSurfaceOpened766Test.TestEscapeClosesTheListFirst;
begin
  ShowSurface;
  OpenList;
  PressEscape(Opened.Controls[0] as TWinControl);
  AssertFalse('the list closes', FCombo.DroppedDown);
  CheckBack('and that only');
  PressEscape(FCombo);
  CheckClosed('the next one');
  AssertEquals('the form''s Cancel button had no part in it', 0, FCancelled);
end;

{ That one leaves the focus in the combo box, so the key comes to this window. }
procedure TPopupSurfaceOpened766Test.TestEscapeClosesASuggestionListFirst;
var
  field: TWinControl;
  hint: THintWindow;
begin
  FCombo.Style := csDropDown;
  FCombo.AutoDropDown := True;
  ShowSurface;
  field := FCombo.Controls[0] as TWinControl;
  ClickAt(field);
  AssertTrue('setup: the field has the focus', GetFocus = field.Handle);
  SendMessage(field.Handle, LM_KEYDOWN, VK_DOWN, 1);
  Pump720(20);
  AssertTrue('setup: the list is open', FCombo.DroppedDown);
  CheckBack('without the activation');
  PressEscape(field);
  AssertFalse('the list closes', FCombo.DroppedDown);
  CheckBack('and that only');
  AssertEquals('it had the activation all along', 0, TOwnSurface766(FSurface).Asked);
  { The value a track bar shows beside its thumb, say. It has no use for the key. }
  hint := THintWindow.Create(FCombo);
  try
    hint.SetBounds(CFar720 + 600, CFar720, 50, 20);
    TyShowPassive(hint);
    AssertTrue('setup: a hint is up', hint.Visible);
    PressEscape(field);
    CheckClosed('the next one, past a hint');
  finally
    hint.Free;
  end;
end;

procedure TPopupSurfaceOpened766Test.TestLeavingClosesBoth;
var
  other: TForm;
begin
  ShowSurface;
  OpenList;
  ClickAt(FEdit);
  AssertTrue('what was clicked has the focus', GetFocus = FEdit.Handle);
  CheckClosed('a click on the form');

  ShowSurface;
  OpenList;
  Activate720(FForm.Handle);
  Pump720(20);
  CheckClosed('no click, but the form is the active one');

  other := TForm720.CreateNew(nil);
  try
    other.SetBounds(CFar720 + 600, CFar720 + 200, 100, 100);
    TyShowPassive(other);
    TySetPopupNoActivate(other, False);
    ShowSurface;
    OpenList;
    Activate720(other.Handle);
    Pump720(20);
    CheckClosed('another form');
  finally
    other.Free;
  end;
end;

{ One opened from the other, and something from that. As the user leaves, the second one closes
  before the first has heard where he went: that is not the second one handing back. The calculator
  sets the focus to its edit as it closes, which is not possible any more by then. }
procedure TPopupSurfaceOpened766Test.TestLeavingTwoOfThem;
const
  CNames: array[0..2] of string = ('a list', 'a calculator', 'a menu');
var
  second: TOwnSurface766;
  box: TWinControl;
  list: TTyComboBox;
  calc: TTyCalcEdit;
  other: TForm;
  kind: Integer;
  toAnother: Boolean;
  msg: string;
begin
  box := TWinControl.Create(FForm);
  box.Visible := False;
  box.Parent := FForm;
  box.SetBounds(300, 200, 150, 60);
  list := TTyComboBox.Create(FForm);
  list.Parent := box;
  list.SetBounds(5, 5, 100, 24);
  list.Items.CommaText := 'One,Two,Three';
  calc := TTyCalcEdit.Create(FForm);
  calc.Parent := box;
  calc.SetBounds(5, 32, 100, 24);
  second := TOwnSurface766.CreateNew(FFirst);   // of a control in the first one
  other := TForm720.CreateNew(nil);
  Application.OnException := @NoteException;
  try
    other.SetBounds(CFar720 + 600, CFar720 + 200, 100, 100);
    TyShowPassive(other);
    TySetPopupNoActivate(other, False);
    for toAnother := False to True do
      for kind := 0 to 2 do
      begin
        msg := Format('%s, another form %s', [CNames[kind], BoolToStr(toAnother, True)]);
        ShowSurface;
        second.AdoptContent(box);
        second.ShowAt(Rect(CFar720 + 20, CFar720 + 160, CFar720 + 200, CFar720 + 240));
        Activate720(second.Handle);
        Pump720(20);
        case kind of
          0: OpenListOf(list);
          1: ClickAt(calc, calc.Width - 10);
          2: OpenMenu;
        end;
        CheckUnder(msg);
        AssertTrue(msg + ', setup: opened from the second one', TyHasOpened(second));
        second.Asked := 0;
        if toAnother then Activate720(other.Handle) else ClickAt(FEdit);
        Pump720(30);
        AssertEquals(msg + ': nothing is raised', '', FFailure);
        AssertEquals(msg + ': the first one does not ask for the activation', 0,
          TOwnSurface766(FSurface).Asked);
        AssertEquals(msg + ': nor the second', 0, second.Asked);
        AssertFalse(msg + ': both close', FSurface.Visible or second.Visible);
        AssertSame(msg + ': what the first had borrowed is home', FForm, FPanel.Parent);
        AssertSame(msg + ': and the second', FForm, box.Parent);
        AssertFalse(msg + ': nothing is left', TyHasOpened(second));
        if toAnother then
          AssertTrue(msg + ': the user is where he went', GetActiveWindow = other.Handle)
        else
          AssertTrue(msg + ': the user is where he clicked', GetFocus = FEdit.Handle);
      end;
  finally
    Application.OnException := nil;
    other.Free;
    second.Free;
  end;
end;

procedure TPopupSurfaceOpened766Test.TestAClickIntoItClosesTheListOnly;
begin
  ShowSurface;
  OpenList;
  ClickAt(FFirst);
  AssertFalse('the list closes', FCombo.DroppedDown);
  AssertTrue('the clicked control has the focus', GetFocus = FFirst.Handle);
  CheckBack('the window stays');
  Activate720(FForm.Handle);
  Pump720(20);
  CheckClosed('and closes as ever');
end;

procedure TPopupSurfaceOpened766Test.ListMessage(var AMessage: TLMessage);
begin
  FListProc(AMessage);
  if (AMessage.Msg = CM_VISIBLECHANGED) and (AMessage.WParam = 0) and (FGiveTo <> 0) then
    Activate720(FGiveTo);
end;

{ As what was opened is hidden the system activates another window: this one, or the form, or none.
  In the end this one has the activation, and asks for it only where it was not given it. }
procedure TPopupSurfaceOpened766Test.TestItHasTheActivationAgainWhoeverGotIt;
type
  TGiven = (gvNobody, gvTheWindow, gvTheForm);
const
  CNames: array[TGiven] of string = ('nobody', 'the window', 'the form');
var
  S: TOwnSurface766;
  f: TCustomForm;
  given: TGiven;
begin
  S := TOwnSurface766(FSurface);
  for given := Low(TGiven) to High(TGiven) do
  begin
    ShowSurface;
    OpenList;
    f := Opened;
    FListProc := f.WindowProc;
    f.WindowProc := @ListMessage;
    try
      case given of
        gvNobody: FGiveTo := 0;
        gvTheWindow: FGiveTo := S.Handle;
        gvTheForm: FGiveTo := FForm.Handle;
      end;
      LeaveItToAStranger;
      PressEscape(f.Controls[0] as TWinControl);
    finally
      f.WindowProc := FListProc;
    end;
    AssertFalse(CNames[given] + ', setup: the list is closed', FCombo.DroppedDown);
    AssertEquals(CNames[given] + ': it has asked for the activation',
      Ord(given <> gvTheWindow), S.Asked);
    CheckBack(CNames[given]);
    ClickAt(FEdit);
    CheckClosed(CNames[given] + ', then a click elsewhere');
  end;
end;

{ A desktop may give it to the form and leave it there. Nobody went to the form, so the window
  stays; and as the form is the active one already, nothing but the watching tells of the click. }
procedure TPopupSurfaceOpened766Test.TestWhereTheActivationDoesNotComeBack;
var
  S: TOwnSurface766;

  procedure ListGoesAndTheFormIsActive;
  var
    other: TForm;
  begin
    ShowSurface;
    OpenList;
    S.Refused := True;
    LeaveItToAStranger;
    FCombo.CloseUp;
    AssertFalse('setup: the list is closed', FCombo.DroppedDown);
    AssertEquals('it has asked for the activation', 1, S.Asked);
    Activate720(FForm.Handle);
    Pump720(20);
    AssertSame('setup: the form is the active one', FForm, Opened);
    other := TForm720.CreateNew(nil);
    try
      other.SetBounds(CFar720 + 600, CFar720, 100, 100);
      TyShowPassive(other);
      other.Hide;
    finally
      other.Free;
    end;
    AssertEquals('it does not for a form that is not its own', 1, S.Asked);
    other := TForm720.CreateNew(nil);
    try
      other.SetBounds(CFar720 + 600, CFar720, 100, 100);
      other.PopupMode := pmExplicit;
      other.PopupParent := FSurface;
      TyShowPassive(other);
      AssertEquals('nor for one of its own that comes up', 1, S.Asked);
    finally
      other.Free;
    end;
    Pump720(50);
    CheckUp('nobody clicked');
  end;

begin
  S := TOwnSurface766(FSurface);
  ListGoesAndTheFormIsActive;
  SendMessage(FEdit.Handle, LM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(4, 4));
  SendMessage(FEdit.Handle, LM_LBUTTONUP, 0, MakeLParam(4, 4));
  Pump720(20);
  CheckClosed('a press on the form');

  ListGoesAndTheFormIsActive;
  SendMessage(FEdit.Handle, LM_KEYDOWN, VK_A, 1);
  SendMessage(FEdit.Handle, LM_KEYUP, VK_A, PtrInt($C0000001));
  CheckClosed('a key in the form');

  ShowSurface;
  OpenList;
  SendMessage(FEdit.Handle, LM_KEYDOWN, VK_A, 1);
  SendMessage(FEdit.Handle, LM_KEYUP, VK_A, PtrInt($C0000001));
  CheckUnder('a key by way of the form, with the list open');
  SendMessage(FEdit.Handle, LM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(4, 4));
  SendMessage(FEdit.Handle, LM_LBUTTONUP, 0, MakeLParam(4, 4));
  AssertFalse('a press, and the form does not get the activation', S.Visible);
  AssertEquals('nor does the window ask for it', 0, S.Asked);
  Activate720(FForm.Handle);
  Pump720(20);
  CheckClosed('until later');

  ListGoesAndTheFormIsActive;
  SendMessage(FFirst.Handle, LM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(4, 4));
  SendMessage(FFirst.Handle, LM_LBUTTONUP, 0, MakeLParam(4, 4));
  CheckUp('a press in the window itself');
  ClickAt(FFirst);
  CheckBack('and a click');
  ClickAt(FEdit);
  CheckClosed('it closes as ever');

  ShowSurface;
  OpenList;
  S.Refused := True;
  LeaveItToAStranger;
  BeginPoison;
  try
    FreeAndNil(FCombo);   // with its list
    Activate720(FForm.Handle);
    Pump720(20);
    CheckUp('what had the activation is freed, and the form gets it');
    SendMessage(FEdit.Handle, LM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(4, 4));
    SendMessage(FEdit.Handle, LM_LBUTTONUP, 0, MakeLParam(4, 4));
  finally
    EndPoison;
  end;
  AssertFalse('a press on the form', S.Visible);
end;

procedure TPopupSurfaceOpened766Test.TestASubmenuWhoeverGetsTheActivation;
var
  formGetsIt: Boolean;
  f: TCustomForm;
begin
  { The submenu goes first, then the click runs, then the menu goes; the form may have the
    activation from the first of these on, or nobody. }
  for formGetsIt := False to True do
  begin
    ShowSurface;
    OpenMenu;
    PressRow(1);
    f := Opened;
    FListProc := f.WindowProc;   // not given back: the submenu is freed
    f.WindowProc := @ListMessage;
    if formGetsIt then FGiveTo := FForm.Handle else FGiveTo := 0;
    FPicks := 0;
    LeaveItToAStranger;
    PickTheNext;
    AssertEquals('setup: picked from the submenu', 1, FPicks);
    CheckBack('whoever got the activation');
    ClickAt(FEdit);
    CheckClosed('and a click elsewhere');
  end;
end;

procedure TPopupSurfaceOpened766Test.TestAMenuAndItsSubmenu;
begin
  ShowSurface;
  OpenMenu;
  CheckUnder('the menu');
  PressRow(1);
  CheckUnder('the submenu');
  FPicks := 0;
  PressRow(0);
  AssertEquals('an item of that', 1, FPicks);
  AssertNull('the menu is closed', ActivePopupMenu);
  CheckBack('an item');

  OpenMenu;
  PressEscape(Opened.Controls[0] as TWinControl);
  AssertNull('Escape closes the menu', ActivePopupMenu);
  CheckBack('and that only');

  OpenMenu;
  PressRow(1);
  CheckUnder('the submenu again');
  ClickAt(FEdit);
  AssertNull('a click elsewhere closes the menu', ActivePopupMenu);
  CheckClosed('and the window');
end;

procedure TPopupSurfaceOpened766Test.TestAPopover;
var
  box: TWinControl;
  pop: TTyPopover;
begin
  pop := NewInner(box);   // its Target is in the window
  try
    pop.ActivateOnPopup := True;
    ShowSurface;
    pop.Show;
    Pump720(20);
    CheckUnder('the popover');
    PressEscape(box);
    AssertFalse('Escape closes it', pop.Showing);
    CheckBack('and that only');
    pop.Show;
    Pump720(20);
    ClickAt(FEdit);
    AssertFalse('a click elsewhere closes the popover', pop.Showing);
    CheckClosed('and the window');

    { One that came up without the focus. }
    pop.ActivateOnPopup := False;
    ShowSurface;
    pop.Show;
    Pump720(20);
    CheckBack('it leaves the activation here');
    PressEscape(FFirst);
    AssertFalse('Escape closes the popover first', pop.Showing);
    CheckBack('and that only, again');
    PressEscape(FFirst);
    CheckClosed('then the window');
  finally
    pop.Free;
    box.Free;
  end;
end;

{ One of them closes, and the user is in the other. }
procedure TPopupSurfaceOpened766Test.TestTwoWindowsOpenedFromIt;
var
  other: TForm;
begin
  other := TForm720.CreateNew(nil);
  try
    ShowSurface;
    other.SetBounds(CFar720 + 600, CFar720, 100, 100);
    other.PopupMode := pmExplicit;
    other.PopupParent := FSurface;
    TyShowPassive(other);
    OpenList;
    CheckUnder('both open');
    other.Hide;
    Pump720(20);
    CheckUnder('the other one closed');
    AssertTrue('the list is still open', FCombo.DroppedDown);
    AssertEquals('undisturbed', 0, TOwnSurface766(FSurface).Asked);
  finally
    other.Free;
  end;
end;

{ In the loop of the dialog, with the user in it. }
procedure TPopupSurfaceOpened766Test.UseTheDialog;
begin
  CheckUp('under the dialog');
  ClickAt(FDialogEdit);
  Pump720(50);
  CheckUp('and while that is used');
  if FCombo.DroppedDown then FCombo.CloseUp;   // the list it was shown from
  AssertEquals('it leaves the dialog the activation', 0, TOwnSurface766(FSurface).Asked);
  PressEscape(FDialogEdit);
  CheckUp('Escape is the dialog''s');
end;

procedure TPopupSurfaceOpened766Test.ShowDialogNow(Sender: TObject);
begin
  FCombo.OnChange := nil;
  try
    RunInModal(@UseTheDialog, False);
  except
    on E: Exception do FFailure := E.Message;   // this may be running inside a message
  end;
end;

{ From a button in the window, and from a pick while the list is still open. }
procedure TPopupSurfaceOpened766Test.TestADialog;
begin
  ShowSurface;
  ShowDialogNow(nil);
  if FFailure <> '' then Fail(FFailure);
  CheckUp('the dialog is over');
  ClickAt(FFirst);
  CheckBack('it is as before');
  FCombo.OnChange := @ShowDialogNow;
  OpenList;
  PickTheNext;
  if FFailure <> '' then Fail(FFailure);
  CheckUp('one shown by a pick is over');
  AssertFalse('the list has closed', FCombo.DroppedDown);
  ClickAt(FEdit);
  CheckClosed('a click elsewhere');
end;

{ The window is over a dialog, where the LCL does not raise it. }
procedure TPopupSurfaceOpened766Test.OnTheDialog;
begin
  FSurface.AdoptContent(FPanel);
  FSurface.ShowAt(Rect(CFar720 + 20, CFar720 + 60, CFar720 + 240, CFar720 + 140));
  Activate720(FSurface.Handle);
  Pump720(20);
  FClosed := 0;
  CheckBack('on a dialog');
  OpenMenu;
  CheckUnder('the menu');
  PressEscape(Opened.Controls[0] as TWinControl);
  CheckBack('Escape closes the menu');
  OpenList;
  CheckUnder('the list');
  ClickAt(FDialogEdit);
  AssertFalse('a click on the dialog closes the list', FCombo.DroppedDown);
  AssertFalse('and the window', FSurface.Visible);
  AssertTrue('once', FClosed > 0);
end;

procedure TPopupSurfaceOpened766Test.TestOnAModalForm;
begin
  MakeActive;
  RunInModal(@OnTheDialog, True);
end;

{ The LCL does not tell the active form that the user goes to another application, so the window is
  still there when the user comes back. With a list open it is no different. }
procedure TPopupSurfaceOpened766Test.TestAnotherApplication;
begin
  ShowSurface;
  LoseTheUser;
  Pump720(20);
  CheckUp('without a list');
  OpenList;
  LoseTheUser;
  Pump720(20);
  CheckUp('with a list');
  AssertTrue('which is open', FCombo.DroppedDown);
  LeaveItToAStranger;
  LoseTheUser;
  FCombo.CloseUp;
  AssertEquals('that closes meanwhile: the window does not come to the front', 0,
    TOwnSurface766(FSurface).Asked);
  CheckUp('nor does it go');
  ClickAt(FEdit);
  CheckClosed('back, and elsewhere');

  ShowSurface;
  OpenList;
  LeaveItToAStranger;
  LoseTheUser;
  FSurface.ClosePopup;
  AssertEquals('closed by the program meanwhile: nor then', 0, TOwnSurface766(FSurface).Asked);
  AssertFalse('the list goes along', FCombo.DroppedDown);
end;

{ Not by the user: what is open over it goes along. }
procedure TPopupSurfaceOpened766Test.TestClosedByTheProgram;
begin
  ShowSurface;
  OpenList;
  FSurface.ClosePopup;
  Pump720(20);
  CheckClosed('with a list');
  ShowSurface;
  OpenMenu;
  PressRow(1);
  FSurface.ClosePopup;
  Pump720(20);
  AssertNull('the menu goes along', ActivePopupMenu);
  CheckClosed('with a submenu');
end;

procedure TPopupSurfaceOpened766Test.HideTheForm(Sender: TObject);
begin
  FForm.Hide;
end;

{ A window for a form that is not there: nothing would close it but Escape. }
procedure TPopupSurfaceOpened766Test.TestItGoesWithItsForm;
begin
  ShowSurface;
  FForm.Hide;
  AssertFalse('the form is hidden', FSurface.Visible);
  AssertTrue('it is closed', FClosed > 0);
  TyShowPassive(FForm);
  TySetPopupNoActivate(FForm, False);
  CheckClosed('hidden');

  FCombo.OnChange := @HideTheForm;
  ShowSurface;
  OpenList;
  PickTheNext;
  AssertFalse('hidden by a pick', FSurface.Visible or FCombo.DroppedDown);
  TyShowPassive(FForm);
  TySetPopupNoActivate(FForm, False);
  CheckClosed('by a pick');
end;

{ However it goes: no handler stays behind, and none is called of one that is gone. }
procedure TPopupSurfaceOpened766Test.TestHiddenOrFreedItListensToNothing;
begin
  ShowSurface;
  OpenList;
  FSurface.Hide;
  AssertFalse('the list goes along', FCombo.DroppedDown);
  AssertEquals('a hidden window asks for nothing', 0, TOwnSurface766(FSurface).Asked);
  SendMessage(FEdit.Handle, LM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(4, 4));
  SendMessage(FEdit.Handle, LM_LBUTTONUP, 0, MakeLParam(4, 4));
  AssertEquals('hidden, and the user presses elsewhere', 0, FClosed);
  CheckDeaf('hidden');
  FSurface.ReleaseContent;

  ShowSurface;
  OpenMenu;   // which goes only once the user goes elsewhere
  FSurface.Hide;
  FSurface.Perform(CM_DEACTIVATE, 0, 0);   // as the LCL tells one that was hidden with the focus
  AssertEquals('it does not begin to watch then', 1, FClosed);
  CheckDeaf('hidden under a menu');
  FSurface.ReleaseContent;

  { Nobody gets the activation as it goes, so nothing tells the list. }
  ShowSurface;
  OpenList;
  LeaveItToAStranger;
  BeginPoison;
  try
    FreeAndNil(FSurface);
    AssertFalse('the list goes along with one that is freed', FCombo.DroppedDown);
    ClickAt(FEdit);
    FForm.Hide;
  finally
    EndPoison;
  end;

  FSurface := TOwnSurface766.CreateNew(FHolder);
  TyShowPassive(FForm);
  TySetPopupNoActivate(FForm, False);
  FPanel.Parent := FForm;
  FSurface.OnPopupClose := @SurfaceClosed;
  ShowSurface;
  OpenList;
  BeginPoison;
  try
    FreeAndNil(FForm);   // with everything on it
  finally
    EndPoison;
  end;
  AssertEquals('it does not lay out a form that is being freed', 0, FClosed);
end;
{$ENDIF}

initialization
  RegisterTest(TPopupSurfaceTest);
  RegisterTest(TPopupSurfaceAdoptTest);
  RegisterTest(TPopupSurfaceScaleTest);
  {$IFDEF LCLWin32}
  RegisterTest(TPopupSurfaceOpened766Test);
  {$ENDIF}
end.
