unit test.db.ctrlgrid;
{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, Forms, LCLType, DB,
  fpcunit, testregistry, dbfixtures, tyControls.DB.CtrlGrid, tyControls.DB.Edits,
  tyControls.ScrollBar, tyControls.Controller, tyControls.BuiltinThemes,
  tyControls.ColorMath, tyControls.Css.Values, tyControls.Panel, tyControls.Painter;

type
  TDBCtrlGridTest = class(TTestCase)
  private
    FForm: TForm;
    FFixture: TDbRowsFixture;
    FGrid: TTyDBCtrlGrid;
    FSeen: TStringList;
    procedure PaintPanel(Sender: TObject; ACanvas: TCanvas; AIndex: Integer;
      const ARect: TRect; ASelected: Boolean);
    procedure Press(AKey: Word);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestClassRegisteredForFormFiles;
    procedure TestInactivePanelsReadTheirOwnRecords;
    procedure TestOnlyTheLiveEditorChangesTheCurrentRecord;
    procedure TestClickKeyboardAndWheelNavigate;
    procedure TestInsertAndDeleteRespectPermissions;
    procedure TestTemplateChildrenRoundTrip;
    procedure TestDesignerProvidesTheTemplateWhenUnbound;
    procedure TestScrollBarTracksRecords;
    procedure TestSelectedColorPaintsTheLivePanel;
    procedure TestDarkSelectionUsesDarkSurface;
    procedure TestInactivePanelAndChildDrawAtDeviceScale;
    { #532 }
    procedure TestDesignerDropLandsInTheFirstPanel;
    procedure TestOldFormTextLoadsInBothModes;
    procedure TestDesignedTemplateIsWrittenOnceAndStable;
    procedure TestReplicasAreBuiltOnceAndRefreshedOnChange;
    procedure TestTabMovesBetweenControlsAndAcrossRecords;
    procedure TestEnterF2AndEscapeFromATemplateControl;
    procedure TestChildKeyTableFollowsVCL;
  end;

implementation

uses
  LMessages, tyControls.TyLabel;

type
  TGridAccess = class(TTyDBCtrlGrid);
  TWindowAccess = class(TTyCustomDBEdit);
  TCustomControlAccess = class(TCustomControl);
  TComponentAccess = class(TComponent);

  TRecordPaintProbe = class(TTyDBEdit)
  protected
    procedure Paint; override;
  end;

  { Counts every instance made: the live template control and each replica of it. }
  TCountingProbe = class(TRecordPaintProbe)
  public
    constructor Create(AOwner: TComponent); override;
  end;

  TFieldReads = class
    Count: Integer;
    procedure GetText(Sender: TField; var aText: string; DisplayText: Boolean);
  end;

var
  PaintedText: TStringList;
  ProbeCreates: Integer;

procedure TRecordPaintProbe.Paint;
begin
  if PaintedText <> nil then PaintedText.Add(Text + '@' + IntToStr(Font.PixelsPerInch));
  inherited Paint;
end;

constructor TCountingProbe.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Inc(ProbeCreates);
end;

procedure TFieldReads.GetText(Sender: TField; var aText: string; DisplayText: Boolean);
begin
  Inc(Count);
  aText := Sender.AsString;
end;

const
  { A form as today's code writes it (the example's cards): the template's controls are the
    grid's children in the file. }
  COldForm =
    'object Form1: TForm'#10 +
    '  Left = 0'#10 +
    '  Height = 400'#10 +
    '  Top = 0'#10 +
    '  Width = 500'#10 +
    '  object Grid: TTyDBCtrlGrid'#10 +
    '    Left = 8'#10 +
    '    Height = 300'#10 +
    '    Top = 8'#10 +
    '    Width = 360'#10 +
    '    TabOrder = 0'#10 +
    '    PanelWidth = 344'#10 +
    '    PanelHeight = 96'#10 +
    '    object CardNameLabel: TTyLabel'#10 +
    '      Left = 12'#10 +
    '      Height = 28'#10 +
    '      Top = 10'#10 +
    '      Width = 88'#10 +
    '      Caption = ''Full name'''#10 +
    '    end'#10 +
    '    object CardName: TTyDBEdit'#10 +
    '      Left = 112'#10 +
    '      Height = 30'#10 +
    '      Top = 10'#10 +
    '      Width = 216'#10 +
    '      TabOrder = 0'#10 +
    '      DataField = ''Name'''#10 +
    '    end'#10 +
    '    object CardAmount: TTyDBEdit'#10 +
    '      Left = 112'#10 +
    '      Height = 30'#10 +
    '      Top = 52'#10 +
    '      Width = 216'#10 +
    '      TabOrder = 1'#10 +
    '      DataField = ''Amount'''#10 +
    '    end'#10 +
    '  end'#10 +
    'end'#10;

function NewForm(ADesigning: Boolean): TForm;
begin
  Result := TForm.CreateNew(nil);
  if ADesigning then TComponentAccess(Result).SetDesigning(True);
end;

procedure ReadFormText(AForm: TForm; const AText: string);
var
  Src, Bin: TStringStream;
begin
  RegisterClasses([TTyDBEdit, TTyLabel, TTyDBCtrlGrid]);
  Src := TStringStream.Create(AText);
  Bin := TStringStream.Create('');
  try
    ObjectTextToBinary(Src, Bin);
    Bin.Position := 0;
    Bin.ReadComponent(AForm);
  finally
    Bin.Free;
    Src.Free;
  end;
end;

{ The grid's part of the form text (it is the form's last child). }
function GridText(AForm: TForm): string;
var
  Bin, Txt: TStringStream;
begin
  Bin := TStringStream.Create('');
  Txt := TStringStream.Create('');
  try
    Bin.WriteComponent(AForm);
    Bin.Position := 0;
    ObjectBinaryToText(Bin, Txt);
    Result := Txt.DataString;
  finally
    Txt.Free;
    Bin.Free;
  end;
  Result := Copy(Result, Pos('object Grid', Result), MaxInt);
end;

function Occurrences(const ANeedle, AHay: string): Integer;
var
  P: Integer;
begin
  Result := 0;
  P := Pos(ANeedle, AHay);
  while P > 0 do
  begin
    Inc(Result);
    P := Pos(ANeedle, AHay, P + 1);
  end;
end;

{ Lazarus's own rule for where a dropped control goes (designer.pp AddComponent, propedits.pp
  ControlAcceptsStreamableChildComponent): from the windowed control under the mouse, up to
  the first one that accepts controls, allows the class, and is the form or owned by it. }
function DesignerDropTarget(AForm: TForm; AGrid: TWinControl; const P: TPoint;
  AClass: TControlClass): TWinControl;
var
  Under: TControl;
begin
  Under := AGrid.ControlAtPos(P, [capfAllowWinControls, capfOnlyWinControls, capfRecursive]);
  if Under is TWinControl then Result := TWinControl(Under) else Result := AGrid;
  while (Result <> nil) and not ((csAcceptsControls in Result.ControlStyle) and
    Result.CheckChildClassAllowed(AClass, False) and
    ((Result = AForm) or (Result.Owner = AForm))) do
    Result := Result.Parent;
end;

procedure SendKey(AControl: TWinControl; AKey: Word);
begin
  { As the widgetset delivers it: CN_KEYDOWN, then LM_KEYDOWN while the key still stands. }
  if AControl.Perform(CN_KEYDOWN, AKey, 0) = 0 then
    AControl.Perform(LM_KEYDOWN, AKey, 0);
end;

procedure TDBCtrlGridTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FFixture := NewRowsFixture(nil);
  FGrid := TTyDBCtrlGrid.Create(FForm);
  FGrid.Name := 'Grid';
  FGrid.Parent := FForm;
  FGrid.DataSource := FFixture.Src;
  FSeen := TStringList.Create;
end;

procedure TDBCtrlGridTest.TearDown;
begin
  FSeen.Free;
  FForm.Free;
  FFixture.Free;
end;

procedure TDBCtrlGridTest.PaintPanel(Sender: TObject; ACanvas: TCanvas;
  AIndex: Integer; const ARect: TRect; ASelected: Boolean);
begin
  FSeen.Add(IntToStr(FFixture.DS.FieldByName('ID').AsInteger));
end;

procedure TDBCtrlGridTest.Press(AKey: Word);
begin
  TGridAccess(FGrid).KeyDown(AKey, []);
end;

procedure TDBCtrlGridTest.TestClassRegisteredForFormFiles;
begin
  AssertTrue('form files can resolve TTyDBCtrlGrid',
    GetClass('TTyDBCtrlGrid') <> nil);
end;

procedure TDBCtrlGridTest.TestInactivePanelsReadTheirOwnRecords;
var
  Editor, Notes: TRecordPaintProbe;
  Bmp: TBitmap;
begin
  Editor := TRecordPaintProbe.Create(FForm);
  Editor.Parent := FGrid.Panel;
  Editor.SetBounds(8, 8, 145, 32);
  Editor.DataField := 'Name';
  Notes := TRecordPaintProbe.Create(FForm);
  Notes.Parent := FGrid.Panel;
  Notes.SetBounds(8, 42, 145, 28);
  Notes.DataField := 'ID';
  Notes.Font.PixelsPerInch := 144;
  AssertEquals('the live editor binds to the grid source', 'Row 01', Editor.Text);
  FGrid.OnPaintPanel := @PaintPanel;
  Bmp := TBitmap.Create;
  try
    Bmp.SetSize(FGrid.Width, FGrid.Height);
    PaintedText := FSeen;
    TGridAccess(FGrid).PaintWindow(Bmp.Canvas.Handle);
    AssertTrue('second editor rendering', FSeen.IndexOf('Row 02@96') >= 0);
    AssertTrue('third editor rendering', FSeen.IndexOf('Row 03@96') >= 0);
    AssertTrue('second unnamed control renders its own field at its own DPI',
      FSeen.IndexOf('2@144') >= 0);
    AssertTrue('second unnamed control also renders the third row at its own DPI',
      FSeen.IndexOf('3@144') >= 0);
    AssertTrue('OnPaintPanel reads records from the same buffer index',
      (FSeen.IndexOf('2') >= 0) and (FSeen.IndexOf('3') >= 0));
    AssertEquals('current record unchanged', 1, FFixture.DS.FieldByName('ID').AsInteger);
    AssertEquals('live editor unchanged', 'Row 01', Editor.Text);
  finally
    PaintedText := nil;
    Bmp.Free;
  end;
end;

procedure TDBCtrlGridTest.TestOnlyTheLiveEditorChangesTheCurrentRecord;
var
  Editor: TTyDBEdit;
  Bmp: TBitmap;
begin
  Editor := TTyDBEdit.Create(FForm);
  Editor.Parent := FGrid.Panel;
  Editor.DataField := 'Name';
  FFixture.DS.Edit;
  Editor.Text := 'Pending';
  Bmp := TBitmap.Create;
  try
    Bmp.SetSize(FGrid.Width, FGrid.Height);
    TGridAccess(FGrid).PaintWindow(Bmp.Canvas.Handle);
    AssertEquals('rendering the other records preserves an unposted edit', 'Pending', Editor.Text);
    AssertTrue(FFixture.DS.State = dsEdit);
  finally
    Bmp.Free;
  end;
  TWindowAccess(Editor).EditingDone;
  FFixture.DS.Post;
  AssertEquals('Pending', FFixture.DS.FieldByName('Name').AsString);
  FFixture.DS.Next;
  AssertEquals('Row 02', Editor.Text);
end;

procedure TDBCtrlGridTest.TestClickKeyboardAndWheelNavigate;
var
  R: TRect;
begin
  FForm.Show;
  Application.ProcessMessages;
  FGrid.ColCount := 2;
  FGrid.RowCount := 2;
  R := FGrid.PanelRect(1);
  AssertEquals('vertical fills across columns first', FGrid.PanelWidth, R.Left);
  AssertEquals(0, R.Top);
  TGridAccess(FGrid).MouseDown(mbLeft, [], R.Left + 2, R.Top + 2);
  AssertEquals(2, FFixture.DS.FieldByName('ID').AsInteger);
  AssertEquals(R.Left, FGrid.Panel.Left);
  Press(VK_DOWN);
  AssertEquals(4, FFixture.DS.FieldByName('ID').AsInteger);
  AssertTrue(TGridAccess(FGrid).DoMouseWheel([], 120, Point(0, 0)));
  AssertEquals(3, FFixture.DS.FieldByName('ID').AsInteger);
  FGrid.Orientation := cgoHorizontal;
  R := FGrid.PanelRect(1);
  AssertEquals('horizontal fills down rows first', 0, R.Left);
  AssertEquals(FGrid.PanelHeight, R.Top);
  Press(VK_RIGHT);
  AssertEquals(5, FFixture.DS.FieldByName('ID').AsInteger);
end;

procedure TDBCtrlGridTest.TestInsertAndDeleteRespectPermissions;
begin
  FGrid.AllowInsert := False;
  Press(VK_INSERT);
  AssertTrue(FFixture.DS.State = dsBrowse);
  FGrid.AllowInsert := True;
  Press(VK_INSERT);
  AssertTrue(FFixture.DS.State = dsInsert);
  Press(VK_ESCAPE);
  AssertTrue(FFixture.DS.State = dsBrowse);
  FGrid.AllowDelete := False;
  Press(VK_DELETE);
  AssertEquals(CFixRowCount, FFixture.DS.RecordCount);
  FGrid.AllowDelete := True;
  Press(VK_DELETE);
  AssertEquals(CFixRowCount - 1, FFixture.DS.RecordCount);
end;

procedure TDBCtrlGridTest.TestTemplateChildrenRoundTrip;
var
  Editor, Loaded: TTyDBEdit;
  ReaderForm: TForm;
  LoadedGrid: TTyDBCtrlGrid;
  Stream: TMemoryStream;
begin
  FGrid.DataSource := nil;
  FGrid.RowCount := 2;
  FGrid.PanelHeight := 88;
  FGrid.SelectedColor := clFuchsia;
  Editor := TTyDBEdit.Create(FForm);
  Editor.Name := 'Editor';
  Editor.Parent := FGrid.Panel;
  Editor.DataField := 'Name';
  ReaderForm := TForm.CreateNew(nil);
  Stream := TMemoryStream.Create;
  RegisterClass(TTyDBEdit);
  try
    Stream.WriteComponent(FForm);
    Stream.Position := 0;
    Stream.ReadComponent(ReaderForm);
    LoadedGrid := ReaderForm.FindComponent('Grid') as TTyDBCtrlGrid;
    Loaded := ReaderForm.FindComponent('Editor') as TTyDBEdit;
    AssertNotNull(LoadedGrid);
    AssertNotNull(Loaded);
    AssertSame('loaded inside the internal panel', LoadedGrid.Panel, Loaded.Parent);
    AssertEquals('Name', Loaded.DataField);
    AssertEquals(2, LoadedGrid.RowCount);
    AssertEquals(88, LoadedGrid.PanelHeight);
    AssertEquals(LongInt(clFuchsia), LongInt(LoadedGrid.SelectedColor));
  finally
    Stream.Free;
    ReaderForm.Free;
  end;
end;

procedure TDBCtrlGridTest.TestDesignerProvidesTheTemplateWhenUnbound;
var
  R: TRect;
begin
  FGrid.DataSource := nil;
  FGrid.Parent := nil;
  TGridAccess(FGrid).SetDesigning(True);
  try
    FGrid.Parent := FForm;
    { #532: the designer drops into the grid itself (the form owns it), not into the internal
      panel, which it would refuse; the panel is not shown there. }
    AssertTrue('the grid accepts controls', csAcceptsControls in FGrid.ControlStyle);
    AssertFalse('the internal panel is hidden in the designer', FGrid.Panel.Visible);
    AssertTrue('even where the designer shows hidden controls',
      csNoDesignVisible in FGrid.Panel.ControlStyle);
    R := FGrid.ClientRect;
    TGridAccess(FGrid).AdjustClientRect(R);
    AssertTrue('children are aligned in the first panel', EqualRect(FGrid.PanelRect(0), R));
    AssertTrue('which is narrower than the grid', R.Right < FGrid.ClientWidth);
  finally
    FGrid.Parent := nil;
    TGridAccess(FGrid).SetDesigning(False);
    FGrid.Parent := FForm;
  end;
  AssertFalse('no live controls when dataset is closed', FGrid.Panel.Visible);
end;

procedure TDBCtrlGridTest.TestScrollBarTracksRecords;
var
  Bar: TTyScrollBar;
  I: Integer;
begin
  Bar := nil;
  for I := 0 to FGrid.ControlCount - 1 do
    if FGrid.Controls[I] is TTyScrollBar then Bar := TTyScrollBar(FGrid.Controls[I]);
  AssertNotNull(Bar);
  FFixture.DS.MoveBy(12);
  AssertEquals(12, Bar.Position);
  AssertEquals(CFixRowCount - 1, Bar.Max);
  Bar.Position := 3;
  AssertEquals(4, FFixture.DS.FieldByName('ID').AsInteger);
  FFixture.DS.Close;
  AssertFalse(Bar.Enabled);
  AssertEquals(0, FGrid.PanelCount);
end;

procedure TDBCtrlGridTest.TestSelectedColorPaintsTheLivePanel;
var
  Bmp: TBitmap;
begin
  FGrid.SelectedColor := clFuchsia;
  FGrid.PanelBorder := cgbNone;
  Bmp := TBitmap.Create;
  try
    Bmp.SetSize(FGrid.Panel.Width, FGrid.Panel.Height);
    TCustomControlAccess(FGrid.Panel).PaintWindow(Bmp.Canvas.Handle);
    AssertEquals(LongInt(ColorToRGB(clFuchsia)),
      LongInt(ColorToRGB(Bmp.Canvas.Pixels[20, 20])));
  finally
    Bmp.Free;
  end;
end;

procedure TDBCtrlGridTest.TestDarkSelectionUsesDarkSurface;
var
  Theme: TTyStyleController;
  Editor: TTyDBEdit;
  Bmp: TBitmap;
  Index: Integer;
begin
  TyRegisterBuiltinThemes;
  Theme := TTyStyleController.Create(FForm);
  Theme.ThemeName := 'default';
  Theme.Mode := 'dark';
  FGrid.Controller := Theme;
  Bmp := TBitmap.Create;
  try
    Bmp.SetSize(FGrid.Panel.Width, FGrid.Panel.Height);
    TCustomControlAccess(FGrid.Panel).PaintWindow(Bmp.Canvas.Handle);
    AssertTrue('the selected panel stays dark over a light host',
      TyLuminance(TyColorFromLCL(Bmp.Canvas.Pixels[20, 20])) < 0.35);
    Editor := TTyDBEdit.Create(FForm);
    Editor.Parent := FGrid.Panel;
    Editor.Controller := Theme;
    Editor.SetBounds(8, 8, 145, 32);
    Editor.DataField := 'Name';
    Bmp.SetSize(Editor.Width, Editor.Height);
    TCustomControlAccess(Editor).PaintWindow(Bmp.Canvas.Handle);
    AssertTrue('editor corners use the grid panel backdrop',
      TyLuminance(TyColorFromLCL(Bmp.Canvas.Pixels[0, 0])) < 0.35);
    for Index := 0 to FGrid.ControlCount - 1 do
      if FGrid.Controls[Index] is TTyScrollBar then
        AssertSame('the embedded scrollbar follows the grid controller',
          Theme, TTyScrollBar(FGrid.Controls[Index]).Controller);
  finally
    Bmp.Free;
  end;
end;

procedure TDBCtrlGridTest.TestInactivePanelAndChildDrawAtDeviceScale;
var
  Theme: TTyStyleController;
  Child: TTyPanel;
  Raster: TBitmap;
  PanelBounds: TRect;
begin
  Theme := TTyStyleController.Create(FForm);
  Theme.LoadThemeCSS('TyDBCtrlGridPanel { background: #102030; }');
  FGrid.Controller := Theme;
  PanelBounds := FGrid.PanelRect(2);
  Child := TTyPanel.Create(FForm);
  Child.Parent := FGrid.Panel;
  Child.SetBounds(17, 22, 50, 28);
  Child.StyleOverride := 'background: #ABCDEF; border-width: 0; border-radius: 0;';

  Raster := TBitmap.Create;
  try
    Raster.SetSize(FGrid.Width * 2, FGrid.Height * 2);
    Raster.Canvas.Brush.Color := clWhite;
    Raster.Canvas.FillRect(0, 0, Raster.Width, Raster.Height);
    { Only the host knows the raster scale. The detached child has no window. }
    TyRegisterRasterCanvas(TCustomControlAccess(FGrid).Canvas, 2);
    try
      TCustomControlAccess(FGrid).PaintWindow(Raster.Canvas.Handle);
    finally
      TyUnregisterRasterCanvas(TCustomControlAccess(FGrid).Canvas);
    end;
    AssertEquals('background of the third record spans the scaled cell', $302010,
      ColorToRGB(Raster.Canvas.Pixels[2 * (PanelBounds.Left + 10), 2 * (PanelBounds.Top + 12)]));
    AssertEquals('the detached child uses the scaled offset and clip', $EFCDAB,
      ColorToRGB(Raster.Canvas.Pixels[2 * (PanelBounds.Left + 42), 2 * (PanelBounds.Top + 35)]));
  finally
    Raster.Free;
  end;
end;

function FormText(AForm: TForm): string;
var
  Bin, Txt: TStringStream;
begin
  Bin := TStringStream.Create('');
  Txt := TStringStream.Create('');
  try
    Bin.WriteComponent(AForm);
    Bin.Position := 0;
    ObjectBinaryToText(Bin, Txt);
    Result := Txt.DataString;
  finally
    Txt.Free;
    Bin.Free;
  end;
end;

procedure TDBCtrlGridTest.TestDesignerDropLandsInTheFirstPanel;
var
  D: TForm;
  G: TTyDBCtrlGrid;
  Target: TWinControl;
  E: TTyDBEdit;
  R: TRect;
begin
  D := NewForm(True);
  try
    G := TTyDBCtrlGrid.Create(D);
    G.Name := 'Grid';
    G.Parent := D;
    G.DataSource := FFixture.Src;
    R := G.PanelRect(0);
    Target := DesignerDropTarget(D, G, Point(R.Left + 40, R.Top + 30), TTyDBEdit);
    AssertSame('a control dropped on the first panel goes into the grid', TWinControl(G), Target);
    E := TTyDBEdit.Create(D);
    E.Name := 'Dropped';
    E.Parent := Target;
    E.SetBounds(40, 30, 120, 26);
    AssertTrue('it sits in the first panel', (E.Left >= R.Left) and (E.Top >= R.Top) and
      (E.Left + E.Width <= R.Right) and (E.Top + E.Height <= R.Bottom));
    AssertTrue('it is shown in the designer', E.IsVisible);
    AssertSame('it takes the grid''s data source', FFixture.Src, E.DataSource);
    AssertSame('a second drop on top of it goes into the grid too', TWinControl(G),
      DesignerDropTarget(D, G, Point(E.Left + 5, E.Top + 5), TTyDBEdit));
    E.SetBounds(50, 44, 120, 26);
    AssertEquals('moved', 50, E.Left);
    AssertEquals('written once, as a child of the grid', 1, Occurrences('object Dropped', GridText(D)));
    E.Free;
    AssertEquals('deleted', 0, Occurrences('object Dropped', GridText(D)));
  finally
    D.Free;
  end;
end;

procedure TDBCtrlGridTest.TestOldFormTextLoadsInBothModes;
var
  F: TForm;
  G: TTyDBCtrlGrid;
  E, A: TTyDBEdit;
  L: TTyLabel;
  Designing: Boolean;
begin
  for Designing := False to True do
  begin
    F := NewForm(Designing);
    try
      ReadFormText(F, COldForm);
      G := F.FindComponent('Grid') as TTyDBCtrlGrid;
      E := F.FindComponent('CardName') as TTyDBEdit;
      A := F.FindComponent('CardAmount') as TTyDBEdit;
      L := F.FindComponent('CardNameLabel') as TTyLabel;
      if Designing then
      begin
        AssertSame('designer: in the grid', TWinControl(G), E.Parent);
        AssertSame('designer: the label too', TWinControl(G), L.Parent);
        AssertEquals('designer: tab order as written', 0, E.TabOrder);
        AssertEquals('designer: tab order as written', 1, A.TabOrder);
      end
      else
      begin
        AssertSame('run time: in the live panel', G.Panel, E.Parent);
        AssertSame('run time: the label too', G.Panel, L.Parent);
      end;
      AssertEquals('same place', 112, E.Left);
      AssertEquals('same place', 52, A.Top);
      AssertEquals('same place', 12, L.Left);
      AssertEquals(344, G.PanelWidth);
    finally
      F.Free;
    end;
  end;
end;

procedure TDBCtrlGridTest.TestDesignedTemplateIsWrittenOnceAndStable;
var
  D, R, D2: TForm;
  G: TTyDBCtrlGrid;
  E: TTyDBEdit;
  S1, S2, S3: string;
begin
  D := nil;
  R := nil;
  D2 := nil;
  try
    D := NewForm(True);
    ReadFormText(D, COldForm);
    G := D.FindComponent('Grid') as TTyDBCtrlGrid;
    E := TTyDBEdit.Create(D);
    E.Name := 'Added';
    E.Parent := DesignerDropTarget(D, G, Point(20, 66), TTyDBEdit);
    E.SetBounds(12, 60, 90, 26);
    E.DataField := 'ID';
    S1 := GridText(D);
    AssertEquals('the dropped control once', 1, Occurrences('object Added', S1));
    AssertEquals('the loaded ones once', 1, Occurrences('object CardName:', S1));
    AssertEquals('the grid and its four controls, nothing internal', 1 + 4,
      Occurrences('object ', S1));

    R := NewForm(False);
    ReadFormText(R, FormText(D));
    AssertSame('read at run time into the live panel',
      (R.FindComponent('Grid') as TTyDBCtrlGrid).Panel, (R.FindComponent('Added') as TControl).Parent);
    S2 := GridText(R);
    AssertEquals('written at run time as the designer wrote it', S1, S2);

    D2 := NewForm(True);
    ReadFormText(D2, FormText(R));
    S3 := GridText(D2);
    AssertEquals('and the designer writes it the same again', S1, S3);
  finally
    D2.Free;
    R.Free;
    D.Free;
  end;
end;

procedure TDBCtrlGridTest.TestTabMovesBetweenControlsAndAcrossRecords;
var
  E1, E2: TTyDBEdit;
begin
  FForm.SetBounds(0, 0, 500, 400);
  E1 := TTyDBEdit.Create(FForm);
  E1.Parent := FGrid.Panel;
  E1.SetBounds(8, 8, 80, 26);
  E1.DataField := 'Name';
  E2 := TTyDBEdit.Create(FForm);
  E2.Parent := FGrid.Panel;
  E2.SetBounds(100, 8, 80, 26);
  E2.DataField := 'Amount';
  FForm.Show;
  Application.ProcessMessages;
  E1.SetFocus;
  Application.ProcessMessages;
  AssertSame('the first control holds the focus', TWinControl(E1), FForm.ActiveControl);
  SendKey(E1, VK_TAB);
  Application.ProcessMessages;
  AssertSame('Tab goes to the next control of the panel', TWinControl(E2), FForm.ActiveControl);
  AssertEquals(1, FFixture.DS.FieldByName('ID').AsInteger);
  SendKey(E2, VK_TAB);
  Application.ProcessMessages;
  AssertEquals('Tab after the last control goes to the next record', 2,
    FFixture.DS.FieldByName('ID').AsInteger);
  AssertSame('and to its first control', TWinControl(E1), FForm.ActiveControl);
  FGrid.DoKey(cgkPriorTab);
  Application.ProcessMessages;
  AssertEquals('Shift+Tab before the first control goes back a record', 1,
    FFixture.DS.FieldByName('ID').AsInteger);
  AssertSame('to its last control', TWinControl(E2), FForm.ActiveControl);
end;

procedure TDBCtrlGridTest.TestEnterF2AndEscapeFromATemplateControl;
var
  E1: TTyDBEdit;
begin
  FForm.SetBounds(0, 0, 500, 400);
  E1 := TTyDBEdit.Create(FForm);
  E1.Parent := FGrid.Panel;
  E1.SetBounds(8, 8, 80, 26);
  E1.DataField := 'Name';
  FForm.Show;
  Application.ProcessMessages;
  E1.SetFocus;
  Application.ProcessMessages;
  AssertTrue('a focused template control is edit mode', FGrid.EditMode);
  SendKey(E1, VK_RETURN);
  Application.ProcessMessages;
  AssertSame('Enter in a template control gives the focus to the grid', TWinControl(FGrid),
    FForm.ActiveControl);
  AssertFalse(FGrid.EditMode);
  SendKey(FGrid, VK_RETURN);
  Application.ProcessMessages;
  AssertSame('Enter on the grid goes into the first control', TWinControl(E1), FForm.ActiveControl);
  SendKey(E1, VK_F2);
  Application.ProcessMessages;
  AssertSame('F2 leaves edit mode', TWinControl(FGrid), FForm.ActiveControl);
  SendKey(FGrid, VK_F2);
  Application.ProcessMessages;
  AssertSame('F2 on the grid enters it', TWinControl(E1), FForm.ActiveControl);
  FFixture.DS.Edit;
  FFixture.DS.FieldByName('Name').AsString := 'Changed';
  SendKey(E1, VK_ESCAPE);
  Application.ProcessMessages;
  AssertTrue('Escape in a template control cancels the record', FFixture.DS.State = dsBrowse);
  AssertEquals('Row 01', FFixture.DS.FieldByName('Name').AsString);
  AssertSame('and leaves edit mode', TWinControl(FGrid), FForm.ActiveControl);
end;

procedure TDBCtrlGridTest.TestChildKeyTableFollowsVCL;
var
  G: TGridAccess;
begin
  G := TGridAccess(FGrid);
  AssertTrue('Tab', G.ChildGridKey(VK_TAB, []) = cgkNextTab);
  AssertTrue('Shift+Tab', G.ChildGridKey(VK_TAB, [ssShift]) = cgkPriorTab);
  AssertTrue('Ctrl+Tab is not the grid''s', G.ChildGridKey(VK_TAB, [ssCtrl]) = cgkNull);
  AssertTrue('Enter', G.ChildGridKey(VK_RETURN, []) = cgkEditMode);
  AssertTrue('F2', G.ChildGridKey(VK_F2, []) = cgkEditMode);
  AssertTrue('Escape', G.ChildGridKey(VK_ESCAPE, []) = cgkCancel);
  AssertTrue('arrows stay the control''s', G.ChildGridKey(VK_DOWN, []) = cgkNull);
end;

procedure TDBCtrlGridTest.TestReplicasAreBuiltOnceAndRefreshedOnChange;
var
  Probe: TCountingProbe;
  Reads: TFieldReads;
  Bmp: TBitmap;
  Built, PerReplica, I, Row: Integer;

  procedure PaintGrid;
  begin
    Bmp.SetSize(FGrid.Width, FGrid.Height);
    FSeen.Clear;
    TGridAccess(FGrid).PaintWindow(Bmp.Canvas.Handle);
  end;

begin
  ProbeCreates := 0;
  Reads := TFieldReads.Create;
  Bmp := TBitmap.Create;
  PaintedText := FSeen;
  try
    Probe := TCountingProbe.Create(FForm);
    Probe.Parent := FGrid.Panel;
    Probe.SetBounds(8, 8, 145, 32);
    Probe.DataField := 'Name';
    AssertEquals('the template control', 1, ProbeCreates);
    FFixture.DS.FieldByName('Name').OnGetText := @Reads.GetText;
    PaintGrid;
    Built := ProbeCreates;
    AssertEquals('one replica for each other visible panel', 1 + 2, Built);
    PerReplica := Reads.Count div 2;
    AssertTrue('each replica read its record', PerReplica > 0);
    Reads.Count := 0;
    PaintGrid;
    AssertEquals('a second paint builds nothing', Built, ProbeCreates);
    AssertEquals('and reads no field', 0, Reads.Count);
    AssertTrue('and still shows the records', FSeen.IndexOf('Row 03@96') >= 0);

    FFixture.DS.MoveBy(1);   // inside the window
    PaintGrid;
    AssertEquals('the panel left behind gets its replica, once', Built + 1, ProbeCreates);
    Built := ProbeCreates;
    AssertTrue('it shows its record', FSeen.IndexOf('Row 01@96') >= 0);
    AssertTrue(FSeen.IndexOf('Row 03@96') >= 0);
    FFixture.DS.MoveBy(-1);
    Reads.Count := 0;
    PaintGrid;
    AssertEquals('moving inside the window builds nothing', Built, ProbeCreates);
    AssertEquals('only the panel left behind is read again', PerReplica, Reads.Count);
    AssertTrue(FSeen.IndexOf('Row 02@96') >= 0);
    FFixture.DS.MoveBy(1);

    FFixture.DS.Edit;
    FFixture.DS.FieldByName('Name').AsString := 'Edited';
    FFixture.DS.Post;
    FFixture.DS.MoveBy(1);
    PaintGrid;
    AssertTrue('a record edited while live shows its edit once left', FSeen.IndexOf('Edited@96') >= 0);

    FFixture.DS.MoveBy(10);   // the window scrolls
    PaintGrid;
    AssertEquals('scrolling builds nothing', Built, ProbeCreates);
    Row := FFixture.DS.FieldByName('ID').AsInteger;
    for I := 0 to 2 do
      if I <> FGrid.PanelIndex then
        AssertTrue('panel ' + IntToStr(I) + ' shows its record',
          FSeen.IndexOf(FixRowName(Row - FGrid.PanelIndex + I) + '@96') >= 0);

    FGrid.RowCount := 4;
    PaintGrid;
    AssertEquals('a new layout builds them again', Built + 3, ProbeCreates);
    Built := ProbeCreates;
    Probe.Left := Probe.Left + 4;
    PaintGrid;
    AssertEquals('so does a change of the template', Built + 3, ProbeCreates);
  finally
    FFixture.DS.FieldByName('Name').OnGetText := nil;
    PaintedText := nil;
    Bmp.Free;
    Reads.Free;
  end;
end;

initialization
  RegisterTest(TDBCtrlGridTest);
end.
