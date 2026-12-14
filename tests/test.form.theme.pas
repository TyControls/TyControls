unit test.form.theme;

{$mode objfpc}{$H+}

{ #563 #566 #568 #569: a TTyForm resolves and follows its theme the way a control does.

  ONE controller answer (ActiveController: its own Controller, else the inherited one when it is
  embedded, else the default controller -- never nil); ONE resolve (CurrentStyle: typeKey +
  StyleClasses + CurrentStates + StyleOverride); the form is a registered styleable of that
  controller, so a theme change made on it reaches the form by itself (Invalidate compares a key
  and runs ChromeThemeChanged once when it moved); and the form is an ITyBackgroundHost, so the
  controls on it take the background it really paints, a StyleOverride gradient included.

  Every test names the change it is red for. }

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, ExtCtrls, LCLType, LCLIntf,
  BGRABitmap, BGRABitmapTypes,
  fpcunit, testregistry,
  tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.Form,
  tyControls.Dialogs, tyControls.Button, tyControls.WindowEffects, test.danglingrefs;

type
  TFormThemeTest = class(TTestCase)
  published
    procedure TestNoControllerPaintsTheDefaultTheme;
    procedure TestASwitchOnItsOwnControllerReachesTheForm;
    procedure TestASwitchOnTheDefaultControllerReachesTheForm;
    procedure TestStyleClassResolves;
    procedure TestADialogResolvesTheDialogVariant;
    procedure TestADisabledFormResolvesDisabled;
    procedure TestAnOverrideGradientReachesTheControlsOnTheForm;
    procedure TestAFreedControllerFallsBackAndKeepsFollowing;
    procedure TestAStreamedFormIsThemedOnceInLoaded;
    procedure TestAnEmbeddedFormFollowsItsHostsController;
    procedure TestApplyChromeThemeStillBindsAndThemes;
    { A3 }
    procedure TestAStyleClassesAnswerThatFlipsReappliesTheChrome;
    { A4 }
    procedure TestAStateWithoutARuleCostsNoChrome;
    procedure TestAStateRuleRecoloursAndKeepsTheBarHeight;
    procedure TestApplyChromeThemeAfterASwitchDoesNotRedoIt;
    procedure TestAPPIChangeDoesNotReapplyTheChrome;
    { A5 }
    procedure TestADialogWithoutADialogRuleResolvesTheBaseStyle;
    procedure TestADialogTakesItsOwnersController;
    procedure TestAChangeAfterTheFormWasFreedDoesNotTouchIt;
  end;

implementation

type
  { The form under test: counts ChromeThemeChanged, the one re-apply. }
  TThemeForm = class(TTyForm)
  protected
    procedure ChromeThemeChanged; override;
  public
    Changes: Integer;
    function MakeTitleBar: TTyTitleBar;
  end;

  TThemeDialog = class(TTyDialog)
  protected
    procedure ChromeThemeChanged; override;
  public
    Changes: Integer;
  end;

  { The streamed form: something invalidates it inside its inherited Loaded, after csLoading is
    gone -- here a Resize that repaints, as an application's OnResize can: a form file written by
    the IDE streams ClientWidth / ClientHeight, which TControl.Loaded turns into a size there.
    Without FThemeHold that Invalidate re-applied the chrome a second time (A5). }
  TStreamForm = class(TThemeForm)
  private
    FInLoaded: Boolean;
  protected
    procedure Loaded; override;
    procedure Resize; override;
  public
    LoadedInvalidates: Integer;
  end;

  { A3: a descendant whose StyleClasses answer changes without StyleClass changing. }
  TFlipForm = class(TThemeForm)
  protected
    function StyleClasses: string; override;
  public
    Flip: Boolean;
    procedure SetFlip(AValue: Boolean);
  end;

procedure TStreamForm.Loaded;
begin
  FInLoaded := True;
  try
    inherited Loaded;
  finally
    FInLoaded := False;
  end;
end;

procedure TStreamForm.Resize;
begin
  inherited Resize;
  if FInLoaded and not (csLoading in ComponentState) then
  begin
    Inc(LoadedInvalidates);
    Invalidate;
  end;
end;

function TFlipForm.StyleClasses: string;
begin
  if Flip then Result := 'flip' else Result := inherited StyleClasses;
end;

procedure TFlipForm.SetFlip(AValue: Boolean);
begin
  Flip := AValue;
  StyleClassesChanged;   // the documented way to say so
end;

procedure TThemeForm.ChromeThemeChanged;
begin
  Inc(Changes);
  inherited ChromeThemeChanged;
end;

function TThemeForm.MakeTitleBar: TTyTitleBar;
begin
  Result := TTyTitleBar.Create(Self);   // owned: auto-associates (Notification)
  Result.Parent := Self;
  Result.Align := alTop;
end;

procedure TThemeDialog.ChromeThemeChanged;
begin
  Inc(Changes);
  inherited ChromeThemeChanged;
end;

function Hex(R, G, B: Byte): TColor;
begin
  Result := RGBToColor(R, G, B);
end;

{ The form's background through PaintBackgroundInto onto a sentinel-filled bitmap: the centre
  pixel as an LCL colour, or clFuchsia (the sentinel) when nothing was painted. }
function IntoCentre(AForm: TTyForm; out APainted: Boolean): TColor;
var
  bmp: TBGRABitmap;
  px: TBGRAPixel;
begin
  bmp := TBGRABitmap.Create(AForm.ClientWidth, AForm.ClientHeight, BGRA(255, 0, 255, 255));
  try
    APainted := AForm.PaintBackgroundInto(bmp, 1);
    px := bmp.GetPixel(bmp.Width div 2, bmp.Height div 2);
    Result := RGBToColor(px.red, px.green, px.blue);
  finally
    bmp.Free;
  end;
end;

{ The same through PaintBackgroundCached, onto a canvas, with DoubleBuffered as given. }
function CachedCentre(AForm: TTyForm; ADoubleBuffered: Boolean): TColor;
var
  bmp: Graphics.TBitmap;
begin
  AForm.DoubleBuffered := ADoubleBuffered;
  AForm.DropBackgroundCache;
  bmp := Graphics.TBitmap.Create;
  try
    bmp.PixelFormat := pf24bit;
    bmp.SetSize(AForm.ClientWidth, AForm.ClientHeight);
    bmp.Canvas.Brush.Color := clFuchsia;   // sentinel: what nothing painted
    bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
    AForm.PaintBackgroundCached(bmp.Canvas, bmp.Width, bmp.Height);
    Result := bmp.Canvas.Pixels[bmp.Width div 2, bmp.Height div 2];
  finally
    bmp.Free;
  end;
end;

function NewForm(AW: Integer = 240; AH: Integer = 160): TThemeForm;
begin
  Result := TThemeForm.CreateNew(nil);
  Result.SetBounds(0, 0, AW, AH);
end;

{ ===== TFormThemeTest ======================================================== }

procedure TFormThemeTest.TestNoControllerPaintsTheDefaultTheme;
var
  f: TThemeForm;
  painted, db: Boolean;
begin
  // #563. Red on ActiveController answering nil for a top-level form (the old early exit in
  // PaintBackgroundInto): nothing themed is painted and the LCL Color shows.
  TyDefaultController.LoadThemeCss('TyForm { background: #123456; }');
  f := NewForm;
  try
    AssertTrue('precondition: no Controller', f.Controller = nil);
    AssertTrue('the active controller is the default one', f.ActiveController = TyDefaultController);
    AssertEquals('painted from the default theme', Hex($12, $34, $56), IntoCentre(f, painted));
    AssertTrue('PaintBackgroundInto answers True', painted);
    for db := False to True do
      AssertEquals('through the cache, DoubleBuffered=' + BoolToStr(db, True),
        Hex($12, $34, $56), CachedCentre(f, db));
  finally
    f.Free;
    TyDefaultController.LoadThemeCss('');
  end;
end;

procedure TFormThemeTest.TestASwitchOnItsOwnControllerReachesTheForm;
var
  f: TThemeForm;
  bar: TTyTitleBar;
  ctl: TTyStyleController;
  n: Integer;
begin
  // #568. Red when the top-level form is not a registered styleable of its controller: a
  // switch made on it without ApplyChromeTheme leaves Color, the bar's Color and height stale.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.Density := tdModern;
    ctl.LoadThemeCss('TyForm { background: #102030; } TyTitleBar { background: #405060; }');
    ctl.LoadThemeCssAdditive(':root { --titlebar-height: 40px; }');   // over the density pack's
    bar := f.MakeTitleBar;
    f.Controller := ctl;
    AssertEquals('A: Color', Hex($10, $20, $30), f.Color);
    AssertEquals('A: the bar''s Color', Hex($40, $50, $60), bar.Color);
    AssertEquals('A: the bar''s height', MulDiv(40, bar.Font.PixelsPerInch, 96), bar.Height);
    n := f.Changes;
    // B: the density pack's 48 px, other colours -- and no ApplyChromeTheme
    ctl.LoadThemeCss('TyForm { background: #A0B0C0; } TyTitleBar { background: #C0B0A0; }');
    AssertEquals('B: ChromeThemeChanged ran once for the switch', 1, f.Changes - n);
    AssertEquals('B: Color', Hex($A0, $B0, $C0), f.Color);
    AssertEquals('B: the bar''s Color', Hex($C0, $B0, $A0), bar.Color);
    AssertEquals('B: CurrentStyle', Hex($A0, $B0, $C0), TyColorToLCL(f.CurrentStyle.Background.Color));
    AssertEquals('B: the bar''s height', MulDiv(48, bar.Font.PixelsPerInch, 96), bar.Height);
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormThemeTest.TestASwitchOnTheDefaultControllerReachesTheForm;
var
  f: TThemeForm;
  bar: TTyTitleBar;
  n: Integer;
begin
  // #563 + #568. Red when the form without a Controller is not registered with the default
  // controller: the switch reaches its controls but not the form.
  f := NewForm;
  try
    bar := f.MakeTitleBar;
    f.Invalidate;
    n := f.Changes;
    TyDefaultController.LoadThemeCss('TyForm { background: #2A3B4C; } TyTitleBar { background: #4C3B2A; }');
    AssertEquals('ChromeThemeChanged ran once', 1, f.Changes - n);
    AssertEquals('Color', Hex($2A, $3B, $4C), f.Color);
    AssertEquals('the bar''s Color', Hex($4C, $3B, $2A), bar.Color);
    AssertEquals('CurrentStyle', Hex($2A, $3B, $4C), TyColorToLCL(f.CurrentStyle.Background.Color));
  finally
    f.Free;
    TyDefaultController.LoadThemeCss('');   // shared: put it back
  end;
end;

procedure TFormThemeTest.TestStyleClassResolves;
var
  f: TThemeForm;
  ctl: TTyStyleController;
  painted: Boolean;
begin
  // #566. Red when CurrentStyle resolves without StyleClasses (the old ResolveChromeStyle passed '').
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss('TyForm { background: #F0E0D0; } TyForm.x { background: #010203; }');
    f.Controller := ctl;
    AssertEquals('setup', Hex($F0, $E0, $D0), IntoCentre(f, painted));
    f.StyleClass := 'x';
    AssertEquals('StyleClass x: painted', Hex($01, $02, $03), IntoCentre(f, painted));
    AssertEquals('StyleClass x: Color', Hex($01, $02, $03), f.Color);
    f.StyleClass := '';
    AssertEquals('cleared: painted', Hex($F0, $E0, $D0), IntoCentre(f, painted));
    AssertEquals('cleared: Color', Hex($F0, $E0, $D0), f.Color);
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormThemeTest.TestADialogResolvesTheDialogVariant;
var
  d: TThemeDialog;
  f: TThemeForm;
  ctl: TTyStyleController;
  st: TTyStyleSet;
begin
  // #566. Red when TTyDialog.StyleClasses does not append 'dialog', or puts it in place of the
  // user's StyleClass.
  ctl := TTyStyleController.Create(nil);
  d := TThemeDialog.CreateNew(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss('TyForm { background: #F0F0F0; color: #000000; } ' +
      'TyForm.dialog { background: #0A0B0C; } TyForm.x { color: #112233; }');
    d.Controller := ctl;
    f.Controller := ctl;
    AssertEquals('a dialog: TyForm.dialog', Hex($0A, $0B, $0C),
      TyColorToLCL(d.CurrentStyle.Background.Color));
    AssertEquals('a form on the same controller: not', Hex($F0, $F0, $F0),
      TyColorToLCL(f.CurrentStyle.Background.Color));
    d.StyleClass := 'x';
    st := d.CurrentStyle;
    AssertEquals('StyleClass x on a dialog: dialog still', Hex($0A, $0B, $0C),
      TyColorToLCL(st.Background.Color));
    AssertEquals('... and x too', Hex($11, $22, $33), TyColorToLCL(st.TextColor));
  finally
    f.Free;
    d.Free;
    ctl.Free;
  end;
end;

procedure TFormThemeTest.TestADisabledFormResolvesDisabled;
var
  f: TThemeForm;
  ctl: TTyStyleController;
  painted: Boolean;
begin
  // #566 (states). Red when CurrentStates answers [] for a disabled form.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss('TyForm { background: #F0F0F0; } TyForm:disabled { background: #303132; }');
    f.Controller := ctl;
    f.Enabled := False;
    AssertEquals('disabled: CurrentStyle', Hex($30, $31, $32),
      TyColorToLCL(f.CurrentStyle.Background.Color));
    AssertEquals('disabled: painted', Hex($30, $31, $32), IntoCentre(f, painted));
    AssertEquals('disabled: Color', Hex($30, $31, $32), f.Color);
    f.Enabled := True;
    AssertEquals('enabled again: Color', Hex($F0, $F0, $F0), f.Color);
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormThemeTest.TestAnOverrideGradientReachesTheControlsOnTheForm;
var
  f: TThemeForm;
  ctl: TTyStyleController;
  btn: TTyButton;
  fill: TTyFill;
begin
  // #569. Red when the form is not a background host (OwnBackground False / not asked): the
  // child rebuilt the form's background from the theme's bare TyForm rule -- a solid -- and
  // never saw the gradient the form's StyleOverride paints.
  ctl := TTyStyleController.Create(nil);
  f := NewForm(300, 200);
  try
    ctl.LoadThemeCss('TyForm { background: #F0F0F0; }');
    f.Controller := ctl;
    f.StyleOverride := 'background: linear-gradient(90deg, #FF0000, #0000FF);';
    btn := TTyButton.Create(f);
    btn.Controller := ctl;
    btn.Parent := f;
    btn.SetBounds(0, 40, 120, 30);   // at the left edge: the slice starts where the ramp does
    AssertTrue('resolved', TyResolveParentBgFill(btn, Rect(0, 0, btn.Width, btn.Height), fill, True));
    AssertEquals('a gradient, not the theme''s solid', Ord(tfkLinearGradient), Ord(fill.Kind));
    AssertTrue('starts on the override''s red side: ' + IntToHex(fill.GradFrom, 8),
      (TyRedOf(fill.GradFrom) > TyBlueOf(fill.GradFrom) + 100) and (TyGreenOf(fill.GradFrom) < 30));
    AssertTrue('runs towards its blue: ' + IntToHex(fill.GradTo, 8),
      (TyBlueOf(fill.GradTo) > TyBlueOf(fill.GradFrom) + 20)
      and (TyRedOf(fill.GradTo) < TyRedOf(fill.GradFrom) - 20));
    // a solid override: the colour, as before
    f.StyleOverride := 'background: #0C0D0E;';
    AssertTrue('resolved (solid)', TyResolveParentBgFill(btn, Rect(0, 0, btn.Width, btn.Height), fill, True));
    AssertEquals('solid: the colour', Ord(tfkSolid), Ord(fill.Kind));
    AssertEquals('solid: the override''s', Hex($0C, $0D, $0E), TyColorToLCL(fill.Color));
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormThemeTest.TestAFreedControllerFallsBackAndKeepsFollowing;
var
  f: TThemeForm;
  ctl: TTyStyleController;
  n: Integer;
begin
  // Review focus 2. Red when the free notification leaves the form unbound: it would resolve
  // from the default controller (ActiveController) but no switch on it would reach the form.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss('TyForm { background: #405060; }');
    f.Controller := ctl;
    AssertEquals('setup', Hex($40, $50, $60), f.Color);
    ctl.Free;
    ctl := nil;
    AssertTrue('Controller cleared', f.Controller = nil);
    AssertTrue('the default controller answers', f.ActiveController = TyDefaultController);
    n := f.Changes;
    TyDefaultController.LoadThemeCss('TyForm { background: #0F1E2D; }');
    AssertEquals('a switch on the default one reaches it', 1, f.Changes - n);
    AssertEquals('... CurrentStyle', Hex($0F, $1E, $2D), TyColorToLCL(f.CurrentStyle.Background.Color));
    AssertEquals('... Color (the theme''s, so it follows)', Hex($0F, $1E, $2D), f.Color);
  finally
    f.Free;
    ctl.Free;
    TyDefaultController.LoadThemeCss('');
  end;
end;

const
  cStreamLfm =
    'object ThemeStreamForm: TStreamForm' + LineEnding +
    '  Left = 0' + LineEnding +
    '  Top = 0' + LineEnding +
    '  ClientWidth = 320' + LineEnding +
    '  ClientHeight = 200' + LineEnding +
    '  Controller = Ctl1' + LineEnding +
    '  StyleOverride = ''border-width: 0;''' + LineEnding +
    '  StyleClass = ''x''' + LineEnding +
    '  TitleBar = Bar1' + LineEnding +
    '  object Ctl1: TTyStyleController' + LineEnding +
    '  end' + LineEnding +
    '  object Bar1: TTyTitleBar' + LineEnding +
    '    Left = 0' + LineEnding +
    '    Top = 0' + LineEnding +
    '    Width = 320' + LineEnding +
    '    Height = 32' + LineEnding +
    '    Align = alTop' + LineEnding +
    '  end' + LineEnding +
    'end' + LineEnding;

procedure TFormThemeTest.TestAStreamedFormIsThemedOnceInLoaded;
var
  f: TStreamForm;
  txt, bin: TStringStream;
  outBin, outTxt: TMemoryStream;
  s: string;
  n: Integer;
begin
  // Review focus 1. Red when Loaded themes the form more than once (Controller + StyleOverride +
  // a title bar used to give three chrome applications), or when StyleClass is not streamed.
  // Mutation (A5): FThemeHold removed -- the Invalidate inside inherited Loaded re-applies.
  RegisterClass(TTyTitleBar);
  RegisterClass(TTyStyleController);
  f := TStreamForm.CreateNew(nil);
  txt := TStringStream.Create(cStreamLfm);
  bin := TStringStream.Create('');
  outBin := TMemoryStream.Create;
  outTxt := TMemoryStream.Create;
  try
    ObjectTextToBinary(txt, bin);
    bin.Position := 0;
    n := f.Changes;
    bin.ReadComponent(f);
    AssertTrue('the fixture invalidated the form inside Loaded', f.LoadedInvalidates > 0);
    AssertEquals('exactly one ChromeThemeChanged for the streamed form', 1, f.Changes - n);
    AssertEquals('StyleClass read', 'x', f.StyleClass);
    AssertNotNull('the controller streamed', f.Controller);
    AssertNotNull('the bar streamed', f.TitleBar);
    AssertTrue('the bar themed by it', f.TitleBar.Controller = f.Controller);
    outBin.WriteComponent(f);
    outBin.Position := 0;
    ObjectBinaryToText(outBin, outTxt);
    SetString(s, PChar(outTxt.Memory), outTxt.Size);
    AssertTrue('StyleClass written back', Pos('StyleClass = ''x''', s) > 0);
  finally
    outTxt.Free;
    outBin.Free;
    bin.Free;
    txt.Free;
    f.Free;
  end;
end;

procedure TFormThemeTest.TestAnEmbeddedFormFollowsItsHostsController;
var
  host, g: TThemeForm;
  page: TPanel;
  ctl: TTyStyleController;
  bar: TTyTitleBar;
  n: Integer;
begin
  // #568 with #314. Red when the embedded form is not bound to the controller it inherits (the
  // host's), or when un-parenting does not give its own colours back.
  ctl := TTyStyleController.Create(nil);
  host := NewForm(640, 480);
  g := NewForm(300, 200);
  try
    ctl.LoadThemeCss('TyForm { background: #203040; } TyTitleBar { background: #405020; }');
    host.Controller := ctl;
    page := TPanel.Create(host);
    page.Align := alClient;
    page.Parent := host;
    bar := g.MakeTitleBar;
    g.Color := clRed;
    bar.Color := clLime;
    g.Parent := page;
    AssertTrue('embedded', g.IsEmbedded);
    AssertTrue('inherits the host''s controller', g.ActiveController = ctl);
    AssertEquals('themed by it', Hex($20, $30, $40), g.Color);
    n := g.Changes;
    ctl.LoadThemeCss('TyForm { background: #607080; } TyTitleBar { background: #807060; }');
    AssertEquals('the host''s switch reaches it once', 1, g.Changes - n);
    AssertEquals('Color follows', Hex($60, $70, $80), g.Color);
    AssertEquals('the bar''s too', Hex($80, $70, $60), bar.Color);
    g.Parent := nil;
    AssertEquals('taken off: its Color back', clRed, g.Color);
    AssertEquals('... and the bar''s', clLime, bar.Color);
    AssertTrue('a window again: the default controller', g.ActiveController = TyDefaultController);
    n := g.Changes;
    ctl.LoadThemeCss('TyForm { background: #102010; }');
    AssertEquals('the host''s controller no longer reaches it', 0, g.Changes - n);
  finally
    g.Free;
    host.Free;
    ctl.Free;
  end;
end;

procedure TFormThemeTest.TestApplyChromeThemeStillBindsAndThemes;
var
  f: TThemeForm;
  bar: TTyTitleBar;
  ctl: TTyStyleController;
  n: Integer;
begin
  // Red when ApplyChromeTheme stops assigning the controller (to the form, the bar and its
  // buttons -- its documented contract) or stops forcing the re-apply.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss('TyForm { background: #556677; } TyTitleBar { background: #776655; }');
    bar := f.MakeTitleBar;
    f.ApplyChromeTheme(ctl);
    AssertTrue('bound', f.Controller = ctl);
    AssertTrue('the bar too', bar.Controller = ctl);
    AssertTrue('its close button too', bar.CloseButton.Controller = ctl);
    AssertEquals('themed', Hex($55, $66, $77), f.Color);
    AssertEquals('the bar themed', Hex($77, $66, $55), bar.Color);
    n := f.Changes;
    f.ApplyChromeTheme(ctl);
    { A4 (review of Task 4): called again with nothing moved, it re-applies nothing -- it used to
      force a second whole re-apply (TestApplyChromeThemeAfterASwitchDoesNotRedoIt). }
    AssertEquals('called again, nothing moved: no second re-apply', 0, f.Changes - n);
    AssertTrue('still bound', f.Controller = ctl);
    AssertEquals('still themed', Hex($55, $66, $77), f.Color);
    n := f.Changes;
    ctl.LoadThemeCss('TyForm { background: #112211; }');
    AssertEquals('registered once: one ChromeThemeChanged per switch', 1, f.Changes - n);
    AssertEquals('follows', Hex($11, $22, $11), f.Color);
    f.ApplyChromeTheme(nil);   // nil: nothing happens
    AssertTrue('nil changes nothing', f.Controller = ctl);
  finally
    f.Free;
    ctl.Free;
  end;
end;

{ ===== A3: StyleClasses that a descendant changes ============================== }

procedure TFormThemeTest.TestAStyleClassesAnswerThatFlipsReappliesTheChrome;
var
  f: TFlipForm;
  ctl: TTyStyleController;
  painted: Boolean;
  n: Integer;
begin
  // Red when a changed StyleClasses answer re-applies nothing: the paint path already resolves
  // the new classes, the form's Color (and bar, effects, backdrop) stay the old ones. Mutation:
  // StyleClassesChanged no longer clears the key.
  ctl := TTyStyleController.Create(nil);
  f := TFlipForm.CreateNew(nil);
  try
    f.SetBounds(0, 0, 240, 160);
    ctl.LoadThemeCss('TyForm { background: #F0E0D0; } TyForm.flip { background: #0A1B2C; }');
    f.Controller := ctl;
    AssertEquals('setup: Color', Hex($F0, $E0, $D0), f.Color);
    n := f.Changes;
    f.SetFlip(True);
    AssertEquals('flipped: painted', Hex($0A, $1B, $2C), IntoCentre(f, painted));
    AssertEquals('flipped: Color re-applied', Hex($0A, $1B, $2C), f.Color);
    AssertEquals('flipped: one re-apply', 1, f.Changes - n);
    f.SetFlip(False);
    AssertEquals('back: Color', Hex($F0, $E0, $D0), f.Color);
  finally
    f.Free;
    ctl.Free;
  end;
end;

{ ===== A4: what a state change costs ============================================ }

procedure TFormThemeTest.TestAStateWithoutARuleCostsNoChrome;
var
  f: TThemeForm;
  bar: TTyTitleBar;
  ctl: TTyStyleController;
  n: Integer;
  fx: Cardinal;
begin
  // Red when a state change runs the whole chrome: ChromeThemeChanged (window effects, backdrop,
  // frame model, every child invalidated) for a disabled form on a theme that has no
  // TyForm:disabled, and the bar height derived again, undoing the one the application set.
  // Mutation: the state branch of ApplyTheme calls ChromeThemeChanged.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss('TyForm { background: #F0F0F0; } TyTitleBar { background: #E0E0E0; }');
    bar := f.MakeTitleBar;
    f.Controller := ctl;
    f.HandleNeeded;   // window effects are applied to a window only
    bar.Height := 57;   // set in code, not pinned through TitleHeight
    n := f.Changes;
    fx := TyWindowEffectApplies;
    f.Enabled := False;
    f.Invalidate;   // whatever else invalidates it: the key stays where it is now
    AssertTrue('precondition: disabled', not f.Enabled);
    AssertEquals('no chrome re-apply', 0, f.Changes - n);
    AssertEquals('no window-effect apply', 0, Integer(TyWindowEffectApplies - fx));
    AssertEquals('the bar height the application set survives', 57, bar.Height);
    AssertEquals('Color as before', Hex($F0, $F0, $F0), f.Color);
    f.Enabled := True;
    AssertEquals('enabled again: no re-apply either', 0, f.Changes - n);
    AssertEquals('... and the height still', 57, bar.Height);
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormThemeTest.TestAStateRuleRecoloursAndKeepsTheBarHeight;
var
  f: TThemeForm;
  bar: TTyTitleBar;
  ctl: TTyStyleController;
  painted, db: Boolean;
  fx: Cardinal;
begin
  // Red when a state that changes the style is not applied (Color, the painted background), or
  // when applying it derives the bar height again. Mutation: ThemeChromeColors called with the
  // bar height on the state branch.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss('TyForm { background: #F0F0F0; } TyForm:disabled { background: #303132; }');
    bar := f.MakeTitleBar;
    f.Controller := ctl;
    f.HandleNeeded;
    bar.Height := 57;
    fx := TyWindowEffectApplies;
    f.Enabled := False;
    AssertEquals('disabled: Color', Hex($30, $31, $32), f.Color);
    AssertEquals('disabled: painted', Hex($30, $31, $32), IntoCentre(f, painted));
    for db := False to True do
      AssertEquals('disabled: through the cache, DoubleBuffered=' + BoolToStr(db, True),
        Hex($30, $31, $32), CachedCentre(f, db));
    AssertEquals('the bar height survives', 57, bar.Height);
    AssertTrue('the window effects follow the new style (border colour)',
      TyWindowEffectApplies - fx >= 1);
    f.Enabled := True;
    AssertEquals('enabled: Color back', Hex($F0, $F0, $F0), f.Color);
    AssertEquals('... the height still', 57, bar.Height);
  finally
    f.Free;
    ctl.Free;
  end;
end;

function GreenTheme: string;
begin
  Result := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'themes' + PathDelim + 'green.tycss';
end;

procedure TFormThemeTest.TestApplyChromeThemeAfterASwitchDoesNotRedoIt;
var
  f: TThemeForm;
  bar: TTyTitleBar;
  ctl, other: TTyStyleController;
  n, b: Integer;
begin
  // Red when ApplyChromeTheme with the controller the form already follows re-applies the whole
  // chrome after the form has followed the switch by itself: two backdrop builds per switch on
  // an image theme. Mutation: ApplyChromeTheme forces the re-apply (ApplyTheme(True)).
  AssertTrue('green.tycss is there', FileExists(GreenTheme));
  ctl := TTyStyleController.Create(nil);
  other := TTyStyleController.Create(nil);
  f := NewForm(320, 240);
  try
    bar := f.MakeTitleBar;
    ctl.ThemeFile := GreenTheme;   // an image theme: the form builds a backdrop
    n := f.Changes;
    b := f.BackdropBuilds;
    f.ApplyChromeTheme(ctl);   // (b) never themed by it: themed
    AssertEquals('first: one re-apply', 1, f.Changes - n);
    AssertEquals('first: one backdrop', 1, f.BackdropBuilds - b);
    // the application's switch: the form follows by itself ...
    ctl.ThemeFile := '';
    ctl.ThemeFile := GreenTheme;
    n := f.Changes;
    b := f.BackdropBuilds;
    f.ApplyChromeTheme(ctl);   // ... and the application calls this after it
    AssertEquals('after a switch it followed: no second re-apply', 0, f.Changes - n);
    AssertEquals('... and no second backdrop', 0, f.BackdropBuilds - b);
    // (a) the contract still holds: the controller is assigned to the bar and its buttons
    bar.Controller := other;
    bar.CloseButton.Controller := other;
    f.ApplyChromeTheme(ctl);
    AssertTrue('(a) the bar has it again', bar.Controller = ctl);
    AssertTrue('(a) its close button too', bar.CloseButton.Controller = ctl);
    // (c) a change made on the model directly (no Changed): the version moved, re-applied
    ctl.Model.LoadFromCss('TyForm { background: #123123; }');
    n := f.Changes;
    f.ApplyChromeTheme(ctl);
    AssertEquals('(c) a model change: re-applied', 1, f.Changes - n);
    AssertEquals('(c) ... the new colour', Hex($12, $31, $23), f.Color);
  finally
    f.Free;
    other.Free;
    ctl.Free;
  end;
end;

procedure TFormThemeTest.TestAPPIChangeDoesNotReapplyTheChrome;
var
  f: TThemeForm;
  ctl: TTyStyleController;
  n: Integer;
begin
  // Red while the PPI is in the theme key: a monitor change re-applied the whole chrome
  // (colours, effects, backdrop, bar height) although none of it depends on the PPI -- the
  // backdrop keys on it itself (RebuildBackdrop), the bar height has DoAutoAdjustLayout, the
  // window effects carry no length. Mutation: the PPI back in the key.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss('TyForm { background: #405060; }');
    f.Controller := ctl;
    n := f.Changes;
    f.Font.PixelsPerInch := 144;
    f.Invalidate;
    AssertEquals('no re-apply for a PPI change', 0, f.Changes - n);
    AssertEquals('Color as before', Hex($40, $50, $60), f.Color);
  finally
    f.Free;
    ctl.Free;
  end;
end;

{ ===== A5: tests the review found missing ======================================= }

procedure TFormThemeTest.TestADialogWithoutADialogRuleResolvesTheBaseStyle;
var
  d: TThemeDialog;
  f: TThemeForm;
  ctl: TTyStyleController;
  sd, sf: TTyStyleSet;
begin
  // Red when the 'dialog' class changes anything on a theme that has no TyForm.dialog rule (a
  // class match that falls through to another rule, a lost declaration). Mutation:
  // TTyDialog.StyleClasses answers 'dialog x'... any class a theme rule matches.
  ctl := TTyStyleController.Create(nil);
  d := TThemeDialog.CreateNew(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss('TyForm { background: #E1E2E3; color: #102030; border-color: #405060; ' +
      'border-width: 2px; border-radius: 6px; window-shadow: false; } TyForm.x { background: #000001; }');
    d.Controller := ctl;
    f.Controller := ctl;
    sd := d.CurrentStyle;
    sf := f.CurrentStyle;
    AssertTrue('the same declarations', sd.Present = sf.Present);
    AssertEquals('background', Integer(sf.Background.Color), Integer(sd.Background.Color));
    AssertEquals('background kind', Ord(sf.Background.Kind), Ord(sd.Background.Kind));
    AssertEquals('color', Integer(sf.TextColor), Integer(sd.TextColor));
    AssertEquals('border colour', Integer(sf.BorderColor), Integer(sd.BorderColor));
    AssertEquals('border width', sf.BorderWidth, sd.BorderWidth);
    AssertEquals('radius', sf.BorderRadius, sd.BorderRadius);
    AssertEquals('window shadow', sf.WindowShadow, sd.WindowShadow);
    AssertEquals('and it is the base rule''s', Hex($E1, $E2, $E3), TyColorToLCL(sd.Background.Color));
  finally
    f.Free;
    d.Free;
    ctl.Free;
  end;
end;

procedure TFormThemeTest.TestADialogTakesItsOwnersController;
var
  owner: TThemeForm;
  d: TThemeDialog;
  ctl: TTyStyleController;
begin
  // Red when ApplyOwnerController (what the dialog's DoShow runs) does not bind the dialog to
  // the controller of the form that owns it, or its title bar does not follow. Mutation: the
  // dialog keeps the default controller.
  ctl := TTyStyleController.Create(nil);
  owner := NewForm(400, 300);
  try
    ctl.LoadThemeCss('TyForm { background: #213243; } TyTitleBar { background: #435465; }');
    owner.Controller := ctl;
    d := TThemeDialog.CreateNew(owner);
    AssertTrue('precondition: not yet', d.ActiveController <> ctl);
    d.ApplyOwnerController;
    AssertTrue('the owner''s controller', d.Controller = ctl);
    AssertTrue('resolves from it', d.ActiveController = ctl);
    AssertEquals('themed by it', Hex($21, $32, $43), d.Color);
    AssertNotNull('the dialog has a title bar', d.TitleBar);
    AssertTrue('its bar follows', d.TitleBar.Controller = ctl);
    AssertEquals('... the bar''s colour', Hex($43, $54, $65), d.TitleBar.Color);
    ctl.LoadThemeCss('TyForm { background: #657687; } TyTitleBar { background: #879809; }');
    AssertEquals('and follows a switch', Hex($65, $76, $87), d.Color);
    AssertEquals('... the bar too', Hex($87, $98, $09), d.TitleBar.Color);
  finally
    owner.Free;   // frees the dialog it owns
    ctl.Free;
  end;
end;

procedure TFormThemeTest.TestAChangeAfterTheFormWasFreedDoesNotTouchIt;
var
  f, g: TThemeForm;
  ctl: TTyStyleController;
begin
  // Red when a freed form stays registered with the controller it resolved from: the next
  // Changed calls Invalidate on freed memory (poisoned here, so it cannot pass by luck).
  // Mutation: Destroy does not TyReleaseController.
  ctl := TTyStyleController.Create(nil);
  BeginPoison;
  try
    f := NewForm;
    f.Controller := ctl;          // its own controller
    g := NewForm;                 // the default one
    g.Invalidate;
    f.Free;
    g.Free;
    ctl.LoadThemeCss('TyForm { background: #010101; }');
    TyDefaultController.LoadThemeCss('TyForm { background: #020202; }');
    AssertTrue('no freed form was touched', True);
  finally
    EndPoison;
    ctl.Free;
    TyDefaultController.LoadThemeCss('');
  end;
end;

initialization
  RegisterTest(TFormThemeTest);

end.
