unit test.trackbar.thumbshape;

{ #801: ThumbShape. The thumb is red and nothing else is, so a picture says where it is and what
  shape it has. Every test runs on a bar with one thumb and on one of the multi-thumb bars. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Math, TypInfo, Controls, Graphics, LCLType, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.Painter,
  tyControls.TrackBar, tyControls.MultiTrackBar, tyControls.BuiltinThemes;

type
  TShapeBar = class(TTyTrackBar)
  public
    FakeFocus: Boolean;
    Repaints: Integer;
    function Focused: Boolean; override;
    procedure Invalidate; override;
  end;

  TShapeMulti = class(TTyMultiTrackBar)
  public
    FakeFocus: Boolean;
    Repaints: Integer;
    function Focused: Boolean; override;
    procedure Invalidate; override;
  end;

  TThumbShapeTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FBar: TShapeBar;
    FMulti: TShapeMulti;
    FAsked: TRect;
    FAskedRadius: Integer;
    FTake: Boolean;
    { AMulti: the other bar. All through one place, so that a test sets both the same way. }
    procedure Setup2(AShape: TTyTrackThumbShape; AOrientation: TTyTrackOrientation = toHorizontal;
      AMarks: TTyTrackTickMark = ttmBottomRight; const AOverride: string = '');
    function Shoot(AMulti: Boolean; APPI: Integer = 96): TBGRABitmap;
    { The box of the pixels that are more red than not, and how much of it they fill. }
    function Find(AImg: TBGRABitmap; out AFilled: Double): TRect;
    function Which(AMulti: Boolean): string;
    procedure Asked(Sender: TObject; APainter: TTyPainter; AIndex: Integer; const ARect: TRect;
      const AStyle: TTyStyleSet; AStates: TTyStateSet; var ADefaultDraw: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure EveryShapeIsDrawnAsItsNameSays;
    procedure TheTrianglePointsToTheTicks;
    procedure TheGripHasLinesThatReadOnTheThumb;
    procedure TheTokensSetTheSize;
    procedure ARoundShapeStaysRoundInABevelTheme;
    procedure TheFocusRingStaysInTheTriangle;
    procedure AFocusedTriangleIsMarkedInEveryTheme;
    procedure TheGripKeepsClearOfTheFocusRing;
    procedure TheEventComesFirstAndSeesTheShape;
    procedure TheThumbToGrabIsAsLongAsTheOneDrawn;
    procedure AutoSizeMakesRoomForTheShape;
    procedure ItIsPublishedOnEveryTrackBar;
    procedure SettingItRepaints;
  end;

implementation

const
  cRest = 'TyTrackBar { color: #000000; border-width: 0px; padding: 0px; } '
    + 'TyTrackGroove, TyTrackSelection { background: #606060; } ';
  cCss = cRest + 'TyTrackThumb, TyTrackThumb:hover, TyTrackThumb:active, TyTrackThumb:focus '
    + '{ background: #FF0000; border-width: 0; border-radius: 9px; outline-width: 0; } ';

type
  TBarPaint = class(TTyTrackBar);
  TMultiPaint = class(TTyMultiTrackBar);

function TShapeBar.Focused: Boolean;
begin
  Result := FakeFocus;
end;

procedure TShapeBar.Invalidate;
begin
  inherited Invalidate;
  Inc(Repaints);
end;

function TShapeMulti.Focused: Boolean;
begin
  Result := FakeFocus;
end;

procedure TShapeMulti.Invalidate;
begin
  inherited Invalidate;
  Inc(Repaints);
end;

procedure TThumbShapeTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.StyleOverride := cCss;
  FBar := TShapeBar.Create(nil);
  FBar.Controller := FCtl;
  FMulti := TShapeMulti.Create(nil);
  FMulti.Controller := FCtl;
  FMulti.Thumbs.Clear;
  (FMulti.Thumbs.Add as TTyTrackThumbItem).Value := 50;
  FMulti.SelectedThumb := 0;
  FBar.Position := 50;
end;

procedure TThumbShapeTest.TearDown;
begin
  FreeAndNil(FBar);
  FreeAndNil(FMulti);
  FreeAndNil(FCtl);
end;

function TThumbShapeTest.Which(AMulti: Boolean): string;
begin
  if AMulti then Result := 'TTyMultiTrackBar' else Result := 'TTyTrackBar';
end;

procedure TThumbShapeTest.Setup2(AShape: TTyTrackThumbShape; AOrientation: TTyTrackOrientation;
  AMarks: TTyTrackTickMark; const AOverride: string);
begin
  FBar.ThumbShape := AShape;
  FBar.Orientation := AOrientation;
  FBar.TickMarks := AMarks;
  FBar.TickStyle := ttsNone;
  FBar.StyleOverride := AOverride;
  FMulti.ThumbShape := AShape;
  FMulti.Orientation := AOrientation;
  FMulti.TickMarks := AMarks;
  FMulti.TickStyle := ttsNone;
  FMulti.StyleOverride := AOverride;
end;

function TThumbShapeTest.Shoot(AMulti: Boolean; APPI: Integer): TBGRABitmap;
var
  bmp: TBitmap;
  c: TControl;
  r: TRect;
begin
  if AMulti then c := FMulti else c := FBar;
  c.Font.PixelsPerInch := APPI;
  if (AMulti and (FMulti.Orientation = toVertical)) or (not AMulti and (FBar.Orientation = toVertical)) then
    r := Rect(0, 0, MulDiv(30, APPI, 96), MulDiv(200, APPI, 96))
  else
    r := Rect(0, 0, MulDiv(200, APPI, 96), MulDiv(30, APPI, 96));
  c.SetBounds(0, 0, r.Right, r.Bottom);
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf24bit;
    bmp.SetSize(r.Right, r.Bottom);
    bmp.Canvas.Brush.Color := clWhite;
    bmp.Canvas.FillRect(r);
    if AMulti then TMultiPaint(c).RenderTo(bmp.Canvas, r, APPI)
    else TBarPaint(c).RenderTo(bmp.Canvas, r, APPI);
    Result := TBGRABitmap.Create(bmp);
  finally
    bmp.Free;
  end;
end;

function IsRed(const P: TBGRAPixel): Boolean;
begin
  Result := (P.red > 150) and (P.green < 110) and (P.blue < 110);
end;

function TThumbShapeTest.Find(AImg: TBGRABitmap; out AFilled: Double): TRect;
var
  x, y, n: Integer;
begin
  Result := Rect(MaxInt, MaxInt, -1, -1);
  n := 0;
  for y := 0 to AImg.Height - 1 do
    for x := 0 to AImg.Width - 1 do
      if IsRed(AImg.GetPixel(x, y)) then
      begin
        Inc(n);
        if x < Result.Left then Result.Left := x;
        if y < Result.Top then Result.Top := y;
        if x >= Result.Right then Result.Right := x + 1;
        if y >= Result.Bottom then Result.Bottom := y + 1;
      end;
  if n = 0 then Exit(Rect(0, 0, 0, 0));
  AFilled := n / ((Result.Right - Result.Left) * (Result.Bottom - Result.Top));
end;

{ Breaks when a shape does nothing, or is another one: how long it is, how much of its box it
  fills and whether its corners are in it. }
procedure TThumbShapeTest.EveryShapeIsDrawnAsItsNameSays;
const
  cLong: array[TTyTrackThumbShape] of Integer = (12, 16, 12, 12, 14, 14);
  cLeast: array[TTyTrackThumbShape] of Double = (0.80, 0.72, 1.00, 0.92, 0.42, 0.70);
  cMost: array[TTyTrackThumbShape] of Double = (0.95, 0.85, 1.00, 0.99, 0.62, 0.95);
var
  shape: TTyTrackThumbShape;
  multi, corner: Boolean;
  ppi: Integer;
  img: TBGRABitmap;
  r: TRect;
  filled: Double;
  what: string;
begin
  for shape in TTyTrackThumbShape do
    for multi in Boolean do
      for ppi in TIntegerDynArray.Create(96, 144, 192) do
      begin
        what := Format('%s, %s at %d ppi', [Which(multi),
          GetEnumName(TypeInfo(TTyTrackThumbShape), Ord(shape)), ppi]);
        Setup2(shape);
        img := Shoot(multi, ppi);
        try
          r := Find(img, filled);
          corner := IsRed(img.GetPixel(r.Left, r.Top));
        finally
          img.Free;
        end;
        AssertTrue(Format('%s: %d px long, not %d', [what, r.Right - r.Left, MulDiv(cLong[shape], ppi, 96)]),
          Abs((r.Right - r.Left) - MulDiv(cLong[shape], ppi, 96)) <= 1);
        AssertTrue(Format('%s: fills %.2f of its box', [what, filled]),
          (filled >= cLeast[shape] - 1e-6) and (filled <= cMost[shape] + 1e-6));
        AssertEquals(what + ': a pixel in the corner', shape in [tshRect, tshTriangle], corner);
        if shape = tshCircle then
          AssertTrue(what + ': as high as it is long', Abs((r.Bottom - r.Top) - (r.Right - r.Left)) <= 1);
      end;
end;

procedure TThumbShapeTest.TheTrianglePointsToTheTicks;
var
  o: TTyTrackOrientation;
  marks: TTyTrackTickMark;
  multi, wideFirst: Boolean;
  img: TBGRABitmap;
  r: TRect;
  filled: Double;
  first, last, i, middle: Integer;
  what: string;
begin
  for o in TTyTrackOrientation do
    for marks in TTyTrackTickMark do
      for multi in Boolean do
      begin
        what := Format('%s, orientation %d, marks %d', [Which(multi), Ord(o), Ord(marks)]);
        Setup2(tshTriangle, o, marks);
        img := Shoot(multi);
        try
          r := Find(img, filled);
          first := 0;
          last := 0;
          if o = toHorizontal then
          begin
            for i := r.Left to r.Right - 1 do
            begin
              Inc(first, Ord(IsRed(img.GetPixel(i, r.Top))));
              Inc(last, Ord(IsRed(img.GetPixel(i, r.Bottom - 1))));
            end;
            middle := img.Height div 2;
          end
          else
          begin
            for i := r.Top to r.Bottom - 1 do
            begin
              Inc(first, Ord(IsRed(img.GetPixel(r.Left, i))));
              Inc(last, Ord(IsRed(img.GetPixel(r.Right - 1, i))));
            end;
            middle := img.Width div 2;
          end;
        finally
          img.Free;
        end;
        wideFirst := first > last;
        AssertEquals(Format('%s: its base is above or left, %d and %d', [what, first, last]),
          marks <> ttmTopLeft, wideFirst);
        AssertTrue(what + ': the tip is a tip', (first <= 3) or (last <= 3));
        { the tip is on the track }
        if o = toHorizontal then
          AssertTrue(what + ': it reaches the track', (r.Top <= middle) and (r.Bottom >= middle))
        else
          AssertTrue(what + ': it reaches the track', (r.Left <= middle) and (r.Right >= middle));
      end;
end;

{ Three lines across the way it is dragged, dark on a light thumb and light on a dark one. }
procedure TThumbShapeTest.TheGripHasLinesThatReadOnTheThumb;
const
  { the last two let the bar through: the lines are chosen for their colour all the same }
  cFace: array[0..3] of string = ('#101040', '#E8E8FF', 'rgba(16, 16, 64, 0.9)', 'rgba(255, 255, 255, 0.9)');
var
  o: TTyTrackOrientation;
  multi, light, was, is_: Boolean;
  f: Integer;
  img: TBGRABitmap;
  r: TRect;
  p: TBGRAPixel;
  i, lines, n: Integer;
  what: string;
begin
  for f := 0 to High(cFace) do
    for o in TTyTrackOrientation do
      for multi in Boolean do
      begin
        light := Odd(f);
        what := Format('%s, orientation %d, face %s', [Which(multi), Ord(o), cFace[f]]);
        FCtl.StyleOverride := cCss + 'TyTrackThumb { background: ' + cFace[f] + '; }';
        Setup2(tshGrip, o);
        img := Shoot(multi);
        try
          if multi then r := FMulti.ThumbRect(0) else r := FBar.ThumbRect;
          lines := 0;
          was := False;
          if o = toHorizontal then n := r.Right - r.Left else n := r.Bottom - r.Top;
          for i := 2 to n - 3 do
          begin
            if o = toHorizontal then p := img.GetPixel(r.Left + i, (r.Top + r.Bottom) div 2)
            else p := img.GetPixel((r.Left + r.Right) div 2, r.Top + i);
            if light then is_ := p.red < 100 else is_ := p.red > 180;
            if is_ and not was then Inc(lines);
            was := is_;
          end;
        finally
          img.Free;
        end;
        AssertEquals(what + ': lines', 3, lines);
      end;
end;

procedure TThumbShapeTest.TheTokensSetTheSize;
var
  multi: Boolean;
  img: TBGRABitmap;
  r: TRect;
  filled: Double;
const
  cSize = '--track-thumb-length: 20px; --track-thumb-thickness: 10px;';
begin
  for multi in Boolean do
  begin
    Setup2(tshRect, toHorizontal, ttmBottomRight, cSize);
    img := Shoot(multi);
    try
      r := Find(img, filled);
    finally
      img.Free;
    end;
    AssertEquals(Which(multi) + ': a rectangle, long', 20, r.Right - r.Left);
    AssertEquals(Which(multi) + ': and thick', 10, r.Bottom - r.Top);
    Setup2(tshCircle, toHorizontal, ttmBottomRight, cSize);
    img := Shoot(multi);
    try
      r := Find(img, filled);
    finally
      img.Free;
    end;
    AssertEquals(Which(multi) + ': the circle in it', 10, r.Right - r.Left);
    AssertEquals(Which(multi) + ': is a circle', 10, r.Bottom - r.Top);
    { the corners of a rounded rectangle are the token's, those of a rectangle never }
    Setup2(tshRoundRect, toHorizontal, ttmBottomRight, '--track-thumb-radius: 0px;');
    img := Shoot(multi);
    try
      Find(img, filled);
    finally
      img.Free;
    end;
    AssertEquals(Which(multi) + ': --track-thumb-radius: 0', 1, filled, 1e-6);
    Setup2(tshRect, toHorizontal, ttmBottomRight, '--track-thumb-radius: 6px;');
    img := Shoot(multi);
    try
      Find(img, filled);
    finally
      img.Free;
    end;
    AssertEquals(Which(multi) + ': a rectangle has corners', 1, filled, 1e-6);
  end;
end;

{ render-style: bevel3d squares every corner: a circle was the theme's block then, and a triangle
  in the colour of the form had no edge. }
procedure TThumbShapeTest.ARoundShapeStaysRoundInABevelTheme;
var
  multi: Boolean;
  shape: TTyTrackThumbShape;
  img: TBGRABitmap;
  r: TRect;
  x, y, edge: Integer;
  corner: Boolean;
  what: string;
begin
  { nothing but the thumb is not white }
  FCtl.StyleOverride := 'TyTrackBar { border-width: 0px; padding: 0px; } '
    + 'TyTrackGroove, TyTrackSelection { render-style: flat; background: #FFFFFF; border-width: 0; } '
    + 'TyTrackThumb, TyTrackThumb:hover, TyTrackThumb:active { render-style: bevel3d; background: #C0C0C0; }';
  for shape in [tshCircle, tshRoundRect, tshTriangle] do
    for multi in Boolean do
    begin
      what := Format('%s, shape %d', [Which(multi), Ord(shape)]);
      Setup2(shape);
      img := Shoot(multi);
      try
        edge := 0;
        r := Rect(MaxInt, MaxInt, -1, -1);
        for y := 0 to img.Height - 1 do
          for x := 0 to img.Width - 1 do
          begin
            if img.GetPixel(x, y).red < 240 then
              r := Rect(Min(r.Left, x), Min(r.Top, y), Max(r.Right, x), Max(r.Bottom, y));
            if img.GetPixel(x, y).red < 165 then Inc(edge);
          end;
        AssertTrue(what + ': setup, there is a thumb', r.Right > r.Left);
        corner := img.GetPixel(r.Right, r.Bottom).red < 200;
      finally
        img.Free;
      end;
      AssertTrue(Format('%s: an edge, %d px', [what, edge]), edge >= 20);
      AssertFalse(what + ': not a block', corner);
    end;
end;

procedure TThumbShapeTest.TheFocusRingStaysInTheTriangle;
var
  multi: Boolean;
  plain, ring: TBGRABitmap;
  p: TBGRAPixel;
  x, y, inside, outside: Integer;
begin
  FCtl.StyleOverride := cCss + 'TyTrackThumb:focus { outline: 1px #0000FF; outline-offset: 1px; }';
  Setup2(tshTriangle, toHorizontal, ttmBottomRight, '--track-thumb-length: 22px;');
  for multi in Boolean do
  begin
    FBar.FakeFocus := False;
    FMulti.FakeFocus := False;
    plain := Shoot(multi);
    FBar.FakeFocus := True;
    FMulti.FakeFocus := True;
    ring := Shoot(multi);
    try
      inside := 0;
      outside := 0;
      for y := 0 to ring.Height - 1 do
        for x := 0 to ring.Width - 1 do
        begin
          p := ring.GetPixel(x, y);
          if (p.blue > 120) and (p.red < 140) and (p.green < 60) then
            if plain.GetPixel(x, y).red > 200 then Inc(inside) else Inc(outside);
        end;
    finally
      plain.Free;
      ring.Free;
    end;
    AssertTrue(Format('%s: a ring, %d px', [Which(multi), inside]), inside >= 10);
    AssertEquals(Which(multi) + ': and none of it beside the thumb', 0, outside);
  end;
end;

{ The ring is what says which thumb of several the keys move. The triangle is small: as far in as the
  themes have it the ring was not in it any more, and as thick as they have it, it left nothing of
  the triangle. }
procedure TThumbShapeTest.AFocusedTriangleIsMarkedInEveryTheme;
var
  name, mode, none, what: string;
  multi: Boolean;
  marks: TTyTrackTickMark;
  bare, a, b: TBGRABitmap;
  hit: TRect;
  x, y, mark, plain, focused, beside: Integer;

  function Differs(A1, A2: TBGRABitmap): Boolean;
  var
    p, q: TBGRAPixel;
  begin
    p := A1.GetPixel(x, y);
    q := A2.GetPixel(x, y);
    Result := Abs(p.red - q.red) + Abs(p.green - q.green) + Abs(p.blue - q.blue) > 120;
  end;

begin
  FBar.OnDrawThumb := @Asked;
  FMulti.OnDrawThumb := @Asked;
  TyRegisterBuiltinThemes;
  FCtl.StyleOverride := '';
  none := '';
  for name in TyBuiltinThemeNames do
    for mode in TStringArray.Create('light', 'dark') do
    begin
      FCtl.ThemeName := name;
      FCtl.Mode := mode;
      for marks in TTyTrackTickMark do
        for multi in Boolean do
        begin
          what := Format('%s %s, %s, marks %d', [name, mode, Which(multi), Ord(marks)]);
          Setup2(tshTriangle, toHorizontal, marks);
          FBar.TickStyle := ttsAuto;
          FMulti.TickStyle := ttsAuto;
          FBar.FakeFocus := False;
          FMulti.FakeFocus := False;
          FTake := False;
          a := Shoot(multi);
          FBar.FakeFocus := True;
          FMulti.FakeFocus := True;
          b := Shoot(multi);
          FTake := True;
          bare := Shoot(multi);                     // the bar without its thumb
          try
            if multi then hit := FMulti.ThumbRect(0) else hit := FBar.ThumbRect;
            mark := 0;
            plain := 0;
            focused := 0;
            beside := 0;
            for y := 4 to a.Height - 5 do          // not the ring round the whole bar
              for x := 4 to a.Width - 5 do
              begin
                if Differs(a, b) then Inc(mark);
                if Differs(a, bare) then Inc(plain);
                if Differs(b, bare) then
                begin
                  Inc(focused);
                  if not PtInRect(hit, Point(x, y)) then Inc(beside);
                end;
              end;
          finally
            a.Free;
            b.Free;
            bare.Free;
          end;
          if (mark < 8) or (focused * 2 < plain) or (beside > 0) then
            none := none + Format('%s: the mark %d px, the thumb %d of %d px, %d beside it',
              [what, mark, focused, plain, beside]) + LineEnding;
        end;
    end;
  AssertEquals('marked, and still a triangle', '', none);
end;

{ Three lines and the ring have no room beside each other in the 14 px of the thumb: they ran into
  one another. Nor may a line meet the ring at its ends, where ticks on both sides leave a low
  thumb. Red is the face, white the ring and the lines. }
procedure TThumbShapeTest.TheGripKeepsClearOfTheFocusRing;
var
  multi: Boolean;
  marks: TTyTrackTickMark;
  img: TBGRABitmap;
  r: TRect;
  mx, my: Integer;
  filled: Double;
  what: string;

  { how thick the ring is, going in from AX, AY on the edge of the thumb }
  function RingFrom(AX, AY, ADX, ADY: Integer): Integer;
  begin
    Result := 0;
    while PtInRect(r, Point(AX, AY)) and (img.GetPixel(AX, AY).green < 128) do
    begin
      Inc(AX, ADX);
      Inc(AY, ADY);
    end;
    while PtInRect(r, Point(AX, AY)) and (img.GetPixel(AX, AY).green >= 128) do
    begin
      Inc(Result);
      Inc(AX, ADX);
      Inc(AY, ADY);
    end;
  end;

begin
  FCtl.StyleOverride := cRest + 'TyTrackThumb, TyTrackThumb:hover, TyTrackThumb:active, '
    + 'TyTrackThumb:focus { background: #FF0000; border-width: 0; outline: 2px #FFFFFF; outline-offset: 2px; }';
  FBar.FakeFocus := True;
  FMulti.FakeFocus := True;
  for marks in TTyTrackTickMark do
    for multi in Boolean do
    begin
      what := Format('%s, marks %d', [Which(multi), Ord(marks)]);
      Setup2(tshGrip, toHorizontal, marks);
      FBar.TickStyle := ttsAuto;
      FMulti.TickStyle := ttsAuto;
      img := Shoot(multi);
      try
        r := Find(img, filled);
        AssertEquals(what + ': setup, the thumb', 14, r.Right - r.Left);
        mx := (r.Left + r.Right - 1) div 2;
        my := (r.Top + r.Bottom) div 2;
        AssertEquals(what + ': from the left', 2, RingFrom(r.Left, my, 1, 0));
        AssertEquals(what + ': from the right', 2, RingFrom(r.Right - 1, my, -1, 0));
        AssertEquals(what + ': from above', 2, RingFrom(mx, r.Top, 0, 1));
        AssertEquals(what + ': from below', 2, RingFrom(mx, r.Bottom - 1, 0, -1));
      finally
        img.Free;
      end;
    end;
end;

procedure TThumbShapeTest.Asked(Sender: TObject; APainter: TTyPainter; AIndex: Integer;
  const ARect: TRect; const AStyle: TTyStyleSet; AStates: TTyStateSet; var ADefaultDraw: Boolean);
begin
  FAsked := ARect;
  FAskedRadius := AStyle.BorderRadius;
  ADefaultDraw := not FTake;
end;

procedure TThumbShapeTest.TheEventComesFirstAndSeesTheShape;
var
  multi: Boolean;
  img: TBGRABitmap;
  r: TRect;
  filled: Double;
begin
  FBar.OnDrawThumb := @Asked;
  FMulti.OnDrawThumb := @Asked;
  for multi in Boolean do
  begin
    Setup2(tshCircle);
    FTake := False;
    img := Shoot(multi);
    try
      r := Find(img, filled);
    finally
      img.Free;
    end;
    AssertEquals(Which(multi) + ': the rectangle the circle is in, left', r.Left, FAsked.Left);
    AssertEquals(Which(multi) + ': top', r.Top, FAsked.Top);
    AssertEquals(Which(multi) + ': right', r.Right, FAsked.Right);
    AssertEquals(Which(multi) + ': bottom', r.Bottom, FAsked.Bottom);
    Setup2(tshRect);
    Shoot(multi).Free;
    AssertEquals(Which(multi) + ': the corners of a rectangle', 0, FAskedRadius);
    FTake := True;
    img := Shoot(multi);
    try
      AssertTrue(Which(multi) + ': the handler took it', IsRectEmpty(Find(img, filled)));
    finally
      img.Free;
    end;
  end;
end;

procedure TThumbShapeTest.TheThumbToGrabIsAsLongAsTheOneDrawn;
var
  shape: TTyTrackThumbShape;
  multi: Boolean;
  img: TBGRABitmap;
  drawn, hit: TRect;
  filled: Double;
  what: string;
begin
  for shape in TTyTrackThumbShape do
    for multi in Boolean do
    begin
      what := Format('%s, shape %d', [Which(multi), Ord(shape)]);
      Setup2(shape);
      img := Shoot(multi);
      try
        drawn := Find(img, filled);
      finally
        img.Free;
      end;
      if multi then hit := FMulti.ThumbRect(0) else hit := FBar.ThumbRect;
      AssertTrue(Format('%s: drawn %d..%d, to grab %d..%d', [what, drawn.Left, drawn.Right, hit.Left,
        hit.Right]), (Abs(hit.Left - drawn.Left) <= 1) and (Abs(hit.Right - drawn.Right) <= 1));
    end;
end;

procedure TThumbShapeTest.AutoSizeMakesRoomForTheShape;
var
  multi: Boolean;
  w, plain, round: Integer;
begin
  for multi in Boolean do
  begin
    Setup2(tshTheme);
    if multi then FMulti.GetPreferredSize(w, plain, True) else FBar.GetPreferredSize(w, plain, True);
    Setup2(tshCircle);
    if multi then FMulti.GetPreferredSize(w, round, True) else FBar.GetPreferredSize(w, round, True);
    AssertEquals(Which(multi) + ': a circle is 16 across, the theme''s thumb asks for 12', plain + 4, round);
  end;
end;

procedure TThumbShapeTest.ItIsPublishedOnEveryTrackBar;
type
  TTyBarClass = class of TControl;
const
  cBars: array[0..3] of TTyBarClass = (TTyTrackBar, TTyRangeTrackBar, TTyMultiTrackBar,
    TTyGradientTrackBar);
var
  k: TTyBarClass;
  c: TControl;
  info: PPropInfo;
begin
  for k in cBars do
  begin
    info := GetPropInfo(k, 'ThumbShape');
    AssertNotNull(k.ClassName, info);
    c := k.Create(nil);
    try
      AssertEquals(k.ClassName + ': as the theme says', Ord(tshTheme), GetOrdProp(c, info));
      AssertFalse(k.ClassName + ': which is not stored', IsStoredProp(c, info) and (info^.Default <> Ord(tshTheme)));
      SetOrdProp(c, info, Ord(tshGrip));
      AssertEquals(k.ClassName + ': set', Ord(tshGrip), GetOrdProp(c, info));
    finally
      c.Free;
    end;
  end;
end;

procedure TThumbShapeTest.SettingItRepaints;
begin
  FBar.Repaints := 0;
  FMulti.Repaints := 0;
  FBar.ThumbShape := tshGrip;
  FMulti.ThumbShape := tshGrip;
  AssertTrue(FBar.Repaints > 0);
  AssertTrue(FMulti.Repaints > 0);
  FBar.Repaints := 0;
  FBar.ThumbShape := tshGrip;
  AssertEquals('the same again', 0, FBar.Repaints);
end;

initialization
  RegisterTest(TThumbShapeTest);
end.
