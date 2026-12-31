unit tyControls.Form;

{$mode objfpc}{$H+}
{$IFDEF LCLCOCOA}
{$modeswitch objectivec1}
{$ENDIF}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, Forms, Dialogs, ExtCtrls, LCLType, LMessages,
  Menus,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Base, tyControls.Painter, tyControls.Controller,
  tyControls.Menu, tyControls.WindowEffects, tyControls.PlatformWS,
  tyControls.FormSurface, tyControls.GlyphButtons, tyControls.StrConsts;

type
  { Re-export the content-host class. A form written for 3.x declares a published
    `Surface: TTyFormSurface;` field, and a published field's class type must be DIRECTLY visible —
    not merely reachable through this unit's own `uses`. Re-exporting it here means such a form unit
    only needs `tyControls.Form`. The class is deprecated (#302), and an alias does not carry the
    hint of what it names: the alias says the same thing itself, so that a unit naming
    TTyFormSurface through this unit gets the same warning. Declaring the alias names the class,
    hence the warning switched off around it. }
  TTyCustomFormSurface = tyControls.FormSurface.TTyCustomFormSurface;
  {$PUSH}{$WARN SYMBOL_DEPRECATED OFF}
  TTyFormSurface = tyControls.FormSurface.TTyFormSurface deprecated 'TTyFormSurface is no longer needed and will be removed in TyControls 5.0. Move its controls onto the form: "Move controls out of the Surface" on the form''s context menu at design time, or scripts/remove-form-surface.py.';
  {$POP}

  TTyBorderHit = (bhNone, bhLeft, bhTop, bhRight, bhBottom,
                  bhTopLeft, bhTopRight, bhBottomLeft, bhBottomRight);

  TTyCaptionButtonKind = (cbkClose, cbkMin, cbkMax, cbkRestore);

  TTyCaptionButtonFlag  = (cbfMinimize, cbfMaximize, cbfClose);
  TTyCaptionButtonFlags = set of TTyCaptionButtonFlag;

  { Where the caption cluster sits inside a title bar, in the bar's own client px, and what is
    left over for everything else.

    ONE record because the bar used to hold TWO independent claims about which side the buttons
    are on: LayoutButtons packed them from `ClientWidth - margin` leftwards, while RightInset
    restated the same cluster as a width that AdjustClientRect and CaptionSpan then subtracted
    from the RIGHT. Mirroring either claim alone lays the caption and every host child straight
    over the buttons at one end and leaves a hole at the other -- the "drawn on the right,
    answers on the left" shape this library has shipped repeatedly. Both now come out of
    TyCaptionLayoutFor, so mirroring is one reflection applied to all of them at once.

    The buttons need no separate hit test: they are windowed children, so LCL routes a press,
    a hover and a pressed state by the very bounds LayoutButtons wrote from Min/Max/CloseBtn. }
  TTyCaptionLayout = record
    MinBtn, MaxBtn, CloseBtn: TRect;   // per-button box; empty (zero width) when that one is hidden
    Band: TRect;                       // the whole strip the cluster reserves, both margins included
    Content: TRect;                    // what is left for the caption and the host's own children
    { #9. The icon at the reading start, when the bar shows one; empty otherwise. In the same
      record for the same reason as everything above: the icon, the caption and the host's
      children must give way to each other from ONE answer, mirrored in ONE step. }
    Icon: TRect;
    { Where the SYSTEM's own caption buttons go (the macOS traffic lights), at the reading
      start; empty when the platform draws none or the bar does not use them. In this record for
      the same reason as everything above: the slot, the caption and the host's children must
      give way to each other from ONE answer, mirrored in ONE step. }
    SystemButtons: TRect;
  end;

  { #9. What the title bar's default window menu shows, from what the window offers. See
    TyWindowMenuStateFor. }
  TTyWindowMenuState = record
    RestoreVisible, RestoreEnabled: Boolean;
    MinimizeVisible, MinimizeEnabled: Boolean;
    MaximizeVisible, MaximizeEnabled: Boolean;
    CloseVisible: Boolean;
  end;

const
  { #9. The optional title-bar icon: its edge and its distance to the caption, LOGICAL px. }
  TyTitleBarIconSizeVar = '--titlebar-icon-size';
  TyTitleBarIconSizeDef = 16;
  TyTitleBarIconGapVar  = '--titlebar-icon-gap';
  TyTitleBarIconGapDef  = 6;
  { #712. The icon size of the icon buttons on the bar, LOGICAL px. The base theme has it follow
    --titlebar-icon-size; 0 = an icon is sized from its button. Read from the bar's
    StyleOverride first, then from the theme. }
  TyTitleBarButtonIconSizeVar = '--titlebar-button-icon-size';
  { #557. The 3.0 line's way to keep a primary bar empty, where there is no ParentCaption to
    switch off: 'own' shows nothing but a Caption of the bar's own; 'form', the default and any
    other word, leaves it to ParentCaption. A word, read from the bar's StyleOverride first and
    then from the theme -- read here too, so a 3.0 form that carries it shows the same. }
  TyTitleBarCaptionVar  = '--titlebar-caption';
  { #9. Where each item sits in TTyCustomTitleBar.DefaultWindowMenu.Items. }
  TyWindowMenuRestoreIndex   = 0;
  TyWindowMenuMinimizeIndex  = 1;
  TyWindowMenuMaximizeIndex  = 2;
  TyWindowMenuSeparatorIndex = 3;
  TyWindowMenuCloseIndex     = 4;
  { Posted to a TTyForm's window when what its frame model depends on changes under it (DWM
    composition switched on / off, Vista / 7): the form chooses its model again (#313). Far above
    the LCL's own CM_ numbers. }
  CM_TYNCENVIRONMENTCHANGED = CM_BASE + $313;
  { #575: the monitor under the window may have changed (WM_DISPLAYCHANGE, WM_DPICHANGED), posted
    by tyControls.Win32WS: a full screen covers its monitor again. }
  CM_TYMONITORCHANGED = CM_BASE + $575;

type

  TTyChromeEngine = class;
  TTyForm = class;

  TTyCaptionButton = class(TTyCustomControl)
  private
    FKind: TTyCaptionButtonKind;
    FShowGlyphOnHoverOnly: Boolean;
    procedure SetKind(AValue: TTyCaptionButtonKind);
    procedure SetShowGlyphOnHoverOnly(AValue: Boolean);
  protected
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    procedure Paint; override;
    procedure Click; override;
    { #567: plus tysInactive while the window of the bar it sits on is inactive
      (TTyForm.WindowInactive), unless the button is disabled. }
    function CurrentStates: TTyStateSet; override;
  public
    function GetStyleTypeKey: string; override;
    function KindVariant: string;
    function KindGlyph: TTyGlyphKind;
    function KindGlyphToken: string;   // v3/C5: theme glyph-override token name for this kind
  published
    property Kind: TTyCaptionButtonKind read FKind write SetKind;
    property ShowGlyphOnHoverOnly: Boolean read FShowGlyphOnHoverOnly
      write SetShowGlyphOnHoverOnly default False;
    property OnClick;
  end;

  { What a double-click on the caption / title bar does:
      tcaMaximize — toggle maximize/restore (the standard Windows behaviour, default).
      tcaRollUp   — "window shade": collapse the window to just its title bar, toggling.
      tcaNone     — do nothing. }
  TTyCaptionAction = (tcaMaximize, tcaRollUp, tcaNone);

  TTyCustomTitleBar = class(TTyCustomControl, ITyTitleBarTag, ITyTitleBarState, ITyGlyphSizeHost)
  private
    FCaption: TCaption;
    { #485. The bar shows its form's Caption (LCL's ParentFont idiom): True until a Caption of
      the bar's own is set. }
    FParentCaption: Boolean;
    FMinButton: TTyCaptionButton;
    FMaxButton: TTyCaptionButton;
    FCloseButton: TTyCaptionButton;
    FButtonWidth: Integer;
    FButtonWidthExplicit: Boolean;   // True once ButtonWidth is set in code/OI (overrides the theme metric)
    { a6256. The PPI at which ButtonWidth was pinned. ButtonWidth stays a DEVICE-px property
      (setting 50 makes the button 50 px wide right there -- test.form.pas pins that), so the
      pin alone cannot say what 50 should become on a 250% monitor. Keeping the PPI it was
      taken at turns the pair into a PPI-independent fact, and EffectiveButtonWidthPx derives
      from the pair rather than multiplying the running field. Deriving is what makes a
      monitor round trip land back on the pinned number instead of drifting away from it. }
    FButtonWidthPPI: Integer;
    FTitleAlignment: TAlignment;
    FEngine: TTyChromeEngine;
    FTopEdgeCursor: TTyCursorLoan;   // crSizeNS over the top resize zone (#154)
    { The bar's own per-button switches (published ShowMinimize/ShowMaximize/ShowClose) and the
      set of buttons the WINDOW offers (an associated TTyForm derives it from BorderIcons +
      Resizable and pushes it through OfferedButtons; a standalone bar offers all three). A
      button is visible only when both say so. Two fields rather than one because the form used
      to WRITE the switches from its side, which threw away a False the designer had streamed
      into the bar: the .lfm said hide, the form said show, and the form spoke last. }
    FShowMinimize, FShowMaximize, FShowClose: Boolean;
    FOffered: TTyCaptionButtonFlags;
    FAutoSecondary: Boolean;
    FBarHost: TTyForm;
    FPrimaryForm: TTyForm;  // inverse of TitleBar, even while the parent or engine is nil
    { #564. The Color the form's theme gave the bar last (TTyForm.ThemeChromeColors; clNone:
      none). Derived, so not written to a form file by a descendant that publishes Color. }
    FChromeColor: TColor;
    { #565. The bar's height is the form's TitleHeight: the primary, top-aligned bar of a TTyForm. }
    function HeightIsTheForms: Boolean;
    { #565. Height is written only when it is not derived from the theme: a bar that is not its
      form's primary top bar (HeightIsTheForms), or one whose form pins TitleHeight. }
    function IsHeightStored: Boolean;
    procedure Unbind;
    procedure UpdateBarHost;
    { #567: the TTyForm this bar belongs to (FBarHost, else FPrimaryForm) is an inactive window.
      False for a bar on no TTyForm. Its caption buttons ask it too. }
    function FormWindowInactive: Boolean;
    { #577, ITyTitleBarState: the bar resolves :inactive (CurrentStates), asked by the controls
      in it (a menu bar's items, TyTitleBarInactive). }
    function TitleBarInactive: Boolean;
    procedure SetAutoSecondary(AValue: Boolean);
    function GetSecondary: Boolean;
    function ActionBar: TTyCustomTitleBar;
    function ActionEngine: TTyChromeEngine;
    function InDesigner: Boolean;
    function FormOrigin: TPoint;
  private
    { #9. The optional icon at the reading start. FIcon always exists (like TCustomForm.Icon),
      so the Object Inspector's graphic editor -- which assigns INTO the object rather than
      through the setter -- has something to fill; its OnChange is what repaints the bar. }
    FShowIcon: Boolean;
    FIcon: TIcon;
    { Bumped whenever the picture EffectiveIcon gives may have changed under the same object:
      the bar's own Icon (IconChanged), the host form's or the application's (HostIconChanged). }
    FIconVersion: Cardinal;
    { The icon as DrawIcon last drew it, already at its edge length: rebuilt only when the
      source object, the edge length or FIconVersion differ from what it was built from, so a
      repaint does not convert and resample the icon again. }
    FIconCache: TBGRABitmap;
    FIconCacheSrc: TIcon;      // compared, never dereferenced
    FIconCacheSide: Integer;
    FIconCacheVer: Cardinal;
    { #712: the icon size the buttons on the bar were last told (HostGlyphSize). }
    FSeenGlyphSize: Integer;
    procedure SetShowIcon(AValue: Boolean);
    procedure SetIcon(AValue: TIcon);
    procedure IconChanged(Sender: TObject);
    function IsIconStored: Boolean;
    { Device px at the bar's PPI, from --titlebar-icon-size / --titlebar-icon-gap. }
    function IconSizePx: Integer;
    function IconGapPx: Integer;
    { Paint EffectiveIcon into ARect (layout px of the painter's surface; the icon is made at
      the painter's raster size, #83). }
    procedure DrawIcon(P: TTyPainter; const ARect: TRect);
  private
    { #9. The default window menu: built on first use, NO Owner -- owned by the bar it would
      sit in the bar's Components and the streaming would have to be told to skip it -- and
      freed in the destructor. Never assigned to PopupMenu: that property reads through the
      virtual GetPopupMenu, so a default answered there would be written into the .lfm and
      shown in the Object Inspector as if the user had set it. }
    FWindowMenu: TPopupMenu;
    { The last left press landed on the icon, so the DblClick that follows it belongs to the
      icon (close) and must not reach the engine (maximize / roll up). }
    FIconPressed: Boolean;
    { When the default window menu last closed (GetTickCount64; 0 = never). }
    FWindowMenuClosedAt: QWord;
    procedure BuildWindowMenu;
    procedure WindowMenuClosed(Sender: TObject);
    { AMenu is up, or the default menu closed a moment ago. A click on the icon then is the
      click that dismisses the menu, and must not open it again. }
    function WindowMenuJustShown(AMenu: TPopupMenu): Boolean;
    { The host form's focused control sits in a windowed control the HOST placed on the bar:
      a menu-key request arriving here bubbled up from it (see HostChildAt). }
    function HostChildHasFocus: Boolean;
    procedure WindowMenuRestoreClick(Sender: TObject);
    procedure WindowMenuMinimizeClick(Sender: TObject);
    procedure WindowMenuMaximizeClick(Sender: TObject);
    procedure WindowMenuCloseClick(Sender: TObject);
    { The window is maximized: the max button has turned into the restore button (both the
      engine's work-area maximize and the OS's go through ApplyMaximizedState, which flips it;
      WindowState stays wsNormal under the engine's), or the host form says so. }
    function IsWindowMaximized: Boolean;
    function CanMinimizeNow: Boolean;
    function CanMaximizeNow: Boolean;
    function CanCloseNow: Boolean;
    { A context request over an interactive windowed child belongs to that child.
      Blank space forwarded by a hosted tab strip belongs to the title bar. }
    function HostChildAt(const APt: TPoint): Boolean;
  private
    { macOS: whether the window's own traffic lights stand in for the three buttons below. }
    FMacTrafficLights: Boolean;
    { The system's button group as last read from the window (SyncSystemButtons); all zero while
      the bar does not use it. The layout reads this copy, never the window, so one pass cannot
      see two different answers -- and the bar re-aligns its children exactly when it changes. }
    FLocalSystemSlot: TRect;
    FSystemGroup: TTySystemButtonGroup;
    { The window width MinFormWidth last reported to the form, so a layout pass that changes
      nothing does not re-apply the frame. }
    FMinWidthReported: Integer;
    { The narrowest the host window may get before the bar's aligned children would be pushed
      into the strips the bar reserves -- see the implementation. }
    function MinFormWidth: Integer;
    function WantsButton(AFlag: TTyCaptionButtonFlag): Boolean;
    function UsesSystemButtons: Boolean;
    procedure SyncSystemButtons;
    procedure SetMacTrafficLights(AValue: Boolean);
    procedure ApplyButtonVisibility;
    procedure SetOfferedButtons(AValue: TTyCaptionButtonFlags);
    procedure SetCaption(const AValue: TCaption);
    function GetCaption: TCaption;
    procedure SetParentCaption(AValue: Boolean);
    function IsCaptionStored: Boolean;
    function IsParentCaptionStored: Boolean;
    procedure SetButtonWidth(AValue: Integer);
    procedure ReadButtonWidthPinned(Reader: TReader);
    procedure WriteButtonWidthPinned(Writer: TWriter);
    procedure SetTitleAlignment(AValue: TAlignment);
    { Device-px caption-button width: an explicit ButtonWidth wins; otherwise the theme's
      --caption-button-width metric (logical, DPI-scaled); otherwise TyTitleButtonWidth. }
    function EffectiveButtonWidthPx: Integer;
    { Theme-driven spacing (device px, DPI-scaled; default 0 = flush): --caption-button-margin
      insets the buttons from the title-bar edges, --caption-button-gap separates adjacent buttons.
      Lets a skin (classic) float the caption buttons as gapped 3D squares; the title bar shows in
      the gaps (the buttons are smaller windows over it). }
    function CapMarginPx: Integer;
    function CapMarginYPx: Integer;
    function CapGapPx: Integer;
    function LeftInsetPx: Integer;
    { The layout for a bar of AWidth x AHeight -- the seam every consumer of a caption button's
      x goes through. Separate from the public no-argument CaptionLayout because RenderTo and
      AdjustClientRect are handed a rect that need not be the live ClientRect (tests render into
      an off-screen one), and a second copy of the metric gathering is exactly what this
      function exists to prevent. }
    function CaptionLayoutAt(AWidth, AHeight: Integer): TTyCaptionLayout;
    { The caption's rendered width at APPI (0 for an empty caption), and the span for a caption
      that wide -- CaptionSpan and RenderTo both go through it, each at its own PPI. }
    function CaptionTextWidth(APPI: Integer): Integer;
    procedure CaptionSpanFor(AWidth, ATextWidth: Integer; out ALeft, ARight: Integer);
    function GetShowMinimize: Boolean;
    function GetShowMaximize: Boolean;
    function GetShowClose: Boolean;
    procedure SetShowMinimize(AValue: Boolean);
    procedure SetShowMaximize(AValue: Boolean);
    procedure SetShowClose(AValue: Boolean);
  protected
    { #152: a ButtonWidth set to 46 on purpose is saved with 'ButtonWidthPinned', as a
      ButtonWidth = 46 alone is what every form 3.0.0..3.0.3 wrote and reads as no pin. }
    procedure DefineProperties(Filer: TFiler); override;
    { #567: plus tysInactive while its form is an inactive window (FormWindowInactive), unless
      the bar is disabled. The controls on the bar do not get it. }
    function CurrentStates: TTyStateSet; override;
    { #564: not while Color is the one the form's theme gave the bar (FChromeColor). TTyTitleBar
      does not publish Color; a descendant that does writes only a colour of its own. }
    function ColorIsStored: Boolean; override;
    { #787: what AutoSize asks for -- see the body. }
    procedure CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
      WithThemeSpace: Boolean); override;
    procedure SetParent(AParent: TWinControl); override;
    procedure Loaded; override;
    procedure LayoutButtons;
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    procedure Resize; override;
    procedure AdjustClientRect(var ARect: TRect); override;
    { Every layout pass: a child that grew, shrank, came or went changes how narrow the window
      may get (MinFormWidth), and the form's frame carries that to the platform. }
    procedure AlignControls(AControl: TControl; var RemainingClientRect: TRect); override;
    procedure Paint; override;
    { Whether a press in this top strip starts native resizing. A hosted tab strip
      uses the same hit test when it displays the resize cursor. }
    function OnTopEdge(Y: Integer): Boolean;
    { Window-drag / double-click-maximize are wired via these METHOD OVERRIDES
      (each calls inherited first, so a user-assigned published OnMouseDown/Move/
      Up/DblClick still fires) then delegates to the chrome engine. This frees the
      mouse-event slots for user assignment without clobbering the engine wiring. }
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    { See TTyRadioGroup.CMBiDiModeChanged: LCL's own handling invalidates and calls AdjustSize,
      but the caption buttons are placed by SetBounds rather than redrawn from a paint, so
      without this the cluster stays on the old side until something happens to repaint the bar. }
    procedure CMBiDiModeChanged(var Message: TLMessage); message CM_BIDIMODECHANGED;
    { #9. A context request on the bar itself (or on a caption button, or a graphic child)
      opens the default window menu when the user has not set PopupMenu. OnContextPopup runs
      first and may claim it; a request that bubbled up from a windowed control the host put
      on the bar is left to keep bubbling. }
    procedure DoContextPopup(MousePos: TPoint; var Handled: Boolean); override;
    { The one place a window menu reaches the screen (right-click, icon, Alt+Space). Virtual
      so a headless test can record the request instead of opening a popup window. }
    procedure PopupWindowMenu(AMenu: TPopupMenu; const AScreenPt: TPoint); virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { #565. In the designer the form's primary top bar keeps the form's TitleHeight -- the
      theme's, or the pinned one: a height given to the bar itself (the Object Inspector, a drag
      of its edge, a palette drop) goes back to it. Pin with the form's TitleHeight. Not while
      anything is being read, not in a DPI pass, not when the form itself sets the height. }
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Integer); override;
    { Every repaint is where a changed icon size for the buttons is noticed (HostGlyphSize): the
      theme, the density, the controller's StyleOverride and the bar's own all end in one. }
    procedure Invalidate; override;
    function GetStyleTypeKey: string; override;
    { #712, ITyGlyphSizeHost: the icon size, in logical px, of every icon button that stands on
      the bar itself and has no GlyphSize of its own -- the token --titlebar-button-icon-size as
      this bar reads it. AFor is the button that asks; a descendant may answer 0 for one, and
      its icon is then sized from the button. nil asks for the bar's size as such: Invalidate
      compares that one to see whether it has changed. }
    function HostGlyphSize(AFor: TControl): Integer; virtual;
    { #9. The built-in window menu -- Restore, Minimize, Maximize, a separator, Close --
      refreshed to the window's state now (TyWindowMenuStateFor) and themed by this bar's
      controller. Items sit at the TyWindowMenu*Index positions. Each item clicks the matching
      caption button, so it does exactly what the button does. }
    function DefaultWindowMenu: TPopupMenu;
    { The menu the bar opens: PopupMenu when the user set one, else DefaultWindowMenu -- nil
      when that has nothing visible to show. Right-click, the icon and Alt+Space all open this
      one, so a replaced window menu is replaced everywhere. }
    function WindowMenu: TPopupMenu;
    { Open WindowMenu at WindowMenuAnchor. False (nothing opened) at design time or when there
      is no menu to show. TTyForm calls it for Alt+Space. }
    function ShowWindowMenu: Boolean;
    { Where a menu opened without a pointer hangs, in screen coords: under the icon's
      reading-start edge when the icon shows, else under the bar's reading-start corner. }
    function WindowMenuAnchor: TPoint;
    { The icon ShowIcon draws: Icon when set, else the host form's Icon, else
      Application.Icon; nil when none of them holds an image (the slot stays, empty). }
    function EffectiveIcon: TIcon;
    { The host form's Icon or Application.Icon changed: the bar draws EffectiveIcon afresh.
      TTyForm calls it for both (LCL tells every form of an application icon change through
      CM_ICONCHANGED); a host of another kind calls it itself when it changes its icon. }
    procedure HostIconChanged;
    { #485. The host form's Caption changed: a bar that shows it (ParentCaption) draws it afresh.
      TTyForm calls it from TextChanged. }
    procedure HostCaptionChanged;
    property MinButton: TTyCaptionButton read FMinButton;
    property MaxButton: TTyCaptionButton read FMaxButton;
    property CloseButton: TTyCaptionButton read FCloseButton;
    { Which buttons the window OFFERS. TTyForm.SyncCaptionButtons sets it from BorderIcons +
      Resizable; it gates the switches rather than replacing them (see ShowMinimize). All three
      by default, so a standalone bar shows whatever its switches say. Not published: it is the
      window's fact, not the bar's, and streaming it would let the two disagree. }
    property OfferedButtons: TTyCaptionButtonFlags read FOffered write SetOfferedButtons;
    { Where the caption cluster and the content zone are right now, for the bar's live client
      size. Public because a host that wants to place something in the bar has to be able to ask
      ONE authority which side the buttons are on -- and because that is the only way a test can
      check the paint and the routing against the same answer. }
    function CaptionLayout: TTyCaptionLayout;
    { The total width the caption buttons reserve. A WIDTH, so it does not change with the
      reading direction -- but on a mirrored bar the strip it measures is at the LEFT edge, so
      the name lies. Kept anyway: renaming a public member is a breaking change for a gain the
      documentation can give instead (see docs/controls/titlebar.md). }
    function RightInset: Integer;
    { The horizontal span the caption may use: the bar minus the caption-button inset, minus
      whatever the host's own child controls occupy. When those children leave several gaps, the
      caption keeps the side TitleAlignment puts it on (see the implementation). }
    procedure CaptionSpan(AWidth: Integer; out ALeft, ARight: Integer);
    { The title text. #485: while ParentCaption is True it is the Caption of the form whose
      TitleBar this is, and follows it -- Form.Caption := '...' at run time shows in the bar, as
      it does in a VCL or LCL form's title. Setting Caption here gives the bar a text of its own
      and turns ParentCaption off (as setting Font turns ParentFont off). A bar no form has taken
      as its TitleBar shows its own text. Stored only when the bar has its own. }
    property Caption: TCaption read GetCaption write SetCaption stored IsCaptionStored;
    { #485. True (the default): the bar shows the form's Caption. False: its own Caption, which
      may be empty -- set this to False to keep a bar with no title on a form that has one.
      Every bar saved with a Caption of its own reads back with it False, so a form designed
      before this switch looks the same; one whose bar had an empty Caption now shows the form's
      Caption. Stored only as False with an empty Caption (the one case a Caption cannot say). }
    property ParentCaption: Boolean read FParentCaption write SetParentCaption
      stored IsParentCaptionStored default True;
    { Left (default) or centered title text. Centered lays out within the content
      zone (left pad .. start of the caption buttons), so it never overlaps them. }
    property TitleAlignment: TAlignment read FTitleAlignment write SetTitleAlignment default taLeftJustify;
    { #152: saved only when set, so a bar that never was follows the skin's
      --caption-button-width. It was always saved, and the 46 a bar starts with came back as a
      pin under every skin. }
    property ButtonWidth: Integer read FButtonWidth write SetButtonWidth stored FButtonWidthExplicit;
    { Per-button switches. On a STANDALONE bar they are the whole story. Associated with a
      TTyForm, the form additionally decides which buttons the WINDOW offers (BorderIcons +
      Resizable, see OfferedButtons) and a button shows only when both agree: a designer-set
      ShowMaximize=False hides the button on a maximizable window, while BorderIcons without
      biMaximize hides it whatever the switch says. The switch keeps the user's value either
      way, so the Object Inspector and the .lfm round-trip it. }
    property ShowMinimize: Boolean read GetShowMinimize write SetShowMinimize default True;
    property ShowMaximize: Boolean read GetShowMaximize write SetShowMaximize default True;
    property ShowClose: Boolean read GetShowClose write SetShowClose default True;
    { #9. Show an icon at the reading start of the bar. Off by default, so a bar looks exactly
      as it did before the switch existed. On, the caption and the bar's ALIGNED children move
      over by the icon's slot (--titlebar-padding, then --titlebar-icon-size, then
      --titlebar-icon-gap); a control placed freely (alNone) keeps the coordinates its author
      gave it. A click on the icon opens WindowMenu, a double-click closes the window. }
    { Form.TitleBar is the only stored association. Opt out for a decorative bar. }
    property Secondary: Boolean read GetSecondary stored False;
    property AutoSecondary: Boolean read FAutoSecondary write SetAutoSecondary default True;
    property ShowIcon: Boolean read FShowIcon write SetShowIcon default False;
    { The icon ShowIcon draws. Empty (the default) means the host form's Icon, and failing that
      Application.Icon -- see EffectiveIcon. Streamed only when set. }
    property Icon: TIcon read FIcon write SetIcon stored IsIconStored;
    { macOS only, ignored elsewhere. True (the default) shows the window's own red / yellow /
      green buttons in a slot at the reading start and hides the three above; False hides the
      system's and keeps these, which then minimize into the Dock and zoom the way the system's
      would. Only on the bar a TTyForm is associated with: the buttons belong to its window. }
    property MacTrafficLights: Boolean read FMacTrafficLights write SetMacTrafficLights default True;
  published
    { #565. The primary top bar of a TTyForm has the height the theme gives it (density, PPI)
      unless the form pins TitleHeight: that height is not written to the form file, so a form
      saved under one theme does not keep its bar height under another. Every other bar writes
      its Height as before (IsHeightStored). }
    property Height stored IsHeightStored;
  end;

  { TTyTitleBar publishes TTyCustomTitleBar's properties; everything lives in TTyCustomTitleBar. }
  TTyTitleBar = class(TTyCustomTitleBar)
  published
    property Version;
    property Enabled;
    property Visible;
    property Font;
    property ShowHint;
    property TabOrder;
    property TabStop;
    property OnClick;
    property OnDblClick;
    property OnMouseDown;
    property OnMouseUp;
    property OnMouseMove;
    property OnMouseEnter;
    property OnMouseLeave;
    property OnMouseWheel;
    property OnMouseWheelUp;
    property OnMouseWheelDown;
    property OnContextPopup;
    property OnResize;
    property OnChangeBounds;
    property AutoSize;
    property BorderWidth;
    property ChildSizing;
    property DragMode;
    property DragKind;
    property DragCursor;
    property OnDragOver;
    property OnDragDrop;
    property OnStartDrag;
    property OnEndDrag;
    property OnMouseWheelHorz;
    property OnMouseWheelLeft;
    property OnMouseWheelRight;
    property OnShowHint;
    property PopupMenu;
    property Constraints;
    property BorderSpacing;
    property ParentShowHint;
    property Action;
    property OnPaint;
    property OnKeyDown;
    property OnKeyUp;
    property OnKeyPress;
    property OnUTF8KeyPress;
    property OnEnter;
    property OnExit;
    property OnEditingDone;
    property StyleClass;
    property StyleOverride;
    property ParentBackground;   // #582
    property Controller;
    property Caption;
    property ParentCaption;
    property TitleAlignment;
    property Align;
    property Anchors;
    property ButtonWidth;
    property ShowMinimize;
    property ShowMaximize;
    property ShowClose;
    property Secondary;
    property AutoSecondary;
    property ShowIcon;
    property Icon;
    property MacTrafficLights;
  end;

  TTyChromeEngine = class(TObject)
  private
    FForm: TCustomForm;
    FTitleBar: TTyCustomTitleBar;
    FBorderZone: Integer;
    FInstalledPPI: Integer;
    FDragging: Boolean;
    FDragStart: TPoint;        // GLOBAL cursor pos at drag start (screen coords)
    FDragFormStart: TPoint;    // form Left/Top at drag start
    FResizing: Boolean;
    FEdgeCursor: TTyCursorLoan;      // the form's resize cursor over its edges (#154)
    FResizeHit: TTyBorderHit;
    FResizeStartBounds: TRect;
    FResizeStartMouse: TPoint;
    FMaximized: Boolean;
    { True when the MAXIMIZED state belongs to the window manager (Aero Snap to the top edge,
      Win+Up, the taskbar/system menu) rather than to ToggleMaximize's own work-area resize.
      It decides who owns the way back: the OS keeps its own restore rect (and, on Win32, its
      caption-move loop restores the window under the cursor for free), whereas the engine's
      maximize must be undone from FSavedBounds. }
    FNativeMaximize: Boolean;
    FSavedBounds: TRect;
    { The widgetset owns the edges even while resizing is disabled (#304).
      The form's client mouse handlers must not start another resize. }
    FEdgesByWidgetset: Boolean;
    { The engine's own edge resize, from a press at AScreenPt on the AHit edge, and its drag. }
    procedure BeginEdgeResize(AHit: TTyBorderHit; const AScreenPt: TPoint);
    procedure UpdateEdgeResize(const AScreenPt: TPoint);
    { The form's Resizable opt-out, read off the associated TTyForm (FForm is typed
      TCustomForm for the generic engine; default True for a non-TTyForm host). The
      edge hit-test routes through this so a fixed window never starts a resize. }
    function FormResizable: Boolean;
    { Whether a user gesture may maximize the window -- TTyForm.CanMaximize, i.e. the same
      three conditions that put the maximize button on the bar. Default True for a
      non-TTyForm host. Gates the way IN only: a maximized window may always restore. }
    function FormMaximizable: Boolean;
    { #314. The form sits on another control (TyFormIsEmbedded): it is no window, so nothing here
      moves, resizes, maximizes, minimizes or rolls it up -- and above all nothing reaches past it
      to the window it sits in. FormResizable and FormMaximizable answer False for it. }
    function FormEmbedded: Boolean;
    { #575. The form is in its own full screen (TTyForm.FOwnFullScreen, Windows): no drag, and the
      maximize gesture leaves it. }
    function FormOwnFullScreen: Boolean;
    { Whether the engine's MANUAL (BoundsRect-drag) edge resize is active. False where the system
      resizes from the edges itself (ftrNativeResize: Windows' WS_THICKFRAME + WM_NCHITTEST, see
      tyControls.Win32WS, and macOS's titled window), so the two never double-handle it;
      elsewhere it follows FormResizable.
      Distinct from FormResizable so the maximize gate (which uses FormResizable) is unaffected. }
    function ManualResizeEnabled: Boolean;
    { Push a maximize state onto the WHOLE chrome, not just the flag: the caption button's
      glyph (max <-> restore), the OS window effects (a maximized window must lose its rounded
      corners) and the native NC strategy (the WM_NCCALCSIZE inset differs when maximized).
      Every path that maximizes or restores goes through here so none of them can drift. }
    procedure ApplyMaximizedState(AMaximized, ANative: Boolean);
    { Hand the in-progress title-bar drag to the platform's own window-move loop — Win32 caption
      move, Qt startSystemMove, GTK begin_move_drag — so the drag gets Aero Snap / the snap
      preview / free monitor crossing, none of which a hand-written Left/Top move can offer.
      FDragging is cleared BEFORE the handoff because the Win32 loop is modal and blocking: any
      mouse move it delivers must not re-enter here. Widgetsets with no system move (Qt5)
      keep the manual drag, re-seeded at ACursor so it continues from the current position. }
    procedure StartPlatformDrag(const ACursor: TPoint);
  public
    constructor Create;
    procedure CaptureInstalledPPI;
    procedure TitleBarMouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure TitleBarMouseMove(Shift: TShiftState; X, Y: Integer);
    procedure TitleBarMouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    { The cursor-driven half of the title-bar drag, split out of the LCL mouse handlers above
      (which just feed them Mouse.CursorPos) so the whole gesture — including the maximized
      "tear loose and keep dragging" — can be driven from an explicit screen point in tests. }
    procedure TitleBarDragBegin(const ACursor: TPoint);
    procedure TitleBarDragUpdate(const ACursor: TPoint);
    procedure TitleBarDblClick;
    { The window manager changed the maximize state behind the engine's back. See the
      implementation for why only the OS's own transitions are honoured. }
    procedure SyncNativeMaximized(AMaximized: Boolean);
    procedure FormMouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure FormMouseMove(Shift: TShiftState; X, Y: Integer);
    procedure FormMouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    { #304: the pointer in the window's resize zone (see TTyEdgeMouseEvent). The zone is the
      window's own outer BorderZonePx, so the hit test runs against the whole window, as Win32's
      WM_NCHITTEST does: emHover answers the edges under AWindowPt (none while the window does
      not resize), emPress begins the engine's own resize there, emDrag / emRelease carry it on
      and end it. }
    function EdgeMouse(AKind: TTyEdgeMouse; const AWindowPt, AScreenPt: TPoint;
      const AWindowSize: TSize): TTyWindowEdges;
    { Drop the border-resize cursor back to the default. FormMouseMove sets crSizeNS/WE while
      the pointer is over the resize gutter and only clears it on the NEXT move; on GTK/Qt no
      move is delivered after a popup menu closes, so the resize cursor sticks over the whole
      form. Callers fire this from events that DO arrive after a menu closes (re-activate,
      mouse re-enter). No-op while an actual resize drag is in progress. }
    procedure ClearResizeCursor;
    procedure HandleChangeBounds;
    { Record the PPI the chrome is now installed at. TTyForm.DoAutoAdjustLayout re-derives
      the bar height after LCL's own scaling pass and has to tell the engine, or the next
      ChangeBounds would see a stale FInstalledPPI and "correct" a height that is already
      right. }
    procedure NoteInstalledPPI(APPI: Integer);
    procedure ToggleMaximize;
    { The engine's OWN maximize: fill the current monitor's work area, remembering the bounds
      to come back to. ToggleMaximize's maximize half, and what TTyForm hands a
      WindowState = wsMaximized to on first show (AdoptInitialWindowState) -- one path, so a
      designer-set maximize and a caption-button maximize cannot differ. }
    procedure MaximizeToWorkArea;
    { #193: undo that maximize -- back to the bounds it saved. ToggleMaximize's restore half for
      the engine's own maximize, and what TTyForm hands a WindowState := wsNormal to. }
    procedure RestoreFromWorkArea;
    property Form: TCustomForm read FForm write FForm;
    property TitleBar: TTyCustomTitleBar read FTitleBar write FTitleBar;
    { The resize hot zone along the window's edges, LOGICAL px. BorderZonePx is what every
      hit test and the GTK/Qt gutter use: the same zone at the form's PPI, so the edge is
      as easy to grab at 175% as it is at 100%. }
    property BorderZone: Integer read FBorderZone write FBorderZone;
    function BorderZonePx: Integer;
    { A LOGICAL length in device px at the form's PPI (96 when there is no form yet). }
    function ScalePx(ALogical: Integer): Integer;
    property Maximized: Boolean read FMaximized write FMaximized;
    { Whether the current maximize is the window manager's (see FNativeMaximize). }
    property NativeMaximized: Boolean read FNativeMaximize;
    { The rect an ENGINE maximize goes back to — captured when ToggleMaximize maximizes, and
      the size a title-bar drag restores the window to when it tears it loose. (A native
      maximize does not use it: the window manager keeps its own restore rect.) }
    property SavedBounds: TRect read FSavedBounds write FSavedBounds;
    property Dragging: Boolean read FDragging;
    property Resizing: Boolean read FResizing;
    { #304: the widgetset keeps the resize zone, not the client (see FEdgesByWidgetset). }
    property EdgesByWidgetset: Boolean read FEdgesByWidgetset write FEdgesByWidgetset;
  end;

  { A borderless form that owns a persistent chrome engine but is born EMPTY (no
    title bar). Drop a palette TTyTitleBar onto it: the bar auto-associates via the
    Notification(opInsert) hook (the LCL Form.Menu -> TMainMenu pattern), and the
    engine + caption buttons wire to it at RUNTIME. Otherwise it behaves like an
    ordinary TForm: drop your controls straight onto it and design them in place. }
  TTyForm = class(TForm, ITyGlassHost, ITyThemedBackground, ITyControllerHost, ITyStyleable,
    ITyBackgroundHost)
  private
    FStyleClass: string;
    { The controller the form is bound to and registered with as a styleable (TyBindController,
      as a TTyFrame is): its own Controller, else the one it inherits while embedded, else the
      default one. ActiveController answers from it. }
    FStyleSource: TTyCustomStyleController;
    FNativeParentPath: Boolean;
    { What the chrome was last themed from (ApplyTheme): the controller, its model and theme
      version, the OS-follow policy, embedded or not -- the theme -- and the states.
      FThemeKeyValid False -- set by the StyleOverride / StyleClass setters (StyleClassesChanged)
      and at creation -- makes the next Invalidate re-apply. No PPI: nothing the re-apply does
      depends on it (RebuildBackdrop keys on it itself, DoAutoAdjustLayout re-derives the bar
      height, the window effects carry no length). }
    FThemeKeyValid: Boolean;
    FThemeKeyCtrl: TTyCustomStyleController;
    FThemeKeyModel: TObject;
    FThemeKeyVer: Cardinal;
    FThemeKeyStates: TTyStateSet;
    FThemeKeyEmbedded: Boolean;
    FThemeKeyFollow: TTyThemeFollow;
    { The states the form's style last differed for (ChromeStateChanged): what BackgroundCacheKey
      keys on, so a state that changes nothing the form shows keeps the rendered background. }
    FChromeStates: TTyStateSet;
    FInChromeThemeChanged: Boolean;   // inside ChromeThemeChanged: an Invalidate from there re-applies nothing
    { #567. The window was deactivated (LM_ACTIVATE, WA_INACTIVE) and not activated since; cleared
      with the window (DestroyWnd). Never set at design time. WindowInactive answers from it. }
    FWindowInactive: Boolean;
    FChildrenRepainted: Boolean;   // ChromeStateChanged invalidated every control on the form
    FThemeHold: Boolean;        // Loaded: no re-apply before its own one
    { The LCL colour ThemeChromeColors last gave the title bar (clNone: none yet). The theme
      gives it only while it is clDefault or still this one (#564). }
    FChromeBarColor: TColor;
    { #564: ThemedColor -- the form's Color is the theme's (True) or the application's. }
    FColorThemed: Boolean;
    { #564: the application's colour for the window while ThemedColor is False -- set before the
      form was embedded or while it was; SyncEmbedding gives it back when it is a window again. }
    FOwnColor: TColor;
    { #564: ThemeChromeColors is setting the form's Color: not a colour set from outside. }
    FSettingOwnColor: Boolean;
    { #564: the LCL is copying the parent's colour (ParentColor): not a colour set from outside. }
    FCopyingParentColor: Boolean;
    { The form's Color is the theme's (ThemedColor, #564): not written to the form file. }
    function ColorIsThemed: Boolean;
    procedure SetThemedColor(AValue: Boolean);
    { #567: WindowInactive may have changed: the states re-applied (ChromeStateChanged, cheap
      without a TyForm:inactive rule), the bars and their caption buttons repainted once, and
      the TTyForms embedded in this one told. }
    procedure WindowActiveChanged;
    procedure SetStyleClass(const AValue: string);
    { TyBindController for the form; True when the controller it is bound to changed. }
    function RebindController: Boolean;
    { Re-apply the chrome when the theme key moved, or always with AForce: the whole of it
      (ChromeThemeChanged, once) when the theme moved, only what the new states change
      (ChromeStateChanged) when only the states did. Not while loading or destroying, nor from
      inside either. True when it re-applied anything. }
    function ApplyTheme(AForce: Boolean): Boolean;
    { The form's style for AStates: CurrentStyle is StyleFor(CurrentStates). }
    function StyleFor(const AStates: TTyStateSet): TTyStyleSet;
    { Only the states moved, from AOld (disabled; an inactive window). Nothing when the style for
      the new states shows the same as for the old (background, border, radius, window shadow and
      frame, glass, text colour); otherwise the colours, the window effects and a repaint -- the
      backdrop and the frame's edge colour only when the background changed. Never the bar
      height: one the application set stays. }
    procedure ChromeStateChanged(const AOld: TTyStateSet);
    { Invalidate every control on the form, at any depth (they re-sample its background). }
    procedure InvalidateChildren(AParent: TWinControl);
  private
    FTitleBar: TTyCustomTitleBar;
    FBars: TFPList;
    FSyncingBars: Boolean;
    FTitleHeightExplicit: Boolean;    // True once TitleHeight is set in code/.lfm (pins it; else follows density)
    FSettingBarHeight: Boolean;       // #565: the form is setting the bar's height (not a pin)
    { a6256. The pinned title-bar height in LOGICAL (96-PPI) px. A pinned height must scale
      with the monitor like the theme-driven one does, and it must come BACK to the same
      number when the window returns to a 96-PPI monitor -- so what is remembered is the
      PPI-independent value, and every use derives device px from it. Storing the device
      value and re-multiplying it per crossing is what made the bar grow without bound. }
    FTitleHeightLogical: Integer;
    FSurface: TTyCustomFormSurface;   // Phase 1: runtime child content-host (covers the WS_THICKFRAME dead band)
    FMovingSurfaceControls: Boolean;  // see MovingSurfaceControls
    FMenuBar: TTyCustomMenuBar;       // the primary menu bar (shortcut dispatch / mac global bar)
    {$IFDEF LCLCocoa}
    FCocoaBarMenu: TMainMenu;         // the last Form.Menu supplied by the bar
    FCocoaAppMenu: TMainMenu;         // #589: the empty menu of a main form that has none
    {$ENDIF}
    FTakenMenu: TMainMenu;            // #78: a menu taken out of Form.Menu; still serves its shortcuts
    FResizable: Boolean;              // window edge-resize opt-out (default True); see SetResizable
    FController: TTyCustomStyleController;   // the form's own (published Controller); may be nil
    FSharpBackdrop: TBGRABitmap;      // form bg snapshot, UNblurred (fills glass corners)
    FGlassBackdrop: TBGRABitmap;      // same snapshot, blurred once for the glass pane
    FGlassKey: string;                // imagepath|WxH|blurDev — rebuild when it changes
    FGlassBlurLogical: Integer;       // theme-wide glass blur radius (0 = no glass)
    FFollowTimer: TTimer;             // P4 live-follow: polls the OS scheme/accent while following (nil unless armed)
    FDidInitialClamp: Boolean;        // macOS: clamp the window onto a visible monitor on first show only
    FCaptionAction: TTyCaptionAction; // what caption double-click does (maximize / roll-up / none)
    { #452. VCL's colour key (TransparentColor / TransparentColorValue). }
    FTransparentColor: Boolean;
    FTransparentColorValue: TColor;
    { #486. The BorderStyle asked for. The window itself stays borderless (inherited BorderStyle
      is bsNone); this one decides what the chrome offers -- ResizableInForce,
      BorderIconsInForce. }
    FBorderStyleTy: TFormBorderStyle;
    FRolledUp: Boolean;               // window-shade state (rolled to the title bar)
    FFullScreen: Boolean;             // in full screen: the system's, as the widgetset last reported (Resizing), or the form's own (FOwnFullScreen)
    { #575. LCL-Win32 has no full screen (it maximizes for wsFullScreen): there the form covers
      its monitor itself, a plain SetBounds as the engine's own maximize is, with the window's
      sizing frame, caption band and maximize box off. Never set on another widgetset. }
    FOwnFullScreen: Boolean;
    { #575. A switch of window state is under way (into or out of the full screen, out of a
      minimized maximize): the size reports and maximize changes it causes say nothing, and the
      window effect waits; the switch says the new state once, at its end. }
    FSwitchingState: Boolean;
    FInSetWindowState: Boolean;       // #575: SetWindowStateTy's own show commands: not the LCL setter's
    FPreSwitchState: TWindowState;    // #575: WindowState when the outermost switch began
    { #575: a WindowState asked for while a switch was under way, done once the switch has said
      its own (ApplyPendingState). }
    FHasPendingState: Boolean;
    FPendingState: TWindowState;
    FRefitPosted: Boolean;            // #575: a CM_TYMONITORCHANGED is on its way
    FRefitBounds, FRefitTarget: TRect;   // #575: what the last refit left and aimed for (no second try)
    FPreFullScreenNative: Boolean;    // #575: the maximize before the full screen was the system's
    FFullScreenPPI: Integer;          // #575: the PPI FFullScreenRestore is at
    FFullScreenAdopted: Boolean;      // #575: entered for a wsFullScreen the form had before its show (no event)
    FPreFullScreenState: TWindowState;   // #575: wsNormal or wsMaximized, what the maximize button goes back to
    FFullScreenRestore: TRect;        // #575: the normal bounds from before the maximize / full screen
    FCoversMonitor: Boolean;          // #575: the window covered its whole monitor at the last ApplyWindowEffects
    FShowingUp: Boolean;              // #193: inside CMShowingChanged's show -- see EngineMaximizeChanged
    { #301: the background as last rendered and what it was rendered from (PaintBackgroundCached).
      One cache for the form, used by its own Paint and by a Surface's. }
    FBgCache: TTyPaintCache;
    FBgKey: string;
    FBgRenders: Integer;              // renders, not blits (read by the tests)
    FBackdropBuilds: Integer;         // photo snapshots RebuildBackdrop built (read by the tests)
    FUnrolledHeight: Integer;         // full height saved while rolled up
    FSavedMinHeight: Integer;         // Constraints.MinHeight saved while rolled up
    { A9 per-instance StyleOverride for the window chrome (the TyForm typeKey), mirroring
      TTyCustomControl exactly — same parser (TTyStyleModel.ResolveOverride), same merge
      (TyMergeStyleSet), same (text, ThemeVersion)-keyed cache so var(--x) re-binds on a switch. }
    FStyleOverride: string;
    { #304: the resize zone is wanted but the widgetset does not keep it (ezmNone), so
      AdjustClientRect insets the children instead (GTK / Qt builds only). }
    FEdgeGutter: Boolean;
    { #304: how far the widgetset has inset the client inside the window for the zone, device px
      (ezmOutsideClient, GTK2); 0 = the client is the whole window. }
    FClientInset: Integer;
    { The parsed StyleOverride, kept until its text, the model or the theme changes (#571). }
    FOvr: TTyOverrideCache;
    { #314. The mode the window's chrome was last set up for: True once it was taken off for an
      embedded form, False again once a top-level window got it back (SyncEmbedding). }
    FEmbeddedChrome: Boolean;
    { The title bar's LCL colour from before the form was embedded, given back when it is a
      window again unless something else set it meanwhile (FThemedColor / FThemedBarColor are
      what the theme last set while it was embedded). The form's own: FOwnColor. }
    FPreEmbedBarColor: TColor;
    FThemedColor, FThemedBarColor: TColor;
    FRestoringEmbedded: Boolean;   // #314: Resizing is putting an embedded window back to normal
    FEmbedCheckQueued: Boolean;    // #314: CheckEmbeddedWindow is queued
    FPaintForChild: Boolean;       // #562: this paint is a child's request for its parent's background (WMPaint)
    procedure RestoreEmbeddedWindow(Data: PtrInt);
    { #314. ParentWindow set on a window that already exists only re-parents it (the LCL makes no
      new window and tells the form nothing): it is still a top-level window under another one.
      Seen from UpdateShowing, which that assignment does call; done once the message at hand is
      over -- a new window (RecreateWnd: a child one, and SyncEmbedding from CreateWnd), or just
      SyncEmbedding where the window is right but the chrome lags. }
    procedure CheckEmbeddedWindow(Data: PtrInt);
    { Queues CheckEmbeddedWindow when the window or the chrome does not match IsEmbedded. }
    procedure QueueEmbeddedCheck;
    procedure CMControlChange(var Msg: TLMessage); message CM_CONTROLCHANGE;
    procedure CMControlListChange(var Msg: TLMessage); message CM_CONTROLLISTCHANGE;
    function LocalController: TTyCustomStyleController;
    procedure ParentControllerChanged;
    procedure SetChromeControllers(AValue: TTyCustomStyleController);
    { #314. Bring the chrome in line with IsEmbedded after the Parent / ParentWindow / the handle
      changed: take the window chrome off an embedded form, give it back to a form that is
      top-level again, as if it had been created top-level. }
    procedure SyncEmbedding;
    { The colours and the bar height the theme gives the form, from CurrentStyle and
      ActiveController (the bar height at run time only, and only with AWithBarHeight). Color
      while ThemedColor, the bar's Color while it is clDefault or still the theme's
      (FChromeBarColor), at design time too -- embedded (#314) always. Font.Color is never touched (#564): plain LCL
      controls take font and background together from TTyNativeStyler. }
    procedure ThemeChromeColors(AWithBarHeight: Boolean);
    procedure SetStyleOverride(const AValue: string);
    procedure DoFollowTick(Sender: TObject);
    { Deferred so the dialog runs AFTER the designer's delete finishes. Showing it straight from
      Notification(opRemove) — i.e. inside a destruction notification — ran a modal loop in the middle
      of the designer's own delete/undo bookkeeping. }
    procedure DoWarnSurfaceDeleted(Data: PtrInt);
    procedure UpdateFollowWatch;      // (re)arm/disarm FFollowTimer per the controller's Follow policy
    // ITyGlassHost
    function GlassBackdrop: TBGRABitmap;
    function GlassSharpBackdrop: TBGRABitmap;
    function GlassClientOrigin: TPoint;
    function GlassUnderTitlebar: Boolean;
    // ITyThemedBackground — the form's themed TyForm bg, for children's parent-bg fill.
    function ThemedBgColor(out AColor: TTyColor): Boolean;
    procedure SetupChrome;
    procedure SetTitleBar(AValue: TTyCustomTitleBar);
    procedure SetMenuBar(AValue: TTyCustomMenuBar);
    {$IFDEF LCLCocoa}
    procedure CocoaMenuBarChanged(Sender: TObject);
    procedure EnsureCocoaAppMenu;
    {$ENDIF}
    procedure WireTitleBarButtons;
    procedure ArmEngine;
    function GetTitleHeight: Integer;
    procedure SetTitleHeight(AValue: Integer);
    procedure SetController(AValue: TTyCustomStyleController);
    procedure SetResizable(AValue: Boolean);
    function GetBorderStyleTy: TFormBorderStyle;
    procedure SetBorderStyleTy(AValue: TFormBorderStyle);
    function GetBorderIconsTy: TBorderIcons;
    procedure SetBorderIconsTy(AValue: TBorderIcons);
    function GetWindowStateTy: TWindowState;
    procedure SetWindowStateTy(AValue: TWindowState);
    { #193: the window is maximized by the engine (the caption button, the title-bar double-click,
      a WindowState = wsMaximized at the first show), not by the system. }
    function EngineOwnsMaximize: Boolean;
    { The engine's own maximize began (True) or ended: WindowState and OnWindowStateChange say
      so, as the widgetset makes them say it of the system's maximize. }
    procedure EngineMaximizeChanged(AMaximized: Boolean);
    { #575. The form's own full screen (FOwnFullScreen), Windows only: in, from wsNormal or either
      maximize, and out to wsNormal (the bounds from before any maximize) or wsMaximized (the
      engine's). WindowState and OnWindowStateChange say so once, after the window is there. }
    procedure EnterOwnFullScreen;
    procedure LeaveOwnFullScreen(ATo: TWindowState);
    { WindowState is AState now, as EngineMaximizeChanged says it: the event while shown, the
      field alone while hidden, nothing while a show is under way (CMShowingChanged says it). }
    procedure OwnFullScreenStateChanged(AState: TWindowState);
    { #575. WindowState is AState again without an event (CMShowingChanged's way): undoes what
      TCustomForm's own setter wrote before the show command the full screen takes over. }
    procedure SetStateSilently(AState: TWindowState);
    { #575: cover the monitor again after it changed under the window (a DPI change scales the
      normal bounds as LCL scales a normal window's). }
    procedure RefitOwnFullScreen;
    procedure CMTyMonitorChanged(var Message: TLMessage); message CM_TYMONITORCHANGED;
    { #575. A switch begins (True: it is nested in one already) and ends (back to what Begin
      answered: a nested switch never ends the outer one). }
    function BeginStateSwitch: Boolean;
    procedure EndStateSwitch(AHold: Boolean);
    { #575: the state asked for during the switch that has just ended, if any. }
    procedure ApplyPendingState;
    { #575: in its own full screen, a window whose bounds are not what the full screen gives on
      the monitor it is on now is refitted -- posted, so not inside the bounds change. }
    procedure QueueRefit;
    { #575: the bounds the full screen gives on the monitor the window is on now: that monitor's
      whole rect, held to Constraints as the system's maximize holds a window. }
    function FullScreenBounds: TRect;
    { #575: a top-level, normal window whose bounds (the visible window, inside its window rect)
      cover its whole monitor (Windows; False elsewhere): it gets the square corners of a
      maximized one. A minimized window keeps the last answer. }
    function CoversMonitorNow: Boolean;
    procedure SyncTitleBars;
    function SplitSystemSlot(out Slot: TRect): Boolean;
    procedure DetachTitleBars;
    procedure SyncCaptionButtons;   // push TyResolveCaptionButtons(BorderIcons,Resizable) onto the bar
    { Per-platform resize-strategy application (WS_THICKFRAME on Win32, styleMask on
      Cocoa, gutter re-align on GTK/Qt). Stub for Phase A — the bodies land in later
      phases; the call sites (SetResizable + post-handle-creation) are wired now. }
    procedure ApplyResizeStrategy;
    { The frame the platform draws for this window (TyApplyWindowFrame), from the window's own
      answers: Resizable (a rolled-up window does not resize), the buttons BorderIcons and the
      bar's switches offer -- one it does not offer shows greyed, as macOS shows it -- and
      whether the bar uses the system's buttons at all. }
    function WindowFrame: TTyWindowFrame;
    { Apply it, then let the bar re-read the system's buttons. ApplyResizeStrategy ends with it,
      so every path that re-asserts the Win32 frame (first show, Resizable, BorderIcons,
      maximize, roll-up, theme) re-asserts this one too. }
    procedure ApplyWindowFrame;
    procedure MinimizeWindow;
    procedure DoMinimizeClick(Sender: TObject);
    procedure DoMaxRestoreClick(Sender: TObject);
    procedure DoCloseClick(Sender: TObject);
    { #452. The colour key and the AlphaBlend views that keep it: LCL's own SetAlphaBlend sets
      the layered window's attributes to alpha alone (or drops the layered style), so every change
      of either goes through here and the key is put back after it. }
    procedure SetTransparentColor(AValue: Boolean);
    procedure SetTransparentColorValue(AValue: TColor);
    function GetAlphaBlendTy: Boolean;
    procedure SetAlphaBlendTy(AValue: Boolean);
    function GetAlphaBlendValueTy: Byte;
    procedure SetAlphaBlendValueTy(AValue: Byte);
    { #452. AEffect as this window wears it: a colour-keyed window has no shadow and square
      corners -- both are drawn round the whole rectangle, and the window is the shape the key
      leaves. ApplyWindowEffects and ApplyResizeStrategy both read it, so the frame model and the
      DWM state stay in step. }
    function KeyedWindowEffect(const AEffect: TTyWindowEffect): TTyWindowEffect;
  protected
    { ITyStyleable. 'TyForm'; a family of windows may answer a key of its own. }
    function GetStyleTypeKey: string; virtual;
    { The classes the form resolves with: StyleClass, then what a descendant appends after the
      user's (TTyDialog: 'dialog'). A descendant whose answer can change without StyleClass
      changing calls StyleClassesChanged after it (Invalidate alone repaints, but re-applies
      nothing: the answer is not compared on every Invalidate). }
    function StyleClasses: string; virtual;
    { The StyleClasses answer changed: the chrome (colours, bar, window effects, backdrop) is
      re-applied from the new classes, and the form repainted. }
    procedure StyleClassesChanged;
    { [tysDisabled] while not Enabled, else [tysInactive] while WindowInactive (#567), else []. }
    function CurrentStates: TTyStateSet; virtual;
    { ITyBackgroundHost: the background the form paints (CurrentStyle's, any kind), for the
      controls on it -- a gradient its StyleOverride gives it included (#569). False when it
      has none. }
    function OwnBackground(out AFill: TTyFill): Boolean;
    { The one re-apply of everything the theme decides for the window: the glass radius, the
      form's and the bar's colours and the bar height (ThemeChromeColors), the OS-follow poll,
      the window effects, the title bars, the frame model, the backdrop, and a repaint of the
      form and every control on it (they re-sample the backdrop). Run once per change of the
      theme key, from Invalidate -- how a controller announces a change to its styleables --
      by Loaded, and by ApplyChromeTheme. Each step guards itself: nothing touches DWM, the
      window frame or a timer at design time, nor the window of an embedded form. Assigns no
      controller (the caller may be looping over the registry).
      Not called ThemeChanged: applications already declare a ThemeChanged of their own on their
      forms (a change listener, say), which would hide this one or, with override, replace it. }
    procedure ChromeThemeChanged; virtual;
    { Whether the OS-follow poll is armed now (UpdateFollowWatch). For the tests. }
    function FollowWatchArmed: Boolean;
    { #567. What every widgetset sends a top-level form when its window is activated or
      deactivated -- the whole application losing the focus included, which TCustomForm.Deactivate
      is not called for (LCL calls it only when another form of the application gets the focus). }
    procedure LMActivate(var Message: TLMActivate); message LM_ACTIVATE;
    { #564: False while Color is the one the theme gave (ColorIsThemed). }
    function ColorIsStored: Boolean; override;
  protected
    { The window-behavior engine. Protected so a test access subclass can read its
      drag/maximize state through it. }
    FEngine: TTyChromeEngine;
    { #485: the form's Caption changed -- the title bar that shows it follows. }
    procedure TextChanged; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Loaded; override;
    { #314: also where an embedded form's window loses the chrome and a form taken out of its
      parent gets it back (SyncEmbedding) -- the LCL makes a new window on every change of
      Parent or ParentWindow. }
    procedure CreateWnd; override;
    { #314. Placed on a control or taken off one: the chrome follows (SyncEmbedding). }
    procedure SetParent(NewParent: TWinControl); override;
    { #314: with AdjustSize, where a ParentWindow set on a live window is noticed: the LCL's
      SetParentWindow ends in UpdateControlState, which calls one of the two (QueueEmbeddedCheck). }
    procedure UpdateShowing; override;
    { TCustomForm's, plus OnPaint once the whole Paint chain is done: after the themed background
      and after whatever a descendant draws past its inherited Paint (TTyDialog's message icon, the
      About and colour forms...), so a handler draws on top of the form, as on a TForm. Not at
      design time (see Paint). }
    procedure PaintWindow(DC: HDC); override;
    procedure TakeFormMenu;
    { DESIGN-TIME hint (not a block): a control dropped straight onto the form — bypassing the content
      Surface — is allowed, but a GRAPHIC (windowless) control there renders onto the form and is
      occluded by the Surface, so we warn the user to move it into the Surface. Runtime unaffected. }
    procedure InsertControl(AControl: TControl; Index: Integer); override;
    { The form's design-time warnings (a graphic control beside the Surface, the Surface deleted)
      as a modal message. Virtual so that a test can count them without a dialog. }
    procedure ShowDesignWarning(const AText: string); virtual;
    { Non-mac: the associated menu bar owns shortcut dispatch — forward the key to
      its TMainMenu before the inherited (Form.Menu / action-list) handling. On mac
      the global Form.Menu already does this, so the override just calls inherited. }
    function IsShortcut(var Message: TLMKey): Boolean; override;
    { #9. The form's Icon changed (its OnChange is routed here, see SetupChrome) or the
      application's did (LCL sends CM_ICONCHANGED to every form): LCL's own handling, then the
      title bars, whose icon falls back to these two. }
    procedure CMIconChanged(var Message: TLMessage); message CM_ICONCHANGED;
    { #564: a Color set from outside decides ThemedColor (any colour: False, even one equal to
      the theme's; clDefault: True, and the theme's colour at once, as on a Ty control). }
    procedure SetColor(Value: TColor); override;
    { #564: ParentColor's copy of the parent's colour is not a colour the application chose:
      ThemedColor does not change (FCopyingParentColor). }
    procedure CMParentColorChanged(var Message: TLMessage); message CM_PARENTCOLORCHANGED;
    procedure FormIconChanged(Sender: TObject);
    { Build (or refresh) FSharpBackdrop/FGlassBackdrop — the photo snapshot every glass
      child SAMPLES — OFFSCREEN, without a paint cycle. Keyed on imagepath|WxH|blurDev so
      it rebuilds only when something changes; frees + clears the backdrop on a non-image
      theme. Called from Paint (so the in-paint path stays in sync) AND from ApplyChromeTheme
      (so a theme-apply readies the backdrop even when WS_CLIPCHILDREN starves the form of a
      WM_PAINT — the original "photo only after min/restore" bug). Never blits to the canvas. }
    procedure RebuildBackdrop;
    procedure Paint; override;   // draws an image backdrop when the TyForm token sets one
    { #562: cut the bounds of every windowed control the form shows (the designer shows one with
      Visible = False too, unless csNoDesignVisible) out of ADC's clip. Graphic ones stay. }
    procedure ExcludeWindowedChildren(ADC: HDC);
    { #562: notes whether this paint is the form's own or a child's request to have its
      parent's background painted into the child's DC (a TGroupBox, a TPanel with
      ParentBackground, themed check boxes: WM_PRINTCLIENT on Win32). No child is cut out of
      that one: the DC is the child's. Elsewhere every paint is the form's own. }
    procedure WMPaint(var Msg: TLMPaint); message LM_PAINT;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DoOnChangeBounds; override;
    { All bounds are worked out, no window has been moved: they go together (#690). }
    procedure AllAutoSized; override;
    { The widgetset reports the resulting window state after every size change it originated
      (LM_SIZE -> TScrollingWinControl.WMSize -> here). This is the ONLY way a maximize the
      chrome did not perform — Aero Snap to the top edge, Win+Up, the taskbar's system menu —
      reaches the engine; see TTyChromeEngine.SyncNativeMaximized for what it does with it. }
    procedure Resizing(State: TWindowState); override;
    { The window goes: on GTK / Qt the resize zone is taken off it first; everywhere an inactive
      window is not inactive any more (#567) -- a form shown again with a new window starts as
      the system activates it. }
    procedure DestroyWnd; override;
    { The minimum size goes into the frame (TTyWindowFrame.MinSize). }
    procedure DoConstraintsChange(Sender: TObject); override;
    {$IF DEFINED(LCLGtk2) or DEFINED(LCLGtk3) or DEFINED(LCLQt5) or DEFINED(LCLQt6)}
    { The resize zone lies outside the client on GTK2 and over it on GTK3 and Qt.
      Both preserve the coordinates of placed and aligned children (#304). Refresh
      it when the handle, window state, resize policy or PPI changes. }
    procedure ApplyResizeEdges(AMaximizing: Boolean = False);
    {$IFDEF LCLGtk2}
    { LCL-GTK2 under a compositing window manager answers a borderless form's own Left / Top for
      where its client is (GetWidgetClientOrigin, a workaround for compiz) -- right only while the
      client fills the window, which with the ring in it never does. }
    function GetClientOrigin: TPoint; override;
    {$ENDIF}
    { The fallback where the widgetset does not keep the zone (TySetResizeEdges answered
      ezmNone). The rect the children are aligned in is inset, so the aligned
      children stop short of the edges and the form's own edge strip receives the mouse. A
      control placed by Left / Top is not moved by this, which is what the zone kept by the
      widgetset fixes (#304).
      GTK3 was once missing from this list, which is not a style choice -- ManualResizeEnabled
      returns True for every non-Win32 widgetset, so GTK3 was running the manual resize
      hit-test on every mouse move against an edge strip that alClient children were
      covering. The hit flipped as the pointer moved, taking the cursor and the chrome's
      focus/hover rendering with it: the reported "flickers madly whenever the mouse moves,
      stops the moment it stops".
      Windows (native NC border) and Cocoa (resizable styleMask) need no gutter — the
      IFDEF leaves their build with inherited only. }
    procedure AdjustClientRect(var ARect: TRect); override;
    { #15 candidate: after a popup menu closes, GTK/Qt deliver no mouse-move, so a border-
      resize cursor set while hovering the gutter sticks over the whole form. Both events
      DO arrive on menu-close — the pointer re-enters the form, and (for a modal/native menu)
      the window re-activates — so clear the resize cursor here. Harmless: the next real move
      re-derives the correct cursor. NEEDS Qt/GTK verification. }
    procedure CMMouseEnter(var Message: TLMessage); message CM_MOUSEENTER;
    procedure Activate; override;
    {$ENDIF}
    { A WindowState = wsMaximized that reaches the first show -- streamed from the .lfm (the
      designer's setting) or assigned in code before Show -- is handed to the chrome engine's
      own work-area maximize and taken away from the widgetset. Called at the top of DoShow;
      the implementation says why neither half, nor the order, is optional. }
    procedure AdoptInitialWindowState;
    procedure DoShow; override;   // first show: apply window corners + shadow once the handle exists
    procedure ControllerChanged; virtual;
    { #193: a show runs DoShow and then the widgetset's ShowHide, which reads WindowState -- it
      must find wsNormal there (AdoptInitialWindowState). Once the window is up, WindowState says
      what the engine did. }
    procedure CMShowingChanged(var Message: TLMessage); message CM_SHOWINGCHANGED;
    { #313: the frame model depends on DWM composition, which Vista / 7 can switch at run time;
      tyControls.Win32WS posts this on WM_DWMCOMPOSITIONCHANGED (which the LCL never delivers). }
    procedure CMTyNcEnvironmentChanged(var Message: TLMessage); message CM_TYNCENVIRONMENTCHANGED;
    { #313: on Win32 the LCL works out a form's Width / Height from a frame it derives from the
      window style, which a TTyForm -- answering WM_NCCALCSIZE itself -- does not have; TTyForm
      registers its own widgetset class and reading so that its size is its visible window. }
    class procedure WSRegisterClass; override;
    { Re-derive the title bar's height AFTER LCL has scaled the form for a new monitor.

      a6256 removed the double application by DERIVING the height in HandleChangeBounds instead
      of multiplying the running value. That fixed the case where LCL scaled first -- but it is
      gated on CurPPI <> FInstalledPPI, so it only corrects ONCE per monitor change, and it does
      not care who ran first. Cross a monitor and ChangeBounds can arrive BEFORE
      WM_DPICHANGED: the engine then derives the correct height and records the new PPI, LCL's
      pass multiplies that correct height by To/From a moment later, and the next ChangeBounds
      sees CurPPI = FInstalledPPI and declines to fix it. The bar stays ~2.5x too tall until
      something else moves the window across a DPI boundary again -- which is exactly the
      reported "sometimes it works, sometimes the titlebar is 2x higher, only on the 250%
      monitor", and exactly why it would not reproduce on the next run.

      Overriding here removes the ordering from the question: this runs immediately after LCL's
      own adjustment, and TyTitleBarDeviceHeight is a pure function of (pinned logical height or
      theme metric, PPI), so re-deriving is idempotent no matter what ran before it. }
    procedure DoAutoAdjustLayout(const AMode: TLayoutAdjustmentPolicy;
      const AXProportion, AYProportion: Double); override;
  public
    constructor Create(AOwner: TComponent); override;
    constructor CreateNew(AOwner: TComponent; Num: Integer = 0); override;
    destructor Destroy; override;
    procedure ApplyChromeTheme(AController: TTyCustomStyleController);
    { #314: see UpdateShowing. }
    procedure AdjustSize; override;
    procedure ApplyWindowEffects;   // (re)apply OS rounded corners + native shadow from the TyForm style
    { #452. Puts TransparentColor on the window (with AlphaBlend), or takes it off. Called when
      the window is made and whenever one of the four properties changes; nothing at design time,
      without a window, or embedded. True when the platform applied it (Windows). }
    function ApplyTransparentColor: Boolean;
    { #486. Whether the window can be resized by its edges now: Resizable, unless BorderStyle
      is one VCL draws without a sizing border (bsSingle, bsDialog, bsToolWindow). Maximizing
      is a separate question (CanMaximize): VCL's bsSingle keeps its maximize box.
      False while the form is in its own full screen (Windows, #575). }
    function ResizableInForce: Boolean;
    { #486. The buttons the window offers now: BorderIcons, less minimize and maximize for the
      border styles VCL draws without them (bsDialog, bsToolWindow, bsSizeToolWin). }
    function BorderIconsInForce: TBorderIcons;
    { Render the themed `form` background into ACanvas over ARect. Public so TTyFormSurface can paint
      the identical background onto its OWN (edge-reaching) canvas. Uses the form's controller (or the
      built-in default). }
    procedure RenderBackgroundTo(ACanvas: TCanvas; const ARect: TRect);
    { The themed part of RenderBackgroundTo, rendered into ABmp over its whole size (the same
      pixels RenderBackgroundTo composites onto a canvas). False, ABmp untouched, when there is
      no themed background -- RenderBackgroundTo then fills the LCL Color instead.
      ABmp holds AScale device pixels per layout pixel: it is drawn at that device scale, the
      layout size being ABmp's size divided by AScale (#83). }
    function PaintBackgroundInto(ABmp: TBGRABitmap; AScale: Integer = 1): Boolean;
    { Everything the background depends on besides the size: the controller, its model and theme
      version, this form's StyleOverride, StyleClasses and states, PPI and Color. The surface drops its cached
      background when this changes: a change here need not Invalidate it -- one made on the
      controller's Model directly bumps the version and tells no control at all. }
    function BackgroundCacheKey: string;
    { #807. The background is one opaque colour and has no frame: AColor. }
    function PlainBackground(out AColor: TColor): Boolean;
    { #301. The background over (0, 0, AWidth, AHeight) of ACanvas, rendered once and kept: a
      windowless control's repaint damages its parent, and re-rendering the whole background
      for every such repaint cost ~11 ms a paint on a 1200 x 800 gradient form. The kept
      bitmap is rendered again when the size or the canvas's device scale changes, when
      BackgroundCacheKey changes (a change made on the controller's Model directly tells no
      control), and after DropBackgroundCache / Invalidate; otherwise only the canvas's clip box
      is copied from it. A background with any translucent pixel is never kept: it is composited
      onto whatever the window holds, which a snapshot cannot reproduce, so it is rendered every
      time. Used by Paint and, through the form, by a TTyFormSurface: one cache per form. In the
      designer too (#562).
      A background of one colour (PlainBackground) is filled instead, and nothing kept (#807). }
    procedure PaintBackgroundCached(ACanvas: TCanvas; AWidth, AHeight: Integer);
    { Marks the kept background stale (a Surface's Invalidate calls this too). }
    procedure DropBackgroundCache;
    procedure Invalidate; override;
    { How many times PaintBackgroundCached has rendered (not copied) the background. }
    property BackgroundRenders: Integer read FBgRenders;
    { How many times RebuildBackdrop has built the photo snapshot (an image theme's backdrop). }
    property BackdropBuilds: Integer read FBackdropBuilds;
    { Public trigger for RebuildBackdrop, so the surface can keep the glass snapshot current from its
      own paint cycle (the form's own Paint no longer fires once the surface covers the client). }
    procedure EnsureBackdrop;
    { Window-shade toggle: collapse the window to just its title bar (saving the full height),
      or restore it. No-op without an associated title bar. Also driven by caption double-click
      when CaptionAction = tcaRollUp. }
    procedure ToggleRollUp;
    property RolledUp: Boolean read FRolledUp;
    { Whether a user gesture may maximize this window: Resizable, offered by BorderIcons, and
      not switched off on the bar -- the three conditions that put the maximize button on the
      title bar, so the button's presence, the title-bar double-click and the OS gestures
      (WS_MAXIMIZEBOX: Aero Snap to the top edge, Win+Up) always agree, as they do on a native
      window that has no maximize box. A window that is already maximized may always restore. }
    function CanMaximize: Boolean;
    { #314. Placed on another control (or into another window) at run time: a themed container,
      not a window -- see TyFormIsEmbedded. Derived from Parent / ParentWindow each time. }
    function IsEmbedded: Boolean;
    { #567. The window was deactivated and has not been activated since: the form, its title bars
      and their caption buttons resolve :inactive. An embedded form answers for the top-level
      TTyForm it sits in (False on a plain TForm). False for a form never activated -- a headless
      or offscreen one, the designer's (never at design time). }
    function WindowInactive: Boolean;
    { The fully-resolved chrome style this window is rendered from, and the only resolve of it:
      ActiveController's rule for GetStyleTypeKey, StyleClasses and CurrentStates, with
      StyleOverride merged on top. The background paint, the backdrop, the colours, the window
      effects, the frame model, ThemedBgColor and OwnBackground all read it. }
    function CurrentStyle: TTyStyleSet;
    { The controller the form resolves from: its own Controller; else, embedded, the one its
      parent chain gives (as for every Ty control on it); else TyDefaultController. Never nil.
      Controller itself stays nil for a form that has none. }
    function ActiveController: TTyCustomStyleController;
    function GetVersion: string;
    { True while TyDissolveFormSurface moves the Surface's controls onto the form and deletes the
      Surface (#302): what happens then is not the user placing a control beside the Surface or
      deleting it with its controls, so the design-time warnings for those stay quiet. }
    property MovingSurfaceControls: Boolean read FMovingSurfaceControls write FMovingSurfaceControls;
  published
    { Read-only library version (TyVersion); the design-time editor for this property opens
      the About dialog. }
    property Version: string read GetVersion;
    { The style controller that themes this whole window. Assigning it applies the theme
      (the same effect as calling ApplyChromeTheme) and propagates the controller to the
      title bar + caption buttons; a streamed value is applied in Loaded once the title bar
      exists. Leave it unset to use the built-in default theme (TyDefaultController) -- or, on
      a form embedded in another (#314), the controller its host gives its controls -- or wire
      it to the main window's controller so the whole app shares one theme. Whichever it is, a
      theme change made on it reaches the form by itself (#568). }
    property Controller: TTyCustomStyleController read FController write SetController;
    { Per-instance chrome override: a bare CSS declaration block merged over the resolved TyForm
      style for THIS window only — the same property every styled Ty control has, parsed by the
      same engine (var(--x) binds to the active theme and re-binds after a switch). Assigning it
      at runtime re-applies the whole chrome immediately, so e.g.
        Form.StyleOverride := 'window-shadow: false; border-radius: 0;'
      flips the native OS shadow/corners live, and 'background: #202030;' recolours the window.
      With or without a Controller: without one the form resolves from the default controller
      (#563). }
    property StyleOverride: string read FStyleOverride write SetStyleOverride;
    { The variant classes the form resolves with, as on every Ty control: 'x' selects the
      theme's `TyForm.x { }`. A TTyDialog appends `dialog` after them. }
    property StyleClass: string read FStyleClass write SetStyleClass;
    { #564. True (the default): the form's LCL Color is the theme's -- a solid background's
      colour, a gradient's centre colour, clDefault for a picture or no background -- follows
      every theme change and is not written to the form file; a Color read from a form file
      without ThemedColor = False (written by an older designer) is replaced when the form is
      loaded. False: Color is the application's, kept through theme changes and written.
      Setting Color (in code or the Object Inspector) to anything but clDefault sets it False;
      Color := clDefault or ThemedColor := True gives the theme's colour back at once, as
      ParentColor does for a control. What the form paints never depends on Color: it feeds the
      plain LCL controls with ParentColor. }
    property ThemedColor: Boolean read FColorThemed write SetThemedColor default True;
    property TitleBar: TTyCustomTitleBar read FTitleBar write SetTitleBar;
    { Designate the primary application menu bar. Non-mac: the bar stays visible and
      owns shortcut dispatch (IsShortcut forwards to its TMainMenu). Mac: the bar's
      TMainMenu is handed to the inherited Form.Menu (the global top-of-screen bar)
      and the in-window bar is hidden. Freeing the bar nils this (FreeNotification). }
    property MenuBar: TTyCustomMenuBar read FMenuBar write SetMenuBar;
    { Title-bar height. Unset, it follows the density axis (classic 32 / modern --control-height,
      applied by ApplyChromeTheme); an explicit value pins it. Streamed only when explicitly set
      (stored FTitleHeightExplicit) so a density-driven height is never baked into the .lfm.
      0 (or less) un-pins it: the height follows the theme again and is not stored (#565). }
    property TitleHeight: Integer read GetTitleHeight write SetTitleHeight stored FTitleHeightExplicit;
    { Whether the window can be edge-resized. Default True (the borderless window is
      resizable — the fix for the long-standing "no TTyForm could resize" bug). Setting
      False makes a fixed-size window AND disables maximize (a fixed window can't
      maximize): the title-bar max button is disabled and double-click-maximize is gated.
      Published so it persists in the .lfm; applied at runtime (chrome paths guard
      csDesigning). }
    property Resizable: Boolean read FResizable write SetResizable default True;
    { What a caption/title-bar double-click does: maximize (default), roll-up (window shade),
      or nothing. Persists in the .lfm. }
    property CaptionAction: TTyCaptionAction read FCaptionAction write FCaptionAction default tcaMaximize;
    { #486. The window is always borderless with its own chrome; BorderStyle says what that
      chrome offers, as VCL's border styles do:
        bsNone, bsSizeable  everything Resizable and BorderIcons allow (bsNone is what every
                            TTyForm streamed so far: nothing changes for them)
        bsSingle            not resizable by its edges; minimize and maximize as BorderIcons
                            say, as VCL keeps them
        bsDialog            not resizable, no minimize, no maximize
        bsToolWindow        as bsDialog
        bsSizeToolWin       resizable, no minimize, no maximize
      It overrides Resizable and BorderIcons without writing them: set back to bsNone, the form
      has what they say again. WindowState = wsMaximized maximizes whatever the style, as VCL's
      SetWindowState does (a Resizable False form, as before, does not maximize). The title bar
      keeps its height (it has no small-caption mode). }
    property BorderStyle: TFormBorderStyle read GetBorderStyleTy write SetBorderStyleTy default bsNone;
    { Standard border icons drive the caption buttons: biSystemMenu->close,
      biMinimize->minimize, biMaximize->maximize (only when Resizable). }
    property BorderIcons: TBorderIcons read GetBorderIconsTy write SetBorderIconsTy
      default [biSystemMenu, biMinimize, biMaximize];
    { #193: wsMaximized while the window is maximized, whether the system or the chrome engine
      did it; wsNormal set in code undoes the engine's maximize, which the system cannot.
      #314: always wsNormal on an embedded form -- another value set while it is embedded is
      ignored, one streamed from the .lfm is dropped when it is shown embedded.
      #575: wsFullScreen on Windows covers the whole monitor, taskbar included (LCL-Win32 itself
      only maximizes): square corners, no resize zone, no title-bar drag; wsNormal / wsMaximized
      bring back the window from before it, as do the restore button and the double-click. }
    property WindowState: TWindowState read GetWindowStateTy write SetWindowStateTy default wsNormal;
    { #452. VCL's colour key: every pixel of the window painted exactly TransparentColorValue
      (its RGB; a system colour is taken as it is now) is not drawn, and a click on it goes to
      whatever is behind. Paint that colour yourself -- the form's own, e.g. StyleOverride
      'background: #FF00FF', or a panel -- as with VCL; an antialiased edge blends with the
      colour and keeps a fringe. While it is on the window has no shadow and square corners.
      Windows only (a layered window); elsewhere it does nothing -- a shaped window there is
      TCustomForm.SetShape. Not shown at design time. }
    property TransparentColor: Boolean read FTransparentColor write SetTransparentColor
      default False;
    property TransparentColorValue: TColor read FTransparentColorValue
      write SetTransparentColorValue default clBlack;
    { LCL's whole-window opacity, as on TForm; on Windows it and TransparentColor share the one
      layered window, so these keep the colour key in place when they change. }
    property AlphaBlend: Boolean read GetAlphaBlendTy write SetAlphaBlendTy default False;
    property AlphaBlendValue: Byte read GetAlphaBlendValueTy write SetAlphaBlendValueTy
      default 255;
  end;

{ The title bar's height in LOGICAL px for the density AController is on: classic returns 32
  verbatim (byte-identical -- the token is not consulted), modern reads --titlebar-height.
  WHY a token of its own rather than --control-height, which is what the bar used to follow:
  a title bar HOSTS controls, so a bar exactly one control tall leaves a full-height child
  no room -- it meets both edges, and any top offset spills past the bottom. AController may
  be nil (falls back to the default controller). }
function TyTitleBarHeightFor(AController: TTyCustomStyleController): Integer;

{ Which edge(s) of AClient the point APt is on, for a resize zone AZone px wide. AClient is
  half-open like every LCL rect (Right / Bottom are one past the last pixel), and the zone is
  exactly AZone px on all four sides: [Left, Left+AZone) and [Right-AZone, Right), the same for
  top and bottom. The ONE zone predicate -- the form's WM_NCHITTEST mapper, the chrome engine and
  the children's passthrough (TyEdgePassthrough) all go through it, so a child can never let a
  pixel through that the form then calls client (#313: they used to disagree on the right and
  bottom, which were 5 px against 6). }
function TyHitTestBorder(const AClient: TRect; const APt: TPoint; AZone: Integer): TTyBorderHit;
{ Resize-gated edge hit-test: bhNone when not AResizable, else TyHitTestBorder. A pure
  function (no window handle) so the gating is unit-testable; the chrome engine routes its
  edge hits through this so a non-resizable form never starts a resize / shows a resize cursor. }
function TyResizeHitFor(AResizable: Boolean; const AClient: TRect; const APt: TPoint; AZone: Integer): TTyBorderHit;
{ Linux resize-gutter math (pure): insets AClient by AZone on each side when
  (ANeedsGutter and AResizable and not AMaximized) — so alClient children stop short of the
  form edge and the edge strip receives the mouse — else returns AClient unchanged. }
function TyResizeGutterRect(const AClient: TRect; AZone: Integer; AResizable, AMaximized, ANeedsGutter: Boolean): TRect;
{ #304. How wide the resize zone along a GTK / Qt form's window edges is, device px: AZone
  while the window resizes from its edges, 0 when it does not -- not resizable, maximized (by
  the engine or the system), rolled up to its title bar, or in the system's full screen. Pure. }
function TyResizeEdgeZone(AZone: Integer; AResizable, AMaximized, ARolledUp, AFullScreen: Boolean): Integer;
{ #314. The same for a form that may sit on another control: 0 while AEmbedded -- an embedded
  form's edges are its host's business, and it has no window edges of its own to resize from --
  else TyResizeEdgeZone. Pure. The zone ApplyResizeEdges asks the widgetset for. }
function TyFormEdgeZone(AZone: Integer; AResizable, AMaximized, ARolledUp, AFullScreen,
  AEmbedded: Boolean): Integer;
{ #314. Whether AForm is embedded: placed on another control (Parent) or into another window
  (ParentWindow, CreateParented) at run time. Then it is a themed container, not a window: no
  frame, no resize zone, no maximize / minimize / roll-up, no window effects, and a title bar on
  it never acts on the window it sits in. A form being designed is never embedded -- the
  designer hosts the form it edits in its own way, and the chrome leaves the design surface
  alone already. Derived from the form's state each time it is asked, never stored. }
function TyFormIsEmbedded(AForm: TCustomForm): Boolean;
{ #575. The widgetset is asked to show AForm with the LCL show command ACmd. A top-level TTyForm
  at run time takes over three of them (True): SW_SHOWFULLSCREEN, which LCL-Win32 turns into a
  maximize -- it covers its monitor itself; and, while in its own full screen, SW_SHOWNORMAL /
  SW_SHOWMAXIMIZED from TCustomForm's own WindowState setter (code holding it as a TForm,
  SetRestoredBounds) -- it leaves the full screen for that state. AShowAs is then the command to
  give the window instead, or -1 for none. False (AShowAs = ACmd) for everything else. Called by
  tyControls.Win32WS; False on every other widgetset. }
function TyFormShowWindow(AForm: TCustomForm; ACmd: Integer; out AShowAs: Integer): Boolean;

type
  { #575. TEST SEAM. While Active, the monitors the full screen and the chrome engine's maximize
    read (TyMonitorRectsAt) are these Count (1 or 2) rects instead of the system's, so a test can
    give a monitor a taskbar area, a new resolution, or a second monitor. Library code only reads
    it. }
  TTyTestMonitors = record
    Active: Boolean;
    Count: Integer;
    Bounds, WorkArea: array[0..1] of TRect;
  end;

var
  TyTestMonitors: TTyTestMonitors;

{ #575. The whole rect and the work area of the monitor ARect is on (the one it overlaps most,
  else the nearest), as the system answers them, or as TyTestMonitors does while it is Active. }
procedure TyMonitorRectsAt(const ARect: TRect; out ABounds, AWorkArea: TRect);

type
  { What a resize zone AZone px wide, kept as TySetResizeEdges answered, means for the form. }
  TTyEdgeZoneEffect = record
    Gutter: Boolean;        // the form insets its children's alignment rect itself (ezmNone)
    ClientInset: Integer;   // the widgetset insets the client by this much (ezmOutsideClient)
    ByWidgetset: Boolean;   // the widgetset keeps the edges: the client's own mouse never resizes
  end;

{ #304. Pure: the effect of a zone of AZone px (0 = none wanted now) kept in AMode. }
function TyEdgeZoneEffect(AZone: Integer; AMode: TTyEdgeZoneMode): TTyEdgeZoneEffect;
{ The window edges a border hit names: one for a side, two for a corner, none for bhNone. }
function TyBorderHitEdges(AHit: TTyBorderHit): TTyWindowEdges;
{ Where a window started at AStart lands when the pointer has moved (ADX, ADY) since it grabbed
  the AHit edge: that edge follows the pointer, the opposite one stays, and the window keeps at
  least AMinWidth x AMinHeight by stopping the edge being dragged. Pure; the chrome engine's own
  edge resize (GTK / Qt) sets the bounds it returns. }
function TyEdgeResizeBounds(const AStart: TRect; AHit: TTyBorderHit; ADX, ADY,
  AMinWidth, AMinHeight: Integer): TRect;

{ Win32's answer to the same problem the gutter solves on GTK/Qt. Wherever the WM_NCCALCSIZE gives
  the client the WHOLE window rect (#313: Windows 10 and older by default; window-shadow: false
  everywhere), a child window covering the window's outer zone takes the mouse before the form is
  ever hit-tested, and the edge cannot be dragged. Insetting the children instead would leave a
  visible band of form background around them, so every child window keeps its size and reports
  HTTRANSPARENT in the zone, handing the point down to the form (tyControls.Win32WS, EdgeWndProc).

  ASurface is the FORM's window rect; True = "in the zone: not mine, ask the window underneath".
  ASurface and APt are in the SAME space (the caller uses screen coords, because that is what
  WM_NCHITTEST's lParam carries).

  A window narrower than two zones is entirely zone. That is deliberate and matches the OS: a
  window shrunk to the sizing frame is all sizing frame. }
function TyEdgePassthrough(const ASurface: TRect; const APt: TPoint;
  AZone: Integer; AEnabled: Boolean): Boolean;
{ Which caption buttons a form's chrome shows, from the standard BorderIcons plus the
  Resizable flag: close<=biSystemMenu, minimize<=biMinimize, maximize<=(biMaximize and
  AResizable) — a fixed-size window shows no maximize. Pure (no window handle) so it is
  unit-tested directly. }
function TyResolveCaptionButtons(ABorderIcons: TBorderIcons; AResizable: Boolean): TTyCaptionButtonFlags;
{ #314. The buttons the window offers its title bar: TyResolveCaptionButtons for a window; for an
  embedded form only the close button (when BorderIcons offers it), since it has no window to
  minimize or maximize. Pure. }
function TyOfferedCaptionButtons(ABorderIcons: TBorderIcons;
  AResizable, AEmbedded: Boolean): TTyCaptionButtonFlags;

{ The whole horizontal layout of a title bar, in one pure function -- see TTyCaptionLayout for
  why it is one. Widths are device px; ALeadPadPx is the caption's pad at the reading start.

  ARightToLeft MIRRORS the finished layout about the bar's vertical centre, so the cluster moves
  to the leading edge AND reverses: Close takes the window corner, then Maximize, then Minimize.
  Read in the direction the window reads, the sequence is still minimize / maximize / close --
  unchanged. That is what Windows does for a right-to-left window (it mirrors the entire
  non-client area via WS_EX_LAYOUTRTL), and a cluster that slid across as a block without
  reversing would put Minimize in the corner and Close in the middle, an order no platform has.

  Done as a REFLECTION of the left-to-right result rather than as a reverse packing loop, for
  the reason TyStatusPanelRects records: a reflection preserves the margins, the gaps and the
  flush-to-the-edge property for free, and those are exactly what a hand-written reverse loop
  loses to an off-by-one. }
function TyCaptionLayoutFor(AShowMin, AShowMax, AShowClose: Boolean;
  ABarWidth, ABarHeight, AButtonWidthPx, AMarginXPx, AMarginYPx, AGapPx,
  ALeadPadPx: Integer; ARightToLeft: Boolean = False): TTyCaptionLayout;
{ #9. The same layout with an icon slot at the reading start: AIconPx (device px, clamped to the
  bar height, square, centred vertically) sits ALeadPadPx in, and the content zone starts
  AIconGapPx after it. AIconPx = 0 is exactly TyCaptionLayoutFor -- which is how that function
  is implemented, so the two cannot drift. A separate name rather than two more parameters on
  TyCaptionLayoutFor: adding parameters changes a public signature, defaults or not. }
function TyTitleBarLayoutFor(AShowMin, AShowMax, AShowClose: Boolean;
  ABarWidth, ABarHeight, AButtonWidthPx, AMarginXPx, AMarginYPx, AGapPx,
  ALeadPadPx, AIconPx, AIconGapPx: Integer; ARightToLeft: Boolean): TTyCaptionLayout;

{ #9. The title bar's default window menu, after the Windows system menu. ACanMinimize /
  ACanMaximize / ACanClose say whether the window has that caption button (its switch AND the
  window offering it). Restore, Minimize and Maximize are dropped when the window can neither
  minimize nor maximize -- as Windows drops them for a window with neither box -- except while
  it is maximized: a maximized window can always be restored, here as on the button. Restore is
  enabled only while maximized, Maximize only while not. Pure, so the rules are tested directly. }
function TyWindowMenuStateFor(ACanMinimize, ACanMaximize, ACanClose,
  AMaximized: Boolean): TTyWindowMenuState;
{ #9. Alt+Space -- with no other modifier -- the key that opens a window's menu. }
function TyIsWindowMenuKey(AKey: Word; AShift: TShiftState): Boolean;
{ The same layout with a slot for the SYSTEM's caption buttons at the reading start (the macOS
  traffic lights; macOS frame spec 2026-10-14). The group, ASystemWidthPx x ASystemHeightPx,
  sits one margin in and is centred vertically; the content zone starts one margin after it,
  then the usual lead pad. The margin is AMarginXPx (--caption-button-margin, the one the bar's
  own cluster uses) but never less than ASystemInsetPx, the inset the system's own title bar
  gives the group: the built-in themes keep that margin at 0, which suits square buttons and
  would put round ones against the window edge.
  ASystemWidthPx = 0 is exactly TyCaptionLayoutFor. A separate name rather than three more
  parameters on TyCaptionLayoutFor: adding parameters changes a public signature, defaults or
  not. It came from the 3.0 line, which has no icon slot; here it is TySystemTitleBarLayoutFor
  without the icon. }
function TySystemCaptionLayoutFor(AShowMin, AShowMax, AShowClose: Boolean;
  ABarWidth, ABarHeight, AButtonWidthPx, AMarginXPx, AMarginYPx, AGapPx,
  ALeadPadPx, ASystemWidthPx, ASystemHeightPx, ASystemInsetPx: Integer;
  ARightToLeft: Boolean): TTyCaptionLayout;

{ The whole title-bar layout: the system's button slot, the icon and the caption buttons, in
  reading order slot - lead pad - icon - gap - content. Every other layout function above is
  this one with part of it switched off, so none of them can drift from the bar. }
function TySystemTitleBarLayoutFor(AShowMin, AShowMax, AShowClose: Boolean;
  ABarWidth, ABarHeight, AButtonWidthPx, AMarginXPx, AMarginYPx, AGapPx,
  ALeadPadPx, AIconPx, AIconGapPx, ASystemWidthPx, ASystemHeightPx, ASystemInsetPx: Integer;
  ARightToLeft: Boolean): TTyCaptionLayout;

const
  { Win32 WM_NCHITTEST result codes, declared platform-neutrally so TyNcHitTest (a pure
    function compiled on EVERY widgetset for headless testing) needn't pull in the Windows
    unit. Values are the canonical winuser.h codes — identical to Windows.HTLEFT.., so on
    Win32 returning these is byte-for-byte the native protocol. See B1 spike note below. }
  TyHTCLIENT      = 1;
  TyHTCAPTION     = 2;
  TyHTLEFT        = 10;
  TyHTRIGHT       = 11;
  TyHTTOP         = 12;
  TyHTTOPLEFT     = 13;
  TyHTTOPRIGHT    = 14;
  TyHTBOTTOM      = 15;
  TyHTBOTTOMLEFT  = 16;
  TyHTBOTTOMRIGHT = 17;
  { Codes we never WANT but must recognise to reject: DefWindowProc derives a caption band
    (and the system-menu / min / max / close hot-spots inside it) from the window STYLES, so a
    custom-frame window that carries WS_CAPTION purely to get Aero Snap (see ApplyThickFrame in
    tyControls.Win32WS) is told its top strip is a caption it does not actually own. Clicking
    such a phantom hot-spot would minimize / maximize / close the window. TyResolveNcHit drops
    every code outside the TyHTLEFT..TyHTBOTTOMRIGHT sizing-frame range for exactly this reason. }
  TyHTSYSMENU     = 3;
  TyHTMINBUTTON   = 8;
  TyHTMAXBUTTON   = 9;
  TyHTCLOSE       = 20;

{ Pure Windows NC hit-test mapper (no window handle -> headless-testable on any platform).
  APt is in WINDOW-relative coords. Within AZone of an edge -> the matching HT* edge/corner
  code; y < ACaptionH and NOT on a resize edge -> TyHTCAPTION (the title-bar drag band); else
  TyHTCLIENT. When not AResizable, no edge code is ever returned (TyHTCAPTION/TyHTCLIENT only),
  so a fixed window keeps its drag band but cannot be resized. A resize edge WINS over the
  caption band (the top border stays grabbable on a captioned window). The Win32 WM_NCHITTEST
  bridge feeds its window-relative cursor point straight through this. }
function TyNcHitTest(const AWinRect: TRect; const APt: TPoint;
  AZone, ACaptionH: Integer; AResizable: Boolean): Integer;
{ Compose the OS's own WM_NCHITTEST answer with the mapper above — the whole hit-test policy of
  the borderless window in one pure function (ADefHit is what DefWindowProc returned).
  DefWindowProc is authoritative for ONE thing only: the real sizing frame it still owns
  (left/right/bottom + corners survive the top-only WM_NCCALCSIZE), because only it knows where
  that frame sits — it reaches into the invisible outer resize margin, which a mapper working
  from the window rect cannot see. Every other answer is ours: HTCLIENT (the whole custom-drawn
  window) and the phantom caption/sysmenu/min/max/close band DefWindowProc infers from
  WS_CAPTION. A MAXIMIZED window drops the frame codes too and hit-tests as caption/client only:
  it has no sizing border, and reporting the title band as HTCAPTION is precisely what makes the
  OS run its "drag a maximized window -> restore it under the cursor and keep dragging" loop. }
function TyResolveNcHit(ADefHit: Integer; const AWinRect: TRect; const APt: TPoint;
  AZone, ACaptionH: Integer; AResizable, AMaximized: Boolean): Integer;
function TyResizeCursor(AHit: TTyBorderHit): TCursor;
function TyMaximizedBounds(const AWorkArea: TRect): TRect;
{ Where a maximized window lands when the pointer tears it loose by its title bar. AMaxBounds is
  its current (maximized) rect, ANormalBounds the size to go back to, ACursor the pointer in
  screen coords. The restored window keeps ANormalBounds' SIZE and is placed so the pointer holds
  the same PROPORTIONAL spot along the title bar (grab a maximized window at 20% of its width and
  the restored one hangs 20% in from its left edge) at the same vertical offset — the native
  Windows/GNOME/KDE behaviour. A degenerate saved size falls back to half the maximized one so the
  window can never restore to nothing. Pure (no handle) -> unit-tested. }
function TyRestoreDragBounds(const AMaxBounds, ANormalBounds: TRect; const ACursor: TPoint): TRect;
function TyRescaleChromeMetric(AValue, AFromPPI, AToPPI: Integer): Integer;
{ a6256. The title bar's height in DEVICE px at APPI. Unlike TyRescaleChromeMetric above --
  which converts a value BETWEEN two PPIs and therefore accumulates when it is fed its own
  output -- this DERIVES the height from PPI-independent inputs, so it is idempotent and a
  monitor round trip is exact. Exported so the contract can be pinned directly; see
  TTitleBarDpiTest in tests/test.form.pas. }
function TyTitleBarDeviceHeight(AForm: TCustomForm; ABar: TTyCustomTitleBar; APPI: Integer): Integer;
{ Shows the image-list messages queued for TTyForms in the designer (tyControls.ImageDraw's
  TyImageListWarningProc, as this unit installs it) now instead of when the application is next
  idle. For the tests. }
procedure TyFlushImageListWarnings;

var
  { #562. True (the default): a TTyForm in the designer paints its themed background -- solid,
    gradient, image, border, StyleOverride -- as it does at run time, around its windowed
    controls (their bounds are cut out of the paint first). False: the designer shows the form's
    plain LCL Color there, as before 4.0; for a designer that misbehaves, set it from a design-time
    package's initialization without waiting for a release. Run time is not affected. }
  TyFormDesignBackground: Boolean = True;

implementation

uses
  LCLIntf,                // ExcludeClipRect: the design-time paint (#562)
  tyControls.Transitions, // TyFormOpacitySetter: the fade keeps a TTyForm's colour key (#452)
  tyControls.ImageDraw,   // TyImageListWarningProc: a TTyForm's design-time message about Images
  tyControls.TabStrip,   // the tab strip's context hit test
  tyControls.StyleModel   // ResolveOverride + TyMergeStyleSet: the ONE StyleOverride parse/merge
  {$IFDEF LCLCOCOA}, CocoaAll{$ENDIF}
  {$IFDEF LCLWin32}, tyControls.Win32WS{$ENDIF}   // TyWin32LeaveZoomHidden: a hidden window's maximize (#575)
  {$IFDEF WINDOWS}, strings{$ENDIF}   // StrComp(PAnsiChar) for the WM_SETTINGCHANGE area check
  ;

type
  TTyTabStripContextAccess = class(TTyCustomTabStrip);

{$IFDEF WINDOWS}
{ ============================================================================
  B1 SPIKE — how TTyForm intercepts WM_NCCALCSIZE / WM_NCHITTEST on LCL-Win32
  ----------------------------------------------------------------------------
  MECHANISM CHOSEN: subclass the HWND via SetWindowLongPtr(Handle, GWLP_WNDPROC, ..)
  after the handle exists, chaining the saved LCL window proc through CallWindowProc.
  Overriding TTyForm.WndProc does NOT work for either message — confirmed by reading
  C:\lazarus\lcl\interfaces\win32\win32callback.inc:

   - Every message enters WindowProc -> TWindowProcHelper.DoWindowProc, which inits
     WinProcess:=True, may DeliverMessage to the LCL control, then — unless the message
     is in a small "respect the LCL result" allow-list (keys / erasebkgnd / setcursor /
     IME / syscommand) — OVERWRITES the result with CallDefaultWindowProc while WinProcess
     stays True (line ~2679-2689).
   - WM_NCHITTEST (line ~2358) does SetLMessageAndParams(LM_NCHITTEST) but leaves
     WinProcess=True and is NOT in the allow-list -> a WndProc override's Result is
     discarded and DefWindowProc's value is returned. Override is futile.
   - WM_NCCALCSIZE is absent from DoWindowProc's case entirely -> PLMsg^.Msg stays
     LM_NULL, it is never delivered to the control (guard at line ~2620), and
     CallDefaultWindowProc returns. The LCL WndProc never even sees it.

  So we must sit IN FRONT of the LCL proc. Because pulling the Windows unit into THIS unit's
  global namespace shadows Types.Rect/Point + Classes.RegisterClass (which the rest of
  Form.pas relies on), the subclass machinery lives in a dedicated {$IFDEF WINDOWS} helper
  unit (tyControls.Win32WS) — the same isolation pattern as tyControls.WindowEffects /
  QtWS / Gtk2WS / Gtk3WS. That helper handles WM_NCCALCSIZE (collapse the non-client area so the client
  fills the whole window while the WS_THICKFRAME sizing border stays hit-testable) +
  WM_NCHITTEST (return TyNcHitTest, the pure mapper that stays HERE next to TyHitTestBorder),
  and chains CallWindowProc(savedProc, ..) for everything else. WS_THICKFRAME — stripped from
  a bsNone form — is re-asserted after the handle exists (DoShow / on Resizable change). The
  install is idempotent + per-handle; the original proc is restored on WM_NCDESTROY. This is
  the standard Chrome/VS Code/WinUI custom-frame route, and mirrors the existing "LCL-Win32
  swallows WM_SETTINGCHANGE in its callback" lesson. ApplyResizeStrategy (below) drives it.
  ============================================================================ }
{$ENDIF}

{$I tyControls.Form.Helpers.inc}

{$I tyControls.Form.CaptionButton.inc}

{$I tyControls.Form.TitleBar.inc}

{$I tyControls.Form.Engine.inc}

{$I tyControls.Form.Form.inc}

type
  { The image-list messages for TTyForms in the designer, shown through ShowDesignWarning once
    the application is idle: the hook runs from a Loaded, in the middle of the form's read, and
    the message is modal. A form freed before then is forgotten (FreeNotification). }
  TTyFormImageListWarnings = class(TComponent)
  private
    FTexts: TStringList;   // Objects = the form
    FQueued: Boolean;
    procedure Flush(Data: PtrInt);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Add(AForm: TTyForm; const AText: string);
  end;

var
  GFormImageListWarnings: TTyFormImageListWarnings = nil;
  { The handler this unit's replaced: it gets every root that is not a TTyForm in the designer. }
  GPrevImageListHook: TTyImageListWarningProc = nil;

{$I tyControls.Form.Warnings.inc}

initialization
  TyFormOpacitySetter := @TyFormSetOpacity;   // #452 (review): the fade keeps the colour key
  { A TTyForm in the designer says what to do about an Images reference of the wrong class in
    its own words; any other root goes on to whoever was there before (the design-time package
    installs one for those). Run time: tyControls.ImageDraw never calls it. }
  GPrevImageListHook := TyImageListWarningProc;
  TyImageListWarningProc := @FormImageListWarning;
  { Register for streaming so a TTyTitleBar dropped on a form persists/loads from
    the .lfm at RUNTIME. A form's own published fields resolve their class via RTTI,
    but an associated title bar may be an unnamed/owner-only object — without this,
    loading such an .lfm raises EClassNotFound: Class "TTyTitleBar" not found. }
  RegisterClass(TTyTitleBar);
  { Same streaming lesson for the associated menu bar (TTyForm.MenuBar): register it
    so an .lfm referencing it loads without EClassNotFound. }
  RegisterClass(TTyMenuBar);

finalization
  if TyImageListWarningProc = @FormImageListWarning then
    TyImageListWarningProc := GPrevImageListHook;
  FreeAndNil(GFormImageListWarnings);

end.
