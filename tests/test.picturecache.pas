unit test.picturecache;
{$mode objfpc}{$H+}

{ TTyPictureCache (#681): the store an image collection and an image list keep their rendered
  pictures in. What it holds is bounded in number and in memory, the picture used longest ago goes
  first, and neither finding nor dropping one costs more when there are more of them. }

interface

uses
  Classes, SysUtils, Graphics, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes, tyControls.Types, tyControls.PictureCache;

type
  TPictureCacheTest = class(TTestCase)
  private
    FCache: TTyPictureCache;
    { A picture ASize wide whose pixels say which one it is. }
    function Pic(ASize, AMark: Integer): TBGRABitmap;
    function MarkOf(ABmp: TBGRABitmap): Integer;
    procedure Put(AMark: Integer; ASize: Integer = 4);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure WhatIsAddedIsFound;
    procedure EveryPartOfTheKeyCounts;
    procedure TheSameKeyIsReplaced;
    procedure TheOneUsedLongestAgoGoesFirst;
    procedure AskingWhetherItIsThereIsNoUse;
    procedure TheMemoryIsABoundToo;
    procedure ALoneLargePictureIsHandedOut;
    procedure LoweringABoundDropsAtOnce;
    procedure ClearedItStartsAgain;
    procedure FindingOneDoesNotTakeLongerWithMoreOfThem;
    procedure DroppingOneDoesNotTakeLongerWithMoreOfThem;
    procedure ManyRandomStepsKeepTheOrder;
    procedure AllThePicturesOfANameGoTogether;
    procedure AlsoAfterManyRandomSteps;
    procedure AKeptPictureHasTheSamePixels;
    procedure AKeptPictureDrawsAndGivesItsBitmap;
  end;

implementation

uses
  tyControls.PlatformWS;

procedure TPictureCacheTest.SetUp;
begin
  FCache := TTyPictureCache.Create;
end;

procedure TPictureCacheTest.TearDown;
begin
  FreeAndNil(FCache);
end;

function TPictureCacheTest.Pic(ASize, AMark: Integer): TBGRABitmap;
begin
  Result := TBGRABitmap.Create(ASize, ASize,
    BGRA(AMark and $FF, (AMark shr 8) and $FF, (AMark shr 16) and $FF, 255));
end;

function TPictureCacheTest.MarkOf(ABmp: TBGRABitmap): Integer;
var
  px: TBGRAPixel;
begin
  if ABmp = nil then Exit(-1);
  px := ABmp.GetPixel(ABmp.Width - 1, 0);
  Result := px.red or (px.green shl 8) or (px.blue shl 16);
end;

procedure TPictureCacheTest.Put(AMark: Integer; ASize: Integer);
begin
  FCache.Add(Pic(ASize, AMark), 'p' + IntToStr(AMark), ASize);
end;

procedure TPictureCacheTest.WhatIsAddedIsFound;
var
  got: TBGRABitmap;
begin
  AssertTrue('nothing there', FCache.Find('p7', 4) = nil);
  got := FCache.Add(Pic(4, 7), 'p7', 4);
  AssertEquals('the picture comes back', 7, MarkOf(got));
  AssertSame('and is what is found', got, FCache.Find('p7', 4));
  AssertEquals('one', 1, FCache.Count);
  AssertEquals('its pixels and its place', 4 * 4 * 4 + TyPictureCacheOverhead, FCache.Bytes);
end;

procedure TPictureCacheTest.EveryPartOfTheKeyCounts;
begin
  FCache.Add(Pic(4, 1), 'a', 16, 1, 5);
  FCache.Add(Pic(4, 2), 'A', 16, 1, 5);
  FCache.Add(Pic(4, 3), 'a', 17, 1, 5);
  FCache.Add(Pic(4, 4), 'a', 16, 2, 5);
  FCache.Add(Pic(4, 5), 'a', 16, 1, 6);
  AssertEquals('five pictures', 5, FCache.Count);
  AssertEquals('the first', 1, MarkOf(FCache.Find('a', 16, 1, 5)));
  AssertEquals('another name: they are case-sensitive', 2, MarkOf(FCache.Find('A', 16, 1, 5)));
  AssertEquals('another size', 3, MarkOf(FCache.Find('a', 17, 1, 5)));
  AssertEquals('another source', 4, MarkOf(FCache.Find('a', 16, 2, 5)));
  AssertEquals('another colour', 5, MarkOf(FCache.Find('a', 16, 1, 6)));
  AssertTrue('and what was never added is not there', FCache.Find('a', 16, 2, 6) = nil);
end;

procedure TPictureCacheTest.TheSameKeyIsReplaced;
begin
  FCache.Add(Pic(4, 1), 'a', 16);
  FCache.Add(Pic(8, 2), 'a', 16);
  AssertEquals('still one', 1, FCache.Count);
  AssertEquals('the new one', 2, MarkOf(FCache.Find('a', 16)));
  AssertEquals('and its memory alone', 8 * 8 * 4 + TyPictureCacheOverhead, FCache.Bytes);
end;

procedure TPictureCacheTest.TheOneUsedLongestAgoGoesFirst;
begin
  FCache.MaxCount := 3;
  Put(1);
  Put(2);
  Put(3);
  FCache.Find('p1', 4);
  Put(4);
  AssertEquals('three', 3, FCache.Count);
  AssertTrue('1 was used again', FCache.Holds('p1', 4));
  AssertFalse('2 went', FCache.Holds('p2', 4));
  AssertTrue('3 is younger', FCache.Holds('p3', 4));
  AssertTrue('4 has just come', FCache.Holds('p4', 4));
end;

procedure TPictureCacheTest.AskingWhetherItIsThereIsNoUse;
begin
  FCache.MaxCount := 2;
  Put(1);
  Put(2);
  FCache.Holds('p1', 4);
  Put(3);
  AssertFalse('1 is the oldest all the same', FCache.Holds('p1', 4));
end;

procedure TPictureCacheTest.TheMemoryIsABoundToo;
var
  i: Integer;
  one: Int64;
begin
  one := 32 * 32 * 4 + TyPictureCacheOverhead;
  FCache.MaxBytes := 5 * one;
  for i := 1 to 20 do Put(i, 32);
  AssertEquals('five fit', 5, FCache.Count);
  AssertEquals('and that is what they take', 5 * one, FCache.Bytes);
  AssertTrue('the last one', FCache.Holds('p20', 32));
  AssertFalse('not the one that no longer fits', FCache.Holds('p15', 32));
  { small ones: more of them in the same memory }
  for i := 1 to 60 do Put(100 + i, 1);
  AssertTrue(Format('%d small ones', [FCache.Count]), FCache.Count > 20);
  AssertTrue('never more than the bound', FCache.Bytes <= FCache.MaxBytes);
end;

procedure TPictureCacheTest.ALoneLargePictureIsHandedOut;
var
  got: TBGRABitmap;
begin
  { Larger than all the cache may hold: it is still what the caller asked for, until the next
    call. }
  FCache.MaxBytes := 10000;
  Put(1);
  got := FCache.Add(Pic(100, 9), 'big', 100);
  AssertEquals('the picture', 9, MarkOf(got));
  AssertEquals('it alone', 1, FCache.Count);
  Put(2);
  AssertFalse('gone with the next one', FCache.Holds('big', 100));
  AssertTrue('which is there', FCache.Holds('p2', 4));
end;

procedure TPictureCacheTest.LoweringABoundDropsAtOnce;
var
  i: Integer;
begin
  for i := 1 to 10 do Put(i);
  FCache.MaxCount := 4;
  AssertEquals('by number', 4, FCache.Count);
  AssertTrue('the young ones stay', FCache.Holds('p7', 4) and FCache.Holds('p10', 4));
  FCache.MaxBytes := 2 * (4 * 4 * 4 + TyPictureCacheOverhead);
  AssertEquals('by memory', 2, FCache.Count);
  FCache.MaxCount := 0;
  AssertEquals('never none: the one handed out last is borrowed', 1, FCache.Count);
end;

procedure TPictureCacheTest.ClearedItStartsAgain;
begin
  Put(1);
  Put(2);
  FCache.Clear;
  AssertEquals('empty', 0, FCache.Count);
  AssertEquals('no memory', 0, FCache.Bytes);
  AssertTrue('nothing found', FCache.Find('p1', 4) = nil);
  Put(3);
  AssertEquals('and it takes pictures again', 3, MarkOf(FCache.Find('p3', 4)));
end;

procedure TPictureCacheTest.FindingOneDoesNotTakeLongerWithMoreOfThem;
var
  i: Integer;
  steps: Int64;
begin
  for i := 1 to 4000 do Put(i, 1);
  steps := TyPictureCacheSteps;
  for i := 1 to 4000 do
    AssertEquals('found', i, MarkOf(FCache.Find('p' + IntToStr(i), 1)));
  steps := TyPictureCacheSteps - steps;
  AssertTrue(Format('%d entries looked at for 4000 lookups', [steps]), steps < 4000 * 3);
end;

procedure TPictureCacheTest.DroppingOneDoesNotTakeLongerWithMoreOfThem;
var
  i: Integer;
  steps: Int64;
begin
  FCache.MaxCount := 4000;
  for i := 1 to 4000 do Put(i, 1);
  steps := TyPictureCacheSteps;
  for i := 4001 to 8000 do Put(i, 1);
  steps := TyPictureCacheSteps - steps;
  AssertEquals('as many as allowed', 4000, FCache.Count);
  AssertFalse('an old one is gone', FCache.Holds('p4000', 1));
  AssertTrue(Format('%d entries looked at to replace 4000', [steps]), steps < 4000 * 5);
end;

procedure TPictureCacheTest.ManyRandomStepsKeepTheOrder;
var
  model: TStringList;   { the names, the one used longest ago first }
  step, mark, i: Integer;
  nm: string;
begin
  { Against a list kept by hand: the same names are there, and the same ones went. }
  RandSeed := 681;
  FCache.MaxCount := 50;
  model := TStringList.Create;
  try
    for step := 1 to 6000 do
    begin
      mark := Random(120);
      nm := 'p' + IntToStr(mark);
      i := model.IndexOf(nm);
      if FCache.Find(nm, 4) = nil then
      begin
        AssertEquals('step ' + IntToStr(step) + ': ' + nm + ' is not there', -1, i);
        Put(mark);
        if model.Count = 50 then model.Delete(0);
      end
      else
      begin
        AssertTrue('step ' + IntToStr(step) + ': ' + nm + ' is there', i >= 0);
        AssertEquals('and is itself', mark, MarkOf(FCache.Find(nm, 4)));
        model.Delete(i);
      end;
      model.Add(nm);
      if Random(500) = 0 then
      begin
        FCache.Clear;
        model.Clear;
      end;
    end;
    AssertEquals('as many', model.Count, FCache.Count);
  finally
    model.Free;
  end;
end;

procedure TPictureCacheTest.AllThePicturesOfANameGoTogether;
var
  i: Integer;
begin
  for i := 1 to 5 do
  begin
    FCache.Add(Pic(4, i), 'a', i);
    FCache.Add(Pic(4, 10 + i), 'b', i);
  end;
  FCache.DropName('nobody');
  AssertEquals('ten', 10, FCache.Count);
  FCache.DropName('a');
  AssertEquals('five left', 5, FCache.Count);
  AssertEquals('and their memory', 5 * (4 * 4 * 4 + TyPictureCacheOverhead), FCache.Bytes);
  for i := 1 to 5 do
  begin
    AssertFalse('a of size ' + IntToStr(i), FCache.Holds('a', i));
    AssertEquals('b of size ' + IntToStr(i), 10 + i, MarkOf(FCache.Find('b', i)));
  end;
  FCache.DropName('a');
  AssertEquals('there is none any more', 5, FCache.Count);
  FCache.Add(Pic(4, 7), 'a', 3);
  FCache.DropName('b');
  AssertEquals('one a', 1, FCache.Count);
  AssertEquals('is found', 7, MarkOf(FCache.Find('a', 3)));
end;

procedure TPictureCacheTest.AlsoAfterManyRandomSteps;
var
  model: TStringList;   { 'name size', the one used longest ago first }
  step, i, sz: Integer;
  nm, key: string;
begin
  { Pictures come, are pushed out by others and are dropped by name, in any order: the chains of
    the names must hold. }
  RandSeed := 6820;
  FCache.MaxCount := 24;
  model := TStringList.Create;
  try
    for step := 1 to 6000 do
    begin
      nm := Chr(Ord('a') + Random(8));
      sz := 1 + Random(6);
      key := nm + ' ' + IntToStr(sz);
      if Random(9) = 0 then
      begin
        FCache.DropName(nm);
        for i := model.Count - 1 downto 0 do
          if model[i][1] = nm then model.Delete(i);
      end
      else
      begin
        FCache.Add(Pic(2, Ord(nm[1]) * 10 + sz), nm, sz);
        i := model.IndexOf(key);
        if i >= 0 then model.Delete(i);
        if model.Count = 24 then model.Delete(0);
        model.Add(key);
      end;
      AssertEquals('step ' + IntToStr(step), model.Count, FCache.Count);
      for i := 0 to model.Count - 1 do
        AssertTrue(Format('step %d: %s is there', [step, model[i]]),
          FCache.Holds(model[i][1], StrToInt(Copy(model[i], 3, 2))));
    end;
  finally
    model.Free;
  end;
end;

procedure TPictureCacheTest.AKeptPictureHasTheSamePixels;
var
  src, copy, kept: TBGRABitmap;
  x, y: Integer;
begin
  src := TBGRABitmap.Create(7, 5);
  for y := 0 to 4 do
    for x := 0 to 6 do
      src.SetPixel(x, y, BGRA(x * 30, y * 50, 200 - x * 9, (x * y * 11) and $FF));
  copy := src.Duplicate as TBGRABitmap;
  try
    kept := FCache.Add(src, 'x', 7);
    AssertEquals('width', 7, kept.Width);
    AssertEquals('height', 5, kept.Height);
    for y := 0 to 4 do
      for x := 0 to 6 do
        AssertTrue(Format('pixel %d,%d', [x, y]), kept.GetPixel(x, y) = copy.GetPixel(x, y));
  finally
    copy.Free;
  end;
end;

procedure TPictureCacheTest.AKeptPictureDrawsAndGivesItsBitmap;
var
  kept, dup: TBGRABitmap;
  target: TBitmap;
  shown: TBGRABitmap;

  { What the target shows in its middle, as $RRGGBB. }
  function Middle: Integer;
  begin
    shown := TBGRABitmap.Create(target);
    try
      Result := shown.GetPixel(4, 4).red shl 16 or shown.GetPixel(4, 4).green shl 8
        or shown.GetPixel(4, 4).blue;
    finally
      shown.Free;
    end;
  end;

begin
  { Nothing about it is special to whoever borrows it: it goes to a canvas, it can be copied, and
    it has a TBitmap for code that wants one. }
  kept := FCache.Add(TBGRABitmap.Create(8, 8, BGRA(200, 100, 50, 255)), 'x', 8);
  target := TBitmap.Create;
  try
    target.PixelFormat := pf32bit;
    target.SetSize(8, 8);
    target.Canvas.Brush.Color := clBlack;
    target.Canvas.FillRect(0, 0, 8, 8);
    TyDrawBitmap(target.Canvas, kept, 0, 0, False);
    AssertEquals('drawn as the library draws it', $C86432, Middle);
    target.Canvas.FillRect(0, 0, 8, 8);
    dup := kept.Duplicate as TBGRABitmap;
    try
      dup.Draw(target.Canvas, 0, 0, False);
      AssertEquals('a copy, drawn by BGRA', $C86432, Middle);
    finally
      dup.Free;
    end;
    target.Canvas.FillRect(0, 0, 8, 8);
    AssertEquals('its TBitmap', 8, kept.Bitmap.Width);
    target.Canvas.Draw(0, 0, kept.Bitmap);
    AssertEquals('has the pixels', $C86432, Middle);
    AssertTrue('and the picture still does', kept.GetPixel(3, 3) = BGRA(200, 100, 50, 255));
  finally
    target.Free;
  end;
end;

initialization
  RegisterTest(TPictureCacheTest);
end.
