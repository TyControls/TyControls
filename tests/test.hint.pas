unit test.hint;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, fpcunit, testregistry, tyControls.Hint,
  {$IFDEF LCLWin32} Windows, LMessages, tyControls.PlatformWS, tyControls.Popover, {$ENDIF}
  Controls, Forms, Graphics, StdCtrls, ExtCtrls, tyControls.Types, tyControls.Popup,
  {$IFNDEF LCLWin32} tyControls.Popover, {$ENDIF}
  tyControls.Controller, tyControls.Edit, tyControls.BalloonHint, tyControls.Notification;

type
  THintTest = class(TTestCase)
  published
    procedure ContentRectAddsPaddingAllSides;
    procedure ContentRectZeroPadding;
  end;

implementation

procedure THintTest.ContentRectAddsPaddingAllSides;
var
  R: TRect;
begin
  // text 40x12, padding L=3 T=2 R=5 B=4  ->  48 x 18
  R := TyHintContentRect(40, 12, 3, 2, 5, 4);
  AssertEquals('left', 0, R.Left);
  AssertEquals('top', 0, R.Top);
  AssertEquals('width', 40 + 3 + 5, R.Right);
  AssertEquals('height', 12 + 2 + 4, R.Bottom);
end;

procedure THintTest.ContentRectZeroPadding;
var
  R: TRect;
begin
  R := TyHintContentRect(30, 10, 0, 0, 0, 0);
  AssertEquals('width', 30, R.Right);
  AssertEquals('height', 10, R.Bottom);
end;


type
  { #178: the hint wraps at MaxWidth; a balloon hint and a toast leave the focus where it was. }
  THint178Test = class(TTestCase)
  published
    procedure TestMaxWidthWrapsTheHint;
  end;

  TPassive178Test = class(TTestCase)
  private
    FForm: TForm;
    FEdit: TTyEdit;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestABalloonHintLeavesTheFocus;
    procedure TestANotificationLeavesTheFocus;
  end;

  { #815: whose look a hint has. The hints are those LCL shows, and what is compared is the
    colour of the window it has made. }
  THintControllerTest = class(TTestCase)
  private
    FForms: array[0..2] of TForm;
    FLabels: array[0..2] of TLabel;
    FRed, FBlue: TTyStyleController;
    FPause: Integer;
    function NewLook(const AColour: string): TTyStyleController;
    function NewHint(AOwner: TComponent; AController: TTyStyleController): TTyHint;
    function LookOf(AWindow: THintWindow): string;
    { the look of the hint of AControl }
    function Look(AControl: TControl): string;
    function DefaultLook: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAHintHasTheLookOfItsForm;
    procedure TestAFormWithoutOneHasTheLastLook;
    procedure TestWhatIsFreedIsForgotten;
    procedure TestWithoutAControllerNothingChanges;
    procedure TestTheHintsOfAFrame;
    procedure TestTheTipAControlShowsItself;
    procedure TestTheHintsInAWindowThatWasOpened;
    procedure TestTheComponentGoesWhileItsHintIsUp;
  end;

var
  Passive178WidgetSet: Boolean = False;

procedure THint178Test.TestMaxWidthWrapsTheHint;
var w: TTyHintWindow; one, wrapped: TRect; s: string;
begin
  w := TTyHintWindow.Create(nil);
  try
    s := 'one two three four five six seven eight nine ten eleven twelve';
    one := w.CalcHintRect(0, s, nil);
    wrapped := w.CalcHintRect(120, s, nil);
    AssertTrue(Format('setup: on one line it is wider than 120 (%d)', [one.Right - one.Left]),
      one.Right - one.Left > 120);
    AssertTrue(Format('MaxWidth holds it to 120 (%d)', [wrapped.Right - wrapped.Left]),
      wrapped.Right - wrapped.Left <= 120);
    AssertTrue('on more lines', wrapped.Bottom - wrapped.Top > one.Bottom - one.Top);
    AssertTrue(Format('filling the width it was given, not a word a line (%d)',
      [wrapped.Right - wrapped.Left]), wrapped.Right - wrapped.Left > 70);
    wrapped := w.CalcHintRect(120, '提示文字没有空格也要能在最大宽度处折行显示出来才行', nil);
    AssertTrue(Format('CJK wraps too (%d)', [wrapped.Right - wrapped.Left]),
      wrapped.Right - wrapped.Left <= 120);
  finally
    w.Free;
  end;
end;

{ ---------------------------------------------------------- the controller of a hint --- }

procedure THintControllerTest.SetUp;
var
  i: Integer;
begin
  if not Passive178WidgetSet then
  begin
    Forms.Application.Initialize;
    Passive178WidgetSet := True;
  end;
  FPause := Application.HintPause;
  Application.HintPause := 0;
  FRed := NewLook('#FF0000');
  FBlue := NewLook('#0000FF');
  for i := 0 to 2 do
  begin
    FForms[i] := TForm.CreateNew(nil);
    FForms[i].SetBounds(40, 40 + i * 140, 200, 100);
    FLabels[i] := TLabel.Create(FForms[i]);
    FLabels[i].AutoSize := False;
    FLabels[i].Parent := FForms[i];
    FLabels[i].SetBounds(10, 10, 100, 40);
    FLabels[i].Hint := 'what it does';
    FLabels[i].ShowHint := True;
    FForms[i].Show;
  end;
end;

procedure THintControllerTest.TearDown;
var
  i: Integer;
begin
  Application.ShowHint := False;       { LCL frees its window }
  Application.ShowHint := True;
  Application.HintPause := FPause;
  for i := 0 to 2 do FreeAndNil(FForms[i]);
  FreeAndNil(FRed);
  FreeAndNil(FBlue);
end;

function THintControllerTest.NewLook(const AColour: string): TTyStyleController;
begin
  Result := TTyStyleController.Create(nil);
  Result.LoadThemeCss('TyHint { background: ' + AColour + '; color: #FFFFFF; padding: 6px;'
    + ' border-width: 0px; border-radius: 0px; }');
end;

function THintControllerTest.NewHint(AOwner: TComponent; AController: TTyStyleController): TTyHint;
begin
  Result := TTyHint.Create(AOwner);
  Result.Controller := AController;
end;

function ColourName(AColour: TColor): string;
begin
  case AColour of
    clRed: Result := 'red';
    clBlue: Result := 'blue';
  else
    Result := ColorToString(AColour);
  end;
end;

function THintControllerTest.LookOf(AWindow: THintWindow): string;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(AWindow.Width, AWindow.Height);
    AWindow.PaintTo(bmp.Canvas, 0, 0);
    Result := ColourName(bmp.Canvas.Pixels[AWindow.Width div 2, 2]);
  finally
    bmp.Free;
  end;
end;

function THintControllerTest.Look(AControl: TControl): string;
var
  i, n: Integer;
begin
  Application.CancelHint;
  AControl.Parent.BringToFront;
  for n := 1 to 50 do
  begin
    { a window that was just put up is not found under the pointer at once }
    Application.ActivateHint(AControl.ClientToScreen(Classes.Point(AControl.Width div 2,
      AControl.Height div 2)));
    for i := 0 to Application.ComponentCount - 1 do
      if (Application.Components[i] is THintWindow)
        and THintWindow(Application.Components[i]).Visible then
        Exit(LookOf(THintWindow(Application.Components[i])));
    Application.ProcessMessages;
    Sleep(10);
  end;
  Result := 'no hint';
end;

function THintControllerTest.DefaultLook: string;
begin
  Result := ColourName(TyColorToLCL(
    TyDefaultController.Model.ResolveStyle('TyHint', '', []).Background.Color));
end;

{ Every form has one, as applications have them; the forms are made at the start, one after the
  other. }
procedure THintControllerTest.TestAHintHasTheLookOfItsForm;
begin
  NewHint(FForms[0], FRed);
  NewHint(FForms[1], FBlue);
  AssertEquals('the first form', 'red', Look(FLabels[0]));
  AssertEquals('the second one', 'blue', Look(FLabels[1]));
  AssertEquals('and the first one again', 'red', Look(FLabels[0]));
end;

procedure THintControllerTest.TestAFormWithoutOneHasTheLastLook;
var
  second: TTyHint;
  owned: TForm;
begin
  NewHint(FForms[0], FRed);
  AssertEquals('the only one there is', 'red', Look(FLabels[2]));
  second := NewHint(FForms[1], FBlue);
  AssertEquals('the one that came last', 'blue', Look(FLabels[2]));
  second.Active := False;
  AssertEquals('the one that is active', 'red', Look(FLabels[2]));
  AssertEquals('on its own form too', 'red', Look(FLabels[1]));
  second.Active := True;
  AssertEquals('active again', 'blue', Look(FLabels[2]));
  { a form that another one owns goes by that one }
  owned := TForm.CreateNew(FForms[0]);
  owned.SetBounds(300, 40, 200, 100);
  FLabels[2].Parent := owned;
  owned.Show;
  AssertEquals('of a form with one', 'red', Look(FLabels[2]));
  FLabels[2].Parent := FForms[2];
end;

procedure THintControllerTest.TestWhatIsFreedIsForgotten;
var
  first, second: TTyHint;
  was: THintWindowClass;
begin
  was := HintWindowClass;
  AssertFalse('setup: LCL''s own', was.InheritsFrom(TTyHintWindow));
  first := NewHint(FForms[0], FRed);
  second := NewHint(FForms[1], FBlue);
  AssertEquals('setup', 'blue', Look(FLabels[1]));
  second.Free;
  AssertEquals('the component', 'red', Look(FLabels[1]));
  FreeAndNil(FRed);
  AssertEquals('the controller', DefaultLook, Look(FLabels[0]));
  first.Free;
  AssertTrue('the last one: LCL''s hints are back', HintWindowClass = was);
end;

procedure THintControllerTest.TestWithoutAControllerNothingChanges;
begin
  NewHint(FForms[1], FBlue);
  NewHint(FForms[0], nil);
  AssertTrue('setup: the default look is another one', (DefaultLook <> 'red')
    and (DefaultLook <> 'blue'));
  AssertEquals('the form of the one without', DefaultLook, Look(FLabels[0]));
  AssertEquals('a form with none', DefaultLook, Look(FLabels[2]));
  AssertEquals('the other one', 'blue', Look(FLabels[1]));
end;

procedure THintControllerTest.TestTheHintsOfAFrame;
var
  frame: TFrame;
begin
  NewHint(FForms[0], FRed);
  frame := TFrame.Create(FForms[0]);
  frame.Parent := FForms[0];
  frame.SetBounds(0, 0, 150, 80);
  FLabels[1].Parent := frame;
  NewHint(frame, FBlue);
  AssertEquals('on the frame', 'blue', Look(FLabels[1]));
  FLabels[1].Parent := FForms[0];
  FLabels[1].SetBounds(155, 10, 40, 40);       { beside it }
  AssertEquals('on its form', 'red', Look(FLabels[1]));
end;

{ A grid whose thumb is dragged and a track bar make a window of their own. }
procedure THintControllerTest.TestTheTipAControlShowsItself;
var
  i: Integer;
  w: THintWindow;
begin
  NewHint(FForms[0], FRed);
  NewHint(FForms[1], FBlue);
  for i := 0 to 1 do
  begin
    w := HintWindowClass.Create(FLabels[i]);
    w.ActivateHint(w.CalcHintRect(300, 'row 7', nil), 'row 7');
    if i = 0 then AssertEquals('on the first form', 'red', LookOf(w))
    else AssertEquals('on the second form', 'blue', LookOf(w));
  end;
end;

{ A popover, a drop-down and what is opened from inside them belong to the form they came from,
  whichever component was activated last. }
procedure THintControllerTest.TestTheHintsInAWindowThatWasOpened;
var
  pop: TTyPopover;
  content: TPanel;
  drop: TTyDropdownPopup;
  menu: TTyOpenedForm;
begin
  NewHint(FForms[0], FRed);
  NewHint(FForms[1], FBlue);
  content := TPanel.Create(FForms[0]);
  content.Parent := FForms[0];
  content.SetBounds(0, 0, 160, 80);
  FLabels[2].Parent := content;
  pop := TTyPopover.Create(FForms[0]);
  pop.Content := content;
  pop.ShowFor(FLabels[0]);
  try
    AssertTrue('setup: the popover is up', content.Parent <> FForms[0]);
    AssertEquals('in a popover', 'red', Look(FLabels[2]));
  finally
    pop.Hide;
    Application.ProcessMessages;
  end;
  { a window opened from a window that was opened }
  drop := TTyDropdownPopup.Create;
  menu := TTyOpenedForm.CreateNew(nil);
  try
    drop.SetContent(content);
    drop.Popup(FLabels[0], 160, 80);
    AssertEquals('in a drop-down', 'red', Look(FLabels[2]));
    menu.BorderStyle := bsNone;
    menu.Opener := GetParentForm(content);
    menu.SetBounds(300, 300, 200, 100);
    FLabels[2].Parent := menu;
    menu.Show;
    AssertEquals('one further', 'red', Look(FLabels[2]));
    menu.Opener := FForms[1];
    AssertEquals('from the other form', 'blue', Look(FLabels[2]));
    { nothing keeps two windows from naming each other }
    menu.Opener := menu;
    AssertEquals('from nowhere: the last one', 'blue', Look(FLabels[2]));
  finally
    FLabels[2].Parent := FForms[2];
    menu.Free;
    drop.Close;
    content.Parent := FForms[0];
    drop.Free;
  end;
end;

{ The window LCL has made stays up, and the system may ask it to paint. }
procedure THintControllerTest.TestTheComponentGoesWhileItsHintIsUp;
var
  own: TTyHint;
  w: THintWindow;
  i: Integer;
begin
  own := NewHint(FForms[0], FRed);
  NewHint(FForms[1], FBlue);
  AssertEquals('setup', 'red', Look(FLabels[0]));
  w := nil;
  for i := 0 to Application.ComponentCount - 1 do
    if Application.Components[i] is THintWindow then w := THintWindow(Application.Components[i]);
  AssertTrue('setup: it is up', (w <> nil) and w.Visible);
  own.Controller := nil;
  own.Free;
  AssertEquals('the one that is left', 'blue', LookOf(w));
end;

procedure TPassive178Test.SetUp;
begin
  if not Passive178WidgetSet then
  begin
    Forms.Application.Initialize;
    Passive178WidgetSet := True;
  end;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(-4000, -4000, 400, 300);   // off screen, but shown: the focus needs it
  FEdit := TTyEdit.Create(FForm);
  FEdit.Parent := FForm;
  FEdit.SetBounds(10, 10, 150, 24);
  FForm.Show;
  Forms.Application.ProcessMessages;
  FEdit.SetFocus;
  Forms.Application.ProcessMessages;
end;

procedure TPassive178Test.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TPassive178Test.TestABalloonHintLeavesTheFocus;
var b: TTyBalloonHint;
begin
  AssertSame('setup: the edit has the focus', FEdit, Screen.ActiveControl);
  b := TTyBalloonHint.Create(nil);
  try
    b.Title := 'Note';
    b.Description := 'A balloon';
    b.HideInterval := 0;
    b.ShowFor(FEdit);
    Forms.Application.ProcessMessages;
    AssertSame('the edit still has the focus', FEdit, Screen.ActiveControl);
    AssertSame('in its form', TCustomForm(FForm), Screen.ActiveCustomForm);
    b.HideHint;
  finally
    b.Free;
  end;
end;

procedure TPassive178Test.TestANotificationLeavesTheFocus;
var n: TTyNotification;
begin
  AssertSame('setup: the edit has the focus', FEdit, Screen.ActiveControl);
  n := TTyNotification.Create(nil);
  try
    n.Title := 'Saved';
    n.Duration := 0;
    n.Show;
    Forms.Application.ProcessMessages;
    AssertSame('the edit still has the focus', FEdit, Screen.ActiveControl);
    AssertSame('in its form', TCustomForm(FForm), Screen.ActiveCustomForm);
    n.Hide;
  finally
    n.Free;
  end;
end;

{$IFDEF LCLWin32}
type
  { #615: a window shown through TyShowPassive is never activated, not even for a moment. #178
    only looked at where the focus ended up, which was right while the card took the activation
    and handed it back -- long enough for an open popover to see a click away and close. These
    count the deactivations themselves: the form's OnDeactivate (what a popover listens to) and
    every WM_ACTIVATE(WA_INACTIVE) that reaches its window. Real windows and the foreground:
    keep it off the parallel runs. }
  TPassiveActivation615Test = class(TTestCase)
  private
    FForm: TForm;
    FEdit: TTyEdit;
    FPanel: TWinControl;
    FDeactivations: Integer;
    procedure FormDeactivate(Sender: TObject);
    procedure TakeForeground;
    function Deactivations: Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestANotificationNeverDeactivatesTheActiveForm;
    procedure TestABalloonHintNeverDeactivatesTheActiveForm;
    procedure TestAnOpenPopoverStaysOpenWhenACardAppears;
    procedure TestAPassiveWindowComesToTheFrontOnlyWhenAsked;
    procedure TestAPassiveWindowIsScaledToItsMonitorAsShowScalesIt;
  end;

  TActivationCountingForm = class(TForm)
  public
    Inactive: Integer;
    procedure WMActivate(var Message: TLMActivate); message LM_ACTIVATE;
  end;

procedure TActivationCountingForm.WMActivate(var Message: TLMActivate);
begin
  if Message.Active = WA_INACTIVE then Inc(Inactive);
  inherited;
end;

{ The card's window, which TTyNotification keeps to itself: the one on Screen. }
function NoteWindow: TCustomForm;
var i: Integer;
begin
  Result := nil;
  for i := 0 to Screen.CustomFormCount - 1 do
    if Screen.CustomForms[i] is TTyNotificationWindow then Exit(Screen.CustomForms[i]);
end;

function WindowAbove(AUpper, ALower: HWND): Boolean;
var h: HWND;
begin
  // GW_HWNDPREV walks up the z-order from ALower.
  h := Windows.GetWindow(ALower, GW_HWNDPREV);
  while h <> 0 do
  begin
    if h = AUpper then Exit(True);
    h := Windows.GetWindow(h, GW_HWNDPREV);
  end;
  Result := False;
end;

procedure TPassiveActivation615Test.FormDeactivate(Sender: TObject);
begin
  Inc(FDeactivations);
end;

function TPassiveActivation615Test.Deactivations: Integer;
begin
  Result := FDeactivations + TActivationCountingForm(FForm).Inactive;
end;

procedure TPassiveActivation615Test.TakeForeground;
begin
  Windows.SetForegroundWindow(FForm.Handle);   // where the desktop gives it; not needed below
  Windows.SetActiveWindow(FForm.Handle);
  Forms.Application.ProcessMessages;
  FEdit.SetFocus;
  Forms.Application.ProcessMessages;
  { The form must be this thread's active window: one that is not cannot be deactivated, and
    every test would pass with the bug in it. The foreground is not asked for: a disconnected
    remote session has none to give, and a window is activated and deactivated there all the
    same. }
  AssertTrue('precondition: the test form is the active window',
    Windows.GetActiveWindow = FForm.Handle);
  AssertSame('precondition: and is the active form', TCustomForm(FForm), Screen.ActiveCustomForm);
  AssertSame('precondition: the edit has the focus', FEdit, Screen.ActiveControl);
  FDeactivations := 0;
  TActivationCountingForm(FForm).Inactive := 0;
end;

var
  { One form for the whole suite: freeing the foreground window hands the foreground to some
    other process, and the desktop does not give it back to the next test's form. }
  Passive615Form: TActivationCountingForm = nil;

procedure TPassiveActivation615Test.SetUp;
begin
  if not Passive178WidgetSet then
  begin
    Forms.Application.Initialize;
    Passive178WidgetSet := True;
  end;
  if Passive615Form = nil then
  begin
    Passive615Form := TActivationCountingForm.CreateNew(nil);
    Passive615Form.SetBounds(100, 100, 400, 300);
    with TTyEdit.Create(Passive615Form) do
    begin
      Name := 'Edit';
      Parent := Passive615Form;
      SetBounds(10, 10, 150, 24);
    end;
    with TWinControl.Create(Passive615Form) do   // a popover's content, left hidden on the form
    begin
      Name := 'Content';
      Parent := Passive615Form;
      SetBounds(10, 50, 160, 80);
      Visible := False;
    end;
    Passive615Form.Show;
    Forms.Application.ProcessMessages;
  end;
  FForm := Passive615Form;
  FEdit := FForm.FindComponent('Edit') as TTyEdit;
  FPanel := FForm.FindComponent('Content') as TWinControl;
  FForm.OnDeactivate := @FormDeactivate;
end;

procedure TPassiveActivation615Test.TearDown;
begin
  FForm.OnDeactivate := nil;
end;

procedure TPassiveActivation615Test.TestANotificationNeverDeactivatesTheActiveForm;
var n: TTyNotification; w: TCustomForm;
begin
  TakeForeground;
  n := TTyNotification.Create(nil);
  try
    n.Title := 'Saved';
    n.Duration := 0;
    n.Show;
    Forms.Application.ProcessMessages;
    AssertEquals('the active form was never deactivated', 0, Deactivations);
    AssertSame('it is still the active form', TCustomForm(FForm), Screen.ActiveCustomForm);
    AssertTrue('and is still the active window', Windows.GetActiveWindow = FForm.Handle);
    w := NoteWindow;
    AssertNotNull('setup: the card has a window', w);
    AssertTrue('the card is visible', w.Visible and w.Showing
      and Windows.IsWindowVisible(w.Handle));
    AssertTrue('above the form', WindowAbove(w.Handle, FForm.Handle));

    n.Show;   // again while it is up: restarts its countdown, takes nothing either
    Forms.Application.ProcessMessages;
    AssertEquals('a second Show of a card that is up', 0, Deactivations);

    n.Hide;
    Forms.Application.ProcessMessages;
    AssertFalse('Hide takes it off the screen', Windows.IsWindowVisible(w.Handle)
      or w.Visible);

    n.Show;   // the same window, shown again
    Forms.Application.ProcessMessages;
    AssertEquals('the window shown again', 0, Deactivations);
    AssertTrue('it is visible again', w.Visible and Windows.IsWindowVisible(w.Handle));
    AssertSame('the edit still has the focus', FEdit, Screen.ActiveControl);
    n.Hide;
  finally
    n.Free;
  end;
end;

procedure TPassiveActivation615Test.TestABalloonHintNeverDeactivatesTheActiveForm;
var b: TTyBalloonHint; cover: TForm; win: TCustomForm; i: Integer;
begin
  TakeForeground;
  b := TTyBalloonHint.Create(nil);
  try
    b.Title := 'Note';
    b.Description := 'A balloon';
    b.HideInterval := 0;
    b.ShowFor(FEdit);
    Forms.Application.ProcessMessages;
    AssertEquals('the active form was never deactivated', 0, Deactivations);
    AssertSame('it is still the active form', TCustomForm(FForm), Screen.ActiveCustomForm);
    AssertSame('the edit still has the focus', FEdit, Screen.ActiveControl);
    b.HideHint;
    Forms.Application.ProcessMessages;
    // Another stay-on-top window comes up over where the hint was...
    cover := TForm.CreateNew(nil);
    try
      cover.BorderStyle := bsNone;
      cover.FormStyle := fsStayOnTop;
      cover.SetBounds(FForm.Left, FForm.Top, 300, 120);
      TyShowPassive(cover, True);
      b.ShowFor(FEdit);   // ...and the hint, shown again, is on top of it, as Show put it before
      Forms.Application.ProcessMessages;
      AssertEquals('nor when it is shown again', 0, Deactivations);
      win := nil;
      for i := 0 to Screen.CustomFormCount - 1 do
        if Screen.CustomForms[i] is TTyBalloonWindow then win := Screen.CustomForms[i];
      AssertNotNull('setup: its window', win);
      AssertTrue('the hint comes to the front', WindowAbove(win.Handle, cover.Handle));
      b.HideHint;
    finally
      cover.Free;
    end;
  finally
    b.Free;
  end;
end;

procedure TPassiveActivation615Test.TestAnOpenPopoverStaysOpenWhenACardAppears;
var p: TTyPopover; n: TTyNotification; b: TTyBalloonHint;
begin
  TakeForeground;
  p := TTyPopover.Create(nil);
  n := TTyNotification.Create(nil);
  b := TTyBalloonHint.Create(nil);
  try
    p.Content := FPanel;
    p.CloseOnClickOutside := True;
    // No Target: a deactivation is a click away, with nothing to hold it for.
    p.ShowAt(Types.Rect(FForm.Left + 20, FForm.Top + 60, FForm.Left + 120, FForm.Top + 84));
    Forms.Application.ProcessMessages;
    AssertTrue('setup: the popover is up', p.Showing);
    AssertFalse('setup: and is the active form', Screen.ActiveCustomForm = TCustomForm(FForm));

    n.Title := 'Saved';
    n.Duration := 0;
    n.Show;
    Forms.Application.ProcessMessages;
    AssertTrue('a notification card leaves the popover open', p.Showing);

    b.Title := 'Note';
    b.HideInterval := 0;
    b.ShowAt(Types.Rect(FForm.Left + 200, FForm.Top + 10, FForm.Left + 260, FForm.Top + 30));
    Forms.Application.ProcessMessages;
    AssertTrue('so does a balloon hint', p.Showing);
    b.HideHint;
    n.Hide;
    p.Hide;
  finally
    b.Free;
    n.Free;
    p.Free;
  end;
end;

procedure TPassiveActivation615Test.TestAPassiveWindowComesToTheFrontOnlyWhenAsked;
var w, other: TForm;
begin
  TakeForeground;
  w := TForm.CreateNew(nil);
  other := TForm.CreateNew(nil);
  try
    w.BorderStyle := bsNone;
    w.FormStyle := fsStayOnTop;
    w.SetBounds(600, 100, 120, 80);
    other.BorderStyle := bsNone;
    other.FormStyle := fsStayOnTop;
    other.SetBounds(640, 120, 120, 80);
    TyShowPassive(w, True);
    TyShowPassive(other, True);   // on top of w now
    Forms.Application.ProcessMessages;
    AssertTrue('setup: the one shown last is on top', WindowAbove(other.Handle, w.Handle));

    TyShowPassive(w, False);
    Forms.Application.ProcessMessages;
    AssertTrue('not asked to, it stays where it is', WindowAbove(other.Handle, w.Handle));

    TyShowPassive(w, True);
    Forms.Application.ProcessMessages;
    AssertTrue('asked to, it comes to the front', WindowAbove(w.Handle, other.Handle));
    AssertSame('in the LCL''s order too', TCustomForm(w), Screen.CustomFormsZOrdered[0]);
    AssertTrue('both visible', w.Visible and w.Showing and other.Visible and other.Showing);
    AssertEquals('and none of it deactivated the form', 0, Deactivations);
    AssertSame('which is still active', TCustomForm(FForm), Screen.ActiveCustomForm);

    w.Hide;
    Forms.Application.ProcessMessages;
    AssertFalse('Hide works', w.Visible or Windows.IsWindowVisible(w.Handle));
  finally
    other.Free;
    w.Free;
  end;
end;
procedure TPassiveActivation615Test.TestAPassiveWindowIsScaledToItsMonitorAsShowScalesIt;
var w: TForm; ppi: Integer; wasScaled: Boolean;
begin
  { Show scales a form made for another DPI to its monitor's; the passive show does not skip
    that. A form made for twice the monitor's DPI comes up at half its size. }
  TakeForeground;
  wasScaled := Forms.Application.Scaled;
  Forms.Application.Scaled := True;
  w := TForm.CreateNew(nil);
  try
    w.BorderStyle := bsNone;
    w.FormStyle := fsStayOnTop;
    w.SetBounds(600, 100, 200, 100);
    ppi := w.Monitor.PixelsPerInch;
    AssertTrue('setup: the monitor has a DPI', ppi > 0);
    w.PixelsPerInch := 2 * ppi;
    TyShowPassive(w, True);
    Forms.Application.ProcessMessages;
    AssertEquals('scaled to the monitor', 100, w.Width);
    AssertEquals('and now at its DPI', ppi, w.PixelsPerInch);
    AssertEquals('without deactivating the form', 0, Deactivations);
  finally
    w.Free;
    Forms.Application.Scaled := wasScaled;
  end;
end;
{$ENDIF}

initialization
  RegisterTest(THint178Test);
  RegisterTest(TPassive178Test);
  {$IFDEF LCLWin32}
  RegisterTest(TPassiveActivation615Test);
  {$ENDIF}
  RegisterTest(THintTest);
  RegisterTest(THintControllerTest);
{$IFDEF LCLWin32}
finalization
  FreeAndNil(Passive615Form);
{$ENDIF}
end.
