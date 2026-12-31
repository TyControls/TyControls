unit test.ribbon.design;
{$mode objfpc}{$H+}

{ #817: in the designer every page of a ribbon has its tab, a contextual one too. The running
  form shows only the tabs of the contexts that are active, and none is when it opens. }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, LResources, LCLType, LMessages, fpcunit, testregistry,
  tyControls.Panel, tyControls.PageControl, tyControls.Ribbon,
  test.page.bounds;

type
  TRibbonDesignTest = class(TPageBoundsCase)
  private
    FForm: TPageBoundsForm;
    { Home, Pictures (contextual), View, Help on FForm. }
    function NewRibbon(ADesign: Boolean): TTyRibbon;
    function RibbonOf(AForm: TForm): TTyRibbon;
    procedure ClickTab(ARibbon: TTyRibbon; AIndex: Integer);
    { The caption of the page shown when AText is opened: in the designer, or by the program. }
    function ShownWhenOpened(const AText: string; ADesign: Boolean): string;
    function InheritedFile(AForm: TForm): string;
    function InheritedStartsOn(const ABase, AOwn: string): string;
    function InheritedDesignedOn(const ABase, AOwn: string): string;
    procedure Refuse(Sender: TObject; ANewIndex: Integer; var AllowChange: Boolean);
  protected
    procedure TearDown; override;
  published
    procedure TestEveryPageHasItsTabInTheDesigner;
    procedure TestSettingContextKeepsThePageShown;
    procedure TestAClickOnTheTabShowsThePage;
    procedure TestShowOnAPageShowsIt;
    procedure TestShowOnAPageWithoutATabShowsNothing;
    procedure TestShowIsRefusedByOnChanging;
    procedure TestShowOnAGroupBringsItsRibbonForward;
    procedure TestTheRunningFormStartsOnThePageOfTheDesigner;
    procedure TestAFormFromBeforeOpensOnItsPage;
    procedure TestAnInheritedFormStartsOnItsOwnPage;
    procedure TestAnInheritedFormTakesTheContextAway;
    procedure TestTheNumberInTheFileIsThatOfATab;
    procedure TestTheFormFileOfARibbonWithoutContextsIsAsBefore;
  end;

implementation

const
  CPages: array[0..3] of string = ('Home', 'Pictures', 'View', 'Help');
  { the page the program starts with, by the one the designer was left on }
  CStartPages: array[0..3] of string = ('Home', 'View', 'View', 'Help');

function TRibbonDesignTest.NewRibbon(ADesign: Boolean): TTyRibbon;
var
  i: Integer;
begin
  FreeAndNil(FForm);
  FForm := NewForm(ADesign);
  Result := TTyRibbon.Create(FForm);
  Result.Name := 'Ribbon';
  Result.Parent := FForm;
  for i := 0 to High(CPages) do
    Result.AddPage(CPages[i]).Name := 'Page' + CPages[i];
  Result.Pages[1].Context := 'pic';
  FForm.Show;
  Application.ProcessMessages;
end;

function TRibbonDesignTest.RibbonOf(AForm: TForm): TTyRibbon;
begin
  Result := AForm.FindComponent('Ribbon') as TTyRibbon;
end;

procedure TRibbonDesignTest.TearDown;
begin
  FreeAndNil(FForm);
end;

{ As the designer does it: it asks the control, and hands it the message when it says yes. }
procedure TRibbonDesignTest.ClickTab(ARibbon: TTyRibbon; AIndex: Integer);
var
  r: TRect;
  pt: PtrInt;
begin
  r := ARibbon.TabRect(AIndex);
  pt := PtrInt((((r.Top + r.Bottom) div 2) shl 16) or (((r.Left + r.Right) div 2) and $FFFF));
  AssertEquals('the tab takes the click', 1, ARibbon.Perform(CM_DESIGNHITTEST, MK_LBUTTON, pt));
  ARibbon.Perform(LM_LBUTTONDOWN, MK_LBUTTON, pt);
  ARibbon.Perform(LM_LBUTTONUP, 0, pt);
end;

function TRibbonDesignTest.ShownWhenOpened(const AText: string; ADesign: Boolean): string;
var
  f: TPageBoundsForm;
  i: Integer;
begin
  Result := '';
  f := OpenForm(AText, ADesign);
  try
    for i := 0 to RibbonOf(f).PageCount - 1 do
      if RibbonOf(f).Pages[i].Visible then
        Result := Result + RibbonOf(f).Pages[i].Caption;
    AssertEquals('the shown page is the active one', RibbonOf(f).ActivePage.Caption, Result);
  finally
    f.Free;
  end;
end;

procedure TRibbonDesignTest.TestEveryPageHasItsTabInTheDesigner;
var
  r: TTyRibbon;
  text: string;
  f: TPageBoundsForm;
begin
  r := NewRibbon(True);
  AssertEquals('tabs in the designer', 4, r.TabCount);
  AssertEquals('Pictures', r.TabCaption(1));
  text := FormText(FForm);
  f := OpenForm(text, True);
  try
    AssertEquals('opened again in the designer', 4, RibbonOf(f).TabCount);
  finally
    f.Free;
  end;
  f := OpenForm(text);
  try
    AssertEquals('running', 3, RibbonOf(f).TabCount);
    AssertEquals('running', 'View', RibbonOf(f).TabCaption(1));
    RibbonOf(f).ShowContext('pic');
    AssertEquals('running, with the context', 4, RibbonOf(f).TabCount);
  finally
    f.Free;
  end;
end;

procedure TRibbonDesignTest.TestSettingContextKeepsThePageShown;
var
  r: TTyRibbon;
begin
  r := NewRibbon(True);
  r.ActivePage := r.Pages[2];
  AssertTrue('precondition: View is shown', r.Pages[2].Visible);
  r.Pages[2].Context := 'other';
  AssertTrue('still shown with a context of its own', r.Pages[2].Visible);
  AssertSame('and active', r.Pages[2], r.ActivePage);
end;

procedure TRibbonDesignTest.TestAClickOnTheTabShowsThePage;
var
  r: TTyRibbon;
  p: TTyPanel;
  f: TPageBoundsForm;
begin
  r := NewRibbon(True);
  AssertFalse('precondition: Pictures is not shown', r.Pages[1].Visible);
  ClickTab(r, 1);
  AssertTrue('Pictures is shown', r.Pages[1].Visible);
  AssertFalse('the designer sees it', csNoDesignVisible in r.Pages[1].ControlStyle);
  AssertFalse('Home is not', r.Pages[0].Visible);
  { so something can be put on it }
  p := TTyPanel.Create(FForm);
  p.Name := 'Tool';
  p.Parent := r.ActivePage;
  f := OpenForm(FormText(FForm));
  try
    AssertSame('it is on that page in the program', RibbonOf(f).Pages[1],
      (f.FindComponent('Tool') as TControl).Parent);
  finally
    f.Free;
  end;
end;

{ What Sheet.Show does on a page control. }
procedure TRibbonDesignTest.TestShowOnAPageShowsIt;
var
  r: TTyRibbon;
  design: Boolean;
begin
  for design := False to True do
  begin
    r := NewRibbon(design);
    r.Pages[3].Show;
    AssertSame('Show activates the page', r.Pages[3], r.ActivePage);
    AssertTrue(r.Pages[3].Visible);
    AssertFalse('and only that one is shown', r.Pages[0].Visible);
  end;
  r.Pages[1].Show;
  AssertSame('a contextual one too, in the designer', r.Pages[1], r.ActivePage);
end;

{ Show sets Visible after it has asked the ribbon, which has no tab to turn to. }
procedure TRibbonDesignTest.TestShowOnAPageWithoutATabShowsNothing;
var
  r: TTyRibbon;
begin
  r := NewRibbon(False);
  r.Pages[1].Show;
  AssertFalse('Pictures stays hidden', r.Pages[1].Visible);
  AssertTrue('Home is shown', r.Pages[0].Visible);
  r.ShowContext('pic');
  r.Pages[1].Show;
  AssertTrue('with its context it is shown', r.Pages[1].Visible);
  AssertFalse('alone', r.Pages[0].Visible);
end;

procedure TRibbonDesignTest.Refuse(Sender: TObject; ANewIndex: Integer; var AllowChange: Boolean);
begin
  AllowChange := False;
end;

procedure TRibbonDesignTest.TestShowIsRefusedByOnChanging;
var
  r: TTyRibbon;
begin
  r := NewRibbon(False);
  r.OnChanging := @Refuse;
  r.Pages[3].Show;
  AssertSame('still on Home', r.Pages[0], r.ActivePage);
  AssertTrue(r.Pages[0].Visible);
  AssertFalse('Help stays hidden', r.Pages[3].Visible);
end;

procedure TRibbonDesignTest.TestShowOnAGroupBringsItsRibbonForward;
var
  pc: TTyPageControl;
  r: TTyRibbon;
  g: TTyRibbonGroup;
begin
  FreeAndNil(FForm);
  FForm := NewForm;
  pc := TTyPageControl.Create(FForm);
  pc.Align := alClient;
  pc.Parent := FForm;
  pc.AddPage('One');
  pc.AddPage('Two');
  r := TTyRibbon.Create(FForm);
  r.Parent := pc.Pages[1];
  r.AddPage('Home');
  r.AddPage('View');
  g := TTyRibbonGroup.Create(FForm);
  g.Parent := r.Pages[1];
  FForm.Show;
  Application.ProcessMessages;
  AssertEquals('precondition: page one is shown', 0, pc.ActivePageIndex);
  g.Show;
  AssertEquals('the page the ribbon is on', 1, pc.ActivePageIndex);
  AssertSame('and in the ribbon the page the group is on', r.Pages[1], r.ActivePage);
  pc.ActivePageIndex := 0;
  r.Pages[1].Show;
  AssertEquals('also when the ribbon has nothing to change', 1, pc.ActivePageIndex);
end;

procedure TRibbonDesignTest.TestTheRunningFormStartsOnThePageOfTheDesigner;
var
  r: TTyRibbon;
  i: Integer;
  text: string;
begin
  for i := 0 to High(CPages) do
  begin
    r := NewRibbon(True);
    r.ActivePage := r.Pages[i];
    text := FormText(FForm);
    AssertEquals('the program, saved on ' + CPages[i], CStartPages[i], ShownWhenOpened(text, False));
    AssertEquals('the designer, saved on ' + CPages[i], CPages[i], ShownWhenOpened(text, True));
  end;
end;

{ None of the pages says that it is the visible one. }
const
  COldForm =
    'object PageBoundsForm1: TPageBoundsForm'#10
    + '  Height = 300'#10
    + '  Width = 500'#10
    + '  object Ribbon: TTyRibbon'#10
    + '    Height = 130'#10
    + '    Width = 500'#10
    + '    ActivePageIndex = %d'#10
    + '    object PageHome: TTyRibbonPage'#10
    + '      Caption = ''Home'''#10
    + '    end'#10
    + '    object PagePictures: TTyRibbonPage'#10
    + '      Caption = ''Pictures'''#10
    + '      Context = ''pic'''#10
    + '    end'#10
    + '    object PageView: TTyRibbonPage'#10
    + '      Caption = ''View'''#10
    + '    end'#10
    + '    object PageHelp: TTyRibbonPage'#10
    + '      Caption = ''Help'''#10
    + '    end'#10
    + '  end'#10
    + 'end'#10;

{ A form file counts the tabs the program starts with, which were all the designer showed. }
procedure TRibbonDesignTest.TestAFormFromBeforeOpensOnItsPage;
const
  CStart: array[0..2] of string = ('Home', 'View', 'Help');
var
  i: Integer;
begin
  for i := 0 to High(CStart) do
  begin
    AssertEquals(Format('the program, %d', [i]), CStart[i], ShownWhenOpened(Format(COldForm, [i]), False));
    AssertEquals(Format('the designer, %d', [i]), CStart[i], ShownWhenOpened(Format(COldForm, [i]), True));
  end;
end;

{ AForm as the file of a form that inherits from FForm. }
function TRibbonDesignTest.InheritedFile(AForm: TForm): string;
var
  bin: TMemoryStream;
  txt: TStringStream;
begin
  bin := TMemoryStream.Create;
  txt := TStringStream.Create('');
  try
    bin.WriteDescendent(AForm, FForm);
    bin.Position := 0;
    LRSObjectBinaryToText(bin, txt);
    Result := txt.DataString;
  finally
    txt.Free;
    bin.Free;
  end;
end;

type
  TRibbonBaseForm = class(TForm);
  TRibbonInheritedForm = class(TRibbonBaseForm);

{ The page the program shows: it reads both files in one go. }
function TRibbonDesignTest.InheritedStartsOn(const ABase, AOwn: string): string;
var
  f: TForm;
begin
  SetFormResource(TRibbonBaseForm, ABase);
  SetFormResource(TRibbonInheritedForm, AOwn);
  f := TRibbonInheritedForm.Create(nil);
  try
    f.Show;
    Result := RibbonOf(f).ActivePage.Caption;
    AssertTrue('it is shown', RibbonOf(f).ActivePage.Visible);
  finally
    f.Free;
    SetFormResource(TRibbonBaseForm, '');
    SetFormResource(TRibbonInheritedForm, '');
  end;
end;

{ The page the designer shows: it reads one after the other. }
function TRibbonDesignTest.InheritedDesignedOn(const ABase, AOwn: string): string;
var
  f: TPageBoundsForm;
  txt: TStringStream;
  bin: TMemoryStream;
begin
  f := OpenForm(ABase, True);
  txt := TStringStream.Create(AOwn);
  bin := TMemoryStream.Create;
  try
    LRSObjectTextToBinary(txt, bin);
    bin.Position := 0;
    bin.ReadComponent(f);
    Result := RibbonOf(f).ActivePage.Caption;
  finally
    bin.Free;
    txt.Free;
    f.Free;
  end;
end;

procedure TRibbonDesignTest.TestAnInheritedFormStartsOnItsOwnPage;
var
  baseText, ownText: string;
  f: TPageBoundsForm;
  i: Integer;
begin
  { The base form is saved on View, tab 2 in the designer and tab 1 in the program. }
  NewRibbon(True).ActivePageIndex := 2;
  baseText := FormText(FForm);
  for i := 0 to High(CPages) do
  begin
    f := OpenForm(baseText, True);
    try
      RibbonOf(f).ActivePageIndex := i;
      ownText := InheritedFile(f);
    finally
      f.Free;
    end;
    { Pictures counts as View, the page after it }
    AssertEquals('written only when it is another number: ' + ownText, i in [0, 3],
      Pos('ActivePageIndex', ownText) > 0);
    AssertEquals('the program, ' + CPages[i], CStartPages[i], InheritedStartsOn(baseText, ownText));
    AssertEquals('the designer, ' + CPages[i], CPages[i], InheritedDesignedOn(baseText, ownText));
  end;
end;

{ Then the program has one tab more than with the base form, and View another number. }
procedure TRibbonDesignTest.TestAnInheritedFormTakesTheContextAway;
var
  baseText, ownText: string;
  f: TPageBoundsForm;
begin
  NewRibbon(True).ActivePageIndex := 2;
  baseText := FormText(FForm);
  f := OpenForm(baseText, True);
  try
    RibbonOf(f).Pages[1].Context := '';
    AssertEquals('precondition: still on View', 2, RibbonOf(f).ActivePageIndex);
    ownText := InheritedFile(f);
  finally
    f.Free;
  end;
  AssertEquals('the program starts on it', 'View', InheritedStartsOn(baseText, ownText));
end;

{ The number in the file is one of a tab the program has. }
procedure TRibbonDesignTest.TestTheNumberInTheFileIsThatOfATab;
var
  r: TTyRibbon;
  i: Integer;
  s: string;
  f: TPageBoundsForm;
begin
  r := NewRibbon(True);
  r.Pages[3].Context := 'pic';
  r.ActivePageIndex := 3;             // Home, View and no more
  s := FormText(FForm);
  AssertTrue('the last one: ' + s, Pos('ActivePageIndex = 1'#13, StringReplace(s, #10, #13, [rfReplaceAll])) > 0);
  for i := 0 to r.PageCount - 1 do
    r.Pages[i].Context := 'pic';
  s := FormText(FForm);
  AssertEquals('no tab, no number: ' + s, 0, Pos('ActivePageIndex', s));
  f := OpenForm(s);
  try
    AssertEquals('the program has no tab', 0, RibbonOf(f).TabCount);
    AssertNull('and shows no page', RibbonOf(f).ActivePage);
    RibbonOf(f).ShowContext('pic');
    AssertEquals('until the context is active', 4, RibbonOf(f).TabCount);
  finally
    f.Free;
  end;
  AssertEquals('the designer has them all', 'Help', ShownWhenOpened(s, True));
end;

procedure TRibbonDesignTest.TestTheFormFileOfARibbonWithoutContextsIsAsBefore;
var
  r: TTyRibbon;
  s: string;
begin
  r := NewRibbon(True);
  r.Pages[1].Context := '';
  r.ActivePageIndex := 2;
  s := FormText(FForm);
  AssertTrue(s, Pos('ActivePageIndex = 2', s) > 0);
  AssertTrue('in its old place', Pos('ActivePageIndex = 2', s) < Pos('FileTabCaption', s));
end;

initialization
  RegisterClasses([TTyRibbon, TTyRibbonPage, TTyPanel]);
  RegisterTest(TRibbonDesignTest);
end.
