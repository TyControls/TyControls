unit test.win32.glyphtext;
{$mode objfpc}{$H+}

{ Win32: an icon is measured and drawn by the number of its glyph (#659). Asked about a character
  of the private use area, the system works through the widths of all its neighbours in the font
  first, some milliseconds for the first icon of each neighbourhood at each size. The picture has
  to be the one the character gives. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Types, Forms, Graphics, InterfaceBase, LCLIntf, LazUTF8, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.PlatformWS, tyControls.IconFont,
  tyControls.Icons.Lucide
  {$IFDEF LCLWin32}, tyControls.Win32WS{$ENDIF};

type
  TTyGlyphTextTest = class(TTestCase)
  {$IFDEF LCLWin32}
  private
    FClass: TClass;
    { the picture of AFont's AName with the numbers in use or not, never from a kept mask }
    function Picture(AFont: TTyCustomIconFont; const AName: string; ASize: Integer;
      AByIndex: Boolean): TBGRABitmap;
    function MeasuredAndDrawn(const AText: string; AFont: TFont; AFlags: Cardinal;
      AInScope: Boolean; out ARect: TRect): TBitmap;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheIconsLookAsTheirCharactersDraw;
    procedure TestAGlyphTheFontHasNotIsLeftToTheSystem;
    procedure TestALetterIsLeftToTheSystem;
    procedure TestOtherTextIsLeftToTheSystem;
    procedure TestWhatTheNumberCannotSayIsLeftToTheSystem;
    procedure TestTheRectangleIsTheOneOfTheCharacter;
    procedure TestAFontWithADescentAndAPageOfItsOwn;
    procedure TestTheWidgetsetIsWhatItWasBefore;
  {$ENDIF}
  end;

implementation

{$IFDEF LCLWin32}
var
  WidgetSetReady: Boolean = False;

procedure TTyGlyphTextTest.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  FClass := WidgetSet.ClassType;
  TyWin32GlyphsByIndex := True;
end;

procedure TTyGlyphTextTest.TearDown;
begin
  TyWin32GlyphsByIndex := True;
  TyWin32TestSwapWidgetset(FClass.ClassName = 'TTyWin32WidgetSet');
  TyInvalidateTextMeasureCache;
end;

function Differ(A, B: TBGRABitmap): Integer;
var
  p, q: PBGRAPixel;
  i: Integer;
begin
  if (A.Width <> B.Width) or (A.Height <> B.Height) then Exit(MaxInt);
  Result := 0;
  p := A.Data;
  q := B.Data;
  for i := 1 to A.NbPixels do
  begin
    if PCardinal(p)^ <> PCardinal(q)^ then Inc(Result);
    Inc(p);
    Inc(q);
  end;
end;
function TTyGlyphTextTest.Picture(AFont: TTyCustomIconFont; const AName: string; ASize: Integer;
  AByIndex: Boolean): TBGRABitmap;
begin
  TyInvalidateTextMeasureCache;   { and with it the kept masks }
  TyWin32GlyphsByIndex := AByIndex;
  try
    Result := AFont.RenderGlyph(AName, ASize, TyRGBA(20, 60, 200, 255));
  finally
    TyWin32GlyphsByIndex := True;
  end;
end;

procedure TTyGlyphTextTest.TestTheIconsLookAsTheirCharactersDraw;
const
  cSizes: array[0..6] of Integer = (11, 16, 20, 24, 33, 48, 96);
var
  f: TTyCustomIconFont;
  names: TStrings;
  i, k, n: Integer;
  want, got: TBGRABitmap;
begin
  f := TyLucideFont;
  names := f.GlyphNames;
  AssertTrue('the pack is there', names.Count > 1000);
  i := 5;
  while i < names.Count do
  begin
    for k := 0 to High(cSizes) do
    begin
      n := TyWin32GlyphsAnswered;
      want := Picture(f, names[i], cSizes[k], False);
      try
        AssertEquals('by the character: none by number', n, TyWin32GlyphsAnswered);
        got := Picture(f, names[i], cSizes[k], True);
        try
          AssertTrue('by number', TyWin32GlyphsAnswered > n);
          AssertEquals(Format('%s at %d px: pixels that differ', [names[i], cSizes[k]]), 0,
            Differ(want, got));
        finally
          got.Free;
        end;
      finally
        want.Free;
      end;
    end;
    Inc(i, 149);
  end;
end;

procedure TTyGlyphTextTest.TestAGlyphTheFontHasNotIsLeftToTheSystem;
var
  f: TTyIconFont;
  n: Integer;
  want, got: TBGRABitmap;
begin
  f := TTyIconFont.Create(nil);
  try
    f.FontFamily := TyLucideFont.FontFamily;
    f.MapGlyph('nothing', $F8F0);   { private use, and not one of the pack's }
    n := TyWin32GlyphsAnswered;
    want := Picture(f, 'nothing', 24, False);
    got := Picture(f, 'nothing', 24, True);
    try
      AssertEquals('the system draws it, from whatever font has it', n, TyWin32GlyphsAnswered);
      AssertEquals('pixels that differ', 0, Differ(want, got));
    finally
      want.Free;
      got.Free;
    end;
  finally
    f.Free;
  end;
end;

procedure TTyGlyphTextTest.TestALetterIsLeftToTheSystem;
var
  f: TTyIconFont;
  n: Integer;
begin
  f := TTyIconFont.Create(nil);
  try
    f.FontFamily := 'Arial';
    f.MapGlyph('g', Ord('g'));
    f.MapGlyph('euro', $20AC);
    n := TyWin32GlyphsAnswered;
    Picture(f, 'g', 24, True).Free;
    Picture(f, 'euro', 24, True).Free;
    AssertEquals(n, TyWin32GlyphsAnswered);
  finally
    f.Free;
  end;
end;

function TTyGlyphTextTest.MeasuredAndDrawn(const AText: string; AFont: TFont; AFlags: Cardinal;
  AInScope: Boolean; out ARect: TRect): TBitmap;
var
  R: TRect;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf32bit;
  Result.SetSize(160, 120);
  Result.Canvas.Brush.Color := clWhite;
  Result.Canvas.FillRect(0, 0, 160, 120);
  Result.Canvas.Brush.Style := bsClear;
  Result.Canvas.Font := AFont;
  if AInScope then TyGlyphTextBegin;
  try
    ARect := Types.Rect(20, 10, 60, 50);
    LCLIntf.DrawText(Result.Canvas.Handle, PChar(AText), Length(AText), ARect,
      AFlags or DT_CALCRECT);
    R := Types.Rect(20, 10, 60, 50);
    LCLIntf.DrawText(Result.Canvas.Handle, PChar(AText), Length(AText), R, AFlags);
  finally
    if AInScope then TyGlyphTextEnd;
  end;
end;

procedure TTyGlyphTextTest.TestOtherTextIsLeftToTheSystem;
var
  fnt: TFont;
  n: Integer;
  R: TRect;
begin
  fnt := TFont.Create;
  try
    fnt.Name := TyLucideFont.FontFamily;
    fnt.Height := 48;
    TyWin32TestSwapWidgetset(True);
    n := TyWin32GlyphsAnswered;
    MeasuredAndDrawn(TyLucideFont.GlyphText('moon'), fnt, DT_SINGLELINE or DT_NOPREFIX, False, R).Free;
    AssertEquals('an icon''s character drawn by somebody else', n, TyWin32GlyphsAnswered);
    MeasuredAndDrawn(TyLucideFont.GlyphText('moon') + TyLucideFont.GlyphText('sun'), fnt,
      DT_SINGLELINE or DT_NOPREFIX, True, R).Free;
    AssertEquals('two of them', n, TyWin32GlyphsAnswered);
    MeasuredAndDrawn('ab' + TyLucideFont.GlyphText('moon'), fnt, DT_SINGLELINE or DT_NOPREFIX, True, R).Free;
    AssertEquals('one among letters', n, TyWin32GlyphsAnswered);
  finally
    fnt.Free;
  end;
end;

{ For every way the call can be made: what is answered by number is what the character gives, and
  what is not is left alone. }
procedure TTyGlyphTextTest.TestWhatTheNumberCannotSayIsLeftToTheSystem;
type
  TWay = record
    Flags: Cardinal;
    Style: TFontStyles;
    Turned, ByNumber: Boolean;
  end;
const
  cPlain = DT_SINGLELINE or DT_NOPREFIX;
  cWays: array[0..8] of TWay = (
    (Flags: cPlain;                   Style: [];         Turned: False; ByNumber: True),
    (Flags: cPlain or DT_NOCLIP;      Style: [];         Turned: False; ByNumber: True),
    (Flags: cPlain or DT_CENTER;      Style: [];         Turned: False; ByNumber: False),
    (Flags: cPlain or DT_RIGHT;       Style: [];         Turned: False; ByNumber: False),
    (Flags: cPlain or DT_VCENTER;     Style: [];         Turned: False; ByNumber: False),
    (Flags: DT_NOPREFIX;              Style: [];         Turned: False; ByNumber: False),
    (Flags: cPlain;                   Style: [fsItalic]; Turned: False; ByNumber: False),
    (Flags: cPlain;                   Style: [fsUnderline]; Turned: False; ByNumber: False),
    (Flags: cPlain;                   Style: [];         Turned: True;  ByNumber: False));
var
  fnt: TFont;
  i, n, x, y, bad: Integer;
  R, want: TRect;
  a, b: TBitmap;
begin
  fnt := TFont.Create;
  try
    for i := 0 to High(cWays) do
    begin
      fnt.Name := TyLucideFont.FontFamily;
      fnt.Height := 52;            { taller than the rectangle: a clip shows }
      fnt.Style := cWays[i].Style;
      if cWays[i].Turned then fnt.Orientation := 200 else fnt.Orientation := 0;
      a := MeasuredAndDrawn(TyLucideFont.GlyphText('house'), fnt, cWays[i].Flags, False, want);
      n := TyWin32GlyphsAnswered;
      b := MeasuredAndDrawn(TyLucideFont.GlyphText('house'), fnt, cWays[i].Flags, True, R);
      try
        if cWays[i].ByNumber then
          AssertEquals(Format('way %d: measured and drawn by number', [i]), n + 2, TyWin32GlyphsAnswered)
        else
          AssertEquals(Format('way %d: left alone', [i]), n, TyWin32GlyphsAnswered);
        AssertTrue(Format('way %d: the rectangle', [i]), Types.EqualRect(want, R));
        bad := 0;
        for y := 0 to 119 do
          for x := 0 to 159 do
            if a.Canvas.Pixels[x, y] <> b.Canvas.Pixels[x, y] then Inc(bad);
        AssertEquals(Format('way %d: pixels that differ', [i]), 0, bad);
      finally
        a.Free;
        b.Free;
      end;
    end;
  finally
    fnt.Free;
  end;
end;

procedure TTyGlyphTextTest.TestTheRectangleIsTheOneOfTheCharacter;
const
  cNames: array[0..5] of string = ('moon', 'house', 'x', 'layout-dashboard', 'minus', 'users');
var
  fnt: TFont;
  i, h: Integer;
  want, R: TRect;
begin
  fnt := TFont.Create;
  try
    fnt.Name := TyLucideFont.FontFamily;
    for i := 0 to High(cNames) do
      for h := 1 to 12 do
      begin
        if Odd(h) then fnt.Height := h * 11 else fnt.Height := -h * 11;
        MeasuredAndDrawn(TyLucideFont.GlyphText(cNames[i]), fnt, DT_SINGLELINE or DT_NOPREFIX,
          False, want).Free;
        MeasuredAndDrawn(TyLucideFont.GlyphText(cNames[i]), fnt, DT_SINGLELINE or DT_NOPREFIX,
          True, R).Free;
        AssertTrue(Format('%s at %d', [cNames[i], fnt.Height]), Types.EqualRect(want, R));
      end;
  finally
    fnt.Free;
  end;
end;

{ Lucide's glyphs fill the line from top to bottom. Wingdings has a descent, and its characters are
  those of a symbol font, which stand in the private use area at $F020..$F0FF. }
procedure TTyGlyphTextTest.TestAFontWithADescentAndAPageOfItsOwn;
const
  cChars: array[0..4] of Integer = ($F04A, $F028, $F0E0, $F0FC, $F06C);
var
  fnt: TFont;
  i, h, n, x, y, bad: Integer;
  want, R: TRect;
  a, b: TBitmap;
  s: string;
begin
  if Screen.Fonts.IndexOf('Wingdings') < 0 then Exit;   { every Windows has it }
  fnt := TFont.Create;
  try
    fnt.Name := 'Wingdings';
    for i := 0 to High(cChars) do
      for h := 1 to 4 do
      begin
        fnt.Height := h * 17;
        s := UnicodeToUTF8(Cardinal(cChars[i]));
        a := MeasuredAndDrawn(s, fnt, DT_SINGLELINE or DT_NOPREFIX or DT_NOCLIP, False, want);
        n := TyWin32GlyphsAnswered;
        b := MeasuredAndDrawn(s, fnt, DT_SINGLELINE or DT_NOPREFIX or DT_NOCLIP, True, R);
        try
          AssertEquals('by number', n + 2, TyWin32GlyphsAnswered);
          AssertTrue(Format('%x at %d: %d x %d, not %d x %d', [cChars[i], fnt.Height,
            want.Right - want.Left, want.Bottom - want.Top, R.Right - R.Left, R.Bottom - R.Top]),
            Types.EqualRect(want, R));
          bad := 0;
          for y := 0 to 119 do
            for x := 0 to 159 do
              if a.Canvas.Pixels[x, y] <> b.Canvas.Pixels[x, y] then Inc(bad);
          AssertEquals(Format('%x at %d: pixels that differ', [cChars[i], fnt.Height]), 0, bad);
        finally
          a.Free;
          b.Free;
        end;
      end;
  finally
    fnt.Free;
  end;
end;

procedure TTyGlyphTextTest.TestTheWidgetsetIsWhatItWasBefore;
var
  ours: Boolean;
  before: TClass;
  n: Integer;
begin
  for ours := False to True do
  begin
    TyWin32TestSwapWidgetset(ours);
    before := WidgetSet.ClassType;
    n := TyWin32GlyphsAnswered;
    Picture(TyLucideFont, 'house', 24, True).Free;
    AssertTrue('by number, whichever of the two it is', TyWin32GlyphsAnswered > n);
    AssertTrue('the same class again', WidgetSet.ClassType = before);
    TyGlyphTextBegin;
    TyGlyphTextBegin;
    TyGlyphTextEnd;
    try
      AssertEquals('the rule for the sizes of forms is not touched',
        ours, WidgetSet.ClassName = 'TTyWin32WidgetSet');
    finally
      TyGlyphTextEnd;
    end;
    AssertTrue('nested', WidgetSet.ClassType = before);
  end;
end;
{$ENDIF}

initialization
  {$IFDEF LCLWin32}
  RegisterTest(TTyGlyphTextTest);
  {$ENDIF}
end.
