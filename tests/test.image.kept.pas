unit test.image.kept;
{$mode objfpc}{$H+}

{ #633: a TTyImage scales its picture once for a size and a look, and draws what it kept at the
  paints after that. What is drawn is held against what the control drew before it kept
  anything: the picture read, scaled and put on the layer, by the same BGRABitmap calls. }

interface

uses
  Classes, SysUtils, Types, Graphics, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Image;

type
  TTyKeptImage = class(TTyImage)
  public
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
  end;

  { No bitmap, and it does not say when it looks different, as a graphic with a clock of its own
    does not. Here every look is the next frame, red, then blue. }
  TClockGraphic = class(TGraphic)
  private
    FLooks: Integer;
  protected
    procedure AssignTo(Dest: TPersistent); override;
    procedure Draw(ACanvas: TCanvas; const Rect: TRect); override;
    function GetEmpty: Boolean; override;
    function GetHeight: Integer; override;
    function GetWidth: Integer; override;
    function GetTransparent: Boolean; override;
    procedure SetHeight(Value: Integer); override;
    procedure SetTransparent(Value: Boolean); override;
    procedure SetWidth(Value: Integer); override;
  public
    procedure Assign(Source: TPersistent); override;
    procedure LoadFromStream(Stream: TStream); override;
    procedure SaveToStream(Stream: TStream); override;
  end;

  TTyImageKeptTest = class(TTestCase)
  private
    FImage: TTyKeptImage;
    FTarget: TBitmap;
    { AWidth x AHeight, a different colour at every pixel; AAlpha: with holes and half tones }
    function MakePicture(AWidth, AHeight: Integer; AAlpha: Boolean): TBGRABitmap;
    procedure ShowPicture(AWidth, AHeight: Integer; AAlpha: Boolean);
    procedure Paint;
    function Usual(APicture: TBGRABitmap; const AFit: TRect): TBitmap;
    procedure CheckTarget(const AWhat: string; AWant: TBitmap);
    procedure Ground(ABitmap: TBitmap);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheSecondPaintScalesNothing;
    procedure TestBothPaintsShowWhatWasShownBefore;
    procedure TestAPictureLargerThanTheControlIsCut;
    procedure TestAnotherPictureIsRead;
    procedure TestAPictureDrawnUponIsRead;
    procedure TestPixelsWrittenBetweenUpdatesAreRead;
    procedure TestAnotherSizeIsScaled;
    procedure TestAnotherModeIsScaled;
    procedure TestAnotherPlaceIsNotMissed;
    procedure TestTheFrameBehindItIsStillPainted;
    procedure TestAClearedPictureIsGone;
    procedure TestAControlTooSmallToShowItIsNoError;
    procedure TestMoreOfItShowsInALargerControl;
    procedure TestAGraphicThatChangesByItselfIsReadAtEveryPaint;
  end;

implementation

uses
  Forms;

var
  WidgetSetReady: Boolean = False;

procedure NeedWidgetSet;
begin
  if WidgetSetReady then Exit;
  Forms.Application.Initialize;
  WidgetSetReady := True;
end;

procedure TClockGraphic.Assign(Source: TPersistent);
begin
  if not (Source is TClockGraphic) then inherited Assign(Source);
end;

procedure TClockGraphic.AssignTo(Dest: TPersistent);
begin
  if not (Dest is TBitmap) then
  begin
    inherited AssignTo(Dest);
    Exit;
  end;
  TBitmap(Dest).PixelFormat := pf24bit;
  TBitmap(Dest).SetSize(Width, Height);
  if Odd(FLooks) then TBitmap(Dest).Canvas.Brush.Color := clBlue
  else TBitmap(Dest).Canvas.Brush.Color := clRed;
  TBitmap(Dest).Canvas.FillRect(0, 0, Width, Height);
  Inc(FLooks);
end;

procedure TClockGraphic.Draw(ACanvas: TCanvas; const Rect: TRect);
begin
  ACanvas.FillRect(Rect);
end;

function TClockGraphic.GetEmpty: Boolean;
begin
  Result := False;
end;

function TClockGraphic.GetHeight: Integer;
begin
  Result := 40;
end;

function TClockGraphic.GetWidth: Integer;
begin
  Result := 60;
end;

function TClockGraphic.GetTransparent: Boolean;
begin
  Result := False;
end;

procedure TClockGraphic.SetHeight(Value: Integer);
begin
  if Value = 0 then ;
end;

procedure TClockGraphic.SetTransparent(Value: Boolean);
begin
  if Value then ;
end;

procedure TClockGraphic.SetWidth(Value: Integer);
begin
  if Value = 0 then ;
end;

procedure TClockGraphic.LoadFromStream(Stream: TStream);
begin
  if Stream = nil then ;
end;

procedure TClockGraphic.SaveToStream(Stream: TStream);
begin
  if Stream = nil then ;
end;

procedure TTyKeptImage.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  inherited RenderTo(ACanvas, ARect, APPI);
end;

procedure TTyImageKeptTest.Ground(ABitmap: TBitmap);
var
  x: Integer;
begin
  for x := 0 to ABitmap.Width - 1 do
  begin
    ABitmap.Canvas.Pen.Color := RGBToColor((x * 7) and 255, 90, (x * 3) and 255);
    ABitmap.Canvas.Line(x, 0, x, ABitmap.Height);
  end;
end;

procedure TTyImageKeptTest.SetUp;
begin
  NeedWidgetSet;
  FImage := TTyKeptImage.Create(nil);
  FImage.Transparent := True;
  FImage.Stretch := True;
  FImage.AntialiasingMode := amOn;
  FTarget := TBitmap.Create;
  FTarget.PixelFormat := pf24bit;
  FTarget.SetSize(120, 80);
end;

procedure TTyImageKeptTest.TearDown;
begin
  FreeAndNil(FImage);
  FreeAndNil(FTarget);
end;

function TTyImageKeptTest.MakePicture(AWidth, AHeight: Integer; AAlpha: Boolean): TBGRABitmap;
var
  x, y: Integer;
  c: TBGRAPixel;
begin
  Result := TBGRABitmap.Create(AWidth, AHeight);
  for y := 0 to AHeight - 1 do
    for x := 0 to AWidth - 1 do
    begin
      c := BGRA((x * 5) and 255, (y * 9) and 255, (x * y) and 255, 255);
      if AAlpha then c.alpha := ((x div 7 + y div 5) mod 4) * 85;
      if c.alpha = 0 then c := BGRAPixelTransparent;
      Result.SetPixel(x, y, c);
    end;
end;

procedure TTyImageKeptTest.ShowPicture(AWidth, AHeight: Integer; AAlpha: Boolean);
var
  bmp: TBGRABitmap;
  png: TMemoryStream;
begin
  bmp := MakePicture(AWidth, AHeight, AAlpha);
  png := TMemoryStream.Create;
  try
    bmp.SaveToStreamAsPng(png);
    png.Position := 0;
    FImage.Picture.LoadFromStreamWithFileExt(png, 'png');
  finally
    png.Free;
    bmp.Free;
  end;
end;

procedure TTyImageKeptTest.Paint;
begin
  Ground(FTarget);
  FImage.RenderTo(FTarget.Canvas, Rect(0, 0, FTarget.Width, FTarget.Height), 96);
end;

function TTyImageKeptTest.Usual(APicture: TBGRABitmap; const AFit: TRect): TBitmap;
var
  layer, scaled: TBGRABitmap;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf24bit;
  Result.SetSize(FTarget.Width, FTarget.Height);
  Ground(Result);
  layer := TBGRABitmap.Create(FTarget.Width, FTarget.Height);
  try
    if (AFit.Right - AFit.Left = APicture.Width) and (AFit.Bottom - AFit.Top = APicture.Height) then
      layer.PutImage(AFit.Left, AFit.Top, APicture, dmDrawWithTransparency)
    else if FImage.AntialiasingMode = amOn then
    begin
      APicture.ResampleFilter := rfLinear;
      scaled := APicture.Resample(AFit.Right - AFit.Left, AFit.Bottom - AFit.Top, rmFineResample) as TBGRABitmap;
      layer.PutImage(AFit.Left, AFit.Top, scaled, dmDrawWithTransparency);
      scaled.Free;
    end
    else
      layer.StretchPutImage(AFit, APicture, dmDrawWithTransparency);
    layer.Draw(Result.Canvas, 0, 0, False);
  finally
    layer.Free;
  end;
end;

procedure TTyImageKeptTest.CheckTarget(const AWhat: string; AWant: TBitmap);
var
  a, b: TBGRABitmap;
  i, n: Integer;
begin
  a := TBGRABitmap.Create(FTarget);
  b := TBGRABitmap.Create(AWant);
  try
    n := 0;
    for i := 0 to a.NbPixels - 1 do
      if PLongWord(a.Data + i)^ <> PLongWord(b.Data + i)^ then Inc(n);
    AssertEquals(AWhat + ': pixels that differ', 0, n);
  finally
    a.Free;
    b.Free;
    AWant.Free;
  end;
end;

procedure TTyImageKeptTest.TestTheSecondPaintScalesNothing;
var
  before: Integer;
begin
  ShowPicture(400, 300, False);
  before := TyImagePicturesScaled;
  Paint;
  AssertEquals('the first paint', before + 1, TyImagePicturesScaled);
  Paint;
  Paint;
  AssertEquals('the next two', before + 1, TyImagePicturesScaled);
end;

procedure TTyImageKeptTest.TestBothPaintsShowWhatWasShownBefore;
var
  mode: TAntialiasingMode;
  alpha: Boolean;
  look, pass: Integer;
  pic: TBGRABitmap;
  fit: TRect;
begin
  for mode := Low(TAntialiasingMode) to High(TAntialiasingMode) do
    for alpha := False to True do
      for look := 0 to 3 do
      begin
        FImage.AntialiasingMode := mode;
        FImage.Stretch := look > 0;
        FImage.Proportional := look > 1;
        FImage.Center := look = 3;
        ShowPicture(200, 90, alpha);
        pic := MakePicture(200, 90, alpha);
        try
          fit := TyImageFitRect(200, 90, FTarget.Width, FTarget.Height, look > 0, look > 1, look = 3);
          for pass := 1 to 2 do
          begin
            Paint;
            CheckTarget(Format('mode %d, alpha %s, look %d, paint %d', [Ord(mode), BoolToStr(alpha, True), look, pass]),
              Usual(pic, fit));
          end;
        finally
          pic.Free;
        end;
      end;
end;

procedure TTyImageKeptTest.TestAPictureLargerThanTheControlIsCut;
var
  pic: TBGRABitmap;
  pass: Integer;
begin
  { its own size, centred: it hangs over on all four sides }
  FImage.Stretch := False;
  FImage.Center := True;
  ShowPicture(301, 203, True);
  pic := MakePicture(301, 203, True);
  try
    for pass := 1 to 2 do
    begin
      Paint;
      CheckTarget(Format('paint %d', [pass]),
        Usual(pic, TyImageFitRect(301, 203, FTarget.Width, FTarget.Height, False, False, True)));
    end;
  finally
    pic.Free;
  end;
end;

procedure TTyImageKeptTest.TestAnotherPictureIsRead;
var
  pic: TBGRABitmap;
begin
  ShowPicture(200, 90, False);
  Paint;
  ShowPicture(200, 90, True);      { of the same size }
  Paint;
  pic := MakePicture(200, 90, True);
  try
    CheckTarget('the new picture', Usual(pic, Rect(0, 0, 120, 80)));
  finally
    pic.Free;
  end;
end;

procedure TTyImageKeptTest.TestAPictureDrawnUponIsRead;
begin
  FImage.Picture.Bitmap.PixelFormat := pf24bit;
  FImage.Picture.Bitmap.SetSize(60, 40);
  FImage.Picture.Bitmap.Canvas.Brush.Color := clRed;
  FImage.Picture.Bitmap.Canvas.FillRect(0, 0, 60, 40);
  Paint;
  AssertEquals('red', Integer(clRed), Integer(FTarget.Canvas.Pixels[60, 40]));
  FImage.Picture.Bitmap.Canvas.Brush.Color := clBlue;
  FImage.Picture.Bitmap.Canvas.FillRect(0, 0, 60, 40);
  Paint;
  AssertEquals('then blue', Integer(clBlue), Integer(FTarget.Canvas.Pixels[60, 40]));
end;

procedure TTyImageKeptTest.TestPixelsWrittenBetweenUpdatesAreRead;
var
  b: TBitmap;
  y: Integer;
begin
  b := FImage.Picture.Bitmap;
  b.PixelFormat := pf32bit;
  b.SetSize(60, 40);
  b.Canvas.Brush.Color := clRed;
  b.Canvas.FillRect(0, 0, 60, 40);
  FImage.AntialiasingMode := amDontCare;
  Paint;
  b.BeginUpdate;
  for y := 0 to 39 do FillDWord(b.ScanLine[y]^, 60, $FF00FF00);
  b.EndUpdate;
  Paint;
  AssertEquals('green', Integer(clLime), Integer(FTarget.Canvas.Pixels[60, 40]));
end;

procedure TTyImageKeptTest.TestAnotherSizeIsScaled;
var
  pic: TBGRABitmap;
  before: Integer;
begin
  ShowPicture(200, 90, False);
  Paint;
  before := TyImagePicturesScaled;
  FTarget.SetSize(90, 100);
  Paint;
  AssertEquals('scaled for it', before + 1, TyImagePicturesScaled);
  pic := MakePicture(200, 90, False);
  try
    CheckTarget('at the new size', Usual(pic, Rect(0, 0, 90, 100)));
  finally
    pic.Free;
  end;
end;

procedure TTyImageKeptTest.TestAnotherModeIsScaled;
var
  pic: TBGRABitmap;
begin
  ShowPicture(200, 90, False);
  Paint;
  FImage.AntialiasingMode := amOff;
  Paint;
  pic := MakePicture(200, 90, False);
  try
    CheckTarget('without antialiasing', Usual(pic, Rect(0, 0, 120, 80)));
  finally
    pic.Free;
  end;
end;

procedure TTyImageKeptTest.TestAnotherPlaceIsNotMissed;
var
  pic: TBGRABitmap;
begin
  { the same size of picture, elsewhere in the control }
  FImage.Proportional := True;
  FImage.Center := False;
  ShowPicture(100, 100, False);
  Paint;
  FImage.Center := True;
  Paint;
  pic := MakePicture(100, 100, False);
  try
    CheckTarget('centred', Usual(pic, TyImageFitRect(100, 100, 120, 80, True, True, True)));
  finally
    pic.Free;
  end;
end;

procedure TTyImageKeptTest.TestTheFrameBehindItIsStillPainted;
var
  pic: TBGRABitmap;
  surface: TColor;
  x, y, pass, holes, solids: Integer;
  c: TBGRAPixel;
begin
  { not transparent: the control's own surface shows through the holes of the picture }
  FImage.Transparent := False;
  FImage.Stretch := False;
  ShowPicture(4, 4, False);
  Paint;
  surface := FTarget.Canvas.Pixels[60, 40];
  ShowPicture(120, 80, True);
  pic := MakePicture(120, 80, True);
  try
    for pass := 1 to 2 do
    begin
      Paint;
      holes := 0;
      solids := 0;
      for y := 5 to 74 do
        for x := 5 to 114 do
        begin
          c := pic.GetPixel(x, y);
          if c.alpha = 0 then
          begin
            Inc(holes);
            AssertEquals(Format('paint %d, the hole at %d,%d', [pass, x, y]), Integer(surface),
              Integer(FTarget.Canvas.Pixels[x, y]));
          end
          else if c.alpha = 255 then
          begin
            Inc(solids);
            AssertEquals(Format('paint %d, the picture at %d,%d', [pass, x, y]),
              Integer(RGBToColor(c.red, c.green, c.blue)), Integer(FTarget.Canvas.Pixels[x, y]));
          end;
        end;
      AssertTrue('there were both', (holes > 500) and (solids > 500));
    end;
  finally
    pic.Free;
  end;
end;

procedure TTyImageKeptTest.TestMoreOfItShowsInALargerControl;
var
  pic: TBGRABitmap;
begin
  { at its own size from the top left corner: it goes where it went, and more of it shows }
  FImage.Stretch := False;
  ShowPicture(200, 90, False);
  FTarget.SetSize(50, 30);
  Paint;
  FTarget.SetSize(120, 80);
  Paint;
  pic := MakePicture(200, 90, False);
  try
    CheckTarget('all that fits', Usual(pic, Rect(0, 0, 200, 90)));
  finally
    pic.Free;
  end;
end;

procedure TTyImageKeptTest.TestAClearedPictureIsGone;
var
  want: TBitmap;
begin
  ShowPicture(200, 90, False);
  Paint;
  FImage.Picture.Clear;
  Paint;
  want := TBitmap.Create;
  want.PixelFormat := pf24bit;
  want.SetSize(120, 80);
  Ground(want);
  CheckTarget('nothing drawn', want);
end;

procedure TTyImageKeptTest.TestAControlTooSmallToShowItIsNoError;
begin
  { the picture stands outside of what there is of the control }
  FImage.Stretch := False;
  FImage.Center := True;
  FImage.KeepOriginXWhenClipped := False;
  ShowPicture(400, 1, False);
  FTarget.SetSize(1, 1);
  Paint;
  Paint;
  FTarget.SetSize(0, 0);
  FImage.RenderTo(FTarget.Canvas, Rect(0, 0, 0, 0), 96);
end;

procedure TTyImageKeptTest.TestAGraphicThatChangesByItselfIsReadAtEveryPaint;
var
  g: TClockGraphic;
begin
  g := TClockGraphic.Create;
  try
    FImage.Picture.Assign(g);
  finally
    g.Free;
  end;
  AssertTrue('the control holds the graphic', FImage.Picture.Graphic is TClockGraphic);
  Paint;
  AssertEquals('its first frame', Integer(clRed), Integer(FTarget.Canvas.Pixels[60, 40]));
  Paint;
  AssertEquals('its second', Integer(clBlue), Integer(FTarget.Canvas.Pixels[60, 40]));
end;

initialization
  RegisterTest(TTyImageKeptTest);
end.
