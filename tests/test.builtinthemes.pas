unit test.builtinthemes;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, fpcunit, testregistry,
  tyControls.Types, tyControls.StyleModel, tyControls.Controller,
  tyControls.ThemeRegistry, tyControls.BuiltinThemes, tyControls.BuiltinThemeData;
type
  TThemeRegistryCssTest = class(TTestCase)
  published
    procedure TestRegisterResolveCss;
    procedure TestNamesMergeFileAndCss;
    procedure TestUnregisterCss;
  end;

  TBuiltinSyncTest = class(TTestCase)
  private
    function ThemePath(const AName: string): string;
    function NormalizeCss(const S: string): string;
  published
    procedure TestDualBaseMatchesAuto;
    procedure TestSystemMatchesSystem;
  end;

  TBuiltinThemesTest = class(TTestCase)
  published
    procedure TestNamesCountAndContents;
    procedure TestAllBuiltinsLoad;
    procedure TestAllBuiltinsDrawGapControls;
    procedure TestBuiltinNavigationAndDialogRulesAreExplicit;
    procedure TestEveryBuiltinCarriesTheEmbeddedEditVariant;
    procedure TestEveryThemeRingsAPageFrameWithNoActiveTab;
    procedure TestDraculaPalette;
    procedure TestNordPalette;
    procedure TestAccentButtonInkSurvivesHover;
    { #581: a selected ghost button (a tool bar's check button that is down, a speed button
      with Down, the selected segment of a ghost button group) does not look like an
      unselected one, in every built-in theme and mode. }
    procedure TestASelectedGhostButtonLooksSelectedInEveryTheme;
    { #611: a button with Down set (:selected) looks pressed in every theme, with or without a
      variant, not only as .ghost: the base layer, every built-in theme and the theme files,
      in both modes. }
    procedure TestAPressedButtonLooksPressedInEveryTheme;
    { #611: ... and a pressed ghost button (a tool button that is down) keeps the look it had:
      what the plain :selected rule sets and a theme's .ghost:selected never did is stated in
      the ghost rule. }
    procedure TestAPressedGhostButtonKeepsItsLook;
  end;

  { #792: office keeps one accent in both modes, and as the colour of text it is too dark on the
    dark canvas. Text and glyphs take it from --accent-ink. }
  TOfficeAccentInkTest = class(TTestCase)
  private
    FModel: TTyStyleModel;
    function InksThatAre(AColor: TTyColor): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure NothingIsWrittenInTheAccentInDarkMode;
    procedure TheInkReadsOnTheDarkCanvasWhateverTheAccent;
    procedure InLightModeTheInkIsTheAccent;
  end;

  { #750: a control that is disabled can be told from one that is not. }
  TThemeDisabledLookTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    { A theme that writes a rule for a key drops the base layer's rules for it, :disabled
      included: for every key the base layer has a :disabled of, every theme has to have one that
      shows. }
    procedure EveryThemeHasALookForWhateverTheBaseDims;
    procedure DisabledFieldsAndButtonsAsPainted;
    { The rules above are not all: a list draws its rows in a key of their own, a card its title.
      So the controls with text are painted, and it is the text that has to change. }
    procedure DisabledTextAsPainted;
    procedure UbuntusDisabledBoxesGoWithItsFields;
  end;

  TControllerThemeNameTest = class(TTestCase)
  published
    procedure TestThemeNameLoadsBuiltinCss;
    procedure TestModePersistsAcrossThemeSwitch;
    procedure TestLightSkinChromeBarsAreFlush;
    procedure TestChromeKeysKeepTheirBaseProperties;
    procedure TestTrackBarShowValueHasVisibleInk;
    procedure TestFieldWellsMatchTheSkinsOwnEdit;
    procedure TestOnTitleBarInkReadsOnTheBar;
    procedure TestAntDesignGhostIsAFlatTextButton;
    procedure TestAeroTabRampIsOneColdFamilyInBothModes;
  end;
implementation

uses
  Types, Math, Controls, Graphics, LMessages, BGRABitmap, BGRABitmapTypes,
  BGRABlend, tyControls.Css.Parser, tyControls.Css.Values, tyControls.Base, tyControls.Edit, tyControls.ComboBox,
  tyControls.CheckBox, tyControls.Button, tyControls.ProgressBar, Forms, LCLType, tyControls.ListBox,
  tyControls.CheckListBox, tyControls.ValueListEditor, tyControls.RibbonGallery, tyControls.TreeView,
  tyControls.ListView, tyControls.ListView.Layout, tyControls.Memo, tyControls.Calendar,
  tyControls.PageControl, tyControls.Card, tyControls.LinkLabel,
  tyControls.HtmlLabel, tyControls.TyLabel, tyControls.ButtonGroup, tyControls.ListGroupPanel,
  tyControls.Panel, tyControls.StatusBar, tyControls.HeaderControl,
  tyControls.AdvancedListBox, tyControls.DateTimePicker, tyControls.SpinEdit, Menus,
  tyControls.TabSet, tyControls.Menu, tyControls.Ribbon, tyControls.RibbonBackstage;

function ThemesPath(const AName: string): string;
begin
  Result := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'themes' + PathDelim + AName;
end;

procedure TThemeRegistryCssTest.TestRegisterResolveCss;
var css: string;
begin
  TyUnregisterTheme('__t_css');
  AssertFalse('not registered yet', TyResolveThemeCss('__t_css', css));
  TyRegisterThemeCss('__t_css', 'TyButton { background:#010203; }');
  AssertTrue('resolves after register', TyResolveThemeCss('__T_CSS', css)); // case-insensitive
  AssertTrue('css round-trips', Pos('#010203', css) > 0);
  AssertTrue('registered flag', TyThemeRegistered('__t_css'));
  TyUnregisterTheme('__t_css');
end;

procedure TThemeRegistryCssTest.TestNamesMergeFileAndCss;
var names: TStringArray; i: Integer; sawFile, sawCss: Boolean;
begin
  TyRegisterThemeFile('__t_file', 'x.tycss');
  TyRegisterThemeCss('__t_css2', 'TyButton{background:#000000;}');
  names := TyThemeNames;
  sawFile := False; sawCss := False;
  for i := 0 to High(names) do
  begin
    if SameText(names[i], '__t_file') then sawFile := True;
    if SameText(names[i], '__t_css2') then sawCss := True;
  end;
  AssertTrue('file source name listed', sawFile);
  AssertTrue('css source name listed', sawCss);
  TyUnregisterTheme('__t_file'); TyUnregisterTheme('__t_css2');
end;

procedure TThemeRegistryCssTest.TestUnregisterCss;
var css: string;
begin
  TyRegisterThemeCss('__t_css3', 'TyButton{background:#000000;}');
  TyUnregisterTheme('__t_css3');
  AssertFalse('gone after unregister', TyResolveThemeCss('__t_css3', css));
  AssertFalse('not registered', TyThemeRegistered('__t_css3'));
end;

function TBuiltinSyncTest.ThemePath(const AName: string): string;
begin
  Result := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'themes' + PathDelim + AName;
end;

function TBuiltinSyncTest.NormalizeCss(const S: string): string;
var sl: TStringList; i: Integer;
begin
  sl := TStringList.Create;
  try
    sl.Text := S;
    for i := 0 to sl.Count - 1 do sl[i] := TrimRight(sl[i]);
    Result := Trim(sl.Text);
  finally sl.Free; end;
end;

procedure TBuiltinSyncTest.TestDualBaseMatchesAuto;
var f: TStringList;
begin
  f := TStringList.Create;
  try
    f.LoadFromFile(ThemePath('auto.tycss'));
    AssertEquals('dual base == auto.tycss', NormalizeCss(f.Text), NormalizeCss(TyBuiltinDualBaseCss));
  finally f.Free; end;
end;

procedure TBuiltinSyncTest.TestSystemMatchesSystem;
var f: TStringList;
begin
  f := TStringList.Create;
  try
    f.LoadFromFile(ThemePath('system.tycss'));
    AssertEquals('system css == system.tycss', NormalizeCss(f.Text), NormalizeCss(TyBuiltinSystemCss));
  finally f.Free; end;
end;

procedure TBuiltinThemesTest.TestNamesCountAndContents;
var n: TStringArray; i: Integer; sawDefault, sawSystem, sawOffice: Boolean;
begin
  // The compiled-in pack = the 'default'+'system' pair PLUS every structural skin (office/xp/…),
  // so an app ships them all with no themes/ folder. (The curated palettes stay as files.)
  n := TyBuiltinThemeNames;
  AssertEquals('compiled-in themes = default + system + all skins',
    2 + Length(TyBuiltinSkinNames), Length(n));
  sawDefault := False; sawSystem := False; sawOffice := False;
  for i := 0 to High(n) do
  begin
    if n[i] = 'default' then sawDefault := True;
    if n[i] = 'system'  then sawSystem := True;
    if n[i] = 'office'  then sawOffice := True;
  end;
  AssertTrue('has default', sawDefault);
  AssertTrue('has system', sawSystem);
  AssertTrue('has a structural skin (office)', sawOffice);
end;

procedure TBuiltinThemesTest.TestAllBuiltinsLoad;
var n: TStringArray; i: Integer; m: TTyStyleModel; s: TTyStyleSet;
begin
  n := TyBuiltinThemeNames;
  for i := 0 to High(n) do
  begin
    m := TTyStyleModel.Create;
    try
      m.LoadFromCss(TyBuiltinThemeCss(n[i]));
      m.SetMode('light');
      s := m.ResolveStyle('TyButton', '', []);
      AssertTrue(n[i] + ' light has bg', tpBackground in s.Present);
      m.SetMode('dark');
      s := m.ResolveStyle('TyButton', '', []);
      AssertTrue(n[i] + ' dark has bg', tpBackground in s.Present);
    finally m.Free; end;
  end;
end;

{ Inspect the selected theme on its own. ResolveStyle and Metric can both
  return values from the base layer when a skin omits a rule or token. }
procedure TBuiltinThemesTest.TestBuiltinNavigationAndDialogRulesAreExplicit;
const
  Keys: array[0..14] of string = (
    'TyListGroupPanel', 'TyListGroupHeader', 'TyListGroupItem', 'TyListGroupSeparator',
    'TyToolSeparator', 'TyPageControl', 'TyTabSheet', 'TyTabSet', 'TyTab', 'TyTabClose',
    'TyPopover', 'TyPopoverTitle', 'TyForm', 'TyTitleBar', 'TyCaptionButton');
  Metrics: array[0..15] of string = (
    'listgroup-header-height', 'listgroup-item-height', 'listgroup-item-indent',
    'listgroup-item-inset', 'listgroup-separator-height', 'listgroup-chevron-size',
    'listgroup-icon-size', 'listgroup-icon-gap', 'about-width', 'about-title-size',
    'about-icon-size',
    'popover-arrow-size', 'popover-offset', 'popover-title-gap',
    'pad-group-header', 'tool-rule-alpha');
var
  Names: TStringArray;
  Parser: TTyCssParser;
  Sheet: TTyCssStylesheet;
  I, J: Integer;

  function HasRule(const Key, Variant: string; State: TTyState): Boolean;
  var
    R: Integer;
    Rule: TTyCssRule;
    Sel: TTyCssSelector;
  begin
    for R := 0 to Sheet.Rules.Count - 1 do
    begin
      Rule := TTyCssRule(Sheet.Rules[R]);
      if Length(Rule.Declarations) = 0 then Continue;
      for Sel in Rule.Selectors do
        if (Sel.TypeName = Key) and (Sel.Variant = Variant)
          and ((not Sel.HasState and (State = tysNormal))
            or (Sel.HasState and (Sel.State = State))) then Exit(True);
    end;
    Result := False;
  end;

begin
  Names := TyBuiltinThemeNames;
  for I := 0 to High(Names) do
  begin
    Parser := TTyCssParser.Create(TyBuiltinThemeCss(Names[I]));
    try
      Sheet := Parser.Parse;
      try
        for J := 0 to High(Keys) do
          AssertTrue(Names[I] + ' ' + Keys[J], HasRule(Keys[J], '', tysNormal));
        AssertTrue(Names[I] + ' TyListGroupHeader:selected', HasRule('TyListGroupHeader', '', tysSelected));
        AssertTrue(Names[I] + ' TyListGroupHeader:disabled', HasRule('TyListGroupHeader', '', tysDisabled));
        AssertTrue(Names[I] + ' TyListGroupItem:active', HasRule('TyListGroupItem', '', tysActive));
        AssertTrue(Names[I] + ' TyListGroupItem:disabled', HasRule('TyListGroupItem', '', tysDisabled));
        AssertTrue(Names[I] + ' TyTab:focus', HasRule('TyTab', '', tysFocused));
        { #332: the About dialog is one page as tall as its content, and its rows are its own
          controls: the two heights and the link buttons' rule are gone; its icon is 64 and its
          width 420 in every skin. }
        AssertFalse(Names[I] + ' TyButton.about-link is gone', HasRule('TyButton', 'about-link', tysNormal));
        AssertEquals(Names[I] + ' --about-overview-height is gone', '',
          Sheet.RootVars.Values['about-overview-height']);
        AssertEquals(Names[I] + ' --about-details-height is gone', '',
          Sheet.RootVars.Values['about-details-height']);
        AssertEquals(Names[I] + ' --about-icon-size', '64px', Trim(Sheet.RootVars.Values['about-icon-size']));
        AssertEquals(Names[I] + ' --about-width', '420px', Trim(Sheet.RootVars.Values['about-width']));
        for J := 0 to High(Metrics) do
          AssertTrue(Names[I] + ' --' + Metrics[J], Sheet.RootVars.Values[Metrics[J]] <> '');
      finally Sheet.Free; end;
    finally Parser.Free; end;
  end;
end;

{ A control whose typeKey no theme defines renders NOTHING: every one of these bails out of its paint
  when the resolved style has no background (as TTyButton.DrawBadge does). That is not a loud
  failure, it is an invisible control — which is exactly how TyCard/TyTag shipped unnoticed with ZERO
  coverage across all 20 themes. This guard is the missing alarm: every compiled-in theme must leave
  every one of the 14 Ant Design-gap controls drawable in BOTH modes.
  Only the SURFACE key of each control is required. The secondary keys (TyCardHeader/TyCardActions/
  TyTagClose/TyAlertClose/TyPaginationItem/TyStepsConnector/TyCascaderItem/...) are documented as
  optional and degrade gracefully (no background => no band/chip; no colour => the parent's ink), so
  demanding a background of them would enforce a look the contract deliberately leaves to the skin.
  NOTE it can only fail when the BASE layer and the skin BOTH lack the key — the compiled-in base
  (generated from themes/light.tycss) backs every theme, so asserting "each skin defines X" through
  ResolveStyle would be fake-green. What this really guards is the original bug: a key defined
  nowhere at all. }
procedure TBuiltinThemesTest.TestAllBuiltinsDrawGapControls;
const
  // Only the SURFACE keys of each control — the ones whose absence means "paints nothing".
  cKeys: array[0..12] of string = (
    'TyCard', 'TyTag', 'TyBadge',                                    // batch 1, first group
    'TyAlert', 'TyNotification', 'TyEmpty', 'TySegmented',           // batch 1, second group
    'TyPagination', 'TySteps', 'TyBreadcrumb',                       // batch 2
    'TyTransfer', 'TyCascader', 'TyPopover');                        // batch 3
    // NOT TTyTreeSelect: it has no key of its own by design — GetStyleTypeKey returns
    // 'TyComboBox' (it IS a combo field), so demanding a 'TyTreeSelect' background here
    // would only force every theme to carry a rule nothing ever resolves.

  procedure CheckMode(m: TTyStyleModel; const AName, AMode: string);
  var k: Integer; s: TTyStyleSet;
  begin
    m.SetMode(AMode);
    for k := 0 to High(cKeys) do
    begin
      s := m.ResolveStyle(cKeys[k], '', []);
      AssertTrue(Format('%s (%s): %s has no background -> the control would paint nothing',
        [AName, AMode, cKeys[k]]), tpBackground in s.Present);
    end;
  end;

var n: TStringArray; i: Integer; m: TTyStyleModel;
begin
  n := TyBuiltinThemeNames;
  for i := 0 to High(n) do
  begin
    m := TTyStyleModel.Create;
    try
      m.LoadFromCss(TyBuiltinThemeCss(n[i]));
      CheckMode(m, n[i], 'light');
      CheckMode(m, n[i], 'dark');
    finally m.Free; end;
  end;
end;

procedure TBuiltinThemesTest.TestEveryBuiltinCarriesTheEmbeddedEditVariant;
{ A VARIANT does not survive a skin's base rule. Writing ANY TyEdit rule suppresses the whole
  built-in rule set for that typeKey -- variants included -- so TyEdit.embedded, defined once in
  light.tycss, reached exactly ONE of the seventeen built-in themes (classic, and only because
  its plain TyEdit happens to have border-width 0 anyway). The editable combo box went on drawing
  its second frame under every other theme, and the headless suite was perfectly green, because
  nothing resolved the variant.

  So this asserts the property that actually matters: under EVERY built-in theme, an embedded
  edit has no frame. It is also the guard for the next skin someone adds -- copy a skin, forget
  these three lines, and this goes red instead of the defect coming back six months later. }
var
  n: TStringArray;
  i, md: Integer;
  m: TTyStyleModel;
  base, emb: TTyStyleSet;
  bad: string;
begin
  n := TyBuiltinThemeNames;
  bad := '';
  for i := 0 to High(n) do
  begin
    m := TTyStyleModel.Create;
    try
      m.LoadFromCss(TyBuiltinThemeCss(n[i]));
      { A dual-mode theme leaves its @mode-only vars undefined until a mode is seeded, and
        resolving without one RAISES rather than returning a default -- see the sibling
        TestAllBuiltinsDrawGapControls, which walks both modes for the same reason. }
      for md := 0 to 1 do
      begin
        if md = 0 then m.SetMode('light') else m.SetMode('dark');
        base := m.ResolveStyle('TyEdit', '', []);
        emb  := m.ResolveStyle('TyEdit', 'embedded', []);
        if emb.BorderWidth <> 0 then
          bad := bad + LineEnding + '  ' + n[i] + ' (' + BoolToStr(md = 0, 'light', 'dark') +
                 '): TyEdit.embedded border-width = ' + IntToStr(emb.BorderWidth) +
                 ' (plain TyEdit is ' + IntToStr(base.BorderWidth) + ')';
      end;
    finally m.Free; end;
  end;
  AssertEquals('themes whose embedded edit still draws a frame, so an editable combo box shows' +
    ' two:' + bad, '', bad);
end;

{ #324. A page control shows its focus on the active tab (TyTab:focus); when no visible active
  tab can carry it, the page frame resolves with the 'no-active-tab' class, and every theme the
  library ships rings it there in the colour its own tab marks focus with. A skin that writes a
  TyPageControl rule drops the base layer's rules for the key, variants and all
  (variant-dies-under-skin-base-rule), so each one has to carry the rule itself -- a skin
  copied without it goes red here instead of shipping a focus nobody can see. The plain frame
  stays unringed, focused or not: the tab is where the focus goes while it is on show. }
procedure TBuiltinThemesTest.TestEveryThemeRingsAPageFrameWithNoActiveTab;
const
  cFiles: array[0..3] of string = ('light.tycss', 'dark.tycss', 'green.tycss',
    '..' + PathDelim + 'examples' + PathDelim + 'theming' + PathDelim + 'green.tycss');
var
  n: TStringArray;
  i, md: Integer;
  m: TTyStyleModel;
  bad: string;

  function Ringed(const S: TTyStyleSet): Boolean;
  begin
    Result := (tpOutline in S.Present) and (S.OutlineWidth > 0) and (TyAlphaOf(S.OutlineColor) > 0);
  end;

  procedure Check(const AName: string);
  var
    plain, frame, idle, tab: TTyStyleSet;
  begin
    plain := m.ResolveStyle('TyPageControl', '', [tysFocused]);
    frame := m.ResolveStyle('TyPageControl', 'no-active-tab', [tysFocused]);
    idle  := m.ResolveStyle('TyPageControl', 'no-active-tab', [tysNormal]);
    tab   := m.ResolveStyle('TyTab', '', [tysActive, tysFocused]);
    if not Ringed(frame) then
      bad := bad + LineEnding + '  ' + AName + ': no focus ring on a frame with no active tab'
    else if frame.OutlineColor <> tab.BorderColor then
      bad := bad + LineEnding + '  ' + AName + Format(': ring %.8x, the tab marks focus with %.8x',
        [frame.OutlineColor, tab.BorderColor]);
    if Ringed(plain) then
      bad := bad + LineEnding + '  ' + AName + ': the frame is ringed while a tab can carry the focus';
    if Ringed(idle) then
      bad := bad + LineEnding + '  ' + AName + ': the frame is ringed without the focus';
  end;

begin
  n := TyBuiltinThemeNames;
  bad := '';
  for i := 0 to High(n) do
  begin
    m := TTyStyleModel.Create;
    try
      m.LoadFromCss(TyBuiltinThemeCss(n[i]));
      for md := 0 to 1 do
      begin
        if md = 0 then m.SetMode('light') else m.SetMode('dark');
        Check(n[i] + BoolToStr(md = 0, ' (light)', ' (dark)'));
      end;
    finally m.Free; end;
  end;
  for i := 0 to High(cFiles) do
  begin
    m := TTyStyleModel.Create;
    try
      m.LoadFromFile(ThemesPath(cFiles[i]));
      for md := 0 to 1 do
      begin
        if md = 0 then m.SetMode('light') else m.SetMode('dark');
        Check(cFiles[i] + BoolToStr(md = 0, ' (light)', ' (dark)'));
      end;
    finally m.Free; end;
  end;
  AssertEquals('themes that leave a focused page control with no active tab unmarked:' + bad,
    '', bad);
end;

procedure TBuiltinThemesTest.TestDraculaPalette;
var m: TTyStyleModel; s: TTyStyleSet;
begin
  m := TTyStyleModel.Create;
  try
    m.LoadFromFile(ThemesPath('palettes' + PathDelim + 'dracula.tycss'));   // curated palettes archived in themes/palettes/
    m.SetMode('light');
    s := m.ResolveStyle('TyButton', 'primary', []);   // primary bg = var(--accent)
    AssertEquals('dracula light accent R', $64, TyRedOf(s.Background.Color));
    AssertEquals('dracula light accent G', $4A, TyGreenOf(s.Background.Color));
    AssertEquals('dracula light accent B', $C9, TyBlueOf(s.Background.Color));
    m.SetMode('dark');
    s := m.ResolveStyle('TyButton', 'primary', []);
    AssertEquals('dracula dark accent R', $BD, TyRedOf(s.Background.Color));
    AssertEquals('dracula dark surface R', $28,
      TyRedOf(m.ResolveStyle('TyButton', '', []).Background.Color));
  finally m.Free; end;
end;

procedure TBuiltinThemesTest.TestNordPalette;
var m: TTyStyleModel; s: TTyStyleSet;
begin
  m := TTyStyleModel.Create;
  try
    m.LoadFromFile(ThemesPath('palettes' + PathDelim + 'nord.tycss'));
    m.SetMode('dark');
    s := m.ResolveStyle('TyButton', '', []);
    AssertEquals('nord dark surface R', $2E, TyRedOf(s.Background.Color));
    m.SetMode('light');
    s := m.ResolveStyle('TyButton', '', []);
    AssertEquals('nord light surface R', $EC, TyRedOf(s.Background.Color));
  finally m.Free; end;
end;

{ Real-machine / Antek bug: the ribbon "File" app-menu (TTyRibbonAppMenu, StyleClass 'primary')
  turned its caption BLACK on hover under office. Root cause is a resolver-layering gotcha, not a
  one-off typo: ResolveLayer applies base -> .variant -> :state -> .variant:state, each overwriting
  only the props it sets. A `.primary` sets color: on(accent); the plain `:hover` then sets
  color: var(--ink); and if `.primary:hover` sets background but OMITS color, the accent chip keeps
  the --ink text -> near-black on the accent fill in @mode light (it hides in dark, where --ink is
  white). So EVERY skin whose .primary:hover/:active omits color is a latent instance. This guards
  the invariant across all compiled-in themes, both modes: an accent (primary) button keeps its
  resting ink through :hover and :active -- only the background may move. }
procedure TBuiltinThemesTest.TestAccentButtonInkSurvivesHover;
var
  n: TStringArray;
  i: Integer;
  m: TTyStyleModel;
  bad: TStringList;

  function InkStr(const AStyle: TTyStyleSet): string;
  begin
    Result := Format('%d,%d,%d', [TyRedOf(AStyle.TextColor), TyGreenOf(AStyle.TextColor), TyBlueOf(AStyle.TextColor)]);
  end;

  procedure SameInk(const AName, AMode, AState: string; const ARest, AOther: TTyStyleSet);
  begin
    if (TyRedOf(ARest.TextColor)   <> TyRedOf(AOther.TextColor))
    or (TyGreenOf(ARest.TextColor) <> TyGreenOf(AOther.TextColor))
    or (TyBlueOf(ARest.TextColor)  <> TyBlueOf(AOther.TextColor)) then
      bad.Add(Format('  %s/%s primary:%s ink %s != rest %s', [AName, AMode, AState, InkStr(AOther), InkStr(ARest)]));
  end;

  procedure CheckMode(const AName, AMode: string);
  var rest, hov, act: TTyStyleSet;
  begin
    m.SetMode(AMode);
    rest := m.ResolveStyle('TyButton', 'primary', []);
    hov  := m.ResolveStyle('TyButton', 'primary', [tysHover]);
    act  := m.ResolveStyle('TyButton', 'primary', [tysActive]);
    SameInk(AName, AMode, 'hover', rest, hov);
    SameInk(AName, AMode, 'active', rest, act);
  end;

begin
  bad := TStringList.Create;
  try
    n := TyBuiltinThemeNames;
    for i := 0 to High(n) do
    begin
      m := TTyStyleModel.Create;
      try
        m.LoadFromCss(TyBuiltinThemeCss(n[i]));
        CheckMode(n[i], 'light');
        CheckMode(n[i], 'dark');
      finally m.Free; end;
    end;
    // One assert reports EVERY offender at once (a .primary:hover/:active that sets background
    // but omits color, letting the plain :state --ink bleed onto the accent chip).
    AssertEquals('accent (primary) buttons whose ink flips on hover/active -> unreadable dark-on-accent:'
      + LineEnding + bad.Text, 0, bad.Count);
  finally bad.Free; end;
end;

procedure TBuiltinThemesTest.TestASelectedGhostButtonLooksSelectedInEveryTheme;
const
  CKeys: array[0..4] of string = ('TyButton', 'TySpeedButton', 'TyGlyphContainerButton',
    'TyRibbonAppMenu', 'TyButtonGroup');
  CModes: array[0..1] of string = ('light', 'dark');
  { Below this a fill or a line is not seen. }
  CSeen = 8;
var
  n: TStringArray;
  i, mode, k: Integer;
  m: TTyStyleModel;
  rest, sel: TTyStyleSet;
  fill, line, bevel: Boolean;
  bad: TStringList;

  function FillAlpha(const S: TTyStyleSet): Integer;
  begin
    case S.Background.Kind of
      tfkNone: Result := 0;
      tfkSolid: Result := TyAlphaOf(S.Background.Color);
    else
      Result := 255;
    end;
  end;

  function LineAlpha(const S: TTyStyleSet): Integer;
  begin
    if S.BorderWidth <= 0 then Exit(0);
    Result := TyAlphaOf(S.BorderColor);
  end;

begin
  bad := TStringList.Create;
  try
    n := TyBuiltinThemeNames;
    for i := 0 to High(n) do
    begin
      m := TTyStyleModel.Create;
      try
        m.LoadFromCss(TyBuiltinThemeCss(n[i]));
        for mode := 0 to 1 do
        begin
          m.SetMode(CModes[mode]);
          for k := 0 to High(CKeys) do
          begin
            rest := m.ResolveStyle(CKeys[k], 'ghost', []);
            sel := m.ResolveStyle(CKeys[k], 'ghost', [tysSelected]);
            { A fill, a line or a bevel the rest style does not have. Ink alone does not
              count: a checked tool button is told from its neighbours by its face, not by a
              shade of its text. }
            fill := (FillAlpha(sel) > CSeen) and ((FillAlpha(rest) <= CSeen)
              or (sel.Background.Kind <> rest.Background.Kind)
              or (sel.Background.Color <> rest.Background.Color));
            line := (LineAlpha(sel) > CSeen) and ((LineAlpha(rest) <= CSeen)
              or (sel.BorderColor <> rest.BorderColor));
            bevel := sel.RenderStyle <> rest.RenderStyle;
            if not (fill or line or bevel) then
              bad.Add(Format('  %s/%s %s.ghost: selected shows nothing (fill alpha %d, line alpha %d)',
                [n[i], CModes[mode], CKeys[k], FillAlpha(sel), LineAlpha(sel)]));
          end;
        end;
      finally
        m.Free;
      end;
    end;
    AssertEquals('ghost buttons whose Down does not show:' + LineEnding + bad.Text, 0, bad.Count);
  finally
    bad.Free;
  end;
end;

procedure TBuiltinThemesTest.TestAPressedButtonLooksPressedInEveryTheme;
const
  { The controls that have Down, and the button group, whose selected segment takes the same
    state. }
  CKeys: array[0..4] of string = ('TyButton', 'TySpeedButton', 'TyGlyphContainerButton',
    'TyRibbonAppMenu', 'TyButtonGroup');
  CCls: array[0..2] of string = ('', 'primary', 'danger');
  CFiles: array[0..2] of string = ('light', 'dark', 'green');
var
  bad: TStringList;

  { What a button is painted from: fill, ink, border, shadow, the 3-D preset. }
  function Look(const S: TTyStyleSet): string;
  begin
    Result := IntToStr(Ord(S.Background.Kind));
    case S.Background.Kind of
      tfkSolid: Result := Result + '/' + IntToHex(Cardinal(S.Background.Color), 8);
      tfkLinearGradient: Result := Result + '/' + IntToHex(Cardinal(S.Background.GradFrom), 8) +
        '>' + IntToHex(Cardinal(S.Background.GradTo), 8);
    end;
    Result := Result + ' ink=' + IntToHex(Cardinal(S.TextColor), 8) +
      ' border=' + IntToHex(Cardinal(S.BorderColor), 8) + '/' + IntToStr(S.BorderWidth) +
      ' shadow=' + IntToHex(Cardinal(S.ShadowColor), 8) + '/' + IntToStr(S.ShadowBlur) + '/' +
        IntToStr(S.ShadowOffset.X) + ',' + IntToStr(S.ShadowOffset.Y) +
      ' render=' + IntToStr(Ord(S.RenderStyle));
  end;

  { The largest step between two colours on any channel; a colour that fades in or out counts
    for half of its alpha. }
  function Step(A, B: TTyColor): Integer;
  begin
    Result := Abs(TyRedOf(A) - TyRedOf(B));
    if Abs(TyGreenOf(A) - TyGreenOf(B)) > Result then Result := Abs(TyGreenOf(A) - TyGreenOf(B));
    if Abs(TyBlueOf(A) - TyBlueOf(B)) > Result then Result := Abs(TyBlueOf(A) - TyBlueOf(B));
    Inc(Result, Abs(TyAlphaOf(A) - TyAlphaOf(B)) div 2);
  end;

  { How far apart two looks are to the eye: the largest step in the fill, the border (where
    one is drawn) or the ink; a 3-D preset that changes is as far as it gets. }
  function Apart(const A, B: TTyStyleSet): Integer;
  var
    d: Integer;
  begin
    if A.RenderStyle <> B.RenderStyle then Exit(255);
    if (A.Background.Kind = tfkLinearGradient) or (B.Background.Kind = tfkLinearGradient) then
    begin
      if A.Background.Kind <> B.Background.Kind then Exit(255);
      Result := Step(A.Background.GradFrom, B.Background.GradFrom);
      d := Step(A.Background.GradTo, B.Background.GradTo);
      if d > Result then Result := d;
    end
    else
      Result := Step(A.Background.Color, B.Background.Color);
    if (A.BorderWidth > 0) or (B.BorderWidth > 0) then
    begin
      d := Step(A.BorderColor, B.BorderColor);
      if d > Result then Result := d;
    end;
    d := Step(A.TextColor, B.TextColor);
    if d > Result then Result := d;
  end;

  { AAlways: in this theme the pressed look also has to show while the pointer is over the
    button and while it has the focus -- :hover and :focus are applied over :selected, and
    there is no selector for both at once. }
  procedure Check(m: TTyStyleModel; const AWhere: string; AAlways: Boolean);
  const
    { A press is over in a moment and may be faint; Down stays, and has to be seen at a glance:
      the default dark theme's pressed fill is 2 steps of 255 from its resting one. }
    CSeen = 20;
  var
    k, c, far: Integer;
    rest, sel, act: string;
  begin
    for k := 0 to High(CKeys) do
      for c := 0 to High(CCls) do
      begin
        rest := Look(m.ResolveStyle(CKeys[k], CCls[c], []));
        sel := Look(m.ResolveStyle(CKeys[k], CCls[c], [tysSelected]));
        act := Look(m.ResolveStyle(CKeys[k], CCls[c], [tysActive]));
        if sel = rest then
          bad.Add(Format('  %s %s.%s: pressed looks as unpressed (%s)', [AWhere, CKeys[k],
            CCls[c], sel]));
        if CCls[c] = '' then
        begin
          far := Apart(m.ResolveStyle(CKeys[k], '', []), m.ResolveStyle(CKeys[k], '', [tysSelected]));
          if far < CSeen then
            bad.Add(Format('  %s %s: pressed is only %d steps of 255 from unpressed',
              [AWhere, CKeys[k], far]));
        end;
        if (CCls[c] = '') and AAlways then
        begin
          far := Apart(m.ResolveStyle(CKeys[k], '', [tysHover]),
            m.ResolveStyle(CKeys[k], '', [tysSelected, tysHover]));
          if far < CSeen then
            bad.Add(Format('  %s %s: under the pointer, pressed is only %d steps from unpressed',
              [AWhere, CKeys[k], far]));
          far := Apart(m.ResolveStyle(CKeys[k], '', [tysFocused]),
            m.ResolveStyle(CKeys[k], '', [tysSelected, tysFocused]));
          if far < CSeen then
            bad.Add(Format('  %s %s: with the focus, pressed is only %d steps from unpressed',
              [AWhere, CKeys[k], far]));
        end;
        { A variant keeps its own pressed look: the plain :selected rule alone would put the
          plain button's fill under the variant's ink. Only where the theme has the variant:
          one it does not style is the plain button. }
        if (CCls[c] <> '') and (rest <> Look(m.ResolveStyle(CKeys[k], '', []))) and (sel <> act) then
          bad.Add(Format('  %s %s.%s: pressed (%s) is not the variant''s own pressed look (%s)',
            [AWhere, CKeys[k], CCls[c], sel, act]));
      end;
  end;

  procedure BothModes(m: TTyStyleModel; const AWhere: string; AAlways: Boolean);
  begin
    m.SetMode('light');
    Check(m, AWhere + '/light', AAlways);
    m.SetMode('dark');
    Check(m, AWhere + '/dark', AAlways);
  end;

  { The default theme and the ones built on it, and fluent. }
  function ShowsAlways(const AName: string): Boolean;
  begin
    Result := (AName = 'default') or (AName = 'system') or (AName = 'showcase') or (AName = 'fluent');
  end;

var
  n: TStringArray;
  i: Integer;
  m: TTyStyleModel;
begin
  bad := TStringList.Create;
  try
    m := TTyStyleModel.Create;
    try
      Check(m, 'the base layer', True);
    finally
      m.Free;
    end;
    n := TyBuiltinThemeNames;
    for i := 0 to High(n) do
    begin
      m := TTyStyleModel.Create;
      try
        m.LoadFromCss(TyBuiltinThemeCss(n[i]));
        BothModes(m, n[i], ShowsAlways(n[i]));
      finally
        m.Free;
      end;
    end;
    for i := 0 to High(CFiles) do
    begin
      m := TTyStyleModel.Create;
      try
        m.LoadFromFile(ThemesPath(CFiles[i] + '.tycss'));
        BothModes(m, CFiles[i] + '.tycss', True);
      finally
        m.Free;
      end;
    end;
    AssertEquals('buttons whose Down does not show:' + LineEnding + bad.Text, 0, bad.Count);
  finally
    bad.Free;
  end;
end;

procedure TBuiltinThemesTest.TestAPressedGhostButtonKeepsItsLook;
const
  { The themes whose plain :selected rule sets the accent ink. }
  COwnInk: array[0..2] of string = ('default', 'system', 'showcase');
  { The themes whose .ghost:selected rule says nothing about the border: the plain rule's
    must not show through. }
  CKeepBorder: array[0..10] of string = ('adwaita', 'antdesign', 'breeze', 'classic', 'fluent',
    'macos', 'material3', 'office', 'ubuntu', 'win10', 'win11');
  { ... and the ones whose rule says nothing about the ink. }
  CKeepInk: array[0..7] of string = ('default', 'system', 'showcase', 'aero', 'xp', 'adwaita',
    'classic', 'macos');
  CModes: array[0..1] of string = ('light', 'dark');
var
  m: TTyStyleModel;
  n: TStringArray;
  i, mode: Integer;
  rest, sel: TTyStyleSet;
  who: string;

  function Border(const S: TTyStyleSet): string;
  begin
    { A line nobody sees is no line, whatever colour it has. }
    if (S.BorderWidth <= 0) or (TyAlphaOf(S.BorderColor) = 0) then Exit('none');
    Result := IntToHex(Cardinal(S.BorderColor), 8) + '/' + IntToStr(S.BorderWidth);
  end;

  function Shadow(const S: TTyStyleSet): string;
  begin
    if TyAlphaOf(S.ShadowColor) = 0 then Exit('none');
    Result := IntToHex(Cardinal(S.ShadowColor), 8) + '/' + IntToStr(S.ShadowBlur) + '/' +
      IntToStr(S.ShadowOffset.X) + ',' + IntToStr(S.ShadowOffset.Y);
  end;

  function Listed(const AName: string; const AList: array of string): Boolean;
  var j: Integer;
  begin
    Result := False;
    for j := 0 to High(AList) do
      if AList[j] = AName then Exit(True);
  end;

begin
  for mode := 0 to 1 do
  begin
    for i := 0 to High(COwnInk) do
    begin
      m := TTyStyleModel.Create;
      try
        m.LoadFromCss(TyBuiltinThemeCss(COwnInk[i]));
        m.SetMode(CModes[mode]);
        AssertEquals(COwnInk[i] + '/' + CModes[mode] + ': on a title bar a pressed ghost button keeps the bar''s ink',
          IntToHex(Cardinal(m.ResolveStyle('TySpeedButton', 'ghost on-titlebar', []).TextColor), 8),
          IntToHex(Cardinal(m.ResolveStyle('TySpeedButton', 'ghost on-titlebar',
            [tysSelected]).TextColor), 8));
        AssertEquals(COwnInk[i] + '/' + CModes[mode] + ': and so does a plain button there',
          IntToHex(Cardinal(m.ResolveStyle('TySpeedButton', 'on-titlebar', []).TextColor), 8),
          IntToHex(Cardinal(m.ResolveStyle('TySpeedButton', 'on-titlebar', [tysSelected]).TextColor), 8));
      finally
        m.Free;
      end;
    end;
    n := TyBuiltinThemeNames;
    for i := 0 to High(n) do
    begin
      m := TTyStyleModel.Create;
      try
        m.LoadFromCss(TyBuiltinThemeCss(n[i]));
        m.SetMode(CModes[mode]);
        who := n[i] + '/' + CModes[mode];
        rest := m.ResolveStyle('TySpeedButton', 'ghost', []);
        sel := m.ResolveStyle('TySpeedButton', 'ghost', [tysSelected]);
        { No .ghost:selected rule sets a shadow of its own: the plain rule's must not show
          through. (material3 had a plain :selected rule before, and its pressed ghost button
          has worn that rule's shadow since.) }
        if n[i] <> 'material3' then
          AssertEquals(who + ': the shadow of a pressed ghost button is its resting one',
            Shadow(rest), Shadow(sel));
        if Listed(n[i], CKeepBorder) then
          AssertEquals(who + ': the border of a pressed ghost button is its resting one',
            Border(rest), Border(sel));
        if Listed(n[i], CKeepInk) then
          AssertEquals(who + ': the ink of a pressed ghost button is its resting one',
            IntToHex(Cardinal(rest.TextColor), 8), IntToHex(Cardinal(sel.TextColor), 8));
      finally
        m.Free;
      end;
    end;
  end;
end;

procedure TControllerThemeNameTest.TestThemeNameLoadsBuiltinCss;
var c: TTyStyleController; s: TTyStyleSet;
begin
  TyRegisterBuiltinThemes;
  TyRegisterThemeDir(ThemesPath('palettes' + PathDelim));   // curated palettes now resolve by name from themes/ files
  c := TTyStyleController.Create(nil);
  try
    c.ThemeName := 'gruvbox';
    c.Mode := 'dark';
    s := c.Model.ResolveStyle('TyButton', 'primary', []);   // gruvbox dark accent #FE8019
    AssertEquals('gruvbox dark accent R', $FE, TyRedOf(s.Background.Color));
    AssertEquals('gruvbox dark accent G', $80, TyGreenOf(s.Background.Color));
  finally c.Free; end;
end;

procedure TControllerThemeNameTest.TestModePersistsAcrossThemeSwitch;
var c: TTyStyleController;
begin
  TyRegisterBuiltinThemes;
  TyRegisterThemeDir(ThemesPath('palettes' + PathDelim));
  c := TTyStyleController.Create(nil);
  try
    c.Mode := 'dark';
    c.ThemeName := 'nord';
    AssertEquals('mode persists after theme switch', 'dark', c.Mode);
    AssertEquals('nord dark surface R', $2E,
      TyRedOf(c.Model.ResolveStyle('TyButton', '', []).Background.Color));
  finally c.Free; end;
end;

procedure TControllerThemeNameTest.TestLightSkinChromeBarsAreFlush;
{ A skin that sets a light --surface but no --surface-chrome inherits the BASE layer's
  darken(--surface,6%). On a white/near-white skin that tinted band turns the tool bar,
  status bar and scroll tracks into a grey frame around the content — the reported bug
  ("工具条很突兀" + "四周灰色边框"). The four light skins now pin those BARS flush to the
  surface. Headers deliberately keep a tint, so assert that too: flush bars must not have
  been achieved by flattening --surface-chrome itself. }
const
  { skin, and the --surface it declares (the value the bars must sit flush with). Not read off
    another control: a skin may give buttons/panels their own fill (bootstrap does), so the
    surface is asserted against the documented token value. }
  SKINS: array[0..3] of string = ('antdesign', 'bootstrap', 'material3', 'ubuntu');
  SURF:  array[0..3] of Integer = ($FFFFFF, $FFFFFF, $FAFAFA, $FAFAFA);
var
  c: TTyStyleController;
  s, hdr: TTyStyleSet;
  i, k: Integer;
  surfR, surfG, surfB: Integer;
begin
  TyRegisterBuiltinThemes;
  c := TTyStyleController.Create(nil);
  try
    for i := Low(SKINS) to High(SKINS) do
    begin
      c.ThemeName := SKINS[i];
      c.Mode := 'light';
      surfR := (SURF[i] shr 16) and $FF;
      surfG := (SURF[i] shr 8) and $FF;
      surfB := SURF[i] and $FF;

      for k := 0 to 2 do
      begin
        case k of
          0: s := c.Model.ResolveStyle('TyToolBar', '', []);
          1: s := c.Model.ResolveStyle('TyStatusBar', '', []);
        else s := c.Model.ResolveStyle('TyScrollBar', '', []);
        end;
        AssertEquals(SKINS[i] + ': chrome bar ' + IntToStr(k) + ' R is flush with the surface',
          surfR, TyRedOf(s.Background.Color));
        AssertEquals(SKINS[i] + ': chrome bar ' + IntToStr(k) + ' G is flush with the surface',
          surfG, TyGreenOf(s.Background.Color));
        AssertEquals(SKINS[i] + ': chrome bar ' + IntToStr(k) + ' B is flush with the surface',
          surfB, TyBlueOf(s.Background.Color));
      end;

      // ...but a grid header still reads as a header: a tint of its own, or the rule under it.
      hdr := c.Model.ResolveStyle('TyGridHeader', '', []);
      AssertTrue(SKINS[i] + ': the grid header has a tint distinct from the surface, or a rule',
        (TyRedOf(hdr.Background.Color) <> surfR) or
        (TyGreenOf(hdr.Background.Color) <> surfG) or
        (TyBlueOf(hdr.Background.Color) <> surfB) or
        (c.Metric('--grid-header-rule-width', 0) > 0));
    end;
  finally c.Free; end;
end;

procedure TControllerThemeNameTest.TestOnTitleBarInkReadsOnTheBar;
{ A title bar is a CONTAINER, and several skins paint it in a strong colour -- xp and classic
  a blue gradient, office the accent, showcase an accent gradient. A control dropped on one
  used to resolve the ordinary surface-tuned ink, and its caption then sat nearly invisible
  there, while the bar's own caption stayed readable because TyTitleBar carries its own
  contrasting ink that a child had no way to reach.

  TyStyleClassFor now appends an 'on-titlebar' variant to any control hosted on a bar, and
  every theme answers it. The contract is CONTRAST, not equality: a skin may legitimately
  give its caption a different ink from a button's (antdesign's bar ink is pure black at 88%
  alpha where its surface ink is #1F2937), so what has to hold is that the ink a control gets
  ON the bar is readable ON the bar. }
var
  c: TTyStyleController;
  names: TStringArray;
  bar, onbar: TTyStyleSet;
  i, m: Integer;
  mode: string;

  function Luma(AColor: TTyColor): Double;
  begin   // Rec. 601, 0..255
    Result := 0.299 * TyRedOf(AColor) + 0.587 * TyGreenOf(AColor)
            + 0.114 * TyBlueOf(AColor);
  end;

  { A gradient bar leaves Fill.Color unset, so the caption sits on the gradient itself. Judge
    against the MEAN of its ends: the text spans the whole band, so neither end alone is what
    it reads against, and taking the worst end alone fails skins whose gradient merely
    brightens at one edge -- classic runs from the accent up to a pale tint and its white
    caption is perfectly readable. }
  function BarLuma(const AFill: TTyFill): Double;
  begin
    if AFill.Kind = tfkLinearGradient then
      Result := (Luma(AFill.GradFrom) + Luma(AFill.GradTo)) / 2
    else
      Result := Luma(AFill.Color);
  end;

begin
  TyRegisterBuiltinThemes;
  names := TyBuiltinThemeNames;
  c := TTyStyleController.Create(nil);
  try
    for i := 0 to High(names) do
      for m := 0 to 1 do
      begin
        if m = 0 then mode := 'light' else mode := 'dark';
        c.ThemeName := names[i];
        c.Mode := mode;
        bar := c.Model.ResolveStyle('TyTitleBar', '', []);
        onbar := c.Model.ResolveStyle('TyButton', 'on-titlebar', []);
        AssertTrue(Format('%s/%s: a button on the title bar has an ink', [names[i], mode]),
          tpTextColor in onbar.Present);
        AssertTrue(Format('%s/%s: that ink is not fully transparent', [names[i], mode]),
          TyAlphaOf(onbar.TextColor) > 0);
        AssertTrue(Format('%s/%s: the title bar has a background to judge against',
          [names[i], mode]), tpBackground in bar.Present);
        AssertTrue(Format('%s/%s: the on-titlebar ink reads on the bar (ink luma %.0f, '
          + 'bar luma %.0f)', [names[i], mode, Luma(onbar.TextColor),
          BarLuma(bar.Background)]),
          Abs(Luma(onbar.TextColor) - BarLuma(bar.Background)) >= 60);
      end;
  finally
    c.Free;
  end;
end;

{ #47. A skin restyled its own edit, buttons and check boxes, and every other field -- list
  box, memo, tree, list view, calendar, date picker, spin edit, grid -- fell back to the base
  layer: the default theme's corners and wells in the skin's colours (rounded beige lists under
  xp, grey ones under win10 and macos, round ones under classic). A field has to come out as
  the skin's own edit does: the same well, the same frame, the same corners, in both modes.
  The grid's corners follow --radius-sm, so it is held to the well and frame only. Checked over
  the structural skins: 'default' and 'system' ARE the base layer (whose dark grid sits on the
  surface, not on the raised field well), and showcase writes every key itself. }
procedure TControllerThemeNameTest.TestFieldWellsMatchTheSkinsOwnEdit;
const
  FIELDS: array[0..7] of string = ('TyListBox', 'TyMemo', 'TyTreeView', 'TyListView',
    'TyCalendar', 'TyDateTimePicker', 'TySpinEdit', 'TyGrid');
var
  c: TTyStyleController;
  names: TStringArray;
  e, f: TTyStyleSet;
  ec, fc: TTyCorners;
  i, m, k: Integer;
  mode, who: string;
begin
  TyRegisterBuiltinThemes;
  names := TyBuiltinSkinNames;
  AssertTrue('setup: the skins are there', Length(names) >= 14);
  c := TTyStyleController.Create(nil);
  try
    for i := 0 to High(names) do
    begin
      if names[i] = 'showcase' then Continue;
      for m := 0 to 1 do
      begin
        if m = 0 then mode := 'light' else mode := 'dark';
        c.ThemeName := names[i];
        c.Mode := mode;
        e := c.Model.ResolveStyle('TyEdit', '', []);
        ec := TyEffectiveCorners(e);
        if (tpRenderStyle in e.Present) and (e.RenderStyle <> trsFlat) then ec := TyUniformCorners(0);
        for k := 0 to High(FIELDS) do
        begin
          who := Format('%s/%s %s', [names[i], mode, FIELDS[k]]);
          f := c.Model.ResolveStyle(FIELDS[k], '', []);
          AssertTrue(who + ': the well is the edit''s',
            (tpBackground in f.Present) and (f.Background.Color = e.Background.Color));
          AssertEquals(who + ': framed like the edit (render style)',
            Ord(tpRenderStyle in e.Present) * Ord(e.RenderStyle), Ord(tpRenderStyle in f.Present) * Ord(f.RenderStyle));
          AssertEquals(who + ': framed like the edit (a border colour or none)',
            Ord(tpBorderColor in e.Present), Ord(tpBorderColor in f.Present));
          if tpBorderColor in e.Present then
            AssertTrue(who + ': framed like the edit (border colour)', f.BorderColor = e.BorderColor);
          if FIELDS[k] = 'TyGrid' then Continue;
          fc := TyEffectiveCorners(f);
          if (tpRenderStyle in f.Present) and (f.RenderStyle <> trsFlat) then fc := TyUniformCorners(0);
          AssertTrue(who + ': the edit''s corners',
            (fc.TL = ec.TL) and (fc.TR = ec.TR) and (fc.BR = ec.BR) and (fc.BL = ec.BL));
        end;
      end;
    end;
  finally
    c.Free;
  end;
end;

procedure TControllerThemeNameTest.TestTrackBarShowValueHasVisibleInk;
{ TTyTrackBar.ShowValue paints its number with the control's OWN style TextColor. No theme
  in the repo ever set one, so TextColor resolved to the unset default $00000000 -- alpha 0
  -- and the readout was invisible in every skin, in both modes, since the property shipped.
  It reserved the strip and shortened the track, so the layout moved and the number did not
  appear: exactly the shape that makes a feature look absent rather than broken. (The
  trackbar example had hand-rolled a readout out of a separate label to compensate.)

  Same failure mode as the chrome keys above, so the same shape of guard: assert the ink is
  present, opaque, and distinguishable from the track it is drawn over -- for every built-in
  skin and both modes, since a skin that writes its own TyTrackBar rule suppresses the base
  one and has to carry the colour itself. }
var
  c: TTyStyleController;
  names: TStringArray;
  s: TTyStyleSet;
  i, m: Integer;
  mode: string;
begin
  TyRegisterBuiltinThemes;
  names := TyBuiltinThemeNames;
  c := TTyStyleController.Create(nil);
  try
    for i := 0 to High(names) do
      for m := 0 to 1 do
      begin
        if m = 0 then mode := 'light' else mode := 'dark';
        c.ThemeName := names[i];
        c.Mode := mode;
        s := c.Model.ResolveStyle('TyTrackBar', '', []);
        AssertTrue(Format('%s/%s: track bar has an ink colour at all', [names[i], mode]),
          tpTextColor in s.Present);
        AssertTrue(Format('%s/%s: track bar ink is not fully transparent', [names[i], mode]),
          TyAlphaOf(s.TextColor) > 0);
        AssertTrue(Format('%s/%s: track bar ink differs from its own track fill',
          [names[i], mode]),
          (TyRedOf(s.TextColor) <> TyRedOf(s.Background.Color)) or
          (TyGreenOf(s.TextColor) <> TyGreenOf(s.Background.Color)) or
          (TyBlueOf(s.TextColor) <> TyBlueOf(s.Background.Color)));
      end;
  finally
    c.Free;
  end;
end;

procedure TControllerThemeNameTest.TestChromeKeysKeepTheirBaseProperties;
{ THE guard the previous round was missing. A skin that writes ANY rule for a typeKey
  suppresses the base layer's ENTIRE rule for it (TTyStyleModel.UserHasTypeKey) — so making
  the chrome bars flush by adding `TyStatusBar { background: ... }` silently threw away the
  base's `color`, border and font as well. The status bar then drew its text in an unset
  colour ($00000000, fully transparent): a completely blank status bar.

  The bars are flush via the --chrome-bar-bg TOKEN precisely so no skin needs such a rule.
  Assert the consequence directly: across every built-in skin and BOTH modes, the chrome
  keys must still resolve a usable ink — present, opaque, and not equal to their own fill. }
var
  c: TTyStyleController;
  names: TStringArray;
  s: TTyStyleSet;
  i, m: Integer;
  mode: string;
begin
  TyRegisterBuiltinThemes;
  names := TyBuiltinThemeNames;
  c := TTyStyleController.Create(nil);
  try
    for i := 0 to High(names) do
      for m := 0 to 1 do
      begin
        if m = 0 then mode := 'light' else mode := 'dark';
        c.ThemeName := names[i];
        c.Mode := mode;
        s := c.Model.ResolveStyle('TyStatusBar', '', []);
        AssertTrue(Format('%s/%s: status bar has an ink colour at all', [names[i], mode]),
          tpTextColor in s.Present);
        AssertTrue(Format('%s/%s: status bar ink is not fully transparent', [names[i], mode]),
          TyAlphaOf(s.TextColor) > 0);
        AssertTrue(Format('%s/%s: status bar ink differs from its own fill', [names[i], mode]),
          (TyRedOf(s.TextColor) <> TyRedOf(s.Background.Color)) or
          (TyGreenOf(s.TextColor) <> TyGreenOf(s.Background.Color)) or
          (TyBlueOf(s.TextColor) <> TyBlueOf(s.Background.Color)));
        // The scroll track's handle colour rides the same rule and vanished the same way.
        s := c.Model.ResolveStyle('TyScrollBar', '', []);
        AssertTrue(Format('%s/%s: scrollbar keeps its handle colour', [names[i], mode]),
          (tpTextColor in s.Present) and (TyAlphaOf(s.TextColor) > 0));
      end;
  finally c.Free; end;
end;

procedure TControllerThemeNameTest.TestAntDesignGhostIsAFlatTextButton;
{ 'ghost' is wired by library CODE to Ant's type="text" role, not type="link": TTyToolBar
  forces every flat button to it (tyControls.ToolBar.pas), as do the calculator keypad and the
  dialog button bar, and no 'link' StyleClass exists anywhere. Two things follow, and both
  were wrong under antdesign:
    - the ink is colorText (--ink), NOT the brand blue (Ant reserves colorPrimary for links);
    - a text button carries NO shadow. A variant inherits the base TyButton rule inside the
      same layer, so ghost was picking up 'shadow: 0 1 0 var(--shadow-soft)'. On a transparent
      button that whisper washes the whole face — measured #F9F9F9 on the white tool bar, the
      "grey pill" a flat button must not have. }
var
  c: TTyStyleController;
  ghost, plain: TTyStyleSet;
  m: Integer;
  mode: string;
begin
  TyRegisterBuiltinThemes;
  c := TTyStyleController.Create(nil);
  try
    for m := 0 to 1 do
    begin
      if m = 0 then mode := 'light' else mode := 'dark';
      c.ThemeName := 'antdesign';
      c.Mode := mode;
      ghost := c.Model.ResolveStyle('TyButton', 'ghost', []);
      plain := c.Model.ResolveStyle('TyButton', '', []);

      // Flat: nothing painted behind it, and no shadow washing the face.
      AssertEquals(mode + ': ghost rests fully transparent', 0, TyAlphaOf(ghost.Background.Color));
      AssertEquals(mode + ': a text button casts no shadow', 0, TyAlphaOf(ghost.ShadowColor));

      // Text ink, not link blue: it matches the ordinary button's ink.
      AssertEquals(mode + ': ghost ink R = the text ink', TyRedOf(plain.TextColor), TyRedOf(ghost.TextColor));
      AssertEquals(mode + ': ghost ink G = the text ink', TyGreenOf(plain.TextColor), TyGreenOf(ghost.TextColor));
      AssertEquals(mode + ': ghost ink B = the text ink', TyBlueOf(plain.TextColor), TyBlueOf(ghost.TextColor));
    end;
  finally c.Free; end;
end;

procedure TControllerThemeNameTest.TestAeroTabRampIsOneColdFamilyInBothModes;
{ aero's tab HOVER step shipped unverified -- it was reasoned about in the stylesheet
  comment and never looked at. The reasoning is sound (hover aliases --surface-chrome, the
  same cold family the chrome band is cut from) but "likely fine" is not a check, and the
  one thing that could have gone wrong is cheap to measure: aero does not restyle TyTab at
  all, it only re-seats two TOKENS per mode, so a token typo or a plain-:root slip would
  leave the strip resolving the BASE layer's neutral greys (darken(white, 5%/2%)) on a cold
  blue window -- the exact second-design-system look the chrome fix removed everywhere else.

  What is checkable headlessly is the whole of that claim:
    - hover resolves to --surface-chrome and rest to --chrome-bar-bg, i.e. the strip is cut
      from the chrome family and not from the base MAP. Pinned by comparing against the
      keys that own those tokens (TyToolBar's fill is --chrome-bar-bg) rather than against
      hex literals, so a legitimate retune of the family carries the test with it.
    - hover is NOT inert: a hovered tab must resolve a different fill from a resting one.
      This is the goHeaderPushedLook defect class -- a state that resolves identically to
      rest is a state the user cannot see. It is worth pinning here precisely because the
      step is SUBTLE by design (7 luma in light, 5 in dark, Win7's own restraint); subtle
      is one typo away from zero, and zero looks like "no hover at all".
    - the ramp stays inside one luminance class in each mode, which is what makes it a
      family rather than two designs. Direction differs by mode and that is deliberate:
      light steps DOWN from the white page (rest 221 < hover 228 < selected 255), dark
      steps UP off the wash (selected 30 < rest 46 < hover 51), because the selected tab
      connects to the page sheet in both.

  What this does NOT do is put it on a screen. The remaining risk after this test is a
  painting risk (does TTyTabSet actually consult :hover for the strip), not a theme risk,
  and it needs a real window. Recorded so the next person does not read a green test as
  more than it is. }
var
  c: TTyStyleController;
  m: Integer;
  mode: string;
  rest, hover, sel, bar, chromeHost: TTyStyleSet;

  function L(const AFill: TTyFill): Double;
  begin
    if AFill.Kind = tfkLinearGradient then
      Result := (0.299 * TyRedOf(AFill.GradFrom) + 0.587 * TyGreenOf(AFill.GradFrom)
               + 0.114 * TyBlueOf(AFill.GradFrom)
               + 0.299 * TyRedOf(AFill.GradTo) + 0.587 * TyGreenOf(AFill.GradTo)
               + 0.114 * TyBlueOf(AFill.GradTo)) / 2
    else
      Result := 0.299 * TyRedOf(AFill.Color) + 0.587 * TyGreenOf(AFill.Color)
              + 0.114 * TyBlueOf(AFill.Color);
  end;

begin
  TyRegisterBuiltinThemes;
  c := TTyStyleController.Create(nil);
  try
    c.ThemeName := 'aero';
    for m := 0 to 1 do
    begin
      if m = 0 then mode := 'light' else mode := 'dark';
      c.Mode := mode;

      rest  := c.Model.ResolveStyle('TyTab', '', []);
      hover := c.Model.ResolveStyle('TyTab', '', [tysHover]);
      sel   := c.Model.ResolveStyle('TyTab', '', [tysActive]);
      { The two keys that OWN the chrome tokens the strip is supposed to alias:
        TyToolBar fills from --chrome-bar-bg, TyGridHeaderGroup from --surface-chrome. }
      bar         := c.Model.ResolveStyle('TyToolBar', '', []);
      chromeHost  := c.Model.ResolveStyle('TyGridHeaderGroup', '', []);

      AssertEquals(Format('aero/%s: a resting tab must BE the command band '
        + '(--chrome-bar-bg), not the base MAP''s neutral darken(surface,5%%)', [mode]),
        Int64(bar.Background.Color), Int64(rest.Background.Color));
      AssertEquals(Format('aero/%s: a hovered tab must lift to the header steel '
        + '(--surface-chrome) -- the token the stylesheet claims, measured against the key '
        + 'that owns it rather than a hex literal', [mode]),
        Int64(chromeHost.Background.Color), Int64(hover.Background.Color));

      AssertTrue(Format('aero/%s: hover resolves IDENTICALLY to rest — the state is '
        + 'invisible (tab %.0f vs %.0f)', [mode, L(hover.Background), L(rest.Background)]),
        hover.Background.Color <> rest.Background.Color);

      { One family, not two designs: rest and hover must sit on the same side of the
        light/dark cut as each other. The SELECTED tab is deliberately excluded — it is the
        page sheet, and in dark mode it sits below both by design. }
      AssertEquals(Format('aero/%s: rest (%.0f) and hover (%.0f) must be one luminance '
        + 'class', [mode, L(rest.Background), L(hover.Background)]),
        L(rest.Background) >= 128.0, L(hover.Background) >= 128.0);

      { Direction, per mode, exactly as the stylesheet documents it. }
      if m = 0 then
        AssertTrue(Format('aero/light: the cold ramp must climb rest(%.0f) < hover(%.0f) '
          + '< selected(%.0f)', [L(rest.Background), L(hover.Background), L(sel.Background)]),
          (L(rest.Background) < L(hover.Background))
          and (L(hover.Background) < L(sel.Background)))
      else
        AssertTrue(Format('aero/dark: chrome lifts OFF the wash — selected(%.0f) < '
          + 'rest(%.0f) < hover(%.0f)',
          [L(sel.Background), L(rest.Background), L(hover.Background)]),
          (L(sel.Background) < L(rest.Background))
          and (L(rest.Background) < L(hover.Background)));
    end;
  finally
    c.Free;
  end;
end;

{ TOfficeAccentInkTest }

{ The type keys the theme's own rules and those of the base layer are for. }
procedure CollectTypeKeys(AList: TStringList);
var
  css: string;
  i, j: Integer;
begin
  AList.Sorted := True;
  AList.Duplicates := dupIgnore;
  css := TyBuiltinThemeCss('office') + TyBuiltinThemeCss('default');
  i := 1;
  while i < Length(css) - 2 do
  begin
    if (css[i] = 'T') and (css[i + 1] = 'y') and (css[i + 2] in ['A'..'Z']) then
    begin
      j := i;
      while css[j] in ['A'..'Z', 'a'..'z', '0'..'9'] do Inc(j);
      AList.Add(Copy(css, i, j - i));
      i := j;
    end;
    Inc(i);
  end;
end;

{ ATop on AUnder as the painter lays a fill: in linear light. }
function FillOn(ATop, AUnder: TTyColor): TTyColor;
var
  p, q: TBGRAPixel;
begin
  p := BGRA(TyRedOf(AUnder), TyGreenOf(AUnder), TyBlueOf(AUnder));
  q := BGRA(TyRedOf(ATop), TyGreenOf(ATop), TyBlueOf(ATop), TyAlphaOf(ATop));
  DrawPixelInlineWithAlphaCheck(@p, q);
  Result := TyRGB(p.red, p.green, p.blue);
end;

procedure TOfficeAccentInkTest.SetUp;
begin
  FModel := TTyStyleModel.Create;
  FModel.LoadFromCss(TyBuiltinThemeCss('office'));
  FModel.SetMode('dark');
end;

procedure TOfficeAccentInkTest.TearDown;
begin
  FreeAndNil(FModel);
end;

{ Every key, variant and state the theme or the base layer under it has, whose ink is AColor. }
function TOfficeAccentInkTest.InksThatAre(AColor: TTyColor): string;
const
  cStates: array[0..5] of TTyStateSet = ([], [tysHover], [tysActive], [tysFocused], [tysSelected],
    [tysDisabled]);
  cNames: array[0..5] of string = ('', ':hover', ':active', ':focus', ':selected', ':disabled');
var
  key, v: string;
  variants, keys: TStringList;
  st: Integer;
  s: TTyStyleSet;
begin
  Result := '';
  variants := TStringList.Create;
  keys := TStringList.Create;
  try
    CollectTypeKeys(keys);
    for key in keys do
    begin
      if key = 'TyTab' then Continue;     // the tabs' rules are not part of #792
      variants.Clear;
      FModel.GetVariantsForType(key, variants);
      variants.Insert(0, '');
      for v in variants do
        for st := 0 to High(cStates) do
        begin
          s := FModel.ResolveStyle(key, v, cStates[st]);
          if (tpTextColor in s.Present)
            and ((s.TextColor and $00FFFFFF) = (AColor and $00FFFFFF)) then
            Result := Result + key + '.' + v + cNames[st] + LineEnding;
        end;
    end;
  finally
    keys.Free;
    variants.Free;
  end;
end;

procedure TOfficeAccentInkTest.NothingIsWrittenInTheAccentInDarkMode;
var
  accent, ink: TTyColor;
  used, key: string;
begin
  accent := FModel.ResolveColorToken('--accent', 0);
  AssertEquals('written in the accent', '', InksThatAre(accent));
  AssertTrue('nor the number of the grid''s current row', accent
    <> FModel.ResolveColorToken('--grid-indicator-active-color', accent));
  { ... but in the ink made of it }
  ink := FModel.ResolveColorToken('--accent-ink', 0);
  used := LineEnding + InksThatAre(ink);
  for key in TStringArray.Create('TyButton.ghost', 'TySpeedButton.ghost:hover',
    'TyButtonGroup.ghost:selected', 'TyCheckBox.', 'TyCheckBox.:hover', 'TyCheckBox.:active',
    'TyRadioButton.', 'TyRadioButton.:active', 'TyListGroupItem.:active',
    'TyListGroupHeader.:selected', 'TyLinkLabelLink.', 'TyGridHyperlink.',
    'TyBreadcrumbItem.', 'TyStepsItem.', 'TyAlert.info', 'TyNotification.info',
    'TyPaginationItem.:hover', 'TyScrollBar.:active', 'TySplitter.:hover',
    'TyCalendarTitle.:hover', 'TyDateTimeButton.:hover') do
    AssertTrue(key, Pos(LineEnding + key + LineEnding, used) > 0);
end;

procedure TOfficeAccentInkTest.TheInkReadsOnTheDarkCanvasWhateverTheAccent;
const
  { office's own, and what the accent picker is used with: Excel, PowerPoint, OneNote, Outlook,
    Access }
  cAccents: array[0..5] of string = ('#2B579A', '#217346', '#B7472A', '#7719AA', '#0078D4',
    '#A4373A');
var
  accent, ground: string;
  under, wash, ink: TTyColor;
begin
  for accent in cAccents do
  begin
    FModel.SetVarOverride('--accent', accent);
    AssertTrue(accent + ': setup, the accent has moved', TyParseColor(accent)
      = FModel.ResolveColorToken('--accent', 0));
    ink := FModel.ResolveColorToken('--accent-ink', 0);
    AssertTrue(accent + ': a ghost button', ink = FModel.ResolveStyle('TyButton', 'ghost',
      []).TextColor);
    { the window, the wells and the content }
    for ground in TStringArray.Create('--surface', '--field', '--pressed') do
    begin
      under := FModel.ResolveColorToken(ground, 0);
      AssertTrue(Format('%s on %s: %.2f', [accent, ground, TyContrast(ink, under)]),
        TyContrast(ink, under) >= 4.5);
    end;
    { under the pointer a ghost button lays a wash on the window }
    under := FModel.ResolveColorToken('--surface', 0);
    wash := FillOn(FModel.ResolveStyle('TyButton', 'ghost', [tysHover]).Background.Color, under);
    AssertTrue(accent + ': setup, a wash', wash <> under);
    AssertTrue(Format('%s, hovered: %.2f', [accent, TyContrast(ink, wash)]),
      TyContrast(ink, wash) >= 4);
  end;
end;

procedure TOfficeAccentInkTest.InLightModeTheInkIsTheAccent;
var
  accent: string;
begin
  FModel.SetMode('light');
  for accent in TStringArray.Create('#2B579A', '#217346', '#FFB900') do
  begin
    FModel.SetVarOverride('--accent', accent);
    AssertEquals(accent, IntToHex(TyParseColor(accent), 8),
      IntToHex(FModel.ResolveColorToken('--accent-ink', 0), 8));
    AssertEquals(accent + ': a hovered crumb', IntToHex(FModel.ResolveColorToken('--accent-hover', 0),
      8), IntToHex(FModel.ResolveStyle('TyBreadcrumbItem', '', [tysHover]).TextColor, 8));
  end;
end;

{ ---- #750: the look of something disabled ---- }

procedure TThemeDisabledLookTest.SetUp;
begin
  TyRegisterBuiltinThemes;
  FCtl := TTyStyleController.Create(nil);
end;

procedure TThemeDisabledLookTest.TearDown;
begin
  FreeAndNil(FCtl);
end;

{ What a :disabled rule may change. }
function SameLook(const A, B: TTyStyleSet): Boolean;
begin
  Result := (A.Present = B.Present) and (A.Opacity = B.Opacity)
    and (A.TextColor = B.TextColor) and (A.BorderColor = B.BorderColor)
    and (A.RenderStyle = B.RenderStyle) and (A.Background.Kind = B.Background.Kind)
    and (A.Background.Color = B.Background.Color)
    and (A.Background.GradFrom = B.Background.GradFrom)
    and (A.Background.GradTo = B.Background.GradTo);
end;

procedure TThemeDisabledLookTest.EveryThemeHasALookForWhateverTheBaseDims;
var
  keys: TStringList;
  parser: TTyCssParser;
  sheet: TTyCssStylesheet;
  sel: TTyCssSelector;
  name, mode, same: string;
  i: Integer;

  procedure Check(const AWhere: string);
  var
    k: Integer;
  begin
    for k := 0 to keys.Count - 1 do
      if SameLook(FCtl.Model.ResolveStyle(keys[k], '', []),
        FCtl.Model.ResolveStyle(keys[k], '', [tysDisabled])) then
        same := same + AWhere + ': ' + keys[k] + LineEnding;
  end;

begin
  same := '';
  keys := TStringList.Create;
  parser := nil;
  try
    keys.LoadFromFile(ThemesPath('light.tycss'));      // the base layer
    parser := TTyCssParser.Create(keys.Text);
    keys.Clear;
    keys.Sorted := True;
    keys.Duplicates := dupIgnore;
    sheet := parser.Parse;
    try
      for i := 0 to sheet.Rules.Count - 1 do
        for sel in TTyCssRule(sheet.Rules[i]).Selectors do
          if sel.HasState and (sel.State = tysDisabled) and (sel.Variant = '')
            and not SameLook(FCtl.Model.ResolveStyle(sel.TypeName, '', []),
              FCtl.Model.ResolveStyle(sel.TypeName, '', [tysDisabled])) then
            keys.Add(sel.TypeName);
    finally
      sheet.Free;
    end;
    AssertTrue('the base layer dims a good many keys', keys.Count > 50);
    for name in TyBuiltinThemeNames do
      for mode in TStringArray.Create('light', 'dark') do
      begin
        FCtl.ThemeName := name;
        FCtl.Mode := mode;
        Check(name + ' ' + mode);
      end;
    for name in TStringArray.Create('light.tycss', 'dark.tycss', 'green.tycss') do
    begin
      FCtl.LoadTheme(ThemesPath(name));
      Check(name);
    end;
  finally
    parser.Free;
    keys.Free;
  end;
  AssertEquals('looks the same disabled', '', same);
end;

type
  TDimEdit = class(TTyEdit);
  TDimCombo = class(TTyComboBox);
  TDimCheck = class(TTyCheckBox);
  TDimRadio = class(TTyRadioButton);
  TDimButton = class(TTyButton);
  TDimProgress = class(TTyProgressBar);

procedure TThemeDisabledLookTest.DisabledFieldsAndButtonsAsPainted;
const
  cNames: array[0..5] of string = ('edit', 'combo box', 'check box', 'radio button', 'button',
    'progress bar');
var
  ctls: array[0..5] of TControl;
  owner: TComponent;
  name, mode, same: string;
  i, x, y, from, differ: Integer;
  on_, off: TBGRABitmap;
  a, b: TBGRAPixel;

  function Picture(AIndex: Integer; AEnabled: Boolean): TBGRABitmap;
  var
    bmp: TBitmap;
    r: TRect;
  begin
    ctls[AIndex].Enabled := AEnabled;
    bmp := TBitmap.Create;
    try
      bmp.PixelFormat := pf32bit;
      bmp.SetSize(120, 28);
      bmp.Canvas.Brush.Color := TyColorToLCL(FCtl.Model.ResolveColorToken('--surface', 0));
      bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
      r := Rect(0, 0, bmp.Width, bmp.Height);
      case AIndex of
        0: TDimEdit(ctls[0]).RenderTo(bmp.Canvas, r, 96);
        1: TDimCombo(ctls[1]).RenderTo(bmp.Canvas, r, 96);
        2: TDimCheck(ctls[2]).RenderTo(bmp.Canvas, r, 96);
        3: TDimRadio(ctls[3]).RenderTo(bmp.Canvas, r, 96);
        4: TDimButton(ctls[4]).RenderTo(bmp.Canvas, r, 96);
        5: TDimProgress(ctls[5]).RenderTo(bmp.Canvas, r, 96);
      end;
      Result := TBGRABitmap.Create(bmp);
    finally
      bmp.Free;
    end;
  end;

begin
  same := '';
  owner := TComponent.Create(nil);
  try
    ctls[0] := TDimEdit.Create(owner);
    TDimEdit(ctls[0]).Text := 'Some text';
    ctls[1] := TDimCombo.Create(owner);
    TDimCombo(ctls[1]).Items.Add('Some text');
    TDimCombo(ctls[1]).ItemIndex := 0;
    ctls[2] := TDimCheck.Create(owner);
    TDimCheck(ctls[2]).Caption := 'Some text';
    ctls[3] := TDimRadio.Create(owner);
    TDimRadio(ctls[3]).Caption := 'Some text';
    ctls[4] := TDimButton.Create(owner);
    TDimButton(ctls[4]).Caption := 'Some text';
    ctls[5] := TDimProgress.Create(owner);
    TDimProgress(ctls[5]).Position := 50;
    for i := 0 to High(ctls) do
    begin
      if ctls[i] is TTyCustomControl then TTyCustomControl(ctls[i]).Controller := FCtl
      else TDimProgress(ctls[i]).Controller := FCtl;
      ctls[i].Font.PixelsPerInch := 96;
      ctls[i].SetBounds(0, 0, 120, 28);
    end;
    for name in TyBuiltinThemeNames do
      for mode in TStringArray.Create('light', 'dark') do
      begin
        FCtl.ThemeName := name;
        FCtl.Mode := mode;
        for i := 0 to High(ctls) do
        begin
          { of the check box and the radio button the caption: some skins hardly change an empty
            box, and TCheckBoxOutlineTest has a look at that }
          if i in [2, 3] then from := 26 else from := 0;
          on_ := Picture(i, True);
          off := Picture(i, False);
          try
            differ := 0;
            for y := 0 to on_.Height - 1 do
              for x := from to on_.Width - 1 do
              begin
                a := on_.GetPixel(x, y);
                b := off.GetPixel(x, y);
                if Abs(a.red - b.red) + Abs(a.green - b.green) + Abs(a.blue - b.blue) > 24 then
                  Inc(differ);
              end;
            if differ < 20 then
              same := same + Format('%s %s, %s: %d pixels', [name, mode, cNames[i], differ])
                + LineEnding;
          finally
            on_.Free;
            off.Free;
          end;
        end;
      end;
  finally
    owner.Free;
  end;
  AssertEquals('looks the same disabled', '', same);
end;

type
  TPaintsOn = class(TWinControl);

procedure TThemeDisabledLookTest.DisabledTextAsPainted;
const
  cW = 150;
  cH = 90;
var
  form: TForm;
  names: TStringList;
  ctl: TControl;
  i, share: Integer;
  name, mode, same: string;

  function Put(AClass: TControlClass; const AName: string): TControl;
  begin
    Result := AClass.Create(form);
    Result.Parent := form;
    if Result is TTyCustomControl then TTyCustomControl(Result).Controller := FCtl
    else TTyGraphicControl(Result).Controller := FCtl;
    Result.Font.PixelsPerInch := 96;
    Result.Align := alNone;
    Result.AutoSize := False;
    { apart: one with no ground of its own shows what is under it }
    Result.SetBounds(0, names.Count * cH, cW, cH);
    names.AddObject(AName, Result);
  end;

  function MainMenu: TMainMenu;
  var
    item: TMenuItem;
  begin
    Result := TMainMenu.Create(form);
    item := TMenuItem.Create(Result);
    item.Caption := 'File';
    Result.Items.Add(item);
  end;

  procedure PutThemAll;
  var
    values: TTyValueListEditor;
    tree: TTyTreeView;
    list: TTyListView;
    pages: TTyPageControl;
    group: TTyListGroupPanel;
    tabs: TTyTabSet;
    ribbon: TTyRibbon;
  begin
    TTyListBox(Put(TTyListBox, 'a list box')).Items.CommaText := 'one,two,three';
    TTyCheckListBox(Put(TTyCheckListBox, 'a check list box')).Items.CommaText := 'one,two,three';
    TTyAdvancedListBox(Put(TTyAdvancedListBox, 'an advanced list box')).Items.CommaText := 'one,two';
    values := TTyValueListEditor(Put(TTyValueListEditor, 'a value list editor'));
    values.InsertRow('a', '1');
    values.InsertRow('b', '2');
    TTyRibbonGallery(Put(TTyRibbonGallery, 'a ribbon gallery')).Items.CommaText := 'one,two';
    tree := TTyTreeView(Put(TTyTreeView, 'a tree view'));
    tree.Items.Add(nil, 'one');
    tree.Items.Add(nil, 'two');
    list := TTyListView(Put(TTyListView, 'a list view'));
    list.ViewStyle := lvsReport;
    list.Header.Columns.Add.Width := 100;
    list.ShowColumnHeaders := False;      // the header's band is no text
    list.Items.Add.Caption := 'one';
    TTyMemo(Put(TTyMemo, 'a memo')).Lines.Text := 'one';
    Put(TTyCalendar, 'a calendar');
    Put(TTyDateTimePicker, 'a date picker');
    Put(TTySpinEdit, 'a spin edit');
    pages := TTyPageControl(Put(TTyPageControl, 'a page control'));
    pages.AddPage('One');
    pages.AddPage('Two');
    TTyCard(Put(TTyCard, 'a card')).Title := 'Card';
    TTyLabel(Put(TTyLabel, 'a label')).Caption := 'Label';
    TTyLinkLabel(Put(TTyLinkLabel, 'a link label')).Caption := 'Link';
    TTyHtmlLabel(Put(TTyHtmlLabel, 'the link of an HTML label')).Html := '<a href="x">Link</a>';
    TTyButtonGroup(Put(TTyButtonGroup, 'a button group')).Items.CommaText := 'one,two';
    group := TTyListGroupPanel(Put(TTyListGroupPanel, 'a list group panel'));
    group.Groups.Add.Caption := 'Group';
    TTyHeaderControl(Put(TTyHeaderControl, 'a header')).AddSection('One');
    TTyStatusBar(Put(TTyStatusBar, 'a status bar')).Panels.Add.Text := 'One';
    TTyPanel(Put(TTyPanel, 'a panel')).Caption := 'Panel';
    tabs := TTyTabSet(Put(TTyTabSet, 'a tab set'));      // #763
    tabs.Tabs.CommaText := 'One,Two';
    tabs.TabHeight := cH;
    TTyMenuBar(Put(TTyMenuBar, 'a menu bar')).Menu := MainMenu;
    { #769: its tabs, and what it draws itself over the strip }
    ribbon := TTyRibbon(Put(TTyRibbon, 'a ribbon'));
    ribbon.ShowCollapseButton := False;
    ribbon.AddPage('Home');
    ribbon.AddPage('Insert');
    ribbon := TTyRibbon(Put(TTyRibbon, 'the File tab of a ribbon'));
    ribbon.ShowCollapseButton := False;
    ribbon.TabHeight := cH;
    ribbon.FileTab := True;
    ribbon := TTyRibbon(Put(TTyRibbon, 'the arrow of a ribbon'));
    ribbon.TabHeight := cH;
    TTyRibbonBackstage(Put(TTyRibbonBackstage, 'a ribbon''s backstage')).Commands.CommaText := 'One,Two';
  end;

  { As the control paints itself, through the window procedure's own entry. }
  function Picture(AEnabled: Boolean): TBGRABitmap;
  var
    bmp: TBitmap;
    dc: HDC;
  begin
    ctl.Enabled := AEnabled;
    bmp := TBitmap.Create;
    try
      bmp.PixelFormat := pf32bit;
      bmp.SetSize(cW, cH);
      bmp.Canvas.Brush.Color := TyColorToLCL(FCtl.Model.ResolveColorToken('--surface', 0));
      bmp.Canvas.FillRect(0, 0, cW, cH);
      dc := bmp.Canvas.Handle;
      if ctl is TWinControl then TPaintsOn(ctl).PaintWindow(dc)
      else ctl.Perform(LM_PAINT, WPARAM(dc), 0);
      Result := TBGRABitmap.Create(bmp);
    finally
      bmp.Free;
    end;
  end;

  function Apart(const A, B: TBGRAPixel): Integer;
  begin
    Result := Abs(A.red - B.red) + Abs(A.green - B.green) + Abs(A.blue - B.blue);
  end;

  { How much of the text is in another colour, or stands out from its ground less than before, in
    percent. The ground is the commonest colour, the text what stands out from it; the outermost
    pixels are the frame's. }
  function Dimmed: Integer;
  var
    on_, off: TBGRABitmap;
    seen: array[0..4095] of Integer;
    p, ground, groundOff: TBGRAPixel;
    x, y, n, best, ink: Integer;
  begin
    on_ := Picture(True);
    off := Picture(False);
    try
      FillChar(seen, SizeOf(seen), 0);
      best := 0;
      ground := BGRABlack;
      groundOff := BGRABlack;
      for y := 8 to cH - 9 do
        for x := 8 to cW - 9 do
        begin
          p := on_.GetPixel(x, y);
          n := (p.red shr 4) shl 8 + (p.green shr 4) shl 4 + p.blue shr 4;
          Inc(seen[n]);
          if seen[n] > seen[best] then
          begin
            best := n;
            ground := p;
            groundOff := off.GetPixel(x, y);
          end;
        end;
      ink := 0;
      Result := 0;
      for y := 8 to cH - 9 do
        for x := 8 to cW - 9 do
          if Apart(on_.GetPixel(x, y), ground) > 150 then
          begin
            Inc(ink);
            if (Apart(on_.GetPixel(x, y), off.GetPixel(x, y)) > 60)
              or (Abs(Apart(on_.GetPixel(x, y), ground)
                - Apart(off.GetPixel(x, y), groundOff)) > 60) then
              Inc(Result);
          end;
      if ink = 0 then same := same + name + ' ' + mode + ': no text in ' + names[i] + LineEnding;
      Result := Result * 100 div Max(1, ink);
    finally
      on_.Free;
      off.Free;
    end;
  end;

begin
  same := '';
  form := TForm.CreateNew(nil);
  names := TStringList.Create;
  try
    PutThemAll;
    form.SetBounds(0, 0, cW, names.Count * cH);
    for name in TyBuiltinThemeNames do
      for mode in TStringArray.Create('light', 'dark') do
      begin
        FCtl.ThemeName := name;
        FCtl.Mode := mode;
        { what an opacity dims towards }
        form.Color := TyColorToLCL(FCtl.Model.ResolveColorToken('--surface', 0));
        for i := 0 to names.Count - 1 do
        begin
          ctl := TControl(names.Objects[i]);
          share := Dimmed;
          { not all of it need change, a line under a title for one }
          if share < 25 then
            same := same + Format('%s %s: %s, %d%%', [name, mode, names[i], share]) + LineEnding;
        end;
      end;
  finally
    form.Free;
    names.Free;
  end;
  AssertEquals('the text looks the same disabled', '', same);
end;

{ The well, the ink and the outline of its disabled edit: the skin has no look of its own for these
  two. }
procedure TThemeDisabledLookTest.UbuntusDisabledBoxesGoWithItsFields;
var
  mode, key: string;
  box, edit: TTyStyleSet;
begin
  FCtl.ThemeName := 'ubuntu';
  for mode in TStringArray.Create('light', 'dark') do
  begin
    FCtl.Mode := mode;
    edit := FCtl.Model.ResolveStyle('TyEdit', '', [tysDisabled]);
    for key in TStringArray.Create('TyCheckBox', 'TyRadioButton') do
    begin
      box := FCtl.Model.ResolveStyle(key, '', [tysDisabled]);
      AssertEquals(mode + ', ' + key + ': the well', IntToHex(edit.Background.Color, 8),
        IntToHex(box.Background.Color, 8));
      AssertEquals(mode + ', ' + key + ': the ink', IntToHex(edit.TextColor, 8),
        IntToHex(box.TextColor, 8));
      AssertEquals(mode + ', ' + key + ': the outline', IntToHex(edit.BorderColor, 8),
        IntToHex(box.BorderColor, 8));
    end;
  end;
end;

initialization
  RegisterTest(TThemeDisabledLookTest);
  RegisterTest(TThemeRegistryCssTest);
  RegisterTest(TBuiltinSyncTest);
  RegisterTest(TBuiltinThemesTest);
  RegisterTest(TControllerThemeNameTest);
  RegisterTest(TOfficeAccentInkTest);
end.
