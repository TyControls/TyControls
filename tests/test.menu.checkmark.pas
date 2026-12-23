unit test.menu.checkmark;
{$mode objfpc}{$H+}

{ #672: the mark of a checked item in a themed menu. The view is asked for its picture and nothing
  is put on the desktop. }

interface

uses
  Classes, SysUtils, Types, Math, Graphics, Menus, LCLType, LCLIntf, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Controller, tyControls.Menu;

type
  { The view's protected geometry and paint. }
  TCheckMarkView = class(TTyMenuView)
  public
    function MeasureWidth(APPI: Integer): Integer;
    function MeasureHeight(APPI: Integer): Integer;
    function RowTop(AIndex, APPI: Integer): Integer;
    function RowHeight(AIndex, APPI: Integer): Integer;
    procedure PaintTo(ACanvas: TCanvas; APPI: Integer);
  end;

  { The check mark of a checked item, in a slot of its own before the caption. }
  TMenuCheckMarkTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FMenu: TPopupMenu;
    FView: TCheckMarkView;
    { The picture of the menu's one item at APPI, checked or not. }
    function Shot(AChecked: Boolean; APPI: Integer): TBGRABitmap;
    { The box around what the check mark changes in it. }
    function MarkBox(APPI: Integer): TRect;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheMarkIsNotStretchedToTheRow;
    procedure TestTheThemesMarksAreDrawn;
    procedure TestWithoutASlotThereIsNoMark;
  end;

implementation

function TCheckMarkView.MeasureWidth(APPI: Integer): Integer;
begin
  Result := inherited MeasureWidth(APPI);
end;

function TCheckMarkView.MeasureHeight(APPI: Integer): Integer;
begin
  Result := inherited MeasureHeight(APPI);
end;

function TCheckMarkView.RowTop(AIndex, APPI: Integer): Integer;
begin
  Result := inherited RowTop(AIndex, APPI);
end;

function TCheckMarkView.RowHeight(AIndex, APPI: Integer): Integer;
begin
  Result := inherited RowHeight(AIndex, APPI);
end;

procedure TCheckMarkView.PaintTo(ACanvas: TCanvas; APPI: Integer);
begin
  RenderTo(ACanvas, Rect(0, 0, Width, Height), APPI);
end;

procedure TMenuCheckMarkTest.SetUp;
var
  item: TMenuItem;
begin
  FCtl := TTyStyleController.Create(nil);
  FMenu := TPopupMenu.Create(nil);
  item := TMenuItem.Create(FMenu);
  item.Caption := 'x';
  FMenu.Items.Add(item);
  FView := TCheckMarkView.Create(nil);
  FView.Controller := FCtl;
end;

procedure TMenuCheckMarkTest.TearDown;
begin
  FreeAndNil(FView);
  FreeAndNil(FMenu);
  FreeAndNil(FCtl);
end;

function TMenuCheckMarkTest.Shot(AChecked: Boolean; APPI: Integer): TBGRABitmap;
var
  bmp: TBitmap;
begin
  FMenu.Items[0].Checked := AChecked;
  FView.Font.PixelsPerInch := APPI;
  FView.SetRows(TyBuildMenuRows(FMenu.Items));
  FView.Width := FView.MeasureWidth(APPI);
  FView.Height := FView.MeasureHeight(APPI);
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.SetSize(FView.Width, FView.Height);
    bmp.Canvas.Brush.Color := clWhite;
    bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
    FView.PaintTo(bmp.Canvas, APPI);
    Result := TBGRABitmap.Create(bmp);
  finally
    bmp.Free;
  end;
end;

function TMenuCheckMarkTest.MarkBox(APPI: Integer): TRect;
var
  a, b: TBGRABitmap;
  x, y: Integer;
begin
  Result := Rect(MaxInt, MaxInt, -1, -1);
  a := Shot(False, APPI);
  b := Shot(True, APPI);
  try
    for y := 0 to a.Height - 1 do
      for x := 0 to a.Width - 1 do
        if a.GetPixel(x, y) <> b.GetPixel(x, y) then
        begin
          Result.Left := Math.Min(Result.Left, x);
          Result.Top := Math.Min(Result.Top, y);
          Result.Right := Math.Max(Result.Right, x + 1);
          Result.Bottom := Math.Max(Result.Bottom, y + 1);
        end;
  finally
    a.Free;
    b.Free;
  end;
  AssertTrue('a mark is drawn', Result.Right > Result.Left);
end;

{ The row gets higher, its slot does not: the mark stays as it is, in the middle of the row. }
procedure TMenuCheckMarkTest.TestTheMarkIsNotStretchedToTheRow;
const
  PADS: array[0..3] of Integer = (2, 6, 10, 20);
  PPIS: array[0..1] of Integer = (96, 144);
var
  i, p, w, h: Integer;
  r: TRect;
begin
  for p := 0 to High(PPIS) do
  begin
    w := 0;
    h := 0;
    for i := 0 to High(PADS) do
    begin
      FCtl.LoadThemeCss(Format(':root { --menu-check-slot: 22px; } '
        + 'TyMenuItem { color: #000000; font-size: 10; padding: %dpx 8px; }', [PADS[i]]));
      r := MarkBox(PPIS[p]);
      { The slot limits it here; in a row lower than the slot the row does. }
      if FView.RowHeight(0, PPIS[p]) < MulDiv(22, PPIS[p], 96) then Continue;
      if w = 0 then
      begin
        w := r.Right - r.Left;
        h := r.Bottom - r.Top;
        AssertTrue(Format('at %d as high as wide (%d x %d)', [PPIS[p], w, h]), Abs(w - h) <= 2);
      end;
      AssertEquals(Format('padding %d at %d: as wide', [PADS[i], PPIS[p]]), w, r.Right - r.Left);
      AssertTrue(Format('padding %d at %d: no higher (%d, %d)', [PADS[i], PPIS[p], h, r.Bottom - r.Top]),
        Abs(h - (r.Bottom - r.Top)) <= 1);
      AssertTrue(Format('padding %d at %d: in the middle of the row', [PADS[i], PPIS[p]]),
        Abs((r.Top + r.Bottom) - 2 * FView.RowTop(0, PPIS[p]) - FView.RowHeight(0, PPIS[p])) <= 3);
    end;
    AssertTrue('setup: some rows are higher than the slot', w > 0);
  end;
end;

{ '--glyph-check' and '--glyph-radio' draw the marks of every check box and radio button in an
  icon font: those of a menu as well. }
procedure TMenuCheckMarkTest.TestTheThemesMarksAreDrawn;
const
  RULES = 'TyMenuItem { color: #000000; font-size: 10; padding: 8px 8px; }';
  TOKENS: array[Boolean] of string = ('--glyph-check', '--glyph-radio');
var
  own, theme: TBGRABitmap;
  radio: Boolean;
begin
  for radio := False to True do
  begin
    FMenu.Items[0].RadioItem := radio;
    FCtl.LoadThemeCss(':root { --menu-check-slot: 22px; } ' + RULES);
    own := Shot(True, 96);
    FCtl.LoadThemeCss(':root { --menu-check-slot: 22px; ' + TOKENS[radio] + ': "Arial" "\25a0"; } ' + RULES);
    theme := Shot(True, 96);
    try
      AssertFalse(TOKENS[radio], own.Equals(theme));
    finally
      own.Free;
      theme.Free;
    end;
  end;
end;

procedure TMenuCheckMarkTest.TestWithoutASlotThereIsNoMark;
var
  a, b: TBGRABitmap;
begin
  FCtl.LoadThemeCss(':root { --menu-check-slot: 0px; } '
    + 'TyMenuItem { color: #000000; font-size: 10; padding: 8px 8px; }');
  a := Shot(False, 96);
  b := Shot(True, 96);
  try
    AssertTrue('nothing is drawn, not at the corner of the menu either', a.Equals(b));
  finally
    a.Free;
    b.Free;
  end;
end;

initialization
  RegisterTest(TMenuCheckMarkTest);
end.
