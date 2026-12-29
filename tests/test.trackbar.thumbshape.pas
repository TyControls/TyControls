unit test.trackbar.thumbshape;

{ #801: ThumbShape. The thumb is red and nothing else is, so a picture says where it is and what
  shape it has. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Math, TypInfo, Controls, Graphics, LCLType, LCLIntf, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.Painter,
  tyControls.TrackBar, tyControls.BuiltinThemes;

type
  TShapeBar = class(TTyTrackBar)
  public
    Repaints: Integer;
    procedure Invalidate; override;
    procedure Shot(ACanvas: TCanvas; const R: TRect; APPI: Integer);
  end;

  TThumbShapeTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FBar: TShapeBar;
    procedure SetBar(AShape: TTyTrackThumbShape; AOrientation: TTyTrackOrientation = toHorizontal;
      AMarks: TTyTrackTickMark = ttmBottomRight; const AOverride: string = '');
    function Shoot(APPI: Integer = 96): TBGRABitmap;
    { The box of the pixels that are more red than not, and how much of it they fill. }
    function Find(AImg: TBGRABitmap; out AFilled: Double): TRect;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure EveryShapeIsDrawnAsItsNameSays;
    procedure EveryShapeIsTheSameOnAScaledScreen;
    procedure TheTrianglePointsToTheTicks;
    procedure TheTriangleTakesEveryBackground;
    procedure TheTrianglesBorderStaysInIt;
    procedure TheGripHasLinesThatReadOnTheThumb;
    procedure AShortGripHasOneLine;
    procedure TheTokensSetTheSize;
    procedure ARoundShapeStaysRoundInABevelTheme;
    procedure EveryShapeShowsInEveryTheme;
    procedure TheThumbToGrabIsAsLongAsTheOneDrawn;
    procedure AutoSizeMakesRoomForTheShape;
    procedure ItIsPublishedAndTheThemesByDefault;
    procedure SettingItRepaints;
  end;

implementation

const
  cRest = 'TyTrackBar { color: #000000; border-width: 0px; padding: 0px; } '
    + 'TyTrackGroove { background: #606060; } ';
  cCss = cRest + 'TyTrackThumb, TyTrackThumb:hover, TyTrackThumb:active '
    + '{ background: #FF0000; border-width: 0; border-radius: 9px; } ';

procedure TShapeBar.Invalidate;
begin
  inherited Invalidate;
  Inc(Repaints);
end;

procedure TShapeBar.Shot(ACanvas: TCanvas; const R: TRect; APPI: Integer);
begin
  RenderTo(ACanvas, R, APPI);
end;

procedure TThumbShapeTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.StyleOverride := cCss;
  FBar := TShapeBar.Create(nil);
  FBar.Controller := FCtl;
  FBar.Position := 50;
end;

procedure TThumbShapeTest.TearDown;
begin
  FreeAndNil(FBar);
  FreeAndNil(FCtl);
end;

procedure TThumbShapeTest.SetBar(AShape: TTyTrackThumbShape; AOrientation: TTyTrackOrientation;
  AMarks: TTyTrackTickMark; const AOverride: string);
begin
  FBar.ThumbShape := AShape;
  FBar.Orientation := AOrientation;
  FBar.TickMarks := AMarks;
  FBar.TickStyle := ttsNone;
  FBar.StyleOverride := AOverride;
end;

function TThumbShapeTest.Shoot(APPI: Integer): TBGRABitmap;
var
  bmp: TBitmap;
  r: TRect;
begin
  FBar.Font.PixelsPerInch := APPI;
  if FBar.Orientation = toVertical then
    r := Rect(0, 0, MulDiv(30, APPI, 96), MulDiv(200, APPI, 96))
  else
    r := Rect(0, 0, MulDiv(200, APPI, 96), MulDiv(30, APPI, 96));
  FBar.SetBounds(0, 0, r.Right, r.Bottom);
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf24bit;
    bmp.SetSize(r.Right, r.Bottom);
    bmp.Canvas.Brush.Color := clWhite;
    bmp.Canvas.FillRect(r);
    FBar.Shot(bmp.Canvas, r, APPI);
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
  AFilled := 0;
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
  corner: Boolean;
  ppi: Integer;
  img: TBGRABitmap;
  r: TRect;
  filled: Double;
  what: string;
begin
  for shape in TTyTrackThumbShape do
    for ppi in TIntegerDynArray.Create(96, 144, 192) do
    begin
      what := Format('%s at %d ppi', [GetEnumName(TypeInfo(TTyTrackThumbShape), Ord(shape)), ppi]);
      SetBar(shape);
      img := Shoot(ppi);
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

{ A Retina screen draws in layout pixels on a layer of twice as many: a shape drawn by other means
  than the painter's rectangles is easily half the size there, or in another place. }
procedure TThumbShapeTest.EveryShapeIsTheSameOnAScaledScreen;
var
  shape: TTyTrackThumbShape;
  img: TBGRABitmap;
  one, two: TRect;
  f1, f2: Double;
  what: string;
begin
  for shape in TTyTrackThumbShape do
  begin
    what := GetEnumName(TypeInfo(TTyTrackThumbShape), Ord(shape));
    SetBar(shape);
    img := Shoot;
    try
      one := Find(img, f1);
    finally
      img.Free;
    end;
    TyForceDeviceScaleForTest(2, False);
    try
      img := Shoot;
    finally
      TyForceDeviceScaleForTest(0, False);
    end;
    try
      two := Find(img, f2);
    finally
      img.Free;
    end;
    AssertTrue(Format('%s: %d,%d..%d,%d and %d,%d..%d,%d', [what, one.Left, one.Top, one.Right,
      one.Bottom, two.Left, two.Top, two.Right, two.Bottom]),
      (Abs(one.Left - two.Left) <= 1) and (Abs(one.Top - two.Top) <= 1)
      and (Abs(one.Right - two.Right) <= 1) and (Abs(one.Bottom - two.Bottom) <= 1));
    AssertEquals(what + ': as full', f1, f2, 0.1);
  end;
end;

procedure TThumbShapeTest.TheTrianglePointsToTheTicks;
var
  o: TTyTrackOrientation;
  marks: TTyTrackTickMark;
  img: TBGRABitmap;
  r: TRect;
  filled: Double;
  first, last, i, middle: Integer;
  what: string;
begin
  for o in TTyTrackOrientation do
    for marks in TTyTrackTickMark do
    begin
      what := Format('orientation %d, marks %d', [Ord(o), Ord(marks)]);
      SetBar(tshTriangle, o, marks);
      img := Shoot;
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
      AssertEquals(Format('%s: its base is above or left, %d and %d', [what, first, last]),
        marks <> ttmTopLeft, first > last);
      AssertTrue(what + ': the tip is a tip', (first <= 3) or (last <= 3));
      { the tip is on the track }
      if o = toHorizontal then
        AssertTrue(what + ': it reaches the track', (r.Top <= middle) and (r.Bottom >= middle))
      else
        AssertTrue(what + ': it reaches the track', (r.Left <= middle) and (r.Right >= middle));
    end;
end;

{ A theme may paint the thumb with a gradient or a picture: the triangle is cut out of the same one
  the rectangle shows. A triangle that knew plain colours only was not there at all. }
procedure TThumbShapeTest.TheTriangleTakesEveryBackground;
const
  cKind: array[0..3] of string = ('a colour', 'a gradient', 'one with stops', 'a picture');
  cSize = '--track-thumb-length: 24px;';
var
  pic, what: string;
  art, whole, tri: TBGRABitmap;
  hit: TRect;
  kind, scale, x, y, same, other, half: Integer;
  css: array[0..3] of string;
  p, q: TBGRAPixel;
begin
  pic := GetTempDir(False) + 'ty_thumbshape_' + IntToStr(GetProcessID) + '.png';
  art := TBGRABitmap.Create(24, 30, BGRA(255, 160, 0));
  try
    art.FillRect(0, 0, 12, 30, BGRA(160, 0, 255), dmSet);
    art.FillRect(0, 0, 24, 5, BGRA(0, 120, 60), dmSet);
    art.SaveToFile(pic);
  finally
    art.Free;
  end;
  try
    css[0] := 'background: #C02040';
    css[1] := 'background: linear-gradient(0deg, #C00000, #0000C0)';
    css[2] := 'background: linear-gradient(45deg, #C00000 20%, #00A000 50%, #0000C0 80%)';
    css[3] := 'background-image: url(' + StringReplace(pic, '\', '/', [rfReplaceAll]) + ')';
    for kind := 0 to High(cKind) do
      for scale := 1 to 2 do
      begin
        what := Format('%s at scale %d', [cKind[kind], scale]);
        FCtl.StyleOverride := cCss + 'TyTrackThumb { ' + css[kind] + '; }';
        TyForceDeviceScaleForTest(scale, False);
        whole := nil;
        tri := nil;
        try
          SetBar(tshRect, toHorizontal, ttmBottomRight, cSize);
          whole := Shoot;
          SetBar(tshTriangle, toHorizontal, ttmBottomRight, cSize);
          tri := Shoot;
          hit := FBar.ThumbRect;
          AssertTrue(what + ': setup, the thumb is there', whole.GetPixel(hit.Left + 12, 8).green < 200);
          p := whole.GetPixel(hit.Left + 4, 8);
          q := whole.GetPixel(hit.Left + 19, 8);
          AssertEquals(what + ': setup, more than one colour', kind > 0,
            Abs(p.red - q.red) + Abs(p.blue - q.blue) > 60);
          same := 0;
          other := 0;
          { the rows of the triangle, less two px along its sides }
          for y := 1 to 12 do
          begin
            half := Round(12 * (1 - y / 18.6)) - 2;
            for x := hit.Left + 12 - half to hit.Left + 12 + half - 1 do
            begin
              p := whole.GetPixel(x, y);
              q := tri.GetPixel(x, y);
              if Abs(p.red - q.red) + Abs(p.green - q.green) + Abs(p.blue - q.blue) <= 9 then Inc(same)
              else Inc(other);
            end;
          end;
        finally
          TyForceDeviceScaleForTest(0, False);
          whole.Free;
          tri.Free;
        end;
        AssertTrue(Format('%s: setup, %d px looked at', [what, same + other]), same + other > 100);
        AssertEquals(what + ': px that are not the rectangle''s', 0, other);
      end;
  finally
    DeleteFile(pic);
  end;
end;

{ The border of the theme, all of it inside the triangle, also one that is too thick for it. }
procedure TThumbShapeTest.TheTrianglesBorderStaysInIt;
var
  width, x, y, inside, outside: Integer;
  plain, edged: TBGRABitmap;
  p: TBGRAPixel;
begin
  for width in TIntegerDynArray.Create(1, 2, 12) do
  begin
    FCtl.StyleOverride := cCss;
    SetBar(tshTriangle, toHorizontal, ttmBottomRight, '--track-thumb-length: 22px;');
    plain := Shoot;
    FCtl.StyleOverride := cCss + Format('TyTrackThumb { border: %dpx solid #0000FF; }', [width]);
    edged := Shoot;
    try
      inside := 0;
      outside := 0;
      for y := 0 to edged.Height - 1 do
        for x := 0 to edged.Width - 1 do
        begin
          p := edged.GetPixel(x, y);
          if (p.blue > 120) and (p.red < 140) and (p.green < 60) then
            if plain.GetPixel(x, y).green < 200 then Inc(inside) else Inc(outside);
        end;
    finally
      plain.Free;
      edged.Free;
    end;
    AssertTrue(Format('%d px wide: %d px of it', [width, inside]), inside >= 20);
    AssertEquals(Format('%d px wide: none of it beside the thumb', [width]), 0, outside);
  end;
end;

{ Three lines across the way it is dragged, dark on a light thumb and light on a dark one. }
procedure TThumbShapeTest.TheGripHasLinesThatReadOnTheThumb;
const
  { two let the bar through: the lines are chosen for their colour all the same }
  cFace: array[0..4] of string = ('#101040', '#E8E8FF', 'rgba(16, 16, 64, 0.9)',
    'rgba(255, 255, 255, 0.9)', 'linear-gradient(90deg, #101040, #202060)');
var
  o: TTyTrackOrientation;
  light, was, is_: Boolean;
  f, i, lines, n: Integer;
  img: TBGRABitmap;
  r: TRect;
  p: TBGRAPixel;
  what: string;
begin
  for f := 0 to High(cFace) do
    for o in TTyTrackOrientation do
    begin
      light := Odd(f);
      what := Format('orientation %d, face %s', [Ord(o), cFace[f]]);
      FCtl.StyleOverride := cCss + 'TyTrackThumb { background: ' + cFace[f] + '; }';
      SetBar(tshGrip, o);
      img := Shoot;
      try
        r := FBar.ThumbRect;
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

{ Where three would run into the ends. }
procedure TThumbShapeTest.AShortGripHasOneLine;
var
  img: TBGRABitmap;
  r: TRect;
  i, lines: Integer;
  was, is_: Boolean;
begin
  FCtl.StyleOverride := cCss + 'TyTrackThumb { background: #101040; }';
  SetBar(tshGrip, toHorizontal, ttmBottomRight, '--track-thumb-length: 8px;');
  img := Shoot;
  try
    r := FBar.ThumbRect;
    AssertEquals('setup: a short one', 8, r.Right - r.Left);
    lines := 0;
    was := False;
    for i := r.Left + 1 to r.Right - 2 do
    begin
      is_ := img.GetPixel(i, (r.Top + r.Bottom) div 2).red > 180;
      if is_ and not was then Inc(lines);
      was := is_;
    end;
  finally
    img.Free;
  end;
  AssertEquals(1, lines);
end;

procedure TThumbShapeTest.TheTokensSetTheSize;
var
  img: TBGRABitmap;
  r: TRect;
  filled: Double;

  procedure Look(AShape: TTyTrackThumbShape; const AOverride: string);
  begin
    SetBar(AShape, toHorizontal, ttmBottomRight, AOverride);
    img := Shoot;
    try
      r := Find(img, filled);
    finally
      img.Free;
    end;
  end;

const
  cSize = '--track-thumb-length: 20px; --track-thumb-thickness: 10px;';
begin
  Look(tshRect, cSize);
  AssertEquals('a rectangle, long', 20, r.Right - r.Left);
  AssertEquals('and thick', 10, r.Bottom - r.Top);
  Look(tshCircle, cSize);
  AssertEquals('the circle in it', 10, r.Right - r.Left);
  AssertEquals('is a circle', 10, r.Bottom - r.Top);
  AssertEquals('in the middle of the thumb', (FBar.ThumbRect.Left + FBar.ThumbRect.Right) div 2,
    (r.Left + r.Right) div 2);
  { the corners of a rounded rectangle and a grip are the token's, those of a rectangle never }
  Look(tshRoundRect, '--track-thumb-radius: 0px;');
  AssertEquals('--track-thumb-radius: 0', 1, filled, 1e-6);
  Look(tshRect, '--track-thumb-radius: 6px;');
  AssertEquals('a rectangle has corners', 1, filled, 1e-6);
end;

{ render-style: bevel3d squares every corner: a circle was the theme's block then, and a triangle
  in the colour of the form had no edge. }
procedure TThumbShapeTest.ARoundShapeStaysRoundInABevelTheme;
var
  shape: TTyTrackThumbShape;
  img: TBGRABitmap;
  r: TRect;
  x, y, edge: Integer;
  corner: Boolean;
  what: string;
begin
  { nothing but the thumb is not white }
  FCtl.StyleOverride := 'TyTrackBar { border-width: 0px; padding: 0px; } '
    + 'TyTrackGroove { render-style: flat; background: #FFFFFF; border-width: 0; } '
    + 'TyTrackThumb, TyTrackThumb:hover, TyTrackThumb:active { render-style: bevel3d; background: #C0C0C0; }';
  for shape in [tshCircle, tshRoundRect, tshTriangle] do
  begin
    what := Format('shape %d', [Ord(shape)]);
    SetBar(shape);
    img := Shoot;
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

{ Whatever a theme does to its thumb, each shape stands out from the bar and is another picture
  than the theme's own. }
procedure TThumbShapeTest.EveryShapeShowsInEveryTheme;
var
  name, mode, none: string;
  shape: TTyTrackThumbShape;
  marks: TTyTrackTickMark;
  shots: array[TTyTrackThumbShape] of TBGRABitmap;
  bare: TBGRABitmap;
  hit: TRect;
  x, y, seen, other: Integer;

  function Differs(A1, A2: TBGRABitmap): Boolean;
  var
    p, q: TBGRAPixel;
  begin
    p := A1.GetPixel(x, y);
    q := A2.GetPixel(x, y);
    Result := Abs(p.red - q.red) + Abs(p.green - q.green) + Abs(p.blue - q.blue) > 90;
  end;

begin
  TyRegisterBuiltinThemes;
  none := '';
  for name in TyBuiltinThemeNames do
    for mode in TStringArray.Create('light', 'dark') do
      for marks in TTyTrackTickMark do
      begin
        FCtl.StyleOverride := '';
        FCtl.ThemeName := name;
        FCtl.Mode := mode;
        for shape in TTyTrackThumbShape do
        begin
          SetBar(shape, toHorizontal, marks);
          FBar.TickStyle := ttsAuto;
          FBar.Frequency := 0;             // the room for the ticks, and none in the picture
          shots[shape] := Shoot;
        end;
        hit := FBar.ThumbRect;
        InflateRect(hit, 4, 0);
        { the bar without a thumb }
        FCtl.StyleOverride := 'TyTrackThumb { render-style: flat; background: none; border-width: 0; }';
        SetBar(tshTheme, toHorizontal, marks);
        FBar.TickStyle := ttsAuto;
        bare := Shoot;
        try
          for shape in TTyTrackThumbShape do
          begin
            seen := 0;
            other := 0;
            for y := 0 to bare.Height - 1 do
              for x := hit.Left to hit.Right - 1 do
              begin
                if Differs(shots[shape], bare) then Inc(seen);
                if Differs(shots[shape], shots[tshTheme]) then Inc(other);
              end;
            if (seen < 25) or ((shape in [tshCircle, tshTriangle, tshGrip]) and (other < 6)) then
              none := none + Format('%s %s, marks %d, %s: %d px of it, %d other than the theme''s',
                [name, mode, Ord(marks), GetEnumName(TypeInfo(TTyTrackThumbShape), Ord(shape)), seen,
                other]) + LineEnding;
          end;
        finally
          bare.Free;
          for shape in TTyTrackThumbShape do shots[shape].Free;
        end;
      end;
  AssertEquals('', none);
end;

procedure TThumbShapeTest.TheThumbToGrabIsAsLongAsTheOneDrawn;
var
  shape: TTyTrackThumbShape;
  img: TBGRABitmap;
  drawn, hit: TRect;
  filled: Double;
  at: Integer;
begin
  for shape in TTyTrackThumbShape do
    for at in TIntegerDynArray.Create(0, 50, 100) do
    begin
      SetBar(shape);
      FBar.Position := at;
      img := Shoot;
      try
        drawn := Find(img, filled);
      finally
        img.Free;
      end;
      hit := FBar.ThumbRect;
      AssertTrue(Format('shape %d at %d: drawn %d..%d, to grab %d..%d', [Ord(shape), at, drawn.Left,
        drawn.Right, hit.Left, hit.Right]),
        (Abs(hit.Left - drawn.Left) <= 1) and (Abs(hit.Right - drawn.Right) <= 1));
    end;
end;

procedure TThumbShapeTest.AutoSizeMakesRoomForTheShape;
var
  w, plain, round: Integer;
begin
  SetBar(tshTheme);
  FBar.GetPreferredSize(w, plain, True);
  SetBar(tshCircle);
  FBar.GetPreferredSize(w, round, True);
  AssertEquals('a circle is 16 across, the theme''s thumb asks for 12', plain + 4, round);
end;

procedure TThumbShapeTest.ItIsPublishedAndTheThemesByDefault;
var
  info: PPropInfo;
begin
  info := GetPropInfo(TTyTrackBar, 'ThumbShape');
  AssertNotNull('published', info);
  AssertEquals('as the theme says', Ord(tshTheme), GetOrdProp(FBar, info));
  AssertEquals('which is not stored', Ord(tshTheme), info^.Default);
  SetOrdProp(FBar, info, Ord(tshGrip));
  AssertEquals('set', Ord(tshGrip), Ord(FBar.ThumbShape));
end;

procedure TThumbShapeTest.SettingItRepaints;
begin
  FBar.Repaints := 0;
  FBar.ThumbShape := tshGrip;
  AssertTrue(FBar.Repaints > 0);
  FBar.Repaints := 0;
  FBar.ThumbShape := tshGrip;
  AssertEquals('the same again', 0, FBar.Repaints);
end;

initialization
  RegisterTest(TThumbShapeTest);
end.
