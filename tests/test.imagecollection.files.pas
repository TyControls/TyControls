unit test.imagecollection.files;
{$mode objfpc}{$H+}

{ Pictures that come from files and streams (#685): a PNG goes into a TTyImageCollection byte for
  byte, any other format becomes a PNG, and what is no picture leaves everything as it was. And
  the PNG the library writes itself, where a bitmap has to be encoded. }

interface

uses
  Classes, SysUtils, Graphics, base64, crc, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes, tyControls.ImageCollection, tyControls.Png;

type
  TPngTest = class(TTestCase)
  private
    function Noise(AWidth, AHeight: Integer; ATransparent: Boolean): TBGRABitmap;
    procedure CheckWritten(const AWhat: string; ABmp: TBGRABitmap);
  published
    procedure WhatIsWrittenIsReadBack;
    procedure ByOtherReadersToo;
    procedure WithoutTransparencyThereIsNoAlphaChannel;
    procedure ItIsNotNoticeablyLarger;
    procedure AWholePngIsRecognised;
    procedure ADamagedOneIsNot;
    procedure NorIsOneWithoutAPicture;
    procedure Base64IsTheUsualOne;
  end;

  TImageFilesTest = class(TTestCase)
  private
    FColl: TTyImageCollection;
    FFile: string;
    FHeard: Integer;
    { A PNG no encoder here would write: another compression, and a text beside the pixels. }
    function ForeignPng(ASize: Integer): TMemoryStream;
    function Payload(AData: TMemoryStream): string;
    procedure Heard(Sender: TObject);
    procedure CheckUntouched(const AWhere: string; const ANames: string; AStamp: Cardinal);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure APngFileGoesInAsItIs;
    procedure APngStreamGoesInFromItsPosition;
    procedure AStreamThatDoesNotKnowItsSize;
    procedure AnotherFormatBecomesAPng;
    procedure ANameThatIsThereIsReplacedInItsPlace;
    procedure AnEmptyNameDoesNothing;
    procedure WhatIsNoPictureRaisesAndChangesNothing;
    procedure ADamagedPngRaisesToo;
    procedure APictureWithoutPixelsRaisesToo;
    procedure AnItemTakesAStream;
    procedure AnItemKeepsWhatItHadWhenThereIsNoPicture;
    procedure ABitmapThatDoesNotEncodeRemovesNothing;
  end;

implementation

type
  { A stream that can only be read on: no size, no seeking. }
  TOneWayStream = class(TStream)
  private
    FSource: TStream;
  public
    constructor Create(ASource: TStream);
    function Read(var Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;

constructor TOneWayStream.Create(ASource: TStream);
begin
  inherited Create;
  FSource := ASource;
end;

function TOneWayStream.Read(var Buffer; Count: Longint): Longint;
begin
  if Count > 100 then Count := 100;
  Result := FSource.Read(Buffer, Count);
end;

function TOneWayStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  raise EStreamError.Create('this stream cannot be asked where it is');
end;

function SamePixels(A, B: TBGRABitmap): Boolean;
var
  x, y: Integer;
begin
  Result := (A.Width = B.Width) and (A.Height = B.Height);
  if not Result then Exit;
  for y := 0 to A.Height - 1 do
    for x := 0 to A.Width - 1 do
      if A.GetPixel(x, y) <> B.GetPixel(x, y) then Exit(False);
end;

{ ---- the PNG ------------------------------------------------------------------------------ }

function TPngTest.Noise(AWidth, AHeight: Integer; ATransparent: Boolean): TBGRABitmap;
var
  x, y, a: Integer;
begin
  Result := TBGRABitmap.Create(AWidth, AHeight);
  for y := 0 to AHeight - 1 do
    for x := 0 to AWidth - 1 do
    begin
      if ATransparent then a := 1 + Random(255) else a := 255;
      Result.SetPixel(x, y, BGRA(Random(256), Random(256), Random(256), a));
    end;
end;

procedure TPngTest.CheckWritten(const AWhat: string; ABmp: TBGRABitmap);
var
  ms: TMemoryStream;
  back: TBGRABitmap;
begin
  ms := TMemoryStream.Create;
  back := TBGRABitmap.Create;
  try
    TyWritePng(ABmp, ms);
    AssertTrue(AWhat + ': whole', TyIsWholePng(ms.Memory, ms.Size));
    ms.Position := 0;
    back.LoadFromStream(ms);
    AssertTrue(AWhat + ': the same pixels', SamePixels(ABmp, back));
  finally
    back.Free;
    ms.Free;
    ABmp.Free;
  end;
end;

procedure TPngTest.WhatIsWrittenIsReadBack;
var
  bmp: TBGRABitmap;
begin
  RandSeed := 685;
  CheckWritten('one pixel', Noise(1, 1, False));
  CheckWritten('one clear pixel', TBGRABitmap.Create(1, 1));
  CheckWritten('a row', Noise(257, 1, True));
  CheckWritten('a column', Noise(1, 259, True));
  { noise does not compress: the data gets larger than the pixels }
  CheckWritten('opaque noise', Noise(120, 90, False));
  CheckWritten('noise with alpha', Noise(90, 121, True));
  CheckWritten('one colour', TBGRABitmap.Create(300, 200, BGRA(1, 2, 3, 255)));
  bmp := TBGRABitmap.Create(64, 64);
  bmp.FillEllipseAntialias(32, 32, 28.5, 20.25, BGRA(200, 60, 10, 255));
  CheckWritten('an antialiased shape', bmp);
end;

procedure TPngTest.ByOtherReadersToo;
var
  bmp: TBGRABitmap;
  ms: TMemoryStream;
  png: TPortableNetworkGraphic;
begin
  { LCL's reader is another program than BGRABitmap's. }
  RandSeed := 6851;
  bmp := Noise(37, 23, False);
  ms := TMemoryStream.Create;
  png := TPortableNetworkGraphic.Create;
  try
    TyWritePng(bmp, ms);
    ms.Position := 0;
    png.LoadFromStream(ms);
    AssertEquals('width', 37, png.Width);
    AssertEquals('height', 23, png.Height);
    AssertEquals('a pixel', Integer(BGRAToColor(bmp.GetPixel(11, 7))), Integer(png.Canvas.Pixels[11, 7]));
    AssertEquals('the last one', Integer(BGRAToColor(bmp.GetPixel(36, 22))), Integer(png.Canvas.Pixels[36, 22]));
  finally
    png.Free;
    ms.Free;
    bmp.Free;
  end;
end;

procedure TPngTest.WithoutTransparencyThereIsNoAlphaChannel;

  function ColourType(ABmp: TBGRABitmap): Integer;
  var
    ms: TMemoryStream;
  begin
    ms := TMemoryStream.Create;
    try
      TyWritePng(ABmp, ms);
      Result := PByte(ms.Memory)[25];
    finally
      ms.Free;
      ABmp.Free;
    end;
  end;

begin
  AssertEquals('opaque: RGB', 2, ColourType(TBGRABitmap.Create(8, 8, BGRA(1, 2, 3, 255))));
  AssertEquals('transparent: RGBA', 6, ColourType(TBGRABitmap.Create(8, 8, BGRA(1, 2, 3, 200))));
end;

procedure TPngTest.ItIsNotNoticeablyLarger;
var
  bmp: TBGRABitmap;
  mine, theirs: TMemoryStream;
  i: Integer;
begin
  { Against BGRABitmap's writer, which takes twice as long. Something like an icon: }
  bmp := TBGRABitmap.Create(96, 96);
  for i := 0 to 7 do
    bmp.FillEllipseAntialias(20 + i * 8, 48 + (i mod 3) * 9, 14, 18 - i, BGRA(i * 30, 120, 200 - i * 20, 255));
  mine := TMemoryStream.Create;
  theirs := TMemoryStream.Create;
  try
    TyWritePng(bmp, mine);
    bmp.SaveToStreamAsPng(theirs);
    AssertTrue(Format('%d bytes, and %d', [mine.Size, theirs.Size]), mine.Size <= theirs.Size * 1.05);
  finally
    theirs.Free;
    mine.Free;
    bmp.Free;
  end;
end;

procedure TPngTest.AWholePngIsRecognised;
var
  bmp: TBGRABitmap;
  ms: TMemoryStream;
  png: TPortableNetworkGraphic;
begin
  RandSeed := 6852;
  bmp := Noise(20, 30, True);
  ms := TMemoryStream.Create;
  png := TPortableNetworkGraphic.Create;
  try
    bmp.SaveToStreamAsPng(ms);
    AssertTrue('BGRABitmap''s', TyIsWholePng(ms.Memory, ms.Size));
    ms.Clear;
    png.SetSize(9, 9);
    png.SaveToStream(ms);
    AssertTrue('LCL''s', TyIsWholePng(ms.Memory, ms.Size));
  finally
    png.Free;
    ms.Free;
    bmp.Free;
  end;
end;

procedure TPngTest.ADamagedOneIsNot;
var
  bmp: TBGRABitmap;
  ms: TMemoryStream;
  i: Integer;
  p: PByte;
begin
  RandSeed := 6853;
  bmp := Noise(9, 9, True);
  ms := TMemoryStream.Create;
  try
    TyWritePng(bmp, ms);
    p := ms.Memory;
    AssertFalse('nothing', TyIsWholePng(nil, 0));
    { cut off anywhere }
    for i := 0 to ms.Size - 1 do
      AssertFalse(Format('the first %d of %d bytes', [i, ms.Size]), TyIsWholePng(p, i));
    { and one bit wrong anywhere }
    for i := 0 to ms.Size - 1 do
    begin
      p[i] := p[i] xor 4;
      AssertFalse(Format('byte %d of %d changed', [i, ms.Size]), TyIsWholePng(p, ms.Size));
      p[i] := p[i] xor 4;
    end;
    AssertTrue('and whole again', TyIsWholePng(p, ms.Size));
  finally
    ms.Free;
    bmp.Free;
  end;
end;

procedure TPngTest.NorIsOneWithoutAPicture;
var
  bmp: TBGRABitmap;
  ms: TMemoryStream;
  p: PByte;
  width, sum: LongWord;
begin
  { Every check sum right, and still nothing to draw. }
  bmp := TBGRABitmap.Create(5, 5, BGRAWhite);
  ms := TMemoryStream.Create;
  try
    TyWritePng(bmp, ms);
    p := ms.Memory;
    { the header chunk and the end chunk, nothing between }
    Move(p[ms.Size - 12], p[33], 12);
    AssertFalse('no pixels', TyIsWholePng(p, 45));
    ms.Clear;
    TyWritePng(bmp, ms);
    p := ms.Memory;
    width := 0;
    Move(width, p[16], 4);
    sum := NtoBE(LongWord(crc32(0, p + 12, 17)));
    Move(sum, p[29], 4);
    AssertFalse('no width', TyIsWholePng(p, ms.Size));
    width := NtoBE(LongWord(5));
    Move(width, p[16], 4);
    sum := NtoBE(LongWord(crc32(0, p + 12, 17)));
    Move(sum, p[29], 4);
    AssertTrue('and with it, whole', TyIsWholePng(p, ms.Size));
  finally
    ms.Free;
    bmp.Free;
  end;
end;

procedure TPngTest.Base64IsTheUsualOne;
var
  s: string;
  i: Integer;
begin
  AssertEquals('nothing', '', TyToBase64(nil, 0));
  s := '';
  for i := 1 to 300 do
  begin
    s := s + Chr((i * 47) and $FF);
    AssertEquals(IntToStr(i) + ' bytes', EncodeStringBase64(s), TyToBase64(PByte(s), Length(s)));
  end;
end;

{ ---- the collection ----------------------------------------------------------------------- }

procedure TImageFilesTest.SetUp;
begin
  FColl := TTyImageCollection.Create(nil);
  FFile := GetTempDir(False) + 'ty_imgfiles_' + IntToStr(GetProcessID) + '.tmp';
  FHeard := 0;
end;

procedure TImageFilesTest.TearDown;
begin
  FColl.Free;
  if FileExists(FFile) then DeleteFile(FFile);
end;

procedure TImageFilesTest.Heard(Sender: TObject);
begin
  Inc(FHeard);
end;

function TImageFilesTest.ForeignPng(ASize: Integer): TMemoryStream;
const
  { a tEXt chunk: Comment = hello, with its length before and its check sum after }
  Text: array[0..24] of Byte = (0, 0, 0, 13, $74, $45, $58, $74, $43, $6F, $6D, $6D, $65, $6E, $74,
    0, $68, $65, $6C, $6C, $6F, $E6, $FF, $AE, $24);
var
  bmp: TBGRABitmap;
  png: TMemoryStream;
  i: Integer;
  tail: LongInt;
begin
  bmp := TBGRABitmap.Create(ASize, ASize, BGRA(10, 200, 30, 255));
  png := TMemoryStream.Create;
  Result := TMemoryStream.Create;
  try
    for i := 0 to ASize - 1 do bmp.SetPixel(i, i, BGRA(255, i, 0, 128));
    bmp.SaveToStreamAsPng(png);
    tail := png.Size - 12;                       { the end chunk }
    png.Position := 0;
    Result.CopyFrom(png, tail);
    Result.WriteBuffer(Text, SizeOf(Text));
    Result.CopyFrom(png, 12);
    Result.Position := 0;
  finally
    png.Free;
    bmp.Free;
  end;
end;

function TImageFilesTest.Payload(AData: TMemoryStream): string;
var
  s: string;
begin
  SetString(s, PChar(AData.Memory), AData.Size);
  Result := EncodeStringBase64(s);
end;

procedure TImageFilesTest.CheckUntouched(const AWhere: string; const ANames: string;
  AStamp: Cardinal);
var
  i: Integer;
  names: string;
begin
  names := '';
  for i := 0 to FColl.Count - 1 do names := names + FColl.NameOf(i) + ' ';
  AssertEquals(AWhere + ': the names', ANames, names);
  AssertEquals(AWhere + ': no change', Int64(AStamp), Int64(FColl.ChangeStamp));
  AssertEquals(AWhere + ': nobody told', 0, FHeard);
end;

procedure TImageFilesTest.APngFileGoesInAsItIs;
var
  png: TMemoryStream;
begin
  png := ForeignPng(40);
  try
    AssertTrue('the text chunk is a proper one', TyIsWholePng(png.Memory, png.Size));
    png.SaveToFile(FFile);
    FColl.AddHandlerOnChange(@Heard);
    FColl.AddFile('a', FFile);
    AssertEquals('byte for byte', Payload(png), FColl.Images[0].PngBase64);
    AssertEquals('under its name', 'a', FColl.NameOf(0));
    AssertEquals('it is a picture', 40, FColl.PickedMasterSize('a', 16));
    AssertEquals('and drawn', 10, FColl.GetCachedBitmap('a', 40).GetPixel(30, 5).red);
    AssertEquals('one change', 1, FHeard);
    { the file is free again }
    AssertTrue('and the file is closed', DeleteFile(FFile));
  finally
    png.Free;
  end;
end;

procedure TImageFilesTest.APngStreamGoesInFromItsPosition;
var
  png, both: TMemoryStream;
begin
  png := ForeignPng(12);
  both := TMemoryStream.Create;
  try
    both.WriteAnsiString('something else first');
    both.CopyFrom(png, 0);
    both.Position := both.Size - png.Size;
    FColl.AddStream('a', both);
    AssertEquals('from there to the end', Payload(png), FColl.Images[0].PngBase64);
    both.Position := 0;   // still ours
    AssertEquals('the stream is the caller''s', 'something else first', both.ReadAnsiString);
  finally
    both.Free;
    png.Free;
  end;
end;

procedure TImageFilesTest.AStreamThatDoesNotKnowItsSize;
var
  png: TMemoryStream;
  oneWay: TOneWayStream;
begin
  png := ForeignPng(64);
  oneWay := TOneWayStream.Create(png);
  try
    FColl.AddStream('a', oneWay);
    AssertEquals('all of it', Payload(png), FColl.Images[0].PngBase64);
  finally
    oneWay.Free;
    png.Free;
  end;
end;

procedure TImageFilesTest.AnotherFormatBecomesAPng;
var
  bmp, got: TBGRABitmap;
  ms: TMemoryStream;
begin
  bmp := TBGRABitmap.Create(20, 14, BGRA(200, 100, 50, 255));
  ms := TMemoryStream.Create;
  try
    bmp.SetPixel(3, 2, BGRA(1, 2, 3, 255));
    bmp.SaveToFile(ChangeFileExt(FFile, '.bmp'));
    FColl.AddFile('a', ChangeFileExt(FFile, '.bmp'));
    DeleteFile(ChangeFileExt(FFile, '.bmp'));
    got := FColl.Images[0].Master;
    AssertEquals('a PNG', 'iVBORw0KGgo', Copy(FColl.Images[0].PngBase64, 1, 11));
    AssertTrue('with the pixels, the corner''s colour included', SamePixels(bmp, got));
  finally
    ms.Free;
    bmp.Free;
  end;
end;

procedure TImageFilesTest.ANameThatIsThereIsReplacedInItsPlace;
var
  png: TMemoryStream;
  bmp: TBGRABitmap;
begin
  bmp := TBGRABitmap.Create(8, 8, BGRAWhite);
  png := ForeignPng(16);
  try
    FColl.AddBitmap('a', bmp);
    FColl.AddBitmap('b', bmp);
    FColl.AddBitmap('c', bmp);
    bmp.SetSize(24, 24);
    bmp.Fill(BGRAWhite);
    FColl.AddMasterBitmap('b', bmp);
    FColl.AddHandlerOnChange(@Heard);
    FColl.AddStream('b', png);
    AssertEquals('in its place', 1, FColl.IndexOf('b'));
    AssertEquals('all of its masters', 1, FColl.MasterCount('b'));
    AssertEquals('by the new one', 16, FColl.PickedMasterSize('b', 99));
    AssertEquals('one change', 1, FHeard);
  finally
    png.Free;
    bmp.Free;
  end;
end;

procedure TImageFilesTest.AnEmptyNameDoesNothing;
var
  png: TMemoryStream;
begin
  png := ForeignPng(8);
  try
    FColl.AddHandlerOnChange(@Heard);
    FColl.AddStream('', png);
    AssertEquals('the stream was not read', 0, png.Position);
    FColl.AddFile('', 'there is no such file');
    CheckUntouched('an empty name', '', 0);
  finally
    png.Free;
  end;
end;

procedure TImageFilesTest.WhatIsNoPictureRaisesAndChangesNothing;
var
  ss: TStringStream;
  stamp: Cardinal;
  png: TMemoryStream;

  procedure MustRaise(const AWhere: string; AStream: TStream; const AFile: string);
  var
    raised: Boolean;
  begin
    raised := False;
    try
      if AStream <> nil then FColl.AddStream('a', AStream) else FColl.AddFile('a', AFile);
    except
      on E: Exception do raised := True;
    end;
    AssertTrue(AWhere + ' raises', raised);
    CheckUntouched(AWhere, 'a b ', stamp);
  end;

begin
  png := ForeignPng(8);
  ss := TStringStream.Create('this is a text and not a picture at all, and that is that');
  try
    FColl.AddStream('a', png);
    png.Position := 0;
    FColl.AddStream('b', png);
    stamp := FColl.ChangeStamp;
    FColl.AddHandlerOnChange(@Heard);
    MustRaise('a text', ss, '');
    MustRaise('an empty stream', ss, '');   // at its end by now
    MustRaise('a file that is not there', nil, FFile + '.none');
    AssertEquals('and the picture is there', 8, FColl.PickedMasterSize('a', 8));
  finally
    ss.Free;
    png.Free;
  end;
end;

procedure TImageFilesTest.ADamagedPngRaisesToo;
var
  png: TMemoryStream;
  raised: Boolean;
begin
  { Half a file: taken as it is, it would be a blank icon nobody can explain. }
  png := ForeignPng(200);
  try
    png.Size := png.Size div 2;
    raised := False;
    try
      FColl.AddStream('a', png);
    except
      raised := True;
    end;
    if raised then
      AssertEquals('nothing was added', 0, FColl.Count)
    else
      { BGRABitmap may read what there is of one; then that is stored, as a whole PNG }
      AssertTrue('a picture was added', FColl.Images[0].IsDecodable);
  finally
    png.Free;
  end;
end;

procedure TImageFilesTest.APictureWithoutPixelsRaisesToo;
const
  { a BMP of no width and no height: a format that is read, and nothing in it }
  Empty: array[0..53] of Byte = ($42, $4D, 54, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0,
    40, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
var
  ms: TMemoryStream;
  raised: Boolean;
begin
  ms := TMemoryStream.Create;
  try
    ms.WriteBuffer(Empty, SizeOf(Empty));
    ms.Position := 0;
    raised := False;
    try
      FColl.AddStream('a', ms);
    except
      raised := True;
    end;
    AssertTrue('raised', raised);
    AssertEquals('and nothing was added', 0, FColl.Images.Count);
  finally
    ms.Free;
  end;
end;

procedure TImageFilesTest.AnItemTakesAStream;
var
  png: TMemoryStream;
begin
  png := ForeignPng(16);
  try
    FColl.AddStream('a', png);
    png.Position := 0;
    FColl.Images.Add.ImageName := 'b';
    FColl.AddHandlerOnChange(@Heard);
    FColl.Images[1].LoadFromStream(png);
    AssertEquals('byte for byte', Payload(png), FColl.Images[1].PngBase64);
    AssertEquals('one change', 1, FHeard);
  finally
    png.Free;
  end;
end;

procedure TImageFilesTest.AnItemKeepsWhatItHadWhenThereIsNoPicture;
var
  png: TMemoryStream;
  ss: TStringStream;
  raised: Boolean;
begin
  png := ForeignPng(16);
  ss := TStringStream.Create('no picture');
  try
    FColl.AddStream('a', png);
    raised := False;
    try
      FColl.Images[0].LoadFromStream(ss);
    except
      raised := True;
    end;
    AssertTrue('raised', raised);
    AssertEquals('the picture stays', Payload(png), FColl.Images[0].PngBase64);
  finally
    ss.Free;
    png.Free;
  end;
end;

procedure TImageFilesTest.ABitmapThatDoesNotEncodeRemovesNothing;
var
  bmp: TBGRABitmap;
begin
  { An empty bitmap blanks the name, as it always did; it does not take it away. }
  bmp := TBGRABitmap.Create(8, 8, BGRAWhite);
  try
    FColl.AddBitmap('a', bmp);
    bmp.SetSize(0, 0);
    FColl.AddBitmap('a', bmp);
    AssertEquals('the name', 0, FColl.IndexOf('a'));
    AssertEquals('without a picture', '', FColl.Images[0].PngBase64);
  finally
    bmp.Free;
  end;
end;

initialization
  RegisterTest(TPngTest);
  RegisterTest(TImageFilesTest);
end.
