unit test.paintparts.toolwindows;
{$mode objfpc}{$H+}

{ #654: a tool window bar works out only what a repaint asks for. How that is checked:
  test.paintparts. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Types, Math, Graphics, Controls, Forms, ImgList, StdCtrls, LCLType, LCLIntf,
  fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.ToolWindows, tyControls.ToolWindows.Layout, tyControls.Icons.Lucide, test.paintparts;

type
  TPartsBar = class(TTyToolWindowBar)
  public
    Log: TAskLog;
    procedure Invalidate; override;
    procedure InvalidatePart(const ARect: TRect); override;
    procedure XMove(X, Y: Integer);
    procedure XLeave;
  end;

  TDrawingBar = class(TPartsBar)
  protected
    procedure Paint; override;
  end;

  TPartsBarClass = class of TPartsBar;

  TTyToolBarPaintPartsTest = class(TPartsCase)
  private
    FBarClass: TPartsBarClass;
    FBadges: Integer;
    procedure HBadge(Sender: TObject; AValue: Integer; var AText: string; var AVisible: Boolean);
    procedure SetUp; override;
    { how many tokens a paint of APart has asked the theme for }
    function Lookups(ABar: TPartsBar; const APart: TRect): Integer;
    function NewBar(APlacement: TTyToolWindowPlacement; ACount: Integer = 6): TPartsBar;
  published
    procedure TestTheStrip;
    procedure TestBadgesAndMarksOutsideTheirCell;
    procedure TestTheHostedTabRow;
    procedure TestCellsOutsideAreNotWorkedOut;
    procedure TestThePointerAsksForItsCellsOnly;
    procedure TestAMarkAsFarOutAsACellMayHaveIt;
    procedure TestThePointerOnTheOverflowButton;
    procedure TestThePointerOnTheEdgeAsksForTheEdgeOnly;
    procedure TestTheWholeBarIsAskedForWhenOthersDrawOnIt;
    procedure TestPaintMessages;
  end;

implementation

procedure TPartsBar.Invalidate;
begin
  if Log <> nil then Inc(Log.Whole);
  inherited Invalidate;
end;

procedure TPartsBar.InvalidatePart(const ARect: TRect);
begin
  if Log <> nil then Log.Add(ARect);
  inherited InvalidatePart(ARect);
end;

procedure TPartsBar.XMove(X, Y: Integer);
begin
  MouseMove([], X, Y);
end;

procedure TPartsBar.XLeave;
begin
  MouseLeave;
end;

procedure TDrawingBar.Paint;
begin
  inherited Paint;
end;

{ ---- TTyToolBarPaintPartsTest ----------------------------------------------- }

procedure TTyToolBarPaintPartsTest.HBadge(Sender: TObject; AValue: Integer; var AText: string;
  var AVisible: Boolean);
begin
  Inc(FBadges);
  if AValue = 4 then AText := 'a word much longer than the strip is wide';
end;

procedure TTyToolBarPaintPartsTest.SetUp;
begin
  inherited SetUp;
  FBarClass := TPartsBar;
end;

function TTyToolBarPaintPartsTest.NewBar(APlacement: TTyToolWindowPlacement;
  ACount: Integer): TPartsBar;
var
  i: Integer;
  w: TTyToolWindow;
  l: TTyLucideImageList;
begin
  l := TTyLucideImageList.Create(FForm);
  l.Names.Text := 'house' + LineEnding + 'bell' + LineEnding + 'book';
  Result := FBarClass.Create(FForm);
  Result.Controller := FCtl;
  Result.Placement := APlacement;
  Result.Align := alNone;
  Result.Parent := FForm;
  Result.Images := l;
  for i := 0 to ACount - 1 do
  begin
    w := TTyToolWindow.Create(FForm);
    w.Caption := 'Tool ' + IntToStr(i);
    w.ShowBadge := i < 4;
    w.ImageName := l.Names[i mod 3];
    w.Parent := Result;
  end;
  Result.HandleNeeded;
  Result.SetBounds(0, 0, cW, cH);
  Result.ActiveWindow := Result.Windows[1];
end;

procedure TTyToolBarPaintPartsTest.TestTheStrip;
var
  b: TPartsBar;
  p: TTyToolWindowPlacement;
begin
  for p := twpLeft to twpRight do
  begin
    b := NewBar(p);
    b.Commands.Add.ImageName := 'bell';
    b.Commands.Add.ImageName := 'book';
    CheckParts('the strip', b);
    CheckParts('at a device scale of 2', b, 2);
    CheckPartsRetina('the strip', b);
    b.XMove(b.StripItemRect(2).Left + 9, b.StripItemRect(2).Top + 9);
    CheckParts('a cell lit', b);
    b.Height := 150;
    CheckParts('too low for its cells', b);
    b.Font.PixelsPerInch := 144;
    CheckParts('at 150%', b);
    b.Free;
  end;
end;

procedure TTyToolBarPaintPartsTest.TestBadgesAndMarksOutsideTheirCell;
var
  b: TPartsBar;
  p: TTyToolWindowPlacement;
begin
  for p := twpLeft to twpRight do
  begin
    b := NewBar(p);
    b.Windows[0].BadgeValue := 5;
    b.Windows[1].BadgeValue := 120;
    b.Windows[2].BadgeValue := 4;
    b.Windows[2].OnBadgeDisplay := @HBadge;
    b.Windows[3].BadgeValue := 1;
    b.Windows[3].BadgeDot := True;
    CheckParts('badges', b);
    b.BiDiMode := bdRightToLeft;
    CheckParts('mirrored', b);
    FCtl.StyleOverride := ' TyToolWindowStripItem { outline: 2px #ff0000; outline-offset: -7px; }';
    CheckParts('rings outside their cell', b);
    b.Images := BakedIcons(60);
    CheckParts('images larger than their cell', b);
    FCtl.StyleOverride := '';
    b.Free;
  end;
end;

procedure TTyToolBarPaintPartsTest.TestTheHostedTabRow;
var
  b: TPartsBar;
begin
  b := NewBar(twpBottom);
  b.Windows[0].BadgeValue := 5;
  b.Windows[2].BadgeValue := 120;
  b.Windows[1].Enabled := False;   { the current page: the bar shows the tabs itself }
  CheckParts('the row of tabs', b);
  FCtl.StyleOverride := ' :root { --badge-min-size: 50px; }';
  CheckSweep('badges higher than the row', b);
  FCtl.StyleOverride := ' :root { --glyph-chevron-size: 44px; }';
  b.Width := 220;
  AssertTrue('the row has an overflow button', b.TabRowHost.Geom.Overflow.Right > 0);
  CheckSweep('an overflow mark larger than its button', b);
  b.Width := cW;
  FCtl.StyleOverride := '';
  b.BiDiMode := bdRightToLeft;
  CheckParts('mirrored', b);
end;

function TTyToolBarPaintPartsTest.Lookups(ABar: TPartsBar; const APart: TRect): Integer;
begin
  { what the theme has answered once it answers from memory: another text, the same theme }
  FCtl.StyleOverride := FCtl.StyleOverride + ' ';
  Result := FCtl.Model.TokenLookupsForTest;
  Picture(ABar, RectsOf([APart]), 1).Free;
  Result := FCtl.Model.TokenLookupsForTest - Result;
end;

procedure TTyToolBarPaintPartsTest.TestCellsOutsideAreNotWorkedOut;
var
  b: TPartsBar;
  i: Integer;
  r: TRect;
  g: TTyToolWindowHeaderGeom;
begin
  b := NewBar(twpLeft);
  for i := 0 to 5 do
  begin
    b.Windows[i].ShowBadge := True;
    b.Windows[i].BadgeValue := 5;
    b.Windows[i].OnBadgeDisplay := @HBadge;
  end;
  b.Height := 420;
  Picture(b, nil, 1).Free;
  FBadges := 0;
  Picture(b, nil, 1).Free;
  AssertEquals('all of it: every badge', 6, FBadges);
  r := b.StripItemRect(0);
  FBadges := 0;
  Picture(b, RectsOf([Rect(r.Left + 4, r.Top + 4, r.Right - 4, r.Bottom - 4)]), 1).Free;
  AssertTrue(Format('the first cell: %d of 6', [FBadges]), FBadges in [1, 2]);
  FBadges := 0;
  Picture(b, RectsOf([Rect(0, 400, 20, 420)]), 1).Free;
  AssertEquals('the empty end of the strip', 0, FBadges);
  CheckPrepared('a bar', b, r);
  { its images: one is drawn, and so kept by the collection, when its cell is first painted }
  b := NewBar(twpLeft, 3);
  b.Images := CountedIcons;
  FCtl.StyleOverride := Format(':root { %s: %dpx; }', [TyToolWindowGlyphSizeVar, cCountedEdge]);
  for i := 0 to 2 do b.Windows[i].ImageName := 'i' + IntToStr(i);
  for i := 3 to 5 do b.Commands.Add.ImageName := 'i' + IntToStr(i);
  b.Height := 420;
  AssertEquals('nothing drawn yet', 0, IconsDrawn);
  r := b.StripItemRect(0);
  Picture(b, RectsOf([Rect(r.Left, r.Top, r.Right, r.Top + 9)]), 1).Free;
  i := IconsDrawn;
  AssertTrue(Format('the first cell: %d images', [i]), i in [1, 2]);
  r := b.CommandRect(2);
  Picture(b, RectsOf([Rect(r.Left, r.Bottom - 9, r.Right, r.Bottom)]), 1).Free;
  AssertTrue(Format('the last command and at most its neighbour: %d more', [IconsDrawn - i]),
    IconsDrawn - i in [1, 2]);
  { the overflow button: its mark asks the theme what it looks like }
  b := NewBar(twpLeft, 6);
  for i := 0 to 5 do b.Windows[i].ShowBadge := False;   { they ask the theme too }
  b.Height := 150;
  r := b.BarLayout.Overflow;
  AssertTrue('there is an overflow button', r.Bottom > r.Top);
  Picture(b, nil, 1).Free;
  AssertTrue('painted only with its cell',
    Lookups(b, Rect(150, 100, 152, 102)) < Lookups(b, Rect(r.Left + 9, r.Top + 9, r.Left + 11, r.Top + 11)));
  { the row of tabs }
  b := NewBar(twpBottom);
  for i := 0 to 5 do b.Windows[i].ShowBadge := False;
  b.Width := 700;
  b.Windows[1].Enabled := False;
  AssertEquals('all the tabs', 6, TextsDrawn(b, nil));
  AssertTrue('one end of the row', TextsDrawn(b, RectsOf([Rect(0, 0, 12, 40)])) <= 1);
  AssertEquals('below the row', 0, TextsDrawn(b, RectsOf([Rect(0, cH - 30, cW, cH)])));
  r := b.TabRowHost.Row;
  g := b.TabRowHost.Geom;
  AssertTrue('there is a button at the end of the row', g.Collapse.Right > g.Collapse.Left);
  AssertTrue('painted only with its place',
    Lookups(b, Rect(b.Width div 2, r.Top + 4, b.Width div 2 + 2, r.Top + 6))
    < Lookups(b, Rect(r.Left + g.Collapse.Left + 4, r.Top + 4, r.Left + g.Collapse.Left + 6, r.Top + 6)));
end;

procedure TTyToolBarPaintPartsTest.TestThePointerAsksForItsCellsOnly;
var
  b: TPartsBar;
  before, after: TBGRABitmap;
  r: TRect;
  area, step: Integer;
  names: array[0..4] of string = ('a cell', 'the next cell', 'a command', 'another command', 'out');
begin
  FCtl.StyleOverride := ' TyToolWindowStripItem:hover { background: #ff8800; }'
    + ' TyToolWindowStripCommand:hover { background: #ff8800; }';
  b := NewBar(twpLeft, 3);
  b.Commands.Add.ImageName := 'bell';
  b.Commands.Add.ImageName := 'book';
  Picture(b, nil, 1).Free;
  r := b.StripItemRect(0);
  area := 9 * Sqr(Max(r.Right - r.Left, r.Bottom - r.Top));
  b.Log := FLog;
  before := Picture(b, nil, 1);
  after := nil;
  try
    for step := 0 to 4 do
    begin
      FLog.Clear;
      case step of
        0: r := b.StripItemRect(0);
        1: r := b.StripItemRect(1);
        2: r := b.CommandRect(0);
        3: r := b.CommandRect(1);
      end;
      if step < 4 then b.XMove((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2)
      else b.XLeave;
      after := Picture(b, nil, 1);
      CheckAsked(names[step], before, after, 2 * area);
      FreeAndNil(before);
      before := after;
      after := nil;
    end;
  finally
    before.Free;
    after.Free;
    b.Log := nil;
  end;
end;

procedure TTyToolBarPaintPartsTest.TestAMarkAsFarOutAsACellMayHaveIt;
var
  b: TPartsBar;
  before, after: TBGRABitmap;
  p: TTyToolWindowPlacement;
  r: TRect;
  h: Integer;
begin
  { a ring round the lit cell, one cell further out: the last pixels that may belong to it }
  for p := twpLeft to twpRight do
  begin
    FCtl.StyleOverride := '';
    b := NewBar(p, 5);
    Picture(b, nil, 1).Free;
    r := b.StripItemRect(2);
    h := Max(r.Bottom - r.Top, r.Right - r.Left);
    FCtl.StyleOverride := Format(' TyToolWindowStripItem:hover { outline: 1px #ff0000; outline-offset: -%dpx; }', [h]);
    Picture(b, nil, 1).Free;
    b.Log := FLog;
    before := Picture(b, nil, 1);
    after := nil;
    try
      FLog.Clear;
      b.XMove((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
      after := Picture(b, nil, 1);
      CheckAsked('the ring comes', before, after, 9 * h * h);
      b.Log := nil;
      CheckSweep('and is repainted in parts', b);
    finally
      before.Free;
      after.Free;
      b.Log := nil;
    end;
    b.Free;
  end;
end;

procedure TTyToolBarPaintPartsTest.TestThePointerOnTheOverflowButton;
var
  b: TPartsBar;
  before, after: TBGRABitmap;
  r: TRect;
begin
  FCtl.StyleOverride := ' TyToolWindowOverflow:hover { background: #ff8800; }';
  b := NewBar(twpLeft, 6);
  b.Height := 150;
  Picture(b, nil, 1).Free;
  r := b.BarLayout.Overflow;
  b.Log := FLog;
  before := Picture(b, nil, 1);
  after := nil;
  try
    FLog.Clear;
    b.XMove((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
    after := Picture(b, nil, 1);
    CheckAsked('lit', before, after, 9 * Sqr(Max(r.Right - r.Left, r.Bottom - r.Top)));
  finally
    before.Free;
    after.Free;
    b.Log := nil;
  end;
end;

procedure TTyToolBarPaintPartsTest.TestThePointerOnTheEdgeAsksForTheEdgeOnly;
var
  b: TPartsBar;
  before, after: TBGRABitmap;
  p: TTyToolWindowPlacement;
  r: TRect;
begin
  FCtl.StyleOverride := ' TyToolWindowEdge:hover { background: #ff8800; }';
  for p := twpLeft to twpRight do
  begin
    b := NewBar(p);
    Picture(b, nil, 1).Free;
    r := b.BarLayout.Edge;
    AssertTrue('there is an edge', r.Right > r.Left);
    b.Log := FLog;
    before := Picture(b, nil, 1);
    after := nil;
    try
      FLog.Clear;
      b.XMove((r.Left + r.Right) div 2, cH div 2);
      after := Picture(b, nil, 1);
      CheckAsked('the edge lit', before, after, (r.Right - r.Left) * (r.Bottom - r.Top));
      FreeAndNil(before);
      before := after;
      after := nil;
      FLog.Clear;
      b.XLeave;
      after := Picture(b, nil, 1);
      CheckAsked('and out', before, after, (r.Right - r.Left) * (r.Bottom - r.Top));
    finally
      before.Free;
      after.Free;
      b.Log := nil;
    end;
    b.Free;
  end;
end;

procedure TTyToolBarPaintPartsTest.TestTheWholeBarIsAskedForWhenOthersDrawOnIt;
const
  cNames: array[0..2] of string = ('nobody else', 'OnPaint', 'a class that overrides Paint');
var
  b: TPartsBar;
  way: Integer;
  r: TRect;
begin
  for way := 0 to High(cNames) do
  begin
    if way = 2 then FBarClass := TDrawingBar else FBarClass := TPartsBar;
    b := NewBar(twpLeft, 3);
    b.Commands.Add.ImageName := 'bell';
    if way = 1 then b.OnPaint := @HOnPaint;
    Picture(b, nil, 1).Free;
    b.Log := FLog;
    FLog.Clear;
    r := b.StripItemRect(0);
    b.XMove(r.Left + 9, r.Top + 9);
    CheckAskedWhole(cNames[way] + ', a cell', way > 0);
    r := b.CommandRect(0);
    b.XMove(r.Left + 9, r.Top + 9);
    { out of a cell and into a command: two changes }
    if way > 0 then AssertEquals(cNames[way] + ', a command', 2, FLog.Whole);
    if way > 0 then FLog.Whole := 1;
    CheckAskedWhole(cNames[way] + ', a command', way > 0);
    b.XLeave;
    CheckAskedWhole(cNames[way] + ', out', way > 0);
    r := b.BarLayout.Edge;
    b.XMove((r.Left + r.Right) div 2, cH div 2);
    CheckAskedWhole(cNames[way] + ', the edge', way > 0);
    b.Log := nil;
    b.Free;
  end;
end;

procedure TTyToolBarPaintPartsTest.TestPaintMessages;
var
  b: TPartsBar;
begin
  b := NewBar(twpLeft);
  b.Windows[0].BadgeValue := 5;
  CheckMessages('a bar', b);
  CheckWindowIsAsked(b);
end;

initialization
  RegisterTest(TTyToolBarPaintPartsTest);
end.
