unit test.statusbar.repaint;
{$mode objfpc}{$H+}

{ #656: a new text in one panel of a status bar repaints that panel and nothing else.

  THE PICTURE MUST NOT CHANGE. What was asked to be repainted is read from the window system, the
  bar is painted once more into its old picture, clipped to that, and the result is compared with
  the bar painted whole. Win32 only: no other widgetset tells a test what it was asked. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}   { first: every unit after it wins a name they share }
  Classes, SysUtils, Types, Graphics, Controls, Forms, LCLType, LMessages, fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.PlatformWS, tyControls.Controller,
  tyControls.Base, tyControls.StatusBar
  {$IFDEF LCLWin32}, tyControls.Win32Layer, tyControls.Win32ClientBuffer{$ENDIF};

{$IFDEF LCLWin32}
type
  { The bar as an application gets it: neither Paint nor Invalidate is overridden. }
  TRepaintBar = class(TTyStatusBar)
  protected
    procedure WndProc(var Message: TLMessage); override;
  public
    Erases: Integer;    // the erase messages it got
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
    procedure Designing(AOn: Boolean);
    { the states a form file and a destructor put a component in }
    procedure Loading(AOn: Boolean);
    procedure BeginDestroying;
    procedure Slant;
    { LCL's layout pass over the children, which a form that is not Visible is never given }
    procedure LayoutPass;
  end;

  TOwnPaintBar = class(TRepaintBar)
  protected
    procedure Paint; override;
  end;

  TOwnInvalidateBar = class(TRepaintBar)
  public
    Told: Integer;
    procedure Invalidate; override;
  end;

  { A panel an application derived, with a property of its own that says it changed. }
  TOwnPanel = class(TTyStatusPanel)
  public
    procedure Touch;
  end;

  TRepaintBarClass = class of TRepaintBar;

  { A graphic child for a panel. }
  TPanelBox = class(TGraphicControl)
  protected
    procedure Paint; override;
    procedure BoundsChanged; override;
  public
    OnMoved: TNotifyEvent;
  end;

  TTyStatusBarRepaintTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    FBar: TRepaintBar;
    FBefore, FAfter: Graphics.TBitmap;
    FStain: Integer;              // pixels a handler found that are not the bar's
    FSource: Integer;             // the panel whose text DrawAnothersText shows
    procedure NewBar(AClass: TRepaintBarClass; ABuffered: Boolean = True; APPI: Integer = 96;
      ARightToLeft: Boolean = False);
    procedure DropBar;
    { what the window was asked to repaint since Settle, in the bar's own pixels }
    function Damage: TRect;
    procedure Settle;
    { paints the bar on ABmp, clipped to AClip, as LCL has a window painted }
    procedure PaintOn(ABmp: Graphics.TBitmap; const AClip: TRect);
    procedure PaintOnRegion(ABmp: Graphics.TBitmap; AClip: HRGN);
    { the bar's picture as it is now; and, after a change, the asked repaint done on it and
      compared with the bar painted whole. Returns the damage. }
    procedure Before;
    function CheckAfter(const AWhat: string): TRect;
    { how many pixels of FBefore and FAfter differ, but for those in ALess (0: none) }
    function Differ(ALess: HRGN = 0): Integer;
    procedure CheckRect(const AWhat: string; const AExpected, AActual: TRect);
    procedure CheckWhole(const AWhat: string);
    procedure CheckPanelsPictures(const AWhat: string);
    procedure CheckEveryClip(const AWhat: string);
    procedure DrawWide(AStatusBar: TTyCustomStatusBar; APanel: TTyStatusPanel;
      APainter: TTyPainter; const ARect: TRect);
    procedure DrawAnothersText(AStatusBar: TTyCustomStatusBar; APanel: TTyStatusPanel;
      APainter: TTyPainter; const ARect: TRect);
    procedure DrawAndLookRound(AStatusBar: TTyCustomStatusBar; APanel: TTyStatusPanel;
      APainter: TTyPainter; const ARect: TRect);
    procedure WidenTheFirst(Sender: TObject);
    procedure HandlePaint(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestATextRepaintsItsPanelOnly;
    procedure TestAPanelIsErasedAsTheBarIs;
    procedure TestTheRepaintedPanelLooksAsInAWholeRepaint;
    procedure TestTheSameOnEveryGround;
    procedure TestWhatMovesPanelsRepaintsTheBar;
    procedure TestSeveralChangesInOneUpdateRepaintTheBar;
    procedure TestAPanelThatDoesNotShowRepaintsNothing;
    procedure TestAPanelWithAControlRepaintsItself;
    procedure TestAnOwnerDrawnPanelRepaintsTheBar;
    procedure TestTheNeighbourOfAnOwnerDrawnPanel;
    procedure TestAnOwnerDrawnPanelThatShowsAnothersText;
    procedure TestAChangeInsideTheChangeIsNotTakenForIt;
    procedure TestAPanelOfTheApplicationsOwnRepaintsTheBar;
    procedure TestABarTheApplicationPaintsIsRepaintedWhole;
    procedure TestAnInvalidateOfTheApplicationsOwnIsStillCalled;
    procedure TestTheDesignerRepaintsTheBar;
    procedure TestABarBeingLoadedOrDestroyedAsksForNothing;
    procedure TestABarWithoutAWindowGetsNone;
    procedure TestOnlyThePanelsThatShowAreDrawn;
    procedure TestOnlyWhatShowsIsPrepared;
    procedure TestEveryPartOfTheBarLooksLikeTheWhole;
    procedure TestAnOwnerDrawnPanelGetsAWholeLayer;
  end;
{$ENDIF}

implementation

{$IFDEF LCLWin32}
const
  cW = 420;
  cH = 24;
  { a hairline, separators, a size grip }
  cPlain = 'TyStatusBar { background: #F4F4F4; color: #006000; border-color: #C00000; ' +
    'border-width: 1px; font-size: 9px; }';
  { with TRepaintBar.Slant: text that leans out of its box }
  cSlanted = 'TyStatusBar { background: #F4F4F4; color: #006000; border-color: #C00000; ' +
    'border-width: 2px; font-size: 13px; font-weight: bold; }';
  cGradient = 'TyStatusBar { background: linear-gradient(90deg, #FFFFFF, #3050FF); ' +
    'color: #006000; border-color: #C00000; border-width: 1px; font-size: 9px; }';
  cGlass = 'TyStatusBar { background: rgba(20, 90, 220, 0.4); color: #006000; ' +
    'border-color: #C00000; border-width: 1px; font-size: 9px; }';
  cNone = 'TyStatusBar { background: transparent; color: #006000; font-size: 9px; }';

type
  TLclAccess = class(TWinControl);

var
  GPrevTakes: TTyWin32TakesDCFn;
  GTaken: HDC;             { the memory DC the shared buffer takes as a window's }

function TakesTheFake(ADC: HDC): Boolean;
begin
  Result := (ADC <> 0) and (ADC = GTaken);
end;

function Solid(AColor: TTyColor): TTyFill;
begin
  Result := Default(TTyFill);
  Result.Kind := tfkSolid;
  Result.Color := AColor;
end;

{ ---- the bars ------------------------------------------------------------------------------ }

procedure TRepaintBar.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  inherited RenderTo(ACanvas, ARect, APPI);
end;

procedure TRepaintBar.WndProc(var Message: TLMessage);
begin
  if Message.Msg = LM_ERASEBKGND then Inc(Erases);
  inherited WndProc(Message);
end;

procedure TRepaintBar.Designing(AOn: Boolean);
begin
  SetDesigning(AOn, False);
end;

procedure TRepaintBar.Loading(AOn: Boolean);
begin
  if AOn then inherited Loading else Loaded;
end;

procedure TRepaintBar.BeginDestroying;
begin
  Destroying;
end;

procedure TRepaintBar.Slant;
begin
  Font.Style := [fsItalic, fsBold];
  if PanelTextStyle.FontWeight and TyFontItalic = 0 then
    raise Exception.Create('the panels are not drawn in italics');
end;

procedure TRepaintBar.LayoutPass;
var
  r: TRect;
begin
  r := ClientRect;
  AlignControls(nil, r);
end;

procedure TOwnPaintBar.Paint;
begin
  inherited Paint;
  { what an application lays over the bar: every text of it, in one place }
  if Panels.Count > 0 then
  begin
    Canvas.Brush.Color := clYellow;
    Canvas.FillRect(200, 4, 200 + 3 * Length(Panels[0].Text), 12);
  end;
end;

procedure TOwnInvalidateBar.Invalidate;
begin
  Inc(Told);
  inherited Invalidate;
end;

procedure TOwnPanel.Touch;
begin
  Changed(False);
end;

procedure TPanelBox.Paint;
begin
  Canvas.Brush.Color := clRed;
  Canvas.FillRect(0, 0, Width, Height);
end;

procedure TPanelBox.BoundsChanged;
begin
  inherited BoundsChanged;
  if Assigned(OnMoved) then OnMoved(Self);
end;

{ ---- the fixture --------------------------------------------------------------------------- }

procedure TTyStatusBarRepaintTest.SetUp;
begin
  inherited SetUp;
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(cPlain);
  GPrevTakes := TyWin32SharedBufferTakes;
  TyWin32SharedBufferTakes := @TakesTheFake;
  GTaken := 0;
  FStain := 0;
end;

procedure TTyStatusBarRepaintTest.TearDown;
begin
  DropBar;
  FreeAndNil(FBefore);
  FreeAndNil(FAfter);
  TyWin32SharedBufferTakes := GPrevTakes;
  GTaken := 0;
  FreeAndNil(FCtl);
  inherited TearDown;
end;

procedure TTyStatusBarRepaintTest.DropBar;
begin
  FBar := nil;
  FreeAndNil(FForm);
end;

{ Five panels: 60 wide, the fill panel, 70, a sliver of 3 and 80 to the end, where the grip is.
  A window that is hidden keeps no update region: it is shown, far off the screen and not
  activated. }
procedure TTyStatusBarRepaintTest.NewBar(AClass: TRepaintBarClass; ABuffered: Boolean;
  APPI: Integer; ARightToLeft: Boolean);
const
  cWidths: array[0..4] of Integer = (60, 0, 70, 3, 80);
var
  i: Integer;
begin
  DropBar;
  FForm := TForm.CreateNew(nil);
  FForm.Color := clSkyBlue;
  FForm.SetBounds(-6000, -6000, cW, cH);
  FForm.ClientWidth := cW;
  FForm.ClientHeight := cH;
  FBar := AClass.Create(FForm);
  FBar.Align := alNone;
  FBar.DoubleBuffered := ABuffered;
  FBar.Controller := FCtl;
  if ARightToLeft then FBar.BiDiMode := bdRightToLeft else FBar.BiDiMode := bdLeftToRight;
  FBar.Parent := FForm;
  FBar.Font.PixelsPerInch := APPI;
  FBar.SetBounds(0, 0, cW, cH);
  for i := 0 to High(cWidths) do
  begin
    FBar.Panels.Add.Width := cWidths[i];
    FBar.Panels[i].Text := 'Panel ' + IntToStr(i);
  end;
  FForm.HandleNeeded;
  FBar.HandleNeeded;
  Windows.SetWindowPos(FForm.Handle, 0, -6000, -6000, 0, 0,
    SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE or SWP_SHOWWINDOW);
  Windows.ShowWindow(FBar.Handle, SW_SHOWNA);
  FForm.ClientWidth := cW;
  FForm.ClientHeight := cH;
  FBar.SetBounds(0, 0, cW, cH);
  Settle;
end;

procedure TTyStatusBarRepaintTest.Settle;
begin
  Windows.RedrawWindow(FForm.Handle, nil, 0, RDW_VALIDATE or RDW_ALLCHILDREN);
end;

function TTyStatusBarRepaintTest.Damage: TRect;
var
  r: Windows.RECT;
begin
  if Windows.GetUpdateRect(FBar.Handle, @r, False) then
    Result := Types.Rect(r.Left, r.Top, r.Right, r.Bottom)
  else
    Result := Types.Rect(0, 0, 0, 0);
end;

procedure TTyStatusBarRepaintTest.CheckRect(const AWhat: string; const AExpected, AActual: TRect);
begin
  AssertEquals(AWhat,
    Format('(%d,%d)-(%d,%d)', [AExpected.Left, AExpected.Top, AExpected.Right, AExpected.Bottom]),
    Format('(%d,%d)-(%d,%d)', [AActual.Left, AActual.Top, AActual.Right, AActual.Bottom]));
end;

procedure TTyStatusBarRepaintTest.CheckWhole(const AWhat: string);
begin
  CheckRect(AWhat, Types.Rect(0, 0, FBar.Width, FBar.Height), Damage);
end;

function NewPicture: Graphics.TBitmap;
begin
  Result := Graphics.TBitmap.Create;
  Result.PixelFormat := pf32bit;
  Result.SetSize(cW, cH);
  Result.Canvas.Brush.Color := clFuchsia;
  Result.Canvas.FillRect(0, 0, cW, cH);
end;

{ What ABmp holds. By way of a new bitmap: LCL keeps the pixels it read once, and does not notice
  what was painted on the DC since. }
function PixelsOf(ABmp: Graphics.TBitmap): TBGRABitmap;
var
  copy: Graphics.TBitmap;
begin
  copy := NewPicture;
  try
    Windows.BitBlt(copy.Canvas.Handle, 0, 0, cW, cH, ABmp.Canvas.Handle, 0, 0, SRCCOPY);
    Result := TBGRABitmap.Create(copy);
  finally
    copy.Free;
  end;
end;

procedure TTyStatusBarRepaintTest.PaintOn(ABmp: Graphics.TBitmap; const AClip: TRect);
var
  rgn: HRGN;
begin
  rgn := Windows.CreateRectRgn(AClip.Left, AClip.Top, AClip.Right, AClip.Bottom);
  try
    PaintOnRegion(ABmp, rgn);
  finally
    Windows.DeleteObject(rgn);
  end;
end;

procedure TTyStatusBarRepaintTest.PaintOnRegion(ABmp: Graphics.TBitmap; AClip: HRGN);
var
  dc: HDC;
  box: Windows.RECT;
begin
  if Windows.GetRgnBox(AClip, @box) = NULLREGION then Exit;   { no paint message at all }
  dc := ABmp.Canvas.Handle;
  Windows.SelectClipRgn(dc, AClip);
  GTaken := dc;
  try
    { the erase as win32callback's SendPaintMessage sends it, and the paint message }
    Include(TLclAccess(FBar).FWinControlFlags, wcfEraseBackground);
    try
      FBar.Perform(LM_ERASEBKGND, WParam(dc), 0);
    finally
      Exclude(TLclAccess(FBar).FWinControlFlags, wcfEraseBackground);
    end;
    FBar.Perform(LM_PAINT, WParam(dc), 0);
  finally
    GTaken := 0;
    Windows.SelectClipRgn(dc, 0);
  end;
end;

procedure TTyStatusBarRepaintTest.Before;
begin
  FreeAndNil(FBefore);
  FBefore := NewPicture;
  PaintOn(FBefore, Types.Rect(0, 0, cW, cH));
  Settle;
end;

function TTyStatusBarRepaintTest.Differ(ALess: HRGN): Integer;
var
  a, b: TBGRABitmap;
  x, y: Integer;
begin
  Result := 0;
  a := PixelsOf(FBefore);
  b := PixelsOf(FAfter);
  try
    for y := 0 to cH - 1 do
      for x := 0 to cW - 1 do
        if ((PLongWord(a.ScanLine[y] + x)^ xor PLongWord(b.ScanLine[y] + x)^) and $FFFFFF <> 0)
          and ((ALess = 0) or not Windows.PtInRegion(ALess, x, y)) then
          Inc(Result);
  finally
    a.Free;
    b.Free;
  end;
end;

function TTyStatusBarRepaintTest.CheckAfter(const AWhat: string): TRect;
var
  asked: HRGN;
begin
  Result := Damage;
  asked := Windows.CreateRectRgn(0, 0, 0, 0);
  try
    Windows.GetUpdateRgn(FBar.Handle, asked, False);
    FreeAndNil(FAfter);
    FAfter := NewPicture;
    PaintOn(FAfter, Types.Rect(0, 0, cW, cH));
    AssertEquals(AWhat + ': pixels that changed and were not asked for', 0, Differ(asked));
    PaintOnRegion(FBefore, asked);
    AssertEquals(AWhat + ': pixels not as in a whole repaint', 0, Differ);
  finally
    Windows.DeleteObject(asked);
  end;
  Settle;
end;

{ ---- the tests ----------------------------------------------------------------------------- }

procedure TTyStatusBarRepaintTest.TestATextRepaintsItsPanelOnly;
var
  i: Integer;
begin
  NewBar(TRepaintBar);
  FBar.Invalidate;
  CheckWhole('setup: a whole repaint');
  Settle;
  for i := 0 to 4 do
  begin
    CheckRect('setup: nothing waits', Types.Rect(0, 0, 0, 0), Damage);
    FBar.Panels[i].Text := 'Ln ' + IntToStr(i);
    CheckRect('the text of panel ' + IntToStr(i), FBar.PanelRect(i), Damage);
    Settle;
    FBar.Panels[i].Alignment := taRightJustify;
    CheckRect('the alignment of panel ' + IntToStr(i), FBar.PanelRect(i), Damage);
    Settle;
    FBar.Panels[i].Text := 'Ln ' + IntToStr(i);
    CheckRect('the same text again', Types.Rect(0, 0, 0, 0), Damage);
  end;
end;

procedure TTyStatusBarRepaintTest.TestAPanelIsErasedAsTheBarIs;
var
  r: Windows.RECT;
begin
  NewBar(TRepaintBar);
  FBar.Erases := 0;
  FBar.Invalidate;
  Windows.GetUpdateRect(FBar.Handle, @r, True);   { sends the erase, when one was asked for }
  AssertEquals('setup: Invalidate has the bar erased', 1, FBar.Erases);
  Settle;
  FBar.Panels[2].Text := 'new';
  Windows.GetUpdateRect(FBar.Handle, @r, True);
  AssertEquals('and so has a new text', 2, FBar.Erases);
end;

procedure TTyStatusBarRepaintTest.CheckPanelsPictures(const AWhat: string);
const
  cTexts: array[0..6] of string = ('Ln 12, Col 80', 'ffffjjjjWWWWffffjjjjWWWWffffjjjjWWWWffffjjjj',
    'j', '', '第 12 行,第 80 列', 'سطر 12 عمود 80 سطر 12 عمود 80 سطر 12', 'first' + #10 + 'second');
var
  i, t: Integer;
  a: TAlignment;
  r: TRect;
begin
  Before;
  for i := 0 to 4 do
  begin
    for t := 0 to High(cTexts) do
    begin
      FBar.Panels[i].Text := cTexts[t];
      r := CheckAfter(Format('%s, panel %d, text %d', [AWhat, i, t]));
      CheckRect(Format('%s, panel %d, text %d', [AWhat, i, t]), FBar.PanelRect(i), r);
    end;
    FBar.Panels[i].Text := 'Col 80';
    Before;
    for a := High(TAlignment) downto Low(TAlignment) do
    begin
      FBar.Panels[i].Alignment := a;
      CheckAfter(Format('%s, panel %d, alignment %d', [AWhat, i, Ord(a)]));
    end;
  end;
end;

procedure TTyStatusBarRepaintTest.TestTheRepaintedPanelLooksAsInAWholeRepaint;
var
  buffered, rtl: Boolean;
  ppi, css: Integer;
begin
  for css := 0 to 1 do
  begin
    if css = 0 then FCtl.LoadThemeCss(cPlain) else FCtl.LoadThemeCss(cSlanted);
    for buffered := False to True do
      for rtl := False to True do
        for ppi := 2 to 3 do
        begin
          NewBar(TRepaintBar, buffered, 48 * ppi, rtl);
          if css = 1 then FBar.Slant;
          CheckPanelsPictures(Format('theme %d, buffered %d, right to left %d, %d PPI',
            [css, Ord(buffered), Ord(rtl), 48 * ppi]));
        end;
  end;
end;

procedure TTyStatusBarRepaintTest.TestTheSameOnEveryGround;
const
  cGrounds: array[0..2] of string = (cGradient, cGlass, cNone);
var
  i: Integer;
  buffered: Boolean;
begin
  for i := 0 to High(cGrounds) do
    for buffered := False to True do
    begin
      FCtl.LoadThemeCss(cGrounds[i]);
      NewBar(TRepaintBar, buffered);
      Before;
      FBar.Panels[2].Text := 'other';
      CheckRect('setup', FBar.PanelRect(2), CheckAfter(Format('ground %d', [i])));
      FreeAndNil(FAfter);
      FAfter := NewPicture;
      AssertTrue('setup: the bar is painted', Differ > cW * cH div 2);
    end;
end;

procedure TTyStatusBarRepaintTest.TestWhatMovesPanelsRepaintsTheBar;
var
  others: TRepaintBar;
begin
  NewBar(TRepaintBar);
  Before;
  FBar.Panels[0].Width := 90;
  CheckWhole('a width');
  CheckAfter('a width');
  FBar.Panels[1].Width := 40;
  CheckWhole('no fill panel any more');
  CheckAfter('no fill panel any more');
  FBar.Panels[4].Index := 0;
  CheckWhole('another order');
  CheckAfter('another order');
  FBar.Panels.Add.Text := 'new';
  CheckWhole('one more');
  CheckAfter('one more');
  FBar.Panels.Delete(1);
  CheckWhole('one less');
  CheckAfter('one less');
  FBar.BiDiMode := bdRightToLeft;
  CheckWhole('the reading direction');
  CheckAfter('the reading direction');
  FBar.SizeGrip := False;
  CheckWhole('the size grip');
  CheckAfter('the size grip');
  others := TRepaintBar.Create(FForm);
  others.Panels.Add.Text := 'a';
  others.Panels.Add.Text := 'b';
  FBar.Panels := others.Panels;
  CheckWhole('all of them');
  CheckAfter('all of them');
  FBar.SimplePanel := True;
  CheckWhole('SimplePanel');
  CheckAfter('SimplePanel');
  FBar.SimpleText := 'one line';
  CheckWhole('SimpleText');
  CheckAfter('SimpleText');
end;

procedure TTyStatusBarRepaintTest.TestSeveralChangesInOneUpdateRepaintTheBar;
var
  r: TRect;
begin
  NewBar(TRepaintBar);
  Before;
  FBar.Panels.BeginUpdate;
  try
    FBar.Panels[0].Text := 'one';
    FBar.Panels[2].Text := 'two';
    CheckRect('held back until the end', Types.Rect(0, 0, 0, 0), Damage);
  finally
    FBar.Panels.EndUpdate;
  end;
  CheckWhole('the end of the update');
  CheckAfter('the end of the update');
  { and nothing is left over from it }
  FBar.Panels[0].Width := 61;
  CheckWhole('a width after it');
  Settle;
  { two changes on their own: both panels }
  Before;
  FBar.Panels[0].Text := 'three';
  FBar.Panels[2].Text := 'four';
  r := TRect.Union(FBar.PanelRect(0), FBar.PanelRect(2));
  CheckRect('two panels', r, Damage);
  CheckAfter('two panels');
end;

procedure TTyStatusBarRepaintTest.TestAPanelThatDoesNotShowRepaintsNothing;
begin
  NewBar(TRepaintBar);
  { a second fill panel gets no width }
  FBar.Panels[2].Width := 0;
  AssertTrue('setup: the cell is empty', FBar.PanelRect(2).Right = FBar.PanelRect(2).Left);
  Before;
  FBar.Panels[2].Text := 'nobody sees this';
  CheckRect('a panel without a width', Types.Rect(0, 0, 0, 0), CheckAfter('no width'));
  FBar.SimplePanel := True;
  FBar.SimpleText := 'simple';
  Before;
  FBar.Panels[0].Text := 'Saved';
  CheckRect('a panel of a bar that shows SimpleText', Types.Rect(0, 0, 0, 0),
    CheckAfter('SimplePanel'));
  FBar.SimplePanel := False;
  CheckWhole('the panels are back');
  CheckAfter('with the text they were given');
end;

procedure TTyStatusBarRepaintTest.TestAPanelWithAControlRepaintsItself;
var
  box: TPanelBox;
  buffered: Boolean;
begin
  for buffered := False to True do
  begin
    NewBar(TRepaintBar, buffered);
    Before;
    box := TPanelBox.Create(FForm);
    box.SetBounds(0, 0, 16, 12);
    FBar.Panels[2].Control := box;
    CheckWhole('the control comes');
    CheckAfter('the control comes');
    FBar.Panels[2].Text := 'beside it';
    CheckRect('its panel''s text', FBar.PanelRect(2), CheckAfter('beside a control'));
    box.Width := 30;
    FBar.LayoutPass;
    CheckWhole('the control grows');
    CheckAfter('the control grows');
    box.Visible := False;
    FBar.LayoutPass;
    CheckWhole('the control is hidden');
    CheckAfter('the control is hidden');
    FBar.Panels[2].Control := nil;
    Settle;
  end;
end;

procedure TTyStatusBarRepaintTest.DrawWide(AStatusBar: TTyCustomStatusBar;
  APanel: TTyStatusPanel; APainter: TTyPainter; const ARect: TRect);
begin
  { a handler is free to paint past its cell, and to paint from the panel's text }
  APainter.FillBackground(Types.Rect(ARect.Left - 12, 6, ARect.Right + 9, 16),
    Solid(TyRGBA(250, 10 * Length(APanel.Text), 0, 255)), 0);
end;

procedure TTyStatusBarRepaintTest.TestAnOwnerDrawnPanelRepaintsTheBar;
begin
  NewBar(TRepaintBar);
  FBar.OnDrawPanel := @DrawWide;
  Before;
  FBar.Panels[2].Style := psOwnerDraw;
  CheckWhole('it is the application''s now');
  CheckAfter('it is the application''s now');
  FBar.Panels[2].Text := 'longer than it was';
  CheckWhole('its text');
  CheckAfter('its text');
  FBar.Panels[2].Alignment := taCenter;
  CheckWhole('its alignment');
  CheckAfter('its alignment');
  FBar.Panels[2].Style := psText;
  CheckWhole('and the bar''s again');
  CheckAfter('and the bar''s again');
end;

procedure TTyStatusBarRepaintTest.TestTheNeighbourOfAnOwnerDrawnPanel;
var
  i: Integer;
  buffered: Boolean;
begin
  { What the handler paints into the cells beside it is there after they were repainted. }
  for buffered := False to True do
  begin
    NewBar(TRepaintBar, buffered);
    FBar.OnDrawPanel := @DrawWide;
    FBar.Panels[2].Style := psOwnerDraw;
    Before;
    for i := 0 to 4 do
      if i <> 2 then
      begin
        FBar.Panels[i].Text := 'beside ' + IntToStr(i);
        AssertFalse('panel ' + IntToStr(i) + ' is not all of the bar',
          Types.EqualRect(Damage, Types.Rect(0, 0, cW, cH)));
        CheckAfter('panel ' + IntToStr(i) + ' beside an owner-drawn one');
      end;
  end;
end;

procedure TTyStatusBarRepaintTest.DrawAnothersText(AStatusBar: TTyCustomStatusBar;
  APanel: TTyStatusPanel; APainter: TTyPainter; const ARect: TRect);
begin
  AStatusBar.DrawPanelText(APainter, ARect, AStatusBar.Panels[FSource].Text);
end;

procedure TTyStatusBarRepaintTest.TestAnOwnerDrawnPanelThatShowsAnothersText;
var
  buffered: Boolean;
begin
  for buffered := False to True do
  begin
    NewBar(TRepaintBar, buffered);
    FSource := 0;
    FBar.OnDrawPanel := @DrawAnothersText;
    FBar.Panels[4].Style := psOwnerDraw;
    Before;
    FBar.Panels[0].Text := 'Saved';
    CheckRect('from the first panel to the one that shows its text',
      TRect.Union(FBar.PanelRect(0), FBar.PanelRect(4)), CheckAfter('two cells'));
    { a panel with no width does not show, but its text may }
    FBar.Panels[0].Width := 0;
    AssertTrue('setup: the second fill panel has no width', FBar.PanelRect(1).IsEmpty);
    FSource := 1;
    Before;
    FBar.Panels[1].Text := 'kept elsewhere';
    CheckRect('the one that shows it', FBar.PanelRect(4), CheckAfter('one cell'));
  end;
end;

procedure TTyStatusBarRepaintTest.WidenTheFirst(Sender: TObject);
begin
  FBar.Panels[0].Width := 120;
end;

procedure TTyStatusBarRepaintTest.TestAChangeInsideTheChangeIsNotTakenForIt;
var
  box: TPanelBox;
begin
  { A new text also puts the panels' controls in their places. One that has to go back to its
    place tells the application, and that may change the very same panel in another way. }
  NewBar(TRepaintBar);
  box := TPanelBox.Create(FForm);
  box.SetBounds(0, 0, 16, 12);
  FBar.Panels[0].Control := box;
  FBar.DisableAutoSizing;
  try
    box.Left := box.Left + 3;
    Before;
    box.OnMoved := @WidenTheFirst;
    FBar.Panels[0].Text := 'new';
    box.OnMoved := nil;
    AssertEquals('setup: the handler ran', 120, FBar.Panels[0].Width);
    CheckWhole('a width from inside a new text');
  finally
    FBar.EnableAutoSizing;
  end;
end;

procedure TTyStatusBarRepaintTest.TestAPanelOfTheApplicationsOwnRepaintsTheBar;
var
  p: TOwnPanel;
begin
  NewBar(TRepaintBar);
  p := TOwnPanel.Create(FBar.Panels);
  Before;
  p.Touch;
  CheckWhole('a change the bar knows nothing about');
  CheckAfter('a change the bar knows nothing about');
  p.Text := 'its text';
  CheckRect('its text is a text like any other', FBar.PanelRect(p.Index), CheckAfter('its text'));
end;

procedure TTyStatusBarRepaintTest.HandlePaint(Sender: TObject);
begin
  FBar.Canvas.Brush.Color := clYellow;
  FBar.Canvas.FillRect(200, 4, 200 + 3 * Length(FBar.Panels[0].Text), 12);
end;

procedure TTyStatusBarRepaintTest.TestABarTheApplicationPaintsIsRepaintedWhole;
begin
  NewBar(TOwnPaintBar);
  Before;
  FBar.Panels[0].Text := 'a much longer text';
  CheckWhole('a Paint of its own');
  CheckAfter('a Paint of its own');
  NewBar(TRepaintBar);
  FBar.OnPaint := @HandlePaint;
  Before;
  FBar.Panels[0].Text := 'a much longer text';
  CheckWhole('an OnPaint handler');
  CheckAfter('an OnPaint handler');
end;

procedure TTyStatusBarRepaintTest.TestAnInvalidateOfTheApplicationsOwnIsStillCalled;
var
  n: Integer;
begin
  NewBar(TOwnInvalidateBar);
  n := TOwnInvalidateBar(FBar).Told;
  FBar.Panels[2].Text := 'new';
  AssertEquals('it is told once', n + 1, TOwnInvalidateBar(FBar).Told);
  CheckWhole('and the bar repainted');
end;

procedure TTyStatusBarRepaintTest.TestTheDesignerRepaintsTheBar;
begin
  NewBar(TRepaintBar);
  FBar.Designing(True);
  try
    FBar.Panels[2].Text := 'new';
    CheckWhole('in the designer');
  finally
    FBar.Designing(False);
  end;
end;

procedure TTyStatusBarRepaintTest.TestABarBeingLoadedOrDestroyedAsksForNothing;
begin
  { as Invalidate, which LCL lets pass in both states }
  NewBar(TRepaintBar);
  FBar.Loading(True);
  FBar.Panels[2].Text := 'new';
  CheckRect('while it is loaded', Types.Rect(0, 0, 0, 0), Damage);
  FBar.Loading(False);
  Settle;
  FBar.BeginDestroying;
  FBar.Panels[2].Text := 'newer';
  CheckRect('while it is destroyed', Types.Rect(0, 0, 0, 0), Damage);
end;

procedure TTyStatusBarRepaintTest.TestABarWithoutAWindowGetsNone;
var
  bar: TOwnInvalidateBar;
begin
  NewBar(TRepaintBar);
  bar := TOwnInvalidateBar.Create(FForm);
  bar.Controller := FCtl;
  bar.Panels.Add.Text := 'one';
  bar.Told := 0;
  bar.Panels[0].Text := 'two';
  AssertEquals('Invalidate as before', 1, bar.Told);
  FBar := TRepaintBar.Create(FForm);
  FBar.Controller := FCtl;
  FBar.Parent := FForm;
  FBar.Visible := False;
  FBar.Panels.Add.Text := 'one';
  AssertFalse('setup: no window', FBar.HandleAllocated);
  FBar.Panels[0].Text := 'two';
  AssertFalse('a new text makes none', FBar.HandleAllocated);
end;

procedure TTyStatusBarRepaintTest.TestOnlyThePanelsThatShowAreDrawn;
var
  log: TStringList;
  bmp: Graphics.TBitmap;

  function Middle(const ACell: TRect): TRect;
  begin
    Result := Types.Rect(ACell.Left + 2, ACell.Top, ACell.Right - 2, ACell.Bottom);
  end;

  function Drawn(const AClip: TRect): string;
  var
    i: Integer;
  begin
    log.Clear;
    PaintOn(bmp, AClip);
    Result := '';
    for i := 0 to log.Count - 1 do
      Result := Result + Copy(log[i], 1, Pos(#9, log[i]) - 1) + ';';
  end;

begin
  NewBar(TRepaintBar);
  log := TStringList.Create;
  bmp := NewPicture;
  try
    TyPainterTextLogForTest(log);
    try
      AssertEquals('all of the bar', 'Panel 0;Panel 1;Panel 2;Panel 3;Panel 4;',
        Drawn(Types.Rect(0, 0, cW, cH)));
      AssertEquals('one panel', 'Panel 1;', Drawn(Middle(FBar.PanelRect(1))));
      AssertEquals('the edge between two', 'Panel 1;Panel 2;',
        Drawn(Types.Rect(FBar.PanelRect(2).Left - 2, 0, FBar.PanelRect(2).Left + 2, cH)));
      AssertEquals('the bar''s own padding', '', Drawn(Types.Rect(0, 0, 3, cH)));
      FBar.OnDrawPanel := @DrawWide;
      FBar.Panels[3].Style := psOwnerDraw;
      AssertEquals('one panel of a bar with an owner-drawn one', 'Panel 1;',
        Drawn(Middle(FBar.PanelRect(1))));
    finally
      TyPainterTextLogForTest(nil);
    end;
  finally
    bmp.Free;
    log.Free;
  end;
end;

{ leave every kept block of memory red, so that a layer that is not cleared shows it }
procedure StainTheMemory;
var
  a: array[0..TyWin32LayerBlocksKeptMax - 1] of TBGRABitmap;
  i: Integer;
begin
  for i := 0 to High(a) do
  begin
    a[i] := TyNewLayer(cW, cH);
    a[i].Fill(BGRA(255, 0, 0, 255));
  end;
  for i := 0 to High(a) do a[i].Free;
end;

procedure TTyStatusBarRepaintTest.TestOnlyWhatShowsIsPrepared;
var
  bmp: Graphics.TBitmap;
  n: Int64;
  r: TRect;
begin
  NewBar(TRepaintBar);
  bmp := NewPicture;
  try
    r := FBar.PanelRect(2);
    n := TyWin32LayerPixelsCleared;
    PaintOn(bmp, r);
    AssertEquals('pixels prepared for one panel', (r.Right - r.Left) * (r.Bottom - r.Top),
      TyWin32LayerPixelsCleared - n);
    FBar.Panels[1].Style := psOwnerDraw;   { not drawn in SimplePanel mode }
    FBar.SimplePanel := True;
    n := TyWin32LayerPixelsCleared;
    PaintOn(bmp, Types.Rect(10, 0, 20, cH));
    AssertEquals('and for a part of SimpleText', 10 * cH, TyWin32LayerPixelsCleared - n);
  finally
    bmp.Free;
  end;
end;

procedure TTyStatusBarRepaintTest.CheckEveryClip(const AWhat: string);
var
  whole, part: TBGRABitmap;
  bmp: Graphics.TBitmap;
  x, w, px, py, bad: Integer;
begin
  { strips of 1 and of 5 columns, side by side over the whole bar }
  FreeAndNil(FAfter);
  FAfter := NewPicture;
  FBar.RenderTo(FAfter.Canvas, Types.Rect(0, 0, cW, cH), FBar.Font.PixelsPerInch);
  whole := PixelsOf(FAfter);
  bmp := NewPicture;
  try
    for w := 0 to 1 do
    begin
      { every strip of a pass on one picture: together they are the bar }
      bmp.Canvas.Brush.Color := clFuchsia;
      bmp.Canvas.FillRect(0, 0, cW, cH);
      x := 0;
      while x < cW do
      begin
        StainTheMemory;
        Windows.SelectClipRgn(bmp.Canvas.Handle, 0);
        Windows.IntersectClipRect(bmp.Canvas.Handle, x, 0, x + 1 + 4 * w, cH);
        FBar.RenderTo(bmp.Canvas, Types.Rect(0, 0, cW, cH), FBar.Font.PixelsPerInch);
        Inc(x, 1 + 4 * w);
      end;
      Windows.SelectClipRgn(bmp.Canvas.Handle, 0);
      part := PixelsOf(bmp);
      try
        bad := 0;
        for py := 0 to cH - 1 do
          for px := 0 to cW - 1 do
            if (PLongWord(whole.ScanLine[py] + px)^ xor PLongWord(part.ScanLine[py] + px)^)
              and $FFFFFF <> 0 then Inc(bad);
        AssertEquals(Format('%s, strips of %d', [AWhat, 1 + 4 * w]), 0, bad);
      finally
        part.Free;
      end;
    end;
  finally
    bmp.Free;
    whole.Free;
  end;
end;

procedure TTyStatusBarRepaintTest.TestEveryPartOfTheBarLooksLikeTheWhole;
const
  cThemes: array[0..3] of string = (cPlain, cSlanted, cGradient, cGlass);
var
  i, ppi, w: Integer;
  rtl: Boolean;
  what: string;
begin
  for i := 0 to High(cThemes) do
    for rtl := False to True do
      for ppi := 2 to 3 do
      begin
        if (i > 1) and (rtl or (ppi > 2)) then Continue;   { the grounds, once each }
        FCtl.LoadThemeCss(cThemes[i]);
        NewBar(TRepaintBar, True, 48 * ppi, rtl);
        if i = 1 then FBar.Slant;
        what := Format('theme %d, right to left %d, %d PPI', [i, Ord(rtl), 48 * ppi]);
        FBar.Panels[0].Text := 'سطر 12';
        FBar.Panels[1].Alignment := taCenter;
        FBar.Panels[2].Alignment := taRightJustify;
        FBar.Panels[4].Text := '第 80 列 and more than fits';
        CheckEveryClip(what);
        { a last panel without a width: its rule stands alone, beside the cell }
        w := FBar.Panels[1].Width;
        FBar.Panels[4].Index := 1;
        FBar.Panels[2].Width := (cW - 2 * MulDiv(6, ppi, 2) - FBar.PanelRect(0).Right
          + FBar.PanelRect(0).Left - FBar.PanelRect(1).Right + FBar.PanelRect(1).Left
          - FBar.PanelRect(3).Right + FBar.PanelRect(3).Left) * 2 div ppi;
        FBar.Panels[4].Width := 0;
        AssertTrue(what + ', setup: a last panel that is only its rule',
          FBar.PanelRect(4).Right - FBar.PanelRect(4).Left <= 1);
        CheckEveryClip(what + ', the last without a width');
        FBar.Panels[4].Width := 3;
        FBar.Panels[2].Width := w;
        FBar.Panels[1].Index := 4;
        FBar.OnDrawPanel := @DrawWide;
        FBar.Panels[2].Style := psOwnerDraw;
        CheckEveryClip(what + ', one owner-drawn');
        FBar.SimplePanel := True;
        FBar.SimpleText := 'A simple text over most of the bar, and a grip at its end';
        CheckEveryClip(what + ', SimplePanel');
      end;
end;

procedure TTyStatusBarRepaintTest.DrawAndLookRound(AStatusBar: TTyCustomStatusBar;
  APanel: TTyStatusPanel; APainter: TTyPainter; const ARect: TRect);
var
  x, y: Integer;
  px: TBGRAPixel;
begin
  { what a handler may do with the painter's layer: blur it, copy a part of it. Everything the
    bar paints before the first panel has to be there. }
  for y := 4 to cH - 1 do
    for x := 0 to cW - 1 do
    begin
      px := (APainter.Bitmap.ScanLine[y] + x)^;
      if (px.red <> $F4) or (px.green <> $F4) or (px.blue <> $F4) then Inc(FStain);
    end;
end;

procedure TTyStatusBarRepaintTest.TestAnOwnerDrawnPanelGetsAWholeLayer;
var
  bmp: Graphics.TBitmap;
begin
  NewBar(TRepaintBar);
  FBar.OnDrawPanel := @DrawAndLookRound;
  FBar.Panels[0].Style := psOwnerDraw;
  bmp := NewPicture;
  try
    StainTheMemory;
    PaintOn(bmp, FBar.PanelRect(0));
    AssertEquals('pixels of the layer that are not the bar''s ground', 0, FStain);
  finally
    bmp.Free;
  end;
end;

initialization
  RegisterTest(TTyStatusBarRepaintTest);
{$ENDIF}
end.
