unit test.linecover;
{$mode objfpc}{$H+}

{ #805: the lines of a chart are stroked by TyStrokeLineCover. What it is held against is what
  TBGRACanvas2D strokes for the same points: the same picture, whatever the line does. }

interface

uses
  Classes, SysUtils, Types, Math, Graphics, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  BGRACanvas2D, tyControls.Types, tyControls.Painter, tyControls.LineCover, tyControls.Chart;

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
    procedure TestCornersOfEveryKind;
    procedure TestSlopesAndFlatRunsAreWhatBGRAStrokes;
    procedure TestPointsOnTopOfEachOther;
    procedure TestFlatEndsAndASinglePoint;
    procedure TestALargerScale;
    procedure TestATranslucentLineCoversItselfOnce;
    procedure TestItKeepsToTheClipRect;
    procedure TestNothingToDraw;
    procedure TestAChartDrawsItsLongLinesWithIt;
    procedure TestThePainterMapsItAtAnyScale;
    procedure TestACornerIsRoundWhoeverDrawsIt;
  end;

implementation

type
  TPoints = array of TPointF;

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
  ctx.lineJoin := 'round';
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
      for w in [1.0, 2.0, 3.0, 4.0, 6.0, 9.0] do
        for seed := 1 to 3 do
        begin
          { The line many times over itself: BGRA leaves a hole beside a flat end, and the two
            stretches that are remembered do not reach back far enough. That is a chart less than
            50 px across with 200 points in it, at 300 %. }
          if (w > 4) and (COUNTS[c] > 20) then Continue;
          Begin_(SIZES[s, 0], SIZES[s, 1], BGRAPixelTransparent);
          Both(Walk(COUNTS[c], SIZES[s, 0], SIZES[s, 1], 0.5, seed), w, BGRA(30, 90, 200));
          CheckAlike(Format('%d samples in %dx%d, %.0f wide, seed %d',
            [COUNTS[c], SIZES[s, 0], SIZES[s, 1], w, seed]));
        end;
end;

procedure TTyLineCoverTest.TestCornersOfEveryKind;
var
  i: Integer;
  a: Double;
begin
  { one corner, by every angle to either side }
  for i := -17 to 17 do
  begin
    a := i * Pi / 36;
    Begin_(80, 80, BGRAWhite);
    Both([PointF(8, 40), PointF(40, 40), PointF(40 + 30 * Cos(a), 40 + 30 * Sin(a))], 7, BGRABlack);
    CheckAlike(Format('%d degrees', [i * 5]));
  end;
  Begin_(60, 60, BGRAWhite);
  Both([PointF(10, 50), PointF(28, 50), PointF(30, 20), PointF(30.8, 50), PointF(50, 50)], 4, BGRABlack);
  CheckAlike('a spike');
  AssertEquals('which is not longer than its sample and half the width', 255, Integer(FOurs.GetPixel(30, 16).red));
  Begin_(60, 60, BGRAWhite);
  Both([PointF(10, 50), PointF(30, 50), PointF(30, 20), PointF(30, 50), PointF(50, 50)], 4, BGRABlack);
  CheckAlike('back the way it came');
  Begin_(120, 40, BGRAPixelTransparent);
  Both(Walk(100, 120, 40, 0.9, 7), 3, BGRA(30, 90, 200, 100));
  CheckAlike('translucent, it covers itself once');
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

procedure TTyLineCoverTest.TestPointsOnTopOfEachOther;
begin
  Begin_(60, 40, BGRAWhite);
  Both([PointF(10, 30), PointF(10, 30), PointF(30, 10), PointF(30.001, 10.001), PointF(50, 30),
    PointF(50, 30)], 2, BGRABlack);
  CheckAlike('twice the same');
end;

procedure TTyLineCoverTest.TestFlatEndsAndASinglePoint;
begin
  Begin_(60, 40, BGRAWhite);
  Both([PointF(10, 20), PointF(50, 20)], 8, BGRABlack);
  CheckAlike('level');
  AssertEquals('nothing beyond the end', 255, Integer(FOurs.GetPixel(51, 20).red));
  AssertEquals(0, Integer(FOurs.GetPixel(48, 20).red));
  Begin_(60, 40, BGRAWhite);
  Both([PointF(10, 30), PointF(50, 10)], 8, BGRABlack);
  CheckAlike('slanted');
  Begin_(40, 40, BGRAPixelTransparent);
  Both([PointF(20, 20)], 8, BGRABlack);
  AssertEquals('one point has no line', Drawn(FBGRAs), Drawn(FOurs));
end;

procedure TTyLineCoverTest.TestALargerScale;
begin
  Begin_(600, 280, BGRAPixelTransparent);
  Both(Walk(200, 600, 280, 0.6, 11), 4, BGRA(200, 60, 40));
  CheckAlike('200 samples in 600x280');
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

{ how many of a chart's two lines TyStrokeLineCover drew, and the red pixels of the level one }
function LinesOfAChart(APoints, AW, AH: Integer; out ARed: Integer): Integer;
var
  c: TTyChart;
  st: TMemoryStream;
  b: TBGRABitmap;
  level, zigzag: string;
  i, x, y: Integer;
  p: TBGRAPixel;
begin
  c := TTyChart.Create(nil);
  st := TMemoryStream.Create;
  b := nil;
  try
    c.ChartType := ctLine;
    c.ShowGrid := False;
    c.ShowLegend := False;
    level := '';
    zigzag := '';
    for i := 1 to APoints do
    begin
      level := level + '11,';
      zigzag := zigzag + IntToStr(1 + 8 * (i mod 2)) + ',';
    end;
    with c.Series.Add do
    begin
      Values := level;
      Color := clRed;
    end;
    with c.Series.Add do
    begin
      Values := zigzag;
      Color := clBlue;
    end;
    Result := TyLineCoversLaid;
    c.SaveToStream(st, ifPng, AW, AH);
    Result := TyLineCoversLaid - Result;
    st.Position := 0;
    b := TBGRABitmap.Create(st);
    ARed := 0;
    for x := 0 to b.Width - 1 do
      for y := 0 to b.Height - 1 do
      begin
        p := b.GetPixel(x, y);
        if (p.red > 200) and (p.green < 60) and (p.blue < 60) then Inc(ARed);
      end;
  finally
    b.Free;
    st.Free;
    c.Free;
  end;
end;

{ It pays for the area, BGRA for how far a line goes up and down: a chart of a few points took twice
  as long with it. }
procedure TTyLineCoverTest.TestAChartDrawsItsLongLinesWithIt;
var
  red: Integer;
begin
  AssertEquals('five points: neither', 0, LinesOfAChart(5, 800, 400, red));
  AssertTrue(Format('%d px of a level line', [red]), red > 800);
  AssertEquals('two hundred, one of them level: the other', 1, LinesOfAChart(200, 800, 400, red));
  AssertTrue(Format('%d px of a level line', [red]), red > 800);
  AssertEquals('two thousand: both', 2, LinesOfAChart(2000, 800, 400, red));
  AssertTrue(Format('%d px of a level line', [red]), red > 800);
end;

procedure TTyLineCoverTest.TestThePainterMapsItAtAnyScale;
var
  p: TTyPainter;
  bmp: Graphics.TBitmap;
  sc: TTyCanvasScale;
  pts: TPoints;
  k, n, i, before: Integer;
  what: string;
begin
  bmp := Graphics.TBitmap.Create;
  p := TTyPainter.Create;
  try
    bmp.SetSize(60, 30);
    for k := 1 to 2 do
      for n in TIntegerDynArray.Create(2, 400) do      { by BGRA, and by TyStrokeLineCover }
      begin
        what := Format('%d points at scale %d: ', [n, k]);
        SetLength(pts, n);
        for i := 0 to n - 1 do pts[i] := PointF(10 + 30 * i / (n - 1), 15);
        sc := Default(TTyCanvasScale);
        sc.Scale := k;
        p.BeginPaintScaled(bmp.Canvas, Rect(0, 0, 60, 30), 96, sc);
        try
          before := TyLineCoversLaid;
          p.StrokeSamples(pts, 10, BGRABlack);
          AssertEquals(what + 'who drew it', Ord(n > 2), TyLineCoversLaid - before);
          AssertEquals(what + 'on the line', 255, Integer(p.Bitmap.GetPixel(39 * k, 15 * k).alpha));
          AssertEquals(what + 'five wide to this side', 255, Integer(p.Bitmap.GetPixel(20 * k, 11 * k).alpha));
          AssertEquals(what + 'and no more', 0, Integer(p.Bitmap.GetPixel(20 * k, 8 * k).alpha));
          AssertEquals(what + 'nothing past its end', 0, Integer(p.Bitmap.GetPixel(42 * k, 15 * k).alpha));
          p.StrokeSamples([], 10, BGRABlack);
        finally
          p.EndPaint;
        end;
      end;
  finally
    p.Free;
    bmp.Free;
  end;
end;

procedure TTyLineCoverTest.TestACornerIsRoundWhoeverDrawsIt;
var
  p: TTyPainter;
  bmp: Graphics.TBitmap;
  pts: TPoints;
  n, i, before: Integer;
  what: string;
begin
  bmp := Graphics.TBitmap.Create;
  p := TTyPainter.Create;
  try
    bmp.SetSize(200, 200);
    for n in TIntegerDynArray.Create(3, 401) do      { by BGRA, and by TyStrokeLineCover }
    begin
      what := Format('%d points: ', [n]);
      SetLength(pts, n);      { up to 30, 60 and down again }
      for i := 0 to n - 1 do
        pts[i] := PointF(10 + 40 * i / (n - 1), 60 + Abs(30 - 60 * i / (n - 1)));
      p.BeginPaint(bmp.Canvas, Rect(0, 0, 200, 200), 96);
      try
        before := TyLineCoversLaid;
        p.StrokeSamples(pts, 10, BGRABlack);
        AssertEquals(what + 'who drew it', Ord(n > 3), TyLineCoversLaid - before);
        AssertEquals(what + 'half the width above the corner', 255, Integer(p.Bitmap.GetPixel(30, 57).alpha));
        AssertEquals(what + 'where a pointed one would be', 0, Integer(p.Bitmap.GetPixel(30, 53).alpha));
      finally
        p.EndPaint;
      end;
    end;
  finally
    p.Free;
    bmp.Free;
  end;
end;

initialization
  RegisterTest(TTyLineCoverTest);
end.
