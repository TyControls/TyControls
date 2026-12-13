unit test.richedit.html;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyControls.RichEdit;

type
  TTyRichHTMLTest = class(TTestCase)
  private
    R: TTyRichEdit;
    procedure Read(const S: string; const Fmt: string = 'html');
    function Written(const Fmt: string = 'html'): string;
    procedure Cancel(Sender: TObject; ADone, ATotal: Int64; var ACancel: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestFileNamesAndDialog;
    procedure TestTextAndLinks;
    procedure TestBlocksAndLists;
    procedure TestCellBordersAndMerges;
    procedure TestPicture;
    procedure TestMarkdownExchange;
    procedure TestCancelledImport;
    procedure TestHiddenTextSurvives;
    procedure TestSpacesAndBareAmpersands;
    procedure TestSignatureAndTextFile;
    procedure TestUnmodelledTableKeepsCellsApart;
    procedure TestOtherPicturesAreWrittenAsPng;
  end;

implementation

uses
  Graphics, tyControls.RichEdit.Builder, tyControls.RichEdit.Formats, tyControls.RichEdit.Visitor,
  tyControls.RichEdit.Model, tyControls.RichEdit.TableProps, uhtmlformat, umarkdown;

type
  TProbe = class(TTyRichVisitor)
    Link, All: string;
    Cell, Lists, Pictures, Breaks: Integer;
    HasHeading, HasBoth, HasColor, Centered, Nested, HasSpan, HasRowSpan: Boolean;
    Top, Left: TTyRichBorder;
    Background: TColor;
    procedure BeginLink(const AURL: string); override;
    procedure Text(const S: string; const AChar: TTyRichCharInfo); override;
    procedure BeginCell(const ACell: TTyRichCellInfo); override;
    procedure BeginParagraph(const APara: TTyRichParaInfo); override;
    procedure Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo); override;
    procedure LineBreak; override;
  end;

procedure TProbe.BeginLink(const AURL: string);
begin
  Link := Link + AURL;
end;

procedure TProbe.Text(const S: string; const AChar: TTyRichCharInfo);
begin
  All := All + S;
  if Pos('标题', S) <> 0 then HasHeading := AChar.Bold and (AChar.SizePt >= 20);
  if Pos('both', S) <> 0 then HasBoth := AChar.Bold and AChar.Italic;
  if Pos('blue', S) <> 0 then HasColor := (AChar.Color = $AD7130) and AChar.Underline;
end;

procedure TProbe.BeginCell(const ACell: TTyRichCellInfo);
begin
  Inc(Cell);
  if ACell.ColSpan = 2 then HasSpan := True;
  if ACell.RowSpan = 2 then HasRowSpan := True;
  if Cell <> 1 then Exit;
  Top := ACell.Props.Borders[rcsTop];
  Left := ACell.Props.Borders[rcsLeft];
  Background := ACell.Props.Shading;
end;

procedure TProbe.BeginParagraph(const APara: TTyRichParaInfo);
begin
  if All <> '' then All := All + '|';
  if APara.Align = paraCenter then Centered := True;
  if APara.ListKind <> lkNone then Inc(Lists);
  if APara.ListLevel = 1 then Nested := True;
end;

procedure TProbe.Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo);
begin
  Inc(Pictures);
end;

procedure TProbe.LineBreak;
begin
  Inc(Breaks);
  All := All + '/';
end;

procedure TTyRichHTMLTest.SetUp;
begin
  R := TTyRichEdit.Create(nil);
  TyRegisterRichFormat(TMarkdownFormat);
  TyRegisterRichFormat(THTMLFormat);
end;

procedure TTyRichHTMLTest.TearDown;
begin
  TyUnregisterRichFormat(THTMLFormat);
  TyUnregisterRichFormat(TMarkdownFormat);
  R.Free;
end;

procedure TTyRichHTMLTest.Read(const S: string; const Fmt: string);
var
  st: TStringStream;
begin
  st := TStringStream.Create(S);
  try
    R.LoadFromStream(st, Fmt);
  finally
    st.Free;
  end;
end;

function TTyRichHTMLTest.Written(const Fmt: string): string;
var
  st: TStringStream;
begin
  st := TStringStream.Create('');
  try
    R.SaveToStream(st, Fmt);
    Result := st.DataString;
  finally
    st.Free;
  end;
end;

procedure TTyRichHTMLTest.TestFileNamesAndDialog;
var
  f, g: string;
  id: TGuid;
begin
  AssertTrue(Pos('*.htm', TyRichFormatFilter(False)) > 0);
  AssertTrue(Pos('*.html', TyRichFormatFilter(True)) > 0);
  AssertTrue(Pos('*.md', TyRichFormatFilter(True)) > 0);
  CreateGUID(id);
  f := IncludeTrailingPathDelimiter(GetTempDir(False)) + GUIDToString(id) + '.HTM';
  g := ChangeFileExt(f, '.html');
  try
    R.Text := '今天天气 <3 & sun';
    R.SaveToFile(f);
    AssertEquals('html', R.SourceFormatName);
    AssertFalse(R.Modified);
    R.Clear;
    R.LoadFromFile(f);
    AssertEquals('今天天气 <3 & sun', R.Text);
    R.SaveToFile(g);
    R.LoadFromFile(g);
    AssertEquals('html', R.SourceFormatName);
    AssertEquals('今天天气 <3 & sun', R.Text);
  finally
    DeleteFile(f);
    DeleteFile(g);
  end;
end;

procedure TTyRichHTMLTest.TestTextAndLinks;
var
  s: string;
  pass: Integer;
  p: TProbe;
begin
  Read('<!DOCTYPE html><html><HEAD><title>skip</title><style>skip</style></HEAD>' +
    '<body><script>skip()</script><p>中文 &amp; &#x1F642; &lt;tag&gt; ' +
    '<a href="https://example.org/?a=1&amp;b=2">页面</a> ' +
    '<a href="javascript:alert(1)">纯文本</a></p></body></html>');
  for pass := 1 to 2 do
  begin
    AssertEquals('中文 & 🙂 <tag> 页面 纯文本', R.Text);
    p := TProbe.Create;
    try
      R.WalkContent(p);
      AssertEquals('https://example.org/?a=1&b=2', p.Link);
    finally
      p.Free;
    end;
    s := Written;
    AssertTrue(Pos('&lt;tag&gt;', s) > 0);
    AssertTrue(Pos('utf-8', LowerCase(s)) > 0);
    AssertEquals(0, Pos('javascript:', LowerCase(s)));
    Read(s);
  end;
end;

procedure TTyRichHTMLTest.TestBlocksAndLists;
var
  pass: Integer;
  p: TProbe;
begin
  Read('<h1 align="center">标题</h1><p><b><i>both</i></b> <u style="color:#3071AD">blue</u>' +
    '<br>line</p><ol start="5"><li>One<ul><li>Sub</li></ul></li><li>Two</li></ol>');
  for pass := 1 to 2 do
  begin
    p := TProbe.Create;
    try
      R.WalkContent(p);
      AssertTrue('heading', p.HasHeading);
      AssertTrue('center', p.Centered);
      AssertTrue('bold and italic', p.HasBoth);
      AssertTrue('font color and underline', p.HasColor);
      AssertEquals('hard break', 1, p.Breaks);
      AssertEquals('list items', 3, p.Lists);
      AssertTrue('sublist', p.Nested);
    finally
      p.Free;
    end;
    Read(Written);
  end;
end;

procedure TTyRichHTMLTest.TestCellBordersAndMerges;
var
  pass: Integer;
  p: TProbe;
begin
  Read('<table><thead><tr><th colspan="2" style="background-color:#ffeeaa;' +
    'border:1.5pt dashed #3071ad; border-top:3pt double #ab1234">茶</th></tr></thead>' +
    '<tbody><tr><td rowspan=2>A</td><td>B</td></tr><tr><td>C</td></tr></tbody></table>');
  for pass := 1 to 2 do
  begin
    p := TProbe.Create;
    try
      R.WalkContent(p);
      AssertEquals('cells', 4, p.Cell);
      AssertTrue('column span', p.HasSpan);
      AssertTrue('row span', p.HasRowSpan);
      AssertEquals('shading', $AAEEFF, p.Background);
      AssertTrue('double', p.Top.Style = rbsDouble);
      AssertEquals('top RGB', $3412AB, p.Top.Color);
      AssertEquals('top width', 60, p.Top.WidthTwips);
      AssertTrue('dash', p.Left.Style = rbsDashed);
      AssertEquals('left RGB', $AD7130, p.Left.Color);
      AssertEquals('left width', 30, p.Left.WidthTwips);
    finally
      p.Free;
    end;
    Read(Written);
  end;
end;

procedure TTyRichHTMLTest.TestPicture;
var
  png: TPortableNetworkGraphic;
  s: TMemoryStream;
  p: TProbe;
  html: string;
  b: TTyRichBuilder;
begin
  png := TPortableNetworkGraphic.Create;
  s := TMemoryStream.Create;
  b := R.NewBuilder;
  try
    png.SetSize(4, 3);
    png.SaveToStream(s);
    s.Position := 0;
    b.Picture(s);
    R.SetContent(b);
  finally
    b.Free;
    s.Free;
    png.Free;
  end;
  html := Written;
  AssertTrue(Pos('data:image/png;base64,', html) > 0);
  Read(html);
  p := TProbe.Create;
  try
    R.WalkContent(p);
    AssertEquals('embedded image', 1, p.Pictures);
  finally
    p.Free;
  end;
  Read('<p>before<img src="https://example.org/a.png" alt="missing">after</p>');
  AssertEquals('beforemissingafter', R.Text);
end;

procedure TTyRichHTMLTest.TestMarkdownExchange;
var
  s: string;
begin
  Read('# 标题'#10#10'**tea** & coffee', 'markdown');
  Read(Written);
  s := Written('markdown');
  AssertTrue('heading', Pos('# 标题', s) > 0);
  AssertTrue('emphasis', Pos('**tea**', s) > 0);
  Read(s, 'markdown');
  AssertTrue('text', Pos('tea & coffee', R.Text) > 0);
end;

procedure TTyRichHTMLTest.TestHiddenTextSurvives;
var
  s: string;
begin
  R.Text := 'show NOTE end';
  R.SelStart := 5;
  R.SelLength := 4;
  R.SelAttributes.Hidden := True;
  s := Written;
  AssertTrue('hidden span written', Pos('display: none', s) > 0);
  Read(s);
  AssertEquals('hidden text remains in the document', 'show NOTE end', R.Text);
  R.SelStart := 5;
  R.SelLength := 4;
  AssertTrue('still hidden', R.SelAttributes.Hidden);
  R.SelAttributes.Hidden := False;
  AssertEquals('show NOTE end', R.Text);
end;

procedure TTyRichHTMLTest.TestSpacesAndBareAmpersands;
begin
  R.Text := '  a & b   中文  c  ';
  Read(Written);
  AssertEquals('  a & b   中文  c  ', R.Text);
  Read('<p>A & B   <strong>and</strong> C</p>');
  AssertEquals('A & B and C', R.Text);
end;

procedure TTyRichHTMLTest.TestSignatureAndTextFile;
var
  stream: TStringStream;
begin
  stream := TStringStream.Create('<!DOCTYPE html><html><body><p>hello</p></body></html>');
  try
    R.LoadFromStream(stream);
    AssertEquals('html', R.SourceFormatName);
    AssertEquals('hello', R.Text);
    AssertTrue('a text document can contain HTML samples',
      THTMLFormat.Sniff(BytesOf(stream.DataString), 'index.txt') <> rsnYes);
  finally
    stream.Free;
  end;
end;

procedure TTyRichHTMLTest.Cancel(Sender: TObject; ADone, ATotal: Int64; var ACancel: Boolean);
begin
  ACancel := True;
end;

procedure TTyRichHTMLTest.TestCancelledImport;
begin
  R.Text := 'old';
  R.OnLoadProgress := @Cancel;
  Read('<p>new</p>');
  AssertEquals('old', R.Text);
end;

function ProbeText(R: TTyRichEdit): string;
var
  p: TProbe;
begin
  p := TProbe.Create;
  try
    R.WalkContent(p);
    Result := p.All;
  finally
    p.Free;
  end;
end;

procedure TTyRichHTMLTest.TestUnmodelledTableKeepsCellsApart;
var
  s: string;
begin
  // a row span the next row's column span overlaps: no grid
  Read('<table><tr><td>A</td><td rowspan="2">B b</td></tr>' +
    '<tr><td colspan="2">C</td><td> D </td></tr></table><p>after</p>');
  AssertEquals('cells apart, rows on lines', 'A'#9'B b/C'#9'D|after', ProbeText(R));
  // a table in a table cell
  Read('<table><tr><td>x</td><td><table><tr><td>A</td><td>B</td></tr>' +
    '<tr><td>C</td><td>D</td></tr></table></td></tr></table>');
  s := ProbeText(R);
  AssertTrue('the inner table''s cells apart: ' + s, Pos('A'#9'B/C'#9'D', s) > 0);
end;

{ A 2 x 2 bitmap (a DIB) as RTF keeps it. }
const
  DibPicture = '{\rtf1\ansi{\pict\dibitmap0\picw2\pich2\picwgoal900\pichgoal600 ' +
    '28000000020000000200000001001800000000000000000000000000000000000000000000000000' +
    '7f7f7f7f7f7f7f7f7f7f7f7f7f7f7f7f}}';

procedure TTyRichHTMLTest.TestOtherPicturesAreWrittenAsPng;
var
  s: string;
  p: TProbe;
begin
  Read(DibPicture, 'rtf');
  s := Written;
  AssertTrue('a PNG data address', Pos('data:image/png;base64,', s) > 0);
  AssertEquals('not a placeholder', 0, Pos('[image]', s));
  Read(s);
  p := TProbe.Create;
  try
    R.WalkContent(p);
    AssertEquals('the picture comes back', 1, p.Pictures);
  finally
    p.Free;
  end;
end;

initialization
  RegisterTest(TTyRichHTMLTest);
end.
