unit test.valuelisteditor.vcl;
{ TTyValueListEditor: what the 4.0 line's test of this name covers and 3.0 has too.

    TValueListMovedRowTest       #743  a click that ends the edit in another row, whose commit
                                       moves the rows or builds them again, is for the row that
                                       was clicked
    TValueListMovedRowFocusTest        the same with the focus: the click takes it, and that
                                       ends the edit.

  Both show a window, off any screen.

    TValueListPartStateTest      #744  the triangle, the divider and the two columns in the
                                       colours the theme has for the state of the row }
{$mode objfpc}{$H+}
interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, fpcunit, testregistry,
  tyControls.Controller, tyControls.PlatformWS, tyControls.ValueListEditor;

type
  TVclVle = class(TTyValueListEditor)
  public
    procedure PressAt(const APoint: TPoint; AShift: TShiftState);
    procedure Finish(ACommit: Boolean);
    function DotsAt(AFlat: Integer): TPoint;
    procedure Hover(X, Y: Integer);
    procedure DrawTo(ACanvas: TCanvas);
  end;

  TValueListMovedRowTest = class(TTestCase)
  protected
    FForm: TForm;
    FVle: TVclVle;
    FLog: string;      // 'key=value;' for OnValueChanged, 'key!;' for OnKeyChanged
    FNext: string;     // the keys the next commit builds the rows with
    FKeep: Boolean;    // it puts in the rows of FNext that are missing instead
    FDialogs: string;  // the rows whose dialog ran
    procedure SetUp; override;
    procedure TearDown; override;
    { Whether the click takes the focus, and ends the edit before it selects. }
    function TakesFocus: Boolean; virtual;
    procedure Written(Sender: TObject; ARow: TTyValueRow);
    procedure Renamed(Sender: TObject; ARow: TTyValueRow);
    procedure RunDialog(Sender: TObject; ARow: TTyValueRow);
    procedure Arrange;
    { A row for each key; 'key+' has two children and is closed. The value of each is its key in
      lower case. }
    procedure Rows(const AKeys: string);
    { '2' is being typed in the value of row 0, and the commit will make the rows ANext. }
    procedure TypeInFirst(const ANext: string; AKeep: Boolean = False);
    function RootIndex(const AKey: string): Integer;
    function Spot(AFlat, ACol: Integer): TPoint;
    procedure Click(AFlat, ACol: Integer; AShift: TShiftState = []);
    { The names on display that are selected. }
    function Picked: string;
    procedure CheckEdits(const AMsg, AKey: string; AName: Boolean = False);
    procedure CheckNothingIsOpen(const AMsg: string);
  published
    procedure TestAClickOnAValue;
    procedure TestAClickOnAName;
    procedure TestAClickThatOnlySelects;
    procedure TestAClickBelowTheRows;
    procedure TestTheRowThatIsRenamed;
    procedure TestTheRowIsScrolledIntoView;
    procedure TestRowsThatShareAName;
    procedure TestTheTriangle;
    procedure TestTheDialogButton;
    procedure TestADoubleClick;
    procedure TestSeveralSelectedRows;
    procedure TestNothingMoves;
  end;

  TValueListMovedRowFocusTest = class(TValueListMovedRowTest)
  protected
    procedure SetUp; override;
    function TakesFocus: Boolean; override;
  end;

  TValueListPartStateTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FVle: TVclVle;
    { how many pixels of the row are drawn in each of AColors }
    function CountOf(AFlat: Integer; const AColors: array of TColor): TIntegerDynArray;
    { in all of them, colour AState of each part and none of its others }
    procedure Check(const AMsg: string; AFlat, AState: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestEveryPartInTheRowsState;
    procedure TestAPlainRuleIsForEveryState;
    procedure TestWithoutARuleTheRowsOwnColour;
    procedure TestTheColoursOfTheApplicationStay;
  end;

implementation

{ ---- TVclVle ---- }

procedure TVclVle.PressAt(const APoint: TPoint; AShift: TShiftState);
begin
  MouseDown(mbLeft, AShift + [ssLeft], APoint.X, APoint.Y);
  MouseUp(mbLeft, AShift, APoint.X, APoint.Y);
end;

procedure TVclVle.Finish(ACommit: Boolean);
begin
  EndEdit(ACommit);
end;

function TVclVle.DotsAt(AFlat: Integer): TPoint;
begin
  Result := DialogButtonRect(AFlat).CenterPoint;
end;

procedure TVclVle.Hover(X, Y: Integer);
begin
  MouseMove([], X, Y);
end;

procedure TVclVle.DrawTo(ACanvas: TCanvas);
begin
  RenderTo(ACanvas, ClientRect, Font.PixelsPerInch);
end;

{ ---- TValueListMovedRowTest ---- }

procedure TValueListMovedRowTest.SetUp;
begin
  if (Application <> nil) and not (AppInitialized in Application.Flags) then
    Application.Initialize;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(-12000, -12000, 420, 320);
  FVle := TVclVle.Create(FForm);
  FVle.Parent := FForm;
  FVle.Font.PixelsPerInch := 96;
  FVle.SetBounds(10, 10, 360, 260);
  FVle.OnValueChanged := @Written;
  FVle.OnKeyChanged := @Renamed;
  FVle.OnEditRow := @RunDialog;
  FVle.TabStop := False;   // a click selects, and leaves the focus where it is
  TyShowPassive(FForm);
  FLog := '';
  FNext := '';
  FKeep := False;
  FDialogs := '';
end;

procedure TValueListMovedRowTest.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TValueListMovedRowFocusTest.SetUp;
begin
  inherited SetUp;
  FVle.TabStop := True;
  FVle.SetFocus;
  AssertTrue('setup: the list can have the focus', FVle.Focused);
end;

function TValueListMovedRowTest.TakesFocus: Boolean;
begin
  Result := False;
end;

function TValueListMovedRowFocusTest.TakesFocus: Boolean;
begin
  Result := True;
end;

procedure TValueListMovedRowTest.Written(Sender: TObject; ARow: TTyValueRow);
begin
  FLog := FLog + ARow.Key + '=' + ARow.Value + ';';
  Arrange;
end;

procedure TValueListMovedRowTest.Renamed(Sender: TObject; ARow: TTyValueRow);
begin
  FLog := FLog + ARow.Key + '!;';
  Arrange;
end;

procedure TValueListMovedRowTest.RunDialog(Sender: TObject; ARow: TTyValueRow);
begin
  FDialogs := FDialogs + ARow.Key + ';';
end;

function TValueListMovedRowTest.RootIndex(const AKey: string): Integer;
begin
  for Result := 0 to FVle.RowCount - 1 do
    if FVle.Keys[Result] = AKey then Exit;
  Result := -1;
end;

procedure TValueListMovedRowTest.Arrange;
var
  i: Integer;
  keys: TStringList;
begin
  if FNext = '' then Exit;
  if FKeep then
  begin
    keys := TStringList.Create;
    try
      keys.CommaText := FNext;
      for i := 0 to keys.Count - 1 do
        if RootIndex(keys[i]) < 0 then FVle.InsertRowAt(i, keys[i], 'new');
    finally
      keys.Free;
    end;
  end
  else
    Rows(FNext);
  FNext := '';
end;

procedure TValueListMovedRowTest.Rows(const AKeys: string);
var
  keys: TStringList;
  i: Integer;
  k: string;
  r: TTyValueRow;
begin
  keys := TStringList.Create;
  FVle.BeginUpdate;
  try
    keys.CommaText := AKeys;
    FVle.Clear;
    for i := 0 to keys.Count - 1 do
    begin
      k := StringReplace(keys[i], '+', '', []);
      r := FVle.AddRow(k, LowerCase(k));
      if k = keys[i] then Continue;
      r.Expanded := False;
      r.AddChild('One', '1');
      r.AddChild('Two', '2');
    end;
  finally
    FVle.EndUpdate;
    keys.Free;
  end;
end;

procedure TValueListMovedRowTest.TypeInFirst(const ANext: string; AKeep: Boolean);
begin
  FVle.Finish(False);
  Click(0, 1);
  AssertEquals('setup: the first row is edited', 0, FVle.EditingRow);
  FVle.InlineEditor.Text := '2';
  FNext := ANext;
  FKeep := AKeep;
  FLog := '';
end;

function TValueListMovedRowTest.Spot(AFlat, ACol: Integer): TPoint;
begin
  Result := FVle.ItemRect(AFlat).CenterPoint;
  if ACol = 0 then Result.X := 80 else Result.X := FVle.ClientWidth - 80;
end;

procedure TValueListMovedRowTest.Click(AFlat, ACol: Integer; AShift: TShiftState);
begin
  FVle.PressAt(Spot(AFlat, ACol), AShift);
end;

function TValueListMovedRowTest.Picked: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FVle.DisplayRowCount - 1 do
    if FVle.Selected[i] then Result := Result + FVle.Items[i] + ' ';
  Result := Trim(Result);
end;

{ The editor is open for the row AKey, over it, with what it holds; and that row is selected. }
procedure TValueListMovedRowTest.CheckEdits(const AMsg, AKey: string; AName: Boolean);
var
  r, cell: TRect;
begin
  AssertTrue(AMsg + ': a row is being edited', FVle.EditingRow >= 0);
  AssertEquals(AMsg + ': the clicked one', AKey, FVle.Items[FVle.EditingRow]);
  AssertEquals(AMsg + ': its name or its value', AName, FVle.IsEditingKey);
  if AName then
    AssertEquals(AMsg + ': the text', AKey, FVle.InlineEditor.Text)
  else if RootIndex(AKey) >= 0 then
    AssertEquals(AMsg + ': the text', FVle.Values[AKey], FVle.InlineEditor.Text);
  r := FVle.InlineEditor.BoundsRect;
  cell := FVle.ItemRect(FVle.EditingRow);
  AssertTrue(AMsg + ': the editor is on it', (r.Top = cell.Top) and (r.Bottom = cell.Bottom));
  AssertTrue(AMsg + ': in view', (r.Top >= 0) and (r.Bottom <= FVle.ClientHeight));
  AssertEquals(AMsg + ': it is selected', FVle.EditingRow, FVle.ItemIndex);
end;

procedure TValueListMovedRowTest.CheckNothingIsOpen(const AMsg: string);
begin
  AssertEquals(AMsg + ': nothing is edited', -1, FVle.EditingRow);
  AssertFalse(AMsg + ': no editor', FVle.InlineEditor.Visible);
end;

procedure TValueListMovedRowTest.TestAClickOnAValue;
begin
  Rows('Count,Font,Menu');
  TypeInFirst('Count,New,Font,Menu', True);
  Click(2, 1);
  AssertEquals('written once', 'Count=2;', FLog);
  CheckEdits('a row came in above', 'Menu');

  Rows('Count,Font,Menu');
  TypeInFirst('Menu,Count,Font');
  Click(2, 1);
  CheckEdits('built again in another order', 'Menu');

  Rows('Count,Font,Menu');
  TypeInFirst('Count,Font,Other');
  Click(2, 1);
  CheckNothingIsOpen('built again without it');
  AssertEquals('nothing is selected in its stead', '', Picked);
end;

procedure TValueListMovedRowTest.TestAClickOnAName;
begin
  FVle.KeyOptions := [keyEdit];
  Rows('Count,Font,Menu');
  TypeInFirst('Count,New,Font,Menu', True);
  Click(2, 0);
  CheckEdits('a row came in above', 'Menu', True);

  Rows('Count,Font,Menu');
  TypeInFirst('Menu,Count,Font');
  Click(2, 0);
  CheckEdits('built again in another order', 'Menu', True);

  Rows('Count,Font,Menu');
  TypeInFirst('Count,Font,Other');
  Click(2, 0);
  CheckNothingIsOpen('built again without it');
  AssertEquals('nothing is selected in its stead', '', Picked);

  { Sorted by the name that was typed, by the list itself. }
  FVle.Finish(False);
  Rows('a,b,c');
  FVle.Sorted := True;
  Click(0, 0);
  FVle.InlineEditor.Text := 'z';
  Click(1, 0);
  AssertEquals('setup: sorted', 'b,c,z', FVle.Items.CommaText);
  CheckEdits('sorted', 'b', True);
end;

{ On a name that cannot be edited, or on the value of a row that is read-only. }
procedure TValueListMovedRowTest.TestAClickThatOnlySelects;
begin
  Rows('Count,Font,Menu');
  TypeInFirst('Count,New,Font,Menu', True);
  Click(2, 0);
  CheckNothingIsOpen('a click on the name ends the edit');
  AssertEquals('and selects', 'Menu', Picked);

  Rows('Count,Font,Menu');
  TypeInFirst('Menu,Count,Font');
  Click(2, 0);
  CheckNothingIsOpen('built again');
  AssertEquals('built again: selected', 'Menu', Picked);

  Rows('Count,Font,Menu');
  TypeInFirst('Count,Font,Other');
  Click(2, 0);
  CheckNothingIsOpen('gone');
  AssertEquals('gone: nothing is selected', '', Picked);

  Rows('Count,Font,Menu');
  FVle.Row(2).ReadOnly := True;
  if TakesFocus then
  begin
    TypeInFirst('Count,New,Font,Menu', True);
    Click(2, 1);
    CheckNothingIsOpen('a read-only row');
  end
  else
  begin
    { The value of a row that cannot be edited ends no edit by itself, as before. }
    TypeInFirst('Menu,Font,Count');
    Click(2, 1);
    AssertEquals('the edit goes on', 0, FVle.EditingRow);
    AssertEquals('with what was typed', '2', FVle.InlineEditor.Text);
    FNext := '';
  end;
  AssertEquals('is selected', 'Menu', Picked);
end;

{ There was no row there. That one has come to the place is not a click on it. }
procedure TValueListMovedRowTest.TestAClickBelowTheRows;
var
  p: TPoint;
begin
  Rows('Count,Font');
  TypeInFirst('Count,Font,New', True);
  p := Spot(1, 1);
  p.Y := p.Y + FVle.ItemRect(1).Height;
  FVle.PressAt(p, []);
  if not TakesFocus then FVle.Finish(True);
  AssertEquals('setup: a row came there', 'Count,Font,New', FVle.Items.CommaText);
  CheckNothingIsOpen('nothing was clicked');
  AssertEquals('the selection is as it was', 'Count', Picked);
end;

{ The name of a row is typed, then its value or one below it is clicked. Built again, the row has
  the new name. }
procedure TValueListMovedRowTest.TestTheRowThatIsRenamed;
begin
  FVle.KeyOptions := [keyEdit];
  Rows('Count,Font,Menu');
  Click(1, 0);
  FVle.InlineEditor.Text := 'Face';
  FNext := 'Menu,Count,Face';
  Click(1, 1);
  CheckEdits('its value', 'Face');

  FVle.Finish(False);
  Rows('Count,Font+,Menu');
  FVle.SetExpanded(FVle.Row(1), True);
  Click(1, 0);
  FVle.InlineEditor.Text := 'Face';
  FNext := 'Menu,Face+,Count';
  Click(3, 1);
  CheckNothingIsOpen('a row in one that is closed now');
  AssertEquals('nor is another selected in its stead', '', Picked);
end;

procedure TValueListMovedRowTest.TestTheRowIsScrolledIntoView;
var
  i: Integer;
  keys: string;
begin
  keys := '';
  for i := 10 to 60 do keys := keys + ',a' + IntToStr(i);
  Rows(Copy(keys, 2, MaxInt));
  FVle.KeyOptions := [keyEdit];
  FVle.Sorted := True;
  Click(2, 0);
  FVle.InlineEditor.Text := 'z';
  Click(2, 1);
  AssertEquals('setup: it is the last one now', 50, RootIndex('z'));
  CheckEdits('down', 'z');

  FVle.Finish(False);
  Click(48, 0);
  FVle.InlineEditor.Text := 'a';
  Click(48, 1);
  AssertEquals('setup: and the first one', 0, RootIndex('a'));
  CheckEdits('up', 'a');
end;

{ Built again, rows are told apart by their names; where those are the same, or there are none, it
  is the one in the same place. }
procedure TValueListMovedRowTest.TestRowsThatShareAName;
begin
  Rows('Count,Same,Same,Same');
  TypeInFirst('New,Count,Same', True);
  FVle.Row(2).Value := 'the second';
  Click(2, 1);
  AssertEquals('setup: they are the same rows', 'the second', FVle.Row(3).Value);
  AssertEquals('moved: it is that one', 3, FVle.EditingRow);

  Rows('Count,Same,Same,Same');
  TypeInFirst('Count,Same,Same,Same');
  Click(2, 1);
  AssertEquals('built again: the second of them', 2, FVle.EditingRow);

  Rows('Count,"","",Menu');
  TypeInFirst('Count,Menu,Font');
  Click(2, 1);
  CheckNothingIsOpen('one without a name is not one that has one');
end;

procedure TValueListMovedRowTest.TestTheTriangle;

  function Open: string;
  var
    i: Integer;
  begin
    Result := '';
    for i := 0 to FVle.RowCount - 1 do
      if FVle.Row(i).HasChildren and FVle.Row(i).Expanded then
        Result := Result + FVle.Keys[i] + ' ';
    Result := Trim(Result);
  end;

  procedure ClickTriangle(AFlat: Integer);
  begin
    FVle.PressAt(Point(8, FVle.ItemRect(AFlat).CenterPoint.Y), []);
  end;

begin
  Rows('Count,Font+,Menu+');
  ClickTriangle(1);
  AssertEquals('setup: that is the triangle', 'Font', Open);
  ClickTriangle(1);
  AssertEquals('setup: both ways', '', Open);

  TypeInFirst('Menu+,Font+,Count');
  ClickTriangle(2);
  AssertEquals('setup: written', 'Count=2;', FLog);
  AssertEquals('the clicked row is opened', 'Menu', Open);

  Rows('Count,Font+,Menu+');
  TypeInFirst('Count,Font+,Other+');
  ClickTriangle(2);
  AssertEquals('no other one when it is gone', '', Open);
end;

{ The '...' of a dialog row runs the dialog of the row it was clicked on, and one in the row being
  edited that of the row as it is after the commit: there it ran on the row that was freed. }
procedure TValueListMovedRowTest.TestTheDialogButton;
begin
  Rows('Count,Font,Menu');
  FVle.Row(2).EditorKind := vekDialog;
  TypeInFirst('Count,New,Font,Menu', True);
  FVle.PressAt(FVle.DotsAt(2), []);
  AssertEquals('a row came in above', 'Menu;', FDialogs);
  AssertEquals('and it is selected', 'Menu', Picked);

  FDialogs := '';
  Rows('Count,Font,Menu');
  FVle.Row(2).EditorKind := vekDialog;
  TypeInFirst('Count,Font,Other');
  FVle.PressAt(FVle.DotsAt(2), []);
  AssertEquals('gone: no dialog', '', FDialogs);

  FDialogs := '';
  Rows('Count,Font,Menu');
  TypeInFirst('Menu,Font,Count');
  FVle.Row(0).EditorKind := vekDialog;
  FVle.InvokeRowDialog(0);
  AssertEquals('setup: written first', 'Count=2;', FLog);
  AssertEquals('built again as a plain row: no dialog', '', FDialogs);
end;

{ The second press of a double click comes at the same point, and the row has gone from there. }
procedure TValueListMovedRowTest.TestADoubleClick;
var
  p: TPoint;
begin
  Rows('Count,Font,Menu');
  TypeInFirst('Count,New,Font,Menu', True);
  p := Spot(2, 1);
  FVle.PressAt(p, []);
  AssertEquals('setup: another row is there', 'Font', FVle.Items[2]);
  FVle.PressAt(p, [ssDouble]);
  CheckEdits('a value', 'Menu');
  FVle.PressAt(p, []);
  CheckEdits('a click of its own', 'Font');
  FVle.PressAt(p, [ssDouble]);
  CheckEdits('and the double click that begins with it', 'Font');

  Rows('Count,Font,Menu');
  TypeInFirst('Count,Font,Other');
  p := Spot(2, 1);
  FVle.PressAt(p, []);
  FVle.PressAt(p, [ssDouble]);
  CheckNothingIsOpen('a row that is gone');
  AssertEquals('and nothing is selected', '', Picked);
end;

procedure TValueListMovedRowTest.TestSeveralSelectedRows;
begin
  FVle.MultiSelect := True;
  Rows('Count,Font,Menu,Last');
  TypeInFirst('Count,New,Font,Menu,Last', True);
  Click(2, 0, [ssCtrl]);
  AssertEquals('Ctrl adds the clicked one', 'Count Menu', Picked);
  FNext := '';
  Click(3, 0, [ssCtrl]);
  AssertEquals('and takes it out', 'Count', Picked);

  Rows('Count,Font,Menu,Last');
  TypeInFirst('Count,New,Font,Menu,Last', True);
  Click(2, 0);
  AssertEquals('a plain click leaves that one', 'Menu', Picked);
end;

{ The same row, and rows that stay: as it always was. }
procedure TValueListMovedRowTest.TestNothingMoves;
begin
  Rows('Count,Font,Menu');
  TypeInFirst('');
  Click(2, 1);
  AssertEquals('written', 'Count=2;', FLog);
  CheckEdits('a value', 'Menu');
  FLog := '';
  Click(2, 0);
  CheckNothingIsOpen('the name of the same row');
  AssertEquals('nothing to tell', '', FLog);
  Click(1, 0);
  AssertEquals('a name', 'Font', Picked);
end;

{ ---- TValueListPartStateTest ---- }

const
  { The triangle in its colour, not a paler one; big and heavy text, whose strokes are wide enough
    to hold pixels of the ink itself. }
  CListCss =
    ':root { --glyph-chevron-alpha: 255; }' +
    'TyValueListEditor { background: #FFFFFF; color: #000000; padding: 2px; border-width: 0; }' +
    'TyValueListEditorRow { background: none; color: #000000; font-size: 14px; font-weight: 700; }' +
    'TyValueListEditorRow:hover { background: #F0F0F0; }' +
    'TyValueListEditorRow:active { background: #303030; color: #FFFF00; }';
  { per part a colour for a row at rest, under the pointer and selected }
  CPart: array[0..3] of string = ('Expander', 'Divider', 'Key', 'Value');
  CRule: array[0..3] of string = ('color', 'background', 'color', 'color');
  CState: array[0..2] of string = ('', ':hover', ':active');
  CColour: array[0..3, 0..2] of TColor = (
    (TColor($0000FF), TColor($00FF00), TColor($FF00FF)),
    (TColor($800000), TColor($008000), TColor($800080)),
    (TColor($FF0000), TColor($FFFF00), TColor($0080FF)),
    (TColor($004080), TColor($804000), TColor($80FF80)));

function Css(AColour: TColor): string;
begin
  Result := '#' + IntToHex(Red(AColour), 2) + IntToHex(Green(AColour), 2) + IntToHex(Blue(AColour), 2);
end;

function PartRules(ALast: Integer): string;
var
  p, s: Integer;
begin
  Result := '';
  for p := 0 to High(CPart) do
    for s := 0 to ALast do
      Result := Result + 'TyValueListEditor' + CPart[p] + CState[s] + ' { ' + CRule[p] + ': '
        + Css(CColour[p, s]) + '; } ';
end;

procedure TValueListPartStateTest.SetUp;
var
  i: Integer;
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(CListCss);
  FVle := TVclVle.Create(nil);
  FVle.Controller := FCtl;
  { a scale at which the triangle's thin lines hold pixels of its colour }
  FVle.Font.PixelsPerInch := 384;
  FVle.SetBounds(0, 0, 1200, 700);
  for i := 0 to 2 do FVle.AddRow('MM', 'WW').AddChild('', '');
  FVle.UpdateRows;
  for i := 0 to 2 do FVle.SetExpanded(FVle.Row(i), False);
  FVle.ItemIndex := 1;
  FVle.Hover(60, FVle.ItemRect(2).Top + 10);
end;

procedure TValueListPartStateTest.TearDown;
begin
  FreeAndNil(FVle);
  FreeAndNil(FCtl);
end;

function TValueListPartStateTest.CountOf(AFlat: Integer;
  const AColors: array of TColor): TIntegerDynArray;
var
  bmp: TBitmap;
  r: TRect;
  x, y, i: Integer;
  c: TColor;
begin
  Result := nil;
  SetLength(Result, Length(AColors));
  r := FVle.ItemRect(AFlat);
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(FVle.Width, FVle.Height);
    FVle.DrawTo(bmp.Canvas);
    for y := r.Top to r.Bottom - 1 do
      for x := r.Left to r.Right - 1 do
      begin
        c := bmp.Canvas.Pixels[x, y];
        for i := 0 to High(AColors) do
          if c = AColors[i] then Inc(Result[i]);
      end;
  finally
    bmp.Free;
  end;
end;

procedure TValueListPartStateTest.Check(const AMsg: string; AFlat, AState: Integer);
var
  all: array[0..11] of TColor;
  n: TIntegerDynArray;
  p, s: Integer;
begin
  for p := 0 to 3 do
    for s := 0 to 2 do all[p * 3 + s] := CColour[p, s];
  n := CountOf(AFlat, all);
  for p := 0 to 3 do
    for s := 0 to 2 do
      AssertEquals(Format('%s: %s in the colour of "%s" (%d pixels)',
        [AMsg, CPart[p], CState[s], n[p * 3 + s]]), s = AState, n[p * 3 + s] > 3);
end;

{ Breaks when a part is drawn by its plain rule whatever the row is: a colour that suits a row at
  rest stood on the selection too, where it may not be readable. }
procedure TValueListPartStateTest.TestEveryPartInTheRowsState;
begin
  FCtl.LoadThemeCss(CListCss + PartRules(2));
  Check('at rest', 0, 0);
  Check('under the pointer', 2, 1);
  Check('selected', 1, 2);
end;

procedure TValueListPartStateTest.TestAPlainRuleIsForEveryState;
var
  i: Integer;
begin
  FCtl.LoadThemeCss(CListCss + PartRules(0));
  for i := 0 to 2 do Check(Format('row %d', [i]), i, 0);
end;

procedure TValueListPartStateTest.TestWithoutARuleTheRowsOwnColour;
begin
  AssertTrue('selected: the selected text''s', CountOf(1, [TColor($0000FFFF)])[0] > 20);
  AssertTrue('at rest: the text''s', CountOf(0, [clBlack])[0] > 20);
end;

{ A value's own colour and the list's font win over the theme's, in the selected row too: as before
  (4.0 lets go of them there). }
procedure TValueListPartStateTest.TestTheColoursOfTheApplicationStay;
begin
  FCtl.LoadThemeCss(CListCss + PartRules(2));
  FVle.Row(1).TextColor := TColor($00123456);
  FVle.Font.Color := TColor($00654321);
  AssertTrue('the value''s own', CountOf(1, [TColor($00123456)])[0] > 3);
  AssertTrue('the list''s font, for the names', CountOf(1, [TColor($00654321)])[0] > 3);
end;

initialization
  RegisterTest(TValueListMovedRowTest);
  RegisterTest(TValueListMovedRowFocusTest);
  RegisterTest(TValueListPartStateTest);
end.
