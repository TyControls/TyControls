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
    procedure WriteDoc(const AText: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ChangedAndMissingFile;
    procedure ConflictDuringSave;
    procedure RecoveryIsPrivateUntilExit;
    procedure TruncatedRecoveryKeepsCurrentDocument;
    procedure SettingsAndHistory;
  end;

implementation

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

initialization
  RegisterTest(TWordpadTest);
end.
