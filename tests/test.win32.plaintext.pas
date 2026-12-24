unit test.win32.plaintext;
{$mode objfpc}{$H+}

{ Win32 (#689): plain text is measured and drawn by the numbers of its glyphs. The sizes and the
  pixels have to be those DrawText and GetTextExtentPoint32 give, and what is not plain has to be
  left to them. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Math, Types, Controls, Forms, Graphics, InterfaceBase, LCLIntf, LCLType, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.PlatformWS,
  tyControls.CheckBox, tyControls.LinkLabel, tyControls.Tag, tyControls.GlowLabel, tyControls.ShadowLabel
  {$IFDEF LCLWin32}, tyControls.Win32WS, tyControls.Win32PlainText{$ENDIF};

type
  TTyPlainTextTest = class(TTestCase)
  {$IFDEF LCLWin32}
  private
    FClass: TClass;
    FPlain: TStringList;       { the fonts here that are plain }
    FBmp: Graphics.TBitmap;
    FFallback: string;
    FCompared, FSeams: Integer;   { pictures compared; those with a seam }
    procedure UseFont(const AName: string; AHeight: Integer; AStyle: TFontStyles);
    { AText measured and drawn with AFlags by the numbers or not: the sizes, and the picture }
    function Answer(const AText: string; AFlags: Cardinal; AByNumber: Boolean; out APicture: TBGRABitmap): string;
    procedure CheckAlike(const AText: string; AFlags: Cardinal);
    { the same picture, but for the seams of a line with letters of two scripts }
    procedure CheckPixels(const AWhat: string; A, B: TBGRABitmap);
    { how many of the calls about AText were answered by the numbers }
    function Answered(const AText: string; AFlags: Cardinal): Integer;
    procedure NeedAPlainFont;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestCaptionsAreThoseOfTheSystem;
    procedure TestEveryPlainCharacterIsThatOfTheSystem;
    procedure TestSpacesAndClipping;
    procedure TestPlainTextIsAnsweredByTheNumbers;
    procedure TestAFontWithKerningIsLeftToTheSystem;
    procedure TestOtherScriptsAreLeftToTheSystem;
    procedure TestACharacterTheFontHasNotIsLeftToTheSystem;
    procedure TestOtherWaysOfDrawingAreLeftToTheSystem;
    procedure TestALineTooLongIsLeftToTheSystem;
    procedure TestOutsideTheLibrarysTextNothingChanges;
    procedure TestTheLibraryMeasuresAndPaintsThatWay;
    procedure TestTheControlsMeasureThatWay;
    procedure TestAPaintedTextIsAsBefore;
    procedure TestAFontIsReadOnce;
    procedure TestTheWidgetsetIsWhatItWasBefore;
  {$ENDIF}
  end;

implementation

{$IFDEF LCLWin32}
function GetGlyphIndicesW(DC: HDC; Str: PWideChar; Count: Integer; Glyphs: PWord; Flags: DWORD): DWORD;
  stdcall; external 'gdi32';

const
  cLine = DT_SINGLELINE or DT_NOPREFIX;
  cCaptions: array[0..29] of string = ('访问量', '活跃用户', '2025年11月24日至30日', '已完成 0 项，共 4 项',
    '近7天各渠道访问量占比', '保存(S)…', '“引号”与‘单引号’', '《书名号》、顿号；冒号：', '100% ¥1,280.00', '主题颜色',
    'Value 1234', 'AVATAR To Ty We', 'office file fluffy', 'naïve café', '12:45 PM', 'Wi-Fi & Bluetooth',
    '繁體中文介面', 'カタカナとひらがな', '①②③ ■□●○', '→ 下一步', '℃ № ™ €', '１２３ＡＢＣ', 'a', '中',
    '（全角括号）', '无法打开文件“D:\数据\报表.xlsx”。', '!"#$%&''()*+,-./:;<=>?@[\]^_`{|}~', '～！＠＃￥％', '—— 破折号 ——', '您确定要删除选中的 12 个项目吗？');
var
  WidgetSetReady: Boolean = False;

procedure TTyPlainTextTest.SetUp;
const
  cNames: array[0..7] of string = ('Microsoft YaHei UI', 'Microsoft YaHei', 'SimSun', 'SimHei', 'DengXian',
    'Microsoft JhengHei UI', 'NSimSun', 'Microsoft YaHei UI Light');
var
  i: Integer;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  FClass := WidgetSet.ClassType;
  FFallback := TyFallbackFontName;
  FCompared := 0;
  FSeams := 0;
  TyWin32PlainTextByNumber := True;
  FPlain := TStringList.Create;
  for i := 0 to High(cNames) do
    if Screen.Fonts.IndexOf(cNames[i]) >= 0 then FPlain.Add(cNames[i]);
  FBmp := Graphics.TBitmap.Create;
  FBmp.PixelFormat := pf24bit;
  FBmp.SetSize(620, 60);
end;

procedure TTyPlainTextTest.TearDown;
begin
  TyFallbackFontName := FFallback;
  TyWin32PlainTextByNumber := True;
  PPointer(WidgetSet)^ := Pointer(FClass);
  FreeAndNil(FBmp);
  FreeAndNil(FPlain);
  TyInvalidateTextMeasureCache;
end;

procedure TTyPlainTextTest.NeedAPlainFont;
begin
  if FPlain.Count = 0 then Ignore('none of the fonts this is about is installed here');
end;

procedure TTyPlainTextTest.UseFont(const AName: string; AHeight: Integer; AStyle: TFontStyles);
begin
  FBmp.Canvas.Font.Name := AName;
  FBmp.Canvas.Font.Height := -AHeight;
  FBmp.Canvas.Font.Style := AStyle;
  FBmp.Canvas.Font.Color := RGBToColor(20, 40, 90);
  FBmp.Canvas.Font.Quality := fqDefault;
end;

function TTyPlainTextTest.Answer(const AText: string; AFlags: Cardinal; AByNumber: Boolean;
  out APicture: TBGRABitmap): string;
var
  r: TRect;
  h1, h2: Integer;
  sz: TSize;
  dc: HDC;
begin
  TyWin32PlainTextByNumber := AByNumber;
  TyPlainTextBegin;
  try
    FBmp.Canvas.Brush.Color := clWhite;
    FBmp.Canvas.FillRect(0, 0, FBmp.Width, FBmp.Height);
    FBmp.Canvas.TextWidth('');              { the font goes to the DC }
    FBmp.Canvas.Brush.Style := bsClear;
    dc := FBmp.Canvas.Handle;
    LCLIntf.SetBkMode(dc, TRANSPARENT);
    r := Rect(9, 7, 9, 7);
    h1 := LCLIntf.DrawText(dc, PChar(AText), Length(AText), r, AFlags or DT_CALCRECT);
    sz := Default(TSize);
    LCLIntf.GetTextExtentPoint(dc, PChar(AText), Length(AText), sz);
    Result := Format('%d: %d,%d-%d,%d / %dx%d', [h1, r.Left, r.Top, r.Right, r.Bottom, sz.cx, sz.cy]);
    { a little less room than it takes, so that clipping shows }
    if r.Right > 40 then Dec(r.Right, 5);
    h2 := LCLIntf.DrawText(dc, PChar(AText), Length(AText), r, AFlags);
    Result := Result + ' drawn ' + IntToStr(h2);
    APicture := TBGRABitmap.Create(FBmp);
  finally
    TyPlainTextEnd;
    TyWin32PlainTextByNumber := True;
  end;
end;

procedure TTyPlainTextTest.CheckPixels(const AWhat: string; A, B: TBGRABitmap);
var
  x, y, n, most: Integer;
  p, q: PBGRAPixel;
begin
  AssertEquals(AWhat + ': width', A.Width, B.Width);
  AssertEquals(AWhat + ': height', A.Height, B.Height);
  Inc(FCompared);
  if A.Equals(B) then Exit;
  Inc(FSeams);
  n := 0;
  most := 0;
  for y := 0 to A.Height - 1 do
  begin
    p := A.ScanLine[y];
    q := B.ScanLine[y];
    for x := 0 to A.Width - 1 do
    begin
      if p^ <> q^ then
      begin
        Inc(n);
        most := Max(most, Max(Abs(p^.red - q^.red), Max(Abs(p^.green - q^.green), Abs(p^.blue - q^.blue))));
      end;
      Inc(p);
      Inc(q);
    end;
  end;
  AssertTrue(Format('%s: %d pixels differ, by %d', [AWhat, n, most]), (n <= 2) and (most <= 70));
end;

procedure TTyPlainTextTest.CheckAlike(const AText: string; AFlags: Cardinal);
var
  a, b: TBGRABitmap;
  what: string;
begin
  what := Format('%s %d %s "%s"', [FBmp.Canvas.Font.Name, FBmp.Canvas.Font.Height,
    BoolToStr(fsBold in FBmp.Canvas.Font.Style, 'bold', 'regular'), AText]);
  AssertEquals(what, Answer(AText, AFlags, False, a), Answer(AText, AFlags, True, b));
  try
    CheckPixels(what, a, b);
  finally
    a.Free;
    b.Free;
  end;
end;

function TTyPlainTextTest.Answered(const AText: string; AFlags: Cardinal): Integer;
var
  a: TBGRABitmap;
begin
  Result := TyWin32PlainTextAnswered;
  Answer(AText, AFlags, True, a);
  a.Free;
  Result := TyWin32PlainTextAnswered - Result;
end;

procedure TTyPlainTextTest.TestCaptionsAreThoseOfTheSystem;
const
  cHeights: array[0..3] of Integer = (12, 13, 17, 24);
var
  f, h, t, before: Integer;
begin
  NeedAPlainFont;
  before := TyWin32PlainTextAnswered;
  for f := 0 to FPlain.Count - 1 do
    for h := 0 to High(cHeights) do
    begin
      { every caption in every font, each at two of the sizes }
      for t := 0 to High(cCaptions) do
        if (t + h) mod 2 = 0 then
        begin
          UseFont(FPlain[f], cHeights[h], []);
          CheckAlike(cCaptions[t], cLine);
          UseFont(FPlain[f], cHeights[h], [fsBold]);
          CheckAlike(cCaptions[t], cLine or DT_NOCLIP);
        end;
    end;
  AssertTrue('most were answered by the numbers', TyWin32PlainTextAnswered - before > FPlain.Count * 200);
  AssertTrue(Format('seams are rare: %d of %d', [FSeams, FCompared]), FSeams * 20 <= FCompared);
end;

procedure TTyPlainTextTest.TestEveryPlainCharacterIsThatOfTheSystem;
var
  s: string;
  c, n: Integer;
  w: UnicodeString;

  procedure Flush;
  begin
    if s <> '' then CheckAlike(s, cLine);
    s := '';
    n := 0;
  end;

  procedure Range(AFrom, ATo, AStep: Integer);
  begin
    c := AFrom;
    while c <= ATo do
    begin
      w := WideChar(c);
      s := s + UTF8Encode(w);
      Inc(n);
      if n = 30 then Flush;
      Inc(c, AStep);
    end;
    Flush;
  end;

begin
  NeedAPlainFont;
  UseFont(FPlain[0], 13, []);
  s := '';
  n := 0;
  Range($20, $7E, 1);
  Range($A1, $FF, 1);
  Range($2010, $2027, 1);
  Range($2030, $203B, 1);
  Range($2190, $2193, 1);
  Range($2460, $249B, 1);
  Range($25A0, $25FF, 1);
  Range($3000, $3029, 1);
  Range($3041, $3096, 1);
  Range($30A1, $30FE, 1);
  Range($3400, $4DBF, 211);
  Range($4E00, $9FFF, 61);
  Range($F900, $FAFF, 13);
  Range($FF01, $FF5E, 1);
end;

procedure TTyPlainTextTest.TestSpacesAndClipping;
begin
  NeedAPlainFont;
  UseFont(FPlain[0], 16, []);
  CheckAlike(' 前后 有空格 ', cLine);
  CheckAlike('两个  空格   三个', cLine or DT_NOCLIP);
  CheckAlike('    ', cLine);
  CheckAlike('全角　空格', cLine);
end;

procedure TTyPlainTextTest.TestPlainTextIsAnsweredByTheNumbers;
begin
  NeedAPlainFont;
  UseFont(FPlain[0], 13, []);
  AssertEquals('measured twice and drawn', 3, Answered('访问量 123', cLine));
  AssertEquals('letters too', 3, Answered('Monthly', cLine or DT_NOCLIP));
end;

procedure TTyPlainTextTest.TestAFontWithKerningIsLeftToTheSystem;
const
  { with kerning and ligatures; with kerning alone, with other forms alone, and with the pairs of an
    old 'kern' table: each says no by itself }
  cKerned: array[0..12] of string = ('Segoe UI', 'Arial', 'Tahoma', 'Yu Gothic UI', 'Leelawadee',
    'Cascadia Mono', 'Cascadia Code', 'Hack', 'JetBrains Mono', 'Arial Narrow', 'Garamond', 'Century',
    'MS Reference Sans Serif');
var
  i, seen: Integer;
begin
  seen := 0;
  for i := 0 to High(cKerned) do
  begin
    if Screen.Fonts.IndexOf(cKerned[i]) < 0 then Continue;
    Inc(seen);
    UseFont(cKerned[i], 16, []);
    AssertEquals(cKerned[i], 0, Answered('AVATAR To', cLine));
    CheckAlike('AVATAR To Ty We', cLine);
  end;
  if seen = 0 then Ignore('none of the fonts this is about is installed here');
end;

procedure TTyPlainTextTest.TestOtherScriptsAreLeftToTheSystem;
const
  cOther: array[0..9] of string = ('عربي', 'עברית', 'हिन्दी', 'ไทย', 'e'#$CC#$81'a', '한국어 텍스트',
    '😀', 'a'#9'b', 'one'#10'two', 'a'#$E2#$80#$8D'b');
var
  i: Integer;
begin
  NeedAPlainFont;
  UseFont(FPlain[0], 16, []);
  for i := 0 to High(cOther) do
  begin
    AssertEquals(cOther[i], 0, Answered(cOther[i], cLine));
    AssertEquals('among plain ones: ' + cOther[i], 0, Answered('中文' + cOther[i], cLine));
  end;
end;

procedure TTyPlainTextTest.TestACharacterTheFontHasNotIsLeftToTheSystem;
var
  g: array[0..0] of Word;
  w: WideChar;
  i: Integer;
begin
  { a Chinese character in a font without any: another font helps out, and only the system knows
    which. Marlett has letters and no kerning. }
  if Screen.Fonts.IndexOf('Marlett') >= 0 then
  begin
    UseFont('Marlett', 16, []);
    AssertEquals('中', 0, Answered('中', cLine));
  end;
  NeedAPlainFont;
  { the first character of the range that the font here has not got }
  UseFont(FPlain[0], 16, []);
  FBmp.Canvas.TextWidth('a');
  for i := $3400 to $4DBF do
  begin
    w := WideChar(i);
    if (GetGlyphIndicesW(FBmp.Canvas.Handle, @w, 1, @g[0], 1) = 1) and (g[0] = $FFFF) then
    begin
      AssertEquals('one the font has not', 0, Answered('中' + UTF8Encode(UnicodeString(w)), cLine));
      Exit;
    end;
  end;
end;

procedure TTyPlainTextTest.TestOtherWaysOfDrawingAreLeftToTheSystem;
begin
  NeedAPlainFont;
  UseFont(FPlain[0], 16, []);
  { GetTextExtentPoint has no flags: that one question is answered }
  AssertEquals('a prefix may be meant', 1, Answered('文件&F', DT_SINGLELINE));
  AssertEquals('several lines', 1, Answered('文件', DT_NOPREFIX));
  AssertEquals('words wrapped', 1, Answered('文件', DT_NOPREFIX or DT_WORDBREAK));
  AssertEquals('an ellipsis', 1, Answered('文件', cLine or DT_END_ELLIPSIS));
  AssertEquals('centred', 1, Answered('文件', cLine or DT_CENTER));
  AssertEquals('from right to left', 1, Answered('文件', cLine or DT_RTLREADING));
  UseFont(FPlain[0], 16, [fsItalic]);
  AssertEquals('slanted', 0, Answered('文件', cLine));
  UseFont(FPlain[0], 16, [fsUnderline]);
  AssertEquals('underlined: measured, not drawn', 2, Answered('文件', cLine));
  CheckAlike('文件', cLine);
  UseFont(FPlain[0], 16, [fsStrikeOut]);
  AssertEquals('struck out: measured, not drawn', 2, Answered('文件', cLine));
  UseFont(FPlain[0], 16, []);
  FBmp.Canvas.Font.Orientation := 900;
  AssertEquals('turned', 0, Answered('文件', cLine));
  FBmp.Canvas.Font.Orientation := 0;
  FBmp.Canvas.TextWidth('a');
  Windows.SetTextCharacterExtra(FBmp.Canvas.Handle, 3);
  AssertEquals('spaced out', 0, Answered('文件', cLine));
  Windows.SetTextCharacterExtra(FBmp.Canvas.Handle, 0);
  Windows.SetTextAlign(FBmp.Canvas.Handle, TA_RIGHT);
  AssertEquals('from the right edge', 0, Answered('文件', cLine));
  Windows.SetTextAlign(FBmp.Canvas.Handle, 0);
  AssertEquals('and as usual again', 3, Answered('文件', cLine));
end;

procedure TTyPlainTextTest.TestALineTooLongIsLeftToTheSystem;
begin
  NeedAPlainFont;
  UseFont(FPlain[0], 12, []);
  AssertEquals('1024 bytes', 3, Answered(StringOfChar('a', 1024), cLine));
  AssertEquals('one more', 0, Answered(StringOfChar('a', 1025), cLine));
  AssertEquals('nothing', 0, Answered('', cLine));
end;

procedure TTyPlainTextTest.TestOutsideTheLibrarysTextNothingChanges;
var
  before: Integer;
  r: TRect;
  s: string;
begin
  NeedAPlainFont;
  UseFont(FPlain[0], 13, []);
  before := TyWin32PlainTextAnswered;
  s := '访问量';
  r := Rect(0, 0, 0, 0);
  LCLIntf.DrawText(FBmp.Canvas.Handle, PChar(s), Length(s), r, cLine or DT_CALCRECT);
  FBmp.Canvas.TextWidth(s);
  FBmp.Canvas.TextOut(1, 1, s);
  AssertEquals('an application''s own text', before, TyWin32PlainTextAnswered);
  { where the widgetset is one of ours for good, the call comes here all the same }
  TyWin32TestSwapWidgetset(True);
  try
    LCLIntf.DrawText(FBmp.Canvas.Handle, PChar(s), Length(s), r, cLine or DT_CALCRECT);
    FBmp.Canvas.TextWidth(s);
    AssertEquals('with our widgetset too', before, TyWin32PlainTextAnswered);
    TyGlyphTextBegin;
    LCLIntf.DrawText(FBmp.Canvas.Handle, PChar(s), Length(s), r, cLine or DT_CALCRECT);
    TyGlyphTextEnd;
    AssertEquals('and while an icon is drawn', before, TyWin32PlainTextAnswered);
    TyPlainTextBegin;
    LCLIntf.DrawText(FBmp.Canvas.Handle, PChar(s), Length(s), r, cLine or DT_CALCRECT);
    TyPlainTextEnd;
    AssertEquals('but for the library''s', before + 1, TyWin32PlainTextAnswered);
  finally
    TyWin32TestSwapWidgetset(False);
  end;
end;

procedure TTyPlainTextTest.TestTheLibraryMeasuresAndPaintsThatWay;
var
  before, w, h: Integer;
  P: TTyPainter;
  s: string;
begin
  NeedAPlainFont;
  TyInvalidateTextMeasureCache;
  before := TyWin32PlainTextAnswered;
  TyMeasureTextBlock('访问量趋势', FPlain[0], 13, 400, 96, 0, 0, w, h);
  AssertTrue('a caption is measured', TyWin32PlainTextAnswered > before);
  before := TyWin32PlainTextAnswered;
  s := TyWrapTextToWidth('近7天各渠道访问量占比与活跃用户', FPlain[0], 13, 400, 96, 90);
  AssertTrue('wrapped', (Pos(#10, s) > 0) and (TyWin32PlainTextAnswered > before));
  UseFont(FPlain[0], 13, []);
  before := TyWin32PlainTextAnswered;
  AssertTrue('a word wider than the line is broken', TyOverlongWordHead('AVeryLongIdentifierIndeed', 60, FBmp.Canvas) < 25);
  AssertTrue('and measured this way', TyWin32PlainTextAnswered > before);
  before := TyWin32PlainTextAnswered;
  P := TTyPainter.Create;
  try
    P.BeginPaint(FBmp.Canvas, Rect(0, 0, 300, 40), 96);
    P.DrawText(Rect(5, 5, 290, 35), '运营待办事项', FPlain[0], 13, 700, TyRGBA(10, 20, 30, 255), taLeftJustify,
      tlCenter, False);
    P.EndPaint;
  finally
    P.Free;
  end;
  AssertTrue('and painted', TyWin32PlainTextAnswered >= before + 2);
end;

procedure TTyPlainTextTest.TestTheControlsMeasureThatWay;

  { AClass with a Chinese caption asked for its size: how much of it by the numbers }
  function Asked(AClass: TControlClass): Integer;
  var
    c: TControl;
    w, h: Integer;
    s: string;
  begin
    c := AClass.Create(nil);
    try
      c.Caption := '同步联系人';
      TyInvalidateTextMeasureCache;
      Result := TyWin32PlainTextAnswered;
      w := 0;
      h := 0;
      c.GetPreferredSize(w, h, True);
      Result := TyWin32PlainTextAnswered - Result;
      s := IntToStr(w) + 'x' + IntToStr(h);
      { and the size is what it was }
      TyWin32PlainTextByNumber := False;
      TyInvalidateTextMeasureCache;
      w := 0;
      h := 0;
      c.GetPreferredSize(w, h, True);
      TyWin32PlainTextByNumber := True;
      AssertEquals(AClass.ClassName, IntToStr(w) + 'x' + IntToStr(h), s);
    finally
      c.Free;
    end;
  end;

const
  cClasses: array[0..4] of TControlClass = (TTyCheckBox, TTyLinkLabel, TTyTag, TTyGlowLabel, TTyShadowLabel);
  { a canvas asked, the renderer asked, or both }
  cCalls: array[0..4] of Integer = (2, 1, 2, 1, 1);
var
  i: Integer;
begin
  NeedAPlainFont;
  TyFallbackFontName := FPlain[0];
  for i := 0 to High(cClasses) do
    AssertTrue(cClasses[i].ClassName, Asked(cClasses[i]) >= cCalls[i]);
end;

procedure TTyPlainTextTest.TestAPaintedTextIsAsBefore;

  function Painted(AByNumber: Boolean; ASize, AWeight: Integer; const AText: string; AInk: TTyColor): TBGRABitmap;
  var
    P: TTyPainter;
  begin
    TyInvalidateTextMeasureCache;
    TyWin32PlainTextByNumber := AByNumber;
    FBmp.Canvas.Brush.Color := RGBToColor(240, 244, 250);
    if TyRedOf(AInk) > 128 then FBmp.Canvas.Brush.Color := RGBToColor(30, 32, 40);
    FBmp.Canvas.FillRect(0, 0, FBmp.Width, FBmp.Height);
    P := TTyPainter.Create;
    try
      P.BeginPaint(FBmp.Canvas, Rect(0, 0, 400, 50), 96);
      P.DrawText(Rect(5, 5, 390, 45), AText, FPlain[0], ASize, AWeight, AInk, taCenter, tlCenter, True);
      P.EndPaint;
    finally
      P.Free;
    end;
    TyWin32PlainTextByNumber := True;
    Result := TBGRABitmap.Create(FBmp);
  end;

var
  t, i: Integer;
  a, b: TBGRABitmap;
  ink: TTyColor;
begin
  NeedAPlainFont;
  for t := 0 to High(cCaptions) do
    for i := 0 to 1 do
    begin
      if i = 0 then ink := TyRGBA(20, 24, 40, 255) else ink := TyRGBA(230, 232, 240, 200);
      a := Painted(False, 12 + t mod 9, 400 + 300 * (t mod 2), cCaptions[t], ink);
      b := Painted(True, 12 + t mod 9, 400 + 300 * (t mod 2), cCaptions[t], ink);
      try
        CheckPixels(cCaptions[t], a, b);
      finally
        a.Free;
        b.Free;
      end;
    end;
end;

procedure TTyPlainTextTest.TestAFontIsReadOnce;
var
  before, i: Integer;
begin
  NeedAPlainFont;
  TyInvalidateTextMeasureCache;
  before := TyWin32PlainFacesRead;
  for i := 10 to 40 do
  begin
    UseFont(FPlain[0], i, []);
    Answered('文件', cLine);
  end;
  AssertEquals('one face, whatever its size', 1, TyWin32PlainFacesRead - before);
  UseFont(FPlain[0], 12, [fsBold]);
  Answered('文件', cLine);
  AssertEquals('the bold one is another', 2, TyWin32PlainFacesRead - before);
  TyInvalidateTextMeasureCache;
  Answered('文件', cLine);
  AssertEquals('a name may stand for another font after fonts changed', 3, TyWin32PlainFacesRead - before);
end;

procedure TTyPlainTextTest.TestTheWidgetsetIsWhatItWasBefore;
var
  ours: Boolean;
  before: TClass;
begin
  for ours := False to True do
  begin
    TyWin32TestSwapWidgetset(ours);
    before := WidgetSet.ClassType;
    TyPlainTextBegin;
    TyGlyphTextBegin;
    TyGlyphTextEnd;
    if FPlain.Count > 0 then
    begin
      UseFont(FPlain[0], 13, []);
      AssertEquals('whichever of the two it is, and after an icon', 3, Answered('文件', cLine));
    end;
    TyPlainTextEnd;
    AssertTrue('the same class again', WidgetSet.ClassType = before);
  end;
end;
{$ENDIF}

initialization
  {$IFDEF LCLWin32}
  RegisterTest(TTyPlainTextTest);
  {$ENDIF}
end.
