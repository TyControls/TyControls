unit test.autosize.inbars;
{ #759: controls that size themselves in the containers that lay their children out: the tool bars,
  the tool group, the control bar and the cool bar. The container gave such a control the height
  of its row, LCL took it back in the same layout, the container gave it again, and the form
  ended in "ChangeBounds loop detected" instead of showing. A tool bar on a control bar or a cool
  bar did the same: it sets its own height, by its rows.

  LCL sizes a control only on a form that shows, so these forms do, off the screen. }
{$mode objfpc}{$H+}
interface

uses
  Classes, SysUtils, Types, Controls, Graphics, Forms, ExtCtrls, StdCtrls, LCLType, fpcunit, testregistry,
  tyControls.Types, tyControls.Painter, tyControls.Base, tyControls.Panel, tyControls.Button, tyControls.TyLabel,
  tyControls.Edit, tyControls.ToolBar, tyControls.ToolBarEx, tyControls.ToolGroupPanel,
  tyControls.ControlBar, tyControls.CoolBar;

type
  { A control with AutoSize that asks for the size it is told to ask for: 60 x 17 at first. }
  TAskingControl = class(TGraphicControl)
  private
    FWant: TSize;
  protected
    procedure CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
      WithThemeSpace: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Ask(AWidth, AHeight: Integer);
  end;

  TAutoSizeChildTest = class(TTestCase)
  private
    FForm: TForm;
    FHost: TWinControl;
    FChild: TAskingControl;
    FLeaving: TControl;
    FWidthAsItLeft: Integer;
    procedure LetItGo(Sender: TObject);
    procedure Host(AClass: TWinControlClass; AAlign: TAlign = alTop);
    function Beside: TTyButton;
    procedure Check(const AWhat: string; AWidth, AHeight: Integer);
    procedure CheckMiddle(const AWhat: string; AOther: TControl);
    procedure Rescale(AFrom, ATo: Integer);
    { a tool bar as it is dropped, with two buttons, on a bar }
    procedure CheckAToolBarOn(AClass: TWinControlClass; ABarClass: TWinControlClass);
    procedure CheckIsScaledOn(AClass: TWinControlClass);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheAxesAControlSizesItselfOn;
    procedure TestTheBoundsInASlot;
    procedure TestToolBarEx;
    procedure TestToolBar;
    procedure TestToolGroupPanel;
    procedure TestControlBar;
    procedure TestCoolBar;
    procedure TestVerticalCoolBar;
    procedure TestTheGripOfALowerBandIsAsHighAsTheRow;
    procedure TestTheRowsOfACoolBarAreCountedByTheirHeight;
    procedure TestTheGrippersOfAControlBarAreAsHighAsTheRow;
    procedure TestAToolBarOnAControlBar;
    procedure TestAToolBarOnACoolBar;
    procedure TestAToolBarOnAToolBar;
    procedure TestAToolBarExOnAControlBar;
    procedure TestAToolBarExOnACoolBar;
    procedure TestAnEmptyToolBarOnAControlBar;
    procedure TestAnEmptyToolBarExKeepsBandHeight;
    procedure TestAToolBarOnAVerticalCoolBar;
    procedure TestAControlBarOnAControlBar;
    procedure TestAnAlignedPanelStillGetsBandHeight;
    procedure TestAToolBarOnAControlBarIsScaledWithItsTools;
    procedure TestAToolBarOnACoolBarIsScaledWithItsTools;
    procedure TestAToolBarOnAToolBarIsScaledWithItsTools;
    procedure TestAToolThatIsNotYetAsHighAsItMustBe;
    procedure TestAToolInTheOverflowGoesByTheSizeItAsksForNow;
    procedure TestAToolInTheOverflowKeepsWhatIsNotItsToAsk;
    procedure TestToolGroupPanelWithAnAutoSizeOfItsOwn;
    procedure TestToolGroupPanelScalesAnAnchoredToolOnce;
    procedure TestHeightsAreScaledWhereTheBarGoesByThem;
    procedure TestAChildThatLeavesWhileItsBarIsScaled;
    procedure TestOneWiderThanItsColumn;
    procedure TestRealControlsOnAToolBar;
    procedure TestRealControlsOnAToolBarEx;
    procedure TestRealControlsInAToolGroup;
    procedure TestRealControlsOnAControlBar;
    procedure TestRealControlsOnACoolBar;
  private
    procedure CheckRealControlsIn(AHost: TWinControlClass);
  end;

  { #772: the bars with an AutoSize of their own. }
  TAutoSizeBarTest = class(TTestCase)
  private
    FForm: TForm;
    FBar, FTwin: TWinControl;
    FChild: TAskingControl;
    FButton: TTyButton;
    procedure Bars(AClass: TWinControlClass; AAlign: TAlign; ATwin: Boolean = True);
    procedure Check(const AWhat: string; AWidth, AHeight: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAlignedToTheTop;
    procedure TestAToolBarAsWideAsItsTools;
    procedure TestAToolBarAtTheSide;
    procedure TestAToolBarWithAnOverflow;
    procedure TestABandHost;
    procedure TestAVerticalCoolBar;
    procedure TestAVerticalCoolBarRightToLeft;
    procedure TestAVerticalCoolBarHoldsAWideButton;
    procedure TestABarInABar;
    procedure TestSavedAndRead;
    procedure TestTurnedOnAndOff;
    procedure TestAnEmptyBarKeepsItsSize;
  end;

implementation

type
  TCoolAccess = class(TTyCoolBar);

  { what the bar draws its grippers with }
  TGripProbe = class(TTyControlBar)
  public
    Bands, RowHeight: Integer;
  protected
    procedure PaintGrippers(APainter: TTyPainter; const AStyle: TTyStyleSet;
      ABandCount, ABandHeight, AGripperW, ASpacing: Integer); override;
  end;

  TCaptionAccess = class(TControl);

constructor TAskingControl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FWant.cx := 60;
  FWant.cy := 17;
  AutoSize := True;
end;

procedure TAskingControl.CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
  WithThemeSpace: Boolean);
begin
  PreferredWidth := FWant.cx;
  PreferredHeight := FWant.cy;
end;

procedure TAskingControl.Ask(AWidth, AHeight: Integer);
begin
  FWant.cx := AWidth;
  FWant.cy := AHeight;
  InvalidatePreferredSize;
  AdjustSize;
  Application.ProcessMessages;
end;

procedure TAutoSizeChildTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Position := poDesigned;
  FForm.SetBounds(20000, 100, 600, 400);
  FForm.Font.PixelsPerInch := 96;
  FHost := nil;
  FChild := nil;
end;

procedure TAutoSizeChildTest.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TAutoSizeChildTest.Host(AClass: TWinControlClass; AAlign: TAlign);
begin
  FHost := AClass.Create(FForm);
  FHost.Parent := FForm;
  FHost.SetBounds(0, 0, 300, 60);
  FHost.Align := AAlign;
  FChild := TAskingControl.Create(FForm);
  FChild.Parent := FHost;
end;

function TAutoSizeChildTest.Beside: TTyButton;
begin
  Result := TTyButton.Create(FForm);
  Result.Width := 80;
  Result.Parent := FHost;
end;

procedure TAutoSizeChildTest.Check(const AWhat: string; AWidth, AHeight: Integer);
begin
  AssertEquals(AWhat + ': its size', Format('%d x %d', [AWidth, AHeight]),
    Format('%d x %d', [FChild.Width, FChild.Height]));
end;

procedure TAutoSizeChildTest.CheckMiddle(const AWhat: string; AOther: TControl);
begin
  AssertTrue(AWhat + ': the row is as high as it', AOther.Height >= FChild.Height);
  AssertTrue(Format('%s: in the middle of the row, %d..%d beside %d..%d', [AWhat, FChild.Top,
    FChild.Top + FChild.Height, AOther.Top, AOther.Top + AOther.Height]),
    Abs(2 * FChild.Top + FChild.Height - 2 * AOther.Top - AOther.Height) <= 1);
end;

procedure TAutoSizeChildTest.Rescale(AFrom, ATo: Integer);
begin
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, FForm.Width, MulDiv(FForm.Width, ATo, AFrom));
  Application.ProcessMessages;
end;

procedure TAutoSizeChildTest.TestTheAxesAControlSizesItselfOn;
var
  p: TPanel;

  function Axes(AControl: TControl): string;
  var
    w, h: Boolean;
  begin
    TyKeepsSize(AControl, w, h);
    Result := '';
    if w then Result := 'width ';
    if h then Result := Result + 'height';
    Result := Trim(Result);
  end;

begin
  Host(TPanel);
  AssertEquals('it asks for both', 'width height', Axes(FChild));
  FChild.Ask(60, 0);
  AssertEquals('it asks for no height, as a push button', 'width', Axes(FChild));
  FChild.Ask(60, 17);
  FChild.Anchors := [akLeft, akTop, akRight];
  AssertEquals('anchored left and right', 'height', Axes(FChild));
  FChild.Anchors := [akLeft, akTop, akBottom];
  AssertEquals('anchored top and bottom', 'width', Axes(FChild));
  FChild.Anchors := [akLeft, akTop];
  FChild.Align := alTop;
  AssertEquals('aligned to the top', 'height', Axes(FChild));
  FChild.Align := alNone;
  FChild.AutoSize := False;
  AssertEquals('without AutoSize', '', Axes(FChild));
  { LCL's panel goes down to nothing without children (csAutoSize0x0). }
  p := TPanel.Create(FForm);
  p.Parent := FHost;
  p.AutoSize := True;
  AssertEquals('a control that may be 0 x 0', 'width height', Axes(p));
end;

procedure TAutoSizeChildTest.TestTheBoundsInASlot;

  function Got(ARightToLeft: Boolean): string;
  begin
    with TyBoundsInSlot(FChild, Rect(10, 20, 110, 61), ARightToLeft) do
      Result := Format('%d,%d %dx%d', [Left, Top, Right - Left, Bottom - Top]);
  end;

begin
  Host(TPanel);
  FChild.SetBounds(0, 0, 60, 17);
  AssertEquals('its size, at the start, in the middle', '10,32 60x17', Got(False));
  AssertEquals('right to left', '50,32 60x17', Got(True));
  FChild.Anchors := [akLeft, akTop, akRight];
  AssertEquals('the width of the slot', '10,32 100x17', Got(False));
  FChild.Anchors := [akLeft, akTop, akBottom];
  AssertEquals('the height of the slot', '10,20 60x41', Got(False));
  FChild.Anchors := [akLeft, akTop];
  FChild.SetBounds(0, 0, 200, 90);
  AssertEquals('larger than the slot: from its top', '10,20 200x90', Got(False));
  AssertEquals('and from its right', '-90,20 200x90', Got(True));
  FChild.AutoSize := False;
  AssertEquals('without AutoSize the slot', '10,20 100x41', Got(False));
end;

procedure TAutoSizeChildTest.TestToolBarEx;
var
  b: TTyButton;
begin
  Host(TTyToolBarEx);
  TTyToolBarEx(FHost).ButtonHeight := 30;
  b := Beside;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  CheckMiddle('shown', b);
  AssertEquals('the button has the row''s height', 30, b.Height);
  AssertTrue('the button after it', b.Left >= FChild.Left + 60);
  FChild.Ask(90, 50);
  Check('grown', 90, 50);
  CheckMiddle('grown', b);
  AssertEquals('the row grows with it', 50, b.Height);
  AssertTrue('and so does the bar', FHost.Height >= 50);
  FChild.Ask(20, 8);
  Check('smaller again', 20, 8);
  AssertEquals('and the row', 30, b.Height);
  FForm.Width := 400;
  FChild.Visible := False;
  Application.ProcessMessages;
  FChild.Visible := True;
  Application.ProcessMessages;
  Check('hidden and shown', 20, 8);
end;

procedure TAutoSizeChildTest.TestToolBar;
var
  b: TTyButton;
begin
  Host(TTyToolBar);
  TTyToolBar(FHost).ButtonHeight := 30;
  b := Beside;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  CheckMiddle('shown', b);
  { Higher than ButtonHeight the bar cut it to that, and AutoSize undid it. }
  FChild.Ask(90, 50);
  Check('grown', 90, 50);
  AssertEquals('the row grows with it', 50, b.Height);
  CheckMiddle('grown', b);
end;

procedure TAutoSizeChildTest.TestToolGroupPanel;
var
  b: TTyButton;
begin
  Host(TTyToolGroupPanel, alNone);
  FHost.Height := 120;
  b := Beside;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  CheckMiddle('shown', b);
  FChild.Ask(90, 50);
  Check('grown', 90, 50);
  AssertEquals('the row grows with it', 50, b.Height);
end;

procedure TAutoSizeChildTest.TestControlBar;
var
  b: TTyButton;
begin
  Host(TTyControlBar);
  TTyControlBar(FHost).RowSize := 40;
  b := Beside;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  AssertEquals('the button fills the row', 40, b.Height);
  CheckMiddle('shown', b);
  FChild.Ask(90, 70);
  Check('grown', 90, 70);
  AssertEquals('the row grows with it', 70, b.Height);
  { Wider than the bar: a band was cut to the row, and AutoSize undid it. }
  FChild.Ask(900, 17);
  Check('wider than the bar', 900, 17);
end;

procedure TAutoSizeChildTest.TestCoolBar;
var
  b: TTyButton;
begin
  Host(TTyCoolBar);
  TTyCoolBar(FHost).RowSize := 40;
  b := Beside;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  AssertEquals('the button fills the row', 40, b.Height);
  CheckMiddle('shown', b);
  FChild.Ask(90, 70);
  Check('grown', 90, 70);
  AssertEquals('the row grows with it', 70, b.Height);
  FChild.Ask(900, 17);
  Check('wider than the bar', 900, 17);
end;

procedure TAutoSizeChildTest.TestVerticalCoolBar;
begin
  Host(TTyCoolBar, alLeft);
  TTyCoolBar(FHost).Vertical := True;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  FChild.Ask(20, 900);
  Check('longer than the column', 20, 900);
end;

{ A label between two buttons is lower than its row and in the middle of it. Its gripper is as
  high as the row all the same, and the bands still share the row: a gripper beside it moves the
  seam. }
procedure TAutoSizeChildTest.TestTheGripOfALowerBandIsAsHighAsTheRow;
var
  a, b: TTyButton;
  bar: TCoolAccess;
begin
  Host(TTyCoolBar);
  bar := TCoolAccess(FHost);
  bar.RowSize := 40;
  FChild.Parent := nil;
  a := Beside;
  FChild.Parent := FHost;
  b := Beside;
  FForm.Show;
  Application.ProcessMessages;
  Check('shown', 60, 17);
  AssertEquals('setup: one row', a.Top, b.Top);
  CheckMiddle('shown', a);
  AssertEquals('the grip starts with the row', a.Top, bar.BandRectFor(FChild).Top);
  AssertEquals('and ends with it', a.Top + 40, bar.BandRectFor(FChild).Bottom);
  AssertSame('the seam before it is that of the band before it', a, bar.SeamOwnerOf(FChild));
  AssertSame('and the one after it is its own', FChild, bar.SeamOwnerOf(b));
  { The bar forgets a freed band at once, and lays out later. }
  bar.Notification(a, opRemove);
  AssertEquals('with the first band gone the grip is as it was', b.Top, bar.BandRectFor(FChild).Top);
  AssertEquals('down to its end', b.Top + 40, bar.BandRectFor(FChild).Bottom);
end;

{ Dragging a band goes by which row the pointer is on. }
procedure TAutoSizeChildTest.TestTheRowsOfACoolBarAreCountedByTheirHeight;
var
  a, b: TTyButton;
  bar: TCoolAccess;
begin
  Host(TTyCoolBar);
  bar := TCoolAccess(FHost);
  a := Beside;
  b := Beside;
  bar.SetBandBreak(b, True);
  FChild.Ask(60, 90);
  FForm.Show;
  Application.ProcessMessages;
  AssertEquals('setup: the row is as high as the control', 90, a.Height);
  AssertTrue('setup: two rows', b.Top > a.Top);
  AssertEquals('the band is on the second', 1, bar.RowOrdinalOfBand(b.BoundsRect));
  AssertEquals('and so is a pointer at its end', 1, bar.RowOrdinalOfPoint(b.Left, b.Top + b.Height - 1));
  AssertEquals('at the end of the first', 0, bar.RowOrdinalOfPoint(a.Left, a.Top + a.Height - 1));
end;

procedure TGripProbe.PaintGrippers(APainter: TTyPainter; const AStyle: TTyStyleSet;
  ABandCount, ABandHeight, AGripperW, ASpacing: Integer);
begin
  Bands := ABandCount;
  RowHeight := ABandHeight;
  inherited PaintGrippers(APainter, AStyle, ABandCount, ABandHeight, AGripperW, ASpacing);
end;

procedure TAutoSizeChildTest.TestTheGrippersOfAControlBarAreAsHighAsTheRow;
var
  b: TBitmap;
begin
  Host(TGripProbe);
  Beside;
  FChild.Ask(60, 90);
  FForm.Show;
  Application.ProcessMessages;
  b := TBitmap.Create;
  try
    b.SetSize(FHost.Width, FHost.Height);
    FHost.PaintTo(b.Canvas, 0, 0);
  finally
    b.Free;
  end;
  AssertEquals('one row', 1, TGripProbe(FHost).Bands);
  AssertEquals('its gripper', 90, TGripProbe(FHost).RowHeight);
end;

procedure TAutoSizeChildTest.CheckAToolBarOn(AClass: TWinControlClass; ABarClass: TWinControlClass);
var
  bar: TTyToolBar;
  b: TTyButton;
  i, h: Integer;
begin
  Host(AClass);
  FreeAndNil(FChild);
  bar := ABarClass.Create(FForm) as TTyToolBar;
  AssertTrue('setup: a tool bar is aligned to the top', bar.Align = alTop);
  bar.Parent := FHost;
  bar.Width := 180;
  bar.ButtonHeight := 44;
  for i := 1 to 2 do
  begin
    b := TTyButton.Create(FForm);
    b.Width := 40;
    b.Parent := bar;
  end;
  b := Beside;
  FForm.Show;
  Application.ProcessMessages;
  h := bar.Height;
  AssertTrue(Format('the tool bar has the height of its row (%d)', [h]), h >= 44);
  AssertTrue('and its Align, which is saved with the form', bar.Align = alTop);
  AssertEquals('the band beside it is as high', h, b.Height);
  AssertTrue('the bar holds it', FHost.ClientHeight >= bar.Top + h);
  FForm.Width := 400;
  Application.ProcessMessages;
  Rescale(96, 144);
  Rescale(144, 96);
  AssertEquals('there and back', h, bar.Height);
end;

procedure TAutoSizeChildTest.TestAToolBarOnAControlBar;
begin
  CheckAToolBarOn(TTyControlBar, TTyToolBar);
end;

procedure TAutoSizeChildTest.TestAToolBarOnACoolBar;
begin
  CheckAToolBarOn(TTyCoolBar, TTyToolBar);
end;

procedure TAutoSizeChildTest.TestAToolBarOnAToolBar;
begin
  CheckAToolBarOn(TTyToolBar, TTyToolBar);
end;

procedure TAutoSizeChildTest.TestAToolBarExOnAControlBar;
begin
  CheckAToolBarOn(TTyControlBar, TTyToolBarEx);
end;

procedure TAutoSizeChildTest.TestAToolBarExOnACoolBar;
begin
  CheckAToolBarOn(TTyCoolBar, TTyToolBarEx);
end;

procedure TAutoSizeChildTest.TestAnEmptyToolBarOnAControlBar;
var
  bar: TTyToolBar;
begin
  Host(TTyControlBar);
  FreeAndNil(FChild);
  bar := TTyToolBar.Create(FForm);
  bar.Parent := FHost;
  FForm.Show;
  Application.ProcessMessages;
  AssertTrue('it has the height of the row a button would have', bar.Height >= bar.ButtonHeight);
end;

{ The overflow bar sets no height while it is empty, so it always had the bar's there. }
procedure TAutoSizeChildTest.TestAnEmptyToolBarExKeepsBandHeight;
var
  bar: TTyToolBarEx;
begin
  Host(TTyControlBar);
  FreeAndNil(FChild);
  TTyControlBar(FHost).BandHeight := 27;
  bar := TTyToolBarEx.Create(FForm);
  bar.Parent := FHost;
  FForm.Show;
  Application.ProcessMessages;
  AssertEquals(27, bar.Height);
end;

procedure TAutoSizeChildTest.TestAToolBarOnAVerticalCoolBar;
var
  bar: TTyToolBar;
  i: Integer;
begin
  Host(TTyCoolBar, alLeft);
  FreeAndNil(FChild);
  TTyCoolBar(FHost).Vertical := True;
  bar := TTyToolBar.Create(FForm);
  bar.Parent := FHost;
  for i := 1 to 3 do
    with TTyButton.Create(FForm) do
    begin
      Width := 24;
      Parent := bar;
    end;
  FForm.Show;
  Application.ProcessMessages;
  AssertEquals('as wide as the column', TTyCoolBar(FHost).BandHeight, bar.Width);
  AssertTrue('as long as its three rows', bar.Height >= 3 * bar.ButtonHeight);
  TTyCoolBar(FHost).SetBandWidth(bar, 30);
  Application.ProcessMessages;
  AssertTrue('its rows decide its length', bar.Height >= 3 * bar.ButtonHeight);
end;

procedure TAutoSizeChildTest.TestAControlBarOnAControlBar;
var
  inner: TTyControlBar;
begin
  Host(TTyControlBar);
  FreeAndNil(FChild);
  inner := TTyControlBar.Create(FForm);
  inner.Align := alTop;
  inner.BandHeight := 50;
  inner.Parent := FHost;
  with TTyButton.Create(FForm) do Parent := inner;
  FForm.Show;
  Application.ProcessMessages;
  AssertTrue(Format('the inner bar has the height of its row (%d)', [inner.Height]), inner.Height >= 50);
  AssertTrue('the outer one holds it', FHost.ClientHeight >= inner.Top + inner.Height);
end;

{ Only a control that sets its own height keeps it. Any other one with Align alTop has always had
  the height of the row, and forms are laid out by that. }
procedure TAutoSizeChildTest.TestAnAlignedPanelStillGetsBandHeight;
var
  p: TTyPanel;
begin
  Host(TTyControlBar);
  FreeAndNil(FChild);
  TTyControlBar(FHost).BandHeight := 30;
  p := TTyPanel.Create(FForm);
  p.Align := alTop;
  p.Height := 90;
  p.Parent := FHost;
  FForm.Show;
  Application.ProcessMessages;
  AssertEquals(30, p.Height);
end;

{ LCL leaves the width of a control aligned to the top to its parent when it scales a form. On a
  bar nobody gave it: the tools of a tool bar got larger, and wrapped. }
procedure TAutoSizeChildTest.CheckIsScaledOn(AClass: TWinControlClass);
var
  bar: TTyToolBar;
  low, filled, both: TTyPanel;
  first: string;
  i, w: Integer;

  function Bounds_: string;
  begin
    Result := Format('%d,%d %dx%d in %d, %d,%d %dx%d, %d,%d %dx%d, %d,%d %dx%d', [bar.Left, bar.Top,
      bar.Width, bar.Height, FHost.Height, low.Left, low.Top, low.Width, low.Height, filled.Left,
      filled.Top, filled.Width, filled.Height, both.Left, both.Top, both.Width, both.Height]);
  end;

begin
  Host(AClass);
  FreeAndNil(FChild);
  bar := TTyToolBar.Create(FForm);
  bar.Anchors := [akLeft, akTop];          // it is the Align that LCL goes by
  bar.Width := 140;
  for i := 1 to 3 do
    with TTyButton.Create(FForm) do
    begin
      Width := 40;
      Parent := bar;
    end;
  bar.Parent := FHost;
  low := TTyPanel.Create(FForm);
  low.SetBounds(150, 0, 80, 20);
  low.Align := alBottom;
  low.Anchors := [akLeft, akBottom];
  low.Parent := FHost;
  filled := TTyPanel.Create(FForm);
  filled.SetBounds(240, 0, 60, 20);
  filled.Align := alClient;
  filled.Anchors := [akLeft, akTop];
  filled.Parent := FHost;
  both := TTyPanel.Create(FForm);
  both.SetBounds(310, 0, 101, 20);
  both.Anchors := [akLeft, akTop, akRight];
  both.Parent := FHost;
  FForm.Show;
  Application.ProcessMessages;
  first := Bounds_;
  w := bar.Width;
  AssertEquals('setup: the tools are on one row', bar.Controls[0].Top, bar.Controls[2].Top);
  Rescale(96, 144);
  AssertEquals('its width is scaled', MulDiv(w, 144, 96), bar.Width);
  AssertEquals('its tools are on one row', bar.Controls[0].Top, bar.Controls[2].Top);
  AssertEquals('aligned to the bottom', 120, low.Width);
  AssertEquals('filling', 90, filled.Width);
  AssertEquals('anchored left and right', 152, both.Width);
  Rescale(144, 96);
  AssertEquals('there and back', first, Bounds_);
  Rescale(96, 192);
  AssertEquals('twice the width', 2 * w, bar.Width);
  Rescale(192, 96);
  AssertEquals('there and back once more', first, Bounds_);
end;

procedure TAutoSizeChildTest.TestAToolBarOnAControlBarIsScaledWithItsTools;
begin
  CheckIsScaledOn(TTyControlBar);
end;

procedure TAutoSizeChildTest.TestAToolBarOnACoolBarIsScaledWithItsTools;
begin
  CheckIsScaledOn(TTyCoolBar);
end;

procedure TAutoSizeChildTest.TestAToolBarOnAToolBarIsScaledWithItsTools;
begin
  CheckIsScaledOn(TTyToolBar);
end;

{ LCL gives a control its Constraints.MinHeight with its next bounds. The first layout took the
  height from before that for the row, and cut a higher tool to it for good. }
procedure TAutoSizeChildTest.TestAToolThatIsNotYetAsHighAsItMustBe;
const
  Bars: array[0..1] of TWinControlClass = (TTyControlBar, TTyCoolBar);
var
  other: TTyPanel;
  b: TTyButton;
  i: Integer;
begin
  Host(TTyToolBar);
  TTyToolBar(FHost).ButtonHeight := 30;
  other := TTyPanel.Create(FForm);
  other.SetBounds(100, 0, 50, 45);
  other.Parent := FHost;
  FChild.Constraints.MinHeight := 50;
  AssertTrue('setup: not yet', FChild.Height < 50);
  FForm.Show;
  Check('shown', 60, 50);
  AssertEquals('the other one keeps its height', 45, other.Height);
  for i := 0 to High(Bars) do
  begin
    FreeAndNil(FForm);
    SetUp;
    Host(Bars[i]);
    b := Beside;
    FChild.Constraints.MinHeight := 50;
    FForm.Show;
    Application.ProcessMessages;
    Check('shown', 60, 50);
    AssertEquals(FHost.ClassName + ': the row is as other as it', 50, b.Height);
    AssertTrue(FHost.ClassName + ': the bar holds it', FHost.ClientHeight >= FChild.Top + 50);
  end;
end;

{ LCL sizes no hidden control: the tool had the size it was last on the bar with, and the row was
  as high as that, and it was taken not to fit. }
procedure TAutoSizeChildTest.TestAToolInTheOverflowGoesByTheSizeItAsksForNow;
var
  b: TTyButton;
begin
  Host(TTyToolBarEx);
  TTyToolBarEx(FHost).ButtonHeight := 30;
  b := Beside;
  FHost.RemoveControl(FChild);
  FHost.InsertControl(FChild);
  FForm.Show;
  FChild.Ask(200, 50);
  AssertEquals('setup: the row is as high as it', 50, b.Height);
  FForm.Width := 200;
  Application.ProcessMessages;
  AssertFalse('setup: it is in the overflow', FChild.Visible);
  AssertEquals('it counts for the row there too', 50, b.Height);
  FChild.Ask(200, 8);
  FHost.Realign;
  Application.ProcessMessages;
  AssertFalse('setup: it is still in the overflow', FChild.Visible);
  AssertEquals('lower, it leaves the row its height', 30, b.Height);
  FChild.Ask(20, 8);
  FHost.Realign;
  Application.ProcessMessages;
  AssertEquals('the row goes by the height it asks for now', 30, b.Height);
  AssertTrue('and the fit by the width', FChild.Visible);
  Check('back on the bar', 20, 8);
end;

{ The width of a tool that is anchored left and right is not for it to ask for, nor the height of one
  that is anchored at the top and the bottom. }
procedure TAutoSizeChildTest.TestAToolInTheOverflowKeepsWhatIsNotItsToAsk;
var
  b: TAskingControl;
begin
  Host(TTyToolBarEx);
  TTyToolBarEx(FHost).ButtonHeight := 30;
  Beside;
  FHost.RemoveControl(FChild);
  FHost.InsertControl(FChild);
  FChild.Anchors := [akLeft, akTop, akRight];
  FChild.Width := 200;
  b := TAskingControl.Create(FForm);
  b.Anchors := [akLeft, akTop, akBottom];
  b.Parent := FHost;
  FForm.Show;
  Application.ProcessMessages;
  AssertTrue('setup: all on the bar', FChild.Visible and b.Visible);
  FForm.Width := 200;
  FHost.Realign;
  Application.ProcessMessages;
  AssertFalse('setup: in the overflow', FChild.Visible or b.Visible);
  AssertEquals('the width it was given', 200, FChild.Width);
  AssertEquals('the height of the row', 30, b.Height);
end;

procedure TAutoSizeChildTest.TestToolGroupPanelWithAnAutoSizeOfItsOwn;
var
  b: TTyButton;
begin
  Host(TTyToolGroupPanel, alNone);
  FHost.AutoSize := True;
  FForm.Show;
  Application.ProcessMessages;
  Check('alone in it', 60, 17);
  AssertTrue('the panel holds it', FHost.ClientHeight >= FChild.Top + 17);
  AssertTrue('and no more than its row and the frame', FHost.Height < 60);
  b := Beside;
  Application.ProcessMessages;
  AssertEquals('one beside or below it has the row''s height', 26, b.Height, 6);
  AssertTrue('the panel holds both', FHost.ClientHeight >= b.Top + b.Height);
end;

{ This panel leaves anchors to LCL: a tool that is anchored left and right gets its width from there,
  and every tool the height of the row. It is not scaled besides, as on a tool bar. }
procedure TAutoSizeChildTest.TestToolGroupPanelScalesAnAnchoredToolOnce;
var
  tool: TTyPanel;
  i: Integer;

  function Size_: string;
  begin
    Result := Format('%d x %d', [tool.Width, tool.Height]);
  end;

begin
  for i := 0 to 1 do
  begin
    FreeAndNil(FForm);
    SetUp;
    Host(TTyToolGroupPanel);
    FChild.Visible := False;
    FHost.SetBounds(0, 0, 600, 200);
    tool := TTyPanel.Create(FForm);
    tool.SetBounds(130, 0, 340, 20);
    tool.Anchors := [akLeft, akTop, akRight];
    if i = 1 then tool.Anchors := [akLeft, akTop, akRight, akBottom];
    tool.Parent := FHost;
    FForm.Show;
    Application.ProcessMessages;
    AssertEquals('setup', '340 x 26', Size_);
    Rescale(96, 144);
    AssertEquals('at 144', '510 x 39', Size_);
    Rescale(144, 96);
    AssertEquals('and back at 96', '340 x 26', Size_);
  end;
end;

{ LCL leaves the height of a control aligned to the left to its parent when it scales a form, and
  gives one that is anchored at the top and the bottom the height the parent has left. A bar that
  goes by that height has none of its own to give: it stayed as it was, or was 0. }
procedure TAutoSizeChildTest.TestHeightsAreScaledWhereTheBarGoesByThem;
const
  Ppis: array[0..5] of Integer = (96, 144, 96, 192, 120, 96);
  Names: array[0..1] of string = ('vertical cool bar', 'tool bar');
var
  i, k, s, tall: Integer;
  p: TTyPanel;
  first, what: string;

  function Bounds_: string;
  begin
    Result := Format('%d,%d %dx%d', [p.Left, p.Top, p.Width, p.Height]);
  end;

begin
  for i := 0 to High(Names) do
    for k := 0 to 3 do
    begin
      FreeAndNil(FForm);
      SetUp;
      if i = 0 then FHost := TTyCoolBar.Create(FForm) else FHost := TTyToolBar.Create(FForm);
      FHost.Parent := FForm;
      FHost.Align := alNone;
      FHost.SetBounds(0, 0, 400, 300);
      if i = 0 then TTyCoolBar(FHost).Vertical := True;
      if i = 0 then tall := 60 else tall := 20;   // no higher than the row of the tool bar
      p := TTyPanel.Create(FForm);
      p.SetBounds(0, 0, 140, tall);
      case k of
        0: p.Align := alLeft;
        1: p.Align := alRight;
        2: p.Align := alClient;
      else
        p.Anchors := [akLeft, akTop, akBottom];
      end;
      if (i = 0) and (k < 3) then p.Anchors := [akLeft, akTop];   // the Align is what counts
      p.Parent := FHost;
      FForm.Show;
      Application.ProcessMessages;
      first := Bounds_;
      what := Format('%s, case %d', [Names[i], k]);
      AssertEquals('setup: ' + what, tall, p.Height);
      for s := 1 to High(Ppis) do
      begin
        Rescale(Ppis[s - 1], Ppis[s]);
        AssertEquals(Format('%s, at %d', [what, Ppis[s]]), MulDiv(tall, Ppis[s], 96), p.Height);
      end;
      AssertEquals(what + ', back again', first, Bounds_);
    end;
end;

procedure TAutoSizeChildTest.LetItGo(Sender: TObject);
begin
  if FLeaving = nil then Exit;
  FLeaving.Parent := FForm.FindComponent('Other') as TWinControl;
  FWidthAsItLeft := FLeaving.Width;
  FLeaving := nil;
end;

{ A handler takes a control off the bar while the bar is scaled. It is not the bar's to scale then,
  nor to touch, for it may as well be freed. }
procedure TAutoSizeChildTest.TestAChildThatLeavesWhileItsBarIsScaled;
var
  other, goes, last: TTyPanel;
begin
  Host(TTyControlBar);
  other := TTyPanel.Create(FForm);
  other.Name := 'Other';
  other.SetBounds(0, 200, 300, 100);
  other.Parent := FForm;
  goes := TTyPanel.Create(FForm);
  goes.SetBounds(0, 0, 100, 20);
  goes.Anchors := [akLeft, akTop, akRight];
  goes.Parent := FHost;
  last := TTyPanel.Create(FForm);
  last.SetBounds(150, 0, 60, 20);
  last.Parent := FHost;
  FForm.Show;
  Application.ProcessMessages;
  FLeaving := goes;
  last.OnChangeBounds := @LetItGo;
  FHost.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 144, 0, 0);
  AssertTrue('setup: it has left', goes.Parent = other);
  AssertEquals('it is as wide as it left', FWidthAsItLeft, goes.Width);
  AssertEquals('the other one is scaled', 90, last.Width);
end;

{ A button without AutoSize that cannot be as narrow as the column of the cool bar. Right to left it
  went out at the right, where its start is, and was cut off there. }
procedure TAutoSizeChildTest.TestOneWiderThanItsColumn;
var
  wide, other: TTyButton;
  rtl: Boolean;
  what: string;
begin
  for rtl := False to True do
  begin
    FreeAndNil(FForm);
    SetUp;
    if rtl then FForm.BiDiMode := bdRightToLeft;
    FHost := TTyCoolBar.Create(FForm);
    TTyCoolBar(FHost).Vertical := True;
    TTyCoolBar(FHost).BandHeight := 80;
    FHost.Parent := FForm;
    FHost.Align := alNone;
    FHost.SetBounds(0, 0, 100, 300);
    other := Beside;
    wide := Beside;
    wide.Caption := 'A caption that is wider than the column of the bar';
    FForm.Show;
    Application.ProcessMessages;
    what := BoolToStr(rtl, 'right to left', 'left to right');
    AssertTrue(Format('setup: %s, %d', [what, wide.Width]), wide.Width > 100);
    AssertTrue('setup: the other fits, ' + what, other.Width <= 100);
    if rtl then AssertEquals(what, other.Left + other.Width, wide.Left + wide.Width)
    else AssertEquals(what, other.Left, wide.Left);
  end;
end;

{ The library's and LCL's own controls, through what makes them ask for another size. }
procedure TAutoSizeChildTest.CheckRealControlsIn(AHost: TWinControlClass);
const
  Kids: array[0..4] of TControlClass = (TTyLabel, TTyEdit, TTyButton, TLabel, TButton);
var
  k: Integer;
  c: TControl;
  what, first: string;

  function Size: string;
  begin
    Application.ProcessMessages;
    Result := Format('%d x %d', [c.Width, c.Height]);
  end;

begin
  for k := 0 to High(Kids) do
  begin
    FreeAndNil(FForm);
    SetUp;
    FHost := AHost.Create(FForm);
    FHost.Parent := FForm;
    FHost.Align := alTop;
    c := Kids[k].Create(FForm);
    TCaptionAccess(c).Caption := 'Caption';
    c.Parent := FHost;
    c.AutoSize := True;
    what := Kids[k].ClassName + ' in ' + AHost.ClassName;
    FForm.Show;
    first := Size;
    TCaptionAccess(c).Caption := 'A caption that is much longer than that';
    TCaptionAccess(c).Font.Size := 24;
    Size;
    FForm.Width := 200;
    Size;
    FForm.Width := 600;
    TCaptionAccess(c).Caption := 'Caption';
    TCaptionAccess(c).Font.Size := 0;
    Size;
    AssertEquals(what + ': as before', first, Size);
    Rescale(96, 144);
    Rescale(144, 96);
    FHost.Visible := False;
    Size;
    FHost.Visible := True;
    AssertEquals(what + ': there and back', first, Size);
  end;
end;

procedure TAutoSizeChildTest.TestRealControlsOnAToolBar;
begin
  CheckRealControlsIn(TTyToolBar);
end;

procedure TAutoSizeChildTest.TestRealControlsOnAToolBarEx;
begin
  CheckRealControlsIn(TTyToolBarEx);
end;

procedure TAutoSizeChildTest.TestRealControlsInAToolGroup;
begin
  CheckRealControlsIn(TTyToolGroupPanel);
end;

procedure TAutoSizeChildTest.TestRealControlsOnAControlBar;
begin
  CheckRealControlsIn(TTyControlBar);
end;

procedure TAutoSizeChildTest.TestRealControlsOnACoolBar;
begin
  CheckRealControlsIn(TTyCoolBar);
end;

{ ---- #772 ---- }

procedure TAutoSizeBarTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Position := poDesigned;
  FForm.SetBounds(20000, 100, 600, 400);
  FForm.Font.PixelsPerInch := 96;
end;

procedure TAutoSizeBarTest.TearDown;
begin
  FreeAndNil(FForm);
end;

{ A bar with AutoSize and, to compare with, one without it that grows to its rows since it is
  aligned to the top: each with a control that sizes itself and a button. }
procedure TAutoSizeBarTest.Bars(AClass: TWinControlClass; AAlign: TAlign; ATwin: Boolean);

  function Bar(AAt: TAlign): TWinControl;
  begin
    Result := AClass.Create(FForm);
    Result.Parent := FForm;
    Result.SetBounds(0, 0, 300, 90);
    Result.Align := AAt;
    if Result is TTyToolBar then TTyToolBar(Result).ButtonHeight := 30
    else TTyControlBar(Result).BandHeight := 40;
    FChild := TAskingControl.Create(FForm);
    FChild.Parent := Result;
    FButton := TTyButton.Create(FForm);
    FButton.Width := 80;
    FButton.Parent := Result;
  end;

begin
  FTwin := nil;
  if ATwin then FTwin := Bar(alTop);
  FBar := Bar(AAlign);
  FBar.AutoSize := True;
  FForm.Show;
  Application.ProcessMessages;
end;

procedure TAutoSizeBarTest.Check(const AWhat: string; AWidth, AHeight: Integer);
begin
  Application.ProcessMessages;
  AssertEquals(AWhat, Format('%d x %d', [AWidth, AHeight]),
    Format('%d x %d', [FBar.Width, FBar.Height]));
end;

procedure TAutoSizeBarTest.TestAlignedToTheTop;
const
  Classes_: array[0..3] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyControlBar, TTyCoolBar);
var
  i: Integer;
begin
  for i := 0 to High(Classes_) do
  begin
    Bars(Classes_[i], alTop);
    Check(FBar.ClassName + ': as high as one without AutoSize', FForm.ClientWidth, FTwin.Height);
    FForm.Width := 100;
    Check(FBar.ClassName + ': on a narrow form', FForm.ClientWidth, FTwin.Height);
    FForm.Width := 600;
    FChild.Ask(60, 70);
    AssertTrue(FBar.ClassName + ': it grows with a tool', FBar.Height > FTwin.Height);
    AssertTrue(FBar.ClassName + ': and holds it', FBar.ClientHeight >= FChild.Top + 70);
    FChild.Ask(60, 17);
    Check(FBar.ClassName + ': and back', FForm.ClientWidth, FTwin.Height);
    TearDown;
    SetUp;
  end;
end;

procedure TAutoSizeBarTest.TestAToolBarAsWideAsItsTools;
var
  h: Integer;
begin
  Bars(TTyToolBar, alNone);
  h := FTwin.Height;
  Check('the tools on one row', 4 + 60 + 2 + 80 + 4, h);
  FChild.Ask(90, 17);
  Check('a wider one', 180, h);
  TTyToolBar(FBar).Indent := 10;
  Check('another indent', 192, h);
  { 31 px, and then 32: a tool in the middle of the row does not move for each of them. }
  TTyToolBar(FBar).ButtonHeight := 31;
  Check('a pixel higher', 192, h + 1);
  FButton.Free;
  Check('one tool', 110, h + 1);
  TTyToolBar(FBar).ButtonHeight := 32;
  Check('a pixel higher, and no tool that moves', 110, h + 2);
  TTyToolBar(FBar).ButtonHeight := 33;
  Check('and once more', 110, h + 3);
end;

procedure TAutoSizeBarTest.TestAToolBarAtTheSide;
begin
  Bars(TTyToolBar, alLeft, False);
  Check('as wide as the widest tool', 4 + 80 + 4, FForm.ClientHeight);
  AssertTrue('the tools below each other', FButton.Top >= FChild.Top + FChild.Height);
  FChild.Ask(120, 17);
  Check('a wider one', 128, FForm.ClientHeight);
end;

procedure TAutoSizeBarTest.TestAToolBarWithAnOverflow;
var
  h: Integer;
begin
  Bars(TTyToolBarEx, alNone);
  h := FTwin.Height;
  Check('the tools on its row', 150, h);
  AssertEquals('none in the overflow', 0, TTyToolBarEx(FBar).OverflowCount);
  FBar.Constraints.MaxWidth := 110;
  Check('kept narrower', 110, h);
  AssertEquals('one in the overflow', 1, TTyToolBarEx(FBar).OverflowCount);
  FBar.Constraints.MaxWidth := 0;
  FBar.AdjustSize;
  Check('it still asks for the width of all', 150, h);
  AssertEquals('and has none in the overflow', 0, TTyToolBarEx(FBar).OverflowCount);
end;

procedure TAutoSizeBarTest.TestABandHost;
var
  i, h, pass: Integer;
begin
  for i := 0 to 1 do
  begin
    if i = 0 then Bars(TTyControlBar, alNone) else Bars(TTyCoolBar, alNone);
    Check(FBar.ClassName + ': its width, and the height of its rows', 300, FTwin.Height);
    FBar.Width := 100;
    Check(FBar.ClassName + ': two rows', 100, FBar.Height);
    AssertTrue(FBar.ClassName + ': two rows', FBar.Height > FTwin.Height + 30);
    FBar.Width := 300;
    { A gap below the row moves no band. }
    h := FBar.Height;
    for pass := 1 to 2 do
    begin
      TTyControlBar(FBar).BandSpacing := TTyControlBar(FBar).BandSpacing + 5;
      FBar.Width := 301 - pass;
      Application.ProcessMessages;
    end;
    AssertTrue(FBar.ClassName + ': a larger gap', FBar.Height > FTwin.Height);
    AssertTrue(FBar.ClassName + ': setup', h >= FTwin.Height);
    TearDown;
    SetUp;
  end;
end;

procedure TAutoSizeBarTest.TestAVerticalCoolBar;
var
  w: Integer;
begin
  FForm.Show;
  Bars(TTyCoolBar, alNone, False);
  FBar.Align := alLeft;
  TTyCoolBar(FBar).Vertical := True;
  Application.ProcessMessages;
  w := FBar.Width;
  AssertTrue(Format('it holds the column, %d', [w]), (w >= 60) and (w < 90));
  AssertEquals('as high as the form', FForm.ClientHeight, FBar.Height);
  FChild.Ask(100, 17);
  Check('a wider control', w + 40, FForm.ClientHeight);
  FBar.Align := alNone;
  FBar.Height := 200;
  Check('its height is its own', w + 40, 200);
end;

{ Right to left a control that is wider than its column goes out at the left, and a button that is
  no narrower than its caption is at the one or the other place in turn: the bar asked for another
  width each time. }
procedure TAutoSizeBarTest.TestAVerticalCoolBarRightToLeft;
begin
  FForm.BiDiMode := bdRightToLeft;
  Bars(TTyCoolBar, alNone, False);
  FButton.Free;
  FChild.Ask(200, 17);
  FBar.Align := alLeft;
  TTyCoolBar(FBar).Vertical := True;
  Application.ProcessMessages;
  FButton := TTyButton.Create(FForm);
  FButton.Caption := 'A long caption';
  FButton.Parent := FBar;
  Application.ProcessMessages;
  AssertTrue('setup: the button is wider than its column', FButton.Width > 60);
  AssertTrue(Format('it holds the wide one, %d in %d', [FChild.Left, FBar.Width]),
    (FChild.Left >= 0) and (FBar.Width >= 200));
end;

{ A button is no narrower than its caption, whatever the width of its column. Right to left it was
  cut off at the right of the bar. }
procedure TAutoSizeBarTest.TestAVerticalCoolBarHoldsAWideButton;
var
  rtl: Boolean;
  what: string;
begin
  for rtl := False to True do
  begin
    if rtl then FForm.BiDiMode := bdRightToLeft;
    Bars(TTyCoolBar, alNone, False);
    FChild.Free;
    FButton.Free;
    FBar.Align := alLeft;
    TTyCoolBar(FBar).Vertical := True;
    FButton := TTyButton.Create(FForm);
    FButton.Caption := 'A long caption';
    FButton.Parent := FBar;
    Application.ProcessMessages;
    what := Format('right to left %s: %d..%d in %d', [BoolToStr(rtl, True), FButton.Left,
      FButton.Left + FButton.Width, FBar.ClientWidth]);
    AssertTrue('setup: wider than its column, ' + what, FButton.Width > 60);
    AssertTrue(what, (FButton.Left >= 0) and (FButton.Left + FButton.Width <= FBar.ClientWidth));
    AssertTrue('and no wider than that, ' + what, FBar.Width < FButton.Width + 20);
    TearDown;
    SetUp;
  end;
end;

procedure TAutoSizeBarTest.TestABarInABar;
const
  Classes_: array[0..3] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyControlBar, TTyCoolBar);
var
  i, k: Integer;
  inner: TWinControl;
  t: TAskingControl;
  what: string;
begin
  for i := 0 to High(Classes_) do
    for k := 0 to High(Classes_) do
    begin
      Bars(Classes_[i], alTop, False);
      inner := Classes_[k].Create(FForm);
      inner.Width := 150;
      inner.AutoSize := True;
      inner.Parent := FBar;
      t := TAskingControl.Create(FForm);
      t.Parent := inner;
      Application.ProcessMessages;
      what := Classes_[k].ClassName + ' in ' + Classes_[i].ClassName;
      AssertTrue(what + ': it holds its tool', inner.ClientHeight >= t.Top + t.Height);
      AssertTrue(what + ': and is held', FBar.ClientHeight >= inner.Top + inner.Height);
      t.Ask(60, 70);
      AssertTrue(what + ': grown it holds its tool', inner.ClientHeight >= t.Top + 70);
      AssertTrue(what + ': grown it is held', FBar.ClientHeight >= inner.Top + inner.Height);
      TearDown;
      SetUp;
    end;
end;

procedure TAutoSizeBarTest.TestSavedAndRead;
const
  Classes_: array[0..3] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyControlBar, TTyCoolBar);
var
  i: Integer;
  saved: TMemoryStream;
  form: TForm;
  bar: TWinControl;
begin
  for i := 0 to High(Classes_) do
  begin
    RegisterClasses([Classes_[i], TTyButton]);
    Bars(Classes_[i], alNone, False);
    FChild.Free;
    FBar.Name := 'Bar';
    Application.ProcessMessages;
    saved := TMemoryStream.Create;
    form := TForm.CreateNew(nil);
    try
      saved.WriteComponent(FForm);
      saved.Position := 0;
      saved.ReadComponent(form);
      form.Show;
      Application.ProcessMessages;
      bar := form.FindComponent('Bar') as TWinControl;
      AssertTrue(FBar.ClassName + ': AutoSize is kept', bar.AutoSize);
      AssertEquals(FBar.ClassName + ': the size it had', Format('%d x %d', [FBar.Width, FBar.Height]),
        Format('%d x %d', [bar.Width, bar.Height]));
    finally
      form.Free;
      saved.Free;
    end;
    TearDown;
    SetUp;
  end;
end;

procedure TAutoSizeBarTest.TestTurnedOnAndOff;
const
  Classes_: array[0..2] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyControlBar);
  Widths: array[0..2] of Integer = (150, 150, 400);   // a control bar keeps the width it has
var
  i, h, asksW, asksH: Integer;
begin
  for i := 0 to High(Classes_) do
  begin
    Bars(Classes_[i], alNone);
    h := FTwin.Height;
    FBar.AutoSize := False;
    FBar.SetBounds(0, 100, 400, 200);
    Check(FBar.ClassName + ', off: the size it is given', 400, 200);
    { LCL keeps the answer. The one from while it was off is not the one for AutoSize. }
    FBar.GetPreferredSize(asksW, asksH);
    FBar.AutoSize := True;
    Check(FBar.ClassName + ', on again', Widths[i], h);
    { One that grows to its rows by itself was sized in turn by that answer and by the bar. }
    FBar.AutoSize := False;
    FBar.Align := alTop;
    Application.ProcessMessages;
    FBar.InvalidatePreferredSize;
    FBar.GetPreferredSize(asksW, asksH);
    FBar.AutoSize := True;
    Check(FBar.ClassName + ', aligned to the top', FForm.ClientWidth, h);
    TearDown;
    SetUp;
  end;
end;

{ It has nothing to go by, and was as large as it was made. }
procedure TAutoSizeBarTest.TestAnEmptyBarKeepsItsSize;
const
  Classes_: array[0..3] of TWinControlClass = (TTyToolBar, TTyToolBarEx, TTyControlBar, TTyCoolBar);
var
  i: Integer;
begin
  for i := 0 to High(Classes_) do
  begin
    FBar := Classes_[i].Create(FForm);
    FBar.Parent := FForm;
    FBar.Align := alNone;
    FBar.SetBounds(0, 0, 300, 60);
    FBar.AutoSize := True;
    FForm.Show;
    Check(FBar.ClassName, 300, 60);
    TearDown;
    SetUp;
  end;
end;

initialization
  RegisterTest(TAutoSizeChildTest);
  RegisterTest(TAutoSizeBarTest);
end.
