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
  tyControls.WindowEffects, tyControls.BuiltinThemes, Menus, tyControls.Menu;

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

  { #577: a menu bar in a title bar dims its top-level items with the bar's :inactive. }
  TMenuBarInactiveTest = class(TTestCase)
  published
    procedure TestTheItemsDimWithTheirTitleBar;
    procedure TestHoverAndOpenWinOverInactive;
    procedure TestNotInactiveOffTheTitleBarOrInTheDesigner;
    procedure TestAnActivationChangeRepaintsTheBarsMenus;
    procedure TestOsSkinsDimTheMenuWithTheCaption;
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

{ ===== TMenuBarInactiveTest (#577) ============================================== }

type
  { A menu bar that counts its Invalidates and reaches its protected paint and geometry. }
  TCountMenuBar = class(TTyMenuBar)
  public
    Invalidates: Integer;
    procedure Invalidate; override;
  end;

procedure TCountMenuBar.Invalidate;
begin
  Inc(Invalidates);
  inherited Invalidate;
end;

const
  { Every ink distinct, so the one painted names the rule. TyMenuItem:inactive is there to show a
    bar that is not on a title bar never resolves :inactive. }
  cMenuCss =
    'TyTitleBar { background: #202020; color: #FFFFFF; } ' +
    'TyTitleBar:inactive { color: #808080; } ' +
    'TyMenuBar { background: transparent; padding: 0px; } ' +
    'TyMenuItem { background: transparent; color: #102030; padding: 2px 6px; font-size: 14px; font-weight: 700; } ' +
    'TyMenuItem:inactive { color: #0A0B0C; } ' +
    'TyMenuItem:hover { background: #C8C8C8; color: #203040; } ' +
    'TyMenuItem:active { background: #A0A0A0; color: #304050; } ' +
    'TyMenuItem.on-titlebar { color: #E0F0A0; } ' +
    'TyMenuItem.on-titlebar:inactive { color: #E03070; } ' +
    'TyMenuItem.on-titlebar:hover { background: #405060; color: #F0E0B0; } ' +
    'TyMenuItem.on-titlebar:active { background: #506070; color: #F0D0C0; }';

function NewMenu: TMainMenu;
begin
  Result := TMainMenu.Create(nil);
  Result.Items.Add(NewSubMenu('MMMM', 0, '', [NewItem('WWWW', 0, False, True, nil, 0, '')]));
end;

function AddMenuBar(AOwner: TComponent; AParent: TWinControl; ACtl: TTyStyleController;
  AMenu: TMainMenu): TCountMenuBar;
begin
  Result := TCountMenuBar.Create(AOwner);
  Result.Controller := ACtl;
  Result.Parent := AParent;
  Result.Align := alNone;
  Result.Menu := AMenu;
  Result.SetBounds(0, 0, 160, 30);
end;

{ How many pixels of the bar's first top cell, painted into a magenta bitmap, are within a small
  distance of AInk (a $BBGGRR TColor). }
function CellInk(ABar: TCountMenuBar; AInk: TColor): Integer;
var
  bmp: TBitmap;
  x, y, x0, x1: Integer;
  c: TColor;
begin
  Result := 0;
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf24bit;
    bmp.SetSize(ABar.Width, ABar.Height);
    bmp.Canvas.Brush.Color := TColor($FF00FF);
    bmp.Canvas.FillRect(Rect(0, 0, ABar.Width, ABar.Height));
    ABar.RenderTo(bmp.Canvas, Rect(0, 0, ABar.Width, ABar.Height), 96);
    x0 := ABar.TopLeft(0, 96);
    x1 := x0 + ABar.TopCellWidth(0, 96);
    if x1 > bmp.Width then x1 := bmp.Width;
    for y := 0 to bmp.Height - 1 do
      for x := x0 to x1 - 1 do
      begin
        c := ColorToRGB(bmp.Canvas.Pixels[x, y]);
        if Abs(Red(c) - Red(AInk)) + Abs(Green(c) - Green(AInk)) + Abs(Blue(c) - Blue(AInk)) <= 24 then
          Inc(Result);
      end;
  finally
    bmp.Free;
  end;
end;

procedure TMenuBarInactiveTest.TestTheItemsDimWithTheirTitleBar;
var
  f: TInForm;
  bar: TCountBar;
  mb: TCountMenuBar;
  ctl: TTyStyleController;
  mm: TMainMenu;
begin
  // Red when the menu bar's items do not ask their title bar (mutation: RenderTo never adds
  // tysInactive): the item keeps the active ink in an inactive window.
  ctl := TTyStyleController.Create(nil);
  mm := NewMenu;
  f := NewForm;
  try
    ctl.LoadThemeCss(cMenuCss);
    bar := AddBar(f, False);
    f.Controller := ctl;
    mb := AddMenuBar(f, bar, ctl, mm);
    AssertFalse('active: the bar is not inactive', TyTitleBarInactive(mb));
    AssertTrue('active: the on-titlebar ink', CellInk(mb, $A0F0E0 {#E0F0A0}) > 0);
    AssertEquals('active: not the inactive ink', 0, CellInk(mb, $7030E0 {#E03070}));
    SendActivate(f, False);
    AssertTrue('inactive: the bar says so', TyTitleBarInactive(mb));
    AssertTrue('inactive: the on-titlebar:inactive ink', CellInk(mb, $7030E0 {#E03070}) > 0);
    AssertEquals('inactive: not the active ink', 0, CellInk(mb, $A0F0E0 {#E0F0A0}));
    SendActivate(f, True);
    AssertTrue('activated again: the on-titlebar ink', CellInk(mb, $A0F0E0 {#E0F0A0}) > 0);
    AssertEquals('activated again: not the inactive ink', 0, CellInk(mb, $7030E0 {#E03070}));
  finally
    f.Free;
    mm.Free;
    ctl.Free;
  end;
end;

procedure TMenuBarInactiveTest.TestHoverAndOpenWinOverInactive;
var
  f: TInForm;
  bar: TCountBar;
  mb: TCountMenuBar;
  ctl: TTyStyleController;
  mm: TMainMenu;
begin
  // Red when :inactive replaces the cell's own state (mutation: the inactive cell resolves
  // [tysInactive] alone): a hovered or open item in an inactive window would be dimmed.
  ctl := TTyStyleController.Create(nil);
  mm := NewMenu;
  f := NewForm;
  try
    ctl.LoadThemeCss(cMenuCss);
    bar := AddBar(f, False);
    f.Controller := ctl;
    mb := AddMenuBar(f, bar, ctl, mm);
    SendActivate(f, False);
    TCtlAccess(mb).MouseMove([], mb.TopLeft(0, 96) + 2, 5);
    AssertTrue('hovered in an inactive window: :hover', CellInk(mb, $B0E0F0 {#F0E0B0}) > 0);
    AssertEquals('hovered: not the inactive ink', 0, CellInk(mb, $7030E0 {#E03070}));
    mb.OpenTopForTest(0);
    AssertEquals('setup: open', 0, mb.OpenIndexForTest);
    AssertTrue('open in an inactive window: :active', CellInk(mb, $C0D0F0 {#F0D0C0}) > 0);
    AssertEquals('open: not the inactive ink', 0, CellInk(mb, $7030E0 {#E03070}));
  finally
    f.Free;
    mm.Free;
    ctl.Free;
  end;
end;

procedure TMenuBarInactiveTest.TestNotInactiveOffTheTitleBarOrInTheDesigner;
var
  f: TInForm;
  bar: TCountBar;
  plain, mb: TCountMenuBar;
  ctl: TTyStyleController;
  mm: TMainMenu;
begin
  // Red when a menu bar off a title bar takes the form's flag (mutation: TyTitleBarInactive asks
  // the form instead of the nearest title bar), or the designer's form dims it (the bar answers
  // from TTyForm.WindowInactive, whose design-time check TestNeverInactiveInTheDesigner pins).
  ctl := TTyStyleController.Create(nil);
  mm := NewMenu;
  f := NewForm;
  try
    ctl.LoadThemeCss(cMenuCss);
    bar := AddBar(f, False);
    f.Controller := ctl;
    plain := AddMenuBar(f, f, ctl, mm);
    plain.Top := 100;
    mb := AddMenuBar(f, bar, ctl, mm);
    SendActivate(f, False);
    AssertFalse('off a title bar: never inactive', TyTitleBarInactive(plain));
    AssertTrue('off a title bar: the plain ink', CellInk(plain, $302010 {#102030}) > 0);
    AssertEquals('off a title bar: not TyMenuItem:inactive', 0, CellInk(plain, $0C0B0A {#0A0B0C}));
    SendActivate(f, True);
    TCompAccess(f).SetDesigning(True, False);
    TCompAccess(mb).SetDesigning(True, False);
    SendActivate(f, False);
    AssertFalse('designing: never inactive', TyTitleBarInactive(mb));
    AssertTrue('designing: the on-titlebar ink', CellInk(mb, $A0F0E0 {#E0F0A0}) > 0);
    AssertEquals('designing: not the inactive ink', 0, CellInk(mb, $7030E0 {#E03070}));
    TCompAccess(mb).SetDesigning(False, False);
    TCompAccess(f).SetDesigning(False, False);
  finally
    f.Free;
    mm.Free;
    ctl.Free;
  end;
end;

procedure TMenuBarInactiveTest.TestAnActivationChangeRepaintsTheBarsMenus;
var
  f: TInForm;
  bar: TCountBar;
  plain, mb: TCountMenuBar;
  ctl: TTyStyleController;
  mm: TMainMenu;
  n, p, b: Integer;
  pnl: TPanel;
begin
  // Red when the window's activation does not reach a menu bar in a title bar (mutation: the
  // form invalidates only the bars and their buttons), or reaches it more than once, or repaints
  // a menu bar that is not on a title bar. The menu bar sits in a panel on the bar: any depth.
  ctl := TTyStyleController.Create(nil);
  mm := NewMenu;
  f := NewForm;
  try
    ctl.LoadThemeCss(cMenuCss);
    bar := AddBar(f, False);
    f.Controller := ctl;
    pnl := TPanel.Create(f);
    pnl.Parent := bar;
    pnl.SetBounds(0, 0, 200, 30);
    mb := AddMenuBar(f, pnl, ctl, mm);
    plain := AddMenuBar(f, f, ctl, mm);
    plain.Top := 100;
    f.HandleNeeded;
    n := mb.Invalidates;
    p := plain.Invalidates;
    b := bar.Invalidates;
    SendActivate(f, False);
    AssertEquals('deactivated: the menu bar on the title bar once', 1, mb.Invalidates - n);
    AssertEquals('deactivated: the one off it not at all', 0, plain.Invalidates - p);
    AssertEquals('deactivated: the title bar still once', 1, bar.Invalidates - b);
    n := mb.Invalidates;
    SendActivate(f, False);
    AssertEquals('again inactive: nothing', 0, mb.Invalidates - n);
    SendActivate(f, True);
    AssertEquals('activated: once', 1, mb.Invalidates - n);
    AssertEquals('activated: the one off it not at all', 0, plain.Invalidates - p);
  finally
    f.Free;
    mm.Free;
    ctl.Free;
  end;
end;

procedure TMenuBarInactiveTest.TestOsSkinsDimTheMenuWithTheCaption;
type
  TSkin = record
    Name, Token: string;
  end;
const
  cSkins: array[0..6] of TSkin = (
    (Name: 'win10';   Token: '--caption-ink-inactive'),
    (Name: 'win11';   Token: '--ink-dim'),
    (Name: 'macos';   Token: '--caption-ink'),
    (Name: 'adwaita'; Token: '--caption-ink-inactive'),
    (Name: 'breeze';  Token: '--caption-ink-inactive'),
    (Name: 'ubuntu';  Token: '--caption-ink-inactive'),
    (Name: 'fluent';  Token: '--muted'));
  cModes: array[0..1] of string = ('light', 'dark');
var
  c: TTyStyleController;
  names: TStringArray;
  i, m, s: Integer;
  dims: Boolean;
  tag: string;
  act, ina, tb, mbar: TTyStyleSet;
  back: TTyColor;
  cr: Double;

  function Over(AFg, ABg: TTyColor): TTyColor;
  var a: Double;
  begin
    a := TyAlphaOf(AFg) / 255;
    Result := TyRGBA(Round(TyRedOf(AFg) * a + TyRedOf(ABg) * (1 - a)),
      Round(TyGreenOf(AFg) * a + TyGreenOf(ABg) * (1 - a)),
      Round(TyBlueOf(AFg) * a + TyBlueOf(ABg) * (1 - a)), 255);
  end;

  function Fill(const AStyle: TTyStyleSet; ABg: TTyColor): TTyColor;
  begin
    Result := ABg;
    if tpBackground in AStyle.Present then Result := Over(AStyle.Background.Color, ABg);
  end;

  procedure Same(const AWhat: string; const AStates: TTyStateSet);
  var x, y: TTyStyleSet;
  begin
    x := c.Model.ResolveStyle('TyMenuItem', 'on-titlebar', AStates);
    y := c.Model.ResolveStyle('TyMenuItem', 'on-titlebar', AStates + [tysInactive]);
    AssertEquals(tag + ': ' + AWhat + ' inactive, the ink of an active window',
      IntToHex(x.TextColor, 8), IntToHex(y.TextColor, 8));
    AssertEquals(tag + ': ' + AWhat + ' inactive, the fill of an active window',
      IntToHex(x.Background.Color, 8), IntToHex(y.Background.Color, 8));
  end;

begin
  // Red when one of the seven OS skins has no TyMenuItem.on-titlebar:inactive rule, dims with
  // another ink than its caption's, dims below 3:1 on its inactive bar, or lets the dim ink win
  // over :hover / :active (its hover rule restates no colour); or when one of the other themes
  // dims the menu at all. Mutation: a skin's :inactive rule removed (the data regenerated).
  TyRegisterBuiltinThemes;
  names := TyBuiltinThemeNames;
  c := TTyStyleController.Create(nil);
  try
    for i := 0 to High(names) do
    begin
      dims := False;
      for s := 0 to High(cSkins) do
        if cSkins[s].Name = names[i] then begin dims := True; Break; end;
      for m := 0 to High(cModes) do
      begin
        c.ThemeName := names[i];
        c.Mode := cModes[m];
        tag := names[i] + '/' + cModes[m];
        act := c.Model.ResolveStyle('TyMenuItem', 'on-titlebar', [tysNormal]);
        ina := c.Model.ResolveStyle('TyMenuItem', 'on-titlebar', [tysInactive]);
        if dims then
        begin
          AssertEquals(tag + ': the caption''s token ' + cSkins[s].Token,
            IntToHex(c.Model.ResolveColorToken(cSkins[s].Token, 0), 8), IntToHex(ina.TextColor, 8));
          AssertTrue(tag + ': dimmed', ina.TextColor <> act.TextColor);
          tb := c.Model.ResolveStyle('TyTitleBar', '', [tysInactive]);
          mbar := c.Model.ResolveStyle('TyMenuBar', 'on-titlebar', []);
          back := Fill(ina, Fill(mbar, Over(tb.Background.Color,
            Over(c.Model.ResolveStyle('TyForm', '', [tysInactive]).Background.Color,
              TyRGBA(255, 255, 255, 255)))));
          cr := Contrast(ina.TextColor, back);
          AssertTrue(Format('%s: contrast %.2f on the inactive bar >= 3', [tag, cr]), cr >= 3.0);
        end
        else
        begin
          AssertEquals(tag + ': not dimmed', IntToHex(act.TextColor, 8), IntToHex(ina.TextColor, 8));
          AssertEquals(tag + ': fill as before', IntToHex(act.Background.Color, 8),
            IntToHex(ina.Background.Color, 8));
        end;
        Same('hovered', [tysHover]);
        Same('open', [tysActive]);
      end;
    end;
  finally
    c.Free;
  end;
end;

initialization
  RegisterTest(TFormInactiveTest);
  RegisterTest(TMenuBarInactiveTest);

end.
