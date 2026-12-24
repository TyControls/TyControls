unit test.imagecollection.names;
{$mode objfpc}{$H+}

{ Finding an image by its name (#683): in a TTyImageCollection and in a TTyVirtualImageList over
  it. What it costs must not depend on how many images there are, and the answers must be the
  ones a plain look through all of them gives -- the "plain" functions below are that look. }

interface

uses
  Classes, SysUtils, Graphics, GraphType, ImgList, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes, tyControls.ImageCollection;

type
  TImageNamesTest = class(TTestCase)
  private
    FColl: TTyImageCollection;
    FList: TTyVirtualImageList;
    FPics: array[1..4] of TBGRABitmap;   { 4, 8, 12 and 16 px }
    FHeard: Integer;
    FHeardCount: Integer;
    { The steps ACount more images cost, added at the end one by one, AAsk asking for the count
      after each. }
    function StepsToAdd(AFirst, ACount: Integer; AAsk: Boolean): Int64;
    procedure CheckCollection(const AWhere: string);
    procedure Heard(Sender: TObject);
    procedure SwapsTheFirstTwo(Sender: TObject);
    procedure ListHeard(Sender: TObject);
    { What the baked slots show, as the sizes of their pictures: 'a', 'b' and 'c' are 1, 2 and 3
      quarters of a slot large. }
    function SlotSizes: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure AddingAnImageCostsTheSameHoweverManyThereAre;
    procedure AlsoWithAListThatShowsThemAll;
    procedure AlsoAddedToANamesList;
    procedure ReplacingAnImageCostsTheSame;
    procedure FindingTheLastOfManyIsNoWalk;
    procedure ALargeListFindsItsNamesWithoutAWalk;
    procedure TheAnswersAreThoseOfAPlainLook;
    procedure AnExchangeWithoutAWordIsSeenAtTheNextChange;
    procedure AnItemMovesToAnotherCollection;
    procedure AnItemLeavingIsHeardOnceItIsOut;
    procedure ADescendantThatAsksAsAnItemLeaves;
    procedure AnEmptyMasterReplacesOnlyEmptyOnes;
    procedure TheListsAnswersAreThoseOfAPlainLook;
    procedure TheListAnswersInsideABracket;
    procedure ManyNamesThatAreNotThereAreForgotten;
    procedure AutoFillSeesEveryKindOfChange;
    procedure AutoFillWithTwoCollectionsAtOneEpoch;
    { The list knows how far its names are the ones it has slots for. }
    procedure TheSlotsFollowNamesThatChangePlaces;
    procedure AlsoWhenAHandlerChangesThem;
    procedure ANameTakenOffTheListIsForgotten;
    procedure AmongManyChangesTheOneThatCountsIsFound;
  end;

implementation

type
  { Asks for the count at every change, which it is told of before an item is off the list. }
  TAskingCollection = class(TTyImageCollection)
  protected
    procedure Changed; override;
  end;

procedure TAskingCollection.Changed;
begin
  inherited Changed;
  Count;
end;

function PlainNames(AColl: TTyCustomImageCollection): TStringList;
var
  i: Integer;
  nm: string;
begin
  Result := TStringList.Create;
  Result.CaseSensitive := True;
  Result.UseLocale := False;
  for i := 0 to AColl.Images.Count - 1 do
  begin
    nm := AColl.Images[i].ImageName;
    if (nm <> '') and (Result.IndexOf(nm) < 0) then Result.Add(nm);
  end;
end;

function PlainMasters(AColl: TTyCustomImageCollection; const AName: string): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to AColl.Images.Count - 1 do
    if AColl.Images[i].ImageName = AName then Inc(Result);
end;

function PlainPick(AColl: TTyCustomImageCollection; const AName: string; ASize: Integer): Integer;
var
  i, edge, best, largest: Integer;
begin
  best := 0;
  largest := 0;
  for i := 0 to AColl.Images.Count - 1 do
  begin
    if AColl.Images[i].ImageName <> AName then Continue;
    edge := AColl.Images[i].MasterSize;
    if (edge >= ASize) and ((best = 0) or (edge < best)) then best := edge;
    if edge > largest then largest := edge;
  end;
  if best > 0 then Result := best else Result := largest;
end;

{ TTyVirtualImageList.IndexOf as it was written before there was a table. }
function PlainIndexOf(ANames: TStrings; const AName: string): Integer;
var
  i: Integer;
begin
  i := Length(AName);
  while (i > 0) and (AName[i] < #128) do Dec(i);
  if i > 0 then Exit(ANames.IndexOf(AName));
  for i := 0 to ANames.Count - 1 do
    if CompareText(ANames[i], AName) = 0 then Exit(i);
  Result := -1;
end;

procedure TImageNamesTest.SetUp;
var
  i: Integer;
begin
  FColl := TTyImageCollection.Create(nil);
  FList := TTyVirtualImageList.Create(nil);
  for i := 1 to 4 do
    FPics[i] := TBGRABitmap.Create(i * 4, i * 4, BGRA(60 * i, 30, 200, 255));
  FHeard := 0;
end;

procedure TImageNamesTest.TearDown;
var
  i: Integer;
begin
  FList.Free;
  FColl.Free;
  for i := 1 to 4 do FPics[i].Free;
end;

procedure TImageNamesTest.Heard(Sender: TObject);
begin
  Inc(FHeard);
  FHeardCount := TTyImageCollection(Sender).Count;
end;

procedure TImageNamesTest.ListHeard(Sender: TObject);
begin
  Inc(FHeard);
end;

function TImageNamesTest.StepsToAdd(AFirst, ACount: Integer; AAsk: Boolean): Int64;
var
  i: Integer;
begin
  Result := TyImageNamesCompared;
  for i := AFirst to AFirst + ACount - 1 do
  begin
    FColl.AddBitmap('n' + IntToStr(i), FPics[1]);
    if AAsk then AssertEquals('counted', i + 1, FColl.Count);
  end;
  Result := TyImageNamesCompared - Result;
end;

procedure TImageNamesTest.AddingAnImageCostsTheSameHoweverManyThereAre;
var
  first, last: Int64;
begin
  first := StepsToAdd(0, 50, True);
  StepsToAdd(50, 700, False);
  last := StepsToAdd(750, 50, True);
  AssertTrue(Format('fifty with none there: %d steps; with 750: %d', [first, last]),
    last <= first + 50);
end;

procedure TImageNamesTest.AlsoWithAListThatShowsThemAll;
var
  first, last: Int64;
begin
  FList.DefaultSize := 4;
  FList.AutoFill := True;
  FList.Collection := FColl;
  first := StepsToAdd(0, 50, False);
  StepsToAdd(50, 500, False);
  last := StepsToAdd(550, 50, False);
  AssertEquals('the list shows them', 600, FList.Count);
  AssertTrue(Format('fifty with none there: %d steps; with 550: %d', [first, last]),
    last <= first + 50);
end;

procedure TImageNamesTest.AlsoAddedToANamesList;
var
  i: Integer;
  first, last: Int64;
begin
  { A list whose names the application adds, an image and its name at a time. }
  FList.DefaultSize := 4;
  FList.Collection := FColl;
  first := TyImageNamesCompared;
  last := 0;
  for i := 0 to 599 do
  begin
    if i = 50 then first := TyImageNamesCompared - first;
    if i = 550 then last := TyImageNamesCompared;
    FColl.AddBitmap('n' + IntToStr(i), FPics[1]);
    FList.Names.Add('n' + IntToStr(i));
  end;
  last := TyImageNamesCompared - last;
  AssertEquals('each has its slot', 600, FList.Count);
  AssertTrue(Format('fifty with none there: %d steps; with 550: %d', [first, last]),
    last <= first + 50);
end;

procedure TImageNamesTest.ReplacingAnImageCostsTheSame;
var
  i: Integer;
  steps: Int64;
begin
  StepsToAdd(0, 600, False);
  steps := TyImageNamesCompared;
  for i := 550 to 599 do FColl.AddBitmap('n' + IntToStr(i), FPics[2]);
  steps := TyImageNamesCompared - steps;
  AssertEquals('in their places', 599, FColl.IndexOf('n599'));
  AssertTrue(Format('%d steps for fifty', [steps]), steps < 50 * 20);
end;

procedure TImageNamesTest.FindingTheLastOfManyIsNoWalk;
var
  i: Integer;
  steps: Int64;
begin
  FColl.BeginUpdate;
  StepsToAdd(0, 800, False);
  FColl.EndUpdate;
  FColl.Count;   // whatever is to be prepared once
  steps := TyImageNamesCompared;
  for i := 700 to 799 do AssertEquals('found', i, FColl.IndexOf('n' + IntToStr(i)));
  AssertTrue('IndexOf', TyImageNamesCompared - steps <= 100);
  steps := TyImageNamesCompared;
  for i := 700 to 799 do FColl.GetCachedBitmap('n' + IntToStr(i), 4);
  AssertTrue('the first render', TyImageNamesCompared - steps <= 300);
  steps := TyImageNamesCompared;
  for i := 700 to 799 do FColl.GetCachedBitmap('n' + IntToStr(i), 4);
  AssertTrue('from the cache', TyImageNamesCompared - steps <= 100);
  steps := TyImageNamesCompared;
  for i := 700 to 799 do AssertEquals('masters', 1, FColl.MasterCount('n' + IntToStr(i)));
  AssertTrue('MasterCount', TyImageNamesCompared - steps <= 100);
end;

procedure TImageNamesTest.ALargeListFindsItsNamesWithoutAWalk;
var
  i: Integer;
  steps: Int64;
begin
  FList.DefaultSize := 4;
  FList.Collection := FColl;
  FColl.AddBitmap('x', FPics[1]);
  FList.Names.BeginUpdate;
  for i := 0 to 599 do FList.Names.Add('Name' + IntToStr(i));
  { a name outside ASCII: IndexOf's rule for it is the locale's, and no table has that }
  FList.Names.Add(#$C3#$84'rger');
  FList.Names.EndUpdate;
  AssertEquals('found', 599, FList.IndexOf('name599'));
  AssertEquals('found', 600, FList.IndexOf(#$C3#$84'rger'));
  AssertEquals('not there', -1, FList.IndexOf('name600'));
  steps := TyImageNamesCompared;
  for i := 1 to 100 do
  begin
    FList.IndexOf('NAME599');
    FList.IndexOf('Name600');
    FList.IndexOf(#$C3#$84'rger');
  end;
  AssertTrue(Format('%d steps for 300 names', [TyImageNamesCompared - steps]),
    TyImageNamesCompared - steps <= 300);
end;

procedure TImageNamesTest.CheckCollection(const AWhere: string);
const
  Asked: array[0..9] of string = ('a', 'A', 'b', 'c', 'd', 'e', 'a1', 'zz', #$C3#$A4, #$C3#$84);
var
  plain: TStringList;
  i, sz: Integer;
begin
  plain := PlainNames(FColl);
  try
    AssertEquals(AWhere + ': Count', plain.Count, FColl.Count);
    for i := 0 to plain.Count - 1 do
      AssertEquals(AWhere + ': NameOf ' + IntToStr(i), plain[i], FColl.NameOf(i));
    AssertEquals(AWhere + ': NameOf past the end', '', FColl.NameOf(plain.Count));
    for i := 0 to High(Asked) do
    begin
      AssertEquals(AWhere + ': IndexOf ' + Asked[i], plain.IndexOf(Asked[i]), FColl.IndexOf(Asked[i]));
      AssertEquals(AWhere + ': Contains ' + Asked[i], plain.IndexOf(Asked[i]) >= 0, FColl.Contains(Asked[i]));
      AssertEquals(AWhere + ': MasterCount ' + Asked[i], PlainMasters(FColl, Asked[i]), FColl.MasterCount(Asked[i]));
      sz := 2 + (i mod 4) * 5;
      AssertEquals(Format('%s: the master of %s for %d px', [AWhere, Asked[i], sz]),
        PlainPick(FColl, Asked[i], sz), FColl.PickedMasterSize(Asked[i], sz));
    end;
  finally
    plain.Free;
  end;
end;

function ByName(Item1, Item2: TCollectionItem): Integer;
begin
  Result := CompareStr(TTyImageItem(Item1).ImageName, TTyImageItem(Item2).ImageName);
end;

procedure TImageNamesTest.TheAnswersAreThoseOfAPlainLook;
const
  Names: array[0..8] of string = ('a', 'A', 'b', 'c', 'd', 'e', 'a1', #$C3#$A4, #$C3#$84);
var
  step, n, i, j: Integer;
  nm, what: string;
  it: TTyImageItem;
  other: TTyImageCollection;
  ms: TMemoryStream;
begin
  { Every way into the collection, in a random order, several masters to a name, unnamed items
    in between; after each step all the answers are compared. }
  RandSeed := 683;
  FColl.Name := 'C1';
  for step := 1 to 900 do
  begin
    n := FColl.Images.Count;
    nm := Names[Random(Length(Names))];
    case Random(16) of
      0, 1, 2:
        begin
          what := 'AddBitmap ' + nm;
          FColl.AddBitmap(nm, FPics[1 + Random(4)]);
        end;
      3, 4, 5, 6:
        begin
          what := 'AddMasterBitmap ' + nm;
          FColl.AddMasterBitmap(nm, FPics[1 + Random(4)]);
        end;
      7:
        begin
          what := 'an item without a name';
          FColl.Images.Add.SetBitmap(FPics[1 + Random(4)]);
        end;
      8, 9:
        begin
          if n = 0 then Continue;
          i := Random(n);
          what := Format('item %d becomes %s', [i, nm]);
          FColl.Images[i].ImageName := nm;
        end;
      10:
        begin
          if n = 0 then Continue;
          i := Random(n);
          j := Random(n);
          what := Format('item %d to %d', [i, j]);
          FColl.Images[i].Index := j;
        end;
      11:
        begin
          if n = 0 then Continue;
          i := Random(n);
          what := Format('delete %d', [i]);
          FColl.Images.Delete(i);
        end;
      12:
        begin
          if n < 2 then Continue;
          i := Random(n);
          j := Random(n);
          what := Format('item %d := item %d', [i, j]);
          if i <> j then FColl.Images[i].Assign(FColl.Images[j]);
        end;
      13:
        begin
          i := Random(n + 1);
          what := Format('insert at %d', [i]);
          it := TTyImageItem(FColl.Images.Insert(i));
          it.ImageName := nm;
          it.SetBitmap(FPics[1 + Random(4)]);
        end;
      14:
        case Random(4) of
          0:
            begin
              what := 'sorted';
              FColl.Images.Sort(@ByName);
            end;
          1:
            begin
              if n = 0 then Continue;
              i := Random(n);
              what := Format('item %d empty', [i]);
              FColl.Images[i].PngBase64 := '';
            end;
          2:
            begin
              what := 'copied over itself';
              other := TTyImageCollection.Create(nil);
              try
                other.Images.Assign(FColl.Images);
                FColl.Images.Assign(other.Images);
              finally
                other.Free;
              end;
            end;
          3:
            begin
              what := 'written and read';
              ms := TMemoryStream.Create;
              try
                ms.WriteComponent(FColl);
                ms.Position := 0;
                FreeAndNil(FColl);
                FColl := TTyImageCollection.Create(nil);
                ms.ReadComponent(FColl);
              finally
                ms.Free;
              end;
            end;
        end;
      15:
        begin
          if Random(6) > 0 then Continue;
          what := 'Clear';
          FColl.Clear;
        end;
    end;
    CheckCollection(Format('step %d, %s', [step, what]));
  end;
end;

procedure TImageNamesTest.AnExchangeWithoutAWordIsSeenAtTheNextChange;
begin
  { TCollection.Exchange tells nobody. The order counts from the next change on, as it did. }
  FColl.AddBitmap('a', FPics[1]);
  FColl.AddBitmap('b', FPics[1]);
  AssertEquals('b is second', 1, FColl.IndexOf('b'));
  FColl.Images.Exchange(0, 1);
  FColl.AddBitmap('c', FPics[1]);
  AssertEquals('b is first now', 0, FColl.IndexOf('b'));
  AssertEquals('a is second', 'a', FColl.NameOf(1));
end;

procedure TImageNamesTest.AnItemMovesToAnotherCollection;
var
  other: TTyImageCollection;
  it: TTyImageItem;
begin
  other := TTyImageCollection.Create(nil);
  try
    FColl.AddBitmap('a', FPics[1]);
    FColl.AddBitmap('b', FPics[2]);
    other.AddBitmap('x', FPics[3]);
    AssertEquals('there', 0, FColl.IndexOf('a'));
    it := FColl.Images[0];
    it.Collection := other.Images;
    AssertEquals('gone from the one', -1, FColl.IndexOf('a'));
    AssertEquals('one left', 1, FColl.Count);
    AssertEquals('in the other', 1, other.IndexOf('a'));
    AssertEquals('with its picture', 4, other.PickedMasterSize('a', 4));
    FreeAndNil(FColl);
    FColl := TTyImageCollection.Create(nil);
    AssertEquals('which the first one does not take along', 1, other.MasterCount('a'));
    other.AddMasterBitmap('a', FPics[4]);
    AssertEquals('and it takes masters there', 2, other.MasterCount('a'));
  finally
    other.Free;
  end;
end;

procedure TImageNamesTest.AnItemLeavingIsHeardOnceItIsOut;
var
  other: TTyImageCollection;
begin
  other := TTyImageCollection.Create(nil);
  try
    FColl.AddBitmap('a', FPics[1]);
    FColl.AddBitmap('b', FPics[1]);
    FColl.AddHandlerOnChange(@Heard);
    FColl.Images.Delete(0);
    AssertEquals('deleted: one word', 1, FHeard);
    AssertEquals('and it was out then', 1, FHeardCount);
    FColl.Images[0].Collection := other.Images;
    AssertEquals('taken away: one word', 2, FHeard);
    AssertEquals('and it was out then', 0, FHeardCount);
  finally
    other.Free;
  end;
end;

procedure TImageNamesTest.ADescendantThatAsksAsAnItemLeaves;
var
  c: TAskingCollection;
begin
  c := TAskingCollection.Create(nil);
  try
    c.AddBitmap('a', FPics[1]);
    c.AddBitmap('b', FPics[2]);
    c.Images.BeginUpdate;
    try
      c.Images.Delete(0);
      AssertEquals('it is gone', 1, c.Count);
      AssertEquals('by name as well', -1, c.IndexOf('a'));
      AssertEquals('and has no picture', 0, c.PickedMasterSize('a', 4));
    finally
      c.Images.EndUpdate;
    end;
  finally
    c.Free;
  end;
end;

procedure TImageNamesTest.AnEmptyMasterReplacesOnlyEmptyOnes;
var
  empty: TBGRABitmap;
begin
  { The size 0 is a size like any other here: it does not mean "all of them". }
  FColl.AddBitmap('a', FPics[1]);
  FColl.AddMasterBitmap('a', FPics[2]);
  empty := TBGRABitmap.Create(0, 0);
  try
    FColl.AddMasterBitmap('a', empty);
  finally
    empty.Free;
  end;
  AssertEquals('both are still there, and the empty one', 3, FColl.MasterCount('a'));
  AssertEquals('the picture is what it was', 8, FColl.PickedMasterSize('a', 8));
end;

procedure TImageNamesTest.TheListsAnswersAreThoseOfAPlainLook;
const
  { a and A umlaut, their pair, sharp s, a CJK name, a broken byte }
  Names: array[0..13] of string = ('save', 'Save', 'SAVE', 'open', 'Open2', '', 'x y',
    #$C3#$A4'x', #$C3#$84'x', #$C3#$84'X', 'stra'#$C3#$9F'e', #$E4#$BF#$9D#$E5#$AD#$98, #$FF'q', 'Q');
var
  step, i, n: Integer;
begin
  RandSeed := 6830;
  FList.DefaultSize := 2;
  for step := 1 to 400 do
  begin
    n := FList.Names.Count;
    case Random(8) of
      0, 1, 2: FList.Names.Add(Names[Random(Length(Names))]);
      3: FList.Names.Insert(Random(n + 1), Names[Random(Length(Names))]);
      4: if n > 0 then FList.Names.Delete(Random(n));
      5: if n > 0 then FList.Names[Random(n)] := Names[Random(Length(Names))];
      6: if n > 1 then FList.Names.Exchange(Random(n), Random(n));
      7: if Random(20) = 0 then FList.Names.Clear;
    end;
    for i := 0 to High(Names) do
      AssertEquals(Format('step %d: IndexOf %s in %s', [step, Names[i], FList.Names.CommaText]),
        PlainIndexOf(FList.Names, Names[i]), FList.IndexOf(Names[i]));
    { asked again, from what was kept }
    i := Random(Length(Names));
    AssertEquals('again', PlainIndexOf(FList.Names, Names[i]), FList.IndexOf(Names[i]));
  end;
end;

procedure TImageNamesTest.TheListAnswersInsideABracket;
begin
  FList.Names.Add('a');
  AssertEquals('there', 0, FList.IndexOf('a'));
  AssertEquals('not there', -1, FList.IndexOf('b'));
  FList.Names.BeginUpdate;
  try
    { nobody is told yet, and the list has changed all the same }
    FList.Names.Insert(0, 'b');
    AssertEquals('the new one', 0, FList.IndexOf('b'));
    AssertEquals('the old one moved', 1, FList.IndexOf('a'));
    AssertEquals('by index too', 'b', FList.NameOf(0));
  finally
    FList.Names.EndUpdate;
  end;
  AssertEquals('and after it', 1, FList.IndexOf('a'));
end;

procedure TImageNamesTest.ManyNamesThatAreNotThereAreForgotten;
var
  i: Integer;
  before: PtrUInt;
begin
  { Asked for any number of names it does not have, a list must not remember them all. }
  FList.Names.Add('a');
  for i := 1 to 3000 do FList.IndexOf(#$C3#$84 + IntToStr(i));
  before := GetFPCHeapStatus.CurrHeapUsed;
  for i := 3001 to 23000 do FList.IndexOf(#$C3#$84 + IntToStr(i));
  AssertTrue('memory for 20000 of them',
    PtrInt(GetFPCHeapStatus.CurrHeapUsed) - PtrInt(before) < 100000);
  AssertEquals('still right', -1, FList.IndexOf(#$C3#$84'9999999'));
  AssertEquals('still right', 0, FList.IndexOf('A'));
end;

procedure TImageNamesTest.AutoFillSeesEveryKindOfChange;
var
  step, i, n: Integer;
  plain: TStringList;
begin
  RandSeed := 6831;
  FList.DefaultSize := 4;
  FList.AutoFill := True;
  FList.Collection := FColl;
  for step := 1 to 250 do
  begin
    n := FColl.Images.Count;
    case Random(8) of
      0, 1, 2: FColl.AddBitmap('n' + IntToStr(Random(12)), FPics[1]);
      3: if n > 0 then FColl.Images.Delete(Random(n));
      4: if n > 0 then FColl.Images.Delete(n - 1);
      5: if n > 0 then FColl.Images[Random(n)].ImageName := 'n' + IntToStr(Random(12));
      6: if n > 0 then FColl.Images[Random(n)].Index := Random(n);
      7:
        begin
          { three at a time }
          FColl.BeginUpdate;
          FColl.AddBitmap('n' + IntToStr(Random(12)), FPics[1]);
          FColl.Images.Delete(Random(FColl.Images.Count));
          FColl.AddBitmap('n' + IntToStr(Random(12)), FPics[1]);
          FColl.EndUpdate;
        end;
    end;
    { and an application that writes to the names, which are not its own }
    if Random(6) = 0 then FList.Names.Add('stray');
    plain := PlainNames(FColl);
    try
      AssertEquals('step ' + IntToStr(step), plain.CommaText, FList.Names.CommaText);
      AssertEquals('a slot each', plain.Count, FList.Count);
      for i := 0 to plain.Count - 1 do
        AssertEquals('found', i, FList.IndexOf(plain[i]));
    finally
      plain.Free;
    end;
  end;
end;

procedure TImageNamesTest.AutoFillWithTwoCollectionsAtOneEpoch;
var
  other: TTyImageCollection;
begin
  { Two collections made the same way are at the same count of changes: that says nothing about
    their names. }
  other := TTyImageCollection.Create(nil);
  try
    FColl.AddBitmap('a', FPics[1]);
    FColl.AddBitmap('b', FPics[1]);
    other.AddBitmap('c', FPics[1]);
    other.AddBitmap('d', FPics[1]);
    FList.AutoFill := True;
    FList.Collection := FColl;
    AssertEquals('the one''s names', 'a,b', FList.Names.CommaText);
    FList.Collection := other;
    AssertEquals('the other''s names', 'c,d', FList.Names.CommaText);
    FList.Collection := nil;
    AssertEquals('none', 0, FList.Names.Count);
    FList.Collection := FColl;
    AssertEquals('and back', 'a,b', FList.Names.CommaText);
  finally
    FList.Collection := nil;
    other.Free;
  end;
end;

function TImageNamesTest.SlotSizes: string;
var
  i, k: Integer;
  raw: TRawImage;
begin
  { The diagonal of a slot: how much of it is not clear. }
  Result := '';
  for i := 0 to FList.Count - 1 do
  begin
    TCustomImageList(FList).GetRawImage(i, raw);
    k := 0;
    while (k < 16) and (raw.Data[(k * 16 + k) * 4 + 3] <> 0) do Inc(k);
    Result := Result + Chr(Ord('a') + k div 4 - 1);
  end;
end;

procedure TImageNamesTest.SwapsTheFirstTwo(Sender: TObject);
begin
  FList.RemoveHandlerOnChange(@SwapsTheFirstTwo);
  FList.Names.Exchange(0, 1);
end;

procedure TImageNamesTest.TheSlotsFollowNamesThatChangePlaces;
var
  bmp: TBGRABitmap;
  i: Integer;
begin
  for i := 1 to 3 do
  begin
    bmp := TBGRABitmap.Create(16, 16);
    bmp.FillRect(0, 0, i * 4, i * 4, BGRA(10, 20, 30, 255), dmSet);
    FColl.AddBitmap(Chr(Ord('a') + i - 1), bmp);
    bmp.Free;
  end;
  FList.Collection := FColl;
  FList.Names.CommaText := 'a,b,c,c';
  AssertEquals('to begin with', 'abcc', SlotSizes);
  FList.Names.Exchange(0, 2);
  AssertEquals('exchanged', 'cbac', SlotSizes);
  TStringList(FList.Names).Sort;
  AssertEquals('sorted', 'abcc', SlotSizes);
  FList.Names.BeginUpdate;
  FList.Names.Delete(1);
  FList.Names.Add('c');
  FList.Names.EndUpdate;
  AssertEquals('one deleted, one added', 'accc', SlotSizes);
  FList.Names[2] := 'b';
  AssertEquals('one changed', 'acbc', SlotSizes);
  FList.Names.Insert(1, 'b');
  AssertEquals('one inserted', 'abcbc', SlotSizes);
end;

procedure TImageNamesTest.AlsoWhenAHandlerChangesThem;
begin
  TheSlotsFollowNamesThatChangePlaces;
  FList.Names.CommaText := 'a,b,c';
  FList.AddHandlerOnChange(@SwapsTheFirstTwo);
  FList.Names.Add('c');
  AssertEquals('swapped by the handler that was told of the fourth', 'b,a,c,c', FList.Names.CommaText);
  AssertEquals('and so are the slots', 'bacc', SlotSizes);
end;

procedure TImageNamesTest.ANameTakenOffTheListIsForgotten;
begin
  StepsToAdd(0, 6, False);
  FList.Collection := FColl;
  FList.Names.CommaText := 'n0,n1,n2';
  FList.Names.CommaText := 'n3,n4,n5';
  FHeard := 0;
  FList.AddHandlerOnChange(@ListHeard);
  FColl.AddBitmap('n1', FPics[2]);
  AssertEquals('an image the list no longer shows', 0, FHeard);
  FColl.AddBitmap('n4', FPics[2]);
  AssertEquals('one it does', 1, FHeard);
end;

procedure TImageNamesTest.AmongManyChangesTheOneThatCountsIsFound;
begin
  { The names are kept in the order they changed in. In one bracket the image the list shows
    changes first, and then two others by turns. }
  StepsToAdd(0, 6, False);
  FList.Collection := FColl;
  FList.Names.CommaText := 'n2';
  FHeard := 0;
  FList.AddHandlerOnChange(@ListHeard);
  FColl.BeginUpdate;
  FColl.AddBitmap('n2', FPics[4]);
  FColl.AddBitmap('n0', FPics[2]);
  FColl.AddBitmap('n1', FPics[2]);
  FColl.AddBitmap('n0', FPics[3]);
  FColl.EndUpdate;
  AssertEquals('heard', 1, FHeard);
  FColl.BeginUpdate;
  FColl.AddBitmap('n4', FPics[2]);
  FColl.AddBitmap('n5', FPics[2]);
  FColl.AddBitmap('n4', FPics[3]);
  FColl.EndUpdate;
  AssertEquals('and this is none of its business', 1, FHeard);
end;

initialization
  RegisterTest(TImageNamesTest);
end.
