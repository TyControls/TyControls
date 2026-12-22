unit test.win32.controlbuffer;
{$mode objfpc}{$H+}

{ #626: on Win32 a TTyCustomControl that asks for DoubleBuffered paints through a buffer
  TyControls keeps itself (tyControls.Win32ClientBuffer, "the buffer the controls share"), and
  the LCL's own double buffer is no longer used for it at run time.

  TWO SUITES. TTySharedPaintBufferTest drives the buffer alone: a target DC, a size, a paint
  procedure. TTyControlOwnBufferTest drives a control: what the LCL sends a window that it does
  not buffer -- its erase, then LM_PAINT with the paint DC -- and what the control makes of it.

  THE TARGETS ARE NOT THE SCREEN. A window a test can make is off the screen, and its paint DC
  clips everything away. So a target here is a 32-bit DIB in a memory DC, filled with a marker
  colour and clipped as a test chooses -- what BeginPaint gives on a screen -- and the control
  suite tells the buffer to take that DC as it takes a window's (TyWin32SharedBufferTakes).
  Everything behind that is the production path. What a memory DC cannot show is checked by
  TestARealPaintIsNotBufferedByTheLcl (a real WM_PAINT reaches Paint with the window's own DC,
  not a bitmap of the LCL's) and TestAWindowsOwnDcIsTaken (the default rule takes such a DC). }

interface

uses
  Classes, SysUtils,
  {$IFDEF LCLWin32} Windows, {$ENDIF}
  Types,   // after Windows, whose Rect and Point are types
  LCLType, fpcunit, testregistry;

{$IFDEF LCLWin32}
type
  TTySharedPaintBufferTest = class(TTestCase)
  private
    FSeenDC: HDC;
    FSeenClip: TRect;
    FSeenClipKind: Integer;
    FSeenOrg: TPoint;
    FCalls: Integer;
    FInner: TObject;
    FInnerDone: Boolean;
    FGreenPixels: Integer;
    procedure PaintGreen(ADC: HDC);
    procedure PaintNothing(ADC: HDC);
    procedure PaintRed(ADC: HDC);
    procedure PaintAndLook(ADC: HDC);
    procedure PaintAndDisturb(ADC: HDC);
    procedure PaintAndRaise(ADC: HDC);
    procedure PaintHalvesAroundAnother(ADC: HDC);
    procedure PaintBlue(ADC: HDC);
    procedure PaintLeftThird(ADC: HDC);
    procedure PaintGreenAndCount(ADC: HDC);
    procedure PaintABandFarDown(ADC: HDC);
    procedure ReleaseThenPaintGreen(ADC: HDC);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestOnlyTheClipBoxOfTheTargetIsPainted;
    procedure TestTheBoxIsCutToTheControl;
    procedure TestTheBitmapIsAsLargeAsTheUpdateNotAsTheControl;
    procedure TestWhatAPaintLeavesOutIsButtonFaceNotTheLastPicture;
    procedure TestThePaintIsClippedToTheBox;
    procedure TestThePaintIsClippedToWhatShowsOfTheBox;
    procedure TestARegionTheSystemMeasuresOtherwiseIsNotUsed;
    procedure TestTheBitmapIsKeptAndGrowsSideBySide;
    procedure TestNothingVisibleIsNotPainted;
    procedure TestAPaintInsideAPaintKeepsBothPictures;
    procedure TestAnExceptionInThePaintLeavesTheBufferUsable;
    procedure TestThePaintDcComesBackAsItWas;
    procedure TestAFailedAllocationLeavesThePaintToTheCaller;
    procedure TestAMirroredTargetGetsWhatAStraightPaintGives;
    procedure TestReleasingFreesTheBitmapAndTheNextPaintMakesIt;
    procedure TestReleasingDuringAPaintKeepsItsPicture;
  end;

  TTyControlOwnBufferTest = class(TTestCase)
  private
    FForm: TObject;
    FOnPaintDC: HDC;
    procedure HandleOnPaint(Sender: TObject);
    procedure HandlePanelPaint(Sender: TObject);
    function NewProbe(AWidth: Integer = 120; AHeight: Integer = 60): TObject;
    procedure NestedPaint(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAtRunTimeTheLclDoesNotBufferAControlThatBuffersItself;
    procedure TestTheLclStillBuffersWhereItPaintsTheParentIn;
    procedure TestAPaintOnAWindowDcGoesThroughTheBuffer;
    procedure TestTheBufferedPictureIsThePictureOfAStraightPaint;
    procedure TestTheLclsEraseIsKeptOffTheWindowAndGoesIntoTheBuffer;
    procedure TestAnEraseTheLclDidNotAskForIsLeftAlone;
    procedure TestADescendantsEraseHandlerGetsTheBuffer;
    procedure TestWithoutDoubleBufferedTheControlPaintsStraight;
    procedure TestOnPaintDrawsIntoTheBuffer;
    procedure TestNothingVisibleIsStillErasedAndPaintedOnce;
    procedure TestAContainerNothingOfWhichShowsIsNotPainted;
    procedure TestAnUnpaintedHostStillTellsTheChildrenOnItsFrame;
    procedure TestAPaintNobodyErasedForIsPaintedStraight;
    procedure TestAMemoryDcIsPaintedStraight;
    procedure TestAWindowsOwnDcIsTaken;
    procedure TestAControlPaintedFromAnothersPaintKeepsBothPictures;
    procedure TestARealPaintIsNotBufferedByTheLcl;
  end;
{$ENDIF}

implementation

{$IFDEF LCLWin32}
uses
  Controls, Forms, Graphics, ComCtrls, Themes, LMessages, LCLIntf,
  WSControls, Win32Proc,
  tyControls.Base, tyControls.Button, tyControls.Panel, tyControls.Win32ClientBuffer;

const
  cMarker = $00FF00FF;   // magenta, as a DIB pixel ($00RRGGBB)
  cGreen = $0000C000;
  cRed = $00D00000;
  cBlue = $000000D0;
  cYellow = $00E0E000;

type
  { A paint target: a top-down 32-bit DIB in a memory DC. }
  TTarget = class
  public
    DC: HDC;
    Bmp: HBITMAP;
    Old: HGDIOBJ;
    Bits: PCardinal;
    W, H: Integer;
    constructor Create(AWidth, AHeight: Integer);
    destructor Destroy; override;
    procedure Clip(const ARect: TRect);
    function Pixel(AX, AY: Integer): Cardinal;
    { how many pixels of ARect are not AColor }
    function Others(const ARect: TRect; AColor: Cardinal): Integer;
    { how many pixels outside ARect are not the marker }
    function TouchedOutside(const ARect: TRect): Integer;
  end;

function Rgb32(APixel: Cardinal): COLORREF;
begin
  Result := RGB((APixel shr 16) and $FF, (APixel shr 8) and $FF, APixel and $FF);
end;

function PixelOfColorRef(AColor: COLORREF): Cardinal;
begin
  Result := (Cardinal(GetRValue(AColor)) shl 16) or (Cardinal(GetGValue(AColor)) shl 8)
    or GetBValue(AColor);
end;

procedure Fill(ADC: HDC; const ARect: TRect; APixel: Cardinal);
var
  br: HBRUSH;
  r: Windows.RECT;
begin
  br := CreateSolidBrush(Rgb32(APixel));
  r := ARect;
  Windows.FillRect(ADC, r, br);
  DeleteObject(br);
end;

constructor TTarget.Create(AWidth, AHeight: Integer);
var
  bi: TBitmapInfo;
  i: Integer;
begin
  inherited Create;
  W := AWidth;
  H := AHeight;
  FillChar(bi, SizeOf(bi), 0);
  bi.bmiHeader.biSize := SizeOf(bi.bmiHeader);
  bi.bmiHeader.biWidth := AWidth;
  bi.bmiHeader.biHeight := -AHeight;
  bi.bmiHeader.biPlanes := 1;
  bi.bmiHeader.biBitCount := 32;
  bi.bmiHeader.biCompression := BI_RGB;
  DC := CreateCompatibleDC(0);
  Bmp := CreateDIBSection(DC, bi, DIB_RGB_COLORS, Pointer(Bits), 0, 0);
  Old := SelectObject(DC, Bmp);
  for i := 0 to AWidth * AHeight - 1 do
    Bits[i] := cMarker;
end;

destructor TTarget.Destroy;
begin
  SelectObject(DC, Old);
  DeleteObject(Bmp);
  DeleteDC(DC);
  inherited Destroy;
end;

procedure TTarget.Clip(const ARect: TRect);
begin
  SelectClipRgn(DC, 0);
  IntersectClipRect(DC, ARect.Left, ARect.Top, ARect.Right, ARect.Bottom);
end;

function TTarget.Pixel(AX, AY: Integer): Cardinal;
begin
  GdiFlush;
  Result := Bits[AY * W + AX] and $00FFFFFF;
end;

function TTarget.Others(const ARect: TRect; AColor: Cardinal): Integer;
var
  x, y: Integer;
begin
  GdiFlush;
  Result := 0;
  for y := ARect.Top to ARect.Bottom - 1 do
    for x := ARect.Left to ARect.Right - 1 do
      if (Bits[y * W + x] and $00FFFFFF) <> AColor then Inc(Result);
end;

function TTarget.TouchedOutside(const ARect: TRect): Integer;
var
  x, y: Integer;
begin
  GdiFlush;
  Result := 0;
  for y := 0 to H - 1 do
    for x := 0 to W - 1 do
      if not PtInRect(ARect, Point(x, y)) and ((Bits[y * W + x] and $00FFFFFF) <> cMarker) then
        Inc(Result);
end;

type
  TLclAccess = class(TWinControl);

{ The erase as win32callback's SendPaintMessage sends it before the paint message. }
function LclErase(AControl: TWinControl; ADC: HDC): PtrInt;
begin
  Include(TLclAccess(AControl).FWinControlFlags, wcfEraseBackground);
  try
    Result := AControl.Perform(LM_ERASEBKGND, WParam(ADC), 0);
  finally
    Exclude(TLclAccess(AControl).FWinControlFlags, wcfEraseBackground);
  end;
end;

{ What the LCL sends a window that it does not buffer: the erase, then the paint message. }
procedure LclPaint(AControl: TWinControl; ADC: HDC);
begin
  LclErase(AControl, ADC);
  AControl.Perform(LM_PAINT, WParam(ADC), 0);
end;

var
  GBitmapsMade: Integer;
  GFailBitmaps: Boolean;
  GPrevCreateBitmap: TTyWin32CreateBitmapFn;
  GPrevTakes: TTyWin32TakesDCFn;
  GTaken: HDC;        // the control suite: the one DC taken as a window's
  GTaken2: HDC;

function CountingCreateBitmap(DC: HDC; AWidth, AHeight: Integer): HBITMAP;
begin
  if GFailBitmaps then Exit(0);
  Inc(GBitmapsMade);
  Result := GPrevCreateBitmap(DC, AWidth, AHeight);
end;

function TakesTheFake(ADC: HDC): Boolean;
begin
  Result := (ADC <> 0) and ((ADC = GTaken) or (ADC = GTaken2));
end;

{ ---- TTySharedPaintBufferTest ------------------------------------------------------------ }

procedure TTySharedPaintBufferTest.SetUp;
begin
  TyWin32ReleaseSharedBuffer;
  GBitmapsMade := 0;
  GFailBitmaps := False;
  GPrevCreateBitmap := TyWin32BufferCreateBitmap;
  TyWin32BufferCreateBitmap := @CountingCreateBitmap;
  FCalls := 0;
  FSeenDC := 0;
  FInner := nil;
  FInnerDone := False;
end;

procedure TTySharedPaintBufferTest.TearDown;
begin
  TyWin32BufferCreateBitmap := GPrevCreateBitmap;
  FreeAndNil(FInner);
  TyWin32ReleaseSharedBuffer;
end;

procedure TTySharedPaintBufferTest.PaintGreen(ADC: HDC);
begin
  Inc(FCalls);
  FSeenDC := ADC;
  Fill(ADC, Rect(-50, -50, 4000, 4000), cGreen);
end;

procedure TTySharedPaintBufferTest.PaintRed(ADC: HDC);
begin
  Inc(FCalls);
  Fill(ADC, Rect(-50, -50, 4000, 4000), cRed);
end;

procedure TTySharedPaintBufferTest.PaintBlue(ADC: HDC);
begin
  Inc(FCalls);
  Fill(ADC, Rect(-50, -50, 4000, 4000), cBlue);
end;

procedure TTySharedPaintBufferTest.PaintNothing(ADC: HDC);
begin
  Inc(FCalls);
  FSeenDC := ADC;
end;

procedure TTySharedPaintBufferTest.PaintAndLook(ADC: HDC);
var
  r: Windows.RECT;
  p: Windows.POINT;
begin
  Inc(FCalls);
  FSeenDC := ADC;
  FSeenClipKind := GetClipBox(ADC, @r);
  FSeenClip := r;
  GetWindowOrgEx(ADC, @p);
  FSeenOrg := p;
end;

procedure TTySharedPaintBufferTest.PaintAndDisturb(ADC: HDC);
begin
  Inc(FCalls);
  // what a control's paint may leave behind: another origin, a narrower clip
  SetWindowOrgEx(ADC, -7, -9, nil);
  IntersectClipRect(ADC, 0, 0, 3, 3);
end;

procedure TTySharedPaintBufferTest.PaintAndRaise(ADC: HDC);
begin
  Inc(FCalls);
  raise EInvalidOperation.Create('a paint that fails');
end;

procedure TTySharedPaintBufferTest.PaintLeftThird(ADC: HDC);
var
  lf: TLogFontW;
  font, old: HGDIOBJ;
begin
  Inc(FCalls);
  Fill(ADC, Rect(0, 0, 40, 4000), cGreen);
  Fill(ADC, Rect(40, 0, 4000, 4000), cBlue);
  // a letter: a picture copied mirrored would show it back to front
  FillChar(lf, SizeOf(lf), 0);
  lf.lfHeight := -24;
  lf.lfWeight := FW_BOLD;
  lf.lfQuality := NONANTIALIASED_QUALITY;
  lf.lfFaceName := 'Arial';
  font := CreateFontIndirectW(lf);
  old := SelectObject(ADC, font);
  SetBkMode(ADC, TRANSPARENT);
  SetTextColor(ADC, RGB(255, 255, 255));
  TextOutW(ADC, 50, 6, 'F', 1);
  SelectObject(ADC, old);
  DeleteObject(font);
end;

procedure TTySharedPaintBufferTest.PaintHalvesAroundAnother(ADC: HDC);
var
  inner: TTarget;
begin
  Inc(FCalls);
  inner := TTarget(FInner);
  Fill(ADC, Rect(0, 0, 50, 80), cGreen);
  // another control is painted before this one has finished, as Update inside a Paint does
  FInnerDone := TyWin32PaintThroughSharedBuffer(inner.DC, 60, 30, @PaintBlue);
  Fill(ADC, Rect(50, 0, 100, 80), cRed);
end;

procedure TTySharedPaintBufferTest.TestOnlyTheClipBoxOfTheTargetIsPainted;
var
  t: TTarget;
  box: TRect;
begin
  t := TTarget.Create(200, 100);
  try
    box := Rect(20, 10, 120, 60);
    t.Clip(box);
    AssertTrue('painted', TyWin32PaintThroughSharedBuffer(t.DC, 200, 100, @PaintGreen));
    AssertEquals('the paint ran once', 1, FCalls);
    AssertTrue('into a DC of the buffer''s, not onto the target', (FSeenDC <> 0) and (FSeenDC <> t.DC));
    AssertEquals('the box shows the picture', 0, t.Others(box, cGreen));
    AssertEquals('nothing outside the box was touched', 0, t.TouchedOutside(box));
  finally
    t.Free;
  end;
end;

procedure TTySharedPaintBufferTest.TestTheBoxIsCutToTheControl;
var
  t: TTarget;
  size: TSize;
  shown: TRect;
begin
  { A DC that is clipped to more than the control on every side (a GetDC, a PaintTo onto a
    window): here the control's corner is at (30,20) of a 900 x 700 bitmap. The buffer is asked
    for the control only. }
  t := TTarget.Create(900, 700);
  try
    SetWindowOrgEx(t.DC, -30, -20, nil);
    AssertTrue('painted', TyWin32PaintThroughSharedBuffer(t.DC, 50, 40, @PaintGreen));
    SetWindowOrgEx(t.DC, 0, 0, nil);
    shown := Rect(30, 20, 80, 60);
    AssertEquals('the control shows the picture', 0, t.Others(shown, cGreen));
    AssertEquals('nothing outside the control was touched', 0, t.TouchedOutside(shown));
    size := TyWin32SharedBufferSize;
    AssertTrue('the bitmap is sized for the control, not for the DC: ' + IntToStr(size.cx) + 'x'
      + IntToStr(size.cy), (size.cx >= 50) and (size.cx < 200) and (size.cy >= 40) and (size.cy < 200));
  finally
    t.Free;
  end;
end;

procedure TTySharedPaintBufferTest.PaintABandFarDown(ADC: HDC);
begin
  Inc(FCalls);
  // in the control's coordinates: a red band at 15050..15100, green around it
  Fill(ADC, Rect(0, 14000, 300, 16000), cGreen);
  Fill(ADC, Rect(0, 15050, 300, 15100), cRed);
end;

procedure TTySharedPaintBufferTest.TestTheBitmapIsAsLargeAsTheUpdateNotAsTheControl;
var
  t: TTarget;
  size: TSize;
begin
  { The content of a scroll box: a window 20000 px tall of which 200 show, far down. Its paint
    DC shows rows 15000..15200 of it -- here a 300 x 200 bitmap whose origin is moved there. }
  t := TTarget.Create(300, 200);
  try
    SetWindowOrgEx(t.DC, 0, 15000, nil);
    AssertTrue('painted', TyWin32PaintThroughSharedBuffer(t.DC, 300, 20000, @PaintABandFarDown));
    SetWindowOrgEx(t.DC, 0, 0, nil);
    AssertEquals('above the band', 0, t.Others(Rect(0, 0, 300, 50), cGreen));
    AssertEquals('the band, where the control drew it', 0, t.Others(Rect(0, 50, 300, 100), cRed));
    AssertEquals('below the band', 0, t.Others(Rect(0, 100, 300, 200), cGreen));
    size := TyWin32SharedBufferSize;
    AssertTrue('the bitmap is as tall as what shows, not as the control: ' + IntToStr(size.cy),
      (size.cy >= 200) and (size.cy < 400));
  finally
    t.Free;
  end;
end;

procedure TTySharedPaintBufferTest.TestWhatAPaintLeavesOutIsButtonFaceNotTheLastPicture;
var
  t: TTarget;
  face: Cardinal;
begin
  t := TTarget.Create(120, 80);
  try
    AssertTrue('first', TyWin32PaintThroughSharedBuffer(t.DC, 120, 80, @PaintRed));
    AssertEquals('the first picture', 0, t.Others(Rect(0, 0, 120, 80), cRed));
    // the next control paints nothing: it must not show the one before it
    AssertTrue('second', TyWin32PaintThroughSharedBuffer(t.DC, 120, 80, @PaintNothing));
    face := PixelOfColorRef(GetSysColor(COLOR_BTNFACE));
    AssertEquals('what was left out is the button face the LCL fills its buffer with', 0,
      t.Others(Rect(0, 0, 120, 80), face));
  finally
    t.Free;
  end;
end;

procedure TTySharedPaintBufferTest.TestThePaintIsClippedToTheBox;
var
  t: TTarget;
  box: TRect;
begin
  t := TTarget.Create(200, 100);
  try
    box := Rect(30, 20, 90, 70);
    t.Clip(box);
    AssertTrue('painted', TyWin32PaintThroughSharedBuffer(t.DC, 200, 100, @PaintAndLook));
    AssertTrue('a clip there is', (FSeenClipKind = SIMPLEREGION) or (FSeenClipKind = COMPLEXREGION));
    AssertEquals('left', box.Left, FSeenClip.Left);
    AssertEquals('top', box.Top, FSeenClip.Top);
    AssertEquals('right', box.Right, FSeenClip.Right);
    AssertEquals('bottom', box.Bottom, FSeenClip.Bottom);
    AssertEquals('the window origin is left for the paint to move, x', 0, FSeenOrg.X);
    AssertEquals('the window origin is left for the paint to move, y', 0, FSeenOrg.Y);
  finally
    t.Free;
  end;
end;

procedure TTySharedPaintBufferTest.PaintGreenAndCount(ADC: HDC);
var
  x, y: Integer;
begin
  Fill(ADC, Rect(0, 0, 200, 100), cGreen);
  FGreenPixels := 0;
  { GetPixel answers CLR_INVALID for a point outside the clip region or outside the bitmap }
  for y := 0 to 99 do
    for x := 0 to 199 do
      if GetPixel(ADC, x, y) = Rgb32(cGreen) then Inc(FGreenPixels);
end;

procedure TTySharedPaintBufferTest.TestThePaintIsClippedToWhatShowsOfTheBox;
var
  t: TTarget;
  whole, child: HRGN;
begin
  { #645: a container's update is what shows between its children. Its box is nearly all of the
    container, and all of that was filled, drawn and copied. }
  t := TTarget.Create(200, 100);
  whole := CreateRectRgn(10, 5, 190, 95);
  child := CreateRectRgn(20, 15, 180, 90);
  try
    CombineRgn(whole, whole, child, RGN_DIFF);
    SelectClipRgn(t.DC, whole);
    AssertTrue('painted', TyWin32PaintThroughSharedBuffer(t.DC, 200, 100, @PaintGreenAndCount));
    AssertEquals('the paint reaches what shows and no more', 180 * 90 - 160 * 75, FGreenPixels);
    AssertEquals('and all of that is on the target: above the child', 0,
      t.Others(Rect(10, 5, 190, 15), cGreen));
    AssertEquals('beside it', 0, t.Others(Rect(180, 15, 190, 90), cGreen));
    AssertEquals('under it', 0, t.Others(Rect(10, 90, 190, 95), cGreen));
    AssertEquals('the child''s place is as it was', 0, t.Others(Rect(20, 15, 180, 90), cMarker));
    AssertEquals('and so is what lies outside the box', 0, t.TouchedOutside(Rect(10, 5, 190, 95)));
  finally
    DeleteObject(whole);
    DeleteObject(child);
    t.Free;
  end;
end;

function RegionOfAnotherScale(ADC: HDC; ARgn: HRGN): Boolean;
var
  part: HRGN;
begin
  { half the coordinates, as a system that scales the window's pixels might hand it out }
  SetRectRgn(ARgn, 5, 2, 95, 47);
  part := CreateRectRgn(10, 7, 90, 45);
  CombineRgn(ARgn, ARgn, part, RGN_DIFF);
  DeleteObject(part);
  Result := True;
end;

procedure TTySharedPaintBufferTest.TestARegionTheSystemMeasuresOtherwiseIsNotUsed;
var
  t: TTarget;
  whole, child: HRGN;
  prev: TTyWin32ShownRegionFn;
begin
  { The region comes in the screen's coordinates. Where they are not the paint's -- a window the
    system scales for a program that knows no DPI -- its box is not the clip box, and the paint
    is clipped to the box as before. }
  t := TTarget.Create(200, 100);
  whole := CreateRectRgn(10, 5, 190, 95);
  child := CreateRectRgn(20, 15, 180, 90);
  prev := TyWin32ShownRegion;
  TyWin32ShownRegion := @RegionOfAnotherScale;
  try
    CombineRgn(whole, whole, child, RGN_DIFF);
    SelectClipRgn(t.DC, whole);
    AssertTrue('painted', TyWin32PaintThroughSharedBuffer(t.DC, 200, 100, @PaintGreenAndCount));
    AssertEquals('the paint has the whole box', 180 * 90, FGreenPixels);
    AssertEquals('above the child', 0, t.Others(Rect(10, 5, 190, 15), cGreen));
    AssertEquals('under it', 0, t.Others(Rect(10, 90, 190, 95), cGreen));
  finally
    TyWin32ShownRegion := prev;
    DeleteObject(whole);
    DeleteObject(child);
    t.Free;
  end;
end;

procedure TTySharedPaintBufferTest.TestTheBitmapIsKeptAndGrowsSideBySide;
var
  t: TTarget;
  size: TSize;
begin
  { The LCL makes its bitmap again whenever either side is smaller than the window, at the
    window's size: a wide control after a tall one, and back, is a new bitmap every time. }
  t := TTarget.Create(400, 400);
  try
    AssertTrue('wide', TyWin32PaintThroughSharedBuffer(t.DC, 300, 40, @PaintGreen));
    AssertEquals('the first paint makes the bitmap', 1, GBitmapsMade);
    AssertTrue('tall', TyWin32PaintThroughSharedBuffer(t.DC, 40, 300, @PaintGreen));
    AssertEquals('a taller control makes it grow', 2, GBitmapsMade);
    size := TyWin32SharedBufferSize;
    AssertTrue('and it keeps the width it had: ' + IntToStr(size.cx), size.cx >= 300);
    AssertTrue('with the new height: ' + IntToStr(size.cy), size.cy >= 300);
    AssertTrue('wide again', TyWin32PaintThroughSharedBuffer(t.DC, 300, 40, @PaintGreen));
    AssertTrue('tall again', TyWin32PaintThroughSharedBuffer(t.DC, 40, 300, @PaintGreen));
    AssertTrue('both at once', TyWin32PaintThroughSharedBuffer(t.DC, 300, 300, @PaintGreen));
    AssertEquals('after which nothing that fits makes another', 2, GBitmapsMade);
    AssertEquals('the last picture is there', 0, t.Others(Rect(0, 0, 300, 300), cGreen));

    // the other way round: tall first, and the height is kept when a wider one comes
    TyWin32ReleaseSharedBuffer;
    GBitmapsMade := 0;
    AssertTrue('tall', TyWin32PaintThroughSharedBuffer(t.DC, 40, 300, @PaintGreen));
    AssertTrue('wide', TyWin32PaintThroughSharedBuffer(t.DC, 300, 40, @PaintGreen));
    AssertEquals('two bitmaps', 2, GBitmapsMade);
    AssertTrue('tall again', TyWin32PaintThroughSharedBuffer(t.DC, 40, 300, @PaintGreen));
    AssertEquals('and the tall one fits the second', 2, GBitmapsMade);

    // it grows in steps: a control a few pixels larger than the last does not make another
    TyWin32ReleaseSharedBuffer;
    GBitmapsMade := 0;
    AssertTrue('100 x 50', TyWin32PaintThroughSharedBuffer(t.DC, 100, 50, @PaintGreen));
    AssertTrue('110 x 60', TyWin32PaintThroughSharedBuffer(t.DC, 110, 60, @PaintGreen));
    AssertTrue('120 x 64', TyWin32PaintThroughSharedBuffer(t.DC, 120, 64, @PaintGreen));
    AssertEquals('one bitmap for the three', 1, GBitmapsMade);
  finally
    t.Free;
  end;
end;

procedure TTySharedPaintBufferTest.TestNothingVisibleIsNotPainted;
var
  t: TTarget;
begin
  t := TTarget.Create(100, 60);
  try
    t.Clip(Rect(0, 0, 0, 0));
    AssertFalse('left to the caller', TyWin32PaintThroughSharedBuffer(t.DC, 100, 60, @PaintGreen));
    AssertEquals('the paint did not run', 0, FCalls);
    AssertEquals('and no bitmap was made for it', 0, GBitmapsMade);
    // a clip that lies outside the control is nothing visible too
    t.Clip(Rect(80, 0, 100, 60));
    AssertFalse('outside the control', TyWin32PaintThroughSharedBuffer(t.DC, 50, 60, @PaintGreen));
    AssertEquals('the paint did not run then either', 0, FCalls);
    AssertEquals('nothing touched', 0, t.TouchedOutside(Rect(0, 0, 0, 0)));
  finally
    t.Free;
  end;
end;

procedure TTySharedPaintBufferTest.TestAPaintInsideAPaintKeepsBothPictures;
var
  t: TTarget;
  before, after: DWORD;
  i: Integer;
begin
  t := TTarget.Create(100, 80);
  FInner := TTarget.Create(60, 30);
  try
    AssertTrue('outer', TyWin32PaintThroughSharedBuffer(t.DC, 100, 80, @PaintHalvesAroundAnother));
    AssertTrue('the inner paint was buffered too', FInnerDone);
    AssertEquals('the inner picture', 0, TTarget(FInner).Others(Rect(0, 0, 60, 30), cBlue));
    AssertEquals('the outer picture, the half painted before the inner paint', 0,
      t.Others(Rect(0, 0, 50, 80), cGreen));
    AssertEquals('and the half painted after it', 0, t.Others(Rect(50, 0, 100, 80), cRed));
    // the inner paint's bitmap is its own and goes when it ends
    before := GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS);
    for i := 1 to 40 do
      TyWin32PaintThroughSharedBuffer(t.DC, 100, 80, @PaintHalvesAroundAnother);
    after := GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS);
    AssertTrue('GDI objects left behind by 40 nested paints: ' + IntToStr(Integer(after) - Integer(before)),
      Integer(after) - Integer(before) < 20);
  finally
    t.Free;
  end;
end;

procedure TTySharedPaintBufferTest.TestAnExceptionInThePaintLeavesTheBufferUsable;
var
  t: TTarget;
  raised: Boolean;
  made: Integer;
begin
  t := TTarget.Create(100, 60);
  try
    AssertTrue('a first paint', TyWin32PaintThroughSharedBuffer(t.DC, 100, 60, @PaintRed));
    made := GBitmapsMade;
    raised := False;
    try
      TyWin32PaintThroughSharedBuffer(t.DC, 100, 60, @PaintAndRaise);
    except
      on EInvalidOperation do raised := True;
    end;
    AssertTrue('the exception reaches the caller', raised);
    AssertTrue('the next paint works', TyWin32PaintThroughSharedBuffer(t.DC, 100, 60, @PaintGreen));
    AssertEquals('and shows', 0, t.Others(Rect(0, 0, 100, 60), cGreen));
    AssertEquals('through the same bitmap: the failed paint did not leave it taken', made,
      GBitmapsMade);
  finally
    t.Free;
  end;
end;

procedure TTySharedPaintBufferTest.TestThePaintDcComesBackAsItWas;
var
  t: TTarget;
begin
  t := TTarget.Create(100, 60);
  try
    AssertTrue('a paint that moves the origin and narrows the clip',
      TyWin32PaintThroughSharedBuffer(t.DC, 100, 60, @PaintAndDisturb));
    AssertTrue('the next', TyWin32PaintThroughSharedBuffer(t.DC, 100, 60, @PaintAndLook));
    AssertEquals('origin x', 0, FSeenOrg.X);
    AssertEquals('origin y', 0, FSeenOrg.Y);
    AssertEquals('clip right', 100, FSeenClip.Right);
    AssertEquals('clip bottom', 60, FSeenClip.Bottom);
    AssertTrue('and paints all of it', TyWin32PaintThroughSharedBuffer(t.DC, 100, 60, @PaintGreen));
    AssertEquals('whole picture', 0, t.Others(Rect(0, 0, 100, 60), cGreen));
  finally
    t.Free;
  end;
end;

procedure TTySharedPaintBufferTest.TestAFailedAllocationLeavesThePaintToTheCaller;
var
  t: TTarget;
  size: TSize;
begin
  t := TTarget.Create(100, 60);
  try
    GFailBitmaps := True;
    AssertFalse('no bitmap: left to the caller',
      TyWin32PaintThroughSharedBuffer(t.DC, 100, 60, @PaintGreen));
    AssertEquals('the paint did not run', 0, FCalls);
    size := TyWin32SharedBufferSize;
    AssertEquals('nothing kept', 0, size.cx + size.cy);
    AssertEquals('the target is as it was', 0, t.Others(Rect(0, 0, 100, 60), cMarker));
    GFailBitmaps := False;
    AssertTrue('and the next paint tries again', TyWin32PaintThroughSharedBuffer(t.DC, 100, 60, @PaintGreen));
    AssertEquals('painted', 0, t.Others(Rect(0, 0, 100, 60), cGreen));
  finally
    t.Free;
  end;
end;

function GdiSetLayout(ADC: HDC; ALayout: DWORD): DWORD; stdcall; external 'gdi32.dll' name 'SetLayout';

procedure TTySharedPaintBufferTest.TestAMirroredTargetGetsWhatAStraightPaintGives;
const
  LAYOUT_RTL = 1;
var
  straight, buffered, plain, plainBuffered: TTarget;
  x, y, diff, letter: Integer;
begin
  { A WS_EX_LAYOUTRTL window's paint DC is mirrored; the picture must come out as it does when
    the control paints straight onto it. The buffer's DC is one for all windows: it is made
    by a plain paint first, so that the mirrored one has to turn it, and a plain paint after
    that has to turn it back. }
  straight := TTarget.Create(120, 40);
  buffered := TTarget.Create(120, 40);
  plain := TTarget.Create(120, 40);
  plainBuffered := TTarget.Create(120, 40);
  try
    AssertTrue('a plain paint first', TyWin32PaintThroughSharedBuffer(plain.DC, 120, 40, @PaintGreen));

    GdiSetLayout(straight.DC, LAYOUT_RTL);
    GdiSetLayout(buffered.DC, LAYOUT_RTL);
    // an update box that starts at neither corner, on both
    straight.Clip(Rect(10, 6, 100, 30));
    buffered.Clip(Rect(10, 6, 100, 30));
    PaintLeftThird(straight.DC);
    AssertTrue('painted', TyWin32PaintThroughSharedBuffer(buffered.DC, 120, 40, @PaintLeftThird));
    AssertEquals('mirrored: the green third is on the right', cGreen, straight.Pixel(100, 10));
    AssertEquals('and the rest left of it', cBlue, straight.Pixel(40, 10));
    AssertEquals('outside the box nothing', cMarker, straight.Pixel(5, 10));
    letter := 0;
    for y := 0 to 39 do
      for x := 0 to 119 do
        if straight.Pixel(x, y) = $00FFFFFF then Inc(letter);
    AssertTrue('the letter is there: ' + IntToStr(letter), letter > 30);
    diff := 0;
    for y := 0 to 39 do
      for x := 0 to 119 do
        if straight.Pixel(x, y) <> buffered.Pixel(x, y) then Inc(diff);
    AssertEquals('mirrored: pixels that differ from the straight paint', 0, diff);

    // and a plain window after the mirrored one
    plain.Free;
    plain := TTarget.Create(120, 40);
    PaintLeftThird(plain.DC);
    AssertTrue('plain again', TyWin32PaintThroughSharedBuffer(plainBuffered.DC, 120, 40, @PaintLeftThird));
    AssertEquals('plain: the green third is on the left', cGreen, plain.Pixel(10, 10));
    diff := 0;
    for y := 0 to 39 do
      for x := 0 to 119 do
        if plain.Pixel(x, y) <> plainBuffered.Pixel(x, y) then Inc(diff);
    AssertEquals('plain after mirrored: pixels that differ from the straight paint', 0, diff);
  finally
    straight.Free;
    buffered.Free;
    plain.Free;
    plainBuffered.Free;
  end;
end;

procedure TTySharedPaintBufferTest.TestReleasingFreesTheBitmapAndTheNextPaintMakesIt;
var
  t: TTarget;
  size: TSize;
begin
  t := TTarget.Create(100, 60);
  try
    AssertTrue('a paint', TyWin32PaintThroughSharedBuffer(t.DC, 100, 60, @PaintRed));
    size := TyWin32SharedBufferSize;
    AssertTrue('a bitmap is kept', (size.cx >= 100) and (size.cy >= 60));
    TyWin32ReleaseSharedBuffer;
    size := TyWin32SharedBufferSize;
    AssertEquals('released', 0, size.cx + size.cy);
    AssertTrue('the next paint', TyWin32PaintThroughSharedBuffer(t.DC, 100, 60, @PaintGreen));
    AssertEquals('makes it again', 2, GBitmapsMade);
    AssertEquals('and shows', 0, t.Others(Rect(0, 0, 100, 60), cGreen));
  finally
    t.Free;
  end;
end;

procedure TTySharedPaintBufferTest.ReleaseThenPaintGreen(ADC: HDC);
begin
  TyWin32ReleaseSharedBuffer;
  PaintGreen(ADC);
end;

procedure TTySharedPaintBufferTest.TestReleasingDuringAPaintKeepsItsPicture;
var
  t: TTarget;
begin
  t := TTarget.Create(100, 60);
  try
    AssertTrue('painted', TyWin32PaintThroughSharedBuffer(t.DC, 100, 60, @ReleaseThenPaintGreen));
    AssertEquals('the picture of the paint that was running', 0, t.Others(Rect(0, 0, 100, 60), cGreen));
    AssertTrue('and its bitmap is still kept', TyWin32SharedBufferSize.cx >= 100);
  finally
    t.Free;
  end;
end;

{ ---- TTyControlOwnBufferTest ------------------------------------------------------------- }

type
  { A control whose picture is two halves, and which remembers where it was asked to draw. }
  TBufProbe = class(TTyCustomControl)
  public
    PaintDCs: array of HDC;
    PaintKinds: array of DWORD;   // GetObjectType of each, while the DC was alive
    EraseDCs: array of HDC;
    DrawNothing: Boolean;
    InPaint: TNotifyEvent;
    procedure Paint; override;
    procedure EraseBackground(DC: HDC); override;
    procedure Designing(AOn: Boolean);
    procedure TakeParentBackground;
  end;

  { A descendant that answers the erase message itself, as flicker-shy code does. }
  TEraseProbe = class(TBufProbe)
  public
    MsgDCs: array of HDC;
    procedure WMErase(var Message: TLMEraseBkgnd); message LM_ERASEBKGND;
  end;

procedure TBufProbe.Paint;
begin
  SetLength(PaintDCs, Length(PaintDCs) + 1);
  PaintDCs[High(PaintDCs)] := Canvas.Handle;
  SetLength(PaintKinds, Length(PaintDCs));
  PaintKinds[High(PaintKinds)] := GetObjectType(Canvas.Handle);
  if DrawNothing then Exit;
  Fill(Canvas.Handle, Rect(0, 0, Width div 2, Height), cGreen);
  Fill(Canvas.Handle, Rect(Width div 2, 0, Width, Height), cBlue);
  if Assigned(InPaint) then InPaint(Self);
end;

procedure TBufProbe.EraseBackground(DC: HDC);
begin
  SetLength(EraseDCs, Length(EraseDCs) + 1);
  EraseDCs[High(EraseDCs)] := DC;
  inherited EraseBackground(DC);
end;

procedure TBufProbe.Designing(AOn: Boolean);
begin
  SetDesigning(AOn, False);
end;

procedure TBufProbe.TakeParentBackground;
begin
  ControlStyle := ControlStyle + [csParentBackground] - [csOpaque];
end;

procedure TEraseProbe.WMErase(var Message: TLMEraseBkgnd);
begin
  SetLength(MsgDCs, Length(MsgDCs) + 1);
  MsgDCs[High(MsgDCs)] := Message.DC;
  Message.Result := 1;
end;

procedure TTyControlOwnBufferTest.SetUp;
var
  f: TForm;
begin
  TyWin32ReleaseSharedBuffer;
  f := TForm.CreateNew(nil);
  f.SetBounds(-6000, -6000, 400, 300);
  FForm := f;
  GPrevTakes := TyWin32SharedBufferTakes;
  TyWin32SharedBufferTakes := @TakesTheFake;
  GTaken := 0;
  GTaken2 := 0;
  FOnPaintDC := 0;
end;

procedure TTyControlOwnBufferTest.TearDown;
begin
  TyWin32SharedBufferTakes := GPrevTakes;
  GTaken := 0;
  GTaken2 := 0;
  FreeAndNil(FForm);
  TyWin32ReleaseSharedBuffer;
end;

function TTyControlOwnBufferTest.NewProbe(AWidth: Integer; AHeight: Integer): TObject;
var
  p: TBufProbe;
begin
  p := TBufProbe.Create(TForm(FForm));
  p.SetBounds(10, 10, AWidth, AHeight);
  p.Parent := TForm(FForm);
  p.HandleNeeded;
  Result := p;
end;

procedure TTyControlOwnBufferTest.HandleOnPaint(Sender: TObject);
var
  p: TBufProbe;
begin
  p := TBufProbe(Sender);
  FOnPaintDC := p.Canvas.Handle;
  Fill(p.Canvas.Handle, Rect(0, 0, 20, 20), cYellow);
end;

procedure TTyControlOwnBufferTest.TestAtRunTimeTheLclDoesNotBufferAControlThatBuffersItself;
var
  p: TBufProbe;
  plain: TCustomControl;
begin
  p := TBufProbe(NewProbe);
  AssertTrue('the control asks for double buffering, as every Ty control does', p.DoubleBuffered);
  AssertFalse('at run time the LCL is told not to buffer it: the control does',
    TWSWinControlClass(p.WidgetSetClass).GetDoubleBuffered(p));
  p.Designing(True);
  try
    AssertTrue('in the designer the LCL''s buffer stays',
      TWSWinControlClass(p.WidgetSetClass).GetDoubleBuffered(p));
  finally
    p.Designing(False);
  end;
  p.DoubleBuffered := False;
  AssertFalse('and a control that asks for none gets none',
    TWSWinControlClass(p.WidgetSetClass).GetDoubleBuffered(p));
  // only Ty controls: another custom control is buffered as before
  plain := TCustomControl.Create(TForm(FForm));
  plain.Parent := TForm(FForm);
  plain.DoubleBuffered := True;
  AssertTrue('a control that is not ours is left to the LCL',
    TWSWinControlClass(plain.WidgetSetClass).GetDoubleBuffered(plain));
end;

procedure TTyControlOwnBufferTest.TestTheLclStillBuffersWhereItPaintsTheParentIn;
var
  pages: TPageControl;
  sheet: TTabSheet;
  onPage, opaque, withFlag, deep: TBufProbe;
  holder: TCustomControl;
  info: PWin32WindowInfo;
begin
  { Where the LCL paints the parent's background into a control before the control paints (a
    themed native tab page above it, or csParentBackground), it does so into the DC it hands
    on: unbuffered that is the screen, a flash at every repaint, and what the control leaves
    out would no longer be the parent. There the LCL's buffer stays.

    The LCL marks the windows under a themed tab page as it makes them (needParentPaint in its
    window info). A test program is not themed, so the mark is set here as a themed one has it. }
  pages := TPageControl.Create(TForm(FForm));
  pages.SetBounds(0, 80, 300, 200);
  pages.Parent := TForm(FForm);
  sheet := pages.AddTabSheet;
  onPage := TBufProbe.Create(TForm(FForm));
  onPage.SetBounds(5, 5, 100, 40);
  onPage.Parent := sheet;
  onPage.HandleNeeded;
  info := GetWin32WindowInfo(onPage.Handle);
  AssertEquals('the LCL''s own mark follows the theme', ThemeServices.ThemesEnabled,
    info^.needParentPaint);
  info^.needParentPaint := False;
  AssertFalse('under a page that is not painted in, the control buffers itself',
    TWSWinControlClass(onPage.WidgetSetClass).GetDoubleBuffered(onPage));
  info^.needParentPaint := True;
  AssertTrue('under a page that is, the LCL buffers',
    TWSWinControlClass(onPage.WidgetSetClass).GetDoubleBuffered(onPage));
  onPage.DoubleBuffered := False;
  AssertFalse('unless the control asks for no buffer at all',
    TWSWinControlClass(onPage.WidgetSetClass).GetDoubleBuffered(onPage));

  // the page need not be the control's own parent
  holder := TCustomControl.Create(TForm(FForm));
  holder.SetBounds(120, 5, 150, 80);
  holder.Parent := sheet;
  deep := TBufProbe.Create(TForm(FForm));
  deep.SetBounds(5, 5, 100, 40);
  deep.Parent := holder;
  deep.HandleNeeded;
  GetWin32WindowInfo(deep.Handle)^.needParentPaint := True;
  AssertTrue('a control further down under the page: the LCL buffers',
    TWSWinControlClass(deep.WidgetSetClass).GetDoubleBuffered(deep));

  // an opaque control is never painted into (GetNeedParentPaint)
  opaque := TBufProbe.Create(TForm(FForm));
  opaque.ControlStyle := opaque.ControlStyle + [csOpaque];
  opaque.SetBounds(5, 50, 100, 40);
  opaque.Parent := sheet;
  opaque.HandleNeeded;
  GetWin32WindowInfo(opaque.Handle)^.needParentPaint := True;
  AssertFalse('an opaque control under the page buffers itself',
    TWSWinControlClass(opaque.WidgetSetClass).GetDoubleBuffered(opaque));

  withFlag := TBufProbe(NewProbe);
  withFlag.TakeParentBackground;
  AssertEquals('csParentBackground: the LCL paints the parent in, and buffers, when themes are on',
    ThemeServices.ThemesEnabled,
    TWSWinControlClass(withFlag.WidgetSetClass).GetDoubleBuffered(withFlag));
end;

procedure TTyControlOwnBufferTest.TestAPaintOnAWindowDcGoesThroughTheBuffer;
var
  p: TBufProbe;
  t: TTarget;
begin
  p := TBufProbe(NewProbe(120, 60));
  t := TTarget.Create(200, 100);
  try
    GTaken := t.DC;
    LclPaint(p, t.DC);
    AssertEquals('painted once', 1, Length(p.PaintDCs));
    AssertTrue('into the buffer, not onto the window', p.PaintDCs[0] <> t.DC);
    AssertEquals('the left half arrived', 0, t.Others(Rect(0, 0, 60, 60), cGreen));
    AssertEquals('the right half arrived', 0, t.Others(Rect(60, 0, 120, 60), cBlue));
    AssertEquals('nothing outside the control', 0, t.TouchedOutside(Rect(0, 0, 120, 60)));
  finally
    t.Free;
  end;
end;

procedure TTyControlOwnBufferTest.TestTheBufferedPictureIsThePictureOfAStraightPaint;
var
  b: TTyButton;
  straight, buffered: TTarget;
  x, y, diff, painted: Integer;
begin
  // a real control, drawn by the theme: rounded corners over the parent's background, text
  b := TTyButton.Create(TForm(FForm));
  b.SetBounds(10, 10, 110, 34);
  b.Caption := 'Buffered';
  b.Parent := TForm(FForm);
  b.HandleNeeded;
  straight := TTarget.Create(110, 34);
  buffered := TTarget.Create(110, 34);
  try
    LclPaint(b, straight.DC);   // a memory DC: erased and painted straight
    GTaken := buffered.DC;
    LclPaint(b, buffered.DC);
    diff := 0;
    painted := 0;
    for y := 0 to 33 do
      for x := 0 to 109 do
      begin
        if straight.Pixel(x, y) <> buffered.Pixel(x, y) then Inc(diff);
        if buffered.Pixel(x, y) <> cMarker then Inc(painted);
      end;
    AssertEquals('the button painted all of itself', 110 * 34, painted);
    AssertEquals('pixels that differ from the straight paint', 0, diff);
  finally
    straight.Free;
    buffered.Free;
  end;
end;

procedure TTyControlOwnBufferTest.TestTheLclsEraseIsKeptOffTheWindowAndGoesIntoTheBuffer;
var
  p: TBufProbe;
  t: TTarget;
  red: Cardinal;
begin
  p := TBufProbe(NewProbe(120, 60));
  p.Color := TColor($000000D0);   // red as a TColor ($00BBGGRR)
  red := $00D00000;
  p.DrawNothing := True;
  t := TTarget.Create(200, 100);
  try
    GTaken := t.DC;
    // 1. the LCL erases before it paints: on a window DC that is the screen
    AssertEquals('answered as erased', 1, LclErase(p, t.DC));
    AssertEquals('EraseBackground was not run for the window', 0, Length(p.EraseDCs));
    AssertEquals('and the window was not touched', 0, t.TouchedOutside(Rect(0, 0, 0, 0)));
    // 2. the paint: the erase is made up for in the buffer, and arrives with the picture
    p.Perform(LM_PAINT, WParam(t.DC), 0);
    AssertEquals('one erase', 1, Length(p.EraseDCs));
    AssertTrue('into the buffer', p.EraseDCs[0] <> t.DC);
    AssertEquals('the same DC the paint got', PtrUInt(p.PaintDCs[0]), PtrUInt(p.EraseDCs[0]));
    AssertEquals('what the paint left out is the control''s own colour', 0,
      t.Others(Rect(0, 0, 120, 60), red));
    // 3. and again: the next repaint is treated the same
    AssertEquals('answered as erased, the second time', 1, LclErase(p, t.DC));
    AssertEquals('EraseBackground was not run for the window, the second time', 1, Length(p.EraseDCs));
    p.Perform(LM_PAINT, WParam(t.DC), 0);
    AssertEquals('two erases in all', 2, Length(p.EraseDCs));
    AssertTrue('the second into the buffer too', p.EraseDCs[1] <> t.DC);
  finally
    t.Free;
  end;
end;

procedure TTyControlOwnBufferTest.TestAnEraseTheLclDidNotAskForIsLeftAlone;
var
  p: TBufProbe;
  t: TTarget;
begin
  { BeginPaint sends an erase of its own; the LCL does not erase for it (no wcfEraseBackground)
    and the answer stays 0. Nothing about that changes. }
  p := TBufProbe(NewProbe);
  t := TTarget.Create(200, 100);
  try
    GTaken := t.DC;
    AssertEquals('not answered', 0, p.Perform(LM_ERASEBKGND, WParam(t.DC), 0));
    AssertEquals('nothing erased', 0, Length(p.EraseDCs));
    AssertEquals('nothing touched', 0, t.TouchedOutside(Rect(0, 0, 0, 0)));
    // nor after a paint through the buffer, which erased with the LCL's flag itself
    LclPaint(p, t.DC);
    AssertEquals('the paint erased once', 1, Length(p.EraseDCs));
    AssertEquals('not answered after it either', 0, p.Perform(LM_ERASEBKGND, WParam(t.DC), 0));
    AssertEquals('and nothing more erased', 1, Length(p.EraseDCs));
    p.Perform(LM_PAINT, WParam(t.DC), 0);
    AssertTrue('nor held: the paint that follows is on its own', p.PaintDCs[High(p.PaintDCs)] = t.DC);
  finally
    t.Free;
  end;
end;

procedure TTyControlOwnBufferTest.TestADescendantsEraseHandlerGetsTheBuffer;
var
  p: TEraseProbe;
  t: TTarget;
begin
  p := TEraseProbe.Create(TForm(FForm));
  p.SetBounds(10, 10, 120, 60);
  p.Parent := TForm(FForm);
  p.HandleNeeded;
  t := TTarget.Create(200, 100);
  try
    GTaken := t.DC;
    LclErase(p, t.DC);
    AssertEquals('the handler is not run for the window', 0, Length(p.MsgDCs));
    p.Perform(LM_PAINT, WParam(t.DC), 0);
    AssertEquals('it is run once, with the paint', 1, Length(p.MsgDCs));
    AssertTrue('and handed the buffer, as the LCL handed it its own',
      (p.MsgDCs[0] <> t.DC) and (p.MsgDCs[0] = p.PaintDCs[0]));
  finally
    t.Free;
  end;
end;

procedure TTyControlOwnBufferTest.TestWithoutDoubleBufferedTheControlPaintsStraight;
var
  p: TBufProbe;
  t: TTarget;
begin
  p := TBufProbe(NewProbe(120, 60));
  p.DoubleBuffered := False;
  p.Color := TColor($000000D0);
  t := TTarget.Create(200, 100);
  try
    GTaken := t.DC;
    LclErase(p, t.DC);
    AssertEquals('the erase goes where the LCL sent it', 1, Length(p.EraseDCs));
    AssertTrue('onto the window', p.EraseDCs[0] = t.DC);
    AssertEquals('which shows it', 0, t.Others(Rect(0, 0, 120, 60), cRed));
    p.Perform(LM_PAINT, WParam(t.DC), 0);
    AssertEquals('painted once', 1, Length(p.PaintDCs));
    AssertTrue('onto the window too', p.PaintDCs[0] = t.DC);
    AssertEquals('and erased only that once', 1, Length(p.EraseDCs));
  finally
    t.Free;
  end;
end;

procedure TTyControlOwnBufferTest.TestOnPaintDrawsIntoTheBuffer;
var
  p: TBufProbe;
  t: TTarget;
begin
  p := TBufProbe(NewProbe(120, 60));
  p.OnPaint := @HandleOnPaint;
  t := TTarget.Create(200, 100);
  try
    GTaken := t.DC;
    LclPaint(p, t.DC);
    AssertTrue('the handler ran', FOnPaintDC <> 0);
    AssertTrue('on the buffer: what it draws arrives with the picture, not after it',
      (FOnPaintDC <> t.DC) and (FOnPaintDC = p.PaintDCs[0]));
    AssertEquals('and it shows, over the control''s own picture', 0, t.Others(Rect(0, 0, 20, 20), cYellow));
    AssertEquals('which is around it', cGreen, t.Pixel(30, 30));
  finally
    t.Free;
  end;
end;

procedure TTyControlOwnBufferTest.TestNothingVisibleIsStillErasedAndPaintedOnce;
var
  p: TBufProbe;
  t: TTarget;
begin
  { A window nothing of which shows -- covered, or off the screen -- still gets its paint, so
    that an OnPaint handler runs as often as it did; straight onto the DC, which clips it away. }
  p := TBufProbe(NewProbe(120, 60));
  t := TTarget.Create(200, 100);
  try
    GTaken := t.DC;
    t.Clip(Rect(0, 0, 0, 0));
    LclErase(p, t.DC);
    p.Perform(LM_PAINT, WParam(t.DC), 0);
    AssertEquals('painted once', 1, Length(p.PaintDCs));
    AssertTrue('straight onto the DC', p.PaintDCs[0] = t.DC);
    AssertEquals('and erased once, there too: the LCL''s erase was held back for the paint', 1,
      Length(p.EraseDCs));
    AssertTrue('the erase''s DC', p.EraseDCs[0] = t.DC);
    AssertEquals('no bitmap was made for it', 0, TyWin32SharedBufferSize.cx);
  finally
    t.Free;
  end;
end;

type
  { a panel that says when it is painted: the erase comes first in every paint }
  TSeenPanel = class(TTyPanel)
  public
    Erases, Whole: Integer;
    procedure EraseBackground(DC: HDC); override;
    procedure Invalidate; override;
  end;

  TOwnPaintPanel = class(TSeenPanel)
  protected
    procedure Paint; override;
  end;

procedure TSeenPanel.EraseBackground(DC: HDC);
begin
  Inc(Erases);
  inherited EraseBackground(DC);
end;

procedure TSeenPanel.Invalidate;
begin
  Inc(Whole);
  inherited Invalidate;
end;

procedure TOwnPaintPanel.Paint;
begin
  inherited Paint;
end;

{ #653 }
procedure TTyControlOwnBufferTest.TestAContainerNothingOfWhichShowsIsNotPainted;
var
  p: TSeenPanel;
  t: TTarget;
  way, clip: Integer;

  function Paints: Integer;
  var
    before: Integer;
  begin
    before := p.Erases;
    LclPaint(p, t.DC);
    Result := p.Erases - before;
  end;

begin
  for way := 0 to 2 do
  begin
    if way = 2 then p := TOwnPaintPanel.Create(TForm(FForm)) else p := TSeenPanel.Create(TForm(FForm));
    p.SetBounds(10, 10, 120, 60);
    p.Parent := TForm(FForm);
    p.HandleNeeded;
    if way = 1 then p.OnPaint := @HandlePanelPaint;
    for clip := 0 to 4 do
    begin
      t := TTarget.Create(200, 100);
      try
        GTaken := t.DC;
        case clip of
          0: t.Clip(Rect(0, 0, 0, 0));
          1: t.Clip(Rect(120, 0, 200, 100));      { all of it beside the panel }
          2: t.Clip(Rect(0, 60, 200, 100));
          3: t.Clip(Rect(119, 59, 200, 100));     { its last pixel }
        end;
        if (clip > 2) or (way > 0) then
          AssertEquals(Format('way %d, clip %d: painted', [way, clip]), 1, Paints)
        else
          AssertEquals(Format('way %d, clip %d: not painted', [way, clip]), 0, Paints);
      finally
        t.Free;
      end;
    end;
    p.Free;
  end;
end;

procedure TTyControlOwnBufferTest.HandlePanelPaint(Sender: TObject);
begin
  { it is there: that is all it takes }
end;

{ A child on the frame of a panel draws the panel's frame itself. The panel's paint is where a
  change of that frame reaches the child, also when nothing of the panel shows. }
procedure TTyControlOwnBufferTest.TestAnUnpaintedHostStillTellsTheChildrenOnItsFrame;
var
  p, child: TSeenPanel;
  t: TTarget;
  n: Integer;
begin
  p := TSeenPanel.Create(TForm(FForm));
  p.SetBounds(10, 10, 120, 60);
  p.StyleOverride := 'border-width: 2px; border-color: #ff0000;';
  p.Parent := TForm(FForm);
  child := TSeenPanel.Create(TForm(FForm));
  child.Parent := p;
  child.SetBounds(0, 0, 120, 60);
  p.HandleNeeded;
  t := TTarget.Create(200, 100);
  try
    GTaken := t.DC;
    t.Clip(Rect(0, 0, 0, 0));
    LclPaint(p, t.DC);
    p.StyleOverride := 'border-width: 2px; border-color: #00ff00;';
    n := child.Whole;
    LclPaint(p, t.DC);
    AssertTrue('the child hears of the new frame', child.Whole > n);
    n := child.Whole;
    LclPaint(p, t.DC);
    AssertEquals('once', n, child.Whole);
  finally
    t.Free;
    p.Free;
  end;
end;

procedure TTyControlOwnBufferTest.TestAPaintNobodyErasedForIsPaintedStraight;
var
  p: TBufProbe;
  t, t2: TTarget;
begin
  { Perform(LM_PAINT, DC) from somebody's own code paints the control OVER what the DC shows:
    no erase comes with it. Through the buffer the control's rectangle would be replaced, and
    what the control leaves out would be lost. Only the widgetset's pair is buffered. }
  p := TBufProbe(NewProbe(120, 60));
  p.DrawNothing := True;
  t := TTarget.Create(200, 100);
  try
    GTaken := t.DC;
    p.Perform(LM_PAINT, WParam(t.DC), 0);
    AssertEquals('painted once', 1, Length(p.PaintDCs));
    AssertTrue('straight onto the DC', p.PaintDCs[0] = t.DC);
    AssertEquals('not erased', 0, Length(p.EraseDCs));
    AssertEquals('what was there is still there', 0, t.Others(Rect(0, 0, 200, 100), cMarker));
    // an erase held for one DC is not spent on a paint of another ...
    t2 := TTarget.Create(200, 100);
    try
      GTaken2 := t2.DC;
      p.DrawNothing := False;
      LclErase(p, t.DC);
      SetLength(p.PaintDCs, 0);
      p.Perform(LM_PAINT, WParam(t2.DC), 0);
      AssertTrue('a paint of another DC than the one erased for: straight', p.PaintDCs[0] = t2.DC);
      // ... and is gone with it: the next paint of the first DC is on its own again
      p.Perform(LM_PAINT, WParam(t.DC), 0);
      AssertTrue('the pair was broken by the paint between: straight', p.PaintDCs[1] = t.DC);
      // a pair is used up by its paint
      LclPaint(p, t.DC);
      AssertTrue('the pair, buffered', p.PaintDCs[2] <> t.DC);
      p.Perform(LM_PAINT, WParam(t.DC), 0);
      AssertTrue('and a paint after it, with no erase of its own: straight', p.PaintDCs[3] = t.DC);
    finally
      t2.Free;
    end;
  finally
    t.Free;
  end;
end;

procedure TTyControlOwnBufferTest.TestAMemoryDcIsPaintedStraight;
var
  p: TBufProbe;
  t: TTarget;
begin
  { The LCL's own buffer in the designer, WM_PRINTCLIENT into somebody's bitmap: the same pair
    of messages, with a memory DC. That is a buffer already and is not buffered again. }
  TyWin32SharedBufferTakes := GPrevTakes;   // the real rule
  p := TBufProbe(NewProbe(120, 60));
  p.Color := TColor($000000D0);
  t := TTarget.Create(200, 100);
  try
    LclErase(p, t.DC);
    AssertEquals('the erase goes where it was sent', 1, Length(p.EraseDCs));
    AssertTrue('onto the bitmap', p.EraseDCs[0] = t.DC);
    AssertEquals('which shows it', cRed, t.Pixel(100, 50));
    p.Perform(LM_PAINT, WParam(t.DC), 0);
    AssertEquals('painted once', 1, Length(p.PaintDCs));
    AssertTrue('straight', p.PaintDCs[0] = t.DC);
    AssertEquals('and not erased again', 1, Length(p.EraseDCs));
    AssertEquals('no bitmap of ours', 0, TyWin32SharedBufferSize.cx);
    AssertEquals('the picture', cGreen, t.Pixel(10, 10));
  finally
    t.Free;
  end;
end;

function GetDefaultPrinterW(pszBuffer: PWideChar; pcchBuffer: PDWORD): BOOL; stdcall;
  external 'winspool.drv' name 'GetDefaultPrinterW';

{ A DC of the default printer, 0 when the machine has none. }
function AnyPrinterDC: HDC;
var
  name: array[0..511] of WideChar;
  len: DWORD;
begin
  Result := 0;
  len := Length(name);
  if GetDefaultPrinterW(@name[0], @len) then
    Result := CreateDCW(nil, @name[0], nil, nil);
end;

procedure TTyControlOwnBufferTest.TestAWindowsOwnDcIsTaken;
var
  p: TBufProbe;
  t: TTarget;
  dc: HDC;
begin
  p := TBufProbe(NewProbe);
  t := TTarget.Create(20, 20);
  dc := Windows.GetDC(p.Handle);
  try
    AssertTrue('a window''s DC is what the buffer is for', GPrevTakes(dc));
    AssertFalse('a memory DC is not', GPrevTakes(t.DC));
    AssertFalse('nor is no DC', GPrevTakes(0));
  finally
    Windows.ReleaseDC(p.Handle, dc);
    t.Free;
  end;
  // a metafile records the calls: a bitmap in between would turn them into a picture
  dc := CreateEnhMetaFile(0, nil, nil, nil);
  try
    AssertFalse('a metafile is painted straight', GPrevTakes(dc));
  finally
    DeleteEnhMetaFile(CloseEnhMetaFile(dc));
  end;
  // a printer's DC is an OBJ_DC like a window's. Checked where a printer is installed.
  dc := AnyPrinterDC;
  if dc <> 0 then
    try
      AssertFalse('a printer is painted straight', GPrevTakes(dc));
    finally
      DeleteDC(dc);
    end;
end;

var
  GNestedProbe: TBufProbe;
  GNestedTarget: TTarget;

procedure TTyControlOwnBufferTest.NestedPaint(Sender: TObject);
begin
  LclPaint(GNestedProbe, GNestedTarget.DC);
end;

procedure TTyControlOwnBufferTest.TestAControlPaintedFromAnothersPaintKeepsBothPictures;
var
  outer, inner: TBufProbe;
  t, t2: TTarget;
begin
  outer := TBufProbe(NewProbe(120, 60));
  inner := TBufProbe(NewProbe(80, 40));
  t := TTarget.Create(120, 60);
  t2 := TTarget.Create(80, 40);
  try
    GTaken := t.DC;
    GTaken2 := t2.DC;
    GNestedProbe := inner;
    GNestedTarget := t2;
    outer.InPaint := @NestedPaint;   // after its halves are drawn
    LclPaint(outer, t.DC);
    AssertEquals('the inner control painted', 1, Length(inner.PaintDCs));
    AssertTrue('through a bitmap, and not the one the outer paint is using',
      (inner.PaintDCs[0] <> t2.DC) and (inner.PaintDCs[0] <> outer.PaintDCs[0]));
    AssertEquals('inner picture, left', 0, t2.Others(Rect(0, 0, 40, 40), cGreen));
    AssertEquals('inner picture, right', 0, t2.Others(Rect(40, 0, 80, 40), cBlue));
    AssertEquals('outer picture, left', 0, t.Others(Rect(0, 0, 60, 60), cGreen));
    AssertEquals('outer picture, right', 0, t.Others(Rect(60, 0, 120, 60), cBlue));
  finally
    t.Free;
    t2.Free;
  end;
end;

procedure TTyControlOwnBufferTest.TestARealPaintIsNotBufferedByTheLcl;
var
  p: TBufProbe;
  f: TForm;
begin
  { The whole road once: a real window, a real WM_PAINT. The window is off the screen, so
    nothing of it shows and the control paints straight onto what it is handed -- and what the
    LCL hands a control it does not buffer is the window's paint DC. While the LCL buffered Ty
    controls this was a memory DC of its own. }
  TyWin32SharedBufferTakes := GPrevTakes;   // the real rule
  f := TForm(FForm);
  p := TBufProbe(NewProbe(120, 60));
  Windows.SetWindowPos(f.Handle, 0, -6000, -6000, 0, 0,
    SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE or SWP_SHOWWINDOW);
  try
    // the LCL has not shown the form, so it has not shown what is on it either
    Windows.ShowWindow(p.Handle, SW_SHOWNA);
    AssertTrue('the control''s window is shown', Windows.IsWindowVisible(p.Handle));
    Windows.RedrawWindow(f.Handle, nil, 0, RDW_VALIDATE or RDW_ALLCHILDREN);
    SetLength(p.PaintDCs, 0);
    SetLength(p.EraseDCs, 0);
    // RDW_INTERNALPAINT: nothing of an off-screen window is invalid, and it is painted anyway
    Windows.RedrawWindow(p.Handle, nil, 0, RDW_INVALIDATE or RDW_INTERNALPAINT or RDW_UPDATENOW);
    AssertEquals('one WM_PAINT, one paint', 1, Length(p.PaintDCs));
    AssertEquals('on the window''s own DC, not in a bitmap of the LCL''s', OBJ_DC,
      Integer(p.PaintKinds[0]));
    AssertEquals('erased once', 1, Length(p.EraseDCs));
    AssertTrue('on the same DC', p.EraseDCs[0] = p.PaintDCs[0]);
  finally
    Windows.ShowWindow(f.Handle, SW_HIDE);
  end;
end;

initialization
  RegisterTest(TTySharedPaintBufferTest);
  RegisterTest(TTyControlOwnBufferTest);
{$ENDIF}

end.
