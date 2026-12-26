unit test.valuelisteditor.vcl;
{$mode objfpc}{$H+}

{ #464: what a VCL TValueListEditor does that this one lacked.

  * Strings: the root rows as 'Key=Value' lines, read and written at run time, the text
    coming back byte for byte -- a line without '=' too, here and through the form file;
  * per row: EditMask (typed through the mask, an unfilled one not written, an untouched one
    not rewritten as its skeleton) and MaxLength;
  * OnGetPickList: a pick-list row's items asked as its list drops;
  * TextEditable: a pick-list row typed as text with its list one drop away, a dialog row
    typed beside its '…';
  * ItemProps: all of it set at design time, by key, streamed, applied to the rows with
    that key when they are read, added, renamed, and when an item changes. }

interface

uses
  Classes, SysUtils, Types, TypInfo, Controls, Forms, Graphics, LCLType, BGRABitmap,
  BGRABitmapTypes,
  fpcunit, testregistry,
  tyControls.Types, tyControls.ListBox, tyControls.Edit, tyControls.MaskEdit,
  tyControls.Controller, tyControls.PlatformWS, tyControls.ValueListEditor;

type
  TVclVle = class(TTyValueListEditor)
  public
    procedure ClickValue(AFlat: Integer);
    procedure ClickAt(AX, AY: Integer);
    procedure PressAt(AX, AY: Integer; AShift: TShiftState);
    procedure DrawTo(ACanvas: TCanvas);
    procedure Press(AKey: Word; AShift: TShiftState = []);
    procedure KeyInEditor(AEditor: TTyCustomEdit; AKey: Word; AShift: TShiftState = []);
    function Dropped: TTyListBox;
    procedure ClickDropButton;
  end;

  TValueListVclTest = class(TTestCase)
  private
    FForm: TForm;
    FVle: TVclVle;
    FAsked: Integer;
    FAskedKey: string;
    FAskedRow: TTyValueRow;
    FAskedSelected: TTyValueRow;
    procedure PickList(Sender: TObject; const KeyName: string; Values: TStrings);
    function StreamText(AComponent: TComponent): string;
    procedure ReadText(AComponent: TComponent; const AText: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestStringsReadTheRows;
    procedure TestStringsWriteTheRows;
    procedure TestStringsComeBackByteForByte;
    procedure TestStringsInsertDeleteAndObjects;
    procedure TestTheFormFileKeepsALineWithoutEquals;
    procedure TestMaxLengthReachesTheEditor;
    procedure TestAMaskedRowIsTypedThroughItsMask;
    procedure TestEnterOnAnUnfilledMaskStays;
    procedure TestGetPickListGivesTheItems;
    procedure TestGetPickListHasLclsSignature;
    procedure TestGetPickListOnARepeatedKeyFindsItsRow;
    procedure TestATypedPickListRowTakesText;
    procedure TestATypedPickListRowStillPicks;
    procedure TestADialogRowCanBeTyped;
    procedure TestItemPropsApplyByKey;
    procedure TestItemPropsAreStreamed;
    procedure TestNoItemPropsWrittenWhenEmpty;
    procedure TestColumnTitlesStreamWithAnOptIn;
    procedure TestColumnTitlesStayAboveTheScrollingRows;
    procedure TestColumnTitleBandUsesTheGridHeaderStyle;
  end;

  { The same editor with its font dialog answered: no modal window. }
  TDialogVle = class(TVclVle)
  protected
    function ExecuteFontDialog(AFont: TFont): Boolean; override;
  public
    FontDialogs: Integer;
    function ButtonRect(AFlat: Integer): TRect;
    procedure ClickButton(AFlat: Integer);
    procedure CtrlEnterInTheList;
  end;

  { #708: TTyValueRow.HasDialog -- the '…' button in addition to what the row is edited with.
    What the two suites below share: the one runs on a form that is never shown (a click does not
    take the focus there), the other shows its windows -- a dropped list is a window of its own. }
  TValueListRowDialogCase = class(TTestCase)
  protected
    FForm: TForm;
    FVle: TDialogVle;
    FEdited: string;          // 'key=value;' for every OnEditRow
    FDone: Integer;           // OnEditingDone
    function Shown: Boolean; virtual;
    procedure SetUp; override;
    procedure TearDown; override;
    procedure EditRow(Sender: TObject; ARow: TTyValueRow);
    procedure Done(Sender: TObject);
    procedure RebuildInChanged(Sender: TObject; ARow: TTyValueRow);
    procedure RemoveInChanged(Sender: TObject; ARow: TTyValueRow);
    procedure LockRowInChanged(Sender: TObject; ARow: TTyValueRow);
    procedure LockListInChanged(Sender: TObject; ARow: TTyValueRow);
    procedure InsertInChanged(Sender: TObject; ARow: TTyValueRow);
    procedure RebuildAroundInChanged(Sender: TObject; ARow: TTyValueRow);
    procedure RebuildWithoutInChanged(Sender: TObject; ARow: TTyValueRow);
    procedure InsertOnceMenuIsSelected(Sender: TObject);
    function AddKind(AKind: TTyValueEditorKind; AHasDialog: Boolean = True): TTyValueRow;
    procedure CheckTheClickedRowsDialogRuns;
    { The control as it is drawn, without what lies on top of it. }
    function Shot: TBGRABitmap;
    function InkIn(AShot: TBGRABitmap; const ARect: TRect): Integer; overload;
    function InkIn(const ARect: TRect): Integer; overload;
    procedure CheckNothingIsOpen(const AMsg: string);
  end;

  TValueListRowDialogTest = class(TValueListRowDialogCase)
  published
    procedure TestOffUnlessSet;
    procedure TestOneButtonAtTheEndOfTheCell;
    procedure TestAClickOnItFiresOnEditRow;
    procedure TestAClickOnItInARowThatIsScrolledIntoView;
    procedure TestAClickOnItInARowThatMoves;
    procedure TestTheEditorKeepsClearOfTheButton;
    procedure TestTheEditorIsPlacedBeforeThereIsAWindow;
    procedure TestTheButtonWhileTextIsTyped;
    procedure TestTheButtonWhileAMaskIsTyped;
    procedure TestTheButtonWhileTheNameIsTyped;
    procedure TestCtrlEnterWhileTyping;
    procedure TestReadOnlyAsADialogRow;
    procedure TestAHeadingHasNone;
    procedure TestAFontRowKeepsItsOwnDialog;
    procedure TestTheRowBuiltAgainByTheCommit;
    procedure TestTheRowRemovedByTheCommit;
    procedure TestTheRowMadeReadOnlyByTheCommit;
    procedure TestPaintedWhereItIsClicked;
    procedure TestItemPropsCarryIt;
  end;

  TValueListRowDialogShownTest = class(TValueListRowDialogCase)
  protected
    function Shown: Boolean; override;
  published
    procedure TestAClickBesideItEditsAsBefore;
    procedure TestAClickOnItWhenTheFocusLeavesAnotherEditor;
    procedure TestTheMovedRowIsSelected;
    procedure TestEditorAndButtonShareTheCell;
    procedure TestTheButtonWhileTheListIsOpen;
    procedure TestATypedPickListHasBothButtons;
    procedure TestCtrlEnterOpensIt;
    procedure TestCtrlEnterInAList;
    procedure TestRightToLeft;
  end;

  { #743: a click that ends the edit in another row, whose commit moves the rows or builds them
    again, is for the row that was clicked. Here on a form that is never shown: the click selects,
    and the edit ends after it. }
  TValueListMovedRowTest = class(TValueListRowDialogCase)
  protected
    FLog: string;      // 'key=value;' for OnValueChanged, 'key;' for OnChange (its SelectedRow)
    FNext: string;     // the keys the next commit builds the rows with
    FKeep: Boolean;    // it puts in the rows of FNext that are missing instead
    FOpen: Boolean;    // the rows with children are built open
    procedure SetUp; override;
    { Whether the click takes the focus, and ends the edit before it selects. }
    function TakesFocus: Boolean; virtual;
    procedure SelectionChanged(Sender: TObject);
    procedure SelectTheFirst(Sender: TObject);
    procedure InsertOnceItIsWritten(Sender: TObject);
    procedure Written(Sender: TObject; ARow: TTyValueRow);
    procedure WrittenAndSelected(Sender: TObject; ARow: TTyValueRow);
    procedure Renamed(Sender: TObject; ARow: TTyValueRow);
    procedure Arrange;
    procedure Rows(const AKeys: string);
    { ATyped is being typed in the value of row 0, and the commit will make the rows ANext. }
    procedure TypeInFirst(const ANext: string; AKeep: Boolean = False);
    function Spot(AFlat, ACol: Integer): TPoint;
    procedure Click(AFlat, ACol: Integer; AShift: TShiftState = []);
    procedure Press(const APoint: TPoint; AShift: TShiftState = []);
    { The keys of the selected rows. }
    function Picked: string;
    procedure CheckEdits(const AMsg, AKey: string; AName: Boolean = False);
  published
    procedure TestAClickOnAValue;
    procedure TestAClickOnAName;
    procedure TestAClickThatOnlySelects;
    procedure TestAClickBelowTheRows;
    procedure TestTheRowThatIsRenamed;
    procedure TestTheRowIsScrolledIntoView;
    procedure TestRowsThatShareAName;
    procedure TestTheTriangle;
    procedure TestADoubleClick;
    procedure TestADoubleClickOnTheTriangleAndTheButton;
    procedure TestSeveralSelectedRows;
    procedure TestNothingMoves;
  end;

  { The same with the focus: the click takes it, and that ends the edit. Shows a window, off any
    screen. }
  TValueListMovedRowFocusTest = class(TValueListMovedRowTest)
  protected
    procedure SetUp; override;
    function TakesFocus: Boolean; override;
  end;

  { An editor one of whose rows is drawn as disabled -- what a descendant's ItemStatesFor does. }
  TColorVle = class(TVclVle)
  protected
    function ItemStatesFor(AIndex: Integer; ABaseStates: TTyStateSet): TTyStateSet; override;
  public
    DisabledRow: Integer;
  end;

  { #710: TTyValueRow.KeyColor, and the theme's own colours in the selected row. }
  TValueListRowColorCase = class(TTestCase)
  protected
    FForm: TForm;
    FCtl: TTyStyleController;
    FVle: TColorVle;
    procedure Theme(const ACss: string);
    function CountOf(AFlat, ACol: Integer; const AColors: array of TColor): TIntegerDynArray;
    procedure CheckInk(const AMsg: string; AFlat, ACol: Integer; AWant: TColor);
    procedure CheckTheSelectedRow;
    procedure DrawLarge;
    procedure SetUp; override;
    procedure TearDown; override;
  end;

  { On a form that is never shown. }
  TValueListRowColorTest = class(TValueListRowColorCase)
  published
    procedure TestTheThemesColourUnlessSet;
    procedure TestEachColourItsOwnColumn;
    procedure TestTheSelectedRowHasTheThemesColours;
    procedure TestEveryRowOfAMultipleSelection;
    procedure TestOwnColoursStayWhereTheSelectionGivesNone;
    procedure TestASelectedInkLikeTheOneAtRestCounts;
    procedure TestTheColumnsOwnSelectedColours;
    procedure TestTheExpanderAndTheDividerInTheRowsState;
    procedure TestTheExpanderOfAHeading;
    procedure TestTheListsFontColourStopsAtTheSelection;
    procedure TestAHeading;
    procedure TestADisabledList;
    procedure TestARowDrawnAsDisabled;
  end;

  { The focus needs a window. }
  TValueListRowColorShownTest = class(TValueListRowColorCase)
  published
    procedure TestTheSelectedRowWithTheFocusAndWithoutIt;
  end;

implementation

{ ---- TVclVle ---- }

procedure TVclVle.ClickValue(AFlat: Integer);
var r: TRect; x, y: Integer;
begin
  r := ItemRect(AFlat);
  x := ClientWidth - 60;          // the value column, clear of a trailing button
  y := (r.Top + r.Bottom) div 2;
  ClickAt(x, y);
end;

procedure TVclVle.ClickAt(AX, AY: Integer);
begin
  MouseDown(mbLeft, [], AX, AY);
  MouseUp(mbLeft, [], AX, AY);
end;

procedure TVclVle.PressAt(AX, AY: Integer; AShift: TShiftState);
begin
  MouseDown(mbLeft, AShift, AX, AY);
  MouseUp(mbLeft, AShift - [ssLeft], AX, AY);
end;

procedure TVclVle.DrawTo(ACanvas: TCanvas);
begin
  RenderTo(ACanvas, ClientRect, Font.PixelsPerInch);
end;

procedure TVclVle.Press(AKey: Word; AShift: TShiftState);
var k: Word;
begin
  k := AKey;
  KeyDown(k, AShift);
end;

{ The editor's OnKeyDown, the wire a key pressed in it takes. }
procedure TVclVle.KeyInEditor(AEditor: TTyCustomEdit; AKey: Word; AShift: TShiftState);
var k: Word;
begin
  k := AKey;
  if Assigned(TTyEdit(AEditor).OnKeyDown) then TTyEdit(AEditor).OnKeyDown(AEditor, k, AShift);
end;

function TVclVle.Dropped: TTyListBox;
begin
  Result := DropList;
end;

{ What a click on the editor's drop chevron runs. }
procedure TVclVle.ClickDropButton;
begin
  if Assigned(InlineEditor.OnDropDown) then InlineEditor.OnDropDown(InlineEditor);
end;

{ ---- TValueListVclTest ---- }

var
  WidgetSetReady: Boolean = False;

procedure TValueListVclTest.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  FAsked := 0;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(40, 40, 420, 320);
  FVle := TVclVle.Create(FForm);
  FVle.Parent := FForm;
  FVle.SetBounds(0, 0, 360, 260);
  FVle.Font.PixelsPerInch := 96;
  FVle.KeyColumnWidth := 120;
  { Shown: the lists drop in a window of their own. }
  FForm.Show;
  FVle.HandleNeeded;
end;

procedure TValueListVclTest.TearDown;
begin
  FreeAndNil(FForm);
  FVle := nil;
end;

procedure TValueListVclTest.PickList(Sender: TObject; const KeyName: string; Values: TStrings);
begin
  Inc(FAsked);
  FAskedKey := KeyName;
  FAskedRow := (Sender as TTyValueListEditor).EditedRow;
  FAskedSelected := (Sender as TTyValueListEditor).SelectedRow;
  Values.Add('Dyn-' + KeyName);
end;

function TValueListVclTest.StreamText(AComponent: TComponent): string;
var
  ms: TMemoryStream;
  txt: TStringStream;
begin
  ms := TMemoryStream.Create;
  txt := TStringStream.Create('');
  try
    ms.WriteComponent(AComponent);
    ms.Position := 0;
    ObjectBinaryToText(ms, txt);
    Result := txt.DataString;
  finally
    txt.Free;
    ms.Free;
  end;
end;

procedure TValueListVclTest.ReadText(AComponent: TComponent; const AText: string);
var
  ms: TMemoryStream;
  txt: TStringStream;
begin
  ms := TMemoryStream.Create;
  txt := TStringStream.Create(AText);
  try
    ObjectTextToBinary(txt, ms);
    ms.Position := 0;
    ms.ReadComponent(AComponent);
  finally
    txt.Free;
    ms.Free;
  end;
end;

procedure TValueListVclTest.TestStringsReadTheRows;
begin
  FVle.AddRow('Name', 'Bob');
  FVle.AddRow('Age', '');
  AssertEquals('one line per root row', 2, FVle.Strings.Count);
  AssertEquals('Key=Value', 'Name=Bob', FVle.Strings[0]);
  AssertEquals('an empty value keeps its =', 'Age=', FVle.Strings[1]);
  AssertEquals('TStrings.Values reads through it', 'Bob', FVle.Strings.Values['Name']);
end;

{ Writing the text replaces the rows; the display follows. Mutation: TTyValueListStrings.Insert
  without TySetRowFromLine. }
procedure TValueListVclTest.TestStringsWriteTheRows;
begin
  FVle.AddRow('Old', '1');
  FVle.Strings.Text := 'x=1' + LineEnding + 'y=two';
  AssertEquals('two rows', 2, FVle.RowCount);
  AssertEquals('their keys', 'y', FVle.Keys[1]);
  AssertEquals('their values', 'two', FVle.Values['y']);
  AssertEquals('on display', 2, FVle.DisplayRowCount);
  FVle.Strings[0] := 'z=9';
  AssertEquals('a line written: the key', 'z', FVle.Keys[0]);
  AssertEquals('and the value', '9', FVle.ValueFromIndex[0]);
  FVle.Strings.Values['y'] := 'three';
  AssertEquals('TStrings.Values writes through it', 'three', FVle.Values['y']);
end;

{ The text read back is the text written, byte for byte: a line without '=', an empty value,
  an empty key, '=' inside a value, an empty line, non-ASCII. Mutation: TyValueRowLine without
  FNoSeparator. }
procedure TValueListVclTest.TestStringsComeBackByteForByte;
const
  CR = #13#10;
var
  src: string;
begin
  src := 'k=v' + CR + 'novalue' + CR + 'empty=' + CR + '=x' + CR + 'a=b=c' + CR + '' + CR
    + 'ключ=значение' + CR;
  FVle.Strings.LineBreak := CR;
  FVle.Strings.Text := src;
  AssertEquals('seven rows', 7, FVle.RowCount);
  AssertEquals('the same text', src, FVle.Strings.Text);
  FVle.Values['novalue'] := 'now';
  AssertEquals('given a value, the line has its =', 'novalue=now', FVle.Strings[1]);
end;

procedure TValueListVclTest.TestStringsInsertDeleteAndObjects;
var
  o: TObject;
begin
  FVle.Strings.Add('a=1');
  FVle.Strings.Add('c=3');
  FVle.Strings.Insert(1, 'b=2');
  AssertEquals('inserted in place', 'b', FVle.Keys[1]);
  FVle.Strings.Delete(0);
  AssertEquals('deleted', 2, FVle.RowCount);
  AssertEquals('the rest moved up', 'b', FVle.Keys[0]);
  o := TObject.Create;
  try
    FVle.Strings.Objects[1] := o;
    AssertTrue('Objects[i] is the row''s Data', FVle.Row(1).Data = Pointer(o));
    AssertSame('and reads back', o, FVle.Strings.Objects[1]);
  finally
    o.Free;
  end;
  FVle.Strings.Clear;
  AssertEquals('cleared', 0, FVle.RowCount);
end;

{ A form file's line without '=' comes back without one. Mutation: RowLines writing
  Key + '=' + Value. }
procedure TValueListVclTest.TestTheFormFileKeepsALineWithoutEquals;
var
  b: TTyValueListEditor;
  s: string;
begin
  FVle.Strings.Text := 'flag' + LineEnding + 'k=v';
  s := StreamText(FVle);
  AssertTrue('written without an =: ' + s, Pos('''flag''', s) > 0);
  AssertTrue('the other one with it', Pos('''k=v''', s) > 0);
  b := TTyValueListEditor.Create(nil);
  try
    ReadText(b, 'object Vle: TTyValueListEditor' + LineEnding +
      '  Items.Strings = (' + LineEnding + '    ''flag''' + LineEnding +
      '    ''k=v''' + LineEnding + '  )' + LineEnding + 'end' + LineEnding);
    AssertEquals('read back the same', 'flag', b.Strings[0]);
    AssertEquals('and the other', 'k=v', b.Strings[1]);
  finally
    b.Free;
  end;
end;

{ Mutation: BeginInlineEdit without FEditor.MaxLength := r.MaxLength. }
procedure TValueListVclTest.TestMaxLengthReachesTheEditor;
var
  r: TTyValueRow;
begin
  r := FVle.AddRow('Code', 'ab');
  r.MaxLength := 3;
  FVle.AddRow('Free', '');
  FVle.ClickValue(0);
  AssertEquals('editing', 0, FVle.EditingRow);
  AssertEquals('the editor takes at most 3', 3, FVle.InlineEditor.MaxLength);
  FVle.ClickValue(1);
  AssertEquals('another row: no limit', 0, FVle.InlineEditor.MaxLength);
end;

{ A row with an EditMask is typed in the mask editor; a value that leaves a required slot
  empty is not written; one left as the editor showed it is not rewritten as the mask's
  skeleton; a filled one is written. Mutations: EndEdit without the IsComplete test; without
  the FEditOpenText test. }
procedure TValueListVclTest.TestAMaskedRowIsTypedThroughItsMask;
var
  r: TTyValueRow;
begin
  r := FVle.AddRow('Pin', '');
  r.EditMask := '000';
  FVle.ClickValue(0);
  AssertTrue('the mask editor is up', FVle.MaskEditor.Visible);
  AssertFalse('the plain one is not', FVle.InlineEditor.Visible);
  AssertEquals('with the row''s mask', '000', FVle.MaskEditor.Mask);
  FVle.EndEdit(True);
  AssertEquals('untouched: the value stays empty, not ___', '', r.Value);
  FVle.ClickValue(0);
  FVle.MaskEditor.Text := '12';
  FVle.EndEdit(True);
  AssertEquals('unfilled: not written', '', r.Value);
  FVle.ClickValue(0);
  FVle.MaskEditor.Text := '123';
  FVle.EndEdit(True);
  AssertEquals('filled: written', '123', r.Value);
  { Optional slots only: the empty skeleton is complete, and still is not the value. }
  r := FVle.AddRow('Ext', '');
  r.EditMask := '999';
  FVle.ClickValue(1);
  AssertTrue('setup: the mask editor is up', FVle.MaskEditor.Visible);
  AssertTrue('setup: its skeleton counts as complete', FVle.MaskEditor.IsComplete);
  FVle.EndEdit(True);
  AssertEquals('untouched: still empty', '', r.Value);
end;

{ Enter on an unfilled mask keeps the editor open. Mutation: EditorKeyDown without it. }
procedure TValueListVclTest.TestEnterOnAnUnfilledMaskStays;
var
  r: TTyValueRow;
begin
  r := FVle.AddRow('Pin', '');
  r.EditMask := '000';
  FVle.ClickValue(0);
  FVle.MaskEditor.Text := '1';
  FVle.KeyInEditor(FVle.MaskEditor, VK_RETURN);
  AssertEquals('still editing', 0, FVle.EditingRow);
  FVle.MaskEditor.Text := '123';
  FVle.KeyInEditor(FVle.MaskEditor, VK_RETURN);
  AssertEquals('filled: Enter closed it', -1, FVle.EditingRow);
  AssertEquals('and wrote it', '123', r.Value);
end;

{ The list asks OnGetPickList each time it drops, after the row's own items. Mutation:
  GetRowPickList without the event. }
procedure TValueListVclTest.TestGetPickListGivesTheItems;
var
  r: TTyValueRow;
begin
  r := FVle.AddRow('Size', 'M');
  r.EditorKind := vekEnum;
  r.EnumValues := 'S' + LineEnding + 'M';
  FVle.OnGetPickList := @PickList;
  FVle.ClickValue(0);
  AssertNotNull('the list dropped', FVle.Dropped);
  AssertEquals('asked once', 1, FAsked);
  AssertEquals('the row''s items and the event''s', 3, FVle.Dropped.Items.Count);
  AssertEquals('the event''s last', 'Dyn-Size', FVle.Dropped.Items[2]);
  FVle.Dropped.SelectItem(2);
  AssertEquals('picked from it', 'Dyn-Size', r.Value);
end;

{ #534: OnGetPickList has LCL's signature (TGetPickListEvent: Sender, const KeyName, Values) --
  a handler written for LCL's TValueListEditor is assigned unchanged. The handler above is
  that signature; the compiler checks it. The key the event is given is the row's. }
procedure TValueListVclTest.TestGetPickListHasLclsSignature;
var
  r: TTyValueRow;
  h: TTyGetPickListEvent;
begin
  h := @PickList;
  FVle.OnGetPickList := h;
  r := FVle.AddRow('Colour', 'red');
  r.EditorKind := vekEnum;
  r.EnumValues := 'red' + LineEnding + 'blue';
  FVle.ClickValue(0);
  AssertEquals('asked', 1, FAsked);
  AssertEquals('with the row''s key', 'Colour', FAskedKey);
end;

{ #534: the old event passed the row; the key alone does not tell two child rows with the same
  key apart. While the event runs the row whose list drops is EditedRow -- also when the list
  is opened from code (BeginEdit) on a row that is not the selected one. Mutation: EditedRow
  answering the selected row. }
procedure TValueListVclTest.TestGetPickListOnARepeatedKeyFindsItsRow;
var
  a, b, ca, cb: TTyValueRow;
begin
  a := FVle.AddRow('Front', '');
  ca := a.AddChild('Size', 'S');
  ca.EditorKind := vekEnum;
  ca.EnumValues := 'S' + LineEnding + 'M';
  a.Expanded := True;
  b := FVle.AddRow('Back', '');
  cb := b.AddChild('Size', 'M');
  cb.EditorKind := vekEnum;
  cb.EnumValues := 'S' + LineEnding + 'M';
  b.Expanded := True;
  FVle.UpdateRows;
  FVle.OnGetPickList := @PickList;
  AssertTrue('setup: the second child is shown', FVle.DisplayIndexOf(cb) > 0);
  FVle.ItemIndex := FVle.DisplayIndexOf(ca);
  AssertTrue('setup: the first child is selected', FVle.SelectedRow = ca);
  AssertNull('no edit open, no edited row', FVle.EditedRow);
  FVle.BeginEdit(FVle.DisplayIndexOf(cb));
  AssertEquals('asked', 1, FAsked);
  AssertEquals('the key', 'Size', FAskedKey);
  AssertTrue('setup: the selection stayed on the other row', FAskedSelected = ca);
  AssertTrue('EditedRow is the row whose list drops', FAskedRow = cb);
end;

{ A pick-list row with TextEditable opens as text: what is typed is written. Mutation:
  BeginEdit ignoring TextEditable for vekEnum. }
procedure TValueListVclTest.TestATypedPickListRowTakesText;
var
  r: TTyValueRow;
begin
  r := FVle.AddRow('Fruit', 'apple');
  r.EditorKind := vekEnum;
  r.EnumValues := 'apple' + LineEnding + 'pear';
  r.TextEditable := True;
  FVle.ClickValue(0);
  AssertNull('no list dropped by the click', FVle.Dropped);
  AssertTrue('the text editor is up', FVle.InlineEditor.Visible);
  AssertFalse('and takes typing', FVle.InlineEditor.ReadOnly);
  AssertTrue('with a drop button', FVle.InlineEditor.ShowDropButton);
  FVle.InlineEditor.Text := 'kiwi';
  FVle.KeyInEditor(FVle.InlineEditor, VK_RETURN);
  AssertEquals('typed text written', 'kiwi', r.Value);
end;

{ The list of a typed pick-list row drops from its button, or Alt+Down: a pick writes the
  item; closed without one, the typing goes on. Mutations: DropTypedList doing nothing;
  DropClosed without its back-to-text branch. }
procedure TValueListVclTest.TestATypedPickListRowStillPicks;
var
  r: TTyValueRow;
begin
  r := FVle.AddRow('Fruit', 'apple');
  r.EditorKind := vekEnum;
  r.EnumValues := 'apple' + LineEnding + 'pear';
  r.TextEditable := True;
  FVle.ClickValue(0);
  FVle.ClickDropButton;
  AssertNotNull('the button dropped the list', FVle.Dropped);
  FVle.Dropped.SelectItem(1);
  AssertEquals('the pick written', 'pear', r.Value);
  AssertEquals('and the edit over', -1, FVle.EditingRow);

  FVle.ClickValue(0);
  FVle.InlineEditor.Text := 'fig';
  FVle.KeyInEditor(FVle.InlineEditor, VK_DOWN, [ssAlt]);
  AssertNotNull('Alt+Down dropped it', FVle.Dropped);
  FVle.EndEdit(True);
  AssertEquals('ended with the list open: the typed text is what is written', 'fig', r.Value);
end;

{ A dialog row with TextEditable takes typing beside its '…'. Mutation: BeginEdit keeping a
  dialog row read-only. }
procedure TValueListVclTest.TestADialogRowCanBeTyped;
var
  r, ro: TTyValueRow;
begin
  r := FVle.AddRow('Path', 'C:\a');
  r.EditorKind := vekDialog;
  r.TextEditable := True;
  ro := FVle.AddRow('Fixed', 'x');
  ro.EditorKind := vekDialog;
  FVle.ClickValue(0);
  AssertFalse('typed', FVle.InlineEditor.ReadOnly);
  AssertTrue('beside its button', FVle.InlineEditor.ShowEllipsis);
  FVle.InlineEditor.Text := 'D:\b';
  FVle.KeyInEditor(FVle.InlineEditor, VK_RETURN);
  AssertEquals('written', 'D:\b', r.Value);
  FVle.ClickValue(1);
  AssertTrue('without TextEditable: read-only as before', FVle.InlineEditor.ReadOnly);
end;

{ ItemProps by key: applied to the rows added with that key (ignoring case), to a row renamed
  to it, and again when the item changes. Mutations: AddRow / SetKey without ApplyItemProps;
  ItemPropsChanged doing nothing. }
procedure TValueListVclTest.TestItemPropsApplyByKey;
var
  ip: TTyValueItemProp;
  r, other: TTyValueRow;
begin
  ip := FVle.ItemProps.Add;
  ip.KeyName := 'Color';
  ip.EditorKind := vekEnum;
  ip.PickList.Text := 'Red' + LineEnding + 'Green';
  ip.TextEditable := True;
  r := FVle.AddRow('color', 'Red');
  AssertTrue('the kind', r.EditorKind = vekEnum);
  AssertEquals('the items', 'Red' + LineEnding + 'Green' + LineEnding, r.EnumValues);
  AssertTrue('typed too', r.TextEditable);
  other := FVle.AddRow('Size', '');
  AssertTrue('another key is left alone', other.EditorKind = vekText);
  ip.MaxLength := 5;
  AssertEquals('an item changed: its rows follow', 5, r.MaxLength);
  FVle.Keys[1] := 'COLOR';
  AssertTrue('renamed to the key: it applies', other.EditorKind = vekEnum);
end;

{ Streamed with the form and applied to the rows read from it. Mutation: Loaded without
  ApplyItemProps. }
procedure TValueListVclTest.TestItemPropsAreStreamed;
var
  a, b: TTyValueListEditor;
  ip: TTyValueItemProp;
  s: string;
begin
  a := TTyValueListEditor.Create(nil);
  b := TTyValueListEditor.Create(nil);
  try
    a.AddRow('Phone', '');
    ip := a.ItemProps.Add;
    ip.KeyName := 'Phone';
    ip.EditMask := '000-0000';
    ip.MaxLength := 8;
    s := StreamText(a);
    AssertTrue('written: ' + s, Pos('ItemProps', s) > 0);
    AssertTrue('the mask', Pos('000-0000', s) > 0);
    { Read back from a form file's text: the root written above also carries the editor's own
      inline editors, which a form never writes (their owner is the list, not the form). }
    ReadText(b, 'object Vle: TTyValueListEditor' + LineEnding +
      '  Items.Strings = (' + LineEnding + '    ''Phone=''' + LineEnding + '  )' + LineEnding +
      '  ItemProps = <' + LineEnding + '    item' + LineEnding +
      '      KeyName = ''Phone''' + LineEnding + '      EditMask = ''000-0000''' + LineEnding +
      '      MaxLength = 8' + LineEnding + '    end>' + LineEnding + 'end' + LineEnding);
    AssertEquals('read back', 1, b.ItemProps.Count);
    AssertEquals('the row read with it', 'Phone', b.Keys[0]);
    AssertEquals('has the mask', '000-0000', b.Row(0).EditMask);
    AssertEquals('and the length', 8, b.Row(0).MaxLength);
  finally
    b.Free;
    a.Free;
  end;
end;

{ An editor without item props writes no ItemProps line: a form saved again is the form it
  was. Mutation: ItemProps stored always. }
procedure TValueListVclTest.TestNoItemPropsWrittenWhenEmpty;
begin
  FVle.Name := 'V';
  FVle.AddRow('a', '1');
  AssertFalse('nothing written', Pos('ItemProps', StreamText(FVle)) > 0);
end;

procedure TValueListVclTest.TestColumnTitlesStreamWithAnOptIn;
var
  saved: string;
  form, back: TForm;
  source, loaded: TTyValueListEditor;
begin
  form := TForm.CreateNew(nil);
  back := TForm.CreateNew(nil);
  try
    source := TTyValueListEditor.Create(form);
    source.Name := 'ValueList';
    source.Parent := form;
    saved := StreamText(form);
    AssertEquals('existing forms need no title settings', 0, Pos('TitleCaptions', saved));
    AssertEquals('titles are off by default', 0, Pos('DisplayOptions', saved));
    source.TitleCaptions.Add('Setting');
    source.TitleCaptions.Add('Current value');
    source.DisplayOptions := [doColumnTitles];
    saved := StreamText(form);
    AssertTrue('title display stores its option name', Pos('[doColumnTitles]', saved) > 0);
    AssertTrue('custom captions stream as strings', Pos('TitleCaptions.Strings', saved) > 0);
    RegisterClass(TTyValueListEditor);
    ReadText(back, saved);
    loaded := back.FindComponent('ValueList') as TTyValueListEditor;
    AssertNotNull('the value editor loaded', loaded);
    AssertEquals('both captions round-trip', source.TitleCaptions.Text, loaded.TitleCaptions.Text);
    AssertTrue('option round-trips', doColumnTitles in loaded.DisplayOptions);
  finally
    back.Free;
    form.Free;
  end;
end;

procedure TValueListVclTest.TestColumnTitlesStayAboveTheScrollingRows;
var
  i, originalTop, originalRows, titledTop: Integer;
begin
  FVle.Font.PixelsPerInch := 144;
  FVle.ItemHeight := 24;
  for i := 0 to 19 do FVle.Strings.Add('Option ' + IntToStr(i) + '=X');
  originalTop := FVle.ItemRect(0).Top;
  originalRows := FVle.VisibleRows;
  AssertTrue('setup: several visible rows', originalRows > 2);
  FVle.DisplayOptions := [doColumnTitles];
  titledTop := FVle.ItemRect(0).Top;
  AssertTrue('a header reserves at least one DPI-scaled row', titledTop - originalTop >= 36);
  AssertTrue('the header reduces visible row count', FVle.VisibleRows < originalRows);
  FVle.TopIndex := 3;
  AssertEquals('header is above the scrolled rows', titledTop, FVle.ItemRect(3).Top);
  AssertEquals('the header is outside the row hit-test', -1, FVle.GetIndexAtY(titledTop - 2));
  FVle.ItemIndex := 3;
  FVle.ClickAt(220, titledTop - 2);
  AssertEquals('a title click keeps the current row', 3, FVle.ItemIndex);
  AssertFalse('a title click does not open an editor', FVle.InlineEditor.Visible);
  FVle.ClickValue(3);
  AssertTrue('data below the header can still be edited', FVle.InlineEditor.Visible);
  AssertEquals('inline editor follows the inset row', titledTop, FVle.InlineEditor.Top);
  FVle.DisplayOptions := [];
  AssertEquals('removing the header restores the row geometry', originalTop,
    FVle.ItemRect(FVle.TopIndex).Top);
end;

procedure TValueListVclTest.TestColumnTitleBandUsesTheGridHeaderStyle;
var
  controller: TTyStyleController;
  bmp: TBitmap;
  headerY, x, y, keyInk, valueInk: Integer;
  headerColor: TColor;
begin
  controller := TTyStyleController.Create(FForm);
  controller.LoadThemeCss(
    'TyValueListEditor { background: #FFFFFF; padding: 2px; }' +
    'TyValueListEditorRow { background: #FFFFFF; }' +
    'TyGridHeader { background: #26A54C; color: #000000; border-width: 0; }');
  FVle.Controller := controller;
  FVle.TitleCaptions.Add('Parameter');
  FVle.TitleCaptions.Add('Setting');
  FVle.Strings.Add('First=Value');
  headerY := FVle.ItemRect(0).Top + 4;
  FVle.DisplayOptions := [doColumnTitles];
  headerColor := RGBToColor($26, $A5, $4C);
  bmp := TBitmap.Create;
  try
    bmp.SetSize(FVle.ClientWidth, FVle.ClientHeight);
    FVle.DrawTo(bmp.Canvas);
    AssertEquals('grid header color fills the top band', headerColor,
      ColorToRGB(bmp.Canvas.Pixels[100, headerY]));
    keyInk := 0;
    valueInk := 0;
    for y := headerY + 2 to FVle.ItemRect(0).Top - 3 do
      for x := 8 to 202 do
        if ColorToRGB(bmp.Canvas.Pixels[x, y]) <> headerColor then
        begin
          if x < FVle.KeyColumnWidth then Inc(keyInk);
          if x > FVle.KeyColumnWidth + 5 then Inc(valueInk);
        end;
    AssertTrue('the key caption is drawn in the first column', keyInk > 20);
    AssertTrue('the value caption is drawn in the second column', valueInk > 20);
    AssertEquals('the row background begins below the title band', clWhite,
      ColorToRGB(bmp.Canvas.Pixels[100, FVle.ItemRect(0).Top + 3]));
  finally
    bmp.Free;
  end;
end;

{ ---- TDialogVle ---- }

function TDialogVle.ExecuteFontDialog(AFont: TFont): Boolean;
begin
  Inc(FontDialogs);
  Result := False;
end;

function TDialogVle.ButtonRect(AFlat: Integer): TRect;
begin
  Result := DialogButtonRect(AFlat);
end;

procedure TDialogVle.ClickButton(AFlat: Integer);
var
  r: TRect;
begin
  r := DialogButtonRect(AFlat);
  if IsRectEmpty(r) then raise EAssertionFailedError.Create('no button on row ' + IntToStr(AFlat));
  ClickAt((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
end;

type
  TListKeys = class(TTyListBox);   // KeyDown is protected

procedure TDialogVle.CtrlEnterInTheList;
var
  k: Word;
begin
  k := VK_RETURN;
  TListKeys(DropList).KeyDown(k, [ssCtrl]);
end;

{ ---- TValueListRowDialogCase ---- }

function TValueListRowDialogCase.Shown: Boolean;
begin
  Result := False;
end;

function TValueListRowDialogShownTest.Shown: Boolean;
begin
  Result := True;
end;

const
  { Every kind that has no button of its own and can be edited. }
  CPlainKinds = [vekText, vekInteger, vekFloat, vekBoolean, vekEnum, vekColor];

procedure TValueListRowDialogCase.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  FEdited := '';
  FDone := 0;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(40, 40, 420, 320);
  FVle := TDialogVle.Create(FForm);
  FVle.Parent := FForm;
  FVle.SetBounds(0, 0, 360, 260);
  FVle.Font.PixelsPerInch := 96;
  FVle.KeyColumnWidth := 120;
  FVle.OnEditRow := @EditRow;
  FVle.OnEditingDone := @Done;
  if Shown then FForm.Show
  else FVle.TabStop := False;   // a click selects, and leaves the focus where it is
  FVle.HandleNeeded;
end;

procedure TValueListRowDialogCase.TearDown;
begin
  FreeAndNil(FForm);
  FVle := nil;
end;

procedure TValueListRowDialogCase.EditRow(Sender: TObject; ARow: TTyValueRow);
begin
  FEdited := FEdited + ARow.Key + '=' + ARow.Value + ';';
end;

procedure TValueListRowDialogCase.Done(Sender: TObject);
begin
  Inc(FDone);
end;

{ A row of each kind, its key the kind's name, with a value and a list that fit it. }
function TValueListRowDialogCase.AddKind(AKind: TTyValueEditorKind;
  AHasDialog: Boolean): TTyValueRow;
begin
  Result := FVle.AddRow(GetEnumName(TypeInfo(TTyValueEditorKind), Ord(AKind)), '1');
  Result.EditorKind := AKind;
  case AKind of
    vekBoolean: Result.Value := 'True';
    vekColor: Result.Value := 'clRed';
    vekEnum: Result.EnumValues := '1' + LineEnding + '2';
    vekFont: Result.Value := 'Arial, 10';
  end;
  Result.HasDialog := AHasDialog;
end;

procedure TValueListRowDialogCase.CheckNothingIsOpen(const AMsg: string);
begin
  AssertEquals(AMsg + ': nothing is being edited', -1, FVle.EditingRow);
  AssertFalse(AMsg + ': no editor', FVle.InlineEditor.Visible or FVle.MaskEditor.Visible);
  AssertNull(AMsg + ': no list', FVle.Dropped);
end;

function TValueListRowDialogCase.Shot: TBGRABitmap;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.SetSize(FVle.ClientWidth, FVle.ClientHeight);
    FVle.DrawTo(bmp.Canvas);
    Result := TBGRABitmap.Create(bmp);
  finally
    bmp.Free;
  end;
end;

{ How many pixels of ARect differ from the pixel in its top left corner. }
function TValueListRowDialogCase.InkIn(AShot: TBGRABitmap; const ARect: TRect): Integer;
var
  x, y: Integer;
  p: PBGRAPixel;
  ground: TBGRAPixel;
begin
  Result := 0;
  ground := AShot.GetPixel(ARect.Left, ARect.Top);
  for y := ARect.Top to ARect.Bottom - 1 do
  begin
    p := AShot.ScanLine[y] + ARect.Left;
    for x := ARect.Left to ARect.Right - 1 do
    begin
      if p^ <> ground then Inc(Result);
      Inc(p);
    end;
  end;
end;

function TValueListRowDialogCase.InkIn(const ARect: TRect): Integer;
var
  sh: TBGRABitmap;
begin
  sh := Shot;
  try
    Result := InkIn(sh, ARect);
  finally
    sh.Free;
  end;
end;

{ Rows that set nothing are what they were: a button on font and dialog rows alone. }
procedure TValueListRowDialogTest.TestOffUnlessSet;
var
  k: TTyValueEditorKind;
  i: Integer;
begin
  for k := Low(k) to High(k) do
  begin
    FVle.AddRow('r', '').EditorKind := k;
    i := FVle.RowCount - 1;
    AssertFalse('a new row has no dialog', FVle.Row(i).HasDialog);
    AssertEquals('button of row ' + IntToStr(i), k in [vekFont, vekDialog],
      not IsRectEmpty(FVle.ButtonRect(i)));
  end;
end;

procedure TValueListRowDialogTest.TestOneButtonAtTheEndOfTheCell;
var
  k: TTyValueEditorKind;
  i: Integer;
  own, r: TRect;
begin
  AddKind(vekDialog, False);
  own := FVle.ButtonRect(0);
  for k := Low(k) to High(k) do
  begin
    AddKind(k);
    i := FVle.RowCount - 1;
    r := FVle.ButtonRect(i);
    AssertEquals('the place a dialog row has it: left', own.Left, r.Left);
    AssertEquals('right', own.Right, r.Right);
    AssertEquals('in its row: top', FVle.ItemRect(i).Top, r.Top);
    AssertEquals('bottom', FVle.ItemRect(i).Bottom, r.Bottom);
  end;
end;

procedure TValueListRowDialogTest.TestAClickOnItFiresOnEditRow;
var
  k: TTyValueEditorKind;
  i: Integer;
begin
  for k := Low(k) to High(k) do
    if k in CPlainKinds + [vekDialog] then
    begin
      i := FVle.RowCount;
      AddKind(k);
      FEdited := '';
      FDone := 0;
      FVle.ClickButton(i);
      AssertEquals('the row''s event, once', FVle.Strings[i] + ';', FEdited);
      AssertEquals('one edit done', 1, FDone);
      AssertEquals('the row is selected', i, FVle.ItemIndex);
      CheckNothingIsOpen(FVle.Keys[i]);
    end;
end;

{ The last row is half out of view: the press scrolls it in, and the button was under the pointer
  when it came. It opened the list. }
procedure TValueListRowDialogTest.TestAClickOnItInARowThatIsScrolledIntoView;
var
  i, sh: Integer;
begin
  for i := 0 to 9 do AddKind(vekEnum);
  sh := FVle.ItemRect(1).Top - FVle.ItemRect(0).Top;
  FVle.Height := FVle.ItemRect(4).Top + sh div 2 + 2;
  AssertEquals('setup: from the top', 0, FVle.TopIndex);
  FVle.ClickAt(FVle.ButtonRect(4).Left + 8, FVle.ItemRect(4).Top + 3);
  AssertTrue('setup: the click scrolled', FVle.TopIndex > 0);
  AssertEquals('selected', 4, FVle.ItemIndex);
  AssertEquals('the dialog', 'vekEnum=1;', FEdited);
  CheckNothingIsOpen('scrolled in');
end;

procedure TValueListRowDialogShownTest.TestAClickBesideItEditsAsBefore;
var
  k: TTyValueEditorKind;
  i: Integer;
begin
  for k := Low(k) to High(k) do
    if k in CPlainKinds then
    begin
      i := FVle.RowCount;
      AddKind(k);
      FVle.ClickAt(FVle.ButtonRect(i).Left - 1, FVle.ButtonRect(i).Top + 3);
      AssertEquals(FVle.Keys[i] + ' is being edited', i, FVle.EditingRow);
      AssertEquals('with its list where it has one', k in [vekBoolean, vekEnum, vekColor],
        FVle.Dropped <> nil);
      FVle.EndEdit(False);
      AssertEquals('no dialog', '', FEdited);
    end;
end;

{ Neither covers the other, and no gap is left between them. }
procedure TValueListRowDialogShownTest.TestEditorAndButtonShareTheCell;
var
  k: TTyValueEditorKind;
  i, cellLeft, cellRight: Integer;
begin
  AddKind(vekText, False);
  FVle.BeginEdit(0);
  cellLeft := FVle.InlineEditor.Left;
  cellRight := FVle.InlineEditor.BoundsRect.Right;
  FVle.EndEdit(False);
  for k := Low(k) to High(k) do
    if k in CPlainKinds then
    begin
      i := FVle.RowCount;
      AddKind(k);
      FVle.BeginEdit(i);
      AssertTrue(FVle.Keys[i] + ': the editor is up', FVle.InlineEditor.Visible);
      AssertEquals('from the start of the cell', cellLeft, FVle.InlineEditor.Left);
      AssertEquals('to the button', FVle.ButtonRect(i).Left, FVle.InlineEditor.BoundsRect.Right);
      AssertEquals('which has the rest', cellRight, FVle.ButtonRect(i).Right);
      AssertFalse('which it does not draw itself', FVle.InlineEditor.ShowEllipsis);
      FVle.EndEdit(False);
    end;
  { The key of the row has a cell of its own, with no button in it. }
  FVle.KeyOptions := [keyEdit];
  FVle.BeginKeyEdit(1);
  AssertEquals('a name is edited in the whole of its cell', cellLeft,
    FVle.InlineEditor.BoundsRect.Right);
  FVle.EndEdit(False);
  { A dialog row draws its button in the editor, as ever. }
  i := FVle.RowCount;
  AddKind(vekDialog);
  FVle.BeginEdit(i);
  AssertTrue('in the editor', FVle.InlineEditor.ShowEllipsis);
  AssertEquals('which has the whole cell', cellRight, FVle.InlineEditor.BoundsRect.Right);
end;

{ The editor is placed again when the columns or the control change their size. }
procedure TValueListRowDialogTest.TestTheEditorKeepsClearOfTheButton;
var
  masked: Boolean;
  r: TTyValueRow;
  ed: TTyCustomEdit;
  at: Integer;
begin
  for masked := False to True do
  begin
    FVle.Clear;
    r := AddKind(vekText);
    if masked then r.EditMask := '9';
    FVle.BeginEdit(0);
    if masked then ed := FVle.MaskEditor else ed := FVle.InlineEditor;
    AssertTrue('setup: the editor is up', ed.Visible);
    AssertEquals('at first', FVle.ButtonRect(0).Left, ed.BoundsRect.Right);
    at := ed.Left;
    FVle.KeyColumnWidth := 160;
    AssertEquals('the divider moved: starts there', at + 40, ed.Left);
    AssertEquals('and ends at the button', FVle.ButtonRect(0).Left, ed.BoundsRect.Right);
    FVle.Width := 300;
    AssertEquals('the control resized', FVle.ButtonRect(0).Left, ed.BoundsRect.Right);
    FVle.Font.PixelsPerInch := 144;
    FVle.Width := 420;
    AssertEquals('at 150%', FVle.ButtonRect(0).Left, ed.BoundsRect.Right);
    AssertEquals('where the button is 150% wide', 30,
      FVle.ButtonRect(0).Right - FVle.ButtonRect(0).Left);
    FVle.EndEdit(False);
    FVle.Font.PixelsPerInch := 96;
    FVle.Width := 360;
    FVle.KeyColumnWidth := 120;
  end;
end;

{ Without a window nothing lays the editor out again after it was placed. }
procedure TValueListRowDialogTest.TestTheEditorIsPlacedBeforeThereIsAWindow;
var
  bare: TDialogVle;
  masked: Boolean;
  ed: TTyCustomEdit;
begin
  bare := TDialogVle.Create(nil);
  try
    bare.SetBounds(0, 0, 300, 200);
    bare.Font.PixelsPerInch := 96;
    bare.AddRow('a', '1').HasDialog := True;
    for masked := False to True do
    begin
      if masked then bare.Row(0).EditMask := '9';
      if masked then ed := bare.MaskEditor else ed := bare.InlineEditor;
      bare.BeginEdit(0);
      AssertTrue('setup: the editor is up', ed.Visible);
      AssertEquals('it ends at the button', bare.ButtonRect(0).Left, ed.BoundsRect.Right);
      bare.EndEdit(False);
    end;
  finally
    bare.Free;
  end;
end;

{ What was typed is written first: the dialog opens on it. }
procedure TValueListRowDialogTest.TestTheButtonWhileTextIsTyped;
begin
  AddKind(vekText);
  FVle.ClickValue(0);
  FVle.InlineEditor.Text := 'typed';
  FVle.ClickButton(0);
  AssertEquals('the dialog has the typed text', 'vekText=typed;', FEdited);
  AssertEquals('one edit done, when the dialog was over', 1, FDone);
  CheckNothingIsOpen('text');
end;

procedure TValueListRowDialogTest.TestTheButtonWhileAMaskIsTyped;
begin
  AddKind(vekText).EditMask := '000';
  FVle.ClickValue(0);
  AssertTrue('setup: the mask editor is up', FVle.MaskEditor.Visible);
  AssertEquals('beside the button', FVle.ButtonRect(0).Left, FVle.MaskEditor.BoundsRect.Right);
  FVle.MaskEditor.Text := '123';
  FVle.ClickButton(0);
  AssertEquals('the dialog has the typed text', 'vekText=123;', FEdited);
  AssertEquals('one edit done', 1, FDone);
  CheckNothingIsOpen('mask');
  FVle.ClickValue(0);
  FVle.MaskEditor.Text := '4';
  FVle.ClickButton(0);
  AssertEquals('an unfilled mask is not written', 'vekText=123;vekText=123;', FEdited);
end;

{ A new name first, too -- and the list is sorted by it, so the row is somewhere else by then. }
procedure TValueListRowDialogTest.TestTheButtonWhileTheNameIsTyped;
begin
  FVle.Sorted := True;
  FVle.KeyOptions := [keyEdit];
  FVle.AddRow('a', '1').HasDialog := True;
  FVle.AddRow('b', '2').HasDialog := True;
  FVle.BeginKeyEdit(0);
  FVle.InlineEditor.Text := 'z';
  FVle.ClickButton(0);
  AssertEquals('setup: sorted again', 'b', FVle.Keys[0]);
  AssertEquals('the dialog of the row that was clicked', 'z=1;', FEdited);
  AssertEquals('one edit done', 1, FDone);
  CheckNothingIsOpen('name');
end;

procedure TValueListRowDialogShownTest.TestTheButtonWhileTheListIsOpen;
var
  k: TTyValueEditorKind;
  i: Integer;
  line: string;
begin
  for k := Low(k) to High(k) do
    if k in [vekBoolean, vekEnum, vekColor] then
    begin
      i := FVle.RowCount;
      AddKind(k);
      line := FVle.Strings[i];
      FVle.ClickValue(i);
      AssertNotNull('setup: the list dropped', FVle.Dropped);
      FEdited := '';
      FDone := 0;
      FVle.ClickButton(i);
      AssertEquals('the dialog, with nothing picked', line + ';', FEdited);
      AssertEquals('one edit done', 1, FDone);
      CheckNothingIsOpen(FVle.Keys[i]);
    end;
end;

procedure TValueListRowDialogShownTest.TestATypedPickListHasBothButtons;
begin
  AddKind(vekEnum).TextEditable := True;
  FVle.ClickValue(0);
  AssertTrue('the drop button is in the editor', FVle.InlineEditor.ShowDropButton);
  AssertEquals('the dialog button beside it', FVle.ButtonRect(0).Left,
    FVle.InlineEditor.BoundsRect.Right);
  FVle.ClickDropButton;
  AssertNotNull('the one drops the list', FVle.Dropped);
  AssertEquals('and no dialog', '', FEdited);
  FVle.EndEdit(False);
  FVle.ClickValue(0);
  FVle.InlineEditor.Text := 'typed';
  FVle.ClickButton(0);
  AssertEquals('the other runs the dialog', 'vekEnum=typed;', FEdited);
  CheckNothingIsOpen('typed list');
  { With its list open: that closes, the text is written, the dialog opens. }
  FEdited := '';
  FDone := 0;
  FVle.ClickValue(0);
  FVle.InlineEditor.Text := 'again';
  FVle.ClickDropButton;
  FVle.ClickButton(0);
  AssertEquals('with the list open', 'vekEnum=again;', FEdited);
  AssertEquals('one edit done', 1, FDone);
  CheckNothingIsOpen('typed list open');
end;

{ Ctrl+Enter on the selected row, as on a dialog row; Enter and F2 edit it as before. }
procedure TValueListRowDialogShownTest.TestCtrlEnterOpensIt;
var
  k: TTyValueEditorKind;
  i: Integer;
begin
  for k := Low(k) to High(k) do
    if k in CPlainKinds then
    begin
      i := FVle.RowCount;
      AddKind(k);
      FVle.ItemIndex := i;
      FEdited := '';
      FVle.Press(VK_RETURN, [ssCtrl]);
      AssertEquals('the dialog', FVle.Strings[i] + ';', FEdited);
      CheckNothingIsOpen(FVle.Keys[i]);
      FEdited := '';
      FVle.Press(VK_RETURN);
      AssertEquals('Enter edits it', i, FVle.EditingRow);
      AssertEquals('with its list', k in [vekBoolean, vekEnum, vekColor], FVle.Dropped <> nil);
      FVle.EndEdit(False);
      FVle.Press(VK_F2);
      AssertEquals('and so does F2', i, FVle.EditingRow);
      FVle.EndEdit(False);
      AssertEquals('without the dialog', '', FEdited);
    end;
  AddKind(vekText, False);
  FVle.ItemIndex := FVle.RowCount - 1;
  FVle.Press(VK_RETURN, [ssCtrl]);
  AssertEquals('no dialog on a row without one', '', FEdited);
end;

procedure TValueListRowDialogTest.TestCtrlEnterWhileTyping;
var
  r: TTyValueRow;
begin
  r := AddKind(vekText);
  FVle.ClickValue(0);
  FVle.InlineEditor.Text := 'typed';
  FVle.KeyInEditor(FVle.InlineEditor, VK_RETURN, [ssCtrl]);
  AssertEquals('in the text', 'vekText=typed;', FEdited);
  AssertEquals('one edit done', 1, FDone);

  r.EditMask := 'aaa';
  r.Value := 'abc';
  FEdited := '';
  FVle.ClickValue(0);
  FVle.KeyInEditor(FVle.MaskEditor, VK_RETURN, [ssCtrl]);
  AssertEquals('in a mask', 'vekText=abc;', FEdited);

  { In the name of the row it ends the edit, as Enter does: the dialog is the value's. }
  FEdited := '';
  FVle.KeyOptions := [keyEdit];
  FVle.BeginKeyEdit(0);
  FVle.KeyInEditor(FVle.InlineEditor, VK_RETURN, [ssCtrl]);
  AssertEquals('not in the name', '', FEdited);
  CheckNothingIsOpen('name');
end;

procedure TValueListRowDialogShownTest.TestCtrlEnterInAList;
begin
  AddKind(vekEnum);
  FVle.ClickValue(0);
  FVle.CtrlEnterInTheList;
  AssertEquals('with a list open', 'vekEnum=1;', FEdited);
  CheckNothingIsOpen('list');

  FEdited := '';
  AddKind(vekColor);
  FVle.ClickValue(1);
  FVle.CtrlEnterInTheList;
  AssertEquals('with the colours open', 'vekColor=clRed;', FEdited);
  CheckNothingIsOpen('colours');

  FEdited := '';
  AddKind(vekEnum, False);
  FVle.ClickValue(2);
  FVle.CtrlEnterInTheList;
  AssertEquals('a row without a dialog', '', FEdited);
  AssertNotNull('keeps its list', FVle.Dropped);
end;

{ The button of a row that cannot be edited is there, as a dialog row's is, and does nothing. }
procedure TValueListRowDialogTest.TestReadOnlyAsADialogRow;
var
  own, r: TTyValueRow;
  i: Integer;
begin
  own := AddKind(vekDialog, False);
  r := AddKind(vekEnum);
  AddKind(vekReadOnly);
  for i := 0 to 2 do
    AssertTrue('button on row ' + IntToStr(i), InkIn(FVle.ButtonRect(i)) > 0);
  own.ReadOnly := True;
  r.ReadOnly := True;
  for i := 0 to 2 do
  begin
    AssertTrue('still there on row ' + IntToStr(i), InkIn(FVle.ButtonRect(i)) > 0);
    FVle.ClickButton(i);
    FVle.Press(VK_RETURN, [ssCtrl]);
    FVle.InvokeRowDialog(i);
    AssertEquals('a read-only row: no dialog', '', FEdited);
    CheckNothingIsOpen('read-only row');
  end;
  own.ReadOnly := False;
  r.ReadOnly := False;
  FVle.ReadOnly := True;
  for i := 0 to 2 do
  begin
    FVle.ClickButton(i);
    FVle.Press(VK_RETURN, [ssCtrl]);
    FVle.InvokeRowDialog(i);
    AssertEquals('a read-only list: no dialog', '', FEdited);
    CheckNothingIsOpen('read-only list');
  end;
end;

procedure TValueListRowDialogTest.TestAHeadingHasNone;
var
  r: TTyValueRow;
begin
  r := AddKind(vekText);
  r.Heading := True;
  AssertTrue('no button', IsRectEmpty(FVle.ButtonRect(0)));
  FVle.ItemIndex := 0;
  FVle.Press(VK_RETURN, [ssCtrl]);
  FVle.InvokeRowDialog(0);
  AssertEquals('no dialog', '', FEdited);
end;

procedure TValueListRowDialogTest.TestAFontRowKeepsItsOwnDialog;
begin
  AddKind(vekFont);
  FVle.ClickButton(0);
  AssertEquals('the font dialog', 1, FVle.FontDialogs);
  AssertEquals('and no other', '', FEdited);
end;

{ A host that reads its rows again after every write: the row that was clicked is gone, and the
  one in its place gets the dialog -- the one with its path, not the one at its old position or
  at its old address. }
procedure TValueListRowDialogCase.RebuildInChanged(Sender: TObject; ARow: TTyValueRow);
var
  v: string;
begin
  v := ARow.Value;
  FVle.OnValueChanged := nil;
  FVle.BeginUpdate;
  try
    FVle.Clear;
    FVle.AddRow('New', 'n').HasDialog := True;
    FVle.AddRow('Last', 'l').HasDialog := True;
    FVle.AddRow('Name', v).HasDialog := True;
  finally
    FVle.EndUpdate;
  end;
end;

procedure TValueListRowDialogCase.InsertInChanged(Sender: TObject; ARow: TTyValueRow);
begin
  FVle.OnValueChanged := nil;
  FVle.InsertRowAt(1, 'New', 'n').HasDialog := True;
end;

{ The clicked row's name comes back one place further down ... }
procedure TValueListRowDialogCase.RebuildAroundInChanged(Sender: TObject; ARow: TTyValueRow);
begin
  FVle.OnValueChanged := nil;
  FVle.Clear;
  FVle.AddRow('Count', '2');
  FVle.AddRow('Font', 'f2').HasDialog := True;
  FVle.AddRow('New', 'n').HasDialog := True;
  FVle.AddRow('Menu', 'm2').HasDialog := True;
end;

{ ... or not at all. }
procedure TValueListRowDialogCase.RebuildWithoutInChanged(Sender: TObject; ARow: TTyValueRow);
begin
  FVle.OnValueChanged := nil;
  FVle.Clear;
  FVle.AddRow('Count', '2');
  FVle.AddRow('Font', 'f2').HasDialog := True;
  FVle.AddRow('Other', 'o').HasDialog := True;
end;

{ A click on the '…' of one row ends the edit that is open in another, and what that writes can
  move the rows, or build them again. The dialog is that of the row that was clicked, wherever it
  is by then; it was that of whatever row had come to its place. For the button of every kind. }
procedure TValueListRowDialogCase.CheckTheClickedRowsDialogRuns;
var
  own: Boolean;

  procedure Add(const AKey, AValue: string);
  begin
    with FVle.AddRow(AKey, AValue) do
      if own then EditorKind := vekDialog else HasDialog := True;
  end;

  procedure ClickMenuWhileCountIsTyped(AHandler: TTyValueEditEvent);
  begin
    FVle.Clear;
    FVle.AddRow('Count', '1');
    Add('Font', 'f');
    Add('Menu', 'm');
    FVle.OnValueChanged := AHandler;
    FVle.ClickValue(0);
    FVle.InlineEditor.Text := '2';
    FEdited := '';
    FVle.ClickButton(2);
    CheckNothingIsOpen('after the dialog');
  end;

begin
  for own := False to True do
  begin
    ClickMenuWhileCountIsTyped(@InsertInChanged);
    AssertEquals('setup: moved', 'New', FVle.Keys[1]);
    AssertEquals('a row was inserted above', 'Menu=m;', FEdited);
    AssertEquals('it is the selected one', 'Menu', FVle.SelectedRow.Key);

    ClickMenuWhileCountIsTyped(@RebuildAroundInChanged);
    AssertEquals('the rows were built again', 'Menu=m2;', FEdited);

    ClickMenuWhileCountIsTyped(@RebuildWithoutInChanged);
    AssertEquals('setup: built without it', 'Other', FVle.Keys[2]);
    AssertEquals('the row is gone', '', FEdited);

    FVle.Clear;
    FVle.Sorted := True;
    FVle.KeyOptions := [keyEdit];
    Add('a', '1');
    Add('b', '2');
    Add('c', '3');
    FVle.BeginKeyEdit(0);
    FVle.InlineEditor.Text := 'z';
    FEdited := '';
    FVle.ClickButton(1);
    AssertEquals('setup: sorted by the new name', 'b', FVle.Keys[0]);
    AssertEquals('a name was typed and the list sorted', 'b=2;', FEdited);
    AssertEquals('it is the selected one', 'b', FVle.SelectedRow.Key);
    FVle.Sorted := False;
    FVle.KeyOptions := [];
  end;
end;

procedure TValueListRowDialogTest.TestAClickOnItInARowThatMoves;
begin
  CheckTheClickedRowsDialogRuns;
end;

{ The same when the edit ends because the click takes the focus. }
procedure TValueListRowDialogShownTest.TestAClickOnItWhenTheFocusLeavesAnotherEditor;
begin
  CheckTheClickedRowsDialogRuns;
end;

procedure TValueListRowDialogCase.InsertOnceMenuIsSelected(Sender: TObject);
begin
  if (FVle.SelectedRow = nil) or (FVle.SelectedRow.Key <> 'Menu') then Exit;
  FVle.OnChange := nil;
  FVle.InsertRowAt(0, 'First', 'x').HasDialog := True;
end;

{ The focus leaves the editor before the click selects, so the click selects the row that has come
  to the place. The clicked one is selected in its stead -- and OnChange, which says so, may move
  the rows too. Several selected rows stay selected. }
procedure TValueListRowDialogShownTest.TestTheMovedRowIsSelected;

  procedure Rows;
  begin
    FVle.Clear;
    FVle.AddRow('Count', '1');
    FVle.AddRow('Font', 'f').HasDialog := True;
    FVle.AddRow('Menu', 'm').HasDialog := True;
    FVle.OnValueChanged := @InsertInChanged;
    FEdited := '';
  end;

begin
  Rows;
  FVle.OnChange := @InsertOnceMenuIsSelected;
  FVle.BeginEdit(0);
  FVle.InlineEditor.Text := '2';
  FVle.ClickButton(2);
  AssertEquals('setup: moved twice', 'First,Count,New,Font,Menu', FVle.Items.CommaText);
  AssertEquals('its dialog', 'Menu=m;', FEdited);
  AssertEquals('and it is selected', 'Menu', FVle.SelectedRow.Key);

  Rows;
  FVle.MultiSelect := True;
  FVle.ExtendedSelect := False;
  FVle.Selected[0] := True;
  FVle.BeginEdit(0);
  FVle.InlineEditor.Text := '2';
  FVle.ClickButton(2);
  AssertEquals('its dialog again', 'Menu=m;', FEdited);
  AssertTrue('a row selected before stays so', FVle.Selected[0]);
end;

procedure TValueListRowDialogTest.TestTheRowBuiltAgainByTheCommit;
begin
  FVle.AddRow('Name', 'first').HasDialog := True;
  FVle.AddRow('Last', 'l').HasDialog := True;
  FVle.OnValueChanged := @RebuildInChanged;
  FVle.ClickValue(0);
  FVle.InlineEditor.Text := 'typed';
  FVle.ClickButton(0);
  AssertEquals('setup: the rows are the new ones', 3, FVle.RowCount);
  AssertEquals('the dialog of the row of that name', 'Name=typed;', FEdited);
end;

procedure TValueListRowDialogCase.RemoveInChanged(Sender: TObject; ARow: TTyValueRow);
begin
  FVle.OnValueChanged := nil;
  FVle.Clear;
  FVle.AddRow('Other', 'o').HasDialog := True;
end;

procedure TValueListRowDialogTest.TestTheRowRemovedByTheCommit;
begin
  FVle.AddRow('Name', 'first').HasDialog := True;
  FVle.OnValueChanged := @RemoveInChanged;
  FVle.ClickValue(0);
  FVle.InlineEditor.Text := 'typed';
  FVle.ClickButton(0);
  AssertEquals('setup: another row is there', 'Other', FVle.Keys[0]);
  AssertEquals('no dialog: the row it was for is gone', '', FEdited);
  AssertEquals('the edit is done all the same', 1, FDone);
end;

procedure TValueListRowDialogCase.LockRowInChanged(Sender: TObject; ARow: TTyValueRow);
begin
  ARow.ReadOnly := True;
end;

procedure TValueListRowDialogCase.LockListInChanged(Sender: TObject; ARow: TTyValueRow);
begin
  FVle.ReadOnly := True;
end;

procedure TValueListRowDialogTest.TestTheRowMadeReadOnlyByTheCommit;
var
  r: TTyValueRow;
begin
  r := FVle.AddRow('Name', 'first');
  r.HasDialog := True;
  FVle.OnValueChanged := @LockRowInChanged;
  FVle.ClickValue(0);
  FVle.InlineEditor.Text := 'typed';
  FVle.ClickButton(0);
  AssertEquals('setup: written', 'typed', r.Value);
  AssertEquals('no dialog on a read-only row', '', FEdited);

  r.ReadOnly := False;
  FVle.OnValueChanged := @LockListInChanged;
  FVle.ClickValue(0);
  FVle.InlineEditor.Text := 'again';
  FVle.ClickButton(0);
  AssertEquals('setup: written again', 'again', r.Value);
  AssertEquals('nor in a read-only list', '', FEdited);
end;

{ The '…' is inside the rect a click is tested against, and nowhere else at the end of the row --
  at rest, and beside an open editor -- and a value too long for the cell leaves it as it is. }
procedure TValueListRowDialogTest.TestPaintedWhereItIsClicked;
var
  ppi, x, y, differ: Integer;
  r: TRect;
  k: TTyValueEditorKind;
  rest, editing, long: TBGRABitmap;
begin
  for ppi in [96, 144] do
    for k in [vekText, vekEnum] do
    begin
      FVle.Clear;
      FVle.Font.PixelsPerInch := ppi;
      AddKind(k).TextEditable := True;   // an enum row typed as text: no list drops
      AddKind(k, False);
      r := FVle.ButtonRect(0);
      rest := nil;
      editing := nil;
      long := nil;
      try
        rest := Shot;
        AssertTrue('painted in its rect', InkIn(rest, r) > 3);
        AssertEquals('and not before it', 0, InkIn(rest, Rect(r.Left - 40, r.Top, r.Left, r.Bottom)));
        AssertEquals('a row without a dialog has none', 0,
          InkIn(rest, Rect(r.Left, FVle.ItemRect(1).Top, r.Right, FVle.ItemRect(1).Bottom)));
        FVle.BeginEdit(0);
        AssertEquals('setup: being edited', 0, FVle.EditingRow);
        editing := Shot;
        FVle.EndEdit(False);
        FVle.Row(0).Value := StringOfChar('W', 200);
        long := Shot;
        AssertTrue('setup: the long value is drawn', InkIn(long, Rect(r.Left - 40, r.Top, r.Left, r.Bottom)) > 3);
        differ := 0;
        for y := r.Top to r.Bottom - 1 do
          for x := r.Left to r.Right - 1 do
          begin
            AssertTrue('the same beside the open editor',
              rest.GetPixel(x, y) = editing.GetPixel(x, y));
            if rest.GetPixel(x, y) <> long.GetPixel(x, y) then Inc(differ);
          end;
        AssertEquals('no pixel of the button is changed by a long value', 0, differ);
      finally
        long.Free;
        editing.Free;
        rest.Free;
      end;
    end;
end;

{ The control keeps its columns from left to right on a right-to-left form (RtlRowLayout), the
  button with them: painted and clicked in one place there too. }
procedure TValueListRowDialogShownTest.TestRightToLeft;
var
  r: TRect;
begin
  AddKind(vekEnum);
  r := FVle.ButtonRect(0);
  FForm.BiDiMode := bdRightToLeft;
  AssertTrue('setup: right to left', FVle.IsRightToLeft);
  AssertTrue('the same place', EqualRect(r, FVle.ButtonRect(0)));
  AssertTrue('painted there', InkIn(r) > 3);
  FVle.ClickButton(0);
  AssertEquals('and clicked there', 'vekEnum=1;', FEdited);
  FVle.ClickValue(0);
  AssertEquals('the editor beside it', r.Left, FVle.InlineEditor.BoundsRect.Right);
end;

{ Set at design time by key, as the other settings of a row's editor. }
procedure TValueListRowDialogTest.TestItemPropsCarryIt;
var
  ip, twin: TTyValueItemProp;
  src, back: TTyValueListEditor;
  ms: TMemoryStream;
  txt: TStringStream;
begin
  ip := FVle.ItemProps.Add;
  ip.KeyName := 'Shortcut';
  AssertFalse('off by default', ip.HasDialog);
  FVle.AddRow('Shortcut', 'F5');
  AssertFalse('and on the row', FVle.Row(0).HasDialog);
  ip.HasDialog := True;
  AssertTrue('the row follows the item', FVle.Row(0).HasDialog);
  twin := FVle.ItemProps.Add;
  twin.Assign(ip);
  AssertTrue('copied with the item', twin.HasDialog);

  src := TTyValueListEditor.Create(nil);
  back := TTyValueListEditor.Create(nil);
  ms := TMemoryStream.Create;
  txt := TStringStream.Create('');
  try
    src.ItemProps.Add.KeyName := 'Shortcut';
    ms.WriteComponent(src);
    ms.Position := 0;
    ObjectBinaryToText(ms, txt);
    AssertEquals('not written when it is off', 0, Pos('HasDialog', txt.DataString));
    src.ItemProps[0].HasDialog := True;
    ms.Clear;
    ms.WriteComponent(src);
    ms.Position := 0;
    txt.Size := 0;
    ObjectBinaryToText(ms, txt);
    AssertTrue('written when it is on', Pos('HasDialog = True', txt.DataString) > 0);
    { A form file's text: see TestItemPropsAreStreamed. }
    txt.Free;
    txt := TStringStream.Create('object Vle: TTyValueListEditor' + LineEnding +
      '  Items.Strings = (' + LineEnding + '    ''Shortcut=F5''' + LineEnding + '  )' + LineEnding +
      '  ItemProps = <' + LineEnding + '    item' + LineEnding +
      '      KeyName = ''Shortcut''' + LineEnding + '      HasDialog = True' + LineEnding +
      '    end>' + LineEnding + 'end' + LineEnding);
    ms.Clear;
    ObjectTextToBinary(txt, ms);
    ms.Position := 0;
    ms.ReadComponent(back);
    AssertTrue('read back, on the row', back.Row(0).HasDialog);
  finally
    txt.Free;
    ms.Free;
    back.Free;
    src.Free;
  end;
end;

{ ---- TColorVle ---- }

function TColorVle.ItemStatesFor(AIndex: Integer; ABaseStates: TTyStateSet): TTyStateSet;
begin
  if AIndex = DisabledRow - 1 then Include(ABaseStates, tysDisabled);
  Result := inherited ItemStatesFor(AIndex, ABaseStates);
end;

{ ---- #743 ---- }

procedure TValueListMovedRowTest.SetUp;
begin
  inherited SetUp;
  FLog := '';
  FNext := '';
  FKeep := False;
  FOpen := False;
  FVle.OnChange := @SelectionChanged;
  FVle.OnValueChanged := @Written;
  FVle.OnKeyChanged := @Renamed;
end;

procedure TValueListMovedRowFocusTest.SetUp;
begin
  inherited SetUp;
  FVle.TabStop := True;
  FForm.SetBounds(-12000, -12000, 420, 320);
  TyShowPassive(FForm);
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

procedure TValueListMovedRowTest.SelectionChanged(Sender: TObject);
begin
  if FVle.SelectedRow <> nil then FLog := FLog + FVle.SelectedRow.Key;
  FLog := FLog + ';';
end;

procedure TValueListMovedRowTest.SelectTheFirst(Sender: TObject);
begin
  FVle.OnChange := nil;
  FVle.ItemIndex := 0;
end;

procedure TValueListMovedRowTest.InsertOnceItIsWritten(Sender: TObject);
begin
  if (Pos('=', FLog) = 0) or (FVle.SelectedRow = nil) then Exit;
  FVle.OnChange := nil;
  FVle.InsertRowAt(0, 'First', 'x');
end;

procedure TValueListMovedRowTest.WrittenAndSelected(Sender: TObject; ARow: TTyValueRow);
begin
  Written(Sender, ARow);
  FVle.ItemIndex := FVle.DisplayIndexOf(FVle.FindRow('Font'));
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
        if FVle.FindRow(keys[i]) = nil then FVle.InsertRowAt(i, keys[i], 'new');
    finally
      keys.Free;
    end;
  end
  else
    Rows(FNext);
  FNext := '';
end;

{ A row for each key; 'key+' has two children. The value of each is its key in lower case. }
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
      r.Expanded := FOpen;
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
  FVle.EndEdit(False);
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

procedure TValueListMovedRowTest.Press(const APoint: TPoint; AShift: TShiftState);
begin
  FVle.PressAt(APoint.X, APoint.Y, AShift + [ssLeft]);
end;

procedure TValueListMovedRowTest.Click(AFlat, ACol: Integer; AShift: TShiftState);
begin
  Press(Spot(AFlat, ACol), AShift);
end;

function TValueListMovedRowTest.Picked: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FVle.DisplayRowCount - 1 do
    if FVle.Selected[i] then Result := Result + FVle.DisplayRow(i).Key + ' ';
  Result := Trim(Result);
end;

{ The editor is open for the row AKey, over it, with what it holds; and that row is selected. }
procedure TValueListMovedRowTest.CheckEdits(const AMsg, AKey: string; AName: Boolean);
var
  r, cell: TRect;
begin
  AssertNotNull(AMsg + ': a row is being edited', FVle.EditedRow);
  AssertEquals(AMsg + ': the clicked one', AKey, FVle.EditedRow.Key);
  AssertEquals(AMsg + ': its name or its value', AName, FVle.IsEditingKey);
  if AName then
    AssertEquals(AMsg + ': the text', AKey, FVle.InlineEditor.Text)
  else
    AssertEquals(AMsg + ': the text', FVle.EditedRow.Value, FVle.InlineEditor.Text);
  r := FVle.InlineEditor.BoundsRect;
  cell := FVle.ItemRect(FVle.EditingRow);
  AssertTrue(AMsg + ': the editor is on it', (r.Top = cell.Top) and (r.Bottom = cell.Bottom));
  AssertTrue(AMsg + ': in view', (r.Top >= 0) and (r.Bottom <= FVle.ClientHeight));
  AssertNotNull(AMsg + ': a row is selected', FVle.SelectedRow);
  AssertEquals(AMsg + ': the same', AKey, FVle.SelectedRow.Key);
end;

procedure TValueListMovedRowTest.TestAClickOnAValue;
begin
  Rows('Count,Font,Menu');
  TypeInFirst('Count,New,Font,Menu', True);
  Click(2, 1);
  CheckEdits('a row came in above', 'Menu');
  if TakesFocus then
    AssertEquals('written, then one selection', 'Count=2;Menu;', FLog)
  else
    AssertEquals('one selection, then written', 'Menu;Count=2;', FLog);

  Rows('Count,Font,Menu');
  TypeInFirst('Menu,Count,Font');
  Click(2, 1);
  CheckEdits('built again in another order', 'Menu');
  if TakesFocus then
    AssertEquals('selected once', 'Count=2;Menu;', FLog)
  else
    AssertEquals('and selected again among the new rows', 'Menu;Count=2;Menu;', FLog);

  Rows('Count,Font,Menu');
  TypeInFirst('Count,Font,Other');
  Click(2, 1);
  CheckNothingIsOpen('built again without it');
  AssertNull('nothing is selected in its stead', FVle.SelectedRow);
  if TakesFocus then AssertEquals('nor was', 'Count=2;', FLog);

  { The handler of the write selects a row. The click selects after it, or has done so before. }
  Rows('Count,Font,Menu');
  TypeInFirst('Menu,Count,Font');
  FVle.OnValueChanged := @WrittenAndSelected;
  Click(2, 1);
  AssertEquals('the clicked one is edited', 'Menu', FVle.EditedRow.Key);
  if TakesFocus then AssertEquals('and selected', 'Menu', FVle.SelectedRow.Key)
  else AssertEquals('the application''s choice stands', 'Font', FVle.SelectedRow.Key);
  FVle.OnValueChanged := @Written;

  { OnChange says that it is selected, and may move the rows once more. }
  Rows('Count,Font,Menu');
  TypeInFirst('Menu,Count,Font');
  FVle.OnChange := @InsertOnceItIsWritten;
  Click(2, 1);
  AssertEquals('setup: moved twice', 'First,Menu,Count,Font', FVle.Items.CommaText);
  CheckEdits('moved twice', 'Menu');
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
  AssertNull('nothing is selected in its stead', FVle.SelectedRow);

  { Sorted by the name that was typed, by the list itself. }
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
var
  i: Integer;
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

  if not TakesFocus then
  begin
    { The value of a row that cannot be edited ends no edit by itself, as before. }
    for i := 0 to 1 do
    begin
      Rows('Count,Font,Menu');
      if i = 0 then FVle.Row(2).ReadOnly := True else FVle.Row(2).Heading := True;
      TypeInFirst('Menu,Font,Count');
      Click(2, 1);
      AssertEquals('the edit goes on', 0, FVle.EditingRow);
      AssertEquals('with what was typed', '2', FVle.InlineEditor.Text);
      AssertEquals('the row is selected', 'Menu', Picked);
      FNext := '';
    end;
    Exit;
  end;
  Rows('Count,Font,Menu');
  FVle.Row(2).ReadOnly := True;
  TypeInFirst('Count,New,Font,Menu', True);
  Click(2, 1);
  CheckNothingIsOpen('a read-only row');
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
  Press(p);
  if not TakesFocus then FVle.EndEdit(True);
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
  FNext := 'Count,Face,Menu';
  Click(1, 1);
  CheckEdits('its value', 'Face');

  Rows('Count,Font+,Menu');
  FVle.SetExpanded(FVle.Row(1), True);
  Click(1, 0);
  FVle.InlineEditor.Text := 'Face';
  FNext := 'Menu,Face+,Count';
  Click(3, 1);
  AssertNull('setup: in a row that is closed now', FVle.EditedRow);
  FVle.SetExpanded(FVle.Row(1), True);
  AssertEquals('nothing is open, nor selected in its stead', '', Picked);

  Rows('Count,Font+,Menu');
  FVle.SetExpanded(FVle.Row(1), True);
  Click(1, 0);
  FVle.InlineEditor.Text := 'Face';
  FOpen := True;
  FNext := 'New,Count,Face+';
  Click(3, 1);
  CheckEdits('a row below it', 'Two');
  AssertEquals('in the renamed one', 'Face.Two', FVle.RowPath(FVle.EditedRow));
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
  AssertEquals('setup: it is the last one now', 50, FVle.DisplayIndexOf(FVle.FindRow('z')));
  CheckEdits('down', 'z');

  FVle.EndEdit(False);
  Click(48, 0);
  FVle.InlineEditor.Text := 'a';
  Click(48, 1);
  AssertEquals('setup: and the first one', 'a', FVle.DisplayRow(0).Key);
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
  CheckEdits('moved', 'Same');
  AssertEquals('it is that one', 3, FVle.EditingRow);

  Rows('Count,Same,Same,Same');
  TypeInFirst('Count,Same,Same,Same');
  Click(2, 1);
  CheckEdits('the same names', 'Same');
  AssertEquals('the second of them', 2, FVle.EditingRow);

  Rows('Count,"","",""');
  TypeInFirst('Count,"","",""');
  Click(2, 1);
  CheckEdits('no names', '');
  AssertEquals('the second of those', 2, FVle.EditingRow);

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
        Result := Result + FVle.Row(i).Key + ' ';
    Result := Trim(Result);
  end;

  procedure ClickTriangle(AFlat: Integer);
  begin
    Press(Point(6, FVle.ItemRect(AFlat).CenterPoint.Y));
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

  Rows('Count,Font+,Menu+');
  FVle.SetExpanded(FVle.Row(2), True);
  TypeInFirst('Count,New,Font,Menu', True);
  ClickTriangle(2);
  AssertEquals('one that is open is closed', '', Open);
end;

{ The second press of a double click comes at the same point, and the row has gone from there. }
procedure TValueListMovedRowTest.TestADoubleClick;
var
  p: TPoint;
begin
  Rows('Count,Font,Menu');
  TypeInFirst('Count,New,Font,Menu', True);
  p := Spot(2, 1);
  Press(p);
  AssertEquals('setup: another row is there', 'Font', FVle.DisplayRow(2).Key);
  Press(p, [ssDouble]);
  CheckEdits('a value', 'Menu');
  Press(p);   // a third one too: the LCL tells this control of double clicks only
  CheckEdits('a click of its own', 'Font');
  Press(p, [ssDouble]);
  CheckEdits('and the double click that begins with it', 'Font');

  { What an OnDblClick reads. }
  Rows('Count,Font,Menu');
  TypeInFirst('Menu,Count,Font');
  p := Spot(2, 0);
  Press(p);
  Press(p, [ssDouble]);
  AssertEquals('a name', 'Menu', Picked);

  Rows('Count,Font,Menu');
  TypeInFirst('Count,Font,Other');
  p := Spot(2, 1);
  Press(p);
  Press(p, [ssDouble]);
  CheckNothingIsOpen('a row that is gone');
  AssertEquals('and nothing is selected', '', Picked);

  { Where nothing moved it is the row under the pointer, whatever was clicked before. }
  Rows('Count,Font,Menu');
  Click(1, 1);
  Click(2, 1, [ssDouble]);
  CheckEdits('no first press to go by', 'Menu');
end;

procedure TValueListMovedRowTest.TestADoubleClickOnTheTriangleAndTheButton;
var
  p: TPoint;
begin
  Rows('Count,Font+,Menu+');
  TypeInFirst('Count,New,Font,Menu', True);
  p := Point(6, FVle.ItemRect(2).CenterPoint.Y);
  Press(p);
  AssertTrue('the first press opens it', FVle.FindRow('Menu').Expanded);
  Press(p, [ssDouble]);
  AssertFalse('the second closes it, as where nothing moves', FVle.FindRow('Menu').Expanded);
  AssertFalse('and opens no other', FVle.FindRow('Font').Expanded);

  Rows('Count,Font,Menu');
  FVle.Row(1).HasDialog := True;
  FVle.Row(2).HasDialog := True;
  TypeInFirst('Count,New,Font,Menu', True);
  FEdited := '';
  p := FVle.ButtonRect(2).CenterPoint;
  Press(p);
  Press(p, [ssDouble]);
  AssertEquals('its dialog, both times', 'Menu=menu;Menu=menu;', FEdited);

  { The button beside the open editor. }
  Rows('Count,Font,Menu');
  FVle.Row(0).HasDialog := True;
  TypeInFirst('New,Other,Count,Font,Menu', True);
  FEdited := '';
  p := FVle.ButtonRect(0).CenterPoint;
  Press(p);
  AssertEquals('setup: moved', 2, FVle.DisplayIndexOf(FVle.FindRow('Count')));
  FVle.Row(0).HasDialog := True;
  Press(p, [ssDouble]);
  AssertEquals('its own', 'Count=2;Count=2;', FEdited);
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
  Click(0, 0);
  FNext := '';
  Click(2, 0, [ssShift]);
  AssertEquals('Shift, nothing being edited', 'Count Font Menu', Picked);

  Rows('Count,Font,Menu,Last');
  TypeInFirst('Last,Menu,Font,Count');
  Click(2, 0, [ssCtrl]);
  AssertEquals('built again', 'Menu', Picked);

  Rows('Count,Font,Menu,Last');
  TypeInFirst('Count,New,Font,Menu,Last', True);
  Click(2, 0);
  AssertEquals('a plain click leaves that one', 'Menu', Picked);

  FVle.ExtendedSelect := False;
  Rows('Count,Font,Menu,Last');
  TypeInFirst('Count,New,Font,Menu,Last', True);
  Click(2, 0);
  AssertEquals('the simple kind adds it', 'Count Menu', Picked);

  if TakesFocus then Exit;
  { The click took the row out of the selection. Built again, it is not put back. }
  FVle.ExtendedSelect := True;
  Rows('Count,Font,Menu,Last');
  Click(0, 0);
  Click(2, 0, [ssCtrl]);
  FVle.BeginEdit(0);
  FVle.InlineEditor.Text := '2';
  FNext := 'Last,Menu,Font,Count';
  FKeep := False;
  Click(2, 0, [ssCtrl]);
  AssertEquals('taken out', '', Picked);
end;

{ The same events, in the order they always came in. }
procedure TValueListMovedRowTest.TestNothingMoves;
begin
  Rows('Count,Font,Menu');
  TypeInFirst('');
  if not TakesFocus then
  begin
    Click(0, 1);
    AssertEquals('the cell that is edited: the typing goes on', '2', FVle.InlineEditor.Text);
    AssertEquals('nothing is written', '', FLog);
  end;
  Click(2, 1);
  CheckEdits('a value', 'Menu');
  if TakesFocus then
    AssertEquals('a value: written, selected', 'Count=2;Menu;', FLog)
  else
    AssertEquals('a value: selected, written', 'Menu;Count=2;', FLog);
  FLog := '';
  Click(2, 0);
  CheckNothingIsOpen('the name of the same row');
  AssertEquals('the name of the same row: nothing to tell', '', FLog);
  Click(1, 0);
  AssertEquals('a name: selected', 'Font;', FLog);

  { What the application does to the selection while it is told stays done. }
  FLog := '';
  FVle.OnChange := @SelectTheFirst;
  Click(2, 1);
  AssertEquals('it selected another row', 'Count', FVle.SelectedRow.Key);
  AssertEquals('and the clicked one is edited', 'Menu', FVle.EditedRow.Key);
end;

{ ---- TValueListRowColorCase ---- }

const
  { The colours of the theme below, and two of an application. }
  CInk      = TColor($00000000);
  CSelInk   = TColor($0000FFFF);   // yellow
  COwnKey   = TColor($000000FF);   // red
  COwnValue = TColor($0000FF00);   // green
  COwnGroup = TColor($00FFFF00);   // cyan, a heading's
  { Big and heavy text: its strokes are wide enough to hold pixels of the ink itself. }
  CListCss =
    'TyValueListEditor { background: #FFFFFF; color: #000000; padding: 2px; border-width: 0; }' +
    'TyValueListEditorRow { background: #FFFFFF; color: #000000; font-size: 20; font-weight: 700; }';
  CSelCss = 'TyValueListEditorRow:active { background: #0000FF; color: #FFFF00; }';

procedure TValueListRowColorCase.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(40, 40, 420, 320);
  FCtl := TTyStyleController.Create(FForm);
  FVle := TColorVle.Create(FForm);
  FVle.Parent := FForm;
  FVle.SetBounds(0, 0, 360, 260);
  FVle.Font.PixelsPerInch := 96;
  FVle.KeyColumnWidth := 160;
  FVle.ItemHeight := 36;
  FVle.Controller := FCtl;
  Theme(CListCss + CSelCss);
  FVle.AddRow('HHHH', 'EEEE');
  FVle.AddRow('HHHH', 'EEEE');
end;

procedure TValueListRowColorCase.TearDown;
begin
  FreeAndNil(FForm);
  FVle := nil;
  FCtl := nil;
end;

procedure TValueListRowColorCase.Theme(const ACss: string);
begin
  FCtl.LoadThemeCss(ACss);
end;

{ How many pixels of the cell (0: names, 1: values, -1: the whole row) are drawn in each of
  AColors. }
function TValueListRowColorCase.CountOf(AFlat, ACol: Integer;
  const AColors: array of TColor): TIntegerDynArray;
var
  bmp: TBitmap;
  shot: TBGRABitmap;
  r: TRect;
  p: PBGRAPixel;
  c: TColor;
  x, y, i: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AColors));
  r := FVle.ItemRect(AFlat);
  if ACol = 0 then r.Right := r.Left + FVle.KeyColumnWidth - 2
  else if ACol = 1 then r.Left := r.Left + FVle.KeyColumnWidth + 3;
  shot := nil;
  bmp := TBitmap.Create;
  try
    bmp.SetSize(FVle.ClientWidth, FVle.ClientHeight);
    FVle.DrawTo(bmp.Canvas);
    shot := TBGRABitmap.Create(bmp);
    for y := r.Top to r.Bottom - 1 do
    begin
      p := shot.ScanLine[y] + r.Left;
      for x := r.Left to r.Right - 1 do
      begin
        c := RGBToColor(p^.red, p^.green, p^.blue);
        for i := 0 to High(AColors) do
          if c = AColors[i] then Inc(Result[i]);
        Inc(p);
      end;
    end;
  finally
    shot.Free;
    bmp.Free;
  end;
end;

{ The text of the cell is in AWant, and in no other of the colours these tests use. }
procedure TValueListRowColorCase.CheckInk(const AMsg: string; AFlat, ACol: Integer; AWant: TColor);
const
  CAll: array[0..3] of TColor = (CInk, CSelInk, COwnKey, COwnValue);
var
  n: TIntegerDynArray;
  i: Integer;
  msg: string;
begin
  n := CountOf(AFlat, ACol, CAll);
  for i := 0 to High(CAll) do
  begin
    msg := Format('%s: row %d, column %d, pixels of %s: %d', [AMsg, AFlat, ACol,
      ColorToString(CAll[i]), n[i]]);
    if CAll[i] = AWant then AssertTrue(msg, n[i] > 10)
    else AssertTrue(msg + ', none wanted', n[i] = 0);
  end;
end;

procedure TValueListRowColorTest.TestTheThemesColourUnlessSet;
var
  r: TTyValueRow;
begin
  r := TTyValueRow.Create;
  try
    AssertTrue('a new row leaves its name to the theme', r.KeyColor = clDefault);
  finally
    r.Free;
  end;
  CheckInk('at rest', 0, 0, CInk);
  CheckInk('at rest', 0, 1, CInk);
  FVle.ItemIndex := 0;
  CheckInk('selected', 0, 0, CSelInk);
  CheckInk('selected', 0, 1, CSelInk);
end;

procedure TValueListRowColorTest.TestEachColourItsOwnColumn;
begin
  FVle.Row(0).KeyColor := COwnKey;
  CheckInk('a name of its own', 0, 0, COwnKey);
  CheckInk('a name of its own', 0, 1, CInk);
  CheckInk('the other row', 1, 0, CInk);
  FVle.Row(0).TextColor := COwnValue;
  CheckInk('both', 0, 0, COwnKey);
  CheckInk('both', 0, 1, COwnValue);
  FVle.Row(0).KeyColor := clDefault;
  CheckInk('given back', 0, 0, CInk);
  CheckInk('given back', 0, 1, COwnValue);
end;

{ The issue: a red value stood on the blue selection. }
procedure TValueListRowColorCase.CheckTheSelectedRow;
var
  i: Integer;
begin
  for i := 0 to 1 do
  begin
    FVle.Row(i).KeyColor := COwnKey;
    FVle.Row(i).TextColor := COwnValue;
  end;
  FVle.ItemIndex := 0;
  CheckInk('the selected row', 0, 0, CSelInk);
  CheckInk('the selected row', 0, 1, CSelInk);
  CheckInk('the other one', 1, 0, COwnKey);
  CheckInk('the other one', 1, 1, COwnValue);
  FVle.ItemIndex := -1;
  CheckInk('no longer selected', 0, 0, COwnKey);
  CheckInk('no longer selected', 0, 1, COwnValue);
end;

procedure TValueListRowColorTest.TestTheSelectedRowHasTheThemesColours;
begin
  CheckTheSelectedRow;
end;

{ The row is drawn selected either way. }
procedure TValueListRowColorShownTest.TestTheSelectedRowWithTheFocusAndWithoutIt;
var
  focus: Boolean;
  other: TWinControl;
begin
  other := TWinControl.Create(FForm);
  other.Parent := FForm;
  other.SetBounds(365, 0, 20, 20);
  FForm.Show;
  for focus := False to True do
  begin
    if focus then FVle.SetFocus else other.SetFocus;
    AssertEquals('setup: the focus', focus, FVle.Focused);
    CheckTheSelectedRow;
  end;
end;

procedure TValueListRowColorTest.TestEveryRowOfAMultipleSelection;
var
  i: Integer;
begin
  FVle.AddRow('HHHH', 'EEEE');
  for i := 0 to 2 do
  begin
    FVle.Row(i).KeyColor := COwnKey;
    FVle.Row(i).TextColor := COwnValue;
  end;
  FVle.MultiSelect := True;
  FVle.Selected[0] := True;
  FVle.Selected[2] := True;
  for i := 0 to 2 do
    if i <> 1 then
    begin
      CheckInk('selected', i, 0, CSelInk);
      CheckInk('selected', i, 1, CSelInk);
    end;
  CheckInk('not selected', 1, 0, COwnKey);
  CheckInk('not selected', 1, 1, COwnValue);
end;

{ A theme that marks the selected row without a word about its text. }
procedure TValueListRowColorTest.TestOwnColoursStayWhereTheSelectionGivesNone;
begin
  Theme(CListCss + 'TyValueListEditorRow:active { background: #E0E0E0; }');
  FVle.Row(0).KeyColor := COwnKey;
  FVle.Row(0).TextColor := COwnValue;
  FVle.ItemIndex := 0;
  CheckInk('selected', 0, 0, COwnKey);
  CheckInk('selected', 0, 1, COwnValue);
end;

{ ... and one that says the text stays as it is: that is the colour it gives. }
procedure TValueListRowColorTest.TestASelectedInkLikeTheOneAtRestCounts;
begin
  Theme(CListCss + 'TyValueListEditorRow:active { background: #E0E0E0; color: #000000; }');
  FVle.Row(0).KeyColor := COwnKey;
  FVle.Row(0).TextColor := COwnValue;
  FVle.ItemIndex := 0;
  CheckInk('selected', 0, 0, CInk);
  CheckInk('selected', 0, 1, CInk);
end;

{ A theme can give the two columns selected colours of their own (TyValueListEditorKey:active,
  -Value:active); one column's is no reason to drop the row's own colour in the other. }
procedure TValueListRowColorTest.TestTheColumnsOwnSelectedColours;
const
  CKeySel = TColor($00FF00FF);
  CValueSel = TColor($00FFFF00);
begin
  Theme(CListCss + CSelCss + 'TyValueListEditorKey:active { color: #FF00FF; }' +
    'TyValueListEditorValue:active { color: #00FFFF; } TyValueListEditorKey:hover { color: #FFFF00; }' +
    'TyValueListEditorValue:hover { color: #00FF00; }');
  FVle.ItemIndex := 0;
  AssertTrue('the name in its own selected colour', CountOf(0, 0, [CKeySel])[0] > 10);
  AssertTrue('the value in its own', CountOf(0, 1, [CValueSel])[0] > 10);
  CheckInk('not at rest', 1, 0, CInk);
  CheckInk('not at rest', 1, 1, CInk);
  FVle.MouseMove([], 20, FVle.ItemRect(1).Top + 10);
  CheckInk('under the pointer', 1, 0, CSelInk);
  CheckInk('under the pointer', 1, 1, COwnValue);
  FVle.Row(0).KeyColor := COwnKey;
  FVle.Row(0).TextColor := COwnValue;
  AssertTrue('before the row''s own name colour', CountOf(0, 0, [CKeySel])[0] > 10);
  AssertTrue('before the row''s own value colour', CountOf(0, 1, [CValueSel])[0] > 10);

  Theme(CListCss + 'TyValueListEditorRow:active { background: #E0E0E0; }' +
    'TyValueListEditorKey:active { color: #FF00FF; }');
  AssertTrue('the names have one', CountOf(0, 0, [CKeySel])[0] > 10);
  CheckInk('the values have none', 0, 1, COwnValue);
end;

const
  { The triangle in its colour, not a paler one. }
  CChevronCss = ':root { --glyph-chevron-alpha: 255; }';
  { A colour for the triangle and one for the divider, each for a row at rest, under the pointer,
    selected and disabled. }
  CPartCss =
    'TyValueListEditorExpander { color: #FF0000; } TyValueListEditorExpander:hover { color: #00FF00; }' +
    'TyValueListEditorExpander:active { color: #FF00FF; }' +
    'TyValueListEditorExpander:disabled { color: #808000; }' +
    'TyValueListEditorDivider { background: #000080; }' +
    'TyValueListEditorDivider:hover { background: #008000; }' +
    'TyValueListEditorDivider:active { background: #800080; }' +
    'TyValueListEditorDivider:disabled { background: #008080; }';
  CTriangle: array[0..3] of TColor = ($000000FF, $0000FF00, $00FF00FF, $00008080);
  CDivider: array[0..3] of TColor = ($00800000, $00008000, $00800080, $00808000);

{ No rows, and a scale at which the triangle's thin lines hold pixels of its colour. }
procedure TValueListRowColorCase.DrawLarge;
begin
  FVle.Clear;
  FVle.Font.PixelsPerInch := 384;
  FVle.SetBounds(0, 0, 900, 700);
end;

{ #744: the two are drawn in the state of the row, as the columns' text is. A colour for the row at
  rest stood on the selection too. }
procedure TValueListRowColorTest.TestTheExpanderAndTheDividerInTheRowsState;

  { AState: the place in the lists above. }
  procedure Check(const AMsg: string; AFlat, AState: Integer);
  var
    tri, line: TIntegerDynArray;
    i: Integer;
  begin
    tri := CountOf(AFlat, 0, CTriangle);
    line := CountOf(AFlat, -1, CDivider);
    for i := 0 to 3 do
    begin
      AssertEquals(Format('%s: the triangle in colour %d (%d pixels)', [AMsg, i, tri[i]]),
        i = AState, tri[i] > 3);
      AssertEquals(Format('%s: the divider in colour %d (%d pixels)', [AMsg, i, line[i]]),
        i = AState, line[i] > 20);
    end;
  end;

var
  i: Integer;
begin
  Theme(CChevronCss + CListCss + CSelCss + CPartCss +
    'TyValueListEditorRow:hover { background: #F0F0F0; }');
  DrawLarge;
  for i := 0 to 2 do FVle.AddRow('', '').AddChild('', '');
  FVle.UpdateRows;
  for i := 0 to 2 do FVle.SetExpanded(FVle.Row(i), False);
  FVle.ItemIndex := 1;
  FVle.MouseMove([], 60, FVle.ItemRect(2).Top + 10);
  Check('at rest', 0, 0);
  Check('selected', 1, 2);
  Check('under the pointer', 2, 1);
  FVle.DisabledRow := 1;   // counted from 1
  Check('disabled', 0, 3);
  FVle.DisabledRow := 0;
  Check('at rest again', 0, 0);

  { Only the plain rules: they are for every state, as they were. }
  Theme(CChevronCss + CListCss + CSelCss + 'TyValueListEditorExpander { color: #FF0000; }' +
    'TyValueListEditorDivider { background: #000080; }');
  Check('one colour, at rest', 0, 0);
  Check('one colour, selected', 1, 0);

  { No rules: the row's own colour, as it was. }
  Theme(CChevronCss + CListCss + CSelCss);
  AssertTrue('no rule: the selected text''s', CountOf(1, 0, [CSelInk])[0] > 3);
  AssertTrue('no rule: the text''s', CountOf(0, 0, [CInk])[0] > 3);
end;

{ At rest the triangle has the colour of the heading's text; under the pointer and selected the
  heading is a row like any other. }
procedure TValueListRowColorTest.TestTheExpanderOfAHeading;

  function Colours: string;
  var
    n: TIntegerDynArray;
    i: Integer;
  begin
    n := CountOf(0, 0, [CTriangle[0], CTriangle[1], CTriangle[2], COwnGroup]);
    Result := '';
    for i := 0 to High(n) do
      if n[i] > 3 then Result := Result + IntToStr(i);
  end;

begin
  Theme(CChevronCss + CListCss + CSelCss + CPartCss +
    'TyValueListEditorGroup { background: #E0E0E0; color: #00FFFF; }');
  DrawLarge;
  FVle.AddRow('', '').AddChild('', '');
  FVle.Row(0).Heading := True;
  FVle.UpdateRows;
  AssertEquals('at rest: the heading''s', '3', Colours);
  FVle.MouseMove([], 60, FVle.ItemRect(0).Top + 10);
  AssertEquals('under the pointer', '1', Colours);
  FVle.MouseMove([], 60, 650);
  FVle.ItemIndex := 0;
  AssertEquals('selected', '2', Colours);
end;

{ Font.Color of the list is the application's colour for every row; the selected one keeps the
  theme's, as in the other lists. }
procedure TValueListRowColorTest.TestTheListsFontColourStopsAtTheSelection;
begin
  FVle.Font.Color := COwnKey;
  CheckInk('at rest', 0, 0, COwnKey);
  CheckInk('at rest', 0, 1, COwnKey);
  FVle.ItemIndex := 0;
  CheckInk('selected', 0, 0, CSelInk);
  CheckInk('selected', 0, 1, CSelInk);
  FVle.Row(1).KeyColor := COwnValue;
  CheckInk('a row''s own colour before the list''s', 1, 0, COwnValue);
  { The same for a colour from its StyleOverride. }
  FVle.Font.Color := clDefault;
  FVle.Row(1).KeyColor := clDefault;
  FVle.StyleOverride := 'color: #FF0000';
  CheckInk('override, at rest', 1, 0, COwnKey);
  CheckInk('override, at rest', 1, 1, COwnKey);
  CheckInk('override, selected', 0, 0, CSelInk);
  CheckInk('override, selected', 0, 1, CSelInk);
end;

{ A heading's name can be coloured too, over its band; selected it is as any other row. }
procedure TValueListRowColorTest.TestAHeading;
begin
  Theme(CListCss + CSelCss + 'TyValueListEditorGroup { background: #E0E0E0; color: #000000; }');
  FVle.Row(0).Heading := True;
  CheckInk('at rest', 0, 0, CInk);
  FVle.Row(0).KeyColor := COwnKey;
  CheckInk('of its own', 0, 0, COwnKey);
  FVle.ItemIndex := 0;
  CheckInk('selected', 0, 0, CSelInk);
end;

{ A disabled list is dimmed whole, the rows' own colours with it. }
procedure TValueListRowColorTest.TestADisabledList;
begin
  Theme(CListCss + CSelCss + 'TyValueListEditor:disabled { opacity: 0.5; }');
  FVle.Row(0).KeyColor := COwnKey;
  FVle.Row(0).TextColor := COwnValue;
  CheckInk('enabled', 0, 0, COwnKey);
  FVle.Enabled := False;
  AssertEquals('no name at full strength', 0, CountOf(0, 0, [COwnKey])[0]);
  AssertEquals('no value either', 0, CountOf(0, 1, [COwnValue])[0]);
  AssertTrue('the names are still there', CountOf(0, 0, [clWhite])[0] <
    (FVle.KeyColumnWidth - 2) * FVle.ItemHeight);
end;

procedure TValueListRowColorTest.TestARowDrawnAsDisabled;
begin
  Theme(CListCss + 'TyValueListEditorRow:disabled { color: #FFFF00; }');
  FVle.DisabledRow := 1;
  FVle.Row(0).KeyColor := COwnKey;
  FVle.Row(0).TextColor := COwnValue;
  CheckInk('the theme''s disabled colour', 0, 0, CSelInk);
  CheckInk('the theme''s disabled colour', 0, 1, CSelInk);
end;

initialization
  RegisterTest(TValueListVclTest);
  RegisterTest(TValueListRowDialogTest);
  RegisterTest(TValueListRowDialogShownTest);
  RegisterTest(TValueListMovedRowTest);
  RegisterTest(TValueListMovedRowFocusTest);
  RegisterTest(TValueListRowColorTest);
  RegisterTest(TValueListRowColorShownTest);
end.
