unit test.db.richedit;
{$mode objfpc}{$H+}

{ #468: TTyDBRichEdit, VCL's TDBRichEdit on TTyRichEdit, in the shape of TTyDBMemo.

  The shared C1-C8 run of test.db.edits against the fixture's Note field (a memo holding plain
  text), and what only a rich document in a field has: RTF in and out, PlainText, a wide memo,
  a binary blob, AutoDisplay's stand-in, the keys that ask first, and a change no key gate sees
  being taken back a turn of the message loop later. A document is compared by its text and,
  for what is written, by the RTF signature and the text read back -- never by RTF bytes. }

interface

uses
  Classes, SysUtils, Controls, Forms, LCLType, DB, BufDataset, fpcunit, testregistry,
  dbfixtures, test.db.edits, tyControls.RichEdit, tyControls.DB.RichEdit;

type
  TDBRichEditTest = class(TDBControlTestBase)
  protected
    function NewControl: TControl; override;
    function FieldName: string; override;
    function Shown: string; override;
    function ExpectedShown(ARow: Integer): string; override;
    function OtherFieldName: string; override;
    function OtherShown: string; override;
    procedure UserEdit; override;
    { A change no key gate sees: the selection replaced from code (as a menu's Paste does). A
      refused one is taken back once the loop turns, so the loop turns here. }
    procedure UserEditUnguarded; override;
    procedure Commit; override;
    procedure AssertFieldHoldsEdit; override;
    function Rich: TTyDBRichEdit;
    procedure PutNote(const AText: string);
    { The text a rich edit shows for RTF (or text) ARtf. }
    function TextOf(const ARtf: string): string;
  published
    procedure TestRtfInTheFieldIsShownFormatted;
    procedure TestAnEditIsWrittenAsRtf;
    procedure TestPlainTextWritesText;
    procedure TestPlainTextStaysTheApplications;
    procedure TestABinaryBlobHoldsTheRtf;
    procedure TestAWideMemoKeepsItsCharacters;
    procedure TestAStringFieldIsPlainText;
    procedure TestAutoDisplayOffShowsTheLabelUntilEnter;
    procedure TestDoubleClickLoadsTheStandIn;
    procedure TestNothingIsTypedIntoTheStandIn;
    procedure TestEditKeysAreDroppedWhenNotEditable;
    procedure TestARefusedChangeIsTakenBackAfterTheLoop;
    procedure TestACodeChangeOnAnEditableFieldIsAnEdit;
    procedure TestEmptyDocumentWritesNull;
    procedure TestTypeKeyFallsBackToTheRichEdit;
    { #535 }
    procedure TestFieldContentIsNotOfferedToRegisteredFormats;
    procedure TestClipboardKeysAHandlerTakesStartNoEdit;
    procedure TestEnterOnTheStandInGoesToTheFormWithoutWantReturns;
    procedure TestAbortingBeforeEditAfterAChange;
    procedure TestUndoWithNothingToUndo;
    procedure TestARefusedCutIsTakenBack;
    procedure TestAChangeOnAReadOnlyDatasetIsTakenBack;
    procedure TestTabInATableStartsNoEdit;
  end;

implementation

uses
  TypInfo, tyControls.Base, tyControls.RichEdit.Builder, tyControls.RichEdit.Formats;

type
  TRichInput = class(TWinControl);

  { An application's format that claims any content starting with '<html' (as the example's
    HTML handler does) and shows it as one word. }
  THtmlLikeFormat = class(TTyRichFormatHandler)
  public
    class function Name: string; override;
    class function Extensions: string; override;
    class function Sniff(const AHead: TBytes; const AFileName: string): TTyRichSniff; override;
    procedure Load(AStream: TStream; ABuilder: TTyRichBuilder;
      AContext: TTyRichFormatContext); override;
  end;

  TAborter = class
    procedure BeforeEdit(DataSet: TDataSet);
  end;

  TClipboardTaker = class
    Calls: Integer;
    procedure Take(Sender: TObject; var AHandled: Boolean);
  end;

class function THtmlLikeFormat.Name: string;
begin
  Result := 'test-html535';
end;

class function THtmlLikeFormat.Extensions: string;
begin
  Result := '.html535';
end;

class function THtmlLikeFormat.Sniff(const AHead: TBytes; const AFileName: string): TTyRichSniff;
begin
  if (Length(AHead) >= 5) and (AHead[0] = Ord('<')) and (AHead[1] = Ord('h')) then
    Result := rsnYes
  else
    Result := rsnNo;
end;

procedure THtmlLikeFormat.Load(AStream: TStream; ABuilder: TTyRichBuilder;
  AContext: TTyRichFormatContext);
begin
  ABuilder.Text('RENDERED');
end;

procedure TClipboardTaker.Take(Sender: TObject; var AHandled: Boolean);
begin
  Inc(Calls);
  AHandled := True;
end;

const
  CRtfBold = '{\rtf1\ansi\deff0{\fonttbl{\f0 Arial;}}\f0\fs20 Plain \b Bold\b0  end\par}';

function TDBRichEditTest.NewControl: TControl;
begin
  Result := TTyDBRichEdit.Create(FForm);
end;

function TDBRichEditTest.Rich: TTyDBRichEdit;
begin
  Result := TTyDBRichEdit(FCtl);
end;

function TDBRichEditTest.FieldName: string;
begin
  Result := 'Note';
end;

function TDBRichEditTest.Shown: string;
begin
  Rich.FinishLoading;
  Result := Rich.Text;
end;

function TDBRichEditTest.ExpectedShown(ARow: Integer): string;
begin
  if ARow <= 2 then Result := CFixNotes[ARow] else Result := '';
end;

function TDBRichEditTest.OtherFieldName: string;
begin
  Result := 'Name';
end;

function TDBRichEditTest.OtherShown: string;
begin
  Result := CFixNames[1];
end;

procedure TDBRichEditTest.UserEdit;
begin
  EnterControl;
  Rich.FinishLoading;
  Key(VK_A, [ssModifier]);
  TypeText('Zed');
end;

procedure TDBRichEditTest.UserEditUnguarded;
begin
  Rich.FinishLoading;
  Rich.SelectAll;
  Rich.SelText := 'Pasted';
  Application.ProcessMessages;   // the turn of the loop a refused change is taken back in
end;

procedure TDBRichEditTest.Commit;
begin
  Rich.EditingDone;
end;

function TDBRichEditTest.TextOf(const ARtf: string): string;
var
  r: TTyRichEdit;
  ss: TStringStream;
begin
  r := TTyRichEdit.Create(nil);
  ss := TStringStream.Create(ARtf);
  try
    r.LoadFromStream(ss, rfAuto);
    r.FinishLoading;
    Result := r.Text;
  finally
    ss.Free;
    r.Free;
  end;
end;

procedure TDBRichEditTest.AssertFieldHoldsEdit;
begin
  AssertEquals('RTF in the field', '{\rtf', Copy(BoundField.AsString, 1, 5));
  AssertEquals('and the RTF says Zed', 'Zed', TextOf(BoundField.AsString));
end;

procedure TDBRichEditTest.PutNote(const AText: string);
begin
  FFix.DS.Edit;
  FFix.DS.FieldByName('Note').AsString := AText;
  FFix.DS.Post;
end;

{ ------------------------------------------------------------------ the field --------- }

procedure TDBRichEditTest.TestRtfInTheFieldIsShownFormatted;
begin
  PutNote(CRtfBold);
  Bind('Note');
  AssertEquals('the RTF''s text', 'Plain Bold end', Shown);
  AssertFalse('a rich document', Rich.PlainText);
  AssertBrowsing('reading RTF');
end;

procedure TDBRichEditTest.TestAnEditIsWrittenAsRtf;
begin
  PutNote(CRtfBold);
  Bind('Note');
  EnterControl;
  Rich.FinishLoading;
  Rich.SelStart := 0;
  Rich.SelLength := 0;
  TypeText('A');
  AssertTrue('an edit', FFix.DS.State = dsEdit);
  Commit;
  AssertEquals('RTF written', '{\rtf', Copy(BoundField.AsString, 1, 5));
  AssertEquals('with the typed letter', 'APlain Bold end', TextOf(BoundField.AsString));
end;

procedure TDBRichEditTest.TestPlainTextWritesText;
begin
  Rich.PlainText := True;
  Bind('Note');
  UserEdit;
  Commit;
  AssertEquals('plain text, as it was typed', 'Zed', BoundField.AsString);
end;

procedure TDBRichEditTest.TestPlainTextStaysTheApplications;
begin
  Bind('Note');   // row 1: plain text in the field
  AssertFalse('a text field read does not make the document plain', Rich.PlainText);
  PutNote(CRtfBold);
  Rich.PlainText := True;
  GoRow(2);
  GoRow(1);
  AssertTrue('nor does an RTF field make it rich', Rich.PlainText);
  AssertEquals('read as text, the RTF shows as it is', CRtfBold, Shown);
end;

procedure TDBRichEditTest.TestABinaryBlobHoldsTheRtf;
var
  ms: TStringStream;
begin
  ms := TStringStream.Create(CRtfBold);
  try
    FFix.DS.Edit;
    TBlobField(FFix.DS.FieldByName('Pic')).LoadFromStream(ms);
    FFix.DS.Post;
  finally
    ms.Free;
  end;
  Bind('Pic');
  AssertEquals('the blob''s RTF', 'Plain Bold end', Shown);
  UserEdit;
  Commit;
  AssertEquals('written back as RTF bytes', '{\rtf',
    Copy(FFix.DS.FieldByName('Pic').AsString, 1, 5));
  AssertEquals('Zed', TextOf(FFix.DS.FieldByName('Pic').AsString));
end;

procedure TDBRichEditTest.TestAWideMemoKeepsItsCharacters;
const
  CChinese = #$E4#$BD#$A0#$E5#$A5#$BD;   // 你好, UTF-8
var
  ds: TBufDataset;
  src: TDataSource;
begin
  ds := TBufDataset.Create(nil);
  src := TDataSource.Create(nil);
  try
    ds.FieldDefs.Add('W', ftWideMemo);
    ds.CreateDataset;
    ds.Append;
    ds.FieldByName('W').AsString := CChinese;
    ds.Post;
    src.DataSet := ds;
    Rich.DataField := 'W';
    Rich.DataSource := src;
    AssertEquals('its characters', CChinese, Shown);
    EnterControl;
    Rich.FinishLoading;
    Rich.SelStart := 2;
    Rich.SelLength := 0;
    TypeText('!');
    Commit;
    ds.Post;
    AssertEquals('RTF in the wide memo', '{\rtf', Copy(ds.FieldByName('W').AsString, 1, 5));
    AssertEquals('and the characters in it', CChinese + '!', TextOf(ds.FieldByName('W').AsString));
  finally
    Rich.DataSource := nil;
    src.Free;
    ds.Free;
  end;
end;

procedure TDBRichEditTest.TestAStringFieldIsPlainText;
begin
  Bind('Name');
  AssertEquals(CFixNames[1], Shown);
  EnterControl;
  Key(VK_A, [ssModifier]);
  TypeText('Eve');
  Commit;
  AssertEquals('the text, no RTF', 'Eve', FFix.DS.FieldByName('Name').AsString);
end;

{ ------------------------------------------------------------------ AutoDisplay ------- }

procedure TDBRichEditTest.TestAutoDisplayOffShowsTheLabelUntilEnter;
begin
  Rich.AutoDisplay := False;
  Bind('Note');
  AssertEquals('the stand-in', '(Note)', Shown);
  AssertFalse('not loaded', Rich.MemoLoaded);
  GoRow(2);
  AssertEquals('another row, the stand-in again', '(Note)', Shown);
  EnterControl;
  Key(VK_RETURN);
  AssertTrue('Enter loads it', Rich.MemoLoaded);
  AssertEquals(CFixNotes[2], Shown);
  AssertBrowsing('loading on Enter');
  TypeText('!');
  AssertTrue('loaded, it can be edited', FFix.DS.State = dsEdit);
end;

procedure TDBRichEditTest.TestDoubleClickLoadsTheStandIn;
begin
  Rich.AutoDisplay := False;
  Bind('Note');
  TRichInput(FCtl).DblClick;
  AssertEquals(CFixNotes[1], Shown);
end;

procedure TDBRichEditTest.TestNothingIsTypedIntoTheStandIn;
begin
  Rich.AutoDisplay := False;
  Bind('Note');
  EnterControl;
  TypeText('x');
  Key(VK_BACK);
  AssertEquals('the stand-in is untouched', '(Note)', Shown);
  UserEditUnguarded;
  AssertEquals('a change from elsewhere is taken back', '(Note)', Shown);
  AssertBrowsing('typing into the stand-in');
  Rich.EditingDone;
  AssertEquals('and nothing is written', CFixNotes[1], BoundField.AsString);
end;

{ ------------------------------------------------------------------ refusals ---------- }

procedure TDBRichEditTest.TestEditKeysAreDroppedWhenNotEditable;
const
  CKeys: array[0..3] of Word = (VK_RETURN, VK_BACK, VK_DELETE, VK_TAB);
var
  i: Integer;
begin
  FFix.Src.AutoEdit := False;
  Rich.WantTabs := True;
  Bind('Note');
  EnterControl;
  Rich.FinishLoading;
  Rich.SelStart := 5;
  Rich.SelLength := 0;
  for i := 0 to High(CKeys) do
  begin
    Key(CKeys[i]);
    AssertEquals('no change', CFixNotes[1], Shown);
  end;
  Key(VK_X, [ssModifier]);
  Key(VK_Z, [ssModifier]);
  AssertEquals('no cut, no undo', CFixNotes[1], Shown);
  AssertEquals('the caret where it was', 5, Rich.SelStart);
  AssertBrowsing('editing keys without AutoEdit');
end;

procedure TDBRichEditTest.TestARefusedChangeIsTakenBackAfterTheLoop;
begin
  FFix.Src.AutoEdit := False;
  Bind('Note');
  Rich.FinishLoading;
  Rich.SelectAll;
  Rich.SelText := 'Nope';
  AssertEquals('for now', 'Nope', Rich.Text);
  Application.ProcessMessages;
  AssertEquals('the field again', CFixNotes[1], Shown);
  AssertBrowsing('a refused change');
end;

procedure TDBRichEditTest.TestACodeChangeOnAnEditableFieldIsAnEdit;
begin
  Bind('Note');
  Rich.FinishLoading;
  Rich.SelectAll;
  Rich.SelText := 'Zed';
  AssertTrue('an edit', FFix.DS.State = dsEdit);
  Commit;
  AssertFieldHoldsEdit;
end;

procedure TDBRichEditTest.TestEmptyDocumentWritesNull;
begin
  Bind('Note');
  EnterControl;
  Rich.FinishLoading;
  Key(VK_A, [ssModifier]);
  Key(VK_DELETE);
  AssertEquals('empty', '', Shown);
  Commit;
  AssertTrue('the field is not left with an empty document''s RTF',
    (BoundField.AsString = '') or (TextOf(BoundField.AsString) = ''));
end;

procedure TDBRichEditTest.TestTypeKeyFallsBackToTheRichEdit;
var
  s: ITyStyleable;
begin
  AssertTrue('styleable', Supports(FCtl, ITyStyleable, s));
  AssertEquals('its own key', 'TyDBRichEdit', s.GetStyleTypeKey);
  s := nil;
end;

{ ------------------------------------------------------------------ #535 -------------- }

procedure TDBRichEditTest.TestFieldContentIsNotOfferedToRegisteredFormats;
const
  CSource = '<html><body>Hi</body></html>';
var
  info: PPropInfo;
begin
  TyRegisterRichFormat(THtmlLikeFormat);
  try
    AssertFalse('a data-bound editor shows what the field holds', Rich.CustomFormats);
    info := GetPropInfo(Rich, 'CustomFormats');
    AssertEquals('the declared default is the constructor''s', 0, info^.Default);
    PutNote(CSource);
    Bind('Note');
    AssertEquals('HTML source in a memo is shown as source', CSource, Shown);
    Rich.CustomFormats := True;
    GoRow(2);
    GoRow(1);
    AssertEquals('a form that turns it on still gets the handler', 'RENDERED', Shown);
  finally
    TyUnregisterRichFormat(THtmlLikeFormat);
  end;
end;

procedure TDBRichEditTest.TestClipboardKeysAHandlerTakesStartNoEdit;
var
  taker: TClipboardTaker;
begin
  taker := TClipboardTaker.Create;
  try
    Rich.OnCut := @taker.Take;
    Rich.OnPaste := @taker.Take;
    Bind('Note');
    EnterControl;
    Rich.FinishLoading;
    Rich.SelStart := 0;
    Rich.SelLength := 3;
    Key(VK_X, [ssModifier]);
    AssertEquals('OnCut ran', 1, taker.Calls);
    AssertBrowsing('Ctrl+X taken by OnCut');
    Key(VK_DELETE, [ssShift]);
    AssertEquals('OnCut ran for Shift+Delete', 2, taker.Calls);
    AssertBrowsing('Shift+Delete taken by OnCut');
    Key(VK_V, [ssModifier]);
    AssertEquals('OnPaste ran', 3, taker.Calls);
    AssertBrowsing('Ctrl+V taken by OnPaste');
    Key(VK_INSERT, [ssShift]);
    AssertEquals('OnPaste ran for Shift+Insert', 4, taker.Calls);
    AssertBrowsing('Shift+Insert taken by OnPaste');
    AssertEquals('nothing changed', CFixNotes[1], Shown);
    { Without a handler the cut changes the text, and that is an edit. }
    Rich.OnCut := nil;
    Rich.SelStart := 0;
    Rich.SelLength := 3;
    Key(VK_X, [ssModifier]);
    AssertEquals('the cut happened', Copy(CFixNotes[1], 4, MaxInt), Shown);
    AssertTrue('and the record is edited', FFix.DS.State = dsEdit);
  finally
    Rich.OnCut := nil;
    Rich.OnPaste := nil;
    taker.Free;
  end;
end;

procedure TDBRichEditTest.TestEnterOnTheStandInGoesToTheFormWithoutWantReturns;
var
  k: Word;
begin
  Rich.AutoDisplay := False;
  Rich.WantReturns := False;
  Bind('Note');
  EnterControl;
  k := VK_RETURN;
  TRichInput(FCtl).KeyDown(k, []);
  AssertEquals('Enter is left for the form', VK_RETURN, k);
  AssertFalse('and the stand-in stays', Rich.MemoLoaded);
  Rich.WantReturns := True;
  k := VK_RETURN;
  TRichInput(FCtl).KeyDown(k, []);
  AssertTrue('with WantReturns Enter loads it', Rich.MemoLoaded);
end;

procedure TAborter.BeforeEdit(DataSet: TDataSet);
begin
  Abort;
end;

procedure TDBRichEditTest.TestAbortingBeforeEditAfterAChange;
var
  ab: TAborter;
  raised: string;
begin
  ab := TAborter.Create;
  try
    Bind('Note');
    EnterControl;
    Rich.FinishLoading;
    FFix.DS.BeforeEdit := @ab.BeforeEdit;
    raised := '';
    try
      Rich.SelectAll;
      Rich.SelText := 'Pasted';   // what a Ctrl+V does once the key gate only asked
    except
      on X: Exception do raised := X.ClassName;
    end;
    Application.ProcessMessages;
    Application.ProcessMessages;
    AssertBrowsing('aborted edit');
    AssertEquals('the refused change is taken back (raised '+raised+')', CFixNotes[1], Shown);
  finally
    FFix.DS.BeforeEdit := nil;
    ab.Free;
  end;
end;

procedure TDBRichEditTest.TestUndoWithNothingToUndo;
begin
  Bind('Note');
  EnterControl;
  Rich.FinishLoading;
  Key(VK_Z, [ssModifier]);
  AssertBrowsing('Ctrl+Z with nothing to undo');
  Key(VK_Y, [ssModifier]);
  AssertBrowsing('Ctrl+Y with nothing to redo');
  AssertEquals(CFixNotes[1], Shown);
end;

procedure TDBRichEditTest.TestARefusedCutIsTakenBack;
var
  ab: TAborter;
begin
  ab := TAborter.Create;
  try
    Bind('Note');
    EnterControl;
    Rich.FinishLoading;
    { A cut the record refuses after it was made. }
    FFix.DS.BeforeEdit := @ab.BeforeEdit;
    Rich.SelStart := 0;
    Rich.SelLength := 6;
    try
      Rich.CutToClipboard;
    except
      on X: Exception do Fail('the cut raised ' + X.ClassName);
    end;
    Application.ProcessMessages;
    AssertBrowsing('refused cut');
    AssertEquals('the cut is taken back', CFixNotes[1], Shown);
  finally
    FFix.DS.BeforeEdit := nil;
    ab.Free;
  end;
end;

procedure TDBRichEditTest.TestAChangeOnAReadOnlyDatasetIsTakenBack;
begin
  Bind('Note');
  Rich.FinishLoading;
  FFix.DS.ReadOnly := True;
  try
    Rich.SelectAll;
    Rich.SelText := 'Pasted';
    Application.ProcessMessages;
    AssertBrowsing('read-only dataset');
    AssertEquals(CFixNotes[1], Shown);
  finally
    FFix.DS.ReadOnly := False;
  end;
end;

procedure TDBRichEditTest.TestTabInATableStartsNoEdit;
begin
  PutNote('{\rtf1\ansi\deff0{\fonttbl{\f0 Arial;}}\f0\fs20\trowd\cellx1500\cellx3000 A\cell B\cell\row\pard Tail\par}');
  Rich.WantTabs := True;
  Bind('Note');
  EnterControl;
  Rich.FinishLoading;
  Rich.SelStart := 0;
  Rich.SelLength := 0;
  Key(VK_TAB);
  AssertBrowsing('Tab moving to the next cell');
  AssertTrue('it moved', Rich.SelStart > 0);
end;

initialization
  RegisterTest(TDBRichEditTest);
end.
