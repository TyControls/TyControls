unit test.titlebar.ink;
{ #790: a control on a title bar takes the ink the theme has for that bar. On a button with a
  background of its own there that ink could not be read: white on white in office's light mode. And
  the caption of a check box did not take it at all: blue on blue in office and xp.

  Both are put right only where the text cannot be read; what could be read keeps its colour. }
{$mode objfpc}{$H+}
interface

uses
  Classes, SysUtils, Types, Controls, Forms, Graphics, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Css.Values, tyControls.Controller, tyControls.StyleModel,
  tyControls.BuiltinThemes, tyControls.Base, tyControls.Button, tyControls.GlyphButtons,
  tyControls.ButtonGroup, tyControls.CheckBox, tyControls.ToggleSwitch, tyControls.TyLabel, tyControls.Form;

type
  TTitleBarInkTest = class(TTestCase)
  private
    FInFull, FThin: Integer;   // disabled captions in the ink of the bar, as it is and thinner
    FForm: TForm;
    FCtl: TTyStyleController;
    FBar: TTyTitleBar;
    { Calls ADo for every built-in theme in both modes, the controls repainted for it. }
    procedure EveryTheme(ADo: TNotifyEvent);
    function Where: string;
    procedure CheckButtons(Sender: TObject);
    procedure CheckCaptions(Sender: TObject);
    procedure CheckSwitch(Sender: TObject);
    procedure CheckOffTheBar(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheContrastOfTwoColours;
    procedure TestTheTextOfAButtonReadsInEveryTheme;
    procedure TestTheCaptionOfACheckBoxReadsInEveryTheme;
    procedure TestASwitchKeepsItsInk;
    procedure TestOffTheTitleBarNothingChanges;
    procedure TestABackgroundTheApplicationGives;
    procedure TestWhenAnInkIsLost;
    procedure TestTheSegmentsOfAButtonGroup;
    procedure TestTheCaptionIsDrawnInIt;
  end;

implementation

type
  TButtonAccess = class(TTyButton);
  TSpeedAccess = class(TTySpeedButton);
  TGroupAccess = class(TTyButtonGroup);
  TCheckAccess = class(TTyCheckBox);
  TRadioAccess = class(TTyRadioButton);
  TSwitchAccess = class(TTyToggleSwitch);
  TLabelAccess = class(TTyLabel);

const
  cStates: array[0..4] of TTyStateSet = ([], [tysHover], [tysActive], [tysSelected], [tysDisabled]);

procedure TTitleBarInkTest.SetUp;
begin
  TyRegisterBuiltinThemes;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 600, 200);
  FForm.Font.PixelsPerInch := 96;
  FCtl := TTyStyleController.Create(nil);
  FBar := TTyTitleBar.Create(FForm);
  FBar.Controller := FCtl;
  FBar.Parent := FForm;
  FBar.Align := alNone;
  FBar.SetBounds(0, 0, 600, 32);
end;

procedure TTitleBarInkTest.TearDown;
begin
  FreeAndNil(FForm);   // the controls go before their controller
  FreeAndNil(FCtl);
end;

procedure TTitleBarInkTest.EveryTheme(ADo: TNotifyEvent);
var
  name, mode: string;
begin
  for name in TyBuiltinThemeNames do
    for mode in TStringArray.Create('light', 'dark') do
    begin
      FCtl.ThemeName := name;
      FCtl.Mode := mode;
      ADo(nil);
    end;
end;

function TTitleBarInkTest.Where: string;
begin
  Result := FCtl.ThemeName + ', ' + FCtl.Mode + ', ';
end;

{ The lesser contrast at the two ends of AFill; -1 where that is no opaque colour. }
function Reads(AInk: TTyColor; const AFill: TTyFill): Double;
var
  a, b: TTyColor;

  function On_(AUnder: TTyColor): Double;
  var
    part: Integer;

    function Mix(ATop, ABelow: Byte): Byte;
    begin
      Result := (ATop * part + ABelow * (255 - part)) div 255;
    end;

  begin
    part := TyAlphaOf(AInk);
    Result := TyContrast(TyRGB(Mix(TyRedOf(AInk), TyRedOf(AUnder)), Mix(TyGreenOf(AInk),
      TyGreenOf(AUnder)), Mix(TyBlueOf(AInk), TyBlueOf(AUnder))), AUnder);
  end;

begin
  if AFill.Kind = tfkSolid then
  begin
    a := AFill.Color;
    b := a;
  end
  else if AFill.Kind = tfkLinearGradient then
  begin
    a := AFill.GradFrom;
    b := AFill.GradTo;
  end
  else
    Exit(-1);
  if (TyAlphaOf(a) < 255) or (TyAlphaOf(b) < 255) then Exit(-1);
  Result := On_(a);
  if On_(b) < Result then Result := On_(b);
end;

procedure TTitleBarInkTest.TestTheContrastOfTwoColours;
begin
  AssertEquals('black and white', 21, TyContrast(TyRGB(0, 0, 0), TyRGB(255, 255, 255)), 0.01);
  AssertEquals('either way round', 21, TyContrast(TyRGB(255, 255, 255), TyRGB(0, 0, 0)), 0.01);
  AssertEquals('the same', 1, TyContrast(TyRGB(40, 90, 150), TyRGB(40, 90, 150)), 0.001);
  AssertEquals('as WCAG has it', 4.54, TyContrast(TyRGB($76, $76, $76), TyRGB(255, 255, 255)), 0.01);
end;

{ In every theme, look and state: with an ink that is lost on the button's own background the button
  has the ink it has off the bar, unless that is no better; with any other it has the bar's. Nothing
  else of its look is another. }
procedure TTitleBarInkTest.CheckButtons(Sender: TObject);
var
  i, st: Integer;
  cls, what: string;
  got, bar, plain: TTyStyleSet;
  c: TControl;
  onBar, off: Double;
begin
  for i := 0 to FBar.ControlCount - 1 do
  begin
    c := FBar.Controls[i];
    if not (c is TTyButton) and not (c is TTySpeedButton) then Continue;
    for cls in TStringArray.Create('', 'ghost', 'primary', 'outline', 'danger') do
      for st := 0 to High(cStates) do
      begin
        if c is TTySpeedButton then
        begin
          TSpeedAccess(c).StyleClass := cls;
          got := TSpeedAccess(c).StyleInState(cStates[st]);
          bar := TSpeedAccess(c).StyleOfClass(Trim(cls + ' on-titlebar'), cStates[st]);
          plain := TSpeedAccess(c).StyleOfClass(cls, cStates[st]);
        end
        else
        begin
          TButtonAccess(c).StyleClass := cls;
          got := TButtonAccess(c).StyleInState(cStates[st]);
          bar := TButtonAccess(c).StyleOfClass(Trim(cls + ' on-titlebar'), cStates[st]);
          plain := TButtonAccess(c).StyleOfClass(cls, cStates[st]);
        end;
        what := Format('%s%s.%s, state %d', [Where, c.ClassName, cls, st]);
        onBar := Reads(bar.TextColor, bar.Background);
        off := Reads(plain.TextColor, bar.Background);
        if (onBar >= 0) and (onBar < 2) and (off > onBar) then
          AssertEquals(what + ': its own ink', IntToHex(plain.TextColor, 8), IntToHex(got.TextColor, 8))
        else
          AssertEquals(what + ': the bar''s ink', IntToHex(bar.TextColor, 8), IntToHex(got.TextColor, 8));
        if (st < 4) and (onBar >= 0) then
          AssertTrue(Format('%s: it reads, %.2f', [what, Reads(got.TextColor, got.Background)]),
            (Reads(got.TextColor, got.Background) >= 2) or (off < 2));
        got.TextColor := bar.TextColor;
        AssertTrue(what + ': nothing else is another', (got.Background.Kind = bar.Background.Kind)
          and (got.Background.Color = bar.Background.Color) and (got.BorderColor = bar.BorderColor)
          and (got.Present = bar.Present) and (got.FontSize = bar.FontSize));
      end;
  end;
end;

procedure TTitleBarInkTest.TestTheTextOfAButtonReadsInEveryTheme;
var
  b: TTyButton;
  s: TTySpeedButton;
begin
  b := TTyButton.Create(FForm);
  b.Controller := FCtl;
  b.Parent := FBar;
  b.SetBounds(20, 3, 64, 24);
  s := TTySpeedButton.Create(FForm);
  s.Controller := FCtl;
  s.Parent := FBar;
  s.SetBounds(90, 3, 64, 24);
  EveryTheme(@CheckButtons);
  { The case that was reported. }
  FCtl.ThemeName := 'office';
  FCtl.Mode := 'light';
  b.StyleClass := '';
  AssertTrue('office, light: it reads well', Reads(TButtonAccess(b).StyleInState([]).TextColor,
    TButtonAccess(b).StyleInState([]).Background) >= 4.5);
  b.StyleClass := 'ghost';
  AssertEquals('a ghost button is on the bar itself', IntToHex(FCtl.Model.ResolveStyle('TyButton',
    'ghost on-titlebar', []).TextColor, 8), IntToHex(TButtonAccess(b).StyleInState([]).TextColor, 8));
end;

{ The box at the left end of the bar, one in the middle and one at the right, as a bar may be a
  gradient: the caption is judged by what is behind it there. }
procedure TTitleBarInkTest.CheckCaptions(Sender: TObject);
var
  i: Integer;
  behind: TTyFill;
  plain, got, bar: TTyColor;
  key, what: string;
  st: TTyStateSet;
  en: Boolean;
begin
  for en := True downto False do
    for i := 0 to FBar.ControlCount - 1 do
    begin
      if not (FBar.Controls[i] is TTyCustomControl) then Continue;
      FBar.Controls[i].Enabled := en;
      if en then st := [tysNormal] else st := [tysDisabled];
      if FBar.Controls[i] is TTyCheckBox then
      begin
        key := 'TyCheckBox';
        got := TCheckAccess(FBar.Controls[i]).CaptionInk;
      end
      else if FBar.Controls[i] is TTyRadioButton then
      begin
        key := 'TyRadioButton';
        got := TRadioAccess(FBar.Controls[i]).CaptionInk;
      end
      else
        Continue;
      what := Format('%s%s at %d, enabled %s', [Where, key, FBar.Controls[i].Left, BoolToStr(en, True)]);
      plain := FCtl.Model.ResolveStyle(key, '', st).TextColor;
      AssertTrue(what + ': setup', TyResolveParentBgFill(FBar.Controls[i], Rect(0, 0,
        FBar.Controls[i].Width, FBar.Controls[i].Height), behind, True));
      if Reads(plain, behind) >= 1.5 then
        AssertEquals(what + ': it reads, and is as it was', IntToHex(plain, 8), IntToHex(got, 8))
      else
      begin
        AssertTrue(Format('%s: it reads, %.2f', [what, Reads(got, behind)]), Reads(got, behind) >= 2);
        { Not the theme's own ink for one there, but the ink of a label: a disabled one takes it
          thinner, where it can be read like that (#750). }
        bar := FCtl.Model.ResolveStyle('TyLabel', 'on-titlebar', []).TextColor;
        if en or (got = FCtl.Model.ResolveStyle(key, 'on-titlebar', st).TextColor) then Continue;
        if got = bar then
        begin
          AssertTrue(what + ': in full only where a thin one is lost',
            Reads(TyAlpha(bar, 0.55), behind) < 2);
          Inc(FInFull);
        end
        else
          Inc(FThin);
      end;
    end;
end;

procedure TTitleBarInkTest.TestTheCaptionOfACheckBoxReadsInEveryTheme;
var
  i: Integer;
  c: TControl;
begin
  for i := 0 to 5 do
  begin
    if i < 3 then
    begin
      c := TTyCheckBox.Create(FForm);
      TTyCheckBox(c).Controller := FCtl;
      TTyCheckBox(c).Checked := i = 1;
    end
    else
    begin
      c := TTyRadioButton.Create(FForm);
      TTyRadioButton(c).Controller := FCtl;
      TTyRadioButton(c).Checked := i = 4;
    end;
    c.Parent := FBar;
    c.SetBounds((i mod 3) * 250, 3, 80, 24);
  end;
  FInFull := 0;
  FThin := 0;
  EveryTheme(@CheckCaptions);
  AssertTrue('setup: both kinds of disabled captions were there', (FInFull > 0) and (FThin > 0));
end;

{ Its text is not on its track, whatever the two colours are. }
procedure TTitleBarInkTest.CheckSwitch(Sender: TObject);
var
  s: TSwitchAccess;
  st: Integer;
begin
  s := TSwitchAccess(FBar.Controls[FBar.ControlCount - 1]);
  for st := 0 to High(cStates) do
    AssertEquals(Format('%sstate %d', [Where, st]), IntToHex(s.StyleOfClass('on-titlebar',
      cStates[st]).TextColor, 8), IntToHex(s.StyleInState(cStates[st]).TextColor, 8));
end;

procedure TTitleBarInkTest.TestASwitchKeepsItsInk;
var
  s: TTyToggleSwitch;
begin
  s := TTyToggleSwitch.Create(FForm);
  s.Controller := FCtl;
  s.Parent := FBar;
  EveryTheme(@CheckSwitch);
end;

procedure TTitleBarInkTest.CheckOffTheBar(Sender: TObject);
var
  b: TButtonAccess;
  c: TCheckAccess;
  st: Integer;
begin
  b := TButtonAccess(FForm.FindComponent('B'));
  c := TCheckAccess(FForm.FindComponent('C'));
  for st := 0 to High(cStates) do
    AssertEquals(Format('%sa button, state %d', [Where, st]), IntToHex(FCtl.Model.ResolveStyle(
      'TyButton', '', cStates[st]).TextColor, 8), IntToHex(b.StyleInState(cStates[st]).TextColor, 8));
  AssertEquals(Where + 'a check box', IntToHex(FCtl.Model.ResolveStyle('TyCheckBox', '',
    [tysNormal]).TextColor, 8), IntToHex(c.CaptionInk, 8));
end;

procedure TTitleBarInkTest.TestOffTheTitleBarNothingChanges;
var
  b: TTyButton;
  c: TTyCheckBox;
begin
  b := TTyButton.Create(FForm);
  b.Name := 'B';
  b.Controller := FCtl;
  b.Parent := FForm;
  c := TTyCheckBox.Create(FForm);
  c.Name := 'C';
  c.Controller := FCtl;
  c.Parent := FForm;
  EveryTheme(@CheckOffTheBar);
end;

{ The application gives a ghost button a white face and leaves the ink to the theme. Where it gives
  both, it has both. }
procedure TTitleBarInkTest.TestABackgroundTheApplicationGives;
var
  b: TButtonAccess;
  l: TLabelAccess;
begin
  FCtl.ThemeName := 'office';
  FCtl.Mode := 'light';
  b := TButtonAccess(TTyButton.Create(FForm));
  b.Controller := FCtl;
  b.Parent := FBar;
  b.StyleClass := 'ghost';
  AssertTrue('setup: white on the bar', b.StyleInState([]).TextColor = TyRGB(255, 255, 255));
  b.StyleOverride := 'background: #FFFFFF;';
  AssertTrue('it reads on white', Reads(b.StyleInState([]).TextColor, b.StyleInState([]).Background)
    >= 3);
  b.StyleOverride := 'background: #FFFFFF; color: #EEEEEE;';
  AssertEquals('the ink it was given', IntToHex(TyRGB($EE, $EE, $EE), 8),
    IntToHex(b.StyleInState([]).TextColor, 8));
  { a control without a window as well }
  l := TLabelAccess(TTyLabel.Create(FForm));
  l.Controller := FCtl;
  l.Parent := FBar;
  AssertTrue('setup: a label is white on the bar', l.StyleInState([]).TextColor = TyRGB(255, 255, 255));
  l.StyleOverride := 'background: #FFFFFF;';
  AssertTrue('and reads on white', Reads(l.StyleInState([]).TextColor, l.StyleInState([]).Background)
    >= 3);
end;

procedure TTitleBarInkTest.TestWhenAnInkIsLost;
var
  look, plain: TTyStyleSet;

  procedure Fill(AFrom, ATo: TTyColor);
  begin
    look.Background := Default(TTyFill);
    look.Background.Kind := tfkLinearGradient;
    look.Background.GradFrom := AFrom;
    look.Background.GradTo := ATo;
  end;

const
  White = TTyColor($FFFFFFFF);
begin
  look := Default(TTyStyleSet);
  look.Present := [tpTextColor, tpBackground];
  look.TextColor := White;
  Fill(TyRGB(0, 0, 0), TyRGB(40, 40, 40));
  AssertFalse('white on black', TyInkIsLost(look));
  Fill(TyRGB(0, 0, 0), White);
  AssertTrue('lost at the far end', TyInkIsLost(look));
  Fill(White, TyRGB(0, 0, 0));
  AssertTrue('lost at the near end', TyInkIsLost(look));
  look.Background.GradTo := TyRGBA(0, 0, 0, 200);
  AssertFalse('what is behind shows through: nothing to tell by', TyInkIsLost(look));
  look.Background := Default(TTyFill);
  look.Background.Kind := tfkSolid;
  look.Background.Color := White;
  look.TextColor := TyRGBA(0, 0, 0, 20);
  AssertTrue('an ink that hardly covers', TyInkIsLost(look));
  look.Present := [tpTextColor];
  AssertFalse('no background', TyInkIsLost(look));

  { the other ink only where it is a better one }
  look.Present := [tpTextColor, tpBackground];
  look.TextColor := TyRGB(200, 200, 200);
  plain := look;
  plain.TextColor := TyRGB(230, 230, 230);
  TyKeepInkReadable(look, plain);
  AssertTrue('a paler one is not taken', look.TextColor = TyRGB(200, 200, 200));
  plain.TextColor := TyRGB(60, 60, 60);
  TyKeepInkReadable(look, plain);
  AssertTrue('a darker one is', look.TextColor = TyRGB(60, 60, 60));
  plain.TextColor := TyRGB(0, 0, 0);
  TyKeepInkReadable(look, plain);
  AssertTrue('and one that reads stays', look.TextColor = TyRGB(60, 60, 60));
end;

{ What colours the middle of ABitmap has, as the darkest and the lightest luminance there. }
procedure Range(ABitmap: TBGRABitmap; const ARect: TRect; out ADark, ALight: Integer);
var
  x, y, l: Integer;
  p: TBGRAPixel;
begin
  ADark := 255;
  ALight := 0;
  for y := ARect.Top to ARect.Bottom - 1 do
    for x := ARect.Left to ARect.Right - 1 do
    begin
      p := ABitmap.GetPixel(x, y);
      l := (p.red * 299 + p.green * 587 + p.blue * 114) div 1000;
      if l < ADark then ADark := l;
      if l > ALight then ALight := l;
    end;
end;

procedure TTitleBarInkTest.TestTheSegmentsOfAButtonGroup;
var
  g: TTyButtonGroup;
  bmp: TBitmap;
  img: TBGRABitmap;
  theme: string;
  seg, dark, light: Integer;
begin
  g := TTyButtonGroup.Create(FForm);
  g.Controller := FCtl;
  g.Parent := FBar;
  g.SetBounds(100, 3, 160, 24);
  g.Items.CommaText := 'MMMM,MMMM';
  g.ItemIndex := 0;
  for theme in TStringArray.Create('office', 'xp', 'showcase') do
  begin
    FCtl.ThemeName := theme;
    FCtl.Mode := 'light';
    bmp := TBitmap.Create;
    try
      bmp.PixelFormat := pf32bit;
      bmp.SetSize(160, 24);
      TGroupAccess(g).RenderTo(bmp.Canvas, Rect(0, 0, 160, 24), 96);
      img := TBGRABitmap.Create(bmp);
      try
        for seg := 0 to 1 do   // the selected one, and the other
        begin
          Range(img, Rect(seg * 80 + 15, 6, seg * 80 + 65, 18), dark, light);
          AssertTrue(Format('%s, segment %d: text on its face, %d to %d', [theme, seg, dark, light]),
            light - dark > 90);
        end;
      finally
        img.Free;
      end;
    finally
      bmp.Free;
    end;
  end;
end;

{ Rendered with the bar behind it: white text on office's blue. }
procedure TTitleBarInkTest.TestTheCaptionIsDrawnInIt;
var
  i, dark, light: Integer;
  c: TTyCustomControl;
  bmp: TBitmap;
  img: TBGRABitmap;
begin
  FCtl.ThemeName := 'office';
  FCtl.Mode := 'light';
  for i := 0 to 1 do
  begin
    if i = 0 then c := TTyCheckBox.Create(FForm) else c := TTyRadioButton.Create(FForm);
    c.Controller := FCtl;
    c.Parent := FBar;
    c.Caption := 'MMMM';
    c.SetBounds(0, 0, 120, 24);
    bmp := TBitmap.Create;
    try
      bmp.PixelFormat := pf32bit;
      bmp.SetSize(120, 24);
      if i = 0 then TCheckAccess(c).RenderTo(bmp.Canvas, Rect(0, 0, 120, 24), 96)
      else TRadioAccess(c).RenderTo(bmp.Canvas, Rect(0, 0, 120, 24), 96);
      img := TBGRABitmap.Create(bmp);
      try
        Range(img, Rect(28, 4, 60, 20), dark, light);
        AssertTrue(Format('%s: its caption stands out, %d to %d', [c.ClassName, dark, light]),
          light - dark > 100);
      finally
        img.Free;
      end;
    finally
      bmp.Free;
    end;
  end;
end;

initialization
  RegisterTest(TTitleBarInkTest);
end.
