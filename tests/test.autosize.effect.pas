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
  Classes, SysUtils, Types, Controls, Graphics, Forms, ExtCtrls, LCLIntf, LCLType, fpcunit, testregistry,
  tyControls.Types, tyControls.Controller, tyControls.Base, tyControls.Edit,
  tyControls.NumericEdit, tyControls.SpinEdit, tyControls.ComboBox, tyControls.StatusBar,
  tyControls.ScrollBar, tyControls.Rating, tyControls.Memo, tyControls.TreeView,
  tyControls.Badge, tyControls.Tag, tyControls.Segmented, tyControls.Pagination,
  tyControls.Steps, tyControls.Breadcrumb, tyControls.TyLabel, tyControls.HtmlLabel,
  tyControls.DateTimePicker, tyControls.Empty, tyControls.RichEdit.Ruler, tyControls.Alert,
  tyControls.Calendar, tyControls.Cascader, tyControls.TreeSelect, tyControls.Divider,
  tyControls.HeaderControl, tyControls.LabeledEdit, tyControls.BuiltinThemes,
  tyControls.MRUComboBox, tyControls.ComboBoxEx, tyControls.FontComboBox,
  tyControls.FontSizeComboBox, tyControls.CheckComboBox, tyControls.ColorBox,
  tyControls.ColorComboBox, tyControls.OfficeComboBox, tyControls.AdvancedComboBox,
  tyControls.FilterComboBox, tyControls.ShellComboBox, tyControls.DB.Lists,
  tyControls.ToolBar, tyControls.ToolBarEx, tyControls.ToolGroupPanel, tyControls.ControlBar,
  tyControls.CoolBar, tyControls.Accordion, tyControls.PageScroller, tyControls.StackPanel,
  tyControls.FlowPanel, tyControls.RelativePanel, tyControls.Panel,
  tyControls.Form, test.dpi.support;

type
  TAutoSizeEffectTest = class(TTestCase)
  private
    FForm: TForm;
    function ThemePath(const AName: string): string;
    procedure Place(AControl: TControl; W, H: Integer);
    { LCL applies AutoSize once the form can lay out, which a headless form never does;
      TyTestSettle runs the same step: GetPreferredSize, then the bounds. }
    procedure Fit;
    { The preferred size LCL holds now, NOT invalidated first: what a re-fit would have
      to have refreshed. }
    function Held(AControl: TControl): Integer;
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
  end;

  TFitClass = class of TControl;
  TStyleChange = (scTheme, scOverride, scClass);

  { #764, #765: a control that is there already is as large as one that is made now, whatever
    changed the style: the theme, the control's own StyleOverride or its StyleClass. }
  TAutoSizeStyleTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    FHost: TPanel;   // has a window to sit in, so that LCL sizes what is on it
    function NewControl(AClass: TFitClass; const AOverride, AStyleClass: string): TControl;
    function SizeOf(AControl: TControl): string;
    { on its own: the interface it asks is let go before the control is freed }
    function KeyOf(AControl: TControl): string;
    function Fresh(AClass: TFitClass; const AOverride, AStyleClass: string): string;
    { every control in turn: changed, compared with a new one, and changed back }
    procedure Change(AWhat: TStyleChange);
    procedure ShrinkWhenWide(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheTheme;
    procedure TestItsOwnStyleOverride;
    procedure TestItsStyleClass;
    procedure TestAnOnResizeThatSetsAnotherStyle;
    procedure TestAllTheSizeOfAnHtmlLabelIsMadeOf;
    procedure TestOtherColoursOfAnHtmlLabelAreNotMeasured;
    procedure TestAWrappingHtmlLabelKeepsItsWidth;
    procedure TestAnHtmlLabelTooNarrowForACharacterGrows;
    procedure TestANewTextStillNarrowsAnHtmlLabel;
    procedure TestAFontStillNarrowsAnHtmlLabel;
    procedure TestAWidthOfItsOwnIsStillTheOneAnHtmlLabelWrapsAt;
  end;

  { #787: a combo box with an edit box, and a title bar, whose parts lie in them. LCL sizes a
    control only on a form that shows, so these forms do, off the screen. }
  TAutoSizePartsTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    FCombo, FList, FPlain: TTyComboBox;
    FBar: TTyTitleBar;
    procedure NewForm(AClass: TFormClass);
    procedure Rescale(AFrom, ATo: Integer);
    procedure Combos;
    { FCombo is as high as FList, which is pick-only, and its field is where the one of FPlain is,
      which has no AutoSize. The height, for the caller to look at. }
    function Fits(const AWhat: string): Integer;
    procedure Bar(AClass: TFormClass);
    { FBar has this height, and its buttons are where they belong. }
    procedure CheckBar(const AWhat: string; AHeight: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestEveryComboInEveryStyle;
    procedure TestAComboFollowsItsStyle;
    procedure TestAComboWhoseStyleChanges;
    procedure TestAComboInEveryContainer;
    procedure TestATitleBarHasTheHeightOfTheTheme;
    procedure TestATitleBarHasTheHeightTheFormPins;
    procedure TestATitleBarIsHigherForAControlOnIt;
    procedure TestATitleBarIsHigherForOneThatGoesByIt;
    procedure TestATitleBarIsHigherForALabelThatWraps;
    procedure TestASecondaryTitleBarIsAsHighAsThePrimary;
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

{ TAutoSizeStyleTest }

const
  cFits: array[0..21] of TFitClass = (TTyLabel, TTyHtmlLabel, TTyDateTimePicker, TTyEmpty,
    TTyRichEditRuler, TTyBadge, TTyAlert, TTyComboBox, TTyStatusBar, TTyEdit, TTySpinEdit,
    TTyTag, TTyPagination, TTySteps, TTyBreadcrumb, TTyCascader, TTyTreeSelect, TTyDivider,
    TTyLabeledEdit, TTyCalendar, TTySegmented, TTyHeaderControl);
  { the last three take their size from the rules of their parts, and not from the one of their
    own key: only a StyleOverride reaches it }
  cByPart = 3;
  cStyle = 'font-size: 26px; padding: 11px 15px;';

type
  TFitAccess = class(TControl);
  TCountedHtml = class(TTyHtmlLabel)
  protected
    procedure CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
      WithThemeSpace: Boolean); override;
  public
    Measured: Integer;
  end;

procedure TCountedHtml.CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
  WithThemeSpace: Boolean);
begin
  Inc(Measured);
  inherited CalculatePreferredSize(PreferredWidth, PreferredHeight, WithThemeSpace);
end;

procedure TAutoSizeStyleTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(TyBuiltinThemeCss('system'));
  FCtl.Mode := 'light';
  FForm := TForm.CreateNew(nil);
  FHost := TPanel.Create(nil);
  FHost.ParentWindow := FForm.Handle;
  FHost.SetBounds(0, 0, 900, 700);
end;

procedure TAutoSizeStyleTest.TearDown;
begin
  FHost.Free;
  FForm.Free;
  FCtl.Free;
end;

function TAutoSizeStyleTest.SizeOf(AControl: TControl): string;
begin
  Result := Format('%d x %d', [AControl.Width, AControl.Height]);
end;

function TAutoSizeStyleTest.KeyOf(AControl: TControl): string;
begin
  Result := (AControl as ITyStyleable).GetStyleTypeKey;
end;

function TAutoSizeStyleTest.NewControl(AClass: TFitClass; const AOverride,
  AStyleClass: string): TControl;
begin
  Result := AClass.Create(FHost);
  if Result is TTyGraphicControl then
  begin
    TTyGraphicControl(Result).Controller := FCtl;
    TTyGraphicControl(Result).StyleOverride := AOverride;
    TTyGraphicControl(Result).StyleClass := AStyleClass;
  end
  else
  begin
    TTyCustomControl(Result).Controller := FCtl;
    TTyCustomControl(Result).StyleOverride := AOverride;
    TTyCustomControl(Result).StyleClass := AStyleClass;
  end;
  TFitAccess(Result).Caption := 'Caption';
  if Result is TTyHtmlLabel then
  begin
    TTyHtmlLabel(Result).WordWrap := False;
    TTyHtmlLabel(Result).Html := 'Some <b>text</b>';
  end
  else if Result is TTyEmpty then TTyEmpty(Result).Description := 'Nothing here'
  else if Result is TTyAlert then TTyAlert(Result).Message := 'A message'
  else if Result is TTyBadge then TTyBadge(Result).Value := 5
  else if Result is TTySegmented then TTySegmented(Result).Items.CommaText := 'One,Two'
  else if Result is TTyPagination then TTyPagination(Result).PageCount := 5
  else if Result is TTySteps then TTySteps(Result).Items.CommaText := 'Cart,Pay'
  else if Result is TTyBreadcrumb then TTyBreadcrumb(Result).Items.CommaText := 'Home,Docs';
  Result.Align := alNone;
  Result.Parent := FHost;
  TFitAccess(Result).AutoSize := True;
end;

function TAutoSizeStyleTest.Fresh(AClass: TFitClass; const AOverride, AStyleClass: string): string;
var
  c: TControl;
begin
  c := NewControl(AClass, AOverride, AStyleClass);
  try
    Result := SizeOf(c);
  finally
    c.Free;
  end;
end;

procedure TAutoSizeStyleTest.Change(AWhat: TStyleChange);
var
  i: Integer;
  c: TControl;
  was, got, wants, bad: string;

  procedure Put(AOn: Boolean);
  begin
    if AWhat = scTheme then
    begin
      if AOn then FCtl.StyleOverride := KeyOf(c) + ' { ' + cStyle + ' }'
      else FCtl.StyleOverride := '';
    end
    else if c is TTyGraphicControl then
    begin
      if AWhat = scOverride then
        TTyGraphicControl(c).StyleOverride := BoolToStr(AOn, cStyle, '')
      else
        TTyGraphicControl(c).StyleClass := BoolToStr(AOn, 'big', '');
    end
    else if AWhat = scOverride then
      TTyCustomControl(c).StyleOverride := BoolToStr(AOn, cStyle, '')
    else
      TTyCustomControl(c).StyleClass := BoolToStr(AOn, 'big', '');
  end;

  procedure Check(const AStep, AGot, AWants: string);
  begin
    if AGot <> AWants then
      bad := bad + Format('%s%s: %s and not %s; ', [c.ClassName, AStep, AGot, AWants]);
  end;

begin
  bad := '';
  for i := 0 to High(cFits) do
  begin
    if (AWhat <> scOverride) and (i > High(cFits) - cByPart) then Break;
    c := NewControl(cFits[i], '', '');
    if AWhat = scClass then FCtl.StyleOverride := KeyOf(c) + '.big { ' + cStyle + ' }';
    was := SizeOf(c);
    Put(True);
    got := SizeOf(c);   // before a new one makes LCL lay the parent out once more
    case AWhat of
      scTheme:    wants := Fresh(cFits[i], '', '');
      scOverride: wants := Fresh(cFits[i], cStyle, '');
      scClass:    wants := Fresh(cFits[i], '', 'big');
    end;
    AssertTrue(cFits[i].ClassName + ': setup, another size', wants <> was);
    Check('', got, wants);
    Put(False);
    Check(', and back', SizeOf(c), was);
    c.Free;
    FCtl.StyleOverride := '';
  end;
  AssertEquals('as large as one made now', '', bad);
end;

procedure TAutoSizeStyleTest.TestTheTheme;
begin
  Change(scTheme);
end;

procedure TAutoSizeStyleTest.TestItsOwnStyleOverride;
begin
  Change(scOverride);
end;

procedure TAutoSizeStyleTest.TestItsStyleClass;
begin
  Change(scClass);
end;

procedure TAutoSizeStyleTest.ShrinkWhenWide(Sender: TObject);
begin
  if TControl(Sender).Width > 150 then
    TTyHtmlLabel(Sender).StyleOverride := 'font-size: 9px;';
end;

procedure TAutoSizeStyleTest.TestAnOnResizeThatSetsAnotherStyle;
var
  h: TTyHtmlLabel;
begin
  h := TTyHtmlLabel(NewControl(TTyHtmlLabel, '', ''));
  AssertTrue('setup: narrow', h.Width < 150);
  h.OnResize := @ShrinkWhenWide;
  h.StyleOverride := cStyle;
  AssertEquals('setup: the handler set its own', 'font-size: 9px;', h.StyleOverride);
  AssertEquals('fitted to the last', Fresh(TTyHtmlLabel, 'font-size: 9px;', ''), SizeOf(h));
end;

procedure TAutoSizeStyleTest.TestAllTheSizeOfAnHtmlLabelIsMadeOf;
const
  cBase = 'font-size: 12px; padding: 2px 3px 4px 5px;';
  cOther: array[0..4] of string = ('font-size: 26px; padding: 2px 3px 4px 5px;',
    'font-size: 12px; padding: 22px 3px 4px 5px;', 'font-size: 12px; padding: 2px 23px 4px 5px;',
    'font-size: 12px; padding: 2px 3px 24px 5px;', 'font-size: 12px; padding: 2px 3px 4px 25px;');
  cRule = 'TyHtmlLabel { %s }';
var
  h: TTyHtmlLabel;
  i: Integer;
  was, got: string;
begin
  FCtl.StyleOverride := Format(cRule, [cBase]);
  h := TTyHtmlLabel(NewControl(TTyHtmlLabel, '', ''));
  was := SizeOf(h);
  for i := 0 to High(cOther) do
  begin
    FCtl.StyleOverride := Format(cRule, [cOther[i]]);
    got := SizeOf(h);
    AssertTrue(cOther[i] + ': setup, another size', Fresh(TTyHtmlLabel, '', '') <> was);
    AssertEquals(cOther[i], Fresh(TTyHtmlLabel, '', ''), got);
    FCtl.StyleOverride := Format(cRule, [cBase]);
    AssertEquals(cOther[i] + ', and back', was, SizeOf(h));
  end;
end;

procedure TAutoSizeStyleTest.TestOtherColoursOfAnHtmlLabelAreNotMeasured;
var
  h: TCountedHtml;
begin
  h := TCountedHtml(NewControl(TCountedHtml, '', ''));
  h.Measured := 0;
  FCtl.Mode := 'dark';
  AssertEquals('dark', 0, h.Measured);
  FCtl.SetAccent('#D04000');
  AssertEquals('an accent', 0, h.Measured);
  FCtl.StyleOverride := 'TyHtmlLabel { color: #FF0000; }';
  AssertEquals('a rule with a colour', 0, h.Measured);
  FCtl.StyleOverride := 'TyHtmlLabel { font-weight: 700; }';
  AssertTrue('a weight', h.Measured > 0);
  h.Measured := 0;
  FCtl.StyleOverride := 'TyHtmlLabel { font-weight: 700; font-family: "Courier New"; }';
  AssertTrue('a family', h.Measured > 0);
end;

{ See TLabelFitTest.TestAWrappingLabelKeepsItsWidth. }
procedure TAutoSizeStyleTest.TestAWrappingHtmlLabelKeepsItsWidth;
var
  h: TTyHtmlLabel;
  was: string;
  i, w, start, narrower: Integer;

  function Make(const AOverride: string; AWidth: Integer): TTyHtmlLabel;
  begin
    Result := TTyHtmlLabel(NewControl(TTyHtmlLabel, AOverride, ''));
    Result.Html := 'The <b>quick</b> brown fox jumps over the lazy dog';
    Result.WordWrap := True;
    Result.Width := AWidth;
  end;

begin
  narrower := 0;
  for start := 15 to 24 do   // at some of them the widest line does not fill the label
  begin
    h := Make('', 10 * start);
    was := SizeOf(h);
    w := h.Width;
    for i := 1 to 2 do
    begin
      FCtl.StyleOverride := 'TyHtmlLabel { ' + cStyle + ' }';
      AssertEquals('the width stays', w, h.Width);
      AssertTrue(Format('higher (%d, was %s)', [h.Height, was]), h.Height > 100);
      FHost.AdjustSize;
      h.Visible := False;
      h.Visible := True;
      AssertEquals('hidden and shown', w, h.Width);
      FCtl.StyleOverride := '';
      AssertEquals('and back', was, SizeOf(h));
    end;
    h.Free;
    h := Make(cStyle, w);
    if h.Width < w then Inc(narrower);
    h.Free;
  end;
  AssertTrue('setup: narrower fitted to its widest line', narrower > 0);
end;

procedure TAutoSizeStyleTest.TestAnHtmlLabelTooNarrowForACharacterGrows;
var
  h: TTyHtmlLabel;
begin
  h := TTyHtmlLabel(NewControl(TTyHtmlLabel, '', ''));
  h.WordWrap := True;
  h.Width := 24;
  AssertTrue('setup: no wider than the padding of the style to come', h.Width <= 30);
  FCtl.StyleOverride := 'TyHtmlLabel { ' + cStyle + ' }';
  AssertTrue(Format('room for the padding and a character (%d)', [h.Width]), h.Width > 34);
end;

procedure TAutoSizeStyleTest.TestANewTextStillNarrowsAnHtmlLabel;
var
  h: TTyHtmlLabel;
  one: Integer;

  procedure Make;
  begin
    h := TTyHtmlLabel(NewControl(TTyHtmlLabel, '', ''));
    h.Html := 'The <b>quick</b> brown fox jumps over the lazy dog';
    h.WordWrap := True;
    h.Width := 150;
  end;

begin
  Make;
  h.Html := 'short';
  one := h.Width;
  h.Free;
  Make;
  FCtl.StyleOverride := 'TyHtmlLabel { ' + cStyle + ' }';
  FCtl.StyleOverride := '';
  AssertTrue('setup: wider than the text to come', h.Width > one + 20);
  h.Html := 'short';
  AssertEquals('as wide as its text', one, h.Width);
end;

procedure TAutoSizeStyleTest.TestAFontStillNarrowsAnHtmlLabel;
const
  cPlain = 'TyHtmlLabel { color: #111111; }';   // the label's own font counts
var
  h: TTyHtmlLabel;
  one: Integer;

  procedure Make;
  begin
    h := TTyHtmlLabel(NewControl(TTyHtmlLabel, '', ''));
    h.WordWrap := True;
    h.Html := 'Abcdefghi abcdefghi abcdefghi';
    h.Width := 200;
  end;

begin
  FCtl.LoadThemeCss(cPlain);
  Make;
  h.Font.Size := 24;
  one := h.Width;
  h.Free;
  Make;
  AssertTrue('setup: another widest line', h.Width <> one);
  FCtl.LoadThemeCss('TyHtmlLabel { color: #111111; padding: 9px; }');
  FCtl.LoadThemeCss(cPlain);
  h.Font.Size := 24;
  AssertEquals('as wide as its widest line', one, h.Width);
end;

procedure TAutoSizeStyleTest.TestAWidthOfItsOwnIsStillTheOneAnHtmlLabelWrapsAt;
var
  plain, h: TTyHtmlLabel;
  i, narrowed: Integer;

  function Make: TTyHtmlLabel;
  begin
    Result := TTyHtmlLabel(NewControl(TTyHtmlLabel, '', ''));
    Result.Html := 'The <b>quick</b> brown fox jumps over the lazy dog';
    Result.WordWrap := True;
    Result.Width := 220;
  end;

begin
  h := Make;
  FCtl.StyleOverride := 'TyHtmlLabel { ' + cStyle + ' }';
  FCtl.StyleOverride := '';
  plain := Make;
  narrowed := 0;
  for i := 0 to 9 do
  begin
    plain.Width := 100 + 7 * i;
    h.Width := 100 + 7 * i;
    AssertEquals(Format('told %d', [100 + 7 * i]), SizeOf(plain), SizeOf(h));
    if h.Width < 100 + 7 * i then Inc(narrowed);
  end;
  AssertTrue('setup: narrowed to its widest line', narrowed > 0);
end;

{ TAutoSizePartsTest }

const
  cBig = 'font-size: 30px; padding: 12px 14px;';

type
  TPartAccess = class(TTyCustomComboBox);

procedure TAutoSizePartsTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(TyBuiltinThemeCss('system'));
  FCtl.Mode := 'light';
  FForm := nil;
end;

procedure TAutoSizePartsTest.TearDown;
begin
  FreeAndNil(FForm);
  FCtl.Free;
end;

procedure TAutoSizePartsTest.NewForm(AClass: TFormClass);
begin
  FreeAndNil(FForm);
  FForm := AClass.CreateNew(nil);
  FForm.Position := poDesigned;
  FForm.SetBounds(20000, 100, 600, 400);
  FForm.Font.PixelsPerInch := 96;
end;

procedure TAutoSizePartsTest.Rescale(AFrom, ATo: Integer);
begin
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, FForm.Width, MulDiv(FForm.Width, ATo, AFrom));
  Application.ProcessMessages;
end;

function FieldOf(ACombo: TTyCustomComboBox): TControl;
var
  i: Integer;
begin
  for i := 0 to ACombo.ControlCount - 1 do
    if ACombo.Controls[i].Visible and (ACombo.Controls[i] is TTyEdit) then Exit(ACombo.Controls[i]);
  Result := nil;
end;

function BoundsText(AControl: TControl): string;
begin
  if AControl = nil then Exit('none');
  Result := Format('%d,%d %d x %d', [AControl.Left, AControl.Top, AControl.Width, AControl.Height]);
end;

procedure TAutoSizePartsTest.Combos;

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
  NewForm(TForm);
  FCombo := Make(10, csDropDown, True);
  FList := Make(110, csDropDownList, True);
  FPlain := Make(210, csDropDown, False);
  FForm.Show;
  Application.ProcessMessages;
end;

function TAutoSizePartsTest.Fits(const AWhat: string): Integer;
begin
  Application.ProcessMessages;
  Result := FCombo.Height;
  AssertEquals(AWhat + ': the height a pick-only one asks for', FList.Height, Result);
  AssertEquals(AWhat + ': its width stays', FPlain.Width, FCombo.Width);
  FPlain.Height := Result;
  AssertEquals(AWhat + ': the field is where it is without AutoSize',
    BoundsText(FieldOf(FPlain)), BoundsText(FieldOf(FCombo)));
end;

procedure TAutoSizePartsTest.TestEveryComboInEveryStyle;
const
  All: array[0..13] of TControlClass = (TTyComboBox, TTyMRUComboBox, TTyComboBoxEx,
    TTyFontComboBox, TTyFontSizeComboBox, TTyDBComboBox, TTyDBLookupComboBox, TTyCheckComboBox,
    TTyColorBox, TTyColorComboBox, TTyOfficeComboBox, TTyAdvancedComboBox, TTyFilterComboBox,
    TTyShellComboBox);
var
  i, h: Integer;
  st: TTyComboBoxStyle;
  rtl: Boolean;
  c, plain: TPartAccess;
  what: string;

  function Make(ATop: Integer): TPartAccess;
  begin
    Result := TPartAccess(All[i].Create(FForm));
    Result.Controller := FCtl;
    Result.Parent := FForm;
    Result.SetBounds(10, ATop, 160, 90);
    Result.Style := st;
  end;

begin
  for i := 0 to High(All) do
    for st := Low(st) to High(st) do
      for rtl := False to True do
      begin
        NewForm(TForm);
        if rtl then FForm.BiDiMode := bdRightToLeft;
        c := Make(10);
        c.AutoSize := True;
        plain := Make(150);
        WriteStr(what, All[i].ClassName, ' ', st, ' right to left ', rtl);
        FForm.Show;
        Application.ProcessMessages;
        { with an edit box and without, the same height; a simple one has a list, too, and keeps its own }
        h := TyFieldPreferredHeight(c.CurrentStyle, c.ResolveFontSize(c.CurrentStyle), 96);
        if c.Style = csSimple then h := 90;
        AssertEquals(what, h, c.Height);
        plain.Height := c.Height;
        AssertEquals(what + ': the field', BoundsText(FieldOf(plain)), BoundsText(FieldOf(c)));
        if c.Style = csSimple then
          AssertEquals(what + ': the list', BoundsText(plain.PopupList), BoundsText(c.PopupList));
      end;
end;

procedure TAutoSizePartsTest.TestAComboFollowsItsStyle;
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

procedure TAutoSizePartsTest.TestAComboWhoseStyleChanges;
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
  AssertEquals('and its list has the room', BoundsText(FPlain.PopupList), BoundsText(FCombo.PopupList));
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

procedure TAutoSizePartsTest.TestAComboInEveryContainer;
const
  Hosts: array[0..10] of TWinControlClass = (TTyPanel, TTyToolBar, TTyToolBarEx, TTyToolGroupPanel,
    TTyControlBar, TTyCoolBar, TTyAccordion, TTyPageScroller, TTyStackPanel, TTyFlowPanel,
    TTyRelativePanel);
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
    NewForm(TForm);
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

procedure TAutoSizePartsTest.Bar(AClass: TFormClass);
begin
  NewForm(AClass);
  FBar := TTyTitleBar.Create(FForm);
  FBar.Controller := FCtl;
  FBar.Parent := FForm;
  if FForm is TTyForm then
  begin
    TTyForm(FForm).Controller := FCtl;
    TTyForm(FForm).TitleBar := FBar;
  end;
  FBar.AutoSize := True;
end;

procedure TAutoSizePartsTest.CheckBar(const AWhat: string; AHeight: Integer);
var
  lay: TTyCaptionLayout;
begin
  Application.ProcessMessages;
  AssertEquals(AWhat, AHeight, FBar.Height);
  AssertEquals(AWhat + ': as wide as the form', FForm.ClientWidth, FBar.Width);
  lay := FBar.CaptionLayout;
  AssertTrue(AWhat + ': the close button', EqualRect(lay.CloseBtn, FBar.CloseButton.BoundsRect));
  AssertTrue(AWhat + ': the minimize button', EqualRect(lay.MinBtn, FBar.MinButton.BoundsRect));
end;

procedure TAutoSizePartsTest.TestATitleBarHasTheHeightOfTheTheme;
var
  own: Boolean;
  h: Integer;
begin
  for own := False to True do
  begin
    FCtl.StyleOverride := '';
    FCtl.Density := tdClassic;
    if own then Bar(TTyForm) else Bar(TForm);
    FForm.Show;
    CheckBar('shown', TyTitleBarHeightFor(FCtl));
    FForm.Width := 450;
    CheckBar('a narrower form', TyTitleBarHeightFor(FCtl));
    FBar.BiDiMode := bdRightToLeft;
    CheckBar('right to left', TyTitleBarHeightFor(FCtl));
    FBar.BiDiMode := bdLeftToRight;
    FBar.ShowMinimize := False;
    FBar.ShowMaximize := False;
    FBar.ShowClose := False;
    Application.ProcessMessages;
    AssertEquals('without buttons', TyTitleBarHeightFor(FCtl), FBar.Height);
    FBar.ShowMinimize := True;
    FBar.ShowMaximize := True;
    FBar.ShowClose := True;
    CheckBar('with buttons', TyTitleBarHeightFor(FCtl));
    { insets around the buttons: they are lower than the bar }
    FCtl.StyleOverride := ':root { --caption-button-margin: 5px; }';
    CheckBar('buttons with a margin', TyTitleBarHeightFor(FCtl));
    FCtl.Density := tdModern;
    FCtl.StyleOverride := ':root { --titlebar-height: 47px; }';
    AssertEquals('setup', 47, TyTitleBarHeightFor(FCtl));
    CheckBar('a higher one', 47);
    { nothing but the height }
    FCtl.StyleOverride := ':root { --titlebar-height: 60px; }';
    CheckBar('higher still', 60);
    FCtl.StyleOverride := ':root { --titlebar-height: 47px; }';
    CheckBar('and lower', 47);
    Rescale(96, 144);
    CheckBar('that at 144', MulDiv(47, 144, 96));
    Rescale(144, 96);
    CheckBar('and back at 96', 47);
    h := FForm.Height;
    FBar.AutoSize := False;
    FBar.AutoSize := True;
    CheckBar('off and on', 47);
    AssertEquals('the form keeps its height', h, FForm.Height);
  end;
end;

procedure TAutoSizePartsTest.TestATitleBarHasTheHeightTheFormPins;
begin
  Bar(TTyForm);
  TTyForm(FForm).TitleHeight := 50;
  FForm.Show;
  CheckBar('pinned before it shows', 50);
  TTyForm(FForm).TitleHeight := 41;
  CheckBar('another', 41);
  Rescale(96, 144);
  CheckBar('at 144', MulDiv(41, 144, 96));
  Rescale(144, 96);
  CheckBar('at 96', 41);
  TTyForm(FForm).TitleHeight := 0;
  CheckBar('the theme''s again', TyTitleBarHeightFor(FCtl));
end;

procedure TAutoSizePartsTest.TestATitleBarIsHigherForAControlOnIt;
var
  p, side: TTyPanel;
  h: Integer;
begin
  Bar(TTyForm);
  h := TyTitleBarHeightFor(FCtl);
  side := TTyPanel.Create(FForm);
  side.SetBounds(0, 0, 40, 90);
  side.Align := alLeft;
  side.Parent := FBar;
  p := TTyPanel.Create(FForm);
  p.SetBounds(120, 3, 60, 20);
  p.Parent := FBar;
  FForm.Show;
  CheckBar('they have room', h);
  AssertEquals('it is where the form has it', '120,3 60 x 20', BoundsText(p));
  AssertEquals('one that is aligned has the height of the bar', h, side.Height);
  p.Height := 57;
  CheckBar('a higher one', 60);
  AssertEquals('and where it was', '120,3 60 x 57', BoundsText(p));
  Rescale(96, 144);
  CheckBar('at 144', 90);
  Rescale(144, 96);
  CheckBar('at 96', 60);
  p.Anchors := [akLeft, akTop, akBottom];
  CheckBar('one that goes by the height of the bar', h);
  p.Anchors := [akLeft, akTop];
  p.Height := 57;
  CheckBar('it does not any more', 60);
  p.AnchorSide[akTop].Side := asrCenter;
  p.AnchorSide[akTop].Control := FBar;
  CheckBar('one in the middle of the bar', 57);
  p.AnchorSide[akTop].Control := nil;
  p.Top := 3;
  CheckBar('and no longer', 60);
  p.Visible := False;
  CheckBar('hidden', h);
end;

{ What such a control needs, and not how high the bar is: it goes up and down again with it. }
procedure TAutoSizePartsTest.TestATitleBarIsHigherForOneThatGoesByIt;
const
  Aligns: array[0..4] of TAlign = (alTop, alBottom, alLeft, alRight, alClient);
  Kinds: array[0..1] of TFitClass = (TTyLabel, TTyEdit);
var
  p: TTyPanel;
  l, twin: TControl;
  h, i, k, large: Integer;
  what: string;

  function Make(AParent: TWinControl): TControl;
  begin
    Result := Kinds[k].Create(FForm);
    if Result is TTyLabel then TTyLabel(Result).Controller := FCtl
    else TTyEdit(Result).Controller := FCtl;
    TFitAccess(Result).Caption := 'Large';
    TFitAccess(Result).Font.Size := 40;
    Result.AutoSize := True;
    Result.Parent := AParent;
  end;

begin
  for k := 0 to High(Kinds) do
    for i := 0 to High(Aligns) do
    begin
      WriteStr(what, Kinds[k].ClassName, ' ', Aligns[i]);
      Bar(TForm);
      h := TyTitleBarHeightFor(FCtl);
      twin := Make(FForm);   // as high as it wants to be
      twin.Top := 200;
      l := Make(FBar);
      l.Align := Aligns[i];
      FForm.Show;
      Application.ProcessMessages;
      large := twin.Height;
      AssertTrue(what + ': setup: higher than the bar', large > h + 10);
      CheckBar(what + ': a large one', large);
      AssertEquals(what + ': and it is not cut', large, l.Height);
      TFitAccess(l).Font.Size := 8;
      CheckBar(what + ': a small one', h);
      TFitAccess(l).Font.Size := 40;
      l.BorderSpacing.Around := 2;
      l.BorderSpacing.Top := 1;
      l.BorderSpacing.Bottom := 4;
      CheckBar(what + ': a large one with room around it', large + 9);
      Rescale(96, 144);
      AssertTrue(what + ': higher at 144', FBar.Height > large + 20);
      Rescale(144, 96);
      CheckBar(what + ': at 96', large + 9);
      l.Free;
      CheckBar(what + ': gone', h);
      p := TTyPanel.Create(FForm);
      p.SetBounds(60, 4, 64, 20);
      p.Constraints.MinHeight := 50;
      p.Align := Aligns[i];
      p.Parent := FBar;
      CheckBar(what + ': a panel that must be 50 high', 50);
      p.Constraints.MinHeight := 0;
      p.Height := 20;
      CheckBar(what + ': and no longer', h);
    end;
  p.Align := alNone;
  p.Anchors := [akLeft, akBottom];
  p.Height := 50;
  CheckBar('at the bottom of the bar', 50);
  p.Height := 20;
  CheckBar('lower', h);
end;

{ How high it is goes by the width it has. }
procedure TAutoSizePartsTest.TestATitleBarIsHigherForALabelThatWraps;
var
  l: TTyLabel;
  h, wide, i: Integer;
begin
  for i := 0 to 1 do
  begin
    Bar(TForm);
    h := TyTitleBarHeightFor(FCtl);
    l := TTyLabel.Create(FForm);
    l.Controller := FCtl;
    l.WordWrap := True;
    l.AutoSize := True;
    l.Caption := 'There is much more to be read here than fits on one line of the bar';
    if i = 0 then l.Align := alClient else l.Align := alTop;
    l.Parent := FBar;
    FForm.Show;
    CheckBar('on one line', h);
    FForm.Width := 220;
    Application.ProcessMessages;
    wide := FBar.Height;
    AssertTrue(Format('on more lines: %d', [wide]), wide > h);
    CheckBar('and all of it is seen', l.Top + l.Height);
    FForm.Width := 600;
    CheckBar('on one line again', h);
    FForm.Width := 220;
    CheckBar('and on more', wide);
  end;
end;

procedure TAutoSizePartsTest.TestASecondaryTitleBarIsAsHighAsThePrimary;
var
  p, b: TTyPanel;
  other: TTyTitleBar;
begin
  Bar(TTyForm);
  p := TTyPanel.Create(FForm);
  p.Align := alClient;
  p.Parent := FForm;
  other := TTyTitleBar.Create(FForm);
  other.Parent := p;
  other.AutoSize := True;
  b := TTyPanel.Create(FForm);
  b.SetBounds(60, 4, 64, 60);
  b.Parent := other;
  AssertTrue('setup', other.Secondary);
  FForm.Show;
  CheckBar('shown', TyTitleBarHeightFor(FCtl));
  AssertEquals('as high', FBar.Height, other.Height);
  TTyForm(FForm).TitleHeight := 50;
  CheckBar('pinned', 50);
  AssertEquals('it follows', 50, other.Height);
  Rescale(96, 144);
  AssertEquals('at 144', 75, other.Height);
  Rescale(144, 96);
  AssertEquals('at 96', 50, other.Height);
end;

initialization
  RegisterTest(TAutoSizeEffectTest);
  RegisterTest(TAutoSizeStyleTest);
  RegisterTest(TAutoSizePartsTest);
end.
