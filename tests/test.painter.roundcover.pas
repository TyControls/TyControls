unit test.painter.roundcover;
{$mode objfpc}{$H+}

{ #626: a painter's rounded bodies and borders are laid from a recording of the shape's coverage.
  What they are held against is BGRABitmap's own antialiaser, given the numbers the painter gave
  it before: the same pixels, whatever the size, the corners, the colour and the ground. }

interface

uses
  Classes, SysUtils, Types, Graphics, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.RoundCover;

type
  TTyRoundCoverTest = class(TTestCase)
  private
    FPainter: TTyPainter;
    FLayer, FUsual: TBGRABitmap;
    FStray, FCompared: Int64;     { pixels a step off, of all that were compared }
    { both bitmaps AW x AH with the same ground: 0 clear, 1 opaque, 2 colours and alphas }
    procedure Begin_(AW, AH, AGround: Integer);
    procedure End_;
    procedure UsualFill(const ARect: TRect; const AFill: TTyFill; ARadius: Integer;
      const ASquare: TRoundRectangleOptions);
    procedure UsualBorder(const ARect: TRect; ARadius, AWidth: Integer; AColor: TTyColor;
      const ASquare: TRoundRectangleOptions);
    { the largest difference in any channel, and how many pixels differ at all }
    function Farthest(out ACount: Integer): Integer;
    procedure CheckAlike(const AWhat: string);
  protected
    procedure TearDown; override;
  published
    procedure TestABodyIsWhatBGRAFills;
    procedure TestABorderIsWhatBGRAStrokes;
    procedure TestABodyAndItsBorderMeetAsBefore;
    procedure TestSquareCornersStaySquare;
    procedure TestAGradientBodyIsWhatBGRAFills;
    procedure TestTheClipRectIsKept;
    procedure TestAwayFromTheCornerTheDifferenceIsAStep;
    procedure TestAnotherSizeIsNotAnotherRecording;
    procedure TestEveryRadiusWidthAndCornerHasItsOwn;
    procedure TestALotOfShapesAreNotKeptForEver;
    procedure TestABorderAsWideAsItsCornerIsNotLaid;
    procedure TestACallersPenIsKept;
    procedure TestAColourThatDrawsNothingDrawsNothing;
    procedure TestAnotherThreadDrawsBGRAsWay;
  end;

implementation

function Solid(AR, AG, AB, AA: Byte): TTyFill;
begin
  Result := Default(TTyFill);
  Result.Kind := tfkSolid;
  Result.Color := TyRGBA(AR, AG, AB, AA);
end;

procedure TTyRoundCoverTest.TearDown;
begin
  TyRoundCoversOff := False;
  End_;
  if FCompared > 0 then
    AssertTrue(Format('%d pixels of %d are a step off', [FStray, FCompared]), FStray * 20000 <= FCompared);
  inherited TearDown;
end;

procedure TTyRoundCoverTest.Begin_(AW, AH, AGround: Integer);
var
  x, y: Integer;
  c: TBGRAPixel;
begin
  End_;
  FLayer := TBGRABitmap.Create(AW, AH);
  if AGround > 0 then
    for y := 0 to AH - 1 do
      for x := 0 to AW - 1 do
      begin
        c := BGRA((x * 11) and 255, (y * 7) and 255, (x * y) and 255, 255);
        if AGround = 2 then c.alpha := ((x * 5 + y * 3) and 7) * 36;
        FLayer.SetPixel(x, y, c);
      end;
  FUsual := FLayer.Duplicate as TBGRABitmap;
  FPainter := TTyPainter.Create;
  FPainter.BeginPaintOn(nil, Rect(0, 0, AW, AH), 96, FLayer);
end;

procedure TTyRoundCoverTest.End_;
begin
  if FPainter <> nil then FPainter.EndPaint;
  FreeAndNil(FPainter);
  FreeAndNil(FLayer);
  FreeAndNil(FUsual);
end;

procedure TTyRoundCoverTest.UsualFill(const ARect: TRect; const AFill: TTyFill; ARadius: Integer;
  const ASquare: TRoundRectangleOptions);
begin
  FUsual.FillRoundRectAntialias(ARect.Left - 0.5, ARect.Top - 0.5, ARect.Right - 0.5, ARect.Bottom - 0.5,
    ARadius, ARadius, TyColorToBGRA(AFill.Color), ASquare);
end;

procedure TTyRoundCoverTest.UsualBorder(const ARect: TRect; ARadius, AWidth: Integer; AColor: TTyColor;
  const ASquare: TRoundRectangleOptions);
var
  half: Single;
begin
  half := (AWidth - 1) / 2;
  FUsual.RoundRectAntialias(ARect.Left + half, ARect.Top + half, ARect.Right - 1 - half,
    ARect.Bottom - 1 - half, ARadius - AWidth / 2, ARadius - AWidth / 2, TyColorToBGRA(AColor),
    AWidth, ASquare);
end;

function TTyRoundCoverTest.Farthest(out ACount: Integer): Integer;
var
  i, d: Integer;
  a, b: PBGRAPixel;
begin
  Result := 0;
  ACount := 0;
  a := FLayer.Data;
  b := FUsual.Data;
  for i := 0 to FLayer.NbPixels - 1 do
  begin
    if PLongWord(a)^ <> PLongWord(b)^ then
    begin
      Inc(ACount);
      d := Abs(Integer(a^.alpha) - b^.alpha);
      if Abs(Integer(a^.red) - b^.red) > d then d := Abs(Integer(a^.red) - b^.red);
      if Abs(Integer(a^.green) - b^.green) > d then d := Abs(Integer(a^.green) - b^.green);
      if Abs(Integer(a^.blue) - b^.blue) > d then d := Abs(Integer(a^.blue) - b^.blue);
      if d > Result then Result := d;
    end;
    Inc(a);
    Inc(b);
  end;
end;

procedure TTyRoundCoverTest.CheckAlike(const AWhat: string);
var
  n, far: Integer;
begin
  { A step of coverage -- one of 256, two once it is blended with a ground -- at a pixel here and
    there: BGRA computes a corner in Singles from where it is, so a right or a bottom corner
    rounds a little differently as the shape grows. The recording has one answer for every size. }
  far := Farthest(n);
  Inc(FStray, n);
  Inc(FCompared, FLayer.NbPixels);
  if (far > 2) or (n > 4) then
    Fail(Format('%s: %d pixels differ from BGRA''s, by up to %d', [AWhat, n, far]));
end;

const
  cSizes: array[0..10, 0..1] of Integer = ((88, 30), (30, 88), (200, 160), (16, 16), (17, 16), (9, 40),
    (40, 9), (2, 2), (3, 25), (25, 3), (64, 5));
  cRadii: array[0..7] of Integer = (1, 2, 3, 4, 6, 8, 13, 40);

procedure TTyRoundCoverTest.TestABodyIsWhatBGRAFills;
var
  s, r, g, rr, w, h, laid: Integer;
  fill: TTyFill;
begin
  laid := TyRoundCoversLaid;
  for g := 0 to 2 do
    for s := 0 to High(cSizes) do
      for r := 0 to High(cRadii) do
      begin
        w := cSizes[s, 0];
        h := cSizes[s, 1];
        if Odd(s) then fill := Solid(40, 110, 220, 255) else fill := Solid(200, 30, 30, 90);
        Begin_(w, h, g);
        FPainter.FillBackground(Rect(0, 0, w, h), fill, cRadii[r]);
        rr := TyClampRadiusPx(cRadii[r], w, h);
        if rr > 0 then UsualFill(Rect(0, 0, w, h), fill, rr, []);
        if rr > 0 then CheckAlike(Format('body %dx%d radius %d on ground %d', [w, h, cRadii[r], g]));
      end;
  AssertTrue('they were laid from recordings', TyRoundCoversLaid > laid + 200);
end;

procedure TTyRoundCoverTest.TestABorderIsWhatBGRAStrokes;
var
  s, r, bw, rr, w, h, laid: Integer;
  c: TTyColor;
begin
  laid := TyRoundCoversLaid;
  for bw := 1 to 5 do
    for s := 0 to High(cSizes) do
      for r := 0 to High(cRadii) do
      begin
        w := cSizes[s, 0];
        h := cSizes[s, 1];
        rr := TyClampRadiusPx(cRadii[r], w, h);
        if 2 * rr <= bw then Continue;     { a border as wide as its corner is BGRA's rectangle }
        if Odd(s) then c := TyRGBA(40, 110, 220, 255) else c := TyRGBA(200, 30, 30, 90);
        Begin_(w, h, bw mod 3);
        FPainter.StrokeBorder(Rect(0, 0, w, h), cRadii[r], bw, c);
        UsualBorder(Rect(0, 0, w, h), rr, bw, c, []);
        CheckAlike(Format('border %d on %dx%d radius %d', [bw, w, h, cRadii[r]]));
      end;
  AssertTrue('they were laid from recordings', TyRoundCoversLaid > laid + 200);
end;

procedure TTyRoundCoverTest.TestABodyAndItsBorderMeetAsBefore;
var
  s, r, rr, w, h: Integer;
  fill: TTyFill;
  rad: Single;
begin
  { the body under a border reaches half a pixel less far: its edge must not shine through the
    border's outer edge }
  fill := Solid(245, 246, 248, 255);
  for s := 0 to High(cSizes) do
    for r := 0 to High(cRadii) do
    begin
      w := cSizes[s, 0];
      h := cSizes[s, 1];
      rr := TyClampRadiusPx(cRadii[r], w, h);
      if rr <= 0 then Continue;
      Begin_(w, h, 1);
      FPainter.FillBackground(Rect(0, 0, w, h), fill, TyCorners(cRadii[r], cRadii[r], cRadii[r], cRadii[r]), True);
      rad := rr - 0.5;
      FUsual.FillRoundRectAntialias(0, 0, w - 1, h - 1, rad, rad, TyColorToBGRA(fill.Color), []);
      CheckAlike(Format('body behind a border, %dx%d radius %d', [w, h, cRadii[r]]));
    end;
end;

procedure TTyRoundCoverTest.TestSquareCornersStaySquare;
const
  cW = 120;
  cH = 50;
var
  m: Integer;
  c: TTyCorners;
  opts: TRoundRectangleOptions;
  fill: TTyFill;
begin
  fill := Solid(40, 110, 220, 200);
  for m := 1 to 15 do
  begin
    c := TyCorners(0, 0, 0, 0);
    opts := [];
    if (m and 1) <> 0 then c.TL := 9 else Include(opts, rrTopLeftSquare);
    if (m and 2) <> 0 then c.TR := 9 else Include(opts, rrTopRightSquare);
    if (m and 4) <> 0 then c.BR := 9 else Include(opts, rrBottomRightSquare);
    if (m and 8) <> 0 then c.BL := 9 else Include(opts, rrBottomLeftSquare);
    Begin_(cW, cH, 1);
    FPainter.FillBackground(Rect(0, 0, cW, cH), fill, c);
    UsualFill(Rect(0, 0, cW, cH), fill, 9, opts);
    CheckAlike(Format('body, corners %d', [m]));
    Begin_(cW, cH, 1);
    FPainter.StrokeBorder(Rect(0, 0, cW, cH), c, 2, fill.Color);
    UsualBorder(Rect(0, 0, cW, cH), 9, 2, fill.Color, opts);
    CheckAlike(Format('border, corners %d', [m]));
  end;
end;

procedure TTyRoundCoverTest.TestAGradientBodyIsWhatBGRAFills;
var
  fill: TTyFill;
  laid: TBGRABitmap;
  corners: TTyCorners;
  i, clip: Integer;

  procedure Draw;
  begin
    Begin_(140, 60, 2);
    { part of the body only: a gradient's pixel depends on where it is, not on where the row
      of pixels being drawn begins }
    if clip = 1 then FLayer.ClipRect := Rect(33, 4, 120, 51);
    FPainter.FillBackground(Rect(0, 0, 140, 60), fill, corners);
    FLayer.NoClip;
  end;

begin
  { the same call with and without recordings }
  corners := TyCorners(12, 0, 12, 0);
  for clip := 0 to 1 do
    for i := 0 to 2 do
    begin
      fill := Default(TTyFill);
      fill.Kind := tfkLinearGradient;
      fill.GradFrom := TyRGBA(250, 20, 20, 255);
      fill.GradTo := TyRGBA(20, 60, 250, 120);
      fill.GradAngleDeg := 45 * i;
      if i = 2 then
      begin
        SetLength(fill.GradStops, 3);
        fill.GradStops[0].Color := TyRGBA(1, 200, 3, 255);
        fill.GradStops[0].Pos := 0;
        fill.GradStops[1].Color := TyRGBA(200, 3, 200, 255);
        fill.GradStops[1].Pos := 0.3;
        fill.GradStops[2].Color := TyRGBA(3, 3, 200, 30);
        fill.GradStops[2].Pos := 1;
      end;
      Draw;
      laid := FLayer.Duplicate as TBGRABitmap;
      TyRoundCoversOff := True;
      Draw;
      TyRoundCoversOff := False;
      BGRAReplace(FUsual, laid);
      CheckAlike(Format('gradient %d, clip %d', [i, clip]));
    end;
end;

procedure TTyRoundCoverTest.TestTheClipRectIsKept;
const
  cClips: array[0..5] of TRect = (
    (Left: 0; Top: 0; Right: 5; Bottom: 5), (Left: 90; Top: 30; Right: 100; Bottom: 40),
    (Left: 3; Top: 0; Right: 60; Bottom: 40), (Left: 40; Top: 12; Right: 41; Bottom: 13),
    (Left: 0; Top: 20; Right: 100; Bottom: 21), (Left: 95; Top: 2; Right: 99; Bottom: 38));
var
  i: Integer;
  fill: TTyFill;
begin
  fill := Solid(40, 110, 220, 180);
  for i := 0 to High(cClips) do
  begin
    Begin_(100, 40, 2);
    FLayer.ClipRect := cClips[i];
    FUsual.ClipRect := cClips[i];
    FPainter.FillBackground(Rect(0, 0, 100, 40), fill, 10);
    UsualFill(Rect(0, 0, 100, 40), fill, 10, []);
    CheckAlike(Format('body, clip %d', [i]));
    FPainter.StrokeBorder(Rect(0, 0, 100, 40), 10, 3, fill.Color);
    UsualBorder(Rect(0, 0, 100, 40), 10, 3, fill.Color, []);
    CheckAlike(Format('border, clip %d', [i]));
  end;
end;

procedure TTyRoundCoverTest.TestAwayFromTheCornerTheDifferenceIsAStep;
var
  n, far, i: Integer;
  r: TRect;
  fill: TTyFill;
begin
  { BGRA's coordinates are Singles: the same corner further out takes other roundings }
  fill := Solid(0, 0, 0, 255);
  for i := 0 to 11 do
  begin
    Begin_(700, 420, 0);
    r := Rect(37 * i, 19 * i, 37 * i + 120 + i, 19 * i + 60 + 7 * i);
    FPainter.FillBackground(r, fill, 6 + i);
    UsualFill(r, fill, 6 + i, []);
    FPainter.StrokeBorder(r, 6 + i, 1 + i mod 3, TyRGBA(250, 250, 250, 255));
    UsualBorder(r, 6 + i, 1 + i mod 3, TyRGBA(250, 250, 250, 255), []);
    far := Farthest(n);
    AssertTrue(Format('at %d,%d: by %d', [r.Left, r.Top, far]), far <= 2);
    AssertTrue(Format('at %d,%d: %d pixels', [r.Left, r.Top, n]), n <= 40);
  end;
end;

procedure TTyRoundCoverTest.TestAnotherSizeIsNotAnotherRecording;
var
  made: Integer;
  fill: TTyFill;
begin
  fill := Solid(40, 110, 220, 255);
  Begin_(900, 700, 0);
  FPainter.FillBackground(Rect(0, 0, 100, 60), fill, 7);
  FPainter.StrokeBorder(Rect(0, 0, 100, 60), 7, 1, fill.Color);
  made := TyRoundCoversMade;
  FPainter.FillBackground(Rect(0, 0, 900, 700), fill, 7);
  FPainter.FillBackground(Rect(10, 10, 300, 40), fill, 7);
  FPainter.StrokeBorder(Rect(0, 0, 900, 700), 7, 1, fill.Color);
  AssertEquals('recorded again', made, TyRoundCoversMade);
end;

procedure TTyRoundCoverTest.TestEveryRadiusWidthAndCornerHasItsOwn;
var
  made: Integer;
  c: TTyCorners;
begin
  Begin_(300, 200, 0);
  made := TyRoundCoversMade;
  FPainter.StrokeBorder(Rect(0, 0, 300, 200), 31, 1, TyRGBA(1, 2, 3, 255));
  FPainter.StrokeBorder(Rect(0, 0, 300, 200), 31, 2, TyRGBA(1, 2, 3, 255));
  FPainter.StrokeBorder(Rect(0, 0, 300, 200), 32, 1, TyRGBA(1, 2, 3, 255));
  c := TyCorners(31, 31, 31, 31);
  c.BL := 0;
  FPainter.StrokeBorder(Rect(0, 0, 300, 200), c, 1, TyRGBA(1, 2, 3, 255));
  FPainter.FillBackground(Rect(0, 0, 300, 200), Solid(1, 2, 3, 255), 31);
  FPainter.FillBackground(Rect(0, 0, 300, 200), Solid(1, 2, 3, 255), TyCorners(31, 31, 31, 31), True);
  AssertEquals('shapes recorded', made + 6, TyRoundCoversMade);
end;

procedure TTyRoundCoverTest.TestALotOfShapesAreNotKeptForEver;
var
  m, r, w: Integer;
  b: TUniversalBrush;
  opts: TRoundRectangleOptions;
  made: Integer;
begin
  Begin_(100, 90, 0);
  FLayer.SolidBrush(b, BGRA(1, 2, 3, 255), dmDrawWithTransparency);
  made := TyRoundCoversMade;
  for m := 0 to 7 do
  begin
    opts := [];
    if Odd(m) then Include(opts, rrTopLeftSquare);
    if Odd(m div 2) then Include(opts, rrTopRightSquare);
    if Odd(m div 4) then Include(opts, rrBottomLeftSquare);
    for r := 5 to 24 do
      for w := 1 to 9 do
        TyStrokeRoundCover(FLayer, Rect(0, 0, 100, 90), r, w, opts, b);
  end;
  AssertTrue(Format('%d made', [TyRoundCoversMade - made]), TyRoundCoversMade - made > 1200);
  AssertTrue(Format('%d kept', [TyRoundCoversKept]), TyRoundCoversKept <= 1024);
end;

procedure TTyRoundCoverTest.TestABorderAsWideAsItsCornerIsNotLaid;
var
  b: TUniversalBrush;
begin
  { it has no inner corner: BGRA draws a rectangle there, and so does the painter }
  Begin_(60, 40, 0);
  FLayer.SolidBrush(b, BGRA(1, 2, 3, 255), dmDrawWithTransparency);
  AssertFalse('twice the radius', TyStrokeRoundCover(FLayer, Rect(0, 0, 60, 40), 4, 8, [], b));
  AssertFalse('more', TyStrokeRoundCover(FLayer, Rect(0, 0, 60, 40), 4, 9, [], b));
  AssertFalse('no border', TyStrokeRoundCover(FLayer, Rect(0, 0, 60, 40), 4, 0, [], b));
  AssertTrue('less', TyStrokeRoundCover(FLayer, Rect(0, 0, 60, 40), 4, 7, [], b));
end;

procedure TTyRoundCoverTest.TestACallersPenIsKept;
begin
  { BeginPaintOn: the bitmap is the caller's, and so is the pen on it }
  Begin_(100, 60, 0);
  FLayer.PenStyle := psDash;
  FUsual.PenStyle := psDash;
  FPainter.StrokeBorder(Rect(0, 0, 100, 60), 9, 2, TyRGBA(40, 110, 220, 255));
  UsualBorder(Rect(0, 0, 100, 60), 9, 2, TyRGBA(40, 110, 220, 255), []);
  CheckAlike('a dashed pen');
end;

procedure TTyRoundCoverTest.TestAColourThatDrawsNothingDrawsNothing;
begin
  Begin_(60, 40, 2);
  FPainter.FillBackground(Rect(0, 0, 60, 40), Solid(40, 110, 220, 0), 8);
  FPainter.StrokeBorder(Rect(0, 0, 60, 40), 8, 2, TyRGBA(40, 110, 220, 0));
  CheckAlike('a clear colour');
end;

type
  TCoverThread = class(TThread)
  public
    Laid: Integer;
    Bmp: TBGRABitmap;
    procedure Execute; override;
  end;

procedure TCoverThread.Execute;
var
  b: TUniversalBrush;
begin
  Laid := 0;
  Bmp.SolidBrush(b, BGRA(1, 2, 3, 255), dmDrawWithTransparency);
  if TyFillRoundCover(Bmp, Rect(0, 0, 40, 40), 8, [], False, b) then Inc(Laid);
  if TyStrokeRoundCover(Bmp, Rect(0, 0, 40, 40), 8, 1, [], b) then Inc(Laid);
end;

procedure TTyRoundCoverTest.TestAnotherThreadDrawsBGRAsWay;
var
  t: TCoverThread;
begin
  t := TCoverThread.Create(True);
  t.Bmp := TBGRABitmap.Create(40, 40);
  try
    t.Start;
    t.WaitFor;
    AssertEquals('the recordings are the main thread''s', 0, t.Laid);
  finally
    t.Bmp.Free;
    t.Free;
  end;
end;

initialization
  RegisterTest(TTyRoundCoverTest);
end.
