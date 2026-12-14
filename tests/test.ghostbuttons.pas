unit test.ghostbuttons;
{ #578. A 'ghost' button -- and every toolbar command button is one (TTyCustomToolBar.ApplyToButton
  gives a flat bar's buttons that class) -- is a button with nothing round it until it is touched:
  in every built-in theme and both modes, at rest and when disabled, it has no background, no
  border, no bevel and no shadow. Hovered it shows the theme's wash or ring.

  Read through the CONTROLS' own resolution (TTyCustomControl.CurrentStyle: type key, StyleClass,
  CurrentStates, font), not the bare model, so every button that resolves through TyButton /
  TySpeedButton / TyGlyphContainerButton is covered, the drop-down, menu, colour and glyph buttons
  and a tool button on a flat tool bar among them. No theme is exempt. Each offender is one line
  (theme / mode / class / state / property = value), and one assertion reports them all. }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, fpcunit, testregistry, Forms, Controls,
  tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.BuiltinThemes,
  tyControls.Button, tyControls.GlyphButtons, tyControls.DropButtons, tyControls.ColorButton,
  tyControls.ToolBar;
type
  TGhostButtonThemesTest = class(TTestCase)
  private
    FBad: TStringList;
    procedure ForEachButton(AWhat: Integer);   // 0 rest + disabled, 1 hover, 2 selected
  published
    procedure TestGhostIsBareAtRestAndDisabledInEveryTheme;
    procedure TestGhostHoverIsVisibleInEveryTheme;
    procedure TestGhostSelectedIsVisibleInEveryTheme;
  end;

implementation

const
  { The most a "nothing there" value may show: an alpha of 12 out of 255 (under 5%) reads as no
    fill, no line, no shadow on any surface. }
  TyGhostMaxAlpha = 12;

type
  { Protected access: CurrentStyle / StyleInState are what the control paints with. }
  TCtlAccess = class(TTyCustomControl);

  { The bar hands out 'ghost' when it lays its buttons out (AlignControls, protected). }
  TBarAccess = class(TTyToolBar)
  public
    procedure ForceLayout;
  end;

procedure TBarAccess.ForceLayout;
var
  r: TRect;
begin
  r := Rect(0, 0, Width, Height);
  AlignControls(nil, r);
end;

function FillAlpha(const AFill: TTyFill): Integer;
var
  k: Integer;
begin
  case AFill.Kind of
    tfkNone: Result := 0;
    tfkSolid: Result := TyAlphaOf(AFill.Color);
    tfkLinearGradient:
      begin
        Result := TyAlphaOf(AFill.GradFrom);
        if TyAlphaOf(AFill.GradTo) > Result then Result := TyAlphaOf(AFill.GradTo);
        for k := 0 to High(AFill.GradStops) do
          if TyAlphaOf(AFill.GradStops[k].Color) > Result then
            Result := TyAlphaOf(AFill.GradStops[k].Color);
      end;
  else
    Result := 255;   // an image or a nine-slice is always something painted
  end;
end;

function BgAlpha(const S: TTyStyleSet): Integer;
begin
  if tpBackground in S.Present then Result := FillAlpha(S.Background) else Result := 0;
end;

{ The border the frame paints: a width, a colour and not 'border-style: none' (TyBorderVisible),
  with a colour that shows. 0 when there is none. }
function BorderAlpha(const S: TTyStyleSet): Integer;
begin
  if TyBorderVisible(S) then Result := TyAlphaOf(S.BorderColor) else Result := 0;
end;

function ShadowAlpha(const S: TTyStyleSet): Integer;
begin
  if tpShadow in S.Present then Result := TyAlphaOf(S.ShadowColor) else Result := 0;
end;

function InkStr(C: TTyColor): string;
begin
  Result := Format('#%.2x%.2x%.2x/%d', [TyRedOf(C), TyGreenOf(C), TyBlueOf(C), TyAlphaOf(C)]);
end;

procedure CheckBare(ABad: TStringList; const AWho: string; const S: TTyStyleSet);
begin
  if BgAlpha(S) > TyGhostMaxAlpha then
    ABad.Add(Format('%s: background alpha %d (kind %d)', [AWho, BgAlpha(S), Ord(S.Background.Kind)]));
  if BorderAlpha(S) > TyGhostMaxAlpha then
    ABad.Add(Format('%s: border %dpx alpha %d', [AWho, S.BorderWidth, BorderAlpha(S)]));
  if (tpRenderStyle in S.Present) and (S.RenderStyle <> trsFlat) then
    ABad.Add(Format('%s: render-style %d (bevel)', [AWho, Ord(S.RenderStyle)]))
  else if TyBorderVisible(S) and (S.BorderStyle in [tbsOutset, tbsInset]) then
    ABad.Add(Format('%s: border-style %d (bevel)', [AWho, Ord(S.BorderStyle)]));
  if ShadowAlpha(S) > TyGhostMaxAlpha then
    ABad.Add(Format('%s: shadow alpha %d', [AWho, ShadowAlpha(S)]));
end;

{ Hover feedback: a fill, a line or an ink the rest style does not have. A faint wash counts
  (fluent's subtle hover is a 3% tint by design): what is caught is a hover that paints nothing
  the rest style does not already paint. }
procedure CheckHover(ABad: TStringList; const AWho: string; const ARest, AHover: TTyStyleSet);
var
  fill, line, ink, bevel: Boolean;
begin
  fill := (BgAlpha(AHover) > 0) and
    ((BgAlpha(ARest) = 0) or (AHover.Background.Color <> ARest.Background.Color));
  line := (BorderAlpha(AHover) > 0) and
    ((BorderAlpha(ARest) = 0) or (AHover.BorderColor <> ARest.BorderColor));
  ink := (TyRedOf(AHover.TextColor) <> TyRedOf(ARest.TextColor))
    or (TyGreenOf(AHover.TextColor) <> TyGreenOf(ARest.TextColor))
    or (TyBlueOf(AHover.TextColor) <> TyBlueOf(ARest.TextColor));
  bevel := (tpRenderStyle in AHover.Present) and (AHover.RenderStyle <> trsFlat);
  if not (fill or line or ink or bevel) then
    ABad.Add(Format('%s: hover shows nothing (bg alpha %d, border alpha %d, ink %s = rest %s)',
      [AWho, BgAlpha(AHover), BorderAlpha(AHover), InkStr(AHover.TextColor), InkStr(ARest.TextColor)]));
end;

{ #581. A selected (down, checked) ghost button must not look like an unselected one: a fill, a
  line or a bevel the rest style does not have. Ink alone does not count: a checked tool button
  is told from its neighbours by its face, not by a shade of its text. }
procedure CheckSelected(ABad: TStringList; const AWho: string; const ARest, ASel: TTyStyleSet);
var
  fill, line, bevel: Boolean;
begin
  fill := (BgAlpha(ASel) > TyGhostMaxAlpha) and
    ((BgAlpha(ARest) <= TyGhostMaxAlpha) or (ASel.Background.Color <> ARest.Background.Color));
  line := (BorderAlpha(ASel) > TyGhostMaxAlpha) and
    ((BorderAlpha(ARest) <= TyGhostMaxAlpha) or (ASel.BorderColor <> ARest.BorderColor));
  bevel := (tpRenderStyle in ASel.Present) and (ASel.RenderStyle <> trsFlat);
  if not (fill or line or bevel) then
    ABad.Add(Format('%s: selected shows nothing (bg alpha %d, border alpha %d)',
      [AWho, BgAlpha(ASel), BorderAlpha(ASel)]));
end;

procedure TGhostButtonThemesTest.ForEachButton(AWhat: Integer);
const
  KINDS = 8;   // 0..6 stand-alone classes, 7 a tool button on a flat tool bar
var
  form: TForm;
  bar: TTyToolBar;
  c: TTyStyleController;
  names: TStringArray;
  ctl: TTyCustomControl;
  i, m, k: Integer;
  mode, who: string;
  rest, dis, hov: TTyStyleSet;
begin
  TyRegisterBuiltinThemes;
  names := TyBuiltinThemeNames;
  AssertTrue('setup: the built-in themes are there', Length(names) >= 16);
  c := TTyStyleController.Create(nil);
  form := TForm.CreateNew(nil);
  try
    bar := TTyToolBar.Create(form);
    bar.Parent := form;
    bar.SetBounds(0, 0, 400, 32);
    bar.Controller := c;
    AssertTrue('setup: a tool bar is flat by default', bar.Flat);
    for i := 0 to High(names) do
      for m := 0 to 1 do
      begin
        if m = 0 then mode := 'light' else mode := 'dark';
        c.ThemeName := names[i];
        c.Mode := mode;
        for k := 0 to KINDS - 1 do
        begin
          case k of
            0: ctl := TTyButton.Create(form);
            1: ctl := TTySpeedButton.Create(form);
            2: ctl := TTyDropDownButton.Create(form);
            3: ctl := TTyMenuButton.Create(form);
            4: ctl := TTyColorButton.Create(form);
            5: ctl := TTyGlyphButton.Create(form);
            6: ctl := TTyGlyphContainerButton.Create(form);
          else
            ctl := TTyToolButton.Create(form);
          end;
          try
            if k < 7 then
            begin
              ctl.Controller := c;
              TTyCustomButton(ctl).StyleClass := 'ghost';
            end
            else
            begin
              ctl.Parent := bar;   // the bar stamps 'ghost' on it and lends its controller
              TBarAccess(bar).ForceLayout;
              AssertEquals('setup: the flat bar made its button a ghost', 'ghost',
                TTyCustomButton(ctl).StyleClass);
            end;
            who := Format('%s/%s %s', [names[i], mode, ctl.ClassName]);
            if k = 7 then who := who + ' (on a tool bar)';
            rest := TCtlAccess(ctl).CurrentStyle;
            if AWhat = 1 then
            begin
              hov := TCtlAccess(ctl).StyleInState([tysHover]);
              CheckHover(FBad, who, rest, hov);
            end
            else if AWhat = 2 then
            begin
              hov := TCtlAccess(ctl).StyleInState([tysSelected]);
              CheckSelected(FBad, who, rest, hov);
            end
            else
            begin
              CheckBare(FBad, who + ' rest', rest);
              ctl.Enabled := False;
              dis := TCtlAccess(ctl).CurrentStyle;
              CheckBare(FBad, who + ' disabled', dis);
            end;
          finally
            ctl.Free;
          end;
        end;
      end;
  finally
    form.Free;
    c.Free;
  end;
end;

procedure TGhostButtonThemesTest.TestGhostIsBareAtRestAndDisabledInEveryTheme;
begin
  FBad := TStringList.Create;
  try
    ForEachButton(0);
    AssertEquals('ghost buttons that still look like buttons at rest or disabled:'
      + LineEnding + FBad.Text, 0, FBad.Count);
  finally
    FreeAndNil(FBad);
  end;
end;

procedure TGhostButtonThemesTest.TestGhostHoverIsVisibleInEveryTheme;
begin
  FBad := TStringList.Create;
  try
    ForEachButton(1);
    AssertEquals('ghost buttons with no hover feedback:' + LineEnding + FBad.Text, 0, FBad.Count);
  finally
    FreeAndNil(FBad);
  end;
end;

procedure TGhostButtonThemesTest.TestGhostSelectedIsVisibleInEveryTheme;
begin
  // #581. Red for a theme with no TyButton.ghost:selected rule (and no plain :selected one):
  // a tool bar's check button that is down looks like one that is up.
  FBad := TStringList.Create;
  try
    ForEachButton(2);
    AssertEquals('selected ghost buttons that look unselected:' + LineEnding + FBad.Text, 0, FBad.Count);
  finally
    FreeAndNil(FBad);
  end;
end;

initialization
  RegisterTest(TGhostButtonThemesTest);
end.
