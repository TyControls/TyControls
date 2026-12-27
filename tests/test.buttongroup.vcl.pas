unit test.buttongroup.vcl;
{$mode objfpc}{$H+}
{ #481: what TTyButtonGroup learned from VCL's TButtonGroup -- the Buttons collection and its
  Items view, images, hints, actions, command buttons, rows and columns, scrolling, dragging,
  the keyboard in rows, and owner draw. The default segmented bar is test.buttongroup's. }
interface
uses
  Classes, SysUtils, TypInfo, fpcunit, testregistry, Types, Forms, Controls, Graphics,
  LCLType, LMessages, ImgList, ActnList, Math,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Base, tyControls.ButtonGroup, tyControls.Types, tyControls.Controller,
  tyControls.ImageCollection;
type
  TVclGroup = class(TTyButtonGroup)
  public
    procedure Down(X, Y: Integer);
    procedure MoveTo(X, Y: Integer; ALeft: Boolean = True);
    procedure Up(X, Y: Integer);
    procedure Key(AKey: Word);
    procedure Render(ACanvas: TCanvas; const ARect: TRect);
    procedure Preferred(out AW, AH: Integer);
    function MaxScroll: Integer;
    function Wheel(ADelta: Integer): Boolean;
    function BarVisible: Boolean;
    function KeyLeft(AKey: Word): Word;
    procedure LoseCapture;
    function BasePressed: Boolean;
    function DrawState(AIndex: Integer): TTyButtonDrawState;
  public
    ForceFocus: Boolean;
    function Focused: Boolean; override;
  end;

  TButtonGroupVclTest = class(TTestCase)
  private
    FForm: TCustomForm;
    FCtl: TTyStyleController;
    FClicked: string;
    FReorder: string;
    FHot: string;
    FCalls: string;
    FExecuted: Integer;
    function NewGroup(AW, AH: Integer; const ACaptions: array of string): TVclGroup;
    procedure OnClicked(Sender: TObject; Index: Integer);
    procedure OnReorder(Sender: TObject; OldIndex, NewIndex: Integer);
    procedure OnHot(Sender: TObject; Index: Integer);
    procedure OnExec(Sender: TObject);
    procedure DrawLime(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TTyButtonDrawState);
    procedure DrawDefault(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TTyButtonDrawState);
    procedure BeforeRed(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TTyButtonDrawState);
    procedure AfterLog(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TTyButtonDrawState);
    procedure DrawNothing(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TTyButtonDrawState);
    { #763: a group of three on its own ground, painted the APath-th way (TGroupPath) }
    function Group763(APath: Integer): TVclGroup;
    function Shot763(AGroup: TVclGroup): TBitmap;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestLayoutWrapsRows;
    procedure TestLayoutRowsShareTheHeight;
    procedure TestLayoutFullSizeIsOneColumn;
    procedure TestLayoutDefaultIsTheSegmentRow;
    procedure TestItemsIsTheCaptionsOfButtons;
    procedure TestItemsMoveCarriesTheButton;
    procedure TestCaptionsOnlyStillWriteItems;
    procedure TestOldFormFileLoads;
    procedure TestClickIsDownAndUpOnOneButton;
    procedure TestSpaceClicksTheCurrentChoice;
    procedure TestCommandButtonsKeepNoSelection;
    procedure TestDisabledButtonIsPassedOver;
    procedure TestActionRunsInsteadOfTheEvent;
    procedure TestDragReordersAndSelectionFollows;
    procedure TestNoDragWithoutTheOption;
    procedure TestEscapeCancelsADrag;
    procedure TestRowsHitTestByBothAxes;
    procedure TestUpAndDownStepARow;
    procedure TestHintIsTheButtons;
    procedure TestHotButtonEvent;
    procedure TestOverflowingRowsScroll;
    procedure TestImageWidensTheCell;
    procedure TestImageIsDrawn;
    procedure TestOnDrawButtonReplaces;
    procedure TestBeforeDrawIsUnderTheCaption;
    { #750 }
    procedure TestTheOpacityOfItsStyleDimsIt;
    { #763 }
    procedure TestOneDisabledButtonLooksAsInADisabledGroup;
    procedure TestADisabledGroupIsDimmedOnce;
    procedure TestADisabledButtonOfAFadedGroupIsDimmedOnce;
    procedure TestTheIconOfADisabledButtonIsDimmedOnce;
    procedure TestTheIconIsDimmedWhereTheOpacitySaysNothing;
    procedure TestDrawDefaultButtonTakesTheStateItIsGiven;
    procedure TestTheLineADisabledButtonSharesIsDimmedToo;
    procedure TestDrawDefaultButtonPaintsTheDefault;
    procedure TestPlainBarLeavesSpaceAlone;
    procedure TestKeyboardButtonIsDrawnOnTop;
    procedure TestPressedLookOnlyOnCommandButtons;
    procedure TestLostCaptureEndsTheDrag;
    procedure TestStaleDragIsNotReplayed;
    procedure TestItemsAssignKeepsTheButtons;
    procedure TestRvTextInsertKeepsSelection;
  end;

implementation

const
  cCss = 'TyButtonGroup { background: #FFFFFF; color: #000000; border-width: 0px; ' +
    'border-radius: 0px; padding: 0px 0px; font-size: 12px; } ' +
    'TyButtonGroup:selected { background: #0000FF; color: #FFFFFF; border-width: 0px; } ' +
    ':root { --buttongroup-gap: 0px; --accent: #FF00FF; }';

{ TVclGroup }

procedure TVclGroup.Down(X, Y: Integer);
begin
  MouseDown(mbLeft, [ssLeft], X, Y);
end;

procedure TVclGroup.MoveTo(X, Y: Integer; ALeft: Boolean);
begin
  if ALeft then MouseMove([ssLeft], X, Y) else MouseMove([], X, Y);
end;

procedure TVclGroup.Up(X, Y: Integer);
begin
  MouseUp(mbLeft, [], X, Y);
end;

procedure TVclGroup.Key(AKey: Word);
var
  k: Word;
begin
  k := AKey;
  KeyDown(k, []);
end;

procedure TVclGroup.Render(ACanvas: TCanvas; const ARect: TRect);
begin
  RenderTo(ACanvas, ARect, 96);
end;

procedure TVclGroup.Preferred(out AW, AH: Integer);
begin
  AW := 0;
  AH := 0;
  CalculatePreferredSize(AW, AH, True);
end;

function TVclGroup.MaxScroll: Integer;
begin
  Result := MaxScrollOffset;
end;

function TVclGroup.Wheel(ADelta: Integer): Boolean;
begin
  Result := DoMouseWheel([], ADelta, Point(1, 1));
end;

function TVclGroup.BarVisible: Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to ControlCount - 1 do
    if Controls[i].Visible then Exit(True);
end;

function TVclGroup.KeyLeft(AKey: Word): Word;
begin
  Result := AKey;
  KeyDown(Result, []);
end;

function TVclGroup.BasePressed: Boolean;
begin
  Result := FPressed;
end;

procedure TVclGroup.LoseCapture;
begin
  CaptureChanged;
end;

function TVclGroup.DrawState(AIndex: Integer): TTyButtonDrawState;
begin
  Result := ButtonDrawState(AIndex);
end;

function TVclGroup.Focused: Boolean;
begin
  Result := ForceFocus or inherited Focused;
end;

{ TButtonGroupVclTest }

procedure TButtonGroupVclTest.SetUp;
begin
  FForm := TCustomForm.CreateNew(nil);
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(cCss);
  FClicked := '';
  FReorder := '';
  FHot := '';
  FCalls := '';
  FExecuted := 0;
end;

procedure TButtonGroupVclTest.TearDown;
begin
  FForm.Free;
  FCtl.Free;
end;

function TButtonGroupVclTest.NewGroup(AW, AH: Integer; const ACaptions: array of string): TVclGroup;
var
  i: Integer;
begin
  Result := TVclGroup.Create(FForm);
  Result.Controller := FCtl;
  Result.Parent := FForm;
  Result.SetBounds(0, 0, AW, AH);
  for i := 0 to High(ACaptions) do Result.Items.Add(ACaptions[i]);
  Result.OnButtonClicked := @OnClicked;
  Result.OnReorderButton := @OnReorder;
end;

procedure TButtonGroupVclTest.OnClicked(Sender: TObject; Index: Integer);
begin
  FClicked := FClicked + IntToStr(Index) + ';';
end;

procedure TButtonGroupVclTest.OnReorder(Sender: TObject; OldIndex, NewIndex: Integer);
begin
  FReorder := FReorder + Format('%d>%d;', [OldIndex, NewIndex]);
end;

procedure TButtonGroupVclTest.OnHot(Sender: TObject; Index: Integer);
begin
  FHot := FHot + IntToStr(Index) + ';';
end;

procedure TButtonGroupVclTest.OnExec(Sender: TObject);
begin
  Inc(FExecuted);
end;

procedure TButtonGroupVclTest.DrawLime(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TTyButtonDrawState);
begin
  FCalls := FCalls + 'D' + IntToStr(Index) + ';';
  ACanvas.Brush.Color := clLime;
  ACanvas.FillRect(ARect);
end;

procedure TButtonGroupVclTest.DrawDefault(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TTyButtonDrawState);
begin
  (Sender as TTyCustomButtonGroup).DrawDefaultButton(ACanvas, Index, ARect, AState);
end;

procedure TButtonGroupVclTest.DrawNothing(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TTyButtonDrawState);
begin
end;

procedure TButtonGroupVclTest.BeforeRed(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TTyButtonDrawState);
begin
  FCalls := FCalls + 'B' + IntToStr(Index) + ';';
  ACanvas.Brush.Color := clRed;
  ACanvas.FillRect(ARect);
end;

procedure TButtonGroupVclTest.AfterLog(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TTyButtonDrawState);
begin
  FCalls := FCalls + 'A' + IntToStr(Index) + ';';
end;

{ ---- layout ---- }

procedure TButtonGroupVclTest.TestLayoutWrapsRows;
var
  L: TTyRectArray;
begin
  // 100 px with 30 px buttons: three to a row, the fourth starts the second row.
  L := TyButtonGroupLayout(5, 100, 60, 30, 20, False);
  AssertEquals('five cells', 5, Length(L));
  AssertTrue('the third ends the first row', L[2] = Rect(60, 0, 90, 20));
  AssertTrue('the fourth starts the second row', L[3] = Rect(0, 20, 30, 40));
  AssertTrue('the fifth beside it', L[4] = Rect(30, 20, 60, 40));
  // narrower than a button: still one per row
  L := TyButtonGroupLayout(2, 10, 60, 30, 20, False);
  AssertTrue('one per row at the least', L[1] = Rect(0, 20, 30, 40));
end;

procedure TButtonGroupVclTest.TestLayoutRowsShareTheHeight;
var
  L: TTyRectArray;
begin
  // No ButtonHeight: two rows share 61 px, the last taking the remainder.
  L := TyButtonGroupLayout(4, 90, 61, 30, 0, False);
  AssertTrue('the first row', L[0] = Rect(0, 0, 30, 30));
  AssertTrue('the second row ends at the bottom', L[3] = Rect(0, 30, 30, 61));
end;

procedure TButtonGroupVclTest.TestLayoutFullSizeIsOneColumn;
var
  L: TTyRectArray;
begin
  L := TyButtonGroupLayout(3, 50, 91, 0, 0, True);
  AssertTrue('full width, a third of the height', L[0] = Rect(0, 0, 50, 30));
  AssertTrue('the last takes the remainder', L[2] = Rect(0, 60, 50, 91));
  L := TyButtonGroupLayout(3, 50, 40, 70, 24, True);
  AssertTrue('a set height runs past the control, ButtonWidth ignored', L[2] = Rect(0, 48, 50, 72));
end;

procedure TButtonGroupVclTest.TestLayoutDefaultIsTheSegmentRow;
var
  L: TTyRectArray;
  i: Integer;
begin
  L := TyButtonGroupLayout(4, 301, 30, 0, 0, False);
  for i := 0 to 3 do
    AssertTrue('cell ' + IntToStr(i), L[i] = TySegmentRect(i, 301, 30, 4));
end;

{ ---- the model ---- }

procedure TButtonGroupVclTest.TestItemsIsTheCaptionsOfButtons;
var
  G: TVclGroup;
  o: TObject;
begin
  G := NewGroup(240, 30, ['Day', 'Week']);
  AssertEquals('a line is a button', 2, G.Buttons.Count);
  AssertEquals('Day', G.Buttons[0].Caption);
  G.Buttons[1].Caption := 'Fortnight';
  AssertEquals('Items reads the buttons', 'Fortnight', G.Items[1]);
  o := TObject.Create;
  try
    G.Items.Objects[0] := o;
    AssertTrue('Objects[] is the button''s Data', G.Buttons[0].Data = Pointer(o));
    AssertTrue('and reads it back', G.Items.Objects[0] = o);
  finally
    o.Free;
  end;
  G.Items.Text := 'a'#10'b'#10'c';
  AssertEquals('replacing the text replaces the buttons', 3, G.Buttons.Count);
  AssertEquals('c', G.Buttons[2].Caption);
end;

procedure TButtonGroupVclTest.TestItemsMoveCarriesTheButton;
var
  G: TVclGroup;
begin
  G := NewGroup(240, 30, ['a', 'b', 'c']);
  G.Buttons[0].Hint := 'first';
  G.ItemIndex := 0;
  G.Items.Move(0, 2);
  AssertEquals('the caption moved', 'a', G.Items[2]);
  AssertEquals('and the rest of the button with it', 'first', G.Buttons[2].Hint);
  AssertEquals('the selection too', 2, G.ItemIndex);
  G.Items.Exchange(0, 2);
  AssertEquals('Exchange moves buttons', 'first', G.Buttons[0].Hint);
  AssertEquals('selection follows', 0, G.ItemIndex);
  // Two buttons with one caption: the selection stays on ITS button when the other goes.
  G.Items.Text := 'x'#10'x'#10'y';
  G.ItemIndex := 1;
  G.Items.Delete(0);
  AssertEquals('the selected x is now the first', 0, G.ItemIndex);
end;

function StreamText(AComp: TComponent): string;
var
  bin: TMemoryStream;
  txt: TStringStream;
begin
  bin := TMemoryStream.Create;
  txt := TStringStream.Create('');
  try
    bin.WriteComponent(AComp);
    bin.Position := 0;
    ObjectBinaryToText(bin, txt);
    Result := txt.DataString;
  finally
    txt.Free;
    bin.Free;
  end;
end;

procedure ReadText(const AText: string; AComp: TComponent);
var
  bin: TMemoryStream;
  txt: TStringStream;
begin
  bin := TMemoryStream.Create;
  txt := TStringStream.Create(AText);
  try
    ObjectTextToBinary(txt, bin);
    bin.Position := 0;
    bin.ReadComponent(AComp);
  finally
    txt.Free;
    bin.Free;
  end;
end;

procedure TButtonGroupVclTest.TestCaptionsOnlyStillWriteItems;
var
  G, back: TVclGroup;
  s: string;
begin
  G := NewGroup(240, 30, ['Day', 'Week']);
  s := StreamText(G);
  AssertTrue('captions only: Items.Strings, as before', Pos('Items.Strings', s) > 0);
  AssertTrue('and no Buttons', Pos('Buttons', s) = 0);
  G.Buttons[1].Hint := 'seven days';
  s := StreamText(G);
  AssertTrue('a hint: the Buttons are written', Pos('Buttons = <', s) > 0);
  AssertTrue('and the captions not twice', Pos('Items.Strings', s) = 0);
  G.Buttons[1].Hint := '';
  G.Buttons[0].Enabled := False;
  AssertTrue('a disabled button too', Pos('Buttons = <', StreamText(G)) > 0);
  G.Buttons[0].Enabled := True;
  G.Buttons[1].Hint := 'seven days';
  G.Buttons[1].ImageIndex := 3;
  s := StreamText(G);
  back := NewGroup(240, 30, []);
  ReadText(s, back);
  AssertEquals('read back', 2, back.Buttons.Count);
  AssertEquals('Week', back.Buttons[1].Caption);
  AssertEquals('seven days', back.Buttons[1].Hint);
  AssertEquals('an index with no list to name it streams as the index', 3,
    back.Buttons[1].ImageIndex);
end;

procedure TButtonGroupVclTest.TestOldFormFileLoads;
var
  G: TVclGroup;
begin
  G := NewGroup(240, 30, []);
  ReadText('object G: TVclGroup' + LineEnding +
    '  Items.Strings = (' + LineEnding + '    ''Day''' + LineEnding + '    ''Week''' + LineEnding +
    '    ''Month''' + LineEnding + '  )' + LineEnding +
    '  ItemIndex = 2' + LineEnding + 'end' + LineEnding, G);
  AssertEquals('three buttons from Items.Strings', 3, G.Buttons.Count);
  AssertEquals('Month', G.Buttons[2].Caption);
  AssertEquals('ItemIndex', 2, G.ItemIndex);
  AssertTrue('the defaults stay', G.ButtonOptions = [gboGroupStyle, gboShowCaptions]);
end;

{ ---- clicks ---- }

procedure TButtonGroupVclTest.TestClickIsDownAndUpOnOneButton;
var
  G: TVclGroup;
begin
  G := NewGroup(240, 30, ['a', 'b', 'c']);
  G.Down(40, 15);
  AssertEquals('the press selects, as it always did', 0, G.ItemIndex);
  AssertEquals('but a click is not finished', '', FClicked);
  G.Up(40, 15);
  AssertEquals('down and up on one button: clicked', '0;', FClicked);
  G.Down(40, 15);
  G.Up(120, 15);
  AssertEquals('released on another: no click', '0;', FClicked);
end;

procedure TButtonGroupVclTest.TestSpaceClicksTheCurrentChoice;
var
  G: TVclGroup;
  A: TAction;
begin
  G := NewGroup(240, 30, ['a', 'b']);
  G.Key(VK_SPACE);
  AssertEquals('no choice yet', '', FClicked);
  G.ItemIndex := 1;
  G.Key(VK_SPACE);
  AssertEquals('clicks the selected button once', '1;', FClicked);
  AssertEquals('selection stays put', 1, G.ItemIndex);
  G.OnButtonClicked := nil;
  A := TAction.Create(FForm);
  A.OnExecute := @OnExec;
  G.Buttons[1].Action := A;
  G.Key(VK_SPACE);
  AssertEquals('an action works even without the event', 1, FExecuted);
end;

procedure TButtonGroupVclTest.TestCommandButtonsKeepNoSelection;
var
  G: TVclGroup;
begin
  G := NewGroup(240, 30, ['a', 'b', 'c']);
  G.ItemIndex := 1;
  G.ButtonOptions := [gboShowCaptions];
  AssertEquals('leaving group style drops the selection', -1, G.ItemIndex);
  G.ItemIndex := 2;
  AssertEquals('command buttons hold none', -1, G.ItemIndex);
  G.Down(120, 15);
  G.Up(120, 15);
  AssertEquals('a click is still a click', '1;', FClicked);
  AssertFalse('and selects nothing', G.IsSelected(1));
  G.Key(VK_RETURN);
  AssertEquals('Enter clicks the keyboard''s button', '1;1;', FClicked);
end;

procedure TButtonGroupVclTest.TestDisabledButtonIsPassedOver;
var
  G: TVclGroup;
begin
  G := NewGroup(240, 30, ['a', 'b', 'c']);
  G.Buttons[1].Enabled := False;
  G.Down(120, 15);
  G.Up(120, 15);
  AssertEquals('not selected', -1, G.ItemIndex);
  AssertEquals('not clicked', '', FClicked);
  G.ItemIndex := 0;
  G.Key(VK_RIGHT);
  AssertEquals('the keyboard steps over it', 2, G.ItemIndex);
end;

procedure TButtonGroupVclTest.TestActionRunsInsteadOfTheEvent;
var
  G: TVclGroup;
  A: TAction;
begin
  A := TAction.Create(FForm);
  A.Caption := 'Run';
  A.Hint := 'Runs it';
  A.OnExecute := @OnExec;
  G := NewGroup(240, 30, ['a', 'b']);
  G.Buttons[0].Action := A;
  AssertEquals('the caption comes from the action', 'Run', G.Buttons[0].Caption);
  AssertEquals('the hint too', 'Runs it', G.Buttons[0].Hint);
  G.Down(40, 15);
  G.Up(40, 15);
  AssertEquals('the action ran', 1, FExecuted);
  AssertEquals('instead of OnButtonClicked', '', FClicked);
  A.Enabled := False;
  AssertFalse('Enabled follows the action', G.Buttons[0].Enabled);
  A.Free;
  AssertTrue('a freed action lets go', G.Buttons[0].Action = nil);
  AssertTrue('and drops its link', G.Buttons[0].ActionLink = nil);
end;

{ ---- dragging ---- }

procedure TButtonGroupVclTest.TestDragReordersAndSelectionFollows;
var
  G: TVclGroup;
begin
  G := NewGroup(240, 30, ['a', 'b', 'c']);
  G.ButtonOptions := G.ButtonOptions + [gboAllowReorder];
  G.Down(40, 15);             // picks 'a' up (and selects it, as a press does)
  G.MoveTo(100, 15);
  G.MoveTo(220, 15);          // the right half of 'c': after it
  AssertEquals('it is being dragged', 0, G.DragIndex);
  G.Up(220, 15);
  AssertEquals('b', G.Items[0]);
  AssertEquals('c', G.Items[1]);
  AssertEquals('a', G.Items[2]);
  AssertEquals('told once', '0>2;', FReorder);
  AssertEquals('the selection went with it', 2, G.ItemIndex);
  AssertEquals('a drag is no click', '', FClicked);
  // and back to the front: the left half of the first
  G.Down(200, 15);
  G.MoveTo(10, 15);
  G.Up(10, 15);
  AssertEquals('a', G.Items[0]);
  AssertEquals('0>2;2>0;', FReorder);
end;

procedure TButtonGroupVclTest.TestNoDragWithoutTheOption;
var
  G: TVclGroup;
begin
  G := NewGroup(240, 30, ['a', 'b', 'c']);
  G.Down(40, 15);
  G.MoveTo(220, 15);
  G.Up(220, 15);
  AssertEquals('order kept', 'a', G.Items[0]);
  AssertEquals('nothing told', '', FReorder);
end;

procedure TButtonGroupVclTest.TestEscapeCancelsADrag;
var
  G: TVclGroup;
begin
  G := NewGroup(240, 30, ['a', 'b', 'c']);
  G.ButtonOptions := G.ButtonOptions + [gboAllowReorder];
  G.Down(40, 15);
  G.MoveTo(220, 15);
  G.Key(VK_ESCAPE);
  AssertEquals('no drag after Escape', -1, G.DragIndex);
  G.Up(220, 15);
  AssertEquals('order kept', 'a', G.Items[0]);
  AssertEquals('nothing told', '', FReorder);
end;

{ ---- rows ---- }

procedure TButtonGroupVclTest.TestRowsHitTestByBothAxes;
var
  G: TVclGroup;
  r: TRect;
begin
  G := NewGroup(150, 60, ['0', '1', '2', '3', '4', '5']);
  G.ButtonWidth := 50;
  G.Down(75, 45);
  AssertEquals('the middle of the second row', 4, G.ItemIndex);
  r := G.GetButtonRect(4);
  AssertTrue('its rectangle', r = Rect(50, 30, 100, 60));
  AssertEquals('IndexOfButtonAt agrees', 3, G.IndexOfButtonAt(10, 59));
end;

procedure TButtonGroupVclTest.TestUpAndDownStepARow;
var
  G: TVclGroup;
begin
  G := NewGroup(150, 60, ['0', '1', '2', '3', '4', '5']);
  G.ButtonWidth := 50;
  G.ItemIndex := 1;
  G.Key(VK_DOWN);
  AssertEquals('down a row', 4, G.ItemIndex);
  G.Key(VK_DOWN);
  AssertEquals('no row below: stays', 4, G.ItemIndex);
  G.Key(VK_UP);
  AssertEquals('up a row', 1, G.ItemIndex);
  G.Key(VK_RIGHT);
  AssertEquals('right is the next button', 2, G.ItemIndex);
end;

procedure TButtonGroupVclTest.TestHintIsTheButtons;
var
  G: TVclGroup;
  info: THintInfo;
begin
  G := NewGroup(240, 30, ['a', 'b', 'c']);
  G.Hint := 'the group';
  G.Buttons[1].Hint := 'bee';
  info := Default(THintInfo);
  info.HintControl := G;
  info.HintStr := G.Hint;
  info.CursorPos := Point(120, 15);
  G.Perform(CM_HINTSHOW, 0, LPARAM(@info));
  AssertEquals('the button''s own hint', 'bee', info.HintStr);
  AssertTrue('for the button''s rectangle', info.CursorRect = Rect(80, 0, 160, 30));
  info.HintStr := G.Hint;
  info.CursorPos := Point(20, 15);
  info.CursorRect := G.ClientRect;   // what LCL starts with: the control
  G.Perform(CM_HINTSHOW, 0, LPARAM(@info));
  AssertEquals('a button with no hint leaves the group''s', 'the group', info.HintStr);
  { #538: the group's hint is one answer for every button without its own, so it does not
    reopen per button: its rectangle reaches the nearest button that has one. }
  AssertTrue('the group''s, left of bee', info.CursorRect = Rect(0, 0, 80, 30));
  info.CursorPos := Point(200, 15);
  info.CursorRect := G.ClientRect;
  G.Perform(CM_HINTSHOW, 0, LPARAM(@info));
  AssertTrue('the group''s, right of bee', info.CursorRect = Rect(160, 0, 240, 30));
  G.Buttons[1].Hint := '';
  info.CursorRect := G.ClientRect;
  G.Perform(CM_HINTSHOW, 0, LPARAM(@info));
  AssertTrue('no button with its own: the whole bar', info.CursorRect = Rect(0, 0, 240, 30));
  info.CursorPos := Point(20, 15);
  G.ButtonOptions := G.ButtonOptions - [gboShowCaptions];
  info.HintStr := G.Hint;
  info.CursorRect := G.ClientRect;
  G.Perform(CM_HINTSHOW, 0, LPARAM(@info));
  AssertEquals('without captions the caption is the hint', 'a', info.HintStr);
  AssertTrue('for the button''s rectangle', info.CursorRect = Rect(0, 0, 80, 30));
end;

procedure TButtonGroupVclTest.TestHotButtonEvent;
var
  G: TVclGroup;
begin
  G := NewGroup(240, 30, ['a', 'b', 'c']);
  G.OnHotButton := @OnHot;
  G.MoveTo(120, 15, False);
  G.MoveTo(125, 15, False);
  G.MoveTo(200, 15, False);
  AssertEquals('told on each change', '1;2;', FHot);
end;

procedure TButtonGroupVclTest.TestOverflowingRowsScroll;
var
  G: TVclGroup;
begin
  G := NewGroup(120, 100, ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9']);
  G.ButtonOptions := G.ButtonOptions + [gboFullSize];
  AssertFalse('rows sharing the height never overflow', G.BarVisible);
  G.ButtonHeight := 24;
  AssertEquals('ten rows of 24 in 100', 140, G.MaxScroll);
  AssertTrue('a scroll bar shows', G.BarVisible);
  AssertTrue('the wheel scrolls', G.Wheel(-120));
  AssertEquals('a row', 24, G.ScrollOffset);
  G.ItemIndex := 9;
  AssertEquals('selecting the last brings it into view', 140, G.ScrollOffset);
  AssertEquals('hit test follows the scroll', 9, G.IndexOfButtonAt(10, 90));
end;

{ ---- images ---- }

function SolidList(AColor: TColor): TImageList;
var
  b: TBitmap;
begin
  Result := TImageList.Create(nil);
  Result.Width := 16;
  Result.Height := 16;
  b := TBitmap.Create;
  try
    b.SetSize(16, 16);
    b.Canvas.Brush.Color := AColor;
    b.Canvas.FillRect(Rect(0, 0, 16, 16));
    Result.Add(b, nil);
  finally
    b.Free;
  end;
end;

procedure TButtonGroupVclTest.TestImageWidensTheCell;
var
  G: TVclGroup;
  IL: TImageList;
  w0, w1, h: Integer;
begin
  IL := SolidList(clRed);
  try
    G := NewGroup(240, 30, ['a', 'b']);
    G.Images := IL;
    G.Preferred(w0, h);
    G.Buttons[0].ImageIndex := 0;
    G.Preferred(w1, h);
    // every cell is as wide as the widest: two cells, each 16 + 6 wider
    AssertEquals('the icon and its gap, in every cell', w0 + 2 * (16 + 6), w1);
    G.Images := nil;
  finally
    IL.Free;
  end;
end;

procedure TButtonGroupVclTest.TestImageIsDrawn;
var
  G: TVclGroup;
  IL: TImageList;
  Bmp: TBitmap;
begin
  IL := SolidList(clRed);
  Bmp := TBitmap.Create;
  try
    G := NewGroup(160, 30, ['a', 'b']);
    G.Images := IL;
    G.ButtonOptions := [gboGroupStyle];   // images only
    G.Buttons[1].ImageIndex := 0;
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(160, 30);
    G.Render(Bmp.Canvas, Rect(0, 0, 160, 30));
    AssertEquals('the icon in the middle of the second button', clRed, Bmp.Canvas.Pixels[120, 15]);
    AssertEquals('none on the first', clWhite, Bmp.Canvas.Pixels[40, 15]);
    G.Images := nil;
  finally
    Bmp.Free;
    IL.Free;
  end;
end;

{ ---- owner draw ---- }

procedure TButtonGroupVclTest.TestOnDrawButtonReplaces;
var
  G: TVclGroup;
  Bmp: TBitmap;
begin
  Bmp := TBitmap.Create;
  try
    G := NewGroup(240, 30, ['a', 'b', 'c']);
    G.ItemIndex := 1;
    G.OnDrawButton := @DrawLime;
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(240, 30);
    G.Render(Bmp.Canvas, Rect(0, 0, 240, 30));
    AssertEquals('every button, once', 'D0;D1;D2;', FCalls);
    AssertEquals('the handler''s paint, not the selected fill', clLime, Bmp.Canvas.Pixels[120, 2]);
    AssertEquals('on every button', clLime, Bmp.Canvas.Pixels[230, 28]);
  finally
    Bmp.Free;
  end;
end;

procedure TButtonGroupVclTest.TestBeforeDrawIsUnderTheCaption;
var
  G: TVclGroup;
  Bmp: TBitmap;
  x, y, red, other: Integer;
begin
  Bmp := TBitmap.Create;
  try
    G := NewGroup(240, 30, ['WWW', 'b', 'c']);
    G.OnBeforeDrawButton := @BeforeRed;
    G.OnAfterDrawButton := @AfterLog;
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(240, 30);
    G.Render(Bmp.Canvas, Rect(0, 0, 240, 30));
    AssertEquals('every before, then every after', 'B0;B1;B2;A0;A1;A2;', FCalls);
    red := 0;
    other := 0;
    for y := 0 to 29 do
      for x := 0 to 79 do
        if Bmp.Canvas.Pixels[x, y] = clRed then Inc(red) else Inc(other);
    AssertTrue('the handler''s fill shows', red > 1000);
    AssertTrue('and the caption is painted over it', other > 10);
  finally
    Bmp.Free;
  end;
end;

{ What the themes dim a disabled one with. Under a handler the captions are painted in a layer of
  their own, over what the handler drew. }
procedure TButtonGroupVclTest.TestTheOpacityOfItsStyleDimsIt;
var
  G: TVclGroup;
  Bmp: TBitmap;
  under: Boolean;

  { The red of the darkest pixel in the first button: its caption is black on white, or on the
    handler's red. }
  function Darkest: Integer;
  var
    x, y: Integer;
  begin
    G.Render(Bmp.Canvas, Rect(0, 0, 240, 30));
    Result := 255;
    for y := 2 to 27 do
      for x := 2 to 77 do
        Result := Min(Result, Red(Bmp.Canvas.Pixels[x, y]));
  end;

begin
  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(240, 30);
    for under := False to True do
    begin
      G := NewGroup(240, 30, ['WWW', 'b', 'c']);
      if under then G.OnBeforeDrawButton := @BeforeRed;
      AssertTrue('black', Darkest < 60);
      G.StyleOverride := 'opacity: 0.25;';
      AssertTrue('dimmed, under a handler ' + BoolToStr(under, True) + ': ' + IntToStr(Darkest),
        Darkest > 150);
    end;
  finally
    Bmp.Free;
  end;
end;

{ ---- #763 ---- }

const
  { Buttons with a line round them, dimmed with an opacity as the default theme does it, on a form
    in a colour of its own. }
  c763Css = 'TyButtonGroup { background: #FFFFFF; color: #000000; border-color: #2040A0; ' +
    'border-width: 1px; border-radius: 5px; padding: 0px 0px; font-size: 12px; } ' +
    'TyButtonGroup:selected { background: #0000FF; color: #FFFFFF; } ' +
    'TyButtonGroup:disabled { opacity: 0.5; } ' +
    ':root { --buttongroup-gap: 0px; }';
  c763Ground = TColor($C0F0E0);   // #E0F0C0

type
  { How the buttons are painted: by the group; by a handler that calls DrawDefaultButton; in two
    layers, with OnBeforeDrawButton between them. }
  TGroupPath = (gpOwn, gpHandler, gpLayers);

{ In the buttons' coordinates, without the columns two of them share: the pixels in which A and B
  are further than ATol apart. }
function Differing763(A, B: TBitmap; AButton, ATol: Integer): Integer;
var
  x, y: Integer;
  p, q: TColor;
begin
  Result := 0;
  for y := 0 to 29 do
    for x := AButton * 80 + 2 to AButton * 80 + 77 do
    begin
      p := A.Canvas.Pixels[x, y];
      q := B.Canvas.Pixels[x, y];
      if (Abs(Red(p) - Red(q)) > ATol) or (Abs(Green(p) - Green(q)) > ATol)
        or (Abs(Blue(p) - Blue(q)) > ATol) then Inc(Result);
    end;
end;

{ The pixels of AOff that are not half way from the one of AOn to the form's colour. }
function NotHalfway763(AOn, AOff: TBitmap; AFrom, ATo: Integer): Integer;
var
  x, y: Integer;
  p, q: TColor;

  function Wrong(AEnabled, AForm, AIs: Integer): Boolean;
  begin
    Result := Abs((AEnabled + AForm) div 2 - AIs) > 3;   // two times rounded to a byte
  end;

begin
  Result := 0;
  for y := 0 to 29 do
    for x := AFrom to ATo do
    begin
      p := AOn.Canvas.Pixels[x, y];
      q := AOff.Canvas.Pixels[x, y];
      if Wrong(Red(p), Red(c763Ground), Red(q)) or Wrong(Green(p), Green(c763Ground), Green(q))
        or Wrong(Blue(p), Blue(c763Ground), Blue(q)) then Inc(Result);
    end;
end;

function TButtonGroupVclTest.Group763(APath: Integer): TVclGroup;
begin
  FCtl.LoadThemeCss(c763Css);
  FForm.Color := c763Ground;
  Result := NewGroup(240, 30, ['one', 'WWW', 'three']);
  case TGroupPath(APath) of
    gpHandler: Result.OnDrawButton := @DrawDefault;
    gpLayers: Result.OnBeforeDrawButton := @DrawNothing;
  end;
end;

function TButtonGroupVclTest.Shot763(AGroup: TVclGroup): TBitmap;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf24bit;
  Result.SetSize(240, 30);
  Result.Canvas.Brush.Color := clFuchsia;
  Result.Canvas.FillRect(0, 0, 240, 30);
  AGroup.Render(Result.Canvas, Rect(0, 0, 240, 30));
end;

procedure TButtonGroupVclTest.TestOneDisabledButtonLooksAsInADisabledGroup;
var
  G: TVclGroup;
  on_, one, all_, back: TBitmap;
  path: TGroupPath;
  sel: Integer;
  s: string;
begin
  for path := Low(TGroupPath) to High(TGroupPath) do
    for sel := 0 to 1 do   { another button selected; the disabled one }
    begin
      s := Format('path %d, button %d selected: ', [Ord(path), sel]);
      G := Group763(Ord(path));
      G.ItemIndex := sel;
      one := nil;
      all_ := nil;
      back := nil;
      on_ := Shot763(G);
      try
        G.Buttons[1].Enabled := False;
        one := Shot763(G);
        G.Enabled := False;
        all_ := Shot763(G);
        AssertTrue(s + 'told from an enabled one', Differing763(on_, one, 1, 30) > 1000);
        AssertEquals(s + 'the button before it stays', 0, Differing763(on_, one, 0, 0));
        AssertEquals(s + 'the one after it too', 0, Differing763(on_, one, 2, 0));
        AssertEquals(s + 'as in a disabled group', 0, Differing763(all_, one, 1, 2));
        G.Enabled := True;
        G.Buttons[1].Enabled := True;
        back := Shot763(G);
        AssertEquals(s + 'enabled again', 0, Differing763(on_, back, 1, 0));
      finally
        on_.Free;
        one.Free;
        all_.Free;
        back.Free;
      end;
    end;
end;

{ In two layers the caption is faded over a body that is faded itself, as before. }
procedure TButtonGroupVclTest.TestADisabledGroupIsDimmedOnce;
var
  G: TVclGroup;
  on_, off, one: TBitmap;
  path: TGroupPath;
  s: string;
begin
  for path := gpOwn to gpHandler do
  begin
    s := Format('path %d: ', [Ord(path)]);
    G := Group763(Ord(path));
    off := nil;
    one := nil;
    on_ := Shot763(G);
    try
      G.Enabled := False;
      off := Shot763(G);
      AssertEquals(s + 'pixels not half way to the form', 0, NotHalfway763(on_, off, 0, 239));
      G.Buttons[1].Enabled := False;
      one := Shot763(G);
      AssertEquals(s + 'a disabled button in it', 0, NotHalfway763(on_, one, 0, 239));
    finally
      on_.Free;
      off.Free;
      one.Free;
    end;
  end;
end;

{ A group that is itself drawn at an opacity: what is disabled ends up at the opacity of its own
  rule, not at the product of the two. }
procedure TButtonGroupVclTest.TestADisabledButtonOfAFadedGroupIsDimmedOnce;
var
  G: TVclGroup;
  full, one: TBitmap;
begin
  G := Group763(Ord(gpOwn));
  one := nil;
  full := Shot763(G);
  try
    FCtl.LoadThemeCss(c763Css + ' TyButtonGroup { opacity: 0.8; } TyButtonGroup:disabled { opacity: 0.5; }');
    G.Buttons[1].Enabled := False;
    one := Shot763(G);
    AssertTrue('setup: the group is dimmed', Differing763(full, one, 0, 10) > 100);
    AssertEquals('pixels not half way to the form', 0, NotHalfway763(full, one, 82, 157));
  finally
    full.Free;
    one.Free;
  end;
end;

{ A red picture in one of our own lists, and in one of LCL's, which draws a disabled picture grey
  and as strong as the enabled one: that is what is dimmed then. }
procedure TButtonGroupVclTest.TestTheIconOfADisabledButtonIsDimmedOnce;
var
  G: TVclGroup;
  il: TImageList;
  coll: TTyImageCollection;
  own: TTyVirtualImageList;
  pic: TBGRABitmap;
  on_, one, off: TBitmap;
  path: TGroupPath;
  lcl: Boolean;
  s: string;

  procedure CheckGrey(const AWhat: string; AColor: TColor);
  var
    r, gr, b: Integer;
  begin
    r := 2 * Red(AColor) - Red(c763Ground);
    gr := 2 * Green(AColor) - Green(c763Ground);
    b := 2 * Blue(AColor) - Blue(c763Ground);
    AssertTrue(Format('%s: grey, dimmed once: %d,%d,%d', [AWhat, r, gr, b]),
      (Abs(r - gr) <= 6) and (Abs(gr - b) <= 6) and (r < 160));
  end;

begin
  il := SolidList(clRed);
  coll := TTyImageCollection.Create(nil);
  own := TTyVirtualImageList.Create(nil);
  pic := TBGRABitmap.Create(32, 32, BGRA(255, 0, 0));
  try
    coll.AddBitmap('it', pic);
    own.Collection := coll;
    own.Names.Add('it');
    for lcl := False to True do
      for path := gpOwn to gpHandler do
      begin
        s := Format('LCL %s, path %d, ', [BoolToStr(lcl, True), Ord(path)]);
        G := Group763(Ord(path));
        if lcl then G.Images := il else G.Images := own;
        G.ButtonOptions := [gboGroupStyle];   // images only
        G.Buttons[1].ImageIndex := 0;
        one := nil;
        off := nil;
        on_ := Shot763(G);
        try
          AssertEquals(s + 'setup: the icon', clRed, on_.Canvas.Pixels[120, 15]);
          G.Buttons[1].Enabled := False;
          one := Shot763(G);
          G.Enabled := False;
          off := Shot763(G);
          if lcl then
          begin
            CheckGrey(s + 'one button', one.Canvas.Pixels[120, 15]);
            CheckGrey(s + 'the group', off.Canvas.Pixels[120, 15]);
          end
          else
          begin
            AssertEquals(s + 'one button', 0, NotHalfway763(on_, one, 82, 157));
            AssertEquals(s + 'the group', 0, NotHalfway763(on_, off, 0, 239));
          end;
        finally
          on_.Free;
          one.Free;
          off.Free;
        end;
        G.Images := nil;
      end;
  finally
    pic.Free;
    own.Free;
    coll.Free;
    il.Free;
  end;
end;

{ A StyleOverride that sets the opacity sets it for a disabled button too, so that the icon is what
  tells it from the others. }
procedure TButtonGroupVclTest.TestTheIconIsDimmedWhereTheOpacitySaysNothing;
var
  G: TVclGroup;
  coll: TTyImageCollection;
  own: TTyVirtualImageList;
  pic: TBGRABitmap;
  on_, one: TBitmap;
begin
  coll := TTyImageCollection.Create(nil);
  own := TTyVirtualImageList.Create(nil);
  pic := TBGRABitmap.Create(32, 32, BGRA(255, 0, 0));
  one := nil;
  on_ := nil;
  try
    coll.AddBitmap('it', pic);
    own.Collection := coll;
    own.Names.Add('it');
    G := Group763(Ord(gpOwn));
    G.Images := own;
    G.ButtonOptions := [gboGroupStyle];   // images only
    G.Buttons[1].ImageIndex := 0;
    G.StyleOverride := 'opacity: 0.8;';
    on_ := Shot763(G);
    G.Buttons[1].Enabled := False;
    one := Shot763(G);
    AssertTrue('the icon', Green(one.Canvas.Pixels[120, 15]) > Green(on_.Canvas.Pixels[120, 15]) + 60);
    G.Images := nil;
  finally
    on_.Free;
    one.Free;
    pic.Free;
    own.Free;
    coll.Free;
  end;
end;

procedure TButtonGroupVclTest.TestDrawDefaultButtonTakesTheStateItIsGiven;
var
  G: TVclGroup;
  a, b: TBitmap;

  function Drawn(AState: TTyButtonDrawState): TBitmap;
  begin
    Result := TBitmap.Create;
    Result.PixelFormat := pf24bit;
    Result.SetSize(80, 30);
    Result.Canvas.Brush.Color := c763Ground;
    Result.Canvas.FillRect(0, 0, 80, 30);
    G.DrawDefaultButton(Result.Canvas, 1, Rect(0, 0, 80, 30), AState);
  end;

begin
  G := Group763(Ord(gpOwn));
  b := nil;
  a := Drawn([]);
  try
    b := Drawn([bdsDisabled]);
    AssertEquals('disabled, in an enabled group', 0, NotHalfway763(a, b, 0, 79));
    FreeAndNil(b);
    G.Enabled := False;
    b := Drawn([]);
    AssertEquals('at rest, in a disabled group', 0, Differing763(a, b, 0, 0));
  finally
    a.Free;
    b.Free;
  end;
end;

{ #196: a button's left line lies on the right one of the button before it. }
procedure TButtonGroupVclTest.TestTheLineADisabledButtonSharesIsDimmedToo;
var
  G: TVclGroup;
  one: TBitmap;
  r: Integer;
begin
  G := Group763(Ord(gpOwn));
  FCtl.LoadThemeCss(c763Css + ' TyButtonGroup:disabled { border-color: #FF0000; }');
  G.Buttons[1].Enabled := False;
  one := Shot763(G);
  try
    r := Red(one.Canvas.Pixels[79, 15]);     // between the #20 of the one and the #FF of the other
    AssertTrue('half its red: ' + IntToStr(r), (r > 120) and (r < 165));
  finally
    one.Free;
  end;
end;

{ Red when DrawDefaultButton does not paint the theme's button. The expectation is cCss itself:
  white buttons with black captions, the selected one blue with a white caption. }
procedure TButtonGroupVclTest.TestDrawDefaultButtonPaintsTheDefault;
var
  G: TVclGroup;
  B: TBitmap;
  x, y, lime, ink0, ink1: Integer;
  c: TColor;
begin
  B := TBitmap.Create;
  try
    G := NewGroup(240, 30, ['one', 'two', 'three']);
    G.ItemIndex := 1;
    G.OnDrawButton := @DrawDefault;
    B.PixelFormat := pf32bit;
    B.SetSize(240, 30);
    B.Canvas.Brush.Color := clLime;
    B.Canvas.FillRect(Rect(0, 0, 240, 30));
    G.Render(B.Canvas, Rect(0, 0, 240, 30));
    lime := 0;
    ink0 := 0;
    ink1 := 0;
    for y := 0 to 29 do
      for x := 0 to 239 do
      begin
        c := B.Canvas.Pixels[x, y];
        if c = clLime then Inc(lime);
        if (x < 80) and (c <> clWhite) then Inc(ink0);
        if (x >= 80) and (x < 160) and (c <> clBlue) then Inc(ink1);
      end;
    AssertEquals('every button painted', 0, lime);
    AssertEquals('a resting button is white', clWhite, B.Canvas.Pixels[2, 2]);
    AssertEquals('the last one too', clWhite, B.Canvas.Pixels[237, 27]);
    AssertEquals('the selected one is blue', clBlue, B.Canvas.Pixels[82, 2]);
    AssertEquals('to its corner', clBlue, B.Canvas.Pixels[157, 27]);
    AssertTrue('a caption on the resting one', ink0 > 10);
    AssertTrue('a caption on the selected one', ink1 > 10);
  finally
    B.Free;
  end;
end;

{ #538. Red when a selection bar with no action and no OnButtonClicked takes Space: it is
  left for the form, as it was before buttons could be commands. }
procedure TButtonGroupVclTest.TestPlainBarLeavesSpaceAlone;
var
  G: TVclGroup;
begin
  G := NewGroup(240, 30, ['a', 'b']);
  G.OnButtonClicked := nil;
  G.ItemIndex := 1;
  AssertEquals('Space is not taken', VK_SPACE, G.KeyLeft(VK_SPACE));
  AssertEquals('the selection stays', 1, G.ItemIndex);
  G.OnButtonClicked := @OnClicked;
  AssertEquals('with a click handler Space clicks', 0, G.KeyLeft(VK_SPACE));
  AssertEquals('1;', FClicked);
end;

const
  cBorderCss = 'TyButtonGroup { background: #FFFFFF; color: #000000; border-width: 1px; ' +
    'border-color: #808080; border-radius: 0px; padding: 0px 0px; font-size: 12px; } ' +
    'TyButtonGroup:hover { border-color: #FF0000; } ' +
    'TyButtonGroup:selected { background: #0000FF; color: #FFFFFF; } ' +
    'TyButtonGroup:active { background: #00FF00; } ' +
    ':root { --buttongroup-gap: 0px; }';

{ #538 (a #196 regression). Red when the keyboard's button of a focused MultiSelect bar, drawn
  hovered, is laid under the next one, whose border then covers its right edge. }
procedure TButtonGroupVclTest.TestKeyboardButtonIsDrawnOnTop;
var
  G: TVclGroup;
  B: TBitmap;
begin
  FCtl.LoadThemeCss(cBorderCss);
  B := TBitmap.Create;
  try
    G := NewGroup(240, 30, ['a', 'b', 'c']);
    G.MultiSelect := True;
    G.ForceFocus := True;
    G.Key(VK_RIGHT);
    G.Key(VK_RIGHT);
    AssertTrue('the keyboard is on the second', bdsFocused in G.DrawState(1));
    B.PixelFormat := pf32bit;
    B.SetSize(240, 30);
    G.Render(B.Canvas, Rect(0, 0, 240, 30));
    AssertEquals('its left edge in its own colour', clRed, B.Canvas.Pixels[79, 15]);
    AssertEquals('and its right edge', clRed, B.Canvas.Pixels[159, 15]);
    G.ForceFocus := False;
    G.Render(B.Canvas, Rect(0, 0, 240, 30));
    AssertEquals('unfocused, the shared line is the resting one', $808080, B.Canvas.Pixels[159, 15]);
  finally
    B.Free;
  end;
end;

{ #538. Red when a press gives a selection bar's button the :active look it never had (every
  existing bar would change while the mouse is down), or a command button loses it. }
procedure TButtonGroupVclTest.TestPressedLookOnlyOnCommandButtons;
var
  G: TVclGroup;
  B: TBitmap;
begin
  FCtl.LoadThemeCss(cBorderCss);
  B := TBitmap.Create;
  try
    B.PixelFormat := pf32bit;
    B.SetSize(240, 30);
    G := NewGroup(240, 30, ['a', 'b', 'c']);
    G.MoveTo(40, 15, False);
    G.Down(40, 15);
    AssertTrue('held down', bdsDown in G.DrawState(0));
    G.Render(B.Canvas, Rect(0, 0, 240, 30));
    AssertEquals('a selection bar: the selected look, as before', clBlue, B.Canvas.Pixels[5, 5]);
    G.Up(40, 15);
    G.ButtonOptions := [gboShowCaptions];
    G.MoveTo(120, 15, False);
    G.Down(120, 15);
    G.Render(B.Canvas, Rect(0, 0, 240, 30));
    AssertEquals('a command button: pressed', clLime, B.Canvas.Pixels[85, 5]);
    G.Up(120, 15);
  finally
    B.Free;
  end;
end;

{ #538. Red when a drag whose capture was taken away (a modal window, another control) stays
  armed, so that the next release reorders, or a button stays pressed. }
procedure TButtonGroupVclTest.TestLostCaptureEndsTheDrag;
var
  G: TVclGroup;
begin
  G := NewGroup(240, 30, ['a', 'b', 'c']);
  G.ButtonOptions := G.ButtonOptions + [gboAllowReorder];
  G.Down(40, 15);
  G.MoveTo(220, 15);
  AssertEquals('dragging', 0, G.DragIndex);
  G.LoseCapture;
  AssertEquals('the drag ended', -1, G.DragIndex);
  AssertFalse('no insertion mark left', bdsInsertRight in G.DrawState(2));
  G.Up(220, 15);
  AssertEquals('order kept', 'a', G.Items[0]);
  AssertEquals('nothing told', '', FReorder);
  G.MoveTo(40, 15, False);
  G.Down(40, 15);
  G.LoseCapture;
  AssertFalse('a lost press is not held', bdsDown in G.DrawState(0));
  AssertFalse('nor the bar itself', G.BasePressed);
  G.Up(40, 15);
  AssertEquals('and not a click', '', FClicked);
end;

{ #538. Red when a drag left armed (its release never came) is replayed by the release of a
  later press on a disabled button or on nothing. }
procedure TButtonGroupVclTest.TestStaleDragIsNotReplayed;
var
  G: TVclGroup;
begin
  G := NewGroup(240, 30, ['a', 'b', 'c']);
  G.ButtonOptions := G.ButtonOptions + [gboAllowReorder];
  G.Buttons[1].Enabled := False;
  G.Down(40, 15);
  G.MoveTo(220, 15);
  AssertEquals('dragging', 0, G.DragIndex);
  G.Down(120, 15);             // the disabled one: no press of its own
  G.Up(120, 15);
  AssertEquals('order kept', 'a', G.Items[0]);
  AssertEquals('nothing told', '', FReorder);
end;

{ #538. Red when assigning captions to Items (the Object Inspector's string editor, Text,
  Assign) drops the image, hint, tag or action of the buttons that stay. }
procedure TButtonGroupVclTest.TestItemsAssignKeepsTheButtons;
var
  G: TVclGroup;
  SL: TStringList;
  A: TAction;
begin
  G := NewGroup(240, 30, ['a', 'b', 'c']);
  A := TAction.Create(FForm);
  A.Caption := 'a';
  G.Buttons[0].Action := A;
  G.Buttons[1].Hint := 'bee';
  G.Buttons[1].ImageIndex := 2;
  G.Buttons[1].Tag := 7;
  G.Buttons[2].Hint := 'sea';
  SL := TStringList.Create;
  try
    SL.Text := 'A'#10'B';
    G.Items.Assign(SL);
  finally
    SL.Free;
  end;
  AssertEquals('one row fewer', 2, G.Buttons.Count);
  AssertEquals('A', G.Buttons[0].Caption);
  AssertEquals('B', G.Buttons[1].Caption);
  AssertTrue('the action stays', G.Buttons[0].Action = A);
  AssertEquals('the hint stays', 'bee', G.Buttons[1].Hint);
  AssertEquals('the image stays', 2, G.Buttons[1].ImageIndex);
  AssertEquals('the tag stays', 7, G.Buttons[1].Tag);
  G.Items.Text := 'x'#10'y'#10'z';
  AssertEquals('a row more', 3, G.Buttons.Count);
  AssertEquals('Text keeps them too', 'bee', G.Buttons[1].Hint);
  AssertEquals('y', G.Buttons[1].Caption);
  AssertEquals('the new row is plain', '', G.Buttons[2].Hint);
  AssertEquals('z', G.Buttons[2].Caption);
  { #171: a line is known by its caption first, so an inserted or deleted line leaves every
    other button what it was. }
  G.Items.Text := 'w'#10'x'#10'y'#10'z';
  AssertEquals('an inserted line is a plain button', '', G.Buttons[0].Hint);
  AssertTrue('and has no action', G.Buttons[0].Action = nil);
  AssertTrue('x keeps its action', G.Buttons[1].Action = A);
  AssertEquals('y keeps its hint', 'bee', G.Buttons[2].Hint);
  G.Items.Text := 'x'#10'y';
  AssertEquals('deleted lines take their buttons', 2, G.Buttons.Count);
  AssertTrue('x still has its action', G.Buttons[0].Action = A);
  AssertEquals('y still has its hint', 'bee', G.Buttons[1].Hint);
  G.Items.Clear;
  AssertEquals('Clear still clears', 0, G.Buttons.Count);
end;

procedure TButtonGroupVclTest.TestRvTextInsertKeepsSelection;
var
  G: TVclGroup;
  SL: TStringList;
begin
  G := NewGroup(240, 30, ['A', 'B', 'C']);
  G.ItemIndex := 1;
  G.Buttons[1].Hint := 'hint-of-B';
  G.Items.Text := 'X'#10'A'#10'B'#10'C';
  AssertEquals('Text: the selection follows B', 'B', G.Items[G.ItemIndex]);
  AssertEquals('Text: B keeps its hint', 'hint-of-B', G.Buttons[2].Hint);
end;

initialization
  RegisterTest(TButtonGroupVclTest);
end.
