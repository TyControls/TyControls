unit tyControls.Css.Lexer;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, tyControls.Css.Tokens;

type
  TTyCssLexer = class
  private
    FSource: string;
    FPos: Integer;
    FLine, FCol: Integer;
    FHasPeek: Boolean;
    FPeeked: TTyCssToken;
    function CurChar: Char;
    function PeekChar(AOffset: Integer): Char;
    procedure Advance;
    procedure SkipWhitespaceAndComments;
    { The identifier characters from here on. }
    function ReadIdent: string;
    function MakeToken(AKind: TTyCssTokenKind; const AText: string;
      ALine, ACol: Integer): TTyCssToken;
    function ReadToken: TTyCssToken;
  public
    constructor Create(const ASource: string);
    function Next: TTyCssToken;
    function Peek: TTyCssToken;
  end;

{ The length in bytes of the character at S[AIndex] when an identifier may hold it, else 0. S is
  UTF-8. Letters outside ASCII count (#673), by the ranges of CSS Syntax Level 3 without the
  Chinese and full-width punctuation: like the wide space, the no-break space and the curly
  quotes, a comma typed with a Chinese keyboard would be read as a part of the name beside it, and
  the rule would do nothing without a word about it. }
function TyCssIdentCharLen(const S: string; AIndex: Integer): Integer;

implementation

const
  CIdentStart = ['a'..'z', 'A'..'Z', '_', '-'];
  CIdentChars = CIdentStart + ['0'..'9'];

function TyCssIdentCharLen(const S: string; AIndex: Integer): Integer;
var
  c: Cardinal;
  i: Integer;
begin
  Result := 0;
  if (AIndex < 1) or (AIndex > Length(S)) then Exit;
  if S[AIndex] < #128 then
  begin
    if S[AIndex] in CIdentChars then Result := 1;
    Exit;
  end;
  c := Ord(S[AIndex]);
  if (c >= $C2) and (c <= $DF) then begin Result := 2; c := c and $1F; end
  else if (c >= $E0) and (c <= $EF) then begin Result := 3; c := c and $0F; end
  else if (c >= $F0) and (c <= $F4) then begin Result := 4; c := c and $07; end
  else Exit;   // not the first byte of a character
  if AIndex + Result - 1 > Length(S) then Exit(0);
  for i := AIndex + 1 to AIndex + Result - 1 do
  begin
    if (Ord(S[i]) and $C0) <> $80 then Exit(0);
    c := (c shl 6) or (Ord(S[i]) and $3F);
  end;
  case c of
    $B7, $C0..$D6, $D8..$F6, $F8..$37D, $37F..$1FFF, $200C, $200D, $203F, $2040, $2070..$218F,
    $2C00..$2FEF, $3005..$3007, $3021..$D7FF, $F900..$FDCF, $FDF0..$FE0F, $FE20..$FE2F,
    $FE70..$FEFE, $FF10..$FF19, $FF21..$FF3A, $FF41..$FF5A, $FF66..$FFDC, $10000..$10FFFF: ;
  else
    Result := 0;
  end;
end;

constructor TTyCssLexer.Create(const ASource: string);
begin
  inherited Create;
  FSource := ASource;
  FPos := 1;
  if Copy(ASource, 1, 3) = #$EF#$BB#$BF then FPos := 4;   // the byte order mark of a file
  FLine := 1;
  FCol := 1;
  FHasPeek := False;
end;

function TTyCssLexer.CurChar: Char;
begin
  if FPos <= Length(FSource) then
    Result := FSource[FPos]
  else
    Result := #0;
end;

function TTyCssLexer.PeekChar(AOffset: Integer): Char;
var
  p: Integer;
begin
  p := FPos + AOffset;
  if (p >= 1) and (p <= Length(FSource)) then
    Result := FSource[p]
  else
    Result := #0;
end;

procedure TTyCssLexer.Advance;
begin
  if FPos > Length(FSource) then
    Exit;
  if FSource[FPos] = #10 then
  begin
    Inc(FLine);
    FCol := 1;
  end
  else if FSource[FPos] = #13 then
  begin
    // treat CR as line break unless followed by LF (LF handles it)
    if PeekChar(1) <> #10 then
    begin
      Inc(FLine);
      FCol := 1;
    end
    else
      Inc(FCol);
  end
  else
    Inc(FCol);
  Inc(FPos);
end;

procedure TTyCssLexer.SkipWhitespaceAndComments;
begin
  while FPos <= Length(FSource) do
  begin
    if CurChar in [' ', #9, #10, #13] then
      Advance
    else if (CurChar = '/') and (PeekChar(1) = '*') then
    begin
      Advance; // '/'
      Advance; // '*'
      while FPos <= Length(FSource) do
      begin
        if (CurChar = '*') and (PeekChar(1) = '/') then
        begin
          Advance; // '*'
          Advance; // '/'
          Break;
        end
        else
          Advance;
      end;
    end
    else
      Break;
  end;
end;

function TTyCssLexer.ReadIdent: string;
var
  start, n: Integer;
begin
  start := FPos;
  repeat
    n := TyCssIdentCharLen(FSource, FPos);
    Inc(FPos, n);
    Inc(FCol, n);
  until n = 0;
  Result := Copy(FSource, start, FPos - start);
end;

function TTyCssLexer.MakeToken(AKind: TTyCssTokenKind; const AText: string;
  ALine, ACol: Integer): TTyCssToken;
begin
  Result.Kind := AKind;
  Result.Text := AText;
  Result.Line := ALine;
  Result.Col := ACol;
end;

function TTyCssLexer.ReadToken: TTyCssToken;
var
  startLine, startCol: Integer;
  s: string;
  quote: Char;
begin
  SkipWhitespaceAndComments;
  startLine := FLine;
  startCol := FCol;

  if FPos > Length(FSource) then
    Exit(MakeToken(ctkEOF, '', startLine, startCol));

  // Hash color
  if CurChar = '#' then
  begin
    Advance;
    s := '';
    while CurChar in ['0'..'9', 'a'..'f', 'A'..'F'] do
    begin
      s := s + CurChar;
      Advance;
    end;
    Exit(MakeToken(ctkHash, s, startLine, startCol));
  end;

  // Number (no sign, optional fraction)
  if (CurChar in ['0'..'9']) or
     ((CurChar = '.') and (PeekChar(1) in ['0'..'9'])) then
  begin
    s := '';
    while CurChar in ['0'..'9'] do
    begin
      s := s + CurChar;
      Advance;
    end;
    if (CurChar = '.') and (PeekChar(1) in ['0'..'9']) then
    begin
      s := s + CurChar;
      Advance;
      while CurChar in ['0'..'9'] do
      begin
        s := s + CurChar;
        Advance;
      end;
    end;
    Exit(MakeToken(ctkNumber, s, startLine, startCol));
  end;

  // Identifier or function (ident followed immediately by '(')
  if (CurChar in CIdentStart) or ((CurChar >= #128) and (TyCssIdentCharLen(FSource, FPos) > 0)) then
  begin
    s := ReadIdent;
    if CurChar = '(' then
    begin
      Advance; // consume '('
      Exit(MakeToken(ctkFunction, s, startLine, startCol));
    end;
    Exit(MakeToken(ctkIdent, s, startLine, startCol));
  end;

  // String
  if (CurChar = '"') or (CurChar = '''') then
  begin
    quote := CurChar;
    Advance;
    s := '';
    while (FPos <= Length(FSource)) and (CurChar <> quote) do
    begin
      s := s + CurChar;
      Advance;
    end;
    if CurChar = quote then
      Advance;
    Exit(MakeToken(ctkString, s, startLine, startCol));
  end;

  // At-keyword: '@' followed by an ident run (e.g. '@import', '@mode'). The leading
  // '@' is consumed and the stored Text is the name WITHOUT it (parser LowerCases at
  // compare). '@' alone (no ident run) yields an empty-Text ctkAtKeyword -> parser errors.
  if CurChar = '@' then
  begin
    Advance; // consume '@'
    s := ReadIdent;
    Exit(MakeToken(ctkAtKeyword, s, startLine, startCol));
  end;

  // Single-char punctuation
  case CurChar of
    '%': begin Advance; Exit(MakeToken(ctkPercent, '%', startLine, startCol)); end;
    ':': begin Advance; Exit(MakeToken(ctkColon, ':', startLine, startCol)); end;
    ';': begin Advance; Exit(MakeToken(ctkSemicolon, ';', startLine, startCol)); end;
    '{': begin Advance; Exit(MakeToken(ctkLBrace, '{', startLine, startCol)); end;
    '}': begin Advance; Exit(MakeToken(ctkRBrace, '}', startLine, startCol)); end;
    '.': begin Advance; Exit(MakeToken(ctkDot, '.', startLine, startCol)); end;
    ',': begin Advance; Exit(MakeToken(ctkComma, ',', startLine, startCol)); end;
    '(': begin Advance; Exit(MakeToken(ctkLParen, '(', startLine, startCol)); end;
    ')': begin Advance; Exit(MakeToken(ctkRParen, ')', startLine, startCol)); end;
  end;

  // Anything else: delimiter
  s := CurChar;
  Advance;
  Result := MakeToken(ctkDelim, s, startLine, startCol);
end;

function TTyCssLexer.Next: TTyCssToken;
begin
  if FHasPeek then
  begin
    FHasPeek := False;
    Result := FPeeked;
  end
  else
    Result := ReadToken;
end;

function TTyCssLexer.Peek: TTyCssToken;
begin
  if not FHasPeek then
  begin
    FPeeked := ReadToken;
    FHasPeek := True;
  end;
  Result := FPeeked;
end;

end.
