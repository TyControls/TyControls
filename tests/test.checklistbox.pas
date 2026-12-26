unit test.checklistbox;
{$mode objfpc}{$H+}
interface
uses Classes, SysUtils, Types, TypInfo, Math, fpcunit, testregistry, Forms, Controls, Graphics, LCLType,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Css.Values, tyControls.Controller, tyControls.StyleModel,
  tyControls.BuiltinThemes, tyControls.ListBox, tyControls.CheckListBox, tyControls.CheckComboBox,
  tyControls.AdvancedListBox, tyControls.NavigationView;
type
  TCheckListBoxTest = class(TTestCase)
  private
    FEvents: Integer;
    procedure CountEvent(Sender: TObject);
  published
    procedure TestCheckedState;
    procedure TestCheckedCount;
    procedure TestSortedKeepsChecks;
    procedure TestOutOfRange;
    procedure TestItemsUpdateBatchesChecksAndKeepsSelection;
    procedure TestCheckAllRepaintsOnceAndOnlyForChanges;
    procedure TestRowStatesSurviveTextForm;
    procedure TestRowStatesFollowSortedRows;
    procedure TestDefaultRowsAndObjectsNeedNoStateBlock;
    procedure TestRowStatesBeforeItemsAndShorterList;
    procedure TestInheritedRowStatesCanBeClearedOrReapplied;
    procedure TestInvalidStatesDoNotLeakIntoOtherRows;
    procedure TestTheIdeItemsEditorKeepsRowStates;
    procedure TestAssigningAnotherCheckListCopiesItsStates;
    procedure TestTheEditorsInsertOrDeleteKeepsEachRowsState;
    procedure TestADefaultCheckListStillBringsItsStates;
    procedure TestAtRunTimeAssigningStringsStartsFresh;
    procedure TestAPlainListBoxTakesTheSourcesObjects;
  end;
type
  { #755: a control with three items, 'on', 'off' and 'off', the last two turned off. }
  TDisabledHost = class
  protected
    FCtl: TTyStyleController;
    FControl: TWinControl;
  public
    constructor Create(ACtl: TTyStyleController); virtual;
    destructor Destroy; override;
    procedure Select(ARow: Integer); virtual; abstract;
    procedure Render(ACanvas: TCanvas); virtual; abstract;
    function Row(ARow: Integer): TRect; virtual; abstract;
    function Picture: TBGRABitmap;
  end;
  TDisabledHostClass = class of TDisabledHost;
  TDisabledHostStep = procedure(AHost: TDisabledHost; const AWhere: string) of object;

  { #755: an item that is turned off, in a row that is selected. }
  TDisabledAndSelectedTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FHosts: array of TDisabledHostClass;   // the controls a test goes through: the lists
    FInk, FGround: TColor;       // of the canvas a handler was given for the second row
    FState: TOwnerDrawState;     // and the state
    procedure EachHost(AStep: TDisabledHostStep);
    procedure CanBeRead(AHost: TDisabledHost; const AWhere: string);
    procedure DrawByDefault(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure DrawTheText(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ItsTextCanBeReadInEveryTheme;
    procedure OnlyARowThatIsBothChanges;
    procedure OnAPaleSelectionItLooksAsBefore;
    procedure ARuleOfTheThemeAppliesAsItStands;
    procedure ATranslucentSelectionIsMeasuredOverItsGround;
    procedure ADrawItemHandlerGetsItToo;
    procedure ADropDownRowTheApplicationDrawsIsNotTonedDown;
    procedure ANavigationViewThatIsDisabledDoesTheSame;
  end;

implementation
uses StdCtrls, tyControls.ComboBox;

type
  TCountedCheckList = class(TTyCheckListBox)
  public
    Invalidations: Integer;
    procedure Invalidate; override;
  end;

type
  { A list as the form designer holds it. }
  TDesignCheckList = class(TTyCheckListBox)
  public
    procedure MakeDesigning;
  end;

  TDesignListBox = class(TTyListBox)
  public
    procedure MakeDesigning;
  end;

procedure TDesignCheckList.MakeDesigning;
begin
  SetDesigning(True);
end;

procedure TDesignListBox.MakeDesigning;
begin
  SetDesigning(True);
end;

{ What the IDE's strings editor does on OK: TStringsPropertyEditor.SetPtrValue(Memo.Lines),
  the property's setter through RTTI with a list whose rows carry no objects. }
procedure EditItemsLikeTheIde(AList: TTyCustomListBox; const ALines: array of string);
var
  memo: TStringList;
  s: string;
begin
  memo := TStringList.Create;
  try
    for s in ALines do memo.Add(s);
    SetObjectProp(AList, 'Items', memo);
  finally
    memo.Free;
  end;
end;

procedure TCountedCheckList.Invalidate;
begin
  Inc(Invalidations);
  inherited Invalidate;
end;

procedure TCheckListBoxTest.CountEvent(Sender: TObject);
begin
  Inc(FEvents);
end;

function FormText(AList: TTyCustomCheckListBox): string;
var bin: TMemoryStream; txt: TStringStream;
begin
  bin := TMemoryStream.Create;
  txt := TStringStream.Create('');
  try
    bin.WriteComponent(AList);
    bin.Position := 0;
    ObjectBinaryToText(bin, txt);
    Result := txt.DataString;
  finally
    txt.Free;
    bin.Free;
  end;
end;

procedure ReadFormText(AList: TTyCustomCheckListBox; const AText: string);
var bin: TMemoryStream; txt: TStringStream;
begin
  bin := TMemoryStream.Create;
  txt := TStringStream.Create(AText);
  try
    ObjectTextToBinary(txt, bin);
    bin.Position := 0;
    bin.ReadComponent(AList);
  finally
    txt.Free;
    bin.Free;
  end;
end;

procedure TCheckListBoxTest.TestRowStatesSurviveTextForm;
var src, dst: TTyCheckListBox;
begin
  src := TTyCheckListBox.Create(nil);
  dst := TTyCheckListBox.Create(nil);
  try
    src.Items.Add('Group');
    src.Items.Add('Same');
    src.Items.Add('Same');
    src.Items.Add('Unchanged');
    src.Header[0] := True;
    src.Checked[1] := True;
    src.State[2] := cbGrayed;
    src.ItemEnabled[2] := False;
    src.ItemIndex := 1;
    dst.OnClickCheck := @CountEvent;
    dst.OnChange := @CountEvent;
    ReadFormText(dst, FormText(src));
    AssertTrue('header restored', dst.Header[0]);
    AssertEquals('first duplicate', Ord(cbChecked), Ord(dst.State[1]));
    AssertEquals('second duplicate', Ord(cbGrayed), Ord(dst.State[2]));
    AssertFalse('disabled', dst.ItemEnabled[2]);
    AssertTrue('trailing default', dst.ItemEnabled[3] and not dst.Checked[3]);
    AssertEquals('selected row', 1, dst.ItemIndex);
    AssertEquals('loading is silent', 0, FEvents);
    dst.Toggle(2);
    AssertEquals('still disabled', Ord(cbGrayed), Ord(dst.State[2]));
    AssertEquals('stable on save', FormText(src), FormText(dst));
  finally
    dst.Free;
    src.Free;
  end;
end;

procedure TCheckListBoxTest.TestRowStatesFollowSortedRows;
var src, dst: TTyCheckListBox;
begin
  src := TTyCheckListBox.Create(nil);
  dst := TTyCheckListBox.Create(nil);
  try
    src.Items.Add('Zebra');
    src.Items.Add('Apple');
    src.Items.Add('Mango');
    src.Checked[0] := True;
    src.Header[1] := True;
    src.ItemEnabled[2] := False;
    src.Sorted := True;
    ReadFormText(dst, FormText(src));
    AssertTrue('sorted header', dst.Header[dst.Items.IndexOf('Apple')]);
    AssertTrue('sorted check', dst.Checked[dst.Items.IndexOf('Zebra')]);
    AssertFalse('sorted disabled', dst.ItemEnabled[dst.Items.IndexOf('Mango')]);
  finally
    dst.Free;
    src.Free;
  end;
end;

procedure TCheckListBoxTest.TestDefaultRowsAndObjectsNeedNoStateBlock;
var src, dst: TTyCheckListBox; s: string;
begin
  src := TTyCheckListBox.Create(nil);
  dst := TTyCheckListBox.Create(nil);
  try
    src.Items.AddObject('Plain', Self);
    src.Items.AddObject('ID', TObject(PtrInt(9)));
    s := FormText(src);
    AssertEquals('no metadata for defaults', 0, Pos('ItemStates', s));
    ReadFormText(dst, s);
    AssertEquals('legacy list', 2, dst.Items.Count);
    AssertTrue('legacy defaults', dst.ItemEnabled[0] and not dst.Checked[0]
      and not dst.Header[1] and not dst.Checked[1]);
    AssertTrue('no stored object', dst.Items.Objects[0] = nil);
  finally
    dst.Free;
    src.Free;
  end;
end;

procedure TCheckListBoxTest.TestRowStatesBeforeItemsAndShorterList;
var c: TTyCheckListBox;
begin
  c := TTyCheckListBox.Create(nil);
  try
    ReadFormText(c, 'object Checks: TTyCheckListBox' + LineEnding +
      '  ItemStates = ''816''' + LineEnding +
      '  ItemIndex = 0' + LineEnding +
      '  Items.Strings = (''Title'' ''Choice'')' + LineEnding + 'end');
    AssertEquals('no phantom row', 2, c.Items.Count);
    AssertTrue('header first', c.Header[0]);
    AssertTrue('choice checked', c.Checked[1]);
    AssertEquals('selection skips header', 1, c.ItemIndex);
    c.Items.Add('New');
    AssertTrue('no stale flags', c.ItemEnabled[2] and not c.Checked[2]);
  finally c.Free; end;
end;

procedure TCheckListBoxTest.TestInheritedRowStatesCanBeClearedOrReapplied;
var
  base, child, loaded: TTyCheckListBox;
  delta: TMemoryStream;

  procedure LoadChild;
  begin
    delta.Clear;
    delta.WriteDescendent(child, base);
    ReadFormText(loaded, FormText(base));
    delta.Position := 0;
    delta.ReadComponent(loaded);
  end;

begin
  base := TTyCheckListBox.Create(nil);
  child := TTyCheckListBox.Create(nil);
  loaded := TTyCheckListBox.Create(nil);
  delta := TMemoryStream.Create;
  try
    base.Name := 'Choices';
    base.Items.Add('Title');
    base.Items.Add('Option');
    base.Header[0] := True;
    base.State[1] := cbGrayed;
    base.ItemEnabled[1] := False;
    ReadFormText(child, FormText(base));
    child.Items[1] := 'Renamed';
    LoadChild;
    AssertEquals('replaced captions', 'Renamed', loaded.Items[1]);
    AssertTrue('header restored after replacing Items', loaded.Header[0]);
    AssertFalse('disabled inherited', loaded.ItemEnabled[1]);
    AssertEquals('grayed inherited', Ord(cbGrayed), Ord(loaded.State[1]));

    child.Items[1] := 'Option';
    child.Header[0] := False;
    child.Checked[1] := False;
    child.ItemEnabled[1] := True;
    LoadChild;
    AssertFalse('cleared inherited header', loaded.Header[0]);
    AssertFalse('cleared inherited check', loaded.Checked[1]);
    AssertTrue('cleared inherited disable', loaded.ItemEnabled[1]);
  finally
    delta.Free;
    loaded.Free;
    child.Free;
    base.Free;
  end;
end;

procedure TCheckListBoxTest.TestInvalidStatesDoNotLeakIntoOtherRows;
var c: TTyCheckListBox;
begin
  c := TTyCheckListBox.Create(nil);
  try
    ReadFormText(c, 'object Checks: TTyCheckListBox' + LineEnding +
      '  Items.Strings = (''Header'' ''Unknown'' ''Reserved'' ''OK'')' + LineEnding +
      '  ItemIndex = 0' + LineEnding +
      '  ItemStates = ''d?31''' + LineEnding + 'end');
    AssertTrue('disabled header', c.Header[0] and not c.ItemEnabled[0]);
    AssertEquals('already loaded index skips header', 1, c.ItemIndex);
    c.Header[0] := False;
    AssertFalse('no hidden check under header', c.Checked[0]);
    AssertTrue('invalid digit', c.ItemEnabled[1] and not c.Checked[1]);
    AssertFalse('reserved check value', c.Checked[2]);
    AssertTrue('next row still checked', c.Checked[3]);
  finally c.Free; end;
end;

procedure TCheckListBoxTest.TestItemsUpdateBatchesChecksAndKeepsSelection;
var c: TCountedCheckList; i: Integer;
begin
  c := TCountedCheckList.Create(nil);
  try
    for i := 0 to 499 do c.Items.Add(IntToStr(i));
    c.MultiSelect := True;
    c.ItemIndex := 2;
    c.Selected[0] := True;
    c.Invalidations := 0;
    c.Items.BeginUpdate;
    try
      c.Items.BeginUpdate;
      for i := 0 to 499 do c.Checked[i] := True;
      c.Items.EndUpdate;
      AssertEquals('checks already readable', 500, c.CheckedCount);
      AssertEquals('no repaint at the inner EndUpdate', 0, c.Invalidations);
      c.ItemEnabled[0] := False;
      c.State[1] := cbGrayed;
    finally c.Items.EndUpdate; end;
    AssertEquals('one repaint for all flags', 1, c.Invalidations);
    AssertEquals('focus stays put', 2, c.ItemIndex);
    AssertTrue('selection stays put', c.Selected[0] and c.Selected[2]);
    c.Checked[2] := False;
    AssertEquals('a single change still repaints', 2, c.Invalidations);
  finally c.Free; end;
end;

procedure TCheckListBoxTest.TestCheckAllRepaintsOnceAndOnlyForChanges;
var c: TCountedCheckList;
begin
  c := TCountedCheckList.Create(nil);
  try
    c.Items.Add('a'); c.Items.Add('b'); c.Items.Add('c');
    c.State[0] := cbGrayed;
    c.Invalidations := 0;
    c.CheckAll(cbChecked, False);
    AssertEquals('one repaint', 1, c.Invalidations);
    c.CheckAll(cbChecked, False);
    AssertEquals('nothing changed', 1, c.Invalidations);
    c.Items.BeginUpdate;
    c.CheckAll(cbUnchecked);
    AssertEquals('CheckAll respects the outer batch', 1, c.Invalidations);
    c.Items.EndUpdate;
    AssertEquals('outer batch repaints', 2, c.Invalidations);
  finally c.Free; end;
end;

procedure TCheckListBoxTest.TestCheckedState;
var c: TTyCheckListBox;
begin
  c := TTyCheckListBox.Create(nil);
  try
    c.Items.Add('a'); c.Items.Add('b'); c.Items.Add('c');
    AssertFalse('default unchecked', c.Checked[0]);
    c.Checked[1] := True;
    AssertTrue('now checked', c.Checked[1]);
    c.Checked[1] := False;
    AssertFalse('unchecked again', c.Checked[1]);
  finally c.Free; end;
end;

procedure TCheckListBoxTest.TestCheckedCount;
var c: TTyCheckListBox;
begin
  c := TTyCheckListBox.Create(nil);
  try
    c.Items.Add('a'); c.Items.Add('b'); c.Items.Add('c');
    AssertEquals('none', 0, c.CheckedCount);
    c.Checked[0] := True;
    c.Checked[2] := True;
    AssertEquals('two', 2, c.CheckedCount);
  finally c.Free; end;
end;

procedure TCheckListBoxTest.TestSortedKeepsChecks;
var c: TTyCheckListBox;
begin
  c := TTyCheckListBox.Create(nil);
  try
    c.Items.Add('Zebra'); c.Items.Add('Apple'); c.Items.Add('Mango');
    c.Checked[c.Items.IndexOf('Apple')] := True;   // check state in Objects[]
    c.Sorted := True;                              // reorders the names
    AssertTrue('Apple still checked after sort', c.Checked[c.Items.IndexOf('Apple')]);
    AssertFalse('Zebra still unchecked', c.Checked[c.Items.IndexOf('Zebra')]);
    AssertEquals('still one checked', 1, c.CheckedCount);
  finally c.Free; end;
end;

procedure TCheckListBoxTest.TestOutOfRange;
var c: TTyCheckListBox;
begin
  c := TTyCheckListBox.Create(nil);
  try
    c.Items.Add('a');
    AssertFalse('out of range is False', c.Checked[99]);
    c.Checked[99] := True;   // must be a safe no-op
    AssertEquals('no phantom item', 1, c.Items.Count);
  finally c.Free; end;
end;

{ #541: the row menu's states (check, grey, header, disabled) were dropped by any caption edit
  in the IDE's Items editor, which assigns its memo's plain lines. }
procedure TCheckListBoxTest.TestTheIdeItemsEditorKeepsRowStates;
var c: TDesignCheckList;
begin
  c := TDesignCheckList.Create(nil);
  try
    c.MakeDesigning;
    c.Items.Add('A'); c.Items.Add('B'); c.Items.Add('C'); c.Items.Add('D');
    c.Checked[0] := True;
    c.State[1] := cbGrayed;
    c.ItemEnabled[2] := False;
    c.Header[3] := True;
    EditItemsLikeTheIde(c, ['A renamed', 'B', 'C', 'D', 'E']);
    AssertEquals('the captions are the editor''s', 'A renamed', c.Items[0]);
    AssertEquals(5, c.Items.Count);
    AssertTrue('row 0 stays checked', c.Checked[0]);
    AssertTrue('row 1 stays grey', c.State[1] = cbGrayed);
    AssertFalse('row 2 stays disabled', c.ItemEnabled[2]);
    AssertTrue('row 3 stays a header', c.Header[3]);
    AssertTrue('the new row is a plain one', not c.Checked[4] and c.ItemEnabled[4] and not c.Header[4]);
    EditItemsLikeTheIde(c, ['A', 'B']);
    AssertTrue('the rows that stay keep theirs', c.Checked[0] and (c.State[1] = cbGrayed));
    EditItemsLikeTheIde(c, ['A', 'B', 'C', 'D']);
    AssertTrue('rows that come back are new rows: nothing stale',
      c.ItemEnabled[2] and not c.Header[3] and not c.Checked[2] and not c.Checked[3]);
  finally c.Free; end;
end;

procedure TCheckListBoxTest.TestAssigningAnotherCheckListCopiesItsStates;
var src: TTyCheckListBox; c: TDesignCheckList;
begin
  src := TTyCheckListBox.Create(nil);
  c := TDesignCheckList.Create(nil);
  try
    src.Items.Add('X'); src.Items.Add('Y');
    src.State[1] := cbGrayed;
    c.MakeDesigning;
    c.Items.Add('A'); c.Items.Add('B');
    c.Checked[0] := True;
    c.Items := src.Items;
    AssertFalse('a list with states hands over its own', c.Checked[0]);
    AssertTrue('all of them', c.State[1] = cbGrayed);
  finally c.Free; src.Free; end;
end;

{ A row inserted or deleted in the editor: every other row keeps its own state -- the rows are
  matched by caption first (duplicates in order), by position only where a caption is new. }
procedure TCheckListBoxTest.TestTheEditorsInsertOrDeleteKeepsEachRowsState;
var c: TDesignCheckList;
begin
  c := TDesignCheckList.Create(nil);
  try
    c.MakeDesigning;
    c.Items.Add('A'); c.Items.Add('B'); c.Items.Add('C'); c.Items.Add('B');
    c.Checked[0] := True;
    c.Header[2] := True;
    c.State[3] := cbGrayed;
    EditItemsLikeTheIde(c, ['X', 'A', 'B', 'C', 'B']);
    AssertFalse('the inserted row is plain', c.Checked[0] or c.Header[0]);
    AssertTrue('A keeps its check', c.Checked[1]);
    AssertTrue('the first B stays plain', c.State[2] = cbUnchecked);
    AssertTrue('C stays a header', c.Header[3]);
    AssertTrue('the second B stays grey', c.State[4] = cbGrayed);
    EditItemsLikeTheIde(c, ['A', 'C', 'B', 'B']);
    AssertTrue('deleting X and moving a B: A keeps its check', c.Checked[0]);
    AssertTrue('C keeps its header', c.Header[1]);
    AssertTrue('the B rows pair off in order', (c.State[2] = cbUnchecked) and (c.State[3] = cbGrayed));
  finally c.Free; end;
end;

{ Another check list brings its states even when they are all defaults (no objects at all). }
procedure TCheckListBoxTest.TestADefaultCheckListStillBringsItsStates;
var src: TTyCheckListBox; c: TDesignCheckList;
begin
  src := TTyCheckListBox.Create(nil);
  c := TDesignCheckList.Create(nil);
  try
    src.Items.Add('A'); src.Items.Add('B');
    c.MakeDesigning;
    c.Items.Add('A'); c.Items.Add('B');
    c.Checked[0] := True;
    c.Header[1] := True;
    c.Items := src.Items;
    AssertFalse('the source''s unchecked row', c.Checked[0]);
    AssertFalse('the source''s item row', c.Header[1]);
    src.Header[0] := True;
    c.Items := src.Items;
    AssertTrue('and a header the source has', c.Header[0]);
  finally c.Free; src.Free; end;
end;

procedure TCheckListBoxTest.TestAtRunTimeAssigningStringsStartsFresh;
var c: TTyCheckListBox;
begin
  { At run time Items := a list of strings is a new list, as in LCL's and VCL's TCheckListBox:
    a program that refills the list does not find old rows' checks on new rows. }
  c := TTyCheckListBox.Create(nil);
  try
    c.Items.Add('A'); c.Items.Add('B');
    c.Checked[0] := True;
    EditItemsLikeTheIde(c, ['P', 'Q']);
    AssertFalse('nothing carried over', c.Checked[0]);
  finally c.Free; end;
end;

procedure TCheckListBoxTest.TestAPlainListBoxTakesTheSourcesObjects;
var l: TDesignListBox;
begin
  { A list box's Objects[] are the application's: an assignment takes the source's, nil included. }
  l := TDesignListBox.Create(nil);
  try
    l.MakeDesigning;
    l.Items.AddObject('A', TObject(PtrInt(5)));
    EditItemsLikeTheIde(l, ['A']);
    AssertTrue('the source''s nil', l.Items.Objects[0] = nil);
  finally l.Free; end;
end;

{ ---- #755: an item that is off, selected ---- }

const
  { large enough that a stem of a letter has pixels in the full colour of the text }
  cTextPPI = 192;

type
  TListAccess = class(TTyCustomListBox);
  TNavigationAccess = class(TTyNavigationView);

  TDisabledListHost = class(TDisabledHost)
  protected
    function NewList: TTyCustomListBox; virtual;
  public
    constructor Create(ACtl: TTyStyleController); override;
    procedure Select(ARow: Integer); override;
    procedure Render(ACanvas: TCanvas); override;
    function Row(ARow: Integer): TRect; override;
  end;

  TDisabledDropHost = class(TDisabledListHost)
  private
    FCombo: TTyCheckComboBox;
  protected
    function NewList: TTyCustomListBox; override;
  public
    destructor Destroy; override;
    procedure Render(ACanvas: TCanvas); override;
  end;

  TDisabledAdvancedHost = class(TDisabledListHost)
  protected
    function NewList: TTyCustomListBox; override;
  end;

  TDisabledNavigationHost = class(TDisabledHost)
  public
    constructor Create(ACtl: TTyStyleController); override;
    procedure Select(ARow: Integer); override;
    procedure Render(ACanvas: TCanvas); override;
    function Row(ARow: Integer): TRect; override;
  end;

const
  cItemText = 'MHM';

constructor TDisabledHost.Create(ACtl: TTyStyleController);
begin
  inherited Create;
  FCtl := ACtl;
end;

destructor TDisabledHost.Destroy;
begin
  FControl.Free;
  inherited Destroy;
end;

function TDisabledHost.Picture: TBGRABitmap;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(FControl.Width, FControl.Height);
    bmp.Canvas.Brush.Color := TyColorToLCL(FCtl.Model.ResolveStyle('TyForm', '', []).Background.Color);
    bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
    Render(bmp.Canvas);
    Result := TBGRABitmap.Create(bmp);
  finally
    bmp.Free;
  end;
end;

constructor TDisabledListHost.Create(ACtl: TTyStyleController);
begin
  inherited Create(ACtl);
  FControl := NewList;
  FControl.Font.PixelsPerInch := cTextPPI;
  FControl.SetBounds(0, 0, 400, 300);
  with TListAccess(FControl) do
  begin
    Controller := ACtl;
    ItemHeight := 40;
  end;
end;

function TDisabledListHost.NewList: TTyCustomListBox;
var
  i: Integer;
begin
  Result := TTyCheckListBox.Create(nil);
  for i := 0 to 2 do Result.Items.Add(cItemText);
  TTyCheckListBox(Result).ItemEnabled[1] := False;
  TTyCheckListBox(Result).ItemEnabled[2] := False;
end;

procedure TDisabledListHost.Select(ARow: Integer);
begin
  TListAccess(FControl).ItemIndex := ARow;
end;

procedure TDisabledListHost.Render(ACanvas: TCanvas);
begin
  TListAccess(FControl).RenderTo(ACanvas, Rect(0, 0, FControl.Width, FControl.Height), cTextPPI);
end;

function TDisabledListHost.Row(ARow: Integer): TRect;
begin
  Result := TListAccess(FControl).ItemContentRect(ARow);
end;

function TDisabledDropHost.NewList: TTyCustomListBox;
var
  i: Integer;
begin
  FCombo := TTyCheckComboBox.Create(nil);
  FCombo.Controller := FCtl;
  for i := 0 to 2 do FCombo.AddItem(cItemText, cbUnchecked, i = 0);
  Result := TTyCheckComboPopupList.Create(FCombo);
  for i := 0 to 2 do Result.Items.Add(cItemText);
end;

{ With the pass that asks the handler, which a list outside its popup does not run by itself. }
procedure TDisabledDropHost.Render(ACanvas: TCanvas);
begin
  TTyCheckComboPopupList(FControl).RenderWithOwnerDraw(ACanvas,
    Rect(0, 0, FControl.Width, FControl.Height), cTextPPI);
end;

destructor TDisabledDropHost.Destroy;
begin
  FreeAndNil(FControl);
  FCombo.Free;
  inherited Destroy;
end;

function TDisabledAdvancedHost.NewList: TTyCustomListBox;
var
  i: Integer;
begin
  Result := TTyAdvancedListBox.Create(nil);
  for i := 0 to 2 do TTyAdvancedListBox(Result).AddItem(cItemText, '', -1);
  TTyAdvancedListBox(Result).ItemEnabled[1] := False;
  TTyAdvancedListBox(Result).ItemEnabled[2] := False;
end;

constructor TDisabledNavigationHost.Create(ACtl: TTyStyleController);
var
  i: Integer;
  v: TTyNavigationView;
begin
  inherited Create(ACtl);
  v := TTyNavigationView.Create(nil);
  FControl := v;
  v.Controller := ACtl;
  v.Font.PixelsPerInch := cTextPPI;
  v.SetBounds(0, 0, 400, 400);
  v.SelectionStyle := nvssFill;
  for i := 0 to 2 do v.Items.Add.Caption := cItemText;
end;

{ An item that is off cannot be selected here: it is the whole view that is off. }
procedure TDisabledNavigationHost.Select(ARow: Integer);
begin
  with TTyNavigationView(FControl) do
  begin
    ItemIndex := ARow;
    Enabled := ARow <= 0;
  end;
end;

procedure TDisabledNavigationHost.Render(ACanvas: TCanvas);
begin
  TNavigationAccess(FControl).RenderTo(ACanvas, Rect(0, 0, FControl.Width, FControl.Height), cTextPPI);
end;

function TDisabledNavigationHost.Row(ARow: Integer): TRect;
begin
  Result := TTyNavigationView(FControl).ItemRect(ARow);
end;

function ColourOf(const P: TBGRAPixel): TTyColor;
begin
  Result := TyRGB(P.red, P.green, P.blue);
end;

{ What a row is filled with: near its trailing end, where there is no text. }
function RowFill(ABmp: TBGRABitmap; const ARow: TRect): TTyColor;
begin
  Result := ColourOf(ABmp.GetPixel(ARow.Right - 40, (ARow.Top + ARow.Bottom) div 2));
end;

{ How much its text stands out from that: the pixel that does so most, with no check box in the
  way -- the text is what comes after the first third. }
function TextOnRow(ABmp: TBGRABitmap; const ARow: TRect; AFrom: Integer): Double;
var
  x, y: Integer;
  fill: TTyColor;
begin
  Result := 1;
  fill := RowFill(ABmp, ARow);
  for y := ARow.Top + 8 to ARow.Bottom - 9 do
    for x := AFrom to ARow.Right - 40 do
      Result := Max(Result, TyContrast(ColourOf(ABmp.GetPixel(x, y)), fill));
end;

{ Where the text of a row begins, past a check box. }
function TextStart(AHost: TDisabledHost; const ARow: TRect): Integer;
begin
  Result := ARow.Left + 16;
  if AHost.FControl is TTyCustomCheckListBox then
    Result := TyCheckBoxSlotRect(ARow, 8, False, 32).Right + 4;
end;

function FixedAccent: string;
begin
  Result := '#0067C0';
end;

procedure TDisabledAndSelectedTest.SetUp;
begin
  TyRegisterBuiltinThemes;
  FCtl := TTyStyleController.Create(nil);
  FHosts := [TDisabledListHost, TDisabledDropHost, TDisabledAdvancedHost];
end;

procedure TDisabledAndSelectedTest.TearDown;
begin
  FreeAndNil(FCtl);
end;

procedure TDisabledAndSelectedTest.EachHost(AStep: TDisabledHostStep);
var
  k: Integer;
  host: TDisabledHost;
  theme, mode: string;
  saved: TTySystemAccentHook;
begin
  saved := TySystemAccentHook;
  TySystemAccentHook := @FixedAccent;
  try
    for k := 0 to High(FHosts) do
    begin
      host := FHosts[k].Create(FCtl);
      try
        for theme in TyBuiltinThemeNames do
          for mode in TStringArray.Create('light', 'dark') do
          begin
            FCtl.ThemeName := theme;
            FCtl.Mode := mode;
            AStep(host, theme + ' ' + mode + ', ' + host.ClassName);
          end;
      finally
        host.Free;
      end;
    end;
  finally
    TySystemAccentHook := saved;
  end;
end;

{ 3:1, and the row is plainly not that of an item that is on: it is toned down -- its fill is
  another colour, and still a highlight -- or, in antdesign, where the theme's own grey can be read,
  the text is weaker. }
procedure TDisabledAndSelectedTest.CanBeRead(AHost: TDisabledHost; const AWhere: string);
var
  onImg, offImg: TBGRABitmap;
  c, on_: Double;
  fillOn, fillOff, rest: TTyColor;
begin
  AHost.Select(0);
  onImg := AHost.Picture;
  AHost.Select(1);
  offImg := AHost.Picture;
  try
    fillOn := RowFill(onImg, AHost.Row(0));
    fillOff := RowFill(offImg, AHost.Row(1));
    rest := RowFill(offImg, AHost.Row(2));
    c := TextOnRow(offImg, AHost.Row(1), TextStart(AHost, AHost.Row(1)));
    AssertTrue(Format('%s: the text on the selected row, %.2f:1', [AWhere, c]), c >= 3);
    on_ := TextOnRow(onImg, AHost.Row(0), TextStart(AHost, AHost.Row(0)));
    AssertTrue(Format('%s: against an item that is on: the row %.2f:1, the text %.2f of %.2f:1',
      [AWhere, TyContrast(fillOn, fillOff), c, on_]),
      (TyContrast(fillOn, fillOff) >= 1.6) or (c < on_ * 0.9));
    AssertTrue(Format('%s: the row is not that of an item that is not selected, %s and %s', [AWhere,
      IntToHex(fillOff and $FFFFFF, 6), IntToHex(rest and $FFFFFF, 6)]),
      Abs(TyRedOf(rest) - TyRedOf(fillOff)) + Abs(TyGreenOf(rest) - TyGreenOf(fillOff))
      + Abs(TyBlueOf(rest) - TyBlueOf(fillOff)) >= 24);
  finally
    onImg.Free;
    offImg.Free;
  end;
end;

procedure TDisabledAndSelectedTest.ItsTextCanBeReadInEveryTheme;
begin
  EachHost(@CanBeRead);
end;

const
  cLoud = 'TyListItemOnSelection:disabled, '
    + 'TyNavigationViewItemOnSelection:disabled { background: #FF00FF; color: #00FF00; }';

{ A selected item that is on, and one that is off and not selected, keep their look. }
procedure TDisabledAndSelectedTest.OnlyARowThatIsBothChanges;
var
  k, row: Integer;
  host: TDisabledHost;
  before, after: TBGRABitmap;

  function Differ(const ARow: TRect): Integer;
  var
    x, y: Integer;
  begin
    Result := 0;
    for y := ARow.Top to ARow.Bottom - 1 do
      for x := ARow.Left to ARow.Right - 1 do
        if before.GetPixel(x, y) <> after.GetPixel(x, y) then Inc(Result);
  end;

begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  for k := 0 to High(FHosts) do
  begin
    host := FHosts[k].Create(FCtl);
    try
      for row := 0 to 1 do
      begin
        FCtl.StyleOverride := '';
        host.Select(row);
        before := host.Picture;
        FCtl.StyleOverride := cLoud;
        after := host.Picture;
        try
          if row = 0 then
            AssertEquals(host.ClassName + ': selected and on', 0, Differ(host.Row(0)))
          else
            AssertTrue(host.ClassName + ': selected and off', Differ(host.Row(1)) > 1000);
          AssertEquals(host.ClassName + ': off and not selected', 0, Differ(host.Row(2)));
        finally
          before.Free;
          after.Free;
        end;
      end;
    finally
      host.Free;
    end;
  end;
end;

const
  cGrey = 'TyListItem:disabled, TyNavigationViewItem:disabled { color: #5B6B82; } ';
  cPale = cGrey + 'TyListItem:active, '
    + 'TyNavigationViewItem.fill:selected { background: #DBEAFE; color: #1E3A8A; } ';

{ A theme with a pale selection, where its grey of a disabled item can be read: it is left alone. }
procedure TDisabledAndSelectedTest.OnAPaleSelectionItLooksAsBefore;
var
  k: Integer;
  host: TDisabledHost;
  img: TBGRABitmap;
  p, want: TTyColor;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  FCtl.StyleOverride := cPale;
  want := TyRGB($DB, $EA, $FE);
  for k := 0 to High(FHosts) do
  begin
    host := FHosts[k].Create(FCtl);
    try
      host.Select(1);
      img := host.Picture;
      try
        p := RowFill(img, host.Row(1));
        AssertEquals(host.ClassName + ': the fill of the theme', IntToHex(want, 8), IntToHex(p, 8));
      finally
        img.Free;
      end;
    finally
      host.Free;
    end;
  end;
end;

procedure TDisabledAndSelectedTest.ARuleOfTheThemeAppliesAsItStands;
var
  k: Integer;
  host: TDisabledHost;
  img: TBGRABitmap;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  { on a selection where the base layer's rule would not be needed, and with less contrast }
  FCtl.StyleOverride := cPale + 'TyListItemOnSelection:disabled, '
    + 'TyNavigationViewItemOnSelection:disabled { background: #FFF0F0; color: #FFC0C0; }';
  for k := 0 to High(FHosts) do
  begin
    host := FHosts[k].Create(FCtl);
    try
      host.Select(1);
      img := host.Picture;
      try
        AssertEquals(host.ClassName, IntToHex(TyRGB($FF, $F0, $F0), 8),
          IntToHex(RowFill(img, host.Row(1)), 8));
      finally
        img.Free;
      end;
    finally
      host.Free;
    end;
  end;
end;

{ A wash of the accent: at 0.92 the grey cannot be read on it, at 0.10 it can. }
procedure TDisabledAndSelectedTest.ATranslucentSelectionIsMeasuredOverItsGround;
const
  cWash: array[Boolean] of string = ('0.10', '0.92');
var
  k: Integer;
  host: TDisabledHost;
  img: TBGRABitmap;
  strong: Boolean;
  toned: Boolean;
  c: Double;
begin
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  for k := 0 to High(FHosts) do
  begin
    host := FHosts[k].Create(FCtl);
    try
      host.Select(1);
      for strong := False to True do
      begin
        FCtl.StyleOverride := Format(cGrey + 'TyListItem:active { background: alpha(#3B82F6, %s); color: #1E3A8A; }',
          [cWash[strong]]);
        img := host.Picture;
        try
          toned := RowFill(img, host.Row(1)) = TyMix(TyRGB(255, 255, 255), TyRGB($3B, $82, $F6), 25);
          AssertEquals(Format('%s, %s: toned down', [host.ClassName, cWash[strong]]), strong, toned);
          c := TextOnRow(img, host.Row(1), TextStart(host, host.Row(1)));
          AssertTrue(Format('%s, %s: the text, %.2f:1', [host.ClassName, cWash[strong], c]), c >= 3);
        finally
          img.Free;
        end;
      end;
    finally
      host.Free;
    end;
  end;
end;

procedure TDisabledAndSelectedTest.DrawByDefault(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  if Index = 1 then
  begin
    FInk := ACanvas.Font.Color;
    FGround := ACanvas.Brush.Color;
  end;
  TTyCheckListBox(Sender).DefaultDrawItem(ACanvas, Index, ARect, AState - [odBackgroundPainted]);
end;

{ The box hands its canvas over dressed as the row, and its own drawing is there for a handler to
  call: both in the colours the box uses itself. }
procedure TDisabledAndSelectedTest.ADrawItemHandlerGetsItToo;
var
  host: TDisabledHost;
  own, drawn: TBGRABitmap;
  l: TTyCheckListBox;
  c: Double;
begin
  FCtl.ThemeName := 'classic';
  FCtl.Mode := 'light';
  host := TDisabledListHost.Create(FCtl);
  try
    l := TTyCheckListBox(host.FControl);
    host.Select(1);
    own := host.Picture;
    l.Style := tyControls.ListBox.lbOwnerDrawFixed;
    l.OnDrawItem := @DrawByDefault;
    drawn := host.Picture;
    try
      AssertEquals('the ground', IntToHex(RowFill(own, host.Row(1)), 8),
        IntToHex(RowFill(drawn, host.Row(1)), 8));
      AssertEquals('as the canvas has it', TyColorToLCL(RowFill(own, host.Row(1))), FGround);
      c := TyContrast(TyRGB(Red(FInk), Green(FInk), Blue(FInk)), RowFill(own, host.Row(1)));
      AssertTrue(Format('the ink of the canvas, %.2f:1', [c]), c >= 3);
      c := TextOnRow(drawn, host.Row(1), TextStart(host, host.Row(1)));
      AssertTrue(Format('the text the box draws for the handler, %.2f:1', [c]), c >= 3);
    finally
      own.Free;
      drawn.Free;
    end;
  finally
    host.Free;
  end;
end;

{ As the example in docs/controls/combobox.md does: the ink of a selected row for a row it is told
  is selected. }
procedure TDisabledAndSelectedTest.DrawTheText(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  if Index = 1 then FState := AState;
  if odSelected in AState then ACanvas.Font.Color := clWhite else ACanvas.Font.Color := clBlack;
  ACanvas.TextOut(ARect.Left + 40, ARect.Top + 8, cItemText);
end;

{ The handler of a combo is not told that a row is off, so it draws the row as one that is on, and
  gets the ground of one. An owner-draw Style with no handler draws nothing: the row is the box's. }
procedure TDisabledAndSelectedTest.ADropDownRowTheApplicationDrawsIsNotTonedDown;
var
  theme: string;
  host: TDisabledDropHost;
  combo: TTyCheckComboBox;
  own, alone, off, on_: TBGRABitmap;
  state: TOwnerDrawState;
begin
  FCtl.Mode := 'light';
  for theme in TStringArray.Create('default', 'classic') do
  begin
    FCtl.ThemeName := theme;
    host := TDisabledDropHost.Create(FCtl);
    try
      combo := host.FCombo;
      host.Select(1);
      own := host.Picture;
      combo.Style := tyControls.ComboBox.csOwnerDrawFixed;
      alone := host.Picture;
      combo.OnDrawItem := @DrawTheText;
      off := host.Picture;
      state := FState;
      combo.ItemEnabled[1] := True;
      on_ := host.Picture;
      try
        AssertTrue(theme + ': setup: the handler is told that the row is selected',
          odSelected in state);
        AssertFalse(theme + ': setup: and nothing of its being off', odDisabled in state);
        AssertTrue(theme + ': no handler: the look of the box', alone.Equals(own));
        AssertEquals(theme + ': the fill', IntToHex(RowFill(on_, host.Row(1)), 8),
          IntToHex(RowFill(off, host.Row(1)), 8));
        AssertTrue(theme + ': the row', off.Equals(on_));
      finally
        on_.Free;
        off.Free;
        alone.Free;
        own.Free;
      end;
    finally
      host.Free;
    end;
  end;
end;

{ The fill style of a navigation view, with a rule of its own in the base layer: by itself, for a
  test that goes through the lists as well stops at the first that fails. (A translucent selection
  is left out: the view has no ground of its own to measure it over.) }
procedure TDisabledAndSelectedTest.ANavigationViewThatIsDisabledDoesTheSame;
begin
  FHosts := [TDisabledNavigationHost];
  ItsTextCanBeReadInEveryTheme;
  OnlyARowThatIsBothChanges;
  OnAPaleSelectionItLooksAsBefore;
  ARuleOfTheThemeAppliesAsItStands;
end;

initialization
  RegisterTest(TCheckListBoxTest);
  RegisterTest(TDisabledAndSelectedTest);
end.
