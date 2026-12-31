unit tyControls.ControlList;
{$mode objfpc}{$H+}

{ TTyControlList: a virtual list whose rows are drawn from ONE item designed in the form -- the
  counterpart of Delphi's TControlList (Vcl.ControlList, 10.4.2+).

  HOW IT WORKS. In the designer the controls dropped on the list ARE its children, laid out in
  the item area at the top left (ItemWidth x ItemHeight; the rest of the box is hatched). They
  are written to the form file as the list's children, the shape a VCL form has. When the form
  is read at run time they go into a hidden template instead (GetChildParent): a parentless
  container the size of one item. It starts at the size the item was designed at, before LCL
  notes how far each control is from the item's edges (ReadState), and follows the item from
  then on, so an Anchor keeps its distance (#715). For every row on screen the list fires
  OnBeforeDrawItem, in which the application fills the template's controls from its data (a
  caption, an image index), and then paints the template's controls into the row, through the
  same LM_PAINT call LCL uses to paint a graphic control on its parent. Nothing is created per
  row: a list of 100,000 items costs what one screenful costs.

  WHICH CONTROLS. Graphic controls only (TGraphicControl descendants: TTyLabel, TTyImage,
  TTyShape, TTyBadge, TTyProgressBar, TTyControlListButton, LCL's TLabel, TImage, TShape ...),
  as in VCL: a windowed control has a window of its own and cannot be painted once per row.
  The designer drops a windowed control on the form instead (ChildClassAllowed).

  THE ROW CACHE. A painted row is kept as a bitmap keyed by its index, its size and its state
  (hot, selected, focused, disabled) and blitted while none of them changes: scrolling renders
  only the rows that come into view, a hover renders the two rows it moves between. The cache
  is dropped by Invalidate -- the application calls it after changing its data or the template,
  or UpdateItem for one row. Scrolling, hover and selection repaint without dropping it.

  EACH ROW FOR ITSELF. One template serves all rows, so nothing a row's layout does to it may
  be there when the next one is filled. The template has a layout at rest, one per item size;
  a control that is hidden then has its place in it as well, for the rows that show it. A row
  is filled from there; if that shows, hides, moves or enlarges a control, the row is laid
  out for itself, painted, and the controls go back (TTyControlListTemplate, LayRowOut and
  RowDone). A layout starts from the sizes the controls were given, never from what an earlier
  one made of them, and keeps the order of the aligned ones. Only places go back: a Visible, a
  Caption or a Font a row sets stays until another one sets it, and so do the bounds it sets
  itself. Not so an Align, Anchors, an AnchorSide, Constraints or an AutoSize, in whichever
  event of the row it is set: LCL gives the control other bounds with it, and those cannot be
  told from the ones the row sets. After the row such a control is again what it was before it,
  bounds and all (TakeBack).

  A list whose rows differ keeps with every painted row where its controls are and which are
  shown (TRowPlaces): that is what the mouse, the hints and ItemControlAtPos ask. A list whose
  rows are all laid out alike keeps nothing.

  INTERACTION. The rows are pictures, so the list routes the mouse itself: a press selects the
  row (OnChange, OnItemClick), a release over the same control of the same row clicks that
  control (its OnClick runs with ItemIndex = the row), a double click on a row is
  OnItemDblClick. TTyControlListButton is the button made for this: it shows hot and pressed
  in the row the pointer is on, and its OnClick reports the row through ItemIndex.

  THEME. The list's type key TyControlList hangs under TyListBox, the item's TyControlListItem
  under TyListItem (states: :hover = hot, :active = selected, :focus = selected while the list
  has the focus, :disabled = an item OnEnableItem turned off), the button's TyControlListButton
  under TyButton. ItemColor and ItemSelectionOptions are views of --controllist-* tokens in the
  list's own StyleOverride. }

interface

uses
  Classes, SysUtils, Types, Math, Controls, Graphics, LCLType, LCLIntf, LMessages, Forms,
  ImgList, StdCtrls, Buttons, BGRABitmap,
  tyControls.Types, tyControls.StyleModel, tyControls.Css.Parser, tyControls.Painter,
  tyControls.Base,
  tyControls.Controller, tyControls.ScrollBar, tyControls.ImageDraw, tyControls.ComboBox,
  tyControls.TyLabel;

const
  { The --controllist-* tokens the properties are views of (in the list's own StyleOverride; a
    theme may declare them too). A colour token not declared, or transparent, is no colour:
    the item rule of the theme decides. An alpha token is 0..255, 255 = the colour as it is. }
  TyControlListItemColorToken     = '--controllist-item-color';
  TyControlListHotColorToken      = '--controllist-hot-color';
  TyControlListSelectedColorToken = '--controllist-selected-color';
  TyControlListFocusedColorToken  = '--controllist-focused-color';
  TyControlListHotAlphaToken      = '--controllist-hot-alpha';
  TyControlListSelectedAlphaToken = '--controllist-selected-alpha';
  TyControlListFocusedAlphaToken  = '--controllist-focused-alpha';
  TyControlListHotInkToken        = '--controllist-hot-ink';
  TyControlListSelectedInkToken   = '--controllist-selected-ink';
  TyControlListFocusedInkToken    = '--controllist-focused-ink';

  { The item a new list has, logical px: Delphi's default height, the full width. }
  TyControlListDefaultItemHeight = 70;

type
  TTyCustomControlList = class;

  { How the items are laid out. cltSingle: one column, scrolled vertically. With an ItemWidth,
    cltMultiTopToBottom fills rows left to right as many items wide as fit, scrolled vertically;
    cltMultiLeftToRight fills columns top to bottom as many items high as fit, scrolled
    sideways. Without an ItemWidth (0) every layout is cltSingle, as in VCL. }
  TTyControlListColumnLayout = (cltSingle, cltMultiTopToBottom, cltMultiLeftToRight);

  { Sender first, as every event in this library. }
  TTyControlListDrawItemsEvent = procedure(Sender: TObject; ACanvas: TCanvas;
    ARect: TRect) of object;
  TTyControlListEnableItemEvent = procedure(Sender: TObject; AIndex: Integer;
    var AEnabled: Boolean) of object;
  TTyControlListShowControlEvent = procedure(Sender: TObject; AIndex: Integer;
    AControl: TControl; var AVisible: Boolean) of object;
  TTyControlListEnableControlEvent = procedure(Sender: TObject; AIndex: Integer;
    AControl: TControl; var AEnabled: Boolean) of object;
  { AHint arrives with the hint of the control under the pointer in that item (or the list's
    own); the handler may replace it. '' shows none. }
  TTyControlListItemHintEvent = procedure(Sender: TObject; AIndex: Integer;
    var AHint: string) of object;

  { The space around each item, logical px: the gap between two items is the right (bottom)
    margin of one plus the left (top) margin of the next. Delphi's TMargins. }
  TTyControlListItemMargins = class(TPersistent)
  private
    FLeft, FTop, FRight, FBottom: Integer;
    FOnChange: TNotifyEvent;
    procedure SetMargin(AIndex, AValue: Integer);
  public
    procedure Assign(Source: TPersistent); override;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  published
    property Left: Integer index 0 read FLeft write SetMargin default 0;
    property Top: Integer index 1 read FTop write SetMargin default 0;
    property Right: Integer index 2 read FRight write SetMargin default 0;
    property Bottom: Integer index 3 read FBottom write SetMargin default 0;
  end;

  { The look of a hot, a selected and a focused (selected while the list has the focus) item.
    Each colour is a VIEW of a --controllist-* token in the list's own StyleOverride, as every
    look property in this library is: clDefault (the default) leaves the theme's item rule in
    charge, a colour writes the token, a theme may declare the tokens itself. Not written to the
    form file: StyleOverride carries them. An Alpha below 255 fades that state's fill, whichever
    colour it is (the theme's or the one set here). }
  TTyControlListSelectionOptions = class(TPersistent)
  private
    FList: TTyCustomControlList;
    FUseFontColorForLabels: Boolean;
    function GetColor(AIndex: Integer): TColor;
    procedure SetColor(AIndex: Integer; AValue: TColor);
    function GetAlpha(AIndex: Integer): Byte;
    procedure SetAlpha(AIndex: Integer; AValue: Byte);
    procedure SetUseFontColorForLabels(AValue: Boolean);
  public
    constructor Create(AList: TTyCustomControlList);
    procedure Assign(Source: TPersistent); override;
  published
    property HotColor: TColor index 0 read GetColor write SetColor stored False default clDefault;
    property SelectedColor: TColor index 1 read GetColor write SetColor stored False default clDefault;
    property FocusedColor: TColor index 2 read GetColor write SetColor stored False default clDefault;
    property HotColorAlpha: Byte index 0 read GetAlpha write SetAlpha stored False default 255;
    property SelectedColorAlpha: Byte index 1 read GetAlpha write SetAlpha stored False default 255;
    property FocusedColorAlpha: Byte index 2 read GetAlpha write SetAlpha stored False default 255;
    { The ink of the item in that state; a label in the item takes it (UseFontColorForLabels). }
    property HotFontColor: TColor index 3 read GetColor write SetColor stored False default clDefault;
    property SelectedFontColor: TColor index 4 read GetColor write SetColor stored False default clDefault;
    property FocusedFontColor: TColor index 5 read GetColor write SetColor stored False default clDefault;
    { True: the labels of a hot or selected item (TTyLabel, LCL's TLabel) are drawn in that
      item's ink while it is in that state -- on the theme's selection, which is a solid accent
      in most skins, a label keeps its contrast. False: they keep their own colour. Delphi's
      default is False; here it is True because the default selection is opaque. }
    property UseFontColorForLabels: Boolean read FUseFontColorForLabels
      write SetUseFontColorForLabels default True;
  end;

  { The template at run time: the item's controls, one item in size, with no parent so that it
    never appears and its controls never paint themselves. The list still lays its controls out
    (Relayout): an Align or an Anchor follows the item's width, an auto-sized TTyLabel follows
    the caption the application gives it. Its background, as the controls on it ask for it, is
    the background of the row being painted; their controller is the one the list is drawn
    with. }
  TTyControlListTemplate = class(TWinControl, ITyBackgroundHost, ITyControllerHost)
  private type
    { What the list knows of one control of the item. }
    TSlot = record
      Control: TControl;    // nil: freed since MatchSlots, by an OnChangeBounds say
      Align: TAlign;
      Asked: TRect;         // the bounds the application gave it, without what a layout added
      AskedIn: TSize;       // the item's size then
      Held: TRect;          // where the list left it: other bounds are the application's doing
      Rest: TRect;          // its place in the item at rest
      RestShown: Boolean;   // its Visible at rest
      LeftShown: Boolean;   // its Visible as the row painted last left it
      Turned: Boolean;      // the row being painted took it out of FOrder
    end;
    { What decides where a control stands, besides its bounds. }
    TSetup = record
      Align: TAlign;
      Anchors: TAnchors;
      SideOf: array[TAnchorKind] of TControl;
      Side: array[TAnchorKind] of TAnchorSideReference;
      AutoSize: Boolean;
      Least, Most: TSize;   // Constraints
    end;
    { A control before the row that is being painted. }
    TBefore = record
      Slot: TSlot;
      Setup: TSetup;
      Base: TRect;          // the bounds LCL had noted for it, see NoteBase
      BaseIn: TSize;
    end;
  private
    FList: TTyCustomControlList;
    FGround: TTyFill;
    FHasGround: Boolean;
    FLayoutDue: Boolean;   // a control came, went or changed since the last layout
    FSlots: array of TSlot;   // one per control, in the order of Controls
    { The aligned controls, those of one side in the order they stand in. LCL has none of its
      own: it sorts them by the far edge they have at the moment, which a longer caption moves
      past the neighbour's. A new one, hidden or not, gets its turn by where it was put: before
      the first painting beside the places the others were given (FSettled), as on a panel that
      is not on screen yet; then beside those they have. }
    FOrder: TFPList;
    FSettled: Boolean;     // painted once
    FAtRest: Boolean;      // with what the controls show now, the layout is the one at rest
    FBefore: array of TBefore;   // while a row is painted
    FOrderBefore: TFPList;       // FOrder before it
    FNotedIn: TSize;       // see NoteBase
    function AnyLoading: Boolean;
    { FSlots after controls came or went; True: one is new. }
    function MatchSlots: Boolean;
    { What the application changed since the list left the controls alone; True: something. }
    function TakeChanges: Boolean;
    procedure TakeBounds(var ASlot: TSlot);
    procedure Hold;
    { The sizes the application gave, for LCL to scale or to write to a form file; the places
      it gave the aligned controls too. }
    procedure PutAsked(APlacesToo: Boolean);
    procedure BeforeScaling;
    procedure AfterScaling;
    procedure LayOut;
    { The same with more controls than show now: with every one, as the designer has the item, or
      with those that have no turn yet. }
    procedure LayOutShowing(AEveryOne: Boolean);
    function LacksTurn(AControl: TControl): Boolean;
    { Before a layout that leaves hidden controls out: a turn for the new ones. }
    procedure GiveTurns;
    function ShowsRest: Boolean;
    { After a row was filled: lays it out if it needs a layout of its own. True: it is not the
      one at rest. }
    function LayRowOut: Boolean;
    { After a row was painted: the controls go back to the layout at rest. }
    procedure RowDone;
    { LCL measures anchors from the bounds that were set last, in a parent of the size it had
      then, and another Align starts from them. Makes ABase and AIn those; AControl is left at
      ABounds. }
    procedure NoteBase(AControl: TControl; const ABase: TRect; const AIn: TSize;
      const ABounds: TRect);
    function SetupOf(AControl: TControl): TSetup;
    { Around a row, and a question about one (BeginAsking). A control whose TSetup is another one
      after it becomes what it was. }
    procedure BeforeRow;
    procedure TakeBack;
    procedure KeepOrder(AList: TFPList);
  protected
    procedure DoAutoAdjustLayout(const AMode: TLayoutAdjustmentPolicy;
      const AXProportion, AYProportion: Double); override;
    function GetClientRect: TRect; override;
    function DoAlignChildControls(TheAlign: TAlign; AControl: TControl; AControlList: TFPList;
      var ARect: TRect): Boolean; override;
    function ChildClassAllowed(ChildClass: TClass): Boolean; override;
    { ITyBackgroundHost: the ground of the row being painted, laid over this item. }
    function OwnBackground(out AFill: TTyFill): Boolean;
    { ITyControllerHost. The template has no parent, so the search for a controller would end
      here: it goes on from the list. }
    function LocalController: TTyCustomStyleController;
    procedure ParentControllerChanged;
  public
    constructor CreateFor(AList: TTyCustomControlList);
    destructor Destroy; override;
    procedure RemoveControl(AControl: TControl); override;
    { How LCL is asked for a layout. It gives none to a container without a window, so the
      request is kept for the list (EnsureTemplateSize). }
    procedure AdjustSize; override;
    { Lay the item at rest out for the current size now (LCL would only once a handle exists). }
    procedure Relayout;
    { The same for an item of another size. }
    procedure SizeTo(AWidth, AHeight: Integer);
    { The bounds a form file has: those of the designer, for an item of that size. }
    procedure LayOutToWrite(AWidth, AHeight: Integer);
    { Whether a control in the item sizes itself (a layout is then due after every fill). }
    function HasAutoSized: Boolean;
    property List: TTyCustomControlList read FList;
  end;

  TTyCustomControlList = class(TTyCustomControl, ITyScrollBarFrameHost)
  private type
    { One kept row. }
    TRowEntry = record
      Index: Integer;
      W, H: Integer;
      State: Integer;
      Bmp: TBitmap;
      Used: Boolean;
    end;
    { Where the controls of one row are, as it was last painted in this size and state. }
    TRowPlaces = record
      Index: Integer;
      W, H: Integer;
      State: Integer;
      Controls: array of TControl;   // compared, never used
      Rects: array of TRect;         // in the item
      Shown: array of Boolean;       // Visible, before OnShowControl
    end;
    { A question the application's handler is answering: which event, about which item and which
      control (nil for an item's). They stand on the stack, the innermost first. }
    TQuestionKind = (qkItemEnabled, qkControlShown, qkControlEnabled);
    PQuestion = ^TQuestion;
    TQuestion = record
      Kind: TQuestionKind;
      Index: Integer;
      Control: TControl;   // compared, never used
      Outer: PQuestion;
      OfARow: Boolean;   // asked while no row is painted; the handler may set what one would
    end;
    { Where everything is, device px, client coordinates. }
    TLayout = record
      Content: TRect;          // the rows' viewport: inside the padding, off the bars
      IW, IH: Integer;         // one item, without its margins
      CW, CH: Integer;         // one cell: the item with its margins
      MarL, MarT: Integer;     // the margins before the item in its cell
      Cols: Integer;           // items across (vertical layouts)
      Rows: Integer;           // items down (cltMultiLeftToRight)
      Lines: Integer;          // rows (vertical) or columns (horizontal) of the whole list
      Horizontal: Boolean;     // scrolled sideways
      Extent: Int64;           // the content's length along the scroll axis
      Viewport: Integer;       // the viewport's length along it
    end;
  private
    FTemplate: TTyControlListTemplate;
    FItemCount: Integer;
    FItemIndex: Integer;
    FItemHeight: Integer;
    FItemWidth: Integer;
    FItemMargins: TTyControlListItemMargins;
    FColumnLayout: TTyControlListColumnLayout;
    FMultiSelect: Boolean;
    FMarkDisabledItem: Boolean;
    FSmoothWheel: Boolean;
    FSelOptions: TTyControlListSelectionOptions;
    FSelBits: array of LongWord;
    FAnchor: Integer;
    FHotIndex: Integer;
    FHotControl: TControl;
    FDownIndex: Integer;
    FDownControl: TControl;
    FReleasingPointer: Boolean;   // inside an ordinary release (LCL drops the capture first)
    FMousePos: TPoint;
    FMouseKnown: Boolean;
    FScrollPos: Integer;
    FVBar, FHBar: TTyScrollBar;
    FSyncingBars: Boolean;
    FAddingInternal: Boolean;
    FLayout: TLayout;
    FLayoutValid: Boolean;
    FCursorLoan: TTyCursorLoan;
    { The row cache (see the unit header). }
    FRows: array of TRowEntry;
    FRowCache: Boolean;
    FKeepCache: Integer;
    FRendered: Int64;
    { See the unit header: only while the rows differ in their layout. }
    FRowsDiffer: Boolean;
    FPlaces: array of TRowPlaces;
    FPaintedPlaces: Integer;  // that many of them are the last painting's, the rest was asked for
    FHoldTemplate: Boolean;   // while the form's DPI pass scales the list itself
    FAskingEnabled: Boolean;  // inside OnEnableItem
    FAsked: PQuestion;        // the questions that are being answered, nil for none
    { The item being painted, -1 outside a row's paint: what a TTyControlListButton asks. }
    FPaintIndex: Integer;
    FPainting: Boolean;
    FOnChange: TNotifyEvent;
    FOnItemClick: TNotifyEvent;
    FOnItemDblClick: TNotifyEvent;
    FOnBeforeDrawItem, FOnAfterDrawItem: TTyDrawItemEvent;
    FOnBeforeDrawItems, FOnAfterDrawItems: TTyControlListDrawItemsEvent;
    FOnEnableItem: TTyControlListEnableItemEvent;
    FOnEnableControl: TTyControlListEnableControlEvent;
    FOnShowControl: TTyControlListShowControlEvent;
    FOnGetItemHint: TTyControlListItemHintEvent;
    procedure SetItemCount(AValue: Integer);
    procedure SetItemIndex(AValue: Integer);
    procedure SetItemHeight(AValue: Integer);
    procedure SetItemWidth(AValue: Integer);
    procedure SetItemMargins(AValue: TTyControlListItemMargins);
    procedure SetColumnLayout(AValue: TTyControlListColumnLayout);
    procedure SetMultiSelect(AValue: Boolean);
    procedure SetMarkDisabledItem(AValue: Boolean);
    procedure SetSelOptions(AValue: TTyControlListSelectionOptions);
    function GetItemColor: TColor;
    procedure SetItemColor(AValue: TColor);
    function GetSelected(AIndex: Integer): Boolean;
    procedure SetSelected(AIndex: Integer; AValue: Boolean);
    function GetSelectedCount: Integer;
    procedure MarginsChanged(Sender: TObject);
    { --- selection bits --- }
    function BitGet(AIndex: Integer): Boolean;
    procedure BitSet(AIndex: Integer; AValue: Boolean);
    procedure BitsClear;
    procedure BitsRange(ALo, AHi: Integer; AValue: Boolean);
    { --- layout --- }
    function InternalColumnLayout: TTyControlListColumnLayout;
    function ScrollBarThickness: Integer;
    procedure ComputeLayout(out L: TLayout; AVBar, AHBar: Boolean);
    function Layout: TLayout;
    procedure LayoutChanged;
    procedure SyncBars;
    procedure BarChanged(Sender: TObject);
    function MaxScroll: Integer;
    procedure SetScrollPos(AValue: Integer);
    function CellRect(AIndex: Integer; const L: TLayout): TRect;
    procedure VisibleRange(const L: TLayout; out AFirst, ALast: Integer);
    { The template at this size, its controls laid out for it if the size or one of them
      changed. Not while one is still being loaded: until its Loaded it measures its anchors
      against the item as it was designed. Nor between the list's own scaling and that of the
      controls (FHoldTemplate): they are scaled within the size they stand in. Nor while a row
      is painted. AIfDue: also when only one of them changed; False leaves that to the next
      painting. }
    procedure SizeTemplate(AWidth, AHeight: Integer; AIfDue: Boolean);
    procedure EnsureTemplateSize(const L: TLayout);
    { The item as the designer shows it, device px at APPI: no padding, margin or scroll bar. }
    function DesignItemSize(APPI: Integer): TSize;
    procedure SyncTemplateFont;
    { --- painting --- }
    procedure RepaintKeep;
    { The kept pictures are not the rows' any more; the bitmaps are used again. }
    procedure DropRowCache;
    { The bitmaps go. }
    procedure FreeRowCache;
    function FindRow(AIndex, AW, AH, AState: Integer): Integer;
    function AcquireRow(AIndex, AW, AH, AState: Integer): Integer;
    procedure ReleaseUnusedRows;
    function StateKey(const AState: TOwnerDrawState): Integer;
    { The slot of row AIndex's picture, painted now unless it is kept. AItem: its rectangle. }
    function RowPicture(AIndex: Integer; const L: TLayout; const AItem: TRect;
      const AState: TOwnerDrawState): Integer;
    { --- rows of different layout --- }
    { The template's controls as they are now. }
    function PlacesNow: TRowPlaces;
    procedure KeepPlaces(const APlaces: TRowPlaces);
    procedure ForgetPlaces(AFirst, ALast: Integer);
    { Row AIndex's places in its present state; False when every row has the template's.
      APaintIt: a row that has not been painted in that state is painted for the answer. }
    function FindPlaces(AIndex: Integer; APaintIt: Boolean; out APlaces: TRowPlaces): Boolean;
    { AControl's rectangle and Visible in APlaces; both left alone when it is not there. }
    procedure PlaceIn(const APlaces: TRowPlaces; AControl: TControl; var ARect: TRect;
      var AShown: Boolean);
    { Whether the application is to be asked: False inside the event for that very question, and
      for one about an item there is none of, asked in a handler. So no question leads back to
      itself, and none goes on for ever from item to item. }
    function MayAsk(AKind: TQuestionKind; AIndex: Integer; AControl: TControl): Boolean;
    { Around the event. }
    procedure BeginAsking(out AQuestion: TQuestion; AKind: TQuestionKind; AIndex: Integer;
      AControl: TControl);
    procedure EndAsking(const AQuestion: TQuestion);
    { Where row AIndex has AControl, in the item. }
    function RectInRow(AIndex: Integer; AControl: TControl): TRect;
    function ItemTyStates(const AState: TOwnerDrawState): TTyStateSet;
    procedure ItemLook(const AState: TOwnerDrawState; out AFill: TTyFill; out AInk: TTyColor;
      out ACorners: TTyCorners);
    procedure ListGround(const ARect: TRect; out AFill: TTyFill);
    procedure RenderItem(ACanvas: TCanvas; AIndex, AW, AH: Integer;
      const AState: TOwnerDrawState; const AClientRect: TRect; AFillGround: Boolean);
    procedure DrawRow(ACanvas: TCanvas; AIndex, AW, AH: Integer;
      const AState: TOwnerDrawState; const AClientRect: TRect; AFillGround: Boolean);
    procedure PaintTemplateControls(ACanvas: TCanvas; AIndex: Integer;
      const AState: TOwnerDrawState; AInk: TTyColor; AUseInk: Boolean);
    procedure PaintRuntime(ACanvas: TCanvas);
    procedure PaintDesign(ACanvas: TCanvas);
    { --- interaction --- }
    procedure UpdateHot(X, Y: Integer);
    procedure SetHotState(AIndex: Integer; AControl: TControl);
    procedure ClickItem(AIndex: Integer; AShift: TShiftState);
    procedure MoveByKey(ATarget: Integer; AShift: TShiftState; AForward: Boolean);
    function NextEnabled(AFrom: Integer; AForward: Boolean): Integer;
    procedure ScrollIntoView(AIndex: Integer);
    procedure DoItemClick;
    procedure CMHintShow(var Message: TLMessage); message CM_HINTSHOW;
    procedure WMLButtonUp(var Message: TLMLButtonUp); message LM_LBUTTONUP;
  protected
    function GetStyleTypeKey: string; override;   // 'TyControlList', child of 'TyListBox'
    { The item's type key, 'TyControlListItem' (child of 'TyListItem'). }
    function GetItemStyleTypeKey: string; virtual;
    { ITyScrollBarFrameHost }
    function ScrollBarFrameStyle: TTyStyleSet;
    function EmbedsScrollBar(ABar: TTyScrollBar): Boolean;
    function ChildClassAllowed(ChildClass: TClass): Boolean; override;
    function GetChildParent: TComponent; override;
    procedure AdjustClientRect(var ARect: TRect); override;
    function ThemesChildBackdrop: Boolean; override;
    procedure ReadState(Reader: TReader); override;
    procedure Loaded; override;
    procedure FontChanged(Sender: TObject); override;
    procedure Resize; override;
    { Another theme may have another padding or other borders. }
    procedure StyleLayoutChanged; override;
    procedure Paint; override;
    procedure PointerStateChanged; override;
    procedure UpdateChildControllers; override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure CaptureChanged; override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint): Boolean; override;
    procedure CMBiDiModeChanged(var Message: TLMessage); message CM_BIDIMODECHANGED;
    procedure DoChange; virtual;
    { The two halves of a row's paint the application hooks; virtual so a descendant can fill
      the template itself. ARect is the item in its own coordinates, (0, 0, ItemWidth,
      ItemHeight) in device px, on ACanvas whose origin is the item's corner. }
    procedure DoBeforeDrawItem(AIndex: Integer; ACanvas: TCanvas; const ARect: TRect;
      AState: TOwnerDrawState); virtual;
    procedure DoAfterDrawItem(AIndex: Integer; ACanvas: TCanvas; const ARect: TRect;
      AState: TOwnerDrawState); virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AutoAdjustLayout(AMode: TLayoutAdjustmentPolicy;
      const AFromPPI, AToPPI, AOldFormWidth, ANewFormWidth: Integer); override;
    procedure GetChildren(Proc: TGetChildProc; Root: TComponent); override;
    { Drops every kept row and repaints: what to call after the data behind the rows, or the
      template, changed. }
    procedure Invalidate; override;
    { Repaints item AIndex only (its kept picture is dropped). }
    procedure UpdateItem(AIndex: Integer); virtual;
    { Puts AControl into the item (a graphic control; any other is ignored, as in VCL). The way
      code adds a control at run time: Parent := ControlList1 puts it on the list itself. }
    procedure AddControlToItem(AControl: TControl; AUpdate: Boolean = False);
    { Item AIndex's rectangle, client coordinates, device px, without its margins (empty when
      the index is out of range). It may lie outside the client area. }
    function ItemRect(AIndex: Integer): TRect;
    { The item at a client point, -1 for none (a margin, the padding, past the last item). }
    function ItemAtPos(X, Y: Integer): Integer;
    { The control of the item under a client point, as the item AIndex shows it (visible and
      enabled there), or nil. }
    function ItemControlAtPos(AIndex, X, Y: Integer): TControl;
    { The answers OnEnableItem, OnShowControl and OnEnableControl give for an item; virtual.
      IsControlVisible starts from the control's Visible in that very row, where rows differ in
      it: a row that has to be painted for that is, OnBeforeDrawItem included. Asked while a row
      is painted, it knows that row and those painted before. Asked by a handler of one of the
      events about the very thing it is being asked about, they give the answer without it. }
    function IsItemEnabled(AIndex: Integer): Boolean; virtual;
    function IsControlVisible(AIndex: Integer; AControl: TControl): Boolean; overload; virtual;
    function IsControlEnabled(AIndex: Integer; AControl: TControl): Boolean; virtual;
    { How item AIndex is drawn now: odSelected (odFocused with it while the list has the focus),
      odHotLight, odDisabled. }
    function GetItemState(AIndex: Integer): TOwnerDrawState;
    { Scrolls item AIndex into view. }
    procedure MakeItemVisible(AIndex: Integer);
    procedure ClearSelection;
    procedure SelectAll;
    { The template at run time: the container of the item's controls (the list itself in the
      designer). }
    function ItemControls: TWinControl;
    { Paints the list as Paint does, onto ACanvas at its origin (the list's client size). }
    procedure RenderTo(ACanvas: TCanvas);
    { The scroll position along the scroll axis, device px. }
    property ScrollPos: Integer read FScrollPos write SetScrollPos;
    { The item under the pointer, -1 for none. }
    property HotItemIndex: Integer read FHotIndex;
    { The item being painted while a row is painted (in OnBeforeDrawItem, OnAfterDrawItem and in
      a template control's Paint), -1 otherwise. }
    property PaintingItemIndex: Integer read FPaintIndex;
    property Selected[AIndex: Integer]: Boolean read GetSelected write SetSelected;
    property SelectedCount: Integer read GetSelectedCount;
    { Keep painted rows as bitmaps (see the unit header). True by default; False paints every
      row afresh on every paint. }
    property RowCache: Boolean read FRowCache write FRowCache;
    { How many rows have been painted afresh since the list was made (for measuring). }
    property RenderedItemCount: Int64 read FRendered;
    { How many rows are kept as pictures at the moment (for measuring). }
    function KeptRowCount: Integer;
  public
    property TabStop default True;
    property ItemCount: Integer read FItemCount write SetItemCount default 0;
    property ItemIndex: Integer read FItemIndex write SetItemIndex default -1;
    { One item's size, logical px. ItemWidth 0 = as wide as the list. }
    property ItemHeight: Integer read FItemHeight write SetItemHeight
      default TyControlListDefaultItemHeight;
    property ItemWidth: Integer read FItemWidth write SetItemWidth default 0;
    property ItemMargins: TTyControlListItemMargins read FItemMargins write SetItemMargins;
    property ColumnLayout: TTyControlListColumnLayout read FColumnLayout write SetColumnLayout
      default cltSingle;
    { The background of an item at rest: a view of --controllist-item-color (clDefault: the
      theme's). }
    property ItemColor: TColor read GetItemColor write SetItemColor stored False default clDefault;
    property ItemSelectionOptions: TTyControlListSelectionOptions read FSelOptions
      write SetSelOptions;
    { An item OnEnableItem turned off is drawn faded (the theme's disabled opacity). }
    property MarkDisabledItem: Boolean read FMarkDisabledItem write SetMarkDisabledItem
      default True;
    { With Ctrl (toggle) and Shift (range) the user selects several items; ItemIndex is the
      current one. }
    property MultiSelect: Boolean read FMultiSelect write SetMultiSelect default False;
    { The wheel scrolls by pixels rather than by whole items. }
    property SmoothMouseWheelScrolling: Boolean read FSmoothWheel write FSmoothWheel
      default False;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnItemClick: TNotifyEvent read FOnItemClick write FOnItemClick;
    property OnItemDblClick: TNotifyEvent read FOnItemDblClick write FOnItemDblClick;
    property OnBeforeDrawItem: TTyDrawItemEvent read FOnBeforeDrawItem write FOnBeforeDrawItem;
    property OnAfterDrawItem: TTyDrawItemEvent read FOnAfterDrawItem write FOnAfterDrawItem;
    property OnBeforeDrawItems: TTyControlListDrawItemsEvent read FOnBeforeDrawItems
      write FOnBeforeDrawItems;
    property OnAfterDrawItems: TTyControlListDrawItemsEvent read FOnAfterDrawItems
      write FOnAfterDrawItems;
    property OnEnableItem: TTyControlListEnableItemEvent read FOnEnableItem write FOnEnableItem;
    property OnEnableControl: TTyControlListEnableControlEvent read FOnEnableControl
      write FOnEnableControl;
    property OnShowControl: TTyControlListShowControlEvent read FOnShowControl
      write FOnShowControl;
    property OnGetItemHint: TTyControlListItemHintEvent read FOnGetItemHint
      write FOnGetItemHint;
  end;

  { TTyControlList publishes TTyCustomControlList's properties; everything lives in
    TTyCustomControlList. }
  TTyControlList = class(TTyCustomControlList)
  published
    property Version;
    property Align;
    property Anchors;
    property BorderSpacing;
    property Constraints;
    property Enabled;
    property Visible;
    property Font;
    property ParentFont;
    property ShowHint;
    property ParentShowHint;
    property PopupMenu;
    property TabOrder;
    property TabStop;
    property DragMode;
    property DragKind;
    property DragCursor;
    property StyleClass;
    property StyleOverride;
    property Controller;
    property ItemCount;
    property ItemIndex;
    property ItemHeight;
    property ItemWidth;
    property ItemMargins;
    property ColumnLayout;
    property ItemColor;
    property ItemSelectionOptions;
    property MarkDisabledItem;
    property MultiSelect;
    property SmoothMouseWheelScrolling;
    property OnChange;
    property OnItemClick;
    property OnItemDblClick;
    property OnBeforeDrawItem;
    property OnAfterDrawItem;
    property OnBeforeDrawItems;
    property OnAfterDrawItems;
    property OnEnableItem;
    property OnEnableControl;
    property OnShowControl;
    property OnGetItemHint;
    property OnClick;
    property OnDblClick;
    property OnContextPopup;
    property OnDragDrop;
    property OnDragOver;
    property OnEndDrag;
    property OnStartDrag;
    property OnEnter;
    property OnExit;
    property OnKeyDown;
    property OnKeyPress;
    property OnKeyUp;
    property OnUTF8KeyPress;
    property OnMouseDown;
    property OnMouseEnter;
    property OnMouseLeave;
    property OnMouseMove;
    property OnMouseUp;
    property OnMouseWheel;
    property OnMouseWheelDown;
    property OnMouseWheelUp;
    property OnResize;
    property OnShowHint;
  end;

  { How a TTyControlListButton looks: a push button, a flat tool button (the button's
    `ghost` look), a link. }
  TTyControlListButtonStyle = (clbsPushButton, clbsToolButton, clbsLink);

  { A button for the item of a TTyControlList (Delphi's TControlListButton). A graphic control,
    so the list can paint it in every row; in the row under the pointer it shows hot and
    pressed. Its OnClick runs when it is clicked in a row, with the list's ItemIndex on that
    row. Elsewhere (on a form) it is an ordinary graphic button. }
  TTyCustomControlListButton = class(TTyGraphicControl)
  private
    FImageRef: TTyImageRef;
    FStyle: TTyControlListButtonStyle;
    FLayout: TButtonLayout;
    FSpacing: Integer;
    procedure ImageRefChanged(Sender: TObject);
    function GetImages: TCustomImageList;
    procedure SetImages(AValue: TCustomImageList);
    function GetImageIndex: Integer;
    procedure SetImageIndex(AValue: Integer);
    function GetImageName: string;
    procedure SetImageName(const AValue: string);
    function ImageIndexIsStored: Boolean;
    procedure SetStyle(AValue: TTyControlListButtonStyle);
    procedure SetLayout(AValue: TButtonLayout);
    procedure SetSpacing(AValue: Integer);
    function ToolLook(const AClass: string; const AStates: TTyStateSet): TTyStyleSet;
  protected
    function GetStyleTypeKey: string; override;   // 'TyControlListButton', child of 'TyButton'
    function CurrentStates: TTyStateSet; override;
    procedure TextChanged; override;
    procedure Loaded; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Paint; override;
    class function GetControlClassDefaultSize: TSize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    { The list whose item this button is in at run time, nil elsewhere. }
    function ControlList: TTyCustomControlList;
    property Images: TCustomImageList read GetImages write SetImages;
    property ImageName: string read GetImageName write SetImageName;
    property ImageIndex: Integer read GetImageIndex write SetImageIndex
      stored ImageIndexIsStored default -1;
    property Style: TTyControlListButtonStyle read FStyle write SetStyle default clbsPushButton;
    property Layout: TButtonLayout read FLayout write SetLayout default blGlyphLeft;
    { Between the image and the caption, logical px. }
    property Spacing: Integer read FSpacing write SetSpacing default 4;
  end;

  { TTyControlListButton publishes TTyCustomControlListButton's properties; everything lives
    in TTyCustomControlListButton. }
  TTyControlListButton = class(TTyCustomControlListButton)
  published
    property Version;
    property Align;
    property Anchors;
    property BorderSpacing;
    property Constraints;
    property Caption;
    property Enabled;
    property Visible;
    property Font;
    property ParentFont;
    property Hint;
    property ShowHint;
    property ParentShowHint;
    property PopupMenu;
    property Cursor;
    property StyleClass;
    property StyleOverride;
    property Controller;
    property Images;
    property ImageName;
    property ImageIndex;
    property Style;
    property Layout;
    property Spacing;
    property OnClick;
    property OnMouseDown;
    property OnMouseEnter;
    property OnMouseLeave;
    property OnMouseMove;
    property OnMouseUp;
  end;

implementation

type
  TControlAccess = class(TControl);

function SameFill(const A, B: TTyFill): Boolean;
begin
  Result := (A.Kind = B.Kind) and (A.Color = B.Color);
end;

{ The colour token AName as AList reads it (its own StyleOverride, then the theme), or False when
  it names no visible colour. }
function TokenColor(AList: TTyCustomControlList; const AName: string; out AColor: TTyColor): Boolean;
begin
  AColor := AList.StyleColor(AName, tyTransparent);
  Result := TyAlphaOf(AColor) > 0;
end;

function LclToTy(AColor: TColor): TTyColor;
var
  rgb: TColor;
begin
  rgb := ColorToRGB(AColor);
  Result := TyRGB(Red(rgb), Green(rgb), Blue(rgb));
end;

function WithAlpha(AColor: TTyColor; AAlpha: Integer): TTyColor;
begin
  Result := TyRGBA(TyRedOf(AColor), TyGreenOf(AColor), TyBlueOf(AColor), Byte(AAlpha));
end;

{ ATop over ABottom (both colours; ABottom opaque). }
function Blend(ABottom, ATop: TTyColor): TTyColor;
var
  a: Integer;
begin
  a := TyAlphaOf(ATop);
  Result := TyRGB(
    (TyRedOf(ATop) * a + TyRedOf(ABottom) * (255 - a)) div 255,
    (TyGreenOf(ATop) * a + TyGreenOf(ABottom) * (255 - a)) div 255,
    (TyBlueOf(ATop) * a + TyBlueOf(ABottom) * (255 - a)) div 255);
end;

{ TTyControlListItemMargins }

procedure TTyControlListItemMargins.SetMargin(AIndex, AValue: Integer);
begin
  if AValue < 0 then AValue := 0;
  case AIndex of
    0: if FLeft = AValue then Exit else FLeft := AValue;
    1: if FTop = AValue then Exit else FTop := AValue;
    2: if FRight = AValue then Exit else FRight := AValue;
    3: if FBottom = AValue then Exit else FBottom := AValue;
  end;
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TTyControlListItemMargins.Assign(Source: TPersistent);
begin
  if Source is TTyControlListItemMargins then
  begin
    FLeft := TTyControlListItemMargins(Source).FLeft;
    FTop := TTyControlListItemMargins(Source).FTop;
    FRight := TTyControlListItemMargins(Source).FRight;
    FBottom := TTyControlListItemMargins(Source).FBottom;
    if Assigned(FOnChange) then FOnChange(Self);
  end
  else
    inherited Assign(Source);
end;

{ TTyControlListSelectionOptions }

const
  CSelColorTokens: array[0..5] of string = (TyControlListHotColorToken,
    TyControlListSelectedColorToken, TyControlListFocusedColorToken, TyControlListHotInkToken,
    TyControlListSelectedInkToken, TyControlListFocusedInkToken);
  CSelAlphaTokens: array[0..2] of string = (TyControlListHotAlphaToken,
    TyControlListSelectedAlphaToken, TyControlListFocusedAlphaToken);

constructor TTyControlListSelectionOptions.Create(AList: TTyCustomControlList);
begin
  inherited Create;
  FList := AList;
  FUseFontColorForLabels := True;
end;

function TTyControlListSelectionOptions.GetColor(AIndex: Integer): TColor;
var
  c: TTyColor;
begin
  { What the list's own StyleOverride says; a transparent colour is none (clDefault). }
  if FList.OwnStyleColor(CSelColorTokens[AIndex], c) and (TyAlphaOf(c) > 0) then
    Result := TyColorToLCL(c)
  else
    Result := clDefault;
end;

procedure TTyControlListSelectionOptions.SetColor(AIndex: Integer; AValue: TColor);
var
  rgb: TColor;
begin
  { Set to what it shows, nothing is rewritten (the Object Inspector, Assign). }
  if GetColor(AIndex) = AValue then Exit;
  if (AValue = clDefault) or (AValue = clNone) then
    FList.StyleOverride := TyOverrideWith(FList.StyleOverride, CSelColorTokens[AIndex], '')
  else
  begin
    rgb := ColorToRGB(AValue);
    FList.StyleOverride := TyOverrideWith(FList.StyleOverride, CSelColorTokens[AIndex],
      Format('#%.2X%.2X%.2X', [Red(rgb), Green(rgb), Blue(rgb)]));
  end;
end;

function TTyControlListSelectionOptions.GetAlpha(AIndex: Integer): Byte;
var
  v: Integer;
begin
  if FList.OwnStyleMetric(CSelAlphaTokens[AIndex], v) then
    Result := Byte(EnsureRange(v, 0, 255))
  else
    Result := 255;
end;

procedure TTyControlListSelectionOptions.SetAlpha(AIndex: Integer; AValue: Byte);
begin
  if GetAlpha(AIndex) = AValue then Exit;
  if AValue = 255 then
    FList.StyleOverride := TyOverrideWith(FList.StyleOverride, CSelAlphaTokens[AIndex], '')
  else
    FList.StyleOverride := TyOverrideWith(FList.StyleOverride, CSelAlphaTokens[AIndex],
      IntToStr(AValue));
end;

procedure TTyControlListSelectionOptions.SetUseFontColorForLabels(AValue: Boolean);
begin
  if FUseFontColorForLabels = AValue then Exit;
  FUseFontColorForLabels := AValue;
  FList.Invalidate;
end;

procedure TTyControlListSelectionOptions.Assign(Source: TPersistent);
var
  i: Integer;
  src: TTyControlListSelectionOptions;
begin
  if Source is TTyControlListSelectionOptions then
  begin
    src := TTyControlListSelectionOptions(Source);
    for i := 0 to High(CSelColorTokens) do SetColor(i, src.GetColor(i));
    for i := 0 to High(CSelAlphaTokens) do SetAlpha(i, src.GetAlpha(i));
    UseFontColorForLabels := src.UseFontColorForLabels;
  end
  else
    inherited Assign(Source);
end;

{ TTyControlListTemplate }

constructor TTyControlListTemplate.CreateFor(AList: TTyCustomControlList);
begin
  FOrder := TFPList.Create;
  FOrderBefore := TFPList.Create;
  inherited Create(nil);
  FList := AList;
  ControlStyle := ControlStyle + [csAcceptsControls];
end;

destructor TTyControlListTemplate.Destroy;
begin
  { LCL detaches the controls without telling them. }
  TyUpdateChildControllers(Self);
  inherited Destroy;
  FreeAndNil(FOrder);
  FreeAndNil(FOrderBefore);
end;

const
  CSides = [alTop, alBottom, alLeft, alRight];
  CAligned = CSides + [alClient];

{ Whether the layout decides AControl's width (height): it is held at both sides. Its Align
  says so too, through the anchors that go with it. }
function WideByLayout(AControl: TControl): Boolean;
begin
  Result := [akLeft, akRight] * AControl.Anchors = [akLeft, akRight];
end;

function HighByLayout(AControl: TControl): Boolean;
begin
  Result := [akTop, akBottom] * AControl.Anchors = [akTop, akBottom];
end;

{ Whether AControl stands where its Align puts it, without Anchors of its own. }
function AlignOnly(AControl: TControl): Boolean;
begin
  Result := (AControl.Align in CAligned)
    and (AControl.Anchors = AnchorAlign[AControl.Align]);
end;

{ Whether AControl sizes itself in that direction. }
function OwnWidth(AControl: TControl): Boolean;
begin
  Result := AControl.AutoSize and not WideByLayout(AControl);
end;

function OwnHeight(AControl: TControl): Boolean;
begin
  Result := AControl.AutoSize and not HighByLayout(AControl);
end;

{ ARect as wide and as high as that, from the sides AControl is anchored to. }
function Resized(const ARect: TRect; AControl: TControl; AWidth, AHeight: Integer): TRect;
begin
  Result := ARect;
  if akLeft in AControl.Anchors then
    Result.Right := Result.Left + AWidth
  else
    Result.Left := Result.Right - AWidth;
  if akTop in AControl.Anchors then
    Result.Bottom := Result.Top + AHeight
  else
    Result.Top := Result.Bottom - AHeight;
end;

function TTyControlListTemplate.AnyLoading: Boolean;
var
  i: Integer;
begin
  for i := 0 to ControlCount - 1 do
    if csLoading in Controls[i].ComponentState then Exit(True);
  Result := False;
end;

function TTyControlListTemplate.MatchSlots: Boolean;
var
  old: array of TSlot;
  i, k: Integer;
  same: Boolean;
begin
  Result := False;
  same := Length(FSlots) = ControlCount;
  for i := 0 to ControlCount - 1 do
    if same and (FSlots[i].Control <> Controls[i]) then same := False;
  if same then Exit;
  old := Copy(FSlots, 0, Length(FSlots));
  SetLength(FSlots, ControlCount);
  for i := 0 to ControlCount - 1 do
  begin
    k := High(old);
    while (k >= 0) and (old[k].Control <> Controls[i]) do Dec(k);
    if k >= 0 then
      FSlots[i] := old[k]
    else
    begin
      Result := True;
      with FSlots[i] do
      begin
        Control := Controls[i];
        Align := Control.Align;
        Asked := Control.BoundsRect;
        AskedIn := TControlAccess(Control).BaseParentClientSize;
        Held := Asked;
        Rest := Asked;
        RestShown := Control.Visible;
        LeftShown := RestShown;
      end;
    end;
  end;
end;

procedure TTyControlListTemplate.TakeBounds(var ASlot: TSlot);
var
  c: TControl;
  r, want: TRect;
  x, y, w, h: Boolean;   // what the application changed
  aw, ah: Integer;

  { A side that grew to just what the text needs did so while other bounds were set. }
  function Given(ANow, AHeld, ALeast: Integer): Boolean;
  begin
    Result := (ANow <> AHeld) and not ((ANow > AHeld) and (ANow = ALeast));
  end;

  procedure Change(var ARect: TRect);
  var
    cx, cy: Integer;
  begin
    cx := ARect.Right - ARect.Left;
    cy := ARect.Bottom - ARect.Top;
    if w then cx := r.Right - r.Left;
    if h then cy := r.Bottom - r.Top;
    if x then ARect.Left := r.Left;
    if y then ARect.Top := r.Top;
    ARect.Right := ARect.Left + cx;
    ARect.Bottom := ARect.Top + cy;
  end;

begin
  c := ASlot.Control;
  r := c.BoundsRect;
  x := r.Left <> ASlot.Held.Left;
  y := r.Top <> ASlot.Held.Top;
  w := Given(c.Width, ASlot.Held.Right - ASlot.Held.Left, c.Constraints.EffectiveMinWidth);
  h := Given(c.Height, ASlot.Held.Bottom - ASlot.Held.Top, c.Constraints.EffectiveMinHeight);
  if c.Align <> ASlot.Align then
  begin
    { LCL gives it the bounds it was asked to have first. In a row there may be more to those: with
      one that the row has set LCL noted the others as the layout had made them, and a label that
      needs more height it leaves where it ends (DoConstrainedResize), which is higher up if it
      had grown upwards for the row painted last. }
    if FBefore <> nil then
    begin
      if (c.Height = c.Constraints.EffectiveMinHeight)
        and (r.Top = ASlot.Held.Bottom - c.Height) then y := False;
      want := ASlot.Asked;
      Change(want);
      if not EqualRect(want, r) then NoteBase(c, want, Types.Size(Width, Height), want);
      r := want;
    end;
    x := True;
    y := True;
    w := True;
    h := True;
  end;
  Change(ASlot.Asked);
  { Held at both sides it has its size from the item, and it is the far side that counts, in the
    item as it is now: the near one may be at another control. }
  if c.Align = alNone then
    with ASlot do
    begin
      if WideByLayout(c) then
        if w then
        begin
          Asked.Left := r.Left;
          Asked.Right := r.Right;
        end
        else
          Inc(Asked.Right, Width - AskedIn.cx);
      if HighByLayout(c) then
        if h then
        begin
          Asked.Top := r.Top;
          Asked.Bottom := r.Bottom;
        end
        else
          Inc(Asked.Bottom, Height - AskedIn.cy);
    end;
  ASlot.AskedIn := Types.Size(Width, Height);
  { It is put back to what it was given, not to what it had before: given that once more, LCL
    would see no change. }
  Change(ASlot.Rest);
  { Its place among the others of its side is open again if it was put somewhere. }
  if ((c.Align in [alLeft, alRight]) and x) or ((c.Align in [alTop, alBottom]) and y) then
  begin
    FOrder.Remove(c);
    ASlot.Turned := True;
  end;
  ASlot.Align := c.Align;
  { LCL has noted the bounds as the ones that were asked for, and anchors measure from them: the
    size a layout had added is not to be in there, nor what the control grew just now, which it
    does to the right and downwards whatever it is anchored to. }
  if c.Align <> alNone then Exit;
  want := r;
  if not OwnWidth(c) then
  begin
    if not w then want.Right := want.Left + ASlot.Held.Right - ASlot.Held.Left;
    aw := ASlot.Asked.Right - ASlot.Asked.Left;
    if WideByLayout(c) then want.Right := ASlot.Asked.Right
    else if akLeft in c.Anchors then want.Right := want.Left + aw
    else want.Left := want.Right - aw;
  end;
  if not OwnHeight(c) then
  begin
    if not h then want.Bottom := want.Top + ASlot.Held.Bottom - ASlot.Held.Top;
    ah := ASlot.Asked.Bottom - ASlot.Asked.Top;
    if HighByLayout(c) then want.Bottom := ASlot.Asked.Bottom
    else if akTop in c.Anchors then want.Bottom := want.Top + ah
    else want.Top := want.Bottom - ah;
  end;
  if not EqualRect(want, r) then
  begin
    TControlAccess(c).DoSetBounds(want.Left, want.Top, want.Right - want.Left,
      want.Bottom - want.Top);
    TControlAccess(c).UpdateBaseBounds(True, True, False);
  end;
end;

function TTyControlListTemplate.TakeChanges: Boolean;
var
  i: Integer;
begin
  Result := MatchSlots;
  for i := 0 to High(FSlots) do
    if (FSlots[i].Control <> nil) and ((FSlots[i].Align <> FSlots[i].Control.Align)
      or not EqualRect(FSlots[i].Held, FSlots[i].Control.BoundsRect)) then
    begin
      TakeBounds(FSlots[i]);
      Result := True;
    end;
end;

procedure TTyControlListTemplate.Hold;
var
  i: Integer;
begin
  for i := 0 to High(FSlots) do
    if FSlots[i].Control <> nil then FSlots[i].Held := FSlots[i].Control.BoundsRect;
end;

procedure TTyControlListTemplate.PutAsked(APlacesToo: Boolean);
var
  i, w, h: Integer;
  c: TControlAccess;
  r: TRect;
begin
  for i := 0 to High(FSlots) do
  begin
    c := TControlAccess(FSlots[i].Control);
    if c = nil then Continue;
    w := c.Width;
    h := c.Height;
    { Held at both sides it ends as far from the item's edge as it did when it was put there; it
      may be larger than that leaves, for what it shows. }
    if WideByLayout(c) then
    begin
      if (c.Align = alNone) and (c.AnchorSideRight.Control = nil) then
        w := Width - (c.BaseParentClientSize.cx - c.BaseBounds.Right) - c.Left;
    end
    else if not c.AutoSize then
      w := FSlots[i].Asked.Right - FSlots[i].Asked.Left;
    if HighByLayout(c) then
    begin
      if (c.Align = alNone) and (c.AnchorSideBottom.Control = nil) then
        h := Height - (c.BaseParentClientSize.cy - c.BaseBounds.Bottom) - c.Top;
    end
    else if not c.AutoSize then
      h := FSlots[i].Asked.Bottom - FSlots[i].Asked.Top;
    r := Resized(c.BoundsRect, c, w, h);
    if APlacesToo and (c.Align in CSides) then
      Types.OffsetRect(r, FSlots[i].Asked.Left - r.Left, FSlots[i].Asked.Top - r.Top);
    if not EqualRect(r, c.BoundsRect) then
      c.DoSetBounds(r.Left, r.Top, r.Right - r.Left, r.Bottom - r.Top);
  end;
  Hold;
end;

procedure TTyControlListTemplate.BeforeScaling;
begin
  TakeChanges;
  PutAsked(not FSettled);
end;

procedure TTyControlListTemplate.AfterScaling;
var
  i: Integer;
begin
  { What LCL notes is the scaled size itself; the control may be held to a larger one. }
  for i := 0 to High(FSlots) do
    with FSlots[i] do
    begin
      if (Control = nil) or AlignOnly(Control) then Continue;
      Asked := TControlAccess(Control).BaseBounds;
      AskedIn := TControlAccess(Control).BaseParentClientSize;
    end;
  Hold;
end;

procedure TTyControlListTemplate.DoAutoAdjustLayout(const AMode: TLayoutAdjustmentPolicy;
  const AXProportion, AYProportion: Double);
var
  i: Integer;
begin
  inherited DoAutoAdjustLayout(AMode, AXProportion, AYProportion);
  if not (AMode in [lapAutoAdjustWithoutHorizontalScrolling, lapAutoAdjustForDPI]) then Exit;
  { The controls are scaled by now, but not in what an Align decides: a row may give them another
    one. }
  for i := 0 to High(FSlots) do
    with FSlots[i] do
      if (Control <> nil) and AlignOnly(Control) then
        Asked := Bounds(Round(Asked.Left * AXProportion), Round(Asked.Top * AYProportion),
          Round((Asked.Right - Asked.Left) * AXProportion),
          Round((Asked.Bottom - Asked.Top) * AYProportion));
end;

procedure TTyControlListTemplate.LayOut;
var
  r: TRect;
  i, x, y, w, h: Integer;
  c: TControl;
  beingRead: Boolean;
begin
  { LCL lays a container out only once it has a window (TWinControl.DoAllAutoSize creates
    one first), and this one never has: it has no parent, on purpose. So its pass over the
    item, which gives every AutoSize control its preferred size as well, is started here.

    LCL starts from the bounds the controls happen to have. Two things of those would come out
    of an earlier layout: the size of a control that had to grow for its content (nothing makes
    it smaller again), and the order of the aligned ones (KeepOrder). While a form is read they
    are the ones that are being read. }
  beingRead := AnyLoading;
  if not beingRead then
    for i := 0 to High(FSlots) do
    begin
      c := FSlots[i].Control;
      if (c = nil) or not c.Visible then Continue;   { a hidden one LCL leaves out as well }
      x := c.Left;
      y := c.Top;
      w := c.Width;
      h := c.Height;
      with FSlots[i].Asked do
      begin
        if not c.AutoSize then
        begin
          if not WideByLayout(c) then w := c.Constraints.MinMaxWidth(Right - Left);
          if not HighByLayout(c) then h := c.Constraints.MinMaxHeight(Bottom - Top);
        end;
        if not FSettled and (c.Align in CSides) then
        begin
          x := Left;
          y := Top;
        end;
      end;
      TControlAccess(c).SetBoundsKeepBase(x, y, w, h);
    end;
  r := Rect(0, 0, Width, Height);
  AlignControls(nil, r);
  if not beingRead then Hold;
  FLayoutDue := False;
end;

function TTyControlListTemplate.LacksTurn(AControl: TControl): Boolean;
begin
  Result := (AControl.Align in CSides) and (FOrder.IndexOf(AControl) < 0);
end;

procedure TTyControlListTemplate.LayOutShowing(AEveryOne: Boolean);
var
  i, n: Integer;
  hidden: array of TControl;
begin
  hidden := nil;
  SetLength(hidden, ControlCount);
  n := 0;
  for i := 0 to ControlCount - 1 do
    if not Controls[i].Visible and (AEveryOne or LacksTurn(Controls[i])) then
    begin
      hidden[n] := Controls[i];
      Inc(n);
    end;
  try
    for i := 0 to n - 1 do hidden[i].Visible := True;
    LayOut;
  finally
    { An OnChangeBounds may have raised, or have freed one of them. }
    for i := 0 to n - 1 do
      if GetControlIndex(hidden[i]) >= 0 then hidden[i].Visible := False;
  end;
end;

procedure TTyControlListTemplate.GiveTurns;
var
  i: Integer;
  lacks, hides: Boolean;
begin
  lacks := False;
  hides := False;
  for i := 0 to ControlCount - 1 do
  begin
    if LacksTurn(Controls[i]) then lacks := True;
    if not Controls[i].Visible then hides := True;
  end;
  { They get it beside the ones that show (KeepOrder). A hidden one that has its turn is in no
    place to go by, except before the first painting: then each starts from where it was put. }
  if lacks and hides then LayOutShowing(not FSettled);
end;

procedure TTyControlListTemplate.Relayout;
var
  i: Integer;
  now: array of Boolean;
  hides: Boolean;
begin
  if AnyLoading then
  begin
    { Each control notes in its Loaded where it is, and that has to be its place in the designer,
      which shows them all. If one is hidden after that a layout is due, as always. }
    LayOutShowing(True);
    Exit;
  end;
  TakeChanges;
  { The item at rest shows what it showed at rest before, and what the application has shown or
    hidden since outside a row; not what the row painted last did. }
  now := nil;
  SetLength(now, Length(FSlots));
  hides := False;
  for i := 0 to High(FSlots) do
    with FSlots[i] do
    begin
      if Control = nil then Continue;
      now[i] := Control.Visible;
      if now[i] <> LeftShown then RestShown := now[i];
      Control.Visible := RestShown;
      if not RestShown then hides := True;
    end;
  GiveTurns;
  { LCL leaves a hidden control where it was in the item of before. But it has a place at rest
    too: a row that shows it and sets one of its bounds leaves the others to it, and a form is
    scaled with it. It is the one it has when all are shown. }
  if hides then LayOutShowing(True);
  LayOut;
  FAtRest := True;
  for i := 0 to High(FSlots) do
    with FSlots[i] do
    begin
      Rest := Held;
      LeftShown := now[i];
      if (Control = nil) or (now[i] = RestShown) then Continue;
      Control.Visible := now[i];
      FAtRest := False;
    end;
  FLayoutDue := False;
end;

procedure TTyControlListTemplate.SizeTo(AWidth, AHeight: Integer);
begin
  { What code has set by now it set in the item as it is. }
  TakeChanges;
  SetBounds(0, 0, AWidth, AHeight);
  Relayout;
end;

procedure TTyControlListTemplate.LayOutToWrite(AWidth, AHeight: Integer);
begin
  SizeTo(AWidth, AHeight);
  { Where a hidden one is left out another one has its place, and which of them is the first
    would be lost. }
  LayOutShowing(True);
  PutAsked(False);
end;

function TTyControlListTemplate.ShowsRest: Boolean;
var
  i: Integer;
begin
  for i := 0 to High(FSlots) do
    with FSlots[i] do
      if (Control <> nil) and ((Control.Visible <> RestShown)
        or not EqualRect(Control.BoundsRect, Rest)) then Exit(False);
  Result := True;
end;

function TTyControlListTemplate.GetClientRect: TRect;
begin
  Result := inherited GetClientRect;
  if FNotedIn.cx > 0 then Result := Rect(0, 0, FNotedIn.cx, FNotedIn.cy);
end;

procedure TTyControlListTemplate.NoteBase(AControl: TControl; const ABase: TRect;
  const AIn: TSize; const ABounds: TRect);
begin
  FNotedIn := AIn;
  try
    with ABase do
      TControlAccess(AControl).DoSetBounds(Left, Top, Right - Left, Bottom - Top);
    TControlAccess(AControl).UpdateBaseBounds(True, True, False);
  finally
    FNotedIn := Types.Size(0, 0);
  end;
  with ABounds do
    TControlAccess(AControl).DoSetBounds(Left, Top, Right - Left, Bottom - Top);
end;

function TTyControlListTemplate.SetupOf(AControl: TControl): TSetup;
var
  k: TAnchorKind;
begin
  Result := Default(TSetup);   { all of it: the records are compared as bytes }
  Result.Align := AControl.Align;
  Result.Anchors := AControl.Anchors;
  for k := Low(k) to High(k) do
  begin
    Result.SideOf[k] := AControl.AnchorSide[k].Control;
    Result.Side[k] := AControl.AnchorSide[k].Side;
  end;
  Result.AutoSize := AControl.AutoSize;
  Result.Least := Types.Size(AControl.Constraints.MinWidth, AControl.Constraints.MinHeight);
  Result.Most := Types.Size(AControl.Constraints.MaxWidth, AControl.Constraints.MaxHeight);
end;

procedure TTyControlListTemplate.BeforeRow;
var
  i: Integer;
begin
  { What was set since the last row, in OnBeforeDrawItems say, is no row's. }
  if TakeChanges then FAtRest := False;
  Hold;
  FOrderBefore.Assign(FOrder);
  SetLength(FBefore, Length(FSlots));
  for i := 0 to High(FBefore) do
    with FBefore[i] do
    begin
      FSlots[i].Turned := False;
      Slot := FSlots[i];
      if Slot.Control = nil then Continue;
      Setup := SetupOf(Slot.Control);
      Base := TControlAccess(Slot.Control).BaseBounds;
      BaseIn := TControlAccess(Slot.Control).BaseParentClientSize;
      { LCL may have noted what a layout or a scaling gave it. No layout goes by that, but
        another Align would. }
      if AlignOnly(Slot.Control) and not EqualRect(Base, Slot.Asked) then
        NoteBase(Slot.Control, Slot.Asked, Slot.AskedIn, Slot.Held);
    end;
end;

procedure TTyControlListTemplate.TakeBack;
var
  i, j, turn: Integer;
  k: TAnchorKind;
  now: TSetup;
  reopened: Boolean;
begin
  for i := 0 to High(FBefore) do
    with FBefore[i], Slot do
    begin
      if Control = nil then Continue;
      now := SetupOf(Control);
      if CompareByte(now, Setup, SizeOf(now)) = 0 then
      begin
        if AlignOnly(Control) and not EqualRect(Base, Asked)
          and EqualRect(Asked, TControlAccess(Control).BaseBounds) then
          NoteBase(Control, Base, BaseIn, Control.BoundsRect);
        Continue;
      end;
      Control.Constraints.MinWidth := Setup.Least.cx;
      Control.Constraints.MinHeight := Setup.Least.cy;
      Control.Constraints.MaxWidth := Setup.Most.cx;
      Control.Constraints.MaxHeight := Setup.Most.cy;
      { Before the Anchors and the sides: it changes them. }
      Control.Align := Setup.Align;
      if Control = nil then Continue;   { an OnChangeBounds may have freed it }
      Control.Anchors := Setup.Anchors;
      for k := Low(k) to High(k) do
      begin
        Control.AnchorSide[k].Control := Setup.SideOf[k];
        Control.AnchorSide[k].Side := Setup.Side[k];
      end;
      Control.AutoSize := Setup.AutoSize;
      NoteBase(Control, Base, BaseIn, Held);
      j := High(FSlots);
      while FSlots[j].Control <> Control do Dec(j);
      reopened := FSlots[j].Turned;
      FSlots[j] := Slot;
      if not reopened then Continue;
      { Its turn as well, among the others. }
      FOrder.Remove(Control);
      turn := FOrderBefore.IndexOf(Control);
      j := 0;
      while (j < FOrder.Count) and (FOrderBefore.IndexOf(FOrder[j]) < turn) do Inc(j);
      if turn >= 0 then FOrder.Insert(j, Control);
    end;
  FBefore := nil;
end;

function TTyControlListTemplate.LayRowOut: Boolean;
begin
  Result := TakeChanges;
  if Result then GiveTurns;
  if Result or FLayoutDue or not FAtRest or HasAutoSized then LayOut;
  if not Result then Result := not ShowsRest;
end;

procedure TTyControlListTemplate.RowDone;
var
  i, w, h: Integer;
  r: TRect;
  due: Boolean;
begin
  { OnAfterDrawItem may have set something as well: a bound, or what a layout goes by. The row
    itself is laid out, so if one is due now the next row needs it. }
  due := FLayoutDue;
  FAtRest := not TakeChanges and ShowsRest;
  TakeBack;
  for i := 0 to High(FSlots) do
    with FSlots[i] do
    begin
      if Control = nil then Continue;
      LeftShown := Control.Visible;
      { The caption stays, and the size of a control that sizes itself is the caption's. }
      w := Rest.Right - Rest.Left;
      h := Rest.Bottom - Rest.Top;
      if OwnWidth(Control) then w := Control.Width;
      if OwnHeight(Control) then h := Control.Height;
      Rest := Resized(Rest, Control, w, h);
      if FAtRest then Continue;
      { A label that needs more for that caption has it from the side it is held at: left to
        itself it takes it to the right and downwards, and this is where a form is scaled from. }
      r := Resized(Rest, Control, Control.Constraints.MinMaxWidth(w),
        Control.Constraints.MinMaxHeight(h));
      TControlAccess(Control).SetBoundsKeepBase(r.Left, r.Top, r.Right - r.Left,
        r.Bottom - r.Top);
    end;
  Hold;
  FLayoutDue := due;
end;

function TTyControlListTemplate.DoAlignChildControls(TheAlign: TAlign; AControl: TControl;
  AControlList: TFPList; var ARect: TRect): Boolean;
begin
  { LCL's own way to have a say in it: the list is the one it goes by. }
  if (TheAlign in CSides) and not AnyLoading then
    KeepOrder(AControlList);
  Result := inherited DoAlignChildControls(TheAlign, AControl, AControlList, ARect);
end;

procedure TTyControlListTemplate.KeepOrder(AList: TFPList);
var
  i, k, last: Integer;
  known: TFPList;
  sorted: Boolean;
begin
  sorted := True;
  last := -1;
  for i := 0 to AList.Count - 1 do
  begin
    k := FOrder.IndexOf(AList[i]);
    if k < 0 then Continue;
    if k < last then sorted := False;
    last := k;
  end;
  if not sorted then
  begin
    { The ones whose turn is known take their turns; one that is new stays where LCL has it. }
    known := TFPList.Create;
    try
      for k := 0 to FOrder.Count - 1 do
        if AList.IndexOf(FOrder[k]) >= 0 then known.Add(FOrder[k]);
      k := 0;
      for i := 0 to AList.Count - 1 do
        if FOrder.IndexOf(AList[i]) >= 0 then
        begin
          AList[i] := known[k];
          Inc(k);
        end;
    finally
      known.Free;
    end;
  end;
  for i := 0 to AList.Count - 1 do
  begin
    if FOrder.IndexOf(AList[i]) >= 0 then Continue;
    if i > 0 then
      FOrder.Insert(FOrder.IndexOf(AList[i - 1]) + 1, AList[i])
    else
    begin
      { Several may have come before the first one that is known. }
      k := 1;
      while (k < AList.Count) and (FOrder.IndexOf(AList[k]) < 0) do Inc(k);
      if k < AList.Count then
        FOrder.Insert(FOrder.IndexOf(AList[k]), AList[i])
      else
        FOrder.Add(AList[i]);
    end;
  end;
end;

procedure TTyControlListTemplate.AdjustSize;
begin
  FLayoutDue := True;
  inherited AdjustSize;
end;

function TTyControlListTemplate.HasAutoSized: Boolean;
var
  i: Integer;
begin
  for i := 0 to ControlCount - 1 do
    if Controls[i].AutoSize then Exit(True);
  Result := False;
end;

function TTyControlListTemplate.ChildClassAllowed(ChildClass: TClass): Boolean;
begin
  Result := (ChildClass <> nil) and ChildClass.InheritsFrom(TGraphicControl);
end;

procedure TTyControlListTemplate.RemoveControl(AControl: TControl);
var
  i: Integer;
  k: TAnchorKind;
begin
  { One that comes back later, or another one at the same address, is a new one. }
  if FOrder <> nil then FOrder.Remove(AControl);
  for i := 0 to High(FSlots) do
    if FSlots[i].Control = AControl then FSlots[i].Control := nil;
  for i := 0 to High(FBefore) do
    with FBefore[i] do
    begin
      if Slot.Control = AControl then Slot.Control := nil;
      for k := Low(k) to High(k) do
        if Setup.SideOf[k] = AControl then Setup.SideOf[k] := nil;
    end;
  if FList <> nil then
  begin
    if FList.FHotControl = AControl then
    begin
      FList.FHotControl := nil;
      TyLendCursor(FList, FList.FCursorLoan, False, crDefault);
    end;
    if FList.FDownControl = AControl then FList.FDownControl := nil;
    FList.FPlaces := nil;
  end;
  inherited RemoveControl(AControl);
end;

function TTyControlListTemplate.OwnBackground(out AFill: TTyFill): Boolean;
begin
  AFill := FGround;
  Result := FHasGround;
end;

function TTyControlListTemplate.LocalController: TTyCustomStyleController;
begin
  if FList <> nil then Result := FList.ActiveController else Result := nil;
end;

procedure TTyControlListTemplate.ParentControllerChanged;
begin
  TyUpdateChildControllers(Self);
end;

{ TTyCustomControlList }

constructor TTyCustomControlList.Create(AOwner: TComponent);
begin
  { Before inherited: a paint or a layout pass during construction asks for them. }
  FItemMargins := TTyControlListItemMargins.Create;
  FItemMargins.OnChange := @MarginsChanged;
  FSelOptions := TTyControlListSelectionOptions.Create(Self);
  FItemHeight := TyControlListDefaultItemHeight;
  FItemIndex := -1;
  FHotIndex := -1;
  FDownIndex := -1;
  FAnchor := -1;
  FPaintIndex := -1;
  FMarkDisabledItem := True;
  FRowCache := True;
  inherited Create(AOwner);
  FTemplate := TTyControlListTemplate.CreateFor(Self);
  ControlStyle := ControlStyle + [csAcceptsControls, csCaptureMouse, csClickEvents,
    csDoubleClicks, csOpaque];
  TabStop := True;
  SetInitialBounds(0, 0, 200, 200);
  SyncTemplateFont;
end;

destructor TTyCustomControlList.Destroy;
begin
  if FTemplate <> nil then FTemplate.FList := nil;
  FreeAndNil(FTemplate);
  inherited Destroy;
  FreeRowCache;
  FreeAndNil(FSelOptions);
  FreeAndNil(FItemMargins);
end;

function TTyCustomControlList.GetStyleTypeKey: string;
begin
  Result := 'TyControlList';
end;

function TTyCustomControlList.GetItemStyleTypeKey: string;
begin
  Result := 'TyControlListItem';
end;

function TTyCustomControlList.ScrollBarFrameStyle: TTyStyleSet;
begin
  Result := CurrentStyle;
end;

function TTyCustomControlList.EmbedsScrollBar(ABar: TTyScrollBar): Boolean;
begin
  Result := (ABar <> nil) and ((ABar = FVBar) or (ABar = FHBar));
end;

function TTyCustomControlList.ThemesChildBackdrop: Boolean;
begin
  { The children in the designer are the item's controls, drawn on the item; the list's LCL
    Color has nothing to carry for them. }
  Result := False;
end;

function TTyCustomControlList.ChildClassAllowed(ChildClass: TClass): Boolean;
begin
  { Only what can be painted once per row, plus the list's own scroll bars. The designer asks
    this before it drops a control here, so a windowed control lands on the form instead. }
  Result := (ChildClass <> nil) and
    (ChildClass.InheritsFrom(TGraphicControl) or FAddingInternal);
end;

function TTyCustomControlList.GetChildParent: TComponent;
begin
  { A form read at run time puts the item's controls into the template; in the designer they
    stay the list's own children, where they are designed. }
  if (csDesigning in ComponentState) or (FTemplate = nil) then
    Result := Self
  else
    Result := FTemplate;
end;

procedure TTyCustomControlList.GetChildren(Proc: TGetChildProc; Root: TComponent);
var
  sz: TSize;
  w, h: Integer;
begin
  { The list's own children (the designer's item, or a control code parented here), then the
    template's: a form written at run time keeps its item. }
  inherited GetChildren(Proc, Root);
  if (FTemplate = nil) or (csDesigning in ComponentState) then Exit;
  { They are written where the designer would have them: the run-time item is narrower by the
    padding and the scroll bar, and read back as designed those would be lost once more. }
  w := FTemplate.Width;
  h := FTemplate.Height;
  if FTemplate.AnyLoading or FPainting then
  begin
    FTemplate.GetChildren(Proc, Root);
    Exit;
  end;
  sz := DesignItemSize(Font.PixelsPerInch);
  FTemplate.LayOutToWrite(sz.cx, sz.cy);
  try
    FTemplate.GetChildren(Proc, Root);
  finally
    FTemplate.SizeTo(w, h);
  end;
end;

function TTyCustomControlList.ItemControls: TWinControl;
begin
  if (csDesigning in ComponentState) or (FTemplate = nil) then
    Result := Self
  else
  begin
    { The size of the item now: a control the caller puts here measures its anchors by it. The
      ones that are here already are left alone. }
    if [csLoading, csDestroying] * ComponentState = [] then
      with Layout do SizeTemplate(IW, IH, False);
    Result := FTemplate;
  end;
end;

procedure TTyCustomControlList.AddControlToItem(AControl: TControl; AUpdate: Boolean);
begin
  if not (AControl is TGraphicControl) then Exit;
  AControl.Parent := ItemControls;
  if AUpdate then Invalidate;
end;

function TTyCustomControlList.DesignItemSize(APPI: Integer): TSize;
begin
  if FItemWidth > 0 then
    Result.cx := MulDiv(FItemWidth, APPI, 96)
  else
    Result.cx := ClientWidth;
  Result.cy := MulDiv(FItemHeight, APPI, 96);
end;

procedure TTyCustomControlList.AdjustClientRect(var ARect: TRect);
var
  sz: TSize;
begin
  inherited AdjustClientRect(ARect);
  { In the designer the controls are laid out in the item area, so an Align or an Anchor is
    relative to the item, as it is at run time in the template. }
  if csDesigning in ComponentState then
  begin
    sz := DesignItemSize(Font.PixelsPerInch);
    ARect := Rect(0, 0, sz.cx, sz.cy);
  end;
end;

procedure TTyCustomControlList.SyncTemplateFont;
begin
  if FTemplate = nil then Exit;
  FTemplate.Font.Assign(Font);
  FTemplate.BiDiMode := BiDiMode;
end;

procedure TTyCustomControlList.ReadState(Reader: TReader);
var
  host: TCustomDesignControl;
  ppi: Integer;
  sz: TSize;
begin
  inherited ReadState(Reader);
  if (FTemplate = nil) or (csDesigning in ComponentState) then Exit;
  { #715: the list and its item's controls have just been read, so this is the item as it was
    designed. LCL notes in each control's Loaded how far it is from its parent's edges, and an
    Anchor keeps that distance: the template must have the designed size by then, whatever
    happens to the list's own size, or the form's scale, in between. The positions in the file
    are in the px of the form or frame; the list's font may not have caught up with it yet. }
  host := GetParentDesignControl(Self);
  if host <> nil then ppi := host.PixelsPerInch else ppi := Font.PixelsPerInch;
  sz := DesignItemSize(ppi);
  FTemplate.SetBounds(0, 0, sz.cx, sz.cy);
end;

procedure TTyCustomControlList.Loaded;
begin
  inherited Loaded;
  SyncTemplateFont;
  { An ItemIndex read before ItemCount was clamped to nothing; read again. }
  if FItemIndex >= FItemCount then FItemIndex := FItemCount - 1;
  LayoutChanged;
end;

procedure TTyCustomControlList.FontChanged(Sender: TObject);
begin
  inherited FontChanged(Sender);
  SyncTemplateFont;
  LayoutChanged;
end;

procedure TTyCustomControlList.AutoAdjustLayout(AMode: TLayoutAdjustmentPolicy;
  const AFromPPI, AToPPI, AOldFormWidth, ANewFormWidth: Integer);
var
  beingRead: Boolean;
begin
  FHoldTemplate := True;
  try
    inherited AutoAdjustLayout(AMode, AFromPPI, AToPPI, AOldFormWidth, ANewFormWidth);
  finally
    FHoldTemplate := False;
  end;
  { The template is no child of the list's, so the form's DPI pass does not reach its
    controls: take them along. ItemWidth/ItemHeight are logical and need nothing. }
  if (FTemplate <> nil) and not (csDesigning in ComponentState) then
  begin
    beingRead := FTemplate.AnyLoading;
    if not beingRead then FTemplate.BeforeScaling;
    FTemplate.AutoAdjustLayout(AMode, AFromPPI, AToPPI, AOldFormWidth, ANewFormWidth);
    if not beingRead then FTemplate.AfterScaling;
    { LCL scales the controls inside the old size and leaves it to the layout to put them right
      in the new one -- before their Loaded, if the form is still being read. }
    FTemplate.Relayout;
  end;
  LayoutChanged;
end;

{ ---- properties ---- }

procedure TTyCustomControlList.SetItemCount(AValue: Integer);
var
  cap: Int64;
  ch: Integer;
begin
  if AValue < 0 then AValue := 0;
  { The content's length is a scroll position, an Integer: as Delphi does, the count is held to
    what fits (one item per row, the most rows there can be). }
  ch := MulDiv(FItemHeight + FItemMargins.Top + FItemMargins.Bottom, Font.PixelsPerInch, 96);
  if ch < 1 then ch := 1;
  cap := High(Integer) div ch;
  if AValue > cap then AValue := Integer(cap);
  if FItemCount = AValue then Exit;
  FItemCount := AValue;
  BitsClear;
  SetLength(FSelBits, 0);
  if FItemIndex >= FItemCount then
  begin
    if csLoading in ComponentState then
      // read before the count is final: Loaded clamps
    else
      SetItemIndex(FItemCount - 1);
  end;
  if FAnchor >= FItemCount then FAnchor := -1;
  if FHotIndex >= FItemCount then FHotIndex := -1;
  LayoutChanged;
  Invalidate;
end;

procedure TTyCustomControlList.SetItemIndex(AValue: Integer);
begin
  if AValue < -1 then AValue := -1;
  if not (csLoading in ComponentState) and (AValue > FItemCount - 1) then
    AValue := FItemCount - 1;
  if FItemIndex = AValue then Exit;
  FItemIndex := AValue;
  if FMultiSelect and (AValue >= 0) then BitSet(AValue, True);
  if FAnchor < 0 then FAnchor := AValue;
  if csLoading in ComponentState then Exit;
  if (AValue >= 0) and not (csDesigning in ComponentState) then ScrollIntoView(AValue);
  RepaintKeep;
  DoChange;
end;

procedure TTyCustomControlList.SetItemHeight(AValue: Integer);
begin
  if AValue < 1 then AValue := 1;
  if FItemHeight = AValue then Exit;
  FItemHeight := AValue;
  LayoutChanged;
  if csDesigning in ComponentState then ReAlign;
  Invalidate;
end;

procedure TTyCustomControlList.SetItemWidth(AValue: Integer);
begin
  if AValue < 0 then AValue := 0;
  if FItemWidth = AValue then Exit;
  FItemWidth := AValue;
  LayoutChanged;
  if csDesigning in ComponentState then ReAlign;
  Invalidate;
end;

procedure TTyCustomControlList.SetItemMargins(AValue: TTyControlListItemMargins);
begin
  FItemMargins.Assign(AValue);
end;

procedure TTyCustomControlList.MarginsChanged(Sender: TObject);
begin
  LayoutChanged;
  Invalidate;
end;

procedure TTyCustomControlList.SetColumnLayout(AValue: TTyControlListColumnLayout);
begin
  if FColumnLayout = AValue then Exit;
  FColumnLayout := AValue;
  FScrollPos := 0;
  LayoutChanged;
  Invalidate;
end;

procedure TTyCustomControlList.SetMultiSelect(AValue: Boolean);
begin
  if FMultiSelect = AValue then Exit;
  FMultiSelect := AValue;
  BitsClear;
  if FMultiSelect and (FItemIndex >= 0) then BitSet(FItemIndex, True);
  RepaintKeep;
end;

procedure TTyCustomControlList.SetMarkDisabledItem(AValue: Boolean);
begin
  if FMarkDisabledItem = AValue then Exit;
  FMarkDisabledItem := AValue;
  Invalidate;
end;

procedure TTyCustomControlList.SetSelOptions(AValue: TTyControlListSelectionOptions);
begin
  FSelOptions.Assign(AValue);
end;

function TTyCustomControlList.GetItemColor: TColor;
var
  c: TTyColor;
begin
  if OwnStyleColor(TyControlListItemColorToken, c) and (TyAlphaOf(c) > 0) then
    Result := TyColorToLCL(c)
  else
    Result := clDefault;
end;

procedure TTyCustomControlList.SetItemColor(AValue: TColor);
var
  rgb: TColor;
begin
  if GetItemColor = AValue then Exit;
  if (AValue = clDefault) or (AValue = clNone) then
    StyleOverride := TyOverrideWith(StyleOverride, TyControlListItemColorToken, '')
  else
  begin
    rgb := ColorToRGB(AValue);
    StyleOverride := TyOverrideWith(StyleOverride, TyControlListItemColorToken,
      Format('#%.2X%.2X%.2X', [Red(rgb), Green(rgb), Blue(rgb)]));
  end;
end;

{ ---- selection ---- }

function TTyCustomControlList.BitGet(AIndex: Integer): Boolean;
var
  w: Integer;
begin
  w := AIndex shr 5;
  Result := (AIndex >= 0) and (w < Length(FSelBits)) and
    ((FSelBits[w] and (LongWord(1) shl (AIndex and 31))) <> 0);
end;

procedure TTyCustomControlList.BitSet(AIndex: Integer; AValue: Boolean);
var
  w: Integer;
begin
  if (AIndex < 0) or (AIndex >= FItemCount) then Exit;
  w := AIndex shr 5;
  if w >= Length(FSelBits) then
  begin
    if not AValue then Exit;
    SetLength(FSelBits, (FItemCount + 31) shr 5);   // zeroed by SetLength
  end;
  if AValue then
    FSelBits[w] := FSelBits[w] or (LongWord(1) shl (AIndex and 31))
  else
    FSelBits[w] := FSelBits[w] and not (LongWord(1) shl (AIndex and 31));
end;

procedure TTyCustomControlList.BitsClear;
begin
  if Length(FSelBits) > 0 then FillDWord(FSelBits[0], Length(FSelBits), 0);
end;

procedure TTyCustomControlList.BitsRange(ALo, AHi: Integer; AValue: Boolean);
var
  i: Integer;
begin
  if ALo > AHi then begin i := ALo; ALo := AHi; AHi := i; end;
  if ALo < 0 then ALo := 0;
  if AHi > FItemCount - 1 then AHi := FItemCount - 1;
  for i := ALo to AHi do BitSet(i, AValue);
end;

function TTyCustomControlList.GetSelected(AIndex: Integer): Boolean;
begin
  if FMultiSelect then
    Result := BitGet(AIndex)
  else
    Result := (AIndex >= 0) and (AIndex = FItemIndex);
end;

procedure TTyCustomControlList.SetSelected(AIndex: Integer; AValue: Boolean);
begin
  if (AIndex < 0) or (AIndex >= FItemCount) then Exit;
  if GetSelected(AIndex) = AValue then Exit;
  if FMultiSelect then
  begin
    BitSet(AIndex, AValue);
    UpdateItem(AIndex);
  end
  else if AValue then
    ItemIndex := AIndex
  else
    ItemIndex := -1;
end;

function TTyCustomControlList.GetSelectedCount: Integer;
var
  i: Integer;
begin
  Result := 0;
  if not FMultiSelect then
  begin
    if FItemIndex >= 0 then Result := 1;
    Exit;
  end;
  for i := 0 to High(FSelBits) do
    Inc(Result, PopCnt(FSelBits[i]));
end;

procedure TTyCustomControlList.ClearSelection;
begin
  BitsClear;
  FAnchor := -1;
  if FItemIndex <> -1 then
    ItemIndex := -1
  else
    RepaintKeep;
end;

procedure TTyCustomControlList.SelectAll;
begin
  if not FMultiSelect or (FItemCount = 0) then Exit;
  SetLength(FSelBits, (FItemCount + 31) shr 5);
  FillDWord(FSelBits[0], Length(FSelBits), $FFFFFFFF);
  { The bits past the last item stay clear, so the count is the count of items. }
  if (FItemCount and 31) <> 0 then
    FSelBits[High(FSelBits)] := (LongWord(1) shl (FItemCount and 31)) - 1;
  RepaintKeep;
end;

{ ---- items ---- }

function TTyCustomControlList.MayAsk(AKind: TQuestionKind; AIndex: Integer;
  AControl: TControl): Boolean;
var
  q: PQuestion;
begin
  if FAsked = nil then Exit(True);
  if (AIndex < 0) or (AIndex >= FItemCount) then Exit(False);
  q := FAsked;
  while q <> nil do
  begin
    if (q^.Kind = AKind) and (q^.Index = AIndex) and (q^.Control = AControl) then Exit(False);
    q := q^.Outer;
  end;
  Result := True;
end;

procedure TTyCustomControlList.BeginAsking(out AQuestion: TQuestion; AKind: TQuestionKind;
  AIndex: Integer; AControl: TControl);
begin
  AQuestion.Kind := AKind;
  AQuestion.Index := AIndex;
  AQuestion.Control := AControl;
  AQuestion.Outer := FAsked;
  FAsked := @AQuestion;
  AQuestion.OfARow := (AControl <> nil) and (FTemplate.FBefore = nil);
  if AQuestion.OfARow then FTemplate.BeforeRow;
end;

procedure TTyCustomControlList.EndAsking(const AQuestion: TQuestion);
begin
  if AQuestion.OfARow then FTemplate.TakeBack;
  FAsked := AQuestion.Outer;
end;

function TTyCustomControlList.IsItemEnabled(AIndex: Integer): Boolean;
var
  was: Boolean;
  q: TQuestion;
begin
  Result := True;
  if not Assigned(FOnEnableItem) or not MayAsk(qkItemEnabled, AIndex, nil) then Exit;
  was := FAskingEnabled;
  FAskingEnabled := True;
  BeginAsking(q, qkItemEnabled, AIndex, nil);
  try
    FOnEnableItem(Self, AIndex, Result);
  finally
    EndAsking(q);
    FAskingEnabled := was;
  end;
end;

function TTyCustomControlList.IsControlVisible(AIndex: Integer; AControl: TControl): Boolean;
var
  places: TRowPlaces;
  r: TRect;
  q: TQuestion;
begin
  if AControl = nil then Exit(False);
  Result := AControl.Visible;
  r := Rect(0, 0, 0, 0);
  if FindPlaces(AIndex, True, places) then PlaceIn(places, AControl, r, Result);
  if not Assigned(FOnShowControl) or not MayAsk(qkControlShown, AIndex, AControl) then Exit;
  BeginAsking(q, qkControlShown, AIndex, AControl);
  try
    FOnShowControl(Self, AIndex, AControl, Result);
  finally
    EndAsking(q);
  end;
end;

function TTyCustomControlList.IsControlEnabled(AIndex: Integer; AControl: TControl): Boolean;
var
  q: TQuestion;
begin
  if AControl = nil then Exit(False);
  Result := AControl.Enabled;
  if not Assigned(FOnEnableControl) or not MayAsk(qkControlEnabled, AIndex, AControl) then Exit;
  BeginAsking(q, qkControlEnabled, AIndex, AControl);
  try
    FOnEnableControl(Self, AIndex, AControl, Result);
  finally
    EndAsking(q);
  end;
end;

function TTyCustomControlList.GetItemState(AIndex: Integer): TOwnerDrawState;
begin
  Result := [];
  if csDesigning in ComponentState then Exit;
  if not IsItemEnabled(AIndex) then Exit([odDisabled]);
  if GetSelected(AIndex) then
  begin
    Include(Result, odSelected);
    if Focused then Include(Result, odFocused);
  end;
  if AIndex = FHotIndex then Include(Result, odHotLight);
end;

procedure TTyCustomControlList.DoChange;
begin
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TTyCustomControlList.DoItemClick;
begin
  if Assigned(FOnItemClick) then FOnItemClick(Self);
end;

procedure TTyCustomControlList.DoBeforeDrawItem(AIndex: Integer; ACanvas: TCanvas;
  const ARect: TRect; AState: TOwnerDrawState);
begin
  if Assigned(FOnBeforeDrawItem) then FOnBeforeDrawItem(Self, ACanvas, AIndex, ARect, AState);
end;

procedure TTyCustomControlList.DoAfterDrawItem(AIndex: Integer; ACanvas: TCanvas;
  const ARect: TRect; AState: TOwnerDrawState);
begin
  if Assigned(FOnAfterDrawItem) then FOnAfterDrawItem(Self, ACanvas, AIndex, ARect, AState);
end;

{ ---- layout ---- }

function TTyCustomControlList.InternalColumnLayout: TTyControlListColumnLayout;
begin
  if FItemWidth = 0 then Result := cltSingle else Result := FColumnLayout;
end;

function TTyCustomControlList.ScrollBarThickness: Integer;
begin
  Result := MulDiv(ActiveController.Metric('--scrollbar-size', TyScrollbarSize),
    Font.PixelsPerInch, 96);
  if Result < 1 then Result := 1;
end;

procedure TTyCustomControlList.ComputeLayout(out L: TLayout; AVBar, AHBar: Boolean);
var
  S: TTyStyleSet;
  ppi, thick, cw, chh: Integer;
  mode: TTyControlListColumnLayout;
begin
  L := Default(TLayout);
  ppi := Font.PixelsPerInch;
  S := ScrollBarFrameStyle;
  thick := ScrollBarThickness;
  L.Content := Rect(MulDiv(S.Padding.Left, ppi, 96), MulDiv(S.Padding.Top, ppi, 96),
    ClientWidth - MulDiv(S.Padding.Right, ppi, 96), ClientHeight - MulDiv(S.Padding.Bottom, ppi, 96));
  if AVBar then
  begin
    if IsRightToLeft then L.Content.Left := Math.Max(L.Content.Left, thick)
    else L.Content.Right := Math.Min(L.Content.Right, ClientWidth - thick);
  end;
  if AHBar then L.Content.Bottom := Math.Min(L.Content.Bottom, ClientHeight - thick);
  if L.Content.Right < L.Content.Left then L.Content.Right := L.Content.Left;
  if L.Content.Bottom < L.Content.Top then L.Content.Bottom := L.Content.Top;
  L.MarL := MulDiv(FItemMargins.Left, ppi, 96);
  L.MarT := MulDiv(FItemMargins.Top, ppi, 96);
  L.IH := Math.Max(1, MulDiv(FItemHeight, ppi, 96));
  L.CH := L.IH + L.MarT + MulDiv(FItemMargins.Bottom, ppi, 96);
  if FItemWidth > 0 then
  begin
    L.IW := Math.Max(1, MulDiv(FItemWidth, ppi, 96));
    L.CW := L.IW + L.MarL + MulDiv(FItemMargins.Right, ppi, 96);
  end
  else
  begin
    L.CW := Math.Max(1, L.Content.Right - L.Content.Left);
    L.IW := Math.Max(1, L.CW - L.MarL - MulDiv(FItemMargins.Right, ppi, 96));
  end;
  cw := Math.Max(1, L.Content.Right - L.Content.Left);
  chh := Math.Max(1, L.Content.Bottom - L.Content.Top);
  mode := InternalColumnLayout;
  L.Horizontal := mode = cltMultiLeftToRight;
  L.Cols := 1;
  L.Rows := 1;
  case mode of
    cltSingle:
      L.Lines := FItemCount;
    cltMultiTopToBottom:
      begin
        L.Cols := Math.Max(1, cw div L.CW);
        L.Lines := (FItemCount + L.Cols - 1) div L.Cols;
      end;
    cltMultiLeftToRight:
      begin
        L.Rows := Math.Max(1, chh div L.CH);
        L.Lines := (FItemCount + L.Rows - 1) div L.Rows;
      end;
  end;
  if L.Horizontal then
  begin
    L.Extent := Int64(L.Lines) * L.CW;
    L.Viewport := cw;
  end
  else
  begin
    L.Extent := Int64(L.Lines) * L.CH;
    L.Viewport := chh;
  end;
end;

function TTyCustomControlList.Layout: TLayout;
begin
  if not FLayoutValid then SyncBars;
  Result := FLayout;
end;

procedure TTyCustomControlList.LayoutChanged;
begin
  FLayoutValid := False;
  if ([csLoading, csDestroying] * ComponentState = []) then SyncBars;
end;

function TTyCustomControlList.MaxScroll: Integer;
var
  L: TLayout;
  m: Int64;
begin
  L := Layout;
  m := L.Extent - L.Viewport;
  if m < 0 then m := 0;
  if m > High(Integer) then m := High(Integer);
  Result := Integer(m);
end;

procedure TTyCustomControlList.SyncBars;
var
  L: TLayout;
  wantV, wantH: Boolean;
  pass: Integer;
  m: Int64;
begin
  if FSyncingBars then Exit;
  FSyncingBars := True;
  try
    { The two bars' gutters change what fits; two passes settle it (TTyListBox's reasoning). }
    wantV := False;
    wantH := False;
    if csDesigning in ComponentState then
      ComputeLayout(L, False, False)
    else
      for pass := 1 to 2 do
      begin
        ComputeLayout(L, wantV, wantH);
        if L.Horizontal then wantH := L.Extent > L.Viewport
        else wantV := L.Extent > L.Viewport;
      end;
    FLayout := L;
    FLayoutValid := True;
    m := L.Extent - L.Viewport;
    if m < 0 then m := 0;
    if m > High(Integer) then m := High(Integer);
    if FScrollPos > m then FScrollPos := Integer(m);
    if FScrollPos < 0 then FScrollPos := 0;
    if csDesigning in ComponentState then Exit;
    { At once, not at the next painting: code that places a control in between measures its
      anchors against the item as it is now. }
    SizeTemplate(L.IW, L.IH, False);
    if wantV and (FVBar = nil) then
    begin
      FAddingInternal := True;
      try
        FVBar := TTyScrollBar.Create(Self);
        FVBar.ControlStyle := FVBar.ControlStyle + [csNoDesignVisible];
        FVBar.Kind := sbVertical;
        FVBar.TabStop := False;
        FVBar.AnimationsEnabled := False;
        FVBar.OnChange := @BarChanged;
        FVBar.Parent := Self;
      finally
        FAddingInternal := False;
      end;
    end;
    if wantH and (FHBar = nil) then
    begin
      FAddingInternal := True;
      try
        FHBar := TTyScrollBar.Create(Self);
        FHBar.ControlStyle := FHBar.ControlStyle + [csNoDesignVisible];
        FHBar.Kind := sbHorizontal;
        FHBar.TabStop := False;
        FHBar.AnimationsEnabled := False;
        FHBar.OnChange := @BarChanged;
        FHBar.Parent := Self;
      finally
        FAddingInternal := False;
      end;
    end;
    if FVBar <> nil then
    begin
      if wantV then
      begin
        if IsRightToLeft then FVBar.Align := alLeft else FVBar.Align := alRight;
        FVBar.Width := ScrollBarThickness;
        FVBar.Controller := Controller;
        FVBar.Min := 0;
        FVBar.Max := Integer(m);
        FVBar.PageSize := Math.Max(1, L.Viewport);
        FVBar.SmallChange := Math.Max(1, L.CH);
        FVBar.LargeChange := Math.Max(1, L.Viewport - L.CH);
        FVBar.Position := FScrollPos;
      end;
      FVBar.Visible := wantV;
    end;
    if FHBar <> nil then
    begin
      if wantH then
      begin
        FHBar.Align := alBottom;
        FHBar.Height := ScrollBarThickness;
        FHBar.Controller := Controller;
        FHBar.MirrorHorizontal := IsRightToLeft;
        FHBar.Min := 0;
        FHBar.Max := Integer(m);
        FHBar.PageSize := Math.Max(1, L.Viewport);
        FHBar.SmallChange := Math.Max(1, L.CW);
        FHBar.LargeChange := Math.Max(1, L.Viewport - L.CW);
        FHBar.Position := FScrollPos;
      end;
      FHBar.Visible := wantH;
    end;
  finally
    FSyncingBars := False;
  end;
end;

procedure TTyCustomControlList.BarChanged(Sender: TObject);
begin
  if FSyncingBars then Exit;
  SetScrollPos(TTyScrollBar(Sender).Position);
end;

procedure TTyCustomControlList.SetScrollPos(AValue: Integer);
var
  m: Integer;
begin
  m := MaxScroll;
  if AValue > m then AValue := m;
  if AValue < 0 then AValue := 0;
  if FScrollPos = AValue then Exit;
  FScrollPos := AValue;
  FSyncingBars := True;
  try
    if (FVBar <> nil) and FVBar.Visible then FVBar.Position := FScrollPos;
    if (FHBar <> nil) and FHBar.Visible then FHBar.Position := FScrollPos;
  finally
    FSyncingBars := False;
  end;
  { The item under a pointer that did not move is another one now. }
  if FMouseKnown then UpdateHot(FMousePos.X, FMousePos.Y);
  RepaintKeep;
end;

function TTyCustomControlList.CellRect(AIndex: Integer; const L: TLayout): TRect;
var
  line, pos: Integer;
  x, y: Int64;
begin
  case InternalColumnLayout of
    cltMultiLeftToRight:
      begin
        line := AIndex div L.Rows;
        pos := AIndex mod L.Rows;
        x := Int64(line) * L.CW - FScrollPos;
        y := Int64(pos) * L.CH;
      end;
    cltMultiTopToBottom:
      begin
        line := AIndex div L.Cols;
        pos := AIndex mod L.Cols;
        x := Int64(pos) * L.CW;
        y := Int64(line) * L.CH - FScrollPos;
      end;
  else
    x := 0;
    y := Int64(AIndex) * L.CH - FScrollPos;
  end;
  { Far outside the viewport is outside it all the same; keep the numbers Integers. }
  x := EnsureRange(x, -$3FFFFFFF, $3FFFFFFF);
  y := EnsureRange(y, -$3FFFFFFF, $3FFFFFFF);
  Result := Rect(L.Content.Left + Integer(x), L.Content.Top + Integer(y),
    L.Content.Left + Integer(x) + L.CW, L.Content.Top + Integer(y) + L.CH);
  { Right to left, the cells are mirrored inside the viewport (the item's controls are not). }
  if IsRightToLeft then
  begin
    x := Result.Left - L.Content.Left;
    Result.Right := L.Content.Right - Integer(x);
    Result.Left := Result.Right - L.CW;
  end;
end;

function TTyCustomControlList.ItemRect(AIndex: Integer): TRect;
var
  L: TLayout;
begin
  if (AIndex < 0) or (AIndex >= FItemCount) then Exit(Rect(0, 0, 0, 0));
  L := Layout;
  Result := CellRect(AIndex, L);
  if IsRightToLeft then
    Result.Left := Result.Right - L.MarL - L.IW
  else
    Inc(Result.Left, L.MarL);
  Inc(Result.Top, L.MarT);
  Result.Right := Result.Left + L.IW;
  Result.Bottom := Result.Top + L.IH;
end;

procedure TTyCustomControlList.VisibleRange(const L: TLayout; out AFirst, ALast: Integer);
var
  first, last: Int64;
  per: Integer;
begin
  AFirst := 0;
  ALast := -1;
  if FItemCount = 0 then Exit;
  if L.Horizontal then
  begin
    per := L.Rows;
    first := FScrollPos div L.CW;
    last := (Int64(FScrollPos) + L.Viewport - 1) div L.CW;
  end
  else
  begin
    per := L.Cols;
    first := FScrollPos div L.CH;
    last := (Int64(FScrollPos) + L.Viewport - 1) div L.CH;
  end;
  AFirst := Integer(Math.Min(Int64(FItemCount - 1), first * per));
  ALast := Integer(Math.Min(Int64(FItemCount - 1), (last + 1) * per - 1));
end;

function TTyCustomControlList.ItemAtPos(X, Y: Integer): Integer;
var
  L: TLayout;
  first, last, i: Integer;
begin
  Result := -1;
  if csDesigning in ComponentState then Exit;
  L := Layout;
  if not PtInRect(L.Content, Point(X, Y)) then Exit;
  VisibleRange(L, first, last);
  for i := first to last do
    if PtInRect(ItemRect(i), Point(X, Y)) then Exit(i);
end;

function TTyCustomControlList.ItemControlAtPos(AIndex, X, Y: Integer): TControl;
var
  r, area: TRect;
  i: Integer;
  c: TControl;
  p: TPoint;
  places: TRowPlaces;
  kept, shown: Boolean;
begin
  Result := nil;
  if (AIndex < 0) or (AIndex >= FItemCount) or (FTemplate = nil) then Exit;
  r := ItemRect(AIndex);
  if not PtInRect(r, Point(X, Y)) then Exit;
  EnsureTemplateSize(Layout);
  shown := True;
  kept := FindPlaces(AIndex, True, places);
  p := Point(X - r.Left, Y - r.Top);
  { Topmost first. }
  for i := FTemplate.ControlCount - 1 downto 0 do
  begin
    c := FTemplate.Controls[i];
    area := c.BoundsRect;
    if kept then PlaceIn(places, c, area, shown);
    if PtInRect(area, p) and IsControlVisible(AIndex, c) and
       IsControlEnabled(AIndex, c) then
      Exit(c);
  end;
end;

procedure TTyCustomControlList.SizeTemplate(AWidth, AHeight: Integer; AIfDue: Boolean);
begin
  if FHoldTemplate or FPainting or (FTemplate = nil) then Exit;
  if (FTemplate.Width = AWidth) and (FTemplate.Height = AHeight)
    and not (AIfDue and FTemplate.FLayoutDue) then Exit;
  if FTemplate.AnyLoading then Exit;
  FTemplate.SizeTo(AWidth, AHeight);
end;

procedure TTyCustomControlList.EnsureTemplateSize(const L: TLayout);
begin
  SizeTemplate(L.IW, L.IH, True);
end;

procedure TTyCustomControlList.ScrollIntoView(AIndex: Integer);
var
  L: TLayout;
  r: TRect;
  lo, hi: Integer;
begin
  if (AIndex < 0) or (AIndex >= FItemCount) then Exit;
  L := Layout;
  r := CellRect(AIndex, L);
  if L.Horizontal then
  begin
    if IsRightToLeft then
    begin
      lo := L.Content.Right - r.Right;
      hi := L.Content.Right - r.Left;
    end
    else
    begin
      lo := r.Left - L.Content.Left;
      hi := r.Right - L.Content.Left;
    end;
  end
  else
  begin
    lo := r.Top - L.Content.Top;
    hi := r.Bottom - L.Content.Top;
  end;
  if lo < 0 then
    SetScrollPos(FScrollPos + lo)
  else if hi > L.Viewport then
    SetScrollPos(FScrollPos + Math.Min(lo, hi - L.Viewport));
end;

procedure TTyCustomControlList.MakeItemVisible(AIndex: Integer);
begin
  ScrollIntoView(AIndex);
end;

procedure TTyCustomControlList.StyleLayoutChanged;
begin
  inherited StyleLayoutChanged;
  LayoutChanged;
end;

procedure TTyCustomControlList.Resize;
begin
  { First: OnResize is raised in there, and what a handler asks the list is about its new size.
    OnChangeBounds comes after this one in any case (TControl.ChangeBounds). }
  LayoutChanged;
  inherited Resize;
end;

procedure TTyCustomControlList.CMBiDiModeChanged(var Message: TLMessage);
begin
  inherited;
  SyncTemplateFont;
  LayoutChanged;
  Invalidate;
end;

{ ---- painting ---- }

procedure TTyCustomControlList.Invalidate;
begin
  if FPainting then Exit;   // a template control told of a change while a row is painted
  if FKeepCache = 0 then
  begin
    DropRowCache;
    FPlaces := nil;
    FPaintedPlaces := 0;
  end;
  inherited Invalidate;
end;

procedure TTyCustomControlList.RepaintKeep;
begin
  Inc(FKeepCache);
  try
    Invalidate;
  finally
    Dec(FKeepCache);
  end;
end;

procedure TTyCustomControlList.PointerStateChanged;
begin
  { Hover on the list changes its frame, not its rows. }
  RepaintKeep;
end;

procedure TTyCustomControlList.UpdateChildControllers;
begin
  inherited UpdateChildControllers;
  if FTemplate <> nil then FTemplate.ParentControllerChanged;
end;

procedure TTyCustomControlList.DoEnter;
begin
  Inc(FKeepCache);
  try
    inherited DoEnter;
  finally
    Dec(FKeepCache);
  end;
  RepaintKeep;
end;

procedure TTyCustomControlList.DoExit;
begin
  Inc(FKeepCache);
  try
    inherited DoExit;
  finally
    Dec(FKeepCache);
  end;
  RepaintKeep;
end;

procedure TTyCustomControlList.UpdateItem(AIndex: Integer);
var
  i: Integer;
  r: TRect;
begin
  for i := 0 to High(FRows) do
    if FRows[i].Index = AIndex then FRows[i].Index := -1;
  ForgetPlaces(AIndex, AIndex);
  if not HandleAllocated or FPainting then
  begin
    RepaintKeep;
    Exit;
  end;
  r := CellRect(AIndex, Layout);
  { The whole control when the row cannot be told apart (it is cheap: the other rows are kept). }
  if IntersectRect(r, r, Layout.Content) then
    InvalidateRect(Handle, @r, False)
  else
    Exit;
end;

procedure TTyCustomControlList.DropRowCache;
var
  i: Integer;
begin
  for i := 0 to High(FRows) do
    FRows[i].Index := -1;
end;

procedure TTyCustomControlList.FreeRowCache;
var
  i: Integer;
begin
  for i := 0 to High(FRows) do FreeAndNil(FRows[i].Bmp);
  SetLength(FRows, 0);
end;

function TTyCustomControlList.StateKey(const AState: TOwnerDrawState): Integer;
begin
  Result := 0;
  if odSelected in AState then Result := Result or 1;
  if odFocused in AState then Result := Result or 2;
  if odHotLight in AState then Result := Result or 4;
  if odDisabled in AState then Result := Result or 8;
  if not IsEnabled then Result := Result or 16;
end;

function TTyCustomControlList.FindRow(AIndex, AW, AH, AState: Integer): Integer;
var
  i: Integer;
begin
  for i := 0 to High(FRows) do
    with FRows[i] do
      if (Index = AIndex) and (W = AW) and (H = AH) and (State = AState) then Exit(i);
  Result := -1;
end;

function TTyCustomControlList.AcquireRow(AIndex, AW, AH, AState: Integer): Integer;
var
  i: Integer;
begin
  { A dropped one, or one whose row is off screen now or was painted for an answer. }
  Result := -1;
  for i := High(FRows) downto 0 do
    if FRows[i].Index < 0 then Result := i;
  if Result < 0 then
    for i := High(FRows) downto 0 do
      if not FRows[i].Used then Result := i;
  if Result < 0 then
  begin
    Result := Length(FRows);
    SetLength(FRows, Result + 1);
    FRows[Result].Bmp := nil;
  end;
  with FRows[Result] do
  begin
    { #806. Another size is another bitmap: TBitmap.SetSize takes the picture over, pixel by pixel
      into a larger one, and this one is painted afresh (see TTyPaintCache.NeedsRender). }
    if (Bmp <> nil) and ((Bmp.Width <> AW) or (Bmp.Height <> AH)) then FreeAndNil(Bmp);
    if Bmp = nil then
    begin
      Bmp := TBitmap.Create;
      { Opaque and blitted without compositing: pf24bit (TTyPaintCache's GTK2 note). }
      Bmp.PixelFormat := pf24bit;
      Bmp.SetSize(AW, AH);
    end;
    Index := AIndex;
    W := AW;
    H := AH;
    State := AState;
    Used := True;
  end;
end;

function TTyCustomControlList.RowPicture(AIndex: Integer; const L: TLayout; const AItem: TRect;
  const AState: TOwnerDrawState): Integer;
var
  key: Integer;
begin
  key := StateKey(AState);
  Result := FindRow(AIndex, L.IW, L.IH, key);
  if Result >= 0 then
    FRows[Result].Used := True
  else
  begin
    Result := AcquireRow(AIndex, L.IW, L.IH, key);
    try
      RenderItem(FRows[Result].Bmp.Canvas, AIndex, L.IW, L.IH, AState, AItem, True);
    except
      FRows[Result].Index := -1;   { half a picture }
      raise;
    end;
  end;
end;

function TTyCustomControlList.PlacesNow: TRowPlaces;
var
  i: Integer;
begin
  Result := Default(TRowPlaces);
  SetLength(Result.Controls, FTemplate.ControlCount);
  SetLength(Result.Rects, FTemplate.ControlCount);
  SetLength(Result.Shown, FTemplate.ControlCount);
  for i := 0 to FTemplate.ControlCount - 1 do
  begin
    Result.Controls[i] := FTemplate.Controls[i];
    Result.Rects[i] := FTemplate.Controls[i].BoundsRect;
    Result.Shown[i] := FTemplate.Controls[i].Visible;
  end;
end;

procedure TTyCustomControlList.KeepPlaces(const APlaces: TRowPlaces);
var
  i: Integer;
begin
  for i := 0 to High(FPlaces) do
    with FPlaces[i] do
      if (Index = APlaces.Index) and (W = APlaces.W) and (H = APlaces.H)
        and (State = APlaces.State) then
      begin
        FPlaces[i] := APlaces;
        Exit;
      end;
  SetLength(FPlaces, Length(FPlaces) + 1);
  FPlaces[High(FPlaces)] := APlaces;
end;

procedure TTyCustomControlList.ForgetPlaces(AFirst, ALast: Integer);
var
  i, n: Integer;
begin
  n := 0;
  for i := 0 to High(FPlaces) do
    if (FPlaces[i].Index < AFirst) or (FPlaces[i].Index > ALast) then
    begin
      if n < i then FPlaces[n] := FPlaces[i];
      Inc(n);
    end;
  SetLength(FPlaces, n);
  if FPaintedPlaces > n then FPaintedPlaces := n;
end;

function TTyCustomControlList.FindPlaces(AIndex: Integer; APaintIt: Boolean;
  out APlaces: TRowPlaces): Boolean;
const
  CAskedPlaces = 16;
var
  L: TLayout;
  st: TOwnerDrawState;

  function Find: Boolean;
  var
    i: Integer;
  begin
    Result := False;
    for i := 0 to High(FPlaces) do
      with FPlaces[i] do
        if (Index = AIndex) and (W = L.IW) and (H = L.IH) and (State = StateKey(st)) then
        begin
          APlaces := FPlaces[i];
          Exit(True);
        end;
  end;

  { The picture is there for the next painting unless another row is asked for first: a program
    may ask for every row there is. The same goes for the places beyond a handful. Without the
    row cache the picture goes at once. }
  procedure PaintIt;
  var
    slot: Integer;
    bmp: TBitmap;
    asked: PQuestion;
  begin
    EnsureTemplateSize(L);
    if Length(FPlaces) > FPaintedPlaces + CAskedPlaces then
      SetLength(FPlaces, FPaintedPlaces);
    { One painted before any row was laid out differently has no places. }
    slot := FindRow(AIndex, L.IW, L.IH, StateKey(st));
    if slot >= 0 then FRows[slot].Index := -1;
    bmp := nil;
    { The picture is the row's, also when a handler asked for it that is answering a question
      about the row itself: the painting asks them all. }
    asked := FAsked;
    FAsked := nil;
    FPainting := True;
    FPaintIndex := AIndex;
    try
      if FRowCache then
      begin
        slot := RowPicture(AIndex, L, ItemRect(AIndex), st);
        FRows[slot].Used := False;
      end
      else
      begin
        bmp := TBitmap.Create;
        bmp.SetSize(L.IW, L.IH);
        RenderItem(bmp.Canvas, AIndex, L.IW, L.IH, st, ItemRect(AIndex), True);
      end;
    finally
      FPaintIndex := -1;
      FPainting := False;
      FAsked := asked;
      bmp.Free;
    end;
  end;

begin
  Result := False;
  { The row being painted is the one the template shows. And what a row shows may depend on
    whether it is enabled: a question OnEnableItem asks, which is about to say so, is answered
    from the template as it stands. }
  if not FRowsDiffer or (FPaintIndex = AIndex) or FAskingEnabled then Exit;
  if (AIndex < 0) or (AIndex >= FItemCount) then Exit;
  L := Layout;
  st := GetItemState(AIndex);
  Result := Find;
  if Result or not APaintIt or FPainting then Exit;
  PaintIt;
  Result := Find;
end;

procedure TTyCustomControlList.PlaceIn(const APlaces: TRowPlaces; AControl: TControl;
  var ARect: TRect; var AShown: Boolean);
var
  i: Integer;
begin
  for i := 0 to High(APlaces.Controls) do
    if APlaces.Controls[i] = AControl then
    begin
      ARect := APlaces.Rects[i];
      AShown := APlaces.Shown[i];
      Exit;
    end;
end;

function TTyCustomControlList.RectInRow(AIndex: Integer; AControl: TControl): TRect;
var
  places: TRowPlaces;
  shown: Boolean;
begin
  Result := AControl.BoundsRect;
  shown := True;
  if FindPlaces(AIndex, True, places) then PlaceIn(places, AControl, Result, shown);
end;

function TTyCustomControlList.KeptRowCount: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to High(FRows) do
    if FRows[i].Bmp <> nil then Inc(Result);
end;

procedure TTyCustomControlList.ReleaseUnusedRows;
var
  i, keep, n: Integer;
begin
  { The rows not on screen give their picture up, and slots beyond twice a screenful go. }
  keep := 0;
  for i := 0 to High(FRows) do
    if FRows[i].Used then Inc(keep);
  n := 0;
  for i := 0 to High(FRows) do
    if not FRows[i].Used then
    begin
      FRows[i].Index := -1;
      Inc(n);
      if n > keep + 4 then FreeAndNil(FRows[i].Bmp);
    end;
end;

function TTyCustomControlList.ItemTyStates(const AState: TOwnerDrawState): TTyStateSet;
begin
  Result := [];
  if odDisabled in AState then Exit([tysDisabled]);
  if odHotLight in AState then Include(Result, tysHover);
  if odSelected in AState then
  begin
    Include(Result, tysActive);
    if odFocused in AState then Include(Result, tysFocused);
  end;
  if Result = [] then Result := [tysNormal];
end;

procedure TTyCustomControlList.ItemLook(const AState: TOwnerDrawState; out AFill: TTyFill;
  out AInk: TTyColor; out ACorners: TTyCorners);
var
  st: TTyStyleSet;
  states: TTyStateSet;
  c: TTyColor;
  a, slot: Integer;
begin
  states := ItemTyStates(AState);
  st := PartStyle(GetItemStyleTypeKey, '', states, not (tysActive in states));
  AFill := Default(TTyFill);
  if tpBackground in st.Present then AFill := st.Background;
  AInk := st.TextColor;
  ACorners := TyEffectiveCorners(st);
  { The tokens the properties are views of: the strongest state first. slot: 0 hot, 1 selected,
    2 focused (selected with the focus); -1 at rest. }
  slot := -1;
  if (odSelected in AState) and (odFocused in AState) then slot := 2
  else if odSelected in AState then slot := 1
  else if odHotLight in AState then slot := 0;
  if odDisabled in AState then slot := -1;
  if slot >= 0 then
  begin
    if TokenColor(Self, CSelColorTokens[slot], c) or
       ((slot = 2) and TokenColor(Self, CSelColorTokens[1], c)) then
    begin
      AFill := Default(TTyFill);
      AFill.Kind := tfkSolid;
      AFill.Color := c;
    end;
    if TokenColor(Self, CSelColorTokens[slot + 3], c) or
       ((slot = 2) and TokenColor(Self, CSelColorTokens[4], c)) then
      AInk := c;
    a := StyleMetric(CSelAlphaTokens[slot], 255);
    if (a < 255) and (AFill.Kind = tfkSolid) then
      AFill.Color := WithAlpha(AFill.Color, TyAlphaOf(AFill.Color) * EnsureRange(a, 0, 255) div 255);
  end
  else if not (odDisabled in AState) and TokenColor(Self, TyControlListItemColorToken, c) then
  begin
    AFill := Default(TTyFill);
    AFill.Kind := tfkSolid;
    AFill.Color := c;
  end;
end;

procedure TTyCustomControlList.ListGround(const ARect: TRect; out AFill: TTyFill);
begin
  { What the list shows under the item at ARect (client coordinates), opaque, laid over a rect
    the item's size. }
  if not TyStyledBackdropFill(Self, ScrollBarFrameStyle, ARect, AFill) then
  begin
    AFill := Default(TTyFill);
    AFill.Kind := tfkSolid;
    AFill.Color := LclToTy(clWindow);
  end;
end;

type
  { Stands in a label's WindowProc while the row's ink is lent to it: see LendInk. }
  TTyInkLoanGate = class
  private
    FOld: TWndMethod;
    procedure WndProc(var AMessage: TLMessage);
  end;

  TTyInkLoan = record
    Gate: TTyInkLoanGate;
    OnChange: TNotifyEvent;
    Color: TColor;
    ParentFont, DesktopFont: Boolean;
  end;

procedure TTyInkLoanGate.WndProc(var AMessage: TLMessage);
begin
  { A font notice about the lent colour, or about the two flags being put back, is not passed
    on: the font is the label's own again by the time anyone could act on it, and acting on it
    -- CM_PARENTFONTCHANGED copies the parent's font, CM_SYSFONTCHANGED the screen's -- would
    change what the label has. Everything else (the paint itself) goes through. }
  case AMessage.Msg of
    CM_FONTCHANGED, CM_PARENTFONTCHANGED, CM_SYSFONTCHANGED: Exit;
  end;
  FOld(AMessage);
end;

{ Puts back ParentFont and DesktopFont as ALoan found them. Called with the gate in place, so
  setting a flag sends a notice the gate swallows and the font itself is not touched. }
procedure KeepInkLoanFlags(AControl: TControl; const ALoan: TTyInkLoan);
begin
  if ALoan.ParentFont <> TControlAccess(AControl).ParentFont then
    TControlAccess(AControl).ParentFont := ALoan.ParentFont;
  if ALoan.DesktopFont <> TControlAccess(AControl).DesktopFont then
    TControlAccess(AControl).DesktopFont := ALoan.DesktopFont;
end;

{ #530. A label in a selected or hot row is painted in the row's ink, lent to it for the paint
  through its Font.Color. Nothing of the loan may stay behind: a font change tells LCL that the
  control has a font of its own (TControl.FontChanged clears ParentFont and DesktopFont), the
  list's font would no longer reach the label, and a form saved afterwards would carry it.
  Up to Lazarus 4.x the font reports through OnChange, which is unhooked while the ink is lent.
  From 5.0 TControlFont calls the control's FontChanged directly: the two flags it cleared are
  put back while the label's WindowProc is a gate that swallows the font notices, so neither
  CM_FONTCHANGED nor the flags' own CM_PARENTFONTCHANGED / CM_SYSFONTCHANGED reach the label.
  The rest of FontChanged cannot act here: the template has no parent and no window, so the
  label's Invalidate has nothing to invalidate and its AdjustSize is delayed. The flags are
  back before the paint too, so the label paints with the font size it has at rest. }
procedure ReturnInk(AControl: TControl; var ALoan: TTyInkLoan); forward;

procedure LendInk(AControl: TControl; AInk: TColor; out ALoan: TTyInkLoan);
begin
  ALoan.Color := AControl.Font.Color;
  ALoan.ParentFont := TControlAccess(AControl).ParentFont;
  ALoan.DesktopFont := TControlAccess(AControl).DesktopFont;
  ALoan.OnChange := AControl.Font.OnChange;
  ALoan.Gate := TTyInkLoanGate.Create;
  ALoan.Gate.FOld := AControl.WindowProc;
  AControl.WindowProc := @ALoan.Gate.WndProc;
  AControl.Font.OnChange := nil;
  try
    AControl.Font.Color := AInk;
    KeepInkLoanFlags(AControl, ALoan);
  except
    ReturnInk(AControl, ALoan);
    raise;
  end;
end;

procedure ReturnInk(AControl: TControl; var ALoan: TTyInkLoan);
begin
  try
    try
      AControl.Font.Color := ALoan.Color;
    finally
      KeepInkLoanFlags(AControl, ALoan);
    end;
  finally
    AControl.Font.OnChange := ALoan.OnChange;
    AControl.WindowProc := ALoan.Gate.FOld;
    FreeAndNil(ALoan.Gate);
  end;
end;

procedure TTyCustomControlList.PaintTemplateControls(ACanvas: TCanvas; AIndex: Integer;
  const AState: TOwnerDrawState; AInk: TTyColor; AUseInk: Boolean);
var
  i, saved: Integer;
  c: TControl;
  dc: HDC;
  wasEnabled, nowEnabled: Boolean;
  inkColor, oldColor: TColor;
  inked: Boolean;
  loan: TTyInkLoan;
begin
  dc := ACanvas.Handle;
  inkColor := TyColorToLCL(AInk);
  for i := 0 to FTemplate.ControlCount - 1 do
  begin
    c := FTemplate.Controls[i];
    if not (c is TGraphicControl) then Continue;
    if (c.Width <= 0) or (c.Height <= 0) then Continue;
    if not IsControlVisible(AIndex, c) then Continue;
    { The control as this item has it: enabled or not (OnEnableControl), in the item's ink. }
    wasEnabled := c.Enabled;
    nowEnabled := IsControlEnabled(AIndex, c);
    if nowEnabled <> wasEnabled then c.Enabled := nowEnabled;
    inked := AUseInk and ((c is TCustomLabel) or (c is TTyCustomLabel));
    oldColor := c.Font.Color;
    if inked and (oldColor <> inkColor) then
      LendInk(c, inkColor, loan)
    else
      inked := False;
    try
      saved := SaveDC(dc);
      try
        MoveWindowOrg(dc, c.Left, c.Top);
        IntersectClipRect(dc, 0, 0, c.Width, c.Height);
        c.Perform(LM_PAINT, WParam(dc), 0);
      finally
        RestoreDC(dc, saved);
      end;
    finally
      if inked then ReturnInk(c, loan);
      if c.Enabled <> wasEnabled then c.Enabled := wasEnabled;
    end;
  end;
end;

procedure TTyCustomControlList.RenderItem(ACanvas: TCanvas; AIndex, AW, AH: Integer;
  const AState: TOwnerDrawState; const AClientRect: TRect; AFillGround: Boolean);
begin
  FTemplate.BeforeRow;
  try
    try
      DrawRow(ACanvas, AIndex, AW, AH, AState, AClientRect, AFillGround);
    finally
      FTemplate.RowDone;
    end;
  except
    { A row whose handler raised was not painted: its places are not kept either. }
    ForgetPlaces(AIndex, AIndex);
    raise;
  end;
end;

procedure TTyCustomControlList.DrawRow(ACanvas: TCanvas; AIndex, AW, AH: Integer;
  const AState: TOwnerDrawState; const AClientRect: TRect; AFillGround: Boolean);
var
  P: TTyPainter;
  fill, ground: TTyFill;
  ink, under: TTyColor;
  corners: TTyCorners;
  r: TRect;
  veil: TTyFill;
  op: Single;
  dimmed, useInk: Boolean;
  rest: TTyFill;
  restInk: TTyColor;
  restCorners: TTyCorners;
  places: TRowPlaces;
begin
  Inc(FRendered);
  r := Rect(0, 0, AW, AH);
  ItemLook(AState, fill, ink, corners);
  ListGround(AClientRect, ground);
  { 1. The ground (a kept picture starts with nothing) and the item's own fill. }
  if AFillGround or (TyAlphaOf(fill.Color) > 0) or (fill.Kind <> tfkSolid) then
  begin
    P := TTyPainter.Create;
    try
      P.BeginPaint(ACanvas, r, Font.PixelsPerInch);
      if AFillGround then P.FillBackground(r, ground, 0);
      if (fill.Kind <> tfkNone) and ((fill.Kind <> tfkSolid) or (TyAlphaOf(fill.Color) > 0)) then
        P.FillBackground(r, fill, corners);
      P.EndPaint;
    finally
      P.Free;
    end;
  end;
  { What the item's controls stand on (ITyBackgroundHost): the item's fill over the list's. }
  FTemplate.FGround := ground;
  if (fill.Kind = tfkSolid) and (TyAlphaOf(fill.Color) > 0) then
  begin
    if ground.Kind = tfkSolid then under := ground.Color
    else under := TyFillCentreColor(ground, r);
    FTemplate.FGround := Default(TTyFill);
    FTemplate.FGround.Kind := tfkSolid;
    FTemplate.FGround.Color := Blend(under, fill.Color);
  end
  else if (fill.Kind = tfkLinearGradient) then
    FTemplate.FGround := fill;
  FTemplate.FHasGround := True;
  { 2. The application fills the template from its data, and may draw under the controls. If
    that changed what the layout depends on -- a control is hidden in this row, moved, or sizes
    itself to what it was given -- the row is laid out for itself. }
  DoBeforeDrawItem(AIndex, ACanvas, r, AState);
  if FTemplate.LayRowOut then FRowsDiffer := True;
  if FRowsDiffer then
  begin
    places := PlacesNow;
    places.Index := AIndex;
    places.W := AW;
    places.H := AH;
    places.State := StateKey(AState);
    KeepPlaces(places);
  end;
  { 3. The controls. A label takes the item's ink in a state whose ink is not the resting one. }
  useInk := False;
  if FSelOptions.UseFontColorForLabels and ([odSelected, odHotLight] * AState <> []) and
     not (odDisabled in AState) then
  begin
    ItemLook([], rest, restInk, restCorners);
    useInk := restInk <> ink;
  end;
  PaintTemplateControls(ACanvas, AIndex, AState, ink, useInk);
  { 4. An item turned off (or a list turned off) fades toward the ground, as far as the theme's
    disabled opacity says. }
  dimmed := (FMarkDisabledItem and (odDisabled in AState)) or not IsEnabled;
  if dimmed then
  begin
    { The item's own :disabled opacity, else the list's (a list box fades by the theme's
      --disabled-opacity); a theme with neither does not fade. }
    op := 1;
    with StyleInState([tysDisabled]) do
      if tpOpacity in Present then op := Opacity;
    if odDisabled in AState then
      with PartStyle(GetItemStyleTypeKey, '', [tysDisabled], True) do
        if tpOpacity in Present then op := Opacity;
    if op < 1 then
    begin
      veil := Default(TTyFill);
      veil.Kind := tfkSolid;
      if ground.Kind = tfkSolid then veil.Color := ground.Color
      else veil.Color := TyFillCentreColor(ground, r);
      veil.Color := WithAlpha(veil.Color, Round((1 - EnsureRange(op, 0, 1)) * 255));
      P := TTyPainter.Create;
      try
        P.BeginPaint(ACanvas, r, Font.PixelsPerInch);
        P.FillBackground(r, veil, 0);
        P.EndPaint;
      finally
        P.Free;
      end;
    end;
  end;
  { 5. Over everything. }
  DoAfterDrawItem(AIndex, ACanvas, r, AState);
  FTemplate.FHasGround := False;
end;

procedure TTyCustomControlList.PaintRuntime(ACanvas: TCanvas);
var
  P: TTyPainter;
  S: TTyStyleSet;
  L: TLayout;
  first, last, i, slot, savedOuter, savedRow: Integer;
  cell, item, ir: TRect;
  st: TOwnerDrawState;
  dc: HDC;
  cache, nested: Boolean;
  sc: TTyCanvasScale;
  asked: PQuestion;
begin
  L := Layout;
  S := ScrollBarFrameStyle;
  P := TTyPainter.Create;
  try
    P.BeginPaint(ACanvas, Rect(0, 0, ClientWidth, ClientHeight), Font.PixelsPerInch);
    DrawFrame(P, Rect(0, 0, ClientWidth, ClientHeight), S);
    P.EndPaint;
  finally
    P.Free;
  end;
  if FTemplate = nil then Exit;
  EnsureTemplateSize(L);
  FTemplate.FSettled := True;
  dc := ACanvas.Handle;
  sc := TyCanvasDeviceScale(ACanvas);
  { A kept picture is drawn 1:1; on a canvas in layout units of a Retina screen it would be
    stretched, so there every row is painted where it shows. }
  cache := FRowCache and ((sc.Scale <= 1) or sc.DeviceUnits);
  for i := 0 to High(FRows) do FRows[i].Used := False;
  savedOuter := SaveDC(dc);
  { A handler that is answering a question may let the window repaint: the rows ask for
    themselves then, as in FindPlaces. }
  asked := FAsked;
  FAsked := nil;
  { Such a repaint can come in the middle of another painting, too: the picture that one is
    filling has to stay. }
  nested := FPainting;
  FPainting := True;
  try
    IntersectClipRect(dc, L.Content.Left, L.Content.Top, L.Content.Right, L.Content.Bottom);
    if Assigned(FOnBeforeDrawItems) then FOnBeforeDrawItems(Self, ACanvas, L.Content);
    VisibleRange(L, first, last);
    for i := first to last do
    begin
      cell := CellRect(i, L);
      if not IntersectRect(ir, cell, L.Content) then Continue;
      item := ItemRect(i);
      st := GetItemState(i);
      FPaintIndex := i;
      if cache then
      begin
        slot := RowPicture(i, L, item, st);
        ACanvas.Draw(item.Left, item.Top, FRows[slot].Bmp);
      end
      else
      begin
        savedRow := SaveDC(dc);
        try
          MoveWindowOrg(dc, item.Left, item.Top);
          IntersectClipRect(dc, 0, 0, L.IW, L.IH);
          RenderItem(ACanvas, i, L.IW, L.IH, st, item, False);
        finally
          RestoreDC(dc, savedRow);
        end;
      end;
    end;
    FPaintIndex := -1;
    if Assigned(FOnAfterDrawItems) then FOnAfterDrawItems(Self, ACanvas, L.Content);
  finally
    FPaintIndex := -1;
    FPainting := nested;
    FAsked := asked;
    RestoreDC(dc, savedOuter);
  end;
  if cache then
    ReleaseUnusedRows
  else if FRowCache or nested then
    DropRowCache
  else
    FreeRowCache;
  { Of the rows that went out of sight nothing is asked. }
  ForgetPlaces(Low(Integer), first - 1);
  ForgetPlaces(last + 1, High(Integer));
  FPaintedPlaces := Length(FPlaces);
end;

procedure TTyCustomControlList.PaintDesign(ACanvas: TCanvas);
var
  P: TTyPainter;
  S: TTyStyleSet;
  R, tpl: TRect;
  ink: TTyColor;
  x, step, h: Integer;
  fill, ground: TTyFill;
  ink2: TTyColor;
  corners: TTyCorners;
begin
  R := Rect(0, 0, ClientWidth, ClientHeight);
  S := CurrentStyle;
  tpl := Rect(0, 0, 0, 0);
  AdjustClientRect(tpl);   // the item area in the designer
  P := TTyPainter.Create;
  try
    P.BeginPaint(ACanvas, R, Font.PixelsPerInch);
    DrawFrame(P, R, S);
    { Only the item is designed: the box is hatched, the item area drawn over it as an item at
      rest, outlined. }
    ink := S.TextColor;
    step := Math.Max(4, P.Scale(8));
    h := R.Bottom - R.Top;
    P.BeginPath;
    x := R.Left - h;
    while x < R.Right do
    begin
      P.MoveTo(x, R.Bottom);
      P.LineTo(x + h, R.Top);
      Inc(x, step);
    end;
    P.StrokePath(WithAlpha(ink, 40), 1);
    ListGround(tpl, ground);
    P.FillBackground(tpl, ground, 0);
    ItemLook([], fill, ink2, corners);
    if (fill.Kind <> tfkSolid) or (TyAlphaOf(fill.Color) > 0) then
      P.FillBackground(tpl, fill, corners);
    P.StrokeBorder(tpl, 0, 1, WithAlpha(ink, 120));
    P.EndPaint;
  finally
    P.Free;
  end;
end;

procedure TTyCustomControlList.RenderTo(ACanvas: TCanvas);
begin
  if (ClientWidth <= 0) or (ClientHeight <= 0) then Exit;
  if csDesigning in ComponentState then
    PaintDesign(ACanvas)
  else
    PaintRuntime(ACanvas);
end;

procedure TTyCustomControlList.Paint;
begin
  RenderTo(Canvas);
end;

{ ---- interaction ---- }

procedure TTyCustomControlList.SetHotState(AIndex: Integer; AControl: TControl);
var
  oldIndex: Integer;
  oldControl: TControl;
  hotButton: Boolean;
begin
  if (AIndex = FHotIndex) and (AControl = FHotControl) then Exit;
  oldIndex := FHotIndex;
  oldControl := FHotControl;
  hotButton := (oldControl is TTyCustomControlListButton) or (AControl is TTyCustomControlListButton);
  FHotIndex := AIndex;
  FHotControl := AControl;
  if (oldControl <> AControl) then
  begin
    if oldControl is TTyCustomControlListButton then
      TControlAccess(oldControl).MouseLeave;
    { A handler may remove a template control. RemoveControl clears FHotControl. }
    if FHotControl is TTyCustomControlListButton then
      TControlAccess(FHotControl).MouseEnter;
    if FHotControl <> nil then
      TyLendCursor(Self, FCursorLoan, FHotControl.Cursor <> crDefault, FHotControl.Cursor)
    else
      TyLendCursor(Self, FCursorLoan, False, crDefault);
    Application.CancelHint;
  end;
  if oldIndex <> AIndex then
  begin
    if oldIndex >= 0 then UpdateItem(oldIndex);
    if AIndex >= 0 then UpdateItem(AIndex);
  end
  else if (AIndex >= 0) and hotButton then
    UpdateItem(AIndex);   // the button in the hot item lights or goes out
end;

procedure TTyCustomControlList.UpdateHot(X, Y: Integer);
var
  idx: Integer;
  c: TControl;
begin
  if not IsEnabled then
  begin
    SetHotState(-1, nil);
    Exit;
  end;
  idx := ItemAtPos(X, Y);
  if (idx >= 0) and not IsItemEnabled(idx) then
    c := nil
  else
    c := ItemControlAtPos(idx, X, Y);
  SetHotState(idx, c);
end;

procedure TTyCustomControlList.MouseEnter;
begin
  inherited MouseEnter;
  if FVBar <> nil then FVBar.SetHostHovered(True);
  if FHBar <> nil then FHBar.SetHostHovered(True);
end;

procedure TTyCustomControlList.MouseLeave;
begin
  inherited MouseLeave;
  if FVBar <> nil then FVBar.SetHostHovered(False);
  if FHBar <> nil then FHBar.SetHostHovered(False);
  FMouseKnown := False;
  SetHotState(-1, nil);
end;

procedure TTyCustomControlList.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  r, place: TRect;
begin
  inherited MouseMove(Shift, X, Y);
  if csDesigning in ComponentState then Exit;
  FMousePos := Point(X, Y);
  FMouseKnown := True;
  UpdateHot(X, Y);
  if (FHotControl is TTyCustomControlListButton) and (FHotIndex >= 0) then
  begin
    r := ItemRect(FHotIndex);
    place := RectInRow(FHotIndex, FHotControl);
    { The row may have been painted for that, and its handler have freed the button. }
    if FHotControl <> nil then
      TControlAccess(FHotControl).MouseMove(Shift, X - r.Left - place.Left,
        Y - r.Top - place.Top);
  end;
end;

procedure TTyCustomControlList.ClickItem(AIndex: Integer; AShift: TShiftState);
var
  wasIndex: Integer;
begin
  wasIndex := FItemIndex;
  if FMultiSelect then
  begin
    if (ssShift in AShift) and (FAnchor >= 0) then
    begin
      if not (ssCtrl in AShift) then BitsClear;
      BitsRange(FAnchor, AIndex, True);
    end
    else if ssCtrl in AShift then
    begin
      BitSet(AIndex, not BitGet(AIndex));
      FAnchor := AIndex;
    end
    else
    begin
      BitsClear;
      BitSet(AIndex, True);
      FAnchor := AIndex;
    end;
    FItemIndex := AIndex;
  end
  else
  begin
    FItemIndex := AIndex;
    FAnchor := AIndex;
  end;
  ScrollIntoView(AIndex);
  RepaintKeep;
  if wasIndex <> FItemIndex then DoChange;
end;

procedure TTyCustomControlList.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  idx: Integer;
  c: TControl;
  r, place: TRect;
begin
  inherited MouseDown(Button, Shift, X, Y);
  if (csDesigning in ComponentState) or not IsEnabled then Exit;
  FDownIndex := -1;
  FDownControl := nil;
  if Button <> mbLeft then Exit;
  idx := ItemAtPos(X, Y);
  if (idx < 0) or not IsItemEnabled(idx) then Exit;
  c := ItemControlAtPos(idx, X, Y);
  { Now: the selection the press brings may give the row another layout. }
  if c <> nil then place := RectInRow(idx, c);
  FDownIndex := idx;
  FDownControl := c;
  if ssDouble in Shift then
  begin
    { The second press of a double click: the item was selected by the first. }
    if not (c is TTyCustomControlListButton) and Assigned(FOnItemDblClick) then
      FOnItemDblClick(Self);
  end
  else
  begin
    ClickItem(idx, Shift);
    DoItemClick;
  end;
  if (FDownControl = c) and (c is TTyCustomControlListButton) then
  begin
    r := ItemRect(idx);
    TControlAccess(c).MouseDown(Button, Shift, X - r.Left - place.Left, Y - r.Top - place.Top);
    UpdateItem(idx);
  end;
end;

procedure TTyCustomControlList.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  idx, downIdx: Integer;
  c, downC: TControl;
  r, place: TRect;
begin
  inherited MouseUp(Button, Shift, X, Y);
  if (csDesigning in ComponentState) or (Button <> mbLeft) then Exit;
  downIdx := FDownIndex;
  downC := FDownControl;
  FDownIndex := -1;
  if (downIdx < 0) or (downC = nil) then Exit;
  { Keep the reference tracked by RemoveControl while the event handlers run.
    A command must never act on a different record after a change of selection. }
  try
    if downC is TTyCustomControlListButton then
    begin
      r := ItemRect(downIdx);
      place := RectInRow(downIdx, downC);
      TControlAccess(downC).MouseUp(Button, Shift, X - r.Left - place.Left,
        Y - r.Top - place.Top);
      UpdateItem(downIdx);
    end;
    idx := ItemAtPos(X, Y);
    if (idx <> downIdx) or (FDownControl <> downC) or not IsEnabled or
       not IsItemEnabled(idx) then Exit;
    c := ItemControlAtPos(idx, X, Y);
    if (c <> downC) or (FDownControl <> downC) or (FItemIndex <> idx) then Exit;
  finally
    FDownControl := nil;
  end;
  TControlAccess(downC).Click;
end;

procedure TTyCustomControlList.WMLButtonUp(var Message: TLMLButtonUp);
begin
  { LCL releases the capture before MouseUp for an ordinary release. }
  FReleasingPointer := True;
  try
    inherited;
  finally
    FReleasingPointer := False;
  end;
end;

procedure TTyCustomControlList.CaptureChanged;
var
  idx: Integer;
begin
  inherited CaptureChanged;
  { The capture went elsewhere with the button still down -- a modal window opened from
    OnItemClick, say: the release will not come here, so the press ends now. A row button
    the press had not reached yet is not pressed at all (MouseDown checks FDownControl). }
  if FReleasingPointer or (GetCaptureControl = Self) or (csDestroying in ComponentState) then
    Exit;
  { The base class's pressed state ends with it (it shows a theme's :active on the control). }
  if FPressed then
  begin
    FPressed := False;
    PointerStateChanged;
  end;
  if (FDownIndex < 0) and (FDownControl = nil) then Exit;
  idx := FDownIndex;
  FDownIndex := -1;
  FDownControl := nil;
  if idx >= 0 then UpdateItem(idx);
end;

function TTyCustomControlList.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
var
  L: TLayout;
  step: Integer;
begin
  if not IsEnabled then Exit(False);
  if inherited DoMouseWheel(Shift, WheelDelta, MousePos) then Exit(True);
  L := Layout;
  if FSmoothWheel then
    step := Math.Max(1, Mouse.WheelScrollLines * Abs(WheelDelta) * 4 div 120)
  else
  begin
    if L.Horizontal then step := L.CW else step := L.CH;
    step := step * Math.Max(1, Abs(WheelDelta) div 120);
  end;
  if WheelDelta > 0 then step := -step;
  SetScrollPos(FScrollPos + step);
  Result := True;
end;

function TTyCustomControlList.NextEnabled(AFrom: Integer; AForward: Boolean): Integer;
var
  i: Integer;
begin
  { AFrom itself when it is enabled, else the nearest enabled one in that direction, else the
    nearest the other way; -1 when none is. }
  Result := -1;
  if FItemCount = 0 then Exit;
  AFrom := EnsureRange(AFrom, 0, FItemCount - 1);
  if not Assigned(FOnEnableItem) then Exit(AFrom);
  i := AFrom;
  while (i >= 0) and (i < FItemCount) do
  begin
    if IsItemEnabled(i) then Exit(i);
    if AForward then Inc(i) else Dec(i);
  end;
  i := AFrom;
  while (i >= 0) and (i < FItemCount) do
  begin
    if IsItemEnabled(i) then Exit(i);
    if AForward then Dec(i) else Inc(i);
  end;
end;

procedure TTyCustomControlList.MoveByKey(ATarget: Integer; AShift: TShiftState; AForward: Boolean);
var
  wasIndex: Integer;
begin
  ATarget := NextEnabled(ATarget, AForward);
  if ATarget < 0 then Exit;
  wasIndex := FItemIndex;
  if FMultiSelect then
  begin
    BitsClear;
    if (ssShift in AShift) and (FAnchor >= 0) then
      BitsRange(FAnchor, ATarget, True)
    else
    begin
      BitSet(ATarget, True);
      FAnchor := ATarget;
    end;
  end
  else
    FAnchor := ATarget;
  FItemIndex := ATarget;
  ScrollIntoView(ATarget);
  RepaintKeep;
  if wasIndex <> FItemIndex then DoChange;
  if (wasIndex <> FItemIndex) or FMultiSelect then DoItemClick;
end;

procedure TTyCustomControlList.KeyDown(var Key: Word; Shift: TShiftState);
var
  L: TLayout;
  cur, page, across, down: Integer;
  rtl: Boolean;
begin
  inherited KeyDown(Key, Shift);
  if (Key = 0) or not IsEnabled or (FItemCount = 0) then Exit;
  L := Layout;
  cur := FItemIndex;
  rtl := IsRightToLeft;
  { One step across and one step down the screen, in items. }
  if L.Horizontal then
  begin
    across := L.Rows;
    down := 1;
  end
  else
  begin
    across := 1;
    down := L.Cols;
  end;
  if L.Horizontal then
    page := Math.Max(1, L.Viewport div L.CW) * L.Rows
  else
    page := Math.Max(1, L.Viewport div L.CH) * L.Cols;
  if (Key = VK_A) and (Shift = [ssCtrl]) and FMultiSelect then
  begin
    SelectAll;
    DoItemClick;
    Key := 0;
    Exit;
  end;
  if cur < 0 then
  begin
    if Key in [VK_UP, VK_DOWN, VK_LEFT, VK_RIGHT, VK_HOME, VK_END, VK_PRIOR, VK_NEXT] then
    begin
      if Key = VK_END then MoveByKey(FItemCount - 1, Shift, False)
      else MoveByKey(0, Shift, True);
      Key := 0;
    end;
    Exit;
  end;
  case Key of
    VK_UP:    if cur - down >= 0 then MoveByKey(cur - down, Shift, False);
    VK_DOWN:  if cur + down < FItemCount then MoveByKey(cur + down, Shift, True);
    VK_LEFT:
      if rtl then
      begin
        if (across > 1) or (L.Cols > 1) then
          if cur + across < FItemCount then MoveByKey(cur + across, Shift, True);
      end
      else if (across > 1) or (L.Cols > 1) then
        if cur - across >= 0 then MoveByKey(cur - across, Shift, False);
    VK_RIGHT:
      if rtl then
      begin
        if (across > 1) or (L.Cols > 1) then
          if cur - across >= 0 then MoveByKey(cur - across, Shift, False);
      end
      else if (across > 1) or (L.Cols > 1) then
        if cur + across < FItemCount then MoveByKey(cur + across, Shift, True);
    VK_HOME:  MoveByKey(0, Shift, True);
    VK_END:   MoveByKey(FItemCount - 1, Shift, False);
    VK_PRIOR: MoveByKey(Math.Max(0, cur - page), Shift, False);
    VK_NEXT:  MoveByKey(Math.Min(FItemCount - 1, cur + page), Shift, True);
  else
    Exit;
  end;
  Key := 0;
end;

procedure TTyCustomControlList.CMHintShow(var Message: TLMessage);
var
  info: PHintInfo;
  idx: Integer;
  c: TControl;
  txt: string;
  r, place: TRect;
begin
  inherited;
  info := PHintInfo(Message.LParam);
  if (info = nil) or (csDesigning in ComponentState) then Exit;
  idx := ItemAtPos(info^.CursorPos.X, info^.CursorPos.Y);
  if idx < 0 then Exit;
  c := ItemControlAtPos(idx, info^.CursorPos.X, info^.CursorPos.Y);
  txt := info^.HintStr;
  if (c <> nil) and (c.Hint <> '') then txt := GetShortHint(c.Hint);
  if Assigned(FOnGetItemHint) then FOnGetItemHint(Self, idx, txt);
  info^.HintStr := txt;
  { Asked again on another item or another control. }
  r := ItemRect(idx);
  if c <> nil then
  begin
    place := RectInRow(idx, c);
    r := Rect(r.Left + place.Left, r.Top + place.Top, r.Left + place.Right,
      r.Top + place.Bottom);
  end;
  info^.CursorRect := r;
  if txt = '' then Message.Result := 1;
end;

{ TTyCustomControlListButton }

constructor TTyCustomControlListButton.Create(AOwner: TComponent);
begin
  FImageRef := TTyImageRef.Create(Self, @ImageRefChanged);
  FLayout := blGlyphLeft;
  FSpacing := 4;
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csSetCaption] - [csOpaque];
  with GetControlClassDefaultSize do
    SetInitialBounds(0, 0, cx, cy);
end;

destructor TTyCustomControlListButton.Destroy;
begin
  FImageRef.Unlink;
  inherited Destroy;
  FreeAndNil(FImageRef);
end;

class function TTyCustomControlListButton.GetControlClassDefaultSize: TSize;
begin
  Result.cx := 75;
  Result.cy := 25;
end;

function TTyCustomControlListButton.GetStyleTypeKey: string;
begin
  Result := 'TyControlListButton';
end;

function TTyCustomControlListButton.ControlList: TTyCustomControlList;
begin
  if Parent is TTyControlListTemplate then
    Result := TTyControlListTemplate(Parent).List
  else
    Result := nil;
end;

function TTyCustomControlListButton.CurrentStates: TTyStateSet;
var
  list: TTyCustomControlList;
  hot, pressed: Boolean;
begin
  list := ControlList;
  if (list = nil) or (list.PaintingItemIndex < 0) then
    Exit(inherited CurrentStates);
  { In a row: hot and pressed are the list's, for the row being painted. }
  Result := [];
  if not Enabled then Exit([tysDisabled]);
  hot := (list.FHotControl = Self) and (list.FHotIndex = list.PaintingItemIndex);
  pressed := hot and (list.FDownControl = Self) and (list.FDownIndex = list.PaintingItemIndex);
  if hot then Include(Result, tysHover);
  if pressed then Include(Result, tysActive);
  if Result = [] then Result := [tysNormal];
end;

procedure TTyCustomControlListButton.ImageRefChanged(Sender: TObject);
begin
  Invalidate;
end;

function TTyCustomControlListButton.GetImages: TCustomImageList;
begin
  Result := FImageRef.Images;
end;

procedure TTyCustomControlListButton.SetImages(AValue: TCustomImageList);
begin
  FImageRef.Images := AValue;
end;

function TTyCustomControlListButton.GetImageIndex: Integer;
begin
  Result := FImageRef.ImageIndex;
end;

procedure TTyCustomControlListButton.SetImageIndex(AValue: Integer);
begin
  FImageRef.ImageIndex := AValue;
end;

function TTyCustomControlListButton.GetImageName: string;
begin
  Result := FImageRef.ImageName;
end;

procedure TTyCustomControlListButton.SetImageName(const AValue: string);
begin
  FImageRef.ImageName := AValue;
end;

function TTyCustomControlListButton.ImageIndexIsStored: Boolean;
begin
  Result := FImageRef.IndexIsStored;
end;

procedure TTyCustomControlListButton.SetStyle(AValue: TTyControlListButtonStyle);
begin
  if FStyle = AValue then Exit;
  FStyle := AValue;
  Invalidate;
end;

procedure TTyCustomControlListButton.SetLayout(AValue: TButtonLayout);
begin
  if FLayout = AValue then Exit;
  FLayout := AValue;
  Invalidate;
end;

procedure TTyCustomControlListButton.SetSpacing(AValue: Integer);
begin
  if AValue < 0 then AValue := 0;
  if FSpacing = AValue then Exit;
  FSpacing := AValue;
  Invalidate;
end;

procedure TTyCustomControlListButton.TextChanged;
begin
  inherited TextChanged;
  Invalidate;
end;

procedure TTyCustomControlListButton.Loaded;
begin
  inherited Loaded;
  TyImageListGuardLoaded(Self);
end;

procedure TTyCustomControlListButton.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if FImageRef <> nil then FImageRef.Notification(AComponent, Operation);
end;

{ clbsToolButton's look in the classes AClass: StyleInState's, which knows StyleClass alone. }
function TTyCustomControlListButton.ToolLook(const AClass: string;
  const AStates: TTyStateSet): TTyStyleSet;
var
  model: TTyStyleModel;
begin
  model := ActiveController.Model;
  Result := model.ResolveStyle(GetStyleTypeKey, AClass, AStates);
  TyApplyControlFont(Result, Self, AStates);
  if StyleOverride <> '' then TyMergeStyleSet(Result, model.ResolveOverride(StyleOverride));
end;

procedure TTyCustomControlListButton.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
var
  P: TTyPainter;
  S: TTyStyleSet;
  R, content, imgR, textR: TRect;
  ink: TTyColor;
  states: TTyStateSet;
  idx, sz, gap, tw, total: Integer;
  bmp: TBGRABitmap;
  ext: TSize;
  weight, fsize: Integer;
begin
  R := Rect(0, 0, ARect.Right - ARect.Left, ARect.Bottom - ARect.Top);
  if (R.Right <= 0) or (R.Bottom <= 0) then Exit;
  states := CurrentStates;
  P := TTyPainter.Create;
  try
    P.BeginPaint(ACanvas, ARect, APPI, IsRightToLeft);
    case FStyle of
      clbsToolButton:
        begin
          { The button's ghost look: flat at rest, filled under the pointer. }
          S := TyLookOnTitleBar(Self, Trim(StyleClass + ' ghost'), '', states, @ToolLook);
          DrawFrame(P, R, S);
        end;
      clbsLink:
        begin
          { No frame: the caption in a link's ink, underlined under the pointer. }
          S := PartStyle('TyLinkLabelLink', StyleClass, states);
          TyApplyStyleOpacity(Self, P, StyleInState(states));
        end;
    else
      S := StyleInState(states);
      DrawFrame(P, R, S);
    end;
    ink := S.TextColor;
    weight := S.FontWeight;
    if (FStyle = clbsLink) and (tysHover in states) then weight := weight or TyFontUnderline;
    fsize := TyResolveFontSize(S, ParentFont, Font.Size, ActiveController);
    content := Rect(R.Left + P.Scale(S.Padding.Left), R.Top + P.Scale(S.Padding.Top),
      R.Right - P.Scale(S.Padding.Right), R.Bottom - P.Scale(S.Padding.Bottom));
    if FStyle = clbsLink then content := R;
    idx := FImageRef.DrawnIndex;
    sz := 0;
    if idx >= 0 then sz := Math.Min(P.Scale(16), Math.Min(content.Right - content.Left,
      content.Bottom - content.Top));
    tw := 0;
    ext := Default(TSize);
    if Caption <> '' then
    begin
      ext := P.MeasureText(Caption, S.FontName, fsize, weight);
      tw := ext.cx;
    end;
    gap := 0;
    if (sz > 0) and (Caption <> '') then gap := P.Scale(FSpacing);
    imgR := Rect(0, 0, 0, 0);
    textR := content;
    if sz > 0 then
    begin
      case FLayout of
        blGlyphTop, blGlyphBottom:
          begin
            total := sz + gap + ext.cy;
            if Caption = '' then total := sz;
            if FLayout = blGlyphTop then
            begin
              imgR.Top := content.Top + (content.Bottom - content.Top - total) div 2;
              textR.Top := imgR.Top + sz + gap;
              textR.Bottom := textR.Top + ext.cy;
            end
            else
            begin
              textR.Top := content.Top + (content.Bottom - content.Top - total) div 2;
              textR.Bottom := textR.Top + ext.cy;
              imgR.Top := textR.Bottom + gap;
            end;
            imgR.Left := content.Left + (content.Right - content.Left - sz) div 2;
          end;
      else
        total := sz + gap + tw;
        imgR.Top := content.Top + (content.Bottom - content.Top - sz) div 2;
        if (FLayout = blGlyphRight) xor IsRightToLeft then
        begin
          textR.Left := content.Left + (content.Right - content.Left - total) div 2;
          textR.Right := textR.Left + tw;
          imgR.Left := textR.Right + gap;
        end
        else
        begin
          imgR.Left := content.Left + (content.Right - content.Left - total) div 2;
          textR.Left := imgR.Left + sz + gap;
          textR.Right := textR.Left + tw;
        end;
      end;
      imgR.Right := imgR.Left + sz;
      imgR.Bottom := imgR.Top + sz;
      bmp := TyRenderImageScaled(P, FImageRef.Images, idx, sz, not Enabled, ink);
      if bmp <> nil then
      try
        P.DrawGlyphBitmap(imgR, bmp);
      finally
        bmp.Free;
      end;
    end;
    if Caption <> '' then
      P.DrawText(textR, Caption, S.FontName, fsize, weight, ink, taCenter, tlCenter, True);
    P.EndPaint;
  finally
    P.Free;
  end;
end;

procedure TTyCustomControlListButton.Paint;
begin
  RenderTo(Canvas, ClientRect, Font.PixelsPerInch);
end;

initialization
  { The list draws like a list box and its items like list rows unless a theme writes rules of
    their own; the button is a button. }
  TyTryRegisterTypeKeyParent('TyControlList', 'TyListBox');
  TyTryRegisterTypeKeyParent('TyControlListItem', 'TyListItem');
  TyTryRegisterTypeKeyParent('TyControlListButton', 'TyButton');
  RegisterClasses([TTyControlList, TTyControlListButton]);

finalization
  TyUnregisterTypeKeyParent('TyControlList');
  TyUnregisterTypeKeyParent('TyControlListItem');
  TyUnregisterTypeKeyParent('TyControlListButton');

end.
