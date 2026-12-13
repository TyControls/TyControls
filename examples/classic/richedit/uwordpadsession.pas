unit uwordpadsession;

{ Local, per-user state. One lock per document keeps another instance from
  offering a live recovery copy. A normal close calls Discard explicitly. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, IniFiles, tyControls.RichEdit;

type
  EWordpadConflict = class(Exception);

  { What the main form does at startup: read the preferences (in --defaults mode too: from
    nothing, which gives the defaults) and offer a recovery copy. }
  TWordpadStartStep = (wssLoadPreferences, wssOfferRecovery);
  TWordpadStartSteps = set of TWordpadStartStep;

  { The time now (Now, unless a test gives its own clock). }
  TWordpadClock = function: TDateTime of object;

  { Asks the user AQuestion, Yes or No; ADefaultYes: the button Enter presses. }
  TWordpadAsk = function(const AQuestion: string; ADefaultYes: Boolean): Boolean of object;

  TWordpadSession = class
  private
    FDir, FPath, FExpected, FDraft: string;
    FDefaults, FEnding: Boolean;
    FEndedAt: TDateTime;
    FClock: TWordpadClock;
    FLock: TFileStream;
    FPrefs: TMemIniFile;
    FRecent: TStringList;
    function Clock: TDateTime;
    function Claim(const APath: string): TFileStream;
    procedure SaveRecent;
  public
    { ADefaults (the command line's --defaults): start from the default settings,
      read no saved state, write none and offer no recovery copy. }
    constructor Create(const ADir: string; ADefaults: Boolean = False);
    destructor Destroy; override;
    property Defaults: Boolean read FDefaults;
    function StartSteps: TWordpadStartSteps;
    { The recovery interval in minutes (0: off) and the wrap mode (0 window, 1 page, 2 none)
      the preferences give, the documented defaults (1, 0) when they give none. }
    function RecoveryMinutes: Integer;
    function WrapIndex: Integer;
    { A close now belongs to a session end EndSession let go on, less than
      EndCloseSeconds ago (Cocoa closes the main form after it): it does not ask again and
      keeps the recovery copy. A later close (the system cancelled the session end because
      another application refused, and the user went on working) asks as any close does. }
    function CloseFollowsEnd: Boolean;
    property ClockSource: TWordpadClock read FClock write FClock;
    property Prefs: TMemIniFile read FPrefs;
    property Recent: TStringList read FRecent;
    procedure SavePreferences;
    procedure LoadRecent;
    procedure Remember(const APath: string);
    procedure ForgetAll;
    { Removes APath from the recent files (it no longer exists). }
    procedure Forget(const APath: string);
    procedure ExpectTarget(const APath, AVersion: string);
    procedure CheckTarget(const APath: string);
    procedure Snapshot(AEdit: TTyCustomRichEdit; const AName: string);
    function LastDraft: string;
    function DraftName(const APath: string): string;
    procedure Restore(AEdit: TTyCustomRichEdit; const APath: string);
    procedure Discard;
    procedure DeleteDraft(const APath: string);
    { The system is ending the session (logoff, shutdown), which closes no form.
      Saves the preferences; with unsaved changes in AEdit keeps a recovery copy of
      them - at once when ARecovery is on, else when the user agrees. False: the
      user refused, the session end is to be cancelled. }
    function EndSession(AEdit: TTyCustomRichEdit; const AName: string;
      ARecovery: Boolean; AAsk: TWordpadAsk): Boolean;
  end;

{ A missing file and an existing empty file have distinct revisions. }
function FileRevision(const APath: string): string;

{ Saving the document in AFormat can lose what it holds, so the user is asked
  first. APlainText: the editor's plain-text mode; ASourceFile, ASourceFormat: the
  document's own file and its format ('' when it has none). }
function WordpadSaveIsLossy(const AFormat: string; APlainText: Boolean;
  const ASourceFile, ASourceFormat: string): Boolean;

type
  { What a lossy save asks: to write the document's own file in its own format
    anyway (No saves as RTF), or to export a copy and keep the document as it is. }
  TWordpadLossyQuestion = (wlqSaveAnyway, wlqExportCopy);

{ AOriginal: the target is the document's own file; ACopy: an export was asked for. }
function WordpadLossyQuestion(AOriginal, ACopy: Boolean;
  const ASourceFormat, AFormat: string): TWordpadLossyQuestion;

implementation

uses
  md5, tyControls.RichEdit.Formats
  {$IFDEF MSWINDOWS}, Windows{$ENDIF}
  {$IFDEF UNIX}, BaseUnix, Unix{$ENDIF};

resourcestring
  rsConflict = 'The file changed while it was being saved. Your changes are still open.';
  rsBadDraft = 'This recovery copy is incomplete or damaged.';
  rsInUse = 'This recovery copy is already in use.';
  rsEndSessionKeep = 'TyWordpad has unsaved changes. A recovery copy of them has been kept. Let the session end? Choose No to stay and save your work.';
  rsEndSessionLose = 'TyWordpad cannot keep your unsaved changes. Let the session end and lose them? Choose No to stay and save your work.';

const
  {$IFDEF MSWINDOWS}MOVEFILE_WRITE_THROUGH = $8;{$ENDIF}
  MaxRecent = 10;
  EndCloseSeconds = 10;  // a close this soon after an answered session end is part of it
  DraftMagic = $31505754; // TWP1

function FileRevision(const APath: string): string;
var
  f: TFileStream;
  ctx: TMD5Context;
  digest: TMD5Digest;
  buf: array[0..65535] of Byte;
  n: Integer;
begin
  if not FileExists(APath) then Exit('');
  f := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    MD5Init(ctx);
    repeat
      n := f.Read(buf, SizeOf(buf));
      if n < 0 then raise EReadError.Create(APath);
      if n > 0 then MD5Update(ctx, buf, n);
    until n = 0;
    MD5Final(ctx, digest);
    Result := MD5Print(digest);
  finally
    f.Free;
  end;
end;

function WordpadSaveIsLossy(const AFormat: string; APlainText: Boolean;
  const ASourceFile, ASourceFormat: string): Boolean;
begin
  // plain text keeps a plain-text document; every other format answers for itself
  if AFormat = 'text' then
    Result := not APlainText or ((ASourceFile <> '') and (ASourceFormat <> 'text'))
  else
    Result := not TyRichFormatLossless(AFormat);
end;

function WordpadLossyQuestion(AOriginal, ACopy: Boolean;
  const ASourceFormat, AFormat: string): TWordpadLossyQuestion;
begin
  if AOriginal and not ACopy and (ASourceFormat = AFormat) then
    Result := wlqSaveAnyway
  else
    Result := wlqExportCopy;
end;

procedure TWordpadSession.ExpectTarget(const APath, AVersion: string);
begin
  FPath := ExpandFileName(APath);
  FExpected := AVersion;
end;

procedure TWordpadSession.CheckTarget(const APath: string);
begin
  if not SameFileName(FPath, APath) or (FileRevision(APath) <> FExpected) then
    raise EWordpadConflict.Create(rsConflict);
end;

function UniqueID: string;
var
  id: TGUID;
begin
  CreateGUID(id);
  Result := GUIDToString(id);
end;

{ Never truncate a working settings file or the last successful snapshot. }
function BeginWrite(const APath: string): TFileStream;
begin
  ForceDirectories(ExtractFileDir(APath));
  Result := TFileStream.Create(APath + '.' + UniqueID + '.tmp', fmCreate or fmShareExclusive, &600);
end;

procedure Commit(var F: TFileStream; const APath: string);
var
  tmp: string;
begin
  tmp := F.FileName;
  if not FileFlush(F.Handle) then RaiseLastOSError;
  FreeAndNil(F);
  {$IFDEF MSWINDOWS}
  if not MoveFileExW(PWideChar(UnicodeString(tmp)), PWideChar(UnicodeString(APath)),
      MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
  {$ELSE}
  if not RenameFile(tmp, APath) then
  {$ENDIF}
  begin
    try RaiseLastOSError; finally SysUtils.DeleteFile(tmp); end;
  end;
end;

procedure AbortWrite(F: TFileStream);
var
  tmp: string;
begin
  if F = nil then Exit;
  tmp := F.FileName;
  F.Free;
  SysUtils.DeleteFile(tmp);
end;

procedure SaveList(L: TStrings; const APath: string);
var
  f: TFileStream;
begin
  f := BeginWrite(APath);
  try
    L.SaveToStream(f);
    Commit(f, APath);
  finally
    AbortWrite(f);
  end;
end;

constructor TWordpadSession.Create(const ADir: string; ADefaults: Boolean);
begin
  inherited Create;
  FDefaults := ADefaults;
  FDir := IncludeTrailingPathDelimiter(ADir);
  FRecent := TStringList.Create;
  if FDefaults then
  begin
    FPrefs := TMemIniFile.Create('');  // nothing read, nothing written
    Exit;
  end;
  try
    FPrefs := TMemIniFile.Create(FDir + 'settings.ini');
  except
    on E: EStreamError do FPrefs := TMemIniFile.Create('');
  end;
  LoadRecent;
end;

destructor TWordpadSession.Destroy;
begin
  FLock.Free;
  FRecent.Free;
  FPrefs.Free;
  inherited Destroy;
end;

procedure TWordpadSession.SavePreferences;
var
  lines: TStringList;
begin
  if FDefaults then Exit;
  lines := TStringList.Create;
  try
    FPrefs.GetStrings(lines);
    SaveList(lines, FDir + 'settings.ini');
  finally
    lines.Free;
  end;
end;

procedure TWordpadSession.LoadRecent;
var
  path: string;
begin
  if FDefaults then Exit;
  FRecent.Clear;
  path := FDir + 'recent.txt';
  if not FileExists(path) then Exit;
  try
    FRecent.LoadFromFile(path);
    while FRecent.Count > MaxRecent do FRecent.Delete(FRecent.Count - 1);
  except
    on E: EStreamError do FRecent.Clear;
  end;
end;

procedure TWordpadSession.SaveRecent;
begin
  if not FDefaults then SaveList(FRecent, FDir + 'recent.txt');
end;

procedure TWordpadSession.Remember(const APath: string);
var
  i: Integer;
begin
  if (APath = '') or (Pos(#10, APath) > 0) or (Pos(#13, APath) > 0) then Exit;
  LoadRecent;
  for i := FRecent.Count - 1 downto 0 do
    if SameFileName(FRecent[i], APath) then FRecent.Delete(i);
  FRecent.Insert(0, APath);
  if FRecent.Count > MaxRecent then FRecent.Delete(MaxRecent);
  SaveRecent;
end;

procedure TWordpadSession.ForgetAll;
begin
  FRecent.Clear;
  SaveRecent;
end;

procedure TWordpadSession.Forget(const APath: string);
var
  i: Integer;
begin
  LoadRecent;
  for i := FRecent.Count - 1 downto 0 do
    if SameFileName(FRecent[i], APath) then FRecent.Delete(i);
  SaveRecent;
end;

function TWordpadSession.Clock: TDateTime;
begin
  if Assigned(FClock) then Result := FClock() else Result := Now;
end;

function TWordpadSession.CloseFollowsEnd: Boolean;
begin
  Result := FEnding and (Clock - FEndedAt >= 0) and
    (Clock - FEndedAt <= EndCloseSeconds / SecsPerDay);
end;

function TWordpadSession.StartSteps: TWordpadStartSteps;
begin
  // (a --defaults session reads nothing: loading the preferences gives the defaults)
  if FDefaults then Result := [wssLoadPreferences]
  else Result := [wssLoadPreferences, wssOfferRecovery];
end;

function TWordpadSession.RecoveryMinutes: Integer;
begin
  Result := FPrefs.ReadInteger('Files', 'RecoveryMinutes', 1);
  if not (Result in [0, 1, 3, 5]) then Result := 1;
end;

function TWordpadSession.WrapIndex: Integer;
begin
  Result := FPrefs.ReadInteger('View', 'Wrap', 0);
  if not (Result in [0, 1, 2]) then Result := 0;
end;

function TWordpadSession.EndSession(AEdit: TTyCustomRichEdit; const AName: string;
  ARecovery: Boolean; AAsk: TWordpadAsk): Boolean;
begin
  Result := True;
  try
    SavePreferences;
  except
    on E: Exception do ;  // the session ends anyway; the document matters more
  end;
  if AEdit.Modified then
  begin
    // the copy first: the system may end the program while a question is up
    if FDefaults then Result := AAsk(rsEndSessionLose, False)
    else
      try
        Snapshot(AEdit, AName);
        if not ARecovery then Result := AAsk(rsEndSessionKeep, True);
      except
        on E: Exception do Result := AAsk(rsEndSessionLose, False);
      end;
  end;
  FEnding := Result;
  FEndedAt := Clock;
end;

function TWordpadSession.Claim(const APath: string): TFileStream;
var
  lockName: string;
begin
  lockName := APath + '.lock';
  if not FileExists(lockName) then TFileStream.Create(lockName, fmCreate, &600).Free;
  Result := TFileStream.Create(lockName, fmOpenReadWrite or fmShareExclusive);
  {$IFDEF UNIX}
  if fpFlock(Result.Handle, LOCK_EX or LOCK_NB) <> 0 then
  begin
    Result.Free;
    raise EFOpenError.Create(rsInUse);
  end;
  {$ENDIF}
end;

procedure TWordpadSession.Snapshot(AEdit: TTyCustomRichEdit; const AName: string);
var
  f: TFileStream;
  path: string;
  start, size: Int64;
begin
  if FDefaults then Exit;
  if FLock = nil then
  begin
    ForceDirectories(ExcludeTrailingPathDelimiter(FDir));
    path := FDir + 'draft-' + UniqueID + '.twp';
    FLock := Claim(path);
    FDraft := path;
  end;
  f := BeginWrite(FDraft);
  try
    f.WriteDWord(DraftMagic);
    f.WriteAnsiString(AName);
    start := f.Position;
    f.WriteQWord(0);
    AEdit.SaveToStream(f, rfRtf);
    size := f.Size;
    f.Position := start;
    f.WriteQWord(size);
    Commit(f, FDraft);
  finally
    AbortWrite(f);
  end;
end;

function TWordpadSession.LastDraft: string;
var
  sr: TSearchRec;
  path: string;
  latest: TDateTime;
begin
  Result := '';
  latest := 0;
  if FDefaults or (FindFirst(FDir + 'draft-*.twp', faAnyFile, sr) <> 0) then Exit;
  try
    repeat
      path := FDir + sr.Name;
      if (sr.Attr and faDirectory <> 0) or SameFileName(path, FDraft) or
        (sr.TimeStamp < latest) then Continue;
      try
        Claim(path).Free;
        latest := sr.TimeStamp;
        Result := path;
      except
        on E: EStreamError do ; // in use
      end;
    until FindNext(sr) <> 0;
  finally
    SysUtils.FindClose(sr);
  end;
end;

function ReadHeader(F: TFileStream): string;
var
  n: DWord;
begin
  if F.ReadDWord <> DraftMagic then raise EReadError.Create(rsBadDraft);
  n := F.ReadDWord;
  if n > 131072 then raise EReadError.Create(rsBadDraft);
  SetLength(Result, n);
  if n > 0 then F.ReadBuffer(Result[1], n);
  if Int64(F.ReadQWord) <> F.Size then raise EReadError.Create(rsBadDraft);
end;

function TWordpadSession.DraftName(const APath: string): string;
var
  f: TFileStream;
begin
  f := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
  try
    Result := ReadHeader(f);
  finally
    f.Free;
  end;
end;

procedure TWordpadSession.Restore(AEdit: TTyCustomRichEdit; const APath: string);
var
  lock, f: TFileStream;
begin
  lock := Claim(APath);
  try
    f := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
    try
      ReadHeader(f);
      AEdit.LoadFromStream(f, rfRtf);
      AEdit.FinishLoading;
      if AEdit.Incomplete then raise EReadError.Create(rsBadDraft);
      AEdit.Modified := True;
    finally
      f.Free;
    end;
    Discard;
    FLock := lock;
    lock := nil;
    FDraft := APath;
  finally
    lock.Free;
  end;
end;

procedure TWordpadSession.Discard;
begin
  if FDraft = '' then Exit;
  SysUtils.DeleteFile(FDraft);
  FreeAndNil(FLock);
  SysUtils.DeleteFile(FDraft + '.lock');
  FDraft := '';
end;

procedure TWordpadSession.DeleteDraft(const APath: string);
var
  lock: TFileStream;
begin
  lock := Claim(APath);
  try
    if not SysUtils.DeleteFile(APath) then RaiseLastOSError;
  finally
    lock.Free;
  end;
  SysUtils.DeleteFile(APath + '.lock');
end;

end.
