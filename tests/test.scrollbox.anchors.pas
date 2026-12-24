unit test.scrollbox.anchors;
{$mode objfpc}{$H+}

{ #695: a control that follows the right or the bottom edge of a scroll box is laid out by the width
  or height of the content -- so it cannot be what makes the content as wide or as high as it is.
  Counted in, the two pushed each other up until the LCL raised ELayoutException.

  The LCL lays a control out only on a form that shows, so there is one here, off the screen. }

interface

uses
  Classes, SysUtils, Types, Forms, Controls, InterfaceBase, fpcunit, testregistry,
  tyControls.Button, tyControls.Edit, tyControls.Panel, tyControls.ScrollBox, tyControls.ScrollContent;

type
  TTyScrollBoxAnchorsTest = class(TTestCase)
  private
    FForm: TForm;
    FBox: TTyScrollBox;
    FHost: TWinControl;      { where the content goes: the box, or its viewport }
    FVictim: TControl;
    procedure FreeTheVictim(Sender: TObject);
    function Add(AClass: TControlClass; L, T, W, H: Integer; AAnchors: TAnchors): TControl;
    procedure Show;
    { the box, and the form with it, wider and higher; AsADrag: in small steps }
    procedure Grow(ADx, ADy: Integer; AsADrag: Boolean = False);
    procedure CheckNoRangeX(const AWhat: string);
    procedure CheckNoRangeY(const AWhat: string);
  protected
    function MakeHost: TWinControl; virtual;
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAStretchedControlWiderThanTheBoxFollowsIt;
    procedure TestAStretchedControlHigherThanTheBoxFollowsIt;
    procedure TestAControlAtTheRightEdgeFollowsTheBox;
    procedure TestAControlAtTheBottomEdgeFollowsTheBox;
    procedure TestAStretchedControlAsWideAsTheBoxShrinksWithIt;
    procedure TestALeastWidthStillScrolls;
    procedure TestALeastHeightStillScrolls;
    procedure TestAControlAnchoredToOneThatFollows;
    procedure TestAControlAnchoredToOneThatStaysPutIsCounted;
    procedure TestAControlBesideOneThatFollows;
    procedure TestAControlWithoutAnchors;
    procedure TestOtherContentStillScrolls;
    procedure TestAStretchedControlInWideContentKeepsItsWidthWhileScrolling;
    procedure TestAlignedToTheFarEdgesTheContentCanShrink;
    procedure TestReadFromAForm;
    procedure TestTurnedOnWhileTheFormShows;
    procedure TestTheBoxChangesWhileItIsScrolled;
    procedure TestScrolledUpAndDown;
    procedure TestScrolledWithoutAnchors;
    procedure TestAControlAnchoredToTheHostItself;
    procedure TestControlsAnchoredInACircle;
  end;

  { the same with the content on a TTyScrollContent }
  TTyScrollContentAnchorsTest = class(TTyScrollBoxAnchorsTest)
  protected
    function MakeHost: TWinControl; override;
  published
    procedure TestAControlFreedWhileScrolling;
  end;

implementation

const
  cEdit: TAnchors = [akLeft, akTop, akRight];

var
  WidgetSetReady: Boolean = False;

procedure TTyScrollBoxAnchorsTest.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  FForm := TForm.CreateNew(nil);
  FForm.ShowInTaskBar := stNever;
  FForm.SetBounds(-6000, 50, 500, 400);
  FBox := TTyScrollBox.Create(FForm);
  FBox.Name := 'Box';
  FBox.SetBounds(10, 10, 300, 200);
  FBox.Anchors := [akLeft, akTop, akRight, akBottom];
  FBox.Parent := FForm;
  FHost := MakeHost;
end;

function TTyScrollBoxAnchorsTest.MakeHost: TWinControl;
begin
  Result := FBox;
end;

function TTyScrollContentAnchorsTest.MakeHost: TWinControl;
begin
  Result := TTyScrollContent.Create(FForm);
  Result.Parent := FBox;
end;

procedure TTyScrollBoxAnchorsTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TTyScrollBoxAnchorsTest.Add(AClass: TControlClass; L, T, W, H: Integer;
  AAnchors: TAnchors): TControl;
begin
  Result := AClass.Create(FForm);
  Result.Parent := FHost;
  Result.SetBounds(L, T, W, H);
  Result.Anchors := AAnchors;
end;

procedure TTyScrollBoxAnchorsTest.Show;
begin
  FForm.Show;
  Forms.Application.ProcessMessages;
end;

procedure TTyScrollBoxAnchorsTest.Grow(ADx, ADy: Integer; AsADrag: Boolean);
var
  w, h, i, steps: Integer;
begin
  w := FForm.Width;
  h := FForm.Height;
  if AsADrag then steps := 10 else steps := 1;
  for i := 1 to steps do
  begin
    FForm.SetBounds(FForm.Left, FForm.Top, w + ADx * i div steps, h + ADy * i div steps);
    Forms.Application.ProcessMessages;
  end;
end;

procedure TTyScrollBoxAnchorsTest.CheckNoRangeX(const AWhat: string);
begin
  FBox.ScrollTo(1000, FBox.ScrollY);
  AssertEquals(AWhat + ': nothing to scroll to', 0, FBox.ScrollX);
end;

procedure TTyScrollBoxAnchorsTest.CheckNoRangeY(const AWhat: string);
begin
  FBox.ScrollTo(FBox.ScrollX, 1000);
  AssertEquals(AWhat + ': nothing to scroll to', 0, FBox.ScrollY);
end;

procedure TTyScrollBoxAnchorsTest.TestAStretchedControlWiderThanTheBoxFollowsIt;
var
  c: TControl;
begin
  c := Add(TTyEdit, 10, 10, 320, 28, cEdit);
  Show;
  AssertEquals('as it was put there', 320, c.Width);
  CheckNoRangeX('shown');
  Grow(100, 0);
  AssertEquals('wider with the box', 420, c.Width);
  Grow(-150, 0);
  AssertEquals('narrower with it', 270, c.Width);
  Grow(50, 0, True);
  AssertEquals('back in small steps', 320, c.Width);
  CheckNoRangeX('at the end');
end;

procedure TTyScrollBoxAnchorsTest.TestAStretchedControlHigherThanTheBoxFollowsIt;
var
  c: TControl;
begin
  c := Add(TTyPanel, 10, 10, 100, 230, [akLeft, akTop, akBottom]);
  Show;
  AssertEquals('as it was put there', 230, c.Height);
  CheckNoRangeY('shown');
  Grow(0, 100);
  AssertEquals('higher with the box', 330, c.Height);
  Grow(0, -140);
  AssertEquals('lower with it', 190, c.Height);
  Grow(0, 40, True);
  AssertEquals('back in small steps', 230, c.Height);
end;

procedure TTyScrollBoxAnchorsTest.TestAControlAtTheRightEdgeFollowsTheBox;
var
  c: TControl;
begin
  c := Add(TTyButton, 240, 10, 80, 28, [akTop, akRight]);   { it stands out of the box }
  c.Constraints.MinWidth := 60;   { a least size says nothing of one that moves }
  Show;
  AssertEquals('as it was put there', 240, c.Left);
  Grow(100, 0);
  AssertEquals('to the right with the edge', 340, c.Left);
  Grow(-140, 0, True);
  AssertEquals('and back', 200, c.Left);
  AssertEquals('as wide as ever', 80, c.Width);
  CheckNoRangeX('at the end');
end;

procedure TTyScrollBoxAnchorsTest.TestAControlAtTheBottomEdgeFollowsTheBox;
var
  c: TControl;
begin
  c := Add(TTyButton, 10, 185, 80, 28, [akLeft, akBottom]);
  Show;
  Grow(0, 60);
  AssertEquals('down with the edge', 245, c.Top);
  Grow(0, -100, True);
  AssertEquals('and back', 145, c.Top);
  CheckNoRangeY('at the end');
end;

procedure TTyScrollBoxAnchorsTest.TestAStretchedControlAsWideAsTheBoxShrinksWithIt;
var
  c: TControl;
begin
  c := Add(TTyEdit, 0, 10, 100, 28, cEdit);
  c.Width := FHost.ClientWidth;
  Show;
  Grow(-100, 0);
  AssertEquals('as wide as the box', FHost.ClientWidth, c.Width);
  CheckNoRangeX('narrower');
  Grow(180, 0);
  AssertEquals('and again', FHost.ClientWidth, c.Width);
end;

procedure TTyScrollBoxAnchorsTest.TestALeastWidthStillScrolls;
var
  c: TControl;
begin
  { stretched, but not below a width: what does not fit then can be scrolled to }
  c := Add(TTyEdit, 10, 10, 270, 28, cEdit);
  c.Constraints.MinWidth := 200;
  Show;
  CheckNoRangeX('wide enough');
  Grow(-160, 0);
  AssertEquals('at its least', 200, c.Width);
  AssertEquals('the content reaches to its end', 210, FBox.ContentWidth);
  FBox.ScrollTo(1000, 0);
  AssertTrue('and can be scrolled to', FBox.ScrollX > 50);
  AssertEquals('which does not change it', 200, c.Width);
  Grow(160, 0);
  AssertEquals('as before', 270, c.Width);
  AssertEquals('with nothing scrolled', 0, FBox.ScrollX);
end;

procedure TTyScrollBoxAnchorsTest.TestALeastHeightStillScrolls;
var
  c: TControl;
begin
  c := Add(TTyPanel, 10, 10, 100, 170, [akLeft, akTop, akBottom]);
  c.Constraints.MinHeight := 150;
  Show;
  CheckNoRangeY('high enough');
  Grow(0, -100);
  AssertEquals('at its least', 150, c.Height);
  AssertEquals('the content reaches to its end', 160, FBox.ContentHeight);
  FBox.ScrollTo(0, 1000);
  AssertTrue('and can be scrolled to', FBox.ScrollY > 30);
  AssertEquals('which does not change it', 150, c.Height);
  Grow(0, 100);
  AssertEquals('as before', 170, c.Height);
end;

procedure TTyScrollBoxAnchorsTest.TestAControlAnchoredToOneThatFollows;
var
  e, b: TControl;
begin
  { a field up to the button beside it, the button at the edge }
  b := Add(TTyButton, 330, 10, 80, 28, [akTop, akRight]);
  e := Add(TTyEdit, 10, 10, 310, 28, cEdit);
  e.AnchorSide[akRight].Control := b;
  e.AnchorSide[akRight].Side := asrTop;
  e.BorderSpacing.Right := 10;
  Show;
  AssertEquals(310, e.Width);
  Grow(100, 0);
  AssertEquals('the button', 430, b.Left);
  AssertEquals('the field up to it', 410, e.Width);
  Grow(-100, 0, True);
  AssertEquals('and back', 310, e.Width);
  CheckNoRangeX('at the end');
end;

procedure TTyScrollBoxAnchorsTest.TestAControlAnchoredToOneThatStaysPutIsCounted;
var
  e, b: TControl;
begin
  { akRight alone does not make it follow the box }
  b := Add(TTyButton, 400, 10, 80, 28, [akLeft, akTop]);
  e := Add(TTyEdit, 10, 50, 470, 28, cEdit);
  e.AnchorSide[akRight].Control := b;
  e.AnchorSide[akRight].Side := asrBottom;
  Show;
  AssertEquals(480, FBox.ContentWidth);
  b.Left := 10;
  b.Width := 300;
  e.AnchorSide[akRight].Control := nil;
  e.Anchors := [akLeft, akTop];
  e.Width := 350;
  Forms.Application.ProcessMessages;
  AssertEquals('one that is as wide as it is', 360, FBox.ContentWidth);
end;

procedure TTyScrollBoxAnchorsTest.TestAControlBesideOneThatFollows;
var
  e, b: TControl;
begin
  { the button is anchored by its left side only, but to a field that is stretched }
  e := Add(TTyEdit, 10, 10, 250, 28, cEdit);
  b := Add(TTyButton, 270, 10, 80, 28, [akLeft, akTop]);
  b.AnchorSide[akLeft].Control := e;
  b.AnchorSide[akLeft].Side := asrBottom;
  b.BorderSpacing.Left := 10;
  Show;
  Grow(100, 0);
  AssertEquals('the field', 350, e.Width);
  AssertEquals('the button beside it', 370, b.Left);
  Grow(-100, 0, True);
  AssertEquals('and back', 250, e.Width);
  AssertEquals(270, b.Left);
end;

procedure TTyScrollBoxAnchorsTest.TestAControlWithoutAnchors;
var
  c: TControl;
  at: Integer;
begin
  { it keeps its place in proportion }
  c := Add(TTyButton, 240, 10, 80, 28, [akTop]);
  Show;
  at := c.Left;
  Grow(300, 0);
  AssertTrue('it moved', c.Left > at);
  Grow(-300, 0, True);
  AssertEquals('and back', at, c.Left);
end;

procedure TTyScrollBoxAnchorsTest.TestOtherContentStillScrolls;
var
  c: TControl;
begin
  c := Add(TTyEdit, 10, 10, 250, 28, cEdit);
  Add(TTyPanel, 10, 60, 600, 400, [akLeft, akTop]);
  Show;
  AssertEquals('as wide as the panel says', 610, FBox.ContentWidth);
  AssertEquals('and as high', 460, FBox.ContentHeight);
  AssertTrue('the field is not beyond it', c.Left + c.Width <= 610);
  Grow(50, 30);
  Grow(-50, -30, True);
  AssertEquals('the same again', 610, FBox.ContentWidth);
  AssertEquals(460, FBox.ContentHeight);
end;

procedure TTyScrollBoxAnchorsTest.TestAStretchedControlInWideContentKeepsItsWidthWhileScrolling;
var
  c: TControl;
  w, i: Integer;
begin
  c := Add(TTyEdit, 10, 10, 285, 28, cEdit);
  Add(TTyPanel, 10, 60, 600, 40, [akLeft, akTop]);
  Show;
  w := c.Width;
  for i := 1 to 5 do
  begin
    FBox.ScrollTo(60 * i, 0);
    Forms.Application.ProcessMessages;
    AssertEquals('scrolled by ' + IntToStr(60 * i), w, c.Width);
    AssertEquals('and moved with the rest', 10 - 60 * i, c.Left);
  end;
  FBox.ScrollTo(0, 0);
  AssertEquals(w, c.Width);
  AssertEquals(10, c.Left);
end;

procedure TTyScrollBoxAnchorsTest.TestAlignedToTheFarEdgesTheContentCanShrink;
var
  wide, r, b: TControl;
begin
  wide := Add(TTyPanel, 10, 10, 600, 400, [akLeft, akTop]);
  r := Add(TTyPanel, 0, 0, 40, 40, [akLeft, akTop]);
  r.Align := alRight;
  r.Anchors := [akLeft, akTop, akBottom];   { Align holds it all the same }
  b := Add(TTyPanel, 0, 0, 40, 40, [akLeft, akTop]);
  b.Align := alBottom;
  Show;
  AssertEquals('as wide as the panel', 610, FBox.ContentWidth);
  AssertEquals('and as high', 410, FBox.ContentHeight);
  wide.SetBounds(10, 10, 100, 60);
  Forms.Application.ProcessMessages;
  AssertTrue(Format('the content is not held wide: %d', [FBox.ContentWidth]), FBox.ContentWidth <= FHost.ClientWidth);
  AssertTrue(Format('nor high: %d', [FBox.ContentHeight]), FBox.ContentHeight <= FHost.ClientHeight);
  AssertTrue(Format('the one on the right is in view: %d', [r.Left]), r.Left + r.Width <= FHost.ClientWidth);
  AssertTrue(Format('the one below too: %d', [b.Top]), b.Top + b.Height <= FHost.ClientHeight);
end;

procedure TTyScrollBoxAnchorsTest.TestReadFromAForm;
var
  s: TStringStream;
  bin: TMemoryStream;
  f: TForm;
  box: TTyScrollBox;
  e: TControl;
begin
  s := TStringStream.Create(
    'object F: TForm'#10'  Left = -6000'#10'  Top = 50'#10'  Width = 500'#10'  Height = 400'#10
    + '  ClientWidth = 500'#10'  ClientHeight = 400'#10
    + '  object B: TTyScrollBox'#10'    Left = 10'#10'    Top = 10'#10'    Width = 300'#10'    Height = 200'#10
    + '    Anchors = [akTop, akLeft, akRight]'#10
    + '    object E: TTyEdit'#10'      Left = 10'#10'      Top = 10'#10'      Width = 330'#10'      Height = 28'#10
    + '      Anchors = [akTop, akLeft, akRight]'#10'    end'#10'  end'#10'end'#10);
  bin := TMemoryStream.Create;
  f := TForm.CreateNew(nil);
  try
    ObjectTextToBinary(s, bin);
    bin.Position := 0;
    bin.ReadComponent(f);
    f.ShowInTaskBar := stNever;
    box := f.FindComponent('B') as TTyScrollBox;
    e := f.FindComponent('E') as TControl;
    f.Show;
    Forms.Application.ProcessMessages;
    AssertEquals('as it was designed', 330, e.Width);
    f.Width := f.Width + 80;
    Forms.Application.ProcessMessages;
    AssertEquals('the box', 380, box.Width);
    AssertEquals('and the field', 410, e.Width);
  finally
    f.Free;
    bin.Free;
    s.Free;
  end;
end;

procedure TTyScrollBoxAnchorsTest.TestTurnedOnWhileTheFormShows;
var
  c: TControl;
begin
  { a range set by hand does not ask the controls; measuring them starts from there }
  FBox.AutoScroll := False;
  c := Add(TTyEdit, 10, 10, 320, 28, cEdit);
  Show;
  Grow(100, 0);
  AssertEquals(420, c.Width);
  FBox.AutoScroll := True;
  Forms.Application.ProcessMessages;
  AssertEquals('still', 420, c.Width);
  Grow(-100, 0);
  AssertEquals(320, c.Width);
end;

procedure TTyScrollBoxAnchorsTest.TestTheBoxChangesWhileItIsScrolled;
var
  e, b: TControl;
  w, l: Integer;
begin
  e := Add(TTyEdit, 10, 10, 270, 28, cEdit);
  b := Add(TTyButton, 200, 50, 80, 28, [akTop, akRight]);
  Add(TTyPanel, 10, 100, 600, 400, [akLeft, akTop]);
  Show;
  w := e.Width;
  l := b.Left;
  FBox.ScrollTo(100, 80);
  Forms.Application.ProcessMessages;
  Grow(60, 40, True);
  Grow(-60, -40, True);
  AssertEquals('scrolled as before', 100, FBox.ScrollX);
  AssertEquals('the field', w, e.Width);
  AssertEquals('at its place', -90, e.Left);
  AssertEquals('and height', -70, e.Top);
  AssertEquals('the button', l - 100, b.Left);
  FBox.ScrollTo(0, 0);
  Forms.Application.ProcessMessages;
  AssertEquals(w, e.Width);
  AssertEquals(10, e.Left);
  AssertEquals(l, b.Left);
  AssertEquals(50, b.Top);
end;

procedure TTyScrollBoxAnchorsTest.TestScrolledUpAndDown;
var
  p, b: TControl;
  h, t, i: Integer;
begin
  p := Add(TTyPanel, 10, 10, 60, 150, [akLeft, akTop, akBottom]);
  b := Add(TTyButton, 80, 140, 80, 28, [akLeft, akBottom]);
  Add(TTyPanel, 200, 10, 40, 500, [akLeft, akTop]);
  Show;
  h := p.Height;
  t := b.Top;
  for i := 1 to 4 do
  begin
    FBox.ScrollTo(0, 50 * i);
    Forms.Application.ProcessMessages;
    AssertEquals('as high as before', h, p.Height);
    AssertEquals('moved with the rest', 10 - 50 * i, p.Top);
    AssertEquals('and the one at the bottom', t - 50 * i, b.Top);
  end;
  Grow(30, 40, True);
  Grow(-30, -40, True);
  FBox.ScrollTo(0, 0);
  Forms.Application.ProcessMessages;
  AssertEquals(h, p.Height);
  AssertEquals(10, p.Top);
  AssertEquals(t, b.Top);
end;

procedure TTyScrollBoxAnchorsTest.TestScrolledWithoutAnchors;
var
  c: TControl;
  l, t, i: Integer;
begin
  c := Add(TTyButton, 150, 60, 80, 28, []);
  Add(TTyPanel, 10, 10, 700, 500, [akLeft, akTop]);
  Show;
  l := c.Left;
  t := c.Top;
  for i := 1 to 6 do
  begin
    FBox.ScrollTo(30 * i, 20 * i);
    Forms.Application.ProcessMessages;
    AssertEquals('step ' + IntToStr(i), l - 30 * i, c.Left);
    AssertEquals('step ' + IntToStr(i), t - 20 * i, c.Top);
  end;
end;

procedure TTyScrollBoxAnchorsTest.TestAControlAnchoredToTheHostItself;
var
  e, p: TControl;
begin
  e := Add(TTyEdit, 10, 10, 200, 28, cEdit);
  e.AnchorSide[akRight].Control := FHost;
  e.AnchorSide[akRight].Side := asrBottom;
  p := Add(TTyPanel, 10, 60, 100, 40, [akLeft, akTop]);
  p.AnchorSide[akLeft].Control := FHost;
  p.AnchorSide[akLeft].Side := asrTop;
  p.Width := 400;
  Show;
  AssertEquals('one held at the near edge is counted', p.Left + 400, FBox.ContentWidth);
  p.Width := 100;
  Forms.Application.ProcessMessages;
  AssertTrue(Format('the content is not held wide: %d', [FBox.ContentWidth]), FBox.ContentWidth <= FHost.ClientWidth);
  AssertTrue(Format('up to the edge: %d', [e.Width]), Abs(e.Left + e.Width - FHost.ClientWidth) <= 2);
end;

procedure TTyScrollBoxAnchorsTest.TestControlsAnchoredInACircle;
var
  a, b: TControl;
begin
  a := Add(TTyEdit, 10, 10, 100, 28, cEdit);
  b := Add(TTyEdit, 120, 10, 100, 28, cEdit);
  a.AnchorSide[akRight].Control := b;
  a.AnchorSide[akRight].Side := asrTop;
  b.AnchorSide[akLeft].Control := a;
  b.AnchorSide[akLeft].Side := asrBottom;
  Show;
  Grow(50, 0);
  AssertTrue('it comes to an end', FBox.ContentWidth < 1000);
end;

procedure TTyScrollBoxAnchorsTest.FreeTheVictim(Sender: TObject);
begin
  FreeAndNil(FVictim);
end;

procedure TTyScrollContentAnchorsTest.TestAControlFreedWhileScrolling;
var
  first: TControl;
  last: TTyPanel;
  e: TControl;
begin
  { the last control that is moved takes the first one away }
  first := Add(TTyEdit, 10, 10, 200, 28, cEdit);
  e := Add(TTyEdit, 10, 50, 200, 28, cEdit);
  last := TTyPanel(Add(TTyPanel, 10, 90, 700, 40, [akLeft, akTop]));
  Show;
  FVictim := first;
  last.OnChangeBounds := @FreeTheVictim;
  FBox.ScrollTo(40, 0);
  Forms.Application.ProcessMessages;
  AssertNull('it went', FVictim);
  AssertEquals('the other one moved', -30, e.Left);
  FBox.ScrollTo(0, 0);
  AssertEquals(10, e.Left);
end;

initialization
  RegisterClasses([TTyScrollBox, TTyEdit]);
  RegisterTest(TTyScrollBoxAnchorsTest);
  RegisterTest(TTyScrollContentAnchorsTest);
end.
