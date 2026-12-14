unit test.style.overridecache;
{$mode objfpc}{$H+}

{ #571. TTyOverrideCache: the parsed StyleOverride of one control, shared by TTyGraphicControl,
  TTyCustomControl and TTyFrame. It is parsed again when the text, the model or the model's
  ThemeVersion changes, and after Drop. Two models can have the same ThemeVersion (#543), so
  the model is part of the key.

  Whether a Resolve parsed again is seen through the gradient's stop array: every parse
  allocates a new one, a cached set hands out the same array. }

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  tyControls.Types, tyControls.StyleModel, tyControls.Controller, tyControls.Base,
  tyControls.Panel, tyControls.TyLabel, tyControls.Frame, tyControls.Form;

type
  TOverrideCacheTest = class(TTestCase)
  private
    FM1, FM2: TTyStyleModel;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure SameTextModelAndVersionDoesNotParseAgain;
    procedure AnotherModelWithTheSameVersionParsesAgain;
    procedure AThemeReloadParsesAgain;
    procedure ANewTextParsesAgain;
    procedure DropParsesAgain;
    procedure AZeroRecordIsEmpty;
    procedure ControlsAndFrameFollowAnEqualVersionMove;
  end;

implementation

const
  { The gradient's first stop is --x: its colour says which theme the set was parsed
    against, its array says which parse it came from. }
  cOvr = 'background: linear-gradient(90deg, var(--x), #000000);';
  cRed = $FF0000;
  cGreen = $00FF00;
  cBlue = $0000FF;

type
  TCachePanel = class(TTyPanel);
  TCacheLabel = class(TTyLabel);
  TCacheFrame = class(TTyFrame);

function FirstStop(const S: TTyStyleSet): Integer;
begin
  if Length(S.Background.GradStops) = 0 then Exit(-1);
  Result := Integer(S.Background.GradStops[0].Color and $FFFFFF);
end;

function Stops(const S: TTyStyleSet): Pointer;
begin
  Result := Pointer(S.Background.GradStops);
end;

procedure TOverrideCacheTest.SetUp;
begin
  FM1 := TTyStyleModel.Create;
  FM2 := TTyStyleModel.Create;
  FM1.LoadFromCss(':root { --x: #FF0000; }');
  FM2.LoadFromCss(':root { --x: #00FF00; }');
end;

procedure TOverrideCacheTest.TearDown;
begin
  FM1.Free;
  FM2.Free;
end;

procedure TOverrideCacheTest.SameTextModelAndVersionDoesNotParseAgain;
var
  c: TTyOverrideCache;
  a, b: TTyStyleSet;
begin
  c := Default(TTyOverrideCache);
  a := c.Resolve(FM1, cOvr);
  b := c.Resolve(FM1, cOvr);
  AssertEquals('m1''s colour', cRed, FirstStop(a));
  AssertTrue('a set was parsed', Stops(a) <> nil);
  AssertTrue('the second Resolve handed out the cached set', Stops(a) = Stops(b));
  c.Drop;
end;

procedure TOverrideCacheTest.AnotherModelWithTheSameVersionParsesAgain;
var
  c: TTyOverrideCache;
  a, b: TTyStyleSet;
begin
  AssertEquals('setup: the two models have the same version', FM1.ThemeVersion,
    FM2.ThemeVersion);
  c := Default(TTyOverrideCache);
  a := c.Resolve(FM1, cOvr);
  AssertEquals('m1''s colour', cRed, FirstStop(a));
  b := c.Resolve(FM2, cOvr);
  AssertEquals('m2''s colour, not m1''s cached one', cGreen, FirstStop(b));
  AssertTrue('parsed again', Stops(a) <> Stops(b));
  c.Drop;
end;

procedure TOverrideCacheTest.AThemeReloadParsesAgain;
var
  c: TTyOverrideCache;
  a, b: TTyStyleSet;
  ver: Cardinal;
begin
  c := Default(TTyOverrideCache);
  a := c.Resolve(FM1, cOvr);
  AssertEquals('before', cRed, FirstStop(a));
  ver := FM1.ThemeVersion;
  FM1.LoadFromCss(':root { --x: #0000FF; }');
  AssertTrue('setup: the reload bumped the version', FM1.ThemeVersion <> ver);
  b := c.Resolve(FM1, cOvr);
  AssertEquals('the reloaded theme''s colour', cBlue, FirstStop(b));
  c.Drop;
end;

procedure TOverrideCacheTest.ANewTextParsesAgain;
var
  c: TTyOverrideCache;
  a, b: TTyStyleSet;
begin
  c := Default(TTyOverrideCache);
  a := c.Resolve(FM1, cOvr);
  b := c.Resolve(FM1, 'background: linear-gradient(90deg, #0000FF, var(--x));');
  AssertEquals('the old text', cRed, FirstStop(a));
  AssertEquals('the new text', cBlue, FirstStop(b));
  c.Drop;
end;

procedure TOverrideCacheTest.DropParsesAgain;
var
  c: TTyOverrideCache;
  a, b: TTyStyleSet;
begin
  c := Default(TTyOverrideCache);
  a := c.Resolve(FM1, cOvr);
  c.Drop;
  b := c.Resolve(FM1, cOvr);
  AssertEquals('same answer', FirstStop(a), FirstStop(b));
  AssertTrue('but parsed again', Stops(a) <> Stops(b));
  c.Drop;
end;

procedure TOverrideCacheTest.AZeroRecordIsEmpty;
var
  c: TTyOverrideCache;
  s: TTyStyleSet;
begin
  { A version-0 model does not exist (Create bumps it), but a zeroed record must not serve
    its empty set for a text it never parsed even if the version happened to match. }
  c := Default(TTyOverrideCache);
  s := c.Resolve(FM1, cOvr);
  AssertTrue('a zeroed cache parses', tpBackground in s.Present);
  AssertEquals(cRed, FirstStop(s));
  c.Drop;
end;

procedure TOverrideCacheTest.ControlsAndFrameFollowAnEqualVersionMove;
var
  form: TTyForm;
  a, b: TTyStyleController;
  host: TCachePanel;
  panel: TCachePanel;
  lbl: TCacheLabel;
  frame: TCacheFrame;
begin
  form := TTyForm.CreateNew(nil);
  try
    a := TTyStyleController.Create(form);
    b := TTyStyleController.Create(form);
    a.LoadThemeCss(':root { --x: #FF0000; }');
    b.LoadThemeCss(':root { --x: #00FF00; }');
    AssertEquals('setup: equal versions', a.Model.ThemeVersion, b.Model.ThemeVersion);
    host := TCachePanel.Create(form);
    host.Parent := form;
    host.Controller := a;
    panel := TCachePanel.Create(form);
    panel.Parent := host;
    lbl := TCacheLabel.Create(form);
    lbl.Parent := host;
    frame := TCacheFrame(TTyFrame.Create(form));
    frame.Parent := host;
    panel.StyleOverride := cOvr;
    lbl.StyleOverride := cOvr;
    frame.StyleOverride := cOvr;
    AssertEquals('custom control under A', cRed, FirstStop(panel.CurrentStyle));
    AssertEquals('graphic control under A', cRed, FirstStop(lbl.CurrentStyle));
    AssertEquals('frame under A', cRed, FirstStop(frame.CurrentStyle));
    host.Controller := b;
    AssertEquals('custom control under B', cGreen, FirstStop(panel.CurrentStyle));
    AssertEquals('graphic control under B', cGreen, FirstStop(lbl.CurrentStyle));
    AssertEquals('frame under B', cGreen, FirstStop(frame.CurrentStyle));
  finally
    form.Free;
  end;
end;

initialization
  RegisterTest(TOverrideCacheTest);
end.
