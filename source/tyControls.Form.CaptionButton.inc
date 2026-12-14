{ tyControls.Form, part of the unit's implementation (an include file, not a unit of its own):
  TTyCaptionButton. Included by tyControls.Form.pas; the declarations stay there. }

{ TTyCaptionButton }

procedure TTyCaptionButton.SetKind(AValue: TTyCaptionButtonKind);
begin
  // NB: do NOT early-exit on FKind = AValue. cbkClose is the enum default (0), so the close
  // button (created then set to cbkClose) would otherwise never sync StyleClass to 'close' —
  // leaving `TyCaptionButton.close { }` rules (e.g. XP's red close) unmatched. StyleClass has
  // its own no-op guard, so re-assigning the same value is cheap.
  FKind := AValue;
  StyleClass := KindVariant;
  Invalidate;
end;

function TTyCaptionButton.GetStyleTypeKey: string;
begin
  Result := 'TyCaptionButton';
end;

function TTyCaptionButton.CurrentStates: TTyStateSet;
begin
  Result := inherited CurrentStates;
  { #567: the window of the bar it sits on is inactive. Applied before the other states, so a
    hovered or pressed button still shows :hover / :active. }
  if not (tysDisabled in Result) and (Parent is TTyCustomTitleBar)
     and TTyCustomTitleBar(Parent).FormWindowInactive then
  begin
    Exclude(Result, tysNormal);
    Include(Result, tysInactive);
  end;
end;

function TTyCaptionButton.KindVariant: string;
begin
  case FKind of
    cbkClose: Result := 'close';
    cbkMin: Result := 'min';
    cbkMax: Result := 'max';
    cbkRestore: Result := 'restore';
  end;
end;

function TTyCaptionButton.KindGlyph: TTyGlyphKind;
begin
  case FKind of
    cbkClose: Result := tgClose;
    cbkMin: Result := tgMinimize;
    cbkMax: Result := tgMaximize;
    cbkRestore: Result := tgRestore;
  end;
end;

function TTyCaptionButton.KindGlyphToken: string;
begin
  case FKind of
    cbkClose: Result := '--glyph-close';
    cbkMin: Result := '--glyph-minimize';
    cbkMax: Result := '--glyph-maximize';
    cbkRestore: Result := '--glyph-restore';
  else Result := '';
  end;
end;

procedure TTyCaptionButton.SetShowGlyphOnHoverOnly(AValue: Boolean);
begin
  if FShowGlyphOnHoverOnly = AValue then
    Exit;
  FShowGlyphOnHoverOnly := AValue;
  Invalidate;
end;

procedure TTyCaptionButton.Click;
begin
  { #328: the bar may sit on another form since its last layout -- a panel holding it moved, and
    no notification of the LCL's reaches a control when one of its ancestors is given a new
    parent (only its windows are made again, and only where there are windows). The bar finds
    its form first, so the click is that form's and never the one the bar came from. }
  if Parent is TTyCustomTitleBar then TTyCustomTitleBar(Parent).UpdateBarHost;
  inherited Click;
end;

procedure TTyCaptionButton.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
var
  P: TTyPainter;
  S: TTyStyleSet;
  R, GlyphRect: TRect;
  GlyphSize: Integer;
  CX, CY: Integer;
  DrawGlyph: Boolean;
begin
  P := TTyPainter.Create;
  try
    R := Rect(0, 0, ARect.Right - ARect.Left, ARect.Bottom - ARect.Top);
    P.BeginPaint(ACanvas, ARect, APPI);
    S := CurrentStyle;
    DrawFrame(P, R, S);
    { Determine whether glyph should be drawn }
    if FShowGlyphOnHoverOnly then
      DrawGlyph := FHover or FPressed
    else
      DrawGlyph := True;
    if DrawGlyph then
    begin
      // DrawGlyph insets ~4 logical px per side, so the glyph box must be that much
      // larger than the desired stroke extent or the icon collapses to a few pixels.
      // Density axis: classic keeps the bespoke 18 logical px (byte-identical); modern reads
      // --icon-size (20) so the caption glyphs match the roomier modern chrome. Gated on density
      // because the classic theme DEFINES --icon-size:16 -- reading the token unconditionally would
      // shrink the classic caption glyph from 18 to 16 (a drift). 20 keeps a healthy margin over
      // DrawGlyph's ~4px/side inset floor.
      if ActiveController.Density = tdModern then
        GlyphSize := P.Scale(TyDensityMetric(ActiveController, 18, '--icon-size'))
      else
        GlyphSize := P.Scale(18);
      CX := R.Left + (R.Right - R.Left - GlyphSize) div 2;
      CY := R.Top + (R.Bottom - R.Top - GlyphSize) div 2;
      GlyphRect := Rect(CX, CY, CX + GlyphSize, CY + GlyphSize);
      // v3/C5: the caption glyph is theme-overridable with an icon-font codepoint.
      TyDrawGlyph(P, ActiveController, GlyphRect, KindGlyphToken, KindGlyph, S.TextColor, 1);
    end;
    P.EndPaint;
  finally
    P.Free;
  end;
end;

procedure TTyCaptionButton.Paint;
begin
  RenderTo(Canvas, ClientRect, Font.PixelsPerInch);
end;
