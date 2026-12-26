unit test.painter.layerdraw;
{$mode objfpc}{$H+}

{ #626: how a painter's layer gets onto the canvas. On Win32 it goes from the layer's own pixels,
  rows that are clear, solid or mixed each their own way, and lands with the same pixels as
  BGRA's Draw puts there, which has LCL copy the bitmap twice on the way. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Graphics, LCLType, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.PlatformWS
  {$IFDEF LCLWin32}, tyControls.Win32Layer{$ENDIF};

type
  TTyLayerDrawTest = class(TTestCase)
  private
    { the kinds of layer a control ends a paint with }
    function MakeLayer(AW, AH, AKind: Integer): TBGRABitmap;
    { a ground with something on it, so that a blend shows }
    function MakeGround(AW, AH: Integer; AFormat: TPixelFormat): TBitmap;
    function Differences(A, B: TBitmap): Integer;
    procedure CheckLandsAlike(AFormat: TPixelFormat; const AFormatName: string);
  published
    procedure TestALayerLandsAsBGRADrawsItOn24Bits;
    procedure TestALayerLandsAsBGRADrawsItOn32Bits;
    procedure TestALayerLandsAsBGRADrawsItOnADeviceBitmap;
    procedure TestAPainterPutsItsLayerDownStraightFromItsPixels;
    procedure TestWhatTheSystemDrewOnTheLayerLandsToo;
    procedure TestAClearLayerIsNotDrawn;
    procedure TestACanvasWithAnotherCopyModeIsDrawnTheUsualWay;
    procedure TestAMirroredCanvasIsDrawnTheUsualWay;
    procedure TestAScaledCanvasIsDrawnTheUsualWay;
    procedure TestALayerTheCallerKeepsIsNotChanged;
    procedure TestALayerTheCallerKeepsIsNotFaded;
    procedure TestAnEmptyRectangleLandsNothing;
    procedure TestABitmapSharedWithAnotherIsDrawnOnItsOwnCopy;
    procedure TestASmallBitmapGoesTheSameWay;
    procedure TestAStretchedOrOpaqueBitmapIsDrawnByBGRA;
  end;

implementation

const
  cKindCount = 12;
  cKindNames: array[0..cKindCount - 1] of string = ('rounded body', 'opaque', 'translucent body',
    'nothing drawn', 'one clear pixel in an opaque layer', 'soft shadow', 'solid bands, wide and narrow',
    'one pixel at the bottom right', 'noise', 'a stripe every other row', 'clear with a solid middle',
    'opaque but for the last pixel of each row');

function TTyLayerDrawTest.MakeLayer(AW, AH, AKind: Integer): TBGRABitmap;
var
  x, y: Integer;
begin
  Result := TBGRABitmap.Create(AW, AH);
  Result.Fill(BGRAPixelTransparent);
  case AKind of
    0: Result.FillRoundRectAntialias(0, 0, AW - 1, AH - 1, 6, 6, BGRA(40, 110, 220, 255));
    1: Result.Fill(BGRA(245, 246, 248, 255));
    2:
      begin
        Result.Fill(BGRA(245, 246, 248, 255));
        Result.FillRect(4, 4, AW - 4, AH - 4, BGRA(200, 30, 30, 120), dmSet);
      end;
    3: ;   // all clear
    4:
      begin
        Result.Fill(BGRA(10, 200, 90, 255));
        { clear, with a colour left in it: written raw, as an erase leaves a pixel }
        PLongWord(Result.ScanLine[AH div 2] + AW div 2)^ := $00FFFFFF;
        Result.InvalidateBitmap;
      end;
    5: Result.FillEllipseAntialias(AW / 2, AH / 2, AW / 2 - 2, AH / 2 - 2, BGRA(0, 0, 0, 40));
    6:
      begin
        { from the top: clear, solid, translucent, a few clear rows, solid to the end; the solid
          rows are not all one colour, so that a row put down in the wrong place shows }
        y := AH div 8;
        for x := y to AH div 2 - 1 do
          Result.FillRect(0, x, AW, x + 1, BGRA(x and 255, (x * 5) and 255, 40, 255), dmSet);
        Result.FillRect(0, AH div 2, AW, AH div 2 + AH div 8, BGRA(200, 30, 30, 120), dmSet);
        for x := AH div 2 + AH div 8 + 3 to AH - 1 do
          Result.FillRect(0, x, AW, x + 1, BGRA(90, x and 255, (x * 3) and 255, 255), dmSet);
      end;
    7: Result.SetPixel(AW - 1, AH - 1, BGRA(9, 8, 7, 255));
    8:
      for y := 0 to AH - 1 do
        for x := 0 to AW - 1 do
          PLongWord(Result.ScanLine[y] + x)^ := LongWord(x * 2654435761 + y * 40503 + (x * y) * 97);
    9:
      for y := 0 to AH - 1 do
        if Odd(y) then Result.FillRect(0, y, AW, y + 1, BGRA(20, 120, y and 255, 255), dmSet);
    10: Result.FillRect(0, AH div 3, AW, AH - AH div 3, BGRA(20, 120, 220, 255), dmSet);
    11:
      begin
        Result.Fill(BGRA(10, 200, 90, 255));
        for y := 0 to AH - 1 do Result.SetPixel(AW - 1, y, BGRA(200, 100, 0, 77));
      end;
  end;
  Result.InvalidateBitmap;
end;

function TTyLayerDrawTest.MakeGround(AW, AH: Integer; AFormat: TPixelFormat): TBitmap;
var
  x: Integer;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := AFormat;
  Result.SetSize(AW, AH);
  for x := 0 to AW - 1 do
  begin
    Result.Canvas.Pen.Color := RGBToColor((x * 7) and 255, (x * 3) and 255, 200);
    Result.Canvas.Line(x, 0, x, AH);
  end;
end;

function TTyLayerDrawTest.Differences(A, B: TBitmap): Integer;
var
  ba, bb: TBGRABitmap;
  i: Integer;
  pa, pb: PBGRAPixel;
begin
  Result := 0;
  ba := TBGRABitmap.Create(A);
  bb := TBGRABitmap.Create(B);
  try
    if (ba.Width <> bb.Width) or (ba.Height <> bb.Height) then Exit(-1);
    pa := ba.Data;
    pb := bb.Data;
    for i := 0 to ba.NbPixels - 1 do
    begin
      if PLongWord(pa)^ <> PLongWord(pb)^ then Inc(Result);
      Inc(pa);
      Inc(pb);
    end;
  finally
    ba.Free;
    bb.Free;
  end;
end;

procedure TTyLayerDrawTest.CheckLandsAlike(AFormat: TPixelFormat; const AFormatName: string);
const
  { the last two are larger than what goes to the canvas in one piece, and one of them is wider
    than most windows }
  cSizes: array[0..4, 0..1] of Integer = ((88, 30), (301, 77), (640, 700), (3000, 120), (1, 1));
var
  k, s, w, h: Integer;
  usual, straight: TBitmap;
  layer: TBGRABitmap;
begin
  for s := 0 to High(cSizes) do
    for k := 0 to cKindCount - 1 do
    begin
      w := cSizes[s, 0];
      h := cSizes[s, 1];
      usual := MakeGround(w + 20, h + 20, AFormat);
      straight := MakeGround(w + 20, h + 20, AFormat);
      try
        layer := MakeLayer(w, h, k);
        try
          layer.Draw(usual.Canvas, 10, 7, False);
        finally
          layer.Free;
        end;
        layer := MakeLayer(w, h, k);
        try
          TyDrawLayer(straight.Canvas, layer, 10, 7);
        finally
          layer.Free;
        end;
        AssertEquals(Format('%s, %dx%d on %s: pixels that differ from BGRA''s Draw',
          [cKindNames[k], w, h, AFormatName]), 0, Differences(usual, straight));
      finally
        usual.Free;
        straight.Free;
      end;
    end;
end;

procedure TTyLayerDrawTest.TestALayerLandsAsBGRADrawsItOn24Bits;
begin
  CheckLandsAlike(pf24bit, 'pf24bit');
end;

procedure TTyLayerDrawTest.TestALayerLandsAsBGRADrawsItOn32Bits;
begin
  CheckLandsAlike(pf32bit, 'pf32bit');
end;

procedure TTyLayerDrawTest.TestALayerLandsAsBGRADrawsItOnADeviceBitmap;
begin
  CheckLandsAlike(pfDevice, 'pfDevice');
end;

procedure TTyLayerDrawTest.TestAPainterPutsItsLayerDownStraightFromItsPixels;
{$IFDEF LCLWin32}
var
  target, usual: TBitmap;
  p: TTyPainter;
  fill: TTyFill;
  layer: TBGRABitmap;
  before: Integer;
begin
  target := MakeGround(120, 60, pf24bit);
  usual := MakeGround(120, 60, pf24bit);
  p := TTyPainter.Create;
  try
    fill := Default(TTyFill);
    fill.Kind := tfkSolid;
    fill.Color := TyRGBA(40, 110, 220, 255);
    before := TyWin32LayerDraws;
    p.BeginPaint(target.Canvas, Rect(10, 10, 98, 40), 96);
    p.FillBackground(Rect(0, 0, 88, 30), fill, 6);
    { text too: the system draws it, and what it leaves in the layer is put right before the
      layer is read }
    p.DrawText(Rect(4, 2, 84, 28), 'Layer', '', 9, 400, TyRGBA(255, 255, 255, 255), taCenter,
      tlCenter, False);
    p.EndPaint;
    AssertEquals('the painter''s own layer went straight to the canvas', before + 1,
      TyWin32LayerDraws);
    { and it is the picture BGRA's Draw gives for the same layer }
    layer := TBGRABitmap.Create(88, 30);
    try
      layer.Fill(BGRAPixelTransparent);
      p.BeginPaintOn(nil, Rect(0, 0, 88, 30), 96, layer);
      p.FillBackground(Rect(0, 0, 88, 30), fill, 6);
      p.DrawText(Rect(4, 2, 84, 28), 'Layer', '', 9, 400, TyRGBA(255, 255, 255, 255), taCenter,
        tlCenter, False);
      p.EndPaint;
      layer.Draw(usual.Canvas, 10, 10, False);
    finally
      layer.Free;
    end;
    AssertEquals('pixels that differ', 0, Differences(usual, target));
  finally
    p.Free;
    target.Free;
    usual.Free;
  end;
end;
{$ELSE}
begin
  { the direct way is Win32's }
end;
{$ENDIF}

procedure TTyLayerDrawTest.TestWhatTheSystemDrewOnTheLayerLandsToo;
var
  usual, straight: TBitmap;

  { GDI leaves the alpha of what it draws at zero: BGRA puts it right before the layer is read }
  function DrawnOn(ALayer: TBGRABitmap): TBGRABitmap;
  begin
    ALayer.FillRoundRectAntialias(0, 0, 87, 29, 6, 6, BGRA(40, 110, 220, 255));
    ALayer.Canvas.Brush.Color := clYellow;
    ALayer.Canvas.FillRect(20, 5, 60, 25);
    ALayer.Canvas.Pen.Color := clRed;
    ALayer.Canvas.Line(0, 0, 88, 30);
    Result := ALayer;
  end;

var
  layer: TBGRABitmap;
begin
  usual := MakeGround(120, 60, pf24bit);
  straight := MakeGround(120, 60, pf24bit);
  try
    layer := DrawnOn(TBGRABitmap.Create(88, 30));
    layer.Draw(usual.Canvas, 10, 10, False);
    layer.Free;
    layer := DrawnOn(TyNewLayer(88, 30));
    TyDrawLayer(straight.Canvas, layer, 10, 10);
    layer.Free;
    AssertEquals('the yellow is there', Integer(clYellow), Integer(straight.Canvas.Pixels[50, 20]));
    AssertEquals('pixels that differ from BGRA''s Draw', 0, Differences(usual, straight));
  finally
    usual.Free;
    straight.Free;
  end;
end;

procedure TTyLayerDrawTest.TestAClearLayerIsNotDrawn;
{$IFDEF LCLWin32}
var
  target, untouched: TBitmap;
  layer: TBGRABitmap;
  before: Integer;
begin
  target := MakeGround(120, 60, pf24bit);
  untouched := MakeGround(120, 60, pf24bit);
  layer := MakeLayer(88, 30, 3);
  try
    before := TyWin32LayerDraws;
    TyDrawLayer(target.Canvas, layer, 10, 10);
    AssertEquals('nothing went to the canvas', before, TyWin32LayerDraws);
    AssertEquals('pixels that changed', 0, Differences(target, untouched));
  finally
    layer.Free;
    target.Free;
    untouched.Free;
  end;
end;
{$ELSE}
begin
end;
{$ENDIF}

procedure TTyLayerDrawTest.TestACanvasWithAnotherCopyModeIsDrawnTheUsualWay;
var
  usual, other: TBitmap;
  layer: TBGRABitmap;
  {$IFDEF LCLWin32}
  before: Integer;
  {$ENDIF}
begin
  usual := MakeGround(120, 60, pf24bit);
  other := MakeGround(120, 60, pf24bit);
  try
    usual.Canvas.CopyMode := cmSrcInvert;
    other.Canvas.CopyMode := cmSrcInvert;
    layer := MakeLayer(88, 30, 1);
    try
      layer.Draw(usual.Canvas, 10, 10, False);
    finally
      layer.Free;
    end;
    {$IFDEF LCLWin32}
    before := TyWin32LayerDraws;
    {$ENDIF}
    layer := MakeLayer(88, 30, 1);
    try
      TyDrawLayer(other.Canvas, layer, 10, 10);
    finally
      layer.Free;
    end;
    {$IFDEF LCLWin32}
    AssertEquals('not the straight way: it copies, and the canvas asked for more', before,
      TyWin32LayerDraws);
    {$ENDIF}
    AssertEquals('pixels that differ from BGRA''s Draw', 0, Differences(usual, other));
  finally
    usual.Free;
    other.Free;
  end;
end;

{$IFDEF LCLWin32}
function GdiSetLayout(ADC: HDC; ALayout: DWORD): DWORD; stdcall; external 'gdi32.dll' name 'SetLayout';
{$ENDIF}

procedure TTyLayerDrawTest.TestAMirroredCanvasIsDrawnTheUsualWay;
{$IFDEF LCLWin32}
const
  LAYOUT_RTL = 1;
var
  usual, other: TBitmap;
  layer: TBGRABitmap;
  before, k: Integer;
begin
  { the DC of a right-to-left window: where a bitmap lands on it is LCL's to work out }
  for k := 0 to 2 do
  begin
    usual := MakeGround(120, 60, pf24bit);
    other := MakeGround(120, 60, pf24bit);
    try
      GdiSetLayout(usual.Canvas.Handle, LAYOUT_RTL);
      GdiSetLayout(other.Canvas.Handle, LAYOUT_RTL);
      layer := MakeLayer(88, 30, k);
      try
        layer.Draw(usual.Canvas, 10, 10, False);
      finally
        layer.Free;
      end;
      before := TyWin32LayerDraws;
      layer := MakeLayer(88, 30, k);
      try
        TyDrawLayer(other.Canvas, layer, 10, 10);
      finally
        layer.Free;
      end;
      AssertEquals(cKindNames[k] + ': not the straight way', before, TyWin32LayerDraws);
      GdiSetLayout(usual.Canvas.Handle, 0);
      GdiSetLayout(other.Canvas.Handle, 0);
      AssertEquals(cKindNames[k] + ': pixels that differ from BGRA''s Draw', 0,
        Differences(usual, other));
    finally
      usual.Free;
      other.Free;
    end;
  end;
end;
{$ELSE}
begin
end;
{$ENDIF}

procedure TTyLayerDrawTest.TestAScaledCanvasIsDrawnTheUsualWay;
{$IFDEF LCLWin32}

  { 0: a mapping mode that makes everything twice as large; 1: a world transform, half as
    large again; 2: a viewport origin, which is no scaling and what every control paints with }
  procedure SetUpCanvas(ADC: HDC; AHow: Integer);
  var
    x: TXForm;
  begin
    case AHow of
      0:
        begin
          SetMapMode(ADC, MM_ANISOTROPIC);
          SetWindowExtEx(ADC, 1, 1, nil);
          SetViewportExtEx(ADC, 2, 2, nil);
        end;
      1:
        begin
          SetGraphicsMode(ADC, GM_ADVANCED);
          FillChar(x, SizeOf(x), 0);
          x.eM11 := 1.5;
          x.eM22 := 1.5;
          SetWorldTransform(ADC, x);
        end;
      2: SetViewportOrgEx(ADC, 9, 5, nil);
    end;
  end;

var
  usual, other: TBitmap;
  layer: TBGRABitmap;
  before, k, how, saved1, saved2: Integer;
begin
  { a preview drawn at another size: how large a bitmap lands there is GDI's stretching to say,
    and pixels handed over as they are would not be stretched }
  for how := 0 to 2 do
    for k := 0 to 2 do
    begin
      usual := MakeGround(240, 120, pf24bit);
      other := MakeGround(240, 120, pf24bit);
      try
        saved1 := SaveDC(usual.Canvas.Handle);
        saved2 := SaveDC(other.Canvas.Handle);
        SetUpCanvas(usual.Canvas.Handle, how);
        SetUpCanvas(other.Canvas.Handle, how);
        layer := MakeLayer(88, 30, k);
        layer.Draw(usual.Canvas, 10, 10, False);
        layer.Free;
        before := TyWin32LayerDraws;
        layer := MakeLayer(88, 30, k);
        TyDrawLayer(other.Canvas, layer, 10, 10);
        layer.Free;
        if how < 2 then
          AssertEquals(Format('canvas %d, %s: not the straight way', [how, cKindNames[k]]), before, TyWin32LayerDraws)
        else
          AssertEquals('moved only: the straight way', before + 1, TyWin32LayerDraws);
        RestoreDC(usual.Canvas.Handle, saved1);
        RestoreDC(other.Canvas.Handle, saved2);
        AssertEquals(Format('canvas %d, %s: pixels that differ from BGRA''s Draw', [how, cKindNames[k]]), 0,
          Differences(usual, other));
      finally
        usual.Free;
        other.Free;
      end;
    end;
end;
{$ELSE}
begin
end;
{$ENDIF}

procedure TTyLayerDrawTest.TestALayerTheCallerKeepsIsNotChanged;
var
  target: TBitmap;
  p: TTyPainter;
  kept: TBGRABitmap;
  px: TBGRAPixel;
begin
  { BeginPaintOn: the bitmap is the caller's and holds the next frame's start }
  target := MakeGround(120, 60, pf24bit);
  kept := TBGRABitmap.Create(88, 30);
  p := TTyPainter.Create;
  try
    kept.Fill(BGRA(200, 100, 50, 128));
    p.BeginPaintOn(target.Canvas, Rect(10, 10, 98, 40), 96, kept);
    p.EndPaint;
    px := kept.GetPixel(40, 15);
    AssertEquals('red as the caller left it', 200, px.red);
    AssertEquals('green', 100, px.green);
    AssertEquals('blue', 50, px.blue);
    AssertEquals('alpha', 128, px.alpha);
  finally
    p.Free;
    kept.Free;
    target.Free;
  end;
end;

{ #742. A frame that lands faded, as a disabled control's does, fades what lands and not the
  picture the caller goes on painting on: faded in place it would be fainter with every frame.
  Towards a colour and towards what is on the canvas. }
procedure TTyLayerDrawTest.TestALayerTheCallerKeepsIsNotFaded;
var
  target: TBitmap;
  shot: TBGRABitmap;
  p: TTyPainter;
  kept: TBGRABitmap;
  px: TBGRAPixel;
  frame: Integer;
  based: Boolean;
begin
  for based := False to True do
  begin
    target := TBitmap.Create;
    kept := TBGRABitmap.Create(88, 30);
    p := TTyPainter.Create;
    try
      target.PixelFormat := pf32bit;
      target.SetSize(120, 60);
      kept.Fill(BGRA(200, 100, 50, 255));
      for frame := 1 to 2 do
      begin
        target.Canvas.Brush.Color := clBlack;
        target.Canvas.FillRect(0, 0, 120, 60);
        p.BeginPaintOn(target.Canvas, Rect(10, 10, 98, 40), 96, kept);
        p.Opacity := 0.5;
        if based then p.OpacityBase := TyRGB(0, 0, 0);
        p.EndPaint;
        px := kept.GetPixel(40, 15);
        AssertTrue(Format('frame %d, based %s: the caller''s picture, %d %d %d %d', [frame,
          BoolToStr(based, True), px.red, px.green, px.blue, px.alpha]),
          px = BGRA(200, 100, 50, 255));
        shot := TBGRABitmap.Create(target);
        try
          px := shot.GetPixel(50, 25);
          AssertTrue(Format('frame %d, based %s: half of it landed, %d %d %d', [frame,
            BoolToStr(based, True), px.red, px.green, px.blue]),
            (Abs(px.red - 100) <= 2) and (Abs(px.green - 50) <= 2) and (Abs(px.blue - 25) <= 2));
        finally
          shot.Free;
        end;
      end;
    finally
      p.Free;
      kept.Free;
      target.Free;
    end;
  end;
end;

{ A caller's bitmap keeps its size when the rectangle has none, faded or not (#742). }
procedure TTyLayerDrawTest.TestAnEmptyRectangleLandsNothing;
const
  cEmpty: array[0..2] of TRect = ((Left: 5; Top: 5; Right: 5; Bottom: 25),
    (Left: 5; Top: 5; Right: 25; Bottom: 5), (Left: 5; Top: 5; Right: 5; Bottom: 5));
var
  target: TBitmap;
  shot, kept: TBGRABitmap;
  p: TTyPainter;
  r: TRect;
  k: Integer;
begin
  target := TBitmap.Create;
  kept := TBGRABitmap.Create(40, 30, BGRA(200, 100, 50, 255));
  p := TTyPainter.Create;
  try
    target.PixelFormat := pf32bit;
    target.SetSize(60, 60);
    target.Canvas.Brush.Color := clBlack;
    target.Canvas.FillRect(0, 0, 60, 60);
    for r in cEmpty do
      for k := 0 to 2 do
      begin
        p.BeginPaintOn(target.Canvas, r, 96, kept);
        if k > 0 then p.Opacity := 0.5;
        if k > 1 then p.OpacityBase := TyRGB(255, 255, 255);
        p.EndPaint;
        shot := TBGRABitmap.Create(target);
        try
          AssertTrue(Format('%d x %d, case %d', [r.Right - r.Left, r.Bottom - r.Top, k]),
            shot.GetPixel(8, 8) = BGRA(0, 0, 0));
        finally
          shot.Free;
        end;
      end;
  finally
    p.Free;
    kept.Free;
    target.Free;
  end;
end;

procedure TTyLayerDrawTest.TestABitmapSharedWithAnotherIsDrawnOnItsOwnCopy;
var
  first, second, usual, untouched: TBitmap;
  layer: TBGRABitmap;
begin
  { Assign shares the picture until one of the two is drawn on: the canvas is told before the
    draw, and only then has the handle the draw goes to. }
  first := MakeGround(120, 60, pf24bit);
  untouched := MakeGround(120, 60, pf24bit);
  usual := MakeGround(120, 60, pf24bit);
  second := TBitmap.Create;
  try
    second.Assign(first);
    layer := MakeLayer(88, 30, 0);
    try
      TyDrawLayer(second.Canvas, layer, 10, 10);
    finally
      layer.Free;
    end;
    layer := MakeLayer(88, 30, 0);
    try
      layer.Draw(usual.Canvas, 10, 10, False);
    finally
      layer.Free;
    end;
    AssertEquals('the copy has the layer on it: pixels that differ from BGRA''s Draw', 0,
      Differences(usual, second));
    AssertEquals('the bitmap it was assigned from is as it was', 0, Differences(untouched, first));
  finally
    first.Free;
    second.Free;
    usual.Free;
    untouched.Free;
  end;
end;

{ #652: an icon is a bitmap like a layer }
procedure TTyLayerDrawTest.TestASmallBitmapGoesTheSameWay;
var
  usual, straight: TBitmap;
  icon: TBGRABitmap;
  k, way: Integer;
  {$IFDEF LCLWin32}before: Integer;{$ENDIF}
begin
  for k := 0 to 2 do
    for way := 0 to 1 do
    begin
      usual := MakeGround(60, 40, pf24bit);
      straight := MakeGround(60, 40, pf24bit);
      icon := MakeLayer(16, 16, k);
      try
        icon.Draw(usual.Canvas, 21, 13, False);
        {$IFDEF LCLWin32}
        before := TyWin32LayerDraws;
        {$ENDIF}
        if way = 0 then
          TyDrawBitmap(straight.Canvas, icon, 21, 13, False)
        else
          TyDrawBitmap(straight.Canvas, icon, Rect(21, 13, 37, 29), False);
        {$IFDEF LCLWin32}
        AssertEquals(Format('kind %d, way %d: went straight', [k, way]), before + 1, TyWin32LayerDraws);
        {$ENDIF}
        AssertEquals(Format('kind %d, way %d: pixels that differ from BGRA''s Draw', [k, way]), 0,
          Differences(usual, straight));
      finally
        icon.Free;
        usual.Free;
        straight.Free;
      end;
    end;
end;

procedure TTyLayerDrawTest.TestAStretchedOrOpaqueBitmapIsDrawnByBGRA;
var
  usual, straight: TBitmap;
  icon: TBGRABitmap;
  way: Integer;
  R: TRect;
  {$IFDEF LCLWin32}before: Integer;{$ENDIF}
begin
  for way := 0 to 4 do
  begin
    usual := MakeGround(60, 40, pf24bit);
    straight := MakeGround(60, 40, pf24bit);
    icon := MakeLayer(16, 16, 2);
    try
      case way of
        2: R := Rect(5, 5, 37, 21);     { wider }
        3: R := Rect(5, 5, 21, 30);     { taller }
      else
        R := Rect(5, 5, 21, 21);
      end;
      {$IFDEF LCLWin32}
      before := TyWin32LayerDraws;
      {$ENDIF}
      case way of
        0: begin
             icon.Draw(usual.Canvas, 5, 5, True);
             TyDrawBitmap(straight.Canvas, icon, 5, 5, True);
           end;
        1: begin
             icon.Draw(usual.Canvas, R, True);
             TyDrawBitmap(straight.Canvas, icon, R, True);
           end;
        2, 3: begin
             icon.Draw(usual.Canvas, R, False);
             TyDrawBitmap(straight.Canvas, icon, R, False);
           end;
        4: begin
             usual.Canvas.CopyMode := cmSrcInvert;
             straight.Canvas.CopyMode := cmSrcInvert;
             icon.Draw(usual.Canvas, 5, 5, False);
             TyDrawBitmap(straight.Canvas, icon, 5, 5, False);
           end;
      end;
      {$IFDEF LCLWin32}
      AssertEquals(Format('way %d: not straight', [way]), before, TyWin32LayerDraws);
      {$ENDIF}
      AssertEquals(Format('way %d: pixels that differ from BGRA''s Draw', [way]), 0,
        Differences(usual, straight));
    finally
      icon.Free;
      usual.Free;
      straight.Free;
    end;
  end;
end;

initialization
  RegisterTest(TTyLayerDrawTest);

end.
