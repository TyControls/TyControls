unit test.wordpad;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, uwordpadsession, tyControls.RichEdit;

type
  TWordpadTest = class(TTestCase)
  private
    Dir, Doc: string;
    S: TWordpadSession;
    R: TTyRichEdit;
    FAnswer, FCopyWhenAsked: Boolean;
    FAsked: Integer;
    FNow: TDateTime;
    function TestClock: TDateTime;
    procedure WriteDoc(const AText: string);
    function Ask(const AQuestion: string; ADefaultYes: Boolean): Boolean;
    function Files: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ChangedAndMissingFile;
    procedure ConflictDuringSave;
    procedure RecoveryIsPrivateUntilExit;
    procedure TruncatedRecoveryKeepsCurrentDocument;
    procedure SettingsAndHistory;
    procedure LossySaveAsksForEveryFormatButRtf;
    procedure DefaultsReadAndWriteNothing;
    procedure EndSessionKeepsAFinalCopy;
    procedure EndSessionAsksWithoutRecovery;
    procedure EndSessionWithoutChanges;
    procedure ForgetMissingRecentFile;
    procedure DefaultsStillApplyTheDefaults;
    procedure CloseAfterACancelledEndAsksAgain;
    procedure LossyQuestionReachesTheOwnFile;
  end;

implementation

uses
  DateUtils, tyControls.RichEdit.Formats, umarkdown, uhtmlformat;

type
  { A format an application adds, saying nothing about what it keeps. }
  TCsvFormat = class(TTyRichFormatHandler)
  public
    class function Name: string; override;
    class function Extensions: string; override;
  end;

  { One that says it keeps everything. }
  TFullFormat = class(TCsvFormat)
  public
    class function Name: string; override;
    class function Lossless: Boolean; override;
  end;

class function TCsvFormat.Name: string;
begin
  Result := 'csv';
end;

class function TCsvFormat.Extensions: string;
begin
  Result := '.csv';
end;

class function TFullFormat.Name: string;
begin
  Result := 'full';
end;

class function TFullFormat.Lossless: Boolean;
begin
  Result := True;
end;

function TWordpadTest.TestClock: TDateTime;
begin
  Result := FNow;
end;

function TWordpadTest.Ask(const AQuestion: string; ADefaultYes: Boolean): Boolean;
begin
  AssertTrue('a question', AQuestion <> '');
  Inc(FAsked);
  FCopyWhenAsked := Pos('draft-', Files) > 0;
  Result := FAnswer;
end;

{ The names, sizes and times of the files in Dir. }
function TWordpadTest.Files: string;
var
  sr: TSearchRec;
  names: TStringList;
begin
  names := TStringList.Create;
  try
    if FindFirst(Dir + '*', faAnyFile, sr) = 0 then
    try
      repeat
        if sr.Attr and faDirectory = 0 then
          names.Add(Format('%s %d %d', [sr.Name, sr.Size, sr.Time]));
      until FindNext(sr) <> 0;
    finally
      FindClose(sr);
    end;
    names.Sort;
    Result := names.Text;
  finally
    names.Free;
  end;
end;

procedure TWordpadTest.WriteDoc(const AText: string);
var
  f: TFileStream;
begin
  f := TFileStream.Create(Doc, fmCreate);
  try
    f.WriteBuffer(AText[1], Length(AText));
  finally
    f.Free;
  end;
end;

procedure TWordpadTest.SetUp;
var
  g: TGUID;
begin
  CreateGUID(g);
  Dir := IncludeTrailingPathDelimiter(GetTempDir(False)) + GUIDToString(g) + PathDelim;
  ForceDirectories(Dir);
  Doc := Dir + 'work.txt';
  S := TWordpadSession.Create(Dir);
  R := TTyRichEdit.Create(nil);
end;

procedure TWordpadTest.TearDown;
var
  sr: TSearchRec;
begin
  R.Free;
  S.Free;
  if FindFirst(Dir + '*', faAnyFile, sr) = 0 then
  try
    repeat
      if sr.Attr and faDirectory = 0 then DeleteFile(Dir + sr.Name);
    until FindNext(sr) <> 0;
  finally
    FindClose(sr);
  end;
  RemoveDir(Dir);
end;

procedure TWordpadTest.ChangedAndMissingFile;
var
  v: string;
begin
  WriteDoc('one');
  v := FileRevision(Doc);
  AssertTrue(v <> '');
  WriteDoc('two');
  AssertTrue('same size, same clock tick', v <> FileRevision(Doc));
  DeleteFile(Doc);
  AssertEquals('', FileRevision(Doc));
end;

procedure TWordpadTest.ConflictDuringSave;
var
  after: string;
begin
  WriteDoc('one');
  R.LoadFromFile(Doc);
  R.SelText := 'editor';
  S.ExpectTarget(Doc, FileRevision(Doc));
  WriteDoc('two');
  after := FileRevision(Doc);
  try
    R.SaveToFile(Doc, 'text', @S.CheckTarget);
    Fail('expected a conflict');
  except
    on EWordpadConflict do ;
  end;
  AssertTrue(R.Modified);
  AssertEquals(after, FileRevision(Doc));
  S.ExpectTarget(Doc, after);
  R.SaveToFile(Doc, 'text', @S.CheckTarget);
  AssertFalse(R.Modified);
end;

procedure TWordpadTest.RecoveryIsPrivateUntilExit;
var
  other: TWordpadSession;
  path: string;
begin
  R.SelText := 'draft';
  S.Snapshot(R, 'Original.rtf');
  R.SelText := ' two';
  S.Snapshot(R, 'Original.rtf');
  AssertTrue(R.Modified);
  other := TWordpadSession.Create(Dir);
  try
    AssertEquals('another live instance', '', other.LastDraft);
    FreeAndNil(S); // abnormal exit, no Discard
    path := other.LastDraft;
    AssertTrue(path <> '');
    AssertEquals('Original.rtf', other.DraftName(path));
    R.Clear;
    other.Restore(R, path);
    AssertEquals('draft two', R.Text);
    AssertTrue(R.Modified);
    AssertEquals('', R.SourceFile);
    other.Discard;
    AssertFalse(FileExists(path));
  finally
    other.Free;
  end;
end;

procedure TWordpadTest.TruncatedRecoveryKeepsCurrentDocument;
var
  path: string;
begin
  R.SelText := 'safe';
  S.Snapshot(R, '');
  S.Free;
  S := TWordpadSession.Create(Dir);
  path := S.LastDraft;
  with TFileStream.Create(path, fmOpenReadWrite) do
  try Size := Size - 2; finally Free; end;
  try S.Restore(R, path); Fail('truncated draft'); except on EStreamError do ; end;
  AssertEquals('safe', R.Text);
  AssertTrue(FileExists(path));
end;

procedure TWordpadTest.SettingsAndHistory;
var
  i: Integer;
begin
  for i := 1 to 12 do S.Remember(Dir + IntToStr(i));
  S.Remember(Dir + '8');
  S.Remember(Dir + '草稿 & notes.rtf');
  S.Prefs.WriteInteger('View', 'Zoom', 125);
  S.SavePreferences;
  FreeAndNil(S);
  S := TWordpadSession.Create(Dir);
  AssertEquals(125, S.Prefs.ReadInteger('View', 'Zoom', 100));
  AssertEquals(10, S.Recent.Count);
  AssertEquals(Dir + '草稿 & notes.rtf', S.Recent[0]);
  AssertEquals(Dir + '8', S.Recent[1]);
  S.ForgetAll;
  S.LoadRecent;
  AssertEquals(0, S.Recent.Count);
end;

procedure TWordpadTest.LossySaveAsksForEveryFormatButRtf;
begin
  TyRegisterRichFormat(TCsvFormat);
  TyRegisterRichFormat(TFullFormat);
  try
    AssertFalse('RTF', WordpadSaveIsLossy('rtf', False, '', ''));
    AssertTrue('Markdown', WordpadSaveIsLossy(TMarkdownFormat.Name, False, '', ''));
    AssertTrue('HTML', WordpadSaveIsLossy(THTMLFormat.Name, False, '', ''));
    AssertTrue('a format the application added', WordpadSaveIsLossy('csv', False, Doc, 'csv'));
    AssertTrue('a format nobody registered', WordpadSaveIsLossy('odt', False, '', ''));
    AssertFalse('a handler that keeps everything', WordpadSaveIsLossy('full', False, Doc, 'full'));
    // plain text as before: lossless only from plain-text mode, for a text document
    AssertFalse('plain text of a text file', WordpadSaveIsLossy('text', True, Doc, 'text'));
    AssertFalse('plain text, untitled', WordpadSaveIsLossy('text', True, '', ''));
    AssertTrue('text from rich mode', WordpadSaveIsLossy('text', False, Doc, 'text'));
    AssertTrue('text of an RTF file', WordpadSaveIsLossy('text', True, Doc, 'rtf'));
  finally
    TyUnregisterRichFormat(TFullFormat);
    TyUnregisterRichFormat(TCsvFormat);
  end;
end;

procedure TWordpadTest.DefaultsReadAndWriteNothing;
var
  d: TWordpadSession;
  before: string;
begin
  S.Prefs.WriteInteger('View', 'Zoom', 125);
  S.SavePreferences;
  S.Remember(Doc);
  R.SelText := 'draft';
  S.Snapshot(R, 'Old.rtf');
  FreeAndNil(S);  // as after a crash: the draft stays
  before := Files;
  d := TWordpadSession.Create(Dir, True);
  try
    AssertTrue(d.Defaults);
    AssertEquals('no saved setting is read', 100, d.Prefs.ReadInteger('View', 'Zoom', 100));
    AssertEquals('no recent file is read', 0, d.Recent.Count);
    AssertEquals('no recovery copy is offered', '', d.LastDraft);
    d.Prefs.WriteInteger('View', 'Zoom', 150);
    d.SavePreferences;
    d.Remember(Dir + 'other.rtf');
    d.Snapshot(R, 'New.rtf');
    d.ForgetAll;
    FAnswer := True;
    AssertTrue('the session ends when the user agrees', d.EndSession(R, 'New.rtf', True, @Ask));
    AssertEquals('asked, since no copy can be kept', 1, FAsked);
  finally
    d.Free;
  end;
  AssertEquals('nothing written', before, Files);
end;

procedure TWordpadTest.EndSessionKeepsAFinalCopy;
var
  other: TWordpadSession;
  path: string;
begin
  R.SelText := 'unsaved';
  FAnswer := False;
  AssertTrue('the session may end', S.EndSession(R, 'Doc.rtf', True, @Ask));
  AssertEquals('nothing asked while recovery is on', 0, FAsked);
  FreeAndNil(S);  // the system ends the program: no Discard
  other := TWordpadSession.Create(Dir);
  try
    path := other.LastDraft;
    AssertTrue('a recovery copy', path <> '');
    AssertEquals('Doc.rtf', other.DraftName(path));
    R.Clear;
    other.Restore(R, path);
    AssertEquals('unsaved', R.Text);
    other.Discard;
  finally
    other.Free;
  end;
end;

procedure TWordpadTest.EndSessionAsksWithoutRecovery;
var
  other: TWordpadSession;
begin
  R.SelText := 'unsaved';
  FAnswer := False;
  AssertFalse('a refusal cancels the session end', S.EndSession(R, '', False, @Ask));
  AssertEquals('asked once', 1, FAsked);
  // the system may end the program while the question is up: the copy comes first
  AssertTrue('the recovery copy is kept before the question', FCopyWhenAsked);
  AssertFalse('a refused end: a close asks', S.CloseFollowsEnd);
  FAnswer := True;
  AssertTrue('agreed: the session may end', S.EndSession(R, '', False, @Ask));
  AssertEquals('asked again', 2, FAsked);
  AssertTrue('the close that follows asks nothing', S.CloseFollowsEnd);
  FreeAndNil(S);
  other := TWordpadSession.Create(Dir);
  try
    AssertTrue('a recovery copy after the agreement', other.LastDraft <> '');
    other.DeleteDraft(other.LastDraft);
  finally
    other.Free;
  end;
end;

procedure TWordpadTest.EndSessionWithoutChanges;
var
  other: TWordpadSession;
begin
  AssertTrue(S.EndSession(R, '', False, @Ask));
  AssertEquals('nothing to ask', 0, FAsked);
  FreeAndNil(S);
  other := TWordpadSession.Create(Dir);
  try
    AssertEquals('no recovery copy', '', other.LastDraft);
  finally
    other.Free;
  end;
end;

{ The close question is skipped only for a close of the same session end (within 10 s of
  the answered query); later - the system cancelled the end - a close asks again. }
procedure TWordpadTest.CloseAfterACancelledEndAsksAgain;
const
  Second = 1 / 86400;
begin
  S.ClockSource := @TestClock;
  FNow := EncodeDate(2026, 12, 14) + 0.5;
  R.SelText := 'unsaved';
  AssertTrue('the session may end', S.EndSession(R, '', True, @Ask));
  FNow := FNow + 3 * Second;
  AssertTrue('a close 3 s later belongs to the session end', S.CloseFollowsEnd);
  FNow := FNow + 6 * Second;
  AssertTrue('9 s after: still the same end', S.CloseFollowsEnd);
  FNow := FNow + 2 * Second;
  AssertFalse('11 s after: the end was cancelled, the close asks', S.CloseFollowsEnd);
  FNow := FNow + 60 * Second;
  AssertFalse('a minute later: asks', S.CloseFollowsEnd);
end;

procedure TWordpadTest.DefaultsStillApplyTheDefaults;
var
  d: TWordpadSession;
begin
  S.Prefs.WriteInteger('Files', 'RecoveryMinutes', 5);
  S.Prefs.WriteInteger('View', 'Wrap', 2);
  S.SavePreferences;
  AssertTrue('a normal start loads and offers', S.StartSteps = [wssLoadPreferences, wssOfferRecovery]);
  AssertEquals('saved interval', 5, S.RecoveryMinutes);
  AssertEquals('saved wrap', 2, S.WrapIndex);
  d := TWordpadSession.Create(Dir, True);
  try
    AssertTrue('--defaults loads the preferences (from nothing) and offers no copy',
      d.StartSteps = [wssLoadPreferences]);
    AssertEquals('the documented interval: every minute', 1, d.RecoveryMinutes);
    AssertEquals('the documented wrap: to the window', 0, d.WrapIndex);
  finally
    d.Free;
  end;
end;

procedure TWordpadTest.ForgetMissingRecentFile;
begin
  S.Remember(Dir + 'a.rtf');
  S.Remember(Dir + 'b.rtf');
  S.Forget(Dir + 'a.rtf');
  AssertEquals(1, S.Recent.Count);
  AssertEquals(Dir + 'b.rtf', S.Recent[0]);
  FreeAndNil(S);
  S := TWordpadSession.Create(Dir);
  AssertEquals('kept on disk', 1, S.Recent.Count);
  AssertEquals(Dir + 'b.rtf', S.Recent[0]);
end;

procedure TWordpadTest.LossyQuestionReachesTheOwnFile;
begin
  AssertTrue('Markdown over its own file',
    WordpadLossyQuestion(True, False, 'markdown', 'markdown') = wlqSaveAnyway);
  // a .txt opened as text, edited with plain text turned off, saved over itself
  AssertTrue('plain text over its own file',
    WordpadLossyQuestion(True, False, 'text', 'text') = wlqSaveAnyway);
  AssertTrue('another file', WordpadLossyQuestion(False, False, 'rtf', 'markdown') = wlqExportCopy);
  AssertTrue('another format', WordpadLossyQuestion(True, False, 'rtf', 'markdown') = wlqExportCopy);
  AssertTrue('an export', WordpadLossyQuestion(True, True, 'markdown', 'markdown') = wlqExportCopy);
end;

initialization
  RegisterTest(TWordpadTest);
end.
