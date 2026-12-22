unit test.win32.shownparts;
{$mode objfpc}{$H+}

{ #645: a paint costs what shows of a control, not what the control measures. On Win32 the clip
  region of the canvas says what shows. A layer goes out to those rectangles only, and a container,
  which begins with TTyPainter.BeginPaintShown, clears and fills only them.

  THE PICTURE MUST NOT CHANGE. Most tests here paint one thing twice, on a bitmap that shows all
  of it and on one that shows a few rectangles, and compare: inside the rectangles pixel for pixel,
  outside them the second bitmap's own ground. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Types, Graphics, Controls, Forms, ExtCtrls, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.PlatformWS, tyControls.Base,
  tyControls.Panel, tyControls.TabSheet, tyControls.PageControl, tyControls.ScrollBox, tyControls.ScrollContent,
  tyControls.Card, tyControls.GroupBox, tyControls.GridPanel, tyControls.Frame,
  tyControls.SplitView
  {$IFDEF LCLWin32}, tyControls.Win32Layer{$ENDIF};

type
  TTyShownPartsTest = class(TTestCase)
  {$IFDEF LCLWin32}
  private
    procedure CheckDrawing(AKind: Integer; const AName: string);
    procedure CheckContainer(AControl: TWinControl);
  published
    procedure TestOnlyWhatShowsGoesOut;
    procedure TestAContainersPaintPreparesOnlyWhatShows;
    procedure TestAnyOtherPaintStillPreparesItsWholeLayer;
    procedure TestTheRectanglesFollowAMovedOrigin;
    procedure TestACanvasThatShowsAllIsPaintedAsBefore;
    procedure TestNothingShowsNothingIsPrepared;
    procedure TestManySmallRectanglesArePaintedAsTheirBox;
    procedure TestAMemberDrawnInPartsLooksLikeTheWhole;
    procedure TestTextOnAGroundOfItsOwnLooksTheSame;
    procedure TestTextOnATransparentPaintLooksTheSame;
    procedure TestAPictureIsLaidOnlyWhereItShows;
    procedure TestACanvasWithAnotherCopyModeIsServedToo;
    procedure TestAPainterUsedAgainPreparesAllOfTheNextLayer;
    procedure TestEveryContainerPreparesOnlyWhatShows;
  {$ENDIF}
  end;

implementation

{$IFDEF LCLWin32}
const
  cW = 400;
  cH = 300;
  cMarker = $00B469FF;     { what is on a canvas before the paint }

type
  TRects = array of TRect;
  TWinControlAccess = class(TWinControl);

function RectsOf(const A: array of TRect): TRects;
var
  i: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for i := 0 to High(A) do Result[i] := A[i];
end;

{ What a container shows when its children cover most of it: strips and gaps. }
function Gaps: TRects;
begin
  Result := RectsOf([Rect(0, 0, cW, 12), Rect(0, 12, 9, 200), Rect(180, 12, 190, 200),
    Rect(391, 12, cW, 200), Rect(60, 260, 120, 290)]);
end;

function PixelsIn(const AParts: TRects): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to High(AParts) do
    Inc(Result, (AParts[i].Right - AParts[i].Left) * (AParts[i].Bottom - AParts[i].Top));
end;

function InParts(const AParts: TRects; AX, AY: Integer): Boolean;
var
  i: Integer;
begin
  for i := 0 to High(AParts) do
    if PtInRect(AParts[i], Point(AX, AY)) then Exit(True);
  Result := False;
end;

function NewTarget(AW: Integer = cW; AH: Integer = cH): Graphics.TBitmap;
begin
  Result := Graphics.TBitmap.Create;
  Result.PixelFormat := pf32bit;
  Result.SetSize(AW, AH);
  Result.Canvas.Brush.Color := TColor(cMarker);
  Result.Canvas.FillRect(0, 0, AW, AH);
end;

{ clip ACanvas to AParts, given in device pixels, as BeginPaint clips a window's }
procedure ClipTo(ACanvas: TCanvas; const AParts: TRects);
var
  all, one: HRGN;
  i: Integer;
begin
  all := CreateRectRgn(0, 0, 0, 0);
  for i := 0 to High(AParts) do
  begin
    one := CreateRectRgn(AParts[i].Left, AParts[i].Top, AParts[i].Right, AParts[i].Bottom);
    CombineRgn(all, all, one, RGN_OR);
    DeleteObject(one);
  end;
  SelectClipRgn(ACanvas.Handle, all);
  DeleteObject(all);
end;

{ how many pixels of APart are wrong: inside AParts not AWhole's, outside them not the marker.
  ASlack: by how much a channel may be off }
function Wrong(APart, AWhole: Graphics.TBitmap; const AParts: TRects; ASlack: Integer = 0): Integer;
var
  a, b: TBGRABitmap;
  x, y: Integer;
  want, got: TBGRAPixel;
begin
  Result := 0;
  a := TBGRABitmap.Create(APart);
  b := TBGRABitmap.Create(AWhole);
  try
    for y := 0 to a.Height - 1 do
      for x := 0 to a.Width - 1 do
      begin
        got := a.GetPixel(x, y);
        if InParts(AParts, x, y) then want := b.GetPixel(x, y)
        else want := ColorToBGRA(TColor(cMarker));
        if (Abs(Integer(got.red) - want.red) > ASlack)
          or (Abs(Integer(got.green) - want.green) > ASlack)
          or (Abs(Integer(got.blue) - want.blue) > ASlack) then
          Inc(Result);
      end;
  finally
    a.Free;
    b.Free;
  end;
end;

{ how many colours AParts hold in ABmp: a picture of one colour compares equal to anything }
function ColoursIn(ABmp: Graphics.TBitmap; const AParts: TRects): Integer;
var
  a: TBGRABitmap;
  x, y, i: Integer;
  seen: array of LongWord;
  c: LongWord;
  known: Boolean;
begin
  seen := nil;
  a := TBGRABitmap.Create(ABmp);
  try
    for y := 0 to a.Height - 1 do
      for x := 0 to a.Width - 1 do
        if InParts(AParts, x, y) and (Length(seen) < 8) then
        begin
          c := PLongWord(a.ScanLine[y] + x)^ and $00FFFFFF;
          known := False;
          for i := 0 to High(seen) do if seen[i] = c then known := True;
          if not known then
          begin
            SetLength(seen, Length(seen) + 1);
            seen[High(seen)] := c;
          end;
        end;
  finally
    a.Free;
  end;
  Result := Length(seen);
end;

function Solid(AColor: TTyColor): TTyFill;
begin
  Result := Default(TTyFill);
  Result.Kind := tfkSolid;
  Result.Color := AColor;
end;

{ leave every kept block of memory red, so that a layer that is not cleared shows it }
procedure StainTheMemory;
var
  a: array[0..TyWin32LayerBlocksKeptMax - 1] of TBGRABitmap;
  i: Integer;
begin
  for i := 0 to High(a) do
  begin
    a[i] := TyNewLayer(cW, cH);
    a[i].Fill(BGRA(255, 0, 0, 255));
  end;
  for i := 0 to High(a) do a[i].Free;
end;

procedure TTyShownPartsTest.TestOnlyWhatShowsGoesOut;
var
  t: Graphics.TBitmap;
  p: TTyPainter;
  before: Int64;
begin
  { any control: the rest of its layer is clipped away on the canvas, and going over it first
    cost as much as the paint }
  t := NewTarget;
  p := TTyPainter.Create;
  try
    ClipTo(t.Canvas, Gaps);
    p.BeginPaint(t.Canvas, Rect(0, 0, cW, cH), 96);
    p.FillBackground(Rect(0, 0, cW, cH), Solid(TyRGBA(40, 110, 220, 255)), 0);
    before := TyWin32LayerPixelsOut;
    p.EndPaint;
    AssertEquals('pixels taken out of the layer', PixelsIn(Gaps), TyWin32LayerPixelsOut - before);
  finally
    p.Free;
    t.Free;
  end;
end;

procedure TTyShownPartsTest.TestAContainersPaintPreparesOnlyWhatShows;
var
  t: Graphics.TBitmap;
  p: TTyPainter;
  before: Int64;
  parts: TRects;
  x, y, wrongIn, wrongOut: Integer;
  c: TBGRAPixel;
begin
  t := NewTarget;
  p := TTyPainter.Create;
  try
    parts := Gaps;
    ClipTo(t.Canvas, parts);
    StainTheMemory;
    before := TyWin32LayerPixelsCleared;
    p.BeginPaintShown(t.Canvas, Rect(0, 0, cW, cH), 96);
    AssertEquals('pixels cleared', PixelsIn(parts), TyWin32LayerPixelsCleared - before);
    AssertEquals('the layer is still as large as the control', cW, p.Bitmap.Width);
    p.FillBackground(Rect(0, 0, cW, cH), Solid(TyRGBA(40, 110, 220, 255)), 0);
    wrongIn := 0;
    wrongOut := 0;
    for y := 0 to cH - 1 do
      for x := 0 to cW - 1 do
      begin
        c := (p.Bitmap.ScanLine[y] + x)^;
        if InParts(parts, x, y) then
        begin
          if (c.red <> 40) or (c.green <> 110) or (c.blue <> 220) then Inc(wrongIn);
        end
        else if (c.red <> 255) or (c.green <> 0) or (c.blue <> 0) then Inc(wrongOut);
      end;
    AssertEquals('pixels that show and are not filled', 0, wrongIn);
    AssertEquals('pixels that do not show and were filled all the same', 0, wrongOut);
    p.EndPaint;
    AssertEquals('on the canvas', 0, t.Canvas.Pixels[60, 260] - RGBToColor(40, 110, 220));
  finally
    p.Free;
    t.Free;
  end;
end;

procedure TTyShownPartsTest.TestAnyOtherPaintStillPreparesItsWholeLayer;
var
  t: Graphics.TBitmap;
  p: TTyPainter;
  x, y, n: Integer;
begin
  { a control may blur its layer, or copy one part of it to another: BeginPaint makes no
    assumption, and the layer is whole }
  t := NewTarget;
  p := TTyPainter.Create;
  try
    ClipTo(t.Canvas, Gaps);
    StainTheMemory;
    p.BeginPaint(t.Canvas, Rect(0, 0, cW, cH), 96);
    n := 0;
    for y := 0 to cH - 1 do
      for x := 0 to cW - 1 do
        if (p.Bitmap.ScanLine[y] + x)^.alpha <> 0 then Inc(n);
    AssertEquals('pixels that are not clear at the start', 0, n);
    p.FillBackground(Rect(0, 0, cW, cH), Solid(TyRGBA(40, 110, 220, 255)), 0);
    for y := 0 to cH - 1 do
      for x := 0 to cW - 1 do
        if (p.Bitmap.ScanLine[y] + x)^.blue <> 220 then Inc(n);
    AssertEquals('pixels the fill left out', 0, n);
    p.EndPaint;
  finally
    p.Free;
    t.Free;
  end;
end;

procedure TTyShownPartsTest.TestTheRectanglesFollowAMovedOrigin;
var
  whole, part: Graphics.TBitmap;
  shown: TRects;
  way, n: Integer;

  procedure PaintAt(ABmp: Graphics.TBitmap);
  var
    p: TTyPainter;
    dc: HDC;
  begin
    { a graphic control paints on its parent's canvas with the origin moved to its corner; LCL
      moves the window's origin, the shared buffer the viewport's }
    dc := ABmp.Canvas.Handle;
    if way = 0 then SetWindowOrgEx(dc, -70, -40, nil) else SetViewportOrgEx(dc, 70, 40, nil);
    p := TTyPainter.Create;
    try
      p.BeginPaintShown(ABmp.Canvas, Rect(5, 3, 205, 153), 96);
      p.FillBackground(Rect(0, 0, 200, 150), Solid(TyRGBA(40, 110, 220, 255)), 14);
      p.StrokeBorder(Rect(0, 0, 200, 150), 14, 3, TyRGBA(200, 60, 20, 255));
      p.EndPaint;
    finally
      p.Free;
    end;
    if way = 0 then SetWindowOrgEx(dc, 0, 0, nil) else SetViewportOrgEx(dc, 0, 0, nil);
    SelectClipRgn(dc, 0);
  end;

begin
  { several rectangles, and one alone: the box, which GDI gives in the paint's own numbers }
  for n := 0 to 1 do
  for way := 0 to 1 do
  begin
    if n = 0 then
      shown := RectsOf([Rect(70, 40, 130, 60), Rect(200, 100, 300, 210), Rect(80, 150, 100, 200)])
    else
      shown := RectsOf([Rect(150, 90, 300, 210)]);
    whole := NewTarget;
    part := NewTarget;
    try
      PaintAt(whole);
      ClipTo(part.Canvas, shown);
      PaintAt(part);
      AssertTrue('there is something to compare', ColoursIn(whole, shown) >= 3);
      AssertEquals(Format('pixels that differ, way %d, %d rectangles', [way, Length(shown)]), 0,
        Wrong(part, whole, shown));
    finally
      whole.Free;
      part.Free;
    end;
  end;
end;

procedure TTyShownPartsTest.TestACanvasThatShowsAllIsPaintedAsBefore;
var
  t: Graphics.TBitmap;
  p: TTyPainter;
  cleared, wentOut: Int64;
begin
  t := NewTarget;
  p := TTyPainter.Create;
  try
    cleared := TyWin32LayerPixelsCleared;
    wentOut := TyWin32LayerPixelsOut;
    p.BeginPaintShown(t.Canvas, Rect(0, 0, cW, cH), 96);
    p.FillBackground(Rect(0, 0, cW, cH), Solid(TyRGBA(40, 110, 220, 255)), 0);
    p.EndPaint;
    AssertEquals('cleared', cW * cH, TyWin32LayerPixelsCleared - cleared);
    AssertEquals('taken out', cW * cH, TyWin32LayerPixelsOut - wentOut);
    AssertEquals('the last pixel', RGBToColor(40, 110, 220), t.Canvas.Pixels[cW - 1, cH - 1]);
  finally
    p.Free;
    t.Free;
  end;
end;

procedure TTyShownPartsTest.TestNothingShowsNothingIsPrepared;
var
  t: Graphics.TBitmap;
  p: TTyPainter;
  cleared, wentOut: Int64;
begin
  t := NewTarget;
  p := TTyPainter.Create;
  try
    ClipTo(t.Canvas, RectsOf([Rect(300, 200, 380, 280)]));
    cleared := TyWin32LayerPixelsCleared;
    wentOut := TyWin32LayerPixelsOut;
    p.BeginPaintShown(t.Canvas, Rect(0, 0, 250, 150), 96);
    p.FillBackground(Rect(0, 0, 250, 150), Solid(TyRGBA(40, 110, 220, 255)), 8);
    p.StrokeBorder(Rect(0, 0, 250, 150), 8, 1, TyRGBA(200, 60, 20, 255));
    p.EndPaint;
    AssertEquals('cleared', 0, TyWin32LayerPixelsCleared - cleared);
    AssertEquals('taken out', 0, TyWin32LayerPixelsOut - wentOut);
    SelectClipRgn(t.Canvas.Handle, 0);
    AssertEquals('the canvas', TColor(cMarker), t.Canvas.Pixels[310, 210]);
  finally
    p.Free;
    t.Free;
  end;
end;

procedure TTyShownPartsTest.TestManySmallRectanglesArePaintedAsTheirBox;
var
  whole, part: Graphics.TBitmap;
  shown: TRects;
  i: Integer;
  cleared: Int64;

  procedure PaintOn(ABmp: Graphics.TBitmap);
  var
    p: TTyPainter;
  begin
    p := TTyPainter.Create;
    try
      p.BeginPaintShown(ABmp.Canvas, Rect(0, 0, cW, cH), 96);
      p.FillBackground(Rect(0, 0, cW, cH), Solid(TyRGBA(40, 110, 220, 255)), 40);
      p.StrokeBorder(Rect(0, 0, cW, cH), 40, 30, TyRGBA(200, 60, 20, 255));
      p.EndPaint;
    finally
      p.Free;
    end;
  end;

begin
  { a call for each of a hundred rectangles would cost more than the pixels it saves }
  shown := nil;
  SetLength(shown, 100);
  for i := 0 to 99 do
    shown[i] := Types.Bounds(10 + (i mod 10) * 20, 10 + (i div 10) * 20, 9, 9);
  whole := NewTarget;
  part := NewTarget;
  try
    PaintOn(whole);
    ClipTo(part.Canvas, shown);
    cleared := TyWin32LayerPixelsCleared;
    PaintOn(part);
    AssertEquals('cleared: the box around them', 189 * 189, TyWin32LayerPixelsCleared - cleared);
    SelectClipRgn(part.Canvas.Handle, 0);
    AssertTrue('there is something to compare', ColoursIn(whole, shown) >= 3);
    AssertEquals('pixels that differ', 0, Wrong(part, whole, shown));
  finally
    whole.Free;
    part.Free;
  end;
end;

const
  cDrawings = 8;
  cDrawingNames: array[0..cDrawings - 1] of string = ('a solid ground', 'a gradient',
    'a gradient with stops', 'a rounded body with its border', 'a rounded gradient',
    'a shadow under a rounded body', 'a translucent body on the canvas', 'a picture');

procedure Draw(ACanvas: TCanvas; AKind: Integer);
var
  p: TTyPainter;
  f: TTyFill;
  r: TRect;
  pic: TBGRABitmap;
  x, y: Integer;
begin
  r := Rect(0, 0, cW, cH);
  p := TTyPainter.Create;
  try
    p.BeginPaintShown(ACanvas, r, 96);
    f := Solid(TyRGBA(240, 242, 246, 255));
    if AKind <> 6 then p.FillBackground(r, f, 0);
    if AKind in [1, 2, 4] then
    begin
      f := Default(TTyFill);
      f.Kind := tfkLinearGradient;
      f.GradAngleDeg := 30;
      f.GradFrom := TyRGBA(20, 60, 200, 255);
      f.GradTo := TyRGBA(230, 120, 40, 255);
      if AKind = 2 then
      begin
        SetLength(f.GradStops, 3);
        f.GradStops[0].Pos := 0;
        f.GradStops[0].Color := TyRGBA(20, 60, 200, 255);
        f.GradStops[1].Pos := 0.3;
        f.GradStops[1].Color := TyRGBA(20, 200, 90, 255);
        f.GradStops[2].Pos := 1;
        f.GradStops[2].Color := TyRGBA(230, 120, 40, 200);
      end;
      if AKind = 4 then p.FillBackground(r, f, 30) else p.FillBackground(r, f, 0);
    end;
    if AKind = 5 then p.DropShadow(Rect(6, 6, cW - 6, cH - 6), 20, TyRGBA(0, 0, 0, 120), 12, Point(0, 4));
    if AKind in [3, 5] then
    begin
      p.FillBackground(Rect(5, 5, cW - 5, cH - 5), Solid(TyRGBA(40, 110, 220, 255)), 24, True);
      p.StrokeBorder(Rect(5, 5, cW - 5, cH - 5), 24, 2, TyRGBA(200, 60, 20, 255));
    end;
    if AKind = 6 then
    begin
      p.FillBackground(r, Solid(TyRGBA(40, 110, 220, 90)), 30);
      p.StrokeBorder(r, 30, 5, TyRGBA(200, 60, 20, 130));
    end;
    if AKind = 7 then
    begin
      pic := TBGRABitmap.Create(cW + 40, cH + 40);
      try
        for y := 0 to pic.Height - 1 do
          for x := 0 to pic.Width - 1 do
            pic.SetPixel(x, y, BGRA((x * 3) and 255, (y * 5) and 255, (x + y) and 255, 255));
        p.FillImageSlice(r, pic, Point(17, 9));
      finally
        pic.Free;
      end;
    end;
    p.EndPaint;
  finally
    p.Free;
  end;
end;

procedure TTyShownPartsTest.CheckDrawing(AKind: Integer; const AName: string);
var
  whole, part: Graphics.TBitmap;
  shown: TRects;
  i: Integer;
begin
  { over the top left corner and an edge, inside, and a row and a column of one pixel }
  shown := RectsOf([Rect(0, 0, 60, 14), Rect(0, 14, 25, 90), Rect(140, 120, 260, 180),
    Rect(300, 40, 301, 100), Rect(20, 250, 200, 251), Rect(370, 270, cW, cH)]);
  whole := NewTarget;
  part := NewTarget;
  try
    Draw(whole.Canvas, AKind);
    for i := 0 to 1 do
    begin
      if i = 1 then shown := RectsOf([Rect(3, 2, 397, 60)]);
      part.Free;
      part := NewTarget;
      StainTheMemory;
      ClipTo(part.Canvas, shown);
      Draw(part.Canvas, AKind);
      SelectClipRgn(part.Canvas.Handle, 0);
      if AKind > 0 then
        AssertTrue(AName + ': there is something to compare', ColoursIn(whole, shown) >= 3);
      { BGRA goes along a row of a gradient by adding a step to a Single. A row that starts at
        another pixel rounds a colour here and there to its neighbour: two pixels of this picture. }
      if AKind in [1, 2, 4] then
      begin
        AssertEquals(AName + ': pixels more than a shade off', 0, Wrong(part, whole, shown, 1));
        AssertTrue(AName + ': pixels a shade off', Wrong(part, whole, shown) <= 10);
      end
      else
        AssertEquals(AName + ': pixels that differ', 0, Wrong(part, whole, shown));
    end;
  finally
    whole.Free;
    part.Free;
  end;
end;

procedure TTyShownPartsTest.TestAMemberDrawnInPartsLooksLikeTheWhole;
var
  k: Integer;
begin
  for k := 0 to cDrawings - 1 do CheckDrawing(k, cDrawingNames[k]);
end;

procedure TTyShownPartsTest.TestTextOnAGroundOfItsOwnLooksTheSame;
var
  whole, part: Graphics.TBitmap;
  shown: TRects;

  procedure PaintOn(ABmp: Graphics.TBitmap);
  var
    p: TTyPainter;
  begin
    p := TTyPainter.Create;
    try
      p.BeginPaintShown(ABmp.Canvas, Rect(0, 0, cW, cH), 96);
      p.FillBackground(Rect(0, 0, cW, cH), Solid(TyRGBA(250, 250, 252, 255)), 0);
      p.DrawText(Rect(10, 10, 390, 60), 'Quarterly overview', 'Segoe UI', 20, 400,
        TyRGBA(20, 20, 30, 255), taLeftJustify, tlCenter, True);
      p.EndPaint;
    finally
      p.Free;
    end;
  end;

begin
  { cut through the words }
  shown := RectsOf([Rect(0, 0, cW, 32), Rect(0, 32, 40, 60), Rect(90, 32, 130, 60)]);
  whole := NewTarget;
  part := NewTarget;
  try
    PaintOn(whole);
    StainTheMemory;
    ClipTo(part.Canvas, shown);
    PaintOn(part);
    SelectClipRgn(part.Canvas.Handle, 0);
    AssertTrue('there is something to compare', ColoursIn(whole, shown) >= 3);
    AssertEquals('pixels that differ', 0, Wrong(part, whole, shown));
  finally
    whole.Free;
    part.Free;
  end;
end;

{ leave every kept block of memory clear, as TyNewLayer leaves a new one }
procedure WipeTheMemory;
var
  a: array[0..TyWin32LayerBlocksKeptMax - 1] of TBGRABitmap;
  i: Integer;
begin
  for i := 0 to High(a) do a[i] := TyNewLayer(cW, cH);
  for i := 0 to High(a) do a[i].Free;
end;

procedure TTyShownPartsTest.TestTextOnATransparentPaintLooksTheSame;
var
  f: TForm;
  box: TPaintBox;
  whole, part: Graphics.TBitmap;
  shown: TRects;
  reads: Integer;

  function NewWindow: Graphics.TBitmap;
  begin
    Result := Graphics.TBitmap.Create;
    Result.PixelFormat := pf24bit;   { opaque, as a window is }
    Result.SetSize(cW, cH);
    Result.Canvas.Brush.Color := TColor(cMarker);
    Result.Canvas.FillRect(0, 0, cW, cH);
  end;

  procedure PaintOn(ABmp: Graphics.TBitmap; AFilled: Boolean);
  var
    p: TTyPainter;
  begin
    { a control's canvas with the DC of a paint in it }
    ABmp.Canvas.Changing;
    box.Canvas.Lock;
    box.Canvas.Handle := ABmp.Canvas.Handle;
    p := TTyPainter.Create;
    try
      p.BeginPaintShown(box.Canvas, Rect(0, 0, cW, cH), 96);
      if AFilled then
        p.FillBackground(Rect(0, 0, cW, cH), Solid(TyRGBA(250, 250, 252, 255)), 0);
      p.DrawText(Rect(10, 10, 390, 60), 'Quarterly overview', 'Segoe UI', 20, 400,
        TyRGBA(20, 20, 30, 255), taLeftJustify, tlCenter, True);
      p.EndPaint;
    finally
      p.Free;
      box.Canvas.Handle := 0;
      box.Canvas.Unlock;
      ABmp.Canvas.Changed;
    end;
  end;

begin
  { Words on nothing go down on what the canvas holds, in its subpixels; whether they lie on
    nothing is read off the layer, and between the rectangles the layer holds anything. }
  shown := RectsOf([Rect(0, 0, 100, cH), Rect(290, 0, cW, cH), Rect(100, 0, 290, 12)]);
  f := TForm.CreateNew(nil);
  whole := NewWindow;
  part := NewWindow;
  TyDesktopClearTypeForceForTest(1);
  try
    f.SetBounds(-6000, -6000, 640, 480);
    box := TPaintBox.Create(f);
    box.Parent := f;
    reads := TyTextGroundReadsForTest;
    PaintOn(whole, False);
    AssertEquals('precondition: the ground is read', reads + 1, TyTextGroundReadsForTest);
    ClipTo(part.Canvas, shown);
    StainTheMemory;   { what does not show looks covered }
    PaintOn(part, False);
    SelectClipRgn(part.Canvas.Handle, 0);
    AssertTrue('there is something to compare', ColoursIn(whole, shown) >= 3);
    AssertEquals('pixels that differ', 0, Wrong(part, whole, shown));

    ClipTo(part.Canvas, shown);
    WipeTheMemory;    { what does not show looks empty }
    reads := TyTextGroundReadsForTest;
    PaintOn(part, True);
    AssertEquals('on a ground of its own nothing is read', reads, TyTextGroundReadsForTest);
  finally
    TyDesktopClearTypeForceForTest(-1);
    whole.Free;
    part.Free;
    f.Free;
  end;
end;

procedure TTyShownPartsTest.TestAPictureIsLaidOnlyWhereItShows;
var
  t: Graphics.TBitmap;
  p: TTyPainter;
  pic: TBGRABitmap;
  parts: TRects;
  x, y, wrongIn, wrongOut: Integer;
  c: TBGRAPixel;
begin
  { a form with a picture hands each container its slice of it }
  t := NewTarget;
  pic := TBGRABitmap.Create(cW + 20, cH + 20, BGRA(10, 160, 90, 255));
  p := TTyPainter.Create;
  try
    parts := Gaps;
    ClipTo(t.Canvas, parts);
    StainTheMemory;
    p.BeginPaintShown(t.Canvas, Rect(0, 0, cW, cH), 96);
    p.FillImageSlice(Rect(0, 0, cW, cH), pic, Point(4, 4));
    wrongIn := 0;
    wrongOut := 0;
    for y := 0 to cH - 1 do
      for x := 0 to cW - 1 do
      begin
        c := (p.Bitmap.ScanLine[y] + x)^;
        if InParts(parts, x, y) then
        begin
          if c.green <> 160 then Inc(wrongIn);
        end
        else if c.green <> 0 then Inc(wrongOut);
      end;
    AssertEquals('pixels that show and miss the picture', 0, wrongIn);
    AssertEquals('pixels that do not show and got it all the same', 0, wrongOut);
    p.EndPaint;
  finally
    p.Free;
    pic.Free;
    t.Free;
  end;
end;

procedure TTyShownPartsTest.TestACanvasWithAnotherCopyModeIsServedToo;
var
  whole, part: Graphics.TBitmap;
  shown: TRects;
begin
  { such a canvas goes BGRA's way, and that knows no rectangles }
  shown := RectsOf([Rect(0, 0, 60, 14), Rect(140, 120, 260, 180), Rect(300, 250, cW, cH)]);
  whole := NewTarget;
  part := NewTarget;
  try
    whole.Canvas.CopyMode := cmSrcPaint;
    part.Canvas.CopyMode := cmSrcPaint;
    Draw(whole.Canvas, 6);
    ClipTo(part.Canvas, shown);
    StainTheMemory;
    Draw(part.Canvas, 6);
    SelectClipRgn(part.Canvas.Handle, 0);
    AssertTrue('there is something to compare', ColoursIn(whole, shown) >= 3);
    AssertEquals('pixels that differ', 0, Wrong(part, whole, shown));
  finally
    whole.Free;
    part.Free;
  end;
end;

procedure TTyShownPartsTest.TestAPainterUsedAgainPreparesAllOfTheNextLayer;
var
  t: Graphics.TBitmap;
  p: TTyPainter;
  n, x, y: Integer;
begin
  t := NewTarget;
  p := TTyPainter.Create;
  try
    ClipTo(t.Canvas, Gaps);
    p.BeginPaintShown(t.Canvas, Rect(0, 0, cW, cH), 96);
    p.FillBackground(Rect(0, 0, cW, cH), Solid(TyRGBA(40, 110, 220, 255)), 0);
    p.EndPaint;
    p.BeginPaint(t.Canvas, Rect(0, 0, cW, cH), 96);
    p.FillBackground(Rect(0, 0, cW, cH), Solid(TyRGBA(40, 110, 220, 255)), 0);
    n := 0;
    for y := 0 to cH - 1 do
      for x := 0 to cW - 1 do
        if (p.Bitmap.ScanLine[y] + x)^.blue <> 220 then Inc(n);
    AssertEquals('pixels the second fill left out', 0, n);
    p.EndPaint;
  finally
    p.Free;
    t.Free;
  end;
end;

procedure TTyShownPartsTest.CheckContainer(AControl: TWinControl);
var
  whole, part: Graphics.TBitmap;
  shown: TRects;
  w, h: Integer;
  cleared, wentOut: Int64;
  name: string;
begin
  name := AControl.ClassName;
  w := AControl.Width;
  h := AControl.Height;
  AssertTrue(name + ' is large enough to tell', (w >= 200) and (h >= 120));
  shown := RectsOf([Rect(0, 0, 40, 30), Rect(0, 60, 12, 100), Rect(w - 50, h - 20, w, h)]);
  whole := NewTarget(w, h);
  part := NewTarget(w, h);
  try
    TWinControlAccess(AControl).PaintWindow(whole.Canvas.Handle);
    AControl.Invalidate;   { a new look: what it keeps of the last paint does not count }
    StainTheMemory;
    ClipTo(part.Canvas, shown);
    cleared := TyWin32LayerPixelsCleared;
    wentOut := TyWin32LayerPixelsOut;
    TWinControlAccess(AControl).PaintWindow(part.Canvas.Handle);
    cleared := TyWin32LayerPixelsCleared - cleared;
    wentOut := TyWin32LayerPixelsOut - wentOut;
    SelectClipRgn(part.Canvas.Handle, 0);
    AssertTrue(name + ' paints through a layer', cleared > 0);
    AssertTrue(Format('%s: %d pixels show, %d were cleared', [name, PixelsIn(shown), cleared]),
      cleared <= 2 * PixelsIn(shown));
    AssertTrue(Format('%s: %d pixels show, %d were taken out', [name, PixelsIn(shown), wentOut]),
      wentOut <= 2 * PixelsIn(shown));
    AssertEquals(name + ': pixels that differ from the whole picture', 0, Wrong(part, whole, shown));
  finally
    whole.Free;
    part.Free;
  end;
end;

procedure TTyShownPartsTest.TestEveryContainerPreparesOnlyWhatShows;
var
  f: TForm;
  pages: TTyPageControl;
  sheet: TTyTabSheet;
  box: TTyScrollBox;
  card: TTyCard;
  panel: TTyPanel;
  group: TTyGroupBox;
  grid: TTyGridPanel;
  frame: TTyFrame;
  split: TTySplitView;
  content, cell: TWinControl;
  i: Integer;

  procedure Put(AControl: TWinControl; AParent: TWinControl);
  begin
    AControl.Parent := AParent;
    AControl.SetBounds(0, 0, 320, 240);
    AControl.HandleNeeded;
  end;

begin
  f := TForm.CreateNew(nil);
  try
    f.SetBounds(-6000, -6000, 800, 600);

    panel := TTyPanel.Create(f);
    panel.Caption := 'Panel';
    Put(panel, f);
    CheckContainer(panel);

    card := TTyCard.Create(f);
    card.Caption := 'Card';
    Put(card, f);
    CheckContainer(card);

    group := TTyGroupBox.Create(f);
    group.Caption := 'Group';
    Put(group, f);
    CheckContainer(group);

    pages := TTyPageControl.Create(f);
    Put(pages, f);
    sheet := pages.AddPage('First');
    pages.AddPage('Second');
    pages.HandleNeeded;
    CheckContainer(pages);
    { the align engine does not run for a form that is not shown }
    sheet.Align := alNone;
    sheet.SetBounds(0, 0, 320, 200);
    sheet.HandleNeeded;
    CheckContainer(sheet);

    box := TTyScrollBox.Create(f);
    Put(box, f);
    CheckContainer(box);
    content := nil;
    for i := 0 to box.ControlCount - 1 do
      if box.Controls[i] is TTyCustomScrollContent then content := TWinControl(box.Controls[i]);
    if content = nil then
    begin
      content := TTyScrollContent.Create(f);
      content.Parent := box;
    end;
    content.SetBounds(0, 0, 320, 900);
    content.HandleNeeded;
    CheckContainer(content);

    grid := TTyGridPanel.Create(f);
    Put(grid, f);
    CheckContainer(grid);
    cell := nil;
    for i := 0 to grid.ControlCount - 1 do
      if (cell = nil) and (grid.Controls[i] is TTyCustomGridCell) then
        cell := TWinControl(grid.Controls[i]);
    AssertTrue('the grid panel has a cell', cell <> nil);
    grid.SetBounds(0, 0, 700, 560);
    CheckContainer(cell);

    frame := TTyFrame.Create(f);
    Put(frame, f);
    CheckContainer(frame);

    split := TTySplitView.Create(f);
    Put(split, f);
    CheckContainer(split);
  finally
    f.Free;
  end;
end;
{$ENDIF}

initialization
  {$IFDEF LCLWin32}
  RegisterTest(TTyShownPartsTest);
  {$ENDIF}
end.
