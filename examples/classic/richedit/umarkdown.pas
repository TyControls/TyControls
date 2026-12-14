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
  tyControls.RichEdit, urichmarkup;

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

{ A code span closes at the next backtick run of the same length. Once no run of
  length N follows a place, none follows a later place either: NoCloser remembers
  it, so a line of unmatched backticks is read once. }
function CodeEnd(const S: string; P, N: Integer; var NoCloser: TBits): Integer;
var
  len: Integer;
begin
  if (N < NoCloser.Size) and NoCloser[N] then Exit(0);
  repeat
    P := PosEx(#96, S, P);
    if P = 0 then
    begin
      if N < NoCloser.Size then NoCloser[N] := True;
      Exit(0);
    end;
    len := RunLength(S, P, #96);
    if len = N then Exit(P);
    Inc(P, len);
  until False;
end;

{ The inline reader resolves a paragraph as CommonMark does, in a teaching-size
  subset: brackets are matched in one pass beforehand, emphasis is resolved with a
  delimiter list at the end of the paragraph (or of a link's text), and a delimiter
  that never closes stays text. }
type
  TPieceKind = (pkText, pkCode, pkImage, pkDelim);
  TPiece = record
    Kind: TPieceKind;
    Text, Target, Link: string;
    Ch: Char;
    Count, Size: Integer;      // a delimiter: characters left, the run's length
    CanOpen, CanClose: Boolean;
    Prev, Next: Integer;       // the list of delimiters still open
  end;
  TMatch = record
    First, Last: Integer;      // the pieces between them get Style
    Style: TFontStyle;
  end;

  TInlineReader = class
  private
    S: string;
    Pieces: array of TPiece;
    Count, Top: Integer;
    Matches: array of TMatch;
    MatchCount: Integer;
    Bracket, Paren: array of Integer;
    Buf: string;
    BufLen: Integer;
    NoCloser: TBits;
    Context: TTyRichFormatContext;
    Base, Total: Int64;
    LastTick: Integer;
    procedure MatchBrackets;
    function Add(AKind: TPieceKind; const ALink: string): Integer;
    procedure Put(C: Char);
    procedure PutText(const T: string);
    procedure FlushText(const ALink: string);
    procedure Unlink(AIndex: Integer);
    procedure Scan(AFrom, ATo: Integer; const ALink: string);
    procedure Emphasis(ABottom: Integer);
    procedure Emit(B: TTyRichBuilder; const AFileName: string; ABold: Boolean);
  public
    destructor Destroy; override;
  end;

destructor TInlineReader.Destroy;
begin
  NoCloser.Free;
  inherited Destroy;
end;

{ Each [ and ( against its partner, skipping escaped characters, in one pass. }
procedure TInlineReader.MatchBrackets;
var
  brackets, parens: array of Integer;
  nb, np, i, n, e: Integer;
  codes: TBits;  // CodeEnd's memory of this pass (Scan's starts again from the line start)
begin
  SetLength(Bracket, Length(S) + 2);
  SetLength(Paren, Length(S) + 2);
  SetLength(brackets, Length(S) + 1);
  SetLength(parens, Length(S) + 1);
  nb := 0;
  np := 0;
  codes := TBits.Create(256);
  try
  i := 1;
  while i <= Length(S) do
  begin
    case S[i] of
      '\': Inc(i);
      #96:
        begin
          // a code span binds tighter than brackets: a ] in it closes nothing
          n := RunLength(S, i, #96);
          e := CodeEnd(S, i + n, n, codes);
          if e > 0 then i := e + n - 1 else Inc(i, n - 1);
        end;
      '[':
        begin
          brackets[nb] := i;
          Inc(nb);
        end;
      ']':
        if nb > 0 then
        begin
          Dec(nb);
          Bracket[brackets[nb]] := i;
        end;
      '(':
        begin
          parens[np] := i;
          Inc(np);
        end;
      ')':
        if np > 0 then
        begin
          Dec(np);
          Paren[parens[np]] := i;
        end;
    end;
    Inc(i);
  end;
  finally
    codes.Free;
  end;
end;

function TInlineReader.Add(AKind: TPieceKind; const ALink: string): Integer;
begin
  if Count = Length(Pieces) then SetLength(Pieces, Count * 2 + 16);
  Result := Count;
  Pieces[Result] := Default(TPiece);
  Pieces[Result].Kind := AKind;
  Pieces[Result].Link := ALink;
  Pieces[Result].Prev := -1;
  Pieces[Result].Next := -1;
  Inc(Count);
end;

procedure TInlineReader.Put(C: Char);
begin
  if BufLen = Length(Buf) then SetLength(Buf, BufLen * 2 + 64);
  Inc(BufLen);
  Buf[BufLen] := C;
end;

procedure TInlineReader.PutText(const T: string);
var
  c: Char;
begin
  for c in T do Put(c);
end;

procedure TInlineReader.FlushText(const ALink: string);
var
  k: Integer;
begin
  if BufLen = 0 then Exit;
  k := Add(pkText, ALink);  // (Add can move Pieces: index it after the call)
  Pieces[k].Text := Copy(Buf, 1, BufLen);
  BufLen := 0;
end;

procedure TInlineReader.Unlink(AIndex: Integer);
begin
  with Pieces[AIndex] do
  begin
    if Prev >= 0 then Pieces[Prev].Next := Next;
    if Next >= 0 then Pieces[Next].Prev := Prev;
    if Top = AIndex then Top := Prev;
    Prev := -1;
    Next := -1;
  end;
end;

{ What a link's parentheses hold: a destination (in <...> when it has spaces), then
  nothing or a title in quotes or parentheses, which is not kept. False: not a link. }
function Destination(const AInner: string; out ATarget: string): Boolean;
var
  s, rest: string;
  e: Integer;
begin
  Result := False;
  ATarget := '';
  s := Trim(AInner);
  if (s <> '') and (s[1] = '<') then
  begin
    e := 2;
    while (e <= Length(s)) and (s[e] <> '>') do
    begin
      if s[e] = '\' then Inc(e);
      Inc(e);
    end;
    if e > Length(s) then Exit;
    ATarget := Copy(s, 2, e - 2);
  end
  else
  begin
    e := 1;
    while (e <= Length(s)) and not (s[e] in [' ', #9, #10]) do Inc(e);
    ATarget := Copy(s, 1, e - 1);
    Dec(e);
  end;
  rest := Trim(Copy(s, e + 1, MaxInt));
  if (rest <> '') and not ((Length(rest) >= 2) and
     (((rest[1] = '"') and (rest[Length(rest)] = '"')) or
      ((rest[1] = '''') and (rest[Length(rest)] = '''')) or
      ((rest[1] = '(') and (rest[Length(rest)] = ')')))) then Exit;
  ATarget := Unescape(ATarget);
  Result := True;
end;

procedure TInlineReader.Scan(AFrom, ATo: Integer; const ALink: string);
const
  Space = [' ', #9, #10, #13];
var
  i, n, o, p, q, k: Integer;
  c, before, after: Char;
  image, left, right: Boolean;
  target, code: string;
begin
  i := AFrom;
  while i <= ATo do
  begin
    if i - LastTick >= 65536 then
    begin
      LastTick := i;
      if (Context <> nil) and not Context.Progress(Min(Base + i, Total - 1), Total) then Abort;
    end;
    c := S[i];
    if (c = '\') and (i < ATo) and (S[i + 1] in Punctuation) then
    begin
      Put(S[i + 1]);
      Inc(i, 2);
      Continue;
    end;
    if c = #96 then
    begin
      n := RunLength(S, i, #96);
      p := CodeEnd(S, i + n, n, NoCloser);
      if (p = 0) or (p + n - 1 > ATo) then
      begin
        for k := 1 to n do Put(#96);
        Inc(i, n);
        Continue;
      end;
      FlushText(ALink);
      code := Copy(S, i + n, p - i - n);
      if (Length(code) >= 2) and (code[1] = ' ') and (code[Length(code)] = ' ') and
         (Trim(code) <> '') then code := Copy(code, 2, Length(code) - 2);
      k := Add(pkCode, ALink);
      Pieces[k].Text := code;
      i := p + n;
      Continue;
    end;
    if (c = '[') or ((c = '!') and (i < ATo) and (S[i + 1] = '[')) then
    begin
      image := c = '!';
      o := i + Ord(image);
      p := Bracket[o];
      // a link's text holds no other link, but it can hold an image
      if (p > 0) and (p < ATo) and (S[p + 1] = '(') and (Paren[p + 1] > 0) and
         (Paren[p + 1] <= ATo) and (image or (ALink = '')) and
         Destination(Copy(S, p + 2, Paren[p + 1] - p - 2), target) then
      begin
        q := Paren[p + 1];
        if image then
        begin
          FlushText(ALink);
          k := Add(pkImage, ALink);
          Pieces[k].Target := target;
          Pieces[k].Text := Copy(S, i, q - i + 1);
        end
        else if (target <> '') and (target <> '#') and (Pos(#10, target) = 0) then
        begin
          FlushText(ALink);
          k := Count;
          Scan(o + 1, p - 1, target);
          FlushText(target);
          Emphasis(k - 1);
        end
        else PutText(Copy(S, i, q - i + 1));
        i := q + 1;
        Continue;
      end;
    end;
    if c in ['*', '_', '~'] then
    begin
      n := 1;
      while (i + n <= ATo) and (S[i + n] = c) do Inc(n);
      if i > 1 then before := S[i - 1] else before := ' ';
      if i + n <= Length(S) then after := S[i + n] else after := ' ';
      left := not (after in Space) and
        (not (after in Punctuation) or (before in Space) or (before in Punctuation));
      right := not (before in Space) and
        (not (before in Punctuation) or (after in Space) or (after in Punctuation));
      if c = '_' then
      begin
        // inside a word an underscore is a letter
        k := Ord(left and (not right or (before in Punctuation))) +
          2 * Ord(right and (not left or (after in Punctuation)));
        left := Odd(k);
        right := k >= 2;
      end;
      if ((c = '~') and (n <> 2)) or not (left or right) then
      begin
        for k := 1 to n do Put(c);
        Inc(i, n);
        Continue;
      end;
      FlushText(ALink);
      k := Add(pkDelim, ALink);
      Pieces[k].Ch := c;
      Pieces[k].Count := n;
      Pieces[k].Size := n;
      Pieces[k].CanOpen := left;
      Pieces[k].CanClose := right;
      Pieces[k].Prev := Top;
      if Top >= 0 then Pieces[Top].Next := k;
      Top := k;
      Inc(i, n);
      Continue;
    end;
    Put(c);
    Inc(i);
  end;
end;

{ Resolve the delimiters after piece ABottom (CommonMark's "process emphasis",
  with its lower bounds so that a failed search is not repeated). What is left
  open stays text. }
procedure TInlineReader.Emphasis(ABottom: Integer);
var
  bottoms: array[0..2, Boolean, 0..2] of Integer;
  c, j, use, nextC, kind, lower: Integer;
  found: Boolean;

  function KindOf(Ch: Char): Integer;
  begin
    case Ch of
      '*': Result := 0;
      '_': Result := 1;
    else
      Result := 2;
    end;
  end;

  function Fits(AOpen, AClose: Integer): Boolean;
  begin
    with Pieces[AOpen] do
      Result := CanOpen and (Ch = Pieces[AClose].Ch) and (Count > 0);
    if not Result then Exit;
    if Pieces[AClose].Ch = '~' then Exit(Pieces[AOpen].Count = 2);
    // the rule of three, for a run that can both open and close
    if (Pieces[AOpen].CanClose or Pieces[AClose].CanOpen) and
       ((Pieces[AOpen].Size + Pieces[AClose].Size) mod 3 = 0) and
       not ((Pieces[AOpen].Size mod 3 = 0) and (Pieces[AClose].Size mod 3 = 0)) then
      Result := False;
  end;

begin
  for kind := 0 to 2 do
    for found := False to True do
      for use := 0 to 2 do bottoms[kind, found, use] := ABottom;
  // the first delimiter above the bottom
  c := Top;
  while (c >= 0) and (Pieces[c].Prev > ABottom) do c := Pieces[c].Prev;
  if (c >= 0) and (c <= ABottom) then c := -1;
  while c >= 0 do
  begin
    nextC := Pieces[c].Next;
    if not Pieces[c].CanClose then
    begin
      c := nextC;
      Continue;
    end;
    kind := KindOf(Pieces[c].Ch);
    lower := Max(ABottom, bottoms[kind, Pieces[c].CanOpen, Pieces[c].Size mod 3]);
    j := Pieces[c].Prev;
    found := False;
    while (j >= 0) and (j > lower) do
    begin
      if Fits(j, c) then
      begin
        found := True;
        Break;
      end;
      j := Pieces[j].Prev;
    end;
    if not found then
    begin
      bottoms[kind, Pieces[c].CanOpen, Pieces[c].Size mod 3] := Max(lower, Pieces[c].Prev);
      if not Pieces[c].CanOpen then Unlink(c);
      c := nextC;
      Continue;
    end;
    if Pieces[c].Ch = '~' then use := 2
    else if (Pieces[j].Count >= 2) and (Pieces[c].Count >= 2) then use := 2
    else use := 1;
    if MatchCount = Length(Matches) then SetLength(Matches, MatchCount * 2 + 16);
    Matches[MatchCount].First := j;
    Matches[MatchCount].Last := c;
    if Pieces[c].Ch = '~' then Matches[MatchCount].Style := fsStrikeOut
    else if use = 2 then Matches[MatchCount].Style := fsBold
    else Matches[MatchCount].Style := fsItalic;
    Inc(MatchCount);
    // the delimiters in between can no longer match
    while Pieces[j].Next <> c do Unlink(Pieces[j].Next);
    Dec(Pieces[j].Count, use);
    Dec(Pieces[c].Count, use);
    if Pieces[j].Count = 0 then Unlink(j);
    if Pieces[c].Count = 0 then
    begin
      Unlink(c);
      c := nextC;
    end;
  end;
  // what stayed open is text
  while (Top >= 0) and (Top > ABottom) do Unlink(Top);
end;

procedure TInlineReader.Emit(B: TTyRichBuilder; const AFileName: string; ABold: Boolean);
var
  depth: array[TFontStyle] of array of Integer;
  active: array[TFontStyle] of Integer;
  st: TFontStyle;
  k: Integer;
  open: string;

  { The link the next output goes into: one builder link over the pieces of one link's
    text (text in its formats, code, a picture), opened at the first that shows. }
  procedure Into(const ALink: string);
  begin
    if ALink = open then Exit;
    if open <> '' then B.LinkEnd;
    if ALink <> '' then B.LinkStart(ALink);
    open := ALink;
  end;

  procedure Out(const T, ALink: string);
  begin
    if T = '' then Exit;
    Into(ALink);
    B.Text(T);
  end;

begin
  open := '';
  B.Bold(ABold);
  for st := Low(st) to High(st) do
  begin
    SetLength(depth[st], Count + 1);
    active[st] := 0;
  end;
  for k := 0 to MatchCount - 1 do
    with Matches[k] do
    begin
      Inc(depth[Style][First + 1]);
      Dec(depth[Style][Last]);
    end;
  for k := 0 to Count - 1 do
  begin
    for st := Low(st) to High(st) do Inc(active[st], depth[st][k]);
    with Pieces[k] do
      if (Kind = pkImage) or ((Kind = pkDelim) and (Count > 0)) or (Text <> '') then
        Into(Link);
    B.Bold(ABold or (active[fsBold] > 0)).Italic(active[fsItalic] > 0)
      .StrikeOut(active[fsStrikeOut] > 0);
    with Pieces[k] do
      case Kind of
        pkText: Out(Text, Link);
        pkDelim: if Count > 0 then Out(StringOfChar(Ch, Count), Link);
        pkCode:
          begin
            B.Font(CodeFont).Highlight(CodeShade);
            Out(Text, Link);
            B.Font('').Highlight(clNone);
          end;
        pkImage:
          // a picture inside a link's text is in the link (a badge)
          if not AddLocalImage(B, AFileName, Target) then Out(Text, Link);
      end;
  end;
  Into('');
end;

{ ABase, ATotal: where S starts in the file and the file's length, in characters,
  for the progress reported inside a long line. }
procedure ReadInline(B: TTyRichBuilder; const S, AFileName: string; ABold: Boolean;
  AContext: TTyRichFormatContext; ABase, ATotal: Int64);
var
  reader: TInlineReader;
begin
  reader := TInlineReader.Create;
  try
    reader.S := S;
    reader.Top := -1;
    reader.Context := AContext;
    reader.Base := ABase;
    reader.Total := Max(ATotal, ABase + 2);
    reader.NoCloser := TBits.Create(256);
    reader.MatchBrackets;
    reader.Scan(1, Length(S), '');
    reader.FlushText('');
    reader.Emphasis(-1);
    reader.Emit(B, AFileName, ABold);
  finally
    reader.Free;
  end;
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

function IsThematicBreak(const T: string): Boolean;
var
  c: Char;
  n: Integer;
begin
  n := 0;
  for c in T do
    if c = T[1] then Inc(n)
    else if not (c in [' ', #9]) then Exit(False);
  Result := n >= 3;
end;

{ T (without leading whitespace) starts a block: a heading, a quote, a list item,
  a fence or a thematic break. The result is where a backslash makes it text
  (0: not a block): before the marker, or before the dot of "12." and "a.". }
function BlockMarker(const T: string): Integer;
var
  n, p: Integer;
begin
  Result := 0;
  if T = '' then Exit;
  n := RunLength(T, 1, T[1]);
  case T[1] of
    '#': if (n <= High(HeadingSize)) and ((n = Length(T)) or (T[n + 1] in [' ', #9])) then Exit(1);
    '>': Exit(1);
    '~': if n >= 3 then Exit(1);
    #96: if (n >= 3) and (PosEx(#96, T, n + 1) = 0) then Exit(1);
  end;
  if (T[1] in ['-', '+', '*']) and (Length(T) > 1) and (T[2] in [' ', #9]) then Exit(1);
  if (T[1] in ['-', '*', '_']) and IsThematicBreak(T) then Exit(1);
  // the reader's ordered items: up to nine digits, or one letter (the example's
  // own extension), then the marker and a space
  p := 1;
  while (p <= Length(T)) and (T[p] in ['0'..'9']) do Inc(p);
  if (p = 1) and (T[1] in Letters) then
  begin
    if (Length(T) >= 3) and (T[2] = '.') and (T[3] in [' ', #9]) then Result := 2;
  end
  else if (p > 1) and (p <= 10) and (p < Length(T)) and (T[p] in ['.', ')']) and
     (T[p + 1] in [' ', #9]) then Result := p;
end;

{ T interrupts a paragraph that is not a list item's: a block starts, but of the
  ordered items only "1." and "1)" (CommonMark's rule; prose wrapped before "2004."
  or "I." stays prose). }
function Interrupts(const T: string): Boolean;
var
  at: Integer;
begin
  at := BlockMarker(T);
  if at = 0 then Exit(False);
  if T[1] in ['0'..'9'] then Exit(Copy(T, 1, at - 1) = '1');
  Result := not ((at = 2) and (T[1] in Letters));
end;

{ A setext underline: only "=" (a heading of level 1) or only "-" (level 2). }
function SetextLevel(const T: string): Integer;
var
  s: string;
begin
  Result := 0;
  s := TrimRight(T);
  if (s = '') or not (s[1] in ['=', '-']) or (RunLength(s, 1, s[1]) <> Length(s)) then Exit;
  if s[1] = '=' then Result := 1 else Result := 2;
end;

procedure TMarkdownFormat.Load(AStream: TStream; ABuilder: TTyRichBuilder;
  AContext: TTyRichFormatContext);
var
  lines, cells, others: TStringList;
  i, n, heading, level: Integer;
  indents: array[0..CTyMaxListLevel] of Integer;
  offsets: array of Int64;   // where each line starts, in characters
  total, base: Int64;
  first, quote, item: Boolean;
  s, next, joined: string;

  procedure Advance;
  begin
    Inc(i);
    if (i mod 128 = 0) and not AContext.Progress(offsets[i], total) then Abort;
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

  { T, the text of line AAt - 1, and the line AAt make a table's head. }
  function TableStarts(const T: string; AAt: Integer): Boolean;
  begin
    Result := (AAt < lines.Count) and (Pos('|', T) > 0) and
      SplitRow(Trim(lines[AAt]), cells) and IsDivider(cells) and
      SplitRow(Trim(T), others) and (others.Count = cells.Count);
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
        if col < cells.Count then
          ReadInline(ABuilder, cells[col], AContext.FileName, header, AContext,
            offsets[i - 1], total);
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
  others := TStringList.Create;
  try
    lines.Text := AContext.ReadAllText(AStream);
    SetLength(offsets, lines.Count + 1);
    total := 0;
    for i := 0 to lines.Count - 1 do
    begin
      offsets[i] := total;
      Inc(total, Length(lines[i]) + 1);
    end;
    offsets[lines.Count] := total;
    if not AContext.Progress(0, total) then Abort;
    first := True;
    level := 0;
    indents[0] := 0;
    i := 0;
    while i < lines.Count do
    begin
      s := TrimLeft(lines[i]);
      base := offsets[i];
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
      item := ReadList;
      if not item then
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
      if heading <> 0 then
        // a heading is one line; the writer continues it only after a hard break
        while (i < lines.Count) and (Trim(lines[i]) <> '') and HardBreak(s) do
        begin
          s := s + #10 + TrimLeft(lines[i]);
          Advance;
        end
      else
        // the following lines continue the paragraph (a list item's, a quote's,
        // lazily too) until a blank line or a line that starts a block
        while i < lines.Count do
        begin
          next := TrimLeft(lines[i]);
          if quote and (next <> '') and (next[1] = '>') then next := TrimLeft(Copy(next, 2, MaxInt));
          // an underline under a paragraph makes it a heading (setext)
          if not item and not quote and (SetextLevel(next) > 0) then
          begin
            heading := SetextLevel(next);
            ABuilder.Font('', HeadingSize[heading]).Spacing(12, 6);
            Advance;
            Break;
          end;
          // a sibling item ends a list item's paragraph; elsewhere only "1." starts a list
          if (next = '') or TableStarts(next, i + 1) or
             (item and (BlockMarker(next) > 0)) or (not item and Interrupts(next)) then Break;
          joined := s;
          if HardBreak(joined) then s := joined + #10 + next
          else s := TrimRight(s) + ' ' + next;
          Advance;
        end;
      ReadInline(ABuilder, TrimRight(s), AContext.FileName, heading <> 0, AContext, base, total);
    end;
    if not AContext.Progress(total, total) then Abort;
  finally
    others.Free;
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
    { The styles a link's part was opened under (their marks are outside it), and
      whether its end waits for a next link to the same address to continue it. }
    FLinkStyles: TFontStyles;
    FLinkPending: Boolean;
    { The code span written last: where it starts in FLine, where it ends (-1: not
      the last thing written) and its text. }
    FCodeStart, FCodeEnd: Integer;
    FCodeText: string;
    { Where the lines after the paragraph's line breaks start in FLine. }
    FLineStarts: array of Integer;
    FLineStartCount: Integer;
    { The pair of marks closed last: where its opening and closing delimiters are. }
    FPairOpen, FPairClose, FPairLen: Integer;
    procedure WriteLine(const S: string; ASeparate: Boolean);
    procedure Shift(APos, ALength: Integer);
    procedure Protect(AStart: Integer);
    procedure SettleLink;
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
  FCodeEnd := -1;
  FLineStartCount := 0;
  FPairLen := 0;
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
  k: Integer;
begin
  SettleLink;
  FinishLinkPart;
  SetMarks([]);
  FCodeEnd := -1;
  if FTable then Exit;
  if FCode then
  begin
    fence := Ticks(FLine, 3);
    FLine := fence + #10 + FLine + #10 + fence;
  end
  else
  begin
    // Literal text must not turn into a block marker, at the start of the paragraph
    // or of a line after a line break (the last first, so the places stay valid).
    for k := FLineStartCount - 1 downto 0 do Protect(FLineStarts[k]);
    if FPrefix = '' then Protect(1);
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
  pos, k: Integer;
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
    // Stars right after the stars that close the pair before would make one run that
    // closes nothing (**a\***c*): that pair becomes underscores (__a\*__*c*) where an
    // underscore can open it.
    if (delimiter[1] = '*') and (FPairLen > 0) and (pos = FPairClose + FPairLen) and
       (FLine[FPairClose] = '*') and ((FPairOpen = 1) or
        ((FLine[FPairOpen - 1] in [' ', #9, #10] + Punctuation) and
         not (FLine[FPairOpen - 1] in ['*', '_', '\']))) then
      for k := 0 to FPairLen - 1 do
      begin
        FLine[FPairOpen + k] := '_';
        FLine[FPairClose + k] := '_';
      end;
    Insert(delimiter, FLine, pos);
    Shift(pos, Length(delimiter));
    FLine := FLine + delimiter;
    FPairOpen := pos;
    FPairLen := Length(delimiter);
    FPairClose := Length(FLine) - FPairLen + 1;
    FMarkStart[closing] := 0;
  until False;
  for style in AStyles do
    if FMarkStart[style] = 0 then FMarkStart[style] := Length(FLine) + 1;
end;

{ A mark inserted at APos moves the places recorded after it. }
procedure TMarkdownWriter.Shift(APos, ALength: Integer);
var
  k: Integer;
begin
  for k := 0 to FLineStartCount - 1 do
    if FLineStarts[k] > APos then Inc(FLineStarts[k], ALength);
  if FPairOpen >= APos then Inc(FPairOpen, ALength);
  if FPairClose >= APos then Inc(FPairClose, ALength);
end;

{ Escape the block marker the line at AStart begins with, after its spaces. }
procedure TMarkdownWriter.Protect(AStart: Integer);
var
  o, e, at: Integer;
  line: string;
  cells: TStringList;
begin
  o := AStart;
  while (o <= Length(FLine)) and (FLine[o] in [' ', #9]) do Inc(o);
  if o > Length(FLine) then Exit;
  e := PosEx(#10, FLine, o);
  if e = 0 then e := Length(FLine) + 1;
  line := Copy(FLine, o, e - o);
  at := BlockMarker(line);
  if (at = 0) and (FLine[o] = '#') then at := 1;
  // after a line break: an underline would make the line above a heading
  if (at = 0) and (AStart > 1) and (SetextLevel(line) > 0) then at := 1;
  if (at = 0) and (AStart > 1) and (Pos('|', line) > 0) then
  begin
    // ... and a divider row would make the line above a table's head
    cells := TStringList.Create;
    try
      if SplitRow(Trim(line), cells) and IsDivider(cells) then at := 1;
    finally
      cells.Free;
    end;
  end;
  if at > 0 then Insert('\', FLine, o + at - 1);
end;

{ A link ended: unless a link to the same address follows at once (the reader
  makes one per run of its text), write its end. }
procedure TMarkdownWriter.SettleLink;
begin
  if not FLinkPending then Exit;
  FLinkPending := False;
  FinishLinkPart;
  FLinkEnd := '';
end;

procedure TMarkdownWriter.FormatRun(const AChar: TTyRichCharInfo);
var
  styles: TFontStyles;
begin
  SettleLink;
  styles := [];
  if AChar.Bold and not FBold then Include(styles, fsBold);
  if AChar.Italic then Include(styles, fsItalic);
  if AChar.StrikeOut then Include(styles, fsStrikeOut);
  if FLinkOpen then
  begin
    // more styles open inside the link and close before its end
    if FLinkStyles <= styles then
    begin
      SetMarks(styles);
      Exit;
    end;
    // a style the link was opened under ends inside it: continue in another part
    FinishLinkPart;
  end;
  SetMarks(styles);
  // Open on the first actual run of each paragraph, using its own format.
  if FLinkEnd <> '' then
  begin
    FLine := FLine + '[';
    FLinkOpen := True;
    FLinkStyles := styles;
  end;
end;

procedure TMarkdownWriter.Text(const S: string; const AChar: TTyRichCharInfo);
var
  tick, code: string;
  merge: Boolean;
  style: TFontStyle;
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
    // Code right after code, nothing between and no mark starting here: one span
    // (two spans side by side would read back as one with backticks in it).
    merge := FCodeEnd = Length(FLine);
    for style := Low(style) to High(style) do
      if FMarkStart[style] = Length(FLine) + 1 then merge := False;
    if merge then
    begin
      SetLength(FLine, FCodeStart - 1);
      FCodeText := FCodeText + S;
    end
    else FCodeText := S;
    FCodeStart := Length(FLine) + 1;
    tick := Ticks(FCodeText, 1);
    code := FCodeText;
    if (code[1] = #96) or (code[Length(code)] = #96) or
       ((code[1] = ' ') and (code[Length(code)] = ' ') and (Trim(code) <> '')) then
      code := ' ' + code + ' ';
    FLine := FLine + tick + code + tick;
    FCodeEnd := Length(FLine);
  end
  else FLine := FLine + Escaped(S, ['\', '*', '_', '~', '[', ']', #96]);
end;

procedure TMarkdownWriter.LineBreak;
begin
  SettleLink;
  if FTable then FLine := FLine + ' '
  else if FCode then FLine := FLine + #10
  else
  begin
    FLine := FLine + '  '#10;
    if FPrefix = '> ' then FLine := FLine + FPrefix
    else if FList then FLine := FLine + StringOfChar(' ', Length(FPrefix));
    if FLineStartCount = Length(FLineStarts) then
      SetLength(FLineStarts, FLineStartCount * 2 + 4);
    FLineStarts[FLineStartCount] := Length(FLine) + 1;
    Inc(FLineStartCount);
  end;
end;

procedure TMarkdownWriter.BeginLink(const AURL: string);
var
  linkEnd: string;
begin
  // a destination with spaces is written in <...> (else the space would end it)
  if (Pos(' ', AURL) > 0) or (Pos(#9, AURL) > 0) then
    linkEnd := '](<' + Escaped(AURL, ['\', '<', '>']) + '>)'
  else
    linkEnd := '](' + Escaped(AURL, ['\', '(', ')']) + ')';
  if FLinkPending and (linkEnd = FLinkEnd) then
  begin
    FLinkPending := False;  // the same link goes on
    Exit;
  end;
  SettleLink;
  if EndsStr('!', FLine) then
  begin
    Insert('\', FLine, Length(FLine));  // not an image
    Shift(Length(FLine) - 1, 1);
  end;
  FLinkEnd := linkEnd;
end;

{ A field can span paragraphs. Write one complete link per nonempty part. }
procedure TMarkdownWriter.FinishLinkPart;
begin
  if FLinkOpen then
  begin
    SetMarks(FLinkStyles);  // close the marks opened inside
    FLine := FLine + FLinkEnd;
  end;
  FLinkOpen := False;
end;

procedure TMarkdownWriter.EndLink;
begin
  if FLinkOpen then FLinkPending := True
  else FLinkEnd := '';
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
  FCodeEnd := -1;
  FPairLen := 0;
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
{$IFNDEF MSWINDOWS}
const
  { FPC 3.2's BaseUnix declares O_NOFOLLOW for Linux, Solaris, FreeBSD and DragonFly only.
    macOS has it as 0x0100 (<sys/fcntl.h>). Elsewhere the link is followed, and the identity
    check below still tells a file that is not ours. }
  {$IF DECLARED(O_NOFOLLOW)}
  cNoFollow = O_NOFOLLOW;
  {$ELSEIF DEFINED(DARWIN)}
  cNoFollow = $0100;
  {$ELSE}
  cNoFollow = 0;
  {$ENDIF}
{$ENDIF}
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
  h := fpOpen(AName, O_RDONLY or cNoFollow or O_NONBLOCK);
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
