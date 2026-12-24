unit test.imagecollection.memory;
{$mode objfpc}{$H+}

{ What a TTyImageCollection keeps decoded (#686). It draws a picture from its original and keeps
  the drawn one; of the originals only the ones used last. TTyImageItem.Master is another matter:
  whoever reads it holds a picture that stays as long as the item. }

interface

uses
  Classes, SysUtils, Graphics, base64, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes, tyControls.ImageCollection, tyControls.Png;

type
  TImageMemoryTest = class(TTestCase)
  private
    FColl: TTyImageCollection;
    function Pic(ASize, AShade: Integer; AHeight: Integer = 0): TBGRABitmap;
    procedure Add(const AName: string; ASize, AShade: Integer; AMaster: Boolean = False);
    function RedOf(const AName: string; ASize: Integer): Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TheOriginalsKeptAreBounded;
    procedure AnOriginalUsedAgainIsNotDecodedAgain;
    procedure TheSizeIsKnownWithoutDecoding;
    procedure OfSeveralMastersTheOneDrawnIsDecoded;
    procedure ADamagedMasterIsPassedOver;
    procedure AndTriedOnlyOnce;
    procedure AnotherFormatIsMeasuredByDecoding;
    procedure LineBreaksDoNotMatter;
    procedure AMasterStaysWhileOthersAreDrawn;
    procedure AnotherPayloadIsAnotherPicture;
    procedure ACopyKnowsWhatItsSourceKnew;
    procedure ItemsThatChangePlacesKeepTheirPictures;
    procedure ClearedItKeepsNothing;
    procedure AnItemOfNoCollectionAnswersToo;
  end;

implementation

function TImageMemoryTest.Pic(ASize, AShade, AHeight: Integer): TBGRABitmap;
begin
  if AHeight = 0 then AHeight := ASize;
  Result := TBGRABitmap.Create(ASize, AHeight, BGRA(AShade, 50, 60, 255));
  { something that takes the PNG more than its header }
  Result.FillEllipseAntialias(ASize / 2, AHeight / 2, ASize / 5, AHeight / 7, BGRA(AShade, 200, 10, 255));
end;

procedure TImageMemoryTest.SetUp;
begin
  FColl := TTyImageCollection.Create(nil);
end;

procedure TImageMemoryTest.TearDown;
begin
  FColl.Free;
end;

procedure TImageMemoryTest.Add(const AName: string; ASize, AShade: Integer; AMaster: Boolean);
var
  bmp: TBGRABitmap;
begin
  bmp := Pic(ASize, AShade);
  try
    if AMaster then FColl.AddMasterBitmap(AName, bmp) else FColl.AddBitmap(AName, bmp);
  finally
    bmp.Free;
  end;
end;

function TImageMemoryTest.RedOf(const AName: string; ASize: Integer): Integer;
var
  bmp: TBGRABitmap;
begin
  bmp := FColl.GetCachedBitmap(AName, ASize);
  if bmp = nil then Result := -1 else Result := bmp.GetPixel(ASize div 2, 0).red;
end;

procedure TImageMemoryTest.TheOriginalsKeptAreBounded;
var
  i: Integer;
begin
  { a megabyte each }
  for i := 1 to 20 do Add('p' + IntToStr(i), 512, i);
  for i := 1 to 20 do
    AssertEquals('drawn', i, RedOf('p' + IntToStr(i), 24));
  AssertTrue(Format('%d KB of originals', [FColl.OriginalsBytes div 1024]),
    FColl.OriginalsBytes <= TyImageOriginalsBytes);
  AssertTrue('some are kept', FColl.OriginalsBytes >= TyImageOriginalsBytes div 2);
  for i := 1 to 20 do
    AssertTrue('and every drawn one', FColl.IsCached('p' + IntToStr(i), 24));
  { the first one again, at another size }
  AssertEquals('decoded again, and drawn', 1, RedOf('p1', 32));
end;

procedure TImageMemoryTest.AnOriginalUsedAgainIsNotDecodedAgain;
var
  was: Integer;
begin
  Add('a', 64, 7);
  was := TyImagePayloadsDecoded;
  RedOf('a', 16);
  RedOf('a', 24);
  RedOf('a', 48);
  AssertEquals('one decode for three sizes', was + 1, TyImagePayloadsDecoded);
end;

procedure TImageMemoryTest.TheSizeIsKnownWithoutDecoding;
var
  bmp: TBGRABitmap;
  was: Integer;
  it: TTyImageItem;
begin
  bmp := Pic(70, 3, 40);
  FColl.AddBitmap('wide', bmp);
  bmp.Free;
  bmp := Pic(30, 3, 90);
  FColl.AddBitmap('tall', bmp);
  bmp.Free;
  was := TyImagePayloadsDecoded;
  it := FColl.Images[0];
  AssertEquals('width', 70, it.MasterWidth);
  AssertEquals('height', 40, it.MasterHeight);
  AssertEquals('the longer edge', 70, it.MasterSize);
  AssertEquals('of a tall one too', 90, FColl.Images[1].MasterSize);
  AssertEquals('in the collection editor', 'wide (70)', it.DisplayName);
  AssertEquals('nothing was decoded', was, TyImagePayloadsDecoded);
  FColl.Images.Add.ImageName := 'empty';
  AssertEquals('an empty one has none', 0, FColl.Images[2].MasterSize);
  AssertEquals('and says so', 'empty (empty)', FColl.Images[2].DisplayName);
end;

procedure TImageMemoryTest.OfSeveralMastersTheOneDrawnIsDecoded;
var
  source: TTyImageCollection;
  i, was: Integer;
begin
  Add('a', 16, 16);
  Add('a', 32, 32, True);
  Add('a', 48, 48, True);
  Add('a', 256, 255, True);
  { as a form file brings them: nothing is known but the payload }
  source := FColl;
  FColl := TTyImageCollection.Create(nil);
  try
    for i := 0 to 3 do
      with FColl.Images.Add do
      begin
        ImageName := 'a';
        PngBase64 := source.Images[i].PngBase64;
      end;
  finally
    source.Free;
  end;
  was := TyImagePayloadsDecoded;
  AssertEquals('the 32 for 24 px', 32, RedOf('a', 24));
  AssertEquals('one decode', was + 1, TyImagePayloadsDecoded);
  AssertEquals('the 48 for 40 px', 48, FColl.PickedMasterSize('a', 40));
  AssertEquals('the largest for more than there is', 255, RedOf('a', 300));
end;

procedure TImageMemoryTest.ADamagedMasterIsPassedOver;
var
  it: TTyImageItem;
begin
  { Its header says 32 px, and the rest of it is missing: the pick must not end there. }
  Add('a', 64, 64);
  Add('a', 32, 32, True);
  it := FColl.Images[1];
  it.PngBase64 := Copy(it.PngBase64, 1, 80);
  AssertEquals('that is what the header says', 32, it.MasterSize);
  AssertEquals('the other master is drawn', 64, RedOf('a', 24));
  AssertEquals('and is what was picked', 64, FColl.PickedMasterSize('a', 24));
  AssertEquals('now it is known to be no picture', 0, it.MasterSize);
  AssertFalse('it is damaged', it.IsDecodable);
  AssertTrue('and not empty', it.PngBase64 <> '');
  AssertTrue('nothing to hand out', it.Master = nil);
  FColl.Images.Delete(0);
  AssertEquals('alone, it draws nothing', 0, FColl.PickedMasterSize('a', 24));
  AssertEquals('a blank square', 0, FColl.GetCachedBitmap('a', 24).GetPixel(12, 12).alpha);
end;

procedure TImageMemoryTest.AndTriedOnlyOnce;
var
  was: Integer;
begin
  Add('a', 32, 32);
  FColl.Images[0].PngBase64 := Copy(FColl.Images[0].PngBase64, 1, 80);
  was := TyImagePayloadsDecoded;
  AssertFalse('damaged', FColl.Images[0].IsDecodable);
  FColl.GetCachedBitmap('a', 16);
  FColl.GetCachedBitmap('a', 24);
  AssertTrue('no master', FColl.Images[0].Master = nil);
  AssertFalse('still', FColl.Images[0].IsDecodable);
  AssertEquals('one try', was + 1, TyImagePayloadsDecoded);
end;

procedure TImageMemoryTest.AnotherFormatIsMeasuredByDecoding;
var
  bmp: TBGRABitmap;
  ms: TMemoryStream;
begin
  { PngBase64 is written by hand here: a BMP decodes as well, and always did. }
  bmp := Pic(20, 9, 12);
  ms := TMemoryStream.Create;
  try
    bmp.SaveToStreamAs(ms, ifBmp);
    with FColl.Images.Add do
    begin
      ImageName := 'bmp';
      PngBase64 := TyToBase64(ms.Memory, ms.Size);
      AssertEquals('width', 20, MasterWidth);
      AssertEquals('height', 12, MasterHeight);
      AssertTrue('decodes', IsDecodable);
    end;
    AssertEquals('and is drawn', 20, FColl.PickedMasterSize('bmp', 16));
  finally
    ms.Free;
    bmp.Free;
  end;
end;

procedure TImageMemoryTest.LineBreaksDoNotMatter;
var
  s, t: string;
  i, w, h: Integer;
begin
  Add('a', 48, 5);
  s := FColl.Images[0].PngBase64;
  t := '';
  for i := 0 to Length(s) div 7 do t := t + LineEnding + ' ' + Copy(s, i * 7 + 1, 7);
  AssertTrue('the header is read', TyPngSizeOfBase64(t, w, h));
  AssertEquals('width', 48, w);
  AssertEquals('height', 48, h);
  FColl.Images[0].PngBase64 := t;
  AssertEquals('and the picture', 5, RedOf('a', 48));
  { the end of the text is the end, whatever stands after it }
  AssertFalse('ended early', TyPngSizeOfBase64(Copy(s, 1, 16) + '=' + Copy(s, 17, 99), w, h));
  AssertFalse('an empty text', TyPngSizeOfBase64('', w, h));
  AssertFalse('a short one', TyPngSizeOfBase64(Copy(s, 1, 30), w, h));
  AssertFalse('no PNG', TyPngSizeOfBase64(StringOfChar('A', 100), w, h));
end;

procedure TImageMemoryTest.AMasterStaysWhileOthersAreDrawn;
var
  m: TBGRABitmap;
  i: Integer;
begin
  { Documented: borrowed, and good as long as the item and its payload. }
  Add('held', 512, 99);
  m := FColl.Images[0].Master;
  for i := 1 to 14 do Add('p' + IntToStr(i), 512, i);
  for i := 1 to 14 do RedOf('p' + IntToStr(i), 24);
  AssertSame('the same one', m, FColl.Images[0].Master);
  { it is the only one of that picture }
  Add('drawn', 512, 98);
  RedOf('drawn', 24);
  for i := FColl.Images.Count - 1 downto 0 do
    if FColl.Images[i].ImageName <> 'held' then FColl.Images[i].Master;
  AssertEquals('those that are read are not kept twice', 0, FColl.OriginalsBytes);
  AssertEquals('with its pixels', 99, m.GetPixel(3, 3).red);
  i := TyImagePayloadsDecoded;
  AssertEquals('and the collection draws from it', 99, RedOf('held', 24));
  AssertEquals('without decoding another', i, TyImagePayloadsDecoded);
end;

procedure TImageMemoryTest.AnotherPayloadIsAnotherPicture;
var
  first, other: string;
begin
  Add('a', 32, 10);
  Add('b', 40, 20);
  first := FColl.Images[0].PngBase64;
  other := FColl.Images[1].PngBase64;
  AssertEquals('the first', 10, RedOf('a', 16));
  FColl.Images[0].PngBase64 := other;
  AssertEquals('not the one that was decoded', 20, RedOf('a', 16));
  FColl.Images[0].PngBase64 := first;
  AssertEquals('the first again', 10, RedOf('a', 16));
  AssertTrue('read by somebody', FColl.Images[0].Master <> nil);
  FColl.Images[0].PngBase64 := other;
  AssertEquals('the other one', 20, RedOf('a', 16));
  AssertEquals('of its size', 40, FColl.Images[0].MasterSize);
  AssertEquals('for a reader too', 20, FColl.Images[0].Master.GetPixel(2, 2).red);
  FColl.Images[0].PngBase64 := '';
  AssertEquals('no size', 0, FColl.Images[0].MasterSize);
  AssertTrue('no picture', FColl.Images[0].Master = nil);
end;

procedure TImageMemoryTest.ACopyKnowsWhatItsSourceKnew;
var
  other: TTyImageCollection;
  was: Integer;
begin
  { What the collection editor does on opening and on OK. }
  Add('a', 32, 10);
  Add('bad', 32, 11);
  FColl.Images[1].PngBase64 := Copy(FColl.Images[1].PngBase64, 1, 80);
  FColl.Images[0].IsDecodable;
  FColl.Images[1].IsDecodable;
  other := TTyImageCollection.Create(nil);
  try
    was := TyImagePayloadsDecoded;
    other.Images.Assign(FColl.Images);
    AssertTrue('good', other.Images[0].IsDecodable);
    AssertFalse('bad', other.Images[1].IsDecodable);
    AssertEquals('its size', 32, other.Images[0].MasterSize);
    AssertEquals('no size', 0, other.Images[1].MasterSize);
    AssertEquals('all of that without a decode', was, TyImagePayloadsDecoded);
    AssertEquals('and it draws', 10, other.GetCachedBitmap('a', 16).GetPixel(8, 0).red);
  finally
    other.Free;
  end;
end;

procedure TImageMemoryTest.ItemsThatChangePlacesKeepTheirPictures;
var
  other: TTyImageCollection;
begin
  other := TTyImageCollection.Create(nil);
  try
    Add('a', 32, 10);
    Add('b', 32, 20);
    AssertEquals('a', 10, RedOf('a', 16));
    AssertEquals('b', 20, RedOf('b', 16));
    FColl.Images[1].Index := 0;
    AssertEquals('b, first now', 20, RedOf('b', 20));
    AssertEquals('a, second', 10, RedOf('a', 20));
    { a deleted item takes its original along }
    FColl.Images.Delete(0);
    Add('c', 32, 30);
    AssertEquals('c', 30, RedOf('c', 16));
    AssertEquals('a still', 10, RedOf('a', 24));
    { and one that moves away is known by another number there }
    FColl.Images[0].Collection := other.Images;
    AssertEquals('a, in the other collection', 10, other.GetCachedBitmap('a', 16).GetPixel(8, 0).red);
    AssertEquals('c alone here', 30, RedOf('c', 20));
    AssertTrue('nothing of a is left', FColl.OriginalsBytes < 2 * 32 * 32 * 4);
  finally
    other.Free;
  end;
end;

procedure TImageMemoryTest.ClearedItKeepsNothing;
begin
  Add('a', 256, 10);
  RedOf('a', 16);
  AssertTrue('one original', FColl.OriginalsBytes > 0);
  FColl.Clear;
  AssertEquals('none', 0, FColl.OriginalsBytes);
end;

procedure TImageMemoryTest.AnItemOfNoCollectionAnswersToo;
var
  it: TTyImageItem;
  bmp: TBGRABitmap;
begin
  it := TTyImageItem.Create(nil);
  bmp := Pic(24, 77);
  try
    it.SetBitmap(bmp);
    AssertEquals('its size', 24, it.MasterSize);
    AssertTrue('it decodes', it.IsDecodable);
    AssertEquals('its picture', 77, it.Master.GetPixel(1, 1).red);
  finally
    bmp.Free;
    it.Free;
  end;
end;

initialization
  RegisterTest(TImageMemoryTest);
end.
