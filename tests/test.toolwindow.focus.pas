unit test.toolwindow.focus;
{$mode objfpc}{$H+}

{ 工具窗口栏的可见性与焦点(spec §3.3 / §5.1 第 5 步 / §5.3),要**真句柄**:CanFocus 要求
  整条父链 Visible,SetFocus 要句柄。夹具照 test.focus.tabstop 的 TTyClickFocusTest:

  - 本单元**自带**一个 widgetset 惰性初始化开关(别共用别人的:共用会让单跑和全量给出
    不同的结果 —— 单跑时那个开关从没被别人打开过);
  - 窗体摆到 (-4000, -4000) 再 Visible := True + HandleNeeded;
  - 装一个 Application.OnException 陷阱:消息里抛出的异常没有本测试的帧可退,不接住的话
    LCL 弹模态错误框,console runner 永远卡在那里。 }

interface

uses
  {$IFDEF LCLWin32} Windows, {$ENDIF}
  Classes, SysUtils, Types, LCLType, LMessages, Controls, Forms, fpcunit, testregistry,
  tyControls.Controller, tyControls.Edit, tyControls.Button, tyControls.ToolWindows,
  tyControls.ToolWindows.Layout, test.toolwindow.window;

type
  TTyToolWindowFocusTests = class(TTestCase)
  private
    FForm: TForm;
    FCtl: TTyStyleController;
    FBar: TTyToolWindowBar;
    FWin, FWin2: TTyToolWindow;
    FEdit, FEdit2, FOutside: TTyEdit;
    FButton2: TTyButton;
    { Tab 顺序在栏**前面**的一个编辑框。没有它,「焦点去了哪」分不出是栏的 SelectNext
      挪的还是平台自己挪的:Win32 上藏掉焦点所在的窗口,LCL 把 ActiveControl 置 nil
      (customform.inc:901-910)之后,焦点并不停在窗体本身,而是落到窗体里 Tab 顺序第一个
      可聚焦的控件 —— 只有一个栏外控件时,两条路落在同一个控件上,SelectNext 删掉也绿。 }
    FBefore: TTyEdit;
    FPrevOnException: TExceptionEvent;
    FTrapped: string;
    procedure TrapException(Sender: TObject; E: Exception);
    procedure AssertNothingRaised(const AWhere: string);
    function NewEditIn(AParent: TWinControl; ATop: Integer): TTyEdit;
    { 按住第一个图标拖过阈值,捕获是真的抓着的。 }
    procedure StartCapturedDrag;
    { 抽 200 ms 消息:窗体的 OnResize 处理器是排队发的。 }
    procedure Pump;
    { 窗体上再放一条底栏,两个探针窗口(Problems、Output),当前页是后一个;抽过消息,
      对齐引擎真的摆过。 }
    function NewBottomBar(out AFirst, AActive: TProbeWindow;
      AParent: TWinControl = nil): TTyToolWindowBar;
    { 当前页上窗口 AIndex 的标签中心(当前页客户区坐标)。 }
    function BottomTabCentre(AActive: TProbeWindow; AIndex: Integer): TPoint;
  private
    { OnShow 那一刻这一页的边界。 }
    FShowRect: TRect;
    procedure RecordShow(ASender: TObject);
  private
    { #629: the user's handlers of the bottom header region stay swallowed. }
    FMouseDowns, FClicks: Integer;
    procedure RecordMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    procedure RecordClick(Sender: TObject);
    { An OnMouseDown that focuses FBefore (a control outside the bar). }
    procedure FocusBeforeOnMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    { A press and a release of AButton at P (client coordinates of AControl), real messages. }
    procedure ClickAt(AControl: TWinControl; const P: TPoint; AButton: TMouseButton = mbLeft);
    { The middle of a side window's title, and a point of its header row outside the title. }
    function TitlePoint(AWindow: TTyCustomToolWindow): TPoint;
    function HeaderSpacePoint(AWindow: TTyCustomToolWindow): TPoint;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestCollapsingMovesFocusOutOfTheWindow;
    procedure TestSwitchingMovesFocusOnlyIfItWasInside;
    procedure TestExternalVisibleTrueActivatesThroughTheBar;
    procedure TestHidingTheActivePageByVisibleMovesFocusOutToo;
    { 拖动期间的捕获计时器(spec §9.2 / §9.7)与真实的指针查询,都要真句柄。 }
    procedure TestTheCaptureTimerCancelsWhenCaptureIsLost;
    procedure TestASecondPressFreesTheCaptureTimer;
    procedure TestPointerInClientAnswersWithAHandle;
    { spec §6.2:窗体缩窄后跟着收窄、放宽后回来,ExpandedSize 不变。窗体的 OnResize 处理器
      是 QueueAsyncCall 推迟发的,而无头时 AutoSizeDelayed 连 Resize 都不走 —— 要真句柄。 }
    procedure TestNarrowingFollowsTheFormAndNeverWritesBack;
    { 底栏标签行(spec §3.6):真实的按下消息走 WndProc → WMLButtonDown(抓捕获要句柄)。 }
    procedure TestTheBottomTabRowNeverStartsAnLclDrag;
    { spec §6.4:最大化的底栏跟着窗体变高(窗体的 OnResize 排队发,要真句柄)。 }
    procedure TestAMaximizedBottomBarFollowsTheForm;
    { spec §5.3 / §14:底栏收起,焦点从当前页里搬出来(侧栏、底栏各测一次)。 }
    procedure TestCollapsingTheBottomBarMovesFocusOut;
    { spec §9.7:标签拖动的捕获在当前页上,计时器轮询的是它。 }
    procedure TestATabDragPollsTheCaptureOfTheActivePage;
    { 换主题只改了按钮尺寸 / 标签区下限 / 分隔线粗细,行高不变:当前页的操作区照样被真的挪到
      新几何上(对齐引擎要真句柄才会跑)。 }
    procedure TestAThemeChangeMovesTheBottomActions;
    { spec §5.3 / §3.7(整体审查 4):禁用含焦点的当前页,焦点照收起那一路交给栏后面的控件,
      不掉到窗体本身;焦点不在里面就不动它。 }
    procedure TestDisablingThePageWithTheFocusMovesTheFocusOut;
    { 切到聚焦不了的页(禁用的、正文里没有可聚焦控件的),焦点原来在旧页里:同收起那一路交给
      栏后面的那一个,不交给平台。 }
    procedure TestSwitchingToAPageThatCannotTakeTheFocusMovesItPastTheBar;
    { OnShow 里这一页已经在对齐引擎给它的位置上(展开、第一个窗口进了空栏):对齐引擎要真句柄。 }
    procedure TestOnShowSeesThePageWhereTheAlignerPutsIt;
    { 图标条的键盘,真消息那一半:默认 Tab 越过栏、点图标不拿焦点;TabStop 开着,Tab 落在栏上,
      方向键 / Enter / 菜单键被栏吃掉(CN_KEYDOWN / CN_KEYUP 答 1),焦点留在栏上;点图标照样
      不拿焦点(#619)。 }
    procedure TestTheStripTakesTheFocusOnlyAsATabStopAndEatsItsKeys;
    { #619:TabStop 开着,鼠标按在栏上(图标、空白、拉宽的边)从不把焦点挪到栏本身;焦点在旧页
      里就照切页的规矩带进新页,在栏外就留在原处。 }
    procedure TestWithTabStopOnAPressOnTheBarNeverTakesTheFocus;
    { #618:焦点从栏自己的内容回到栏本身(LCL 不发 CM_ENTER),焦点项照样是当前页的图标,
      焦点环重画;焦点从栏进到内容里(LCL 不发 CM_EXIT),按着的键作废。 }
    procedure TestTheStopIsTheActiveIconWhenTheFocusComesBackFromTheContent;
    procedure TestAKeyHeldWhenTheFocusGoesIntoTheContentIsDropped;
    { #629: a left press on the header of the window that is showing (title, empty header
      space) moves the focus into its content, as switching with the focus following does. }
    procedure TestAPressOnTheTitleMovesTheFocusIntoTheWindow;
    procedure TestAPressOnTheHeaderLeavesAFocusInsideTheWindowAlone;
    procedure TestAPressOnTheHeaderNeverFocusesTheActionsTheBarOrTheWindow;
    procedure TestOnlyALeftPressOnAnEnabledRunningWindowMovesTheFocus;
    procedure TestAHeaderPressKeepsTheKeyboardStopConsistent;
    procedure TestOnTheBottomBarEmptySpaceAndAClickOnTheOwnTabMoveTheFocus;
    procedure TestOnTheBottomBarTabsButtonsAndDragsLeaveTheFocusAlone;
    { The user's OnMouseDown on a side header runs first; a focus it moved is left alone. }
    procedure TestTheUsersMouseDownHandlerDecidesTheFocusFirst;
    { Header space between the title and the actions moves the focus; the free space inside the
      header actions belongs to the actions control and does not. }
    procedure TestTheGapBeforeTheActionsMovesTheFocusTheirFreeSpaceDoesNot;
    { DragMode = dmAutomatic: the LCL drag starts and the press still moves the focus; the drag
      goes on. }
    procedure TestAnLclAutoDragStillGetsThePressAndKeepsGoing;
    {$IFDEF LCLWin32}
    { The form is not the active one: the press records the content control and the real focus
      lands there once the form is activated. }
    procedure TestAPressOnAnInactiveFormFocusesTheContentOnceActivated;
    {$ENDIF}
  end;

implementation

type
  { 夹具的栏:只多数一个「整栏 Invalidate 几次」,别的都是 TTyToolWindowBar 本身。 }
  TFocusCountBar = class(TTyToolWindowBar)
  public
    Invalidates: Integer;
    procedure Invalidate; override;
  end;

procedure TFocusCountBar.Invalidate;
begin
  Inc(Invalidates);
  inherited Invalidate;
end;

var
  ToolWindowWidgetSetReady: Boolean = False;

procedure NeedToolWindowWidgetSet;
begin
  if ToolWindowWidgetSetReady then Exit;
  Forms.Application.Initialize;
  ToolWindowWidgetSetReady := True;
end;

procedure TTyToolWindowFocusTests.TrapException(Sender: TObject; E: Exception);
begin
  if FTrapped = '' then
    FTrapped := E.ClassName + ': ' + E.Message;
end;

procedure TTyToolWindowFocusTests.AssertNothingRaised(const AWhere: string);
var
  s: string;
begin
  if FTrapped = '' then Exit;
  s := FTrapped;
  FTrapped := '';
  Fail(AWhere + ' raised on the real message path: ' + s);
end;

function TTyToolWindowFocusTests.NewEditIn(AParent: TWinControl; ATop: Integer): TTyEdit;
begin
  Result := TTyEdit.Create(FForm);
  Result.Parent := AParent;
  Result.SetBounds(8, ATop, 120, 26);
end;

procedure TTyToolWindowFocusTests.SetUp;
begin
  NeedToolWindowWidgetSet;
  FTrapped := '';
  FPrevOnException := Forms.Application.OnException;
  Forms.Application.OnException := @TrapException;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(-4000, -4000, 800, 500);
  FCtl := TTyStyleController.Create(FForm);
  FBefore := NewEditIn(FForm, 8);
  FBefore.Left := 300;
  FBar := TFocusCountBar.Create(FForm);
  FBar.Parent := FForm;
  FBar.Controller := FCtl;
  FWin := TTyToolWindow.Create(FForm);
  FWin.Parent := FBar;
  FEdit := NewEditIn(FWin, 40);
  FWin2 := TTyToolWindow.Create(FForm);
  FWin2.Parent := FBar;
  FEdit2 := NewEditIn(FWin2, 40);
  { 第二页带一个操作区,里面一个按钮:TabOrder 0,Tab 顺序在正文前面。切页带焦点进来时
    要落在正文里,不是它上面(spec §5.1 第 5 步)。 }
  FButton2 := TTyButton.Create(FForm);
  FButton2.Parent := FWin2.EnsureActions;
  { 栏外面、Tab 顺序在栏**后面**的可聚焦控件:收起时 SelectNext(栏) 的去处。 }
  FOutside := NewEditIn(FForm, 8);
  FOutside.Left := 500;
  FBar.ActiveWindow := FWin;
  FForm.Visible := True;
  FForm.HandleNeeded;
  AssertTrue('前提:当前页里的编辑框聚焦得上', FEdit.CanFocus);
end;

procedure TTyToolWindowFocusTests.TearDown;
begin
  FForm.Free;
  FForm := nil;
  Forms.Application.OnException := FPrevOnException;
end;

procedure TTyToolWindowFocusTests.TestCollapsingMovesFocusOutOfTheWindow;
begin
  FEdit.SetFocus;
  AssertSame('先确认焦点真的在里面', FEdit, FForm.ActiveControl);
  FBar.Collapsed := True;
  AssertNothingRaised('Collapsed := True');
  AssertTrue('焦点不许掉到窗体本身,那样快捷键全失灵',
    (FForm.ActiveControl <> nil) and (FForm.ActiveControl <> FForm));
  AssertFalse('焦点不许留在被藏起来的窗口里', FWin.ContainsControl(FForm.ActiveControl));
  AssertSame('焦点交给 Tab 顺序里栏后面的那一个(SelectNext(栏)),不是平台随手挑的第一个',
    FOutside, FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestSwitchingMovesFocusOnlyIfItWasInside;
begin
  FEdit.SetFocus;
  AssertSame('前提:焦点在旧页里', FEdit, FForm.ActiveControl);
  FBar.ActiveWindow := FWin2;
  AssertNothingRaised('切页');
  { 删掉 FocusFirst 的话,旧页藏起来之后焦点落到 FBefore(平台挑的第一个)。 }
  AssertTrue('前提:标题行的按钮聚焦得上', FButton2.CanFocus);
  AssertSame('焦点原来在旧页里:落到新页正文里第一个可聚焦控件,不是标题行的按钮',
    FEdit2, FForm.ActiveControl);
  FOutside.SetFocus;
  AssertSame('前提:焦点在栏外', FOutside, FForm.ActiveControl);
  FBar.ActiveWindow := FWin;
  AssertSame('焦点在栏外:切页后一动不动', FOutside, FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestExternalVisibleTrueActivatesThroughTheBar;
begin
  FBar.Windows[1].Visible := True;
  AssertSame('外部把非当前页设成可见 = 激活它', FBar.Windows[1], FBar.ActiveWindow);
  AssertFalse('并且展开栏', FBar.Collapsed);
  AssertFalse('每条栏同时只显示一页', FBar.Windows[0].Visible);
  FBar.ActiveWindow.Visible := False;
  AssertTrue('把当前页设成不可见 = 收起栏', FBar.Collapsed);
  AssertSame('当前页不变', FBar.Windows[1], FBar.ActiveWindow);
  FBar.ActiveWindow.Visible := True;
  AssertFalse('对收起栏的当前页设 True = 展开', FBar.Collapsed);
  AssertTrue('它显示出来', FBar.ActiveWindow.Visible);
  FBar.Collapsed := True;
  FBar.Windows[0].Visible := True;
  AssertSame('收起着时对别的页设 True:激活它', FBar.Windows[0], FBar.ActiveWindow);
  AssertFalse('并且展开', FBar.Collapsed);
  AssertTrue('显示的是它', FBar.Windows[0].Visible);
  AssertFalse('上一页藏着', FBar.Windows[1].Visible);
end;

procedure TTyToolWindowFocusTests.TestHidingTheActivePageByVisibleMovesFocusOutToo;
begin
  FEdit.SetFocus;
  AssertSame('前提:焦点在当前页里', FEdit, FForm.ActiveControl);
  FWin.Visible := False;
  AssertNothingRaised('Visible := False');
  AssertTrue('对当前页设 False 就是收起', FBar.Collapsed);
  AssertTrue('焦点不许掉到窗体本身', (FForm.ActiveControl <> nil) and
    (FForm.ActiveControl <> FForm));
  AssertFalse('焦点不留在藏起来的窗口里', FWin.ContainsControl(FForm.ActiveControl));
  AssertSame('同一条收起的路:交给栏后面的那一个', FOutside, FForm.ActiveControl);
end;

{ --- 捕获计时器、真实指针 --------------------------------------------------------- }

type
  { 受保护的鼠标入口开出来(本单元的栏是 TTyToolWindowBar 本身,没有探针子类)。 }
  TBarCrack = class(TTyToolWindowBar);

procedure TTyToolWindowFocusTests.StartCapturedDrag;
var
  p: TPoint;
  t0: QWord;
begin
  { 先把窗体显示出来之后排着的激活 / 失活消息抽干:否则下面等计时器时,抽到的是 Application
    的失活(它也取消拖动),分不出是哪条路取消的。 }
  t0 := GetTickCount64;
  while GetTickCount64 - t0 < 300 do
  begin
    Application.ProcessMessages;
    Sleep(10);
  end;
  p := FBar.StripItemRect(0).CenterPoint;
  { 真实的按下由 WMLButtonDown 抓捕获;这里直接调 MouseDown,捕获自己抓。 }
  TBarCrack(FBar).MouseCapture := True;
  TBarCrack(FBar).MouseDown(mbLeft, [ssLeft], p.X, p.Y);
  TBarCrack(FBar).MouseMove([ssLeft], p.X, p.Y + 60);
  AssertTrue('前提:拖起来了', FBar.IsDraggingForTest);
  AssertTrue('前提:捕获确认过,计时器在', FBar.HasCaptureTimerForTest);
end;

procedure TTyToolWindowFocusTests.TestTheCaptureTimerCancelsWhenCaptureIsLost;
var
  t0: QWord;
begin
  StartCapturedDrag;
  { 弹出菜单直接 ReleaseCapture 抢走捕获 —— 只有轮询抓得到。 }
  TBarCrack(FBar).MouseCapture := False;
  AssertTrue('放掉捕获这一下本身不取消(CaptureChanged 从不取消)', FBar.IsDraggingForTest);
  t0 := GetTickCount64;
  while FBar.IsDraggingForTest and (GetTickCount64 - t0 < 3000) do
  begin
    Application.ProcessMessages;
    Sleep(10);
  end;
  AssertNothingRaised('捕获计时器');
  AssertEquals('计时器发现捕获丢了:取消', Ord(twgsCancelled), Ord(FBar.GestureStateForTest));
  AssertFalse('计时器在自己的 OnTimer 里放掉了', FBar.HasCaptureTimerForTest);
end;

procedure TTyToolWindowFocusTests.TestASecondPressFreesTheCaptureTimer;
var
  before: TCursor;
  p: TPoint;
begin
  before := Screen.RealCursor;
  StartCapturedDrag;
  p := FBar.StripItemRect(1).CenterPoint;
  TBarCrack(FBar).MouseDown(mbLeft, [ssLeft], p.X, p.Y);
  AssertFalse('松开丢了,下一次按下:计时器放掉', FBar.HasCaptureTimerForTest);
  AssertEquals('临时光标弹回', Ord(before), Ord(Screen.RealCursor));
  AssertEquals('新记录武装着', Ord(twgsArmed), Ord(FBar.GestureStateForTest));
  TBarCrack(FBar).MouseUp(mbLeft, [], p.X, p.Y);
  TBarCrack(FBar).MouseCapture := False;
end;

procedure TTyToolWindowFocusTests.TestPointerInClientAnswersWithAHandle;
var
  p, q: TPoint;
begin
  AssertTrue('前提:有句柄', FBar.HandleAllocated);
  AssertTrue('有句柄:真实实现答 True', TBarCrack(FBar).PointerInClient(p));
  q := FBar.ScreenToClient(Mouse.CursorPos);
  { 真实指针可能在两次读之间动一下;只要求落在同一个量级上(同一套坐标系)。 }
  AssertTrue('答的是本控件客户区坐标', (Abs(p.X - q.X) < 200) and (Abs(p.Y - q.Y) < 200));
end;

procedure TTyToolWindowFocusTests.Pump;
var
  t0: QWord;
begin
  t0 := GetTickCount64;
  while GetTickCount64 - t0 < 200 do
  begin
    Application.ProcessMessages;
    Sleep(5);
  end;
end;

procedure TTyToolWindowFocusTests.TestNarrowingFollowsTheFormAndNeverWritesBack;
var
  fixed, wide: Integer;
begin
  FBar.ExpandedSize := 400;
  Pump;
  fixed := FBar.StripSizePx + FBar.EdgeSizePx + 2 * FBar.ChromeInsetPx;
  wide := FBar.Width;
  AssertEquals('前提:放得下,按展开尺寸推', fixed + MulDiv(400, FBar.Font.PixelsPerInch, 96), wide);
  FForm.Width := 300;
  Pump;
  AssertNothingRaised('窗体缩窄');
  AssertTrue('前提:窗体客户区比展开尺寸窄、比下限宽', (FForm.ClientWidth < wide)
    and (FForm.ClientWidth - fixed > FBar.ContentMinPx));
  AssertEquals('窗体缩窄:内容收窄到窗体客户区里', FForm.ClientWidth, FBar.Width);
  AssertEquals('收窄不写回', 400, FBar.ExpandedSize);
  FForm.Width := 1400;
  Pump;
  AssertEquals('窗体放宽:回到展开尺寸', wide, FBar.Width);
end;

function TTyToolWindowFocusTests.NewBottomBar(out AFirst, AActive: TProbeWindow;
  AParent: TWinControl): TTyToolWindowBar;
begin
  if AParent = nil then AParent := FForm;
  Result := TTyToolWindowBar.Create(FForm);
  { 先设 Placement 再加窗口:运行时有窗口时侧 ↔ 底被忽略。 }
  Result.Placement := twpBottom;
  Result.Parent := AParent;
  Result.Controller := FCtl;
  Result.ExpandedSize := 220;
  AFirst := TProbeWindow.Create(FForm);
  AFirst.Caption := 'Problems';
  AFirst.Parent := Result;
  AActive := TProbeWindow.Create(FForm);
  AActive.Caption := 'Output';
  AActive.Parent := Result;
  Pump;
  AssertSame('前提:后加的是当前页', AActive, Result.ActiveWindow);
  AssertTrue('前提:当前页有句柄', AActive.HandleAllocated);
end;

function TTyToolWindowFocusTests.BottomTabCentre(AActive: TProbeWindow; AIndex: Integer): TPoint;
var
  g: TTyToolWindowHeaderGeom;
  i: Integer;
begin
  g := AActive.HeaderGeomAt(Rect(0, 0, AActive.ClientWidth, AActive.ClientHeight),
    AActive.Font.PixelsPerInch);
  for i := 0 to High(g.Tabs) do
    if g.Tabs[i].ItemIndex = AIndex then Exit(g.Tabs[i].ItemRect.CenterPoint);
  Fail(Format('窗口 %d 的标签没排上', [AIndex]));
  Result := Point(-1, -1);
end;

procedure TTyToolWindowFocusTests.TestTheBottomTabRowNeverStartsAnLclDrag;
var
  first, w: TProbeWindow;
  c, body: TPoint;

  function Coords(const P: TPoint): PtrInt;
  begin
    Result := PtrInt((P.Y shl 16) or (P.X and $FFFF));
  end;

begin
  NewBottomBar(first, w);
  w.DragMode := dmAutomatic;
  c := BottomTabCentre(w, 1);
  body := Point(100, w.BodyRect.Top + 40);
  AssertTrue('前提:正文那一点在窗口里', body.Y < w.ClientHeight);
  { 指针在正文里:只问指针的话,按在标签行也会起拖。 }
  w.FakePointer := True;
  w.FakePoint := body;
  { 真实的按下消息:LCL 在 WndProc 里、MouseDown 之前调 BeginAutoDrag(control.inc:2284)。 }
  w.SimulatePress(c.X, c.Y);
  w.Perform(LM_LBUTTONUP, 0, Coords(c));
  AssertNothingRaised('标签行上的按下');
  AssertEquals('标签行上按下不起 LCL 拖动', 0, w.AutoDragStarts);
  w.SimulatePress(body.X, body.Y);
  w.Perform(LM_LBUTTONUP, 0, Coords(body));
  AssertNothingRaised('正文里的按下');
  AssertEquals('正文里照常起', 1, w.AutoDragStarts);
end;

procedure TTyToolWindowFocusTests.TestAMaximizedBottomBarFollowsTheForm;
var
  b: TTyToolWindowBar;
  first, w: TProbeWindow;
  host: TBodyChild;
  h: Integer;
begin
  { 底栏单独放在一个 alClient 的宿主里:和夹具的侧栏同在窗体上的话,侧栏的 ParentResized
    会顺手重推同一父控件里的每一条栏(DeriveSiblings),底栏自己跟没跟上就看不出来了。 }
  host := TBodyChild.Create(FForm);
  host.Parent := FForm;
  host.Align := alClient;
  b := NewBottomBar(first, w, host);
  b.Maximized := True;
  Pump;
  AssertNothingRaised('最大化');
  h := b.Height;
  AssertTrue('前提:最大化的高比展开尺寸大', h > 220 + b.EdgeSizePx);
  FForm.Height := FForm.Height + 100;
  Pump;
  AssertNothingRaised('窗体拉高');
  AssertEquals('窗体高 100,最大化的底栏也高 100', h + 100, b.Height);
  AssertEquals('ExpandedSize 不变', 220, b.ExpandedSize);
end;

procedure TTyToolWindowFocusTests.TestCollapsingTheBottomBarMovesFocusOut;
var
  b: TTyToolWindowBar;
  first, w: TProbeWindow;
  inside, after: TTyEdit;
  c: TPoint;
begin
  b := NewBottomBar(first, w);
  inside := NewEditIn(w, w.HeaderHeightPx + 20);
  { Tab 顺序在底栏**后面**的一个:SelectNext(栏) 的去处。没有它的话,平台随手挑的第一个
    (FBefore)和 SelectNext 绕回来的第一个是同一个,删掉 SelectNext 也绿。 }
  after := NewEditIn(FForm, 8);
  after.Left := 650;
  Pump;
  inside.SetFocus;
  AssertSame('前提:焦点在底栏当前页里', inside, FForm.ActiveControl);
  { 点收起按钮:真实的按下 / 松开消息,收起发生在当前页自己的 MouseUp 里。 }
  c := w.HeaderGeomAt(Rect(0, 0, w.ClientWidth, w.ClientHeight),
    w.Font.PixelsPerInch).Collapse.CenterPoint;
  w.SimulatePress(c.X, c.Y);
  w.Perform(LM_LBUTTONUP, 0, PtrInt((c.Y shl 16) or (c.X and $FFFF)));
  AssertNothingRaised('点收起按钮');
  AssertTrue('收起了', b.Collapsed);
  AssertTrue('焦点不许掉到窗体本身', (FForm.ActiveControl <> nil) and
    (FForm.ActiveControl <> FForm));
  AssertFalse('焦点不留在藏起来的页里', w.ContainsControl(FForm.ActiveControl));
  AssertSame('交给 Tab 顺序里底栏后面的那一个', after, FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestATabDragPollsTheCaptureOfTheActivePage;
var
  b: TTyToolWindowBar;
  first, w: TProbeWindow;
  c: TPoint;
  t0: QWord;
begin
  b := NewBottomBar(first, w);
  c := BottomTabCentre(w, 0);
  { 真按下:WMLButtonDown 把捕获给当前页(csCaptureMouse)。 }
  w.SimulatePress(c.X, c.Y);
  AssertSame('前提:捕获在当前页上', w, GetCaptureControl);
  w.Perform(LM_MOUSEMOVE, MK_LBUTTON, PtrInt(((c.Y + 60) shl 16) or (c.X and $FFFF)));
  AssertNothingRaised('拖过阈值');
  AssertTrue('前提:拖起来了', b.IsDraggingForTest);
  AssertTrue('捕获确认过(捕获者是当前页):计时器建起来了', b.HasCaptureTimerForTest);
  { 弹出菜单直接抢走捕获 —— 只有轮询抓得到。 }
  SetCaptureControl(FOutside);
  t0 := GetTickCount64;
  while b.IsDraggingForTest and (GetTickCount64 - t0 < 3000) do
  begin
    Application.ProcessMessages;
    Sleep(10);
  end;
  AssertNothingRaised('捕获计时器');
  AssertEquals('计时器发现捕获丢了:取消', Ord(twgsCancelled), Ord(b.GestureStateForTest));
  SetCaptureControl(nil);
end;

procedure TTyToolWindowFocusTests.TestAThemeChangeMovesTheBottomActions;
var
  first, w: TProbeWindow;
  act: TTyCustomToolWindowActions;
  btn: TTyButton;

  function Geom: TTyToolWindowHeaderGeom;
  begin
    Result := w.HeaderGeomAt(Rect(0, 0, w.ClientWidth, w.ClientHeight), w.Font.PixelsPerInch);
  end;

  procedure Check(const AWhat, AOverride: string);
  var
    before: TRect;
  begin
    before := act.BoundsRect;
    FCtl.StyleOverride := AOverride;
    Pump;
    AssertNothingRaised(AWhat);
    AssertFalse(AWhat + ':操作区真的挪了', EqualRect(before, act.BoundsRect));
    AssertTrue(AWhat + ':摆在新几何给的位置', EqualRect(Geom.Actions, act.BoundsRect));
  end;

begin
  NewBottomBar(first, w);
  act := w.EnsureActions;
  btn := TTyButton.Create(FForm);
  btn.Parent := act;
  Pump;
  AssertFalse('前提:操作区排上了', IsRectEmpty(Geom.Actions));
  AssertTrue('前提:对齐引擎摆过', EqualRect(Geom.Actions, act.BoundsRect));
  Check('按钮尺寸', ':root { --toolwindow-button-size: 30px; }');
  Check('标签区下限',
    ':root { --toolwindow-button-size: 30px; --toolwindow-tab-area-min: 700px; }');
  Check('分隔线粗细(覆写层)',
    ':root { --toolwindow-button-size: 30px; --toolwindow-tab-area-min: 700px; }' +
    ' TyToolWindowSeparator { border-color: #000000; border-width: 5px; }');
end;

procedure TTyToolWindowFocusTests.TestDisablingThePageWithTheFocusMovesTheFocusOut;
begin
  FEdit.SetFocus;
  AssertSame('前提:焦点在当前页里', FEdit, FForm.ActiveControl);
  FWin.Enabled := False;
  AssertNothingRaised('Enabled := False');
  AssertTrue('焦点不许掉到窗体本身', (FForm.ActiveControl <> nil) and
    (FForm.ActiveControl <> FForm));
  AssertFalse('焦点不留在禁用的页里', FWin.ContainsControl(FForm.ActiveControl));
  AssertSame('同收起那一路:交给 Tab 顺序里栏后面的那一个', FOutside, FForm.ActiveControl);
  FWin.Enabled := True;
  FBefore.SetFocus;
  AssertSame('前提:焦点在栏外', FBefore, FForm.ActiveControl);
  FWin.Enabled := False;
  AssertSame('焦点不在里面:一动不动', FBefore, FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestSwitchingToAPageThatCannotTakeTheFocusMovesItPastTheBar;
var
  empty: TTyToolWindow;
begin
  FWin2.Enabled := False;
  FEdit.SetFocus;
  AssertSame('前提:焦点在当前页里', FEdit, FForm.ActiveControl);
  FBar.ActiveWindow := FWin2;
  AssertNothingRaised('切到禁用的页');
  AssertSame('切到禁用的页:交给 Tab 顺序里栏后面的那一个', FOutside, FForm.ActiveControl);
  FWin2.Enabled := True;
  empty := TTyToolWindow.Create(FForm);
  empty.Parent := FBar;
  FBar.ActiveWindow := FWin;
  FEdit.SetFocus;
  AssertSame('前提:焦点又在当前页里', FEdit, FForm.ActiveControl);
  FBar.ActiveWindow := empty;
  AssertNothingRaised('切到空页');
  AssertSame('切到没有可聚焦控件的页:同样交给栏后面的那一个', FOutside, FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.RecordShow(ASender: TObject);
begin
  FShowRect := TControl(ASender).BoundsRect;
end;

procedure TTyToolWindowFocusTests.TestOnShowSeesThePageWhereTheAlignerPutsIt;
var
  rb: TTyToolWindowBar;
  w: TTyToolWindow;
begin
  Pump;
  FBar.Collapsed := True;
  { 收起期间改了展开尺寸:藏着的页还停在原来那么宽。 }
  FBar.ExpandedSize := FBar.ExpandedSize + 120;
  FWin.OnShow := @RecordShow;
  FBar.Collapsed := False;
  Pump;
  AssertTrue('前提:展开后这一页在内容区里', FWin.Width > 0);
  AssertTrue('展开:OnShow 里这一页已经是对齐引擎给它的位置和尺寸',
    EqualRect(FWin.BoundsRect, FShowRect));
  rb := TTyToolWindowBar.Create(FForm);
  rb.Placement := twpRight;
  rb.Parent := FForm;
  rb.Controller := FCtl;
  Pump;
  AssertEquals('前提:空的右栏整条隐藏', 0, rb.Width);
  w := TTyToolWindow.Create(FForm);
  w.OnShow := @RecordShow;
  w.Parent := rb;
  Pump;
  AssertTrue('前提:来了窗口,这一页在内容区里', w.Width > 0);
  AssertTrue('第一个窗口进空栏:OnShow 里已经在位', EqualRect(w.BoundsRect, FShowRect));
end;

procedure TTyToolWindowFocusTests.TestTheStripTakesTheFocusOnlyAsATabStopAndEatsItsKeys;
var
  p: TPoint;

  function Coords(const APoint: TPoint): PtrInt;
  begin
    Result := PtrInt((APoint.Y shl 16) or (APoint.X and $FFFF));
  end;

begin
  p := FBar.StripItemRect(1).CenterPoint;
  { 默认(TabStop 关,已有的窗体就是这样):Tab 越过栏,点图标照常切页、不把焦点拿走。 }
  FBefore.SetFocus;
  FForm.SelectNext(FBefore, True, True);
  AssertTrue('默认:Tab 越过栏', FForm.ActiveControl <> TWinControl(FBar));
  FOutside.SetFocus;
  FBar.Perform(LM_LBUTTONDOWN, MK_LBUTTON, Coords(p));
  FBar.Perform(LM_LBUTTONUP, 0, Coords(p));
  AssertNothingRaised('点图标');
  AssertTrue('前提:这一下点击切了页', FBar.ActiveWindow = TTyCustomToolWindow(FWin2));
  AssertSame('默认:点图标不拿焦点', FOutside, FForm.ActiveControl);
  { 打开 TabStop:Tab 落在栏上,焦点项是当前页的图标。 }
  FBar.TabStop := True;
  { 运行时才打开 TabStop,LCL 把它排到 Tab 顺序的最后(SetTabStop → UpdateTabOrder):摆回
    FBefore 后面。.lfm 里设的不受这个影响,TabOrder 是照流里的值来的。 }
  FBar.TabOrder := FBefore.TabOrder + 1;
  FBefore.SetFocus;
  FForm.SelectNext(FBefore, True, True);
  AssertTrue('TabStop 开着:Tab 落在栏上', FForm.ActiveControl = TWinControl(FBar));
  AssertTrue('焦点项是当前页的图标', FBar.FocusedStop.Window = TTyCustomToolWindow(FWin2));
  { 真实的按键消息:方向键被栏吃掉(答 1,LCL 就不再拿它去把焦点挪给兄弟),焦点项挪了,
    焦点还在栏上。 }
  AssertTrue('Up 被吃掉', FBar.Perform(CN_KEYDOWN, VK_UP, 0) <> 0);
  AssertTrue('焦点项挪到上一个图标', FBar.FocusedStop.Window = TTyCustomToolWindow(FWin));
  AssertTrue('焦点没被方向键带走', FForm.ActiveControl = TWinControl(FBar));
  AssertTrue('到头了的 Up 照样吃掉', FBar.Perform(CN_KEYDOWN, VK_UP, 0) <> 0);
  AssertTrue('Left 不归它:放过', FBar.Perform(CN_KEYDOWN, VK_LEFT, 0) = 0);
  { Enter 的按下、松开都吃掉;松开时切到焦点项的窗口,焦点留在栏上。 }
  AssertTrue('Enter 按下被吃掉', FBar.Perform(CN_KEYDOWN, VK_RETURN, 0) <> 0);
  AssertTrue('按下不切', FBar.ActiveWindow = TTyCustomToolWindow(FWin2));
  AssertTrue('Enter 松开被吃掉', FBar.Perform(CN_KEYUP, VK_RETURN, 0) <> 0);
  AssertNothingRaised('Enter');
  AssertTrue('松开切到焦点项的窗口', FBar.ActiveWindow = TTyCustomToolWindow(FWin));
  AssertTrue('焦点留在栏上', FForm.ActiveControl = TWinControl(FBar));
  { 菜单键的按下、松开都吃掉:松开交给平台的话,Win32 会再补一条 WM_CONTEXTMENU。 }
  AssertTrue('菜单键按下被吃掉', FBar.Perform(CN_KEYDOWN, VK_APPS, 0) <> 0);
  AssertTrue('菜单键松开被吃掉', FBar.Perform(CN_KEYUP, VK_APPS, 0) <> 0);
  AssertNothingRaised('菜单键');
  { 栏本身拿着焦点时按在图标上:焦点留在栏上,焦点项跟到按下的那一个。(先等过防抖:同一个
    窗口 300 ms 以内的第二下点击会被丢掉,spec §9.3。) }
  Sleep(TyToolWindowClickGuardMs + 50);
  p := FBar.StripItemRect(1).CenterPoint;
  FBar.Perform(LM_LBUTTONDOWN, MK_LBUTTON, Coords(p));
  AssertTrue('栏拿着焦点时按下:焦点项是按下的那个图标',
    FBar.FocusedStop.Window = TTyCustomToolWindow(FWin2));
  FBar.Perform(LM_LBUTTONUP, 0, Coords(p));
  AssertNothingRaised('栏拿着焦点时点图标');
  AssertTrue('焦点还在栏上', FForm.ActiveControl = TWinControl(FBar));
  { TabStop 开着,焦点在栏外:按在图标上也不把焦点拿过来(#619,同 TabStop 关着)。 }
  FOutside.SetFocus;
  Sleep(TyToolWindowClickGuardMs + 50);
  p := FBar.StripItemRect(0).CenterPoint;
  FBar.Perform(LM_LBUTTONDOWN, MK_LBUTTON, Coords(p));
  AssertSame('TabStop 开着:按下也不拿焦点', FOutside, FForm.ActiveControl);
  FBar.Perform(LM_LBUTTONUP, 0, Coords(p));
  AssertNothingRaised('TabStop 开着点图标');
  AssertTrue('前提:这一下点击切了页', FBar.ActiveWindow = TTyCustomToolWindow(FWin));
  AssertSame('松开之后焦点也还在栏外', FOutside, FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestWithTabStopOnAPressOnTheBarNeverTakesTheFocus;
var
  p: TPoint;
  idx: Integer;

  function Coords(const APoint: TPoint): PtrInt;
  begin
    Result := PtrInt((APoint.Y shl 16) or (APoint.X and $FFFF));
  end;

  procedure Click(const APoint: TPoint);
  begin
    FBar.Perform(LM_LBUTTONDOWN, MK_LBUTTON, Coords(APoint));
    FBar.Perform(LM_LBUTTONUP, 0, Coords(APoint));
    { 同一个窗口 300 ms 以内的第二下是防抖丢掉的(spec §9.3)。 }
    Sleep(TyToolWindowClickGuardMs + 50);
  end;

begin
  FBar.TabStop := True;
  FBar.TabOrder := FBefore.TabOrder + 1;
  { #619 的步骤:焦点在 A 的正文里,点 B 的图标。 }
  FEdit.SetFocus;
  AssertSame('前提:焦点在 A 的正文里', FEdit, FForm.ActiveControl);
  Click(FBar.StripItemRect(1).CenterPoint);
  AssertNothingRaised('点 B 的图标');
  AssertTrue('前提:切到了 B', FBar.ActiveWindow = TTyCustomToolWindow(FWin2));
  AssertSame('焦点被带进 B 的正文,不停在图标条上', FEdit2, FForm.ActiveControl);
  { 焦点在栏外的编辑框里:点图标,焦点留在编辑框里。 }
  FOutside.SetFocus;
  Click(FBar.StripItemRect(0).CenterPoint);
  AssertTrue('前提:切到了 A', FBar.ActiveWindow = TTyCustomToolWindow(FWin));
  AssertSame('焦点在栏外:留在原处', FOutside, FForm.ActiveControl);
  { 点当前页的图标收起,焦点原来在正文里:同 TabStop 关着,交给 Tab 顺序里栏后面的那一个。 }
  FEdit.SetFocus;
  Click(FBar.StripItemRect(0).CenterPoint);
  AssertTrue('前提:收起了', FBar.Collapsed);
  AssertSame('收起:焦点交给栏后面的那一个,不是栏', FOutside, FForm.ActiveControl);
  { 图标条的空白处、拉宽的边:都不拿焦点。 }
  FBar.Collapsed := False;
  FBefore.SetFocus;
  p := Point((FBar.BarLayout.Strip.Left + FBar.BarLayout.Strip.Right) div 2,
    FBar.BarLayout.Strip.Bottom - 2);
  AssertTrue('前提:那一点是条上的空白', FBar.PartAt(p.X, p.Y, idx) = twbpNone);
  Click(p);
  AssertSame('按在条的空白处:焦点留在原处', FBefore, FForm.ActiveControl);
  p := FBar.EdgeRect.CenterPoint;
  AssertTrue('前提:那一点在拉宽的边上', FBar.PartAt(p.X, p.Y, idx) = twbpEdge);
  Click(p);
  AssertNothingRaised('按在边上');
  AssertSame('按在拉宽的边上:焦点留在原处', FBefore, FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestTheStopIsTheActiveIconWhenTheFocusComesBackFromTheContent;
var
  bar: TFocusCountBar;
begin
  bar := FBar as TFocusCountBar;
  FBar.TabStop := True;
  FBar.TabOrder := FBefore.TabOrder + 1;
  { #618 的步骤:A 是当前页,让栏拿到焦点。 }
  FBar.SetFocus;
  AssertTrue('前提:栏拿着焦点', FForm.ActiveControl = TWinControl(FBar));
  AssertTrue('前提:焦点项在 A 的图标上', FBar.FocusedStop.Window = TTyCustomToolWindow(FWin));
  { 代码里把当前页换成 B,焦点放进 B 的正文。 }
  FBar.ActiveWindow := FWin2;
  bar.Invalidates := 0;
  FEdit2.SetFocus;
  AssertSame('前提:焦点在 B 的正文里', FEdit2, FForm.ActiveControl);
  { 焦点离开栏本身:环得收掉,栏要重画。 }
  AssertTrue('焦点进到正文里:栏重画(收掉焦点环)', bar.Invalidates > 0);
  { 调栏的 SetFocus:焦点从正文回到栏本身,LCL 不发 CM_ENTER。 }
  bar.Invalidates := 0;
  FBar.SetFocus;
  AssertNothingRaised('SetFocus');
  AssertTrue('前提:焦点回到栏本身', FForm.ActiveControl = TWinControl(FBar));
  AssertTrue('焦点项在 B 的图标上,不是上一次的 A',
    FBar.FocusedStop.Window = TTyCustomToolWindow(FWin2));
  AssertTrue('焦点环画在那里:栏重画了', bar.Invalidates > 0);
  { Shift+Tab 那一路:当前页换回 A(焦点在栏上,切页不挪它),焦点进 A 的正文,再 Shift+Tab。 }
  FBar.ActiveWindow := FWin;
  AssertTrue('前提:焦点还在栏上', FForm.ActiveControl = TWinControl(FBar));
  FEdit.SetFocus;
  AssertSame('前提:焦点在 A 的正文里', FEdit, FForm.ActiveControl);
  FForm.SelectNext(FEdit, False, True);
  AssertNothingRaised('Shift+Tab');
  AssertTrue('前提:Shift+Tab 回到栏本身', FForm.ActiveControl = TWinControl(FBar));
  AssertTrue('Shift+Tab 回来:焦点项在 A 的图标上',
    FBar.FocusedStop.Window = TTyCustomToolWindow(FWin));
  { 回来时落的点是那一刻的当前页图标,之后同从栏外进来一样:栏拿着焦点时代码切页,焦点项不跟。 }
  FBar.ActiveWindow := FWin2;
  AssertTrue('前提:焦点还在栏上', FForm.ActiveControl = TWinControl(FBar));
  AssertTrue('栏拿着焦点时代码切页:焦点项留在原来那一项',
    FBar.FocusedStop.Window = TTyCustomToolWindow(FWin));
  { 焦点没在别处停过就回来(切到别的程序再切回来、模态窗口关掉):焦点项照旧。 }
  AssertTrue('前提:Down 被吃掉', FBar.Perform(CN_KEYDOWN, VK_DOWN, 0) <> 0);
  AssertTrue('前提:焦点项挪到 B 的图标', FBar.FocusedStop.Window = TTyCustomToolWindow(FWin2));
  FBar.ActiveWindow := FWin;
  FBar.Perform(LM_KILLFOCUS, 0, 0);
  FBar.Perform(LM_SETFOCUS, 0, 0);
  AssertNothingRaised('失焦再得焦');
  AssertTrue('焦点没去过别处:焦点项还是 B 的图标,不回到当前页',
    FBar.FocusedStop.Window = TTyCustomToolWindow(FWin2));
end;

procedure TTyToolWindowFocusTests.TestAKeyHeldWhenTheFocusGoesIntoTheContentIsDropped;
begin
  FBar.TabStop := True;
  FBar.SetFocus;
  AssertTrue('前提:栏拿着焦点', FForm.ActiveControl = TWinControl(FBar));
  AssertTrue('前提:焦点项是当前页的图标', FBar.FocusedStop.Window = TTyCustomToolWindow(FWin));
  AssertTrue('前提:Enter 按下被吃掉(武装)', FBar.Perform(CN_KEYDOWN, VK_RETURN, 0) <> 0);
  { 焦点进到当前页的正文里(LCL 不发 CM_EXIT),再回来。 }
  FEdit.SetFocus;
  AssertSame('前提:焦点在正文里', FEdit, FForm.ActiveControl);
  FBar.SetFocus;
  AssertTrue('前提:焦点回到栏本身', FForm.ActiveControl = TWinControl(FBar));
  AssertTrue('那一下按下作废:松开不归栏管', FBar.Perform(CN_KEYUP, VK_RETURN, 0) = 0);
  AssertNothingRaised('松开 Enter');
  AssertFalse('也没有去点当前页的图标(收起)', FBar.Collapsed);
  AssertSame('当前页没动', TTyCustomToolWindow(FWin), FBar.ActiveWindow);
end;

{ --- #629: a press on the header moves the focus into the window -------------------- }

type
  { SetDesigning is protected in TComponent. }
  TDesignCrack = class(TComponent);

function MsgPos(const P: TPoint): PtrInt;
begin
  Result := PtrInt((P.Y shl 16) or (P.X and $FFFF));
end;

procedure TTyToolWindowFocusTests.RecordMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  Inc(FMouseDowns);
end;

procedure TTyToolWindowFocusTests.RecordClick(Sender: TObject);
begin
  Inc(FClicks);
end;

procedure TTyToolWindowFocusTests.FocusBeforeOnMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  Inc(FMouseDowns);
  FBefore.SetFocus;
end;

procedure TTyToolWindowFocusTests.ClickAt(AControl: TWinControl; const P: TPoint;
  AButton: TMouseButton);
begin
  case AButton of
    mbLeft:
      begin
        AControl.Perform(LM_LBUTTONDOWN, MK_LBUTTON, MsgPos(P));
        AControl.Perform(LM_LBUTTONUP, 0, MsgPos(P));
      end;
    mbRight:
      begin
        AControl.Perform(LM_RBUTTONDOWN, MK_RBUTTON, MsgPos(P));
        AControl.Perform(LM_RBUTTONUP, 0, MsgPos(P));
      end;
    mbMiddle:
      begin
        AControl.Perform(LM_MBUTTONDOWN, MK_MBUTTON, MsgPos(P));
        AControl.Perform(LM_MBUTTONUP, 0, MsgPos(P));
      end;
  end;
end;

function TTyToolWindowFocusTests.TitlePoint(AWindow: TTyCustomToolWindow): TPoint;
var
  g: TTyToolWindowHeaderGeom;
begin
  g := AWindow.HeaderGeomAt(Rect(0, 0, AWindow.ClientWidth, AWindow.ClientHeight),
    AWindow.Font.PixelsPerInch);
  AssertFalse('precondition: the side header has a title', IsRectEmpty(g.Caption));
  Result := g.Caption.CenterPoint;
end;

function TTyToolWindowFocusTests.HeaderSpacePoint(AWindow: TTyCustomToolWindow): TPoint;
var
  g: TTyToolWindowHeaderGeom;
begin
  g := AWindow.HeaderGeomAt(Rect(0, 0, AWindow.ClientWidth, AWindow.ClientHeight),
    AWindow.Font.PixelsPerInch);
  { The leading pad of the header row: header, not title, not actions. }
  Result := Point(g.Caption.Left div 2, g.Caption.CenterPoint.Y);
  AssertTrue('precondition: a pad before the title', g.Caption.Left >= 2);
  AssertTrue('precondition: the point is in the header row',
    PtInRect(AWindow.HeaderRowRect, Result) and not PtInRect(g.Caption, Result));
end;

procedure TTyToolWindowFocusTests.TestAPressOnTheTitleMovesTheFocusIntoTheWindow;
var
  p: TPoint;
begin
  Pump;
  { The issue's steps: the focus in a control outside the bar, a click on the title. }
  FOutside.SetFocus;
  AssertSame('precondition: the focus is outside the bar', FOutside, FForm.ActiveControl);
  p := TitlePoint(FWin);
  FWin.Perform(LM_LBUTTONDOWN, MK_LBUTTON, MsgPos(p));
  AssertSame('the press on the title moves the focus into the content', FEdit,
    FForm.ActiveControl);
  FWin.Perform(LM_LBUTTONUP, 0, MsgPos(p));
  AssertNothingRaised('click on the title');
  AssertSame('and it stays there after the release', FEdit, FForm.ActiveControl);
  AssertSame('the window is still the one showing', TTyCustomToolWindow(FWin), FBar.ActiveWindow);
  AssertFalse('the bar did not collapse', FBar.Collapsed);
  { Empty header space of a window with header actions: the content, not the actions. }
  FOutside.SetFocus;
  FBar.ActiveWindow := FWin2;
  Pump;
  AssertSame('precondition: switching left the outside focus alone', FOutside, FForm.ActiveControl);
  AssertTrue('precondition: the header button can take the focus', FButton2.CanFocus);
  ClickAt(FWin2, HeaderSpacePoint(FWin2));
  AssertNothingRaised('click on empty header space');
  AssertSame('empty header space: the first control of the content, not the header button',
    FEdit2, FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestAPressOnTheHeaderLeavesAFocusInsideTheWindowAlone;
var
  second: TTyEdit;
begin
  second := NewEditIn(FWin, 80);
  Pump;
  second.SetFocus;
  AssertSame('precondition: the focus is on the second control of the content', second,
    FForm.ActiveControl);
  ClickAt(FWin, TitlePoint(FWin));
  AssertNothingRaised('click on the title');
  AssertSame('the focus already inside: it stays where it is, not on the first control',
    second, FForm.ActiveControl);
  ClickAt(FWin, HeaderSpacePoint(FWin));
  AssertSame('also for empty header space', second, FForm.ActiveControl);
  { A control of the header actions holds the focus: it keeps it too. }
  FOutside.SetFocus;
  FBar.ActiveWindow := FWin2;
  Pump;
  FButton2.SetFocus;
  AssertSame('precondition: the header button has the focus', FButton2, FForm.ActiveControl);
  ClickAt(FWin2, TitlePoint(FWin2));
  AssertNothingRaised('click on the title with the focus on the header button');
  AssertSame('the header button keeps the focus', FButton2, FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestAPressOnTheHeaderNeverFocusesTheActionsTheBarOrTheWindow;
var
  onlyActions, empty: TTyToolWindow;
  btn: TTyButton;
begin
  { Nothing focusable in the content, a button in the header actions. }
  onlyActions := TTyToolWindow.Create(FForm);
  onlyActions.Caption := 'Only actions';
  onlyActions.Parent := FBar;
  btn := TTyButton.Create(FForm);
  btn.Parent := onlyActions.EnsureActions;
  empty := TTyToolWindow.Create(FForm);
  empty.Caption := 'Empty';
  empty.Parent := FBar;
  FOutside.SetFocus;
  FBar.ActiveWindow := onlyActions;
  Pump;
  AssertSame('precondition: the focus is outside', FOutside, FForm.ActiveControl);
  AssertTrue('precondition: the header button can take the focus', btn.CanFocus);
  ClickAt(onlyActions, TitlePoint(onlyActions));
  AssertNothingRaised('click on the title of a window with nothing in its content');
  AssertSame('nothing focusable in the content: the focus stays where it was, ' +
    'not on the header actions', FOutside, FForm.ActiveControl);
  FBar.ActiveWindow := empty;
  Pump;
  ClickAt(empty, TitlePoint(empty));
  ClickAt(empty, HeaderSpacePoint(empty));
  AssertNothingRaised('click on the header of an empty window');
  AssertSame('nothing at all to focus: nothing changes', FOutside, FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestOnlyALeftPressOnAnEnabledRunningWindowMovesTheFocus;
var
  p, body: TPoint;
begin
  Pump;
  p := TitlePoint(FWin);
  FOutside.SetFocus;
  ClickAt(FWin, p, mbRight);
  AssertNothingRaised('right click on the title');
  AssertSame('right button: the focus stays', FOutside, FForm.ActiveControl);
  ClickAt(FWin, p, mbMiddle);
  AssertSame('middle button: the focus stays', FOutside, FForm.ActiveControl);
  FWin.Enabled := False;
  ClickAt(FWin, p);
  AssertNothingRaised('click on the title of a disabled window');
  AssertSame('disabled window: the focus stays', FOutside, FForm.ActiveControl);
  FWin.Enabled := True;
  FBar.Enabled := False;
  ClickAt(FWin, p);
  AssertSame('disabled bar: the focus stays', FOutside, FForm.ActiveControl);
  FBar.Enabled := True;
  TDesignCrack(FWin).SetDesigning(True, False);
  try
    ClickAt(FWin, p);
  finally
    TDesignCrack(FWin).SetDesigning(False, False);
  end;
  AssertNothingRaised('click on the title at design time');
  AssertSame('design time: the focus stays', FOutside, FForm.ActiveControl);
  body := Point(FWin.ClientWidth - 10, FWin.ClientHeight - 10);
  AssertFalse('precondition: that point is in the body, not the header',
    PtInRect(FWin.HeaderRowRect, body) or PtInRect(FEdit.BoundsRect, body));
  ClickAt(FWin, body);
  AssertNothingRaised('click on the body');
  AssertSame('a press on the body (not the header) leaves the focus alone', FOutside,
    FForm.ActiveControl);
  ClickAt(FWin, p);
  AssertSame('the same left click on the running, enabled window moves it', FEdit,
    FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestAHeaderPressKeepsTheKeyboardStopConsistent;
begin
  FBar.TabStop := True;
  FBar.TabOrder := FBefore.TabOrder + 1;
  Pump;
  { The bar holds the focus, its stop moved off the current window's icon, Enter held down. }
  FBar.SetFocus;
  AssertTrue('precondition: the bar holds the focus', FForm.ActiveControl = TWinControl(FBar));
  AssertTrue('precondition: Down is eaten', FBar.Perform(CN_KEYDOWN, VK_DOWN, 0) <> 0);
  AssertTrue('precondition: the stop is on the second icon',
    FBar.FocusedStop.Window = TTyCustomToolWindow(FWin2));
  AssertTrue('precondition: Enter down is eaten (armed)', FBar.Perform(CN_KEYDOWN, VK_RETURN, 0) <> 0);
  ClickAt(FWin, TitlePoint(FWin));
  AssertNothingRaised('click on the title with the bar holding the focus');
  AssertSame('the focus went from the bar into the content', FEdit, FForm.ActiveControl);
  FBar.SetFocus;
  AssertTrue('precondition: the focus is back on the bar', FForm.ActiveControl = TWinControl(FBar));
  AssertTrue('back on the bar: the stop is the current window''s icon again',
    FBar.FocusedStop.Window = TTyCustomToolWindow(FWin));
  AssertTrue('the Enter held before the click was dropped', FBar.Perform(CN_KEYUP, VK_RETURN, 0) = 0);
  AssertFalse('and did not collapse the bar', FBar.Collapsed);
  { The focus outside the bar before the click. }
  AssertTrue('precondition: Down is eaten', FBar.Perform(CN_KEYDOWN, VK_DOWN, 0) <> 0);
  FOutside.SetFocus;
  ClickAt(FWin, TitlePoint(FWin));
  AssertSame('from outside: the focus went into the content', FEdit, FForm.ActiveControl);
  FBar.SetFocus;
  AssertTrue('back on the bar: the stop is the current window''s icon',
    FBar.FocusedStop.Window = TTyCustomToolWindow(FWin));
end;

procedure TTyToolWindowFocusTests.TestOnTheBottomBarEmptySpaceAndAClickOnTheOwnTabMoveTheFocus;
var
  b: TTyToolWindowBar;
  first, w: TProbeWindow;
  inside: TTyEdit;
  g: TTyToolWindowHeaderGeom;
  p, c: TPoint;
  idx: Integer;
  r: TRect;
begin
  { A visible separator, so that a press on it can be made. }
  FCtl.StyleOverride := 'TyToolWindowSeparator { border-color: #000000; border-width: 5px; }';
  b := NewBottomBar(first, w);
  inside := NewEditIn(w, w.HeaderHeightPx + 20);
  Pump;
  w.OnMouseDown := @RecordMouseDown;
  w.OnClick := @RecordClick;
  FMouseDowns := 0;
  FClicks := 0;
  g := w.HeaderGeomAt(Rect(0, 0, w.ClientWidth, w.ClientHeight), w.Font.PixelsPerInch);
  { Empty space of the tab row: after the last tab. }
  p := Point((g.Tabs[High(g.Tabs)].ItemRect.Right + g.TabArea.Right) div 2,
    g.TabArea.CenterPoint.Y);
  AssertTrue('precondition: that point is empty tab row space',
    w.CallInTabRowRegion(p.X, p.Y) and (b.HeaderZoneAt(w, p.X, p.Y, idx, r) = twzNone));
  FOutside.SetFocus;
  ClickAt(w, p, mbRight);
  AssertNothingRaised('right click on empty tab row space');
  AssertSame('right button on empty tab row space: the focus stays', FOutside, FForm.ActiveControl);
  w.SimulatePress(p.X, p.Y);
  AssertSame('a press on empty tab row space moves the focus into the content', inside,
    FForm.ActiveControl);
  w.Perform(LM_LBUTTONUP, 0, MsgPos(p));
  AssertNothingRaised('click on empty tab row space');
  AssertSame('and it stays there', inside, FForm.ActiveControl);
  AssertEquals('the user''s OnMouseDown stays swallowed in the tab row', 0, FMouseDowns);
  AssertEquals('so does OnClick', 0, FClicks);
  { The current window's own tab is its title; it is also the handle of a reorder drag, so the
    focus moves on a click (release without a drag), not on the press. }
  FOutside.SetFocus;
  c := BottomTabCentre(w, 1);
  w.SimulatePress(c.X, c.Y);
  AssertSame('the press on the own tab alone does not move the focus', FOutside,
    FForm.ActiveControl);
  w.Perform(LM_LBUTTONUP, 0, MsgPos(c));
  AssertNothingRaised('click on the own tab');
  AssertSame('the click on the own tab moves the focus into the content', inside,
    FForm.ActiveControl);
  AssertSame('it is still the current window', TTyCustomToolWindow(w), b.ActiveWindow);
  AssertFalse('the bar did not collapse', b.Collapsed);
  AssertEquals('OnMouseDown still swallowed', 0, FMouseDowns);
  AssertEquals('OnClick still swallowed', 0, FClicks);
  { The separator does nothing else either. }
  AssertFalse('precondition: the separator is laid out', IsRectEmpty(g.Separator));
  FOutside.SetFocus;
  ClickAt(w, g.Separator.CenterPoint);
  AssertNothingRaised('click on the separator');
  AssertSame('a press on the separator moves the focus too', inside, FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestOnTheBottomBarTabsButtonsAndDragsLeaveTheFocusAlone;
var
  b: TTyToolWindowBar;
  first, w: TProbeWindow;
  g: TTyToolWindowHeaderGeom;
  c, d: TPoint;

  function Geom: TTyToolWindowHeaderGeom;
  begin
    Result := b.ActiveWindow.HeaderGeomAt(Rect(0, 0, b.ActiveWindow.ClientWidth,
      b.ActiveWindow.ClientHeight), b.ActiveWindow.Font.PixelsPerInch);
  end;

begin
  b := NewBottomBar(first, w);
  NewEditIn(w, w.HeaderHeightPx + 20);
  NewEditIn(first, first.HeaderHeightPx + 20);
  Pump;
  FOutside.SetFocus;
  { A drag of the own tab (reordering) does only that. }
  c := BottomTabCentre(w, 1);
  { The leading edge of the first tab: the drop slot before it. }
  g := Geom;
  d := Point(g.Tabs[0].ItemRect.Left + 2, c.Y);
  AssertEquals('precondition: the first laid out tab is the first window', 0, g.Tabs[0].ItemIndex);
  w.SimulatePress(c.X, c.Y);
  w.Perform(LM_MOUSEMOVE, MK_LBUTTON, MsgPos(d));
  AssertTrue('precondition: the own tab is being dragged', b.IsDraggingForTest);
  AssertSame('starting the drag leaves the focus alone', FOutside, FForm.ActiveControl);
  w.Perform(LM_LBUTTONUP, 0, MsgPos(d));
  AssertNothingRaised('drag of the own tab');
  AssertSame('precondition: the drag reordered the tabs', TTyCustomToolWindow(w), b.Windows[0]);
  AssertSame('dropping it leaves the focus alone', FOutside, FForm.ActiveControl);
  { Maximize. }
  ClickAt(w, Geom.Maximize.CenterPoint);
  AssertNothingRaised('click on maximize');
  AssertTrue('precondition: maximized', b.Maximized);
  AssertSame('maximize leaves the focus alone', FOutside, FForm.ActiveControl);
  ClickAt(w, Geom.Maximize.CenterPoint);
  AssertFalse('precondition: restored', b.Maximized);
  AssertSame('restore leaves the focus alone', FOutside, FForm.ActiveControl);
  { Another window's tab: switches; the focus was outside, so it stays outside. }
  ClickAt(w, BottomTabCentre(w, b.IndexOfWindow(first)));
  AssertNothingRaised('click on another tab');
  AssertSame('precondition: switched', TTyCustomToolWindow(first), b.ActiveWindow);
  AssertSame('another tab: the focus stays outside, as before', FOutside, FForm.ActiveControl);
  { Right button on the own tab. }
  ClickAt(first, BottomTabCentre(first, b.IndexOfWindow(first)), mbRight);
  AssertNothingRaised('right click on the own tab');
  AssertSame('right button on the own tab: the focus stays', FOutside, FForm.ActiveControl);
  { Collapse. }
  ClickAt(first, Geom.Collapse.CenterPoint);
  AssertNothingRaised('click on collapse');
  AssertTrue('precondition: collapsed', b.Collapsed);
  AssertSame('collapse leaves the focus alone', FOutside, FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestTheUsersMouseDownHandlerDecidesTheFocusFirst;
var
  p: TPoint;
begin
  Pump;
  p := TitlePoint(FWin);
  { A handler that does not touch the focus: the press still moves it into the content. }
  FWin.OnMouseDown := @RecordMouseDown;
  FMouseDowns := 0;
  FOutside.SetFocus;
  ClickAt(FWin, p);
  AssertNothingRaised('click with a handler that leaves the focus alone');
  AssertEquals('precondition: the handler ran', 1, FMouseDowns);
  AssertSame('a handler that leaves the focus alone: it goes into the content', FEdit,
    FForm.ActiveControl);
  { A handler that moves the focus itself: its choice stands. }
  FWin.OnMouseDown := @FocusBeforeOnMouseDown;
  FMouseDowns := 0;
  FOutside.SetFocus;
  ClickAt(FWin, p);
  AssertNothingRaised('click with a handler that moves the focus');
  AssertEquals('precondition: the handler ran', 1, FMouseDowns);
  AssertSame('the handler moved the focus: the press leaves it there', FBefore,
    FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestTheGapBeforeTheActionsMovesTheFocusTheirFreeSpaceDoesNot;
var
  b: TTyToolWindowBar;
  first, w: TProbeWindow;
  act: TTyCustomToolWindowActions;
  btn: TTyButton;
  g: TTyToolWindowHeaderGeom;
  p: TPoint;

  { A point of the actions control that none of its children covers (its leading pad). }
  function FreeSpaceOf(AActions: TTyCustomToolWindowActions; AButton: TControl): TPoint;
  begin
    Result := Point(AButton.Left div 2, AActions.ClientHeight div 2);
    AssertTrue('precondition: the actions control has free space before its button',
      AButton.Left >= 2);
    AssertFalse('precondition: the point is not on the button', PtInRect(AButton.BoundsRect, Result));
  end;

begin
  { Side bar: FWin2 has a header button. }
  FOutside.SetFocus;
  FBar.ActiveWindow := FWin2;
  Pump;
  g := FWin2.HeaderGeomAt(Rect(0, 0, FWin2.ClientWidth, FWin2.ClientHeight),
    FWin2.Font.PixelsPerInch);
  AssertTrue('precondition: a gap between the title and the actions',
    g.Actions.Left - g.Caption.Right >= 2);
  p := Point((g.Caption.Right + g.Actions.Left) div 2, g.Caption.CenterPoint.Y);
  ClickAt(FWin2, p);
  AssertNothingRaised('click between the title and the actions');
  AssertSame('header space between the title and the actions: the focus goes into the content',
    FEdit2, FForm.ActiveControl);
  act := FWin2.Actions;
  AssertTrue('precondition: the actions control fills the actions area',
    EqualRect(act.BoundsRect, g.Actions));
  FOutside.SetFocus;
  ClickAt(act, FreeSpaceOf(act, FButton2));
  AssertNothingRaised('click on the free space of the side actions');
  AssertSame('side bar: free space of the header actions leaves the focus alone', FOutside,
    FForm.ActiveControl);
  { Bottom bar: the actions sit right of the tabs, outside the tab row region. }
  b := NewBottomBar(first, w);
  NewEditIn(w, w.HeaderHeightPx + 20);
  act := w.EnsureActions;
  btn := TTyButton.Create(FForm);
  btn.Parent := act;
  Pump;
  g := w.HeaderGeomAt(Rect(0, 0, w.ClientWidth, w.ClientHeight), w.Font.PixelsPerInch);
  AssertTrue('precondition: the bottom actions control fills the actions area',
    EqualRect(act.BoundsRect, g.Actions));
  AssertSame('precondition: the bottom window is showing', TTyCustomToolWindow(w), b.ActiveWindow);
  FOutside.SetFocus;
  ClickAt(act, FreeSpaceOf(act, btn));
  AssertNothingRaised('click on the free space of the bottom actions');
  AssertSame('bottom bar: free space of the header actions leaves the focus alone', FOutside,
    FForm.ActiveControl);
end;

procedure TTyToolWindowFocusTests.TestAnLclAutoDragStillGetsThePressAndKeepsGoing;
var
  p: TPoint;
begin
  Pump;
  p := TitlePoint(FWin);
  FOutside.SetFocus;
  FWin.DragMode := dmAutomatic;
  try
    FWin.Perform(LM_LBUTTONDOWN, MK_LBUTTON, MsgPos(p));
    try
      AssertTrue('precondition: the press started the LCL drag (DragImmediate)', FWin.Dragging);
      AssertSame('the press still reaches MouseDown and moves the focus into the content', FEdit,
        FForm.ActiveControl);
      Application.ProcessMessages;
      AssertTrue('moving the focus did not end the drag', FWin.Dragging);
    finally
      if FWin.Dragging then FWin.EndDrag(False);
      FWin.Perform(LM_LBUTTONUP, 0, MsgPos(p));
    end;
  finally
    FWin.DragMode := dmManual;
  end;
  AssertNothingRaised('LCL drag from the header');
  AssertFalse('the drag is over', FWin.Dragging);
end;

{$IFDEF LCLWin32}
procedure TTyToolWindowFocusTests.TestAPressOnAnInactiveFormFocusesTheContentOnceActivated;
var
  other: TForm;
  otherEdit: TTyEdit;
  p: TPoint;
begin
  Pump;
  FOutside.SetFocus;
  other := TForm.CreateNew(nil);
  try
    other.SetBounds(-3000, -3000, 300, 200);
    otherEdit := TTyEdit.Create(other);
    otherEdit.Parent := other;
    other.Visible := True;
    other.HandleNeeded;
    { The thread's active window, never the foreground: a disconnected remote session has none. }
    Windows.SetActiveWindow(other.Handle);
    Pump;
    otherEdit.SetFocus;
    Pump;
    AssertTrue('precondition: the other form is the active window',
      Windows.GetActiveWindow = other.Handle);
    AssertSame('precondition: the outside control is still the form''s active control',
      TWinControl(FOutside), FForm.ActiveControl);
    p := TitlePoint(FWin);
    ClickAt(FWin, p);
    AssertNothingRaised('click on the title of an inactive form');
    AssertSame('the content control is recorded as the form''s active control', FEdit,
      FForm.ActiveControl);
    Windows.SetActiveWindow(FForm.Handle);
    Pump;
    AssertTrue('precondition: the form is the active window', Windows.GetActiveWindow = FForm.Handle);
    AssertTrue('once the form is active the real focus is in the content',
      Windows.GetFocus = FEdit.Handle);
  finally
    other.Free;
  end;
end;
{$ENDIF}

initialization
  RegisterTest(TTyToolWindowFocusTests);
end.
