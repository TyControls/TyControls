unit test.grid.scaling;
{ A grid whose window goes to a monitor with another scaling. What the 4.0 line tests in
  test.grid.hooks and 3.0 has too.

    TGridEditorScaleTest       #739  an open cell editor covers its cell
    TGridScrollScaleTest       #756  a scrolled grid shows the same first row and column }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, LCLType,
  fpcunit, testregistry,
  tyControls.Types, tyControls.Controller, tyControls.BuiltinThemes, tyControls.Base,
  tyControls.Panel, tyControls.Columns, tyControls.Edit,
  tyControls.ComboBox, tyControls.DateTimePicker,
  tyControls.TrackBar, tyControls.Memo,
  tyControls.Grid.Layout, tyControls.Grid;

type
  { A host editor. }
  TProbeLink = class(TTyGridEditLink)
  public
    Edit: TTyEdit;
    function  CreateEditor(AParent: TWinControl; ACol, ARow: Integer): TWinControl; override;
    procedure SetBounds(const ARect: TRect); override;
    function  GetValue: string; override;
    procedure SetValue(const AValue: string); override;
    procedure FocusEditor; override;
    procedure ReleaseEditor; override;
  end;

  TPlacedGrid = class(TTyStringGrid)
  public
    { paints as the widgetset has it paint, by Paint }
    procedure PaintWindow_;
    { where the first row begins }
    function  RowsTop: Integer;
  end;

  TGridEditorScaleTest = class(TTestCase)
  private
    FForm: TForm;
    FPanel: TTyPanel;
    FTheme: TTyStyleController;
    FGrid: TPlacedGrid;
    FEdits: Integer;
    FLink: TProbeLink;
    { a grid with a column per editor kind (EditorKinds), on a panel on a form }
    procedure BuildForm;
    procedure DropForm;
    procedure GiveLink(Sender: TObject; ACol, ARow: Integer; var ALink: TTyGridEditLink);
    procedure HeightOf(Sender: TObject; ARow: Integer; var AHeight: Integer);
    { the form goes to another screen: AFrom and ATo in dots per inch }
    procedure ScaleForm(AFrom, ATo: Integer);
    procedure CheckRect(const AWhat: string; const AExpected, AGot: TRect);
    { what the open editor holds }
    function  Pending: string;
    { where cell (ACol, ARow), ARow > 0, is at APPI dots per inch }
    function  CellAt(ACol, ARow, APPI: Integer): TRect;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAnOpenEditorCoversItsCellAtEveryScaling;
    procedure TestAHostEditorCoversItsCellAtEveryScaling;
    procedure TestAnEditorOutOfViewWhileTheScalingChanges;
    procedure TestTheHostIsNotAskedForTheHeightsAgain;
  end;

  { A grid whose first row and column, bars and places can be read. }
  TScaleGrid = class(TTyStringGrid)
  public
    { what of the first row / column is scrolled away, and how large that is, px }
    procedure RowPart(out APart, AWhole: Integer);
    procedure ColPart(out APart, AWhole: Integer);
    procedure ScrollTo(AX, AY: Integer);
    function  OffsetX: Integer;
    function  OffsetY: Integer;
    function  MostX: Integer;
    function  MostY: Integer;
    procedure PaintNow;
    procedure BeginLoad;
    procedure EndLoad;
    function  BodyWidth: Integer;
    function  BodyHeight: Integer;
    function  FrozenH: Integer;
    { the first row and column that show whole, from the end }
    function  LastWholeRow: Integer;
    function  LastWholeCol: Integer;
    function  IsWhole(ACol, ARow: Integer): Boolean;
    { what is free between the cell and the end of the body, px }
    procedure SpaceAfter(ACol, ARow: Integer; out AAcross, ADown: Integer);
  end;

  TScaleHeights = (shAlike, shStored, shAsked);

  { #756: a scrolled grid shows the same first row and column after a change of the scale. }
  TGridScrollScaleTest = class(TTestCase)
  private
    FForm: TForm;
    FPanel: TTyPanel;
    FGrid: TScaleGrid;
    FMoves: Integer;
    FAsked: Integer;
    procedure CountMove(Sender: TObject);
    procedure HeightOf(Sender: TObject; ARow: Integer; var AHeight: Integer);
    { a grid of 400 rows and 30 columns of different widths on a panel on a form }
    procedure Build(AHeights: TScaleHeights; ARtl, AFrozen: Boolean);
    procedure Drop;
    procedure ScaleForm(AFrom, ATo: Integer);
    { the bars agree with the grid }
    procedure CheckBars(const AMsg: string);
    { ARow and ACol are the first, and the same part of them is scrolled away as when it was
      ARowPart of ARowWhole, to a pixel }
    procedure CheckFirst(const AMsg: string; ARow, ACol, ARowPart, ARowWhole, AColPart,
      AColWhole, ASlack: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheFirstRowAndColumnStay;
    procedure TestTheyStayWhenItIsPaintedInBetween;
    procedure TestThePixelsAtTheEdgesOfARowAndAColumn;
    procedure TestTheEndStaysTheEndInAGridThatFollowsItsParent;
    procedure TestAGridThatKeepsItsSizeGetsItsBarsRight;
    procedure TestScalingALoadingAndAHiddenGrid;
    procedure TestTopLeftChangedOnlyWhenItDid;
    procedure TestTheEventWaitsAndTheGridMayGo;
    procedure TestTheEditorStaysOnItsCell;
    procedure TestTheEditedCellStaysInViewWhereLessFits;
    procedure TestEveryRowThatWasInViewIsWhole;
    procedure TestTheEditedCellMovesNothingInAGridThatGrows;
    procedure TestTheEditedCellAtTheEdgeCountsAsWhole;
    procedure TestAnEditedCellThatWasNotInViewIsLeft;
    procedure TestAColumnMovedInBetweenIsNotFollowed;
    procedure TestAScrollInBetweenCounts;
    procedure TestAPaintedClampCounts;
    procedure TestContentThatChangedInBetweenCounts;
    procedure TestColumnsThatFillTheGrid;
  end;

implementation

uses
  Math;

const
  EditorKinds: array[0..10] of TTyGridEditorKind = (gekText, gekNumeric, gekPassword, gekSpin,
    gekSlider, gekMemo, gekMask, gekCalculator, gekPickList, gekDate, gekTime);

type
  TCtlCrack = class(TControl);

{ ---- TProbeLink ---- }

function TProbeLink.CreateEditor(AParent: TWinControl; ACol, ARow: Integer): TWinControl;
begin
  Edit := TTyEdit.Create(nil);
  Edit.Parent := AParent;
  Result := Edit;
end;

procedure TProbeLink.SetBounds(const ARect: TRect);
begin
  Edit.BoundsRect := ARect;
end;

function TProbeLink.GetValue: string;
begin
  Result := Edit.Text;
end;

procedure TProbeLink.SetValue(const AValue: string);
begin
  Edit.Text := AValue;
end;

procedure TProbeLink.FocusEditor;
begin
end;

procedure TProbeLink.ReleaseEditor;
begin
  FreeAndNil(Edit);
end;

{ ---- TPlacedGrid ---- }

procedure TPlacedGrid.PaintWindow_;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(Width, Height);
    PaintWindow(bmp.Canvas.Handle);
  finally
    bmp.Free;
  end;
end;

function TPlacedGrid.RowsTop: Integer;
begin
  Result := FrozenHeightPx;
end;

{ ---- #739: the scaling changes while an editor is open ---- }

procedure TGridEditorScaleTest.SetUp;
begin
  FEdits := 0;
end;

procedure TGridEditorScaleTest.TearDown;
begin
  DropForm;
  FreeAndNil(FLink);
end;

procedure TGridEditorScaleTest.GiveLink(Sender: TObject; ACol, ARow: Integer;
  var ALink: TTyGridEditLink);
begin
  if FLink = nil then FLink := TProbeLink.Create;
  ALink := FLink;
end;

function TGridEditorScaleTest.Pending: string;
var
  ed: TWinControl;
begin
  ed := FGrid.InplaceEditor;
  if ed is TTyTrackBar then Result := IntToStr(TTyTrackBar(ed).Position)
  else if ed is TTyDateTimePicker then
    Result := FormatDateTime('yyyymmddhhnn', TTyDateTimePicker(ed).DateTime)
  else if ed is TTyComboBox then Result := IntToStr(TTyComboBox(ed).ItemIndex)
  else Result := TCtlCrack(TControl(ed)).Text;
end;

procedure TGridEditorScaleTest.HeightOf(Sender: TObject; ARow: Integer; var AHeight: Integer);
begin
  Inc(FEdits);
  AHeight := 20 + 10 * (ARow mod 3);
end;

procedure TGridEditorScaleTest.ScaleForm(AFrom, ATo: Integer);
begin
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, FForm.Width,
    MulDiv(FForm.Width, ATo, AFrom));
end;

procedure TGridEditorScaleTest.CheckRect(const AWhat: string; const AExpected, AGot: TRect);
begin
  AssertEquals(AWhat, Format('%d,%d,%d,%d', [AExpected.Left, AExpected.Top, AExpected.Right,
    AExpected.Bottom]), Format('%d,%d,%d,%d', [AGot.Left, AGot.Top, AGot.Right, AGot.Bottom]));
end;

procedure TGridEditorScaleTest.DropForm;
begin
  FreeAndNil(FForm);
  FreeAndNil(FTheme);
  FGrid := nil;
  FPanel := nil;
end;

procedure TGridEditorScaleTest.BuildForm;
const
  CValue: array[0..High(EditorKinds)] of string = ('alpha', '12.5', 'secret', '42', '30',
    'one two', '123', '77', 'two', '', '13:45');
var
  i, r: Integer;
  c: TTyGridColumn;
begin
  DropForm;
  TyRegisterBuiltinThemes;
  FTheme := TTyStyleController.Create(nil);
  FTheme.ThemeName := 'default';
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 1300, 600);
  FForm.Font.PixelsPerInch := 96;
  FPanel := TTyPanel.Create(FForm);
  FPanel.Parent := FForm;
  FPanel.SetBounds(0, 0, 1250, 500);
  FGrid := TPlacedGrid.Create(FForm);
  FGrid.Parent := FPanel;
  FGrid.SetBounds(0, 0, 1200, 300);
  for i := 0 to High(EditorKinds) do
  begin
    c := FGrid.Header.Columns.Add as TTyGridColumn;
    c.Width := 90;
    c.Text := 'C' + IntToStr(i);
    c.EditorKind := EditorKinds[i];
    c.MinValue := 0;
    c.MaxValue := 100;
  end;
  (FGrid.Header.Columns.Items[6] as TTyGridColumn).EditMask := '000;0;_';
  (FGrid.Header.Columns.Items[8] as TTyGridColumn).PickList.CommaText := 'one,two,three';
  FGrid.ShowFilterRow := True;
  FGrid.RowCount := 6;
  for r := 0 to 5 do
    for i := 0 to High(EditorKinds) do
      if EditorKinds[i] = gekDate then
        FGrid.Cells[i, r] := DateToStr(EncodeDate(2021, 5, 6 + r))
      else
        FGrid.Cells[i, r] := CValue[i];
end;

const
  SCALES: array[0..4] of Integer = (96, 144, 120, 192, 96);

function TGridEditorScaleTest.CellAt(ACol, ARow, APPI: Integer): TRect;
var
  top: Integer;
begin
  { not the grid's answer, which is what may be out of date: the columns are 90 wide, the rows
    30 and the first one 50 }
  top := FGrid.RowsTop + MulDiv(50, APPI, 96) + (ARow - 1) * MulDiv(30, APPI, 96);
  Result := Rect(MulDiv(ACol * 90, APPI, 96), top, 0, top + MulDiv(30, APPI, 96));
  Result.Right := Result.Left + MulDiv(90, APPI, 96);
end;

{ Breaks when the grid goes on working with the columns or the rows of the old scale: they are
  kept in pixels, and the editor was put over where its cell had been. For every kind, with the
  form's font and with one of the grid's own, with windows and without. }
procedure TGridEditorScaleTest.TestAnOpenEditorCoversItsCellAtEveryScaling;
var
  k, s, own, windows: Integer;
  ed: TWinControl;
  want: TRect;
  msg, typed: string;
begin
  for windows := 0 to 1 do
    for own := 0 to 1 do
      for k := 0 to High(EditorKinds) do
      begin
        BuildForm;
        FGrid.DefaultRowHeight := 30;
        FGrid.RowHeights[0] := 50;
        if own = 1 then FGrid.Font.Size := 11;
        FGrid.PaintWindow_;
        AssertTrue('setup: editing', FGrid.BeginEdit(k, 3));
        ed := FGrid.InplaceEditor;
        if windows = 1 then ed.HandleNeeded;   { and with it the grid's and the form's }
        if ed is TTyTrackBar then TTyTrackBar(ed).Position := 55
        else if (ed is TTyEdit) or (ed is TTyMemo) then TCtlCrack(TControl(ed)).Text := '7';
        typed := Pending;
        for s := 0 to High(SCALES) do
        begin
          if s > 0 then ScaleForm(SCALES[s - 1], SCALES[s]);
          FGrid.PaintWindow_;
          msg := Format('kind %d, own font %d, windows %d, step %d at %d',
            [Ord(EditorKinds[k]), own, windows, s, SCALES[s]]);
          AssertEquals(msg + ': precondition: scaled', SCALES[s], FGrid.Font.PixelsPerInch);
          want := CellAt(k, 3, SCALES[s]);
          CheckRect(msg + ', the cell', want, FGrid.CellRect(k, 3));
          if EditorKinds[k] = gekMemo then
            want.Bottom := Max(want.Bottom, want.Top + MulDiv(72, SCALES[s], 96));
          CheckRect(msg, want, ed.BoundsRect);
          AssertTrue(msg + ': still editing', FGrid.Editing and (FGrid.InplaceEditor = ed));
          AssertEquals(msg + ': what was typed', typed, Pending);
        end;
      end;
end;

procedure TGridEditorScaleTest.TestAHostEditorCoversItsCellAtEveryScaling;
var
  s: Integer;
begin
  BuildForm;
  FGrid.DefaultRowHeight := 30;
  FGrid.RowHeights[0] := 50;
  FGrid.OnCreateEditLink := @GiveLink;
  FGrid.PaintWindow_;
  AssertTrue('editing', FGrid.BeginEdit(1, 3));
  FLink.Edit.Text := 'typed';
  for s := 1 to High(SCALES) do
  begin
    ScaleForm(SCALES[s - 1], SCALES[s]);
    FGrid.PaintWindow_;
    CheckRect(Format('at %d', [SCALES[s]]), CellAt(1, 3, SCALES[s]), FLink.Edit.BoundsRect);
    AssertTrue('still editing', FGrid.Editing);
    AssertEquals('with what was typed', 'typed', FLink.Edit.Text);
  end;
end;

{ Breaks when a change of the font, of the scale or not, drops the rows' heights: the host is
  asked for each of them again (OnGetRowHeight), and a form that is scaled passes through more
  than one scale. }
procedure TGridEditorScaleTest.TestTheHostIsNotAskedForTheHeightsAgain;
var
  before: TRect;
begin
  BuildForm;
  FGrid.RowCount := 500;
  FGrid.OnGetRowHeight := @HeightOf;
  before := FGrid.CellRect(0, 4);
  AssertTrue('setup: the host is asked', FEdits > 0);
  FEdits := 0;
  FGrid.Font.Color := clRed;
  FGrid.Font.Size := 13;
  FGrid.Font.Style := [fsBold];
  FForm.Font.Color := clBlue;
  CheckRect('the font alone', before, FGrid.CellRect(0, 4));
  AssertEquals('nobody is asked again', 0, FEdits);
  FGrid.Font.PixelsPerInch := 192;
  AssertEquals('another scale: twice as high', 2 * (before.Bottom - before.Top),
    FGrid.CellRect(0, 4).Bottom - FGrid.CellRect(0, 4).Top);
  AssertEquals('as far down', 2 * (before.Top - FGrid.CellRect(0, 0).Top div 2),
    FGrid.CellRect(0, 4).Top - FGrid.CellRect(0, 0).Top);
  AssertEquals('nor then', 0, FEdits);
  FGrid.RowCount := 501;
  AssertTrue('setup: for other rows it is', (FGrid.CellRect(0, 4).Top > 0) and (FEdits > 0));
end;

{ An editor whose cell is scrolled away waits outside the grid (EditorTargetRect), and has to be
  as large as its cell when that is back. }
procedure TGridEditorScaleTest.TestAnEditorOutOfViewWhileTheScalingChanges;
var
  ed: TWinControl;
begin
  BuildForm;
  FGrid.DefaultRowHeight := 30;
  FGrid.RowHeights[0] := 50;
  FGrid.RowCount := 100;
  FGrid.PaintWindow_;
  AssertTrue('editing', FGrid.BeginEdit(1, 1));
  ed := FGrid.InplaceEditor;
  FGrid.TopRow := 50;
  AssertTrue('setup: out of view', ed.BoundsRect.Bottom <= 0);
  ScaleForm(96, 144);
  FGrid.PaintWindow_;
  AssertTrue('still out of view', ed.BoundsRect.Bottom <= 0);
  AssertTrue('and open', FGrid.Editing);
  FGrid.TopRow := 0;
  CheckRect('back on its cell', CellAt(1, 1, 144), ed.BoundsRect);
end;

{ ---- #756: the scroll position and the scale ---- }

const
  { there and back, over scales at which a row or a column is no whole number of pixels }
  CHAIN: array[0..6] of Integer = (96, 144, 120, 168, 192, 120, 96);

procedure TScaleGrid.RowPart(out APart, AWhole: Integer);
var
  r: TRect;
begin
  r := CellRect(FirstVisibleCol, DisplayToData(TopRow));
  APart := FrozenHeightPx - r.Top;
  AWhole := r.Bottom - r.Top;
end;

procedure TScaleGrid.ColPart(out APart, AWhole: Integer);
var
  r: TRect;
begin
  r := ToReadingRect(CellRect(LeftCol, DisplayToData(TopRow)));
  APart := FrozenWidthPx - r.Left;
  AWhole := r.Right - r.Left;
end;

procedure TScaleGrid.ScrollTo(AX, AY: Integer);
begin
  ScrollX := AX;
  ScrollY := AY;
end;

function TScaleGrid.OffsetX: Integer;
begin Result := ScrollX; end;
function TScaleGrid.OffsetY: Integer;
begin Result := ScrollY; end;
function TScaleGrid.MostX: Integer;
begin Result := MaxScrollX; end;
function TScaleGrid.MostY: Integer;
begin Result := MaxScrollY; end;
function TScaleGrid.BodyWidth: Integer;
begin Result := ViewportW - FrozenWidthPx; end;
function TScaleGrid.BodyHeight: Integer;
begin Result := ViewportH - FrozenHeightPx; end;

function TScaleGrid.FrozenH: Integer;
begin Result := FrozenHeightPx; end;

function TScaleGrid.IsWhole(ACol, ARow: Integer): Boolean;
begin
  Result := not IsRectEmpty(CellRect(ACol, ARow))
    and EqualRect(CellRect(ACol, ARow), CellVisibleRect(ACol, ARow));
end;

function TScaleGrid.LastWholeRow: Integer;
begin
  Result := TopRow + 1;
  while IsWhole(LeftCol + 1, Result + 1) do Inc(Result);
end;

function TScaleGrid.LastWholeCol: Integer;
begin
  Result := LeftCol + 1;
  while IsWhole(Result + 1, TopRow + 1) do Inc(Result);
end;

procedure TScaleGrid.SpaceAfter(ACol, ARow: Integer; out AAcross, ADown: Integer);
var
  body: TRect;
begin
  body := TyGridPaneRect(GridMetrics, gpBody);
  ADown := body.Bottom - CellRect(ACol, ARow).Bottom;
  AAcross := ToReadingRect(body).Right - ToReadingRect(CellRect(ACol, ARow)).Right;
end;

procedure TScaleGrid.PaintNow;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(Width, Height);
    PaintWindow(bmp.Canvas.Handle);
  finally
    bmp.Free;
  end;
end;

procedure TScaleGrid.BeginLoad;
begin
  Loading;
end;

procedure TScaleGrid.EndLoad;
begin
  Loaded;
end;

procedure TGridScrollScaleTest.SetUp;
begin
  FMoves := 0;
  FAsked := 0;
end;

procedure TGridScrollScaleTest.TearDown;
begin
  Drop;
end;

procedure TGridScrollScaleTest.Drop;
begin
  FreeAndNil(FForm);
  FGrid := nil;
  FPanel := nil;
end;

procedure TGridScrollScaleTest.CountMove(Sender: TObject);
begin
  Inc(FMoves);
end;

procedure TGridScrollScaleTest.HeightOf(Sender: TObject; ARow: Integer; var AHeight: Integer);
begin
  if ARow = 17 then Inc(FAsked);     { one of those out of view: a fixed row is asked often }
  AHeight := 21 + 9 * (ARow mod 4);
end;

procedure TGridScrollScaleTest.Build(AHeights: TScaleHeights; ARtl, AFrozen: Boolean);
var
  i: Integer;
begin
  Drop;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 900, 700);
  FForm.Font.PixelsPerInch := 96;
  FPanel := TTyPanel.Create(FForm);
  FPanel.Parent := FForm;
  FPanel.SetBounds(10, 10, 800, 600);
  FGrid := TScaleGrid.Create(FForm);
  FGrid.Parent := FPanel;
  FGrid.SetBounds(10, 10, 640, 420);
  FGrid.DefaultRowHeight := 23;
  for i := 0 to 29 do
    TTyColumn(FGrid.Header.Columns.Add).Width := 61 + 17 * (i mod 5);
  FGrid.RowCount := 400;
  case AHeights of
    shStored: for i := 0 to 399 do if i mod 7 = 3 then FGrid.RowHeights[i] := 47;
    shAsked:  FGrid.OnGetRowHeight := @HeightOf;
  end;
  if ARtl then FGrid.BiDiMode := bdRightToLeft;
  if AFrozen then
  begin
    FGrid.FixedCols := 2;
    FGrid.FixedColsRight := 1;
    FGrid.FixedRows := 2;
    FGrid.FixedRowsBottom := 1;
    FGrid.ShowIndicator := True;
  end;
end;

procedure TGridScrollScaleTest.ScaleForm(AFrom, ATo: Integer);
begin
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, FForm.Width,
    MulDiv(FForm.Width, ATo, AFrom));
end;

procedure TGridScrollScaleTest.CheckBars(const AMsg: string);
begin
  AssertTrue(AMsg + ': no further than the end', (FGrid.OffsetX <= FGrid.MostX)
    and (FGrid.OffsetY <= FGrid.MostY));
  AssertEquals(AMsg + ': a vertical bar', FGrid.MostY > 0, FGrid.VScrollBar.Visible);
  AssertEquals(AMsg + ': a horizontal bar', FGrid.MostX > 0, FGrid.HScrollBar.Visible);
  if FGrid.MostY > 0 then
  begin
    AssertEquals(AMsg + ': its end', FGrid.MostY, FGrid.VScrollBar.Max);
    AssertEquals(AMsg + ': its page', FGrid.BodyHeight, FGrid.VScrollBar.PageSize);
    AssertEquals(AMsg + ': its place', FGrid.OffsetY, FGrid.VScrollBar.Position);
  end;
  if FGrid.MostX > 0 then
  begin
    AssertEquals(AMsg + ': the horizontal end', FGrid.MostX, FGrid.HScrollBar.Max);
    AssertEquals(AMsg + ': the horizontal page', FGrid.BodyWidth, FGrid.HScrollBar.PageSize);
    AssertEquals(AMsg + ': the horizontal place', FGrid.OffsetX, FGrid.HScrollBar.Position);
  end;
end;

procedure TGridScrollScaleTest.CheckFirst(const AMsg: string; ARow, ACol, ARowPart, ARowWhole,
  AColPart, AColWhole, ASlack: Integer);
var
  part, whole: Integer;
begin
  AssertEquals(AMsg + ': the first row', ARow, FGrid.TopRow);
  AssertEquals(AMsg + ': the first column', ACol, FGrid.LeftCol);
  FGrid.RowPart(part, whole);
  AssertTrue(Format('%s: %d of %d px of the row are gone, %d of %d were', [AMsg, part, whole,
    ARowPart, ARowWhole]), Abs(part * ARowWhole - ARowPart * whole) <= ASlack * ARowWhole);
  FGrid.ColPart(part, whole);
  AssertTrue(Format('%s: %d of %d px of the column are gone, %d of %d were', [AMsg, part, whole,
    AColPart, AColWhole]), Abs(part * AColWhole - AColPart * whole) <= ASlack * AColWhole);
end;

{ Breaks when the offsets are left as they are, or multiplied by the scale (a row is a whole
  number of pixels at every scale, so 200 rows on that is another row), or read by the new
  scale's rows. Uniform, stored and asked heights; both reading directions; with and without
  frozen columns and rows; the form's font and one of the grid's own; windows and none. }
procedure TGridScrollScaleTest.TestTheFirstRowAndColumnStay;
var
  h: TScaleHeights;
  v, s, row, col, rp, rw, cp, cw, x, y: Integer;
  msg: string;
begin
  for h := Low(TScaleHeights) to High(TScaleHeights) do
    for v := 0 to 15 do
    begin
      Build(h, v and 1 <> 0, v and 2 <> 0);
      if v and 4 <> 0 then FGrid.Font.Size := 11;
      if v and 8 <> 0 then FGrid.HandleNeeded;
      FGrid.ScrollTo(1003, 6011);
      x := FGrid.OffsetX;
      y := FGrid.OffsetY;
      AssertTrue('setup: scrolled', (x = 1003) and (y = 6011));
      row := FGrid.TopRow;
      col := FGrid.LeftCol;
      FGrid.RowPart(rp, rw);
      FGrid.ColPart(cp, cw);
      FAsked := 0;
      for s := 1 to High(CHAIN) do
      begin
        ScaleForm(CHAIN[s - 1], CHAIN[s]);
        msg := Format('heights %d, case %d, step %d at %d', [Ord(h), v, s, CHAIN[s]]);
        AssertEquals(msg + ': precondition: scaled', CHAIN[s], FGrid.Font.PixelsPerInch);
        CheckFirst(msg, row, col, rp, rw, cp, cw, 1);
        CheckBars(msg);
      end;
      AssertEquals(msg + ': back where it was, down', y, FGrid.OffsetY);
      AssertEquals(msg + ': and across', x, FGrid.OffsetX);
      AssertEquals(msg + ': the heights were not asked for again', 0, FAsked);
    end;
end;

{ What is on the screen is what stays: from one paint to the next no more than a pixel is lost,
  and never a row or a column. }
procedure TGridScrollScaleTest.TestTheyStayWhenItIsPaintedInBetween;
var
  h: TScaleHeights;
  i, s, row, col, rp, rw, cp, cw: Integer;
  msg: string;
begin
  for h := Low(TScaleHeights) to High(TScaleHeights) do
    for i := 0 to 23 do
    begin
      Build(h, Odd(i), False);
      { every part of a row and of a column, the last pixel too }
      FGrid.ScrollTo(900 + 3 * i, 5000 + i);
      FGrid.PaintNow;
      row := FGrid.TopRow;
      col := FGrid.LeftCol;
      for s := 1 to High(CHAIN) do
      begin
        FGrid.RowPart(rp, rw);
        FGrid.ColPart(cp, cw);
        ScaleForm(CHAIN[s - 1], CHAIN[s]);
        FGrid.PaintNow;
        msg := Format('heights %d, offset %d, step %d at %d', [Ord(h), i, s, CHAIN[s]]);
        CheckFirst(msg, row, col, rp, rw, cp, cw, 1);
        CheckBars(msg);
      end;
    end;
end;

{ Rounded the wrong way, the last pixel of a row is the first of the next at half the scale; and
  a column before the first one, rounded up, reaches a pixel into it and would be the first
  itself -- also when there are hidden columns between the two. }
procedure TGridScrollScaleTest.TestThePixelsAtTheEdgesOfARowAndAColumn;
var
  i, hidden, part, whole: Integer;
  r: TRect;
begin
  Build(shAlike, False, False);
  ScaleForm(96, 192);
  for i := 3 to 9 do
  begin
    FGrid.TopRow := 100 + i;
    FGrid.LeftCol := i;
    r := FGrid.CellRect(i, 100 + i);
    FGrid.ScrollTo(FGrid.OffsetX + r.Right - r.Left - 1, FGrid.OffsetY + r.Bottom - r.Top - 1);
    FGrid.PaintNow;
    FGrid.RowPart(part, whole);
    AssertTrue('setup: one pixel of the row is left', (FGrid.TopRow = 100 + i)
      and (part = whole - 1));
    FGrid.ColPart(part, whole);
    AssertTrue('setup: and of the column', (FGrid.LeftCol = i) and (part = whole - 1));
    ScaleForm(192, 96);
    AssertEquals('the row at half the scale', 100 + i, FGrid.TopRow);
    AssertEquals('the column at half the scale', i, FGrid.LeftCol);
    ScaleForm(96, 192);
  end;
  for hidden := 0 to 3 do
  begin
    Build(shAlike, Odd(hidden), False);
    for i := 0 to 29 do
      if (hidden >= 2) and (i mod 3 = 1) then
        FGrid.Header.Columns.Items[i].Options := FGrid.Header.Columns.Items[i].Options
          - [coVisible];
    for i := 1 to 20 do
      if coVisible in FGrid.Header.Columns.Items[i].Options then
      begin
        FGrid.LeftCol := i;
        FGrid.PaintNow;
        AssertEquals('setup: the first column', i, FGrid.LeftCol);
        ScaleForm(96, 144);
        AssertEquals(Format('case %d: the first column at 144', [hidden]), i, FGrid.LeftCol);
        ScaleForm(144, 120);
        AssertEquals(Format('case %d: the first column at 120', [hidden]), i, FGrid.LeftCol);
        ScaleForm(120, 96);
        AssertEquals(Format('case %d: and back', [hidden]), i, FGrid.LeftCol);
      end;
  end;
end;

{ While a form is scaled the grid passes through states that are not to be seen: the font at the
  new scale in the old size, the parent's old font again in the new size, and, held at all four
  sides, a size its parent will not leave it. In one of them the end of the grid is nearer.
  Breaks when the position is cut off there. }
procedure TGridScrollScaleTest.TestTheEndStaysTheEndInAGridThatFollowsItsParent;
var
  anchored, up, row, col, i: Integer;
  small, large: TRect;
  msg: string;

  { the parent gives the grid its place: without windows LCL does not align }
  procedure Settle(APPI: Integer);
  begin
    if APPI = 96 then FGrid.BoundsRect := small else FGrid.BoundsRect := large;
  end;

  procedure Check(const AWhen: string);
  begin
    AssertEquals(msg + AWhen + ': the first row', row, FGrid.TopRow);
    AssertEquals(msg + AWhen + ': the first column', col, FGrid.LeftCol);
    CheckBars(msg + AWhen);
  end;

begin
  for anchored := 0 to 1 do
    for up := 0 to 1 do
    begin
      Build(shAlike, False, False);
      { a row at the end, whole at every scale }
      FGrid.Height := FGrid.FrozenH + 23 * 15 + FGrid.HScrollBar.Height;
      small := FGrid.BoundsRect;
      large := Rect(small.Left * 2, small.Top * 2, small.Right * 2, small.Bottom * 2);
      if anchored = 1 then
      begin
        FPanel.Anchors := [akLeft, akTop, akRight, akBottom];
        FGrid.Anchors := [akLeft, akTop, akRight, akBottom];
      end;
      if up = 0 then
      begin
        ScaleForm(96, 192);
        Settle(192);
      end;
      FGrid.ScrollTo(MaxInt div 2, MaxInt div 2);
      AssertEquals('setup: at the end', FGrid.MostY, FGrid.OffsetY);
      row := FGrid.TopRow;
      col := FGrid.LeftCol;
      msg := Format('anchored %d, up %d', [anchored, up]);
      FMoves := 0;
      FGrid.OnTopLeftChanged := @CountMove;
      for i := 0 to 1 do
      begin
        if up = 1 then ScaleForm(96, 192) else ScaleForm(192, 96);
        if up = 1 then Settle(192) else Settle(96);
        Check(' there');
        if up = 1 then ScaleForm(192, 96) else ScaleForm(96, 192);
        if up = 1 then Settle(96) else Settle(192);
        Check(' back');
        FGrid.PaintNow;
      end;
      Application.ProcessMessages;
      AssertEquals(msg + ': and no word of what was in between', 0, FMoves);
    end;
end;

{ Nothing resizes the grid here, which is what used to give the bars their range. }
procedure TGridScrollScaleTest.TestAGridThatKeepsItsSizeGetsItsBarsRight;
var
  i, row, col, most: Integer;
  r: TRect;
begin
  Build(shStored, False, True);
  FGrid.ScrollTo(700, 4000);
  row := FGrid.TopRow;
  col := FGrid.LeftCol;
  r := FGrid.BoundsRect;
  most := FGrid.MostY;
  for i := 0 to 1 do
  begin
    if i = 0 then FGrid.Font.PixelsPerInch := 144
    else FGrid.AutoAdjustLayout(lapAutoAdjustWithoutHorizontalScrolling, 144, 192, 100, 100);
    if i = 1 then FGrid.BoundsRect := r;
    AssertEquals('the first row', row, FGrid.TopRow);
    AssertEquals('the first column', col, FGrid.LeftCol);
    AssertTrue('there is more to scroll', FGrid.VScrollBar.Max > most);
    most := FGrid.VScrollBar.Max;
    CheckBars(Format('pass %d', [i]));
  end;
  { smaller again: at the end there are fewer rows to the end, and the bars say so }
  FGrid.ScrollTo(MaxInt div 2, MaxInt div 2);
  FGrid.Font.PixelsPerInch := 96;
  AssertEquals('the end is the end', FGrid.MostY, FGrid.OffsetY);
  CheckBars('at the end');
  FGrid.Font.PixelsPerInch := 192;
  CheckBars('and twice as large');
end;

procedure TGridScrollScaleTest.TestScalingALoadingAndAHiddenGrid;
var
  i, row, col: Integer;
  msg: string;
begin
  for i := 0 to 3 do
  begin
    Build(shAlike, False, False);
    msg := Format('case %d', [i]);
    case i of
      0: FGrid.BeginLoad;
      1: FGrid.Visible := False;
      2: FPanel.Visible := False;
      3: FGrid.Height := 10;              { folded away: not even the header fits }
    end;
    FGrid.ScrollTo(1003, 6011);
    row := FGrid.TopRow;
    col := FGrid.LeftCol;
    if i = 3 then row := 6011 div 23;
    AssertTrue('setup: scrolled', (row > 200) and (col > 5) and (FGrid.OffsetY = 6011));
    if i = 0 then
    begin
      FGrid.Font.PixelsPerInch := 144;
      FGrid.EndLoad;
    end
    else
      ScaleForm(96, 144);
    if i = 3 then FGrid.Height := 600;
    AssertEquals(msg + ': the first row', row, FGrid.TopRow);
    AssertEquals(msg + ': the first column', col, FGrid.LeftCol);
    CheckBars(msg);
    if i = 0 then FGrid.Font.PixelsPerInch := 96 else ScaleForm(144, 96);
    AssertEquals(msg + ': back', 6011, FGrid.OffsetY);
    AssertEquals(msg + ': back across', 1003, FGrid.OffsetX);
    CheckBars(msg + ', back');
  end;
end;

procedure TGridScrollScaleTest.TestTopLeftChangedOnlyWhenItDid;
var
  s, row: Integer;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(1003, 6011);
  FGrid.OnTopLeftChanged := @CountMove;
  for s := 1 to High(CHAIN) do
  begin
    ScaleForm(CHAIN[s - 1], CHAIN[s]);
    Application.ProcessMessages;
    AssertEquals(Format('step %d', [s]), 0, FMoves);
  end;
  { in a grid that keeps its size more rows fit at the end of a smaller scale }
  FGrid.Font.PixelsPerInch := 192;
  FGrid.ScrollTo(0, MaxInt div 2);
  Application.ProcessMessages;
  FMoves := 0;
  row := FGrid.TopRow;
  FGrid.Font.PixelsPerInch := 96;
  AssertTrue('setup: another first row', FGrid.TopRow < row);
  Application.ProcessMessages;
  AssertEquals('it is told', 1, FMoves);
  Application.ProcessMessages;
  AssertEquals('once', 1, FMoves);
end;

{ The event waits for the messages: what the scaling passes through is not told, and a grid may
  go before that. }
procedure TGridScrollScaleTest.TestTheEventWaitsAndTheGridMayGo;
begin
  Build(shAlike, False, False);
  FGrid.Font.PixelsPerInch := 192;
  FGrid.ScrollTo(0, MaxInt div 2);
  FGrid.OnTopLeftChanged := @CountMove;
  FGrid.Font.PixelsPerInch := 96;
  FGrid.Font.PixelsPerInch := 192;
  Application.ProcessMessages;
  AssertEquals('there and back: nothing changed', 0, FMoves);
  FGrid.Font.PixelsPerInch := 96;
  Drop;
  Application.ProcessMessages;
  AssertEquals('gone', 0, FMoves);
end;

{ The issue's case: a cell near the bottom right in editing. }
procedure TGridScrollScaleTest.TestTheEditorStaysOnItsCell;
var
  col, row, s: Integer;
  r, box: TRect;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(1003, 6011);
  col := FGrid.LeftCol + 4;
  row := FGrid.TopRow + 12;
  AssertTrue('setup: editing', FGrid.BeginEdit(col, row));
  AssertEquals('setup: no scroll for it', 6011, FGrid.OffsetY);
  FGrid.Editor.Text := 'typed';
  for s := 1 to High(CHAIN) do
  begin
    ScaleForm(CHAIN[s - 1], CHAIN[s]);
    r := FGrid.CellVisibleRect(col, row);
    box := FGrid.InplaceEditor.BoundsRect;
    AssertTrue(Format('at %d: on its cell', [CHAIN[s]]), EqualRect(r, box));
    AssertTrue(Format('at %d: in view', [CHAIN[s]]), (box.Left >= 0) and (box.Top >= 0)
      and (box.Right <= FGrid.ClientWidth) and (box.Bottom <= FGrid.ClientHeight)
      and (box.Bottom - box.Top >= MulDiv(20, CHAIN[s], 96)));
    AssertTrue('still editing', FGrid.Editing);
    AssertEquals('what was typed', 'typed', FGrid.Editor.Text);
  end;
end;

{ A window that keeps its size -- a maximized one -- on a denser screen: fewer rows and columns
  fit, and the first ones stay where they are only as far as the cell being edited can stay in
  view with them. Just so far, both ways, and told once. Breaks when the editor is left outside,
  or the grid goes further than it has to. }
procedure TGridScrollScaleTest.TestTheEditedCellStaysInViewWhereLessFits;
var
  h: TScaleHeights;
  v, col, row, x, y, across, down, i: Integer;
  msg: string;
begin
  for h := Low(TScaleHeights) to High(TScaleHeights) do
    for v := 0 to 7 do
    begin
      Build(h, v and 1 <> 0, v and 2 <> 0);
      FGrid.Width := 900;             { room for the widest column beside the frozen ones }
      { from the start too, where nothing is scrolled yet }
      if v and 4 = 0 then FGrid.ScrollTo(1003, 6011);
      x := FGrid.OffsetX;
      y := FGrid.OffsetY;
      col := FGrid.LastWholeCol;
      row := FGrid.LastWholeRow;
      msg := Format('heights %d, case %d', [Ord(h), v]);
      AssertTrue(msg + ': setup: editing', FGrid.BeginEdit(col, row));
      AssertTrue(msg + ': setup: no scroll for it', (x = FGrid.OffsetX) and (y = FGrid.OffsetY));
      FGrid.Editor.Text := 'typed';
      FMoves := 0;
      FGrid.OnTopLeftChanged := @CountMove;
      for i := 0 to 1 do
      begin
        FGrid.Font.PixelsPerInch := 120;
        FGrid.Font.PixelsPerInch := 144;
        AssertTrue(msg + ': all of the cell is in view', FGrid.IsWhole(col, row));
        AssertTrue(msg + ': the editor is on it', EqualRect(FGrid.InplaceEditor.BoundsRect,
          FGrid.CellVisibleRect(col, row)));
        AssertTrue(msg + ': still editing', FGrid.Editing and (FGrid.Editor.Text = 'typed'));
        FGrid.SpaceAfter(col, row, across, down);
        AssertEquals(msg + ': no further down than that', 0, down);
        AssertEquals(msg + ': nor across', 0, across);
        CheckBars(msg);
        { nobody has seen it: back at the old scale it is where it was }
        if i = 0 then
        begin
          FGrid.Font.PixelsPerInch := 96;
          AssertEquals(msg + ': back, down', y, FGrid.OffsetY);
          AssertEquals(msg + ': back, across', x, FGrid.OffsetX);
        end;
      end;
      AssertEquals(msg + ': nothing told yet', 0, FMoves);
      Application.ProcessMessages;
      AssertEquals(msg + ': told once', 1, FMoves);
      { without the edit the first row and column have the say }
      FGrid.EndEdit(False);
      FGrid.PaintNow;
      col := FGrid.LeftCol;
      row := FGrid.TopRow;
      FGrid.Font.PixelsPerInch := 192;
      AssertEquals(msg + ': no editor: the first row', row, FGrid.TopRow);
      AssertEquals(msg + ': and column', col, FGrid.LeftCol);
    end;
end;

{ Every row that was all in view is all in view, also one that the end would only cut; and the
  first row moves for those alone that would not be. }
procedure TGridScrollScaleTest.TestEveryRowThatWasInViewIsWhole;
var
  row, last, held, moved: Integer;
begin
  held := 0;
  moved := 0;
  Build(shAlike, False, False);
  FGrid.ScrollTo(0, 100 * 23);
  last := FGrid.LastWholeRow;
  for row := 100 to last do
  begin
    Build(shAlike, False, False);
    FGrid.ScrollTo(0, 100 * 23);
    AssertTrue('setup: editing', FGrid.BeginEdit(1, row));
    FGrid.Font.PixelsPerInch := 144;
    AssertTrue(Format('row %d', [row]), FGrid.IsWhole(1, row));
    if (row - 100 + 1) * 35 <= FGrid.BodyHeight then
    begin
      Inc(held);
      AssertEquals(Format('row %d fits: nothing moves', [row]), 100 * 35, FGrid.OffsetY);
    end
    else
    begin
      Inc(moved);
      AssertTrue(Format('row %d does not', [row]), FGrid.OffsetY > 100 * 35);
    end;
  end;
  AssertTrue('setup: some do and some do not', (held > 3) and (moved > 3));
end;

{ The same cell in a grid that is as much larger as the scale: it is in view as it is, and what
  the scaling passes through -- the new scale in the old size, where it is not -- leaves no
  trace. Breaks when the grid scrolls for it there and does not come back. }
procedure TGridScrollScaleTest.TestTheEditedCellMovesNothingInAGridThatGrows;
var
  own, i, row, col: Integer;
begin
  for own := 0 to 1 do
  begin
    Build(shAlike, False, False);
    { all of the last row at every scale }
    FGrid.Height := FGrid.FrozenH + 22 * 15 + FGrid.HScrollBar.Height;
    FGrid.DefaultRowHeight := 22;
    if own = 1 then FGrid.Font.Size := 11;
    FGrid.ScrollTo(976, 100 * 22);
    row := FGrid.TopRow;
    col := FGrid.LeftCol;
    AssertEquals('setup', 100, row);
    AssertTrue('setup: editing', FGrid.BeginEdit(FGrid.LastWholeCol, FGrid.LastWholeRow));
    AssertEquals('setup: in the last row', 114, FGrid.Row);
    FGrid.OnTopLeftChanged := @CountMove;
    FMoves := 0;
    for i := 0 to 1 do
    begin
      ScaleForm(96, 192);
      AssertEquals('the first row', row, FGrid.TopRow);
      AssertEquals('to the pixel', 100 * 44, FGrid.OffsetY);
      AssertEquals('the first column', col, FGrid.LeftCol);
      if i = 1 then FGrid.PaintNow;
      ScaleForm(192, 96);
      AssertEquals('back', 100 * 22, FGrid.OffsetY);
      AssertEquals('and across', 976, FGrid.OffsetX);
    end;
    Application.ProcessMessages;
    AssertEquals('nothing to tell', 0, FMoves);
    { scrolled away, a few rows below the end. Both ways there is a state in which it shows, the
      small rows in the large grid, but that is not where it was }
    FGrid.TopRow := 97;
    FGrid.PaintNow;
    AssertTrue('setup: out of view', IsRectEmpty(FGrid.CellVisibleRect(FGrid.Col, 114)));
    ScaleForm(96, 192);
    AssertEquals('it is not fetched for that', 97 * 44, FGrid.OffsetY);
    FGrid.PaintNow;
    ScaleForm(192, 96);
    AssertEquals('nor on the way back', 97 * 22, FGrid.OffsetY);
  end;
end;

{ What the user had scrolled away stays away, and what only half showed need not show more. Nor
  is the grid pulled back to the cell once somebody has scrolled, or seen it. }
{ LCL scales what is on a control before the control, so the bars are thicker already when the grid
  looks how much of the cell shows. It ends where they began: all of it showed. Rounded, it may
  need a pixel or two more than the grid has grown. }
procedure TGridScrollScaleTest.TestTheEditedCellAtTheEdgeCountsAsWhole;
const
  Scales: array[0..5] of Integer = (96, 144, 120, 168, 192, 96);
var
  rowH, i, col, row, across, down: Integer;
begin
  for rowH := 17 to 28 do
  begin
    Build(shAlike, False, False);
    FGrid.DefaultRowHeight := rowH;
    FGrid.Height := FGrid.FrozenH + rowH * 12 + FGrid.HScrollBar.Height;
    FGrid.ScrollTo(976, 100 * rowH);
    row := FGrid.LastWholeRow;
    col := FGrid.LastWholeCol;
    FGrid.SpaceAfter(col, row, across, down);
    FGrid.ScrollTo(976 - across, 100 * rowH - down);
    FGrid.SpaceAfter(col, row, across, down);
    AssertEquals('setup: at the end, across', 0, across);
    AssertEquals('setup: and down', 0, down);
    AssertTrue('setup: editing', FGrid.BeginEdit(col, row));
    AssertTrue('setup: all of it', FGrid.IsWhole(col, row));
    for i := 1 to High(Scales) do
    begin
      ScaleForm(Scales[i - 1], Scales[i]);
      AssertTrue(Format('rows of %d, from %d to %d: all of the cell is in view',
        [rowH, Scales[i - 1], Scales[i]]), FGrid.IsWhole(col, row));
      CheckBars(Format('rows of %d at %d', [rowH, Scales[i]]));
    end;
  end;
end;

procedure TGridScrollScaleTest.TestAnEditedCellThatWasNotInViewIsLeft;
var
  row, col, y: Integer;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(0, 100 * 23);
  AssertTrue('setup: editing', FGrid.BeginEdit(1, 105));
  FGrid.ScrollTo(0, 200 * 23);
  FGrid.Font.PixelsPerInch := 144;
  AssertEquals('out of view: the first row stays', 200, FGrid.TopRow);
  AssertTrue('the edit is open', FGrid.Editing);

  { half of it was in view, and is }
  Build(shAlike, False, False);
  FGrid.ScrollTo(0, 100 * 23);
  AssertTrue('setup: editing', FGrid.BeginEdit(1, 100));
  FGrid.ScrollTo(0, 100 * 23 + 10);
  FGrid.Font.PixelsPerInch := 144;
  AssertEquals('half in view: the first row stays', 100, FGrid.TopRow);
  AssertEquals('as much of it', MulDiv(10, 35, 23), FGrid.OffsetY - 100 * 35);
  { half of the last one was, and none would be }
  FGrid.EndEdit(False);
  FGrid.Font.PixelsPerInch := 96;
  FGrid.ScrollTo(0, 100 * 23);
  row := FGrid.LastWholeRow + 1;
  AssertFalse('setup: the next one shows in part', IsRectEmpty(FGrid.CellVisibleRect(1, row)));
  FGrid.ScrollTo(0, FGrid.OffsetY + 23);
  AssertTrue('setup: editing it', FGrid.BeginEdit(1, row));
  FGrid.ScrollTo(0, FGrid.OffsetY - 23);
  AssertFalse('setup: in part again', FGrid.IsWhole(1, row));
  FGrid.Font.PixelsPerInch := 144;
  AssertTrue('it is in view', FGrid.IsWhole(1, row));

  { scrolled since: the user''s word }
  y := FGrid.OffsetY;
  FGrid.ScrollTo(0, 10 * 35);
  FGrid.Height := FGrid.Height - 1;
  AssertEquals('it is not pulled back', 10 * 35, FGrid.OffsetY);
  { one way alone, too }
  FGrid.ScrollTo(0, y);
  FGrid.Font.PixelsPerInch := 168;
  FGrid.TopRow := 10;
  FGrid.Height := FGrid.Height + 1;
  AssertEquals('down', 10, FGrid.TopRow);
  FGrid.Font.PixelsPerInch := 144;
  FGrid.ScrollTo(0, y);
  FGrid.Font.PixelsPerInch := 168;
  FGrid.LeftCol := 10;
  col := FGrid.OffsetX;
  FGrid.Height := FGrid.Height - 1;
  AssertEquals('across', col, FGrid.OffsetX);
  FGrid.Font.PixelsPerInch := 144;
  { and painted since: a smaller grid hides the cell, as it always did }
  FGrid.ScrollTo(0, y);
  FGrid.Font.PixelsPerInch := 168;
  FGrid.PaintNow;
  y := FGrid.OffsetY;
  FGrid.Height := FGrid.Height div 2;
  AssertEquals('nor for the size alone', y, FGrid.OffsetY);
end;

{ Not painted since the scaling, and the first column is moved to the front: the grid stays where
  it is and does not go along. }
procedure TGridScrollScaleTest.TestAColumnMovedInBetweenIsNotFollowed;
var
  x, col: Integer;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(1003, 0);
  FGrid.Font.PixelsPerInch := 144;
  x := FGrid.OffsetX;
  col := FGrid.LeftCol;
  FGrid.Header.Columns.Items[col].Position := 0;
  AssertEquals('setup: it is in front', 0, Integer(FGrid.Header.Columns.Items[col].Position));
  FGrid.Height := FGrid.Height - 1;
  AssertEquals('the grid stays', x, FGrid.OffsetX);
end;

{ The place is remembered from one scale to the next only as long as nobody goes elsewhere. }
procedure TGridScrollScaleTest.TestAScrollInBetweenCounts;
var
  row, col: Integer;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(1003, 6011);
  ScaleForm(96, 144);
  FGrid.TopRow := 50;
  col := FGrid.LeftCol;
  ScaleForm(144, 96);
  AssertEquals('the row gone to', 50, FGrid.TopRow);
  AssertEquals('the column as it was', col, FGrid.LeftCol);
  AssertEquals('to the pixel', 1003, FGrid.OffsetX);
  ScaleForm(96, 144);
  FGrid.LeftCol := 5;
  row := FGrid.TopRow;
  ScaleForm(144, 96);
  AssertEquals('the column gone to', 5, FGrid.LeftCol);
  AssertEquals('the row as it was', row, FGrid.TopRow);
  { gone to where the scaling left it: that is asking for it too }
  FGrid.Font.PixelsPerInch := 192;
  FGrid.ScrollTo(MaxInt div 2, MaxInt div 2);
  FGrid.Font.PixelsPerInch := 96;
  row := FGrid.TopRow;
  col := FGrid.LeftCol;
  FGrid.ScrollTo(FGrid.OffsetX, FGrid.OffsetY);
  FGrid.Font.PixelsPerInch := 192;
  AssertEquals('the row asked for', row, FGrid.TopRow);
  AssertEquals('the column asked for', col, FGrid.LeftCol);
end;

{ Resized so far that the end cuts the position off, and painted: that is what the user sees. }
procedure TGridScrollScaleTest.TestAPaintedClampCounts;
var
  row, was: Integer;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(0, MaxInt div 2);
  was := FGrid.TopRow;
  ScaleForm(96, 144);
  FGrid.Height := 2 * FGrid.Height;
  row := FGrid.TopRow;
  AssertTrue('setup: the end is nearer', row < was - 5);
  FGrid.PaintNow;
  FGrid.Font.PixelsPerInch := 168;
  AssertEquals('the row that was on top', row, FGrid.TopRow);
end;

{ Never painted: rows and columns that went have taken the position with them. }
procedure TGridScrollScaleTest.TestContentThatChangedInBetweenCounts;
var
  i: Integer;
begin
  Build(shAlike, False, False);
  FGrid.ScrollTo(1003, 6011);
  ScaleForm(96, 144);
  FGrid.RowCount := 5;
  FGrid.RowCount := 400;
  AssertEquals('setup: at the top', 0, FGrid.TopRow);
  for i := 0 to 29 do FGrid.Header.Columns.Items[i].Width := 5;
  for i := 0 to 29 do FGrid.Header.Columns.Items[i].Width := 80;
  AssertEquals('setup: at the start', 0, FGrid.LeftCol);
  ScaleForm(144, 96);
  AssertEquals('still at the top', 0, FGrid.OffsetY);
  AssertEquals('still at the start', 0, FGrid.OffsetX);
  { a filter that is not taken in yet when the scale changes: there is no such row any more }
  FGrid.Cells[0, 3] := 'x';
  FGrid.ScrollTo(0, 6011);
  FGrid.PaintNow;
  ScaleForm(96, 144);
  FGrid.BeginUpdate;
  try
    FGrid.SetColumnFilter(0, 'x');
    FGrid.Font.PixelsPerInch := 192;
  finally
    FGrid.EndUpdate;
  end;
  AssertEquals('setup: one row', 1, FGrid.DisplayRowCount);
  AssertEquals('at the top', 0, FGrid.OffsetY);
  FGrid.SetColumnFilter(0, '');
  FGrid.Font.PixelsPerInch := 96;
  { rows and columns that are frozen by now do not scroll }
  FGrid.ScrollTo(200, 60);
  FGrid.Font.PixelsPerInch := 144;
  FGrid.FixedRows := 6;
  FGrid.FixedCols := 6;
  AssertTrue('nowhere before the start', (FGrid.OffsetX >= 0) and (FGrid.OffsetY >= 0));
  FGrid.Font.PixelsPerInch := 96;
  AssertTrue('nor at the next scale', (FGrid.OffsetX >= 0) and (FGrid.OffsetY >= 0));
  AssertEquals('the first row that scrolls', 6, FGrid.TopRow);
  CheckBars('and scaled');
end;

{ Columns the grid fits to itself get other widths in the places the scaling passes through, and
  the position is not lost over that: columns that fill it, but do not all fit; one that takes
  the rest; and those that spring with its width, which rounds. At the end, where it is cut off
  first. }
procedure TGridScrollScaleTest.TestColumnsThatFillTheGrid;
var
  mode, i, col, x, y: Integer;
  msg, widths: string;

  function AllWidths: string;
  var
    k: Integer;
  begin
    Result := '';
    for k := 0 to 29 do
      Result := Result + IntToStr(FGrid.Header.Columns.Items[k].Width) + ' ';
  end;

begin
  for mode := 0 to 2 do
  begin
    Build(shAlike, False, False);
    msg := Format('mode %d', [mode]);
    case mode of
      0: begin
           FGrid.MinColWidth := 24;
           FGrid.AutoFillColumns := True;
         end;
      1: begin
           FGrid.Header.AutoSizeIndex := 4;
           FGrid.Header.Options := FGrid.Header.Options + [hoAutoResize];
         end;
      2: for i := 0 to 29 do
           FGrid.Header.Columns.Items[i].Options :=
             FGrid.Header.Columns.Items[i].Options + [coAutoSpring];
    end;
    FGrid.ScrollTo(MaxInt div 2, MaxInt div 2);
    x := FGrid.OffsetX;
    y := FGrid.OffsetY;
    AssertTrue(msg + ': setup: they do not all fit', x > 0);
    col := FGrid.LeftCol;
    widths := AllWidths;
    for i := 0 to 1 do
    begin
      ScaleForm(96, 192);
      AssertEquals(msg + ': the first column', col, FGrid.LeftCol);
      AssertEquals(msg + ': as wide as before', widths, AllWidths);
      CheckBars(msg + ', twice');
      ScaleForm(192, 96);
      AssertEquals(msg + ': back', x, FGrid.OffsetX);
      AssertEquals(msg + ': back, down', y, FGrid.OffsetY);
      AssertEquals(msg + ': as wide as at first', widths, AllWidths);
      CheckBars(msg + ', back');
    end;
  end;
  { the size is rounded one way and what the columns share the other: one of them gives a pixel }
  Build(shAlike, False, False);
  for i := 0 to 29 do
    FGrid.Header.Columns.Items[i].Options :=
      FGrid.Header.Columns.Items[i].Options + [coAutoSpring];
  ScaleForm(96, 192);
  FGrid.Width := 1281;
  FGrid.ScrollTo(MaxInt div 2, 0);
  FGrid.PaintNow;
  widths := AllWidths;
  col := FGrid.LeftCol;
  ScaleForm(192, 96);
  AssertTrue('setup: another width', widths <> AllWidths);
  AssertEquals('the first column all the same', col, FGrid.LeftCol);
end;

initialization
  RegisterTest(TGridEditorScaleTest);
  RegisterTest(TGridScrollScaleTest);
end.
