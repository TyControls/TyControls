unit test.clipboard.busy;
{$mode objfpc}{$H+}

{ #632: a copy, cut or paste is not lost while another program has the clipboard open.

  On Windows the programs that watch the clipboard open it for a moment after every change, and
  LCL's TClipboard tries once and drops the operation when it cannot open it. The library's
  clipboard calls go through TyClipboardSetText / TyClipboardGetText / TyClipboardWaitFree
  (tyControls.PlatformWS), which wait a bounded time and try again.

  TClipboardBusy632Test (Win32 only) plays the other program itself, deterministically: a thread
  of this process opens the clipboard for a window of its own (nobody else can open it then),
  says it has it, holds it a fixed time and closes it. It uses the REAL system
  clipboard, so it belongs on the serial list. The clipboard content is set up and checked with
  the Win32 API directly, not through LCL: while LCL owns the clipboard its TClipboard answers
  from its own cache, which would hide a write that never reached the system.

  TClipboardRoute632Test (every widgetset) is a source guard: no unit under source/ but
  tyControls.PlatformWS reads or writes clipboard text with a bare Clipboard.AsText. }

interface

uses
  Classes, SysUtils, fpcunit, testregistry;

type
  { (source/ and designtime/) }
  TClipboardRoute632Test = class(TTestCase)
  published
    procedure TestNoControlUnitUsesClipboardAsTextBare;
  end;

{$IFDEF LCLWin32}
  TClipboardBusy632Test = class(TTestCase)
  private
    FForm: TObject;   // TForm
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestSetTextGoesInWhileAnotherProgramHasTheClipboard;
    procedure TestGetTextReadsWhileAnotherProgramHasTheClipboard;
    procedure TestAHolderThatNeverLetsGoIsGivenUpOnInBoundedTime;
    procedure TestAHoldLongerThanOneWaitIsOutlastedByTheNextTry;
    procedure TestWithNobodyHoldingItAWriteAndAReadTakeOneTryAndNoWait;
    procedure TestGridCtrlCAndCtrlXCopyWhileTheClipboardIsHeld;
    procedure TestGridCtrlVPastesWhileTheClipboardIsHeld;
    procedure TestEditCopiesAndPastesWhileTheClipboardIsHeld;
    procedure TestMemoCopiesAndPastesWhileTheClipboardIsHeld;
    procedure TestTerminalCopiesAndPastesWhileTheClipboardIsHeld;
    procedure TestRichEditCopiesWhileTheClipboardIsHeld;
    procedure TestRichEditPastesTextAndRtfWhileTheClipboardIsHeld;
    procedure TestRichEditReadsEachFlavourWhileTheClipboardIsHeld;
    procedure TestDateTimePickerPastesWhileTheClipboardIsHeld;
    procedure TestPollsNeitherWaitNorTryAgain;
    procedure TestADescendantsOwnClipboardAnswersItsMenu;
    procedure TestOsc52MakesOnePlainTry;
    procedure TestAnOpenOfAnotherThreadOfTheApplicationIsWaitedFor;
    procedure TestAMissingFormatCostsOneTry;
    procedure TestEmptyOrAbsentAnswersAreNotTriedAgain;
    procedure TestDBImageCopiesAndPastesWhileTheClipboardIsHeld;
  end;
{$ENDIF}

implementation

uses
  FileUtil
  {$IFDEF LCLWin32}
  , Windows, Forms, Controls, Graphics, LCLType, DateUtils,
  tyControls.PlatformWS, tyControls.Win32WS, tyControls.Edit, tyControls.Memo,
  tyControls.Columns, tyControls.Grid, tyControls.Terminal, tyControls.RichEdit, tyControls.DateTimePicker,
  tyControls.TextMenu, tyControls.DB.Image
  {$ENDIF};

{ ---- the source guard ---------------------------------------------------------------------- }

{ AText with its comments and string literals blanked out (Pascal: //, { }, (* *), '...'). }
function CodeOnly(const AText: string): string;
var
  i, n: Integer;
begin
  Result := AText;
  n := Length(Result);
  i := 1;
  while i <= n do
  begin
    if (Result[i] = '/') and (i < n) and (Result[i + 1] = '/') then
    begin
      while (i <= n) and not (Result[i] in [#10, #13]) do begin Result[i] := ' '; Inc(i); end;
    end
    else if Result[i] = '{' then
    begin
      while (i <= n) and (Result[i] <> '}') do
      begin
        if not (Result[i] in [#10, #13]) then Result[i] := ' ';
        Inc(i);
      end;
      if i <= n then begin Result[i] := ' '; Inc(i); end;
    end
    else if (Result[i] = '(') and (i < n) and (Result[i + 1] = '*') then
    begin
      while (i <= n) and not ((Result[i] = '*') and (i < n) and (Result[i + 1] = ')')) do
      begin
        if not (Result[i] in [#10, #13]) then Result[i] := ' ';
        Inc(i);
      end;
      if i <= n then begin Result[i] := ' '; Result[i + 1] := ' '; Inc(i, 2); end;
    end
    else if Result[i] = '''' then
    begin
      Result[i] := ' ';
      Inc(i);
      while (i <= n) and (Result[i] <> '''') and not (Result[i] in [#10, #13]) do
      begin
        Result[i] := ' ';
        Inc(i);
      end;
      if (i <= n) and (Result[i] = '''') then begin Result[i] := ' '; Inc(i); end;
    end
    else
      Inc(i);
  end;
end;

procedure TClipboardRoute632Test.TestNoControlUnitUsesClipboardAsTextBare;
var
  dir, code, name: string;
  files, sl: TStringList;
  i, k, seen: Integer;
begin
  dir := ExtractFilePath(ParamStr(0)) + '..' + PathDelim;
  files := FindAllFiles(dir + 'source', '*.pas;*.inc', True);
  sl := TStringList.Create;
  try
    AssertTrue('the source tree is found', files.Count > 0);
    k := files.Count;
    FindAllFiles(files, dir + 'designtime', '*.pas;*.inc', True);
    AssertTrue('the design-time tree is found', files.Count > k);
    seen := 0;
    for i := 0 to files.Count - 1 do
    begin
      name := ExtractFileName(files[i]);
      sl.LoadFromFile(files[i]);
      code := CodeOnly(sl.Text);
      sl.Text := code;
      for k := 0 to sl.Count - 1 do
        if Pos('clipboard.astext', LowerCase(sl[k])) > 0 then
        begin
          if SameText(name, 'tyControls.PlatformWS.pas') then
          begin
            Inc(seen);
            Continue;
          end;
          Fail(Format('%s:%d reads or writes the clipboard''s text bare; use TyClipboardGetText / '
            + 'TyClipboardSetText (tyControls.PlatformWS, #632)', [name, k + 1]));
        end;
    end;
    { the guard looks at real code: the facade itself is where AsText is (read and written) }
    AssertTrue('the guard sees the facade''s own Clipboard.AsText', seen >= 2);
  finally
    sl.Free;
    files.Free;
  end;
end;

{$IFDEF LCLWin32}

{ ---- the other program --------------------------------------------------------------------- }

const
  HWND_MESSAGE = HWND(-3);   // a message-only window's parent (not in FPC's Windows unit)
  { A holder lets go at the latest after this, whatever it waits for: no test hangs. }
  CHolderCap = 10000;

type
  { When the other program lets go of the clipboard. Not on a timer: on a loaded machine (the
    gate runs ten test processes at once) a timer would race the 250 ms waits.
    hmSecondTry: once the second try of an operation has begun (a pause between tries is
    asked for: TyWin32ClipboardPauseMs moves) and its wait has found the clipboard taken
    (TyWin32ClipboardSleeps moves after that). So the first try always fails -- its wait runs
    out, its operation finds the clipboard taken, what a second watcher taking it between the
    wait and the operation does on a real machine -- and the second try gets through only by
    waiting, well inside its 250 ms. Neither the wait alone nor the retry alone gets through,
    nor a retry whose wait does not wait.
    hmWhenTold: when the test says so (Release): a program that does not let go. }
  THoldMode = (hmSecondTry, hmWhenTold);

  { Opens the clipboard from its own thread, says so, holds it as its mode says, closes it. }
  TClipHolder = class(TThread)
  private
    FMode: THoldMode;
    FPause0, FSleeps1: Integer;
    FHas: PRTLEvent;
    FGot: Boolean;
    FLetGo: Boolean;
    FNoWindow: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(AMode: THoldMode; ANoWindow: Boolean = False);
    destructor Destroy; override;
  end;

  TGridCrack = class(TTyStringGrid);
  TTerminalCrack = class(TTyTerminalView);
  TDBImageCrack = class(TTyDBImage);
  TPickerCrack = class(TTyDateTimePicker);
  TRichCrack = class(TTyRichEdit);

  { An edit and a memo with a clipboard of their own, as a descendant or a headless test makes
    one: ReadClipboardText overridden. }
  TOwnClipEdit = class(TTyEdit)
  protected
    function ReadClipboardText: string; override;
  public
    Own: string;
  end;

  TOwnClipMemo = class(TTyMemo)
  protected
    function ReadClipboardText: string; override;
  public
    Own: string;
  end;

  { A rich edit whose clipboard flavours are its own and say there is nothing. }
  TNoFlavourRich = class(TTyRichEdit)
  protected
    function ClipboardFlavours: TTyRichClipFlavours; override;
  public
    Asked: Integer;
  end;

function TNoFlavourRich.ClipboardFlavours: TTyRichClipFlavours;
begin
  Inc(Asked);
  Result := [];
end;

function TOwnClipEdit.ReadClipboardText: string;
begin
  Result := Own;
end;

function TOwnClipMemo.ReadClipboardText: string;
begin
  Result := Own;
end;

constructor TClipHolder.Create(AMode: THoldMode; ANoWindow: Boolean);
begin
  FMode := AMode;
  FNoWindow := ANoWindow;
  FPause0 := TyWin32ClipboardPauseMs;
  FHas := RTLEventCreate;
  inherited Create(False);
end;

destructor TClipHolder.Destroy;
begin
  RTLEventDestroy(FHas);
  inherited Destroy;
end;

procedure TClipHolder.Execute;
var
  t0: QWord;
  wnd: HWND;
begin
  { Opened for a window of this thread's own, as a program does, not for no window: for no
    window the open belongs to the process (MSDN: "the current task"), and another thread of
    the same process opening it for no window then succeeds -- and its close closes ours. }
  wnd := CreateWindowExW(0, 'STATIC', nil, 0, 0, 0, 0, 0, HWND_MESSAGE, 0, HInstance, nil);
  try
    { (a real watcher of this machine may have it for a moment: wait for it like anyone) }
    t0 := GetTickCount64;
    repeat
      if FNoWindow then
        FGot := OpenClipboard(0)
      else
        FGot := (wnd <> 0) and OpenClipboard(wnd);
      if not FGot then Sleep(1);
    until FGot or (GetTickCount64 - t0 > 3000);
    RTLEventSetEvent(FHas);
    if not FGot then Exit;
    t0 := GetTickCount64;
    if FMode = hmSecondTry then
    begin
      while not FLetGo and (GetTickCount64 - t0 < CHolderCap)
        and (TyWin32ClipboardPauseMs = FPause0) do
        Sleep(1);
      FSleeps1 := TyWin32ClipboardSleeps;
      while not FLetGo and (GetTickCount64 - t0 < CHolderCap)
        and (TyWin32ClipboardSleeps = FSleeps1) do
        Sleep(1);
    end
    else
      while not FLetGo and (GetTickCount64 - t0 < CHolderCap) do
        Sleep(1);
    CloseClipboard;
  finally
    if wnd <> 0 then DestroyWindow(wnd);
  end;
end;

{ Somebody else takes the clipboard, until AMode says to let go. Returns once it has it. }
function Hold(AMode: THoldMode = hmSecondTry; ANoWindow: Boolean = False): TClipHolder;
begin
  Result := TClipHolder.Create(AMode, ANoWindow);
  RTLEventWaitFor(Result.FHas, 5000);
  if not Result.FGot then
  begin
    Result.WaitFor;
    FreeAndNil(Result);
    raise Exception.Create('setup: the holder thread could not open the clipboard');
  end;
end;

procedure Release(var AHolder: TClipHolder);
begin
  if AHolder = nil then Exit;
  AHolder.FLetGo := True;
  AHolder.WaitFor;
  FreeAndNil(AHolder);
end;

{ The test's own access to the clipboard: the Win32 API, waiting out the machine's watchers. }
procedure OpenRaw;
var
  start: QWord;
begin
  start := GetTickCount64;
  while not OpenClipboard(0) do
  begin
    if GetTickCount64 - start > 3000 then
      raise Exception.Create('setup: the clipboard could not be opened for 3 s');
    Sleep(1);
  end;
end;

{ What another program puts there: AText as Unicode text, and the RTF when ARtf <> ''. }
{ Nothing on the clipboard at all. }
procedure RawEmpty;
begin
  OpenRaw;
  try
    EmptyClipboard;
  finally
    CloseClipboard;
  end;
end;

procedure RawPut(const AText: string; const ARtf: RawByteString = '');
var
  w: UnicodeString;
  h: HGLOBAL;
  p: Pointer;
begin
  OpenRaw;
  try
    EmptyClipboard;
    w := UTF8Decode(AText);
    h := GlobalAlloc(GMEM_MOVEABLE, (Length(w) + 1) * SizeOf(WideChar));
    p := GlobalLock(h);
    Move(PWideChar(w)^, p^, (Length(w) + 1) * SizeOf(WideChar));
    GlobalUnlock(h);
    SetClipboardData(CF_UNICODETEXT, h);
    if ARtf <> '' then
    begin
      h := GlobalAlloc(GMEM_MOVEABLE, Length(ARtf) + 1);
      p := GlobalLock(h);
      Move(PAnsiChar(ARtf)^, p^, Length(ARtf) + 1);
      GlobalUnlock(h);
      SetClipboardData(RegisterClipboardFormatW(PWideChar(UnicodeString(TyRichClipboardRtfName))), h);
    end;
  finally
    CloseClipboard;
  end;
end;

{ ABytes under the registered format AName, alone on the clipboard. }
procedure RawPutFormat(const AName: string; const ABytes: RawByteString);
var
  h: HGLOBAL;
  p: Pointer;
begin
  OpenRaw;
  try
    EmptyClipboard;
    h := GlobalAlloc(GMEM_MOVEABLE, Length(ABytes));
    p := GlobalLock(h);
    Move(PAnsiChar(ABytes)^, p^, Length(ABytes));
    GlobalUnlock(h);
    SetClipboardData(RegisterClipboardFormatW(PWideChar(UnicodeString(AName))), h);
  finally
    CloseClipboard;
  end;
end;

{ A bitmap AW x AH, as another program copies one. }
procedure RawPutBitmap(AW, AH: Integer);
var
  dc: HDC;
  bmp: HBITMAP;
begin
  dc := GetDC(0);
  bmp := CreateCompatibleBitmap(dc, AW, AH);
  ReleaseDC(0, dc);
  OpenRaw;
  try
    EmptyClipboard;
    SetClipboardData(CF_BITMAP, bmp);
  finally
    CloseClipboard;
  end;
end;

function RawText: string;
var
  h: HANDLE;
  p: PWideChar;
begin
  Result := '';
  OpenRaw;
  try
    h := GetClipboardData(CF_UNICODETEXT);
    if h = 0 then Exit;
    p := GlobalLock(h);
    if p <> nil then
    try
      Result := UTF8Encode(UnicodeString(p));
    finally
      GlobalUnlock(h);
    end;
  finally
    CloseClipboard;
  end;
end;

{ Until the machine's watchers have looked at the last change: the clipboard opens every time
  for 150 ms in a row (3 s at most). }
procedure SettleClipboard;
var
  start, quiet: QWord;
begin
  start := GetTickCount64;
  quiet := GetTickCount64;
  while (GetTickCount64 - quiet < 150) and (GetTickCount64 - start < 3000) do
  begin
    if OpenClipboard(0) then
      CloseClipboard
    else
      quiet := GetTickCount64;
    Sleep(2);
  end;
end;

var
  WidgetSetReady: Boolean = False;

procedure TClipboardBusy632Test.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  FForm := TForm.CreateNew(nil);
  TForm(FForm).SetBounds(-4000, -4000, 500, 400);
end;

procedure TClipboardBusy632Test.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TClipboardBusy632Test.TestSetTextGoesInWhileAnotherProgramHasTheClipboard;
var
  h: TClipHolder;
  ok: Boolean;
begin
  RawPut('before');
  h := Hold;
  try
    ok := TyClipboardSetText('632-set');
  finally
    Release(h);
  end;
  AssertTrue('the write reports it went in', ok);
  AssertEquals('and it is on the system clipboard', '632-set', RawText);
end;

procedure TClipboardBusy632Test.TestGetTextReadsWhileAnotherProgramHasTheClipboard;
var
  h: TClipHolder;
  s: string;
begin
  RawPut('632-get');
  h := Hold;
  try
    s := TyClipboardGetText;
  finally
    Release(h);
  end;
  AssertEquals('the read gets what is there', '632-get', s);
end;

procedure TClipboardBusy632Test.TestAHolderThatNeverLetsGoIsGivenUpOnInBoundedTime;
var
  h: TClipHolder;
  ok: Boolean;
  s: string;
  writes, reads, wpause, rpause: Integer;
begin
  RawPut('kept');
  { it lets go only after both calls have come back }
  h := Hold(hmWhenTold);
  try
    writes := TyClipboardAttempts;
    wpause := TyWin32ClipboardPauseMs;
    ok := TyClipboardSetText('lost');
    writes := TyClipboardAttempts - writes;
    wpause := TyWin32ClipboardPauseMs - wpause;
    reads := TyClipboardAttempts;
    rpause := TyWin32ClipboardPauseMs;
    s := TyClipboardGetText;
    reads := TyClipboardAttempts - reads;
    rpause := TyWin32ClipboardPauseMs - rpause;
  finally
    Release(h);
  end;
  AssertFalse('the write reports it did not go in', ok);
  AssertEquals('the write was tried four times, no more', 4, writes);
  AssertEquals('with pauses of 20, 40 and 60 ms between the tries', 120, wpause);
  AssertEquals('so was the read', 4, reads);
  AssertEquals('with the same pauses', 120, rpause);
  AssertEquals('the read gives nothing', '', s);
  AssertEquals('the clipboard holds what it held', 'kept', RawText);
end;

{ The first try's wait runs out and its operation fails; the holder lets go as the second try
  begins, whose wait then finds the clipboard free. One wait and one try would not do. }
procedure TClipboardBusy632Test.TestAHoldLongerThanOneWaitIsOutlastedByTheNextTry;
var
  h: TClipHolder;
  ok: Boolean;
  s: string;
  att, pause: Integer;
begin
  RawPut('before');
  h := Hold;
  try
    att := TyClipboardAttempts;
    pause := TyWin32ClipboardPauseMs;
    ok := TyClipboardSetText('632-later');
    att := TyClipboardAttempts - att;
    pause := TyWin32ClipboardPauseMs - pause;
  finally
    Release(h);
  end;
  { a watcher of this machine can take the clipboard between the second try's wait and LCL's
    open, which makes it the third: at least the second, after at least one pause }
  AssertTrue('the write went in', ok);
  AssertTrue('not on the first try', att >= 2);
  AssertTrue('after at least one pause of 20 ms', pause >= 20);
  AssertEquals('it is on the system clipboard', '632-later', RawText);

  RawPut('632-read-later');
  h := Hold;
  try
    s := TyClipboardGetText;
  finally
    Release(h);
  end;
  AssertEquals('the read gets it too', '632-read-later', s);
end;

procedure TClipboardBusy632Test.TestWithNobodyHoldingItAWriteAndAReadTakeOneTryAndNoWait;
var
  att, sleeps, pause: Integer;
  ok: Boolean;
  s: string;
begin
  RawPut('before');
  SettleClipboard;
  att := TyClipboardAttempts;
  sleeps := TyWin32ClipboardSleeps;
  pause := TyWin32ClipboardPauseMs;
  ok := TyClipboardSetText('quick-632');
  AssertTrue('the write went in', ok);
  AssertEquals('one try', 1, TyClipboardAttempts - att);
  AssertEquals('and no wait', 0, TyWin32ClipboardSleeps - sleeps);
  AssertEquals('and no pause', 0, TyWin32ClipboardPauseMs - pause);
  { the read follows at once. The machine's watchers react to the write just made, so how long
    its wait for the clipboard takes is theirs to say; that it is one try is ours. }
  att := TyClipboardAttempts;
  s := TyClipboardGetText;
  AssertEquals('the read gets it', 'quick-632', s);
  AssertEquals('in one try', 1, TyClipboardAttempts - att);
  AssertEquals('so no pause either', 0, TyWin32ClipboardPauseMs - pause);
  AssertEquals('and it is on the system clipboard', 'quick-632', RawText);
end;

function NewGrid(AForm: TObject): TGridCrack;
var
  i: Integer;
begin
  Result := TGridCrack.Create(TForm(AForm));
  Result.Parent := TForm(AForm);
  Result.SetBounds(0, 0, 400, 300);
  for i := 0 to 2 do
    (Result.Header.Columns.Add as TTyColumn).Width := 80;
  Result.RowCount := 5;
end;

procedure TClipboardBusy632Test.TestGridCtrlCAndCtrlXCopyWhileTheClipboardIsHeld;
var
  g: TGridCrack;
  h: TClipHolder;
  k: Word;
begin
  g := NewGrid(FForm);
  g.Cells[0, 0] := 'copy-632';
  g.SelectRange(0, 0, 0, 0);
  RawPut('before');
  h := Hold;
  try
    k := Ord('C');
    g.KeyDown(k, [ssCtrl]);
  finally
    Release(h);
  end;
  AssertEquals('Ctrl+C took the cell', 'copy-632', Trim(RawText));

  g.Cells[1, 0] := 'cut-632';
  g.SelectRange(1, 0, 1, 0);
  h := Hold;
  try
    k := Ord('X');
    g.KeyDown(k, [ssCtrl]);
  finally
    Release(h);
  end;
  AssertEquals('Ctrl+X took the cell', 'cut-632', Trim(RawText));
  AssertEquals('and cleared it', '', g.Cells[1, 0]);
end;

procedure TClipboardBusy632Test.TestGridCtrlVPastesWhileTheClipboardIsHeld;
var
  g: TGridCrack;
  h: TClipHolder;
  k: Word;
begin
  g := NewGrid(FForm);
  g.MoveCursor(0, 0);
  RawPut('p1'#9'p2');
  h := Hold;
  try
    k := Ord('V');
    g.KeyDown(k, [ssCtrl]);
  finally
    Release(h);
  end;
  AssertEquals('Ctrl+V filled the first cell', 'p1', g.Cells[0, 0]);
  AssertEquals('and the second', 'p2', g.Cells[1, 0]);
end;

procedure TClipboardBusy632Test.TestEditCopiesAndPastesWhileTheClipboardIsHeld;
var
  e: TTyEdit;
  h: TClipHolder;
begin
  e := TTyEdit.Create(TForm(FForm));
  e.Parent := TForm(FForm);
  e.Text := 'edit-632';
  e.SelectAll;
  RawPut('before');
  h := Hold;
  try
    e.CopyToClipboard;
  finally
    Release(h);
  end;
  AssertEquals('the copy went in', 'edit-632', RawText);

  RawPut('pasted-632');
  e.Text := '';
  h := Hold;
  try
    e.PasteFromClipboard;
  finally
    Release(h);
  end;
  AssertEquals('the paste came out', 'pasted-632', e.Text);
end;

procedure TClipboardBusy632Test.TestMemoCopiesAndPastesWhileTheClipboardIsHeld;
var
  m: TTyMemo;
  h: TClipHolder;
begin
  m := TTyMemo.Create(TForm(FForm));
  m.Parent := TForm(FForm);
  m.Text := 'memo-632';
  m.SelectAll;
  RawPut('before');
  h := Hold;
  try
    m.CopyToClipboard;
  finally
    Release(h);
  end;
  AssertEquals('the copy went in', 'memo-632', RawText);

  RawPut('pasted-632');
  m.Text := '';
  h := Hold;
  try
    m.PasteFromClipboard;
  finally
    Release(h);
  end;
  AssertEquals('the paste came out', 'pasted-632', m.Text);
end;

procedure TClipboardBusy632Test.TestTerminalCopiesAndPastesWhileTheClipboardIsHeld;
var
  t: TTerminalCrack;
  h: TClipHolder;
  s: string;
begin
  t := TTerminalCrack.Create(TForm(FForm));
  RawPut('before');
  h := Hold;
  try
    t.WriteClipboardText('term-632');
  finally
    Release(h);
  end;
  AssertEquals('the copy went in', 'term-632', RawText);

  RawPut('pasted-632');
  h := Hold;
  try
    s := t.ReadClipboardText;
  finally
    Release(h);
  end;
  AssertEquals('the paste came out', 'pasted-632', s);
end;

procedure TClipboardBusy632Test.TestRichEditCopiesWhileTheClipboardIsHeld;
var
  r: TTyRichEdit;
  h: TClipHolder;
begin
  r := TTyRichEdit.Create(TForm(FForm));
  r.Parent := TForm(FForm);
  r.SetBounds(0, 0, 300, 200);
  r.Lines.Text := 'rich-632';
  r.SelectAll;
  RawPut('before');
  h := Hold;
  try
    r.CopyToClipboard;
  finally
    Release(h);
  end;
  AssertEquals('the copy went in', 'rich-632', Trim(RawText));
end;

procedure TClipboardBusy632Test.TestRichEditPastesTextAndRtfWhileTheClipboardIsHeld;
var
  r: TTyRichEdit;
  h: TClipHolder;
begin
  r := TTyRichEdit.Create(TForm(FForm));
  r.Parent := TForm(FForm);
  r.SetBounds(0, 0, 300, 200);
  RawPut('plain-632');
  h := Hold;
  try
    r.PasteFromClipboard(rpaText);
  finally
    Release(h);
  end;
  AssertEquals('the text came out', 'plain-632', Trim(r.Lines.Text));

  r.Lines.Text := '';
  RawPut('plain-632', '{\rtf1\ansi rtf-632\par}');
  h := Hold;
  try
    r.PasteFromClipboard;
  finally
    Release(h);
  end;
  AssertEquals('the RTF came out, not the text', 'rtf-632', Trim(r.Lines.Text));
end;

{ A paste reads the formats first and the content after: one hold covers only the first of
  them. So each read is held on its own here, through the seams the paste calls. }
procedure TClipboardBusy632Test.TestRichEditReadsEachFlavourWhileTheClipboardIsHeld;
var
  r: TRichCrack;
  h: TClipHolder;
  rtf: RawByteString;
  kind: TTyRichImageKind;
  bytes: TBytes;
  ok: Boolean;
begin
  r := TRichCrack.Create(TForm(FForm));
  r.Parent := TForm(FForm);
  RawPut('plain-632', '{\rtf1\ansi rtf-632\par}');
  h := Hold;
  try
    rtf := r.ReadClipboardRtf;
  finally
    Release(h);
  end;
  AssertTrue('the RTF is read', Pos('rtf-632', rtf) > 0);
  h := Hold;
  try
    AssertEquals('and the text', 'plain-632', r.ReadClipboardText);
  finally
    Release(h);
  end;

  { CF_DIB (the picture formats' second on Win32), which the system makes of a bitmap }
  RawPutBitmap(7, 3);
  h := Hold;
  try
    ok := r.ReadClipboardPicture(1, kind, bytes);
  finally
    Release(h);
  end;
  AssertTrue('the DIB is asked for', ok);
  AssertTrue('and read', Length(bytes) > 0);

  { the last: what LCL takes for a picture (FindPictureFormatID), a PNG under its MIME name }
  RawPutFormat('image/png', 'png-632');
  bytes := nil;
  h := Hold;
  try
    ok := r.ReadClipboardPicture(2, kind, bytes);
  finally
    Release(h);
  end;
  AssertTrue('LCL''s picture format is asked for', ok);
  AssertTrue('and read', (Length(bytes) >= 7) and (Copy(TEncoding.ASCII.GetString(bytes), 1, 7) = 'png-632'));
end;

procedure TClipboardBusy632Test.TestDateTimePickerPastesWhileTheClipboardIsHeld;
var
  p: TPickerCrack;
  h: TClipHolder;
  k: Word;
begin
  p := TPickerCrack.Create(TForm(FForm));
  p.Parent := TForm(FForm);
  p.SetBounds(0, 0, 200, 24);
  p.DateFormat := 'yyyy-mm-dd';
  p.DateTime := EncodeDateTime(2026, 12, 9, 8, 30, 0, 0);
  p.ParseInput := True;
  k := VK_F2;
  p.KeyDown(k, []);
  AssertTrue('setup: typing', p.TextEntry);
  RawPut('2027-01-31');
  h := Hold;
  try
    k := VK_V;
    p.KeyDown(k, [ssCtrl]);
  finally
    Release(h);
  end;
  k := VK_RETURN;
  p.KeyDown(k, []);
  AssertEquals('the pasted date was taken', EncodeDate(2027, 1, 31), DateOf(p.DateTime), 0);
end;

{ "Can I paste?" is asked when a menu pops up and, for the rich edit's paste action, at every
  action update. It must neither wait for a clipboard another program holds open nor try again:
  the polls answer with no sleep and no pause asked for. On Win32 the text polls do not open the
  clipboard at all, so they see the text even then. The paste itself, an operation, still waits
  and gets it. }
procedure TClipboardBusy632Test.TestPollsNeitherWaitNorTryAgain;
var
  h: TClipHolder;
  e: TTyEdit;
  m: TTyMemo;
  t: TTerminalCrack;
  r: TTyRichEdit;
  sleeps, pause, reads: Integer;
  hasMenu, hasEdit, hasMemo, hasTerm: Boolean;
begin
  e := TTyEdit.Create(TForm(FForm));
  e.Parent := TForm(FForm);
  m := TTyMemo.Create(TForm(FForm));
  m.Parent := TForm(FForm);
  t := TTerminalCrack.Create(TForm(FForm));
  r := TTyRichEdit.Create(TForm(FForm));
  r.Parent := TForm(FForm);
  r.SetBounds(0, 0, 300, 200);
  RawPut('poll-632');
  h := Hold(hmWhenTold);
  try
    sleeps := TyWin32ClipboardSleeps;
    pause := TyWin32ClipboardPauseMs;
    reads := TyClipboardAttempts;
    hasMenu := TyClipboardHasText;
    hasEdit := (e as ITyTextEditActions).TeCanPaste;
    hasMemo := (m as ITyTextEditActions).TeCanPaste;
    hasTerm := t.ClipboardHasText;
    r.CanPaste;   // (one plain try of LCL's: what it answers while the clipboard is held is LCL's)
    sleeps := TyWin32ClipboardSleeps - sleeps;
    pause := TyWin32ClipboardPauseMs - pause;
    reads := TyClipboardAttempts - reads;
  finally
    Release(h);
  end;
  AssertEquals('no poll waited', 0, sleeps);
  AssertEquals('none tried again', 0, pause);
  AssertEquals('none read the clipboard', 0, reads);
  AssertTrue('the text menu sees the text all the same', hasMenu);
  AssertTrue('so does the edit''s menu', hasEdit);
  AssertTrue('and the memo''s', hasMemo);
  AssertTrue('and the terminal''s', hasTerm);

  h := Hold;
  try
    r.PasteFromClipboard(rpaText);
  finally
    Release(h);
  end;
  AssertEquals('the paste waits and gets it', 'poll-632', Trim(r.Lines.Text));
end;

{ An empty answer is tried again only when the clipboard does hold what was asked for: nothing
  there, or not that format, is one try. }
{ The menu's "can I paste" is asked of the system's clipboard without reading it -- unless the
  control reads a clipboard of its own (ReadClipboardText overridden): then that one answers, as
  it did before the poll stopped going through ReadClipboardText. }
procedure TClipboardBusy632Test.TestADescendantsOwnClipboardAnswersItsMenu;
var
  e: TOwnClipEdit;
  m: TOwnClipMemo;
  pe: TTyEdit;
  pm: TTyMemo;
begin
  e := TOwnClipEdit.Create(TForm(FForm));
  e.Parent := TForm(FForm);
  m := TOwnClipMemo.Create(TForm(FForm));
  m.Parent := TForm(FForm);
  pe := TTyEdit.Create(TForm(FForm));
  pe.Parent := TForm(FForm);
  pm := TTyMemo.Create(TForm(FForm));
  pm.Parent := TForm(FForm);

  RawPut('system-632');
  AssertFalse('its own clipboard is empty: the edit offers no paste, whatever the system holds',
    (e as ITyTextEditActions).TeCanPaste);
  AssertFalse('nor the memo', (m as ITyTextEditActions).TeCanPaste);
  AssertTrue('a plain edit asks the system', (pe as ITyTextEditActions).TeCanPaste);
  AssertTrue('a plain memo too', (pm as ITyTextEditActions).TeCanPaste);

  RawEmpty;
  e.Own := 'own';
  m.Own := 'own';
  AssertTrue('its own clipboard has text: the edit offers paste, the system''s being empty',
    (e as ITyTextEditActions).TeCanPaste);
  AssertTrue('and the memo', (m as ITyTextEditActions).TeCanPaste);
  AssertFalse('a plain edit: nothing to paste', (pe as ITyTextEditActions).TeCanPaste);
  AssertFalse('a plain memo: nothing to paste', (pm as ITyTextEditActions).TeCanPaste);
end;

procedure TClipboardBusy632Test.TestEmptyOrAbsentAnswersAreNotTriedAgain;
var
  g: TGridCrack;
  img: TDBImageCrack;
  r: TRichCrack;
  k: Word;
  att, pause, sleeps: Integer;
  s: string;
  rtf: RawByteString;
begin
  RawEmpty;
  SettleClipboard;
  att := TyClipboardAttempts;
  pause := TyWin32ClipboardPauseMs;
  sleeps := TyWin32ClipboardSleeps;
  s := TyClipboardGetText;
  AssertEquals('an empty clipboard reads nothing', '', s);
  AssertEquals('in one try', 1, TyClipboardAttempts - att);
  AssertEquals('no pause', 0, TyWin32ClipboardPauseMs - pause);
  AssertEquals('no wait', 0, TyWin32ClipboardSleeps - sleeps);

  g := NewGrid(FForm);
  g.MoveCursor(0, 0);
  pause := TyWin32ClipboardPauseMs;
  k := Ord('V');
  g.KeyDown(k, [ssCtrl]);
  AssertEquals('a grid paste with nothing to paste: one try', 0, TyWin32ClipboardPauseMs - pause);
  AssertEquals('and nothing pasted', '', g.Cells[0, 0]);

  img := TDBImageCrack.Create(TForm(FForm));
  pause := TyWin32ClipboardPauseMs;
  img.PasteFromClipboard;
  AssertEquals('a DB image paste with nothing to paste: one try', 0, TyWin32ClipboardPauseMs - pause);

  RawPut('text only');
  r := TRichCrack.Create(TForm(FForm));
  r.Parent := TForm(FForm);
  pause := TyWin32ClipboardPauseMs;
  rtf := r.ReadClipboardRtf;
  AssertEquals('no RTF with text only', '', rtf);
  AssertEquals('found in one try', 0, TyWin32ClipboardPauseMs - pause);
end;

procedure TClipboardBusy632Test.TestDBImageCopiesAndPastesWhileTheClipboardIsHeld;
var
  img: TDBImageCrack;
  pic: TPicture;
  h: TClipHolder;
  has: Boolean;
begin
  img := TDBImageCrack.Create(TForm(FForm));
  pic := TPicture.Create;
  try
    pic.Bitmap.SetSize(5, 4);
    RawPut('before');
    h := Hold;
    try
      img.WriteClipboardPicture(pic);
    finally
      Release(h);
    end;
    AssertFalse('the copy went in: the text that was there is gone',
      IsClipboardFormatAvailable(CF_UNICODETEXT));
    AssertTrue('a bitmap is there', IsClipboardFormatAvailable(CF_BITMAP));

    RawPutBitmap(7, 3);
    pic.Clear;
    h := Hold;
    try
      has := img.ClipboardHasPicture;
    finally
      Release(h);
    end;
    AssertTrue('a picture is seen', has);
    h := Hold;
    try
      img.ReadClipboardPicture(pic);
    finally
      Release(h);
    end;
    AssertEquals('the picture came out', 7, pic.Width);
    AssertEquals('all of it', 3, pic.Height);
  finally
    pic.Free;
  end;
end;

{ Another thread of this application has the clipboard open for no window -- such an open
  belongs to the whole process. The wait opens for the application's window, so it waits like
  LCL's write does, instead of opening it again for no window and closing it under that thread. }
procedure TClipboardBusy632Test.TestAnOpenOfAnotherThreadOfTheApplicationIsWaitedFor;
var
  h: TClipHolder;
  ok: Boolean;
  att: Integer;
begin
  RawPut('kept-632');
  h := Hold(hmWhenTold, True);
  try
    att := TyClipboardAttempts;
    ok := TyClipboardSetText('not-now-632');
    att := TyClipboardAttempts - att;
  finally
    Release(h);
  end;
  AssertFalse('the write did not go in while the other thread had the clipboard', ok);
  AssertEquals('it was tried four times', 4, att);
  AssertEquals('the clipboard holds what it held', 'kept-632', RawText);
end;

{ OSC 52 is handled in the middle of the parser with what the remote program sent: the clipboard
  gets one plain try, read and write, and no wait. The user's own paste in the same terminal
  still waits. }
procedure TClipboardBusy632Test.TestOsc52MakesOnePlainTry;
var
  t: TTerminalCrack;
  h: TClipHolder;
  wsl, wpa, wat, rsl, rpa, rat, pause: Integer;
  s: string;
begin
  t := TTerminalCrack.Create(TForm(FForm));
  t.Parent := TForm(FForm);
  t.Osc52 := to52ReadWrite;
  RawPut('osc-old');
  h := Hold(hmWhenTold);
  try
    wsl := TyWin32ClipboardSleeps; wpa := TyWin32ClipboardPauseMs; wat := TyClipboardAttempts;
    t.WriteSync(#27']52;c;aGVsbG8='#7);   // write "hello"
    wsl := TyWin32ClipboardSleeps - wsl; wpa := TyWin32ClipboardPauseMs - wpa;
    wat := TyClipboardAttempts - wat;
    rsl := TyWin32ClipboardSleeps; rpa := TyWin32ClipboardPauseMs; rat := TyClipboardAttempts;
    t.WriteSync(#27']52;c;?'#7);          // the query
    rsl := TyWin32ClipboardSleeps - rsl; rpa := TyWin32ClipboardPauseMs - rpa;
    rat := TyClipboardAttempts - rat;
  finally
    Release(h);
  end;
  AssertEquals('the OSC 52 write: no wait', 0, wsl);
  AssertEquals('no pause', 0, wpa);
  AssertEquals('one try', 1, wat);
  AssertEquals('the OSC 52 query: no wait', 0, rsl);
  AssertEquals('no pause', 0, rpa);
  AssertEquals('one try', 1, rat);
  AssertEquals('the write found the clipboard taken and was dropped, as LCL drops it',
    'osc-old', RawText);

  pause := TyWin32ClipboardPauseMs;
  h := Hold;
  try
    s := t.ReadClipboardText;   // what the user's paste reads
  finally
    Release(h);
  end;
  AssertEquals('the user''s paste waits and gets it', 'osc-old', s);
  AssertTrue('after a pause', TyWin32ClipboardPauseMs - pause >= 20);
end;

{ A paste of a format nobody takes, a DB image paste of text, a rich edit whose own flavours
  say nothing: one try each -- what the clipboard holds was listed, it is just not for us. }
procedure TClipboardBusy632Test.TestAMissingFormatCostsOneTry;
var
  img: TDBImageCrack;
  r: TTyRichEdit;
  nr: TNoFlavourRich;
  pause, sleeps: Integer;
begin
  RawPut('text only');
  img := TDBImageCrack.Create(TForm(FForm));
  SettleClipboard;   // (the machine's watchers looking at the text just put there are not us)
  pause := TyWin32ClipboardPauseMs;
  img.PasteFromClipboard;
  AssertEquals('a DB image paste with only text there: one try', 0, TyWin32ClipboardPauseMs - pause);

  RawPutFormat('TyControls632Private', 'nobody takes this');
  r := TTyRichEdit.Create(TForm(FForm));
  r.Parent := TForm(FForm);
  r.SetBounds(0, 0, 300, 200);
  SettleClipboard;
  pause := TyWin32ClipboardPauseMs;
  sleeps := TyWin32ClipboardSleeps;
  r.PasteFromClipboard;
  AssertEquals('a rich edit paste of a format nobody takes: one try', 0, TyWin32ClipboardPauseMs - pause);
  AssertEquals('and no wait', 0, TyWin32ClipboardSleeps - sleeps);
  AssertEquals('nothing pasted', '', Trim(r.Lines.Text));

  RawPut('text for nobody');
  nr := TNoFlavourRich.Create(TForm(FForm));
  nr.Parent := TForm(FForm);
  nr.SetBounds(0, 0, 300, 200);
  pause := TyWin32ClipboardPauseMs;
  nr.PasteFromClipboard;
  AssertEquals('its own flavours are asked once', 1, nr.Asked);
  AssertEquals('and no pause is asked for', 0, TyWin32ClipboardPauseMs - pause);
end;

{$ENDIF}

initialization
  RegisterTest(TClipboardRoute632Test);
  {$IFDEF LCLWin32}
  RegisterTest(TClipboardBusy632Test);
  {$ENDIF}
end.
