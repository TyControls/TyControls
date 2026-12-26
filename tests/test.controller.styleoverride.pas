unit test.controller.styleoverride;
{$mode objfpc}{$H+}

{ TTyStyleController.StyleOverride -- a tycss patch composed on top of the active theme, the
  "tweak the system theme a little without authoring a whole theme" door. These tests pin the two
  things that make it more than a one-shot additive load: it PERSISTS across theme switches and
  density changes (re-applied whenever layer-1 reloads), and doing so does NOT drop the runtime
  accent (a REPLACE load clears the accent override -- SetDensity used to lose it; the reload path
  now saves and restores it). }

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyControls.Controller;

type
  TControllerStyleOverrideTest = class(TTestCase)
  published
    procedure OverridePatchesTheResolvedStyle;
    procedure OverrideWinsOverAnExplicitlyLoadedTheme;
    procedure OverrideSurvivesADensityChange;
    procedure ClearingTheOverrideRestoresTheBase;
    { The three below name a theme that is NOT registered -- the state SetThemeName explicitly
      allows (it retries when the name appears). ReloadThemeLayer had a branch that loaded
      nothing for exactly that state, so layer-1 was never rebuilt and every patch stacked. The
      clearing test above never saw it because its controller names no theme. }
    procedure ClearingTheOverrideWorksUnderAnUnregisteredThemeName;
    procedure AReplacedOverrideDoesNotStackUnderAnUnregisteredThemeName;
    procedure DensityRoundTripDropsThePackUnderAnUnregisteredThemeName;
    { The OTHER branch that could load nothing: a ThemeFile that has gone away
      while the program runs, which is what an author gets the moment they
      rename the .tycss they are working on. }
    procedure ClearingItWorksEvenIfTheThemeFileWentAway;
    procedure AccentSurvivesADensityChange;
    procedure AccentSurvivesAnOverrideChange;
    procedure TheDefaultControllerTakesItInCode;
    { #106: an additive rule on a key the theme leaves to the built-in base layer. }
    procedure APaddingPatchKeepsTheCascadersLook;
    procedure ABorderPatchLeavesHoverAndFocusAboveIt;
    procedure AnOverrideKeepsTheButtonOnTheBareController;
    procedure EveryBuiltinThemeKeepsEveryKeyUnderAPaddingPatch;
    procedure EveryClassAndStateKeepsItsLookUnderAPaddingPatch;
    procedure AThemesOwnStateRuleStaysAboveTheCopiedBase;
    procedure APatchOnAThemedKeyBringsNoBaseBack;
  end;

  { #754: a StyleOverride with the tokens of a theme that has light and dark modes. The rules of
    an additive layer are read against the modes of the theme under it. }
  TOverrideModeTokenTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FText: string;
    { a theme of two modes: --both is in either, --by-day and --by-night in one of them only }
    procedure LoadTwoModes;
    procedure CheckRejected(const AWhere, AText, AToken: string);
    procedure SetIt;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure EveryTokenOfEveryThemeInAnyOrder;
    procedure AThemeFileALoadedTextAndAPatchInCode;
    procedure DensityAndAccent;
    procedure ATokenThatDoesNotExistIsReportedAtOnce;
    procedure ARejectedOverrideLeavesTheThemeUsable;
    procedure ABrokenValueInOneModeIsReportedAtOnce;
    procedure ATokenOfOneModeCountsInThatModeOnly;
    procedure ATokenOfOneModeByEveryRoad;
    procedure AShorthandCountsAsAWholeOrNotAtAll;
    procedure AStateRuleWithATokenOfOneMode;
    procedure AGlassBlurWithATokenOfOneMode;
    procedure ATokenOfOneModeOnARegisteredKey;
    procedure APatchMayBringItsOwnModes;
    procedure AThemesOwnMissingTokenIsStillReported;
  end;

implementation

uses
  tyControls.Types, tyControls.StyleModel, tyControls.BuiltinThemes, tyControls.ThemeRegistry,
  tyControls.Css.AddOns,
  tyControls.DefaultTheme, tyControls.Css.Parser;

{ The resolved border-width of TyButton -- a clean integer to watch an override land on. 7px is a
  distinctive value the base theme does not use. }
function ButtonBorderWidth(AController: TTyStyleController): Integer;
begin
  Result := AController.Model.ResolveStyle('TyButton', '', []).BorderWidth;
end;

procedure TControllerStyleOverrideTest.OverridePatchesTheResolvedStyle;
var c: TTyStyleController;
begin
  c := TTyStyleController.Create(nil);
  try
    AssertTrue('base TyButton is not already 7px (would void the test)', ButtonBorderWidth(c) <> 7);
    c.StyleOverride := 'TyButton { border-width: 7px; }';
    AssertEquals('the override patched the resolved style', 7, ButtonBorderWidth(c));
  finally
    c.Free;
  end;
end;

procedure TControllerStyleOverrideTest.OverrideWinsOverAnExplicitlyLoadedTheme;
var c: TTyStyleController;
begin
  { A REPLACE theme load clears the user layer; the override must re-compose on top and win. }
  c := TTyStyleController.Create(nil);
  try
    c.StyleOverride := 'TyButton { border-width: 7px; }';
    c.LoadThemeCss('TyButton { border-width: 3px; }');   // a "theme" that disagrees
    AssertEquals('the override still wins after a theme load', 7, ButtonBorderWidth(c));
  finally
    c.Free;
  end;
end;

procedure TControllerStyleOverrideTest.OverrideSurvivesADensityChange;
var c: TTyStyleController;
begin
  c := TTyStyleController.Create(nil);
  try
    c.StyleOverride := 'TyButton { border-width: 7px; }';
    c.Density := tdModern;   // reloads layer-1 + density pack; the override must re-apply on top
    AssertEquals('the override survived a density change', 7, ButtonBorderWidth(c));
  finally
    c.Free;
  end;
end;

procedure TControllerStyleOverrideTest.ClearingTheOverrideWorksUnderAnUnregisteredThemeName;
var c: TTyStyleController; base: Integer;
begin
  c := TTyStyleController.Create(nil);
  try
    c.ThemeName := 'ty-test-theme-that-is-not-registered';   { silent: allowed to fail and retry }
    base := ButtonBorderWidth(c);
    c.StyleOverride := 'TyButton { border-width: 7px; }';
    AssertEquals('override applied', 7, ButtonBorderWidth(c));
    c.StyleOverride := '';
    AssertEquals('clearing restored the base even though the name never resolved',
      base, ButtonBorderWidth(c));
  finally
    c.Free;
  end;
end;

procedure TControllerStyleOverrideTest.AReplacedOverrideDoesNotStackUnderAnUnregisteredThemeName;
var c: TTyStyleController; base: Integer;
begin
  c := TTyStyleController.Create(nil);
  try
    c.ThemeName := 'ty-test-theme-that-is-not-registered';
    base := ButtonBorderWidth(c);
    c.StyleOverride := 'TyButton { border-width: 7px; }';
    AssertEquals('first override applied', 7, ButtonBorderWidth(c));
    { A second patch that says nothing about border-width must REPLACE the first, not sit on
      top of it: with layer-1 never rebuilt, the 7px rule stayed in FRules underneath. A
      padding-only patch leaves the base's border-width alone, so it is back to the base (#106:
      it used to read 0, the patch having dropped the built-in TyButton rules). }
    c.StyleOverride := 'TyButton { padding: 3px; }';
    AssertTrue('sanity: the base itself is not 7', base <> 7);
    AssertEquals('the earlier border-width (7) did not survive the replacement',
      base, ButtonBorderWidth(c));
  finally
    c.Free;
  end;
end;

procedure TControllerStyleOverrideTest.DensityRoundTripDropsThePackUnderAnUnregisteredThemeName;
var c: TTyStyleController; classicH, modernH: Integer;
begin
  c := TTyStyleController.Create(nil);
  try
    c.ThemeName := 'ty-test-theme-that-is-not-registered';
    classicH := c.Metric('--control-height', 0);
    c.Density := tdModern;
    modernH := c.Metric('--control-height', 0);
    AssertTrue('precondition: modern really changes the token ('
      + IntToStr(classicH) + ' -> ' + IntToStr(modernH) + ')', modernH <> classicH);
    { Back to classic goes through the same reload; the additive modern pack can only be dropped
      by rebuilding layer-1, which the no-load branch skipped. }
    c.Density := tdClassic;
    AssertEquals('the modern pack is gone again', classicH, c.Metric('--control-height', 0));
  finally
    c.Free;
  end;
end;

procedure TControllerStyleOverrideTest.ClearingTheOverrideRestoresTheBase;
var c: TTyStyleController; base: Integer;
begin
  c := TTyStyleController.Create(nil);
  try
    base := ButtonBorderWidth(c);
    c.StyleOverride := 'TyButton { border-width: 7px; }';
    AssertEquals('override applied', 7, ButtonBorderWidth(c));
    c.StyleOverride := '';   // an additive layer cannot be unloaded -> the chain is rebuilt clean
    AssertEquals('clearing the override restored the base', base, ButtonBorderWidth(c));
  finally
    c.Free;
  end;
end;

procedure TControllerStyleOverrideTest.ClearingItWorksEvenIfTheThemeFileWentAway;
var
  c: TTyStyleController;
  base: Integer;
  path: string;
begin
  { THE OTHER BRANCH THAT COULD LOAD NOTHING. A ThemeFile that has been moved,
    renamed or deleted while the program runs is the file-shaped version of a
    theme name that does not resolve, and it used to fail the same way: nothing
    was loaded, so nothing was cleared, so the override was stuck.

    A deleted theme file is not an exotic state -- it is what an author gets
    the moment they rename the .tycss they are working on. }
  path := GetTempFileName('', 'tycss');
  c := TTyStyleController.Create(nil);
  try
    with TStringList.Create do
    try
      Text := 'TyButton { border-width: 2px; }';
      SaveToFile(path);
    finally
      Free;
    end;
    c.ThemeFile := path;
    base := ButtonBorderWidth(c);
    AssertEquals('the file was loaded to begin with', 2, base);

    c.StyleOverride := 'TyButton { border-width: 7px; }';
    AssertEquals('override applied', 7, ButtonBorderWidth(c));

    DeleteFile(path);
    c.StyleOverride := '';
    { The file is gone, so the base it falls back to is the built-in one rather
      than the 2px the file used to say. What matters is that the 7px patch is
      GONE: a stuck override is unrecoverable, a fallback is not. }
    AssertTrue('the patch did not survive the file going away',
      ButtonBorderWidth(c) <> 7);
  finally
    c.Free;
    DeleteFile(path);
  end;
end;

procedure TControllerStyleOverrideTest.AccentSurvivesADensityChange;
var c: TTyStyleController;
begin
  { The bug this feature exposed: SetDensity -> ReloadThemeLayer -> REPLACE load cleared the
    accent override. The reload now saves/restores it. }
  c := TTyStyleController.Create(nil);
  try
    c.SetAccent('#123456');
    AssertEquals('accent is set', '#123456', c.AccentOverride);
    c.Density := tdModern;
    AssertEquals('accent survived the density change', '#123456', c.AccentOverride);
  finally
    c.Free;
  end;
end;

procedure TControllerStyleOverrideTest.AccentSurvivesAnOverrideChange;
var c: TTyStyleController;
begin
  c := TTyStyleController.Create(nil);
  try
    c.SetAccent('#123456');
    c.StyleOverride := 'TyButton { border-width: 7px; }';   // rebuilds the chain
    AssertEquals('accent survived setting an override', '#123456', c.AccentOverride);
  finally
    c.Free;
  end;
end;

procedure TControllerStyleOverrideTest.TheDefaultControllerTakesItInCode;
var saved: string;
begin
  { The default controller has no editor popup -- it is set in code. Same effect. }
  saved := TyDefaultController.StyleOverride;
  try
    TyDefaultController.StyleOverride := 'TyButton { border-width: 7px; }';
    AssertEquals('default controller applied the override', 7,
      ButtonBorderWidth(TyDefaultController));
  finally
    TyDefaultController.StyleOverride := saved;   { leave the shared singleton as we found it }
  end;
end;

{ ===== #106: an additive rule on a key the theme leaves to the base layer =====
  'default' is themes/auto.tycss. It dresses TyEdit itself but has no TyCascader rule, so the
  cascader is drawn by the built-in base layer (themes/light.tycss). A patch went into the user
  layer, and a plain rule there counted as the theme taking the key over: the base rules for it
  were dropped and the cascader lost everything the patch did not say. The same one-property
  patch has to behave the same way on both keys. }

{ Everything a resolved style carries except AProp, which the patch under test is allowed to move. }
function LookWithout(const S: TTyStyleSet; AProp: TTyProp): string;
var p: TTyProp;
begin
  Result := 'P[';
  for p := Low(TTyProp) to High(TTyProp) do
    if (p <> AProp) and (p in S.Present) then Result := Result + IntToStr(Ord(p)) + ',';
  Result := Result + '] bg=' + IntToStr(Ord(S.Background.Kind));
  case S.Background.Kind of
    tfkSolid: Result := Result + ':' + IntToHex(S.Background.Color, 8);
    tfkLinearGradient: Result := Result + ':' + IntToHex(S.Background.GradFrom, 8) + '>'
      + IntToHex(S.Background.GradTo, 8);
    tfkImage, tfkNineSlice: Result := Result + ':' + S.Background.ImagePath;
  end;
  Result := Result + ' fg=' + IntToHex(S.TextColor, 8);
  if AProp <> tpBorderColor then Result := Result + ' bc=' + IntToHex(S.BorderColor, 8);
  if AProp <> tpBorderWidth then Result := Result + ' bw=' + IntToStr(S.BorderWidth);
  if AProp <> tpPadding then
    Result := Result + ' pad=' + IntToStr(S.Padding.Left) + ',' + IntToStr(S.Padding.Top) + ','
      + IntToStr(S.Padding.Right) + ',' + IntToStr(S.Padding.Bottom);
  Result := Result + ' bs=' + IntToStr(Ord(S.BorderStyle)) + ' rs=' + IntToStr(Ord(S.RenderStyle))
    + ' r=' + IntToStr(S.BorderRadius) + ' f=' + S.FontName + '/' + IntToStr(S.FontSize) + '/'
    + IntToStr(S.FontWeight) + ' op=' + IntToStr(Round(S.Opacity * 1000))
    + ' sh=' + IntToHex(S.ShadowColor, 8) + '/' + IntToStr(S.ShadowBlur)
    + ' ol=' + IntToHex(S.OutlineColor, 8) + '/' + IntToStr(S.OutlineWidth);
end;

{ Every typeKey the built-in base layer has a rule for, sorted and unique. }
function BaseKeys: TStringList;
var parser: TTyCssParser; sheet: TTyCssStylesheet; i, j: Integer;
begin
  Result := TStringList.Create;
  Result.Sorted := True;
  Result.Duplicates := dupIgnore;
  parser := TTyCssParser.Create(tyControls.DefaultTheme.TyBuiltinThemeCss);
  try
    sheet := parser.Parse;
    try
      for i := 0 to sheet.Rules.Count - 1 do
        for j := 0 to High(TTyCssRule(sheet.Rules[i]).Selectors) do
          Result.Add(TTyCssRule(sheet.Rules[i]).Selectors[j].TypeName);
    finally
      sheet.Free;
    end;
  finally
    parser.Free;
  end;
end;

{ One padding-only rule for every key in AKeys. }
function PaddingPatch(AKeys: TStrings): string;
var i: Integer;
begin
  Result := '';
  for i := 0 to AKeys.Count - 1 do
    Result := Result + AKeys[i] + ' { padding: 6px 13px; }' + LineEnding;
end;

procedure TControllerStyleOverrideTest.APaddingPatchKeepsTheCascadersLook;
var c: TTyStyleController; s0, s1: TTyStyleSet; k: Integer;
const Keys: array[0..1] of string = ('TyEdit', 'TyCascader');
begin
  TyRegisterBuiltinThemes;
  for k := 0 to High(Keys) do
  begin
    c := TTyStyleController.Create(nil);
    try
      c.ThemeName := 'default';
      c.Mode := 'light';
      s0 := c.Model.ResolveStyle(Keys[k], '', []);
      AssertTrue(Keys[k] + ': precondition, it has a fill', tpBackground in s0.Present);
      AssertTrue(Keys[k] + ': precondition, the patch moves the padding', s0.Padding.Left <> 13);
      c.LoadThemeCssAdditive(Keys[k] + ' { padding: 6px 13px; }');
      s1 := c.Model.ResolveStyle(Keys[k], '', []);
      AssertEquals(Keys[k] + ': the padding landed', 13, s1.Padding.Left);
      AssertEquals(Keys[k] + ': everything but the padding is unchanged',
        LookWithout(s0, tpPadding), LookWithout(s1, tpPadding));
    finally
      c.Free;
    end;
  end;
end;

procedure TControllerStyleOverrideTest.ABorderPatchLeavesHoverAndFocusAboveIt;
{ The patch is a plain rule, so the base's :hover and :focus rules still apply over it, as the
  theme's own do over the same patch on TyEdit. Copying the base rules ABOVE the patch would lose
  the patch; letting the patch sit above every base rule would paint the focused field red. }
var c: TTyStyleController; h0, f0, h1, f1: TTyStyleSet; k: Integer;
const Keys: array[0..1] of string = ('TyEdit', 'TyCascader');
begin
  TyRegisterBuiltinThemes;
  for k := 0 to High(Keys) do
  begin
    c := TTyStyleController.Create(nil);
    try
      c.ThemeName := 'default';
      c.Mode := 'light';
      h0 := c.Model.ResolveStyle(Keys[k], '', [tysHover]);
      f0 := c.Model.ResolveStyle(Keys[k], '', [tysFocused]);
      AssertTrue(Keys[k] + ': precondition, the focused border is not the patch colour',
        f0.BorderColor <> TTyColor($FFFF0000));
      c.LoadThemeCssAdditive(Keys[k] + ' { border-color: #FF0000; }');
      AssertEquals(Keys[k] + ': the resting border is the patch', IntToHex($FFFF0000, 8),
        IntToHex(c.Model.ResolveStyle(Keys[k], '', []).BorderColor, 8));
      h1 := c.Model.ResolveStyle(Keys[k], '', [tysHover]);
      f1 := c.Model.ResolveStyle(Keys[k], '', [tysFocused]);
      AssertEquals(Keys[k] + ': the hovered look is unchanged', LookWithout(h0, tpPadding),
        LookWithout(h1, tpPadding));
      AssertEquals(Keys[k] + ': the focused look is unchanged', LookWithout(f0, tpPadding),
        LookWithout(f1, tpPadding));
    finally
      c.Free;
    end;
  end;
end;

procedure TControllerStyleOverrideTest.AnOverrideKeepsTheButtonOnTheBareController;
{ A controller that names no theme sits on the base layer for EVERY key, and StyleOverride is the
  same additive load. OverridePatchesTheResolvedStyle only looks at the border width, so it stayed
  green while the button lost its fill and its ink. }
var c: TTyStyleController; s0, s1: TTyStyleSet;
begin
  c := TTyStyleController.Create(nil);
  try
    s0 := c.Model.ResolveStyle('TyButton', '', []);
    AssertTrue('precondition: the button has a fill and ink',
      (tpBackground in s0.Present) and (tpTextColor in s0.Present));
    c.StyleOverride := 'TyButton { border-width: 7px; }';
    s1 := c.Model.ResolveStyle('TyButton', '', []);
    AssertEquals('the override landed', 7, s1.BorderWidth);
    AssertEquals('everything but the border width is unchanged',
      LookWithout(s0, tpBorderWidth), LookWithout(s1, tpBorderWidth));
  finally
    c.Free;
  end;
end;

procedure TControllerStyleOverrideTest.EveryBuiltinThemeKeepsEveryKeyUnderAPaddingPatch;
{ The whole matrix at rest: every built-in theme in both modes and the bare base, every key the
  base layer styles. A padding-only patch may move the padding and nothing else. The model is
  reused across themes -- each LoadFromCss is a REPLACE, the path ThemeName takes. }
var
  m: TTyStyleModel;
  keys, bad: TStringList;
  names: TStringArray;
  before: array of string;
  css, nm: string;
  i, n, md, moved: Integer;
const Modes: array[0..1] of string = ('light', 'dark');
begin
  keys := BaseKeys;
  bad := TStringList.Create;
  m := TTyStyleModel.Create;
  try
    AssertTrue('precondition: the base layer has its keys', keys.Count > 150);
    css := PaddingPatch(keys);
    names := TyBuiltinThemeNames;
    SetLength(before, keys.Count);
    for n := -1 to High(names) do
      for md := 0 to High(Modes) do
      begin
        if (n < 0) and (md > 0) then Continue;
        if n < 0 then
        begin
          m.LoadFromCss('');
          nm := '(no theme)';
        end
        else
        begin
          m.LoadFromCss(tyControls.BuiltinThemes.TyBuiltinThemeCss(names[n]));
          m.SetMode(Modes[md]);
          nm := names[n] + '/' + Modes[md];
        end;
        for i := 0 to keys.Count - 1 do
          before[i] := LookWithout(m.ResolveStyle(keys[i], '', []), tpPadding);
        m.LoadFromCssAdditive(css);
        moved := 0;
        for i := 0 to keys.Count - 1 do
          if LookWithout(m.ResolveStyle(keys[i], '', []), tpPadding) <> before[i] then
          begin
            Inc(moved);
            if moved <= 3 then nm := nm + ' ' + keys[i];
          end;
        if moved > 0 then bad.Add(nm + ' (' + IntToStr(moved) + ' keys)');
      end;
    AssertEquals('themes where a padding patch erased a key:' + LineEnding + bad.Text, 0, bad.Count);
  finally
    m.Free;
    bad.Free;
    keys.Free;
  end;
end;

procedure TControllerStyleOverrideTest.EveryClassAndStateKeepsItsLookUnderAPaddingPatch;
{ The same patch on 'default' and the bare base, across every class the key defines and every
  state. A fix that brought back only the plain base rule would pass the matrix above and lose the
  hover, focus and variant looks here. }
var
  m: TTyStyleModel;
  keys, classes, bad: TStringList;
  before: TStringList;
  css, tag: string;
  i, t, ci, si, idx, moved: Integer;
const
  Themes: array[0..1] of string = ('', 'default');
  States: array[0..5] of TTyStateSet = ([], [tysHover], [tysFocused], [tysActive], [tysDisabled],
    [tysSelected]);
begin
  keys := BaseKeys;
  classes := TStringList.Create;
  before := TStringList.Create;
  bad := TStringList.Create;
  m := TTyStyleModel.Create;
  try
    css := PaddingPatch(keys);
    moved := 0;
    for t := 0 to High(Themes) do
    begin
      if Themes[t] = '' then
        m.LoadFromCss('')
      else
      begin
        m.LoadFromCss(tyControls.BuiltinThemes.TyBuiltinThemeCss(Themes[t]));
        m.SetMode('light');
      end;
      before.Clear;
      for i := 0 to keys.Count - 1 do
      begin
        classes.Clear;
        classes.Add('');
        m.GetVariantsForType(keys[i], classes);
        for ci := 0 to classes.Count - 1 do
          for si := 0 to High(States) do
            before.Add(keys[i] + '.' + classes[ci] + ':' + IntToStr(si) + '='
              + LookWithout(m.ResolveStyle(keys[i], classes[ci], States[si]), tpPadding));
      end;
      AssertTrue('precondition: some keys define classes', before.Count > keys.Count * 6);
      m.LoadFromCssAdditive(css);
      idx := 0;
      for i := 0 to keys.Count - 1 do
      begin
        classes.Clear;
        classes.Add('');
        m.GetVariantsForType(keys[i], classes);
        for ci := 0 to classes.Count - 1 do
          for si := 0 to High(States) do
          begin
            tag := keys[i] + '.' + classes[ci] + ':' + IntToStr(si) + '='
              + LookWithout(m.ResolveStyle(keys[i], classes[ci], States[si]), tpPadding);
            if before[idx] <> tag then
            begin
              Inc(moved);
              if moved <= 3 then
                bad.Add('[' + Themes[t] + '] ' + before[idx] + LineEnding + '    now ' + tag);
            end;
            Inc(idx);
          end;
      end;
    end;
    AssertEquals('looks a padding patch moved, the first three:' + LineEnding + bad.Text, 0, moved);
  finally
    m.Free;
    bad.Free;
    before.Free;
    classes.Free;
    keys.Free;
  end;
end;

procedure TControllerStyleOverrideTest.AThemesOwnStateRuleStaysAboveTheCopiedBase;
{ A theme that only tweaks the cascader's hover leaves the key to the base layer and lays its
  :hover over the base's. The base rules a patch brings in go BELOW the theme's own rules, so the
  theme's hover still wins; appended after them, the base's :hover would take it back. }
var c: TTyStyleController; h0, h1: TTyStyleSet;
begin
  c := TTyStyleController.Create(nil);
  try
    c.LoadThemeCss('TyCascader:hover { border-color: #123456; }');
    h0 := c.Model.ResolveStyle('TyCascader', '', [tysHover]);
    AssertEquals('precondition: the theme''s hover is on top', IntToHex($FF123456, 8),
      IntToHex(h0.BorderColor, 8));
    AssertTrue('precondition: the base dresses the rest', tpBackground in h0.Present);
    c.LoadThemeCssAdditive('TyCascader { padding: 6px 13px; }');
    h1 := c.Model.ResolveStyle('TyCascader', '', [tysHover]);
    AssertEquals('the hovered look is unchanged', LookWithout(h0, tpPadding),
      LookWithout(h1, tpPadding));
  finally
    c.Free;
  end;
end;

procedure TControllerStyleOverrideTest.APatchOnAThemedKeyBringsNoBaseBack;
{ The other side: a key the theme does dress stays the theme's alone. A patch on it must not bring
  the base rules in, or every property the theme left out would come back from the base. }
var c: TTyStyleController; s0, s1: TTyStyleSet;
begin
  c := TTyStyleController.Create(nil);
  try
    c.LoadThemeCss('TyButton { background: #123456; }');
    s0 := c.Model.ResolveStyle('TyButton', '', []);
    AssertFalse('precondition: the theme owns the key, no base border', tpBorderWidth in s0.Present);
    c.LoadThemeCssAdditive('TyButton { padding: 6px 13px; }');
    s1 := c.Model.ResolveStyle('TyButton', '', []);
    AssertEquals('the padding landed', 13, s1.Padding.Left);
    AssertEquals('everything but the padding is unchanged', LookWithout(s0, tpPadding),
      LookWithout(s1, tpPadding));
  finally
    c.Free;
  end;
end;

{ ===== #754: the tokens of a theme's modes ===== }

procedure TOverrideModeTokenTest.SetUp;
begin
  TyRegisterBuiltinThemes;
  FCtl := TTyStyleController.Create(nil);
end;

procedure TOverrideModeTokenTest.TearDown;
begin
  FreeAndNil(FCtl);
  TyUnregisterTheme('two-modes-754');
end;

procedure TOverrideModeTokenTest.SetIt;
begin
  FCtl.StyleOverride := FText;
end;

procedure TOverrideModeTokenTest.LoadTwoModes;
begin
  { by name: a text that was loaded is not there any more once StyleOverride is set }
  TyRegisterThemeCss('two-modes-754', 'TyEdit { background: #FFFFFF; color: #101010; border: 1px solid #202020; } '
    + 'TyEdit:hover { border-color: #303030; } '
    + '@mode light { :root { --both: #111111; --by-day: #222222; --day-blur: 7px; } } '
    + '@mode dark { :root { --both: #EEEEEE; --by-night: #DDDDDD; --night-blur: 9px; '
    + '--night-dim: 0.4; } }');
  FCtl.ThemeName := 'two-modes-754';
end;

{ Every token AName's text defines that is a colour in light and in dark, as declarations of a
  rule. ACount: how many of them the @mode blocks define. }
function ColourTokensOf(ACtl: TTyStyleController; const AName: string; out ACount: Integer): string;
const
  cNone = TTyColor($01020304);
var
  parser: TTyCssParser;
  sheet: TTyCssStylesheet;
  names: TStringList;
  i, k: Integer;
  mode: string;
begin
  Result := '';
  ACount := 0;
  names := TStringList.Create;
  parser := TTyCssParser.Create(tyControls.BuiltinThemes.TyBuiltinThemeCss(AName));
  try
    names.Sorted := True;
    names.Duplicates := dupIgnore;
    sheet := parser.Parse;
    try
      for i := 0 to sheet.RootVars.Count - 1 do names.Add(sheet.RootVars.Names[i]);
      for i := 0 to sheet.ModeBlocks.Count - 1 do
        with TTyCssModeBlock(sheet.ModeBlocks[i]) do
          for k := 0 to Vars.Count - 1 do names.AddObject(Vars.Names[k], TObject(1));
    finally
      sheet.Free;
    end;
    for mode in TStringArray.Create('light', 'dark') do
    begin
      ACtl.Mode := mode;
      for i := names.Count - 1 downto 0 do
        if ACtl.Model.ResolveColorToken('--' + names[i], cNone) = cNone then names.Delete(i);
    end;
    for i := 0 to names.Count - 1 do
    begin
      Result := Result + 'color: var(--' + names[i] + '); ';
      if names.Objects[i] <> nil then Inc(ACount);
    end;
  finally
    parser.Free;
    names.Free;
  end;
end;

{ --input-bg is the reported one: defined once in the skins, as a token of the mode. The order in
  which the three properties are set is the order of a form file, or the program's. A token the
  skin alone has can be named when the skin is there. }
procedure TOverrideModeTokenTest.EveryTokenOfEveryThemeInAnyOrder;
const
  { T the theme, O the override, M a mode; without M the theme's default one applies }
  cOrders: array[0..5] of string = ('TO', 'OT', 'MTO', 'TMO', 'OMT', 'MOT');
var
  name, order, mode, where, tokens, text: string;
  step: Char;
  n, ofModes: Integer;

  procedure CheckLook;
  begin
    AssertEquals(where + ', ' + FCtl.Mode,
      IntToHex(FCtl.Model.ResolveColorToken('--input-bg', 0), 8),
      IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).TextColor, 8));
  end;

begin
  ofModes := 0;
  for name in TyBuiltinThemeNames do
  begin
    FreeAndNil(FCtl);
    FCtl := TTyStyleController.Create(nil);
    FCtl.ThemeName := name;
    tokens := ColourTokensOf(FCtl, name, n);
    Inc(ofModes, n);
    text := 'TyEdit { ' + tokens + 'color: var(--input-bg); }';
    for order in cOrders do
      for mode in TStringArray.Create('light', 'dark') do
      begin
        where := name + ', ' + order;
        FreeAndNil(FCtl);
        FCtl := TTyStyleController.Create(nil);
        for step in order do
          case step of
            'T': FCtl.ThemeName := name;
            'O': if Pos('T', order) < Pos('O', order) then FCtl.StyleOverride := text
                 else FCtl.StyleOverride := 'TyEdit { color: var(--input-bg); }';
            'M': FCtl.Mode := mode;
          end;
        if Pos('M', order) > 0 then AssertEquals(where + ': the mode', mode, FCtl.Mode);
        CheckLook;
        if mode = 'light' then FCtl.Mode := 'dark' else FCtl.Mode := 'light';
        CheckLook;
      end;
  end;
  AssertTrue('the themes do have tokens in their modes', ofModes > 100);
end;

procedure TOverrideModeTokenTest.AThemeFileALoadedTextAndAPatchInCode;
const
  cText = 'TyEdit { background: var(--input-bg); }';

  procedure CheckLook(const AWhere: string);
  var
    mode: string;
  begin
    for mode in TStringArray.Create('light', 'dark') do
    begin
      FCtl.Mode := mode;
      AssertEquals(AWhere + ', ' + mode,
        IntToHex(FCtl.Model.ResolveColorToken('--input-bg', 0), 8),
        IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).Background.Color, 8));
    end;
  end;

var
  path: string;
begin
  path := ExtractFilePath(ParamStr(0)) + SetDirSeparators('../themes/builtin/win11.tycss');
  FCtl.ThemeFile := path;
  FCtl.StyleOverride := cText;
  CheckLook('a theme file, then the override');
  FCtl.LoadTheme(path);
  CheckLook('the file loaded again');
  FCtl.LoadThemeCss(tyControls.BuiltinThemes.TyBuiltinThemeCss('win10'));
  CheckLook('a text loaded under the override');
  FCtl.StyleOverride := '';
  FCtl.LoadThemeCssAdditive('TyEdit { background: var(--field); }');
  CheckLook('a patch in code');
end;

procedure TOverrideModeTokenTest.DensityAndAccent;
begin
  FCtl.ThemeName := 'win11';
  FCtl.SetAccent('#123456');
  FCtl.StyleOverride := 'TyEdit { background: var(--input-bg); border-color: var(--accent); }';
  AssertEquals('the accent', 'FF123456',
    IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).BorderColor, 8));
  FCtl.Density := tdModern;
  AssertEquals('the accent, modern', 'FF123456',
    IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).BorderColor, 8));
  AssertEquals('the well, modern', IntToHex(FCtl.Model.ResolveColorToken('--field', 0), 8),
    IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).Background.Color, 8));
  FCtl.ResetAccent;
  AssertEquals('the theme''s accent', IntToHex(FCtl.Model.ResolveColorToken('--accent', 0), 8),
    IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).BorderColor, 8));
end;

procedure TOverrideModeTokenTest.CheckRejected(const AWhere, AText, AToken: string);
begin
  FText := AText;
  try
    SetIt;
  except
    on E: Exception do
    begin
      AssertTrue(AWhere + ': the message names the token: ' + E.Message, Pos(AToken, E.Message) > 0);
      Exit;
    end;
  end;
  Fail(AWhere + ': nothing was reported');
end;

procedure TOverrideModeTokenTest.ATokenThatDoesNotExistIsReportedAtOnce;
var
  name, mode: string;
begin
  CheckRejected('no theme', 'TyEdit { color: var(--no-such-token); }', 'no-such-token');
  for name in TyBuiltinThemeNames do
    for mode in TStringArray.Create('', 'light', 'dark') do
    begin
      FreeAndNil(FCtl);
      FCtl := TTyStyleController.Create(nil);
      FCtl.ThemeName := name;
      if mode <> '' then FCtl.Mode := mode;
      CheckRejected(name + ' ' + mode, 'TyEdit { background: var(--input-bg); color: '
        + 'var(--no-such-token); }', 'no-such-token');
    end;
  { through another token, and a value that is none in either mode }
  FreeAndNil(FCtl);
  FCtl := TTyStyleController.Create(nil);
  LoadTwoModes;
  CheckRejected('by reference', ':root { --mine: var(--no-such-token); } '
    + 'TyEdit { color: var(--mine); }', 'no-such-token');
  CheckRejected('no colour', ':root { --mine: 12px 3px 4px; } TyEdit { color: var(--mine); }',
    '12px 3px 4px');
end;

procedure TOverrideModeTokenTest.ARejectedOverrideLeavesTheThemeUsable;
var
  ground: string;
begin
  FCtl.ThemeName := 'win11';
  FCtl.Mode := 'dark';
  ground := IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).Background.Color, 8);
  CheckRejected('win11', 'TyEdit { background: #FF0000; color: var(--no-such-token); }',
    'no-such-token');
  AssertEquals('the mode', 'dark', FCtl.Mode);
  AssertEquals('nothing of the override', ground,
    IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).Background.Color, 8));
  FCtl.StyleOverride := 'TyEdit { color: var(--accent); }';
  AssertEquals('the next one applies', IntToHex(FCtl.Model.ResolveColorToken('--accent', 0), 8),
    IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).TextColor, 8));
  AssertEquals('and nothing else changed', ground,
    IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).Background.Color, 8));
end;

{ Good in one mode is not good enough: only a token that another mode has may be missing. A name
  that no mode has, or a value that is none, would come up when the mode changes -- in every
  control the theme draws with that token. In either mode, and whichever is at hand. }
procedure TOverrideModeTokenTest.ABrokenValueInOneModeIsReportedAtOnce;
var
  good, bad, mode: string;

  procedure Check(const AWhere, AText, ANamed: string);
  begin
    FreeAndNil(FCtl);
    FCtl := TTyStyleController.Create(nil);
    FCtl.ThemeName := 'win11';
    FCtl.Mode := mode;
    CheckRejected(AWhere + ', broken in ' + bad + ', at hand ' + mode, AText, ANamed);
    { and the theme is whole in both modes }
    FCtl.Mode := 'light';
    FCtl.Model.ResolveStyle('TyPanel', '', []);
    FCtl.Mode := 'dark';
    FCtl.Model.ResolveStyle('TyPanel', '', []);
  end;

begin
  for mode in TStringArray.Create('light', 'dark') do
    for bad in TStringArray.Create('light', 'dark') do
    begin
      if bad = 'light' then good := 'dark' else good := 'light';
      Check('a name misspelt',
        '@mode ' + good + ' { :root { --mine: var(--accent); } } '
        + '@mode ' + bad + ' { :root { --mine: var(--accnt); } } TyEdit { background: var(--mine); }',
        'accnt');
      Check('a value that is no colour',
        '@mode ' + good + ' { :root { --mine: var(--accent); } } '
        + '@mode ' + bad + ' { :root { --mine: #F000; } } TyEdit { background: var(--mine); }',
        '#F000');
      Check('a token of the theme overwritten',
        '@mode ' + bad + ' { :root { --surface: var(--surfce-2); } } '
        + 'TyEdit { background: var(--surface); }', 'surfce-2');
      Check('a length that is none',
        '@mode ' + good + ' { :root { --mine: 3px; } } '
        + '@mode ' + bad + ' { :root { --mine: thick; } } TyEdit { border-width: var(--mine); }',
        'thick');
    end;
  { nor is a value hidden that a later patch breaks }
  FreeAndNil(FCtl);
  FCtl := TTyStyleController.Create(nil);
  LoadTwoModes;
  FCtl.LoadThemeCssAdditive('TyEdit { color: var(--both); }');
  FCtl.LoadThemeCssAdditive('@mode dark { :root { --both: #F000; } }');
  FCtl.Mode := 'dark';
  try
    FCtl.Model.ResolveStyle('TyEdit', '', []);
    good := 'nothing was reported';
  except
    on E: Exception do good := E.Message;
  end;
  AssertTrue('broken later: ' + good, Pos('#F000', good) > 0);
  { each mode has what the other lacks: it counts in neither }
  FreeAndNil(FCtl);
  FCtl := TTyStyleController.Create(nil);
  LoadTwoModes;
  CheckRejected('in neither', 'TyEdit { color: mix(var(--by-day), var(--by-night), 50%); }', 'by-');
end;

{ In the mode that does not have the token the declaration does not count, as one that does not
  evaluate in a control's own StyleOverride does not: the theme's own look stands. Raising there
  would raise in the paint after the mode has changed. }
procedure TOverrideModeTokenTest.ATokenOfOneModeCountsInThatModeOnly;
var
  s: TTyStyleSet;
  round: Integer;
begin
  LoadTwoModes;
  FCtl.StyleOverride := 'TyEdit { color: var(--by-night); background: var(--both); padding: 3px; }';
  for round := 1 to 2 do
  begin
    FCtl.Mode := 'light';
    s := FCtl.Model.ResolveStyle('TyEdit', '', []);
    AssertEquals('light: the theme''s ink', 'FF101010', IntToHex(s.TextColor, 8));
    AssertEquals('light: the rest of the rule', 'FF111111', IntToHex(s.Background.Color, 8));
    AssertEquals('light: after it too', 3, s.Padding.Left);
    FCtl.Mode := 'dark';
    s := FCtl.Model.ResolveStyle('TyEdit', '', []);
    AssertEquals('dark: the override''s ink', 'FFDDDDDD', IntToHex(s.TextColor, 8));
    AssertEquals('dark: the rest of the rule', 'FFEEEEEE', IntToHex(s.Background.Color, 8));
  end;
  { also when the mode at hand is the one without it }
  FCtl.Mode := 'dark';
  FCtl.StyleOverride := 'TyEdit { color: var(--by-day); }';
  AssertEquals('dark: the theme''s ink', 'FF101010',
    IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).TextColor, 8));
  FCtl.Mode := 'light';
  AssertEquals('light: the override''s ink', 'FF222222',
    IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).TextColor, 8));
end;

{ Every way a value can name a token: var() and the bare name, alone and inside a function, of a
  colour, a length, a list of lengths and a number. }
procedure TOverrideModeTokenTest.ATokenOfOneModeByEveryRoad;
const
  cDecls: array[0..8] of string = ('color: var(--by-night)', 'color: --by-night',
    'color: darken(--by-night, 4%)', 'color: mix(#000000, var(--by-night), 50%)',
    'border-width: var(--night-blur)', 'border-width: --night-blur',
    'padding: 2px var(--night-blur)', 'opacity: var(--night-dim)', 'opacity: --night-dim');
var
  decl, plain: string;

  function Look: string;
  var
    s: TTyStyleSet;
  begin
    s := FCtl.Model.ResolveStyle('TyEdit', '', []);
    Result := IntToHex(s.TextColor, 8) + ' ' + IntToStr(s.BorderWidth) + ' '
      + IntToStr(s.Padding.Left) + ' ' + IntToStr(Round(s.Opacity * 100));
  end;

begin
  LoadTwoModes;
  plain := Look;
  for decl in cDecls do
  begin
    FCtl.StyleOverride := 'TyEdit { ' + decl + '; }';
    FCtl.Mode := 'light';
    AssertEquals(decl + ', light: as if it were not there', plain, Look);
    FCtl.Mode := 'dark';
    AssertTrue(decl + ', dark: it counts', Look <> plain);
  end;
end;

procedure TOverrideModeTokenTest.AShorthandCountsAsAWholeOrNotAtAll;
var
  s: TTyStyleSet;
begin
  LoadTwoModes;
  FCtl.StyleOverride := 'TyEdit { border: 5px solid var(--by-night); }';
  FCtl.Mode := 'light';
  s := FCtl.Model.ResolveStyle('TyEdit', '', []);
  AssertEquals('light: the width', 1, s.BorderWidth);
  AssertEquals('light: the colour', 'FF202020', IntToHex(s.BorderColor, 8));
  FCtl.Mode := 'dark';
  s := FCtl.Model.ResolveStyle('TyEdit', '', []);
  AssertEquals('dark: the width', 5, s.BorderWidth);
  AssertEquals('dark: the colour', 'FFDDDDDD', IntToHex(s.BorderColor, 8));
end;

procedure TOverrideModeTokenTest.AStateRuleWithATokenOfOneMode;
var
  round: Integer;
begin
  LoadTwoModes;
  FCtl.StyleOverride := 'TyEdit:hover { color: var(--by-night); }';
  for round := 1 to 2 do
  begin
    FCtl.Mode := 'dark';
    AssertTrue('dark: the state gives the ink',
      FCtl.Model.StateGives('TyEdit', tysHover, tpTextColor));
    FCtl.Mode := 'light';
    AssertFalse('light: it does not', FCtl.Model.StateGives('TyEdit', tysHover, tpTextColor));
    AssertTrue('light: what the theme gives',
      FCtl.Model.StateGives('TyEdit', tysHover, tpBorderColor));
  end;
end;

procedure TOverrideModeTokenTest.AGlassBlurWithATokenOfOneMode;
begin
  LoadTwoModes;
  FCtl.StyleOverride := 'TyEdit { glass-blur: var(--night-blur); }';
  FCtl.Mode := 'dark';
  AssertEquals('dark', 9, FCtl.Model.MaxGlassBlur);
  FCtl.Mode := 'light';
  AssertEquals('light', 0, FCtl.Model.MaxGlassBlur);
end;

{ A key with a parent is put together from the properties each rule writes: one that does not
  evaluate writes none. }
procedure TOverrideModeTokenTest.ATokenOfOneModeOnARegisteredKey;
var
  round: Integer;
begin
  TyRegisterTypeKeyParent('My754Edit', 'TyEdit');
  try
    LoadTwoModes;
    FCtl.StyleOverride := 'My754Edit { border-color: var(--by-night); }';
    for round := 1 to 2 do
    begin
      FCtl.Mode := 'dark';
      AssertEquals('dark: its own', 'FFDDDDDD',
        IntToHex(FCtl.Model.ResolveStyle('My754Edit', '', []).BorderColor, 8));
      FCtl.Mode := 'light';
      AssertEquals('light: the parent''s', 'FF202020',
        IntToHex(FCtl.Model.ResolveStyle('My754Edit', '', []).BorderColor, 8));
      AssertEquals('light: hovered too', 'FF303030',
        IntToHex(FCtl.Model.ResolveStyle('My754Edit', '', [tysHover]).BorderColor, 8));
    end;
  finally
    TyUnregisterTypeKeyParent('My754Edit');
  end;
end;

procedure TOverrideModeTokenTest.APatchMayBringItsOwnModes;
begin
  { on a theme without modes }
  FCtl.LoadThemeCss('TyEdit { color: #101010; background: #FFFFFF; }');
  FCtl.LoadThemeCssAdditive('TyEdit { color: var(--mine); } @mode light { :root { --mine: #AA0000; } }'
    + ' @mode dark { :root { --mine: #00AA00; } }');
  FCtl.Mode := 'light';
  AssertEquals('light', 'FFAA0000', IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).TextColor, 8));
  FCtl.Mode := 'dark';
  AssertEquals('dark', 'FF00AA00', IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).TextColor, 8));
  { and beside those of the theme: its token is one of the theme's in the mode at hand }
  LoadTwoModes;
  FCtl.LoadThemeCssAdditive('TyEdit { color: var(--mine); } '
    + '@mode light { :root { --mine: var(--by-day); } } '
    + '@mode dark { :root { --mine: var(--by-night); } }');
  AssertEquals('dark, by reference', 'FFDDDDDD',
    IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).TextColor, 8));
  FCtl.Mode := 'light';
  AssertEquals('light, by reference', 'FF222222',
    IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).TextColor, 8));
  { with its modes come those of the base layer, which a theme without modes leaves out }
  TyRegisterAddOnCss('zz-754', '@mode light { :root { --zz-754: #0000AA; } }'
    + ' @mode dark { :root { --zz-754: #0000BB; } }');
  try
    FCtl.LoadThemeCss('TyEdit { color: #101010; }');
    FCtl.LoadThemeCssAdditive('TyEdit { color: var(--zz-754); } '
      + '@mode light { :root { --mine: 1px; } } @mode dark { :root { --mine: 2px; } }');
    AssertEquals('light, of an add-on', 'FF0000AA',
      IntToHex(FCtl.Model.ResolveStyle('TyEdit', '', []).TextColor, 8));
  finally
    TyUnregisterAddOnCss('zz-754');
  end;
end;

{ Only what a patch adds is skipped. A theme whose own rule lacks a token in one of its modes
  says so, as it did. }
procedure TOverrideModeTokenTest.AThemesOwnMissingTokenIsStillReported;
begin
  FCtl.LoadThemeCss('TyEdit { color: var(--by-day); } '
    + '@mode light { :root { --by-day: #222222; } } @mode dark { :root { --other: #111111; } }');
  FCtl.StyleOverride := '';
  FCtl.Mode := 'dark';
  try
    FCtl.Model.ResolveStyle('TyEdit', '', []);
  except
    on E: Exception do
    begin
      AssertTrue(E.Message, Pos('by-day', E.Message) > 0);
      Exit;
    end;
  end;
  Fail('nothing was reported');
end;

initialization
  RegisterTest(TControllerStyleOverrideTest);
  RegisterTest(TOverrideModeTokenTest);

end.
