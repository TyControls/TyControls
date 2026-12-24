unit test.win32.layer;
{$mode objfpc}{$H+}

{ #626: what a painter draws on. On Win32 a painter's layer is memory the library keeps between
  paints, not a DIB section made and deleted for each one, and what it passes through on its way
  to and from the canvas is one bitmap kept for all. Elsewhere there is nothing to test. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Graphics, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.PlatformWS
  {$IFDEF LCLWin32}, tyControls.Win32Layer{$ENDIF};

type
  TTyWin32LayerTest = class(TTestCase)
  published
    {$IFDEF LCLWin32}
    procedure TestOnePaintAfterAnotherUsesTheSameMemory;
    procedure TestALayerStartsClearWhateverItsMemoryHeld;
    procedure TestTwoLayersAtATimeHaveMemoryOfTheirOwn;
    procedure TestAPaintMakesNoGdiObject;
    procedure TestWhatIsKeptIsLimited;
    procedure TestTheSmallestBlockMakesRoomForALargerOne;
    procedure TestAHugeLayerIsNotKept;
    procedure TestTheLayersCanvasDrawsIntoItsPixels;
    procedure TestTheLayersCanvasShowsItsPixels;
    procedure TestAskingForTheCanvasDoesNotMoveThePixels;
    procedure TestALayerWithACanvasGivesItsMemoryBack;
    procedure TestAResizedLayerIsClearAndTheNewSize;
    procedure TestACopyOfALayerIsAnOrdinaryBitmap;
    procedure TestAnotherThreadGetsAnOrdinaryBitmap;
    procedure TestWhatTheCanvasHoldsIsReadUnderTheLayer;
    procedure TestAnUnreadableCanvasSaysSo;
    { #681 }
    procedure TestAKeptPictureHasNoSystemObject;
    procedure TestAskedForItsBitmapItMovesIntoASection;
    procedure TestAPictureMadeToBeKeptIsNotCopied;
    {$ENDIF}
  end;

implementation

{$IFDEF LCLWin32}
const
  cRed: TBGRAPixel = (blue: 10; green: 20; red: 230; alpha: 255);

function Same(const A, B: TBGRAPixel): Boolean;
begin
  Result := (A.red = B.red) and (A.green = B.green) and (A.blue = B.blue) and (A.alpha = B.alpha);
end;

{ how many pixels of ABmp are not AWant }
function Others(ABmp: TBGRABitmap; const AWant: TBGRAPixel): Integer;
var
  i: Integer;
  p: PBGRAPixel;
begin
  Result := 0;
  p := ABmp.Data;
  for i := 0 to ABmp.NbPixels - 1 do
  begin
    if not Same(p^, AWant) then Inc(Result);
    Inc(p);
  end;
end;

procedure PaintOnce(ACanvas: TCanvas; AW, AH: Integer);
var
  p: TTyPainter;
  fill: TTyFill;
begin
  p := TTyPainter.Create;
  try
    fill := Default(TTyFill);
    fill.Kind := tfkSolid;
    fill.Color := TyRGBA(40, 110, 220, 255);
    p.BeginPaint(ACanvas, Rect(0, 0, AW, AH), 96);
    p.FillBackground(Rect(0, 0, AW, AH), fill, 6);
    p.EndPaint;
  finally
    p.Free;
  end;
end;

procedure TTyWin32LayerTest.TestOnePaintAfterAnotherUsesTheSameMemory;
var
  target: TBitmap;
  made: Integer;
begin
  target := TBitmap.Create;
  try
    target.SetSize(300, 200);
    PaintOnce(target.Canvas, 300, 200);
    made := TyWin32LayerBlocksMade;
    PaintOnce(target.Canvas, 300, 200);
    PaintOnce(target.Canvas, 88, 30);
    PaintOnce(target.Canvas, 200, 300);
    AssertEquals('memory made for the next paints', made, TyWin32LayerBlocksMade);
  finally
    target.Free;
  end;
end;

procedure TTyWin32LayerTest.TestALayerStartsClearWhateverItsMemoryHeld;
var
  a: TBGRABitmap;
  made: Integer;
begin
  a := TyNewLayer(120, 90);
  a.Fill(cRed);
  a.Free;
  made := TyWin32LayerBlocksMade;
  a := TyNewLayer(100, 100);
  try
    AssertEquals('the memory is the last layer''s', made, TyWin32LayerBlocksMade);
    AssertEquals('pixels that are not clear', 0, Others(a, BGRAPixelTransparent));
  finally
    a.Free;
  end;
end;

procedure TTyWin32LayerTest.TestTwoLayersAtATimeHaveMemoryOfTheirOwn;
var
  a, b: TBGRABitmap;
begin
  { a control that paints another one, or a painter begun while one is open }
  a := TyNewLayer(50, 40);
  b := TyNewLayer(50, 40);
  try
    a.Fill(cRed);
    AssertEquals('the second is still clear', 0, Others(b, BGRAPixelTransparent));
    b.Fill(BGRAWhite);
    AssertEquals('and the first still red', 0, Others(a, cRed));
  finally
    a.Free;
    b.Free;
  end;
end;

procedure TTyWin32LayerTest.TestAPaintMakesNoGdiObject;
var
  target: TBitmap;
  before, i: Integer;
begin
  target := TBitmap.Create;
  try
    target.PixelFormat := pf24bit;
    target.SetSize(300, 200);
    PaintOnce(target.Canvas, 300, 200);   { what is kept is made here }
    before := TyWin32LayerGdiObjectsMade;
    for i := 1 to 5 do PaintOnce(target.Canvas, 300 - 40 * i, 20 * i);
    AssertEquals('GDI objects made by five paints', before, TyWin32LayerGdiObjectsMade);
  finally
    target.Free;
  end;
end;

procedure TTyWin32LayerTest.TestWhatIsKeptIsLimited;
var
  a: array[0..11] of TBGRABitmap;
  i: Integer;
begin
  for i := 0 to High(a) do a[i] := TyNewLayer(200 + 60 * i, 200);
  for i := 0 to High(a) do a[i].Free;
  AssertEquals('blocks kept after twelve layers at a time', TyWin32LayerBlocksKeptMax,
    TyWin32LayerBlocksKept);
  { the large ones stay: any smaller layer fits in them }
  i := TyWin32LayerBlocksMade;
  a[0] := TyNewLayer(200 + 60 * High(a), 200);
  a[0].Free;
  AssertEquals('the largest layer has memory waiting', i, TyWin32LayerBlocksMade);
end;

procedure TTyWin32LayerTest.TestTheSmallestBlockMakesRoomForALargerOne;
var
  small: array[0..TyWin32LayerBlocksKeptMax - 1] of TBGRABitmap;
  large, medium, other: TBGRABitmap;
  i, made: Integer;
begin
  large := TyNewLayer(2000, 1000);
  medium := TyNewLayer(1000, 1000);
  for i := 0 to High(small) do small[i] := TyNewLayer(100, 100);
  { the stock is the large one and small ones when the medium one comes back }
  large.Free;
  for i := 0 to High(small) do small[i].Free;
  medium.Free;
  made := TyWin32LayerBlocksMade;
  large := TyNewLayer(2000, 1000);
  other := TyNewLayer(1000, 1000);
  try
    AssertEquals('both were kept', made, TyWin32LayerBlocksMade);
  finally
    large.Free;
    other.Free;
  end;
end;

procedure TTyWin32LayerTest.TestAHugeLayerIsNotKept;
var
  a: TBGRABitmap;
  bytes: PtrUInt;
begin
  bytes := TyWin32LayerBytesKept;
  a := TyNewLayer(6000, 4500);   { 27 megapixels, 103 MB }
  try
    a.SetPixel(5999, 4499, cRed);
    AssertTrue('the last pixel is there', Same(a.GetPixel(5999, 4499), cRed));
  finally
    a.Free;
  end;
  AssertTrue('its memory went back to the system', TyWin32LayerBytesKept <= bytes);
end;

procedure TTyWin32LayerTest.TestTheLayersCanvasDrawsIntoItsPixels;
var
  a: TBGRABitmap;
begin
  a := TyNewLayer(60, 40);
  try
    a.Canvas.Brush.Color := RGBToColor(230, 20, 10);
    a.Canvas.FillRect(10, 10, 20, 20);
    a.LoadFromBitmapIfNeeded;
    AssertTrue('inside', Same(a.GetPixel(15, 15), cRed));
    AssertTrue('outside', Same(a.GetPixel(30, 30), BGRAPixelTransparent));
    AssertTrue('the row is the right way up', Same(a.GetPixel(10, 10), cRed)
      and Same(a.GetPixel(10, 9), BGRAPixelTransparent) and Same(a.GetPixel(10, 20), BGRAPixelTransparent));
  finally
    a.Free;
  end;
end;

procedure TTyWin32LayerTest.TestTheLayersCanvasShowsItsPixels;
var
  a: TBGRABitmap;
begin
  a := TyNewLayer(60, 40);
  try
    a.SetPixel(7, 3, cRed);
    AssertEquals('read through GDI', Integer(RGBToColor(230, 20, 10)), Integer(a.Canvas.Pixels[7, 3]));
    a.SetPixel(8, 3, cRed);
    a.InvalidateBitmap;
    AssertEquals('and what is written after', Integer(RGBToColor(230, 20, 10)),
      Integer(a.Canvas.Pixels[8, 3]));
  finally
    a.Free;
  end;
end;

procedure TTyWin32LayerTest.TestAskingForTheCanvasDoesNotMoveThePixels;
var
  a: TBGRABitmap;
  before: Pointer;
begin
  { code that holds a row of the layer and draws on its canvas in between }
  a := TyNewLayer(60, 40);
  try
    before := a.Data;
    a.Canvas.Brush.Color := clRed;
    a.Canvas.FillRect(0, 0, 5, 5);
    AssertTrue('the pixels are where they were', before = Pointer(a.Data));
  finally
    a.Free;
  end;
end;

procedure TTyWin32LayerTest.TestALayerWithACanvasGivesItsMemoryBack;
var
  a: TBGRABitmap;
  made, i: Integer;
  objects: DWORD;
begin
  a := TyNewLayer(60, 40);
  a.Canvas.FillRect(0, 0, 5, 5);
  a.Free;
  made := TyWin32LayerBlocksMade;
  objects := GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS);
  for i := 1 to 20 do
  begin
    a := TyNewLayer(60, 40);
    try
      AssertEquals('starts clear', 0, Others(a, BGRAPixelTransparent));
      a.Canvas.Brush.Color := clRed;
      a.Canvas.FillRect(0, 0, 60, 40);
    finally
      a.Free;
    end;
  end;
  AssertEquals('memory made', made, TyWin32LayerBlocksMade);
  AssertTrue('GDI objects left behind',
    GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS) <= objects + 4);
end;

procedure TTyWin32LayerTest.TestAResizedLayerIsClearAndTheNewSize;
var
  a: TBGRABitmap;
begin
  a := TyNewLayer(60, 40);
  try
    a.Fill(cRed);
    a.SetSize(90, 70);
    a.Fill(BGRAWhite);
    AssertEquals('the size', 90 * 70, a.NbPixels);
    AssertEquals('every pixel is there', 0, Others(a, BGRAWhite));
    a.SetSize(0, 0);
    AssertEquals('none', 0, a.NbPixels);
  finally
    a.Free;
  end;
end;

procedure TTyWin32LayerTest.TestACopyOfALayerIsAnOrdinaryBitmap;
var
  a, part, whole: TBGRABitmap;
  kept: Integer;
begin
  { a control keeps a copy of what it painted for as long as it likes: that copy does not hold
    on to the memory the layers share }
  a := TyNewLayer(60, 40);
  a.Fill(cRed);
  part := a.GetPart(Rect(5, 5, 25, 15)) as TBGRABitmap;
  whole := a.Duplicate as TBGRABitmap;
  a.Free;
  kept := TyWin32LayerBlocksKept;
  try
    AssertEquals('the part', 0, Others(part, cRed));
    AssertEquals('the copy', 0, Others(whole, cRed));
  finally
    part.Free;
    whole.Free;
  end;
  AssertEquals('nothing more came back', kept, TyWin32LayerBlocksKept);
end;

type
  TLayerThread = class(TThread)
  public
    Bad: Integer;
    procedure Execute; override;
  end;

procedure TLayerThread.Execute;
var
  a: TBGRABitmap;
  i: Integer;
begin
  Bad := 0;
  for i := 1 to 50 do
  begin
    a := TyNewLayer(80, 60);
    Inc(Bad, Others(a, BGRAPixelTransparent));
    a.Fill(cRed);
    Inc(Bad, Others(a, cRed));
    a.Free;
  end;
end;

procedure TTyWin32LayerTest.TestAnotherThreadGetsAnOrdinaryBitmap;
var
  t: TLayerThread;
  a: TBGRABitmap;
  i, bad, made, kept: Integer;
begin
  { a picture rendered off the main thread: the kept memory is the main thread's alone }
  a := TyNewLayer(80, 60);
  a.Free;
  made := TyWin32LayerBlocksMade;
  kept := TyWin32LayerBlocksKept;
  bad := 0;
  t := TLayerThread.Create(True);
  try
    t.Start;
    for i := 1 to 50 do
    begin
      a := TyNewLayer(80, 60);
      Inc(bad, Others(a, BGRAPixelTransparent));
      a.Fill(BGRAWhite);
      Inc(bad, Others(a, BGRAWhite));
      a.Free;
    end;
    t.WaitFor;
    AssertEquals('wrong pixels here', 0, bad);
    AssertEquals('wrong pixels there', 0, t.Bad);
  finally
    t.Free;
  end;
  AssertEquals('kept memory made', made, TyWin32LayerBlocksMade);
  AssertEquals('kept memory', kept, TyWin32LayerBlocksKept);
end;

procedure TTyWin32LayerTest.TestWhatTheCanvasHoldsIsReadUnderTheLayer;
var
  ground: TBitmap;
  into: TBGRABitmap;
  x, y, bad: Integer;
  c: TColor;
  px: TBGRAPixel;
begin
  { larger than one pass of the bitmap it goes through, and not at the canvas's corner }
  ground := TBitmap.Create;
  into := TyNewLayer(1100, 400);
  try
    ground.PixelFormat := pf24bit;
    ground.SetSize(1200, 450);
    for x := 0 to 1199 do
    begin
      ground.Canvas.Pen.Color := RGBToColor(x and 255, (x div 3) and 255, 90);
      ground.Canvas.Line(x, 0, x, 450);
    end;
    ground.Canvas.Pen.Color := RGBToColor(1, 2, 3);
    ground.Canvas.Line(0, 210, 1200, 210);
    AssertTrue('read', TyReadUnderLayer(ground.Canvas, 30, 10, into));
    bad := 0;
    for y := 0 to 399 do
      for x := 0 to 1099 do
      begin
        if y = 200 then c := RGBToColor(1, 2, 3)
        else c := RGBToColor((x + 30) and 255, ((x + 30) div 3) and 255, 90);
        px := into.GetPixel(x, y);
        if (px.red <> Red(c)) or (px.green <> Green(c)) or (px.blue <> Blue(c)) or (px.alpha <> 255) then
          Inc(bad);
      end;
    AssertEquals('pixels that are not the canvas''s, opaque', 0, bad);
  finally
    into.Free;
    ground.Free;
  end;
end;

procedure TTyWin32LayerTest.TestAnUnreadableCanvasSaysSo;
var
  c: TCanvas;
  into: TBGRABitmap;
  dc: HDC;
begin
  dc := CreateMetaFile(nil);
  c := TCanvas.Create;
  into := TyNewLayer(20, 20);
  try
    c.Handle := dc;
    AssertFalse('a metafile has no pixels to read', TyReadUnderLayer(c, 0, 0, into));
  finally
    into.Free;
    c.Handle := 0;
    c.Free;
    DeleteMetaFile(CloseMetaFile(dc));
  end;
end;
{ A process gets 10000 GDI objects, and a cache may hold thousands of pictures. }
procedure TTyWin32LayerTest.TestAKeptPictureHasNoSystemObject;
var
  kept: array[0..199] of TBGRABitmap;
  target: TBitmap;
  objects: DWORD;
  i: Integer;
begin
  target := TBitmap.Create;
  try
    target.PixelFormat := pf32bit;
    target.SetSize(20, 20);
    { whatever drawing one needs once is there now }
    kept[0] := TyPictureToKeep(TBGRABitmap.Create(16, 16, BGRA(9, 8, 7, 100)));
    TyDrawBitmap(target.Canvas, kept[0], 0, 0, False);
    kept[0].Free;
    objects := GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS);
    for i := 0 to High(kept) do
      kept[i] := TyPictureToKeep(TBGRABitmap.Create(16, 16, BGRA(i, 8, 7, 100)));
    for i := 0 to High(kept) do TyDrawBitmap(target.Canvas, kept[i], 0, 0, False);
    AssertTrue('objects of 200 pictures, kept and drawn',
      GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS) <= objects + 4);
    for i := 0 to High(kept) do kept[i].Free;
  finally
    target.Free;
  end;
end;

procedure TTyWin32LayerTest.TestAPictureMadeToBeKeptIsNotCopied;
var
  pic, kept: TBGRABitmap;
begin
  { #688 }
  pic := TyNewPicture(7, 5);
  AssertEquals('it starts clear', 0, Others(pic, BGRAPixelTransparent));
  pic.Fill(cRed);
  kept := TyPictureToKeep(pic);
  AssertSame('the same one', pic, kept);
  AssertTrue('without a system object', TTyWin32Picture(kept).Plain);
  { one that got its object after all is copied like any other }
  AssertTrue('its handle', kept.Bitmap.Handle <> 0);
  AssertFalse('has one now', TTyWin32Picture(kept).Plain);
  kept := TyPictureToKeep(kept);
  AssertTrue('and has none again', TTyWin32Picture(kept).Plain);
  AssertEquals('with its pixels', 0, Others(kept, cRed));
  kept.Free;
end;

procedure TTyWin32LayerTest.TestAskedForItsBitmapItMovesIntoASection;
var
  kept: TBGRABitmap;
  objects: DWORD;
  round: Integer;
begin
  objects := 0;
  for round := 1 to 20 do
  begin
    kept := TyPictureToKeep(TBGRABitmap.Create(9, 6, cRed));
    try
      AssertTrue('its TBitmap has a handle', kept.Bitmap.Handle <> 0);
      AssertEquals('pixels that changed', 0, Others(kept, cRed));
      { GDI and BGRA see the same pixels from here on, as in any TBGRABitmap }
      kept.Canvas.Brush.Color := clWhite;
      kept.Canvas.FillRect(0, 0, 1, 1);
      GdiFlush;
      AssertEquals('drawn through its canvas', 255, kept.GetPixel(0, 0).green);
      { and it can be given another size }
      kept.SetSize(4, 3);
      kept.Fill(cRed);
      AssertEquals('resized', 0, Others(kept, cRed));
    finally
      kept.Free;
    end;
    if round = 5 then objects := GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS);
  end;
  AssertTrue('nothing is left behind', GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS) <= objects + 4);
end;
{$ENDIF}

initialization
  {$IFDEF LCLWin32}
  RegisterTest(TTyWin32LayerTest);
  {$ENDIF}
end.
