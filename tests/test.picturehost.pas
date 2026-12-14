unit test.picturehost;

{$mode objfpc}{$H+}

{ #579: a control on a form with a picture background is drawn over the picture -- also when
  the theme dims it with opacity (a disabled button), and when it has no background of its own
  (a ghost button).

  The picture is a file the test writes: one flat red, stretched over the form, so wherever the
  picture shows the pixel is that red exactly; the form's flat colour is green and the system's
  default colour is neither. Every test names the change it is red for. }

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, LCLType, LCLIntf,
  BGRABitmap, BGRABitmapTypes,
  fpcunit, testregistry,
  tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.Form, tyControls.Button,
  test.devicescale.support;

type
  TPictureHostTest = class(TTestCase)
  private
    FImage: string;
    function Css(const AButtonRules: string): string;
    function PaintButton(const ACss, AStyleClass: string; AEnabled: Boolean): TBGRABitmap;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestADimmedButtonsCornersAreThePicture;
    procedure TestADimmedButtonIsDimmedTowardThePicture;
    procedure TestAGhostButtonShowsThePicture;
    procedure TestAGhostButtonInADarkThemeShowsThePicture;
  end;

implementation

type
  TWinAccess = class(TWinControl);

var
  WidgetSetReady: Boolean = False;

procedure NeedWidgetSet;
begin
  if WidgetSetReady then Exit;
  Forms.Application.Initialize;
  WidgetSetReady := True;
end;

function PixStr(const A: TBGRAPixel): string;
begin
  Result := IntToHex(A.red, 2) + IntToHex(A.green, 2) + IntToHex(A.blue, 2);
end;

function Near(const A: TBGRAPixel; R, G, B: Integer; ATol: Integer = 4): Boolean;
begin
  Result := (Abs(A.red - R) <= ATol) and (Abs(A.green - G) <= ATol) and (Abs(A.blue - B) <= ATol);
end;

{ TPictureHostTest }

procedure TPictureHostTest.SetUp;
var
  bmp: TBGRABitmap;
begin
  inherited SetUp;
  FImage := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'typicturehost' + IntToStr(GetProcessID) + '.png';
  bmp := TBGRABitmap.Create(32, 32, BGRA(255, 0, 0));
  try
    bmp.SaveToFile(FImage);
  finally
    bmp.Free;
  end;
end;

procedure TPictureHostTest.TearDown;
begin
  if FileExists(FImage) then DeleteFile(FImage);
  inherited TearDown;
end;

function TPictureHostTest.Css(const AButtonRules: string): string;
begin
  Result := 'TyForm { background: #00C000; background-image: url('
    + StringReplace(FImage, '\', '/', [rfReplaceAll]) + '); background-size: stretch; } ' + AButtonRules;
end;

function TPictureHostTest.PaintButton(const ACss, AStyleClass: string; AEnabled: Boolean): TBGRABitmap;
var
  f: TTyForm;
  ctl: TTyStyleController;
  b: TTyButton;
begin
  Result := nil;
  NeedWidgetSet;
  f := TTyForm.CreateNew(nil);
  ctl := TTyStyleController.Create(nil);
  try
    f.SetBounds(0, 0, 320, 200);
    ctl.LoadThemeCss(ACss);
    f.Controller := ctl;
    b := TTyButton.Create(f);
    b.Controller := ctl;
    b.Caption := '';
    b.StyleClass := AStyleClass;
    b.Enabled := AEnabled;
    b.SetBounds(40, 40, 120, 40);
    b.Parent := f;
    f.HandleNeeded;
    b.HandleNeeded;
    TWinAccess(b).RealizeBounds;   // ClientOrigin is where the button samples the picture
    f.EnsureBackdrop;
    Result := TyPaintOwnSurface(b, 1);
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TPictureHostTest.TestADimmedButtonsCornersAreThePicture;
var
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // Red when the dimmed layer is laid over one flat colour: the corner outside the rounded
  // body, which holds the picture, comes out half picture, half that colour.
  if Pos(' ', FImage) > 0 then Exit;
  bmp := PaintButton(Css('TyButton { background: #404040; border-width: 0; border-radius: 12; } '
    + 'TyButton:disabled { opacity: 0.5; }'), '', False);
  try
    p := bmp.GetPixel(0, 0);
    AssertTrue('top-left corner: the picture''s red, got ' + PixStr(p), Near(p, 255, 0, 0));
    p := bmp.GetPixel(bmp.Width - 1, bmp.Height - 1);
    AssertTrue('bottom-right corner: the picture''s red, got ' + PixStr(p), Near(p, 255, 0, 0));
  finally
    bmp.Free;
  end;
end;

procedure TPictureHostTest.TestADimmedButtonIsDimmedTowardThePicture;
var
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // The body at half opacity over the red picture: half #404040, half #FF0000 -- about
  // (160, 32, 32). Red when it is dimmed toward the system's colour or the form's flat green.
  if Pos(' ', FImage) > 0 then Exit;
  bmp := PaintButton(Css('TyButton { background: #404040; border-width: 0; border-radius: 12; } '
    + 'TyButton:disabled { opacity: 0.5; }'), '', False);
  try
    p := bmp.GetPixel(bmp.Width div 2, bmp.Height div 2);
    AssertTrue('the body: half grey, half the picture, got ' + PixStr(p), Near(p, 160, 32, 32, 10));
  finally
    bmp.Free;
  end;
end;

procedure TPictureHostTest.TestAGhostButtonShowsThePicture;
var
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // A button with a transparent background and border is the picture all over.
  if Pos(' ', FImage) > 0 then Exit;
  bmp := PaintButton(Css('TyButton { background: #FFFFFF; border-width: 1px; border-color: #000000; border-radius: 6; } '
    + 'TyButton.ghost { background: alpha(#FFFFFF, 0); border-color: alpha(#000000, 0); }'), 'ghost', True);
  try
    p := bmp.GetPixel(bmp.Width div 2, bmp.Height div 2);
    AssertTrue('the middle: the picture''s red, got ' + PixStr(p), Near(p, 255, 0, 0));
    p := bmp.GetPixel(0, bmp.Height div 2);
    AssertTrue('the edge: the picture''s red, got ' + PixStr(p), Near(p, 255, 0, 0));
  finally
    bmp.Free;
  end;
end;

procedure TPictureHostTest.TestAGhostButtonInADarkThemeShowsThePicture;
var
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // As the green theme writes it in its dark mode: the transparent colour is a dark one.
  // Red when a colour with alpha 0 is painted as its opaque self (a black button).
  if Pos(' ', FImage) > 0 then Exit;
  bmp := PaintButton(Css(':root { --surface: #101010; --border: #303030; } '
    + 'TyButton { background: var(--surface); border-width: 1px; border-color: var(--border); border-radius: 6; } '
    + 'TyButton.ghost { background: alpha(var(--surface), 0); border-color: alpha(var(--border), 0); }'),
    'ghost', True);
  try
    p := bmp.GetPixel(bmp.Width div 2, bmp.Height div 2);
    AssertTrue('the middle: the picture''s red, got ' + PixStr(p), Near(p, 255, 0, 0));
  finally
    bmp.Free;
  end;
end;

initialization
  RegisterTest(TPictureHostTest);

end.
