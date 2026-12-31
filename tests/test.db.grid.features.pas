unit test.db.grid.features;
{$mode objfpc}{$H+}

{ #812: what the columns of a TTyDBGrid offer and only the grid can turn on -- the footer band,
  button columns, images in the cells and in the titles, and hearing of a check box or a rating.

  The grid is a plain TTyDBGrid that a form file sets up, its events included: a property that is
  not published stops the form from loading. The clicks are the messages the system sends. }

interface

uses
  Classes, SysUtils, Types, Math, Controls, Forms, Graphics, LCLType, LMessages, LResources, DB, DBGrids,
  BGRABitmap, BGRABitmapTypes, fpcunit, testregistry,
  dbfixtures, tyControls.Columns, tyControls.Grid, tyControls.ScrollBar, tyControls.DB.Grid,
  tyControls.ImageCollection;

type
  { The form of an application. }
  TFeatureForm = class(TForm)
  published
    Grid: TTyDBGrid;
    procedure CalcTotal(Sender: TObject; ACol: Integer; var AValue: Double; var AHandled: Boolean);
    procedure LastWord(Sender: TObject; ACol: Integer; var AText: string);
    procedure ButtonClick(Sender: TObject; ACol, ARow: Integer);
    procedure MayToggle(Sender: TObject; ACol, ARow: Integer; var AAllow: Boolean);
    procedure CheckChanged(Sender: TObject; ACol, ARow: Integer; AChecked: Boolean);
    procedure RatingChanged(Sender: TObject; ACol, ARow, AValue: Integer);
  public
    Total: Double;
    AskedFor: string;       { the columns CalcTotal answered }
    Word: string;           { what LastWord puts for the ID column }
    Heard: string;          { '<what> <field> row<row> #<ID of the record>' }
    Refuse: Boolean;        { MayToggle }
    procedure Hear(const AWhat: string; ACol, ARow: Integer);
  end;

  TDBGridFeaturesTest = class(TTestCase)
  private
    FForm: TFeatureForm;
    FRows: TDbRowsFixture;
    FImages: TTyVirtualImageList;
    FPictures: TTyImageCollection;
    FMoves: Integer;
    function Grid: TTyDBGrid;
    function ColOf(const AFieldName: string): Integer;
    function ID: Integer;
    procedure AddColumn(const AFieldName: string);
    procedure ClickAt(X, Y: Integer);
    procedure ClickCell(const AFieldName: string; ARow: Integer);
    { AAsTheSystem: Paint and all, which brings the grid up to date }
    function Paint(AAsTheSystem: Boolean = False): TBGRABitmap;
    procedure AssertRoom(const AWhen: string);
    function Cell(const AFieldName: string; ARow: Integer): string;
    procedure PutNull;
    procedure RefusePost(ADataSet: TDataSet);
    procedure NeedImages;
    function RedIn(const ARect: TRect): Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    { the footer band }
    procedure TestTheFooterShowsTheTotalOfTheApplication;
    procedure TestATotalNeedsNoAggregate;
    procedure TestNoNumberIsMadeUpFromTheWindow;
    procedure TestTheLastWordOnAFooterText;
    procedure TestTheFooterHasRoomOfItsOwn;
    { button columns }
    procedure TestAButtonIsHeardOnItsRecord;
    procedure TestAButtonAfterScrolling;
    procedure TestAButtonWhileARecordIsNew;
    procedure TestAButtonWhoseRecordIsNotReached;
    procedure TestAButtonWhenTheWindowMoves;
    procedure TestAButtonWhoseRecordIsLeftMeanwhile;
    { images }
    procedure TestAnImageColumnIsDrawn;
    procedure TestTheImageOfATitle;
    { sorting and grouping are the dataset's, #815 }
    procedure TestTheColumnsDoNotSortOrGroup;
    { a boolean field, #824 }
    procedure TestABooleanFieldIsDrawnAsACheckBox;
    procedure TestTheBoxOfACellThatCannotBeEdited;
    procedure TestTheWordsOfABooleanColumn;
    procedure TestWhatElseABooleanColumnShows;
    procedure TestTheWidthOfABooleanColumn;
    { check boxes and ratings }
    procedure TestACheckBoxIsHeard;
    procedure TestARatingIsHeard;
  end;

implementation

uses
  test.db.edits, test.db.grid.nav;

const
  { as the designer writes it }
  CForm =
    'object FeatureForm: TFeatureForm'#10 +
    '  Left = 0'#10'  Top = 0'#10'  Width = 700'#10'  Height = 500'#10 +
    '  object Grid: TTyDBGrid'#10 +
    '    Left = 0'#10'    Top = 0'#10'    Width = 600'#10'    Height = 300'#10 +
    '    Columns = <'#10 +
    '      item'#10'        FieldName = ''ID'''#10'        Width = 90'#10'      end'#10 +
    '      item'#10'        FieldName = ''Name'''#10'        CellDisplay = gcdButton'#10 +
    '        Width = 120'#10'      end'#10 +
    '      item'#10'        FieldName = ''Amount'''#10'        Width = 120'#10'      end'#10 +
    '      item'#10'        FieldName = ''Flag'''#10'        Width = 80'#10'      end>'#10 +
    '    OnColumnCalc = CalcTotal'#10 +
    '    OnGetFooterText = LastWord'#10 +
    '    OnCellButtonClick = ButtonClick'#10 +
    '    OnCanToggleCheck = MayToggle'#10 +
    '    OnCheckBoxChange = CheckChanged'#10 +
    '    OnRatingChange = RatingChanged'#10 +
    '    ShowFooter = True'#10 +
    '    FooterHeight = 30'#10 +
    '  end'#10 +
    'end'#10;

type
  { Painting, and where the parts of a cell are. }
  TPainted = class(TTyDBGrid);
  TPaintWindow = class(TCustomControl);

{ ------------------------------------------------------------------ the application ----- }

procedure TFeatureForm.CalcTotal(Sender: TObject; ACol: Integer; var AValue: Double;
  var AHandled: Boolean);
begin
  if Total = 0 then Exit;
  if Grid.Columns[ACol].FieldName <> 'Amount' then Exit;
  AskedFor := AskedFor + ' ' + Grid.Columns[ACol].FieldName;
  AValue := Total;
  AHandled := True;
end;

procedure TFeatureForm.LastWord(Sender: TObject; ACol: Integer; var AText: string);
begin
  if (Word <> '') and (Grid.Columns[ACol].FieldName = 'ID') then AText := Word;
end;

procedure TFeatureForm.Hear(const AWhat: string; ACol, ARow: Integer);
begin
  Heard := Trim(Heard + ' ' + Format('%s %s row%d #%s', [AWhat, Grid.Columns[ACol].FieldName, ARow,
    Grid.Columns[0].Field.AsString]));
end;

procedure TFeatureForm.ButtonClick(Sender: TObject; ACol, ARow: Integer);
begin
  Hear('button', ACol, ARow);
end;

procedure TFeatureForm.MayToggle(Sender: TObject; ACol, ARow: Integer; var AAllow: Boolean);
begin
  if Refuse then AAllow := False;
end;

procedure TFeatureForm.CheckChanged(Sender: TObject; ACol, ARow: Integer; AChecked: Boolean);
begin
  Hear('check ' + BoolToStr(AChecked, 'on', 'off'), ACol, ARow);
end;

procedure TFeatureForm.RatingChanged(Sender: TObject; ACol, ARow, AValue: Integer);
begin
  Hear('rating ' + IntToStr(AValue), ACol, ARow);
end;

{ ------------------------------------------------------------------------ the tests ----- }

procedure TDBGridFeaturesTest.SetUp;
var
  txt: TStringStream;
  bin: TMemoryStream;
begin
  NeedDBWidgetSet;
  FRows := NewRowsFixture(nil);
  FForm := TFeatureForm.CreateNew(nil);
  txt := TStringStream.Create(CForm);
  bin := TMemoryStream.Create;
  try
    LRSObjectTextToBinary(txt, bin);
    bin.Position := 0;
    bin.ReadComponent(FForm);
  finally
    bin.Free;
    txt.Free;
  end;
  FForm.Grid.Font.PixelsPerInch := 96;
  FForm.Grid.DataSource := FRows.Src;
  FForm.Show;
end;

procedure TDBGridFeaturesTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FRows);
  FreeAndNil(FImages);
  FreeAndNil(FPictures);
end;

function TDBGridFeaturesTest.Grid: TTyDBGrid;
begin
  Result := FForm.Grid;
end;

function TDBGridFeaturesTest.ColOf(const AFieldName: string): Integer;
begin
  Result := Grid.Columns.ColumnByFieldName(AFieldName).Index;
end;

function TDBGridFeaturesTest.ID: Integer;
begin
  Result := FRows.DS.FieldByName('ID').AsInteger;
end;

procedure TDBGridFeaturesTest.AddColumn(const AFieldName: string);
begin
  Grid.Columns.Add.FieldName := AFieldName;
end;

procedure TDBGridFeaturesTest.ClickAt(X, Y: Integer);
var
  pos: PtrInt;
begin
  pos := PtrInt((Y shl 16) or (X and $FFFF));
  { a press the program refuses ends in an exception; the release comes all the same }
  try
    Grid.Perform(LM_LBUTTONDOWN, MK_LBUTTON, pos);
  except
    on EDatabaseError do ;
  end;
  Grid.Perform(LM_LBUTTONUP, 0, pos);
end;

procedure TDBGridFeaturesTest.ClickCell(const AFieldName: string; ARow: Integer);
var
  r: TRect;
begin
  r := Grid.CellRect(ColOf(AFieldName), ARow);
  AssertFalse('setup: the cell is on screen', IsRectEmpty(r));
  ClickAt((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
end;

function TDBGridFeaturesTest.Paint(AAsTheSystem: Boolean): TBGRABitmap;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(Grid.Width, Grid.Height);
    if AAsTheSystem then
      TPaintWindow(TCustomControl(Grid)).PaintWindow(bmp.Canvas.Handle)
    else
      TPainted(Grid).RenderTo(bmp.Canvas, Rect(0, 0, Grid.Width, Grid.Height),
        Grid.Font.PixelsPerInch);
    Result := TBGRABitmap.Create(bmp);
  finally
    bmp.Free;
  end;
end;

{ --------------------------------------------------------------------- the footer ------- }

{ Is there writing in ARect, on a ground of one colour? }
function IsWritten(ABitmap: TBGRABitmap; const ARect: TRect): Boolean;
var
  x, y: Integer;
  ground: TBGRAPixel;
begin
  ground := ABitmap.GetPixel(ARect.Left, ARect.Top);
  for y := ARect.Top to ARect.Bottom - 1 do
    for x := ARect.Left to ARect.Right - 1 do
      if ABitmap.GetPixel(x, y) <> ground then Exit(True);
  Result := False;
end;

{ Is ARect the same in both? }
function Same(A, B: TBGRABitmap; const ARect: TRect): Boolean;
var
  x, y: Integer;
begin
  for y := ARect.Top to ARect.Bottom - 1 do
    for x := ARect.Left to ARect.Right - 1 do
      if A.GetPixel(x, y) <> B.GetPixel(x, y) then Exit(False);
  Result := True;
end;

procedure TDBGridFeaturesTest.TestTheFooterShowsTheTotalOfTheApplication;
var
  shot: TBGRABitmap;
  c, others: TRect;
  col: Integer;
begin
  col := ColOf('Amount');
  Grid.Columns[col].Aggregate := gagSum;
  Grid.Columns[col].AggregateFormat := '"All: "0.00';
  FForm.Total := 1025;
  shot := Paint;
  try
    AssertEquals('it was asked', ' Amount', FForm.AskedFor);
    c := Grid.CellRect(col, 0);
    c := Rect(c.Left + 2, Grid.Height - 26, c.Right - 2, Grid.Height - 4);
    AssertTrue('the total is written in the band', IsWritten(shot, c));
    others := Grid.CellRect(ColOf('Name'), 0);
    others := Rect(others.Left + 2, Grid.Height - 26, others.Right - 2, Grid.Height - 4);
    AssertFalse('nothing under the names', IsWritten(shot, others));
  finally
    shot.Free;
  end;
  AssertEquals('the text', Format('All: %.2f', [1025.0]), Grid.FooterText(col));
end;

{ docs/controls/dbgrid.md: OnColumnCalc gives the value -- it does not ask for an Aggregate. }
procedure TDBGridFeaturesTest.TestATotalNeedsNoAggregate;
begin
  FForm.Total := 12.5;
  AssertEquals('the value', FormatFloat('0.##', 12.5), Grid.FooterText(ColOf('Amount')));
  Grid.Columns[ColOf('Amount')].AggregateFormat := '0.000';
  AssertEquals('in its format', FormatFloat('0.000', 12.5), Grid.FooterText(ColOf('Amount')));
end;

{ The rows of the grid are the records on screen. What they add up to, or how many they are,
  says nothing of the dataset. }
procedure TDBGridFeaturesTest.TestNoNumberIsMadeUpFromTheWindow;
var
  kind: TTyGridAggregate;
  what: string;
begin
  for kind in TTyGridAggregate do
  begin
    Grid.Columns[ColOf('Amount')].Aggregate := kind;
    WriteStr(what, kind);
    AssertEquals(what, '', Grid.FooterText(ColOf('Amount')));
  end;
end;

procedure TDBGridFeaturesTest.TestTheLastWordOnAFooterText;
begin
  FForm.Word := '40 records';
  AssertEquals('a column with no total', '40 records', Grid.FooterText(ColOf('ID')));
  Grid.Columns[ColOf('ID')].Aggregate := gagCount;
  AssertEquals('and one with an Aggregate', '40 records', Grid.FooterText(ColOf('ID')));
end;

{ The rows end above the band, a page is the rows there are, and the bar counts records. }
procedure TDBGridFeaturesTest.AssertRoom(const AWhen: string);
var
  last: TRect;
  rowH, top, start: Integer;
begin
  last := Grid.CellRect(0, Grid.RowCount - 1);
  rowH := last.Bottom - last.Top;
  top := Grid.Height;
  if Grid.ShowFooter then
    top := top - MulDiv(Grid.FooterHeight, Grid.Font.PixelsPerInch, 96);
  AssertTrue(AWhen + ': rows', Grid.RowCount > 3);
  AssertTrue(Format('%s: the last row ends at %d, the band begins at %d',
    [AWhen, last.Bottom, top]), last.Bottom <= top);
  AssertTrue(AWhen + ': there is no room for one more', last.Bottom + rowH > top);
  AssertEquals(AWhen + ': the records read', Grid.RowCount, Grid.DataLink.BufferCount);
  AssertTrue(AWhen + ': the bar', Grid.VScrollBar.Visible);
  AssertEquals(AWhen + ': its page', Grid.RowCount, Grid.VScrollBar.PageSize);
  AssertEquals(AWhen + ': its end', CFixRowCount - 1, Grid.VScrollBar.Max);
  FRows.DS.First;
  start := ID;
  Grid.Perform(CN_KEYDOWN, VK_NEXT, 0);
  AssertEquals(AWhen + ': PgDn', start + Grid.RowCount, ID);
  FRows.DS.Last;
  AssertEquals(AWhen + ': the last record is in the last row', Grid.RowCount - 1, Grid.Row);
  FRows.DS.First;
end;

procedure TDBGridFeaturesTest.TestTheFooterHasRoomOfItsOwn;
var
  withIt, without: Integer;
begin
  AssertRoom('from the form');
  withIt := Grid.RowCount;
  Grid.ShowFooter := False;
  AssertRoom('off');
  without := Grid.RowCount;
  AssertTrue('the band took a row at least', withIt < without);
  Grid.ShowFooter := True;
  AssertRoom('on again');
  AssertEquals('as before', withIt, Grid.RowCount);
  Grid.FooterHeight := 80;
  AssertRoom('higher');
  AssertTrue('fewer rows', Grid.RowCount < withIt);
  Grid.FooterHeight := 30;
  Grid.Font.PixelsPerInch := 144;
  AssertRoom('at 150%');
end;

{ -------------------------------------------------------------------------- buttons ----- }

procedure TDBGridFeaturesTest.TestAButtonIsHeardOnItsRecord;
begin
  ClickCell('Name', 0);
  AssertEquals('of the current record', 'button Name row0 #1', FForm.Heard);
  FForm.Heard := '';
  ClickCell('Name', 4);
  AssertEquals('of another one', 'button Name row4 #5', FForm.Heard);
  AssertEquals('which is current now', 5, ID);
  FForm.Heard := '';
  ClickCell('Amount', 2);
  AssertEquals('no button there', '', FForm.Heard);
end;

procedure TDBGridFeaturesTest.TestAButtonAfterScrolling;
var
  first: Integer;
begin
  FRows.DS.RecNo := 25;
  first := 25 - Grid.Row;
  AssertTrue('setup: scrolled', first > 1);
  ClickCell('Name', 0);
  AssertEquals('the first row', Format('button Name row0 #%d', [first]), FForm.Heard);
  FForm.Heard := '';
  ClickCell('Name', 3);
  AssertEquals('further down', Format('button Name row3 #%d', [first + 3]), FForm.Heard);
end;

{ An untouched new record goes when another one is pressed, and the rows below it move up. }
procedure TDBGridFeaturesTest.TestAButtonWhileARecordIsNew;
var
  typed, few: Boolean;
  i, row, want: Integer;
begin
  for i := 0 to 3 do
    for row := 0 to 8 do
    begin
      typed := Odd(i);
      few := i > 1;                    { then the last row goes with the new record }
      TearDown;
      SetUp;
      if few then
      begin
        while FRows.DS.RecordCount > 8 do
        begin
          FRows.DS.Last;
          FRows.DS.Delete;
        end;
        FRows.DS.First;
      end;
      FRows.DS.MoveBy(3);
      FRows.DS.Insert;                 { in row 3, before record 4 }
      if typed then FRows.DS.FieldByName('Name').AsString := 'new';
      if row = 3 then
      begin
        ClickCell('Name', row);
        AssertEquals('its own', 'button Name row3 #', FForm.Heard);
        Continue;
      end;
      want := row + 1;
      if row > 3 then want := row;
      ClickCell('Name', row);
      AssertEquals(Format('%s, %s, row %d', [BoolToStr(typed, 'typed', 'untouched'),
        BoolToStr(few, 'nine rows', 'more than fit'), row]),
        Format('button Name row%d #%d', [Grid.Row, want]), FForm.Heard);
      AssertEquals('the record', want, ID);
    end;
end;

procedure TDBGridFeaturesTest.RefusePost(ADataSet: TDataSet);
begin
  DatabaseError('not like this');
end;

function NewMarkless: TDataSet;
begin
  Result := TMarklessDataSet.Create(nil);
  Result.FieldDefs.Add('ID', ftInteger);
  Result.FieldDefs.Add('Name', ftString, 20);
  TMarklessDataSet(Result).CreateTable;
  Result.Open;
  while Result.RecordCount < 40 do
    Result.AppendRecord([Result.RecordCount + 1, 'n']);
  Result.First;
end;

{ The record in edit cannot be left: the button of another one was not reached. In a table without
  bookmarks, too, where a record is known by its row. }
procedure TDBGridFeaturesTest.TestAButtonWhoseRecordIsNotReached;
var
  table, row: Integer;
  what: string;
  data: TDataSet;
  before, held: TBGRABitmap;
  r: TRect;
  pos: PtrInt;
begin
  for table := 0 to 1 do
  begin
    TearDown;
    SetUp;
    what := Format('table %d: ', [table]);
    data := FRows.DS;
    if table = 1 then data := NewMarkless;
    before := nil;
    held := nil;
    try
      FRows.Src.DataSet := data;
      data.BeforePost := @RefusePost;
      data.Edit;
      data.FieldByName('Name').AsString := 'changed';
      before := Paint;
      r := Grid.CellRect(ColOf('Name'), 4);
      pos := PtrInt((((r.Top + r.Bottom) div 2) shl 16) or ((r.Left + r.Right) div 2));
      try
        Grid.Perform(LM_LBUTTONDOWN, MK_LBUTTON, pos);
        Fail(what + 'setup: it is refused');
      except
        on EDatabaseError do ;
      end;
      held := Paint;
      for row := 0 to Grid.RowCount - 1 do
        AssertTrue(what + Format('the button in row %d does not look held down', [row]),
          Same(before, held, Grid.CellRect(ColOf('Name'), row)));
      Grid.Perform(LM_LBUTTONUP, 0, pos);
      AssertEquals(what + 'setup: still there', 1, data.FieldByName('ID').AsInteger);
      AssertEquals(what + 'nothing was heard', '', FForm.Heard);
      data.Cancel;
      ClickCell('Name', 4);
      AssertEquals(what + 'the next click', 'button Name row4 #5', FForm.Heard);
    finally
      held.Free;
      before.Free;
      FRows.Src.DataSet := nil;
      if table = 1 then data.Free;
    end;
  end;
end;

{ The program goes to another record while the button is held down, or deletes this one: nobody has
  pressed the button of the record that is current then. In a table whose bookmarks are the records,
  one where they are places, and one that has none. }
procedure TDBGridFeaturesTest.TestAButtonWhoseRecordIsLeftMeanwhile;
var
  table, way, row: Integer;
  seen: Boolean;
  what, want: string;
  data: TDataSet;
  held, after: TBGRABitmap;
  src: TDataSource;
  r: TRect;
  pos: PtrInt;
begin
  for table := 0 to 2 do
    for way := 0 to 7 do
      for seen := False to True do
      begin
        TearDown;
        SetUp;
        WriteStr(what, 'table ', table, ', way ', way, ', painted ', seen, ': ');
        data := nil;
        held := nil;
        after := nil;
        src := TDataSource.Create(nil);
        try
          case table of
            1: data := NewTableOfKind(tkMem, 40);
            2: data := NewMarkless;
          else
            data := FRows.DS;
          end;
          data.First;
          src.DataSet := data;
          Grid.DataSource := src;
          Paint(True).Free;
          r := Grid.CellRect(ColOf('Name'), 2);
          pos := PtrInt((((r.Top + r.Bottom) div 2) shl 16) or ((r.Left + r.Right) div 2));
          Grid.Perform(LM_LBUTTONDOWN, MK_LBUTTON, pos);
          AssertEquals(what + 'setup: the record', 3, data.FieldByName('ID').AsInteger);
          want := '';
          case way of
            0: want := 'button Name row2 #3';
            1: data.Next;
            2: Grid.Perform(CN_KEYDOWN, VK_DOWN, 0);
            3: data.First;
            4: data.RecNo := 30;
            5: data.Delete;
            6:
              begin
                data.DisableControls;
                data.Next;
              end;
            { and back }
            7:
              begin
                data.RecNo := 30;
                data.RecNo := 3;
                if table < 2 then want := Format('button Name row%d #3', [Grid.Row]);
              end;
          end;
          held := nil;
          if seen then
          begin
            Paint(True).Free;
            held := Paint;
          end;
          Grid.Perform(LM_LBUTTONUP, 0, pos);
          AssertEquals(what + 'what was heard', want, FForm.Heard);
          if way = 6 then data.EnableControls;
          { and none looked held down but the one that was }
          if (held <> nil) and (way <> 6) then
          begin
            after := Paint;
            for row := 0 to Grid.RowCount - 1 do
              AssertEquals(what + Format('the button in row %d is held down', [row]),
                (want <> '') and (row = Grid.Row),
                not Same(held, after, Grid.CellRect(ColOf('Name'), row)));
          end;
        finally
          FreeAndNil(held);
          FreeAndNil(after);
          Grid.DataSource := nil;
          src.Free;
          if data <> FRows.DS then data.Free;
        end;
      end;
end;

{ Another control on the dataset gets more records, or it had them and goes: the dataset moves the
  window of the grid and tells it nothing. Before the press, or while the button is held down,
  and the grid is painted meanwhile or not. }
procedure TDBGridFeaturesTest.TestAButtonWhenTheWindowMoves;
var
  way, start, row, want: Integer;
  between, fewer, seen: Boolean;
  what: string;
  room: TDataLink;
  r: TRect;
  pos: PtrInt;

  procedure MoveTheWindow;
  var
    was: Integer;
  begin
    was := Grid.DataLink.ActiveRecord;
    if fewer then room.DataSource := nil
    else begin
      room.BufferCount := 30;
      room.DataSource := FRows.Src;
    end;
    if Grid.DataLink.ActiveRecord <> was then Inc(FMoves);
    if seen then Paint(True).Free;
  end;

begin
  FMoves := 0;
  room := TDataLink.Create;
  try
    for way := 0 to 7 do
      for start := 0 to 3 do
        for row := 0 to 3 do
        begin
          between := way and 1 <> 0;
          fewer := way and 2 <> 0;
          seen := way and 4 <> 0;
          room.DataSource := nil;
          TearDown;
          SetUp;
          WriteStr(what, 'from row ', start, ', on row ', row, ', in between ', between, ', fewer ', fewer,
            ', painted ', seen, ': ');
          Grid.Height := 150;
          AssertEquals('setup: four rows', 4, Grid.RowCount);
          if fewer then
          begin
            room.BufferCount := 30;
            room.DataSource := FRows.Src;
          end;
          { on record 12 in row start }
          FRows.DS.First;
          FRows.DS.MoveBy(11 + 3 - start);
          FRows.DS.MoveBy(start - 3);
          Paint(True).Free;
          AssertEquals('setup: the row', start, Grid.Row);
          if not between then MoveTheWindow;
          { the record that is seen in that row }
          want := 12 - start + row;
          if seen and not between then want := 12 - Grid.Row + row;
          r := Grid.CellRect(ColOf('Name'), row);
          pos := PtrInt((((r.Top + r.Bottom) div 2) shl 16) or ((r.Left + r.Right) div 2));
          Grid.Perform(LM_LBUTTONDOWN, MK_LBUTTON, pos);
          if between then MoveTheWindow;
          Grid.Perform(LM_LBUTTONUP, 0, pos);
          AssertEquals(what + 'the record', want, ID);
          AssertEquals(what + 'its button', Format('button Name row%d #%d',
            [Grid.DataLink.ActiveRecord, want]), FForm.Heard);
          AssertEquals(what + 'and its row', Grid.DataLink.ActiveRecord, Grid.Row);
        end;
    AssertTrue('setup: it does move', FMoves > 60);
  finally
    room.Free;
  end;
end;

{ --------------------------------------------------------------------------- images ----- }

{ Image 0 'blue', image 1 'red'. }
procedure TDBGridFeaturesTest.NeedImages;
var
  src: TBGRABitmap;
begin
  FPictures := TTyImageCollection.Create(nil);
  src := TBGRABitmap.Create(16, 16, BGRA(0, 0, 255, 255));
  try
    FPictures.AddBitmap('blue', src);
    src.Fill(BGRA(255, 0, 0, 255));
    FPictures.AddBitmap('red', src);
  finally
    src.Free;
  end;
  FImages := TTyVirtualImageList.Create(nil);
  FImages.Collection := FPictures;
  FImages.Names.Add('blue');
  FImages.Names.Add('red');
  Grid.Images := FImages;
end;

function TDBGridFeaturesTest.RedIn(const ARect: TRect): Integer;
var
  shot: TBGRABitmap;
  x, y: Integer;
  px: TBGRAPixel;
begin
  Result := 0;
  shot := Paint;
  try
    for y := ARect.Top to ARect.Bottom - 1 do
      for x := ARect.Left to ARect.Right - 1 do
      begin
        px := shot.GetPixel(x, y);
        if (px.red > 200) and (px.green < 60) and (px.blue < 60) then Inc(Result);
      end;
  finally
    shot.Free;
  end;
end;

procedure TDBGridFeaturesTest.TestAnImageColumnIsDrawn;
var
  col: Integer;
begin
  NeedImages;
  col := ColOf('ID');
  Grid.Columns[col].CellDisplay := gcdImage;
  AssertTrue('record 1 has image 1', RedIn(Grid.CellRect(col, 0)) > 50);
  AssertEquals('the list has no image 2', 0, RedIn(Grid.CellRect(col, 1)));
  { the image goes with the record }
  FRows.DS.MoveBy(Grid.RowCount);
  AssertEquals('scrolled', 0, RedIn(Grid.CellRect(col, 0)));
  { and the grid forgets a list that is freed }
  FreeAndNil(FImages);
  FRows.DS.First;
  AssertEquals('no list', 0, RedIn(Grid.CellRect(col, 0)));
end;

procedure TDBGridFeaturesTest.TestTheImageOfATitle;
var
  c: TTyDBGridColumn;
  r: TRect;
begin
  c := Grid.Columns[ColOf('Amount')];
  r := Grid.CellRect(c.Index, 0);
  r := Rect(r.Left, 0, r.Right, r.Top);
  c.ImageName := 'red';                { before there is a list, as a form file may have it }
  NeedImages;
  AssertTrue('by its name', RedIn(r) > 50);
  AssertEquals('which is this one', 1, c.ImageIndex);
  c.ImageIndex := 0;
  AssertEquals('the other one', 0, RedIn(r));
  c.ImageIndex := 1;
  AssertTrue('by its place', RedIn(r) > 50);
  c.ImageIndex := -1;
  AssertEquals('none', 0, RedIn(r));
end;

{ ------------------------------------------------------------- sorting and grouping ----- }

{ A column has what every grid column has, and a form file may hold it: nothing comes of it. A
  GroupIndex painted the headings of groups over the records. }
procedure TDBGridFeaturesTest.TestTheColumnsDoNotSortOrGroup;
var
  what, i, n: Integer;
  plain, shot: TBGRABitmap;
  c: TTyDBGridColumn;
begin
  FForm.ActiveControl := nil;
  plain := Paint;
  try
    for what := 0 to 4 do
    begin
      TearDown;
      SetUp;
      FForm.ActiveControl := nil;
      c := Grid.Columns[ColOf('Flag')];
      case what of
        0: c.GroupIndex := 0;
        1: c.GroupDirection := sdDescending;
        2: c.GroupInterval := giFirstLetter;
        3: c.SortKind := gskNumber;
        4: Grid.GroupByColumns([ColOf('Name'), ColOf('Flag')]);
      end;
      shot := Paint;
      try
        n := 0;
        for i := 0 to plain.NbPixels - 1 do
          if (plain.Data + i)^ <> (shot.Data + i)^ then Inc(n);
        AssertEquals(Format('%d: pixels that changed', [what]), 0, n);
      finally
        shot.Free;
      end;
      AssertEquals(Format('%d: groups', [what]), 0, Grid.GroupCount);
      ClickCell('Amount', 5);
      AssertEquals(Format('%d: the sixth row is the sixth record', [what]), 6, ID);
    end;
  finally
    plain.Free;
  end;
end;

{ -------------------------------------------------------- the box of a boolean field ----- }

{ The cell of ARow in column AFieldName, as it is painted: 'text', 'nothing', or how much there is
  in the box ('box on', 'box off', 'box half'), read off what is painted around the middle. }
function TDBGridFeaturesTest.Cell(const AFieldName: string; ARow: Integer): string;
var
  shot: TBGRABitmap;
  r, b: TRect;
  mark: TBGRAPixel;
  x, y, n, marks, across: Integer;
  ground: TBGRAPixel;

  { is there a line of one colour all along that side of the box? }
  function Side(X1, Y1, X2, Y2: Integer): Boolean;
  var
    i, len: Integer;
  begin
    Result := True;
    len := Max(X2 - X1, Y2 - Y1);
    for i := 3 to len - 3 do
      if shot.GetPixel(X1 + (X2 - X1) * i div len, Y1 + (Y2 - Y1) * i div len) = ground then Result := False;
  end;

begin
  r := Grid.CellRect(ColOf(AFieldName), ARow);
  { 14 px in the middle }
  b.Left := (r.Left + r.Right) div 2 - 7;
  b.Top := (r.Top + r.Bottom) div 2 - 7;
  b.Right := b.Left + 14;
  b.Bottom := b.Top + 14;
  shot := Paint;
  try
    ground := shot.GetPixel(r.Left + 3, r.Top + 3);
    if not (Side(b.Left, b.Top, b.Right, b.Top) and Side(b.Left, b.Bottom - 1, b.Right, b.Bottom - 1)
      and Side(b.Left, b.Top, b.Left, b.Bottom) and Side(b.Right - 1, b.Top, b.Right - 1, b.Bottom)) then
    begin
      Inc(r.Left, 3);
      Inc(r.Top, 3);
      Dec(r.Right, 3);
      Dec(r.Bottom, 3);
      if IsWritten(shot, r) then Exit('text') else Exit('nothing');
    end;
    { the mark: what differs from the colour just inside the corner }
    mark := shot.GetPixel(b.Left + 3, b.Top + 3);
    marks := 0;
    across := 0;
    for y := b.Top + 3 to b.Bottom - 4 do
    begin
      n := 0;
      for x := b.Left + 3 to b.Right - 4 do
        if shot.GetPixel(x, y) <> mark then Inc(n);
      Inc(marks, n);
      if n > 0 then Inc(across);
    end;
    if marks = 0 then Result := 'box off'
    else if across <= 3 then Result := 'box half'      { a dash }
    else Result := 'box on';
  finally
    shot.Free;
  end;
end;

{ Record 1 has True, 2 has False, 3 nothing. The current record is another one, whose cell has a
  ground of its own. }
procedure TDBGridFeaturesTest.PutNull;
begin
  FRows.DS.RecNo := 3;
  FRows.DS.Edit;
  FRows.DS.FieldByName('Flag').Clear;
  FRows.DS.Post;
  FRows.DS.RecNo := 5;
end;

procedure TDBGridFeaturesTest.TestABooleanFieldIsDrawnAsACheckBox;
begin
  PutNull;
  AssertEquals('True', 'box on', Cell('Flag', 0));
  AssertEquals('False', 'box off', Cell('Flag', 1));
  AssertEquals('NULL', 'box half', Cell('Flag', 2));
  AssertEquals('setup: a number has none', 'text', Cell('Amount', 0));
  { a click, and the space bar }
  ClickCell('Flag', 1);
  AssertEquals('a click', 'check on Flag row1 #2', FForm.Heard);
  FRows.DS.Post;
  FRows.DS.RecNo := 5;
  AssertEquals('is seen', 'box on', Cell('Flag', 1));
  FRows.DS.RecNo := 2;
  FForm.Heard := '';
  Grid.SelectedIndex := ColOf('Flag');
  Grid.Perform(CN_KEYDOWN, VK_SPACE, 0);
  AssertEquals('the space bar', 'check off Flag row1 #2', FForm.Heard);
  FRows.DS.Post;
  FRows.DS.RecNo := 5;
  AssertEquals('is seen too', 'box off', Cell('Flag', 1));
  { of a grid that is asked not to }
  Grid.OptionsExtra := Grid.OptionsExtra - [dgeCheckboxColumn];
  AssertEquals('as text', 'text', Cell('Flag', 0));
end;

procedure TDBGridFeaturesTest.TestTheBoxOfACellThatCannotBeEdited;
var
  way: Integer;
  what: string;
begin
  for way := 0 to 3 do
  begin
    TearDown;
    SetUp;
    PutNull;
    what := Format('way %d: ', [way]);
    case way of
      0: Grid.ReadOnly := True;
      1: Grid.Columns[ColOf('Flag')].ReadOnly := True;
      2: Grid.Options := Grid.Options - [dgEditing];
      3: FRows.DS.FieldByName('Flag').ReadOnly := True;
    end;
    AssertEquals(what + 'True', 'box on', Cell('Flag', 0));
    AssertEquals(what + 'False', 'box off', Cell('Flag', 1));
    AssertEquals(what + 'NULL', 'box half', Cell('Flag', 2));
    ClickCell('Flag', 1);
    Grid.Perform(CN_KEYDOWN, VK_SPACE, 0);
    AssertEquals(what + 'nothing changes', '', FForm.Heard);
    AssertFalse(what + 'nor does the field', FRows.DS.FieldByName('Flag').AsBoolean);
    AssertTrue(what + 'and no record is in edit', FRows.DS.State = dsBrowse);
  end;
end;

{ ValueChecked and ValueUnchecked are for other fields. A boolean one is what it is, and a column
  of theirs has the box because its EditorKind says so. }
procedure TDBGridFeaturesTest.TestTheWordsOfABooleanColumn;
begin
  PutNull;
  with Grid.Columns[ColOf('Flag')] do
  begin
    ValueChecked := 'Y';
    ValueUnchecked := 'N';
  end;
  AssertEquals('True', 'box on', Cell('Flag', 0));
  AssertEquals('False', 'box off', Cell('Flag', 1));
  AssertEquals('NULL', 'box half', Cell('Flag', 2));
  ClickCell('Flag', 1);
  AssertTrue('on', FRows.DS.FieldByName('Flag').AsBoolean);
  ClickCell('Flag', 1);
  AssertFalse('and off', FRows.DS.FieldByName('Flag').AsBoolean);
  AssertFalse('which is not nothing', FRows.DS.FieldByName('Flag').IsNull);
  FRows.DS.Cancel;
  { a field of words }
  with Grid.Columns[ColOf('Amount')] do
  begin
    EditorKind := gekCheckBox;
    ValueChecked := FRows.DS.FieldByName('Amount').DisplayText;
    ReadOnly := True;
  end;
  AssertEquals('setup: record 2', 2, ID);
  FRows.DS.RecNo := 5;
  AssertEquals('the word', 'box on', Cell('Amount', 1));
  AssertEquals('another one', 'box off', Cell('Amount', 0));
end;

{ A CellDisplay that is set says how the cell looks; it is still a box to click. }
procedure TDBGridFeaturesTest.TestWhatElseABooleanColumnShows;
var
  c: TTyDBGridColumn;
begin
  FRows.DS.RecNo := 5;
  NeedImages;
  c := Grid.Columns[ColOf('Flag')];
  c.EditorKind := gekText;
  AssertEquals('an editor is not what is drawn', 'box on', Cell('Flag', 0));
  c.CellDisplay := gcdImage;
  AssertTrue('image 1', RedIn(Grid.CellRect(c.Index, 0)) > 50);
  AssertEquals('False has none', 'nothing', Cell('Flag', 1));
  ClickCell('Flag', 1);
  AssertEquals('it is clicked like the box', 'check on Flag row1 #2', FForm.Heard);
  FRows.DS.Post;
  FRows.DS.RecNo := 5;
  AssertTrue('and shows it', RedIn(Grid.CellRect(c.Index, 1)) > 50);
  { the kind of the editor, said again: still the image alone }
  c.EditorKind := gekCheckBox;
  AssertEquals('no box around it', 'nothing', Cell('Flag', 3));
  { gcdText is what a column has anyhow }
  c.CellDisplay := gcdText;
  AssertEquals('and the box', 'box on', Cell('Flag', 0));
end;

{ Fitted to its content the box is whole, title or not. And the footer has its place under it. }
procedure TDBGridFeaturesTest.TestTheWidthOfABooleanColumn;
var
  titled: Boolean;
  col: Integer;
  r: TRect;
begin
  FRows.DS.RecNo := 5;
  col := ColOf('Flag');
  FForm.Total := 3;
  for titled := True downto False do
  begin
    if not titled then Grid.Options := Grid.Options - [dgTitles];
    Grid.AutoFitColumn(col);
    r := TPainted(Grid).CheckBoxRect(col, 0);
    AssertEquals('across', 14, r.Right - r.Left);
    AssertEquals(BoolToStr(titled, 'titled', 'alone'), 'box on', Cell('Flag', 0));
    AssertTrue('the last one is above the band', Grid.CellRect(col, Grid.RowCount - 1).Bottom
      <= Grid.Height - Grid.FooterHeight);
    AssertEquals('and there', BoolToStr(Odd(Grid.RowCount), 'box on', 'box off'),
      Cell('Flag', Grid.RowCount - 1));
  end;
end;

{ ------------------------------------------------------------- check boxes, ratings ----- }

procedure TDBGridFeaturesTest.TestACheckBoxIsHeard;
var
  r: TRect;
begin
  r := TPainted(Grid).CheckBoxRect(ColOf('Flag'), 3);
  FForm.Refuse := True;
  ClickAt((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
  AssertEquals('refused', '', FForm.Heard);
  AssertFalse('and as it was', FRows.DS.FieldByName('Flag').AsBoolean);
  FRows.DS.First;
  FForm.Refuse := False;
  ClickAt((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
  AssertEquals('heard on its record', 'check on Flag row3 #4', FForm.Heard);
  AssertTrue('the field has it', FRows.DS.FieldByName('Flag').AsBoolean);
end;

procedure TDBGridFeaturesTest.TestARatingIsHeard;
var
  r: TRect;
begin
  with Grid.Columns[ColOf('Amount')] do
  begin
    EditorKind := gekRating;
    CellDisplay := gcdRating;
  end;
  r := TPainted(Grid).RatingStarRect(ColOf('Amount'), 2, 3);
  AssertFalse('setup: a star', IsRectEmpty(r));
  ClickAt((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
  AssertEquals('heard on its record', 'rating 3 Amount row2 #3', FForm.Heard);
  AssertEquals('the field has it', 3, FRows.DS.FieldByName('Amount').AsFloat, 0);
  { a source that puts no record in edit by itself: nothing is changed, and nothing is said }
  FRows.DS.Cancel;
  FForm.Heard := '';
  FRows.Src.AutoEdit := False;
  ClickAt((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
  AssertEquals('it stays', FixRowAmount(3), FRows.DS.FieldByName('Amount').AsFloat, 0);
  AssertEquals('not heard', '', FForm.Heard);
  Grid.Perform(CN_CHAR, Ord('3'), 0);
  AssertEquals('nor when it is typed', '', FForm.Heard);
  FRows.Src.AutoEdit := True;
  Grid.Perform(CN_CHAR, Ord('4'), 0);
  AssertEquals('typed', 'rating 4 Amount row2 #3', FForm.Heard);
  { the one it has: there is nothing to write, and no record to put in edit }
  FRows.DS.Post;
  FForm.Heard := '';
  Grid.Perform(CN_CHAR, Ord('4'), 0);
  AssertTrue('typed again', FRows.DS.State = dsBrowse);
  r := TPainted(Grid).RatingStarRect(ColOf('Amount'), 2, 4);
  ClickAt((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
  AssertTrue('clicked again', FRows.DS.State = dsBrowse);
  AssertEquals('not heard', '', FForm.Heard);
end;

initialization
  RegisterTest(TDBGridFeaturesTest);
end.
