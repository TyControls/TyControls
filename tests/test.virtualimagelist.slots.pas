unit test.virtualimagelist.slots;
{$mode objfpc}{$H+}

{ The baked slots of a TTyVirtualImageList after a change (#682): the icons the change reaches are
  rendered, the others are taken over, and what LCL's own controls read is what a list filled from
  nothing would hold -- in order, in number and in every width -- when they are told, which is
  once. }

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, GraphType, ImgList, WSReferences,
  fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.IconFont, tyControls.ImageCollection;

type
  TImageListSlotsTest = class(TTestCase)
  private
    FColl: TTyImageCollection;
    FFont: TTyIconFont;
    FList: TTyVirtualImageList;
    FLink: TChangeLink;
    FTold, FHeard, FHandlesGone: Integer;
    FCheckWhenTold: Boolean;
    FNameToAdd: string;
    FNamesToPut: Integer;
    function Picture(AShade: Integer; ASize: Integer = 24): TBGRABitmap;
    procedure AddImage(const AName: string; AShade: Integer; ASize: Integer = 24);
    procedure FillWithImages(ACount: Integer);
    procedure FillWithGlyphs(ACount: Integer);
    procedure LinkFired(Sender: TObject);
    procedure HandleGone(Sender: TCustomImageList; AWidth: Integer; AHandle: TLCLHandle);
    procedure ListHeard(Sender: TObject);
    { A list made now, with FList's names and settings. The caller frees it. }
    function FreshList: TTyVirtualImageList;
    { FList's slots AWidth wide are those of a fresh list. }
    procedure CheckSlots(const AWhere: string; const AWidths: array of Integer);
    procedure CheckRenders(const AWhere: string; ARenders, ARebuilds: Integer);
  private
    FRenders, FRebuilds: Integer;
    { What follows is one change: count from here. }
    procedure Before;
    { One change done: AWant icons rendered, the list not rebuilt, the consumers told once, the
      slots right. }
    procedure After(const AWhat: string; AWant: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure OneImageOfManyIsOneRender;
    procedure OneNameOfManyIsOneRender;
    procedure AutoFillFollowsWithoutRendering;
    procedure OneGlyphOfManyIsOneRender;
    procedure AnotherFamilyRendersTheGlyphsAlone;
    procedure AnImageUnderAGlyphsName;
    procedure HalfOfTheListIsARebuild;
    procedure AWidthAskedForBeforeKeepsItsSlots;
    procedure ABracketIsToldOnceWithEverySlotInPlace;
    procedure AHandlerThatAddsANameIsHeard;
    procedure AClearedListIsRebuilt;
    procedure ANativeListIsMadeAgain;
    procedure ASortOfTiedMastersIsSeen;
    procedure RandomChangesEndInAFreshList;
    { #688: the slots are put together at once }
    procedure AFillGoesInInOnePiece;
    procedure ItIsWhatLCLWouldHaveStored;
    procedure AlsoReadFromAForm;
    procedure WithMoreThanOneSizeOrAHandleItGoesOneByOne;
    { what our own controls draw from }
    procedure TheOtherImagesStayCached;
    procedure TheOtherGlyphsStayCached;
    procedure ARemappedGlyphIsAnotherPicture;
    procedure DisabledAndTintedPicturesFollowTheirImage;
    procedure ADescendantsWordDropsEveryRender;
  end;

implementation

uses
  Forms;

var
  WidgetSetReady: Boolean = False;

procedure NeedWidgetSet;
begin
  if WidgetSetReady then Exit;
  Forms.Application.Initialize;
  WidgetSetReady := True;
end;

type
  { A collection that says "something changed" and not what. }
  TVagueCollection = class(TTyImageCollection)
  public
    procedure SaySo;
  end;

procedure TVagueCollection.SaySo;
begin
  Changed;
end;

function PixelsOf(ARes: TCustomImageListResolution; AIndex: Integer): string;
var
  raw: TRawImage;
begin
  ARes.GetRawImage(AIndex, raw);
  SetString(Result, PChar(raw.Data), raw.DataSize);
end;

procedure TImageListSlotsTest.SetUp;
begin
  NeedWidgetSet;
  FColl := TTyImageCollection.Create(nil);
  FFont := TTyIconFont.Create(nil);
  FFont.FontFamily := 'Arial';
  FList := TTyVirtualImageList.Create(nil);
  FList.Collection := FColl;
  FList.IconFont := FFont;
  FLink := TChangeLink.Create;
  FLink.OnChange := @LinkFired;
  FLink.OnDestroyResolutionHandle := @HandleGone;
  FList.RegisterChanges(FLink);
  FList.AddHandlerOnChange(@ListHeard);
  FCheckWhenTold := False;
  FNameToAdd := '';
  FNamesToPut := 0;
  FTold := 0;
  FHeard := 0;
  FHandlesGone := 0;
end;

procedure TImageListSlotsTest.TearDown;
begin
  FList.Free;
  FLink.Free;
  FFont.Free;
  FColl.Free;
end;

function TImageListSlotsTest.Picture(AShade, ASize: Integer): TBGRABitmap;
var
  i: Integer;
begin
  { Different in every pixel that matters: a flat colour would hide a slot scaled from another. }
  Result := TBGRABitmap.Create(ASize, ASize, BGRA(AShade * 37 and $FF, AShade * 91 and $FF, 90, 255));
  for i := 0 to ASize - 1 do
  begin
    Result.SetPixel(i, i, BGRA(255, AShade and $FF, 0, 255));
    Result.SetPixel(i, (i * 3 + AShade) mod ASize, BGRA(0, 0, AShade * 7 and $FF, 160));
  end;
end;

procedure TImageListSlotsTest.AddImage(const AName: string; AShade, ASize: Integer);
var
  bmp: TBGRABitmap;
begin
  bmp := Picture(AShade, ASize);
  try
    FColl.AddBitmap(AName, bmp);
  finally
    bmp.Free;
  end;
end;

procedure TImageListSlotsTest.FillWithImages(ACount: Integer);
var
  i: Integer;
begin
  FColl.BeginUpdate;
  for i := 0 to ACount - 1 do AddImage('i' + IntToStr(i), i);
  FColl.EndUpdate;
end;

procedure TImageListSlotsTest.FillWithGlyphs(ACount: Integer);
var
  i: Integer;
begin
  FFont.Glyphs.BeginUpdate;
  for i := 0 to ACount - 1 do FFont.Glyphs.Add('g' + IntToStr(i) + '=' + IntToHex(Ord('A') + i, 4));
  FFont.Glyphs.EndUpdate;
  FList.Names.BeginUpdate;
  for i := 0 to ACount - 1 do FList.Names.Add('g' + IntToStr(i));
  FList.Names.EndUpdate;
end;

procedure TImageListSlotsTest.HandleGone(Sender: TCustomImageList; AWidth: Integer;
  AHandle: TLCLHandle);
begin
  Inc(FHandlesGone);
end;

procedure TImageListSlotsTest.ListHeard(Sender: TObject);
begin
  Inc(FHeard);
end;

procedure TImageListSlotsTest.LinkFired(Sender: TObject);
var
  nm: string;
begin
  Inc(FTold);
  if FNamesToPut > 0 then
  begin
    Dec(FNamesToPut);
    FList.Names[FNamesToPut] := 'i' + IntToStr(17 + FNamesToPut);
  end;
  if FNameToAdd <> '' then
  begin
    nm := FNameToAdd;
    FNameToAdd := '';
    FList.Names.Add(nm);
  end;
  if FCheckWhenTold then CheckSlots('when told', [16]);
end;

function TImageListSlotsTest.FreshList: TTyVirtualImageList;
begin
  Result := TTyVirtualImageList.Create(nil);
  Result.DefaultSize := FList.DefaultSize;
  Result.TintImages := FList.TintImages;
  Result.Collection := FList.Collection;
  Result.IconFont := FList.IconFont;
  Result.Names.Assign(FList.Names);
end;

procedure TImageListSlotsTest.CheckSlots(const AWhere: string; const AWidths: array of Integer);
var
  fresh: TTyVirtualImageList;
  mine, theirs: TCustomImageListResolution;
  i, w: Integer;
begin
  fresh := FreshList;
  try
    AssertEquals(AWhere + ': the count', FList.Names.Count, FList.Count);
    for w in AWidths do
    begin
      mine := FList.Resolution[w];
      theirs := fresh.Resolution[w];
      AssertEquals(Format('%s: the count at %d px', [AWhere, w]), theirs.Count, mine.Count);
      AssertEquals(AWhere + ': square', theirs.Height, mine.Height);
      for i := 0 to fresh.Names.Count - 1 do
        if PixelsOf(mine, i) <> PixelsOf(theirs, i) then
          Fail(Format('%s: slot %d (%s) at %d px is not that of a fresh list', [AWhere, i, fresh.Names[i], w]));
    end;
  finally
    fresh.Free;
  end;
end;

procedure TImageListSlotsTest.CheckRenders(const AWhere: string; ARenders, ARebuilds: Integer);
begin
  AssertEquals(AWhere + ': icons rendered', ARenders, FList.SlotsRendered - FRenders);
  AssertEquals(AWhere + ': rebuilds', ARebuilds, FList.FillCount - FRebuilds);
end;

procedure TImageListSlotsTest.Before;
begin
  FRenders := FList.SlotsRendered;
  FRebuilds := FList.FillCount;
  FTold := 0;
  FHeard := 0;
end;

procedure TImageListSlotsTest.After(const AWhat: string; AWant: Integer);
begin
  CheckRenders(AWhat, AWant, 0);
  AssertEquals(AWhat + ': LCL''s consumers told', 1, FTold);
  AssertEquals(AWhat + ': ours told', 1, FHeard);
  CheckSlots(AWhat, [16]);
end;

procedure TImageListSlotsTest.OneImageOfManyIsOneRender;
var
  i: Integer;
  it: TTyImageItem;
  bmp: TBGRABitmap;
begin
  FillWithImages(30);
  for i := 0 to 29 do FList.Names.Add('i' + IntToStr(29 - i));
  Before;
  AddImage('i12', 200);
  After('replaced', 1);
  Before;
  bmp := Picture(201);
  FColl.Images[7].SetBitmap(bmp);
  bmp.Free;
  After('new pixels', 1);
  Before;
  FColl.Images[3].ImageName := 'other';
  After('renamed: a blank slot', 1);
  Before;
  FColl.Images[3].ImageName := 'i3';
  After('and back', 1);
  Before;
  FColl.Images.Delete(20);
  After('deleted: a blank slot', 1);
  Before;
  bmp := Picture(202, 48);
  FColl.AddMasterBitmap('i5', bmp);
  bmp.Free;
  After('another resolution', 1);
  Before;
  it := FColl.Images[2];
  it.Index := 9;
  After('moved: it may draw another master', 1);
  Before;
  AddImage('nobody''s', 1);
  CheckRenders('an image the list does not show', 0, 0);
  AssertEquals('of which nobody is told', 0, FTold + FHeard);
end;

procedure TImageListSlotsTest.OneNameOfManyIsOneRender;
var
  i: Integer;
begin
  FillWithImages(30);
  FList.Names.BeginUpdate;
  for i := 0 to 19 do FList.Names.Add('i' + IntToStr(i));
  FList.Names.EndUpdate;
  Before;
  FList.Names.Insert(0, 'i25');
  After('inserted', 1);
  Before;
  FList.Names.Delete(0);
  After('deleted', 0);
  Before;
  FList.Names[8] := 'i26';
  After('changed', 1);
  Before;
  FList.Names.Exchange(2, 17);
  After('exchanged', 0);
  Before;
  FList.Names.Move(3, 11);
  After('moved', 0);
  Before;
  FList.Names.Insert(5, 'i0');
  After('a second one of a name that is there', 0);
  Before;
  TStringList(FList.Names).Sort;
  After('sorted', 0);
  Before;
  FList.Names[4] := 'no such image';
  After('blank', 1);
  Before;
  FList.Names.Delete(FList.Names.Count - 1);
  After('the last one deleted', 0);
  Before;
  FList.Names.Add('i27');
  After('added', 1);
end;

procedure TImageListSlotsTest.AutoFillFollowsWithoutRendering;
begin
  FillWithImages(30);
  FList.AutoFill := True;
  Before;
  FColl.Images.Delete(0);
  After('the first image deleted', 0);
  Before;
  FColl.Images[4].ImageName := 'renamed';
  After('renamed: known by another name, it is rendered', 1);
  Before;
  FColl.Images[20].Index := 2;
  After('moved', 1);
  Before;
  FColl.BeginUpdate;
  FColl.Images.Delete(3);
  FColl.Images.Delete(8);
  FColl.Images.Delete(8);
  FColl.EndUpdate;
  After('three deleted in a bracket', 0);
  Before;
  AddImage('i9', 77);
  After('replaced', 1);
  Before;
  AddImage('the last', 78);
  After('added', 1);
end;

procedure TImageListSlotsTest.OneGlyphOfManyIsOneRender;
begin
  FillWithGlyphs(20);
  FList.Names.Add('late');
  Before;
  FFont.MapGlyph('g7', Ord('q'));
  After('mapped to another codepoint', 1);
  Before;
  FFont.MapGlyph('late', Ord('w'));
  After('mapped for the first time', 1);
  Before;
  FFont.Glyphs[3] := 'g3=0078';
  After('a line of Glyphs edited', 1);
  Before;
  FFont.Glyphs[5] := 'g5=nothing';
  After('and spoiled', 1);
  Before;
  FFont.Glyphs.Delete(9);
  After('deleted', 1);
  Before;
  TCustomImageList(FList).Reference[16];
  FHandlesGone := 0;
  FFont.MapGlyph('nobody''s', Ord('z'));
  After('a glyph the list does not show: told, for a disabled pair may be it', 0);
  AssertEquals('but the system''s list need not go for that', 0, FHandlesGone);
  Before;
  FFont.Glyphs.Exchange(0, 1);
  After('the lines in another order', 0);
end;

procedure TImageListSlotsTest.AnotherFamilyRendersTheGlyphsAlone;
var
  i: Integer;
begin
  FillWithImages(20);
  FillWithGlyphs(5);
  FList.Names.BeginUpdate;
  for i := 0 to 19 do FList.Names.Add('i' + IntToStr(i));
  FList.Names.Add('nothing');
  FList.Names.EndUpdate;
  Before;
  FFont.FontFamily := 'Times New Roman';
  After('five glyphs, twenty images and a blank', 5);
end;

procedure TImageListSlotsTest.AnImageUnderAGlyphsName;
begin
  { The collection is asked first, whatever the font has. }
  FillWithGlyphs(10);
  Before;
  AddImage('g4', 5);
  After('the image takes the glyph''s place', 1);
  Before;
  FFont.MapGlyph('g4', Ord('#'));
  After('and the font has no say in it', 0);
  FList.Refill;
  Before;
  FFont.MapGlyph('g4', Ord('+'));
  After('nor after a fill', 0);
  Before;
  FColl.Images.Delete(0);
  After('until the image goes', 1);
end;

procedure TImageListSlotsTest.HalfOfTheListIsARebuild;
var
  i: Integer;
begin
  FillWithImages(20);
  for i := 0 to 9 do FList.Names.Add('i' + IntToStr(i));
  Before;
  FList.Names.BeginUpdate;
  for i := 0 to 3 do FList.Names[i] := 'i' + IntToStr(10 + i);
  FList.Names.EndUpdate;
  After('four of ten', 4);
  Before;
  FList.Names.BeginUpdate;
  for i := 0 to 4 do FList.Names[i] := 'i' + IntToStr(15 + i);
  FList.Names.EndUpdate;
  CheckRenders('five of ten', 10, 1);
  AssertEquals('told once', 1, FTold);
  CheckSlots('five of ten', [16]);
end;

procedure TImageListSlotsTest.AWidthAskedForBeforeKeepsItsSlots;
var
  i: Integer;
  asLcl: TCustomImageList;
begin
  FillWithImages(12);
  for i := 0 to 11 do FList.Names.Add('i' + IntToStr(i));
  asLcl := FList;
  asLcl.ResolutionForPPI[16, 192, 1];    // 32 px
  FList.Resolution[20];
  Before;
  AddImage('i3', 99);
  FList.Names.Insert(0, 'i7');
  FList.Names.Delete(5);
  CheckRenders('the base size alone', 1, 0);
  AssertEquals('three widths still', 3, FList.ResolutionCount);
  Before;
  asLcl.ResolutionForPPI[16, 192, 1];
  CheckRenders('asked again: the one that changed', 1, 0);
  CheckSlots('all of them', [16, 20, 32]);
  { Whoever reads a width without asking for it gets something at least: the base size, stretched. }
  AddImage('i8', 98);
  AssertTrue('not blank', PixelsOf(asLcl.Resolution[32], FList.IndexOf('i8')) <>
    StringOfChar(#0, 32 * 32 * 4));
  AssertEquals('of its size', 32 * 32 * 4, Length(PixelsOf(asLcl.Resolution[32], 0)));
end;

procedure TImageListSlotsTest.ABracketIsToldOnceWithEverySlotInPlace;
begin
  FillWithImages(20);
  FList.AutoFill := True;
  FCheckWhenTold := True;
  Before;
  FColl.BeginUpdate;
  AddImage('i3', 91);
  FColl.Images.Delete(0);
  FColl.Images[7].ImageName := 'renamed';
  AddImage('new', 92);
  AssertEquals('nobody is told inside', 0, FTold + FHeard);
  FColl.EndUpdate;
  After('replaced, deleted, renamed, added', 3);
end;

procedure TImageListSlotsTest.AHandlerThatAddsANameIsHeard;
var
  i: Integer;
begin
  { A consumer changes the names while it is being told. }
  FillWithImages(20);
  for i := 0 to 9 do FList.Names.Add('i' + IntToStr(i));
  FNameToAdd := 'i15';
  FList.Names[2] := 'i14';
  AssertEquals('its name is there', 'i15', FList.Names[10]);
  CheckSlots('one slot for it', [16]);
  FNameToAdd := 'i16';
  AddImage('i4', 97);
  AssertEquals('its name is there', 'i16', FList.Names[11]);
  CheckSlots('one slot for that too', [16]);
  { From a rebuild, a handler's change is made up for afterwards, and by itself. }
  FNamesToPut := 1;
  Before;
  FList.Refill;
  CheckRenders('all of them, and the one the handler put there', 13, 1);
  CheckSlots('after both', [16]);
end;

procedure TImageListSlotsTest.AClearedListIsRebuilt;
var
  i: Integer;
begin
  { Clear and Width are public on an LCL list. }
  FillWithImages(20);
  for i := 0 to 9 do FList.Names.Add('i' + IntToStr(i));
  FList.Clear;
  FList.Names[2] := 'i14';
  CheckSlots('cleared', [16]);
  FList.Width := 40;
  FList.Names[3] := 'i15';
  AssertEquals('its own size again', 16, FList.Width);
  CheckSlots('resized', [16]);
  FList.Resolution[32];
  FList.DeleteResolution(32);
  FList.Names[4] := 'i16';
  CheckSlots('a width taken away', [16, 32]);
end;

procedure TImageListSlotsTest.ANativeListIsMadeAgain;
var
  shown, want: TBitmap;
  fresh: TTyVirtualImageList;
  i: Integer;

  function Drawn(AList: TCustomImageList; AIndex: Integer; ATo: TBitmap): string;
  var
    b: TBGRABitmap;
  begin
    ATo.Canvas.Brush.Color := clWhite;
    ATo.Canvas.FillRect(0, 0, 16, 16);
    AList.Draw(ATo.Canvas, 0, 0, AIndex);
    b := TBGRABitmap.Create(ATo);
    try
      SetString(Result, PChar(b.Data), b.NbPixels * 4);
    finally
      b.Free;
    end;
  end;

begin
  { Drawn by LCL, the slots are copied into an image list of the system. A change must not leave
    that one as it was: it goes, whoever holds it is told, and the next draw makes another. }
  FillWithImages(12);
  for i := 0 to 9 do FList.Names.Add('i' + IntToStr(i));
  shown := TBitmap.Create;
  want := TBitmap.Create;
  fresh := nil;
  try
    shown.PixelFormat := pf32bit;
    shown.SetSize(16, 16);
    want.PixelFormat := pf32bit;
    want.SetSize(16, 16);
    Drawn(FList, 0, shown);
    FHandlesGone := 0;
    AddImage('i6', 95);
    FList.Names.Exchange(1, 8);
    AssertTrue('told that the handle went', FHandlesGone > 0);
    fresh := FreshList;
    for i := 0 to 9 do
      AssertTrue('slot ' + IntToStr(i), Drawn(FList, i, shown) = Drawn(fresh, i, want));
  finally
    fresh.Free;
    want.Free;
    shown.Free;
  end;
end;

function Backwards(Item1, Item2: TCollectionItem): Integer;
begin
  Result := Item2.ID - Item1.ID;
end;

procedure TImageListSlotsTest.ASortOfTiedMastersIsSeen;
var
  i: Integer;
  bmp: TBGRABitmap;
begin
  { Two masters of one size under one name: the first one is drawn. Sorting the collection says
    only that the order changed. }
  FillWithImages(10);
  bmp := Picture(120);
  with FColl.Images.Add do
  begin
    ImageName := 'i2';
    SetBitmap(bmp);
  end;
  bmp.Free;
  for i := 0 to 9 do FList.Names.Add('i' + IntToStr(i));
  FColl.GetCachedBitmap('i2', 24);
  FColl.GetCachedBitmap('i3', 24);
  Before;
  FColl.Images.Sort(@Backwards);
  CheckRenders('that name alone', 1, 0);
  CheckSlots('sorted', [16]);
  AssertFalse('its render went', FColl.IsCached('i2', 24));
  AssertTrue('another one stayed', FColl.IsCached('i3', 24));
end;

procedure TImageListSlotsTest.RandomChangesEndInAFreshList;
const
  Families: array[0..1] of string = ('Arial', 'Times New Roman');
var
  step, k, n, m, told: Integer;
  what: string;
  canvas: TBitmap;
  bmp: TBGRABitmap;
  bracket: Boolean;

  function AnyName: string;
  begin
    case Random(10) of
      0..5: Result := 'i' + IntToStr(Random(16));
      6..8: Result := 'g' + IntToStr(Random(8));
    else
      Result := 'nothing';
    end;
  end;

  procedure OneChange;
  begin
    n := FList.Names.Count;
    m := FColl.Images.Count;
    case Random(21) of
      0, 1:
        begin
          what := what + ' insert';
          FList.Names.Insert(Random(n + 1), AnyName);
        end;
      2: if n > 8 then
        begin
          what := what + ' delete';
          FList.Names.Delete(Random(n));
        end;
      3, 4:
        begin
          what := what + ' put';
          FList.Names[Random(n)] := AnyName;
        end;
      5:
        begin
          what := what + ' exchange';
          FList.Names.Exchange(Random(n), Random(n));
        end;
      6:
        begin
          what := what + ' move';
          FList.Names.Move(Random(n), Random(n));
        end;
      7:
        begin
          what := what + ' add';
          FList.Names.Add(AnyName);
        end;
      8: if Random(8) = 0 then
        begin
          what := what + ' sort';
          TStringList(FList.Names).Sort;
        end;
      9, 10:
        begin
          what := what + ' AddBitmap';
          AddImage('i' + IntToStr(Random(16)), Random(1000), 8 + Random(30));
        end;
      11:
        begin
          what := what + ' AddMasterBitmap';
          bmp := Picture(Random(1000), 8 * (1 + Random(6)));
          FColl.AddMasterBitmap(AnyName, bmp);
          bmp.Free;
        end;
      12: if m > 6 then
        begin
          what := what + ' delete image';
          FColl.Images.Delete(Random(m));
        end;
      13: if m > 0 then
        begin
          what := what + ' rename image';
          FColl.Images[Random(m)].ImageName := AnyName;
        end;
      14: if m > 0 then
        begin
          what := what + ' move image';
          FColl.Images[Random(m)].Index := Random(m);
        end;
      15: if m > 0 then
        begin
          what := what + ' copy image';
          FColl.Images[Random(m)].PngBase64 := FColl.Images[Random(m)].PngBase64;
        end;
      16, 17:
        begin
          what := what + ' MapGlyph';
          FFont.MapGlyph('g' + IntToStr(Random(8)), 33 + Random(90));
        end;
      18: if FFont.Glyphs.Count > 2 then
        begin
          what := what + ' delete glyph';
          FFont.Glyphs.Delete(Random(FFont.Glyphs.Count));
        end;
      19: if Random(6) = 0 then
        begin
          what := what + ' family';
          FFont.FontFamily := Families[Random(2)];
        end;
      20: if Random(6) = 0 then
        begin
          what := what + ' sort images';
          FColl.Images.Sort(@Backwards);
        end;
    end;
  end;

begin
  RandSeed := 682;
  FillWithImages(16);
  FillWithGlyphs(8);
  FList.Names.BeginUpdate;
  for k := 0 to 11 do FList.Names.Add('i' + IntToStr(k));
  FList.Names.EndUpdate;
  canvas := TBitmap.Create;
  try
    canvas.SetSize(20, 20);
    for step := 1 to 200 do
    begin
      { sometimes a size, or the system's list, is in use when the change comes }
      case Random(6) of
        0: FList.Resolution[24];
        1: TCustomImageList(FList).ResolutionForPPI[16, 192, 1];
        2: TCustomImageList(FList).Resolution[24];     // LCL's own: rendered or not
        3: TCustomImageList(FList).Draw(canvas.Canvas, 0, 0, 0);
      end;
      what := Format('step %d:', [step]);
      told := FTold;
      bracket := Random(4) = 0;
      if bracket then
      begin
        FColl.BeginUpdate;
        FList.Names.BeginUpdate;
        for k := 1 to 2 + Random(4) do OneChange;
        FList.Names.EndUpdate;
        FColl.EndUpdate;
      end
      else
      begin
        OneChange;
        AssertTrue(what + ' told more than once', FTold - told <= 1);
      end;
      CheckSlots(what, [16]);
      if Random(3) = 0 then CheckSlots(what + ', the other widths', [24, 32]);
    end;
  finally
    canvas.Free;
  end;
  AssertTrue(Format('few rebuilds: %d', [FList.FillCount]), FList.FillCount < 40);
end;

{ ---- the fill (#688) ---------------------------------------------------------------------- }

procedure TImageListSlotsTest.AFillGoesInInOnePiece;
var
  i, slices: Integer;
begin
  { AddSlice reads each picture back out of a TBitmap and copies the list as it grows. }
  FillWithImages(40);
  FillWithGlyphs(4);
  FList.Names.Clear;
  slices := TyImageSlicesAdded;
  Before;
  FList.Names.BeginUpdate;
  for i := 0 to 39 do FList.Names.Add('i' + IntToStr(i));
  for i := 0 to 3 do FList.Names.Add('g' + IntToStr(i));
  FList.Names.EndUpdate;
  AssertEquals('names for an empty list', slices, TyImageSlicesAdded);
  AssertEquals('LCL''s consumers told once', 1, FTold);
  AssertEquals('ours told once', 1, FHeard);
  CheckRenders('each once', 44, 0);
  FList.DefaultSize := 20;
  AssertEquals('another size', slices, TyImageSlicesAdded);
  AssertEquals('each has a slot', 44, FList.Count);
  FList.Names.Add('i3');
  AssertEquals('one name more is one slice', slices + 1, TyImageSlicesAdded);
  AssertEquals('LCL''s own step of growth is what it was', 4, FList.AllocBy);
  CheckSlots('all of them', [20, 40]);
end;

procedure TImageListSlotsTest.ItIsWhatLCLWouldHaveStored;
var
  lcl: TImageList;
  bmp: TBGRABitmap;
  i, w: Integer;
  px: TBGRAPixel;
begin
  { A TImageList that is given the same pictures one by one: every byte is the same, so whatever
    reads the slots gets what it got -- translucent pixels, clear ones, a mask in a translucent
    ink. }
  FillWithImages(6);
  FillWithGlyphs(5);
  bmp := TBGRABitmap.Create(30, 30);
  for i := 0 to 29 do
    for w := 0 to 29 do
    begin
      px := BGRA(i * 8, w * 8, 255 - i * 8, (i * w) mod 256);
      bmp.SetPixel(i, w, px);
    end;
  FColl.AddBitmap('soft', bmp);
  bmp.Free;
  FList.Names.Add('soft');
  FList.Names.Add('nothing');
  for i := 0 to 5 do FList.Names.Add('i' + IntToStr(i));
  for w := 0 to 2 do
  begin
    case w of
      1: FList.TintImages := True;
      2: FList.GlyphColor := TTyColor($60FF8000);
    end;
    FList.Refill;
    lcl := TImageList.Create(nil);
    try
      for i := 0 to FList.Names.Count - 1 do
      begin
        bmp := FList.RenderIndex(i, 16);
        try
          lcl.AddSlice(bmp.Bitmap, Rect(0, 0, 16, 16));
        finally
          bmp.Free;
        end;
      end;
      AssertEquals('as many', lcl.Count, FList.Count);
      for i := 0 to lcl.Count - 1 do
        AssertTrue(Format('%s, round %d', [FList.Names[i], w]),
          PixelsOf(lcl.Resolution[16], i) = PixelsOf(FList.Resolution[16], i));
    finally
      lcl.Free;
    end;
  end;
end;

procedure TImageListSlotsTest.AlsoReadFromAForm;
var
  ms: TMemoryStream;
  back: TTyVirtualImageList;
  i, slices: Integer;
begin
  FillWithImages(12);
  FList.Collection := nil;
  FList.IconFont := nil;
  for i := 0 to 11 do FList.Names.Add('i' + IntToStr(i));
  ms := TMemoryStream.Create;
  back := TTyVirtualImageList.Create(nil);
  try
    ms.WriteComponent(FList);
    ms.Position := 0;
    back.Collection := FColl;
    slices := TyImageSlicesAdded;
    ms.ReadComponent(back);
    AssertEquals('in one piece', slices, TyImageSlicesAdded);
    AssertEquals('each once', 12, back.SlotsRendered);
    FList.Collection := FColl;
    AssertEquals('all there', 12, back.Count);
    for i := 0 to 11 do
      AssertTrue('slot ' + IntToStr(i), PixelsOf(back.Resolution[16], i) = PixelsOf(FList.Resolution[16], i));
  finally
    back.Free;
    ms.Free;
  end;
end;

procedure TImageListSlotsTest.WithMoreThanOneSizeOrAHandleItGoesOneByOne;
var
  i, slices: Integer;
  canvas: TBitmap;
begin
  { LCL's stream reader puts pictures into one size and leaves the system's list as it is: with
    either of them there, the pictures go in by the door that knows about both. }
  FillWithImages(8);
  FList.Resolution[32];
  slices := TyImageSlicesAdded;
  FList.Names.BeginUpdate;
  for i := 0 to 7 do FList.Names.Add('i' + IntToStr(i));
  FList.Names.EndUpdate;
  AssertEquals('another size was asked for while the list was empty', slices + 8, TyImageSlicesAdded);
  CheckSlots('both sizes', [16, 32]);
  FList.Names.Clear;
  AssertTrue('the system has a list of it', TCustomImageList(FList).Reference[16].Allocated);
  slices := TyImageSlicesAdded;
  FList.Names.BeginUpdate;
  for i := 0 to 7 do FList.Names.Add('i' + IntToStr(7 - i));
  FList.Names.EndUpdate;
  AssertEquals('a handle was asked for while the list was empty', slices + 8, TyImageSlicesAdded);
  CheckSlots('in the slots', [16]);
  canvas := TBitmap.Create;
  try
    canvas.PixelFormat := pf32bit;
    canvas.SetSize(16, 16);
    canvas.Canvas.Brush.Color := clWhite;
    canvas.Canvas.FillRect(0, 0, 16, 16);
    TCustomImageList(FList).Draw(canvas.Canvas, 0, 0, 7);
    AssertTrue('and in the system''s list', canvas.Canvas.Pixels[8, 2] <> clWhite);
  finally
    canvas.Free;
  end;
end;

{ ---- what our own controls draw from ------------------------------------------------------ }

procedure TImageListSlotsTest.TheOtherImagesStayCached;
var
  i, kept: Integer;
begin
  FillWithImages(20);
  for i := 0 to 19 do FColl.GetCachedBitmap('i' + IntToStr(i), 40);
  FColl.GetCachedBitmap('i4', 41);
  AddImage('i4', 90);
  AssertFalse('the replaced one', FColl.IsCached('i4', 40));
  AssertFalse('at its other size too', FColl.IsCached('i4', 41));
  FColl.Images.Delete(0);
  AssertFalse('the deleted one', FColl.IsCached('i0', 40));
  FColl.Images[0].ImageName := 'renamed';
  AssertFalse('the renamed one', FColl.IsCached('i1', 40));
  kept := 0;
  for i := 0 to 19 do
    if FColl.IsCached('i' + IntToStr(i), 40) then Inc(kept);
  AssertEquals('all the others', 17, kept);
  AssertEquals('and nothing else', 17, FColl.CacheCount);
  AssertEquals('the new picture', 90, FColl.GetCachedBitmap('i4', 24).GetPixel(5, 5).green);
end;

procedure TImageListSlotsTest.TheOtherGlyphsStayCached;
const
  Ink = TTyColor($FF336699);
var
  i, same: Integer;
  was: array[0..9] of TBGRABitmap;
begin
  FillWithGlyphs(10);
  for i := 0 to 9 do was[i] := FList.CachedIndex(i, 20, Ink);
  FFont.MapGlyph('g3', Ord('%'));
  same := 0;
  for i := 0 to 9 do
    if (i <> 3) and (FList.CachedIndex(i, 20, Ink) = was[i]) then Inc(same);
  AssertEquals('after one glyph was mapped', 9, same);
  FList.Names.Insert(0, 'g5');
  same := 0;
  for i := 0 to 9 do
    if (i <> 3) and (FList.CachedIndex(i + 1, 20, Ink) = was[i]) then Inc(same);
  AssertEquals('after a name was inserted', 9, same);
  AddImage('an image', 1);
  same := 0;
  for i := 0 to 9 do
    if (i <> 3) and (FList.CachedIndex(i + 1, 20, Ink) = was[i]) then Inc(same);
  AssertEquals('after an image was added', 9, same);
end;

procedure TImageListSlotsTest.ARemappedGlyphIsAnotherPicture;
const
  Ink = TTyColor($FF336699);
var
  want, got: TBGRABitmap;

  procedure Same(const AWhere: string; AIndex: Integer);
  var
    x, y, off: Integer;
  begin
    want := FList.RenderIndex(AIndex, 20, Ink);
    try
      got := FList.CachedIndex(AIndex, 20, Ink);
      off := 0;
      for y := 0 to 19 do
        for x := 0 to 19 do
          if want.GetPixel(x, y) <> got.GetPixel(x, y) then Inc(off);
      AssertEquals(AWhere, 0, off);
    finally
      want.Free;
    end;
  end;

begin
  FillWithGlyphs(3);
  FList.CachedIndex(1, 20, Ink);
  FFont.MapGlyph('g1', Ord('%'));
  Same('mapped to another codepoint', 1);
  FFont.FontFamily := 'Times New Roman';
  Same('another family', 1);
  AddImage('g1', 9);
  Same('an image of that name', 1);
  FColl.Images.Delete(0);
  Same('the glyph again', 1);
end;

procedure TImageListSlotsTest.DisabledAndTintedPicturesFollowTheirImage;
const
  Ink = TTyColor($FF336699);
var
  a, b: TBGRABitmap;
  bmp: TBGRABitmap;
begin
  { These are this list's own copies of the collection's pictures. }
  FillWithImages(4);
  FList.Names.Text := 'i0' + LineEnding + 'i1';
  a := FList.CachedDisabledIndex(0, 24);
  b := FList.CachedDisabledIndex(1, 24);
  bmp := TBGRABitmap.Create(24, 24, BGRA(10, 20, 30, 255));
  try
    FColl.AddBitmap('i0', bmp);
    AssertEquals('the new picture, dimmed', 10, FList.CachedDisabledIndex(0, 24).GetPixel(3, 9).red);
    AssertTrue('the other one is the same copy', FList.CachedDisabledIndex(1, 24) = b);
    FList.TintImages := True;
    a := FList.CachedIndex(1, 24, Ink);
    AssertEquals('opaque', 255, FList.CachedIndex(0, 24, Ink).GetPixel(3, 9).alpha);
    bmp.Fill(BGRA(10, 20, 30, 100));
    FColl.AddBitmap('i0', bmp);
    AssertEquals('the new mask', 100, FList.CachedIndex(0, 24, Ink).GetPixel(3, 9).alpha);
    AssertTrue('the other mask is the same copy', FList.CachedIndex(1, 24, Ink) = a);
  finally
    bmp.Free;
  end;
end;

procedure TImageListSlotsTest.ADescendantsWordDropsEveryRender;
var
  c: TVagueCollection;
  bmp: TBGRABitmap;
begin
  c := TVagueCollection.Create(nil);
  bmp := Picture(1);
  try
    c.AddBitmap('a', bmp);
    c.AddBitmap('b', bmp);
    c.GetCachedBitmap('a', 16);
    c.GetCachedBitmap('b', 16);
    AssertEquals('two', 2, c.CacheCount);
    c.SaySo;
    AssertEquals('it may have been any of them', 0, c.CacheCount);
    { and the next change is one the collection knows about again }
    c.GetCachedBitmap('a', 16);
    c.GetCachedBitmap('b', 16);
    c.Images[0].ImageName := 'x';
    AssertEquals('the renamed one alone', 1, c.CacheCount);
  finally
    bmp.Free;
    c.Free;
  end;
end;

initialization
  RegisterTest(TImageListSlotsTest);
end.
