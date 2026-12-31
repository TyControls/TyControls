unit tyControls.LineCover;

{ The coverage of a line that runs from left to right (#701).

  BGRA strokes a polyline by filling its whole outline as one polygon, and asks every edge near a row
  for its crossing, sixteen times a row, and sorts them. A line of a few hundred samples in a box of
  100 x 30 pixels has most of its edges in every row, so the price grew with the square of the
  samples: 0.5 ms with 60 of them, 37 ms with 1,000.

  A line whose points only go to the right needs neither the list nor the sort. It is taken one
  segment, one join and one cap at a time; each is convex, so it covers one stretch of a scan line,
  and that stretch begins where the one before it ended, or within it. Only the last two stretches
  have to be remembered.

  The outline is BGRA's (ComputeWidePolylinePoints: mitered joins cut off at ten times half the
  width and round caps, or round joins and flat ends), and so are the sixteen scan lines a row, so
  the picture is the same to a few steps of 255. }

{$mode objfpc}{$H+}

interface

uses
  Types, BGRABitmap, BGRABitmapTypes;

type
  { How the corners and the two ends of a line look. By the names TBGRACanvas2D has for them:
    none, lineJoin 'miter' and lineCap 'round'; llRoundCorners, lineJoin 'round'; llFlatEnds,
    lineCap 'butt'. }
  TTyLineLook = set of (llRoundCorners, llFlatEnds);

{ Strokes APoints AWidth pixels wide in AColor, as a TBGRACanvas2D does. In its coordinates: pixel n
  is from n to n + 1. No point may be further to the left than the one before it. Keeps to ABmp's
  ClipRect. }
procedure TyStrokeLineCover(ABmp: TBGRABitmap; const APoints: array of TPointF; AWidth: Single;
  AColor: TBGRAPixel; ALook: TTyLineLook = []);

{ FOR THE TESTS }
var
  TyLineCoversLaid: Integer = 0;

implementation

uses
  Math;

const
  cScans = 16;              { scan lines a pixel row, BGRA's AntialiasPrecision }
  cMiterLimit = 10;         { TBGRACanvas2D's }
  cNear = 1 / 512;          { points closer than this are one, as BGRA has it }
  cNothing = -1e30;

type
  TLineCover = object
  private
    FClip: TRect;
    FWide, FScans: Integer;
    FCover: array of Single;            { a cell for each pixel of the clip, in scan lines }
    FFirst, FLast: array of Integer;    { of each row, the cells written }
    FFrom, FTo: array of Double;        { of each scan line, the stretch it is on }
    FBefore: array of Double;           { and where the one before that ended }
    FLeft, FRight: array of Double;     { of each scan line, the shape being added }
    procedure AddStretch(ARow: Integer; AFrom, ATo: Double);
    procedure AddShape(const APts: array of TPointF);
  public
    procedure Start(const AClip: TRect);
    procedure Stroke(const APoints: array of TPointF; AHalf: Double; ALook: TTyLineLook);
    procedure Lay(ABmp: TBGRABitmap; AColor: TBGRAPixel);
  end;

{ The first scan line at or below AY, which counts from the top of the clip. Scan line n is at
  (n + 0.5) / cScans. }
function ScanAt(AY: Double; ACount: Integer): Integer; inline;
begin
  AY := AY * cScans - 0.5;
  if AY <= 0 then Exit(0);
  if AY >= ACount then Exit(ACount);
  Result := Trunc(AY);
  if Result < AY then Inc(Result);
end;

procedure TLineCover.Start(const AClip: TRect);
var
  i: Integer;
begin
  FClip := AClip;
  FWide := AClip.Right - AClip.Left;
  FScans := (AClip.Bottom - AClip.Top) * cScans;
  SetLength(FCover, FWide * (AClip.Bottom - AClip.Top));
  SetLength(FFirst, AClip.Bottom - AClip.Top);
  SetLength(FLast, Length(FFirst));
  for i := 0 to High(FFirst) do
  begin
    FFirst[i] := FWide;
    FLast[i] := -1;
  end;
  SetLength(FFrom, FScans);
  SetLength(FTo, FScans);
  SetLength(FBefore, FScans);
  SetLength(FLeft, FScans);
  SetLength(FRight, FScans);
  for i := 0 to FScans - 1 do
  begin
    FFrom[i] := cNothing;
    FTo[i] := cNothing;
    FBefore[i] := cNothing;
  end;
end;

procedure TLineCover.AddStretch(ARow: Integer; AFrom, ATo: Double);
var
  a, b, i: Integer;
  cell: PSingle;
begin
  if AFrom < 0 then AFrom := 0;
  if ATo > FWide then ATo := FWide;
  if ATo <= AFrom then Exit;
  a := Trunc(AFrom);
  b := Trunc(ATo);
  if b = FWide then Dec(b);
  if a < FFirst[ARow] then FFirst[ARow] := a;
  if b > FLast[ARow] then FLast[ARow] := b;
  cell := @FCover[ARow * FWide + a];
  if a = b then
    cell^ := cell^ + (ATo - AFrom)
  else
  begin
    cell^ := cell^ + (a + 1 - AFrom);
    for i := a + 1 to b - 1 do
    begin
      Inc(cell);
      cell^ := cell^ + 1;
    end;
    Inc(cell);
    cell^ := cell^ + (ATo - b);
  end;
end;

{ One convex shape, its corners in order. }
procedure TLineCover.AddShape(const APts: array of TPointF);
var
  i, s, first, last: Integer;
  p, q: PPointF;
  x, step, low, high_, from, to_: Double;
begin
  low := APts[0].y;
  high_ := low;
  for i := 1 to High(APts) do
  begin
    if APts[i].y < low then low := APts[i].y;
    if APts[i].y > high_ then high_ := APts[i].y;
  end;
  first := ScanAt(low - FClip.Top, FScans);
  last := ScanAt(high_ - FClip.Top, FScans) - 1;
  if last < first then Exit;
  for s := first to last do
  begin
    FLeft[s] := MaxDouble;
    FRight[s] := -MaxDouble;
  end;

  for i := 0 to High(APts) do
  begin
    p := @APts[i];
    if i = High(APts) then q := @APts[0] else q := @APts[i + 1];
    if p^.y = q^.y then Continue;
    if p^.y > q^.y then
    begin
      q := p;
      if i = High(APts) then p := @APts[0] else p := @APts[i + 1];
    end;
    first := ScanAt(p^.y - FClip.Top, FScans);
    last := ScanAt(q^.y - FClip.Top, FScans) - 1;
    if last < first then Continue;
    step := (q^.x - p^.x) / (q^.y - p^.y);
    x := p^.x - FClip.Left + ((first + 0.5) / cScans + FClip.Top - p^.y) * step;
    step := step / cScans;
    for s := first to last do
    begin
      if x < FLeft[s] then FLeft[s] := x;
      if x > FRight[s] then FRight[s] := x;
      x := x + step;
    end;
  end;

  first := ScanAt(low - FClip.Top, FScans);
  last := ScanAt(high_ - FClip.Top, FScans) - 1;
  for s := first to last do
  begin
    from := FLeft[s];
    to_ := FRight[s];
    if to_ <= from then Continue;
    if from >= FTo[s] then
    begin
      AddStretch(s div cScans, from, to_);
      FBefore[s] := FTo[s];
      FFrom[s] := from;
      FTo[s] := to_;
    end
    else
    begin
      if to_ > FTo[s] then
      begin
        AddStretch(s div cScans, FTo[s], to_);
        FTo[s] := to_;
      end;
      { a corner of the line's width may stick out to the left of where the stretch began, and
        close the gap to the one before }
      if from < FFrom[s] then
      begin
        AddStretch(s div cScans, Max(from, FBefore[s]), Min(to_, FFrom[s]));
        if to_ >= FFrom[s] then FFrom[s] := from;
      end;
    end;
  end;
end;

procedure TLineCover.Stroke(const APoints: array of TPointF; AHalf: Double; ALook: TTyLineLook);
var
  at, dir, side, last, lastDir, lastSide: TPointF;
  i: Integer;
  len, turn, reach, cut: Double;
  any: Boolean;

  { half a circle at AAt, beyond the end that ADir leaves by }
  procedure Cap(const AAt, ADir: TPointF);
  var
    pts: array of TPointF;
    n, k: Integer;
    a, c, s: Double;
  begin
    n := Round(AHalf) + 2;
    SetLength(pts, 2 * n + 2);
    for k := 0 to High(pts) do
    begin
      { BGRA has n points between the middle and either side }
      if k <= n then a := -Pi / 2 + k / (n + 1) * (Pi / 2)
      else a := (k - n) / (n + 1) * (Pi / 2);
      c := Cos(a) * AHalf;
      s := Sin(a) * AHalf;
      pts[k] := PointF(AAt.x + ADir.x * c - ADir.y * s, AAt.y + ADir.y * c + ADir.x * s);
    end;
    AddShape(pts);
  end;

  { the outside of the corner at AAt as a piece of a circle }
  procedure RoundJoin(const AAt: TPointF);
  var
    pts: array of TPointF;
    from, by, a: Double;
    n, k: Integer;
  begin
    { from the outer side of the segment before to that of the one after }
    turn := lastDir.x * dir.y - lastDir.y * dir.x;
    by := Abs(ArcTan2(turn, lastDir.x * dir.x + lastDir.y * dir.y));
    if turn > 0 then
      from := ArcTan2(lastSide.y, lastSide.x)
    else
    begin
      from := ArcTan2(-lastSide.y, -lastSide.x);
      by := -by;      { and half way round, beyond the end, where it goes back }
    end;
    { as many corners as BGRA has, which goes half way round in two }
    if Abs(by) < 3.141 then n := Round(2 * AHalf * Sin(Abs(by) / 2)) + 1
    else n := 2 * (Round(Sqrt(2) * AHalf) + 1);
    SetLength(pts, n + 2);
    pts[0] := AAt;
    for k := 0 to n do
    begin
      a := from + by * k / n;
      pts[k + 1] := PointF(AAt.x + Cos(a) * AHalf, AAt.y + Sin(a) * AHalf);
    end;
    AddShape(pts);
  end;

  { the outside of the corner at AAt }
  procedure Join(const AAt: TPointF);
  var
    a, b, tip, c: TPointF;
    d: Double;
  begin
    d := lastDir.x * dir.x + lastDir.y * dir.y;
    if d > 0.99999 then Exit;
    if llRoundCorners in ALook then
    begin
      RoundJoin(AAt);
      Exit;
    end;
    if d < -0.99999 then
    begin
      { back the way it came: the end goes on as far as the longest corner }
      tip := lastDir * Single(AHalf * cMiterLimit);
      AddShape([AAt + lastSide, AAt + lastSide + tip, AAt - lastSide + tip, AAt - lastSide]);
      Exit;
    end;
    turn := lastDir.x * dir.y - lastDir.y * dir.x;
    if turn > 0 then
    begin
      a := lastSide;
      b := side;
    end
    else
    begin
      a := -lastSide;
      b := -side;
    end;
    { where the two outer edges meet: along a + b }
    c := a + b;
    len := Sqrt(Sqr(c.x) + Sqr(c.y));
    c := c * Single(1 / len);
    reach := 2 * Sqr(AHalf) / len;
    if reach <= AHalf * cMiterLimit then
      AddShape([AAt, AAt + a, AAt + c * Single(reach), AAt + b])
    else
    begin
      cut := (AHalf * cMiterLimit - (a.x * c.x + a.y * c.y)) / Abs(lastDir.x * c.x + lastDir.y * c.y);
      AddShape([AAt, AAt + a, AAt + a + lastDir * Single(cut), AAt + b - dir * Single(cut), AAt + b]);
    end;
  end;

begin
  any := False;
  for i := 0 to High(APoints) do
  begin
    at := APoints[i];
    if i = 0 then
    begin
      last := at;
      Continue;
    end;
    if (Abs(at.x - last.x) <= cNear) and (Abs(at.y - last.y) <= cNear) then Continue;
    dir := at - last;
    dir := dir * Single(1 / Sqrt(Sqr(dir.x) + Sqr(dir.y)));
    side := PointF(dir.y * AHalf, -dir.x * AHalf);
    if any then Join(last)
    else if not (llFlatEnds in ALook) then Cap(last, -dir);
    AddShape([last + side, at + side, at - side, last - side]);
    any := True;
    last := at;
    lastDir := dir;
    lastSide := side;
  end;
  if llFlatEnds in ALook then Exit;      { nor has one point alone any width then }
  if any then
    Cap(last, lastDir)
  else if Length(APoints) > 0 then
  begin
    Cap(last, PointF(-1, 0));
    Cap(last, PointF(1, 0));
  end;
end;

procedure TLineCover.Lay(ABmp: TBGRABitmap; AColor: TBGRAPixel);
var
  y, x, n: Integer;
  alpha, next: Word;
  brush: TUniversalBrush;
  ctx: TUniBrushContext;
  cell: PSingle;

  function AlphaOf(AScans: Single): Word; inline;
  begin
    if AScans >= cScans then Result := 65535
    else Result := Round(AScans * (65535 / cScans));
  end;

begin
  ABmp.SolidBrush(brush, AColor, dmDrawWithTransparency);
  if brush.DoesNothing then Exit;
  ABmp.LoadFromBitmapIfNeeded;
  ctx := Default(TUniBrushContext);
  for y := 0 to High(FFirst) do
  begin
    if FLast[y] < FFirst[y] then Continue;
    x := FFirst[y];
    brush.MoveTo(@ctx, ABmp.GetPixelAddress(FClip.Left + x, FClip.Top + y), FClip.Left + x,
      FClip.Top + y);
    cell := @FCover[y * FWide + x];
    alpha := AlphaOf(cell^);
    n := 1;
    while x < FLast[y] do
    begin
      Inc(x);
      Inc(cell);
      next := AlphaOf(cell^);
      if next = alpha then
        Inc(n)
      else
      begin
        brush.PutNextPixels(@ctx, alpha, n);
        alpha := next;
        n := 1;
      end;
    end;
    brush.PutNextPixels(@ctx, alpha, n);
  end;
  ABmp.InvalidateBitmap;
end;

procedure TyStrokeLineCover(ABmp: TBGRABitmap; const APoints: array of TPointF; AWidth: Single;
  AColor: TBGRAPixel; ALook: TTyLineLook);
var
  cover: TLineCover;
  clip: TRect;
begin
  clip := ABmp.ClipRect;
  if (clip.Right <= clip.Left) or (clip.Bottom <= clip.Top) then Exit;
  if (Length(APoints) = 0) or not (AWidth > 0) then Exit;
  cover.Start(clip);
  cover.Stroke(APoints, AWidth / 2, ALook);
  cover.Lay(ABmp, AColor);
  Inc(TyLineCoversLaid);
end;

end.
