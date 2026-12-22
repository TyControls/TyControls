unit test.paintparts;
{$mode objfpc}{$H+}

{ #654: a tree, a list view and a tool window bar work out only what a repaint asks for.

  THE PICTURE MUST NOT CHANGE. Every state here is painted whole once, and then again and again on
  a canvas clipped to a few rectangles: a corner, one row, two rows with others between them, a
  column, lines a pixel wide, rectangles drawn by lot from a fixed seed. Inside the rectangles
  each of these has to be the whole picture, pixel for pixel. That says nothing is left out that
  can be seen. That something IS left out is counted: the texts drawn, the events that ran.

  What the pointer lights is asked for by the row, not by the control: the picture before and
  the picture after may differ only inside the rectangles that were asked for.

  This unit has what the suites share, and the painter's own: TTyPainter.Shows, the question the
  controls ask. The controls are in test.paintparts.tree, .list and .toolwindows. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Types, Math, Graphics, Controls, Forms, ImgList, StdCtrls, LCLType, LCLIntf,
  fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.PlatformWS, tyControls.Base,
  tyControls.Controller, tyControls.ScrollBar, tyControls.ImageCollection
  {$IFDEF LCLWin32}, tyControls.Win32Layer{$ENDIF};

const
  cW = 300;
  cH = 260;
  cCountedEdge = 23;

type
  TPaintRects = array of TRect;

  { What the controls of the suites ask to have repainted. }
  TAskLog = class
  public
    Whole: Integer;
    Parts: TPaintRects;
    procedure Add(const ARect: TRect);
    procedure Clear;
  end;

  TPartsCase = class(TTestCase)
  protected
    FForm: TForm;
    FCtl: TTyStyleController;
    FLog: TAskLog;
    FSeed: LongWord;
    FRetina: Boolean;
    FFew: Boolean;            { CheckParts with fewer rectangles, where there are many states }
    FAround: TRect;           { and with the four strips along the outside of this one }
    FIcons: TTyImageCollection;
    procedure SetUp; override;
    procedure TearDown; override;
    function Lot(ABelow: Integer): Integer;
    { AControl's own surface, clipped to AParts (its layout pixels); all of it without any }
    function Picture(AControl: TWinControl; const AParts: TPaintRects; AScale: Integer): TBGRABitmap;
    { CheckParts as in a window on a Retina screen: the painter's layer has twice the pixels,
      the canvas counts layout pixels, and so do the application's handlers }
    procedure CheckPartsRetina(const AName: string; AControl: TWinControl);
    { pixels of AParts that differ, by more than ASlack in a channel }
    function Wrong(APart, AWhole: TBGRABitmap; const AParts: TPaintRects; AScale: Integer;
      ASlack: Integer = 0): Integer;
    { AControl painted in parts is AControl painted whole, wherever the parts lie
      -- AGradients: but for a shade here and there. BGRA goes along a row of a gradient by
      adding a step to a Single, and a row begun at another pixel rounds now and then to the
      neighbouring colour (test.win32.shownparts has the same) }
    procedure CheckParts(const AName: string; AControl: TWinControl; AScale: Integer = 1;
      AGradients: Boolean = False);
    { the two pictures differ, and only inside what the control asked to have repainted }
    procedure CheckAsked(const AName: string; ABefore, AAfter: TBGRABitmap; AMaxArea: Integer);
    { CheckParts without the lot: narrow strips one after another, across and down. For what
      stands a few pixels out of its place }
    procedure CheckSweep(const AName: string; AControl: TWinControl);
    { a list of icons, AWidth by AHeight pixels (0: square), that has no other size }
    function BakedIcons(AWidth: Integer; AHeight: Integer = 0): TImageList;
    { six icons for a control that paints them cCountedEdge pixels large. An icon is made at a
      size when it is first painted at it, so how many are made is how many were painted }
    function CountedIcons: TTyVirtualImageList;
    function IconsDrawn: Integer;
    { how many texts one paint of AParts draws; AWithout: those that contain it are not counted }
    function TextsDrawn(AControl: TWinControl; const AParts: TPaintRects): Integer;
    procedure SetScroll(AControl: TWinControl; AHorizontal: Boolean; APosition: Integer);
    { Win32: a paint of APart clears and fills no more than about that }
    procedure CheckPrepared(const AName: string; AControl: TWinControl; const APart: TRect);
    { Win32: the paint messages a window gets, with DoubleBuffered and without: in parts it is
      the whole picture, and both ways it is the same one }
    procedure CheckMessages(const AName: string; AControl: TWinControl);
    { Win32: what AControl asks for reaches its window, and no window inside it }
    procedure CheckWindowIsAsked(AControl: TWinControl);
    procedure HOnPaint(Sender: TObject);
    { what was asked for since the log was cleared: the whole control once, or parts of it }
    procedure CheckAskedWhole(const AName: string; AWhole: Boolean);
  end;

  TTyPainterShowsTest = class(TPartsCase)
  published
    procedure TestACanvasWithoutAClipShowsAllItHasRoomFor;
    procedure TestOnlyWhatTheClipLeavesShows;
    procedure TestBetweenTwoRectanglesNothingShows;
    procedure TestTheAnswerFollowsAMovedOrigin;
    procedure TestTheAnswerIsInLayoutPixelsAtADeviceScale;
    procedure TestTheNextFrameAsksAgain;
    procedure TestWithoutACanvasEverythingShows;
    procedure TestTheClipBoxAloneWhereNothingElseIsTold;
    procedure TestASlantedLineIsTheSameInANarrowClip;
  end;

function RectsOf(const A: array of TRect): TPaintRects;
{ white, for a painter or a control to paint on }
function NewCanvasBitmap(AW, AH: Integer): TBitmap;

implementation

uses
  LMessages {$IFDEF LCLWin32}, tyControls.Win32ClientBuffer{$ENDIF};

type
  TWinControlAccess = class(TWinControl);

function RectsOf(const A: array of TRect): TPaintRects;
var
  i: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for i := 0 to High(A) do Result[i] := A[i];
end;

{ clip ACanvas to AParts, device pixels, as an update region clips a window's }
procedure ClipTo(ACanvas: TCanvas; const AParts: TPaintRects; AScale: Integer);
var
  all, one: HRGN;
  i: Integer;
begin
  all := CreateRectRgn(0, 0, 0, 0);
  for i := 0 to High(AParts) do
  begin
    one := CreateRectRgn(AParts[i].Left * AScale, AParts[i].Top * AScale,
      AParts[i].Right * AScale, AParts[i].Bottom * AScale);
    CombineRgn(all, all, one, RGN_OR);
    DeleteObject(one);
  end;
  SelectClipRGN(ACanvas.Handle, all);
  DeleteObject(all);
end;

{ leave the memory layers are made from red, so that a layer used where it is not clear shows it }
procedure StainTheMemory(AW, AH: Integer);
var
  a: array[0..3] of TBGRABitmap;
  i: Integer;
begin
  for i := 0 to High(a) do
  begin
    a[i] := TyNewLayer(AW, AH);
    a[i].Fill(BGRA(255, 0, 0, 255));
  end;
  for i := 0 to High(a) do a[i].Free;
end;

procedure TAskLog.Add(const ARect: TRect);
begin
  SetLength(Parts, Length(Parts) + 1);
  Parts[High(Parts)] := ARect;
end;

procedure TAskLog.Clear;
begin
  Whole := 0;
  Parts := nil;
end;

{ ---- TPartsCase ------------------------------------------------------------- }

procedure TPartsCase.SetUp;
begin
  FSeed := 654;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(-6000, -6000, 900, 700);
  FForm.HandleNeeded;
  FCtl := TTyStyleController.Create(FForm);
  FLog := TAskLog.Create;
end;

procedure TPartsCase.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FLog);
end;

function TPartsCase.Lot(ABelow: Integer): Integer;
begin
  { not Random: a run on another version of the run-time library draws the same }
  FSeed := LongWord((QWord(FSeed) * 1103515245 + 12345) and $7FFFFFFF);
  Result := Integer((FSeed shr 8) mod LongWord(ABelow));
end;

function TPartsCase.Picture(AControl: TWinControl; const AParts: TPaintRects;
  AScale: Integer): TBGRABitmap;
var
  bmp: TBitmap;
  y: Integer;
begin
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(AControl.Width * AScale, AControl.Height * AScale);
    { what is under the control, uneven: a transparent one shows it }
    for y := 0 to bmp.Height - 1 do
    begin
      bmp.Canvas.Brush.Color := RGBToColor(200 + (y div 16) mod 40, 220, 190);
      bmp.Canvas.FillRect(0, y, bmp.Width, y + 1);
    end;
    if AParts <> nil then
    begin
      StainTheMemory(bmp.Width, bmp.Height);
      ClipTo(bmp.Canvas, AParts, AScale);
    end;
    if FRetina then TyForceDeviceScaleForTest(2, False, False)
    else if AScale > 1 then TyForceDeviceScaleForTest(AScale, True, False);
    try
      TWinControlAccess(AControl).PaintWindow(bmp.Canvas.Handle);
    finally
      if FRetina or (AScale > 1) then TyForceDeviceScaleForTest(0, False);
    end;
    SelectClipRGN(bmp.Canvas.Handle, 0);
    Result := TBGRABitmap.Create(bmp);
  finally
    bmp.Free;
  end;
end;

function TPartsCase.Wrong(APart, AWhole: TBGRABitmap; const AParts: TPaintRects;
  AScale, ASlack: Integer): Integer;
var
  i, x, y: Integer;
  p, q: PBGRAPixel;
begin
  Result := 0;
  for i := 0 to High(AParts) do
    for y := Max(0, AParts[i].Top * AScale) to Min(AWhole.Height, AParts[i].Bottom * AScale) - 1 do
    begin
      p := APart.ScanLine[y];
      q := AWhole.ScanLine[y];
      for x := Max(0, AParts[i].Left * AScale) to Min(AWhole.Width, AParts[i].Right * AScale) - 1 do
        if (Abs(Integer(p[x].red) - q[x].red) > ASlack)
          or (Abs(Integer(p[x].green) - q[x].green) > ASlack)
          or (Abs(Integer(p[x].blue) - q[x].blue) > ASlack) then
          Inc(Result);
    end;
end;

procedure TPartsCase.CheckParts(const AName: string; AControl: TWinControl; AScale: Integer;
  AGradients: Boolean);
var
  whole, part: TBGRABitmap;
  sets: array of TPaintRects;
  i, j, k, w, h, x, y, n, colours: Integer;
  text: string;
  c, first: TBGRAPixel;

  procedure Add(const A: array of TRect);
  begin
    SetLength(sets, Length(sets) + 1);
    sets[High(sets)] := RectsOf(A);
  end;

begin
  sets := nil;
  w := AControl.Width;
  h := AControl.Height;
  { a paint may find out that a bar is needed: the second one is what stays }
  Picture(AControl, nil, AScale).Free;
  whole := Picture(AControl, nil, AScale);
  try
    first := whole.GetPixel(whole.Width div 2, whole.Height div 2);
    colours := 1;
    for y := 0 to whole.Height div 7 - 1 do
      for x := 0 to whole.Width - 1 do
      begin
        c := whole.GetPixel(x, y * 7);
        if (c.red <> first.red) or (c.green <> first.green) then Inc(colours);
      end;
    AssertTrue(AName + ': there is a picture to compare', colours > 20);

    for i := 1 to 3 do
    begin
      x := Lot(w - 12);
      y := Lot(h - 12);
      Add([Rect(x, y, x + 12, y + 12)]);
    end;
    for i := 1 to 3 do
    begin
      y := Lot(h - 22);
      Add([Rect(0, y, w, y + 22)]);
    end;
    y := Lot(h div 3);
    Add([Rect(0, y, w, y + 9), Rect(0, y + h div 2, w, y + h div 2 + 11)]);
    for i := 1 to 2 do
    begin
      x := Lot(w - 14);
      Add([Rect(x, 0, x + 14, h)]);
    end;
    for i := 1 to 4 do
    begin
      y := Lot(h);
      Add([Rect(0, y, w, y + 1)]);
      x := Lot(w);
      Add([Rect(x, 0, x + 1, h)]);
    end;
    Add([Rect(0, 0, 9, 9), Rect(w - 9, 0, w, 9), Rect(w div 2, h - 9, w div 2 + 30, h)]);
    for i := 1 to 3 do
    begin
      x := Lot(w - 20);
      y := Lot(h - 20);
      Add([Rect(x, y, x + 5 + Lot(w - x - 5), y + 5 + Lot(h - y - 5))]);
    end;

    k := High(sets);
    if FAround.Right > FAround.Left then
    begin
      Add([Rect(FAround.Left - 9, FAround.Top, FAround.Left, FAround.Bottom)]);
      Add([Rect(FAround.Right, FAround.Top, FAround.Right + 9, FAround.Bottom)]);
      Add([Rect(FAround.Left, FAround.Top - 5, FAround.Right, FAround.Top)]);
      Add([Rect(FAround.Left, FAround.Bottom, FAround.Right, FAround.Bottom + 5)]);
    end;
    for i := 0 to High(sets) do
    begin
      if FFew and (i <= k) and (i mod 5 <> 0) then Continue;
      part := Picture(AControl, sets[i], AScale);
      try
        n := Wrong(part, whole, sets[i], AScale, Ord(AGradients));
        text := '';
        for j := 0 to High(sets[i]) do
          text := text + Format(' (%d,%d %d,%d)', [sets[i][j].Left, sets[i][j].Top,
            sets[i][j].Right, sets[i][j].Bottom]);
        AssertEquals(AName + ', repainted in' + text + ': pixels unlike the whole picture', 0, n);
      finally
        part.Free;
      end;
    end;
    { and the parts left nothing behind: the whole is what it was }
    part := Picture(AControl, nil, AScale);
    try
      AssertEquals(AName + ': painted whole again', 0,
        Wrong(part, whole, RectsOf([Rect(0, 0, w, h)]), AScale));
    finally
      part.Free;
    end;
  finally
    whole.Free;
  end;
end;

procedure TPartsCase.CheckSweep(const AName: string; AControl: TWinControl);
var
  whole, part: TBGRABitmap;
  i, w, h: Integer;
  r: TRect;
begin
  w := AControl.Width;
  h := AControl.Height;
  Picture(AControl, nil, 1).Free;
  whole := Picture(AControl, nil, 1);
  try
    for i := 0 to (w + h) div 4 - 1 do
    begin
      if 4 * i < w then r := Rect(4 * i, 0, 4 * i + 2, h)
      else r := Rect(0, 4 * i - w, w, 4 * i - w + 2);
      part := Picture(AControl, RectsOf([r]), 1);
      try
        AssertEquals(Format('%s, repainted in (%d,%d %d,%d): pixels unlike the whole picture',
          [AName, r.Left, r.Top, r.Right, r.Bottom]), 0, Wrong(part, whole, RectsOf([r]), 1));
      finally
        part.Free;
      end;
    end;
  finally
    whole.Free;
  end;
end;

procedure TPartsCase.CheckPartsRetina(const AName: string; AControl: TWinControl);
begin
  FRetina := True;
  try
    CheckParts(AName + ', on a Retina screen', AControl);
  finally
    FRetina := False;
  end;
end;

procedure TPartsCase.CheckAsked(const AName: string; ABefore, AAfter: TBGRABitmap;
  AMaxArea: Integer);
var
  x, y, i, outside, differ, area: Integer;
  p, q: PBGRAPixel;
  inside: Boolean;
begin
  AssertEquals(AName + ': repaints of the whole control', 0, FLog.Whole);
  outside := 0;
  differ := 0;
  area := 0;
  for i := 0 to High(FLog.Parts) do
    Inc(area, (FLog.Parts[i].Right - FLog.Parts[i].Left) * (FLog.Parts[i].Bottom - FLog.Parts[i].Top));
  for y := 0 to ABefore.Height - 1 do
  begin
    p := ABefore.ScanLine[y];
    q := AAfter.ScanLine[y];
    for x := 0 to ABefore.Width - 1 do
      if (p[x].red <> q[x].red) or (p[x].green <> q[x].green) or (p[x].blue <> q[x].blue) then
      begin
        Inc(differ);
        inside := False;
        for i := 0 to High(FLog.Parts) do
          if PtInRect(FLog.Parts[i], Point(x, y)) then inside := True;
        if not inside then Inc(outside);
      end;
  end;
  AssertTrue(AName + ': the pointer changes something', differ > 0);
  AssertEquals(AName + ': pixels that changed and were not asked for', 0, outside);
  AssertTrue(Format('%s: %d pixels asked for, at most %d expected', [AName, area, AMaxArea]),
    area <= AMaxArea);
end;

function TPartsCase.CountedIcons: TTyVirtualImageList;
var
  i: Integer;
  b: TBGRABitmap;
begin
  FIcons := TTyImageCollection.Create(FForm);
  Result := TTyVirtualImageList.Create(FForm);
  Result.Collection := FIcons;
  for i := 0 to 5 do
  begin
    b := TBGRABitmap.Create(16, 16, BGRA(40 * i, 90, 200, 255));
    try
      FIcons.AddMasterBitmap('i' + IntToStr(i), b);
    finally
      b.Free;
    end;
    Result.Names.Add('i' + IntToStr(i));
  end;
end;

function TPartsCase.IconsDrawn: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to 5 do
    if FIcons.IsCached('i' + IntToStr(i), cCountedEdge) then Inc(Result);
end;

function TPartsCase.BakedIcons(AWidth, AHeight: Integer): TImageList;
const
  cInk: array[0..2] of TColor = ($002020D0, $0020A020, $00C04010);
var
  bmp: TBitmap;
  i: Integer;
begin
  if AHeight <= 0 then AHeight := AWidth;
  Result := TImageList.Create(FForm);
  Result.Width := AWidth;
  Result.Height := AHeight;
  for i := 0 to High(cInk) do
  begin
    bmp := TBitmap.Create;
    try
      bmp.PixelFormat := pf24bit;
      bmp.SetSize(AWidth, AHeight);
      bmp.Canvas.Brush.Color := cInk[i];
      bmp.Canvas.FillRect(0, 0, AWidth, AHeight);
      bmp.Canvas.Brush.Color := clWhite;
      bmp.Canvas.FillRect(2, 2, AWidth div 2, AHeight div 3);
      Result.Add(bmp, nil);
    finally
      bmp.Free;
    end;
  end;
end;

function TPartsCase.TextsDrawn(AControl: TWinControl; const AParts: TPaintRects): Integer;
var
  l: TStringList;
begin
  l := TStringList.Create;
  try
    TyPainterTextLogForTest(l);
    try
      Picture(AControl, AParts, 1).Free;
    finally
      TyPainterTextLogForTest(nil);
    end;
    Result := l.Count;
  finally
    l.Free;
  end;
end;

procedure TPartsCase.SetScroll(AControl: TWinControl; AHorizontal: Boolean; APosition: Integer);
var
  i: Integer;
begin
  for i := 0 to AControl.ControlCount - 1 do
    if (AControl.Controls[i] is TTyScrollBar) and AControl.Controls[i].Visible
      and ((AControl.Controls[i].Width > AControl.Controls[i].Height) = AHorizontal) then
    begin
      TTyScrollBar(AControl.Controls[i]).Position := APosition;
      Exit;
    end;
  Fail('the control has no such bar to scroll with');
end;

procedure TPartsCase.CheckPrepared(const AName: string; AControl: TWinControl; const APart: TRect);
{$IFDEF LCLWin32}
var
  before, area: Int64;
  part: TBGRABitmap;
{$ENDIF}
begin
  {$IFDEF LCLWin32}
  Picture(AControl, nil, 1).Free;
  area := (APart.Right - APart.Left) * (APart.Bottom - APart.Top);
  StainTheMemory(AControl.Width, AControl.Height);
  before := TyWin32LayerPixelsCleared;
  part := Picture(AControl, RectsOf([APart]), 1);
  try
    before := TyWin32LayerPixelsCleared - before
      - 4 * Int64(AControl.Width) * AControl.Height;   { Picture stains the memory itself }
    AssertTrue(Format('%s: %d pixels cleared to show %d', [AName, before, area]),
      (before > 0) and (before <= 2 * area));
  finally
    part.Free;
  end;
  {$ENDIF}
end;

{$IFDEF LCLWin32}
var
  GTaken: HDC;          { the DC the shared buffer is to take as a window's }
  GTimesTaken: Integer;

function TakesTheTarget(ADC: HDC): Boolean;
begin
  Result := (ADC <> 0) and (ADC = GTaken);
  if Result then Inc(GTimesTaken);
end;
{$ENDIF}

procedure TPartsCase.CheckMessages(const AName: string; AControl: TWinControl);
{$IFDEF LCLWin32}

  { the erase and the paint message, as the LCL sends them to a window it does not buffer
    (tests/test.win32.controlbuffer has why the target is not a window) }
  function Painted(const AParts: TPaintRects): TBGRABitmap;
  var
    bmp: TBitmap;
  begin
    bmp := TBitmap.Create;
    try
      bmp.PixelFormat := pf32bit;
      bmp.SetSize(AControl.Width, AControl.Height);
      bmp.Canvas.Brush.Color := clFuchsia;
      bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
      if AParts <> nil then
      begin
        StainTheMemory(bmp.Width, bmp.Height);
        ClipTo(bmp.Canvas, AParts, 1);
      end;
      GTaken := bmp.Canvas.Handle;
      Include(TWinControlAccess(AControl).FWinControlFlags, wcfEraseBackground);
      try
        AControl.Perform(LM_ERASEBKGND, WPARAM(GTaken), 0);
      finally
        Exclude(TWinControlAccess(AControl).FWinControlFlags, wcfEraseBackground);
      end;
      AControl.Perform(LM_PAINT, WPARAM(GTaken), 0);
      GTaken := 0;
      SelectClipRgn(bmp.Canvas.Handle, 0);
      Result := TBGRABitmap.Create(bmp);
    finally
      bmp.Free;
    end;
  end;

var
  was: TTyWin32TakesDCFn;
  buffered: Boolean;
  whole, part, first: TBGRABitmap;
  sets: array[0..3] of TPaintRects;
  i: Integer;
  name: string;
{$ENDIF}
begin
  {$IFDEF LCLWin32}
  sets[0] := RectsOf([Rect(100, 90, 112, 102)]);
  sets[1] := RectsOf([Rect(0, 97, cW, 121)]);
  sets[2] := RectsOf([Rect(0, 30, cW, 41), Rect(0, 160, cW, 169)]);
  sets[3] := RectsOf([Rect(0, 0, 30, 30), Rect(20, 0, 24, cH)]);
  first := nil;
  was := TyWin32SharedBufferTakes;
  TyWin32SharedBufferTakes := @TakesTheTarget;
  try
    Picture(AControl, nil, 1).Free;
    for buffered := False to True do
    begin
      AControl.DoubleBuffered := buffered;
      WriteStr(name, AName, ', DoubleBuffered = ', buffered);
      GTimesTaken := 0;
      whole := Painted(nil);
      try
        AssertEquals(name + ': painted through the buffer', buffered, GTimesTaken > 0);
        for i := 0 to High(sets) do
        begin
          part := Painted(sets[i]);
          try
            AssertEquals(Format('%s, parts %d: pixels unlike the whole picture', [name, i]), 0,
              Wrong(part, whole, sets[i], 1));
          finally
            part.Free;
          end;
        end;
        if first = nil then first := whole.Duplicate as TBGRABitmap
        else
          AssertEquals(name + ': pixels unlike the other way', 0,
            Wrong(whole, first, RectsOf([Rect(0, 0, cW, cH)]), 1));
      finally
        whole.Free;
      end;
    end;
  finally
    TyWin32SharedBufferTakes := was;
    first.Free;
  end;
  {$ELSE}
  Ignore('sends the messages the LCL sends on Win32');
  {$ENDIF}
end;

procedure TPartsCase.CheckWindowIsAsked(AControl: TWinControl);
{$IFDEF LCLWin32}
var
  i: Integer;
  upd: Windows.RECT;

  procedure Settle;
  var
    k: Integer;
  begin
    Windows.ValidateRect(AControl.Handle, nil);
    for k := 0 to AControl.ControlCount - 1 do
      if (AControl.Controls[k] is TWinControl) and TWinControl(AControl.Controls[k]).HandleAllocated then
        Windows.ValidateRect(TWinControl(AControl.Controls[k]).Handle, nil);
  end;

{$ENDIF}
begin
  {$IFDEF LCLWin32}
  { a window that is not shown takes no update region: shown, far off the screen }
  Windows.ShowWindow(FForm.Handle, SW_SHOWNA);
  Windows.ShowWindow(AControl.Handle, SW_SHOWNA);
  for i := 0 to AControl.ControlCount - 1 do
    if (AControl.Controls[i] is TWinControl) and AControl.Controls[i].Visible then
      Windows.ShowWindow(TWinControl(AControl.Controls[i]).Handle, SW_SHOWNA);
  { the LCL gives a window its size when its form is shown the LCL's way }
  Windows.MoveWindow(AControl.Handle, 0, 0, cW, cH, False);
  Settle;
  AssertFalse('nothing to paint', Windows.GetUpdateRect(AControl.Handle, @upd, False));
  { over the bar at the right as well }
  TyInvalidateOwnPart(AControl, Rect(7, 40, AControl.Width, 62));
  AssertTrue('something to paint', Windows.GetUpdateRect(AControl.Handle, @upd, False));
  AssertEquals('left', 7, upd.Left);
  AssertEquals('top', 40, upd.Top);
  AssertEquals('bottom', 62, upd.Bottom);
  for i := 0 to AControl.ControlCount - 1 do
    if (AControl.Controls[i] is TWinControl) and AControl.Controls[i].Visible then
      AssertFalse('a window inside it is left alone',
        Windows.GetUpdateRect(TWinControl(AControl.Controls[i]).Handle, @upd, False));
  Settle;
  TyInvalidateOwnPart(AControl, Rect(50, 40, 50, 62));
  AssertFalse('an empty part asks for nothing', Windows.GetUpdateRect(AControl.Handle, @upd, False));
  Windows.ShowWindow(FForm.Handle, SW_HIDE);
  {$ELSE}
  Ignore('asks the Win32 window system for the update region');
  {$ENDIF}
end;

procedure TPartsCase.HOnPaint(Sender: TObject);
begin
  { what it draws, nobody knows }
end;

procedure TPartsCase.CheckAskedWhole(const AName: string; AWhole: Boolean);
begin
  AssertEquals(AName + ': repaints of the whole control', Ord(AWhole), FLog.Whole);
  AssertEquals(AName + ': parts asked for', not AWhole, Length(FLog.Parts) > 0);
  FLog.Clear;
end;

{ ---- TTyPainterShowsTest ---------------------------------------------------- }

function NewCanvasBitmap(AW, AH: Integer): TBitmap;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf32bit;
  Result.SetSize(AW, AH);
  Result.Canvas.Brush.Color := clWhite;
  Result.Canvas.FillRect(0, 0, AW, AH);
end;

procedure TTyPainterShowsTest.TestACanvasWithoutAClipShowsAllItHasRoomFor;
var
  b: TBitmap;
  p: TTyPainter;
begin
  b := NewCanvasBitmap(200, 100);
  p := TTyPainter.Create;
  try
    p.BeginPaint(b.Canvas, Rect(0, 0, 200, 100), 96);
    AssertTrue('the first pixel', p.Shows(Rect(0, 0, 1, 1)));
    AssertTrue('the last pixel', p.Shows(Rect(199, 99, 200, 100)));
    p.EndPaint;
    { a control larger than the bitmap it is painted into }
    p.BeginPaint(b.Canvas, Rect(0, 0, 200, 300), 96);
    AssertTrue('on the bitmap', p.Shows(Rect(0, 90, 200, 110)));
    AssertFalse('past its last line', p.Shows(Rect(0, 110, 200, 130)));
    p.EndPaint;
  finally
    p.Free;
    b.Free;
  end;
end;

procedure TTyPainterShowsTest.TestOnlyWhatTheClipLeavesShows;
var
  b: TBitmap;
  p: TTyPainter;
  way: Integer;
begin
  for way := 0 to 1 do
  begin
    b := NewCanvasBitmap(200, 100);
    p := TTyPainter.Create;
    try
      ClipTo(b.Canvas, RectsOf([Rect(50, 40, 90, 60)]), 1);
      if way = 0 then p.BeginPaint(b.Canvas, Rect(0, 0, 200, 100), 96)
      else p.BeginPaintShown(b.Canvas, Rect(0, 0, 200, 100), 96);
      AssertTrue('inside', p.Shows(Rect(60, 45, 61, 46)));
      AssertTrue('all of it and more', p.Shows(Rect(0, 0, 200, 100)));
      AssertTrue('touching its last row and column', p.Shows(Rect(89, 59, 120, 80)));
      AssertFalse('beside it', p.Shows(Rect(100, 40, 120, 60)));
      AssertFalse('above it', p.Shows(Rect(50, 0, 90, 30)));
      AssertFalse('below it', p.Shows(Rect(50, 70, 90, 100)));
      {$IFDEF LCLWin32}   { elsewhere the box is a pixel larger }
      AssertFalse('touching its right side', p.Shows(Rect(90, 40, 100, 60)));
      AssertFalse('touching its left side', p.Shows(Rect(30, 40, 50, 60)));
      AssertFalse('touching its top', p.Shows(Rect(50, 30, 90, 40)));
      AssertFalse('touching its bottom', p.Shows(Rect(50, 60, 90, 70)));
      {$ENDIF}
      AssertFalse('left of it', p.Shows(Rect(0, 40, 40, 60)));
      p.EndPaint;
      { the painter's (0,0) is the rectangle's corner, not the canvas's }
      if way = 0 then p.BeginPaint(b.Canvas, Rect(45, 35, 145, 95), 96)
      else p.BeginPaintShown(b.Canvas, Rect(45, 35, 145, 95), 96);
      AssertTrue('moved: inside', p.Shows(Rect(5, 5, 6, 6)));
      AssertFalse('moved: outside', p.Shows(Rect(50, 5, 60, 25)));
      p.EndPaint;
    finally
      p.Free;
      b.Free;
    end;
  end;
end;

procedure TTyPainterShowsTest.TestBetweenTwoRectanglesNothingShows;
{$IFDEF LCLWin32}
var
  b: TBitmap;
  p: TTyPainter;
{$ENDIF}
begin
  {$IFDEF LCLWin32}   { elsewhere only the box round them is known }
  b := NewCanvasBitmap(200, 100);
  p := TTyPainter.Create;
  try
    ClipTo(b.Canvas, RectsOf([Rect(0, 10, 200, 20), Rect(0, 70, 200, 80)]), 1);
    p.BeginPaint(b.Canvas, Rect(0, 0, 200, 100), 96);
    AssertTrue('the first', p.Shows(Rect(0, 5, 200, 15)));
    AssertFalse('between them', p.Shows(Rect(0, 25, 200, 65)));
    AssertTrue('the second', p.Shows(Rect(0, 65, 200, 75)));
    p.EndPaint;
  finally
    p.Free;
    b.Free;
  end;
  {$ENDIF}
end;

procedure TTyPainterShowsTest.TestTheAnswerFollowsAMovedOrigin;
var
  b: TBitmap;
  p: TTyPainter;
begin
  { a graphic control on its parent's canvas: LCL moves the window's origin }
  b := NewCanvasBitmap(200, 100);
  p := TTyPainter.Create;
  try
    ClipTo(b.Canvas, RectsOf([Rect(50, 40, 90, 60)]), 1);
    SetWindowOrgEx(b.Canvas.Handle, -30, -20, nil);
    p.BeginPaint(b.Canvas, Rect(0, 0, 100, 60), 96);
    AssertTrue('the clip''s corner is at 20, 20 now', p.Shows(Rect(20, 20, 21, 21)));
    AssertFalse('where it was', p.Shows(Rect(70, 45, 90, 60)));
    p.EndPaint;
    SetWindowOrgEx(b.Canvas.Handle, 0, 0, nil);
  finally
    p.Free;
    b.Free;
  end;
end;

procedure TTyPainterShowsTest.TestTheAnswerIsInLayoutPixelsAtADeviceScale;
var
  b: TBitmap;
  p: TTyPainter;
begin
  b := NewCanvasBitmap(400, 200);
  p := TTyPainter.Create;
  try
    ClipTo(b.Canvas, RectsOf([Rect(101, 81, 179, 119)]), 1);
    { a raster canvas: two of its pixels to a layout pixel }
    TyForceDeviceScaleForTest(2, True);
    try
      p.BeginPaint(b.Canvas, Rect(0, 0, 200, 100), 96);
      AssertTrue('the layout pixel half of which shows', p.Shows(Rect(50, 40, 51, 41)));
      AssertTrue('and the last one', p.Shows(Rect(89, 59, 90, 60)));
      AssertFalse('left of it', p.Shows(Rect(0, 40, 49, 60)));
      AssertFalse('below it', p.Shows(Rect(50, 62, 90, 100)));
      p.EndPaint;
      { a window on a Retina screen: the canvas counts layout pixels itself }
      TyForceDeviceScaleForTest(2, False);
      p.BeginPaint(b.Canvas, Rect(0, 0, 400, 200), 96);
      AssertTrue('inside', p.Shows(Rect(101, 81, 102, 82)));
      AssertFalse('outside', p.Shows(Rect(50, 40, 60, 50)));
      p.EndPaint;
    finally
      TyForceDeviceScaleForTest(0, False);
    end;
  finally
    p.Free;
    b.Free;
  end;
end;

procedure TTyPainterShowsTest.TestTheNextFrameAsksAgain;
var
  b: TBitmap;
  p: TTyPainter;
  layer: TBGRABitmap;
begin
  b := NewCanvasBitmap(200, 100);
  p := TTyPainter.Create;
  layer := TBGRABitmap.Create(200, 100);
  try
    ClipTo(b.Canvas, RectsOf([Rect(0, 0, 200, 20)]), 1);
    p.BeginPaintShown(b.Canvas, Rect(0, 0, 200, 100), 96);
    AssertFalse('the first frame', p.Shows(Rect(0, 50, 200, 60)));
    p.EndPaint;
    SelectClipRGN(b.Canvas.Handle, 0);
    p.BeginPaint(b.Canvas, Rect(0, 0, 200, 100), 96);
    AssertTrue('the second, nothing clipped', p.Shows(Rect(0, 50, 200, 60)));
    p.EndPaint;
    ClipTo(b.Canvas, RectsOf([Rect(0, 0, 200, 20)]), 1);
    p.BeginPaintOn(b.Canvas, Rect(0, 0, 200, 100), 96, layer);
    AssertFalse('the third, on a surface of the caller''s', p.Shows(Rect(0, 50, 200, 60)));
    p.EndPaint;
  finally
    layer.Free;
    p.Free;
    b.Free;
  end;
end;

procedure TTyPainterShowsTest.TestWithoutACanvasEverythingShows;
var
  p: TTyPainter;
begin
  p := TTyPainter.Create;
  try
    p.BeginPaint(nil, Rect(0, 0, 40, 40), 96);
    AssertTrue('nobody says otherwise', p.Shows(Rect(5, 5, 6, 6)));
    p.EndPaint;
  finally
    p.Free;
  end;
end;

procedure TTyPainterShowsTest.TestTheClipBoxAloneWhereNothingElseIsTold;
var
  b: TBitmap;
  parts: TTyRectArray;
begin
  { what every widgetset but Win32 is asked: the box, a pixel larger each way }
  b := NewCanvasBitmap(200, 100);
  try
    AssertFalse('all of it: nothing to leave out',
      TyClipBoxPart(b.Canvas, Rect(0, 0, 200, 100), parts));
    AssertFalse('no canvas, no telling', TyClipBoxPart(nil, Rect(0, 0, 200, 100), parts));
    ClipTo(b.Canvas, RectsOf([Rect(50, 40, 90, 60)]), 1);
    AssertTrue('a clip', TyClipBoxPart(b.Canvas, Rect(10, 10, 200, 100), parts));
    AssertEquals('one box', 1, Length(parts));
    AssertEquals('left, from the rectangle''s corner', 39, parts[0].Left);
    AssertEquals('top', 29, parts[0].Top);
    AssertEquals('right', 81, parts[0].Right);
    AssertEquals('bottom', 51, parts[0].Bottom);
    AssertTrue('a rectangle beside the clip', TyClipBoxPart(b.Canvas, Rect(120, 0, 200, 30), parts));
    AssertEquals('has nothing to show', 0, Length(parts));
    { an empty clip: several widgetsets answer it when they do not know }
    ClipTo(b.Canvas, nil, 1);
    AssertFalse('an empty box says nothing', TyClipBoxPart(b.Canvas, Rect(0, 0, 200, 100), parts));
  finally
    b.Free;
  end;
end;

procedure TTyPainterShowsTest.TestASlantedLineIsTheSameInANarrowClip;
var
  whole, part: TBitmap;
  a, b: TBGRABitmap;
  x: Integer;

  procedure Draw(ACanvas: TCanvas);
  var
    p: TTyPainter;
  begin
    p := TTyPainter.Create;
    try
      p.BeginPaintShown(ACanvas, Rect(0, 0, 100, 60), 96);
      p.FillBackground(Rect(0, 0, 100, 60), Default(TTyFill), 0);
      p.DrawChevron(Rect(10, 5, 90, 55), tgChevronDown, TyRGBA(20, 30, 40, 255), 61);
      p.EndPaint;
    finally
      p.Free;
    end;
  end;

begin
  { BGRA rounds the coverage of a slanted edge differently in the first and the last column of
    its clip: those must not be columns that show }
  whole := NewCanvasBitmap(100, 60);
  Draw(whole.Canvas);
  a := TBGRABitmap.Create(whole);
  try
    for x := 0 to 97 do
    begin
      part := NewCanvasBitmap(100, 60);
      b := nil;
      try
        ClipTo(part.Canvas, RectsOf([Rect(x, 0, x + 3, 60)]), 1);
        Draw(part.Canvas);
        SelectClipRGN(part.Canvas.Handle, 0);
        b := TBGRABitmap.Create(part);
        AssertEquals(Format('columns %d to %d', [x, x + 2]), 0,
          Wrong(b, a, RectsOf([Rect(x, 0, x + 3, 60)]), 1));
      finally
        b.Free;
        part.Free;
      end;
    end;
  finally
    a.Free;
    whole.Free;
  end;
end;

initialization
  RegisterTest(TTyPainterShowsTest);
end.
