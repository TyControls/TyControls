unit test.paintparts.list;
{$mode objfpc}{$H+}

{ #654: a list view works out only what a repaint asks for. How that is checked: test.paintparts. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Types, Math, Graphics, Controls, Forms, ImgList, StdCtrls, LCLType, LCLIntf,
  ComCtrls, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.Columns, tyControls.ListView,
  tyControls.ListView.Layout, tyControls.Icons.Lucide, test.paintparts;

type
  TPartsList = class(TTyListView)
  public
    Log: TAskLog;
    procedure Invalidate; override;
    procedure InvalidatePart(const ARect: TRect); override;
    procedure XDown(X, Y: Integer);
    procedure XMove(X, Y: Integer; AShift: TShiftState = []);
    procedure XLeave;
    function XCell(AIndex: Integer): TRect;
    procedure XCheckStates(AFirst: Integer);
  end;

  TDrawingList = class(TPartsList)
  protected
    procedure Paint; override;
  end;

  TRowDrawingList = class(TPartsList)
  protected
    procedure RenderItem(P: TTyPainter; AIndex: Integer; const ACell: TRect;
      const AStyle: TTyStyleSet; AStates: TTyStateSet); override;
  end;

  TCustomDrawingList = class(TPartsList)
  protected
    function IsCustomDrawn(ATarget: TCustomDrawTarget; AStage: TCustomDrawStage): Boolean; override;
  end;

  TPartsListClass = class of TPartsList;

  TTyListPaintPartsTest = class(TPartsCase)
  private
    FListClass: TPartsListClass;
    FItems, FSubs, FDraws, FPosts, FControls: Integer;
    FSkip: Integer;
    procedure HAdvSub(Sender: TObject; ACanvas: TCanvas; AIndex, ASubItem: Integer; ARect: TRect;
      AState: TOwnerDrawState; AStage: TCustomDrawStage; var ADefaultDraw: Boolean);
    procedure HAdvControl(Sender: TObject; ACanvas: TCanvas; ARect: TRect; AStage: TCustomDrawStage;
      var ADefaultDraw: Boolean);
    procedure HItem(Sender: TObject; ACanvas: TCanvas; AIndex: Integer; ARect: TRect;
      AState: TOwnerDrawState; var ADefaultDraw: Boolean);
    procedure HSub(Sender: TObject; ACanvas: TCanvas; AIndex, ASubItem: Integer; ARect: TRect;
      AState: TOwnerDrawState; var ADefaultDraw: Boolean);
    procedure HControl(Sender: TObject; ACanvas: TCanvas; ARect: TRect; var ADefaultDraw: Boolean);
    procedure HAdvItem(Sender: TObject; ACanvas: TCanvas; AIndex: Integer; ARect: TRect;
      AState: TOwnerDrawState; AStage: TCustomDrawStage; var ADefaultDraw: Boolean);
    procedure HDraw(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    function NewList(AView: TTyListViewStyle; ACount: Integer = 30; AColumns: Integer = 4): TPartsList;
    procedure AddGroups(AList: TPartsList);
  published
    procedure TestReport;
    procedure TestReportScrolledSideways;
    procedure TestReportWithEverythingInARow;
    procedure TestImagesLargerThanTheirRow;
    procedure TestAnImageStandingInTheNextColumn;
    procedure TestOneListOfImagesTooLarge;
    procedure TestTheOtherViews;
    procedure TestThePointerDuringAnUpdate;
    procedure TestGroups;
    procedure TestTheRubberBand;
    procedure TestTransparentAndGradientGrounds;
    procedure TestCustomDraw;
    procedure TestOwnerDraw;
    procedure TestRowsOutsideAreNotWorkedOut;
    procedure TestCustomDrawEventsRunForWhatShows;
    procedure TestThePointerAsksForItsRowsOnly;
    procedure TestThePointerOnTheHeaderAsksForTheHeaderOnly;
    procedure TestTheWholeListIsAskedForWhenOthersDrawOnIt;
    procedure TestPaintMessages;
  end;

implementation

const
  cGradients = ' TyListView { background: linear-gradient(90, #fff0f0, #f0f0ff); border-radius: 9px; }'
    + ' TyListViewItem:selected { background: linear-gradient(90, #3060c0, #60a0ff); color: #ffffff; }'
    + ' TyListViewHeader { background: linear-gradient(0, #ffffff, #c0c8e0); }';
  cTransparent = ' TyListView { background: none; border-radius: 9px; }';

procedure TPartsList.Invalidate;
begin
  if Log <> nil then Inc(Log.Whole);
  inherited Invalidate;
end;

procedure TPartsList.InvalidatePart(const ARect: TRect);
begin
  if Log <> nil then Log.Add(ARect);
  inherited InvalidatePart(ARect);
end;

procedure TPartsList.XDown(X, Y: Integer);
begin
  MouseDown(mbLeft, [ssLeft], X, Y);
end;

procedure TPartsList.XMove(X, Y: Integer; AShift: TShiftState);
begin
  MouseMove(AShift, X, Y);
end;

procedure TPartsList.XLeave;
begin
  MouseLeave;
end;

function TPartsList.XCell(AIndex: Integer): TRect;
begin
  Result := ItemCellRect(AIndex);
end;

procedure TPartsList.XCheckStates(AFirst: Integer);
begin
  Checked[AFirst] := True;
  Checked[AFirst + 2] := True;
end;

procedure TDrawingList.Paint;
begin
  inherited Paint;
end;

procedure TRowDrawingList.RenderItem(P: TTyPainter; AIndex: Integer; const ACell: TRect;
  const AStyle: TTyStyleSet; AStates: TTyStateSet);
begin
  inherited RenderItem(P, AIndex, ACell, AStyle, AStates);
end;

function TCustomDrawingList.IsCustomDrawn(ATarget: TCustomDrawTarget;
  AStage: TCustomDrawStage): Boolean;
begin
  Result := (ATarget = dtItem) and (AStage = cdPrePaint);
end;

{ ---- TTyListPaintPartsTest -------------------------------------------------- }

procedure TTyListPaintPartsTest.HItem(Sender: TObject; ACanvas: TCanvas; AIndex: Integer;
  ARect: TRect; AState: TOwnerDrawState; var ADefaultDraw: Boolean);
begin
  Inc(FItems);
  if AIndex mod 3 = 0 then ACanvas.Brush.Color := RGBToColor(255, 250 - AIndex * 3, 160);
  if AIndex mod 3 = 1 then ACanvas.Font.Color := clRed;
  if AIndex = FSkip then
  begin
    ACanvas.Brush.Color := clAqua;
    ACanvas.FillRect(ARect.Left - 9, ARect.Top - 9, ARect.Right - 30, ARect.Bottom + 9);
    ADefaultDraw := False;
  end;
end;

procedure TTyListPaintPartsTest.HSub(Sender: TObject; ACanvas: TCanvas; AIndex, ASubItem: Integer;
  ARect: TRect; AState: TOwnerDrawState; var ADefaultDraw: Boolean);
begin
  Inc(FSubs);
  if (AIndex + ASubItem) mod 4 = 0 then ACanvas.Brush.Color := RGBToColor(180, 220, 255);
  if (AIndex + ASubItem) mod 5 = 0 then
  begin
    ACanvas.Brush.Color := clYellow;
    ACanvas.Ellipse(ARect.Left - 5, ARect.Top - 5, ARect.Right + 5, ARect.Bottom + 5);
    ADefaultDraw := False;
  end;
end;

procedure TTyListPaintPartsTest.HControl(Sender: TObject; ACanvas: TCanvas; ARect: TRect;
  var ADefaultDraw: Boolean);
begin
  Inc(FControls);
  ACanvas.Brush.Color := RGBToColor(225, 245, 225);
  ACanvas.FillRect(ARect.Left + 20, ARect.Top + 15, ARect.Right - 40, ARect.Bottom - 25);
end;

procedure TTyListPaintPartsTest.HAdvItem(Sender: TObject; ACanvas: TCanvas; AIndex: Integer;
  ARect: TRect; AState: TOwnerDrawState; AStage: TCustomDrawStage; var ADefaultDraw: Boolean);
begin
  if AStage <> cdPostPaint then Exit;
  Inc(FPosts);
  ACanvas.Pen.Color := RGBToColor(AIndex * 7, 60, 60);
  ACanvas.Line(ARect.Left, ARect.Top - 4, ARect.Right, ARect.Bottom + 4);
end;

procedure TTyListPaintPartsTest.HDraw(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  Inc(FDraws);
  if Index mod 2 = 0 then
    (Sender as TTyCustomListView).DefaultDrawItem(ACanvas, Index, ARect, AState)
  else
  begin
    ACanvas.Brush.Color := RGBToColor(90 + Index * 5, 200, 140);
    ACanvas.FillRect(ARect.Left + 12, ARect.Top - 7, ARect.Right - 12, ARect.Bottom - 5);
  end;
end;

function TTyListPaintPartsTest.NewList(AView: TTyListViewStyle; ACount, AColumns: Integer): TPartsList;
var
  i, c: Integer;
  col: TTyColumn;
  it: TTyListItem;
begin
  FSkip := -1;
  if FListClass = nil then FListClass := TPartsList;
  Result := FListClass.Create(FForm);
  Result.Controller := FCtl;
  Result.Parent := FForm;
  Result.SetBounds(0, 0, cW, cH);
  Result.ViewStyle := AView;
  for c := 0 to AColumns - 1 do
  begin
    col := Result.Header.Columns.Add as TTyColumn;
    col.Text := 'Col ' + IntToStr(c);
    col.Width := 90;
  end;
  Result.Items.BeginUpdate;
  try
    for i := 0 to ACount - 1 do
    begin
      it := Result.Items.Add;
      it.Caption := 'Mg ' + IntToStr(i);
      it.ImageIndex := i mod 3;
      it.StateIndex := (i + 1) mod 3;
      for c := 1 to AColumns - 1 do it.SubItems.Add(Format('s%d of %d', [c, i]));
    end;
  finally
    Result.Items.EndUpdate;
  end;
  Result.HandleNeeded;
end;

procedure TTyListPaintPartsTest.AddGroups(AList: TPartsList);
var
  i: Integer;
begin
  for i := 0 to 3 do
  begin
    AList.Groups.Add.Caption := 'Group ' + IntToStr(i);
    AList.Groups[i].Footer := 'End of ' + IntToStr(i);
    AList.Groups[i].TitleImage := i mod 3;
  end;
  AList.Groups[1].Collapsed := True;
  for i := 0 to AList.Items.Count - 1 do AList.Items[i].GroupIndex := i mod 4;
  AList.GroupView := True;
end;

procedure TTyListPaintPartsTest.TestReport;
var
  l: TPartsList;
begin
  l := NewList(lvsReport);
  l.GridLines := True;
  l.SortColumn := 1;
  CheckParts('a report', l);
  l.BiDiMode := bdRightToLeft;
  CheckParts('mirrored', l);
  l.BiDiMode := bdLeftToRight;
  CheckParts('at a device scale of 2', l, 2);
  CheckPartsRetina('a report', l);
  l.StyleOverride := '--sort-glyph-size: 60;';
  CheckSweep('a sort mark larger than its section', l);
  l.StyleOverride := '';
  l.Font.PixelsPerInch := 144;
  CheckParts('at 150%', l);
  l.Enabled := False;
  CheckParts('disabled', l);
end;

procedure TTyListPaintPartsTest.TestReportScrolledSideways;
var
  l: TPartsList;
begin
  l := NewList(lvsReport, 30, 5);
  l.GridLines := True;
  Picture(l, nil, 1).Free;
  SetScroll(l, False, 13);
  SetScroll(l, True, 47);
  AssertEquals('scrolled down', 13, l.ScrollOffsetY);
  AssertEquals('and sideways', 47, l.ScrollOffsetX);
  CheckParts('scrolled part of a row', l);
  l.BiDiMode := bdRightToLeft;
  CheckParts('mirrored', l);
end;

procedure TTyListPaintPartsTest.TestReportWithEverythingInARow;
var
  l: TPartsList;
  way: Integer;
begin
  for way := 0 to 1 do
  begin
    l := NewList(lvsReport);
    l.HotTrack := True;
    l.HideSelection := False;
    l.MultiSelect := True;
    l.RowSelect := way = 0;
    l.Checkboxes := True;
    l.SmallImages := BakedIcons(16);
    l.StateImages := BakedIcons(16);
    l.Items[2].Indent := 1;
    l.Items[3].OverlayIndex := 2;
    l.XCheckStates(1);
    l.ItemIndex := 2;
    Picture(l, nil, 1).Free;
    l.XMove(100, (l.XCell(4).Top + l.XCell(4).Bottom) div 2);
    CheckParts('boxes, images, a selected and a lit row', l);
    l.Free;
  end;
end;

procedure TTyListPaintPartsTest.TestImagesLargerThanTheirRow;
var
  l: TPartsList;
begin
  l := NewList(lvsReport);
  l.SmallImages := BakedIcons(43);
  CheckParts('images larger than their row', l);
  l.StyleOverride := '--listview-small-icon-size: 40;';
  CheckParts('and a slot larger than it', l);
  l.StyleOverride := '--listview-state-icon-size: 39;';
  l.SmallImages := nil;
  l.StateImages := BakedIcons(39);
  CheckParts('state images larger than their row', l);
  l.Header.Images := BakedIcons(48);
  (l.Header.Columns.Items[1] as TTyColumn).ImageIndex := 1;
  l.StyleOverride := '--listview-header-icon-size: 48;';
  CheckSweep('a header image larger than the header', l);
end;

procedure TTyListPaintPartsTest.TestAnImageStandingInTheNextColumn;
var
  l: TPartsList;
begin
  l := NewList(lvsReport);
  l.SmallImages := BakedIcons(16);
  l.StateImages := BakedIcons(16);
  (l.Header.Columns.Items[0] as TTyColumn).Width := 14;
  CheckParts('a main column narrower than its images', l);
  l.BiDiMode := bdRightToLeft;
  CheckParts('mirrored', l);
  l.Free;
  l := NewList(lvsReport, 30, 1);
  l.SmallImages := BakedIcons(16);
  l.StateImages := BakedIcons(16);
  (l.Header.Columns.Items[0] as TTyColumn).Width := 12;
  CheckParts('a row narrower than its images', l);
end;

procedure TTyListPaintPartsTest.TestOneListOfImagesTooLarge;
const
  cTokens: array[0..3] of string = ('', '--listview-small-icon-size: 40;',
    '--listview-large-icon-size: 30;', '--listview-state-icon-size: 58;');
var
  l: TPartsList;
  v: TTyListViewStyle;
  which, token, edge, i: Integer;
  name: string;
begin
  { one of the three lists at a time, larger than its slot or its slot larger than the cell }
  for v := Low(TTyListViewStyle) to High(TTyListViewStyle) do
    for which := 0 to 2 do
      for token := 0 to High(cTokens) do
        for edge := 0 to 3 do
        begin
          l := NewList(v, 12);
          l.StyleOverride := cTokens[token];
          case edge of
            0: l.SmallImages := BakedIcons(70);
            1: l.SmallImages := BakedIcons(24);
            2: l.SmallImages := BakedIcons(60, 12);
            3:   { exactly as large as the slot, whatever that is }
              begin
                l.SmallImages := CountedIcons;
                for i := 0 to 11 do
                begin
                  l.Items[i].ImageName := '';
                  l.Items[i].ImageIndex := i mod 6;
                end;
              end;
          end;
          if which = 1 then
          begin
            l.LargeImages := l.SmallImages;
            l.SmallImages := nil;
          end
          else if which = 2 then
          begin
            l.StateImages := l.SmallImages;
            l.SmallImages := nil;
          end;
          WriteStr(name, v, ', list ', which, ', token ', token, ', images ', edge);
          Picture(l, nil, 1).Free;
          FFew := True;
          FAround := l.XCell(4);
          CheckParts(name, l);
          FFew := False;
          FAround := Rect(0, 0, 0, 0);
          l.Free;
        end;
end;

procedure TTyListPaintPartsTest.TestTheOtherViews;
var
  l: TPartsList;
  v: TTyListViewStyle;
  name: string;
begin
  for v := Low(TTyListViewStyle) to High(TTyListViewStyle) do
  begin
    if v = lvsReport then Continue;
    WriteStr(name, v);
    l := NewList(v);
    l.HotTrack := True;
    l.HideSelection := False;
    l.Checkboxes := True;
    l.LargeImages := BakedIcons(48);
    l.SmallImages := BakedIcons(16);
    l.StateImages := BakedIcons(16);
    l.TileSubLineCount := 2;
    l.XCheckStates(1);
    l.ItemIndex := 1;
    Picture(l, nil, 1).Free;
    l.XMove(l.XCell(2).Left + 9, (l.XCell(2).Top + l.XCell(2).Bottom) div 2);
    CheckParts(name, l);
    SetScroll(l, v = lvsList, 17);
    CheckParts(name + ', scrolled', l);
    l.BiDiMode := bdRightToLeft;
    CheckParts(name + ', mirrored', l);
    l.LargeImages := BakedIcons(70);
    l.SmallImages := BakedIcons(70);
    l.StateImages := BakedIcons(60);
    CheckParts(name + ', images larger than their cell', l);
    l.Free;
  end;
end;

procedure TTyListPaintPartsTest.TestGroups;
var
  l: TPartsList;
  v: TTyListViewStyle;
begin
  for v := Low(TTyListViewStyle) to High(TTyListViewStyle) do
  begin
    if not (v in [lvsReport, lvsIcon, lvsTile]) then Continue;
    l := NewList(v);
    l.SmallImages := BakedIcons(16);
    l.LargeImages := BakedIcons(48);
    l.GroupHeaderImages := BakedIcons(16);
    AddGroups(l);
    CheckParts('groups', l);
    SetScroll(l, False, 71);
    CheckParts('groups, scrolled', l);
    l.GroupHeaderImages := BakedIcons(50);
    CheckParts('a group image larger than the band', l);
    l.BiDiMode := bdRightToLeft;
    CheckParts('mirrored', l);
    l.Free;
  end;
end;

procedure TTyListPaintPartsTest.TestTheRubberBand;
var
  l: TPartsList;
begin
  l := NewList(lvsIcon, 5);
  l.LargeImages := BakedIcons(48);
  l.MultiSelect := True;
  l.HideSelection := False;
  Picture(l, nil, 1).Free;
  l.XDown(cW - 30, cH - 20);
  l.XMove(cW - 90, cH - 60, [ssLeft]);
  l.XMove(40, 50, [ssLeft]);
  CheckParts('a rubber band', l);
end;

procedure TTyListPaintPartsTest.TestTransparentAndGradientGrounds;
var
  l: TPartsList;
begin
  l := NewList(lvsReport);
  l.HideSelection := False;
  l.ItemIndex := 2;
  FCtl.StyleOverride := cGradients;
  CheckParts('gradients', l, 1, True);
  FCtl.StyleOverride := cTransparent;
  CheckParts('no background', l);
  FCtl.StyleOverride := cTransparent + ' TyListView:disabled { opacity: 0.4; }';
  l.Enabled := False;
  CheckParts('no background, dimmed', l);
end;

procedure TTyListPaintPartsTest.TestCustomDraw;
var
  l: TPartsList;
  v: TTyListViewStyle;
begin
  for v := Low(TTyListViewStyle) to High(TTyListViewStyle) do
  begin
    if not (v in [lvsReport, lvsIcon, lvsList]) then Continue;
    l := NewList(v);
    l.GridLines := True;
    l.HideSelection := False;
    l.ItemIndex := 3;
    l.OnCustomDrawItem := @HItem;
    CheckParts('OnCustomDrawItem', l);
    FSkip := 2;
    l.OnCustomDrawSubItem := @HSub;
    CheckParts('and OnCustomDrawSubItem', l);
    l.OnCustomDraw := @HControl;
    CheckParts('and OnCustomDraw', l);
    l.OnAdvancedCustomDrawItem := @HAdvItem;
    CheckParts('and the stage after', l);
    CheckPartsRetina('all of them', l);
    if v = lvsReport then
    begin
      l.SmallImages := BakedIcons(43);
      CheckParts('and images larger than their row', l);
    end;
    l.Free;
  end;
end;

procedure TTyListPaintPartsTest.TestOwnerDraw;
var
  l: TPartsList;
begin
  l := NewList(lvsReport);
  l.OwnerDraw := True;
  l.OnDrawItem := @HDraw;
  l.HideSelection := False;
  l.ItemIndex := 2;
  CheckParts('OnDrawItem', l);
  AddGroups(l);
  CheckParts('OnDrawItem in groups', l);
end;

procedure TTyListPaintPartsTest.TestRowsOutsideAreNotWorkedOut;
var
  l: TPartsList;
  r: TRect;
begin
  l := NewList(lvsReport, 30, 3);
  Picture(l, nil, 1).Free;
  AssertTrue('a whole paint draws all the rows', TextsDrawn(l, nil) >= 3 * 9);
  r := l.XCell(4);
  AssertEquals('one row: a text a column, no header', 3,
    TextsDrawn(l, RectsOf([Rect(0, r.Top, cW, r.Bottom)])));
  AssertEquals('one cell', 1, TextsDrawn(l, RectsOf([Rect(100, r.Top, 170, r.Bottom)])));
  CheckPrepared('a list', l, Rect(100, r.Top, 170, r.Bottom));
  AssertEquals('one section of the header', 1, TextsDrawn(l, RectsOf([Rect(125, 4, 150, 9)])));
  {$IFDEF LCLWin32}   { elsewhere the box round the two rows is asked for }
  AssertEquals('two rows, and none between them', 6, TextsDrawn(l,
    RectsOf([Rect(0, r.Top, cW, r.Bottom), Rect(0, l.XCell(7).Top, cW, l.XCell(7).Bottom)])));
  {$ENDIF}
  l.Free;
  l := NewList(lvsIcon);
  l.LargeImages := BakedIcons(48);
  Picture(l, nil, 1).Free;
  r := l.XCell(4);
  AssertEquals('one icon and its label', 1, TextsDrawn(l, RectsOf([r])));
  l.Free;
  l := NewList(lvsReport, 30, 3);
  AddGroups(l);
  Picture(l, nil, 1).Free;
  r := l.XCell(4);
  AssertEquals('a row in a group, without the group''s band', 3,
    TextsDrawn(l, RectsOf([Rect(0, r.Top + 1, cW, r.Bottom - 1)])));
  l.Free;
  l := NewList(lvsIcon, 24);
  l.LargeImages := BakedIcons(48);
  AddGroups(l);
  Picture(l, nil, 1).Free;
  r := l.XCell(4);
  AssertEquals('an icon in a group', 1, TextsDrawn(l, RectsOf([r])));
end;

procedure TTyListPaintPartsTest.TestCustomDrawEventsRunForWhatShows;
var
  l: TPartsList;
  r: TRect;
begin
  l := NewList(lvsReport, 30, 3);
  l.OnCustomDraw := @HControl;
  l.OnCustomDrawItem := @HItem;
  l.OnCustomDrawSubItem := @HSub;
  l.OnAdvancedCustomDrawItem := @HAdvItem;
  Picture(l, nil, 1).Free;
  r := l.XCell(4);
  FItems := 0; FSubs := 0; FPosts := 0; FControls := 0;
  Picture(l, RectsOf([Rect(0, r.Top, cW, r.Bottom)]), 1).Free;
  AssertEquals('OnCustomDrawItem', 1, FItems);
  AssertEquals('OnCustomDrawSubItem', 2, FSubs);
  AssertEquals('the stage after', 1, FPosts);
  AssertEquals('OnCustomDraw is about the control, and always runs', 1, FControls);
  FItems := 0; FSubs := 0;
  Picture(l, RectsOf([Rect(100, r.Top, 170, r.Bottom)]), 1).Free;
  AssertEquals('one cell: its item', 1, FItems);
  AssertEquals('and its column', 1, FSubs);
  l.OwnerDraw := True;
  l.OnDrawItem := @HDraw;
  FDraws := 0;
  Picture(l, RectsOf([Rect(0, r.Top, cW, r.Bottom)]), 1).Free;
  AssertEquals('OnDrawItem', 1, FDraws);
end;

procedure TTyListPaintPartsTest.TestThePointerAsksForItsRowsOnly;
var
  icons: TTyLucideImageList;
  l: TPartsList;
  before, after: TBGRABitmap;
  r, q: TRect;
  way, h: Integer;
begin
  for way := 0 to 5 do
  begin
    case way of
      { an image larger than its row, in the ink of the row }
      5:
        begin
          FCtl.StyleOverride := ' TyListViewItem:hover { color: #ff0000; }';
          l := NewList(lvsReport);
          l.StyleOverride := '--listview-small-icon-size: 43;';
          icons := TTyLucideImageList.Create(FForm);
          icons.Names.Text := 'house' + LineEnding + 'bell' + LineEnding + 'book';
          l.SmallImages := icons;
        end;
      { a row from side to side, no frame and no bar: every pixel of it changes }
      4:
        begin
          FCtl.StyleOverride := ' TyListView { border-width: 0; border-radius: 0; }'
            + ' TyListViewItem:hover { background: #ff8800; }';
          l := NewList(lvsReport, 9, 1);
          (l.Header.Columns.Items[0] as TTyColumn).Width := cW;
        end;
      1: l := NewList(lvsIcon);
      2: begin l := NewList(lvsReport); l.SmallImages := BakedIcons(43); end;
    else
      l := NewList(lvsReport);
    end;
    if way = 3 then
    begin
      AddGroups(l);
      l.BiDiMode := bdRightToLeft;
    end;
    l.HotTrack := True;
    Picture(l, nil, 1).Free;
    if way < 3 then SetScroll(l, False, 5);
    Picture(l, nil, 1).Free;
    l.Log := FLog;
    r := l.XCell(4);
    q := l.XCell(8);
    h := r.Bottom - r.Top;
    if way in [2, 5] then h := h + 2 * 43;
    FLog.Clear;
    before := Picture(l, nil, 1);
    after := nil;
    try
      l.XMove((r.Left + Min(r.Right, cW)) div 2, (r.Top + r.Bottom) div 2);
      after := Picture(l, nil, 1);
      CheckAsked('the pointer comes in', before, after, cW * h);
      FreeAndNil(before);
      before := after;
      after := nil;
      FLog.Clear;
      l.XMove((q.Left + Min(q.Right, cW)) div 2, (q.Top + q.Bottom) div 2);
      after := Picture(l, nil, 1);
      CheckAsked('it goes from one row to another', before, after, 2 * cW * h);
      FreeAndNil(before);
      before := after;
      after := nil;
      FLog.Clear;
      l.XLeave;
      after := Picture(l, nil, 1);
      CheckAsked('it leaves', before, after, cW * h);
    finally
      before.Free;
      after.Free;
    end;
    l.Log := nil;
    l.Free;
  end;
end;

procedure TTyListPaintPartsTest.TestThePointerDuringAnUpdate;
var
  l: TPartsList;
  y: Integer;
begin
  l := NewList(lvsReport);
  l.HotTrack := True;
  l.Header.Options := l.Header.Options + [hoHotTrack];
  Picture(l, nil, 1).Free;
  y := l.XCell(3).Top + 9;
  l.Log := FLog;
  l.BeginUpdate;
  try
    { the rows are not where they were painted: which of them to ask for is not known }
    l.XMove(100, y);
    AssertEquals('no row by itself', 0, Length(FLog.Parts));
    AssertTrue('the list', FLog.Whole > 0);
    FLog.Clear;
    l.XMove(130, 6);
    AssertEquals('nor the header by itself', 0, Length(FLog.Parts));
  finally
    l.EndUpdate;
  end;
  l.Log := nil;
end;

procedure TTyListPaintPartsTest.TestThePointerOnTheHeaderAsksForTheHeaderOnly;
var
  l: TPartsList;
  before, after: TBGRABitmap;
begin
  { one section from side to side, no frame: every pixel of the band changes }
  FCtl.StyleOverride := ' TyListViewHeaderSection:hover { background: #ff8800; color: #0000ff; }'
    + ' TyListView { border-width: 0; border-radius: 0; border-color: #00000040; }';
  l := NewList(lvsReport, 4, 1);
  { wider than the list: the line at its end does not show; and the line under the band is thin
    enough to see the band through }
  (l.Header.Columns.Items[0] as TTyColumn).Width := cW + 50;
  l.Header.Options := l.Header.Options + [hoHotTrack];
  Picture(l, nil, 1).Free;
  l.Log := FLog;
  before := Picture(l, nil, 1);
  after := nil;
  try
    l.XMove(130, 6);
    after := Picture(l, nil, 1);
    CheckAsked('a section lit', before, after, l.Width * l.Header.Height);
    FreeAndNil(before);
    before := after;
    after := nil;
    FLog.Clear;
    l.XLeave;
    after := Picture(l, nil, 1);
    CheckAsked('and out again', before, after, l.Width * l.Header.Height);
    { a mark larger than the band, in the ink of its section }
    FCtl.StyleOverride := ' TyListViewHeaderSection:hover { color: #ff0000; }';
    l.Log := nil;
    l.StyleOverride := '--sort-glyph-size: 60;';
    l.SortColumn := 0;
    (l.Header.Columns.Items[0] as TTyColumn).Width := 200;
    Picture(l, nil, 1).Free;
    FreeAndNil(before);
    FreeAndNil(after);
    before := Picture(l, nil, 1);
    l.Log := FLog;
    FLog.Clear;
    l.XMove(130, 6);
    after := Picture(l, nil, 1);
    CheckAsked('with a mark larger than the band', before, after, l.Width * (l.Header.Height + 80));
  finally
    before.Free;
    after.Free;
    l.Log := nil;
  end;
end;

procedure TTyListPaintPartsTest.HAdvSub(Sender: TObject; ACanvas: TCanvas; AIndex,
  ASubItem: Integer; ARect: TRect; AState: TOwnerDrawState; AStage: TCustomDrawStage;
  var ADefaultDraw: Boolean);
begin
end;

procedure TTyListPaintPartsTest.HAdvControl(Sender: TObject; ACanvas: TCanvas; ARect: TRect;
  AStage: TCustomDrawStage; var ADefaultDraw: Boolean);
begin
end;

procedure TTyListPaintPartsTest.TestTheWholeListIsAskedForWhenOthersDrawOnIt;
const
  cNames: array[0..11] of string = ('nobody else', 'OnPaint', 'OnCustomDraw', 'OnCustomDrawItem',
    'OnCustomDrawSubItem', 'OnAdvancedCustomDraw', 'OnAdvancedCustomDrawItem',
    'OnAdvancedCustomDrawSubItem', 'OnDrawItem', 'a class that overrides Paint',
    'a class that overrides RenderItem', 'a class that custom-draws');
var
  l: TPartsList;
  way, view: Integer;
  r: TRect;
begin
  for view := 0 to 1 do
  for way := 0 to High(cNames) do
  begin
    case way of
      9: FListClass := TDrawingList;
      10: FListClass := TRowDrawingList;
      11: FListClass := TCustomDrawingList;
    end;
    if view = 0 then l := NewList(lvsReport) else l := NewList(lvsSmallIcon);
    FListClass := TPartsList;
    l.HotTrack := True;
    l.Header.Options := l.Header.Options + [hoHotTrack];
    case way of
      1: l.OnPaint := @HOnPaint;
      2: l.OnCustomDraw := @HControl;
      3: l.OnCustomDrawItem := @HItem;
      4: l.OnCustomDrawSubItem := @HSub;
      5: l.OnAdvancedCustomDraw := @HAdvControl;
      6: l.OnAdvancedCustomDrawItem := @HAdvItem;
      7: l.OnAdvancedCustomDrawSubItem := @HAdvSub;
      8: l.OnDrawItem := @HDraw;
    end;
    Picture(l, nil, 1).Free;
    l.Log := FLog;
    FLog.Clear;
    r := l.XCell(4);
    l.XMove(r.Left + 30, (r.Top + r.Bottom) div 2);
    CheckAskedWhole(cNames[way] + ', a row', way > 0);
    r := l.XCell(6);
    l.XMove(r.Left + 30, (r.Top + r.Bottom) div 2);
    CheckAskedWhole(cNames[way] + ', another row', way > 0);
    l.XMove(r.Left + 31, (r.Top + r.Bottom) div 2);
    AssertEquals(cNames[way] + ', the same row', 0, FLog.Whole + Length(FLog.Parts));
    l.XLeave;
    CheckAskedWhole(cNames[way] + ', out', way > 0);
    if view = 0 then
    begin
      l.HotTrack := False;
      FLog.Clear;
      l.XMove(130, 6);
      CheckAskedWhole(cNames[way] + ', a header section', way > 0);
      l.XLeave;
      CheckAskedWhole(cNames[way] + ', out of the header', way > 0);
    end;
    l.Log := nil;
    l.Free;
  end;
end;

procedure TTyListPaintPartsTest.TestPaintMessages;
var
  l: TPartsList;
begin
  l := NewList(lvsReport);
  l.HideSelection := False;
  l.ItemIndex := 3;
  CheckMessages('a list', l);
  l.OnCustomDrawItem := @HItem;
  l.OnAdvancedCustomDrawItem := @HAdvItem;
  CheckMessages('a list its application draws on', l);
  CheckWindowIsAsked(l);
end;

initialization
  RegisterTest(TTyListPaintPartsTest);
end.
