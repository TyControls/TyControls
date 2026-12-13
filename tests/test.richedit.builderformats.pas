unit test.richedit.builderformats;

{ The builder as an importer's destination. Check the document it makes directly, including
  the image files themselves, and which settings stay with the target of an insertion. }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Graphics, fpcunit, testregistry, tyControls.RichEdit.Model,
  tyControls.RichEdit.Builder, tyControls.RichEdit;

type
  TTyRichBuilderFormatsTest = class(TTestCase)
  private
    B: TTyRichBuilder;
    D: TTyRichDocument;
    function Para(AIndex: Integer): TTyParaFormat;
    function FirstChar(AIndex: Integer): TTyCharFormat;
    procedure CheckPicture(APos: Integer; AFormat: TTyRichPictureFormat;
      const ABytes: TBytes; AWidth, AHeight: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestPictureBytesKeepTheImageFilesAndTheirDisplaySizes;
    procedure TestBadPictureBytesAddNothing;
    procedure TestPictureBytesOfAFormatLookAtTheHeader;
    procedure TestNumberedKindsLevelsAndStarts;
    procedure TestNumberedRejectsOtherKindsAndBadLevels;
    procedure TestMinimumSpacingAndDirectionBelongToTheParagraph;
    procedure TestDocumentSettingsWithoutContent;
    procedure TestDefaultFontAndReset;
    procedure TestInheritedDefaultsAndExplicitFont;
    procedure TestExplicitFontMatchingTheOldDefault;
    procedure TestStylesKeepFontInheritance;
    procedure TestPageSetupWithAndWithoutHeight;
    procedure TestSetContentTakesSettingsWithAndWithoutText;
    procedure TestAppendAndInsertKeepTheTargetsDefaults;
  end;

implementation

uses
  BGRABitmap, BGRABitmapTypes;

procedure TTyRichBuilderFormatsTest.SetUp;
begin
  B := TTyRichBuilder.Create;
  D := nil;
end;

procedure TTyRichBuilderFormatsTest.TearDown;
begin
  D.Free;
  B.Free;
end;

function TTyRichBuilderFormatsTest.Para(AIndex: Integer): TTyParaFormat;
begin
  Result := D.Formats.ParaFormat(D.ParaFormatOf(AIndex));
end;

function TTyRichBuilderFormatsTest.FirstChar(AIndex: Integer): TTyCharFormat;
begin
  Result := D.Formats.CharFormat(D.RunsOf(AIndex)[0].Format);
end;

function TinyImage(AFormat: TBGRAImageFormat): TBytes;
var
  bmp: TBGRABitmap;
  st: TBytesStream;
begin
  bmp := TBGRABitmap.Create(4, 2, BGRA(30, 50, 90, 255));
  st := TBytesStream.Create;
  try
    bmp.SaveToStreamAs(st, AFormat);
    Result := Copy(st.Bytes, 0, st.Size);
  finally
    st.Free;
    bmp.Free;
  end;
end;

procedure TTyRichBuilderFormatsTest.CheckPicture(APos: Integer; AFormat: TTyRichPictureFormat;
  const ABytes: TBytes; AWidth, AHeight: Integer);
var
  p: TTyRichPicture;
  data: TBytes;
begin
  AssertTrue('a picture', D.ObjectAt(APos) is TTyRichPicture);
  p := TTyRichPicture(D.ObjectAt(APos));
  AssertEquals('file type', Ord(AFormat), Ord(p.PictureFormat));
  AssertEquals('display width in twips', AWidth, p.WidthTwips);
  AssertEquals('display height in twips', AHeight, p.HeightTwips);
  data := p.MakeImageData;
  AssertEquals('file length', Length(ABytes), Length(data));
  AssertTrue('original file bytes', CompareMem(@ABytes[0], @data[0], Length(data)));
end;

procedure TTyRichBuilderFormatsTest.TestPictureBytesKeepTheImageFilesAndTheirDisplaySizes;
var
  png, jpeg, buf: TBytes;
begin
  png := TinyImage(ifPng);
  jpeg := TinyImage(ifJpeg);
  buf := Copy(png);
  B.Text('a').PictureBytes(buf, 12.25, 7.75).PictureBytes(jpeg, 20, 0);
  buf[0] := 0;   // the caller may reuse the buffer
  B.PictureBytes(png).PictureBytes(jpeg, 0, 6).Text('b');
  D := B.MakeDocument;
  FreeAndNil(B);
  CheckPicture(1, rpfPng, png, 245, 155);
  CheckPicture(2, rpfJpeg, jpeg, 400, 200);
  CheckPicture(3, rpfPng, png, 60, 30);
  CheckPicture(4, rpfJpeg, jpeg, 240, 120);
end;

procedure TTyRichBuilderFormatsTest.TestBadPictureBytesAddNothing;
var
  png, bad: TBytes;

  procedure Reject(const ABytes: TBytes);
  begin
    try
      B.PictureBytes(ABytes, 10, 20);
      Fail('expected a picture error');
    except
      on E: ETyRichEdit do AssertTrue('names the call', Pos('PictureBytes', E.Message) > 0);
    end;
    AssertTrue('no object added', B.IsEmpty);
  end;

begin
  Reject(nil);
  Reject(TBytes.Create($89, $50, $4E, $47));
  Reject(TBytes.Create($FF, $D8, $FF, $D9));
  Reject(TinyImage(ifBmp));
  png := TinyImage(ifPng);
  Reject(Copy(png, 0, 33));                 // IHDR only
  Reject(Copy(png, 0, Length(png) - 12));   // no IEND
  Reject(Copy(png, 0, Length(png) - 1));    // truncated IEND CRC
  bad := Copy(png, 0, 45);
  Move(png[Length(png) - 12], bad[33], 12);
  Reject(bad);                               // IHDR and IEND without IDAT
  bad := Copy(png);
  FillChar(bad[33], 4, $FF);                // chunk length beyond the file
  Reject(bad);
end;

function Hex(const S: string): TBytes;
var
  i: Integer;
begin
  SetLength(Result, Length(S) div 2);
  for i := 0 to High(Result) do Result[i] := StrToInt('$' + Copy(S, 2 * i + 1, 2));
end;

{ PictureBytes(bytes, format) takes no decoding, but looks at the header: bytes of another
  format raise as for PNG and JPEG; a BITMAPCOREHEADER's sizes are 16-bit. }
procedure TTyRichBuilderFormatsTest.TestPictureBytesOfAFormatLookAtTheHeader;
var
  bmp, dib, core, emf, wmf, plain: TBytes;

  procedure Reject(const AWhat: string; const ABytes: TBytes; AFormat: TTyRichPictureFormat);
  begin
    try
      B.PictureBytes(ABytes, AFormat, 10, 20);
      Fail(AWhat + ': expected a picture error');
    except
      on E: ETyRichEdit do AssertTrue(AWhat + ': names the call', Pos('PictureBytes', E.Message) > 0);
    end;
    AssertTrue(AWhat + ': no object added', B.IsEmpty);
  end;

begin
  bmp := TinyImage(ifBmp);
  dib := Copy(bmp, 14, Length(bmp) - 14);
  // BITMAPCOREHEADER: size 12, width 4, height 2 (16-bit), 1 plane, 24 bits; then pixels
  core := Hex('0C000000' + '0400' + '0200' + '0100' + '1800' + StringOfChar('0', 48));
  // EMR_HEADER (type 1, 88 bytes) with ' EMF' at 40
  emf := Hex('01000000' + '58000000' + StringOfChar('0', 64) + '20454D46' + StringOfChar('0', 88));
  wmf := Hex('D7CDC69A' + StringOfChar('0', 36));          // placeable
  plain := Hex('010009000003' + StringOfChar('0', 30));     // a plain METAHEADER
  Reject('PNG as BMP', TinyImage(ifPng), rpfBmp);
  Reject('PNG as DIB', TinyImage(ifPng), rpfDib);
  Reject('BMP file as DIB', bmp, rpfDib);
  Reject('DIB as BMP', dib, rpfBmp);
  Reject('BMP as EMF', bmp, rpfEmf);
  Reject('EMF as WMF', emf, rpfWmf);
  Reject('short EMF', Copy(emf, 0, 40), rpfEmf);
  Reject('JPEG as PNG', TinyImage(ifJpeg), rpfPng);
  B.PictureBytes(bmp, rpfBmp).PictureBytes(dib, rpfDib).PictureBytes(core, rpfDib);
  B.PictureBytes(emf, rpfEmf, 30, 15).PictureBytes(wmf, rpfWmf, 30, 15);
  B.PictureBytes(plain, rpfWmf, 30, 15);
  D := B.MakeDocument;
  FreeAndNil(B);
  CheckPicture(0, rpfBmp, bmp, 60, 30);
  CheckPicture(1, rpfDib, dib, 60, 30);
  CheckPicture(2, rpfDib, core, 60, 30);
  CheckPicture(3, rpfEmf, emf, 600, 300);
  CheckPicture(4, rpfWmf, wmf, 600, 300);
  CheckPicture(5, rpfWmf, plain, 600, 300);
end;

procedure TTyRichBuilderFormatsTest.TestNumberedKindsLevelsAndStarts;
var
  kind: TTyListKind;
  p: TTyParaFormat;
begin
  for kind := lkDecimal to lkUpperRoman do
    B.Bullet(1, '*').Numbered(kind, 2, 5).Text('item').Paragraph;
  B.Numbered(lkUpperAlpha).Text('next').Paragraph.Numbered(8, 3).Text('old');
  B.Paragraph.Numbered.Text('more');
  D := B.MakeDocument;
  for kind := lkDecimal to lkUpperRoman do
  begin
    p := Para(Ord(kind) - Ord(lkDecimal));
    AssertEquals('numbering kind', Ord(kind), Ord(p.List.Kind));
    AssertEquals('level', 2, p.List.Level);
    AssertEquals('first number', 5, p.List.StartAt);
    AssertEquals('no bullet left', '', p.List.Bullet);
    AssertEquals('level two indent', 1440, p.LeftIndent);
    AssertEquals('hanging indent', -360, p.FirstIndent);
  end;
  AssertEquals('typed default level', 0, Para(5).List.Level);
  AssertEquals('continue', 0, Para(5).List.StartAt);
  AssertEquals('old overload', Ord(lkDecimal), Ord(Para(6).List.Kind));
  AssertEquals('deepest level', 8, Para(6).List.Level);
  AssertEquals('old start', 3, Para(6).List.StartAt);
  AssertEquals('no arguments', Ord(lkDecimal), Ord(Para(7).List.Kind));
end;

procedure TTyRichBuilderFormatsTest.TestNumberedRejectsOtherKindsAndBadLevels;

  procedure Reject(AKind: TTyListKind; ALevel: Integer);
  begin
    try
      B.Numbered(AKind, ALevel);
      Fail('expected a numbering error');
    except
      on E: ETyRichEdit do AssertTrue('names the call', Pos('Numbered', E.Message) > 0);
    end;
    AssertTrue('paragraph unchanged', B.IsEmpty);
  end;

begin
  Reject(lkNone, 0);
  Reject(lkBullet, 0);
  Reject(lkLowerRoman, -1);
  Reject(lkUpperRoman, 9);
end;

procedure TTyRichBuilderFormatsTest.TestMinimumSpacingAndDirectionBelongToTheParagraph;
begin
  B.RightToLeft;
  AssertFalse('a direction alone formats the paragraph', B.IsEmpty);
  B.Text('one').LineSpacingAtLeast(11.75).DefineStyle('rtl');
  B.Paragraph.Text('two');
  B.Paragraph.Style('rtl').RightToLeft(False).Text('three');
  B.Paragraph.LineSpacingAtLeast(0);
  D := B.MakeDocument;
  AssertTrue('right to left', Para(0).RtlPar);
  AssertEquals('minimum', Ord(lsAtLeast), Ord(Para(0).LineSpacing));
  AssertEquals('11.75 pt', 235, Para(0).LineSpacingValue);
  AssertFalse('next paragraph', Para(1).RtlPar);
  AssertEquals('default spacing', Ord(lsSingle), Ord(Para(1).LineSpacing));
  AssertFalse('explicitly cleared', Para(2).RtlPar);
  AssertEquals('spacing from style', 235, Para(2).LineSpacingValue);
  AssertEquals('minimum one twip', 1, Para(3).LineSpacingValue);
end;

procedure TTyRichBuilderFormatsTest.TestDocumentSettingsWithoutContent;
begin
  AssertFalse('no font specified', B.HasDefaultFont);
  B.DefaultFont('Cambria', 11.5).PageSetup(13000, 17000, 1100, 900).DocumentColor(clAqua);
  AssertTrue('settings alone insert nothing', B.IsEmpty);
  AssertTrue('a font for SetContent', B.HasDefaultFont);
  AssertEquals('font for SetContent', 'Cambria', B.DefaultCharFormat.FontName);
  AssertEquals('height for SetContent', 17000, B.PaperHeight);
  D := B.MakeDocument;
  AssertEquals('default face', 'Cambria', D.DefaultCharFormat.FontName);
  AssertEquals('default size in half points', 23, D.DefaultCharFormat.SizeHalfPt);
  AssertEquals('empty paragraph mark', 'Cambria', FirstChar(0).FontName);
  AssertEquals('width', 13000, D.PaperWidth);
  AssertEquals('height', 17000, D.PaperHeight);
  AssertEquals('left', 1100, D.MarginLeft);
  AssertEquals('right', 900, D.MarginRight);
  AssertEquals('text width', 11000, D.TextWidthTwips);
  AssertEquals('ground', clAqua, D.DocumentColor);
end;

procedure TTyRichBuilderFormatsTest.TestDefaultFontAndReset;
begin
  B.Bold.DefaultFont('Cambria', 10.5).Text('one');
  B.Paragraph.Font('Consolas', 15).Text('code');
  B.Paragraph.Reset.Text('two');
  D := B.MakeDocument;
  AssertEquals('current face', 'Cambria', FirstChar(0).FontName);
  AssertTrue('keeps bold', fsBold in FirstChar(0).Style);
  AssertEquals('own face', 'Consolas', FirstChar(1).FontName);
  AssertEquals('own size', 30, FirstChar(1).SizeHalfPt);
  AssertEquals('reset face', 'Cambria', FirstChar(2).FontName);
  AssertEquals('reset size', 21, FirstChar(2).SizeHalfPt);
  AssertFalse('reset style', fsBold in FirstChar(2).Style);
end;

procedure TTyRichBuilderFormatsTest.TestInheritedDefaultsAndExplicitFont;
var
  f: TTyCharFormat;
  p: TTyParaFormat;
begin
  f := TyDefaultCharFormat;
  f.FontName := 'Arial';
  f.SizeHalfPt := 25;
  p := TyDefaultParaFormat;
  p.Align := paraRight;
  FreeAndNil(B);
  B := TTyRichBuilder.CreateFor(f, p, 8000);
  D := B.MakeDocument;
  AssertTrue('inherited character format', f.Equals(D.DefaultCharFormat));
  AssertTrue('inherited paragraph format', p.Equals(D.Settings.ParaFormat));
  AssertFalse('no explicit change for SetContent', B.HasDefaultFont);
  FreeAndNil(D);
  B.Font('Consolas', 9).DefaultFont('', 0).Text('code').Paragraph.Reset.Text('body');
  D := B.MakeDocument;
  AssertEquals('explicit face stays', 'Consolas', FirstChar(0).FontName);
  AssertEquals('explicit size stays', 18, FirstChar(0).SizeHalfPt);
  AssertEquals('reset to theme face', '', FirstChar(1).FontName);
  AssertEquals('reset to theme size', 0, FirstChar(1).SizeHalfPt);
end;

procedure TTyRichBuilderFormatsTest.TestExplicitFontMatchingTheOldDefault;
begin
  B.DefaultFont('Arial', 12).Font('Consolas', 12).DefaultFont('Cambria', 10).Text('x');
  B.Paragraph.Reset.Font('Cambria').DefaultFont('Arial', 14).Text('y');
  B.Paragraph.Font('', 14).DefaultFont('Tahoma', 11).Text('z');
  B.Paragraph.Reset.DefaultFont('Georgia', 9).Text('body');
  D := B.MakeDocument;
  AssertEquals('explicit size matching the default', 24, FirstChar(0).SizeHalfPt);
  AssertEquals('explicit face', 'Consolas', FirstChar(0).FontName);
  AssertEquals('explicit face matching the default', 'Cambria', FirstChar(1).FontName);
  AssertEquals('inherited size', 28, FirstChar(1).SizeHalfPt);
  AssertEquals('empty face follows the default', 'Tahoma', FirstChar(2).FontName);
  AssertEquals('size alone', 28, FirstChar(2).SizeHalfPt);
  AssertEquals('reset face', 'Georgia', FirstChar(3).FontName);
  AssertEquals('reset size', 18, FirstChar(3).SizeHalfPt);
end;

procedure TTyRichBuilderFormatsTest.TestStylesKeepFontInheritance;
begin
  B.DefaultFont('Arial', 12).Bold.DefineStyle('body');
  B.Font('Arial', 12).DefineStyle('fixed');
  B.Reset.Font('Consolas').DefineStyle('code');
  B.DefaultFont('Cambria', 10).Style('body').Text('one');
  B.Paragraph.Style('code').DefaultFont('Tahoma', 11).Text('two');
  B.Paragraph.Style('fixed').Font('Georgia').DefaultFont('Verdana', 9).Text('three');
  B.Paragraph.Reset.DefineStyle('fixed').Font('Arial', 12).Style('fixed');
  B.DefaultFont('Cambria', 13).Text('four');
  D := B.MakeDocument;
  AssertEquals('style takes the current default', 'Cambria', FirstChar(0).FontName);
  AssertEquals('style takes the current size', 20, FirstChar(0).SizeHalfPt);
  AssertTrue('other attributes stay', fsBold in FirstChar(0).Style);
  AssertEquals('style face stays', 'Consolas', FirstChar(1).FontName);
  AssertEquals('style size follows later changes', 22, FirstChar(1).SizeHalfPt);
  AssertEquals('changing only the face keeps an explicit size', 24, FirstChar(2).SizeHalfPt);
  AssertEquals('redefined style inherits the face', 'Cambria', FirstChar(3).FontName);
  AssertEquals('redefined style inherits the size', 26, FirstChar(3).SizeHalfPt);
end;

procedure TTyRichBuilderFormatsTest.TestPageSetupWithAndWithoutHeight;
begin
  B.PageSetup(11000, 800, 900);
  AssertEquals('no explicit height', 0, B.PaperHeight);
  D := B.MakeDocument;
  AssertEquals('width only', 11000, D.PaperWidth);
  AssertEquals('new document height', 16838, D.PaperHeight);
  FreeAndNil(D);
  B.PageSetup(10000, 15000, 600, 500).PageSetup(12000, 900, 700);
  try
    B.PageSetup(13000, -1, 400, 500);
    Fail('invalid height accepted');
  except
    on E: ETyRichEdit do AssertTrue('names the call', Pos('PageSetup', E.Message) > 0);
  end;
  D := B.MakeDocument;
  AssertEquals('no partial change', 12000, D.PaperWidth);
  AssertEquals('height kept', 15000, D.PaperHeight);
  AssertEquals('updated margins', 10400, D.TextWidthTwips);
end;

procedure TTyRichBuilderFormatsTest.TestSetContentTakesSettingsWithAndWithoutText;
var
  rich: TTyRichEdit;
begin
  rich := TTyRichEdit.Create(nil);
  try
    B.DefaultFont('Cambria', 10.5).PageSetup(13000, 19000, 500, 600).Text('body');
    rich.SetContent(B);
    AssertEquals('face', 'Cambria', rich.Document.DefaultCharFormat.FontName);
    AssertEquals('size', 21, rich.Document.DefaultCharFormat.SizeHalfPt);
    AssertEquals('height', 19000, rich.Document.PaperHeight);
    AssertEquals('text', 'body', rich.Document.Text.GetText(0, 4));
    FreeAndNil(B);
    B := rich.NewBuilder;
    B.DefaultFont('Arial', 12).PageSetup(12000, 16000, 700, 800);
    AssertTrue('settings only', B.IsEmpty);
    rich.SetContent(B);
    AssertEquals('text cleared', 0, rich.Document.Text.Length);
    AssertEquals('empty document face', 'Arial', rich.Document.DefaultCharFormat.FontName);
    AssertEquals('empty document size', 24, rich.Document.DefaultCharFormat.SizeHalfPt);
    AssertEquals('empty document height', 16000, rich.Document.PaperHeight);
  finally
    rich.Free;
  end;
end;

procedure TTyRichBuilderFormatsTest.TestAppendAndInsertKeepTheTargetsDefaults;
var
  rich: TTyRichEdit;

  procedure CheckTarget;
  begin
    AssertEquals('target face', 'Arial', rich.Document.DefaultCharFormat.FontName);
    AssertEquals('target size', 24, rich.Document.DefaultCharFormat.SizeHalfPt);
    AssertEquals('target page', 16000, rich.Document.PaperHeight);
    AssertEquals('target colour', clYellow, rich.DocumentColor);
  end;

begin
  rich := TTyRichEdit.Create(nil);
  try
    B.DefaultFont('Arial', 12).PageSetup(12000, 16000, 700, 800).DocumentColor(clYellow);
    rich.SetContent(B);
    B.DefaultFont('Cambria', 10).PageSetup(13000, 19000, 500, 600).DocumentColor(clBlue);
    rich.AppendContent(B);
    rich.InsertContent(0, B);
    CheckTarget;
    B.Text('item');
    rich.AppendContent(B);
    CheckTarget;
    rich.InsertContent(1, B);
    CheckTarget;
    AssertEquals('both edits went in', 'iitemtem', rich.Document.Text.GetText(0, 8));
  finally
    rich.Free;
  end;
end;

initialization
  RegisterTest(TTyRichBuilderFormatsTest);
end.
