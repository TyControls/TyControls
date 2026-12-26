unit test.treeview.vcl;
{ TTyTreeView: what the 4.0 line's test of this name covers and 3.0 has too.

    TTreeWideIconTest          #706  node icons wider than the indent
    TTreeSelectFromCodeTest    #724  one node in the place of a multi-selection
    TTreeSelectedBoxTest       #725  the empty check box of a selected row
    TTreeMirroredScrollTest    #747  right to left, scrolled sideways
    TTreeRangeTest             #748  the horizontal range when the widest caption gets shorter

  The trees here are on an inline theme (white ground, black text, a blue selection), 20 px
  rows at 96 PPI, no root lines, so that where something is drawn can be read off pixels and
  the hit test. }
{$mode objfpc}{$H+}
interface

uses
  Classes, SysUtils, Types, Math, Graphics, Controls, Forms, LCLType, ImgList, ComCtrls,
  fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.Controller, tyControls.Columns, tyControls.TreeView,
  tyControls.ImageCollection, tyControls.Edit, tyControls.StyleModel, tyControls.BuiltinThemes;

type
  { Opens what the tests drive: the editor, the selection and the paint. }
  TTvVclAccess = class(TTyTreeView)
  private
    function  GetEditor: TTyEdit;
  protected
    procedure DoGetText(Node: PTyTreeNode; var AText: string); override;
  public
    Invalidations: Integer;
    TextsAsked: Integer;       { how often a caption was asked for }
    procedure Invalidate; override;
    { these nodes selected and no others, the focus on the last, as Ctrl clicks leave them }
    procedure SelectNodes(const ANodes: array of PTyTreeNode);
    procedure XMouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure XMouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure XMouseMove(Shift: TShiftState; X, Y: Integer);
    procedure XMouseLeave;
    { how wide AText is in a plain row, 96 dots per inch }
    function  XTextWidth(const AText: string): Integer;
    function  XSelectionWalks: Cardinal;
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

  TNodes = array[0..4] of PTyTreeNode;

  { #724: what is selected from code, in a multi-select item tree -- A (A1, A2), B, C. FLog: the
    events since it was cleared, in order. }
  TTreeSelectFromCodeTest = class(TTreeVclTestBase)
  private
    FLog: string;
    FRefused: Integer;       { how often RefuseChange was asked }
    function  Item(const AText: string): PTyTreeNode;
    function  Selection: string;
    procedure LogChange(Sender: TTyTreeView; Node: PTyTreeNode);
    procedure LogFocus(Sender: TTyTreeView; Node: PTyTreeNode);
    procedure LogChanging(Sender: TTyTreeView; Node: PTyTreeNode; var Allowed: Boolean);
    procedure RefuseChange(Sender: TTyTreeView; Node: PTyTreeNode; var Allowed: Boolean);
    procedure LogSel(Sender: TObject);
    procedure LogEvents;
    procedure VirtualText(Sender: TTyTreeView; Node: PTyTreeNode; var Text: string);
    { a virtual tree of five nodes, whose node 3 is selected as it is made; the nodes }
    procedure MadeSelected(Sender: TTyTreeView; ParentNode, Node: PTyTreeNode;
      var InitStates: TTyNodeInitStates);
    procedure MakeVirtual(AMulti: Boolean; out A: TNodes);
    procedure MakeLogged(AExpand: Boolean);
    procedure Forget;
    { the events since Forget, and that the tree repainted just when there were any }
    procedure CheckLog(const AWhat, AExpected: string);
  published
    procedure TestNodeSelectedLeavesThatNodeAlone;
    procedure TestNodeSelectedOfTheOnlyOneIsNoChange;
    procedure TestNodeSelectedRefusedReleasesNothing;
    procedure TestFocusingANodeLeavesItAlone;
    procedure TestSelectedLeavesThatNodeAlone;
    procedure TestANodeMadeSelectedJoinsTheOthers;
    procedure TestInASingleSelectTreeItTakesThePlace;
    procedure TestOneAfterTheOtherWalksTheTreeOnce;
  end;

  { #725: a tree whose rows 0, 1 and 2 have an unchecked, a checked and a mixed box. }
  TTreeSelectedBoxTest = class(TTreeVclTestBase)
  private
    { the tree with row ASelected selected (-1: none), and where the 12 x 12 boxes are. AFaint:
      the selection is hidden, as it is where the tree does not have the focus }
    function  Paint(ASelected: Integer; AFaint: Boolean; out ABoxes: array of TRect): TBGRABitmap;
  protected
    procedure SetUp; override;
  published
    procedure TestAnEmptyBoxShowsOnASelectedRow;
    procedure TestAHiddenSelectionDrawsThePlainRowsBox;
  end;

  { #747: a tree without columns that reads from right to left moves with its horizontal
    bar. }
  TTreeMirroredScrollTest = class(TTreeVclTestBase)
  private
    FRed: TImageList;
    { the node of the item captioned AText }
    function  ItemNode(const AText: string): PTyTreeNode;
    { how many pixels of AR are within 40 of the colour }
    function  CountColour(ABmp: TBGRABitmap; const AR: TRect; R, G, B: Byte): Integer;
    function  Shot: TBGRABitmap;
    { every pixel of the view, and what is hit there, at several offsets: what the same tree
      has at that place of its content when it is wide enough to show all of it }
    procedure CheckTheViewIsAWindow(const AWhat: string);
    { do the two pictures have the same row of ANode? }
    function  SameRow(A, B: TBGRABitmap; ANode: PTyTreeNode): Boolean;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheViewIsAWindowOnTheContent;
    procedure TestAtRestALongCaptionIsDrawnAsItWas;
    procedure TestTheBarStartsAtTheRight;
    procedure TestTheExpanderIsClickedWhereItHasGone;
    procedure TestTheRectsMoveWithIt;
    procedure TestTheEditorMovesWithItAndStaysInTheView;
    procedure TestTheDropMarkStartsAtTheCaption;
    procedure TestLeftToRightIsAsItWas;
  end;

  { #748: the range of the horizontal bar once the widest row is no longer that wide. }
  TTreeRangeTest = class(TTreeVclTestBase)
  private
    FRed: TImageList;
    FTexts: TStringList;       { a virtual tree's, by the index of the root }
    FByRoom: Integer;          { RoomText: 0 a long or a short form, 1 cut to DisplayRect }
    FTenW: Integer;            { how wide ten 'w' are }
    procedure TextOf(Sender: TTyTreeView; Node: PTyTreeNode; var Text: string);
    procedure HigherRow(Sender: TTyTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      var ANodeHeight: Integer);
    procedure InitOpen(Sender: TTyTreeView; ParentNode, Node: PTyTreeNode;
      var InitStates: TTyNodeInitStates);
    procedure OneChild(Sender: TTyTreeView; Node: PTyTreeNode; var ChildCount: Cardinal);
    procedure RoomText(Sender: TTyTreeView; Node: PTyTreeNode; var Text: string);
    procedure SetTextByRoomAfter(Sender: TTyTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect);
    procedure EmptyItAfter(Sender: TTyTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect);
    procedure NothingAfter(Sender: TTyTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect);
    procedure LoadingText(Sender: TTyTreeView; Node: PTyTreeNode; var Text: string);
    { the pointer rests at height Y, on a row or on the horizontal bar when that is there: how
      many paints until neither changes; 40 = there is no end }
    function  PointerPaints(Y: Integer): Integer;
    { paints until none asks for another, as a window does: how many; 20 = there is no end }
    function  PaintsToSettle: Integer;
    { both bars as '--', 'H-', '-V' or 'HV' }
    function  Bars: string;
    procedure Paint;
    { the range a layout from scratch comes to }
    function  Fresh: Integer;
    { AShort short items, then the wide one }
    procedure Fill(AShort: Integer);
    procedure FillVirtual(ACount: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAShorterCaptionNarrowsIt;
    procedure TestTheOffsetStaysWhereItFits;
    procedure TestTheOffsetIsHeldToTheNewRange;
    procedure TestWithoutTheBarTheRowsGoDown;
    procedure TestWithoutEitherBarTheRowsGoToTheSide;
    procedure TestTheWidestRowOutOfViewIsShortened;
    procedure TestAChangeOutOfViewThatNarrowsNothing;
    procedure TestACheckBoxOutOfViewComesAndGoes;
    procedure TestARowMadeByThePaintKeepsIt;
    procedure TestAnItemRowMadeByThePaintKeepsIt;
    procedure TestATextThatDependsOnTheRoomSettles;
    procedure TestSuchATextDoesNotMakeTheBarsComeAndGo;
    procedure TestAnItemSetByTheRoomSettles;
    procedure TestWhatThePaintShortensNarrowsNothing;
    procedure TestTheBarUnderThePointerSettles;
    procedure TestAVirtualTreeNarrowsWithANewLayout;
    procedure TestALoadingTextNarrowsWithANewLayout;
    procedure TestARowLitWideLeavesTheRangeWide;
    procedure TestAnotherRowChangesNothing;
    procedure TestOneOfTwoAsWideIsShortened;
    procedure TestAnEmptyCaptionCountsAsNothing;
    procedure TestAnotherRowGrowsMeanwhile;
    procedure TestInsideAnUpdate;
    procedure TestScrollingAloneKeepsIt;
    procedure TestTheRowTheWidestWasIsGone;
    procedure TestAnOpenEditorGoesWithTheView;
    procedure TestInColumnsTheColumnsDecide;
    procedure TestChangingEveryCaptionAsksForOneRowMore;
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

procedure TTvVclAccess.Invalidate;
begin
  Inc(Invalidations);
  inherited Invalidate;
end;

function TTvVclAccess.XSelectionWalks: Cardinal;
begin
  Result := SelectionWalks;
end;

procedure TTvVclAccess.XMouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  MouseDown(Button, Shift, X, Y);
end;

procedure TTvVclAccess.XMouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  MouseUp(Button, Shift, X, Y);
end;

procedure TTvVclAccess.XMouseMove(Shift: TShiftState; X, Y: Integer);
begin
  MouseMove(Shift, X, Y);
end;

procedure TTvVclAccess.XMouseLeave;
begin
  MouseLeave;
end;

procedure TTvVclAccess.DoGetText(Node: PTyTreeNode; var AText: string);
begin
  Inc(TextsAsked);
  inherited DoGetText(Node, AText);
end;

function TTvVclAccess.XTextWidth(const AText: string): Integer;
var
  bmp: TBGRABitmap;
  st: TTyStyleSet;
begin
  st := PartStyle('TyTreeNode', '', []);
  bmp := TBGRABitmap.Create(1, 1);
  try
    TyConfigureTextFont(bmp, st.FontName, ResolveFontSize(st), st.FontWeight, 96);
    Result := bmp.TextSize(AText).cx;
  finally
    bmp.Free;
  end;
end;

procedure TTvVclAccess.SelectNodes(const ANodes: array of PTyTreeNode);
var
  i: Integer;
begin
  FocusedNode := ANodes[High(ANodes)];
  ClearSelection;
  for i := 0 to High(ANodes) do InternalSetSelected(ANodes[i], True);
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

{ ── #724 one node in the place of a multi-selection ───────────────────────── }

function TTreeSelectFromCodeTest.Item(const AText: string): PTyTreeNode;
var
  i: Integer;
begin
  for i := 0 to FTree.Items.Count - 1 do
    if FTree.Items[i].Text = AText then Exit(FTree.Items[i].Node);
  Result := nil;
end;

{ the selected captions, in tree order, comma-joined -- the hidden ones too }
function TTreeSelectFromCodeTest.Selection: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FTree.Items.Count - 1 do
    if FTree.NodeSelected[FTree.Items[i].Node] then
    begin
      if Result <> '' then Result := Result + ',';
      Result := Result + FTree.Items[i].Text;
    end;
end;

procedure TTreeSelectFromCodeTest.LogChange(Sender: TTyTreeView; Node: PTyTreeNode);
begin
  FLog := FLog + 'change ' + Sender.NodeText[Node] + ';';
end;

procedure TTreeSelectFromCodeTest.LogFocus(Sender: TTyTreeView; Node: PTyTreeNode);
begin
  FLog := FLog + 'focus ' + Sender.NodeText[Node] + ';';
end;

procedure TTreeSelectFromCodeTest.LogChanging(Sender: TTyTreeView; Node: PTyTreeNode;
  var Allowed: Boolean);
begin
  FLog := FLog + 'changing ' + Sender.NodeText[Node] + ';';
end;

procedure TTreeSelectFromCodeTest.RefuseChange(Sender: TTyTreeView; Node: PTyTreeNode;
  var Allowed: Boolean);
begin
  Inc(FRefused);
  Allowed := False;
end;

procedure TTreeSelectFromCodeTest.LogSel(Sender: TObject);
begin
  FLog := FLog + 'selection ' + IntToStr(FTree.SelectedCount) + ';';
end;

procedure TTreeSelectFromCodeTest.Forget;
begin
  FLog := '';
  FTree.Invalidations := 0;
end;

procedure TTreeSelectFromCodeTest.LogEvents;
begin
  FTree.OnSelectionChanged := @LogSel;
  FTree.OnChange := @LogChange;
  FTree.OnFocusChanged := @LogFocus;
  FTree.OnChanging := @LogChanging;
  Forget;
end;

procedure TTreeSelectFromCodeTest.MakeLogged(AExpand: Boolean);
var
  a: TTyTreeNodeItem;
begin
  a := FTree.Items.AddChild(nil, 'A');
  FTree.Items.AddChild(a, 'A1');
  FTree.Items.AddChild(a, 'A2');
  FTree.Items.AddChild(nil, 'B');
  FTree.Items.AddChild(nil, 'C');
  FTree.Options := FTree.Options + [toMultiSelect];
  if AExpand then FTree.Expanded[a.Node] := True;
  LogEvents;
end;

procedure TTreeSelectFromCodeTest.CheckLog(const AWhat, AExpected: string);
begin
  AssertEquals(AWhat + ': the events', AExpected, FLog);
  AssertEquals(AWhat + ': repainted', AExpected <> '', FTree.Invalidations > 0);
end;

{ Breaks when any of the others stays selected, one in a collapsed branch included, when the
  node was the first one selected (which did nothing at all) or one of the later ones, or when
  the change is asked about or reported more than once. }
procedure TTreeSelectFromCodeTest.TestNodeSelectedLeavesThatNodeAlone;

  procedure Check(const AWhat, ANode: string);
  begin
    FTree.Expanded[Item('A')] := True;
    FTree.SelectNodes([Item('B'), Item('A1'), Item('C')]);
    AssertEquals(AWhat + ': precondition', 'A1,B,C', Selection);
    FTree.Expanded[Item('A')] := False;
    Forget;
    FTree.NodeSelected[Item(ANode)] := True;
    AssertEquals(AWhat, ANode, Selection);
    AssertEquals(AWhat + ': counted', 1, FTree.SelectedCount);
    CheckLog(AWhat, Format('changing %s;change %s;', [ANode, ANode]));
  end;

begin
  MakeLogged(True);
  Check('another node', 'A');
  Check('the first one selected', 'B');
  Check('the last one, which has the focus', 'C');
  Check('one in a collapsed branch', 'A1');
  { the first one selected taken out: what is left is known only by looking }
  FTree.SelectNodes([Item('A'), Item('B'), Item('C')]);
  FTree.NodeSelected[Item('A')] := False;
  AssertEquals('precondition', 'B,C', Selection);
  FTree.NodeSelected[Item('A')] := True;
  AssertEquals('A', Selection);
  AssertEquals(1, FTree.SelectedCount);
end;

{ Breaks when a node that is the whole selection already is asked about or reported again. }
procedure TTreeSelectFromCodeTest.TestNodeSelectedOfTheOnlyOneIsNoChange;
begin
  MakeLogged(False);
  FTree.SelectNodes([Item('A')]);
  Forget;
  FTree.NodeSelected[Item('A')] := True;
  CheckLog('selected as one', '');
  FTree.SelectNodes([Item('A'), Item('B')]);
  FTree.NodeSelected[Item('A')] := False;
  Forget;
  FTree.NodeSelected[Item('B')] := True;
  CheckLog('left as the only one', '');
  AssertEquals('B', Selection);
  Forget;
  FTree.NodeSelected[Item('C')] := True;
  AssertEquals('and it goes for the next', 'C', Selection);
  CheckLog('and it goes for the next', 'changing C;change C;');
  AssertEquals(1, FTree.SelectedCount);
end;

procedure TTreeSelectFromCodeTest.TestNodeSelectedRefusedReleasesNothing;
begin
  MakeLogged(False);
  FTree.SelectNodes([Item('A'), Item('B')]);
  FTree.OnChanging := @RefuseChange;
  Forget;
  FTree.NodeSelected[Item('C')] := True;
  CheckLog('refused', '');
  AssertEquals('A,B', Selection);
  AssertEquals('asked once', 1, FRefused);
  FTree.Selected := Item('C');
  CheckLog('Selected refused', '');
  AssertEquals('the same', 'A,B', Selection);
  AssertEquals('asked once', 2, FRefused);
  FTree.Selected := Item('B');
  AssertEquals('the focused one alone refused', 'A,B', Selection);
  AssertEquals('asked once', 3, FRefused);
end;

{ FocusedNode := N selects N, and is a plain move: it leaves N alone, as the arrow keys do.
  The node that has the focus already does not move, and the selection stays. }
procedure TTreeSelectFromCodeTest.TestFocusingANodeLeavesItAlone;
begin
  MakeLogged(False);
  FTree.SelectNodes([Item('A'), Item('B')]);
  Forget;
  FTree.FocusedNode := Item('B');
  CheckLog('it has the focus', '');
  AssertEquals('A,B', Selection);
  FTree.FocusedNode := Item('A');
  AssertEquals('one of them', 'A', Selection);
  CheckLog('one change', 'changing A;change A;focus A;');
  FTree.SelectNodes([Item('A'), Item('B')]);
  Forget;
  FTree.FocusedNode := Item('C');
  AssertEquals('another', 'C', Selection);
  CheckLog('one change', 'changing C;change C;focus C;');
  { #166: focusing the focused node selects it again when it was taken out }
  FTree.SelectNodes([Item('A'), Item('B'), Item('C')]);
  FTree.NodeSelected[Item('C')] := False;
  Forget;
  FTree.FocusedNode := Item('C');
  AssertEquals('alone', 'C', Selection);
  AssertEquals(1, FTree.SelectedCount);
  CheckLog('one change', 'changing C;change C;');
end;

{ Breaks when Selected := N asks or reports twice after a multi-selection: the old one going and
  the new one coming. }
procedure TTreeSelectFromCodeTest.TestSelectedLeavesThatNodeAlone;
begin
  MakeLogged(False);
  FTree.SelectNodes([Item('A'), Item('B')]);
  Forget;
  FTree.Selected := Item('C');
  AssertEquals('another', 'C', Selection);
  CheckLog('one change', 'changing C;change C;focus C;');
  FTree.SelectNodes([Item('A'), Item('B')]);
  Forget;
  FTree.Selected := Item('B');
  AssertEquals('the one with the focus', 'B', Selection);
  CheckLog('one change', 'changing B;change B;');
  Forget;
  FTree.Selected := Item('B');
  CheckLog('again', '');
end;

procedure TTreeSelectFromCodeTest.VirtualText(Sender: TTyTreeView; Node: PTyTreeNode;
  var Text: string);
begin
  Text := 'N' + IntToStr(Node^.Index);
end;

procedure TTreeSelectFromCodeTest.MadeSelected(Sender: TTyTreeView;
  ParentNode, Node: PTyTreeNode; var InitStates: TTyNodeInitStates);
begin
  if Sender.GetNodeLevel(Node) = 1 then InitStates := InitStates + [ivsSelected]
  else if Node^.Index = 3 then InitStates := InitStates + [ivsSelected];
end;

procedure TTreeSelectFromCodeTest.MakeVirtual(AMulti: Boolean; out A: TNodes);
var
  i: Integer;
begin
  FTree.OnGetText := @VirtualText;
  FTree.OnInitNode := @MadeSelected;
  if AMulti then FTree.Options := FTree.Options + [toMultiSelect];
  FTree.RootNodeCount := 5;
  A[0] := FTree.GetFirst;
  for i := 1 to 4 do A[i] := A[i - 1]^.NextSibling;
  LogEvents;
end;

{ A virtual tree makes a node as it comes into view. Breaks when one it makes selected (ivsSelected)
  releases what the user has selected. }
procedure TTreeSelectFromCodeTest.TestANodeMadeSelectedJoinsTheOthers;
var
  a: TNodes;
begin
  MakeVirtual(True, a);
  FTree.SelectNodes([a[0], a[1]]);
  Forget;
  FTree.InitNode(a[3]);
  AssertEquals('all three', 3, FTree.SelectedCount);
  AssertTrue(FTree.NodeSelected[a[0]] and FTree.NodeSelected[a[1]] and FTree.NodeSelected[a[3]]);
  AssertTrue('the focus stays', FTree.FocusedNode = a[1]);
  CheckLog('one change, as before', 'changing N3;change N3;');
  FTree.InitNode(FTree.AddChild(a[0]));
  AssertEquals('one of another level too', 4, FTree.SelectedCount);
end;

procedure TTreeSelectFromCodeTest.TestInASingleSelectTreeItTakesThePlace;
var
  a: TNodes;
begin
  MakeVirtual(False, a);
  FTree.NodeSelected[a[0]] := True;
  Forget;
  FTree.InitNode(a[3]);
  AssertEquals('one selected', 1, FTree.SelectedCount);
  AssertTrue('the one made last, as before', FTree.NodeSelected[a[3]]);
  CheckLog('one change', 'changing N3;change N3;');
end;

{ Breaks when selecting a node walks the tree each time: a loop over its nodes would take the
  square of their number. }
procedure TTreeSelectFromCodeTest.TestOneAfterTheOtherWalksTheTreeOnce;
var
  walks: Cardinal;
  nd: PTyTreeNode;
  i: Integer;
begin
  MakeLogged(False);
  FTree.BeginUpdate;
  for i := 1 to 200 do FTree.Items.AddChild(nil, 'x');
  FTree.EndUpdate;
  FTree.SelectNodes([Item('A'), Item('B'), Item('C')]);
  walks := FTree.XSelectionWalks;
  nd := FTree.GetFirst;
  while nd <> nil do
  begin
    FTree.NodeSelected[nd] := True;
    nd := nd^.NextSibling;
  end;
  AssertEquals('one selected', 1, FTree.SelectedCount);
  AssertEquals('walked for the multi-selection only', 1, Integer(FTree.XSelectionWalks - walks));
end;

{ ── #725 the box on a selected row ────────────────────────────────────────── }

procedure TTreeSelectedBoxTest.SetUp;
const
  cStates: array[0..2] of TTyCheckState = (csUnchecked, csChecked, csMixed);
var
  i: Integer;
begin
  inherited SetUp;
  FTree.SetBounds(0, 0, 200, 120);
  FTree.ShowRoot := True;      { so that some of the row shows left of the boxes }
  FTree.Options := FTree.Options + [toCheckSupport, toFullRowSelect];
  for i := 0 to 2 do
    with FTree.Items.AddChild(nil, 'n' + IntToStr(i)) do
    begin
      CheckType := ctTriStateCheckBox;
      CheckState := cStates[i];
    end;
end;

function TTreeSelectedBoxTest.Paint(ASelected: Integer; AFaint: Boolean;
  out ABoxes: array of TRect): TBGRABitmap;
var
  i, x, y: Integer;
begin
  FTree.HideSelection := AFaint;          // nothing has the focus here
  for i := 0 to 2 do FTree.NodeSelected[N(i)] := False;
  if ASelected >= 0 then FTree.NodeSelected[N(ASelected)] := True;
  Result := FTree.XRender;
  for i := 0 to 2 do
  begin
    y := MidY(N(i));
    x := (FirstX(hpCheckBox, N(i)) + LastX(hpCheckBox, N(i)) + 1) div 2;
    ABoxes[i] := Rect(x - 6, y - 6, x + 6, y + 6);
  end;
end;

{ WCAG 2: the contrast of two colours. }
function PixelContrast(const A, B: TBGRAPixel): Double;

  function Lum(const P: TBGRAPixel): Double;

    function Lin(C: Byte): Double;
    begin
      Result := C / 255;
      if Result <= 0.04045 then Result := Result / 12.92
      else Result := Power((Result + 0.055) / 1.055, 2.4);
    end;

  begin
    Result := 0.2126 * Lin(P.red) + 0.7152 * Lin(P.green) + 0.0722 * Lin(P.blue);
  end;

begin
  Result := (Max(Lum(A), Lum(B)) + 0.05) / (Min(Lum(A), Lum(B)) + 0.05);
end;

{ How many pixels of the box differ between two pictures. Its corners, where the row shows through
  the rounding, are left out. }
function BoxDifference(A, B: TBGRABitmap; const ABox: TRect): Integer;
var
  x, y: Integer;
begin
  Result := 0;
  for y := 0 to 11 do
    for x := 0 to 11 do
      if not (((x < 4) or (x > 7)) and ((y < 4) or (y > 7))) then
        if A.GetPixel(ABox.Left + x, ABox.Top + y) <> B.GetPixel(ABox.Left + x, ABox.Top + y) then
          Inc(Result);
end;

function StubAccent: string;
begin
  Result := '#0078D7';      // the accent Windows comes with, whatever this machine is set to
end;

{ Every theme with a rule of its own for this box, and two skins that take the base layer's:
  what is painted for the empty box of a selected row can be told from the row (3:1 at the box's
  edge or right inside it), and it is an empty box -- one plain fill, which is not a checked
  box's. It looks as the box of an unselected row does, so it says the same where the highlight
  is pale or hidden because another control has the focus. (green's resting box is transparent,
  and shows the photo behind the tree: on a selected row it has a fill.) }
procedure TTreeSelectedBoxTest.TestAnEmptyBoxShowsOnASelectedRow;
const
  { a name is a built-in skin, a file is in themes/ }
  cThemes: array[0..7] of string = ('light.tycss', 'dark.tycss', 'auto.tycss', 'system.tycss',
    'green.tycss', 'showcase', 'win11', 'macos');
var
  i, k, x, y: Integer;
  mode, where: string;
  plain, sel: TBGRABitmap;
  boxes, same: array[0..2] of TRect;
  ground: TBGRAPixel;
  best: Double;
  faint: Boolean;
  savedAccent: TTySystemAccentHook;
begin
  TyRegisterBuiltinThemes;
  savedAccent := TySystemAccentHook;
  TySystemAccentHook := @StubAccent;
  try
    for i := 0 to High(cThemes) do
      for mode in TStringArray.Create('light', 'dark') do
      begin
        if Pos('.tycss', cThemes[i]) > 0 then
          FCtl.LoadTheme(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'themes'
            + PathDelim + cThemes[i])
        else
          FCtl.ThemeName := cThemes[i];
        FCtl.Mode := mode;
        where := cThemes[i] + ' ' + mode;

        plain := Paint(-1, False, same);
        try
          { the empty box on the highlight }
          sel := Paint(0, False, boxes);
          try
            AssertTrue(where + ': the boxes stay where they are',
              EqualRect(boxes[0], same[0]) and EqualRect(boxes[2], same[2]));
            y := boxes[0].Top + 6;
            ground := sel.GetPixel(boxes[0].Left - 3, y);
            AssertTrue(where + ': setup: the row is highlighted',
              ground <> plain.GetPixel(boxes[0].Left - 3, y));
            best := 1;
            for x := boxes[0].Left to boxes[0].Left + 3 do
              best := Max(best, PixelContrast(ground, sel.GetPixel(x, y)));
            AssertTrue(Format('%s: the box against the row, %.2f:1', [where, best]),
              best >= 3);
            for x := boxes[0].Left + 4 to boxes[0].Right - 5 do     { where a mark would be }
              for k := boxes[0].Top + 4 to boxes[0].Bottom - 5 do
                AssertTrue(where + ': nothing in it',
                  sel.GetPixel(x, k) = sel.GetPixel(boxes[0].Left + 6, y));
            AssertTrue(where + ': and not the fill of a checked one',
              PixelContrast(sel.GetPixel(boxes[0].Left + 2, y),
                plain.GetPixel(same[1].Left + 2, same[1].Top + 6)) > 1.5);
          finally
            sel.Free;
          end;
          { it and the mixed one look as they do on a row that is not selected }
          if cThemes[i] <> 'green.tycss' then
            for faint := False to True do
              for k := 0 to 2 do
              begin
                sel := Paint(k, faint, boxes);
                try
                  AssertEquals(Format('%s: box %d, selected and not (pale: %s)', [where, k,
                    BoolToStr(faint, True)]), 0, BoxDifference(sel, plain, boxes[k]));
                finally
                  sel.Free;
                end;
              end;
        finally
          plain.Free;
        end;
      end;
  finally
    TySystemAccentHook := savedAccent;
  end;
end;

{ A tree that hides its selection without the focus draws a selected row as a plain one, and the
  box with it. A theme written after an older light.tycss fills the box of a selected row with
  the accent: on a row without the highlight that would be a solid square, which reads as
  checked. With and without columns, which are painted apart. }
procedure TTreeSelectedBoxTest.TestAHiddenSelectionDrawsThePlainRowsBox;
var
  k: Integer;
  columns: Boolean;
  plain, sel: TBGRABitmap;
  boxes: array[0..2] of TRect;
begin
  FCtl.LoadTheme(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'themes' + PathDelim
    + 'light.tycss');
  FCtl.StyleOverride := 'TyTreeCheckBox:selected { background: var(--accent); '
    + 'color: var(--on-accent); border-color: var(--accent); }';
  for columns := False to True do
  begin
    if columns then
      FTree.Header.Columns.Add.Width := 150;
    plain := Paint(-1, True, boxes);
    try
      for k in [0, 2] do
      begin
        sel := Paint(k, False, boxes);
        try
          AssertTrue('setup: the rule shows on the highlight',
            BoxDifference(sel, plain, boxes[k]) > 0);
        finally
          sel.Free;
        end;
        sel := Paint(k, True, boxes);
        try
          AssertEquals(Format('box %d, columns: %s', [k, BoolToStr(columns, True)]), 0,
            BoxDifference(sel, plain, boxes[k]));
        finally
          sel.Free;
        end;
      end;
    finally
      plain.Free;
    end;
  end;
end;

{ ── #747 right to left, scrolled ──────────────────────────────────────────── }

const
  LONG_LATIN = 'Start of a caption much longer than the tree is wide, then its middle and at last its end';
  { kovets arokh meod: "a file, a very long one" }
  HEBREW = #$D7#$A7#$D7#$95#$D7#$91#$D7#$A5' '#$D7#$90#$D7#$A8#$D7#$95#$D7#$9A' '#$D7#$9E#$D7#$90#$D7#$95#$D7#$93' ';
  LONG_HEBREW = HEBREW + HEBREW + HEBREW + HEBREW + HEBREW;

procedure TTreeMirroredScrollTest.SetUp;
var
  alpha, it: TTyTreeNodeItem;
  b: TBitmap;
begin
  inherited SetUp;
  FTree.ShowRoot := True;
  FTree.ShowTreeLines := True;
  FTree.StyleOverride := '--treeview-lines: classic; --treeview-lines-style: dotted; '
    + '--treeview-lines-color: #ff00ff; --treeview-expander: plus-minus';
  FTree.HideSelection := False;
  FTree.Options := FTree.Options + [toCheckSupport];
  FRed := TImageList.Create(nil);
  b := TBitmap.Create;
  try
    b.PixelFormat := pf24bit;
    b.SetSize(16, 16);
    b.Canvas.Brush.Color := RGBToColor(255, 0, 0);
    b.Canvas.FillRect(0, 0, 16, 16);
    FRed.Add(b, nil);
  finally
    b.Free;
  end;
  FTree.Images := FRed;
  { rows: 0 Alpha, 1 Mid (a child, closed), 2 the long one, 3 the Hebrew one, 4 Beta }
  alpha := FTree.Items.AddChild(nil, 'Alpha');
  it := FTree.Items.AddChild(alpha, 'Mid');
  it.CheckType := ctCheckBox;
  FTree.Items.AddChild(it, 'Below');
  it := FTree.Items.AddChild(alpha, LONG_LATIN);
  it.ImageIndex := 0;
  it.CheckType := ctCheckBox;
  it := FTree.Items.AddChild(alpha, LONG_HEBREW);
  FTree.Items.AddChild(nil, 'Beta').ImageIndex := 0;
  alpha.Expanded := True;
  FTree.BiDiMode := bdRightToLeft;
  FTree.NodeSelected[ItemNode(LONG_LATIN)] := True;
end;

procedure TTreeMirroredScrollTest.TearDown;
begin
  if FTree <> nil then FTree.Images := nil;
  FreeAndNil(FRed);
  inherited TearDown;
end;

function TTreeMirroredScrollTest.ItemNode(const AText: string): PTyTreeNode;
var
  i: Integer;
begin
  for i := 0 to FTree.Items.Count - 1 do
    if FTree.Items[i].Text = AText then Exit(FTree.Items[i].Node);
  Result := nil;
end;

function TTreeMirroredScrollTest.CountColour(ABmp: TBGRABitmap; const AR: TRect; R, G, B: Byte): Integer;
var
  x, y: Integer;
  p: TBGRAPixel;
begin
  Result := 0;
  for y := Max(0, AR.Top) to Min(ABmp.Height, AR.Bottom) - 1 do
    for x := Max(0, AR.Left) to Min(ABmp.Width, AR.Right) - 1 do
    begin
      p := ABmp.GetPixel(x, y);
      if (Abs(p.red - R) < 40) and (Abs(p.green - G) < 40) and (Abs(p.blue - B) < 40) then
        Inc(Result);
    end;
end;

function TTreeMirroredScrollTest.Shot: TBGRABitmap;
begin
  Result := FTree.XRenderAt(FTree.Font.PixelsPerInch);
end;

procedure TTreeMirroredScrollTest.CheckTheViewIsAWindow(const AWhat: string);
const
  WIDER = 1600;   { a whole number of dash periods, whatever the density }
var
  wide, pic: TBGRABitmap;
  wideCR, CR: TRect;
  w, h, i, s, last, dx, x, y, bad, badX, badY: Integer;
  wideParts: array of array of TTyTreeHitPart;
  wideHits: array of array of THitTests;
  ys: array of Integer;
  part: TTyTreeHitPart;
  what: string;
  node: PTyTreeNode;
begin
  w := FTree.Width;
  h := FTree.Height;
  FTree.ScrolledLeft := 0;
  FTree.SetBounds(0, 0, w + WIDER, h);
  Shot.Free;
  wide := Shot;
  try
    wideCR := FTree.ContentRect;
    AssertTrue(AWhat + ': precondition: all of it fits there', FTree.RangeX <= wideCR.Width);
    SetLength(ys, 5);
    SetLength(wideParts, 5);
    SetLength(wideHits, 5);
    node := FTree.GetFirst;
    for i := 0 to 4 do
    begin
      ys[i] := MidY(node);
      node := FTree.GetNextVisibleNoInit(node);
      SetLength(wideParts[i], FTree.Width);
      SetLength(wideHits[i], FTree.Width);
      for x := 0 to FTree.Width - 1 do
      begin
        FTree.GetNodeAtPoint(x, ys[i], wideParts[i][x]);
        wideHits[i][x] := FTree.GetHitTestInfoAt(x, ys[i]);
      end;
    end;
    FTree.SetBounds(0, 0, w, h);
    Shot.Free;
    AssertTrue(AWhat + ': precondition: a bar', FTree.HScroll.Visible);
    last := FTree.HScroll.Max;
    AssertTrue(AWhat + ': precondition: enough to scroll', last > 60);
    for i := 0 to 5 do
    begin
      case i of
        0: s := 1;
        1: s := 12;
        2: s := 37;
        3: s := last div 2;
        4: s := last - 5;
      else
        s := last;
      end;
      what := Format('%s, scrolled by %d', [AWhat, s]);
      FTree.HScroll.Position := s;
      AssertEquals(what + ': precondition', s, FTree.ScrolledLeft);
      CR := FTree.ContentRect;
      dx := wideCR.Right - CR.Right - s;
      pic := Shot;
      try
        if i = 1 then
        begin
          AssertTrue(what + ': an image', CountColour(pic, CR, 255, 0, 0) > 40);
          AssertTrue(what + ': a line', CountColour(pic, CR, 255, 0, 255) > 4);
        end;
        bad := 0;
        badX := -1;
        badY := -1;
        for y := CR.Top to CR.Bottom - 1 do
          for x := CR.Left to CR.Right - 1 do
            if pic.GetPixel(x, y) <> wide.GetPixel(x + dx, y) then
            begin
              if bad = 0 then
              begin
                badX := x;
                badY := y;
              end;
              Inc(bad);
            end;
        AssertEquals(Format('%s: pixels that are not the content''s there, the first at %d,%d',
          [what, badX, badY]), 0, bad);
        { what has gone out at the right is not seen in the padding or under a vertical bar }
        bad := 0;
        for y := CR.Top to CR.Bottom - 1 do
          for x := 0 to FTree.Width - 1 do
            if ((x < CR.Left) or (x >= CR.Right)) and (pic.GetPixel(x, y) <> BGRAWhite) then Inc(bad);
        AssertEquals(what + ': pixels beside the content rect', 0, bad);
      finally
        pic.Free;
      end;
      for y := 0 to 4 do
        for x := CR.Left to CR.Right - 1 do
        begin
          FTree.GetNodeAtPoint(x, ys[y], part);
          if (part <> wideParts[y][x + dx])
            or (FTree.GetHitTestInfoAt(x, ys[y]) <> wideHits[y][x + dx]) then
            Fail(Format('%s: row %d, x=%d: another part is hit (%d) than is painted (%d)',
              [what, y, x, Ord(part), Ord(wideParts[y][x + dx])]));
        end;
    end;
  finally
    wide.Free;
  end;
end;

{ Breaks when any one thing in a row stays where it is, goes the other way or by another
  distance, when a caption's end cannot be scrolled to, or when a click looks for a thing
  where it was. }
procedure TTreeMirroredScrollTest.TestTheViewIsAWindowOnTheContent;
var
  i: Integer;
begin
  CheckTheViewIsAWindow('boxes');
  FTree.StyleOverride := '--treeview-lines-color: #ff00ff';
  CheckTheViewIsAWindow('chevrons and guides');
  FTree.Options := FTree.Options + [toFullRowSelect];
  CheckTheViewIsAWindow('the whole row selected');
  FTree.Options := FTree.Options - [toFullRowSelect];
  for i := 1 to 30 do FTree.Items.AddChild(nil, 'More');
  CheckTheViewIsAWindow('a vertical bar too');
  FCtl.LoadThemeCss(THEME_CSS + ' TyTreeView { padding: 3px; }');
  FTree.StyleOverride := '--treeview-lines: classic; --treeview-lines-style: dotted; '
    + '--treeview-lines-color: #ff00ff; --treeview-expander: plus-minus';
  FTree.Font.PixelsPerInch := 144;
  FTree.SetBounds(0, 0, 400, 300);
  CheckTheViewIsAWindow('150%, with a padding');
end;

function TTreeMirroredScrollTest.SameRow(A, B: TBGRABitmap; ANode: PTyTreeNode): Boolean;
var
  r: TRect;
  x, y: Integer;
begin
  AssertTrue('precondition: on screen', FTree.GetCellRect(ANode, -1, r));
  for y := r.Top to r.Bottom - 1 do
    for x := r.Left to r.Right - 1 do
      if A.GetPixel(x, y) <> B.GetPixel(x, y) then Exit(False);
  Result := True;
end;

{ A view that is not scrolled shows the start of a caption that does not fit, and '...'.
  Breaks when that is no longer so; and when, scrolled, it is still the start that shows. }
procedure TTreeMirroredScrollTest.TestAtRestALongCaptionIsDrawnAsItWas;
var
  i: Integer;
  a, b: TBGRABitmap;
  it: TTyTreeNodeItem;
begin
  Shot.Free;
  it := FTree.Items[3];
  AssertEquals('precondition', LONG_LATIN, it.Text);
  for i := 0 to 1 do
  begin
    if i = 1 then FTree.HScroll.Position := 1;
    it.Text := LONG_LATIN;
    b := nil;
    a := Shot;
    try
      it.Text := Copy(LONG_LATIN, 1, Length(LONG_LATIN) - 3) + 'END';
      b := Shot;
      AssertEquals('precondition: still there', i, FTree.ScrolledLeft);
      if i = 0 then
        AssertTrue('at rest the end of the caption is not what shows', SameRow(a, b, it.Node))
      else
        AssertFalse('scrolled, the end is next to the image', SameRow(a, b, it.Node));
    finally
      b.Free;
      a.Free;
    end;
  end;
end;

procedure TTreeMirroredScrollTest.TestTheBarStartsAtTheRight;
begin
  Shot.Free;
  AssertTrue('its low end is at the right', FTree.HScroll.MirrorHorizontal);
  AssertEquals('where the reading starts', 0, FTree.HScroll.Position);
  FTree.HScroll.Position := FTree.HScroll.Max;
  AssertEquals('the far end of the widest row, 4 px after its text',
    FTree.RangeX - FTree.ContentRect.Width, FTree.ScrolledLeft);
end;

procedure TTreeMirroredScrollTest.TestTheExpanderIsClickedWhereItHasGone;
var
  mid: PTyTreeNode;
  r0, r: TRect;
  y: Integer;
begin
  mid := ItemNode('Mid');
  Shot.Free;
  AssertTrue(FTree.DisplayExpandSignRect(mid, r0));
  FTree.HScroll.Position := 14;
  AssertTrue(FTree.DisplayExpandSignRect(mid, r));
  AssertEquals('it has moved right', r0.Left + 14, r.Left);
  AssertEquals(r0.Right + 14, r.Right);
  y := (r.Top + r.Bottom) div 2;
  FTree.XMouseDown(mbLeft, [ssLeft], r0.Left, y);
  FTree.XMouseUp(mbLeft, [], r0.Left, y);
  AssertFalse('a click where it was does not open the node', FTree.Expanded[mid]);
  FTree.XMouseDown(mbLeft, [ssLeft], (r.Left + r.Right) div 2, y);
  FTree.XMouseUp(mbLeft, [], (r.Left + r.Right) div 2, y);
  AssertTrue('one where it is does', FTree.Expanded[mid]);
end;

{ DisplayRect(TextOnly): what a handler places its own things by. }
procedure TTreeMirroredScrollTest.TestTheRectsMoveWithIt;
var
  mid: PTyTreeNode;
  r0, r, row: TRect;
begin
  mid := ItemNode('Mid');
  Shot.Free;
  AssertTrue(FTree.DisplayRect(mid, True, r0));
  FTree.HScroll.Position := 30;
  AssertTrue(FTree.DisplayRect(mid, True, r));
  AssertEquals('the caption''s edge at the reading start', r0.Right + 30, r.Right);
  AssertEquals('the other one is the view''s', r0.Left, r.Left);
  AssertTrue(FTree.DisplayRect(mid, False, row));
  AssertEquals('the row itself is the view''s', FTree.ContentRect.Right, row.Right);
end;

procedure TTreeMirroredScrollTest.TestTheEditorMovesWithItAndStaysInTheView;
var
  mid: PTyTreeNode;
  right: Integer;
begin
  FTree.Options := FTree.Options + [toEditable];
  Shot.Free;
  mid := ItemNode('Mid');
  AssertTrue('precondition: it opens', FTree.EditNode(mid, -1));
  right := FTree.Editor.BoundsRect.Right;
  AssertTrue('precondition: next to the check box', right < FTree.ContentRect.Right - 32);
  FTree.HScroll.Position := 20;
  AssertTrue('still open', FTree.Editor.Visible);
  AssertEquals('it goes with the caption', right + 20, FTree.Editor.BoundsRect.Right);
  FTree.HScroll.Position := FTree.HScroll.Max;
  AssertEquals('but not out of the view', FTree.ContentRect.Right, FTree.Editor.BoundsRect.Right);
  FTree.HScroll.Position := 0;
  AssertEquals('and back', right, FTree.Editor.BoundsRect.Right);
  FTree.CancelEdit;
  FTree.HScroll.Position := 20;
  AssertTrue('opened in a scrolled view', FTree.EditNode(mid, -1));
  AssertEquals('it opens there', right + 20, FTree.Editor.BoundsRect.Right);
end;

{ The mark of a drop runs from the caption's reading start to the far edge of the view, as
  from left to right: here from its right edge to the left. }
procedure TTreeMirroredScrollTest.TestTheDropMarkStartsAtTheCaption;
var
  mid: PTyTreeNode;
  i, x, first, last: Integer;
  cell, r: TRect;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
  mode: TTyTreeDropMode;
begin
  FTree.StyleOverride := '--treeview-lines: none';
  for i := 1 to 30 do FTree.Items.AddChild(nil, 'More');   { a vertical bar at the right }
  mid := ItemNode('Mid');
  Shot.Free;
  for i := 0 to 4 do
  begin
    if i = 2 then
    begin
      (FTree.Header.Columns.Add as TTyColumn).Width := 200;
      (FTree.Header.Columns.Add as TTyColumn).Width := 300;
      Shot.Free;
    end;
    { without columns, then with: at rest, and scrolled -- as far as the caption still
      begins in view, or until it does not; and from left to right }
    if i = 4 then FTree.BiDiMode := bdLeftToRight;
    case i of
      0, 2, 4: FTree.HScroll.Position := 0;
      1: FTree.HScroll.Position := 25;
      3: FTree.HScroll.Position := 110;
    end;
    if i = 1 then mode := dmAbove else mode := dmBelow;
    FTree.XDragState(FTree.GetFirst, mid, mode);
    AssertTrue(FTree.GetCellRect(mid, -1, cell));
    if mode = dmAbove then cell.Bottom := cell.Top + 1;
    AssertTrue(FTree.DisplayRect(mid, True, r));
    bmp := Shot;
    try
      first := -1;
      last := -1;
      for x := 0 to bmp.Width - 1 do
      begin
        p := bmp.GetPixel(x, cell.Bottom - 1);
        if (Abs(p.red - $3B) < 8) and (Abs(p.green - $82) < 8) and (Abs(p.blue - $F6) < 8) then
        begin
          if first < 0 then first := x;
          last := x;
        end;
      end;
    finally
      bmp.Free;
    end;
    if i = 3 then
      AssertTrue('precondition: it begins out of view', r.Right > FTree.ContentRect.Right);
    if i = 4 then
    begin
      AssertEquals('left to right: from the caption''s left edge', r.Left, first);
      AssertEquals('to the right edge of the view', FTree.ContentRect.Right - 1, last);
      Continue;
    end;
    AssertEquals(Format('%d: from the left edge of the view', [i]), FTree.ContentRect.Left, first);
    AssertEquals(Format('%d: to the caption''s right edge, and not past the view''s', [i]),
      Min(r.Right, FTree.ContentRect.Right) - 1, last);
  end;
end;

{ What left to right had before: the content goes left by the offset. }
procedure TTreeMirroredScrollTest.TestLeftToRightIsAsItWas;
var
  a, b: TBGRABitmap;
  x, y, bad: Integer;
  CR: TRect;
begin
  FTree.BiDiMode := bdLeftToRight;
  Shot.Free;
  AssertFalse('the bar starts at the left', FTree.HScroll.MirrorHorizontal);
  CR := FTree.ContentRect;
  FTree.Items.DeleteItem(FTree.Items[4]);   { from left to right a Hebrew caption is cut otherwise }
  FTree.Items[3].Text := LONG_LATIN + LONG_LATIN;
  { dashes of a period of 8 px: moved the wrong way they would show it }
  FTree.StyleOverride := '--treeview-lines: classic; --treeview-lines-style: 5px 3px; '
    + '--treeview-lines-color: #ff00ff; --treeview-expander: plus-minus';
  FTree.HScroll.Position := 0;
  Shot.Free;
  b := nil;
  a := Shot;
  try
    FTree.HScroll.Position := 10;
    b := Shot;
    AssertTrue('precondition: lines', CountColour(b, CR, 255, 0, 255) > 20);
    bad := 0;
    { the last 40 px hold the '...', which is at the view's edge }
    for y := CR.Top to CR.Bottom - 1 do
      for x := CR.Left to CR.Right - 1 - 10 - 40 do
        if a.GetPixel(x + 10, y) <> b.GetPixel(x, y) then Inc(bad);
    AssertEquals('pixels that have not gone 10 to the left', 0, bad);
  finally
    b.Free;
    a.Free;
  end;
  { what has gone out at the left is seen up to the frame, in a wide padding too }
  FCtl.LoadThemeCss(THEME_CSS + ' TyTreeView { padding: 3px 20px; }');
  FTree.HScroll.Position := 150;
  b := Shot;
  try
    AssertTrue('the caption goes on into the padding',
      CountColour(b, Rect(0, 0, FTree.ContentRect.Left, FTree.Height), $3B, $82, $F6) > 40);
  finally
    b.Free;
  end;
end;

{ ── #748 the horizontal range ─────────────────────────────────────────────── }

const
  WIDE_TEXT = 'a caption that is by far the widest in this tree, and wider than the view is, by half at least';
  HALF_TEXT = 'a caption that is by far the widest in this tree, and wider than the view is, by ha';

procedure TTreeRangeTest.SetUp;
begin
  inherited SetUp;
  FTexts := TStringList.Create;
  FTenW := FTree.XTextWidth(StringOfChar('w', 10));
end;

procedure TTreeRangeTest.TearDown;
begin
  if FTree <> nil then FTree.Images := nil;
  FreeAndNil(FRed);
  inherited TearDown;
  FreeAndNil(FTexts);
end;

procedure TTreeRangeTest.TextOf(Sender: TTyTreeView; Node: PTyTreeNode; var Text: string);
begin
  Text := FTexts[Node^.Index];
end;

procedure TTreeRangeTest.HigherRow(Sender: TTyTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
  var ANodeHeight: Integer);
begin
  ANodeHeight := 26;
end;

procedure TTreeRangeTest.InitOpen(Sender: TTyTreeView; ParentNode, Node: PTyTreeNode;
  var InitStates: TTyNodeInitStates);
begin
  if Sender.GetNodeLevel(Node) = 0 then InitStates := InitStates + [ivsHasChildren, ivsExpanded];
end;

procedure TTreeRangeTest.OneChild(Sender: TTyTreeView; Node: PTyTreeNode;
  var ChildCount: Cardinal);
begin
  ChildCount := 1;
end;

{ Row 1 has a text that fits the room there is -- which is less when the bars it brings are
  there. }
procedure TTreeRangeTest.RoomText(Sender: TTyTreeView; Node: PTyTreeNode; var Text: string);
var
  r: TRect;
begin
  Text := 'row ' + IntToStr(Node^.Index);
  if Node^.Index <> 1 then Exit;
  if FByRoom = 0 then
  begin
    if Sender.ContentRect.Width >= FTree.Width - 5 then Text := WIDE_TEXT else Text := 'short';
    Exit;
  end;
  if not Sender.DisplayRect(Node, True, r) then Exit;
  Text := StringOfChar('w', Max(1, (r.Right - r.Left) * 10 div FTenW));
end;

procedure TTreeRangeTest.SetTextByRoomAfter(Sender: TTyTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect);
begin
  if Sender.ContentRect.Width >= FTree.Width - 5 then Sender.Items[1].Text := WIDE_TEXT
  else Sender.Items[1].Text := 'short';
end;

procedure TTreeRangeTest.EmptyItAfter(Sender: TTyTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect);
begin
  Sender.Items[0].Text := '';
end;

procedure TTreeRangeTest.NothingAfter(Sender: TTyTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect);
begin
end;

procedure TTreeRangeTest.LoadingText(Sender: TTyTreeView; Node: PTyTreeNode;
  var Text: string);
begin
  if FTexts.Objects[Node^.Index] <> nil then
    Text := FTexts[Node^.Index]
  else
  begin
    Text := WIDE_TEXT;
    FTexts.Objects[Node^.Index] := Self;   { read }
    Sender.Invalidate;
  end;
end;

function TTreeRangeTest.PointerPaints(Y: Integer): Integer;
var
  bar: Boolean;
begin
  Result := 0;
  repeat
    bar := FTree.HScroll.Visible;
    if bar then FTree.XMouseLeave else FTree.XMouseMove([], 40, Y);
    Inc(Result, PaintsToSettle);
  until (FTree.HScroll.Visible = bar) or (Result >= 40);
end;

function TTreeRangeTest.PaintsToSettle: Integer;
var
  asked: Integer;
begin
  Result := 0;
  repeat
    asked := FTree.Invalidations;
    Paint;
    Inc(Result);
  until (FTree.Invalidations = asked) or (Result = 20);
end;

function TTreeRangeTest.Bars: string;
begin
  Result := '--';
  if FTree.HScroll.Visible then Result[1] := 'H';
  if FTree.VScroll.Visible then Result[2] := 'V';
end;

procedure TTreeRangeTest.Paint;
begin
  FTree.XRender.Free;
end;

function TTreeRangeTest.Fresh: Integer;
var
  t: Integer;
begin
  t := FTree.ScrolledTop;
  FTree.ShowRoot := not FTree.ShowRoot;
  FTree.ShowRoot := not FTree.ShowRoot;   { InvalidateTreeLayout: nothing is known any more }
  AssertEquals('precondition: nothing measured', 0, FTree.RangeX);
  AssertEquals('precondition: the same rows in view', t, FTree.ScrolledTop);
  Paint;
  Result := FTree.RangeX;
end;

procedure TTreeRangeTest.Fill(AShort: Integer);
var
  i: Integer;
begin
  FTree.BeginUpdate;
  try
    for i := 1 to AShort do FTree.Items.AddChild(nil, 'item ' + IntToStr(i mod 10));
    FTree.Items.AddChild(nil, WIDE_TEXT);
  finally
    FTree.EndUpdate;
  end;
  Paint;
end;

procedure TTreeRangeTest.FillVirtual(ACount: Integer);
var
  i: Integer;
begin
  for i := 0 to ACount - 1 do FTexts.Add('row ' + IntToStr(i mod 10));
  FTree.OnGetText := @TextOf;
  FTree.RootNodeCount := ACount;
end;

procedure TTreeRangeTest.TestAShorterCaptionNarrowsIt;
var
  wide, got: Integer;
begin
  Fill(4);
  wide := FTree.RangeX;
  AssertTrue('precondition: a bar', (wide > FTree.Width) and FTree.HScroll.Visible);
  FTree.Items[4].Text := HALF_TEXT;
  Paint;
  got := FTree.RangeX;
  AssertTrue(Format('narrower at once: %d, was %d', [got, wide]), got < wide);
  AssertEquals('and as wide as it is', Fresh, got);
  FTree.Items[4].Text := 'x';
  Paint;
  got := FTree.RangeX;
  AssertFalse('no bar for what fits', FTree.HScroll.Visible);
  AssertEquals('another row is the widest now', Fresh, got);
end;

procedure TTreeRangeTest.TestTheOffsetStaysWhereItFits;
var
  asked, wide: Integer;
begin
  Fill(4);
  wide := FTree.RangeX;
  FTree.Items[0].Text := HALF_TEXT;
  Paint;
  FTree.HScroll.Position := 5;
  Paint;
  FTree.Items[4].Text := 'x';
  AssertEquals('nothing moves before the paint', 5, FTree.ScrolledLeft);
  asked := FTree.Invalidations;
  Paint;
  AssertTrue('the range is narrower', FTree.RangeX < wide);
  AssertEquals('there is that much to scroll still', 5, FTree.ScrolledLeft);
  AssertEquals('so the picture is right, and no other is asked for', asked, FTree.Invalidations);
  AssertEquals('the bar knows', FTree.RangeX - FTree.ContentRect.Width, FTree.HScroll.Max);
end;

{ The paint that finds the range narrower has painted at the old offset: it has to ask for
  another. }
procedure TTreeRangeTest.TestTheOffsetIsHeldToTheNewRange;
var
  asked: Integer;
begin
  Fill(4);
  FTree.HScroll.Position := FTree.HScroll.Max;
  Paint;
  FTree.Items[0].Text := HALF_TEXT;
  Paint;
  FTree.Items[4].Text := 'x';
  asked := FTree.Invalidations;
  Paint;
  AssertEquals('as far as there is content', FTree.RangeX - FTree.ContentRect.Width,
    FTree.ScrolledLeft);
  AssertTrue('and it is painted there', FTree.Invalidations > asked);
  asked := FTree.Invalidations;
  Paint;
  AssertEquals('once', asked, FTree.Invalidations);
end;

{ The bar that goes leaves the rows more room, and a tree at the bottom shows more of what is
  above: the paint that finds the range narrower has painted the rows too high. }
procedure TTreeRangeTest.TestWithoutTheBarTheRowsGoDown;
var
  mirrored: Boolean;
  asked, was: Integer;
  r: TRect;
begin
  FTree.Options := FTree.Options + [toEditable];
  for mirrored := False to True do
  begin
    if mirrored then FTree.BiDiMode := bdRightToLeft;
    FTree.Items.Clear;
    Fill(40);
    FTree.ScrolledTop := 100000;
    Paint;
    AssertTrue('precondition: both bars', FTree.HScroll.Visible and FTree.VScroll.Visible);
    Paint;
    FTree.ScrolledTop := 100000;
    Paint;
    AssertTrue('precondition: it opens', FTree.EditNode(N(38), -1));
    was := FTree.ScrolledTop;
    FTree.Items[40].Text := 'x';
    asked := FTree.Invalidations;
    Paint;
    AssertFalse('precondition: the bar has gone', FTree.HScroll.Visible);
    AssertTrue('precondition: and the view has moved up', FTree.ScrolledTop < was);
    AssertTrue('so it is painted again', FTree.Invalidations > asked);
    AssertTrue('the editor is still open', FTree.Editor.Visible);
    AssertTrue(FTree.GetCellRect(N(38), -1, r));
    AssertEquals('and in its row', r.Top, FTree.Editor.Top);
    asked := FTree.Invalidations;
    Paint;
    AssertEquals('once', asked, FTree.Invalidations);
    FTree.CancelEdit;
  end;
end;

{ Ten rows fill the view: only under a horizontal bar do they need the vertical one, which
  goes with it, and then what a tree is laid out from -- the right edge, mirrored -- moves. }
procedure TTreeRangeTest.TestWithoutEitherBarTheRowsGoToTheSide;
var
  asked: Integer;
  r: TRect;
begin
  FTree.BiDiMode := bdRightToLeft;
  FTree.Options := FTree.Options + [toEditable];
  Fill(9);
  Paint;
  AssertTrue('precondition: both bars', FTree.HScroll.Visible and FTree.VScroll.Visible);
  AssertTrue('precondition: it opens', FTree.EditNode(N(3), -1));
  FTree.Items[9].Text := 'x';
  asked := FTree.Invalidations;
  Paint;
  AssertFalse('precondition: neither', FTree.HScroll.Visible or FTree.VScroll.Visible);
  AssertEquals('precondition: no offset has changed', 0, FTree.ScrolledTop + FTree.ScrolledLeft);
  AssertTrue('it is painted again', FTree.Invalidations > asked);
  AssertTrue(FTree.DisplayRect(N(3), True, r));
  AssertEquals('and the editor is over its caption', r.Right, FTree.Editor.BoundsRect.Right);
end;

procedure TTreeRangeTest.TestTheWidestRowOutOfViewIsShortened;
var
  wide, got: Integer;
begin
  Fill(40);
  FTree.ScrolledTop := 100000;
  Paint;
  wide := FTree.RangeX;
  AssertTrue('precondition: the widest is in view', wide > FTree.Width);
  FTree.ScrolledTop := 0;
  Paint;
  AssertEquals('precondition: out of view it still counts', wide, FTree.RangeX);
  FTree.Items[40].Text := HALF_TEXT;
  Paint;
  got := FTree.RangeX;
  AssertTrue(Format('it counts as wide as it is now: %d, was %d', [got, wide]),
    (got < wide) and (got > FTree.Width));
  FTree.Items[40].Text := 'x';
  Paint;
  got := FTree.RangeX;
  AssertTrue('the bar has gone', not FTree.HScroll.Visible);
  { from here on it is kept as ever }
  FTree.Items[1].Text := WIDE_TEXT;
  Paint;
  FTree.ScrolledTop := 400;
  Paint;
  AssertEquals('a new widest row counts out of view too', wide, FTree.RangeX);
  FTree.ScrolledTop := 0;
  FTree.Items[1].Text := 'item 2';
  Paint;
  AssertEquals('and that one shortened', got, FTree.RangeX);
  AssertEquals('the rows in view are what counts now', Fresh, got);
end;

{ An item tells the tree of every change. Breaks when one that leaves the row as wide as it
  was, or wider, costs the range -- and a scrolled view its place. }
procedure TTreeRangeTest.TestAChangeOutOfViewThatNarrowsNothing;
var
  wide, i: Integer;
  it: TTyTreeNodeItem;
  b: TBitmap;
begin
  FTree.Options := FTree.Options + [toCheckSupport];
  FRed := TImageList.Create(nil);
  b := TBitmap.Create;
  try
    b.SetSize(16, 16);
    FRed.Add(b, nil);
  finally
    b.Free;
  end;
  FTree.Images := FRed;
  Fill(40);
  it := FTree.Items[40];
  it.CheckType := ctCheckBox;
  it.ImageIndex := 0;
  FTree.ScrolledTop := 100000;
  Paint;
  wide := FTree.RangeX;
  FTree.ScrolledTop := 0;
  FTree.ScrolledLeft := 30;
  Paint;
  for i := 0 to 3 do
  begin
    case i of
      0: it.CheckState := csChecked;
      1: it.ImageIndex := 0;                 { what it is }
      2: it.ImageIndex := -1;                { the slot is the list's, not the row's }
      3: it.Text := WIDE_TEXT + ' and more';
    end;
    Paint;
    if i = 3 then
      AssertTrue('longer: wider', FTree.RangeX > wide)
    else
      AssertEquals(Format('change %d: as wide as it was', [i]), wide, FTree.RangeX);
    AssertEquals(Format('change %d: the view stays where it is', [i]), 30, FTree.ScrolledLeft);
  end;
end;

{ What does narrow such a row, besides its text: the check box. }
procedure TTreeRangeTest.TestACheckBoxOutOfViewComesAndGoes;
var
  wide, plain: Integer;
  it: TTyTreeNodeItem;
begin
  FTree.Options := FTree.Options + [toCheckSupport];
  Fill(40);
  FTree.ScrolledTop := 100000;
  Paint;
  plain := FTree.RangeX;
  it := FTree.Items[40];
  it.CheckType := ctCheckBox;
  Paint;
  wide := FTree.RangeX;
  AssertEquals('precondition: the box', plain + 16, wide);
  FTree.ScrolledTop := 0;
  Paint;
  AssertEquals('precondition: kept', wide, FTree.RangeX);
  it.CheckType := ctNone;
  Paint;
  AssertEquals('without the box', plain, FTree.RangeX);
end;

{ A tree can make a row when it paints it, and one that is higher than the others, or comes with
  an open branch, is a new layout in the middle of that paint. The range is kept all the same,
  and so is where it comes from. }
procedure TTreeRangeTest.TestARowMadeByThePaintKeepsIt;
var
  i, y, wide: Integer;
begin
  for i := 0 to 1 do
  begin
    FTexts.Clear;
    FTree.Clear;
    if i = 0 then
    begin
      FTree.Options := FTree.Options + [toVariableNodeHeight];
      FTree.OnMeasureItem := @HigherRow;
    end
    else
    begin
      FTree.Options := FTree.Options - [toVariableNodeHeight];
      FTree.OnMeasureItem := nil;
      FTree.OnInitNode := @InitOpen;
      FTree.OnInitChildren := @OneChild;
    end;
    FillVirtual(100);
    FTexts[2] := WIDE_TEXT;
    Paint;
    Paint;
    wide := FTree.RangeX;
    AssertTrue(Format('%d: precondition: a bar', [i]), wide > FTree.Width);
    y := 0;
    while y < 600 do
    begin
      Inc(y, 90);
      FTree.ScrolledTop := y;
      Paint;
      AssertEquals(Format('%d: scrolled to %d', [i, y]), wide, FTree.RangeX);
      AssertTrue(Format('%d: the bar is there', [i]), FTree.HScroll.Visible);
    end;
  end;
end;

{ ... in an item tree too, which then knows whose change narrows it: also in a paint that has
  made a row on the way, above the widest one or with that one out of view. }
procedure TTreeRangeTest.TestAnItemRowMadeByThePaintKeepsIt;
var
  i, wide: Integer;
begin
  for i := 0 to 1 do
  begin
    FTree.Items.Clear;
    FTree.Options := FTree.Options + [toVariableNodeHeight];
    FTree.OnMeasureItem := @HigherRow;
    Fill(60);
    FTree.Items[60].Text := 'row';
    FTree.Items[12].Text := WIDE_TEXT;
    FTree.ScrolledTop := 200;
    Paint;
    Paint;
    wide := FTree.RangeX;
    AssertTrue('precondition: a bar', wide > FTree.Width);
    if i = 0 then FTree.ScrolledTop := 180 else FTree.ScrolledTop := 700;
    Paint;
    AssertEquals(Format('%d: kept in a paint that makes rows', [i]), wide, FTree.RangeX);
    if i = 0 then FTree.ScrolledTop := 160 else FTree.ScrolledTop := 900;
    FTree.Items[12].Text := 'x';
    Paint;
    AssertTrue(Format('%d: narrower in such a paint', [i]), FTree.RangeX < FTree.Width);
  end;
end;

{ A text made for the room there is brings the bars, has less room and is short: nothing that
  narrows the range, or the bars would go, the text be long, the bars come, for ever. Over the
  sizes at which the rows just fit and around them. }
procedure TTreeRangeTest.TestATextThatDependsOnTheRoomSettles;
var
  w, h, k, kind, most, both: Integer;
  mirrored: Boolean;
begin
  FTree.OnGetText := @RoomText;
  FTree.RootNodeCount := 5;
  for kind := 0 to 1 do
    for mirrored := False to True do
    begin
      FByRoom := kind;
      if mirrored then FTree.BiDiMode := bdRightToLeft else FTree.BiDiMode := bdLeftToRight;
      most := 0;
      both := 0;
      for h := 49 to 57 do
        for w := 200 to 206 do
        begin
          FTree.SetBounds(0, 0, w, 2 * h);
          FTree.ShowRoot := not FTree.ShowRoot;   { nothing is known any more }
          for k := 1 to 2 do
          begin
            FTree.Invalidate;
            most := Max(most, PaintsToSettle);
            { a part of the window is uncovered: nobody has asked the tree for that }
            most := Max(most, PaintsToSettle);
          end;
          if Bars = 'HV' then Inc(both);
        end;
      AssertTrue(Format('text %d, mirrored %s: %d paints in a row',
        [FByRoom, BoolToStr(mirrored, True), most]), most <= 2);
      AssertTrue('precondition: some sizes have both bars', both > 5);
    end;
end;

{ ... and the bars do not come and go with each repaint, which would take the view back to the
  start. }
procedure TTreeRangeTest.TestSuchATextDoesNotMakeTheBarsComeAndGo;
var
  i, wide, kind: Integer;
begin
  FTree.OnGetText := @RoomText;
  for kind := 0 to 1 do
  begin
    FByRoom := kind;
    FTree.Clear;
    FTree.RootNodeCount := 5;
    { a width at which a text cut to the room is a pixel or two too wide for no bar }
    for i := 200 to 212 do
    begin
      FTree.SetBounds(0, 0, i, 100);
      FTree.ShowRoot := not FTree.ShowRoot;
      PaintsToSettle;
      if Bars = 'HV' then Break;
    end;
    AssertEquals('precondition: both bars', 'HV', Bars);
    wide := FTree.RangeX;
    FTree.ScrolledLeft := 5;
    for i := 1 to 4 do
    begin
      FTree.Invalidate;
      Paint;
      AssertEquals(Format('text %d, repaint %d: the bars', [FByRoom, i]), 'HV', Bars);
      AssertEquals('the range', wide, FTree.RangeX);
      AssertEquals('and the view', 5, FTree.ScrolledLeft);
    end;
  end;
end;

{ A handler that sets the caption of an item by the room, after the tree is painted. Its changes
  narrow nothing. }
procedure TTreeRangeTest.TestAnItemSetByTheRoomSettles;
var
  h, k, kind, most, both: Integer;
begin
  Fill(4);
  FTree.Items[4].Text := 'row';
  for kind := 1 to 2 do
  begin
    FTree.OnAfterCellPaint := nil;
    case kind of
      1: FTree.OnAfterCellPaint := @SetTextByRoomAfter;
    else
      FTree.OnDrawNode := @SetTextByRoomAfter;
      FTree.Options := FTree.Options + [toOwnerDraw];
    end;
    most := 0;
    both := 0;
    for h := 96 to 116 do
    begin
      FTree.SetBounds(0, 0, 200, h);
      for k := 1 to 3 do
      begin
        FTree.Invalidate;
        most := Max(most, PaintsToSettle);
      end;
      if Bars = 'HV' then Inc(both);
    end;
    AssertTrue(Format('handler %d: %d paints in a row', [kind, most]), most <= 4);
    AssertTrue('precondition: some heights have both bars', (kind = 2) or (both > 5));
  end;
end;

{ What a handler of the paint empties leaves the range; the next change from outside a paint is as any other. }
procedure TTreeRangeTest.TestWhatThePaintShortensNarrowsNothing;
var
  i, wide: Integer;
begin
  for i := 0 to 1 do   { the second time in a tree that has been through it }
  begin
    FTree.Items.Clear;
    Fill(0);
    wide := FTree.RangeX;
    AssertTrue('precondition', FTree.HScroll.Visible);
    FTree.OnAfterCellPaint := @EmptyItAfter;
    FTree.Invalidate;
    AssertTrue(Format('%d: it settles', [i]), PaintsToSettle <= 2);
    AssertEquals('precondition: emptied', '', FTree.Items[0].Text);
    FTree.OnAfterCellPaint := nil;
    FTree.Invalidate;
    Paint;
    AssertEquals(Format('%d: the range stays', [i]), wide, FTree.RangeX);
    FTree.Items[0].Text := 'x';
    Paint;
    AssertFalse(Format('%d: from outside it narrows', [i]), FTree.HScroll.Visible);
    { and with every caption empty there is no row the range is from }
    FTree.Items[0].Text := '';
    Paint;
    Paint;
    AssertEquals('nothing is there', 0, FTree.RangeX);
    FTree.Items[0].Text := WIDE_TEXT;
    Paint;
    AssertEquals(Format('%d: wide again', [i]), wide, FTree.RangeX);
  end;
end;

{ The pointer rests where the horizontal bar comes. It has left the row then, which is lit no
  more, and with the bar gone it would be on the row again: no end, when that decides how wide
  the row is. A row that is bold while it is lit, with and without a paint event (which makes
  every change of the pointer repaint all of the tree), and a text made for the room. }
procedure TTreeRangeTest.TestTheBarUnderThePointerSettles;
var
  kind, i, fits: Integer;
  items: Boolean;
  what: string;
begin
  FCtl.LoadThemeCss(THEME_CSS + ' TyTreeNode:hover { font-weight: 700; }');
  FTree.HotTrack := True;
  { it fits, vertical bar and all, but not in bold }
  fits := (300 - 12 - 8) * 10 div FTenW;
  for items := False to True do
    for kind := 0 to 2 do
    begin
      what := Format('items %s, %d', [BoolToStr(items, True), kind]);
      FTree.OnAfterCellPaint := nil;
        FTree.OnGetText := nil;
      FTree.XMouseLeave;
      FTree.Items.Clear;
      FTree.Clear;
      FTexts.Clear;
      if kind = 2 then
      begin
        FTree.SetBounds(0, 0, 200, 100);
        FByRoom := 0;
      end
      else
        FTree.SetBounds(0, 0, 300, 200);
      if items then
      begin
        Fill(30);
        FTree.Items[30].Text := 'row';
        if kind < 2 then FTree.Items[9].Text := StringOfChar('w', fits)
        else while FTree.Items.Count > 5 do FTree.Items.DeleteItem(FTree.Items[5]);
        if kind = 2 then FTree.OnAfterCellPaint := @SetTextByRoomAfter;
      end
      else
      begin
        FillVirtual(30);
        FTexts[9] := StringOfChar('w', fits);
        if kind = 2 then
        begin
          FTree.OnGetText := @RoomText;
          FTree.RootNodeCount := 5;
        end;
      end;
      if kind = 1 then FTree.OnAfterCellPaint := @NothingAfter;
      if (kind = 2) and not items then FTree.OnAfterCellPaint := @NothingAfter;
      Paint;
      if kind < 2 then AssertFalse(what + ': precondition: it fits', FTree.HScroll.Visible);
      i := PointerPaints(FTree.Height - 6);
      AssertTrue(Format('%s: %d paints', [what, i]), i <= 6);
      AssertTrue(what + ': precondition: a bar has come', FTree.HScroll.Visible);
    end;
end;

{ A virtual tree has no items to tell it of a change. Its range stays, as it did before #748,
  whatever is repainted or scrolled, until the layout is a new one -- and no row out of view is
  asked for its text. }
procedure TTreeRangeTest.TestAVirtualTreeNarrowsWithANewLayout;
var
  i, wide, asked: Integer;
  node: PTyTreeNode;
begin
  FillVirtual(100);
  FTree.HasChildren[FTree.GetFirst] := True;
  FTree.OnInitChildren := @OneChild;
  for i := 0 to 4 do
  begin
    FTexts[4] := WIDE_TEXT;
    FTree.ScrolledTop := 0;
    Paint;
    wide := FTree.RangeX;
    AssertTrue('precondition', wide > FTree.Width);
    FTexts[4] := 'x';
    FTree.Invalidate;
    Paint;
    AssertEquals(Format('%d: Invalidate leaves it', [i]), wide, FTree.RangeX);
    FTree.ScrolledTop := 60;
    asked := FTree.TextsAsked;
    Paint;
    asked := FTree.TextsAsked - asked;
    AssertTrue(Format('%d: the rows in view are asked for (%d)', [i, asked]), asked <= 11);
    AssertEquals(Format('%d: so does scrolling', [i]), wide, FTree.RangeX);
    node := FTree.GetFirst;
    case i of
      0: FTree.Expanded[node] := True;
      1: FTree.Expanded[node] := False;
      2: begin FTexts.Add('new'); FTree.AddChild(nil); end;
      3: FTree.DeleteNode(FTree.GetLastChild(nil));
      4: FTree.NodeVisible[FTree.GetLastChild(nil)] := False;
    end;
    AssertEquals(Format('%d: a new layout keeps the view where it is', [i]), 60, FTree.ScrolledTop);
    Paint;
    AssertTrue(Format('%d: and narrows it', [i]), FTree.RangeX < FTree.Width);
  end;
end;

{ The text of a row that is read when it is painted: a long one meanwhile, and Invalidate. }
procedure TTreeRangeTest.TestALoadingTextNarrowsWithANewLayout;
var
  wide: Integer;
begin
  FillVirtual(4);
  FTree.OnGetText := @LoadingText;
  Paint;
  wide := FTree.RangeX;
  AssertTrue('precondition: the long one was there', wide > FTree.Width);
  AssertTrue('it settles', PaintsToSettle <= 2);
  AssertEquals('the range is that of the long one', wide, FTree.RangeX);
  FTree.Invalidate;
  Paint;
  AssertEquals('after Invalidate too', wide, FTree.RangeX);
  FTexts.AddObject('new', Self);
  FTree.AddChild(nil);
  PaintsToSettle;
  AssertFalse('a new layout measures what is there', FTree.HScroll.Visible);
end;

{ A row that is wider while the pointer lights it widens the range, and leaves it. }
procedure TTreeRangeTest.TestARowLitWideLeavesTheRangeWide;
var
  plain, lit: Integer;
begin
  FCtl.LoadThemeCss(THEME_CSS + ' TyTreeNode:hover { font-weight: 700; }');
  FTree.HotTrack := True;
  Fill(4);
  Paint;
  plain := FTree.RangeX;
  FTree.XMouseMove([], 20, MidY(N(4)));
  Paint;
  lit := FTree.RangeX;
  AssertTrue('precondition: bold is wider', lit > plain);
  FTree.XMouseMove([], 20, MidY(N(0)));
  Paint;
  AssertEquals('the bar does not follow the pointer', lit, FTree.RangeX);
  FTree.Invalidate;
  Paint;
  AssertEquals('nor any repaint', lit, FTree.RangeX);
  FTree.Items[4].ImageIndex := 0;
  Paint;
  AssertEquals('a change of the item measures it again', plain, FTree.RangeX);
end;

procedure TTreeRangeTest.TestAnotherRowChangesNothing;
var
  wide, asked, usual: Integer;
begin
  Fill(40);
  FTree.ScrolledTop := 100000;
  Paint;
  wide := FTree.RangeX;
  FTree.ScrolledTop := 0;
  Paint;
  usual := FTree.TextsAsked;
  FTree.Invalidate;
  Paint;
  usual := FTree.TextsAsked - usual;
  FTree.Items[3].Text := 'x';          { in view }
  FTree.Items[30].Text := 'x';         { out of view }
  asked := FTree.TextsAsked;
  Paint;
  AssertEquals('the widest is what it was', wide, FTree.RangeX);
  AssertEquals('and is not measured for it', usual, FTree.TextsAsked - asked);
end;

procedure TTreeRangeTest.TestOneOfTwoAsWideIsShortened;
var
  wide, i: Integer;
begin
  Fill(4);
  FTree.Items[1].Text := WIDE_TEXT;
  Paint;
  wide := FTree.RangeX;
  FTree.Items[4].Text := 'x';
  Paint;
  AssertEquals('the other one is as wide', wide, FTree.RangeX);
  FTree.Items[4].Text := WIDE_TEXT;
  Paint;
  FTree.Items[1].Text := 'x';
  Paint;
  AssertEquals('whichever of them it was', wide, FTree.RangeX);
  for i := 0 to 4 do FTree.Items[i].Text := 'x';
  Paint;
  AssertTrue('neither any more', FTree.RangeX < FTree.Width);
end;

procedure TTreeRangeTest.TestAnEmptyCaptionCountsAsNothing;
var
  got: Integer;
begin
  Fill(4);
  FTree.Items[4].Text := '';
  Paint;
  got := FTree.RangeX;
  AssertFalse('no bar', FTree.HScroll.Visible);
  AssertEquals(Fresh, got);
end;

procedure TTreeRangeTest.TestAnotherRowGrowsMeanwhile;
var
  wide, got: Integer;
begin
  Fill(4);
  wide := FTree.RangeX;
  FTree.Items[4].Text := 'x';
  FTree.Items[2].Text := WIDE_TEXT + ' and more';
  Paint;
  got := FTree.RangeX;
  AssertTrue('wider', got > wide);
  AssertEquals(Fresh, got);
  FTree.Items[2].Text := 'x';
  Paint;
  AssertFalse('and that one is what it is held to now', FTree.HScroll.Visible);
end;

procedure TTreeRangeTest.TestInsideAnUpdate;
var
  wide, got, i: Integer;
begin
  Fill(40);
  for i := 0 to 1 do
  begin
    FTree.Items[40].Text := WIDE_TEXT;
    FTree.ScrolledTop := 100000;
    Paint;
    wide := FTree.RangeX;
    AssertTrue('precondition', wide > FTree.Width);
    if i = 1 then FTree.ScrolledTop := 0;   { the widest row is out of view }
    Paint;
    FTree.BeginUpdate;
    try
      FTree.Items[40].Text := 'x';
      Paint;   { a window may be uncovered at any time }
    finally
      FTree.EndUpdate;
    end;
    Paint;
    got := FTree.RangeX;
    AssertTrue('narrower after it', got < wide);
    AssertFalse('without a bar', FTree.HScroll.Visible);
    AssertEquals(Fresh, got);
  end;
end;

{ The range is that of the widest row seen: going up and down it must not come and go. }
procedure TTreeRangeTest.TestScrollingAloneKeepsIt;
var
  wide, i: Integer;
begin
  Fill(40);
  FTree.ScrolledTop := 100000;
  Paint;
  wide := FTree.RangeX;
  AssertTrue('precondition', wide > FTree.Width);
  for i := 9 downto 0 do
  begin
    FTree.ScrolledTop := i * 60;
    Paint;
    AssertEquals(Format('at %d', [i * 60]), wide, FTree.RangeX);
  end;
end;

{ Deleted, hidden, under a collapsed node: the layout is another one, and measured anew. A new
  node may even have the memory of the one that has gone. }
procedure TTreeRangeTest.TestTheRowTheWidestWasIsGone;
var
  i: Integer;
begin
  Fill(4);
  FTree.NodeVisible[N(4)] := False;
  Paint;
  AssertFalse('hidden', FTree.HScroll.Visible);
  FTree.NodeVisible[N(4)] := True;
  Paint;
  FTree.NodeVisible[N(4)] := False;
  FTree.Items[4].Text := WIDE_TEXT + ' and more';
  Paint;
  AssertFalse('hidden, and changed since', FTree.HScroll.Visible);
  FTree.NodeVisible[N(4)] := True;
  Paint;
  AssertTrue('shown', FTree.HScroll.Visible);
  FTree.Items.DeleteItem(FTree.Items[4]);
  Paint;
  AssertFalse('deleted', FTree.HScroll.Visible);
  FTree.Items.Clear;
  FillVirtual(5);
  FTexts[4] := WIDE_TEXT;
  Paint;
  AssertTrue('precondition', FTree.HScroll.Visible);
  FTree.DeleteNode(FTree.GetLastChild(nil));
  for i := 1 to 3 do
  begin
    FTexts.Add('new');
    FTree.AddChild(nil);
  end;
  FTexts[4] := 'new';
  Paint;
  AssertFalse('deleted from a virtual tree', FTree.HScroll.Visible);
end;

{ From right to left the editor goes with the content, and so with a view that is taken back
  because there is less to scroll to. }
procedure TTreeRangeTest.TestAnOpenEditorGoesWithTheView;
var
  right: Integer;
begin
  FTree.BiDiMode := bdRightToLeft;
  FTree.Options := FTree.Options + [toEditable];
  FTree.Indent := 60;
  FTree.ShowRoot := True;
  Fill(4);
  AssertTrue('precondition: it opens', FTree.EditNode(N(1), -1));
  right := FTree.Editor.BoundsRect.Right;
  FTree.HScroll.Position := 30;
  AssertEquals('precondition: it has gone with the content', right + 30,
    FTree.Editor.BoundsRect.Right);
  FTree.Items[4].Text := 'x';
  Paint;
  AssertEquals('precondition: nothing to scroll any more', 0, FTree.ScrolledLeft);
  AssertTrue('it is open still', FTree.Editor.Visible);
  AssertEquals('and back over its caption', right, FTree.Editor.BoundsRect.Right);
end;

procedure TTreeRangeTest.TestInColumnsTheColumnsDecide;
begin
  Fill(4);
  (FTree.Header.Columns.Add as TTyColumn).Width := 120;
  (FTree.Header.Columns.Add as TTyColumn).Width := 280;
  Paint;
  AssertEquals(400, FTree.RangeX);
  FTree.Items[4].Text := 'x';
  Paint;
  AssertEquals('their width, whatever the captions are', 400, FTree.RangeX);
  FTree.HScroll.Position := 50;
  FTree.Items[2].Text := WIDE_TEXT;
  Paint;
  AssertEquals(400, FTree.RangeX);
  AssertEquals(50, FTree.ScrolledLeft);
end;

{ The cost. A change of a caption measures nothing, and the next paint asks for the texts it
  paints and for that of the row that was the widest -- however many have changed, and that one
  every time. }
procedure TTreeRangeTest.TestChangingEveryCaptionAsksForOneRowMore;
const
  MANY = 3000;
var
  i, k, asked, usual: Integer;
begin
  Fill(MANY);
  FTree.ScrolledTop := 100000;
  Paint;
  AssertTrue('precondition: the widest has been seen', FTree.RangeX > FTree.Width);
  FTree.ScrolledTop := 0;
  Paint;
  usual := FTree.TextsAsked;
  FTree.Invalidate;
  Paint;
  usual := FTree.TextsAsked - usual;
  AssertTrue(Format('precondition: a paint asks for the rows in view (%d)', [usual]),
    (usual >= 9) and (usual <= 11));
  asked := FTree.TextsAsked;
  for k := 1 to 3 do
    for i := MANY downto 0 do FTree.Items[i].Text := 'changed ' + IntToStr(k);
  AssertEquals('no text is asked for while they change', asked, FTree.TextsAsked);
  Paint;
  AssertEquals('the next paint asks for one more than it always does', usual + 1,
    FTree.TextsAsked - asked);
  AssertFalse('and has the range right', FTree.HScroll.Visible);
  asked := FTree.TextsAsked;
  FTree.Invalidate;
  Paint;
  AssertEquals('and the one after for what it always does', usual, FTree.TextsAsked - asked);
end;

initialization
  RegisterTest(TTreeWideIconTest);
  RegisterTest(TTreeSelectFromCodeTest);
  RegisterTest(TTreeSelectedBoxTest);
  RegisterTest(TTreeMirroredScrollTest);
  RegisterTest(TTreeRangeTest);
end.
