unit test.disabledbars;
{ #763, #769: a tab set, a menu bar and a ribbon that are disabled look it, and nothing on them is
  faded twice. That every built-in theme has a rule for them is TThemeDisabledLookTest's. }
{$mode objfpc}{$H+}
interface

uses
  Classes, SysUtils, Types, Controls, Forms, Graphics, Menus, LCLType, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Controller, tyControls.Base, tyControls.Panel, tyControls.Button,
  tyControls.ButtonGroup, tyControls.TabStrip, tyControls.TabSet, tyControls.PageControl, tyControls.Menu, tyControls.Ribbon,
  tyControls.RibbonBackstage;

type
  TDisabledBarsTest = class(TTestCase)
  private
    FForm: TForm;
    FCtl: TTyStyleController;
    FPanel: TTyPanel;           // #E0F0C0
    FSet: TTyTabSet;
    FPager: TTyPageControl;
    FMenu: TMainMenu;
    FBar: TTyMenuBar;
    FRibbon: TTyRibbon;
    FButton: TTyButton;
    { ACss after the rules every test has. }
    procedure Build(const ACss: string = '');
    procedure BuildRibbon;
    { As the window procedure has it painted, over fuchsia. }
    function Shot(ACtl: TWinControl; AClip: PRect = nil): TBGRABitmap;
    function Inked(const AInk: TBGRAPixel): Integer;
    procedure CheckSame(const AWhat: string; A, B: TBGRABitmap);
    procedure CheckHalfway(const AWhat: string; AOn, AOff: TBGRABitmap; AChanged: Integer;
      const ASkip: TRect);
    procedure CheckFadesOnce(const AWhat: string; ACtl: TWinControl; AChanged: Integer;
      const ASkip: TRect);
  protected
    procedure TearDown; override;
  published
    procedure TestATabSetIsFadedAsAWhole;
    procedure TestInADisabledPanelItIsFadedOnce;
    procedure TestTheGroundUnderATabSetStays;
    procedure TestAPartOfATabSetRepaintedFits;
    procedure TestAnOpacityOfAnEnabledOneHasNoEffectAsBefore;
    procedure TestAMenuBarGreysAllItsItems;
    procedure TestAMenuBarInADisabledPanel;
    procedure TestAMenuBarShowsNothingOfThePointer;
    procedure TestAMenuBarWithoutARuleTakesTheBaseLook;
    procedure TestAnOpacityOfTheMenuBarFadesItOnce;
    procedure TestARibbonIsFadedAsAWholeAndOnce;
    procedure TestWhatIsOnARibbonIsNotFadedAgain;
    procedure TestABackstageFadesOnItsOwnGround;
  end;

implementation

uses
  LCLIntf;

const
  cPlain = 'TyPanel { background: #E0F0C0; border-width: 0px; border-radius: 0px; } ' +
    'TyTabSet, TyPageControl { background: #FFFFFF; color: #101010; border-color: #2040A0; ' +
    'border-width: 1px; border-radius: 0px; } ' +
    'TyTabSet:disabled, TyPageControl:disabled { opacity: 0.5; } ' +
    'TyTab { background: #C8C8FF; color: #101010; border-radius: 0px; } ' +
    'TyTab:active { background: #FFFFFF; color: #C02020; } ' +
    'TyMenuBar { background: #FFFFFF; padding: 2px; border-width: 0px; } ' +
    'TyMenuItem { background: transparent; color: #102030; padding: 4px 8px; } ' +
    'TyMenuItem:hover { background: #C8C8C8; } ' +
    'TyMenuItem:disabled { color: #C01010; } ';

type
  TPaints = class(TWinControl);   // PaintWindow
  TBarMouse = class(TTyMenuBar);

procedure TDisabledBarsTest.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TDisabledBarsTest.Build(const ACss: string);
var
  caption: string;
  item: TMenuItem;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Color := TColor($C0F0E0);   // #E0F0C0 as well
  FForm.SetBounds(0, 0, 420, 300);
  FCtl := TTyStyleController.Create(FForm);
  FCtl.LoadThemeCss(cPlain + ACss);
  FPanel := TTyPanel.Create(FForm);
  FPanel.Controller := FCtl;
  FPanel.Parent := FForm;
  FPanel.SetBounds(0, 0, 400, 200);
  FSet := TTyTabSet.Create(FForm);
  FSet.Controller := FCtl;
  FSet.Font.PixelsPerInch := 96;
  FSet.Parent := FPanel;
  FSet.TabHeight := 28;
  FSet.Tabs.CommaText := 'Alpha,Beta,Gamma';
  FSet.TabIndex := 0;
  FSet.SetBounds(0, 0, 400, 28);
  FPager := TTyPageControl.Create(FForm);
  FPager.Controller := FCtl;
  FPager.Font.PixelsPerInch := 96;
  FPager.Parent := FPanel;
  FPager.TabHeight := 28;
  FPager.AddPage('Alpha');
  FPager.AddPage('Beta');
  FPager.SetBounds(0, 40, 400, 80);
  FMenu := TMainMenu.Create(FForm);
  for caption in TStringArray.Create('File', 'Edit') do
  begin
    item := TMenuItem.Create(FMenu);
    item.Caption := caption;
    FMenu.Items.Add(item);
  end;
  FBar := TTyMenuBar.Create(FForm);
  FBar.Controller := FCtl;
  FBar.Font.PixelsPerInch := 96;
  FBar.Align := alNone;
  FBar.Parent := FPanel;
  FBar.Menu := FMenu;
  FBar.SetBounds(0, 140, 200, 30);
end;

function TDisabledBarsTest.Shot(ACtl: TWinControl; AClip: PRect): TBGRABitmap;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf24bit;
    bmp.SetSize(ACtl.Width, ACtl.Height);
    bmp.Canvas.Brush.Color := clFuchsia;
    bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
    if AClip <> nil then
      IntersectClipRect(bmp.Canvas.Handle, AClip^.Left, AClip^.Top, AClip^.Right, AClip^.Bottom);
    TPaints(ACtl).PaintWindow(bmp.Canvas.Handle);
    SelectClipRGN(bmp.Canvas.Handle, 0);
    Result := TBGRABitmap.Create(bmp.Width, bmp.Height);
    Result.GetImageFromCanvas(bmp.Canvas, 0, 0);
  finally
    bmp.Free;
  end;
end;

{ How many pixels of the menu bar are near AInk. }
function TDisabledBarsTest.Inked(const AInk: TBGRAPixel): Integer;
var
  bmp: TBGRABitmap;
  x, y: Integer;
  p: TBGRAPixel;
begin
  Result := 0;
  bmp := Shot(FBar);
  try
    for y := 0 to bmp.Height - 1 do
      for x := 0 to bmp.Width - 1 do
      begin
        p := bmp.GetPixel(x, y);
        if Abs(p.red - AInk.red) + Abs(p.green - AInk.green) + Abs(p.blue - AInk.blue) < 60 then
          Inc(Result);
      end;
  finally
    bmp.Free;
  end;
end;

procedure TDisabledBarsTest.CheckSame(const AWhat: string; A, B: TBGRABitmap);
var
  x, y, n: Integer;
  p, q: TBGRAPixel;
begin
  n := 0;
  for y := 0 to A.Height - 1 do
    for x := 0 to A.Width - 1 do
    begin
      p := A.GetPixel(x, y);
      q := B.GetPixel(x, y);
      if (p.red <> q.red) or (p.green <> q.green) or (p.blue <> q.blue) then Inc(n);
    end;
  AssertEquals(AWhat + ': pixels that differ', 0, n);
end;

{ Every pixel but those in ASkip is half way from what it was to the ground, #E0F0C0. }
procedure TDisabledBarsTest.CheckHalfway(const AWhat: string; AOn, AOff: TBGRABitmap;
  AChanged: Integer; const ASkip: TRect);
var
  x, y, wrong, changed: Integer;
  p, q: TBGRAPixel;

  function Off(AEnabled, AGround, AIs: Integer): Boolean;
  begin
    Result := Abs((AEnabled + AGround) div 2 - AIs) > 3;   // two times rounded to a byte
  end;

begin
  wrong := 0;
  changed := 0;
  for y := 0 to AOn.Height - 1 do
    for x := 0 to AOn.Width - 1 do
    begin
      if PtInRect(ASkip, Point(x, y)) then Continue;
      p := AOn.GetPixel(x, y);
      q := AOff.GetPixel(x, y);
      if Off(p.red, $E0, q.red) or Off(p.green, $F0, q.green) or Off(p.blue, $C0, q.blue) then
        Inc(wrong);
      if Abs(p.red - q.red) + Abs(p.green - q.green) + Abs(p.blue - q.blue) > 24 then Inc(changed);
    end;
  AssertTrue(Format('%s: it looks enabled, only %d pixels changed', [AWhat, changed]),
    changed > AChanged);
  AssertEquals(AWhat + ': pixels not half way to the ground', 0, wrong);
end;

procedure TDisabledBarsTest.CheckFadesOnce(const AWhat: string; ACtl: TWinControl;
  AChanged: Integer; const ASkip: TRect);
var
  on_, off, back: TBGRABitmap;
begin
  off := nil;
  back := nil;
  on_ := Shot(ACtl);
  try
    ACtl.Enabled := False;
    off := Shot(ACtl);
    CheckHalfway(AWhat, on_, off, AChanged, ASkip);
    ACtl.Enabled := True;
    back := Shot(ACtl);
    CheckSame(AWhat + ', enabled again', on_, back);
  finally
    on_.Free;
    off.Free;
    back.Free;
  end;
end;

{ ---- the tab set ---- }

procedure TDisabledBarsTest.TestATabSetIsFadedAsAWhole;
begin
  Build;
  CheckFadesOnce('a tab set', FSet, 1000, Rect(0, 0, 0, 0));
  CheckFadesOnce('a page control, as before', FPager, 1000, Rect(0, 0, 0, 0));
end;

procedure TDisabledBarsTest.TestInADisabledPanelItIsFadedOnce;
var
  own, by, both: TBGRABitmap;
begin
  Build;
  by := nil;
  both := nil;
  FSet.Enabled := False;
  own := Shot(FSet);
  try
    FPanel.Enabled := False;
    both := Shot(FSet);
    CheckSame('the strip and its panel', own, both);
    FSet.Enabled := True;
    by := Shot(FSet);
    CheckSame('the panel alone', own, by);
  finally
    own.Free;
    by.Free;
    both.Free;
  end;
end;

{ On a gradient, a title bar's say, the empty part of the strip is no box in one colour. }
procedure TDisabledBarsTest.TestTheGroundUnderATabSetStays;
var
  on_, off: TBGRABitmap;
  x, n, from: Integer;
begin
  Build('TyPanel { background: linear-gradient(0deg, #102060, #F0F0F0); }');
  FPanel.Width := 800;
  FSet.Width := 800;
  off := nil;
  on_ := Shot(FSet);
  try
    FSet.Enabled := False;
    off := Shot(FSet);
    from := FSet.TabRect(2).Right;
    AssertTrue('setup: a gradient', on_.GetPixel(798, 10).red - on_.GetPixel(from, 10).red > 60);
    n := 0;
    for x := from to 799 do
      if Abs(on_.GetPixel(x, 10).red - off.GetPixel(x, 10).red) > 3 then Inc(n);
    AssertEquals('pixels of the ground that changed', 0, n);
  finally
    on_.Free;
    off.Free;
  end;
end;

procedure TDisabledBarsTest.TestAPartOfATabSetRepaintedFits;
var
  whole, part: TBGRABitmap;
  clip: TRect;
  x, y, wrong: Integer;
  p, q: TBGRAPixel;
begin
  Build;
  FSet.Enabled := False;
  clip := Rect(37, 3, 171, 22);
  part := nil;
  whole := Shot(FSet);
  try
    part := Shot(FSet, @clip);
    wrong := 0;
    for y := 0 to whole.Height - 1 do
      for x := 0 to whole.Width - 1 do
      begin
        p := part.GetPixel(x, y);
        if PtInRect(clip, Point(x, y)) then q := whole.GetPixel(x, y) else q := BGRA(255, 0, 255);
        if (Abs(p.red - q.red) > 1) or (Abs(p.green - q.green) > 1) or (Abs(p.blue - q.blue) > 1) then
          Inc(wrong);
      end;
    AssertEquals('pixels that do not fit what is round them', 0, wrong);
  finally
    whole.Free;
    part.Free;
  end;
end;

{ Main applies it. A 3.0 program that has one in a theme of its own looks as it did; the same for a
  button group (#750). }
procedure TDisabledBarsTest.TestAnOpacityOfAnEnabledOneHasNoEffectAsBefore;
const
  cGroup = 'TyButtonGroup { background: #FFE0A0; color: #000000; border-width: 0px; } ';
var
  group: TTyButtonGroup;
  shots: array[0..4] of TBGRABitmap;
  i: Integer;
begin
  Build(cGroup);
  group := TTyButtonGroup.Create(FForm);
  group.Controller := FCtl;
  group.Parent := FPanel;
  group.Items.CommaText := 'One,Two';
  group.SetBounds(220, 140, 150, 28);
  for i := 0 to High(shots) do shots[i] := nil;
  try
    shots[0] := Shot(FSet);
    shots[1] := Shot(group);
    FCtl.LoadThemeCss(cPlain + cGroup + 'TyTabSet, TyButtonGroup { opacity: 0.4; }');
    shots[2] := Shot(FSet);
    shots[3] := Shot(group);
    CheckSame('a tab set', shots[0], shots[2]);
    CheckSame('a button group', shots[1], shots[3]);
    group.Enabled := False;
    shots[4] := Shot(group);
    AssertFalse('setup: a disabled one has it', shots[4].Equals(shots[3]));
  finally
    for i := 0 to High(shots) do shots[i].Free;
  end;
end;

{ ---- the menu bar ---- }

procedure TDisabledBarsTest.TestAMenuBarGreysAllItsItems;
var
  on_, back: TBGRABitmap;
  one: Integer;
begin
  Build;
  back := nil;
  on_ := Shot(FBar);
  try
    AssertTrue('enabled: the ink of the items', Inked(BGRA($10, $20, $30)) > 0);
    AssertEquals('enabled: none is grey', 0, Inked(BGRA($C0, $10, $10)));
    FMenu.Items[0].Enabled := False;
    one := Inked(BGRA($C0, $10, $10));
    AssertTrue('setup: one item disabled', one > 0);
    FMenu.Items[0].Enabled := True;
    FBar.Enabled := False;
    AssertEquals('nothing in the ink of an enabled item', 0, Inked(BGRA($10, $20, $30)));
    AssertTrue('every item is grey, not the first alone', Inked(BGRA($C0, $10, $10)) > one);
    FBar.Enabled := True;
    back := Shot(FBar);
    CheckSame('enabled again', on_, back);
  finally
    on_.Free;
    back.Free;
  end;
end;

procedure TDisabledBarsTest.TestAMenuBarInADisabledPanel;
var
  own, by: TBGRABitmap;
begin
  Build;
  by := nil;
  FBar.Enabled := False;
  own := Shot(FBar);
  try
    FBar.Enabled := True;
    FPanel.Enabled := False;
    by := Shot(FBar);
    CheckSame('as when it is disabled itself', own, by);
    AssertEquals('nothing in the ink of an enabled item', 0, Inked(BGRA($10, $20, $30)));
  finally
    own.Free;
    by.Free;
  end;
end;

procedure TDisabledBarsTest.TestAMenuBarShowsNothingOfThePointer;
begin
  Build;
  TBarMouse(FBar).MouseMove([], 12, 12);
  AssertTrue('setup: hovered', Inked(BGRA($C8, $C8, $C8)) > 100);
  FBar.Enabled := False;
  AssertTrue('no highlight on a disabled bar', Inked(BGRA($C8, $C8, $C8)) < 20);
end;

{ A theme with a rule for the bar itself and none for it disabled: the items take their own look,
  which is the base layer's here. }
procedure TDisabledBarsTest.TestAMenuBarWithoutARuleTakesTheBaseLook;
var
  items, whole: TBGRABitmap;
  i: Integer;
begin
  Build;
  FCtl.LoadThemeCss('TyMenuBar { background: #FFFFFF; padding: 2px; }');
  for i := 0 to 1 do FMenu.Items[i].Enabled := False;
  whole := nil;
  items := Shot(FBar);
  try
    for i := 0 to 1 do FMenu.Items[i].Enabled := True;
    FBar.Enabled := False;
    whole := Shot(FBar);
    CheckSame('as when every item is disabled', items, whole);
  finally
    items.Free;
    whole.Free;
  end;
end;

{ Then the items are drawn as at rest, and the bar is faded with them: one that is disabled itself
  is no paler than the rest. An opacity it has when enabled as well is no look of a disabled one. }
procedure TDisabledBarsTest.TestAnOpacityOfTheMenuBarFadesItOnce;
var
  off, one: TBGRABitmap;
begin
  Build('TyMenuBar:disabled { opacity: 0.5; }');
  CheckFadesOnce('a menu bar', FBar, 50, Rect(0, 0, 0, 0));
  one := nil;
  FBar.Enabled := False;
  off := Shot(FBar);
  try
    FMenu.Items[0].Enabled := False;
    one := Shot(FBar);
    CheckSame('a disabled item in the disabled bar', off, one);
  finally
    off.Free;
    one.Free;
  end;
  FMenu.Items[0].Enabled := True;
  FCtl.LoadThemeCss(cPlain + 'TyMenuBar, TyMenuBar:disabled { opacity: 0.8; }');
  AssertEquals('as faint when enabled: the items are grey', 0, Inked(BGRA($3A, $4A, $4D)));
end;

{ ---- the ribbon ---- }

procedure TDisabledBarsTest.BuildRibbon;
var
  group: TTyRibbonGroup;
begin
  Build('TyRibbon { background: #FFFFFF; border-color: #2040A0; border-width: 1px; border-radius: 0px; } ' +
    'TyRibbon:disabled { opacity: 0.5; } ' +
    'TyRibbonGroup { background: transparent; color: #602020; border-width: 0px; } ' +
    'TyButton { background: #FFE0A0; color: #000000; border-width: 0px; border-radius: 0px; } ' +
    'TyButton.primary { background: #0000FF; color: #FFFFFF; } ' +
    'TyButton:disabled { opacity: 0.5; }');
  FreeAndNil(FPanel);
  FRibbon := TTyRibbon.Create(FForm);
  FRibbon.Controller := FCtl;
  FRibbon.Font.PixelsPerInch := 96;
  FRibbon.Parent := FForm;
  FRibbon.Align := alNone;
  FRibbon.TabHeight := 28;
  FRibbon.SetBounds(0, 0, 400, 130);
  FRibbon.FileTab := True;
  FRibbon.AddPage('Home');
  FRibbon.AddPage('Insert');
  FRibbon.Pages[0].Controller := FCtl;
  group := TTyRibbonGroup.Create(FForm);
  group.Controller := FCtl;
  group.Caption := 'Group';
  group.Parent := FRibbon.Pages[0];
  group.Width := 200;
  FButton := TTyButton.Create(FForm);
  FButton.Controller := FCtl;
  FButton.Font.PixelsPerInch := 96;
  FButton.Caption := 'Paste';
  FButton.Parent := group;
  FButton.SetBounds(10, 10, 80, 26);
end;

procedure TDisabledBarsTest.TestARibbonIsFadedAsAWholeAndOnce;
begin
  BuildRibbon;
  { the File tab is laid over the top line of the frame, which shows through it a little }
  CheckFadesOnce('the strip, the File tab and the arrow', FRibbon, 2000, Rect(0, 27, 52, 28));
end;

{ The page and the groups are the ground their controls stand on, and the controls fade themselves
  toward it. }
procedure TDisabledBarsTest.TestWhatIsOnARibbonIsNotFadedAgain;
var
  shots: array[0..5] of TBGRABitmap;
  i: Integer;
begin
  BuildRibbon;
  for i := 0 to High(shots) do shots[i] := nil;
  try
    shots[0] := Shot(FRibbon.Pages[0]);
    shots[1] := Shot(FButton.Parent);
    FButton.Enabled := False;
    shots[2] := Shot(FButton);
    FButton.Enabled := True;
    FRibbon.Enabled := False;
    shots[3] := Shot(FRibbon.Pages[0]);
    shots[4] := Shot(FButton.Parent);
    shots[5] := Shot(FButton);
    CheckSame('the page', shots[0], shots[3]);
    CheckSame('the group', shots[1], shots[4]);
    CheckSame('a button, as when it alone is disabled', shots[2], shots[5]);
  finally
    for i := 0 to High(shots) do shots[i].Free;
  end;
end;

{ Its content side is the ground of the controls the application puts there: that stays, and the
  side bar and the texts fade toward it. }
procedure TDisabledBarsTest.TestABackstageFadesOnItsOwnGround;
const
  cStage = 'TyRibbonBackstage:disabled { opacity: 0.5; } TyButton.primary { background: #0000FF; color: #FFFFFF; } ';
var
  b: TTyRibbonBackstage;
  off: TBGRABitmap;
  q: TBGRAPixel;
begin
  Build('TyRibbonBackstage { background: #FFFFFF; color: #000000; } ' + cStage);
  FreeAndNil(FPanel);
  b := TTyRibbonBackstage.Create(FForm);
  b.Controller := FCtl;
  b.Font.PixelsPerInch := 96;
  b.Parent := FForm;
  b.Align := alNone;
  b.SetBounds(0, 0, 400, 120);
  b.SidebarWidth := 100;
  b.Enabled := False;
  off := Shot(b);
  try
    q := off.GetPixel(300, 60);
    AssertEquals('the content side stays', 'FFFFFF',
      IntToHex(q.red, 2) + IntToHex(q.green, 2) + IntToHex(q.blue, 2));
    q := off.GetPixel(90, 110);
    AssertTrue(Format('the side bar half way to it: %d,%d,%d', [q.red, q.green, q.blue]),
      (Abs(q.red - 128) <= 3) and (Abs(q.green - 128) <= 3) and (q.blue >= 252));
    { one without a colour shows the form: that is what it fades toward }
    FreeAndNil(off);
    FCtl.LoadThemeCss('TyRibbonBackstage { background: transparent; color: #000000; } ' + cStage);
    off := Shot(b);
    q := off.GetPixel(300, 60);
    AssertEquals('the form under a transparent one', 'E0F0C0',
      IntToHex(q.red, 2) + IntToHex(q.green, 2) + IntToHex(q.blue, 2));
  finally
    off.Free;
  end;
end;

initialization
  RegisterTest(TDisabledBarsTest);
end.
