unit test.focusstate;
{$mode objfpc}{$H+}

{ What follows from a control's window getting or losing the keyboard focus.

  #630: a control repaints when its window gets or loses the focus, whatever the form's active
  control is. DoEnter / DoExit, where the base class used to ask for the repaint, come only
  when the active control changes; when another application comes to the front and goes, the
  focus leaves the window and returns to it while the active control stays what it was.

  THE MESSAGES ARE SENT, THE FOCUS IS NOT MOVED. A test must not take the keyboard from the
  person at the machine, and a window off the screen of a program in the background would not
  get it anyway. So the tests send a window the messages the system sends when the focus comes
  and goes. }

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
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheWindowLosingAndGettingTheFocusRepaints;
  end;
{$ENDIF}

implementation

{$IFDEF LCLWin32}
uses
  Controls, Forms,
  tyControls.Button, tyControls.Edit, tyControls.CheckBox, tyControls.ListBox;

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
  l: TTyListBox;
begin
  f := TForm(FForm);
  b := TTyButton.Create(f); b.SetBounds(10, 10, 100, 30); b.Parent := f;
  e := TTyEdit.Create(f); e.SetBounds(10, 50, 100, 30); e.Parent := f;
  c := TTyCheckBox.Create(f); c.SetBounds(10, 90, 100, 30); c.Parent := f;
  l := TTyListBox.Create(f); l.SetBounds(10, 130, 100, 80); l.Parent := f;
  try
    Check(b);
    Check(e);
    Check(c);
    Check(l);
  finally
    Windows.ShowWindow(f.Handle, SW_HIDE);
  end;
end;

initialization
  RegisterTest(TTyFocusStateTest);
{$ENDIF}

end.
