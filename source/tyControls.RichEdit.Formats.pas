unit tyControls.RichEdit.Formats;

{ Application file formats for TTyCustomRichEdit. Register classes, in the order
  they should appear in file dialogs. The control makes a fresh handler and
  context for each load or save. RTF and plain text stay with the control. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, tyControls.RichEdit, tyControls.RichEdit.Builder,
  tyControls.RichEdit.Visitor;

type
  TTyRichSniff = (rsnNo, rsnMaybe, rsnYes);
  TTyRichFormatProgress = function(ADone, ATotal: Int64): Boolean of object;

  TTyRichFormatContext = class
  private
    FControl: TTyCustomRichEdit;
    FFileName: string;
    FProgress: TTyRichFormatProgress;
    FCancelled: Boolean;
  public
    constructor Create(AControl: TTyCustomRichEdit; const AFileName: string;
      AProgress: TTyRichFormatProgress);
    { False cancels this operation. The handler should then raise EAbort. }
    function Progress(ADone, ATotal: Int64): Boolean;
    { Decode from the current stream position as plain text, returning UTF-8. }
    function ReadAllText(AStream: TStream): string;
    property FileName: string read FFileName;
    property Control: TTyCustomRichEdit read FControl;
    property Cancelled: Boolean read FCancelled;
  end;

  TTyRichFormatHandler = class
  public
    { The control makes a handler through its class reference, for each load and save:
      override Create to set up the handler's fields. }
    constructor Create; virtual;
    class function Name: string; virtual; abstract;
    class function DisplayName: string; virtual;
    class function Extensions: string; virtual; abstract;  // e.g. '.md;.markdown'
    class function CanLoad: Boolean; virtual;
    class function CanSave: Boolean; virtual;
    { False (the default): saving in this format can lose what a document holds, so
      an application asks before it replaces a document's own file with it. A
      handler that writes everything the control keeps answers True. }
    class function Lossless: Boolean; virtual;
    { rsnYes identifies the content, rsnMaybe needs a matching extension,
      rsnNo rules the handler out even if the extension matches. }
    class function Sniff(const AHead: TBytes; const AFileName: string): TTyRichSniff; virtual;
    procedure Load(AStream: TStream; ABuilder: TTyRichBuilder;
      AContext: TTyRichFormatContext); virtual;
    procedure Save(ASource: TTyRichContent; AStream: TStream;
      AContext: TTyRichFormatContext); virtual;
  end;
  TTyRichFormatHandlerClass = class of TTyRichFormatHandler;

{ Application formats only, indexed from zero in registration order. Names
  are case insensitive. The empty name, 'rtf' and 'text' are reserved: such a
  class is refused with ETyRichEdit. A new class replaces the old class of the
  same name; a class registered again keeps its place. An extension written
  without its dot ('md') is taken as '.md'. Unregister by class identity, so
  an old class cannot remove its replacement. }
procedure TyRegisterRichFormat(AClass: TTyRichFormatHandlerClass);
procedure TyUnregisterRichFormat(AClass: TTyRichFormatHandlerClass);
function TyRichFormatCount: Integer;
function TyRichFormats(AIndex: Integer): TTyRichFormatHandlerClass;
function TyFindRichFormat(const AName: string): TTyRichFormatHandlerClass;
{ On load, the control checks explicit PlainText and the RTF signature first.
  Registered extensions can include .rtf and .txt. A definite answer beats
  any extension match. Ties go to the most recently registered handler. }
function TyRichFormatFor(const AFileName: string; const AHead: TBytes): TTyRichFormatHandlerClass;
{ On save, match by extension only. Return nil for .rtf and .txt so the
  control uses its built-in formats. }
function TyRichFormatForSave(const AFileName: string): TTyRichFormatHandlerClass;
{ LCL filter indices start at one. The combined entries return an empty name
  for automatic detection. The built-in names are 'rtf' and 'text'. }
function TyRichFormatFilter(AForSave: Boolean): string;
function TyRichFormatOfFilterIndex(AForSave: Boolean; AIndex: Integer): string;
{ Whether saving in the format AName keeps everything a document holds: 'rtf' True,
  'text' False, a registered handler's Lossless, an unknown name False. }
function TyRichFormatLossless(const AName: string): Boolean;

implementation

uses
  StrUtils, tyControls.RichEdit.Model, tyControls.RichEdit.TextIO, tyControls.StrConsts;

var
  Handlers: array of TTyRichFormatHandlerClass;

constructor TTyRichFormatContext.Create(AControl: TTyCustomRichEdit;
  const AFileName: string; AProgress: TTyRichFormatProgress);
begin
  inherited Create;
  FControl := AControl;
  FFileName := AFileName;
  FProgress := AProgress;
end;

function TTyRichFormatContext.Progress(ADone, ATotal: Int64): Boolean;
begin
  if not FCancelled and Assigned(FProgress) then
    FCancelled := not FProgress(ADone, ATotal);
  Result := not FCancelled;
end;

function TTyRichFormatContext.ReadAllText(AStream: TStream): string;
var
  doc: TTyRichDocument;
  cp: Integer;
begin
  cp := 0;
  if FControl <> nil then cp := FControl.TextCodePage;
  doc := TTyRichDocument.Create;
  try
    TyRichLoadText(doc, AStream, teAuto, cp);
    Result := doc.Text.GetText(0, doc.Text.Length);
  finally
    doc.Free;
  end;
end;

constructor TTyRichFormatHandler.Create;
begin
  inherited Create;
end;

class function TTyRichFormatHandler.DisplayName: string;
begin
  Result := Name;
end;

class function TTyRichFormatHandler.CanLoad: Boolean;
begin
  Result := True;
end;

class function TTyRichFormatHandler.CanSave: Boolean;
begin
  Result := True;
end;

{ One entry of Extensions as it is matched: trimmed, with its dot ('md' is '.md'). }
function ExtensionEntry(const AEntry: string): string;
begin
  Result := Trim(AEntry);
  if (Result <> '') and (Result[1] <> '.') then Result := '.' + Result;
end;

class function TTyRichFormatHandler.Lossless: Boolean;
begin
  Result := False;
end;

function MatchesExtension(const AExt, AExtensions: string): Boolean;
var
  ext: string;
begin
  if AExt <> '' then
    for ext in SplitString(AExtensions, ';') do
      if SameText(AExt, ExtensionEntry(ext)) then Exit(True);
  Result := False;
end;

class function TTyRichFormatHandler.Sniff(const AHead: TBytes;
  const AFileName: string): TTyRichSniff;
begin
  if MatchesExtension(ExtractFileExt(AFileName), Extensions) then Result := rsnMaybe
  else Result := rsnNo;
end;

procedure TTyRichFormatHandler.Load(AStream: TStream; ABuilder: TTyRichBuilder;
  AContext: TTyRichFormatContext);
begin
  raise ETyRichEdit.CreateFmt(rsRichFormatCannotLoad, [DisplayName]);
end;

procedure TTyRichFormatHandler.Save(ASource: TTyRichContent; AStream: TStream;
  AContext: TTyRichFormatContext);
begin
  raise ETyRichEdit.CreateFmt(rsRichFormatCannotSave, [DisplayName]);
end;

procedure TyRegisterRichFormat(AClass: TTyRichFormatHandlerClass);
var
  name: string;
  handler: TTyRichFormatHandlerClass;
begin
  if AClass = nil then Exit;
  name := Trim(AClass.Name);
  if (name = '') or SameText(name, 'rtf') or SameText(name, 'text') then
    raise ETyRichEdit.CreateFmt(rsRichFormatBadName, [AClass.Name]);
  for handler in Handlers do
    if handler = AClass then Exit;
  TyUnregisterRichFormat(TyFindRichFormat(name));
  SetLength(Handlers, Length(Handlers) + 1);
  Handlers[High(Handlers)] := AClass;
end;

procedure TyUnregisterRichFormat(AClass: TTyRichFormatHandlerClass);
var
  i: Integer;
begin
  if AClass = nil then Exit;
  for i := 0 to High(Handlers) do
    if Handlers[i] = AClass then
    begin
      Delete(Handlers, i, 1);
      Exit;
    end;
end;

function TyRichFormatCount: Integer;
begin
  Result := Length(Handlers);
end;

function TyRichFormats(AIndex: Integer): TTyRichFormatHandlerClass;
begin
  if (AIndex < 0) or (AIndex > High(Handlers)) then Exit(nil);
  Result := Handlers[AIndex];
end;

function TyFindRichFormat(const AName: string): TTyRichFormatHandlerClass;
var
  name: string;
  handler: TTyRichFormatHandlerClass;
begin
  name := Trim(AName);
  for handler in Handlers do
    if SameText(Trim(handler.Name), name) then Exit(handler);
  Result := nil;
end;

function CustomExtension(const AFileName: string): string;
begin
  Result := ExtractFileExt(AFileName);
  if SameText(Result, '.rtf') or SameText(Result, '.txt') then Result := '';
end;

function TyRichFormatFor(const AFileName: string; const AHead: TBytes): TTyRichFormatHandlerClass;
const
  MaxHead = 4096;
var
  i: Integer;
  ext: string;
  head: TBytes;
  handler: TTyRichFormatHandlerClass;
begin
  Result := nil;
  ext := ExtractFileExt(AFileName);
  if Length(AHead) > MaxHead then head := Copy(AHead, 0, MaxHead)
  else head := AHead;
  for i := High(Handlers) downto 0 do
  begin
    handler := Handlers[i];
    if not handler.CanLoad then Continue;
    case handler.Sniff(head, AFileName) of
      rsnYes: Exit(handler);
      rsnMaybe:
        if (Result = nil) and MatchesExtension(ext, handler.Extensions) then
          Result := handler;   // an earlier handler may still know the signature
    end;
  end;
end;

function TyRichFormatForSave(const AFileName: string): TTyRichFormatHandlerClass;
var
  i: Integer;
  ext: string;
  handler: TTyRichFormatHandlerClass;
begin
  Result := nil;
  ext := CustomExtension(AFileName);
  if ext = '' then Exit;
  for i := High(Handlers) downto 0 do
  begin
    handler := Handlers[i];
    if handler.CanSave and MatchesExtension(ext, handler.Extensions) then Exit(handler);
  end;
end;

function FileMasks(const AExtensions: string): string;
var
  ext: string;
begin
  Result := '';
  for ext in SplitString(AExtensions, ';') do
    if (Trim(ext) <> '') and (Pos('|', ext) = 0) then
    begin
      if Result <> '' then Result := Result + ';';
      Result := Result + '*' + ExtensionEntry(ext);
    end;
end;

{ Count the entries in the same pass that builds the filter. Only the
  combined entries (all documents / all files) have no format name. }
function BuildFilter(AForSave: Boolean; AIndex: Integer; out AName: string): string;
var
  handler: TTyRichFormatHandlerClass;
  masks: string;
  index: Integer;

  procedure Add(const AFormat, ACaption, AMasks: string);
  var
    caption: string;
  begin
    Inc(index);
    if AIndex > 0 then
    begin
      if AIndex = index then AName := AFormat;
      Exit;
    end;
    // LCL treats every vertical bar as a separator, even inside a caption.
    caption := StringReplace(ACaption, '|', '/', [rfReplaceAll]);
    if AMasks = '' then
    begin
      // Signature-only format: allow an explicit choice for any file.
      Result := Result + caption + '|*|';
      Exit;
    end;
    if not AForSave then
    begin
      if masks <> '' then masks := masks + ';';
      masks := masks + AMasks;
    end;
    Result := Result + caption + ' (' + AMasks + ')|' + AMasks + '|';
  end;

begin
  Result := '';
  AName := '';
  masks := '';
  index := Ord(not AForSave);   // leave room for all documents
  Add('rtf', rsRichFormatRtf, '*.rtf');
  Add('text', rsRichFormatText, '*.txt');
  for handler in Handlers do
    if (AForSave and handler.CanSave) or (not AForSave and handler.CanLoad) then
      Add(handler.Name, handler.DisplayName, FileMasks(handler.Extensions));
  if AIndex > 0 then Exit;
  if not AForSave then
    Result := rsRichFormatDocuments + ' (' + masks + ')|' + masks + '|' + Result;
  Result := Result + rsRichActAllFiles + '|*';
end;

function TyRichFormatFilter(AForSave: Boolean): string;
var
  name: string;
begin
  Result := BuildFilter(AForSave, 0, name);
end;

function TyRichFormatOfFilterIndex(AForSave: Boolean; AIndex: Integer): string;
begin
  if AIndex < 1 then Exit('');
  BuildFilter(AForSave, AIndex, Result);
end;

function TyRichFormatLossless(const AName: string): Boolean;
var
  handler: TTyRichFormatHandlerClass;
begin
  if SameText(Trim(AName), 'rtf') then Exit(True);
  handler := TyFindRichFormat(AName);
  Result := (handler <> nil) and handler.Lossless;   // 'text' is reserved: never found
end;

end.
