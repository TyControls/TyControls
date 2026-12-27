unit test.picturehost;

{$mode objfpc}{$H+}

{ #579: a control on a form with a picture background is drawn over the picture -- also when
  the theme dims it with opacity (a disabled button), and when it has no background of its own
  (a ghost button).

  The picture is a file the test writes: left half red, right half blue, stretched over the
  form's client, so a pixel says WHERE on the picture it was taken from: a control that lies
  across the middle has red at its left end and blue at its right, and a slice taken at the
  wrong offset shows the wrong colour. The form's flat colour is green and the system's default
  colour is neither. Every test names the change it is red for. }

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, StdCtrls, LCLType, LCLIntf,
  BGRABitmap, BGRABitmapTypes,
  fpcunit, testregistry,
  tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.Form, tyControls.Button,
  tyControls.Panel, tyControls.ListBox, tyControls.ScrollBar, tyControls.Ribbon,
  tyControls.RibbonBackstage,
  test.devicescale.support;

type
  TPictureHostTest = class(TTestCase)
  private
    FImage: string;
    FForm: TTyForm;
    FCtl: TTyStyleController;
    function Css(const ARules: string): string;
    procedure NewForm(const ACss: string);
    function AddButton(AParent: TWinControl; AX, AY: Integer; const AStyleClass: string;
      AEnabled: Boolean): TTyButton;
    function Shoot(AControl: TWinControl): TBGRABitmap;
    procedure NeedPicturePath;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestADimmedButtonsCornersAreThePicture;
    procedure TestADimmedButtonIsDimmedTowardThePicture;
    procedure TestADimmedButtonOnAnOpaquePanelIsDimmedTowardThePanel;
    procedure TestADimmedButtonInADisabledRibbonIsDimmedTowardItsPage;   // #769
    procedure TestADimmedButtonOnADisabledBackstageIsDimmedTowardIt;
    procedure TestADimmedListsScrollBarTakesItsOwnSliceOfThePicture;
    procedure TestAGhostButtonShowsThePicture;
    procedure TestAGhostButtonInADarkThemeShowsThePicture;
  end;

implementation

type
  TWinAccess = class(TWinControl);
  TLbAccess = class(TTyListBox);

const
  { the form's client is cFormW wide: the picture turns from red to blue at its middle }
  cFormW = 320;
  cFormH = 200;
  cDimmed = 'TyButton { background: #404040; border-width: 0; border-radius: 12; } '
    + 'TyButton:disabled { opacity: 0.5; }';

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
  bmp := TBGRABitmap.Create(64, 32, BGRA(255, 0, 0));
  try
    bmp.FillRect(32, 0, 64, 32, BGRA(0, 0, 255), dmSet);
    bmp.SaveToFile(FImage);
  finally
    bmp.Free;
  end;
end;

procedure TPictureHostTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FCtl);
  if FileExists(FImage) then DeleteFile(FImage);
  inherited TearDown;
end;

procedure TPictureHostTest.NeedPicturePath;
begin
  { url() cannot name a path with a space in it }
  if Pos(' ', FImage) > 0 then
    Ignore('the temp folder has a space in its name (' + FImage + '): url() cannot name the picture');
end;

function TPictureHostTest.Css(const ARules: string): string;
begin
  Result := 'TyForm { background: #00C000; background-image: url('
    + StringReplace(FImage, '\', '/', [rfReplaceAll]) + '); background-size: stretch; } ' + ARules;
end;

procedure TPictureHostTest.NewForm(const ACss: string);
begin
  NeedPicturePath;
  NeedWidgetSet;
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(ACss);
  FForm := TTyForm.CreateNew(nil);
  FForm.SetBounds(0, 0, cFormW, cFormH);
  FForm.Controller := FCtl;
end;

function TPictureHostTest.AddButton(AParent: TWinControl; AX, AY: Integer;
  const AStyleClass: string; AEnabled: Boolean): TTyButton;
begin
  Result := TTyButton.Create(FForm);
  Result.Controller := FCtl;
  Result.Caption := '';
  Result.StyleClass := AStyleClass;
  Result.Enabled := AEnabled;
  Result.SetBounds(AX, AY, 120, 40);
  Result.Parent := AParent;
end;

function TPictureHostTest.Shoot(AControl: TWinControl): TBGRABitmap;
var
  p: TWinControl;
begin
  { windows after bounds, and the bounds told to LCL as realized: ClientOrigin is where a
    control samples the picture, and nothing realizes bounds without a shown window }
  FForm.HandleNeeded;
  AssertEquals('the client is as wide as the form (the picture''s middle is where the test says)',
    cFormW, FForm.ClientWidth);
  p := AControl;
  while (p <> nil) and (p <> FForm) do p := p.Parent;
  AssertTrue('the control is on the form', p = FForm);
  if AControl.Parent <> FForm then
  begin
    AControl.Parent.HandleNeeded;
    TWinAccess(AControl.Parent).RealizeBounds;
  end;
  AControl.HandleNeeded;
  TWinAccess(AControl).RealizeBounds;
  FForm.EnsureBackdrop;   // as the form's own paint does, before its children paint
  Result := TyPaintOwnSurface(AControl, 1);
end;

procedure TPictureHostTest.TestADimmedButtonsCornersAreThePicture;
var
  b: TTyButton;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // Red when the dimmed layer is laid over one flat colour: the corners outside the rounded
  // body, which hold the picture, come out half picture, half that colour. The button lies
  // across the picture's middle (100..220 of 320): red at its left corners, blue at its right.
  NewForm(Css(cDimmed));
  b := AddButton(FForm, 100, 40, '', False);
  bmp := Shoot(b);
  try
    p := bmp.GetPixel(0, 0);
    AssertTrue('top-left corner: the picture''s red, got ' + PixStr(p), Near(p, 255, 0, 0));
    p := bmp.GetPixel(0, bmp.Height - 1);
    AssertTrue('bottom-left corner: the picture''s red, got ' + PixStr(p), Near(p, 255, 0, 0));
    p := bmp.GetPixel(bmp.Width - 1, 0);
    AssertTrue('top-right corner: the picture''s blue, got ' + PixStr(p), Near(p, 0, 0, 255));
    p := bmp.GetPixel(bmp.Width - 1, bmp.Height - 1);
    AssertTrue('bottom-right corner: the picture''s blue, got ' + PixStr(p), Near(p, 0, 0, 255));
  finally
    bmp.Free;
  end;
end;

procedure TPictureHostTest.TestADimmedButtonIsDimmedTowardThePicture;
var
  b: TTyButton;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // The body at half opacity over the picture: half #404040, half the picture under THAT
  // pixel -- about (160,32,32) over the red half and (32,32,160) over the blue. Red when it is
  // dimmed toward the system's colour or the form's flat green, or toward a slice taken
  // somewhere else.
  NewForm(Css(cDimmed));
  b := AddButton(FForm, 100, 40, '', False);
  bmp := Shoot(b);
  try
    p := bmp.GetPixel(20, bmp.Height div 2);
    AssertTrue('the body over the red half, got ' + PixStr(p), Near(p, 160, 32, 32, 10));
    p := bmp.GetPixel(bmp.Width - 20, bmp.Height div 2);
    AssertTrue('the body over the blue half, got ' + PixStr(p), Near(p, 32, 32, 160, 10));
  finally
    bmp.Free;
  end;
end;

procedure TPictureHostTest.TestADimmedButtonOnAnOpaquePanelIsDimmedTowardThePanel;
var
  pnl: TTyPanel;
  b: TTyButton;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // A white panel hides the picture: the button on it is dimmed toward the panel's white --
  // half #404040, half #FFFFFF, about (160,160,160) -- not toward the picture behind the panel.
  NewForm(Css(cDimmed + ' TyPanel { background: #FFFFFF; border-width: 0; border-radius: 0; }'));
  pnl := TTyPanel.Create(FForm);
  pnl.Controller := FCtl;
  pnl.SetBounds(20, 20, 280, 120);
  pnl.Parent := FForm;
  b := AddButton(pnl, 80, 40, '', False);
  bmp := Shoot(b);
  try
    p := bmp.GetPixel(20, bmp.Height div 2);
    AssertTrue('the body: half grey, half the panel''s white, got ' + PixStr(p), Near(p, 160, 160, 160, 10));
    p := bmp.GetPixel(bmp.Width - 20, bmp.Height div 2);
    AssertTrue('the body at the other end: the same, got ' + PixStr(p), Near(p, 160, 160, 160, 10));
  finally
    bmp.Free;
  end;
end;

procedure TPictureHostTest.TestADimmedButtonInADisabledRibbonIsDimmedTowardItsPage;
var
  ribbon: TTyRibbon;
  b: TTyButton;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // The page has the ribbon's own key and paints its ground in full, also where the opacity of
  // that key fades the ribbon. Red when the opacity is taken for a page the picture shows through:
  // half #404040 and half white is 160 in every channel, over the picture's red it is (160,32,32).
  NewForm(Css(cDimmed + ' TyRibbon { background: #FFFFFF; } TyRibbon:disabled { opacity: 0.5; }'));
  ribbon := TTyRibbon.Create(FForm);
  ribbon.Controller := FCtl;
  ribbon.Align := alNone;
  ribbon.Parent := FForm;
  ribbon.SetBounds(0, 0, cFormW, 120);
  ribbon.AddPage('Home').Controller := FCtl;
  ribbon.Enabled := False;
  b := AddButton(ribbon.Pages[0], 10, 10, '', True);
  bmp := Shoot(b);
  try
    p := bmp.GetPixel(20, 20);
    AssertTrue('half way to the page, got ' + PixStr(p), Near(p, 160, 160, 160));
  finally
    bmp.Free;
  end;
end;

procedure TPictureHostTest.TestADimmedButtonOnADisabledBackstageIsDimmedTowardIt;
var
  stage: TTyRibbonBackstage;
  b: TTyButton;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // Its content side keeps its colour as well, whatever the opacity of its style.
  NewForm(Css(cDimmed + ' TyRibbonBackstage { background: #FFFFFF; } '
    + 'TyRibbonBackstage:disabled { opacity: 0.5; }'));
  stage := TTyRibbonBackstage.Create(FForm);
  stage.Controller := FCtl;
  stage.Align := alNone;
  stage.Parent := FForm;
  stage.SetBounds(0, 0, cFormW, 120);
  stage.Visible := True;
  stage.Enabled := False;
  b := AddButton(stage, 10, 10, '', True);
  bmp := Shoot(b);
  try
    p := bmp.GetPixel(20, 20);
    AssertTrue('half way to the content side, got ' + PixStr(p), Near(p, 160, 160, 160));
  finally
    bmp.Free;
  end;
end;

procedure TPictureHostTest.TestADimmedListsScrollBarTakesItsOwnSliceOfThePicture;
var
  lb: TTyListBox;
  bar: TTyScrollBar;
  i: Integer;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
  where: string;
begin
  // A disabled list starts over the red half (x 20) and ends over the blue (x 240); its
  // embedded scroll bar, at its right edge, paints the list's pixels there and is dimmed with
  // it. Red when the bar's dim base is the slice at the LIST's origin: red under a bar that
  // lies over blue.
  NewForm(Css('TyListBox { background: #404040; color: #FFFFFF; border-width: 0; border-radius: 0; } '
    + 'TyListBox:disabled { opacity: 0.5; } '
    + 'TyScrollBar { background: #404040; border-width: 0; } TyScrollThumb { background: #404040; }'));
  lb := TTyListBox.Create(FForm);
  lb.Controller := FCtl;
  lb.SetBounds(20, 20, 220, 120);
  lb.Parent := FForm;
  for i := 1 to 60 do lb.Items.Add('row ' + IntToStr(i));
  lb.Enabled := False;
  FForm.HandleNeeded;
  lb.HandleNeeded;
  TWinAccess(lb).RealizeBounds;
  TLbAccess(lb).UpdateScrollBar;   // nothing lays the bar out without a resize message
  bar := nil;
  for i := 0 to lb.ControlCount - 1 do
    if (lb.Controls[i] is TTyScrollBar) and lb.Controls[i].Visible
       and (lb.Controls[i].Height > lb.Controls[i].Width) then
      bar := TTyScrollBar(lb.Controls[i]);
  AssertTrue('the list has its vertical scroll bar', bar <> nil);
  { headless: no LCL alignment runs, so the bar is put where alignment puts it, at the list's
    right edge }
  bar.SetBounds(lb.Width - bar.Width, 0, bar.Width, lb.Height);
  where := Format('bar at %d,%d %dx%d in a list at %d', [bar.Left, bar.Top, bar.Width, bar.Height, lb.Left]);
  AssertTrue('the bar lies over the blue half: ' + where, lb.Left + bar.Left > cFormW div 2 + 4);
  bmp := Shoot(bar);
  try
    { everything in the bar is #404040 at half opacity: over blue that is about (32,32,160) }
    p := bmp.GetPixel(bmp.Width div 2, bmp.Height - 3);
    AssertTrue('the bar is dimmed toward the blue under it, got ' + PixStr(p) + ' (' + where + ')',
      Near(p, 32, 32, 160, 12));
  finally
    bmp.Free;
  end;
end;

procedure TPictureHostTest.TestAGhostButtonShowsThePicture;
var
  b: TTyButton;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // No opacity here: a button with a transparent background and border is the picture all
  // over, each end from its own place. Red when its ground is one colour or a misplaced slice.
  NewForm(Css('TyButton { background: #FFFFFF; border-width: 1px; border-color: #000000; border-radius: 6; } '
    + 'TyButton.ghost { background: alpha(#FFFFFF, 0); border-color: alpha(#000000, 0); }'));
  b := AddButton(FForm, 100, 40, 'ghost', True);
  bmp := Shoot(b);
  try
    p := bmp.GetPixel(20, bmp.Height div 2);
    AssertTrue('over the red half, got ' + PixStr(p), Near(p, 255, 0, 0));
    p := bmp.GetPixel(bmp.Width - 20, bmp.Height div 2);
    AssertTrue('over the blue half, got ' + PixStr(p), Near(p, 0, 0, 255));
    p := bmp.GetPixel(0, bmp.Height div 2);
    AssertTrue('the left edge, got ' + PixStr(p), Near(p, 255, 0, 0));
  finally
    bmp.Free;
  end;
end;

procedure TPictureHostTest.TestAGhostButtonInADarkThemeShowsThePicture;
var
  b: TTyButton;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // As the green theme writes it in its dark mode: the transparent colour is a dark one.
  // Red when a colour with alpha 0 is painted as its opaque self (a black button).
  NewForm(Css(':root { --surface: #101010; --border: #303030; } '
    + 'TyButton { background: var(--surface); border-width: 1px; border-color: var(--border); border-radius: 6; } '
    + 'TyButton.ghost { background: alpha(var(--surface), 0); border-color: alpha(var(--border), 0); }'));
  b := AddButton(FForm, 100, 40, 'ghost', True);
  bmp := Shoot(b);
  try
    p := bmp.GetPixel(20, bmp.Height div 2);
    AssertTrue('over the red half, got ' + PixStr(p), Near(p, 255, 0, 0));
  finally
    bmp.Free;
  end;
end;

initialization
  RegisterTest(TPictureHostTest);

end.
