unit test.paintparts.tree;
{$mode objfpc}{$H+}

{ #654: a tree works out only what a repaint asks for. How that is checked: test.paintparts. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Types, Math, Graphics, Controls, Forms, ImgList, StdCtrls, LCLType, LCLIntf,
  fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Columns, tyControls.TreeView, tyControls.Icons.Lucide, test.paintparts;

type
  TPartsTree = class(TTyTreeView)
  public
    Log: TAskLog;
    procedure Invalidate; override;
    procedure InvalidatePart(const ARect: TRect); override;
    procedure XDown(X, Y: Integer);
    procedure XMove(X, Y: Integer; AShift: TShiftState = []);
    procedure XLeave;
    procedure XRender(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
  end;

  TDrawingTree = class(TPartsTree)
  protected
    procedure Paint; override;
  end;

  TPartsTreeClass = class of TPartsTree;

  TTyTreePaintPartsTest = class(TPartsCase)
  private
    FTreeClass: TPartsTreeClass;
    FTexts, FPaintTexts, FImageAsks, FInits, FDraws, FAfters, FBefores: Integer;
    FWideNode: Integer;       { the root whose text is long, -1 for none }
    FWideText: Integer;       { how long }
    FNoDefault: Boolean;
    procedure HMirror(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState; var DefaultDraw: Boolean);
    procedure HInit(Sender: TTyCustomTreeView; ParentNode, Node: PTyTreeNode;
      var InitStates: TTyNodeInitStates);
    procedure HChildren(Sender: TTyCustomTreeView; Node: PTyTreeNode; var ChildCount: Cardinal);
    procedure HPlain(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Text: string);
    procedure HText(Sender: TTyCustomTreeView; Node: PTyTreeNode; Column: Integer;
      TextType: TTyVSTTextType; var CellText: string);
    procedure HPaintText(Sender: TTyCustomTreeView; const TargetCanvas: TCanvas;
      Node: PTyTreeNode; Column: Integer; TextType: TTyVSTTextType);
    procedure HImage(Sender: TTyCustomTreeView; Node: PTyTreeNode; Kind: TTyVTImageKind;
      Column: Integer; var Ghosted: Boolean; var ImageIndex: Integer);
    procedure HDraw(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect);
    procedure HAfter(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect);
    procedure HBefore(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState; var DefaultDraw: Boolean);
    procedure ResetCounts;
    function NewTree(AColumns: Integer = 0; ACount: Integer = 14; AExpand: Boolean = True): TPartsTree;
    function RowRect(ATree: TPartsTree; ARow: Integer): TRect;
  published
    procedure TestPlainRows;
    procedure TestRowsAreNotAWholeNumberOfPixelsDown;
    procedure TestEveryLookOfARow;
    procedure TestLinesAndExpanders;
    procedure TestImagesLargerThanTheirRow;
    procedure TestColumnsAndHeader;
    procedure TestAnImageStandingInTheNextColumn;
    procedure TestADraggedColumnAndADraggedNode;
    procedure TestTransparentAndGradientGrounds;
    procedure TestOwnerDrawEvents;
    procedure TestAnEmptyTree;
    procedure TestRowsOutsideAreNotWorkedOut;
    procedure TestColumnsOutsideAreNotWorkedOut;
    procedure TestTheRangeIsThatOfAllRowsInView;
    procedure TestOwnerDrawnRowsHaveNoRange;
    procedure TestThePointerDuringAnUpdate;
    procedure TestANewLongTextIsMeasuredAtTheNextRepaint;
    procedure TestEveryRowInViewIsStillMade;
    procedure TestThePointerAsksForItsRowsOnly;
    procedure TestThePointerOnTheHeaderAsksForTheHeaderOnly;
    procedure TestTheWholeTreeIsAskedForWhenOthersDrawOnIt;
    procedure TestPaintMessages;
  end;

implementation

const
  cGradients = ' TyTreeView { background: linear-gradient(90, #fff0f0, #f0f0ff); border-radius: 9px; }'
    + ' TyTreeNode { background: linear-gradient(0, #ffffff80, #dde6ff80); }'
    + ' TyTreeNode:selected { background: linear-gradient(90, #3060c0, #60a0ff); color: #ffffff; }';
  cTransparent = ' TyTreeView { background: none; border-radius: 9px; }';

procedure TPartsTree.Invalidate;
begin
  if Log <> nil then Inc(Log.Whole);
  inherited Invalidate;
end;

procedure TPartsTree.InvalidatePart(const ARect: TRect);
begin
  if Log <> nil then Log.Add(ARect);
  inherited InvalidatePart(ARect);
end;

procedure TPartsTree.XDown(X, Y: Integer);
begin
  MouseDown(mbLeft, [ssLeft], X, Y);
end;

procedure TPartsTree.XMove(X, Y: Integer; AShift: TShiftState);
begin
  MouseMove(AShift, X, Y);
end;

procedure TPartsTree.XLeave;
begin
  MouseLeave;
end;

procedure TPartsTree.XRender(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  RenderTo(ACanvas, ARect, APPI);
end;

procedure TDrawingTree.Paint;
begin
  inherited Paint;
end;

{ ---- TTyTreePaintPartsTest -------------------------------------------------- }

procedure TTyTreePaintPartsTest.HInit(Sender: TTyCustomTreeView; ParentNode, Node: PTyTreeNode;
  var InitStates: TTyNodeInitStates);
begin
  Inc(FInits);
  if (Sender.GetNodeLevel(Node) < 2) and (Node^.Index mod 3 = 0) and (Sender.Tag <> 0) then
    InitStates := InitStates + [ivsHasChildren, ivsExpanded]
  else if (Sender.Tag <> 0) and (Node^.Index mod 3 = 1) then
    InitStates := InitStates + [ivsHasChildren];
end;

procedure TTyTreePaintPartsTest.HChildren(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var ChildCount: Cardinal);
begin
  ChildCount := 3;
end;

procedure TTyTreePaintPartsTest.HText(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  Column: Integer; TextType: TTyVSTTextType; var CellText: string);
begin
  Inc(FTexts);
  CellText := Format('Mg %d.%d', [Sender.GetNodeLevel(Node), Node^.Index]);
  if Column > 0 then CellText := Format('c%d of %d', [Column, Node^.Index]);
  if (Integer(Node^.Index) = FWideNode) and (Sender.GetNodeLevel(Node) = 0) then
    CellText := StringOfChar('W', FWideText);
end;

procedure TTyTreePaintPartsTest.HPlain(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var Text: string);
begin
  HText(Sender, Node, -1, ttNormal, Text);
end;

procedure TTyTreePaintPartsTest.HPaintText(Sender: TTyCustomTreeView; const TargetCanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; TextType: TTyVSTTextType);
begin
  Inc(FPaintTexts);
  if Node^.Index mod 2 = 0 then TargetCanvas.Font.Color := clRed;
end;

procedure TTyTreePaintPartsTest.HImage(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  Kind: TTyVTImageKind; Column: Integer; var Ghosted: Boolean; var ImageIndex: Integer);
begin
  Inc(FImageAsks);
  case Kind of
    ikNormal: ImageIndex := Node^.Index mod 3;
    ikState: ImageIndex := (Node^.Index + 1) mod 3;
  end;
end;

procedure TTyTreePaintPartsTest.HDraw(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect);
begin
  Inc(FDraws);
  { past its cell on every side: a handler may, and it is cut there }
  ACanvas.Brush.Color := RGBToColor(250, 230 - Node^.Index * 9, 120);
  ACanvas.FillRect(ACellRect.Left + 30, ACellRect.Top - 6, ACellRect.Right + 40, ACellRect.Bottom - 9);
end;

procedure TTyTreePaintPartsTest.HAfter(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect);
begin
  Inc(FAfters);
  ACanvas.Pen.Color := RGBToColor(10 + Node^.Index * 9, 90, 200);
  ACanvas.Line(ACellRect.Left, ACellRect.Top - 3, ACellRect.Right, ACellRect.Bottom + 3);
end;

procedure TTyTreePaintPartsTest.HBefore(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState;
  var DefaultDraw: Boolean);
begin
  Inc(FBefores);
  if Node^.Index mod 2 = 0 then
  begin
    ACanvas.Brush.Color := RGBToColor(200, 255, 200 - 10 * Node^.Index);
    ACanvas.FillRect(ACellRect.Left + 4, ACellRect.Top + 2, ACellRect.Right - 20, ACellRect.Bottom - 2);
  end;
  DefaultDraw := not FNoDefault or (Node^.Index mod 3 <> 1);
end;

procedure TTyTreePaintPartsTest.HMirror(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState;
  var DefaultDraw: Boolean);
var
  x, y: Integer;
begin
  { makes its right half from what is in the left one: a reflection, a blur }
  for y := ACellRect.Top + 1 to ACellRect.Top + 4 do
    for x := 1 to 20 do
      ACanvas.Pixels[ACellRect.Left + 200 + x, y] :=
        ACanvas.Pixels[ACellRect.Left + 10 + x, y] xor $00FF0000;
end;

procedure TTyTreePaintPartsTest.ResetCounts;
begin
  FTexts := 0; FPaintTexts := 0; FImageAsks := 0; FInits := 0;
  FDraws := 0; FAfters := 0; FBefores := 0;
end;

function TTyTreePaintPartsTest.NewTree(AColumns, ACount: Integer; AExpand: Boolean): TPartsTree;
var
  i: Integer;
  c: TTyColumn;
begin
  FWideNode := -1;
  FWideText := 60;
  FNoDefault := False;
  if FTreeClass = nil then FTreeClass := TPartsTree;
  Result := FTreeClass.Create(FForm);
  Result.Controller := FCtl;
  Result.Tag := Ord(AExpand);
  Result.Parent := FForm;
  Result.SetBounds(0, 0, cW, cH);
  Result.OnInitNode := @HInit;
  Result.OnInitChildren := @HChildren;
  { a tree without columns asks the plain event }
  if AColumns > 0 then Result.OnGetTextWithType := @HText else Result.OnGetText := @HPlain;
  for i := 0 to AColumns - 1 do
  begin
    c := Result.Header.Columns.Add as TTyColumn;
    c.Text := 'Col ' + IntToStr(i);
    c.Width := 90;
  end;
  Result.RootNodeCount := ACount;
  Result.HandleNeeded;
end;

function TTyTreePaintPartsTest.RowRect(ATree: TPartsTree; ARow: Integer): TRect;
var
  n: PTyTreeNode;
begin
  n := ATree.GetFirst;
  while ARow > 0 do
  begin
    n := ATree.GetNextVisibleNoInit(n);
    Dec(ARow);
  end;
  AssertTrue('the row is in view', ATree.GetCellRect(n, -1, Result));
  Result.Left := 0;
  Result.Right := ATree.Width;
end;

procedure TTyTreePaintPartsTest.TestPlainRows;
var
  t: TPartsTree;
begin
  t := NewTree;
  CheckParts('a tree', t);
  t.BiDiMode := bdRightToLeft;
  CheckParts('mirrored', t);
  t.BiDiMode := bdLeftToRight;
  CheckParts('at a device scale of 2', t, 2);
  t.Font.PixelsPerInch := 144;
  CheckParts('at 150%', t);
end;

procedure TTyTreePaintPartsTest.TestRowsAreNotAWholeNumberOfPixelsDown;
var
  t: TPartsTree;
begin
  t := NewTree;
  FWideNode := 1;
  Picture(t, nil, 1).Free;
  t.ScrolledTop := 13;
  t.ScrolledLeft := 37;
  AssertEquals('scrolled down', -13, t.OffsetY);
  AssertEquals('and sideways', -37, t.OffsetX);
  CheckParts('scrolled part of a row', t);
  t.BiDiMode := bdRightToLeft;
  CheckParts('scrolled, mirrored', t);
  { what scrolls out sideways is seen in the padding, up to the frame }
  t.BiDiMode := bdLeftToRight;
  FCtl.StyleOverride := ' TyTreeView { padding: 3px 26px; } TyTreeNode { background: none; }';
  t.ScrolledLeft := 21;
  CheckSweep('scrolled, wide padding', t);
end;

procedure TTyTreePaintPartsTest.TestEveryLookOfARow;
var
  t: TPartsTree;
  full: Boolean;
  n: PTyTreeNode;
begin
  for full := False to True do
  begin
    t := NewTree;
    t.HideSelection := False;
    t.HotTrack := True;
    t.ShowSeparators := True;
    t.Options := t.Options + [toMultiSelect, toCheckSupport];
    if full then t.Options := t.Options + [toFullRowSelect]
    else t.Options := t.Options - [toFullRowSelect];
    Picture(t, nil, 1).Free;
    n := t.GetFirst;
    t.CheckType[n] := ctCheckBox;
    n := t.GetNextVisibleNoInit(n);
    t.CheckType[n] := ctTriStateCheckBox;
    t.CheckState[n] := csChecked;
    t.Selected := n;
    n := t.GetNextVisibleNoInit(n);
    t.CheckType[n] := ctRadioButton;
    t.CheckState[n] := csChecked;
    n := t.GetNextVisibleNoInit(n);
    t.CheckType[n] := ctTriStateCheckBox;
    t.CheckState[n] := csMixed;
    t.XMove(90, (RowRect(t, 4).Top + RowRect(t, 4).Bottom) div 2);
    CheckParts('selected, lit and checked rows', t);
    t.OnPaintText := @HPaintText;
    CheckParts('with OnPaintText', t);
    t.Enabled := False;
    CheckParts('disabled', t);
    t.Free;
  end;
end;

procedure TTyTreePaintPartsTest.TestLinesAndExpanders;
var
  t: TPartsTree;
begin
  t := NewTree;
  t.StyleOverride := '--treeview-lines: classic; --treeview-expander: plus-minus; '
    + '--treeview-lines-style: dotted; --treeview-lines-color: #ff0000;';
  CheckParts('classic lines and boxes', t);
  t.StyleOverride := '';
  FCtl.StyleOverride := ' :root { --glyph-chevron-size: 40px; }';
  CheckParts('chevrons larger than a row', t);
  FCtl.StyleOverride := '';
  t.StyleOverride := '--treeview-lines: none;';
  t.DefaultNodeHeight := 5;
  CheckParts('rows lower than their marks', t);
end;

procedure TTyTreePaintPartsTest.TestImagesLargerThanTheirRow;
var
  t: TPartsTree;
begin
  t := NewTree;
  t.OnGetImageIndex := @HImage;
  t.Images := BakedIcons(16);
  CheckParts('images', t);
  t.Images := BakedIcons(41);
  CheckParts('images larger than their row', t);
  t.BiDiMode := bdRightToLeft;
  CheckParts('mirrored', t);
  t.BiDiMode := bdLeftToRight;
  t.Images := nil;
  t.StateImages := BakedIcons(37);
  CheckParts('state images larger than their row', t);
  t.StateImages := nil;
  t.Images := BakedIcons(52, 12);
  CheckParts('images much wider than high', t);
  { a cell left to its handler shows no image, wherever the image would stand }
  t.Images := BakedIcons(41);
  t.OnBeforeCellPaint := @HBefore;
  FNoDefault := True;
  CheckParts('images larger than their row, some the handler''s', t);
  { and what is drawn for a row because of its image is no reason to run its events }
  t.OnBeforeCellPaint := nil;
  t.OnAfterCellPaint := @HAfter;
  t.Options := t.Options + [toOwnerDraw];
  t.OnDrawNode := @HDraw;
  Picture(t, nil, 1).Free;
  ResetCounts;
  Picture(t, RectsOf([RowRect(t, 4)]), 1).Free;
  AssertEquals('OnAfterCellPaint for one row', 1, FAfters);
  AssertEquals('OnDrawNode for one row', 1, FDraws);
end;

procedure TTyTreePaintPartsTest.TestColumnsAndHeader;
var
  t: TPartsTree;
begin
  t := NewTree(4);
  t.Header.Options := t.Header.Options + [hoShowSortGlyphs, hoHotTrack];
  t.Header.SortColumn := 1;
  t.Header.Images := BakedIcons(16);
  (t.Header.Columns.Items[2] as TTyColumn).ImageIndex := 1;
  (t.Header.Columns.Items[1] as TTyColumn).Alignment := taRightJustify;
  CheckSweep('columns', t);
  t.ScrolledTop := 9;
  t.ScrolledLeft := 31;
  t.XMove(120, 6);
  CheckParts('scrolled, a section lit', t);
  t.BiDiMode := bdRightToLeft;
  CheckParts('mirrored', t);
  t.BiDiMode := bdLeftToRight;
  t.StyleOverride := '--sort-glyph-size: 60;';
  FCtl.StyleOverride := ' TyTreeNode { background: none; }';
  CheckSweep('a sort mark larger than its section', t);
  t.StyleOverride := '';
  t.Header.Images := BakedIcons(48);
  CheckSweep('a header image larger than the header', t);
  CheckParts('at a device scale of 2', t, 2);
end;

procedure TTyTreePaintPartsTest.TestAnImageStandingInTheNextColumn;
var
  t: TPartsTree;
  icons: TCustomImageList;
  r: TRect;
begin
  { an image is laid on the canvas after the rows and is not cut to its column }
  t := NewTree(3);
  t.OnGetImageIndex := @HImage;
  t.Images := BakedIcons(20);
  t.StateImages := BakedIcons(24);
  (t.Header.Columns.Items[0] as TTyColumn).Width := 26;
  CheckParts('a main column narrower than its image', t);
  icons := t.StateImages;
  t.StateImages := nil;
  CheckSweep('its node image alone', t);
  { the image is drawn because it stands in the next column: its cell's handlers do not run }
  t.OnAfterCellPaint := @HAfter;
  t.Options := t.Options + [toOwnerDraw];
  t.OnDrawNode := @HDraw;
  Picture(t, nil, 1).Free;
  r := RowRect(t, 2);
  ResetCounts;
  Picture(t, RectsOf([Rect(34, r.Top + 4, 60, r.Bottom - 4)]), 1).Free;
  AssertEquals('OnAfterCellPaint for the next column', 1, FAfters);
  AssertEquals('OnDrawNode for the next column', 1, FDraws);
  t.OnDrawNode := nil;
  t.OnAfterCellPaint := nil;
  t.StateImages := icons;
  t.Images := nil;
  CheckSweep('its state image alone', t);
  t.Images := BakedIcons(20);
  t.OnBeforeCellPaint := @HBefore;
  FNoDefault := True;
  CheckParts('and some cells the handler''s', t);
end;

procedure TTyTreePaintPartsTest.TestADraggedColumnAndADraggedNode;
var
  t: TPartsTree;
  r: TRect;
begin
  t := NewTree(3);
  t.Header.Options := t.Header.Options + [hoDrag];
  Picture(t, nil, 1).Free;
  t.XDown(30, 6);
  t.XMove(60, 6, [ssLeft]);
  t.XMove(140, 6, [ssLeft]);
  CheckParts('a column being dragged', t);
  t.Free;
  t := NewTree;
  t.Options := t.Options + [toNodeDrag];
  Picture(t, nil, 1).Free;
  r := RowRect(t, 0);
  t.XDown(60, (r.Top + r.Bottom) div 2);
  r := RowRect(t, 6);
  t.XMove(64, (r.Top + r.Bottom) div 2 - 20, [ssLeft]);
  t.XMove(64, (r.Top + r.Bottom) div 2, [ssLeft]);
  CheckParts('a node being dragged onto another', t);
  t.XMove(64, r.Top + 1, [ssLeft]);
  CheckParts('and before it', t);
end;

procedure TTyTreePaintPartsTest.TestTransparentAndGradientGrounds;
var
  t: TPartsTree;
begin
  t := NewTree;
  t.HideSelection := False;
  Picture(t, nil, 1).Free;
  t.Selected := t.GetNextVisibleNoInit(t.GetFirst);
  FCtl.StyleOverride := cGradients;
  CheckParts('gradients', t, 1, True);
  FCtl.StyleOverride := cTransparent;
  CheckParts('no background', t);
  FCtl.StyleOverride := cTransparent + ' TyTreeView:disabled { opacity: 0.4; }';
  t.Enabled := False;
  CheckParts('no background, dimmed', t);
end;

procedure TTyTreePaintPartsTest.TestOwnerDrawEvents;
var
  t: TPartsTree;
  columns: Integer;
begin
  for columns := 0 to 1 do
  begin
    t := NewTree(3 * columns);
    t.OnAfterCellPaint := @HAfter;
    CheckParts('OnAfterCellPaint', t);
    t.OnBeforeCellPaint := @HBefore;
    CheckParts('and OnBeforeCellPaint', t);
    FNoDefault := True;
    t.Options := t.Options + [toFullRowSelect];
    t.HideSelection := False;
    t.Selected := t.GetFirst;
    CheckParts('and cells left to the handler', t);
    t.OnBeforeCellPaint := @HMirror;
    if columns = 0 then CheckParts('a handler that reads what is under it', t);
    t.OnBeforeCellPaint := nil;
    t.Options := t.Options + [toOwnerDraw];
    t.OnDrawNode := @HDraw;
    CheckParts('OnDrawNode', t);
    CheckPartsRetina('OnDrawNode', t);
    t.Free;
  end;
end;

procedure TTyTreePaintPartsTest.TestAnEmptyTree;
var
  t: TPartsTree;
begin
  t := NewTree(2, 0);
  t.EmptyListMessage := 'Nothing here';
  CheckParts('an empty tree', t);
end;

procedure TTyTreePaintPartsTest.TestRowsOutsideAreNotWorkedOut;
var
  t: TPartsTree;
  r: TRect;
  all: Integer;
begin
  t := NewTree(0, 14, False);
  t.OnGetImageIndex := @HImage;
  t.Images := BakedIcons(16);
  t.OnPaintText := @HPaintText;
  t.OnAfterCellPaint := @HAfter;
  Picture(t, nil, 1).Free;
  all := TextsDrawn(t, nil);
  AssertTrue('a whole paint draws all the rows', all >= 9);
  r := RowRect(t, 4);
  ResetCounts;
  AssertEquals('texts drawn for one row', 1, TextsDrawn(t, RectsOf([r])));
  AssertEquals('texts asked for', 1, FTexts);
  AssertEquals('OnPaintText', 1, FPaintTexts);
  AssertEquals('OnAfterCellPaint', 1, FAfters);
  AssertEquals('its images: normal and overlay', 2, FImageAsks);
  {$IFDEF LCLWin32}   { elsewhere the box round the two rows is asked for }
  ResetCounts;
  AssertEquals('two rows, and none between them', 2,
    TextsDrawn(t, RectsOf([r, RowRect(t, 7)])));
  AssertEquals('OnAfterCellPaint for the two', 2, FAfters);
  {$ENDIF}
  t.OnBeforeCellPaint := @HBefore;
  t.Images := nil;
  ResetCounts;
  Picture(t, RectsOf([r]), 1).Free;
  AssertEquals('OnBeforeCellPaint', 1, FBefores);
  t.Options := t.Options + [toOwnerDraw];
  t.OnDrawNode := @HDraw;
  ResetCounts;
  Picture(t, RectsOf([r]), 1).Free;
  AssertEquals('OnDrawNode', 1, FDraws);
  ResetCounts;
  Picture(t, nil, 1).Free;
  AssertTrue('all of it: every row', FDraws >= 9);
  { its images: one is made when it is first painted. A repaint of the far end of the rows, and
    then of the end they stand at }
  t.Free;
  t := NewTree(0, 6, False);
  t.OnGetImageIndex := @HImage;
  t.Images := CountedIcons;
  t.Images.Width := cCountedEdge;
  Picture(t, RectsOf([Rect(200, 0, 210, cH)]), 1).Free;
  AssertEquals('images drawn for the far end', 0, IconsDrawn);
  Picture(t, RectsOf([Rect(0, 0, 100, cH)]), 1).Free;
  AssertEquals('and for the end they stand at', 3, IconsDrawn);
end;

procedure TTyTreePaintPartsTest.TestColumnsOutsideAreNotWorkedOut;
var
  t: TPartsTree;
  r: TRect;
begin
  t := NewTree(3, 14, False);
  t.OnAfterCellPaint := @HAfter;
  Picture(t, nil, 1).Free;
  r := RowRect(t, 2);
  AssertEquals('one row: a text a column, no header', 3, TextsDrawn(t, RectsOf([r])));
  ResetCounts;
  AssertEquals('one cell', 1, TextsDrawn(t, RectsOf([Rect(100, r.Top, 170, r.Bottom)])));
  AssertEquals('one text asked for', 1, FTexts);
  AssertEquals('OnAfterCellPaint once', 1, FAfters);
  AssertEquals('one section of the header', 1, TextsDrawn(t, RectsOf([Rect(125, 4, 150, 9)])));
  t.OnBeforeCellPaint := @HBefore;
  ResetCounts;
  Picture(t, RectsOf([Rect(100, r.Top, 170, r.Bottom)]), 1).Free;
  AssertEquals('OnBeforeCellPaint for one cell', 1, FBefores);
  t.OnBeforeCellPaint := nil;
  CheckPrepared('a tree', t, Rect(100, r.Top, 170, r.Bottom));
end;

procedure TTyTreePaintPartsTest.TestTheRangeIsThatOfAllRowsInView;
var
  b: TBitmap;
  i, h, dpi: Integer;
  whole, part: TPartsTree;
  r: TRect;
begin
  whole := NewTree(0, 14, False);
  part := NewTree(0, 14, False);
  FWideNode := 6;
  Picture(whole, nil, 1).Free;
  AssertTrue('the wide row needs a bar', whole.RangeX > whole.Width);
  { the first paint there is shows one narrow row }
  r := Rect(0, 30, part.Width, 40);
  Picture(part, RectsOf([r]), 1).Free;
  AssertEquals('the range does not hang on what was asked for', whole.RangeX, part.RangeX);
  ResetCounts;
  Picture(part, RectsOf([r]), 1).Free;
  Picture(part, RectsOf([r]), 1).Free;
  AssertTrue(Format('known from then on: %d texts asked for in two paints of a row', [FTexts]),
    FTexts <= 14 + 4);
  ResetCounts;
  Picture(part, RectsOf([r]), 1).Free;
  AssertTrue(Format('and at the latest by now: %d', [FTexts]), FTexts <= 2);
  AssertEquals('it stays', whole.RangeX, part.RangeX);
  { another part of the content: other rows }
  part.ScrolledTop := 44;
  ResetCounts;
  Picture(part, RectsOf([r]), 1).Free;
  AssertTrue('scrolled: the rows in view are measured again', FTexts >= 8);
  { painted whole somewhere else, lower or at another density: that has not measured the rows
    as the window shows them }
  FCtl.StyleOverride := ' TyTreeView { padding: 0; border-width: 0; }';
  for i := 0 to 1 do
  begin
    whole.Free;
    part.Free;
    whole := NewTree(0, 6, False);
    part := NewTree(0, 6, False);
    if i = 0 then
    begin
      FWideNode := 5;
      h := 40;
      dpi := 96;
    end
    else
    begin
      { narrow enough for no bar: that would change the height of the view }
      FWideNode := 3;
      FWideText := 20;
      h := cH;
      dpi := 72;
    end;
    b := NewCanvasBitmap(part.Width, h);
    try
      part.XRender(b.Canvas, Rect(0, 0, part.Width, h), dpi);
    finally
      b.Free;
    end;
    Picture(whole, nil, 1).Free;
    AssertTrue('there is something it has not measured', whole.RangeX > part.RangeX);
    Picture(part, RectsOf([Rect(200, 2, 210, 6)]), 1).Free;
    AssertEquals(Format('after a picture %d high, %d dots an inch', [h, dpi]), whole.RangeX, part.RangeX);
  end;
  FCtl.StyleOverride := '';
  FWideText := 60;
  { during an update nothing is asked for, but a window may be uncovered }
  FWideNode := -1;
  whole.Invalidate;
  part.Invalidate;
  whole.RootNodeCount := 40;
  part.RootNodeCount := 40;
  Picture(whole, nil, 1).Free;
  Picture(part, nil, 1).Free;
  FWideNode := 20;
  whole.BeginUpdate;
  part.BeginUpdate;
  try
    whole.ScrolledTop := 300;
    part.ScrolledTop := 300;
    Picture(whole, nil, 1).Free;
    Picture(part, RectsOf([r]), 1).Free;
    AssertTrue('the wide row is in view now', whole.RangeX > whole.Width);
    AssertEquals('scrolled during an update', whole.RangeX, part.RangeX);
  finally
    whole.EndUpdate;
    part.EndUpdate;
  end;
  { a window made higher from below shows rows nobody has measured, without a word to the tree }
  ResetCounts;
  part.Log := FLog;
  FLog.Clear;
  part.SetBounds(0, 0, part.Width, cH + 60);
  if FLog.Whole = 0 then
  begin
    Picture(part, RectsOf([r]), 1).Free;
    AssertTrue('higher: the rows in view are measured again', FTexts >= 8);
  end;
  part.Log := nil;
end;

procedure TTyTreePaintPartsTest.TestOwnerDrawnRowsHaveNoRange;
var
  whole, part: TPartsTree;
begin
  whole := NewTree(0, 14, False);
  whole.Options := whole.Options + [toOwnerDraw];
  whole.OnDrawNode := @HDraw;
  part := NewTree(0, 14, False);
  part.Options := part.Options + [toOwnerDraw];
  part.OnDrawNode := @HDraw;
  FWideNode := 6;
  Picture(whole, nil, 1).Free;
  Picture(part, RectsOf([Rect(0, 30, part.Width, 40)]), 1).Free;
  AssertEquals('what a handler draws has no width the tree knows', whole.RangeX, part.RangeX);
end;

procedure TTyTreePaintPartsTest.TestANewLongTextIsMeasuredAtTheNextRepaint;
var
  t: TPartsTree;
  r: TRect;
  narrow: Integer;
begin
  t := NewTree(0, 14, False);
  Picture(t, nil, 1).Free;
  narrow := t.RangeX;
  r := Rect(0, 30, t.Width, 40);
  { the application's data changed and it says so; the window is mostly covered }
  FWideNode := 6;
  t.Invalidate;
  Picture(t, RectsOf([r]), 1).Free;
  AssertTrue('a row outside the repaint has grown', t.RangeX > narrow + 100);
end;

procedure TTyTreePaintPartsTest.TestEveryRowInViewIsStillMade;
var
  whole, part: TPartsTree;
  inits: Integer;
begin
  whole := NewTree;
  ResetCounts;
  Picture(whole, nil, 1).Free;
  inits := FInits;
  part := NewTree;
  ResetCounts;
  Picture(part, RectsOf([Rect(0, 30, part.Width, 40)]), 1).Free;
  AssertEquals('nodes made by the first paint, whatever it shows', inits, FInits);
  AssertEquals('and the rows there are', whole.RangeY, part.RangeY);
end;

procedure TTyTreePaintPartsTest.TestThePointerAsksForItsRowsOnly;
var
  l: TTyLucideImageList;
  t: TPartsTree;
  before, after: TBGRABitmap;
  r, q: TRect;
  way: Integer;
begin
  for way := 0 to 5 do
  begin
    { 4: a row from side to side, no frame and no bar: every pixel of it changes }
    if way = 4 then
    begin
      FCtl.StyleOverride := ' TyTreeView { padding: 0; border-width: 0; border-radius: 0; }'
        + ' TyTreeNode:hover { background: #ff8800; }';
      t := NewTree(0, 6, False);
    end
    else
      t := NewTree;
    t.HotTrack := True;
    if way in [1, 4, 5] then t.Options := t.Options + [toFullRowSelect];
    { 5: marks and images larger than their row, in the ink of the row }
    if way = 5 then
    begin
      FCtl.StyleOverride := ' :root { --glyph-chevron-size: 44px; } TyTreeNode { background: none; }'
        + ' TyTreeNode:hover { color: #ff0000; }';
      t.OnGetImageIndex := @HImage;
      l := TTyLucideImageList.Create(FForm);
      l.Names.Text := 'house' + LineEnding + 'bell' + LineEnding + 'book';
      l.Width := 41;
      t.Images := l;
    end;
    if way = 2 then
    begin
      t.OnGetImageIndex := @HImage;
      t.Images := BakedIcons(41);
      t.BiDiMode := bdRightToLeft;
    end;
    if way <> 4 then FWideNode := 9;
    Picture(t, nil, 1).Free;
    if way = 3 then t.ScrolledTop := 13;
    Picture(t, nil, 1).Free;
    t.Log := FLog;
    r := RowRect(t, 3);
    q := RowRect(t, 5);
    if way = 5 then r := RowRect(t, 0);
    FLog.Clear;
    before := Picture(t, nil, 1);
    after := nil;
    try
      t.XMove(100, (r.Top + r.Bottom) div 2);
      after := Picture(t, nil, 1);
      CheckAsked('the pointer comes in', before, after, 4 * t.Width * (r.Bottom - r.Top));
      FreeAndNil(before);
      before := after;
      after := nil;
      FLog.Clear;
      t.XMove(100, (q.Top + q.Bottom) div 2);
      after := Picture(t, nil, 1);
      CheckAsked('it goes from one row to another', before, after,
        2 * 4 * t.Width * (r.Bottom - r.Top));
      FLog.Clear;
      t.XMove(100, (q.Top + q.Bottom) div 2 + 1);
      AssertEquals('on the same row: nothing', 0, Length(FLog.Parts) + FLog.Whole);
      FreeAndNil(before);
      before := after;
      after := nil;
      t.XLeave;
      after := Picture(t, nil, 1);
      CheckAsked('it leaves', before, after, 4 * t.Width * (r.Bottom - r.Top));
    finally
      before.Free;
      after.Free;
    end;
    t.Log := nil;
    t.Free;
  end;
end;

procedure TTyTreePaintPartsTest.TestThePointerDuringAnUpdate;
var
  t: TPartsTree;
  y: Integer;
begin
  t := NewTree(3);
  t.Header.Options := t.Header.Options + [hoHotTrack];
  t.HotTrack := True;
  Picture(t, nil, 1).Free;
  y := RowRect(t, 3).Top + 9;
  t.Log := FLog;
  t.BeginUpdate;
  try
    t.XMove(100, y);
    t.HotTrack := False;
    t.XMove(130, 6);
    AssertEquals('put off', 0, FLog.Whole + Length(FLog.Parts));
  finally
    t.EndUpdate;
  end;
  AssertTrue('and asked for in the end', FLog.Whole > 0);
  t.Log := nil;
end;

procedure TTyTreePaintPartsTest.TestThePointerOnTheHeaderAsksForTheHeaderOnly;
var
  t: TPartsTree;
  before, after: TBGRABitmap;
begin
  { one section from side to side, no frame: every pixel of the band changes }
  FCtl.StyleOverride := ' TyTreeHeaderSection:hover { background: #ff8800; color: #0000ff; }'
    + ' TyTreeView { padding: 0; border-width: 0; border-radius: 0; }';
  t := NewTree(1, 4, False);
  (t.Header.Columns.Items[0] as TTyColumn).Width := cW;
  t.Header.Options := t.Header.Options + [hoHotTrack];
  Picture(t, nil, 1).Free;
  t.Log := FLog;
  before := Picture(t, nil, 1);
  after := nil;
  try
    t.XMove(130, 6);
    after := Picture(t, nil, 1);
    CheckAsked('a section lit', before, after, t.Width * t.Header.Height);
    FreeAndNil(before);
    before := after;
    after := nil;
    FLog.Clear;
    t.XLeave;
    after := Picture(t, nil, 1);
    CheckAsked('and out again', before, after, t.Width * t.Header.Height);
    { a mark larger than the band, in the ink of its section }
    FCtl.StyleOverride := ' TyTreeHeaderSection:hover { color: #ff0000; } TyTreeNode { background: none; }';
    t.Log := nil;
    t.StyleOverride := '--sort-glyph-size: 60;';
    t.Header.SortColumn := 0;
    t.Header.Options := t.Header.Options + [hoShowSortGlyphs];
    Picture(t, nil, 1).Free;
    FreeAndNil(before);
    FreeAndNil(after);
    before := Picture(t, nil, 1);
    t.Log := FLog;
    FLog.Clear;
    t.XMove(130, 6);
    after := Picture(t, nil, 1);
    CheckAsked('with a mark larger than the band', before, after, t.Width * (t.Header.Height + 80));
  finally
    before.Free;
    after.Free;
    t.Log := nil;
  end;
end;

procedure TTyTreePaintPartsTest.TestTheWholeTreeIsAskedForWhenOthersDrawOnIt;
const
  cNames: array[0..6] of string = ('nobody else', 'OnPaint', 'OnPaintText', 'OnBeforeCellPaint',
    'OnAfterCellPaint', 'OnDrawNode', 'a class that overrides Paint');
var
  t: TPartsTree;
  way, y: Integer;
begin
  { a handler may draw one row after what the pointer is on in another }
  for way := 0 to High(cNames) do
  begin
    FTreeClass := TPartsTree;
    if way = 6 then FTreeClass := TDrawingTree;
    t := NewTree(3);
    FTreeClass := TPartsTree;
    t.HotTrack := True;
    t.Header.Options := t.Header.Options + [hoHotTrack];
    case way of
      1: t.OnPaint := @HOnPaint;
      2: t.OnPaintText := @HPaintText;
      3: t.OnBeforeCellPaint := @HBefore;
      4: t.OnAfterCellPaint := @HAfter;
      5: t.OnDrawNode := @HDraw;
    end;
    Picture(t, nil, 1).Free;
    y := (RowRect(t, 3).Top + RowRect(t, 3).Bottom) div 2;
    t.Log := FLog;
    FLog.Clear;
    t.XMove(100, y);
    CheckAskedWhole(cNames[way] + ', a row', way > 0);
    t.XMove(100, y + 24);
    CheckAskedWhole(cNames[way] + ', another row', way > 0);
    t.XMove(100, y + 25);
    AssertEquals(cNames[way] + ', the same row', 0, FLog.Whole + Length(FLog.Parts));
    t.XLeave;
    CheckAskedWhole(cNames[way] + ', out', way > 0);
    t.HotTrack := False;
    FLog.Clear;
    t.XMove(130, 6);
    CheckAskedWhole(cNames[way] + ', a header section', way > 0);
    t.XLeave;
    CheckAskedWhole(cNames[way] + ', out of the header', way > 0);
    t.Log := nil;
    t.Free;
  end;
end;

procedure TTyTreePaintPartsTest.TestPaintMessages;
var
  t: TPartsTree;
begin
  t := NewTree(3);
  t.HideSelection := False;
  Picture(t, nil, 1).Free;
  t.Selected := t.GetNextVisibleNoInit(t.GetFirst);
  t.OnAfterCellPaint := @HAfter;
  CheckMessages('a tree', t);
  CheckWindowIsAsked(t);
end;

initialization
  RegisterTest(TTyTreePaintPartsTest);
end.
