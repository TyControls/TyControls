unit tyControls.Hint;
{$mode objfpc}{$H+}

{ TTyHint — a non-visual component that replaces the native LCL tooltip with a
  themed, rounded hint window (TTyHintWindow) app-wide, by installing it as LCL's
  global HintWindowClass while Active (and not at design time). The hint window
  resolves the 'TyHint' style and paints its surface + text via TTyPainter, so
  every tooltip matches the current .tycss theme.

  While any TTyHint is active the class stays installed; the original one comes
  back with the last. The hint of a control has the Controller of the active TTyHint
  on its frame or form (of the form a popup window was opened from), and where there
  is none, of the one activated last (#815); with no Controller it has the look of
  TyDefaultController.

  Only the pure size geometry (TyHintContentRect) is unit-testable headlessly; the
  on-screen rendering needs a real GUI — verify the look on a real machine. }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, Graphics, LCLType, LCLIntf,
  tyControls.Types, tyControls.Component, tyControls.Painter, tyControls.Controller;

type
  TTyHint = class;

  { The themed hint window. LCL instantiates it via HintWindowClass, so it takes
    no configuration: CalcHintRect finds the TTyHint whose look it has. }
  TTyHintWindow = class(THintWindow)
  private
    FHintPPI: Integer;     { #178: the DPI of the monitor the hint shows on, set by CalcHintRect }
    FWrapPx: Integer;      { #178: the text's width when MaxWidth wraps it, 0 = no wrap }
    { #815. It may have been freed since: only looked for among the active ones. }
    FSource: TTyHint;
    function HintStyle: TTyStyleSet;
    procedure ApplyRoundRegion;
    function HintPPI: Integer;
  protected
    procedure Paint; override;
  public
    function CalcHintRect(MaxWidth: Integer; const AHint: string;
      AData: Pointer): TRect; override;
  end;

  { Non-visual installer. Drop one on a form (or create at runtime); while Active
    and not designing, every control's hint uses TTyHintWindow. }
  TTyHint = class(TTyComponent)
  private
    FActive: Boolean;
    FInstalled: Boolean;
    FController: TTyStyleController;
    procedure SetActive(AValue: Boolean);
    procedure SetController(AValue: TTyStyleController);
    procedure Apply;
    { LCL tells which control a hint is for, just before it asks the window for its size. }
    procedure HintAsked(var HintStr: string; var CanShow: Boolean; var HintInfo: THintInfo);
  protected
    procedure Loaded; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    { When True (default) the themed hint window is installed app-wide. }
    property Active: Boolean read FActive write SetActive default True;
    { The theme of the hints: those of the controls on the frame or form that owns this
      component, and of all that have no TTyHint of their own while this is the one activated
      last. nil: TyDefaultController's. }
    property Controller: TTyStyleController read FController write SetController;
  end;

{ Pure geometry: the hint box for text of (ATextW x ATextH) device px, padded by
  the four themed padding sides (already device px). Headless-testable. }
function TyHintContentRect(ATextW, ATextH, APadL, APadT, APadR, APadB: Integer): TRect;

implementation

uses
  tyControls.QtWS, tyControls.PlatformWS, tyControls.Popup, tyControls.Popover;

var
  USavedHintClass: THintWindowClass = nil;
  { The active components, the one activated last at the end. }
  UActive: array of TTyHint;
  { The one for the control LCL shows a hint for. }
  UAsked: TTyHint = nil;

function ActiveIndex(AHint: TTyHint): Integer;
begin
  Result := High(UActive);
  while (Result >= 0) and (UActive[Result] <> AHint) do Dec(Result);
end;

procedure InstallHintWindow(AHint: TTyHint);
begin
  if Length(UActive) = 0 then USavedHintClass := HintWindowClass;
  SetLength(UActive, Length(UActive) + 1);
  UActive[High(UActive)] := AHint;
  HintWindowClass := TTyHintWindow;
  if Application <> nil then Application.AddOnShowHintHandler(@AHint.HintAsked);
end;

procedure UninstallHintWindow(AHint: TTyHint);
var
  i, at: Integer;
begin
  if Application <> nil then Application.RemoveOnShowHintHandler(@AHint.HintAsked);
  at := ActiveIndex(AHint);
  if at < 0 then Exit;
  for i := at to High(UActive) - 1 do UActive[i] := UActive[i + 1];
  SetLength(UActive, High(UActive));
  if Length(UActive) = 0 then
  begin
    HintWindowClass := USavedHintClass;
    USavedHintClass := nil;
  end;
end;

{ The form AForm was opened from: the one it names (TTyOpenedForm), the one a popover has its content
  from, otherwise its PopupParent, or the form of the control that owns it. nil: none. }
function OpenerOf(AForm: TCustomForm): TCustomForm;
var
  c: TControl;
begin
  Result := nil;
  if AForm is TTyOpenedForm then
    Result := TTyOpenedForm(AForm).Opener
  else if AForm is TTyPopoverWindow then
    Result := TTyPopoverWindow(AForm).ContentForm;
  if Result <> nil then Exit;
  c := nil;
  if AForm.PopupParent <> nil then
    c := AForm.PopupParent
  else if AForm.Owner is TControl then
    c := TControl(AForm.Owner);
  if c <> nil then Result := GetParentForm(c);
end;

{ The active component on the innermost frame or form AControl is in; what is in a drop-down, a
  popover or a fly-out counts as in the form that was opened from. nil: there is none. }
function HintFor(AControl: TControl): TTyHint;
var
  i, windows: Integer;
begin
  windows := 0;
  while AControl <> nil do
  begin
    for i := High(UActive) downto 0 do
      if UActive[i].Owner = AControl then Exit(UActive[i]);
    if (AControl.Parent = nil) and (AControl is TCustomForm) then
    begin
      Inc(windows);
      if windows > 32 then Break;     { nothing forbids two forms to name each other }
      AControl := OpenerOf(TCustomForm(AControl));
    end
    else
      AControl := AControl.Parent;
  end;
  Result := nil;
end;

// ---------------------------------------------------------------------------
// Pure geometry
// ---------------------------------------------------------------------------
function TyHintContentRect(ATextW, ATextH, APadL, APadT, APadR, APadB: Integer): TRect;
begin
  Result := Rect(0, 0, ATextW + APadL + APadR, ATextH + APadT + APadB);
end;

// ---------------------------------------------------------------------------
// Shared measurement: split AHint on line breaks; report widest line px, total
// height px, and line height, measured with the themed font at APPI.
// ---------------------------------------------------------------------------
procedure MeasureHint(const AHint: string; const AStyle: TTyStyleSet; APPI: Integer;
  ALines: TStrings; out AWidthPx, AHeightPx, ALineHPx: Integer; AWrapPx: Integer = 0);
var
  Meas: TBitmap;
  i, w, fs: Integer;
  src, part: TStringList;
begin
  ALines.Text := AHint;              // splits on CR/LF
  if ALines.Count = 0 then ALines.Add('');
  fs := AStyle.FontSize; if fs <= 0 then fs := 9;
  AWidthPx := 0;
  Meas := TBitmap.Create;
  try
    Meas.SetSize(1, 1);
    TyConfigureMeasureFont(Meas.Canvas, AStyle.FontName, fs, AStyle.FontWeight, APPI);
    ALineHPx := Meas.Canvas.TextHeight('Ag');
    if ALineHPx < 1 then ALineHPx := 1;
    { #178: MaxWidth wraps a line wider than it, at spaces and between CJK glyphs, as LCL's hint
      does -- it was ignored, and a long hint ran across the screen. }
    if AWrapPx > 0 then
    begin
      src := TStringList.Create;
      part := TStringList.Create;
      try
        src.Assign(ALines);
        ALines.Clear;
        for i := 0 to src.Count - 1 do
          if Meas.Canvas.TextWidth(src[i]) <= AWrapPx then
            ALines.Add(src[i])
          else
          begin
            part.Clear;
            TyWrapTextCJK(src[i], AWrapPx, Meas.Canvas, part);
            ALines.AddStrings(part);
          end;
        if ALines.Count = 0 then ALines.Add('');
      finally
        part.Free;
        src.Free;
      end;
    end;
    for i := 0 to ALines.Count - 1 do
    begin
      w := Meas.Canvas.TextWidth(ALines[i]);
      if w > AWidthPx then AWidthPx := w;
    end;
  finally
    Meas.Free;
  end;
  AHeightPx := ALines.Count * ALineHPx;
end;

// ---------------------------------------------------------------------------
// TTyHintWindow
// ---------------------------------------------------------------------------
{ #178: the DPI of the monitor under the pointer, where LCL puts the hint -- the hint window's
  own font PPI is the primary screen's, so on a second monitor of another DPI the hint was
  measured and drawn at the wrong size. Paint uses the same value CalcHintRect sized it with. }
function TTyHintWindow.HintPPI: Integer;
begin
  Result := FHintPPI;
  if Result <= 0 then Result := Font.PixelsPerInch;
  if Result <= 0 then Result := 96;
end;

function TTyHintWindow.HintStyle: TTyStyleSet;
var
  source: TTyHint;
  ctl: TTyStyleController;
begin
  source := nil;
  if ActiveIndex(FSource) >= 0 then
    source := FSource
  else if Length(UActive) > 0 then
    source := UActive[High(UActive)];
  ctl := nil;
  if source <> nil then ctl := source.Controller;
  if ctl = nil then ctl := TyDefaultController;
  Result := ctl.Model.ResolveStyle('TyHint', '', []);
end;

function TTyHintWindow.CalcHintRect(MaxWidth: Integer; const AHint: string;
  AData: Pointer): TRect;
var
  S: TTyStyleSet;
  Lines: TStringList;
  ppi, tw, th, lh, padL, padR: Integer;
  mon: TMonitor;
begin
  { LCL's one window belongs to the application; a control that shows a tip of its own (a track
    bar, a grid whose thumb is dragged) owns the window. }
  if Owner is TControl then FSource := HintFor(TControl(Owner))
  else if Owner = Application then FSource := UAsked
  else FSource := nil;
  S := HintStyle;
  mon := Screen.MonitorFromPoint(Mouse.CursorPos);
  if mon <> nil then FHintPPI := mon.PixelsPerInch else FHintPPI := 0;
  ppi := HintPPI;
  padL := MulDiv(S.Padding.Left, ppi, 96);
  padR := MulDiv(S.Padding.Right, ppi, 96);
  FWrapPx := 0;
  if MaxWidth > 0 then
  begin
    FWrapPx := MaxWidth - padL - padR;
    if FWrapPx < 1 then FWrapPx := 1;
  end;
  Lines := TStringList.Create;
  try
    MeasureHint(AHint, S, ppi, Lines, tw, th, lh, FWrapPx);
  finally
    Lines.Free;
  end;
  Result := TyHintContentRect(tw, th,
    padL, MulDiv(S.Padding.Top, ppi, 96),
    padR, MulDiv(S.Padding.Bottom, ppi, 96));
end;

procedure TTyHintWindow.Paint;
var
  P: TTyPainter;
  S: TTyStyleSet;
  Lines: TStringList;
  R, LineRect: TRect;
  ppi, fs, tw, th, lh, i, cW, cH, yOff: Integer;
begin
  S := HintStyle;
  ppi := HintPPI;   { #178: what CalcHintRect sized it with }
  fs := S.FontSize; if fs <= 0 then fs := 9;
  R := ClientRect;
  cW := R.Right - R.Left;
  cH := R.Bottom - R.Top;
  // Match the erase colour to the hint where the window is rectangular.
  if S.Background.Kind = tfkSolid then
    Color := TyColorToLCL(S.Background.Color);
  TyBeginPopupPaint(Self);
  P := TTyPainter.Create;
  Lines := TStringList.Create;
  try
    P.BeginPaint(Canvas, R, ppi);
    if tpBackground in S.Present then
      P.FillBackground(Rect(0, 0, cW, cH), S.Background, S.BorderRadius, (tpBorderColor in S.Present) and (S.BorderWidth > 0));
    if (tpBorderColor in S.Present) and (S.BorderWidth > 0) then
      P.StrokeBorder(Rect(0, 0, cW, cH), S.BorderRadius, S.BorderWidth, S.BorderColor);
    MeasureHint(Caption, S, ppi, Lines, tw, th, lh, FWrapPx);
    yOff := P.Scale(S.Padding.Top);
    for i := 0 to Lines.Count - 1 do
    begin
      LineRect := Rect(P.Scale(S.Padding.Left), yOff + i * lh,
        cW - P.Scale(S.Padding.Right), yOff + (i + 1) * lh);
      P.DrawText(LineRect, Lines[i], S.FontName, fs, S.FontWeight, S.TextColor,
        taLeftJustify, tlCenter, False);
    end;
    P.EndPaint;
  finally
    Lines.Free;
    P.Free;
  end;
  ApplyRoundRegion;
end;

{ Shape the hint window with a rounded region matching the themed radius (scaled
  to device PPI). Re-applied on every Paint so it follows size/PPI/theme changes
  (a hint window is tiny and short-lived, so the redundant re-apply is cheap and
  avoids a stale shape after a theme switch). }
procedure TTyHintWindow.ApplyRoundRegion;
var
  S: TTyStyleSet;
  d: Integer;
  Rgn: HRGN;
begin
  if not HandleAllocated then Exit;
  if TyIsWayland then Exit;
  S := HintStyle;
  d := MulDiv(S.BorderRadius, HintPPI, 96) * 2;
  if d <= 0 then
  begin
    SetWindowRgn(Handle, 0, True);
    Exit;
  end;
  // +1: CreateRoundRectRgn right/bottom are exclusive. SetWindowRgn takes ownership.
  Rgn := CreateRoundRectRgn(0, 0, Width + 1, Height + 1, d, d);
  SetWindowRgn(Handle, Rgn, True);
end;

// ---------------------------------------------------------------------------
// TTyHint
// ---------------------------------------------------------------------------
constructor TTyHint.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FActive := True;
  FInstalled := False;
  // Runtime-created (not streamed): install now. Streamed instances install in Loaded.
  if not (csLoading in ComponentState) then
    Apply;
end;

destructor TTyHint.Destroy;
begin
  if FInstalled then
  begin
    UninstallHintWindow(Self);
    FInstalled := False;
  end;
  inherited Destroy;
end;

procedure TTyHint.Loaded;
begin
  inherited Loaded;
  Apply;
end;

procedure TTyHint.Apply;
var
  want: Boolean;
begin
  want := FActive and not (csDesigning in ComponentState);
  if want = FInstalled then Exit;
  if want then
    InstallHintWindow(Self)
  else
    UninstallHintWindow(Self);
  FInstalled := want;
end;

procedure TTyHint.HintAsked(var HintStr: string; var CanShow: Boolean;
  var HintInfo: THintInfo);
begin
  UAsked := HintFor(HintInfo.HintControl);
end;

procedure TTyHint.SetController(AValue: TTyStyleController);
begin
  if FController = AValue then Exit;
  if FController <> nil then FController.RemoveFreeNotification(Self);
  FController := AValue;
  { The controller may sit on another form, or have no owner at all, and the owner's broadcast
    reaches this component only when the two share an owner. Without a free notification a
    freed controller stayed here: the IDE reads this property
    when it saves the form. }
  if FController <> nil then FController.FreeNotification(Self);
end;

procedure TTyHint.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FController) then FController := nil;
end;

procedure TTyHint.SetActive(AValue: Boolean);
begin
  if FActive = AValue then Exit;
  FActive := AValue;
  Apply;
end;

end.
