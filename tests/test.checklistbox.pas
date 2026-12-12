unit test.checklistbox;
{$mode objfpc}{$H+}
interface
uses Classes, SysUtils, fpcunit, testregistry, tyControls.CheckListBox;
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
  end;
implementation
uses StdCtrls;

type
  TCountedCheckList = class(TTyCheckListBox)
  public
    Invalidations: Integer;
    procedure Invalidate; override;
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

initialization
  RegisterTest(TCheckListBoxTest);
end.
