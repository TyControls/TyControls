unit test.checkmark;

{ #798, #799: every check box shows the same tick, whatever control it is in. The boxes are made
  red and square and the ticks black, so a picture says where both are. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Math, Controls, Graphics, LCLType, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Controller, tyControls.Base, tyControls.Columns, tyControls.CheckBox,
  tyControls.CheckListBox, tyControls.CheckComboBox, tyControls.DateTimePicker, tyControls.TreeView, tyControls.ListView,
  tyControls.ListView.Layout,
  tyControls.Grid;

type
  TCheckMarkTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    { AWhere, at APPI, with one checked box; the control is the caller's }
    function MakeControl(AWhere, APPI: Integer): TControl;
    { frees it, with the combo box that owns it }
    procedure Done(AControl: TControl);
    { the picture's one box and the tick in it, both empty where there is none }
    procedure Find(AControl: TControl; AWhere, APPI: Integer; out ABox, ATick: TRect; out AInk: Double);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure EveryTickIsThatOfTheCheckBox;
    procedure ALargerBoxKeepsTheRoomAroundItsTick;
    procedure TheTickStaysReadableInALowRow;
    procedure AThemesTickReachesEveryBox;
  end;

implementation

type
  TPaintCheck = class(TTyCheckBox);
  TPaintChecks = class(TTyCheckListBox);
  TPaintDate = class(TTyDateTimePicker);
  TPaintTree = class(TTyTreeView);
  TPaintList = class(TTyListView);
  TPaintGrid = class(TTyStringGrid);

const
  cWhere: array[0..7] of string = ('check box', 'check list', 'date picker', 'tree view',
    'tree view with columns', 'list view', 'check box cell', 'check combo box');
  cGridCell = 6;
  { the logical side of the box }
  cBox: array[0..7] of Integer = (16, 16, 16, 12, 12, 14, 14, 16);

procedure TCheckMarkTest.SetUp;
const
  cKey: array[0..3] of string = ('TyCheckBox', 'TyTreeCheckBox', 'TyListViewCheckBox', 'TyGridCheckBox');
var
  key, css: string;
begin
  FCtl := TTyStyleController.Create(nil);
  css := '';
  for key in cKey do
    css := css + Format('%0:s, %0:s:active, %0:s:selected { background: #FF0000; color: #000000; '
      + 'border-width: 0; border-radius: 0; } ', [key]);
  FCtl.StyleOverride := css;
end;

procedure TCheckMarkTest.TearDown;
begin
  FreeAndNil(FCtl);
end;

function TCheckMarkTest.MakeControl(AWhere, APPI: Integer): TControl;

  function S(ALogical: Integer): Integer;
  begin
    Result := MulDiv(ALogical, APPI, 96);
  end;

  function CheckBox: TControl;
  var
    c: TTyCheckBox;
  begin
    c := TTyCheckBox.Create(nil);
    c.Controller := FCtl;
    c.Checked := True;
    Result := c;
  end;

  function CheckList: TControl;
  var
    l: TTyCheckListBox;
  begin
    l := TTyCheckListBox.Create(nil);
    l.Controller := FCtl;
    l.Items.Add('');
    l.Checked[0] := True;
    Result := l;
  end;

  function DatePicker: TControl;
  var
    d: TTyDateTimePicker;
  begin
    d := TTyDateTimePicker.Create(nil);
    d.Controller := FCtl;
    d.ShowCheckBox := True;
    d.Checked := True;
    Result := d;
  end;

  function Tree(AColumns: Boolean): TControl;
  var
    t: TTyTreeView;
  begin
    t := TTyTreeView.Create(nil);
    t.Controller := FCtl;
    t.Options := t.Options + [toCheckSupport];
    if AColumns then t.Header.Columns.Add.Width := 120;
    with t.Items.Add(nil, '') do
    begin
      CheckType := ctCheckBox;
      CheckState := csChecked;
    end;
    Result := t;
  end;

  function List: TControl;
  var
    l: TTyListView;
  begin
    l := TTyListView.Create(nil);
    l.Controller := FCtl;
    l.ViewStyle := lvsList;
    l.Checkboxes := True;
    l.Items.Add;
    l.Checked[0] := True;
    Result := l;
  end;

  { the list it drops, which its combo box owns }
  function CheckCombo: TControl;
  var
    c: TTyCheckComboBox;
    l: TTyCheckComboPopupList;
  begin
    c := TTyCheckComboBox.Create(nil);
    c.Controller := FCtl;
    c.Items.Add('x');
    c.Checked[0] := True;
    l := TTyCheckComboPopupList.Create(c);
    l.Controller := FCtl;
    l.Items.Add('');
    Result := l;
  end;

  function Grid: TControl;
  var
    g: TTyStringGrid;
    i: Integer;
  begin
    g := TTyStringGrid.Create(nil);
    g.Controller := FCtl;
    g.DoubleBuffered := False;
    for i := 0 to 2 do
      g.Header.Columns.Add.Width := 60;
    g.RowCount := 2;
    with TTyGridColumn(g.Header.Columns.Items[1]) do
    begin
      UseEditorKind := True;
      EditorKind := gekCheckBox;
    end;
    g.Cells[1, 0] := '1';
    g.RowCount := 1;
    g.Col := 2;
    Result := g;
  end;

begin
  case AWhere of
    0: Result := CheckBox;
    1: Result := CheckList;
    2: Result := DatePicker;
    3, 4: Result := Tree(AWhere = 4);
    5: Result := List;
    7: Result := CheckCombo;
  else
    Result := Grid;
  end;
  Result.Font.PixelsPerInch := APPI;
  if AWhere in [0, 2] then
    Result.SetBounds(0, 0, S(220), S(30))
  else
    Result.SetBounds(0, 0, S(220), S(110));
end;

procedure TCheckMarkTest.Done(AControl: TControl);
begin
  if AControl.Owner <> nil then AControl.Owner.Free else AControl.Free;
end;

procedure TCheckMarkTest.Find(AControl: TControl; AWhere, APPI: Integer; out ABox, ATick: TRect;
  out AInk: Double);
var
  bmp: TBitmap;
  img: TBGRABitmap;
  p: TBGRAPixel;
  r: TRect;
  x, y: Integer;

  procedure Grow(var ARect: TRect);
  begin
    if IsRectEmpty(ARect) then
      ARect := Rect(x, y, x + 1, y + 1)
    else
      ARect := Rect(Min(ARect.Left, x), Min(ARect.Top, y), Max(ARect.Right, x + 1),
        Max(ARect.Bottom, y + 1));
  end;

begin
  ABox := Rect(0, 0, 0, 0);
  ATick := ABox;
  AInk := 0;
  r := Rect(0, 0, AControl.Width, AControl.Height);
  img := nil;
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf24bit;
    bmp.SetSize(r.Right, r.Bottom);
    bmp.Canvas.Brush.Color := clWhite;
    bmp.Canvas.FillRect(r);
    case AWhere of
      0: TPaintCheck(AControl).RenderTo(bmp.Canvas, r, APPI);
      1: TPaintChecks(AControl).RenderTo(bmp.Canvas, r, APPI);
      2: TPaintDate(AControl).RenderTo(bmp.Canvas, r, APPI);
      3, 4: TPaintTree(AControl).RenderTo(bmp.Canvas, r, APPI);
      5: TPaintList(AControl).RenderTo(bmp.Canvas, r, APPI);
      7: TTyCheckComboPopupList(AControl).RenderWithOwnerDraw(bmp.Canvas, r, APPI);
    else
      TPaintGrid(AControl).RenderTo(bmp.Canvas, r, APPI);
    end;
    img := TBGRABitmap.Create(bmp);
    for y := 0 to img.Height - 1 do
      for x := 0 to img.Width - 1 do
      begin
        p := img.GetPixel(x, y);
        if (p.red > 200) and (p.green < 40) and (p.blue < 40) then Grow(ABox);
      end;
    { half black and more is the tick's }
    for y := ABox.Top to ABox.Bottom - 1 do
      for x := ABox.Left to ABox.Right - 1 do
      begin
        p := img.GetPixel(x, y);
        AInk := AInk + (255 - p.red) / 255;
        if p.red < 128 then Grow(ATick);
      end;
  finally
    img.Free;
    bmp.Free;
  end;
end;

{ Breaks when a control draws a tick of its own again: the thin one that nearly touched the edge of
  the box in a grid's check box cell, the speck in a tree's. }
procedure TCheckMarkTest.EveryTickIsThatOfTheCheckBox;
var
  c: TControl;
  box, tick: TRect;
  ink, side, part, own, ownInk: Double;
  wide: array[12..16] of Integer;       // the tick in a box of so many logical px
  i, ppi: Integer;
  what: string;
begin
  for ppi in TIntegerDynArray.Create(96, 120, 144, 192) do
  begin
    own := 0;
    ownInk := 0;
    FillChar(wide, SizeOf(wide), 0);
    for i := 0 to High(cWhere) do
    begin
      what := Format('%s at %d ppi', [cWhere[i], ppi]);
      c := MakeControl(i, ppi);
      try
        Find(c, i, ppi, box, tick, ink);
      finally
        Done(c);
      end;
      AssertEquals(what + ': setup, its box', MulDiv(cBox[i], ppi, 96), box.Right - box.Left);
      AssertFalse(what + ': there is a tick', IsRectEmpty(tick));
      if wide[cBox[i]] = 0 then wide[cBox[i]] := tick.Right - tick.Left;
      AssertEquals(what + ': as wide as in the others with a box of its size', wide[cBox[i]],
        tick.Right - tick.Left);
      side := box.Right - box.Left;
      part := (tick.Right - tick.Left) / side;
      if i = 0 then
      begin
        own := part;
        ownInk := ink / Sqr(side);
        Continue;
      end;
      { what is free around it is whole logical px: 3 for a box of 14, where a quarter is 3.5 }
      AssertTrue(Format('%s: the tick is %.2f of the box wide, %.2f in a check box', [what, part, own]),
        Abs(part - own) <= 0.1);
      AssertTrue(Format('%s: as bold, %.3f of the box, %.3f in a check box', [what, ink / Sqr(side), ownInk]),
        (ink / Sqr(side) > ownInk * 0.75) and (ink / Sqr(side) < ownInk * 1.35));
    end;
  end;
end;

{ A theme's --checkbox-size: the tick grows with it, and 4 logical px stay free on each side. }
procedure TCheckMarkTest.ALargerBoxKeepsTheRoomAroundItsTick;
var
  c: TControl;
  box, tick: TRect;
  ink: Double;
begin
  FCtl.StyleOverride := FCtl.StyleOverride + ' :root { --checkbox-size: 24; }';
  c := MakeControl(0, 96);
  try
    Find(c, 0, 96, box, tick, ink);
  finally
    Done(c);
  end;
  AssertEquals('setup, the box', 24, box.Right - box.Left);
  AssertTrue(Format('the tick is %d px wide', [tick.Right - tick.Left]), tick.Right - tick.Left >= 15);
end;

{ The box gets smaller with the row. Breaks when what is left free around the tick does not: it is
  a dot then. And when the line stays as thick, which fills the angle of the tick. }
procedure TCheckMarkTest.TheTickStaysReadableInALowRow;
var
  c: TControl;
  box, tick: TRect;
  ink: Double;
  ppi, row: Integer;
  what: string;
begin
  for ppi in TIntegerDynArray.Create(96, 144) do
    for row := 8 to 18 do
    begin
      what := Format('a row of %d px at %d ppi', [row, ppi]);
      c := MakeControl(cGridCell, ppi);
      try
        TTyStringGrid(c).RowHeights[0] := row;
        Find(c, cGridCell, ppi, box, tick, ink);
      finally
        Done(c);
      end;
      AssertTrue(what + ': setup, there is a box', box.Bottom - box.Top >= 6);
      AssertTrue(Format('%s: the tick is %d px wide in a box of %d', [what, tick.Right - tick.Left,
        box.Right - box.Left]), (tick.Right - tick.Left) * 2 >= box.Right - box.Left - 1);
      AssertTrue(Format('%s: a line, not a blot: %.2f of the box', [what, ink / Sqr(box.Right - box.Left)]),
        ink < 0.27 * Sqr(box.Right - box.Left));
    end;
end;

{ --glyph-check with a blank for the tick: whoever still draws the built-in one has ink. }
procedure TCheckMarkTest.AThemesTickReachesEveryBox;
var
  c: TControl;
  box, tick: TRect;
  ink: Double;
  i: Integer;
begin
  FCtl.StyleOverride := FCtl.StyleOverride + ' :root { --glyph-check: "Arial" "\20"; }';
  for i := 0 to High(cWhere) do
  begin
    c := MakeControl(i, 96);
    try
      Find(c, i, 96, box, tick, ink);
    finally
      Done(c);
    end;
    AssertEquals(cWhere[i] + ': setup, its box', cBox[i], box.Right - box.Left);
    AssertTrue(cWhere[i] + ': the theme''s own tick', IsRectEmpty(tick));
  end;
end;

initialization
  RegisterTest(TCheckMarkTest);
end.
