unit test.style.inactive;
{$mode objfpc}{$H+}

{ #567 (style-system half). The :inactive pseudo-state: a deactivated window is stylable
  (`TyTitleBar:inactive { color: ... }`). tysInactive is appended LAST to TTyState so the old
  ordinals keep, and it is applied FIRST among the states, so a later state (hover, focus,
  active, selected, disabled) still wins over it -- in the plain Type:state / Type.variant:state
  layer path and in the typeKey-chain tier path alike. A theme without an :inactive rule
  resolves [tysInactive] exactly as []. Headless. }

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  tyControls.Types, tyControls.StyleModel;

type
  TInactiveStateTest = class(TTestCase)
  private
    function Ink(const ACss, AKey, AClass: string; AStates: TTyStateSet): string;
  published
    procedure TestOldOrdinalsKeep;
    procedure TestInactiveRuleAppliesOnlyWhenInactive;
    procedure TestEveryOtherStateWinsOverInactive;
    procedure TestVariantInactiveReachesOnlyItsClass;
    procedure TestVariantStateStillWinsOverVariantInactive;
    procedure TestChainChildInactiveLosesToParentHover;
    procedure TestChainChildInactiveApplies;
    procedure TestThemeWithoutInactiveRuleIsUnchanged;
    procedure TestMemoSeparatesInactiveFromNone;
    procedure TestUnknownStateStillRaises;
    procedure TestLintNamesInactive;
  end;

implementation

uses
  tyControls.Controller, tyControls.BuiltinThemes, tyControls.BuiltinThemeData,
  tyControls.Css.Parser, tyControls.ThemeLint;

function Hex6(C: TTyColor): string;
begin
  Result := '#' + IntToHex(TyRedOf(C), 2) + IntToHex(TyGreenOf(C), 2) + IntToHex(TyBlueOf(C), 2);
end;

{ Every field a paint reads, as text: two sets are equal when their texts are. }
function StyleText(const S: TTyStyleSet): string;
var
  p: TTyProp;
begin
  Result := '[';
  for p := Low(TTyProp) to High(TTyProp) do
    if p in S.Present then Result := Result + IntToStr(Ord(p)) + ',';
  Result := Result + '] bg=' + IntToStr(Ord(S.Background.Kind)) + '/' + IntToHex(Cardinal(S.Background.Color), 8)
    + '/' + IntToHex(Cardinal(S.Background.GradFrom), 8) + '>' + IntToHex(Cardinal(S.Background.GradTo), 8)
    + ' txt=' + IntToHex(Cardinal(S.TextColor), 8) + ' bd=' + IntToHex(Cardinal(S.BorderColor), 8)
    + '/' + IntToStr(S.BorderWidth) + '/' + IntToStr(Ord(S.BorderStyle)) + '/' + IntToStr(Ord(S.RenderStyle))
    + ' rad=' + IntToStr(S.BorderRadius) + '/' + IntToStr(S.Radius.TL) + ',' + IntToStr(S.Radius.TR)
    + ',' + IntToStr(S.Radius.BR) + ',' + IntToStr(S.Radius.BL)
    + ' pad=' + IntToStr(S.Padding.Left) + ',' + IntToStr(S.Padding.Top) + ','
    + IntToStr(S.Padding.Right) + ',' + IntToStr(S.Padding.Bottom)
    + ' fnt=' + S.FontName + '/' + IntToStr(S.FontSize) + '/' + IntToStr(S.FontWeight)
    + ' op=' + IntToStr(Round(S.Opacity * 1000))
    + ' sh=' + IntToHex(Cardinal(S.ShadowColor), 8) + '/' + IntToStr(S.ShadowBlur) + '/'
    + IntToStr(S.ShadowOffset.X) + ',' + IntToStr(S.ShadowOffset.Y)
    + ' ol=' + IntToHex(Cardinal(S.OutlineColor), 8) + '/' + IntToStr(S.OutlineWidth) + '/' + IntToStr(S.OutlineOffset)
    + ' win=' + BoolToStr(S.BackgroundUnderTitlebar, True) + BoolToStr(S.WindowShadow, True)
    + IntToStr(Ord(S.WindowFrame));
end;

function TInactiveStateTest.Ink(const ACss, AKey, AClass: string; AStates: TTyStateSet): string;
var
  m: TTyStyleModel;
begin
  m := TTyStyleModel.Create;
  try
    m.LoadFromCss(ACss);
    Result := Hex6(m.ResolveStyle(AKey, AClass, AStates).TextColor);
  finally
    m.Free;
  end;
end;

{ Catches: tysInactive inserted anywhere but last (shifts an old ordinal; the golden baseline and
  every persisted ordinal would move). }
procedure TInactiveStateTest.TestOldOrdinalsKeep;
begin
  AssertEquals('tysNormal', 0, Ord(tysNormal));
  AssertEquals('tysHover', 1, Ord(tysHover));
  AssertEquals('tysActive', 2, Ord(tysActive));
  AssertEquals('tysFocused', 3, Ord(tysFocused));
  AssertEquals('tysDisabled', 4, Ord(tysDisabled));
  AssertEquals('tysSelected', 5, Ord(tysSelected));
  AssertEquals('tysInactive is the seventh, last member', 6, Ord(tysInactive));
  AssertTrue('and nothing after it', High(TTyState) = tysInactive);
end;

{ Catches: :inactive not parsed (raises), tysInactive missing from cStateOrder (the rule never
  applies), or an :inactive rule applied without the state (would give #111111 for []). }
procedure TInactiveStateTest.TestInactiveRuleAppliesOnlyWhenInactive;
const
  css = 'T:inactive { color: #111111; } T { color: #999999; }';
begin
  AssertEquals('inactive', '#111111', Ink(css, 'T', '', [tysInactive]));
  AssertEquals('not inactive', '#999999', Ink(css, 'T', '', []));
  AssertEquals('another state alone does not bring :inactive', '#999999', Ink(css, 'T', '', [tysHover]));
end;

{ Catches: inactive ordered after any of the five other states in cStateOrder (that state would
  lose to inactive), and a source-order decision (each pair is written both ways). }
procedure TInactiveStateTest.TestEveryOtherStateWinsOverInactive;
const
  cNames: array[0..4] of string = ('hover', 'disabled', 'active', 'focus', 'selected');
  cStates: array[0..4] of TTyState = (tysHover, tysDisabled, tysActive, tysFocused, tysSelected);
var
  i: Integer;
  a, b: string;
begin
  for i := 0 to High(cNames) do
  begin
    a := 'T:inactive { color: #111111; } T:' + cNames[i] + ' { color: #222222; }';
    b := 'T:' + cNames[i] + ' { color: #222222; } T:inactive { color: #111111; }';
    AssertEquals(':' + cNames[i] + ' wins, inactive written first', '#222222',
      Ink(a, 'T', '', [tysInactive, cStates[i]]));
    AssertEquals(':' + cNames[i] + ' wins, inactive written last', '#222222',
      Ink(b, 'T', '', [tysInactive, cStates[i]]));
    AssertEquals(':' + cNames[i] + ' absent: inactive shows', '#111111',
      Ink(b, 'T', '', [tysInactive]));
  end;
end;

{ Catches: the Type.variant:state cell not visited for tysInactive, or matched without the class. }
procedure TInactiveStateTest.TestVariantInactiveReachesOnlyItsClass;
const
  css = 'T { color: #999999; } T.v:inactive { color: #333333; }';
begin
  AssertEquals('StyleClass v, inactive', '#333333', Ink(css, 'T', 'v', [tysInactive]));
  AssertEquals('StyleClass among others', '#333333', Ink(css, 'T', 'w v', [tysInactive]));
  AssertEquals('no StyleClass', '#999999', Ink(css, 'T', '', [tysInactive]));
  AssertEquals('another StyleClass', '#999999', Ink(css, 'T', 'w', [tysInactive]));
  AssertEquals('StyleClass v, active window', '#999999', Ink(css, 'T', 'v', []));
end;

{ Catches: inactive applied after hover in the variant path (T.v:inactive would beat T:hover). }
procedure TInactiveStateTest.TestVariantStateStillWinsOverVariantInactive;
const
  css = 'T.v:inactive { color: #111111; } T:hover { color: #222222; }';
begin
  AssertEquals('T:hover beats T.v:inactive', '#222222', Ink(css, 'T', 'v', [tysInactive, tysHover]));
end;

{ The typeKey-chain tier path (cTierStates / cTierCount). A child's :inactive is an earlier tier
  than the parent's :hover, so the parent's hover stays.
  Catches: inactive placed after hover in cTierStates (the child's inactive would win). }
procedure TInactiveStateTest.TestChainChildInactiveLosesToParentHover;
const
  css = 'TInParent:hover { color: #222222; } TInChild:inactive { color: #111111; }';
begin
  TyRegisterTypeKeyParent('TInChild', 'TInParent');
  try
    AssertEquals('parent :hover beats child :inactive', '#222222',
      Ink(css, 'TInChild', '', [tysInactive, tysHover]));
  finally
    TyUnregisterTypeKeyParent('TInChild');
  end;
end;

{ Catches: tysInactive missing from cTierStates or cTierCount not raised (the child's :inactive
  tier is never visited, the parent's plain colour shows). }
procedure TInactiveStateTest.TestChainChildInactiveApplies;
const
  css = 'TInParent { color: #999999; } TInParent:inactive { color: #444444; }'
    + ' TInChild:inactive { color: #111111; } TInChild.v:inactive { color: #555555; }';
begin
  TyRegisterTypeKeyParent('TInChild', 'TInParent');
  try
    AssertEquals('child :inactive', '#111111', Ink(css, 'TInChild', '', [tysInactive]));
    AssertEquals('child .v:inactive', '#555555', Ink(css, 'TInChild', 'v', [tysInactive]));
    AssertEquals('child, active window: the parent plain rule', '#999999', Ink(css, 'TInChild', '', []));
    AssertEquals('parent :inactive on the root', '#444444', Ink(css, 'TInParent', '', [tysInactive]));
  finally
    TyUnregisterTypeKeyParent('TInChild');
  end;
end;

{ Catches: tysInactive mapped onto an existing state (e.g. resolved as :disabled or :selected), or
  any side effect of the new member on a theme that never names it. }
procedure TInactiveStateTest.TestThemeWithoutInactiveRuleIsUnchanged;
const
  cKeys: array[0..2] of string = ('TyButton', 'TyTitleBar', 'TyForm');
var
  c: TTyStyleController;
  skins: TStringArray;
  themes: array[0..1] of string;
  t, k: Integer;
  a, b: string;
begin
  TyRegisterBuiltinThemes;
  skins := TyBuiltinSkinNames;
  AssertTrue('there is a built-in skin', Length(skins) > 0);
  themes[0] := '';          // the default theme
  { #567: the OS-mimic skins (adwaita, the first by name, among them) now write :inactive on the
    title bar and its buttons; classic mimics no OS and does not }
  themes[1] := 'classic';
  for t := 0 to High(themes) do
  begin
    c := TTyStyleController.Create(nil);
    try
      if themes[t] <> '' then c.ThemeName := themes[t];
      for k := 0 to High(cKeys) do
      begin
        a := StyleText(c.Model.ResolveStyle(cKeys[k], '', [tysInactive]));
        b := StyleText(c.Model.ResolveStyle(cKeys[k], '', []));
        AssertEquals('theme "' + themes[t] + '" ' + cKeys[k], b, a);
        a := StyleText(c.Model.ResolveStyle(cKeys[k], '', [tysInactive, tysHover]));
        b := StyleText(c.Model.ResolveStyle(cKeys[k], '', [tysHover]));
        AssertEquals('theme "' + themes[t] + '" ' + cKeys[k] + ':hover', b, a);
      end;
      { the comparison can fail: a state the theme does write changes the text }
      AssertFalse('the fingerprint sees a state the theme writes',
        StyleText(c.Model.ResolveStyle('TyButton', '', [tysDisabled]))
        = StyleText(c.Model.ResolveStyle('TyButton', '', [])));
    finally
      c.Free;
    end;
  end;
end;

{ Catches: the resolve memo key not carrying tysInactive (the second or third answer would be the
  first one served again). }
procedure TInactiveStateTest.TestMemoSeparatesInactiveFromNone;
var
  m: TTyStyleModel;
begin
  m := TTyStyleModel.Create;
  try
    m.LoadFromCss('T:inactive { color: #111111; } T { color: #999999; }');
    AssertEquals('1st: inactive', '#111111', Hex6(m.ResolveStyle('T', '', [tysInactive]).TextColor));
    AssertEquals('2nd: none', '#999999', Hex6(m.ResolveStyle('T', '', []).TextColor));
    AssertEquals('3rd: inactive again', '#111111', Hex6(m.ResolveStyle('T', '', [tysInactive]).TextColor));
    AssertEquals('4th: none again', '#999999', Hex6(m.ResolveStyle('T', '', []).TextColor));
    AssertEquals('all seven states at once', '#111111', Hex6(m.ResolveStyle('T', '',
      [tysNormal, tysHover, tysActive, tysFocused, tysDisabled, tysSelected, tysInactive]).TextColor));
  finally
    m.Free;
  end;
end;

{ Catches: PseudoToState falling through to a state for an unknown name; :inactive missing from
  TyKnownPseudoStates (the editors' completion list). }
procedure TInactiveStateTest.TestUnknownStateStillRaises;
var
  m: TTyStyleModel;
  raised: Boolean;
  i: Integer;
  listed: Boolean;
begin
  m := TTyStyleModel.Create;
  try
    raised := False;
    try
      m.LoadFromCss('T:bogus { color: #111111; }');
    except
      on ETyCssError do raised := True;
    end;
    AssertTrue(':bogus raises ETyCssError', raised);
    m.LoadFromCss('T:INACTIVE { color: #111111; }');   // case-insensitive like the others
    AssertEquals(':INACTIVE parses', '#111111', Hex6(m.ResolveStyle('T', '', [tysInactive]).TextColor));
  finally
    m.Free;
  end;
  listed := False;
  for i := 0 to High(TyKnownPseudoStates) do
    if TyKnownPseudoStates[i] = 'inactive' then listed := True;
  AssertTrue('inactive is offered to editors', listed);
end;

{ ThemeLint's low-contrast message prints the selector through cStateName.
  Catches: cStateName missing 'inactive' or naming it as another state. }
procedure TInactiveStateTest.TestLintNamesInactive;
var
  w: TTyLintResult;
  i: Integer;
  found: Boolean;
  all: string;
begin
  w := TyLintCss('TyTitleBar:inactive { background: #111111; color: #131313; }');
  found := False;
  all := '';
  for i := 0 to High(w) do
  begin
    all := all + w[i] + ' | ';
    if Pos('low contrast on ''TyTitleBar:inactive''', w[i]) > 0 then found := True;
  end;
  AssertTrue('lint names :inactive: ' + all, found);
end;

initialization
  RegisterTest(TInactiveStateTest);
end.
