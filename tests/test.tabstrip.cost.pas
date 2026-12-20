unit test.tabstrip.cost;
{$mode objfpc}{$H+}
{ #616: what a paint and a hit test of a tab strip cost, and that what they cost less did not
  make them stale. A strip laid itself out once per tab on every paint and on every mouse scan,
  and every layout measured every caption on a new bitmap. Now the captions are measured through
  the caption memo, a paint holds one layout, and the scans read the rects they have just laid
  out. Every input of the layout is changed here WITHOUT telling the strip, right after a paint,
  and the very next paint and hit test have to show it. }
interface
uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, fpcunit, testregistry,
  tyControls.Controller, tyControls.Painter, tyControls.TabStrip, test.tabstrip;

type
  { A strip whose captions carry a suffix it is never told about, as a descendant whose getter
    simply answers differently next time. It counts the caption questions: one per tab is what
    one layout asks, and one more is what drawing a tab asks. }
  TLiveStrip = class(TStripAccess)
  protected
    function GetTabCaption(AIndex: Integer): string; override;
    function GetTabVisibleAt(AIndex: Integer): Boolean; override;
  public
    Suffix: string;
    CaptionAsks: Integer;
    StaleAsks: Integer;   // questions about a tab that is not there (any more)
    procedure RemoveTab(AIndex: Integer);
    function TabCountForTest: Integer;
    procedure PaintTo(ACanvas: TCanvas; APPI: Integer);
  end;

  { Answers OnGetImageIndex, counts the calls, and can change the tabs in the middle of a
    paint. }
  TCostProbe = class
  public
    Strip: TLiveStrip;
    Calls: Integer;
    NoImageIndex: Integer;   // the tab that has no image; -1 = every tab has one
    { On the Nth call (1-based; 0 = never): remove the last tab, add one, remove the first. }
    RemoveOnCall, AddOnCall, RemoveFirstOnCall: Integer;
    constructor Create;
    procedure GetImage(Sender: TObject; AIndex: Integer; var AImageIndex: Integer);
  end;

  TTabLayoutCostTest = class(TTestCase)
  private
    FForm: TForm;
    FCtl: TTyStyleController;
    FStrip: TLiveStrip;
    FImages: TImageList;
    FProbe: TCostProbe;
    FCacheWas: Boolean;
    FRedLeft, FRedRight: Integer;   // the active tab as the last Paint drew it
    procedure Build(ACount: Integer; AWidth: Integer = 967; AImages: Boolean = False);
    procedure Paint(APPI: Integer = 96);
    function  PaintedWidth: Integer;
    function  HitWidth(AIndex: Integer): Integer;
    function  Misses: Int64;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure APaintAsksForEachCaptionAtMostTwice;
    procedure ALayoutMeasuresEachCaptionOnceAndThenNotAgain;
    procedure TheMemoGivesTheWidthTheCanvasGave;
    procedure MovingTheMouseAcrossTheStripLaysItOutOncePerMove;
    procedure ACaptionChangedBehindTheStripsBackShowsOnTheNextPaint;
    procedure AnImageChangedBehindTheStripsBackShowsOnTheNextPaint;
    procedure AFontChangeShowsOnTheNextPaint;
    procedure AStyleOverrideTokenShowsOnTheNextPaint;
    procedure ThePPIShowsOnTheNextPaintAndAPaintAtAnotherPPILeavesNothingBehind;
    procedure AHandlerThatChangesTheTabsDuringAPaintDoesNotCrash;
    procedure TabsThatMovedDuringAPaintAreDrawnWhereTheyNowAre;
  end;

implementation

const
  { The active tab is a plain red box, so the row through the middle of the band shows where a
    paint put it. }
  CostCss =
    'TyTabControl { background: #FFFFFF; border: 0px solid #FFFFFF; border-radius: 0px; }' +
    'TyTab { background: #FFFFFF; color: #000000; font-size: 12px; border-radius: 0px; }' +
    'TyTab:hover { background: #FFFFFF; color: #000000; }' +
    'TyTab:active { background: #FF0000; color: #000000; }';
  BandMidY = 14;

{ TLiveStrip }

function TLiveStrip.GetTabCaption(AIndex: Integer): string;
begin
  Inc(CaptionAsks);
  Result := inherited GetTabCaption(AIndex) + Suffix;
end;

function TLiveStrip.GetTabVisibleAt(AIndex: Integer): Boolean;
begin
  if (AIndex < 0) or (AIndex >= GetTabCount) then Inc(StaleAsks);
  Result := inherited GetTabVisibleAt(AIndex);
end;

procedure TLiveStrip.RemoveTab(AIndex: Integer);
begin
  RemoveTabData(AIndex);
end;

function TLiveStrip.TabCountForTest: Integer;
begin
  Result := GetTabCount;
end;

procedure TLiveStrip.PaintTo(ACanvas: TCanvas; APPI: Integer);
begin
  RenderTo(ACanvas, Rect(0, 0, Width, Height), APPI);
end;

{ TCostProbe }

constructor TCostProbe.Create;
begin
  inherited Create;
  NoImageIndex := -1;
end;

procedure TCostProbe.GetImage(Sender: TObject; AIndex: Integer; var AImageIndex: Integer);
begin
  Inc(Calls);
  if AIndex = NoImageIndex then AImageIndex := -1 else AImageIndex := 0;
  if (RemoveOnCall > 0) and (Calls = RemoveOnCall) then
    Strip.RemoveTab(Strip.TabCountForTest - 1);
  if (AddOnCall > 0) and (Calls = AddOnCall) then
    Strip.AddCap('added_late.pas');
  if (RemoveFirstOnCall > 0) and (Calls = RemoveFirstOnCall) then
    Strip.RemoveTab(0);
end;

{ TTabLayoutCostTest }

procedure TTabLayoutCostTest.SetUp;
begin
  FCacheWas := TyTextMeasureCacheEnabled;
  TyTextMeasureCacheEnabled := True;
  FProbe := TCostProbe.Create;
end;

procedure TTabLayoutCostTest.TearDown;
begin
  if FForm <> nil then FForm.Free;
  FForm := nil; FStrip := nil; FCtl := nil; FImages := nil;
  FreeAndNil(FProbe);
  TyTextMeasureCacheEnabled := FCacheWas;
end;

procedure TTabLayoutCostTest.Build(ACount: Integer; AWidth: Integer; AImages: Boolean);
var
  i: Integer;
  bmp: TBitmap;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, AWidth + 40, 300);
  FCtl := TTyStyleController.Create(FForm);
  FCtl.LoadThemeCss(CostCss);
  FStrip := TLiveStrip.Create(FForm);
  FStrip.Parent := FForm;
  FStrip.Controller := FCtl;
  FStrip.Font.PixelsPerInch := 96;
  FStrip.TabHeight := 28;
  FStrip.SetBounds(0, 0, AWidth, 35);
  { Distinct file names, as an editor's tabs are: every caption is its own measurement. }
  for i := 0 to ACount - 1 do
    FStrip.AddCap(Format('unit_file_%d.pas', [i]));
  FProbe.Strip := FStrip;
  if AImages then
  begin
    FImages := TImageList.Create(FForm);
    FImages.Width := 16;
    FImages.Height := 16;
    bmp := TBitmap.Create;
    try
      bmp.SetSize(16, 16);
      bmp.Canvas.Brush.Color := clBlue;
      bmp.Canvas.FillRect(0, 0, 16, 16);
      FImages.Add(bmp, nil);
    finally
      bmp.Free;
    end;
    FStrip.Images := FImages;
    FStrip.OnGetImageIndex := @FProbe.GetImage;
  end;
end;

procedure TTabLayoutCostTest.Paint(APPI: Integer);
var
  host: TBitmap;
  x: Integer;
begin
  FRedLeft := -1;
  FRedRight := -1;
  host := TBitmap.Create;
  try
    host.PixelFormat := pf24bit;
    host.SetSize(FStrip.Width, FStrip.Height);
    host.Canvas.Brush.Color := clWhite;
    host.Canvas.FillRect(0, 0, host.Width, host.Height);
    FStrip.PaintTo(host.Canvas, APPI);
    for x := 0 to host.Width - 1 do
      if ColorToRGB(host.Canvas.Pixels[x, BandMidY]) = clRed then
      begin
        if FRedLeft < 0 then FRedLeft := x;
        FRedRight := x;
      end;
  finally
    host.Free;
  end;
end;

function TTabLayoutCostTest.PaintedWidth: Integer;
begin
  AssertTrue('the active tab was painted', FRedLeft >= 0);
  Result := FRedRight - FRedLeft + 1;
end;

function TTabLayoutCostTest.HitWidth(AIndex: Integer): Integer;
var
  r: TRect;
begin
  r := FStrip.TabRect(AIndex);
  Result := r.Right - r.Left;
end;

function TTabLayoutCostTest.Misses: Int64;
var
  h: Int64;
  e: Integer;
begin
  TyTextMeasureCacheStats(h, Result, e);
end;

procedure TTabLayoutCostTest.APaintAsksForEachCaptionAtMostTwice;
begin
  { Once for the layout, once to draw the tab. It was once per tab per tab: every tab's rect
    laid the whole strip out again -- 930 questions for 30 tabs. }
  Build(30);
  Paint;
  FStrip.CaptionAsks := 0;
  Paint;
  AssertTrue(Format('caption questions per paint of 30 tabs: %d', [FStrip.CaptionAsks]),
    FStrip.CaptionAsks <= 2 * 30);
  AssertTrue('the paint still asks', FStrip.CaptionAsks >= 30);
end;

procedure TTabLayoutCostTest.ALayoutMeasuresEachCaptionOnceAndThenNotAgain;
var
  m0: Int64;
  i: Integer;
begin
  Build(30);
  { A cold memo: laying the strip out measures each of the 30 captions -- through the memo,
    so the misses count them -- and nothing twice. }
  TyInvalidateTextMeasureCache;
  m0 := Misses;
  FStrip.TabRect(0);
  AssertTrue(Format('every caption measured: %d', [Misses - m0]), Misses - m0 >= 30);
  AssertTrue(Format('and none twice: %d', [Misses - m0]), Misses - m0 <= 30 + 2);
  Paint;   // what drawing the captions measures for itself
  { Nothing changed: no layout, paint or hit test measures anything again. }
  m0 := Misses;
  for i := 0 to 29 do FStrip.TabRect(i);
  Paint;
  Paint;
  for i := 0 to 29 do FStrip.IndexOfTabAt(FStrip.TabRect(i).Left + 2, BandMidY);
  AssertEquals('nothing measured again', 0, Misses - m0);
end;

procedure TTabLayoutCostTest.TheMemoGivesTheWidthTheCanvasGave;
var
  i: Integer;
  cold, warm, plain: array[0..4] of Integer;
begin
  { The tabs are as wide as they were: the memo's answer, cold and warm, is the width the
    same canvas gives without it. }
  Build(0, 2000);
  FStrip.AddCap('a.pas');
  FStrip.AddCap('A longer caption, with spaces');
  FStrip.AddCap(#$E4#$B8#$AD#$E6#$96#$87#$E6#$A0#$87#$E7#$AD#$BE);
  FStrip.AddCap('&Mnemonic');
  FStrip.AddCap('');
  TyInvalidateTextMeasureCache;
  for i := 0 to 4 do cold[i] := HitWidth(i);
  for i := 0 to 4 do warm[i] := HitWidth(i);
  TyTextMeasureCacheEnabled := False;
  for i := 0 to 4 do plain[i] := HitWidth(i);
  for i := 0 to 4 do
  begin
    AssertEquals('tab ' + IntToStr(i) + ' cold', plain[i], cold[i]);
    AssertEquals('tab ' + IntToStr(i) + ' warm', plain[i], warm[i]);
  end;
  AssertTrue('the long caption is the wide one', plain[1] > plain[0] + 40);
end;

procedure TTabLayoutCostTest.MovingTheMouseAcrossTheStripLaysItOutOncePerMove;
var
  i, n: Integer;
  r: TRect;
  m0: Int64;
begin
  Build(30, 4000);   // all 30 on screen: every move lands on a tab
  FStrip.TabRect(0);
  m0 := Misses;
  FStrip.CaptionAsks := 0;
  n := 0;
  for i := 0 to 29 do
  begin
    r := FStrip.TabRect(i);
    FStrip.CallMouseMove((r.Left + r.Right) div 2, BandMidY);
    Inc(n);
  end;
  { TabRect lays out once, the move once: two layouts of 30 captions per step. It was one
    layout per tab up to the hovered one. }
  AssertTrue(Format('caption questions for %d moves: %d', [n, FStrip.CaptionAsks]),
    FStrip.CaptionAsks <= n * (2 * 30 + 2));
  AssertEquals('the moves measured nothing', 0, Misses - m0);
  { ... and the press, which scans the same way. }
  r := FStrip.TabRect(29);
  FStrip.CaptionAsks := 0;
  FStrip.CallMouseDown(mbLeft, (r.Left + r.Right) div 2, BandMidY);
  FStrip.CallMouseUp(mbLeft, (r.Left + r.Right) div 2, BandMidY);
  AssertEquals('the press selected the last tab', 29, FStrip.TabIndex);
  AssertTrue(Format('caption questions for a click on the last tab: %d', [FStrip.CaptionAsks]),
    FStrip.CaptionAsks <= 8 * 30);
end;

procedure TTabLayoutCostTest.ACaptionChangedBehindTheStripsBackShowsOnTheNextPaint;
var
  w0, h0: Integer;
begin
  Build(5, 2000);
  FStrip.TabIndex := 2;
  Paint;
  w0 := PaintedWidth;
  h0 := HitWidth(2);
  AssertEquals('paint and hit test agree', w0, h0);
  AssertEquals('and on where', FStrip.TabRect(2).Left, FRedLeft);
  FStrip.Suffix := '_and_a_much_longer_name';   // the getter answers differently; nobody says so
  Paint;
  AssertTrue('the paint follows the caption', PaintedWidth > w0 + 40);
  AssertEquals('and the hit test', PaintedWidth, HitWidth(2));
  AssertEquals('at the same place', FStrip.TabRect(2).Left, FRedLeft);
  FStrip.Suffix := '';
  AssertEquals('and back, hit test first', h0, HitWidth(2));
  Paint;
  AssertEquals('and back, painted', w0, PaintedWidth);
end;

procedure TTabLayoutCostTest.AnImageChangedBehindTheStripsBackShowsOnTheNextPaint;
var
  w0: Integer;
begin
  { The event answers differently: the tab loses its icon, and the slot with it. }
  Build(5, 2000, True);
  FStrip.TabIndex := 2;
  Paint;
  w0 := PaintedWidth;
  AssertEquals('paint and hit test agree', w0, HitWidth(2));
  FProbe.NoImageIndex := 2;
  Paint;
  AssertTrue(Format('no icon, a narrower tab: %d -> %d', [w0, PaintedWidth]),
    PaintedWidth <= w0 - 16);
  AssertEquals('hit test too', PaintedWidth, HitWidth(2));
  FProbe.NoImageIndex := -1;
  AssertEquals('and back, hit test first', w0, HitWidth(2));
  Paint;
  AssertEquals('and back, painted', w0, PaintedWidth);
end;

procedure TTabLayoutCostTest.AFontChangeShowsOnTheNextPaint;
var
  w0, w1: Integer;
begin
  Build(5, 2000);
  FStrip.TabIndex := 2;
  Paint;
  w0 := PaintedWidth;
  FStrip.Font.Size := 20;
  Paint;
  w1 := PaintedWidth;
  AssertTrue(Format('a larger font, a wider tab: %d -> %d', [w0, w1]), w1 > w0 + 10);
  AssertEquals('hit test too', w1, HitWidth(2));
  FStrip.Font.Style := [fsBold];
  Paint;
  AssertTrue(Format('a bold font, a wider tab: %d -> %d', [w1, PaintedWidth]),
    PaintedWidth > w1);
  AssertEquals('hit test too', PaintedWidth, HitWidth(2));
  w1 := PaintedWidth;
  FStrip.Font.Name := 'Times New Roman';
  Paint;
  AssertTrue(Format('another face, another width: %d -> %d', [w1, PaintedWidth]),
    PaintedWidth <> w1);
  AssertEquals('hit test too', PaintedWidth, HitWidth(2));
end;

procedure TTabLayoutCostTest.AStyleOverrideTokenShowsOnTheNextPaint;
var
  w0: Integer;
begin
  Build(5, 2000);
  FStrip.TabsClosable := True;
  FStrip.TabIndex := 2;
  Paint;
  w0 := PaintedWidth;
  AssertEquals('paint and hit test agree', w0, HitWidth(2));
  FStrip.StyleOverride := '--tab-close-size: 40px';
  Paint;
  AssertTrue(Format('--tab-close-size widens the slot: %d -> %d', [w0, PaintedWidth]),
    PaintedWidth > w0 + 10);
  AssertEquals('hit test too', PaintedWidth, HitWidth(2));
  FStrip.StyleOverride := '';
  Paint;
  AssertEquals('and back', w0, PaintedWidth);
end;

procedure TTabLayoutCostTest.ThePPIShowsOnTheNextPaintAndAPaintAtAnotherPPILeavesNothingBehind;
var
  w96, h96, w144: Integer;
  r96: TRect;
begin
  Build(5, 2000);
  FStrip.TabIndex := 2;
  Paint;
  w96 := PaintedWidth;
  h96 := HitWidth(2);
  r96 := FStrip.TabRect(2);
  { A paint at another PPI than the strip's own (a print, a test) leaves the strip's own
    layout as it was for the next hit test and the next paint. }
  Paint(144);
  AssertEquals('hit test after a paint at 144', h96, HitWidth(2));
  AssertEquals(r96.Left, FStrip.TabRect(2).Left);
  Paint;
  AssertEquals('paint after a paint at 144', w96, PaintedWidth);
  AssertEquals(r96.Left, FRedLeft);
  { The strip's own PPI changes: the next paint and hit test are laid out at it. }
  FStrip.Font.PixelsPerInch := 144;
  Paint(144);
  w144 := PaintedWidth;
  AssertTrue(Format('laid out at 144: %d -> %d', [w96, w144]), w144 > w96 + w96 div 3);
  AssertEquals('hit test too', w144, HitWidth(2));
  FStrip.Font.PixelsPerInch := 96;
  Paint;
  AssertEquals('and back at 96', w96, PaintedWidth);
  AssertEquals('hit test too', w96, HitWidth(2));
end;

procedure TTabLayoutCostTest.AHandlerThatChangesTheTabsDuringAPaintDoesNotCrash;
var
  layoutCalls: Integer;
begin
  { OnGetImageIndex removing a tab in the middle of a paint (it should not, but nothing stops
    it): the paint finishes, and the next one is of the tabs that are left. }
  Build(10, 2000, True);
  FStrip.TabIndex := 2;
  Paint;
  FProbe.Calls := 0;
  Paint;
  { one question per tab while drawing; the rest is the layout's, and comes first }
  layoutCalls := FProbe.Calls - 10;
  AssertTrue('setup: the layout asks about the images too', layoutCalls >= 10);
  FProbe.Calls := 0;
  FProbe.RemoveOnCall := layoutCalls + 5;   // drawing the fifth tab
  FStrip.StaleAsks := 0;
  Paint;
  AssertEquals('one tab gone', 9, FStrip.TabCountForTest);
  AssertEquals('the paint asked nothing about the tab that went', 0, FStrip.StaleAsks);
  FProbe.RemoveOnCall := 0;
  Paint;
  AssertEquals(9, FStrip.TabCountForTest);
  AssertEquals('the next paint is of the tabs that are left', FStrip.TabRect(2).Left, FRedLeft);
  { ... and adding one. }
  FProbe.Calls := 0;
  Paint;
  layoutCalls := FProbe.Calls - 9;
  FProbe.Calls := 0;
  FProbe.AddOnCall := layoutCalls + 3;
  Paint;
  AssertEquals('one tab added', 10, FStrip.TabCountForTest);
  FProbe.AddOnCall := 0;
  AssertFalse('it has a place at once', IsRectEmpty(FStrip.TabRect(9)));
  Paint;
  AssertEquals('paint and hit test agree', HitWidth(2), PaintedWidth);
end;

procedure TTabLayoutCostTest.TabsThatMovedDuringAPaintAreDrawnWhereTheyNowAre;
var
  layoutCalls: Integer;
begin
  { A handler removes the FIRST tab while the tabs are drawn, so every tab after it moves:
    the paint lays the strip out again and draws the rest where they now are, not where the
    layout it started with had them. }
  Build(0, 2000, True);
  { Captions of very different widths, so a tab that moved is not where the old one was. }
  FStrip.AddCap('a.pas');
  FStrip.AddCap('a_much_longer_file_name.pas');
  FStrip.AddCap('another_long_one.pas');
  FStrip.AddCap('b.pas');
  FStrip.AddCap('c.pas');
  FStrip.AddCap('d.pas');
  FStrip.TabIndex := 1;
  Paint;
  FProbe.Calls := 0;
  Paint;
  layoutCalls := FProbe.Calls - 6;
  FProbe.Calls := 0;
  FProbe.RemoveFirstOnCall := layoutCalls + 1;   // drawing the first tab
  Paint;
  FProbe.RemoveFirstOnCall := 0;
  AssertEquals('one tab gone', 5, FStrip.TabCountForTest);
  { Tab 1 is now the one that was third, and it was drawn after the removal. }
  AssertEquals('drawn where it now is', FStrip.TabRect(1).Left, FRedLeft);
  AssertEquals('and as wide as it now is', HitWidth(1), PaintedWidth);
end;

initialization
  RegisterTest(TTabLayoutCostTest);
end.
