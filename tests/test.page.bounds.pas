unit test.page.bounds;
{$mode objfpc}{$H+}

{ #809: a page does not write its bounds, so a form file has to say in another way how big it
  was: the reader measures the right and bottom anchors of the controls on it from that size.
  Without it they moved by the thickness of the tab band every time the form was saved and
  opened again.

  The forms are shown: a page has no size before the pager has laid it out. }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, ComCtrls, LResources,
  fpcunit, testregistry,
  tyControls.Panel, tyControls.TabStrip, tyControls.TabSheet, tyControls.PageControl,
  tyControls.ToolWindows;

type
  { A form that is written to form file text and read back, as the designer does it. }
  TPageBoundsForm = class(TForm)
  public
    procedure Design;
  end;

  TPageBoundsCase = class(TTestCase)
  protected
    { Five panels, one for each way to anchor a corner and one for all four sides, named
      APrefix + 'LT', 'RT', 'LB', 'RB', 'All'. }
    procedure AddAnchored(APage: TWinControl; const APrefix: string);
    procedure CheckAnchored(const AMsg: string; AForm: TForm; APage: TWinControl; const APrefix: string);
    function NewForm(ADesign: Boolean = False): TPageBoundsForm;
    function FormText(AForm: TForm): string;
    function OpenForm(const AText: string; ADesign: Boolean = False): TPageBoundsForm;
  end;

  TPageControlBoundsTest = class(TPageBoundsCase)
  private
    procedure RunRounds(AAlign: TAlign; ASide: TTabPosition; ADesign: Boolean);
  published
    procedure TestAnchoredControlsStayPut;
    procedure TestAnchoredControlsStayPutInAnAlignedPager;
    procedure TestAnchoredControlsStayPutInTheDesigner;
    procedure TestAnchorsFollowTheFormAfterOpening;
    procedure TestAnEmptyPageWritesNoSize;
    procedure TestAPageThatWasNeverLaidOutWritesNoSize;
    { Form files from before: nothing about the size of a page, or its Width and Height. }
    procedure TestAFileWithoutPageSizesOpensAsBefore;
    procedure TestAFileWithPageWidthAndHeightOpensAsBefore;
    { What a TPageControl writes for its pages, with the class names changed. }
    procedure TestAFileOfATPageControlOpensOnItsSizes;
  end;

  { An inherited form and the one it comes from, a frame and the form it is on: two files, and
    one of them can be from before. They are read from form resources, as in a program. }
  { What was done to an inherited form, or to a frame on a form, before it was saved. pcPlaced:
    the right and bottom control of each page was put 30 px from both. }
  TPageChange = (pcNothing, pcLabelMoved, pcWider, pcBigger, pcPlaced);

  TPageAncestryTest = class(TPageBoundsCase)
  private
    FFreshFrame: TComponent;
    FShown: string;                   // Gaps in the designer when the last file was made
    procedure FillPager(AOn: TWinControl);
    procedure FindFreshFrame(Writer: TWriter; Component: TComponent; const Name: string;
      var Ancestor, RootAncestor: TComponent);
    { The file of ARoot, which inherits from AAncestor; a frame on it, from FFreshFrame. }
    function FileOf(ARoot: TComponent; AAncestor: TComponent = nil): string;
    { The file from before: the pages say no size. }
    function Before(const AFile: string): string;
    procedure Change(AOn: TWinControl; AChange: TPageChange; AVisit: Boolean);
    { A form 600x500, and one that inherits from it. AVisit: both pages of that one were shown
      in the designer after the change. }
    function MakeBase: string;
    function MakeDerived(const ABase: string; AChange: TPageChange; AVisit: Boolean = True): string;
    { The same with a frame, and a form it is on. }
    function MakeFrame: string;
    function MakeHost(const AFrame: string; AChange: TPageChange; AVisit: Boolean = True): string;
    { The base or the frame made bigger and saved again; 600x500 leaves it as it was. }
    function GrownBase(const ABase: string; AWidth: Integer = 760; AHeight: Integer = 640): string;
    function GrownFrame(const AFrame: string; AWidth: Integer = 760; AHeight: Integer = 640): string;
    { How far the panel of each page is from its right and bottom in the program. }
    function Gaps(AOn: TWinControl): string;
    function OpenDerived(const ABase, ADerived: string): string;
    { Where the control is then, both pages shown. }
    function PlaceIn(const ABase, ADerived, AName: string): string;
    function OpenHost(const AFrame, AHost: string): string;
  protected
    procedure TearDown; override;
    function NewPager(AOwner: TComponent; AParent: TWinControl): TWinControl; virtual;
    procedure ShowPage(APager: TWinControl; AIndex: Integer); virtual;
    { What is as in the base when the form got bigger than that. }
    function InheritedWhenBigger: string; virtual;
  published
    procedure TestAnInheritedForm;
    procedure TestAFrameOnAForm;
    procedure TestAPageNobodyShowedAgain;
    procedure TestAnInheritedFormFollowsItsBase;
    procedure TestAFrameOnAFormFollowsTheFrame;
    procedure TestTheThirdFormFollowsToo;
    procedure TestTheFileSaysWhatIsAsInTheBase;
    procedure TestAPageWhoseBaseIsStillFromBefore;
    procedure TestAControlPlacedWhileTheBaseIsFromBefore;
    procedure TestAnOldFileSavedWithoutShowingAPage;
  end;

  { The windows of a tool window bar do not write their bounds either. }
  TToolWindowBoundsTest = class(TPageBoundsCase)
  private
    procedure RunRounds(APlacement: TTyToolWindowPlacement; ACollapsed: Boolean);
  published
    procedure TestAnchoredControlsStayPut;
    procedure TestAnchoredControlsStayPutInACollapsedBar;
  end;

  TToolWindowAncestryTest = class(TPageAncestryTest)
  protected
    function NewPager(AOwner: TComponent; AParent: TWinControl): TWinControl; override;
    procedure ShowPage(APager: TWinControl; AIndex: Integer); override;
    function InheritedWhenBigger: string; override;
  end;

{ AFile as the form resource a TForm.Create of AClass reads; '' takes it away. }
procedure SetFormResource(AClass: TClass; const AFile: string);

implementation

const
  CRounds = 4;
  CMargin = 20;   // from the anchored edge to the panel

procedure TPageBoundsForm.Design;
begin
  SetDesigning(True);
end;

{ TPageBoundsCase }

procedure TPageBoundsCase.AddAnchored(APage: TWinControl; const APrefix: string);

  procedure Add(const AName: string; AAnchors: TAnchors; ALeft, ATop, AWidth, AHeight: Integer);
  var
    p: TTyPanel;
  begin
    p := TTyPanel.Create(APage.Owner);
    p.Name := APrefix + AName;
    p.Parent := APage;
    p.Anchors := AAnchors;
    p.SetBounds(ALeft, ATop, AWidth, AHeight);
  end;

var
  w, h: Integer;
begin
  w := APage.ClientWidth;
  h := APage.ClientHeight;
  AssertTrue('precondition: the page has a size', (w > 160) and (h > 100));
  Add('LT', [akLeft, akTop], 5, 5, 40, 20);
  Add('RT', [akRight, akTop], w - CMargin - 40, 5, 40, 20);
  Add('LB', [akLeft, akBottom], 5, h - CMargin - 20, 40, 20);
  Add('RB', [akRight, akBottom], w - CMargin - 40, h - CMargin - 20, 40, 20);
  Add('All', [akLeft, akTop, akRight, akBottom], 60, 30, w - 60 - 80, h - 30 - 60);
end;

procedure TPageBoundsCase.CheckAnchored(const AMsg: string; AForm: TForm; APage: TWinControl;
  const APrefix: string);

  procedure Check(const AName: string; ALeft, ATop, AWidth, AHeight: Integer);
  var
    c: TControl;
  begin
    c := AForm.FindComponent(APrefix + AName) as TControl;
    AssertNotNull(AMsg + ': ' + APrefix + AName, c);
    AssertEquals(AMsg + ': ' + APrefix + AName,
      Format('%d,%d %dx%d', [ALeft, ATop, AWidth, AHeight]),
      Format('%d,%d %dx%d', [c.Left, c.Top, c.Width, c.Height]));
  end;

var
  w, h: Integer;
begin
  w := APage.ClientWidth;
  h := APage.ClientHeight;
  Check('LT', 5, 5, 40, 20);
  Check('RT', w - CMargin - 40, 5, 40, 20);
  Check('LB', 5, h - CMargin - 20, 40, 20);
  Check('RB', w - CMargin - 40, h - CMargin - 20, 40, 20);
  Check('All', 60, 30, w - 60 - 80, h - 30 - 60);
end;

function TPageBoundsCase.NewForm(ADesign: Boolean): TPageBoundsForm;
begin
  Result := TPageBoundsForm.CreateNew(nil);
  if ADesign then Result.Design;
  Result.Name := 'PageBoundsForm1';
  Result.SetBounds(50, 50, 600, 500);
end;

function TPageBoundsCase.FormText(AForm: TForm): string;
var
  ms: TMemoryStream;
begin
  Result := '';
  ms := TMemoryStream.Create;
  try
    WriteComponentAsTextToStream(ms, AForm);
    SetLength(Result, ms.Size);
    if ms.Size > 0 then Move(ms.Memory^, Result[1], ms.Size);
  finally
    ms.Free;
  end;
end;

function TPageBoundsCase.OpenForm(const AText: string; ADesign: Boolean): TPageBoundsForm;
var
  txt: TStringStream;
  bin: TMemoryStream;
begin
  Result := TPageBoundsForm.CreateNew(nil);
  try
    if ADesign then
    begin
      Result.Design;
      Result.Name := 'PageBoundsForm1';   // the reader leaves the name of a form in design alone
    end;
    txt := TStringStream.Create(AText);
    bin := TMemoryStream.Create;
    try
      LRSObjectTextToBinary(txt, bin);
      bin.Position := 0;
      bin.ReadComponent(Result);
    finally
      bin.Free;
      txt.Free;
    end;
    Result.Show;
    Application.ProcessMessages;
  except
    Result.Free;
    raise;
  end;
end;

{ TPageControlBoundsTest }

procedure TPageControlBoundsTest.RunRounds(AAlign: TAlign; ASide: TTabPosition; ADesign: Boolean);
var
  f: TPageBoundsForm;
  pc: TTyPageControl;
  first, text, what: string;
  i: Integer;
begin
  f := NewForm(ADesign);
  try
    pc := TTyPageControl.Create(f);
    pc.Name := 'Pager';
    pc.SetBounds(10, 10, 400, 300);
    pc.Align := AAlign;
    pc.TabPosition := ASide;
    pc.Parent := f;
    pc.AddPage('One').Name := 'PageOne';
    pc.AddPage('Two').Name := 'PageTwo';
    f.Show;
    pc.ActivePageIndex := 1;
    Application.ProcessMessages;
    AddAnchored(pc.Pages[1], 'B');
    pc.ActivePageIndex := 0;
    Application.ProcessMessages;
    AddAnchored(pc.Pages[0], 'A');
    first := FormText(f);
  finally
    f.Free;
  end;
  { Page two is not shown until the last round is over. }
  text := first;
  for i := 1 to CRounds do
  begin
    what := Format('align %d, tabs %d, opened %d times', [Ord(AAlign), Ord(ASide), i]);
    f := OpenForm(text, ADesign);
    try
      pc := f.FindComponent('Pager') as TTyPageControl;
      CheckAnchored(what, f, pc.Pages[0], 'A');
      text := FormText(f);
      AssertEquals(what + ': the form file says the same', first, text);
      if i < CRounds then Continue;
      pc.ActivePageIndex := 1;
      Application.ProcessMessages;
      CheckAnchored(what + ', page two shown', f, pc.Pages[1], 'B');
    finally
      f.Free;
    end;
  end;
end;

procedure TPageControlBoundsTest.TestAnchoredControlsStayPut;
var
  side: TTabPosition;
begin
  for side in TTabPosition do
    RunRounds(alNone, side, False);
end;

procedure TPageControlBoundsTest.TestAnchoredControlsStayPutInAnAlignedPager;
var
  side: TTabPosition;
begin
  for side in TTabPosition do
    RunRounds(alClient, side, False);
end;

procedure TPageControlBoundsTest.TestAnchoredControlsStayPutInTheDesigner;
begin
  RunRounds(alNone, tpTop, True);
  RunRounds(alClient, tpLeft, True);
end;

procedure TPageControlBoundsTest.TestAnchorsFollowTheFormAfterOpening;
var
  f: TPageBoundsForm;
  pc: TTyPageControl;
  text: string;
  w: Integer;
begin
  f := NewForm;
  try
    pc := TTyPageControl.Create(f);
    pc.Name := 'Pager';
    pc.Align := alClient;
    pc.Parent := f;
    pc.AddPage('One').Name := 'PageOne';
    pc.AddPage('Two').Name := 'PageTwo';
    f.Show;
    pc.ActivePageIndex := 1;
    Application.ProcessMessages;
    AddAnchored(pc.Pages[1], 'B');
    pc.ActivePageIndex := 0;
    Application.ProcessMessages;
    AddAnchored(pc.Pages[0], 'A');
    text := FormText(f);
  finally
    f.Free;
  end;
  f := OpenForm(text);
  try
    pc := f.FindComponent('Pager') as TTyPageControl;
    w := pc.Pages[0].ClientWidth;
    f.SetBounds(50, 50, 700, 560);
    Application.ProcessMessages;
    AssertEquals('precondition: the page grew with the form', w + 100, pc.Pages[0].ClientWidth);
    CheckAnchored('the shown page', f, pc.Pages[0], 'A');
    pc.ActivePageIndex := 1;
    Application.ProcessMessages;
    CheckAnchored('a page first shown at the new size', f, pc.Pages[1], 'B');
  finally
    f.Free;
  end;
end;

procedure TPageControlBoundsTest.TestAnEmptyPageWritesNoSize;
var
  f: TPageBoundsForm;
  pc: TTyPageControl;
  s: string;
begin
  f := NewForm;
  try
    pc := TTyPageControl.Create(f);
    pc.Name := 'Pager';
    pc.Parent := f;
    pc.AddPage('One').Name := 'PageOne';
    f.Show;
    Application.ProcessMessages;
    s := FormText(f);
    s := Copy(s, Pos('PageOne', s), MaxInt);
    AssertTrue('precondition: the page is in the file', s <> '');
    AssertEquals('no size for a page without controls', 0, Pos('Client', s));
  finally
    f.Free;
  end;
end;

{ Its size is 0 then, and the controls on it are not placed by that. }
procedure TPageControlBoundsTest.TestAPageThatWasNeverLaidOutWritesNoSize;
var
  f: TPageBoundsForm;
  pc: TTyPageControl;
  c: TTyPanel;
  s: string;
begin
  f := NewForm;
  try
    pc := TTyPageControl.Create(f);
    pc.Name := 'Pager';
    pc.Parent := f;
    pc.AddPage('One').Name := 'PageOne';
    c := TTyPanel.Create(f);
    c.Name := 'Low';
    c.Parent := pc.Pages[0];
    s := FormText(f);
    s := Copy(s, Pos('PageOne', s), MaxInt);
    AssertTrue('precondition: the control is in the file', Pos('Low', s) > 0);
    AssertEquals('no size', 0, Pos('Client', s));
  finally
    f.Free;
  end;
end;

const
  COldForm =
    'object PageBoundsForm1: TPageBoundsForm'#10
    + '  Left = 50'#10
    + '  Height = 500'#10
    + '  Top = 50'#10
    + '  Width = 600'#10
    + '  ClientHeight = 500'#10
    + '  ClientWidth = 600'#10
    + '  object Pager: TTyPageControl'#10
    + '    Left = 10'#10
    + '    Height = 300'#10
    + '    Top = 10'#10
    + '    Width = 400'#10
    + '    ActivePage = PageOne'#10
    + '    object PageOne: TTyTabSheet'#10
    + '%s'
    + '      Caption = ''One'''#10
    + '      object Low: TTyPanel'#10
    + '        Left = 300'#10
    + '        Height = 20'#10
    + '        Top = 200'#10
    + '        Width = 40'#10
    + '        Anchors = [akRight, akBottom]'#10
    + '      end'#10
    + '    end'#10
    + '  end'#10
    + 'end'#10;

procedure TPageControlBoundsTest.TestAFileWithoutPageSizesOpensAsBefore;
var
  f: TPageBoundsForm;
  pc: TTyPageControl;
  c: TControl;
begin
  f := OpenForm(Format(COldForm, ['']));
  try
    pc := f.FindComponent('Pager') as TTyPageControl;
    c := f.FindComponent('Low') as TControl;
    AssertTrue('precondition: the band takes room', pc.Pages[0].ClientHeight < pc.ClientHeight);
    { The file does not say how big the page was: the anchors count from the pager's size. }
    AssertEquals('Top', 200 - (pc.ClientHeight - pc.Pages[0].ClientHeight), c.Top);
    AssertEquals('Left', 300 - (pc.ClientWidth - pc.Pages[0].ClientWidth), c.Left);
  finally
    f.Free;
  end;
end;

procedure TPageControlBoundsTest.TestAFileOfATPageControlOpensOnItsSizes;
var
  f: TPageBoundsForm;
  pg: TTyCustomTabSheet;
  c: TControl;
begin
  f := OpenForm(Format(COldForm, ['      ClientHeight = 260'#10'      ClientWidth = 380'#10]));
  try
    pg := (f.FindComponent('Pager') as TTyPageControl).Pages[0];
    c := f.FindComponent('Low') as TControl;
    AssertTrue('precondition: the page is not the size in the file',
      (pg.ClientHeight <> 260) and (pg.ClientWidth <> 380));
    AssertEquals('Top', 200 + pg.ClientHeight - 260, c.Top);
    AssertEquals('Left', 300 + pg.ClientWidth - 380, c.Left);
  finally
    f.Free;
  end;
end;

procedure TPageControlBoundsTest.TestAFileWithPageWidthAndHeightOpensAsBefore;
var
  f: TPageBoundsForm;
  pg: TTyCustomTabSheet;
  c: TControl;
begin
  f := OpenForm(Format(COldForm, ['      Height = 260'#10'      Width = 380'#10]));
  try
    pg := (f.FindComponent('Pager') as TTyPageControl).Pages[0];
    c := f.FindComponent('Low') as TControl;
    AssertTrue('precondition: the page is not the size in the file',
      (pg.ClientHeight <> 260) and (pg.ClientWidth <> 380));
    AssertEquals('Top', 200 + pg.ClientHeight - 260, c.Top);
    AssertEquals('Left', 300 + pg.ClientWidth - 380, c.Left);
  finally
    f.Free;
  end;
end;

{ TToolWindowBoundsTest }

procedure TToolWindowBoundsTest.RunRounds(APlacement: TTyToolWindowPlacement; ACollapsed: Boolean);
var
  f: TPageBoundsForm;
  bar: TTyToolWindowBar;
  first, text, what: string;
  i: Integer;

  function AddWindow(const AName: string): TTyToolWindow;
  begin
    Result := TTyToolWindow.Create(f);
    Result.Name := AName;
    Result.Parent := bar;
  end;

begin
  f := NewForm;
  try
    bar := TTyToolWindowBar.Create(f);
    bar.Name := 'Bar';
    bar.Parent := f;
    bar.Placement := APlacement;
    AddWindow('WindowOne');
    AddWindow('WindowTwo');
    f.Show;
    bar.ActiveIndex := 1;
    Application.ProcessMessages;
    AddAnchored(bar.Windows[1], 'B');
    bar.ActiveIndex := 0;
    Application.ProcessMessages;
    AddAnchored(bar.Windows[0], 'A');
    bar.Collapsed := ACollapsed;
    Application.ProcessMessages;
    first := FormText(f);
  finally
    f.Free;
  end;
  text := first;
  for i := 1 to CRounds do
  begin
    what := Format('placement %d, opened %d times', [Ord(APlacement), i]);
    f := OpenForm(text);
    try
      bar := f.FindComponent('Bar') as TTyToolWindowBar;
      if not ACollapsed then
        CheckAnchored(what, f, bar.Windows[0], 'A');
      text := FormText(f);
      AssertEquals(what + ': the form file says the same', first, text);
      if i < CRounds then Continue;
      bar.Collapsed := False;
      Application.ProcessMessages;
      CheckAnchored(what + ', bar open', f, bar.Windows[0], 'A');
      bar.ActiveIndex := 1;
      Application.ProcessMessages;
      CheckAnchored(what + ', window two shown', f, bar.Windows[1], 'B');
    finally
      f.Free;
    end;
  end;
end;

procedure TToolWindowBoundsTest.TestAnchoredControlsStayPut;
var
  p: TTyToolWindowPlacement;
begin
  for p in TTyToolWindowPlacement do
    RunRounds(p, False);
end;

procedure TToolWindowBoundsTest.TestAnchoredControlsStayPutInACollapsedBar;
var
  p: TTyToolWindowPlacement;
begin
  for p in TTyToolWindowPlacement do
    RunRounds(p, True);
end;

{ TToolWindowAncestryTest }

function TToolWindowAncestryTest.NewPager(AOwner: TComponent; AParent: TWinControl): TWinControl;

  procedure AddWindow(const AName: string);
  var
    w: TTyToolWindow;
  begin
    w := TTyToolWindow.Create(AOwner);
    w.Name := AName;
    w.Parent := Result;
  end;

begin
  Result := TTyToolWindowBar.Create(AOwner);
  Result.Parent := AParent;
  AddWindow('PageOne');
  AddWindow('PageTwo');
end;

procedure TToolWindowAncestryTest.ShowPage(APager: TWinControl; AIndex: Integer);
begin
  (APager as TTyToolWindowBar).ActiveIndex := AIndex;
  Application.ProcessMessages;
end;

function TToolWindowAncestryTest.InheritedWhenBigger: string;
begin
  Result := 'ClientWidthInherited ';    // the bar keeps its width
end;

{ TPageAncestryTest }

type
  TPageBaseForm = class(TForm);
  TPageDerivedForm = class(TPageBaseForm);
  TPageThirdForm = class(TPageDerivedForm);
  TPageFrame = class(TFrame);
  TPageHostForm = class(TForm);

const
  CGap = '20/20';
  CGaps = CGap + ' ' + CGap;
  CBareFrame = 'object PageFrame1: TPageFrame'#10'  Height = 500'#10'  Width = 600'#10'end'#10;
  CBareHost =
    'object PageHostForm1: TPageHostForm'#10
    + '  Left = 50'#10
    + '  Height = 800'#10
    + '  Top = 50'#10
    + '  Width = 900'#10
    + '  inline Frame: TPageFrame'#10
    + '  end'#10
    + 'end'#10;

procedure SetFormResource(AClass: TClass; const AFile: string);
var
  txt, bin: TStringStream;
  r: TLResource;
begin
  txt := TStringStream.Create(AFile);
  bin := TStringStream.Create('');
  try
    if AFile <> '' then LRSObjectTextToBinary(txt, bin);
    r := LazarusResources.Find(AClass.ClassName);
    if r <> nil then r.Value := bin.DataString
    else LazarusResources.Add(AClass.ClassName, 'FORMDATA', bin.DataString);
  finally
    bin.Free;
    txt.Free;
  end;
end;

procedure TPageAncestryTest.TearDown;
begin
  SetFormResource(TPageBaseForm, '');
  SetFormResource(TPageDerivedForm, '');
  SetFormResource(TPageFrame, '');
  SetFormResource(TPageHostForm, '');
end;

function TPageAncestryTest.NewPager(AOwner: TComponent; AParent: TWinControl): TWinControl;
var
  pc: TTyPageControl;
begin
  pc := TTyPageControl.Create(AOwner);
  pc.Align := alClient;
  pc.Parent := AParent;
  pc.AddPage('One').Name := 'PageOne';
  pc.AddPage('Two').Name := 'PageTwo';
  Result := pc;
end;

procedure TPageAncestryTest.ShowPage(APager: TWinControl; AIndex: Integer);
begin
  (APager as TTyPageControl).ActivePageIndex := AIndex;
  Application.ProcessMessages;
end;

function TPageAncestryTest.InheritedWhenBigger: string;
begin
  Result := '';
end;

procedure TPageAncestryTest.FillPager(AOn: TWinControl);
var
  p: TWinControl;
begin
  p := NewPager(AOn, AOn);
  p.Name := 'Pager';
  ShowPage(p, 1);
  AddAnchored(AOn.FindComponent('PageTwo') as TWinControl, 'B');
  ShowPage(p, 0);
  AddAnchored(AOn.FindComponent('PageOne') as TWinControl, 'A');
end;

{ As the IDE does it: a frame on a form is compared with a new one. }
procedure TPageAncestryTest.FindFreshFrame(Writer: TWriter; Component: TComponent;
  const Name: string; var Ancestor, RootAncestor: TComponent);
begin
  if not (Component is TPageFrame) then Exit;
  Ancestor := FFreshFrame;
  RootAncestor := FFreshFrame;
end;

function TPageAncestryTest.FileOf(ARoot, AAncestor: TComponent): string;
var
  bin: TMemoryStream;
  txt: TStringStream;
  w: TWriter;
  own: Boolean;
begin
  bin := TMemoryStream.Create;
  txt := TStringStream.Create('');
  try
    own := False;
    w := CreateLRSWriter(bin, own);
    try
      if FFreshFrame <> nil then w.OnFindAncestor := @FindFreshFrame;
      w.WriteDescendent(ARoot, AAncestor);
    finally
      if own then w.Driver.Free;
      w.Free;
    end;
    bin.Position := 0;
    LRSObjectBinaryToText(bin, txt);
    Result := txt.DataString;
  finally
    txt.Free;
    bin.Free;
  end;
end;

function TPageAncestryTest.Before(const AFile: string): string;
var
  lines: TStringList;
  i, count: Integer;
  line: string;
  inPage: Boolean;
begin
  lines := TStringList.Create;
  try
    lines.Text := AFile;
    count := lines.Count;
    inPage := False;
    i := 0;
    while i < lines.Count do
    begin
      line := Trim(lines[i]);
      if Pos(': T', line) > 0 then
        inPage := (Pos(' PageOne:', line) > 0) or (Pos(' PageTwo:', line) > 0);
      if inPage and (Pos('Client', line) = 1) then lines.Delete(i)
      else Inc(i);
    end;
    Result := lines.Text;
    AssertTrue('precondition: the pages said something about their size', lines.Count < count);
  finally
    lines.Free;
  end;
end;

procedure TPageAncestryTest.Change(AOn: TWinControl; AChange: TPageChange; AVisit: Boolean);

  procedure Place(AIndex: Integer; const APage, APanel: string);
  var
    page: TWinControl;
  begin
    ShowPage(AOn.FindComponent('Pager') as TWinControl, AIndex);
    page := AOn.FindComponent(APage) as TWinControl;
    (AOn.FindComponent(APanel) as TControl).SetBounds(page.ClientWidth - 70,
      page.ClientHeight - 50, 40, 20);
  end;

begin
  Application.ProcessMessages;
  case AChange of
    pcLabelMoved: (AOn.FindComponent('ALT') as TControl).SetBounds(9, 8, 40, 20);
    pcWider: AOn.Width := 800;
    pcBigger: AOn.SetBounds(AOn.Left, AOn.Top, 800, 700);
    pcPlaced:
      begin
        Place(1, 'PageTwo', 'BRB');
        Place(0, 'PageOne', 'ARB');
      end;
  end;
  Application.ProcessMessages;
  if not AVisit then Exit;
  ShowPage(AOn.FindComponent('Pager') as TWinControl, 1);
  ShowPage(AOn.FindComponent('Pager') as TWinControl, 0);
end;

function TPageAncestryTest.MakeBase: string;
var
  b: TForm;
begin
  b := TPageBaseForm.CreateNew(nil);
  try
    b.Name := 'PageBaseForm1';
    b.SetBounds(50, 50, 600, 500);
    b.Show;
    FillPager(b);
    Result := FileOf(b);
  finally
    b.Free;
  end;
end;

function TPageAncestryTest.MakeDerived(const ABase: string; AChange: TPageChange;
  AVisit: Boolean): string;
var
  b, d: TForm;
begin
  SetFormResource(TPageBaseForm, ABase);
  SetFormResource(TPageDerivedForm, '');
  b := TPageBaseForm.Create(nil);
  d := TPageDerivedForm.Create(nil);
  try
    d.Show;
    Change(d, AChange, AVisit);
    Result := FileOf(d, b);
    FShown := Gaps(d);
  finally
    d.Free;
    b.Free;
  end;
end;

function TPageAncestryTest.GrownBase(const ABase: string; AWidth, AHeight: Integer): string;
var
  b: TForm;
begin
  SetFormResource(TPageBaseForm, ABase);
  b := TPageBaseForm.Create(nil);
  try
    b.Show;
    b.SetBounds(50, 50, AWidth, AHeight);
    Change(b, pcNothing, True);
    Result := FileOf(b);
  finally
    b.Free;
  end;
end;

function TPageAncestryTest.MakeFrame: string;
var
  h: TForm;
  f: TFrame;
begin
  SetFormResource(TPageFrame, CBareFrame);
  h := TPageHostForm.CreateNew(nil);
  try
    h.SetBounds(50, 50, 900, 800);
    f := TPageFrame.Create(h);
    f.Parent := h;
    h.Show;
    FillPager(f);
    Result := FileOf(f);
  finally
    h.Free;
  end;
end;

function TPageAncestryTest.MakeHost(const AFrame: string; AChange: TPageChange;
  AVisit: Boolean): string;
var
  h: TForm;
begin
  SetFormResource(TPageFrame, AFrame);
  SetFormResource(TPageHostForm, CBareHost);
  h := TPageHostForm.Create(nil);
  FFreshFrame := TPageFrame.Create(nil);
  try
    h.Show;
    Change(h.FindComponent('Frame') as TWinControl, AChange, AVisit);
    Result := FileOf(h);
    FShown := Gaps(h.FindComponent('Frame') as TWinControl);
  finally
    FreeAndNil(FFreshFrame);
    h.Free;
  end;
end;

function TPageAncestryTest.GrownFrame(const AFrame: string; AWidth, AHeight: Integer): string;
var
  h: TForm;
  f: TFrame;
begin
  SetFormResource(TPageFrame, AFrame);
  h := TPageHostForm.CreateNew(nil);
  try
    h.SetBounds(50, 50, 900, 800);
    f := TPageFrame.Create(h);
    f.Parent := h;
    h.Show;
    f.SetBounds(0, 0, AWidth, AHeight);
    Change(f, pcNothing, True);
    Result := FileOf(f);
  finally
    h.Free;
  end;
end;

function TPageAncestryTest.Gaps(AOn: TWinControl): string;

  function Gap(AIndex: Integer; const APage, APanel: string): string;
  var
    page: TWinControl;
    c: TControl;
  begin
    ShowPage(AOn.FindComponent('Pager') as TWinControl, AIndex);
    page := AOn.FindComponent(APage) as TWinControl;
    c := AOn.FindComponent(APanel) as TControl;
    Result := Format('%d/%d', [page.ClientWidth - c.Left - c.Width,
      page.ClientHeight - c.Top - c.Height]);
  end;

begin
  Result := Gap(0, 'PageOne', 'ARB') + ' ' + Gap(1, 'PageTwo', 'BRB');
end;

function TPageAncestryTest.OpenDerived(const ABase, ADerived: string): string;
var
  f: TForm;
begin
  SetFormResource(TPageBaseForm, ABase);
  SetFormResource(TPageDerivedForm, ADerived);
  f := TPageDerivedForm.Create(nil);
  try
    f.Show;
    Application.ProcessMessages;
    Result := Gaps(f);
  finally
    f.Free;
  end;
end;

function TPageAncestryTest.PlaceIn(const ABase, ADerived, AName: string): string;
var
  f: TForm;
  c: TControl;
begin
  SetFormResource(TPageBaseForm, ABase);
  SetFormResource(TPageDerivedForm, ADerived);
  f := TPageDerivedForm.Create(nil);
  try
    f.Show;
    Change(f, pcNothing, True);
    c := f.FindComponent(AName) as TControl;
    Result := Format('%s %d,%d', [AName, c.Left, c.Top]);
  finally
    f.Free;
  end;
end;

function TPageAncestryTest.OpenHost(const AFrame, AHost: string): string;
var
  h: TForm;
begin
  SetFormResource(TPageFrame, AFrame);
  SetFormResource(TPageHostForm, AHost);
  h := TPageHostForm.Create(nil);
  try
    h.Show;
    Application.ProcessMessages;
    Result := Gaps(h.FindComponent('Frame') as TWinControl);
  finally
    h.Free;
  end;
end;

procedure TPageAncestryTest.TestAnInheritedForm;
var
  b, d: string;
begin
  b := MakeBase;
  d := MakeDerived(b, pcBigger);
  AssertEquals('both saved again', CGaps, OpenDerived(b, d));
  { The controls of the inherited form were placed on pages that said no size. }
  AssertEquals('the base saved again: as before', OpenDerived(Before(b), Before(d)),
    OpenDerived(b, Before(d)));
end;

procedure TPageAncestryTest.TestAFrameOnAForm;
var
  f, h: string;
begin
  f := MakeFrame;
  h := MakeHost(f, pcBigger);
  AssertEquals('both saved again', CGaps, OpenHost(f, h));
  AssertEquals('the frame saved again: as before', OpenHost(Before(f), Before(h)),
    OpenHost(f, Before(h)));
end;

{ Page two was not shown in the bigger form, so its controls are still where the base put them. }
procedure TPageAncestryTest.TestAPageNobodyShowedAgain;
var
  b, d, s: string;
begin
  b := MakeBase;
  d := MakeDerived(b, pcBigger, False);
  AssertEquals('both saved again', CGaps, OpenDerived(b, d));
  s := OpenDerived(b, Before(d));
  AssertEquals('the base saved again', CGap, Copy(s, Pos(' ', s) + 1, MaxInt));
  b := MakeFrame;
  AssertEquals('frame', CGaps, OpenHost(b, MakeHost(b, pcBigger, False)));
end;

{ A value that is as in the base stays that when the base changes later, and so does the size of
  a page: the controls that were not touched have their places from the base too. }
procedure TPageAncestryTest.TestAnInheritedFormFollowsItsBase;
var
  b, d: string;
  c: TPageChange;
  visit: Boolean;
begin
  b := MakeBase;
  for c := pcNothing to pcBigger do
    for visit in Boolean do
    begin
      d := MakeDerived(b, c, visit);
      AssertEquals(Format('change %d, both pages shown %d', [Ord(c), Ord(visit)]), CGaps,
        OpenDerived(GrownBase(b), d));
    end;
end;

procedure TPageAncestryTest.TestAFrameOnAFormFollowsTheFrame;
var
  f, h: string;
  c: TPageChange;
  visit: Boolean;
begin
  f := MakeFrame;
  for c := pcNothing to pcBigger do
    for visit in Boolean do
    begin
      h := MakeHost(f, c, visit);
      AssertEquals(Format('change %d, both pages shown %d', [Ord(c), Ord(visit)]), CGaps,
        OpenHost(GrownFrame(f), h));
    end;
end;

procedure TPageAncestryTest.TestTheThirdFormFollowsToo;
var
  b, d, t: string;
  middle, third: TForm;
begin
  b := MakeBase;
  d := MakeDerived(b, pcNothing);
  SetFormResource(TPageDerivedForm, d);
  middle := TPageDerivedForm.Create(nil);
  third := TPageThirdForm.Create(nil);
  try
    third.Show;
    Change(third, pcNothing, True);
    t := FileOf(third, middle);
  finally
    third.Free;
    middle.Free;
  end;
  SetFormResource(TPageBaseForm, GrownBase(b));
  SetFormResource(TPageThirdForm, t);
  third := TPageThirdForm.Create(nil);
  try
    third.Show;
    Application.ProcessMessages;
    AssertEquals(CGaps, Gaps(third));
  finally
    third.Free;
    SetFormResource(TPageThirdForm, '');
  end;
end;

procedure TPageAncestryTest.TestTheFileSaysWhatIsAsInTheBase;

  { The lines of page one about its size. }
  function SizeOf(const AFile: string): string;
  var
    lines: TStringList;
    i: Integer;
    line: string;
  begin
    Result := '';
    lines := TStringList.Create;
    try
      lines.Text := Copy(AFile, Pos(' PageOne:', AFile), MaxInt);
      for i := 1 to lines.Count - 1 do
      begin
        line := Trim(lines[i]);
        if Pos(': T', line) > 0 then Break;
        if Pos('Client', line) = 1 then
          Result := Result + Copy(line, 1, Pos(' ', line));
      end;
    finally
      lines.Free;
    end;
  end;

const
  CSize = 'ClientHeight ClientWidth ';
  CBoth = CSize + 'ClientHeightInherited ClientWidthInherited ';
var
  b: string;
begin
  b := MakeBase;
  AssertEquals('a form of its own', CSize, SizeOf(b));
  AssertEquals('nothing changed', CBoth, SizeOf(MakeDerived(b, pcNothing)));
  AssertEquals('a control moved', CBoth, SizeOf(MakeDerived(b, pcLabelMoved)));
  AssertEquals('bigger', CSize + InheritedWhenBigger, SizeOf(MakeDerived(b, pcBigger)));
  b := MakeFrame;
  AssertEquals('a frame', CSize, SizeOf(b));
  AssertEquals('on a form', CBoth, SizeOf(MakeHost(b, pcNothing)));
end;

{ The inherited form or the host is saved now, and its base is still from before. A page opens
  as the designer showed it, or with the controls where the base has them. }
procedure TPageAncestryTest.TestAPageWhoseBaseIsStillFromBefore;

  procedure Check(const AWhat, AOpened: string);
  begin
    if (AOpened <> FShown) and (AOpened <> CGap + Copy(FShown, Pos(' ', FShown), MaxInt)) then
      AssertEquals(AWhat, FShown, AOpened);
  end;

var
  b, d, f, h: string;
  c: TPageChange;
begin
  b := Before(MakeBase);
  f := Before(MakeFrame);
  for c := pcNothing to pcBigger do
  begin
    d := MakeDerived(b, c);
    Check(Format('change %d', [Ord(c)]), OpenDerived(b, d));
    h := MakeHost(f, c);
    Check(Format('frame, change %d', [Ord(c)]), OpenHost(f, h));
  end;
  { Untouched, it follows its base when that is saved and made bigger. }
  d := MakeDerived(b, pcNothing);
  AssertEquals('the base made bigger', FShown, OpenDerived(GrownBase(b), d));
  h := MakeHost(f, pcNothing);
  AssertEquals('the frame made bigger', FShown, OpenHost(GrownFrame(f), h));
end;

{ The usual case after an update: a control is placed on an inherited form or a frame, and only
  that file is saved. The base has no size in its file then, and has one later. }
procedure TPageAncestryTest.TestAControlPlacedWhileTheBaseIsFromBefore;
const
  CPlaced = '30/30 30/30';
var
  b, grown, d, f, h, name: string;
begin
  b := Before(MakeBase);
  d := MakeDerived(b, pcPlaced);
  AssertEquals('precondition: in the designer', CPlaced, FShown);
  AssertEquals('the base is from before', CPlaced, OpenDerived(b, d));
  AssertEquals('the base saved too', CPlaced, OpenDerived(GrownBase(b, 600, 500), d));
  { Made bigger later, the base takes the controls along that it still places. The one that was
    placed here keeps its Left and Top, as any value of an inherited form that is its own. }
  grown := GrownBase(b);
  for name in ['ART', 'ALB', 'BRT', 'BLB'] do
    AssertEquals('of the base', PlaceIn(grown, '', name), PlaceIn(grown, d, name));
  AssertEquals('placed here', PlaceIn(b, d, 'ARB'), PlaceIn(grown, d, 'ARB'));
  f := Before(MakeFrame);
  h := MakeHost(f, pcPlaced);
  AssertEquals('frame: precondition', CPlaced, FShown);
  AssertEquals('the frame is from before', CPlaced, OpenHost(f, h));
  AssertEquals('the frame saved too', CPlaced, OpenHost(GrownFrame(f, 600, 500), h));
end;

procedure TPageAncestryTest.TestAnOldFileSavedWithoutShowingAPage;
var
  b, old: string;
  f: TForm;
begin
  b := Before(MakeBase);
  old := OpenDerived(b, '');
  SetFormResource(TPageBaseForm, b);
  f := TPageBaseForm.Create(nil);
  try
    f.Show;
    Application.ProcessMessages;
    AssertEquals('page two has no size until it is shown', 0,
      (f.FindComponent('PageTwo') as TControl).Width);
    b := FileOf(f);
  finally
    f.Free;
  end;
  AssertEquals('opened again', old, OpenDerived(b, ''));
end;

initialization
  { The reader makes the controls by class name. }
  RegisterClasses([TTyPageControl, TTyTabSheet, TTyPanel, TPageFrame, TTyToolWindowBar, TTyToolWindow]);
  RegisterTest(TPageControlBoundsTest);
  RegisterTest(TPageAncestryTest);
  RegisterTest(TToolWindowAncestryTest);
  RegisterTest(TToolWindowBoundsTest);
end.
