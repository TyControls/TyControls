unit tyControls.PictureCache;
{$mode objfpc}{$H+}

{ The pictures an image collection and an image list have rendered, kept so that the next paint
  finds them (#681).

  WHAT IS KEPT. A picture is known by what it shows: a name, a size, a colour and where it comes
  from. The owner says what the last two mean; the collection leaves them at 0.

  HOW MUCH. What is on the screen has to stay, however many pictures that is: a cache a little
  smaller than one frame loses each picture just before it is needed again, and then every paint
  renders all of them. So the bound is the memory, and it is one a screen can hardly fill:
  TyPictureCacheBytes is a screen of 3840 x 2160 covered with pictures edge to edge. The number
  is bounded as well (TyPictureCacheCount), for an owner that promises one. Past either, the
  picture used longest ago goes.

  WHAT IT COSTS. A picture is found through a hash of its key, without building a string, and the
  order of use is a chain through the entries: neither finding nor dropping one takes longer when
  there are more of them. The pictures of one name are chained as well: when an image changes, its
  own pictures go and the others stay (#682).

  The pictures belong to the cache. What Find and Add hand out is BORROWED: it is good until the
  next call, is not to be freed, and is not to be changed. Main thread only, like the controls
  that draw from it. }

interface

uses
  Generics.Collections, BGRABitmap, BGRABitmapTypes, tyControls.Types;

const
  { The most a cache holds unless its owner says otherwise. The number is what a screen of
    1920 x 1080 takes of pictures of 16 pixels, the memory what one of 3840 x 2160 takes of any. }
  TyPictureCacheCount = 8192;
  TyPictureCacheBytes = 32 * 1024 * 1024;
  { What an entry takes besides its pixels: the bitmap object and its place in the cache. }
  TyPictureCacheOverhead = 768;

type
  TTyPictureCache = class
  private type
    TNode = class
      Hash: Cardinal;
      Name: string;
      Size, Source: Integer;
      Color: TTyColor;
      Bmp: TBGRABitmap;            { owned }
      Bytes: Int64;
      Next: TNode;                 { in the same bucket }
      Newer, Older: TNode;         { by use }
      Fellow, Before: TNode;       { of the same name }
    end;
    TNodes = array of TNode;
  private
    FBuckets: TNodes;              { as many as a power of two }
    FNewest, FOldest: TNode;
    FOfName: specialize TDictionary<string, TNode>;   { a name -> one of its pictures }
    FCount, FMaxCount: Integer;
    FBytes, FMaxBytes: Int64;
    procedure SetMaxCount(AValue: Integer);
    procedure SetMaxBytes(AValue: Int64);
    function Lookup(const AName: string; ASize, ASource: Integer; AColor: TTyColor;
      out AHash: Cardinal): TNode;
    procedure Unchain(ANode: TNode);
    procedure MakeNewest(ANode: TNode);
    procedure Drop(ANode: TNode);
    { Drop the oldest until ACount more pictures of ABytes in all fit. }
    procedure MakeRoom(ACount: Integer; ABytes: Int64);
    procedure Grow;
  public
    constructor Create(AMaxCount: Integer = TyPictureCacheCount;
      AMaxBytes: Int64 = TyPictureCacheBytes);
    destructor Destroy; override;
    { The picture, or nil. It counts as a use. }
    function Find(const AName: string; ASize: Integer; ASource: Integer = 0;
      AColor: TTyColor = 0): TBGRABitmap;
    { True when it is kept. Not a use. }
    function Holds(const AName: string; ASize: Integer; ASource: Integer = 0;
      AColor: TTyColor = 0): Boolean;
    { Keep ABmp, which is the cache's from here on, whatever happens: use the bitmap that comes
      back instead (TyPictureToKeep). It is there until the next call even when it alone is more
      than the bounds allow. A picture already kept under this key is replaced. }
    function Add(ABmp: TBGRABitmap; const AName: string; ASize: Integer; ASource: Integer = 0;
      AColor: TTyColor = 0): TBGRABitmap;
    { Drop every picture of the name AName. }
    procedure DropName(const AName: string);
    procedure Clear;
    property Count: Integer read FCount;
    { The pixels, and TyPictureCacheOverhead for each picture. }
    property Bytes: Int64 read FBytes;
    { Lowering either drops the oldest now. At least 1. }
    property MaxCount: Integer read FMaxCount write SetMaxCount;
    property MaxBytes: Int64 read FMaxBytes write SetMaxBytes;
  end;

{ FOR THE TESTS: entries looked at, by every cache, to find one or to take one out. }
var
  TyPictureCacheSteps: Int64 = 0;

implementation

uses
  tyControls.PlatformWS;

const
  cFirstBuckets = 64;

{ FNV-1a over the whole key. The multiplication is meant to overflow. }
{$PUSH}{$Q-}{$R-}
function HashOf(const AName: string; ASize, ASource: Integer; AColor: TTyColor): Cardinal;
const
  cPrime = Cardinal(16777619);
var
  i: Integer;
begin
  Result := Cardinal(2166136261);
  for i := 1 to Length(AName) do
    Result := (Result xor Ord(AName[i])) * cPrime;
  Result := (Result xor Cardinal(ASize)) * cPrime;
  Result := (Result xor Cardinal(ASource)) * cPrime;
  Result := (Result xor Cardinal(AColor)) * cPrime;
  { the buckets go by the low bits, and a colour differs in its high ones }
  Result := Result xor (Result shr 15);
end;
{$POP}

constructor TTyPictureCache.Create(AMaxCount: Integer; AMaxBytes: Int64);
begin
  inherited Create;
  FOfName := specialize TDictionary<string, TNode>.Create;
  FMaxCount := AMaxCount;
  if FMaxCount < 1 then FMaxCount := 1;
  FMaxBytes := AMaxBytes;
  if FMaxBytes < 1 then FMaxBytes := 1;
end;

destructor TTyPictureCache.Destroy;
begin
  Clear;
  FOfName.Free;
  inherited Destroy;
end;

procedure TTyPictureCache.Clear;
var
  node, older: TNode;
begin
  node := FNewest;
  FBuckets := nil;
  FNewest := nil;
  FOldest := nil;
  FCount := 0;
  FBytes := 0;
  FOfName.Clear;
  while node <> nil do
  begin
    older := node.Older;
    node.Bmp.Free;
    node.Free;
    node := older;
  end;
end;

function TTyPictureCache.Lookup(const AName: string; ASize, ASource: Integer;
  AColor: TTyColor; out AHash: Cardinal): TNode;
begin
  AHash := HashOf(AName, ASize, ASource, AColor);
  if FCount = 0 then Exit(nil);
  Result := FBuckets[AHash and Cardinal(High(FBuckets))];
  while Result <> nil do
  begin
    Inc(TyPictureCacheSteps);
    if (Result.Hash = AHash) and (Result.Size = ASize) and (Result.Source = ASource)
       and (Result.Color = AColor) and (Result.Name = AName) then Exit;
    Result := Result.Next;
  end;
end;

procedure TTyPictureCache.Unchain(ANode: TNode);
begin
  if ANode.Newer <> nil then ANode.Newer.Older := ANode.Older else FNewest := ANode.Older;
  if ANode.Older <> nil then ANode.Older.Newer := ANode.Newer else FOldest := ANode.Newer;
  ANode.Newer := nil;
  ANode.Older := nil;
end;

procedure TTyPictureCache.MakeNewest(ANode: TNode);
begin
  ANode.Older := FNewest;
  if FNewest <> nil then FNewest.Newer := ANode;
  FNewest := ANode;
  if FOldest = nil then FOldest := ANode;
end;

procedure TTyPictureCache.Drop(ANode: TNode);
var
  slot: Integer;
  node: TNode;
begin
  slot := ANode.Hash and Cardinal(High(FBuckets));
  if FBuckets[slot] = ANode then
    FBuckets[slot] := ANode.Next
  else
  begin
    node := FBuckets[slot];
    while node.Next <> ANode do
    begin
      Inc(TyPictureCacheSteps);
      node := node.Next;
    end;
    node.Next := ANode.Next;
  end;
  Unchain(ANode);
  if ANode.Fellow <> nil then ANode.Fellow.Before := ANode.Before;
  if ANode.Before <> nil then
    ANode.Before.Fellow := ANode.Fellow
  else if ANode.Fellow <> nil then
    FOfName.AddOrSetValue(ANode.Name, ANode.Fellow)
  else
    FOfName.Remove(ANode.Name);
  Dec(FCount);
  Dec(FBytes, ANode.Bytes);
  ANode.Bmp.Free;
  ANode.Free;
end;

procedure TTyPictureCache.DropName(const AName: string);
var
  node, next: TNode;
begin
  if (FCount = 0) or not FOfName.TryGetValue(AName, node) then Exit;
  while node <> nil do
  begin
    next := node.Fellow;
    Drop(node);
    node := next;
  end;
end;

procedure TTyPictureCache.MakeRoom(ACount: Integer; ABytes: Int64);
begin
  while (FOldest <> nil)
    and ((FCount + ACount > FMaxCount) or (FBytes + ABytes > FMaxBytes)) do
    Drop(FOldest);
end;

procedure TTyPictureCache.Grow;
var
  fresh: TNodes;
  node: TNode;
  slot: Integer;
begin
  if FBuckets = nil then
  begin
    SetLength(FBuckets, cFirstBuckets);
    Exit;
  end;
  if FCount < Length(FBuckets) then Exit;
  fresh := nil;
  SetLength(fresh, Length(FBuckets) * 2);
  node := FNewest;
  while node <> nil do
  begin
    slot := node.Hash and Cardinal(High(fresh));
    node.Next := fresh[slot];
    fresh[slot] := node;
    node := node.Older;
  end;
  FBuckets := fresh;
end;

procedure TTyPictureCache.SetMaxCount(AValue: Integer);
begin
  if AValue < 1 then AValue := 1;
  FMaxCount := AValue;
  MakeRoom(0, 0);
end;

procedure TTyPictureCache.SetMaxBytes(AValue: Int64);
begin
  if AValue < 1 then AValue := 1;
  FMaxBytes := AValue;
  MakeRoom(0, 0);
end;

function TTyPictureCache.Find(const AName: string; ASize, ASource: Integer;
  AColor: TTyColor): TBGRABitmap;
var
  node: TNode;
  hash: Cardinal;
begin
  node := Lookup(AName, ASize, ASource, AColor, hash);
  if node = nil then Exit(nil);
  if node <> FNewest then
  begin
    Unchain(node);
    MakeNewest(node);
  end;
  Result := node.Bmp;
end;

function TTyPictureCache.Holds(const AName: string; ASize, ASource: Integer;
  AColor: TTyColor): Boolean;
var
  hash: Cardinal;
begin
  Result := Lookup(AName, ASize, ASource, AColor, hash) <> nil;
end;

function TTyPictureCache.Add(ABmp: TBGRABitmap; const AName: string; ASize, ASource: Integer;
  AColor: TTyColor): TBGRABitmap;
var
  node, old: TNode;
  hash: Cardinal;
  slot: Integer;
begin
  Result := TyPictureToKeep(ABmp);
  node := nil;
  try
    old := Lookup(AName, ASize, ASource, AColor, hash);
    if old <> nil then Drop(old);
    node := TNode.Create;
    node.Hash := hash;
    node.Name := AName;
    node.Size := ASize;
    node.Source := ASource;
    node.Color := AColor;
    node.Bmp := Result;
    node.Bytes := Int64(Result.NbPixels) * SizeOf(TBGRAPixel) + TyPictureCacheOverhead;
    { Room first, so that it is never this one that goes. }
    MakeRoom(1, node.Bytes);
    Grow;
    if not FOfName.TryGetValue(AName, old) then old := nil;
    FOfName.AddOrSetValue(AName, node);
  except
    node.Free;
    Result.Free;
    raise;
  end;
  node.Fellow := old;
  if old <> nil then old.Before := node;
  slot := hash and Cardinal(High(FBuckets));
  node.Next := FBuckets[slot];
  FBuckets[slot] := node;
  MakeNewest(node);
  Inc(FCount);
  Inc(FBytes, node.Bytes);
end;

end.
