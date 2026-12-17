unit test.checklistbox.boxsize;
{$mode objfpc}{$H+}

{ #590: the check box of a TTyCheckListBox row, and of a TTyCheckComboBox's list, is the size
  the theme gives every check box (--checkbox-size). It was the row height less 8 px, so a tall
  row had a huge box.

  What is measured is the paint: the box is the only blue there is. The click zone is asked
  through the mouse, on both sides of the painted box. }

interface

uses
  Classes, SysUtils, Types, Forms, Controls, Graphics, StdCtrls, LCLIntf, LCLType, fpcunit,
  testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Controller, tyControls.ListBox, tyControls.CheckListBox, tyControls.CheckComboBox;

type
  TCheckBoxSizeTest = class(TTestCase)
  private
    FForm: TForm;
    FCtl: TTyStyleController;
    { the painted box of the first row: its bounds, in device px }
    function BoxOf(AList: TTyCustomListBox; APPI: Integer = 96): TRect;
    function NewList(ARowHeight: Integer): TTyCheckListBox;
    procedure Theme(const ARoot: string);
    procedure AssertBox(const AMsg: string; ASide: Integer; const ABox: TRect; ARowHeight: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestATallRowKeepsTheThemesSize;
    procedure TestWithoutATokenItIsSixteen;
    procedure TestAShortRowMakesItSmaller;
    procedure TestItScalesWithTheDpi;
    procedure TestOneListCanHaveItsOwn;
    procedure TestTheClickZoneFollowsTheBox;
    procedure TestTheCheckCombosListHasTheSameBox;
  end;

implementation

type
  TListCrack = class(TTyCustomListBox);
  TComboCrack = class(TTyCheckComboBox);

procedure TCheckBoxSizeTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 400, 300);
  FCtl := TTyStyleController.Create(FForm);
  Theme('--checkbox-size: 20px;');
end;

procedure TCheckBoxSizeTest.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TCheckBoxSizeTest.Theme(const ARoot: string);
begin
  FCtl.LoadThemeCss(':root { ' + ARoot + ' }' +
    'TyListBox { background: #FFFFFF; border-width: 0px; padding: 0px; }' +
    'TyListItem { color: #000000; padding: 0px; }' +
    'TyCheckBox { background: #0000FF; border-width: 0px; border-radius: 0px; }');
end;

function TCheckBoxSizeTest.NewList(ARowHeight: Integer): TTyCheckListBox;
begin
  Result := TTyCheckListBox.Create(FForm);
  Result.Parent := FForm;
  Result.Controller := FCtl;
  Result.Font.PixelsPerInch := 96;
  Result.SetBounds(0, 0, 200, 160);
  Result.ItemHeight := ARowHeight;
  Result.Items.Add('One');
end;

function TCheckBoxSizeTest.BoxOf(AList: TTyCustomListBox; APPI: Integer): TRect;
var
  host: TBitmap;
  shot: TBGRABitmap;
  x, y: Integer;
  p: TBGRAPixel;
begin
  Result := Rect(MaxInt, MaxInt, -1, -1);
  host := TBitmap.Create;
  try
    host.PixelFormat := pf32bit;
    host.SetSize(MulDiv(200, APPI, 96), MulDiv(160, APPI, 96));
    host.Canvas.Brush.Color := clWhite;
    host.Canvas.FillRect(0, 0, host.Width, host.Height);
    TListCrack(AList).RenderTo(host.Canvas, Rect(0, 0, host.Width, host.Height), APPI);
    shot := TBGRABitmap.Create(host);
    try
      for y := 0 to shot.Height - 1 do
        for x := 0 to shot.Width - 1 do
        begin
          p := shot.GetPixel(x, y);
          if (p.blue > 200) and (p.red < 60) and (p.green < 60) then
          begin
            if x < Result.Left then Result.Left := x;
            if y < Result.Top then Result.Top := y;
            if x >= Result.Right then Result.Right := x + 1;
            if y >= Result.Bottom then Result.Bottom := y + 1;
          end;
        end;
    finally
      shot.Free;
    end;
  finally
    host.Free;
  end;
  AssertTrue('a box was painted', Result.Right > 0);
end;

procedure TCheckBoxSizeTest.AssertBox(const AMsg: string; ASide: Integer; const ABox: TRect;
  ARowHeight: Integer);
begin
  AssertEquals(AMsg + ': width', ASide, ABox.Right - ABox.Left);
  AssertEquals(AMsg + ': height', ASide, ABox.Bottom - ABox.Top);
  AssertEquals(AMsg + ': in the middle of the row', (ARowHeight - ASide) div 2, ABox.Top);
end;

procedure TCheckBoxSizeTest.TestATallRowKeepsTheThemesSize;
begin
  AssertBox('38 px rows', 20, BoxOf(NewList(38)), 38);
  AssertBox('80 px rows', 20, BoxOf(NewList(80)), 80);
end;

procedure TCheckBoxSizeTest.TestWithoutATokenItIsSixteen;
begin
  Theme('--unrelated: 1px;');
  AssertBox('no token', 16, BoxOf(NewList(38)), 38);
end;

procedure TCheckBoxSizeTest.TestAShortRowMakesItSmaller;
begin
  AssertBox('24 px rows leave 16', 16, BoxOf(NewList(24)), 24);
end;

procedure TCheckBoxSizeTest.TestItScalesWithTheDpi;
var
  c: TTyCheckListBox;
begin
  c := NewList(38);
  c.Font.PixelsPerInch := 144;
  AssertBox('150 %', 30, BoxOf(c, 144), 57);
end;

procedure TCheckBoxSizeTest.TestOneListCanHaveItsOwn;
var
  c: TTyCheckListBox;
begin
  c := NewList(38);
  c.StyleOverride := '--checkbox-size: 14px;';
  AssertBox('StyleOverride', 14, BoxOf(c), 38);
end;

{ The column that toggles ends a gap past the box; with the huge box it ran on under the text. }
procedure TCheckBoxSizeTest.TestTheClickZoneFollowsTheBox;
var
  c: TTyCheckListBox;
  box: TRect;
begin
  c := NewList(38);
  box := BoxOf(c);
  TListCrack(c).MouseDown(mbLeft, [ssLeft], box.Right - 1, 19);
  AssertTrue('the box''s last column toggles', c.Checked[0]);
  TListCrack(c).MouseDown(mbLeft, [ssLeft], box.Right + 6, 19);
  AssertTrue('past the gap it does not', c.Checked[0]);
end;

procedure TCheckBoxSizeTest.TestTheCheckCombosListHasTheSameBox;
var
  c: TTyCheckComboBox;
  lst: TTyCustomListBox;
begin
  c := TTyCheckComboBox.Create(FForm);
  c.Parent := FForm;
  c.Controller := FCtl;
  c.Font.PixelsPerInch := 96;
  c.Items.Add('One');
  c.DropDown;
  lst := TComboCrack(c).PopupList;
  AssertNotNull('setup: the list', lst);
  lst.Font.PixelsPerInch := 96;
  lst.ItemHeight := 38;
  AssertBox('the theme''s', 20, BoxOf(lst), 38);
  c.StyleOverride := '--checkbox-size: 14px;';
  AssertBox('the combo''s own', 14, BoxOf(lst), 38);
  c.CloseUp;
end;

initialization
  RegisterTest(TCheckBoxSizeTest);
end.
