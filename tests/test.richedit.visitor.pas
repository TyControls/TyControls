unit test.richedit.visitor;

{ Content in document order, including selections that begin inside a link or a cell.
  A builder's mirror is checked against the bytes the RTF writer produces. }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Graphics, fpcunit, testregistry, tyControls.RichEdit.Text,
  tyControls.RichEdit.Model, tyControls.RichEdit.Attrs, tyControls.RichEdit.RowFormat,
  tyControls.RichEdit.TableProps, tyControls.RichEdit.Builder, tyControls.RichEdit.Visitor;

type
  TTrace = class(TTyRichVisitor)
  public
    Events, Markers: string;
    Doc: TTyRichDocInfo;
    Para: TTyRichParaInfo;
    Ch: TTyRichCharInfo;
    Table: TTyRichTableInfo;
    FirstCell: TTyRichCellInfo;
    Cells, NestedCells: Integer;
    LastRow: TTyRichRowProps;
    PicBytes: TBytes;
    PicWidth, PicHeight: Double;
    PicFormat: TTyRichPictureFormat;
    PicPixels: Integer;
    Opaques: array of TTyRichOpaqueInfo;
    procedure BeginDocument(const AInfo: TTyRichDocInfo); override;
    procedure EndDocument; override;
    procedure BeginParagraph(const APara: TTyRichParaInfo); override;
    procedure EndParagraph; override;
    procedure Text(const S: string; const AChar: TTyRichCharInfo); override;
    procedure LineBreak; override;
    procedure Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo); override;
    procedure BeginLink(const AURL: string); override;
    procedure EndLink; override;
    procedure BookmarkStart(const AName: string); override;
    procedure BookmarkEnd(const AName: string); override;
    procedure Opaque(const AInfo: TTyRichOpaqueInfo); override;
    procedure BeginTable(const ATable: TTyRichTableInfo); override;
    procedure BeginRow(const ARow: TTyRichRowProps); override;
    procedure BeginCell(const ACell: TTyRichCellInfo); override;
    procedure EndCell; override;
    procedure EndRow; override;
    procedure EndTable; override;
  end;

  TTyRichVisitorTest = class(TTestCase)
  private
    B: TTyRichBuilder;
    D: TTyRichDocument;
    C: TTyRichContent;
    V: TTrace;
    FDone, FTotal, FCancelAt: Int64;
    FProbes, FCancelProbe: Integer;
    procedure Build;
    procedure Load(const ARtf: string);
    procedure LoadLongList;
    function ListProgress(ADone, ATotal: Int64): Boolean;
    function Progress(ADone, ATotal: Int64): Boolean;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestWalkInDocumentOrder;
    procedure TestRangeCountsCharactersAndTakesWholeLinks;
    procedure TestListsKeepTheirNumberInARange;
    procedure TestCharacterAndParagraphFormats;
    procedure TestPropertiesLoadedFromRtf;
    procedure TestLinksAcrossParagraphsAndInsideFields;
    procedure TestPictureBytesAndDisplaySize;
    procedure TestMergedCellsAndRange;
    procedure TestCoveredPlacesInRtf;
    procedure TestNestedTableStaysInTheOuterCell;
    procedure TestOpaqueBlocks;
    procedure TestNumberKindsAndFileMarkers;
    procedure TestCancelReleasesTheReadScope;
    procedure TestLazyParagraphsAreTemporary;
    procedure TestDocumentSettings;
    procedure TestBuilderMirror;
    procedure TestMirrorKeepsTheLinkAroundAPicture;
    procedure TestMirrorCopiesEveryPictureAsItIs;
    procedure TestFileMarkersAfterAnEditAndASave;
    procedure TestMirrorOfASelectedCell;
    procedure TestMirrorStartsAtTheSelectedNumber;
    procedure TestSpanAcrossEveryRow;
    procedure TestBuilderNarrowColumn;
    procedure TestRangeKeepsFullyCoveredRows;
    procedure TestRangeFromInsideATallSpan;
    procedure TestRangeListLookbackReleasesIntervals;
    procedure TestCancelDuringRangeListLookback;
  end;

implementation

uses
  tyControls.RichEdit.RtfRead, tyControls.RichEdit.Commands, tyControls.RichEdit,
  BGRABitmap, BGRABitmapTypes;

function TinyPng: TBytes;
var
  bmp: TBGRABitmap;
  stream: TBytesStream;
begin
  bmp := TBGRABitmap.Create(3, 2, BGRA(50, 90, 120, 255));
  stream := TBytesStream.Create;
  try
    bmp.SaveToStreamAs(stream, ifPng);
    Result := Copy(stream.Bytes, 0, stream.Size);
  finally
    stream.Free;
    bmp.Free;
  end;
end;

procedure TTrace.BeginDocument(const AInfo: TTyRichDocInfo);
begin
  Doc := AInfo;
  Events := '[';
  Markers := '';
  Cells := 0;
  NestedCells := 0;
  Opaques := nil;
end;

procedure TTrace.EndDocument;
begin
  Events := Events + ']';
end;

procedure TTrace.BeginParagraph(const APara: TTyRichParaInfo);
begin
  Para := APara;
  Events := Events + '(' + IntToStr(APara.Index) + ':';
  Markers := Markers + IntToStr(APara.ListNumber) + '=' + APara.ListMarker + '/';
end;

procedure TTrace.EndParagraph;
begin
  Events := Events + ')';
end;

procedure TTrace.Text(const S: string; const AChar: TTyRichCharInfo);
begin
  Ch := AChar;
  Events := Events + '{' + S + '}';
end;

procedure TTrace.LineBreak;
begin
  Events := Events + '|';
end;

procedure TTrace.Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo);
var
  stream: TMemoryStream;
  pic: TPicture;
begin
  Ch := AChar;
  Events := Events + '*';
  PicFormat := APicture.PictureFormat;
  PicWidth := APicture.WidthPt;
  PicHeight := APicture.HeightPt;
  stream := TMemoryStream.Create;
  pic := TPicture.Create;
  try
    APicture.SaveToStream(stream);
    SetLength(PicBytes, stream.Size);
    stream.Position := 0;
    if stream.Size > 0 then stream.ReadBuffer(PicBytes[0], stream.Size);
    APicture.AssignTo(pic);
    PicPixels := pic.Width;
  finally
    pic.Free;
    stream.Free;
  end;
end;

procedure TTrace.BeginLink(const AURL: string);
begin
  Events := Events + '<' + AURL + '>';
end;

procedure TTrace.EndLink;
begin
  Events := Events + '</>';
end;

procedure TTrace.BookmarkStart(const AName: string);
begin
  Events := Events + '+' + AName;
end;

procedure TTrace.BookmarkEnd(const AName: string);
begin
  Events := Events + '-' + AName;
end;

procedure TTrace.Opaque(const AInfo: TTyRichOpaqueInfo);
begin
  SetLength(Opaques, Length(Opaques) + 1);
  Opaques[High(Opaques)] := AInfo;
  Events := Events + '?' + AInfo.DisplayText;
end;

procedure TTrace.BeginTable(const ATable: TTyRichTableInfo);
begin
  Table := ATable;
  Events := Events + 'T';
end;

procedure TTrace.BeginRow(const ARow: TTyRichRowProps);
begin
  LastRow := ARow;
  Events := Events + 'R';
end;

procedure TTrace.BeginCell(const ACell: TTyRichCellInfo);
begin
  if Cells = 0 then FirstCell := ACell;
  Inc(Cells);
  if ACell.HoldsNestedTable then Inc(NestedCells);
  Events := Events + 'C' + IntToStr(ACell.ColSpan) + 'x' + IntToStr(ACell.RowSpan);
end;

procedure TTrace.EndCell;
begin
  Events := Events + 'c';
end;

procedure TTrace.EndRow;
begin
  Events := Events + 'r';
end;

procedure TTrace.EndTable;
begin
  Events := Events + 't';
end;

procedure TTyRichVisitorTest.SetUp;
begin
  B := TTyRichBuilder.Create;
  V := TTrace.Create;
end;

procedure TTyRichVisitorTest.TearDown;
begin
  FreeAndNil(C);
  FreeAndNil(D);
  FreeAndNil(V);
  FreeAndNil(B);
end;

procedure TTyRichVisitorTest.Build;
begin
  D := B.MakeDocument;
  C := TTyRichContent.Create(D);
end;

procedure TTyRichVisitorTest.Load(const ARtf: string);
var
  stream: TStringStream;
begin
  D := TTyRichDocument.Create;
  stream := TStringStream.Create(ARtf);
  try
    TyRichLoadRtf(D, stream);
  finally
    stream.Free;
  end;
  C := TTyRichContent.Create(D);
end;

procedure TTyRichVisitorTest.TestWalkInDocumentOrder;
begin
  B.Text('A'#9'B'#10'C').Paragraph.Bold.Text('D').Italic.Text('E');
  B.Paragraph.BookmarkStart('dest').Link('go', 'file#dest').BookmarkEnd('dest');
  B.Paragraph;
  Build;
  AssertEquals(4, C.ParagraphCount);
  C.Walk(V);
  AssertEquals('[(0:{A'#9'B}|{C})(1:{D}{E})(2:+dest<file#dest>{go}</>-dest)(3:)]', V.Events);
end;

procedure TTyRichVisitorTest.TestRangeCountsCharactersAndTakesWholeLinks;
begin
  B.Text('a中').Bold.Text('😀b').Link('hello', '#target').Text('end');
  B.Paragraph.Text('next');
  Build;
  C.WalkRange(1, 2, V);
  AssertEquals('[(0:{中}{😀})]', V.Events);
  C.WalkRange(6, 1, V);
  AssertEquals('[(0:<#target>{hello}</>)]', V.Events);
  C.WalkRange(3, 2, V);
  AssertEquals('[(0:{b}<#target>{hello}</>)]', V.Events);
  C.WalkRange(10, 2, V);
  AssertEquals('[(0:<#target>{hello}</>{e})]', V.Events);
  C.WalkRange(13, 4, V);
  AssertEquals('[(0:{d})(1:{ne})]', V.Events);
  C.WalkRange(1, 0, V);
  AssertEquals('[]', V.Events);
  C.WalkRange(17, High(Int64), V);
  AssertEquals('[(1:{xt})]', V.Events);
end;

procedure TTyRichVisitorTest.TestListsKeepTheirNumberInARange;
begin
  B.Numbered(0, 4).Text('a').Paragraph.Numbered(1).Text('b');
  B.Paragraph.Numbered(1).Text('c').Paragraph.Numbered.Text('d');
  B.Paragraph.Numbered(1).Text('e').Paragraph.Bullet(0, '+').Text('f');
  B.Paragraph.Numbered.Text('g').Paragraph.Numbered(0, 8).Text('h');
  B.Paragraph.Text('i').Paragraph.Numbered.Text('j');
  Build;
  C.Walk(V);
  AssertEquals('4=4./1=1./2=2./5=5./1=1./0=+/1=1./8=8./0=/1=1./', V.Markers);
  C.WalkRange(D.Text.ParaStart(2), 3, V);
  AssertEquals('2=2./5=5./', V.Markers);
end;

procedure TTyRichVisitorTest.TestCharacterAndParagraphFormats;
begin
  B.Align(paraJustify).Indent(12.5, -3, 5).Spacing(2, 1.25).LineSpacing(1.25);
  B.Tab(7.5, rtaRight, rtlDot).Shading(clYellow);
  B.Font('Arial', 14.5).Bold.Italic.Underline.StrikeOut.Superscript.Color(clRed);
  B.Highlight(clLime).Text('X');
  Build;
  C.Walk(V);
  AssertEquals('Arial', V.Ch.FontName);
  AssertEquals(14.5, V.Ch.SizePt, 0.001);
  AssertTrue(V.Ch.Bold and V.Ch.Italic and V.Ch.Underline and V.Ch.StrikeOut);
  AssertTrue(V.Ch.Superscript and not V.Ch.Subscript);
  AssertEquals(clRed, V.Ch.Color);
  AssertEquals(clLime, V.Ch.Highlight);
  AssertTrue(V.Para.Align = paraJustify);
  AssertEquals(12.5, V.Para.LeftPt, 0.001);
  AssertEquals(-3, V.Para.FirstPt, 0.001);
  AssertEquals(5, V.Para.RightPt, 0.001);
  AssertEquals(2, V.Para.SpaceBeforePt, 0.001);
  AssertEquals(1.25, V.Para.SpaceAfterPt, 0.001);
  AssertTrue(V.Para.LineSpacing = lsMultiple);
  AssertEquals(1.25, V.Para.LineSpacingValue, 0.001);
  AssertEquals(clYellow, V.Para.Shading);
  AssertEquals(1, V.Para.Tabs.Count);
  AssertEquals(7.5, V.Para.Tabs.Tabs[0].Offset, 0.001);
  AssertTrue(V.Para.Tabs.Tabs[0].Align = tabRight);
end;

procedure TTyRichVisitorTest.TestPropertiesLoadedFromRtf;
begin
  Load('{\rtf1\ansi\paperw11000\paperh13000\margl1210\margr1430' +
    '\pard\rtlpar\sl350\slmult0\protect\v\up5 hidden}');
  C.Walk(V);
  AssertEquals(11000, V.Doc.PaperWidthTwips);
  AssertEquals(13000, V.Doc.PaperHeightTwips);
  AssertEquals(1210, V.Doc.MarginLeftTwips);
  AssertEquals(1430, V.Doc.MarginRightTwips);
  AssertTrue(V.Para.RightToLeft);
  AssertTrue(V.Para.LineSpacing = lsAtLeast);
  AssertEquals(17.5, V.Para.LineSpacingValue, 0.001);
  AssertTrue(V.Ch.ProtectedText);
  AssertTrue(V.Ch.Hidden);
  AssertEquals(2.5, V.Ch.PositionPt, 0.001);
  AssertEquals(clDefault, V.Ch.Highlight);
end;

procedure TTyRichVisitorTest.TestLinksAcrossParagraphsAndInsideFields;
begin
  Load('{\rtf1\ansi Before{\field{\*\fldinst TOC}{\fldrslt ' +
    '{\field{\*\fldinst HYPERLINK "a b" \\o "tip" \\l "part"}' +
    '{\fldrslt one\par {\b two}}} rest}}after}');
  C.WalkRange(D.Text.ParaStart(1) + 1, 1, V);
  AssertEquals('[(0:<a b#part>{one})(1:{two}</>)]', V.Events);
end;

procedure TTyRichVisitorTest.TestPictureBytesAndDisplaySize;
var
  png: TBytes;
begin
  png := TinyPng;
  B.Text('a').Italic.PictureBytes(png, 18.5, 14.25).Text('b');
  Build;
  C.Walk(V);
  AssertEquals('[(0:{a}*{b})]', V.Events);
  C.WalkRange(1, 1, V);
  AssertEquals('[(0:*)]', V.Events);
  AssertTrue(V.Ch.Italic);
  AssertTrue(V.PicFormat = rpfPng);
  AssertEquals(18.5, V.PicWidth, 0.001);
  AssertEquals(14.25, V.PicHeight, 0.001);
  AssertEquals(3, V.PicPixels);
  AssertEquals(Length(png), Length(V.PicBytes));
  AssertTrue(CompareMem(@png[0], @V.PicBytes[0], Length(png)));
end;

procedure TTyRichVisitorTest.TestMergedCellsAndRange;
begin
  B.Text('before').Table([1000, 1500, 2000]).TableAlign(rraCenter, 200);
  B.Cell(2, 2).Shading(clAqua).CellPadding(40, 50, 60, 70).CellVAlign(rcvCenter);
  B.CellBorders([rcsLeft, rcsTop], rbsDouble, 30, clRed).Text('one').Paragraph.Text('two');
  B.Cell.Text('b').Row.Cell.Text('c');
  B.Row(600, True).Cell.Text('d').Cell.Text('e').Cell.Text('f').EndTable.Text('after');
  Build;
  C.Walk(V);
  AssertEquals('[(0:{before})TRC2x2(1:{one})(2:{two})cC1x1(3:{b})cr' +
    'RC1x1(5:{c})crRC1x1(6:{d})cC1x1(7:{e})cC1x1(8:{f})crt(9:{after})]', V.Events);
  AssertEquals(6, V.Cells);
  AssertTrue(V.Table.Align = rraCenter);
  AssertEquals(200, V.Table.IndentTwips);
  AssertEquals(3, Length(V.Table.ColWidthsTwips));
  AssertEquals(1000, V.Table.ColWidthsTwips[0]);
  AssertEquals(1500, V.Table.ColWidthsTwips[1]);
  AssertEquals(2000, V.Table.ColWidthsTwips[2]);
  AssertEquals(-600, V.LastRow.HeightTwips);
  AssertEquals(2500, V.FirstCell.WidthTwips);
  AssertEquals(2500, V.FirstCell.Props.WidthTwips);
  AssertEquals(clAqua, V.FirstCell.Props.Shading);
  AssertEquals(70, V.FirstCell.Props.Pad[rcsBottom]);
  AssertTrue(V.FirstCell.Props.VAlign = rcvCenter);
  AssertTrue(V.FirstCell.Props.Borders[rcsLeft].Style = rbsDouble);
  AssertEquals(clRed, V.FirstCell.Props.Borders[rcsLeft].Color);
  AssertEquals('outer bottom', Ord(rbsSingle), Ord(V.FirstCell.Props.Borders[rcsBottom].Style));
  C.WalkRange(D.Text.ParaStart(2) + 1, 1, V);
  AssertEquals('[TRC2x2(1:{one})(2:{two})crt]', V.Events);
  // The empty cell continuing the vertical merge belongs to its owner,
  // even when the intervening cell is outside the selection.
  C.WalkRange(D.Text.ParaStart(4), 1, V);
  AssertEquals('[TRC2x2(1:{one})(2:{two})crt]', V.Events);
  C.WalkRange(D.Text.ParaStart(4), 2, V);
  AssertEquals('[TRC2x2(1:{one})(2:{two})crRC1x1(5:{c})crt]', V.Events);
end;

procedure TTyRichVisitorTest.TestCoveredPlacesInRtf;
begin
  Load('{\rtf1\ansi\trowd\clmgf\cellx1000\clmrg\clbrdrr\brdrdb\brdrw20\cellx3000\cellx4000' +
    '\pard\intbl abc\cell \cell def\cell\row\pard tail}');
  C.Walk(V);
  AssertEquals('[TRC2x1(0:{abc})cC1x1(2:{def})crt(3:{tail})]', V.Events);
  AssertEquals(3000, V.FirstCell.WidthTwips);
  AssertEquals('outer right', Ord(rbsDouble), Ord(V.FirstCell.Props.Borders[rcsRight].Style));
  C.WalkRange(D.Text.ParaStart(1), 1, V);
  AssertEquals('[TRC2x1(0:{abc})crt]', V.Events);
end;

procedure TTyRichVisitorTest.TestNestedTableStaysInTheOuterCell;
begin
  Load('{\rtf1 \trowd\cellx1000\cellx2000\pard\intbl a\cell \pard\intbl\itap2 x' +
    '\nestcell{\*\nesttableprops\trowd\cellx500\nestrow}{\nonesttables\par}' +
    '\pard\intbl\cell\row\pard b\par}');
  C.Walk(V);
  AssertEquals('two outer cells', 2, V.Cells);
  AssertEquals('the row holds the nested table', 2, V.NestedCells);
  AssertTrue('inner text', Pos('{x}', V.Events) > 0);
  AssertTrue('no inner table', Pos('T', Copy(V.Events, 3, MaxInt)) = 0);
end;

procedure TTyRichVisitorTest.TestOpaqueBlocks;
begin
  Load('{\rtf1\ansi a{\footnote Note}{\*\annotation Comment}{\shp}{\mmath}' +
    '{\object{\result{\pict\pngblip\picw1\pich1 89504E47}}}' +
    '{\field{\*\fldinst X}{\fldrslt result\sect}}{\*\custom stuff}b}');
  C.Walk(V);
  AssertEquals('[(0:{a}??????result?{b})]', V.Events);
  AssertEquals(7, Length(V.Opaques));
  AssertTrue(V.Opaques[0].Kind = rokFootnote);
  AssertTrue(V.Opaques[1].Kind = rokAnnotation);
  AssertTrue(V.Opaques[2].Kind = rokShape);
  AssertTrue(V.Opaques[3].Kind = rokEquation);
  AssertTrue(V.Opaques[4].Kind = rokObject);
  AssertTrue(V.Opaques[4].HasPicture);
  AssertTrue(V.Opaques[5].Kind = rokField);
  AssertEquals('result', V.Opaques[5].DisplayText);
  AssertFalse(V.Opaques[5].HasPicture);
  AssertTrue(V.Opaques[6].Kind = rokOther);
end;

procedure TTyRichVisitorTest.TestNumberKindsAndFileMarkers;
begin
  B.Numbered(lkLowerAlpha, 0, 2).Text('a').Paragraph.Numbered(lkUpperRoman, 1, 4);
  B.Text('b').Paragraph.Numbered(lkLowerAlpha).Text('c');
  Build;
  C.Walk(V);
  AssertEquals('2=b./4=IV./3=c./', V.Markers);
  FreeAndNil(C);
  FreeAndNil(D);
  Load('{\rtf1\ansi\pard{\*\pn\pnlvlbody\pndec\pnstart3}{\pntext 3)\tab}item}');
  C.Walk(V);
  AssertEquals('3=3)/', V.Markers);
end;

function TTyRichVisitorTest.Progress(ADone, ATotal: Int64): Boolean;
begin
  AssertTrue('document locked in progress', D.Saving);
  AssertTrue('monotone progress', (ADone >= FDone) and (ADone <= ATotal));
  FDone := ADone;
  FTotal := ATotal;
  Result := ADone < FCancelAt;
end;

procedure TTyRichVisitorTest.TestCancelReleasesTheReadScope;
begin
  Load('{\rtf1\ansi\b first\par second\par third}');
  C.OnProgress := @Progress;
  FCancelAt := 1;
  try
    C.Walk(V);
    Fail('cancellation must leave the walk by EAbort');
  except
    on EAbort do ;
  end;
  AssertEquals(3, FTotal);
  AssertEquals(1, FDone);
  AssertFalse(D.Saving);
  AssertTrue('released after cancellation', D.Execute(TTyRichInsertText.Create(0, 'x')));
  C.OnProgress := nil;
  C.Walk(V);
  AssertEquals('[(0:{xfirst})(1:{second})(2:{third})]', V.Events);
end;

procedure TTyRichVisitorTest.TestLazyParagraphsAreTemporary;
var
  i: Integer;
begin
  Load('{\rtf1\ansi \b first\par \i second\par \ul third}');
  for i := 0 to C.ParagraphCount - 1 do AssertNull('lazy before', D.Text.ParaData[i]);
  C.Walk(V);
  AssertEquals('[(0:{first})(1:{second})(2:{third})]', V.Events);
  for i := 0 to C.ParagraphCount - 1 do AssertNull('still lazy', D.Text.ParaData[i]);
  AssertTrue(V.Ch.Bold and V.Ch.Italic and V.Ch.Underline);
end;

procedure TTyRichVisitorTest.TestDocumentSettings;
var
  dest: TTyRichBuilder;
  mirror: TTyRichBuilderVisitor;
begin
  B.DefaultFont('Cambria', 11.5).PageSetup(13000, 17000, 900, 1100).DocumentColor(clAqua);
  B.Text('default font');
  Build;
  C.Walk(V);
  AssertEquals('Cambria', V.Doc.DefaultFontName);
  AssertEquals(11.5, V.Doc.DefaultSizePt, 0.001);
  AssertEquals(clAqua, V.Doc.DocumentColor);
  dest := TTyRichBuilder.Create;
  mirror := TTyRichBuilderVisitor.Create(dest);
  try
    C.Walk(mirror);
    AssertTrue(dest.HasPageSetup and dest.HasDefaultFont and dest.HasDocumentColor);
    AssertEquals(13000, dest.PaperWidth);
    AssertEquals(17000, dest.PaperHeight);
    AssertEquals(900, dest.MarginLeft);
    AssertEquals(1100, dest.MarginRight);
    AssertEquals(clAqua, dest.DocumentColorValue);
    AssertEquals('Cambria', dest.DefaultCharFormat.FontName);
    AssertEquals(23, dest.DefaultCharFormat.SizeHalfPt);
  finally
    mirror.Free;
    dest.Free;
  end;
end;

function Saved(ARich: TTyRichEdit): RawByteString;
var
  stream: TMemoryStream;
begin
  stream := TMemoryStream.Create;
  try
    ARich.SaveToStream(stream, rfRtf);
    SetString(Result, PAnsiChar(stream.Memory), stream.Size);
  finally
    stream.Free;
  end;
end;

procedure TTyRichVisitorTest.TestBuilderMirror;
var
  src, back: TTyRichEdit;
  dest: TTyRichBuilder;
  mirror: TTyRichBuilderVisitor;
  first, second: RawByteString;
  k: Integer;
begin
  B.DefaultFont('Cambria', 11.5).PageSetup(13000, 17000, 900, 1100).DocumentColor(clAqua);
  B.Bookmark('top').Align(paraCenter).Bold.Font('Arial', 15).Text('Title');
  B.Paragraph.Reset.Indent(12, -3.5, 4).Spacing(2, 3).LineSpacing(1.25);
  B.Tab(18, rtaDecimal, rtlDot).Tab(40, rtaRight, rtlHyphen).Shading(clYellow);
  B.Italic.Underline.Color(clRed).Highlight(clLime).Text('a'#9'b').StrikeOut.Text(#10);
  B.Superscript.Text('2').Subscript.Text('x').Reset.Link('go'#10'back', '#top');
  B.Paragraph.BookmarkStart('range').RightToLeft.LineSpacingAtLeast(13).Text('abc');
  B.Paragraph.Numbered(lkUpperRoman, 0, 4).Text('four').Paragraph.Bullet(1, '+').Text('inner');
  B.Paragraph.Numbered(lkUpperRoman).Text('five').BookmarkEnd('range');
  B.Paragraph.LineSpacingExact(18).PictureBytes(TinyPng, 21.5, 14.5);
  B.Table([1000, 1500, 2000]).TableAlign(rraRight, 200);
  B.Cell(2, 2).Shading(clAqua).CellPadding(40, 50, 60, 70).CellVAlign(rcvCenter);
  B.CellBorders([rcsLeft, rcsTop], rbsDouble, 30, clRed).Text('one').Paragraph.Text('two');
  B.Cell.Bold.Text('b').Row(900, True).Cell.Reset.Text('c');
  B.Row(650).Cell.Text('d').Cell.Text('e').Cell.Text('f').EndTable;
  B.Paragraph.Text('after').Paragraph.Paragraph.Text('last').Paragraph;
  src := TTyRichEdit.Create(nil);
  back := TTyRichEdit.Create(nil);
  dest := TTyRichBuilder.Create;
  mirror := TTyRichBuilderVisitor.Create(dest);
  try
    src.SetContent(B);
    first := Saved(src);
    src.WalkContent(mirror);
    back.SetContent(dest);
    second := Saved(back);
    AssertTrue('nonempty RTF', Length(first) > 100);
    if first <> second then
    begin
      k := 1;
      while (k <= Length(first)) and (k <= Length(second)) and (first[k] = second[k]) do Inc(k);
      Fail(Format('RTF differs at byte %d: "%s" / "%s"', [k, Copy(first, k, 100),
        Copy(second, k, 100)]));
    end;
  finally
    mirror.Free;
    dest.Free;
    back.Free;
    src.Free;
  end;
end;

{ A link over a picture and text in two formats, in a paragraph and across two: the mirror
  writes the same RTF (one field per link part, the picture in its result). }
procedure TTyRichVisitorTest.TestMirrorKeepsTheLinkAroundAPicture;
var
  src, back: TTyRichEdit;
  dest: TTyRichBuilder;
  mirror: TTyRichBuilderVisitor;
  first, second: RawByteString;
  k: Integer;
begin
  B.Text('a ').LinkStart('http://x.test/').PictureBytes(TinyPng, 21.5, 14.5).Text(' badge')
    .Bold.Text(' bold').LinkEnd.Text(' z');
  src := TTyRichEdit.Create(nil);
  back := TTyRichEdit.Create(nil);
  dest := TTyRichBuilder.Create;
  mirror := TTyRichBuilderVisitor.Create(dest);
  try
    src.SetContent(B);
    first := Saved(src);
    AssertTrue('the picture inside the field result',
      Pos('\pict', Copy(first, Pos('\fldrslt', first), MaxInt)) > 0);
    src.WalkContent(mirror);
    back.SetContent(dest);
    second := Saved(back);
    if first <> second then
    begin
      k := 1;
      while (k <= Length(first)) and (k <= Length(second)) and (first[k] = second[k]) do Inc(k);
      Fail(Format('RTF differs at byte %d: "%s" / "%s"', [k, Copy(first, k, 100),
        Copy(second, k, 100)]));
    end;
  finally
    mirror.Free;
    dest.Free;
    back.Free;
    src.Free;
  end;
end;

type
  // Every picture's format, display size and bytes, in document order.
  TPictures = class(TTyRichVisitor)
    Value: string;
    procedure Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo); override;
  end;

procedure TPictures.Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo);
var
  stream: TStringStream;
begin
  stream := TStringStream.Create('');
  try
    APicture.SaveToStream(stream);
    Value := Value + Format('[%d %gx%g %d:', [Ord(APicture.PictureFormat), APicture.WidthPt,
      APicture.HeightPt, stream.Size]) + stream.DataString + ']';
  finally
    stream.Free;
  end;
end;

function TinyBmp: TBytes;
var
  bmp: TBGRABitmap;
  stream: TBytesStream;
begin
  bmp := TBGRABitmap.Create(3, 2, BGRA(50, 90, 120, 255));
  stream := TBytesStream.Create;
  try
    bmp.SaveToStreamAs(stream, ifBmp);
    Result := Copy(stream.Bytes, 0, stream.Size);
  finally
    stream.Free;
    bmp.Free;
  end;
end;

function HexOf(const ABytes: TBytes): string;
var
  b: Byte;
begin
  Result := '';
  for b in ABytes do Result := Result + LowerCase(IntToHex(b, 2));
end;

{ A-I4: the builder visitor copies a picture's bytes as they are, whatever its format: a BMP
  is not re-encoded, a metafile the control draws as a placeholder does not raise. }
procedure TTyRichVisitorTest.TestMirrorCopiesEveryPictureAsItIs;

  procedure Check(const AWhat, APict: string);
  var
    src: TTyRichEdit;
    dest: TTyRichBuilder;
    mirror: TTyRichBuilderVisitor;
    stream: TStringStream;
    before, after: TPictures;
    doc: TTyRichDocument;
    content: TTyRichContent;
  begin
    src := TTyRichEdit.Create(nil);
    dest := TTyRichBuilder.Create;
    mirror := TTyRichBuilderVisitor.Create(dest);
    before := TPictures.Create;
    after := TPictures.Create;
    doc := nil;
    content := nil;
    stream := TStringStream.Create('{\rtf1\ansi a' + APict + 'b\par}');
    try
      src.LoadFromStream(stream, rfRtf);
      src.WalkContent(before);
      AssertTrue(AWhat + ': one picture', Pos('[', before.Value) = 1);
      src.WalkContent(mirror);
      doc := dest.MakeDocument;
      content := TTyRichContent.Create(doc);
      content.Walk(after);
      AssertTrue(AWhat + ': format, size and bytes kept', before.Value = after.Value);
    finally
      content.Free;
      doc.Free;
      stream.Free;
      after.Free;
      before.Free;
      mirror.Free;
      dest.Free;
      src.Free;
    end;
  end;

begin
  Check('BMP', '{\pict\wbitmap0\picw3\pich2\picwgoal45\pichgoal30 ' + HexOf(TinyBmp) + '}');
  // not a metafile anything here draws: shown as a placeholder
  Check('EMF', '{\pict\emfblip\picw100\pich100\picwgoal600\pichgoal600 ' +
    '0100000084000000deadbeefdeadbeefcafebabecafebabe0e000000140000000000000010000000}');
  Check('WMF', '{\pict\wmetafile8\picw100\pich100\picwgoal600\pichgoal600 ' +
    '010009000003deadbeef0000cafebabe00000300000000000000}');
end;

{ A-M4: ListMarker is the file's marker only while the control would show it. Deleting the
  first item of "1. 2. 3." renumbers the rest; a save does not bring the old markers back. }
procedure TTyRichVisitorTest.TestFileMarkersAfterAnEditAndASave;
var
  rich: TTyRichEdit;
  stream: TStringStream;
  path: string;
  g: TGUID;

  function Markers: string;
  begin
    V.Markers := '';
    rich.WalkContent(V);
    Result := V.Markers;
  end;

begin
  rich := TTyRichEdit.Create(nil);
  { as WordPad writes a list (the paragraphs after the first keep its \pn), with markers of the
    file's own that differ from the control's ("1)" where the control makes "1.") }
  stream := TStringStream.Create('{\rtf1\ansi' +
    '\pard{\pntext 1)\tab}{\*\pn\pnlvlbody\pnindent0\pnstart1\pndec{\pntxta.}}' +
    '\fi-360\li720 one\par{\pntext 2)\tab}two\par{\pntext 3)\tab}three}');
  CreateGUID(g);
  path := IncludeTrailingPathDelimiter(GetTempDir(False)) + GUIDToString(g) + '.rtf';
  try
    rich.LoadFromStream(stream, rfRtf);
    AssertEquals('the file''s markers', '1=1)/2=2)/3=3)/', Markers);
    rich.SelStart := 0;
    rich.SelLength := Length('one') + 1;
    rich.SelText := '';
    AssertEquals('two', rich.Lines[0]);
    AssertEquals('renumbered after the edit', '1=1./2=2./', Markers);
    rich.SaveToFile(path);
    AssertFalse(rich.Modified);
    AssertEquals('still after the save', '1=1./2=2./', Markers);
  finally
    stream.Free;
    rich.Free;
    DeleteFile(path);
  end;
end;

procedure TTyRichVisitorTest.TestMirrorOfASelectedCell;
var
  dest: TTyRichBuilder;
  mirror: TTyRichBuilderVisitor;
  doc: TTyRichDocument;
begin
  B.Table([1000, 1500, 2000]).Cell.Text('left').Cell(2, 2).Text('middle');
  B.Row.Cell.Text('other').Row.Cell.Cell.Cell.EndTable;
  Build;
  dest := TTyRichBuilder.Create;
  mirror := TTyRichBuilderVisitor.Create(dest);
  try
    C.WalkRange(D.Text.ParaStart(1) + 1, 1, mirror);
    doc := dest.MakeDocument;
    try
      AssertEquals('middle', Trim(doc.Text.GetText(0, doc.Text.Length)));
      AssertTrue('table', doc.TableAt(0) <> nil);
    finally
      doc.Free;
    end;
  finally
    mirror.Free;
    dest.Free;
  end;
end;

procedure TTyRichVisitorTest.TestMirrorStartsAtTheSelectedNumber;
var
  dest: TTyRichBuilder;
  mirror: TTyRichBuilderVisitor;
  doc: TTyRichDocument;
  content: TTyRichContent;
begin
  B.Numbered(0, 7).Text('a').Paragraph.Numbered.Text('b');
  B.Paragraph.Numbered.Text('c');
  Build;
  dest := TTyRichBuilder.Create;
  mirror := TTyRichBuilderVisitor.Create(dest);
  try
    C.WalkRange(D.Text.ParaStart(1), 3, mirror);
    doc := dest.MakeDocument;
    try
      content := TTyRichContent.Create(doc);
      try
        content.Walk(V);
        AssertEquals('8=8./9=9./', V.Markers);
      finally
        content.Free;
      end;
    finally
      doc.Free;
    end;
  finally
    mirror.Free;
    dest.Free;
  end;
end;

procedure TTyRichVisitorTest.TestSpanAcrossEveryRow;
begin
  B.Table([1200, 1800]).TableAlign(rraCenter, 150).Cell(2, 2).Text('span').Row.EndTable;
  Build;
  C.Walk(V);
  AssertEquals('the builder columns are still known', 2, D.TableAt(0).ColBoundaryCount);
  AssertEquals(2, Length(V.Table.ColWidthsTwips));
  AssertEquals(1200, V.Table.ColWidthsTwips[0]);
  AssertEquals(1800, V.Table.ColWidthsTwips[1]);
  AssertEquals(3000, V.FirstCell.WidthTwips);
  AssertEquals('[TRC2x2(0:{span})crRrt(2:)]', V.Events);
end;

procedure TTyRichVisitorTest.TestBuilderNarrowColumn;
begin
  B.Table([10, 2000]).Cell.Text('a').Cell.Text('b').EndTable;
  Build;
  C.Walk(V);
  AssertEquals('each real cell has a column', 2, Length(V.Table.ColWidthsTwips));
  AssertEquals(10, V.Table.ColWidthsTwips[0]);
  AssertEquals(10, V.FirstCell.WidthTwips);
  AssertEquals('[TRC1x1(0:{a})cC1x1(1:{b})crt(2:)]', V.Events);
end;

procedure TTyRichVisitorTest.TestRangeKeepsFullyCoveredRows;
var
  dest: TTyRichBuilder;
  mirror: TTyRichBuilderVisitor;
  doc: TTyRichDocument;
  len: TTyRichPos;
begin
  B.Table([1200, 1800]).Cell(2, 2).Text('span').Row(500, True);
  B.Row(700).Cell.Text('a').Cell.Text('b').EndTable.Text('outside');
  Build;
  len := D.Text.ParaStart(3) + 1;
  C.WalkRange(0, len, V);
  AssertEquals('[TRC2x2(0:{span})crRrRC1x1(2:{a})cC1x1(3:{b})crt]', V.Events);
  dest := TTyRichBuilder.Create;
  mirror := TTyRichBuilderVisitor.Create(dest);
  try
    C.WalkRange(0, len, mirror);
    doc := dest.MakeDocument;
    try
      AssertEquals(3, doc.TableAt(0).RowCount);
      AssertEquals(-500, doc.RowProps(0, 1).HeightTwips);
      AssertEquals(700, doc.RowProps(0, 2).HeightTwips);
      AssertEquals('a', doc.Text.GetText(doc.Text.ParaStart(2), 1));
    finally
      doc.Free;
    end;
  finally
    mirror.Free;
    dest.Free;
  end;
end;

procedure TTyRichVisitorTest.TestRangeFromInsideATallSpan;
var
  start: TTyRichPos;
begin
  B.Table([1500]).Cell(1, 3).Text('span').Row.Row.Row.Cell.Text('after').EndTable;
  Build;
  start := D.Text.ParaStart(2);
  C.WalkRange(start, D.Text.ParaStart(3) + 1 - start, V);
  AssertEquals('[TRC1x3(0:{span})crRrRrRC1x1(3:{after})crt]', V.Events);
end;

procedure TTyRichVisitorTest.LoadLongList;
var
  i: Integer;
  items: string;
begin
  // More intervals than the loader can keep. A bookmark in the last item
  // must survive eviction of the interval the walk started in.
  items := '\pard{\*\pn\pnlvlbody\pndec\pnstart7}' + StringOfChar('x', 320) + '\par';
  for i := 1 to 11 do items := items + items;
  Load('{\rtf1\ansi ' + items +
    '\pard{\*\pn\pnlvlbody\pndec\pnstart7}{\*\bkmkstart here}end{\*\bkmkend here}}');
  AssertEquals(2049, C.ParagraphCount);
  AssertTrue(TyRichRtfLoadOf(D).IntervalCount > 8);
  TyRichRtfLoadOf(D).MaxResidentIntervals := 2;
  FProbes := 0;
  FCancelProbe := 0;
  C.OnProgress := @ListProgress;
end;

function TTyRichVisitorTest.ListProgress(ADone, ATotal: Int64): Boolean;
var
  reader: TTyRtfLoad;
begin
  reader := TyRichRtfLoadOf(D);
  AssertTrue('trim between reads', reader.ResidentIntervals <= reader.MaxResidentIntervals);
  AssertEquals('only one item selected', 1, ATotal);
  if ADone = 0 then Inc(FProbes);
  Result := FProbes <> FCancelProbe;
end;

procedure TTyRichVisitorTest.TestRangeListLookbackReleasesIntervals;
begin
  LoadLongList;
  C.WalkRange(D.Text.ParaStart(2048), 5, V);
  AssertEquals('[(2048:+here{end}-here)]', V.Events);
  AssertEquals(2055, V.Para.ListNumber);
  AssertTrue('progress during lookback', FProbes > 1);
end;

procedure TTyRichVisitorTest.TestCancelDuringRangeListLookback;
var
  reader: TTyRtfLoad;
begin
  LoadLongList;
  reader := TyRichRtfLoadOf(D);
  FCancelProbe := 2;
  try
    C.WalkRange(D.Text.ParaStart(2048), 5, V);
    Fail('must poll for cancellation before visiting the last item');
  except
    on EAbort do ;
  end;
  AssertEquals('no paragraph delivered', '[', V.Events);
  AssertTrue('stopped before scanning all the list', reader.ParseCount < reader.IntervalCount);
  AssertFalse('save scope released', D.Saving);
end;

initialization
  RegisterTest(TTyRichVisitorTest);
end.
