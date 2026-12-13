unit uhtmlformat;

{ HTML file support for the editor example. The FPC HTML parser reads markup
  into a DOM. Only document content and selected inline styles are imported.
  No browser, script execution or external resources are required. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, tyControls.RichEdit.Builder, tyControls.RichEdit.Visitor,
  tyControls.RichEdit.Formats;

type
  THTMLFormat = class(TTyRichFormatHandler)
  public
    class function Name: string; override;
    class function DisplayName: string; override;
    class function Extensions: string; override;
    class function Sniff(const AHead: TBytes; const AFileName: string): TTyRichSniff; override;
    procedure Load(AStream: TStream; ABuilder: TTyRichBuilder;
      AContext: TTyRichFormatContext); override;
    procedure Save(ASource: TTyRichContent; AStream: TStream;
      AContext: TTyRichFormatContext); override;
  end;

implementation

uses
  Math, StrUtils, Graphics, DOM, DOM_HTML, SAX_HTML, HTMLDefs, Base64, LazUTF8,
  tyControls.RichEdit, tyControls.RichEdit.Attrs, tyControls.RichEdit.Model,
  tyControls.RichEdit.RowFormat, tyControls.RichEdit.TableProps, urichmarkup, uhtmlwrite;

class function THTMLFormat.Name: string;
begin
  Result := 'html';
end;

class function THTMLFormat.DisplayName: string;
begin
  Result := 'HTML';
end;

class function THTMLFormat.Extensions: string;
begin
  Result := '.html;.htm';
end;

class function THTMLFormat.Sniff(const AHead: TBytes; const AFileName: string): TTyRichSniff;
var
  s: string;
begin
  // Leave an HTML example inside a Markdown or text file in its own format.
  Result := inherited Sniff(AHead, AFileName);
  if (ExtractFileExt(AFileName) <> '') or (Length(AHead) = 0) then Exit;
  SetString(s, PChar(@AHead[0]), Length(AHead));
  if StartsStr(#$EF#$BB#$BF, s) then Delete(s, 1, 3);
  s := TrimLeft(s);
  if StartsText('<!doctype html>', s) or StartsText('<html>', s) or
     StartsText('<html ', s) then Result := rsnYes;
end;

procedure THTMLFormat.Save(ASource: TTyRichContent; AStream: TStream;
  AContext: TTyRichFormatContext);
begin
  WriteRichHTML(ASource, AStream);
end;

const
  White = [#9, #10, #12, #13, ' '];

{ SAX_HTML resolves entity references in text to one WideChar and leaves
  attributes encoded. Decode supplementary characters before parsing, and
  attributes once when we read them. Keep a literal ampersand literal. }
function Entities(const S: string; Attr: Boolean): string;
var
  i, j, first, value: Integer;
  name, replacement: string;
  ch: WideChar;
begin
  first := 1;
  Result := '';
  i := Pos('&', S);
  while i > 0 do
  begin
    j := i + 1;
    while (j <= Length(S)) and (j - i <= 16) and (S[j] in ['#','a'..'z','A'..'Z','0'..'9']) do Inc(j);
    replacement := '';
    if (j <= Length(S)) and (j > i + 1) and (S[j] = ';') then
    begin
      name := Copy(S, i + 1, j - i - 1);
      if name[1] = '#' then
      begin
        Delete(name, 1, 1);
        if (name <> '') and (name[1] in ['x', 'X']) then name[1] := '$';
        value := StrToIntDef(name, 0);
        if (value <= 0) or (value > $10FFFF) or InRange(value, $D800, $DFFF) then value := $FFFD;
        if Attr or (value > $FFFF) or (value = $FFFD) then replacement := UnicodeToUTF8(value);
      end
      else if Attr and ResolveHTMLEntityReference(UTF8Decode(name), ch) then
        replacement := UnicodeToUTF8(Ord(ch));
    end
    else if not Attr then
    begin
      replacement := '&amp;';
      j := i;
    end;
    if replacement <> '' then
    begin
      Result := Result + Copy(S, first, i - first) + replacement;
      first := j + 1;
    end;
    i := PosEx('&', S, Max(first, i + 1));
  end;
  if first = 1 then Result := S else Result := Result + Copy(S, first, MaxInt);
end;

function Tag(N: TDOMNode): string;
begin
  Result := LowerCase(UTF8Encode(N.NodeName));
end;

function Attr(N: TDOMNode; const Key: DOMString): string;
begin
  Result := Entities(UTF8Encode(TDOMElement(N).GetAttribute(Key)), True);
end;

function CssValue(const CSS, Key: string): string;
var
  decl: string;
  i: Integer;
begin
  Result := '';
  for decl in CSS.Split([';']) do
  begin
    i := Pos(':', decl);
    if (i > 0) and SameText(Trim(Copy(decl, 1, i - 1)), Key) then
      Result := Trim(Copy(decl, i + 1, MaxInt));
  end;
end;

function Points(const S: string; ADefault: Double = 0): Double;
var
  k: Integer;
  v: Double;
begin
  Result := ADefault;
  if S = '' then Exit;
  Val(S, v, k);
  if (k > 0) and (k <= Length(S)) then
  begin
    if not SameText(Copy(S, k, MaxInt), 'pt') and not SameText(Copy(S, k, MaxInt), 'px') then Exit;
    Val(Copy(S, 1, k - 1), v, k);
  end;
  if (k <> 0) or IsNan(v) or IsInfinite(v) or (Abs(v) > 32000) then Exit;
  if not EndsText('pt', S) then v := v * 0.75;
  Result := v;
end;

function CssColor(S: string; ADefault: TColor): TColor;
var
  n, r, g, b: Integer;
  parts: TStringArray;
begin
  Result := ADefault;
  S := LowerCase(Trim(S));
  if S = '' then Exit;
  if S[1] = '#' then
  begin
    Delete(S, 1, 1);
    if Length(S) = 3 then S := S[1]+S[1]+S[2]+S[2]+S[3]+S[3];
    if (Length(S) = 6) and TryStrToInt('$' + S, n) then
      Result := RGBToColor(n shr 16, (n shr 8) and $FF, n and $FF);
  end
  else if StartsStr('rgb(', S) and EndsStr(')', S) then
  begin
    parts := Copy(S, 5, Length(S) - 5).Split([',']);
    if Length(parts) <> 3 then Exit;
    r := StrToIntDef(Trim(parts[0]), -1);
    g := StrToIntDef(Trim(parts[1]), -1);
    b := StrToIntDef(Trim(parts[2]), -1);
    if InRange(r, 0, 255) and InRange(g, 0, 255) and InRange(b, 0, 255) then
      Result := RGBToColor(r, g, b);
  end
  else case S of
    'transparent': Result := clNone;
    'orange': Result := $00A5FF;
    'purple': Result := clPurple;
    'grey': Result := clGray;
    'lime': Result := clLime;
    'black', 'white', 'red', 'green', 'blue', 'gray', 'silver', 'maroon', 'yellow',
    'navy', 'teal', 'aqua', 'fuchsia', 'olive': Result := StringToColorDef('cl' + S, ADefault);
  end;
end;

type
  TStyle = record
    Ch: TTyRichCharInfo;
    Align: TTyParaAlign;
    Left, First, Right, Before, After, Height: Double;
    Multiple, RTL, KeepSpaces, Skip: Boolean;
    Background: TColor;
    Link: string;
  end;

function Styled(N: TDOMNode; const Base: TStyle): TStyle;
var
  name, decl, key, v, alignment, face: string;
  i, k: Integer;
  size: Double;
  block: Boolean;
begin
  Result := Base;
  name := Tag(N);
  alignment := LowerCase(Attr(N, 'align'));
  block := False;
  if Attr(N, 'dir') <> '' then Result.RTL := SameText(Attr(N, 'dir'), 'rtl');
  case name of
    'head', 'title', 'script', 'style', 'noscript', 'template', 'object', 'iframe', 'svg':
      Result.Skip := True;
    'h1', 'h2', 'h3', 'h4', 'h5', 'h6':
      begin
        Result.Ch.Bold := True;
        Result.Ch.SizePt := HeadingSize[Ord(name[2]) - Ord('0')];
        Result.Before := 12;
        Result.After := 6;
        block := True;
      end;
    'p', 'div', 'li', 'body', 'td', 'tr', 'table': block := True;
    'th':
      begin
        Result.Ch.Bold := True;
        block := True;
      end;
    'b', 'strong': Result.Ch.Bold := True;
    'em', 'i': Result.Ch.Italic := True;
    'ins', 'u': Result.Ch.Underline := True;
    's', 'del', 'strike': Result.Ch.StrikeOut := True;
    'sup': Result.Ch.Superscript := True;
    'sub': Result.Ch.Subscript := True;
    'center': alignment := 'center';
    'mark': Result.Ch.Highlight := clYellow;
    'a':
      begin
        v := Trim(Attr(N, 'href'));
        if (v <> '#') and SafeHTMLURL(v) then Result.Link := v;
      end;
    'font':
      begin
        if Attr(N, 'face') <> '' then Result.Ch.FontName := Attr(N, 'face');
        Result.Ch.Color := CssColor(Attr(N, 'color'), Result.Ch.Color);
      end;
    'code', 'kbd', 'tt':
      begin
        Result.Ch.FontName := CodeFont;
        if not Base.KeepSpaces then Result.Ch.Highlight := CodeShade;
      end;
    'pre':
      begin
        Result.Ch.FontName := CodeFont;
        Result.KeepSpaces := True;
        Result.Background := CodeShade;
        block := True;
      end;
    'blockquote':
      begin
        Result.Left := Base.Left + 18;
        Result.Background := QuoteShade;
        block := True;
      end;
  end;
  Result.Background := CssColor(Attr(N, 'bgcolor'), Result.Background);
  for decl in Attr(N, 'style').Split([';']) do
  begin
    i := Pos(':', decl);
    if i = 0 then Continue;
    key := LowerCase(Trim(Copy(decl, 1, i - 1)));
    v := LowerCase(Trim(Copy(decl, i + 1, MaxInt)));
    case key of
      'display': if v = 'none' then Result.Ch.Hidden := True;
      'direction': Result.RTL := v = 'rtl';
      'white-space': Result.KeepSpaces := StartsStr('pre', v);
      'font-size':
        begin
          size := Points(v);
          if (size >= 0.5) and (size < 1000) then Result.Ch.SizePt := size;
        end;
      'font-family':
        begin
          face := Trim(ExtractDelimited(1, Copy(decl, i + 1, MaxInt), [',']));
          Result.Ch.FontName := face.Trim(['''', '"']);
        end;
      'font-weight': Result.Ch.Bold := (v = 'bold') or (v = 'bolder') or (StrToIntDef(v, 0) >= 600);
      'font-style': Result.Ch.Italic := (v = 'italic') or (v = 'oblique');
      'text-decoration', 'text-decoration-line':
        begin
          Result.Ch.Underline := Pos('underline', v) > 0;
          Result.Ch.StrikeOut := Pos('line-through', v) > 0;
        end;
      'color': Result.Ch.Color := CssColor(v, Result.Ch.Color);
      'background', 'background-color':
        if block then Result.Background := CssColor(v, Result.Background)
        else Result.Ch.Highlight := CssColor(v, Result.Ch.Highlight);
      'text-align': alignment := v;
      'margin-left': Result.Left := Points(v);
      'text-indent': Result.First := Points(v);
      'margin-right': Result.Right := Points(v);
      'margin-top': Result.Before := Max(0.0, Points(v));
      'margin-bottom': Result.After := Max(0.0, Points(v));
      'line-height':
        begin
          Val(v, size, k);
          Result.Multiple := k = 0;
          if k <> 0 then size := Points(v);
          if (size > 0) and (size < 1000) then Result.Height := size;
        end;
    end;
  end;
  case alignment of
    'left': Result.Align := paraLeft;
    'center': Result.Align := paraCenter;
    'right': Result.Align := paraRight;
    'justify': Result.Align := paraJustify;
  end;
end;

type
  THTMLImport = class
  private
    B: TTyRichBuilder;
    Context: TTyRichFormatContext;
    FInPara, FNext, FPendingSpace, FAtStart, FItem, FTable: Boolean;
    FSpace: TStyle;
    FLevel, FVisited: Integer;
    FLists: array[0..CTyMaxListLevel] of record
      Kind: TTyListKind;
      Start: Integer;
    end;
    procedure NewBlock;
    procedure CheckParagraph(const S: TStyle);
    procedure Put(const Text: string; const S: TStyle);
    procedure Space;
    procedure Words(const Text: string; const S: TStyle);
    procedure Image(N: TDOMNode; const S: TStyle);
    procedure Table(N: TDOMNode; const S: TStyle);
    procedure Flatten(N: TDOMNode; const S: TStyle);
    procedure Children(N: TDOMNode; const S: TStyle; Depth: Integer);
  public
    procedure Read(Doc: THTMLDocument; ABuilder: TTyRichBuilder; AContext: TTyRichFormatContext);
  end;

procedure THTMLImport.NewBlock;
begin
  FInPara := False;
  FAtStart := True;
  FPendingSpace := False;
end;

procedure THTMLImport.CheckParagraph(const S: TStyle);
begin
  if FInPara then Exit;
  if FNext then B.Paragraph;
  FInPara := True;
  FNext := True;
  B.Reset.Align(S.Align).Spacing(S.Before, S.After).RightToLeft(S.RTL);
  if FItem and (FLevel >= 0) then
  begin
    if FLists[FLevel].Kind = lkBullet then B.Bullet(FLevel)
    else B.Numbered(FLists[FLevel].Kind, FLevel, FLists[FLevel].Start);
    FLists[FLevel].Start := 0;
    FItem := False;
  end
  else B.Indent(S.Left, S.First, S.Right);
  if S.Background <> clNone then B.Shading(S.Background);
  if S.Height > 0 then
    if S.Multiple then B.LineSpacing(S.Height) else B.LineSpacingExact(S.Height);
end;

procedure THTMLImport.Put(const Text: string; const S: TStyle);
begin
  if Text = '' then Exit;
  CheckParagraph(S);
  with S.Ch do
    B.Reset.Font(FontName, SizePt).Bold(Bold).Italic(Italic).Underline(Underline)
      .StrikeOut(StrikeOut).Superscript(Superscript).Subscript(Subscript)
      .Color(Color).Highlight(Highlight).Hidden(Hidden);
  if S.Link = '' then B.Text(Text) else B.Link(Text, S.Link);
  FAtStart := Text[Length(Text)] = #10;
end;

procedure THTMLImport.Space;
begin
  if FPendingSpace then Put(' ', FSpace);
  FPendingSpace := False;
end;

procedure THTMLImport.Words(const Text: string; const S: TStyle);
var
  i, n: Integer;
  buf: string;
begin
  if S.KeepSpaces then
  begin
    Space;
    Put(Text, S);
    Exit;
  end;
  n := 0;
  SetLength(buf, Length(Text));
  for i := 1 to Length(Text) do
    if Text[i] in White then
    begin
      if (n > 0) and (buf[n] <> ' ') then
      begin
        Inc(n);
        buf[n] := ' ';
      end
      else if (n = 0) and not FAtStart then
      begin
        FPendingSpace := True;
        FSpace := S;
      end;
    end
    else
    begin
      Inc(n);
      buf[n] := Text[i];
    end;
  if n = 0 then Exit;
  Space;
  FPendingSpace := buf[n] = ' ';
  if FPendingSpace then
  begin
    FSpace := S;
    Dec(n);
  end;
  SetLength(buf, n);
  Put(buf, S);
end;

procedure THTMLImport.Image(N: TDOMNode; const S: TStyle);
var
  src, css, alt, data: string;
  w, h: Double;
  ok: Boolean;
begin
  src := Trim(Attr(N, 'src'));
  css := Attr(N, 'style');
  w := Max(0.0, Points(CssValue(css, 'width'), Points(Attr(N, 'width'))));
  h := Max(0.0, Points(CssValue(css, 'height'), Points(Attr(N, 'height'))));
  Space;
  CheckParagraph(S);
  ok := False;
  if StartsText('data:image/png;base64,', src) or StartsText('data:image/jpeg;base64,', src) then
  begin
    try
      data := DecodeStringBase64(Copy(src, Pos(',', src) + 1, MaxInt), True);
      B.PictureBytes(BytesOf(data), w, h);
      ok := True;
    except
      on EBase64DecodingException do ;
      on ETyRichEdit do ;
    end;
  end
  else ok := AddLocalImage(B, Context.FileName, src, w, h);
  if ok then FAtStart := False
  else
  begin
    alt := Attr(N, 'alt');
    if alt = '' then alt := '[image]';
    Words(alt, S);
  end;
end;

procedure Border(const Value: string; var Line: TTyRichBorder);
var
  token: string;
  width: Double;
begin
  for token in Value.Split([' ', #9], TStringSplitOptions.ExcludeEmpty) do
    case token of
      'none', 'hidden', '0': Line.Style := rbsNone;
      'solid': Line.Style := rbsSingle;
      'double': Line.Style := rbsDouble;
      'dashed': Line.Style := rbsDashed;
      'dotted': Line.Style := rbsDotted;
      else
      begin
        width := Points(token, -1);
        if width >= 0 then Line.WidthTwips := Round(width * 20)
        else Line.Color := CssColor(token, Line.Color);
      end;
    end;
end;

procedure CellStyle(B: TTyRichBuilder; N: TDOMNode; const S: TStyle);
const
  SideName: array[TTyRichCellSide] of string = ('left', 'top', 'right', 'bottom');
var
  css, decl, key, v: string;
  i: Integer;
  side: TTyRichCellSide;
  pad: array[TTyRichCellSide] of Integer;
  line: array[TTyRichCellSide] of TTyRichBorder;
  hasPad: Boolean;
  changed: TTyRowCellSides;
begin
  if S.Background <> clNone then B.Shading(S.Background);
  css := LowerCase(Attr(N, 'style'));
  v := CssValue(css, 'vertical-align');
  if v = '' then v := LowerCase(Attr(N, 'valign'));
  case v of
    'middle': B.CellVAlign(rcvCenter);
    'bottom': B.CellVAlign(rcvBottom);
  end;
  hasPad := False;
  changed := [];
  for side := Low(side) to High(side) do
  begin
    line[side] := TyRichBorder(rbsSingle, 10, clDefault);
    if side in [rcsLeft, rcsRight] then pad[side] := 108 else pad[side] := 0;
  end;
  for decl in css.Split([';']) do
  begin
    i := Pos(':', decl);
    if i = 0 then Continue;
    key := Trim(Copy(decl, 1, i - 1));
    v := Trim(Copy(decl, i + 1, MaxInt));
    for side := Low(side) to High(side) do
      if (key = 'border') or (key = 'border-' + SideName[side]) or
         (key = 'border-color') or (key = 'border-style') or (key = 'border-width') then
      begin
        Border(v, line[side]);
        Include(changed, side);
      end
      else if (key = 'padding') or (key = 'padding-' + SideName[side]) then
      begin
        pad[side] := Max(0, Round(Points(v) * 20));
        hasPad := True;
      end;
  end;
  for side in changed do
    B.CellBorders([side], line[side].Style, line[side].WidthTwips, line[side].Color);
  if hasPad then B.CellPadding(pad[rcsLeft], pad[rcsTop], pad[rcsRight], pad[rcsBottom]);
end;

procedure THTMLImport.Table(N: TDOMNode; const S: TStyle);
var
  rows: TList;
  widths: array of Integer;
  cols: Integer;
  css: string;

  procedure Collect(Container: TDOMNode);
  var
    child: TDOMNode;
    w: Integer;
  begin
    child := Container.FirstChild;
    while child <> nil do
    begin
      case Tag(child) of
        'thead', 'tbody', 'tfoot', 'colgroup':
          if Container = N then Collect(child);
        'tr': rows.Add(child);
        'col':
          if Length(widths) < CRichMaxTableCols then
          begin
            w := Round(20 * Points(CssValue(Attr(child, 'style'), 'width'), Points(Attr(child, 'width'))));
            SetLength(widths, Length(widths) + 1);
            widths[High(widths)] := w;
          end;
      end;
      child := child.NextSibling;
    end;
  end;

  { Find the rectangular grid before opening the builder's first row.
    A row span occupies the same columns in each of the following rows. }
  function WalkRows(WriteCells: Boolean): Boolean;
  var
    occupiedUntil: array[0..CRichMaxTableCols - 1] of Integer;
    r, c, i, across, down: Integer;
    row, cell: TDOMNode;
    rowStyle, st: TStyle;
  begin
    Result := False;
    FillChar(occupiedUntil, SizeOf(occupiedUntil), 0);
    for r := 0 to rows.Count - 1 do
    begin
      row := TDOMNode(rows[r]);
      if WriteCells then
      begin
        if r > 0 then B.Row(Max(0, Round(20 * Points(CssValue(Attr(row, 'style'), 'height')))));
        rowStyle := Styled(row, S);
      end;
      c := 0;
      cell := row.FirstChild;
      while cell <> nil do
      begin
        if (Tag(cell) = 'td') or (Tag(cell) = 'th') then
        begin
          while (c < CRichMaxTableCols) and (occupiedUntil[c] > r) do Inc(c);
          across := Max(1, StrToIntDef(Attr(cell, 'colspan'), 1));
          down := EnsureRange(StrToIntDef(Attr(cell, 'rowspan'), 1), 1, rows.Count - r);
          if across > CRichMaxTableCols - c then Exit;
          for i := c to c + across - 1 do
          begin
            if occupiedUntil[i] > r then Exit;
            occupiedUntil[i] := r + down;
          end;
          if WriteCells then
          begin
            B.Cell(across, down);
            st := Styled(cell, rowStyle);
            CellStyle(B, cell, st);
            st.Background := clNone;
            FNext := False;
            NewBlock;
            Children(cell, st, 0);
          end;
          Inc(c, across);
          cols := Max(cols, c);
        end;
        cell := cell.NextSibling;
      end;
      if WriteCells then
        for i := c to cols - 1 do
          if occupiedUntil[i] <= r then B.Cell;
    end;
    Result := cols > 0;
  end;

var
  w: Integer;
begin
  rows := TList.Create;
  try
    cols := 0;
    widths := nil;
    Collect(N);
    if not WalkRows(False) then
    begin
      Flatten(N, S);
      Exit;
    end;
    if Length(widths) <> cols then widths := nil;
    for w in widths do
      if w <= 0 then
      begin
        widths := nil;
        Break;
      end;
    B.Reset.Table(widths);
    css := Attr(N, 'style');
    if SameText(CssValue(css, 'margin-left'), 'auto') then
    begin
      if SameText(CssValue(css, 'margin-right'), 'auto') then B.TableAlign(rraCenter)
      else B.TableAlign(rraRight);
    end
    else B.TableAlign(rraLeft, Round(20 * Points(CssValue(css, 'margin-left'))));
    FTable := True;
    WalkRows(True);
    FTable := False;
    B.EndTable;
    FNext := True;
  finally
    rows.Free;
  end;
end;

{ A table the builder cannot hold (more columns than it takes, spans that overlap, a
  table in a cell) as text: its cells apart by tabs, its rows on lines. }
procedure THTMLImport.Flatten(N: TDOMNode; const S: TStyle);
var
  rows: TList;
  r: Integer;
  cell: TDOMNode;
  first: Boolean;

  procedure Collect(Container: TDOMNode);
  var
    child: TDOMNode;
  begin
    child := Container.FirstChild;
    while child <> nil do
    begin
      case Tag(child) of
        'thead', 'tbody', 'tfoot': if Container = N then Collect(child);
        'tr': rows.Add(child);
      end;
      child := child.NextSibling;
    end;
  end;

  procedure Separate(const C: string);
  begin
    FPendingSpace := False;
    Put(C, S);
    FAtStart := True;
  end;

begin
  rows := TList.Create;
  try
    Collect(N);
    for r := 0 to rows.Count - 1 do
    begin
      if r > 0 then Separate(#10);
      first := True;
      cell := TDOMNode(rows[r]).FirstChild;
      while cell <> nil do
      begin
        if (Tag(cell) = 'td') or (Tag(cell) = 'th') then
        begin
          if not first then Separate(#9);
          first := False;
          Words(UTF8Encode(cell.TextContent), S);
        end;
        cell := cell.NextSibling;
      end;
    end;
    FPendingSpace := False;
  finally
    rows.Free;
  end;
end;

procedure THTMLImport.Children(N: TDOMNode; const S: TStyle; Depth: Integer);
var
  child: TDOMNode;
  st: TStyle;
  name, kind: string;
  block, list: Boolean;
begin
  if Depth > 128 then
  begin
    Words(UTF8Encode(N.TextContent), S);
    Exit;
  end;
  child := N.FirstChild;
  while child <> nil do
  begin
    Inc(FVisited);
    if (FVisited mod 256 = 0) and not Context.Progress(FVisited, 0) then Abort;
    if child.NodeType = TEXT_NODE then Words(UTF8Encode(child.NodeValue), S)
    else if child.NodeType = ELEMENT_NODE then
    begin
      name := Tag(child);
      st := Styled(child, S);
      if not st.Skip then
      case name of
        'br':
          begin
            FPendingSpace := False;
            Put(#10, st);
          end;
        'img': Image(child, st);
        'table':
          begin
            NewBlock;
            if FTable then Flatten(child, st) else Table(child, st);
            NewBlock;
          end;
        else
        begin
          case name of
            'p', 'div', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'pre', 'blockquote',
            'ol', 'ul', 'li', 'section', 'article', 'header', 'footer', 'center', 'hr':
              block := True;
            else block := False;
          end;
          if block then NewBlock;
          list := ((name = 'ol') or (name = 'ul')) and (FLevel < CTyMaxListLevel);
          if list then
          begin
            Inc(FLevel);
            kind := Attr(child, 'type');
            if name = 'ul' then FLists[FLevel].Kind := lkBullet
            else case kind of
              'a': FLists[FLevel].Kind := lkLowerAlpha;
              'A': FLists[FLevel].Kind := lkUpperAlpha;
              'i': FLists[FLevel].Kind := lkLowerRoman;
              'I': FLists[FLevel].Kind := lkUpperRoman;
              else FLists[FLevel].Kind := lkDecimal;
            end;
            FLists[FLevel].Start := Max(1, StrToIntDef(Attr(child, 'start'), 1));
          end;
          if (name = 'li') and (FLevel >= 0) then
          begin
            FItem := True;
            FLists[FLevel].Start := Max(0, StrToIntDef(Attr(child, 'value'), FLists[FLevel].Start));
          end;
          if (name = 'p') or ((name = 'li') and (child.FirstChild = nil)) then CheckParagraph(st);
          Children(child, st, Depth + 1);
          if name = 'li' then FItem := False;
          if list then Dec(FLevel);
          if block then NewBlock;
        end;
      end;
    end;
    child := child.NextSibling;
  end;
end;

procedure THTMLImport.Read(Doc: THTMLDocument; ABuilder: TTyRichBuilder; AContext: TTyRichFormatContext);
var
  style: TStyle;
begin
  B := ABuilder;
  Context := AContext;
  FLevel := -1;
  NewBlock;
  style := Default(TStyle);
  style.Ch.Color := clDefault;
  style.Ch.Highlight := clNone;
  style.Background := clNone;
  Children(Doc, style, 0);
  if not Context.Progress(FVisited, FVisited) then Abort;
end;

procedure THTMLFormat.Load(AStream: TStream; ABuilder: TTyRichBuilder;
  AContext: TTyRichFormatContext);
var
  raw: string;
  input: TStringStream;
  doc: THTMLDocument;
  reader: THTMLImport;
begin
  if not AContext.Progress(0, 0) then Abort;
  raw := AContext.ReadAllText(AStream);
  // A synthetic root also handles fragments with several top-level elements.
  input := TStringStream.Create('<html><body>' + Entities(raw, False) + '</body></html>');
  doc := nil;
  reader := THTMLImport.Create;
  try
    ReadHTMLFile(doc, input);
    reader.Read(doc, ABuilder, AContext);
  finally
    reader.Free;
    doc.Free;
    input.Free;
  end;
end;

end.
