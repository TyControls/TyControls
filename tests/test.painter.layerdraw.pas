unit test.painter.layerdraw;
{$mode objfpc}{$H+}

{ #626: how a painter's layer gets onto the canvas. On Win32 it goes straight from the layer's
  own pixels (a DIB section GDI can read), and lands with the same pixels as BGRA's Draw puts
  there, which has LCL copy the bitmap twice on the way. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Graphics, LCLType, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.PlatformWS
  {$IFDEF LCLWin32}, tyControls.Win32WS{$ENDIF};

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
    procedure TestACanvasWithAnotherCopyModeIsDrawnTheUsualWay;
    procedure TestAMirroredCanvasIsDrawnTheUsualWay;
    procedure TestALayerTheCallerKeepsIsNotChanged;
    procedure TestABitmapSharedWithAnotherIsDrawnOnItsOwnCopy;
  end;

implementation

const
  cKindCount = 6;
  cKindNames: array[0..cKindCount - 1] of string = ('rounded body', 'opaque', 'translucent body',
    'nothing drawn', 'one clear pixel in an opaque layer', 'soft shadow');

function TTyLayerDrawTest.MakeLayer(AW, AH, AKind: Integer): TBGRABitmap;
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
  end;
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
  cSizes: array[0..1, 0..1] of Integer = ((88, 30), (301, 77));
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
          TyDrawOwnedLayer(straight.Canvas, layer, 10, 7);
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
    before := TyWin32OwnedLayerDraws;
    p.BeginPaint(target.Canvas, Rect(10, 10, 98, 40), 96);
    p.FillBackground(Rect(0, 0, 88, 30), fill, 6);
    { text too: the system draws it, and what it leaves in the layer is put right before the
      layer is read }
    p.DrawText(Rect(4, 2, 84, 28), 'Layer', '', 9, 400, TyRGBA(255, 255, 255, 255), taCenter,
      tlCenter, False);
    p.EndPaint;
    AssertEquals('the painter''s own layer went straight to the canvas', before + 1,
      TyWin32OwnedLayerDraws);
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
    before := TyWin32OwnedLayerDraws;
    {$ENDIF}
    layer := MakeLayer(88, 30, 1);
    try
      TyDrawOwnedLayer(other.Canvas, layer, 10, 10);
    finally
      layer.Free;
    end;
    {$IFDEF LCLWin32}
    AssertEquals('not the straight way: it copies, and the canvas asked for more', before,
      TyWin32OwnedLayerDraws);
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
      before := TyWin32OwnedLayerDraws;
      layer := MakeLayer(88, 30, k);
      try
        TyDrawOwnedLayer(other.Canvas, layer, 10, 10);
      finally
        layer.Free;
      end;
      AssertEquals(cKindNames[k] + ': not the straight way', before, TyWin32OwnedLayerDraws);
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

procedure TTyLayerDrawTest.TestALayerTheCallerKeepsIsNotChanged;
var
  target: TBitmap;
  p: TTyPainter;
  kept: TBGRABitmap;
  px: TBGRAPixel;
begin
  { BeginPaintOn: the bitmap is the caller's and holds the next frame's start. The straight
    way multiplies the colours by the alpha in place, so it is not for such a bitmap. }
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
      TyDrawOwnedLayer(second.Canvas, layer, 10, 10);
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

initialization
  RegisterTest(TTyLayerDrawTest);

end.
