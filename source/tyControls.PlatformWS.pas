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

{ A child on a picture before the window can report its client origin. }
function TyUnmappedOffset(AControl, AHost: TControl; out AOffset: TPoint): Boolean; inline;

{ BGRA's Draw, compositing over what is already on the canvas. AOpaque ignores
  the bitmap's alpha. Neither draw may clear pixels outside the bitmap.
  On Win32 a bitmap laid over the canvas at its own size goes the way of a painter's layer
  (TyDrawLayer), which gives the same pixels: BGRA's way makes two bitmaps for it each time, a
  tenth of a millisecond for an icon (#652), and leaves its system object with the bitmap. }
procedure TyDrawBitmap(ACanvas: TCanvas; ABitmap: TBGRACustomBitmap;
  AX, AY: Integer; AOpaque: Boolean); overload;
procedure TyDrawBitmap(ACanvas: TCanvas; ABitmap: TBGRACustomBitmap;
  const ADst: TRect; AOpaque: Boolean); overload;

{ What a TTyPainter draws on, and the way between it and the canvas (#626). On Win32 the layer's
  memory is kept from paint to paint and no system object is made for one (tyControls.Win32Layer);
  elsewhere it is a TBGRABitmap like any other. }

{ A clear bitmap to draw one paint on. The caller frees it. }
function TyNewLayer(AWidth, AHeight: Integer): TBGRABitmap;
{ ALayer put on the canvas over what is there, as TyDrawBitmap(..., False) puts it. ALayer is
  not changed. }
procedure TyDrawLayer(ACanvas: TCanvas; ALayer: TBGRACustomBitmap; AX, AY: Integer);
{ Fills ALayer with what the canvas holds under it, its corner at AX, AY, opaque. False when the
  canvas does not give its pixels -- a printer, a metafile, every widgetset but Win32. }
function TyReadUnderLayer(ACanvas: TCanvas; AX, AY: Integer; ALayer: TBGRABitmap): Boolean;

{ ABmp as a cache keeps it (#681). The caller hands ABmp over and gets the bitmap to keep, which
  may be another one. On Win32 every TBGRABitmap holds a system object and a page of memory,
  however small it is, and there it comes back with its pixels in ordinary memory and no system
  object until somebody asks for its Bitmap or Canvas; elsewhere it is ABmp. }
function TyPictureToKeep(ABmp: TBGRABitmap): TBGRABitmap;

procedure TyRegisterCustomControlWidgetset(AClass: TComponentClass);
procedure TyRegisterFormWidgetset(AClass: TComponentClass);
{ Before mapping a form, give its widgetset a chance to prepare a modal handle. }
procedure TyPrepareModalWindow(AForm: TCustomForm); inline;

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

{ True on widgetsets that resolve the LCL system colours (clWindow / clWindowText / clHighlight)
  from the LIVE desktop palette, which makes reading them a legitimate appearance probe.

  Qt5/Qt6 map them onto QPalette and drop their cache on the application palette change, so they
  track a Plasma colour-scheme switch. GTK2 does read the real GTK style -- but only once, when
  the widgetset is constructed; the 'style-set' callbacks that would refresh it are compiled only
  under EventTrace, so the values freeze at startup. GTK3 leaves several entries hardcoded and
  says so itself ("SOME SYSCOLORS ARE STILL HARDCODED"). Win32 and Cocoa have authoritative
  probes of their own and never need this. So: Qt only. }
function TySysColorsTrackDesktop: Boolean;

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

{ Reposition a form during a MANUAL title-bar drag -- the non-WM path taken off Win32 (Cocoa/Qt5,
  and a modal GTK2 dialog whose WM refuses to interactively move it). Repositions immediately on
  every widgetset EXCEPT GTK2, where the moves are rate-limited: a modal dialog moves via a per-move
  gtk_window_move and an animating compositor eases each one, so one commit per mouse-move would crawl.
  Call TyDragMoveFlush at drag end to land the final (possibly deferred) position; it is a no-op off
  GTK2. Keeps the widgetset conditional here in the facade instead of in the chrome engine. }
procedure TyDragMoveForm(AForm: TCustomForm; ALeft, ATop: Integer);
procedure TyDragMoveFlush(AForm: TCustomForm);

{ Win32 non-client resize band for a borderless self-drawn form (Aero snap / edge resize). No-op
  off Win32. }
procedure TyNcApplyResize(AForm: TCustomForm; AResizable: Boolean;
  ABorderZone, ACaptionHeight: Integer; AMaximized, AAllowMaximize: Boolean;
  ANoFrame: Boolean = False);
procedure TyNcBeginTopResize(AForm: TCustomForm);
procedure TyNcSetEdgePassthrough(AControl: TWinControl; AZone: Integer; AEnabled: Boolean);
{ #375. The form's WINDOW rect. On Win32 the window's own rect: the LCL's size of a form is the
  window less the frame the window's styles imply, and it can lag the window (the LCL reads it
  only on WM_SIZE), so it cannot stand in for the window's. BoundsRect elsewhere, with no handle
  and for an embedded form. }
function TyNcFormWindowRect(AForm: TCustomForm): TRect;
{ #375. Put the form's window exactly on ARect, a TyNcFormWindowRect: through SetBounds, with the
  frame of the window's current styles taken off (the LCL adds it back). Constraints apply, in
  the LCL's units, as to any SetBounds. Elsewhere BoundsRect := ARect. }
procedure TyNcSetFormWindowRect(AForm: TCustomForm; const ARect: TRect);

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
  raises it first. On Win32 the window is never activated, not even for a moment (#615), and
  comes to the front of the z-order only with ABringToFront; elsewhere showing it raises it. }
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
  of LCL's. A caller that must not wait either passes AWait = False: one plain try. Off Windows
  nothing changes, the polls included: one try, as LCL makes it.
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
  was, the read gives ''. An operation can make several such calls.
  Known and accepted: an empty text on the clipboard (the format there, no characters in it) is
  read 4 times. TyClipboardWriteWentIn reads TClipboard's cache, so an application that has set
  Clipboard.OnRequest (AsText := then does nothing) gets a wrong answer from it. }
procedure TyClipboardWaitFree(AAttempt: Integer);
function TyClipboardTries: Integer;
function TyClipboardWriteWentIn: Boolean;
function TyClipboardSetText(const S: string; AWait: Boolean = True): Boolean;
function TyClipboardGetText(AWait: Boolean = True): string;
function TyClipboardHolds(AFormat: TClipboardFormat): Boolean;
function TyClipboardOffersText(AFormatFirst: Boolean = True): Boolean;

var
  { TEST SEAM: how many times TyClipboardSetText / TyClipboardGetText made LCL's call. }
  TyClipboardAttempts: Integer = 0;

implementation

uses
  SysUtils   // anchor: keeps the list well-formed when no widgetset branch below is live
  {$IFDEF LCLWin32}, tyControls.Win32WS, tyControls.Win32Layer {$ENDIF}
  {$IF DEFINED(LCLQt5) OR DEFINED(LCLQt6)}, tyControls.QtWS {$IFEND}
  {$IFDEF LCLGTK2}, tyControls.Gtk2WS {$ENDIF}
  {$IFDEF LCLGTK3}, tyControls.Gtk3WS {$ENDIF}
  {$IFDEF LCLCocoa}, tyControls.CocoaWS {$ENDIF}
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

function TyNewLayer(AWidth, AHeight: Integer): TBGRABitmap;
begin
  {$IFDEF LCLWin32}
  Result := TTyWin32Layer.CreateLayer(AWidth, AHeight);
  {$ELSE}
  Result := TBGRABitmap.Create(AWidth, AHeight);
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

function TyPictureToKeep(ABmp: TBGRABitmap): TBGRABitmap;
begin
  {$IFDEF LCLWin32}
  try
    Result := TTyWin32Picture.CreateCopy(ABmp);
  finally
    ABmp.Free;
  end;
  {$ELSE}
  Result := ABmp;
  {$ENDIF}
end;

procedure TyRegisterCustomControlWidgetset(AClass: TComponentClass);
begin
  {$IFDEF LCLGTK3} TyGtk3RegisterCustomControl(AClass); {$ENDIF}
end;

procedure TyRegisterFormWidgetset(AClass: TComponentClass);
begin
  {$IFDEF LCLGTK3} TyGtk3RegisterForm(AClass); {$ENDIF}
end;

procedure TyPrepareModalWindow(AForm: TCustomForm);
begin
  {$IFDEF LCLGTK3} TyGtk3PrepareModalWindow(AForm); {$ENDIF}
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

procedure TyNcApplyResize(AForm: TCustomForm; AResizable: Boolean;
  ABorderZone, ACaptionHeight: Integer; AMaximized, AAllowMaximize: Boolean; ANoFrame: Boolean);
begin
  {$IFDEF LCLWin32}
  TyWin32ApplyNcResize(AForm, AResizable, ABorderZone, ACaptionHeight, AMaximized, AAllowMaximize, ANoFrame);
  {$ENDIF}
end;

procedure TyNcBeginTopResize(AForm: TCustomForm);
begin
  {$IFDEF LCLWin32} TyWin32BeginTopResize(AForm); {$ENDIF}
end;

procedure TyNcSetEdgePassthrough(AControl: TWinControl; AZone: Integer; AEnabled: Boolean);
begin
  {$IFDEF LCLWin32} TyWin32SetEdgePassthrough(AControl, AZone, AEnabled); {$ENDIF}
end;

function TyNcFormWindowRect(AForm: TCustomForm): TRect;
begin
  {$IFDEF LCLWin32}
  if TyWin32FormWindowRect(AForm, Result) then Exit;
  {$ENDIF}
  Result := AForm.BoundsRect;
end;

procedure TyNcSetFormWindowRect(AForm: TCustomForm; const ARect: TRect);
var fw, fh: Integer;
begin
  fw := 0;
  fh := 0;
  {$IFDEF LCLWin32} TyWin32FormFrame(AForm, fw, fh); {$ENDIF}
  AForm.SetBounds(ARect.Left, ARect.Top, ARect.Right - ARect.Left - fw, ARect.Bottom - ARect.Top - fh);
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

{ ---- the system's window frame --------------------------------------------------------------- }

procedure TyResetTestPlatform;
begin
  TyTestPlatform := Default(TTyTestPlatform);
end;

function TyControlDeviceScale(AControl: TControl): Double;
begin
  if TyTestPlatform.Active and (TyTestPlatform.DeviceScale > 0) then
    Exit(TyTestPlatform.DeviceScale);
  if AControl = nil then Exit(1);
  Result := AControl.GetCanvasScaleFactor;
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
    put on screen passive first, then the LCL's show of a window that is visible already. }
  ScaleAsShowDoes(AForm);
  TyWin32ShowNoActivate(AForm, ABringToFront);
  AForm.Visible := True;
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

end.
