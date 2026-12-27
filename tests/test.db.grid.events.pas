unit test.db.grid.events;
{$mode objfpc}{$H+}

{ The data-aware grid, part four (issue #34 phase 2, plan Task 5): the indicator, the
  multiselect, the title click and LCL's events -- and three things the earlier parts left.

  * the indicator: rendered on a sentinel ground, the current record's mark follows the
    dataset -- a triangle browsing (more ink on the side it points away from), an I-beam
    editing (as much ink either side), the same bar in the insert colour inserting -- and a
    selected row carries a dot; right-to-left, the band moves to the right and the triangle
    turns round;
  * dgMultiselect: a plain click selects the record alone, Ctrl+click toggles it, Shift+Down /
    Shift+Up extend and shrink the run one record at a time, dgPersistentMultiSelect keeps the
    selection; SelectedRows deletes, refreshes, answers IndexOf; a selected row is drawn as a
    selected cell; closing the dataset empties the list;
  * a title click is OnTitleClick and never a sort; a divider drag is not a title click but
    OnColumnSized; a column drag is OnColumnMoved;
  * every D9 event at its moment, the dataset on the event's record while it runs;
  * Tab past the window's last field goes on to the next record (appending at the end),
    Shift+Tab back; a check box the dataset will not edit fires no OnCheckBoxChange; one wheel
    notch fires OnMouseWheel once, with and without a dataset (the base grid's fix will make
    a second fire visible here).

  The records are read off the dataset, never through the grid. }

interface

uses
  Classes, SysUtils, Types, Math, Controls, Forms, Graphics, StdCtrls, LCLType, DB, BufDataset,
  Grids, DBGrids, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  dbfixtures, tyControls.Types, tyControls.Painter, tyControls.Grid, tyControls.DB.Grid,
  test.db.grid.nav;

type
  { A table whose BookmarkValid can be told one record is gone (TBufDataset's never says
    so). }
  TStaleDataSet = class(TBufDataset)
  public
    Stale: TBookmark;
    function BookmarkValid(ABookmark: TBookmark): Boolean; override;
  end;

  TDBGridEventProbe = class(TDBGridProbe)
  private
    FNumberRow, FPaintedNumber: Integer;
  public
    { #286: a grid derived from this one may narrow the clip before a cell's host is asked
      (NarrowOn), as TNarrowGrid does in the draw grid's tests; Calls counts the cells
      asked, ClipChanged the calls that came back with another clip than they were
      given, also by an exception. }
    NarrowOn: Boolean;
    NarrowCol, NarrowRow: Integer;
    Narrow: TRect;
    Calls, ClipChanged: Integer;
    Invalidated: Integer;
    procedure Invalidate; override;
    function Snapshot: TBGRABitmap;
    function PaintedNumber(ARow: Integer): Integer;
    procedure IndicatorSlot(out ALeft, ARight: Integer);
    function IndicatorInk: TBGRAPixel;
    function InsertInk: TBGRAPixel;
    function SelectedBackground: TBGRAPixel;
    procedure ClickCellWith(ACol, ARow: Integer; AShift: TShiftState);
    function TitlePoint(ACol: Integer): TPoint;
    function DividerPoint(ACol: Integer): TPoint;
    procedure Press(const APt: TPoint);
    procedure DragTo(const APt: TPoint);
    procedure Release(const APt: TPoint);
    procedure Hover(ACol, ARow: Integer);
    { The grid's own Paint, on its canvas (Snapshot renders without it). }
    procedure PaintNow;
  protected
    function RowNumberAt(APos: Integer): Integer; override;
    function DoDrawCell(P: TTyPainter; ACol, ARow: Integer): Boolean; override;
  end;

  { What a row's indicator cell holds, against a row that shows nothing. }
  TInk = record
    Count, Left, Right, Accent: Integer;
  end;

  TDBGridEventsTest = class(TTestCase)
  private
    FForm: TForm;
    FRows: TDbRowsFixture;
    FGrid: TDBGridEventProbe;
    FLog: TStringList;
    FCount: Integer;
    FEditor: TEdit;
    FTargetCol, FTargetRow: Integer;   { the cell PaintTargetCell is about }
    FSeen: TRect;
    FSeenCalls: Integer;
    FOverdraw: Integer;
    FFill, FRaise: Boolean;
    function DS: TDataSet;
    function ID: Integer;
    function ColOf(const AFieldName: string): Integer;
    function SelectedIDs: string;
    { The log, comma separated, as written. }
    function Logged: string;
    function RowInk(B: TBGRABitmap; ARow, AEmptyRow: Integer): TInk;
    procedure Multiselect;
    { event handlers }
    procedure LogCellClick(Column: TTyDBGridColumn);
    procedure LogTitleClick(Column: TTyDBGridColumn);
    procedure LogColEnter(Sender: TObject);
    procedure LogColExit(Sender: TObject);
    procedure LogColumnMoved(Sender: TObject; FromIndex, ToIndex: Integer);
    procedure LogColumnSized(Sender: TObject);
    procedure LogDrawCell(Sender: TObject; const Rect: TRect; DataCol: Integer;
      Column: TTyDBGridColumn; State: TGridDrawState; APainter: TTyPainter;
      var AHandled: Boolean);
    procedure TakeNameCell(Sender: TObject; const Rect: TRect; DataCol: Integer;
      Column: TTyDBGridColumn; State: TGridDrawState; APainter: TTyPainter;
      var AHandled: Boolean);
    { #286: notes the rectangle the target cell is handed, fills it (and FOverdraw pixels
      round it) in HostInk, and raises when FRaise. }
    procedure PaintTargetCell(Sender: TObject; const Rect: TRect; DataCol: Integer;
      Column: TTyDBGridColumn; State: TGridDrawState; APainter: TTyPainter;
      var AHandled: Boolean);
    procedure ScrollTo(ADX: Integer);
    { The rectangle the target cell is handed, found with the host above; the grid scrolled
      ADX pixels to the left. }
    function RectHandedAt(ADX: Integer): TRect;
    { Pixels of HostInk inside and outside AVisible. }
    procedure CountInk(B: TBGRABitmap; const AVisible: TRect; out AIn, AOut: Integer);
    procedure LogDrawTitle(Sender: TObject; const Rect: TRect; DataCol: Integer;
      Column: TTyDBGridColumn; State: TGridDrawState; APainter: TTyPainter);
    procedure PaintRowThreeRed(Sender: TObject; DataCol: Integer; Column: TTyDBGridColumn;
      AState: TGridDrawState; var AStyle: TTyGridCellAppearance);
    procedure HintTheName(Sender: TObject; Column: TTyDBGridColumn; var AText: string);
    procedure PickTheEdit(Sender: TObject; Column: TTyDBGridColumn; var Editor: TWinControl);
    procedure GrayEveryBox(Sender: TObject; Column: TTyDBGridColumn;
      var AState: TCheckBoxState);
    procedure CountNotify(Sender: TObject);
    procedure CountCheck(Sender: TObject; ACol, ARow: Integer; AChecked: Boolean);
    procedure CountWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint; var Handled: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    { the indicator }
    procedure TestIndicatorFollowsTheDataSetState;
    procedure TestIndicatorMirrorsRightToLeft;
    procedure TestRowNumbersFollowTheRecordWindow;
    procedure TestRowNumbersAfterPrefetch;
    procedure TestRowNumbersReadPositionOncePerFrame;
    procedure TestUnavailableRecordNumbersStayBlank;
    procedure TestRowNumbersShareTheBandWithStatusMarks;
    { #329 }
    procedure TestRowNumbersOffRestoreTheIndicatorWidth;
    procedure TestRowNumberWidthFollowsTheRecordsFetchedNotThePaint;
    procedure TestRowNumberWidthFollowsTheFont;
    { multiselect }
    procedure TestPlainClickSelectsTheRecordAlone;
    procedure TestCtrlClickToggles;
    procedure TestShiftArrowsExtendAndShrinkTheRun;
    procedure TestPersistentMultiSelectKeepsTheSelection;
    procedure TestSelectedRowsDeleteAndIndexOf;
    procedure TestSelectedRowsRefreshDropsStaleBookmarks;
    procedure TestSelectedRowsAreDrawnSelectedWithADot;
    { #752 }
    procedure TestACheckedBoxCanBeSeenInASelectedRow;
    { #742 }
    procedure TestADisabledDataGridIsFaded;
    procedure TestClosingEmptiesTheSelection;
    procedure TestClosingDuringOwnerDestructionReleasesSelection;
    { titles and headers }
    procedure TestTitleClickFiresAndDoesNotSort;
    procedure TestDividerDragIsSizedNotATitleClick;
    procedure TestColumnDragFiresColumnMoved;
    { D9 }
    procedure TestCellClickOnTheClickedRecord;
    procedure TestColExitThenColEnter;
    procedure TestDrawColumnCellSeesEachRowsRecord;
    procedure TestDrawColumnCellCanTakeTheText;
    procedure TestDrawColumnCellIsHandedTheWholeOfACellPartlyOutOfView;
    procedure TestDrawColumnCellInkStaysInTheVisiblePartOfTheCell;
    procedure TestDrawColumnCellDoesNotWidenAClipAlreadySet;
    procedure TestDrawColumnCellPutsTheClipBackAlsoWhenTheHostRaises;
    procedure TestDrawColumnCellOfACellInViewIsHandedItsVisibleRect;
    procedure TestDrawColumnTitleForEachTitle;
    procedure TestPrepareCanvasStylesTheCell;
    procedure TestGetCellHintOnTheHoveredRecord;
    procedure TestSelectEditorPutsTheControlOnTheCell;
    procedure TestEditButtonClick;
    procedure TestUserCheckboxState;
    { the three left over from parts two and three }
    procedure TestTabWrapsToTheNextRecord;
    procedure TestTabOnTheLastRecordAppends;
    procedure TestShiftTabWrapsBack;
    procedure TestTabWrapsOffTheFieldsAtTheEndsOnScreen;
    procedure TestRefusedEditFiresNoCheckBoxChange;
    procedure TestOneNotchFiresTheEventOnce;
  end;

  { Told which records are gone it counts who asks it to compare two bookmarks, or to go to one of
    those; it does not follow them. Its updates have nowhere to go, and are applied, but not one of
    Refused. OnServe: what the server writes into the record then. }
  TGoneRecordDataSet = class(TBufDataset)
  protected
    procedure InternalGotoBookmark(ABookmark: Pointer); override;
    procedure ApplyRecUpdate(UpdateKind: TUpdateKind); override;
  public
    Gone: array of TBookmark;
    Compared, Followed: Integer;
    Refused: set of TUpdateKind;
    OnServe: TDataSetNotifyEvent;
    { As a query does it: an auto-increment gets no number here. }
    procedure OpenAsAQuery;
    procedure IsGone(const ABookmark: TBookmark);
    function CompareBookmarks(Bookmark1, Bookmark2: TBookmark): Longint; override;
  end;

  { As TParadox: a bookmark is a place, and the dataset does not say which are valid, nor which of
    two comes first. NoNumbers: nor how many records there are, and at which it is. }
  TSilentDataSet = class(TDbMemDataset)
  protected
    function GetRecNo: Integer; override;
    function GetRecordCount: Integer; override;
  public
    NoNumbers: Boolean;
    function BookmarkValid(ABookmark: TBookmark): Boolean; override;
    function CompareBookmarks(Bookmark1, Bookmark2: TBookmark): Longint; override;
  end;

  { As TSqlite3Dataset it looks into the record of the first of two bookmarks: Strangers counts how
    often that was not the current one, which is there. }
  TLooksIntoTheFirst = class(TDbMemDataset)
  public
    Strangers: Integer;
    function CompareBookmarks(Bookmark1, Bookmark2: TBookmark): Longint; override;
  end;

  { #775: the bookmarks of a TBufDataset are pointers to its records. Rows are marked, and the
    records of some of them go. #785: another record gets the bookmark. }
  TDBGridMarkedRowsTest = class(TTestCase)
  private
    FForm: TForm;
    FGrid: TDBGridEventProbe;
    FData: TGoneRecordDataSet;
    FPlaces: TDataSet;              // in its place, when it is to be another dataset
    FDir: string;                   // where the files of a TDbf and a TSdfDataSet are
    FSrc: TDataSource;
    FMarks: array of Integer;
    FLog: string;                   // the records LogTheDelete heard of
    FRefused: Integer;              // the one it does not let go
    { A table of ten records, applied, IDs 1..10, and ANew more, 11.., which are not; the rows
      AMarks are marked, and record 5 is the current one. }
    procedure Show(ANew: Integer; const AMarks: array of Integer);
    { Ten records in a TMemDataset, whose bookmarks are places. }
    procedure ShowPlaces(const AMarks: array of Integer);
    { The ten in a TDbf (0), a TJSONDataSet (1), a TSdfDataSet (2) or a TSilentDataSet (3). }
    procedure ShowOther(AKind: Integer; const AMarks: array of Integer);
    procedure ShowGrid(ADataSet: TDataSet; const AMarks: array of Integer);
    procedure Drop;
    function Table: TDataSet;
    { All records, * after a marked one, and whether RecordCount is their number. }
    function Rows: string;
    { The marked ones of the new records are gone. }
    procedure Cancel;
    procedure DeleteRow(AID: Integer);
    procedure DeleteTheSixth(DataSet: TDataSet);
    procedure DeleteTheTenth(DataSet: TDataSet);
    procedure DeleteTheFirst(DataSet: TDataSet);
    procedure DeleteAllOthers(DataSet: TDataSet);
    procedure ClearTheMarks(DataSet: TDataSet);
    procedure LogTheDelete(DataSet: TDataSet);
    procedure LogTheScroll(DataSet: TDataSet);
    procedure FromTheFifthOn(DataSet: TDataSet; var Accept: Boolean);
    procedure GoToRow(AID: Integer);
    { Gives the record AID the number AID + 40, and another name. }
    procedure Change(AID: Integer; ATold: Boolean);
    procedure StampTheName(DataSet: TDataSet);
    procedure NumberThemAnew(DataSet: TDataSet);
    procedure PutOthersInThePlaceOfTheEighth(DataSet: TDataSet);
    procedure WriteAsTheServer(DataSet: TDataSet);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestCancelledRows;
    procedure TestDeletingTheMarkedRowsAfterThat;
    procedure TestARowIsDeletedByCodeBefore;
    procedure TestARowIsDeletedByAHandlerMeanwhile;
    procedure TestDeletedAndApplied;
    procedure TestALoopThatDeletesAndApplies;
    procedure TestRefresh;
    procedure TestASortedTable;
    procedure TestOnlyTheRowsThatAreLeft;
    procedure TestDeletingWhereBookmarksArePlaces;
    procedure TestAHandlerWhereBookmarksArePlaces;
    procedure TestAHandlerRefusesOne;
    procedure TestDatasetsThatDoNotAnswer;
    procedure TestARowIsGoneAndTheDatasetDoesNotAnswer;
    procedure TestADatasetWithoutNumbers;
    procedure TestARowIsHiddenByAFilter;
    procedure TestAMarkDoesNotPassToAnotherRecord;
    procedure TestOtherCodeDeletesWhereBookmarksArePlaces;
    procedure TestAChangedRecordStaysMarked;
    procedure TestAChangedRecordOfAnotherDataset;
    procedure TestARecordIsChangedAndNobodyIsTold;
    procedure TestARecordIsMarkedWhileItIsEdited;
    procedure TestWhatTheServerWrites;
    procedure TestAHandlerChangesTheOthers;
    procedure TestAHandlerPutsOthersInTheirPlace;
    procedure TestTheRecordAfterThem;
    procedure TestWhichBookmarkIsLookedInto;
  end;

implementation

uses
  FileUtil, memds, dbf, sdfdata, fpjson, fpjsondataset, tyControls.StyleModel,
  tyControls.DB.Common, test.db.edits;

type
  TGridAcc = class(TTyCustomGrid);

  TCountingJSON = class(TJSONDataSet)
  public
    Reads: Integer;
    UnknownPosition: Boolean;
    function GetRecNo: Integer; override;
  end;

  { #329: a dataset that reads its records in packets counts only those it has read, so its
    RecordCount grows as the cursor moves on. Fetched (0: all) is how many it has read. }
  TFetchingJSON = class(TJSONDataSet)
  public
    Fetched: Integer;
    function GetRecordCount: Integer; override;
  end;

const
  CInk = 90;   // the colour distance from the empty row's pixel that counts as ink

function HostInk: TBGRAPixel;
begin
  Result := BGRA(200, 20, 20, 255);
end;

function Dist(const A, B: TBGRAPixel): Integer;
begin
  Result := Abs(A.red - B.red) + Abs(A.green - B.green) + Abs(A.blue - B.blue);
end;

{ How closely the way APixel departs from AGround points the way AInk does (the cosine of the
  two colour differences): a mark anti-aliased, or in a translucent ink, onto the ground lies
  on the line from the ground to its ink, whatever its coverage. }
function Toward(const APixel, AGround, AInk: TBGRAPixel): Double;
var
  pr, pg, pb, ir, ig, ib, n: Double;
begin
  pr := APixel.red - AGround.red;
  pg := APixel.green - AGround.green;
  pb := APixel.blue - AGround.blue;
  ir := AInk.red - AGround.red;
  ig := AInk.green - AGround.green;
  ib := AInk.blue - AGround.blue;
  n := Sqrt(pr * pr + pg * pg + pb * pb) * Sqrt(ir * ir + ig * ig + ib * ib);
  if n = 0 then Exit(0);
  Result := (pr * ir + pg * ig + pb * ib) / n;
end;

{ ==================================================================== TStaleDataSet ===== }

function TStaleDataSet.BookmarkValid(ABookmark: TBookmark): Boolean;
begin
  Result := inherited BookmarkValid(ABookmark);
  if Result and (Stale <> nil) and (CompareBookmarks(ABookmark, Stale) = 0) then
    Result := False;
end;

function TSilentDataSet.BookmarkValid(ABookmark: TBookmark): Boolean;
begin
  Result := False;
end;

function TSilentDataSet.GetRecNo: Integer;
begin
  if NoNumbers then Result := -1 else Result := inherited GetRecNo;
end;

function TSilentDataSet.GetRecordCount: Integer;
begin
  if NoNumbers then Result := -1 else Result := inherited GetRecordCount;
end;

function TSilentDataSet.CompareBookmarks(Bookmark1, Bookmark2: TBookmark): Longint;
begin
  Result := 0;
end;

{ =============================================================== TGoneRecordDataSet ===== }

procedure TGoneRecordDataSet.IsGone(const ABookmark: TBookmark);
begin
  SetLength(Gone, Length(Gone) + 1);
  Gone[High(Gone)] := ABookmark;
end;

procedure TGoneRecordDataSet.InternalGotoBookmark(ABookmark: Pointer);
var
  i: Integer;
begin
  for i := 0 to High(Gone) do
    if PBufBookmark(ABookmark)^.BookmarkData = PBufBookmark(@Gone[i][0])^.BookmarkData then
    begin
      Inc(Followed);
      Exit;
    end;
  inherited InternalGotoBookmark(ABookmark);
end;

procedure TGoneRecordDataSet.ApplyRecUpdate(UpdateKind: TUpdateKind);
var
  was: TDataSetState;
begin
  if UpdateKind in Refused then raise EDatabaseError.Create('refused');
  if not Assigned(OnServe) then Exit;
  { as TSQLQuery does }
  was := SetTempState(dsRefreshFields);
  try
    OnServe(Self);
  finally
    RestoreState(was);
  end;
end;

procedure TGoneRecordDataSet.OpenAsAQuery;
begin
  CreateFields;
  BindFields(True);
  Open;
end;

function TGoneRecordDataSet.CompareBookmarks(Bookmark1, Bookmark2: TBookmark): Longint;
begin
  Inc(Compared);
  if Gone <> nil then Exit(1);
  Result := inherited CompareBookmarks(Bookmark1, Bookmark2);
end;

function TLooksIntoTheFirst.CompareBookmarks(Bookmark1, Bookmark2: TBookmark): Longint;
var
  here: TBookmark;
begin
  here := GetBookmark;
  if (Bookmark1 = nil) or (PLongint(Bookmark1)^ <> PLongint(here)^) then Inc(Strangers);
  Result := inherited CompareBookmarks(Bookmark1, Bookmark2);
end;

{ ================================================================ TDBGridEventProbe ===== }

procedure TDBGridEventProbe.Invalidate;
begin
  Inc(Invalidated);
  inherited Invalidate;
end;

function TDBGridEventProbe.Snapshot: TBGRABitmap;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(Width, Height);
    bmp.Canvas.Brush.Color := clFuchsia;   // the sentinel: no theme paints it
    bmp.Canvas.FillRect(0, 0, Width, Height);
    RenderTo(bmp.Canvas, Rect(0, 0, Width, Height), 96);
    Result := TBGRABitmap.Create(bmp);
  finally
    bmp.Free;
  end;
end;

function TDBGridEventProbe.RowNumberAt(APos: Integer): Integer;
begin
  Result := inherited RowNumberAt(APos);
  if APos = FNumberRow then FPaintedNumber := Result;
end;

{ Observe the actual numbers requested by the painter. Zero means no number drawn. }
function TDBGridEventProbe.PaintedNumber(ARow: Integer): Integer;
begin
  FNumberRow := ARow;
  FPaintedNumber := 0;
  Snapshot.Free;
  Result := FPaintedNumber;
end;

function TDBGridEventProbe.DoDrawCell(P: TTyPainter; ACol, ARow: Integer): Boolean;
var
  old, given: TRect;
begin
  Inc(Calls);
  old := P.Bitmap.ClipRect;
  given := old;
  try
    if NarrowOn and (ACol = NarrowCol) and (ARow = NarrowRow) then
    begin
      if not IntersectRect(given, old, P.Dev(Narrow)) then Exit(False);
      P.Bitmap.ClipRect := given;
    end;
    Result := inherited DoDrawCell(P, ACol, ARow);
  finally
    if not EqualRect(P.Bitmap.ClipRect, given) then Inc(ClipChanged);
    P.Bitmap.ClipRect := old;
  end;
end;

procedure TDBGridEventProbe.IndicatorSlot(out ALeft, ARight: Integer);
begin
  if not IndicatorBandX(ALeft, ARight) then
  begin
    ALeft := 0;
    ARight := 0;
  end;
end;

function TDBGridEventProbe.IndicatorInk: TBGRAPixel;
var
  s: TTyStyleSet;
begin
  s := ActiveController.Model.ResolveStyle('TyGridIndicator', StyleClass, []);
  Result := TyColorToBGRA(s.TextColor);
end;

function TDBGridEventProbe.InsertInk: TBGRAPixel;
var
  s: TTyStyleSet;
begin
  s := ActiveController.Model.ResolveStyle('TyGridCell', StyleClass, [tysSelected]);
  Result := TyColorToBGRA(s.Background.Color);
end;

function TDBGridEventProbe.SelectedBackground: TBGRAPixel;
begin
  Result := InsertInk;
end;

procedure TDBGridEventProbe.ClickCellWith(ACol, ARow: Integer; AShift: TShiftState);
var
  r: TRect;
begin
  r := CellRect(ACol, ARow);
  ClickAt((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2, AShift);
end;

function TDBGridEventProbe.TitlePoint(ACol: Integer): TPoint;
var
  r: TRect;
begin
  r := CellRect(ACol, 0);
  Result := Point((r.Left + r.Right) div 2, HeaderHeightPx div 2);
end;

function TDBGridEventProbe.DividerPoint(ACol: Integer): TPoint;
begin
  Result := Point(ColumnResizeEdgeX(ACol), HeaderHeightPx div 2);
end;

procedure TDBGridEventProbe.Press(const APt: TPoint);
begin
  MouseDown(mbLeft, [], APt.X, APt.Y);
end;

procedure TDBGridEventProbe.DragTo(const APt: TPoint);
begin
  MouseMove([ssLeft], APt.X, APt.Y);
end;

procedure TDBGridEventProbe.Release(const APt: TPoint);
begin
  MouseUp(mbLeft, [], APt.X, APt.Y);
end;

procedure TDBGridEventProbe.Hover(ACol, ARow: Integer);
var
  r: TRect;
begin
  r := CellRect(ACol, ARow);
  MouseMove([], (r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
end;

procedure TDBGridEventProbe.PaintNow;
begin
  Paint;
end;

{ ================================================================ TDBGridEventsTest ===== }

procedure TDBGridEventsTest.SetUp;
begin
  NeedDBWidgetSet;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 640, 500);
  FRows := NewRowsFixture(nil);
  FLog := TStringList.Create;
  FGrid := TDBGridEventProbe.Create(FForm);
  FGrid.Font.PixelsPerInch := 96;
  FGrid.Parent := FForm;
  FGrid.SetBounds(0, 0, 600, 260);
  FGrid.DataSource := FRows.Src;
end;

procedure TDBGridEventsTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FRows);
  FreeAndNil(FLog);
  FGrid := nil;
  FEditor := nil;
end;

function TDBGridEventsTest.DS: TDataSet;
begin
  Result := FGrid.DataLink.DataSet;
end;

function TDBGridEventsTest.ID: Integer;
begin
  Result := DS.FieldByName('ID').AsInteger;
end;

function TDBGridEventsTest.ColOf(const AFieldName: string): Integer;
var
  i: Integer;
begin
  for i := 0 to FGrid.Columns.Count - 1 do
    if SameText(FGrid.Columns[i].FieldName, AFieldName) then Exit(i);
  Fail('no column for ' + AFieldName);
  Result := -1;
end;

function TDBGridEventsTest.Logged: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FLog.Count - 1 do
  begin
    if i > 0 then Result := Result + ',';
    Result := Result + FLog[i];
  end;
end;

{ The IDs SelectedRows marks, ascending, comma separated; the table is put back. }
function TDBGridEventsTest.SelectedIDs: string;
var
  bm: TBookmark;
  ids: TStringList;
  i: Integer;
begin
  ids := TStringList.Create;
  bm := FRows.DS.GetBookmark;
  try
    for i := 0 to FGrid.SelectedRows.Count - 1 do
    begin
      FRows.DS.GotoBookmark(FGrid.SelectedRows[i]);
      ids.Add(Format('%.3d', [ID]));
    end;
    FRows.DS.GotoBookmark(bm);
    ids.Sort;
    for i := 0 to ids.Count - 1 do ids[i] := IntToStr(StrToInt(ids[i]));
    Result := ids.CommaText;
  finally
    FRows.DS.FreeBookmark(bm);
    ids.Free;
  end;
end;

{ Row ARow's indicator cell against row AEmptyRow's (which shows no mark): the pixels that
  differ, split into the two halves of the band, and those that lean towards the insert
  colour more than towards the indicator ink. }
function TDBGridEventsTest.RowInk(B: TBGRABitmap; ARow, AEmptyRow: Integer): TInk;
var
  i0, i1, x, y, h: Integer;
  r, e: TRect;
  p, q, ink, acc: TBGRAPixel;
  centre2: Integer;
begin
  Result := Default(TInk);
  FGrid.IndicatorSlot(i0, i1);
  AssertTrue('an indicator band', i1 > i0);
  r := FGrid.CellRect(0, ARow);
  e := FGrid.CellRect(0, AEmptyRow);
  h := Min(r.Bottom - r.Top, e.Bottom - e.Top);
  ink := FGrid.IndicatorInk;
  acc := FGrid.InsertInk;
  centre2 := i0 + i1 - 1;   // twice the band's centre
  for y := 0 to h - 1 do
    for x := i0 to i1 - 1 do
    begin
      p := B.GetPixel(x, r.Top + y);
      q := B.GetPixel(x, e.Top + y);
      if Dist(p, q) <= CInk then Continue;
      Inc(Result.Count);
      if 2 * x < centre2 then Inc(Result.Left)
      else if 2 * x > centre2 then Inc(Result.Right);
      if Toward(p, q, acc) > Toward(p, q, ink) then Inc(Result.Accent);
    end;
end;

procedure TDBGridEventsTest.Multiselect;
begin
  FGrid.Options := FGrid.Options + [dgMultiselect];
end;

{ ------------------------------------------------------------------- handlers ------ }

procedure TDBGridEventsTest.LogCellClick(Column: TTyDBGridColumn);
begin
  FLog.Add(Format('click %s on %d', [Column.FieldName, ID]));
end;

procedure TDBGridEventsTest.LogTitleClick(Column: TTyDBGridColumn);
begin
  FLog.Add('title ' + Column.FieldName);
end;

procedure TDBGridEventsTest.LogColEnter(Sender: TObject);
begin
  FLog.Add('enter ' + IntToStr(FGrid.Col));
end;

procedure TDBGridEventsTest.LogColExit(Sender: TObject);
begin
  FLog.Add('exit ' + IntToStr(FGrid.Col));
end;

procedure TDBGridEventsTest.LogColumnMoved(Sender: TObject; FromIndex, ToIndex: Integer);
begin
  FLog.Add(Format('moved %d %d', [FromIndex, ToIndex]));
end;

procedure TDBGridEventsTest.LogColumnSized(Sender: TObject);
begin
  FLog.Add('sized');
end;

procedure TDBGridEventsTest.LogDrawCell(Sender: TObject; const Rect: TRect;
  DataCol: Integer; Column: TTyDBGridColumn; State: TGridDrawState; APainter: TTyPainter;
  var AHandled: Boolean);
var
  focus: string;
begin
  AssertNotNull('a painter', APainter);
  AssertSame('the column of DataCol', FGrid.Columns[DataCol], Column);
  if gdFocused in State then focus := ' focused' else focus := '';
  if Column.FieldName = 'Name' then
    FLog.Add(Format('%d=%s', [Rect.Top, Column.Field.AsString]))
  else if focus <> '' then
    FLog.Add(Format('%s%s', [Column.FieldName, focus]));
end;

procedure TDBGridEventsTest.TakeNameCell(Sender: TObject; const Rect: TRect;
  DataCol: Integer; Column: TTyDBGridColumn; State: TGridDrawState; APainter: TTyPainter;
  var AHandled: Boolean);
begin
  AHandled := Column.FieldName = 'Name';
end;

procedure TDBGridEventsTest.PaintTargetCell(Sender: TObject; const Rect: TRect;
  DataCol: Integer; Column: TTyDBGridColumn; State: TGridDrawState; APainter: TTyPainter;
  var AHandled: Boolean);
var
  r: TRect;
begin
  if (DataCol <> FTargetCol)
    or (Column.Field.DataSet.FieldByName('ID').AsInteger - 1 <> FTargetRow) then Exit;
  FSeen := Rect;
  Inc(FSeenCalls);
  if FFill then
  begin
    r := Rect;
    InflateRect(r, FOverdraw, FOverdraw);
    APainter.Bitmap.FillRect(APainter.Dev(r), HostInk, dmSet);
  end;
  if FRaise then raise Exception.Create('the host failed');
end;

procedure TDBGridEventsTest.ScrollTo(ADX: Integer);
begin
  { Narrow enough that the columns do not fit, so that there is something to scroll. }
  FGrid.SetBounds(0, 0, 240, 260);
  TGridAcc(FGrid).ScrollX := ADX;
  AssertEquals('precondition: the grid scrolled', ADX, TGridAcc(FGrid).ScrollX);
end;

function TDBGridEventsTest.RectHandedAt(ADX: Integer): TRect;
var
  b: TBGRABitmap;
begin
  ScrollTo(ADX);
  FGrid.OnDrawColumnCell := @PaintTargetCell;
  FFill := False;
  FSeenCalls := 0;
  b := FGrid.Snapshot;
  b.Free;
  AssertTrue('precondition: the host was asked about the target cell', FSeenCalls > 0);
  Result := FSeen;
end;

procedure TDBGridEventsTest.CountInk(B: TBGRABitmap; const AVisible: TRect;
  out AIn, AOut: Integer);
var
  x, y: Integer;
  p: TBGRAPixel;
begin
  AIn := 0;
  AOut := 0;
  for y := 0 to B.Height - 1 do
    for x := 0 to B.Width - 1 do
    begin
      p := B.GetPixel(x, y);
      if (p.red = 200) and (p.green = 20) and (p.blue = 20) then
        if PtInRect(AVisible, Point(x, y)) then Inc(AIn) else Inc(AOut);
    end;
end;

procedure TDBGridEventsTest.LogDrawTitle(Sender: TObject; const Rect: TRect;
  DataCol: Integer; Column: TTyDBGridColumn; State: TGridDrawState; APainter: TTyPainter);
begin
  AssertTrue('a title is fixed', gdFixed in State);
  AssertNotNull('a painter', APainter);
  FLog.Add(Format('%s %d %d', [Column.FieldName, Rect.Left, Rect.Top]));
end;

procedure TDBGridEventsTest.PaintRowThreeRed(Sender: TObject; DataCol: Integer;
  Column: TTyDBGridColumn; AState: TGridDrawState; var AStyle: TTyGridCellAppearance);
begin
  if (Column.FieldName = 'Name') and (Column.Field.DataSet.FieldByName('ID').AsInteger = 3) then
  begin
    AStyle.Background := Default(TTyFill);
    AStyle.Background.Kind := tfkSolid;
    AStyle.Background.Color := TyRGB(255, 0, 0);
  end;
end;

procedure TDBGridEventsTest.HintTheName(Sender: TObject; Column: TTyDBGridColumn;
  var AText: string);
begin
  Inc(FCount);
  AText := Column.FieldName + ': ' + Column.Field.AsString;
end;

procedure TDBGridEventsTest.PickTheEdit(Sender: TObject; Column: TTyDBGridColumn;
  var Editor: TWinControl);
begin
  FLog.Add('select ' + Column.FieldName);
  AssertNull('the grid''s own editor comes as nil', Editor);
  if Column.FieldName = 'Name' then Editor := FEditor;
end;

procedure TDBGridEventsTest.GrayEveryBox(Sender: TObject; Column: TTyDBGridColumn;
  var AState: TCheckBoxState);
begin
  FLog.Add(Format('%s %d', [Column.FieldName, Ord(AState)]));
  AState := cbGrayed;
end;

procedure TDBGridEventsTest.CountNotify(Sender: TObject);
begin
  Inc(FCount);
end;

procedure TDBGridEventsTest.CountCheck(Sender: TObject; ACol, ARow: Integer;
  AChecked: Boolean);
begin
  Inc(FCount);
end;

procedure TDBGridEventsTest.CountWheel(Sender: TObject; Shift: TShiftState;
  WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
begin
  Inc(FCount);
end;

{ ------------------------------------------------------------- the indicator ------ }

{ M: the mark not following dsEdit / dsInsert. }
procedure TDBGridEventsTest.TestIndicatorFollowsTheDataSetState;
var
  b: TBGRABitmap;
  k, none: TInk;
begin
  DS.MoveBy(2);                        // the current row is 2; row 5 shows nothing
  b := FGrid.Snapshot;
  try
    none := RowInk(b, 4, 5);
    AssertEquals('no mark on a row that is not current', 0, none.Count);
    k := RowInk(b, 2, 5);
  finally
    b.Free;
  end;
  AssertTrue('browsing: a mark', k.Count > 0);
  AssertTrue(Format('browsing: a triangle, its base on the left (%d / %d)', [k.Left, k.Right]),
    k.Left > (k.Right * 3) div 2);
  AssertEquals('browsing: in the indicator ink', 0, k.Accent);

  DS.Edit;
  b := FGrid.Snapshot;
  try
    k := RowInk(b, 2, 5);
  finally
    b.Free;
  end;
  AssertTrue('editing: a mark', k.Count > 0);
  AssertTrue(Format('editing: a bar, as much ink on either side (%d / %d)', [k.Left, k.Right]),
    Abs(k.Left - k.Right) <= (k.Left + k.Right) div 5);
  AssertEquals('editing: in the indicator ink', 0, k.Accent);
  DS.Cancel;

  DS.Insert;
  b := FGrid.Snapshot;
  try
    k := RowInk(b, FGrid.Row, 5);
  finally
    b.Free;
  end;
  AssertTrue('inserting: a mark', k.Count > 0);
  AssertTrue(Format('inserting: a bar (%d / %d)', [k.Left, k.Right]),
    Abs(k.Left - k.Right) <= (k.Left + k.Right) div 5);
  AssertTrue(Format('inserting: in the insert colour (%d of %d)', [k.Accent, k.Count]),
    k.Accent * 2 > k.Count);
  DS.Cancel;
end;

{ M: no mirror. }
procedure TDBGridEventsTest.TestIndicatorMirrorsRightToLeft;
var
  b: TBGRABitmap;
  k: TInk;
  i0, i1: Integer;
begin
  DS.MoveBy(2);
  FForm.BiDiMode := bdRightToLeft;
  AssertTrue('the grid reads right to left', FGrid.IsRightToLeft);
  FGrid.IndicatorSlot(i0, i1);
  AssertTrue('the band on the right', i0 > FGrid.Width div 2);
  b := FGrid.Snapshot;
  try
    k := RowInk(b, 2, 5);
  finally
    b.Free;
  end;
  AssertTrue('a mark', k.Count > 0);
  AssertTrue(Format('the triangle turned round, its base on the right (%d / %d)',
    [k.Left, k.Right]), k.Right > (k.Left * 3) div 2);
end;

procedure TDBGridEventsTest.TestRowNumbersFollowTheRecordWindow;
var
  n, active: Integer;
begin
  AssertFalse('off by default', FGrid.ShowRowNumbers);
  AssertEquals('no number', 0, FGrid.PaintedNumber(0));
  FGrid.ShowRowNumbers := True;
  AssertEquals('first record', 1, FGrid.PaintedNumber(0));
  DS.MoveBy(29);
  n := DS.RecNo;
  active := FGrid.DataLink.ActiveRecord;
  AssertTrue('past the first window', n > FGrid.RowCount);
  AssertEquals('current record', n, FGrid.PaintedNumber(active));
  AssertEquals('top of this window', n - active, FGrid.PaintedNumber(0));
  AssertEquals('no cursor movement', n, DS.RecNo);
  AssertEquals('same active buffer', active, FGrid.DataLink.ActiveRecord);
  DS.Last;
  AssertEquals('last record', CFixRowCount, FGrid.PaintedNumber(FGrid.Row));
  FRows.DS.IndexFieldNames := 'Flag';
  DS.First;
  AssertTrue('the order changed', ID <> 1);
  AssertEquals('position in the new order', 1, FGrid.PaintedNumber(FGrid.Row));
end;

{ This dataset reports its internal cursor in GetRecNo. Growing the record
  window can leave that cursor at the end of a prefetch. }
function TCountingJSON.GetRecNo: Integer;
begin
  Inc(Reads);
  if UnknownPosition then Result := -1
  else Result := inherited GetRecNo;
end;

function NewCountingJSON(AOwner: TComponent): TCountingJSON;
var
  i: Integer;
begin
  Result := TCountingJSON.Create(AOwner);
  Result.FieldDefs.Add('ID', ftInteger);
  Result.Rows := TJSONArray.Create;
  for i := 1 to 100 do
    Result.Rows.Add(TJSONObject.Create(['ID', i]));
  Result.Open;
end;

procedure TDBGridEventsTest.TestRowNumbersAfterPrefetch;
var
  table: TCountingJSON;
begin
  table := NewCountingJSON(FRows);
  FRows.Src.DataSet := table;
  FGrid.ShowRowNumbers := True;
  FGrid.Height := 550;
  AssertTrue('larger record window', FGrid.DataLink.BufferCount > 10);
  AssertEquals('first row is still current', 1, ID);
  AssertEquals('number the active buffer after prefetch', 1, FGrid.PaintedNumber(0));
  table.UnknownPosition := True;
  AssertEquals('unknown RecNo', 0, FGrid.PaintedNumber(0));
end;

procedure TDBGridEventsTest.TestRowNumbersReadPositionOncePerFrame;
var
  table: TCountingJSON;
  bands: Integer;
begin
  table := NewCountingJSON(FRows);
  FRows.Src.DataSet := table;
  FGrid.ShowRowNumbers := True;
  FGrid.Snapshot.Free;
  bands := TGridAcc(FGrid).CellPaintBands;
  FGrid.InvalidateRow(1);
  FGrid.InvalidateRow(5);
  table.Reads := 0;
  FGrid.Snapshot.Free;
  AssertEquals('two separate repaints', bands + 2, TGridAcc(FGrid).CellPaintBands);
  AssertTrue('at most one RecNo for both bands', table.Reads <= 1);
end;

procedure TDBGridEventsTest.TestUnavailableRecordNumbersStayBlank;
var
  other: TNonSeqDataSet;
begin
  FGrid.ShowRowNumbers := True;
  DS.Edit;
  AssertEquals('editing an existing record', 1, FGrid.PaintedNumber(FGrid.Row));
  DS.Cancel;
  DS.Append;
  AssertEquals('no position before post', 0, FGrid.PaintedNumber(FGrid.Row));
  DS.Cancel;
  FRows.DS.Filtered := True;
  AssertEquals('filtered positions can have gaps', 0, FGrid.PaintedNumber(0));
  FRows.DS.Filtered := False;
  other := TNonSeqDataSet.Create(nil);
  try
    FillRowsTable(other);
    FRows.Src.DataSet := other;
    AssertEquals('unsequenced dataset', 0, FGrid.PaintedNumber(0));
  finally
    FRows.Src.DataSet := FRows.DS;
    other.Free;
  end;
  DS.First;
  AssertEquals('numbers return on rebind', 1, FGrid.PaintedNumber(0));
  FGrid.Options := FGrid.Options - [dgIndicator];
  AssertEquals('no indicator', 0, FGrid.PaintedNumber(0));
end;

procedure TDBGridEventsTest.TestRowNumbersShareTheBandWithStatusMarks;
var
  b: TBGRABitmap;
  mode: TBiDiMode;
  i0, i1, x, y, markLeft, markRight, marks, numbers: Integer;
  r, e: TRect;
begin
  FGrid.AutoFillColumns := True;
  FGrid.ShowRowNumbers := True;
  for mode in [bdLeftToRight, bdRightToLeft] do
  begin
    FForm.BiDiMode := mode;
    FGrid.IndicatorSlot(i0, i1);
    AssertTrue('extra room for digits', i1 - i0 > TyDBGridIndicatorWidth);
    AssertEquals('auto-fill leaves room for numbers',
      FGrid.ClientWidth - FGrid.VScrollBar.Width - (i1 - i0), FGrid.Columns.TotalWidth);
    if mode = bdLeftToRight then markLeft := i0
    else markLeft := i1 - TyDBGridIndicatorWidth;
    markRight := markLeft + TyDBGridIndicatorWidth;
    b := FGrid.Snapshot;
    try
      { Compare the current record with the next. Both the status mark and the
        number should differ, each in its own part of the indicator band. }
      r := FGrid.CellRect(0, 0);
      e := FGrid.CellRect(0, 1);
      marks := 0;
      numbers := 0;
      for y := 0 to r.Bottom - r.Top - 1 do
        for x := i0 to i1 - 1 do
          if Dist(b.GetPixel(x, r.Top + y), b.GetPixel(x, e.Top + y)) > CInk then
            if (x >= markLeft) and (x < markRight) then Inc(marks) else Inc(numbers);
      AssertTrue('mark on the outer edge', marks > 0);
      AssertTrue('number beside the mark', numbers > 0);
    finally
      b.Free;
    end;
  end;
  FGrid.ShowRowNumbers := False;
  FGrid.IndicatorSlot(i0, i1);
  AssertEquals('original band restored', TyDBGridIndicatorWidth, i1 - i0);
  AssertFalse('no spurious horizontal bar', FGrid.HScrollBar.Visible);
end;

function TFetchingJSON.GetRecordCount: Integer;
begin
  Result := inherited GetRecordCount;
  if (Fetched > 0) and (Fetched < Result) then Result := Fetched;
end;

function NewFetchingJSON(AOwner: TComponent): TFetchingJSON;
var
  i: Integer;
begin
  Result := TFetchingJSON.Create(AOwner);
  Result.FieldDefs.Add('ID', ftInteger);
  Result.Rows := TJSONArray.Create;
  for i := 1 to 120 do
    Result.Rows.Add(TJSONObject.Create(['ID', i]));
  Result.Fetched := 9;
  Result.Open;
end;

{ #329: turning the numbers off set the indicator to 12, whatever width the grid had, and so
  did a dataset that has no numbers to show. M: either branch sets TyDBGridIndicatorWidth. }
procedure TDBGridEventsTest.TestRowNumbersOffRestoreTheIndicatorWidth;
begin
  FGrid.IndicatorWidth := 20;
  FGrid.ShowRowNumbers := True;
  AssertTrue('the numbers widen it', FGrid.IndicatorWidth > 20);
  FRows.DS.Filtered := True;
  AssertEquals('filtered, no numbers: the width it had', 20, FGrid.IndicatorWidth);
  FRows.DS.Filtered := False;
  AssertTrue('numbers again', FGrid.IndicatorWidth > 20);
  FGrid.ShowRowNumbers := False;
  AssertEquals('off: the width it had', 20, FGrid.IndicatorWidth);
end;

{ #329: the width followed the digits only because every paint measured them again. Such a
  dataset tells the grid it has read more records only by scrolling: the scroll measures, a
  paint does not. M: UpdateBufferCount does not measure (the scroll); Paint measures. }
procedure TDBGridEventsTest.TestRowNumberWidthFollowsTheRecordsFetchedNotThePaint;
var
  table: TFetchingJSON;
  oneDigit: Integer;
begin
  table := NewFetchingJSON(FRows);
  FRows.Src.DataSet := table;
  FGrid.ShowRowNumbers := True;
  FGrid.HandleNeeded;   { the window the paint draws on, made before the records arrive }
  oneDigit := FGrid.IndicatorWidth;
  table.Fetched := 120;
  FGrid.PaintNow;
  AssertEquals('a paint measures nothing', oneDigit, FGrid.IndicatorWidth);
  table.Next;
  AssertTrue('three digits after the scroll that read them', FGrid.IndicatorWidth > oneDigit);
end;

{ #329: a larger font is measured when it is set, not at the next paint.
  M: StyleLayoutChanged does not measure. }
procedure TDBGridEventsTest.TestRowNumberWidthFollowsTheFont;
var
  w: Integer;
begin
  FGrid.ShowRowNumbers := True;
  w := FGrid.IndicatorWidth;
  FGrid.Font.Size := 24;
  AssertTrue('larger digits, a wider band', FGrid.IndicatorWidth > w);
end;

{ ---------------------------------------------------------------- multiselect ------ }

procedure TDBGridEventsTest.TestPlainClickSelectsTheRecordAlone;
begin
  Multiselect;
  AssertEquals('nothing selected yet', 0, FGrid.SelectedRows.Count);
  FGrid.ClickCellWith(ColOf('Name'), 2, []);
  AssertEquals('the clicked record', '3', SelectedIDs);
  AssertTrue('it is the current one', FGrid.SelectedRows.CurrentRowSelected);
  FGrid.ClickCellWith(ColOf('Name'), 4, []);
  AssertEquals('a plain click: that one alone', '5', SelectedIDs);
  FGrid.Options := FGrid.Options - [dgMultiselect];
  AssertEquals('dgMultiselect off: nothing', 0, FGrid.SelectedRows.Count);
  FGrid.ClickCellWith(ColOf('Name'), 2, []);
  AssertEquals('nor by a click', 0, FGrid.SelectedRows.Count);
end;

{ M: Ctrl+click not toggling. }
procedure TDBGridEventsTest.TestCtrlClickToggles;
begin
  Multiselect;
  FGrid.ClickCellWith(ColOf('Name'), 1, []);
  FGrid.ClickCellWith(ColOf('Name'), 3, [ssCtrl]);
  AssertEquals('Ctrl+click adds', '2,4', SelectedIDs);
  AssertEquals('and moves there', 4, ID);
  FGrid.ClickCellWith(ColOf('Name'), 5, [ssCtrl]);
  AssertEquals('another', '2,4,6', SelectedIDs);
  FGrid.ClickCellWith(ColOf('Name'), 3, [ssCtrl]);
  AssertEquals('Ctrl+click on a selected one drops it', '2,6', SelectedIDs);
  AssertFalse('it is not selected', FGrid.SelectedRows.CurrentRowSelected);
  FGrid.PressKey(VK_MULTIPLY, [ssCtrl]);
  AssertEquals('Ctrl+* toggles it back', '2,4,6', SelectedIDs);
end;

{ M: Shift extension skipping a row; shrinking not dropping the row left. }
procedure TDBGridEventsTest.TestShiftArrowsExtendAndShrinkTheRun;
begin
  Multiselect;
  FGrid.ClickCellWith(ColOf('Name'), 2, []);
  FGrid.PressKey(VK_DOWN, [ssShift]);
  AssertEquals('Shift+Down: the next record too', '3,4', SelectedIDs);
  FGrid.PressKey(VK_DOWN, [ssShift]);
  AssertEquals('and the next', '3,4,5', SelectedIDs);
  AssertEquals('on the last of them', 5, ID);
  FGrid.PressKey(VK_UP, [ssShift]);
  AssertEquals('Shift+Up shrinks the run', '3,4', SelectedIDs);
  FGrid.PressKey(VK_UP, [ssShift]);
  FGrid.PressKey(VK_UP, [ssShift]);
  AssertEquals('past its start it grows upwards', '2,3', SelectedIDs);
  FGrid.PressKey(VK_DOWN);
  AssertEquals('a plain arrow: the record moved to alone', '3', SelectedIDs);
  FGrid.PressKey(VK_NEXT);
  AssertEquals('a page too', IntToStr(ID), SelectedIDs);
end;

procedure TDBGridEventsTest.TestPersistentMultiSelectKeepsTheSelection;
begin
  FGrid.Options := FGrid.Options + [dgMultiselect, dgPersistentMultiSelect];
  FGrid.ClickCellWith(ColOf('Name'), 1, [ssCtrl]);
  FGrid.ClickCellWith(ColOf('Name'), 3, [ssCtrl]);
  AssertEquals('Ctrl+clicks select', '2,4', SelectedIDs);
  FGrid.ClickCellWith(ColOf('Name'), 5, []);
  AssertEquals('a plain click keeps them', '2,4', SelectedIDs);
  FGrid.PressKey(VK_DOWN, [ssShift]);
  FGrid.PressKey(VK_DOWN);
  AssertEquals('the arrows keep them and add nothing', '2,4', SelectedIDs);
end;

procedure TDBGridEventsTest.TestSelectedRowsDeleteAndIndexOf;
var
  bm: TBookmark;
begin
  Multiselect;
  FGrid.ClickCellWith(ColOf('Name'), 1, []);
  FGrid.ClickCellWith(ColOf('Name'), 3, [ssCtrl]);
  FGrid.ClickCellWith(ColOf('Name'), 5, [ssCtrl]);
  bm := DS.GetBookmark;                  // record 6, selected last
  try
    AssertTrue('IndexOf finds it', FGrid.SelectedRows.IndexOf(bm) >= 0);
    DS.First;
    DS.FreeBookmark(bm);
    bm := DS.GetBookmark;                // record 1, not selected
    AssertEquals('IndexOf: not there', -1, FGrid.SelectedRows.IndexOf(bm));
  finally
    DS.FreeBookmark(bm);
  end;
  FGrid.SelectedRows.Delete;
  AssertEquals('three records deleted', CFixRowCount - 3, FRows.DS.RecordCount);
  AssertEquals('the list emptied', 0, FGrid.SelectedRows.Count);
  AssertFalse('2 gone', FRows.DS.Locate('ID', 2, []));
  AssertFalse('4 gone', FRows.DS.Locate('ID', 4, []));
  AssertFalse('6 gone', FRows.DS.Locate('ID', 6, []));
  AssertTrue('3 stays', FRows.DS.Locate('ID', 3, []));
end;

procedure TDBGridEventsTest.TestSelectedRowsRefreshDropsStaleBookmarks;
var
  stale: TStaleDataSet;
  src: TDataSource;
begin
  stale := TStaleDataSet.Create(nil);
  src := TDataSource.Create(nil);
  try
    FillRowsTable(stale);
    src.DataSet := stale;
    FGrid.DataSource := src;
    Multiselect;
    FGrid.ClickCellWith(ColOf('Name'), 1, []);
    FGrid.ClickCellWith(ColOf('Name'), 3, [ssCtrl]);
    AssertEquals('two selected', 2, FGrid.SelectedRows.Count);
    AssertFalse('nothing stale: nothing dropped', FGrid.SelectedRows.Refresh);
    stale.Stale := stale.GetBookmark;    // record 4 is "gone"
    AssertTrue('Refresh drops it', FGrid.SelectedRows.Refresh);
    AssertEquals('one left', 1, FGrid.SelectedRows.Count);
    stale.First;
    stale.Next;
    AssertTrue('the other one', FGrid.SelectedRows.CurrentRowSelected);
  finally
    FGrid.DataSource := nil;
    src.Free;
    stale.Free;
  end;
end;

procedure TDBGridEventsTest.TestSelectedRowsAreDrawnSelectedWithADot;
var
  b: TBGRABitmap;
  k: TInk;
  r: TRect;
  sel: TBGRAPixel;
begin
  Multiselect;
  FGrid.ClickCellWith(ColOf('Name'), 1, []);
  FGrid.ClickCellWith(ColOf('Name'), 3, [ssCtrl]);
  FGrid.ClickCellWith(ColOf('Name'), 5, []);        // only 6 now
  FGrid.ClickCellWith(ColOf('Name'), 1, [ssCtrl]);  // 2 and 6, on 2
  AssertEquals('two selected', '2,6', SelectedIDs);
  b := FGrid.Snapshot;
  try
    k := RowInk(b, 5, 3);
    AssertTrue('a selected row that is not current: a mark', k.Count > 0);
    AssertTrue(Format('a dot, round (%d / %d)', [k.Left, k.Right]),
      Abs(k.Left - k.Right) <= (k.Left + k.Right) div 4 + 1);
    AssertEquals('an unselected row: none', 0, RowInk(b, 4, 3).Count);
    sel := FGrid.SelectedBackground;
    r := FGrid.CellRect(ColOf('Name'), 5);
    AssertTrue('the selected row''s cell has the selected background',
      Dist(b.GetPixel(r.Right - 4, r.Top + 3), sel) < 40);
    r := FGrid.CellRect(ColOf('Name'), 4);
    AssertTrue('an unselected row''s has not',
      Dist(b.GetPixel(r.Right - 4, r.Top + 3), sel) >= 40);
  finally
    b.Free;
  end;
end;

{ #752. The rows of dgMultiselect are filled with the selection colour as cells in the selected
  state, not by the base grid's selection: the box has to know both. On the row of the cursor,
  the cursor being elsewhere in it, and on one it has left. M: only the base grid's asked. }
procedure TDBGridEventsTest.TestACheckedBoxCanBeSeenInASelectedRow;
var
  b: TBGRABitmap;
  box: TRect;
  edge, plain, ground: TBGRAPixel;
  row, y: Integer;
begin
  Multiselect;
  FGrid.Columns[ColOf('Flag')].EditorKind := gekCheckBox;
  FGrid.ClickCellWith(ColOf('Name'), 2, []);
  FGrid.ClickCellWith(ColOf('Name'), 4, [ssCtrl]);
  AssertEquals('setup: two records, both with the flag', '3,5', SelectedIDs);
  FGrid.Hover(ColOf('Name'), 1);
  b := FGrid.Snapshot;
  try
    box := FGrid.CheckBoxRect(ColOf('Flag'), 0);
    y := (box.Top + box.Bottom) div 2;
    plain := b.GetPixel(box.Left, y);
    for row in [2, 4] do
    begin
      box := FGrid.CheckBoxRect(ColOf('Flag'), row);
      y := (box.Top + box.Bottom) div 2;
      ground := b.GetPixel(box.Left - 3, y);
      AssertTrue(Format('row %d: setup: it is on the selection colour', [row]),
        Dist(ground, FGrid.SelectedBackground) < 30);
      edge := b.GetPixel(box.Left, y);
      AssertTrue(Format('row %d: its edge stands out from the row (%d)', [row, Dist(edge, ground)]),
        Dist(edge, ground) > 200);
      AssertTrue(Format('row %d: setup: an unselected one has another', [row]), Dist(edge, plain) > 200);
    end;
  finally
    b.Free;
  end;
  { a colour of the column's own lies over the selected look: there it is a box as in any row }
  FGrid.Columns[ColOf('Flag')].Color := TyRGB(255, 240, 180);
  b := FGrid.Snapshot;
  try
    box := FGrid.CheckBoxRect(ColOf('Flag'), 2);
    y := (box.Top + box.Bottom) div 2;
    AssertTrue('setup: the column''s colour', Dist(b.GetPixel(box.Left - 3, y), BGRA(255, 240, 180)) < 10);
    AssertEquals('the edge of an unselected one', 0, Dist(b.GetPixel(box.Left, y), plain));
  finally
    b.Free;
  end;
end;

{ #742. The rule is TyGrid's, which the data grid's own key takes after. }
procedure TDBGridEventsTest.TestADisabledDataGridIsFaded;
var
  a, b: TBGRABitmap;
  r: TRect;
  p, q: TBGRAPixel;
begin
  Multiselect;
  FGrid.ClickCellWith(ColOf('Name'), 2, []);
  FGrid.ClickCellWith(ColOf('Name'), 4, [ssCtrl]);
  a := FGrid.Snapshot;
  FGrid.Enabled := False;
  b := FGrid.Snapshot;
  try
    r := FGrid.CellRect(ColOf('Amount'), 2);
    p := a.GetPixel(r.Left + 4, r.Top + 3);
    AssertTrue('setup: a selected row', Dist(p, FGrid.SelectedBackground) < 30);
    q := b.GetPixel(r.Left + 4, r.Top + 3);
    AssertTrue(Format('it is not the full accent any more, %d %d %d', [q.red, q.green, q.blue]),
      Dist(p, q) > 100);
  finally
    a.Free;
    b.Free;
  end;
end;

procedure TDBGridEventsTest.TestClosingEmptiesTheSelection;
begin
  Multiselect;
  FGrid.ClickCellWith(ColOf('Name'), 1, []);
  FGrid.ClickCellWith(ColOf('Name'), 2, [ssCtrl]);
  AssertEquals('two', 2, FGrid.SelectedRows.Count);
  FRows.DS.Close;
  AssertEquals('closed: none', 0, FGrid.SelectedRows.Count);
end;

{ The DBGrid example creates its dataset after the grid. The form marks both as
  destroying before the dataset closes. Check at close, before the dataset is freed. }
procedure TDBGridEventsTest.TestClosingDuringOwnerDestructionReleasesSelection;
begin
  Multiselect;
  FGrid.ClickCellWith(ColOf('Name'), 1, []);
  FGrid.ClickCellWith(ColOf('Name'), 2, [ssCtrl]);
  AssertEquals('two selected', 2, FGrid.SelectedRows.Count);
  FForm.Destroying;
  FRows.DS.Close;
  AssertEquals('release the bookmarks before the dataset is freed', 0, FGrid.SelectedRows.Count);
end;

{ ---------------------------------------------------------- titles and headers ----- }

{ M: OnTitleClick not fired; the string grid's client sort back on a title click. }
procedure TDBGridEventsTest.TestTitleClickFiresAndDoesNotSort;
var
  sortCol: Integer;
  pt: TPoint;
begin
  FGrid.OnTitleClick := @LogTitleClick;
  sortCol := FGrid.SortColumn;
  pt := FGrid.TitlePoint(ColOf('Name'));
  FGrid.Press(pt);
  AssertEquals('not on the press', 0, FLog.Count);
  FGrid.Release(pt);
  AssertEquals('the click', 'title Name', Logged);
  AssertEquals('no sort in the grid', sortCol, FGrid.SortColumn);
  AssertEquals('the records where they were', FixRowName(1),
    FGrid.Cell(ColOf('Name'), 0));
  FLog.Clear;
  FGrid.Press(FGrid.TitlePoint(ColOf('Name')));
  FGrid.Release(FGrid.TitlePoint(ColOf('Amount')));
  AssertEquals('released on another title: no click', 0, FLog.Count);
end;

procedure TDBGridEventsTest.TestDividerDragIsSizedNotATitleClick;
var
  pt: TPoint;
  w: Integer;
begin
  FGrid.OnTitleClick := @LogTitleClick;
  FGrid.OnColumnSized := @LogColumnSized;
  w := FGrid.Columns[ColOf('Name')].Width;
  pt := FGrid.DividerPoint(ColOf('Name'));
  FGrid.Press(pt);
  FGrid.DragTo(Point(pt.X + 20, pt.Y));
  AssertEquals('nothing while dragging', 0, FLog.Count);
  FGrid.Release(Point(pt.X + 20, pt.Y));
  AssertEquals('wider', w + 20, FGrid.Columns[ColOf('Name')].Width);
  AssertEquals('sized once, no title click', 'sized', Logged);
end;

procedure TDBGridEventsTest.TestColumnDragFiresColumnMoved;
var
  a, b: TPoint;
begin
  FGrid.OnColumnMoved := @LogColumnMoved;
  FGrid.OnTitleClick := @LogTitleClick;
  a := FGrid.TitlePoint(1);
  b := FGrid.TitlePoint(3);
  FGrid.Press(a);
  FGrid.DragTo(b);
  FGrid.Release(b);
  AssertEquals('moved from position 1 to 3, no title click', 'moved 1 3',
    Logged);
end;

{ ------------------------------------------------------------------------ D9 ------ }

procedure TDBGridEventsTest.TestCellClickOnTheClickedRecord;
begin
  FGrid.OnCellClick := @LogCellClick;
  FGrid.ClickCellWith(ColOf('Name'), 3, []);
  AssertEquals('once, the record moved there first', 'click Name on 4',
    Logged);
  FGrid.ClickCellWith(ColOf('Amount'), 3, []);
  AssertEquals('again on the same record', 2, FLog.Count);
  AssertEquals('click Amount on 4', FLog[1]);
end;

procedure TDBGridEventsTest.TestColExitThenColEnter;
begin
  FGrid.OnColEnter := @LogColEnter;
  FGrid.OnColExit := @LogColExit;
  FGrid.Col := 0;
  FLog.Clear;
  FGrid.PressKey(VK_RIGHT);
  AssertEquals('exit on the old column, then enter on the new', 'exit 0,enter 1',
    Logged);
  FLog.Clear;
  FGrid.PressKey(VK_DOWN);
  AssertEquals('another record, the same column: neither', 0, FLog.Count);
  FGrid.ClickCellWith(3, 4, []);
  AssertEquals('a click on another column of another record', 'exit 1,enter 3',
    Logged);
end;

procedure TDBGridEventsTest.TestDrawColumnCellSeesEachRowsRecord;
var
  b: TBGRABitmap;
  r, nameCol: Integer;
begin
  FGrid.OnDrawColumnCell := @LogDrawCell;
  nameCol := ColOf('Name');
  b := FGrid.Snapshot;
  b.Free;
  for r := 0 to FGrid.RowCount - 1 do
    AssertTrue('row ' + IntToStr(r) + ' drawn with its own record',
      FLog.IndexOf(Format('%d=%s', [FGrid.CellRect(nameCol, r).Top, FixRowName(r + 1)])) >= 0);
  AssertTrue('the current cell is focused', FLog.IndexOf('ID focused') >= 0);
  AssertEquals('the dataset is where it was', 1, ID);
end;

procedure TDBGridEventsTest.TestDrawColumnCellCanTakeTheText;

  function DarkIn(B: TBGRABitmap; const R: TRect): Integer;
  var
    x, y: Integer;
    p: TBGRAPixel;
  begin
    Result := 0;
    for y := R.Top + 2 to R.Bottom - 3 do
      for x := R.Left + 2 to R.Right - 3 do
      begin
        p := B.GetPixel(x, y);
        if p.red + p.green + p.blue < 300 then Inc(Result);
      end;
  end;

var
  b: TBGRABitmap;
  r: TRect;
  before, after: Integer;
begin
  r := FGrid.CellRect(ColOf('Name'), 2);
  b := FGrid.Snapshot;
  try
    before := DarkIn(b, r);
  finally
    b.Free;
  end;
  AssertTrue('the name is drawn', before > 0);
  FGrid.OnDrawColumnCell := @TakeNameCell;
  b := FGrid.Snapshot;
  try
    after := DarkIn(b, r);
  finally
    b.Free;
  end;
  AssertEquals('handled: no text of the grid''s', 0, after);
end;

procedure TDBGridEventsTest.TestDrawColumnCellIsHandedTheWholeOfACellPartlyOutOfView;
var
  whole, seen, vis, cell: TRect;
begin
  { Red while DoDrawCell hands the host CellVisibleRect instead of CellRect (#286). }
  FTargetCol := 0;
  FTargetRow := 2;
  whole := RectHandedAt(0);
  seen := RectHandedAt(30);
  cell := FGrid.CellRect(0, 2);
  vis := FGrid.CellVisibleRect(0, 2);
  AssertTrue('precondition: the cell is partly under the indicator band',
    (vis.Right - vis.Left) < (cell.Right - cell.Left));
  AssertEquals('the width the cell has wholly in view', whole.Right - whole.Left,
    seen.Right - seen.Left);
  AssertEquals('left', cell.Left, seen.Left);
  AssertEquals('right', cell.Right, seen.Right);
  AssertEquals('top', cell.Top, seen.Top);
  AssertEquals('bottom', cell.Bottom, seen.Bottom);
end;

procedure TDBGridEventsTest.TestDrawColumnCellInkStaysInTheVisiblePartOfTheCell;
var
  b: TBGRABitmap;
  vis: TRect;
  nIn, nOut: Integer;
begin
  { Red while DoDrawCell does not set the clip to the visible part of the cell (#286): the
    host fills the whole Rect and three pixels round it. }
  FTargetCol := 0;
  FTargetRow := 2;
  ScrollTo(30);
  FGrid.OnDrawColumnCell := @PaintTargetCell;
  FFill := True;
  FOverdraw := 3;
  b := FGrid.Snapshot;
  try
    vis := FGrid.CellVisibleRect(0, 2);
    AssertTrue('precondition: the cell is partly out of view',
      (vis.Right - vis.Left) < (FGrid.CellRect(0, 2).Right - FGrid.CellRect(0, 2).Left));
    CountInk(b, vis, nIn, nOut);
  finally
    b.Free;
  end;
  AssertTrue('the host drew in the part in view', nIn > 0);
  AssertEquals('pixels of the host''s ink outside the part of the cell in view', 0, nOut);
end;

procedure TDBGridEventsTest.TestDrawColumnCellDoesNotWidenAClipAlreadySet;
var
  b: TBGRABitmap;
  vis, half: TRect;
  nIn, nOut: Integer;
begin
  { Red while DoDrawCell sets the clip to the visible part instead of narrowing the one it
    finds (#286). }
  FTargetCol := 1;
  FTargetRow := 2;
  vis := FGrid.CellVisibleRect(1, 2);
  half := Rect(vis.Left, vis.Top, (vis.Left + vis.Right) div 2, vis.Bottom);
  FGrid.NarrowOn := True;
  FGrid.NarrowCol := 1;
  FGrid.NarrowRow := 2;
  FGrid.Narrow := half;
  FGrid.OnDrawColumnCell := @PaintTargetCell;
  FFill := True;
  FOverdraw := 0;
  b := FGrid.Snapshot;
  try
    CountInk(b, half, nIn, nOut);
  finally
    b.Free;
  end;
  AssertTrue('the host drew in the half that is being painted', nIn > 0);
  AssertEquals('pixels of the host''s ink outside that half', 0, nOut);
end;

procedure TDBGridEventsTest.TestDrawColumnCellPutsTheClipBackAlsoWhenTheHostRaises;
var
  b: TBGRABitmap;
begin
  { Red while DoDrawCell leaves its narrowed clip on the painter, or restores it only when
    the host returns (#286). }
  FTargetCol := 1;
  FTargetRow := 2;
  FGrid.OnDrawColumnCell := @PaintTargetCell;
  FFill := True;
  b := FGrid.Snapshot;
  b.Free;
  AssertTrue('precondition: cells were asked', FGrid.Calls > 0);
  AssertEquals('calls that came back with another clip', 0, FGrid.ClipChanged);
  FRaise := True;
  FGrid.Calls := 0;
  try
    b := FGrid.Snapshot;
    b.Free;
  except
    on E: Exception do ;
  end;
  AssertTrue('precondition: the host was asked, and raised', FSeenCalls > 0);
  AssertEquals('after a raise: calls that came back with another clip', 0,
    FGrid.ClipChanged);
end;

procedure TDBGridEventsTest.TestDrawColumnCellOfACellInViewIsHandedItsVisibleRect;
var
  seen: TRect;
begin
  { A guard: red if a cell wholly in view is handed anything but the rectangle it was
    handed before (#286), such as the clip's device rectangle. }
  FTargetCol := ColOf('Name');
  FTargetRow := 2;
  seen := RectHandedAt(0);
  AssertTrue('precondition: the cell is wholly in view',
    EqualRect(FGrid.CellRect(FTargetCol, 2), FGrid.CellVisibleRect(FTargetCol, 2)));
  AssertTrue('the visible rect', EqualRect(seen, FGrid.CellVisibleRect(FTargetCol, 2)));
end;

procedure TDBGridEventsTest.TestDrawColumnTitleForEachTitle;
var
  b: TBGRABitmap;
  i: Integer;
begin
  FGrid.OnDrawColumnTitle := @LogDrawTitle;
  b := FGrid.Snapshot;
  b.Free;
  for i := 0 to FGrid.Columns.Count - 1 do
    if FGrid.Columns[i].Visible and (FGrid.CellRect(i, 0).Left < FGrid.Width) then
      AssertTrue('the title of ' + FGrid.Columns[i].FieldName,
        FLog.IndexOf(Format('%s %d 0', [FGrid.Columns[i].FieldName,
          FGrid.CellRect(i, 0).Left])) >= 0);
end;

procedure TDBGridEventsTest.TestPrepareCanvasStylesTheCell;
var
  b: TBGRABitmap;
  r: TRect;
begin
  FGrid.OnPrepareCanvas := @PaintRowThreeRed;
  b := FGrid.Snapshot;
  try
    r := FGrid.CellRect(ColOf('Name'), 2);
    AssertTrue('record 3''s cell red',
      Dist(b.GetPixel(r.Right - 4, r.Top + 3), BGRA(255, 0, 0)) < 30);
    r := FGrid.CellRect(ColOf('Name'), 1);
    AssertTrue('record 2''s not',
      Dist(b.GetPixel(r.Right - 4, r.Top + 3), BGRA(255, 0, 0)) >= 30);
    r := FGrid.CellRect(ColOf('Amount'), 2);
    AssertTrue('nor another column',
      Dist(b.GetPixel(r.Left + 4, r.Top + 3), BGRA(255, 0, 0)) >= 30);
  finally
    b.Free;
  end;
end;

procedure TDBGridEventsTest.TestGetCellHintOnTheHoveredRecord;

  { the hint LCL shows on that cell, which it asks for (#738) }
  function Asked(ACol, ARow: Integer): string;
  var
    info: THintInfo;
    r: TRect;
  begin
    r := FGrid.CellRect(ACol, ARow);
    info := Default(THintInfo);
    info.HintControl := FGrid;
    info.CursorPos := Point((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
    info.CursorRect := FGrid.ClientRect;
    info.HintStr := FGrid.Hint;
    FGrid.Perform(CM_HINTSHOW, 0, LParam(PtrUInt(@info)));
    Result := info.HintStr;
  end;

begin
  FGrid.Options := FGrid.Options + [dgCellHints];   // LCL's switch for cell hints
  FGrid.Hint := 'mine';
  FGrid.Hover(ColOf('Name'), 2);
  AssertEquals('no handler: the grid''s hint is left alone', 'mine', FGrid.Hint);
  AssertFalse('and LCL is not made to ask', TControl(FGrid).ShowHint);
  FGrid.OnGetCellHint := @HintTheName;
  FGrid.Hover(ColOf('Amount'), 4);
  FGrid.Hover(ColOf('Name'), 3);
  AssertTrue('LCL asks', TControl(FGrid).ShowHint);
  AssertEquals('the hovered record''s value', 'Name: ' + FixRowName(4), Asked(ColOf('Name'), 3));
  { #738 changed what this pinned: the value stood in the grid's Hint, with ShowHint on }
  AssertEquals('the grid''s Hint is the application''s', 'mine', FGrid.Hint);
  AssertFalse('and its ShowHint', FGrid.ShowHint);
  AssertTrue('asked', FCount > 0);
  AssertEquals('the dataset stays put', 1, ID);
end;

procedure TDBGridEventsTest.TestSelectEditorPutsTheControlOnTheCell;
begin
  FEditor := TEdit.Create(FForm);
  FEditor.Parent := FForm;
  FEditor.Visible := False;
  FGrid.OnSelectEditor := @PickTheEdit;
  FGrid.Col := ColOf('Amount');
  FGrid.PressKey(VK_F2);
  AssertEquals('asked for Amount', 'select Amount', Logged);
  AssertFalse('not given: the grid''s own editor', FEditor.Visible);
  FGrid.EndEdit(False);
  FGrid.Col := ColOf('Name');
  FGrid.PressKey(VK_F2);
  AssertTrue('the control is the editor', FEditor.Visible);
  AssertSame('on the grid', TWinControl(FGrid), FEditor.Parent);
  AssertEquals('with the field''s text', FixRowName(1), FEditor.Text);
  FEditor.Text := 'Picked';
  FGrid.EndEdit(True);
  AssertEquals('read back into the field', 'Picked', DS.FieldByName('Name').AsString);
  AssertFalse('hidden again', FEditor.Visible);
end;

procedure TDBGridEventsTest.TestEditButtonClick;
var
  r: TRect;
  c: Integer;
begin
  c := ColOf('Name');
  FGrid.Columns[c].EditorKind := gekEllipsis;
  FGrid.OnEditButtonClick := @CountNotify;
  { #489: the button is the current cell's, as in LCL's and VCL's DB grids. }
  AssertTrue('not on a row the cursor is not on', IsRectEmpty(FGrid.EllipsisRect(c, 2)));
  FGrid.ClickCellWith(c, 2, []);
  AssertEquals('setup: the click went to the record', 3, ID);
  AssertEquals('and pressed no button', 0, FCount);
  r := FGrid.EllipsisRect(c, 2);
  AssertFalse('an ellipsis button', IsRectEmpty(r));
  FGrid.ClickAt((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
  AssertEquals('pressed once', 1, FCount);
  AssertEquals('on its record', 3, ID);
  FGrid.ClickCellWith(ColOf('Amount'), 2, []);
  AssertEquals('another cell: not', 1, FCount);
end;

procedure TDBGridEventsTest.TestUserCheckboxState;
var
  c: Integer;
begin
  c := ColOf('Flag');
  AssertTrue('record 1 flagged', FGrid.CellCheckState(c, 0) = cbChecked);
  FGrid.OnUserCheckboxState := @GrayEveryBox;
  AssertTrue('the handler''s state', FGrid.CellCheckState(c, 0) = cbGrayed);
  AssertTrue('every row', FGrid.CellCheckState(c, 1) = cbGrayed);
  AssertTrue('given the field''s state: checked', FLog.IndexOf('Flag 1') >= 0);
  AssertTrue('and unchecked', FLog.IndexOf('Flag 0') >= 0);
end;

{ ----------------------------------------------------------------- left over ------ }

{ M: Tab not wrapping. }
procedure TDBGridEventsTest.TestTabWrapsToTheNextRecord;
var
  n: Integer;
begin
  n := FGrid.RowCount;
  DS.MoveBy(n - 1);
  AssertEquals('on the window''s last row', n - 1, FGrid.Row);
  FGrid.Col := FGrid.LastVisibleCol;
  AssertEquals('Tab consumed', 0, FGrid.PressKey(VK_TAB));
  AssertEquals('the next record', n + 1, ID);
  AssertEquals('its first field', FGrid.FirstVisibleCol, FGrid.Col);
  AssertEquals('the window scrolled', n - 1, FGrid.Row);
  FGrid.Col := 1;
  FGrid.PressKey(VK_TAB);
  AssertEquals('inside the row: the next field', 2, FGrid.Col);
  AssertEquals('the same record', n + 1, ID);
end;

procedure TDBGridEventsTest.TestTabOnTheLastRecordAppends;
begin
  DS.Last;
  FGrid.Col := FGrid.LastVisibleCol;
  FGrid.PressKey(VK_TAB);
  AssertTrue('a new record', DS.State = dsInsert);
  AssertEquals('its first field', FGrid.FirstVisibleCol, FGrid.Col);
  DS.Cancel;
  FGrid.Options := FGrid.Options + [dgDisableInsert];
  DS.Last;
  FGrid.Col := FGrid.LastVisibleCol;
  FGrid.PressKey(VK_TAB);
  AssertTrue('dgDisableInsert: none', DS.State = dsBrowse);
  AssertEquals('still the last record', CFixRowCount, ID);
end;

procedure TDBGridEventsTest.TestShiftTabWrapsBack;
var
  first: Integer;
begin
  DS.Last;
  DS.MoveBy(-(FGrid.RowCount - 1));
  AssertEquals('on the window''s first row', 0, FGrid.Row);
  first := ID;
  AssertTrue('records above the window', first > 1);
  FGrid.Col := FGrid.FirstVisibleCol;
  AssertEquals('Shift+Tab consumed', 0, FGrid.PressKey(VK_TAB, [ssShift]));
  AssertEquals('the record before', first - 1, ID);
  AssertEquals('its last field', FGrid.LastVisibleCol, FGrid.Col);
  DS.First;
  FGrid.Col := FGrid.FirstVisibleCol;
  FGrid.PressKey(VK_TAB, [ssShift]);
  AssertEquals('on the first record it goes nowhere', 1, ID);
end;

{ #111: the last field is the last one on screen, not the one with the highest index. }
procedure TDBGridEventsTest.TestTabWrapsOffTheFieldsAtTheEndsOnScreen;
var
  n, last, first: Integer;
begin
  n := FGrid.RowCount;
  DS.MoveBy(n - 1);
  last := FGrid.LastVisibleCol;
  FGrid.Columns[last].Position := 0;        { the last field dragged to the front }
  AssertTrue('premise: another field ends the row on screen', FGrid.LastVisibleCol <> last);
  FGrid.Col := last;
  FGrid.PressKey(VK_TAB);
  AssertEquals('first on screen: Tab stays in the record', n, ID);
  FGrid.Col := FGrid.LastVisibleCol;
  FGrid.PressKey(VK_TAB);
  AssertEquals('off the last field on screen: the next record', n + 1, ID);

  DS.Last;
  DS.MoveBy(-(FGrid.RowCount - 1));
  first := ID;
  FGrid.Col := 0;                           { second on screen now }
  FGrid.PressKey(VK_TAB, [ssShift]);
  AssertEquals('Shift+Tab stays in the record', first, ID);
end;

{ M: OnCheckBoxChange after a refused Edit. }
procedure TDBGridEventsTest.TestRefusedEditFiresNoCheckBoxChange;
var
  c: Integer;
begin
  c := ColOf('Flag');
  FGrid.OnCheckBoxChange := @CountCheck;
  FRows.Src.AutoEdit := False;
  FGrid.Col := c;
  FGrid.PressKey(VK_SPACE);
  FGrid.ClickCheckBox(c, 0);
  AssertEquals('refused: no change reported', 0, FCount);
  AssertTrue('nothing changed', DS.FieldByName('Flag').AsBoolean);
  AssertTrue('still browsing', DS.State = dsBrowse);
  FRows.Src.AutoEdit := True;
  FGrid.PressKey(VK_SPACE);
  AssertEquals('allowed: reported', 1, FCount);
  AssertFalse('and changed', DS.FieldByName('Flag').AsBoolean);
end;

{ The base grid's DoMouseWheel fires none of the wheel events today; the DB grid fires them
  itself (FireWheelEvents). When the base fix lands, a second fire shows here. }
procedure TDBGridEventsTest.TestOneNotchFiresTheEventOnce;
begin
  FGrid.OnMouseWheel := @CountWheel;
  WheelTick(FGrid, -120);
  AssertEquals('with a dataset: once', 1, FCount);
  AssertEquals('and the record moved', 2, ID);
  FGrid.DataSource := nil;
  FCount := 0;
  WheelTick(FGrid, -120);
  AssertEquals('without one: once', 1, FCount);
end;

{ ============================================================ TDBGridMarkedRowsTest ===== }

procedure TDBGridMarkedRowsTest.SetUp;
begin
  NeedDBWidgetSet;
end;

procedure TDBGridMarkedRowsTest.TearDown;
begin
  Drop;
  if FDir <> '' then DeleteDirectory(FDir, False);
  FDir := '';
end;

procedure TDBGridMarkedRowsTest.Drop;
begin
  FreeAndNil(FForm);
  FreeAndNil(FSrc);
  FreeAndNil(FData);
  FreeAndNil(FPlaces);
  FLog := '';
  FRefused := 0;
end;

function TDBGridMarkedRowsTest.Table: TDataSet;
begin
  if FPlaces <> nil then Result := FPlaces else Result := FData;
end;

procedure TDBGridMarkedRowsTest.ShowPlaces(const AMarks: array of Integer);
var
  i: Integer;
begin
  Drop;
  FPlaces := TDbMemDataset.Create(nil);
  FPlaces.FieldDefs.Add('ID', ftInteger);
  TMemDataset(FPlaces).CreateTable;
  FPlaces.Open;
  for i := 1 to 10 do FPlaces.AppendRecord([i]);
  ShowGrid(FPlaces, AMarks);
end;

procedure TDBGridMarkedRowsTest.ShowOther(AKind: Integer; const AMarks: array of Integer);
var
  i: Integer;
  lines: TStringList;
  list: TJSONArray;
begin
  Drop;
  if FDir = '' then
  begin
    FDir := GetTempDir(False) + 'ty_marked_' + IntToStr(GetProcessID);
    AssertTrue('setup: ' + FDir, ForceDirectories(FDir));
  end;
  case AKind of
    0: FPlaces := TDbf.Create(nil);
    1: FPlaces := TJSONDataSet.Create(nil);
    2: FPlaces := TSdfDataSet.Create(nil);
    3: FPlaces := TSilentDataSet.Create(nil);
  end;
  if AKind = 2 then
  begin
    lines := TStringList.Create;
    try
      lines.Add('ID,Name');
      for i := 1 to 10 do lines.Add(Format('%d,n%d', [i, i]));
      lines.SaveToFile(FDir + '/marked.csv');
    finally
      lines.Free;
    end;
    TSdfDataSet(FPlaces).FileName := FDir + '/marked.csv';
    TSdfDataSet(FPlaces).FirstLineAsSchema := True;
    TSdfDataSet(FPlaces).Delimiter := ',';
  end
  else
  begin
    FPlaces.FieldDefs.Add('ID', ftInteger);
    FPlaces.FieldDefs.Add('Name', ftString, 20);
  end;
  case AKind of
    0: begin
         TDbf(FPlaces).FilePathFull := FDir;
         TDbf(FPlaces).TableName := 'marked.dbf';
         TDbf(FPlaces).CreateTable;
       end;
    1: begin
         list := TJSONArray.Create;
         for i := 1 to 10 do list.Add(TJSONObject.Create(['ID', i, 'Name', 'n' + IntToStr(i)]));
         TJSONDataSet(FPlaces).Rows := list;
         TJSONDataSet(FPlaces).OwnsData := True;
       end;
    3: TMemDataset(FPlaces).CreateTable;
  end;
  FPlaces.Open;
  if AKind in [0, 3] then
    for i := 1 to 10 do FPlaces.AppendRecord([i, 'n' + IntToStr(i)]);
  ShowGrid(FPlaces, AMarks);
end;

procedure TDBGridMarkedRowsTest.Show(ANew: Integer; const AMarks: array of Integer);
var
  i: Integer;
begin
  Drop;
  FData := TGoneRecordDataSet.Create(nil);
  FData.FieldDefs.Add('ID', ftInteger);
  FData.FieldDefs.Add('Name', ftString, 20);
  FData.CreateDataset;
  for i := 1 to 10 + ANew do
  begin
    FData.AppendRecord([i, 'n' + IntToStr(i)]);
    if i = 10 then FData.MergeChangeLog;
  end;
  ShowGrid(FData, AMarks);
  FData.Compared := 0;
end;

procedure TDBGridMarkedRowsTest.ShowGrid(ADataSet: TDataSet; const AMarks: array of Integer);
var
  i: Integer;
begin
  FSrc := TDataSource.Create(nil);
  FSrc.DataSet := ADataSet;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 640, 500);
  FGrid := TDBGridEventProbe.Create(FForm);
  FGrid.Parent := FForm;
  FGrid.SetBounds(0, 0, 600, 260);
  FGrid.Options := FGrid.Options + [dgMultiselect, dgPersistentMultiSelect];
  FGrid.DataSource := FSrc;
  SetLength(FMarks, Length(AMarks));
  for i := 0 to High(AMarks) do
  begin
    FMarks[i] := AMarks[i];
    { as the user does: the grid hears of moves only }
    ADataSet.MoveBy(AMarks[i] - ADataSet.FieldByName('ID').AsInteger);
    FGrid.SelectedRows.CurrentRowSelected := True;
  end;
  AssertEquals('setup: marked', Length(AMarks), FGrid.SelectedRows.Count);
  ADataSet.MoveBy(5 - ADataSet.FieldByName('ID').AsInteger);
  FGrid.PaintNow;
end;

procedure TDBGridMarkedRowsTest.Cancel;
var
  i: Integer;
  them: array of TBookmark;
begin
  SetLength(them, FGrid.SelectedRows.Count);
  for i := 0 to High(them) do them[i] := FGrid.SelectedRows[i];
  FData.DisableControls;
  try
    FData.CancelUpdates;
    for i := 0 to High(them) do
      if FMarks[i] > 10 then FData.IsGone(them[i]);
  finally
    FData.EnableControls;
  end;
end;

procedure TDBGridMarkedRowsTest.DeleteRow(AID: Integer);
var
  bm: TBookmark;
begin
  Table.First;
  while not Table.EOF and (Table.FieldByName('ID').AsInteger <> AID) do Table.Next;
  AssertFalse('setup: the record', Table.EOF);
  bm := Table.GetBookmark;
  Table.Delete;
  if FData <> nil then FData.IsGone(bm);
end;

function TDBGridMarkedRowsTest.Rows: string;
var
  n: Integer;
begin
  Result := '';
  n := 0;
  if FData <> nil then FData.Gone := nil;
  Table.First;
  while not Table.EOF and (n < 100) do
  begin
    Inc(n);
    Result := Result + Table.FieldByName('ID').AsString;
    if FGrid.SelectedRows.CurrentRowSelected then Result := Result + '*';
    Result := Result + ' ';
    Table.Next;
  end;
  { TDbf counts the deleted ones, too }
  if not (Table is TDbf) then AssertEquals('RecordCount', n, Table.RecordCount);
end;

{ The rows that are left stay marked. The ones that are added have the memory of those that went,
  or may have it, and are not. }
procedure TDBGridMarkedRowsTest.TestCancelledRows;
var
  way, i: Integer;
  what: string;
begin
  for way := 0 to 1 do
  begin
    what := Format('way %d', [way]);
    Show(3, [2, 11, 8, 12, 13]);
    if way = 1 then FData.DisableControls;
    Cancel;
    FGrid.PaintNow;
    if way = 1 then FData.EnableControls;
    FGrid.PaintNow;
    AssertEquals(what + ': two are left', 2, FGrid.SelectedRows.Count);
    for i := 21 to 23 do FData.AppendRecord([i, 'new']);
    AssertEquals(what, '1 2* 3 4 5 6 7 8* 9 10 21 22 23 ', Rows);
    AssertEquals(what + ': nothing compared', 0, FData.Compared);
  end;
end;

procedure TDBGridMarkedRowsTest.TestDeletingTheMarkedRowsAfterThat;
var
  way: Integer;
  what: string;
begin
  for way := 0 to 3 do
  begin
    what := Format('way %d', [way]);
    Show(3, [2, 11, 8, 13]);
    if way > 0 then FData.DisableControls;
    Cancel;
    if way = 2 then FData.Edit;
    if way = 3 then FData.Append;
    FGrid.SelectedRows.Delete;
    if way > 0 then FData.EnableControls;
    AssertEquals(what + ': not followed', 0, FData.Followed);
    AssertEquals(what + ': nothing compared', 0, FData.Compared);
    AssertEquals(what + ': none is marked', 0, FGrid.SelectedRows.Count);
    AssertEquals(what, '1 3 4 5 6 7 9 10 ', Rows);
  end;
end;

{ Deleted, but not freed: it was deleted once more, and the dataset had one record less than it
  has. }
procedure TDBGridMarkedRowsTest.TestARowIsDeletedByCodeBefore;
var
  way: Integer;
  what: string;
begin
  for way := 0 to 1 do
  begin
    what := Format('way %d', [way]);
    Show(0, [2, 6, 8, 4]);
    if way = 1 then FData.DisableControls;
    DeleteRow(4);
    FGrid.SelectedRows.Delete;
    if way = 1 then FData.EnableControls;
    AssertEquals(what + ': not followed', 0, FData.Followed);
    AssertEquals(what, '1 3 5 7 9 10 ', Rows);
  end;
end;

procedure TDBGridMarkedRowsTest.DeleteTheSixth(DataSet: TDataSet);
begin
  DataSet.AfterDelete := nil;
  DeleteRow(6);
end;

procedure TDBGridMarkedRowsTest.TestARowIsDeletedByAHandlerMeanwhile;
begin
  Show(0, [2, 8, 4, 6]);
  FData.AfterDelete := @DeleteTheSixth;
  FGrid.SelectedRows.Delete;
  AssertEquals('not followed', 0, FData.Followed);
  AssertEquals('1 3 5 7 9 10 ', Rows);
end;

{ Its memory is free when the deletion has been applied, and the next new record gets it. }
procedure TDBGridMarkedRowsTest.TestDeletedAndApplied;
var
  way, i: Integer;
  what: string;
begin
  for way := 0 to 1 do
  begin
    what := Format('way %d', [way]);
    if way = 0 then Show(0, [2, 4, 8]) else Show(0, [2, 8, 4]);
    DeleteRow(4);
    FData.ApplyUpdates;
    if way = 0 then
      AssertTrue(what + ': the others have their places', (FGrid.SelectedRows.Count = 3)
        and (FGrid.SelectedRows[1] = nil) and (FGrid.SelectedRows[2] <> nil))
    else
      AssertEquals(what + ': there is none after it', 2, FGrid.SelectedRows.Count);
    for i := 21 to 23 do FData.AppendRecord([i, 'new']);
    AssertEquals(what, '1 2* 3 5 6 7 8* 9 10 21 22 23 ', Rows);
    AssertEquals(what + ': Refresh', way = 0, FGrid.SelectedRows.Refresh);
    AssertEquals(what + ': closes the gap', 2, FGrid.SelectedRows.Count);
    AssertEquals(what, '1 2* 3 5 6 7 8* 9 10 21 22 23 ', Rows);
  end;
end;

{ What an application does that writes each deletion at once. }
procedure TDBGridMarkedRowsTest.TestALoopThatDeletesAndApplies;
var
  way, i, n: Integer;

  procedure TakeOne(AIndex: Integer);
  begin
    FData.GotoBookmark(FGrid.SelectedRows[AIndex]);
    FData.Delete;
    FData.ApplyUpdates;
  end;

begin
  for way := 0 to 1 do
  begin
    Show(1, [2, 4, 11, 8]);
    n := FGrid.SelectedRows.Count;
    if way = 0 then
      for i := 0 to n - 1 do TakeOne(i)
    else
      for i := n - 1 downto 0 do TakeOne(i);
    AssertEquals(Format('way %d: none is left', [way]), 0, FGrid.SelectedRows.Count);
    AssertEquals(Format('way %d', [way]), '1 3 5 6 7 9 10 ', Rows);
  end;
end;

procedure TDBGridMarkedRowsTest.TestRefresh;
var
  way: Integer;
begin
  for way := 0 to 1 do
  begin
    Show(2, [2, 11, 8, 12]);
    FData.DisableControls;
    try
      Cancel;
      if way = 1 then FData.Edit;
      FGrid.Invalidated := 0;
      AssertTrue('some went', FGrid.SelectedRows.Refresh);
      AssertTrue('painted without them', FGrid.Invalidated > 0);
      AssertEquals('two are left', 2, FGrid.SelectedRows.Count);
      FGrid.Invalidated := 0;
      AssertFalse('no more', FGrid.SelectedRows.Refresh);
      AssertEquals('not painted for nothing', 0, FGrid.Invalidated);
    finally
      FData.EnableControls;
    end;
    FData.Cancel;
    AssertEquals('1 2* 3 4 5 6 7 8* 9 10 ', Rows);
  end;
end;

{ CancelUpdates puts a deleted record back in the order that is shown, and in no other. In that of
  the table it still has the new record after it that was there, and is gone. }
procedure TDBGridMarkedRowsTest.TestASortedTable;
var
  way: Integer;
begin
  for way := 0 to 1 do
  begin
    Show(0, [2, 5, 8]);
    FData.IndexFieldNames := 'Name';
    FData.Locate('ID', 6, []);
    FData.InsertRecord([11, 'zz']);
    FData.Locate('ID', 5, []);
    FData.Delete;
    FData.DisableControls;
    FData.CancelUpdates;
    if way = 1 then FData.Locate('ID', 5, []);
    FData.EnableControls;
    AssertEquals(Format('way %d: on', [way]), 6 - way, FData.FieldByName('ID').AsInteger);
    AssertEquals(Format('way %d: marked', [way]), 3, FGrid.SelectedRows.Count);
    AssertEquals(Format('way %d', [way]), '1 10 2* 3 4 5* 6 7 8* 9 ', Rows);
  end;

  { an index that cannot be found: the marks go, and nothing is read that may be freed }
  FData.IndexDefs.Find('CUSTOM_ORDER').Name := 'another';
  AssertTrue('the order is not known', FGrid.SelectedRows.Refresh);
  AssertEquals('none is marked', 0, FGrid.SelectedRows.Count);
end;

{ Nothing else takes a mark away: a record that is changed, one that is deleted and comes back,
  another order, what is applied, and a new record, which has no bookmark while it is typed. }
procedure TDBGridMarkedRowsTest.TestOnlyTheRowsThatAreLeft;
var
  way: Integer;
  want: string;
begin
  for way := 0 to 6 do
  begin
    Show(1, [2, 8, 11]);
    want := '1 2* 3 4 5 6 7 8* 9 10 11* ';
    case way of
      0: FData.ApplyUpdates;
      1: begin
           FData.Edit;
           FData.FieldByName('Name').AsString := 'other';
           FData.Post;
           FData.ApplyUpdates;
         end;
      2: begin
           FData.Locate('ID', 8, []);
           FData.Delete;
           FData.CancelUpdates;
           want := '1 2* 3 4 5 6 7 8* 9 10 ';
         end;
      3: begin
           FData.IndexFieldNames := 'Name';
           FData.ApplyUpdates;
           want := '1 10 11* 2* 3 4 5 6 7 8* 9 ';
         end;
      4: begin
           FData.Locate('ID', 5, []);
           FData.Delete;
           FData.ApplyUpdates;
           want := '1 2* 3 4 6 7 8* 9 10 11* ';
         end;
      5: begin
           FData.Insert;
           FData.FieldByName('ID').AsInteger := 12;
           FData.Post;
           FData.RevertRecord;
         end;
      6: begin
           FData.MergeChangeLog;
           FData.Append;
           AssertFalse('none went', FGrid.SelectedRows.Refresh);
           FData.Cancel;
         end;
    end;
    AssertEquals(Format('way %d', [way]), want, Rows);
  end;
end;

{ #778: the bookmark of a TMemDataset is the place of the record, and with each record that is
  deleted those after it move up. In whatever order the rows were marked, the list says so, and the
  marked records are the ones that go. }
procedure TDBGridMarkedRowsTest.TestDeletingWhereBookmarksArePlaces;

  procedure Check(const AMarks: array of Integer; const ALeft: string);
  var
    i: Integer;
    what: string;
  begin
    what := '';
    for i := 0 to High(AMarks) do what := what + IntToStr(AMarks[i]) + ' ';
    ShowPlaces(AMarks);
    AssertEquals(what + ': the count', Length(AMarks), FGrid.SelectedRows.Count);
    for i := 0 to High(AMarks) do
    begin
      FPlaces.GotoBookmark(FGrid.SelectedRows[i]);
      AssertEquals(what + ': in the order of marking', AMarks[i],
        FPlaces.FieldByName('ID').AsInteger);
    end;
    FGrid.SelectedRows.Delete;
    AssertEquals(what + ': none is marked', 0, FGrid.SelectedRows.Count);
    AssertEquals(what, ALeft, Rows);
  end;

begin
  Check([2, 4, 6], '1 3 5 7 8 9 10 ');
  Check([2, 6, 4], '1 3 5 7 8 9 10 ');
  Check([4, 2, 6], '1 3 5 7 8 9 10 ');
  Check([4, 6, 2], '1 3 5 7 8 9 10 ');
  Check([6, 2, 4], '1 3 5 7 8 9 10 ');
  Check([6, 4, 2], '1 3 5 7 8 9 10 ');
  Check([10], '1 2 3 4 5 6 7 8 9 ');
  Check([4, 10, 1, 9], '2 3 5 6 7 8 ');
  Check([10, 9, 1, 2], '3 4 5 6 7 8 ');
  Check([3, 1, 2, 10, 5, 4, 7, 9, 8, 6], '');
end;

{ Deletes one that is further down, where nothing is marked any more, and moves away. }
procedure TDBGridMarkedRowsTest.DeleteTheTenth(DataSet: TDataSet);
begin
  DataSet.AfterDelete := nil;
  DataSet.Last;
  DataSet.Delete;
  DataSet.First;
end;

procedure TDBGridMarkedRowsTest.DeleteTheFirst(DataSet: TDataSet);
begin
  DataSet.AfterDelete := nil;
  DataSet.First;
  DataSet.Delete;
end;

procedure TDBGridMarkedRowsTest.DeleteAllOthers(DataSet: TDataSet);
begin
  DataSet.AfterDelete := nil;
  while not DataSet.IsEmpty do DataSet.Delete;
end;

procedure TDBGridMarkedRowsTest.ClearTheMarks(DataSet: TDataSet);
begin
  FGrid.SelectedRows.Clear;
end;

procedure TDBGridMarkedRowsTest.TestAHandlerWhereBookmarksArePlaces;
begin
  ShowPlaces([2, 8, 4]);
  FPlaces.AfterDelete := @DeleteTheTenth;
  FGrid.SelectedRows.Delete;
  AssertEquals('1 3 5 6 7 9 ', Rows);

  { it deletes one further up: 2 and 4 are not where they were marked, and those that are there now
    are not deleted for them }
  ShowPlaces([2, 8, 4]);
  FPlaces.AfterDelete := @DeleteTheFirst;
  FGrid.SelectedRows.Delete;
  AssertEquals('2 3 4 5 6 7 9 10 ', Rows);

  { it takes the marks away: the records that had one when it began are deleted }
  ShowPlaces([2, 8, 4]);
  FPlaces.AfterDelete := @ClearTheMarks;
  FGrid.SelectedRows.Delete;
  AssertEquals('1 3 5 6 7 9 10 ', Rows);

  { no place is left that a mark could mean }
  ShowPlaces([2, 8, 4]);
  FPlaces.AfterDelete := @DeleteAllOthers;
  FGrid.SelectedRows.Delete;
  AssertEquals('', Rows);
end;

procedure TDBGridMarkedRowsTest.LogTheDelete(DataSet: TDataSet);
begin
  FLog := FLog + DataSet.FieldByName('ID').AsString + ' ';
  if DataSet.FieldByName('ID').AsInteger = FRefused then Abort;
end;

procedure TDBGridMarkedRowsTest.LogTheScroll(DataSet: TDataSet);
begin
  FLog := FLog + DataSet.FieldByName('ID').AsString + ' ';
end;

procedure TDBGridMarkedRowsTest.FromTheFifthOn(DataSet: TDataSet; var Accept: Boolean);
begin
  Accept := DataSet.FieldByName('ID').AsInteger >= 5;
end;

{ As ever: it ends there, and the caller gets the exception. The ones before are deleted, and
  nothing that was not marked. }
procedure TDBGridMarkedRowsTest.TestAHandlerRefusesOne;
var
  way: Integer;
  aborted: Boolean;
begin
  for way := 0 to 1 do
  begin
    if way = 0 then Show(0, [6, 2, 4, 8]) else ShowPlaces([6, 2, 4, 8]);
    FRefused := 4;
    Table.BeforeDelete := @LogTheDelete;
    aborted := False;
    try
      FGrid.SelectedRows.Delete;
    except
      on EAbort do aborted := True;
    end;
    AssertTrue(Format('way %d: the caller hears of it', [way]), aborted);
    AssertFalse(Format('way %d: the controls are on again', [way]), Table.ControlsDisabled);
    AssertEquals(Format('way %d: none is marked', [way]), 0, FGrid.SelectedRows.Count);
    if way = 0 then
    begin
      AssertEquals('as marked', '6 2 4 ', FLog);
      AssertEquals('1 3 4 5 7 8 9 10 ', Rows);
    end
    else
    begin
      AssertEquals('the last one first', '8 6 4 ', FLog);
      AssertEquals('1 2 3 4 5 7 9 10 ', Rows);
    end;
  end;
end;

{ #781: a dataset may not say whether a bookmark is valid, and answer no to all, or not say which of
  two comes first. The marked records are deleted all the same, in whatever order they were marked,
  and Refresh lets the marks be: it neither moves the dataset nor ends an edit. }
procedure TDBGridMarkedRowsTest.TestDatasetsThatDoNotAnswer;
const
  CNames: array[0..3] of string = ('TDbf', 'TJSONDataSet', 'TSdfDataSet', 'one as TParadox');

  procedure Check(AKind: Integer; const AMarks: array of Integer; const ALeft: string);
  var
    i: Integer;
    what: string;
  begin
    what := CNames[AKind] + ': ';
    for i := 0 to High(AMarks) do what := what + IntToStr(AMarks[i]) + ' ';
    ShowOther(AKind, AMarks);
    AssertFalse(what + ': Refresh', FGrid.SelectedRows.Refresh);
    AssertEquals(what + ': on the same record', 5, Table.FieldByName('ID').AsInteger);
    Table.Edit;
    AssertFalse(what + ': in edit', FGrid.SelectedRows.Refresh);
    AssertTrue(what + ': still', Table.State = dsEdit);
    Table.Cancel;
    Table.Append;
    AssertFalse(what + ': with a new record', FGrid.SelectedRows.Refresh);
    Table.Cancel;
    AssertEquals(what + ': the count', Length(AMarks), FGrid.SelectedRows.Count);
    FGrid.SelectedRows.Delete;
    AssertEquals(what + ': none is marked', 0, FGrid.SelectedRows.Count);
    AssertEquals(what, ALeft, Rows);
  end;

var
  kind: Integer;
begin
  for kind := 0 to 3 do
  begin
    Check(kind, [2, 4, 6], '1 3 5 7 8 9 10 ');
    Check(kind, [6, 4, 2], '1 3 5 7 8 9 10 ');
    Check(kind, [4, 6, 2], '1 3 5 7 8 9 10 ');
    Check(kind, [6, 2, 4], '1 3 5 7 8 9 10 ');
    Check(kind, [10, 1], '2 3 4 5 6 7 8 9 ');
    Check(kind, [3, 1, 2, 10, 5, 4, 7, 9, 8, 6], '');
  end;
end;

{ Going to a record that was deleted raises in a TDbf. A TJSONDataSet stays where it is, and what is
  there must not be deleted for it. }
procedure TDBGridMarkedRowsTest.TestARowIsGoneAndTheDatasetDoesNotAnswer;
var
  kind, way: Integer;
  what: string;
begin
  for kind := 0 to 2 do
    for way := 0 to 2 do
    begin
      what := Format('dataset %d, way %d', [kind, way]);
      ShowOther(kind, [8, 6, 2, 4]);
      if way = 2 then
        Table.AfterDelete := @DeleteTheSixth
      else
      begin
        while Table.FieldByName('ID').AsInteger < 6 do Table.Next;
        while Table.FieldByName('ID').AsInteger > 6 do Table.Prior;
        Table.Delete;
      end;
      if way = 1 then
      begin
        AssertTrue(what + ': Refresh', FGrid.SelectedRows.Refresh);
        AssertEquals(what + ': three are left', 3, FGrid.SelectedRows.Count);
      end;
      FGrid.SelectedRows.Delete;
      AssertEquals(what, '1 3 5 7 9 10 ', Rows);
    end;

  { The bookmarks are places, and a handler deletes the first record: 2 and 4 are not where they were
    marked. Rather than those that are there now, none is deleted. }
  ShowOther(3, [2, 8, 4]);
  Table.AfterDelete := @DeleteTheFirst;
  FGrid.SelectedRows.Delete;
  AssertEquals('2 3 4 5 6 7 9 10 ', Rows);

  { no record is left to go to }
  for kind := 0 to 3 do
  begin
    ShowOther(kind, [2, 8]);
    while not Table.IsEmpty do Table.Delete;
    FGrid.SelectedRows.Delete;
    AssertEquals(Format('dataset %d: Delete', [kind]), 0, FGrid.SelectedRows.Count);

    ShowOther(kind, [2, 8]);
    while not Table.IsEmpty do Table.Delete;
    AssertTrue(Format('dataset %d', [kind]), FGrid.SelectedRows.Refresh);
    AssertEquals(Format('dataset %d', [kind]), 0, FGrid.SelectedRows.Count);
  end;
end;

{ The records cannot be put in order then. Those that are not where they were marked any more stay,
  and nothing else goes for them. }
procedure TDBGridMarkedRowsTest.TestADatasetWithoutNumbers;

  procedure Check(const AMarks: array of Integer; const ALeft: string);
  begin
    ShowOther(3, AMarks);
    TSilentDataSet(FPlaces).NoNumbers := True;
    FGrid.SelectedRows.Delete;
    TSilentDataSet(FPlaces).NoNumbers := False;
    AssertEquals(ALeft, Rows);
  end;

begin
  Check([6, 4, 2], '1 3 5 7 8 9 10 ');
  Check([2, 4, 6], '1 3 4 5 6 7 8 9 10 ');
  Check([4, 6, 2], '1 3 5 6 7 8 9 10 ');
end;

{ The dataset does not go to it, and the others are deleted. Nobody hears of the looking. }
procedure TDBGridMarkedRowsTest.TestARowIsHiddenByAFilter;
var
  way: Integer;
begin
  for way := 0 to 1 do
  begin
    if way = 0 then ShowPlaces([8, 2, 6]) else Show(0, [8, 2, 6]);
    Table.OnFilterRecord := @FromTheFifthOn;
    Table.Filtered := True;
    Table.Last;
    FLog := '';
    Table.BeforeScroll := @LogTheScroll;
    Table.AfterScroll := @LogTheScroll;
    FGrid.SelectedRows.Delete;
    AssertEquals('from one, to one that goes, to the next', '10 8 8 9 9 6 6 7 ', FLog);
    Table.BeforeScroll := nil;
    Table.AfterScroll := nil;
    Table.Filtered := False;
    AssertEquals('1 2 3 4 5 7 9 10 ', Rows);
  end;
end;

procedure TDBGridMarkedRowsTest.GoToRow(AID: Integer);
begin
  Table.First;
  while not Table.EOF and (Table.FieldByName('ID').AsInteger <> AID) do Table.Next;
  AssertEquals('setup: the record', AID, Table.FieldByName('ID').AsInteger);
end;

{ #785. The program does something, told or not, by which a new record gets the memory of one that was
  marked. }
procedure TDBGridMarkedRowsTest.TestAMarkDoesNotPassToAnotherRecord;
const
  CTen = '1 2 3 4 5 6 7 8 9 10 ';
var
  way, i, passed: Integer;
  what, want, left: string;
begin
  passed := 0;
  for way := 0 to 7 do
  begin
    what := Format('way %d', [way]);
    case way of
      0, 1:
        begin
          { the deletion is applied, but not every change, or it is not said }
          Show(0, [3, 5]);
          GoToRow(7);
          FData.Edit;
          FData.FieldByName('Name').AsString := 'x';
          FData.Post;
          GoToRow(3);
          FData.Delete;
          if way = 0 then FData.Refused := [ukModify];
          FData.ManualMergeChangeLog := way = 1;
          FData.ApplyUpdates(-1);
          FData.AppendRecord([21, 'new']);
          want := '1 2 4 5* 6 7 8 9 10 21 ';
          left := '1 2 4 6 7 8 9 10 21 ';
        end;
      2:
        begin
          { all is read anew }
          Show(0, [2, 4]);
          FData.DisableControls;
          FData.Close;
          FData.Open;
          for i := 31 to 40 do FData.AppendRecord([i, 'n' + IntToStr(i)]);
          FData.MergeChangeLog;
          FData.EnableControls;
          want := '31 32 33 34 35 36 37 38 39 40 ';
          left := want;
        end;
      3..5:
        begin
          { cancelled, and others are added: as different ones, with the same first value, and with
            that and a change of their own }
          Show(2, [11, 12]);
          FData.DisableControls;
          FData.CancelUpdates;
          if way = 3 then i := 21 else i := 11;
          FData.AppendRecord([i, 'new']);
          FData.AppendRecord([i + 1, 'new']);
          if way = 5 then FData.MergeChangeLog;
          FData.EnableControls;
          want := CTen + Format('%d %d ', [i, i + 1]);
          if way = 5 then
          begin
            GoToRow(12);
            FData.Edit;
            FData.FieldByName('Name').AsString := 'newer';
            FData.Post;
          end;
          left := want;
        end;
      6:
        begin
          Show(1, [11]);
          FData.DisableControls;
          FData.CancelUpdates;
          FData.Append;
          FData.EnableControls;
          FData.FieldByName('ID').AsInteger := 21;
          FData.Post;
          want := CTen + '21 ';
          left := want;
        end;
      7:
        begin
          { while the marked one is edited, and the other one is after that }
          Show(1, [11]);
          GoToRow(11);
          FData.Edit;
          FData.FieldByName('Name').AsString := 'x';
          FData.DisableControls;
          FData.CancelUpdates;
          FData.AppendRecord([21, 'new']);
          FData.Edit;
          FData.FieldByName('Name').AsString := 'newer';
          FData.EnableControls;
          AssertFalse(what + ': in edit', FGrid.SelectedRows.CurrentRowSelected);
          FData.FieldByName('Name').AsString := 'newest';
          FData.Post;
          want := CTen + '21 ';
          left := want;
        end;
    end;
    AssertEquals(what, want, Rows);
    FData.First;
    while not FData.EOF do
    begin
      if (FGrid.SelectedRows.IndexOf(FData.GetBookmark) >= 0)
        and not FGrid.SelectedRows.CurrentRowSelected then Inc(passed);
      FData.Next;
    end;
    FGrid.SelectedRows.Delete;
    AssertEquals(what + ': after Delete', left, Rows);
  end;
  { Delete, before anybody is told, of one that was being edited }
  Show(1, [11]);
  GoToRow(11);
  FData.Edit;
  FData.FieldByName('Name').AsString := 'x';
  FData.DisableControls;
  FData.CancelUpdates;
  FData.AppendRecord([21, 'new']);
  if FGrid.SelectedRows.IndexOf(FData.GetBookmark) >= 0 then Inc(passed);
  FGrid.SelectedRows.Delete;
  FData.EnableControls;
  AssertEquals(CTen + '21 ', Rows);
  AssertTrue('setup: there are records with such a bookmark', passed > 0);
end;

{ The marks after it are on the next record each. None of those is shown as marked, or deleted; and
  each can be marked, which is painted. }
procedure TDBGridMarkedRowsTest.TestOtherCodeDeletesWhereBookmarksArePlaces;
begin
  ShowPlaces([2, 8, 4]);
  FPlaces.First;
  FPlaces.Delete;
  AssertEquals('2 3 4 5 6 7 8 9 10 ', Rows);
  GoToRow(5);
  FGrid.Invalidated := 0;
  FGrid.SelectedRows.CurrentRowSelected := True;
  AssertTrue('painted', FGrid.Invalidated > 0);
  AssertEquals('2 3 4 5* 6 7 8 9 10 ', Rows);
  GoToRow(5);
  FGrid.Invalidated := 0;
  FGrid.SelectedRows.CurrentRowSelected := True;
  AssertEquals('as it was', 0, FGrid.Invalidated);
  FGrid.SelectedRows.Delete;
  AssertEquals('2 3 4 6 7 8 9 10 ', Rows);
end;

procedure TDBGridMarkedRowsTest.Change(AID: Integer; ATold: Boolean);
begin
  GoToRow(AID);
  if not ATold then Table.DisableControls;
  Table.Edit;
  Table.FieldByName('ID').AsInteger := AID + 40;
  Table.FieldByName('Name').AsString := 'changed ' + IntToStr(AID);
  { a TJSONDataSet does not tell what is written before that is posted }
  if ATold and not (Table is TJSONDataSet) then
    AssertTrue(Format('%d in edit', [AID]), FGrid.SelectedRows.CurrentRowSelected);
  Table.Post;
  if not ATold then Table.EnableControls;
end;

{ In any field, and what CancelUpdates brings back. Record 11 is new and not applied. }
procedure TDBGridMarkedRowsTest.TestAChangedRecordStaysMarked;
begin
  Show(1, [2, 11]);
  Change(2, True);
  Change(11, True);
  AssertEquals('changed', '1 42* 3 4 5 6 7 8 9 10 51* ', Rows);
  Change(42, True);
  AssertEquals('once more', '1 82* 3 4 5 6 7 8 9 10 51* ', Rows);
  FData.CancelUpdates;
  AssertEquals('cancelled', '1 2* 3 4 5 6 7 8 9 10 ', Rows);

  Show(1, [2, 11]);
  Change(2, True);
  FData.ApplyUpdates;
  Change(42, True);
  Change(11, True);
  FData.CancelUpdates;
  AssertEquals('what was applied stays', '1 42* 3 4 5 6 7 8 9 10 11* ', Rows);
  Change(42, True);
  FGrid.SelectedRows.Delete;
  AssertEquals('1 3 4 5 6 7 8 9 10 ', Rows);

  { begun, and not posted }
  Show(1, [2, 11]);
  GoToRow(11);
  FData.Edit;
  FData.FieldByName('ID').AsInteger := 99;
  FData.Cancel;
  FData.Edit;
  FData.Cancel;
  AssertEquals('cancelled in edit', '1 2* 3 4 5 6 7 8 9 10 11* ', Rows);
end;

procedure TDBGridMarkedRowsTest.TestAChangedRecordOfAnotherDataset;
var
  kind: Integer;
begin
  for kind := 0 to 3 do
  begin
    ShowOther(kind, [2, 8]);
    Change(2, True);
    Change(8, True);
    AssertEquals(Format('dataset %d', [kind]), '1 42* 3 4 5 6 7 48* 9 10 ', Rows);
    { posted by Delete, and written to at that }
    if kind = 1 then Continue;
    GoToRow(48);
    Table.Edit;
    Table.FieldByName('ID').AsInteger := 58;
    Table.BeforePost := @StampTheName;
    FGrid.SelectedRows.Delete;
    AssertEquals(Format('dataset %d: Delete', [kind]), '1 3 4 5 6 7 9 10 ', Rows);
  end;
end;

{ A TBufDataset knows what the record held before. A new one, or that of another dataset, may be any,
  and loses its mark: rather that than one that nobody marked. The program can mark it again. }
procedure TDBGridMarkedRowsTest.TestARecordIsChangedAndNobodyIsTold;
begin
  Show(1, [2, 11]);
  Change(2, False);
  AssertEquals('1 42* 3 4 5 6 7 8 9 10 11* ', Rows);
  GoToRow(42);
  FGrid.SelectedRows.CurrentRowSelected := False;
  FGrid.SelectedRows.CurrentRowSelected := True;
  Change(42, False);
  AssertEquals('changed before it was marked, too', '1 82* 3 4 5 6 7 8 9 10 11* ', Rows);
  Change(11, False);
  AssertEquals('1 82* 3 4 5 6 7 8 9 10 51 ', Rows);
  GoToRow(51);
  FGrid.SelectedRows.CurrentRowSelected := True;
  AssertEquals('still two marks', 2, FGrid.SelectedRows.Count);
  AssertEquals('1 82* 3 4 5 6 7 8 9 10 51* ', Rows);
  FData.CancelUpdates;
  AssertEquals('1 2* 3 4 5 6 7 8 9 10 ', Rows);

  ShowOther(3, [2, 8]);
  Change(2, False);
  AssertEquals('1 42 3 4 5 6 7 8* 9 10 ', Rows);
  FGrid.SelectedRows.Delete;
  AssertEquals('1 42 3 4 5 6 7 9 10 ', Rows);
end;

procedure TDBGridMarkedRowsTest.StampTheName(DataSet: TDataSet);
begin
  DataSet.FieldByName('Name').AsString := 'stamped';
end;

procedure TDBGridMarkedRowsTest.TestARecordIsMarkedWhileItIsEdited;
var
  way: Integer;
begin
  for way := 0 to 3 do
  begin
    Show(1, [2]);
    GoToRow(11);
    FData.Edit;
    FData.FieldByName('Name').AsString := 'x';
    FGrid.SelectedRows.CurrentRowSelected := True;
    if way >= 2 then
    begin
      { as a click on another cell of the row does }
      FGrid.SelectedRows.Clear;
      FGrid.SelectedRows.CurrentRowSelected := True;
    end;
    AssertTrue('marked', FGrid.SelectedRows.CurrentRowSelected);
    FData.FieldByName('ID').AsInteger := 12;
    if Odd(way) then FData.Post else FData.Cancel;
    AssertEquals(Format('way %d', [way]), 11 + Ord(Odd(way)), FData.FieldByName('ID').AsInteger);
    AssertTrue(Format('way %d', [way]), FGrid.SelectedRows.CurrentRowSelected);
  end;

  { another one, which holds what was written to the one that was edited }
  Show(2, [2]);
  GoToRow(11);
  FData.Edit;
  FData.FieldByName('ID').AsInteger := 12;
  FData.FieldByName('Name').AsString := 'n12';
  FData.DisableControls;
  FData.Post;
  FData.Next;
  FGrid.SelectedRows.CurrentRowSelected := True;
  FData.EnableControls;
  AssertEquals('1 2* 3 4 5 6 7 8 9 10 12 12* ', Rows);

  { the edit was begun with nobody told }
  Show(1, [2]);
  GoToRow(11);
  FData.DisableControls;
  FData.Edit;
  FData.FieldByName('Name').AsString := 'x';
  FData.EnableControls;
  FGrid.SelectedRows.CurrentRowSelected := True;
  FData.FieldByName('ID').AsInteger := 12;
  FData.Post;
  AssertEquals('1 2* 3 4 5 6 7 8 9 10 12* ', Rows);
end;

procedure TDBGridMarkedRowsTest.WriteAsTheServer(DataSet: TDataSet);
begin
  if DataSet.FieldByName('No').IsNull then DataSet.FieldByName('No').AsInteger := 7;
  if DataSet.FieldByName('Code').IsNull then DataSet.FieldByName('Code').AsString := 'c';
  DataSet.FieldByName('Changed').AsString := 'now';
  if FRefused <> 0 then DataSet.FieldByName('Name').AsString := 'another';
end;

{ When a new record is applied it can get its number, and what else the server is known to write
  (ProviderFlags). It is the same one. If another value is another one it may be not. }
procedure TDBGridMarkedRowsTest.TestWhatTheServerWrites;
var
  way: Integer;
begin
  for way := 0 to 2 do
  begin
    Drop;
    FData := TGoneRecordDataSet.Create(nil);
    FData.FieldDefs.Add('No', ftAutoInc);
    FData.FieldDefs.Add('Name', ftString, 20);
    FData.FieldDefs.Add('Code', ftString, 20);
    FData.FieldDefs.Add('Changed', ftString, 20);
    FData.OpenAsAQuery;
    FData.FieldByName('Code').ProviderFlags := [pfRefreshOnInsert];
    FData.FieldByName('Changed').ProviderFlags := [pfRefreshOnInsert, pfRefreshOnUpdate];
    FData.Append;
    FData.FieldByName('Name').AsString := 'one';
    FData.FieldByName('Changed').AsString := 'before';
    if way = 2 then FData.FieldByName('Code').AsString := 'd';
    FData.Post;
    FSrc := TDataSource.Create(nil);
    FSrc.DataSet := FData;
    FForm := TForm.CreateNew(nil);
    FGrid := TDBGridEventProbe.Create(FForm);
    FGrid.Parent := FForm;
    FGrid.Options := FGrid.Options + [dgMultiselect];
    FGrid.DataSource := FSrc;
    FGrid.SelectedRows.CurrentRowSelected := True;
    if way = 1 then FRefused := 1;
    FData.OnServe := @WriteAsTheServer;
    FData.ApplyUpdates;
    AssertEquals('setup: written', 7, FData.FieldByName('No').AsInteger);
    AssertEquals(Format('way %d', [way]), way <> 1, FGrid.SelectedRows.CurrentRowSelected);
    if way = 1 then Continue;
    FData.Edit;
    FData.FieldByName('Name').AsString := 'two';
    FData.Post;
    FData.ApplyUpdates;
    AssertTrue(Format('way %d: changed and applied', [way]), FGrid.SelectedRows.CurrentRowSelected);

    { a number it has does not change }
    FGrid.SelectedRows.Clear;
    FGrid.SelectedRows.CurrentRowSelected := True;
    FData.OnServe := nil;
    FData.DisableControls;
    FData.Edit;
    FData.FieldByName('No').AsInteger := 8;
    FData.Post;
    FData.MergeChangeLog;
    FData.EnableControls;
    AssertFalse(Format('way %d: another number', [way]), FGrid.SelectedRows.CurrentRowSelected);
  end;
end;

procedure TDBGridMarkedRowsTest.NumberThemAnew(DataSet: TDataSet);
begin
  DataSet.First;
  while not DataSet.EOF do
  begin
    DataSet.Edit;
    DataSet.FieldByName('ID').AsInteger := DataSet.RecNo;
    DataSet.Post;
    DataSet.Next;
  end;
end;

{ Which records are marked is settled before the first one goes. }
procedure TDBGridMarkedRowsTest.TestAHandlerChangesTheOthers;
begin
  Show(4, [11, 12, 14]);
  FData.AfterDelete := @NumberThemAnew;
  FGrid.SelectedRows.Delete;
  FData.AfterDelete := nil;
  AssertEquals('1 2 3 4 5 6 7 8 9 10 11 ', Rows);
  AssertEquals('n13', FData.FieldByName('Name').AsString);
end;

{ The dataset is on the record after the last one that went, and what is done next is done to that. }
procedure TDBGridMarkedRowsTest.TestTheRecordAfterThem;
begin
  Show(0, [2, 5]);
  FGrid.SelectedRows.Delete;
  AssertEquals('on it', 6, FData.FieldByName('ID').AsInteger);
  FData.Edit;
  FData.FieldByName('ID').AsInteger := 60;
  FData.Post;
  FGrid.SelectedRows.CurrentRowSelected := True;
  AssertEquals('1 3 4 60* 7 8 9 10 ', Rows);
end;

{ That of record 8, which is marked, and of the one deleted before are free then. FRefused: how many
  are added. }
procedure TDBGridMarkedRowsTest.PutOthersInThePlaceOfTheEighth(DataSet: TDataSet);
var
  i: Integer;
begin
  DataSet.AfterDelete := nil;
  DataSet.Locate('ID', 8, []);
  DataSet.Delete;
  FData.ApplyUpdates;
  for i := 21 to 20 + FRefused do DataSet.AppendRecord([i, 'new']);
end;

procedure TDBGridMarkedRowsTest.TestAHandlerPutsOthersInTheirPlace;
begin
  { with one there are as many records as if nothing had happened }
  Show(0, [2, 8, 4]);
  FRefused := 1;
  FData.AfterDelete := @PutOthersInThePlaceOfTheEighth;
  FGrid.SelectedRows.Delete;
  AssertEquals('1 3 5 6 7 9 10 21 ', Rows);

  Show(0, [2, 8, 4]);
  Change(4, False);     { what it held before is not known any more when that is applied }
  FRefused := 2;
  FData.AfterDelete := @PutOthersInThePlaceOfTheEighth;
  FGrid.SelectedRows.Delete;
  AssertEquals('1 3 5 6 7 9 10 21 22 ', Rows);
end;

{ That of the record the dataset is on. The other one may be of a record that is freed. }
procedure TDBGridMarkedRowsTest.TestWhichBookmarkIsLookedInto;
var
  data: TLooksIntoTheFirst;
  mark: TTyDBRecordMark;
  i: Integer;
begin
  Drop;
  data := TLooksIntoTheFirst.Create(nil);
  FPlaces := data;
  data.FieldDefs.Add('ID', ftInteger);
  data.CreateTable;
  data.Open;
  for i := 1 to 10 do data.AppendRecord([i]);
  ShowGrid(data, [2, 8, 4]);
  mark := TyDBMarkRecord(data);
  data.First;
  AssertFalse('another record', TyDBIsMarkedRecord(data, mark, True));
  AssertEquals('1 2* 3 4* 5 6 7 8* 9 10 ', Rows);
  FGrid.SelectedRows.Delete;
  AssertEquals('1 3 5 6 7 9 10 ', Rows);
  AssertTrue('setup: it is asked', data.Compared > 0);
  AssertEquals('not into it', 0, data.Strangers);
end;

initialization
  RegisterTest(TDBGridMarkedRowsTest);
  RegisterTest(TDBGridEventsTest);
end.
