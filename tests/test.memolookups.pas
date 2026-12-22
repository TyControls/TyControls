unit test.memolookups;
{$mode objfpc}{$H+}

{ #662: what the library keeps is found by keys compared byte by byte. A TStringList left as it is
  made puts every compare of a lookup through the locale -- two conversions to UTF-16 and a system
  call, ten times over for a hundred keys. Here the locale's two compares are counted. }

interface

uses
  Classes, SysUtils, Types, Forms, Controls, Graphics, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes, test.devicescale.support,
  tyControls.Types, tyControls.StyleModel, tyControls.Painter, tyControls.ImageCollection,
  tyControls.ImageDraw, tyControls.Icons.Lucide, tyControls.Panel, tyControls.Button,
  tyControls.TyLabel, tyControls.CheckBox, tyControls.Edit, tyControls.PageControl,
  tyControls.GlyphButtons, tyControls.Columns, tyControls.Grid, tyControls.TreeView;

type
  TTyMemoLookupTest = class(TTestCase)
  private
    FOld: TUnicodeStringManager;
    FCounting: Boolean;
    procedure Count;
    { stops counting, and wants none counted }
    procedure CheckNone(const AWhat: string);
  protected
    procedure TearDown; override;
  published
    procedure TestTheCountIsNotBlind;
    procedure TestStylesAndTokens;
    procedure TestTextSizes;
    procedure TestShadows;
    procedure TestIcons;
    procedure TestAnIconIsFoundByItsNameAsBefore;
    procedure TestControlsPaintedAgain;
  end;

implementation

var
  GCompares: Integer = 0;
  GBefore: TUnicodeStringManager;
  WidgetSetReady: Boolean = False;

function CountStr(const S1, S2: AnsiString): PtrInt;
begin
  Inc(GCompares);
  Result := GBefore.CompareStrAnsiStringProc(S1, S2);
end;

function CountText(const S1, S2: AnsiString): PtrInt;
begin
  Inc(GCompares);
  Result := GBefore.CompareTextAnsiStringProc(S1, S2);
end;

procedure NeedWidgetSet;
begin
  if WidgetSetReady then Exit;
  Forms.Application.Initialize;
  WidgetSetReady := True;
end;

procedure TTyMemoLookupTest.Count;
var
  m: TUnicodeStringManager;
begin
  GetUnicodeStringManager(FOld);
  GBefore := FOld;
  m := FOld;
  m.CompareStrAnsiStringProc := @CountStr;
  m.CompareTextAnsiStringProc := @CountText;
  GCompares := 0;
  SetUnicodeStringManager(m);
  FCounting := True;
end;

procedure TTyMemoLookupTest.CheckNone(const AWhat: string);
begin
  SetUnicodeStringManager(FOld);
  FCounting := False;
  AssertEquals(AWhat + ': compares through the locale', 0, GCompares);
end;

procedure TTyMemoLookupTest.TearDown;
begin
  if FCounting then SetUnicodeStringManager(FOld);
  FCounting := False;
end;

procedure TTyMemoLookupTest.TestTheCountIsNotBlind;
var
  l: TStringList;
begin
  l := TStringList.Create;
  try
    l.Sorted := True;
    l.Add('a');
    l.Add('b');
    Count;
    l.IndexOf('b');
    SetUnicodeStringManager(FOld);
    FCounting := False;
    AssertTrue('a list as it is made', GCompares > 0);
  finally
    l.Free;
  end;
end;

procedure TTyMemoLookupTest.TestStylesAndTokens;
const
  cKeys: array[0..7] of string = ('TyButton', 'TyEdit', 'TyPanel', 'TyCheckBox', 'TyMemo', 'TyTab',
    'TyListBox', 'TyComboBox');
var
  m: TTyStyleModel;
  pass, i: Integer;
  st: TTyState;
begin
  m := TTyStyleModel.Create;
  try
    m.LoadFromCss('TyButton{background:#00FF00;} TyButton.primary{background:#FF0000;}');
    for pass := 1 to 2 do
    begin
      if pass = 2 then Count;
      for i := 0 to High(cKeys) do
      begin
        for st := Low(TTyState) to High(TTyState) do
          m.ResolveStyle(cKeys[i], 'primary', [st]);
        m.ResolveMetric('--gap-' + IntToStr(i), i);
        m.ResolveToken('--accent');
        m.ResolveToken('--token-' + IntToStr(i));
        m.ResolveColorToken('--accent', 1);
        m.ResolveColorToken('--ink-' + IntToStr(i), 1);
        m.RawVar('--accent');
        m.RawVar('--raw-' + IntToStr(i));
      end;
    end;
    CheckNone('styles and tokens asked for again');
  finally
    m.Free;
  end;
end;

procedure TTyMemoLookupTest.TestTextSizes;
var
  pass, i, w, h: Integer;
  s: string;
begin
  NeedWidgetSet;
  for pass := 1 to 2 do
  begin
    if pass = 2 then Count;
    for i := 0 to 19 do
    begin
      s := 'Caption ' + IntToStr(i);
      TyMeasureRenderedTextWidth(s, '', 9, 400, 96);
      TyMeasureTextBlock(s, '', 9, 400, 96, 0, 0, w, h);
      TyMeasureTextBlock(s, '', 9, 400, 96, 40, 0, w, h);
    end;
  end;
  CheckNone('texts measured again');
end;

procedure TTyMemoLookupTest.TestShadows;
var
  p: TTyPainter;
  layer: TBGRABitmap;
  pass, i: Integer;
begin
  layer := TBGRABitmap.Create(200, 120);
  p := TTyPainter.Create;
  try
    p.BeginPaintOn(nil, Rect(0, 0, 200, 120), 96, layer);
    for pass := 1 to 2 do
    begin
      if pass = 2 then Count;
      for i := 1 to 6 do
        p.DropShadow(Rect(20, 20, 60 + i * 10, 80), 6, TyRGBA(0, 0, 0, 90), 6, Point(0, 2));
    end;
    CheckNone('shadows cast again');
    p.EndPaint;
  finally
    p.Free;
    layer.Free;
  end;
end;

procedure TTyMemoLookupTest.TestIcons;
const
  cNames: array[0..5] of string = ('house', 'moon', 'sun', 'x', 'check', 'bell');
var
  coll: TTyImageCollection;
  list: TTyVirtualImageList;
  icons: TTyLucideImageList;
  foreign: TImageList;
  m: TBGRABitmap;
  b: TBitmap;
  pass, i: Integer;
begin
  NeedWidgetSet;
  coll := TTyImageCollection.Create(nil);
  list := TTyVirtualImageList.Create(nil);
  icons := TTyLucideImageList.Create(nil);
  foreign := TImageList.Create(nil);
  b := TBitmap.Create;
  m := TBGRABitmap.Create(32, 32, BGRA(200, 40, 40));
  try
    b.PixelFormat := pf32bit;
    b.SetSize(16, 16);
    list.Collection := coll;
    for i := 0 to High(cNames) do
    begin
      coll.AddBitmap(cNames[i], m);
      list.Names.Add(cNames[i]);
      icons.Names.Add(cNames[i]);
      foreign.Add(b, nil);
    end;
    for pass := 1 to 2 do
    begin
      if pass = 2 then Count;
      for i := 0 to High(cNames) do
      begin
        AssertEquals(i, TyImageIndexOfName(list, cNames[i]));
        list.CachedIndex(i, 16);
        list.CachedIndex(i, 24);
        list.CachedDisabledIndex(i, 16);
        icons.CachedIndex(TyImageIndexOfName(icons, cNames[i]), 16);
        TyDrawImage(b.Canvas, foreign, i, 0, 0, 16, 96, False);
      end;
    end;
    CheckNone('icons taken again');
  finally
    m.Free;
    b.Free;
    foreign.Free;
    icons.Free;
    list.Free;
    coll.Free;
  end;
end;

{ TyImageIndexOfName asked TStringList.IndexOf: the first name that is the same but for its case,
  in the user's language. That is still the answer. }
procedure TTyMemoLookupTest.TestAnIconIsFoundByItsNameAsBefore;
const
  cNames: array[0..6] of string = ('Open', 'save', 'open', 'Öffnen', 'SAVE as', 'öffnen', '');
  cAsked: array[0..11] of string = ('open', 'OPEN', 'Save', 'save AS', 'öffnen', 'ÖFFNEN', 'Öffnen',
    'offnen', '', 'missing', 'sav', 'opens');
var
  coll: TTyImageCollection;
  list: TTyVirtualImageList;
  plain: TStringList;
  i: Integer;
begin
  coll := TTyImageCollection.Create(nil);
  list := TTyVirtualImageList.Create(nil);
  plain := TStringList.Create;
  try
    list.Collection := coll;
    for i := 0 to High(cNames) do
    begin
      list.Names.Add(cNames[i]);
      plain.Add(cNames[i]);
    end;
    for i := 0 to High(cAsked) do
      AssertEquals('"' + cAsked[i] + '"', plain.IndexOf(cAsked[i]), list.IndexOf(cAsked[i]));
  finally
    plain.Free;
    list.Free;
    coll.Free;
  end;
end;

procedure TTyMemoLookupTest.TestControlsPaintedAgain;
var
  f: TForm;
  kids: array of TWinControl;
  icons: TTyLucideImageList;
  pc: TTyPageControl;
  g: TTyStringGrid;
  t: TTyTreeView;
  sp: TTySpeedButton;
  pass, i, k: Integer;

  procedure Take(AControl: TWinControl; const ACaption: string);
  begin
    AControl.Parent := f;
    AControl.SetBounds(0, 0, 300, 200);
    AControl.Caption := ACaption;
    SetLength(kids, Length(kids) + 1);
    kids[High(kids)] := AControl;
  end;

begin
  NeedWidgetSet;
  f := TForm.CreateNew(nil);
  try
    f.SetBounds(0, 0, 900, 700);
    icons := TTyLucideImageList.Create(f);
    icons.Names.Add('house');
    icons.Names.Add('moon');
    Take(TTyPanel.Create(f), 'panel');
    Take(TTyButton.Create(f), 'button');
    Take(TTyCheckBox.Create(f), 'check');
    Take(TTyEdit.Create(f), 'edit');
    sp := TTySpeedButton.Create(f);
    sp.Images := icons;
    sp.ImageName := 'moon';
    Take(sp, 'speed');
    pc := TTyPageControl.Create(f);
    pc.Images := icons;
    Take(pc, '');
    pc.AddTab('one').ImageName := 'house';
    pc.AddTab('two').ImageName := 'moon';
    g := TTyStringGrid.Create(f);
    Take(g, '');
    for i := 0 to 3 do (g.Header.Columns.Add as TTyColumn).Text := 'col ' + IntToStr(i);
    g.RowCount := 12;
    for i := 0 to 11 do
      for k := 0 to 3 do g.Cells[k, i] := Format('cell %d %d', [k, i]);
    g.RowHeights[3] := 40;
    g.HideRow(5);
    t := TTyTreeView.Create(f);
    Take(t, '');
    for i := 0 to 7 do t.Items.AddChild(nil, 'node ' + IntToStr(i));
    for pass := 1 to 2 do
    begin
      if pass = 2 then Count;
      for i := 0 to High(kids) do TyPaintOwnSurface(kids[i], 1).Free;
    end;
    CheckNone('eight controls painted again');
  finally
    f.Free;
  end;
end;

initialization
  RegisterTest(TTyMemoLookupTest);
end.
