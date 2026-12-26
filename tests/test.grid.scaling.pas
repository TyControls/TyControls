unit test.grid.scaling;
{ A grid whose window goes to a monitor with another scaling. What the 4.0 line tests in
  test.grid.hooks and 3.0 has too.

    TGridEditorScaleTest       #739  an open cell editor covers its cell }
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

initialization
  RegisterTest(TGridEditorScaleTest);
end.
