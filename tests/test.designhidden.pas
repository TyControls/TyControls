unit test.designhidden;
{ #130: the published properties that can never act on the control that publishes them are
  hidden from the designer -- they stay published, a form saved with one has to load --
  and where a descendant does use one, it is offered again there. Read off the registration
  source, as tests/test.designeditors.pas does; that unit checks each registration names a
  property the class really publishes. }
{$mode objfpc}{$H+}
interface

uses
  Classes, SysUtils, TypInfo, Controls, fpcunit, testregistry, test.designregistry,
  tyControls.Columns, tyControls.Grid, tyControls.ComboBox, tyControls.ListBox,
  tyControls.ColorBox, tyControls.ColorComboBox, tyControls.ColorListBox,
  tyControls.FontComboBox, tyControls.FontListBox, tyControls.FontSizeComboBox;

type
  TDesignHiddenTest = class(TTestCase)
  private
    function EditorFor(const ABase, AProp: string): string;
  published
    procedure TestNumericEditsHideCharCase;
    procedure TestPickOnlyCombosHideTheTextProperties;
    procedure TestPickOnlyCombosListOnlyPickOnlyStyles;
    procedure TestTheDrawGridHidesWhatOnlyTheStringGridUses;
    procedure TestAGridsHeaderHidesMainColumn;
    procedure TestTheShellViewsHideTheirModels;
    procedure TestTheTextInputsHideChildSizing;
    procedure TestSizePriorityIsTheGridsOnly;   // #155
    procedure TestTheGeneratedComboRowsAreHidden;
    procedure TestRowsThatAreNotSavedAreNotOffered;
  end;

implementation

function Squeeze(const S: string): string;
var i: Integer;
begin
  Result := '';
  for i := 1 to Length(S) do
    if S[i] > ' ' then Result := Result + S[i];
end;

{ The editor registered for exactly (ABase, AProp), or '' when there is none. }
function TDesignHiddenTest.EditorFor(const ABase, AProp: string): string;
var
  regs: TStringList;
  i: Integer;
  ty, base, prop, ed: string;
begin
  Result := '';
  regs := TStringList.Create;
  try
    CollectPropertyEditorRegistrations(regs);
    for i := 0 to regs.Count - 1 do
      if SplitEditorRegistration(regs[i], ty, base, prop, ed)
         and SameText(Squeeze(base), ABase) and SameText(Squeeze(prop), AProp) then
        Exit(Squeeze(ed));
  finally
    regs.Free;
  end;
end;

procedure TDesignHiddenTest.TestNumericEditsHideCharCase;
begin
  AssertEquals('TTyNumericEdit.CharCase', 'THiddenPropertyEditor',
    EditorFor('TTyNumericEdit', 'CharCase'));
end;

procedure TDesignHiddenTest.TestPickOnlyCombosHideTheTextProperties;
const
  CLS: array[0..5] of string = ('TTyAdvancedComboBox', 'TTyCheckComboBox', 'TTyColorBox',
    'TTyFilterComboBox', 'TTyOfficeComboBox', 'TTyShellComboBox');
  PROPS: array[0..2] of string = ('MaxLength', 'CharCase', 'ReadOnly');
var
  c, p: Integer;
begin
  for c := 0 to High(CLS) do
    for p := 0 to High(PROPS) do
      AssertEquals(CLS[c] + '.' + PROPS[p], 'THiddenPropertyEditor', EditorFor(CLS[c], PROPS[p]));
end;

procedure TDesignHiddenTest.TestPickOnlyCombosListOnlyPickOnlyStyles;
const
  CLS: array[0..4] of string = ('TTyAdvancedComboBox', 'TTyCheckComboBox',
    'TTyFilterComboBox', 'TTyOfficeComboBox', 'TTyShellComboBox');
var
  c: Integer;
begin
  for c := 0 to High(CLS) do
    AssertEquals(CLS[c] + '.Style', 'TTyPickOnlyComboStyleEditor', EditorFor(CLS[c], 'Style'));
end;

procedure TDesignHiddenTest.TestTheDrawGridHidesWhatOnlyTheStringGridUses;
begin
  AssertEquals('TTyDrawGrid.HideSelectionWhenInactive', 'THiddenPropertyEditor',
    EditorFor('TTyDrawGrid', 'HideSelectionWhenInactive'));
  AssertEquals('TTyDrawGrid.FadeUnfocusedSelection', 'THiddenPropertyEditor',
    EditorFor('TTyDrawGrid', 'FadeUnfocusedSelection'));
  AssertEquals('TTyDrawGrid.MinEditorWidth', 'THiddenPropertyEditor',
    EditorFor('TTyDrawGrid', 'MinEditorWidth'));
  AssertEquals('offered again on TTyStringGrid', 'TBoolPropertyEditor',
    EditorFor('TTyStringGrid', 'HideSelectionWhenInactive'));
  AssertEquals('', 'TBoolPropertyEditor', EditorFor('TTyStringGrid', 'FadeUnfocusedSelection'));
  AssertEquals('', 'TIntegerPropertyEditor', EditorFor('TTyStringGrid', 'MinEditorWidth'));
end;

{ #192 }
procedure TDesignHiddenTest.TestTheShellViewsHideTheirModels;
const
  ListProps: array[0..5] of string = ('OwnerData', 'ItemCount', 'Items', 'OnGetItemText',
    'OnGetItemImage', 'OnGetItemGroup');
  TreeProps: array[0..3] of string = ('NodeDataSize', 'RootNodeCount', 'Items', 'OnInitChildren');
var
  p: string;
begin
  for p in ListProps do
    AssertEquals('TTyShellListView.' + p, 'THiddenPropertyEditor', EditorFor('TTyShellListView', p));
  for p in TreeProps do
    AssertEquals('TTyShellTreeView.' + p, 'THiddenPropertyEditor', EditorFor('TTyShellTreeView', p));
  AssertEquals('the plain list view keeps its model', '', EditorFor('TTyListView', 'Items'));
end;

{ #163: the filter combo's rows are Filter's and the look-in combo's the file system's. }
procedure TDesignHiddenTest.TestTheGeneratedComboRowsAreHidden;
begin
  AssertEquals('TTyFilterComboBox.Items', 'THiddenPropertyEditor', EditorFor('TTyFilterComboBox', 'Items'));
  AssertEquals('TTyShellComboBox.Items', 'THiddenPropertyEditor', EditorFor('TTyShellComboBox', 'Items'));
  AssertEquals('a plain combo keeps its rows', '', EditorFor('TTyComboBox', 'Items'));
  { #167: and a value list editor's Items is the view's key list, not its rows. }
  AssertEquals('TTyValueListEditor.Items', 'THiddenPropertyEditor', EditorFor('TTyValueListEditor', 'Items'));
end;

procedure TDesignHiddenTest.TestTheTextInputsHideChildSizing;
const
  Inputs: array[0..3] of string = ('TTyEdit', 'TTyMemo', 'TTySpinEdit', 'TTyDateTimePicker');
var
  c: string;
begin
  for c in Inputs do
    AssertEquals(c + '.ChildSizing', 'THiddenPropertyEditor', EditorFor(c, 'ChildSizing'));
  AssertEquals('a container keeps it', '', EditorFor('TTyPanel', 'ChildSizing'));
end;

procedure TDesignHiddenTest.TestAGridsHeaderHidesMainColumn;
var
  g: TTyStringGrid;
begin
  AssertEquals('TTyGridHeader.MainColumn', 'THiddenPropertyEditor',
    EditorFor('TTyGridHeader', 'MainColumn'));
  g := TTyStringGrid.Create(nil);
  try
    AssertTrue('and the grid''s header is one', g.Header is TTyGridHeader);
  finally
    g.Free;
  end;
end;

procedure TDesignHiddenTest.TestSizePriorityIsTheGridsOnly;
begin
  AssertEquals('a list or tree column has no fill to weigh', 'THiddenPropertyEditor',
    EditorFor('TTyColumn', 'SizePriority'));
  AssertEquals('the grid''s column offers it again', 'TIntegerPropertyEditor',
    EditorFor('TTyGridColumn', 'SizePriority'));
end;

{ #816: the colour and font lists fill Items themselves and keep them out of the form file,
  whatever their other properties say -- what the inspector would let one type is gone after the
  next opening. }
procedure TDesignHiddenTest.TestRowsThatAreNotSavedAreNotOffered;

  { the editor the inspector finds: of the class itself, or of the nearest ancestor with one }
  function ItemsEditor(AClass: TClass): string;
  begin
    Result := '';
    while (AClass <> nil) and (Result = '') do
    begin
      Result := EditorFor(AClass.ClassName, 'Items');
      AClass := AClass.ClassParent;
    end;
  end;

  { is a row that was typed into Items still there when the form is opened again? }
  function Kept(AControl: TWinControl): Boolean;
  var
    ms: TMemoryStream;
    back: TWinControl;
  begin
    (GetObjectProp(AControl, 'Items') as TStrings).Add('typed by hand');
    back := TWinControlClass(AControl.ClassType).Create(nil);
    ms := TMemoryStream.Create;
    try
      ms.WriteComponent(AControl);
      ms.Position := 0;
      ms.ReadComponent(back);
      Result := (GetObjectProp(back, 'Items') as TStrings).IndexOf('typed by hand') >= 0;
    finally
      ms.Free;
      back.Free;
    end;
  end;

const
  MADE: array[0..4] of TWinControlClass = (TTyColorBox, TTyColorComboBox, TTyColorListBox,
    TTyFontComboBox, TTyFontListBox);
  OWN: array[0..2] of TWinControlClass = (TTyComboBox, TTyListBox, TTyFontSizeComboBox);
var
  c: TWinControlClass;
  w: TWinControl;
begin
  for c in MADE do
  begin
    w := c.Create(nil);
    try
      AssertFalse(c.ClassName + ' does not keep a row', Kept(w));
      { the palette of a style with colours of the program's own is made as well: OnGetColors }
      if GetPropInfo(c, 'Style') <> nil then
      begin
        if c.InheritsFrom(TTyColorBox) then
          TTyColorBox(w).Style := [cbCustomColor, cbCustomColors]
        else if c.InheritsFrom(TTyColorListBox) then
          TTyColorListBox(w).Style := [cbCustomColor, cbCustomColors];
        AssertFalse(c.ClassName + ' does not with another Style', Kept(w));
      end;
    finally
      w.Free;
    end;
    AssertEquals(c.ClassName + '.Items', 'THiddenPropertyEditor', ItemsEditor(c));
  end;
  for c in OWN do
  begin
    w := c.Create(nil);
    try
      AssertTrue(c.ClassName + ' keeps its rows', Kept(w));
    finally
      w.Free;
    end;
    AssertEquals(c.ClassName + '.Items', '', ItemsEditor(c));
  end;
end;

initialization
  RegisterTest(TDesignHiddenTest);
end.
