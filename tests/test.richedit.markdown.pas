unit test.richedit.markdown;

{ The example is linked only here. Exercise the registered format, including
  the actual files beside a document, and compare the two UTF-8 exports. }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Graphics, fpcunit, testregistry, tyControls.RichEdit;

type
  TTyRichMarkdownTest = class(TTestCase)
  private
    FRich: TTyRichEdit;
    FDir: string;
    FInLine: Boolean;
    procedure CancelAfterPicture(Sender: TObject; ADone, ATotal: Int64; var ACancel: Boolean);
    procedure FailAfterPictures(Sender: TObject; ADone, ATotal: Int64; var ACancel: Boolean);
    procedure CancelInLine(Sender: TObject; ADone, ATotal: Int64; var ACancel: Boolean);
    procedure LoadText(const S: string);
    function ExportText: string;
    function Paragraphs: string;
    procedure CheckStyles(const AWhat: string; AFrom, ATo: Integer; AStyles: TFontStyles);
    procedure CheckLinkWithStyles;
    function RoundTrip(const S: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestMarkdownFileRoundTrip;
    procedure TestMixedEmphasisAndLiteralDelimiters;
    procedure TestEmphasisEndingAtDifferentPlaces;
    procedure TestInnerEmphasisContinuesAfterOuter;
    procedure TestEscapedStarBeforeEmphasis;
    procedure TestStrikeAndEmphasisOpeningTogether;
    procedure TestLinkAcrossParagraphs;
    procedure TestFencesAndListLevels;
    procedure TestTablePipesCodeAndShortRows;
    procedure TestMergedCellsLeaveTheirCoveredPlacesEmpty;
    procedure TestUnresolvedPicturesRemainText;
    procedure TestOnlyLocalPicturesAreRead;
    procedure TestCancelledSaveRemovesNewPicture;
    procedure TestFailedSaveKeepsExistingReusedAndChangedPictures;
    procedure TestWrappedLinesAreOneParagraph;
    procedure TestInlineMarkupInLinkText;
    procedure TestUnclosedDelimitersStayText;
    procedure TestEmphasisStylesPerCharacter;
    procedure TestLongBracketLinesAreLinear;
    procedure TestCancelInsideALongLine;
    procedure TestAdjacentCodeRunsStayOneSpan;
    procedure TestIndentedMarkerStaysText;
    procedure TestTightItemEndingInSpaces;
    procedure TestOnlyOneStartsAListInsideAParagraph;
    procedure TestSetextHeadings;
    procedure TestLinkDestinationsAndCodeInBrackets;
    procedure TestLineBreakBeforeADividerStaysText;
  end;

implementation

uses
  StrUtils, DateUtils, tyControls.RichEdit.Builder, tyControls.RichEdit.Formats,
  tyControls.RichEdit.Visitor, urichmarkup, umarkdown;

type
  TCheckContent = class(TTyRichVisitor)
    Pictures, Breaks, Cells, Lists, Links, LinkedPictures: Integer;
    HasHeader, HasBoth, HasCode, HasStrike, InLink: Boolean;
    URL, Paras, Linked, Code, Styles: string;
    procedure EndLink; override;
    procedure BeginParagraph(const APara: TTyRichParaInfo); override;
    procedure Text(const S: string; const AChar: TTyRichCharInfo); override;
    procedure Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo); override;
    procedure LineBreak; override;
    procedure BeginCell(const ACell: TTyRichCellInfo); override;
    procedure BeginLink(const AURL: string); override;
  end;

procedure TCheckContent.BeginParagraph(const APara: TTyRichParaInfo);
begin
  if APara.ListMarker <> '' then Inc(Lists);
  if Paras <> '' then Paras := Paras + '|';
  Paras := Paras + '<';
end;

procedure TCheckContent.EndLink;
begin
  InLink := False;
end;

procedure TCheckContent.Text(const S: string; const AChar: TTyRichCharInfo);
begin
  Paras := Paras + S;
  if InLink then Linked := Linked + S;
  // one letter per (ASCII) character: - plain, b bold, i italic, B both
  Styles := Styles + StringOfChar(
    '-biB'[1 + Ord(AChar.Bold) + 2 * Ord(AChar.Italic)], Length(S));
  if SameText(AChar.FontName, CodeFont) then Code := Code + S;
  if S = 'Name' then HasHeader := AChar.Bold;
  if S = 'both' then HasBoth := AChar.Bold and AChar.Italic;
  if S = 'x*y' then HasCode := (AChar.Highlight <> clDefault) and not AChar.Italic;
  if S = 'gone' then HasStrike := AChar.StrikeOut;
end;

procedure TCheckContent.Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo);
begin
  Inc(Pictures);
  if InLink then Inc(LinkedPictures);
end;

procedure TCheckContent.LineBreak;
begin
  Inc(Breaks);
  Paras := Paras + '/';
end;

procedure TCheckContent.BeginCell(const ACell: TTyRichCellInfo);
begin
  Inc(Cells);
end;

procedure TCheckContent.BeginLink(const AURL: string);
begin
  Inc(Links);
  URL := AURL;
  InLink := True;
end;

function FileBytes(const AName: string): string;
var
  f: TFileStream;
begin
  f := TFileStream.Create(AName, fmOpenRead or fmShareDenyNone);
  try
    Result := '';
    SetLength(Result, f.Size);
    if Result <> '' then f.ReadBuffer(Result[1], Length(Result));
  finally
    f.Free;
  end;
end;

procedure PutFile(const AName, S: string);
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

procedure TTyRichMarkdownTest.SetUp;
var
  id: TGuid;
  dir: string;
begin
  FRich := TTyRichEdit.Create(nil);
  CreateGUID(id);
  dir := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'ty-rich251-markdown-' +
    GUIDToString(id) + PathDelim;
  AssertTrue(CreateDir(dir));
  FDir := dir;
  TyRegisterRichFormat(TMarkdownFormat);
end;

procedure TTyRichMarkdownTest.TearDown;
var
  entry: TSearchRec;
begin
  TyUnregisterRichFormat(TMarkdownFormat);
  FRich.Free;
  if FDir = '' then Exit;
  if FindFirst(FDir + '*', faAnyFile, entry) = 0 then
  try
    repeat
      if entry.Attr and faDirectory = 0 then DeleteFile(FDir + entry.Name);
    until FindNext(entry) <> 0;
  finally
    FindClose(entry);
  end;
  RemoveDir(FDir);
end;

procedure TTyRichMarkdownTest.LoadText(const S: string);
var
  st: TStringStream;
begin
  st := TStringStream.Create(S);
  try
    FRich.LoadFromStream(st, 'markdown');
  finally
    st.Free;
  end;
end;

function TTyRichMarkdownTest.ExportText: string;
var
  st: TStringStream;
begin
  st := TStringStream.Create('');
  try
    FRich.SaveToStream(st, 'markdown');
    Result := st.DataString;
  finally
    st.Free;
  end;
end;

function TTyRichMarkdownTest.RoundTrip(const S: string): string;
begin
  LoadText(S);
  Result := ExportText;
  LoadText(Result);
  AssertEquals('the second export', Result, ExportText);
end;

{ The paragraphs as '<' + text, joined by '|'; a line break is '/'. }
function TTyRichMarkdownTest.Paragraphs: string;
var
  probe: TCheckContent;
begin
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    Result := probe.Paras;
  finally
    probe.Free;
  end;
end;

procedure TTyRichMarkdownTest.CheckStyles(const AWhat: string; AFrom, ATo: Integer;
  AStyles: TFontStyles);
var
  i: Integer;
begin
  for i := AFrom to ATo do
  begin
    FRich.SelStart := i;
    FRich.SelLength := 1;
    AssertTrue(Format('%s: the style of character %d', [AWhat, i]),
      FRich.SelAttributes.Style * [fsBold, fsItalic, fsStrikeOut] = AStyles);
  end;
end;

procedure MakePng(const AName: string);
var
  png: TPortableNetworkGraphic;
begin
  png := TPortableNetworkGraphic.Create;
  try
    png.SetSize(8, 6);
    png.Canvas.Brush.Color := clRed;
    png.Canvas.FillRect(0, 0, 8, 6);
    png.SaveToFile(AName);
  finally
    png.Free;
  end;
end;

procedure TTyRichMarkdownTest.TestMarkdownFileRoundTrip;
const
  Sample = '# Hello 世界'#10'## Two'#10'### Three'#10'#### Four'#10'##### Five'#10'###### Six'#10#10 +
    '**bold *both* end** and ~~gone~~ with ' + #96'x*y'#96'  '#10 +
    '[site](https://example.org/a(b))\'#10'next'#10#10 +
    '- outer'#10'    3. nested'#10'    4. again'#10'- last'#10#10 +
    '> quote *here*'#10#10 +
    '~~~pascal'#10'  **literal**'#10#10'  ' + #96#96#96#10'~~~'#10#10 +
    '| Name | Value |'#10'| :--- | ---: |'#10'| a\|b | **2** |'#10#10 +
    'See ![sample](<./tiny picture.png>) now.'#10;  // a space: the address in <...>
var
  probe: TCheckContent;
  first, imageName, s: string;
  p, q: Integer;
begin
  AssertTrue('registered by the example', TyFindRichFormat('markdown') = TMarkdownFormat);
  MakePng(FDir + 'tiny picture.png');
  PutFile(FDir + 'image-1.png', 'unrelated');
  PutFile(FDir + 'input.md', Sample);
  FRich.LoadFromFile(FDir + 'input.md');
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertTrue('header is bold', probe.HasHeader);
    AssertTrue('bold and italic', probe.HasBoth);
    AssertTrue('inline code', probe.HasCode);
    AssertTrue('strikeout', probe.HasStrike);
    AssertEquals('hard breaks and lines in the code block', 4, probe.Breaks);
    AssertEquals('balanced destination', 'https://example.org/a(b)', probe.URL);
    AssertEquals('the escaped pipe stays in its cell', 4, probe.Cells);
    AssertEquals('relative to the input document', 1, probe.Pictures);
  finally
    probe.Free;
  end;
  s := ExportText;
  AssertEquals('a stream has no side files', 0, Pos('![', s));
  AssertTrue('picture described in the stream', Pos('image', s) > 0);
  FRich.SaveToFile(FDir + 'first.markdown');
  first := FileBytes(FDir + 'first.markdown');
  AssertTrue('UTF-8 heading', Pos('# Hello 世界', first) > 0);
  AssertTrue('last heading level', Pos('###### Six', first) > 0);
  AssertTrue('number and nesting', Pos('  3. nested', first) > 0);
  AssertTrue('bullet', Pos('- last', first) > 0);
  AssertTrue('quote', Pos('> quote', first) > 0);
  AssertTrue('verbatim fenced code', Pos('  **literal**', first) > 0);
  AssertTrue('GFM table', Pos('| a\|b | **2** |', first) > 0);
  p := Pos('![', first);
  AssertTrue('image in Markdown', p > 0);
  p := PosEx('](', first, p) + 2;
  q := PosEx(')', first, p);
  imageName := Copy(first, p, q - p);
  AssertEquals('a sibling', ExtractFileName(imageName), imageName);
  AssertEquals('owned file untouched', 'unrelated', FileBytes(FDir + 'image-1.png'));
  AssertEquals('original PNG', FileBytes(FDir + 'tiny picture.png'), FileBytes(FDir + imageName));
  FRich.LoadFromFile(FDir + 'first.markdown');
  FRich.SaveToFile(FDir + 'second.md');
  AssertEquals('two file exports', first, FileBytes(FDir + 'second.md'));
end;

procedure TTyRichMarkdownTest.TestMixedEmphasisAndLiteralDelimiters;
var
  s: string;
begin
  s := RoundTrip('***both*** and *one **two** three* and **[a\]b](https://e/x)**'#10#10 +
    '\*plain\* \\ \[literal\] ' + #96#96'one ' + #96' two' + #96#96#10#10 +
    '\# text'#10#10'\- text'#10#10'1\. text'#10#10'\![link](https://example.org)'#10#10'last\');
  AssertTrue('inner bold', Pos('**two**', s) > 0);
  AssertTrue('literal stars', Pos('\*plain\*', s) > 0);
  AssertTrue('literal backtick', Pos('one ' + #96' two', s) > 0);
  AssertTrue('escaped link label', Pos('a\]b', s) > 0);
  AssertTrue('no accidental heading', Pos('\# text', s) > 0);
  AssertTrue('a link after punctuation stays a link', Pos('\![link](', s) > 0);
  AssertTrue('a final backslash is text', Pos('last\\', s) > 0);
end;

procedure TTyRichMarkdownTest.TestEmphasisEndingAtDifferentPlaces;
var
  s: string;
begin
  s := RoundTrip('***both** italic* and ***both* bold** and ~~**gone**~~'#10 +
    'foo_bar_baz and *[site](https://e/a(b))*');
  AssertTrue('literal underscores in a word', Pos('foo_bar_baz', FRich.Text) > 0);
  AssertTrue('link in emphasis', Pos('*[site](', s) > 0);
end;

procedure TTyRichMarkdownTest.TestInnerEmphasisContinuesAfterOuter;

  procedure Verify(const AInput: string; AOuter, AInner: TFontStyle);
  var
    first: string;
    pass: Integer;
  begin
    LoadText(AInput);
    for pass := 1 to 2 do
    begin
      AssertEquals('plain text on pass ' + IntToStr(pass), 'a bc', FRich.Text);
      FRich.SelStart := 0;
      FRich.SelLength := 1;
      AssertTrue('a has only the outer style', FRich.SelAttributes.Style = [AOuter]);
      FRich.SelStart := 2;
      FRich.SelLength := 1;
      AssertTrue('b has both styles', FRich.SelAttributes.Style = [AOuter, AInner]);
      FRich.SelStart := 3;
      FRich.SelLength := 1;
      AssertTrue('c keeps the inner style', FRich.SelAttributes.Style = [AInner]);
      if pass = 1 then
      begin
        first := ExportText;
        LoadText(first);
      end
      else AssertEquals('stable export', first, ExportText);
    end;
    AssertEquals('no ambiguous delimiter run', 0, Pos('****', first));
  end;

begin
  Verify('**a _b_**_c_', fsBold, fsItalic);
  Verify('*a __b__*__c__', fsItalic, fsBold);
end;

procedure TTyRichMarkdownTest.TestEscapedStarBeforeEmphasis;
begin
  RoundTrip('__a\*__*c*d');
  AssertEquals('literal star', 'a*cd', FRich.Text);
  FRich.SelStart := 1;
  FRich.SelLength := 1;
  AssertTrue('the star stays bold', FRich.SelAttributes.Style = [fsBold]);
  FRich.SelStart := 2;
  FRich.SelLength := 1;
  AssertTrue('only c is italic', FRich.SelAttributes.Style = [fsItalic]);
  FRich.SelStart := 3;
  FRich.SelLength := 1;
  AssertTrue('d is plain', FRich.SelAttributes.Style = []);
  RoundTrip('**a _b\\_**_c_');
  AssertEquals('escaped backslash before closing marks', 'a b\c', FRich.Text);
end;

procedure TTyRichMarkdownTest.TestStrikeAndEmphasisOpeningTogether;
var
  s: string;
begin
  s := RoundTrip('~~**a** b~~'#10'**~~c~~ d**'#10'~~*e* f~~'#10'*~~g~~ h*'#10 +
    '~~***all*** more~~');
  AssertTrue('strike continues after bold', StartsStr('~~**a** b~~', s));
  AssertTrue('bold continues after strike', Pos('**~~c~~ d**', s) > 0);
  AssertTrue('strike continues after italic', Pos('~~*e* f~~', s) > 0);
  AssertTrue('italic continues after strike', Pos('*~~g~~ h*', s) > 0);
  AssertTrue('all three marks', Pos('~~***all*** more~~', s) > 0);
  FRich.SelStart := 2;
  FRich.SelLength := 1;
  AssertTrue('b still has strike on reload', fsStrikeOut in FRich.SelAttributes.Style);
  AssertFalse('bold ended before b', fsBold in FRich.SelAttributes.Style);
end;

procedure TTyRichMarkdownTest.TestLinkAcrossParagraphs;
const
  URL = 'https://example.org/part';
var
  input: TStringStream;
  probe: TCheckContent;
  s: string;
begin
  input := TStringStream.Create('{\rtf1\ansi Before {\b{\field{\*\fldinst HYPERLINK "' +
    URL + '"}{\fldrslt \b0 one\par {\i two}\par three}}} after}');
  try
    FRich.LoadFromStream(input, rfRtf);
  finally
    input.Free;
  end;
  s := ExportText;
  AssertEquals('each paragraph owns a complete link',
    'Before [one](' + URL + ')'#10#10'*[two](' + URL + ')*'#10#10 +
    '[three](' + URL + ') after'#10, s);
  AssertEquals('independent links on reload', s, RoundTrip(s));
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('all labels linked', 3, probe.Links);
    AssertEquals('same destination', URL, probe.URL);
  finally
    probe.Free;
  end;
end;

procedure TTyRichMarkdownTest.TestFencesAndListLevels;
var
  s: string;
  probe: TCheckContent;
begin
  s := RoundTrip('~~~'#10'~~~'#10#10'~~~'#10'  a  '#10#10'  b'#10'~~~'#10 +
    '1. one'#10'  - sub'#10'    a. inner'#10'  - back'#10'2. two'#10#10 +
    '> quote  '#10'> more');
  AssertTrue('empty fence survives', Pos(#96#96#96#10#10#96#96#96, s) > 0);
  AssertTrue('whitespace in code', Pos('  a  '#10#10'  b', s) > 0);
  AssertTrue('the next line is still in the quote', Pos('> quote  '#10'> more', s) > 0);
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('decimal, bullet and alphabetic items', 5, probe.Lists);
  finally
    probe.Free;
  end;
end;

procedure TTyRichMarkdownTest.TestTablePipesCodeAndShortRows;
var
  s: string;
begin
  s := RoundTrip('Name | Value'#10'--- | ---'#10 +
    'a\|b | ' + #96'c\|d' + #96#10'empty |'#10);
  AssertTrue('table without outer pipes', Pos('| Name | Value |', s) > 0);
  AssertTrue('code with a pipe', Pos(#96'c\|d'#96, s) > 0);
  AssertTrue('short row padded', Pos('| empty |  |', s) > 0);
end;

procedure TTyRichMarkdownTest.TestMergedCellsLeaveTheirCoveredPlacesEmpty;
var
  b: TTyRichBuilder;
  s: string;
begin
  b := TTyRichBuilder.Create;
  try
    b.Table([1500, 1500, 1500]).Cell(2, 1).Text('Wide').Cell.Text('Last');
    b.Row.Cell(1, 2).Text('Tall').Cell.Text('B').Cell.Text('C');
    b.Row.Cell.Text('D').Cell.Text('E').EndTable;
    FRich.SetContent(b);
  finally
    b.Free;
  end;
  s := ExportText;
  AssertTrue('horizontal span', Pos('| Wide |  | Last |', s) > 0);
  AssertTrue('vertical span', Pos('|  | D | E |', s) > 0);
  AssertEquals('standard GFM on reload', s, RoundTrip(s));
end;

procedure TTyRichMarkdownTest.TestUnresolvedPicturesRemainText;
var
  s: string;
begin
  s := RoundTrip('![missing](absent.png) ![web](https://example.org/a.png) ' +
    '![share](//server/a.png)');
  AssertEquals('no active image reference', 0, Pos('![', s));
  AssertTrue('local alternative', Pos('missing', FRich.Text) > 0);
  AssertTrue('remote alternative', Pos('web', FRich.Text) > 0);
  AssertTrue('network share alternative', Pos('share', FRich.Text) > 0);
end;

procedure TTyRichMarkdownTest.TestOnlyLocalPicturesAreRead;
var
  dir, input: string;
  probe: TCheckContent;
begin
  dir := FDir + 'sub' + PathDelim;
  AssertTrue(CreateDir(dir));
  input := dir + 'readme.md';
  probe := TCheckContent.Create;
  try
    MakePng(FDir + 'outside.png');
    MakePng(dir + 'local.png');
    PutFile(dir + 'bad.png', 'invalid');
    PutFile(input, '![outside](../outside.png) ![web](https://example.org/a.png) ' +
      '![here](./local.png) ![bad](bad.png) ![missing](none.png)');
    FRich.LoadFromFile(input);
    FRich.WalkContent(probe);
    AssertEquals('only the valid local picture', 1, probe.Pictures);
    AssertTrue('parent rejected', Pos('outside', FRich.Text) > 0);
    AssertTrue('remote rejected', Pos('web', FRich.Text) > 0);
    AssertTrue('invalid image retained', Pos('bad', FRich.Text) > 0);
    AssertTrue('missing image retained', Pos('missing', FRich.Text) > 0);
  finally
    probe.Free;
    DeleteFile(input);
    DeleteFile(dir + 'local.png');
    DeleteFile(dir + 'bad.png');
    RemoveDir(dir);
  end;
end;

procedure TTyRichMarkdownTest.CancelAfterPicture(Sender: TObject; ADone, ATotal: Int64;
  var ACancel: Boolean);
begin
  if ADone = 0 then Exit;
  AssertTrue('cancel after writing the image', FileExists(FDir + 'image-1.png'));
  ACancel := True;
end;

procedure TTyRichMarkdownTest.TestCancelledSaveRemovesNewPicture;
begin
  MakePng(FDir + 'source.png');
  PutFile(FDir + 'input.md', '![source](source.png)'#10'next');
  PutFile(FDir + 'out.md', 'original');
  FRich.LoadFromFile(FDir + 'input.md');
  FRich.OnSaveProgress := @CancelAfterPicture;
  try
    FRich.SaveToFile(FDir + 'out.md');
    Fail('save should be cancelled');
  except
    on EAbort do ;
  end;
  AssertEquals('target preserved', 'original', FileBytes(FDir + 'out.md'));
  AssertFalse('new picture rolled back', FileExists(FDir + 'image-1.png'));
  AssertTrue('input picture intact', FileExists(FDir + 'source.png'));
end;

procedure TTyRichMarkdownTest.FailAfterPictures(Sender: TObject; ADone, ATotal: Int64;
  var ACancel: Boolean);
begin
  if ADone = 0 then Exit;
  AssertTrue('new picture exists', FileExists(FDir + 'image-3.png'));
  AssertTrue('other new picture exists', FileExists(FDir + 'image-4.png'));
  PutFile(FDir + 'image-3.png', 'changed');
  AssertTrue(RenameFile(FDir + 'image-5.png', FDir + 'moved.png'));
  PutFile(FDir + 'image-5.png', FileBytes(FDir + 'moved.png'));
  raise EWriteError.Create('interrupted save');
end;

procedure TTyRichMarkdownTest.TestFailedSaveKeepsExistingReusedAndChangedPictures;
const
  Image = '![source](source.png)';
var
  original: string;
begin
  MakePng(FDir + 'source.png');
  original := FileBytes(FDir + 'source.png');
  PutFile(FDir + 'image-1.png', 'unrelated');
  PutFile(FDir + 'image-2.png', original);
  PutFile(FDir + 'input.md', Image + Image + Image + Image + #10'next');
  FRich.LoadFromFile(FDir + 'input.md');
  FRich.OnSaveProgress := @FailAfterPictures;
  try
    FRich.SaveToFile(FDir + 'out.md');
    Fail('save should fail');
  except
    on E: EWriteError do AssertEquals('original failure', 'interrupted save', E.Message);
  end;
  AssertEquals('foreign', 'unrelated', FileBytes(FDir + 'image-1.png'));
  AssertEquals('reused', original, FileBytes(FDir + 'image-2.png'));
  AssertEquals('changed during save', 'changed', FileBytes(FDir + 'image-3.png'));
  AssertEquals('replacement with identical bytes', original, FileBytes(FDir + 'image-5.png'));
  AssertFalse('unchanged new picture rolled back', FileExists(FDir + 'image-4.png'));
end;

procedure TTyRichMarkdownTest.TestWrappedLinesAreOneParagraph;
var
  probe: TCheckContent;
begin
  LoadText('This is one'#10'paragraph wrapped'#10'at 80 columns.'#10);
  AssertEquals('a wrapped paragraph', '<This is one paragraph wrapped at 80 columns.', Paragraphs);
  LoadText('- first item'#10'  wraps here'#10'and lazily'#10'- second'#10);
  AssertEquals('a wrapped list item', '<first item wraps here and lazily|<second', Paragraphs);
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('two items', 2, probe.Lists);
  finally
    probe.Free;
  end;
  LoadText('> a'#10'> b'#10'c'#10#10'after');
  AssertEquals('a wrapped quote', '<a b c|<after', Paragraphs);
  LoadText('one  '#10'two\'#10'three'#10'four');
  AssertEquals('hard breaks stay line breaks', '<one/two/three four', Paragraphs);
  LoadText('# Title'#10'text'#10'> quote'#10'more'#10'1. item'#10'```'#10'code'#10'```');
  AssertEquals('blocks still interrupt a paragraph',
    '<Title|<text|<quote more|<item|<code', Paragraphs);
end;

{ The text "bold and it after": "bold" bold, "it" italic, all but " after" a link to
  https://e/x. }
procedure TTyRichMarkdownTest.CheckLinkWithStyles;
var
  probe: TCheckContent;
begin
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('the link text', '<bold and it after', probe.Paras);
    AssertEquals('the styles', 'bbbb-----ii------', probe.Styles);
    AssertEquals('the whole text linked', 'bold and it', probe.Linked);
    AssertEquals('the target', 'https://e/x', probe.URL);
  finally
    probe.Free;
  end;
end;

procedure TTyRichMarkdownTest.TestInlineMarkupInLinkText;
var
  probe: TCheckContent;
  s: string;
begin
  LoadText('[' + #96'TTyRichEdit'#96 + '](docs/controls/richedit.md)');
  AssertEquals('the code text', '<TTyRichEdit', Paragraphs);
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('all of it linked', 'TTyRichEdit', probe.Linked);
    AssertEquals('all of it code', 'TTyRichEdit', probe.Code);
    AssertEquals('the target', 'docs/controls/richedit.md', probe.URL);
  finally
    probe.Free;
  end;
  AssertEquals('saved back as it was',
    '[' + #96'TTyRichEdit'#96 + '](docs/controls/richedit.md)'#10, ExportText);
  LoadText('[' + #96'code'#96 + ' and text](u)');
  AssertEquals('code and text in one link saved back as it was',
    '[' + #96'code'#96 + ' and text](u)'#10, ExportText);

  LoadText('[**bold** and *it*](https://e/x) after');
  CheckLinkWithStyles;
  s := ExportText;
  LoadText(s);
  CheckLinkWithStyles;
  AssertEquals('a stable export', s, ExportText);

  MakePng(FDir + 'badge.png');
  PutFile(FDir + 'badge.md', '[![build](badge.png)](https://e/ci)');
  FRich.LoadFromFile(FDir + 'badge.md');
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('the badge is a picture', 1, probe.Pictures);
    AssertEquals('no markup left as text', '<', probe.Paras);
    AssertEquals('the picture keeps its link', 1, probe.LinkedPictures);
    AssertEquals('the target', 'https://e/ci', probe.URL);
  finally
    probe.Free;
  end;
  // saved back as a badge, read again as one
  FRich.SaveToFile(FDir + 'badge-out.md');
  s := FileBytes(FDir + 'badge-out.md');
  AssertTrue('a linked picture in the file: ' + s,
    StartsStr('[![image](image-', s) and (Pos(')](https://e/ci)', s) > 0));
  FRich.LoadFromFile(FDir + 'badge-out.md');
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('the picture keeps its link on reload', 1, probe.LinkedPictures);
    AssertEquals('one link', 1, probe.Links);
  finally
    probe.Free;
  end;
end;

procedure TTyRichMarkdownTest.TestUnclosedDelimitersStayText;
begin
  LoadText('Use *args and **kwargs');
  AssertEquals('the stars stay', '<Use *args and **kwargs', Paragraphs);
  CheckStyles('no style', 0, Length('Use *args and **kwargs') - 1, []);
  LoadText('_foo_bar');
  AssertEquals('the underscores stay', '<_foo_bar', Paragraphs);
  CheckStyles('no style', 0, 7, []);
  LoadText('a ~~b and *c* d');
  AssertEquals('an open strike stays text', '<a ~~b and c d', Paragraphs);
  CheckStyles('before the italic', 0, 9, []);
  CheckStyles('the closed italic', 10, 10, [fsItalic]);
  CheckStyles('after the italic', 11, 12, []);
  AssertEquals('the literal marks are written escaped', 'a \~\~b and *c* d'#10, ExportText);
end;

procedure TTyRichMarkdownTest.TestEmphasisStylesPerCharacter;
begin
  LoadText('***both** italic* and ***both* bold** and ~~**gone**~~');
  AssertEquals('the text', '<both italic and both bold and gone', Paragraphs);
  CheckStyles('both', 0, 3, [fsBold, fsItalic]);
  CheckStyles(' italic', 4, 10, [fsItalic]);
  CheckStyles(' and ', 11, 15, []);
  CheckStyles('both', 16, 19, [fsBold, fsItalic]);
  CheckStyles(' bold', 20, 24, [fsBold]);
  CheckStyles(' and ', 25, 29, []);
  CheckStyles('gone', 30, 33, [fsBold, fsStrikeOut]);
end;

procedure TTyRichMarkdownTest.TestLongBracketLinesAreLinear;
const
  Budget = 3000;  // ms; the linear reader needs well under a second
var
  start: TDateTime;
  ms: Int64;
  s: string;
begin
  s := StringOfChar('[', 200000);
  start := Now;
  LoadText(s);
  ms := MilliSecondsBetween(Now, start);
  AssertEquals('every bracket is text', 200000, Length(FRich.Text));
  AssertTrue(Format('200,000 brackets read in %d ms', [ms]), ms < Budget);
  s := DupeString('[a](b', 50000);
  start := Now;
  LoadText(s);
  ms := MilliSecondsBetween(Now, start);
  AssertEquals('every unclosed link is text', 250000, Length(FRich.Text));
  AssertTrue(Format('50,000 unclosed links read in %d ms', [ms]), ms < Budget);
end;

procedure TTyRichMarkdownTest.CancelInLine(Sender: TObject; ADone, ATotal: Int64;
  var ACancel: Boolean);
begin
  if (ADone > 0) and (ADone < ATotal) then
  begin
    FInLine := True;
    ACancel := True;
  end;
end;

procedure TTyRichMarkdownTest.TestCancelInsideALongLine;
begin
  FRich.Text := 'old';
  FRich.OnLoadProgress := @CancelInLine;
  LoadText(DupeString('[a](b *c ', 100000));
  AssertTrue('asked while the line was read', FInLine);
  AssertEquals('the cancelled load leaves the document', 'old', FRich.Text);
end;

procedure TTyRichMarkdownTest.TestAdjacentCodeRunsStayOneSpan;
var
  b: TTyRichBuilder;
  probe: TCheckContent;
begin
  b := TTyRichBuilder.Create;
  try
    b.Text('x ').Font(CodeFont).Highlight(CodeShade).Text('a').Underline.Text('b')
      .Underline(False).Font('').Highlight(clNone).Text(' y');
    FRich.SetContent(b);
  finally
    b.Free;
  end;
  LoadText(ExportText);
  AssertEquals('the text', '<x ab y', Paragraphs);
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('both runs are code', 'ab', probe.Code);
  finally
    probe.Free;
  end;
end;

procedure TTyRichMarkdownTest.TestIndentedMarkerStaysText;
var
  b: TTyRichBuilder;
  probe: TCheckContent;
begin
  b := TTyRichBuilder.Create;
  try
    b.Text('  # not a heading').Paragraph.Text('  - not a list').Paragraph
      .Text('  12. not a number').Paragraph.Text('a'#10'# b'#10'  - c');
    FRich.SetContent(b);
  finally
    b.Free;
  end;
  LoadText(ExportText);
  AssertEquals('the text, as paragraphs',
    '<# not a heading|<- not a list|<12. not a number|<a/# b/- c', Paragraphs);
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('no list', 0, probe.Lists);
  finally
    probe.Free;
  end;
  FRich.SelStart := 0;
  FRich.SelLength := 1;
  AssertFalse('not a heading', fsBold in FRich.SelAttributes.Style);
end;

procedure TTyRichMarkdownTest.TestTightItemEndingInSpaces;
var
  b: TTyRichBuilder;
  probe: TCheckContent;
begin
  b := TTyRichBuilder.Create;
  try
    b.Bullet(0).Text('a  ').Paragraph.Bullet(0).Text('b');
    FRich.SetContent(b);
  finally
    b.Free;
  end;
  LoadText(ExportText);
  AssertEquals('two items', '<a|<b', Paragraphs);
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('both are items', 2, probe.Lists);
  finally
    probe.Free;
  end;
end;

procedure TTyRichMarkdownTest.TestOnlyOneStartsAListInsideAParagraph;
begin
  LoadText('It happened in'#10'2004. Then more.');
  AssertEquals('another number stays prose', '<It happened in 2004. Then more.', Paragraphs);
  LoadText('We met'#10'I. Smith there.');
  AssertEquals('a letter stays prose', '<We met I. Smith there.', Paragraphs);
  LoadText('Steps:'#10'1. first'#10'2. second');
  AssertEquals('"1." starts a list, its siblings follow', '<Steps:|<first|<second', Paragraphs);
  LoadText('a. one'#10'b. two');
  AssertEquals('letter items after letter items', '<one|<two', Paragraphs);
end;

procedure TTyRichMarkdownTest.TestSetextHeadings;
begin
  LoadText('Title'#10'====='#10'text'#10#10'Sub'#10'---'#10'more');
  AssertEquals('underlined lines are headings', '<Title|<text|<Sub|<more', Paragraphs);
  FRich.SelStart := 0;
  FRich.SelLength := 1;
  AssertTrue('level 1 is bold', fsBold in FRich.SelAttributes.Style);
  AssertEquals('level 1 size', HeadingSize[1], FRich.SelAttributes.Size);
  FRich.SelStart := Pos('Sub', FRich.Text) - 1;
  FRich.SelLength := 1;
  AssertEquals('level 2 size', HeadingSize[2], FRich.SelAttributes.Size);
  AssertTrue('written as ATX headings', StartsStr('# Title'#10#10'text'#10#10'## Sub', ExportText));
end;

procedure TTyRichMarkdownTest.TestLinkDestinationsAndCodeInBrackets;
var
  probe: TCheckContent;
  b: TTyRichBuilder;
begin
  LoadText('[a ' + #96']'#96 + ' b](u)');
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('a ] in code closes no bracket', 'a ] b', probe.Linked);
    AssertEquals('the code', ']', probe.Code);
    AssertEquals('u', probe.URL);
  finally
    probe.Free;
  end;
  LoadText('[a](https://e/x "a title") and [b](<my file.md> ''t'')');
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('both links', 2, probe.Links);
    AssertEquals('the title is not part of the address', 'my file.md', probe.URL);
    AssertEquals('ab', probe.Linked);
  finally
    probe.Free;
  end;
  LoadText('[a](b c)');
  AssertEquals('a space ends the address: no link', '<[a](b c)', Paragraphs);
  b := TTyRichBuilder.Create;
  try
    b.Link('x', 'my file.md');
    FRich.SetContent(b);
  finally
    b.Free;
  end;
  LoadText(ExportText);
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('an address with a space survives the round trip', 'my file.md', probe.URL);
  finally
    probe.Free;
  end;
end;

procedure TTyRichMarkdownTest.TestLineBreakBeforeADividerStaysText;
var
  b: TTyRichBuilder;
  probe: TCheckContent;
begin
  b := TTyRichBuilder.Create;
  try
    b.Text('a|b'#10'---|---').Paragraph.Text('x'#10'a|b'#10'---|---').Paragraph
      .Text('t'#10'===');
    FRich.SetContent(b);
  finally
    b.Free;
  end;
  LoadText(ExportText);
  AssertEquals('the text, as paragraphs', '<a|b/---|---|<x/a|b/---|---|<t/===', Paragraphs);
  probe := TCheckContent.Create;
  try
    FRich.WalkContent(probe);
    AssertEquals('no table', 0, probe.Cells);
  finally
    probe.Free;
  end;
end;

initialization
  RegisterTest(TTyRichMarkdownTest);
end.
