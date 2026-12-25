unit test.treeview.vcl;
{ TTyTreeView: what the 4.0 line's test of this name covers and 3.0 has too.

    TTreeWideIconTest          #706  node icons wider than the indent

  The trees here are on an inline theme (white ground, black text, a blue selection), 20 px
  rows at 96 PPI, no root lines, so that where something is drawn can be read off pixels and
  the hit test. }
{$mode objfpc}{$H+}
interface

uses
  Classes, SysUtils, Types, Math, Graphics, Controls, Forms, LCLType, ImgList,
  fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Controller, tyControls.Columns, tyControls.TreeView,
  tyControls.ImageCollection, tyControls.Edit;

type
  { Opens what the tests drive: the editor and the paint. }
  TTvVclAccess = class(TTyTreeView)
  private
    function  GetEditor: TTyEdit;
  public
    function  XRender: TBGRABitmap;
    function  XRenderAt(APPI: Integer): TBGRABitmap;
    procedure XDragState(ASource, ATarget: PTyTreeNode; AMode: TTyTreeDropMode);
    property  Editor: TTyEdit read GetEditor;
  end;

  { The tree, its theme and the pixel / hit-test readers every suite here uses. }
  TTreeVclTestBase = class(TTestCase)
  protected
    FCtl: TTyStyleController;
    FTree: TTvVclAccess;
    procedure SetUp; override;
    procedure TearDown; override;
    { the y through the middle of Node's row }
    function  MidY(ANode: PTyTreeNode): Integer;
    { the first / last x on Node's row the hit test calls APart; -1 when none does }
    function  FirstX(APart: TTyTreeHitPart; ANode: PTyTreeNode): Integer;
    function  LastX(APart: TTyTreeHitPart; ANode: PTyTreeNode): Integer;
    { the node of item I }
    function  N(I: Integer): PTyTreeNode;
  end;

  { #706: node icons wider than the indent. }
  TTreeWideIconTest = class(TTreeVclTestBase)
  private
    FList: TImageList;
    function  SizedList(AW, AH: Integer): TImageList;
    procedure UseIcons(AW, AH: Integer);
    procedure Span(ABmp: TBGRABitmap; const AR: TRect; AInk: Boolean; out AFirst, ALast: Integer);
    procedure CheckCaptionClearOfIcon(const AWhat: string; AIconW: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheCaptionStartsRightOfTheIcon;
    procedure TestInAColumnTreeToo;
    procedure TestAnIconThatFitsLeavesEverythingWhereItWas;
    procedure TestMirroredWithACheckBoxAt150;
    procedure TestTheEditorAndTheDropMarkFollowTheCaption;
    procedure TestTheScrollWidthCountsTheIcon;
    procedure TestAnIconThatIsNotSquareStaysInItsPlace;
  end;

implementation

const
  THEME_CSS =
    'TyTreeView { background: #FFFFFF; border-width: 0px; padding: 0px; } ' +
    'TyTreeNode { background: none; color: #000000; } ' +
    'TyTreeNode:selected { background: #3B82F6; color: #FFFFFF; }';

{ ── access ────────────────────────────────────────────────────────────────── }

function TTvVclAccess.GetEditor: TTyEdit;
begin
  Result := InlineEditor;
end;

procedure TTvVclAccess.XDragState(ASource, ATarget: PTyTreeNode; AMode: TTyTreeDropMode);
begin
  SetActiveDragState(ASource, ATarget, AMode);
end;

function TTvVclAccess.XRender: TBGRABitmap;
begin
  Result := XRenderAt(96);
end;

function TTvVclAccess.XRenderAt(APPI: Integer): TBGRABitmap;
var
  b: TBitmap;
begin
  b := TBitmap.Create;
  try
    b.PixelFormat := pf32bit;
    b.SetSize(Width, Height);
    b.Canvas.Brush.Color := clWhite;
    b.Canvas.FillRect(0, 0, Width, Height);
    RenderTo(b.Canvas, Rect(0, 0, Width, Height), APPI);
    Result := TBGRABitmap.Create(Width, Height);
    Result.Assign(b);
  finally
    b.Free;
  end;
end;

{ ── base ──────────────────────────────────────────────────────────────────── }

procedure TTreeVclTestBase.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(THEME_CSS);
  FTree := TTvVclAccess.Create(nil);
  FTree.Controller := FCtl;
  FTree.Font.PixelsPerInch := 96;
  FTree.DefaultNodeHeight := 20;
  FTree.SetBounds(0, 0, 300, 200);
  FTree.ShowRoot := False;
  FTree.ShowTreeLines := False;
  FTree.StyleOverride := '--treeview-margin: 0px';
end;

procedure TTreeVclTestBase.TearDown;
begin
  FreeAndNil(FTree);
  FreeAndNil(FCtl);
end;

function TTreeVclTestBase.N(I: Integer): PTyTreeNode;
begin
  Result := FTree.Items[I].Node;
end;

function TTreeVclTestBase.MidY(ANode: PTyTreeNode): Integer;
var
  r: TRect;
begin
  AssertTrue('precondition: the node is on screen', FTree.GetCellRect(ANode, -1, r));
  Result := (r.Top + r.Bottom) div 2;
end;

function TTreeVclTestBase.FirstX(APart: TTyTreeHitPart; ANode: PTyTreeNode): Integer;
var
  x, y: Integer;
  part: TTyTreeHitPart;
begin
  y := MidY(ANode);
  for x := 0 to FTree.Width - 1 do
    if (FTree.GetNodeAtPoint(x, y, part) = ANode) and (part = APart) then Exit(x);
  Result := -1;
end;

function TTreeVclTestBase.LastX(APart: TTyTreeHitPart; ANode: PTyTreeNode): Integer;
var
  x, y: Integer;
  part: TTyTreeHitPart;
begin
  y := MidY(ANode);
  for x := FTree.Width - 1 downto 0 do
    if (FTree.GetNodeAtPoint(x, y, part) = ANode) and (part = APart) then Exit(x);
  Result := -1;
end;

{ ── #706 icons wider than the indent ──────────────────────────────────────── }

function TTreeWideIconTest.SizedList(AW, AH: Integer): TImageList;
var
  b: TBitmap;
begin
  Result := TImageList.Create(nil);
  Result.Width := AW;
  Result.Height := AH;
  b := TBitmap.Create;
  try
    b.PixelFormat := pf24bit;
    b.SetSize(AW, AH);
    b.Canvas.Brush.Color := RGBToColor(255, 0, 0);
    b.Canvas.FillRect(0, 0, AW, AH);
    Result.Add(b, nil);
  finally
    b.Free;
  end;
end;

procedure TTreeWideIconTest.SetUp;
begin
  inherited SetUp;
  FTree.DefaultNodeHeight := 28;   { a 24 px icon does not hang over the row }
end;

procedure TTreeWideIconTest.TearDown;
begin
  if FTree <> nil then FTree.Images := nil;
  FreeAndNil(FList);
  inherited TearDown;
end;

procedure TTreeWideIconTest.UseIcons(AW, AH: Integer);
var
  old: TImageList;
begin
  old := FList;
  FList := SizedList(AW, AH);
  FTree.Images := FList;
  old.Free;
end;

{ the first and the last column of AR in which a pixel is ink: dark (AInk), or the icon's red }
procedure TTreeWideIconTest.Span(ABmp: TBGRABitmap; const AR: TRect; AInk: Boolean;
  out AFirst, ALast: Integer);
var
  x, y: Integer;
  p: TBGRAPixel;
  hit: Boolean;
begin
  AFirst := -1;
  ALast := -1;
  for x := Max(0, AR.Left) to Min(ABmp.Width, AR.Right) - 1 do
    for y := Max(0, AR.Top) to Min(ABmp.Height, AR.Bottom) - 1 do
    begin
      p := ABmp.GetPixel(x, y);
      if AInk then hit := (p.red < 110) and (p.green < 110) and (p.blue < 110)
      else hit := (p.red > 215) and (p.green < 40) and (p.blue < 40);
      if not hit then Continue;
      if AFirst < 0 then AFirst := x;
      ALast := x;
      Break;
    end;
end;

procedure TTreeWideIconTest.CheckCaptionClearOfIcon(const AWhat: string; AIconW: Integer);
var
  bmp: TBGRABitmap;
  r: TRect;
  left0, ink0, red0, red1, ink1, img, x: Integer;
  lst: TCustomImageList;
  part: TTyTreeHitPart;
begin
  { where the caption's first dark pixel is from its left edge, read off a tree with no icon }
  lst := FTree.Images;
  FTree.Images := nil;
  AssertTrue(AWhat + ': precondition: the row is on screen', FTree.DisplayTextLeft(N(0), left0));
  AssertTrue(FTree.GetCellRect(N(0), -1, r));
  bmp := FTree.XRender;
  try
    Span(bmp, r, True, ink0, x);
  finally
    bmp.Free;
  end;
  AssertTrue(AWhat + ': precondition: the caption is drawn', ink0 >= left0);
  Dec(ink0, left0);

  FTree.Images := lst;
  img := FirstX(hpImage, N(0));
  AssertEquals(AWhat + ': the icon''s place is as wide as the icon', img + AIconW - 1,
    LastX(hpImage, N(0)));
  AssertTrue(AWhat + ': the label follows it',
    (FTree.GetNodeAtPoint(img + AIconW, MidY(N(0)), part) = N(0)) and (part = hpLabel));
  bmp := FTree.XRender;
  try
    Span(bmp, r, False, red0, red1);
    AssertEquals(AWhat + ': the icon is drawn from its place''s edge', img, red0);
    AssertEquals(AWhat + ': all of it', img + AIconW - 1, red1);
    AssertTrue(FTree.DisplayTextLeft(N(0), left0));
    AssertEquals(AWhat + ': the caption starts at the gap after the icon', img + AIconW + 2, left0);
    Span(bmp, r, True, ink1, x);
    AssertEquals(AWhat + ': and nothing of it is under the icon', left0 + ink0, ink1);
  finally
    bmp.Free;
  end;
end;

{ Breaks when the image slot is Indent wide whatever the icon is: the icon, drawn after the
  text, covers the first 8 px of the caption, and the hit test calls them the label. }
procedure TTreeWideIconTest.TestTheCaptionStartsRightOfTheIcon;
begin
  FTree.Items.AddChild(nil, 'HHHH').ImageIndex := 0;
  UseIcons(24, 24);
  CheckCaptionClearOfIcon('Indent 16', 24);
  { the indent moves the levels, not the icon's place }
  FTree.Indent := 4;
  CheckCaptionClearOfIcon('Indent 4', 24);
end;

{ The same through the multi-column paint, in a main column that is not the first one. }
procedure TTreeWideIconTest.TestInAColumnTreeToo;
begin
  FTree.Items.AddChild(nil, 'HHHH').ImageIndex := 0;
  FTree.Header.Columns.Add.Width := 60;
  FTree.Header.Columns.Add.Width := 200;
  FTree.Header.MainColumn := 1;
  UseIcons(24, 24);
  CheckCaptionClearOfIcon('main column 1', 24);
end;

{ Breaks when an icon no wider than the indent moves anything: its place is as wide as the indent
  then, as it always was, at every scaling, with and without a check box, in both directions. }
procedure TTreeWideIconTest.TestAnIconThatFitsLeavesEverythingWhereItWas;
var
  ppi, w, lvl, ind, x, img: Integer;
  chk, rtl: Boolean;
  s: string;
  nd: PTyTreeNode;
begin
  with FTree.Items.AddChild(nil, 'HHHH') do ImageIndex := 0;
  with FTree.Items.AddChild(FTree.Items[0], 'HHHH') do ImageIndex := 0;
  FTree.Options := FTree.Options + [toCheckSupport];
  FTree.Expanded[N(0)] := True;
  for w in [8, 16] do
  begin
    UseIcons(w, w);
    for ppi in [96, 144] do
      for chk := False to True do
        for rtl := False to True do
          for lvl := 0 to 1 do
          begin
            FTree.Font.PixelsPerInch := ppi;
            if rtl then FTree.BiDiMode := bdRightToLeft else FTree.BiDiMode := bdLeftToRight;
            nd := N(lvl);
            if chk then FTree.Items[lvl].CheckType := ctCheckBox
            else FTree.Items[lvl].CheckType := ctNone;
            s := Format('icon %d at %d ppi, level %d, box %s, mirrored %s: ',
              [w, ppi, lvl, BoolToStr(chk, True), BoolToStr(rtl, True)]);
            ind := MulDiv(16, ppi, 96);
            img := ind * (lvl + Ord(chk));      { a check box is 16 px, as wide as the indent }
            if rtl then img := FTree.Width - img - ind;
            AssertEquals(s + 'the icon''s place', img, FirstX(hpImage, nd));
            AssertEquals(s + 'as wide as the indent', img + ind - 1, LastX(hpImage, nd));
            if rtl then Continue;
            AssertTrue(FTree.DisplayTextLeft(nd, x));
            AssertEquals(s + 'the caption', img + ind + MulDiv(2, ppi, 96), x);
          end;
  end;
  FTree.Font.PixelsPerInch := 96;
  FTree.BiDiMode := bdLeftToRight;
  FTree.Items[0].CheckType := ctNone;
  FTree.Indent := 32;
  UseIcons(24, 24);
  AssertEquals('an icon that fits a wider indent', 31, LastX(hpImage, N(0)));
end;

{ 150%, right to left, with a check box: every slot in its place from the right edge, the icon at
  1.5 times its size, the caption left of it. Breaks when the slot is taken in logical pixels, or
  widened after the walk was reflected. }
procedure TTreeWideIconTest.TestMirroredWithACheckBoxAt150;
var
  coll: TTyImageCollection;
  lst: TTyVirtualImageList;
  bmp: TBGRABitmap;
  r, tr: TRect;
  a, b: Integer;
begin
  coll := TTyImageCollection.Create(nil);
  lst := TTyVirtualImageList.Create(nil);
  try
    bmp := TBGRABitmap.Create(48, 48, BGRA(255, 0, 0));
    try coll.AddBitmap('red', bmp); finally bmp.Free; end;
    lst.Collection := coll;
    lst.DefaultSize := 24;
    lst.Names.Text := 'red';
    FTree.Font.PixelsPerInch := 144;
    FTree.BiDiMode := bdRightToLeft;
    FTree.Options := FTree.Options + [toCheckSupport];
    FTree.Images := lst;
    with FTree.Items.AddChild(nil, 'HHHH') do
    begin
      ImageIndex := 0;
      CheckType := ctCheckBox;
    end;
    AssertEquals('the check box at the right edge', 300 - 24, FirstX(hpCheckBox, N(0)));
    AssertEquals('the icon left of that, 36 px wide', 276 - 36, FirstX(hpImage, N(0)));
    AssertEquals('up to the check box', 275, LastX(hpImage, N(0)));
    AssertTrue(FTree.DisplayRect(N(0), True, tr));
    AssertEquals('the caption ends at the gap before the icon', 240 - 3, tr.Right);
    AssertTrue(FTree.DisplayRect(N(0), False, r));
    bmp := FTree.XRenderAt(144);
    try
      Span(bmp, r, False, a, b);
      AssertEquals('the icon is drawn there', 240, a);
      AssertEquals('all of it', 275, b);
      Span(bmp, Rect(r.Left, r.Top, 276, r.Bottom), True, a, b);
      AssertTrue('the caption is drawn', a >= 0);
      AssertTrue('left of the icon', b < 240);
    finally
      bmp.Free;
    end;
  finally
    FTree.Images := nil;
    lst.Free;
    coll.Free;
  end;
end;

{ Breaks when the in-place editor, or the line that marks a drop, keeps a place of its own for
  the caption. }
procedure TTreeWideIconTest.TestTheEditorAndTheDropMarkFollowTheCaption;
var
  bmp: TBGRABitmap;
  r: TRect;
  x, first: Integer;
begin
  FTree.Items.AddChild(nil, 'Alpha').ImageIndex := 0;
  FTree.Items.AddChild(nil, 'Beta').ImageIndex := 0;
  UseIcons(24, 24);
  FTree.Options := FTree.Options + [toEditable, toNodeDrag];
  AssertTrue('the editor opens', FTree.EditNode(N(0), -1));
  AssertEquals('over the caption', 24 + 2, FTree.Editor.Left);
  FTree.CancelEdit;
  FTree.XDragState(N(0), N(1), dmAbove);
  AssertTrue(FTree.GetCellRect(N(1), -1, r));
  bmp := FTree.XRender;
  try
    first := -1;
    for x := 0 to 299 do
      if (bmp.GetPixel(x, r.Top).blue > 200) and (bmp.GetPixel(x, r.Top).red < 100) then
      begin
        first := x;
        Break;
      end;
    AssertEquals('the drop line starts at the caption', 24 + 2, first);
  finally
    bmp.Free;
    FTree.EndNodeDrag;
  end;
end;

{ Breaks when the horizontal range is measured with an icon as wide as the indent. }
procedure TTreeWideIconTest.TestTheScrollWidthCountsTheIcon;
var
  r0: Integer;
begin
  FTree.Items.AddChild(nil, 'A rather long caption to measure').ImageIndex := 0;
  UseIcons(16, 16);
  FTree.XRender.Free;
  r0 := FTree.RangeX;
  AssertTrue('precondition: measured', r0 > 0);
  UseIcons(24, 24);
  FTree.XRender.Free;
  AssertEquals('wider by what the icon is wider', r0 + 8, FTree.RangeX);
end;

{ A list of LCL's need not be square: such an icon is centred in a square as high as it is, so a
  wide one began left of its place, over the check box, and a tall one ended right of it.
  Breaks when a place that is wide enough is not where the icon is drawn, in either paint. }
procedure TTreeWideIconTest.TestAnIconThatIsNotSquareStaysInItsPlace;
var
  what: string;

  procedure Check(AW, AH, AFirst, ALast: Integer);
  var
    bmp: TBGRABitmap;
    r: TRect;
    a, b: Integer;
  begin
    UseIcons(AW, AH);
    AssertTrue(FTree.GetCellRect(N(0), -1, r));
    bmp := FTree.XRender;
    try
      Span(bmp, r, False, a, b);
      AssertEquals(Format('%s %d x %d: the first column of the icon', [what, AW, AH]), AFirst, a);
      AssertEquals(Format('%s %d x %d: the last', [what, AW, AH]), ALast, b);
    finally
      bmp.Free;
    end;
  end;

var
  columns: Boolean;
begin
  FTree.Options := FTree.Options + [toCheckSupport];
  with FTree.Items.AddChild(nil, 'HHHH') do
  begin
    ImageIndex := 0;
    CheckType := ctCheckBox;   { 16 px }
  end;
  for columns := False to True do
  begin
    if columns then
    begin
      FTree.Header.Columns.Add.Width := 300;
      what := 'columns';
    end
    else
      what := 'no columns';
    FTree.BiDiMode := bdLeftToRight;
    Check(24, 12, 16, 16 + 23);
    Check(16, 24, 16, 16 + 15);
    { it fits in the indent and never reached the caption: where it always was }
    Check(16, 12, 16 - 2, 16 + 13);
    { mirrored, the caption is on the other side: a wide one that fits reached it }
    FTree.BiDiMode := bdRightToLeft;
    Check(24, 12, 300 - 16 - 24, 300 - 16 - 1);
    Check(16, 12, 300 - 16 - 16, 300 - 16 - 1);
  end;
end;

initialization
  RegisterTest(TTreeWideIconTest);
end.
