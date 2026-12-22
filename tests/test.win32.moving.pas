unit test.win32.moving;
{$mode objfpc}{$H+}

{ Win32: while the LCL moves a control's window, its questions about the size and the client area
  of that window are answered the short way (#661). The answers have to be the LCL's own. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Types, Forms, Controls, Graphics, LMessages, LCLType, InterfaceBase, LCLIntf,
  WSControls, fpcunit,
  testregistry,
  tyControls.Base, tyControls.Panel, tyControls.Edit, tyControls.Memo, tyControls.ScrollBox,
  tyControls.ListBox, tyControls.GroupBox, tyControls.PageControl, tyControls.TabSheet,
  tyControls.Button, tyControls.ScrollBar
  {$IFDEF LCLWin32}, tyControls.Win32WS{$ENDIF};

type
  TTyMovingWindowTest = class(TTestCase)
  {$IFDEF LCLWin32}
  private
    FForm: TForm;
    FOther: TWinControl;
    FLog: string;
    procedure AskAboutAnother(Sender: TObject);
    procedure MoveAnother(Sender: TObject);
    procedure Note(Sender: TObject);
    { every kind of control, moved about on the form: what the LCL and the system say of each }
    function Story(AShort: Boolean): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheAnswersAreTheLclsOwn;
    procedure TestAMovedControlIsAskedAboutTheShortWay;
    procedure TestAQuestionAboutAnotherWindowIsTheLcls;
    procedure TestAMoveInsideAMoveIsAnsweredAndTheOuterOneAfterIt;
    procedure TestAWidgetsetOfTheApplicationsIsLeftAlone;
  {$ENDIF}
  end;

implementation

{$IFDEF LCLWin32}
var
  WidgetSetReady: Boolean = False;

procedure TTyMovingWindowTest.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(50, 50, 700, 500);
  FForm.Show;                         { sizes only go out to the windows of a form that shows }
  FLog := '';
end;

procedure TTyMovingWindowTest.TearDown;
begin
  TyWin32SizesAskedShort := True;
  FreeAndNil(FForm);
end;

procedure TTyMovingWindowTest.Note(Sender: TObject);
begin
  FLog := FLog + (Sender as TControl).Name + Format('%dx%d ', [TControl(Sender).ClientWidth,
    TControl(Sender).ClientHeight]);
end;

function TTyMovingWindowTest.Story(AShort: Boolean): string;
const
  cKinds: array[0..7] of TWinControlClass = (TTyPanel, TTyEdit, TTyMemo, TTyScrollBox, TTyListBox,
    TTyGroupBox, TTyPageControl, TTyScrollBar);
  cMoves: array[0..6, 0..3] of Integer = ((10, 10, 200, 100), (12, 15, 200, 100), (12, 15, 260, 90),
    (0, 0, 1, 1), (0, 0, 0, 0), (-30, -20, 300, 200), (5, 5, 180, 140));
var
  f: TForm;
  host: TTyPanel;
  c, inner: TWinControl;
  k, m: Integer;
  r: Windows.RECT;
  cr: TRect;
begin
  TyWin32SizesAskedShort := AShort;
  FLog := '';
  f := TForm.CreateNew(nil);
  try
    f.SetBounds(50, 50, 700, 500);
    host := TTyPanel.Create(f);
    host.Name := 'H';
    host.Caption := '';
    host.SetBounds(20, 20, 400, 300);
    host.Parent := f;
    host.OnResize := @Note;
    f.Show;
    for k := 0 to High(cKinds) do
    begin
      c := cKinds[k].Create(f);
      c.Name := 'C' + IntToStr(k);
      c.Parent := host;
      inner := TTyPanel.Create(f);
      inner.Name := 'I' + IntToStr(k);
      inner.Align := alClient;
      if c is TTyPageControl then
        inner.Parent := TTyPageControl(c).AddTab('a')
      else if c is TTyPanel then
        inner.Parent := c
      else
        inner.Parent := host;
      TTyPanel(inner).OnResize := @Note;
      for m := 0 to High(cMoves) do
      begin
        c.SetBounds(cMoves[m, 0], cMoves[m, 1], cMoves[m, 2], cMoves[m, 3]);
        Windows.GetWindowRect(c.Handle, @r);
        Windows.MapWindowPoints(0, host.Handle, r, 2);
        LCLIntf.GetClientRect(c.Handle, cr);
        FLog := FLog + Format('%s.%d: %d,%d %dx%d client %dx%d window %d,%d %dx%d sys %dx%d'#10,
          [c.Name, m, c.Left, c.Top, c.Width, c.Height, c.ClientWidth, c.ClientHeight, r.Left, r.Top,
           r.Right - r.Left, r.Bottom - r.Top, cr.Right, cr.Bottom]);
      end;
      host.SetBounds(20 + k, 20, 400 + 10 * k, 300 - 5 * k);
      c.Visible := False;
      c.SetBounds(1, 2, 30 + k, 40);
      FLog := FLog + Format('hidden %dx%d'#10, [c.ClientWidth, c.ClientHeight]);
      c.Visible := True;
      f.SetBounds(50, 50, 700 + 3 * k, 500);
      inner.Visible := False;
    end;
  finally
    f.Free;
    TyWin32SizesAskedShort := True;
  end;
  Result := FLog;
end;

procedure TTyMovingWindowTest.TestTheAnswersAreTheLclsOwn;
var
  long, short: string;
  n: Integer;
begin
  n := TyWin32SizesAnswered;
  long := Story(False);
  AssertEquals('all asked the LCL''s way', n, TyWin32SizesAnswered);
  short := Story(True);
  AssertTrue(Format('and then the short one: %d', [TyWin32SizesAnswered - n]),
    TyWin32SizesAnswered > n + 100);
  AssertTrue('something happened', Length(long) > 2000);
  AssertEquals('every size, client area and OnResize on the way', long, short);
end;

procedure TTyMovingWindowTest.TestAMovedControlIsAskedAboutTheShortWay;
var
  p: TTyPanel;
  n, w, h: Integer;
begin
  p := TTyPanel.Create(FForm);
  p.Parent := FForm;
  p.HandleNeeded;
  n := TyWin32SizesAnswered;
  p.SetBounds(3, 4, 111, 77);
  AssertTrue('while it is moved', TyWin32SizesAnswered > n);
  n := TyWin32SizesAnswered;
  LCLIntf.GetWindowSize(p.Handle, w, h);
  AssertEquals('not afterwards', n, TyWin32SizesAnswered);
  AssertEquals(111, w);
  AssertEquals(77, h);
end;

type
  { does something when its window tells it of its new size, that is while it is being moved }
  TSizeProbe = class(TTyPanel)
  public
    OnWindowSize: TNotifyEvent;
    procedure WndProc(var Message: TLMessage); override;
  end;

procedure TSizeProbe.WndProc(var Message: TLMessage);
begin
  { the window's word, not the one the LCL sends itself before it moves the window }
  if (Message.Msg = LM_SIZE) and ((Message.WParam and Size_SourceIsInterface) <> 0)
     and Assigned(OnWindowSize) then OnWindowSize(Self);
  inherited WndProc(Message);
end;

procedure TTyMovingWindowTest.AskAboutAnother(Sender: TObject);
var
  n, w, h: Integer;
begin
  n := TyWin32SizesAnswered;
  LCLIntf.GetWindowSize(TWinControl(Sender).Handle, w, h);
  FLog := FLog + Format('mine %dx%d short %d, ', [w, h, TyWin32SizesAnswered - n]);
  n := TyWin32SizesAnswered;
  LCLIntf.GetWindowSize(FOther.Handle, w, h);
  FLog := FLog + Format('other %dx%d short %d; ', [w, h, TyWin32SizesAnswered - n]);
end;

procedure TTyMovingWindowTest.TestAQuestionAboutAnotherWindowIsTheLcls;
var
  p: TSizeProbe;
begin
  FOther := TTyPanel.Create(FForm);
  FOther.Parent := FForm;
  FOther.SetBounds(200, 10, 90, 131);
  p := TSizeProbe.Create(FForm);
  p.Parent := FForm;
  p.SetBounds(3, 4, 50, 50);
  p.OnWindowSize := @AskAboutAnother;
  FLog := '';
  p.SetBounds(3, 4, 111, 77);
  AssertEquals('asked while the panel moved: answered for it and not for the other',
    'mine 111x77 short 1, other 90x131 short 0; ', FLog);
end;

procedure TTyMovingWindowTest.MoveAnother(Sender: TObject);
var
  n, w, h: Integer;
begin
  { to its window at once: FOther.SetBounds would wait for the layout under way }
  TWSWinControlClass(FOther.WidgetSetClass).SetBounds(FOther, 200, 10, TControl(Sender).Width, 25);
  { back in the outer move: its window is the one that is answered for again }
  n := TyWin32SizesAnswered;
  LCLIntf.GetWindowSize(TWinControl(Sender).Handle, w, h);
  FLog := FLog + Format('%dx%d short %d; ', [w, h, TyWin32SizesAnswered - n]);
end;

procedure TTyMovingWindowTest.TestAMoveInsideAMoveIsAnsweredAndTheOuterOneAfterIt;
var
  p: TSizeProbe;
begin
  FOther := TTyPanel.Create(FForm);
  FOther.Parent := FForm;
  p := TSizeProbe.Create(FForm);
  p.Parent := FForm;
  p.SetBounds(3, 4, 50, 50);
  p.OnWindowSize := @MoveAnother;
  FLog := '';
  p.SetBounds(3, 4, 111, 77);
  AssertEquals('the outer one, after the other was moved', '111x77 short 1; ', FLog);
  AssertEquals('the other one followed', 111, FOther.Width);
  AssertEquals('the panel is what it was told to be', 111, p.ClientWidth);
  AssertEquals(77, p.ClientHeight);
end;

procedure TTyMovingWindowTest.TestAWidgetsetOfTheApplicationsIsLeftAlone;
var
  before: TClass;
  p: TTyPanel;
  n: Integer;
begin
  { with the LCL's own class in its place the questions go to it, and the sizes are right }
  before := WidgetSet.ClassType;
  TyWin32TestSwapWidgetset(True);
  TyWin32TestSwapWidgetset(False);
  try
    AssertEquals('TWin32WidgetSet', WidgetSet.ClassName);
    p := TTyPanel.Create(FForm);
    p.Parent := FForm;
    p.HandleNeeded;
    n := TyWin32SizesAnswered;
    p.SetBounds(3, 4, 111, 77);
    AssertEquals(n, TyWin32SizesAnswered);
    AssertEquals(111, p.ClientWidth);
    AssertEquals('a control made later does not change it', 'TWin32WidgetSet', WidgetSet.ClassName);
  finally
    PPointer(WidgetSet)^ := Pointer(before);
  end;
end;
{$ENDIF}

initialization
  {$IFDEF LCLWin32}
  RegisterTest(TTyMovingWindowTest);
  {$ENDIF}
end.
