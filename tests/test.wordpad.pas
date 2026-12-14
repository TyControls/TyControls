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
    procedure AboutSitsInHelpAndOpensTheAboutDialog;
    procedure AboutMovesToTheApplicationMenu;
    procedure AboutLeavesAHelpMenuThatHasMore;
    procedure TheEditorHasSquareCorners;
  end;

implementation

uses
  DateUtils, Menus, tyControls.Types, tyControls.RichEdit.Formats, umarkdown, uhtmlformat,
  uwordpadmenu, test.designregistry;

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

{ The main form, read as text: the object each object sits in, the order of the menus, and what
  the About command's handler does. Running the form would show it. }
procedure TWordpadTest.AboutSitsInHelpAndOpensTheAboutDialog;
const
  CAboutTexts: array[0..4] of string = ('&Help', '&About TyWordpad', 'About TyWordpad',
    'A rich text editor built with TyControls.', 'Modified LGPL');
var
  lines, stack, menus: TStringList;
  src, ln, obj, cls, aboutPath, aboutCaption, dialogs, body: string;
  i, k, p: Integer;
begin
  src := RepoRoot + 'examples' + PathDelim + 'classic' + PathDelim + 'richedit' + PathDelim;
  lines := TStringList.Create;
  stack := TStringList.Create;
  menus := TStringList.Create;
  try
    lines.LoadFromFile(src + 'umain.lfm');
    aboutPath := '';
    aboutCaption := '';
    dialogs := '';
    for i := 0 to lines.Count - 1 do
    begin
      ln := Trim(lines[i]);
      if Pos('object ', ln) = 1 then
      begin
        p := Pos(':', ln);
        obj := Trim(Copy(ln, 8, p - 8));
        cls := Trim(Copy(ln, p + 1, MaxInt));
        if (stack.Count = 2) and (stack[1] = 'MainMenu1') then menus.Add(obj);
        if cls = 'TTyAboutDialog' then dialogs := dialogs + obj + ' ';
        stack.Add(obj);
        if obj = 'MnuAbout' then
        begin
          aboutPath := '';
          for k := 1 to stack.Count - 1 do aboutPath := aboutPath + '/' + stack[k];
        end;
      end
      else if ln = 'item' then stack.Add('(item)')   // an item of a collection ends with "end" too
      else if (ln = 'end') or (ln = 'end>') then
      begin
        if stack.Count > 0 then stack.Delete(stack.Count - 1);
      end
      else if (stack.Count > 0) and (stack[stack.Count - 1] = 'MnuAbout') and (Pos('Caption = ', ln) = 1) then
        aboutCaption := ln;
    end;
    AssertEquals('About is in the Help menu', '/MainMenu1/MnuHelp/MnuAbout', aboutPath);
    AssertTrue('there are menus', menus.Count > 0);
    AssertEquals('Help is the last menu', 'MnuHelp', menus[menus.Count - 1]);
    AssertEquals('one About dialog on the form', 'AboutDlg ', dialogs);
    AssertEquals('no ellipsis: the command asks for nothing more',
      'Caption = ''&About TyWordpad''', aboutCaption);

    lines.LoadFromFile(src + 'umain.pas');
    body := '';
    i := 0;
    while (i < lines.Count) and (Pos('procedure TMainForm.AboutClick(', lines[i]) <> 1) do Inc(i);
    AssertTrue('the handler exists', i < lines.Count);
    repeat
      body := body + lines[i] + LineEnding;
      Inc(i);
    until (i >= lines.Count) or (lines[i - 1] = 'end;');
    AssertTrue('the handler opens the dialog: ' + body, Pos('AboutDlg.Execute', body) > 0);
    AssertEquals('and no message box: ' + body, 0, Pos('MessageDlg', body));

    // what the menu and the dialog say is in the Chinese catalogue
    lines.LoadFromFile(src + 'languages' + PathDelim + 'TyWordpad.zh_CN.po');
    for k := 0 to High(CAboutTexts) do
    begin
      i := lines.IndexOf('msgid "' + CAboutTexts[k] + '"');
      AssertTrue('"' + CAboutTexts[k] + '" is in the catalogue', i >= 0);
      AssertTrue('"' + CAboutTexts[k] + '" is translated', (i + 1 < lines.Count) and
        (Pos('msgstr "', lines[i + 1]) = 1) and (lines[i + 1] <> 'msgstr ""'));
    end;
  finally
    menus.Free;
    stack.Free;
    lines.Free;
  end;
end;

{ macOS. The menu the form hands to the system: File, Help with About in it. }
procedure TWordpadTest.AboutMovesToTheApplicationMenu;
var
  menu: TMainMenu;
  first, help, about: TMenuItem;
begin
  menu := TMainMenu.Create(nil);
  try
    first := TMenuItem.Create(menu);
    first.Caption := '&File';
    menu.Items.Add(first);
    help := TMenuItem.Create(menu);
    help.Caption := '&Help';
    menu.Items.Add(help);
    about := TMenuItem.Create(menu);
    about.Caption := '&About TyWordpad';
    help.Add(about);

    WordpadAboutToApplicationMenu(menu, about, help);
    AssertEquals('the application menu is the first', CWordpadAppleMenu, menu.Items[0].Caption);
    AssertTrue('About is in it', about.Parent = menu.Items[0]);
    AssertEquals('File follows', '&File', menu.Items[1].Caption);
    AssertFalse('Help, left empty, does not show', help.Visible);

    // a second call finds the menu the first one made
    WordpadAboutToApplicationMenu(menu, about, help);
    AssertEquals('one application menu, File and Help', 3, menu.Items.Count);
    AssertEquals('one About in it', 1, menu.Items[0].Count);
  finally
    menu.Free;
  end;
end;

procedure TWordpadTest.AboutLeavesAHelpMenuThatHasMore;
var
  menu: TMainMenu;
  help, about, other, line: TMenuItem;
begin
  menu := TMainMenu.Create(nil);
  try
    help := TMenuItem.Create(menu);
    help.Caption := '&Help';
    menu.Items.Add(help);
    other := TMenuItem.Create(menu);
    other.Caption := '&Keyboard shortcuts';
    help.Add(other);
    line := TMenuItem.Create(menu);
    line.Caption := '-';
    help.Add(line);
    about := TMenuItem.Create(menu);
    about.Caption := '&About TyWordpad';
    help.Add(about);

    WordpadAboutToApplicationMenu(menu, about, help);
    AssertEquals('the application menu is the first', CWordpadAppleMenu, menu.Items[0].Caption);
    AssertTrue('About left for it', about.Parent = menu.Items[0]);
    AssertTrue('Help still has a command to show', help.Visible);
    AssertTrue('the command stays', other.Visible);
    AssertFalse('the line that divided it from About goes: nothing follows it', line.Visible);
  finally
    menu.Free;
  end;
end;

type
  TRichStyleAccess = class(TTyRichEdit);

{ The value of a string property of one object in a form file: its quoted pieces, joined (the
  form writer breaks a long string over lines that end with "+"). '' when the object or the
  property is not there. }
function LfmStringOf(ALines: TStrings; const AObject, AClass, AProp: string): string;
var
  i, depth: Integer;
  ln, rest: string;
  more: Boolean;
begin
  Result := '';
  i := 0;
  while (i < ALines.Count) and (Trim(ALines[i]) <> 'object ' + AObject + ': ' + AClass) do Inc(i);
  Inc(i);
  depth := 0;
  while i < ALines.Count do
  begin
    ln := Trim(ALines[i]);
    if (Pos('object ', ln) = 1) or (ln = 'item') then Inc(depth)
    else if (ln = 'end') or (ln = 'end>') then
    begin
      if depth = 0 then Exit;   // the object's own end: the property is not there
      Dec(depth);
    end
    else if (depth = 0) and (Pos(AProp + ' = ', ln) = 1) then
    begin
      rest := Copy(ln, Length(AProp) + 4, MaxInt);
      repeat
        more := (rest <> '') and (rest[Length(rest)] = '+');
        if more then rest := TrimRight(Copy(rest, 1, Length(rest) - 1));
        Result := Result + AnsiDequotedStr(rest, '''');
        if more then
        begin
          Inc(i);
          rest := Trim(ALines[i]);
        end;
      until not more;
      Exit;
    end;
    Inc(i);
  end;
end;

{ #580: the editor fills the window between the ruler and the status bar, so its frame is square:
  the theme's rounded corners would leave notches of the form at the ends of both. What the form
  file gives the editor is put on a rich edit whose frame is rounded, and read back. }
procedure TWordpadTest.TheEditorHasSquareCorners;
var
  lines: TStringList;
  css: string;
  st: TTyStyleSet;
begin
  lines := TStringList.Create;
  try
    lines.LoadFromFile(RepoRoot + 'examples' + PathDelim + 'classic' + PathDelim + 'richedit' +
      PathDelim + 'umain.lfm');
    css := LfmStringOf(lines, 'Editor', 'TTyRichEdit', 'StyleOverride');
  finally
    lines.Free;
  end;
  AssertTrue('the editor in the form file has a StyleOverride', css <> '');
  // whatever the theme of this run gives a rich edit, this frame is rounded - and seen as that
  R.StyleOverride := 'border-radius: 9;';
  st := TRichStyleAccess(R).CurrentStyle;
  AssertEquals('a rounded frame is seen as rounded', 9, st.BorderRadius);
  AssertEquals('at each corner', 9, st.Radius.BL);
  // the editor's own override after it, as the form file has it
  R.StyleOverride := 'border-radius: 9; ' + css;
  st := TRichStyleAccess(R).CurrentStyle;
  AssertEquals('the largest corner', 0, st.BorderRadius);
  AssertEquals('top left', 0, st.Radius.TL);
  AssertEquals('top right', 0, st.Radius.TR);
  AssertEquals('bottom right', 0, st.Radius.BR);
  AssertEquals('bottom left', 0, st.Radius.BL);
  // and what the override had before is still there
  AssertTrue('the border keeps the input border colour', Pos('border-color: var(--input-border)', css) > 0);
  AssertTrue('no focus ring around the document', Pos('outline: 0px transparent', css) > 0);
end;

initialization
  RegisterTest(TWordpadTest);
end.
