unit test.richedit.formats;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyControls.RichEdit;

type
  TTyRichFormatsTest = class(TTestCase)
  private
    R: TTyRichEdit;
    Doc, Other: string;
    Calls: Integer;
    procedure Cancel(Sender: TObject; ADone, ATotal: Int64; var ACancel: Boolean);
    procedure Edited;
    procedure StillEdited;
    procedure RejectReplacement(const APath: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure AutoUsesSignatureBeforeExtension;
    procedure AutomaticStreamNeedsCertainty;
    procedure NameOverridesSwitchExtensionAndPlainText;
    procedure BuiltinNamesBypassHandlers;
    procedure UnknownNamesDoNotTouchDocumentOrFile;
    procedure FailedLoadPreservesHistoryAndFile;
    procedure CancelledLoadPreservesHistoryAndFile;
    procedure SuccessfulImportPublishesOnlyCompletedContent;
    procedure FailedSaveAndCancelledSavePreserveTarget;
    procedure SavingUsesReadOnlyContent;
    procedure ExportKeepsDocumentAndHistory;
    procedure CheckBeforeReplaceCanRefuse;
    procedure WalkingGuardsDocumentAndReleasesOnException;
    procedure DisabledAutomaticSaveSkipsHandler;
    procedure RejectImportDuringLinesUpdate;
    procedure CancelCannotChangeTheSavedPoint;
    procedure LongRtfPreambleSurvivesDetection;
    procedure ShortReadsDoNotTruncateProbe;
    procedure ImportStartsFromAClearedDocument;
    procedure HandlerConstructorRuns;
    procedure SaveInPlaceAfterSignature;
    procedure SaveInPlaceThroughHandlerClaimingTxt;
    procedure SaveInPlaceAfterSwitchingCustomFormatsOff;
    procedure EmptyNameMeansAutomatic;
    procedure CustomFormatInEnumOverloadsNeedsAName;
    {$IFDEF MSWINDOWS}
    procedure FailedReplaceKeepsTheNewContent;
    procedure FailedRenameOfANewFileKeepsNothing;
    {$ENDIF}
    {$IF DEFINED(UNIX) OR DEFINED(MSWINDOWS)}
    procedure SaveThroughLinkUsesRequestedName;
    {$ENDIF}
  end;

implementation

uses
  {$IFDEF UNIX} BaseUnix, {$ENDIF}
  tyControls.RichEdit.Builder, tyControls.RichEdit.Visitor, tyControls.RichEdit.Formats,
  tyControls.StrConsts;

{$IFDEF MSWINDOWS}
function CreateSymbolicLinkW(Link, Target: PWideChar; Flags: LongWord): ByteBool; stdcall;
  external 'kernel32' name 'CreateSymbolicLinkW';
{$ENDIF}

type
  TOperation = (normal, broken, tryEdit, breakHistory);
  EBadInput = class(Exception);

  TShortStream = class(TStringStream)
    function Read(var Buffer; Count: LongInt): LongInt; override;
  end;

  TWords = class(TTyRichVisitor)
    Value: string;
    procedure Text(const S: string; const AChar: TTyRichCharInfo); override;
  end;

  TTestFormat = class(TTyRichFormatHandler)
    class function Name: string; override;
    class function Extensions: string; override;
    class function Sniff(const AHead: TBytes; const AFileName: string): TTyRichSniff; override;
    procedure Load(AStream: TStream; ABuilder: TTyRichBuilder;
      AContext: TTyRichFormatContext); override;
    procedure Save(ASource: TTyRichContent; AStream: TStream;
      AContext: TTyRichFormatContext); override;
  end;

  // Claims .txt besides .tiny: what a Markdown handler with '.md;.txt' does.
  TTxtFormat = class(TTestFormat)
    class function Name: string; override;
    class function Extensions: string; override;
  end;

  // Builds a paragraph and a table of equal columns: what the defaults it starts from show.
  TTableFormat = class(TTyRichFormatHandler)
    class function Name: string; override;
    class function Extensions: string; override;
    procedure Load(AStream: TStream; ABuilder: TTyRichBuilder;
      AContext: TTyRichFormatContext); override;
  end;

  // Sets a field in its own constructor; the control makes it through the class reference.
  TCtorFormat = class(TTyRichFormatHandler)
  private
    FReady: Boolean;
  public
    constructor Create; override;
    class function Name: string; override;
    class function Extensions: string; override;
    procedure Load(AStream: TStream; ABuilder: TTyRichBuilder;
      AContext: TTyRichFormatContext); override;
    procedure Save(ASource: TTyRichContent; AStream: TStream;
      AContext: TTyRichFormatContext); override;
  end;

  // What a walk shows of the defaults: the first run's font, the first paragraph, the table.
  TFacts = class(TTyRichVisitor)
    Value: string;
    procedure BeginParagraph(const APara: TTyRichParaInfo); override;
    procedure Text(const S: string; const AChar: TTyRichCharInfo); override;
    procedure BeginTable(const ATable: TTyRichTableInfo); override;
  end;

var
  Operation: TOperation;
  Control: TTyRichEdit;
  LastFile: string;
  Sniffs, HeadSize, Refused: Integer;
  CtorLoad, CtorSave: string;

function TShortStream.Read(var Buffer; Count: LongInt): LongInt;
begin
  if Count > 256 then Count := 256;
  Result := inherited Read(Buffer, Count);
end;

function ReadFileText(const AName: string): string;
var
  f: TFileStream;
begin
  f := TFileStream.Create(AName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, f.Size);
    if Length(Result) > 0 then f.ReadBuffer(Result[1], Length(Result));
  finally
    f.Free;
  end;
end;

procedure Put(const AName, S: string);
var
  f: TFileStream;
begin
  f := TFileStream.Create(AName, fmCreate);
  try
    if S <> '' then f.WriteBuffer(S[1], Length(S));
  finally
    f.Free;
  end;
end;

procedure AttemptEdit;
begin
  try
    Control.Clear;
  except
    on ETyRichEdit do Inc(Refused);
  end;
end;

procedure TWords.Text(const S: string; const AChar: TTyRichCharInfo);
begin
  if Operation = tryEdit then AttemptEdit;
  if Operation = broken then raise EBadInput.Create('visitor');
  Value := Value + S;
end;

class function TTestFormat.Name: string;
begin
  Result := 'small';
end;

class function TTestFormat.Extensions: string;
begin
  Result := '.tiny';
end;

class function TTestFormat.Sniff(const AHead: TBytes; const AFileName: string): TTyRichSniff;
begin
  Inc(Sniffs);
  HeadSize := Length(AHead);
  if (HeadSize > 0) and (AHead[0] = Ord('!')) then Exit(rsnYes);
  Result := rsnMaybe;
end;

procedure TTestFormat.Load(AStream: TStream; ABuilder: TTyRichBuilder;
  AContext: TTyRichFormatContext);
begin
  LastFile := AContext.FileName;
  ABuilder.Text('import ' + AContext.ReadAllText(AStream));
  if Operation = broken then raise EBadInput.Create('load');
  if Operation = tryEdit then AttemptEdit;
  if Operation = breakHistory then
  begin
    AContext.Control.ClearUndo;
    AContext.Control.Modified := False;
    AContext.Control.PlainText := False;
  end;
  // Even if the handler returns normally after a cancellation this is not a load.
  AContext.Progress(1, 2);
end;

procedure TTestFormat.Save(ASource: TTyRichContent; AStream: TStream;
  AContext: TTyRichFormatContext);
var
  v: TWords;
begin
  LastFile := AContext.FileName;
  AStream.WriteByte(Ord('!'));
  if Operation = broken then raise EBadInput.Create('save');
  if Operation = tryEdit then AttemptEdit;
  v := TWords.Create;
  try
    ASource.Walk(v);
    if v.Value <> '' then AStream.WriteBuffer(v.Value[1], Length(v.Value));
    AContext.Progress(1, 1);
  finally
    v.Free;
  end;
end;

class function TTxtFormat.Name: string;
begin
  Result := 'smalltxt';
end;

class function TTxtFormat.Extensions: string;
begin
  Result := '.tiny;.txt';
end;

class function TTableFormat.Name: string;
begin
  Result := 'tabled';
end;

class function TTableFormat.Extensions: string;
begin
  Result := '.tbl';
end;

procedure TTableFormat.Load(AStream: TStream; ABuilder: TTyRichBuilder;
  AContext: TTyRichFormatContext);
begin
  ABuilder.Text('word').Table([]).Cell.Text('a').Cell.Text('b').EndTable;
end;

constructor TCtorFormat.Create;
begin
  inherited Create;
  FReady := True;
end;

class function TCtorFormat.Name: string;
begin
  Result := 'ctor';
end;

class function TCtorFormat.Extensions: string;
begin
  Result := '.ctor';
end;

procedure TCtorFormat.Load(AStream: TStream; ABuilder: TTyRichBuilder;
  AContext: TTyRichFormatContext);
begin
  CtorLoad := BoolToStr(FReady, 'ready', 'not ready');
  ABuilder.Text('x');
end;

procedure TCtorFormat.Save(ASource: TTyRichContent; AStream: TStream;
  AContext: TTyRichFormatContext);
begin
  CtorSave := BoolToStr(FReady, 'ready', 'not ready');
  AStream.WriteByte(Ord('x'));
end;

procedure TFacts.BeginParagraph(const APara: TTyRichParaInfo);
begin
  if Value = '' then
    Value := Format('align %d after %g;', [Ord(APara.Align), APara.SpaceAfterPt]);
end;

procedure TFacts.Text(const S: string; const AChar: TTyRichCharInfo);
begin
  if Pos('font', Value) = 0 then
    Value := Value + Format('font "%s" %g;', [AChar.FontName, AChar.SizePt]);
end;

procedure TFacts.BeginTable(const ATable: TTyRichTableInfo);
var
  w: Integer;
begin
  Value := Value + 'columns';
  for w in ATable.ColWidthsTwips do Value := Value + ' ' + IntToStr(w);
  Value := Value + ';';
end;

function WalkFacts(ARich: TTyRichEdit): string;
var
  v: TFacts;
begin
  v := TFacts.Create;
  try
    ARich.WalkContent(v);
    Result := v.Value;
  finally
    v.Free;
  end;
  ARich.SelStart := 0;
  ARich.SelLength := 1;
  Result := Result + Format('shown "%s" %d', [ARich.SelAttributes.Name, ARich.SelAttributes.Size]);
end;

{$IFDEF MSWINDOWS}
var
  GReplaceError: DWord;

procedure Win32SetLastError(AError: DWord); stdcall; external 'kernel32' name 'SetLastError';
function Win32DeleteFile(AName: PWideChar): LongBool; stdcall; external 'kernel32' name 'DeleteFileW';

{ What ReplaceFileW leaves after ERROR_UNABLE_TO_MOVE_REPLACEMENT (1176) without a backup:
  the replaced file no longer exists, the replacement is still under its own name. }
function ReplaceLosingTarget(AReplaced, AReplacement, ABackup: PWideChar; AFlags: DWord;
  AExclude, AReserved: Pointer): LongBool; stdcall;
begin
  Win32DeleteFile(AReplaced);
  Win32SetLastError(GReplaceError);
  Result := False;
end;

function FailingMove(AExisting, ANew: PWideChar; AFlags: DWord): LongBool; stdcall;
begin
  Win32SetLastError(5);
  Result := False;
end;
{$ENDIF}

procedure TTyRichFormatsTest.SetUp;
var
  g: TGUID;
begin
  CreateGUID(g);
  Doc := IncludeTrailingPathDelimiter(GetTempDir(False)) + GUIDToString(g) + '.txt';
  Other := ChangeFileExt(Doc, '.tiny');
  Put(Doc, 'old');
  Put(Other, 'new');
  Operation := normal;
  Sniffs := 0;
  Calls := 0;
  Refused := 0;
  R := TTyRichEdit.Create(nil);
  Control := R;
  TyRegisterRichFormat(TTestFormat);
end;

procedure TTyRichFormatsTest.TearDown;
begin
  TyUnregisterRichFormat(TTestFormat);
  TyUnregisterRichFormat(TTxtFormat);
  TyUnregisterRichFormat(TTableFormat);
  TyUnregisterRichFormat(TCtorFormat);
  R.Free;
  Control := nil;
  DeleteFile(Doc);
  DeleteFile(Other);
end;

procedure TTyRichFormatsTest.Cancel(Sender: TObject; ADone, ATotal: Int64;
  var ACancel: Boolean);
begin
  Inc(Calls);
  ACancel := True;
end;

procedure TTyRichFormatsTest.Edited;
begin
  R.LoadFromFile(Doc);
  R.SelStart := 3;
  R.SelText := '*';
  AssertTrue(R.Modified and R.CanUndo);
end;

procedure TTyRichFormatsTest.StillEdited;
begin
  AssertEquals('old*', R.Lines[0]);
  AssertTrue(R.Modified and R.CanUndo);
  AssertEquals(Doc, R.SourceFile);
  AssertEquals('text', R.SourceFormatName);
  AssertTrue(R.PlainText);
  R.Undo;
  AssertEquals('old', R.Lines[0]);
end;

procedure TTyRichFormatsTest.AutoUsesSignatureBeforeExtension;
begin
  AssertTrue(R.CustomFormats);
  AssertEquals('', R.SourceFormatName);
  Put(Other, '{\rtf1 abc}');
  R.LoadFromFile(Other);
  AssertEquals('rtf', R.SourceFormatName);
  AssertEquals(0, Sniffs);
  Put(Other, 'xyz');
  R.LoadFromFile(Other);
  AssertEquals('import xyz', R.Lines[0]);
  AssertEquals(Other, LastFile);
  AssertEquals(Ord(rfCustom), Ord(R.SourceFormat));
  R.CustomFormats := False;
  R.LoadFromFile(Other);
  AssertEquals('text', R.SourceFormatName);
  AssertEquals(1, Sniffs);
end;

procedure TTyRichFormatsTest.AutomaticStreamNeedsCertainty;
var
  st: TStringStream;
begin
  st := TStringStream.Create('xxone');
  try
    st.Position := 2;
    R.LoadFromStream(st);
    AssertEquals('one', R.Lines[0]);
    AssertEquals('text', R.SourceFormatName);
    st.Position := 2;
    R.LoadFromStream(st, 'small');
    AssertEquals('import one', R.Lines[0]);
    AssertEquals('', R.SourceFile);
    AssertEquals('', LastFile);
  finally
    st.Free;
  end;
  st := TStringStream.Create('xx!' + StringOfChar('a', 8192));
  try
    st.Position := 2;
    R.LoadFromStream(st);
    AssertEquals(4096, HeadSize);
    AssertEquals('small', R.SourceFormatName);
    AssertEquals('import !', Copy(R.Lines[0], 1, 8));
  finally
    st.Free;
  end;
end;

procedure TTyRichFormatsTest.NameOverridesSwitchExtensionAndPlainText;
begin
  R.PlainText := True;
  R.LoadFromFile(Other);
  AssertEquals('text', R.SourceFormatName);
  R.CustomFormats := False;
  R.LoadFromFile(Doc, 'SmAlL');
  AssertEquals('small', R.SourceFormatName);
  AssertFalse(R.PlainText);
  R.SelStart := 0;
  R.SelText := '+';
  R.SaveToFile(R.SourceFile);
  AssertEquals('!+import old', ReadFileText(Doc));
  AssertEquals('small', R.SourceFormatName);
  AssertFalse(R.Modified);
  AssertEquals(0, Sniffs);
end;

procedure TTyRichFormatsTest.BuiltinNamesBypassHandlers;
begin
  Put(Other, '{\rtf1 abc}');
  R.LoadFromFile(Other, 'TEXT');
  AssertEquals('text', R.SourceFormatName);
  AssertEquals('{\rtf1 abc}', R.Lines[0]);
  R.SaveToFile(R.SourceFile);
  AssertEquals('{\rtf1 abc}', ReadFileText(Other));
  R.LoadFromFile(Other, 'rtf');
  R.SaveToFile(Doc, 'rtf');
  AssertEquals('rtf', R.SourceFormatName);
  AssertEquals('{\rtf', Copy(ReadFileText(Doc), 1, 5));
  AssertEquals(0, Sniffs);
end;

procedure TTyRichFormatsTest.UnknownNamesDoNotTouchDocumentOrFile;
var
  s: TStringStream;
begin
  Edited;
  try R.LoadFromFile(Other, 'missing'); Fail('unknown load'); except on ETyRichEdit do ; end;
  try R.SaveToFile(Other, 'missing'); Fail('unknown save'); except on ETyRichEdit do ; end;
  s := TStringStream.Create('abc');
  try
    try R.LoadFromStream(s, 'missing'); Fail('unknown stream load'); except on ETyRichEdit do ; end;
    try R.SaveToStream(s, 'missing'); Fail('unknown stream save'); except on ETyRichEdit do ; end;
    AssertEquals(Int64(0), s.Position);
  finally
    s.Free;
  end;
  AssertEquals('new', ReadFileText(Other));
  StillEdited;
end;

procedure TTyRichFormatsTest.FailedLoadPreservesHistoryAndFile;
begin
  Edited;
  Operation := broken;
  try R.LoadFromFile(Other); Fail('must raise'); except on EBadInput do ; end;
  StillEdited;
end;

procedure TTyRichFormatsTest.CancelledLoadPreservesHistoryAndFile;
begin
  Edited;
  R.OnLoadProgress := @Cancel;
  R.LoadFromFile(Other);
  AssertTrue(Calls > 0);
  StillEdited;
end;

procedure TTyRichFormatsTest.SuccessfulImportPublishesOnlyCompletedContent;
begin
  Edited;
  Operation := tryEdit;
  R.LoadFromFile(Other);
  AssertEquals(1, Refused);
  AssertFalse(R.Modified or R.CanUndo or R.PlainText);
  AssertEquals(Other, R.SourceFile);
  AssertEquals('small', R.SourceFormatName);
  AssertEquals('import new', R.Lines[0]);
end;

procedure TTyRichFormatsTest.FailedSaveAndCancelledSavePreserveTarget;
begin
  Edited;
  Operation := broken;
  try R.SaveToFile(Other); Fail('must raise'); except on EBadInput do ; end;
  AssertEquals('new', ReadFileText(Other));
  Operation := normal;
  R.OnSaveProgress := @Cancel;
  try R.SaveToFile(Other); Fail('cancelled'); except on EAbort do ; end;
  AssertTrue(Calls > 0);
  AssertEquals('new', ReadFileText(Other));
  StillEdited;
end;

procedure TTyRichFormatsTest.ExportKeepsDocumentAndHistory;
begin
  Edited;
  R.ExportToFile(Other, 'small');
  AssertEquals('!old*', ReadFileText(Other));
  AssertEquals('old', ReadFileText(Doc));
  StillEdited;
end;

procedure TTyRichFormatsTest.RejectReplacement(const APath: string);
begin
  Inc(Calls);
  AssertEquals(Other, APath);
  raise EBadInput.Create('changed externally');
end;

procedure TTyRichFormatsTest.CheckBeforeReplaceCanRefuse;
begin
  Edited;
  try R.SaveToFile(Other, 'small', @RejectReplacement); Fail('save'); except on EBadInput do ; end;
  try R.ExportToFile(Other, 'small', @RejectReplacement); Fail('export'); except on EBadInput do ; end;
  AssertEquals(2, Calls);
  AssertEquals('new', ReadFileText(Other));
  StillEdited;
end;

procedure TTyRichFormatsTest.SavingUsesReadOnlyContent;
var
  st: TStringStream;
begin
  Edited;
  Operation := tryEdit;
  st := TStringStream.Create('');
  try
    R.SaveToStream(st, 'small');
    AssertEquals('!old*', st.DataString);
    AssertTrue(Refused >= 2);
    AssertTrue(R.Modified);
    AssertEquals(Doc, R.SourceFile);
    AssertEquals('', LastFile);
  finally
    st.Free;
  end;
  R.SaveToFile(Other);
  AssertEquals('!old*', ReadFileText(Other));
  AssertEquals(Other, LastFile);
  AssertEquals(Other, R.SourceFile);
  AssertEquals('small', R.SourceFormatName);
  AssertFalse(R.Modified);
end;

procedure TTyRichFormatsTest.WalkingGuardsDocumentAndReleasesOnException;
var
  v: TWords;
begin
  Edited;
  v := TWords.Create;
  try
    Operation := tryEdit;
    R.WalkContent(1, 2, v);
    AssertEquals('ld', v.Value);
    AssertTrue(Refused > 0);
    Operation := broken;
    try R.WalkContent(v); Fail('must raise'); except on EBadInput do ; end;
  finally
    v.Free;
  end;
  StillEdited;
end;

procedure TTyRichFormatsTest.RejectImportDuringLinesUpdate;
begin
  Edited;
  R.Lines.BeginUpdate;
  try
    try
      R.LoadFromFile(Other);
      Fail('reject before altering the current batch');
    except
      on ETyRichEdit do ;
    end;
  finally
    R.Lines.EndUpdate;
  end;
  StillEdited;
end;

procedure TTyRichFormatsTest.CancelCannotChangeTheSavedPoint;
begin
  Edited;
  Operation := breakHistory;
  R.OnLoadProgress := @Cancel;
  R.LoadFromFile(Other);
  StillEdited;
end;

procedure TTyRichFormatsTest.LongRtfPreambleSurvivesDetection;
var
  data: string;
begin
  data := StringOfChar(' ', 252) + '{\rtf1 text}';
  Put(Other, data);
  R.LoadFromFile(Other);
  AssertEquals('rtf', R.SourceFormatName);
  AssertEquals('text', R.Lines[0]);
  R.SaveToFile(Doc, 'rtf');
  AssertEquals(data, ReadFileText(Doc));
end;

procedure TTyRichFormatsTest.ShortReadsDoNotTruncateProbe;
var
  stream: TShortStream;
begin
  stream := TShortStream.Create('xx' + StringOfChar(' ', 252) + '{\rtf1 text}');
  try
    stream.Position := 2;
    R.LoadFromStream(stream);
    AssertEquals('rtf', R.SourceFormatName);
    AssertEquals('text', R.Lines[0]);
    AssertEquals(0, Sniffs);
  finally
    stream.Free;
  end;
end;

{$IF DEFINED(UNIX) OR DEFINED(MSWINDOWS)}
procedure TTyRichFormatsTest.SaveThroughLinkUsesRequestedName;
begin
  Edited;
  AssertTrue(DeleteFile(Other));
  {$IFDEF MSWINDOWS}
  // On Windows link creation may require Developer Mode or an elevated token.
  if not CreateSymbolicLinkW(PWideChar(UnicodeString(Other)), PWideChar(UnicodeString(Doc)), 2) and
     not CreateSymbolicLinkW(PWideChar(UnicodeString(Other)), PWideChar(UnicodeString(Doc)), 0) then
  begin
    Ignore('Skipped: this account cannot create a symbolic link (Developer Mode or elevation)');
    Exit;
  end;
  {$ELSE}
  if fpSymlink(PChar(Doc), PChar(Other)) <> 0 then
  begin
    Ignore('Skipped: a symbolic link cannot be created here');
    Exit;
  end;
  {$ENDIF}
  R.SaveToFile(Other);
  AssertEquals('small', R.SourceFormatName);
  AssertEquals(Other, LastFile);
  AssertEquals(Other, R.SourceFile);
  AssertEquals('!old*', ReadFileText(Doc));
  AssertTrue((FileGetAttr(Other) and faSymLink) <> 0);
  AssertEquals('!old*', ReadFileText(Other));
end;
{$ENDIF}

procedure TTyRichFormatsTest.DisabledAutomaticSaveSkipsHandler;
begin
  R.CustomFormats := False;
  R.Text := 'rich';
  R.SaveToFile(Other);
  AssertEquals('{\rtf', Copy(ReadFileText(Other), 1, 5));
  R.SaveToFile(Doc, 'small');
  AssertEquals('!rich', ReadFileText(Doc));
  AssertEquals('small', R.SourceFormatName);
end;

{ A-I1: an import is built from what a cleared document has, not from the defaults of the
  document loaded before it (font, size, paragraph format, the width equal columns share). }
procedure TTyRichFormatsTest.ImportStartsFromAClearedDocument;
var
  fresh: TTyRichEdit;
  tbl, rtf, expected: string;
begin
  tbl := ChangeFileExt(Doc, '.tbl');
  rtf := ChangeFileExt(Doc, '.rtf');
  Put(tbl, 'anything');
  Put(rtf, '{\rtf1\ansi\deff0{\fonttbl{\f0 Times New Roman;}}{\*\defchp\fs40}' +
    '{\*\defpap\qc\sa600}\paperw8000\margl1000\margr1000\f0\fs40 letter\par}');
  TyRegisterRichFormat(TTableFormat);
  fresh := TTyRichEdit.Create(nil);
  try
    fresh.LoadFromFile(tbl);
    AssertEquals('tabled', fresh.SourceFormatName);
    expected := WalkFacts(fresh);
    R.LoadFromFile(rtf);
    AssertEquals('the letter''s text width', 6000, R.Document.TextWidthTwips);
    AssertTrue('the letter''s font', Pos('Times New Roman', WalkFacts(R)) > 0);
    R.LoadFromFile(tbl);
    AssertEquals('tabled', R.SourceFormatName);
    AssertEquals('as on a fresh control', expected, WalkFacts(R));
  finally
    fresh.Free;
    TyUnregisterRichFormat(TTableFormat);
    DeleteFile(tbl);
    DeleteFile(rtf);
  end;
end;

{ A-I2: the control makes handlers through the class reference; a handler's own
  constructor runs for a load and for a save. }
procedure TTyRichFormatsTest.HandlerConstructorRuns;
var
  f: string;
begin
  f := ChangeFileExt(Doc, '.ctor');
  Put(f, 'abc');
  CtorLoad := '';
  CtorSave := '';
  TyRegisterRichFormat(TCtorFormat);
  try
    R.LoadFromFile(f);
    AssertEquals('ctor', R.SourceFormatName);
    AssertEquals('Load', 'ready', CtorLoad);
    R.SaveToFile(f);
    AssertEquals('Save', 'ready', CtorSave);
    AssertEquals('x', ReadFileText(f));
  finally
    TyUnregisterRichFormat(TCtorFormat);
    DeleteFile(f);
  end;
end;

{ A-I3 (a): a file without an extension detected by its signature is saved in place in
  that format, not as RTF. }
procedure TTyRichFormatsTest.SaveInPlaceAfterSignature;
var
  bare: string;
begin
  bare := ChangeFileExt(Doc, '');
  Put(bare, '!abc');
  try
    R.LoadFromFile(bare);
    AssertEquals('small', R.SourceFormatName);
    AssertEquals('import !abc', R.Lines[0]);
    R.SelStart := 0;
    R.SelText := '+';
    R.SaveToFile(R.SourceFile);
    AssertEquals('!+import !abc', ReadFileText(bare));
    AssertEquals('small', R.SourceFormatName);
    AssertFalse(R.Modified);
  finally
    DeleteFile(bare);
  end;
end;

{ A-I3 (b): a handler that claims .txt loads notes.txt; saving in place goes through it.
  A .txt that no handler loaded still saves as text. }
procedure TTyRichFormatsTest.SaveInPlaceThroughHandlerClaimingTxt;
begin
  Edited;
  R.SaveToFile(R.SourceFile);
  AssertEquals('a plain .txt saves as before', 'old*', ReadFileText(Doc));
  AssertEquals('text', R.SourceFormatName);
  TyRegisterRichFormat(TTxtFormat);
  Put(Doc, 'notes');
  R.LoadFromFile(Doc);
  AssertEquals('smalltxt', R.SourceFormatName);
  AssertEquals('import notes', R.Lines[0]);
  R.SelStart := 0;
  R.SelText := '+';
  R.SaveToFile(R.SourceFile);
  AssertEquals('!+import notes', ReadFileText(Doc));
  AssertEquals('smalltxt', R.SourceFormatName);
  AssertFalse(R.Modified);
end;

{ A-I3 (c): the switch turned off after the load does not change the format of an
  in-place save. }
procedure TTyRichFormatsTest.SaveInPlaceAfterSwitchingCustomFormatsOff;
var
  another: string;
begin
  R.LoadFromFile(Other);
  AssertEquals('small', R.SourceFormatName);
  R.CustomFormats := False;
  R.SelStart := 0;
  R.SelText := '+';
  R.SaveToFile(R.SourceFile);
  AssertEquals('!+import new', ReadFileText(Other));
  AssertEquals('small', R.SourceFormatName);
  AssertFalse(R.Modified);
  // a new file still follows the switch: RTF, not the handler of its extension
  another := ChangeFileExt(Doc, '.2.tiny');
  R.SaveToFile(another);
  try
    AssertEquals('{\rtf', Copy(ReadFileText(another), 1, 5));
  finally
    DeleteFile(another);
  end;
end;

{ A-M3: in the overloads that take a format name, '' is the automatic choice. }
procedure TTyRichFormatsTest.EmptyNameMeansAutomatic;
var
  st: TStringStream;
  exported: string;
begin
  R.LoadFromFile(Other, '');
  AssertEquals('small', R.SourceFormatName);
  AssertEquals('import new', R.Lines[0]);
  R.SelStart := 0;
  R.SelText := '+';
  try R.SaveToFile(R.SourceFile, '', @RejectReplacement); Fail('refused'); except on EBadInput do ; end;
  AssertEquals('the check ran', 1, Calls);
  AssertEquals('new', ReadFileText(Other));
  exported := ChangeFileExt(Doc, '.out.txt');
  R.ExportToFile(exported, '', nil);
  try
    AssertEquals('+import new', ReadFileText(exported));
  finally
    DeleteFile(exported);
  end;
  AssertEquals(Other, R.SourceFile);
  AssertTrue(R.Modified);
  st := TStringStream.Create('');
  try
    R.SaveToStream(st, '');
    AssertEquals('{\rtf', Copy(st.DataString, 1, 5));
    st.Size := 0;
    st.WriteString('xyz');
    st.Position := 0;
    R.LoadFromStream(st, '');
    AssertEquals('text', R.SourceFormatName);
    AssertEquals('xyz', R.Lines[0]);
  finally
    st.Free;
  end;
end;

{ A-M3: rfCustom passed to an overload without a name says to name the format, before
  anything is touched. }
procedure TTyRichFormatsTest.CustomFormatInEnumOverloadsNeedsAName;
var
  s: TStringStream;

  procedure Expect(const AWhat: string; E: Exception);
  begin
    AssertEquals(AWhat, rsRichEditFormatNeedsName, E.Message);
  end;

begin
  Edited;
  try R.SaveToFile(Other, rfCustom); Fail('file save'); except on E: ETyRichEdit do Expect('file save', E); end;
  s := TStringStream.Create('abc');
  try
    try R.LoadFromStream(s, rfCustom); Fail('stream load'); except on E: ETyRichEdit do Expect('stream load', E); end;
    try R.SaveToStream(s, rfCustom); Fail('stream save'); except on E: ETyRichEdit do Expect('stream save', E); end;
    AssertEquals(Int64(0), s.Position);
    AssertEquals('abc', s.DataString);
  finally
    s.Free;
  end;
  AssertEquals('new', ReadFileText(Other));
  StillEdited;
end;

{$IFDEF MSWINDOWS}
function TempsOf(const ATarget: string): TStringList;
var
  sr: TSearchRec;
begin
  Result := TStringList.Create;
  if FindFirst(ExtractFilePath(ATarget) + '.' + ExtractFileName(ATarget) + '.*.tmp',
    faAnyFile, sr) = 0 then
  try
    repeat
      Result.Add(ExtractFilePath(ATarget) + sr.Name);
    until FindNext(sr) <> 0;
  finally
    FindClose(sr);
  end;
end;

{ A-I5: when the final replace fails after the target is gone, the new content is not
  deleted: renamed to the target where that works, else kept and named in the message. }
procedure TTyRichFormatsTest.FailedReplaceKeepsTheNewContent;
var
  savedReplace: TTyRichReplaceFileFunc;
  savedMove: TTyRichMoveFileFunc;
  temps: TStringList;
  msg: string;
  i: Integer;
begin
  Edited;
  savedReplace := TyRichReplaceFileW;
  savedMove := TyRichMoveFileExW;
  temps := nil;
  try
    TyRichReplaceFileW := @ReplaceLosingTarget;
    // refused for access after the target went: the rename still puts the new file there
    GReplaceError := 5;
    R.SaveToFile(Doc);
    AssertEquals('renamed to the target', 'old*', ReadFileText(Doc));
    AssertFalse('saved', R.Modified);
    temps := TempsOf(Doc);
    AssertEquals('no temporary file left', 0, temps.Count);
    FreeAndNil(temps);
    // the rename fails too: the temporary file stays and the message names it
    R.SelStart := 0;
    R.SelText := '+';
    GReplaceError := 1176;
    TyRichMoveFileExW := @FailingMove;
    msg := '';
    try
      R.SaveToFile(Doc);
      Fail('must raise');
    except
      on E: ETyRichEdit do msg := E.Message;
    end;
    AssertFalse('the target is gone', FileExists(Doc));
    temps := TempsOf(Doc);
    AssertEquals('the temporary file is kept', 1, temps.Count);
    AssertEquals('it holds the new content', '+old*', ReadFileText(temps[0]));
    AssertTrue('the message names it: ' + msg, Pos(temps[0], msg) > 0);
    AssertTrue('still modified', R.Modified);
  finally
    TyRichReplaceFileW := savedReplace;
    TyRichMoveFileExW := savedMove;
    if temps = nil then temps := TempsOf(Doc);
    for i := 0 to temps.Count - 1 do DeleteFile(temps[i]);
    temps.Free;
  end;
end;

{ A file that did not exist before the save: a failed rename lost nothing (the document is
  still in memory, modified). The control's refusal, no temporary file left behind. }
procedure TTyRichFormatsTest.FailedRenameOfANewFileKeepsNothing;
var
  savedMove: TTyRichMoveFileFunc;
  temps: TStringList;
  target, msg: string;
  i: Integer;
  g: TGUID;
begin
  CreateGUID(g);
  target := ExtractFilePath(Doc) + GUIDToString(g) + '.txt';
  R.Lines.Text := 'x';
  R.SelStart := 1;
  R.SelText := 'y';
  savedMove := TyRichMoveFileExW;
  temps := nil;
  try
    TyRichMoveFileExW := @FailingMove;
    msg := '';
    try
      R.SaveToFile(target);
      Fail('must raise');
    except
      on E: ETyRichEdit do msg := E.Message;
    end;
    AssertEquals('the control''s refusal', Format(rsRichEditCannotReplace, [target]), msg);
    AssertFalse('no file made', FileExists(target));
    temps := TempsOf(target);
    AssertEquals('no temporary file left', 0, temps.Count);
    AssertTrue('still modified', R.Modified);
  finally
    TyRichMoveFileExW := savedMove;
    if temps = nil then temps := TempsOf(target);
    for i := 0 to temps.Count - 1 do DeleteFile(temps[i]);
    temps.Free;
    DeleteFile(target);
  end;
end;
{$ENDIF}

initialization
  RegisterTest(TTyRichFormatsTest);
end.
