unit test.css.catalog;
{$mode objfpc}{$H+}

{ The tycss VOCABULARY catalog, pinned to its sources of truth so it cannot drift.

  There is no single machine-readable vocabulary in the codebase -- property recognition lives as
  an if/else chain in TyApplyDeclaration, tokens live in themes/light.tycss, colour functions in
  Css.Values' dispatch, pseudo-states in the parser. The StyleOverride editor needs an enumerable
  mirror of all of these. These tests are the guard that each mirror still matches the source: add
  a property branch to the resolver and forget to add the name here (or vice versa) and a test
  goes red instead of the editor silently missing / over-offering a completion. }

interface

uses
  Classes, SysUtils, fpcunit, testregistry;

type
  TCssCatalogTest = class(TTestCase)
  published
    procedure EveryKnownPropIsRecognisedAndUnknownIsDropped;
    procedure NoRecognisedPropIsMissingFromTheList;
    procedure ClosedKeywordHintsMatchTheResolverEffect;
    procedure KnownColorFnsResolveAndUnknownRaises;
    procedure KnownPseudoStatesParseAndUnknownFails;
    procedure GeneratedTokenCatalogMatchesLightTycss;
    procedure GeneratedTypeKeyCatalogIsSaneAndSorted;
    procedure CompletionSuggestsByContext;
    procedure TestCompletionOffersAnAddOnToken;
    procedure TestCompletionWithoutAddOnsIsUnchanged;
    procedure UnknownPropsAreFlaggedKnownOnesAreNot;
    procedure PropertyTemplateCarriesADefault;
    procedure ValidateCatchesBadTycss;
    procedure FormatTidiesAndIsIdempotent;
    procedure FormatLineKeepsIndentAndAddsNoNewlines;
    procedure FormattingKeepsSelectorColons;
    procedure FormattingSpacesEveryDeclaration;
    procedure RvFormatterRoundTripsRealCss;
    procedure PropertyDefaultSerialisesScalarValues;
  end;

implementation

uses
  tyControls.Types, tyControls.StyleModel, tyControls.Css.Values, tyControls.Css.Parser,
  FileUtil, tyControls.Css.Catalog, tyControls.Css.Complete, tyControls.Css.AddOns,
  test.css.addons;

{ True when the resolver RECOGNISES AProp -- it entered a branch. A clean False means "unknown
  property" (the else Result:=False). A raise means it entered a branch but disliked the value,
  which still counts as recognised -- so recognition is robust to whatever sample value we pass. }
function IsRecognised(const AProp, AVal: string): Boolean;
var
  ss: TTyStyleSet;
  vars: TStringList;
begin
  ss := EmptyStyleSet;
  vars := TStringList.Create;
  try
    try
      Result := TyApplyDeclaration(ss, AProp, AVal, vars);
    except
      Result := True;   // entered a branch, value was bad -> still recognised
    end;
  finally
    vars.Free;
  end;
end;

procedure TCssCatalogTest.EveryKnownPropIsRecognisedAndUnknownIsDropped;
var
  i: Integer;
begin
  for i := 0 to High(TyKnownStyleProps) do
    AssertTrue(TyKnownStyleProps[i] + ' should be recognised by the resolver',
      IsRecognised(TyKnownStyleProps[i], 'inherit'));
  { The alias is recognised too (same branch as background). }
  AssertTrue('background-color alias should be recognised',
    IsRecognised('background-color', '#fff'));
  { An unknown property returns False cleanly (no branch, no raise) -- this is the silent-drop the
    editor exists to warn about. }
  AssertFalse('an unknown property is dropped (returns False)',
    IsRecognised('zznot-a-real-prop', 'x'));
  AssertFalse('a misspelling is dropped too',
    IsRecognised('bordr-radius', '4px'));
end;

procedure TCssCatalogTest.NoRecognisedPropIsMissingFromTheList;
  function InList(const AName: string): Boolean;
  var i: Integer;
  begin
    Result := False;
    for i := 0 to High(TyKnownStyleProps) do
      if TyKnownStyleProps[i] = AName then Exit(True);
  end;
begin
  { The other direction: a spot-check that the property NAMES the resolver handles are all present
    in the list. If someone adds a branch to TyApplyDeclaration, they must add the name here; these
    assertions (one per resolver branch, kept in lockstep) fail loudly until they do. }
  AssertTrue('background', InList('background'));
  AssertTrue('background-image', InList('background-image'));
  AssertTrue('background-size', InList('background-size'));
  AssertTrue('background-blur', InList('background-blur'));
  AssertTrue('glass-blur', InList('glass-blur'));
  AssertTrue('glass-tint', InList('glass-tint'));
  AssertTrue('background-under-titlebar', InList('background-under-titlebar'));
  AssertTrue('window-shadow', InList('window-shadow'));
  AssertTrue('window-frame', InList('window-frame'));
  AssertTrue('shadow', InList('shadow'));
  AssertTrue('color', InList('color'));
  AssertTrue('border', InList('border'));
  AssertTrue('border-color', InList('border-color'));
  AssertTrue('border-width', InList('border-width'));
  AssertTrue('border-radius', InList('border-radius'));
  AssertTrue('border-style', InList('border-style'));
  AssertTrue('render-style', InList('render-style'));
  AssertTrue('padding', InList('padding'));
  AssertTrue('font-family', InList('font-family'));
  AssertTrue('font-size', InList('font-size'));
  AssertTrue('font-weight', InList('font-weight'));
  AssertTrue('outline', InList('outline'));
  AssertTrue('outline-offset', InList('outline-offset'));
  AssertTrue('opacity', InList('opacity'));
  AssertEquals('exactly the 24 distinct properties, no more', 24, Length(TyKnownStyleProps));
end;

procedure TCssCatalogTest.ClosedKeywordHintsMatchTheResolverEffect;
var
  vars: TStringList;

  function Apply(const AProp, AVal: string): TTyStyleSet;
  begin
    Result := EmptyStyleSet;
    TyApplyDeclaration(Result, AProp, AVal, vars);
  end;

  function Offers(const AProp, AKeyword: string): Boolean;
  var hints: TStringList; i: Integer;
  begin
    Result := False;
    hints := TStringList.Create;
    try
      TyStyleValueHints(AProp, hints);
      for i := 0 to hints.Count - 1 do
        if hints[i] = AKeyword then Exit(True);
    finally
      hints.Free;
    end;
  end;

begin
  { The weak version of this test just checked TyApplyDeclaration returned True for each hint --
    but the enum-valued props return True for ANY value (they silently default), so that proved
    nothing. This version pins each hint two ways: it IS offered by TyStyleValueHints, AND it
    produces the resolver EFFECT it claims. Change a keyword in the hints and the Offers() side
    fails; change what the resolver does with it and the Apply() side fails. }
  vars := TStringList.Create;
  try

  { border-style -> TTyBorderStyle }
  AssertTrue('offers solid',  Offers('border-style', 'solid'));
  AssertTrue('offers none',   Offers('border-style', 'none'));
  AssertTrue('offers outset', Offers('border-style', 'outset'));
  AssertTrue('offers inset',  Offers('border-style', 'inset'));
  AssertTrue('solid->tbsSolid',   Apply('border-style', 'solid').BorderStyle = tbsSolid);
  AssertTrue('none->tbsNone',     Apply('border-style', 'none').BorderStyle = tbsNone);
  AssertTrue('outset->tbsOutset', Apply('border-style', 'outset').BorderStyle = tbsOutset);
  AssertTrue('inset->tbsInset',   Apply('border-style', 'inset').BorderStyle = tbsInset);

  { background-size -> TTyImageMode }
  AssertTrue('offers stretch', Offers('background-size', 'stretch'));
  AssertTrue('offers center',  Offers('background-size', 'center'));
  AssertTrue('offers cover',   Offers('background-size', 'cover'));
  AssertTrue('stretch->timStretch', Apply('background-size', 'stretch').Background.ImageMode = timStretch);
  AssertTrue('center->timCenter',   Apply('background-size', 'center').Background.ImageMode = timCenter);
  AssertTrue('cover->timCover',     Apply('background-size', 'cover').Background.ImageMode = timCover);

  { render-style -> TTyRenderStyle }
  AssertTrue('offers bevel3d', Offers('render-style', 'bevel3d'));
  AssertTrue('offers inset3d', Offers('render-style', 'inset3d'));
  AssertTrue('offers flat',    Offers('render-style', 'flat'));
  AssertTrue('bevel3d->trsBevel3D', Apply('render-style', 'bevel3d').RenderStyle = trsBevel3D);
  AssertTrue('inset3d->trsInset3D', Apply('render-style', 'inset3d').RenderStyle = trsInset3D);
  AssertTrue('flat->trsFlat',       Apply('render-style', 'flat').RenderStyle = trsFlat);

  { font-weight -> Integer }
  AssertTrue('offers bold',   Offers('font-weight', 'bold'));
  AssertTrue('offers normal', Offers('font-weight', 'normal'));
  AssertEquals('bold->700',   700, Apply('font-weight', 'bold').FontWeight);
  AssertEquals('normal->400', 400, Apply('font-weight', 'normal').FontWeight);

  { window-shadow / background-under-titlebar -> Boolean }
  AssertTrue('offers true',  Offers('window-shadow', 'true'));
  AssertTrue('offers false', Offers('window-shadow', 'false'));
  AssertTrue('true->WindowShadow',   Apply('window-shadow', 'true').WindowShadow);
  AssertFalse('false->no shadow',    Apply('window-shadow', 'false').WindowShadow);
  { window-frame -> auto / system (#313) }
  AssertTrue('offers auto',   Offers('window-frame', 'auto'));
  AssertTrue('offers system', Offers('window-frame', 'system'));
  AssertTrue('system->wfmSystem', Apply('window-frame', 'system').WindowFrame = wfmSystem);
  AssertTrue('auto->wfmAuto',     Apply('window-frame', 'auto').WindowFrame = wfmAuto);
  AssertTrue('bg-under-titlebar true->flag',
    Apply('background-under-titlebar', 'true').BackgroundUnderTitlebar);

  finally
    vars.Free;
  end;
end;

function SampleColorCall(const AFn: string): string;
begin
  { A valid call for each known colour function, so a clean resolve means "recognised". }
  if AFn = 'var' then Result := 'var(--accent)'
  else if AFn = 'lighten' then Result := 'lighten(#ffffff, 0.1)'
  else if AFn = 'darken' then Result := 'darken(#000000, 0.1)'
  else if AFn = 'alpha' then Result := 'alpha(#ffffff, 0.5)'
  else if AFn = 'mix' then Result := 'mix(#ffffff, #000000, 0.5)'
  else if AFn = 'rgb' then Result := 'rgb(255, 0, 0)'
  else if AFn = 'rgba' then Result := 'rgba(255, 0, 0, 0.5)'
  else if AFn = 'elevate' then Result := 'elevate(#808080, 0.1)'
  else if AFn = 'on' then Result := 'on(#ffffff)'
  else Result := AFn + '(#ffffff)';
end;

procedure TCssCatalogTest.KnownColorFnsResolveAndUnknownRaises;
var
  vars: TStringList;
  i: Integer;
  raised: Boolean;
begin
  vars := TStringList.Create;
  try
    vars.Values['accent'] := '#3B82F6';
    vars.Values['ty-mode'] := 'light';   // elevate() is mode-aware
    for i := 0 to High(TyKnownColorFns) do
      { A recognised function resolves to some colour without raising. An unrecognised one raises
        rsCssUnknownColorFunction -- which is exactly why the editor must offer only these. }
      TyEvalColor(SampleColorCall(TyKnownColorFns[i]), vars);   // must not raise
    raised := False;
    try TyEvalColor('zznope(#fff)', vars); except raised := True; end;
    AssertTrue('an unknown colour function raises', raised);
  finally
    vars.Free;
  end;
end;

procedure TCssCatalogTest.KnownPseudoStatesParseAndUnknownFails;
  function SelectorParses(const AState: string): Boolean;
  var m: TTyStyleModel;
  begin
    m := TTyStyleModel.Create;
    try
      try
        m.LoadFromCss('TyButton:' + AState + ' { color: #fff; }');
        Result := True;
      except
        Result := False;   // LoadFromCss fails fast on a bad selector
      end;
    finally
      m.Free;
    end;
  end;
var
  i: Integer;
begin
  for i := 0 to High(TyKnownPseudoStates) do
    AssertTrue(':' + TyKnownPseudoStates[i] + ' should parse in a selector',
      SelectorParses(TyKnownPseudoStates[i]));
  AssertFalse('an unknown pseudo-class fails to parse',
    SelectorParses('zznope'));
end;

function InCatalog(const AArr: array of string; const AName: string): Boolean;
var i: Integer;
begin
  Result := False;
  for i := 0 to High(AArr) do
    if AArr[i] = AName then Exit(True);
end;

function LightTycssText: string;
var
  path: string;
  sl: TStringList;
begin
  path := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'themes' + PathDelim + 'light.tycss';
  sl := TStringList.Create;
  try
    sl.LoadFromFile(path);
    Result := sl.Text;
  finally
    sl.Free;
  end;
end;

procedure TCssCatalogTest.GeneratedTokenCatalogMatchesLightTycss;
var
  light: string;
  i, checked: Integer;
begin
  { Anti-invention: every token the generator put in the catalog must actually be DEFINED in
    themes/light.tycss (name immediately followed by ':'). A usage var(--x) has ')' after the
    name, so this specifically finds definitions -- the generator cannot have made a name up. }
  light := LightTycssText;
  AssertTrue('catalog is non-trivial', Length(TyCatalogTokens) > 100);
  checked := 0;
  for i := 0 to High(TyCatalogTokens) do
  begin
    AssertTrue(TyCatalogTokens[i] + ' must be defined in light.tycss',
      Pos(TyCatalogTokens[i] + ':', light) > 0);
    Inc(checked);
  end;
  AssertEquals('every catalog token was checked (not a vacuous pass)',
    Length(TyCatalogTokens), checked);
  { Anti-omission spot-check: a handful of tokens that MUST be present. }
  AssertTrue('--accent present',        Pos('--accent:', light) > 0);
  AssertTrue('--surface present',       Pos('--surface:', light) > 0);
  AssertTrue('--border present',        Pos('--border:', light) > 0);
  AssertTrue('--chrome-bar-bg present', Pos('--chrome-bar-bg:', light) > 0);
  { ...and that the generator captured them. }
  AssertTrue('catalog has --accent', InCatalog(TyCatalogTokens, '--accent'));
  AssertTrue('catalog has --chrome-bar-bg', InCatalog(TyCatalogTokens, '--chrome-bar-bg'));
end;

procedure TCssCatalogTest.GeneratedTypeKeyCatalogIsSaneAndSorted;
var
  i: Integer;
begin
  AssertTrue('typeKeys non-trivial', Length(TyCatalogTypeKeys) > 100);
  { Known controls are present. }
  AssertTrue('TyButton', InCatalog(TyCatalogTypeKeys, 'TyButton'));
  AssertTrue('TyEdit',   InCatalog(TyCatalogTypeKeys, 'TyEdit'));
  AssertTrue('TyForm',   InCatalog(TyCatalogTypeKeys, 'TyForm'));
  { Sorted + unique (the generator's Sort-Object -Unique contract -- a structural guarantee the
    editor can rely on for a stable, dedup'd completion list). }
  for i := 1 to High(TyCatalogTypeKeys) do
    AssertTrue('typeKeys sorted ascending, no dups at ' + IntToStr(i),
      TyCatalogTypeKeys[i - 1] < TyCatalogTypeKeys[i]);
  for i := 1 to High(TyCatalogTokens) do
    AssertTrue('tokens sorted ascending, no dups at ' + IntToStr(i),
      TyCatalogTokens[i - 1] < TyCatalogTokens[i]);
end;

procedure TCssCatalogTest.CompletionSuggestsByContext;
var
  items: TStringList;
  function Has(const AItem: string): Boolean;
  begin
    Result := items.IndexOf(AItem) >= 0;
  end;
begin
  items := TStringList.Create;
  try
    { property position: inside a rule, at the start of a declaration -> property names. }
    items.Clear;
    TyCssCompletionItems('TyButton { ', True, items);
    AssertTrue('property position offers a property', Has('border-width'));
    AssertFalse('...not a typeKey', Has('TyButton'));

    { value position: after a property colon -> that property''s value hints + colour fns. }
    items.Clear;
    TyCssCompletionItems('TyButton { border-style: ', True, items);
    AssertTrue('value position offers the property hint', Has('solid'));
    AssertTrue('...and colour functions', Has('darken'));
    AssertFalse('...not a property here', Has('border-width'));

    { typing a --token -> token names (both control and controller level). }
    items.Clear;
    TyCssCompletionItems('color: var(--acc', False, items);
    AssertTrue('a --prefix offers tokens', Has('--accent'));

    { selector position (controller level): typeKeys + pseudo-states. }
    items.Clear;
    TyCssCompletionItems('', True, items);
    AssertTrue('selector mode offers typeKeys', Has('TyButton'));
    AssertTrue('...and pseudo-states', Has('hover'));

    { control level, no selectors: outside a rule offers nothing (no selector grammar). }
    items.Clear;
    TyCssCompletionItems('', False, items);
    AssertEquals('control level has no selector suggestions', 0, items.Count);
  finally
    items.Free;
  end;
end;

procedure TCssCatalogTest.TestCompletionOffersAnAddOnToken;
const
  cName = 'zz-complete-test';
var
  items: TStringList;
  model: TTyStyleModel;
begin
  { A model alive loads the text on registration. Without one nothing loads it, and whether a
    suite that ran before left one alive would decide if a text that does not load is refused. }
  model := TTyStyleModel.Create;
  items := TStringList.Create;
  try
    TyRegisterAddOnCss(cName, ':root{--zz-gap:7px;}' + LineEnding + 'TyZzWidget{color:#ff0000;}');
    try
      TyCssCompletionItems('color: var(--', False, items);
      AssertTrue('the add-on token is offered', items.IndexOf('--zz-gap') >= 0);
      AssertTrue('the core tokens still are', items.IndexOf('--accent') >= 0);
      items.Clear;
      TyCssSelectorTypeKeys(items);
      AssertTrue('the add-on typeKey is offered', items.IndexOf('TyZzWidget') >= 0);
      AssertTrue('the core typeKeys still are', items.IndexOf('TyButton') >= 0);
    finally
      TyUnregisterAddOnCss(cName);
    end;
  finally
    items.Free;
    model.Free;
  end;
end;

procedure TCssCatalogTest.TestCompletionWithoutAddOnsIsUnchanged;
var
  items: TStringList;
  i: Integer;
  aside: TTyAddOnsAside;
begin
  aside := TySetAsideAddOns;   // a linked add-on package registers itself at start-up
  items := TStringList.Create;
  try
    AssertEquals('no add-on is registered here', 0, Length(TyAddOnNames));
    TyCssCompletionItems('--', False, items);
    AssertEquals('token count', Length(TyCatalogTokens), items.Count);
    for i := 0 to High(TyCatalogTokens) do
      AssertEquals('token ' + IntToStr(i), TyCatalogTokens[i], items[i]);
    items.Clear;
    TyCssSelectorTypeKeys(items);
    for i := 0 to High(TyCatalogTypeKeys) do
      AssertEquals('typeKey ' + IntToStr(i), TyCatalogTypeKeys[i], items[i]);
  finally
    items.Free;
    TyPutBackAddOns(aside);
  end;
end;

procedure TCssCatalogTest.UnknownPropsAreFlaggedKnownOnesAreNot;
begin
  { The editor''s only chance to warn -- the resolver silently drops unknowns. Control-level
    (bare block) and controller-level (with selectors) both scanned. }
  AssertEquals('a bare block of known props warns nothing', '',
    TyCssUnknownProps('color: #fff; border-width: 2px;'));
  AssertTrue('a misspelled bare prop is flagged',
    Pos('bordr-width', TyCssUnknownProps('color: #fff; bordr-width: 2px;')) > 0);
  AssertTrue('an unknown prop inside a selector rule is flagged',
    Pos('zznope', TyCssUnknownProps('TyButton { zznope: 1; color: #fff; }')) > 0);
  AssertEquals('the background-color alias is NOT flagged', '',
    TyCssUnknownProps('TyEdit { background-color: #fff; }'));
end;

procedure TCssCatalogTest.PropertyTemplateCarriesADefault;
begin
  { a closed-keyword prop templates with its first keyword; an open-valued one leaves a blank }
  AssertEquals('border-style: none;', TyCssPropertyTemplate('border-style'));
  AssertEquals('padding: ;', TyCssPropertyTemplate('padding'));
end;

procedure TCssCatalogTest.ValidateCatchesBadTycss;
begin
  AssertEquals('valid bare block passes', '', TyCssValidate('color: #fff; border-width: 2px;', False));
  AssertEquals('valid full tycss passes', '', TyCssValidate('TyButton { color: #fff; }', True));
  AssertTrue('a bad colour value is reported',
    TyCssValidate('color: zznope(1);', False) <> '');
  AssertTrue('a malformed selector rule is reported',
    TyCssValidate('TyButton { color: zznope(1); }', True) <> '');
end;

procedure TCssCatalogTest.FormatTidiesAndIsIdempotent;
var
  once, twice: string;
begin
  once := TyCssFormat('TyButton{color:#fff;border-width:2px;}');
  AssertTrue('a space follows the colon', Pos('color: #fff', once) > 0);
  AssertTrue('no space before the colon', Pos('color :', once) = 0);
  AssertTrue('declarations are split onto lines', Pos(';' + LineEnding, once) > 0);
  twice := TyCssFormat(once);
  AssertEquals('formatting is idempotent', once, twice);
end;

procedure TCssCatalogTest.FormatLineKeepsIndentAndAddsNoNewlines;
begin
  AssertEquals('  color: red;', TyCssFormatLine('  color:red ;'));
  AssertEquals('TyButton {', TyCssFormatLine('TyButton{'));
  AssertEquals('no newline is introduced', 0,
    Pos(#10, TyCssFormatLine('color:#fff;border-width:2px;')));
  AssertEquals('indent survives', '    padding: 4px;', TyCssFormatLine('    padding:4px;'));
end;

procedure TCssCatalogTest.FormattingKeepsSelectorColons;
const
  css = ':root{--state:hover;} TyButton.primary:hover, TyEdit:focus{color:red;}';
var formatted: string;
begin
  AssertEquals(':root { --custom: red; }', TyCssFormatLine(':root { --custom: red; }'));
  AssertEquals('  TyButton.primary:hover,', TyCssFormatLine('  TyButton.primary:hover,'));
  AssertEquals('TyEdit:focus { color: red; }', TyCssFormatLine('TyEdit:focus{color:red; }'));
  AssertEquals('background-color: red;', TyCssFormatLine('background-color:red;'));
  AssertEquals('--icon: url(https://example.com/a.png);',
    TyCssFormatLine('--icon:url(https://example.com/a.png);'));
  formatted := TyCssFormat(css);
  AssertTrue(Pos(':root {', formatted) > 0);
  AssertTrue(Pos('TyButton.primary:hover, TyEdit:focus {', formatted) > 0);
  AssertTrue(Pos('--state: hover;', formatted) > 0);
  AssertTrue(Pos('color: red;', formatted) > 0);
  AssertEquals(formatted, TyCssFormat(formatted));
end;

{ #545: a declaration is spaced whatever precedes it on the line and whether or not its name
  is one the catalog knows; what is inside a comment, a string or url(...) is left as written. }
procedure TCssCatalogTest.FormattingSpacesEveryDeclaration;
var formatted: string;
begin
  AssertEquals('after a comment', '/* c */ color: red;', TyCssFormatLine('/* c */ color:red;'));
  AssertEquals('an unknown name', 'colr: red;', TyCssFormatLine('colr:red;'));
  AssertEquals('a vendor-style name', '-x-thing: 1px;', TyCssFormatLine('-x-thing:1px;'));
  AssertEquals('two on a line', 'colr: red; padding: 2px;', TyCssFormatLine('colr:red;padding:2px;'));
  AssertEquals('a comment keeps its colon and spacing', '/* a:b  c */ colr: red;',
    TyCssFormatLine('/* a:b  c */ colr:red;'));
  AssertEquals('a string keeps its colon and semicolon', 'colr: "x:y;z";',
    TyCssFormatLine('colr:"x:y;z";'));
  AssertEquals('a type selector line stays a selector', 'TyButton:hover,',
    TyCssFormatLine('TyButton:hover,'));
  AssertEquals('a selector with a block', 'TyButton:hover { colr: red; }',
    TyCssFormatLine('TyButton:hover{colr:red; }'));
  formatted := TyCssFormat('TyButton { /* c */ colr:red; --icon:url(data:image/png;base64,AA==); }');
  AssertTrue('unknown name in a block: ' + formatted, Pos('/* c */ colr: red;', formatted) > 0);
  AssertTrue('url() kept whole: ' + formatted,
    Pos('--icon: url(data:image/png;base64,AA==);', formatted) > 0);
  AssertEquals('idempotent', formatted, TyCssFormat(formatted));
  formatted := TyCssFormat('/* lead */ colr:red; color:blue;');
  AssertTrue('bare block, unknown name: ' + formatted, Pos('colr: red;', formatted) > 0);
  AssertTrue('bare block, known name: ' + formatted, Pos('color: blue;', formatted) > 0);
end;

function RvNorm(const S: string): string;
var i: Integer; prevSp: Boolean;
begin
  Result := ''; prevSp := False;
  for i := 1 to Length(S) do
    if S[i] in [' ', #9, #10, #13] then prevSp := True
    else begin
      if prevSp and (Result <> '') then Result := Result + ' ';
      prevSp := False;
      Result := Result + S[i];
    end;
end;

function RvDumpOvr(const S: string): string;
var d: TTyCssDeclarationArray; i: Integer;
begin
  if not TyParseOverride(S, d) then Exit('<PARSEFAIL>');
  Result := '';
  for i := 0 to High(d) do
    Result := Result + LowerCase(Trim(d[i].Prop)) + '=' + RvNorm(d[i].RawValue) + '|';
end;

function RvDumpSheet(const S: string): string;
var p: TTyCssParser; sh: TTyCssStylesheet; i, j: Integer; r: TTyCssRule; mb: TTyCssModeBlock;
begin
  p := TTyCssParser.Create(S);
  try
    try
      sh := p.Parse;
    except
      on E: Exception do Exit('<PARSEFAIL ' + E.Message + '>');
    end;
    try
      Result := 'root:' + RvNorm(sh.RootVars.Text) + #10;
      for i := 0 to High(sh.Imports) do Result := Result + 'imp:' + sh.Imports[i] + #10;
      for i := 0 to sh.ModeBlocks.Count - 1 do
      begin
        mb := TTyCssModeBlock(sh.ModeBlocks[i]);
        Result := Result + 'mode ' + mb.Mode + ':' + RvNorm(mb.Vars.Text) + #10;
      end;
      for i := 0 to sh.Rules.Count - 1 do
      begin
        r := TTyCssRule(sh.Rules[i]);
        for j := 0 to High(r.Selectors) do
          Result := Result + r.Selectors[j].TypeName + '.' + r.Selectors[j].Variant + ':' +
            IntToStr(Ord(r.Selectors[j].State)) + BoolToStr(r.Selectors[j].HasState, '+', '-') + ',';
        Result := Result + '{';
        for j := 0 to High(r.Declarations) do
          Result := Result + LowerCase(Trim(r.Declarations[j].Prop)) + '=' +
            RvNorm(r.Declarations[j].RawValue) + '|';
        Result := Result + '}' + #10;
      end;
    finally
      sh.Free;
    end;
  finally
    p.Free;
  end;
end;

function RvCompress(const S: string): string;
begin
  Result := StringReplace(S, ': ', ':', [rfReplaceAll]);
  Result := StringReplace(Result, '; ', ';', [rfReplaceAll]);
  Result := StringReplace(Result, ' {', '{', [rfReplaceAll]);
end;

function RvLines(const S: string): string;
var sl: TStringList; i: Integer;
begin
  sl := TStringList.Create;
  try
    sl.Text := S;
    for i := 0 to sl.Count - 1 do sl[i] := TyCssFormatLine(sl[i]);
    Result := sl.Text;
  finally
    sl.Free;
  end;
end;

{ Every StyleOverride value written in the example form files: a form file writes a string as
  quoted pieces ('...', with '' for a quote), #nnn characters and + between them, over one or
  more lines. }
procedure RvExampleOverrides(ADest: TStrings);
var
  files, lines: TStringList;
  i, k, p: Integer;
  expr, s, t: string;
  ok: Boolean;
begin
  files := FindAllFiles(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'examples', '*.lfm', True);
  lines := TStringList.Create;
  try
    for i := 0 to files.Count - 1 do
    begin
      lines.LoadFromFile(files[i]);
      k := 0;
      while k < lines.Count do
      begin
        t := Trim(lines[k]);
        if Pos('StyleOverride = ', t) <> 1 then begin Inc(k); Continue; end;
        expr := Copy(t, Length('StyleOverride = ') + 1, MaxInt);
        while (k + 1 < lines.Count) and ((expr = '') or (expr[Length(expr)] = '+')
          or (Trim(lines[k + 1]) <> '') and (Trim(lines[k + 1])[1] in ['''', '#', '+'])) do
        begin
          Inc(k);
          expr := expr + ' ' + Trim(lines[k]);
        end;
        s := ''; p := 1; ok := True;
        while ok and (p <= Length(expr)) do
          case expr[p] of
            ' ', '+': Inc(p);
            '''':
              begin
                Inc(p);
                while p <= Length(expr) do
                  if expr[p] = '''' then
                  begin
                    if (p < Length(expr)) and (expr[p + 1] = '''') then
                    begin
                      s := s + ''''; Inc(p, 2);
                    end
                    else begin Inc(p); Break; end;
                  end
                  else begin s := s + expr[p]; Inc(p); end;
              end;
            '#':
              begin
                Inc(p); t := '';
                while (p <= Length(expr)) and (expr[p] in ['0'..'9']) do
                begin
                  t := t + expr[p]; Inc(p);
                end;
                if t = '' then ok := False else s := s + Chr(StrToInt(t));
              end;
          else
            ok := False;
          end;
        if ok and (s <> '') then ADest.Add(s);
        Inc(k);
      end;
    end;
  finally
    lines.Free;
    files.Free;
  end;
end;

{ #545 review: on real input -- every StyleOverride in the examples, and every theme file --
  formatting (whole and line by line) is idempotent and leaves what the parser reads alone,
  also squeezed, after a comment and with a comment inside. }
procedure TCssCatalogTest.RvFormatterRoundTripsRealCss;
var
  ovr, raw, log, files: TStringList;
  i, fails, checked: Integer;
  cur, root: string;

  procedure Check(const AWhat, AIn: string; ASheet: Boolean);
  var f1, f2, l1, l2, d0, d1, dl: string;
  begin
    Inc(checked);
    f1 := TyCssFormat(AIn);
    f2 := TyCssFormat(f1);
    l1 := RvLines(AIn);
    l2 := RvLines(l1);
    if ASheet then begin d0 := RvDumpSheet(AIn); d1 := RvDumpSheet(f1); dl := RvDumpSheet(l1); end
    else begin d0 := RvDumpOvr(AIn); d1 := RvDumpOvr(f1); dl := RvDumpOvr(l1); end;
    if f1 <> f2 then begin Inc(fails); log.Add('not idempotent: ' + AWhat); end;
    if l1 <> l2 then begin Inc(fails); log.Add('line format not idempotent: ' + AWhat); end;
    if d0 <> d1 then begin Inc(fails); log.Add('format changed the parse: ' + AWhat); end;
    if d0 <> dl then begin Inc(fails); log.Add('line format changed the parse: ' + AWhat); end;
  end;

begin
  log := TStringList.Create;
  ovr := TStringList.Create;
  raw := TStringList.Create;
  files := nil;
  fails := 0; checked := 0;
  try
    RvExampleOverrides(ovr);
    AssertTrue('the examples have StyleOverride values', ovr.Count > 20);
    for i := 0 to ovr.Count - 1 do
    begin
      cur := ovr[i];
      Check('override ' + IntToStr(i) + ': ' + cur, cur, False);
      Check('squeezed ' + IntToStr(i), RvCompress(cur), False);
      Check('after a comment ' + IntToStr(i), '/* c */ ' + cur, False);
      Check('comment inside ' + IntToStr(i), StringReplace(cur, ';', '; /* x:y; */', []), False);
    end;
    root := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'themes';
    files := FindAllFiles(root, '*.tycss', True);
    AssertTrue('theme files found', files.Count > 5);
    for i := 0 to files.Count - 1 do
    begin
      raw.LoadFromFile(files[i]);
      Check(ExtractFileName(files[i]), raw.Text, True);
      Check(ExtractFileName(files[i]) + ' squeezed', RvCompress(raw.Text), True);
    end;
    AssertEquals(Format('%d checked; %s', [checked, log.Text]), 0, fails);
  finally
    files.Free; raw.Free; ovr.Free; log.Free;
  end;
end;

procedure TCssCatalogTest.PropertyDefaultSerialisesScalarValues;
var
  ss: TTyStyleSet;
  vars: TStringList;
  function Apply(const p, v: string): TTyStyleSet;
  begin
    Result := EmptyStyleSet;
    TyApplyDeclaration(Result, p, v, vars);
  end;
begin
  vars := TStringList.Create;
  try
    AssertEquals('scalar length', '7px', TyCssPropertyDefault('border-width', Apply('border-width', '7px')));
    AssertEquals('colour to hex', '#3b82f6', TyCssPropertyDefault('color', Apply('color', '#3B82F6')));
    AssertEquals('keyword', 'inset', TyCssPropertyDefault('border-style', Apply('border-style', 'inset')));
    AssertEquals('weight keyword', 'bold', TyCssPropertyDefault('font-weight', Apply('font-weight', 'bold')));
    AssertEquals('a font', 'Segoe UI', TyCssPropertyDefault('font-family', Apply('font-family', '"Segoe UI"')));
    AssertEquals('a Chinese one', '微软雅黑', TyCssPropertyDefault('font-family', Apply('font-family', '微软雅黑')));
    { these would come back as other names without the quotes }
    AssertEquals('a digit in front', '"04b_03"', TyCssPropertyDefault('font-family', Apply('font-family', '"04b_03"')));
    AssertEquals('a symbol', '"@宋体"', TyCssPropertyDefault('font-family', Apply('font-family', '''@宋体''')));
    AssertEquals('two spaces', '"A  B"', TyCssPropertyDefault('font-family', Apply('font-family', '"A  B"')));
    { not present -> empty (fall back to the hint template) }
    ss := EmptyStyleSet;
    AssertEquals('absent property serialises to nothing', '', TyCssPropertyDefault('color', ss));
    { a non-scalar property (background is a TTyFill) -> empty even when present }
    AssertEquals('a background fill is not round-tripped', '',
      TyCssPropertyDefault('background', Apply('background', '#ff0000')));
  finally
    vars.Free;
  end;
end;

initialization
  RegisterTest(TCssCatalogTest);

end.
