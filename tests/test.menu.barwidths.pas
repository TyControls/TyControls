unit test.menu.barwidths;
{$mode objfpc}{$H+}

{ #655: what the cells of a menu bar measure, and how often they are measured. }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, Graphics, Menus, LCLType, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.Controller, tyControls.Base, tyControls.Menu;

type
  { A menu bar, and the width of a top cell measured afresh: the caption in the item's style on
    a bitmap made for it, as the bar itself measured it at every question before #655. }
  TMenuBarWidthProbe = class(TTyMenuBar)
  public
    function TopCount: Integer;
    function TopCaption(AIndex: Integer): string;
    function TopCellWidth(AIndex, APPI: Integer): Integer;
    function TopLeft(AIndex, APPI: Integer): Integer;
    function TopAtX(AX, APPI: Integer): Integer;
    function FitWidth(APPI: Integer): Integer;
    function MeasuredAfresh(AIndex, APPI: Integer; const AClass: string = ''): Integer;
    { TopLeft by the packing rules, from widths measured afresh. }
    function PlacedAfresh(AIndex, APPI: Integer): Integer;
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
  end;

  { #655: the widths of the top cells come out of the library's memo of measured text, and a
    walk over the bar asks for each of them once. They are the widths they always were, and
    none outlives what it was measured from. }
  TMenuBarWidthTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    FMenu: TMainMenu;
    FBar: TMenuBarWidthProbe;
    procedure AddTop(const ACaption: string);
    { every top cell is as wide as its caption measured now }
    procedure CheckWidths(const AWhat: string; const AClass: string = '');
    { the memo's answers since the last call: AAsked in all, AMeasured of them new }
    procedure CheckMemo(const AWhat: string; AAsked, AMeasured: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAChangeOfTheHeightMeasuresNothing;
    procedure TestTheFitAsksForEachWidthOnce;
    procedure TestTheHitTestAsksForEachWidthOnce;
    procedure TestAPaintAsksForEachWidthOnce;
    procedure TestAWidthIsWhatTheCaptionMeasures;
    procedure TestAWidthFollowsTheCaption;
    procedure TestAWidthFollowsTheAccessKeysTheBarGives;
    procedure TestAWidthFollowsTheStyle;
    procedure TestAWidthFollowsTheFontAndThePPI;
    procedure TestTheCellsAreWhereTheyWere;
  end;

implementation

{ TMenuBarWidthProbe }

function TMenuBarWidthProbe.TopCount: Integer;
begin
  Result := inherited TopCount;
end;

function TMenuBarWidthProbe.TopCaption(AIndex: Integer): string;
begin
  Result := inherited TopCaption(AIndex);
end;

function TMenuBarWidthProbe.TopCellWidth(AIndex, APPI: Integer): Integer;
begin
  Result := inherited TopCellWidth(AIndex, APPI);
end;

function TMenuBarWidthProbe.TopLeft(AIndex, APPI: Integer): Integer;
begin
  Result := inherited TopLeft(AIndex, APPI);
end;

function TMenuBarWidthProbe.TopAtX(AX, APPI: Integer): Integer;
begin
  Result := inherited TopAtX(AX, APPI);
end;

function TMenuBarWidthProbe.FitWidth(APPI: Integer): Integer;
begin
  Result := inherited FitWidth(APPI);
end;

function TMenuBarWidthProbe.MeasuredAfresh(AIndex, APPI: Integer; const AClass: string): Integer;
var
  S: TTyStyleSet;
  bmp: TBGRABitmap;
begin
  S := ActiveController.Model.ResolveStyle('TyMenuItem', AClass, []);
  Result := 0;
  bmp := TBGRABitmap.Create(1, 1);
  try
    TyConfigureTextFont(bmp, S.FontName, ResolveFontSize(S), S.FontWeight, APPI);
    if TopCaption(AIndex) <> '' then Result := bmp.TextSize(TopCaption(AIndex)).cx;
  finally
    bmp.Free;
  end;
  Inc(Result, MulDiv(S.Padding.Left, APPI, 96) + MulDiv(S.Padding.Right, APPI, 96));
  if Result < 1 then Result := 1;
end;

function TMenuBarWidthProbe.PlacedAfresh(AIndex, APPI: Integer): Integer;
var
  S: TTyStyleSet;
  i: Integer;
begin
  S := CurrentStyle;
  if (AIndex < TopCount) and TopRightJustifiedForTest(AIndex) then
  begin
    Result := Width - MulDiv(S.Padding.Right, APPI, 96);
    for i := AIndex to TopCount - 1 do Dec(Result, MeasuredAfresh(i, APPI));
  end
  else
  begin
    Result := MulDiv(S.Padding.Left, APPI, 96);
    for i := 0 to AIndex - 1 do Inc(Result, MeasuredAfresh(i, APPI));
  end;
  if IsRightToLeft then Result := Width - Result - MeasuredAfresh(AIndex, APPI);
end;

procedure TMenuBarWidthProbe.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  inherited RenderTo(ACanvas, ARect, APPI);
end;

{ TMenuBarWidthTest }

const
  CBarWidthCss =
    'TyMenuBar { background: #FFFFFF; color: #000000; padding: 2px 5px 2px 3px; } ' +
    'TyMenuItem { color: #000000; font-size: 9px; padding: 4px 8px 4px 6px; } ' +
    'TyMenuItem.wide { font-size: 14px; font-weight: bold; padding: 4px 20px; } ' +
    'TyMenuItem.on-titlebar { padding: 4px 13px; }';

procedure TMenuBarWidthTest.SetUp;
var
  i: Integer;
begin
  inherited SetUp;
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(CBarWidthCss);
  FForm := TForm.CreateNew(nil);
  FMenu := TMainMenu.Create(FForm);
  for i := 0 to 9 do AddTop('Menu title ' + IntToStr(i));
  FBar := TMenuBarWidthProbe.Create(FForm);
  FBar.Parent := FForm;
  FBar.Controller := FCtl;
  FBar.Font.PixelsPerInch := 96;
  FBar.Align := alNone;
  FBar.SetBounds(0, 0, 900, 30);
  FBar.Menu := FMenu;
  TyInvalidateTextMeasureCache;
end;

procedure TMenuBarWidthTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FCtl);
  inherited TearDown;
end;

procedure TMenuBarWidthTest.AddTop(const ACaption: string);
var
  mi: TMenuItem;
begin
  mi := TMenuItem.Create(FMenu);
  mi.Caption := ACaption;
  FMenu.Items.Add(mi);
end;

procedure TMenuBarWidthTest.CheckWidths(const AWhat, AClass: string);
var
  i: Integer;
begin
  for i := 0 to FBar.TopCount - 1 do
    AssertEquals(AWhat + ', cell ' + IntToStr(i), FBar.MeasuredAfresh(i, 96, AClass),
      FBar.TopCellWidth(i, 96));
end;

procedure TMenuBarWidthTest.CheckMemo(const AWhat: string; AAsked, AMeasured: Integer);
var
  hits, misses: Int64;
  n: Integer;
begin
  TyTextMeasureCacheStats(hits, misses, n);
  AssertEquals(AWhat + ': widths asked for', AAsked, hits + misses);
  AssertEquals(AWhat + ': of these measured', AMeasured, misses);
  TyResetTextMeasureCacheStats;
end;

procedure TMenuBarWidthTest.TestAChangeOfTheHeightMeasuresNothing;
var
  hits, misses: Int64;
  n: Integer;
begin
  FBar.AutoSizeWidth := True;
  AssertEquals('setup: the bar fits its cells', FBar.FitWidth(96), FBar.Width);
  TyResetTextMeasureCacheStats;
  FBar.Height := 31;
  TyTextMeasureCacheStats(hits, misses, n);
  AssertTrue('the fit was asked for again, and answered from what is known', hits >= 10);
  AssertEquals('captions measured', 0, misses);
end;

procedure TMenuBarWidthTest.TestTheFitAsksForEachWidthOnce;
begin
  TyResetTextMeasureCacheStats;
  FBar.FitWidth(96);
  CheckMemo('the first fit', 10, 10);
  FBar.FitWidth(96);
  CheckMemo('the second', 10, 0);
end;

procedure TMenuBarWidthTest.TestTheHitTestAsksForEachWidthOnce;
begin
  FBar.FitWidth(96);
  TyResetTextMeasureCacheStats;
  { past the last cell: every one of them is looked at }
  AssertEquals(-1, FBar.TopAtX(5000, 96));
  CheckMemo('one hit test', 10, 0);
end;

procedure TMenuBarWidthTest.TestAPaintAsksForEachWidthOnce;
var
  bmp: Graphics.TBitmap;
begin
  FBar.FitWidth(96);
  bmp := Graphics.TBitmap.Create;
  try
    bmp.SetSize(900, 30);
    TyResetTextMeasureCacheStats;
    FBar.RenderTo(bmp.Canvas, Types.Rect(0, 0, 900, 30), 96);
    CheckMemo('one paint', 10, 0);
  finally
    bmp.Free;
  end;
end;

procedure TMenuBarWidthTest.TestAWidthIsWhatTheCaptionMeasures;
const
  CPPI: array[0..3] of Integer = (96, 120, 144, 192);
var
  i, k, again: Integer;
begin
  FMenu.Items.Clear;
  AddTop('&File');
  AddTop('');
  AddTop('-');
  AddTop('Tools && more');
  AddTop('文件(&F)');
  AddTop('ملف &x');
  AddTop('WWWWWWWWWW iiiiiiiiii');
  { a cell is one line: a caption with a break in it is as wide as both parts together }
  AddTop('first' + #13#10 + 'second line');
  AddTop('first' + #10 + 'second line');
  AddTop('a' + #9 + 'tab');
  AddTop('  spaces  ');
  AssertEquals(11, FBar.TopCount);
  for k := 0 to High(CPPI) do
    for i := 0 to FBar.TopCount - 1 do
      for again := 1 to 2 do      { measured, and then from the memo }
        AssertEquals(Format('cell %d at %d PPI, time %d', [i, CPPI[k], again]),
          FBar.MeasuredAfresh(i, CPPI[k]), FBar.TopCellWidth(i, CPPI[k]));
end;

procedure TMenuBarWidthTest.TestAWidthFollowsTheCaption;
var
  before: Integer;
begin
  before := FBar.TopCellWidth(3, 96);
  FMenu.Items[3].Caption := 'A much longer title than before';
  CheckWidths('another caption');
  AssertTrue('and it is wider', FBar.TopCellWidth(3, 96) > before);
  FMenu.Items[0].Visible := False;
  CheckWidths('the first item hidden');
end;

procedure TMenuBarWidthTest.TestAWidthFollowsTheAccessKeysTheBarGives;
var
  before: Integer;
begin
  FMenu.Items[2].Caption := '文件';
  before := FBar.TopCellWidth(2, 96);
  FBar.AutoHotkeys := maAutomatic;
  CheckWidths('with access keys');
  AssertTrue('"(X)" after the caption makes the cell wider', FBar.TopCellWidth(2, 96) > before);
  FBar.AutoHotkeys := maManual;
  AssertEquals('and off again', before, FBar.TopCellWidth(2, 96));
end;

procedure TMenuBarWidthTest.TestAWidthFollowsTheStyle;
var
  plain, wide: Integer;
  other: TTyStyleController;
begin
  FBar.AutoSizeWidth := True;
  plain := FBar.TopCellWidth(0, 96);
  FBar.StyleClass := 'wide';
  CheckWidths('StyleClass', 'wide');
  wide := FBar.TopCellWidth(0, 96);
  AssertTrue('setup: the class is wider', wide > plain);
  FBar.StyleClass := '';
  CheckWidths('no StyleClass');
  FCtl.LoadThemeCss('TyMenuItem { font-size: 11px; padding: 4px 8px 4px 6px; }');
  CheckWidths('a theme with a larger font');
  AssertTrue('setup: it is larger', FBar.TopCellWidth(0, 96) > plain);
  FBar.Height := 32;
  AssertEquals('the bar fits it', FBar.FitWidth(96), FBar.Width);
  FCtl.LoadThemeCss(StringReplace(CBarWidthCss, '4px 8px 4px 6px', '4px 30px', []));
  AssertEquals('a theme with more padding', plain + 60 - 14, FBar.TopCellWidth(0, 96));
  other := TTyStyleController.Create(nil);
  try
    other.LoadThemeCss('TyMenuItem { font-size: 16px; padding: 0px; }');
    FMenu.Items[9].Caption := '';
    FBar.Controller := other;
    CheckWidths('another controller');
    AssertEquals('no caption and no padding: a cell all the same', 1, FBar.TopCellWidth(9, 96));
    FBar.Controller := nil;
  finally
    other.Free;
  end;
end;

procedure TMenuBarWidthTest.TestAWidthFollowsTheFontAndThePPI;
var
  before: Integer;
begin
  before := FBar.TopCellWidth(0, 96);
  AssertTrue('the PPI', FBar.TopCellWidth(0, 144) > before);
  AssertEquals('and back', before, FBar.TopCellWidth(0, 96));
  { a rule without a size leaves it to the control's own font }
  FCtl.LoadThemeCss('TyMenuItem { color: #000000; padding: 4px; }');
  FBar.ParentFont := False;
  FBar.Font.Size := 8;
  CheckWidths('a font of 8');
  before := FBar.TopCellWidth(0, 96);
  FBar.Font.Size := 20;
  CheckWidths('a font of 20');
  AssertTrue('setup: it counts', FBar.TopCellWidth(0, 96) > before);
end;

procedure TMenuBarWidthTest.TestTheCellsAreWhereTheyWere;
var
  rtl, right, auto: Boolean;
  i, ppi, x, l: Integer;
  what: string;
begin
  FMenu.Items[1].Caption := '文件(&F)';
  FMenu.Items[2].Caption := 'x';
  FMenu.Items[4].Visible := False;
  for auto := False to True do
    for right := False to True do
      for rtl := False to True do
        for ppi := 1 to 2 do
        begin
          FBar.AutoHotkeys := maManual;
          if auto then FBar.AutoHotkeys := maAutomatic;
          FMenu.Items[7].RightJustify := right;
          FBar.BiDiMode := bdLeftToRight;
          if rtl then FBar.BiDiMode := bdRightToLeft;
          what := Format('keys %d right %d rtl %d x%d', [Ord(auto), Ord(right), Ord(rtl), ppi]);
          AssertEquals(what, 9, FBar.TopCount);
          { and one past the last: where the cells end }
          for i := 0 to FBar.TopCount do
          begin
            l := FBar.PlacedAfresh(i, 96 * ppi);
            AssertEquals(what + ', the left of cell ' + IntToStr(i), l, FBar.TopLeft(i, 96 * ppi));
            if (i = FBar.TopCount) or right then Continue;   { cells may overlap then }
            for x := l to l + FBar.MeasuredAfresh(i, 96 * ppi) - 1 do
              if x mod 7 = 0 then
                AssertEquals(what + ', the cell at ' + IntToStr(x), i, FBar.TopAtX(x, 96 * ppi));
          end;
          AssertEquals(what + ', beyond both ends', -1, FBar.TopAtX(-5000, 96 * ppi));
        end;
  { a bar without cells }
  FBar.Menu := nil;
  AssertEquals('no cell anywhere', -1, FBar.TopAtX(5, 96));
  AssertEquals('the bar''s own padding', 3 + 5, FBar.FitWidth(96));
  for rtl := False to True do
  begin
    FBar.BiDiMode := bdLeftToRight;
    if rtl then FBar.BiDiMode := bdRightToLeft;
    AssertEquals('where the first cell would be', FBar.PlacedAfresh(0, 96), FBar.TopLeft(0, 96));
  end;
end;

initialization
  RegisterTest(TMenuBarWidthTest);
end.
