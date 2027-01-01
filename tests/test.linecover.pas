unit test.linecover;
{$mode objfpc}{$H+}

{ #701: a sparkline's line is stroked by TyStrokeLineCover. What it is held against is what
  TBGRACanvas2D strokes for the same points: the same picture, whatever the line does. }

interface

uses
  Classes, SysUtils, Types, Math, Graphics, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  BGRACanvas2D, tyControls.Types, tyControls.Controller, tyControls.LineCover, tyControls.Sparkline,
  tyControls.Chart, tyControls.Painter;

type
  TTyLineCoverTest = class(TTestCase)
  private
    FOurs, FBGRAs: TBGRABitmap;
    procedure Begin_(AW, AH: Integer; AGround: TBGRAPixel);
    procedure Both(const APoints: array of TPointF; AWidth: Single; AColor: TBGRAPixel;
      ALook: TTyLineLook = []);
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
    { #805: round corners and flat ends, a chart's line }
    procedure TestARoundCorneredWalkIsWhatBGRAStrokes;
    procedure TestRoundCornersOfEveryKind;
    procedure TestFlatEndsAndASinglePoint;
    procedure TestALargerScale;
    procedure TestAChartDrawsItsLinesWithIt;
    procedure TestASmoothLineOfAChart;
    procedure TestAChartsLineHasFlatEnds;
    procedure TestThePainterPassesTheLookAtAnyScale;
    procedure TestASparklineDrawsItsLineWithIt;
    { #825: a few rows at a time }
    procedure TestALargePictureIsWhatBGRAStrokes;
    procedure TestALineIsTheSameInOnePieceAndInMany;
    procedure TestALargePictureTakesNoMoreAtATime;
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

var
  { what TyLineCoverCells is when nobody has touched it }
  UsualCells: Integer;

procedure TTyLineCoverTest.TearDown;
begin
  TyLineCoverCells := UsualCells;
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

procedure TTyLineCoverTest.Both(const APoints: array of TPointF; AWidth: Single; AColor: TBGRAPixel;
  ALook: TTyLineLook);
var
  ctx: TBGRACanvas2D;
  i: Integer;
begin
  TyStrokeLineCover(FOurs, APoints, AWidth, AColor, ALook);
  ctx := FBGRAs.Canvas2D;
  ctx.lineWidth := AWidth;
  if not (llFlatEnds in ALook) then ctx.lineCap := 'round';
  if llRoundCorners in ALook then ctx.lineJoin := 'round';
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

procedure TTyLineCoverTest.TestARoundCorneredWalkIsWhatBGRAStrokes;
const
  SIZES: array[0..2, 0..1] of Integer = ((120, 32), (300, 60), (500, 140));
  COUNTS: array[0..4] of Integer = (2, 3, 20, 60, 200);
var
  s, c, seed: Integer;
  w: Single;
begin
  for s := 0 to High(SIZES) do
    for c := 0 to High(COUNTS) do
      for w in [1.0, 2.0, 3.0, 4.0, 6.0, 9.0] do
        for seed := 1 to 3 do
        begin
          { The line many times over itself: BGRA leaves a hole beside a flat end, and the two
            stretches that are remembered do not reach back far enough. That is a chart less than
            50 px across with 200 points in it, at 300 %. }
          if (w > 4) and (COUNTS[c] > 20) then Continue;
          Begin_(SIZES[s, 0], SIZES[s, 1], BGRAPixelTransparent);
          Both(Walk(COUNTS[c], SIZES[s, 0], SIZES[s, 1], 0.5, seed), w, BGRA(30, 90, 200), [llRoundCorners, llFlatEnds]);
          CheckAlike(Format('%d samples in %dx%d, %.0f wide, seed %d',
            [COUNTS[c], SIZES[s, 0], SIZES[s, 1], w, seed]));
        end;
end;

procedure TTyLineCoverTest.TestRoundCornersOfEveryKind;
var
  i: Integer;
  a: Double;
begin
  { one corner, by every angle to either side }
  for i := -17 to 17 do
  begin
    a := i * Pi / 36;
    Begin_(80, 80, BGRAWhite);
    Both([PointF(8, 40), PointF(40, 40), PointF(40 + 30 * Cos(a), 40 + 30 * Sin(a))], 7, BGRABlack, [llRoundCorners, llFlatEnds]);
    CheckAlike(Format('%d degrees', [i * 5]));
  end;
  Begin_(60, 60, BGRAWhite);
  Both([PointF(10, 50), PointF(28, 50), PointF(30, 20), PointF(30.8, 50), PointF(50, 50)], 4, BGRABlack, [llRoundCorners, llFlatEnds]);
  CheckAlike('a spike');
  AssertEquals('which is not longer than its sample and half the width', 255, Integer(FOurs.GetPixel(30, 16).red));
  Begin_(60, 60, BGRAWhite);
  Both([PointF(10, 50), PointF(30, 50), PointF(30, 20), PointF(30, 50), PointF(50, 50)], 4, BGRABlack, [llRoundCorners, llFlatEnds]);
  CheckAlike('back the way it came');
  Begin_(120, 40, BGRAPixelTransparent);
  Both(Walk(100, 120, 40, 0.9, 7), 3, BGRA(30, 90, 200, 100), [llRoundCorners, llFlatEnds]);
  CheckAlike('translucent, it covers itself once');
end;

procedure TTyLineCoverTest.TestFlatEndsAndASinglePoint;
begin
  Begin_(60, 40, BGRAWhite);
  Both([PointF(10, 20), PointF(50, 20)], 8, BGRABlack, [llRoundCorners, llFlatEnds]);
  CheckAlike('level');
  AssertEquals('nothing beyond the end', 255, Integer(FOurs.GetPixel(51, 20).red));
  AssertEquals(0, Integer(FOurs.GetPixel(48, 20).red));
  Begin_(60, 40, BGRAWhite);
  Both([PointF(10, 30), PointF(50, 10)], 8, BGRABlack, [llRoundCorners, llFlatEnds]);
  CheckAlike('slanted');
  Begin_(120, 32, BGRAPixelTransparent);
  Both(Walk(30, 120, 32, 0.7, 9), 3, BGRABlack, [llFlatEnds]);
  CheckAlike('flat ends and pointed corners');
  Begin_(40, 40, BGRAPixelTransparent);
  Both([PointF(20, 20)], 8, BGRABlack, [llRoundCorners, llFlatEnds]);
  AssertEquals('one point has no line', Drawn(FBGRAs), Drawn(FOurs));
end;

procedure TTyLineCoverTest.TestALargerScale;
begin
  Begin_(600, 280, BGRAPixelTransparent);
  Both(Walk(200, 600, 280, 0.6, 11), 4, BGRA(200, 60, 40), [llRoundCorners, llFlatEnds]);
  CheckAlike('200 samples in 600x280');
end;

type
  TPictureChart = class(TTyChart)
  public
    function Picture: TBGRABitmap;
  end;

function TPictureChart.Picture: TBGRABitmap;
var
  st: TMemoryStream;
begin
  st := TMemoryStream.Create;
  try
    SaveToStream(st, ifPng, 400, 200);
    st.Position := 0;
    Result := TBGRABitmap.Create(st);
  finally
    st.Free;
  end;
end;

{ a chart of one line, without anything beside it }
function LineChart(AOptions: TTyChartSeriesOptions; const AValues: string): TPictureChart;
begin
  Result := TPictureChart.Create(nil);
  Result.ChartType := ctLine;
  Result.ShowGrid := False;
  Result.ShowLegend := False;
  with Result.Series.Add do
  begin
    Values := AValues;
    Options := AOptions + [csoHideMarkers];
    Color := clRed;
  end;
end;

{ the rows of column AX a red line is in; where it is in none, -1 }
function RedIn(ABmp: TBGRABitmap; AX: Integer; out ATop, ABottom: Integer): Boolean;
var
  y: Integer;
  c: TBGRAPixel;
begin
  ATop := -1;
  ABottom := -1;
  for y := 0 to ABmp.Height - 1 do
  begin
    c := ABmp.GetPixel(AX, y);
    if (c.red > 200) and (c.green < 110) and (c.blue < 110) then
    begin
      if ATop < 0 then ATop := y;
      ABottom := y;
    end;
  end;
  Result := ATop >= 0;
end;

procedure TTyLineCoverTest.TestAChartDrawsItsLinesWithIt;
const
  KINDS: array[0..3] of TTyChartSeriesOptions = ([], [csoSmooth], [csoGradient], [csoSmooth, csoGradient]);
var
  c: TPictureChart;
  b: TBGRABitmap;
  k, before: Integer;
begin
  for k := 0 to High(KINDS) do
  begin
    c := LineChart(KINDS[k], '1,5,2,8,3,9,4');
    b := nil;
    try
      c.Series.Add.Values := '2,2,3,1,5,5,1';
      c.Series.Items[1].Options := KINDS[k];
      before := TyLineCoversLaid;
      b := c.Picture;
      AssertEquals(Format('kind %d: both lines', [k]), before + 2, TyLineCoversLaid);
    finally
      b.Free;
      c.Free;
    end;
  end;
end;

procedure TTyLineCoverTest.TestASmoothLineOfAChart;
var
  c: TPictureChart;
  b, s: TBGRABitmap;
  x, first, last, t, d, t2, d2, x2: Integer;
begin
  { from the bottom to the top in two samples: level at either end, and half way up half way
    across, where a straight line is as well }
  c := LineChart([csoSmooth], '0,10');
  b := nil;
  s := nil;
  try
    b := c.Picture;
    c.Series.Items[0].Options := [csoHideMarkers];
    s := c.Picture;
    first := 0;
    while not RedIn(b, first, t, d) do Inc(first);
    last := b.Width - 1;
    while not RedIn(b, last, t2, d2) do Dec(last);
    AssertTrue('it goes up', d2 < t);
    x := (first + last) div 2;
    AssertTrue(RedIn(b, x, t, d) and RedIn(s, x, t2, d2));
    AssertTrue(Format('the middle at %d to %d, straight %d to %d', [t, d, t2, d2]),
      Abs((t + d) - (t2 + d2)) <= 4);
    x2 := first + (last - first) div 8;
    AssertTrue(RedIn(b, x2, t, d) and RedIn(s, x2, t2, d2));
    AssertTrue('at an eighth it has hardly left the bottom', t > d2 + 5);
    x2 := last - (last - first) div 8;
    AssertTrue(RedIn(b, x2, t, d) and RedIn(s, x2, t2, d2));
    AssertTrue('and is nearly there at seven', d < t2 - 5);
  finally
    s.Free;
    b.Free;
    c.Free;
  end;
end;

procedure TTyLineCoverTest.TestAChartsLineHasFlatEnds;
var
  c: TPictureChart;
  b: TBGRABitmap;
  first, last, t, d, t2, d2: Integer;
begin
  c := LineChart([], '5,5,5');
  b := nil;
  try
    c.Font.PixelsPerInch := 288;       { six pixels wide }
    b := c.Picture;
    first := 0;
    while not RedIn(b, first, t, d) do Inc(first);
    last := b.Width - 1;
    while not RedIn(b, last, t2, d2) do Dec(last);
    AssertTrue('setup: a line across', last > first + 50);
    AssertEquals('as high at its beginning', 6, d - t + 1);
    AssertEquals('and at its end as anywhere', 6, d2 - t2 + 1);
  finally
    b.Free;
    c.Free;
  end;
end;

procedure TTyLineCoverTest.TestThePainterPassesTheLookAtAnyScale;
var
  p: TTyPainter;
  bmp: Graphics.TBitmap;
  sc: TTyCanvasScale;
  k: Integer;
begin
  bmp := Graphics.TBitmap.Create;
  p := TTyPainter.Create;
  try
    bmp.SetSize(60, 30);
    for k := 1 to 2 do
    begin
      sc := Default(TTyCanvasScale);
      sc.Scale := k;
      p.BeginPaintScaled(bmp.Canvas, Rect(0, 0, 60, 30), 96, sc);
      try
        p.StrokeSamples([PointF(10, 15), PointF(40, 15)], 10, BGRABlack, [llFlatEnds]);
        AssertEquals('on the line', 255, Integer(p.Bitmap.GetPixel(39 * k, 15 * k).alpha));
        AssertEquals('five wide to this side', 255, Integer(p.Bitmap.GetPixel(20 * k, 11 * k).alpha));
        AssertEquals('and no more', 0, Integer(p.Bitmap.GetPixel(20 * k, 8 * k).alpha));
        AssertEquals('nothing past a flat end', 0, Integer(p.Bitmap.GetPixel(42 * k, 15 * k).alpha));
        p.StrokeSamples([PointF(10, 15), PointF(40, 15)], 10, BGRABlack);
        AssertEquals('but past a round one', 255, Integer(p.Bitmap.GetPixel(42 * k, 15 * k).alpha));
      finally
        p.EndPaint;
      end;
    end;
  finally
    p.Free;
    bmp.Free;
  end;
end;

{ higher than what is drawn at a time, so the line crosses from one piece into the next }
procedure TTyLineCoverTest.TestALargePictureIsWhatBGRAStrokes;
const
  LOOKS: array[0..2] of TTyLineLook = ([], [llFlatEnds], [llRoundCorners, llFlatEnds]);
  COUNTS: array[0..3] of Integer = (2, 4, 12, 60);
var
  k, c: Integer;
  w: Single;
begin
  for k := 0 to High(LOOKS) do
    for c := 0 to High(COUNTS) do
      for w in [2.0, 5.0] do
      begin
        Begin_(900, 500, BGRAPixelTransparent);
        Both(Walk(COUNTS[c], 900, 500, 2, 11 + c), w, BGRA(30, 90, 200), LOOKS[k]);
        CheckAlike(Format('look %d, %d samples, %.0f wide', [k, COUNTS[c], w]));
      end;
end;

{ Corners, ends and steep runs that lie across the seam between two pieces }
procedure TTyLineCoverTest.TestALineIsTheSameInOnePieceAndInMany;
const
  LOOKS: array[0..3] of TTyLineLook = ([], [llRoundCorners], [llFlatEnds], [llRoundCorners, llFlatEnds]);
  WIDTHS: array[0..3] of Single = (1, 2, 3.3, 14);
var
  k, kind, i, far, count: Integer;
  w: Single;
  pts: TPoints;
begin
  for k := 0 to High(LOOKS) do
    for w in WIDTHS do
      for kind := 0 to 4 do
      begin
        case kind of
          0: pts := Walk(9, 200, 120, 2, 3);
          1: pts := Walk(70, 200, 120, 2, 4);
          2: begin      { spikes: their corners reach far past the points }
               SetLength(pts, 12);
               for i := 0 to High(pts) do pts[i] := PointF(20 + i * 4, 60 + 20 * (1 - 2 * (i mod 2)));
             end;
          3: pts := TPoints.Create(PointF(40, 30), PointF(40, 90), PointF(40, 31.5), PointF(150, 31.5),
               PointF(150, 32), PointF(150.5, 90));
          4: pts := TPoints.Create(PointF(100, 56));
        end;
        Begin_(200, 120, BGRAWhite);
        FOurs.ClipRect := Rect(3, 5, 190, 111);
        FBGRAs.ClipRect := FOurs.ClipRect;
        TyLineCoverCells := MaxInt;
        TyStrokeLineCover(FBGRAs, pts, w, BGRA(200, 30, 30, 180), LOOKS[k]);
        TyLineCoverCells := 0;
        TyLineCoverMost := 0;
        TyStrokeLineCover(FOurs, pts, w, BGRA(200, 30, 30, 180), LOOKS[k]);
        AssertTrue('setup: in pieces', TyLineCoverMost <= 8 * 200);
        far := Farthest(0, count);
        AssertTrue(Format('look %d, %.1f wide, kind %d: %d pixels differ, by up to %d',
          [k, w, kind, count, far]), far <= 1);
      end;
end;

{ A chart of 1600 x 800 with four points in a line took five times as long as BGRA does: nearly all
  of it went into the memory for a picture of that size. }
procedure TTyLineCoverTest.TestALargePictureTakesNoMoreAtATime;
begin
  Begin_(1600, 800, BGRAWhite);
  TyLineCoverMost := 0;
  TyStrokeLineCover(FOurs, [PointF(5, 5), PointF(800, 790), PointF(1595, 10)], 2, BGRABlack);
  AssertTrue('drawn', TyLineCoverMost > 0);
  AssertTrue(Format('%d pixels at a time', [TyLineCoverMost]), TyLineCoverMost <= 32768);
  { and of a line in a few rows, no others }
  TyLineCoverCells := MaxInt;
  TyLineCoverMost := 0;
  TyStrokeLineCover(FOurs, [PointF(5, 400), PointF(1595, 404)], 2, BGRABlack,
    [llRoundCorners, llFlatEnds]);
  AssertTrue(Format('%d pixels for a flat line', [TyLineCoverMost]),
    (TyLineCoverMost > 0) and (TyLineCoverMost <= 1600 * 12));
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
  UsualCells := TyLineCoverCells;
  RegisterTest(TTyLineCoverTest);
end.
