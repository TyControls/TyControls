unit tyControls.Gtk3WS;
{$mode objfpc}{$H+}

{ GTK3-only widgetset helpers. The whole unit is gated on {$IFDEF LCLGTK3}: on every other build it
  is an EMPTY unit (no code, no cross-platform stubs) -- tyControls.PlatformWS references these
  functions only from inside its own {$IFDEF LCLGTK3}, so nothing off GTK3 ever names them.

  Keep the GTK3 widgetset internals and the native Cairo context here.

  GTK3 needs Lazarus 5.0. Before it the LCL's GTK3 backend shows a form in 200 x 200 first and lays
  it out in that, lets no control be smaller than 46 pixels (#640), repaints the whole window for
  every blink of a caret (#641) and cuts off what an input method commits; none of that can be
  put right from outside it. }

interface

{$IFDEF LCLGTK3}
uses LCLVersion, Classes, Types, Forms, Controls, Graphics, BGRABitmapTypes, tyControls.Types;

{$IF LCL_FULLVERSION < 5000000}
  {$FATAL TyControls needs Lazarus 5.0 or later for GTK3. With an older Lazarus use GTK2, Qt5 or Qt6.}
{$ENDIF}

procedure TyGtk3DrawBitmap(ACanvas: TCanvas; ABitmap: TBGRACustomBitmap;
  AX, AY: Integer; AOpaque: Boolean); overload;
procedure TyGtk3DrawBitmap(ACanvas: TCanvas; ABitmap: TBGRACustomBitmap;
  const ADst: TRect; AOpaque: Boolean); overload;
function TyGtk3CanCopyLayerGround(ACanvas: TCanvas): Boolean;
function TyGtk3CopyLayerGround(ACanvas: TCanvas; const ARect: TRect; ALayer: TBGRACustomBitmap): Boolean;
function TyGtk3UnmappedOffset(AControl, AHost: TControl; out AOffset: TPoint): Boolean;

{ How often the clipboard has had another owner since the first call, -1 when the display cannot
  be relied on to tell. AOwn: this program owns it. }
function TyGtk3ClipboardChanges(out AOwn: Boolean): Integer;

{ Brush patterns on ADC start at its origin (TySetPatternOrigin). }
procedure TyGtk3SetPatternOrigin(ADC: HDC);

procedure TyGtk3RegisterCustomControl(AClass: TComponentClass);
procedure TyGtk3RegisterForm(AClass: TComponentClass);
procedure TyGtk3PrepareModalWindow(AForm: TCustomForm);

{ Begin a WM-driven interactive move of AForm's window (mouse-DOWN, button held). Returns True when
  the system move started -- the caller must NOT then reposition by hand. }
function TyGtk3StartSystemMove(AForm: TCustomForm): Boolean;

{ Input-only resize edges over the client of a top-level window (#304). A press there is the
  window manager's resize, or a modal form's own through AOnMouse (#325). }
function TyGtk3SetResizeEdges(AForm: TCustomForm; AZone: Integer;
  AOnMouse: TTyEdgeMouseEvent): TTyEdgeZoneMode;

{ #325. Tell the window manager the smallest AForm's window may be resized to (AHas), or that
  there is no such size (not AHas). LCL-GTK3 gives a borderless form no geometry hint of its own. }
procedure TyGtk3SetMinSize(AForm: TCustomForm; AHas: Boolean; const ASize: TSize);

{ True when this GTK3 build is running under a Wayland compositor. }
function TyGtk3IsWayland: Boolean;
{ #657: GTK's gtk-enable-animations; True without a display. }
function TyGtk3AnimationsOn: Boolean;

{ Self-painted popups supply their own alpha. Menus and dropdowns need a
  rounded clip after their children draw. Both paths are Wayland-only. }
procedure TyGtk3BeginPopupPaint(AForm: TCustomForm);
function TyGtk3ApplyPopupCorners(AForm: TCustomForm; ARadius: Integer): Boolean;

{ Report the custom caret to the focused GTK input context. Before the first
  paint an editor may already know the insertion point but not its height. }
procedure TyGtk3ImeUpdateCaret(AOnFocus: Boolean = False; AControl: TWinControl = nil;
  AX: Integer = 0; AY: Integer = 0);

{ The FULL input-method commit the GTK3 backend just delivered, when the string the control got
  through UTF8KeyPress was a truncated (TUTF8Char = String[7]) copy of it; '' otherwise. LCL-GTK3's
  IM leaves the whole composed string in TGtk3WidgetSet.IMCommitStr; the control reads it here. }
function TyGtk3TakeImeCommit(const ATruncated: string): string;

{ Before Show, hand pointer capture from a bar to its dropdown or anchor
  a context menu at the point supplied to PopUp. }
procedure TyGtk3PrepareMenuPopup(APopup: TCustomForm; AOwner: TComponent;
  const APoint: TPoint; ARightToLeft: Boolean);

{ Anchor APopup under AAnchor (drop below) via gdk_window_move_to_rect, so the compositor places it
  by the anchor. Call BEFORE Show. }
procedure TyGtk3MakePopup(APopup: TCustomForm; AAnchor: TControl);

{ The core the AAnchor overload builds on: anchor APopup to AParent's GdkWindow at an anchor rect
  ALREADY in AParent's client coords (never screen coords, which Wayland refuses). AMode picks
  drop-below vs fly-out-to-a-side. }
procedure TyGtk3MakePopupRect(APopup, AParent: TCustomForm; const AAnchorInParent: TRect;
  AMode: TTyPopupAnchorMode = pamBelow);

{ Drop the grab a mapped popup left behind (on hide) -- an idle-time Hide has no input event to
  release it, so the pointer stays captured by the vanished surface. }
procedure TyGtk3ReleasePopupGrab(APopup: TCustomForm);

{ Watch for presses outside APopup. A dropdown takes a seat grab. A menu relies on
  LCL's own GTK grab and counts its whole cascade (AGroupId) and bar (AExcludeCtl)
  as inside, so the bar can switch between menus. }
procedure TyGtk3GrabPopup(APopup: TCustomForm; AOnDismiss: TNotifyEvent; AGroupId: Pointer = nil;
  ASeatGrab: Boolean = True; AExcludeCtl: TWinControl = nil);
{$ENDIF}

implementation

{$IFDEF LCLGTK3}
uses
  SysUtils, Math, LCLMessageGlue, LazGtk3, LazGdk3, LazGLib2, LazGObject2, LazCairo1,
  LCLIntf, LCLType, WSLCLClasses, gtk3int, gtk3procs, gtk3widgets, gtk3objects, gtk3wscontrols, gtk3wsforms,
  tyControls.Menu, tyControls.TextMenu, tyControls.PlatformWS;   // implementation-section cycle, legal

procedure TyGtk3DrawBitmap(ACanvas: TCanvas; ABitmap: TBGRACustomBitmap;
  AX, AY: Integer; AOpaque: Boolean);
begin
  TyGtk3DrawBitmap(ACanvas, ABitmap, Bounds(AX, AY, ABitmap.Width, ABitmap.Height), AOpaque);
end;

procedure TyGtk3DrawBitmap(ACanvas: TCanvas; ABitmap: TBGRACustomBitmap;
  const ADst: TRect; AOpaque: Boolean);
var
  cr: Pcairo_t;
  copyMode: Boolean;
begin
  if (ABitmap.Width = 0) or (ABitmap.Height = 0) or (ADst.Left = ADst.Right)
    or (ADst.Top = ADst.Bottom) or (ACanvas.Handle = 0) then Exit;
  cr := TGtk3DeviceContext(ACanvas.Handle).pcr;
  if cr = nil then Exit;
  { LCL's copy pen leaves SOURCE on the DC. BGRA uses cairo_paint with that operator:
    a transparent pixel replaces the backdrop, exposing the desktop on Wayland. Even
    an opaque base is transparent OUTSIDE the source bitmap, up to the current clip.
    Composite both draws over the destination and leave the caller's DC as it was. }
  copyMode := cairo_get_operator(cr) = CAIRO_OPERATOR_SOURCE;
  if copyMode then cairo_set_operator(cr, CAIRO_OPERATOR_OVER);
  try
    ABitmap.Draw(ACanvas, ADst, AOpaque);
  finally
    if copyMode then cairo_set_operator(cr, CAIRO_OPERATOR_SOURCE);
  end;
  { Only BGRA's opaque path calls Changed on GTK3. For a bitmap canvas this
    invalidates the cached raw pixels before the next read. }
  if not AOpaque then ACanvas.Changed;
end;

{ Read from the active group, including the buffer of a native X11 child.
  GdkWindow readback misses pending draws and a bitmap has no window at all. }
function LayerSource(ACanvas: TCanvas): Pcairo_surface_t;
var
  cr: Pcairo_t;
  surface: Pcairo_surface_t;
  matrix: Tcairo_matrix_t;
begin
  Result := nil;
  if (ACanvas = nil) or (ACanvas.Handle = 0) then Exit;
  cr := TGtk3DeviceContext(ACanvas.Handle).pcr;
  if (cr = nil) or (cairo_status(cr) <> CAIRO_STATUS_SUCCESS) then Exit;
  surface := cairo_get_group_target(cr);
  if (surface = nil) or not (cairo_surface_get_type(surface) in
    [CAIRO_SURFACE_TYPE_IMAGE, CAIRO_SURFACE_TYPE_XLIB, CAIRO_SURFACE_TYPE_XCB]) then Exit;
  cairo_get_matrix(cr, @matrix);
  if (matrix.xx <> 1) or (matrix.yy <> 1) or (matrix.xy <> 0) or (matrix.yx <> 0) then Exit;
  Result := surface;
end;

function TyGtk3CanCopyLayerGround(ACanvas: TCanvas): Boolean;
begin
  Result := LayerSource(ACanvas) <> nil;
end;

function TyGtk3CopyLayerGround(ACanvas: TCanvas; const ARect: TRect; ALayer: TBGRACustomBitmap): Boolean;
var
  cr: Pcairo_t;
  source, image: Pcairo_surface_t;
  pt: TPoint;
  x, y: Integer;
  row: PBGRAPixel;
  argb: Cardinal;
begin
  Result := False;
  if (ALayer = nil) or (ALayer.Width <= 0) or (ALayer.Height <= 0)
    or (ALayer.Width <> ARect.Right - ARect.Left) or (ALayer.Height <> ARect.Bottom - ARect.Top)
    or (ALayer.Data <> ALayer.ScanLine[0]) then Exit;
  source := LayerSource(ACanvas);
  if source = nil then Exit;
  pt := ARect.TopLeft;
  if not LPtoDP(ACanvas.Handle, pt, 1) then Exit;
  image := cairo_image_surface_create_for_data(ALayer.DataByte, CAIRO_FORMAT_ARGB32,
    ALayer.Width, ALayer.Height, ALayer.Width * 4);
  try
    cr := cairo_create(image);
    try
      cairo_set_operator(cr, CAIRO_OPERATOR_SOURCE);
      cairo_set_source_surface(cr, source, -pt.X, -pt.Y);
      cairo_paint(cr);
      if cairo_status(cr) <> CAIRO_STATUS_SUCCESS then Exit;
    finally
      cairo_destroy(cr);
    end;
    cairo_surface_flush(image);
  finally
    cairo_surface_destroy(image);
  end;
  { Text drawn on its opaque ground gets the same subpixel coverage as in a
    single pass. Leave translucent pixels empty so their alpha is applied once. }
  for y := 0 to ALayer.Height - 1 do
  begin
    row := ALayer.ScanLine[y];
    for x := 0 to ALayer.Width - 1 do
    begin
      argb := PCardinal(@row[x])^;
      if argb shr 24 = 255 then
        row[x] := BGRA(Byte(argb shr 16), Byte(argb shr 8), Byte(argb))
      else
        row[x] := BGRAPixelTransparent;
    end;
  end;
  ALayer.InvalidateBitmap;
  Result := True;
end;

{ GTK3 cannot translate every child to the top-level window before it is
  shown. ClientOrigin may be (0,0) halfway across the picture. Sample the
  backdrop at the child's layout position until it has a mapped window. }
function TyGtk3UnmappedOffset(AControl, AHost: TControl; out AOffset: TPoint): Boolean;
begin
  Result := (AHost is TWinControl) and not TWinControl(AHost).Showing;
  if not Result then Exit;
  AOffset := Point(0, 0);
  while AControl <> AHost do
  begin
    if AControl = nil then Exit(False);
    Inc(AOffset.X, AControl.Left);
    Inc(AOffset.Y, AControl.Top);
    AControl := AControl.Parent;
  end;
end;

{ The native GtkWidget behind an LCL handle. Under GTK3 the Handle is a
  TGtk3Widget INSTANCE that owns the widget, so a raw cast would read an object header as a widget. }
function Gtk3NativeWidget(AControl: TWinControl): PGtkWidget;
begin
  Result := nil;
  if (AControl = nil) or (not AControl.HandleAllocated) then Exit;
  Result := TGtk3Widget(AControl.Handle).Widget;
end;

function TyGtk3IsWayland: Boolean;
begin
  { The backend already knows, and it is the same answer its own window-creation code branches on. }
  Result := (GTK3WidgetSet <> nil) and GTK3WidgetSet.IsWayland;
end;

type
  TTyGtk3Handle = TLCLHandle;

  { An XID request (e.g. from XIM on focus) can turn a layout into a native
    X11 child window. GDK buffers toplevel frames only, so the parent's
    background can become visible before GTK paints its pages or scrollbars. }
  TTyGtk3CustomControl = class(TGtk3CustomControl)
  public
    function GtkEventPaint(Sender: PGtkWidget; AContext: Pcairo_t): Boolean; override; cdecl;
  end;
  TTyGtk3WSCustomControl = class(TGtk3WSCustomControl)
  published
    class function CreateHandle(const AWinControl: TWinControl;
      const AParams: TCreateParams): TTyGtk3Handle; override;
  end;

function TTyGtk3CustomControl.GtkEventPaint(Sender: PGtkWidget; AContext: Pcairo_t): Boolean; cdecl;
var
  win: PGdkWindow;
  frame: PGdkDrawingContext;
  handled: gboolean;
begin
  win := gtk_widget_get_window(Sender);
  frame := gdk_cairo_get_drawing_context(AContext);
  if (frame = nil) or (win = nil) or (gdk_drawing_context_get_window(frame) <> win)
    or not gdk_window_has_native(win) or (gdk_window_get_window_type(win) <> GDK_WINDOW_CHILD)
    or (cairo_get_group_target(AContext) <> cairo_get_target(AContext)) then
    Exit(inherited GtkEventPaint(Sender, AContext));

  { LCL paints before GTK dispatches draw to the children. Run the whole
    signal in a clipped group on the original drawing context so GTK still
    filters native descendants. The changed group target sends the inner
    call to inherited. Consume the outer signal to avoid painting twice. }
  cairo_push_group(AContext);
  if cairo_status(AContext) <> CAIRO_STATUS_SUCCESS then Exit(False);
  try
    handled := False;
    g_signal_emit_by_name(PGObject(Sender), 'draw', [AContext, @handled]);
  finally
    cairo_pop_group_to_source(AContext);
  end;
  cairo_paint(AContext);
  Result := True;
end;

class function TTyGtk3WSCustomControl.CreateHandle(const AWinControl: TWinControl;
  const AParams: TCreateParams): TTyGtk3Handle;
begin
  if csDesigning in AWinControl.ComponentState then
    Exit(inherited CreateHandle(AWinControl, AParams));
  Result := TTyGtk3Handle(TTyGtk3CustomControl.Create(AWinControl, AParams));
end;

procedure TyGtk3RegisterCustomControl(AClass: TComponentClass);
var
  display: PGdkDisplay;
begin
  display := gdk_display_get_default;
  if (display <> nil) and (g_type_name(PGTypeInstance(display)^.g_class^.g_type) = 'GdkX11Display') then
    RegisterWSComponent(AClass, TTyGtk3WSCustomControl);
end;

{ LCL-GTK3 chooses GTK_WINDOW_POPUP for bsNone on Wayland. Once a dialog has
  that role its parent makes it an xdg_popup, which cannot start a system move.
  Ask for a toplevel at creation and turn off GTK's decorations before mapping.
  Only the two widgetset calls see this style. Going through the BorderStyle
  setter would change the caption buttons and recreate the handle. }
type
  TFormAccess = class(TCustomForm);
  TTyGtk3WSForm = class(TGtk3WSForm)
  published
    class function CreateHandle(const AWinControl: TWinControl;
      const AParams: TCreateParams): TTyGtk3Handle; override;
    class procedure ShowHide(const AWinControl: TWinControl); override;
  end;

function IsBorderlessModal(F: TCustomForm): Boolean;
begin
  Result := (fsModal in F.FormState) and (F.BorderStyle = bsNone)
    and (F.Parent = nil) and (F.ParentWindow = 0) and not (csDesigning in F.ComponentState);
end;

class function TTyGtk3WSForm.CreateHandle(const AWinControl: TWinControl;
  const AParams: TCreateParams): TTyGtk3Handle;
var
  f: TFormAccess;
  widget: PGtkWidget;
begin
  f := TFormAccess(AWinControl);
  if not IsBorderlessModal(f) then Exit(inherited CreateHandle(AWinControl, AParams));
  f.FFormBorderStyle := bsSizeable;
  try
    Result := inherited CreateHandle(AWinControl, AParams);
  finally
    f.FFormBorderStyle := bsNone;
  end;
  if Result <> 0 then
  begin
    widget := TGtk3Widget(Result).Widget;
    gtk_window_set_decorated(PGtkWindow(widget), False);
    { The temporary style also skipped LCL's bsNone CSD announcement. Without
      it KWin adds a server title bar even when GtkWindow.decorated is false. }
    if gtk_widget_get_realized(widget) then
      gdk_wayland_window_announce_csd(gtk_widget_get_window(widget));
  end;
end;

class procedure TTyGtk3WSForm.ShowHide(const AWinControl: TWinControl);
var
  f: TFormAccess;
begin
  f := TFormAccess(AWinControl);
  if not IsBorderlessModal(f) then
  begin
    inherited ShowHide(AWinControl);
    Exit;
  end;
  { ShowHide otherwise treats it as a menu and drops native modality. }
  f.FFormBorderStyle := bsSizeable;
  try
    inherited ShowHide(AWinControl);
  finally
    f.FFormBorderStyle := bsNone;
  end;
end;

procedure TyGtk3RegisterForm(AClass: TComponentClass);
begin
  if TyGtk3IsWayland then RegisterWSComponent(AClass, TTyGtk3WSForm);
end;

procedure TyGtk3PrepareModalWindow(AForm: TCustomForm);
var
  w: PGtkWidget;
begin
  { ShowModal recreates an existing handle for pmNone only. With a popup
    parent it may still be a popup. Replace it before the first map. }
  if not IsBorderlessModal(AForm) or AForm.Showing or not AForm.HandleAllocated
    or not AForm.HandleObjectShouldBeVisible or not TyGtk3IsWayland then Exit;
  w := Gtk3NativeWidget(AForm);
  if (w <> nil) and Gtk3IsGtkWindow(PGObject(w))
    and (gtk_window_get_window_type(PGtkWindow(w)) = GTK_WINDOW_POPUP) then
    RecreateWnd(AForm);
end;

var
  GClipboardChanges: Integer = 0;
  GClipboardWatched: Boolean = False;

procedure ClipboardHasNewOwner({%H-}AClipboard, {%H-}AEvent, {%H-}AData: gpointer); cdecl;
begin
  Inc(GClipboardChanges);
end;

procedure TyGtk3SetPatternOrigin(ADC: HDC);
var
  dc: TGtk3DeviceContext absolute ADC;
  p, w: TPoint;
begin
  { The LCL adds a DC's origin to the coordinates itself, and Cairo, which counts a pattern from the
    origin of its own matrix, never hears of it. So the matrix is moved and the DC's origin taken
    back by as much: every coordinate stays where it was. }
  if GetMapMode(ADC) <> MM_TEXT then Exit;
  p := Point(0, 0);
  LPtoDP(ADC, p, 1);
  if (p.X = 0) and (p.Y = 0) then Exit;
  GetWindowOrgEx(ADC, @w);
  cairo_translate(dc.pcr, p.X, p.Y);
  SetWindowOrgEx(ADC, w.X + p.X, w.Y + p.Y, nil);
end;

// (the LCL's own declaration takes the atom itself, which is an empty record there)
function SelectionOwner(ASelection: PGdkAtom): PGdkWindow; cdecl;
  external LazGdk3_library name 'gdk_selection_owner_get';

function TyGtk3ClipboardChanges(out AOwn: Boolean): Integer;
var
  selection: PGdkAtom;
  owner: PGdkWindow;
begin
  selection := gdk_atom_intern('CLIPBOARD', False);
  owner := SelectionOwner(selection);
  // GDK knows another program's window too once it has spoken to it
  AOwn := (owner <> nil) and (gdk_window_get_window_type(owner) <> GDK_WINDOW_FOREIGN);
  if not GClipboardWatched then
    g_signal_connect_data(PGObject(gtk_clipboard_get(selection)), 'owner-change',
      TGCallback(@ClipboardHasNewOwner), nil, nil, G_CONNECT_DEFAULT);
  GClipboardWatched := True;
  Result := GClipboardChanges;
  // (under Wayland nobody has checked that every change is told)
  if TyGtk3IsWayland or not gdk_display_supports_selection_notification(gdk_display_get_default) then
    Result := -1;
end;

function TyGtk3AnimationsOn: Boolean;
const
  Name = 'gtk-enable-animations';
var
  settings: PGtkSettings;
  v: TGValue;
begin
  Result := True;
  settings := gtk_settings_get_default;
  if settings = nil then Exit;
  if g_object_class_find_property(
    PGObjectClass(PGObject(settings)^.g_type_instance.g_class), Name) = nil then Exit;
  FillChar(v{%H-}, SizeOf(v), 0);
  g_value_init(@v, G_TYPE_BOOLEAN);
  g_object_get_property(PGObject(settings), Name, @v);
  Result := g_value_get_boolean(@v);
  g_value_unset(@v);
end;

function TyGtk3StartSystemMove(AForm: TCustomForm): Boolean;
var
  W, Top: PGtkWidget;
  P: TPoint;
begin
  { Hand the drag to the window manager instead of writing Left/Top per mouse-move, which the WM
    clamps to the whole-screen bounding box. }
  Result := False;
  W := Gtk3NativeWidget(AForm);
  if W = nil then Exit;
  Top := gtk_widget_get_toplevel(W);
  if (Top = nil) or (not Gtk3IsGtkWindow(PGObject(Top))) then Exit;
  { A parentless GTK_WINDOW_POPUP can still be the main xdg_toplevel. }
  P := Mouse.CursorPos;   // LCL screen coords == root-window coords
  gtk_window_begin_move_drag(PGtkWindow(Top), 1, P.X, P.Y, gtk_get_current_event_time());
  Result := True;
end;

{ #304. LCL-GTK3 sizes the GtkWindow by the form's Width / Height. An inset
  would cost client space. Put input-only GDK windows over the eight edges
  instead. They have cursors and receive presses but never paint or change
  the allocation of the children. GTK keeps a drag started in a child there. }
type
  TGtkEdge = GDK_WINDOW_EDGE_NORTH_WEST..GDK_WINDOW_EDGE_SOUTH_EAST;
  TTyGtk3Edges = class
    Form: TCustomForm;
    ConfigureId: gulong;
    Zone: Integer;
    Windows: array[TGtkEdge] of PGdkWindow;
    OnMouse: TTyEdgeMouseEvent;
    Dragging: Boolean;   // #325: the form's own resize is under way (no window manager resize)
    procedure Layout(Host: PGtkWidget);
    procedure Clear(Host: PGtkWidget);
    function Ask(Host: PGtkWidget; AKind: TTyEdgeMouse; AEdge: PGdkWindow;
      AX, AY, ARootX, ARootY: gdouble): TTyWindowEdges;
  end;

const
  EdgeDataKey = 'tycontrols-resize-edges';
  MinSizeDataKey = 'tycontrols-min-size';   // #325: a minimum size of ours is on the window
  EdgeCursors: array[TGtkEdge] of TGdkCursorType = (
    GDK_TOP_LEFT_CORNER, GDK_TOP_SIDE, GDK_TOP_RIGHT_CORNER,
    GDK_LEFT_SIDE, GDK_RIGHT_SIDE,
    GDK_BOTTOM_LEFT_CORNER, GDK_BOTTOM_SIDE, GDK_BOTTOM_RIGHT_CORNER);

procedure TTyGtk3Edges.Layout(Host: PGtkWidget);
var
  Top: PGtkWidget;
  Parent: PGdkWindow;
  W, H, L, R, T, B: Integer;

  procedure Place(Edge: TGtkEdge; X1, Y1, X2, Y2: Integer);
  var
    Attr: TGdkWindowAttr;
  begin
    if (X1 >= X2) or (Y1 >= Y2) then
    begin
      if Windows[Edge] <> nil then gdk_window_hide(Windows[Edge]);
      Exit;
    end;
    if Windows[Edge] = nil then
    begin
      Attr := Default(TGdkWindowAttr);
      Attr.window_type := GDK_WINDOW_CHILD;
      Attr.wclass := GDK_INPUT_ONLY;
      // the release and the held-button motion: a modal form resizes itself (#325) through the
      // press's implicit grab on this window
      Attr.event_mask := (1 shl Ord(GDK_BUTTON_PRESS_MASK)) or (1 shl Ord(GDK_BUTTON_RELEASE_MASK))
        or (1 shl Ord(GDK_BUTTON1_MOTION_MASK));
      Attr.x := X1;
      Attr.y := Y1;
      Attr.width := X2 - X1;
      Attr.height := Y2 - Y1;
      Attr.cursor := gdk_cursor_new_for_display(gdk_window_get_display(Parent), EdgeCursors[Edge]);
      Windows[Edge] := gdk_window_new(Parent, @Attr, [GDK_WA_X, GDK_WA_Y, GDK_WA_CURSOR]);
      if Attr.cursor <> nil then g_object_unref(Attr.cursor);
      gtk_widget_register_window(Host, Windows[Edge]);
    end
    else
      gdk_window_move_resize(Windows[Edge], X1, Y1, X2 - X1, Y2 - Y1);
    gdk_window_show(Windows[Edge]);
  end;

begin
  if not gtk_widget_get_mapped(Host) then Exit;
  Top := gtk_widget_get_toplevel(Host);
  Parent := gtk_widget_get_window(Top);
  W := gtk_widget_get_allocated_width(Top);
  H := gtk_widget_get_allocated_height(Top);
  L := Min(Zone, W);
  R := Max(L, W - Zone);
  T := Min(Zone, H);
  B := Max(T, H - Zone);
  Place(GDK_WINDOW_EDGE_NORTH_WEST, 0, 0, L, T);
  Place(GDK_WINDOW_EDGE_NORTH, L, 0, R, T);
  Place(GDK_WINDOW_EDGE_NORTH_EAST, R, 0, W, T);
  Place(GDK_WINDOW_EDGE_WEST, 0, T, L, B);
  Place(GDK_WINDOW_EDGE_EAST, R, T, W, B);
  Place(GDK_WINDOW_EDGE_SOUTH_WEST, 0, B, L, H);
  Place(GDK_WINDOW_EDGE_SOUTH, L, B, R, H);
  Place(GDK_WINDOW_EDGE_SOUTH_EAST, R, B, W, H);
end;

procedure TTyGtk3Edges.Clear(Host: PGtkWidget);
var
  E: TGtkEdge;
begin
  Dragging := False;
  for E := Low(TGtkEdge) to High(TGtkEdge) do
    if Windows[E] <> nil then
    begin
      gtk_widget_unregister_window(Host, Windows[E]);
      gdk_window_destroy(Windows[E]);
      Windows[E] := nil;
    end;
end;

{ #325. The form's answer for a point (AX, AY) of the edge window AEdge -- in window px for the
  form, the whole window's size alongside, as the GTK2 ring asks. }
function TTyGtk3Edges.Ask(Host: PGtkWidget; AKind: TTyEdgeMouse; AEdge: PGdkWindow;
  AX, AY, ARootX, ARootY: gdouble): TTyWindowEdges;
var
  Top: PGtkWidget;
  EX, EY: gint;
begin
  Result := [];
  if not Assigned(OnMouse) then Exit;
  EX := 0;
  EY := 0;
  if AEdge <> nil then gdk_window_get_position(AEdge, @EX, @EY);
  Top := gtk_widget_get_toplevel(Host);
  Result := OnMouse(AKind, Point(EX + Trunc(AX), EY + Trunc(AY)), Point(Trunc(ARootX), Trunc(ARootY)),
    Size(gtk_widget_get_allocated_width(Top), gtk_widget_get_allocated_height(Top)));
end;

procedure EdgeMap(Host: PGtkWidget; Data: gpointer); cdecl;
begin
  TTyGtk3Edges(Data).Layout(Host);
end;

procedure EdgeAllocate(Host: PGtkWidget; Allocation: PGtkAllocation; Data: gpointer); cdecl;
begin
  TTyGtk3Edges(Data).Layout(Host);
end;

procedure EdgeUnmap(Host: PGtkWidget; Data: gpointer); cdecl;
begin
  TTyGtk3Edges(Data).Clear(Host);
end;

procedure EdgeFree(Data: gpointer); cdecl;
begin
  TTyGtk3Edges(Data).Free;
end;

// LCL-GTK3 can report the new size without the move when the window manager
// drags the top or left edge. The next maximize would then save a stale origin.
function EdgeConfigure(Top: PGtkWidget; Event: PGdkEvent; Data: gpointer): gboolean; cdecl;
var
  F: TCustomForm;
  X, Y: gint;
begin
  Result := False;
  F := TTyGtk3Edges(g_object_get_data(PGObject(Data), EdgeDataKey)).Form;
  if (csDestroying in F.ComponentState) or not gtk_widget_get_mapped(Top) then Exit;
  gtk_window_get_position(PGtkWindow(Top), @X, @Y);
  if (X < Low(SmallInt)) or (X > High(SmallInt)) or
     (Y < Low(SmallInt)) or (Y > High(SmallInt)) then Exit;
  if (F.Left <> X) or (F.Top <> Y) then LCLSendMoveMsg(F, X, Y);
end;

{ #325: the release that ends the form's own resize can be lost -- the window manager or a popup
  takes the grab before it comes. Without this the engine would stay resizing, and the motion of
  the next drag anywhere on the form would resize it. A later left press, or a motion without the
  left button, ends it where it is (emRelease reads no point). }
procedure EndLostDrag(Host: PGtkWidget; Edges: TTyGtk3Edges);
begin
  if not Edges.Dragging then Exit;
  Edges.Dragging := False;
  Edges.Ask(Host, emRelease, nil, 0, 0, 0, 0);
end;

function EdgePress(Host: PGtkWidget; Event: PGdkEvent; Data: gpointer): gboolean; cdecl;
var
  E: TGtkEdge;
  Edges: TTyGtk3Edges;
begin
  Result := False;
  Edges := TTyGtk3Edges(Data);
  { Only a single left press: the double-click event that follows a second press on an edge
    would end the drag that press has just begun. }
  if (Event^.type_ = GDK_BUTTON_PRESS) and (Event^.button.button = 1) then
    EndLostDrag(Host, Edges);
  for E := Low(TGtkEdge) to High(TGtkEdge) do
    if Event^.button.window = Edges.Windows[E] then
    begin
      Result := True;
      if (Event^.type_ <> GDK_BUTTON_PRESS) or (Event^.button.button <> 1) then Exit;
      { #325: the window manager's resize -- except for a modal form, which a window manager that
        manages dialogs may refuse to resize interactively: that one resizes itself, as on GTK2,
        through the press's implicit grab on this window (EdgeMotion / EdgeRelease). }
      if TyEdgePressResizesInForm(Edges.Form.FormState) and Assigned(Edges.OnMouse) then
        Edges.Dragging := Edges.Ask(Host, emPress, Event^.button.window, Event^.button.x,
          Event^.button.y, Event^.button.x_root, Event^.button.y_root) <> []
      else
        gdk_window_begin_resize_drag_for_device(gtk_widget_get_window(gtk_widget_get_toplevel(Host)),
          E, gdk_event_get_device(Event), 1, Trunc(Event^.button.x_root),
          Trunc(Event^.button.y_root), Event^.button.time);
      Exit;
    end;
end;

{ #325: the form's own resize goes on while the press that began it is held. }
function EdgeMotion(Host: PGtkWidget; Event: PGdkEvent; Data: gpointer): gboolean; cdecl;
var
  Edges: TTyGtk3Edges;
begin
  Edges := TTyGtk3Edges(Data);
  if Edges.Dragging and not (GDK_BUTTON1_MASK in Event^.motion.state) then
    EndLostDrag(Host, Edges);
  Result := Edges.Dragging;
  if Result then
    Edges.Ask(Host, emDrag, nil, 0, 0, Event^.motion.x_root, Event^.motion.y_root);
end;

function EdgeRelease(Host: PGtkWidget; Event: PGdkEvent; Data: gpointer): gboolean; cdecl;
var
  Edges: TTyGtk3Edges;
begin
  Edges := TTyGtk3Edges(Data);
  Result := Edges.Dragging and (Event^.button.button = 1);
  if not Result then Exit;
  Edges.Dragging := False;
  Edges.Ask(Host, emRelease, nil, 0, 0, Event^.button.x_root, Event^.button.y_root);
end;

function TyGtk3SetResizeEdges(AForm: TCustomForm; AZone: Integer;
  AOnMouse: TTyEdgeMouseEvent): TTyEdgeZoneMode;
var
  Top, Host: PGtkWidget;
  Edges: TTyGtk3Edges;
begin
  Result := ezmNone;
  Top := Gtk3NativeWidget(AForm);
  if (Top = nil) or not Gtk3IsGtkWindow(PGObject(Top)) then Exit;
  // The GtkWindow's own 'event' handler dispatches to LCL first. Register the
  // input windows on its container so only presses on our edges stop there.
  Host := gtk_bin_get_child(PGtkBin(Top));
  if Host = nil then Exit;
  Result := ezmOverClient;
  Edges := TTyGtk3Edges(g_object_get_data(PGObject(Host), EdgeDataKey));
  if AZone <= 0 then
  begin
    if Edges = nil then Exit;
    if Edges.ConfigureId <> 0 then g_signal_handler_disconnect(PGObject(Top), Edges.ConfigureId);
    g_signal_handlers_disconnect_matched(PGObject(Host), [G_SIGNAL_MATCH_DATA], 0, 0, nil, nil, Edges);
    Edges.Clear(Host);
    g_object_set_data(PGObject(Host), EdgeDataKey, nil);
    Exit;
  end;
  if Edges = nil then
  begin
    Edges := TTyGtk3Edges.Create;
    Edges.Form := AForm;
    g_object_set_data_full(PGObject(Host), EdgeDataKey, Edges, @EdgeFree);
    // Wayland has no screen coordinates for top-level windows.
    if not TyGtk3IsWayland then
      Edges.ConfigureId := g_signal_connect_object(PGTypeInstance(Top), 'configure-event',
        TGCallback(@EdgeConfigure), PGObject(Host), []);
    g_signal_connect_data(PGObject(Host), 'map', TGCallback(@EdgeMap), Edges, nil, []);
    g_signal_connect_data(PGObject(Host), 'size-allocate', TGCallback(@EdgeAllocate), Edges, nil, []);
    g_signal_connect_data(PGObject(Host), 'unmap', TGCallback(@EdgeUnmap), Edges, nil, []);
    g_signal_connect_data(PGObject(Host), 'button-press-event', TGCallback(@EdgePress), Edges, nil, []);
    g_signal_connect_data(PGObject(Host), 'motion-notify-event', TGCallback(@EdgeMotion), Edges, nil, []);
    g_signal_connect_data(PGObject(Host), 'button-release-event', TGCallback(@EdgeRelease), Edges, nil, []);
  end;
  Edges.Zone := AZone;
  Edges.OnMouse := AOnMouse;
  Edges.Layout(Host);
end;

procedure TyGtk3SetMinSize(AForm: TCustomForm; AHas: Boolean; const ASize: TSize);
var
  Top: PGtkWidget;
  Geometry: TGdkGeometry;
begin
  Top := Gtk3NativeWidget(AForm);
  if (Top = nil) or not Gtk3IsGtkWindow(PGObject(Top)) then Exit;
  // No minimum, and none given before: the hints are left as they are, whoever set them.
  if not AHas and (g_object_get_data(PGObject(Top), MinSizeDataKey) = nil) then Exit;
  Geometry := Default(TGdkGeometry);
  Geometry.min_width := ASize.cx;
  Geometry.min_height := ASize.cy;
  if AHas then
    gtk_window_set_geometry_hints(PGtkWindow(Top), nil, @Geometry, [GDK_HINT_MIN_SIZE])
  else
    gtk_window_set_geometry_hints(PGtkWindow(Top), nil, @Geometry, []);
  g_object_set_data(PGObject(Top), MinSizeDataKey, Pointer(PtrUInt(Ord(AHas))));
end;

procedure TyGtk3ImeUpdateCaret(AOnFocus: Boolean; AControl: TWinControl; AX, AY: Integer);
var
  im: PGtkIMContext;
  native: Boolean;
  w: TGtk3Widget;
  edit: ITyImeEditable;
  r: TRect;
  caret: TGdkRectangle;
  top: PGdkWindow;
  x, y: gint;
begin
  { LCL owns one GtkIMMulticontext. Its client window is the focused
    widget, so a repaint in another editor must not supply the caret. }
  if (GTK3WidgetSet = nil) or not TyGtk3IsWayland or (GTK3WidgetSet.IMContext = nil)
    or not (GTK3WidgetSet.IMTarget is TGtk3Widget) then Exit;
  w := TGtk3Widget(GTK3WidgetSet.IMTarget);
  if (AControl <> nil) and (w.LCLObject <> AControl) then Exit;
  if not Supports(w.LCLObject, ITyImeEditable, edit) then Exit;
  im := GTK3WidgetSet.IMContext;
  native := gtk_im_multicontext_get_context_id(PGtkIMMulticontext(im)) = 'wayland';
  r := edit.ImeCaretBoundClient;
  if AControl <> nil then
  begin
    { A key can move the caret before the next paint updates its bounds. }
    if IsRectEmpty(r) then
      r := Bounds(AX, AY, 1, Max(1, Abs(AControl.Font.Height)))
    else
      OffsetRect(r, AX - r.Left, 0);
  end;
  if not IsRectEmpty(r) then
  begin
    caret.x := r.Left;
    caret.y := r.Top;
    caret.width := r.Right - r.Left;
    caret.height := r.Bottom - r.Top;
    { GTK's Wayland IM converts client coordinates to GDK root coordinates,
      but text-input-v3 needs surface coordinates. Cancel only the fictitious
      toplevel origin. Other IM modules expect unadjusted client coordinates. }
    if native then
    begin
      top := gtk_widget_get_window(gtk_widget_get_toplevel(w.Widget));
      if top = nil then Exit;
      gdk_window_get_origin(top, @x, @y);
      Dec(caret.x, x);
      Dec(caret.y, y);
    end;
    gtk_im_context_set_cursor_location(im, @caret);
  end;
  { GTK otherwise keeps the previous editor's rectangle until a key event.
    Start the new session with the position just supplied by the editor.
    Never reset on paint or keypress, which would cancel composition. }
  if native and AOnFocus then gtk_im_context_reset(im);
end;

function TyGtk3TakeImeCommit(const ATruncated: string): string;
var
  pending: string;
begin
  Result := '';
  if GTK3WidgetSet = nil then Exit;
  { Copy out first: the backend passes this same field BY REFERENCE into DeliverIMCommit, so blanking
    the property while a caller still holds a reference would cut the string out from under them. }
  pending := GTK3WidgetSet.IMCommitStr;
  if pending = '' then Exit;
  { Staleness guard, both halves needed. Equal length => nothing was truncated. Prefix => a left-over
    value from an earlier key (the backend skips its clear while Ctrl is held without Alt) would not
    begin with what THIS keystroke delivered. }
  if Length(pending) <= Length(ATruncated) then Exit;
  if Copy(pending, 1, Length(ATruncated)) <> ATruncated then Exit;
  GTK3WidgetSet.IMCommitStr := '';   // consumed: never let the same commit arrive twice
  Result := pending;
end;

{ Wayland has no XShape. The GTK window already has an alpha channel, but
  GTK advertises the whole rectangle as opaque. Let the compositor use the
  actual alpha, including the antialiasing along the edge. }
procedure UsePopupAlpha(widget: PGtkWidget);
var
  win: PGdkWindow;
begin
  win := gtk_widget_get_window(widget);
  if win <> nil then gdk_window_set_opaque_region(win, nil);
end;

{ Hints, balloons, cards and popovers paint their own silhouette, including
  the arrow. Clear the form's erase colour in the current damage clip so
  the painter's normal OVER leaves the gaps transparent. }
procedure TyGtk3BeginPopupPaint(AForm: TCustomForm);
var
  widget: PGtkWidget;
  cr: Pcairo_t;
begin
  if not TyGtk3IsWayland then Exit;
  widget := Gtk3NativeWidget(AForm);
  if (widget = nil) or (AForm.Canvas.Handle = 0) then Exit;
  cr := TGtk3DeviceContext(AForm.Canvas.Handle).pcr;
  if cr = nil then Exit;
  UsePopupAlpha(widget);
  cairo_save(cr);
  cairo_set_operator(cr, CAIRO_OPERATOR_CLEAR);
  cairo_paint(cr);
  cairo_restore(cr);
end;

type
  PTyPopupCorners = ^TTyPopupCorners;
  TTyPopupCorners = record
    Radius, Width, Height: Integer;
  end;

procedure PopupOutline(cr: Pcairo_t; w, h, r: Integer);
begin
  cairo_new_sub_path(cr);
  cairo_arc(cr, r, r, r, Pi, 1.5 * Pi);
  cairo_arc(cr, w - r, r, r, 1.5 * Pi, 2 * Pi);
  cairo_arc(cr, w - r, h - r, r, 0, 0.5 * Pi);
  cairo_arc(cr, r, h - r, r, 0.5 * Pi, Pi);
  cairo_close_path(cr);
end;

{ Transparent corners should not take clicks. GTK takes a copy of the input
  region. Rebuild it only on a change of allocation or theme radius. }
procedure SetPopupInput(widget: PGtkWidget; w, h, r: Integer);
var
  mask: Pcairo_surface_t;
  cr: Pcairo_t;
  region: Pcairo_region_t;
begin
  mask := cairo_image_surface_create(CAIRO_FORMAT_A1, w, h);
  cr := cairo_create(mask);
  PopupOutline(cr, w, h, r);
  cairo_fill(cr);
  cairo_destroy(cr);
  region := gdk_cairo_region_create_from_surface(mask);
  cairo_surface_destroy(mask);
  gtk_widget_input_shape_combine_region(widget, region);
  cairo_region_destroy(region);
end;

{ A menu or dropdown has windowed children covering the form. Cut the
  corners AFTER GTK has painted the children, even on a child-only redraw.
  GTK gives us logical widget coordinates at the actual surface scale. }
function PopupDrawAfter(widget: PGtkWidget; cr: Pcairo_t; data: gpointer): gboolean; cdecl;
var
  corners: PTyPopupCorners;
  w, h, r: Integer;
begin
  Result := False;
  corners := PTyPopupCorners(data);
  w := gtk_widget_get_allocated_width(widget);
  h := gtk_widget_get_allocated_height(widget);
  r := Min(corners^.Radius, Min(w, h) div 2);
  if (corners^.Width <> w) or (corners^.Height <> h) then
  begin
    if r > 0 then SetPopupInput(widget, w, h, r)
    else gtk_widget_input_shape_combine_region(widget, nil);
    corners^.Width := w;
    corners^.Height := h;
  end;
  if r <= 0 then Exit;
  UsePopupAlpha(widget);
  cairo_save(cr);
  cairo_new_path(cr);
  cairo_rectangle(cr, 0, 0, w, h);
  PopupOutline(cr, w, h, r);
  cairo_set_fill_rule(cr, CAIRO_FILL_RULE_EVEN_ODD);
  cairo_set_operator(cr, CAIRO_OPERATOR_CLEAR);
  cairo_fill(cr);
  cairo_restore(cr);
end;

{ GTK can reuse the widget for another wl_surface of exactly the same
  size. Drop the old input mask so the new surface receives it too. }
procedure PopupCornersUnmap(widget: PGtkWidget; data: gpointer); cdecl;
begin
  PTyPopupCorners(data)^.Width := -1;
  gtk_widget_input_shape_combine_region(widget, nil);
end;

procedure PopupCornersFree(data: gpointer); cdecl;
begin
  Dispose(PTyPopupCorners(data));
end;

function TyGtk3ApplyPopupCorners(AForm: TCustomForm; ARadius: Integer): Boolean;
const
  Key = 'tycontrols-popup-corners';
var
  widget: PGtkWidget;
  corners: PTyPopupCorners;
begin
  Result := TyGtk3IsWayland;
  if not Result then Exit;
  widget := Gtk3NativeWidget(AForm);
  if widget = nil then Exit;
  corners := PTyPopupCorners(g_object_get_data(PGObject(widget), Key));
  if corners = nil then
  begin
    if ARadius <= 0 then Exit;
    New(corners);
    corners^ := Default(TTyPopupCorners);
    g_object_set_data_full(PGObject(widget), Key, corners, @PopupCornersFree);
    g_signal_connect_data(PGObject(widget), 'draw', TGCallback(@PopupDrawAfter),
      corners, nil, [G_CONNECT_AFTER]);
    g_signal_connect_data(PGObject(widget), 'unmap', TGCallback(@PopupCornersUnmap),
      corners, nil, []);
  end;
  if corners^.Radius = ARadius then Exit;
  corners^.Radius := ARadius;
  corners^.Width := -1;  // refresh the input region even if only the radius changed
  gtk_widget_queue_draw(widget);
end;

type
  PTyPopupAnchor = ^TTyPopupAnchor;
  TTyPopupAnchor = record
    Rect: TGdkRectangle;
    RectAnchor, WinAnchor: TGdkGravity;
    Handler: gulong;
  end;

procedure FreePopupAnchor(data: gpointer; closure: PGClosure); cdecl;
begin
  Dispose(PTyPopupAnchor(data));
end;

{ GtkWindow.show runs check-resize, then maps the window. Its resize
  replays LCL's screen position, discarding any earlier move_to_rect.
  Restore the parent-relative anchor after that last move and before map.
  The signal owns only value data, including when a show is cancelled. }
procedure PositionPopup(widget: PGtkWidget; data: gpointer); cdecl;
var
  a: PTyPopupAnchor;
begin
  if not gtk_widget_get_visible(widget) then Exit;
  a := PTyPopupAnchor(data);
  if gtk_widget_get_realized(widget) and not gtk_widget_get_mapped(widget) then
    gdk_window_move_to_rect(gtk_widget_get_window(widget), @a^.Rect, a^.RectAnchor, a^.WinAnchor,
      GDK_ANCHOR_FLIP + GDK_ANCHOR_SLIDE, 0, 0);
  g_signal_handler_disconnect(PGObject(widget), a^.Handler);
end;

procedure TyGtk3MakePopupRect(APopup, AParent: TCustomForm; const AAnchorInParent: TRect;
  AMode: TTyPopupAnchorMode);
var
  popW, parentTop: PGtkWidget;
  gdkWin, parentGdkWin: PGdkWindow;
  r: TGdkRectangle;
  rectAnchor, winAnchor: TGdkGravity;
  a: PTyPopupAnchor;
begin
  { Realize while hidden to bind the transient parent before the first map. }
  if (APopup = nil) or (AParent = nil) then Exit;
  APopup.HandleNeeded;
  if (not APopup.HandleAllocated) or (not AParent.HandleAllocated) then Exit;
  popW := Gtk3NativeWidget(APopup);
  if popW = nil then Exit;
  popW := gtk_widget_get_toplevel(popW);
  parentTop := gtk_widget_get_toplevel(Gtk3NativeWidget(AParent));
  if (popW = nil) or (parentTop = nil)
     or (not Gtk3IsGtkWindow(PGObject(popW))) or (not Gtk3IsGtkWindow(PGObject(parentTop))) then Exit;
  gtk_window_set_transient_for(PGtkWindow(popW), PGtkWindow(parentTop));
  gtk_window_set_type_hint(PGtkWindow(popW), GDK_WINDOW_TYPE_HINT_POPUP_MENU);
  gdkWin := gtk_widget_get_window(popW);
  parentGdkWin := gtk_widget_get_window(parentTop);
  if (gdkWin = nil) or (parentGdkWin = nil) then Exit;
  { The load-bearing call. gtk_window_set_transient_for sets only the GTK/WM transient hint and does
    NOT reach the GdkWindow, so without this the popup is a "temporary window without parent" and
    gdk_window_move_to_rect (which anchors to the transient-for GdkWindow) has nothing to position
    against on Wayland. Confirmed on a real GTK3/Wayland session. }
  gdk_window_set_transient_for(gdkWin, parentGdkWin);
  { The anchor rect is already in AParent's client coords. Gravity pairs:
      pamBelow   -> popup's top-left snaps to the anchor's bottom-left (drop under it)
      pamRightOf -> popup's top-left snaps to the anchor's top-right (submenu opens right)
      pamLeftOf  -> popup's top-right snaps to the anchor's top-left (mirrored submenu opens left)
    Flip/slide let the compositor nudge it back on-screen at the edges. }
  case AMode of
    pamRightOf: begin rectAnchor := GDK_GRAVITY_NORTH_EAST; winAnchor := GDK_GRAVITY_NORTH_WEST; end;
    pamLeftOf:  begin rectAnchor := GDK_GRAVITY_NORTH_WEST; winAnchor := GDK_GRAVITY_NORTH_EAST; end;
  else          begin rectAnchor := GDK_GRAVITY_SOUTH_WEST; winAnchor := GDK_GRAVITY_NORTH_WEST; end;
  end;
  r.x := AAnchorInParent.Left; r.y := AAnchorInParent.Top;
  r.width := AAnchorInParent.Right - AAnchorInParent.Left;
  r.height := AAnchorInParent.Bottom - AAnchorInParent.Top;
  if TyGtk3IsWayland and not gtk_widget_get_visible(popW) then
  begin
    New(a);
    a^.Rect := r;
    a^.RectAnchor := rectAnchor;
    a^.WinAnchor := winAnchor;
    a^.Handler := g_signal_connect_data(PGObject(popW), 'check-resize',
      TGCallback(@PositionPopup), a, @FreePopupAnchor, [G_CONNECT_AFTER]);
    Exit;
  end;
  gdk_window_move_to_rect(gdkWin, @r, rectAnchor, winAnchor,
    GDK_ANCHOR_FLIP + GDK_ANCHOR_SLIDE, 0, 0);
end;

procedure TyGtk3PrepareMenuPopup(APopup: TCustomForm; AOwner: TComponent;
  const APoint: TPoint; ARightToLeft: Boolean);
var
  source: TComponent;
  parent: TCustomForm;
  pt: TPoint;
begin
  if (APopup = nil) or not TyGtk3IsWayland then Exit;

  { A menu bar opens its dropdown on mouse-down. GTK sends mouse-up to
    the popup, leaving the bar's capture underneath the popup grabs.
    Release that capture while it is still current, before Show. }
  if AOwner is TTyCustomMenuBar then
  begin
    if (GetCaptureControl = AOwner)
      and (gtk_grab_get_current = Gtk3NativeWidget(TTyCustomMenuBar(AOwner))) then
      SetCaptureControl(nil);
    Exit;
  end;

  if not (AOwner is TTyPopupMenu) then Exit;
  source := TTyPopupMenu(AOwner).PopupComponent;
  if not (source is TControl) then Exit;
  parent := GetParentForm(TControl(source));
  if (parent = nil) or not parent.HandleAllocated then Exit;
  { Undo LCL's ClientToScreen on the original point. The monitor-clamped
    bounds can already refer to another output. Wayland requires a non-empty
    anchor rectangle, even for a single click. }
  pt := parent.ScreenToClient(APoint);
  if ARightToLeft then Dec(pt.X, APopup.Width);
  TyGtk3MakePopupRect(APopup, parent, Rect(pt.X, pt.Y, pt.X + 1, pt.Y + 1), pamBelow);
end;

procedure TyGtk3MakePopup(APopup: TCustomForm; AAnchor: TControl);
var
  parentForm: TCustomForm;
  tl: TPoint;
begin
  if (APopup = nil) or (AAnchor = nil) then Exit;
  parentForm := GetParentForm(AAnchor);
  if parentForm = nil then Exit;
  { The whole anchor control, in the parent form's client coords, dropped below. }
  tl := AAnchor.ClientToParent(Point(0, 0), parentForm);
  TyGtk3MakePopupRect(APopup, parentForm,
    Rect(tl.x, tl.y, tl.x + AAnchor.Width, tl.y + AAnchor.Height), pamBelow);
end;

procedure TyGtk3ReleasePopupGrab(APopup: TCustomForm);
var
  disp: PGdkDisplay;
  seat: PGdkSeat;
  grabW, popTop: PGtkWidget;
begin
  if not TyGtk3IsWayland then Exit;
  disp := gdk_display_get_default;
  if disp = nil then Exit;
  { A borderless popup maps as a GTK_WINDOW_POPUP that takes an app-level GTK grab (gtk_grab_add).
    While held, an outside click is redirected to the popup rather than the window under the pointer,
    so the main form never gets it and the popup never deactivates; and a stale grab left after an
    idle-time Hide swallows the next click. Drop it, but ONLY when the current grab belongs to THIS
    popup so a legitimate grab elsewhere is untouched. }
  grabW := gtk_grab_get_current;
  if (grabW <> nil) and APopup.HandleAllocated then
  begin
    popTop := gtk_widget_get_toplevel(Gtk3NativeWidget(APopup));
    if gtk_widget_get_toplevel(grabW) = popTop then
      gtk_grab_remove(grabW);
  end;
  { And the compositor/seat grab, in case the popup took one too. }
  seat := gdk_display_get_default_seat(disp);
  if seat <> nil then gdk_seat_ungrab(seat);
  gdk_display_flush(disp);
end;

type
  PTyPopupDismiss = ^TTyPopupDismiss;
  TTyPopupDismiss = record
    OnDismiss: TNotifyEvent;
    Host: PGtkWindow;  // weak, a shared menu may outlive its first host
    ActiveId: gulong;
  end;

{ unmap-signal trampoline: the compositor dismissed the grabbing popup (or we hid it ourselves) --
  fire the stored dismiss handler. Idempotent on the LCL side, so a self-hide is harmless. }
procedure TyGtk3PopupUnmapCb(widget: PGtkWidget; data: gpointer); cdecl;
begin
  if (data <> nil) and Assigned(PTyPopupDismiss(data)^.OnDismiss) then
    PTyPopupDismiss(data)^.OnDismiss(nil);
end;

procedure TyGtk3PopupDismissFree(data: gpointer); cdecl;
var
  dismiss: PTyPopupDismiss;
begin
  dismiss := PTyPopupDismiss(data);
  { g_signal_connect_object drops the handler when the popup dies. }
  if dismiss^.Host <> nil then
    g_object_remove_weak_pointer(PGObject(dismiss^.Host), Pgpointer(@dismiss^.Host));
  Dispose(dismiss);
end;

{ button-press-event trampoline. While the popup holds the grab, every click is reported here. Walk
  up from the ACTUAL clicked widget: reaching the popup toplevel means INSIDE (keep it open); the
  excluded bar is also "inside"; a matching cascade group is "inside"; otherwise the click landed
  outside -> dismiss. Widget-hierarchy based (not coordinates), reliable on Wayland -- exactly how
  LCL's gtkWSPopupMenuButtonPress dismisses a GtkMenu. Never returns True. }
function TyGtk3PopupButtonPressCb(widget: PGtkWidget; event: PGdkEvent; data: gpointer): gboolean; cdecl;
var
  ew, w, top, excl: PGtkWidget;
  grpSelf, grpClick: gpointer;
begin
  Result := False;
  if event = nil then Exit;
  ew := gtk_get_event_widget(event);
  if ew = nil then Exit;
  excl := PGtkWidget(g_object_get_data(PGObject(widget), PChar('ty_popup_excl')));
  w := ew;
  while w <> nil do
  begin
    if w = widget then Exit;
    if (excl <> nil) and (w = excl) then Exit;
    w := gtk_widget_get_parent(w);
  end;
  top := gtk_widget_get_toplevel(ew);
  grpSelf := g_object_get_data(PGObject(widget), PChar('ty_popup_group'));
  if (grpSelf <> nil) and (top <> nil) then
  begin
    grpClick := g_object_get_data(PGObject(top), PChar('ty_popup_group'));
    if grpClick = grpSelf then Exit;
  end;
  if (data <> nil) and Assigned(PTyPopupDismiss(data)^.OnDismiss) then
    PTyPopupDismiss(data)^.OnDismiss(nil);
end;

{ LCL-GTK3 can consume a press in 'event' while deactivating the menu. A panel
  takes no focus, so Screen.ActiveForm can still be the popup and GTK skips
  'button-press-event'. 'event-after' still carries the original target. }
procedure TyGtk3MenuEventAfter(widget: PGtkWidget; event: PGdkEvent; data: gpointer); cdecl;
begin
  if (event <> nil) and (event^.type_ = GDK_BUTTON_PRESS) and gtk_widget_get_mapped(widget) then
    TyGtk3PopupButtonPressCb(widget, event, data);
end;

{ A click in another application never reaches the popup. Wayland takes focus
  from the host window instead. Only watch the root, and only while mapped. }
procedure TyGtk3MenuHostActive(host: PGtkWindow; spec: PGParamSpec; popup: PGtkWidget); cdecl;
var
  dismiss: PTyPopupDismiss;
begin
  if gtk_window_is_active(host) or not gtk_widget_get_mapped(popup) then Exit;
  dismiss := PTyPopupDismiss(g_object_get_data(PGObject(popup), 'ty_popup_dismiss'));
  if (dismiss <> nil) and Assigned(dismiss^.OnDismiss) then dismiss^.OnDismiss(nil);
end;

procedure TyGtk3GrabPopup(APopup: TCustomForm; AOnDismiss: TNotifyEvent; AGroupId: Pointer;
  ASeatGrab: Boolean; AExcludeCtl: TWinControl);
var
  popW, exclW: PGtkWidget;
  host: PGtkWindow;
  gdkWin: PGdkWindow;
  disp: PGdkDisplay;
  seat: PGdkSeat;
  dismiss: PTyPopupDismiss;
begin
  if (not TyGtk3IsWayland) or (APopup = nil) or (not APopup.HandleAllocated) then Exit;
  popW := Gtk3NativeWidget(APopup);
  if popW = nil then Exit;
  popW := gtk_widget_get_toplevel(popW);
  if popW = nil then Exit;
  { Tag the cascade group + the excluded bar widget every time (a reused form may re-open at a
    different level / under a different bar). }
  g_object_set_data(PGObject(popW), PChar('ty_popup_group'), AGroupId);
  if (AExcludeCtl <> nil) and AExcludeCtl.HandleAllocated then
    exclW := Gtk3NativeWidget(AExcludeCtl)
  else
    exclW := nil;
  g_object_set_data(PGObject(popW), PChar('ty_popup_excl'), exclW);
  if ASeatGrab then
  begin
    gdkWin := gtk_widget_get_window(popW);
    disp := gdk_display_get_default;
    if (gdkWin <> nil) and (disp <> nil) then
    begin
      seat := gdk_display_get_default_seat(disp);
      if seat <> nil then
        gdk_seat_grab(seat, gdkWin, GDK_SEAT_CAPABILITY_ALL, gboolean(True), nil, nil, nil, nil);
    end;
  end;
  { The native window owns one shared callback across reopens. }
  dismiss := PTyPopupDismiss(g_object_get_data(PGObject(popW), 'ty_popup_dismiss'));
  if dismiss = nil then
  begin
    New(dismiss);
    dismiss^ := Default(TTyPopupDismiss);
    g_object_set_data_full(PGObject(popW), 'ty_popup_dismiss', dismiss, @TyGtk3PopupDismissFree);
    if ASeatGrab then
    begin
      g_signal_connect_data(PGObject(popW), 'unmap', TGCallback(@TyGtk3PopupUnmapCb), dismiss, nil, []);
      g_signal_connect_data(PGObject(popW), 'button-press-event', TGCallback(@TyGtk3PopupButtonPressCb), dismiss, nil, []);
    end
    else
      { A bar hides and re-shows the same window on a hover switch. Its unmap
        must never dismiss the next menu. Leave LCL's GTK grab alone. }
      g_signal_connect_data(PGObject(popW), 'event-after', TGCallback(@TyGtk3MenuEventAfter), dismiss, nil, []);
  end;
  dismiss^.OnDismiss := AOnDismiss;
  if ASeatGrab then Exit;

  { A menu shared by two forms keeps its native popup across opens. Follow
    the current host without accumulating callbacks on earlier windows. }
  host := gtk_window_get_transient_for(PGtkWindow(popW));
  if host = nil then host := GetActiveGtkWindow;
  if (host = PGtkWindow(popW)) or ((host <> nil) and
     (g_object_get_data(PGObject(host), 'ty_popup_group') = AGroupId)) then host := nil;
  if host = dismiss^.Host then Exit;
  if dismiss^.Host <> nil then
  begin
    g_signal_handler_disconnect(PGObject(dismiss^.Host), dismiss^.ActiveId);
    g_object_remove_weak_pointer(PGObject(dismiss^.Host), Pgpointer(@dismiss^.Host));
  end;
  dismiss^.Host := host;
  if host <> nil then
  begin
    g_object_add_weak_pointer(PGObject(host), Pgpointer(@dismiss^.Host));
    dismiss^.ActiveId := g_signal_connect_object(PGTypeInstance(host), 'notify::is-active',
      TGCallback(@TyGtk3MenuHostActive), PGObject(popW), []);
  end;
end;

{$ENDIF}

end.
