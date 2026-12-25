unit tyControls.PlatformWS;
{$mode objfpc}{$H+}

{ Widgetset-NEUTRAL platform facade.

  A control that has to do something platform-specific asks THIS unit, never a widgetset helper
  directly. Every function here dispatches, with conditional compilation, to the one widgetset
  helper that implements it (tyControls.Win32WS / .QtWS / .Gtk2WS / .Gtk3WS / .CocoaWS); on every other
  build the branch folds away and the call is inert. So all the {$IFDEF LCL...} lives in exactly
  ONE place -- here -- and control code stays free of widgetset names, and each widgetset unit
  carries only its own real code (no empty cross-platform stubs).

  Historical note: the library used to ask "is this Qt-on-Wayland?" through TyQtIsWayland, whose
  non-Qt answer was a hard-coded False. That was true while Linux meant Qt or GTK2; it broke when
  GTK3 -- a first-class Wayland backend -- became the LCL's default Linux widgetset. The question
  belongs here, phrased about the machine, not a widgetset. }

interface

uses
  Classes, Controls, Forms, Graphics, BGRABitmap, BGRABitmapTypes, Types, LCLType, tyControls.Types;

{ ---- platform facts ---------------------------------------------------------------------- }

{ True when the session is a Wayland one. The compositor positions top-level windows. }
function TyIsWayland: Boolean;

{ True for an LCL-GTK3 build. }
function TyIsGtk3: Boolean;

{ True only on a GTK3 build running under Wayland -- the exact gate for the GTK3/Wayland-specific
  inline behaviour a couple of popup controls still need (focus the list, re-map on a hover switch)
  that is NOT a widgetset call and so can't hide behind one. }
function TyIsGtk3Wayland: Boolean;

{ True on widgetsets whose open popup takes a pointer grab (Qt, GTK): a menu bar then never receives
  MouseMove while a dropdown is open, so it must poll the global cursor to switch tops on hover.
  False on Win32, where ordinary MouseMove still reaches the bar. }
function TyPopupGrabsPointer: Boolean;

{ #690. Move the windows of AControls, all with the same parent, to the bounds the LCL has worked
  out for them, in one go: on Windows that costs about half of what moving them one by one does.
  Only a head start: the LCL still sends each control its bounds, and finds most of them there.
  Elsewhere it does nothing. }
procedure TyMoveWindowsTogether(const AControls: array of TWinControl);

{ #691. Whether the user is changing a size by hand just now, so that the size there is now is
  one of many and gone with the next frame: a window's edge is dragged (Windows, for any window
  of this thread; elsewhere the widgetsets do not say, and it is False), or a control that drags
  sizes itself says so. For work that may be done roughly meanwhile, and well once it is over.
  Asking costs a system call: ask before such work, not at every paint. }
function TySizingByHand: Boolean;
{ For a control that lets the user drag a size (a splitter): from here to the matching End. }
procedure TySizingByHandBegin;
procedure TySizingByHandEnd;

{ True on widgetsets that resolve the LCL system colours (clWindow / clWindowText / clHighlight)
  from the LIVE desktop palette, which makes reading them a legitimate appearance probe.

  Qt5/Qt6 map them onto QPalette and drop their cache on the application palette change, so they
  track a Plasma colour-scheme switch. GTK2 does read the real GTK style -- but only once, when
  the widgetset is constructed; the 'style-set' callbacks that would refresh it are compiled only
  under EventTrace, so the values freeze at startup. GTK3 leaves several entries hardcoded and
  says so itself ("SOME SYSCOLORS ARE STILL HARDCODED"). Win32 and Cocoa have authoritative
  probes of their own and never need this. So: Qt only. }
function TySysColorsTrackDesktop: Boolean;

{ The LCL's system colours for a window, the text on it and the selection, each opaque --
  on any widgetset; TySysColorsTrackDesktop says whether they are the desktop's. Where they are,
  this unit hands them to the theme engine: it puts the LCL's answer in tyControls.SystemTheme's
  TyHostPaletteProbe, which that unit, having nothing of the LCL in it, cannot read itself (#227). }
procedure TyLclSystemPalette(out AWindow, AWindowText, AHighlight: TTyColor);

{ #657. Whether the user wants animations, as the system has it: on Windows "Show animations in
  Windows" (SPI_GETCLIENTAREAANIMATION; a remote desktop client switches this very setting, so a
  remote session needs no question of its own), on GTK the gtk-enable-animations setting, on
  macOS "Reduce motion" turned round. True where the platform is not asked -- Qt off Windows --
  and where it cannot tell. It asks every time: the controls ask their controller
  (TTyCustomStyleController.AnimationsOn), which keeps the answer for a while. }
function TySystemWantsAnimations: Boolean;

var
  { EXPERIMENT, default OFF. On a GTK3 build, opt a borderless popup into the native GTK_WINDOW_POPUP
    path via csNoFocus (see the long note kept with TyPreparePopupWindow's history). Inert off GTK3. }
  TyGtk3PopupWindows: Boolean = False;

{ Call from a borderless popup window's constructor, before its handle exists. Applies
  TyGtk3PopupWindows. No-op off GTK3, and a no-op when the switch is off. }
procedure TyPreparePopupWindow(AForm: TCustomForm);

{ ---- window move / non-client resize ----------------------------------------------------- }

{ Hand a borderless window's title-bar drag to the window manager (Win32 Aero-snap, Qt
  startSystemMove, GTK begin_move_drag) instead of writing Left/Top per mouse-move. Returns True
  when the system move started -- then the caller must NOT do its own repositioning.

  AIncludeBlocking=False excludes Win32's caption move (WM_NCLBUTTONDOWN), which is a BLOCKING modal
  loop that would swallow a double-click's second press: on the mouse-DOWN a caller wants only the
  NON-blocking WM handoffs (Qt/GTK) and defers Win32's to the drag-threshold path. Cocoa's
  performWindowDrag is modal too, so it is excluded with Win32's when AIncludeBlocking is False. }
function TyStartSystemMove(AForm: TCustomForm; AIncludeBlocking: Boolean = True): Boolean;

{ Run the window manager's maximize/restore command for a supported Win32 form. }
function TyToggleNativeMaximize(AForm: TCustomForm; ARestoreOnly: Boolean = False): Boolean;

{ Reposition a form during a MANUAL title-bar drag -- the non-WM path taken off Win32 (Cocoa/Qt5,
  and a modal GTK2 dialog whose WM refuses to interactively move it). Repositions immediately on
  every widgetset EXCEPT GTK2, where the moves are rate-limited: a modal dialog moves via a per-move
  gtk_window_move and an animating compositor eases each one, so one commit per mouse-move would crawl.
  Call TyDragMoveFlush at drag end to land the final (possibly deferred) position; it is a no-op off
  GTK2. Keeps the widgetset conditional here in the facade instead of in the chrome engine. }
procedure TyDragMoveForm(AForm: TCustomForm; ALeft, ATop: Integer);
procedure TyDragMoveFlush(AForm: TCustomForm);

{ Win32 non-client frame of a borderless self-drawn form (Aero snap / edge resize): AModel,
  ACaption and AZoneInClient are what TyNcFrameFor (tyControls.WindowEffects) chose for it.
  No-op off Win32. }
procedure TyNcApplyResize(AForm: TCustomForm; AResizable: Boolean;
  ABorderZone, ACaptionHeight: Integer; AMaximized, AAllowMaximize: Boolean;
  AModel: TTyNcFrameModel; ACaption, AZoneInClient: Boolean);
procedure TyNcBeginTopResize(AForm: TCustomForm);
procedure TyRegisterCustomControlWidgetset(AClass: TComponentClass);
{ TTyForm's widgetset class handles the visible size on Win32 (#313) and keeps
  modal forms movable on GTK3/Wayland. }
procedure TyRegisterFormWidgetset(AClass: TComponentClass);
{ Before mapping a form, give its widgetset a chance to prepare a modal handle. }
procedure TyPrepareModalWindow(AForm: TCustomForm); inline;
{ #313. The part of AForm's window left of and above its visible rect: Left / Top are window
  coordinates, Width / Height the visible size. (0, 0) on every widgetset but Win32, and there for
  every frame model but top-only. }
function TyFormInvisibleLeftTop(AForm: TCustomForm): TPoint;
{ #314. AForm sits on another control: its window gets no frame, caption or NC subclass of its
  own -- what TyNcApplyResize gave it comes off. No-op off Win32 (GTK / Qt: the form asks for no
  resize zone, see TyFormEdgeZone). }
procedure TyNcApplyEmbedded(AForm: TCustomForm);
{ #314. An embedded form's window shown minimized or maximized anyway (WindowState set through a
  TCustomForm reference) is shown normal again. Win32, where the LCL makes such a child an iconic
  MDI-style box or fills its parent with it; no-op elsewhere. }
procedure TyRestoreEmbeddedWindow(AForm: TCustomForm);
{ #314. Whether AForm's window is a child window, as an embedded form's must be. False only for a
  window that is not -- on Win32 a top-level window re-parented by ParentWindow after it was made
  (the LCL only calls SetParent on it); True without a window, and on every other widgetset, which
  has no such half state to report. }
function TyEmbeddedWindowIsChild(AForm: TCustomForm): Boolean;

{ #304. Give a borderless top-level form a resize zone AZone px wide along its window's edges,
  where neither GTK nor Qt draws a frame to hold them. The widgetset shows the resize cursor
  there and resizes the window on a left press. GTK2 and Qt call AOnMouse for the hit test
  (emHover) and for a resize driven by the form (emPress / emDrag / emRelease).
  AZone <= 0 takes the zone away.
  The answer says where the zone is (TTyEdgeZoneMode) -- for AZone <= 0, where it would be:
  - GTK2, ezmOutsideClient: a ring outside the client, the way a native frame is. The client
    widget is inset by AZone on every side, the ring is filled with the form's Color, and a press
    is handed to the window manager (gtk_window_begin_resize_drag; a modal dialog resizes
    itself).
  - Qt5 / Qt6, ezmOverClient: the window's outer AZone px over its children, the client being the
    whole window as on Windows. An application event filter takes the pointer in the zone before
    the child under it sees it. Not an inset client: LCL-Qt reads a form's size back from its
    client rect (GetWindowSize), so an inset client is taken for a smaller window on the next move
    the window manager reports -- measured, one title-bar drag shrank 520 x 360 to 460 x 300.
  - GTK3 uses ezmOverClient. Input-only windows sit over the children and hand a press
    directly to GDK for an interactive resize (a modal dialog resizes itself, as on GTK2).
  - Win32, Cocoa, and a form that is not its own top-level window: ezmNone, and the caller
    keeps the edges some other way. }
function TySetResizeEdges(AForm: TCustomForm; AZone: Integer;
  AOnMouse: TTyEdgeMouseEvent): TTyEdgeZoneMode;

{ #325. Whether a left press in a borderless form's resize zone is the form's own resize (the
  chrome engine through AOnMouse: emPress / emDrag / emRelease) rather than the window manager's
  -- a form in AFormState. A modal form's is: a window manager that manages dialogs may refuse to
  move or resize one interactively. GTK2 and GTK3 hand every other press to the window manager. }
function TyEdgePressResizesInForm(AFormState: TFormState): Boolean;

{ #325. The minimum size a window manager is told for a borderless form's window, from the frame
  the form asks for (TTyForm.WindowFrame: Constraints.MinWidth / MinHeight, and no narrower than
  its title bar's content). False when the frame asks for none: the hint is then taken off. On
  GTK3 the window is the form's Width x Height, so the size is the frame's as it is. }
function TyWindowMinSizeHint(const AFrame: TTyWindowFrame; out ASize: TSize): Boolean;

type
  { One pointer event in a ezmOverClient zone, and what the zone does with it. }
  TTyEdgePointer = (epMove, epPress, epDoubleClick, epRelease);
  TTyEdgeAction = (
    eaPass,      // not the zone's: the child under the pointer gets it, the zone's cursor goes
    eaHover,     // the zone's: show the resize cursor, the child does not see it
    eaPress,     // a left press in the zone: the resize begins
    eaDrag,      // the resize goes on
    eaRelease,   // the resize ends
    eaSwallow);  // the zone's, and nothing to do: the child must not see it either

{ #304. What an ezmOverClient zone does with a pointer event (Qt). AInZone: the pointer is on a
  window edge the form resizes; AButtonsDown: any button is held; AResizing: a resize the zone
  began is under way. The zone takes only a pointer with no button down and a press that starts
  in it: a drag that began in a child (a selection, a scroll bar, a splitter) and crosses the edge
  stays the child's. Pure, so the rule is tested where Qt is not. }
function TyEdgeZoneAction(AEvent: TTyEdgePointer; ALeftButton, AButtonsDown, AResizing,
  AInZone: Boolean): TTyEdgeAction;

{ ---- popups (Qt::Popup / Wayland xdg_popup) ---------------------------------------------- }

{ A square surface is the fallback on backends with neither window masks nor popup alpha. }
function TyPopupNeedsSquareSurface: Boolean;
{ Prepare the canvas of a popup that paints its own outline, including any pointer. }
procedure TyBeginPopupPaint(AForm: TCustomForm);
{ True if the host should skip SetWindowRgn. ARadius is in client pixels. }
function TyApplyPopupCorners(AForm: TCustomForm; ARadius: Integer): Boolean;

{ Hand off the menu-bar press or position a context menu before Show. }
procedure TyPrepareMenuPopup(APopup: TCustomForm; AOwner: TComponent;
  const APoint: TPoint; ARightToLeft: Boolean);
{ Re-type AForm as a native popup so it maps app-positioned and grabs like a menu (Qt only). }
procedure TyPreparePopupNative(AForm: TCustomForm);
{ GTK3/Wayland: anchor APopup under AAnchor (drop below). No-op elsewhere. }
procedure TyAnchorPopupBelow(APopup: TCustomForm; AAnchor: TControl);
{ GTK3/Wayland: anchor APopup to AParent's window at ARect (in AParent client coords), AMode picks
  drop-below vs fly-out-to-a-side. No-op elsewhere. }
procedure TyAnchorPopupRect(APopup, AParent: TCustomForm; const ARect: TRect;
  AMode: TTyPopupAnchorMode);
{ GTK3/Wayland: seat-grab APopup and dismiss (AOnDismiss) on an outside click; AGroupId keeps a
  menu cascade's sibling levels "inside"; ASeatGrab / AExcludeCtl -- see the GTK3 helper. }
procedure TyGrabPopup(APopup: TCustomForm; AOnDismiss: TNotifyEvent; AGroupId: Pointer = nil;
  ASeatGrab: Boolean = True; AExcludeCtl: TWinControl = nil);
{ GTK3/Wayland: drop the grab a popup left behind (on hide). No-op elsewhere. }
procedure TyReleasePopupGrab(APopup: TCustomForm);
{ Qt: mask a frameless popup (and its scroll-area viewport + content) to a rounded region; and the
  clear. No-op elsewhere (Win32/GTK use SetWindowRgn on the top-level directly). }
procedure TyMaskPopupWindow(AForm: TCustomForm; AContentCtl: TWinControl; ARgn: HRGN);
procedure TyClearPopupWindowMask(AForm: TCustomForm; AContentCtl: TWinControl);
{ Cocoa has no window-region API in LCL. Enable per-pixel window transparency after the
  handle is created, then clear the live view canvas before painting the masked popup. }
function TyEnablePopupTransparency(AForm: TCustomForm): Boolean;
procedure TyClearPopupCanvas(ACanvas: TCanvas; const ARect: TRect);
{ Win32: toggle WS_EX_NOACTIVATE on AForm's window, which keeps a click on it from activating it.
  It does not keep Show from activating it: show a passive popup with TyShowPopupNoActivate or
  TyShowPassive. No-op elsewhere. Call before showing it. }
procedure TySetPopupNoActivate(AForm: TCustomForm; ANoActivate: Boolean);
{ #178: show AForm -- a balloon hint, a toast -- without taking the keyboard focus. It is shown
  passive where the platform can (WS_EX_NOACTIVATE), and where the show took the focus anyway the
  form and the control that had it get it back, so typing goes on where it was. ABringToFront
  raises it first. On Win32 the window is never activated, not even for a moment (#615), also
  with a control in it that can take the focus (#720), and comes to the front of the z-order
  only with ABringToFront; elsewhere showing it raises it. A click on it does not activate it on
  Win32 either, until TySetPopupNoActivate(AForm, False); elsewhere it does. }
procedure TyShowPassive(AForm: TCustomForm; ABringToFront: Boolean = False);
{ #628: show AForm, a popup that must not take the activation -- the suggestion list an editable
  combo box opens while the user types -- as Show shows it, scaled to its monitor's DPI and at the
  front of the z-order. On Win32 the window is never activated, not even for a moment, and no
  control in it takes the focus. Elsewhere it is Show, and the caller puts the focus back where it
  wants it. TySetPopupNoActivate(AForm, True) first. }
procedure TyShowPopupNoActivate(AForm: TCustomForm);
{ macOS: give AForm, a popup about to be shown, a window level above the application's other
  windows on screen. fsStayOnTop puts it at the floating level, and a modal dialog sits above
  that, so a drop-down, menu or popover opened in one showed behind it (#104). The popup keeps
  the floating level unless one of those windows is at or above it, then goes one above the
  highest. No-op elsewhere. Call right before Show. }
procedure TyRaisePopupWindow(AForm: TCustomForm);

{ ---- the system's window frame (macOS frame spec 2026-10-14, #80) --------------------------- }

{ What the platform's own frame does for a TTyForm -- see TTyFrameTrait. Win32: a modal move and
  native edge resize. Cocoa: all four. Everything else: none. }
function TyFrameTraits: TTyFrameTraits;

{ Give AForm's window the frame the system draws, where it draws one for a TTyForm: on macOS a
  titled window whose title bar is transparent and whose content covers the whole window, so it
  gets the system's corners, shadow, edge resize, tiling and zoom while TTyTitleBar keeps drawing
  the bar. Safe to call repeatedly -- LCL-Cocoa rewrites the style mask whenever BorderIcons
  changes -- and before the handle exists (then a no-op). No-op off Cocoa. }
procedure TyApplyWindowFrame(AForm: TCustomForm; const AFrame: TTyWindowFrame);

{ The system's caption buttons on AForm's window; all zero when it has none. }
function TySystemButtonGroup(AForm: TCustomForm): TTySystemButtonGroup;

{ Put the system's caption buttons into ARect -- AForm client px, which on macOS is the whole
  window -- centred vertically. The system puts them back where its own title bar keeps them on
  every resize, so the title bar calls this from every layout pass. No-op off Cocoa. }
procedure TyPlaceSystemButtons(AForm: TCustomForm; const ARect: TRect);

{ What a title-bar double-click does here: macOS has a user setting for it
  (AppleActionOnDoubleClick); everywhere else it maximizes. }
function TyTitleDoubleClickAction: TTyTitleDoubleClick;

{ The system's zoom (macOS). False / no-op elsewhere. }
function TyIsWindowZoomed(AForm: TCustomForm): Boolean;
procedure TySetWindowZoomed(AForm: TCustomForm; AZoomed: Boolean);

{ Minimize THIS window the platform's way (macOS: into the Dock). False when the platform has no
  such call, and the caller falls back to its own. }
function TyMinimizeWindow(AForm: TCustomForm): Boolean;

{ The window's shadow and its light/dark system appearance -- on macOS hasShadow and an aqua /
  darkAqua NSAppearance, so the frame the system draws (the hairline border, the traffic lights)
  matches the theme. No-op elsewhere. }
procedure TyApplyWindowAppearance(AForm: TCustomForm; AShadow, ADark: Boolean);

{ ---- the device scale (#83) -------------------------------------------------------------- }

{ How many device pixels one LCL pixel of AControl covers: 2 on a Retina Mac, 1 elsewhere. LCL
  says it through TControl.GetCanvasScaleFactor, and today only LCL-Cocoa answers anything but 1
  (the window's backingScaleFactor; a graphic control takes its parent's). A widgetset that
  scales a window without saying so -- Qt6, GTK3 at an integer scale -- gets its own query here,
  in its WS unit, and the painter and the controls never see it. nil = 1. }
function TyControlDeviceScale(AControl: TControl): Double;

{ ---- repainting --------------------------------------------------------------------------- }

{ Marks a control's own window for repainting and leaves the windows inside it alone (#624).
  LCL's Invalidate does that on every widgetset but Win32, where it invalidates the child
  windows as well; there this is the system's own call. Elsewhere it is LCL's. }
procedure TyInvalidateOwnWindow(AControl: TWinControl);
{ The same for ARect of the control's client area (#654). }
procedure TyInvalidateOwnPart(AControl: TWinControl; const ARect: TRect);

{ Lets the patterns of hatched and bitmap brushes start at ADC's origin, as MoveWindowOrgEx left
  it, for a paint that is to continue one on another surface. GDI, GDK and the LCL on GTK3 count
  them from the corner of the surface instead. SaveDC / RestoreDC around the paint give the old
  start back; on GTK2 the next paint DC has its own. Does nothing on Qt, whose patterns follow the
  origin, and on macOS. }
procedure TySetPatternOrigin(ADC: HDC);

type
  TTyBufferedPaintProc = procedure(ADC: HDC) of object;

{ #626. A control that asks for DoubleBuffered is buffered by the widgetset everywhere but on
  Win32, where the LCL's buffer costs every paint of every control more than the paint needs
  (tyControls.Win32ClientBuffer) and TTyCustomControl paints through a buffer of TyControls'
  own instead.
  TyOwnPaintBufferTakes: ADC is one the control buffers itself -- on Win32 a window's paint DC;
  nowhere else, and never a memory DC (somebody's bitmap, the designer's buffer).
  TyPaintThroughOwnBuffer: paint what shows of a control AWidth x AHeight on ADC by handing
  APaint the buffer's DC -- the control's coordinates, clipped to what shows -- and copying
  the result to ADC. False when nothing was painted: nothing of the control shows, or there is
  no buffer to be had; the caller then paints straight onto ADC. }
function TyOwnPaintBufferTakes(ADC: HDC): Boolean;
function TyPaintThroughOwnBuffer(ADC: HDC; AWidth, AHeight: Integer;
  APaint: TTyBufferedPaintProc): Boolean;
{ #653. True when not one pixel of a control AWidth x AHeight can be seen on ADC. False when some
  can, and where there is no telling. }
function TyNothingShows(ADC: HDC; AWidth, AHeight: Integer): Boolean;

{ #626. True where the two focus messages a control's window gets are the system's own word on
  who has the keyboard focus (Win32: WM_SETFOCUS and WM_KILLFOCUS, sent as the focus state of
  the thread changes -- also when another application comes to the front and goes). There
  TTyCustomControl.Focused answers from the messages and a paint asks the system nothing.
  Elsewhere the LCL's Focused is asked, as it always was. }
function TyFocusFollowsMessages: Boolean; inline;

{ ---- drawing a bitmap (#94) -------------------------------------------------------------- }

{ Copy the opaque ground for text drawn in a later layer. An unsupported
  canvas leaves the transparent layer alone. }
function TyCanCopyLayerGround(ACanvas: TCanvas): Boolean;
function TyCopyLayerGround(ACanvas: TCanvas; const ARect: TRect; ALayer: TBGRACustomBitmap): Boolean;

{ A child on a picture before the window can report its client origin. }
function TyUnmappedOffset(AControl, AHost: TControl; out AOffset: TPoint): Boolean; inline;

{ Around the drawing of ONE icon of an icon font (a character of the private use area), on the main
  thread. Win32: the text calls made in between measure and draw such a character by the number of
  its glyph. By the character, the system first works out the widths of a page of its neighbours at
  that size, four to seven milliseconds of it (#659). Every other text, and an icon in a font that
  has not got it, is drawn as always; the picture is the same either way. Nothing elsewhere. }
procedure TyGlyphTextBegin;
procedure TyGlyphTextEnd;
{ The coverage of that icon, ASizePx rows of ASizePx bytes, centred in the square and with the pixels
  of BGRA's fqFineAntialiasing, made without BGRA (tyControls.Win32Glyphs, #684). Win32, main
  thread; False, with nothing written, for every other text and elsewhere.
  TyGlyphFontsChanged: the fonts of the process have changed, what was kept for it is out of date.
  TyGlyphFontIdentity: tells the font the system has for AFamily now from every other one, another
  version of the same family included. '' where that cannot be told: every widgetset but Win32. }
function TyGlyphMask(const AFamily, AText: string; ASizePx: Integer; AMask: PByte): Boolean;
procedure TyGlyphFontsChanged;
function TyGlyphFontIdentity(const AFamily: string; ASizePx: Integer): string;

{ Around the measuring and drawing of text the library does itself, on the main thread. Win32: the
  text calls made in between ask for the glyphs of a plain text by their numbers (#689). Through its
  layout engine the system works out the widths of a whole page of the font for each new
  character, milliseconds each for Chinese text. What is not plain -- a font with kerning, a script
  that joins its letters, a character the font has not got -- goes the usual way; the sizes
  are the same either way, and so is the picture (tyControls.Win32PlainText). Nothing elsewhere. }
procedure TyPlainTextBegin;
procedure TyPlainTextEnd;
{ A font was registered or taken away: what is known of the fonts by their names is forgotten. }
procedure TyForgetFontFaces;

{ BGRA's Draw, compositing over what is already on the canvas. AOpaque ignores
  the bitmap's alpha. Neither draw may clear pixels outside the bitmap.
  On Win32 a bitmap laid over the canvas at its own size goes the way of a painter's layer
  (TyDrawLayer), which gives the same pixels: BGRA's way makes two bitmaps for it each time, a
  tenth of a millisecond for an icon (#652). }
procedure TyDrawBitmap(ACanvas: TCanvas; ABitmap: TBGRACustomBitmap;
  AX, AY: Integer; AOpaque: Boolean); overload;
procedure TyDrawBitmap(ACanvas: TCanvas; ABitmap: TBGRACustomBitmap;
  const ADst: TRect; AOpaque: Boolean); overload;

{ What a TTyPainter draws on, and the way between it and the canvas (#626). On Win32 the layer's
  memory is kept from paint to paint and no system object is made for one (tyControls.Win32Layer);
  elsewhere it is a TBGRABitmap like any other. }

{ A clear bitmap to draw one paint on. The caller frees it. }
function TyNewLayer(AWidth, AHeight: Integer): TBGRABitmap;
{ #645. The rectangles of ARect that can be seen on ACanvas, from ARect's corner: what the update
  asks for, less the windows on top. False when that is all of ARect or there is no telling --
  every widgetset but Win32. True and no rectangle: nothing of ARect shows. }
function TyShownParts(ACanvas: TCanvas; const ARect: TRect; out AParts: TTyRectArray): Boolean;
{ #654. The rectangles of ARect a paint on ACanvas may be seen in, from ARect's corner, for a
  control that leaves out what is not among them (TTyPainter.Shows). On Win32 what TyShownParts
  tells; elsewhere what TyClipBoxPart does, which is not enough to skip the ground under a layer
  -- the layer goes out whole there -- but enough to leave out a row. False: all of it, or there
  is no telling. }
function TyAskedParts(ACanvas: TCanvas; const ARect: TRect; out AParts: TTyRectArray): Boolean;
{ The one rectangle of ARect inside the box ACanvas is clipped to, a pixel larger each way: a
  device box in layout pixels need not come out even. False when that is all of ARect, and when
  the canvas names no box -- several widgetsets answer an empty one then, so an empty one says
  nothing. }
function TyClipBoxPart(ACanvas: TCanvas; const ARect: TRect; out AParts: TTyRectArray): Boolean;
{ A bitmap to draw one paint on that is clear in AParts, as TyShownParts gives them; elsewhere it
  may hold anything. The caller frees it. }
function TyNewLayerFor(AWidth, AHeight: Integer; const AParts: TTyRectArray): TBGRABitmap;
{ ALayer put on the canvas over what is there, as TyDrawBitmap(..., False) puts it. ALayer is
  not changed. }
procedure TyDrawLayer(ACanvas: TCanvas; ALayer: TBGRACustomBitmap; AX, AY: Integer);
{ The same for AParts of ALayer, when no more than those shows. The rest is not looked at, and may
  or may not be drawn: the canvas clips it away. }
procedure TyDrawLayerParts(ACanvas: TCanvas; ALayer: TBGRACustomBitmap; const AParts: TTyRectArray;
  AX, AY: Integer);
{ Fills ALayer with what the canvas holds under it, its corner at AX, AY, opaque. False when the
  canvas does not give its pixels -- a printer, a metafile, every widgetset but Win32. }
function TyReadUnderLayer(ACanvas: TCanvas; AX, AY: Integer; ALayer: TBGRABitmap): Boolean;

{ ABmp as a cache keeps it (#681). The caller hands ABmp over and gets the bitmap to keep, which
  may be another one. On Win32 every TBGRABitmap holds a system object and a page of memory,
  however small it is, and there it comes back with its pixels in ordinary memory and no system
  object until somebody asks for its Bitmap or Canvas; elsewhere it is ABmp. }
function TyPictureToKeep(ABmp: TBGRABitmap): TBGRABitmap;
{ A clear bitmap that is in that form from the start: what is drawn into it need not be copied to
  be kept. }
function TyNewPicture(AWidth, AHeight: Integer): TBGRABitmap;

{ Draw ASrc (ABitmap's pixels) into ADst (ACanvas's units) opaque -- the alpha channel ignored,
  as BGRA's Draw(..., True) does -- with less copying than BGRA's DrawPart, which copies the part
  on every widgetset but GTK and, on Cocoa, twice more in its Draw. Cocoa: the part copied once
  into memory CG owns and drawn as a CGImage on the canvas's CGContext; a window's canvas and a
  top-down bitmap only. False when nothing was drawn -- every other widgetset, or a canvas or
  bitmap it does not take -- and the caller draws its own way. }
function TyDrawOpaquePart(ACanvas: TCanvas; ABitmap: TBGRACustomBitmap; const ASrc, ADst: TRect): Boolean;

type
  { A form's window level, when it has a window on screen (TTyTestPlatform.LevelOf). }
  TTyWindowLevelQuery = function(AForm: TCustomForm; out ALevel: PtrInt): Boolean;

  { TEST SEAM. While Active, the functions in the section above (and TyStartSystemMove and
    TyRaisePopupWindow) answer from here instead of the widgetset, and the ones that act record
    what they were asked. It sits on the platform boundary only: the title bar, the chrome engine
    and the form run their own code against it, which is how the macOS behaviour is tested on
    Windows. Library code must never read it. }
  TTyTestPlatform = record
    Active: Boolean;
    Traits: TTyFrameTraits;
    ButtonGroup: TTySystemButtonGroup;
    DoubleClick: TTyTitleDoubleClick;
    Zoomed: Boolean;            // TyIsWindowZoomed answers it; TySetWindowZoomed writes it
    SystemMoveStarts: Boolean;  // TyStartSystemMove starts a move (a modal one only past the threshold)
    FrameApplies: Integer;
    LastFrame: TTyWindowFrame;
    LastFrameForm: TCustomForm;
    Placements: Integer;
    LastPlacement: TRect;
    LastPlacementForm: TCustomForm;
    ZoomRequests: Integer;
    Minimizes: Integer;
    SystemMoves: Integer;
    AppearanceApplies: Integer;
    LastShadow, LastDark: Boolean;
    DeviceScale: Double;        // TyControlDeviceScale answers it when > 0
    { TyRaisePopupWindow starts from FloatingLevel, asks LevelOf (unset = no window on screen)
      and records the level it gives. }
    FloatingLevel: PtrInt;
    LevelOf: TTyWindowLevelQuery;
    LevelSets: Integer;
    LastLevel: PtrInt;
    LastLevelForm: TCustomForm;
  end;

var
  TyTestPlatform: TTyTestPlatform;

{ Back to the real platform, every recorder cleared. }
procedure TyResetTestPlatform;

{ ---- input method (IME) ------------------------------------------------------------------ }

{ Attach an own-context IME so a control receives FULL composed CJK commits (Qt intercepts the
  truncating TUTF8Char path; GTK2 attaches a GtkIMContext because stock LCL-GTK2 delivers none).
  Returns an opaque handle, or nil when the widgetset needs no such hook. }
function TyImeInstall(AControl: TWinControl; AOnCommit: TTyImeCommitEvent;
  ACaretQuery: TTyImeCaretQuery): TObject;
{ Tear an install down (Qt); nils the handle. }
procedure TyImeUninstall(var AHandle: TObject);
{ Notify GTK2 of focus changes and restore the GTK3 Wayland candidate position on focus. }
procedure TyImeSetFocus(AHandle: TObject; AFocused: Boolean);
{ Reposition the Qt or GTK3 Wayland candidate window at the painted caret. }
procedure TyImeUpdateCaret;
{ GTK3: the FULL commit the backend delivered when the control got a truncated copy through
  UTF8KeyPress; '' otherwise (so the call site needs no IFDEF). }
function TyImeTakeCommit(const ATruncated: string): string;
{ Update the insertion point for IMM32 and GTK3 Wayland before the first paint. }
procedure TySetImeCaretPos(AControl: TWinControl; AClientX, AClientY: Integer);
{ #614: take a control off the input method. For a field that records the keys themselves (a
  hot key box): with an input method on, a letter starts a composition and never arrives as a
  key. Win32 takes the window off its input context; Qt clears the widget's
  WA_InputMethodEnabled. GTK2 gives a custom control no input method unless TyImeInstall
  attached one, so not installing it is all it takes there. Not done on GTK3 and Cocoa: a
  no-op. Needs the control's handle, and lasts as long as that handle does. }
procedure TyImeTakeOff(AControl: TWinControl);
{ For tests. Whether AControl's window takes input-method input, where the platform can say
  (TyImeSwitchable; Win32 only); True where it cannot. }
function TyImeEnabled(AControl: TWinControl): Boolean;
function TyImeSwitchable: Boolean;

{ ---- the clipboard (#632) ---------------------------------------------------------------- }

{ On Windows the programs that watch the clipboard -- the remote desktop's, the clipboard
  history, a password manager -- open it for a moment after every change, and while one has it
  open nobody else can. LCL's TClipboard opens it once per read or write and, when that fails,
  drops the operation without a word: a copy leaves the clipboard as it was, a paste reads ''.
  Waiting until the clipboard is free and then letting LCL try once is not enough either (the
  next watcher can take it in between), so the operation itself is tried again. Every read and
  write of the clipboard in the library and its design-time package goes through these.
  Only an operation the user asked for -- a copy, a cut, a paste and its reads -- waits and
  tries again. A poll ("can I paste?", asked when a menu pops up or at every action update)
  never waits and never tries again: TyClipboardOffersText, TyClipboardHolds, or one plain try
  of LCL's. Nor does what a program running in a terminal asks for (OSC 52, which the parser
  handles in the middle of its input): one plain try, AWait = False. Off Windows nothing
  changes, the polls included: one try, as LCL makes it.
  TyClipboardWaitFree(AAttempt): Win32: before try AAttempt > 1 a pause of 20 ms x
  (AAttempt - 1), then a wait until the clipboard can be opened, 250 ms at most; it is neither
  emptied nor changed, and it is opened for the application's window, as LCL's write opens it,
  so that an open another thread of the application holds is waited for, not closed. The pause
  is there because the watchers hand the clipboard to each other in a burst of about 10 ms
  after a change: a wait finds it free for a moment between two of
  them, the operation that follows finds it taken again, and tries made back to back all land
  in the same burst. Measured on a machine with three watchers, 600 writes each made right
  after the previous one: with four tries back to back 7 and 5 writes were lost (two runs),
  with the pauses 0 and 0. Every other widgetset: returns at once.
  TyClipboardTries: how many times an operation is tried, with a TyClipboardWaitFree before
  each: 4 on Win32, 1 everywhere else (one try, as LCL does). A read or write of something other
  than plain text runs the same loop itself:
    for attempt := 1 to TyClipboardTries do
    begin
      TyClipboardWaitFree(attempt);
      ... the operation ...;
      if <it worked> then Break;   // a write: TyClipboardWriteWentIn
    end;
  TyClipboardWriteWentIn: whether the write just made through LCL's Clipboard (AsText :=,
  Assign, an Open .. Close) reached the system clipboard. TClipboard keeps what it wrote only
  when it could take the system clipboard and clears it when it could not; this asks its cache
  (inside an Open, so the system is not asked), not the system.
  TyClipboardSetText: Clipboard.AsText := S, tried again while it did not go in; whether it
  went in. S = '' writes as AsText := '' does. AWait False: one plain try, no wait.
  TyClipboardGetText: Clipboard.AsText, tried again while it comes back empty and the
  clipboard holds text (TyClipboardHolds): an empty clipboard, or one without text, costs one
  try. AWait False: one plain try, no wait.
  TyClipboardFormats: the formats on the clipboard (Clipboard.SupportedFormats, one open), tried
  again while there are none and the clipboard holds something; a list that is not empty is
  the answer, whatever it holds. AWait False: one plain try, no wait, and on GTK the last answer
  again as long as the clipboard has not changed: asking takes events of the display, a program
  that asks whenever it is idle was woken by its own question and never slept. An empty answer
  can also be an owner that was too slow, it stands for a second only.
  TyClipboardHolds(AFormat): Win32: whether the clipboard holds AFormat (a format id as LCL-Win32
  gives it, which is the system's: PredefinedClipboardFormat(pcfText) is CF_UNICODETEXT,
  RegisterClipboardFormat the system's registered id), or anything at all for AFormat = 0;
  asked of the system without opening the clipboard, so a program holding it open does not make
  it wrong. Text formats the system makes of one another count. Every other widgetset: False.
  A read loop stops after an empty answer unless this says a retry can help.
  TyClipboardOffersText: the poll for text. Win32: TyClipboardHolds of the text format, no
  open, either way. Elsewhere what each caller asked before, so that nothing changes off
  Windows: AFormatFirst True, Clipboard.HasFormat(CF_TEXT) and then Clipboard.AsText <> ''
  (TyClipboardHasText); False, Clipboard.AsText <> '' alone (the edit's and the memo's menus).
  A program that keeps the clipboard open for good holds each call of these helpers up for
  4 x 250 ms + 120 ms at most; the write then reports False and leaves the clipboard as it
  was, the read gives ''. An operation can make several such calls: the worst, the rich edit's
  paste, asks for the formats, then reads the RTF, the pictures in turn and the text.
  Known and accepted: an empty text on the clipboard (the format there, no characters in it) is
  read 4 times. TyClipboardWriteWentIn reads TClipboard's cache, so an application that has set
  Clipboard.OnRequest (AsText := then does nothing) gets a wrong answer from it. }
procedure TyClipboardWaitFree(AAttempt: Integer);
function TyClipboardTries: Integer;
function TyClipboardWriteWentIn: Boolean;
function TyClipboardSetText(const S: string; AWait: Boolean = True): Boolean;
function TyClipboardGetText(AWait: Boolean = True): string;
type
  TTyClipboardFormats = array of TClipboardFormat;
function TyClipboardFormats(AWait: Boolean = True): TTyClipboardFormats;
function TyClipboardHolds(AFormat: TClipboardFormat): Boolean;
function TyClipboardOffersText(AFormatFirst: Boolean = True): Boolean;

var
  { TEST SEAM: how many times TyClipboardSetText / TyClipboardGetText made LCL's call. }
  TyClipboardAttempts: Integer = 0;

implementation

uses
  SysUtils   // anchor: keeps the list well-formed when no widgetset branch below is live
  {$IFDEF LCLWin32}, tyControls.Win32WS, tyControls.Win32ClientBuffer, tyControls.Win32Layer,
    tyControls.Win32PlainText, tyControls.Win32Glyphs {$ELSE}, WSControls {$ENDIF}
  {$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)}, tyControls.QtWS {$IFEND}
  {$IFDEF LCLGTK2}, tyControls.Gtk2WS {$ENDIF}
  {$IFDEF LCLGTK3}, tyControls.Gtk3WS {$ENDIF}
  {$IFDEF LCLCocoa}, tyControls.CocoaWS {$ENDIF}
  , tyControls.SystemTheme
  , Clipbrd, LCLIntf
  ;

function TyIsWayland: Boolean;
begin
  { Exactly one widgetset branch is ever live; every other build folds to a plain False. Qt answers
    for a Qt5/Qt6 session, GTK3 for a GTK3 one; GTK2 is X11-only (XWayland), so False is right there. }
  {$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)}
  Result := TyQtIsWayland;
  {$ELSE}{$IFDEF LCLGTK3}
  Result := TyGtk3IsWayland;
  {$ELSE}
  Result := False;
  {$ENDIF}{$IFEND}
end;

function TyIsGtk3: Boolean;
begin
  {$IFDEF LCLGTK3} Result := True; {$ELSE} Result := False; {$ENDIF}
end;

function TyIsGtk3Wayland: Boolean;
begin
  {$IFDEF LCLGTK3} Result := TyGtk3IsWayland; {$ELSE} Result := False; {$ENDIF}
end;

function TyPopupGrabsPointer: Boolean;
begin
  {$IFDEF LCLWin32} Result := False; {$ELSE} Result := True; {$ENDIF}
end;

function TySysColorsTrackDesktop: Boolean;
begin
  {$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)} Result := True; {$ELSE} Result := False; {$IFEND}
end;

{$IFDEF WINDOWS}
const
  SPI_GETCLIENTAREAANIMATION = $1042;

{ Declared here: the unit Windows would hide names of Types and Classes. }
function SystemParametersInfoW(uiAction, uiParam: LongWord; pvParam: Pointer;
  fWinIni: LongWord): LongBool; stdcall; external 'user32.dll' name 'SystemParametersInfoW';
{$ENDIF}

function TySystemWantsAnimations: Boolean;
{$IFDEF WINDOWS}
var
  wanted: LongBool;
{$ENDIF}
begin
  Result := True;
  {$IFDEF WINDOWS}
  { The system's, whatever the widgetset. Before Vista there is no such setting: the call fails. }
  wanted := True;
  if SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, @wanted, 0) then Result := wanted;
  {$ELSE}
  {$IFDEF LCLGTK2} Result := TyGtk2AnimationsOn; {$ENDIF}
  {$IFDEF LCLGTK3} Result := TyGtk3AnimationsOn; {$ENDIF}
  {$IFDEF LCLCocoa} Result := TyCocoaAnimationsOn; {$ENDIF}
  {$ENDIF}
end;

{ One LCL system colour as a TTyColor with alpha forced FF. ColorToRGB resolves the clXxx index
  through the widgetset; RedGreenBlue then splits the BGR-ordered TColor. }
function SysColorAsTy(AColor: TColor): TTyColor;
var r, g, b: Byte;
begin
  RedGreenBlue(ColorToRGB(AColor), r, g, b);
  Result := TyRGBA(r, g, b, $FF);
end;

procedure TyLclSystemPalette(out AWindow, AWindowText, AHighlight: TTyColor);
begin
  AWindow := SysColorAsTy(clWindow);
  AWindowText := SysColorAsTy(clWindowText);
  AHighlight := SysColorAsTy(clHighlight);
end;

{ The LCL as the theme engine's host: its palette, where it follows the desktop. }
function LclPaletteProbe(out AWindow, AWindowText, AHighlight: TTyColor): Boolean;
begin
  AWindow := 0;
  AWindowText := 0;
  AHighlight := 0;
  Result := TySysColorsTrackDesktop;
  if Result then TyLclSystemPalette(AWindow, AWindowText, AHighlight);
end;

procedure TyPreparePopupWindow(AForm: TCustomForm);
begin
  if (AForm = nil) or (not TyIsGtk3) or (not TyGtk3PopupWindows) then Exit;
  AForm.ControlStyle := AForm.ControlStyle + [csNoFocus];
end;

function TyStartSystemMove(AForm: TCustomForm; AIncludeBlocking: Boolean): Boolean;
begin
  if TyTestPlatform.Active then
  begin
    Result := TyTestPlatform.SystemMoveStarts
      and (AIncludeBlocking or not (ftrModalMove in TyTestPlatform.Traits));
    if Result then Inc(TyTestPlatform.SystemMoves);
    Exit;
  end;
  {$IFDEF LCLWin32}
  if AIncludeBlocking then Result := TyWin32StartSystemMove(AForm) else Result := False;
  {$ELSE}{$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)}
  Result := TyQtStartSystemMove(AForm);
  {$ELSE}{$IFDEF LCLGTK2}
  Result := TyGtk2StartSystemMove(AForm);
  {$ELSE}{$IFDEF LCLGTK3}
  Result := TyGtk3StartSystemMove(AForm);
  {$ELSE}{$IFDEF LCLCocoa}
  // performWindowDrag is a modal loop like Win32's caption move: past the threshold only
  if AIncludeBlocking then Result := TyCocoaStartSystemMove(AForm) else Result := False;
  {$ELSE}
  Result := False;
  {$ENDIF}{$ENDIF}{$ENDIF}{$IFEND}{$ENDIF}
end;

{$IFDEF LCLGTK2}
const
  Gtk2DragThrottleMs = 120;   // min gap between committed moves so an animating compositor doesn't crawl
var
  GDragTick: QWord = 0;       // GetTickCount64 of the last committed move; 0 = fresh drag (commit at once)
  GDragPending: Boolean = False;
  GDragLeft, GDragTop: Integer;   // latest requested target, held for the flush
{$ENDIF}

procedure TyDragMoveForm(AForm: TCustomForm; ALeft, ATop: Integer);
{$IFDEF LCLGTK2}
var tick: QWord;
{$ENDIF}
begin
  if AForm = nil then Exit;
  {$IFDEF LCLGTK2}
  GDragLeft := ALeft; GDragTop := ATop;
  tick := TThread.GetTickCount64;
  if (GDragTick = 0) or (tick - GDragTick >= Gtk2DragThrottleMs) then
  begin
    AForm.Left := ALeft; AForm.Top := ATop;
    GDragTick := tick; GDragPending := False;
  end
  else
    GDragPending := True;   // defer: TyDragMoveFlush lands it on MouseUp
  {$ELSE}
  AForm.Left := ALeft; AForm.Top := ATop;
  {$ENDIF}
end;

procedure TyDragMoveFlush(AForm: TCustomForm);
begin
  {$IFDEF LCLGTK2}
  if (AForm <> nil) and GDragPending then
  begin
    AForm.Left := GDragLeft; AForm.Top := GDragTop;
    GDragPending := False;
  end;
  GDragTick := 0;   // arm a fresh throttle window for the next drag
  {$ENDIF}
end;

function TyToggleNativeMaximize(AForm: TCustomForm; ARestoreOnly: Boolean): Boolean;
begin
  {$IFDEF LCLWin32}
  Result := TyWin32ToggleNativeMaximize(AForm, ARestoreOnly);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

procedure TyNcApplyResize(AForm: TCustomForm; AResizable: Boolean;
  ABorderZone, ACaptionHeight: Integer; AMaximized, AAllowMaximize: Boolean;
  AModel: TTyNcFrameModel; ACaption, AZoneInClient: Boolean);
begin
  {$IFDEF LCLWin32}
  TyWin32ApplyNcResize(AForm, AResizable, ABorderZone, ACaptionHeight, AMaximized, AAllowMaximize,
    AModel, ACaption, AZoneInClient);
  {$ENDIF}
end;

procedure TyNcBeginTopResize(AForm: TCustomForm);
begin
  {$IFDEF LCLWin32} TyWin32BeginTopResize(AForm); {$ENDIF}
end;

procedure TyRegisterCustomControlWidgetset(AClass: TComponentClass);
begin
  {$IFDEF LCLWin32} TyWin32RegisterCustomControl(AClass); {$ENDIF}
  {$IFDEF LCLGTK3} TyGtk3RegisterCustomControl(AClass); {$ENDIF}
  {$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)} TyQtRegisterCustomControl(AClass); {$IFEND}
end;

procedure TyRegisterFormWidgetset(AClass: TComponentClass);
begin
  {$IFDEF LCLWin32} TyWin32RegisterForm(AClass); {$ENDIF}
  {$IFDEF LCLGTK3} TyGtk3RegisterForm(AClass); {$ENDIF}
end;

procedure TyPrepareModalWindow(AForm: TCustomForm);
begin
  {$IFDEF LCLGTK3} TyGtk3PrepareModalWindow(AForm); {$ENDIF}
end;

function TyFormInvisibleLeftTop(AForm: TCustomForm): TPoint;
begin
  {$IFDEF LCLWin32}
  Result := TyWin32FormInsetLeftTop(AForm);
  {$ELSE}
  Result := Point(0, 0);
  {$ENDIF}
end;

procedure TyNcApplyEmbedded(AForm: TCustomForm);
begin
  {$IFDEF LCLWin32} TyWin32ApplyEmbedded(AForm); {$ENDIF}
end;

procedure TyRestoreEmbeddedWindow(AForm: TCustomForm);
begin
  {$IFDEF LCLWin32} TyWin32RestoreEmbedded(AForm); {$ENDIF}
end;

function TyEmbeddedWindowIsChild(AForm: TCustomForm): Boolean;
begin
  {$IFDEF LCLWin32}
  Result := TyWin32IsChildWindow(AForm);
  {$ELSE}
  Result := True;
  {$ENDIF}
end;

function TySetResizeEdges(AForm: TCustomForm; AZone: Integer;
  AOnMouse: TTyEdgeMouseEvent): TTyEdgeZoneMode;
begin
  {$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)}
  Result := TyQtSetResizeEdges(AForm, AZone, AOnMouse);
  {$ELSE}{$IFDEF LCLGTK2}
  Result := TyGtk2SetResizeRing(AForm, AZone, AOnMouse);
  {$ELSE}{$IFDEF LCLGTK3}
  Result := TyGtk3SetResizeEdges(AForm, AZone, AOnMouse);
  {$ELSE}
  Result := ezmNone;
  {$ENDIF}{$ENDIF}{$IFEND}
end;

function TyEdgePressResizesInForm(AFormState: TFormState): Boolean;
begin
  Result := fsModal in AFormState;
end;

function TyWindowMinSizeHint(const AFrame: TTyWindowFrame; out ASize: TSize): Boolean;
begin
  ASize.cx := AFrame.MinSize.cx;
  ASize.cy := AFrame.MinSize.cy;
  if ASize.cx < 0 then ASize.cx := 0;
  if ASize.cy < 0 then ASize.cy := 0;
  Result := (ASize.cx > 0) or (ASize.cy > 0);
end;

function TyEdgeZoneAction(AEvent: TTyEdgePointer; ALeftButton, AButtonsDown, AResizing,
  AInZone: Boolean): TTyEdgeAction;
begin
  if AResizing then
  begin
    case AEvent of
      epMove: Result := eaDrag;
      epRelease:
        if ALeftButton then Result := eaRelease else Result := eaSwallow;
    else
      Result := eaSwallow;   // another button during the resize
    end;
    Exit;
  end;
  case AEvent of
    epMove:
      if AButtonsDown or not AInZone then Result := eaPass else Result := eaHover;
    epPress, epDoubleClick:
      if not AInZone then Result := eaPass
      else if ALeftButton then Result := eaPress
      else Result := eaSwallow;
  else
    Result := eaPass;   // a release the zone did not begin
  end;
end;

function TyPopupNeedsSquareSurface: Boolean;
begin
  {$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)}
  Result := TyQtIsWayland;
  {$ELSE}
  Result := False;
  {$IFEND}
end;

procedure TyBeginPopupPaint(AForm: TCustomForm);
begin
  {$IFDEF LCLGTK3} TyGtk3BeginPopupPaint(AForm); {$ENDIF}
end;

function TyApplyPopupCorners(AForm: TCustomForm; ARadius: Integer): Boolean;
begin
  {$IFDEF LCLGTK3}
  Result := TyGtk3ApplyPopupCorners(AForm, ARadius);
  {$ELSE}
  Result := TyPopupNeedsSquareSurface;
  {$ENDIF}
end;

procedure TyPrepareMenuPopup(APopup: TCustomForm; AOwner: TComponent;
  const APoint: TPoint; ARightToLeft: Boolean);
begin
  {$IFDEF LCLGTK3} TyGtk3PrepareMenuPopup(APopup, AOwner, APoint, ARightToLeft); {$ENDIF}
end;

procedure TyPreparePopupNative(AForm: TCustomForm);
begin
  {$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)} TyQtMakePopup(AForm); {$IFEND}
end;

procedure TyAnchorPopupBelow(APopup: TCustomForm; AAnchor: TControl);
begin
  {$IFDEF LCLGTK3} TyGtk3MakePopup(APopup, AAnchor); {$ENDIF}
end;

procedure TyAnchorPopupRect(APopup, AParent: TCustomForm; const ARect: TRect;
  AMode: TTyPopupAnchorMode);
begin
  {$IFDEF LCLGTK3} TyGtk3MakePopupRect(APopup, AParent, ARect, AMode); {$ENDIF}
end;

procedure TyGrabPopup(APopup: TCustomForm; AOnDismiss: TNotifyEvent; AGroupId: Pointer;
  ASeatGrab: Boolean; AExcludeCtl: TWinControl);
begin
  {$IFDEF LCLGTK3} TyGtk3GrabPopup(APopup, AOnDismiss, AGroupId, ASeatGrab, AExcludeCtl); {$ENDIF}
end;

procedure TyReleasePopupGrab(APopup: TCustomForm);
begin
  {$IFDEF LCLGTK3} TyGtk3ReleasePopupGrab(APopup); {$ENDIF}
end;

procedure TyMaskPopupWindow(AForm: TCustomForm; AContentCtl: TWinControl; ARgn: HRGN);
begin
  {$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)} TyQtMaskWindowDeep(AForm, AContentCtl, ARgn); {$IFEND}
end;

procedure TyClearPopupWindowMask(AForm: TCustomForm; AContentCtl: TWinControl);
begin
  {$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)} TyQtClearWindowMaskDeep(AForm, AContentCtl); {$IFEND}
end;

function TyEnablePopupTransparency(AForm: TCustomForm): Boolean;
begin
  {$IFDEF LCLCocoa}
  Result := TyCocoaEnablePopupTransparency(AForm);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

procedure TyClearPopupCanvas(ACanvas: TCanvas; const ARect: TRect);
begin
  {$IFDEF LCLCocoa}
  TyCocoaClearPopupCanvas(ACanvas, ARect);
  {$ENDIF}
end;

procedure TySetPopupNoActivate(AForm: TCustomForm; ANoActivate: Boolean);
begin
  {$IFDEF LCLWin32} TyWin32SetNoActivate(AForm, ANoActivate); {$ENDIF}
end;

function WindowLevelOf(AForm: TCustomForm; out ALevel: PtrInt): Boolean;
begin
  ALevel := 0;
  if TyTestPlatform.Active then
    Exit(Assigned(TyTestPlatform.LevelOf) and TyTestPlatform.LevelOf(AForm, ALevel));
  {$IFDEF LCLCocoa}
  Result := TyCocoaWindowLevel(AForm, ALevel);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

procedure TyRaisePopupWindow(AForm: TCustomForm);
var
  i: Integer;
  own, top, lvl: PtrInt;
begin
  if TyTestPlatform.Active then
    own := TyTestPlatform.FloatingLevel
  else
  {$IFDEF LCLCocoa}
    own := TyCocoaFloatingLevel;
  {$ELSE}
    Exit;
  {$ENDIF}
  { Every time, even when nothing is above: that also drops a level an earlier show raised. }
  top := own - 1;
  for i := 0 to Screen.CustomFormCount - 1 do
    if (Screen.CustomForms[i] <> AForm) and WindowLevelOf(Screen.CustomForms[i], lvl)
       and (lvl > top) then
      top := lvl;
  if top >= own then
    own := top + 1;
  if TyTestPlatform.Active then
  begin
    Inc(TyTestPlatform.LevelSets);
    TyTestPlatform.LastLevel := own;
    TyTestPlatform.LastLevelForm := AForm;
    Exit;
  end;
  {$IFDEF LCLCocoa}
  TyCocoaSetWindowLevel(AForm, own);
  {$ENDIF}
end;

function TyImeInstall(AControl: TWinControl; AOnCommit: TTyImeCommitEvent;
  ACaretQuery: TTyImeCaretQuery): TObject;
begin
  {$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)}
  Result := TyQtInstallIme(AControl, AOnCommit, ACaretQuery);
  {$ELSE}{$IFDEF LCLGTK2}
  Result := TyGtk2InstallIme(AControl, AOnCommit, ACaretQuery);
  {$ELSE}
  Result := nil;
  {$ENDIF}{$IFEND}
end;

procedure TyImeUninstall(var AHandle: TObject);
begin
  { Freeing the handle IS the teardown on every widgetset: each hook object's destructor does its
    own widgetset-specific cleanup (Qt removes its event filter; GTK2 removes the key snooper +
    unrefs the GtkIMContext). So there is nothing to dispatch -- and it MUST run on GTK2 too, not
    just Qt, or the snooper dangles into a freed control. nil-safe (Win32/Cocoa never install one). }
  FreeAndNil(AHandle);
end;

procedure TyImeSetFocus(AHandle: TObject; AFocused: Boolean);
begin
  {$IFDEF LCLGTK3} if AFocused then TyGtk3ImeUpdateCaret(True); {$ENDIF}
  {$IFDEF LCLGTK2} TyGtk2ImeSetFocus(AHandle, AFocused); {$ENDIF}
end;

procedure TyImeUpdateCaret;
begin
  {$IFDEF LCLGTK3} TyGtk3ImeUpdateCaret; {$ENDIF}
  {$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)} TyQtImeUpdateCaret; {$IFEND}
end;

function TyImeTakeCommit(const ATruncated: string): string;
begin
  {$IFDEF LCLGTK3} Result := TyGtk3TakeImeCommit(ATruncated); {$ELSE} Result := ''; {$ENDIF}
end;

procedure TySetImeCaretPos(AControl: TWinControl; AClientX, AClientY: Integer);
begin
  {$IFDEF LCLGTK3} TyGtk3ImeUpdateCaret(False, AControl, AClientX, AClientY); {$ENDIF}
  {$IFDEF LCLWin32} TyWin32SetImeCaretPos(AControl, AClientX, AClientY); {$ENDIF}
end;

procedure TyImeTakeOff(AControl: TWinControl);
begin
  {$IFDEF LCLWin32} TyWin32ImeTakeOff(AControl); {$ENDIF}
  {$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)} TyQtImeTakeOff(AControl); {$IFEND}
end;

function TyImeEnabled(AControl: TWinControl): Boolean;
begin
  {$IFDEF LCLWin32} Result := TyWin32ImeEnabled(AControl); {$ELSE} Result := True; {$ENDIF}
end;

function TyImeSwitchable: Boolean;
begin
  {$IFDEF LCLWin32} Result := True; {$ELSE} Result := False; {$ENDIF}
end;

{ ---- the system's window frame --------------------------------------------------------------- }

procedure TyResetTestPlatform;
begin
  TyTestPlatform := Default(TTyTestPlatform);
end;

procedure TyMoveWindowsTogether(const AControls: array of TWinControl);
begin
  {$IFDEF LCLWin32} TyWin32MoveTogether(AControls); {$ENDIF}
end;

var
  GSizingByHand: Integer = 0;

function TySizingByHand: Boolean;
begin
  Result := GSizingByHand > 0;
  {$IFDEF LCLWin32}
  if not Result then Result := TyWin32SizingLoopRuns;
  {$ENDIF}
end;

procedure TySizingByHandBegin;
begin
  Inc(GSizingByHand);
end;

procedure TySizingByHandEnd;
begin
  if GSizingByHand > 0 then Dec(GSizingByHand);
end;

function TyControlDeviceScale(AControl: TControl): Double;
begin
  if TyTestPlatform.Active and (TyTestPlatform.DeviceScale > 0) then
    Exit(TyTestPlatform.DeviceScale);
  if AControl = nil then Exit(1);
  Result := AControl.GetCanvasScaleFactor;
end;

function TyFocusFollowsMessages: Boolean;
begin
  {$IFDEF LCLWin32} Result := True; {$ELSE} Result := False; {$ENDIF}
end;

function TyOwnPaintBufferTakes(ADC: HDC): Boolean;
begin
  {$IFDEF LCLWin32}
  Result := TyWin32SharedBufferTakes(ADC);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

function TyNothingShows(ADC: HDC; AWidth, AHeight: Integer): Boolean;
begin
  {$IFDEF LCLWin32}
  Result := TyWin32NothingShows(ADC, AWidth, AHeight);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

function TyPaintThroughOwnBuffer(ADC: HDC; AWidth, AHeight: Integer;
  APaint: TTyBufferedPaintProc): Boolean;
begin
  {$IFDEF LCLWin32}
  Result := TyWin32PaintThroughSharedBuffer(ADC, AWidth, AHeight, TTyWin32BufferedPaint(APaint));
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

procedure TyInvalidateOwnWindow(AControl: TWinControl);
begin
  if not AControl.HandleAllocated then Exit;
  {$IFDEF LCLWin32}
  TyWin32InvalidateOwnWindow(AControl.Handle);
  {$ELSE}
  TWSWinControlClass(AControl.WidgetSetClass).Invalidate(AControl);   // TWinControl.Invalidate
  {$ENDIF}
end;

procedure TyInvalidateOwnPart(AControl: TWinControl; const ARect: TRect);
begin
  if not AControl.HandleAllocated or (ARect.Right <= ARect.Left) or (ARect.Bottom <= ARect.Top) then
    Exit;
  {$IFDEF LCLWin32}
  TyWin32InvalidateOwnPart(AControl.Handle, ARect);
  {$ELSE}
  LCLIntf.InvalidateRect(AControl.Handle, @ARect, True);
  {$ENDIF}
end;

procedure TySetPatternOrigin(ADC: HDC);
begin
  {$IF DEFINED(LCLWin32)}
  TyWin32SetPatternOrigin(ADC);
  {$ELSEIF DEFINED(LCLGtk2)}
  TyGtk2SetPatternOrigin(ADC);
  {$ELSEIF DEFINED(LCLGtk3)}
  TyGtk3SetPatternOrigin(ADC);
  {$ENDIF}
end;

function TyCanCopyLayerGround(ACanvas: TCanvas): Boolean;
begin
  {$IFDEF LCLGTK3} Result := TyGtk3CanCopyLayerGround(ACanvas); {$ELSE} Result := False; {$ENDIF}
end;

function TyCopyLayerGround(ACanvas: TCanvas; const ARect: TRect; ALayer: TBGRACustomBitmap): Boolean;
begin
  {$IFDEF LCLGTK3} Result := TyGtk3CopyLayerGround(ACanvas, ARect, ALayer); {$ELSE} Result := False; {$ENDIF}
end;

function TyUnmappedOffset(AControl, AHost: TControl; out AOffset: TPoint): Boolean;
begin
  {$IFDEF LCLGTK3}
  Result := TyGtk3UnmappedOffset(AControl, AHost, AOffset);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

procedure TyDrawBitmap(ACanvas: TCanvas; ABitmap: TBGRACustomBitmap;
  AX, AY: Integer; AOpaque: Boolean);
begin
  {$IFDEF LCLGTK3}
  TyGtk3DrawBitmap(ACanvas, ABitmap, AX, AY, AOpaque);
  {$ELSE}
  {$IFDEF LCLWin32}
  if not AOpaque and TyWin32DrawLayer(ACanvas, ABitmap, Rect(0, 0, ABitmap.Width, ABitmap.Height),
    AX, AY) then Exit;
  {$ENDIF}
  ABitmap.Draw(ACanvas, AX, AY, AOpaque);
  {$ENDIF}
end;

procedure TyDrawBitmap(ACanvas: TCanvas; ABitmap: TBGRACustomBitmap;
  const ADst: TRect; AOpaque: Boolean);
begin
  {$IFDEF LCLGTK3}
  TyGtk3DrawBitmap(ACanvas, ABitmap, ADst, AOpaque);
  {$ELSE}
  {$IFDEF LCLWin32}
  if not AOpaque and (ADst.Right - ADst.Left = ABitmap.Width)
     and (ADst.Bottom - ADst.Top = ABitmap.Height)
     and TyWin32DrawLayer(ACanvas, ABitmap, Rect(0, 0, ABitmap.Width, ABitmap.Height),
       ADst.Left, ADst.Top) then Exit;
  {$ENDIF}
  ABitmap.Draw(ACanvas, ADst, AOpaque);
  {$ENDIF}
end;

procedure TyGlyphTextBegin;
begin
  {$IFDEF LCLWin32}
  TyWin32GlyphTextBegin;
  {$ENDIF}
end;

procedure TyGlyphTextEnd;
begin
  {$IFDEF LCLWin32}
  TyWin32GlyphTextEnd;
  {$ENDIF}
end;

procedure TyPlainTextBegin;
begin
  {$IFDEF LCLWin32}
  TyWin32PlainTextBegin;
  {$ENDIF}
end;

procedure TyPlainTextEnd;
begin
  {$IFDEF LCLWin32}
  TyWin32PlainTextEnd;
  {$ENDIF}
end;

procedure TyForgetFontFaces;
begin
  {$IFDEF LCLWin32}
  TyWin32ForgetPlainFaces;
  {$ENDIF}
end;

function TyGlyphMask(const AFamily, AText: string; ASizePx: Integer; AMask: PByte): Boolean;
begin
  {$IFDEF LCLWin32}
  Result := TyWin32GlyphMask(AFamily, AText, ASizePx, AMask);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

procedure TyGlyphFontsChanged;
begin
  {$IFDEF LCLWin32}
  TyWin32DropGlyphFonts;
  {$ENDIF}
end;

function TyGlyphFontIdentity(const AFamily: string; ASizePx: Integer): string;
begin
  {$IFDEF LCLWin32}
  Result := TyWin32GlyphFontIdentity(AFamily, ASizePx);
  {$ELSE}
  Result := '';
  {$ENDIF}
end;

function TyNewLayer(AWidth, AHeight: Integer): TBGRABitmap;
begin
  {$IFDEF LCLWin32}
  Result := TTyWin32Layer.CreateLayer(AWidth, AHeight);
  {$ELSE}
  Result := TBGRABitmap.Create(AWidth, AHeight);
  {$ENDIF}
end;

function TyPictureToKeep(ABmp: TBGRABitmap): TBGRABitmap;
begin
  {$IFDEF LCLWin32}
  if (ABmp is TTyWin32Picture) and TTyWin32Picture(ABmp).Plain then Exit(ABmp);
  try
    Result := TTyWin32Picture.CreateCopy(ABmp);
  finally
    ABmp.Free;
  end;
  {$ELSE}
  Result := ABmp;
  {$ENDIF}
end;

function TyNewPicture(AWidth, AHeight: Integer): TBGRABitmap;
begin
  {$IFDEF LCLWin32}
  Result := TTyWin32Picture.CreatePicture(AWidth, AHeight);
  {$ELSE}
  Result := TBGRABitmap.Create(AWidth, AHeight);
  {$ENDIF}
end;

function TyShownParts(ACanvas: TCanvas; const ARect: TRect; out AParts: TTyRectArray): Boolean;
begin
  {$IFDEF LCLWin32}
  Result := TyWin32ShownParts(ACanvas, ARect, AParts);
  {$ELSE}
  AParts := nil;
  Result := False;
  {$ENDIF}
end;

function TyClipBoxPart(ACanvas: TCanvas; const ARect: TRect; out AParts: TTyRectArray): Boolean;
var
  box: TRect;
begin
  Result := False;
  AParts := nil;
  if ACanvas = nil then Exit;
  box := Rect(0, 0, 0, 0);
  if LCLIntf.GetClipBox(ACanvas.GetUpdatedHandle([csHandleValid]), @box) = LCLType.ERROR then Exit;
  if (box.Right <= box.Left) or (box.Bottom <= box.Top) then Exit;
  Types.InflateRect(box, 1, 1);
  if not Types.IntersectRect(box, box, ARect) then Exit(True);
  if Types.EqualRect(box, ARect) then Exit;
  Types.OffsetRect(box, -ARect.Left, -ARect.Top);
  SetLength(AParts, 1);
  AParts[0] := box;
  Result := True;
end;

function TyAskedParts(ACanvas: TCanvas; const ARect: TRect; out AParts: TTyRectArray): Boolean;
begin
  {$IFDEF LCLWin32}
  Result := TyShownParts(ACanvas, ARect, AParts);
  {$ELSE}
  Result := TyClipBoxPart(ACanvas, ARect, AParts);
  {$ENDIF}
end;

function TyNewLayerFor(AWidth, AHeight: Integer; const AParts: TTyRectArray): TBGRABitmap;
begin
  {$IFDEF LCLWin32}
  Result := TTyWin32Layer.CreateLayerFor(AWidth, AHeight, AParts);
  {$ELSE}
  Result := TBGRABitmap.Create(AWidth, AHeight);
  {$ENDIF}
end;

procedure TyDrawLayerParts(ACanvas: TCanvas; ALayer: TBGRACustomBitmap; const AParts: TTyRectArray;
  AX, AY: Integer);
{$IFDEF LCLWin32}
var
  i: Integer;
  piece: TBGRACustomBitmap;
{$ENDIF}
begin
  {$IFDEF LCLWin32}
  for i := 0 to High(AParts) do
    if not TyWin32DrawLayer(ACanvas, ALayer, AParts[i], AX, AY) then
    begin
      { not the way for this canvas: BGRA's, and this rectangle alone -- one drawn already must
        not be drawn again }
      piece := ALayer.GetPart(AParts[i]);
      try
        TyDrawBitmap(ACanvas, piece, AX + AParts[i].Left, AY + AParts[i].Top, False);
      finally
        piece.Free;
      end;
    end;
  {$ELSE}
  TyDrawLayer(ACanvas, ALayer, AX, AY);
  {$ENDIF}
end;

procedure TyDrawLayer(ACanvas: TCanvas; ALayer: TBGRACustomBitmap; AX, AY: Integer);
begin
  {$IFDEF LCLWin32}
  if TyWin32DrawLayer(ACanvas, ALayer, Rect(0, 0, ALayer.Width, ALayer.Height), AX, AY) then Exit;
  {$ENDIF}
  TyDrawBitmap(ACanvas, ALayer, AX, AY, False);
end;

function TyReadUnderLayer(ACanvas: TCanvas; AX, AY: Integer; ALayer: TBGRABitmap): Boolean;
begin
  {$IFDEF LCLWin32}
  Result := TyWin32ReadUnderLayer(ACanvas, AX, AY, ALayer);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

function TyDrawOpaquePart(ACanvas: TCanvas; ABitmap: TBGRACustomBitmap; const ASrc, ADst: TRect): Boolean;
begin
  {$IFDEF LCLCocoa}
  Result := TyCocoaDrawOpaquePart(ACanvas, ABitmap, ASrc, ADst);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

function TyFrameTraits: TTyFrameTraits;
begin
  if TyTestPlatform.Active then Exit(TyTestPlatform.Traits);
  {$IFDEF LCLWin32}
  Result := [ftrModalMove, ftrNativeResize];
  {$ELSE}{$IFDEF LCLCocoa}
  Result := [ftrModalMove, ftrNativeResize, ftrNativeZoom, ftrSystemButtons];
  {$ELSE}
  Result := [];
  {$ENDIF}{$ENDIF}
end;

procedure TyApplyWindowFrame(AForm: TCustomForm; const AFrame: TTyWindowFrame);
{$IFDEF LCLGTK3}
var
  minSize: TSize;
  hasMin: Boolean;
{$ENDIF}
begin
  if TyTestPlatform.Active then
  begin
    Inc(TyTestPlatform.FrameApplies);
    TyTestPlatform.LastFrame := AFrame;
    TyTestPlatform.LastFrameForm := AForm;
    Exit;
  end;
  {$IFDEF LCLCocoa}
  TyCocoaApplyWindowFrame(AForm, AFrame);
  {$ENDIF}
  {$IFDEF LCLGTK3}
  { #325: the window manager resizes a borderless window from its edges (TyGtk3SetResizeEdges)
    and is told its minimum size here -- LCL-GTK3 gives a bsNone form no geometry hint -- so a
    drag stops where Constraints and the title bar do. Called again whenever either changes. }
  hasMin := TyWindowMinSizeHint(AFrame, minSize);   // apart: FPC does not fix the argument order
  TyGtk3SetMinSize(AForm, hasMin, minSize);
  {$ENDIF}
end;

function TySystemButtonGroup(AForm: TCustomForm): TTySystemButtonGroup;
begin
  if TyTestPlatform.Active then Exit(TyTestPlatform.ButtonGroup);
  {$IFDEF LCLCocoa}
  Result := TyCocoaSystemButtonGroup(AForm);
  {$ELSE}
  Result := Default(TTySystemButtonGroup);
  {$ENDIF}
end;

procedure TyPlaceSystemButtons(AForm: TCustomForm; const ARect: TRect);
begin
  if TyTestPlatform.Active then
  begin
    Inc(TyTestPlatform.Placements);
    TyTestPlatform.LastPlacement := ARect;
    TyTestPlatform.LastPlacementForm := AForm;
    Exit;
  end;
  {$IFDEF LCLCocoa}
  TyCocoaPlaceSystemButtons(AForm, ARect);
  {$ENDIF}
end;

function TyTitleDoubleClickAction: TTyTitleDoubleClick;
begin
  if TyTestPlatform.Active then Exit(TyTestPlatform.DoubleClick);
  {$IFDEF LCLCocoa}
  Result := TyCocoaTitleDoubleClick;
  {$ELSE}
  Result := tdcMaximize;
  {$ENDIF}
end;

function TyIsWindowZoomed(AForm: TCustomForm): Boolean;
begin
  if TyTestPlatform.Active then Exit(TyTestPlatform.Zoomed);
  {$IFDEF LCLCocoa}
  Result := TyCocoaIsZoomed(AForm);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

procedure TySetWindowZoomed(AForm: TCustomForm; AZoomed: Boolean);
begin
  if TyTestPlatform.Active then
  begin
    Inc(TyTestPlatform.ZoomRequests);
    TyTestPlatform.Zoomed := AZoomed;
    Exit;
  end;
  {$IFDEF LCLCocoa}
  TyCocoaSetZoomed(AForm, AZoomed);
  {$ENDIF}
end;

function TyMinimizeWindow(AForm: TCustomForm): Boolean;
begin
  if TyTestPlatform.Active then
  begin
    Inc(TyTestPlatform.Minimizes);
    Exit(True);
  end;
  {$IFDEF LCLCocoa}
  Result := TyCocoaMinimize(AForm);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

procedure TyApplyWindowAppearance(AForm: TCustomForm; AShadow, ADark: Boolean);
begin
  if TyTestPlatform.Active then
  begin
    Inc(TyTestPlatform.AppearanceApplies);
    TyTestPlatform.LastShadow := AShadow;
    TyTestPlatform.LastDark := ADark;
    Exit;
  end;
  {$IFDEF LCLCocoa}
  TyCocoaApplyAppearance(AForm, AShadow, ADark);
  {$ENDIF}
end;


{$IFDEF LCLWin32}
{ The scaling TCustomForm.Show does before it shows a form: to its monitor's DPI. No monitor (a
  session with no display attached): the screen's, as Lazarus 5.0's Show has it. }
procedure ScaleAsShowDoes(AForm: TCustomForm);
var
  ppi: Integer;
begin
  if AForm.Monitor <> nil then ppi := AForm.Monitor.PixelsPerInch
  else ppi := Screen.PixelsPerInch;
  if Application.Scaled and AForm.Scaled and (ppi > 0) and (ppi <> AForm.PixelsPerInch) then
    AForm.AutoAdjustLayout(lapAutoAdjustForDPI, AForm.PixelsPerInch, ppi,
      AForm.Width, Round(AForm.Width * ppi / AForm.PixelsPerInch));
end;
{$ENDIF}

procedure TyShowPopupNoActivate(AForm: TCustomForm);
begin
  {$IFDEF LCLWin32}
  { #628: Show activates the window three ways (see TyShowPassive), and a fourth with a control
    in it that can take the focus: the LCL focuses that control as the form comes up, and the
    SetFocus activates the window. So the window goes on screen passive, raised as Show's
    BringToFront raises it, and the LCL's show follows with nothing to focus into. }
  ScaleAsShowDoes(AForm);
  TyWin32ShowNoActivate(AForm, True);
  TyWin32SetVisibleNoFocus(AForm);
  Screen.MoveFormToZFront(AForm);   // the LCL's z-order, as BringToFront
  {$ELSE}
  AForm.Show;
  {$ENDIF}
end;

procedure TyShowPassive(AForm: TCustomForm; ABringToFront: Boolean);
var
  wasForm: TCustomForm;
  wasControl: TWinControl;
begin
  wasForm := Screen.ActiveCustomForm;
  wasControl := Screen.ActiveControl;
  TySetPopupNoActivate(AForm, True);
  {$IFDEF LCLWin32}
  { #615: TCustomForm.Show activates the window, if only for a moment: its ShowWindow(SW_SHOWNORMAL)
    of the hidden window (WS_EX_NOACTIVATE does not stop that), the SetForegroundWindow of its
    BringToFront, and the application window it may make visible, which passes the focus on. The
    form that was active is deactivated meanwhile, and an open popover takes that for a click
    away. So do what Show does without any of them: its scaling to the monitor's DPI, the windows
    put on screen passive first, then the LCL's show of a window that is visible already --
    without its moving the focus to a control in it, a popover's (#720). }
  ScaleAsShowDoes(AForm);
  TyWin32ShowNoActivate(AForm, ABringToFront);
  TyWin32SetVisibleNoFocus(AForm);
  if ABringToFront then Screen.MoveFormToZFront(AForm);   // the LCL's z-order, as BringToFront
  {$ELSE}
  AForm.Show;
  if ABringToFront then AForm.BringToFront;
  {$ENDIF}
  if (wasForm = nil) or (wasForm = AForm) then Exit;
  if Screen.ActiveCustomForm = wasForm then Exit;
  if wasForm.CanFocus then wasForm.SetFocus;
  if (wasControl <> nil) and (wasControl <> Screen.ActiveControl) and wasControl.CanFocus then
    wasControl.SetFocus;
end;

{ ---- the clipboard (#632) ---------------------------------------------------------------- }

procedure TyClipboardWaitFree(AAttempt: Integer);
begin
  {$IFDEF LCLWin32} TyWin32WaitClipboardFree(AAttempt, 250); {$ENDIF}
end;

function TyClipboardTries: Integer;
begin
  {$IFDEF LCLWin32} Result := 4; {$ELSE} Result := 1; {$ENDIF}
end;

function TyClipboardWriteWentIn: Boolean;
begin
  { A write's last step (TClipboard's outermost EndUpdate, private) takes the system clipboard;
    when it cannot, it clears the cache. Inside an Open the formats are counted from the cache,
    not asked of the system (TClipboard.CanReadFromCache), and the Close after it writes nothing,
    as nothing changed. After a failed write the same write can simply be made again. }
  Clipboard.Open;
  try
    Result := Clipboard.FormatCount > 0;
  finally
    Clipboard.Close;
  end;
end;

{ How many tries an operation gets: one plain one when it must not wait. }
function TriesFor(AWait: Boolean): Integer;
begin
  if AWait then Result := TyClipboardTries else Result := 1;
end;

function TyClipboardSetText(const S: string; AWait: Boolean): Boolean;
var
  attempt: Integer;
begin
  Result := False;
  for attempt := 1 to TriesFor(AWait) do
  begin
    if AWait then TyClipboardWaitFree(attempt);
    Inc(TyClipboardAttempts);
    Clipboard.AsText := S;
    Result := TyClipboardWriteWentIn;
    if Result then Exit;
  end;
end;

function TyClipboardGetText(AWait: Boolean): string;
var
  attempt: Integer;
begin
  Result := '';
  for attempt := 1 to TriesFor(AWait) do
  begin
    if AWait then TyClipboardWaitFree(attempt);
    Inc(TyClipboardAttempts);
    Result := Clipboard.AsText;
    if Result <> '' then Exit;
    // empty: busy, or nothing to read? only the first is worth another try
    if not TyClipboardHolds(PredefinedClipboardFormat(pcfText)) then Exit;
  end;
end;

function AskClipboardFormats(AWait: Boolean): TTyClipboardFormats;
var
  attempt, cnt, i: Integer;
  list: PClipboardFormat;
begin
  Result := nil;
  for attempt := 1 to TriesFor(AWait) do
  begin
    if AWait then TyClipboardWaitFree(attempt);
    list := nil;
    cnt := 0;
    Clipboard.SupportedFormats(cnt, list);
    try
      SetLength(Result, cnt);
      for i := 0 to cnt - 1 do Result[i] := list[i];
    finally
      if list <> nil then FreeMem(list);
    end;
    // none: busy, or nothing there? only the first is worth another try
    if (cnt > 0) or not TyClipboardHolds(0) then Exit;
  end;
end;

{$IF DEFINED(LCLGTK2) OR DEFINED(LCLGTK3)}
var
  GPolled: Boolean = False;
  GPolledFormats: TTyClipboardFormats = nil;
  GPolledChanges: Integer = 0;
  GPolledAt: QWord = 0;

{ AChanges: what a list asked for now is to be kept under. }
function PolledFormatsStand(out AChanges: Integer): Boolean;
var
  own: Boolean;
begin
  AChanges := {$IFDEF LCLGTK2}TyGtk2ClipboardChanges{$ELSE}TyGtk3ClipboardChanges{$ENDIF}(own);
  // what this program copied itself LCL answers from memory, and it is there before the display's
  // word about it is
  Result := GPolled and not own and (AChanges = GPolledChanges)
    and (((GPolledFormats <> nil) and (AChanges >= 0)) or (GetTickCount64 - GPolledAt < 1000));
end;
{$ENDIF}

function TyClipboardFormats(AWait: Boolean): TTyClipboardFormats;
{$IF DEFINED(LCLGTK2) OR DEFINED(LCLGTK3)}
var
  changes: Integer;
begin
  if not AWait and PolledFormatsStand(changes) then Exit(Copy(GPolledFormats));
  Result := AskClipboardFormats(AWait);
  if AWait then Exit;
  GPolledFormats := Copy(Result);
  GPolledChanges := changes;
  GPolledAt := GetTickCount64;
  GPolled := True;
end;
{$ELSE}
begin
  Result := AskClipboardFormats(AWait);
end;
{$ENDIF}

function TyClipboardHolds(AFormat: TClipboardFormat): Boolean;
begin
  {$IFDEF LCLWin32}
  Result := TyWin32ClipboardHolds(AFormat);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

function TyClipboardOffersText(AFormatFirst: Boolean): Boolean;
begin
  {$IFDEF LCLWin32}
  Result := TyWin32ClipboardHolds(PredefinedClipboardFormat(pcfText));
  {$ELSE}
  if AFormatFirst then
    Result := Clipboard.HasFormat(CF_TEXT) or (Clipboard.AsText <> '')
  else
    Result := Clipboard.AsText <> '';
  {$ENDIF}
end;

initialization
  TyHostPaletteProbe := @LclPaletteProbe;
end.
