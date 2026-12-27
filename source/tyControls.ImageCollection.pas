unit tyControls.ImageCollection;
{$mode objfpc}{$H+}

{ TTyImageCollection + TTyVirtualImageList — the RASTER companion to the icon
  font (tyControls.IconFont), and the one image list every control here takes.

  TTyImageCollection is a DPI-aware NAMED raster image store. You Add named
  images from a TBGRABitmap or a TPicture; the collection keeps each as one or
  more master bitmaps. Consumers then ask for a name at a target PIXEL size and
  get a bitmap scaled to that size (aspect preserved, centered on a transparent
  square) — so one master serves every DPI without the caller juggling per-size
  raster sets, and where several masters are authored for a name the closest one
  is picked before scaling. It is a plain non-visual TComponent; headless-safe,
  no timers. It complements the vector icon font: photos / true-colour PNGs live
  here, monochrome scalable glyphs live in the icon font.

  §STORAGE / .lfm — the masters live in the published `Images` collection, and
  that collection IS the store: each TTyImageItem holds its pixels as a PNG in
  `PngBase64`, and the decoded TBGRABitmap hanging off it is a derived cache.
  So images dropped in at design time are saved into the .lfm and come back at
  run time, which is the whole point — before this the pixels lived only in a
  private TStringList and nothing survived a save.

  Why base64-PNG text and not LCL's binary blob. TCustomImageList streams its
  pixels through DefineProperties (imglist.pp:314) as an opaque `Bitmap`/`Data`
  hex run. We deliberately do not, for the same reason TTyTreeView's Items does
  not (commit a8d98b7): a pseudo-property is INVISIBLE TO THE IDE. Lazarus's LFM
  checker resolves every identifier in a .lfm against the class's published RTTI,
  and DefineProperties adds no RTTI — so the IDE rejects the whole form with
  "identifier Data not found in class ..." and offers to strip it. This library
  has already been bitten: examples/classic/demo/mainform.pas builds its NATIVE LCL tree
  in code, with a comment saying exactly that, because the streamed form would
  not open. Every property in this unit's streaming path is therefore a real
  published property with real RTTI, and nothing anywhere calls DefineProperties.
  The cost is size — base64 is 4/3 of the PNG, and an icon set is not three tree
  nodes — and the gain is a form that opens, an item-level diff that shows WHICH
  icon changed, and the stock collection editor for free.

  §MULTI-RESOLUTION — a name may appear on SEVERAL items, each a master authored
  at a different size; the format is identical whether a name has one master or
  five, so nothing about the .lfm changes when a second resolution is added. At
  render time GetBitmap picks the smallest master that is still at least the
  requested size (falling back to the largest available), then scales THAT. This
  is what makes a HiDPI render sharp: a 32px request against a 16px and a 48px
  master downsamples the 48 rather than doubling the 16. `Count` counts distinct
  NAMES, not masters — Images.Count is the master count.

  Scaled renders are CACHED per (name, sizePx) in a TTyPictureCache, which holds a screenful
  of any icons and is bounded in memory (or in number, by a CacheCapacity the application
  sets), the least recently used going first; a mutation drops the renders of the names it
  can have changed. Two accessors sit on that cache:
    * GetBitmap       — a caller-OWNED copy. Free it; mutating it (e.g. tinting via
                        TyTintBitmapAlpha) is safe and cannot reach the cache.
    * GetCachedBitmap — a BORROWED reference. Never free it, never mutate it, don't
                        hold it across another call. Allocation-free, so this is the
                        one paint code should use to blit an icon.
  Neither is thread-safe; both assume the LCL main thread, like the controls that
  consume them.

  §THREE LAYERS — a store holds artwork (TTyImageCollection here, TTyIconFont and
  the bundled packs for vector glyphs); a LIST puts names over a store in an order
  (TTyVirtualImageList, below); a control's `Images` points at a list and picks an
  icon by ImageName or ImageIndex. Controls never point at a store.

  TTyVirtualImageList is that list: ordered names that REFERENCE a collection
  and/or an icon font, each item rendered on demand at the consumer's exact pixel
  size. It IS a TCustomImageList (see the class comment), so a stock LCL control
  takes it too; for those it also keeps a baked raster set. AutoFill makes it
  expose every name of its collection, in collection order. It observes both
  sources: an image added, renamed, re-drawn or removed in the collection, or an
  edited font, reaches the list and, through the list's TChangeLink, every control
  showing it -- no Refill by hand. A FreeNotification nils a reference to a source
  that is freed first. }

interface

uses
  Generics.Collections,   { first: it has a TCollectionNotification of its own }
  Classes, SysUtils, Graphics, ImgList, LCLType, base64, LazMethodList,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Component, tyControls.IconFont, tyControls.PictureCache,
  tyControls.StrConsts;

{ Recolor a BGRA icon bitmap's RGB to AColor while KEEPING its alpha (antialiased edges
  included), so an icon authored as an opaque alpha mask takes on any theme text color.
  In-place; a nil / empty bitmap is a no-op. }
procedure TyTintBitmapAlpha(ABmp: TBGRABitmap; AColor: TTyColor);

{ The .lfm payload codec, exported because the design-time editor encodes with it and
  because a round trip is only assertable if both halves are reachable from a test.
  All are BGRA-native and none touches TPicture — see the black-bitmap note on TTyImageItem.

  Encode ABmp as a base64 PNG; '' for a nil / empty bitmap. }
function TyBitmapToPngBase64(ABmp: TBGRABitmap): string;
{ The payload for the picture in AStream, from its position to its end. A PNG goes in byte for
  byte, whatever it holds beside the pixels: it is neither decoded nor compressed again. Any
  other format BGRABitmap reads is decoded and becomes a PNG (a BMP as it is: no colour of it
  turns transparent, as TPicture has it). Raises when it is no picture, or a damaged one. }
function TyStreamToPngBase64(AStream: TStream): string;
{ Decode a base64 PNG into a NEW caller-owned bitmap; nil when AText is empty or does
  not decode. Never raises — a mangled .lfm payload must not stop a form from loading. }
function TyPngBase64ToBitmap(const AText: string): TBGRABitmap;

const
  { Default number of (name, sizePx) renders the collection keeps alive: more than a screen
    shows, because a cache smaller than one frame renders the whole frame at every paint
    (#681). While CacheCapacity is left here the memory is the bound that counts,
    TyPictureCacheBytes for one collection. }
  TyImageCacheDefaultCapacity = TyPictureCacheCount;

  { How much of the decoded masters a collection keeps (#686). A picture is shown at the size
    it is shown at, which is what the render cache holds; the original is wanted again only for
    another size. This much is a thousand icons, or thirty pictures of 256 pixels. }
  TyImageOriginalsBytes = 8 * 1024 * 1024;

  { How many rendered icon-font glyphs a TTyVirtualImageList keeps, each one (name, size,
    colour), as long as they take no more than TyPictureCacheBytes. Past either the least
    recently used goes, and is rendered again when next asked for. }
  TyGlyphCacheCapacity = TyPictureCacheCount;

  { How much of an icon's alpha survives the ghosted draw. 96/255 is faint enough to read
    as "unavailable" and solid enough that the glyph is still identifiable -- an icon you
    cannot recognise says "broken", not "disabled". The default of
    TTyVirtualImageList.DisabledOpacity (#421), which a list can change for its own images. }
  TyGhostedAlpha = 96;

type
  TTyImageCollection = class;
  TTyCustomImageCollection = class;
  TTyImageItem = class;

  { Internal: what a collection knows about one image NAME. It is made for the first item that
    takes the name and lives as long as the collection, so an item can hold on to the one of its
    own name, and going over the items compares no strings (#683). }
  TTyImageName = class
  private
    FName: string;
    { The ChangeStamp of the last mutation that could change what the name draws. ChangeStamp
      alone cannot answer "is this baked slot still right?": adding a NEW image bumps it too, and
      a list refilled every time that happened would be quadratic in the natural loop of adding an
      image and then its name. }
    FStamp: Cardinal;
    { The names by FStamp, the newest first: what changed since a stamp is the start of it. }
    FOlder, FNewer: TTyImageName;
    { Of the names as SyncNames last found them. One that is not of the current pass has no item. }
    FPass: Cardinal;
    FIndex: Integer;                     // among the distinct names, by first appearance
    FMasters: array of TTyImageItem;     // the items that carry it, in the collection's order
    FMasterCount, FMastersBefore: Integer;
  end;

  { ONE authored master: a name plus its pixels, held as a base64-encoded PNG.
    PngBase64 is the single source of truth — Master is decoded FROM it and
    cached, never the other way round, so what a running program draws is
    byte-for-byte what a save would write. (Seeding the decoded bitmap straight
    from the caller's TBGRABitmap would be faster and would let in-memory and
    post-load pixels drift apart if the codec were ever not an identity; one
    source of truth costs an encode+decode per Add, which is not a hot path.)

    The collection does not draw from Master. Decoded, a picture takes several
    times its PNG -- 256 pixels square a quarter of a megabyte -- so it decodes for
    itself and keeps only what it decoded last (OriginalOf, #686). }
  TTyImageItem = class(TCollectionItem)
  private
    FImageName: string;
    FNameInfo: TTyImageName;   // the owning collection's, for FImageName; nil: not looked up yet
    FPngBase64: string;
    FMaster: TBGRABitmap;   // owned; decoded from FPngBase64 for a reader of Master, else nil
    FTried, FDecodes: Boolean;   // whether FPngBase64 decodes, once it was tried
    FMeasured: Boolean;     // FWidth and FHeight are known
    FWidth, FHeight: Integer;
    procedure SetImageName(const AValue: string);
    procedure SetPngBase64(const AValue: string);
    { The payload is another one: what is known of the old one goes. }
    procedure DropDecoded;
    { The payload as a new bitmap, the caller's; nil when it is empty or damaged. Notes which. }
    function Decode: TBGRABitmap;
    { Find out the picture's size: from the PNG's header when there is one, else by decoding. }
    procedure Measure;
    function GetMaster: TBGRABitmap;
    { Tell the owning collection that what AName draws may have changed. }
    procedure NoteNameTouched(const AName: string);
    { The collection component this item belongs to, or nil. }
    function OwnerCollection: TTyCustomImageCollection;
  protected
    function GetDisplayName: string; override;
    { Moving a master can change which of two same-size masters a name picks. }
    procedure SetIndex(Value: Integer); override;
    { Leaving a collection -- also by being freed -- is one change, heard when the item is out. }
    procedure SetCollection(Value: TCollection); override;
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(ASource: TPersistent); override;

    { Replace this master's pixels from ABmp. A PNG copy is encoded, so the caller
      keeps ownership of theirs. A nil / empty ABmp clears the payload. }
    procedure SetBitmap(ABmp: TBGRABitmap);
    { Replace this master's pixels with the picture in AStream (TyStreamToPngBase64: a PNG
      stays as it is). Raises when there is none, and the item keeps what it had. }
    procedure LoadFromStream(AStream: TStream);

    { The decoded master — a BORROWED reference owned by this item. nil when the
      payload is empty OR could not be decoded. Do not free it; it dies with the
      item or when PngBase64 is reassigned. Reading it decodes the picture and keeps
      it that long, so to list many images ask for their size and IsDecodable. }
    property Master: TBGRABitmap read GetMaster;

    { A pure query: True when PngBase64 is non-empty AND decodes to a usable bitmap.
      It is False for BOTH "empty" and "corrupt" — so it does not separate them on its
      own; the PAIR does. `PngBase64 <> ''` with IsDecodable False means a MANGLED
      payload (a .lfm whose base64 a bad merge or a hand edit broke), which renders as
      a blank square rather than raising and is otherwise completely invisible. Master
      cannot be used for this: it returns nil in both cases. Decodes on first call. }
    function IsDecodable: Boolean;

    { The master's size in pixels, 0 when there is no usable master. A PNG says it in its
      first bytes, so asking does not decode it -- and so a payload damaged further on has a
      size until something tried to decode it (IsDecodable does). }
    function MasterWidth: Integer;
    function MasterHeight: Integer;
    { The master's edge — Max(MasterWidth, MasterHeight), which is what the resolution
      pick compares. }
    function MasterSize: Integer;
  published
    { The image key. NOT unique: several items may share a name, one per authored
      resolution (see §MULTI-RESOLUTION). Case-sensitive, like every lookup here. }
    property ImageName: string read FImageName write SetImageName;
    { The master's pixels: a PNG, base64-encoded. Readable and diffable in the
      .lfm on purpose — see the format note in the unit header. }
    property PngBase64: string read FPngBase64 write SetPngBase64;
  end;

  { The masters. Order is authoring order; Count is the number of MASTERS, which
    is only the number of images when every name has exactly one. }
  TTyImageItems = class(TCollection)
  private
    FOwner: TTyCustomImageCollection;
    function GetItem(AIndex: Integer): TTyImageItem;
    procedure SetItem(AIndex: Integer; AValue: TTyImageItem);
  protected
    function GetOwner: TPersistent; override;
    { Both funnel into the owner's Changed, so ANY route into the store — the
      Object Inspector, the .lfm reader, Add/Clear, a direct Items[i].PngBase64 —
      invalidates the render cache and the name index. }
    procedure Notify(AItem: TCollectionItem; AAction: TCollectionNotification); override;
    procedure Update(AItem: TCollectionItem); override;
  public
    constructor Create(AOwner: TTyCustomImageCollection);
    { Bracket the owner too, so Assign (the collection editor's commit), the .lfm reader and
      a caller's own batch tell the owner's observers once, at the end, rather than per item. }
    procedure BeginUpdate; override;
    procedure EndUpdate; override;
    function Add: TTyImageItem;
    property Items[AIndex: Integer]: TTyImageItem read GetItem write SetItem; default;
  end;

  TTyCustomImageCollection = class(TTyComponent)
  private
    FImages: TTyImageItems;   // THE store: every master, streamed to the .lfm
    { Every name an item ever had here, looked up byte by byte: case matters. }
    FNameInfos: specialize TObjectDictionary<string, TTyImageName>;
    FNewestName: TTyImageName;  // the start of the FStamp chain
    FNames: array of TTyImageName;  // the distinct names in first-appearance order; lazy
    FNameCount: Integer;
    FNamesPass: Cardinal;     // counts the runs of SyncNames
    { Bumped when SyncNames finds other names than before, unless new ones only came at the end:
      while it stands, whoever copied the first names has nothing to compare. }
    FNamesEpoch: Cardinal;
    FNamesStamp: Cardinal;    // the FChangeStamp FNames was built at
    FChangeStamp: Cardinal;   // bumped by every mutation; see Changed
    FCache: TTyPictureCache;    // the masters scaled, by name and size
    FCacheCapacity: Integer;
    FOriginals: TTyPictureCache;   // masters decoded lately, by item (OriginalOf)
    FNamedChange: Boolean;    // the next Changed is about names NameTouched has been told of
    { Observers (a TTyVirtualImageList over this collection). ChangeStamp alone made every
      consumer poll, so a list filled before an image was added or re-drawn kept showing the
      old set until something else happened to it -- at design time, until the form was
      reopened. Multicast for the reason TTyIconFont gives. }
    FChangeHandlers: TMethodList;
    FUpdateDepth: Integer;      // BeginUpdate nesting; observers hear at the outermost EndUpdate
    FChangePending: Boolean;    // a change happened while bracketed or loading
    { Tell the observers, unless inside a bracket or a load: then remember it. }
    procedure NotifyChange;
    procedure SetImages(AValue: TTyImageItems);
    { What is known of AName; made when it is new. AName is not ''. }
    function NameInfo(const AName: string): TTyImageName;
    { Rebuild FNames, and each name's masters, from FImages when a mutation has staled them. }
    procedure SyncNames;
    { AName with its masters as they are now, or nil when no item carries it. }
    function FindName(const AName: string): TTyImageName;
    { The one master of AName from here on is APayload (the body of AddBitmap and its kin). }
    procedure PutImage(const AName, APayload: string);
    { Delete the masters of AName, or with AEdge only those of that size. Returns the place in
      Images of the name's first master, before that; -1 when the name is new. }
    function RemoveMasters(const AName: string; AEdge: Integer = -1): Integer;
    { The master to scale for (AName, ASizePx): the SMALLEST authored master whose
      edge is still >= ASizePx, else the largest available. nil when the name has no
      usable master; what is returned decodes. See §MULTI-RESOLUTION. }
    function PickMaster(const AName: string; ASizePx: Integer): TTyImageItem;
    { AItem's picture decoded, or nil when it is empty or damaged. BORROWED, until the next
      call: the ones used last are kept, up to TyImageOriginalsBytes, the others decoded
      again. }
    function OriginalOf(AItem: TTyImageItem): TBGRABitmap;
    { AItem's payload is another one, or AItem leaves. }
    procedure DropOriginal(AItem: TTyImageItem);
    { Scale the picked master for AName into an ASizePx square. Caller owns the
      result. Assumes ASizePx >= 1. }
    function RenderMaster(const AName: string; ASizePx: Integer): TBGRABitmap;
    procedure SetCacheCapacity(AValue: Integer);
    { Record a mutation that can change what AName draws: its renders go, and ChangeStamp is
      bumped as well. }
    procedure NameTouched(const AName: string);
    { AInfo's name changed now. }
    procedure StampName(AInfo: TTyImageName);
    { Changed, when every name it can be about has been through NameTouched. }
    procedure NamedChange;
  protected
    { Invalidates the render cache -- all of it, unless the collection itself knows which names
      the change is about -- and tells the observers (see AddHandlerOnChange). Call after any
      change to the stored masters; descendants overriding this must call inherited. }
    procedure Changed; virtual;
    { A change made while the .lfm was being read is announced once, here. }
    procedure Loaded; override;
    { A freed observer leaves the change list (it asked for a free notification). }
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    { Observe changes to what this collection holds: an image added, removed, renamed or given
      new pixels, Clear. A TTyVirtualImageList over the collection subscribes itself; that is
      how a list follows an edited collection without a Refill. Fired once per change, or once
      per BeginUpdate/EndUpdate bracket, and once after a load. An observer that is a
      TComponent should also call FreeNotification on the collection, so a freed observer is
      taken off; or remove itself in its destructor. }
    procedure AddHandlerOnChange(const AHandler: TNotifyEvent; AsFirst: Boolean = False);
    procedure RemoveHandlerOnChange(const AHandler: TNotifyEvent);
    procedure RemoveAllHandlersOfObject(AnObject: TObject);
    { Bracket a batch of changes so observers hear about it once, at the outermost EndUpdate.
      AddBitmap, AddMasterBitmap, AddPicture, AddFile, AddStream, Clear and Images.Assign
      bracket themselves. }
    procedure BeginUpdate;
    procedure EndUpdate;

    { Add (or replace) the image AName from ABmp. Replaces EVERY master carrying
      AName, so a name added this way ends up single-resolution — that is the old
      contract and the common case. Use AddMasterBitmap to add a resolution rather
      than replace the name. The pixels are copied (encoded to PNG), so the caller
      keeps ownership of theirs. No-op when AName is '' or ABmp nil. A replaced name
      keeps its place in the collection's order (an AutoFill list's indices do not
      move); a new one goes at the end. AddMasterBitmap and AddPicture do the same. }
    procedure AddBitmap(const AName: string; ABmp: TBGRABitmap);

    { Add ABmp as an ADDITIONAL master for AName, keeping any already there, so a
      name can carry several authored resolutions. Order does not matter: the pick
      is by size, not by position. A master whose edge equals one already stored
      REPLACES it — two masters at the same size are indistinguishable to the pick
      and would just waste .lfm. The pixels are copied. No-op when AName is '' or
      ABmp nil. }
    procedure AddMasterBitmap(const AName: string; ABmp: TBGRABitmap);

    { How many authored masters carry AName. 0 when the name is absent. }
    function MasterCount(const AName: string): Integer;
    { The edge (Max(W,H)) of the master that a request for ASizePx would scale,
      or 0 when there is nothing to draw. This is the only external way to observe
      WHICH master was picked — the rendered square is ASizePx either way, so a
      pick regression is otherwise invisible. }
    function PickedMasterSize(const AName: string; ASizePx: Integer): Integer;
    { Add (or replace) the image AName built from APicture's current graphic. The
      caller keeps ownership of APicture. No-op when AName is '' or the picture is
      empty / has no graphic. }
    procedure AddPicture(const AName: string; APicture: TPicture);
    { Add (or replace) the image AName from a picture file, as AddBitmap does. A PNG is kept
      byte for byte, which takes a small part of the time of loading it into a TPicture or a
      TBGRABitmap and adding that; any other format BGRABitmap reads is decoded and stored as a
      PNG (a BMP as it is: AddPicture makes the colour of its lower left corner transparent, this
      does not). No-op when AName is '', as with the others.

      A file that is not there, is no picture or is damaged raises, as loading it into a TPicture
      would, and leaves the collection as it was. }
    procedure AddFile(const AName, AFileName: string);
    { The same from a stream, from its position to its end. AStream stays the caller's. }
    procedure AddStream(const AName: string; AStream: TStream);
    { Drop all images (frees every master). }
    procedure Clear;

    { Number of stored images. }
    function Count: Integer;
    { The name at AIndex, or '' when AIndex is out of range. }
    function NameOf(AIndex: Integer): string;
    { Index of the (case-sensitive) name AName, or -1 when absent. }
    function IndexOf(const AName: string): Integer;
    { True when AName is stored. }
    function Contains(const AName: string): Boolean;

    { Return a NEW caller-owned bitmap: the master for AName scaled to fit an
      ASizePx square (aspect preserved, centered on a transparent background).
      Returns an empty transparent square when AName is missing (never nil, never
      raises). ASizePx <= 0 is clamped to a 1px square.

      The scale is served from the render cache, so repeated calls cost one
      allocation + copy rather than a fresh rmFineResample. The COPY is what makes
      it safe to mutate the result in place (see TyTintBitmapAlpha). When you only
      need to blit, prefer GetCachedBitmap and skip the copy entirely. }
    function GetBitmap(const AName: string; ASizePx: Integer): TBGRABitmap;

    { The cached render of AName at ASizePx — a BORROWED reference owned by this
      collection. The caller must NOT Free it and must NOT modify its pixels; it
      stays valid until the next mutation (ChangeStamp bump) or until evicted by a
      later GetCachedBitmap / CacheCapacity change, so blit it and drop it.

      Returns nil when there is nothing to draw (AName missing). Unlike GetBitmap
      this allocates nothing on a cache hit, which is the point: a repaint that
      blits N icons does no per-icon allocation and no per-icon resample.
      ASizePx <= 0 is clamped to a 1px square. }
    function GetCachedBitmap(const AName: string; ASizePx: Integer): TBGRABitmap;

    { Number of cached (name, sizePx) renders currently held. Diagnostics / tests. }
    function CacheCount: Integer;
    { True when (AName, ASizePx) is currently cached. A pure query: unlike
      GetCachedBitmap it does NOT count as a use, so it cannot disturb the LRU
      order. Diagnostics / tests. }
    function IsCached(const AName: string; ASizePx: Integer): Boolean;

    { The memory of the decoded masters kept for the next render. Diagnostics / tests. }
    function OriginalsBytes: Int64;

    { Bumped on every mutation (AddBitmap / AddPicture / Clear). Consumers that
      cache anything derived from this collection can compare it to detect staleness.
      Wraps at 2^32 mutations.
      Named ChangeStamp, not Version: TTyComponent publishes `Version: string` = the
      LIBRARY version, and one name carrying two unrelated meanings on the same class
      is a trap — code would read the counter while the Object Inspector showed the
      library string. (Was `Version: Cardinal` up to 2.2.x.) }
    property ChangeStamp: Cardinal read FChangeStamp;
    { Upper bound on cached renders; least-recently-used entries are evicted past
      it. Lowering it evicts immediately. Values < 1 clamp to 1 (a cap of 0 would
      evict the very entry GetCachedBitmap is about to return). Public, not
      published: it is a memory knob with no visual effect, and publishing it would
      put a number in every .lfm that nobody authored.

      Left at TyImageCacheDefaultCapacity, the renders are also held to
      TyPictureCacheBytes of memory. Any other number is the application's own, and
      then the number is the only bound, whatever the renders take. }
    property CacheCapacity: Integer read FCacheCapacity write SetCacheCapacity;
    { The masters, and the .lfm's whole picture payload. The setter looks redundant
      — nothing "assigns a collection" — but TWriter.WriteProperty SKIPS a property
      with no setter, so without it the designer would save a form with no images
      at all and no error to explain it. That exact bug shipped once here already
      (commit 7d2c03d, the grid's Columns). The reader does not use the setter:
      vaCollection goes through ReadCollection. }
    property Images: TTyImageItems read FImages write SetImages;
  end;

  { TTyImageCollection publishes TTyCustomImageCollection's properties; everything lives in TTyCustomImageCollection. }
  TTyImageCollection = class(TTyCustomImageCollection)
  published
    property Version;
    property Images;
  end;

  { An ordered, NAME-keyed selection of icons -- and, because it descends from LCL's
    TCustomImageList, something a stock LCL control can consume directly.

    TWO HALVES, and both are needed. Its own consumers render ON DEMAND: RenderIndex(i, anyPx)
    rasterises a vector at exactly the size the paint asked for, at any DPI and any row height.
    LCL's interface cannot express that -- Count is a non-virtual property over a private field,
    the deepest Draw is bypassed whenever the canvas scale factor is not 1, and several
    consumers take the native handle instead of drawing at all -- so for LCL it ALSO keeps a
    baked set of rasters at registered widths. Descending costs the on-demand path nothing; the
    two are additive, which is the whole point.

    BAKED AT ONCE, not when somebody reads a slot, although this library's own controls never do
    (#688). LCL gives no notice of a read: TCustomImageList.GetBitmap, GetRawImage, GetIcon,
    GetFullBitmap and StretchDraw are not virtual, nor are the same methods of the resolution they
    pass the call to, and Assign reads the pixels of its source directly -- in Lazarus 3.0, 4.4
    and 5.0 alike. A TImage with Images set draws through StretchDraw. Only Draw, the handle and
    what is asked for by PPI could be caught, and a list that is right for those and blank for the
    others is worse than a slower one. So the filling is made cheap instead: BakeSlots.

    THREE INVARIANTS, each measured on a patched build rather than reasoned about:

    * Count means ONE thing. This class used to declare `function Count` returning Names.Count,
      which HIDES the inherited property with no diagnostic at all -- the same object answered
      2 through a TTyVirtualImageList reference and 0 through a TCustomImageList one. It is
      gone. The baked count is the count; where the NAME list is meant, Names.Count is spelled
      out.

    * The base width is registered FIRST. Count routes through GetResolution(FWidth), and
      GetResolution CREATES a resolution when that width is not registered -- one bounds check
      would then rescale every image (measured: ResolutionCount 2 -> 3 from a single Count).
      ApplySize registers the base width first, which makes Count a read.

    * DefaultSize and Width are the SAME state. They were two fields, and a patched build drew
      the same object at 20px through one reference type and 16px through the other -- silently,
      in the size a user actually sees. DefaultSize is now a view of Width. }
  TTyCustomVirtualImageList = class(TCustomImageList)
  private
    type
      { What a baked slot shows. }
      TSlot = record
        Name: string;
        Image: Boolean;     // the collection's image of that name
        Code: Cardinal;     // the font's glyph for this codepoint; 0: none
        Fellow: Integer;    // another slot of the same name, or -1
      end;
      TBakedWidth = record
        Width: Integer;
        Real: array of Boolean;   // by slot: rendered at this size
        Missing: Integer;         // how many are not
      end;
      { The slots to come: for each the present one it is taken from, or -1 to render it. }
      TSlotPlan = array of Integer;
  private
    FCollection: TTyCustomImageCollection;
    FIconFont: TTyCustomIconFont;
    FNames: TStrings;          // ordered image NAMES to expose (a TTyNameList, see the implementation)
    { IndexOf's answers: for a name in ASCII its lower case -> the first index, made for all names
      at the first question; for any other name the name itself, as it was asked for. Of the
      names at FIndexEdits (TTyNameList.Edits). }
    FIndexOf: specialize TDictionary<string, Integer>;
    FIndexEdits: Cardinal;
    { AutoFill, with FAutoKnown: FNames at FAutoEdits held the first names of the collection at
      its FAutoEpoch (FNamesEpoch), so while neither has moved there is nothing but new names to
      look at. }
    FAutoKnown: Boolean;
    FAutoEpoch, FAutoEdits: Cardinal;
    FBaseSize: Integer;        // the authoritative logical edge; Width mirrors it
    FMultiResolution: Boolean;
    { True while Refill runs, up to and including the EndUpdate that tells the consumers: a
      Refill asked for from in there is not run inside it (see Refill). }
    FFilling: Boolean;
    { A Refill asked for during a fill that needs one: run again once the fill is over. }
    FRefillAgain: Boolean;
    FFillCount: Integer;
    FGlyphColor: TTyColor;
    { The borrowed-bitmap contract of CachedIndex has to hold for glyphs too, and an icon
      font has no cache of its own to borrow from -- RenderGlyph mints a new bitmap every
      call. Keyed on (name, size, colour) and the source, which is ResolveSource's answer: 1 = a
      tinted collection image, 2 = a font glyph; + cDimmed: that picture dimmed for a disabled
      host (#652); + cGreyed: grey, but not dimmed (#763). A glyph is known by its codepoint as well, so mapping a name to another one
      asks for another picture; all of them belong to one FaceStamp of the font and are dropped
      together when it moves. }
    FGlyphCache: TTyPictureCache;
    FGlyphCacheVersion: Integer;
    { The collection ChangeStamp the images in the same cache belong to (TintImages, disabled
      hosts): the names changed since then lose theirs. }
    FTintCacheStamp: Cardinal;
    FAutoFill: Boolean;
    FTintImages: Boolean;
    { #421. How a disabled host shows this list's images: VCL TVirtualImageList's three. }
    FDisabledGrayscale: Boolean;
    FDisabledOpacity: Byte;
    FDisabledSuffix: string;
    { True while this list writes FNames itself (AutoFill): NamesChanged then knows the change
      is the collection's and not a caller's write it has to undo. }
    FSyncingNames: Boolean;
    { True while FNames is written by a caller that rebuilds everything itself right after
      (Loaded, SetCollection): NamesChanged then bakes nothing, so the list is filled once. }
    FQuietNames: Boolean;
    { What the baked side holds, so that a change renders the icons it reaches instead of
      clearing and rendering the whole list. That rebuild made a loop of N adds cost 2N^2 renders
      (#202), and one image replaced or one name inserted cost N (#682). FBakeValid is False from
      the start of a fill until it finishes, and after a source is freed: the slots then cannot
      be trusted and the next change rebuilds them. }
    FBakeValid: Boolean;
    FBaked: array of TSlot;
    FSlotOf: specialize TDictionary<string, Integer>;   // a name -> a slot that shows it
    FBakedStamp: Cardinal;        // the collection's ChangeStamp when the slots were baked
    FBakedFontVersion: Integer;   // the font's ChangeStamp when the slots were baked
    FBakedFace: Integer;          // and its FaceStamp
    { The widths registered with LCL, the base first and then each one that has been asked for,
      and which slots of it hold the icon rendered at that size (#627). What is not rendered yet
      in one of the others is a stretched copy. }
    FWidths: array of TBakedWidth;
    FSlotsRendered: Integer;
    FOnWidthForPPI: TCustomImageListGetWidthForPPI;
    { Observers. This list had NO change notification of any kind, and its FNames was a bare
      TStringList with no OnChange -- so anything holding rendered copies of these icons (the
      LCL bridge is the first, but a cache in a control is the same shape) had no way to learn
      that Names, Collection or IconFont had moved under it. Multicast rather than a single
      published OnChange, and for the reason TTyEdit records: a control assigning the published
      event would silently overwrite whatever the application had put there. }
    FChangeHandlers: TMethodList;
    procedure NamesChanged(Sender: TObject);
    procedure Changed;
    function GetDefaultSize: Integer;
    procedure SetDefaultSize(AValue: Integer);
    procedure SetMultiResolution(AValue: Boolean);
    function GetTyVersion: string;
    procedure ApplySize;
    procedure ReadDesignLeft(Reader: TReader);
    procedure WriteDesignLeft(Writer: TWriter);
    procedure ReadDesignTop(Reader: TReader);
    procedure WriteDesignTop(Writer: TWriter);
    procedure SwallowLegacyBlob(AStream: TStream);
    procedure SetCollection(AValue: TTyCustomImageCollection);
    procedure SetIconFont(AValue: TTyCustomIconFont);
    procedure SetGlyphColor(AValue: TTyColor);
    procedure SetNames(AValue: TStrings);
    procedure SetAutoFill(AValue: Boolean);
    procedure SetTintImages(AValue: Boolean);
    procedure SetDisabledGrayscale(AValue: Boolean);
    procedure SetDisabledOpacity(AValue: Byte);
    procedure SetDisabledSuffix(const AValue: string);
    { What the hosts drawing this list are told when only the disabled look changed: the
      baked rasters do not hold it, so nothing is re-baked. }
    procedure DisabledLookChanged;
    function NamesIsStored: Boolean;
    { AutoFill: make Names the collection's names, in its order. True when Names changed. }
    function SyncAutoFill: Boolean;
    { The collection or the icon font announced a change (their multicast change lists). }
    procedure SourceChanged(Sender: TObject);
    procedure DropGlyphCache;
    { The colour a font glyph is drawn in for a host that passes AInk: GlyphColor when it
      names one, else the host's ink, else opaque black. }
    function GlyphInk(AInk: TTyColor): TTyColor;
    { A kept picture, or nil. }
    function FindGlyph(ASource: Integer; const AName: string; ASizePx: Integer;
      AColor: TTyColor): TBGRABitmap;
    { The font glyph (ASource = 2) or the tinted collection image (ASource = 1) AName at
      ASizePx in AColor, from the glyph cache. Borrowed. }
    function CachedGlyph(ASource: Integer; const AName: string; ACode: Cardinal;
      ASizePx: Integer; AColor: TTyColor): TBGRABitmap;
    { True when every baked slot is still what its name draws, and the names only grew at the end. }
    function BakedSlotsStillStand: Boolean;
    { True when an image changed since the slots were baked whose name has one. }
    function AChangeReachedASlot: Boolean;
    { Bring FIndexOf up to date with the names. }
    procedure IndexNames;
    { Refill's body. Without AWhole it renders what changed since the slots were baked and keeps
      the rest, unless that is half of the list or more. }
    procedure Fill(AWhole: Boolean);
    { How the present slots become the ones the names ask for now, and how many have to be
      rendered. False when the present ones are nothing to go by. }
    function PlanSlots(out APlan: TSlotPlan; out ARenders: Integer): Boolean;
    { Put the slots together as APlan says, in every registered width. }
    procedure BuildSlots(const APlan: TSlotPlan);
    { Item AIndex as the baked side shows it, AWidth square, and what that is. Caller owns it. }
    function RenderSlot(AIndex, AWidth: Integer; out ASlot: TSlot): TBGRABitmap;
    { The same, into a slot's pixels as LCL stores them. }
    procedure RenderSlotTo(AIndex, AWidth: Integer; ADest: PRGBAQuad; out ASlot: TSlot);
    { Render the names from AFrom on into new slots, at the base size. Between BeginUpdate and
      EndUpdate. }
    procedure BakeSlots(AFrom: Integer);
    { Render the slots of the registered width AWidth that are still LCL's copies, stretched
      from the base size. }
    procedure BakeWidth(AWidth: Integer);
    procedure WidthAskedFor(Sender: TCustomImageList; AImageWidth, APPI: Integer;
      var AResultWidth: Integer);
    function GetBakedResolution(AImageWidth: Integer): TCustomImageListResolution;
    { Note that the slots, FBaked, show the names and the sources as they are now. AFrom: slots
      before it are already known by their names. }
    procedure NoteBaked(AFrom: Integer);
    { Which source owns AIndex: the collection when it HAS the name, else the icon font when
      it has the glyph, ACode then being its codepoint. }
    function ResolveSource(AIndex: Integer; out AName: string; out ACode: Cardinal): Integer;
    { The same question for a picture by NAME: 1 = the collection has it, 2 = the icon font
      does, 0 = neither. ResolveSource asks it for the item's name. }
    function SourceOfName(const AName: string; out ACode: Cardinal): Integer;
    { The picture AName of source ASource (SourceOfName's answer, as ACode) at ASizePx, as
      CachedIndex hands an item: in the host's ink where that source takes it. BORROWED; nil for
      none. }
    function CachedByName(ASource: Integer; const AName: string; ACode: Cardinal;
      ASizePx: Integer; AInk: TTyColor): TBGRABitmap;
    { The same picture rendered for the caller, who owns it. }
    function RenderByName(ASource: Integer; const AName: string; ASizePx: Integer;
      AInk: TTyColor): TBGRABitmap;
    { True when a picture of source ASource is drawn in the host's ink AInk (TakesHostInk's
      rule, by source). }
    function SourceTakesInk(ASource: Integer; AInk: TTyColor): Boolean;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Loaded; override;
    { The pixel blob TCustomImageList would stream, dropped outright rather than emptied --
      the body says why that distinction decides whether existing .lfm files get rewritten. }
    procedure DefineProperties(Filer: TFiler); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    { The image name at AIndex, or '' when AIndex is out of range. }
    function NameOf(AIndex: Integer): string;
    { Index of the (case-sensitive) name AName, or -1 when absent. }
    function IndexOf(const AName: string): Integer;
    { Render item AIndex from the Collection into an ASizePx square (aspect
      preserved, centered on transparent). Caller OWNS the returned bitmap. Never
      nil: an empty transparent square when Collection is unset, AIndex is out of
      range, or the name is missing. ASizePx <= 0 is clamped to a 1px square. }
    function RenderIndex(AIndex, ASizePx: Integer;
      AInk: TTyColor = TyGlyphColorDefault): TBGRABitmap;
    { The Collection's cached render of item AIndex at ASizePx — a BORROWED
      reference: do NOT Free it, do NOT modify its pixels, and do not hold it
      across another CachedIndex call. Returns nil when there is nothing to draw
      (no Collection, AIndex out of range, or the name is missing). This is the
      allocation-free path for paint code; use RenderIndex when you need to own or
      mutate the bitmap. ASizePx <= 0 is clamped to a 1px square.

      AInk, here and on RenderIndex and DrawIndex, is the ink of whoever is drawing: the
      colour of the text the icon sits beside, for that row's state. Only an item that
      TakesHostInk is drawn in it; every other item, and every item when AInk is left at
      TyGlyphColorDefault, comes out exactly as without it. }
    function CachedIndex(AIndex, ASizePx: Integer;
      AInk: TTyColor = TyGlyphColorDefault): TBGRABitmap;
    { True when item AIndex is drawn in the ink its host passes: an icon-font glyph -- or,
      with TintImages, an image from the Collection -- while GlyphColor is left at
      TyGlyphColorDefault. False for a Collection image without TintImages (it carries its
      own colours), for anything once GlyphColor names a colour, and for an index that draws
      nothing. }
    function TakesHostInk(AIndex: Integer): Boolean;
    { #421. The PAIRED disabled picture of item AIndex: its name with DisabledSuffix appended,
      when the Collection or the IconFont has a picture by that name ('save' ->
      'save_Disabled' for the suffix '_Disabled'); '' when there is none, when DisabledSuffix
      is '' (the default), or for an index out of range. The pair need not be in Names. }
    function DisabledNameOf(AIndex: Integer): string;
    { #421. Item AIndex as a DISABLED host shows it, an ASizePx square the caller owns; nil
      when there is nothing to draw. Every Ty control that draws an image of this list for a
      disabled (ghosted) row, item or button comes here, through the tyControls.ImageDraw
      helpers. In this order:
        * the paired picture (DisabledNameOf), drawn as it is -- it IS the disabled art --
          and in the host's ink where its source takes the ink (a font glyph, or a collection
          image with TintImages);
        * an item drawn in the host's ink AInk (TakesHostInk) as it is: the ink of a disabled
          row is already its disabled ink;
        * any other item faded to DisabledOpacity, and grey with DisabledGrayscale
          (TyDisableBitmap). }
    function RenderDisabledIndex(AIndex, ASizePx: Integer;
      AInk: TTyColor = TyGlyphColorDefault): TBGRABitmap;
    { The same picture BORROWED, as CachedIndex lends an enabled one: it is the list's (or the
      collection's) own, good until the next call, and must not be changed. AFade False (#763) is
      for a host that fades as a whole while it is disabled, its pictures with it: the pair or
      the grey picture, but at full strength, since DisabledOpacity would fade it a second time. }
    function CachedDisabledIndex(AIndex, ASizePx: Integer;
      AInk: TTyColor = TyGlyphColorDefault; AFade: Boolean = True): TBGRABitmap;
    { Paint item AIndex onto ACanvas at (AX, AY) at the list's DefaultSize.

      DELIBERATELY LCL's signature, argument for argument (imglist.pp:356
      `Draw(ACanvas: TCanvas; AX, AY, AIndex: Integer; AEnabled: Boolean = True)`).
      This method used to be Draw(ACanvas, AIndex, AX, AY, ASizePx) -- LCL's NAME with
      the index and the coordinates TRANSPOSED and a size appended. Every argument is an
      Integer, so the natural port of `Images.Draw(C, X, Y, Idx)` was to add the size and
      get `Draw(C, X, Y, Idx, 16)`, which compiled and drew image number X at (Y, Idx).
      The size-carrying form still exists as DrawIndex; the 4-Integer shape no longer
      does, so the old call site fails to COMPILE rather than transposing in silence.

      AEnabled=False draws the icon DIMMED -- the cut / unavailable / disabled look.
      NOTE that it is ENABLED, not Ghosted: the two are negations of one another and
      both are Booleans, so the wrong polarity compiles cleanly and draws every icon
      disabled. That bug has already shipped once in this library. By default alpha only:
      the icon keeps its colours and loses its presence, which is what "unavailable" should
      look like -- recolouring would say "different", not "faded". DisabledGrayscale,
      DisabledOpacity and DisabledSuffix change that per list (RenderDisabledIndex, #421).

      Guards every edge case (nil canvas/Collection, bad index) so it never raises. }
    procedure Draw(ACanvas: TCanvas; AX, AY, AIndex: Integer;
      AEnabled: Boolean = True);
    { The size-carrying form: (AIndex, AX, AY, ASizePx), as Draw used to be. Renamed so
      that the two orders cannot be confused -- paint code in this library needs an
      explicit pixel size (it scales with DPI and with the row height), and LCL's Draw
      has nowhere to put one. AGhosted is the NEGATION of Draw's AEnabled, kept in that
      polarity because that is what the callers upstream of it carry. An item drawn in AInk
      (see CachedIndex) is not dimmed by AGhosted: an unavailable row's ink is already its
      unavailable ink. }
    procedure DrawIndex(ACanvas: TCanvas; AIndex, AX, AY, ASizePx: Integer;
      AGhosted: Boolean = False; AInk: TTyColor = TyGlyphColorDefault);
    { Re-render every BAKED slot from the names. A change the list hears of -- its Names, an edit
      of the Collection or the IconFont, both of which it observes -- renders the slots it
      reaches by itself. An explicit call is only for a source this component cannot observe. }
    procedure Refill;
    { How many times the whole list has been rebuilt. Count cannot tell a rebuild from none. A
      change that reached less than half of the icons does not count: it rendered those and kept
      the other slots. }
    property FillCount: Integer read FFillCount;
    { How many icons have been rendered into baked slots, at whatever size. Diagnostics / tests. }
    property SlotsRendered: Integer read FSlotsRendered;
    { The baked slots AImageWidth wide, each icon rendered at exactly that size -- any size,
      with MultiResolution; DefaultSize alone without it.

      A size is rendered when it is first asked for (#627): a list fills with its base size
      alone, and an LCL control on a monitor of another PPI asks by PPI (ResolutionForPPI,
      DrawForPPI, ReferenceForPPI), which renders the size it is about to get. So does this
      property. Read through a TCustomImageList variable, Resolution is LCL's own, and until
      the size has been asked for in one of these ways it holds the base size stretched. }
    property Resolution[AImageWidth: Integer]: TCustomImageListResolution read GetBakedResolution;
    { LCL's event, which picks the width for a PPI. The list listens at LCL's own to know which
      size is asked for, so it is assigned here: assigned through a TCustomImageList variable
      it takes the list's place, and the other sizes stay stretched. }
    property OnGetWidthForPPI: TCustomImageListGetWidthForPPI read FOnWidthForPPI write FOnWidthForPPI;
    { Subscribe to "something about this list changed": Names, Collection, IconFont,
      DefaultSize, GlyphColor, TintImages, or an edit inside the collection or the font that
      reached a baked slot. Remove in your destructor. A control normally uses LCL's
      RegisterChanges(TChangeLink) instead, which hears every rebuild. }
    procedure AddHandlerOnChange(const AHandler: TNotifyEvent; AsFirst: Boolean = False);
    procedure RemoveHandlerOnChange(const AHandler: TNotifyEvent);
    { override, not a new method: TLCLComponent declares this virtual (lclclasses.pp:57), and
      hiding it would give the wrong answer to anyone holding the list as a TLCLComponent. }
    procedure RemoveAllHandlersOfObject(AnObject: TObject); override;
    { The raster image source. Setting it registers a FreeNotification so the
      reference is nil'd automatically if the collection is freed first, and subscribes to
      the collection's changes: an image added, removed, renamed or given new pixels re-bakes
      what it reaches (or, with AutoFill, re-fills the names) and tells this list's
      consumers. }
    property Collection: TTyCustomImageCollection read FCollection write SetCollection;
    { A SECOND source: an icon font, so the same list can expose vector glyphs by name.

      This is what puts icon-font icons on a tree, a menu or a toolbar at all: every Images
      property in this library is a TCustomImageList, and this list is one; an icon font is
      not, so it always reaches a control through a list.

        VirtualImageList1.IconFont   := LucideIconFont1;
        VirtualImageList1.Names.Text := 'house'#13'settings'#13'search';
        TreeView1.Images := VirtualImageList1;

      The list subscribes to the font's change list too, so an edit of its Glyphs or a new
      FontFamily / FontFile re-bakes the list and repaints its consumers.

      BOTH sources may be set. Per NAME, the collection is asked first and the font second,
      so a list can mix hand-drawn raster art with font glyphs. Deliberately per name and not
      "collection wins outright": an outright winner would make the other property silently
      inert, which is the defect class this library spends the most effort on. }
    property IconFont: TTyCustomIconFont read FIconFont write SetIconFont;
    { The ordered image NAMES, one per line — a key into Collection, or a glyph name in
      IconFont. With AutoFill on, the list writes this itself and it is not streamed: see
      AutoFill for what happens to a write. }
    property Names: TStrings read FNames write SetNames stored NamesIsStored;
    { Expose every image of Collection, in the collection's order (Delphi's
      TVirtualImageList.AutoFill). Names then follows the collection by itself -- an image
      added, renamed or removed there is added, renamed or removed here -- and is not written
      to the .lfm.

      While it is on, Names belongs to the collection: a write to it is undone at run time
      (Names.Add, Names.Text := ... leave Names as the collection has it), and assigning it in
      the Object Inspector is refused with a message that says to turn AutoFill off first.
      Turning AutoFill off keeps the names it had filled in; from then on they are this list's
      own and are streamed.

      An IconFont is NEVER auto-filled: a bundled pack has thousands of glyphs, and baking them
      all for the native controls takes seconds. Font glyphs are named in Names, which needs
      AutoFill off; with AutoFill on a list over only a font is empty. Since an index is a
      position in the collection, re-ordering the collection moves an AutoFill list's indices:
      a control that keeps an ImageName keeps its icon, one that keeps only an index does not. }
    property AutoFill: Boolean read FAutoFill write SetAutoFill default False;
    { Default item edge in LOGICAL px, used by consumers that don't pass a size. }
    property DefaultSize: Integer read GetDefaultSize write SetDefaultSize default 16;
    { Bake the 1.5x / 2x / 3x rasters too, so a stock consumer picks a crisp one per monitor
      instead of stretching the base. Turn it off for a consumer that only ever pulls the base
      width -- TTyTreeView paints through Images.Draw -> GetResolution(FWidth) and does exactly
      that, so for a tree the other three are rendered for nothing. }
    property MultiResolution: Boolean read FMultiResolution write SetMultiResolution default True;
    { TCustomImageList publishes NOTHING, so the library-wide version property is re-declared
      here rather than inherited. test.version requires it of every registered component, and
      its editor is registered for this class explicitly in tyControls.Design. }
    property Version: string read GetTyVersion stored False;
    { Ink for glyphs taken from IconFont, and for Collection images when TintImages is on.
      Raster images otherwise carry their own colour and ignore it.

      TyGlyphColorDefault (the default) names no colour: the glyph takes the ink of whoever
      draws it. A Ty control passes the colour of the text the icon sits beside, for that
      row's state, so the icons of a tree follow the theme, the selection and a disabled row.
      Where nothing supplies an ink -- an LCL control drawing the baked rasters, a caller
      that passes none -- such a glyph is opaque black; it is never invisible.

      Any other value is that colour, in every host and every row state. }
    property GlyphColor: TTyColor read FGlyphColor write SetGlyphColor default TyGlyphColorDefault;
    { Treat the Collection's images as MASKS: keep each pixel's alpha and draw it in the ink a
      font glyph would get (GlyphColor's rule above: GlyphColor when set, else the host's ink,
      else opaque black -- which is also what the baked rasters for an LCL control get). For a
      set of monochrome icons drawn in one colour, so they follow the theme, the selection and
      a disabled row the way font glyphs do. TakesHostInk answers True for them.

      Off (the default), an image keeps its own colours in every host. Font glyphs are drawn
      in the ink either way. }
    property TintImages: Boolean read FTintImages write SetTintImages default False;
    { #421, VCL TVirtualImageList.DisabledGrayscale. On, an image a disabled host shows is
      grey as well as faded: its colours become their brightness, so a coloured icon reads as
      unavailable and not merely paler. Off (the default) it keeps its colours. Not for a
      picture drawn in the host's ink (a font glyph, a TintImages mask: that ink is already
      the disabled ink) nor for a paired disabled picture (DisabledSuffix), which are drawn as
      they are. }
    property DisabledGrayscale: Boolean read FDisabledGrayscale write SetDisabledGrayscale default False;
    { #421, VCL TVirtualImageList.DisabledOpacity: how much of an image's alpha a disabled host
      keeps, 0..255. 96 (the default, TyGhostedAlpha) is the library's one "unavailable" look,
      the fade every disabled image has always had; VCL's default is 125. 255 leaves the alpha
      alone (with DisabledGrayscale, a grey image at full strength). The same exceptions as
      DisabledGrayscale. }
    property DisabledOpacity: Byte read FDisabledOpacity write SetDisabledOpacity default TyGhostedAlpha;
    { #421, after VCL TVirtualImageList.DisabledSuffix: names the PAIRED disabled picture. With
      it set (say '_Disabled'), a disabled host showing the item 'save' shows the picture
      'save_Disabled' instead, when the Collection or the IconFont has one by that name --
      drawn as it is, not faded or greyed again; without one, the item is faded
      (DisabledOpacity, DisabledGrayscale). The pair need not be listed in Names. '' (the
      default) pairs nothing, so a collection that happens to hold such names draws as it
      always did. VCL's default is '_Disabled', and there it only names the disabled copies the
      list makes of its own items. Names are case-sensitive, as everywhere in this list. }
    property DisabledSuffix: string read FDisabledSuffix write SetDisabledSuffix;
  end;

  { TTyVirtualImageList publishes TTyCustomVirtualImageList's properties; everything lives in TTyCustomVirtualImageList. }
  TTyVirtualImageList = class(TTyCustomVirtualImageList)
  published
    property Collection;
    property AutoFill;
    property IconFont;
    property Names;
    property DefaultSize;
    property MultiResolution;
    property Version;
    property GlyphColor;
    property TintImages;
    property DisabledGrayscale;
    property DisabledOpacity;
    property DisabledSuffix;
  end;

{ FOR THE TESTS: names looked up or compared to find an image by its name (#683), payloads
  decoded (#686), and pictures handed to LCL one at a time (#688). }
var
  TyImageNamesCompared: Int64 = 0;
  TyImagePayloadsDecoded: Integer = 0;
  TyImageSlicesAdded: Integer = 0;

{ Scale every pixel's alpha by AFactor/255. Exported because the ghosted draw is the
  library's one "unavailable" look and other painters should reach for the same one. }
procedure TyFadeBitmapAlpha(ABmp: TBGRABitmap; AFactor: Byte);
{ #421. The disabled look of a picture, in place: every pixel's alpha scaled by AOpacity/255
  (255 leaves it), and with AGrayscale its colour replaced by its luma (VCL's weights,
  0.299 R + 0.587 G + 0.114 B), so the picture keeps its shading and loses its hue. What
  TTyVirtualImageList.RenderDisabledIndex applies with the list's DisabledOpacity and
  DisabledGrayscale. A nil / empty bitmap is a no-op. }
procedure TyDisableBitmap(ABmp: TBGRABitmap; AOpacity: Byte; AGrayscale: Boolean);

implementation

uses
  GraphType, LCLStrConsts, tyControls.PlatformWS, tyControls.Painter, tyControls.Png;

{ Scale every pixel's alpha by AFactor/255, so a masked icon fades evenly and its
  antialiased edges fade with it. }
procedure TyFadeBitmapAlpha(ABmp: TBGRABitmap; AFactor: Byte);
var
  p: PBGRAPixel;
  i: Integer;
begin
  if (ABmp = nil) or (ABmp.NbPixels <= 0) then Exit;
  p := ABmp.Data;
  for i := 0 to ABmp.NbPixels - 1 do
  begin
    p^.alpha := (p^.alpha * AFactor) div 255;
    Inc(p);
  end;
  ABmp.InvalidateBitmap;
end;

procedure TyDisableBitmap(ABmp: TBGRABitmap; AOpacity: Byte; AGrayscale: Boolean);
var
  p: PBGRAPixel;
  i: Integer;
  g: Byte;
begin
  if (ABmp = nil) or (ABmp.NbPixels <= 0) then Exit;
  if AOpacity < 255 then TyFadeBitmapAlpha(ABmp, AOpacity);
  if not AGrayscale then Exit;
  p := ABmp.Data;
  for i := 0 to ABmp.NbPixels - 1 do
  begin
    { Integer weights summing to 1000, rounded: VCL's 0.299 / 0.587 / 0.114. }
    g := (299 * p^.red + 587 * p^.green + 114 * p^.blue + 500) div 1000;
    p^.red := g;
    p^.green := g;
    p^.blue := g;
    Inc(p);
  end;
  ABmp.InvalidateBitmap;
end;

procedure TyTintBitmapAlpha(ABmp: TBGRABitmap; AColor: TTyColor);
var
  p: PBGRAPixel;
  i: Integer;
  r, g, b: Byte;
begin
  if (ABmp = nil) or (ABmp.NbPixels <= 0) then Exit;
  r := TyRedOf(AColor);
  g := TyGreenOf(AColor);
  b := TyBlueOf(AColor);
  p := ABmp.Data;
  for i := 0 to ABmp.NbPixels - 1 do
  begin
    // Keep the mask's alpha (incl. antialiased edges); replace only the RGB.
    p^.red := r; p^.green := g; p^.blue := b;
    Inc(p);
  end;
  ABmp.InvalidateBitmap;
end;

{ ---- PNG <-> base64 ---- }

type
  { Scratch buffer for the read loops. 8 KB is well past a typical icon PNG, so
    most payloads come out in one or two reads. }
  TTyB64Buf = array[0..8191] of Byte;

{ Encode ABmp as a PNG and return it base64-encoded. '' for a nil / empty bitmap.
  Deliberately straight from BGRA's pixels: they never pass through TPicture or
  MakeBitmapCopy, which is the round trip that has already turned a runtime BGRA
  bitmap ENTIRELY BLACK in this library. }
function TyBitmapToPngBase64(ABmp: TBGRABitmap): string;
var
  raw: TMemoryStream;
begin
  Result := '';
  if (ABmp = nil) or (ABmp.Width <= 0) or (ABmp.Height <= 0) then Exit;
  raw := TMemoryStream.Create;
  try
    TyWritePng(ABmp, raw);
    Result := TyToBase64(raw.Memory, raw.Size);
  finally
    raw.Free;
  end;
end;

function TyStreamToPngBase64(AStream: TStream): string;
var
  raw: TMemoryStream;
  bmp: TBGRABitmap;
  buf: TTyB64Buf;
  n: LongInt;
begin
  raw := TMemoryStream.Create;
  try
    // Until it runs dry: not every stream knows its size.
    buf := Default(TTyB64Buf);
    repeat
      n := AStream.Read(buf, SizeOf(buf));
      if n > 0 then raw.WriteBuffer(buf, n);
    until n <= 0;
    if TyIsWholePng(raw.Memory, raw.Size) then
      Exit(TyToBase64(raw.Memory, raw.Size));
    raw.Position := 0;
    bmp := TBGRABitmap.Create;
    try
      bmp.LoadFromStream(raw);   // raises for what it cannot read
      Result := TyBitmapToPngBase64(bmp);
    finally
      bmp.Free;
    end;
    if Result = '' then raise EInvalidGraphic.Create(rsInvalidStreamFormat);
  finally
    raw.Free;
  end;
end;

{ Decode a base64 PNG back into a NEW caller-owned TBGRABitmap, or nil when the
  text is empty or does not decode. Never raises: a hand-edited .lfm with a
  mangled payload must leave the icon blank, not stop the form from loading. }
function TyPngBase64ToBitmap(const AText: string): TBGRABitmap;
var
  b64: TStringStream;
  dec: TBase64DecodingStream;
  raw: TMemoryStream;
  bmp: TBGRABitmap;
  buf: TTyB64Buf;
  n: LongInt;
begin
  Result := nil;
  if AText = '' then Exit;
  try
    b64 := TStringStream.Create(AText);
    try
      dec := TBase64DecodingStream.Create(b64);
      try
        raw := TMemoryStream.Create;
        try
          // Read until the decoder runs dry, rather than CopyFrom(dec, 0): that
          // overload seeks the SOURCE to 0 and trusts its Size, and a base64
          // decoding stream knows neither reliably.
          buf := Default(TTyB64Buf);
          repeat
            n := dec.Read(buf, SizeOf(buf));
            if n > 0 then raw.WriteBuffer(buf, n);
          until n <= 0;
          if raw.Size <= 0 then Exit;
          raw.Position := 0;
          bmp := TyNewPicture(0, 0);
          try
            bmp.LoadFromStream(raw);
          except
            bmp.Free;
            raise;
          end;
          if (bmp.Width <= 0) or (bmp.Height <= 0) then
          begin
            bmp.Free;
            Exit;
          end;
          Result := bmp;
        finally
          raw.Free;
        end;
      finally
        dec.Free;
      end;
    finally
      b64.Free;
    end;
  except
    // Corrupt base64 or corrupt PNG. Swallowed on purpose (see above); the item's
    // IsDecodable is how a caller tells "corrupt" from "empty".
    Result := nil;
  end;
end;

{ ---- TTyImageItem ---- }

constructor TTyImageItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FImageName := '';
  FNameInfo := nil;
  FPngBase64 := '';
  FMaster := nil;
  FTried := False;
end;

destructor TTyImageItem.Destroy;
begin
  { The inherited destructor takes the item out of its collection (SetCollection), and the
    collection's observers hear of it when the item has left, not while it is still listed with
    its master already freed (a list re-baking right then would draw from freed pixels). }
  FreeAndNil(FMaster);
  FTried := True;      // nothing to decode any more
  FDecodes := False;
  inherited Destroy;
end;

procedure TTyImageItem.SetCollection(Value: TCollection);
var
  coll: TTyCustomImageCollection;
begin
  coll := OwnerCollection;
  if coll = nil then
  begin
    inherited SetCollection(Value);
    Exit;
  end;
  coll.BeginUpdate;
  try
    coll.DropOriginal(Self);
    inherited SetCollection(Value);
    { TCollection announces the item before it takes it off the list. Whatever was asked of the
      collection in between still counted it, and must not be believed any longer. }
    coll.NamedChange;
  finally
    coll.EndUpdate;
  end;
end;

procedure TTyImageItem.DropDecoded;
var
  coll: TTyCustomImageCollection;
begin
  FreeAndNil(FMaster);
  FTried := False;
  FMeasured := False;
  coll := OwnerCollection;
  if coll <> nil then coll.DropOriginal(Self);
end;

function TTyImageItem.Decode: TBGRABitmap;
begin
  // A corrupt payload is tried once; it must not be decoded again on every paint.
  if FTried and not FDecodes then Exit(nil);
  Result := TyPngBase64ToBitmap(FPngBase64);
  if FPngBase64 <> '' then Inc(TyImagePayloadsDecoded);
  FTried := True;
  FDecodes := Result <> nil;
  FMeasured := True;
  FWidth := 0;
  FHeight := 0;
  if not FDecodes then Exit;
  FWidth := Result.Width;
  FHeight := Result.Height;
end;

function TTyImageItem.GetMaster: TBGRABitmap;
begin
  if FMaster = nil then
  begin
    FMaster := Decode;
    { One of them is enough. }
    if (FMaster <> nil) and (OwnerCollection <> nil) then OwnerCollection.DropOriginal(Self);
  end;
  Result := FMaster;
end;

function TTyImageItem.IsDecodable: Boolean;
begin
  if not FTried then
    if OwnerCollection <> nil then
      OwnerCollection.OriginalOf(Self)   // which may be drawn next
    else
      Decode.Free;
  Result := FDecodes;
end;

procedure TTyImageItem.Measure;
begin
  if FMeasured then Exit;
  if TyPngSizeOfBase64(FPngBase64, FWidth, FHeight) then
    FMeasured := True
  else
    IsDecodable;   // another format, or none: only the picture itself tells
end;

function TTyImageItem.MasterWidth: Integer;
begin
  Measure;
  Result := FWidth;
end;

function TTyImageItem.MasterHeight: Integer;
begin
  Measure;
  Result := FHeight;
end;

function TTyImageItem.MasterSize: Integer;
begin
  Measure;
  if FWidth >= FHeight then Result := FWidth else Result := FHeight;
end;

function TTyImageItem.GetDisplayName: string;
begin
  // What the stock collection editor lists. The size makes a multi-resolution
  // name readable at a glance ('save (48)' next to 'save (16)') instead of two
  // identical rows.
  if FImageName = '' then
    Result := inherited GetDisplayName
  else if MasterSize > 0 then
    Result := FImageName + ' (' + IntToStr(MasterSize) + ')'
  else
    Result := FImageName + ' (empty)';
end;

function TTyImageItem.OwnerCollection: TTyCustomImageCollection;
begin
  if Collection is TTyImageItems then
    Result := TTyImageItems(Collection).FOwner
  else
    Result := nil;
end;

procedure TTyImageItem.NoteNameTouched(const AName: string);
var
  coll: TTyCustomImageCollection;
begin
  coll := OwnerCollection;
  if coll <> nil then coll.NameTouched(AName);
end;

{ Each setter below makes two or three changes in a row (the old name, the new one, the item).
  Bracketed so an observer hears the finished edit once, not each half of it. }

procedure TTyImageItem.SetIndex(Value: Integer);
var
  coll: TTyCustomImageCollection;
begin
  coll := OwnerCollection;
  if coll <> nil then coll.BeginUpdate;
  try
    inherited SetIndex(Value);
    NoteNameTouched(FImageName);
  finally
    if coll <> nil then coll.EndUpdate;
  end;
end;

procedure TTyImageItem.SetImageName(const AValue: string);
var
  coll: TTyCustomImageCollection;
begin
  if FImageName = AValue then Exit;
  coll := OwnerCollection;
  if coll <> nil then coll.BeginUpdate;
  try
    NoteNameTouched(FImageName);   // the old name just lost a master
    FImageName := AValue;
    FNameInfo := nil;
    NoteNameTouched(FImageName);
    Changed(False);   // -> TTyImageItems.Update -> the owner's Changed
  finally
    if coll <> nil then coll.EndUpdate;
  end;
end;

procedure TTyImageItem.SetPngBase64(const AValue: string);
var
  coll: TTyCustomImageCollection;
begin
  if FPngBase64 = AValue then Exit;
  coll := OwnerCollection;
  if coll <> nil then coll.BeginUpdate;
  try
    FPngBase64 := AValue;
    DropDecoded;      // the cached bitmap belongs to the OLD payload
    NoteNameTouched(FImageName);
    Changed(False);
  finally
    if coll <> nil then coll.EndUpdate;
  end;
end;

procedure TTyImageItem.SetBitmap(ABmp: TBGRABitmap);
begin
  SetPngBase64(TyBitmapToPngBase64(ABmp));
end;

procedure TTyImageItem.LoadFromStream(AStream: TStream);
begin
  SetPngBase64(TyStreamToPngBase64(AStream));
end;

procedure TTyImageItem.Assign(ASource: TPersistent);
var
  coll: TTyCustomImageCollection;
begin
  if ASource is TTyImageItem then
  begin
    coll := OwnerCollection;
    if coll <> nil then coll.BeginUpdate;
    try
      NoteNameTouched(FImageName);
      FImageName := TTyImageItem(ASource).FImageName;
      FNameInfo := nil;
      // Copy the PAYLOAD, not the decoded bitmap: two items must never share one
      // TBGRABitmap, and the payload is the source of truth anyway.
      FPngBase64 := TTyImageItem(ASource).FPngBase64;
      DropDecoded;
      FTried := TTyImageItem(ASource).FTried;
      FDecodes := TTyImageItem(ASource).FDecodes;
      FMeasured := TTyImageItem(ASource).FMeasured;
      FWidth := TTyImageItem(ASource).FWidth;
      FHeight := TTyImageItem(ASource).FHeight;
      NoteNameTouched(FImageName);
      Changed(False);
    finally
      if coll <> nil then coll.EndUpdate;
    end;
  end
  else
    inherited Assign(ASource);
end;

{ ---- TTyImageItems ---- }

constructor TTyImageItems.Create(AOwner: TTyCustomImageCollection);
begin
  inherited Create(TTyImageItem);
  FOwner := AOwner;
end;

function TTyImageItems.GetOwner: TPersistent;
begin
  Result := FOwner;   // makes the collection editor and the streamer find the component
end;

function TTyImageItems.GetItem(AIndex: Integer): TTyImageItem;
begin
  Result := TTyImageItem(inherited Items[AIndex]);
end;

procedure TTyImageItems.SetItem(AIndex: Integer; AValue: TTyImageItem);
begin
  inherited Items[AIndex] := AValue;
end;

function TTyImageItems.Add: TTyImageItem;
begin
  Result := TTyImageItem(inherited Add);
end;

procedure TTyImageItems.BeginUpdate;
begin
  inherited BeginUpdate;
  if FOwner <> nil then FOwner.BeginUpdate;
end;

procedure TTyImageItems.EndUpdate;
begin
  { The inherited one first: it ends in Update(nil) -> the owner's Changed, which must still land
    inside the owner's bracket to be announced with the rest. }
  try
    inherited EndUpdate;
  finally
    if FOwner <> nil then FOwner.EndUpdate;
  end;
end;

procedure TTyImageItems.Notify(AItem: TCollectionItem; AAction: TCollectionNotification);
begin
  inherited Notify(AItem, AAction);
  { TCollection.Delete announces cnDeleting and then frees the item, whose destructor announces
    cnExtracting; that second one is heard once the item is gone, so it is the one that counts. }
  if AAction = cnDeleting then Exit;
  { Coming from another collection, it knows its name by that one's record. }
  if AAction = cnAdded then TTyImageItem(AItem).FNameInfo := nil;
  if FOwner <> nil then
    FOwner.NameTouched(TTyImageItem(AItem).ImageName);   // add / delete / extract all stale the name index and cache
end;

procedure TTyImageItems.Update(AItem: TCollectionItem);
begin
  inherited Update(AItem);
  { An item's ImageName / PngBase64 changed, or the items did: their names have been noted, by the
    item or by Notify. (The order alone -- a Sort -- is what SyncNames finds.) }
  if FOwner <> nil then
    FOwner.NamedChange;
end;

{ ---- TTyCustomImageCollection ---- }

constructor TTyCustomImageCollection.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FImages := TTyImageItems.Create(Self);
  FNameInfos := specialize TObjectDictionary<string, TTyImageName>.Create([doOwnsValues]);
  FNamesStamp := FChangeStamp;   // both start empty, so the snapshot starts valid

  FCache := TTyPictureCache.Create(TyImageCacheDefaultCapacity, TyPictureCacheBytes);
  FCacheCapacity := TyImageCacheDefaultCapacity;
  FOriginals := TTyPictureCache.Create(TyPictureCacheCount, TyImageOriginalsBytes);
end;

destructor TTyCustomImageCollection.Destroy;
begin
  { Nil first, not just freed: nobody is to hear about a collection being taken apart (the
    observers are told by the free notification instead), and the inherited destructor's
    broadcast reaches Notification, which must find no list to search. }
  FreeAndNil(FChangeHandlers);
  FCache.Free;
  // Detach first: TCollection.Clear notifies per item, and each notification would
  // otherwise call Changed on a half-destroyed component.
  FImages.FOwner := nil;
  FImages.Free;   // frees every item -> every decoded master
  FOriginals.Free;
  FNameInfos.Free;
  inherited Destroy;
end;

function TTyCustomImageCollection.NameInfo(const AName: string): TTyImageName;
begin
  Inc(TyImageNamesCompared);
  if FNameInfos.TryGetValue(AName, Result) then Exit;
  Result := TTyImageName.Create;
  Result.FName := AName;
  Result.FStamp := FChangeStamp;
  Result.FOlder := FNewestName;
  if FNewestName <> nil then FNewestName.FNewer := Result;
  FNewestName := Result;
  FNameInfos.Add(AName, Result);
end;

procedure TTyCustomImageCollection.StampName(AInfo: TTyImageName);
begin
  FCache.DropName(AInfo.FName);
  AInfo.FStamp := FChangeStamp;
  if AInfo = FNewestName then Exit;
  AInfo.FNewer.FOlder := AInfo.FOlder;
  if AInfo.FOlder <> nil then AInfo.FOlder.FNewer := AInfo.FNewer;
  AInfo.FOlder := FNewestName;
  AInfo.FNewer := nil;
  FNewestName.FNewer := AInfo;
  FNewestName := AInfo;
end;

procedure TTyCustomImageCollection.NamedChange;
begin
  FNamedChange := True;
  Changed;
end;

procedure TTyCustomImageCollection.NameTouched(const AName: string);
begin
  { Bracketed: Changed would otherwise tell the observers BEFORE the name's stamp below is
    written, and a list asking "did a name I baked change?" right then would answer no and keep
    the old picture for good. }
  BeginUpdate;
  try
    NamedChange;
    if AName = '' then Exit;   // an item not named yet: nothing can have baked it
    StampName(NameInfo(AName));
  finally
    EndUpdate;
  end;
end;

procedure TTyCustomImageCollection.AddHandlerOnChange(const AHandler: TNotifyEvent;
  AsFirst: Boolean);
begin
  if FChangeHandlers = nil then FChangeHandlers := TMethodList.Create;
  FChangeHandlers.Add(TMethod(AHandler), not AsFirst);
end;

procedure TTyCustomImageCollection.RemoveHandlerOnChange(const AHandler: TNotifyEvent);
begin
  if FChangeHandlers <> nil then FChangeHandlers.Remove(TMethod(AHandler));
end;

procedure TTyCustomImageCollection.RemoveAllHandlersOfObject(AnObject: TObject);
begin
  if FChangeHandlers <> nil then FChangeHandlers.RemoveAllMethodsOfObject(AnObject);
end;

procedure TTyCustomImageCollection.BeginUpdate;
begin
  Inc(FUpdateDepth);
end;

procedure TTyCustomImageCollection.EndUpdate;
begin
  if FUpdateDepth > 0 then Dec(FUpdateDepth);
  if (FUpdateDepth = 0) and FChangePending and not (csLoading in ComponentState) then
    NotifyChange;
end;

procedure TTyCustomImageCollection.NotifyChange;
begin
  FChangePending := False;
  if FChangeHandlers <> nil then FChangeHandlers.CallNotifyEvents(Self);
end;

procedure TTyCustomImageCollection.Loaded;
begin
  inherited Loaded;
  { Every item the reader delivered was a change nobody heard (see Changed). }
  if FChangePending and (FUpdateDepth = 0) then NotifyChange;
end;

procedure TTyCustomImageCollection.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if Operation = opRemove then RemoveAllHandlersOfObject(AComponent);
end;

procedure TTyCustomImageCollection.Changed;
var
  named: Boolean;
begin
  named := FNamedChange;
  FNamedChange := False;
  Inc(FChangeStamp);
  { A descendant's word that something changed: it can be anything. }
  if not named then FCache.Clear;
  { Observers hear it now, or at the end of the bracket or the load it is part of: during a
    load every item read is a change, and a list told per item would rebuild per item. }
  if (FUpdateDepth > 0) or (csLoading in ComponentState) then
    FChangePending := True
  else
    NotifyChange;
end;

procedure TTyCustomImageCollection.SetCacheCapacity(AValue: Integer);
begin
  if AValue < 1 then AValue := 1;
  if FCacheCapacity = AValue then Exit;
  FCacheCapacity := AValue;
  { Either write drops what is over it now rather than at the next read. }
  if AValue = TyImageCacheDefaultCapacity then
    FCache.MaxBytes := TyPictureCacheBytes
  else
    FCache.MaxBytes := High(Int64);
  FCache.MaxCount := AValue;
end;

function TTyCustomImageCollection.CacheCount: Integer;
begin
  Result := FCache.Count;
end;

function TTyCustomImageCollection.IsCached(const AName: string; ASizePx: Integer): Boolean;
begin
  if ASizePx < 1 then ASizePx := 1;
  SyncNames;   // which drops what a change of order has made out of date
  Result := FCache.Holds(AName, ASizePx);
end;

procedure TTyCustomImageCollection.SetImages(AValue: TTyImageItems);
begin
  // Assign, never take the instance: the collection is ours for our whole life.
  // Only here so TWriter.WriteProperty does not skip Images — see the property.
  FImages.Assign(AValue);
end;

procedure TTyCustomImageCollection.SyncNames;
var
  i, n: Integer;
  it: TTyImageItem;
  info: TTyImageName;
  otherNames: Boolean;
  since: Cardinal;
begin
  if FNamesStamp = FChangeStamp then Exit;
  { Over all the items at the first question after any change, whichever change it was: the order
    of the items is the order of the names, and an item can change places without a word
    (TCollection.Exchange). It is a walk over pointers -- a name is looked up once, by its first
    question after it was given. }
  Inc(FNamesPass);
  since := FNamesStamp;
  n := 0;
  otherNames := False;
  for i := 0 to FImages.Count - 1 do
  begin
    it := FImages[i];
    // Skip unnamed masters (a freshly-added OI row before it is filled in) and
    // fold a name's several resolutions into ONE entry: Count counts images.
    if it.FImageName = '' then Continue;
    if it.FNameInfo = nil then it.FNameInfo := NameInfo(it.FImageName);
    info := it.FNameInfo;
    if info.FPass <> FNamesPass then
    begin
      info.FPass := FNamesPass;
      info.FIndex := n;
      info.FMastersBefore := info.FMasterCount;
      info.FMasterCount := 0;
      if n = Length(FNames) then SetLength(FNames, n * 2 + 16);
      if (n < FNameCount) and (FNames[n] <> info) then otherNames := True;
      FNames[n] := info;
      Inc(n);
    end;
    if info.FMasterCount = Length(info.FMasters) then
      SetLength(info.FMasters, info.FMasterCount * 2 + 1);
    { The masters of a name nobody touched, in another order than before (a Sort): of two of one
      size it is the other one that is drawn now. }
    if (info.FMasterCount < info.FMastersBefore) and (info.FMasters[info.FMasterCount] <> it)
       and (info.FStamp <= since) then StampName(info);
    info.FMasters[info.FMasterCount] := it;
    Inc(info.FMasterCount);
  end;
  if otherNames or (n < FNameCount) then Inc(FNamesEpoch);
  FNameCount := n;
  FNamesStamp := FChangeStamp;
end;

function TTyCustomImageCollection.FindName(const AName: string): TTyImageName;
begin
  SyncNames;
  Inc(TyImageNamesCompared);
  if not FNameInfos.TryGetValue(AName, Result) or (Result.FPass <> FNamesPass) then
    Result := nil;
end;

function TTyCustomImageCollection.RemoveMasters(const AName: string; AEdge: Integer): Integer;
var
  info: TTyImageName;
  masters: array of TTyImageItem;
  i: Integer;
begin
  info := FindName(AName);
  if info = nil then Exit(-1);
  Result := info.FMasters[0].Index;
  { A copy: the first one to go makes the name's own list out of date. }
  masters := Copy(info.FMasters, 0, info.FMasterCount);
  for i := High(masters) downto 0 do
    if (AEdge < 0) or (masters[i].MasterSize = AEdge) then
      FImages.Delete(masters[i].Index);
end;

{ Where a new master of AName goes: the place of the name's first master, so that a REPLACED
  image keeps its position in the collection's order (Names / IndexOf are first-appearance
  order). At the end only when the name is new. Index-keyed controls over an AutoFill list
  address images by that position: a replace that moved the name to the end showed them the
  wrong picture. }
function NewMasterAt(AItems: TTyImageItems; AAt: Integer): TTyImageItem;
begin
  if (AAt >= 0) and (AAt < AItems.Count) then
    Result := TTyImageItem(AItems.Insert(AAt))
  else
    Result := AItems.Add;
end;

procedure TTyCustomImageCollection.AddBitmap(const AName: string; ABmp: TBGRABitmap);
begin
  if (AName = '') or (ABmp = nil) then Exit;
  PutImage(AName, TyBitmapToPngBase64(ABmp));   // a PNG copy; the caller keeps theirs
end;

procedure TTyCustomImageCollection.AddFile(const AName, AFileName: string);
var
  stream: TFileStream;
begin
  if AName = '' then Exit;
  stream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    AddStream(AName, stream);
  finally
    stream.Free;
  end;
end;

procedure TTyCustomImageCollection.AddStream(const AName: string; AStream: TStream);
begin
  if AName = '' then Exit;
  { The payload first: when there is no picture, nothing has been touched yet. }
  PutImage(AName, TyStreamToPngBase64(AStream));
end;

procedure TTyCustomImageCollection.PutImage(const AName, APayload: string);
var
  it: TTyImageItem;
  at: Integer;
begin
  BeginUpdate;   // observers hear the replaced image, not "gone", "unnamed", "blank"
  try
    { Replace the NAME, not just one resolution. Nothing before its first master has this name,
      so that place stays put. }
    at := RemoveMasters(AName);
    it := NewMasterAt(FImages, at);
    it.ImageName := AName;
    it.PngBase64 := APayload;
    // Each of those already called Changed through the collection's Notify/Update.
  finally
    EndUpdate;
  end;
end;

procedure TTyCustomImageCollection.AddMasterBitmap(const AName: string; ABmp: TBGRABitmap);
var
  edge, at: Integer;
  it: TTyImageItem;
begin
  if (AName = '') or (ABmp = nil) then Exit;
  if ABmp.Width >= ABmp.Height then edge := ABmp.Width else edge := ABmp.Height;
  BeginUpdate;
  try
    // A same-size master would be unreachable — the pick compares sizes — so replace
    // it rather than leaving a second copy nothing can ever choose.
    at := RemoveMasters(AName, edge);
    { The name keeps its place (see NewMasterAt): a master of another size still standing holds
      it, and the new one goes at the end as before; when the replaced one was its only master,
      the new one takes that master's place. A NEW name goes at the end. }
    if FindName(AName) <> nil then at := -1;
    it := NewMasterAt(FImages, at);
    it.ImageName := AName;
    it.SetBitmap(ABmp);
  finally
    EndUpdate;
  end;
end;

function TTyCustomImageCollection.MasterCount(const AName: string): Integer;
var
  info: TTyImageName;
begin
  info := FindName(AName);
  if info = nil then Result := 0 else Result := info.FMasterCount;
end;

function TTyCustomImageCollection.PickMaster(const AName: string; ASizePx: Integer): TTyImageItem;
var
  i, edge, bestFitEdge, largestEdge: Integer;
  m, bestFit, largest: TTyImageItem;
  info: TTyImageName;
begin
  info := FindName(AName);
  if info = nil then Exit(nil);
  repeat
    bestFit := nil; bestFitEdge := 0;
    largest := nil; largestEdge := 0;
    for i := 0 to info.FMasterCount - 1 do
    begin
      m := info.FMasters[i];
      edge := m.MasterSize;          // 0 when empty / corrupt
      if edge <= 0 then Continue;
      // The smallest master that still covers the request: downscaling keeps detail,
      // upscaling invents it. Ties keep the first, which is authoring order.
      if (edge >= ASizePx) and ((bestFit = nil) or (edge < bestFitEdge)) then
      begin
        bestFit := m; bestFitEdge := edge;
      end;
      if edge > largestEdge then
      begin
        largest := m; largestEdge := edge;
      end;
    end;
    // Nothing big enough -> the largest there is, which is the least bad upscale.
    if bestFit <> nil then Result := bestFit else Result := largest;
    { The sizes are what the headers say. One that turns out not to decode has the size 0 from
      then on, and the next best is picked instead. }
  until (Result = nil) or (OriginalOf(Result) <> nil);
end;

function TTyCustomImageCollection.OriginalOf(AItem: TTyImageItem): TBGRABitmap;
var
  key: string;
begin
  if AItem.FMaster <> nil then Exit(AItem.FMaster);
  key := IntToStr(AItem.ID);
  Result := FOriginals.Find(key, 0);
  if Result <> nil then Exit;
  Result := AItem.Decode;
  if Result <> nil then Result := FOriginals.Add(Result, key, 0);
end;

procedure TTyCustomImageCollection.DropOriginal(AItem: TTyImageItem);
begin
  if FOriginals.Count > 0 then FOriginals.DropName(IntToStr(AItem.ID));
end;

function TTyCustomImageCollection.OriginalsBytes: Int64;
begin
  Result := FOriginals.Bytes;
end;

function TTyCustomImageCollection.PickedMasterSize(const AName: string; ASizePx: Integer): Integer;
var
  m: TTyImageItem;
begin
  if ASizePx < 1 then ASizePx := 1;
  m := PickMaster(AName, ASizePx);
  if m = nil then Result := 0 else Result := m.MasterSize;
end;

procedure TTyCustomImageCollection.AddPicture(const AName: string; APicture: TPicture);
var
  master: TBGRABitmap;
begin
  if (AName = '') or (APicture = nil) or (APicture.Graphic = nil)
    or APicture.Graphic.Empty then Exit;
  master := TyBitmapOfGraphic(APicture.Graphic, True);
  if master = nil then Exit;
  try
    AddBitmap(AName, master);   // encodes the PNG payload; keeps its own copy
  finally
    master.Free;                // ...so this intermediate is ours to release
  end;
end;

procedure TTyCustomImageCollection.Clear;
begin
  BeginUpdate;
  try
    FImages.Clear;  // frees every item -> every decoded master; Notify -> Changed
    // Unconditionally, NOT just via the per-item Notify: clearing an already-empty
    // collection notifies nothing, and a consumer that keyed anything off ChangeStamp
    // would keep serving what it had. (ChangeStampBumpsOnClear pins exactly this.)
    Changed;        // which drops every render: this one is about all of them
  finally
    EndUpdate;
  end;
end;

function TTyCustomImageCollection.Count: Integer;
begin
  SyncNames;
  Result := FNameCount;
end;

function TTyCustomImageCollection.NameOf(AIndex: Integer): string;
begin
  SyncNames;
  if (AIndex >= 0) and (AIndex < FNameCount) then
    Result := FNames[AIndex].FName
  else
    Result := '';
end;

function TTyCustomImageCollection.IndexOf(const AName: string): Integer;
var
  info: TTyImageName;
begin
  info := FindName(AName);
  if info = nil then Result := -1 else Result := info.FIndex;
end;

function TTyCustomImageCollection.Contains(const AName: string): Boolean;
begin
  Result := IndexOf(AName) >= 0;
end;

function TTyCustomImageCollection.RenderMaster(const AName: string; ASizePx: Integer): TBGRABitmap;
var
  dw, dh, ox, oy: Integer;
  item: TTyImageItem;
  master, scaled: TBGRABitmap;
  sc: Double;
begin
  // Always a non-nil transparent square of the requested size; we paint the scaled
  // master (if any) centered onto it, so consumers can blit unconditionally.
  Result := TyNewPicture(ASizePx, ASizePx);
  item := PickMaster(AName, ASizePx);
  if item = nil then Exit;
  master := OriginalOf(item);   // borrowed, never freed here
  if (master = nil) or (master.Width <= 0) or (master.Height <= 0) then Exit;

  // Fit the master into the square, preserving aspect (contain).
  sc := ASizePx / master.Width;
  if (ASizePx / master.Height) < sc then
    sc := ASizePx / master.Height;
  dw := Round(master.Width * sc);
  dh := Round(master.Height * sc);
  if dw < 1 then dw := 1;
  if dh < 1 then dh := 1;

  // Guard the always-created Result across the scale/composite so it is freed (not
  // leaked) if Resample or PutImage raises (e.g. under allocation failure).
  try
    scaled := master.Resample(dw, dh, rmFineResample) as TBGRABitmap;
    try
      ox := (ASizePx - dw) div 2;
      oy := (ASizePx - dh) div 2;
      Result.PutImage(ox, oy, scaled, dmDrawWithTransparency);
    finally
      scaled.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TTyCustomImageCollection.GetCachedBitmap(const AName: string; ASizePx: Integer): TBGRABitmap;
begin
  if ASizePx < 1 then ASizePx := 1;
  SyncNames;                                // may drop some, see IsCached
  Result := FCache.Find(AName, ASizePx);
  if Result <> nil then Exit;
  if FindName(AName) = nil then Exit;       // unknown name -> nothing to draw
  Result := FCache.Add(RenderMaster(AName, ASizePx), AName, ASizePx);
end;

function TTyCustomImageCollection.GetBitmap(const AName: string; ASizePx: Integer): TBGRABitmap;
var
  cached: TBGRABitmap;
begin
  if ASizePx < 1 then ASizePx := 1;
  cached := GetCachedBitmap(AName, ASizePx);
  if cached <> nil then
    // Copy, never the cache entry itself: callers tint the result in place.
    Result := cached.Duplicate as TBGRABitmap
  else
    Result := TBGRABitmap.Create(ASizePx, ASizePx, BGRAPixelTransparent);
end;

{ ---- TTyCustomVirtualImageList ---- }

type
  { The list's Names, which know what was done to them, inside a BeginUpdate too (OnChange is
    silent there). }
  TTyNameList = class(TStringList)
  private
    FEdits: Cardinal;
    FKept: Integer;
    FFrom: Integer;     { where the edit being made begins }
  protected
    procedure Changed; override;
    procedure SetUpdateState(Updating: Boolean); override;
    procedure InsertItem(Index: Integer; const S: string; O: TObject); override;
    procedure Put(Index: Integer; const S: string); override;
  public
    constructor Create;
    procedure Delete(Index: Integer); override;
    { One more with every edit, and with the end of a BeginUpdate. }
    property Edits: Cardinal read FEdits;
    { The names before this one have not been touched since it was last set: so an added name does
      not mean comparing all the others. }
    property Kept: Integer read FKept write FKept;
  end;

const
  cAnywhere = -1;       { an edit that does not say where: a sort, an exchange, a Clear }
  cNowhere = MaxInt;    { no edit: the end of a BeginUpdate }

constructor TTyNameList.Create;
begin
  inherited Create;
  FFrom := cAnywhere;
end;

procedure TTyNameList.Changed;
var
  from: Integer;
begin
  from := FFrom;
  FFrom := cAnywhere;   { a handler called below may edit the names again }
  Inc(FEdits);
  if from < FKept then
    if from < 0 then FKept := 0 else FKept := from;
  inherited Changed;
end;

procedure TTyNameList.SetUpdateState(Updating: Boolean);
begin
  if not Updating then FFrom := cNowhere;
  try
    inherited SetUpdateState(Updating);
  finally
    FFrom := cAnywhere;
  end;
end;

procedure TTyNameList.InsertItem(Index: Integer; const S: string; O: TObject);
begin
  FFrom := Index;
  try
    inherited InsertItem(Index, S, O);
  finally
    FFrom := cAnywhere;
  end;
end;

procedure TTyNameList.Put(Index: Integer; const S: string);
begin
  FFrom := Index;
  try
    inherited Put(Index, S);
  finally
    FFrom := cAnywhere;
  end;
end;

procedure TTyNameList.Delete(Index: Integer);
begin
  FFrom := Index;
  try
    inherited Delete(Index);
  finally
    FFrom := cAnywhere;
  end;
end;

procedure TTyCustomVirtualImageList.AddHandlerOnChange(const AHandler: TNotifyEvent;
  AsFirst: Boolean);
begin
  if FChangeHandlers = nil then FChangeHandlers := TMethodList.Create;
  FChangeHandlers.Add(TMethod(AHandler), not AsFirst);
end;

procedure TTyCustomVirtualImageList.RemoveHandlerOnChange(const AHandler: TNotifyEvent);
begin
  if FChangeHandlers <> nil then FChangeHandlers.Remove(TMethod(AHandler));
end;

procedure TTyCustomVirtualImageList.RemoveAllHandlersOfObject(AnObject: TObject);
begin
  if FChangeHandlers <> nil then FChangeHandlers.RemoveAllMethodsOfObject(AnObject);
end;

procedure TTyCustomVirtualImageList.Changed;
begin
  if FChangeHandlers <> nil then FChangeHandlers.CallNotifyEvents(Self);
end;

procedure TTyCustomVirtualImageList.NamesChanged(Sender: TObject);
begin
  { FNames was a bare TStringList with no OnChange, so `List.Names.Add('x')` -- the ordinary
    way to use this component -- changed what it exposes and told nobody.
    The glyphs in the cache stay: they are kept by name, and what a name draws is the sources'. }
  { The caller rebuilds everything itself right after. }
  if FQuietNames then Exit;
  { AutoFill owns Names: a caller's write is put back to what the collection holds (the write
    was not ours, and the names differ). A write that changed nothing goes on as any change. }
  if FAutoFill and not FSyncingNames and not (csLoading in ComponentState)
     and SyncAutoFill then
    Exit;   // the nested NamesChanged of that sync has baked and announced
  { Not during a load: Loaded rebuilds from everything the reader delivered, so whatever is baked
    now would be thrown away. }
  if (csLoading in ComponentState) or not BakedSlotsStillStand then
    Fill(False)
  else if FNames.Count > Length(FBaked) then
  begin
    BeginUpdate;
    try
      BakeSlots(Length(FBaked));
      { AddSlice tells nobody. }
      MarkAsChanged;
    finally
      EndUpdate;
    end;
  end;
  Changed;
end;

function TTyCustomVirtualImageList.BakedSlotsStillStand: Boolean;
var
  i: Integer;
begin
  Result := False;
  if not FBakeValid then Exit;
  if FNames.Count < Length(FBaked) then Exit;
  { Width and Height are public, and writing either empties the list. Width first: Count routes
    through it, and asking at a width that is not registered creates one (see the class comment). }
  if (Width <> FBaseSize) or (Height <> FBaseSize) then Exit;
  if Count <> Length(FBaked) then Exit;
  if (FIconFont <> nil) and (FIconFont.ChangeStamp <> FBakedFontVersion) then Exit;
  for i := TTyNameList(FNames).Kept to High(FBaked) do
  begin
    Inc(TyImageNamesCompared);
    if FNames[i] <> FBaked[i].Name then Exit;
  end;
  { Per name, not "the collection changed": see TTyImageName. }
  if (FCollection <> nil) and (FCollection.ChangeStamp <> FBakedStamp)
     and AChangeReachedASlot then Exit;
  Result := True;
end;

function TTyCustomVirtualImageList.AChangeReachedASlot: Boolean;
var
  info: TTyImageName;
begin
  { From the names that changed, which are one or two, and not from the slots, which may be
    thousands. }
  FCollection.SyncNames;   // finds the names whose masters only changed places
  info := FCollection.FNewestName;
  while (info <> nil) and (info.FStamp > FBakedStamp) do
  begin
    Inc(TyImageNamesCompared);
    if FSlotOf.ContainsKey(info.FName) then Exit(True);
    info := info.FOlder;
  end;
  Result := False;
end;

procedure TTyCustomVirtualImageList.NoteBaked(AFrom: Integer);
var
  i: Integer;
begin
  if AFrom = 0 then FSlotOf.Clear;
  for i := AFrom to High(FBaked) do
  begin
    if not FSlotOf.TryGetValue(FBaked[i].Name, FBaked[i].Fellow) then FBaked[i].Fellow := -1;
    FSlotOf.AddOrSetValue(FBaked[i].Name, i);
  end;
  TTyNameList(FNames).Kept := Length(FBaked);
  if FCollection <> nil then FBakedStamp := FCollection.ChangeStamp;
  if FIconFont <> nil then
  begin
    FBakedFontVersion := FIconFont.ChangeStamp;
    FBakedFace := FIconFont.FaceStamp;
  end;
  FBakeValid := True;
end;

function TTyCustomVirtualImageList.PlanSlots(out APlan: TSlotPlan;
  out ARenders: Integer): Boolean;
var
  stale: array of Boolean;
  info: TTyImageName;
  i, s, kept: Integer;
  code: Cardinal;
  otherFace: Boolean;
begin
  Result := False;
  APlan := nil;
  ARenders := 0;
  { As in BakedSlotsStillStand: somebody cleared or resized the baked side. }
  if not FBakeValid or (Width <> FBaseSize) or (Height <> FBaseSize)
     or (Count <> Length(FBaked)) then Exit;
  stale := nil;
  SetLength(stale, Length(FBaked));
  if (FCollection <> nil) and (FCollection.ChangeStamp <> FBakedStamp) then
  begin
    FCollection.SyncNames;
    info := FCollection.FNewestName;
    while (info <> nil) and (info.FStamp > FBakedStamp) do
    begin
      if FSlotOf.TryGetValue(info.FName, s) then
        while s >= 0 do
        begin
          stale[s] := True;
          s := FBaked[s].Fellow;
        end;
      info := info.FOlder;
    end;
  end;
  if (FIconFont <> nil) and (FIconFont.ChangeStamp <> FBakedFontVersion) then
  begin
    { An image of the collection comes before a glyph of its name, whatever the font does. For the
      rest the font says what it would draw now: that finds a name however it was mapped. }
    otherFace := FIconFont.FaceStamp <> FBakedFace;
    for i := 0 to High(FBaked) do
      if not FBaked[i].Image and not stale[i] then
      begin
        code := FIconFont.CodepointOf(FBaked[i].Name);
        stale[i] := (code <> FBaked[i].Code) or (otherFace and (code <> 0));
      end;
  end;
  kept := TTyNameList(FNames).Kept;
  SetLength(APlan, FNames.Count);
  for i := 0 to High(APlan) do
  begin
    if i < kept then
      s := i
    else if not FSlotOf.TryGetValue(FNames[i], s) then
      s := -1;
    { All slots of one name are stale, or none is. }
    if (s >= 0) and stale[s] then s := -1;
    APlan[i] := s;
    if s < 0 then Inc(ARenders);
  end;
  Result := True;
end;

{ ABmp's pixels, AEdge rows of AEdge, as LCL's image lists store them. }
procedure CopySlotPixels(ABmp: TBGRABitmap; ADest: PRGBAQuad; AEdge: Integer);
var
  x, y: Integer;
  p: PBGRAPixel;
begin
  for y := 0 to AEdge - 1 do
  begin
    p := ABmp.ScanLine[y];
    if TBGRAPixel_RGBAOrder then
      for x := 0 to AEdge - 1 do
      begin
        ADest[x].Red := p[x].red;
        ADest[x].Green := p[x].green;
        ADest[x].Blue := p[x].blue;
        ADest[x].Alpha := p[x].alpha;
      end
    else
      Move(p^, ADest^, AEdge * SizeOf(TRGBAQuad));
    Inc(ADest, AEdge);
  end;
end;

const
  cSlotDataHead = 14;   { what comes before the pixels in LCL's uncompressed image list stream }

{ An LCL image list stream of ACount pictures, AEdge square, whose pixels are still to be filled
  in, at Memory + cSlotDataHead. }
function NewSlotData(ACount, AEdge: Integer): TMemoryStream;
var
  head: packed record
    Signature: array[0..1] of Char;
    Count, Width, Height: LongWord;
  end;
begin
  head.Signature := 'Li';
  head.Count := NtoLE(LongWord(ACount));
  head.Width := NtoLE(LongWord(AEdge));
  head.Height := head.Width;
  Result := TMemoryStream.Create;
  try
    Result.Size := cSlotDataHead + Int64(ACount) * AEdge * AEdge * SizeOf(TRGBAQuad);
    Result.WriteBuffer(head, cSlotDataHead);
    Result.Position := 0;
  except
    Result.Free;
    raise;
  end;
end;

procedure TTyCustomVirtualImageList.BuildSlots(const APlan: TSlotPlan);
var
  fresh: array of TSlot;
  widths: array of TBakedWidth;
  data: array of TMemoryStream;
  old: array of PByte;
  res: TCustomImageListResolution;
  raw: TRawImage;
  src: TBGRABitmap;
  stretched: TRGBAQuadArray;
  others: TMemoryStream;
  i, k, n, edge: Integer;
  bytes: PtrInt;
  head: LongWord;

  function Place(AWidth, ASlot: Integer): PByte;
  begin
    Result := PByte(data[AWidth].Memory) + cSlotDataHead
      + PtrInt(ASlot) * widths[AWidth].Width * widths[AWidth].Width * SizeOf(TRGBAQuad);
  end;

begin
  { The new contents are put together beside the list, most of them copied from the slots there
    are, and handed to LCL in one piece, in the form its image lists are streamed in. The other
    way is LCL's Insert, Delete, Move and Replace for each slot. They do keep several widths in
    step, but each scales its picture once per width through an FPImage canvas, Delete and Move
    tell the consumers every time, and a script of them would have to be found for any two
    orders of names. To a consumer this is the rebuild it always was, only that nothing is
    rendered twice: the list is cleared (handles go, and the links are told so) and is full
    again when the change is announced. }
  n := Length(APlan);
  data := nil;
  fresh := nil;
  widths := nil;
  old := nil;
  others := nil;
  SetLength(fresh, n);
  try
    for k := 0 to High(FWidths) do
    begin
      { One that LCL does not have any more (DeleteResolution) is made again when asked for. }
      if not FindResolution(FWidths[k].Width, res) or (res.Count <> Length(FBaked))
         or (res.Height <> res.Width) then Continue;
      i := Length(widths);
      SetLength(widths, i + 1);
      SetLength(old, i + 1);
      SetLength(data, i + 1);
      widths[i].Width := res.Width;
      widths[i].Real := nil;
      SetLength(widths[i].Real, n);
      widths[i].Missing := 0;
      res.GetRawImage(0, raw);
      old[i] := raw.Data;
      data[i] := NewSlotData(n, res.Width);
    end;
    for i := 0 to n - 1 do
      if APlan[i] >= 0 then
      begin
        fresh[i] := FBaked[APlan[i]];
        for k := 0 to High(widths) do
        begin
          bytes := PtrInt(widths[k].Width) * widths[k].Width * SizeOf(TRGBAQuad);
          System.Move((old[k] + APlan[i] * bytes)^, Place(k, i)^, bytes);
        end;
      end
      else
      begin
        src := RenderSlot(i, widths[0].Width, fresh[i]);
        try
          CopySlotPixels(src, PRGBAQuad(Place(0, i)), widths[0].Width);
          { In the other widths a stretched copy until the width is asked for again, as for a name
            that is added (BakeWidth). }
          for k := 1 to High(widths) do
          begin
            edge := widths[k].Width;
            stretched := nil;
            ScaleImage(src.Bitmap, nil, edge, edge, stretched);
            System.Move(stretched[0], Place(k, i)^, PtrInt(edge) * edge * SizeOf(TRGBAQuad));
          end;
        finally
          src.Free;
        end;
      end;
    { Which of them are the real thing, by the list they came from. }
    for k := 0 to High(widths) do
    begin
      edge := 0;
      while FWidths[edge].Width <> widths[k].Width do Inc(edge);
      for i := 0 to n - 1 do
      begin
        widths[k].Real[i] := (k = 0) or ((APlan[i] >= 0) and FWidths[edge].Real[APlan[i]]);
        if not widths[k].Real[i] then Inc(widths[k].Missing);
      end;
    end;

    Clear;
    inherited ReadData(data[0]);
    if Length(widths) > 1 then
    begin
      others := TMemoryStream.Create;
      others.WriteBuffer('Li', 2);
      head := NtoLE(LongWord(High(widths)));
      others.WriteBuffer(head, SizeOf(head));
      for k := 1 to High(widths) do
      begin
        others.CopyFrom(data[k], data[k].Size);
        FreeAndNil(data[k]);
      end;
      others.Position := 0;
      inherited ReadAdvData(others);
    end;
    FBaked := fresh;
    FWidths := widths;
  finally
    others.Free;
    for k := 0 to High(data) do data[k].Free;
  end;
end;

constructor TTyCustomVirtualImageList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FGlyphCache := TTyPictureCache.Create(TyGlyphCacheCapacity, TyPictureCacheBytes);
  FNames := TTyNameList.Create;
  TStringList(FNames).OnChange := @NamesChanged;
  FIndexOf := specialize TDictionary<string, Integer>.Create;
  FSlotOf := specialize TDictionary<string, Integer>.Create;
  FBaseSize := 16;
  FMultiResolution := True;
  { Lets LCL pick a registered resolution per monitor instead of stretching the base one. }
  Scaled := True;
  inherited OnGetWidthForPPI := @WidthAskedFor;
  FGlyphColor := TyGlyphColorDefault;   { the ink of whoever draws -- see the property's note }
  FGlyphCacheVersion := -1;
  FDisabledGrayscale := False;               { #421 }
  FDisabledOpacity := TyGhostedAlpha;
  FDisabledSuffix := '';
end;

destructor TTyCustomVirtualImageList.Destroy;
begin
  { Off the sources' change lists. The free notification would take us off too, but a source
    can outlive every form -- the bundled Lucide font is a process-wide singleton. }
  if FCollection <> nil then FCollection.RemoveHandlerOnChange(@SourceChanged);
  if FIconFont <> nil then FIconFont.RemoveHandlerOnChange(@SourceChanged);
  DropGlyphCache;
  TStringList(FNames).OnChange := nil;   { must not fire into a half-freed component }
  FNames.Free;
  FIndexOf.Free;
  FSlotOf.Free;
  { Nil, not just freed: the owner's broadcast reaches this list's own Notification during the
    inherited destructor, and that takes a dying watcher's methods off FChangeHandlers. }
  FreeAndNil(FChangeHandlers);
  inherited Destroy;
  FGlyphCache.Free;   { after it: the inherited destructor still sends Notification here }
end;

procedure TTyCustomVirtualImageList.DropGlyphCache;
begin
  FGlyphCache.Clear;
end;

const
  { What a glyph left at TyGlyphColorDefault is drawn in when no host supplies an ink: the
    baked rasters an LCL control draws, a caller that passes none. Opaque, so it is never
    invisible. }
  GlyphInkWithoutHost = TTyColor($FF000000);

function TTyCustomVirtualImageList.GlyphInk(AInk: TTyColor): TTyColor;
begin
  if FGlyphColor <> TyGlyphColorDefault then
    Result := FGlyphColor
  else if AInk <> TyGlyphColorDefault then
    Result := AInk
  else
    Result := GlyphInkWithoutHost;
end;

{ An image from the collection as a mask in AInk: its alpha kept, its colour replaced, and an
  ink that is itself translucent (a ghosted row's) fading it as much as it fades a font glyph. }
procedure TintAsMask(ABmp: TBGRABitmap; AInk: TTyColor);
begin
  TyTintBitmapAlpha(ABmp, AInk);
  if TyAlphaOf(AInk) < 255 then TyFadeBitmapAlpha(ABmp, TyAlphaOf(AInk));
end;

const
  cDimmed = 8;   { see FGlyphCache }
  cGreyed = 4;

{ The key FGlyphCache has for a picture of ASource, dimmed or not: a glyph is its codepoint. }
function GlyphKey(ASource: Integer; ACode: Cardinal): Integer;
begin
  Result := ASource or Integer(ACode shl 4);   { a codepoint has 21 bits }
end;

function TTyCustomVirtualImageList.FindGlyph(ASource: Integer; const AName: string;
  ASizePx: Integer; AColor: TTyColor): TBGRABitmap;
var
  info: TTyImageName;
begin
  { Another font file or family draws every glyph differently, and new pixels every picture made
    from that image; a cache that ignored it would keep serving the old ones. (Mapping a name to
    another codepoint needs nothing here: that is part of ASource.) }
  if (FIconFont <> nil) and (FGlyphCacheVersion <> FIconFont.FaceStamp) then
  begin
    DropGlyphCache;
    FGlyphCacheVersion := FIconFont.FaceStamp;
  end;
  if (FCollection <> nil) and (FTintCacheStamp <> FCollection.ChangeStamp) then
  begin
    FCollection.SyncNames;
    if FGlyphCache.Count > 0 then
    begin
      info := FCollection.FNewestName;
      while (info <> nil) and (info.FStamp > FTintCacheStamp) do
      begin
        FGlyphCache.DropName(info.FName);
        info := info.FOlder;
      end;
    end;
    FTintCacheStamp := FCollection.ChangeStamp;
  end;
  Result := FGlyphCache.Find(AName, ASizePx, ASource, AColor);
end;

function TTyCustomVirtualImageList.CachedGlyph(ASource: Integer; const AName: string;
  ACode: Cardinal; ASizePx: Integer; AColor: TTyColor): TBGRABitmap;
var
  src: TBGRABitmap;
  key: Integer;
begin
  key := GlyphKey(ASource, ACode);
  Result := FindGlyph(key, AName, ASizePx, AColor);
  if Result <> nil then Exit;
  { Rendered before the cache is touched, so a render that raises leaves it as it was. }
  if ASource = 1 then
  begin
    src := FCollection.GetCachedBitmap(AName, ASizePx);   // borrowed
    if src = nil then Exit(nil);
    Result := src.Duplicate as TBGRABitmap;
    TintAsMask(Result, AColor);
  end
  else
    Result := FIconFont.RenderGlyph(AName, ASizePx, AColor);
  Result := FGlyphCache.Add(Result, AName, ASizePx, key, AColor);
end;

procedure TTyCustomVirtualImageList.SetCollection(AValue: TTyCustomImageCollection);
begin
  if FCollection = AValue then Exit;
  if FCollection <> nil then
  begin
    FCollection.RemoveHandlerOnChange(@SourceChanged);
    FCollection.RemoveFreeNotification(Self);
  end;
  FCollection := AValue;
  if FCollection <> nil then
  begin
    FCollection.FreeNotification(Self);
    FCollection.AddHandlerOnChange(@SourceChanged);
  end;
  { Tinted images of the old collection; two collections' stamps can coincide. }
  DropGlyphCache;
  FAutoKnown := False;   { and so can their epochs }
  if not (csLoading in ComponentState) then
  begin
    { Quiet: the Refill below rebuilds everything once. }
    FQuietNames := True;
    try
      SyncAutoFill;
    finally
      FQuietNames := False;
    end;
  end;
  Refill;
  Changed;
end;

procedure TTyCustomVirtualImageList.SetIconFont(AValue: TTyCustomIconFont);
begin
  if FIconFont = AValue then Exit;
  if FIconFont <> nil then
  begin
    FIconFont.RemoveHandlerOnChange(@SourceChanged);
    FIconFont.RemoveFreeNotification(Self);
  end;
  FIconFont := AValue;
  if FIconFont <> nil then
  begin
    FIconFont.FreeNotification(Self);
    FIconFont.AddHandlerOnChange(@SourceChanged);
  end;
  DropGlyphCache;
  Refill;
  Changed;
end;

procedure TTyCustomVirtualImageList.SourceChanged(Sender: TObject);
begin
  { A load ends in Loaded, which rebuilds from everything; a list being freed has nobody to
    show anything to. }
  if ([csLoading, csDestroying] * ComponentState) <> [] then Exit;
  { AutoFill: the collection's names first. A change there goes through NamesChanged, which
    bakes only what moved and tells the consumers. }
  if (Sender = FCollection) and SyncAutoFill then Exit;
  { An image re-drawn, renamed or removed under a name this list shows, or the font edited:
    the slots that show it are stale. A change that reaches no baked slot (an image added
    under a name this list does not show) costs nothing. }
  if BakedSlotsStillStand then Exit;
  Fill(False);   // tells every TChangeLink
  Changed;
end;

function TTyCustomVirtualImageList.SyncAutoFill: Boolean;
var
  mine: TTyNameList;
  i, n, same: Integer;
  epoch: Cardinal;
begin
  Result := False;
  if not FAutoFill then Exit;
  mine := TTyNameList(FNames);
  n := 0;
  epoch := 0;
  if FCollection <> nil then
  begin
    n := FCollection.Count;   // brings FNamesEpoch up to date
    epoch := FCollection.FNamesEpoch;
  end;
  { Compared first, so a change that leaves the names as they were (new pixels under an old
    name) is not also a change of Names -- unless they are known to be the same: an image added
    at the end is one name to add, however many there are. }
  same := 0;
  if FAutoKnown and (epoch = FAutoEpoch) and (mine.Edits = FAutoEdits) then
    same := mine.Count
  else
    while (same < n) and (same < mine.Count) do
    begin
      Inc(TyImageNamesCompared);
      if FCollection.FNames[same].FName <> mine[same] then Break;
      Inc(same);
    end;
  FAutoKnown := FCollection <> nil;
  FAutoEpoch := epoch;
  FAutoEdits := mine.Edits;
  if (same = n) and (same = mine.Count) then Exit;
  FSyncingNames := True;
  try
    mine.BeginUpdate;
    try
      if same < mine.Count then
      begin
        mine.Clear;
        same := 0;
      end;
      for i := same to n - 1 do mine.Add(FCollection.FNames[i].FName);
      { Before the EndUpdate, which tells everybody: what a handler does to the names counts from
        here. The end of the bracket is one edit more. }
      FAutoEdits := mine.Edits + 1;
    finally
      mine.EndUpdate;
    end;
  finally
    FSyncingNames := False;
  end;
  Result := True;
end;

procedure TTyCustomVirtualImageList.SetAutoFill(AValue: Boolean);
begin
  if FAutoFill = AValue then Exit;
  FAutoFill := AValue;
  { On: the names become the collection's (NamesChanged bakes what moved). Off: the names it
    filled in stay, and from now on they are this list's own. During a load Loaded does it. }
  if FAutoFill and not (csLoading in ComponentState) then SyncAutoFill;
end;

function TTyCustomVirtualImageList.NamesIsStored: Boolean;
begin
  { The collection is the record of an AutoFill list's names; writing them as well would put a
    second copy in the .lfm that goes stale the moment the collection is edited. }
  Result := not FAutoFill;
end;

procedure TTyCustomVirtualImageList.SetTintImages(AValue: Boolean);
begin
  if FTintImages = AValue then Exit;
  FTintImages := AValue;
  DropGlyphCache;
  Refill;   // the baked side draws the images as masks now, or no longer does
  Changed;
end;

procedure TTyCustomVirtualImageList.DisabledLookChanged;
begin
  DropGlyphCache;   // the dimmed ones
  { The baked rasters are the ENABLED pictures (an LCL control fades them itself), so there is
    nothing to re-bake: the hosts that draw a disabled image are told to repaint. }
  if ([csLoading, csDestroying] * ComponentState) <> [] then Exit;
  MarkAsChanged;   // Change tells the links only once something is marked
  Change;          // every TChangeLink -- the controls showing this list
  Changed;
end;

procedure TTyCustomVirtualImageList.SetDisabledGrayscale(AValue: Boolean);
begin
  if FDisabledGrayscale = AValue then Exit;
  FDisabledGrayscale := AValue;
  DisabledLookChanged;
end;

procedure TTyCustomVirtualImageList.SetDisabledOpacity(AValue: Byte);
begin
  if FDisabledOpacity = AValue then Exit;
  FDisabledOpacity := AValue;
  DisabledLookChanged;
end;

procedure TTyCustomVirtualImageList.SetDisabledSuffix(const AValue: string);
begin
  if FDisabledSuffix = AValue then Exit;
  FDisabledSuffix := AValue;
  DisabledLookChanged;
end;

procedure TTyCustomVirtualImageList.SetGlyphColor(AValue: TTyColor);
begin
  if FGlyphColor = AValue then Exit;
  FGlyphColor := AValue;
  DropGlyphCache;
  Refill;
  Changed;
end;

procedure TTyCustomVirtualImageList.SetNames(AValue: TStrings);
var
  i: Integer;
  same: Boolean;
begin
  if FAutoFill then
  begin
    { The Object Inspector's Names editor lands here -- on OK even when nothing was edited, and
      that is no attempt to change anything. Only a real change is refused out loud, which beats
      an OK that silently snaps back; in code the write is just ignored (see AutoFill). }
    if AValue = nil then
      same := FNames.Count = 0
    else
      same := AValue.Count = FNames.Count;
    if same and (AValue <> nil) then
      for i := 0 to FNames.Count - 1 do
        if AValue[i] <> FNames[i] then
        begin
          same := False;
          Break;
        end;
    if not same and (csDesigning in ComponentState) and not (csLoading in ComponentState) then
      raise EInvalidOperation.Create(rsTyVirtualImageListAutoFillNames);
    Exit;
  end;
  FNames.Assign(AValue);   { fires NamesChanged, which drops the cache and announces }
end;

procedure TTyCustomVirtualImageList.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  { A watcher on the change list that is freed leaves it, the rule TTyIconFont follows. }
  if Operation = opRemove then RemoveAllHandlersOfObject(AComponent);
  if (Operation = opRemove) and (AComponent = FCollection) then
  begin
    { Off its change list before the field goes: opRemove also comes from RemoveComponent, the
      collection then lives on and would keep calling SourceChanged -- into this list after it is
      freed, since the destructor, finding nil, takes nothing off. (A collection being destroyed
      has already dropped its change list; RemoveHandlerOnChange is a no-op then.) }
    FCollection.RemoveHandlerOnChange(@SourceChanged);
    FCollection := nil;
    FAutoKnown := False;
    FBakeValid := False;   // the slots show a source that no longer exists
    DropGlyphCache;        // tinted images of it
    { An AutoFill list follows its collection into having no names, and its slots go with them,
      so Count and Names.Count agree and a consumer is told once. Not while this list or its
      owner is being taken apart: nobody is left to show anything to, and a rebuild then would
      only be thrown away. }
    if FAutoFill and not (csDestroying in ComponentState)
       and not ((Owner <> nil) and (csDestroying in Owner.ComponentState)) then
    begin
      FQuietNames := True;   // the Refill below rebuilds once
      try
        FNames.Clear;
      finally
        FQuietNames := False;
      end;
      Refill;    // its EndUpdate tells every TChangeLink
      Changed;
    end;
  end;
  if (Operation = opRemove) and (AComponent = FIconFont) then
  begin
    FIconFont.RemoveHandlerOnChange(@SourceChanged);   // as for the collection above
    FIconFont := nil;
    FBakeValid := False;
    { The cached glyph belongs to a font that is going away. }
    DropGlyphCache;
  end;
end;

{ 0 = nothing, 1 = the collection, 2 = the icon font. }
function TTyCustomVirtualImageList.ResolveSource(AIndex: Integer; out AName: string;
  out ACode: Cardinal): Integer;
begin
  AName := NameOf(AIndex);
  Result := SourceOfName(AName, ACode);
end;

function TTyCustomVirtualImageList.SourceOfName(const AName: string; out ACode: Cardinal): Integer;
begin
  Result := 0;
  ACode := 0;
  if AName = '' then Exit;
  if (FCollection <> nil) and (FCollection.IndexOf(AName) >= 0) then Exit(1);
  if FIconFont <> nil then ACode := FIconFont.CodepointOf(AName);
  if ACode > 0 then Result := 2;
end;

function TTyCustomVirtualImageList.RenderByName(ASource: Integer; const AName: string;
  ASizePx: Integer; AInk: TTyColor): TBGRABitmap;
begin
  case ASource of
    1:
      begin
        Result := FCollection.GetBitmap(AName, ASizePx);   // a copy: ours to tint
        if FTintImages then TintAsMask(Result, GlyphInk(AInk));
      end;
    2: Result := FIconFont.RenderGlyph(AName, ASizePx, GlyphInk(AInk));
  else
    Result := TBGRABitmap.Create(ASizePx, ASizePx, BGRAPixelTransparent);
  end;
end;

function TTyCustomVirtualImageList.CachedByName(ASource: Integer; const AName: string;
  ACode: Cardinal; ASizePx: Integer; AInk: TTyColor): TBGRABitmap;
begin
  Result := nil;
  if ASizePx < 1 then ASizePx := 1;
  case ASource of
    1:
      if FTintImages then
        // Borrowed: the tinted copy lives in this list's cache, keyed by the ink.
        Result := CachedGlyph(1, AName, 0, ASizePx, GlyphInk(AInk))
      else
        // Borrowed: owned by the collection's render cache (nil when the name is missing).
        Result := FCollection.GetCachedBitmap(AName, ASizePx);
    2:
      // Borrowed: the font has no cache of its own, so the list keeps the glyphs it rendered.
      Result := CachedGlyph(2, AName, ACode, ASizePx, GlyphInk(AInk));
  end;
end;

function TTyCustomVirtualImageList.SourceTakesInk(ASource: Integer; AInk: TTyColor): Boolean;
begin
  if (AInk = TyGlyphColorDefault) or (FGlyphColor <> TyGlyphColorDefault) then Exit(False);
  case ASource of
    1: Result := FTintImages;
    2: Result := True;
  else
    Result := False;
  end;
end;

function TTyCustomVirtualImageList.DisabledNameOf(AIndex: Integer): string;
var
  code: Cardinal;
begin
  Result := '';
  if FDisabledSuffix = '' then Exit;
  Result := NameOf(AIndex);
  if Result = '' then Exit;
  Result := Result + FDisabledSuffix;
  if SourceOfName(Result, code) = 0 then Result := '';
end;

function TTyCustomVirtualImageList.CachedDisabledIndex(AIndex, ASizePx: Integer;
  AInk: TTyColor; AFade: Boolean): TBGRABitmap;
var
  nm: string;
  src, key: Integer;
  code: Cardinal;
  bmp: TBGRABitmap;
begin
  if ASizePx < 1 then ASizePx := 1;
  { The pair first: authored disabled art, drawn as it is. }
  nm := DisabledNameOf(AIndex);
  if nm <> '' then
  begin
    src := SourceOfName(nm, code);
    Result := CachedByName(src, nm, code, ASizePx, AInk);
    if Result <> nil then Exit;
  end;
  Result := nil;
  src := ResolveSource(AIndex, nm, code);
  if src = 0 then Exit;
  bmp := CachedByName(src, nm, code, ASizePx, AInk);
  { Drawn in the host's ink: that is a disabled row's ink already, faded or greyed by the
    theme as the text beside it is. }
  if (bmp = nil) or SourceTakesInk(src, AInk) then Exit(bmp);
  if not (AFade or FDisabledGrayscale) then Exit(bmp);
  { The ink that does not reach the picture is not part of its key: one dimmed copy serves all. }
  if AFade then key := GlyphKey(src + cDimmed, code) else key := GlyphKey(src + cGreyed, code);
  Result := FindGlyph(key, nm, ASizePx, FGlyphColor);
  if Result <> nil then Exit;
  Result := bmp.Duplicate as TBGRABitmap;
  if AFade then TyDisableBitmap(Result, FDisabledOpacity, FDisabledGrayscale)
  else TyDisableBitmap(Result, 255, True);
  Result := FGlyphCache.Add(Result, nm, ASizePx, key, FGlyphColor);
end;

function TTyCustomVirtualImageList.RenderDisabledIndex(AIndex, ASizePx: Integer;
  AInk: TTyColor): TBGRABitmap;
begin
  Result := CachedDisabledIndex(AIndex, ASizePx, AInk);
  if Result <> nil then Result := Result.Duplicate as TBGRABitmap;
end;

function TTyCustomVirtualImageList.GetDefaultSize: Integer;
begin
  { FBaseSize, not Width: they are the same after every Refill, but Width is public and
    writable and writing it CLEARS the list (SetWidth -> SetWidthHeight -> Clear). Reporting
    the size this list will actually rebuild at is the honest answer; the next Refill restores
    Width to match. }
  Result := FBaseSize;
end;

procedure TTyCustomVirtualImageList.SetDefaultSize(AValue: Integer);
begin
  if AValue < 1 then AValue := 1;
  if FBaseSize = AValue then Exit;
  FBaseSize := AValue;
  { One path: Refill -> ApplySize -> SetWidthHeight, so Width can never disagree with the size
    this property reports. }
  Refill;
end;

procedure TTyCustomVirtualImageList.SetMultiResolution(AValue: Boolean);
begin
  if FMultiResolution = AValue then Exit;
  FMultiResolution := AValue;
  Refill;
end;

function TTyCustomVirtualImageList.GetTyVersion: string;
begin
  Result := TyVersion;
end;

procedure TTyCustomVirtualImageList.ApplySize;
var
  w: Integer;
begin
  w := FBaseSize;
  if w < 1 then w := 1;
  { SetWidthHeight CLEARS the list. Harmless here and only here, because Refill calls this
    before it adds anything. }
  SetWidthHeight(w, w);
  { The BASE WIDTH -- see the class comment. Count routes through GetResolution(FWidth) and
    GetResolution creates a resolution for a width that is not registered, so a plain bounds
    check would rescale every image in the list. No other width: one that LCL knows gets a copy
    of every image added, scaled by LCL, and nobody may ever look at it (#627). BakeWidth
    registers the others as they are asked for. }
  RegisterResolutions([w]);
  SetLength(FWidths, 1);
  FWidths[0].Width := w;
  FWidths[0].Real := nil;
  FWidths[0].Missing := 0;
end;

procedure TTyCustomVirtualImageList.Loaded;
begin
  inherited Loaded;
  { AutoFill: the names come from the collection, which the reader has delivered by now (a
    collection on a form read later announces itself from its own Loaded). Quiet: the Refill
    below bakes them once. }
  FQuietNames := True;
  try
    SyncAutoFill;
  finally
    FQuietNames := False;
  end;
  { Not the constructor: the .lfm has not delivered Names/Collection/IconFont yet there. }
  Refill;
end;

procedure TTyCustomVirtualImageList.DefineProperties(Filer: TFiler);
var
  di, ancDi: LongInt;
begin
  { `inherited` is deliberately NOT called, and the whole chain is accounted for:
      TPersistent.DefineProperties        - empty
      TLCLComponent                       - does not override
      TComponent.DefineProperties         - defines only Left/Top from DesignInfo, re-done below
      TCustomImageList.DefineProperties   - defines only Bitmap/BitmapAdv, dropped on purpose
    Dropping the blob outright rather than emptying it through WriteData is what keeps an
    EXISTING .lfm byte-identical: empty overrides still leave `Bitmap = { }` and
    `BitmapAdv = { }` behind, which rewrites every form holding one of these the first time the
    IDE saves it. The blob is stale by construction anyway -- rasters baked on whatever machine
    last saved the form, at that machine's DPI, discarded and rebuilt by Loaded. }
  di := DesignInfo;
  ancDi := 0;
  if Filer.Ancestor is TComponent then ancDi := TComponent(Filer.Ancestor).DesignInfo;
  Filer.DefineProperty('Left', @ReadDesignLeft, @WriteDesignLeft,
    LongRec(di).Lo <> LongRec(ancDi).Lo);
  Filer.DefineProperty('Top', @ReadDesignTop, @WriteDesignTop,
    LongRec(di).Hi <> LongRec(ancDi).Hi);
  { Read-only tolerance for an .lfm written by a build that DID emit the blob: the reader
    ignores HasData and fires on a name match, so these consume and discard rather than
    failing to load the form. }
  Filer.DefineBinaryProperty('Bitmap', @SwallowLegacyBlob, nil, False);
  Filer.DefineBinaryProperty('BitmapAdv', @SwallowLegacyBlob, nil, False);
end;

procedure TTyCustomVirtualImageList.ReadDesignLeft(Reader: TReader);
var di: LongInt;
begin
  di := DesignInfo;
  LongRec(di).Lo := Reader.ReadInteger;
  DesignInfo := di;
end;

procedure TTyCustomVirtualImageList.WriteDesignLeft(Writer: TWriter);
var di: LongInt;
begin
  di := DesignInfo;
  Writer.WriteInteger(LongRec(di).Lo);
end;

procedure TTyCustomVirtualImageList.ReadDesignTop(Reader: TReader);
var di: LongInt;
begin
  di := DesignInfo;
  LongRec(di).Hi := Reader.ReadInteger;
  DesignInfo := di;
end;

procedure TTyCustomVirtualImageList.WriteDesignTop(Writer: TWriter);
var di: LongInt;
begin
  di := DesignInfo;
  Writer.WriteInteger(LongRec(di).Hi);
end;

procedure TTyCustomVirtualImageList.SwallowLegacyBlob(AStream: TStream);
begin
  if AStream <> nil then AStream.Seek(0, soEnd);
end;

procedure TTyCustomVirtualImageList.Refill;
begin
  Fill(True);
end;

procedure TTyCustomVirtualImageList.Fill(AWhole: Boolean);
var
  plan: TSlotPlan;
  i, renders: Integer;
begin
  if csLoading in ComponentState then Exit;
  { Asked again while a fill runs -- a consumer's change handler, called from the EndUpdate
    below. A second fill from there would end in its own EndUpdate, tell the same handler again,
    and so on without end. So it is not run there: when the slots still stand (the handler only
    asked, nothing changed since they were baked) it is dropped; when the handler changed Names
    in a way that needs a rebuild, the fill runs once more after this one. }
  if FFilling then
  begin
    if not BakedSlotsStillStand then FRefillAgain := True;
    Exit;
  end;
  repeat
    FRefillAgain := False;
    FFilling := True;
    try
      { Half of the icons, and a rebuild is as good: it starts from nothing, so whatever else may
        be wrong with the slots goes with it. }
      if AWhole or not PlanSlots(plan, renders) or (renders * 2 >= Length(plan)) then
        plan := nil;
      FBakeValid := False;
      { Bracketed, so the consumers' TChangeLinks fire once, at the end, with every slot in
        place. Unbracketed they heard it from inside Clear, with the list empty: harmless for a
        control that only invalidates, wrong for one that measures in its handler -- and since
        #309 a collection edit rebuilds the list while the controls showing it are live. }
      BeginUpdate;
      try
        if plan <> nil then
        begin
          i := 0;
          if Length(plan) = Length(FBaked) then
            while (i < Length(plan)) and (plan[i] = i) do Inc(i);
          if i < Length(plan) then BuildSlots(plan);
          { An edit of the font that reached no slot is told all the same: a consumer may show the
            glyph without its being one of the names (DisabledSuffix). }
          MarkAsChanged;
          NoteBaked(0);
        end
        else
        begin
          Clear;
          ApplySize;
          FBaked := nil;
          if FNames.Count > 0 then
          begin
            BakeSlots(0);
            Inc(FFillCount);
          end
          else
            NoteBaked(0);
        end;
      finally
        EndUpdate;
      end;
    finally
      FFilling := False;
    end;
    AWhole := False;
  until not FRefillAgain;
end;

function TTyCustomVirtualImageList.RenderSlot(AIndex, AWidth: Integer;
  out ASlot: TSlot): TBGRABitmap;
var
  source: Integer;
begin
  source := ResolveSource(AIndex, ASlot.Name, ASlot.Code);
  ASlot.Image := source = 1;
  ASlot.Fellow := -1;
  Result := RenderByName(source, ASlot.Name, AWidth, TyGlyphColorDefault);
  Inc(FSlotsRendered);
end;

procedure TTyCustomVirtualImageList.RenderSlotTo(AIndex, AWidth: Integer; ADest: PRGBAQuad;
  out ASlot: TSlot);
var
  src: TBGRABitmap;
begin
  if (FCollection <> nil) and not FTintImages and (AIndex < FNames.Count)
     and (FCollection.IndexOf(FNames[AIndex]) >= 0) then
  begin
    { An image in its own colours: out of the collection's cache as it is, without a copy. }
    ASlot.Name := FNames[AIndex];
    ASlot.Image := True;
    ASlot.Code := 0;
    ASlot.Fellow := -1;
    CopySlotPixels(FCollection.GetCachedBitmap(ASlot.Name, AWidth), ADest, AWidth);
    Inc(FSlotsRendered);
    Exit;
  end;
  src := RenderSlot(AIndex, AWidth, ASlot);
  try
    CopySlotPixels(src, ADest, AWidth);
  finally
    src.Free;
  end;
end;

procedure TTyCustomVirtualImageList.BakeSlots(AFrom: Integer);
var
  i, k, n, edge, growBy: Integer;
  src: TBGRABitmap;
  bmp: TBitmap;
  data: TMemoryStream;
begin
  n := FNames.Count;
  SetLength(FBaked, n);
  { The base size only (#627): rendering all four as a form loaded was a third of the start of
    examples/modern/admin, for monitors that are not there. A width that has been asked for
    before gets a stretched copy from AddSlice, which BakeWidth replaces the next time.

    A render is never nil and always the requested square, so a name that resolves to nothing
    lands as a blank slot and index i stays index i. Several controls here carry hand-written
    index constants; a fill that skipped a bad name would renumber everything after it. }
  edge := FWidths[0].Width;
  if (AFrom = 0) and (Length(FWidths) = 1) and (ResolutionCount = 1)
     and not GetResolution(edge).HandleAllocated then
  begin
    { All of them, and nothing there yet: put together beside the list and handed over in one
      piece, as BuildSlots does it. AddSlice makes a TBitmap of each, reads it back through an
      FPImage and lets the list grow by four. }
    data := NewSlotData(n, edge);
    try
      for i := 0 to n - 1 do
        RenderSlotTo(i, edge, PRGBAQuad(PByte(data.Memory) + cSlotDataHead) + PtrInt(i) * edge * edge,
          FBaked[i]);
      inherited ReadData(data);
    finally
      data.Free;
    end;
  end
  else
  begin
    { LCL makes room for AllocBy more each time, copying all there is. }
    growBy := AllocBy;
    if AllocBy < AFrom div 4 then AllocBy := AFrom div 4;
    try
      for i := AFrom to n - 1 do
      begin
        src := RenderSlot(i, edge, FBaked[i]);
        try
          bmp := src.Bitmap;    { owned by src -- not freed separately }
          AddSlice(bmp, Rect(0, 0, bmp.Width, bmp.Height));
          Inc(TyImageSlicesAdded);
        finally
          src.Free;
        end;
      end;
    finally
      AllocBy := growBy;
    end;
  end;
  for k := 0 to High(FWidths) do
  begin
    SetLength(FWidths[k].Real, FNames.Count);   // the new ones False
    if k = 0 then
      for i := AFrom to FNames.Count - 1 do FWidths[k].Real[i] := True
    else
      Inc(FWidths[k].Missing, FNames.Count - AFrom);
  end;
  NoteBaked(AFrom);
end;

procedure TTyCustomVirtualImageList.BakeWidth(AWidth: Integer);
var
  i, k: Integer;
  src: TBGRABitmap;
  slot: TSlot;
begin
  { Not in the middle of a fill, nor while the slots are not what the names say: the fill to
    come starts from nothing. }
  if FFilling or not FBakeValid or (AWidth <= 0) then Exit;
  k := High(FWidths);
  while (k >= 0) and (FWidths[k].Width <> AWidth) do Dec(k);
  if k < 0 then
  begin
    if not FMultiResolution then Exit;   { LCL stretches the base size }
    k := Length(FWidths);
    SetLength(FWidths, k + 1);
    FWidths[k].Width := AWidth;
    FWidths[k].Real := nil;
    SetLength(FWidths[k].Real, Length(FBaked));
    FWidths[k].Missing := Length(FBaked);
  end;
  if FWidths[k].Missing = 0 then Exit;
  RegisterResolutions([AWidth]);
  for i := 0 to High(FBaked) do
  begin
    if FWidths[k].Real[i] then Continue;
    src := RenderSlot(i, AWidth, slot);
    try
      { nobody is told: this runs inside the paint that asked, and to it nothing changed }
      ReplaceSliceCentered(i, AWidth, src.Bitmap, False);
    finally
      src.Free;
    end;
    FWidths[k].Real[i] := True;
    Dec(FWidths[k].Missing);
  end;
end;

procedure TTyCustomVirtualImageList.WidthAskedFor(Sender: TCustomImageList; AImageWidth,
  APPI: Integer; var AResultWidth: Integer);
begin
  if Assigned(FOnWidthForPPI) then FOnWidthForPPI(Sender, AImageWidth, APPI, AResultWidth);
  BakeWidth(AResultWidth);
end;

function TTyCustomVirtualImageList.GetBakedResolution(AImageWidth: Integer): TCustomImageListResolution;
begin
  BakeWidth(AImageWidth);
  Result := inherited Resolution[AImageWidth];
end;

function TTyCustomVirtualImageList.NameOf(AIndex: Integer): string;
begin
  if (AIndex >= 0) and (AIndex < FNames.Count) then
    Result := FNames[AIndex]
  else
    Result := '';
end;

const
  cAnswersKept = 1000;

{ AName with its ASCII letters in lower case, and whether it is ASCII all through. The very same
  string when there is nothing to change. }
function AsciiLower(const AName: string; out AIsAscii: Boolean): string;
var
  i: Integer;
  upper: Boolean;
begin
  AIsAscii := True;
  upper := False;
  for i := 1 to Length(AName) do
    case AName[i] of
      'A'..'Z': upper := True;
      #128..#255: AIsAscii := False;
    end;
  if upper then Result := LowerCase(AName) else Result := AName;
end;

procedure TTyCustomVirtualImageList.IndexNames;
var
  i: Integer;
  key: string;
  ascii: Boolean;
begin
  if FIndexEdits = TTyNameList(FNames).Edits then Exit;
  FIndexOf.Clear;
  for i := 0 to FNames.Count - 1 do
  begin
    key := AsciiLower(FNames[i], ascii);
    if ascii then FIndexOf.TryAdd(key, i);   // the first of several stays
  end;
  FIndexEdits := TTyNameList(FNames).Edits;
end;

function TTyCustomVirtualImageList.IndexOf(const AName: string): Integer;
var
  key: string;
  ascii: Boolean;
begin
  { A control asks for its icon by name at every paint, so the answers are kept until the names
    change.

    A name in ASCII, as nearly all of them are, is the first one that is the same but for the case
    of its letters: CompareText's answer, looked up. For any other the rule is
    TStringList.IndexOf's, which puts each name through the locale (#662). No table answers for
    that, so such a name is searched for as before, once. }
  IndexNames;
  key := AsciiLower(AName, ascii);
  if not ascii then key := AName;
  Inc(TyImageNamesCompared);
  if FIndexOf.TryGetValue(key, Result) then Exit;
  if ascii then Exit(-1);
  Inc(TyImageNamesCompared, FNames.Count);
  Result := FNames.IndexOf(AName);
  { An application may ask for any number of names that are not there. }
  if FIndexOf.Count < FNames.Count * 2 + cAnswersKept then FIndexOf.Add(key, Result);
end;

function TTyCustomVirtualImageList.RenderIndex(AIndex, ASizePx: Integer;
  AInk: TTyColor): TBGRABitmap;
var
  nm: string;
  src: Integer;
  code: Cardinal;
begin
  if ASizePx < 1 then ASizePx := 1;
  // Neither source has it (no source at all, index out of range, unknown name) -> an empty
  // transparent square of the requested size. Never nil, as before.
  src := ResolveSource(AIndex, nm, code);
  Result := RenderByName(src, nm, ASizePx, AInk);
end;

function TTyCustomVirtualImageList.CachedIndex(AIndex, ASizePx: Integer;
  AInk: TTyColor): TBGRABitmap;
var
  nm: string;
  src: Integer;
  code: Cardinal;
begin
  src := ResolveSource(AIndex, nm, code);
  Result := CachedByName(src, nm, code, ASizePx, AInk);   // borrowed; nil for nothing
end;

function TTyCustomVirtualImageList.TakesHostInk(AIndex: Integer): Boolean;
var
  nm: string;
  code: Cardinal;
begin
  if FGlyphColor <> TyGlyphColorDefault then Exit(False);
  case ResolveSource(AIndex, nm, code) of
    1: Result := FTintImages;
    2: Result := True;
  else
    Result := False;
  end;
end;

procedure TTyCustomVirtualImageList.Draw(ACanvas: TCanvas; AX, AY, AIndex: Integer;
  AEnabled: Boolean);
begin
  // The one place the two polarities meet. Named here rather than at each call site so
  // there is exactly one `not` to get wrong, and it is under a test.
  DrawIndex(ACanvas, AIndex, AX, AY, FBaseSize, not AEnabled);
end;

procedure TTyCustomVirtualImageList.DrawIndex(ACanvas: TCanvas; AIndex, AX, AY, ASizePx: Integer;
  AGhosted: Boolean; AInk: TTyColor);
var
  bmp: TBGRABitmap;
begin
  if ACanvas = nil then Exit;
  if ASizePx < 1 then ASizePx := 1;
  { Borrowed, so nothing to free. nil means "nothing to draw" (no Collection / bad index /
    missing name) -- where we previously blitted a fully transparent square, which was a visual
    no-op anyway. Ghosted, it is the disabled picture (#421): the pair, or a copy faded /
    greyed; a glyph drawn in the host's ink is not dimmed as well: see the declaration.
    The False keeps the icon's alpha. }
  if AGhosted then
    bmp := CachedDisabledIndex(AIndex, ASizePx, AInk)
  else
    bmp := CachedIndex(AIndex, ASizePx, AInk);
  if bmp <> nil then TyDrawBitmap(ACanvas, bmp, AX, AY, False);
end;

initialization
  { Required for the .lfm half of the streaming to work at RUN time: the reader
    instantiates a child component by looking its class name up in this registry,
    so without it a form carrying an image collection fails to load with "Class
    TTyImageCollection not found" — the design-time pixels would stream out and
    never come back. TTyTreeView registers itself the same way. }
  RegisterClass(TTyImageCollection);
  RegisterClass(TTyVirtualImageList);

end.
