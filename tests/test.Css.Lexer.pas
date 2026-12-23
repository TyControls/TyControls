unit test.Css.Lexer;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyControls.Css.Tokens, tyControls.Css.Lexer;

type
  TTestCssLexer = class(TTestCase)
  published
    procedure TestIdent;
    procedure TestHashColor;
    procedure TestNumberAndPx;
    procedure TestPercent;
    procedure TestPunctuation;
    procedure TestParens;
    procedure TestFunctionToken;
    procedure TestString;
    procedure TestComment;
    procedure TestPeekDoesNotConsume;
    procedure TestLineColTracking;
    procedure TestAtKeyword;
    procedure TestAnIdentifierMayHoldAnyLetter;
    procedure TestSpacesAndPunctuationOutsideAsciiAreNotLetters;
    procedure TestAByteOrderMarkIsSkipped;
  end;

implementation

procedure TTestCssLexer.TestIdent;
var
  lex: TTyCssLexer;
  t: TTyCssToken;
begin
  lex := TTyCssLexer.Create('TyButton');
  try
    t := lex.Next;
    AssertTrue('ident kind', t.Kind = ctkIdent);
    AssertEquals('ident text', 'TyButton', t.Text);
    AssertTrue('then eof', lex.Next.Kind = ctkEOF);
  finally
    lex.Free;
  end;
end;

procedure TTestCssLexer.TestHashColor;
var
  lex: TTyCssLexer;
  t: TTyCssToken;
begin
  lex := TTyCssLexer.Create('#3B82F6');
  try
    t := lex.Next;
    AssertTrue('hash kind', t.Kind = ctkHash);
    AssertEquals('hash text excludes #', '3B82F6', t.Text);
  finally
    lex.Free;
  end;
end;

procedure TTestCssLexer.TestNumberAndPx;
var
  lex: TTyCssLexer;
  n, u: TTyCssToken;
begin
  lex := TTyCssLexer.Create('12px');
  try
    n := lex.Next;
    AssertTrue('number kind', n.Kind = ctkNumber);
    AssertEquals('number text', '12', n.Text);
    u := lex.Next;
    AssertTrue('px is ident', u.Kind = ctkIdent);
    AssertEquals('px text', 'px', u.Text);
  finally
    lex.Free;
  end;
end;

procedure TTestCssLexer.TestPercent;
var
  lex: TTyCssLexer;
  n, p: TTyCssToken;
begin
  lex := TTyCssLexer.Create('8%');
  try
    n := lex.Next;
    AssertTrue('number kind', n.Kind = ctkNumber);
    AssertEquals('number text', '8', n.Text);
    p := lex.Next;
    AssertTrue('percent kind', p.Kind = ctkPercent);
  finally
    lex.Free;
  end;
end;

procedure TTestCssLexer.TestPunctuation;
var
  lex: TTyCssLexer;
begin
  lex := TTyCssLexer.Create('.:;{},');
  try
    AssertTrue('dot', lex.Next.Kind = ctkDot);
    AssertTrue('colon', lex.Next.Kind = ctkColon);
    AssertTrue('semicolon', lex.Next.Kind = ctkSemicolon);
    AssertTrue('lbrace', lex.Next.Kind = ctkLBrace);
    AssertTrue('rbrace', lex.Next.Kind = ctkRBrace);
    AssertTrue('comma', lex.Next.Kind = ctkComma);
    AssertTrue('eof', lex.Next.Kind = ctkEOF);
  finally
    lex.Free;
  end;
end;

procedure TTestCssLexer.TestParens;
var
  lex: TTyCssLexer;
begin
  lex := TTyCssLexer.Create('()');
  try
    AssertTrue('lparen', lex.Next.Kind = ctkLParen);
    AssertTrue('rparen', lex.Next.Kind = ctkRParen);
  finally
    lex.Free;
  end;
end;

procedure TTestCssLexer.TestFunctionToken;
var
  lex: TTyCssLexer;
  f: TTyCssToken;
begin
  lex := TTyCssLexer.Create('lighten(');
  try
    f := lex.Next;
    AssertTrue('function kind', f.Kind = ctkFunction);
    AssertEquals('function name no paren', 'lighten', f.Text);
  finally
    lex.Free;
  end;
end;

procedure TTestCssLexer.TestString;
var
  lex: TTyCssLexer;
  s: TTyCssToken;
begin
  lex := TTyCssLexer.Create('"Segoe UI"');
  try
    s := lex.Next;
    AssertTrue('string kind', s.Kind = ctkString);
    AssertEquals('string text no quotes', 'Segoe UI', s.Text);
  finally
    lex.Free;
  end;
end;

procedure TTestCssLexer.TestComment;
var
  lex: TTyCssLexer;
  t: TTyCssToken;
begin
  lex := TTyCssLexer.Create('/* skip me */ accent');
  try
    t := lex.Next;
    AssertTrue('comment skipped', t.Kind = ctkIdent);
    AssertEquals('ident after comment', 'accent', t.Text);
  finally
    lex.Free;
  end;
end;

procedure TTestCssLexer.TestPeekDoesNotConsume;
var
  lex: TTyCssLexer;
begin
  lex := TTyCssLexer.Create('a b');
  try
    AssertEquals('peek a', 'a', lex.Peek.Text);
    AssertEquals('peek again a', 'a', lex.Peek.Text);
    AssertEquals('next a', 'a', lex.Next.Text);
    AssertEquals('next b', 'b', lex.Next.Text);
  finally
    lex.Free;
  end;
end;

procedure TTestCssLexer.TestLineColTracking;
var
  lex: TTyCssLexer;
  t1, t2: TTyCssToken;
begin
  lex := TTyCssLexer.Create('ab' + LineEnding + '  cd');
  try
    t1 := lex.Next;
    AssertEquals('t1 line', 1, t1.Line);
    AssertEquals('t1 col', 1, t1.Col);
    t2 := lex.Next;
    AssertEquals('t2 line', 2, t2.Line);
    AssertEquals('t2 col', 3, t2.Col);
  finally
    lex.Free;
  end;
end;

procedure TTestCssLexer.TestAtKeyword;
var
  lex: TTyCssLexer;
  t, s: TTyCssToken;
begin
  // '@import' lexes as ONE ctkAtKeyword whose Text drops the leading '@', followed by
  // the quoted path as a ctkString.
  lex := TTyCssLexer.Create('@import "base"');
  try
    t := lex.Next;
    AssertTrue('at-keyword kind', t.Kind = ctkAtKeyword);
    AssertEquals('at-keyword text without @', 'import', t.Text);
    s := lex.Next;
    AssertTrue('then string', s.Kind = ctkString);
    AssertEquals('string text', 'base', s.Text);
  finally
    lex.Free;
  end;
end;

{ Every byte of a character outside ASCII belongs to the identifier, as in CSS. }
procedure TTestCssLexer.TestAnIdentifierMayHoldAnyLetter;
const
  NAMES: array[0..8] of string = ('微软雅黑', 'MS明朝', '方正兰亭黑_GBK', '--主色', 'Überschrift',
    'ＭＳ', 'メイリオ', '佐々木', '굴림');
var
  lex: TTyCssLexer;
  t: TTyCssToken;
  i: Integer;
begin
  for i := 0 to High(NAMES) do
  begin
    lex := TTyCssLexer.Create(NAMES[i] + '; b');
    try
      t := lex.Next;
      AssertTrue(NAMES[i] + ': an identifier', t.Kind = ctkIdent);
      AssertEquals(NAMES[i], t.Text);
      t := lex.Next;
      AssertTrue(NAMES[i] + ': all of it', t.Kind = ctkSemicolon);
      AssertEquals(NAMES[i] + ': the column after it, in bytes', Length(NAMES[i]) + 1, t.Col);
    finally
      lex.Free;
    end;
  end;
end;

{ Typed with a Chinese keyboard or pasted from a page, and not to be seen in the editor. Taken for
  letters they would make another name of the word they stand at, and the rule would do nothing
  without a word about it. }
procedure TTestCssLexer.TestSpacesAndPunctuationOutsideAsciiAreNotLetters;
const
  { a wide space, a no-break space, curly quotes, half a character, a byte that starts none }
  ODD: array[0..19] of string = (#$E3#$80#$80, #$C2#$A0, #$E2#$80#$9C, #$E2#$80#$9D, #$E4#$B8, #$FF,
    '，', '。', '、', '：', '；', '（', '）', '｛', '｝', '《', '》', '【', '】', '＃');
var
  lex: TTyCssLexer;
  i: Integer;
begin
  for i := 0 to High(ODD) do
  begin
    lex := TTyCssLexer.Create(ODD[i] + 'color');
    try
      AssertTrue(Format('%d: before a word', [i]), lex.Next.Kind = ctkDelim);
    finally
      lex.Free;
    end;
    lex := TTyCssLexer.Create('color' + ODD[i]);
    try
      AssertEquals(Format('%d: after one', [i]), 'color', lex.Next.Text);
      AssertTrue(Format('%d: on its own', [i]), lex.Next.Kind = ctkDelim);
    finally
      lex.Free;
    end;
  end;
end;

procedure TTestCssLexer.TestAByteOrderMarkIsSkipped;
var
  lex: TTyCssLexer;
  t: TTyCssToken;
begin
  lex := TTyCssLexer.Create(#$EF#$BB#$BF + 'TyLabel');
  try
    t := lex.Next;
    AssertEquals('TyLabel', t.Text);
    AssertEquals('it takes no column', 1, t.Col);
  finally
    lex.Free;
  end;
end;

initialization
  RegisterTest(TTestCssLexer);
end.
