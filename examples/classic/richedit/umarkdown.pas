unit umarkdown;

{ A teaching example of writing a format handler for a subset of Markdown.
  Headings and code are conventions shared by the reader and writer. The
  writer normalizes the spelling and drops cell merges in GFM tables.
  Relative images stay under the document directory. A picture view has no
  caption, so a stream export uses the plain description [image]. }

{$mode objfpc}{$H+}

interface

uses
  Classes, tyControls.RichEdit.Builder, tyControls.RichEdit.Visitor,
  tyControls.RichEdit.Formats;

type
  TMarkdownFormat = class(TTyRichFormatHandler)
  public
    class function Name: string; override;
    class function DisplayName: string; override;
    class function Extensions: string; override;
    procedure Load(AStream: TStream; ABuilder: TTyRichBuilder;
      AContext: TTyRichFormatContext); override;
    procedure Save(ASource: TTyRichContent; AStream: TStream;
      AContext: TTyRichFormatContext); override;
  end;

implementation

uses
  {$IFDEF MSWINDOWS}Windows,{$ELSE}BaseUnix,{$ENDIF}
  SysUtils, StrUtils, Math, Graphics, LazFileUtils, tyControls.RichEdit.Attrs,
  tyControls.RichEdit;

class function TMarkdownFormat.Name: string;
begin
  Result := 'markdown';
end;

class function TMarkdownFormat.DisplayName: string;
begin
  Result := 'Markdown';
end;

class function TMarkdownFormat.Extensions: string;
begin
  Result := '.md;.markdown';
end;

const
  HeadingSize: array[1..6] of Integer = (28, 24, 20, 18, 16, 14);
  CodeFont = 'Consolas';
  CodeShade = TColor($F4F2F0);
  QuoteShade = TColor($FFF7EE);
  Letters = ['A'..'Z', 'a'..'z'];
  WordChars = Letters + ['0'..'9'];
  Punctuation = ['!'..'/', ':'..'@', '['..'`', '{'..'~'];

function RunLength(const S: string; P: Integer; C: Char): Integer;
begin
  Result := 0;
  while (P + Result <= Length(S)) and (S[P + Result] = C) do Inc(Result);
end;

function Unescape(const S: string): string;
var
  i, n: Integer;
begin
  Result := '';
  SetLength(Result, Length(S));
  i := 1;
  n := 0;
  while i <= Length(S) do
  begin
    if (S[i] = '\') and (i < Length(S)) and (S[i + 1] in Punctuation) then Inc(i);
    Inc(n);
    Result[n] := S[i];
    Inc(i);
  end;
  SetLength(Result, n);
end;

{ Only local paths below the document directory. Check every component before
  following it, including directory links, drive names and network shares. }
function LocalImage(const AFileName, ATarget: string): string;
var
  dir, part: string;
  i: Integer;
begin
  Result := '';
  if (AFileName = '') or (ATarget = '') or (ATarget[1] in ['/', '\']) or (Pos(':', ATarget) > 0) or
     (Pos(#0, ATarget) > 0) then Exit;
  dir := ExtractFilePath(ExpandFileName(AFileName));
  for part in ATarget.Split(['/', '\']) do
  begin
    if part = '.' then Continue;
    i := Length(part);
    if (i = 0) or (part[i] in ['.', ' ']) then Exit;
    dir := IncludeTrailingPathDelimiter(dir) + part;
    if FileIsSymlink(dir) then Exit;
  end;
  if FileExists(dir) then Result := dir;
end;

function AddImage(B: TTyRichBuilder; const AFileName, ATarget: string): Boolean;
var
  name, ext: string;
  bytes: TBytes;
  f: TFileStream;
begin
  Result := False;
  name := LocalImage(AFileName, ATarget);
  if name = '' then Exit;
  ext := LowerCase(ExtractFileExt(name));
  try
    if (ext = '.png') or (ext = '.jpg') or (ext = '.jpeg') then
    begin
      f := TFileStream.Create(name, fmOpenRead or fmShareDenyWrite);
      try
        bytes := nil;
        SetLength(bytes, f.Size);
        if Length(bytes) = 0 then Exit;
        f.ReadBuffer(bytes[0], Length(bytes));
      finally
        f.Free;
      end;
      B.PictureBytes(bytes);
    end
    else
      B.Picture(name);
    Result := True;
  except
    on ETyRichEdit do Exit;  // missing or unreadable: retain the literal text
    on EStreamError do Exit;
  end;
end;

{ Find a matching bracket, skipping escaped punctuation and nested pairs. }
function Closing(const S: string; P: Integer; C: Char): Integer;
var
  depth, i: Integer;
begin
  depth := 1;
  i := P + 1;
  while i <= Length(S) do
  begin
    if S[i] = '\' then Inc(i)
    else if S[i] = S[P] then Inc(depth)
    else if S[i] = C then
    begin
      Dec(depth);
      if depth = 0 then Exit(i);
    end;
    Inc(i);
  end;
  Result := 0;
end;

function CodeEnd(const S: string; P, N: Integer): Integer;
var
  len: Integer;
begin
  repeat
    P := PosEx(#96, S, P);
    if P = 0 then Exit(0);
    len := RunLength(S, P, #96);
    if len = N then Exit(P);
    Inc(P, len);
  until False;
end;

procedure ReadInline(B: TTyRichBuilder; const S, AFileName: string; ABold: Boolean);
var
  styles, change: TFontStyles;
  i, start, p, q, n: Integer;
  code, target, caption: string;
  image: Boolean;

  procedure Flush;
  begin
    if i > start then B.Text(Copy(S, start, i - start));
  end;

begin
  styles := [];
  B.Bold(ABold);
  start := 1;
  i := 1;
  while i <= Length(S) do
  begin
    if (S[i] = '\') and (i < Length(S)) and (S[i + 1] in Punctuation) then
    begin
      Flush;
      Inc(i);
      start := i;
    end
    else if S[i] = #96 then
    begin
      n := RunLength(S, i, #96);
      p := CodeEnd(S, i + n, n);
      if p = 0 then
      begin
        Inc(i, n);
        Continue;
      end;
      Flush;
      code := Copy(S, i + n, p - i - n);
      if (Length(code) >= 2) and (code[1] = ' ') and (code[Length(code)] = ' ') and
         (Trim(code) <> '') then code := Copy(code, 2, Length(code) - 2);
      B.Font(CodeFont).Highlight(CodeShade).Text(code).Font('').Highlight(clNone);
      i := p + n;
      start := i;
      Continue;
    end
    else if (S[i] = '[') or ((S[i] = '!') and (i < Length(S)) and (S[i + 1] = '[')) then
    begin
      image := S[i] = '!';
      p := Closing(S, i + Ord(image), ']');
      if (p > 0) and (p < Length(S)) and (S[p + 1] = '(') then
      begin
        q := Closing(S, p + 1, ')');
        if q > 0 then
        begin
          Flush;
          target := Unescape(Trim(Copy(S, p + 2, q - p - 2)));
          if (Length(target) >= 2) and (target[1] = '<') and (target[Length(target)] = '>') then
            target := Copy(target, 2, Length(target) - 2);
          caption := Unescape(Copy(S, i + Ord(image) + 1, p - i - Ord(image) - 1));
          if image then
          begin
            if not AddImage(B, AFileName, target) then B.Text(Copy(S, i, q - i + 1));
          end
          else if (target <> '') and (target <> '#') and (Pos(#10, target) = 0) then
            B.Link(caption, target)
          else
            B.Text(Copy(S, i, q - i + 1));
          i := q + 1;
          start := i;
          Continue;
        end;
      end;
    end
    else if S[i] in ['*', '_', '~'] then
    begin
      n := RunLength(S, i, S[i]);
      change := [];
      if S[i] = '~' then
      begin
        if n = 2 then change := [fsStrikeOut];
      end
      else if n <= 3 then
      begin
        if Odd(n) then Include(change, fsItalic);
        if n >= 2 then Include(change, fsBold);
      end;
      if (S[i] = '_') and (i > 1) and (S[i - 1] in WordChars) and
         (i + n <= Length(S)) and (S[i + n] in WordChars) then change := [];
      // A triple can close as two stars and a single star in either order.
      if (change <> []) and ((styles * change <> []) or
         ((i + n <= Length(S)) and (S[i + n] > ' ') and
          (PosEx(Copy(S, i, Min(n, 2)), S, i + n) > 0))) then
      begin
        Flush;
        styles := styles >< change;
        B.Bold(ABold or (fsBold in styles)).Italic(fsItalic in styles)
          .StrikeOut(fsStrikeOut in styles);
        start := i + n;
      end;
      Inc(i, n);
      Continue;
    end;
    Inc(i);
  end;
  Flush;
end;

{ The outer pipes are optional. Protect an escaped pipe even in a code span:
  GFM splits the row before it reads the inline markup. }
function SplitRow(const S: string; Cells: TStrings): Boolean;
var
  i, start: Integer;

  procedure AddCell;
  begin
    Cells.Add(StringReplace(Trim(Copy(S, start, i - start)), '\|', '|', [rfReplaceAll]));
  end;

begin
  Cells.Clear;
  Result := False;
  i := 1;
  start := 1;
  while i <= Length(S) do
  begin
    if S[i] = '\' then
    begin
      if i < Length(S) then Inc(i);
    end
    else if S[i] = '|' then
    begin
      Result := True;
      if i > 1 then AddCell;
      start := i + 1;
    end;
    Inc(i);
  end;
  if start < i then AddCell;
end;

function IsDivider(Cells: TStrings): Boolean;
var
  cell, s: string;
begin
  for cell in Cells do
  begin
    s := TrimSet(cell, [':']);
    if (s = '') or (RunLength(s, 1, '-') <> Length(s)) then Exit(False);
  end;
  Result := (Cells.Count > 0) and (Cells.Count <= 63);  // builder's column limit
end;

function HardBreak(var S: string): Boolean;
var
  n: Integer;
begin
  Result := EndsStr('  ', S);
  if Result then S := TrimRight(S)
  else
  begin
    n := Length(S);
    while (n > 0) and (S[n] = '\') do Dec(n);
    Result := Odd(Length(S) - n);
    if Result then SetLength(S, Length(S) - 1);
  end;
end;

procedure TMarkdownFormat.Load(AStream: TStream; ABuilder: TTyRichBuilder;
  AContext: TTyRichFormatContext);
var
  lines, cells: TStringList;
  i, n, heading, level: Integer;
  indents: array[0..CTyMaxListLevel] of Integer;
  first, quote: Boolean;
  s, next: string;

  procedure Advance;
  begin
    Inc(i);
    if (i mod 128 = 0) and not AContext.Progress(i, lines.Count) then Abort;
  end;

  procedure ReadFence(C: Char; Width: Integer);
  var
    line: string;
    start: Integer;
  begin
    ABuilder.Font(CodeFont).Shading(CodeShade);
    start := i;
    while i < lines.Count do
    begin
      line := Trim(lines[i]);
      if (Length(line) >= Width) and (RunLength(line, 1, C) = Length(line)) then
      begin
        Advance;
        Break;
      end;
      if i > start then ABuilder.Text(#10);
      ABuilder.Text(lines[i]);
      Advance;
    end;
  end;

  function ReadTable: Boolean;
  var
    cols, col: Integer;
    header: Boolean;
  begin
    Result := False;
    if (i >= lines.Count) or (Pos('|', s) = 0) or
       not SplitRow(Trim(lines[i]), cells) or not IsDivider(cells) then Exit;
    cols := cells.Count;
    if not SplitRow(Trim(s), cells) or (cells.Count <> cols) then Exit;
    Advance;
    ABuilder.Table([]);
    header := True;
    repeat
      if not header then ABuilder.Row;
      for col := 0 to cols - 1 do
      begin
        ABuilder.Cell.Reset;
        if col < cells.Count then ReadInline(ABuilder, cells[col], AContext.FileName, header);
      end;
      header := False;
      if (i >= lines.Count) or not SplitRow(Trim(lines[i]), cells) then Break;
      Advance;
    until False;
    ABuilder.EndTable;
    Result := True;
  end;

  function ReadList: Boolean;
  var
    p, indent, number: Integer;
    kind: TNumberingStyle;
  begin
    Result := False;
    kind := nsBullet;
    p := 1;
    number := 0;
    if s[1] in Letters then
    begin
      if (Length(s) < 2) or (s[2] <> '.') then Exit;
      p := 2;
      kind := TNumberingStyle.lkLowerAlpha;
      if s[1] in ['A'..'Z'] then kind := TNumberingStyle.lkUpperAlpha;
      number := Ord(UpCase(s[1])) - Ord('A') + 1;
    end
    else if not (s[1] in ['-', '+', '*']) then
    begin
      kind := TNumberingStyle.lkDecimal;
      while (p <= Length(s)) and (s[p] in ['0'..'9']) do Inc(p);
      if (p = 1) or (p > 10) or (p > Length(s)) or not (s[p] in ['.', ')']) then Exit;
      number := StrToInt(Copy(s, 1, p - 1));
    end;
    if (p = Length(s)) or not (s[p + 1] in [' ', #9]) then Exit;
    indent := Length(lines[i - 1]) - Length(s);
    while (level > 0) and (indents[level] > indent) do Dec(level);
    if (indent > indents[level]) and (level < High(indents)) then Inc(level);
    indents[level] := indent;
    if kind = nsBullet then ABuilder.Bullet(level) else ABuilder.Numbered(kind, level, number);
    s := TrimLeft(Copy(s, p + 2, MaxInt));
    Result := True;
  end;

begin
  lines := TStringList.Create;
  cells := TStringList.Create;
  try
    lines.Text := AContext.ReadAllText(AStream);
    if not AContext.Progress(0, lines.Count) then Abort;
    first := True;
    level := 0;
    indents[0] := 0;
    i := 0;
    while i < lines.Count do
    begin
      s := TrimLeft(lines[i]);
      Advance;
      if s = '' then Continue;
      if not first then ABuilder.Paragraph;
      first := False;
      ABuilder.Reset;
      n := RunLength(s, 1, s[1]);
      if (n >= 3) and ((s[1] = '~') or ((s[1] = #96) and (PosEx(#96, s, n + 1) = 0))) then
      begin
        ReadFence(s[1], n);
        Continue;
      end;
      if ReadTable then Continue;
      heading := 0;
      quote := s[1] = '>';
      if not ReadList then
      begin
        level := 0;
        indents[0] := 0;
        if quote then
        begin
          ABuilder.Indent(18, 0, 0).Shading(QuoteShade);
          s := TrimLeft(Copy(s, 2, MaxInt));
        end
        else if (s[1] = '#') and (n <= High(HeadingSize)) and (n < Length(s)) and
           (s[n + 1] in [' ', #9]) then
        begin
          heading := n;
          ABuilder.Font('', HeadingSize[n]).Spacing(12, 6);
          s := TrimLeft(Copy(s, n + 1, MaxInt));
        end;
      end;
      while (i < lines.Count) and (Trim(lines[i]) <> '') and HardBreak(s) do
      begin
        next := TrimLeft(lines[i]);
        if quote and (next[1] = '>') then next := TrimLeft(Copy(next, 2, MaxInt));
        s := s + #10 + next;
        Advance;
      end;
      ReadInline(ABuilder, TrimRight(s), AContext.FileName, heading <> 0);
    end;
    if not AContext.Progress(i, lines.Count) then Abort;
  finally
    cells.Free;
    lines.Free;
  end;
end;

{ The writer only sees the public visitor records. The first row is the
  header, irrespective of how its author formatted it. }
type
  TImageData = class(TMemoryStream)
  private
    {$IFDEF MSWINDOWS}
    FOriginal: TByHandleFileInformation;
    {$ELSE}
    FOriginal: Stat;
    {$ENDIF}
  public
    function Matches(AHandle: THandle): Boolean;
    procedure WriteNew(const AName: string);
    procedure Rollback(const AName: string);
  end;

  TMarkdownWriter = class(TTyRichVisitor)
  private
    FOutput: TStream;
    FNewImages: TStringList;
    FFileName, FLine, FPrefix, FLinkEnd, FRow: string;
    FCode, FBold, FTable, FHeader, FList, FLastList, FWritten, FLinkOpen: Boolean;
    FColumns, FCell, FImage: Integer;
    FMarkStart: array[TFontStyle] of Integer;
    procedure WriteLine(const S: string; ASeparate: Boolean);
    procedure SetMarks(AStyles: TFontStyles);
    procedure FormatRun(const AChar: TTyRichCharInfo);
    procedure FinishLinkPart;
    function ImageFile(APicture: TTyRichPictureView): string;
  public
    procedure BeginParagraph(const APara: TTyRichParaInfo); override;
    procedure EndParagraph; override;
    procedure Text(const S: string; const AChar: TTyRichCharInfo); override;
    procedure LineBreak; override;
    procedure BeginLink(const AURL: string); override;
    procedure EndLink; override;
    procedure Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo); override;
    procedure Opaque(const AInfo: TTyRichOpaqueInfo); override;
    procedure BeginTable(const ATable: TTyRichTableInfo); override;
    procedure BeginCell(const ACell: TTyRichCellInfo); override;
    procedure EndCell; override;
    procedure EndRow; override;
    procedure EndTable; override;
  end;

function Escaped(const S: string; AChars: TSysCharSet): string;
var
  i, n: Integer;
begin
  Result := '';
  SetLength(Result, 2 * Length(S));
  n := 0;
  for i := 1 to Length(S) do
  begin
    if S[i] in AChars then
    begin
      Inc(n);
      Result[n] := '\';
    end;
    Inc(n);
    Result[n] := S[i];
  end;
  SetLength(Result, n);
end;

{ Use a longer delimiter than any run in the code itself. }
function Ticks(const S: string; AMin: Integer): string;
var
  i, n: Integer;
begin
  i := 1;
  while i <= Length(S) do
  begin
    n := RunLength(S, i, #96);
    AMin := Max(AMin, n + 1);
    Inc(i, n + 1);
  end;
  Result := StringOfChar(#96, AMin);
end;

procedure TMarkdownWriter.WriteLine(const S: string; ASeparate: Boolean);
const
  LF: Char = #10;
begin
  if ASeparate and FWritten then FOutput.WriteBuffer(LF, 1);
  if S <> '' then FOutput.WriteBuffer(S[1], Length(S));
  FOutput.WriteBuffer(LF, 1);
  FWritten := True;
  FLastList := FList;
end;

procedure TMarkdownWriter.BeginParagraph(const APara: TTyRichParaInfo);
var
  n: Integer;
begin
  FPrefix := '';
  FBold := FHeader;
  FCode := False;
  FList := False;
  if FTable and (FLine <> '') then FLine := FLine + ' ';
  if FTable then Exit;
  FList := APara.ListKind <> nsNone;
  if FList then
  begin
    FPrefix := StringOfChar(' ', APara.ListLevel * 4);
    if APara.ListKind = nsBullet then FPrefix := FPrefix + '- '
    else if (APara.ListKind in [TNumberingStyle.lkLowerAlpha, TNumberingStyle.lkUpperAlpha])
        and (APara.ListNumber in [1..26]) and (APara.ListMarker <> '') then
      FPrefix := FPrefix + APara.ListMarker[1] + '. '
    else FPrefix := FPrefix + IntToStr(APara.ListNumber) + '. ';
  end
  else if (APara.LeftPt > 0) and (APara.Shading = QuoteShade) then FPrefix := '> '
  else if APara.Shading = CodeShade then FCode := True  // empty blocks have no run
  else if CurrentChar.Bold then
    for n := Low(HeadingSize) to High(HeadingSize) do
      if CurrentChar.SizePt = HeadingSize[n] then
      begin
        FPrefix := StringOfChar('#', n) + ' ';
        FBold := True;
        Break;
      end;
end;

procedure TMarkdownWriter.EndParagraph;
var
  fence: string;
  p: Integer;
begin
  FinishLinkPart;
  SetMarks([]);
  if FTable then Exit;
  if FCode then
  begin
    fence := Ticks(FLine, 3);
    FLine := fence + #10 + FLine + #10 + fence;
  end
  else if (FPrefix = '') and (FLine <> '') then
  begin
    // A paragraph of literal text must not turn into a block marker.
    p := 1;
    while (p <= Length(FLine)) and (FLine[p] in ['0'..'9']) do Inc(p);
    if (FLine[1] in Letters) and (Length(FLine) > 1) and (FLine[2] = '.') then p := 2;
    if (FLine[1] in ['#', '>']) or StartsStr('- ', FLine) or StartsStr('+ ', FLine) or
       ((p > 1) and (p < Length(FLine)) and (FLine[p] in ['.', ')']) and
        (FLine[p + 1] = ' ')) then Insert('\', FLine, p);
  end;
  if (FLine <> '') or (FPrefix <> '') then
    WriteLine(FPrefix + FLine, not (FList and FLastList));
  FLine := '';
end;

{ Delay inserting the opening marks until their spans end. When two marks
  start together, the longer one will enclose the shorter one, in either
  order: ~~**a** b~~ or **~~a~~ b**. }
procedure TMarkdownWriter.SetMarks(AStyles: TFontStyles);
const
  mark: array[TFontStyle] of string = ('**', '*', '', '~~');
var
  pos: Integer;
  style, closing: TFontStyle;
  delimiter: string;

  function FollowsTripleStar(AStart: Integer): Boolean;
  var
    i: Integer;
  begin
    Result := (AStart > 3) and (Copy(FLine, AStart - 3, 3) = '***');
    if not Result then Exit;
    // An odd number of backslashes escapes the first star, leaving only two marks.
    i := AStart - 4;
    while (i > 0) and (FLine[i] = '\') do Dec(i);
    Result := not Odd(AStart - 4 - i);
  end;

begin
  repeat
    pos := 0;
    for style in [fsBold, fsItalic, fsStrikeOut] - AStyles do
      if FMarkStart[style] > pos then
      begin
        closing := style;
        pos := FMarkStart[style];
      end;
    if pos = 0 then Break;
    // Close nested marks first. A continuing one reopens on the next run.
    for style in AStyles do
      if FMarkStart[style] > pos then
      begin
        closing := style;
        pos := FMarkStart[style];
      end;
    delimiter := mark[closing];
    // Reopening the inner style after *** must not make four or five stars.
    if (closing in [fsBold, fsItalic]) and FollowsTripleStar(pos) then
      delimiter := StringOfChar('_', Length(delimiter));
    Insert(delimiter, FLine, pos);
    FLine := FLine + delimiter;
    FMarkStart[closing] := 0;
  until False;
  for style in AStyles do
    if FMarkStart[style] = 0 then FMarkStart[style] := Length(FLine) + 1;
end;

procedure TMarkdownWriter.FormatRun(const AChar: TTyRichCharInfo);
var
  styles: TFontStyles;
begin
  if FLinkOpen then Exit;
  styles := [];
  if AChar.Bold and not FBold then Include(styles, fsBold);
  if AChar.Italic then Include(styles, fsItalic);
  if AChar.StrikeOut then Include(styles, fsStrikeOut);
  SetMarks(styles);
  // Open on the first actual run of each paragraph, using its own format.
  if FLinkEnd <> '' then
  begin
    FLine := FLine + '[';
    FLinkOpen := True;
  end;
end;

procedure TMarkdownWriter.Text(const S: string; const AChar: TTyRichCharInfo);
var
  tick, code: string;
begin
  if S = '' then Exit;
  if FCode and (FLine = '') and not SameText(AChar.FontName, CodeFont) then FCode := False;
  if FCode then
  begin
    FLine := FLine + S;
    Exit;
  end;
  FormatRun(AChar);
  if SameText(AChar.FontName, CodeFont) and (AChar.Highlight = CodeShade) then
  begin
    tick := Ticks(S, 1);
    code := S;
    if (S[1] = #96) or (S[Length(S)] = #96) or
       ((S[1] = ' ') and (S[Length(S)] = ' ') and (Trim(S) <> '')) then
      code := ' ' + code + ' ';
    FLine := FLine + tick + code + tick;
  end
  else FLine := FLine + Escaped(S, ['\', '*', '_', '~', '[', ']', #96]);
end;

procedure TMarkdownWriter.LineBreak;
begin
  if FTable then FLine := FLine + ' '
  else if FCode then FLine := FLine + #10
  else
  begin
    FLine := FLine + '  '#10;
    if FPrefix = '> ' then FLine := FLine + FPrefix
    else if FList then FLine := FLine + StringOfChar(' ', Length(FPrefix));
  end;
end;

procedure TMarkdownWriter.BeginLink(const AURL: string);
begin
  if EndsStr('!', FLine) then Insert('\', FLine, Length(FLine));  // not an image
  FLinkEnd := '](' + Escaped(AURL, ['\', '(', ')']) + ')';
end;

{ A field can span paragraphs. Write one complete link per nonempty part. }
procedure TMarkdownWriter.FinishLinkPart;
begin
  if FLinkOpen then FLine := FLine + FLinkEnd;
  FLinkOpen := False;
end;

procedure TMarkdownWriter.EndLink;
begin
  FinishLinkPart;
  FLinkEnd := '';
end;

procedure TMarkdownWriter.Opaque(const AInfo: TTyRichOpaqueInfo);
begin
  Text(AInfo.DisplayText, CurrentChar);
end;

procedure TMarkdownWriter.BeginTable(const ATable: TTyRichTableInfo);
begin
  FTable := True;
  FHeader := True;
  FColumns := Length(ATable.ColWidthsTwips);
  FList := False;
end;

procedure TMarkdownWriter.BeginCell(const ACell: TTyRichCellInfo);
begin
  // The visitor skips places covered by a merge. GFM still needs those columns.
  while FCell < ACell.Col do EndCell;
end;

procedure TMarkdownWriter.EndCell;
begin
  FRow := FRow + '| ' + StringReplace(FLine, '|', '\|', [rfReplaceAll]) + ' ';
  FLine := '';
  Inc(FCell);
end;

procedure TMarkdownWriter.EndRow;
begin
  if FHeader then FColumns := Max(FColumns, FCell);
  while FCell < FColumns do EndCell;
  WriteLine(FRow + '|', FHeader);
  if FHeader then WriteLine(DupeString('| --- ', FColumns) + '|', False);
  FHeader := False;
  FRow := '';
  FCell := 0;
end;

procedure TMarkdownWriter.EndTable;
begin
  FTable := False;
end;

{ Reuse a sibling only if it contains exactly the same bytes. An exclusive
  create also protects a file that appeared after the existence check. }
function TImageData.Matches(AHandle: THandle): Boolean;
var
  buf: array[0..8191] of Byte;
  n: LongInt;
  offset: PtrInt;
begin
  offset := 0;
  repeat
    n := FileRead(AHandle, buf, SizeOf(buf));
    if n = 0 then Exit(offset = Size);
    if (n < 0) or (n > Size - offset) or
       not CompareMem(PByte(Memory) + offset, @buf[0], n) then Exit(False);
    Inc(offset, n);
  until False;
end;

{$IFDEF MSWINDOWS}
const
  DeleteAccess = $10000;
  FileDispositionInfo = 4;

function SetFileInformationByHandle(h: THandle; InfoClass: Integer; Info: Pointer;
  InfoSize: DWORD): LongBool; stdcall; external 'kernel32' name 'SetFileInformationByHandle';
{$ENDIF}

procedure RemoveOpenImage(h: THandle; const AName: string);
{$IFDEF MSWINDOWS}
var
  remove: LongBool;
begin
  // Delete the verified file by handle, even if its directory was renamed.
  remove := True;
  SetFileInformationByHandle(h, FileDispositionInfo, @remove, SizeOf(remove));
{$ELSE}
var
  opened, named: Stat;
begin
  if (fpFStat(h, opened) = 0) and (fpLStat(AName, named) = 0) and
     (opened.st_dev = named.st_dev) and (opened.st_ino = named.st_ino) then fpUnlink(AName);
{$ENDIF}
end;

procedure TImageData.WriteNew(const AName: string);
var
  h: THandle;
  st: THandleStream;
begin
  {$IFDEF MSWINDOWS}
  h := CreateFileW(PWideChar(UTF8Decode(AName)), GENERIC_WRITE or DeleteAccess, 0, nil,
    CREATE_NEW, FILE_ATTRIBUTE_NORMAL, 0);
  {$ELSE}
  h := fpOpen(AName, O_WRONLY or O_CREAT or O_EXCL, &666);
  {$ENDIF}
  if h = THandle(-1) then RaiseLastOSError;
  try
    try
      {$IFDEF MSWINDOWS}
      if not GetFileInformationByHandle(h, FOriginal) then RaiseLastOSError;
      {$ELSE}
      if fpFStat(h, FOriginal) <> 0 then RaiseLastOSError;
      {$ENDIF}
      st := THandleStream.Create(h);
      try
        SaveToStream(st);
      finally
        st.Free;
      end;
    except
      RemoveOpenImage(h, AName);  // includes a short write
      raise;
    end;
  finally
    FileClose(h);
  end;
end;

{ A progress callback may have replaced or edited a new file. Remove it only
  if both its identity and its bytes are still ours. }
procedure TImageData.Rollback(const AName: string);
var
  h: THandle;
  {$IFDEF MSWINDOWS}
  info: TByHandleFileInformation;
  {$ELSE}
  info: Stat;
  {$ENDIF}
begin
  {$IFDEF MSWINDOWS}
  h := CreateFileW(PWideChar(UTF8Decode(AName)), GENERIC_READ or DeleteAccess, 0,
    nil, OPEN_EXISTING, $00200000, 0);  // FILE_FLAG_OPEN_REPARSE_POINT
  {$ELSE}
  h := fpOpen(AName, O_RDONLY or O_NOFOLLOW or O_NONBLOCK);
  {$ENDIF}
  if h = THandle(-1) then Exit;
  try
    {$IFDEF MSWINDOWS}
    info := Default(TByHandleFileInformation);
    if not GetFileInformationByHandle(h, info) or
       (info.dwVolumeSerialNumber <> FOriginal.dwVolumeSerialNumber) or
       (info.nFileIndexHigh <> FOriginal.nFileIndexHigh) or
       (info.nFileIndexLow <> FOriginal.nFileIndexLow) then Exit;
    {$ELSE}
    if (fpFStat(h, info) <> 0) or (info.st_dev <> FOriginal.st_dev) or
       (info.st_ino <> FOriginal.st_ino) then Exit;
    {$ENDIF}
    if Matches(h) then RemoveOpenImage(h, AName);
  finally
    FileClose(h);
  end;
end;

function TMarkdownWriter.ImageFile(APicture: TTyRichPictureView): string;
const
  PngMagic = #$89'PNG'#13#10#26#10;
  JpegMagic = #$FF#$D8#$FF;
var
  data: TImageData;
  h: THandle;
  slot: Integer;
  full, ext: string;
  pic: TPicture;
  png: TPortableNetworkGraphic;
begin
  Result := '';
  if FFileName = '' then Exit;
  data := TImageData.Create;
  try
    APicture.SaveToStream(data);
    if data.Size = 0 then Exit;
    ext := '.png';
    if (data.Size >= Length(JpegMagic)) and
       CompareMem(data.Memory, @JpegMagic[1], Length(JpegMagic)) then ext := '.jpg'
    else if (data.Size < Length(PngMagic)) or
       not CompareMem(data.Memory, @PngMagic[1], Length(PngMagic)) then
    begin
      pic := TPicture.Create;
      png := TPortableNetworkGraphic.Create;
      try
        APicture.AssignTo(pic);
        if pic.Graphic = nil then Exit;
        png.Assign(pic.Graphic);
        data.Clear;
        png.SaveToStream(data);
      finally
        png.Free;
        pic.Free;
      end;
    end;
    repeat
      Inc(FImage);
      Result := 'image-' + IntToStr(FImage) + ext;
      full := ExtractFilePath(FFileName) + Result;
      if SameFileName(full, FFileName) or FileIsSymlink(full) or DirectoryExists(full) then Continue;
      if not FileExists(full) then
      begin
        slot := FNewImages.Add(full);
        data.WriteNew(full);
        FNewImages.Objects[slot] := data;
        data := nil;  // owned by this save until the walk finishes
        Exit;
      end;
      h := FileOpen(full, fmOpenRead or fmShareDenyWrite);
      if h = THandle(-1) then Continue;
      try
        if data.Matches(h) then Exit;
      finally
        FileClose(h);
      end;
    until False;
  finally
    data.Free;
  end;
end;

procedure TMarkdownWriter.Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo);
var
  name: string;
begin
  FormatRun(AChar);
  name := ImageFile(APicture);
  if name = '' then FLine := FLine + '\[image\]'
  else FLine := FLine + '![image](' + name + ')';
end;

procedure TMarkdownFormat.Save(ASource: TTyRichContent; AStream: TStream;
  AContext: TTyRichFormatContext);
var
  writer: TMarkdownWriter;
  i: Integer;
begin
  writer := TMarkdownWriter.Create;
  try
    writer.FOutput := AStream;
    writer.FFileName := AContext.FileName;
    writer.FNewImages := TStringList.Create;
    writer.FNewImages.OwnsObjects := True;
    try
      ASource.Walk(writer);
      if AContext.Cancelled then Abort;
    except
      for i := 0 to writer.FNewImages.Count - 1 do
        if writer.FNewImages.Objects[i] <> nil then
          TImageData(writer.FNewImages.Objects[i]).Rollback(writer.FNewImages[i]);
      raise;
    end;
  finally
    writer.FNewImages.Free;
    writer.Free;
  end;
end;

end.
