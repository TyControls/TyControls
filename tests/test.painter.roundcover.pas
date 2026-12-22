unit test.painter.roundcover;
{$mode objfpc}{$H+}

{ #626: a painter's rounded bodies and borders are laid from a recording of the shape's coverage.
  What they are held against is BGRABitmap's own antialiaser, given the numbers the painter gave
  it before: the same pixels, whatever the size, the corners, the colour and the ground. }

interface

uses
  Classes, SysUtils, Types, Math, Graphics, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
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
    { the gaps as they were filled before #651: APatch as large as the frame, the shape cut out }
    procedure UsualGaps(const ARect: TRect; ARadius: Integer; APatch: TBGRABitmap;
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
    procedure TestTheCornerGapsAreWhatOnePatchOverTheFrameGave;
    procedure TestTheCornerGapsOfAGroundAreWhatOnePatchGave;
    procedure TestTheGapsOfALargeFrameCostItsCorners;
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

{ ---- #651: the gaps outside the corners ----------------------------------------------------- }

procedure TTyRoundCoverTest.UsualGaps(const ARect: TRect; ARadius: Integer; APatch: TBGRABitmap;
  const ASquare: TRoundRectangleOptions);
begin
  APatch.EraseRoundRectAntialias(-0.5, -0.5, APatch.Width - 0.5, APatch.Height - 0.5,
    ARadius, ARadius, 255, ASquare);
  FUsual.PutImage(ARect.Left, ARect.Top, APatch, dmDrawWithTransparency);
end;

type
  TFrameCase = record
    W, H: Integer;            { the bitmap }
    L, T, R, B: Integer;      { the frame on it, or partly beside it }
    TL, TR, BR, BL: Integer;
  end;

const
  cFrames: array[0..13] of TFrameCase = (
    (W: 88; H: 30; L: 0; T: 0; R: 88; B: 30; TL: 6; TR: 6; BR: 6; BL: 6),
    (W: 88; H: 30; L: 3; T: 5; R: 80; B: 26; TL: 4; TR: 4; BR: 4; BL: 4),
    (W: 60; H: 60; L: 0; T: 0; R: 60; B: 60; TL: 8; TR: 0; BR: 8; BL: 0),
    (W: 60; H: 60; L: 0; T: 0; R: 60; B: 60; TL: 0; TR: 8; BR: 0; BL: 8),
    (W: 40; H: 40; L: 0; T: 0; R: 40; B: 40; TL: 40; TR: 40; BR: 40; BL: 40),   { a circle: the squares meet }
    (W: 41; H: 41; L: 0; T: 0; R: 41; B: 41; TL: 40; TR: 40; BR: 40; BL: 40),
    (W: 9; H: 40; L: 0; T: 0; R: 9; B: 40; TL: 13; TR: 13; BR: 13; BL: 13),
    (W: 40; H: 9; L: 0; T: 0; R: 40; B: 9; TL: 13; TR: 13; BR: 13; BL: 13),
    (W: 2; H: 2; L: 0; T: 0; R: 2; B: 2; TL: 3; TR: 3; BR: 3; BL: 3),
    (W: 40; H: 30; L: -100; T: -80; R: 300; B: 200; TL: 9; TR: 9; BR: 9; BL: 9), { none of its corners }
    (W: 40; H: 30; L: -300; T: 0; R: 40; B: 200; TL: 9; TR: 9; BR: 9; BL: 9),    { one: a child's band }
    (W: 40; H: 30; L: -5; T: -4; R: 45; B: 34; TL: 9; TR: 9; BR: 9; BL: 9),      { pieces of all four }
    (W: 40; H: 30; L: 5; T: -4; R: 45; B: 22; TL: 9; TR: 9; BR: 9; BL: 9),
    (W: 640; H: 400; L: 0; T: 0; R: 640; B: 400; TL: 12; TR: 12; BR: 12; BL: 12));

function SquareOf(const C: TFrameCase): TRoundRectangleOptions;
begin
  Result := [];
  if C.TL <= 0 then Include(Result, rrTopLeftSquare);
  if C.TR <= 0 then Include(Result, rrTopRightSquare);
  if C.BR <= 0 then Include(Result, rrBottomRightSquare);
  if C.BL <= 0 then Include(Result, rrBottomLeftSquare);
end;

function CornersOf(const C: TFrameCase): TTyCorners;
begin
  Result.TL := C.TL;
  Result.TR := C.TR;
  Result.BR := C.BR;
  Result.BL := C.BL;
end;

procedure TTyRoundCoverTest.TestTheCornerGapsAreWhatOnePatchOverTheFrameGave;
var
  k, g, rad, m: Integer;
  c: TTyColor;
  R: TRect;
  patch: TBGRABitmap;
begin
  for k := 0 to High(cFrames) do
    for g := 0 to 2 do
      for m := 0 to 1 do
      begin
        if m = 0 then c := TyRGBA(230, 232, 236, 255) else c := TyRGBA(30, 90, 160, 120);
        R := Rect(cFrames[k].L, cFrames[k].T, cFrames[k].R, cFrames[k].B);
        rad := TyClampRadiusPx(Max(Max(cFrames[k].TL, cFrames[k].TR), Max(cFrames[k].BR, cFrames[k].BL)),
          R.Right - R.Left, R.Bottom - R.Top);
        Begin_(cFrames[k].W, cFrames[k].H, g);
        FPainter.FillCornerGaps(R, CornersOf(cFrames[k]), c);
        if rad > 0 then
        begin
          patch := TBGRABitmap.Create(R.Right - R.Left, R.Bottom - R.Top, TyColorToBGRA(c));
          try
            UsualGaps(R, rad, patch, SquareOf(cFrames[k]));
          finally
            patch.Free;
          end;
        end;
        CheckAlike(Format('frame %d, ground %d, colour %d', [k, g, m]));
      end;
end;

procedure TTyRoundCoverTest.TestTheCornerGapsOfAGroundAreWhatOnePatchGave;
var
  k, x, y, rad, w, h: Integer;
  R: TRect;
  ground: TBGRABitmap;
begin
  for k := 0 to High(cFrames) do
  begin
    R := Rect(cFrames[k].L, cFrames[k].T, cFrames[k].R, cFrames[k].B);
    w := R.Right - R.Left;
    h := R.Bottom - R.Top;
    rad := TyClampRadiusPx(Max(Max(cFrames[k].TL, cFrames[k].TR), Max(cFrames[k].BR, cFrames[k].BL)), w, h);
    ground := TBGRABitmap.Create(w, h);
    try
      for y := 0 to h - 1 do
        for x := 0 to w - 1 do
          ground.SetPixel(x, y, BGRA((x * 13) and 255, (y * 5) and 255, (x + y) and 255, 255));
      Begin_(cFrames[k].W, cFrames[k].H, 1);
      FPainter.FillCornerGapsFrom(R, CornersOf(cFrames[k]), ground);
      if rad > 0 then UsualGaps(R, rad, ground, SquareOf(cFrames[k]));
      CheckAlike(Format('frame %d', [k]));
    finally
      ground.Free;
    end;
  end;
end;

procedure TTyRoundCoverTest.TestTheGapsOfALargeFrameCostItsCorners;

  { the quickest of many, in ms }
  function Quickest(AW, AH: Integer; AGround: TBGRABitmap): Double;
  var
    i: Integer;
    t: TDateTime;
    d: Double;
  begin
    Result := MaxDouble;
    for i := 1 to 30 do
    begin
      t := Now;
      if AGround = nil then
        FPainter.FillCornerGaps(Rect(0, 0, AW, AH), TyUniformCorners(8), TyRGBA(230, 232, 236, 255))
      else
        FPainter.FillCornerGapsFrom(Rect(0, 0, AW, AH), TyUniformCorners(8), AGround);
      d := (Now - t) * MSecsPerDay;
      if d < Result then Result := d;
    end;
  end;

var
  ground: TBGRABitmap;
begin
  { 2400 x 1600 is 1500 times 64 x 40. One patch took 60 ms for it and more; four corners take
    a small part of one. }
  Begin_(2400, 1600, 0);
  AssertTrue('a colour', Quickest(2400, 1600, nil) < 8);
  ground := TBGRABitmap.Create(2400, 1600, BGRA(1, 2, 3, 255));
  try
    AssertTrue('a ground', Quickest(2400, 1600, ground) < 8);
  finally
    ground.Free;
  end;
end;

initialization
  RegisterTest(TTyRoundCoverTest);
end.
