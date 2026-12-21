unit test.focusstate;
{$mode objfpc}{$H+}

{ Whether a control has the keyboard focus, and what follows from it.

  #626: on Win32 a TTyCustomControl knows it from the two messages the system sends its window,
  WM_SETFOCUS and WM_KILLFOCUS, and Focused answers from that. The LCL's own Focused asks the
  system at every call -- GetFocus, then the control behind that window through a window
  property looked up by name -- and a paint calls it at least once, some controls several times.

  #630: a control repaints when its window gets or loses the focus, whatever the form's active
  control is. DoEnter / DoExit, where the base class used to ask for the repaint, come only
  when the active control changes; when another application comes to the front and goes, the
  focus leaves the window and returns to it while the active control stays what it was.

  THE MESSAGES ARE SENT, THE FOCUS IS NOT MOVED. A test must not take the keyboard from the
  person at the machine, and a window off the screen of a program in the background would not
  get it anyway. So the tests send a window the messages the system sends when the focus comes
  and goes; where the system's focus window is while they do so is asserted, not assumed. }

interface

uses
  Classes, SysUtils,
  {$IFDEF LCLWin32} Windows, {$ENDIF}
  Types,   // after Windows, whose Rect and Point are types
  LCLType, fpcunit, testregistry;

{$IFDEF LCLWin32}
type
  TTyFocusStateTest = class(TTestCase)
  private
    FForm: TObject;
    function NewButton: TObject;
    function Picture(AControl: TObject): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAControlHasTheFocusBetweenTheTwoMessages;
    procedure TestThePictureFollowsTheMessages;
    procedure TestWithItsWindowGoneAControlHasNoFocus;
    procedure TestInTheDesignerTheLclIsAsked;
    procedure TestAControlThatCannotBeTabbedToIsNotFocused;
    procedure TestADescendantsOwnAnswerIsWhatThePaintUses;
    procedure TestTheWindowLosingAndGettingTheFocusRepaints;
    procedure TestAControlWhoseLookStaysIsNotRepainted;
  end;
{$ENDIF}

implementation

{$IFDEF LCLWin32}
uses
  Controls, Forms, Graphics, LMessages, LCLIntf,
  tyControls.Base, tyControls.Button, tyControls.Edit, tyControls.CheckBox, tyControls.Panel;

type
  TFocusProbe = class(TTyButton)
  public
    NoTab: Boolean;
    Say: Integer;   // 0 = the class's own answer, 1 = True, 2 = False
    function CanTab: Boolean; override;
    function Focused: Boolean; override;
    procedure Designing(AOn: Boolean);
  end;

function TFocusProbe.CanTab: Boolean;
begin
  Result := not NoTab and inherited CanTab;
end;

function TFocusProbe.Focused: Boolean;
begin
  case Say of
    1: Result := True;
    2: Result := False;
  else
    Result := inherited Focused;
  end;
end;

procedure TFocusProbe.Designing(AOn: Boolean);
begin
  SetDesigning(AOn, False);
end;

procedure TTyFocusStateTest.SetUp;
var
  f: TForm;
begin
  f := TForm.CreateNew(nil);
  f.SetBounds(-6000, -6000, 400, 300);
  FForm := f;
end;

procedure TTyFocusStateTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TTyFocusStateTest.NewButton: TObject;
var
  b: TFocusProbe;
begin
  b := TFocusProbe.Create(TForm(FForm));
  b.SetBounds(10, 10, 110, 34);
  b.Caption := 'Focus';
  b.Parent := TForm(FForm);
  b.HandleNeeded;
  Result := b;
end;

{ The control as it paints itself now, as the bytes of a bitmap. }
function TTyFocusStateTest.Picture(AControl: TObject): string;
var
  bmp: TBitmap;
  ms: TStringStream;
  c: TWinControl;
begin
  c := TWinControl(AControl);
  bmp := TBitmap.Create;
  ms := TStringStream.Create('');
  try
    bmp.PixelFormat := pf24bit;
    bmp.SetSize(c.Width, c.Height);
    bmp.Canvas.Brush.Color := clWhite;
    bmp.Canvas.FillRect(0, 0, c.Width, c.Height);
    c.Perform(LM_PAINT, WParam(bmp.Canvas.Handle), 0);
    bmp.SaveToStream(ms);
    Result := ms.DataString;
  finally
    ms.Free;
    bmp.Free;
  end;
end;

procedure TTyFocusStateTest.TestAControlHasTheFocusBetweenTheTwoMessages;
var
  b: TFocusProbe;
begin
  b := TFocusProbe(NewButton);
  AssertFalse('nothing sent yet', b.Focused);
  Windows.SendMessage(b.Handle, WM_SETFOCUS, 0, 0);
  AssertTrue('the premise: the system''s focus window is not this one, so an answer that asks '
    + 'the system is False', Windows.GetFocus <> b.Handle);
  AssertTrue('after WM_SETFOCUS the control has the focus', b.Focused);
  AssertTrue('and the LCL has had the message too: it is the form''s active control',
    TForm(FForm).ActiveControl = b);
  Windows.SendMessage(b.Handle, WM_KILLFOCUS, 0, 0);
  AssertFalse('after WM_KILLFOCUS it has not', b.Focused);
  Windows.SendMessage(b.Handle, WM_SETFOCUS, 0, 0);
  AssertTrue('and again', b.Focused);
end;

procedure TTyFocusStateTest.TestThePictureFollowsTheMessages;
var
  b: TFocusProbe;
  plain, focused, after: string;
begin
  b := TFocusProbe(NewButton);
  plain := Picture(b);
  Windows.SendMessage(b.Handle, WM_SETFOCUS, 0, 0);
  focused := Picture(b);
  Windows.SendMessage(b.Handle, WM_KILLFOCUS, 0, 0);
  after := Picture(b);
  AssertTrue('a focused button is drawn differently (the theme''s focus ring)', focused <> plain);
  AssertTrue('and as before once the focus is gone', after = plain);
end;

procedure TTyFocusStateTest.TestWithItsWindowGoneAControlHasNoFocus;
var
  b, c: TFocusProbe;
begin
  b := TFocusProbe(NewButton);
  Windows.SendMessage(b.Handle, WM_SETFOCUS, 0, 0);
  AssertTrue('focused', b.Focused);
  // the window goes without the system saying anything more (it never had the focus)
  b.Parent := nil;
  AssertFalse('no window, no focus', b.Focused);
  b.Parent := TForm(FForm);
  b.HandleNeeded;
  AssertFalse('and a new window starts without it', b.Focused);

  // a control that could take the focus but has no window yet: the message performed on it
  // makes none
  c := TFocusProbe.Create(TForm(FForm));
  c.SetBounds(10, 60, 110, 34);
  c.Parent := TForm(FForm);
  AssertFalse('the premise: no window yet', c.HandleAllocated);
  AssertTrue('the premise: it could be tabbed to', c.CanTab);
  c.Perform(LM_SETFOCUS, 0, 0);
  AssertFalse('no window: no focus, whatever it is told', c.Focused);
end;

procedure TTyFocusStateTest.TestInTheDesignerTheLclIsAsked;
var
  b: TFocusProbe;
begin
  { A control on a form that is being designed is not used: the designer takes its input.
    What it has there is left to the LCL. }
  b := TFocusProbe(NewButton);
  b.Designing(True);
  try
    Windows.SendMessage(b.Handle, WM_SETFOCUS, 0, 0);
    AssertFalse('the LCL asks the system, whose focus window is not this one', b.Focused);
  finally
    b.Designing(False);
  end;
end;

procedure TTyFocusStateTest.TestAControlThatCannotBeTabbedToIsNotFocused;
var
  b: TFocusProbe;
begin
  // the LCL's rule (TWinControl.Focused starts with CanTab), kept
  b := TFocusProbe(NewButton);
  Windows.SendMessage(b.Handle, WM_SETFOCUS, 0, 0);
  AssertTrue('focused', b.Focused);
  b.NoTab := True;
  AssertFalse('not when CanTab says no', b.Focused);
end;

procedure TTyFocusStateTest.TestADescendantsOwnAnswerIsWhatThePaintUses;
var
  b: TFocusProbe;
  plain, focused, said: string;
begin
  // Focused stays the one question a paint asks: a descendant that answers it is obeyed
  b := TFocusProbe(NewButton);
  plain := Picture(b);
  Windows.SendMessage(b.Handle, WM_SETFOCUS, 0, 0);
  focused := Picture(b);
  Windows.SendMessage(b.Handle, WM_KILLFOCUS, 0, 0);
  AssertTrue('the premise: the two pictures differ', focused <> plain);
  b.Say := 1;
  said := Picture(b);
  AssertTrue('a descendant that says it has the focus is drawn focused', said = focused);
  Windows.SendMessage(b.Handle, WM_SETFOCUS, 0, 0);
  b.Say := 2;
  said := Picture(b);
  AssertTrue('and one that says it has not is drawn plain', said = plain);
end;

function Dirty(AWnd: HWND): Boolean;
var
  r: Windows.RECT;
begin
  Result := Windows.GetUpdateRect(AWnd, @r, False);
end;

{ Show AForm off the screen, and AControl's window in it: the LCL has not shown the form, so it
  has not shown what is on it either, and a window that is not shown takes no update region. }
procedure ShowOffScreen(AForm: TForm; AControl: TWinControl);
begin
  AControl.HandleNeeded;
  Windows.SetWindowPos(AForm.Handle, 0, -6000, -6000, 0, 0,
    SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE or SWP_SHOWWINDOW);
  Windows.ShowWindow(AControl.Handle, SW_SHOWNA);
end;

procedure TTyFocusStateTest.TestTheWindowLosingAndGettingTheFocusRepaints;
var
  f: TForm;

  procedure Check(AControl: TWinControl);
  var
    nm: string;
  begin
    nm := AControl.ClassName;
    ShowOffScreen(f, AControl);
    AssertTrue(nm + ': the premise: its window is shown', Windows.IsWindowVisible(AControl.Handle));
    Windows.RedrawWindow(f.Handle, nil, 0, RDW_VALIDATE or RDW_ALLCHILDREN);
    AssertFalse(nm + ': the premise: nothing to repaint', Dirty(AControl.Handle));
    // the focus comes to the control: the form's active control changes with it
    Windows.SendMessage(AControl.Handle, WM_SETFOCUS, 0, 0);
    AssertTrue(nm + ': repainted when it gets the focus', Dirty(AControl.Handle));
    // another application comes to the front: the window loses the focus, the active control stays
    Windows.RedrawWindow(f.Handle, nil, 0, RDW_VALIDATE or RDW_ALLCHILDREN);
    Windows.SendMessage(AControl.Handle, WM_KILLFOCUS, 0, 0);
    AssertTrue(nm + ': repainted when its window loses the focus', Dirty(AControl.Handle));
    // and goes: the window gets the focus back
    Windows.RedrawWindow(f.Handle, nil, 0, RDW_VALIDATE or RDW_ALLCHILDREN);
    Windows.SendMessage(AControl.Handle, WM_SETFOCUS, 0, 0);
    AssertTrue(nm + ': repainted when its window gets the focus back', Dirty(AControl.Handle));
    Windows.RedrawWindow(f.Handle, nil, 0, RDW_VALIDATE or RDW_ALLCHILDREN);
    Windows.SendMessage(AControl.Handle, WM_KILLFOCUS, 0, 0);
    AssertTrue(nm + ': and when it loses it again', Dirty(AControl.Handle));
  end;

var
  b: TTyButton;
  e: TTyEdit;
  c: TTyCheckBox;
begin
  f := TForm(FForm);
  b := TTyButton.Create(f); b.SetBounds(10, 10, 100, 30); b.Parent := f;
  e := TTyEdit.Create(f); e.SetBounds(10, 50, 100, 30); e.Parent := f;
  c := TTyCheckBox.Create(f); c.SetBounds(10, 90, 100, 30); c.Parent := f;
  try
    Check(b);
    Check(e);
    Check(c);
  finally
    Windows.ShowWindow(f.Handle, SW_HIDE);
  end;
end;

procedure TTyFocusStateTest.TestAControlWhoseLookStaysIsNotRepainted;
var
  f: TForm;
  p: TTyPanel;
begin
  { A control that draws nothing but its style, and whose style is the same with the focus as
    without, has nothing to repaint (#624): the focus messages go the same way as the pointer,
    through PointerStateChanged. }
  f := TForm(FForm);
  p := TTyPanel.Create(f);
  p.SetBounds(10, 10, 200, 100);
  p.Parent := f;
  ShowOffScreen(f, p);
  try
    // painted once, so that what it was painted from is known
    Windows.RedrawWindow(p.Handle, nil, 0, RDW_INVALIDATE or RDW_INTERNALPAINT or RDW_UPDATENOW);
    Windows.RedrawWindow(f.Handle, nil, 0, RDW_VALIDATE or RDW_ALLCHILDREN);
    Windows.SendMessage(p.Handle, WM_SETFOCUS, 0, 0);
    AssertFalse('a panel that gets the focus looks the same: no repaint', Dirty(p.Handle));
    Windows.SendMessage(p.Handle, WM_KILLFOCUS, 0, 0);
    AssertFalse('nor when it loses it', Dirty(p.Handle));
  finally
    Windows.ShowWindow(f.Handle, SW_HIDE);
  end;
end;

initialization
  RegisterTest(TTyFocusStateTest);
{$ENDIF}

end.
