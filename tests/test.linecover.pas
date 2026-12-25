unit test.linecover;
{$mode objfpc}{$H+}

{ #701: a sparkline's line is stroked by TyStrokeLineCover. What it is held against is what
  TBGRACanvas2D strokes for the same points: the same picture, whatever the line does. }

interface

uses
  Classes, SysUtils, Types, Math, Graphics, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  BGRACanvas2D, tyControls.Types, tyControls.Controller, tyControls.LineCover, tyControls.Sparkline;

type
  TTyLineCoverTest = class(TTestCase)
  private
    FOurs, FBGRAs: TBGRABitmap;
    procedure Begin_(AW, AH: Integer; AGround: TBGRAPixel);
    procedure Both(const APoints: array of TPointF; AWidth: Single; AColor: TBGRAPixel);
    { the largest difference in any channel, and how many pixels are more than AStep apart }
    function Farthest(AStep: Integer; out ACount: Integer): Integer;
    procedure CheckAlike(const AWhat: string);
    function Drawn(ABmp: TBGRABitmap): Integer;
  protected
    procedure TearDown; override;
  published
    procedure TestAWalkIsWhatBGRAStrokes;
    procedure TestAZigzagIsWhatBGRAStrokes;
    procedure TestSlopesAndFlatRunsAreWhatBGRAStrokes;
    procedure TestSpikesAreCutOffWhereBGRACutsThem;
    procedure TestPointsOnTopOfEachOther;
    procedure TestOnePointIsARoundDot;
    procedure TestATranslucentLineCoversItselfOnce;
    procedure TestItKeepsToTheClipRect;
    procedure TestNothingToDraw;
    procedure TestASparklineDrawsItsLineWithIt;
  end;

implementation

type
  TPoints = array of TPointF;
  TPaintedSparkline = class(TTySparkline)
  public
    procedure PaintOn(ACanvas: TCanvas);
  end;

procedure TPaintedSparkline.PaintOn(ACanvas: TCanvas);
begin
  Canvas.Handle := ACanvas.Handle;
  try
    Paint;
  finally
    Canvas.Handle := 0;
  end;
end;

{ ACount samples across AW x AH with a margin; AJump: how far the next may be, of the height }
function Walk(ACount, AW, AH: Integer; AJump: Double; ASeed: Integer): TPoints;
var
  i: Integer;
  v: Double;
begin
  RandSeed := ASeed;
  SetLength(Result, ACount);
  v := 0.5;
  for i := 0 to ACount - 1 do
  begin
    Result[i] := PointF(4 + (AW - 8) * (i / (ACount - 1)), 4 + (AH - 8) * (1 - v));
    v := EnsureRange(v + (Random - 0.5) * AJump, Double(0), Double(1));
  end;
end;

procedure TTyLineCoverTest.TearDown;
begin
  FreeAndNil(FOurs);
  FreeAndNil(FBGRAs);
end;

procedure TTyLineCoverTest.Begin_(AW, AH: Integer; AGround: TBGRAPixel);
begin
  FreeAndNil(FOurs);
  FreeAndNil(FBGRAs);
  FOurs := TBGRABitmap.Create(AW, AH, AGround);
  FBGRAs := TBGRABitmap.Create(AW, AH, AGround);
end;

procedure TTyLineCoverTest.Both(const APoints: array of TPointF; AWidth: Single; AColor: TBGRAPixel);
var
  ctx: TBGRACanvas2D;
  i: Integer;
begin
  TyStrokeLineCover(FOurs, APoints, AWidth, AColor);
  ctx := FBGRAs.Canvas2D;
  ctx.lineWidth := AWidth;
  ctx.lineCap := 'round';
  ctx.strokeStyle(AColor);
  ctx.beginPath;
  for i := 0 to High(APoints) do
    if i = 0 then ctx.moveTo(APoints[i].x, APoints[i].y)
    else ctx.lineTo(APoints[i].x, APoints[i].y);
  ctx.stroke;
end;

function TTyLineCoverTest.Farthest(AStep: Integer; out ACount: Integer): Integer;
var
  i, d: Integer;
  a, b: PBGRAPixel;
begin
  Result := 0;
  ACount := 0;
  a := FOurs.Data;
  b := FBGRAs.Data;
  for i := 1 to FOurs.NbPixels do
  begin
    d := Abs(a^.alpha - b^.alpha);
    if (a^.alpha <> 0) and (b^.alpha <> 0) and (a^.alpha = 255) then
      d := Max(d, Max(Abs(a^.red - b^.red), Max(Abs(a^.green - b^.green), Abs(a^.blue - b^.blue))));
    if d > AStep then Inc(ACount);
    Result := Max(Result, d);
    Inc(a);
    Inc(b);
  end;
end;

function TTyLineCoverTest.Drawn(ABmp: TBGRABitmap): Integer;
var
  i: Integer;
  p: PBGRAPixel;
begin
  Result := 0;
  p := ABmp.Data;
  for i := 1 to ABmp.NbPixels do
  begin
    if p^.alpha <> 0 then Inc(Result);
    Inc(p);
  end;
end;

{ BGRA takes a row nothing bends in as one trapezoid, and sixteen scan lines otherwise; here it is
  always the sixteen. That is a few steps at the edge of a steep line. A pixel in a thousand may be
  further off: where the line is so dense that it fills one gap from three sides. }
procedure TTyLineCoverTest.CheckAlike(const AWhat: string);
var
  far, count: Integer;
begin
  AssertTrue(AWhat + ': something was drawn', Drawn(FBGRAs) > 0);
  far := Farthest(8, count);
  AssertTrue(Format('%s: %d pixels differ, by up to %d', [AWhat, count, far]),
    (count * 1000 <= FOurs.NbPixels) and (far <= 40));
end;

procedure TTyLineCoverTest.TestAWalkIsWhatBGRAStrokes;
const
  SIZES: array[0..2, 0..1] of Integer = ((120, 32), (300, 60), (500, 140));
  COUNTS: array[0..4] of Integer = (2, 3, 20, 60, 200);
var
  s, c, seed: Integer;
  w: Single;
begin
  for s := 0 to High(SIZES) do
    for c := 0 to High(COUNTS) do
      for w in [1.0, 2.0, 3.0, 4.0] do
        for seed := 1 to 3 do
        begin
          Begin_(SIZES[s, 0], SIZES[s, 1], BGRAPixelTransparent);
          Both(Walk(COUNTS[c], SIZES[s, 0], SIZES[s, 1], 0.5, seed), w, BGRA(30, 90, 200));
          CheckAlike(Format('%d samples in %dx%d, %.0f wide, seed %d',
            [COUNTS[c], SIZES[s, 0], SIZES[s, 1], w, seed]));
        end;
end;

procedure TTyLineCoverTest.TestAZigzagIsWhatBGRAStrokes;
var
  p: TPoints;
  i: Integer;
begin
  SetLength(p, 40);
  for i := 0 to High(p) do
    p[i] := PointF(4 + 112 * i / High(p), 4 + 24 * (i mod 2));
  Begin_(120, 32, BGRAWhite);
  Both(p, 2, BGRA(30, 90, 200));
  CheckAlike('from the bottom to the top and back');
end;

procedure TTyLineCoverTest.TestSlopesAndFlatRunsAreWhatBGRAStrokes;
begin
  Begin_(100, 40, BGRAWhite);
  Both([PointF(5, 20.3), PointF(95, 20.3)], 2, BGRABlack);
  CheckAlike('level');
  Begin_(100, 40, BGRAWhite);
  Both([PointF(5, 20), PointF(50, 20.7), PointF(95, 20)], 2, BGRABlack);
  CheckAlike('nearly level');
  Begin_(100, 40, BGRAWhite);
  Both([PointF(5, 5), PointF(30, 5), PointF(30, 35), PointF(60, 35), PointF(60.5, 6), PointF(95, 6)],
    3, BGRABlack);
  CheckAlike('steps');
  Begin_(100, 40, BGRAWhite);
  Both([PointF(5, 5), PointF(20, 10), PointF(50, 20), PointF(95, 35)], 2, BGRABlack);
  CheckAlike('straight on');
end;

{ A corner so sharp that its point would be longer than ten times half the width, and one that goes
  back the way it came. }
procedure TTyLineCoverTest.TestSpikesAreCutOffWhereBGRACutsThem;
begin
  Begin_(60, 60, BGRAWhite);
  Both([PointF(10, 50), PointF(28, 50), PointF(30, 20), PointF(30.8, 50), PointF(50, 50)], 2, BGRABlack);
  CheckAlike('sharp');
  AssertTrue('the point goes on past the sample', FOurs.GetPixel(30, 12).red < 200);
  AssertEquals('but not for ever', 255, Integer(FOurs.GetPixel(30, 8).red));
  Begin_(60, 60, BGRAWhite);
  Both([PointF(10, 50), PointF(30, 50), PointF(30.02, 20), PointF(30.04, 50), PointF(50, 50)], 2,
    BGRABlack);
  CheckAlike('nearly back the way it came');
  Begin_(60, 60, BGRAWhite);
  Both([PointF(10, 50), PointF(30, 50), PointF(30, 20), PointF(30, 50), PointF(50, 50)], 2, BGRABlack);
  CheckAlike('back the way it came');
  Begin_(60, 60, BGRAWhite);
  Both([PointF(10, 10), PointF(30, 40), PointF(31.2, 10), PointF(50, 10)], 3, BGRABlack);
  CheckAlike('sharp, downwards');
end;

procedure TTyLineCoverTest.TestPointsOnTopOfEachOther;
begin
  Begin_(60, 40, BGRAWhite);
  Both([PointF(10, 30), PointF(10, 30), PointF(30, 10), PointF(30.001, 10.001), PointF(50, 30),
    PointF(50, 30)], 2, BGRABlack);
  CheckAlike('twice the same');
end;

procedure TTyLineCoverTest.TestOnePointIsARoundDot;
var
  far, count: Integer;
begin
  Begin_(40, 40, BGRAWhite);
  Both([PointF(20, 20)], 8, BGRABlack);
  AssertEquals('black in the middle', 0, Integer(FOurs.GetPixel(20, 20).red));
  AssertEquals('white outside', 255, Integer(FOurs.GetPixel(25, 20).red));
  { BGRA has a true circle here, and the few corners of its caps at the ends of a line }
  far := Farthest(48, count);
  AssertTrue(Format('%d pixels differ, by up to %d', [count, far]), count = 0);
end;

procedure TTyLineCoverTest.TestATranslucentLineCoversItselfOnce;
var
  i: Integer;
  most: Byte;
  p: PBGRAPixel;
begin
  Begin_(120, 32, BGRAPixelTransparent);
  Both(Walk(200, 120, 32, 0.5, 5), 2, BGRA(30, 90, 200, 100));
  CheckAlike('at 100 of 255');
  most := 0;
  p := FOurs.Data;
  for i := 1 to FOurs.NbPixels do
  begin
    most := Max(most, p^.alpha);
    Inc(p);
  end;
  AssertEquals('nowhere more than the colour has', 100, Integer(most));
end;

procedure TTyLineCoverTest.TestItKeepsToTheClipRect;
var
  whole: TBGRABitmap;
  x, y: Integer;
  clip: TRect;
begin
  Begin_(120, 32, BGRAPixelTransparent);
  Both(Walk(60, 120, 32, 0.5, 4), 2, BGRABlack);
  whole := FOurs.Duplicate;
  try
    clip := Rect(33, 9, 71, 22);
    Begin_(120, 32, BGRAPixelTransparent);
    FOurs.ClipRect := clip;
    Both(Walk(60, 120, 32, 0.5, 4), 2, BGRABlack);
    for y := 0 to 31 do
      for x := 0 to 119 do
        if PtInRect(clip, Point(x, y)) then
          AssertTrue(Format('the same at %d,%d', [x, y]),
            Abs(whole.GetPixel(x, y).alpha - FOurs.GetPixel(x, y).alpha) <= 1)
        else
          AssertEquals(Format('nothing at %d,%d', [x, y]), 0, Integer(FOurs.GetPixel(x, y).alpha));
    FOurs.ClipRect := Rect(50, 10, 50, 20);
    TyStrokeLineCover(FOurs, [PointF(0, 15), PointF(120, 15)], 4, BGRABlack);
    AssertEquals('an empty clip', 0, Integer(FOurs.GetPixel(20, 15).alpha));
  finally
    whole.Free;
  end;
end;

procedure TTyLineCoverTest.TestNothingToDraw;
begin
  Begin_(20, 20, BGRAPixelTransparent);
  TyStrokeLineCover(FOurs, [], 2, BGRABlack);
  TyStrokeLineCover(FOurs, [PointF(2, 2), PointF(18, 18)], 0, BGRABlack);
  TyStrokeLineCover(FOurs, [PointF(2, 2), PointF(18, 18)], 2, BGRAPixelTransparent);
  TyStrokeLineCover(FOurs, [PointF(2, 60), PointF(18, 80)], 2, BGRABlack);
  AssertEquals('no points, no width, no colour, not on it', 0, Drawn(FOurs));
end;

procedure TTyLineCoverTest.TestASparklineDrawsItsLineWithIt;
var
  s: TPaintedSparkline;
  bmp: Graphics.TBitmap;
  before, x, y: Integer;
  line: TColor;
begin
  s := TPaintedSparkline.Create(nil);
  bmp := Graphics.TBitmap.Create;
  try
    s.SetBounds(0, 0, 120, 36);
    bmp.SetSize(120, 36);
    s.ShowLast := False;
    s.SetValues([1, 5, 2, 8, 3, 9, 4]);
    before := TyLineCoversLaid;
    s.PaintOn(bmp.Canvas);
    AssertEquals('one line', before + 1, TyLineCoversLaid);
    s.SetValues([5]);
    s.PaintOn(bmp.Canvas);
    AssertEquals('one sample is a line too', before + 2, TyLineCoversLaid);
    line := TyColorToLCL(TyDefaultController.Model.ResolveStyle('TySparklineFill', '', [])
      .Background.Color);
    for x in [6, 60, 113] do
    begin
      for y := 17 to 18 do
        AssertEquals(Format('level, from side to side and two wide: %d,%d', [x, y]), Integer(line),
          Integer(ColorToRGB(bmp.Canvas.Pixels[x, y])));
      AssertTrue('no wider', ColorToRGB(bmp.Canvas.Pixels[x, 16]) <> line);
    end;
    s.Style := ssBar;
    s.PaintOn(bmp.Canvas);
    AssertEquals('bars are not', before + 2, TyLineCoversLaid);
  finally
    bmp.Free;
    s.Free;
  end;
end;

initialization
  RegisterTest(TTyLineCoverTest);
end.
