unit test.form.inactive;

{$mode objfpc}{$H+}

{ #567 (the form's half): a top-level TTyForm whose window was deactivated resolves :inactive --
  the form, its title bars and their caption buttons -- until it is activated again.

  Activation is driven through the message the widgetsets send a form, LM_ACTIVATE (Win32
  WM_ACTIVATE, GTK2 focus-in / focus-out of the window, Qt WindowActivate / WindowDeactivate,
  Cocoa windowDidBecomeKey / windowDidResignKey all end in it), delivered the way DeliverMessage
  delivers it: through WindowProc. TCustomForm.Deactivate is NOT it: LCL calls that only when
  focus moves to another form of the same application, never when the whole application loses
  the focus.

  Every test names the change it is red for. }

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, ExtCtrls, LCLType, LCLIntf, LMessages,
  fpcunit, testregistry,
  tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.Form,
  tyControls.WindowEffects, tyControls.BuiltinThemes;

type
  TFormInactiveTest = class(TTestCase)
  published
    procedure TestAFreshFormIsNotInactive;
    procedure TestDeactivateResolvesInactiveAndActivateClearsIt;
    procedure TestEachChangeInvalidatesTheBarsAndButtonsOnce;
    procedure TestHoverWinsOverInactive;
    procedure TestNeverInactiveInTheDesigner;
    procedure TestAnEmbeddedFormFollowsItsHost;
    procedure TestNoInactiveRuleCostsNoChrome;
    procedure TestDisabledWinsOverInactive;
    procedure TestTheWindowGoingClearsIt;
    procedure TestOsSkinsDimTheCaption;
  end;

implementation

type
  { Counts the re-apply of the whole chrome (the theme moved). }
  TInForm = class(TTyForm)
  protected
    procedure ChromeThemeChanged; override;
  public
    Changes: Integer;
  end;

  { A title bar that counts its Invalidates. }
  TCountBar = class(TTyTitleBar)
  public
    Invalidates: Integer;
    procedure Invalidate; override;
  end;

  TCtlAccess = class(TTyCustomControl);
  TCompAccess = class(TComponent);
  TWinAccess = class(TWinControl);
  TFormCrack = class(TTyForm);

procedure TInForm.ChromeThemeChanged;
begin
  Inc(Changes);
  inherited ChromeThemeChanged;
end;

procedure TCountBar.Invalidate;
begin
  Inc(Invalidates);
  inherited Invalidate;
end;

const
  cCss =
    'TyForm { background: #F0F0F0; } ' +
    'TyForm:inactive { background: #070809; color: #0D0E0F; } ' +
    'TyForm:disabled { background: #303030; } ' +
    'TyTitleBar { background: #E0E0E0; color: #111111; } ' +
    'TyTitleBar:inactive { color: #010203; } ' +
    'TyTitleBar:disabled { color: #0B0B0B; } ' +
    'TyCaptionButton { background: transparent; color: #222222; } ' +
    'TyCaptionButton:inactive { color: #040506; } ' +
    'TyCaptionButton:hover { color: #0A0A0A; } ' +
    'TyCaptionButton:disabled { color: #0C0C0C; }';

function Hex(R, G, B: Byte): TColor;
begin
  Result := RGBToColor(R, G, B);
end;

{ LM_ACTIVATE through WindowProc, as LCLMessageGlue.DeliverMessage delivers what the widgetset
  sends. }
procedure SendActivate(AForm: TCustomForm; AActive: Boolean);
var
  m: TLMActivate;
begin
  FillChar(m, SizeOf(m), 0);
  m.Msg := LM_ACTIVATE;
  if AActive then m.Active := WA_ACTIVE else m.Active := WA_INACTIVE;
  AForm.WindowProc(TLMessage(m));
end;

{ The form is an inactive window (#567). }
function Inactive(AForm: TTyForm): Boolean;
begin
  Result := AForm.WindowInactive;
end;

function Ink(AControl: TTyCustomControl): TColor;
begin
  Result := TyColorToLCL(TCtlAccess(AControl).CurrentStyle.TextColor);
end;

function NewForm(AW: Integer = 300; AH: Integer = 200): TInForm;
begin
  Result := TInForm.CreateNew(nil);
  Result.SetBounds(0, 0, AW, AH);
end;

function AddBar(AForm: TTyForm; ASecondary: Boolean): TCountBar;
begin
  Result := TCountBar.Create(AForm);   // owned: the first one auto-associates (Notification)
  if ASecondary then Result.AutoSecondary := True;
  Result.Parent := AForm;
  Result.Align := alTop;
end;

{ ===== TFormInactiveTest ===================================================== }

procedure TFormInactiveTest.TestAFreshFormIsNotInactive;
var
  f: TInForm;
  bar: TCountBar;
  ctl: TTyStyleController;
begin
  // Red when the flag is derived from TCustomForm.Active (False for a form never activated:
  // every headless form, the designer's, the gallery's would be dimmed). Mutation:
  // WindowInactive answers not Active.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss(cCss);
    bar := AddBar(f, False);
    f.Controller := ctl;
    AssertFalse('never activated: not inactive', Inactive(f));
    AssertFalse('... though not Active either', f.Active);
    AssertEquals('the bar''s normal colour', Hex($11, $11, $11), Ink(bar));
    AssertEquals('the form''s normal background', Hex($F0, $F0, $F0), f.Color);
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormInactiveTest.TestDeactivateResolvesInactiveAndActivateClearsIt;
var
  f: TInForm;
  bar, bar2: TCountBar;
  ctl: TTyStyleController;
  n: Integer;
  fx: Cardinal;
begin
  // Red when the bar does not consult the form's flag (mutation: TTyCustomTitleBar.CurrentStates
  // adds nothing): the bars and the buttons keep their normal colours. The form's own
  // TyForm:inactive goes through the state re-apply (A4): its colour and window effects, not the
  // whole chrome (ChromeThemeChanged stays at 0).
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss(cCss);
    bar := AddBar(f, False);
    bar2 := AddBar(f, True);
    f.Controller := ctl;
    f.HandleNeeded;
    AssertTrue('the first bar is the form''s', f.TitleBar = bar);
    AssertTrue('the second is a secondary', bar2.Secondary);
    n := f.Changes;
    fx := TyWindowEffectApplies;
    SendActivate(f, False);
    AssertTrue('deactivated: inactive', Inactive(f));
    AssertEquals('the form: TyForm:inactive', Hex($07, $08, $09),
      TyColorToLCL(f.CurrentStyle.Background.Color));
    AssertEquals('... its Color', Hex($07, $08, $09), f.Color);
    AssertEquals('the primary bar', Hex($01, $02, $03), Ink(bar));
    AssertEquals('the secondary bar', Hex($01, $02, $03), Ink(bar2));
    AssertEquals('minimize', Hex($04, $05, $06), Ink(bar.MinButton));
    AssertEquals('maximize', Hex($04, $05, $06), Ink(bar.MaxButton));
    AssertEquals('close', Hex($04, $05, $06), Ink(bar.CloseButton));
    AssertEquals('not the whole chrome', 0, f.Changes - n);
    AssertEquals('the window effects once (the background moved)', 1,
      Integer(TyWindowEffectApplies - fx));
    SendActivate(f, True);
    AssertFalse('activated: not inactive', Inactive(f));
    AssertEquals('the form back', Hex($F0, $F0, $F0), f.Color);
    AssertEquals('the bar back', Hex($11, $11, $11), Ink(bar));
    AssertEquals('the secondary back', Hex($11, $11, $11), Ink(bar2));
    AssertEquals('close back', Hex($22, $22, $22), Ink(bar.CloseButton));
    AssertEquals('still not the whole chrome', 0, f.Changes - n);
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormInactiveTest.TestEachChangeInvalidatesTheBarsAndButtonsOnce;
var
  f: TInForm;
  bar, bar2: TCountBar;
  ctl: TTyStyleController;
  n1, n2, round: Integer;
  css: string;
begin
  // Red when a change of the flag does not repaint the bars (mutation: the bars are not
  // invalidated), or repaints them more than once. Both with a TyForm:inactive rule (the form's
  // background moves and every control on it is repainted) and without (only the bars and
  // their buttons). The caption buttons have no seam (TTyCaptionButton is created by the bar,
  // and a window nobody sees keeps no update region): they are invalidated beside the bar, by
  // the same loop (WindowActiveChanged) or InvalidateChildren.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    for round := 0 to 1 do
    begin
      { the background alone here: the form does not theme its Font.Color, so a TyForm:inactive
        `color` would only feed DarkStyle (the window's light / dark appearance) }
      if round = 0 then css := StringReplace(cCss, ' color: #0D0E0F;', '', [])
      else css := 'TyForm { background: #F0F0F0; } TyTitleBar { color: #111111; } ' +
        'TyTitleBar:inactive { color: #010203; }';
      ctl.LoadThemeCss(css);
      if round = 0 then
      begin
        bar := AddBar(f, False);
        bar2 := AddBar(f, True);
        f.Controller := ctl;
        f.HandleNeeded;
      end;
      n1 := bar.Invalidates;
      n2 := bar2.Invalidates;
      SendActivate(f, False);
      AssertEquals(css + ': the primary bar once', 1, bar.Invalidates - n1);
      AssertEquals(css + ': the secondary bar once', 1, bar2.Invalidates - n2);
      n1 := bar.Invalidates;
      n2 := bar2.Invalidates;
      SendActivate(f, False);   // no change: nothing
      AssertEquals(css + ': again inactive: nothing', 0, bar.Invalidates - n1);
      SendActivate(f, True);
      AssertEquals(css + ': activated: once', 1, bar.Invalidates - n1);
      AssertEquals(css + ': activated, the secondary: once', 1, bar2.Invalidates - n2);
    end;
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormInactiveTest.TestHoverWinsOverInactive;
var
  f: TInForm;
  bar: TCountBar;
  ctl: TTyStyleController;
begin
  // Red when :inactive is applied after :hover (the tier order), or replaces the button's own
  // states. Mutation: TTyCaptionButton.CurrentStates answers [tysInactive] alone.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss(cCss);
    bar := AddBar(f, False);
    f.Controller := ctl;
    SendActivate(f, False);
    bar.CloseButton.Perform(CM_MOUSEENTER, 0, 0);
    AssertEquals('hovered in an inactive window: :hover', Hex($0A, $0A, $0A), Ink(bar.CloseButton));
    AssertEquals('the one beside it: :inactive', Hex($04, $05, $06), Ink(bar.MinButton));
    bar.CloseButton.Perform(CM_MOUSELEAVE, 0, 0);
    AssertEquals('left again: :inactive', Hex($04, $05, $06), Ink(bar.CloseButton));
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormInactiveTest.TestNeverInactiveInTheDesigner;
var
  f: TInForm;
  bar: TCountBar;
  ctl: TTyStyleController;
begin
  // Red when the designer's form takes the deactivation (the IDE deactivates the designer form
  // every time the user clicks the Object Inspector). Mutation: no TyFormIsDesigning check.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss(cCss);
    bar := AddBar(f, False);
    f.Controller := ctl;
    TCompAccess(f).SetDesigning(True, False);
    SendActivate(f, False);
    AssertFalse('designing: never inactive', Inactive(f));
    AssertEquals('the bar''s normal colour', Hex($11, $11, $11), Ink(bar));
    TCompAccess(f).SetDesigning(False, False);
    AssertFalse('not designing any more: the deactivation was not kept', Inactive(f));
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormInactiveTest.TestAnEmbeddedFormFollowsItsHost;
var
  host, g: TInForm;
  plain: TForm;
  page, page2: TPanel;
  gbar: TCountBar;
  ctl: TTyStyleController;
begin
  // Red when an embedded form keeps its own flag (it never gets LM_ACTIVATE: its window is a
  // child) instead of its top-level host's, or when the host does not repaint its bars.
  // Mutation: WindowInactive answers the form's own flag when embedded.
  ctl := TTyStyleController.Create(nil);
  host := NewForm(640, 480);
  g := NewForm(300, 200);
  plain := TForm.CreateNew(nil);
  try
    ctl.LoadThemeCss(cCss);
    host.Controller := ctl;
    page := TPanel.Create(host);
    page.Align := alClient;
    page.Parent := host;
    gbar := AddBar(g, False);
    g.Parent := page;
    AssertTrue('embedded', g.IsEmbedded);
    AssertFalse('host active: not inactive', Inactive(g));
    SendActivate(host, False);
    AssertTrue('the host deactivated: the embedded form too', Inactive(g));
    AssertEquals('its bar', Hex($01, $02, $03), Ink(gbar));
    AssertEquals('its background', Hex($07, $08, $09), g.Color);
    SendActivate(host, True);
    AssertFalse('the host activated: not', Inactive(g));
    AssertEquals('its bar back', Hex($11, $11, $11), Ink(gbar));
    // on a plain TForm: never
    page2 := TPanel.Create(plain);
    page2.Align := alClient;
    page2.Parent := plain;
    g.Parent := page2;
    AssertTrue('embedded on a TForm', g.IsEmbedded);
    SendActivate(plain, False);
    AssertFalse('on a plain TForm: never inactive', Inactive(g));
  finally
    g.Free;
    plain.Free;
    host.Free;
    ctl.Free;
  end;
end;

function GreenTheme: string;
begin
  Result := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'themes' + PathDelim + 'green.tycss';
end;

procedure TFormInactiveTest.TestNoInactiveRuleCostsNoChrome;
var
  f: TInForm;
  bar: TCountBar;
  ctl: TTyStyleController;
  bmp: Graphics.TBitmap;
  n, b, r: Integer;
  fx: Cardinal;
begin
  // The cheap path. Red when a deactivation on a theme without TyForm:inactive re-applies the
  // chrome (ChromeThemeChanged), rebuilds the image backdrop, calls DWM or renders the form's
  // background again -- every Alt-Tab would. Mutation: the flag change goes through
  // Invalidate (drops the background cache) or forces the re-apply.
  AssertTrue('green.tycss is there', FileExists(GreenTheme));
  ctl := TTyStyleController.Create(nil);
  f := NewForm(320, 240);
  bmp := Graphics.TBitmap.Create;
  try
    ctl.ThemeFile := GreenTheme;   // an image theme, no :inactive rule
    bar := AddBar(f, False);
    f.Controller := ctl;
    f.HandleNeeded;
    bmp.PixelFormat := pf24bit;
    bmp.SetSize(f.ClientWidth, f.ClientHeight);
    f.PaintBackgroundCached(bmp.Canvas, bmp.Width, bmp.Height);   // rendered once, kept
    n := f.Changes;
    b := f.BackdropBuilds;
    r := f.BackgroundRenders;
    fx := TyWindowEffectApplies;
    SendActivate(f, False);
    AssertTrue('inactive', Inactive(f));
    f.PaintBackgroundCached(bmp.Canvas, bmp.Width, bmp.Height);
    AssertEquals('no chrome re-apply', 0, f.Changes - n);
    AssertEquals('no backdrop rebuild', 0, f.BackdropBuilds - b);
    AssertEquals('the background not rendered again', 0, f.BackgroundRenders - r);
    AssertEquals('no DWM round trip', 0, Integer(TyWindowEffectApplies - fx));
    SendActivate(f, True);
    f.PaintBackgroundCached(bmp.Canvas, bmp.Width, bmp.Height);
    AssertEquals('activated: still none', 0, f.BackgroundRenders - r);
    AssertEquals('... no backdrop', 0, f.BackdropBuilds - b);
  finally
    bmp.Free;
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormInactiveTest.TestDisabledWinsOverInactive;
var
  f: TInForm;
  bar: TCountBar;
  ctl: TTyStyleController;
begin
  // Red when a disabled, deactivated window resolves :inactive (or both): disabled
  // short-circuits, as it does for every control. Mutation: CurrentStates adds tysInactive to
  // tysDisabled.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss(cCss);
    bar := AddBar(f, False);
    f.Controller := ctl;
    f.Enabled := False;
    SendActivate(f, False);
    AssertTrue('the flag is set', Inactive(f));
    AssertTrue('the form''s states: disabled only', TFormCrack(f).CurrentStates = [tysDisabled]);
    AssertEquals('the form: :disabled', Hex($30, $30, $30), f.Color);
    AssertFalse('... and nothing of :inactive (its colour)', tpTextColor in f.CurrentStyle.Present);
    AssertEquals('the bar: :disabled', Hex($0B, $0B, $0B), Ink(bar));
    AssertEquals('a button: :disabled', Hex($0C, $0C, $0C), Ink(bar.CloseButton));
    f.Enabled := True;
    AssertEquals('enabled, still inactive: :inactive', Hex($07, $08, $09), f.Color);
    AssertEquals('... the bar', Hex($01, $02, $03), Ink(bar));
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormInactiveTest.TestTheWindowGoingClearsIt;
var
  f: TInForm;
  bar: TCountBar;
  ctl: TTyStyleController;
begin
  // Red when the flag outlives the window: a form hidden and shown again with a new window (or
  // re-created, RecreateWnd) would start dimmed although nothing deactivated it. Mutation: the
  // flag is not cleared in DestroyWnd.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss(cCss);
    bar := AddBar(f, False);
    f.Controller := ctl;
    f.HandleNeeded;
    SendActivate(f, False);
    AssertTrue('inactive', Inactive(f));
    TWinAccess(f).DestroyHandle;
    AssertFalse('the window gone: not inactive', Inactive(f));
    AssertEquals('the bar normal again', Hex($11, $11, $11), Ink(bar));
    AssertEquals('the form too', Hex($F0, $F0, $F0), f.Color);
  finally
    f.Free;
    ctl.Free;
  end;
end;

{ WCAG contrast of AFg (alpha composited over ABg) on ABg. }
function Lin(AByte: Byte): Double;
var
  c: Double;
begin
  c := AByte / 255;
  if c <= 0.03928 then Result := c / 12.92
  else Result := Exp(2.4 * Ln((c + 0.055) / 1.055));
end;

function RelLum(R, G, B: Byte): Double;
begin
  Result := 0.2126 * Lin(R) + 0.7152 * Lin(G) + 0.0722 * Lin(B);
end;

function Contrast(AFg, ABg: TTyColor): Double;
var
  a: Double;
  r, g, b: Byte;
  l1, l2, t: Double;
begin
  a := TyAlphaOf(AFg) / 255;
  r := Round(TyRedOf(AFg) * a + TyRedOf(ABg) * (1 - a));
  g := Round(TyGreenOf(AFg) * a + TyGreenOf(ABg) * (1 - a));
  b := Round(TyBlueOf(AFg) * a + TyBlueOf(ABg) * (1 - a));
  l1 := RelLum(r, g, b);
  l2 := RelLum(TyRedOf(ABg), TyGreenOf(ABg), TyBlueOf(ABg));
  if l1 < l2 then begin t := l1; l1 := l2; l2 := t; end;
  Result := (l1 + 0.05) / (l2 + 0.05);
end;

procedure TFormInactiveTest.TestOsSkinsDimTheCaption;
type
  TSkin = record
    Name, BarToken, ButtonToken: string;
  end;
const
  cSkins: array[0..6] of TSkin = (
    (Name: 'win10';   BarToken: '--caption-ink-inactive'; ButtonToken: '--caption-ink-inactive'),
    (Name: 'win11';   BarToken: '--ink-dim';              ButtonToken: '--ink-dim'),
    (Name: 'macos';   BarToken: '--caption-ink';          ButtonToken: '--btn-disabled-ink'),
    (Name: 'adwaita'; BarToken: '--caption-ink-inactive'; ButtonToken: '--caption-ink-inactive'),
    (Name: 'breeze';  BarToken: '--caption-ink-inactive'; ButtonToken: '--caption-ink-inactive'),
    (Name: 'ubuntu';  BarToken: '--caption-ink-inactive'; ButtonToken: '--caption-ink-inactive'),
    (Name: 'fluent';  BarToken: '--muted';                ButtonToken: '--muted'));
  cModes: array[0..1] of string = ('light', 'dark');
var
  c: TTyStyleController;
  i, m: Integer;
  act, ina, bact, bina: TTyStyleSet;
  tag: string;
  cr: Double;
begin
  // Red when a skin has no TyTitleBar:inactive / TyCaptionButton:inactive rule, uses another
  // ink than its chosen token, dims below 3:1 on its bar, or when a theme that is not an OS
  // mimic dims the caption. Mutation: a skin's rule removed (the regenerated data then lacks it).
  TyRegisterBuiltinThemes;
  c := TTyStyleController.Create(nil);
  try
    for i := 0 to High(cSkins) do
      for m := 0 to High(cModes) do
      begin
        c.ThemeName := cSkins[i].Name;
        c.Mode := cModes[m];
        tag := cSkins[i].Name + '/' + cModes[m];
        act := c.Model.ResolveStyle('TyTitleBar', '', []);
        ina := c.Model.ResolveStyle('TyTitleBar', '', [tysInactive]);
        AssertTrue(tag + ': the bar has a colour inactive', tpTextColor in ina.Present);
        AssertTrue(tag + ': dimmed: ' + IntToHex(ina.TextColor, 8) + ' vs ' + IntToHex(act.TextColor, 8),
          ina.TextColor <> act.TextColor);
        AssertEquals(tag + ': the bar''s token ' + cSkins[i].BarToken,
          IntToHex(c.Model.ResolveColorToken(cSkins[i].BarToken, 0), 8), IntToHex(ina.TextColor, 8));
        AssertEquals(tag + ': only the colour changes (background)',
          IntToHex(act.Background.Color, 8), IntToHex(ina.Background.Color, 8));
        cr := Contrast(ina.TextColor, ina.Background.Color);
        AssertTrue(Format('%s: contrast %.2f on the bar >= 3', [tag, cr]), cr >= 3.0);
        bact := c.Model.ResolveStyle('TyCaptionButton', '', []);
        bina := c.Model.ResolveStyle('TyCaptionButton', '', [tysInactive]);
        AssertEquals(tag + ': the buttons'' token ' + cSkins[i].ButtonToken,
          IntToHex(c.Model.ResolveColorToken(cSkins[i].ButtonToken, 0), 8), IntToHex(bina.TextColor, 8));
        AssertEquals(tag + ': a button''s background unchanged',
          IntToHex(bact.Background.Color, 8), IntToHex(bina.Background.Color, 8));
        { hovered or pressed: the button looks as it does in an active window, glyph included --
          the system lights the button under the pointer whichever window it is in. Red when a
          skin's :hover / :active rule sets no colour (the dimmed glyph then stays). }
        bina := c.Model.ResolveStyle('TyCaptionButton', '', [tysInactive, tysHover]);
        bact := c.Model.ResolveStyle('TyCaptionButton', '', [tysHover]);
        AssertEquals(tag + ': hovered, the :hover background', IntToHex(bact.Background.Color, 8),
          IntToHex(bina.Background.Color, 8));
        AssertEquals(tag + ': hovered, the glyph of an active window', IntToHex(bact.TextColor, 8),
          IntToHex(bina.TextColor, 8));
        bina := c.Model.ResolveStyle('TyCaptionButton', '', [tysInactive, tysHover, tysActive]);
        bact := c.Model.ResolveStyle('TyCaptionButton', '', [tysHover, tysActive]);
        AssertEquals(tag + ': pressed, the glyph of an active window', IntToHex(bact.TextColor, 8),
          IntToHex(bina.TextColor, 8));
        bina := c.Model.ResolveStyle('TyCaptionButton', 'close', [tysInactive, tysHover]);
        bact := c.Model.ResolveStyle('TyCaptionButton', 'close', [tysHover]);
        AssertEquals(tag + ': close hovered, its :hover background', IntToHex(bact.Background.Color, 8),
          IntToHex(bina.Background.Color, 8));
        AssertEquals(tag + ': close hovered, its glyph', IntToHex(bact.TextColor, 8),
          IntToHex(bina.TextColor, 8));
      end;
    // themes that mimic no OS: as before
    for i := 0 to 2 do
    begin
      case i of
        0: begin c.ThemeName := 'default'; c.Mode := 'light'; tag := 'default/light'; end;
        1: begin c.ThemeName := 'default'; c.Mode := 'dark'; tag := 'default/dark'; end;
      else
        c.ThemeName := 'classic'; c.Mode := ''; tag := 'classic';
      end;
      act := c.Model.ResolveStyle('TyTitleBar', '', []);
      ina := c.Model.ResolveStyle('TyTitleBar', '', [tysInactive]);
      AssertEquals(tag + ': not dimmed', IntToHex(act.TextColor, 8), IntToHex(ina.TextColor, 8));
      bact := c.Model.ResolveStyle('TyCaptionButton', '', []);
      bina := c.Model.ResolveStyle('TyCaptionButton', '', [tysInactive]);
      AssertEquals(tag + ': buttons not dimmed', IntToHex(bact.TextColor, 8), IntToHex(bina.TextColor, 8));
    end;
  finally
    c.Free;
  end;
end;

initialization
  RegisterTest(TFormInactiveTest);

end.
