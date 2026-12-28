unit test.db.ctrlgrid;
{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Math, Controls, Graphics, Forms, LCLType, DB,
  fpcunit, testregistry, dbfixtures, tyControls.DB.CtrlGrid, tyControls.DB.Edits,
  tyControls.ScrollBar, tyControls.Controller, tyControls.BuiltinThemes,
  tyControls.ColorMath, tyControls.Css.Values, tyControls.Panel, tyControls.Painter,
  tyControls.Grid, tyControls.DB.Grid;

type
  TDBCtrlGridTest = class(TTestCase)
  private
    FForm: TForm;
    FFixture: TDbRowsFixture;
    FGrid: TTyDBCtrlGrid;
    FSeen: TStringList;
    FKeysSeen: Integer;
    FHeard: string;            { where AfterScroll was called }
    FLink: TTyGridEditLink;    { what GiveLink hands a grid }
    FEditor: TWinControl;      { what PickEditor does }
    procedure GiveLink(Sender: TObject; ACol, ARow: Integer; var ALink: TTyGridEditLink);
    procedure PickEditor(Sender: TObject; Column: TTyDBGridColumn; var Editor: TWinControl);
    procedure PaintPanel(Sender: TObject; ACanvas: TCanvas; AIndex: Integer;
      const ARect: TRect; ASelected: Boolean);
    procedure Press(AKey: Word);
    { A press on panel APanel, and the record it shows. }
    procedure PressPanel(APanel: Integer; AShift: TShiftState = []);
    function SeenIn(APanel: Integer): Integer;
    procedure DropTheNewOne(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    procedure RefuseIt(ADataSet: TDataSet);
    procedure HearScroll(ADataSet: TDataSet);
    procedure EditAgain(Sender: TObject);
    function TheBar: TTyScrollBar;
    procedure CtrlPress(AKey: Word);
    procedure CountKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure EatEsc(Sender: TObject; var Key: Word; Shift: TShiftState);
    { Ten panels at most, on record ARecord in panel APanel, painted once; Name in each. }
    function ShowPanels(ARecord, APanel: Integer): TTyDBEdit;
    { What the panels show, * after the live one, and where that stands. }
    function PaintedPanels(AEdit: TTyDBEdit): string;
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
    { #753 }
    procedure TestScrollBarIsPaintedAgainInANewStyle;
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
    procedure TestCloseAfterReplicaPaint;
    procedure TestLaterSourceStillHearsClose;
    procedure TestEscapeClosesComboDropDownFirst;
    procedure TestOnKeyDownCanTakeEscape;
    procedure TestKeyHandlerGoneWithGrid;
    procedure TestReplicasSurviveSourceAndDataSetChanges;
    procedure TestAnotherOpenDataset;
    procedure TestTheWindowMovesWithoutAWord;
    procedure TestAClickAfterTheWindowMoved;
    procedure TestTheWindowMovesWithoutBookmarks;
    procedure TestAClickThatGoesNowhere;
    procedure TestRoomForMorePanelsAtTheEnd;
    procedure TestRecordsGoAtTheEnd;
    procedure TestEscapeClosesDatePickerDropDownFirst;
    procedure TestOnKeyDownWithoutDataAndNotForAlt;
    procedure TestDesignerAreaIsTheRunTimeCell;
    procedure TestDesignerHatchesTheOtherPanels;
    procedure TestInheritedFormKeepsTheTemplate;
    procedure TestInvalidateReplicasRebuilds;
    { #788 }
    procedure TestAClickBesideANewRecord;
    procedure TestADoubleClickBesideANewRecord;
    procedure TestKeysAndCodeFromANewRecord;
    procedure TestAStepOfTheBarFromANewRecord;
    procedure TestTheProgramHearsOfTheRecord;
    procedure TestARecordThatIsEditedAgainIsLeft;
    procedure TestTabFromANewRecord;
    { #793 }
    procedure TestTheBarIsWhereTheNewRecordIs;
    procedure TestAStepOfTheBarIsThatOfTheKeys;
    procedure TestARefusalKeepsTheNewRecord;
    { #717 }
    procedure TestAnOpenCellEditorIsNotOnTheOtherRecords;
    procedure TestAnOpenRenameEditorIsNotOnTheOtherRecords;
    procedure TestWhatCodePutThereIsOnEveryRecord;
    procedure TestTheOtherPartsOfAControlAreOnEveryRecord;
    { #741 }
    procedure TestAHostEditorIsNotOnTheOtherRecords;
    procedure TestASelectedEditorIsNotOnTheOtherRecords;
    procedure TestItDoesNotTakeTheGridAlong;
    { #532 leftover: a grid in the panel }
    procedure TestEscapeInANestedGridCancelsTheCellFirst;
    procedure TestF2InANestedGridOpensItsEditor;
    procedure TestEscapeInANestedAlwaysShownEditor;
    procedure TestEscapeInANestedDBGridCancelsItsOwnRecordFirst;
    procedure TestEscapeInAnEditOrMemoCancelsTheRecord;
    { #536 / #532: a hot key in the template, the form without a default / cancel button. }
    procedure TestEnterInATemplateHotKeyLeavesEditMode;
    procedure TestEscInATemplateHotKeyCancelsTheRecord;
  end;

implementation

uses
  LMessages, BufDataset, test.db.grid.nav, tyControls.TyLabel, tyControls.DB.Lists, tyControls.ComboBox,
  tyControls.DB.DateTime, tyControls.Columns, tyControls.Edit,
  tyControls.Memo, tyControls.HotKey, tyControls.Button,
  tyControls.ListGroupPanel, tyControls.ListView, tyControls.TreeView, tyControls.ScrollBox;

type
  TGridAccess = class(TTyDBCtrlGrid);
  TBarAccess = class(TTyScrollBar);
  TWindowAccess = class(TTyCustomDBEdit);
  TCustomControlAccess = class(TCustomControl);
  TComponentAccess = class(TComponent);
  TFieldDataLinkAccessHack = TDataLink;

  TRecordPaintProbe = class(TTyDBEdit)
  protected
    procedure Paint; override;
  end;

  { Counts every instance made: the live template control and each replica of it. }
  TCountingProbe = class(TRecordPaintProbe)
  public
    constructor Create(AOwner: TComponent); override;
  end;

  { An editor of the application's: the form owns it, and it may stand on a holder of its own
    (InHolder), which the grid is not told of. }
  THostEditLink = class(TTyGridEditLink)
  public
    Edit: TCountingProbe;
    Holder: TTyPanel;
    InHolder: Boolean;
    function  CreateEditor(AParent: TWinControl; ACol, ARow: Integer): TWinControl; override;
    procedure SetBounds(const ARect: TRect); override;
    function  GetValue: string; override;
    procedure SetValue(const AValue: string); override;
    procedure FocusEditor; override;
    procedure ReleaseEditor; override;
  end;

  TNoBookmarks = class(TDbMemDataset)
  protected
    function GetBookmarkFlag(Buffer: TRecordBuffer): TBookmarkFlag; override;
  end;

  TFieldReads = class
    Count: Integer;
    procedure GetText(Sender: TField; var aText: string; DisplayText: Boolean);
  end;

var
  PaintedText: TStringList;
  ProbeCreates: Integer;

{ So GetBookmark has none to give. }
function TNoBookmarks.GetBookmarkFlag(Buffer: TRecordBuffer): TBookmarkFlag;
begin
  Result := inherited GetBookmarkFlag(Buffer);
  if Result = bfCurrent then Result := bfInserted;
end;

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

function THostEditLink.CreateEditor(AParent: TWinControl; ACol, ARow: Integer): TWinControl;
begin
  if Edit = nil then
  begin
    Holder := TTyPanel.Create(AParent.Owner);
    Edit := TCountingProbe.Create(AParent.Owner);
  end;
  if InHolder then
  begin
    Holder.Parent := AParent;
    Holder.Visible := True;
    Edit.Parent := Holder;
  end
  else
    Edit.Parent := AParent;
  Edit.Visible := True;
  Result := Edit;
end;

procedure THostEditLink.SetBounds(const ARect: TRect);
begin
  if not InHolder then Edit.BoundsRect := ARect
  else
  begin
    Holder.BoundsRect := ARect;
    Edit.SetBounds(2, 2, ARect.Right - ARect.Left - 4, ARect.Bottom - ARect.Top - 4);
  end;
end;

function THostEditLink.GetValue: string;
begin
  Result := Edit.Text;
end;

procedure THostEditLink.SetValue(const AValue: string);
begin
  Edit.Text := AValue;
end;

procedure THostEditLink.FocusEditor;
begin
end;

procedure THostEditLink.ReleaseEditor;
begin
  Edit.Visible := False;
  Holder.Visible := False;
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

procedure TDBCtrlGridTest.GiveLink(Sender: TObject; ACol, ARow: Integer;
  var ALink: TTyGridEditLink);
begin
  ALink := FLink;
end;

procedure TDBCtrlGridTest.PickEditor(Sender: TObject; Column: TTyDBGridColumn;
  var Editor: TWinControl);
begin
  Editor := FEditor;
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
  CtrlPress(VK_DELETE);
  AssertEquals(CFixRowCount, FFixture.DS.RecordCount);
  FGrid.AllowDelete := True;
  Press(VK_DELETE);
  AssertEquals('VCL: Delete alone deletes nothing', CFixRowCount, FFixture.DS.RecordCount);
  CtrlPress(VK_DELETE);
  AssertEquals('Ctrl+Delete deletes', CFixRowCount - 1, FFixture.DS.RecordCount);
end;

procedure TDBCtrlGridTest.CtrlPress(AKey: Word);
begin
  TGridAccess(FGrid).KeyDown(AKey, [ssCtrl]);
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

{ Its arrows are in the colour the grid's StyleOverride gives. }
procedure TDBCtrlGridTest.TestScrollBarIsPaintedAgainInANewStyle;
var
  Bar: TTyScrollBar;
  Before: Cardinal;
  I: Integer;
begin
  Bar := nil;
  for I := 0 to FGrid.ControlCount - 1 do
    if FGrid.Controls[I] is TTyScrollBar then Bar := TTyScrollBar(FGrid.Controls[I]);
  AssertNotNull(Bar);
  AssertTrue('there is something to scroll', Bar.Enabled);
  FGrid.Invalidate;
  Before := TBarAccess(Bar).FInvalidations;
  FGrid.StyleOverride := '--scrollbar-arrow: #AA00AA;';
  AssertTrue(TBarAccess(Bar).FInvalidations > Before);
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

{ VCL: THotKey answers WM_GETDLGCODE without DLGC_WANTALLKEYS, so the grid's CM_CHILDKEY takes
  Enter before the hot key would record it. Mutation: the hot key recording the bare Enter in
  KeyDown (before the parents' ChildKey) keeps the focus in it and records Enter. }
procedure TDBCtrlGridTest.TestEnterInATemplateHotKeyLeavesEditMode;
var
  H: TTyHotKey;
  E1: TTyDBEdit;
begin
  FForm.SetBounds(0, 0, 500, 400);
  H := TTyHotKey.Create(FForm);
  H.Parent := FGrid.Panel;
  H.SetBounds(8, 8, 80, 26);
  H.HotKey := scCtrl or VK_S;
  E1 := TTyDBEdit.Create(FForm);
  E1.Parent := FGrid.Panel;
  E1.SetBounds(100, 8, 80, 26);
  E1.DataField := 'Name';
  FForm.Show;
  Application.ProcessMessages;
  H.SetFocus;
  Application.ProcessMessages;
  AssertTrue('setup: a focused template control is edit mode', FGrid.EditMode);
  AssertNull('setup: no default button', FForm.DefaultControl);
  SendKey(H, VK_RETURN);
  Application.ProcessMessages;
  AssertSame('Enter goes to the grid, as VCL''s CM_CHILDKEY', TWinControl(FGrid),
    FForm.ActiveControl);
  AssertFalse('edit mode left', FGrid.EditMode);
  AssertEquals('the hot key records nothing: $' + IntToHex(H.HotKey, 4), scCtrl or VK_S, H.HotKey);
end;

{ Escape is the grid's before the control sees it (its application key handler). }
procedure TDBCtrlGridTest.TestEscInATemplateHotKeyCancelsTheRecord;
var
  H: TTyHotKey;
  E1: TTyDBEdit;
begin
  FForm.SetBounds(0, 0, 500, 400);
  H := TTyHotKey.Create(FForm);
  H.Parent := FGrid.Panel;
  H.SetBounds(8, 8, 80, 26);
  H.HotKey := scCtrl or VK_S;
  E1 := TTyDBEdit.Create(FForm);
  E1.Parent := FGrid.Panel;
  E1.SetBounds(100, 8, 80, 26);
  E1.DataField := 'Name';
  FForm.Show;
  Application.ProcessMessages;
  H.SetFocus;
  Application.ProcessMessages;
  FFixture.DS.Edit;
  FFixture.DS.FieldByName('Name').AsString := 'Changed';
  SendKey(H, VK_ESCAPE);
  Application.ProcessMessages;
  AssertTrue('Escape cancels the record', FFixture.DS.State = dsBrowse);
  AssertEquals('Row 01', FFixture.DS.FieldByName('Name').AsString);
  AssertSame('and leaves edit mode', TWinControl(FGrid), FForm.ActiveControl);
  AssertEquals('the hot key records nothing', scCtrl or VK_S, H.HotKey);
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

procedure TDBCtrlGridTest.EatEsc(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then Key := 0;
end;

procedure TDBCtrlGridTest.TestCloseAfterReplicaPaint;
var
  E: TTyDBEdit;
  Bmp: TBitmap;
begin
  E := TTyDBEdit.Create(FForm);
  E.Parent := FGrid.Panel;
  E.SetBounds(8, 8, 120, 26);
  E.DataField := 'Name';
  Bmp := TBitmap.Create;
  try
    Bmp.SetSize(FGrid.Width, FGrid.Height);
    TGridAccess(FGrid).PaintWindow(Bmp.Canvas.Handle);
  finally
    Bmp.Free;
  end;
  FFixture.DS.Close;   // must not raise
  AssertFalse(FFixture.DS.Active);
end;

procedure TDBCtrlGridTest.TestLaterSourceStillHearsClose;
var
  E, Outside: TTyDBEdit;
  Src2: TDataSource;
  Bmp: TBitmap;
begin
  E := TTyDBEdit.Create(FForm);
  E.Parent := FGrid.Panel;
  E.SetBounds(8, 8, 120, 26);
  E.DataField := 'Name';
  Bmp := TBitmap.Create;
  try
    Bmp.SetSize(FGrid.Width, FGrid.Height);
    TGridAccess(FGrid).PaintWindow(Bmp.Canvas.Handle);
  finally
    Bmp.Free;
  end;
  Src2 := TDataSource.Create(FForm);
  Src2.DataSet := FFixture.DS;
  Outside := TTyDBEdit.Create(FForm);
  Outside.Parent := FForm;
  Outside.DataField := 'Name';
  Outside.DataSource := Src2;
  AssertEquals('Row 01', Outside.Text);
  try
    FFixture.DS.Close;
  except
    on X: Exception do Fail('Close raised ' + X.ClassName + ': ' + X.Message);
  end;
  AssertTrue('a data source registered after the replicas'' one hears the close',
    TFieldDataLinkAccessHack(Pointer(Outside.Perform(CM_GETDATALINK, 0, 0))).Active = False);
end;

procedure TDBCtrlGridTest.TestEscapeClosesComboDropDownFirst;
var
  C: TTyDBComboBox;
begin
  FForm.SetBounds(0, 0, 500, 400);
  C := TTyDBComboBox.Create(FForm);
  C.Parent := FGrid.Panel;
  C.SetBounds(8, 8, 120, 26);
  C.DataField := 'Name';
  C.Items.Add('A');
  C.Items.Add('B');
  FForm.Show;
  Application.ProcessMessages;
  C.SetFocus;
  Application.ProcessMessages;
  FFixture.DS.Edit;
  FFixture.DS.FieldByName('Name').AsString := 'Changed';
  C.DroppedDown := True;
  Application.ProcessMessages;
  AssertTrue('dropped down', C.DroppedDown);
  AssertSame('combo still focused', TWinControl(C), FForm.ActiveControl);
  SendKey(C, VK_ESCAPE);
  Application.ProcessMessages;
  AssertTrue('Escape with the list open keeps the record in edit', FFixture.DS.State = dsEdit);
  AssertFalse('and closes the list', C.DroppedDown);
end;

procedure TDBCtrlGridTest.TestOnKeyDownCanTakeEscape;
var
  E1: TTyDBEdit;
begin
  FForm.SetBounds(0, 0, 500, 400);
  E1 := TTyDBEdit.Create(FForm);
  E1.Parent := FGrid.Panel;
  E1.SetBounds(8, 8, 80, 26);
  E1.DataField := 'Name';
  FGrid.OnKeyDown := @EatEsc;
  FForm.Show;
  Application.ProcessMessages;
  E1.SetFocus;
  Application.ProcessMessages;
  FFixture.DS.Edit;
  FFixture.DS.FieldByName('Name').AsString := 'Changed';
  SendKey(E1, VK_ESCAPE);
  Application.ProcessMessages;
  AssertTrue('VCL: OnKeyDown setting Key := 0 keeps the grid from cancelling',
    FFixture.DS.State = dsEdit);
end;

procedure TDBCtrlGridTest.TestKeyHandlerGoneWithGrid;
var
  E1, Other: TTyDBEdit;
begin
  FForm.SetBounds(0, 0, 500, 400);
  E1 := TTyDBEdit.Create(FForm);
  E1.Parent := FGrid.Panel;
  E1.SetBounds(8, 8, 80, 26);
  E1.DataField := 'Name';
  Other := TTyDBEdit.Create(FForm);
  Other.Parent := FForm;
  Other.SetBounds(8, 330, 80, 26);
  FForm.Show;
  Application.ProcessMessages;
  E1.SetFocus;
  Application.ProcessMessages;
  FGrid.Free;
  FGrid := nil;
  Application.ProcessMessages;
  Other.SetFocus;
  SendKey(Other, VK_ESCAPE);
  SendKey(Other, VK_F2);
  Application.ProcessMessages;
end;

procedure TDBCtrlGridTest.CountKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  Inc(FKeysSeen);
end;

{ #776: the grid gets another dataset, which is open already and stands on some record. The panels
  show that one and those next to it. }
procedure TDBCtrlGridTest.TestAnotherOpenDataset;
const
  CRows: array[0..2] of Integer = (3, 1, 2);
  CCols: array[0..2] of Integer = (1, 3, 2);
  CDown: array[0..6] of Integer = (0, 2, 3, 6, 9, 25, 39);
var
  Shape, Was, Down, Way, I: Integer;
  What, Want: string;
  E: TTyDBEdit;
  Bmp: TBitmap;
  Other: TDbPacketDataset;
  Src: TDataSource;
  Room: TDataLink;

  procedure PaintGrid;
  begin
    Bmp.SetSize(FGrid.Width, FGrid.Height);
    FSeen.Clear;
    TGridAccess(FGrid).PaintWindow(Bmp.Canvas.Handle);
  end;

begin
  E := TRecordPaintProbe.Create(FForm);
  E.Parent := FGrid.Panel;
  E.SetBounds(8, 8, 120, 26);
  E.DataField := 'Name';
  FGrid.SetBounds(0, 0, 640, 480);
  Bmp := TBitmap.Create;
  PaintedText := FSeen;
  try
    for Shape := 0 to 2 do
      for Was := 0 to 1 do
        for Down := 0 to High(CDown) do
          for Way := 0 to 5 do
          begin
            What := Format('shape %d, was %d, on %d, way %d: ', [Shape, Was, CDown[Down], Way]);
            FGrid.RowCount := CRows[Shape];
            FGrid.ColCount := CCols[Shape];
            FFixture.DS.First;
            FFixture.DS.MoveBy(20 * Was);
            PaintGrid;
            Other := TDbPacketDataset.Create(nil);
            Src := TDataSource.Create(nil);
            Room := TDataLink.Create;
            try
              Other.FieldDefs.Add('ID', ftInteger);
              Other.FieldDefs.Add('Name', ftString, 20);
              Other.Total := 40;
              { made before its dataset is open }
              if Way = 4 then FFixture.Src.DataSet := Other;
              Other.Open;
              { a larger control shows it, too }
              if Way = 3 then
              begin
                Src.DataSet := Other;
                Room.DataSource := Src;
                Room.BufferCount := 25;
              end;
              if Way <> 5 then Other.MoveBy(CDown[Down]);
              if Way in [1, 5] then
              begin
                FFixture.DS.DisableControls;
                Other.DisableControls;
              end;
              if Way = 2 then
              begin
                Src.DataSet := Other;
                FGrid.DataSource := Src;
              end
              else
                FFixture.Src.DataSet := Other;
              if Way = 5 then Other.MoveBy(CDown[Down]);
              if Way in [1, 5] then
              begin
                Other.EnableControls;
                FFixture.DS.EnableControls;
              end;

              PaintGrid;
              AssertEquals(What + 'panels', CRows[Shape] * CCols[Shape], FGrid.PanelCount);
              Want := '';
              for I := 0 to FGrid.PanelCount - 1 do
                if I <> FGrid.PanelIndex then
                  Want := Want + Format('n%d@96 ', [CDown[Down] + 1 + I - FGrid.PanelIndex]);
              FSeen.Delimiter := ' ';
              AssertEquals(What + 'the others', Trim(Want), FSeen.DelimitedText);
              AssertEquals(What + 'its own', Format('n%d', [CDown[Down] + 1]), E.Text);
              FGrid.PanelIndex := 0;
              Want := Copy(Want, 1, Pos('@', Want) - 1);
              if CDown[Down] > 0 then AssertEquals(What + 'the first one', Want, E.Text);
            finally
              FGrid.DataSource := FFixture.Src;
              FFixture.Src.DataSet := FFixture.DS;
              Room.Free;
              Src.Free;
              Other.Free;
            end;
          end;
  finally
    PaintedText := nil;
    Bmp.Free;
  end;
end;

function TDBCtrlGridTest.ShowPanels(ARecord, APanel: Integer): TTyDBEdit;
var
  I: Integer;
begin
  for I := FGrid.Panel.ControlCount - 1 downto 0 do
    if FGrid.Panel.Controls[I] is TTyDBEdit then FGrid.Panel.Controls[I].Free;
  FGrid.RowCount := 10;
  FGrid.PanelHeight := 80;
  FGrid.SetBounds(0, 0, 400, 340);
  AssertEquals('setup: four panels', 4, FGrid.PanelCount);
  FFixture.DS.First;
  FFixture.DS.MoveBy(ARecord - 1 + 3 - APanel);    { it is in the last panel }
  FGrid.PanelIndex := APanel;
  AssertEquals('setup: the panel', APanel, FGrid.PanelIndex);
  AssertEquals('setup: the record', ARecord, FFixture.DS.FieldByName('ID').AsInteger);
  Result := TRecordPaintProbe.Create(FForm);
  Result.Parent := FGrid.Panel;
  Result.SetBounds(8, 8, 120, 26);
  Result.DataField := 'ID';
  PaintedPanels(Result);
end;

function TDBCtrlGridTest.PaintedPanels(AEdit: TTyDBEdit): string;
var
  Bmp: TBitmap;
  I, Live: Integer;
begin
  Bmp := TBitmap.Create;
  PaintedText := FSeen;
  try
    Bmp.SetSize(FGrid.Width, FGrid.Height);
    FSeen.Clear;
    TGridAccess(FGrid).PaintWindow(Bmp.Canvas.Handle);
    Live := FGrid.Panel.Top div FGrid.Panel.Height * FGrid.ColCount
      + FGrid.Panel.Left div FGrid.Panel.Width;
    if Live <= FSeen.Count then FSeen.Insert(Live, AEdit.Text + '*');
    Result := '';
    for I := 0 to FSeen.Count - 1 do
      Result := Result + StringReplace(FSeen[I], '@96', '', []) + ' ';
  finally
    PaintedText := nil;
    Bmp.Free;
  end;
end;

{ The panels show other records of the table when the grid is made smaller and larger again before
  it is painted, as on a page that is not in front. So they do when another control on the dataset
  gets room for more records, or needs fewer: the dataset tells nobody then. }
procedure TDBCtrlGridTest.TestTheWindowMovesWithoutAWord;
var
  Way, Rec, Panel, I, First: Integer;
  What, Want: string;
  E: TTyDBEdit;
  Room: TDataLink;
begin
  for Way := 0 to 3 do
    for Rec := 9 to 14 do
      for Panel := 0 to 3 do
      begin
        What := Format('way %d, record %d in panel %d', [Way, Rec, Panel]);
        E := ShowPanels(Rec, Panel);
        Room := TDataLink.Create;
        try
          case Way of
            0: begin FGrid.Height := 170; FGrid.Height := 340; end;
            1: begin FGrid.Height := 660; FGrid.Height := 340; end;
            2: begin Room.DataSource := FFixture.Src; Room.BufferCount := 20; end;
            3: begin
                 Room.DataSource := FFixture.Src;
                 Room.BufferCount := 20;
                 PaintedPanels(E);
                 Room.DataSource := nil;
               end;
          end;
          First := Rec - FGrid.PanelIndex;
          Want := '';
          for I := First to First + FGrid.PanelCount - 1 do
          begin
            Want := Want + IntToStr(I);
            if I = Rec then Want := Want + '*';
            Want := Want + ' ';
          end;
          AssertEquals(What, Want, PaintedPanels(E));
          AssertEquals(What + ', painted again', Want, PaintedPanels(E));
        finally
          Room.Free;
        end;
      end;
end;

{ Nor is it painted when another control moves the window. The user clicks on what he sees. }
procedure TDBCtrlGridTest.TestAClickAfterTheWindowMoved;
var
  Panel, Click: Integer;
  What: string;
  E: TTyDBEdit;
  Room: TDataLink;
begin
  for Panel := 0 to 3 do
    for Click := 0 to 3 do
    begin
      What := Format('record 12 in panel %d, a click on %d', [Panel, Click]);
      E := ShowPanels(12, Panel);
      Room := TDataLink.Create;
      try
        Room.DataSource := FFixture.Src;
        Room.BufferCount := 20;
        TGridAccess(FGrid).MouseDown(mbLeft, [ssLeft], 20, Click * FGrid.Panel.Height + 60);
        AssertEquals(What, IntToStr(12 - Panel + Click), E.Text);
      finally
        Room.Free;
      end;
    end;
end;

{ The records of a dataset without bookmarks cannot be told from one another: the panels read them
  each time. }
procedure TDBCtrlGridTest.TestTheWindowMovesWithoutBookmarks;
var
  E: TTyDBEdit;
  Room: TDataLink;
  Other: TNoBookmarks;
  I: Integer;
begin
  E := ShowPanels(12, 0);
  Room := TDataLink.Create;
  Other := TNoBookmarks.Create(nil);
  try
    Other.FieldDefs.Add('ID', ftInteger);
    Other.CreateTable;
    Other.Open;
    for I := 1 to 40 do Other.AppendRecord([I]);
    Other.First;
    FFixture.Src.DataSet := Other;
    Other.MoveBy(14);
    FGrid.PanelIndex := 0;
    AssertTrue('setup: it has none', Other.GetBookmark = nil);
    AssertEquals('12* 13 14 15 ', PaintedPanels(E));
    Room.DataSource := FFixture.Src;
    Room.BufferCount := 20;
    AssertEquals('setup: it has moved', 1, FGrid.PanelIndex);
    AssertEquals('11 12* 13 14 ', PaintedPanels(E));
  finally
    FFixture.Src.DataSet := FFixture.DS;
    Room.Free;
    Other.Free;
  end;
end;

{ The current panel again, which is no move and posts nothing; beside the panels; and on a panel
  that has no record. }
procedure TDBCtrlGridTest.TestAClickThatGoesNowhere;
var
  Two: TTyDBEdit;
begin
  Two := ShowPanels(12, 1);
  FFixture.DS.Edit;
  TGridAccess(FGrid).MouseDown(mbLeft, [ssLeft], 20, FGrid.Panel.Top + 60);
  AssertTrue('still in edit', FFixture.DS.State = dsEdit);
  TGridAccess(FGrid).MouseDown(mbLeft, [ssLeft], FGrid.Panel.Width + 5, 60);
  TGridAccess(FGrid).MouseDown(mbLeft, [ssLeft], 20, 4 * FGrid.Panel.Height + 5);
  AssertTrue('beside them', FFixture.DS.State = dsEdit);
  AssertEquals('12', Two.Text);
  FFixture.DS.Cancel;
  FFixture.DS.Filter := 'ID < 3';
  FFixture.DS.Filtered := True;
  FFixture.DS.First;
  AssertEquals('setup: two records', 2, FGrid.PanelCount);
  TGridAccess(FGrid).MouseDown(mbLeft, [ssLeft], 20, 3 * FGrid.Panel.Height + 20);
  AssertEquals('no record there', '1', Two.Text);
  FFixture.DS.Close;
  TGridAccess(FGrid).MouseDown(mbLeft, [ssLeft], 20, 20);
end;

{ A table of a few records more than there are panels, and room for more of these. The grid goes up as
  far as it can, and where no record is left the panels are empty: none shows one that another panel
  shows, too. }
procedure TDBCtrlGridTest.TestRoomForMorePanelsAtTheEnd;
var
  Way, Rec, Panel, Panels, I, First: Integer;
  What, Want: string;
  E: TTyDBEdit;
begin
  FFixture.DS.Filter := 'ID <= 7';
  FFixture.DS.Filtered := True;
  for Way := 0 to 3 do
    for Rec := 4 to 7 do
      for Panel := Rec - 4 to 3 do
      begin
        What := Format('way %d, record %d in panel %d', [Way, Rec, Panel]);
        E := ShowPanels(Rec, Panel);
        case Way of
          0: begin FGrid.Height := 420; Panels := 5; end;
          1: begin FGrid.Height := 820; Panels := 10; end;
          2: begin FGrid.RowCount := 4; FGrid.RowCount := 6; Panels := 6; end;
          3: begin FGrid.RowCount := 4; FGrid.ColCount := 2; Panels := 8; end;
        end;
        if Panels > 7 then Panels := 7;
        AssertEquals(What + ': with a record', Panels, FGrid.PanelCount);
        First := Rec - FGrid.PanelIndex;
        Want := '';
        for I := First to Min(First + Panels - 1, 7) do
        begin
          Want := Want + IntToStr(I);
          if I = Rec then Want := Want + '*';
          Want := Want + ' ';
        end;
        AssertEquals(What, Want, PaintedPanels(E));
        AssertEquals(What + ': the current one', IntToStr(Rec), E.Text);
        FGrid.ColCount := 1;
      end;
end;

{ Some are deleted at once, or a filter hides them. }
procedure TDBCtrlGridTest.TestRecordsGoAtTheEnd;
var
  E: TTyDBEdit;
begin
  FFixture.DS.Filter := 'ID <= 7';
  FFixture.DS.Filtered := True;
  E := ShowPanels(7, 3);
  FFixture.DS.DisableControls;
  FFixture.DS.Delete;
  FFixture.DS.Delete;
  FFixture.DS.Delete;
  FFixture.DS.EnableControls;
  AssertEquals('1 2 3 4* ', PaintedPanels(E));
  FFixture.DS.Filter := 'ID <= 3';
  FFixture.DS.Last;
  AssertEquals('1 2 3* ', PaintedPanels(E));
end;

procedure TDBCtrlGridTest.TestReplicasSurviveSourceAndDataSetChanges;
var
  E: TTyDBEdit;
  Bmp: TBitmap;
  Own: TBufDataset;
  OwnSrc: TDataSource;

  procedure PaintGrid;
  begin
    Bmp.SetSize(FGrid.Width, FGrid.Height);
    FSeen.Clear;
    TGridAccess(FGrid).PaintWindow(Bmp.Canvas.Handle);
  end;

begin
  E := TRecordPaintProbe.Create(FForm);
  E.Parent := FGrid.Panel;
  E.SetBounds(8, 8, 120, 26);
  E.DataField := 'Name';
  Bmp := TBitmap.Create;
  PaintedText := FSeen;
  Own := TBufDataset.Create(nil);
  OwnSrc := TDataSource.Create(nil);
  try
    PaintGrid;
    FFixture.Src.DataSet := nil;          // the data source switched away
    PaintGrid;
    FFixture.Src.DataSet := FFixture.DS;  // and back
    PaintGrid;
    AssertTrue('back on the dataset, the panels read it', FSeen.IndexOf('Row 02@96') >= 0);
    FFixture.DS.Filter := 'ID > 2';
    FFixture.DS.Filtered := True;         // a filter change
    PaintGrid;
    AssertTrue('the filtered records', FSeen.IndexOf('Row 04@96') >= 0);
    AssertTrue('not the ones filtered out', FSeen.IndexOf('Row 02@96') < 0);
    FFixture.DS.Filtered := False;
    FFixture.DS.First;
    PaintGrid;
    AssertTrue(FSeen.IndexOf('Row 02@96') >= 0);
    { A dataset of the grid's own, freed before the grid. }
    Own.FieldDefs.Add('Name', ftString, 20);
    Own.CreateDataset;
    Own.AppendRecord(['One']);
    Own.AppendRecord(['Two']);
    Own.First;
    OwnSrc.DataSet := Own;
    FGrid.DataSource := OwnSrc;
    PaintGrid;
    AssertTrue('the other dataset', FSeen.IndexOf('Two@96') >= 0);
    FreeAndNil(Own);
    PaintGrid;
    FGrid.DataSource := FFixture.Src;
    PaintGrid;
    AssertTrue(FSeen.IndexOf('Row 02@96') >= 0);
    { The grid freed while its dataset is open, after its replicas were built. }
    FreeAndNil(FGrid);
    FFixture.DS.Next;
    FFixture.DS.Close;
    FFixture.DS.Open;
  finally
    PaintedText := nil;
    OwnSrc.Free;
    Own.Free;
    Bmp.Free;
  end;
end;

procedure TDBCtrlGridTest.TestEscapeClosesDatePickerDropDownFirst;
var
  P: TTyDBDateTimePicker;
begin
  FForm.SetBounds(0, 0, 500, 400);
  P := TTyDBDateTimePicker.Create(FForm);
  P.Parent := FGrid.Panel;
  P.SetBounds(8, 8, 150, 26);
  FForm.Show;
  Application.ProcessMessages;
  P.SetFocus;
  Application.ProcessMessages;
  FFixture.DS.Edit;
  FFixture.DS.FieldByName('Name').AsString := 'Changed';
  P.DroppedDown := True;
  Application.ProcessMessages;
  if not P.DroppedDown then Fail('the picker would not drop down here');
  SendKey(TWinControl(FForm.ActiveControl), VK_ESCAPE);
  Application.ProcessMessages;
  AssertTrue('Escape with the calendar open keeps the record in edit', FFixture.DS.State = dsEdit);
  AssertFalse('and closes it', P.DroppedDown);
  SendKey(TWinControl(FForm.ActiveControl), VK_ESCAPE);
  Application.ProcessMessages;
  AssertTrue('closed, Escape cancels the record', FFixture.DS.State = dsBrowse);
end;

procedure TDBCtrlGridTest.TestOnKeyDownWithoutDataAndNotForAlt;
var
  E1: TTyDBEdit;
begin
  FGrid.DataSource := nil;
  FForm.SetBounds(0, 0, 500, 400);
  E1 := TTyDBEdit.Create(FForm);
  E1.Parent := FGrid.Panel;
  E1.SetBounds(8, 8, 80, 26);
  FGrid.OnKeyDown := @CountKey;
  FGrid.Panel.Visible := True;
  FForm.Show;
  Application.ProcessMessages;
  FKeysSeen := 0;
  E1.Perform(CN_KEYDOWN, VK_A, 0);
  AssertEquals('VCL: OnKeyDown sees a template control''s key with no data', 1, FKeysSeen);
  E1.Perform(CN_SYSKEYDOWN, VK_A, $20000000);   // Alt+A
  AssertEquals('but not an Alt key', 1, FKeysSeen);
end;

procedure TDBCtrlGridTest.TestDesignerAreaIsTheRunTimeCell;
var
  D: TForm;
  G: TTyDBCtrlGrid;
  R: TRect;
begin
  D := NewForm(True);
  try
    G := TTyDBCtrlGrid.Create(D);
    G.Parent := D;
    G.PanelWidth := 300;
    G.Width := 180;   // narrower than a panel
    R := G.ClientRect;
    TGridAccess(G).AdjustClientRect(R);
    AssertTrue('the designer lays out in the cell the panel gets at run time',
      EqualRect(G.PanelRect(0), R));
    AssertTrue('which is clamped', R.Right < 300);
  finally
    D.Free;
  end;
end;

procedure TDBCtrlGridTest.TestDesignerHatchesTheOtherPanels;
var
  F: TForm;
  G: TTyDBCtrlGrid;
  Bmp: TBitmap;
  R: TRect;
  Designing: Boolean;
  X, Y, Differ: Integer;
  Plain: array of TColor;
begin
  Plain := nil;
  for Designing := False to True do
  begin
    F := NewForm(Designing);
    Bmp := TBitmap.Create;
    try
      G := TTyDBCtrlGrid.Create(F);
      G.Parent := F;
      Bmp.SetSize(G.Width, G.Height);
      TGridAccess(G).PaintWindow(Bmp.Canvas.Handle);
      R := G.PanelRect(1);
      if not Designing then
      begin
        SetLength(Plain, (R.Right - R.Left) * (R.Bottom - R.Top));
        for Y := R.Top to R.Bottom - 1 do
          for X := R.Left to R.Right - 1 do
            Plain[(Y - R.Top) * (R.Right - R.Left) + X - R.Left] := Bmp.Canvas.Pixels[X, Y];
      end
      else
      begin
        Differ := 0;
        for Y := R.Top to R.Bottom - 1 do
          for X := R.Left to R.Right - 1 do
            if Bmp.Canvas.Pixels[X, Y] <> Plain[(Y - R.Top) * (R.Right - R.Left) + X - R.Left] then
              Inc(Differ);
        AssertTrue('the second panel is hatched in the designer (' + IntToStr(Differ) + ')',
          Differ > (R.Right - R.Left) * 2);
      end;
    finally
      Bmp.Free;
      F.Free;
    end;
  end;
end;

const
  CAncestor =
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
    '    object A1: TTyDBEdit'#10 +
    '      Left = 8'#10 +
    '      Height = 26'#10 +
    '      Top = 8'#10 +
    '      Width = 90'#10 +
    '      TabOrder = 0'#10 +
    '    end'#10 +
    '    object A2: TTyDBEdit'#10 +
    '      Left = 108'#10 +
    '      Height = 26'#10 +
    '      Top = 8'#10 +
    '      Width = 90'#10 +
    '      TabOrder = 1'#10 +
    '    end'#10 +
    '    object A3: TTyDBEdit'#10 +
    '      Left = 208'#10 +
    '      Height = 26'#10 +
    '      Top = 8'#10 +
    '      Width = 90'#10 +
    '      TabOrder = 2'#10 +
    '    end'#10 +
    '  end'#10 +
    'end'#10;
  { The descendant moves A3 first, puts A1 last in the tab order and adds one. }
  CDescendant =
    'inherited Form1: TForm'#10 +
    '  inherited Grid: TTyDBCtrlGrid'#10 +
    '    inherited A1: TTyDBEdit'#10 +
    '      Top = 50'#10 +
    '      TabOrder = 2'#10 +
    '    end'#10 +
    '    inherited A3: TTyDBEdit [0]'#10 +
    '      TabOrder = 0'#10 +
    '    end'#10 +
    '    object Added: TTyDBEdit [3]'#10 +
    '      Left = 8'#10 +
    '      Height = 26'#10 +
    '      Top = 60'#10 +
    '      Width = 90'#10 +
    '      TabOrder = 3'#10 +
    '    end'#10 +
    '  end'#10 +
    'end'#10;

function ByTabOrder(A, B: Pointer): Integer;
begin
  Result := TWinControl(A).TabOrder - TWinControl(B).TabOrder;
end;

function TemplateOrder(AForm: TForm): string;
var
  G: TTyDBCtrlGrid;
  Items: TWinControl;
  I: Integer;
  L: TFPList;
begin
  G := AForm.FindComponent('Grid') as TTyDBCtrlGrid;
  if csDesigning in G.ComponentState then Items := G else Items := G.Panel;
  Result := '';
  L := TFPList.Create;
  try
    { The template's controls in tab order (their TabOrder, the panel and the scroll bar left
      out). }
    for I := 0 to Items.ControlCount - 1 do
      if (Items.Controls[I] is TWinControl) and (Items.Controls[I].Owner = AForm) then
        L.Add(Items.Controls[I]);
    L.Sort(@ByTabOrder);
    for I := 0 to L.Count - 1 do
      Result := Result + TWinControl(L[I]).Name + ' ';
  finally
    L.Free;
  end;
  Result := Result + '/';
  for I := 0 to Items.ControlCount - 1 do
    if Items.Controls[I].Owner = AForm then
      Result := Result + Format(' %s@%d,%d', [Items.Controls[I].Name, Items.Controls[I].Left,
        Items.Controls[I].Top]);
end;

function DescendantText(AForm, AAncestor: TForm): string;
var
  Bin, Txt: TStringStream;
begin
  Bin := TStringStream.Create('');
  Txt := TStringStream.Create('');
  try
    Bin.WriteDescendent(AForm, AAncestor);
    Bin.Position := 0;
    ObjectBinaryToText(Bin, Txt);
    Result := Txt.DataString;
  finally
    Txt.Free;
    Bin.Free;
  end;
  { The root's line carries the reader's made-up form name at run time; the rest is the grid. }
  Result := 'inherited Form1: TForm' + LineEnding +
    Copy(Result, Pos('  inherited Grid', Result), MaxInt);
end;

procedure TDBCtrlGridTest.TestInheritedFormKeepsTheTemplate;
var
  Anc, F: array[Boolean] of TForm;
  Order, Delta: array[Boolean] of string;
  Designing: Boolean;
begin
  for Designing := False to True do
  begin
    Anc[Designing] := nil;
    F[Designing] := nil;
  end;
  try
    for Designing := False to True do
    begin
      Anc[Designing] := NewForm(Designing);
      ReadFormText(Anc[Designing], CAncestor);
      F[Designing] := NewForm(Designing);
      ReadFormText(F[Designing], CAncestor);    // as InitInheritedComponent: the ancestor,
      ReadFormText(F[Designing], CDescendant);  // then the descendant into the same form
      Order[Designing] := TemplateOrder(F[Designing]);
      Delta[Designing] := DescendantText(F[Designing], Anc[Designing]);
    end;
    AssertEquals('the descendant''s tab order and places', 'A3 A2 A1 Added /',
      Copy(Order[False], 1, Length('A3 A2 A1 Added /')));
    AssertEquals('the designer reads the descendant as run time does', Order[False], Order[True]);
    AssertEquals('and writes the same descendant text', Delta[False], Delta[True]);
    AssertEquals('the added control once', 1, Occurrences('object Added', Delta[True]));
    { Saved and read again. }
    F[True].Free;
    F[True] := NewForm(True);
    ReadFormText(F[True], CAncestor);
    ReadFormText(F[True], Delta[False]);
    AssertEquals('stable', Order[False], TemplateOrder(F[True]));
    AssertEquals('stable text', Delta[False], DescendantText(F[True], Anc[True]));
  finally
    for Designing := False to True do
    begin
      F[Designing].Free;
      Anc[Designing].Free;
    end;
  end;
end;

procedure TDBCtrlGridTest.TestInvalidateReplicasRebuilds;
var
  Probe: TCountingProbe;
  Bmp: TBitmap;
  Built: Integer;
begin
  ProbeCreates := 0;
  Probe := TCountingProbe.Create(FForm);
  Probe.Parent := FGrid.Panel;
  Probe.SetBounds(8, 8, 145, 32);
  Probe.DataField := 'Name';
  Bmp := TBitmap.Create;
  try
    Bmp.SetSize(FGrid.Width, FGrid.Height);
    TGridAccess(FGrid).PaintWindow(Bmp.Canvas.Handle);
    Built := ProbeCreates;
    TGridAccess(FGrid).PaintWindow(Bmp.Canvas.Handle);
    AssertEquals(Built, ProbeCreates);
    FGrid.InvalidateReplicas;
    TGridAccess(FGrid).PaintWindow(Bmp.Canvas.Handle);
    AssertEquals('InvalidateReplicas builds them again', Built + (Built - 1), ProbeCreates);
  finally
    Bmp.Free;
  end;
end;

{ #532 leftover. A string grid placed in the panel, two columns, three rows. }
function NestedGrid(AForm: TForm; AGrid: TTyDBCtrlGrid): TTyStringGrid;
var
  I, R: Integer;
  C: TTyColumn;
begin
  Result := TTyStringGrid.Create(AForm);
  Result.Parent := AGrid.Panel;
  Result.SetBounds(8, 8, 300, 80);
  for I := 0 to 1 do
  begin
    C := Result.Header.Columns.Add as TTyColumn;
    C.Width := 90;
    C.Text := 'C' + IntToStr(I);
  end;
  Result.RowCount := 3;
  for R := 0 to 2 do
    for I := 0 to 1 do
      Result.Cells[I, R] := Format('%d.%d', [I, R]);
end;

{ What the grid paints: the panels of the records that are not current. The current record's
  panel is a window of its own and is not in it. }
function OtherRecords(AGrid: TTyDBCtrlGrid): TMemoryStream;
var
  Bmp: TBitmap;
  Y: Integer;
begin
  Result := TMemoryStream.Create;
  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(AGrid.Width, AGrid.Height);
    TGridAccess(AGrid).PaintWindow(Bmp.Canvas.Handle);
    Bmp.Canvas.Changed;   { drawn through the handle: the pixels read next are the new ones }
    for Y := 0 to Bmp.Height - 1 do
      Result.WriteBuffer(PByte(Bmp.RawImage.GetLineStart(Y))^, Bmp.Width * 4);
  finally
    Bmp.Free;
  end;
end;

procedure AssertSameRecords(const AMsg: string; AWant, AGot: TMemoryStream);
begin
  TAssert.AssertEquals(AMsg + ': as large', AWant.Size, AGot.Size);
  TAssert.AssertTrue(AMsg, CompareMem(AWant.Memory, AGot.Memory, AWant.Size));
end;

{ The cell being edited is the current record's. The other records' panels are copies of the
  template, and the open editor is not part of the template: the grid made it for itself, on
  the first edit (#717). Mutation: CopyChildren without the mark -- the editor stands in every
  other record's panel. }
procedure TDBCtrlGridTest.TestAnOpenCellEditorIsNotOnTheOtherRecords;
const
  CKinds: array[0..8] of TTyGridEditorKind = (gekText, gekSpin, gekSlider, gekMemo, gekMask,
    gekCalculator, gekPickList, gekDate, gekTime);
var
  G: TTyStringGrid;
  C: TTyGridColumn;
  Idle, Edited: TMemoryStream;
  I, R: Integer;
begin
  FForm.SetBounds(0, 0, 800, 700);
  FGrid.SetBounds(0, 0, 780, 660);
  FGrid.PanelWidth := 740;
  FGrid.PanelHeight := 200;
  G := TTyStringGrid.Create(FForm);
  G.Parent := FGrid.Panel;
  G.SetBounds(4, 4, 720, 190);
  for I := 0 to High(CKinds) do
  begin
    C := G.Header.Columns.Add as TTyGridColumn;
    C.Width := 75;
    C.EditorKind := CKinds[I];
    C.MaxValue := 100;
  end;
  (G.Header.Columns.Items[4] as TTyGridColumn).EditMask := '000;0;_';
  (G.Header.Columns.Items[6] as TTyGridColumn).PickList.CommaText := 'one,two';
  G.ShowFilterRow := True;
  G.RowCount := 4;
  for R := 0 to 3 do
    for I := 0 to High(CKinds) do
      G.Cells[I, R] := '12';
  Idle := nil;
  Edited := nil;
  try
    for I := 0 to High(CKinds) do
    begin
      { the cursor is where the edit will put it: the copies show that too }
      G.Row := 1;
      G.Col := I;
      FreeAndNil(Idle);
      Idle := OtherRecords(FGrid);
      AssertTrue(Format('column %d: an edit opens', [I]), G.BeginEdit(I, 1));
      FreeAndNil(Edited);
      Edited := OtherRecords(FGrid);
      AssertSameRecords(Format('column %d: the other records without its editor', [I]),
        Idle, Edited);
      G.EndEdit(False);
    end;
    G.BeginFilterEdit(0);
    FreeAndNil(Edited);
    Edited := OtherRecords(FGrid);
    AssertSameRecords('and without the filter row''s box', Idle, Edited);
    G.EndFilterEdit(False);
    { the comparison sees a control when there is one }
    TTyButton.Create(FForm).Parent := G;
    FreeAndNil(Edited);
    Edited := OtherRecords(FGrid);
    AssertFalse('a button would show', CompareMem(Idle.Memory, Edited.Memory, Idle.Size));
  finally
    Edited.Free;
    Idle.Free;
  end;
end;

{ The same for the controls that rename in place: the group panel makes its editor on the
  first rename, the list view and the tree view have theirs from the start. }
procedure TDBCtrlGridTest.TestAnOpenRenameEditorIsNotOnTheOtherRecords;
var
  P: TTyListGroupPanel;
  L: TTyListView;
  T: TTyTreeView;
  Node: PTyTreeNode;
  Idle: TMemoryStream;

  procedure Check(const AWhat: string);
  var
    Edited: TMemoryStream;
  begin
    Edited := OtherRecords(FGrid);
    try
      AssertSameRecords(AWhat, Idle, Edited);
    finally
      Edited.Free;
    end;
  end;

begin
  FForm.SetBounds(0, 0, 800, 700);
  FGrid.SetBounds(0, 0, 780, 660);
  FGrid.PanelWidth := 740;
  FGrid.PanelHeight := 200;
  P := TTyListGroupPanel.Create(FForm);
  P.Parent := FGrid.Panel;
  P.SetBounds(4, 4, 200, 190);
  P.ReadOnly := False;
  P.Groups.Add.Caption := 'Group';
  P.AddItem(0, 'Item');
  L := TTyListView.Create(FForm);
  L.Parent := FGrid.Panel;
  L.SetBounds(210, 4, 200, 190);
  L.ReadOnly := False;
  L.Items.Add.Caption := 'Row';
  T := TTyTreeView.Create(FForm);
  T.Parent := FGrid.Panel;
  T.SetBounds(420, 4, 200, 190);
  T.ReadOnly := False;
  Node := T.AddChild(nil);
  Idle := OtherRecords(FGrid);
  try
    P.BeginEdit(0, -1);
    AssertTrue('setup: the group renames', P.IsEditing);
    Check('the group panel''s editor is not on the other records');
    P.EndEdit(False);
    L.BeginEdit(0);
    AssertTrue('setup: the row renames', L.Editing);
    Check('nor the list view''s');
    L.EndEdit(False);
    AssertTrue('setup: the node renames', T.EditNode(Node, 0));
    Check('nor the tree view''s');
    T.EndEditNode;
  finally
    Idle.Free;
  end;
end;

{ What marks a control's own part is csNoDesignVisible, not its owner: a control that code
  created with the panel or the grid it stands on as its owner is the application's, and part
  of the template. So is one the form owns that code keeps out of the designer. Mutations:
  either half of the test alone. }
procedure TDBCtrlGridTest.TestWhatCodePutThereIsOnEveryRecord;
var
  G: TTyStringGrid;
  P: TTyPanel;
  Owned, OnGrid, OwnedOnGrid: TRecordPaintProbe;

  function Probe(AOwner: TComponent; AParent: TWinControl; const AField: string;
    ATop: Integer): TRecordPaintProbe;
  begin
    Result := TRecordPaintProbe.Create(AOwner);
    Result.Parent := AParent;
    Result.SetBounds(8, ATop, 145, 24);
    Result.DataSource := FFixture.Src;
    Result.DataField := AField;
  end;

  function Shown(const AText: string): Boolean;
  begin
    Result := FSeen.IndexOf(AText + '@96') >= 0;
  end;

  procedure PaintOthers;
  begin
    FSeen.Clear;
    PaintedText := FSeen;
    try
      OtherRecords(FGrid).Free;
    finally
      PaintedText := nil;
    end;
  end;

begin
  FForm.SetBounds(0, 0, 500, 700);
  FGrid.SetBounds(0, 0, 480, 660);
  FGrid.PanelWidth := 440;
  FGrid.PanelHeight := 200;
  P := TTyPanel.Create(FForm);
  P.Parent := FGrid.Panel;
  P.SetBounds(4, 4, 200, 190);
  Owned := Probe(P, P, 'Name', 8);
  G := NestedGrid(FForm, FGrid);
  G.SetBounds(210, 4, 220, 190);
  OnGrid := Probe(FForm, G, 'ID', 60);
  OwnedOnGrid := Probe(G, G, 'Amount', 90);
  AssertTrue('setup', (Owned.Owner = P) and (OnGrid.Parent = G) and (OwnedOnGrid.Owner = G));
  OnGrid.ControlStyle := OnGrid.ControlStyle + [csNoDesignVisible];
  PaintOthers;
  AssertTrue('a control its panel owns: ' + FSeen.CommaText, Shown('Row 02') and Shown('Row 03'));
  AssertTrue('a control on the grid: ' + FSeen.CommaText, Shown('2') and Shown('3'));
  AssertEquals('and one the grid owns: ' + FSeen.CommaText, 6, FSeen.Count);
  AssertTrue('setup: a cell is edited', G.BeginEdit(0, 1));
  PaintOthers;
  AssertTrue('no less while a cell is edited: ' + FSeen.CommaText,
    Shown('Row 02') and Shown('Row 03') and Shown('2') and Shown('3'));
  AssertEquals('none of them: ' + FSeen.CommaText, 6, FSeen.Count);
end;

{ #741. An editor from OnCreateEditLink is the application's control, and nothing marks it: the
  grid says which one it is. A control the application put on the same grid stays on every
  record. Mutations: the grid is not asked; only its child that IS the editor is left out, not
  the one that holds it. The editor is not copied either: a control made for one place may not
  stand being made again. }
procedure TDBCtrlGridTest.TestAHostEditorIsNotOnTheOtherRecords;
var
  G: TTyStringGrid;
  L: THostEditLink;
  Idle, Edited: TMemoryStream;
  B: TTyButton;
  Pass: Integer;
  R: TRect;
begin
  FForm.SetBounds(0, 0, 500, 500);
  FGrid.SetBounds(0, 0, 480, 460);
  FGrid.PanelWidth := 440;
  FGrid.PanelHeight := 140;
  G := NestedGrid(FForm, FGrid);
  G.SetBounds(8, 8, 300, 120);
  B := TTyButton.Create(FForm);
  B.Parent := G;
  B.SetBounds(200, 60, 60, 24);
  B.Caption := 'Mine';
  L := THostEditLink.Create;
  FLink := L;
  G.OnCreateEditLink := @GiveLink;
  Idle := nil;
  Edited := nil;
  try
    for Pass := 0 to 1 do
    begin
      L.InHolder := Pass = 1;
      G.Col := 1;
      G.Row := 1;
      FreeAndNil(Idle);
      Idle := OtherRecords(FGrid);
      ProbeCreates := 0;
      AssertTrue('setup: an edit opens', G.BeginEdit(1, 1));
      AssertSame('setup: in the application''s control', L.Edit, G.InplaceEditor);
      L.Edit.Text := 'typed';
      R := L.Edit.BoundsRect;
      FreeAndNil(Edited);
      Edited := OtherRecords(FGrid);
      AssertSameRecords(Format('pass %d: the other records without it', [Pass]), Idle, Edited);
      AssertEquals('no copy of it was made', 1 - Pass, ProbeCreates);
      AssertTrue('it is as it was', L.Edit.Visible and EqualRect(R, L.Edit.BoundsRect)
        and (L.Edit.Text = 'typed') and (G.InplaceEditor = TWinControl(L.Edit)));
      G.EndEdit(True);
      AssertEquals('and commits', 'typed', G.Cells[1, 1]);
      G.Cells[1, 1] := '1.1';
    end;
    { the comparison sees the button }
    B.Visible := False;
    FreeAndNil(Edited);
    Edited := OtherRecords(FGrid);
    AssertFalse('the button on the grid shows', CompareMem(Idle.Memory, Edited.Memory, Idle.Size));
  finally
    G.EndEdit(False);
    G.OnCreateEditLink := nil;
    FLink := nil;
    L.Free;
    Edited.Free;
    Idle.Free;
  end;
end;

{ #741. The same for the control OnSelectEditor gives a data grid, which stays on it, hidden,
  when the edit is over. }
procedure TDBCtrlGridTest.TestASelectedEditorIsNotOnTheOtherRecords;
var
  Inner: TDbRowsFixture;
  DG: TTyDBGrid;
  Idle, Edited: TMemoryStream;
begin
  Idle := nil;
  Edited := nil;
  Inner := NewRowsFixture(nil);
  try
    FForm.SetBounds(0, 0, 500, 500);
    FGrid.SetBounds(0, 0, 480, 460);
    FGrid.PanelWidth := 440;
    FGrid.PanelHeight := 140;
    DG := TTyDBGrid.Create(FForm);
    DG.Parent := FGrid.Panel;
    DG.SetBounds(8, 8, 400, 120);
    DG.DataSource := Inner.Src;
    FEditor := TTyEdit.Create(FForm);
    FEditor.Parent := FForm;
    FEditor.Visible := False;
    DG.OnSelectEditor := @PickEditor;
    DG.Col := 1;
    Idle := OtherRecords(FGrid);
    AssertTrue('setup: an edit opens', DG.BeginEdit);
    AssertSame('setup: in the application''s control', FEditor, DG.InplaceEditor);
    AssertTrue('setup: on the grid', (FEditor.Parent = DG) and FEditor.Visible);
    Edited := OtherRecords(FGrid);
    AssertSameRecords('the other records without it', Idle, Edited);
    AssertTrue('it is as it was', (FEditor.Parent = DG) and FEditor.Visible);
    DG.EndEdit(False);
    FreeAndNil(Edited);
    Edited := OtherRecords(FGrid);
    AssertSameRecords('nor when the edit is over', Idle, Edited);
    DG.DataSource := nil;
  finally
    Edited.Free;
    Idle.Free;
    Inner.Free;
  end;
end;

{ #741. A program with cards and no grid is not linked with one: the control grid asks through
  ITyCellEditorHost. Nor with the other kinds of editor a grid has. }
procedure TDBCtrlGridTest.TestItDoesNotTakeTheGridAlong;
const
  CKept: array[0..4] of string = ('tyControls.Grid', 'tyControls.Memo', 'tyControls.ComboBox',
    'tyControls.DateTimePicker', 'tyControls.TrackBar');
var
  Src: TStringList;
  Text, Name: string;
begin
  Src := TStringList.Create;
  try
    Src.LoadFromFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'source' + PathDelim +
      'db' + PathDelim + 'tyControls.DB.CtrlGrid.pas');
    Text := Src.Text;
  finally
    Src.Free;
  end;
  AssertTrue('setup: the unit was read', Pos('TPanelReplica.CopyChildren', Text) > 0);
  for Name in CKept do
  begin
    AssertEquals(Name, 0, Pos(Name + ',', Text));
    AssertEquals(Name + ', the last', 0, Pos(Name + ';', Text));
  end;
end;

{ A scroll box's bars, a page scroller's arrows, a tool bar's "more" button are the control's
  own parts as well, with the same mark, and may come after the application's controls: they
  are on every record. Here the control that needs the bar is out of sight itself, so the bars
  are all that changes. Mutation: skip every part with the mark. }
procedure TDBCtrlGridTest.TestTheOtherPartsOfAControlAreOnEveryRecord;
var
  Box: TTyScrollBox;
  B: TTyButton;
  Without, WithBar: TMemoryStream;
begin
  FForm.SetBounds(0, 0, 500, 700);
  FGrid.SetBounds(0, 0, 480, 660);
  FGrid.PanelWidth := 440;
  FGrid.PanelHeight := 200;
  Box := TTyScrollBox.Create(FForm);
  Box.Parent := FGrid.Panel;
  Box.SetBounds(4, 4, 200, 150);
  B := TTyButton.Create(FForm);
  B.Parent := Box;
  B.SetBounds(4, 4, 80, 25);
  FForm.Show;
  Application.ProcessMessages;
  WithBar := nil;
  Without := OtherRecords(FGrid);
  try
    B := TTyButton.Create(FForm);
    B.Parent := Box;
    B.SetBounds(4, 600, 80, 25);
    Application.ProcessMessages;
    WithBar := OtherRecords(FGrid);
    AssertFalse('the scroll bar is on the other records too',
      CompareMem(Without.Memory, WithBar.Memory, Without.Size));
  finally
    WithBar.Free;
    Without.Free;
  end;
end;

{ Esc in the open cell editor drops the cell's edit and is not the outer grid's: the record
  stays in edit and the focus in the panel. With the editor closed, Esc on the inner grid is
  the outer grid's again: the record is cancelled. Mutation: no CM_WANTSPECIALKEY answer in
  the string grid -- the first Esc cancels the record and leaves the cell editor open. }
procedure TDBCtrlGridTest.TestEscapeInANestedGridCancelsTheCellFirst;
var
  G: TTyStringGrid;
  Ed: TWinControl;
begin
  FForm.SetBounds(0, 0, 500, 400);
  G := NestedGrid(FForm, FGrid);
  FForm.Show;
  Application.ProcessMessages;
  G.SetFocus;
  Application.ProcessMessages;
  FFixture.DS.Edit;
  FFixture.DS.FieldByName('Name').AsString := 'Changed';
  AssertTrue('setup: editing the cell', G.BeginEdit(0, 1));
  Application.ProcessMessages;
  Ed := G.EditorControl as TWinControl;
  AssertSame('setup: the cell editor has the focus', Ed, TWinControl(FForm.ActiveControl));
  (Ed as TTyEdit).Text := 'typed';
  SendKey(Ed, VK_ESCAPE);
  Application.ProcessMessages;
  AssertFalse('Escape in the cell editor closes it', G.Editing);
  AssertEquals('and drops what was typed', '0.1', G.Cells[0, 1]);
  AssertTrue('the outer record stays in edit', FFixture.DS.State = dsEdit);
  AssertEquals('with its change', 'Changed', FFixture.DS.FieldByName('Name').AsString);
  AssertSame('the inner grid keeps the focus', TWinControl(G), FForm.ActiveControl);
  SendKey(G, VK_ESCAPE);
  Application.ProcessMessages;
  AssertTrue('no editor open: Escape cancels the record', FFixture.DS.State = dsBrowse);
  AssertSame('and leaves edit mode', TWinControl(FGrid), FForm.ActiveControl);
end;

{ F2 on the inner grid opens its cell editor; it does not take the panel out of edit mode.
  Mutation: no F2 answer -- the focus goes to the outer grid and no editor opens. }
procedure TDBCtrlGridTest.TestF2InANestedGridOpensItsEditor;
var
  G: TTyStringGrid;
begin
  FForm.SetBounds(0, 0, 500, 400);
  G := NestedGrid(FForm, FGrid);
  FForm.Show;
  Application.ProcessMessages;
  G.SetFocus;
  Application.ProcessMessages;
  G.Row := 2;
  SendKey(G, VK_F2);
  Application.ProcessMessages;
  AssertTrue('F2 opens the cell editor', G.Editing);
  AssertSame('which has the focus', TWinControl(G.EditorControl), FForm.ActiveControl);
  AssertTrue('the panel stays in edit mode', FGrid.EditMode);
  AssertEquals('on the cursor''s cell', '0.2', (G.EditorControl as TTyEdit).Text);
end;

{ goAlwaysShowEditor: the editor the option opened, untouched, has nothing for Esc to drop, so
  Esc is the outer grid's; typed into, Esc drops the typing first. }
procedure TDBCtrlGridTest.TestEscapeInANestedAlwaysShownEditor;
var
  G: TTyStringGrid;
  Ed: TWinControl;
begin
  FForm.SetBounds(0, 0, 500, 400);
  G := NestedGrid(FForm, FGrid);
  G.Options := G.Options + [goAlwaysShowEditor];
  FForm.Show;
  Application.ProcessMessages;
  G.SetFocus;
  Application.ProcessMessages;
  AssertTrue('setup: the option opened the editor', G.Editing);
  FFixture.DS.Edit;
  FFixture.DS.FieldByName('Name').AsString := 'Changed';
  Ed := G.EditorControl as TWinControl;
  (Ed as TTyEdit).Text := 'typed';
  SendKey(Ed, VK_ESCAPE);
  Application.ProcessMessages;
  AssertTrue('typed into: Escape keeps the outer record in edit', FFixture.DS.State = dsEdit);
  AssertTrue('the editor shows the cell again', G.Editing);
  AssertEquals('0.0', (G.EditorControl as TTyEdit).Text);
  SendKey(TWinControl(FForm.ActiveControl), VK_ESCAPE);
  Application.ProcessMessages;
  AssertTrue('untouched: Escape cancels the outer record', FFixture.DS.State = dsBrowse);
end;

{ A DB grid on a dataset of its own: with no editor open, Esc cancels its own record first (its
  KeyDown does), the outer one on the next Esc. }
procedure TDBCtrlGridTest.TestEscapeInANestedDBGridCancelsItsOwnRecordFirst;
var
  Inner: TDbRowsFixture;
  DG: TTyDBGrid;
begin
  Inner := NewRowsFixture(nil);
  try
    FForm.SetBounds(0, 0, 500, 400);
    DG := TTyDBGrid.Create(FForm);
    DG.Parent := FGrid.Panel;
    DG.SetBounds(8, 8, 300, 80);
    DG.DataSource := Inner.Src;
    FForm.Show;
    Application.ProcessMessages;
    DG.SetFocus;
    Application.ProcessMessages;
    AssertFalse('setup: no editor open', DG.EditorMode);
    FFixture.DS.Edit;
    FFixture.DS.FieldByName('Name').AsString := 'Changed';
    Inner.DS.Edit;
    Inner.DS.FieldByName('Name').AsString := 'Inner';
    SendKey(DG, VK_ESCAPE);
    Application.ProcessMessages;
    AssertTrue('Escape cancels the inner grid''s record', Inner.DS.State = dsBrowse);
    AssertTrue('not the outer one', FFixture.DS.State = dsEdit);
    SendKey(TWinControl(FForm.ActiveControl), VK_ESCAPE);
    Application.ProcessMessages;
    AssertTrue('then the outer one', FFixture.DS.State = dsBrowse);
    FForm.Hide;
    DG.DataSource := nil;
  finally
    Inner.Free;
  end;
end;

{ An edit and a memo have nothing Esc cancels: Esc there cancels the record, as before. }
procedure TDBCtrlGridTest.TestEscapeInAnEditOrMemoCancelsTheRecord;
var
  E: TTyEdit;
  M: TTyMemo;
  DM: TTyDBMemo;

  procedure Check(const AWhat: string; AControl: TWinControl);
  begin
    AControl.SetFocus;
    Application.ProcessMessages;
    AssertSame('setup: ' + AWhat + ' focused', AControl, FForm.ActiveControl);
    FFixture.DS.Edit;
    FFixture.DS.FieldByName('Name').AsString := 'Changed';
    SendKey(AControl, VK_ESCAPE);
    Application.ProcessMessages;
    AssertTrue('Escape in ' + AWhat + ' cancels the record', FFixture.DS.State = dsBrowse);
  end;

begin
  FForm.SetBounds(0, 0, 500, 400);
  E := TTyEdit.Create(FForm);
  E.Parent := FGrid.Panel;
  E.SetBounds(8, 8, 100, 26);
  M := TTyMemo.Create(FForm);
  M.Parent := FGrid.Panel;
  M.SetBounds(120, 8, 100, 60);
  DM := TTyDBMemo.Create(FForm);
  DM.Parent := FGrid.Panel;
  DM.SetBounds(230, 8, 100, 60);
  DM.DataField := 'Note';
  FForm.Show;
  Application.ProcessMessages;
  Check('an edit', E);
  Check('a memo', M);
  Check('a DB memo', DM);
end;

{ ----------------------------------------------------------------- a new record, #788 ----- }

procedure TDBCtrlGridTest.PressPanel(APanel: Integer; AShift: TShiftState);
var
  R: TRect;
begin
  R := FGrid.PanelRect(APanel);
  TGridAccess(FGrid).MouseDown(mbLeft, AShift, R.Left + 5, R.Top + 5);
  TGridAccess(FGrid).MouseUp(mbLeft, [], R.Left + 5, R.Top + 5);
end;

function TDBCtrlGridTest.SeenIn(APanel: Integer): Integer;
var
  Link: TDataLink;
  Here: Integer;
begin
  Link := TDataLink(Pointer(FGrid.Perform(CM_GETDATALINK, 0, 0)));
  Here := Link.ActiveRecord;
  Link.ActiveRecord := APanel;
  Result := Link.DataSet.FieldByName('ID').AsInteger;
  Link.ActiveRecord := Here;
end;

procedure TDBCtrlGridTest.DropTheNewOne(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FGrid.DataSource.DataSet.Cancel;
end;

procedure TDBCtrlGridTest.RefuseIt(ADataSet: TDataSet);
begin
  Abort;
end;

{ Two columns of three panels on 20 records, a new one in each panel, and a click on each other. }
procedure TDBCtrlGridTest.TestAClickBesideANewRecord;
var
  Kind: TTableKind;
  Way, Panel, Click, Want: Integer;
  Data: TDataSet;
  What: string;
begin
  FGrid.ColCount := 2;
  FGrid.RowCount := 3;
  for Kind in TTableKind do
    for Way := 0 to 4 do
      for Panel := 0 to 5 do
        for Click := 0 to 5 do
        begin
          WriteStr(What, Kind, ', way ', Way, ', from ', Panel, ' to ', Click, ': ');
          Data := NewTableOfKind(Kind, 20);
          try
            FFixture.Src.DataSet := Data;
            Data.MoveBy(14 - Panel);
            Data.MoveBy(Panel - 5);
            if Way = 1 then Data.Append else Data.Insert;
            if Way = 2 then Data.FieldByName('Name').AsString := 'typed';
            { as another grid does that loses the focus }
            if Way = 3 then FGrid.OnMouseDown := @DropTheNewOne else FGrid.OnMouseDown := nil;
            if Way = 4 then
            begin
              Data.Cancel;
              Data.Edit;
              Data.FieldByName('Key').AsInteger := 1;
            end;
            if Click = FGrid.PanelIndex then Continue;
            Want := SeenIn(Click);
            PressPanel(Click);
            AssertEquals(What + 'the record', Want, Data.FieldByName('ID').AsInteger);
            AssertTrue(What + 'browsed', Data.State = dsBrowse);
            AssertEquals(What + 'its panel', Want, SeenIn(FGrid.PanelIndex));
            AssertEquals(What + 'the records', 20 + Ord(Way = 2), Data.RecordCount);
          finally
            FFixture.Src.DataSet := FFixture.DS;
            Data.Free;
          end;
        end;
end;

{ The second press finds the next record under the mouse. }
procedure TDBCtrlGridTest.TestADoubleClickBesideANewRecord;
var
  Pressed, Want: Integer;
begin
  FGrid.RowCount := 5;
  FGrid.Height := 5 * FGrid.PanelHeight;
  FFixture.DS.MoveBy(1);
  FFixture.DS.Insert;
  Pressed := FGrid.PanelIndex + 2;
  Want := SeenIn(Pressed);
  PressPanel(Pressed);
  AssertEquals('setup: it went up', Pressed - 1, FGrid.PanelIndex);
  PressPanel(Pressed, [ssDouble]);
  AssertEquals('twice', Want, FFixture.DS.FieldByName('ID').AsInteger);
  PressPanel(Pressed);
  AssertEquals('then what is there now', Want + 1, FFixture.DS.FieldByName('ID').AsInteger);
  PressPanel(0);
  PressPanel(Pressed, [ssDouble]);
  AssertEquals('that was no new record', Want + 1, FFixture.DS.FieldByName('ID').AsInteger);
end;

procedure TDBCtrlGridTest.TestKeysAndCodeFromANewRecord;

  procedure Check(const AHow: string; AWant: Integer);
  begin
    AssertEquals(AHow, AWant, FFixture.DS.FieldByName('ID').AsInteger);
    AssertTrue(AHow + ': gone', FFixture.DS.State = dsBrowse);
    FFixture.DS.First;
    FFixture.DS.MoveBy(9);
    FFixture.DS.MoveBy(-2);
    FFixture.DS.Insert;
  end;

begin
  FGrid.RowCount := 5;
  FGrid.Height := 5 * FGrid.PanelHeight;
  Check('setup', 1);
  Press(VK_DOWN);
  Check('Down', 8);
  Press(VK_RIGHT);
  Check('Right', 8);
  Press(VK_UP);
  Check('Up', 7);
  Press(VK_NEXT);
  Check('PgDn', 12);
  Press(VK_PRIOR);
  Check('PgUp', 3);
  TGridAccess(FGrid).DoMouseWheel([], -120, Point(0, 0));
  Check('a notch', 8);
  FGrid.PanelIndex := FGrid.PanelIndex + 1;
  Check('PanelIndex := below', 8);
  FGrid.PanelIndex := FGrid.PanelIndex - 2;
  Check('PanelIndex := above', 6);
  FFixture.DS.Cancel;
  FFixture.DS.Append;
  Press(VK_UP);
  Check('Up from an appended one', CFixRowCount);
end;

{ A dataset that cannot be counted: a step of the bar is a record. }
procedure TDBCtrlGridTest.TestAStepOfTheBarFromANewRecord;
var
  Data: TNonSeqDataSet;
  Way: Integer;
begin
  Data := TNonSeqDataSet.Create(nil);
  try
    FillRowsTable(Data);
    FFixture.Src.DataSet := Data;
    for Way := 0 to 2 do
    begin
      Data.First;
      Data.MoveBy(9);
      if Way = 2 then Data.Append else Data.Insert;
      if Way = 0 then TheBar.Position := TheBar.Position + 1 else TheBar.Position := 1;
      case Way of
        0: AssertEquals('down', 10, Data.FieldByName('ID').AsInteger);
        1: AssertEquals('up', 9, Data.FieldByName('ID').AsInteger);
        2: AssertEquals('up from the end', CFixRowCount, Data.FieldByName('ID').AsInteger);
      end;
    end;
  finally
    FFixture.Src.DataSet := FFixture.DS;
    Data.Free;
  end;
end;

procedure TDBCtrlGridTest.TestARefusalKeepsTheNewRecord;
var
  Typed: Boolean;
  Panel, Raised: Integer;
begin
  for Typed := False to True do
  begin
    FFixture.DS.Insert;
    if Typed then FFixture.DS.FieldByName('Name').AsString := 'typed';
    FFixture.DS.BeforeCancel := @RefuseIt;
    FFixture.DS.BeforePost := @RefuseIt;
    Panel := FGrid.PanelIndex;
    Raised := 0;
    try
      PressPanel(Panel + 1);
    except
      on E: EAbort do Inc(Raised);
    end;
    AssertEquals('it is told', 1, Raised);
    AssertTrue('it is there', FFixture.DS.State = dsInsert);
    AssertEquals('in its panel', Panel, FGrid.PanelIndex);
    AssertEquals('with its text', BoolToStr(Typed, 'typed', ''),
      FFixture.DS.FieldByName('Name').AsString);
    FFixture.DS.BeforeCancel := nil;
    FFixture.DS.BeforePost := nil;
    FFixture.DS.Cancel;
  end;
end;

procedure TDBCtrlGridTest.HearScroll(ADataSet: TDataSet);
begin
  if ADataSet.State = dsInsert then FHeard := FHeard + ' new'
  else FHeard := FHeard + ' ' + ADataSet.FieldByName('ID').AsString;
end;

procedure TDBCtrlGridTest.EditAgain(Sender: TObject);
begin
  if FFixture.DS.State = dsBrowse then FFixture.DS.Edit;
end;

{ A Cancel tells of no scroll. }
procedure TDBCtrlGridTest.TestTheProgramHearsOfTheRecord;
var
  Way: Integer;
begin
  FGrid.RowCount := 5;
  FGrid.Height := 5 * FGrid.PanelHeight;
  for Way := 0 to 5 do
  begin
    FFixture.DS.AfterScroll := nil;
    FGrid.OnMouseDown := nil;
    FFixture.DS.First;
    FFixture.DS.MoveBy(2);
    if Way = 2 then FFixture.DS.Append else FFixture.DS.Insert;
    FHeard := '';
    FFixture.DS.AfterScroll := @HearScroll;
    case Way of
      0: PressPanel(FGrid.PanelIndex + 1);
      1: PressPanel(FGrid.PanelIndex + 2);
      2: PressPanel(FGrid.PanelIndex - 1);
      3: Press(VK_DOWN);
      4: FGrid.PanelIndex := FGrid.PanelIndex + 1;
      5:
        begin
          FGrid.OnMouseDown := @DropTheNewOne;
          PressPanel(FGrid.PanelIndex + 1);
        end;
    end;
    AssertEquals('way ' + IntToStr(Way), ' ' + FFixture.DS.FieldByName('ID').AsString, FHeard);
  end;
end;

procedure TDBCtrlGridTest.TestARecordThatIsEditedAgainIsLeft;
var
  I, Want: Integer;
begin
  FGrid.RowCount := 5;
  FGrid.Height := 5 * FGrid.PanelHeight;
  FFixture.Src.OnStateChange := @EditAgain;
  FFixture.DS.Edit;
  for I := 1 to 3 do
  begin
    Want := SeenIn(FGrid.PanelIndex + 1);
    PressPanel(FGrid.PanelIndex + 1);
    AssertEquals('a click on ' + IntToStr(Want), Want, FFixture.DS.FieldByName('ID').AsInteger);
  end;
  FFixture.Src.OnStateChange := nil;
end;

{ Past the last control, and before the first one, to the record that is seen there. }
procedure TDBCtrlGridTest.TestTabFromANewRecord;
var
  Kind: TTableKind;
  Data: TDataSet;
  Edit: TTyDBEdit;
  What: string;
begin
  FForm.Show;
  FGrid.RowCount := 5;
  FGrid.Height := 5 * FGrid.PanelHeight;
  Edit := TTyDBEdit.Create(FForm);
  Edit.Parent := FGrid.Panel;
  Edit.DataSource := FFixture.Src;
  Edit.DataField := 'Name';
  for Kind in TTableKind do
  begin
    WriteStr(What, Kind, ': ');
    Data := NewTableOfKind(Kind, 20);
    try
      FFixture.Src.DataSet := Data;
      Data.MoveBy(6);
      Data.MoveBy(-2);
      Data.Insert;
      Edit.SetFocus;
      FGrid.DoKey(cgkNextTab);
      AssertEquals(What + 'Tab', 5, Data.FieldByName('ID').AsInteger);
      Data.Insert;
      FGrid.DoKey(cgkPriorTab);
      AssertEquals(What + 'Shift+Tab', 4, Data.FieldByName('ID').AsInteger);
      AssertTrue(What + 'gone', Data.State = dsBrowse);
    finally
      FFixture.Src.DataSet := FFixture.DS;
      Data.Free;
    end;
  end;
end;

function TDBCtrlGridTest.TheBar: TTyScrollBar;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to FGrid.ControlCount - 1 do
    if FGrid.Controls[I] is TTyScrollBar then Result := TTyScrollBar(FGrid.Controls[I]);
end;

procedure TDBCtrlGridTest.TestTheBarIsWhereTheNewRecordIs;
const
  CPlaces: array[0..5] of Integer = (1, 2, 12, 13, 19, 20);
var
  Kind: TTableKind;
  Rows, I: Integer;
  Data: TDataSet;
  What: string;
begin
  for Kind in [tkBuf, tkSorted, tkMem, tkDbf] do
    for Rows := 1 to 4 do
      for I := 0 to High(CPlaces) do
      begin
        WriteStr(What, Kind, ', rows ', Rows * 3, ', before ', CPlaces[I], ': ');
        FGrid.RowCount := Rows * 3;
        FGrid.Height := FGrid.RowCount * FGrid.PanelHeight;
        Data := NewTableOfKind(Kind, 20);
        try
          FFixture.Src.DataSet := Data;
          Data.MoveBy(CPlaces[I] - 1);
          AssertEquals(What + 'setup', CPlaces[I] - 1, TheBar.Position);
          Data.Insert;
          AssertEquals(What + 'inserted', CPlaces[I] - 1, TheBar.Position);
          Data.FieldByName('Name').AsString := 'typed';
          AssertEquals(What + 'typed', CPlaces[I] - 1, TheBar.Position);
          Data.Cancel;
          Data.Append;
          AssertEquals(What + 'appended', 19, TheBar.Position);
        finally
          FFixture.Src.DataSet := FFixture.DS;
          Data.Free;
        end;
      end;
  { few, so that the dataset has buffers without a record }
  for Rows := 0 to 5 do
    for Kind in [tkBuf, tkMem, tkDbf] do
    begin
      Data := NewTableOfKind(Kind, Rows);
      try
        FFixture.Src.DataSet := Data;
        Data.Append;
        WriteStr(What, Kind, ', after ', Rows);
        AssertEquals(What, Max(0, Rows - 1), TheBar.Position);
      finally
        FFixture.Src.DataSet := FFixture.DS;
        Data.Free;
      end;
    end;
end;

procedure TDBCtrlGridTest.TestAStepOfTheBarIsThatOfTheKeys;
const
  CSteps: array[0..3] of Integer = (1, -1, 5, -5);
  CWant: array[0..3] of Integer = (20, 19, 24, 15);
  CKeys: array[0..3] of Word = (VK_DOWN, VK_UP, VK_NEXT, VK_PRIOR);
var
  Typed: Boolean;
  Way, I: Integer;
  What: string;
  Spy: TRecNoSpyDataSet;
begin
  FGrid.RowCount := 5;
  FGrid.Height := 5 * FGrid.PanelHeight;
  for Typed := False to True do
    for Way := 0 to 1 do
      for I := 0 to 3 do
      begin
        WriteStr(What, 'typed ', Typed, ', way ', Way, ', step ', CSteps[I]);
        FFixture.DS.Filtered := False;
        FFixture.DS.First;
        FFixture.DS.Locate('ID', 20, []);
        FFixture.DS.Insert;
        if Typed then FFixture.DS.FieldByName('Name').AsString := 'typed';
        if Way = 0 then TheBar.Position := TheBar.Position + CSteps[I] else Press(CKeys[I]);
        AssertEquals(What, CWant[I], FFixture.DS.FieldByName('ID').AsInteger);
        AssertEquals(What + ': and the bar', FFixture.DS.RecNo - 1, TheBar.Position);
        if Typed and FFixture.DS.Locate('Name', 'typed', []) then FFixture.DS.Delete;
      end;
  { the thumb, let go far away, and held by the mouse }
  FFixture.DS.Locate('ID', 20, []);
  FFixture.DS.Insert;
  TheBar.Position := 29;
  AssertEquals('far away', 30, FFixture.DS.FieldByName('ID').AsInteger);
  FFixture.DS.Locate('ID', 20, []);
  FFixture.DS.Insert;
  TBarAccess(TheBar).FDragging := True;
  TheBar.Position := 20;
  AssertEquals('held, one on', 21, FFixture.DS.FieldByName('ID').AsInteger);
  TBarAccess(TheBar).FDragging := False;
  { without a new record a step is a RecNo, as before }
  Spy := TRecNoSpyDataSet.Create(nil);
  try
    FillRowsTable(Spy);
    FFixture.Src.DataSet := Spy;
    Spy.RecNoSets := 0;
    TheBar.Position := 1;
    AssertEquals('one on', 2, Spy.FieldByName('ID').AsInteger);
    AssertEquals('by its number', 1, Spy.RecNoSets);
  finally
    FFixture.Src.DataSet := FFixture.DS;
    Spy.Free;
  end;
end;

initialization
  RegisterTest(TDBCtrlGridTest);
end.
