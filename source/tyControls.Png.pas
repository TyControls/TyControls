unit tyControls.Png;
{$mode objfpc}{$H+}

{ PNG data as an image collection keeps it (#685). Three things BGRABitmap has no way of its own
  for, or a slower one:

  IS IT ONE, AND WHOLE. A PNG that is added is kept byte for byte, so nobody decodes it and finds
  out that half of it is missing. Its own check sums say so, at a small part of the cost.

  WRITING ONE. BGRABitmap compresses at zlib's level 6 or at level 1. The first takes most of the
  time an image takes to be added, the second makes icons 6 to 17 % larger and pictures of 256
  pixels and screenshots 17 to 50 %. Level 5, which only paszlib itself offers, takes about 40 %
  less time than the first and changes the size by -4 to 2 %, for screenshots by 7 %. The rows
  are not filtered: that makes icons and screenshots larger at every level. The pixels are what
  BGRABitmap's own writer stores -- eight bits a channel, with an alpha channel only where there
  is transparency.

  HOW LARGE. A PNG says so in its first bytes, and those can be read without the rest (#686).

  BASE64, straight from memory. }

interface

uses
  Classes, SysUtils, BGRABitmap, BGRABitmapTypes;

{ True when the ASize bytes at AData are a PNG from its signature to its end chunk, with a size,
  with pixels, and with every check sum right. }
function TyIsWholePng(AData: PByte; ASize: PtrInt): Boolean;
{ The size in the header of the PNG that AText is in base64. False when it is no PNG; whether the
  rest of it is there is not looked at. }
function TyPngSizeOfBase64(const AText: string; out AWidth, AHeight: Integer): Boolean;
{ ABmp, which has at least one pixel, to AStream as a PNG. }
procedure TyWritePng(ABmp: TBGRABitmap; AStream: TStream);
{ ASize bytes at AData in base64, without line breaks. }
function TyToBase64(AData: PByte; ASize: PtrInt): string;

implementation

uses
  paszlib;

const
  cSignature: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
  cLevel = 5;                      { see the unit header }
  cColour = 2;
  cAlpha = 4;                      { added to it }

function BigEndianAt(AData: PByte): LongWord;
begin
  Result := (LongWord(AData[0]) shl 24) or (LongWord(AData[1]) shl 16)
    or (LongWord(AData[2]) shl 8) or AData[3];
end;

function NameAt(AData: PByte; const AName: string): Boolean;
begin
  Result := CompareByte(AData^, AName[1], 4) = 0;
end;

function TyIsWholePng(AData: PByte; ASize: PtrInt): Boolean;
var
  at, len: Int64;
  hasPixels: Boolean;
begin
  Result := False;
  if (AData = nil) or (ASize < SizeOf(cSignature) + 25)
     or (CompareByte(AData^, cSignature, SizeOf(cSignature)) <> 0)
     or not NameAt(AData + 12, 'IHDR') then Exit;
  if (BigEndianAt(AData + 16) = 0) or (BigEndianAt(AData + 20) = 0) then Exit;
  { A chunk: its length, its name, that many bytes, the check sum of name and bytes. }
  at := SizeOf(cSignature);
  hasPixels := False;
  while at + 12 <= ASize do
  begin
    len := BigEndianAt(AData + at);
    if at + 12 + len > ASize then Exit;
    if crc32(0, PChar(AData + at + 4), len + 4) <> BigEndianAt(AData + at + 8 + len) then Exit;
    if NameAt(AData + at + 4, 'IDAT') then hasPixels := hasPixels or (len > 0);
    if NameAt(AData + at + 4, 'IEND') then Exit(hasPixels);
    Inc(at, 12 + len);
  end;
end;

function TyPngSizeOfBase64(const AText: string; out AWidth, AHeight: Integer): Boolean;
var
  head: array[0..23] of Byte;
  i, n, bits: Integer;
  value, digit: LongWord;
begin
  Result := False;
  AWidth := 0;
  AHeight := 0;
  n := 0;
  bits := 0;
  value := 0;
  for i := 1 to Length(AText) do
  begin
    case AText[i] of
      'A'..'Z': digit := Ord(AText[i]) - Ord('A');
      'a'..'z': digit := Ord(AText[i]) - Ord('a') + 26;
      '0'..'9': digit := Ord(AText[i]) - Ord('0') + 52;
      '+': digit := 62;
      '/': digit := 63;
      '=': Exit;
    else
      Continue;                    { a line break; the decoder skips what is no digit as well }
    end;
    value := (value shl 6) or digit;
    Inc(bits, 6);
    if bits >= 8 then
    begin
      Dec(bits, 8);
      head[n] := (value shr bits) and $FF;   { what was used is shifted out at the top }
      Inc(n);
      if n = Length(head) then Break;
    end;
  end;
  if (n < Length(head)) or (CompareByte(head, cSignature, SizeOf(cSignature)) <> 0)
     or not NameAt(@head[12], 'IHDR') then Exit;
  if (BigEndianAt(@head[16]) > High(Integer)) or (BigEndianAt(@head[20]) > High(Integer)) then Exit;
  AWidth := BigEndianAt(@head[16]);
  AHeight := BigEndianAt(@head[20]);
  Result := (AWidth > 0) and (AHeight > 0);
end;

procedure WriteChunk(AStream: TStream; const AName: string; AData: PByte; ASize: LongWord);
var
  value, sum: LongWord;
begin
  value := NtoBE(ASize);
  AStream.WriteBuffer(value, SizeOf(value));
  AStream.WriteBuffer(AName[1], 4);
  sum := crc32(0, PChar(AName), 4);
  if ASize > 0 then
  begin
    AStream.WriteBuffer(AData^, ASize);
    sum := crc32(sum, PChar(AData), ASize);
  end;
  value := NtoBE(sum);
  AStream.WriteBuffer(value, SizeOf(value));
end;

procedure TyWritePng(ABmp: TBGRABitmap; AStream: TStream);
var
  head: packed record
    Width, Height: LongWord;
    Depth, ColourType, Compression, Filter, Interlace: Byte;
  end;
  rows, packedRows: TBytes;
  packedSize: Cardinal;
  p: PBGRAPixel;
  d: PByte;
  x, y: Integer;
  withAlpha: Boolean;
begin
  withAlpha := ABmp.HasTransparentPixels;
  rows := nil;
  SetLength(rows, PtrInt(ABmp.Height) * (1 + PtrInt(ABmp.Width) * (3 + Ord(withAlpha))));
  d := @rows[0];
  for y := 0 to ABmp.Height - 1 do
  begin
    d^ := 0;                       { this row is not filtered }
    Inc(d);
    p := ABmp.ScanLine[y];
    for x := 1 to ABmp.Width do
    begin
      d[0] := p^.red;
      d[1] := p^.green;
      d[2] := p^.blue;
      Inc(d, 3);
      if withAlpha then
      begin
        d^ := p^.alpha;
        Inc(d);
      end;
      Inc(p);
    end;
  end;
  packedRows := nil;
  { what deflate can make of data it cannot compress }
  packedSize := Length(rows) + Length(rows) div 1000 + 64;
  SetLength(packedRows, packedSize);
  if compress2(PChar(@packedRows[0]), packedSize, PChar(@rows[0]), Length(rows), cLevel) <> Z_OK then
    raise EStreamError.Create('PNG: the picture could not be compressed');
  FillChar(head, SizeOf(head), 0);
  head.Width := NtoBE(LongWord(ABmp.Width));
  head.Height := NtoBE(LongWord(ABmp.Height));
  head.Depth := 8;
  head.ColourType := cColour + cAlpha * Ord(withAlpha);
  AStream.WriteBuffer(cSignature, SizeOf(cSignature));
  WriteChunk(AStream, 'IHDR', @head, SizeOf(head));
  WriteChunk(AStream, 'IDAT', @packedRows[0], packedSize);
  WriteChunk(AStream, 'IEND', nil, 0);
end;

function TyToBase64(AData: PByte; ASize: PtrInt): string;
const
  cDigits: array[0..63] of Char =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
var
  d: PChar;
  n: PtrInt;
begin
  Result := '';
  if ASize <= 0 then Exit;
  SetLength(Result, (ASize + 2) div 3 * 4);
  d := PChar(Result);
  for n := 1 to ASize div 3 do
  begin
    d[0] := cDigits[AData[0] shr 2];
    d[1] := cDigits[((AData[0] and 3) shl 4) or (AData[1] shr 4)];
    d[2] := cDigits[((AData[1] and 15) shl 2) or (AData[2] shr 6)];
    d[3] := cDigits[AData[2] and 63];
    Inc(AData, 3);
    Inc(d, 4);
  end;
  case ASize mod 3 of
    1:
      begin
        d[0] := cDigits[AData[0] shr 2];
        d[1] := cDigits[(AData[0] and 3) shl 4];
        d[2] := '=';
        d[3] := '=';
      end;
    2:
      begin
        d[0] := cDigits[AData[0] shr 2];
        d[1] := cDigits[((AData[0] and 3) shl 4) or (AData[1] shr 4)];
        d[2] := cDigits[(AData[1] and 15) shl 2];
        d[3] := '=';
      end;
  end;
end;

end.
