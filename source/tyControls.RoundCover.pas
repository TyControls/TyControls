unit tyControls.RoundCover;
{$mode objfpc}{$H+}

{ #626: rounded rectangles laid down from a recording of their coverage.

  Every themed control fills a rounded body and strokes a rounded border. BGRABitmap runs both
  through its general antialiaser, which takes sixteen scan lines to a row of pixels, for every
  row, and counts the coverage of every pixel of the row -- of a 900 x 700 panel as of its four
  corners. But only the corners are antialiased: every column between them is like every other,
  and so is every row, so what the antialiaser comes to is known from a small rectangle with the
  same corners.

  So the shape is run ONCE, on a rectangle just large enough for its corners and one row and
  column between them, through a brush that writes down what BGRA asks of it: so much coverage for
  so many pixels. That recording is kept, and a rectangle of any size is laid by asking the real
  brush for the same, the middle column and row as often as the size takes. The brush is BGRA's,
  and so is every number: the pixels are the ones BGRA draws at the bitmap's corner. (Further out
  its own single-precision coordinates round a little differently from place to place, by a step
  of 256 at most here and there; a recording does not move.)

  A rectangle too small to have a middle is recorded at its own size. Main thread only, like
  everything that paints: on another thread both functions answer False. }

interface

uses
  Types, BGRABitmap, BGRABitmapTypes;

{ What ABmp.FillRoundRectAntialias draws for the shape the painter fills a body with: ARect with
  corners of ARadius pixels, those in ASquare square. AInset: the edge half a pixel inside, for a
  body whose edge lies under a border (corners of ARadius - 0.5). False: nothing was drawn, the
  caller draws it BGRA's way. }
function TyFillRoundCover(ABmp: TBGRABitmap; const ARect: TRect; ARadius: Integer;
  ASquare: TRoundRectangleOptions; AInset: Boolean; const ABrush: TUniversalBrush): Boolean;
{ What ABmp.RoundRectAntialias draws for a border AWidth pixels wide along the inside of ARect,
  the outer corners of ARadius pixels. Needs ARadius > AWidth / 2. }
function TyStrokeRoundCover(ABmp: TBGRABitmap; const ARect: TRect; ARadius, AWidth: Integer;
  ASquare: TRoundRectangleOptions; const ABrush: TUniversalBrush): Boolean;

{ FOR THE TESTS }
var
  TyRoundCoversMade: Integer = 0;     { shapes recorded }
  TyRoundCoversLaid: Integer = 0;     { rectangles laid from a recording }
  TyRoundCoversOff: Boolean = False;
function TyRoundCoversKept: Integer;

implementation

uses
  Classes, SysUtils, Generics.Collections, BGRAFillInfo, BGRAPolygon;

type
  TCoverKind = (ckFill, ckFillInset, ckStroke);

  TCoverRun = record
    Alpha: Word;
    Len: Integer;
  end;
  TCoverRow = record
    First, Last: Integer;   { in Runs; Last < First: nothing in this row }
    Mid: Integer;           { the run the middle column is in }
  end;

  TCover = class
    W, H: Integer;          { the rectangle it was recorded on }
    Edge: Integer;          { rows at the top, and at the bottom, that are not the middle one }
    Runs: array of TCoverRun;
    Rows: array of TCoverRow;
    function Bytes: Integer;
  end;

  { what the recording brush writes on }
  TRecording = record
    Alpha: array of Word;
    W, At: Integer;
  end;
  PRecording = ^TRecording;

const
  cCoversMax = 1024;
  cCoverBytesMax = 8 * 1024 * 1024;

var
  GCovers: specialize TDictionary<QWord, TCover> = nil;
  GCoverBytes: Int64 = 0;

function TCover.Bytes: Integer;
begin
  Result := Length(Runs) * SizeOf(TCoverRun) + Length(Rows) * SizeOf(TCoverRow);
end;

function TyRoundCoversKept: Integer;
begin
  if GCovers = nil then Result := 0 else Result := GCovers.Count;
end;

procedure DropCovers;
var
  c: TCover;
begin
  if GCovers <> nil then
  begin
    for c in GCovers.Values do c.Free;
    GCovers.Clear;
  end;
  GCoverBytes := 0;
end;

procedure RecordMove(AFixedData: Pointer; AContextData: PUniBrushContext);
var
  r: PRecording;
begin
  r := PRecording(PPointer(AFixedData)^);
  r^.At := AContextData^.Ofs.Y * r^.W + AContextData^.Ofs.X;
end;

procedure RecordPut(AFixedData: Pointer; AContextData: PUniBrushContext; AAlpha: Word; ACount: Integer);
var
  r: PRecording;
begin
  if AContextData = nil then ;
  r := PRecording(PPointer(AFixedData)^);
  while ACount > 0 do
  begin
    r^.Alpha[r^.At] := AAlpha;
    Inc(r^.At);
    Dec(ACount);
  end;
end;

function MakeCover(AKind: TCoverKind; AW, AH, ARadius, AWidth, AEdge: Integer;
  ASquare: TRoundRectangleOptions): TCover;
var
  rec: TRecording;
  bmp: TBGRABitmap;
  b: TUniversalBrush;
  shape: TBGRACustomFillInfo;
  half, rc: Single;
  x, y, n, first: Integer;
  a: Word;
begin
  rec.W := AW;
  rec.At := 0;
  rec.Alpha := nil;
  SetLength(rec.Alpha, AW * AH);    { zero: what the antialiaser does not mention }
  bmp := TBGRABitmap.Create(AW, AH);
  try
    b := Default(TUniversalBrush);
    b.Colorspace := bmp.Colorspace;
    b.InternalInitContext := @RecordMove;
    b.InternalPutNextPixels := @RecordPut;
    PPointer(@b.FixedData[0])^ := @rec;
    { the painter's own numbers for a rect at 0, 0: see FillBackgroundAt and StrokeBorderAt }
    case AKind of
      ckFill:
        shape := TFillRoundRectangleInfo.Create(-0.5, -0.5, AW - 0.5, AH - 0.5, ARadius, ARadius, ASquare);
      ckFillInset:
        shape := TFillRoundRectangleInfo.Create(0, 0, AW - 1, AH - 1, ARadius - 0.5, ARadius - 0.5, ASquare);
    else
      half := (AWidth - 1) / 2;
      rc := ARadius - AWidth / 2;
      shape := TFillBorderRoundRectInfo.Create(half, half, AW - 1 - half, AH - 1 - half, rc, rc,
        AWidth, ASquare);
    end;
    try
      BGRAPolygon.FillShapeAntialias(bmp, shape, b, False);
    finally
      shape.Free;
    end;
  finally
    bmp.Free;
  end;
  Result := TCover.Create;
  Result.W := AW;
  Result.H := AH;
  Result.Edge := AEdge;
  SetLength(Result.Rows, AH);
  SetLength(Result.Runs, AH * 4);
  n := 0;
  for y := 0 to AH - 1 do
  begin
    first := n;
    Result.Rows[y].Mid := -1;
    for x := 0 to AW - 1 do
    begin
      a := rec.Alpha[y * AW + x];
      if (n > first) and (Result.Runs[n - 1].Alpha = a) then
        Inc(Result.Runs[n - 1].Len)
      else
      begin
        if n = Length(Result.Runs) then SetLength(Result.Runs, n + n div 2 + 16);
        Result.Runs[n].Alpha := a;
        Result.Runs[n].Len := 1;
        Inc(n);
      end;
      if x = AEdge then Result.Rows[y].Mid := n - 1;
    end;
    Result.Rows[y].First := first;
    Result.Rows[y].Last := n - 1;
  end;
  SetLength(Result.Runs, n);
  Inc(TyRoundCoversMade);
end;

function CoverFor(AKind: TCoverKind; AW, AH, ARadius, AWidth: Integer;
  ASquare: TRoundRectangleOptions): TCover;
var
  edge, w, h: Integer;
  key: QWord;
begin
  { the columns a corner can touch: its radius, and what a border's inner corner adds to it }
  edge := ARadius + AWidth + 1;
  w := 2 * edge + 1;
  if w > AW then w := AW;
  h := 2 * edge + 1;
  if h > AH then h := AH;
  if (w > $3FFF) or (h > $3FFF) or (ARadius > $3FFF) or (AWidth > $FFF) then Exit(nil);
  key := QWord(Ord(AKind)) or (QWord(Ord(rrTopLeftSquare in ASquare)) shl 2)
    or (QWord(Ord(rrTopRightSquare in ASquare)) shl 3) or (QWord(Ord(rrBottomRightSquare in ASquare)) shl 4)
    or (QWord(Ord(rrBottomLeftSquare in ASquare)) shl 5) or (QWord(AWidth) shl 6)
    or (QWord(ARadius) shl 18) or (QWord(w) shl 32) or (QWord(h) shl 46);
  if GCovers = nil then GCovers := specialize TDictionary<QWord, TCover>.Create;
  if GCovers.TryGetValue(key, Result) then Exit;
  Result := MakeCover(AKind, w, h, ARadius, AWidth, edge, ASquare);
  if (GCovers.Count >= cCoversMax) or (GCoverBytes + Result.Bytes > cCoverBytesMax) then DropCovers;
  GCovers.Add(key, Result);
  Inc(GCoverBytes, Result.Bytes);
end;

procedure LayCover(ABmp: TBGRABitmap; ACover: TCover; const ARect: TRect; const ABrush: TUniversalBrush);
var
  shown: TRect;
  ctx: TUniBrushContext;
  y, row, h, i, x, len, more, a, b: Integer;
begin
  shown := TRect.Intersect(ARect, ABmp.ClipRect);
  if (shown.Right <= shown.Left) or (shown.Bottom <= shown.Top) then Exit;
  ABmp.LoadFromBitmapIfNeeded;
  ctx := Default(TUniBrushContext);
  h := ARect.Bottom - ARect.Top;
  more := ARect.Right - ARect.Left - ACover.W;    { how often the middle column comes again }
  for y := shown.Top to shown.Bottom - 1 do
  begin
    row := y - ARect.Top;
    if h > ACover.H then
      if row >= h - ACover.Edge then
        row := ACover.H - (h - row)
      else if row > ACover.Edge then
        row := ACover.Edge;
    ABrush.MoveTo(@ctx, ABmp.GetPixelAddress(shown.Left, y), shown.Left, y);
    x := ARect.Left;
    for i := ACover.Rows[row].First to ACover.Rows[row].Last do
    begin
      len := ACover.Runs[i].Len;
      if i = ACover.Rows[row].Mid then Inc(len, more);
      a := x;
      if a < shown.Left then a := shown.Left;
      Inc(x, len);
      b := x;
      if b > shown.Right then b := shown.Right;
      if b > a then ABrush.PutNextPixels(@ctx, ACover.Runs[i].Alpha, b - a);
      if x >= shown.Right then Break;
    end;
  end;
  ABmp.InvalidateBitmap;
  Inc(TyRoundCoversLaid);
end;

function Lay(AKind: TCoverKind; ABmp: TBGRABitmap; const ARect: TRect; ARadius, AWidth: Integer;
  ASquare: TRoundRectangleOptions; const ABrush: TUniversalBrush): Boolean;
var
  w, h: Integer;
  c: TCover;
begin
  Result := False;
  if TyRoundCoversOff or (GetCurrentThreadId <> MainThreadID) then Exit;
  w := ARect.Right - ARect.Left;
  h := ARect.Bottom - ARect.Top;
  if (w <= 0) or (h <= 0) or (ARadius <= 0) then Exit;
  if ABrush.DoesNothing then Exit(True);
  c := CoverFor(AKind, w, h, ARadius, AWidth, ASquare);
  if c = nil then Exit;
  LayCover(ABmp, c, ARect, ABrush);
  Result := True;
end;

function TyFillRoundCover(ABmp: TBGRABitmap; const ARect: TRect; ARadius: Integer;
  ASquare: TRoundRectangleOptions; AInset: Boolean; const ABrush: TUniversalBrush): Boolean;
begin
  if AInset then
    Result := Lay(ckFillInset, ABmp, ARect, ARadius, 0, ASquare, ABrush)
  else
    Result := Lay(ckFill, ABmp, ARect, ARadius, 0, ASquare, ABrush);
end;

function TyStrokeRoundCover(ABmp: TBGRABitmap; const ARect: TRect; ARadius, AWidth: Integer;
  ASquare: TRoundRectangleOptions; const ABrush: TUniversalBrush): Boolean;
begin
  if (AWidth <= 0) or (2 * ARadius <= AWidth) then Exit(False);
  Result := Lay(ckStroke, ABmp, ARect, ARadius, AWidth, ASquare, ABrush);
end;

finalization
  DropCovers;
  FreeAndNil(GCovers);

end.
