unit test.form.titlebarbg;

{$mode objfpc}{$H+}

{ #576: what a title bar that does not cover itself shows is the form's background -- its
  picture, its gradient or its colour -- whether that comes from the theme or from the form's
  own StyleOverride, at run time and in the designer.

  The picture is a file the test writes: left half red, right half blue, stretched over the
  form, so the bar's left end must be red and its right end blue -- neither is the form's flat
  colour (green) nor the sentinel the bar's surface starts as. Every test names the change it
  is red for. }

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, LCLType, LCLIntf,
  BGRABitmap, BGRABitmapTypes,
  fpcunit, testregistry,
  tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.Form,
  test.devicescale.support;

type
  TFormTitleBarBackgroundTest = class(TTestCase)
  private
    FImage: string;
    function ImageUrl: string;
    function ButtonGround(const ABarBackground: string; out AInfo: string): TBGRAPixel;
    procedure CheckBar(const ATag, AThemeCss, AOverride: string; ADesigning: Boolean;
      AWantLeft, AWantRight: TBGRAPixel);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestATransparentBarShowsThePictureWithTheSwitch;
    procedure TestATransparentBarShowsThePictureWithoutTheSwitch;
    procedure TestABarWithoutABackgroundShowsThePicture;
    procedure TestAnOpaqueBarKeepsItsColourOverThePicture;
    procedure TestAnOpaqueBarsButtonsDoNotShowThePicture;
    procedure TestATransparentBarsButtonsShowThePicture;
    procedure TestThePictureFromTheFormsStyleOverride;
    procedure TestATransparentBarShowsTheGradient;
    procedure TestATransparentBarShowsThePictureInTheDesigner;
  end;

implementation

type
  TBarForm = class(TTyForm)
  public
    procedure ForceDesigning;
  end;

  TBarAccess = class(TTyTitleBar);
  TWinAccess = class(TWinControl);

var
  WidgetSetReady: Boolean = False;

procedure NeedWidgetSet;
begin
  if WidgetSetReady then Exit;
  Forms.Application.Initialize;
  WidgetSetReady := True;
end;

procedure TBarForm.ForceDesigning;
begin
  SetDesigning(True, False);
end;

const
  cFlat = '#00C000';   // the form's flat colour: what the bar must NOT show over a picture
  cBarInk = 'color: #000000; font-size: 9px;';

function cRed: TBGRAPixel;
begin
  Result := BGRA(255, 0, 0);
end;

function cBlue: TBGRAPixel;
begin
  Result := BGRA(0, 0, 255);
end;

function Near(const A, B: TBGRAPixel): Boolean;
begin
  Result := (Abs(A.red - B.red) <= 6) and (Abs(A.green - B.green) <= 6)
    and (Abs(A.blue - B.blue) <= 6);
end;

function PixStr(const A: TBGRAPixel): string;
begin
  Result := IntToHex(A.red, 2) + IntToHex(A.green, 2) + IntToHex(A.blue, 2);
end;

{ TFormTitleBarBackgroundTest }

procedure TFormTitleBarBackgroundTest.SetUp;
var
  bmp: TBGRABitmap;
begin
  inherited SetUp;
  { no spaces in a url(): the temp name is made without them }
  FImage := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'tytitlebarbg' + IntToStr(GetProcessID) + '.png';
  bmp := TBGRABitmap.Create(64, 64, cRed);
  try
    bmp.FillRect(32, 0, 64, 64, cBlue, dmSet);
    bmp.SaveToFile(FImage);
  finally
    bmp.Free;
  end;
end;

procedure TFormTitleBarBackgroundTest.TearDown;
begin
  if FileExists(FImage) then DeleteFile(FImage);
  inherited TearDown;
end;

function TFormTitleBarBackgroundTest.ImageUrl: string;
begin
  Result := 'url(' + StringReplace(FImage, '\', '/', [rfReplaceAll]) + ')';
end;

procedure TFormTitleBarBackgroundTest.CheckBar(const ATag, AThemeCss, AOverride: string;
  ADesigning: Boolean; AWantLeft, AWantRight: TBGRAPixel);
var
  f: TBarForm;
  ctl: TTyStyleController;
  bar: TTyTitleBar;
  bmp: TBGRABitmap;
  l, r: TBGRAPixel;
begin
  if Pos(' ', FImage) > 0 then
  begin
    AssertTrue('the temp folder has a space in its name: url() cannot name the picture', True);
    Exit;
  end;
  NeedWidgetSet;
  f := TBarForm.CreateNew(nil);
  ctl := TTyStyleController.Create(nil);
  bmp := nil;
  try
    if ADesigning then f.ForceDesigning;
    f.SetBounds(0, 0, 400, 240);
    ctl.LoadThemeCss(AThemeCss);
    f.Controller := ctl;
    bar := TTyTitleBar.Create(f);
    bar.Parent := f;
    bar.Align := alTop;
    bar.Height := 32;
    bar.Caption := '';
    bar.ShowIcon := False;
    bar.Controller := ctl;
    f.TitleBar := bar;
    if AOverride <> '' then f.StyleOverride := AOverride;
    f.HandleNeeded;
    bar.HandleNeeded;
    { nothing aligns the bar without a message loop: it lies across the client's top }
    bar.SetBounds(0, 0, f.ClientWidth, 32);
    AssertTrue(ATag + ': wide enough to sample clear of the caption buttons', bar.Width >= 360);
    f.EnsureBackdrop;   // as the form's own paint does, before its children paint
    bmp := TyPaintOwnSurface(bar, 1);
    { away from the caption buttons (the right end) and the corners: 8 px in from the left,
      and just right of the middle (where the picture turns blue), at mid height }
    l := bmp.GetPixel(8, bmp.Height div 2);
    r := bmp.GetPixel(bmp.Width div 2 + 12, bmp.Height div 2);
    AssertTrue(ATag + ': left of the bar ' + PixStr(l) + ', wanted ' + PixStr(AWantLeft), Near(l, AWantLeft));
    AssertTrue(ATag + ': right of the middle ' + PixStr(r) + ', wanted ' + PixStr(AWantRight), Near(r, AWantRight));
  finally
    bmp.Free;
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormTitleBarBackgroundTest.TestATransparentBarShowsThePictureWithTheSwitch;
begin
  // As the green theme has it. Red when the bar does not sample the form's picture at all.
  CheckBar('switch',
    'TyForm { background: ' + cFlat + '; background-image: ' + ImageUrl + '; background-size: stretch; '
    + 'background-under-titlebar: true; } TyTitleBar { background: alpha(#FFFFFF, 0); ' + cBarInk + ' }',
    '', False, cRed, cBlue);
end;

procedure TFormTitleBarBackgroundTest.TestATransparentBarShowsThePictureWithoutTheSwitch;
begin
  // #576. Red when the gate asks for background-under-titlebar alone: the bar is the flat green.
  CheckBar('no switch',
    'TyForm { background: ' + cFlat + '; background-image: ' + ImageUrl + '; background-size: stretch; } '
    + 'TyTitleBar { background: transparent; ' + cBarInk + ' }',
    '', False, cRed, cBlue);
end;

procedure TFormTitleBarBackgroundTest.TestABarWithoutABackgroundShowsThePicture;
begin
  // #576. A bar whose rule sets no background covers nothing either.
  CheckBar('no background',
    'TyForm { background: ' + cFlat + '; background-image: ' + ImageUrl + '; background-size: stretch; } '
    + 'TyTitleBar { ' + cBarInk + ' }',
    '', False, cRed, cBlue);
end;

procedure TFormTitleBarBackgroundTest.TestAnOpaqueBarKeepsItsColourOverThePicture;
var
  white: TBGRAPixel;
begin
  // The other side: an opaque bar is its own colour, switch or no switch.
  white := BGRA(255, 255, 255);
  CheckBar('opaque',
    'TyForm { background: ' + cFlat + '; background-image: ' + ImageUrl + '; background-size: stretch; } '
    + 'TyTitleBar { background: #FFFFFF; ' + cBarInk + ' }',
    '', False, white, white);
end;

function TFormTitleBarBackgroundTest.ButtonGround(const ABarBackground: string; out AInfo: string): TBGRAPixel;
var
  f: TBarForm;
  ctl: TTyStyleController;
  bar: TTyTitleBar;
  bmp: TBGRABitmap;
begin
  { The ground a transparent Close button paints, on a bar with ABarBackground over the form's
    picture: its top-left pixel, off the glyph. The button is at the bar's right end, where the
    picture is blue. }
  Result := BGRAPixelTransparent;
  NeedWidgetSet;
  f := TBarForm.CreateNew(nil);
  ctl := TTyStyleController.Create(nil);
  bmp := nil;
  try
    f.SetBounds(0, 0, 400, 240);
    ctl.LoadThemeCss('TyForm { background: ' + cFlat + '; background-image: ' + ImageUrl
      + '; background-size: stretch; } TyTitleBar { background: ' + ABarBackground + '; ' + cBarInk + ' } '
      + 'TyCaptionButton { background: transparent; color: #FFFFFF; }');
    f.Controller := ctl;
    bar := TTyTitleBar.Create(f);
    bar.Parent := f;
    bar.Align := alTop;
    bar.Height := 32;
    bar.Controller := ctl;
    f.TitleBar := bar;
    { The button samples the picture at where its window is on the form (ClientOrigin). Bounds
      first, windows after, and the bounds told to LCL as realized: without a shown window
      nothing does that, and ClientOrigin then adds the button's Left a second time. }
    bar.SetBounds(0, 0, f.Width, 32);
    TBarAccess(bar).LayoutButtons;
    f.HandleNeeded;
    bar.HandleNeeded;
    TWinAccess(bar).RealizeBounds;
    bar.CloseButton.HandleNeeded;
    TWinAccess(bar.CloseButton).RealizeBounds;
    f.EnsureBackdrop;
    AInfo := Format('button at %d,%d %dx%d on a bar %d wide, its window at %d,%d of the form',
      [bar.CloseButton.Left, bar.CloseButton.Top, bar.CloseButton.Width, bar.CloseButton.Height,
       bar.Width, bar.CloseButton.ClientOrigin.X - f.ClientOrigin.X,
       bar.CloseButton.ClientOrigin.Y - f.ClientOrigin.Y]);
    AssertTrue('the Close button is laid out at the right end, and its window is there: ' + AInfo,
      (bar.CloseButton.Width > 8) and (bar.CloseButton.Left > bar.Width div 2 + 12)
      and (bar.CloseButton.ClientOrigin.X - f.ClientOrigin.X = bar.CloseButton.Left));
    bmp := TyPaintOwnSurface(bar.CloseButton, 1);
    Result := bmp.GetPixel(1, 1);
  finally
    bmp.Free;
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormTitleBarBackgroundTest.TestAnOpaqueBarsButtonsDoNotShowThePicture;
var
  p: TBGRAPixel;
  info: string;
begin
  // What the gate is for: a transparent caption button on an OPAQUE bar shows the bar, not the
  // form's picture through it. Red when the gate lets everything in the bar sample the picture.
  if Pos(' ', FImage) > 0 then Exit;
  p := ButtonGround('#FFFFFF', info);
  AssertTrue('the button''s ground is the bar''s white, got ' + PixStr(p) + ' (' + info + ')',
    Near(p, BGRA(255, 255, 255)));
end;

procedure TFormTitleBarBackgroundTest.TestATransparentBarsButtonsShowThePicture;
var
  p: TBGRAPixel;
  info: string;
begin
  // #576, the buttons' half: on a bar that shows the picture, a transparent button shows it too
  // -- not a flat patch in the bar. Red when only the bar itself passes the gate.
  if Pos(' ', FImage) > 0 then Exit;
  p := ButtonGround('transparent', info);
  AssertTrue('the button''s ground is the picture''s blue, got ' + PixStr(p) + ' (' + info + ')',
    Near(p, cBlue));
end;

procedure TFormTitleBarBackgroundTest.TestThePictureFromTheFormsStyleOverride;
begin
  // The theme has a flat form; the picture is the form's own. Red when the bar asks the theme's
  // TyForm rule instead of the style the form resolved (its StyleOverride included).
  CheckBar('override',
    'TyForm { background: ' + cFlat + '; } TyTitleBar { background: transparent; ' + cBarInk + ' }',
    'background-image: ' + ImageUrl + '; background-size: stretch;', False, cRed, cBlue);
end;

procedure TFormTitleBarBackgroundTest.TestATransparentBarShowsTheGradient;
var
  f: TBarForm;
  ctl: TTyStyleController;
  bar: TTyTitleBar;
  bmp: TBGRABitmap;
  t: TBGRAPixel;
begin
  // A gradient needs no picture and no switch: the bar shows the slice of the ramp it lies on.
  // 90deg runs top to bottom here: the bar, at the top, is near the red end -- not the flat
  // colour a theme without the override would give, and not blue.
  NeedWidgetSet;
  f := TBarForm.CreateNew(nil);
  ctl := TTyStyleController.Create(nil);
  bmp := nil;
  try
    f.SetBounds(0, 0, 400, 240);
    ctl.LoadThemeCss('TyForm { background: ' + cFlat + '; } TyTitleBar { background: transparent; '
      + cBarInk + ' }');
    f.Controller := ctl;
    bar := TTyTitleBar.Create(f);
    bar.Parent := f;
    bar.Align := alTop;
    bar.Height := 32;
    bar.Caption := '';
    bar.ShowIcon := False;
    bar.Controller := ctl;
    f.TitleBar := bar;
    f.StyleOverride := 'background: linear-gradient(90deg, #FF0000, #0000FF);';
    f.HandleNeeded;
    bar.HandleNeeded;
    bar.SetBounds(0, 0, f.ClientWidth, 32);
    bmp := TyPaintOwnSurface(bar, 1);
    t := bmp.GetPixel(8, 2);
    AssertTrue('the top of the bar is the ramp''s red end, got ' + PixStr(t),
      (t.red > 200) and (t.green < 30) and (t.blue < 60));
  finally
    bmp.Free;
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormTitleBarBackgroundTest.TestATransparentBarShowsThePictureInTheDesigner;
begin
  // The designer shows what the program will. Red when the form has no backdrop there.
  CheckBar('designer',
    'TyForm { background: ' + cFlat + '; background-image: ' + ImageUrl + '; background-size: stretch; } '
    + 'TyTitleBar { background: transparent; ' + cBarInk + ' }',
    '', True, cRed, cBlue);
end;

initialization
  RegisterTest(TFormTitleBarBackgroundTest);

end.
