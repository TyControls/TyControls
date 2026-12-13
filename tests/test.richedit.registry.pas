unit test.richedit.registry;

{ Application formats share one registry. Each test adds only its own handlers,
  leaving any formats installed by other units in place. }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyControls.RichEdit,
  tyControls.RichEdit.Formats;

type
  TTyRichRegistryTest = class(TTestCase)
  private
    FDone, FTotal: Int64;
    function Progress(ADone, ATotal: Int64): Boolean;
  protected
    procedure TearDown; override;
  published
    procedure TestReplacementAndUnregister;
    procedure TestBuiltInNamesAreReserved;
    procedure TestSameClassKeepsItsPlace;
    procedure TestExtensionWithoutDot;
    procedure TestBuiltInExtensionsOnLoadAndSave;
    procedure TestHandlerDefaults;
    procedure TestSniffAnswersAndOrder;
    procedure TestLoadAndSaveCapabilities;
    procedure TestFilterIndices;
    procedure TestProgressStaysCancelled;
    procedure TestReadAllText;
    procedure TestReadUtf8BeforeAnsi;
    procedure TestLossless;
  end;

implementation

uses
  tyControls.FileSystem, tyControls.RichEdit.Builder, tyControls.RichEdit.Visitor;

type
  TNotesFormat = class(TTyRichFormatHandler)
  public
    class function Name: string; override;
    class function Extensions: string; override;
  end;

  TNewNotesFormat = class(TNotesFormat)
  public
    class function Name: string; override;
    class function Extensions: string; override;
  end;

  TTaggedFormat = class(TNotesFormat)
  public
    class function Name: string; override;
    class function Extensions: string; override;
    class function Sniff(const AHead: TBytes; const AFileName: string): TTyRichSniff; override;
    procedure Load(AStream: TStream; ABuilder: TTyRichBuilder;
      AContext: TTyRichFormatContext); override;
    procedure Save(ASource: TTyRichContent; AStream: TStream;
      AContext: TTyRichFormatContext); override;
  end;

  TImportFormat = class(TTaggedFormat)
  public
    class function Name: string; override;
    class function DisplayName: string; override;
    class function Extensions: string; override;
    class function CanSave: Boolean; override;
  end;

  TExportFormat = class(TNotesFormat)
  public
    class function Name: string; override;
    class function Extensions: string; override;
    class function CanLoad: Boolean; override;
    class function Sniff(const AHead: TBytes; const AFileName: string): TTyRichSniff; override;
  end;

  TRtfName = class(TNotesFormat)
    class function Name: string; override;
  end;

  TTextName = class(TNotesFormat)
    class function Name: string; override;
  end;

  TEmptyName = class(TNotesFormat)
    class function Name: string; override;
  end;

  // Extensions written without their dot, one with spaces around it.
  TBareExtFormat = class(TNotesFormat)
    class function Name: string; override;
    class function Extensions: string; override;
  end;

  TLosslessFormat = class(TNotesFormat)
    class function Name: string; override;
    class function Lossless: Boolean; override;
  end;

class function TNotesFormat.Name: string;
begin
  Result := 'test-notes';
end;

class function TNotesFormat.Extensions: string;
begin
  Result := '.tnote;.tnotes';
end;

class function TNewNotesFormat.Name: string;
begin
  Result := 'Test-Notes';
end;

class function TNewNotesFormat.Extensions: string;
begin
  Result := '.newnote';
end;

class function TTaggedFormat.Name: string;
begin
  Result := 'test-tagged';
end;

class function TTaggedFormat.Extensions: string;
begin
  Result := '.tnote;.rtf;.txt';
end;

class function TTaggedFormat.Sniff(const AHead: TBytes; const AFileName: string): TTyRichSniff;
begin
  if Length(AHead) = 0 then Exit(rsnMaybe);
  if (Length(AHead) <= 4096) and (AHead[0] = $A5) then Exit(rsnYes);
  Result := rsnNo;
end;

procedure TTaggedFormat.Load(AStream: TStream; ABuilder: TTyRichBuilder;
  AContext: TTyRichFormatContext);
begin
  ABuilder.Text('tagged');
end;

procedure TTaggedFormat.Save(ASource: TTyRichContent; AStream: TStream;
  AContext: TTyRichFormatContext);
begin
  AStream.WriteByte($A5);
end;

class function TImportFormat.Name: string;
begin
  Result := 'test-import';
end;

class function TImportFormat.DisplayName: string;
begin
  Result := 'Notes reader | import';   // a caption cannot introduce another filter
end;

class function TImportFormat.Extensions: string;
begin
  Result := '.tin';
end;

class function TImportFormat.CanSave: Boolean;
begin
  Result := False;
end;

class function TExportFormat.Name: string;
begin
  Result := 'test-export';
end;

class function TExportFormat.Extensions: string;
begin
  Result := '.tout;.tnote;.rtf;.txt';
end;

class function TExportFormat.CanLoad: Boolean;
begin
  Result := False;
end;

class function TExportFormat.Sniff(const AHead: TBytes; const AFileName: string): TTyRichSniff;
begin
  Result := rsnYes;
  raise Exception.Create('An export-only format must never be asked to sniff');
end;

class function TRtfName.Name: string;
begin
  Result := 'RtF';
end;

class function TTextName.Name: string;
begin
  Result := 'TEXT';
end;

class function TEmptyName.Name: string;
begin
  Result := ' ';
end;

class function TBareExtFormat.Name: string;
begin
  Result := 'test-bare';
end;

class function TBareExtFormat.Extensions: string;
begin
  Result := 'tbare; tbares ';
end;

class function TLosslessFormat.Name: string;
begin
  Result := 'test-lossless';
end;

class function TLosslessFormat.Lossless: Boolean;
begin
  Result := True;
end;

procedure TTyRichRegistryTest.TearDown;
begin
  TyUnregisterRichFormat(TNotesFormat);
  TyUnregisterRichFormat(TNewNotesFormat);
  TyUnregisterRichFormat(TTaggedFormat);
  TyUnregisterRichFormat(TImportFormat);
  TyUnregisterRichFormat(TExportFormat);
  TyUnregisterRichFormat(TRtfName);
  TyUnregisterRichFormat(TTextName);
  TyUnregisterRichFormat(TEmptyName);
  TyUnregisterRichFormat(TBareExtFormat);
  TyUnregisterRichFormat(TLosslessFormat);
  inherited TearDown;
end;

procedure TTyRichRegistryTest.TestReplacementAndUnregister;
var
  n: Integer;
begin
  n := TyRichFormatCount;
  TyRegisterRichFormat(TNotesFormat);
  TyRegisterRichFormat(TNotesFormat);
  AssertEquals(n + 1, TyRichFormatCount);
  AssertTrue(TyRichFormats(n) = TNotesFormat);
  AssertTrue(TyFindRichFormat('TEST-NOTES') = TNotesFormat);
  TyRegisterRichFormat(TTaggedFormat);
  TyRegisterRichFormat(TNewNotesFormat);
  TyUnregisterRichFormat(TNotesFormat);
  AssertEquals(n + 2, TyRichFormatCount);
  AssertTrue(TyRichFormats(n) = TTaggedFormat);
  AssertTrue(TyRichFormats(n + 1) = TNewNotesFormat);
  AssertTrue(TyFindRichFormat('test-notes') = TNewNotesFormat);
  TyUnregisterRichFormat(TTaggedFormat);
  AssertTrue(TyRichFormatForSave('file.tnote') = nil);
  AssertTrue(TyRichFormatForSave('file.NEWnote') = TNewNotesFormat);
  TyUnregisterRichFormat(TNewNotesFormat);
  AssertEquals(n, TyRichFormatCount);
  AssertTrue(TyFindRichFormat('test-notes') = nil);
  AssertTrue(TyRichFormats(n) = nil);
  AssertTrue(TyRichFormats(-1) = nil);
end;

{ An empty or reserved name is a mistake of the application: refused with ETyRichEdit,
  nothing registered. }
procedure TTyRichRegistryTest.TestBuiltInNamesAreReserved;
var
  n: Integer;

  procedure Refused(AClass: TTyRichFormatHandlerClass);
  begin
    try
      TyRegisterRichFormat(AClass);
      Fail('registered "' + AClass.Name + '"');
    except
      on ETyRichEdit do ;
    end;
  end;

begin
  n := TyRichFormatCount;
  Refused(TRtfName);
  Refused(TTextName);
  Refused(TEmptyName);
  AssertEquals(n, TyRichFormatCount);
  AssertTrue(TyFindRichFormat('rtf') = nil);
  AssertTrue(TyFindRichFormat('text') = nil);
  AssertTrue(TyRichFormatFor('file.tnote', nil) = nil);
end;

{ Registering a class that is already registered changes nothing, its place included. }
procedure TTyRichRegistryTest.TestSameClassKeepsItsPlace;
var
  n: Integer;
begin
  n := TyRichFormatCount;
  TyRegisterRichFormat(TNotesFormat);
  TyRegisterRichFormat(TTaggedFormat);
  TyRegisterRichFormat(TNotesFormat);
  AssertEquals(n + 2, TyRichFormatCount);
  AssertTrue('kept its place', TyRichFormats(n) = TNotesFormat);
  AssertTrue(TyRichFormats(n + 1) = TTaggedFormat);
  AssertTrue('still behind the newer one', TyRichFormatFor('a.tnote', nil) = TTaggedFormat);
end;

{ 'tbare' is taken as '.tbare': on load, on save and in the filter. }
procedure TTyRichRegistryTest.TestExtensionWithoutDot;
var
  specs: TTyFsFilterSpecArray;
  spec: TTyFsFilterSpec;
  found: Boolean;
begin
  TyRegisterRichFormat(TBareExtFormat);
  AssertTrue('load', TyRichFormatFor('a.TBare', nil) = TBareExtFormat);
  AssertTrue('second', TyRichFormatFor('a.tbares', nil) = TBareExtFormat);
  AssertTrue('save', TyRichFormatForSave('a.tbare') = TBareExtFormat);
  AssertEquals(Ord(rsnMaybe), Ord(TBareExtFormat.Sniff(nil, 'a.tbare')));
  AssertTrue('not a suffix match', TyRichFormatFor('atbare', nil) = nil);
  found := False;
  specs := TyFsParseFilter(TyRichFormatFilter(True));
  for spec in specs do
    if Pos('test-bare', spec.Caption) > 0 then
    begin
      found := True;
      AssertEquals('*.tbare;*.tbares', spec.Patterns);
    end;
  AssertTrue('in the save filter', found);
end;

{ By extension alone, a new .rtf or .txt file is the built-ins' on save. A file that a
  handler loaded (here a .txt it claims) is saved in place through that handler. }
procedure TTyRichRegistryTest.TestBuiltInExtensionsOnLoadAndSave;
var
  rich: TTyRichEdit;
  f: string;
  st: TFileStream;
  g: TGUID;
begin
  TyRegisterRichFormat(TTaggedFormat);
  AssertTrue(TyRichFormatFor('file.Rtf', nil) = TTaggedFormat);
  AssertTrue(TyRichFormatFor('file.TXT', nil) = TTaggedFormat);
  AssertTrue(TyRichFormatForSave('file.Rtf') = nil);
  AssertTrue(TyRichFormatForSave('file.TXT') = nil);
  CreateGUID(g);
  f := IncludeTrailingPathDelimiter(GetTempDir(False)) + GUIDToString(g) + '.txt';
  st := TFileStream.Create(f, fmCreate);
  try
    st.WriteByte($A5);
    st.WriteByte(Ord('x'));
  finally
    st.Free;
  end;
  rich := TTyRichEdit.Create(nil);
  try
    rich.LoadFromFile(f);
    AssertEquals('test-tagged', rich.SourceFormatName);
    rich.SaveToFile(rich.SourceFile);
    AssertEquals('test-tagged', rich.SourceFormatName);
    st := TFileStream.Create(f, fmOpenRead or fmShareDenyNone);
    try
      AssertEquals('saved through the handler', Int64(1), st.Size);
      AssertEquals($A5, st.ReadByte);
    finally
      st.Free;
    end;
  finally
    rich.Free;
    DeleteFile(f);
  end;
end;

procedure TTyRichRegistryTest.TestHandlerDefaults;
var
  handler: TNotesFormat;
begin
  TyRegisterRichFormat(TNotesFormat);
  AssertEquals('test-notes', TNotesFormat.DisplayName);
  AssertEquals(Ord(rsnMaybe), Ord(TNotesFormat.Sniff(nil, 'foo.TNOTES')));
  AssertEquals(Ord(rsnNo), Ord(TNotesFormat.Sniff(nil, 'foo.tnot')));
  AssertTrue(TyRichFormatFor('foo.TNoTe', nil) = TNotesFormat);
  AssertTrue(TyRichFormatForSave('foo.TNoTeS') = TNotesFormat);
  AssertTrue(TyRichFormatFor('foo.tnotes.tmp', nil) = nil);
  AssertTrue(TyRichFormatForSave('foo.tnot') = nil);
  handler := TNotesFormat.Create;
  try
    try
      handler.Load(nil, nil, nil);
      Fail('Missing loader accepted');
    except
      on ETyRichEdit do ;
    end;
    try
      handler.Save(nil, nil, nil);
      Fail('Missing saver accepted');
    except
      on ETyRichEdit do ;
    end;
  finally
    handler.Free;
  end;
end;

procedure TTyRichRegistryTest.TestSniffAnswersAndOrder;
var
  head: TBytes;
begin
  head := TBytes.Create($A5);
  TyRegisterRichFormat(TTaggedFormat);
  TyRegisterRichFormat(TNotesFormat);
  AssertTrue('Latest matching extension', TyRichFormatFor('a.tnote', nil) = TNotesFormat);
  AssertTrue('Signature beats extension', TyRichFormatFor('a.tnote', head) = TTaggedFormat);
  AssertTrue('Unnamed stream', TyRichFormatFor('', head) = TTaggedFormat);
  AssertTrue('Maybe alone', TyRichFormatFor('', nil) = nil);
  AssertTrue('Unrelated extension', TyRichFormatFor('a.other', nil) = nil);
  TyRegisterRichFormat(TImportFormat);
  AssertTrue('Latest signature', TyRichFormatFor('a.tnote', head) = TImportFormat);
  AssertTrue('Sniffer veto', TyRichFormatFor('a.tin', TBytes.Create(0)) = nil);
  SetLength(head, 4097);
  AssertTrue('At most 4 KB', TyRichFormatFor('', head) = TImportFormat);
end;

procedure TTyRichRegistryTest.TestLoadAndSaveCapabilities;
begin
  TyRegisterRichFormat(TNotesFormat);
  TyRegisterRichFormat(TImportFormat);
  TyRegisterRichFormat(TExportFormat);
  AssertTrue(TyRichFormatFor('f.tout', nil) = nil);
  AssertTrue(TyRichFormatFor('f.tin', nil) = TImportFormat);
  AssertTrue(TyRichFormatFor('f.tnote', nil) = TNotesFormat);
  AssertTrue(TyRichFormatForSave('f.tin') = nil);
  AssertTrue(TyRichFormatForSave('f.tout') = TExportFormat);
  AssertTrue(TyRichFormatForSave('f.tnote') = TExportFormat);
  AssertTrue(TyRichFormatForSave('f.RTF') = nil);
  AssertTrue(TyRichFormatForSave('f.Txt') = nil);
  AssertTrue(TyRichFormatForSave('') = nil);
end;

procedure TTyRichRegistryTest.TestFilterIndices;
var
  specs: TTyFsFilterSpecArray;
  nOpen, nSave: Integer;
begin
  nOpen := Length(TyFsParseFilter(TyRichFormatFilter(False)));
  nSave := Length(TyFsParseFilter(TyRichFormatFilter(True)));
  TyRegisterRichFormat(TNotesFormat);
  TyRegisterRichFormat(TImportFormat);
  TyRegisterRichFormat(TExportFormat);

  specs := TyFsParseFilter(TyRichFormatFilter(False));
  AssertEquals(nOpen + 2, Length(specs));
  AssertTrue(Pos('*.rtf;*.txt', specs[0].Patterns) > 0);
  AssertTrue(Pos('*.tnote;*.tnotes', specs[0].Patterns) > 0);
  AssertTrue(Pos('*.tin', specs[0].Patterns) > 0);
  AssertEquals(0, Pos('*.tout', specs[0].Patterns));
  AssertEquals('*.rtf', specs[1].Patterns);
  AssertEquals('*.txt', specs[2].Patterns);
  AssertEquals('*.tnote;*.tnotes', specs[nOpen - 1].Patterns);
  AssertTrue(Pos('Notes reader', specs[nOpen].Caption) > 0);
  AssertEquals('*.tin', specs[nOpen].Patterns);
  AssertEquals('*', specs[nOpen + 1].Patterns);
  AssertEquals('', TyRichFormatOfFilterIndex(False, 0));
  AssertEquals('', TyRichFormatOfFilterIndex(False, 1));
  AssertEquals('rtf', TyRichFormatOfFilterIndex(False, 2));
  AssertEquals('text', TyRichFormatOfFilterIndex(False, 3));
  AssertEquals('test-notes', TyRichFormatOfFilterIndex(False, nOpen));
  AssertEquals('test-import', TyRichFormatOfFilterIndex(False, nOpen + 1));
  AssertEquals('', TyRichFormatOfFilterIndex(False, nOpen + 2));

  specs := TyFsParseFilter(TyRichFormatFilter(True));
  AssertEquals(nSave + 2, Length(specs));
  AssertEquals('*.rtf', specs[0].Patterns);
  AssertEquals('*.txt', specs[1].Patterns);
  AssertEquals('*.tnote;*.tnotes', specs[nSave - 1].Patterns);
  AssertTrue(Pos('*.tout', specs[nSave].Patterns) > 0);
  AssertEquals('*', specs[nSave + 1].Patterns);
  AssertEquals('rtf', TyRichFormatOfFilterIndex(True, 1));
  AssertEquals('text', TyRichFormatOfFilterIndex(True, 2));
  AssertEquals('test-notes', TyRichFormatOfFilterIndex(True, nSave));
  AssertEquals('test-export', TyRichFormatOfFilterIndex(True, nSave + 1));
  AssertEquals('', TyRichFormatOfFilterIndex(True, nSave + 2));
  AssertEquals('', TyRichFormatOfFilterIndex(True, nSave + 3));
end;

function TTyRichRegistryTest.Progress(ADone, ATotal: Int64): Boolean;
begin
  FDone := ADone;
  FTotal := ATotal;
  Result := ADone = 0;
end;

procedure TTyRichRegistryTest.TestProgressStaysCancelled;
const
  Total = Int64(1) shl 35;
var
  ctx: TTyRichFormatContext;
begin
  ctx := TTyRichFormatContext.Create(nil, 'a.tnote', @Progress);
  try
    AssertEquals('a.tnote', ctx.FileName);
    AssertTrue(ctx.Control = nil);
    AssertTrue(ctx.Progress(0, Total));
    AssertFalse(ctx.Cancelled);
    AssertFalse(ctx.Progress(Total - 1, Total));
    AssertTrue(ctx.Cancelled);
    AssertFalse(ctx.Progress(0, Total));
    AssertEquals(Total - 1, FDone);
    AssertEquals(Total, FTotal);
  finally
    ctx.Free;
  end;
end;

procedure TTyRichRegistryTest.TestReadAllText;
var
  ctx: TTyRichFormatContext;
  st: TBytesStream;
begin
  ctx := TTyRichFormatContext.Create(nil, '', nil);
  try
    AssertTrue(ctx.Progress(1, 2));
    st := TBytesStream.Create(TBytes.Create(0, $FF, $FE, $2D, $4E));
    try
      st.Position := 1;
      AssertEquals('中', ctx.ReadAllText(st));
      AssertEquals('', ctx.ReadAllText(st));
    finally
      st.Free;
    end;
  finally
    ctx.Free;
  end;
end;

procedure TTyRichRegistryTest.TestReadUtf8BeforeAnsi;
var
  rich: TTyRichEdit;
  ctx: TTyRichFormatContext;

  procedure Check(const ABytes: TBytes; const AText: string);
  var
    st: TBytesStream;
  begin
    st := TBytesStream.Create(ABytes);
    try
      AssertEquals(AText, ctx.ReadAllText(st));
    finally
      st.Free;
    end;
  end;

begin
  rich := TTyRichEdit.Create(nil);
  try
    rich.TextCodePage := 1252;
    ctx := TTyRichFormatContext.Create(rich, '', nil);
    try
      AssertTrue(ctx.Control = rich);
      Check(TBytes.Create($EF, $BB, $BF, $C3, $A9), 'é');
      Check(TBytes.Create($E4, $B8, $AD, 13, 10, 65), '中'#13#10'A');
      Check(TBytes.Create($80), '€');
    finally
      ctx.Free;
    end;
  finally
    rich.Free;
  end;
end;

procedure TTyRichRegistryTest.TestLossless;
begin
  AssertFalse('a handler loses by default', TNotesFormat.Lossless);
  AssertTrue('RTF keeps everything', TyRichFormatLossless('rtf'));
  AssertTrue('names are case insensitive', TyRichFormatLossless(' RTF '));
  AssertFalse('plain text loses', TyRichFormatLossless('text'));
  AssertFalse('an unknown name', TyRichFormatLossless('test-notes'));
  AssertFalse('the automatic choice is no format', TyRichFormatLossless(''));
  TyRegisterRichFormat(TNotesFormat);
  TyRegisterRichFormat(TLosslessFormat);
  AssertFalse('a registered handler that loses', TyRichFormatLossless('test-notes'));
  AssertTrue('a handler that answers True', TyRichFormatLossless('Test-Lossless'));
  TyUnregisterRichFormat(TLosslessFormat);
  AssertFalse('unregistered, unknown again', TyRichFormatLossless('test-lossless'));
end;

initialization
  RegisterTest(TTyRichRegistryTest);

end.
