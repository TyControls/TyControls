unit test.db.edits;
{$mode objfpc}{$H+}

{ The data-aware text controls (issue #34, plan Task 3): TTyDBEdit, TTyDBMaskEdit, TTyDBMemo and
  TTyDBText.

  TDBControlTestBase runs the criteria every data-aware control owes (plan C1-C8, and C9 of #761:
  a change goes to the record it was made on, or nowhere) against
  whatever control a subclass builds: the subclass says which field it binds, what the control
  shows for each fixture row, how a USER changes it and how the user finishes. Every subclass
  registered runs the whole set, so a control cannot pass by having been left out of one. The
  numeric suite (test.db.numeric) derives from the same base.

  Every change is made the way a user makes it -- focus arriving (DoEnter), keys (KeyDown /
  UTF8KeyPress), Enter, focus leaving (DoExit), EditingDone -- never by writing the control's
  Text: a write from code is exactly what a control must NOT mistake for the user, so it cannot
  stand in for one. The control-specific tests follow the base. }

interface

uses
  Classes, SysUtils, FileUtil, Controls, Forms, LCLType, LMessages, DB, DBCtrls, BufDataset,
  memds, dbf, fpjson, fpjsondataset, TypInfo,
  fpcunit, testregistry,
  dbfixtures, tyControls.DB.Common, tyControls.DB.Edits;

type
  { Protected input methods, reached the way the widgetset reaches them. }
  TInputAccess = class(TWinControl);

  { The clipboard a paste reads, without the system's. }
  TProbeDBEdit = class(TTyDBEdit)
  protected
    function ReadClipboardText: string; override;
  public
    Clip: string;
  end;

  TProbeDBMaskEdit = class(TTyDBMaskEdit)
  protected
    function ReadClipboardText: string; override;
  public
    Clip: string;
  end;

  TProbeDBMemo = class(TTyDBMemo)
  protected
    function ReadClipboardText: string; override;
  public
    Clip: string;
  end;

  { How code saves what the user is changing: as ever; a button that does not take the focus
    disables the controls first, may write a field of its own, and ends the edit, or the focus
    leaves. In a dialog that is made for one record already in edit; and there with the controls
    disabled all the while. Its Apply posts the record and edits it again; or something has
    cleared the field, and the control was not told. }
  TSaveWay = (swPlain, swButton, swButtonWrites, swFocusLeaves,
    swDialog, swDialogDark, swDialogWrites, swDialogApply, swDialogCleared);

  TDBControlTestBase = class(TTestCase)
  protected
    FForm: TForm;
    FFix: TDbFixture;
    FCtl: TControl;
    procedure SetUp; override;
    procedure TearDown; override;
    { --- what a subclass says about its control --- }
    function NewControl: TControl; virtual; abstract;
    function FieldName: string; virtual; abstract;
    { What the control shows now, and what it should show for fixture row 1, 2 or 3 (3: every
      field NULL) while it does not have focus. }
    function Shown: string; virtual; abstract;
    function ExpectedShown(ARow: Integer): string; virtual; abstract;
    { The same while it has focus (an edit shows Field.Text then). Default: ExpectedShown. }
    function ExpectedFocused(ARow: Integer): string; virtual;
    { A second field of row 1 and what the control shows for it (C7: a new DataField). }
    function OtherFieldName: string; virtual; abstract;
    function OtherShown: string; virtual; abstract;
    { False for a control the user cannot change (TTyDBText): C3-C6 do not apply. }
    function Editable: Boolean; virtual;
    { What the control shows with no field at all. Default: what it shows for NULL (row 3) --
      not so for a check box, which shows NULL grayed and no field unchecked, as LCL's does. }
    function ExpectedUnbound: string; virtual;
    { False for a choice, which writes its value into the record the moment it is made: there
      Escape has nothing to take back, and C5 checks that it takes nothing. }
    function EscapeRestores: Boolean; virtual;
    { The user, on row 1: focus the control and change its value by keys or clicks. }
    procedure UserEdit; virtual; abstract;
    { A change no key gate sees -- a paste. Default: none. }
    procedure UserEditUnguarded; virtual;
    { The user finishing: Enter, EditingDone or leaving the control. }
    procedure Commit; virtual; abstract;
    { The field holds what UserEdit typed, compared as its type (AsFloat, AsInteger...). }
    procedure AssertFieldHoldsEdit; virtual; abstract;
    { --- helpers --- }
    procedure Bind(const AField: string);
    procedure SetControlReadOnly(AValue: Boolean);
    function ControlDataSource: TObject;
    procedure GoRow(ARow: Integer);
    function Link: TFieldDataLink;
    function BoundField: TField;
    procedure Key(AKey: Word; AShift: TShiftState = []);
    { The key down and up again: a check box or a switch acts on the key-up (#151). }
    procedure Press(AKey: Word);
    procedure TypeText(const S: string);
    procedure EnterControl;
    procedure LeaveControl;
    procedure AssertBrowsing(const AWhen: string);
    procedure AssertRefused(const AWhen, AFieldBefore: string);
    { A form and tables of its own, for one more round. }
    procedure StartAnew;
    { What the field holds in the records that are not ARow, and how many there are. }
    function OtherRecords(ARow: Integer): string;
    { What the record holds, row 1 or a new one, once the user has changed the control and code
      has saved it. }
    function SavedValue(ANew: Boolean; AWay: TSaveWay): string;
    { OnStateChange of the data source: the focus goes when a new record is there. }
    procedure LeaveForANewRecord(Sender: TObject);
  published
    procedure TestC1ShowsTheRowItIsOn;
    procedure TestC2LoadingNeverEdits;
    procedure TestC3UserEditEditsAndMarksModified;
    procedure TestC4CommitWritesTheValue;
    procedure TestC5EscapeBringsTheFieldBack;
    procedure TestC6ReadOnlyControlRefusesTheEdit;
    procedure TestC6ReadOnlyFieldRefusesTheEdit;
    procedure TestC6NoAutoEditRefusesTheEdit;
    procedure TestC7FreedDataSourceLeavesNoDanglingLink;
    procedure TestC7DataSourceRemovedFromItsOwnerUnbinds;
    procedure TestC7NewDataFieldIsLoaded;
    procedure TestC8GetDataLinkAnswersTheLink;
    procedure TestC9AChangeGoesToNoOtherRecord;
    procedure TestC9AChangeBegunAfterTheMove;
    procedure TestC9AChangeWhileTheControlsAreEnabled;
    procedure TestC9CodeThatSavesKeepsTheChange;
  end;

  TDBEditTest = class(TDBControlTestBase)
  protected
    function NewControl: TControl; override;
    function FieldName: string; override;
    function Shown: string; override;
    function ExpectedShown(ARow: Integer): string; override;
    function OtherFieldName: string; override;
    function OtherShown: string; override;
    procedure UserEdit; override;
    procedure UserEditUnguarded; override;
    procedure Commit; override;
    procedure AssertFieldHoldsEdit; override;
    function Ed: TProbeDBEdit;
  published
    procedure TestFocusShowsFieldTextAndBlurShowsDisplayText;
    procedure TestStringFieldSetsMaxLength;
    procedure TestAuthorsMaxLengthIsKept;
    procedure TestMaxLengthSetInCodeIsKeptOnTheNextRecord;
    procedure TestPasteIntoAnAutoIncrementFieldIsUndone;
    procedure TestFieldAlignmentIsCopied;
    procedure TestTypingEditsBeforeTheKeyLands;
    procedure TestCharacterTheFieldRefusesNeverLands;
    procedure TestBackspaceRefusedWhenNotEditable;
    procedure TestPasteRefusedWhenFieldIsReadOnly;
    procedure TestEmptyTextWritesNullToANumberField;
    procedure TestOldValuePutBackAfterAWriteIsWritten;
    procedure TestTheLocaleChangesWhileOneTypes;
  end;

  TDBMaskEditTest = class(TDBControlTestBase)
  protected
    function NewControl: TControl; override;
    function FieldName: string; override;
    function Shown: string; override;
    function ExpectedShown(ARow: Integer): string; override;
    function OtherFieldName: string; override;
    function OtherShown: string; override;
    procedure UserEdit; override;
    procedure UserEditUnguarded; override;
    procedure Commit; override;
    procedure AssertFieldHoldsEdit; override;
    function Ed: TProbeDBMaskEdit;
    procedure PutKind(const AValue: string);
  published
    procedure TestFieldEditMaskIsApplied;
    procedure TestMaskedEditWritesTheMaskedValue;
    procedure TestHashMaskIsApplied;
    procedure TestUnparsableMaskIsNotAppliedAndDoesNotRaise;
    procedure TestCustomEditMaskKeepsTheControlsMask;
    procedure TestChangingTheMaskKeepsShowingTheField;
    procedure TestMaxLengthSetInCodeIsKeptOnTheNextRecord;
    procedure TestOldValuePutBackAfterAWriteIsWritten;
  end;

  TDBMemoTest = class(TDBControlTestBase)
  protected
    function NewControl: TControl; override;
    function FieldName: string; override;
    function Shown: string; override;
    function ExpectedShown(ARow: Integer): string; override;
    function OtherFieldName: string; override;
    function OtherShown: string; override;
    procedure UserEdit; override;
    procedure UserEditUnguarded; override;
    procedure Commit; override;
    procedure AssertFieldHoldsEdit; override;
    function Memo: TProbeDBMemo;
  published
    procedure TestAutoDisplayOffShowsTheLabelUntilEnter;
    procedure TestNothingIsTypedIntoTheUnloadedLabel;
    procedure TestLinesAddIsAnEditAsTextIs;
    procedure TestNonBlobFieldShowsDisplayTextUnfocused;
    procedure TestEnterAndTabAreDroppedWhenNotEditable;
    procedure TestOldValuePutBackAfterAWriteIsWritten;
  end;

  TDBTextTest = class(TDBControlTestBase)
  protected
    function NewControl: TControl; override;
    function FieldName: string; override;
    function Shown: string; override;
    function ExpectedShown(ARow: Integer): string; override;
    function OtherFieldName: string; override;
    function OtherShown: string; override;
    function Editable: Boolean; override;
    procedure UserEdit; override;
    procedure Commit; override;
    procedure AssertFieldHoldsEdit; override;
    function Lbl: TTyDBText;
  published
    procedure TestUnboundIsEmptyAtRunTime;
    procedure TestUnboundShowsItsNameInTheDesigner;
    procedure TestShowsDisplayText;
  end;

  { Which dataset the edit is on: the bookmarks of the second are places in the table, and it
    makes its fields anew each time it opens. }
  TTextTable = (ttBuf, ttMem, ttDbf);

  { #761: a text goes to the record it was typed for, or nowhere. The criterion C9 above asks that
    of every control; this is the rest of it, with a TTyDBEdit. }
  TDBTypedTextTest = class(TTestCase)
  private
    FForm: TForm;
    FEdit, FOther: TTyDBEdit;    // on Name and on More
    FData: TDataSet;
    FSrc: TDataSource;
    FDir: string;                // where the table of a TDbf is
    FNumber: Integer;            // the last one NumberIt gave
    FNoNames: Boolean;
    FNewName: string;            // what OnNewRecord puts there
    FRefuse: string;
    FKey: Word;
    FLeaving: TTyDBEdit;         // what LeaveIt takes the focus from
    { Five records, on the third: 1..5, 'n1'.., 'm1'... }
    procedure Show(ATable: TTextTable);
    { The form and the two edits, on FData. }
    procedure ShowEdits;
    procedure Drop;
    { Somebody else adds a record to the table of the TDbf. }
    procedure Colleague;
    procedure LeaveIt(Sender: TObject);
    procedure TypeIn(AEdit: TTyDBEdit; const AText: string);
    procedure Enter(AEdit: TTyDBEdit);
    procedure Leave(AEdit: TTyDBEdit);
    function Names: string;
    procedure NumberIt(DataSet: TDataSet);
    procedure RefuseIt(Sender: TField);
    procedure SetInCapitals(Sender: TField; const AText: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    { nowhere else }
    procedure TestTheStepsOfTheReport;
    procedure TestTheRecordIsNotInEditAnyMore;
    procedure TestATableThatWasFilledAgain;
    procedure TestAnotherRecordInItsPlace;
    procedure TestANewRecordIsNotAnother;
    procedure TestItsFieldsAreFreedMeanwhile;
    procedure TestItsFieldIsAnotherOne;
    procedure TestABlockRead;
    procedure TestTypingOnAfterTheMove;
    procedure TestAnotherControlIsToldFirst;
    procedure TestSaveAndNew;
    procedure TestItsRecordIsGoneAndNobodyTold;
    procedure TestNothingIsComparedMeanwhile;
    procedure TestTheDatasetGoesWhileOneTypes;
    { and not lost }
    procedure TestAButtonThatSaves;
    procedure TestAButtonThatEmptiesAField;
    procedure TestANewRecordThatWasPosted;
    procedure TestSomebodyElseAddsARecord;
    procedure TestMoreRecordsAreRead;
    procedure TestABookmarkWrittenAnotherWay;
    procedure TestATextBegunInANewRecord;
    procedure TestATextForTheRecordThatIsShown;
    procedure TestTwoTextsWithAPostBetween;
    procedure TestTheFieldRefusesIt;
    procedure TestTheFieldHasItsOwnSay;
    procedure TestTwoEditsOnOneField;
    procedure TestNothingElseCountsAsAMove;
    procedure TestAFieldThatCannotBeRead;
    procedure TestALinkWithoutADataset;
    { and at no cost }
    procedure TestBookmarksAreTakenForAnEditOnly;
  end;

  TComponentAccess = class(TComponent);

{ The form test controls sit on needs the widgetset once (as test.corehooks does). }
procedure NeedDBWidgetSet;
{ A table of its own, open, on its one row: ID an auto-increment counter (ftAutoInc, which
  FCL's CanModify lets through) and Name a string. The caller frees it. }
function NewCounterTable: TBufDataset;

implementation

var
  WidgetSetReady: Boolean = False;

procedure NeedDBWidgetSet;
begin
  if WidgetSetReady then Exit;
  Forms.Application.Initialize;
  WidgetSetReady := True;
end;

function NewCounterTable: TBufDataset;
var
  f: TField;
begin
  Result := TBufDataset.Create(nil);
  f := TAutoIncField.Create(Result);
  f.FieldName := 'ID';
  f.DataSet := Result;
  f := TStringField.Create(Result);
  f.FieldName := 'Name';
  f.Size := 20;
  f.DataSet := Result;
  Result.CreateDataset;
  Result.Append;
  Result.FieldByName('Name').AsString := 'first';
  Result.Post;
  Result.First;
end;

function TProbeDBEdit.ReadClipboardText: string;
begin
  Result := Clip;
end;

function TProbeDBMaskEdit.ReadClipboardText: string;
begin
  Result := Clip;
end;

function TProbeDBMemo.ReadClipboardText: string;
begin
  Result := Clip;
end;

{ ============================================================== TDBControlTestBase ======== }

procedure TDBControlTestBase.SetUp;
begin
  NeedDBWidgetSet;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 400, 300);
  FFix := NewDbFixture(nil);
  FCtl := NewControl;
  FCtl.Parent := FForm;
  FCtl.SetBounds(8, 8, 200, 60);
end;

procedure TDBControlTestBase.TearDown;
begin
  FreeAndNil(FForm);   // the control first: it is bound to the fixture's data source
  FreeAndNil(FFix);
end;

function TDBControlTestBase.ExpectedFocused(ARow: Integer): string;
begin
  Result := ExpectedShown(ARow);
end;

function TDBControlTestBase.Editable: Boolean;
begin
  Result := True;
end;

function TDBControlTestBase.ExpectedUnbound: string;
begin
  Result := ExpectedShown(3);
end;

function TDBControlTestBase.EscapeRestores: Boolean;
begin
  Result := True;
end;

procedure TDBControlTestBase.UserEditUnguarded;
begin
end;

procedure TDBControlTestBase.Bind(const AField: string);
begin
  SetStrProp(FCtl, 'DataField', AField);
  SetObjectProp(FCtl, 'DataSource', FFix.Src);
end;

procedure TDBControlTestBase.SetControlReadOnly(AValue: Boolean);
begin
  SetOrdProp(FCtl, 'ReadOnly', Ord(AValue));
end;

function TDBControlTestBase.ControlDataSource: TObject;
begin
  Result := GetObjectProp(FCtl, 'DataSource');
end;

procedure TDBControlTestBase.GoRow(ARow: Integer);
begin
  AssertTrue('row ' + IntToStr(ARow) + ' found', FFix.DS.Locate('ID', ARow, []));
end;

function TDBControlTestBase.Link: TFieldDataLink;
begin
  Result := TFieldDataLink(PtrUInt(FCtl.Perform(CM_GETDATALINK, 0, 0)));
  AssertNotNull('CM_GETDATALINK answers a link', Result);
end;

function TDBControlTestBase.BoundField: TField;
begin
  Result := FFix.DS.FieldByName(FieldName);
end;

procedure TDBControlTestBase.Key(AKey: Word; AShift: TShiftState);
var
  k: Word;
begin
  { KeyDown is TWinControl's: through the cast a graphic control would run whatever sits in
    that slot of its VMT. }
  AssertTrue('keys go to a windowed control', FCtl is TWinControl);
  k := AKey;
  TInputAccess(FCtl).KeyDown(k, AShift);
end;

procedure TDBControlTestBase.Press(AKey: Word);
var
  k: Word;
begin
  Key(AKey);
  k := AKey;
  TInputAccess(FCtl).KeyUp(k, []);
end;

procedure TDBControlTestBase.TypeText(const S: string);
var
  i: Integer;
  c: TUTF8Char;
begin
  for i := 1 to Length(S) do
  begin
    c := S[i];
    TInputAccess(FCtl).UTF8KeyPress(c);
  end;
end;

procedure TDBControlTestBase.EnterControl;
begin
  TInputAccess(FCtl).DoEnter;
end;

procedure TDBControlTestBase.LeaveControl;
begin
  TInputAccess(FCtl).DoExit;
end;

procedure TDBControlTestBase.AssertBrowsing(const AWhen: string);
begin
  AssertTrue(AWhen + ': the dataset stays in dsBrowse', FFix.DS.State = dsBrowse);
  AssertFalse(AWhen + ': the link is not editing', Link.Editing);
end;

procedure TDBControlTestBase.AssertRefused(const AWhen, AFieldBefore: string);
begin
  AssertBrowsing(AWhen);
  AssertEquals(AWhen + ': the control shows the field', ExpectedFocused(1), Shown);
  AssertEquals(AWhen + ': the field is untouched', AFieldBefore, BoundField.AsString);
end;

{ C1 }
procedure TDBControlTestBase.TestC1ShowsTheRowItIsOn;
var
  r: Integer;
begin
  Bind(FieldName);
  for r := 1 to 3 do
  begin
    GoRow(r);
    AssertEquals('row ' + IntToStr(r), ExpectedShown(r), Shown);
  end;
  GoRow(1);   // and back: row 3's empty display is not where it stays
  AssertEquals('row 1 again', ExpectedShown(1), Shown);
end;

{ C2. Each step below reloads the control, and each load fires the control's change
  notification; the display is checked after each so a load that did not happen cannot pass
  as one that did not edit. }
procedure TDBControlTestBase.TestC2LoadingNeverEdits;
begin
  Bind(FieldName);
  AssertEquals('bound', ExpectedShown(1), Shown);
  AssertBrowsing('binding');
  GoRow(2);
  AssertEquals('row 2', ExpectedShown(2), Shown);
  AssertBrowsing('moving to row 2');
  GoRow(3);
  AssertEquals('row 3', ExpectedShown(3), Shown);
  AssertBrowsing('moving to the NULL row');
  GoRow(1);
  { What Refresh announces to the controls (deDataSetChange). Not Refresh itself: a TBufDataset
    with no database behind it refreshes only after MergeChangeLog, and then reads its blob
    fields back as garbage. }
  FFix.DS.Resync([]);
  AssertEquals('resynced', ExpectedShown(1), Shown);
  AssertBrowsing('Resync');
  if FCtl is TWinControl then
  begin
    EnterControl;
    AssertBrowsing('focus arriving');
    LeaveControl;
    AssertBrowsing('focus leaving');
    AssertEquals('after a focus round trip', ExpectedShown(1), Shown);
  end;
end;

{ C3. The modified mark is what makes a Post made ELSEWHERE write the control's value. }
procedure TDBControlTestBase.TestC3UserEditEditsAndMarksModified;
begin
  if not Editable then
  begin
    AssertFalse('takes no input, so C3-C6 do not apply', FCtl is TWinControl);
    Exit;
  end;
  Bind(FieldName);
  UserEdit;
  AssertTrue('the user''s change put the dataset in dsEdit', FFix.DS.State = dsEdit);
  AssertTrue('the link is editing', Link.Editing);
  FFix.DS.Post;
  AssertFieldHoldsEdit;
end;

{ C4 }
procedure TDBControlTestBase.TestC4CommitWritesTheValue;
begin
  if not Editable then
  begin
    AssertFalse('takes no input, so C3-C6 do not apply', FCtl is TWinControl);
    Exit;
  end;
  Bind(FieldName);
  UserEdit;
  Commit;
  AssertFieldHoldsEdit;
  FFix.DS.Post;
  AssertFieldHoldsEdit;
end;

{ C5 }
procedure TDBControlTestBase.TestC5EscapeBringsTheFieldBack;
var
  before: string;
begin
  if not Editable then
  begin
    AssertFalse('takes no input, so C3-C6 do not apply', FCtl is TWinControl);
    Exit;
  end;
  Bind(FieldName);
  before := BoundField.AsString;
  UserEdit;
  AssertTrue('the edit took', Shown <> ExpectedFocused(1));
  if not (FCtl is TWinControl) then
  begin
    { A graphic control (the image) takes no focus and no keys: there is no Escape to
      press, and what was done stays done. }
    AssertFalse('a control without keys has no Escape to restore with', EscapeRestores);
    AssertFieldHoldsEdit;
    Exit;
  end;
  if not EscapeRestores then
  begin
    Key(VK_ESCAPE);
    AssertFieldHoldsEdit;   // a choice is in the record already; Escape is not its undo
    Exit;
  end;
  Key(VK_ESCAPE);
  AssertEquals('Escape shows the field again', ExpectedFocused(1), Shown);
  { A combo box that began the edit cancels the record (LCL's EditingSource rule); then there
    is nothing to post. }
  if FFix.DS.State in dsEditModes then FFix.DS.Post;
  AssertEquals('and nothing is written', before, BoundField.AsString);
end;

{ C6 }
procedure TDBControlTestBase.TestC6ReadOnlyControlRefusesTheEdit;
var
  before: string;
begin
  if not Editable then
  begin
    AssertFalse('takes no input, so C3-C6 do not apply', FCtl is TWinControl);
    Exit;
  end;
  Bind(FieldName);
  SetControlReadOnly(True);
  before := BoundField.AsString;
  UserEdit;
  AssertRefused('read-only control, keys', before);
  UserEditUnguarded;
  AssertRefused('read-only control, paste', before);
end;

procedure TDBControlTestBase.TestC6ReadOnlyFieldRefusesTheEdit;
var
  before: string;
begin
  if not Editable then
  begin
    AssertFalse('takes no input, so C3-C6 do not apply', FCtl is TWinControl);
    Exit;
  end;
  BoundField.ReadOnly := True;
  Bind(FieldName);
  before := BoundField.AsString;
  UserEdit;
  AssertRefused('read-only field, keys', before);
  UserEditUnguarded;
  AssertRefused('read-only field, paste', before);
end;

procedure TDBControlTestBase.TestC6NoAutoEditRefusesTheEdit;
var
  before: string;
begin
  if not Editable then
  begin
    AssertFalse('takes no input, so C3-C6 do not apply', FCtl is TWinControl);
    Exit;
  end;
  FFix.Src.AutoEdit := False;
  Bind(FieldName);
  before := BoundField.AsString;
  UserEdit;
  AssertRefused('AutoEdit off, keys', before);
  UserEditUnguarded;
  AssertRefused('AutoEdit off, paste', before);
end;

{ C7. TDataSource.Destroy unhooks its links itself, so here the control has to survive the
  data source going and keep working unbound. }
procedure TDBControlTestBase.TestC7FreedDataSourceLeavesNoDanglingLink;
begin
  Bind(FieldName);
  FFix.Src.Free;
  AssertNull('DataSource', ControlDataSource);
  AssertEquals('an unbound control is empty', ExpectedUnbound, Shown);
  if FCtl is TWinControl then
  begin
    EnterControl;
    TypeText('1');
    Key(VK_BACK);
    Key(VK_ESCAPE);
    FCtl.EditingDone;
    LeaveControl;
  end;
  AssertNull('still unbound', ControlDataSource);
end;

{ The other way a data source goes away: its owner lets it go (RemoveComponent, which is what
  moving it to another owner does). The owner tells its other components (opRemove), and a
  control on the same owner must let go of it too, as LCL's do. }
procedure TDBControlTestBase.TestC7DataSourceRemovedFromItsOwnerUnbinds;
var
  src: TDataSource;
begin
  src := TDataSource.Create(FForm);   // owned like the control
  try
    src.DataSet := FFix.DS;
    SetStrProp(FCtl, 'DataField', FieldName);
    SetObjectProp(FCtl, 'DataSource', src);
    AssertEquals('bound', ExpectedShown(1), Shown);
    FForm.RemoveComponent(src);
    AssertNull('DataSource after opRemove', ControlDataSource);
    AssertEquals('unbound, empty', ExpectedUnbound, Shown);
  finally
    src.Free;
  end;
end;

procedure TDBControlTestBase.TestC7NewDataFieldIsLoaded;
begin
  Bind(FieldName);
  AssertEquals('first field', ExpectedShown(1), Shown);
  SetStrProp(FCtl, 'DataField', OtherFieldName);
  AssertEquals('the new field', OtherShown, Shown);
  AssertBrowsing('changing DataField');
end;

{ C8: what a DB grid or navigator asks a control for (LCL's protocol). }
procedure TDBControlTestBase.TestC8GetDataLinkAnswersTheLink;
var
  p: PtrInt;
begin
  Bind(FieldName);
  p := FCtl.Perform(CM_GETDATALINK, 0, 0);
  AssertTrue('a link', p <> 0);
  AssertTrue('a field data link', TObject(PtrUInt(p)) is TFieldDataLink);
  AssertSame('the link is this control''s', FCtl, TFieldDataLink(PtrUInt(p)).Control);
  AssertSame('bound to the field', BoundField, TFieldDataLink(PtrUInt(p)).Field);
end;

procedure TDBControlTestBase.StartAnew;
begin
  TearDown;
  SetUp;
end;

function TDBControlTestBase.OtherRecords(ARow: Integer): string;
var
  n: Integer;
begin
  Result := '';
  n := 0;
  FFix.DS.First;
  while not FFix.DS.EOF do
  begin
    if FFix.DS.FieldByName('ID').AsInteger <> ARow then
    begin
      Inc(n);
      Result := Result + FFix.DS.FieldByName('ID').AsString + '=' + BoundField.AsString + ';';
    end;
    FFix.DS.Next;
  end;
  Result := IntToStr(n) + ' others: ' + Result;
end;

{ C9 (#761). Code moves the dataset while its controls are disabled, so nobody tells the control
  that shows, and still holds, what the user changed. }
procedure TDBControlTestBase.TestC9AChangeGoesToNoOtherRecord;
var
  way: Integer;
  what, before, held: string;
begin
  if not Editable then
  begin
    AssertFalse('takes no input, so C9 does not apply', FCtl is TWinControl);
    Exit;
  end;
  for way := 0 to 9 do
  begin
    what := Format('way %d', [way]);
    StartAnew;
    before := OtherRecords(1);
    GoRow(1);
    Bind(FieldName);
    UserEdit;
    FFix.DS.DisableControls;
    try
      case way div 2 of
        0: FFix.DS.Next;
        1: GoRow(3);
        2: FFix.DS.Delete;
        3: FFix.DS.Insert;
        4: FFix.DS.Append;
      end;
      if FFix.DS.State = dsBrowse then FFix.DS.Edit;
      held := BoundField.AsString;
      if Odd(way) then LeaveControl else FCtl.EditingDone;
      AssertEquals(what + ': the record the code is on', held, BoundField.AsString);
      if FFix.DS.State = dsInsert then FFix.DS.Cancel else FFix.DS.Post;
    finally
      FFix.DS.EnableControls;
    end;
    AssertEquals(what, before, OtherRecords(1));
    if FCtl is TWinControl then LeaveControl;
    GoRow(2);
    AssertEquals(what + ': it shows the record again', ExpectedShown(2), Shown);
  end;
end;

{ The record is in edit, the control untouched. The change is made once the dataset has gone on,
  and the control shows the record from before -- which another control may have changed. }
procedure TDBControlTestBase.TestC9AChangeBegunAfterTheMove;
var
  way: Integer;
  before, held: string;
begin
  if not Editable then
  begin
    AssertFalse('takes no input, so C9 does not apply', FCtl is TWinControl);
    Exit;
  end;
  for way := 0 to 2 do
  begin
    StartAnew;
    before := OtherRecords(1);
    GoRow(1);
    Bind(FieldName);
    EnterControl;
    if way > 0 then FFix.DS.Edit;
    if way = 2 then FFix.DS.FieldByName('ID').AsInteger := 1;
    FFix.DS.DisableControls;
    try
      FFix.DS.Next;
      if way > 0 then FFix.DS.Edit;
      held := BoundField.AsString;
      UserEdit;
      if way = 0 then
        AssertTrue('the record the code is on is not put in edit', FFix.DS.State = dsBrowse);
      LeaveControl;
      AssertEquals(Format('way %d: the record the code is on', [way]), held, BoundField.AsString);
      if way > 0 then FFix.DS.Post;
    finally
      FFix.DS.EnableControls;
    end;
    AssertEquals(Format('way %d', [way]), before, OtherRecords(1));
  end;
end;

procedure TDBControlTestBase.LeaveForANewRecord(Sender: TObject);
begin
  if FFix.DS.State <> dsInsert then Exit;
  LeaveControl;
  FCtl.EditingDone;
end;

{ EnableControls ends the silence first, tells of the new state, and only then of the record. What
  runs in between finds the control as it was: OnStateChange that sets the focus for a new record. }
procedure TDBControlTestBase.TestC9AChangeWhileTheControlsAreEnabled;
var
  way: Integer;
  what, before: string;
begin
  if not Editable then
  begin
    AssertFalse('takes no input, so C9 does not apply', FCtl is TWinControl);
    Exit;
  end;
  for way := 0 to 1 do
  begin
    what := Format('way %d', [way]);
    StartAnew;
    before := OtherRecords(1);
    GoRow(1);
    Bind(FieldName);
    FFix.Src.OnStateChange := @LeaveForANewRecord;
    UserEdit;
    FFix.DS.DisableControls;
    try
      if way = 0 then FFix.DS.Append else FFix.DS.Insert;
    finally
      FFix.DS.EnableControls;
    end;
    AssertTrue(what + ': setup: a new record', FFix.DS.State = dsInsert);
    AssertTrue(what + ': the new record has none', BoundField.IsNull);
    FFix.DS.Cancel;
    AssertEquals(what, before, OtherRecords(1));
  end;
end;

function TDBControlTestBase.SavedValue(ANew: Boolean; AWay: TSaveWay): string;
begin
  StartAnew;
  if AWay < swDialog then
  begin
    Bind(FieldName);
    if ANew then FFix.DS.Append;
  end
  else
  begin
    if ANew then FFix.DS.Append else FFix.DS.Edit;
    if AWay > swDialog then FFix.DS.DisableControls;
    Bind(FieldName);
    if AWay = swDialogCleared then BoundField.Clear;
    if AWay = swDialogApply then
    begin
      FFix.DS.Post;
      FFix.DS.Edit;
    end;
  end;
  UserEdit;
  if AWay in [swButton, swButtonWrites, swFocusLeaves] then FFix.DS.DisableControls;
  try
    if AWay in [swButtonWrites, swDialogWrites] then FFix.DS.FieldByName('ID').AsInteger := 100;
    if AWay = swFocusLeaves then LeaveControl else FCtl.EditingDone;
    FFix.DS.Post;
  finally
    if FFix.DS.ControlsDisabled then FFix.DS.EnableControls;
  end;
  Result := BoundField.AsString;
end;

{ ...and the change is not lost. }
procedure TDBControlTestBase.TestC9CodeThatSavesKeepsTheChange;
var
  new: Boolean;
  way: TSaveWay;
  what, want, old: string;
begin
  want := '';
  if not Editable then
  begin
    AssertFalse('takes no input, so C9 does not apply', FCtl is TWinControl);
    Exit;
  end;
  old := BoundField.AsString;
  for new := False to True do
  begin
    if new then old := '';
    for way := Low(TSaveWay) to High(TSaveWay) do
    begin
      WriteStr(what, 'new ', new, ', ', way);
      if way in [swPlain, swDialog] then
      begin
        want := SavedValue(new, way);
        AssertTrue(what + ': setup: it is a change', want <> old);
      end
      else if way = swDialogCleared then
        AssertTrue(what, SavedValue(new, way) <> '')
      else
        AssertEquals(what, want, SavedValue(new, way));
    end;
  end;
end;

{ ====================================================================== TDBEditTest ======= }

function TDBEditTest.NewControl: TControl;
begin
  Result := TProbeDBEdit.Create(FForm);
end;

function TDBEditTest.Ed: TProbeDBEdit;
begin
  Result := TProbeDBEdit(FCtl);
end;

function TDBEditTest.FieldName: string;
begin
  Result := 'Name';
end;

function TDBEditTest.Shown: string;
begin
  Result := Ed.Text;
end;

function TDBEditTest.ExpectedShown(ARow: Integer): string;
begin
  if ARow <= 2 then Result := CFixNames[ARow] else Result := '';
end;

function TDBEditTest.OtherFieldName: string;
begin
  Result := 'Kind';
end;

function TDBEditTest.OtherShown: string;
begin
  Result := CFixKinds[1];
end;

procedure TDBEditTest.UserEdit;
begin
  EnterControl;
  Key(VK_A, [ssCtrl]);
  TypeText('Zed');
end;

procedure TDBEditTest.UserEditUnguarded;
begin
  Ed.Clip := 'Pasted';
  Key(VK_A, [ssCtrl]);
  Key(VK_V, [ssCtrl]);
end;

procedure TDBEditTest.Commit;
begin
  Key(VK_RETURN);
end;

procedure TDBEditTest.AssertFieldHoldsEdit;
begin
  AssertEquals('the field', 'Zed', BoundField.AsString);
end;

{ LCL's rule: the editable form while focused (Field.Text), the formatted one otherwise. }
procedure TDBEditTest.TestFocusShowsFieldTextAndBlurShowsDisplayText;
var
  saved: TFormatSettings;
begin
  saved := DefaultFormatSettings;
  try
    DefaultFormatSettings.DecimalSeparator := '.';
    { FCL's Field.Text uses DisplayFormat too when there is no EditFormat, so both are set:
      the two forms have to differ for the test to say which one is shown. }
    TFloatField(FFix.DS.FieldByName('Amount')).DisplayFormat := '0.00 元';
    TFloatField(FFix.DS.FieldByName('Amount')).EditFormat := '0.##';
    Bind('Amount');
    AssertEquals('unfocused', '12.50 元', Ed.Text);
    EnterControl;
    AssertEquals('focused', '12.5', Ed.Text);
    LeaveControl;
    AssertEquals('unfocused again', '12.50 元', Ed.Text);
    AssertBrowsing('a focus round trip');
  finally
    DefaultFormatSettings := saved;
  end;
end;

procedure TDBEditTest.TestStringFieldSetsMaxLength;
begin
  Bind('Name');
  AssertEquals('ftString(40)', 40, Ed.MaxLength);
  SetStrProp(FCtl, 'DataField', 'Kind');
  AssertEquals('ftString(10): the field''s size follows the field', 10, Ed.MaxLength);
  SetStrProp(FCtl, 'DataField', 'Amount');
  AssertEquals('a number field sets no limit, and leaves none behind', 0, Ed.MaxLength);
end;

procedure TDBEditTest.TestAuthorsMaxLengthIsKept;
begin
  Ed.MaxLength := 5;
  Bind('Name');
  AssertEquals('the author''s limit', 5, Ed.MaxLength);
  SetStrProp(FCtl, 'DataField', 'Amount');
  AssertEquals('still the author''s', 5, Ed.MaxLength);
end;

{ #184: a limit the program sets after binding is the author's: the next record does not put the
  field's size back (LCL fills MaxLength only while it is 0, dbedit.inc DataChange). }
procedure TDBEditTest.TestMaxLengthSetInCodeIsKeptOnTheNextRecord;
begin
  Bind('Name');
  AssertEquals('the field''s size', 40, Ed.MaxLength);
  Ed.MaxLength := 20;
  GoRow(2);
  AssertEquals('the program''s limit, on the next record', 20, Ed.MaxLength);
  SetStrProp(FCtl, 'DataField', 'Amount');
  AssertEquals('and on a field that sets none', 20, Ed.MaxLength);
end;

{ #184, doc §3.4: an auto-increment field cannot be changed by the user -- a paste, which no key
  gate sees, is undone, and the record is not put in dsEdit. }
procedure TDBEditTest.TestPasteIntoAnAutoIncrementFieldIsUndone;
var
  ds: TBufDataset;
  src: TDataSource;
  before: string;
begin
  ds := NewCounterTable;
  src := TDataSource.Create(nil);
  try
    src.DataSet := ds;
    SetStrProp(FCtl, 'DataField', 'ID');
    SetObjectProp(FCtl, 'DataSource', src);
    AssertTrue('precondition: FCL lets the counter be edited',
      ds.FieldByName('ID').CanModify);
    before := Ed.Text;
    EnterControl;
    Ed.Clip := '99';
    Key(VK_A, [ssCtrl]);
    Key(VK_V, [ssCtrl]);
    AssertEquals('the paste is undone', before, Ed.Text);
    AssertTrue('the dataset stays in dsBrowse', ds.State = dsBrowse);
  finally
    SetObjectProp(FCtl, 'DataSource', nil);
    src.Free;
    ds.Free;
  end;
end;

procedure TDBEditTest.TestFieldAlignmentIsCopied;
begin
  FFix.DS.FieldByName('Name').Alignment := taRightJustify;
  Bind('Name');
  AssertTrue('right-justified like the field', Ed.Alignment = taRightJustify);
end;

{ LCL's order: the dataset goes into dsEdit BEFORE the character lands -- a key is never typed
  into a record that then turns out not to be editable. }
procedure TDBEditTest.TestTypingEditsBeforeTheKeyLands;
begin
  Bind('Name');
  EnterControl;
  AssertBrowsing('focused, nothing typed');
  TypeText('x');
  AssertTrue('one key: dsEdit', FFix.DS.State = dsEdit);
  AssertEquals('and the key landed (it replaced the auto-selection)', 'x', Ed.Text);
end;

{ A letter in an integer field: the field refuses it (IsValidChar), so it never reaches the
  text -- and the record is not put in edit mode for a key that does nothing. }
procedure TDBEditTest.TestCharacterTheFieldRefusesNeverLands;
begin
  Bind('Qty');
  EnterControl;
  Ed.SelStart := Length(Ed.Text);
  TypeText('a');
  AssertEquals('the text', IntToStr(CFixQtys[1]), Ed.Text);
  AssertBrowsing('a refused letter');
  TypeText('5');
  AssertEquals('a digit lands', IntToStr(CFixQtys[1]) + '5', Ed.Text);
end;

procedure TDBEditTest.TestBackspaceRefusedWhenNotEditable;
begin
  FFix.Src.AutoEdit := False;
  Bind('Name');
  EnterControl;
  Ed.SelStart := Length(Ed.Text);
  Key(VK_BACK);
  AssertEquals('Backspace did nothing', CFixNames[1], Ed.Text);
  AssertBrowsing('Backspace without AutoEdit');
end;

procedure TDBEditTest.TestPasteRefusedWhenFieldIsReadOnly;
begin
  FFix.DS.FieldByName('Name').ReadOnly := True;
  Bind('Name');
  EnterControl;
  Ed.Clip := 'Pasted';
  Key(VK_V, [ssCtrl]);
  AssertEquals('the paste is undone', CFixNames[1], Ed.Text);
  AssertBrowsing('pasting into a read-only field');
end;

{ D5: an emptied edit writes Field.Text := '', which a number field takes as NULL. }
procedure TDBEditTest.TestEmptyTextWritesNullToANumberField;
begin
  Bind('Qty');
  EnterControl;
  Key(VK_A, [ssCtrl]);
  Key(VK_BACK);
  AssertEquals('emptied', '', Ed.Text);
  Commit;
  AssertTrue('NULL', FFix.DS.FieldByName('Qty').IsNull);
end;

{ Enter wrote the edit, so the field holds it now: putting the old value back -- one paste over
  everything -- is an edit like any other, and EditingDone writes it. }
procedure TDBEditTest.TestOldValuePutBackAfterAWriteIsWritten;
begin
  Bind('Name');
  UserEdit;
  Commit;
  AssertFieldHoldsEdit;
  Ed.Clip := CFixNames[1];
  Key(VK_A, [ssCtrl]);
  Key(VK_V, [ssCtrl]);
  AssertEquals('the old value, back in one change', CFixNames[1], Shown);
  FCtl.EditingDone;
  AssertEquals('EditingDone writes it', CFixNames[1], BoundField.AsString);
end;

{ #761. The field shows its old value in another way by then. That is no other record. }
procedure TDBEditTest.TestTheLocaleChangesWhileOneTypes;
var
  saved: TFormatSettings;
begin
  saved := DefaultFormatSettings;
  try
    DefaultFormatSettings.DecimalSeparator := '.';
    Bind('Amount');
    EnterControl;
    Key(VK_A, [ssCtrl]);
    TypeText('42');
    DefaultFormatSettings.DecimalSeparator := ',';
    Ed.EditingDone;
    AssertEquals(42, FFix.DS.FieldByName('Amount').AsFloat, 0);
  finally
    DefaultFormatSettings := saved;
  end;
end;

{ ================================================================== TDBMaskEditTest ======= }

function TDBMaskEditTest.NewControl: TControl;
begin
  Result := TProbeDBMaskEdit.Create(FForm);
end;

function TDBMaskEditTest.Ed: TProbeDBMaskEdit;
begin
  Result := TProbeDBMaskEdit(FCtl);
end;

function TDBMaskEditTest.FieldName: string;
begin
  Result := 'Name';
end;

function TDBMaskEditTest.Shown: string;
begin
  Result := Ed.Text;
end;

function TDBMaskEditTest.ExpectedShown(ARow: Integer): string;
begin
  if ARow <= 2 then Result := CFixNames[ARow] else Result := '';
end;

function TDBMaskEditTest.OtherFieldName: string;
begin
  Result := 'Kind';
end;

function TDBMaskEditTest.OtherShown: string;
begin
  Result := CFixKinds[1];
end;

procedure TDBMaskEditTest.UserEdit;
begin
  EnterControl;
  Key(VK_A, [ssCtrl]);
  TypeText('Zed');
end;

procedure TDBMaskEditTest.UserEditUnguarded;
begin
  Ed.Clip := 'Pasted';
  Key(VK_A, [ssCtrl]);
  Key(VK_V, [ssCtrl]);
end;

procedure TDBMaskEditTest.Commit;
begin
  Key(VK_RETURN);
end;

procedure TDBMaskEditTest.AssertFieldHoldsEdit;
begin
  AssertEquals('the field', 'Zed', BoundField.AsString);
end;

procedure TDBMaskEditTest.PutKind(const AValue: string);
begin
  FFix.DS.Edit;
  FFix.DS.FieldByName('Kind').AsString := AValue;
  FFix.DS.Post;
end;

procedure TDBMaskEditTest.TestFieldEditMaskIsApplied;
begin
  PutKind('555-1234');
  FFix.DS.FieldByName('Kind').EditMask := '000-0000;1;_';
  Bind('Kind');
  AssertEquals('the field''s mask', '000-0000;1;_', Ed.EditMask);
  AssertEquals('the value, through it', '555-1234', Ed.Text);
  AssertBrowsing('binding a masked field');
end;

procedure TDBMaskEditTest.TestMaskedEditWritesTheMaskedValue;
begin
  PutKind('555-1234');
  FFix.DS.FieldByName('Kind').EditMask := '000-0000;1;_';
  Bind('Kind');
  EnterControl;
  Key(VK_A, [ssCtrl]);
  TypeText('8675309');
  AssertEquals('typed through the mask', '867-5309', Ed.Text);
  Commit;
  AssertEquals('the literal is kept (;1;)', '867-5309', FFix.DS.FieldByName('Kind').AsString);
end;

{ #193: '#' is LCL's optional digit or sign, so a field mask with it -- one written for LCL's
  TDBEdit -- is applied, sign and all. }
procedure TDBMaskEditTest.TestHashMaskIsApplied;
begin
  PutKind('-123');
  FFix.DS.FieldByName('Kind').EditMask := '#000;1;_';
  Bind('Kind');
  AssertEquals('the field''s mask', '#000;1;_', Ed.EditMask);
  AssertEquals('the value, sign and all', '-123', Ed.Text);
  EnterControl;
  Key(VK_A, [ssCtrl]);
  TypeText('+4x56');
  AssertEquals('typed through the mask', '+456', Ed.Text);
  Commit;
  AssertEquals('written', '+456', FFix.DS.FieldByName('Kind').AsString);
end;

{ A mask with no slot is one the library's mask refuses (MaskEdit.pas): a field carrying it
  gets no mask rather than an exception out of DataChange -- which would abort the scroll that
  loaded it. }
procedure TDBMaskEditTest.TestUnparsableMaskIsNotAppliedAndDoesNotRaise;
begin
  FFix.DS.FieldByName('Kind').EditMask := '--';
  Bind('Kind');
  AssertEquals('no mask', '', Ed.EditMask);
  AssertEquals('the value shows as it is', CFixKinds[1], Ed.Text);
end;

procedure TDBMaskEditTest.TestCustomEditMaskKeepsTheControlsMask;
begin
  FFix.DS.FieldByName('Kind').EditMask := '000-0000;1;_';
  Ed.CustomEditMask := True;
  Ed.EditMask := 'lllll';
  Bind('Kind');
  AssertEquals('the control''s own mask', 'lllll', Ed.EditMask);
  AssertEquals('the value', CFixKinds[1], Ed.MaskedValue);
end;

{ A new mask empties a masked edit (MaskEdit.pas SetMask); bound, it shows the field again. }
procedure TDBMaskEditTest.TestChangingTheMaskKeepsShowingTheField;
begin
  Ed.CustomEditMask := True;
  Bind('Kind');
  AssertEquals('unmasked', CFixKinds[1], Ed.Text);
  Ed.EditMask := 'lllll';
  AssertEquals('masked, still the field', CFixKinds[1], Ed.MaskedValue);
  AssertBrowsing('changing the mask');
end;

procedure TDBMaskEditTest.TestMaxLengthSetInCodeIsKeptOnTheNextRecord;
begin
  Bind('Name');
  AssertEquals('the field''s size', 40, Ed.MaxLength);
  Ed.MaxLength := 20;
  GoRow(2);
  AssertEquals('the program''s limit, on the next record', 20, Ed.MaxLength);
end;

{ Enter wrote the edit, so the field holds it now: putting the old value back -- one paste over
  everything -- is an edit like any other, and EditingDone writes it. }
procedure TDBMaskEditTest.TestOldValuePutBackAfterAWriteIsWritten;
begin
  Bind('Name');
  UserEdit;
  Commit;
  AssertFieldHoldsEdit;
  Ed.Clip := CFixNames[1];
  Key(VK_A, [ssCtrl]);
  Key(VK_V, [ssCtrl]);
  AssertEquals('the old value, back in one change', CFixNames[1], Shown);
  FCtl.EditingDone;
  AssertEquals('EditingDone writes it', CFixNames[1], BoundField.AsString);
end;

{ ======================================================================= TDBMemoTest ======= }

function TDBMemoTest.NewControl: TControl;
begin
  Result := TProbeDBMemo.Create(FForm);
end;

function TDBMemoTest.Memo: TProbeDBMemo;
begin
  Result := TProbeDBMemo(FCtl);
end;

function TDBMemoTest.FieldName: string;
begin
  Result := 'Note';
end;

{ The memo's Text ends in the line break TStrings.Text adds after the last line. }
function TDBMemoTest.Shown: string;
begin
  Result := Memo.Text;
  if (Memo.Lines.Count > 0) and (Copy(Result, Length(Result) - Length(LineEnding) + 1,
    MaxInt) = LineEnding) then
    SetLength(Result, Length(Result) - Length(LineEnding));
end;

function TDBMemoTest.ExpectedShown(ARow: Integer): string;
begin
  if ARow <= 2 then Result := CFixNotes[ARow] else Result := '';
end;

function TDBMemoTest.OtherFieldName: string;
begin
  Result := 'Name';
end;

function TDBMemoTest.OtherShown: string;
begin
  Result := CFixNames[1];
end;

procedure TDBMemoTest.UserEdit;
begin
  EnterControl;
  Key(VK_A, [ssCtrl]);
  TypeText('Zed');
end;

procedure TDBMemoTest.UserEditUnguarded;
begin
  Memo.Clip := 'Pasted';
  Key(VK_A, [ssCtrl]);
  Key(VK_V, [ssCtrl]);
end;

procedure TDBMemoTest.Commit;
begin
  Memo.EditingDone;
end;

procedure TDBMemoTest.AssertFieldHoldsEdit;
begin
  AssertEquals('the field, without a trailing line break', 'Zed', BoundField.AsString);
end;

procedure TDBMemoTest.TestAutoDisplayOffShowsTheLabelUntilEnter;
begin
  Memo.AutoDisplay := False;
  Bind('Note');
  AssertEquals('the stand-in', '(Note)', Shown);
  EnterControl;
  Key(VK_RETURN);
  AssertEquals('Enter loads it', CFixNotes[1], Shown);
  AssertBrowsing('loading on Enter');
  TypeText('!');
  AssertTrue('loaded, it can be edited', FFix.DS.State = dsEdit);
end;

procedure TDBMemoTest.TestNothingIsTypedIntoTheUnloadedLabel;
begin
  Memo.AutoDisplay := False;
  Bind('Note');
  EnterControl;
  TypeText('x');
  Key(VK_BACK);
  AssertEquals('the stand-in is untouched', '(Note)', Shown);
  Memo.Clip := 'Pasted';
  Key(VK_V, [ssCtrl]);
  AssertEquals('a paste is undone', '(Note)', Shown);
  AssertBrowsing('typing into the stand-in');
  FCtl.EditingDone;
  AssertEquals('and nothing is written', CFixNotes[1], BoundField.AsString);
end;

{ A change through Lines notifies the memo (#110), as Text := does, so it is what the unit
  comment of tyControls.DB.Edits counts as an edit: it arrives outside a load and differs from
  what was loaded. The dataset goes into dsEdit, and the field takes the line. }
procedure TDBMemoTest.TestLinesAddIsAnEditAsTextIs;
begin
  Bind('Note');
  Memo.Lines.Add('appended by code');
  AssertEquals('two lines', 2, Memo.Lines.Count);
  AssertTrue('Lines.Add: the dataset is being edited', FFix.DS.State = dsEdit);
  Commit;
  AssertEquals('the field holds the line', CFixNotes[1] + LineEnding + 'appended by code',
    BoundField.AsString);
end;

procedure TDBMemoTest.TestNonBlobFieldShowsDisplayTextUnfocused;
var
  saved: TFormatSettings;
begin
  saved := DefaultFormatSettings;
  try
    DefaultFormatSettings.DecimalSeparator := '.';
    TFloatField(FFix.DS.FieldByName('Amount')).DisplayFormat := '0.000';
    TFloatField(FFix.DS.FieldByName('Amount')).EditFormat := '0.##';
    Bind('Amount');
    AssertEquals('unfocused', '12.500', Shown);
    EnterControl;
    AssertEquals('focused', '12.5', Shown);
  finally
    DefaultFormatSettings := saved;
  end;
end;

{ #184: Enter and (with WantTabs) Tab change the text, so they ask first, as Backspace does --
  LCL's TDBMemo.KeyPress drops #13 and #9 then. Not a break put in and wiped again, the caret
  thrown to the end. }
procedure TDBMemoTest.TestEnterAndTabAreDroppedWhenNotEditable;
begin
  FFix.Src.AutoEdit := False;
  Memo.WantTabs := True;
  Bind('Note');
  EnterControl;
  Memo.SelStart := 5;
  Memo.SelLength := 0;
  Key(VK_RETURN);
  AssertEquals('no line break', CFixNotes[1], Shown);
  AssertEquals('the caret where it was', 5, Memo.SelStart);
  Key(VK_TAB);
  AssertEquals('no tab', CFixNotes[1], Shown);
  AssertEquals('the caret still where it was', 5, Memo.SelStart);
  AssertBrowsing('Enter and Tab without AutoEdit');
end;

{ Enter wrote the edit, so the field holds it now: putting the old value back -- one paste over
  everything -- is an edit like any other, and EditingDone writes it. }
procedure TDBMemoTest.TestOldValuePutBackAfterAWriteIsWritten;
begin
  Bind('Note');
  UserEdit;
  Commit;
  AssertFieldHoldsEdit;
  Memo.Clip := CFixNotes[1];
  Key(VK_A, [ssCtrl]);
  Key(VK_V, [ssCtrl]);
  AssertEquals('the old value, back in one change', CFixNotes[1], Shown);
  FCtl.EditingDone;
  AssertEquals('EditingDone writes it', CFixNotes[1], BoundField.AsString);
end;

{ ======================================================================= TDBTextTest ======= }

function TDBTextTest.NewControl: TControl;
begin
  Result := TTyDBText.Create(FForm);
end;

function TDBTextTest.Lbl: TTyDBText;
begin
  Result := TTyDBText(FCtl);
end;

function TDBTextTest.FieldName: string;
begin
  Result := 'Name';
end;

function TDBTextTest.Shown: string;
begin
  Result := Lbl.Caption;
end;

function TDBTextTest.ExpectedShown(ARow: Integer): string;
begin
  if ARow <= 2 then Result := CFixNames[ARow] else Result := '';
end;

function TDBTextTest.OtherFieldName: string;
begin
  Result := 'Kind';
end;

function TDBTextTest.OtherShown: string;
begin
  Result := CFixKinds[1];
end;

function TDBTextTest.Editable: Boolean;
begin
  Result := False;
end;

procedure TDBTextTest.UserEdit;
begin
end;

procedure TDBTextTest.Commit;
begin
end;

procedure TDBTextTest.AssertFieldHoldsEdit;
begin
end;

procedure TDBTextTest.TestUnboundIsEmptyAtRunTime;
begin
  Lbl.Name := 'DBText1';
  AssertEquals('no Name in the caption at run time', '', Lbl.Caption);
end;

procedure TDBTextTest.TestUnboundShowsItsNameInTheDesigner;
begin
  TComponentAccess(TComponent(Lbl)).SetDesigning(True);
  Lbl.Name := 'DBText1';
  AssertEquals('its Name, to be found on the form', 'DBText1', Lbl.Caption);
  Bind('Name');
  AssertEquals('bound, the field', CFixNames[1], Lbl.Caption);
end;

procedure TDBTextTest.TestShowsDisplayText;
var
  saved: TFormatSettings;
begin
  saved := DefaultFormatSettings;
  try
    DefaultFormatSettings.DecimalSeparator := '.';
    TFloatField(FFix.DS.FieldByName('Amount')).DisplayFormat := '0.000';
    Bind('Amount');
    AssertEquals('formatted', '12.500', Lbl.Caption);
  finally
    DefaultFormatSettings := saved;
  end;
end;

{ ================================================================= TDBTypedTextTest ======= }

type
  { Counts how often it is asked for a bookmark, for what is in a blob, and to compare two
    bookmarks. It does not follow those: the record of one may be gone. }
  TBookmarkCounter = class(TBufDataset)
  protected
    procedure GetBookmarkData(Buffer: TRecordBuffer; Data: Pointer); override;
    procedure SetBookmarkData(Buffer: TRecordBuffer; Data: Pointer); override;
  public
    Asked, BlobsRead, Compared: Integer;
    procedure HaveNoBookmarks;
    function CompareBookmarks(Bookmark1, Bookmark2: TBookmark): Longint; override;
    function CreateBlobStream(Field: TField; Mode: TBlobStreamMode): TStream; override;
  end;

function TBookmarkCounter.CreateBlobStream(Field: TField; Mode: TBlobStreamMode): TStream;
begin
  if Mode = bmRead then Inc(BlobsRead);
  Result := inherited CreateBlobStream(Field, Mode);
end;

procedure TBookmarkCounter.GetBookmarkData(Buffer: TRecordBuffer; Data: Pointer);
begin
  Inc(Asked);
  if BookmarkSize > 0 then inherited GetBookmarkData(Buffer, Data);
end;

function TBookmarkCounter.CompareBookmarks(Bookmark1, Bookmark2: TBookmark): Longint;
begin
  Inc(Compared);
  Result := 1;
end;

procedure TBookmarkCounter.SetBookmarkData(Buffer: TRecordBuffer; Data: Pointer);
begin
  if BookmarkSize > 0 then inherited SetBookmarkData(Buffer, Data);
end;

procedure TBookmarkCounter.HaveNoBookmarks;
begin
  BookmarkSize := 0;
end;

procedure TDBTypedTextTest.SetUp;
begin
  NeedDBWidgetSet;
  FNoNames := False;
  FNewName := '';
  FNumber := 99;
  FLeaving := nil;
  FDir := '';
end;

procedure TDBTypedTextTest.TearDown;
begin
  Drop;
  if FDir <> '' then DeleteDirectory(FDir, False);
end;

procedure TDBTypedTextTest.Drop;
begin
  FreeAndNil(FForm);
  FreeAndNil(FSrc);
  FreeAndNil(FData);
end;

procedure TDBTypedTextTest.ShowEdits;

  function NewEdit(const AField: string): TTyDBEdit;
  begin
    Result := TTyDBEdit.Create(FForm);
    Result.Parent := FForm;
    Result.DataField := AField;
    Result.DataSource := FSrc;
  end;

begin
  FSrc := TDataSource.Create(nil);
  FSrc.DataSet := FData;
  FForm := TForm.CreateNew(nil);
  FEdit := NewEdit('Name');
  FOther := NewEdit('More');
end;

procedure TDBTypedTextTest.Colleague;
var
  same: TDbf;
begin
  same := TDbf.Create(nil);
  try
    same.FilePathFull := FDir;
    same.TableName := 'typed.dbf';
    same.Open;
    same.AppendRecord([77, 'c', 'c']);
  finally
    same.Free;
  end;
end;

procedure TDBTypedTextTest.LeaveIt(Sender: TObject);
begin
  if FLeaving <> nil then Leave(FLeaving);
end;

procedure TDBTypedTextTest.Show(ATable: TTextTable);
var
  i: Integer;
begin
  Drop;
  case ATable of
    ttBuf: FData := TBookmarkCounter.Create(nil);
    ttMem: FData := TDbMemDataset.Create(nil);
    ttDbf:
      begin
        if FDir = '' then
        begin
          FDir := GetTempDir(False) + 'ty_dbtext_' + IntToStr(GetProcessID);
          AssertTrue('setup: ' + FDir, ForceDirectories(FDir));
        end;
        FData := TDbf.Create(nil);
        TDbf(FData).FilePathFull := FDir;
        TDbf(FData).TableName := 'typed.dbf';
        TDbf(FData).TableLevel := 7;
      end;
  end;
  FData.FieldDefs.Add('ID', ftInteger);
  FData.FieldDefs.Add('Name', ftString, 20);
  FData.FieldDefs.Add('More', ftString, 20);
  if ATable = ttBuf then FData.FieldDefs.Add('Note', ftMemo);
  case ATable of
    ttBuf: TBufDataset(FData).CreateDataset;
    ttMem: TMemDataset(FData).CreateTable;
    ttDbf: TDbf(FData).CreateTable;
  end;
  FData.Open;
  for i := 1 to 5 do
  begin
    FData.Append;
    FData.FieldByName('ID').AsInteger := i;
    if not FNoNames then FData.FieldByName('Name').AsString := 'n' + IntToStr(i);
    FData.FieldByName('More').AsString := 'm' + IntToStr(i);
    if ATable = ttBuf then FData.FieldByName('Note').AsString := 'note';
    FData.Post;
  end;
  FData.First;
  FData.MoveBy(2);
  ShowEdits;
end;

procedure TDBTypedTextTest.Enter(AEdit: TTyDBEdit);
begin
  TInputAccess(TWinControl(AEdit)).DoEnter;
end;

procedure TDBTypedTextTest.Leave(AEdit: TTyDBEdit);
begin
  TInputAccess(TWinControl(AEdit)).DoExit;
end;

{ In the place of what it holds. }
procedure TDBTypedTextTest.TypeIn(AEdit: TTyDBEdit; const AText: string);
var
  i: Integer;
  c: TUTF8Char;
begin
  Enter(AEdit);
  AEdit.SelectAll;
  for i := 1 to Length(AText) do
  begin
    c := AText[i];
    TInputAccess(TWinControl(AEdit)).UTF8KeyPress(c);
  end;
end;

{ Of all the records, after whatever is in edit has been posted. }
function TDBTypedTextTest.Names: string;
begin
  Result := '';
  if FData.State in dsEditModes then FData.Post;
  FData.First;
  while not FData.EOF do
  begin
    Result := Result + FData.FieldByName('ID').AsString + FData.FieldByName('Name').AsString + ' ';
    FData.Next;
  end;
end;

procedure TDBTypedTextTest.NumberIt(DataSet: TDataSet);
begin
  Inc(FNumber);
  DataSet.FieldByName('ID').AsInteger := FNumber;
  if FNewName <> '' then DataSet.FieldByName('Name').AsString := FNewName;
end;

procedure TDBTypedTextTest.RefuseIt(Sender: TField);
begin
  if Sender.AsString = FRefuse then raise EDatabaseError.Create('refused');
end;

procedure TDBTypedTextTest.SetInCapitals(Sender: TField; const AText: string);
begin
  Sender.AsString := UpperCase(AText);
end;

procedure TDBTypedTextTest.TestTheStepsOfTheReport;
var
  t: TTextTable;
  leaves, more: Boolean;
  what: string;
begin
  for t := Low(TTextTable) to High(TTextTable) do
    for leaves := False to True do
    for more := False to True do
    begin
      Show(t);
      WriteStr(what, t, ', the focus leaves ', leaves, ', another field is written ', more);
      TypeIn(FEdit, 'typed');
      if more then FData.FieldByName('More').AsString := 'more';
      FData.DisableControls;
      try
        FData.Next;
        FData.Edit;
        if leaves then Leave(FEdit) else FEdit.EditingDone;
        FData.Post;
      finally
        FData.EnableControls;
      end;
      AssertEquals(what + ': the edit shows the record', 'n4', FEdit.Text);
      TypeIn(FEdit, 'again');
      FEdit.EditingDone;
      AssertEquals(what + ': the next text is written', '1n1 2n2 3n3 4again 5n5 ', Names);
    end;
end;

{ The record is posted or cancelled, and not in edit any more: that is no error. }
procedure TDBTypedTextTest.TestTheRecordIsNotInEditAnyMore;
var
  way: Integer;
  new: Boolean;
  what: string;
begin
  for new := False to True do
    for way := 0 to 3 do
    begin
      Show(ttBuf);
      WriteStr(what, 'new ', new, ', way ', way);
      if new then
      begin
        FData.Append;
        FData.FieldByName('ID').AsInteger := 6;
      end;
      TypeIn(FEdit, 'typed');
      FData.DisableControls;
      try
        if way < 2 then FData.Post else FData.Cancel;
        if Odd(way) then Leave(FEdit) else FEdit.EditingDone;
      finally
        FData.EnableControls;
      end;
      if new and (way < 2) then
        AssertEquals(what, '1n1 2n2 3n3 4n4 5n5 6 ', Names)
      else
        AssertEquals(what, '1n1 2n2 3n3 4n4 5n5 ', Names);
    end;
end;

{ The same place in a table that was filled with something else, as many records as before. }
procedure TDBTypedTextTest.TestATableThatWasFilledAgain;
var
  i: Integer;
begin
  Show(ttMem);
  TypeIn(FEdit, 'typed');
  FData.DisableControls;
  try
    FData.Cancel;
    TMemDataset(FData).Clear(False);
    for i := 1 to 5 do FData.AppendRecord([i, 'o' + IntToStr(i), '']);
    FData.RecNo := 3;
    FData.Edit;
    FEdit.EditingDone;
    FData.Post;
  finally
    FData.EnableControls;
  end;
  AssertEquals('1o1 2o2 3o3 4o4 5o5 ', Names);
end;

{ A bookmark can be the place of a record in the table, where the next one is by now. Nothing is in
  the field of either, and the job may have written another. The text may be the second one that
  is typed in the record. }
procedure TDBTypedTextTest.TestAnotherRecordInItsPlace;
var
  way: Integer;
  want: string;
begin
  for way := 0 to 7 do
  begin
    FNoNames := way and 2 = 0;
    Show(ttMem);
    if way > 3 then
    begin
      TypeIn(FEdit, 'first');
      FEdit.EditingDone;
    end;
    TypeIn(FEdit, 'typed');
    FData.DisableControls;
    try
      FData.Delete;
      FData.Edit;
      AssertEquals('setup: the next one', 4, FData.FieldByName('ID').AsInteger);
      if Odd(way) then FData.FieldByName('More').AsString := 'job';
      FEdit.EditingDone;
      FData.Post;
    finally
      FData.EnableControls;
    end;
    if FNoNames then want := '1 2 4 5 ' else want := '1n1 2n2 4n4 5n5 ';
    AssertEquals(Format('way %d', [way]), want, Names);
  end;
end;

{ A job adds a record of its own while the user is in a new one: that one was posted, or cancelled
  with its number or its place; or a record is gone, too, and the job has written to its own; or the
  job has written a number to its own, but not all that was in the other one. }
procedure TDBTypedTextTest.TestANewRecordIsNotAnother;
var
  t: TTextTable;
  way: Integer;
  what: string;
begin
  for t := ttBuf to ttMem do
    for way := 0 to 5 do
    begin
      Show(t);
      WriteStr(what, t, ', way ', way);
      FNumber := 99;
      if way < 2 then FData.OnNewRecord := @NumberIt;
      if way = 3 then FData.Insert else FData.Append;
      if way in [1, 5] then FData.FieldByName('More').AsString := 'mine';
      if way > 4 then FData.FieldByName('ID').AsInteger := 100;
      TypeIn(FEdit, 'typed');
      FData.DisableControls;
      try
        case way of
          0: FData.Cancel;
          1: FData.Post;
          2: FData.Cancel;
          3: begin FData.Cancel; FData.First; end;
          4: begin FData.Cancel; FData.Delete; end;
          5: FData.Post;
        end;
        if way = 2 then FData.Edit
        else if way = 3 then FData.Insert
        else FData.Append;
        if way = 4 then FData.FieldByName('More').AsString := 'job';
        if way = 5 then FData.FieldByName('ID').AsInteger := 100;
        FEdit.EditingDone;
        AssertTrue(what, Pos('typed', FData.FieldByName('Name').AsString) = 0);
        FData.Cancel;
      finally
        FData.EnableControls;
      end;
      AssertEquals(what + ': nowhere else', 0, Pos('typed', Names));
    end;
end;

{ A table that is closed frees its fields, and the link keeps the one it had until the controls are
  enabled. }
procedure TDBTypedTextTest.TestItsFieldsAreFreedMeanwhile;
var
  way: Integer;
  what: string;
begin
  for way := 0 to 7 do
  begin
    Show(ttMem);
    what := Format('way %d', [way]);
    TypeIn(FEdit, 'typed');
    FData.DisableControls;
    try
      FData.Close;
      if way < 6 then FData.Open;
      if way < 4 then FData.MoveBy(3);
      if way < 2 then FData.Edit;
      if Odd(way) then Leave(FEdit) else if way <> 2 then FEdit.EditingDone;
      Enter(FEdit);
    finally
      FData.EnableControls;
    end;
    AssertSame(what + ': the field it has now', FData.FindField('Name'), FEdit.Field);
    Leave(FEdit);
    if not FData.Active then
      AssertEquals(what + ': nothing to show', '', FEdit.Text)
    else
    begin
      AssertEquals(what + ': the record is shown', FData.FieldByName('Name').AsString, FEdit.Text);
      AssertEquals(what, '1n1 2n2 3n3 4n4 5n5 ', Names);
    end;
  end;
end;

{ What the link has is another field by now, which holds something else. }
procedure TDBTypedTextTest.TestItsFieldIsAnotherOne;
var
  way: Integer;
  what: string;
  name, more: TField;
begin
  for way := 0 to 1 do
  begin
    Show(ttBuf);
    what := Format('way %d', [way]);
    name := FData.FieldByName('Name');
    more := FData.FieldByName('More');
    TypeIn(FEdit, 'typed');
    FData.DisableControls;
    try
      name.FieldName := 'Other';
      more.FieldName := 'Name';
      name.FieldName := 'More';
      if way = 0 then FEdit.EditingDone else FData.Cancel;
      AssertEquals(what + ': what was the name', 'n3', name.AsString);
      AssertEquals(what + ': what is the name', 'm3', more.AsString);
    finally
      FData.EnableControls;
    end;
    AssertSame(what + ': the edit has it', more, FEdit.Field);
    AssertEquals(what + ': and shows it', 'm3', FEdit.Text);
  end;
end;

{ When the controls are enabled again they hear of it one by one. A handler of the first one takes
  the focus from the second, which still holds the text of the record before. }
procedure TDBTypedTextTest.TestAnotherControlIsToldFirst;
var
  t: TTextTable;
  put: Boolean;
  what, more: string;
begin
  for t := Low(TTextTable) to High(TTextTable) do
    for put := False to True do
    begin
      Show(t);
      WriteStr(what, t, ', a new record ', put);
      TypeIn(FOther, 'typed');
      FEdit.OnChange := @LeaveIt;
      FLeaving := FOther;
      FData.DisableControls;
      try
        if put then
          FData.Append
        else
        begin
          FData.Next;
          FData.Edit;
        end;
        more := FData.FieldByName('More').AsString;
      finally
        FData.EnableControls;
      end;
      FLeaving := nil;
      AssertEquals(what, more, FData.FieldByName('More').AsString);
    end;
end;

{ "Save and new": two new records follow one another, and OnNewRecord has given each a number. }
procedure TDBTypedTextTest.TestSaveAndNew;
var
  t: TTextTable;
  way: Integer;
  what: string;
begin
  for t := Low(TTextTable) to High(TTextTable) do
    for way := 0 to 2 do
    begin
      Show(t);
      WriteStr(what, t, ', way ', way);
      FNumber := 99;
      FData.OnNewRecord := @NumberIt;
      FData.Append;
      if way = 1 then FData.FieldByName('Name').AsString := 'mine';
      TypeIn(FOther, 'typed');
      FEdit.DataField := 'ID';
      FEdit.OnChange := @LeaveIt;
      FLeaving := FOther;
      FData.DisableControls;
      try
        if way = 2 then FData.Cancel else FData.Post;
        FData.Append;
      finally
        FData.EnableControls;
      end;
      FLeaving := nil;
      AssertEquals('setup: another number', 101, FData.FieldByName('ID').AsInteger);
      AssertEquals(what, '', FData.FieldByName('More').AsString);
      FData.Cancel;
    end;
end;

{ The same when the record is gone: the bookmark the second edit has is a pointer to it, and nobody
  told. The dataset must not be asked to compare it with another, for it would follow it. }
procedure TDBTypedTextTest.TestItsRecordIsGoneAndNobodyTold;
var
  way: Integer;
  more: string;
begin
  for way := 0 to 2 do
  begin
    Show(ttBuf);
    TBufDataset(FData).MergeChangeLog;
    FData.AppendRecord([6, 'n6', 'm6']);
    if way = 2 then FData.RecNo := 3;
    TypeIn(FOther, 'typed');
    FEdit.OnChange := @LeaveIt;
    FLeaving := FOther;
    FData.DisableControls;
    try
      if way = 2 then
        FData.Delete
      else
        TBufDataset(FData).CancelUpdates;
      FData.RecNo := 1 + way;
      FData.Edit;
      more := FData.FieldByName('More').AsString;
    finally
      FData.EnableControls;
    end;
    FLeaving := nil;
    AssertEquals(Format('way %d: nothing compared', [way]), 0, TBookmarkCounter(FData).Compared);
    AssertEquals(Format('way %d', [way]), more, FData.FieldByName('More').AsString);
  end;
end;

{ Nor is any other dataset asked while the controls are disabled: its bookmarks may be pointers as
  well, and the record may be gone. }
procedure TDBTypedTextTest.TestNothingIsComparedMeanwhile;
begin
  Show(ttMem);
  TDbMemDataset(FData).BeRestless;
  TypeIn(FEdit, 'typed');
  FData.DisableControls;
  try
    FData.Delete;
    FData.Edit;
    Leave(FEdit);
    AssertEquals(0, TDbMemDataset(FData).Compared);
    AssertEquals('n4', FData.FieldByName('Name').AsString);
  finally
    FData.EnableControls;
  end;
end;

{ The same when the dataset is taken from the data source, closed or freed: the second edit still
  takes the record for being edited. }
procedure TDBTypedTextTest.TestTheDatasetGoesWhileOneTypes;
var
  way: Integer;
begin
  for way := 0 to 5 do
  begin
    Show(ttMem);
    TypeIn(FOther, 'typed');
    FEdit.OnChange := @LeaveIt;
    FLeaving := FOther;
    if way > 2 then FData.DisableControls;
    case way mod 3 of
      0: FSrc.DataSet := nil;
      1: FData.Close;
      2: FreeAndNil(FData);
    end;
    if (way > 2) and (FData <> nil) then FData.EnableControls;
    AssertEquals(Format('way %d: nothing to show', [way]), '', FOther.Text);
    FLeaving := nil;
  end;
end;

procedure TDBTypedTextTest.TestABlockRead;
var
  way: Integer;
begin
  for way := 0 to 1 do
  begin
    Show(ttBuf);
    TypeIn(FEdit, 'typed');
    FData.BlockReadSize := 1;
    FData.Next;
    if way = 0 then FEdit.EditingDone;
    FData.BlockReadSize := 0;
    FData.Edit;
    Leave(FEdit);
    AssertEquals(Format('way %d', [way]), '1n1 2n2 3n3 4n4 5n5 ', Names);
  end;
end;

{ The user types while the job is at it: goes on with a text, or begins one. The record of the job
  is not put in edit either. After a text that went nowhere the edit shows the record there is. }
procedure TDBTypedTextTest.TestTypingOnAfterTheMove;
var
  way: Integer;
  what: string;
  c: TUTF8Char;
begin
  for way := 0 to 5 do
  begin
    Show(ttBuf);
    what := Format('way %d', [way]);
    if way < 4 then TypeIn(FEdit, 'typed') else TypeIn(FOther, 'other');
    FData.DisableControls;
    try
      FData.Next;
      if Odd(way) then FData.Edit;
      if way in [2, 3] then
      begin
        FEdit.EditingDone;
        AssertEquals(what + ': it shows the job''s record', 'n4', FEdit.Text);
      end
      else
      begin
        c := 'x';
        TInputAccess(TWinControl(FEdit)).UTF8KeyPress(c);
      end;
      AssertEquals(what + ': the record is in edit', Odd(way), FData.State = dsEdit);
      FEdit.EditingDone;
      AssertEquals(what + ': what the job''s record has', 'n4', FData.FieldByName('Name').AsString);
      if Odd(way) then FData.Post;
    finally
      FData.EnableControls;
    end;
    AssertEquals(what, '1n1 2n2 3n3 4n4 5n5 ', Names);
  end;

  { in a new record that is gone, and the edit still shows it }
  Show(ttBuf);
  Enter(FEdit);
  FData.Append;
  FData.DisableControls;
  try
    FData.Cancel;
    FData.Edit;
    AssertEquals('setup: the last one', 5, FData.FieldByName('ID').AsInteger);
    TypeIn(FEdit, 'typed');
    FData.FieldByName('More').AsString := 'job';
    Leave(FEdit);
    FData.Post;
  finally
    FData.EnableControls;
  end;
  AssertEquals('the new one is gone', '1n1 2n2 3n3 4n4 5n5 ', Names);

  { and an edit nobody typed in stays as it is }
  Show(ttBuf);
  FData.Edit;
  FData.DisableControls;
  try
    FData.Next;
    FEdit.EditingDone;
    AssertEquals('untouched', 'n3', FEdit.Text);
  finally
    FData.EnableControls;
  end;
end;

{ It does not take the focus. It may disable the controls and write other fields first, and end the
  edit in any way there is. }
procedure TDBTypedTextTest.TestAButtonThatSaves;
var
  t: TTextTable;
  put, way: Integer;
  what, want: string;
begin
  for t := Low(TTextTable) to High(TTextTable) do
    for put := 0 to 3 do
      for way := 0 to 7 do
      begin
        Show(t);
        WriteStr(what, t, ', put ', put, ', way ', way);
        FNumber := 99;
        FData.OnNewRecord := @NumberIt;
        case put of
          1, 3: FData.Append;
          2: FData.Insert;
        end;
        if put = 3 then FData.FieldByName('More').AsString := 'before';
        TypeIn(FEdit, 'typed');
        if way < 6 then FData.DisableControls;
        try
          if way in [2, 3] then FData.FieldByName('More').AsString := 'saved';
          if way = 3 then FData.FieldByName('ID').AsInteger := 50;
          case way of
            0, 2: FEdit.EditingDone;
            4: Leave(FEdit);
            5: TFieldDataLink(FEdit.Perform(CM_GETDATALINK, 0, 0)).UpdateRecord;
            6: FData.UpdateRecord;
            7: ;
          else
            FForm.ActiveControl := nil;
            Leave(FEdit);
          end;
          FData.Post;
        finally
          if way < 6 then FData.EnableControls;
        end;
        want := 'typed';
        AssertEquals(what, want, FData.FieldByName('Name').AsString);
        if put = 0 then want := '1n1 2n2 3n3 4n4 5n5 ' else want := '';
        if put = 0 then
        begin
          want := StringReplace(want, '3n3', '3typed', []);
          if way = 3 then want := StringReplace(want, '3typed', '50typed', []);
          AssertEquals(what + ': nowhere else', want, Names);
        end;
        AssertEquals(what + ': once', 1,
          Length(Names) - Length(StringReplace(Names, 'typed', 'type', [rfReplaceAll])));
      end;
end;

{ A value that is gone speaks against a new record only when records were added, too. }
procedure TDBTypedTextTest.TestAButtonThatEmptiesAField;
var
  t: TTextTable;
  what: string;
begin
  for t := Low(TTextTable) to High(TTextTable) do
  begin
    Show(t);
    WriteStr(what, t);
    FData.Append;
    FData.FieldByName('ID').AsInteger := 100;
    FData.FieldByName('More').AsString := 'draft';
    TypeIn(FEdit, 'typed');
    FData.DisableControls;
    try
      FData.FieldByName('More').Clear;
      FEdit.EditingDone;
      FData.Post;
    finally
      FData.EnableControls;
    end;
    AssertEquals(what, '1n1 2n2 3n3 4n4 5n5 100typed ', Names);
  end;
end;

{ Next at the end of the table, and Append, post a new record in which something has been written,
  and so may the program, also one that has only its number from OnNewRecord. When it is in edit again
  the text is for it; but not for the job's record, which may be as new, nor for one with other
  values. }
procedure TDBTypedTextTest.TestANewRecordThatWasPosted;
var
  t: TTextTable;
  way: Integer;
  what: string;
begin
  for t := Low(TTextTable) to High(TTextTable) do
    for way := 0 to 7 do
    begin
      Show(t);
      WriteStr(what, t, ', way ', way);
      FNumber := 99;
      if way = 7 then FData.OnNewRecord := @NumberIt;
      FData.Append;
      if way < 6 then FData.FieldByName('ID').AsInteger := 100;
      TypeIn(FEdit, 'typed');
      FData.DisableControls;
      try
        if way = 5 then FData.FieldByName('More').AsString := 'job';
        FData.Post;
        case way of
          1: begin FData.First; FData.Last; end;
          2: FData.Prior;
          3: begin FData.Append; FData.FieldByName('ID').AsInteger := 101; FData.Post; end;
          4: begin FData.Append; FData.FieldByName('ID').AsInteger := 100; FData.Post; end;
        end;
        FData.Edit;
        FEdit.EditingDone;
        FData.Post;
      finally
        FData.EnableControls;
      end;
      case way of
        0, 1, 7: AssertEquals(what, '1n1 2n2 3n3 4n4 5n5 100typed ', Names);
        2, 5: AssertEquals(what, '1n1 2n2 3n3 4n4 5n5 100 ', Names);
        3: AssertEquals(what, '1n1 2n2 3n3 4n4 5n5 100 101 ', Names);
        4: AssertEquals(what, '1n1 2n2 3n3 4n4 5n5 100 100 ', Names);
      else
        AssertEquals(what, 0, Pos('typed', Names));
      end;
    end;
end;

{ A dialog that has the controls disabled all the while: Enter in the edit, its Apply button, and
  the user types on in the same edit. }
procedure TDBTypedTextTest.TestTwoTextsWithAPostBetween;
var
  new: Boolean;
  what: string;
begin
  for new := False to True do
  begin
    Show(ttBuf);
    WriteStr(what, 'new ', new);
    if new then
    begin
      FData.Append;
      FData.FieldByName('ID').AsInteger := 6;
    end
    else
      FData.Edit;
    FData.DisableControls;
    try
      TypeIn(FEdit, 'one');
      FEdit.EditingDone;
      FData.Post;
      FData.Edit;
      TypeIn(FEdit, 'two');
      FEdit.EditingDone;
      FData.Post;
    finally
      FData.EnableControls;
    end;
    if new then
      AssertEquals(what, '1n1 2n2 3n3 4n4 5n5 6two ', Names)
    else
      AssertEquals(what, '1n1 2n2 3two 4n4 5n5 ', Names);
  end;
end;

{ A shared table: a colleague adds a record while the user types in a new one, and a button that
  does not take the focus saves it. It has got more records then, and none of them is this one. The
  button may write first: into a record that was blank, or over what OnNewRecord put there. }
procedure TDBTypedTextTest.TestSomebodyElseAddsARecord;
var
  way: Integer;
  what: string;
begin
  for way := 0 to 7 do
  begin
    Show(ttDbf);
    what := Format('way %d', [way]);
    FNumber := 99;
    if way in [3, 4, 6, 7] then FData.OnNewRecord := @NumberIt;
    if way = 1 then FData.Insert else FData.Append;
    if way in [2, 7] then
    begin
      TypeIn(FOther, 'other');
      Leave(FOther);
    end;
    TypeIn(FEdit, 'typed');
    Colleague;
    AssertEquals(what + ': setup: one more', 6, FData.RecordCount);
    FData.DisableControls;
    try
      if way in [4, 5, 7] then FData.FieldByName('More').AsString := 'saved';
      if way in [6, 7] then FData.FieldByName('ID').AsInteger := 57;
      if way = 3 then Leave(FEdit) else FEdit.EditingDone;
      AssertEquals(what, 'typed', FData.FieldByName('Name').AsString);
      FData.Post;
    finally
      FData.EnableControls;
    end;
    AssertTrue(what + ': both are there',
      (Pos('typed', Names) > 0) and (Pos('77c', Names) > 0));
  end;
end;

{ A query reads its records in packets. Another control on it gets room for more, and it has got more
  records then. In the last way the controls are not disabled, and code empties a field. }
procedure TDBTypedTextTest.TestMoreRecordsAreRead;
var
  way, had: Integer;
  what: string;
  writes: Boolean;
  room: TDataLink;
  data: TDbPacketDataset;
begin
  room := TDataLink.Create;
  try
    for writes := False to True do
    for way := 0 to 4 do
    begin
      room.DataSource := nil;
      Drop;
      data := TDbPacketDataset.Create(nil);
      FData := data;
      data.FieldDefs.Add('ID', ftInteger);
      data.FieldDefs.Add('Name', ftString, 20);
      data.FieldDefs.Add('More', ftString, 20);
      data.Total := 60;
      data.PacketRecords := 10;
      data.Open;
      ShowEdits;
      room.BufferCount := 5;
      room.DataSource := FSrc;
      WriteStr(what, 'way ', way, ', the button writes ', writes);
      data.MoveBy(2);
      FNumber := 99;
      if Odd(way) or (way = 4) then data.OnNewRecord := @NumberIt;
      if way in [0, 1, 4] then data.Insert else data.Edit;
      TypeIn(FEdit, 'typed');
      had := data.RecordCount;
      room.BufferCount := 40;
      AssertTrue(what + ': setup: more were read', data.RecordCount > had);
      if way = 4 then data.FieldByName('ID').Clear else data.DisableControls;
      try
        if writes then
        begin
          data.FieldByName('ID').AsInteger := 57;
          data.FieldByName('More').AsString := 'saved';
        end;
        FEdit.EditingDone;
        AssertEquals(what, 'typed', data.FieldByName('Name').AsString);
        data.Post;
      finally
        if way <> 4 then data.EnableControls;
      end;
    end;
  finally
    room.Free;
  end;
end;

{ As ever: the controls are not disabled, and the text is saved -- also where a bookmark is not
  always written the same way, or where there is none. }
procedure TDBTypedTextTest.TestABookmarkWrittenAnotherWay;
var
  way: Integer;
begin
  for way := 0 to 3 do
  begin
    if Odd(way) then
    begin
      Show(ttMem);
      TDbMemDataset(FData).BeRestless;
    end
    else
    begin
      Show(ttBuf);
      FreeAndNil(FForm);
      FreeAndNil(FSrc);
      TBookmarkCounter(FData).HaveNoBookmarks;
      ShowEdits;
      AssertTrue('setup: none', FData.GetBookmark = nil);
    end;
    if way > 1 then
    begin
      FData.Append;
      FData.FieldByName('ID').AsInteger := 6;
    end;
    TypeIn(FEdit, 'typed');
    FEdit.EditingDone;
    AssertEquals(Format('way %d', [way]), 'typed', FData.FieldByName('Name').AsString);
    FData.Post;
  end;
end;

{ The first character comes when the controls are disabled already. The edit shows what the field
  holds, from OnNewRecord or written by code. Or the record was posted, and is in edit again. }
procedure TDBTypedTextTest.TestATextBegunInANewRecord;
var
  way: Integer;
begin
  for way := 0 to 3 do
  begin
    Show(ttBuf);
    FNumber := 99;
    FNewName := 'new';
    FData.OnNewRecord := @NumberIt;
    Enter(FEdit);
    FData.Append;
    if Odd(way) then FData.FieldByName('Name').AsString := 'by code';
    FData.DisableControls;
    try
      if way > 1 then
      begin
        FData.Post;
        FData.Edit;
      end;
      TypeIn(FEdit, 'typed');
      Leave(FEdit);
      FData.Post;
    finally
      FData.EnableControls;
    end;
    AssertEquals(Format('way %d', [way]), '1n1 2n2 3n3 4n4 5n5 100typed ', Names);
  end;
end;

{ The edit reads the field again when it is entered, on Esc, and when a change that no key gate sees
  is refused, a paste say: what is typed then is for the record it shows, whether anybody was told
  of it or not. }
procedure TDBTypedTextTest.TestATextForTheRecordThatIsShown;
var
  way: Integer;
begin
  for way := 0 to 2 do
  begin
    Show(ttBuf);
    if way = 2 then Enter(FEdit);
    if way = 1 then TypeIn(FEdit, 'first') else FData.Edit;
    FData.DisableControls;
    try
      FData.Next;
      FData.Edit;
      case way of
        0: Enter(FEdit);
        1:
          begin
            FKey := VK_ESCAPE;
            TInputAccess(TWinControl(FEdit)).KeyDown(FKey, []);
          end;
        2: FEdit.Text := 'pasted';
      end;
      AssertEquals('setup: the record it shows', 'n4', FEdit.Text);
      TypeIn(FEdit, 'typed');
      Leave(FEdit);
      FData.Post;
    finally
      FData.EnableControls;
    end;
    AssertEquals(Format('way %d', [way]), '1n1 2n2 3n3 4typed 5n5 ', Names);
  end;
end;

{ An exception from the field: the text stays in the edit, and once it is corrected it is written,
  also when the controls were disabled meanwhile. }
procedure TDBTypedTextTest.TestTheFieldRefusesIt;
var
  dark, moved: Boolean;
  what: string;
begin
  for dark := False to True do
    for moved := False to dark do
    begin
      Show(ttBuf);
      WriteStr(what, 'dark ', dark, ', moved ', moved);
      FRefuse := 'typed';
      FData.FieldByName('Name').OnValidate := @RefuseIt;
      TypeIn(FEdit, 'typed');
      try
        FEdit.EditingDone;
        Fail(what + ': setup: refused');
      except
        on EDatabaseError do ;
      end;
      AssertEquals(what + ': it stays', 'typed', FEdit.Text);
      if dark then FData.DisableControls;
      try
        if moved then
        begin
          FData.Next;
          FData.Edit;
        end;
        TypeIn(FEdit, 'right');
        FEdit.EditingDone;
        FData.Post;
      finally
        if dark then FData.EnableControls;
      end;
      if moved then
        AssertEquals(what, '1n1 2n2 3n3 4n4 5n5 ', Names)
      else
        AssertEquals(what, '1n1 2n2 3right 4n4 5n5 ', Names);
    end;
end;

{ OnSetText and OnGetText: what the edit shows is not what the field holds. }
procedure TDBTypedTextTest.TestTheFieldHasItsOwnSay;
var
  way: Integer;
begin
  for way := 0 to 2 do
  begin
    Show(ttBuf);
    FData.FieldByName('Name').OnSetText := @SetInCapitals;
    TypeIn(FEdit, 'one');
    FEdit.EditingDone;
    if way > 0 then FData.DisableControls;
    try
      if way = 2 then FData.FieldByName('More').AsString := 'job';
      TypeIn(FEdit, 'two');
      FEdit.EditingDone;
      FData.Post;
    finally
      if way > 0 then FData.EnableControls;
    end;
    AssertEquals(Format('way %d', [way]), '1n1 2n2 3TWO 4n4 5n5 ', Names);
  end;
end;

procedure TDBTypedTextTest.TestTwoEditsOnOneField;
var
  dark: Boolean;
  what: string;
begin
  for dark := False to True do
  begin
    Show(ttBuf);
    WriteStr(what, 'dark ', dark);
    FOther.DataField := 'Name';
    TypeIn(FEdit, 'one');
    if dark then FData.DisableControls;
    try
      Leave(FEdit);
      Enter(FOther);
      AssertEquals(what + ': the other one shows it', 'one', FOther.Text);
      TypeIn(FOther, 'two');
      Leave(FOther);
      Enter(FEdit);
      AssertEquals(what + ': and this one', 'two', FEdit.Text);
      TypeIn(FEdit, 'three');
      Leave(FEdit);
      FData.Post;
    finally
      if dark then FData.EnableControls;
    end;
    AssertEquals(what, '1n1 2n2 3three 4n4 5n5 ', Names);
  end;
end;

{ What does not take the dataset to another record while somebody types: another control writes its
  field, code writes one, a field is shown another way. And a job that goes round and comes back, or
  deletes another record on the way. }
procedure TDBTypedTextTest.TestNothingElseCountsAsAMove;
var
  way: Integer;
  want: string;
  c: TUTF8Char;
begin
  for way := 0 to 7 do
  begin
    Show(ttBuf);
    if way = 7 then TypeIn(FEdit, 'typ') else TypeIn(FEdit, 'typed');
    if way > 1 then FData.DisableControls;
    try
      case way of
        7:    { the user types on meanwhile }
          begin
            FData.Next;
            c := 'e';
            TInputAccess(TWinControl(FEdit)).UTF8KeyPress(c);
            FData.Prior;
            FData.Edit;
            c := 'd';
            TInputAccess(TWinControl(FEdit)).UTF8KeyPress(c);
          end;
        0, 2: begin TypeIn(FOther, 'other'); Leave(FOther); end;
        1, 3: FData.FieldByName('ID').AsInteger := 3;
        4: FData.FieldByName('More').DisplayWidth := 9;
        5, 6:
          begin
            FData.First;
            while not FData.EOF do FData.Next;
            if way = 6 then FData.Delete;
            FData.Locate('ID', 3, []);
            FData.Edit;
          end;
      end;
      Leave(FEdit);
      FData.Post;
    finally
      if way > 1 then FData.EnableControls;
    end;
    want := '1n1 2n2 3typed 4n4 5n5 ';
    if way = 6 then want := '1n1 2n2 3typed 4n4 ';
    AssertEquals(Format('way %d', [way]), want, Names);
  end;
end;

{ Nothing to change, and no record it could be on. }
{ The record is noted by the values of its fields. A TJSONDataSet raises for a date that is not written
  as it expects, and nothing need show that field. }
procedure TDBTypedTextTest.TestAFieldThatCannotBeRead;
var
  table: TJSONDataSet;
  raised: Boolean;
begin
  Drop;
  table := TJSONDataSet.Create(nil);
  FData := table;
  table.FieldDefs.Add('ID', ftInteger);
  table.FieldDefs.Add('Name', ftString, 20);
  table.FieldDefs.Add('More', ftString, 20);
  table.FieldDefs.Add('At', ftDateTime);
  table.Rows := TJSONArray.Create([
    TJSONObject.Create(['ID', 1, 'Name', 'n1', 'More', 'm1', 'At', '2026-12-28T10:00:00']),
    TJSONObject.Create(['ID', 2, 'Name', 'n2', 'More', 'm2', 'At', 'some day'])]);
  table.Open;
  raised := False;
  try
    table.FieldByName('At').AsString;
  except
    on E: EConvertError do raised := True;
  end;
  AssertTrue('setup: the date cannot be read', raised);
  ShowEdits;
  Enter(FEdit);
  TypeIn(FEdit, 'typed');
  Leave(FEdit);
  table.Post;
  AssertEquals('typed', table.FieldByName('Name').AsString);
  table.Next;
  AssertEquals('and nowhere else', 'n2', table.FieldByName('Name').AsString);
end;

procedure TDBTypedTextTest.TestALinkWithoutADataset;
var
  link: TTyDBFieldLink;
begin
  link := TTyDBFieldLink.Create;
  try
    AssertFalse('nothing begins', link.BeginChange);
    AssertFalse('on no record', link.IsOnItsRecord);
    link.UpdateRecord;
    link.Reset;
  finally
    link.Free;
  end;
end;

procedure TDBTypedTextTest.TestBookmarksAreTakenForAnEditOnly;
var
  data: TBookmarkCounter;
  memo: TTyDBMemo;
  i, one: Integer;
  c: TUTF8Char;
begin
  Show(ttBuf);
  data := TBookmarkCounter(FData);
  FEdit.DataSource := nil;
  FOther.DataSource := nil;
  data.Asked := 0;
  for i := 1 to 3 do begin data.First; data.Last; end;
  one := data.Asked;                { the dataset's own }
  FEdit.DataSource := FSrc;
  FOther.DataSource := FSrc;
  data.Asked := 0;
  for i := 1 to 3 do begin data.First; data.Last; end;
  AssertEquals('browsing', one, data.Asked);
  TypeIn(FEdit, 't');
  one := data.Asked;
  for i := 1 to 10 do TypeIn(FEdit, StringOfChar('t', i));
  AssertEquals('typing on', one, data.Asked);
  { a memo is not read once more for it }
  data.Post;
  memo := TTyDBMemo.Create(FForm);
  memo.Parent := FForm;
  memo.DataField := 'Note';
  memo.DataSource := FSrc;
  TInputAccess(TWinControl(memo)).DoEnter;
  data.BlobsRead := 0;
  c := 'x';
  TInputAccess(TWinControl(memo)).UTF8KeyPress(c);
  AssertTrue('setup: in edit', data.State = dsEdit);
  AssertEquals('the memo', 0, data.BlobsRead);
end;

initialization
  RegisterTest(TDBTypedTextTest);
  RegisterTest(TDBEditTest);
  RegisterTest(TDBMaskEditTest);
  RegisterTest(TDBMemoTest);
  RegisterTest(TDBTextTest);
end.
