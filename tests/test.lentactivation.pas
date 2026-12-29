unit test.lentactivation;
{ #745, #766: a popover, the overflow window of a tool bar and the page of a minimized ribbon close
  when they lose the activation. A list, a calendar or a menu that is opened from inside takes it,
  and they went as it opened: the list was left on the screen alone.

  Real windows and the activation of the thread, off the screen: keep it off the parallel runs. }
{$mode objfpc}{$H+}
interface

uses
  Classes, SysUtils, Types, Controls, Forms, Menus, LCLType, fpcunit, testregistry,
  tyControls.Types, tyControls.Base, tyControls.Panel, tyControls.Button, tyControls.GlyphButtons,
  tyControls.DropButtons, tyControls.CalcEdit, tyControls.Edit, tyControls.ComboBox, tyControls.DateTimePicker,
  tyControls.Popover, tyControls.Popup, tyControls.PopupSurface, tyControls.ToolBarEx,
  tyControls.Ribbon, tyControls.Menu;

{$IFDEF LCLWin32}
type
  TLentActivationTest = class(TTestCase)
  private
    FForm: TForm;
    FEdit: TTyEdit;
    FPopover: TTyPopover;
    FBar: TTyToolBarEx;
    FTool, FMenuTool: TTyButton;
    FDrop: TTyDropDownButton;
    FRibbon: TTyRibbon;
    FPage: TTyRibbonPage;
    FGroups: array[0..2] of TTyRibbonGroup;
    FFly: TCustomForm;
    FCombo: TTyComboBox;
    FDate: TTyDateTimePicker;
    FMenu: TTyPopupMenu;
    FInner: TTyOpenedForm;
    FRuns, FLeft: Integer;
    FWhat, FRaised: string;
    procedure NoteException(Sender: TObject; E: Exception);
    procedure MakeTheRibbon;
    { minimized, its page in a window }
    procedure OpenThePage;
    { the window for the groups that do not fit }
    procedure OpenTheGroups;
    procedure Run(Sender: TObject);
    procedure ShowMenu(Sender: TObject);
    procedure CountLeft(Sender: TObject);
    procedure HideTheInner(Sender: TObject; Form: TCustomForm);
    procedure HideTheForm(Sender: TObject);
    procedure FreeTheBar(Sender: TObject);
    { The fly-out AKind is up and has the activation, with a combo box and a date picker in it. }
    procedure Open(AKind: Integer);
    { AWay: 0 the list, 1 the calendar, 2 a context menu. }
    procedure OpenInside(AWay: Integer);
    function InsideUp(AWay: Integer): Boolean;
    function FlyUp: Boolean;
    { Waits for the inner window and the fly-out to be up or not; alone the fly-out is active. }
    function Comes(AInside: Boolean; AWay: Integer; AFly: Boolean): Boolean;
    procedure AssertBoth(const AMsg: string; AWay: Integer);
    procedure AssertNone(const AMsg: string; AWay: Integer);
    procedure AssertOnlyTheFly(const AMsg: string; AWay: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestItStaysForWhatIsOpenedInside;
    procedure TestEscapeClosesTheInnerOneFirst;
    procedure TestAPickGivesTheActivationBack;
    procedure TestGoingElsewhereClosesBoth;
    procedure TestLeavingTheApplicationClosesBoth;
    procedure TestHiddenByTheApplicationBothGo;
    procedure TestASubmenuBelongsToItToo;
    procedure TestAPickThatHidesTheForm;
    procedure TestAPickThatFreesTheBar;
    procedure TestARibbonsWindowInARibbonsWindow;
    procedure TestTheRibbonIsFreedMeanwhile;
    procedure TestTheFormIsFreedMeanwhile;
    procedure TestACalculator;
    procedure TestAMenuBarInIt;
    procedure TestHiddenWithoutBeingClosed;
    procedure TestAToolWithAMenuInTheOverflowWindow;
    procedure TestTheListThatTypingOpensGoesFirst;
    procedure TestAnotherPopoverClosesItAsBefore;
    procedure TestADialogClosesItAsBefore;
    procedure TestOneThatStaysOnAClickAway;
    procedure TestWithoutTheActivationItGoesOnWatching;
    procedure TestItIsNotTakenBackAsTheUserLeaves;
    procedure TestNothingWatchesAfterwards;
  end;
{$ENDIF}

implementation

{$IFDEF LCLWin32}
uses
  Windows, LMessages;

const
  Kinds: array[0..3] of string = ('popover', 'overflow window', 'minimized ribbon',
    'ribbon''s groups that do not fit');
  Ways: array[0..2] of string = ('list', 'calendar', 'menu');

type
  TEditKeys = class(TTyEdit);

  { A desktop that does not give the activation back. }
  TRefusedActivation = class(TTyLentActivation)
  protected
    procedure TakeActivation; override;
  public
    Asked: Integer;
  end;

procedure TRefusedActivation.TakeActivation;
begin
  Inc(Asked);
end;

procedure Pump(AMs: Integer = 15);
var
  t: QWord;
begin
  t := GetTickCount64;
  repeat
    Forms.Application.ProcessMessages;
    Sleep(2);
  until GetTickCount64 - t >= AMs;
end;

procedure Key(AKey: Word);
begin
  Windows.SendMessage(Windows.GetFocus, WM_KEYDOWN, AKey, 0);
  Windows.SendMessage(Windows.GetFocus, WM_KEYUP, AKey, 0);
  Pump;
end;

procedure TLentActivationTest.SetUp;
begin
  Forms.Application.Initialize;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(-3500, -3500, 500, 300);
  FEdit := TTyEdit.Create(FForm);
  FEdit.Parent := FForm;
  FEdit.SetBounds(10, 200, 100, 26);
  FMenu := TTyPopupMenu.Create(FForm);
  FMenu.Items.Add(NewItem('One', 0, False, True, @Run, 0, ''));
  FMenu.Items.Add(NewSubMenu('More', 0, '', [NewItem('Two', 0, False, True, @Run, 0, '')]));
  FRuns := 0;
  FLeft := 0;
  FFly := nil;
  FRaised := '';
  Forms.Application.OnException := @NoteException;
end;

procedure TLentActivationTest.TearDown;
begin
  FreeAndNil(FForm);
  FPopover := nil;
  FBar := nil;
  FRibbon := nil;
  Pump(10);
  Forms.Application.OnException := nil;
  AssertEquals(FWhat + ': nothing is raised', '', FRaised);
end;

procedure TLentActivationTest.Run(Sender: TObject);
begin
  Inc(FRuns);
end;

procedure TLentActivationTest.ShowMenu(Sender: TObject);
begin
  FMenu.PopUp(FFly.Left + 20, FFly.Top + 20);
end;

procedure TLentActivationTest.CountLeft(Sender: TObject);
begin
  Inc(FLeft);
end;

procedure TLentActivationTest.HideTheInner(Sender: TObject; Form: TCustomForm);
begin
  if Form = FForm then FInner.Hide;
end;

procedure TLentActivationTest.HideTheForm(Sender: TObject);
begin
  FForm.Hide;
end;

procedure TLentActivationTest.FreeTheBar(Sender: TObject);
begin
  FreeAndNil(FBar);
end;

procedure TLentActivationTest.MakeTheRibbon;
var
  i: Integer;
begin
  FRibbon := TTyRibbon.Create(FForm);
  FRibbon.Parent := FForm;
  FRibbon.Align := alNone;
  FRibbon.SetBounds(0, 0, 300, 130);
  FPage := FRibbon.AddPage('Home');
  for i := 0 to High(FGroups) do
  begin
    FGroups[i] := TTyRibbonGroup.Create(FForm);
    FGroups[i].Align := alLeft;
    FGroups[i].Left := i * 200;
    FGroups[i].Width := 180;
    FGroups[i].Parent := FPage;
  end;
  FCombo.Parent := FGroups[2];
  FCombo.SetBounds(8, 10, 120, 24);
  FDate.Parent := FGroups[2];
  FDate.SetBounds(8, 40, 120, 24);
end;

procedure TLentActivationTest.OpenThePage;
begin
  FRibbon.Minimized := True;
  { a press on its tab }
  Windows.SendMessage(FRibbon.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(30, 10));
  Windows.SendMessage(FRibbon.Handle, WM_LBUTTONUP, 0, MakeLParam(30, 10));
end;

procedure TLentActivationTest.OpenTheGroups;
var
  i: Integer;
begin
  for i := 0 to FPage.ControlCount - 1 do
    if FPage.Controls[i] is TTyButton then
    begin
      TTyButton(FPage.Controls[i]).Click;
      Break;
    end;
end;

procedure TLentActivationTest.NoteException(Sender: TObject; E: Exception);
begin
  FRaised := FRaised + E.Message + ' ';
end;

procedure TLentActivationTest.Open(AKind: Integer);
var
  host: TWinControl;
  i: Integer;
begin
  TearDown;
  SetUp;
  FWhat := Kinds[AKind];
  FCombo := TTyComboBox.Create(FForm);
  FCombo.Items.CommaText := 'One,Two,Three';
  FCombo.Width := 120;
  FDate := TTyDateTimePicker.Create(FForm);
  FDate.Width := 120;
  case AKind of
    0:
      begin
        host := TTyPanel.Create(FForm);
        host.SetBounds(0, 0, 200, 90);
        host.Visible := False;
        host.Parent := FForm;
        FCombo.Parent := host;
        FCombo.SetBounds(10, 10, 120, 26);
        FDate.Parent := host;
        FDate.SetBounds(10, 45, 120, 26);
        FPopover := TTyPopover.Create(FForm);
        FPopover.Content := host;
        FForm.Show;
        Pump;
        FPopover.ShowAt(Types.Rect(FForm.Left + 20, FForm.Top + 60, FForm.Left + 120, FForm.Top + 84));
      end;
    1:
      begin
        FBar := TTyToolBarEx.Create(FForm);
        FBar.Align := alNone;
        FBar.SetBounds(0, 0, 200, 36);
        FBar.Parent := FForm;
        for i := 1 to 3 do
        begin
          FTool := TTyButton.Create(FForm);
          FTool.Width := 80;
          FTool.Left := i * 100;
          FTool.OnClick := @Run;
          FTool.Parent := FBar;
        end;
        FMenuTool := TTyButton.Create(FForm);
        FMenuTool.Width := 80;
        FMenuTool.Left := 800;
        FMenuTool.OnClick := @ShowMenu;
        FMenuTool.Parent := FBar;
        FDrop := TTyDropDownButton.Create(FForm);
        FDrop.Width := 80;
        FDrop.Left := 900;
        FDrop.Parent := FBar;
        FCombo.Left := 1000;
        FCombo.Parent := FBar;
        FDate.Left := 1200;
        FDate.Parent := FBar;
        FForm.Show;
        Pump;
        for i := 0 to FBar.ControlCount - 1 do
          if (FBar.Controls[i].Owner = FBar) and (FBar.Controls[i] is TTyGlyphButton) then
          begin
            TTyGlyphButton(FBar.Controls[i]).Click;
            Break;
          end;
      end;
  else
    MakeTheRibbon;
    FForm.Show;
    Pump;
    if AKind = 2 then
    begin
      FCombo.Parent := FGroups[0];   // one that has room
      FDate.Parent := FGroups[0];
      OpenThePage;
    end
    else
      OpenTheGroups;
  end;
  Pump;
  FFly := GetParentForm(FCombo);
  AssertTrue('setup: the combo box is in a ' + FWhat, (FFly <> nil) and (FFly <> FForm));
  Windows.SetActiveWindow(FFly.Handle);
  Pump;
  AssertTrue('setup: the ' + FWhat + ' is up and has the activation', FlyUp
    and (Screen.ActiveCustomForm = FFly));
end;

procedure TLentActivationTest.OpenInside(AWay: Integer);
begin
  case AWay of
    0: FCombo.DropDown;
    1: FDate.DroppedDown := True;
  else
    FMenu.PopUp(FFly.Left + 20, FFly.Top + 20);
  end;
  Comes(True, AWay, True);
end;

function TLentActivationTest.InsideUp(AWay: Integer): Boolean;
begin
  case AWay of
    0: Result := FCombo.DroppedDown;
    1: Result := FDate.DroppedDown;
  else
    Result := (FMenu <> nil) and (FMenu.RendererForTest <> nil) and FMenu.RendererForTest.IsOpen;
  end;
end;

function TLentActivationTest.FlyUp: Boolean;
begin
  Result := (Screen.CustomFormIndex(FFly) >= 0) and FFly.Visible;
end;

{ What comes, comes within a moment; how long that is depends on what else the machine does. }
function TLentActivationTest.Comes(AInside: Boolean; AWay: Integer; AFly: Boolean): Boolean;
var
  t: QWord;
begin
  t := GetTickCount64;
  repeat
    Pump(5);
    Result := (InsideUp(AWay) = AInside) and (FlyUp = AFly)
      and (not AFly or AInside or (Screen.ActiveCustomForm = FFly));
  until Result or (GetTickCount64 - t > 1500);
end;

procedure TLentActivationTest.AssertBoth(const AMsg: string; AWay: Integer);
begin
  if Comes(True, AWay, True) then Pump(60);   // and it stays so
  AssertTrue(Format('%s, %s: the %s is open', [FWhat, AMsg, Ways[AWay]]), InsideUp(AWay));
  AssertTrue(Format('%s, %s: and so is the window it is in', [FWhat, AMsg]), FlyUp);
end;

procedure TLentActivationTest.AssertNone(const AMsg: string; AWay: Integer);
begin
  Comes(False, AWay, False);
  AssertFalse(Format('%s, %s: it is closed', [FWhat, AMsg]), FlyUp);
  AssertFalse(Format('%s, %s: the %s as well', [FWhat, AMsg, Ways[AWay]]), InsideUp(AWay));
end;

procedure TLentActivationTest.AssertOnlyTheFly(const AMsg: string; AWay: Integer);
begin
  Comes(False, AWay, True);
  AssertFalse(Format('%s, %s: the %s is closed', [FWhat, AMsg, Ways[AWay]]), InsideUp(AWay));
  AssertTrue(Format('%s, %s: the window it was in is up', [FWhat, AMsg]), FlyUp);
  AssertTrue(Format('%s, %s: and has the activation again', [FWhat, AMsg]),
    Screen.ActiveCustomForm = FFly);
end;

procedure TLentActivationTest.TestItStaysForWhatIsOpenedInside;
var
  k, w: Integer;
begin
  for k := 0 to High(Kinds) do
    for w := 0 to High(Ways) do
    begin
      Open(k);
      OpenInside(w);
      AssertBoth('opened', w);
      AssertTrue(FWhat + ': what is in it is in it still', GetParentForm(FCombo) = FFly);
    end;
end;

procedure TLentActivationTest.TestEscapeClosesTheInnerOneFirst;
var
  k, w: Integer;
begin
  for k := 0 to High(Kinds) do
    for w := 0 to High(Ways) do
    begin
      Open(k);
      OpenInside(w);
      Key(VK_ESCAPE);
      AssertOnlyTheFly('Escape', w);
      Pump(210);   // the date picker does not open again at once
      OpenInside(w);
      AssertBoth('opened again', w);
      Key(VK_ESCAPE);
      Key(VK_ESCAPE);
      AssertNone('Escape twice', w);
    end;
end;

procedure TLentActivationTest.TestAPickGivesTheActivationBack;
var
  k: Integer;
begin
  for k := 0 to High(Kinds) do
  begin
    Open(k);
    FCombo.ItemIndex := 0;
    OpenInside(0);
    Key(VK_DOWN);
    Key(VK_RETURN);
    AssertEquals(FWhat + ': picked', 1, FCombo.ItemIndex);
    AssertOnlyTheFly('an item of the list', 0);
    OpenInside(2);
    Key(VK_DOWN);
    Key(VK_RETURN);
    AssertEquals(FWhat + ': the item has run', 1, FRuns);
    AssertOnlyTheFly('an item of the menu', 2);
    { and from then on it is as before }
    Windows.SetActiveWindow(FForm.Handle);
    AssertNone('a click away', 0);
  end;
end;

procedure TLentActivationTest.TestGoingElsewhereClosesBoth;
var
  k, w: Integer;
  other: TForm;
begin
  for k := 0 to High(Kinds) do
    for w := 0 to High(Ways) do
    begin
      Open(k);
      OpenInside(w);
      Windows.SetActiveWindow(FForm.Handle);
      Pump(30);
      AssertNone('back to the form', w);
      AssertTrue(FWhat + ': which has the activation', Screen.ActiveCustomForm = FForm);

      Open(k);
      other := TForm.CreateNew(nil);
      try
        other.SetBounds(-3000, -3500, 200, 100);
        OpenInside(w);
        other.Show;
        Pump(30);
        AssertNone('another form', w);
      finally
        other.Free;
      end;
    end;
end;

procedure TLentActivationTest.TestLeavingTheApplicationClosesBoth;
var
  k, w: Integer;
begin
  Forms.Application.IntfAppActivate;   // it need not have the foreground here
  try
    for k := 0 to High(Kinds) do
      for w := 0 to High(Ways) do
      begin
        Open(k);
        OpenInside(w);
        AssertBoth('setup', w);
        Forms.Application.IntfAppDeactivate;
        Pump(30);
        { A menu closes by the message its own window gets then, which this does not send. }
        if w < 2 then AssertNone('another application', w)
        else Comes(True, w, False);
        AssertFalse(FWhat + ', another application: it is closed', FlyUp);
        Forms.Application.IntfAppActivate;
      end;
  finally
    Forms.Application.IntfAppActivate;
  end;
end;

procedure TLentActivationTest.TestHiddenByTheApplicationBothGo;
var
  k, w: Integer;
begin
  for k := 0 to High(Kinds) do
    for w := 0 to High(Ways) do
    begin
      Open(k);
      OpenInside(w);
      if k = 0 then FPopover.Hide else (FFly as TTyPopupSurface).ClosePopup;
      Pump;
      AssertNone('hidden from code', w);
      AssertTrue(FWhat + ': what was in it is back', GetParentForm(FCombo) = FForm);
    end;
end;

procedure TLentActivationTest.TestASubmenuBelongsToItToo;
var
  k: Integer;
begin
  for k := 0 to High(Kinds) do
  begin
    Open(k);
    OpenInside(2);
    Key(VK_DOWN);
    Key(VK_DOWN);
    Key(VK_RIGHT);
    Pump(80);
    AssertBoth('the submenu open', 2);
    AssertTrue(FWhat + ': setup, it is a window of its own', (Screen.ActiveCustomForm <> FFly)
      and TyOpenedFrom(Screen.ActiveCustomForm, FFly));
    if FRuns = 0 then Key(VK_DOWN);
    Key(VK_RETURN);
    AssertEquals(FWhat + ': its item has run', 1, FRuns);
    AssertOnlyTheFly('an item of the submenu', 2);
  end;
end;

procedure TLentActivationTest.TestAPickThatHidesTheForm;
begin
  Open(1);
  FCombo.ItemIndex := 0;
  FCombo.OnChange := @HideTheForm;
  OpenInside(0);
  Key(VK_DOWN);
  Key(VK_RETURN);
  Pump(30);
  AssertFalse('setup: the form is hidden', FForm.Visible);
  AssertNone('its form is hidden', 0);
end;

procedure TLentActivationTest.TestAPickThatFreesTheBar;
begin
  Open(1);
  FCombo.ItemIndex := 0;
  FCombo.OnChange := @FreeTheBar;
  OpenInside(0);
  Key(VK_DOWN);
  Key(VK_RETURN);
  Pump(30);
  AssertNull('setup: the bar is gone', FBar);
  AssertFalse('and the window with it', FlyUp);
  { the tools are the form's: their click is their own again }
  AssertTrue('a tool is on the form', FTool.Parent = FForm);
  FRuns := 0;
  FTool.Click;
  Pump;
  AssertEquals('and runs what it did', 1, FRuns);
end;

{ The page of a minimized ribbon in one window, its groups that do not fit in a second, opened from
  the first, and a list on top. }
procedure TLentActivationTest.TestARibbonsWindowInARibbonsWindow;
var
  pageWindow: TCustomForm;

  procedure OpenAll;
  begin
    OpenThePage;
    Pump;
    pageWindow := GetParentForm(FGroups[0]);
    AssertTrue('setup: the page is in a window', (pageWindow <> FForm) and pageWindow.Visible);
    Windows.SetActiveWindow(pageWindow.Handle);
    Pump;
    OpenTheGroups;
    Pump;
    FFly := GetParentForm(FCombo);
    AssertTrue('setup: the last group is in another', (FFly <> pageWindow) and FFly.Visible);
    OpenInside(0);
    AssertBoth('opened', 0);
    AssertTrue('and the page''s window', pageWindow.Visible);
  end;

begin
  Open(3);
  (FFly as TTyPopupSurface).ClosePopup;
  Pump;
  OpenAll;
  Key(VK_ESCAPE);
  AssertOnlyTheFly('Escape', 0);
  Key(VK_ESCAPE);
  AssertNone('Escape again', 0);
  AssertTrue('the page is up yet', pageWindow.Visible);
  AssertTrue('and has the keyboard', Screen.ActiveCustomForm = pageWindow);
  AssertTrue('the group is on it', FGroups[2].Parent = FPage);
  Key(VK_ESCAPE);
  AssertFalse('Escape once more', pageWindow.Visible);
  AssertTrue('the page is on the ribbon', FPage.Parent = FRibbon);
  Pump(GetDoubleClickTime + 50);   // or the next press on the tab is a double click
  OpenAll;
  Windows.SetActiveWindow(FForm.Handle);
  AssertNone('back to the form', 0);
  Pump;
  AssertFalse('that closes the page too', pageWindow.Visible);
  AssertTrue('and all is where it was', (FPage.Parent = FRibbon) and (FGroups[2].Parent = FPage));
  AssertTrue('and the user where they went', Screen.ActiveCustomForm = FForm);
end;

{ Its page is the form's, and the window for the groups the page's: those two are still there. }
procedure TLentActivationTest.TestTheRibbonIsFreedMeanwhile;
begin
  Open(3);
  OpenInside(0);
  AssertBoth('setup', 0);
  FreeAndNil(FRibbon);
  AssertNone('the ribbon is freed', 0);
  AssertTrue('the group is on its page', FGroups[2].Parent = FPage);
end;

procedure TLentActivationTest.TestTheFormIsFreedMeanwhile;
var
  k, w: Integer;
begin
  for k := 0 to High(Kinds) do
    for w := 0 to High(Ways) do
    begin
      Open(k);
      OpenInside(w);
      AssertBoth('setup', w);
      FreeAndNil(FForm);
      Pump(60);
      AssertEquals(FWhat + ': nothing is raised', '', FRaised);
    end;
end;

{ It gives the focus to its edit as it closes: not in a window that is gone by then. }
procedure TLentActivationTest.TestACalculator;
var
  k: Integer;
  calc: TTyCalcEdit;
  p: TPoint;
begin
  for k := 0 to High(Kinds) do
  begin
    Open(k);
    calc := TTyCalcEdit.Create(FForm);
    if k = 1 then
      calc.SetBounds(FCombo.Left, FCombo.Top, FCombo.Width, FCombo.Height)
    else
      calc.SetBounds(140, 5, 100, 24);
    calc.Parent := FCombo.Parent;
    p := Types.Point(calc.Width - 10, calc.Height div 2);
    Pump;
    Windows.SendMessage(calc.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(p.x, p.y));
    Windows.SendMessage(calc.Handle, WM_LBUTTONUP, 0, MakeLParam(p.x, p.y));
    Pump(60);
    AssertTrue(FWhat + ': setup, the calculator is up', TyHasOpened(FFly) and FlyUp);
    Key(VK_ESCAPE);                     // #797
    AssertFalse(FWhat + ': Escape closes the calculator', TyHasOpened(FFly));
    AssertTrue(FWhat + ': and that only', FlyUp and calc.Focused);
    Pump(220);                          // the button does not open it again at once
    Windows.SendMessage(calc.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(p.x, p.y));
    Windows.SendMessage(calc.Handle, WM_LBUTTONUP, 0, MakeLParam(p.x, p.y));
    Pump(60);
    AssertTrue(FWhat + ': setup, it is up again', TyHasOpened(FFly) and FlyUp);
    Windows.SetActiveWindow(FForm.Handle);
    Pump(60);
    AssertEquals(FWhat + ': nothing is raised', '', FRaised);
    AssertFalse(FWhat + ': both are closed', FlyUp or TyHasOpened(FFly));
    AssertTrue(FWhat + ': the user is where they went', Screen.ActiveCustomForm = FForm);
  end;
end;

{ Its drop-down names the form the bar is on, not the one that is active. }
procedure TLentActivationTest.TestAMenuBarInIt;
var
  k: Integer;
  bar: TTyMenuBar;
  main: TMainMenu;
begin
  for k := 0 to High(Kinds) do
  begin
    Open(k);
    main := TMainMenu.Create(FForm);
    main.Items.Add(NewSubMenu('File', 0, '', [NewItem('Open', 0, False, True, @Run, 0, '')]));
    bar := TTyMenuBar.Create(FForm);
    bar.Align := alNone;
    bar.Menu := main;
    if k = 1 then
      bar.SetBounds(FCombo.Left, FCombo.Top, FCombo.Width, FCombo.Height)
    else
      bar.SetBounds(140, 5, 60, 24);
    bar.Parent := FCombo.Parent;
    Pump;
    Windows.SendMessage(bar.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(10, 10));
    Windows.SendMessage(bar.Handle, WM_LBUTTONUP, 0, MakeLParam(10, 10));
    Pump(80);
    AssertTrue(FWhat + ': the drop-down of a menu bar is open', TyHasOpened(FFly));
    AssertTrue(FWhat + ': and so is the window it is in', FlyUp);
    Windows.SetActiveWindow(FForm.Handle);
    Pump(80);
    AssertFalse(FWhat + ': back to the form, both are closed', FlyUp or TyHasOpened(FFly));
  end;
end;

{ By a program that hides the window itself; ClosePopup is not asked then. }
procedure TLentActivationTest.TestHiddenWithoutBeingClosed;
var
  k: Integer;
begin
  for k := 1 to High(Kinds) do
  begin
    Open(k);
    OpenInside(0);
    AssertBoth('setup', 0);
    FFly.Hide;
    AssertNone('hidden', 0);
  end;
end;

procedure TLentActivationTest.TestAToolWithAMenuInTheOverflowWindow;
begin
  Open(1);
  FDrop.DropDownMenu := FMenu;
  FDrop.DropDownForTest;   // a press on its arrow
  Pump(30);
  AssertBoth('the menu of a drop-down button', 2);
  Key(VK_DOWN);
  Key(VK_RETURN);
  AssertEquals('its item has run', 1, FRuns);
  AssertOnlyTheFly('an item of that', 2);
  { A click on a tool closes the window once the tool has run, but not under a menu it opened. }
  Pump(210);
  FMenuTool.Click;
  Pump(30);
  AssertBoth('a menu that a click opens', 2);
  Key(VK_ESCAPE);
  AssertOnlyTheFly('Escape in that', 2);
  FRuns := 0;
  FTool.Click;
  Pump;
  AssertEquals('a plain tool runs', 1, FRuns);
  AssertFalse('and closes the window, as before', FlyUp);
end;

{ That list never has the activation; the key goes to the field, by way of the popover. }
procedure TLentActivationTest.TestTheListThatTypingOpensGoesFirst;
var
  k, i: Integer;
  field: TTyEdit;
begin
  for k := 0 to 1 do
  begin
    Open(k);
    FCombo.Style := csDropDown;
    FCombo.Text := '';
    FCombo.SetFocus;
    Pump;
    field := nil;
    for i := 0 to FCombo.ControlCount - 1 do
      if FCombo.Controls[i] is TTyEdit then field := TTyEdit(FCombo.Controls[i]);
    Windows.SendMessage(field.Handle, WM_CHAR, Ord('T'), 0);
    Pump;
    AssertBoth('typed', 0);
    AssertTrue(FWhat + ': setup, it kept the activation', Screen.ActiveCustomForm = FFly);
    Key(VK_ESCAPE);
    AssertOnlyTheFly('Escape', 0);
    Key(VK_ESCAPE);
    AssertNone('Escape again', 0);
  end;
end;

{ Main keeps both. Here a program may count on the first one going. }
procedure TLentActivationTest.TestAnotherPopoverClosesItAsBefore;
var
  second: TTyPopover;
  c: TTyPanel;
begin
  Open(0);
  c := TTyPanel.Create(FForm);
  c.SetBounds(0, 0, 80, 40);
  c.Visible := False;
  c.Parent := FForm;
  second := TTyPopover.Create(FForm);
  second.Content := c;
  second.Target := FCombo;
  second.Show;
  Pump(30);
  AssertTrue('setup: the second one is up', second.Showing);
  Windows.SetActiveWindow(GetParentForm(c).Handle);
  Pump;
  AssertFalse('the first one is closed', FlyUp);
  AssertTrue('the second one stays', second.Showing);
end;

procedure TLentActivationTest.TestADialogClosesItAsBefore;
var
  k: Integer;
  dialog: TForm;
begin
  for k := 0 to High(Kinds) do
  begin
    Open(k);
    dialog := TForm.CreateNew(FCombo);   // not even one that a control in it owns
    dialog.SetBounds(-3000, -3500, 200, 100);
    dialog.Show;
    Pump(30);
    AssertFalse(FWhat + ': a form that is no list or menu', FlyUp);
    dialog.Free;
  end;
end;

procedure TLentActivationTest.TestOneThatStaysOnAClickAway;
begin
  Open(0);
  FPopover.CloseOnClickOutside := False;
  OpenInside(0);
  AssertBoth('it stays anyway', 0);
  Windows.SetActiveWindow(FForm.Handle);
  Pump(30);
  AssertFalse('the list goes', FCombo.DroppedDown);
  AssertTrue('the popover does not', FlyUp);
  Windows.SetActiveWindow(FFly.Handle);
  OpenInside(0);
  FPopover.Hide;
  Pump;
  AssertNone('hidden from code', 0);
end;

procedure TLentActivationTest.TestWithoutTheActivationItGoesOnWatching;
var
  fly: TForm;
  inner: TTyOpenedForm;
  lent: TRefusedActivation;
  way: Integer;
begin
  for way := 0 to 2 do
  begin
    FForm.Show;
    FLeft := 0;
    fly := TForm.CreateNew(nil);
    inner := TTyOpenedForm.CreateNew(nil);
    lent := TRefusedActivation.Create(fly, @CountLeft);
    try
      fly.SetBounds(-3300, -3300, 100, 100);
      inner.SetBounds(-3200, -3200, 100, 100);
      fly.Show;
      Pump;
      AssertFalse('nothing is opened from it yet', lent.Lend);
      inner.Opener := fly;
      inner.Show;
      Pump;
      AssertTrue('setup', Screen.ActiveCustomForm = inner);
      AssertTrue('lent', lent.Lend and lent.Lent);
      Windows.EnableWindow(fly.Handle, False);   // or the system gives it to that one
      inner.Hide;
      Pump(80);
      { or to nobody, where another program has the foreground }
      if Screen.ActiveCustomForm <> FForm then Windows.SetActiveWindow(FForm.Handle);
      Pump(80);
      Windows.EnableWindow(fly.Handle, True);
      AssertTrue('setup: the form has the activation',
        Screen.ActiveCustomForm = FForm);
      AssertTrue('it was asked for', lent.Asked > 0);
      AssertEquals('that is not the user going elsewhere', 0, FLeft);
      AssertTrue('and is watched', lent.Lent);
      case way of
        0: Windows.SendMessage(FForm.Handle, WM_LBUTTONDOWN, MK_LBUTTON, 0);
        1:
          begin
            FEdit.SetFocus;
            Windows.SendMessage(FEdit.Handle, WM_KEYDOWN, VK_A, 0);
          end;
      else
        Windows.SetActiveWindow(fly.Handle);
        Pump;
        AssertFalse('come back to it, there is nothing to watch', lent.Lent);
        AssertEquals('nobody left', 0, FLeft);
        Continue;
      end;
      Pump;
      AssertEquals('a press on the form, or a key in it, is', 1, FLeft);
      AssertFalse('and is told once', lent.Lent);
    finally
      Windows.SendMessage(FForm.Handle, WM_LBUTTONUP, 0, 0);
      lent.Free;
      inner.Free;
      fly.Free;
    end;
  end;
end;

{ With two of them open the inner one hears first that the user went elsewhere, and closes. The outer
  one has not heard yet, and asking for the activation then would take it from the user. }
procedure TLentActivationTest.TestItIsNotTakenBackAsTheUserLeaves;
var
  fly: TForm;
  lent: TRefusedActivation;
begin
  FForm.Show;
  fly := TForm.CreateNew(nil);
  FInner := TTyOpenedForm.CreateNew(nil);
  lent := TRefusedActivation.Create(fly, @CountLeft);
  try
    fly.SetBounds(-3300, -3300, 100, 100);
    FInner.SetBounds(-3200, -3200, 100, 100);
    fly.Show;
    FInner.Opener := fly;
    FInner.Show;
    Pump;
    AssertTrue('setup: lent', lent.Lend);
    Screen.AddHandlerActiveFormChanged(@HideTheInner);   // the last one added is called first
    Windows.SetActiveWindow(FForm.Handle);
    Pump;
    AssertFalse('setup: the inner one is closed', FInner.Visible);
    AssertEquals('the activation is not asked for', 0, lent.Asked);
  finally
    Screen.RemoveHandlerActiveFormChanged(@HideTheInner);
    lent.Free;
    FreeAndNil(FInner);
    fly.Free;
  end;
end;

procedure TLentActivationTest.TestNothingWatchesAfterwards;
var
  fly, other: TForm;
  inner: TTyOpenedForm;
  lent: TTyLentActivation;
begin
  FForm.Show;
  fly := TForm.CreateNew(nil);
  other := TForm.CreateNew(nil);
  inner := TTyOpenedForm.CreateNew(nil);
  lent := TTyLentActivation.Create(fly, @CountLeft);
  try
    other.SetBounds(-3000, -3500, 100, 100);
    fly.SetBounds(-3300, -3300, 100, 100);
    inner.SetBounds(-3200, -3200, 100, 100);
    fly.Show;
    inner.Opener := fly;
    inner.Show;
    Pump;
    AssertTrue('setup: lent', lent.Lend);
    lent.Finish;
    AssertFalse('the window goes', lent.Lent);
    other.Show;
    Windows.SendMessage(FForm.Handle, WM_LBUTTONDOWN, MK_LBUTTON, 0);
    Windows.SendMessage(FForm.Handle, WM_LBUTTONUP, 0, 0);
    Pump;
    AssertEquals('nothing is told any more', 0, FLeft);
    { one whose opener is gone belongs to nobody }
    AssertTrue('setup', TyOpenedFrom(inner, fly));
    FreeAndNil(lent);
    FreeAndNil(fly);
    AssertNull('its opener is gone', inner.Opener);
  finally
    lent.Free;
    inner.Free;
    other.Free;
    fly.Free;
  end;
end;

initialization
  RegisterTest(TLentActivationTest);
{$ENDIF}
end.
