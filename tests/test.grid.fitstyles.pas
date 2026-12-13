unit test.grid.fitstyles;
{ #533: fitting a column measures each cell in the font it is drawn with: one made bold with
  CellFontStyles, or drawn larger by OnGetCellStyle, was fitted too narrow. }
{$mode objfpc}{$H+}
interface

uses
  Classes, SysUtils, Types, Graphics, Forms, StdCtrls, fpcunit, testregistry,
  BGRABitmap, tyControls.Types, tyControls.Painter, tyControls.Columns, tyControls.Grid;

type
  TStyleFitGrid = class(TTyStringGrid)
  public
    function Fit(ACol: Integer): Integer;
    { AText as a cell draws it, measured on its own, in logical px }
    function TextWidthLogical(const AText: string; ABold: Boolean; ASizeMul: Integer): Integer;
  end;

  TGridFitStylesTest = class(TTestCase)
  private
    FGrid: TStyleFitGrid;
    FText: string;
    procedure DoubleRow2(Sender: TObject; ACol, ARow: Integer; var ABackground: TTyFill;
      var ATextColor: TTyColor; var AFontName: string; var AFontSize, AFontWeight: Integer;
      var AHAlign: TAlignment; var AVAlign: TTextLayout);
    procedure CheckGrows(const AWhat: string; APlain, AFit, AGrow: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestABoldCellIsFittedToItsBoldText;
    procedure TestACellStyleHookIsFittedTo;
    procedure TestPlainCellsFitAsTheyDid;
  end;

implementation

function TStyleFitGrid.Fit(ACol: Integer): Integer;
begin
  AutoFitColumn(ACol);
  Result := TTyColumn(Header.Columns.Items[ACol]).Width;
end;

function TStyleFitGrid.TextWidthLogical(const AText: string; ABold: Boolean;
  ASizeMul: Integer): Integer;
var
  bmp: TBGRABitmap;
  sty: TTyStyleSet;
  weight: Integer;
begin
  sty := GridPart('TyGridCell', []);
  weight := sty.FontWeight;
  if ABold then weight := 700;
  bmp := TBGRABitmap.Create(1, 1);
  try
    TyConfigureTextFont(bmp, sty.FontName, ResolveFontSize(sty) * ASizeMul, weight, Dpi);
    Result := UnscaleI(bmp.TextSize(AText).cx);
  finally
    bmp.Free;
  end;
end;

procedure TGridFitStylesTest.SetUp;
var
  r: Integer;
begin
  FText := StringOfChar('W', 40);
  FGrid := TStyleFitGrid.Create(nil);
  FGrid.Font.PixelsPerInch := 96;
  (FGrid.Header.Columns.Add as TTyGridColumn).Text := 'C';
  FGrid.RowCount := 4;
  for r := 1 to 3 do FGrid.Cells[0, r] := FText;   { row 0 holds the cursor }
end;

procedure TGridFitStylesTest.TearDown;
begin
  FreeAndNil(FGrid);
end;

procedure TGridFitStylesTest.DoubleRow2(Sender: TObject; ACol, ARow: Integer;
  var ABackground: TTyFill; var ATextColor: TTyColor; var AFontName: string;
  var AFontSize, AFontWeight: Integer; var AHAlign: TAlignment; var AVAlign: TTextLayout);
begin
  if ARow = 2 then AFontSize := AFontSize * 2;
end;

procedure TGridFitStylesTest.CheckGrows(const AWhat: string; APlain, AFit, AGrow: Integer);
begin
  AssertTrue(AWhat + ': setup: it is measured wider', AGrow > 4);
  AssertTrue(Format('%s: the column holds it (plain %d, now %d, the text is %d wider)',
    [AWhat, APlain, AFit, AGrow]), Abs((AFit - APlain) - AGrow) <= 1);
end;

procedure TGridFitStylesTest.TestABoldCellIsFittedToItsBoldText;
var
  plain: Integer;
begin
  plain := FGrid.Fit(0);
  FGrid.CellFontStyles[0, 2] := [fsBold];
  CheckGrows('one bold cell', plain, FGrid.Fit(0),
    FGrid.TextWidthLogical(FText, True, 1) - FGrid.TextWidthLogical(FText, False, 1));
end;

procedure TGridFitStylesTest.TestACellStyleHookIsFittedTo;
var
  plain: Integer;
begin
  plain := FGrid.Fit(0);
  FGrid.OnGetCellStyle := @DoubleRow2;
  CheckGrows('a row at twice the size', plain, FGrid.Fit(0),
    FGrid.TextWidthLogical(FText, False, 2) - FGrid.TextWidthLogical(FText, False, 1));
end;

procedure TGridFitStylesTest.TestPlainCellsFitAsTheyDid;
var
  plain: Integer;
begin
  plain := FGrid.Fit(0);
  AssertTrue('the text and little more', (plain >= FGrid.TextWidthLogical(FText, False, 1))
    and (plain < FGrid.TextWidthLogical(FText, False, 1) + 40));
  FGrid.CellFontStyles[0, 2] := [fsUnderline];
  AssertEquals('a style that is no wider', plain, FGrid.Fit(0));
end;

initialization
  RegisterTest(TGridFitStylesTest);
end.
