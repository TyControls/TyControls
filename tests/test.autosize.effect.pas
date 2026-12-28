unit test.autosize.effect;
{ #114: AutoSize := True now does something on the controls where it did nothing. One line
  fields take one line of the font plus the padding (as TTySpinEdit always did, and LCL's
  TEdit does); bars keep their theme height and grow for a bigger font; content-sized
  controls take their content; a control with no natural size keeps its bounds rather than
  shrinking to an internal scroll bar. And a theme switch re-fits them, since the padding
  and the font come from the theme. }
{$mode objfpc}{$H+}
interface

uses
  Classes, SysUtils, Controls, Graphics, Forms, LCLType, LCLIntf, fpcunit, testregistry,
  tyControls.Types, tyControls.Controller, tyControls.Base, tyControls.Edit,
  tyControls.NumericEdit, tyControls.SpinEdit, tyControls.ComboBox, tyControls.StatusBar,
  tyControls.ScrollBar, tyControls.Rating, tyControls.Memo, tyControls.TreeView,
  tyControls.Badge, tyControls.Tag, tyControls.Segmented, tyControls.Pagination,
  tyControls.Steps, tyControls.Breadcrumb, tyControls.Alert, tyControls.BuiltinThemes, tyControls.ListBox,
  tyControls.Panel, tyControls.ToolBar, tyControls.ToolBarEx, tyControls.ToolGroupPanel,
  tyControls.ControlBar, tyControls.CoolBar, tyControls.RelativePanel,
  tyControls.MRUComboBox, tyControls.ComboBoxEx, tyControls.FontComboBox,
  tyControls.FontSizeComboBox, tyControls.CheckComboBox, tyControls.ColorBox,
  tyControls.ColorComboBox, tyControls.OfficeComboBox, tyControls.AdvancedComboBox,
  tyControls.FilterComboBox, tyControls.ShellComboBox, test.dpi.support;

type
  TAutoSizeEffectTest = class(TTestCase)
  private
    FForm: TForm;
    FCtl: TTyStyleController;   // of the controls Shown makes; nil: the default one
    function ThemePath(const AName: string): string;
    procedure Place(AControl: TControl; W, H: Integer);
    { LCL applies AutoSize once the form can lay out, which a headless form never does;
      TyTestSettle runs the same step: GetPreferredSize, then the bounds. }
    procedure Fit;
    { The preferred size LCL holds now, NOT invalidated first: what a re-fit would have
      to have refreshed. }
    function Held(AControl: TControl): Integer;
    { Shown, with AutoSize, 200 x 60 at first: the size a control of this class comes to. }
    function Shown(AClass: TControlClass; const AOverride, AClassName: string): TControl;
    procedure CheckRefits(const AOverride, AClassName: string);
    procedure ShrinkWhenWide(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAnEditTakesOneLineOfItsFont;
    procedure TestAnEditGrowsWithItsFont;
    procedure TestANumericEditInheritsIt;
    procedure TestAnEditAndASpinEditAgree;
    procedure TestAComboTakesOneLineButASimpleOneKeepsItsHeight;
    procedure TestAStatusBarKeepsItsThemeHeightAndGrowsForABigFont;
    procedure TestAScrollBarTakesItsThickness;
    procedure TestARatingTakesItsStars;
    procedure TestABadgeTakesItsPill;
    procedure TestAMemoAndATreeKeepTheirBounds;
    procedure TestAThemeSwitchRefits;
    procedure TestAThemeSwitchRefitsTheContentSizedBars;
    { #765 }
    procedure TestItsOwnStyleOverrideRefits;
    procedure TestItsStyleClassRefits;
    procedure TestAnOnResizeThatSetsAnotherStyle;
  end;

  { #787: a combo box with an edit box, whose parts lie in it. LCL sizes a control only on a form
    that shows, so these do, off the screen. }
  TAutoSizeComboTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    FCombo, FList, FPlain: TTyComboBox;
    procedure NewForm;
    procedure Rescale(AFrom, ATo: Integer);
    procedure Combos;
    { FCombo is as high as FList, which is pick-only, and its field is where the one of FPlain is,
      which has no AutoSize. The height, for the caller to look at. }
    function Fits(const AWhat: string): Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestEveryComboInEveryStyle;
    procedure TestAComboFollowsItsStyle;
    procedure TestAComboWhoseStyleChanges;
    procedure TestAComboInEveryContainer;
  end;

implementation

type
  TEditAcc = class(TTyEdit)
  public
    function Want: Integer;
  end;

function TEditAcc.Want: Integer;
begin
  Result := TyFieldPreferredHeight(CurrentStyle, ResolveFontSize(CurrentStyle), Font.PixelsPerInch);
end;

procedure TAutoSizeEffectTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 600, 400);
end;

procedure TAutoSizeEffectTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TAutoSizeEffectTest.ThemePath(const AName: string): string;
begin
  Result := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'themes' + PathDelim
    + 'builtin' + PathDelim + AName;
end;

procedure TAutoSizeEffectTest.Fit;
begin
  TyTestSettle(FForm);
end;

function TAutoSizeEffectTest.Held(AControl: TControl): Integer;
var
  w, h: Integer;
begin
  w := 0;
  h := 0;
  AControl.GetPreferredSize(w, h, True, False);
  Result := h;
end;

procedure TAutoSizeEffectTest.Place(AControl: TControl; W, H: Integer);
begin
  AControl.Parent := FForm;
  AControl.Font.PixelsPerInch := 96;
  AControl.SetBounds(10, 10, W, H);
end;

procedure TAutoSizeEffectTest.TestAnEditTakesOneLineOfItsFont;
var
  e: TEditAcc;
begin
  e := TEditAcc.Create(FForm);
  Place(e, 150, 60);
  e.AutoSize := True;
  Fit;
  AssertEquals('one line of the font plus the padding', e.Want, e.Height);
  AssertTrue('and that is less than the 60 it had', e.Height < 60);
  AssertEquals('the width stays the form''s', 150, e.Width);
end;

procedure TAutoSizeEffectTest.TestAnEditGrowsWithItsFont;
var
  e: TEditAcc;
  was: Integer;
begin
  e := TEditAcc.Create(FForm);
  Place(e, 150, 28);
  e.AutoSize := True;
  Fit;
  was := e.Height;
  e.Font.Size := 24;
  Fit;
  AssertTrue(Format('a bigger font, a taller edit (%d -> %d)', [was, e.Height]), e.Height > was + 10);
end;

procedure TAutoSizeEffectTest.TestANumericEditInheritsIt;
var
  n: TTyNumericEdit;
begin
  n := TTyNumericEdit.Create(FForm);
  Place(n, 120, 60);
  n.AutoSize := True;
  Fit;
  AssertTrue('a descendant of the edit sizes too', n.Height < 60);
end;

procedure TAutoSizeEffectTest.TestAnEditAndASpinEditAgree;
var
  e: TTyEdit;
  s: TTySpinEdit;
begin
  e := TTyEdit.Create(FForm);
  Place(e, 120, 40);
  s := TTySpinEdit.Create(FForm);
  Place(s, 120, 40);
  e.AutoSize := True;
  Fit;
  s.AutoSize := True;
  Fit;
  AssertEquals('side by side they line up', s.Height, e.Height);
end;

procedure TAutoSizeEffectTest.TestAComboTakesOneLineButASimpleOneKeepsItsHeight;
var
  c, simple: TTyComboBox;
begin
  c := TTyComboBox.Create(FForm);
  Place(c, 150, 60);
  c.AutoSize := True;
  Fit;
  AssertTrue('a drop-down combo sizes to its field', c.Height < 60);
  simple := TTyComboBox.Create(FForm);
  Place(simple, 150, 160);
  simple.Style := csSimple;
  simple.Height := 160;
  simple.AutoSize := True;
  Fit;
  AssertEquals('a simple one keeps field + list', 160, simple.Height);
end;

procedure TAutoSizeEffectTest.TestAStatusBarKeepsItsThemeHeightAndGrowsForABigFont;
var
  b: TTyStatusBar;
  themed: Integer;
begin
  b := TTyStatusBar.Create(FForm);
  b.Align := alNone;
  Place(b, 300, 60);
  b.AutoSize := True;
  Fit;
  themed := b.Height;
  AssertTrue('the theme''s bar height, not the 60 it was given', themed < 60);
  b.Font.Size := 28;
  Fit;
  AssertTrue(Format('a font the bar cannot hold grows it (%d -> %d)', [themed, b.Height]),
    b.Height > themed);
end;

procedure TAutoSizeEffectTest.TestAScrollBarTakesItsThickness;
var
  s: TTyScrollBar;
  thick: Integer;
begin
  s := TTyScrollBar.Create(FForm);
  Place(s, 50, 160);
  thick := s.Width;
  s.Width := 50;
  s.AutoSize := True;
  Fit;
  AssertTrue('the thickness, not the 50 it was given', s.Width < 50);
  AssertEquals('the length stays the form''s', 160, s.Height);
end;

procedure TAutoSizeEffectTest.TestARatingTakesItsStars;
var
  r: TTyRating;
  one: Integer;
begin
  r := TTyRating.Create(FForm);
  Place(r, 40, 40);
  r.AutoSize := True;
  Fit;
  one := r.Height;
  AssertEquals('five square cells', 5 * one, r.Width);
  r.Count := 7;
  Fit;
  AssertEquals('seven of them', 7 * one, r.Width);
end;

procedure TAutoSizeEffectTest.TestABadgeTakesItsPill;
var
  b: TTyBadge;
  w, h: Integer;
begin
  { The badge sizes itself to its pill whatever AutoSize says; what AutoSize adds is that
    LCL, asking the badge what it wants -- as a parent that sizes to its children does --
    hears the pill too, and not 0 x 0. }
  b := TTyBadge.Create(FForm);
  b.Value := 5;
  Place(b, 200, 100);
  b.AutoSize := True;
  Fit;
  w := 0;
  h := 0;
  b.InvalidatePreferredSize;
  b.GetPreferredSize(w, h, True, False);
  AssertEquals('LCL hears the pill''s width', b.Width, w);
  AssertEquals('and its height', b.Height, h);
  AssertTrue('a pill, not the 200 x 100 it was given', (w > 0) and (w < 200) and (h < 100));
end;

procedure TAutoSizeEffectTest.TestAMemoAndATreeKeepTheirBounds;
var
  m: TTyMemo;
  t: TTyTreeView;
  i: Integer;
begin
  m := TTyMemo.Create(FForm);
  Place(m, 200, 150);
  for i := 1 to 60 do m.Lines.Add('line ' + IntToStr(i));
  m.AutoSize := True;
  Fit;
  AssertEquals('the memo keeps its width', 200, m.Width);
  AssertEquals('and its height', 150, m.Height);
  t := TTyTreeView.Create(FForm);
  Place(t, 200, 150);
  for i := 1 to 60 do t.Items.Add(nil, 'node ' + IntToStr(i));
  t.AutoSize := True;
  Fit;
  AssertEquals('the tree keeps its width', 200, t.Width);
  AssertEquals('and its height', 150, t.Height);
end;

procedure TAutoSizeEffectTest.TestAThemeSwitchRefits;
var
  ctl: TTyStyleController;
  e: TEditAcc;
  before: Integer;
begin
  ctl := TTyStyleController.Create(nil);
  try
    e := TEditAcc.Create(FForm);
    e.Controller := ctl;
    Place(e, 150, 60);
    e.AutoSize := True;
    Fit;
    before := Held(e);
    ctl.LoadThemeCss('TyEdit { padding: 14px 6px; font-size: 9px; }');   // roomier fields
    AssertEquals('the edit asks again under the new theme', e.Want, Held(e));
    AssertTrue(Format('and that moved it (%d -> %d)', [before, Held(e)]), Held(e) <> before);
  finally
    FreeAndNil(FForm);   // the edit goes before its controller
    ctl.Free;
  end;
end;

{ #114: the tag, the segmented control, the pagination, the steps and the breadcrumb take
  their size from their content in the theme's font and padding, so a theme switch re-fits
  them too -- not only the first fit. }
procedure TAutoSizeEffectTest.TestAThemeSwitchRefitsTheContentSizedBars;
var
  ctl: TTyStyleController;
  tg: TTyTag;
  sg: TTySegmented;
  pg: TTyPagination;
  st: TTySteps;
  bc: TTyBreadcrumb;
  ctls: array[0..4] of TControl;
  w0, h0: array[0..4] of Integer;
  i, w, h: Integer;
begin
  ctl := TTyStyleController.Create(nil);
  try
    tg := TTyTag.Create(FForm);
    tg.Caption := 'Tag';
    sg := TTySegmented.Create(FForm);
    sg.Items.Add('One');
    sg.Items.Add('Two');
    pg := TTyPagination.Create(FForm);
    pg.PageCount := 5;
    st := TTySteps.Create(FForm);
    st.Items.Add('Cart');
    st.Items.Add('Pay');
    bc := TTyBreadcrumb.Create(FForm);
    bc.Items.Add('Home');
    bc.Items.Add('Docs');
    ctls[0] := tg; ctls[1] := sg; ctls[2] := pg; ctls[3] := st; ctls[4] := bc;
    tg.Controller := ctl; sg.Controller := ctl; pg.Controller := ctl;
    st.Controller := ctl; bc.Controller := ctl;
    for i := 0 to 4 do
    begin
      Place(ctls[i], 300, 80);
      ctls[i].AutoSize := True;
    end;
    Fit;
    for i := 0 to 4 do
    begin
      w0[i] := 0;
      h0[i] := 0;
      ctls[i].GetPreferredSize(w0[i], h0[i], True, False);
    end;
    ctl.LoadThemeCss(
      'TyTag { font-size: 24px; padding: 10px 20px; }' +
      'TySegmented { font-size: 24px; padding: 10px; }' +
      'TySegmentedItem { font-size: 24px; padding: 10px 20px; }' +
      'TyPagination { font-size: 24px; padding: 10px; }' +
      'TyPaginationItem { font-size: 24px; padding: 10px 20px; }' +
      'TySteps { font-size: 24px; padding: 10px; }' +
      'TyBreadcrumb { font-size: 24px; padding: 10px; }' +
      'TyBreadcrumbItem { font-size: 24px; padding: 10px 20px; }');
    for i := 0 to 4 do
    begin
      w := 0;
      h := 0;
      ctls[i].GetPreferredSize(w, h, True, False);
      AssertTrue(Format('%s asks again under the new theme (%dx%d -> %dx%d)',
        [ctls[i].ClassName, w0[i], h0[i], w, h]), (w <> w0[i]) or (h <> h0[i]));
    end;
  finally
    FreeAndNil(FForm);   // the controls go before their controller
    ctl.Free;
  end;
end;

function TAutoSizeEffectTest.Shown(AClass: TControlClass; const AOverride, AClassName: string): TControl;
begin
  Result := AClass.Create(FForm);
  Place(Result, 200, 60);
  if Result is TTyGraphicControl then
  begin
    TTyGraphicControl(Result).Controller := FCtl;
    TTyGraphicControl(Result).StyleOverride := AOverride;
    TTyGraphicControl(Result).StyleClass := AClassName;
  end
  else
  begin
    TTyCustomControl(Result).Controller := FCtl;
    TTyCustomControl(Result).StyleOverride := AOverride;
    TTyCustomControl(Result).StyleClass := AClassName;
  end;
  if Result is TTyTag then TTyTag(Result).Caption := 'A caption';
  if Result is TTyAlert then TTyAlert(Result).Caption := 'A caption';
  Result.AutoSize := True;
  FForm.Show;
  Application.ProcessMessages;
end;

{ The control comes to the size one has that had the style from the start. }
procedure TAutoSizeEffectTest.CheckRefits(const AOverride, AClassName: string);
const
  Classes_: array[0..4] of TControlClass = (TTyEdit, TTyComboBox, TTyAlert, TTyTag, TTyBadge);
var
  i: Integer;
  c: TControl;
  was, fresh: string;

  function SizeOf_(AControl: TControl): string;
  begin
    Result := Format('%d x %d', [AControl.Width, AControl.Height]);
  end;

begin
  for i := 0 to High(Classes_) do
  begin
    TearDown;
    SetUp;
    FForm.SetBounds(20000, 100, 500, 300);
    fresh := SizeOf_(Shown(Classes_[i], AOverride, AClassName));
    c := Shown(Classes_[i], '', '');
    was := SizeOf_(c);
    AssertFalse(Format('setup: %s, %s and %s', [c.ClassName, was, fresh]), was = fresh);
    if c is TTyGraphicControl then
    begin
      TTyGraphicControl(c).StyleOverride := AOverride;
      TTyGraphicControl(c).StyleClass := AClassName;
    end
    else
    begin
      TTyCustomControl(c).StyleOverride := AOverride;
      TTyCustomControl(c).StyleClass := AClassName;
    end;
    Application.ProcessMessages;
    AssertEquals(c.ClassName, fresh, SizeOf_(c));
  end;
end;

{ The theme has the version it had: only the style of this one control is another. }
procedure TAutoSizeEffectTest.TestItsOwnStyleOverrideRefits;
begin
  CheckRefits('font-size: 24px; padding: 9px 11px;', '');
end;

procedure TAutoSizeEffectTest.TestItsStyleClassRefits;
var
  css: string;
begin
  css := '.big { font-size: 24px; padding: 9px 11px; } ';
  FCtl := TTyStyleController.Create(nil);
  try
    FCtl.LoadThemeCss('TyEdit' + css + 'TyComboBox' + css + 'TyAlert' + css + 'TyTag' + css
      + 'TyBadge' + css);
    CheckRefits('', 'big');
  finally
    FreeAndNil(FForm);   // the controls go before their controller
    FreeAndNil(FCtl);
  end;
end;

procedure TAutoSizeEffectTest.ShrinkWhenWide(Sender: TObject);
begin
  if TControl(Sender).Width > 100 then TTyTag(Sender).StyleOverride := 'font-size: 7px;';
end;

procedure TAutoSizeEffectTest.TestAnOnResizeThatSetsAnotherStyle;
var
  t: TTyTag;
  fresh: Integer;
begin
  FForm.SetBounds(20000, 100, 500, 300);
  fresh := Shown(TTyTag, 'font-size: 7px;', '').Width;
  t := TTyTag(Shown(TTyTag, '', ''));
  AssertTrue(Format('setup: narrow, %d', [t.Width]), t.Width < 100);
  t.OnResize := @ShrinkWhenWide;
  t.StyleOverride := 'font-size: 30px;';
  AssertEquals('setup: the handler has set its own', 'font-size: 7px;', t.StyleOverride);
  Application.ProcessMessages;
  AssertEquals('fitted to the last', fresh, t.Width);
end;

{ ---- #787 ---- }

const
  cBig = 'font-size: 30px; padding: 12px 14px;';

function PartOf(ACombo: TTyComboBox; AClass: TControlClass): TControl;
var
  i: Integer;
begin
  for i := 0 to ACombo.ControlCount - 1 do
    if ACombo.Controls[i].Visible and (ACombo.Controls[i] is AClass) then Exit(ACombo.Controls[i]);
  Result := nil;
end;

function FieldOf(ACombo: TTyComboBox): TControl;
begin
  Result := PartOf(ACombo, TTyEdit);
end;

function BoundsText(AControl: TControl): string;
begin
  if AControl = nil then Exit('none');
  Result := Format('%d,%d %d x %d', [AControl.Left, AControl.Top, AControl.Width, AControl.Height]);
end;

procedure TAutoSizeComboTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(TyBuiltinThemeCss('system'));
  FCtl.Mode := 'light';
  FForm := nil;
end;

procedure TAutoSizeComboTest.TearDown;
begin
  FreeAndNil(FForm);
  FCtl.Free;
end;

procedure TAutoSizeComboTest.NewForm;
begin
  FreeAndNil(FForm);
  FForm := TForm.CreateNew(nil);
  FForm.Position := poDesigned;
  FForm.SetBounds(20000, 100, 600, 400);
  FForm.Font.PixelsPerInch := 96;
end;

procedure TAutoSizeComboTest.Rescale(AFrom, ATo: Integer);
begin
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, FForm.Width, MulDiv(FForm.Width, ATo, AFrom));
  Application.ProcessMessages;
end;

procedure TAutoSizeComboTest.Combos;

  function Make(ATop: Integer; AStyle: TTyComboBoxStyle; AAutoSize: Boolean): TTyComboBox;
  begin
    Result := TTyComboBox.Create(FForm);
    Result.Controller := FCtl;
    Result.Parent := FForm;
    Result.SetBounds(10, ATop, 160, 70);
    Result.Style := AStyle;
    Result.AutoSize := AAutoSize;
  end;

begin
  NewForm;
  FCombo := Make(10, csDropDown, True);
  FList := Make(110, csDropDownList, True);
  FPlain := Make(210, csDropDown, False);
  FForm.Show;
  Application.ProcessMessages;
end;

function TAutoSizeComboTest.Fits(const AWhat: string): Integer;
begin
  Application.ProcessMessages;
  Result := FCombo.Height;
  AssertEquals(AWhat + ': the height a pick-only one asks for', FList.Height, Result);
  AssertEquals(AWhat + ': its width stays', FPlain.Width, FCombo.Width);
  FPlain.Height := Result;
  AssertEquals(AWhat + ': the field is where it is without AutoSize',
    BoundsText(FieldOf(FPlain)), BoundsText(FieldOf(FCombo)));
end;

procedure TAutoSizeComboTest.TestEveryComboInEveryStyle;
const
  All: array[0..11] of TControlClass = (TTyComboBox, TTyMRUComboBox, TTyComboBoxEx,
    TTyFontComboBox, TTyFontSizeComboBox, TTyCheckComboBox,
    TTyColorBox, TTyColorComboBox, TTyOfficeComboBox, TTyAdvancedComboBox, TTyFilterComboBox,
    TTyShellComboBox);
var
  i: Integer;
  st: TTyComboBoxStyle;
  rtl: Boolean;
  c, plain, pick: TTyComboBox;
  what: string;

  function Make(ATop: Integer; AStyle: TTyComboBoxStyle): TTyComboBox;
  begin
    Result := All[i].Create(FForm) as TTyComboBox;
    Result.Controller := FCtl;
    Result.Parent := FForm;
    Result.SetBounds(10, ATop, 160, 90);
    Result.Style := AStyle;
  end;

begin
  for i := 0 to High(All) do
    for st := Low(st) to High(st) do
      for rtl := False to True do
      begin
        NewForm;
        if rtl then FForm.BiDiMode := bdRightToLeft;
        c := Make(10, st);
        c.AutoSize := True;
        plain := Make(110, st);
        pick := Make(210, csDropDownList);
        pick.AutoSize := True;
        WriteStr(what, All[i].ClassName, ' ', st, ' right to left ', rtl);
        FForm.Show;
        Application.ProcessMessages;
        { with an edit box and without, the same height; a simple one has a list, too, and keeps its own }
        if c.Style = csSimple then AssertEquals(what, 90, c.Height)
        else AssertEquals(what, pick.Height, c.Height);
        plain.Height := c.Height;
        AssertEquals(what + ': the field', BoundsText(FieldOf(plain)), BoundsText(FieldOf(c)));
        if c.Style = csSimple then
          AssertEquals(what + ': the list', BoundsText(PartOf(plain, TTyListBox)), BoundsText(PartOf(c, TTyListBox)));
      end;
end;

procedure TAutoSizeComboTest.TestAComboFollowsItsStyle;
var
  first, h: Integer;

  procedure Grown(const AWhat: string);
  begin
    h := Fits(AWhat);
    AssertTrue(Format('%s: %d, %d at first', [AWhat, h, first]), h > first + 8);
  end;

  procedure Override_(const S: string);
  begin
    FCombo.StyleOverride := S;
    FList.StyleOverride := S;
    FPlain.StyleOverride := S;
  end;

  procedure FontSize(ASize: Integer);
  begin
    FCombo.Font.Size := ASize;
    FList.Font.Size := ASize;
    FPlain.Font.Size := ASize;
  end;

  procedure Direction(AMode: TBiDiMode);
  begin
    FCombo.BiDiMode := AMode;
    FList.BiDiMode := AMode;
    FPlain.BiDiMode := AMode;
  end;

begin
  Combos;
  first := Fits('shown');
  AssertTrue('not the 70 it had', first < 70);
  FCtl.StyleOverride := 'TyComboBox { ' + cBig + ' }';
  Grown('a theme with a larger font');
  Rescale(96, 144);
  Fits('that at 144');
  Rescale(144, 96);
  AssertEquals('and back at 96', h, Fits('back at 96'));
  FCtl.StyleOverride := '';
  AssertEquals('the theme it had', first, Fits('the theme it had'));
  Override_(cBig);
  Grown('its own StyleOverride');
  Override_('');
  AssertEquals('without it', first, Fits('without a StyleOverride'));
  Direction(bdRightToLeft);
  AssertEquals('right to left', first, Fits('right to left'));
  Direction(bdLeftToRight);
  AssertEquals('left to right', first, Fits('left to right'));
  FCtl.LoadThemeCss('TyComboBox { padding: 4px 8px; }');
  Fits('a theme without a font size');
  FontSize(30);
  Grown('its own font');
  FontSize(9);
  Fits('a small font again');
  Rescale(96, 144);
  h := Fits('at 144');
  AssertTrue('higher at 144', h > first);
  Rescale(144, 96);
  Fits('at 96');
end;

procedure TAutoSizeComboTest.TestAComboWhoseStyleChanges;
var
  first: Integer;
begin
  Combos;
  first := Fits('shown');
  FCombo.Style := csDropDownList;
  Application.ProcessMessages;
  AssertEquals('pick-only', first, FCombo.Height);
  FCombo.Style := csDropDown;
  AssertEquals('with the edit box again', first, Fits('with the edit box again'));
  FCombo.Style := csSimple;
  Application.ProcessMessages;
  FCombo.Height := 150;
  Application.ProcessMessages;
  AssertEquals('a simple one has the height it is given', 150, FCombo.Height);
  FPlain.Style := csSimple;
  FPlain.Height := 150;
  AssertEquals('and its list has the room', BoundsText(PartOf(FPlain, TTyListBox)), BoundsText(PartOf(FCombo, TTyListBox)));
  FPlain.Style := csDropDown;
  FCombo.Style := csDropDown;
  AssertEquals('and no longer', first, Fits('no longer simple'));
  FCombo.Style := csSimple;
  FCombo.Height := 150;
  FCombo.Style := csDropDownList;
  Application.ProcessMessages;
  AssertEquals('from simple to pick-only', first, FCombo.Height);
  FCombo.Style := csDropDown;
  FCombo.AutoSize := False;
  FCombo.Height := 60;
  Application.ProcessMessages;
  AssertEquals('without AutoSize the height it is given', 60, FCombo.Height);
  FCombo.AutoSize := True;
  AssertEquals('with it again', first, Fits('with it again'));
end;

procedure TAutoSizeComboTest.TestAComboInEveryContainer;
const
  Hosts: array[0..6] of TWinControlClass = (TTyPanel, TTyToolBar, TTyToolBarEx, TTyToolGroupPanel,
    TTyControlBar, TTyCoolBar, TTyRelativePanel);
var
  i, k, want: Integer;
  host: TWinControl;
  c: array[0..1] of TTyComboBox;
  what: string;

  procedure Check(const AWhat: string);
  begin
    Application.ProcessMessages;
    AssertEquals(what + ', ' + AWhat, c[1].Height, c[0].Height);
    AssertEquals(what + ', ' + AWhat + ': the height it asks for', want, c[0].Height);
    AssertTrue(what + ', ' + AWhat + ': its field is in it', (FieldOf(c[0]).Left > 0)
      and (FieldOf(c[0]).Top > 0));
  end;

begin
  Combos;
  want := Fits('on the form');
  for i := 0 to High(Hosts) do
  begin
    NewForm;
    host := Hosts[i].Create(FForm);
    host.Align := alTop;
    host.Height := 120;
    host.Parent := FForm;
    for k := 0 to 1 do
    begin
      c[k] := TTyComboBox.Create(FForm);
      c[k].Controller := FCtl;
      if k = 0 then c[k].Style := csDropDown;
      c[k].Parent := host;
      c[k].AutoSize := True;
    end;
    what := Hosts[i].ClassName;
    FForm.Show;
    Check('shown');
    FForm.Width := 250;
    Application.ProcessMessages;
    FForm.Width := 600;
    Check('narrow and wide again');
    Rescale(96, 144);
    Rescale(144, 96);
    Check('at 144 and back');
  end;
end;

initialization
  RegisterTest(TAutoSizeEffectTest);
  RegisterTest(TAutoSizeComboTest);
end.
