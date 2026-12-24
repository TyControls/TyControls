unit tyControls.Win32Layer;
{$mode objfpc}{$H+}

{ Win32 only (#626): the bitmap a TTyPainter draws on, its layer, and the way between a layer
  and a canvas.

  A TBGRABitmap on Windows is a DIB section. Used as the layer of one paint it cost, for every
  paint of every control: a screen DC fetched, a section made, its pages handed out by the system
  one fault at a time, a memory DC made to read it from, and all of it given back. None of that
  draws anything.

  THE LAYER (TTyWin32Layer). A TBGRABitmap whose pixels are a block of memory from a small stock
  kept between paints. The block is a section of the page file, not plain memory, for the one
  case that needs GDI on the layer: code that draws on Painter.Bitmap.Canvas. A DIB section is
  then made OVER the block, so GDI and BGRA see the same pixels and the pixels stay where they
  are; until somebody asks, there is no GDI object.
    - The stock keeps cKeptBlocks blocks, the largest ones: any smaller layer fits in them. A
      block over cKeptBytesMax is never kept.
    - It is the main thread's. A layer made on another thread is BGRA's own bitmap.
    - What is copied from a layer (Duplicate, GetPart, Resample) is an ordinary TBGRABitmap: it
      may live as long as its owner likes.

  THE WAY OUT (TyWin32DrawLayer). The rows of the layer are clear, solid or mixed. Clear rows are
  skipped, solid ones copied from the memory they are in (SetDIBitsToDevice needs no bitmap), and
  mixed ones multiplied by their alpha into the SURFACE -- one DIB section with a DC, kept for
  the life of the program -- and blended from there. The surface holds a megabyte whatever the
  layer's size: a large layer goes through it in strips. The layer itself is not changed.

  WHAT SHOWS (TyWin32ShownParts, #645). The canvas's clip region says which rectangles of a layer
  can be seen at all: what an update asks for, less the windows on top of it. A layer goes out to
  those only -- its other rows are not even looked at -- and a painter that says it can do with it
  (TTyPainter.BeginPaintShown) clears and fills only those. The rest of such a layer holds whatever
  was in its memory.

  THE WAY IN (TyWin32ReadUnderLayer). What a canvas holds, for text that is to be laid on it in
  ClearType, comes in through the same surface.

  A PICTURE THAT IS KEPT (TTyWin32Picture, #681). A section for each picture in a cache is a GDI
  object and a page of memory each, however small the picture, and a process gets ten thousand
  objects in all. One made to be kept has its pixels in ordinary memory: BGRA reads it as any
  bitmap, and TyWin32DrawLayer puts it on a canvas from there. Only for its Bitmap or Canvas --
  a canvas TyWin32DrawLayer does not take, a printer's -- does it turn into a section.

  The whole unit is under LCLWin32: on every other widgetset it is empty. }

interface

{$IFDEF LCLWin32}
uses
  Windows, Types, Graphics, BGRABitmap, BGRABitmapTypes, tyControls.Types;

type
  TTyWin32Layer = class(TBGRABitmap)
  private
    FBlock: Pointer;      { PLayerBlock; nil: BGRA's own DIB section }
    FFromStock: Boolean;
    FHoldBits: Boolean;   { CreateLayerFor: the constructor finds no pixels to clear }
  protected
    procedure ReallocData; override;
    procedure FreeData; override;
    procedure RebuildBitmap; override;
  public
    { A clear layer. The other constructors, which BGRA uses for copies, make an ordinary
      bitmap of the instance. }
    constructor CreateLayer(AWidth, AHeight: Integer);
    { A layer that is clear in AParts, its own rectangles, and holds anything elsewhere. }
    constructor CreateLayerFor(AWidth, AHeight: Integer; const AParts: TTyRectArray);
  end;

  TTyWin32Picture = class(TBGRABitmap)
  private
    FPlain: Boolean;      { the pixels are in ordinary memory, not in a section }
  protected
    procedure ReallocData; override;
    procedure FreeData; override;
    procedure RebuildBitmap; override;
  public
    { A clear one, and a copy of ASource's pixels. The other constructors make an ordinary
      bitmap. }
    constructor CreatePicture(AWidth, AHeight: Integer);
    constructor CreateCopy(ASource: TBGRABitmap);
    { False once it had to turn into a section. }
    property Plain: Boolean read FPlain;
  end;

{ See the unit comment. The rectangles of ARect that show on ACanvas, from ARect's corner. False
  when that is all of ARect, or the canvas is one TyWin32DrawLayer does not take: the layer is
  then prepared, and drawn, whole. True with no rectangle: nothing of it shows. }
function TyWin32ShownParts(ACanvas: TCanvas; const ARect: TRect; out AParts: TTyRectArray): Boolean;

{ See the unit comment. The part APart of the layer, whose corner is at AX, AY of the canvas, is
  put over what the canvas holds: the pixels BGRA's Draw(..., False) puts there. False when this
  is not the way for the canvas or the bitmap, and nothing was drawn. }
function TyWin32DrawLayer(ACanvas: TCanvas; ALayer: TBGRACustomBitmap; const APart: TRect;
  AX, AY: Integer): Boolean;

{ Fills ALayer with what ACanvas holds under it, its corner at AX, AY, opaque. False when the
  canvas has no pixels to give (a printer, a metafile); the layer is then undefined. }
function TyWin32ReadUnderLayer(ACanvas: TCanvas; AX, AY: Integer; ALayer: TBGRABitmap): Boolean;

{ FOR THE TESTS }
const
  TyWin32LayerBlocksKeptMax = 4;
var
  TyWin32LayerBlocksMade: Integer = 0;        { sections made for layers }
  TyWin32LayerGdiObjectsMade: Integer = 0;    { surfaces, and DIB sections over a layer }
  TyWin32LayerDraws: Integer = 0;        { layers that went out this way }
  TyWin32LayerPixelsCleared: Int64 = 0;  { of layers, as they were made }
  TyWin32LayerPixelsOut: Int64 = 0;      { looked at on the way out }
function TyWin32LayerBlocksKept: Integer;
function TyWin32LayerBytesKept: PtrUInt;
{$ENDIF}

implementation

{$IFDEF LCLWin32}
uses
  Classes, SysUtils;

{ ---- the stock ---------------------------------------------------------------------------- }

type
  PLayerBlock = ^TLayerBlock;
  TLayerBlock = record
    Section: THandle;
    Bits: PByte;
    Size: PtrUInt;
  end;

const
  cKeptBlocks = TyWin32LayerBlocksKeptMax;
  cKeptBytesMax = 64 * 1024 * 1024;     { 16 megapixels: a 4K window twice over }
  cSmallestBlock = 256 * 1024;

var
  GKept: array[0..cKeptBlocks - 1] of PLayerBlock;
  GKeptCount: Integer = 0;
  GClosed: Boolean = False;             { the unit is finalized: nothing is kept any more }

function TyWin32LayerBlocksKept: Integer;
begin
  Result := GKeptCount;
end;

function TyWin32LayerBytesKept: PtrUInt;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to GKeptCount - 1 do Inc(Result, GKept[i]^.Size);
end;

procedure DisposeBlock(ABlock: PLayerBlock);
begin
  if ABlock^.Bits <> nil then UnmapViewOfFile(ABlock^.Bits);
  if ABlock^.Section <> 0 then CloseHandle(ABlock^.Section);
  Dispose(ABlock);
end;

{ A block's size: a power of two, or one and a half of one. Layers of a page are of all sizes,
  and a block that is a little large serves most of them. }
function BlockSizeFor(ABytes: PtrUInt): PtrUInt;
begin
  Result := cSmallestBlock;
  while Result < ABytes do
  begin
    if Result + Result div 2 >= ABytes then Exit(Result + Result div 2);
    Result := Result * 2;
  end;
end;

function TakeBlock(ABytes: PtrUInt): PLayerBlock;
var
  i, best: Integer;
  size: PtrUInt;
begin
  best := -1;
  for i := 0 to GKeptCount - 1 do
    if (GKept[i]^.Size >= ABytes) and ((best < 0) or (GKept[i]^.Size < GKept[best]^.Size)) then
      best := i;
  if best >= 0 then
  begin
    Result := GKept[best];
    Dec(GKeptCount);
    GKept[best] := GKept[GKeptCount];
    Exit;
  end;
  size := BlockSizeFor(ABytes);
  New(Result);
  Result^.Size := size;
  Result^.Bits := nil;
  Result^.Section := CreateFileMapping(INVALID_HANDLE_VALUE, nil, PAGE_READWRITE,
    DWORD(QWord(size) shr 32), DWORD(size and $FFFFFFFF), nil);
  if Result^.Section <> 0 then
    Result^.Bits := MapViewOfFile(Result^.Section, FILE_MAP_WRITE, 0, 0, size);
  if Result^.Bits = nil then
  begin
    DisposeBlock(Result);
    Exit(nil);
  end;
  Inc(TyWin32LayerBlocksMade);
end;

procedure GiveBlock(ABlock: PLayerBlock);
var
  i, least: Integer;
begin
  if GClosed or (Windows.GetCurrentThreadId <> MainThreadID) or (ABlock^.Size > cKeptBytesMax) then
  begin
    DisposeBlock(ABlock);
    Exit;
  end;
  if GKeptCount < cKeptBlocks then
  begin
    GKept[GKeptCount] := ABlock;
    Inc(GKeptCount);
    Exit;
  end;
  least := 0;
  for i := 1 to cKeptBlocks - 1 do
    if GKept[i]^.Size < GKept[least]^.Size then least := i;
  if GKept[least]^.Size >= ABlock^.Size then
    DisposeBlock(ABlock)
  else
  begin
    DisposeBlock(GKept[least]);
    GKept[least] := ABlock;
  end;
end;

{ ---- the layer ---------------------------------------------------------------------------- }

constructor TTyWin32Layer.CreateLayer(AWidth, AHeight: Integer);
begin
  FFromStock := Windows.GetCurrentThreadId = MainThreadID;
  inherited Create(AWidth, AHeight);   { clears it }
  Inc(TyWin32LayerPixelsCleared, NbPixels);
end;

constructor TTyWin32Layer.CreateLayerFor(AWidth, AHeight: Integer; const AParts: TTyRectArray);
var
  i, y: Integer;
  r: TRect;
begin
  FFromStock := Windows.GetCurrentThreadId = MainThreadID;
  FHoldBits := True;
  inherited Create(AWidth, AHeight);
  FHoldBits := False;
  if FBlock = nil then Exit;   { BGRA's own bitmap: it is clear }
  FDataByte := PLayerBlock(FBlock)^.Bits;
  for i := 0 to High(AParts) do
  begin
    r := TRect.Intersect(AParts[i], Rect(0, 0, Width, Height));
    if r.IsEmpty then Continue;
    for y := r.Top to r.Bottom - 1 do
      FillChar((ScanLine[y] + r.Left)^, (r.Right - r.Left) * SizeOf(TBGRAPixel), 0);
    Inc(TyWin32LayerPixelsCleared, Int64(r.Right - r.Left) * (r.Bottom - r.Top));
  end;
end;

procedure TTyWin32Layer.ReallocData;
begin
  FreeData;
  if FFromStock and (Width > 0) and (Height > 0) then
  begin
    FBlock := TakeBlock(PtrUInt(Width) * PtrUInt(Height) * SizeOf(TBGRAPixel));
    if FBlock <> nil then
    begin
      if FHoldBits then FDataByte := nil else FDataByte := PLayerBlock(FBlock)^.Bits;
      InvalidateBitmap;
      Exit;
    end;
  end;
  inherited ReallocData;
end;

procedure TTyWin32Layer.FreeData;
begin
  if FBlock = nil then
  begin
    inherited FreeData;
    Exit;
  end;
  FreeBitmap;
  if DIB_SectionHandle <> 0 then
  begin
    { GDI may hold back a drawing on it, and the next layer has these pixels }
    Windows.GdiFlush;
    Windows.DeleteObject(DIB_SectionHandle);
    DIB_SectionHandle := 0;
  end;
  FDataByte := nil;
  GiveBlock(FBlock);
  FBlock := nil;
end;

procedure TTyWin32Layer.RebuildBitmap;
var
  info: TBitmapInfo;
  bits: Pointer;
begin
  if (FBlock <> nil) and (DIB_SectionHandle = 0) then
  begin
    { over the same section: another view of the same pixels }
    info := DIBitmapInfo(Width, Height);
    bits := nil;
    DIB_SectionHandle := Windows.CreateDIBSection(0, info, DIB_RGB_COLORS, bits,
      PLayerBlock(FBlock)^.Section, 0);
    if DIB_SectionHandle = 0 then OutOfMemoryError;
    Inc(TyWin32LayerGdiObjectsMade);
  end;
  inherited RebuildBitmap;
end;

{ ---- a picture that is kept --------------------------------------------------------------- }

constructor TTyWin32Picture.CreatePicture(AWidth, AHeight: Integer);
begin
  FPlain := True;
  inherited Create(AWidth, AHeight);   { clears it }
end;

constructor TTyWin32Picture.CreateCopy(ASource: TBGRABitmap);
var
  y: Integer;
begin
  CreatePicture(ASource.Width, ASource.Height);
  for y := 0 to Height - 1 do
    Move(ASource.ScanLine[y]^, ScanLine[y]^, Width * SizeOf(TBGRAPixel));
  InvalidateBitmap;
end;

procedure TTyWin32Picture.ReallocData;
begin
  if not FPlain then
  begin
    inherited ReallocData;
    Exit;
  end;
  FreeData;
  if (Width > 0) and (Height > 0) then
    FDataByte := GetMem(PtrUInt(Width) * PtrUInt(Height) * SizeOf(TBGRAPixel));
  InvalidateBitmap;
end;

procedure TTyWin32Picture.FreeData;
begin
  if not FPlain then
  begin
    inherited FreeData;
    Exit;
  end;
  FreeBitmap;
  if FDataByte <> nil then FreeMem(FDataByte);
  FDataByte := nil;
end;

procedure TTyWin32Picture.RebuildBitmap;
var
  bits: PByte;
begin
  if FPlain and (FDataByte <> nil) then
  begin
    { GDI is to see the pixels: they move into a section, and it is an ordinary bitmap from here }
    bits := FDataByte;
    FDataByte := nil;
    FPlain := False;
    try
      inherited ReallocData;
      Move(bits^, FDataByte^, PtrUInt(Width) * PtrUInt(Height) * SizeOf(TBGRAPixel));
    finally
      FreeMem(bits);
    end;
  end;
  inherited RebuildBitmap;
end;

{ ---- the surface -------------------------------------------------------------------------- }

const
  cSurfacePixels = 256 * 1024;   { a megabyte }

var
  GSurfaceDC: HDC = 0;
  GSurfaceBitmap: HBITMAP = 0;
  GSurfaceOld: HGDIOBJ = 0;
  GSurfaceBits: PLongWord = nil; { the top row first }
  GSurfaceWidth: Integer = 0;
  GSurfaceHeight: Integer = 0;

procedure DropSurface;
begin
  if GSurfaceDC <> 0 then
  begin
    if GSurfaceBitmap <> 0 then SelectObject(GSurfaceDC, GSurfaceOld);
    DeleteDC(GSurfaceDC);
  end;
  if GSurfaceBitmap <> 0 then DeleteObject(GSurfaceBitmap);
  GSurfaceDC := 0;
  GSurfaceBitmap := 0;
  GSurfaceBits := nil;
  GSurfaceWidth := 0;
  GSurfaceHeight := 0;
end;

{ The surface at least AWidth wide. Its rows are as many as the megabyte gives. }
function EnsureSurface(AWidth: Integer): Boolean;
var
  info: TBitmapInfo;
  w, h: Integer;
  bits: Pointer;
begin
  if (GSurfaceBitmap <> 0) and (GSurfaceWidth >= AWidth) then Exit(True);
  DropSurface;
  w := 1024;
  while w < AWidth do w := w * 2;
  h := cSurfacePixels div w;
  if h < 1 then h := 1;
  { not a power of two: rows that far apart fall on the same few lines of the processor's cache }
  Inc(w, 16);
  GSurfaceDC := CreateCompatibleDC(0);
  if GSurfaceDC = 0 then Exit(False);
  FillChar(info, SizeOf(info), 0);
  info.bmiHeader.biSize := SizeOf(info.bmiHeader);
  info.bmiHeader.biWidth := w;
  info.bmiHeader.biHeight := -h;
  info.bmiHeader.biPlanes := 1;
  info.bmiHeader.biBitCount := 32;
  info.bmiHeader.biCompression := BI_RGB;
  bits := nil;
  GSurfaceBitmap := Windows.CreateDIBSection(0, info, DIB_RGB_COLORS, bits, 0, 0);
  GSurfaceBits := bits;
  if (GSurfaceBitmap = 0) or (GSurfaceBits = nil) then
  begin
    DropSurface;
    Exit(False);
  end;
  GSurfaceOld := SelectObject(GSurfaceDC, GSurfaceBitmap);
  GSurfaceWidth := w;
  GSurfaceHeight := h;
  Inc(TyWin32LayerGdiObjectsMade);
  Result := True;
end;

{ ---- out ---------------------------------------------------------------------------------- }

function GdiAlphaBlend(ADest: HDC; AX, AY, AW, AH: Integer; ASrc: HDC; ASrcX, ASrcY, ASrcW,
  ASrcH: Integer; ABlend: LongWord): LongBool; stdcall; external 'msimg32.dll' name 'AlphaBlend';
function GdiGetLayout(ADC: HDC): DWORD; stdcall; external 'gdi32.dll' name 'GetLayout';

type
  TRowKind = (rkClear, rkSolid, rkMixed);
  TRowRun = record
    Kind: TRowKind;
    Top, Bottom: Integer;
  end;

{ These two go over every pixel of every layer. The package is built with -O1, which keeps no
  variable in a register: that alone makes them three times as slow. }
{$push}{$optimization level2}

{ What a row of AWidth pixels is made of. The first pixel says what is still possible, and eight
  pixels at a time are asked for it. }
function KindOfRow(P: PLongWord; AWidth: Integer): TRowKind;
const
  cAlpha = LongWord($FF000000);
  cAlpha2 = QWord($FF000000FF000000);
var
  q: PQWord;
  n: Integer;
begin
  q := PQWord(P);
  n := AWidth div 8;
  Result := rkMixed;
  if (P^ and cAlpha) = cAlpha then
  begin
    while n > 0 do
    begin
      if (q[0] and q[1] and q[2] and q[3] and cAlpha2) <> cAlpha2 then Exit;
      Inc(q, 4);
      Dec(n);
    end;
    P := PLongWord(q);
    for n := 1 to AWidth and 7 do
    begin
      if (P^ and cAlpha) <> cAlpha then Exit;
      Inc(P);
    end;
    Result := rkSolid;
  end
  else if (P^ and cAlpha) = 0 then
  begin
    while n > 0 do
    begin
      if ((q[0] or q[1] or q[2] or q[3]) and cAlpha2) <> 0 then Exit;
      Inc(q, 4);
      Dec(n);
    end;
    P := PLongWord(q);
    for n := 1 to AWidth and 7 do
    begin
      if (P^ and cAlpha) <> 0 then Exit;
      Inc(P);
    end;
    Result := rkClear;
  end;
end;

{ AWidth pixels, their colours multiplied by their alpha as LCL's StretchMaskBlt does it:
  x * a div 255, a clear pixel to nothing. }
procedure Premultiply(ASrc, ADest: PLongWord; AWidth: Integer);
var
  s, a: LongWord;
begin
  while AWidth > 0 do
  begin
    s := ASrc^;
    a := s shr 24;
    if a = 255 then
      ADest^ := s
    else if a = 0 then
      ADest^ := 0
    else
      ADest^ := (a shl 24)
        or ((((s shr 16) and $FF) * a div 255) shl 16)
        or ((((s shr 8) and $FF) * a div 255) shl 8)
        or ((s and $FF) * a div 255);
    Inc(ASrc);
    Inc(ADest);
    Dec(AWidth);
  end;
end;

{$pop}

const
  { Rows of one kind are drawn by a call of their own when that spares more than the call costs. }
  cRunRowsMin = 16;
  cRunPixelsMin = 8192;
  cRunsMax = 32;

type
  TRowRuns = array[0..cRunsMax - 1] of TRowRun;

{ The rows ATop..ABottom - 1 of the layer, from ALeft on, as runs to be drawn one by one: every
  short run is mixed, which is right for any row, and neighbours of one kind are one run. }
function FindRuns(ALayer: TBGRABitmap; const APart: TRect; out ARuns: TRowRuns): Integer;
var
  y, w, n, i, rows: Integer;
  k: TRowKind;
begin
  w := APart.Right - APart.Left;
  n := 0;
  for y := APart.Top to APart.Bottom - 1 do
  begin
    k := KindOfRow(PLongWord(ALayer.ScanLine[y] + APart.Left), w);
    if (n > 0) and (ARuns[n - 1].Kind = k) then
      ARuns[n - 1].Bottom := y + 1
    else if n = cRunsMax then
    begin
      { stripes: the rest goes as it comes }
      ARuns[n - 1].Kind := rkMixed;
      ARuns[n - 1].Bottom := APart.Bottom;
      Break;
    end
    else
    begin
      ARuns[n].Kind := k;
      ARuns[n].Top := y;
      ARuns[n].Bottom := y + 1;
      Inc(n);
    end;
  end;
  if n > 1 then
    for i := 0 to n - 1 do
      if ARuns[i].Kind <> rkMixed then
      begin
        { clear rows at an end cost nothing to leave out }
        if (ARuns[i].Kind = rkClear) and ((i = 0) or (i = n - 1)) then Continue;
        rows := ARuns[i].Bottom - ARuns[i].Top;
        if (rows < cRunRowsMin) or (rows * w < cRunPixelsMin) then ARuns[i].Kind := rkMixed;
      end;
  Result := 0;
  for i := 0 to n - 1 do
    if (Result > 0) and (ARuns[Result - 1].Kind = ARuns[i].Kind) then
      ARuns[Result - 1].Bottom := ARuns[i].Bottom
    else
    begin
      ARuns[Result] := ARuns[i];
      Inc(Result);
    end;
end;

{ A display or a bitmap, laid out left to right -- a printer may not blend, and a mirrored DC is
  LCL's to place -- and neither scaled nor open to it: SetDIBitsToDevice hands pixels over as they
  are. }
function TakesLayers(ADC: HDC): Boolean;
begin
  Result := (Windows.GetDeviceCaps(ADC, TECHNOLOGY) = DT_RASDISPLAY) and (GdiGetLayout(ADC) = 0)
    and (Windows.GetMapMode(ADC) = MM_TEXT) and (Windows.GetGraphicsMode(ADC) = GM_COMPATIBLE);
end;

const
  { More rectangles than this are drawn as the box around them: each is a call of its own. }
  cShownPartsMax = 32;

function TyWin32ShownParts(ACanvas: TCanvas; const ARect: TRect; out AParts: TTyRectArray): Boolean;
var
  dc: HDC;
  box, r: TRect;
  kind, i, n: Integer;
  rgn: HRGN;
  size: DWORD;
  data: PRgnData;
  org, wnd: TPoint;
  rects: PRect;
begin
  Result := False;
  AParts := nil;
  if (ACanvas = nil) or (Windows.GetCurrentThreadId <> MainThreadID) then Exit;
  if (ARect.Right <= ARect.Left) or (ARect.Bottom <= ARect.Top) then Exit;
  dc := ACanvas.GetUpdatedHandle([csHandleValid]);
  if (dc = 0) or not TakesLayers(dc) then Exit;
  kind := Windows.GetClipBox(dc, @box);
  if kind = ERROR then Exit;
  if (kind = NULLREGION) or not Types.IntersectRect(box, box, ARect) then Exit(True);
  if kind = COMPLEXREGION then
  begin
    rgn := Windows.CreateRectRgn(0, 0, 0, 0);
    data := nil;
    try
      { the region the program chose; what the system takes away besides (a window's DC) is in the
        box, and may be painted: it is clipped }
      if Windows.GetClipRgn(dc, rgn) = 1 then
      begin
        size := Windows.GetRegionData(rgn, 0, nil);
        if (size > 0) and (size <= SizeOf(TRgnDataHeader) + cShownPartsMax * SizeOf(TRect)) then
        begin
          GetMem(data, size);
          if Windows.GetRegionData(rgn, size, data) = size then
          begin
            { a region counts the device's pixels, a paint from the DC's origin }
            Windows.GetViewportOrgEx(dc, @org);
            Windows.GetWindowOrgEx(dc, @wnd);
            rects := PRect(@data^.Buffer);
            SetLength(AParts, data^.rdh.nCount);
            n := 0;
            for i := 0 to Integer(data^.rdh.nCount) - 1 do
            begin
              r := rects[i];
              Types.OffsetRect(r, wnd.x - org.x, wnd.y - org.y);
              if not Types.IntersectRect(r, r, box) then Continue;
              Types.OffsetRect(r, -ARect.Left, -ARect.Top);
              AParts[n] := r;
              Inc(n);
            end;
            SetLength(AParts, n);
            Exit(True);
          end;
        end;
      end;
    finally
      if data <> nil then FreeMem(data);
      Windows.DeleteObject(rgn);
    end;
  end;
  if Types.EqualRect(box, ARect) then Exit;
  Types.OffsetRect(box, -ARect.Left, -ARect.Top);
  SetLength(AParts, 1);
  AParts[0] := box;
  Result := True;
end;

function TyWin32DrawLayer(ACanvas: TCanvas; ALayer: TBGRACustomBitmap; const APart: TRect;
  AX, AY: Integer): Boolean;
const
  { AC_SRC_OVER, no flags, a constant alpha of 255, AC_SRC_ALPHA }
  cBlendPremultiplied = $01FF0000;
var
  bmp: TBGRABitmap;
  part: TRect;
  runs: TRowRuns;
  info: TBitmapInfo;
  n, i, w, h, y, top: Integer;
  dst: HDC;
begin
  { What this stands in for. BGRA's transparent Draw is ACanvas.StretchDraw of the layer's
    TBitmap, and LCL's StretchMaskBlt then (1) copies the whole bitmap out with GetDIBits, (2)
    goes over the copy, multiplying the colours by the alpha, (3) BitBlts the ORIGINAL when
    every pixel turned out opaque, or else makes a second bitmap from the copy with
    CreateDIBitmap and AlphaBlends that. Two copies of every pixel, three bitmaps and their DCs,
    for each paint of each control. Each step here keeps LCL's arithmetic, and a row drawn by
    the one call or the other lands alike: AlphaBlend leaves the canvas alone under a clear
    pixel and copies an opaque one. }
  Result := False;
  if not (ALayer is TBGRABitmap) or (Windows.GetCurrentThreadId <> MainThreadID) then Exit;
  part := TRect.Intersect(APart, Rect(0, 0, ALayer.Width, ALayer.Height));
  { BGRA turns a top-down bitmap over around its draw, and LCL takes another raster operation
    as it comes: neither is worth following here. }
  if (ALayer.LineOrder <> riloBottomToTop) or (ACanvas.CopyMode <> cmSrcCopy) then Exit;
  dst := ACanvas.GetUpdatedHandle([csHandleValid]);
  if dst = 0 then Exit;
  if not TakesLayers(dst) then Exit;
  w := part.Right - part.Left;
  if (w <= 0) or (part.Bottom <= part.Top) then Exit(True);
  if not EnsureSurface(w) then Exit;
  Result := True;
  bmp := TBGRABitmap(ALayer);
  Windows.GdiFlush;   // what GDI still has to draw into the layer is in it before it is read
  bmp.LoadFromBitmapIfNeeded;
  n := FindRuns(bmp, part, runs);
  Inc(TyWin32LayerPixelsOut, Int64(w) * (part.Bottom - part.Top));
  if (n = 1) and (runs[0].Kind = rkClear) then Exit;   // BGRA draws nothing either
  { Straight onto the handle, so the canvas is told, as a draw of its own would tell it -- and
    told FIRST, in TRasterImage.Draw's order: a bitmap that shares its picture with another
    takes its own copy then, and has another handle after. }
  ACanvas.Changing;
  dst := ACanvas.GetUpdatedHandle([csHandleValid]);
  Windows.SetBrushOrgEx(dst, 0, 0, nil);   // as StretchMaskBlt leaves it
  for i := 0 to n - 1 do
    case runs[i].Kind of
      rkClear: ;
      rkSolid:
        begin
          h := runs[i].Bottom - runs[i].Top;
          { the run's rows as a bitmap of their own: the last row is the first in memory }
          FillChar(info, SizeOf(info), 0);
          info.bmiHeader.biSize := SizeOf(info.bmiHeader);
          info.bmiHeader.biWidth := bmp.Width;
          info.bmiHeader.biHeight := h;
          info.bmiHeader.biPlanes := 1;
          info.bmiHeader.biBitCount := 32;
          info.bmiHeader.biCompression := BI_RGB;
          Windows.SetDIBitsToDevice(dst, AX + part.Left, AY + runs[i].Top, w, h, part.Left, 0,
            0, h, bmp.ScanLine[runs[i].Bottom - 1], info, DIB_RGB_COLORS);
        end;
      rkMixed:
        begin
          top := runs[i].Top;
          while top < runs[i].Bottom do
          begin
            h := runs[i].Bottom - top;
            if h > GSurfaceHeight then h := GSurfaceHeight;
            Windows.GdiFlush;   // the strip before may still be on its way out of the surface
            for y := 0 to h - 1 do
              Premultiply(PLongWord(bmp.ScanLine[top + y] + part.Left),
                GSurfaceBits + PtrInt(y) * GSurfaceWidth, w);
            GdiAlphaBlend(dst, AX + part.Left, AY + top, w, h, GSurfaceDC, 0, 0, w, h,
              cBlendPremultiplied);
            Inc(top, h);
          end;
        end;
    end;
  ACanvas.Changed;
  Inc(TyWin32LayerDraws);
end;

{ ---- in ----------------------------------------------------------------------------------- }

function TyWin32ReadUnderLayer(ACanvas: TCanvas; AX, AY: Integer; ALayer: TBGRABitmap): Boolean;
var
  src: HDC;
  s, d: PLongWord;
  x, y, top, h: Integer;
begin
  Result := False;
  if (Windows.GetCurrentThreadId <> MainThreadID) or (ALayer.Width <= 0) or (ALayer.Height <= 0) then Exit;
  src := ACanvas.Handle;
  if (src = 0) or not EnsureSurface(ALayer.Width) then Exit;
  top := 0;
  while top < ALayer.Height do
  begin
    h := ALayer.Height - top;
    if h > GSurfaceHeight then h := GSurfaceHeight;
    { The system's BitBlt. LCL's sends a 32-bit DIB to its StretchMaskBlt, which does not honour
      the source DC's origin, and a graphic control paints with the parent's DC moved to it: it
      would read the parent's corner instead of what is under it. }
    if not Windows.BitBlt(GSurfaceDC, 0, 0, ALayer.Width, h, src, AX, AY + top, SRCCOPY) then Exit;
    Windows.GdiFlush;
    for y := 0 to h - 1 do
    begin
      s := GSurfaceBits + PtrInt(y) * GSurfaceWidth;
      d := PLongWord(ALayer.ScanLine[top + y]);
      for x := 1 to ALayer.Width do
      begin
        d^ := s^ or LongWord($FF000000);   { GDI leaves the alpha byte as it pleases }
        Inc(s);
        Inc(d);
      end;
    end;
    Inc(top, h);
  end;
  ALayer.InvalidateBitmap;   // written through ScanLine
  Result := True;
end;

finalization
  GClosed := True;
  while GKeptCount > 0 do
  begin
    Dec(GKeptCount);
    DisposeBlock(GKept[GKeptCount]);
  end;
  DropSurface;
{$ENDIF}

end.
