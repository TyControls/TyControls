unit test.image.sizing;
{$mode objfpc}{$H+}

{ #691: while the user drags a size, a TTyImage scales its picture finely once and makes the sizes
  that follow from that one; when it is over, the picture is the one it would have been without the
  drag. And who says that a size is dragged: a window's edge on Windows, a TTySplitter. }

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, ExtCtrls, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Image, tyControls.Panel, tyControls.Splitter, tyControls.PlatformWS;

type
  TSizingImage = class(TTyImage)
  public
    Asked: Integer;      // how often it asked to be painted
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    procedure Invalidate; override;
    procedure Settle;
  end;

  TSizingSplitter = class(TTySplitter)
  public
    procedure Down(X, Y: Integer);
    procedure Move(X, Y: Integer; AShift: TShiftState);
    procedure Up(X, Y: Integer);
    procedure LoseCapture;
  end;

  TTyImageSizingTest = class(TTestCase)
  private
    FImage: TSizingImage;
    FTarget: TBitmap;
    procedure ShowPicture(AImage: TTyImage; AWidth, AHeight, ASeed: Integer);
    procedure PaintAt(AImage: TSizingImage; AWidth, AHeight: Integer);
    { what an image that never saw another size shows at AWidth x AHeight }
    function Fresh(AWidth, AHeight, ASeed: Integer): TBGRABitmap;
    procedure CheckFresh(const AWhat: string; AWidth, AHeight, ASeed: Integer);
    function Farthest(AWant: TBGRABitmap): Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestADragScalesTheOriginalOnce;
    procedure TestTheSizesOfADragShowThePicture;
    procedure TestAfterTheDragThePictureIsTheFineOne;
    procedure TestAPaintRightAfterTheDragIsFine;
    procedure TestNothingIsRepaintedForAPictureThatIsFine;
    procedure TestWhileTheDragGoesOnItIsLeftAlone;
    procedure TestTheNextDragStartsFromTheOriginal;
    procedure TestAnotherPictureDuringTheDrag;
    procedure TestAMuchLargerSizeGoesBackToTheOriginal;
    procedure TestAMuchSmallerSizeGoesBackToTheOriginal;
    procedure TestADragBeginsWithAFinePicture;
    procedure TestAnotherPaintOfTheSameSizeMakesNothing;
    procedure TestTheTimerRunsForADragOnly;
    procedure TestWithoutADragEverySizeIsFine;
    procedure TestAPictureThatIsNotSmoothedIsAsBefore;
    procedure TestASplitterThatResizesSaysSo;
    procedure TestASplitterThatOnlyShowsALineDoesNot;
    procedure TestASplitterThatLosesTheMouseStopsSayingSo;
    procedure TestASplitterFreedInADragStopsSayingSo;
  end;

implementation

uses
  tyControls.Base;

const
  PicW = 400;
  PicH = 300;

procedure TSizingImage.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  inherited RenderTo(ACanvas, ARect, APPI);
end;

procedure TSizingImage.Invalidate;
begin
  Inc(Asked);
  inherited Invalidate;
end;

procedure TSizingImage.Settle;
begin
  SettleTimer(nil);
end;

procedure TSizingSplitter.Down(X, Y: Integer);
begin
  MouseDown(mbLeft, [ssLeft], X, Y);
end;

procedure TSizingSplitter.Move(X, Y: Integer; AShift: TShiftState);
begin
  MouseMove(AShift, X, Y);
end;

procedure TSizingSplitter.Up(X, Y: Integer);
begin
  MouseUp(mbLeft, [], X, Y);
end;

procedure TSizingSplitter.LoseCapture;
begin
  CaptureChanged;
end;

procedure TTyImageSizingTest.SetUp;
begin
  AssertFalse('nothing is dragged before', TySizingByHand);
  FImage := TSizingImage.Create(nil);
  FImage.Transparent := True;
  FImage.Stretch := True;
  FImage.AntialiasingMode := amOn;
  FTarget := TBitmap.Create;
  FTarget.PixelFormat := pf24bit;
  ShowPicture(FImage, PicW, PicH, 0);
end;

procedure TTyImageSizingTest.TearDown;
begin
  FreeAndNil(FImage);
  FreeAndNil(FTarget);
  while TySizingByHand do TySizingByHandEnd;
end;

{ soft colours with a hard edged grid on them, so that a picture out of place shows }
procedure TTyImageSizingTest.ShowPicture(AImage: TTyImage; AWidth, AHeight, ASeed: Integer);
var
  b: TBGRABitmap;
  png: TMemoryStream;
  x, y: Integer;
begin
  b := TBGRABitmap.Create(AWidth, AHeight);
  png := TMemoryStream.Create;
  try
    for y := 0 to AHeight - 1 do
      for x := 0 to AWidth - 1 do
        b.SetPixel(x, y, BGRA(x * 255 div AWidth, y * 255 div AHeight, (ASeed + (x div 40 + y div 40) and 1 * 120) and 255, 255));
    b.SaveToStreamAsPng(png);
    png.Position := 0;
    AImage.Picture.LoadFromStreamWithFileExt(png, 'png');
  finally
    png.Free;
    b.Free;
  end;
end;

procedure TTyImageSizingTest.PaintAt(AImage: TSizingImage; AWidth, AHeight: Integer);
begin
  FTarget.SetSize(AWidth, AHeight);
  FTarget.Canvas.Brush.Color := clWhite;
  FTarget.Canvas.FillRect(0, 0, AWidth, AHeight);
  AImage.RenderTo(FTarget.Canvas, Rect(0, 0, AWidth, AHeight), 96);
end;

function TTyImageSizingTest.Fresh(AWidth, AHeight, ASeed: Integer): TBGRABitmap;
var
  i: TSizingImage;
  kept: TBitmap;
  drags: Integer;
begin
  i := TSizingImage.Create(nil);
  kept := FTarget;
  FTarget := TBitmap.Create;
  drags := 0;
  while TySizingByHand do
  begin
    TySizingByHandEnd;
    Inc(drags);
  end;
  try
    FTarget.PixelFormat := pf24bit;
    i.Transparent := True;
    i.Stretch := True;
    i.AntialiasingMode := amOn;
    ShowPicture(i, PicW, PicH, ASeed);
    PaintAt(i, AWidth, AHeight);
    Result := TBGRABitmap.Create(FTarget);
  finally
    while drags > 0 do
    begin
      TySizingByHandBegin;
      Dec(drags);
    end;
    FTarget.Free;
    FTarget := kept;
    i.Free;
  end;
end;

{ the farthest any channel of the target is from AWant, but for the hard edges of the grid: the
  largest difference that one pixel in fifty reaches }
function TTyImageSizingTest.Farthest(AWant: TBGRABitmap): Integer;
var
  got: TBGRABitmap;
  hist: array[0..255] of Integer;
  x, y, d, n: Integer;
  a, b: TBGRAPixel;
begin
  FillChar(hist, SizeOf(hist), 0);
  got := TBGRABitmap.Create(FTarget);
  try
    AssertEquals('width', AWant.Width, got.Width);
    AssertEquals('height', AWant.Height, got.Height);
    for y := 0 to got.Height - 1 do
      for x := 0 to got.Width - 1 do
      begin
        a := got.GetPixel(x, y);
        b := AWant.GetPixel(x, y);
        d := Abs(a.red - b.red);
        if Abs(a.green - b.green) > d then d := Abs(a.green - b.green);
        if Abs(a.blue - b.blue) > d then d := Abs(a.blue - b.blue);
        Inc(hist[d]);
      end;
    n := got.NbPixels div 50;
  finally
    got.Free;
  end;
  Result := 255;
  while (Result > 0) and (n >= hist[Result]) do
  begin
    Dec(n, hist[Result]);
    Dec(Result);
  end;
end;

procedure TTyImageSizingTest.CheckFresh(const AWhat: string; AWidth, AHeight, ASeed: Integer);
var
  want, got: TBGRABitmap;
  x, y: Integer;
begin
  want := Fresh(AWidth, AHeight, ASeed);
  got := TBGRABitmap.Create(FTarget);
  try
    for y := 0 to want.Height - 1 do
      for x := 0 to want.Width - 1 do
        if want.GetPixel(x, y) <> got.GetPixel(x, y) then Fail(Format('%s: pixel %d,%d', [AWhat, x, y]));
  finally
    got.Free;
    want.Free;
  end;
end;

procedure TTyImageSizingTest.TestADragScalesTheOriginalOnce;
var
  i, before: Integer;
begin
  before := TyImageOriginalsScaled;
  TySizingByHandBegin;
  for i := 0 to 19 do PaintAt(FImage, 200 + i * 5, 150 + i * 3);
  AssertEquals('twenty sizes, the original scaled', 1, TyImageOriginalsScaled - before);
end;

procedure TTyImageSizingTest.TestTheSizesOfADragShowThePicture;
var
  i: Integer;
  want: TBGRABitmap;
begin
  { not the fine picture, but the same one at the same place }
  TySizingByHandBegin;
  for i := 0 to 7 do
  begin
    PaintAt(FImage, 200 + i * 9, 150 - i * 7);
    want := Fresh(200 + i * 9, 150 - i * 7, 0);
    try
      AssertTrue(Format('size %d is %d away', [i, Farthest(want)]), Farthest(want) <= 40);
    finally
      want.Free;
    end;
  end;
end;

procedure TTyImageSizingTest.TestAfterTheDragThePictureIsTheFineOne;
begin
  TySizingByHandBegin;
  PaintAt(FImage, 200, 150);
  PaintAt(FImage, 230, 170);
  TySizingByHandEnd;
  FImage.Asked := 0;
  FImage.Settle;
  AssertTrue('it asks to be painted again', FImage.Asked > 0);
  PaintAt(FImage, 230, 170);
  CheckFresh('after the drag', 230, 170, 0);
end;

procedure TTyImageSizingTest.TestAPaintRightAfterTheDragIsFine;
begin
  { a screenshot, a print: nobody waits for the timer }
  TySizingByHandBegin;
  PaintAt(FImage, 200, 150);
  PaintAt(FImage, 230, 170);
  TySizingByHandEnd;
  PaintAt(FImage, 230, 170);
  CheckFresh('right after the drag', 230, 170, 0);
end;

procedure TTyImageSizingTest.TestNothingIsRepaintedForAPictureThatIsFine;
begin
  TySizingByHandBegin;
  PaintAt(FImage, 200, 150);
  PaintAt(FImage, 230, 170);
  PaintAt(FImage, 200, 150);     // back where the drag began: that one is there
  CheckFresh('the first size again', 200, 150, 0);
  TySizingByHandEnd;
  FImage.Asked := 0;
  FImage.Settle;
  AssertEquals('it is fine as it is', 0, FImage.Asked);
end;

procedure TTyImageSizingTest.TestWhileTheDragGoesOnItIsLeftAlone;
var
  before: Integer;
begin
  TySizingByHandBegin;
  PaintAt(FImage, 200, 150);
  PaintAt(FImage, 230, 170);
  FImage.Asked := 0;
  FImage.Settle;
  AssertEquals('the button is still down', 0, FImage.Asked);
  before := TyImageOriginalsScaled;
  PaintAt(FImage, 240, 180);
  AssertEquals('and what the drag began with is still there', before, TyImageOriginalsScaled);
end;

procedure TTyImageSizingTest.TestTheNextDragStartsFromTheOriginal;
var
  before: Integer;
begin
  TySizingByHandBegin;
  PaintAt(FImage, 200, 150);
  PaintAt(FImage, 230, 170);
  TySizingByHandEnd;
  FImage.Settle;
  TySizingByHandBegin;
  before := TyImageOriginalsScaled;
  PaintAt(FImage, 260, 190);
  AssertEquals('the original again', 1, TyImageOriginalsScaled - before);
  CheckFresh('the first size of a drag', 260, 190, 0);
end;

procedure TTyImageSizingTest.TestAnotherPictureDuringTheDrag;
begin
  TySizingByHandBegin;
  PaintAt(FImage, 200, 150);
  PaintAt(FImage, 230, 170);
  ShowPicture(FImage, PicW, PicH, 77);
  PaintAt(FImage, 236, 174);
  CheckFresh('the new picture', 236, 174, 77);
end;

procedure TTyImageSizingTest.TestAMuchLargerSizeGoesBackToTheOriginal;
var
  before, i, steps: Integer;
  want: TBGRABitmap;
begin
  TySizingByHandBegin;
  PaintAt(FImage, 40, 30);
  before := TyImageOriginalsScaled;
  steps := 0;
  i := 40;
  while i < 380 do
  begin
    Inc(i, 6);
    Inc(steps);
    PaintAt(FImage, i, i * 3 div 4);
  end;
  AssertTrue('now and then', (TyImageOriginalsScaled > before) and (TyImageOriginalsScaled - before < steps div 6));
  want := Fresh(i, i * 3 div 4, 0);
  try
    AssertTrue(Format('it is not blown up from the small one: %d away', [Farthest(want)]), Farthest(want) <= 40);
  finally
    want.Free;
  end;
end;

procedure TTyImageSizingTest.TestAMuchSmallerSizeGoesBackToTheOriginal;
var
  before, i: Integer;
begin
  { from a large picture the small sizes cost as much as from the original: a small one is made }
  TySizingByHandBegin;
  PaintAt(FImage, 400, 290);
  before := TyImageOriginalsScaled;
  PaintAt(FImage, 90, 80);
  AssertEquals('a new one to start from', 1, TyImageOriginalsScaled - before);
  for i := 1 to 5 do PaintAt(FImage, 90 - i, 80 - i);
  AssertEquals('which serves', 1, TyImageOriginalsScaled - before);
end;

procedure TTyImageSizingTest.TestADragBeginsWithAFinePicture;
begin
  { nothing is kept for a drag before there is one }
  PaintAt(FImage, 200, 150);
  TySizingByHandBegin;
  PaintAt(FImage, 230, 170);
  CheckFresh('the first size of the drag', 230, 170, 0);
end;

procedure TTyImageSizingTest.TestAnotherPaintOfTheSameSizeMakesNothing;
var
  i, before: Integer;
begin
  { what is kept is kept for the original's proportions, not for those of the picture it was
    made from, which are a pixel off here }
  FImage.Proportional := True;
  TySizingByHandBegin;
  PaintAt(FImage, 37, 300);
  for i := 38 to 55 do
  begin
    PaintAt(FImage, i, 300);
    before := TyImagePicturesScaled;
    PaintAt(FImage, i, 300);
    AssertEquals(Format('%d wide, the second time', [i]), before, TyImagePicturesScaled);
  end;
end;

procedure TTyImageSizingTest.TestTheTimerRunsForADragOnly;

  function Runs: Boolean;
  var
    i: Integer;
  begin
    Result := False;
    for i := 0 to FImage.ComponentCount - 1 do
      if (FImage.Components[i] is TTimer) and TTimer(FImage.Components[i]).Enabled then Result := True;
  end;

begin
  PaintAt(FImage, 200, 150);
  AssertFalse('nothing to wait for', Runs);
  TySizingByHandBegin;
  PaintAt(FImage, 230, 170);
  PaintAt(FImage, 240, 175);
  AssertTrue('it waits for the end', Runs);
  FImage.Settle;
  AssertTrue('which has not come', Runs);
  TySizingByHandEnd;
  FImage.Settle;
  AssertFalse('it has', Runs);
end;

procedure TTyImageSizingTest.TestWithoutADragEverySizeIsFine;
begin
  PaintAt(FImage, 200, 150);
  CheckFresh('one', 200, 150, 0);
  PaintAt(FImage, 215, 160);
  CheckFresh('another', 215, 160, 0);
end;

procedure TTyImageSizingTest.TestAPictureThatIsNotSmoothedIsAsBefore;
var
  before: Integer;
  a, b: TBGRABitmap;
begin
  FImage.AntialiasingMode := amDontCare;
  before := TyImageOriginalsScaled;
  PaintAt(FImage, 210, 155);
  a := TBGRABitmap.Create(FTarget);
  TySizingByHandBegin;
  PaintAt(FImage, 200, 150);
  PaintAt(FImage, 210, 155);
  b := TBGRABitmap.Create(FTarget);
  try
    AssertTrue('the same in a drag', a.Equals(b));
    AssertEquals('no fine filter', before, TyImageOriginalsScaled);
  finally
    b.Free;
    a.Free;
  end;
end;

type
  TSplitForm = class(TForm)
  public
    Pane: TTyPanel;
    Bar: TSizingSplitter;
    constructor CreateNew(AOwner: TComponent; Num: Integer = 0); override;
  end;

constructor TSplitForm.CreateNew(AOwner: TComponent; Num: Integer);
begin
  inherited CreateNew(AOwner, Num);
  SetBounds(0, 0, 400, 300);
  Pane := TTyPanel.Create(Self);
  Pane.Parent := Self;
  Pane.Align := alLeft;
  Pane.Width := 100;
  Bar := TSizingSplitter.Create(Self);
  Bar.Parent := Self;
  Bar.Left := 100;
  Bar.Align := alLeft;
end;

procedure TTyImageSizingTest.TestASplitterThatResizesSaysSo;
var
  f: TSplitForm;
begin
  f := TSplitForm.CreateNew(nil);
  try
    f.Bar.Down(2, 10);
    AssertTrue('the button is down', TySizingByHand);
    f.Bar.Move(20, 10, [ssLeft]);
    AssertTrue('moving', TySizingByHand);
    f.Bar.Up(20, 10);
    AssertFalse('released', TySizingByHand);
    f.Bar.Down(2, 10);
    f.Bar.Move(30, 10, []);
    AssertFalse('released somewhere else', TySizingByHand);
  finally
    f.Free;
  end;
end;

procedure TTyImageSizingTest.TestASplitterThatOnlyShowsALineDoesNot;
var
  f: TSplitForm;
begin
  { nothing changes its size before the button is released, and then it does once }
  f := TSplitForm.CreateNew(nil);
  try
    f.Bar.ResizeStyle := rsNone;
    f.Bar.Down(2, 10);
    AssertFalse('nothing is resized', TySizingByHand);
    f.Bar.ResizeStyle := rsUpdate;    // changed in between: what was not begun is not ended
    TySizingByHandBegin;
    f.Bar.Up(20, 10);
    AssertTrue('someone else''s drag goes on', TySizingByHand);
  finally
    f.Free;
  end;
end;

procedure TTyImageSizingTest.TestASplitterThatLosesTheMouseStopsSayingSo;
var
  f: TSplitForm;
begin
  f := TSplitForm.CreateNew(nil);
  try
    f.Bar.Down(2, 10);
    f.Bar.LoseCapture;
    AssertFalse('the release may never come', TySizingByHand);
    TySizingByHandBegin;
    f.Bar.Up(20, 10);
    AssertTrue('and is not counted twice when it does', TySizingByHand);
  finally
    f.Free;
  end;
end;

procedure TTyImageSizingTest.TestASplitterFreedInADragStopsSayingSo;
var
  f: TSplitForm;
begin
  f := TSplitForm.CreateNew(nil);
  f.Bar.Down(2, 10);
  AssertTrue('the button is down', TySizingByHand);
  f.Free;
  AssertFalse('the splitter is gone', TySizingByHand);
end;

initialization
  RegisterTest(TTyImageSizingTest);
end.
