unit test.parentbackground;

{$mode objfpc}{$H+}

{ #582: ParentBackground on the container controls. True = the control paints no background of
  its own, in any state, and what is behind it shows through; False (the default) = the theme
  decides. Order: theme < ParentBackground < a background written in StyleOverride.

  The form is green, the theme gives every container a red body with no border and no radius,
  so a pixel says whose background it is: red = the container's own, green = the form's. Every
  test names the change it is red for. }

interface

uses
  Classes, SysUtils, Types, TypInfo, Graphics, Controls, Forms, LCLType, LCLIntf,
  BGRABitmap, BGRABitmapTypes,
  fpcunit, testregistry,
  tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.Form, tyControls.Button,
  tyControls.Panel, tyControls.ScrollBox, tyControls.GroupBox, tyControls.Card,
  tyControls.ExPanel, tyControls.GridPanel, tyControls.FlowPanel, tyControls.ToolBar,
  tyControls.StatusBar, tyControls.Menu, tyControls.ControlBar, tyControls.CoolBar,
  tyControls.PageScroller, tyControls.PageControl, tyControls.TabSheet, tyControls.ScrollContent,
  test.devicescale.support;

type
  TTyControlClass = class of TTyCustomControl;

  TParentBackgroundTest = class(TTestCase)
  private
    FImage: string;
    FForm: TTyForm;
    FCtl: TTyStyleController;
    FPager: TTyPageControl;
    procedure NewForm(const AFormCss: string = '');
    procedure NeedPicture;
    function Add(AClass: TTyControlClass): TTyCustomControl;
    function AddBar: TTyTitleBar;
    function AddSheet: TTyTabSheet;
    procedure LoadTheme(AControl: TTyCustomControl; const AExtra: string = '');
    function Shoot(AControl: TWinControl): TBGRABitmap;
    function BodyPixel(AControl: TTyCustomControl): TBGRAPixel;
    function ShowsThrough(AControl: TTyCustomControl; const AName: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestEveryContainerPublishesItOffByDefault;
    procedure TestOnShowsWhatIsBehindOffShowsTheTheme;
    procedure TestATabSheetShowsWhatIsBehind;
    procedure TestATitleBarShowsThePictureBehind;
    procedure TestEveryStateIsLeftUnpainted;
    procedure TestABackgroundInStyleOverrideWins;
    procedure TestAChildTakesWhatIsBehindAsItsBackdrop;
    procedure TestTheGlassGoesToo;
    procedure TestBorderAndTextStayTheThemes;
    procedure TestAssigningAColorDoesNotSwitchItOff;
    procedure TestItIsStoredOnlyWhenOn;
    procedure TestItIsReadBackFromAFormFile;
    procedure TestTogglingMovesTheColourPlainChildrenTake;
    procedure TestATitleBarsOwnColourFollows;
    procedure TestAScrollBoxsViewportShowsThroughToo;
    procedure TestACardsStripsGoToo;
    procedure TestAMovedPanelShowsWhatIsBehindItsNewPlace;
  end;

implementation

type
  TWinAccess = class(TWinControl);
  TCtlAccess = class(TTyCustomControl);

const
  cFormW = 320;
  cFormH = 240;
  { what the tests put on the form; a title bar and a tab sheet have a test of their own }
  cContainers: array[0..13] of TTyControlClass = (
    TTyPanel, TTyScrollBox, TTyGroupBox, TTyCard, TTyExPanel, TTyGridPanel, TTyFlowPanel,
    TTyToolBar, TTyStatusBar, TTyMenuBar, TTyControlBar, TTyCoolBar, TTyPageScroller,
    TTyTitleBar);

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

{ TParentBackgroundTest }

procedure TParentBackgroundTest.SetUp;
begin
  inherited SetUp;
  FImage := '';
end;

procedure TParentBackgroundTest.TearDown;
begin
  FPager := nil;
  FreeAndNil(FForm);
  FreeAndNil(FCtl);
  if (FImage <> '') and FileExists(FImage) then DeleteFile(FImage);
  inherited TearDown;
end;

procedure TParentBackgroundTest.NewForm(const AFormCss: string);
begin
  NeedWidgetSet;
  FCtl := TTyStyleController.Create(nil);
  if AFormCss <> '' then
    FCtl.LoadThemeCss(AFormCss)
  else
    FCtl.LoadThemeCss('TyForm { background: #00C000; }');
  FForm := TTyForm.CreateNew(nil);
  FForm.SetBounds(0, 0, cFormW, cFormH);
  FForm.Controller := FCtl;
end;

function TParentBackgroundTest.Add(AClass: TTyControlClass): TTyCustomControl;
begin
  if AClass = TTyTitleBar then Exit(AddBar);
  Result := AClass.Create(FForm);
  Result.Controller := FCtl;
  Result.Caption := '';
  Result.SetBounds(40, 60, 200, 120);
  Result.Parent := FForm;
end;

function TParentBackgroundTest.AddBar: TTyTitleBar;
begin
  Result := TTyTitleBar.Create(FForm);
  Result.Parent := FForm;
  Result.Align := alTop;
  Result.Height := 32;
  Result.Caption := '';
  Result.ShowIcon := False;
  Result.Controller := FCtl;
  FForm.TitleBar := Result;
  FForm.HandleNeeded;
  Result.HandleNeeded;
  { nothing aligns the bar without a message loop: it lies across the client's top }
  Result.SetBounds(0, 0, FForm.ClientWidth, 32);
end;

function TParentBackgroundTest.AddSheet: TTyTabSheet;
begin
  FPager := TTyPageControl.Create(FForm);
  FPager.Controller := FCtl;
  FPager.SetBounds(40, 40, 220, 160);
  FPager.Parent := FForm;
  Result := TTyTabSheet.Create(FForm);
  Result.Controller := FCtl;
  Result.Caption := '';
  Result.PageControl := FPager;
  FPager.HandleNeeded;
  Result.HandleNeeded;
  { the page as the pager lays it out when a window message arrives: below the tabs }
  Result.SetBounds(0, 40, 220, 120);
end;

procedure TParentBackgroundTest.LoadTheme(AControl: TTyCustomControl; const AExtra: string);
var
  key, form: string;
begin
  key := TCtlAccess(AControl).GetStyleTypeKey;
  if FImage <> '' then
    form := 'TyForm { background: #00C000; background-image: url('
      + StringReplace(FImage, '\', '/', [rfReplaceAll]) + '); background-size: stretch; } '
  else
    form := 'TyForm { background: #00C000; } ';
  FCtl.LoadThemeCss(form
    + 'TyPageControl { background: #00C000; border-width: 0; border-radius: 0; } '
    + key + ' { background: #C00000; color: #FFFFFF; border-width: 0; border-radius: 0; } '
    + AExtra);
end;

function TParentBackgroundTest.Shoot(AControl: TWinControl): TBGRABitmap;
var
  p: TWinControl;
begin
  FForm.HandleNeeded;
  p := AControl.Parent;
  while (p <> nil) and (p <> FForm) do
  begin
    p.HandleNeeded;
    TWinAccess(p).RealizeBounds;
    p := p.Parent;
  end;
  AControl.HandleNeeded;
  TWinAccess(AControl).RealizeBounds;
  FForm.EnsureBackdrop;   // as the form's own paint does, before its children paint
  Result := TyPaintOwnSurface(AControl, 1);
end;

function TParentBackgroundTest.BodyPixel(AControl: TTyCustomControl): TBGRAPixel;
var
  bmp: TBGRABitmap;
begin
  bmp := Shoot(AControl);
  try
    { low in the middle: clear of a caption, a header, a grip at the left, buttons at the right }
    Result := bmp.GetPixel(bmp.Width div 2, bmp.Height - 6);
  finally
    bmp.Free;
  end;
end;

{ '' when the body is the theme's red with the property off and the form's green with it on;
  else what was wrong. }
function TParentBackgroundTest.ShowsThrough(AControl: TTyCustomControl; const AName: string): string;
var
  p: TBGRAPixel;
begin
  Result := '';
  LoadTheme(AControl);
  p := BodyPixel(AControl);
  if not Near(p, $C0, 0, 0) then
    Result := Result + AName + ', off: the theme''s red body, got ' + PixStr(p) + '; ';
  SetOrdProp(AControl, 'ParentBackground', 1);
  p := BodyPixel(AControl);
  if not Near(p, 0, $C0, 0) then
    Result := Result + AName + ', on: the form''s green behind it, got ' + PixStr(p) + '; ';
  SetOrdProp(AControl, 'ParentBackground', 0);
  p := BodyPixel(AControl);
  if not Near(p, $C0, 0, 0) then
    Result := Result + AName + ', off again: the theme''s red body, got ' + PixStr(p) + '; ';
end;

procedure TParentBackgroundTest.TestEveryContainerPublishesItOffByDefault;
var
  i: Integer;
  c: TTyCustomControl;
  info: PPropInfo;
begin
  // Red for a container that does not publish the property (the Object Inspector has nothing
  // to tick), and for one that starts with it on (every themed panel would lose its surface).
  NewForm;
  for i := Low(cContainers) to High(cContainers) do
  begin
    c := Add(cContainers[i]);
    info := GetPropInfo(c, 'ParentBackground');
    AssertTrue(c.ClassName + ' publishes ParentBackground', info <> nil);
    AssertEquals(c.ClassName + ': off by default', 0, GetOrdProp(c, info));
    AssertEquals(c.ClassName + ': the declared default is False', 0, info^.Default);
    if c is TTyTitleBar then FForm.TitleBar := nil;
    c.Free;
  end;
  c := AddSheet;
  info := GetPropInfo(c, 'ParentBackground');
  AssertTrue('TTyTabSheet publishes ParentBackground', info <> nil);
  AssertEquals('TTyTabSheet: off by default', 0, GetOrdProp(c, info));
end;

procedure TParentBackgroundTest.TestOnShowsWhatIsBehindOffShowsTheTheme;
var
  i: Integer;
  c: TTyCustomControl;
  bad: string;
begin
  // Red for a container whose paint does not read the property (its body stays the theme's red
  // with ParentBackground on), and for one that then paints nothing at all where its body was
  // (the white the test's bitmap starts with). Every container is tried before the verdict.
  bad := '';
  for i := Low(cContainers) to High(cContainers) do
  begin
    NewForm;
    c := Add(cContainers[i]);
    bad := bad + ShowsThrough(c, c.ClassName);
    FreeAndNil(FForm);
    FreeAndNil(FCtl);
  end;
  AssertEquals('every container', '', bad);
end;

procedure TParentBackgroundTest.TestATabSheetShowsWhatIsBehind;
var
  s: TTyTabSheet;
begin
  // The page of a pager: what is behind it is the pager, green here like the form.
  NewForm;
  s := AddSheet;
  AssertEquals('', ShowsThrough(s, 'TTyTabSheet'));
end;

procedure TParentBackgroundTest.TestATitleBarShowsThePictureBehind;
var
  bar: TTyTitleBar;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // A form with a picture (left half red, right half blue) and a theme whose title bar is an
  // opaque grey: with ParentBackground the bar shows the picture where it lies. Red when the
  // bar keeps its grey, and when the form still treats it as covering (#576) and leaves the
  // strip under it without the picture.
  NeedPicture;
  NewForm;
  bar := AddBar;
  FCtl.LoadThemeCss('TyForm { background: #00C000; background-image: url('
    + StringReplace(FImage, '\', '/', [rfReplaceAll]) + '); background-size: stretch; } '
    + 'TyTitleBar { background: #808080; border-width: 0; border-radius: 0; }');
  bmp := Shoot(bar);
  try
    p := bmp.GetPixel(8, bmp.Height div 2);
    AssertTrue('off: the bar''s grey, got ' + PixStr(p), Near(p, $80, $80, $80));
  finally
    bmp.Free;
  end;
  bar.ParentBackground := True;
  bmp := Shoot(bar);
  try
    p := bmp.GetPixel(8, bmp.Height div 2);
    AssertTrue('on, left end: the picture''s red, got ' + PixStr(p), Near(p, 255, 0, 0));
    p := bmp.GetPixel(bmp.Width div 2 + 40, bmp.Height div 2);
    AssertTrue('on, right of the middle: the picture''s blue, got ' + PixStr(p), Near(p, 0, 0, 255));
  finally
    bmp.Free;
  end;
end;

procedure TParentBackgroundTest.TestEveryStateIsLeftUnpainted;
var
  pnl: TTyPanel;
  p: TBGRAPixel;
begin
  // The theme gives the disabled panel a blue body of its own. Red when only the resting
  // state is left unpainted: the disabled panel comes out blue.
  NewForm;
  pnl := TTyPanel(Add(TTyPanel));
  LoadTheme(pnl, 'TyPanel:disabled { background: #0000C0; }');
  pnl.Enabled := False;
  p := BodyPixel(pnl);
  AssertTrue('off, disabled: the theme''s blue, got ' + PixStr(p), Near(p, 0, 0, $C0));
  pnl.ParentBackground := True;
  p := BodyPixel(pnl);
  AssertTrue('on, disabled: the form''s green, got ' + PixStr(p), Near(p, 0, $C0, 0));
end;

procedure TParentBackgroundTest.TestABackgroundInStyleOverrideWins;
var
  pnl: TTyPanel;
  p: TBGRAPixel;
begin
  // theme < ParentBackground < StyleOverride. Red when the property is applied after the
  // override (the panel comes out green), and when the override is what removes the theme's
  // body only by accident (an override without a background must leave the property alone).
  NewForm;
  pnl := TTyPanel(Add(TTyPanel));
  LoadTheme(pnl);
  pnl.ParentBackground := True;
  pnl.StyleOverride := 'background: #0000FF;';
  p := BodyPixel(pnl);
  AssertTrue('a background in StyleOverride is painted, got ' + PixStr(p), Near(p, 0, 0, 255));
  pnl.StyleOverride := 'color: #101010;';
  p := BodyPixel(pnl);
  AssertTrue('an override that names no background leaves it showing through, got ' + PixStr(p),
    Near(p, 0, $C0, 0));
end;

procedure TParentBackgroundTest.TestAChildTakesWhatIsBehindAsItsBackdrop;
var
  pnl: TTyPanel;
  b: TTyButton;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // A round button on the panel: the corners outside its body are its parent's background.
  // Red when the child still asks the theme for the panel's body: red corners on a panel
  // that shows green.
  NewForm;
  pnl := TTyPanel(Add(TTyPanel));
  LoadTheme(pnl, 'TyButton { background: #404040; border-width: 0; border-radius: 14; }');
  b := TTyButton.Create(FForm);
  b.Controller := FCtl;
  b.Caption := '';
  b.SetBounds(20, 20, 100, 40);
  b.Parent := pnl;
  bmp := Shoot(b);
  try
    p := bmp.GetPixel(0, 0);
    AssertTrue('off: the corner is the panel''s red, got ' + PixStr(p), Near(p, $C0, 0, 0));
  finally
    bmp.Free;
  end;
  pnl.ParentBackground := True;
  bmp := Shoot(b);
  try
    p := bmp.GetPixel(0, 0);
    AssertTrue('on: the corner is the form''s green, got ' + PixStr(p), Near(p, 0, $C0, 0));
    p := bmp.GetPixel(bmp.Width div 2, bmp.Height div 2);
    AssertTrue('the button keeps its own body, got ' + PixStr(p), Near(p, $40, $40, $40));
  finally
    bmp.Free;
  end;
end;

procedure TParentBackgroundTest.TestTheGlassGoesToo;
var
  pnl: TTyPanel;
  st: TTyStyleSet;
begin
  // A frosted panel: the blurred, tinted pane is a background too. Red when only the fill is
  // dropped and the glass stays in the style the painter gets.
  NewForm;
  pnl := TTyPanel(Add(TTyPanel));
  LoadTheme(pnl, 'TyPanel { glass-blur: 12; glass-tint: #80FFFFFF; }');
  st := TCtlAccess(pnl).CurrentStyle;
  AssertTrue('off: the theme''s glass is there', tpGlass in st.Present);
  pnl.ParentBackground := True;
  st := TCtlAccess(pnl).CurrentStyle;
  AssertFalse('on: no glass', tpGlass in st.Present);
  AssertEquals('on: no blur', 0, st.Background.GlassBlur);
  pnl.StyleOverride := 'glass-blur: 6; glass-tint: #80FFFFFF;';
  st := TCtlAccess(pnl).CurrentStyle;
  AssertTrue('glass written in StyleOverride is kept', tpGlass in st.Present);
  AssertEquals('with its blur', 6, st.Background.GlassBlur);
end;

procedure TParentBackgroundTest.TestBorderAndTextStayTheThemes;
var
  pnl: TTyPanel;
  st: TTyStyleSet;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // Only the background goes. Red when the property blanks the whole style: no border.
  NewForm;
  pnl := TTyPanel(Add(TTyPanel));
  LoadTheme(pnl, 'TyPanel { border-width: 2; border-color: #0000FF; padding: 7; }');
  pnl.ParentBackground := True;
  st := TCtlAccess(pnl).CurrentStyle;
  AssertEquals('the theme''s border width', 2, st.BorderWidth);
  AssertEquals('the theme''s padding', 7, st.Padding.Left);
  bmp := Shoot(pnl);
  try
    p := bmp.GetPixel(bmp.Width div 2, 0);
    AssertTrue('the border is painted, got ' + PixStr(p), Near(p, 0, 0, 255));
    p := bmp.GetPixel(bmp.Width div 2, bmp.Height div 2);
    AssertTrue('inside it the form shows, got ' + PixStr(p), Near(p, 0, $C0, 0));
  finally
    bmp.Free;
  end;
end;

procedure TParentBackgroundTest.TestAssigningAColorDoesNotSwitchItOff;
var
  pnl: TTyPanel;
begin
  // LCL clears its own ParentBackground flag in TControl.SetColor. Red when the property is
  // that flag: any Color assignment (a ParentColor change is one) switches it off.
  NewForm;
  pnl := TTyPanel(Add(TTyPanel));
  pnl.ParentBackground := True;
  pnl.Color := clRed;
  AssertTrue('still on after a Color was assigned', pnl.ParentBackground);
  TCtlAccess(pnl).ParentColor := True;
  AssertTrue('still on after ParentColor', pnl.ParentBackground);
end;

procedure TParentBackgroundTest.TestItIsStoredOnlyWhenOn;
var
  pnl: TTyPanel;
  ms: TMemoryStream;
  ss: TStringStream;
  txt: string;

  function Dump: string;
  begin
    ms := TMemoryStream.Create;
    ss := TStringStream.Create('');
    try
      ms.WriteComponent(pnl);
      ms.Position := 0;
      ObjectBinaryToText(ms, ss);
      Result := ss.DataString;
    finally
      ss.Free;
      ms.Free;
    end;
  end;

begin
  // Red when the default is written to every form file, when the value is not written at
  // all, and when it travels as text added to StyleOverride.
  NewForm;
  pnl := TTyPanel(Add(TTyPanel));
  pnl.Name := 'Pnl';
  txt := Dump;
  AssertTrue('off: not in the form file', Pos('ParentBackground', txt) = 0);
  pnl.ParentBackground := True;
  txt := Dump;
  AssertTrue('on: ParentBackground = True is written', Pos('ParentBackground = True', txt) > 0);
  AssertTrue('and nothing is added to StyleOverride', Pos('StyleOverride', txt) = 0);
  AssertEquals('StyleOverride is still empty', '', pnl.StyleOverride);
end;

procedure TParentBackgroundTest.NeedPicture;
var
  pic: TBGRABitmap;
begin
  { left half red, right half blue, stretched over the form's client }
  FImage := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'typarentbg' + IntToStr(GetProcessID) + '.png';
  if Pos(' ', FImage) > 0 then
  begin
    FImage := '';
    Ignore('the temp folder has a space in its name: url() cannot name the picture');
  end;
  pic := TBGRABitmap.Create(64, 32, BGRA(255, 0, 0));
  try
    pic.FillRect(32, 0, 64, 32, BGRA(0, 0, 255), dmSet);
    pic.SaveToFile(FImage);
  finally
    pic.Free;
  end;
end;

procedure TParentBackgroundTest.TestItIsReadBackFromAFormFile;
var
  pnl: TTyPanel;
  src: TStringStream;
  bin: TMemoryStream;
begin
  // Red when the name in a form file reaches LCL's flag (TControl.ParentBackground) instead
  // of the control's own property.
  NewForm;
  pnl := TTyPanel(Add(TTyPanel));
  src := TStringStream.Create('object Pnl: TTyPanel' + LineEnding + '  ParentBackground = True'
    + LineEnding + 'end' + LineEnding);
  bin := TMemoryStream.Create;
  try
    ObjectTextToBinary(src, bin);
    bin.Position := 0;
    bin.ReadComponent(pnl);
  finally
    bin.Free;
    src.Free;
  end;
  AssertTrue('ParentBackground = True was read', pnl.ParentBackground);
  LoadTheme(pnl);
  AssertTrue('and it shows through', Near(BodyPixel(pnl), 0, $C0, 0));
end;

procedure TParentBackgroundTest.TestTogglingMovesTheColourPlainChildrenTake;
var
  pnl: TTyPanel;
begin
  // A plain LCL control with ParentColor on the panel paints the panel's LCL Color, which the
  // library derives from what the panel shows. Red when the property changes what the panel
  // shows and leaves that colour where it was.
  NewForm;
  pnl := TTyPanel(Add(TTyPanel));
  LoadTheme(pnl);
  FForm.HandleNeeded;
  pnl.HandleNeeded;
  pnl.Invalidate;
  AssertEquals('off: the panel''s red', IntToHex(RGBToColor($C0, 0, 0), 6), IntToHex(ColorToRGB(pnl.Color), 6));
  pnl.ParentBackground := True;
  AssertEquals('on: the form''s green', IntToHex(RGBToColor(0, $C0, 0), 6), IntToHex(ColorToRGB(pnl.Color), 6));
  pnl.ParentBackground := False;
  AssertEquals('off again: the panel''s red', IntToHex(RGBToColor($C0, 0, 0), 6), IntToHex(ColorToRGB(pnl.Color), 6));
end;

procedure TParentBackgroundTest.TestATitleBarsOwnColourFollows;
var
  bar: TTyTitleBar;
begin
  // The bar's LCL Color is what the plain controls on it erase to; at run time the library
  // derives it from what the bar shows. Red when a bar that shows the form keeps the grey it
  // no longer paints.
  NewForm;
  bar := AddBar;
  FCtl.LoadThemeCss('TyForm { background: #00C000; } '
    + 'TyTitleBar { background: #808080; border-width: 0; border-radius: 0; }');
  AssertEquals('off: the bar''s grey', IntToHex(RGBToColor($80, $80, $80), 6), IntToHex(ColorToRGB(bar.Color), 6));
  bar.ParentBackground := True;
  AssertEquals('on: the form''s green', IntToHex(RGBToColor(0, $C0, 0), 6), IntToHex(ColorToRGB(bar.Color), 6));
  bar.ParentBackground := False;
  AssertEquals('off again: the bar''s grey', IntToHex(RGBToColor($80, $80, $80), 6), IntToHex(ColorToRGB(bar.Color), 6));
end;

procedure TParentBackgroundTest.TestAScrollBoxsViewportShowsThroughToo;
var
  box: TTyScrollBox;
  vp: TTyScrollContent;
  b: TTyButton;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // A box that scrolls inside a viewport: the viewport covers the box's body and has a
  // surface of its own (blue here). Red when ParentBackground on the box leaves the viewport
  // painted, and when a control in the viewport still takes the viewport's blue as its backdrop.
  NewForm;
  box := TTyScrollBox(Add(TTyScrollBox));
  vp := TTyScrollContent.Create(FForm);
  vp.Controller := FCtl;
  vp.SetBounds(0, 0, 200, 120);
  vp.Parent := box;
  b := TTyButton.Create(FForm);
  b.Controller := FCtl;
  b.Caption := '';
  b.SetBounds(20, 20, 100, 40);
  b.Parent := vp;
  LoadTheme(box, 'TyScrollContent { background: #0000C0; } '
    + 'TyButton { background: #404040; border-width: 0; border-radius: 14; }');
  bmp := Shoot(vp);
  try
    p := bmp.GetPixel(bmp.Width - 10, bmp.Height - 10);
    AssertTrue('off: the viewport''s blue, got ' + PixStr(p), Near(p, 0, 0, $C0));
  finally
    bmp.Free;
  end;
  box.ParentBackground := True;
  bmp := Shoot(vp);
  try
    p := bmp.GetPixel(bmp.Width - 10, bmp.Height - 10);
    AssertTrue('on: the form''s green through the viewport, got ' + PixStr(p), Near(p, 0, $C0, 0));
  finally
    bmp.Free;
  end;
  bmp := Shoot(b);
  try
    p := bmp.GetPixel(0, 0);
    AssertTrue('on: a button''s corner in the viewport is the form''s green, got ' + PixStr(p),
      Near(p, 0, $C0, 0));
  finally
    bmp.Free;
  end;
  box.ParentBackground := False;
  bmp := Shoot(vp);
  try
    p := bmp.GetPixel(bmp.Width - 10, bmp.Height - 10);
    AssertTrue('off again: the viewport''s blue, got ' + PixStr(p), Near(p, 0, 0, $C0));
  finally
    bmp.Free;
  end;
end;

procedure TParentBackgroundTest.TestACardsStripsGoToo;
var
  card: TTyCard;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
begin
  // The header strip and the actions rail are resolved under keys of their own (blue here).
  // Red when a card that shows through keeps them as solid bands.
  NewForm;
  card := TTyCard(Add(TTyCard));
  card.Title := '';
  card.ShowHeader := True;
  card.ShowActions := True;
  LoadTheme(card, 'TyCardHeader { background: #0000C0; border-width: 0; } '
    + 'TyCardActions { background: #0000C0; border-width: 0; }');
  bmp := Shoot(card);
  try
    p := bmp.GetPixel(bmp.Width - 8, 6);
    AssertTrue('off: the header strip''s blue, got ' + PixStr(p), Near(p, 0, 0, $C0));
    p := bmp.GetPixel(8, bmp.Height - 6);
    AssertTrue('off: the actions rail''s blue, got ' + PixStr(p), Near(p, 0, 0, $C0));
  finally
    bmp.Free;
  end;
  card.ParentBackground := True;
  bmp := Shoot(card);
  try
    p := bmp.GetPixel(bmp.Width - 8, 6);
    AssertTrue('on: the form''s green where the header strip was, got ' + PixStr(p), Near(p, 0, $C0, 0));
    p := bmp.GetPixel(8, bmp.Height - 6);
    AssertTrue('on: the form''s green where the rail was, got ' + PixStr(p), Near(p, 0, $C0, 0));
  finally
    bmp.Free;
  end;
end;

procedure TParentBackgroundTest.TestAMovedPanelShowsWhatIsBehindItsNewPlace;
var
  pnl: TTyPanel;
  p: TBGRAPixel;
begin
  // A panel keeps its picture in a cache. Over the picture's red half it shows red; moved,
  // not resized, over the blue half it shows blue. Red when the cache outlives the move.
  NeedPicture;
  NewForm;
  pnl := TTyPanel(Add(TTyPanel));
  pnl.SetBounds(10, 60, 100, 80);
  LoadTheme(pnl);
  pnl.ParentBackground := True;
  p := BodyPixel(pnl);
  AssertTrue('over the left half: the picture''s red, got ' + PixStr(p), Near(p, 255, 0, 0));
  pnl.SetBounds(200, 60, 100, 80);
  p := BodyPixel(pnl);
  AssertTrue('moved over the right half: the picture''s blue, got ' + PixStr(p), Near(p, 0, 0, 255));
end;

initialization
  RegisterTest(TParentBackgroundTest);
end.
