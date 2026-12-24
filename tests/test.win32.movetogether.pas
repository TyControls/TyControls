unit test.win32.movetogether;
{$mode objfpc}{$H+}

{ Win32 (#690): when a TTyForm lays itself out, the windows of one parent are moved to their new
  places together, before the LCL would move them one by one. Where everything ends up, what the
  controls are told on the way and what the LCL believes of them has to be as if it had. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Types, Forms, Controls, StdCtrls, Graphics, LCLType, LCLIntf, fpcunit, testregistry,
  tyControls.Base, tyControls.Form, tyControls.Panel, tyControls.Edit, tyControls.ScrollBox,
  tyControls.GroupBox, tyControls.PageControl, tyControls.Button, tyControls.Splitter, tyControls.TyLabel
  {$IFDEF LCLWin32}, tyControls.Win32WS{$ENDIF};

type
  TTyMoveTogetherTest = class(TTestCase)
  {$IFDEF LCLWin32}
  private
    FLog: string;
    FVictim: TControl;
    procedure Note(Sender: TObject);
    procedure FreeTheVictim(Sender: TObject);
    { a form with a bit of everything, shown outside the screen }
    function MakeForm: TTyForm;
    { what the system and the LCL say of every window on it }
    function Places(AForm: TCustomForm): string;
    { a long row of changes made to such a form, with its Places after each }
    function Story(ATogether: Boolean): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheWindowsOfAParentAreMovedTogether;
    procedure TestEverythingEndsWhereTheLclPutsIt;
    procedure TestAnOnlyChildIsLeftToTheLcl;
    procedure TestInANativeGroupBoxTheyGoBelowItsCaption;
    procedure TestAFormThatAppearsMovesNothingTwice;
    procedure TestNothingIsMovedWhenNothingChanged;
    procedure TestAControlFreedOnTheWayIsNoError;
    procedure TestTheirSizesAreAskedTheShortWay;
  {$ENDIF}
  end;

implementation

{$IFDEF LCLWin32}
var
  WidgetSetReady: Boolean = False;

procedure TTyMoveTogetherTest.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  FLog := '';
end;

procedure TTyMoveTogetherTest.TearDown;
begin
  TyWin32MovesTogether := True;
end;

procedure TTyMoveTogetherTest.Note(Sender: TObject);
begin
  FLog := FLog + Format('%s %dx%d in %dx%d; ', [TControl(Sender).Name, TControl(Sender).Width,
    TControl(Sender).Height, TControl(Sender).ClientWidth, TControl(Sender).ClientHeight]);
end;

procedure TTyMoveTogetherTest.FreeTheVictim(Sender: TObject);
begin
  FreeAndNil(FVictim);
end;

function TTyMoveTogetherTest.MakeForm: TTyForm;
var
  f: TTyForm;

  function Add(AClass: TWinControlClass; const AName: string; AParent: TWinControl; AAlign: TAlign;
    L, T, W, H: Integer): TWinControl;
  begin
    Result := AClass.Create(f);
    Result.Name := AName;
    Result.Caption := '';
    Result.SetBounds(L, T, W, H);
    Result.Align := AAlign;
    Result.Parent := AParent;
    if Result is TTyPanel then TTyPanel(Result).OnResize := @Note;
  end;

var
  top, side, body, box, inner: TWinControl;
  sheet: TWinControl;
  pages: TTyPageControl;
  scroll: TTyScrollBox;
  i: Integer;
begin
  f := TTyForm.CreateNew(nil);
  Result := f;
  f.ShowInTaskBar := stNever;
  f.SetBounds(-6000, 50, 800, 600);
  top := Add(TTyPanel, 'Top', f, alTop, 0, 0, 100, 50);
  side := Add(TTyPanel, 'Side', f, alLeft, 0, 0, 160, 100);
  Add(TTySplitter, 'Bar', f, alLeft, 170, 0, 5, 100);
  body := Add(TTyPanel, 'Body', f, alClient, 0, 0, 100, 100);
  for i := 0 to 3 do
    Add(TTyButton, 'TopButton' + IntToStr(i), top, alNone, 10 + i * 90, 10, 80, 28)
      .Anchors := [akTop, akRight];
  for i := 0 to 4 do Add(TTyPanel, 'SideRow' + IntToStr(i), side, alTop, 0, i * 40, 100, 36);
  Add(TTyEdit, 'SideEdit', side, alBottom, 0, 300, 100, 28);
  Add(TEdit, 'NativeEdit', side, alBottom, 0, 400, 100, 24);        // the LCL's own among them
  pages := TTyPageControl(Add(TTyPageControl, 'Pages', body, alClient, 0, 0, 200, 200));
  sheet := pages.AddTab('one');
  box := Add(TGroupBox, 'NativeBox', sheet, alTop, 0, 0, 100, 120);     // its children sit below its caption
  Add(TTyPanel, 'BoxLeft', box, alLeft, 0, 0, 90, 50);
  Add(TTyPanel, 'BoxRight', box, alClient, 0, 0, 90, 50);
  Add(TTyGroupBox, 'Box', sheet, alBottom, 0, 200, 100, 90);
  scroll := TTyScrollBox(Add(TTyScrollBox, 'Scroll', sheet, alClient, 0, 0, 200, 200));
  for i := 0 to 7 do
    Add(TTyPanel, 'Card' + IntToStr(i), scroll, alTop, 8, 8 + i * 60, 300, 50);
  inner := Add(TTyPanel, 'Hidden', sheet, alRight, 300, 0, 70, 50);
  inner.Visible := False;
  Add(TTyPanel, 'HiddenChildA', inner, alTop, 0, 0, 70, 20);
  Add(TTyPanel, 'HiddenChildB', inner, alClient, 0, 0, 70, 20);
  f.Show;
  Forms.Application.ProcessMessages;
end;

function TTyMoveTogetherTest.Places(AForm: TCustomForm): string;

  procedure Tell(AParent: TWinControl; const AIndent: string);
  var
    i: Integer;
    c: TWinControl;
    r, cr: Windows.RECT;
    w: HWND;
  begin
    for i := 0 to AParent.ControlCount - 1 do
    begin
      if not (AParent.Controls[i] is TWinControl) then
      begin
        with AParent.Controls[i] do
          Places := Places + Format('%s%s %d,%d %dx%d'#10, [AIndent, Name, Left, Top, Width, Height]);
        Continue;
      end;
      c := TWinControl(AParent.Controls[i]);
      Places := Places + Format('%s%s %d,%d %dx%d client %dx%d', [AIndent, c.Name, c.Left, c.Top, c.Width,
        c.Height, c.ClientWidth, c.ClientHeight]);
      if c.HandleAllocated then
      begin
        Windows.GetWindowRect(c.Handle, @r);
        Windows.MapWindowPoints(0, AParent.Handle, r, 2);
        Windows.GetClientRect(c.Handle, @cr);
        Places := Places + Format(' window %d,%d %dx%d sys %dx%d shown %s', [r.Left, r.Top, r.Right - r.Left,
          r.Bottom - r.Top, cr.Right, cr.Bottom, BoolToStr(IsWindowVisible(c.Handle), True)]);
      end;
      Places := Places + #10;
      Tell(c, AIndent + ' ');
    end;
    { from the topmost down: which window lies over which }
    if AParent.HandleAllocated then
    begin
      Places := Places + AIndent + 'order';
      w := Windows.GetTopWindow(AParent.Handle);
      while w <> 0 do
      begin
        c := FindControl(w);
        if c <> nil then Places := Places + ' ' + c.Name else Places := Places + ' ?';
        w := Windows.GetWindow(w, GW_HWNDNEXT);
      end;
      Places := Places + #10;
    end;
  end;

begin
  Result := '';
  Tell(AForm, '');
end;

function TTyMoveTogetherTest.Story(ATogether: Boolean): string;
var
  f: TTyForm;
  i: Integer;
  scroll: TTyScrollBox;
  tale: string;

  procedure Step(const AWhat: string);
  begin
    Forms.Application.ProcessMessages;
    tale := tale + '--- ' + AWhat + #10 + FLog + #10 + Places(f);
    FLog := '';
  end;

begin
  TyWin32MovesTogether := ATogether;
  FLog := '';
  tale := '';
  f := MakeForm;
  try
    Step('shown');
    for i := 1 to 8 do
    begin
      f.SetBounds(-6000, 50, 800 + i * 13, 600 + i * 7);
      Step('larger');
    end;
    f.SetBounds(-6000, 50, 420, 300);
    Step('small');
    f.SetBounds(-6100, 60, 420, 300);
    Step('moved only');
    scroll := f.FindComponent('Scroll') as TTyScrollBox;
    scroll.ScrollTo(0, 90);
    Step('scrolled');
    f.SetBounds(-6000, 50, 700, 420);
    Step('larger while scrolled');
    TControl(f.FindComponent('Hidden')).Visible := True;
    Step('something appears');
    f.Width := 900;
    Step('wider with it');
    TControl(f.FindComponent('Side')).Width := 240;
    Step('the side alone');
    TControl(f.FindComponent('Top')).Align := alBottom;
    Step('the top goes down');
    f.DisableAlign;
    try
      for i := 0 to 7 do TControl(f.FindComponent('Card' + IntToStr(i))).Height := 20 + i * 9;
    finally
      f.EnableAlign;
    end;
    Step('many at once');
    TControl(f.FindComponent('NativeBox')).Height := 60;
    Step('the native box');
    f.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 144, 0, 0);
    Step('another scale');
    f.Hide;
    f.Width := 640;
    Step('sized while hidden');
    f.Show;
    Step('shown again');
  finally
    f.Free;
  end;
  Result := tale;
end;

procedure TTyMoveTogetherTest.TestEverythingEndsWhereTheLclPutsIt;
var
  one, other: TStringList;
  i: Integer;
begin
  one := TStringList.Create;
  other := TStringList.Create;
  try
    one.Text := Story(False);
    other.Text := Story(True);
    AssertTrue('something happened', one.Count > 300);
    for i := 0 to one.Count - 1 do
      if i < other.Count then AssertEquals('line ' + IntToStr(i), one[i], other[i]);
    AssertEquals('lines', one.Count, other.Count);
  finally
    other.Free;
    one.Free;
  end;
end;

procedure TTyMoveTogetherTest.TestTheWindowsOfAParentAreMovedTogether;
var
  f: TTyForm;
  alone, together: Integer;
begin
  f := MakeForm;
  try
    alone := TyWin32MovedAlone;
    together := TyWin32MovedTogether;
    f.SetBounds(-6000, 50, 900, 700);
    alone := TyWin32MovedAlone - alone;
    together := TyWin32MovedTogether - together;
    { 22 windows change. Four of them have no neighbour that does; the four buttons, which keep
      their size, are told their place once more by the LCL and are there already. }
    AssertEquals(Format('together (%d alone)', [alone]), 18, together);
    AssertTrue(Format('%d alone', [alone]), alone <= 8);
  finally
    f.Free;
  end;
end;

procedure TTyMoveTogetherTest.TestAnOnlyChildIsLeftToTheLcl;
var
  f: TTyForm;
  p, q: TTyPanel;
  together: Integer;
  r: Windows.RECT;
begin
  f := TTyForm.CreateNew(nil);
  try
    f.ShowInTaskBar := stNever;
    f.SetBounds(-6000, 50, 400, 300);
    p := TTyPanel.Create(f);
    p.Align := alClient;
    p.Parent := f;
    q := TTyPanel.Create(f);
    q.Align := alClient;
    q.Parent := p;
    f.Show;
    Forms.Application.ProcessMessages;
    together := TyWin32MovedTogether;
    f.SetBounds(-6000, 50, 500, 350);
    AssertEquals('there is nothing to move it with', together, TyWin32MovedTogether);
    Windows.GetWindowRect(q.Handle, @r);
    AssertEquals('it is moved all the same', q.Width, r.Right - r.Left);
  finally
    f.Free;
  end;
end;

procedure TTyMoveTogetherTest.TestInANativeGroupBoxTheyGoBelowItsCaption;
var
  f: TTyForm;
  g: TGroupBox;
  p: array[0..2] of TTyPanel;
  i, alone, together: Integer;
begin
  { The LCL counts from below the caption, the system from the window's edge. A window put at the
    wrong one of the two would have to be moved again. }
  f := TTyForm.CreateNew(nil);
  try
    f.ShowInTaskBar := stNever;
    f.SetBounds(-6000, 50, 500, 400);
    g := TGroupBox.Create(f);
    g.Caption := 'native';
    g.SetBounds(20, 40, 400, 200);
    g.Parent := f;
    for i := 0 to 2 do
    begin
      p[i] := TTyPanel.Create(f);
      p[i].Align := alLeft;
      p[i].SetBounds(i * 90, 0, 90, 100);
      p[i].Parent := g;
    end;
    f.Show;
    Forms.Application.ProcessMessages;
    alone := TyWin32MovedAlone;
    together := TyWin32MovedTogether;
    g.Height := 260;
    AssertEquals('together', 3, TyWin32MovedTogether - together);
    AssertEquals('and right at once', 0, TyWin32MovedAlone - alone);
  finally
    f.Free;
  end;
end;

procedure TTyMoveTogetherTest.TestAFormThatAppearsMovesNothingTwice;
var
  f: TTyForm;
  p: TTyPanel;
  i, together: Integer;
begin
  { the windows are made at their places }
  f := TTyForm.CreateNew(nil);
  try
    f.ShowInTaskBar := stNever;
    f.SetBounds(-6000, 50, 500, 400);
    for i := 0 to 5 do
    begin
      p := TTyPanel.Create(f);
      p.SetBounds(10, 40 + i * 50, 200, 40);
      p.Parent := f;
    end;
    together := TyWin32MovedTogether;
    f.Show;
    Forms.Application.ProcessMessages;
    f.AdjustSize;
    AssertEquals('they are where they were made', together, TyWin32MovedTogether);
  finally
    f.Free;
  end;
end;

procedure TTyMoveTogetherTest.TestNothingIsMovedWhenNothingChanged;
var
  f: TTyForm;
  together: Integer;
begin
  f := MakeForm;
  try
    f.SetBounds(-6000, 50, 900, 700);
    together := TyWin32MovedTogether;
    f.AdjustSize;
    f.DisableAlign;
    f.EnableAlign;
    TControl(f.FindComponent('TopButton1')).Caption := 'other';
    AssertEquals('every window is where it was', together, TyWin32MovedTogether);
    { moved by themselves, one at a time: not again with the next layout }
    TControl(f.FindComponent('TopButton0')).Left := 5;
    TControl(f.FindComponent('TopButton1')).Left := 100;
    TControl(f.FindComponent('TopButton2')).Left := 200;
    f.AdjustSize;
    AssertEquals('they are there already', together, TyWin32MovedTogether);
  finally
    f.Free;
  end;
end;

procedure TTyMoveTogetherTest.TestAControlFreedOnTheWayIsNoError;
var
  f: TTyForm;
begin
  { OnResize runs before the windows are moved: one that frees a neighbour }
  f := MakeForm;
  try
    FVictim := f.FindComponent('SideRow3') as TControl;
    TTyPanel(f.FindComponent('Body')).OnResize := @FreeTheVictim;
    f.SetBounds(-6000, 50, 950, 720);
    Forms.Application.ProcessMessages;
    AssertNull('it is gone', f.FindComponent('SideRow3'));
    f.SetBounds(-6000, 50, 800, 640);
    AssertEquals('and the rest goes on', TControl(f.FindComponent('Side')).ClientWidth,
      TControl(f.FindComponent('SideRow2')).Width);
  finally
    f.Free;
  end;
end;

procedure TTyMoveTogetherTest.TestTheirSizesAreAskedTheShortWay;
var
  f: TTyForm;
  n, w, h: Integer;
begin
  { #661's short answers hold for windows moved together, and for them only }
  f := MakeForm;
  try
    n := TyWin32SizesAnswered;
    f.SetBounds(-6000, 50, 900, 700);
    AssertTrue(Format('%d short answers', [TyWin32SizesAnswered - n]), TyWin32SizesAnswered - n >= 40);
    n := TyWin32SizesAnswered;
    LCLIntf.GetWindowSize(TWinControl(f.FindComponent('SideRow1')).Handle, w, h);
    LCLIntf.GetWindowSize(TWinControl(f.FindComponent('Side')).Handle, w, h);
    LCLIntf.GetWindowSize(TWinControl(f.FindComponent('Card2')).Handle, w, h);
    AssertEquals('not afterwards', n, TyWin32SizesAnswered);
  finally
    f.Free;
  end;
end;
{$ENDIF}

initialization
  {$IFDEF LCLWin32}
  RegisterTest(TTyMoveTogetherTest);
  {$ENDIF}
end.
