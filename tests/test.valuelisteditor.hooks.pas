unit test.valuelisteditor.hooks;
{$mode objfpc}{$H+}

{ The two additive hooks TTyCustomValueListEditor grew for the property grid (#65):
    * TTyValueRow.Data, a pointer the editor never owns;
    * CanCommitValue, asked before ANY commit moves a row's value.

  The point of the second one is that it is asked on EVERY route a value can take into a row, so
  the guards below drive each route the way the user does -- click the value cell, type, Enter;
  pick from the dropped list; the colour dialog behind "more…"; the font dialog with and without
  child rows -- plus the two programmatic writes. A descendant that stores values somewhere
  (the property grid writes them into an object) loses data on any route that slips past it.

  The two dialogs are answered through the protected ExecuteFontDialog / ExecuteColorDialog, so
  no modal window opens. }

interface

uses
  Classes, SysUtils, LCLType, Controls, Graphics, Forms, fpcunit, testregistry,
  tyControls.ListBox, tyControls.ValueListEditor, tyControls.ColorBox, tyControls.ColorComboBox;

type
  { Drives the inline editor the way the keyboard does. }
  TVleEditAccess = class(TTyValueEdit)
  public
    procedure TypeText(const AText: string);
    procedure PressKey(AKey: Word);
    procedure ClickEllipsis;
  end;

  { An editor that records every question CanCommitValue is asked and answers with Allow. }
  TVetoValueList = class(TTyValueListEditor)
  protected
    function CanCommitValue(ARow: TTyValueRow; var AText: string): Boolean; override;
    function ExecuteFontDialog(AFont: TFont): Boolean; override;
    function ExecuteColorDialog(var AColor: TColor): Boolean; override;
  public
    Allow: Boolean;
    Rewrite: string;          // non-empty: the hook rewrites AText to this
    Asked: Integer;
    AskedRow: TTyValueRow;
    AskedText: string;
    AskedFont: string;        // CommitFont at the time of the question ('' when nil)
    PickName: string;         // what the "font dialog" picks
    PickSize: Integer;
    PickStyle: TFontStyles;
    SeenStyle: TFontStyles;   // the style the "font dialog" was opened on
    PickColor: TColor;        // what the "colour dialog" picks
    procedure ClickValue(AFlat: Integer);
    procedure Press(AKey: Word; AShift: TShiftState = []);
    function Dropped: TTyListBox;
  end;

  TValueListCommitHookTest = class(TTestCase)
  private
    FForm: TForm;
    FVle: TVetoValueList;
    FChanged: Integer;
    procedure ValueChanged(Sender: TObject; ARow: TTyValueRow);
    function Editor: TVleEditAccess;
    procedure TypeAndEnter(AFlat: Integer; const AText: string);
    function FontRowWithChildren(out AName, ASize, ABold: TTyValueRow): TTyValueRow;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestRowDataIsNilAndNotOwned;
    procedure TestInlineEditAsksAndAVetoKeepsTheValue;
    procedure TestInlineEditAllowedCommitsOnce;
    procedure TestRewrittenTextIsWhatTheRowKeeps;
    procedure TestRewriteBackToTheOldValueIsNoChange;
    procedure TestEnumPickAsks;
    procedure TestBooleanPickAsks;
    procedure TestColourPickAsks;
    procedure TestColourDialogAsks;
    procedure TestFontDialogOnALeafRowAsks;
    procedure TestFontDialogWithChildrenAsksOnceForTheWholeFont;
    procedure TestFontDialogWithChildrenAllowedMovesTheChildren;
    procedure TestStyleLeavesNamedAfterTheSetElements;
    procedure TestSetRowValueAsks;
    procedure TestValuesAndValueFromIndexAsk;
  end;

  { #707: EndEdit from outside. A host that shows another object's values ends the edit first --
    True to keep what was typed, False to drop it -- and may do so at any moment: with nothing
    open, from a handler of the commit itself, with a list dropped, with a row's dialog up. }
  TEndEditValueList = class(TVetoValueList)
  protected
    function CanCommitValue(ARow: TTyValueRow; var AText: string): Boolean; override;
    function ComposeRowValue(ARow: TTyValueRow; out AValue: string): Boolean; override;
    function ExecuteFontDialog(AFont: TFont): Boolean; override;
    function ExecuteColorDialog(var AColor: TColor): Boolean; override;
  public
    Composed: string;                 // the rows asked to summarise their children: 'key;'
    Dialogs: Integer;                 // font and colour "dialogs" that opened
    WhileInDialog: TNotifyEvent;      // runs while the "dialog" is up
  end;

  { What the two suites below share. The one runs on a form that is never shown -- a click does
    not take the focus there, so it can run beside other suites -- the other shows its windows:
    a dropped list is a window of its own, and the focus needs one. }
  TValueListEndEditCase = class(TTestCase)
  protected
    FForm: TForm;
    FVle: TEndEditValueList;
    { The same control as an application holds it: only what is public is reachable. }
    FHost: TTyValueListEditor;
    FLog: string;                     // 'key=value;' for every OnValueChanged
    FDone: Integer;                   // OnEditingDone
    FCommit: Boolean;                 // what the handlers below end the edit with
    FEndings: Integer;                // how often they did
    FWindows: Integer;                // VisibleWindows with no list dropped
    FReplaceAt: string;               // the row whose change makes ReplaceAtRow replace the rows
    FSeenKey: string;                 // OnGetPickList's KeyName after the rows were replaced
    function Shown: Boolean; virtual;
    procedure SetUp; override;
    procedure TearDown; override;
    procedure Changed(Sender: TObject; ARow: TTyValueRow);
    procedure Done(Sender: TObject);
    procedure EndInChanging(Sender: TObject; ARow: TTyValueRow; var AText: string;
      var AAllow: Boolean);
    procedure ReplaceInChanging(Sender: TObject; ARow: TTyValueRow; var AText: string;
      var AAllow: Boolean);
    procedure EndAndClearInChanged(Sender: TObject; ARow: TTyValueRow);
    procedure ReplaceAtRow(Sender: TObject; ARow: TTyValueRow);
    procedure ReplaceInPickList(Sender: TObject; const KeyName: string; Values: TStrings);
    procedure EditTheOtherRowInPickList(Sender: TObject; const KeyName: string; Values: TStrings);
    procedure ReplaceAndEditInPickList(Sender: TObject; const KeyName: string; Values: TStrings);
    procedure ReplaceInColors(Sender: TObject; ARow: TTyValueRow; AColors: TStrings);
    procedure ReplaceAndEditInColors(Sender: TObject; ARow: TTyValueRow; AColors: TStrings);
    procedure ReplaceInEditRow(Sender: TObject; ARow: TTyValueRow);
    procedure ReplaceInDialog(Sender: TObject);
    procedure EndInDialog(Sender: TObject);
    procedure LeaveTheEditorInDialog(Sender: TObject);
    procedure AddARowInDialog(Sender: TObject);
    procedure ReplaceTheRows;
    procedure AddFontRows(const AValue, AName, ASize, ABold: string);
    function FontRows: string;
    function VisibleWindows: Integer;
    procedure OpenAndType(AFlat: Integer; const AText: string);
    procedure CheckOnlyTheSecondObjectIsLeft(const AMsg: string);
  end;

  TValueListEndEditTest = class(TValueListEndEditCase)
  published
    procedure TestNothingOpenIsNoEdit;
    procedure TestCommittedTextGoesToTheRowItWasTypedIn;
    procedure TestARenameIsEndedToo;
    procedure TestFromInsideTheCommit;
    procedure TestRowsReplacedWhileTheValueIsAskedAbout;
    procedure TestFromOnValueChangedWithTheRowsGone;
    procedure TestRowsReplacedWhileTheRowsAboveAreSummarised;
    procedure TestWhileARowsDialogIsUp;
    procedure TestAFontPickedForARowThatIsGone;
    procedure TestRowsReplacedWhileAFontIsAskedAbout;
    procedure TestRowsReplacedWhileAFontIsWritten;
    procedure TestRowsReplacedByAnEditTheFontEnds;
    procedure TestAFontPickedAfterTheEditWasEnded;
    procedure TestAFontPickedWhileAnotherRowsEditorCloses;
  end;

  TValueListEndEditShownTest = class(TValueListEndEditCase)
  protected
    function Shown: Boolean; override;
  published
    procedure TestDroppedTextDoesNotReachTheNextObject;
    procedure TestFromInsideAPick;
    procedure TestWithAPickListDropped;
    procedure TestWithTheColourListDropped;
    procedure TestWithATypedPickListDropped;
    procedure TestWhileThePickListIsBeingAsked;
    procedure TestTheKeyNameOutlivesTheRow;
    procedure TestAnotherEditBegunWhileThePickListIsBeingAsked;
    procedure TestWhileTheColoursAreBeingAsked;
    procedure TestAnotherEditBegunWhileTheColoursAreBeingAsked;
    procedure TestAColourPickedForARowThatIsGone;
    procedure TestAColourPickedAfterTheEditWasEnded;
    procedure TestOnAFormThatCannotTakeTheFocus;
  end;

implementation

{ ---- helpers ---- }

procedure TVleEditAccess.TypeText(const AText: string);
var i: Integer; k: TUTF8Char;
begin
  SelectAll;                     // the first keystroke replaces the seeded value
  for i := 1 to Length(AText) do
  begin
    k := AText[i];               // ASCII only in these guards
    UTF8KeyPress(k);
  end;
end;

procedure TVleEditAccess.PressKey(AKey: Word);
var k: Word;
begin
  k := AKey;
  KeyDown(k, []);
end;

procedure TVleEditAccess.ClickEllipsis;
var r: TRect;
begin
  r := TrailingZone(Font.PixelsPerInch);
  MouseDown(mbLeft, [], (r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
  MouseUp(mbLeft, [], (r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
end;

function TVetoValueList.CanCommitValue(ARow: TTyValueRow; var AText: string): Boolean;
begin
  Inc(Asked);
  AskedRow := ARow;
  AskedText := AText;
  if CommitFont <> nil then
    AskedFont := Format('%s, %d', [CommitFont.Name, CommitFont.Size])
  else
    AskedFont := '';
  if Rewrite <> '' then AText := Rewrite;
  Result := Allow;
end;

function TVetoValueList.ExecuteFontDialog(AFont: TFont): Boolean;
var f: TFont;
begin
  { What a user clicking through the dialog leaves behind: a different face, size and style. }
  SeenStyle := AFont.Style;
  f := TFont.Create;
  try
    f.Assign(AFont);
    f.Name := PickName;
    f.Style := PickStyle;
    AFont.Assign(f);
  finally
    f.Free;
  end;
  AFont.Size := PickSize;
  Result := True;
end;

function TVetoValueList.ExecuteColorDialog(var AColor: TColor): Boolean;
begin
  AColor := PickColor;
  Result := True;
end;

procedure TVetoValueList.ClickValue(AFlat: Integer);
var r: TRect; x, y: Integer;
begin
  r := ItemRect(AFlat);
  x := ClientWidth - 24;          // the value column: right of the divider
  y := (r.Top + r.Bottom) div 2;
  MouseDown(mbLeft, [], x, y);
  MouseUp(mbLeft, [], x, y);
end;

procedure TVetoValueList.Press(AKey: Word; AShift: TShiftState);
var k: Word;
begin
  k := AKey;
  KeyDown(k, AShift);
end;

function TVetoValueList.Dropped: TTyListBox;
begin
  Result := DropList;
end;

procedure TValueListCommitHookTest.ValueChanged(Sender: TObject; ARow: TTyValueRow);
begin
  Inc(FChanged);
end;

function TValueListCommitHookTest.Editor: TVleEditAccess;
begin
  Result := TVleEditAccess(FVle.InlineEditor);
end;

procedure TValueListCommitHookTest.TypeAndEnter(AFlat: Integer; const AText: string);
begin
  FVle.ClickValue(AFlat);
  AssertEquals('the click opened the value cell', AFlat, FVle.EditingRow);
  Editor.TypeText(AText);
  Editor.PressKey(VK_RETURN);
  AssertEquals('Enter closed the editor', -1, FVle.EditingRow);
end;

function TValueListCommitHookTest.FontRowWithChildren(out AName, ASize, ABold: TTyValueRow): TTyValueRow;
var style: TTyValueRow;
begin
  Result := FVle.AddRow('Font', 'Arial, 10');
  Result.EditorKind := vekFont;
  AName := Result.AddChild('Name', 'Arial');
  ASize := Result.AddChild('Size', '10');
  ASize.EditorKind := vekInteger;
  style := Result.AddChild('Style', 'Regular');
  ABold := style.AddChild('Bold', 'False');
  ABold.EditorKind := vekBoolean;
  style.AddChild('Italic', 'False').EditorKind := vekBoolean;
  FVle.UpdateRows;
end;

var
  WidgetSetReady: Boolean = False;

{ The runner never calls Forms.Application.Initialize, so without this the window classes are
  unregistered and HandleNeeded fails with 1407. Once, lazily -- see test.base. }
procedure NeedWidgetSet;
begin
  if WidgetSetReady then Exit;
  Forms.Application.Initialize;
  WidgetSetReady := True;
end;

procedure TValueListCommitHookTest.SetUp;
begin
  NeedWidgetSet;
  FChanged := 0;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(40, 40, 420, 320);
  FVle := TVetoValueList.Create(FForm);
  FVle.Parent := FForm;
  FVle.SetBounds(0, 0, 360, 260);
  FVle.Font.PixelsPerInch := 96;
  FVle.KeyColumnWidth := 120;
  FVle.OnValueChanged := @ValueChanged;
  FVle.PickName := 'Courier New';
  FVle.PickSize := 14;
  FVle.PickStyle := [fsBold];
  FVle.PickColor := clLime;
  { Shown: a click focuses the control, and focusing a control on a hidden form raises. }
  FForm.Show;
  FVle.HandleNeeded;
end;

procedure TValueListCommitHookTest.TearDown;
begin
  FForm.Free;   // owns FVle
  FForm := nil;
  FVle := nil;
end;

{ ---- Data ---- }

type
  TFreeProbe = class
  public
    Freed: PBoolean;
    destructor Destroy; override;
  end;

destructor TFreeProbe.Destroy;
begin
  Freed^ := True;
  inherited Destroy;
end;

procedure TValueListCommitHookTest.TestRowDataIsNilAndNotOwned;
var r, c: TTyValueRow; probe: TFreeProbe; freed: Boolean;
begin
  r := FVle.AddRow('A', '1');
  c := r.AddChild('B', '2');
  AssertTrue('a new row carries no data', r.Data = nil);
  AssertTrue('nor does a new child row', c.Data = nil);
  freed := False;
  probe := TFreeProbe.Create;
  probe.Freed := @freed;
  try
    r.Data := probe;
    AssertTrue('Data keeps what it was given', r.Data = Pointer(probe));
    FVle.Clear;    // frees the row
    AssertFalse('freeing the row leaves its Data alone -- it is not owned', freed);
  finally
    probe.Free;
  end;
  AssertTrue('(and the probe does report its own destruction)', freed);
end;

{ ---- the inline editor ---- }

procedure TValueListCommitHookTest.TestInlineEditAsksAndAVetoKeepsTheValue;
var r: TTyValueRow;
begin
  r := FVle.AddRow('Width', '100');
  r.EditorKind := vekInteger;
  FVle.Allow := False;
  TypeAndEnter(0, '250');
  AssertEquals('the hook was asked once', 1, FVle.Asked);
  AssertSame('about this row', r, FVle.AskedRow);
  AssertEquals('with the typed text', '250', FVle.AskedText);
  AssertEquals('refused: the row keeps its value', '100', r.Value);
  AssertEquals('and OnValueChanged stays silent', 0, FChanged);
end;

procedure TValueListCommitHookTest.TestInlineEditAllowedCommitsOnce;
var r: TTyValueRow;
begin
  r := FVle.AddRow('Caption', 'Old');
  FVle.Allow := True;
  TypeAndEnter(0, 'New');
  AssertEquals('asked once', 1, FVle.Asked);
  AssertEquals('allowed: the row took the text', 'New', r.Value);
  AssertEquals('OnValueChanged fired once', 1, FChanged);
end;

procedure TValueListCommitHookTest.TestRewrittenTextIsWhatTheRowKeeps;
var r: TTyValueRow;
begin
  r := FVle.AddRow('Width', '100');
  r.EditorKind := vekInteger;
  FVle.Allow := True;
  FVle.Rewrite := '7';         // the descendant stored 7 and reads it back as '7'
  TypeAndEnter(0, '007');
  AssertEquals('the hook saw what was typed', '007', FVle.AskedText);
  AssertEquals('the row holds the rewritten form', '7', r.Value);
  AssertEquals('one change', 1, FChanged);
end;

procedure TValueListCommitHookTest.TestRewriteBackToTheOldValueIsNoChange;
var r: TTyValueRow;
begin
  r := FVle.AddRow('Width', '7');
  r.EditorKind := vekInteger;
  FVle.Allow := True;
  FVle.Rewrite := '7';         // '007' over 7 is still 7
  TypeAndEnter(0, '007');
  AssertEquals('asked', 1, FVle.Asked);
  AssertEquals('the row still reads 7', '7', r.Value);
  AssertEquals('so nothing changed and nothing fired', 0, FChanged);
end;

{ ---- the dropped lists ---- }

procedure TValueListCommitHookTest.TestEnumPickAsks;
var r: TTyValueRow; lst: TTyListBox;
begin
  r := FVle.AddRow('Align', 'alNone');
  r.EditorKind := vekEnum;
  r.EnumValues := 'alNone' + LineEnding + 'alTop' + LineEnding + 'alClient';
  FVle.Allow := False;
  FVle.ClickValue(0);
  lst := FVle.Dropped;
  AssertNotNull('the click dropped the enum list', lst);
  lst.SelectItem(2);
  AssertEquals('the pick asked', 1, FVle.Asked);
  AssertEquals('about the picked name', 'alClient', FVle.AskedText);
  AssertEquals('refused: unchanged', 'alNone', r.Value);
  AssertEquals('no event', 0, FChanged);
  AssertNull('and the list closed', FVle.Dropped);

  FVle.Allow := True;
  FVle.ClickValue(0);
  FVle.Dropped.SelectItem(1);
  AssertEquals('allowed: taken', 'alTop', r.Value);
  AssertEquals('one event', 1, FChanged);
end;

procedure TValueListCommitHookTest.TestBooleanPickAsks;
var r: TTyValueRow;
begin
  r := FVle.AddRow('Visible', 'True');
  r.EditorKind := vekBoolean;
  FVle.Allow := False;
  FVle.ItemIndex := 0;
  FVle.Press(VK_F2);                        // the keyboard route into the cell
  AssertNotNull('F2 dropped the False/True list', FVle.Dropped);
  FVle.Dropped.SelectItem(0);               // False
  AssertEquals('asked', 1, FVle.Asked);
  AssertEquals('about False', 'False', FVle.AskedText);
  AssertEquals('refused: still True', 'True', r.Value);
  AssertEquals('no event', 0, FChanged);
end;

procedure TValueListCommitHookTest.TestColourPickAsks;
var r: TTyValueRow; lst: TTyListBox; i, idx: Integer; want: string;
begin
  r := FVle.AddRow('Color', 'clRed');
  r.EditorKind := vekColor;
  FVle.Allow := False;
  FVle.ClickValue(0);
  lst := FVle.Dropped;
  AssertNotNull('the click dropped the swatches', lst);
  idx := -1;
  for i := 0 to lst.Items.Count - 2 do      // the last row is "more…"
    if TyColorOfItem(lst.Items, i) <> clRed then begin idx := i; Break; end;
  AssertTrue('a swatch other than red exists', idx >= 0);
  want := ColorToString(TyColorOfItem(lst.Items, idx));
  lst.SelectItem(idx);
  AssertEquals('the swatch pick asked', 1, FVle.Asked);
  AssertEquals('with that colour''s name', want, FVle.AskedText);
  AssertEquals('refused: still red', 'clRed', r.Value);
  AssertEquals('no event', 0, FChanged);
end;

procedure TValueListCommitHookTest.TestColourDialogAsks;
var r: TTyValueRow; lst: TTyListBox;
begin
  r := FVle.AddRow('Color', 'clRed');
  r.EditorKind := vekColor;
  FVle.Allow := False;
  FVle.ClickValue(0);
  lst := FVle.Dropped;
  AssertNotNull('dropped', lst);
  AssertEquals('the last row is the "more…" sentinel', TyColorMoreMarker,
    TyColorOfItem(lst.Items, lst.Items.Count - 1));
  lst.SelectItem(lst.Items.Count - 1);
  AssertEquals('picking "more…" is not itself a commit', 0, FVle.Asked);
  Forms.Application.ProcessMessages;        // the dialog runs on a queued call
  AssertEquals('the dialog''s answer asked', 1, FVle.Asked);
  AssertEquals('with the colour the dialog picked', 'clLime', FVle.AskedText);
  AssertEquals('refused: still red', 'clRed', r.Value);
  AssertEquals('no event', 0, FChanged);

  FVle.Allow := True;
  FVle.ClickValue(0);
  FVle.Dropped.SelectItem(FVle.Dropped.Items.Count - 1);
  Forms.Application.ProcessMessages;
  AssertEquals('allowed: the dialog''s colour landed', 'clLime', r.Value);
  AssertEquals('one event', 1, FChanged);
end;

{ ---- the font dialog ---- }

procedure TValueListCommitHookTest.TestFontDialogOnALeafRowAsks;
var r: TTyValueRow;
begin
  r := FVle.AddRow('Font', 'Arial, 10');
  r.EditorKind := vekFont;
  FVle.Allow := False;
  FVle.ClickValue(0);
  AssertEquals('the font row opened (read-only text with a "…")', 0, FVle.EditingRow);
  Editor.ClickEllipsis;                     // the "…" opens the dialog
  AssertEquals('asked once', 1, FVle.Asked);
  AssertEquals('with the picked font, Name, Size', 'Courier New, 14', FVle.AskedText);
  AssertEquals('and CommitFont is the picked font while asking', 'Courier New, 14', FVle.AskedFont);
  AssertEquals('refused: unchanged', 'Arial, 10', r.Value);
  AssertEquals('no event', 0, FChanged);
  AssertNull('CommitFont is gone once the question is over', FVle.CommitFont);
end;

procedure TValueListCommitHookTest.TestFontDialogWithChildrenAsksOnceForTheWholeFont;
var font, nm, sz, bold: TTyValueRow;
begin
  font := FontRowWithChildren(nm, sz, bold);
  FVle.Allow := False;
  FVle.InvokeRowDialog(0);
  AssertEquals('ONE question for the whole font', 1, FVle.Asked);
  AssertSame('asked on the font row, not on a leaf', font, FVle.AskedRow);
  AssertEquals('with the summary of what was picked', 'Courier New, 14 Bold', FVle.AskedText);
  AssertEquals('CommitFont carried the picked font', 'Courier New, 14', FVle.AskedFont);
  AssertEquals('refused: the name leaf is untouched', 'Arial', nm.Value);
  AssertEquals('so is the size leaf', '10', sz.Value);
  AssertEquals('and the bold leaf', 'False', bold.Value);
  AssertEquals('and the font row', 'Arial, 10', font.Value);
  AssertEquals('and not one OnValueChanged', 0, FChanged);
end;

procedure TValueListCommitHookTest.TestFontDialogWithChildrenAllowedMovesTheChildren;
var font, nm, sz, bold: TTyValueRow;
begin
  font := FontRowWithChildren(nm, sz, bold);
  FVle.Allow := True;
  FVle.InvokeRowDialog(0);
  AssertEquals('asked once', 1, FVle.Asked);
  AssertEquals('the name leaf followed', 'Courier New', nm.Value);
  AssertEquals('the size leaf followed', '14', sz.Value);
  AssertEquals('the bold leaf followed', 'True', bold.Value);
  AssertEquals('the font row re-summarised', 'Courier New, 14 Bold', font.Value);
  AssertTrue('and the changes were reported', FChanged > 0);
end;

{ #183: style leaves keyed by the set's own element names -- fsBold, as the property grid names
  them -- are read into the font the dialog opens on, and follow its answer. They were neither:
  a bold font opened regular and OK wrote it back regular. }
procedure TValueListCommitHookTest.TestStyleLeavesNamedAfterTheSetElements;
var font, style, b, it: TTyValueRow;
begin
  font := FVle.AddRow('Font', 'Arial, 10');
  font.EditorKind := vekFont;
  style := font.AddChild('Style', '[fsBold]');
  b := style.AddChild('fsBold', 'True');
  b.EditorKind := vekBoolean;
  it := style.AddChild('fsItalic', 'False');
  it.EditorKind := vekBoolean;
  FVle.UpdateRows;
  FVle.Allow := True;
  FVle.PickStyle := [fsItalic];
  FVle.InvokeRowDialog(0);
  AssertTrue('the dialog opened on a bold font', fsBold in FVle.SeenStyle);
  AssertEquals('bold followed the answer', 'False', b.Value);
  AssertEquals('so did italic', 'True', it.Value);
end;

{ ---- programmatic writes ---- }

procedure TValueListCommitHookTest.TestSetRowValueAsks;
var r, c: TTyValueRow;
begin
  r := FVle.AddRow('Node', '');
  c := r.AddChild('Leaf', 'a');
  FVle.UpdateRows;
  FVle.Allow := False;
  FVle.SetRowValue(c, 'b');
  AssertEquals('asked', 1, FVle.Asked);
  AssertSame('about the child', c, FVle.AskedRow);
  AssertEquals('refused: unchanged', 'a', c.Value);
  AssertEquals('no event', 0, FChanged);
  FVle.Allow := True;
  FVle.SetRowValue(c, 'b');
  AssertEquals('allowed', 'b', c.Value);
  AssertEquals('one event', 1, FChanged);
end;

procedure TValueListCommitHookTest.TestValuesAndValueFromIndexAsk;
begin
  FVle.AddRow('Width', '100');
  FVle.AddRow('Height', '50');
  FVle.Allow := False;
  FVle.Values['Width'] := '1';
  AssertEquals('Values[] asked', 1, FVle.Asked);
  AssertEquals('refused: unchanged', '100', FVle.Values['Width']);
  FVle.ValueFromIndex[1] := '2';
  AssertEquals('ValueFromIndex[] asked', 2, FVle.Asked);
  AssertEquals('refused: unchanged', '50', FVle.ValueFromIndex[1]);
  AssertEquals('no event', 0, FChanged);
  FVle.Allow := True;
  FVle.Values['Width'] := '1';
  AssertEquals('allowed', '1', FVle.Values['Width']);
  AssertEquals('one event', 1, FChanged);
end;

{ ---- TEndEditValueList ---- }

{ The recording one asks nobody; here the event is asked too, as the control does. }
function TEndEditValueList.CanCommitValue(ARow: TTyValueRow; var AText: string): Boolean;
begin
  Result := inherited CanCommitValue(ARow, AText);
  if Assigned(OnValueChanging) then OnValueChanging(Self, ARow, AText, Result);
end;

function TEndEditValueList.ComposeRowValue(ARow: TTyValueRow; out AValue: string): Boolean;
begin
  if DisplayIndexOf(ARow) < 0 then
  begin
    Composed := Composed + 'a row that is gone;';   // and nothing of it can be read
    AValue := '';
    Exit(False);
  end;
  Composed := Composed + ARow.Key + ';';
  Result := inherited ComposeRowValue(ARow, AValue);
end;

function TEndEditValueList.ExecuteFontDialog(AFont: TFont): Boolean;
begin
  Inc(Dialogs);
  if Assigned(WhileInDialog) then WhileInDialog(Self);
  Result := inherited ExecuteFontDialog(AFont);
end;

function TEndEditValueList.ExecuteColorDialog(var AColor: TColor): Boolean;
begin
  Inc(Dialogs);
  if Assigned(WhileInDialog) then WhileInDialog(Self);
  Result := inherited ExecuteColorDialog(AColor);
end;

{ ---- TValueListEndEditCase ---- }

function TValueListEndEditCase.Shown: Boolean;
begin
  Result := False;
end;

function TValueListEndEditShownTest.Shown: Boolean;
begin
  Result := True;
end;

procedure TValueListEndEditCase.SetUp;
begin
  NeedWidgetSet;
  FLog := '';
  FDone := 0;
  FCommit := False;
  FEndings := 0;
  FReplaceAt := '';
  FSeenKey := '';
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(40, 40, 420, 320);
  FVle := TEndEditValueList.Create(FForm);
  FVle.Parent := FForm;
  FVle.SetBounds(0, 0, 360, 260);
  FVle.Font.PixelsPerInch := 96;
  FVle.KeyColumnWidth := 120;
  FVle.Allow := True;
  FVle.PickName := 'Courier New';
  FVle.PickSize := 14;
  FVle.PickColor := clLime;
  FVle.PickStyle := [fsBold, fsItalic];
  FVle.OnValueChanged := @Changed;
  FVle.OnEditingDone := @Done;
  FHost := FVle;
  if Shown then FForm.Show
  else FVle.TabStop := False;       // a click selects, and leaves the focus where it is
  FVle.HandleNeeded;
  FWindows := VisibleWindows;
end;

procedure TValueListEndEditCase.TearDown;
begin
  FForm.Free;   // owns FVle
  FForm := nil;
  FVle := nil;
  FHost := nil;
end;

procedure TValueListEndEditCase.Changed(Sender: TObject; ARow: TTyValueRow);
begin
  FLog := FLog + ARow.Key + '=' + ARow.Value + ';';
end;

procedure TValueListEndEditCase.Done(Sender: TObject);
begin
  Inc(FDone);
end;

function TValueListEndEditCase.VisibleWindows: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to Screen.CustomFormCount - 1 do
    if Screen.CustomForms[i].Visible then Inc(Result);
end;

{ What a host does when another object is selected: every row again, with the same names. }
procedure TValueListEndEditCase.ReplaceTheRows;
var
  i, n: Integer;
begin
  n := FHost.RowCount;
  FHost.BeginUpdate;
  try
    FHost.Clear;
    for i := 1 to n do FHost.AddRow('Name', 'second');
  finally
    FHost.EndUpdate;
  end;
end;

procedure TValueListEndEditCase.CheckOnlyTheSecondObjectIsLeft(const AMsg: string);
var
  i: Integer;
begin
  AssertEquals(AMsg + ': nothing is being edited', -1, FHost.EditingRow);
  AssertFalse(AMsg + ': no editor in sight', FHost.InlineEditor.Visible);
  AssertNull(AMsg + ': no list in sight', FVle.Dropped);
  AssertEquals(AMsg + ': nor its window', FWindows, VisibleWindows);
  for i := 0 to FHost.RowCount - 1 do
    AssertEquals(AMsg + ': row ' + IntToStr(i), 'second', FHost.ValueFromIndex[i]);
end;

procedure TValueListEndEditCase.OpenAndType(AFlat: Integer; const AText: string);
begin
  FVle.ClickValue(AFlat);
  AssertEquals('setup: the click opened the value cell', AFlat, FHost.EditingRow);
  TVleEditAccess(FHost.InlineEditor).TypeText(AText);
  AssertEquals('setup: typed', AText, FHost.InlineEditor.Text);
end;

procedure TValueListEndEditTest.TestNothingOpenIsNoEdit;
var
  bare: TTyValueListEditor;
begin
  FHost.AddRow('Name', 'first');
  FHost.EndEdit(False);
  FHost.EndEdit(True);
  FHost.EndEdit(True, True);
  AssertEquals('no value changed', '', FLog);
  AssertEquals('no edit was announced as done', 0, FDone);
  AssertEquals('the row as it was', 'first', FHost.Values['Name']);
  bare := TTyValueListEditor.Create(nil);     // no parent, no window, no row
  try
    bare.EndEdit(True);
    bare.EndEdit(False, True);
    AssertEquals('nothing to end', -1, bare.EditingRow);
  finally
    bare.Free;
  end;
end;

{ The issue: the text typed for one object ended up in the row of the same name of the next. In
  place of the rows, or in the rows there are -- a host does either. }
procedure TValueListEndEditShownTest.TestDroppedTextDoesNotReachTheNextObject;
begin
  FHost.AddRow('Name', 'first');
  OpenAndType(0, 'typed');
  FHost.EndEdit(False);
  AssertEquals('closed', -1, FHost.EditingRow);
  ReplaceTheRows;
  Forms.Application.ProcessMessages;
  CheckOnlyTheSecondObjectIsLeft('rows replaced');
  AssertEquals('and nothing was reported', '', FLog);

  OpenAndType(0, 'typed again');
  FHost.EndEdit(False);
  FHost.Row(0).Value := 'second';             // the same rows, other values
  FHost.Invalidate;
  FVle.SetFocus;
  Forms.Application.ProcessMessages;
  FHost.UpdateRows;                           // a rebuild commits an open edit
  CheckOnlyTheSecondObjectIsLeft('values replaced');
  AssertEquals('and nothing was reported here either', '', FLog);
end;

procedure TValueListEndEditTest.TestCommittedTextGoesToTheRowItWasTypedIn;
begin
  FHost.AddRow('Name', 'first');
  OpenAndType(0, 'typed');
  FHost.EndEdit(True);
  AssertEquals('written to the first object, and reported once', 'Name=typed;', FLog);
  AssertEquals('one edit done', 1, FDone);
  ReplaceTheRows;
  Forms.Application.ProcessMessages;
  CheckOnlyTheSecondObjectIsLeft('rows replaced');
  AssertEquals('nothing more was written', 'Name=typed;', FLog);
end;

procedure TValueListEndEditTest.TestARenameIsEndedToo;
begin
  FHost.KeyOptions := [keyEdit];
  FHost.AddRow('Name', 'first');
  FHost.BeginKeyEdit(0);
  AssertTrue('setup: the name is being edited', FHost.IsEditingKey);
  TVleEditAccess(FHost.InlineEditor).TypeText('Other');
  FHost.EndEdit(False);
  AssertEquals('dropped', 'Name', FHost.Keys[0]);
  FHost.BeginKeyEdit(0);
  TVleEditAccess(FHost.InlineEditor).TypeText('Other');
  FHost.EndEdit(True);
  AssertEquals('kept', 'Other', FHost.Keys[0]);
  AssertEquals('as a name, not as a value', 'first', FHost.ValueFromIndex[0]);
end;

procedure TValueListEndEditCase.EndInChanging(Sender: TObject; ARow: TTyValueRow;
  var AText: string; var AAllow: Boolean);
begin
  Inc(FEndings);
  FHost.EndEdit(FCommit);
end;

{ The commit is on its way when its own handler ends the edit once more: it is not run twice and
  not taken back. }
procedure TValueListEndEditTest.TestFromInsideTheCommit;
begin
  FHost.OnValueChanging := @EndInChanging;
  FHost.AddRow('Name', 'first');
  OpenAndType(0, 'typed');
  FHost.EndEdit(True);
  AssertEquals('asked once', 1, FEndings);
  AssertEquals('and written once', 'Name=typed;', FLog);
  AssertEquals('one edit done', 1, FDone);
  AssertEquals('closed', -1, FHost.EditingRow);
end;

{ A pick from a list the same way, with the list still open. }
procedure TValueListEndEditShownTest.TestFromInsideAPick;
var
  r: TTyValueRow;
begin
  FHost.OnValueChanging := @EndInChanging;
  FCommit := True;
  r := FHost.AddRow('Size', 'S');
  r.EditorKind := vekEnum;
  r.EnumValues := 'S' + LineEnding + 'M';
  FVle.ClickValue(0);
  AssertNotNull('setup: the list dropped', FVle.Dropped);
  FVle.Dropped.SelectItem(1);
  AssertEquals('asked once', 1, FEndings);
  AssertEquals('the pick written once', 'Size=M;', FLog);
  AssertEquals('one edit done', 1, FDone);
  AssertNull('the list closed', FVle.Dropped);
  AssertEquals('closed', -1, FHost.EditingRow);
end;

procedure TValueListEndEditCase.ReplaceInChanging(Sender: TObject; ARow: TTyValueRow;
  var AText: string; var AAllow: Boolean);
begin
  Inc(FEndings);
  FHost.EndEdit(FCommit);
  if ARow.EditorKind = vekFont then
  begin
    FHost.Clear;
    AddFontRows('second', 'Second', '9', 'False');
  end
  else
    ReplaceTheRows;
end;

{ OnValueChanging is told not to rebuild the rows. One that does it all the same finds the new
  ones as it made them, on both routes a value takes. }
procedure TValueListEndEditTest.TestRowsReplacedWhileTheValueIsAskedAbout;
begin
  FHost.OnValueChanging := @ReplaceInChanging;
  FHost.AddRow('Name', 'first');
  OpenAndType(0, 'typed');
  FHost.EndEdit(True);
  AssertEquals('setup: asked', 1, FEndings);
  CheckOnlyTheSecondObjectIsLeft('typed');
  FHost.ValueFromIndex[0] := 'written';
  AssertEquals('setup: asked again', 2, FEndings);
  CheckOnlyTheSecondObjectIsLeft('written by code');
  AssertEquals('nothing reported', '', FLog);
end;

procedure TValueListEndEditCase.EndAndClearInChanged(Sender: TObject; ARow: TTyValueRow);
begin
  Inc(FEndings);
  FHost.EndEdit(False);
  FHost.Clear;
end;

{ A value that makes the host show something else: the rows are gone when the handler returns.
  The rows above the edited one were asked to summarise their children all the same -- rows that
  had been freed. }
procedure TValueListEndEditTest.TestFromOnValueChangedWithTheRowsGone;
var
  parent: TTyValueRow;
begin
  parent := FHost.AddRow('Size', '1, 2');
  parent.AddChild('Width', '1');
  FHost.UpdateRows;
  FVle.Composed := '';
  FHost.OnValueChanged := @EndAndClearInChanged;
  OpenAndType(1, '3');
  FHost.EndEdit(True);
  AssertEquals('the handler ran', 1, FEndings);
  AssertEquals('no row is left', 0, FHost.RowCount);
  AssertEquals('and none was asked for its value', '', FVle.Composed);
  AssertEquals('closed', -1, FHost.EditingRow);
end;

procedure TValueListEndEditShownTest.TestWithAPickListDropped;
var
  r: TTyValueRow;
  commit: Boolean;
begin
  for commit := False to True do
  begin
    FHost.Clear;
    r := FHost.AddRow('Name', 'first');
    r.EditorKind := vekEnum;
    r.EnumValues := 'first' + LineEnding + 'other';
    FVle.ClickValue(0);
    AssertNotNull('setup: the list dropped', FVle.Dropped);
    FHost.EndEdit(commit);
    AssertEquals('nothing picked, nothing written', 'first', r.Value);
    ReplaceTheRows;
    Forms.Application.ProcessMessages;
    CheckOnlyTheSecondObjectIsLeft('commit ' + BoolToStr(commit, True));
    AssertEquals('nothing reported', '', FLog);
    { And the control is not left in between: the next edit opens and closes. }
    OpenAndType(0, 'x');
    FHost.EndEdit(False);
    AssertEquals('closed', -1, FHost.EditingRow);
  end;
end;

procedure TValueListEndEditShownTest.TestWithTheColourListDropped;
begin
  FHost.AddRow('Name', 'clRed').EditorKind := vekColor;
  FVle.ClickValue(0);
  AssertNotNull('setup: the swatches dropped', FVle.Dropped);
  FHost.EndEdit(True);
  ReplaceTheRows;
  Forms.Application.ProcessMessages;
  CheckOnlyTheSecondObjectIsLeft('colour list');
  AssertEquals('nothing reported', '', FLog);
end;

{ Text and list are both open: the list closes, and the text is what the edit ends with. }
procedure TValueListEndEditShownTest.TestWithATypedPickListDropped;
var
  r: TTyValueRow;
  k: Word;
  commit: Boolean;
begin
  for commit := False to True do
  begin
    FHost.Clear;
    FLog := '';
    r := FHost.AddRow('Name', 'first');
    r.EditorKind := vekEnum;
    r.TextEditable := True;
    r.EnumValues := 'first' + LineEnding + 'other';
    OpenAndType(0, 'typed');
    k := VK_F4;
    FHost.InlineEditor.OnKeyDown(FHost.InlineEditor, k, []);
    AssertNotNull('setup: the list dropped', FVle.Dropped);
    FHost.EndEdit(commit);
    if commit then
      AssertEquals('kept', 'Name=typed;', FLog)
    else
      AssertEquals('dropped', '', FLog);
    ReplaceTheRows;
    Forms.Application.ProcessMessages;
    CheckOnlyTheSecondObjectIsLeft('commit ' + BoolToStr(commit, True));
  end;
end;

procedure TValueListEndEditCase.ReplaceInPickList(Sender: TObject; const KeyName: string;
  Values: TStrings);
var
  others: array[0..49] of string;
  i: Integer;
begin
  Inc(FEndings);
  FHost.EndEdit(FCommit);
  ReplaceTheRows;
  { Whatever freed memory the old names had is taken by others of their length. }
  for i := 0 to High(others) do others[i] := StringOfChar('#', 5 + i mod 20);
  FSeenKey := Copy(KeyName, 1, MaxInt);
end;

{ The items may take a while to come, with messages handled meanwhile. No list is dropped for a
  row that is no longer edited. }
procedure TValueListEndEditShownTest.TestWhileThePickListIsBeingAsked;
var
  r: TTyValueRow;
  k: Word;
begin
  FHost.OnGetPickList := @ReplaceInPickList;
  r := FHost.AddRow('Name', 'first');
  r.EditorKind := vekEnum;
  FVle.ClickValue(0);
  AssertEquals('setup: asked', 1, FEndings);
  CheckOnlyTheSecondObjectIsLeft('a picked row');

  r := FHost.Row(0);
  r.EditorKind := vekEnum;
  r.TextEditable := True;
  OpenAndType(0, 'typed');
  k := VK_F4;
  FHost.InlineEditor.OnKeyDown(FHost.InlineEditor, k, []);
  AssertEquals('setup: asked again', 2, FEndings);
  CheckOnlyTheSecondObjectIsLeft('a typed row');
  AssertEquals('nothing reported', '', FLog);
  FHost.OnGetPickList := nil;
  FHost.Row(0).EnumValues := 'second' + LineEnding + 'third';
  FHost.Row(0).EditorKind := vekEnum;
  FVle.ClickValue(0);
  AssertNotNull('a list drops again', FVle.Dropped);
  FVle.Dropped.SelectItem(1);
  AssertEquals('to pick from', 'Name=third;', FLog);
end;

procedure TValueListEndEditCase.ReplaceInColors(Sender: TObject; ARow: TTyValueRow;
  AColors: TStrings);
begin
  Inc(FEndings);
  FHost.EndEdit(FCommit);
  ReplaceTheRows;
end;

procedure TValueListEndEditShownTest.TestWhileTheColoursAreBeingAsked;
var
  r: TTyValueRow;
begin
  FHost.OnGetRowColors := @ReplaceInColors;
  FHost.AddRow('Name', 'clRed').EditorKind := vekColor;
  FVle.ClickValue(0);
  AssertEquals('setup: asked', 1, FEndings);
  CheckOnlyTheSecondObjectIsLeft('a colour row');
  OpenAndType(0, 'x');
  FHost.EndEdit(True);
  AssertEquals('the next edit is a plain one', 'Name=x;', FLog);
  FHost.OnGetRowColors := nil;
  FLog := '';
  r := FHost.Row(0);
  r.EditorKind := vekColor;
  r.Value := 'clRed';
  FVle.ClickValue(0);
  AssertNotNull('and a list drops again', FVle.Dropped);
  FVle.Dropped.SelectItem(0);
  AssertEquals('to pick from', 'Name=' + r.Value + ';', FLog);
  AssertTrue('another colour', r.Value <> 'clRed');
end;

procedure TValueListEndEditCase.ReplaceInEditRow(Sender: TObject; ARow: TTyValueRow);
begin
  Inc(FEndings);
  FHost.EndEdit(FCommit);
  ReplaceTheRows;
  AssertEquals('the dialog is still up: the edit is not done yet', 0, FDone);
end;

procedure TValueListEndEditTest.TestWhileARowsDialogIsUp;
begin
  FHost.OnEditRow := @ReplaceInEditRow;
  FHost.AddRow('Name', 'first').EditorKind := vekDialog;
  FVle.ClickValue(0);
  TVleEditAccess(FHost.InlineEditor).ClickEllipsis;
  AssertEquals('setup: the dialog ran', 1, FEndings);
  CheckOnlyTheSecondObjectIsLeft('a dialog row');
  AssertEquals('one edit done, when the dialog was over', 1, FDone);
end;

procedure TValueListEndEditCase.ReplaceInDialog(Sender: TObject);
begin
  Inc(FEndings);
  FHost.EndEdit(FCommit);
  ReplaceTheRows;
end;

{ The answer of a dialog is for the row it was opened on. That row is freed while the dialog is
  up, and a new one is soon made at the same address. }
procedure TValueListEndEditShownTest.TestAColourPickedForARowThatIsGone;
begin
  FVle.WhileInDialog := @ReplaceInDialog;
  FHost.AddRow('Name', 'clRed').EditorKind := vekColor;
  FVle.ClickValue(0);
  AssertNotNull('setup: the swatches dropped', FVle.Dropped);
  FVle.Dropped.SelectItem(FVle.Dropped.Items.Count - 1);   // "more..."
  Forms.Application.ProcessMessages;
  AssertEquals('setup: the dialog ran', 1, FEndings);
  CheckOnlyTheSecondObjectIsLeft('while the dialog was up');

  { Between the pick of "more..." and the dialog: the row is gone before it opens. }
  FHost.Row(0).EditorKind := vekColor;
  FVle.ClickValue(0);
  FVle.Dropped.SelectItem(FVle.Dropped.Items.Count - 1);
  FHost.EndEdit(False);
  ReplaceTheRows;
  Forms.Application.ProcessMessages;
  AssertEquals('no dialog for a row that is gone', 1, FEndings);
  CheckOnlyTheSecondObjectIsLeft('before the dialog was up');
  AssertEquals('nothing was written', '', FLog);
end;

procedure TValueListEndEditTest.TestAFontPickedForARowThatIsGone;
begin
  FVle.WhileInDialog := @ReplaceInDialog;
  FHost.AddRow('Name', 'Arial, 10').EditorKind := vekFont;
  FVle.ClickValue(0);
  TVleEditAccess(FHost.InlineEditor).ClickEllipsis;
  AssertEquals('setup: the dialog ran', 1, FEndings);
  CheckOnlyTheSecondObjectIsLeft('while the dialog was up');
  AssertEquals('nothing was written', '', FLog);
end;

{ A font row as an inspector shows it: Name, Size and Style, with Bold and Italic under Style. }
procedure TValueListEndEditCase.AddFontRows(const AValue, AName, ASize, ABold: string);
var
  font, style: TTyValueRow;
begin
  font := FHost.AddRow('Font', AValue);
  font.EditorKind := vekFont;
  font.AddChild('Name', AName);
  font.AddChild('Size', ASize);
  style := font.AddChild('Style', 'Regular');
  style.AddChild('Bold', ABold).EditorKind := vekBoolean;
  style.AddChild('Italic', 'False').EditorKind := vekBoolean;
  FHost.UpdateRows;
end;

{ All of it, as one line. }
function TValueListEndEditCase.FontRows: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FHost.DisplayRowCount - 1 do
    Result := Result + FHost.DisplayRow(i).Key + '=' + FHost.DisplayRow(i).Value + ';';
end;

const
  CSecondFont = 'Font=second;Name=Second;Size=9;Style=Regular;Bold=False;Italic=False;';

{ The host reacts to the change of one row with another object, whose rows have the same names. }
procedure TValueListEndEditCase.ReplaceAtRow(Sender: TObject; ARow: TTyValueRow);
begin
  FLog := FLog + ARow.Key + '=' + ARow.Value + ';';
  if ARow.Key <> FReplaceAt then Exit;
  Inc(FEndings);
  FHost.EndEdit(FCommit);
  FHost.Clear;
  AddFontRows('second', 'Second', '9', 'False');
end;

{ A change of Bold is summed up in Style, and that in Font. The rows are replaced when Style is
  reported: the new Font is no row above it. }
procedure TValueListEndEditTest.TestRowsReplacedWhileTheRowsAboveAreSummarised;
begin
  AddFontRows('Arial, 10', 'Arial', '10', 'False');
  FHost.OnValueChanged := @ReplaceAtRow;
  FReplaceAt := 'Style';
  FHost.SetRowValue(FHost.FindRow('Font.Style.Bold'), 'True');
  AssertEquals('setup: replaced', 1, FEndings);
  AssertEquals('the new rows as they were made', CSecondFont, FontRows);
  AssertEquals('and nothing reported about them', 'Bold=True;Style=Bold;', FLog);
end;

{ The question about a font is one for the whole font; the leaves follow the answer. }
procedure TValueListEndEditTest.TestRowsReplacedWhileAFontIsAskedAbout;
begin
  FHost.OnValueChanging := @ReplaceInChanging;
  AddFontRows('Arial, 10', 'Arial', '10', 'False');
  FHost.InvokeRowDialog(0);
  AssertEquals('setup: asked once', 1, FEndings);
  AssertEquals('the new rows as they were made', CSecondFont, FontRows);
  AssertEquals('nothing reported', '', FLog);
end;

{ The leaves of a font are written one by one, and then summed up; each is reported. Wherever the
  rows are replaced on the way, the rest of the font is not written: it was the old object's. }
procedure TValueListEndEditTest.TestRowsReplacedWhileAFontIsWritten;
const
  CAt: array[0..5] of string = ('Name', 'Size', 'Bold', 'Italic', 'Style', 'Font');
var
  at, want: string;
begin
  FHost.OnValueChanged := @ReplaceAtRow;
  want := '';
  for at in CAt do
  begin
    case at of
      'Name': want := want + 'Name=Courier New;';
      'Size': want := want + 'Size=14;';
      'Bold': want := want + 'Bold=True;';
      'Italic': want := want + 'Italic=True;';
      'Style': want := want + 'Style=Bold, Italic;';
      'Font': want := want + 'Font=Courier New, 14 Bold Italic;';
    end;
    FHost.Clear;
    AddFontRows('Arial, 10', 'Arial', '10', 'False');
    FLog := '';
    FEndings := 0;
    FVle.Composed := '';
    FReplaceAt := at;
    FHost.InvokeRowDialog(0);
    AssertEquals(at + ', setup: replaced', 1, FEndings);
    AssertEquals(at + ': reported up to there', want, FLog);
    AssertEquals(at + ': the new rows as they were made', CSecondFont, FontRows);
    AssertEquals(at + ': no freed row was asked', 0, Pos('gone', FVle.Composed));
  end;
end;

{ An edit that is open in another row is written once the leaves are, and that handler can replace
  the rows as well. }
procedure TValueListEndEditTest.TestRowsReplacedByAnEditTheFontEnds;
begin
  AddFontRows('Arial, 10', 'Arial', '10', 'False');
  FHost.AddRow('Other', 'first');
  FHost.OnValueChanged := @ReplaceAtRow;
  FReplaceAt := 'Other';
  OpenAndType(6, 'typed');
  FVle.Composed := '';
  FHost.InvokeRowDialog(0);
  AssertEquals('setup: replaced', 1, FEndings);
  AssertEquals('the new rows as they were made', CSecondFont, FontRows);
  AssertEquals('nothing more was reported',
    'Name=Courier New;Size=14;Bold=True;Italic=True;Other=typed;', FLog);
  AssertEquals('and nobody asked', '', FVle.Composed);
end;

procedure TValueListEndEditCase.EndInDialog(Sender: TObject);
begin
  Inc(FEndings);
  FHost.EndEdit(FCommit);
  FHost.Row(0).Value := 'second';       // the next object's value, in the same row
  if FHost.Row(0).HasChildren then FHost.Row(0).Child[0].Value := 'second';
end;

{ The host ends the edit with a dialog up and goes on with the rows it has: the answer belongs to
  what was shown before. }
procedure TValueListEndEditTest.TestAFontPickedAfterTheEditWasEnded;
var
  commit: Boolean;
begin
  FVle.WhileInDialog := @EndInDialog;
  for commit := False to True do
  begin
    FCommit := commit;
    FHost.Clear;
    FHost.AddRow('Font', 'Arial, 10').EditorKind := vekFont;
    FHost.InvokeRowDialog(0);
    AssertEquals('one row', 'second', FHost.Values['Font']);
    FHost.Clear;
    AddFontRows('Arial, 10', 'Arial', '10', 'False');
    FHost.InvokeRowDialog(0);
    AssertEquals('with its parts',
      'Font=second;Name=second;Size=10;Style=Regular;Bold=False;Italic=False;', FontRows);
  end;
  AssertEquals('setup: every dialog ran', 4, FEndings);
  AssertEquals('nothing reported', '', FLog);
  { The next dialog is a new edit. }
  FVle.WhileInDialog := nil;
  FHost.Clear;
  FHost.AddRow('Font', 'Arial, 10').EditorKind := vekFont;
  FHost.InvokeRowDialog(0);
  AssertEquals('whose answer counts', 'Courier New, 14', FHost.Values['Font']);
end;

procedure TValueListEndEditCase.LeaveTheEditorInDialog(Sender: TObject);
begin
  AssertTrue('setup: the other row''s editor is open', FHost.EditingRow = 1);
  FHost.InlineEditor.OnExit(FHost.InlineEditor);   // the dialog has taken the focus
  AssertEquals('setup: that closed it', -1, FHost.EditingRow);
end;

procedure TValueListEndEditCase.AddARowInDialog(Sender: TObject);
begin
  AssertTrue('setup: the other row''s editor is open', FHost.EditingRow = 1);
  FHost.AddRow('Added', '');
  AssertEquals('setup: that closed it', -1, FHost.EditingRow);
end;

{ The dialog takes the focus from an editor that is open on another row, or a row is added, and
  that ends its edit: nobody has asked for the dialog's answer to be dropped. }
procedure TValueListEndEditTest.TestAFontPickedWhileAnotherRowsEditorCloses;
var
  add: Boolean;
begin
  for add := False to True do
  begin
    FHost.Clear;
    FLog := '';
    FHost.AddRow('Font', 'Arial, 10').EditorKind := vekFont;
    FHost.AddRow('Name', 'first');
    OpenAndType(1, 'typed');
    if add then FVle.WhileInDialog := @AddARowInDialog
    else FVle.WhileInDialog := @LeaveTheEditorInDialog;
    FHost.InvokeRowDialog(0);
    AssertEquals('both are written', 'Name=typed;Font=Courier New, 14;', FLog);
  end;
end;

{ ---- lists and the focus ---- }

{ The name is that of the row the list was asked for, also when the handler has replaced the rows
  and something else lives where the name did. }
procedure TValueListEndEditShownTest.TestTheKeyNameOutlivesTheRow;

  { Apart, so that no temporary of this test keeps the name alive. }
  procedure AddIt;
  begin
    FHost.AddRow(StringOfChar('q', 9), 'first').EditorKind := vekEnum;
  end;

begin
  FHost.OnGetPickList := @ReplaceInPickList;
  AddIt;
  FVle.ClickValue(0);
  AssertEquals('setup: replaced', 1, FEndings);
  AssertEquals('the name', StringOfChar('q', 9), FSeenKey);
end;

procedure TValueListEndEditCase.EditTheOtherRowInPickList(Sender: TObject; const KeyName: string;
  Values: TStrings);
begin
  Inc(FEndings);
  FHost.OnGetPickList := nil;
  Values.Text := 'a' + LineEnding + 'b';
  FHost.EndEdit(FCommit);
  FHost.BeginEdit(1);
end;

procedure TValueListEndEditCase.ReplaceAndEditInPickList(Sender: TObject; const KeyName: string;
  Values: TStrings);
begin
  FHost.OnGetPickList := nil;
  ReplaceInPickList(Sender, KeyName, Values);
  FHost.BeginEdit(0);
end;

{ The handler ends the edit and begins another one: in the row below, or in the new row at the
  same place. The list was the first edit's and does not drop over the second. }
procedure TValueListEndEditShownTest.TestAnotherEditBegunWhileThePickListIsBeingAsked;
var
  typed: Boolean;
  r: TTyValueRow;
  k: Word;

  procedure Ask;
  begin
    FVle.ClickValue(0);
    if not typed then Exit;
    k := VK_F4;
    FHost.InlineEditor.OnKeyDown(FHost.InlineEditor, k, []);
  end;

begin
  for typed := False to True do
  begin
    FHost.Clear;
    FEndings := 0;
    r := FHost.AddRow('Name', 'first');
    r.EditorKind := vekEnum;
    r.TextEditable := typed;
    FHost.AddRow('Other', 'plain');
    FHost.OnGetPickList := @EditTheOtherRowInPickList;
    Ask;
    AssertEquals('setup: asked', 1, FEndings);
    AssertEquals('the other row is being edited', 1, FHost.EditingRow);
    AssertEquals('its text', 'plain', FHost.InlineEditor.Text);
    AssertNull('without a list', FVle.Dropped);
    AssertEquals('or its window', FWindows, VisibleWindows);
    FHost.EndEdit(False);

    FHost.OnGetPickList := @ReplaceAndEditInPickList;
    Ask;
    AssertEquals('setup: asked again', 2, FEndings);
    AssertEquals('the new row is being edited', 0, FHost.EditingRow);
    AssertEquals('its text', 'second', FHost.InlineEditor.Text);
    AssertNull('without a list', FVle.Dropped);
    AssertEquals('or its window', FWindows, VisibleWindows);
    FHost.EndEdit(False);
  end;
end;

procedure TValueListEndEditCase.ReplaceAndEditInColors(Sender: TObject; ARow: TTyValueRow;
  AColors: TStrings);
begin
  FHost.OnGetRowColors := nil;
  ReplaceInColors(Sender, ARow, AColors);
  FHost.BeginEdit(0);
end;

procedure TValueListEndEditShownTest.TestAnotherEditBegunWhileTheColoursAreBeingAsked;
begin
  FHost.OnGetRowColors := @ReplaceAndEditInColors;
  FHost.AddRow('Name', 'clRed').EditorKind := vekColor;
  FVle.ClickValue(0);
  AssertEquals('setup: asked', 1, FEndings);
  AssertEquals('the new row is being edited', 0, FHost.EditingRow);
  AssertEquals('its text', 'second', FHost.InlineEditor.Text);
  AssertNull('without a list', FVle.Dropped);
  AssertEquals('or its window', FWindows, VisibleWindows);
end;

{ See TestAFontPickedAfterTheEditWasEnded. A colour dialog opens a moment after its item was
  picked: an edit ended in between has none. }
procedure TValueListEndEditShownTest.TestAColourPickedAfterTheEditWasEnded;

  procedure PickMore;
  begin
    FHost.Clear;
    FHost.AddRow('Name', 'clRed').EditorKind := vekColor;
    FVle.ClickValue(0);
    FVle.Dropped.SelectItem(FVle.Dropped.Items.Count - 1);
  end;

begin
  FVle.WhileInDialog := @EndInDialog;
  PickMore;
  Forms.Application.ProcessMessages;
  AssertEquals('setup: the dialog ran', 1, FVle.Dialogs);
  AssertEquals('the next object''s value', 'second', FHost.Values['Name']);

  FVle.WhileInDialog := nil;
  PickMore;
  FHost.EndEdit(True);
  FHost.Row(0).Value := 'second';
  Forms.Application.ProcessMessages;
  AssertEquals('no dialog', 1, FVle.Dialogs);
  AssertEquals('the next object''s value again', 'second', FHost.Values['Name']);
  AssertEquals('nothing reported', '', FLog);

  PickMore;
  Forms.Application.ProcessMessages;
  AssertEquals('the next pick opens one', 2, FVle.Dialogs);
  AssertEquals('and its answer counts', 'Name=clLime;', FLog);
end;

{ The form is hidden, or disabled by a modal one, while an edit is open. There is no focus to give
  back then, and asking for it raised "Can not focus". }
procedure TValueListEndEditShownTest.TestOnAFormThatCannotTakeTheFocus;
type
  TOpen = (openText, openList, openTypedList);
var
  open: TOpen;
  hide: Boolean;
  drop: TForm;
  r: TTyValueRow;
  k: Word;
  msg: string;
begin
  for hide := False to True do
    for open := Low(TOpen) to High(TOpen) do
    begin
      WriteStr(msg, open, ', hidden ', hide);
      FForm.Enabled := True;
      FForm.Show;
      FHost.Clear;
      FLog := '';
      r := FHost.AddRow('Name', 'first');
      if open <> openText then
      begin
        r.EditorKind := vekEnum;
        r.EnumValues := 'first' + LineEnding + 'other';
        r.TextEditable := open = openTypedList;
      end;
      if open = openList then FVle.ClickValue(0) else OpenAndType(0, 'typed');
      if open = openTypedList then
      begin
        k := VK_F4;
        FHost.InlineEditor.OnKeyDown(FHost.InlineEditor, k, []);
      end;
      AssertEquals(msg + ', setup: a list', open <> openText, FVle.Dropped <> nil);
      drop := nil;
      if open = openTypedList then drop := FVle.Dropped.Parent as TForm;
      if hide then FForm.Hide else FForm.Enabled := False;
      { The list of a typed row may close first, and gives the focus back to the text. }
      if (drop <> nil) and drop.Visible then
      begin
        drop.OnDeactivate(drop);
        AssertNull(msg + ': the list closed', FVle.Dropped);
        AssertEquals(msg + ': back to the text', 0, FHost.EditingRow);
      end;
      FHost.EndEdit(True, True);
      AssertEquals(msg + ': closed', -1, FHost.EditingRow);
      AssertNull(msg + ': no list', FVle.Dropped);
      if open <> openList then AssertEquals(msg + ': written', 'typed', r.Value);
      FHost.EndEdit(False);
    end;
  { With the list of a typed row still open when the edit ends. }
  FForm.Show;
  FHost.Clear;
  r := FHost.AddRow('Name', 'first');
  r.EditorKind := vekEnum;
  r.TextEditable := True;
  OpenAndType(0, 'typed');
  k := VK_F4;
  FHost.InlineEditor.OnKeyDown(FHost.InlineEditor, k, []);
  AssertNotNull('setup: a list', FVle.Dropped);
  FForm.Hide;
  FHost.EndEdit(True, True);
  AssertEquals('closed', -1, FHost.EditingRow);
  AssertEquals('written', 'typed', r.Value);
  { Nor does an edit that is begun there, or a dialog that ends there. }
  FHost.Clear;
  FHost.KeyOptions := [keyEdit];
  FHost.AddRow('Name', 'first');
  FHost.BeginEdit(0);
  AssertEquals('begun', 0, FHost.EditingRow);
  FHost.BeginKeyEdit(0);
  AssertTrue('in the name', FHost.IsEditingKey);
  FHost.Row(0).EditMask := '999';
  FHost.BeginEdit(0);
  AssertTrue('through a mask', FHost.MaskEditor.Visible);
  FHost.EndEdit(False);
  FHost.Row(0).EditMask := '';
  FHost.Row(0).EditorKind := vekFont;
  FHost.InvokeRowDialog(0);
  AssertEquals('and in a dialog', 'Courier New, 14', FHost.Row(0).Value);
end;

initialization
  RegisterTest(TValueListCommitHookTest);
  RegisterTest(TValueListEndEditTest);
  RegisterTest(TValueListEndEditShownTest);
end.
