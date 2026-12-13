unit uhtmlwrite;

{ Standalone HTML5 export using only the public visitor. Text arrives as UTF-8.
  Heading sizes and the two code conventions match umarkdown. }

{$mode objfpc}{$H+}

interface

uses
  Classes, tyControls.RichEdit.Visitor;

function SafeHTMLURL(const S: string): Boolean;
procedure WriteRichHTML(ASource: TTyRichContent; AStream: TStream);

implementation

uses
  SysUtils, StrUtils, Graphics, Base64, tyControls.RichEdit.Model,
  tyControls.RichEdit.Attrs, tyControls.RichEdit.RowFormat, tyControls.RichEdit.TableProps,
  urichmarkup;

type
  THTMLWriter = class(TTyRichVisitor)
  private
    FOutput: TStream;
    FBlock, FPending, FURL: string;
    FLinkOpen: Boolean;
    FLinkDepth, FDepth: Integer;
    FLists: array[1..CTyMaxListLevel + 1] of record
      Kind: TTyListKind;
      Level, Number: Integer;
    end;
    procedure Put(const S: string);
    procedure CloseList;
    procedure CloseLists;
    procedure ListItem(const P: TTyRichParaInfo);
    procedure OpenBlock;
    procedure OpenAnchor;
    procedure CloseAnchor;
  public
    procedure BeginDocument(const AInfo: TTyRichDocInfo); override;
    procedure EndDocument; override;
    procedure BeginParagraph(const APara: TTyRichParaInfo); override;
    procedure EndParagraph; override;
    procedure Text(const S: string; const AChar: TTyRichCharInfo); override;
    procedure LineBreak; override;
    procedure BeginLink(const AURL: string); override;
    procedure EndLink; override;
    procedure BookmarkStart(const AName: string); override;
    procedure Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo); override;
    procedure Opaque(const AInfo: TTyRichOpaqueInfo); override;
    procedure BeginTable(const ATable: tyControls.RichEdit.Visitor.TTyRichTableInfo); override;
    procedure BeginRow(const ARow: TTyRichRowProps); override;
    procedure BeginCell(const ACell: TTyRichCellInfo); override;
    procedure EndCell; override;
    procedure EndRow; override;
    procedure EndTable; override;
  end;

function Escape(const S: string): string;
begin
  Result := StringsReplace(S, ['&', '<', '>', '"', ''''],
    ['&amp;', '&lt;', '&gt;', '&quot;', '&#39;'], [rfReplaceAll]);
end;

function Style(const CSS: string): string;
begin
  if CSS = '' then Exit('');
  Result := ' style="' + Escape(CSS) + '"';
end;

function Number(Value: Double): string;
var
  fmt: TFormatSettings;
begin
  fmt := DefaultFormatSettings;
  fmt.DecimalSeparator := '.';
  Result := FormatFloat('0.####', Value, fmt);
end;

function Pt(Value: Double): string;
begin
  Result := Number(Value) + 'pt';
end;

function RGBHex(C: TColor): string;
begin
  if (C = clDefault) or (C = clNone) then C := clBlack;
  C := ColorToRGB(C);
  Result := '#' + IntToHex(Red(C), 2) + IntToHex(Green(C), 2) + IntToHex(Blue(C), 2);
end;

function ColorCSS(const Prop: string; C: TColor): string;
begin
  if (C = clDefault) or (C = clNone) then Exit('');
  Result := Prop + ': ' + RGBHex(C) + ';';
end;

function FontCSS(const Name: string; Size: Double): string;
var
  c: Char;
begin
  Result := '';
  if Size > 0 then Result := 'font-size: ' + Pt(Size) + ';';
  // Keep a family name a single quoted CSS string, even for imported fonts.
  if Name = '' then Exit;
  for c in Name do
    if c in [#0..#31, '''', '"', '\', ';'] then Exit;
  Result := Result + 'font-family: ''' + Name + ''';';
end;

function SafeHTMLURL(const S: string): Boolean;
var
  c: Char;
begin
  if (S = '') or (S = '#') or (S[1] = ' ') or StartsStr('//', S) then Exit(False);
  for c in S do
    if c in [#0..#31, #127, '\'] then Exit(False);
  for c in S do
    case c of
      '/', '?', '#': Exit(True);
      ':': Exit(StartsText('https://', S) or StartsText('http://', S) or
        StartsText('mailto:', S));
    end;
  Result := True;
end;

procedure THTMLWriter.Put(const S: string);
begin
  if S <> '' then FOutput.WriteBuffer(S[1], Length(S));
end;

procedure THTMLWriter.BeginDocument(const AInfo: TTyRichDocInfo);
begin
  Put('<!DOCTYPE html>'#10'<html><head><meta charset="utf-8"><title>RichEdit</title>' +
    '<style>p{margin:0;min-height:1lh}</style>' +
    '</head>'#10'<body' + Style(FontCSS(AInfo.DefaultFontName, AInfo.DefaultSizePt) +
    ColorCSS('background-color', AInfo.DocumentColor)) + '>'#10);
end;

procedure THTMLWriter.EndDocument;
begin
  CloseLists;
  Put('</body></html>'#10);
end;

procedure THTMLWriter.CloseList;
begin
  if FLists[FDepth].Kind = lkBullet then Put('</li></ul>')
  else Put('</li></ol>');
  Dec(FDepth);
end;

procedure THTMLWriter.CloseLists;
begin
  while FDepth > 0 do CloseList;
end;

{ Leave each li open until its siblings are known. An increase in level
  always nests inside the previous item, even if the source skipped a level. }
procedure THTMLWriter.ListItem(const P: TTyRichParaInfo);
const
  Marker: array[TTyListKind] of string = ('', '', '', 'a', 'A', 'i', 'I');
var
  attrs: string;
begin
  while (FDepth > 0) and (FLists[FDepth].Level > P.ListLevel) do CloseList;
  if (FDepth > 0) and (FLists[FDepth].Level = P.ListLevel) then
  begin
    if (FLists[FDepth].Kind = P.ListKind) and ((P.ListKind = lkBullet) or
       (Int64(FLists[FDepth].Number) + 1 = P.ListNumber)) then
    begin
      Put('</li>');
      FLists[FDepth].Number := P.ListNumber;
      Exit;
    end;
    CloseList;
  end;
  Inc(FDepth);
  FLists[FDepth].Level := P.ListLevel;
  FLists[FDepth].Kind := P.ListKind;
  FLists[FDepth].Number := P.ListNumber;
  if P.ListKind = lkBullet then Put('<ul>')
  else
  begin
    attrs := '';
    if P.ListNumber > 1 then attrs := ' start="' + IntToStr(P.ListNumber) + '"';
    if Marker[P.ListKind] <> '' then attrs := attrs + ' type="' + Marker[P.ListKind] + '"';
    Put('<ol' + attrs + '>');
  end;
end;

procedure THTMLWriter.BeginParagraph(const APara: TTyRichParaInfo);
const
  AlignName: array[TTyParaAlign] of string = ('left', 'center', 'right', 'justify');
var
  css, attrs: string;
  i: Integer;
begin
  css := 'white-space: pre-wrap;' + ColorCSS('background-color', APara.Shading);
  attrs := '';
  if APara.ListKind <> lkNone then
  begin
    ListItem(APara);
    FBlock := 'li';
  end
  else
  begin
    CloseLists;
    FBlock := 'p';
    if (APara.Shading = CodeShade) and SameText(CurrentChar.FontName, CodeFont) then
      FBlock := 'pre'
    else if CurrentChar.Bold then
      for i := Low(HeadingSize) to High(HeadingSize) do
        if CurrentChar.SizePt = HeadingSize[i] then FBlock := 'h' + IntToStr(i);
    if APara.LeftPt <> 0 then css := css + 'margin-left: ' + Pt(APara.LeftPt) + ';';
    if APara.FirstPt <> 0 then css := css + 'text-indent: ' + Pt(APara.FirstPt) + ';';
  end;
  if APara.RightToLeft then attrs := ' dir="rtl"';
  if (APara.Align <> paraLeft) or APara.RightToLeft then
    css := css + 'text-align: ' + AlignName[APara.Align] + ';';
  if APara.RightPt <> 0 then css := css + 'margin-right: ' + Pt(APara.RightPt) + ';';
  if APara.SpaceBeforePt <> 0 then css := css + 'margin-top: ' + Pt(APara.SpaceBeforePt) + ';';
  if APara.SpaceAfterPt <> 0 then css := css + 'margin-bottom: ' + Pt(APara.SpaceAfterPt) + ';';
  if APara.LineSpacing in [lsExact, lsAtLeast] then
    css := css + 'line-height: ' + Pt(APara.LineSpacingValue) + ';'
  else if APara.LineSpacing <> lsSingle then
    css := css + 'line-height: ' + Number(APara.LineSpacingValue) + ';';
  FPending := attrs + Style(css) + '>';
end;

procedure THTMLWriter.OpenBlock;
begin
  if FPending = '' then Exit;
  Put('<' + FBlock + FPending);
  FPending := '';
  if FBlock = 'pre' then Put('<code>');
end;

procedure THTMLWriter.EndParagraph;
begin
  // Empty paragraphs can inherit the preceding heading's character format.
  if (FPending <> '') and (FBlock[1] = 'h') then FBlock := 'p';
  OpenBlock;
  CloseAnchor;
  if FBlock = 'pre' then Put('</code>');
  if FBlock <> 'li' then Put('</' + FBlock + '>'#10);
end;

procedure THTMLWriter.Text(const S: string; const AChar: TTyRichCharInfo);
var
  css, closing: string;

  procedure Mark(const Tag: string);
  begin
    Put('<' + Tag + '>');
    closing := '</' + Tag + '>' + closing;
  end;

begin
  if S = '' then Exit;
  OpenAnchor;
  closing := '';
  css := FontCSS(AChar.FontName, AChar.SizePt) + ColorCSS('color', AChar.Color) +
    ColorCSS('background-color', AChar.Highlight);
  if AChar.Hidden then css := css + 'display: none;';
  if AChar.PositionPt <> 0 then css := css + 'vertical-align: ' + Pt(AChar.PositionPt) + ';';
  if css <> '' then
  begin
    Put('<span' + Style(css) + '>');
    closing := '</span>';
  end;
  if AChar.Bold then Mark('strong');
  if AChar.Italic then Mark('em');
  if AChar.Underline then Mark('u');
  if AChar.StrikeOut then Mark('s');
  if AChar.Superscript then Mark('sup');
  if AChar.Subscript then Mark('sub');
  if (FBlock <> 'pre') and (AChar.Highlight = CodeShade) and
     SameText(AChar.FontName, CodeFont) then Mark('code');
  Put(Escape(S) + closing);
end;

procedure THTMLWriter.LineBreak;
begin
  OpenAnchor;
  Put('<br>');
end;

{ A field can span paragraphs. Reopen only when there is content,
  and keep the outer target if fields are nested. }
procedure THTMLWriter.BeginLink(const AURL: string);
begin
  Inc(FLinkDepth);
  if (FLinkDepth = 1) and SafeHTMLURL(AURL) then FURL := AURL;
end;

procedure THTMLWriter.OpenAnchor;
begin
  OpenBlock;
  if FLinkOpen or (FURL = '') then Exit;
  Put('<a href="' + Escape(FURL) + '">');
  FLinkOpen := True;
end;

procedure THTMLWriter.CloseAnchor;
begin
  if FLinkOpen then Put('</a>');
  FLinkOpen := False;
end;

procedure THTMLWriter.EndLink;
begin
  Dec(FLinkDepth);
  if FLinkDepth <> 0 then Exit;
  CloseAnchor;
  FURL := '';
end;

procedure THTMLWriter.BookmarkStart(const AName: string);
begin
  OpenBlock;
  if AName <> '' then Put('<span id="' + Escape(AName) + '"></span>');
end;

procedure THTMLWriter.Opaque(const AInfo: TTyRichOpaqueInfo);
begin
  Text(AInfo.DisplayText, CurrentChar);
end;

procedure THTMLWriter.Picture(APicture: TTyRichPictureView; const AChar: TTyRichCharInfo);
const
  PNG = #$89'PNG'#13#10#26#10;
  JPEG = #$FF#$D8#$FF;
var
  data: TStringStream;
  mime, css: string;
  pic: TPicture;
  asPng: TPortableNetworkGraphic;
begin
  data := TStringStream.Create('');
  try
    APicture.SaveToStream(data);
    if Copy(data.DataString, 1, Length(PNG)) = PNG then mime := 'image/png'
    else if Copy(data.DataString, 1, Length(JPEG)) = JPEG then mime := 'image/jpeg'
    else
    begin
      // a bitmap or a metafile the control can draw becomes a PNG, as in Markdown
      pic := TPicture.Create;
      asPng := TPortableNetworkGraphic.Create;
      try
        APicture.AssignTo(pic);
        if (pic.Graphic = nil) or pic.Graphic.Empty then
        begin
          Text('[image]', AChar);
          Exit;
        end;
        asPng.Assign(pic.Graphic);
        data.Clear;
        asPng.SaveToStream(data);
      finally
        asPng.Free;
        pic.Free;
      end;
      mime := 'image/png';
    end;
    css := '';
    if APicture.WidthPt > 0 then css := 'width: ' + Pt(APicture.WidthPt) + ';';
    if APicture.HeightPt > 0 then css := css + 'height: ' + Pt(APicture.HeightPt) + ';';
    OpenAnchor;
    Put('<img src="data:' + mime + ';base64,');
    Put(EncodeStringBase64(data.DataString));
    Put('" alt="image"' + Style(css) + '>');
  finally
    data.Free;
  end;
end;

procedure THTMLWriter.BeginTable(const ATable: tyControls.RichEdit.Visitor.TTyRichTableInfo);
var
  css: string;
  w: Integer;
begin
  CloseLists;
  css := 'border-collapse: collapse;';
  case ATable.Align of
    rraCenter: css := css + 'margin-left: auto;margin-right: auto;';
    rraRight: css := css + 'margin-left: auto;';
    rraLeft: if ATable.IndentTwips <> 0 then
      css := css + 'margin-left: ' + Pt(ATable.IndentTwips / 20) + ';';
  end;
  Put('<table' + Style(css) + '>'#10);
  if Length(ATable.ColWidthsTwips) > 0 then
  begin
    Put('<colgroup>');
    for w in ATable.ColWidthsTwips do
      if w > 0 then Put('<col style="width: ' + Pt(w / 20) + ';">') else Put('<col>');
    Put('</colgroup>'#10);
  end;
  Put('<tbody>'#10);
end;

procedure THTMLWriter.BeginRow(const ARow: TTyRichRowProps);
var
  css: string;
begin
  css := '';
  if ARow.HeightTwips <> 0 then css := 'height: ' + Pt(Abs(ARow.HeightTwips / 20)) + ';';
  Put('<tr' + Style(css) + '>');
end;

procedure THTMLWriter.BeginCell(const ACell: TTyRichCellInfo);
const
  SideName: array[TTyRichCellSide] of string = ('left', 'top', 'right', 'bottom');
  Line: array[TTyRichBorderStyle] of string = ('none', 'solid', 'double', 'dotted', 'dashed', 'solid');
  Vertical: array[TTyRowCellVAlign] of string = ('top', 'middle', 'bottom');
var
  attrs, css: string;
  side: TTyRichCellSide;
  border: TTyRichBorder;
begin
  attrs := '';
  if ACell.RowSpan > 1 then attrs := ' rowspan="' + IntToStr(ACell.RowSpan) + '"';
  if ACell.ColSpan > 1 then attrs := attrs + ' colspan="' + IntToStr(ACell.ColSpan) + '"';
  css := ColorCSS('background-color', ACell.Props.Shading);
  if ACell.WidthTwips > 0 then css := css + 'width: ' + Pt(ACell.WidthTwips / 20) + ';';
  css := css + 'vertical-align: ' + Vertical[ACell.Props.VAlign] + ';';
  for side := Low(TTyRichCellSide) to High(TTyRichCellSide) do
  begin
    css := css + 'padding-' + SideName[side] + ': ' + Pt(ACell.Props.Pad[side] / 20) + ';';
    border := ACell.Props.Borders[side];
    css := css + 'border-' + SideName[side] + ': ';
    if border.Style = rbsNone then css := css + 'none;'
    else css := css + Pt(border.WidthTwips / 20) + ' ' + Line[border.Style] + ' ' +
      RGBHex(border.Color) + ';';
  end;
  Put('<td' + attrs + Style(css) + '>');
end;

procedure THTMLWriter.EndCell;
begin
  CloseLists;
  Put('</td>');
end;

procedure THTMLWriter.EndRow;
begin
  Put('</tr>'#10);
end;

procedure THTMLWriter.EndTable;
begin
  Put('</tbody></table>'#10);
end;

procedure WriteRichHTML(ASource: TTyRichContent; AStream: TStream);
var
  writer: THTMLWriter;
begin
  writer := THTMLWriter.Create;
  try
    writer.FOutput := AStream;
    ASource.Walk(writer);
  finally
    writer.Free;
  end;
end;

end.
