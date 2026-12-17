unit test.memo.wrap;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Controls, Graphics, LCLType, LazUTF8,
  BGRABitmap, BGRABitmapTypes, fpcunit, testregistry,
  tyControls.Types, tyControls.Controller, tyControls.Base,
  tyControls.ScrollBar, tyControls.Memo;
type
  { Probe subclass exposing the wrap-render surface for headless pixel tests.
    WordWrap=True draws one TTyVisualRow segment per painted row; the wrap point
    must match the draw clip (ContentRect.Right - SBWidth). Everything is pure
    measurement + an offscreen RenderTo into a TBitmap, then read back as BGRA. }
  TTyMemoWrapProbe = class(TTyMemo)
  public
    procedure ProbeSetWordWrap(AValue: Boolean);
    function ProbeWordWrap: Boolean;
    function ProbeLineHeight(APPI: Integer): Integer;
    function ProbeContentWidthFor(APPI: Integer): Integer;
    function ProbeTotalVisualRows(APPI: Integer): Integer;
    function ProbeVisibleRows: Integer;
    function ProbeBuildVisualRows(AContentWidth, APPI: Integer): TTyVisualRowArray;
    function ProbeMeasureLineWidths(const ALine: string; APPI: Integer): TTyIntArray;
    procedure ProbeRenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    // The embedded vertical scrollbar (nil until first overflow), found by type.
    function ProbeScrollBar: TTyScrollBar;
    // Device-px width subtracted for a visible scrollbar (0 when hidden); the
    // SAME term RenderTo uses to clip the row and ContentWidthFor uses to wrap.
    function ProbeSBWidth(APPI: Integer): Integer;
    procedure ProbeUpdateScrollBar;
    procedure ProbeInvalidateVisualRows;
    // Force the SINGLE-CALL hidden->visible flip: hide the bar (if it exists),
    // invalidate the row cache so the next build runs at the WIDE (no-scrollbar)
    // content width, then call UpdateScrollBar exactly once. This reproduces the
    // SBWidth-feedback path in isolation (no prior convergence call), so the range
    // it leaves must already cover every settled (narrow-width) visual row.
    procedure ProbeForceHiddenThenUpdateOnce;
    function ProbePrefixMeasures: Integer;
    function ProbePrefixWidthAt(const ALine: string; ACol: Integer): Integer;
    procedure ProbeWrapsKept(out ALines, AWidths: Integer);
    function ProbeLineWidthsCalls: Integer;
    procedure ProbeClick(X, Y: Integer);
    procedure ProbePress(X, Y: Integer);
    procedure ProbeDrag(X, Y: Integer);
  end;

  TTyMemoWrapTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FMemo: TTyMemoWrapProbe;
    procedure SetUpMemo(const ACss: string; AWidth, AHeight: Integer);
    procedure LoadLines(const AItems: array of string);
    // Render the memo into a fresh black-cleared bitmap of its current bounds and
    // return it as a BGRA bitmap the caller must free.
    function RenderToBGRA(AWidth, AHeight: Integer): TBGRABitmap;
    // True if any pixel in horizontal band [X0..X1] at row Y is "light" (all
    // channels above AThresh) — i.e. text glyphs painted there over a dark bg.
    function BandHasLightPixel(ABmp: TBGRABitmap; Y, X0, X1, AThresh: Integer): Boolean;
    { The rows FMemo has are those of a memo that is given its text now. }
    procedure AssertRowsAsFresh(const AMsg: string);
    { The widths of ALine's prefixes, by a memo that has no part in the test. }
    function WidthsByAnother(const ALine: string): TTyIntArray;
  protected
    procedure TearDown; override;
  published
    procedure TestWrapDrawsTwoRowsForOneLogicalLine;  // (a)
    procedure TestNoGlyphPastContentRightMinusSB;      // (b)
    procedure TestOverLongTokenCharBreaksAcrossRows;   // (c)
    procedure TestToggleWrapReflowsThenRestores;       // (d)
    procedure TestSingleFlipScrollbarRangeCoversAllRows; // (e)
    procedure TestFirstCreationScrollbarRangeCoversAllRows; // (e2)
    procedure TestWrapBreaksAtCJKNotEarlySpace;        // (f)
    procedure TestWrapKeepsCJKPunctuationOffTheEdges;  // (g) #339
    // #592: widths are measured where a row can end, not at every character
    procedure TestEveryRowIsAsLongAsItsWidthAllows;
    procedure TestAWordWiderThanTheMemoIsCutAtEveryWidth;
    procedure TestALongTextIsWrappedWithFewMeasurements;
    procedure TestAnEditMeasuresItsOwnLineOnly;
    procedure TestEditedRowsAreThoseOfTheTextSetAfresh;
    procedure TestAnEditKeepsTheWidthsUpToItAndNoMore;
    procedure TestAnotherFontWrapsAnew;
    procedure TestAClickOnALongLineMeasuresLittle;
    procedure TestWhatWasTypedOverIsForgotten;
    procedure TestALargeTextKeepsABoundedNumberOfWidths;
    procedure TestADragAlongALineMeasuresItOnce;
    procedure TestADragAcrossLinesMeasuresThemOnce;
    procedure TestAPrefixIsCountedInCharacters;
    procedure TestAWrappedRowIsAlignedByItsOwnWidth;
    procedure TestTheSelectionOfAWrappedRowIsWhereItsTextIs;
  end;

implementation

{ TTyMemoWrapProbe }

procedure TTyMemoWrapProbe.ProbeSetWordWrap(AValue: Boolean);
begin
  WordWrap := AValue;
end;

function TTyMemoWrapProbe.ProbeWordWrap: Boolean;
begin
  Result := WordWrap;
end;

function TTyMemoWrapProbe.ProbeLineHeight(APPI: Integer): Integer;
begin
  Result := LineHeight(APPI);
end;

function TTyMemoWrapProbe.ProbeContentWidthFor(APPI: Integer): Integer;
begin
  Result := ContentWidthFor(APPI);
end;

function TTyMemoWrapProbe.ProbeTotalVisualRows(APPI: Integer): Integer;
begin
  Result := TotalVisualRows(APPI);
end;

function TTyMemoWrapProbe.ProbeVisibleRows: Integer;
begin
  Result := VisibleRows;
end;

function TTyMemoWrapProbe.ProbeBuildVisualRows(AContentWidth, APPI: Integer): TTyVisualRowArray;
begin
  Result := BuildVisualRows(AContentWidth, APPI);
end;

function TTyMemoWrapProbe.ProbeMeasureLineWidths(const ALine: string; APPI: Integer): TTyIntArray;
begin
  Result := MeasureLineWidths(ALine, APPI);
end;

procedure TTyMemoWrapProbe.ProbeRenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  RenderTo(ACanvas, ARect, APPI);
end;

function TTyMemoWrapProbe.ProbeScrollBar: TTyScrollBar;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to ControlCount - 1 do
    if Controls[i] is TTyScrollBar then
    begin
      Result := TTyScrollBar(Controls[i]);
      Exit;
    end;
end;

function TTyMemoWrapProbe.ProbeSBWidth(APPI: Integer): Integer;
var
  SB: TTyScrollBar;
begin
  SB := ProbeScrollBar;
  if (SB <> nil) and SB.Visible then
    Result := MulDiv(12, APPI, 96)
  else
    Result := 0;
end;

procedure TTyMemoWrapProbe.ProbeUpdateScrollBar;
begin
  UpdateScrollBar;
end;

procedure TTyMemoWrapProbe.ProbeInvalidateVisualRows;
begin
  InvalidateVisualRows;
end;

procedure TTyMemoWrapProbe.ProbeForceHiddenThenUpdateOnce;
var
  SB: TTyScrollBar;
begin
  SB := ProbeScrollBar;
  if SB <> nil then
    SB.Visible := False;           // pretend the bar was hidden going in
  InvalidateVisualRows;            // next build runs at the WIDE content width
  UpdateScrollBar;                 // single hidden->visible flip (the SBWidth path)
end;

function TTyMemoWrapProbe.ProbePrefixMeasures: Integer;
begin
  Result := FPrefixMeasures;
end;

function TTyMemoWrapProbe.ProbePrefixWidthAt(const ALine: string; ACol: Integer): Integer;
begin
  Result := PrefixWidthAt(ALine, ACol, 96);
end;

procedure TTyMemoWrapProbe.ProbeWrapsKept(out ALines, AWidths: Integer);
begin
  WrapsKept(ALines, AWidths);
end;

function TTyMemoWrapProbe.ProbeLineWidthsCalls: Integer;
begin
  Result := FMeasureLineWidthsCalls;
end;

procedure TTyMemoWrapProbe.ProbeClick(X, Y: Integer);
begin
  MouseDown(mbLeft, [ssLeft], X, Y);
  MouseUp(mbLeft, [], X, Y);
end;

procedure TTyMemoWrapProbe.ProbePress(X, Y: Integer);
begin
  MouseDown(mbLeft, [ssLeft], X, Y);
end;

procedure TTyMemoWrapProbe.ProbeDrag(X, Y: Integer);
begin
  MouseMove([ssLeft], X, Y);
end;

{ TTyMemoWrapTest }

procedure TTyMemoWrapTest.SetUpMemo(const ACss: string; AWidth, AHeight: Integer);
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(ACss);
  FMemo := TTyMemoWrapProbe.Create(nil);
  FMemo.Controller := FCtl;
  FMemo.Font.PixelsPerInch := 96;   // pin 96; macOS default is 72
  FMemo.SetBounds(0, 0, AWidth, AHeight);
end;

procedure TTyMemoWrapTest.LoadLines(const AItems: array of string);
var
  L: TStringList;
  i: Integer;
begin
  L := TStringList.Create;
  try
    for i := Low(AItems) to High(AItems) do
      L.Add(AItems[i]);
    FMemo.Lines := L;
  finally
    L.Free;
  end;
end;

function TTyMemoWrapTest.RenderToBGRA(AWidth, AHeight: Integer): TBGRABitmap;
var
  Bmp: TBitmap;
begin
  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(AWidth, AHeight);
    Bmp.Canvas.Brush.Color := clBlack;
    Bmp.Canvas.FillRect(0, 0, AWidth, AHeight);
    FMemo.ProbeRenderTo(Bmp.Canvas, Rect(0, 0, AWidth, AHeight), 96);
    Result := TBGRABitmap.Create(Bmp);
  finally
    Bmp.Free;
  end;
end;

function TTyMemoWrapTest.BandHasLightPixel(ABmp: TBGRABitmap; Y, X0, X1, AThresh: Integer): Boolean;
var
  x: Integer;
  Px: TBGRAPixel;
begin
  Result := False;
  if (Y < 0) or (Y >= ABmp.Height) then Exit;
  if X0 < 0 then X0 := 0;
  if X1 >= ABmp.Width then X1 := ABmp.Width - 1;
  for x := X0 to X1 do
  begin
    Px := ABmp.GetPixel(x, Y);
    if (Px.red > AThresh) and (Px.green > AThresh) and (Px.blue > AThresh) then
      Exit(True);
  end;
end;

procedure TTyMemoWrapTest.TearDown;
begin
  FMemo.Free;
  FMemo := nil;
  FCtl.Free;
  FCtl := nil;
end;

// (a) WordWrap=True, narrow memo: a long logical line 'one two three four five'
// renders across >= 2 VISUAL ROWS — light-pixel text bands at BOTH y=ContentTop
// (row 0) AND y=ContentTop+LH (row 1), proving ONE logical line occupies two
// rows. Padding 0 so ContentTop = 0 and content width == control width.
procedure TTyMemoWrapTest.TestWrapDrawsTwoRowsForOneLogicalLine;
var
  Reread: TBGRABitmap;
  Rows: TTyVisualRowArray;
  Line: string;
  W: TTyIntArray;
  LH, CW, Y0, Y1, ContentTop: Integer;
begin
  SetUpMemo('TyMemo { background:#101010; color:#F0F0F0; border-width:0px; padding:0px; font-size:14px; }',
    200, 120);
  FMemo.ProbeSetWordWrap(True);
  Line := 'one two three four five';
  LoadLines([Line]);
  W := FMemo.ProbeMeasureLineWidths(Line, 96);
  // Content width fitting only part of the line -> forces a wrap into >= 2 rows.
  CW := (W[7] + W[High(W)]) div 2;
  FMemo.SetBounds(0, 0, CW, 120);    // control width == content width (padding 0)
  Rows := FMemo.ProbeBuildVisualRows(CW, 96);
  AssertTrue('setup: one logical line wraps into >= 2 visual rows', Length(Rows) >= 2);
  AssertEquals('setup: both wrapped rows belong to logical line 0',
    Rows[0].Line, Rows[1].Line);
  LH := FMemo.ProbeLineHeight(96);
  ContentTop := 0;                   // padding 0
  Reread := RenderToBGRA(CW, 120);
  try
    Y0 := ContentTop + LH div 2;          // row 0 mid-band
    Y1 := ContentTop + LH + (LH div 2);   // row 1 mid-band (continuation)
    AssertTrue('row 0 (logical line 0, segment 0) drew text at y=ContentTop',
      BandHasLightPixel(Reread, Y0, 0, CW - 1, 120));
    AssertTrue('row 1 (logical line 0, segment 1) drew text at y=ContentTop+LH',
      BandHasLightPixel(Reread, Y1, 0, CW - 1, 120));
  finally
    Reread.Free;
  end;
end;

// (b) No glyph paints past ContentRect.Right - SBWidth: with a long single line
// wrapping into MANY rows (so the vertical scrollbar appears), the wrap point
// must agree with the draw clip. Assert the gutter band
// [ContentRight - SBWidth .. ContentRight] has NO light pixel on any visible row
// (text never spills under/over the scrollbar). This is the SBWidth-feedback
// guard: BuildVisualRows must wrap at the SAME right edge RenderTo clips to.
procedure TTyMemoWrapTest.TestNoGlyphPastContentRightMinusSB;
var
  Reread: TBGRABitmap;
  Rows: TTyVisualRowArray;
  Wd: TTyIntArray;
  Line: string;
  i, LH, W, H, SBWidth, ContentWidth, ContentRight, GutterX0, GutterX1: Integer;
  y, row, VR, Total, SegWidth, MaxSegWidth: Integer;
  SB: TTyScrollBar;
  AnyLightInGutter: Boolean;
begin
  // Padding 0: ContentRect = full rect, ContentRight = control width.
  W := 160;
  H := 120;
  SetUpMemo('TyMemo { background:#101010; color:#F0F0F0; border-width:0px; padding:0px; font-size:14px; }',
    W, H);
  FMemo.ProbeSetWordWrap(True);
  // One very long no-space token: it CHAR-breaks, so every wrapped segment packs
  // right up to the content-right edge (word-wrap would leave slack and never
  // reach the gutter). This makes the SBWidth-feedback bug observable: if the
  // wrap width and the draw clip disagree by SBWidth, a segment's drawn width
  // exceeds ContentRight-SBWidth and the last glyph spills into the gutter. The
  // token is long enough to wrap past the visible height so the scrollbar shows.
  Line := '';
  for i := 0 to 199 do
    Line := Line + 'X';
  LoadLines([Line]);
  // Render so the scrollbar materialises and the row cache settles at the
  // narrowed (post-scrollbar) content width — the same path Paint takes.
  Reread := RenderToBGRA(W, H);
  try
    SB := FMemo.ProbeScrollBar;
    AssertTrue('setup: vertical scrollbar created for the wrapped overflow', SB <> nil);
    AssertTrue('setup: vertical scrollbar is visible', SB.Visible);
    SBWidth := FMemo.ProbeSBWidth(96);
    AssertTrue('setup: SBWidth > 0', SBWidth > 0);
    Total := FMemo.ProbeTotalVisualRows(96);   // rows at the SETTLED narrow width
    VR := FMemo.ProbeVisibleRows;
    AssertTrue('setup: wraps to more rows than fit', Total > VR);

    // --- Deterministic invariant 1: the wrap width fed to BuildVisualRows is the
    // narrowed (post-scrollbar) content width, so EVERY wrapped segment's drawn
    // pixel width is <= the content width == the clip width (ContentRight-SBWidth).
    // If the wrap used the wider pre-scrollbar width, some segment would exceed it.
    ContentWidth := FMemo.ProbeContentWidthFor(96);
    AssertEquals('wrap width == ContentRight - SBWidth (padding 0)',
      W - SBWidth, ContentWidth);
    Rows := FMemo.ProbeBuildVisualRows(ContentWidth, 96);
    Wd := FMemo.ProbeMeasureLineWidths(Line, 96);
    MaxSegWidth := 0;
    for i := 0 to High(Rows) do
    begin
      SegWidth := Wd[Rows[i].EndCol] - Wd[Rows[i].StartCol];
      if SegWidth > MaxSegWidth then MaxSegWidth := SegWidth;
    end;
    AssertTrue('every wrapped segment fits within the content width (no overrun)',
      MaxSegWidth <= ContentWidth);

    // --- Deterministic invariant 2: the scrollbar range covers ALL settled rows
    // (Max == Total - VR). If the range were computed at the pre-scrollbar wider
    // width it would be too small and the last rows could not scroll into view.
    AssertEquals('scrollbar Max covers all settled visual rows (Total - VR)',
      Total - VR, SB.Max);

    // --- Pixel guard: no glyph paints in the [ContentRight-SBWidth .. mid-SB]
    // gutter on any visible row (text never spills under the scrollbar).
    LH := FMemo.ProbeLineHeight(96);
    ContentRight := W;                       // padding 0
    GutterX0 := ContentRight - SBWidth + 1;
    GutterX1 := ContentRight - SBWidth + (SBWidth div 2);
    AnyLightInGutter := False;
    for row := 0 to (H div LH) do
    begin
      y := row * LH + LH div 2;
      if y >= H then Break;
      if BandHasLightPixel(Reread, y, GutterX0, GutterX1, 120) then
        AnyLightInGutter := True;
    end;
    AssertFalse('no glyph paints in the [ContentRight-SBWidth .. ContentRight] gutter',
      AnyLightInGutter);
  finally
    Reread.Free;
  end;
end;

// (c) Char-break: a 30-char no-space token occupies MULTIPLE visual rows. Assert
// >= 2 rows for the single token AND that light-pixel text appears in both row 0
// and row 1 bands (the continuation chunk is drawn, not clipped away).
procedure TTyMemoWrapTest.TestOverLongTokenCharBreaksAcrossRows;
var
  Reread: TBGRABitmap;
  Rows: TTyVisualRowArray;
  Line: string;
  i, LH, CW, Y0, Y1: Integer;
  Any0, Any1: Boolean;
begin
  SetUpMemo('TyMemo { background:#101010; color:#F0F0F0; border-width:0px; padding:0px; font-size:14px; }',
    200, 120);
  FMemo.ProbeSetWordWrap(True);
  Line := '';
  for i := 1 to 30 do
    Line := Line + 'X';              // 30-char no-space token
  LoadLines([Line]);
  // Narrow content so the token cannot fit on one row (forces char-break).
  CW := 60;
  FMemo.SetBounds(0, 0, CW, 120);
  Rows := FMemo.ProbeBuildVisualRows(CW, 96);
  AssertTrue('30-char token char-breaks into >= 2 rows', Length(Rows) >= 2);
  AssertEquals('all wrapped rows belong to the single logical line 0',
    0, Rows[High(Rows)].Line);
  LH := FMemo.ProbeLineHeight(96);
  Reread := RenderToBGRA(CW, 120);
  try
    { Any row of the glyphs: an X's middle may be thin there, one subpixel to a stroke. }
    Y0 := LH div 2;
    Y1 := LH + (LH div 2);
    Any0 := False;
    Any1 := False;
    for i := -3 to 3 do
    begin
      Any0 := Any0 or BandHasLightPixel(Reread, Y0 + i, 0, CW - 1, 120);
      Any1 := Any1 or BandHasLightPixel(Reread, Y1 + i, 0, CW - 1, 120);
    end;
    AssertTrue('token row 0 drew text', Any0);
    AssertTrue('token continuation drew in row 1 band', Any1);
  finally
    Reread.Free;
  end;
end;

// (d) Toggling WordWrap False -> True -> False reflows then RESTORES: with a long
// line, WordWrap=False is a single visual row (the rest clipped at the right
// edge); True wraps it into >= 2 rows; toggling back to False restores exactly
// one visual row again (single clipped row). Asserts TotalVisualRows for the one
// long line flips 1 -> N -> 1, and the row-1 band has text only while wrapped.
procedure TTyMemoWrapTest.TestToggleWrapReflowsThenRestores;
var
  Reread: TBGRABitmap;
  Line: string;
  W: TTyIntArray;
  LH, CW, Y1, TotalOff1, TotalOn, TotalOff2: Integer;
begin
  SetUpMemo('TyMemo { background:#101010; color:#F0F0F0; border-width:0px; padding:0px; font-size:14px; }',
    200, 120);
  Line := 'one two three four five six seven';
  LoadLines([Line]);
  W := FMemo.ProbeMeasureLineWidths(Line, 96);
  CW := (W[7] + W[High(W)]) div 2;
  FMemo.SetBounds(0, 0, CW, 120);
  LH := FMemo.ProbeLineHeight(96);
  Y1 := LH + (LH div 2);             // row 1 continuation band

  // --- WordWrap=False: ONE visual row for the one logical line (clipped). ---
  FMemo.ProbeSetWordWrap(False);
  TotalOff1 := FMemo.ProbeTotalVisualRows(96);
  AssertEquals('off: one long logical line == one visual row', 1, TotalOff1);
  Reread := RenderToBGRA(CW, 120);
  try
    AssertFalse('off: no continuation text in the row-1 band (single clipped row)',
      BandHasLightPixel(Reread, Y1, 0, CW - 1, 120));
  finally
    Reread.Free;
  end;

  // --- WordWrap=True: REFLOWS into >= 2 visual rows; row 1 now has text. ---
  FMemo.ProbeSetWordWrap(True);
  TotalOn := FMemo.ProbeTotalVisualRows(96);
  AssertTrue('on: long line reflows into >= 2 visual rows', TotalOn >= 2);
  Reread := RenderToBGRA(CW, 120);
  try
    AssertTrue('on: continuation text drew in the row-1 band',
      BandHasLightPixel(Reread, Y1, 0, CW - 1, 120));
  finally
    Reread.Free;
  end;

  // --- WordWrap=False again: RESTORES to a single clipped row. ---
  FMemo.ProbeSetWordWrap(False);
  TotalOff2 := FMemo.ProbeTotalVisualRows(96);
  AssertEquals('off again: restores to one visual row', 1, TotalOff2);
  Reread := RenderToBGRA(CW, 120);
  try
    AssertFalse('off again: row-1 band empty again (single clipped row restored)',
      BandHasLightPixel(Reread, Y1, 0, CW - 1, 120));
  finally
    Reread.Free;
  end;
end;

// (e) SBWidth feedback in a SINGLE UpdateScrollBar call: when the vertical bar
// flips hidden->visible, it steals SBWidth from the content width, which narrows
// the WordWrap=True layout into MORE rows than the (wider) pre-scrollbar count.
// The bar's Max must cover EVERY settled (narrow-width) row after that one call —
// otherwise the last wrapped rows can never scroll into view. ProbeForceHidden-
// ThenUpdateOnce reproduces the flip with no prior convergence call, so this
// fails if UpdateScrollBar sizes the range from the wide pre-scrollbar Total.
procedure TTyMemoWrapTest.TestSingleFlipScrollbarRangeCoversAllRows;
var
  Line: string;
  i, W, H, VR, TotalNarrow, SBWidth: Integer;
  SB: TTyScrollBar;
begin
  W := 160;
  H := 120;
  SetUpMemo('TyMemo { background:#101010; color:#F0F0F0; border-width:0px; padding:0px; font-size:14px; }',
    W, H);
  FMemo.ProbeSetWordWrap(True);
  // Long no-space token so the wrap count is SENSITIVE to the SBWidth narrowing
  // (each removed pixel can push another char onto a new row).
  Line := '';
  for i := 0 to 199 do
    Line := Line + 'X';
  LoadLines([Line]);
  // Isolate the single hidden->visible flip (no prior convergence).
  FMemo.ProbeForceHiddenThenUpdateOnce;
  SB := FMemo.ProbeScrollBar;
  AssertTrue('flip: scrollbar exists', SB <> nil);
  AssertTrue('flip: scrollbar visible after the single flip', SB.Visible);
  SBWidth := FMemo.ProbeSBWidth(96);
  AssertTrue('flip: SBWidth > 0', SBWidth > 0);
  // Rows the model actually has at the SETTLED (post-flip, narrow) content width.
  TotalNarrow := FMemo.ProbeTotalVisualRows(96);
  VR := FMemo.ProbeVisibleRows;
  AssertTrue('flip: still overflows after narrowing', TotalNarrow > VR);
  // The single-call range must already account for the narrowed wrap.
  AssertEquals('flip: scrollbar Max == settled TotalVisualRows - VisibleRows',
    TotalNarrow - VR, SB.Max);
end;

// (e2) The GENUINE first-ever creation flip: the scrollbar does NOT exist going
// into the layout (FScrollBar=nil), so this exercises the path test (e) cannot —
// (e) hides an ALREADY-created bar before flipping, so WasVisible is genuinely
// False there regardless of how the code reads it. Here the bar is created inside
// the very first UpdateScrollBar (driven by assigning Lines on a fresh memo).
// TControl.Visible defaults to True, so a flip detector that reads Visible AFTER
// creation would treat this as "already visible", skip the narrow rebuild, and
// size Max from the WIDE pre-scrollbar Total — undersized by exactly the rows the
// stolen SBWidth pushes off-screen (the last wrapped row can never scroll in).
// The fix captures WasVisible BEFORE creating the bar (nil == previously-hidden),
// so the range must cover EVERY settled narrow-width row after that single call.
procedure TTyMemoWrapTest.TestFirstCreationScrollbarRangeCoversAllRows;
var
  Line: string;
  i, W, H, VR, TotalNarrow, SBWidth: Integer;
  SB: TTyScrollBar;
begin
  W := 160;
  H := 120;
  SetUpMemo('TyMemo { background:#101010; color:#F0F0F0; border-width:0px; padding:0px; font-size:14px; }',
    W, H);
  FMemo.ProbeSetWordWrap(True);
  // Long no-space token so the wrap count is SENSITIVE to the SBWidth narrowing.
  Line := '';
  for i := 0 to 199 do
    Line := Line + 'X';
  // FIRST creation: no scrollbar exists before this; assigning Lines runs
  // SetLines -> UpdateScrollBar with FScrollBar=nil exactly once.
  AssertTrue('first-creation: no scrollbar exists beforehand',
    FMemo.ProbeScrollBar = nil);
  LoadLines([Line]);
  SB := FMemo.ProbeScrollBar;
  AssertTrue('first-creation: scrollbar created', SB <> nil);
  AssertTrue('first-creation: scrollbar visible', SB.Visible);
  SBWidth := FMemo.ProbeSBWidth(96);
  AssertTrue('first-creation: SBWidth > 0', SBWidth > 0);
  // Rows the model actually has at the SETTLED (narrow, scrollbar-visible) width.
  TotalNarrow := FMemo.ProbeTotalVisualRows(96);
  VR := FMemo.ProbeVisibleRows;
  AssertTrue('first-creation: still overflows after narrowing', TotalNarrow > VR);
  // Without the fix this is undersized by the SBWidth-induced extra row(s).
  AssertEquals('first-creation: scrollbar Max == settled TotalVisualRows - VisibleRows',
    TotalNarrow - VR, SB.Max);
end;

procedure TTyMemoWrapTest.TestWrapBreaksAtCJKNotEarlySpace;
// Mixed Latin + CJK wrapping. CJK glyphs break anywhere (each glyph is its own atom -- the
// TyWrapTextCJK rule TTyLabel already follows), so a fitting row must PACK them. The old
// breaker only knew word boundaries: "AB <long CJK run>" broke at the space and emitted a
// three-codepoint stub row, and a Latin word following a CJK run was split mid-word because
// the run offered it no boundary. Expectations are computed from measured widths, so the
// test is font-independent.
var
  Line, CjkRun: string;
  W: TTyIntArray;
  Rows: TTyVisualRowArray;
  i, CW: Integer;
begin
  SetUpMemo('TyMemo { background:#101010; color:#F0F0F0; padding:0px; font-size:14px; }', 300, 120);
  FMemo.ProbeSetWordWrap(True);
  CjkRun := '';
  for i := 1 to 30 do CjkRun := CjkRun + '中';

  // (1) Latin prefix + long CJK run: the row must fill to the fit, not stop at the space.
  Line := 'AB ' + CjkRun;
  LoadLines([Line]);
  W := FMemo.ProbeMeasureLineWidths(Line, 96);
  CW := W[10];   // exactly the first 10 codepoints fit ('AB ' + 7 CJK)
  Rows := FMemo.ProbeBuildVisualRows(CW, 96);
  AssertTrue('scenario 1 needs at least one row', Length(Rows) > 0);
  AssertEquals('first row packs CJK up to the fit instead of a stub ending at the space',
    10, Rows[0].EndCol);

  // (2) CJK run + Latin word: the break lands BEFORE the word (after the last CJK glyph
  // that fits), so the word moves to the next row whole instead of being split mid-word.
  Line := Copy(CjkRun, 1, 6 * Length('中')) + 'hello' + Copy(CjkRun, 1, 6 * Length('中'));
  LoadLines([Line]);
  W := FMemo.ProbeMeasureLineWidths(Line, 96);
  CW := W[8];    // fits 6 CJK + 'he' -- the fit lands mid-word
  Rows := FMemo.ProbeBuildVisualRows(CW, 96);
  AssertTrue('scenario 2 needs at least one row', Length(Rows) > 0);
  AssertEquals('break lands before the Latin word (after the last CJK), not inside it',
    6, Rows[0].EndCol);
end;

procedure TTyMemoWrapTest.TestWrapKeepsCJKPunctuationOffTheEdges;
// #339: a closing punctuation mark never begins a row and an opening bracket never ends one
// (kinsoku, as CSS line-break: normal has it). Where the fit falls on such a spot, the glyph
// before the mark goes down with it. Widths are measured, so the test is font-independent.
var
  Line: string;
  W: TTyIntArray;
  Rows: TTyVisualRowArray;
begin
  SetUpMemo('TyMemo { background:#101010; color:#F0F0F0; padding:0px; font-size:14px; }', 300, 120);
  FMemo.ProbeSetWordWrap(True);

  // (1) the fit falls right before a full stop: the stop does not start the next row.
  Line := '一二三四五。六七八';
  LoadLines([Line]);
  W := FMemo.ProbeMeasureLineWidths(Line, 96);
  Rows := FMemo.ProbeBuildVisualRows(W[5], 96);      // exactly five glyphs fit
  AssertTrue('two rows at least', Length(Rows) > 1);
  AssertEquals('the glyph before the stop goes down with it', 4, Rows[0].EndCol);
  AssertEquals('the next row starts with that glyph', '五', UTF8Copy(Line, Rows[1].StartCol + 1, 1));

  // (2) the fit falls right after an opening bracket: the bracket does not end the row.
  Line := '一二三四「五六」七';
  LoadLines([Line]);
  W := FMemo.ProbeMeasureLineWidths(Line, 96);
  Rows := FMemo.ProbeBuildVisualRows(W[5], 96);
  AssertEquals('the bracket goes down with what it opens', 4, Rows[0].EndCol);

  // (3) a Latin word with a stop after it: the break moves back to the space before the word.
  Line := 'ab LGPL。xyz';
  LoadLines([Line]);
  W := FMemo.ProbeMeasureLineWidths(Line, 96);
  Rows := FMemo.ProbeBuildVisualRows(W[7], 96);      // 'ab LGPL' fits, the stop does not
  AssertTrue('the stop does not start a row', UTF8Copy(Line, Rows[1].StartCol + 1, 1) <> '。');
  AssertEquals('the break is at the space', 3, Rows[0].EndCol);

  // (4) one over-long word cut by characters: not right before the stop either.
  Line := 'abcdefghij。xyz';
  LoadLines([Line]);
  W := FMemo.ProbeMeasureLineWidths(Line, 96);
  Rows := FMemo.ProbeBuildVisualRows(W[10], 96);     // the word fits, the stop does not
  AssertEquals('the cut moves back a letter, which goes down with the stop', 9, Rows[0].EndCol);

  // (5) an opening curly quote before a Latin word: only ASCII punctuation is a non-word
  // codepoint, so the quote belongs to the word and the boundary is before it, after the
  // space. The quote goes down with its word; the rule never leaves it ending a row.
  Line := 'say ' + #$E2#$80#$9C + 'hello world';
  LoadLines([Line]);
  W := FMemo.ProbeMeasureLineWidths(Line, 96);
  Rows := FMemo.ProbeBuildVisualRows(W[8], 96);      // 'say “hel' fits, the word does not
  AssertEquals('the quote goes down with its word', 4, Rows[0].EndCol);

  // (6) no such mark at the fit: the row packs to the fit as before.
  Line := '一二三四五六七八';
  LoadLines([Line]);
  W := FMemo.ProbeMeasureLineWidths(Line, 96);
  Rows := FMemo.ProbeBuildVisualRows(W[5], 96);
  AssertEquals('plain CJK still breaks at the fit', 5, Rows[0].EndCol);
end;

const
  { A font is named: the default one of a test run is monospaced on some systems, where a wrong
    width is the same number as the right one. }
  WrapCss = 'TyMemo { background:#FFFFFF; color:#000000; padding:0px; font-family:Arial; font-size:%dpx; }';
  Prose = 'The quick brown fox jumps over the lazy dog, and 42 others WAVE To it from the far side of a wide river. ';

{ #592. The row's end is found from a guess, so what is asked of it is what the widths say: the
  row fits, and the word that follows would not have. }
procedure TTyMemoWrapTest.TestEveryRowIsAsLongAsItsWidthAllows;
var
  line: string;
  W: TTyIntArray;
  rows: TTyVisualRowArray;
  i, cw, size, next, n, checked: Integer;
begin
  checked := 0;
  for size := 9 to 16 do
  begin
    SetUpMemo(Format(WrapCss, [size]), 300, 120);
    FMemo.ProbeSetWordWrap(True);
    line := Prose + Prose + Prose;
    LoadLines([line]);
    W := FMemo.ProbeMeasureLineWidths(line, 96);
    n := UTF8Length(line);
    for i := 0 to 12 do
    begin
      cw := 90 + i * 37;
      { Not the memo that has every width cached: one that has to find them. }
      FreeAndNil(FMemo);
      FMemo := TTyMemoWrapProbe.Create(nil);
      FMemo.Controller := FCtl;
      FMemo.Font.PixelsPerInch := 96;
      FMemo.ProbeSetWordWrap(True);
      LoadLines([line]);
      rows := FMemo.ProbeBuildVisualRows(cw, 96);
      AssertEquals('the rows cover the line', n, rows[High(rows)].EndCol);
      for next := 0 to High(rows) do
      begin
        AssertTrue(Format('%d px font, %d px: row %d fits', [size, cw, next]),
          W[rows[next].EndCol] - W[rows[next].StartCol] <= cw);
        if next = High(rows) then Break;
        AssertEquals('the rows follow each other', rows[next].EndCol, rows[next + 1].StartCol);
        { the next word, with the blank after it, which counts as the wrap counts it }
        n := rows[next].EndCol;
        while (n < Length(line)) and (line[n + 1] in ['A'..'Z', 'a'..'z', '0'..'9']) do Inc(n);
        while (n < Length(line)) and not (line[n + 1] in ['A'..'Z', 'a'..'z', '0'..'9']) do Inc(n);
        AssertTrue(Format('%d px font, %d px: the word after row %d does not fit', [size, cw, next]),
          W[n] - W[rows[next].StartCol] > cw);
        Inc(checked);
      end;
      n := UTF8Length(line);
    end;
    FreeAndNil(FMemo);
    FreeAndNil(FCtl);
  end;
  AssertTrue('setup: there were rows to check', checked > 500);
end;

{ With no blank to break at, a row ends on the very character the width allows: a guess that is
  one off, to either side, shows at once. }
procedure TTyMemoWrapTest.TestAWordWiderThanTheMemoIsCutAtEveryWidth;
var
  line: string;
  W: TTyIntArray;
  rows: TTyVisualRowArray;
  i, cw: Integer;
begin
  SetUpMemo(Format(WrapCss, [13]), 300, 120);
  FMemo.ProbeSetWordWrap(True);
  line := '';
  for i := 1 to 12 do line := line + 'WAVEillmTofijMqwT' + IntToStr(i);
  W := FMemo.ProbeMeasureLineWidths(line, 96);
  { The widths are taken by another memo: this one would find them cached. }
  FreeAndNil(FMemo);
  FMemo := TTyMemoWrapProbe.Create(nil);
  FMemo.Controller := FCtl;
  FMemo.Font.PixelsPerInch := 96;
  FMemo.ProbeSetWordWrap(True);
  LoadLines([line]);
  for cw := 60 to 260 do
  begin
    rows := FMemo.ProbeBuildVisualRows(cw, 96);
    for i := 0 to High(rows) do
    begin
      AssertTrue(Format('%d px: row %d fits', [cw, i]),
        W[rows[i].EndCol] - W[rows[i].StartCol] <= cw);
      if i < High(rows) then
        AssertTrue(Format('%d px: one character more in row %d does not', [cw, i]),
          W[rows[i].EndCol + 1] - W[rows[i].StartCol] > cw);
    end;
  end;
end;

procedure TTyMemoWrapTest.TestALongTextIsWrappedWithFewMeasurements;
var
  L: TStringList;
  i, rows: Integer;
begin
  SetUpMemo(Format(WrapCss, [14]), 400, 200);
  FMemo.ProbeSetWordWrap(True);
  L := TStringList.Create;
  try
    for i := 1 to 60 do L.Add(IntToStr(i) + ' ' + Prose + Prose);
    FMemo.Text := L.Text;
  finally
    L.Free;
  end;
  rows := FMemo.ProbeTotalVisualRows(96);
  AssertTrue(Format('setup: the lines wrap (%d rows)', [rows]), rows > 180);
  AssertEquals('no line had every prefix measured', 0, FMemo.ProbeLineWidthsCalls);
  { 12 600 characters. Two layouts: without the scroll bar, and with it. }
  AssertTrue(Format('%d measurements for %d rows', [FMemo.ProbePrefixMeasures, rows]),
    FMemo.ProbePrefixMeasures < rows * 12);
end;

procedure TTyMemoWrapTest.AssertRowsAsFresh(const AMsg: string);
var
  fresh: TTyMemoWrapProbe;
  a, b: TTyVisualRowArray;
  i: Integer;
begin
  fresh := TTyMemoWrapProbe.Create(nil);
  try
    fresh.Controller := FCtl;
    fresh.StyleOverride := FMemo.StyleOverride;
    fresh.Font.PixelsPerInch := 96;
    fresh.ProbeSetWordWrap(True);
    fresh.Text := FMemo.Text;
    a := fresh.ProbeBuildVisualRows(250, 96);
    b := FMemo.ProbeBuildVisualRows(250, 96);
    AssertEquals(AMsg + ': rows', Length(a), Length(b));
    for i := 0 to High(a) do
    begin
      AssertEquals(AMsg + ': line of row ' + IntToStr(i), a[i].Line, b[i].Line);
      AssertEquals(AMsg + ': start of row ' + IntToStr(i), a[i].StartCol, b[i].StartCol);
      AssertEquals(AMsg + ': end of row ' + IntToStr(i), a[i].EndCol, b[i].EndCol);
    end;
  finally
    fresh.Free;
  end;
end;

procedure TTyMemoWrapTest.TestAnEditMeasuresItsOwnLineOnly;
var
  L: TStringList;
  i, before: Integer;
  long: string;
begin
  SetUpMemo(Format(WrapCss, [14]), 400, 200);
  FMemo.ProbeSetWordWrap(True);
  L := TStringList.Create;
  try
    { more lines than any of the width caches holds }
    for i := 1 to 1500 do L.Add(IntToStr(i) + ' ' + Prose);
    FMemo.Text := L.Text;
  finally
    L.Free;
  end;
  FMemo.ProbeTotalVisualRows(96);
  FMemo.SetCaret(700, 60);
  FMemo.ProbeTotalVisualRows(96);
  before := FMemo.ProbePrefixMeasures;
  FMemo.InjectChar('x');
  FMemo.ProbeTotalVisualRows(96);
  AssertTrue(Format('a key took %d measurements', [FMemo.ProbePrefixMeasures - before]),
    FMemo.ProbePrefixMeasures - before <= 16);
  AssertTrue('and was typed', Pos('x', FMemo.Lines[700]) > 0);

  { A long paragraph, typed at its end: the rows before the edit are known. }
  long := '';
  for i := 1 to 20 do long := long + Prose;
  LoadLines([long]);
  i := FMemo.ProbeTotalVisualRows(96);
  AssertTrue('setup: many rows', i > 30);
  FMemo.SetCaret(0, Length(long));
  FMemo.ProbeTotalVisualRows(96);
  before := FMemo.ProbePrefixMeasures;
  FMemo.InjectChar('y');
  FMemo.ProbeTotalVisualRows(96);
  AssertTrue(Format('a key at the end of %d rows took %d measurements', [i,
    FMemo.ProbePrefixMeasures - before]), FMemo.ProbePrefixMeasures - before <= 16);
end;

procedure TTyMemoWrapTest.TestEditedRowsAreThoseOfTheTextSetAfresh;
var
  i: Integer;
begin
  SetUpMemo(Format(WrapCss, [14]), 250, 200);
  FMemo.ProbeSetWordWrap(True);
  LoadLines([Prose + Prose, '漢字かな交じり文、テスト。ABC漢字DEF' + Prose, Prose]);
  FMemo.ProbeBuildVisualRows(250, 96);
  for i := 0 to 11 do
  begin
    FMemo.SetCaret(i mod 3, 12 + 7 * i);
    if i mod 4 = 3 then FMemo.InjectBackspace else FMemo.InjectChar('é');
    AssertRowsAsFresh('edit ' + IntToStr(i));
  end;
  FMemo.SetCaret(1, 20);
  FMemo.InjectKey(VK_RETURN, []);
  AssertEquals('setup: a line more', 4, FMemo.Lines.Count);
  AssertRowsAsFresh('a line split');
  FMemo.SetCaret(1, 0);
  FMemo.InjectBackspace;
  AssertRowsAsFresh('two lines joined');
end;

procedure TTyMemoWrapTest.TestAnEditKeepsTheWidthsUpToItAndNoMore;
var
  line: string;
  W: TTyIntArray;
  i: Integer;
  other: TTyMemoWrapProbe;
begin
  SetUpMemo(Format(WrapCss, [14]), 250, 200);
  FMemo.ProbeSetWordWrap(True);
  LoadLines([Prose]);
  FMemo.ProbeTotalVisualRows(96);
  for i := 0 to Length(Prose) do FMemo.ProbePrefixWidthAt(Prose, i);   // all known
  FMemo.SetCaret(0, 10);
  FMemo.InjectChar('W');
  FMemo.ProbeTotalVisualRows(96);
  line := FMemo.Lines[0];
  AssertEquals('setup: typed', Length(Prose) + 1, Length(line));
  other := TTyMemoWrapProbe.Create(nil);
  try
    other.Controller := FCtl;
    other.Font.PixelsPerInch := 96;
    W := other.ProbeMeasureLineWidths(line, 96);
  finally
    other.Free;
  end;
  for i := 0 to High(W) do
    AssertEquals('column ' + IntToStr(i), W[i], FMemo.ProbePrefixWidthAt(line, i));
end;

procedure TTyMemoWrapTest.TestAnotherFontWrapsAnew;
var
  was: Integer;
begin
  SetUpMemo(Format(WrapCss, [12]), 250, 200);
  FMemo.ProbeSetWordWrap(True);
  LoadLines([Prose + Prose, 'short', Prose]);
  was := Length(FMemo.ProbeBuildVisualRows(250, 96));
  FMemo.StyleOverride := 'font-size: 24px;';
  AssertTrue('a larger font takes more rows', Length(FMemo.ProbeBuildVisualRows(250, 96)) > was);
  AssertRowsAsFresh('24 px');
  FMemo.StyleOverride := '';
  AssertEquals('and back', was, Length(FMemo.ProbeBuildVisualRows(250, 96)));
  AssertRowsAsFresh('12 px');
end;

procedure TTyMemoWrapTest.TestAClickOnALongLineMeasuresLittle;
var
  line: string;
  W: TTyIntArray;
  i, x, want, before: Integer;
  clicked: array[0..9] of Integer;
begin
  SetUpMemo(Format(WrapCss, [14]), 400, 100);
  line := '';
  for i := 1 to 20 do line := line + Prose;
  LoadLines([line]);
  before := FMemo.ProbePrefixMeasures;
  for i := 0 to 9 do
  begin
    FMemo.ProbeClick(3 + i * 37, 5);
    clicked[i] := FMemo.CaretCol;
  end;
  AssertEquals('not every prefix', 0, FMemo.ProbeLineWidthsCalls);
  AssertTrue(Format('%d measurements for ten clicks', [FMemo.ProbePrefixMeasures - before]),
    FMemo.ProbePrefixMeasures - before < 600);
  { the column whose boundary is nearest, by all the widths }
  W := FMemo.ProbeMeasureLineWidths(line, 96);
  for i := 0 to 9 do
  begin
    x := 3 + i * 37;
    want := 0;
    while (want < High(W)) and (x > (W[want] + W[want + 1]) div 2) do Inc(want);
    AssertEquals('click at ' + IntToStr(x), want, clicked[i]);
  end;
end;

{ The blank lines have no wrap of their own: counted as if they had, they would let as many
  texts of the edited line pile up. }
procedure TTyMemoWrapTest.TestWhatWasTypedOverIsForgotten;
var
  L: TStringList;
  i, lines, widths: Integer;
begin
  SetUpMemo(Format(WrapCss, [14]), 250, 200);
  FMemo.ProbeSetWordWrap(True);
  L := TStringList.Create;
  try
    L.Add(Prose);
    for i := 1 to 400 do L.Add('');
    FMemo.Text := L.Text;
  finally
    L.Free;
  end;
  for i := 1 to 200 do
  begin
    FMemo.SetCaret(0, 10);
    FMemo.InjectChar('x');
    FMemo.ProbeTotalVisualRows(96);
  end;
  FMemo.ProbeWrapsKept(lines, widths);
  AssertTrue(Format('%d texts kept for one line', [lines]), lines <= 70);
end;

procedure TTyMemoWrapTest.TestALargeTextKeepsABoundedNumberOfWidths;
var
  L: TStringList;
  i, lines, widths, rows: Integer;
begin
  SetUpMemo(Format(WrapCss, [14]), 20000, 200);
  FMemo.ProbeSetWordWrap(True);
  L := TStringList.Create;
  try
    { One row to a line, so that it is the keeping that is tested, not the speed. }
    for i := 1 to 1300 do L.Add(IntToStr(i) + StringOfChar('i', 1000));
    FMemo.Lines := L;
  finally
    L.Free;
  end;
  rows := Length(FMemo.ProbeBuildVisualRows(19000, 96));
  AssertEquals('setup: a row to a line', 1300, rows);
  FMemo.ProbeWrapsKept(lines, widths);
  AssertEquals('every line knows its rows', 1300, lines);
  AssertTrue(Format('%d widths kept', [widths]), (widths > 900000) and (widths < 1100000));
  AssertEquals('and the same rows again', rows, Length(FMemo.ProbeBuildVisualRows(19000, 96)));
end;

function TTyMemoWrapTest.WidthsByAnother(const ALine: string): TTyIntArray;
var
  other: TTyMemoWrapProbe;
begin
  other := TTyMemoWrapProbe.Create(nil);
  try
    other.Controller := FCtl;
    other.StyleOverride := FMemo.StyleOverride;
    other.Font.PixelsPerInch := 96;
    Result := other.ProbeMeasureLineWidths(ALine, 96);
  finally
    other.Free;
  end;
end;

{ A line that is not wrapped has no wrap to keep its widths in, and a drag asks for the same
  ones at every move of the mouse. }
procedure TTyMemoWrapTest.TestADragAlongALineMeasuresItOnce;
const
  Other = 'WAVE To it, ' + Prose;   // does not start like the line of the drag
var
  line: string;
  W: TTyIntArray;
  i, before: Integer;
begin
  SetUpMemo(Format(WrapCss, [14]), 400, 100);
  line := '';
  for i := 1 to 20 do line := line + Prose;
  LoadLines([line, Other]);
  FMemo.ProbePress(5, 5);
  for i := 0 to 40 do FMemo.ProbeDrag(5 + i * 9, 5);
  AssertTrue('setup: the drag selected', FMemo.SelLength > 20);
  before := FMemo.ProbePrefixMeasures;
  for i := 40 downto 0 do FMemo.ProbeDrag(5 + i * 9, 5);
  AssertEquals('the way back', before, FMemo.ProbePrefixMeasures);
  AssertEquals('not every prefix', 0, FMemo.ProbeLineWidthsCalls);
  { And what is kept is this line's, in this font. }
  W := WidthsByAnother(Other);
  for i := 0 to High(W) do
    AssertEquals('another line, column ' + IntToStr(i), W[i], FMemo.ProbePrefixWidthAt(Other, i));
  FMemo.StyleOverride := 'font-size: 24px;';
  AssertTrue('setup: wider', WidthsByAnother(Other)[30] > W[30]);
  W := WidthsByAnother(Other);
  for i := 0 to High(W) do
    AssertEquals('24 px, column ' + IntToStr(i), W[i], FMemo.ProbePrefixWidthAt(Other, i));
end;

{ The paint asks for a width of the line the selection starts in and of the one it ends in, so
  one line's are not enough to keep. Nor is every line's kept for good. }
procedure TTyMemoWrapTest.TestADragAcrossLinesMeasuresThemOnce;
var
  i, pass, before, lines, widths: Integer;
  bmp: TBitmap;
begin
  SetUpMemo(Format(WrapCss, [14]), 400, 100);
  LoadLines([Prose, 'one ' + Prose, 'two ' + Prose, 'three ' + Prose, 'four ' + Prose]);
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(400, 100);
    before := 0;
    for pass := 1 to 2 do
    begin
      before := FMemo.ProbePrefixMeasures;
      FMemo.ProbePress(50, 5);
      for i := 0 to 40 do
      begin
        FMemo.ProbeDrag(5 + i * 9, 5 + ((i + 3) mod 4) * FMemo.ProbeLineHeight(96));   // ends in the fourth
        FMemo.ProbeRenderTo(bmp.Canvas, Rect(0, 0, 400, 100), 96);
      end;
    end;
    AssertTrue('setup: over more lines than one', FMemo.SelLength > Length(Prose));
    AssertEquals('the same drag again', before, FMemo.ProbePrefixMeasures);
  finally
    bmp.Free;
  end;
  for i := 1 to 500 do FMemo.ProbePrefixWidthAt(IntToStr(i) + Prose, 3);
  FMemo.ProbeWrapsKept(lines, widths);
  AssertTrue(Format('%d lines kept', [lines]), (lines > 0) and (lines <= 64));
end;

procedure TTyMemoWrapTest.TestAPrefixIsCountedInCharacters;
const
  Line = 'naïve café, 漢字かな and кириллица end';
var
  W: TTyIntArray;
  i: Integer;
  wrapped: Boolean;
begin
  SetUpMemo(Format(WrapCss, [14]), 400, 100);
  W := WidthsByAnother(Line);
  for wrapped := False to True do
  begin
    FMemo.ProbeSetWordWrap(wrapped);
    LoadLines([Line]);
    FMemo.ProbeTotalVisualRows(96);
    for i := 0 to High(W) do
      AssertEquals(Format('wrap %s, column %d', [BoolToStr(wrapped, True), i]),
        W[i], FMemo.ProbePrefixWidthAt(Line, i));
  end;
  AssertEquals('setup: no shortcut through all the widths', 0, FMemo.ProbeLineWidthsCalls);
end;

procedure TTyMemoWrapTest.TestAWrappedRowIsAlignedByItsOwnWidth;
var
  rows: TTyVisualRowArray;
  W: TTyIntArray;
  bmp: TBGRABitmap;
  LH, r, x, y, first, want: Integer;
begin
  SetUpMemo('TyMemo { background:#101010; color:#F0F0F0; border-width:0px; padding:0px; font-family:Arial; font-size:14px; }',
    200, 300);
  FMemo.ProbeSetWordWrap(True);
  FMemo.Alignment := taRightJustify;
  LoadLines([Prose]);
  rows := FMemo.ProbeBuildVisualRows(200, 96);
  AssertTrue('setup: three rows at least', Length(rows) >= 3);
  W := WidthsByAnother(Prose);
  LH := FMemo.ProbeLineHeight(96);
  bmp := RenderToBGRA(200, 300);
  try
    for r := 0 to High(rows) do
    begin
      want := 200 - (W[rows[r].EndCol] - W[rows[r].StartCol]);
      AssertTrue('setup: the row is shorter than the memo', want > 0);
      first := -1;
      for x := 0 to 199 do
      begin
        for y := r * LH to (r + 1) * LH - 1 do
          if BandHasLightPixel(bmp, y, x, x, 100) then begin first := x; Break; end;
        if first >= 0 then Break;
      end;
      AssertTrue(Format('row %d starts at %d, its width says %d', [r, first, want]),
        (first >= want - 1) and (first <= want + 3));
    end;
  finally
    bmp.Free;
  end;
end;

procedure TTyMemoWrapTest.TestTheSelectionOfAWrappedRowIsWhereItsTextIs;
var
  rows: TTyVisualRowArray;
  W: TTyIntArray;
  bmp: TBGRABitmap;
  LH, r, a, b, left, right, y: Integer;

  function Blue(AX: Integer): Boolean;
  var
    p: TBGRAPixel;
  begin
    p := bmp.GetPixel(AX, y);
    Result := (p.blue > 200) and (p.red < 60) and (p.green < 60);
  end;

begin
  SetUpMemo('TyMemo { background:#101010; color:#F0F0F0; border-width:0px; padding:0px; font-family:Arial; font-size:14px; }'
    + ' TyTextSelection { background:#0000FF; }', 200, 300);
  FMemo.ProbeSetWordWrap(True);
  FMemo.HideSelection := False;
  LoadLines([Prose]);
  rows := FMemo.ProbeBuildVisualRows(200, 96);
  AssertTrue('setup: three rows at least', Length(rows) >= 3);
  W := WidthsByAnother(Prose);
  LH := FMemo.ProbeLineHeight(96);
  { from the fifth character of the first row to the fifth of the last one }
  a := 5;
  b := rows[High(rows)].StartCol + 5;
  FMemo.SelStart := a;
  FMemo.SelLength := b - a;
  bmp := RenderToBGRA(200, 300);
  try
    for r := 0 to High(rows) do
    begin
      y := r * LH;   // above the letters
      left := 0;
      if r = 0 then left := W[a];
      right := W[rows[r].EndCol] - W[rows[r].StartCol];
      if r = High(rows) then right := W[b] - W[rows[r].StartCol];
      AssertTrue(Format('row %d: selected from %d', [r, left]), Blue(left));
      AssertTrue(Format('row %d: selected up to %d', [r, right]), Blue(right - 1));
      if left > 0 then
        AssertFalse(Format('row %d: not before %d', [r, left]), Blue(left - 1));
      AssertFalse(Format('row %d: not after %d', [r, right]), Blue(right));
    end;
  finally
    bmp.Free;
  end;
end;

initialization
  RegisterTest(TTyMemoWrapTest);
end.
