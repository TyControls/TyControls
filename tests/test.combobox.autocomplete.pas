unit test.combobox.autocomplete;
{$mode objfpc}{$H+}

{ #438: typing in an editable combo box.

  AutoFilter (default True, as before) drops the list down filtered to what was typed; off, typing
  opens nothing. AutoComplete / AutoCompleteText are LCL's inline completion: a typed character
  completes the text with the first item that starts with it and selects the completed part.

  The keys go through the real field (the embedded TTyEdit's KeyDown / UTF8KeyPress / KeyUp), the
  order a widgetset delivers them in, so what is pinned is what a user's keystroke does -- not a
  seam that writes the text. }

interface

uses
  Classes, SysUtils, Types, TypInfo, Forms, Controls, StdCtrls, LCLType, fpcunit, testregistry,
  tyControls.Edit, tyControls.ListBox, tyControls.ComboBox, tyControls.MRUComboBox,
  tyControls.FontComboBox, tyControls.FontSizeComboBox, tyControls.OfficeComboBox,
  tyControls.AdvancedComboBox, tyControls.DB.Lists,
  tyControls.ColorBox, tyControls.CheckComboBox, tyControls.FilterComboBox;

type
  { The form, the counters and the keystrokes both suites type with. }
  TComboTypingCase = class(TTestCase)
  protected
    FForm: TForm;
    FChanges, FSelects: Integer;
    procedure CountChange(Sender: TObject);
    procedure CountSelect(Sender: TObject);
    procedure RejectX(Sender: TObject; var Key: Char);
    function NewCombo(AClass: TComponentClass = nil): TTyCustomComboBox;
    procedure FocusField(C: TTyCustomComboBox);
    function EditorOf(C: TTyCustomComboBox): TTyEdit;
    procedure TypeChar(C: TTyCustomComboBox; const AChar: TUTF8Char);
    procedure Press(C: TTyCustomComboBox; AKey: Word; AShift: TShiftState = []);
    procedure AssertField(const AMsg: string; C: TTyCustomComboBox; const AText: string;
      ASelStart, ASelLength: Integer);
    procedure SetUp; override;
    procedure TearDown; override;
  end;

  TComboAutoCompleteTest = class(TComboTypingCase)
  private
    FListTabStopAtCloseUp: Boolean;
    procedure NoteListTabStop(Sender: TObject);
  published
    procedure TestTheCompleteIndexIsLCLsSearch;
    procedure TestTheDefaultsAreAsBefore;
    procedure TestATypedCharacterCompletesAndSelectsTheRest;
    procedure TestBackspaceAndDeleteDoNotFightTheCompletion;
    procedure TestACharacterTheFieldTurnedDownCompletesNothingLater;
    procedure TestOnlyAtTheEndOfTheLineUnlessAskedOtherwise;
    procedure TestRetainPrefixCaseKeepsWhatWasTyped;
    procedure TestCaseSensitiveAndDescendingSearch;
    procedure TestOneCtrlZTakesTheCompletionBack;
    procedure TestMaxLengthCutsTheCompletionShortOfTheItem;
    procedure TestAChangeNoCharacterMadeIsNotCompleted;
    procedure TestNothingIsCompletedWhileAnInputMethodComposes;
    procedure TestAComposedTextIsNotCompletedMidComposition;
    procedure TestAnInputMethodCommitCompletes;
    procedure TestTheFilteredListIsFilteredByWhatWasTyped;
    procedure TestAutoFilterOffOpensNothing;
    procedure TestTheSuggestionListIsNoTabStopWhileItShows;
    procedure TestASimpleComboCompletesToo;
    procedure TestTheMRUComboDoesNotPromoteAPassingRow;
    procedure TestAutoCompleteIsAViewOfTheSet;
  end;

  { #491: AutoDropDown -- the list drops down as soon as the user starts typing. }
  TComboAutoDropDownTest = class(TComboTypingCase)
  private
    FGets: Integer;
    procedure CountGet(Sender: TObject);
  published
    procedure TestOffByDefault;
    procedure TestATypedCharacterOpensTheWholeListWithoutTheFilter;
    procedure TestWithAutoCompleteTheCompletedRowIsLit;
    procedure TestWithTheFilterTheListIsTheFilteredOne;
    procedure TestTheArrowsOpenTheListAndMoveNothing;
    procedure TestAPickOnlyComboOpensOnATypingKey;
    procedure TestShortcutsOpenNothing;
    procedure TestACommitOpensTheList;
    procedure TestATypedOpeningAsksForItemsFirst;
    procedure TestThePickOnlyFamilyPublishesIt;
    procedure TestEditableDescendantsPublishTypingOptions;
  end;

implementation

{$IFDEF LCLWin32}
uses
  Windows, LMessages, tyControls.PlatformWS, tyControls.Popover, tyControls.ScrollBar,
  tyControls.TyLabel, tyControls.Panel, tyControls.Popup;
{$ENDIF}

type
  TEditCrack = class(TTyEdit);
  TComboCrack = class(TTyCustomComboBox);

  { An input method with a composition open, as EditorComposing would find on Win32. }
  TComposingCombo = class(TTyComboBox)
  public
    Composing: Boolean;
  protected
    function EditorComposing: Boolean; override;
  end;

function TComposingCombo.EditorComposing: Boolean;
begin
  Result := Composing;
end;

var
  WidgetSetReady: Boolean = False;

procedure TComboTypingCase.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(-4000, -4000, 300, 200);
  FForm.Visible := True;
  FChanges := 0;
  FSelects := 0;
end;

procedure TComboTypingCase.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TComboTypingCase.CountChange(Sender: TObject);
begin
  Inc(FChanges);
end;

procedure TComboTypingCase.CountSelect(Sender: TObject);
begin
  Inc(FSelects);
end;

procedure TComboTypingCase.RejectX(Sender: TObject; var Key: Char);
begin
  if Key = 'x' then Key := #0;
end;

function TComboTypingCase.NewCombo(AClass: TComponentClass): TTyCustomComboBox;
begin
  if AClass = nil then AClass := TTyComboBox;
  Result := TTyCustomComboBox(AClass.Create(FForm));
  Result.Parent := FForm;
  Result.SetBounds(0, 0, 160, 26);
  TComboCrack(Result).Style := csDropDown;
  Result.Items.Add('Banana');
  Result.Items.Add('Apple');
  Result.Items.Add('Apricot');
  TComboCrack(Result).AutoFilter := False;
  TComboCrack(Result).AutoComplete := True;
  TComboCrack(Result).OnChange := @CountChange;
  TComboCrack(Result).OnSelect := @CountSelect;
  FocusField(Result);
end;

{ Typing happens in a focused field. The filtered list puts the focus back into the field when it
  opens, and a field that did not have it yet takes it as a keyboard focus -- AutoSelect selects
  its text, which is not what a keystroke does. }
procedure TComboTypingCase.FocusField(C: TTyCustomComboBox);
begin
  if EditorOf(C).CanFocus then EditorOf(C).SetFocus;
end;

function TComboTypingCase.EditorOf(C: TTyCustomComboBox): TTyEdit;
var i: Integer;
begin
  Result := nil;
  for i := 0 to C.ControlCount - 1 do
    if C.Controls[i] is TTyEdit then Exit(TTyEdit(C.Controls[i]));
end;

{ A character as a widgetset delivers it: the key going down, the character, the key coming up. }
procedure TComboTypingCase.TypeChar(C: TTyCustomComboBox; const AChar: TUTF8Char);
var
  ed: TTyEdit;
  k: Word;
  u: TUTF8Char;
begin
  ed := EditorOf(C);
  k := VK_A;   // the key does not matter to the field: the character does
  TEditCrack(ed).KeyDown(k, []);
  u := AChar;
  TEditCrack(ed).UTF8KeyPress(u);
  k := VK_A;
  TEditCrack(ed).KeyUp(k, []);
end;

procedure TComboTypingCase.Press(C: TTyCustomComboBox; AKey: Word; AShift: TShiftState);
var
  ed: TTyEdit;
  k: Word;
begin
  ed := EditorOf(C);
  k := AKey;
  TEditCrack(ed).KeyDown(k, AShift);
  k := AKey;
  TEditCrack(ed).KeyUp(k, AShift);
end;

procedure TComboTypingCase.AssertField(const AMsg: string; C: TTyCustomComboBox;
  const AText: string; ASelStart, ASelLength: Integer);
begin
  AssertEquals(AMsg + ': the field', AText, EditorOf(C).Text);
  AssertEquals(AMsg + ': Text', AText, C.Text);
  AssertEquals(AMsg + ': SelStart', ASelStart, C.SelStart);
  AssertEquals(AMsg + ': SelLength', ASelLength, C.SelLength);
end;

{ Red when the search ignores a flag, or counts the prefix in bytes (a CJK prefix is three bytes a
  character, so the first character would be compared with three). }
procedure TComboAutoCompleteTest.TestTheCompleteIndexIsLCLsSearch;
var sl: TStringList;
begin
  sl := TStringList.Create;
  try
    sl.Add('Apple');
    sl.Add('apricot');
    sl.Add('北京大学');
    sl.Add('北海');
    AssertEquals('from the top, without case', 0, TyComboCompleteIndex(sl, 'a', False, True));
    AssertEquals('from the bottom', 1, TyComboCompleteIndex(sl, 'a', False, False));
    AssertEquals('with case', 1, TyComboCompleteIndex(sl, 'a', True, True));
    AssertEquals('with case, nothing', -1, TyComboCompleteIndex(sl, 'AP', True, True));
    AssertEquals('one CJK character', 2, TyComboCompleteIndex(sl, '北', False, True));
    AssertEquals('two', 3, TyComboCompleteIndex(sl, '北海', False, True));
    AssertEquals('an empty prefix takes nothing', -1, TyComboCompleteIndex(sl, '', False, True));
    AssertEquals('no list', -1, TyComboCompleteIndex(nil, 'a', False, True));
  finally
    sl.Free;
  end;
end;

{ Red when a new combo completes, or stops filtering, or does not stream LCL's default set. }
procedure TComboAutoCompleteTest.TestTheDefaultsAreAsBefore;
var c: TTyComboBox;
begin
  c := TTyComboBox.Create(FForm);
  c.Parent := FForm;
  AssertFalse('AutoComplete off', c.AutoComplete);
  AssertTrue('LCL''s default set', c.AutoCompleteText = DefaultComboBoxAutoCompleteText);
  AssertTrue('AutoFilter on', c.AutoFilter);
  c.Style := csDropDown;
  c.Items.Add('Apple');
  FocusField(c);
  TypeChar(c, 'a');
  AssertField('nothing completed', c, 'a', 1, 0);
  AssertTrue('the filtered list opened, as before', c.DroppedDown);
  c.CloseUp;
end;

{ Red when a typed character is not completed, the completed part is not the selection, or the
  completion does not take the item (ItemIndex, OnSelect). }
procedure TComboAutoCompleteTest.TestATypedCharacterCompletesAndSelectsTheRest;
var c: TTyCustomComboBox;
begin
  c := NewCombo;
  TypeChar(c, 'a');
  AssertField('a', c, 'Apple', 1, 4);
  AssertEquals('the item', 1, c.ItemIndex);
  AssertEquals('one OnChange for the keystroke', 1, FChanges);
  AssertEquals('OnSelect: the row changed', 1, FSelects);
  TypeChar(c, 'p');
  AssertField('ap', c, 'Apple', 2, 3);
  AssertEquals('the same row: no OnSelect', 1, FSelects);
  TypeChar(c, 'r');
  AssertField('apr', c, 'Apricot', 3, 4);
  AssertEquals('Apricot', 2, c.ItemIndex);
  AssertEquals('another row: OnSelect', 2, FSelects);
  TypeChar(c, 'x');
  AssertField('no item starts with aprx', c, 'Aprx', 4, 0);
  AssertEquals('no item', -1, c.ItemIndex);
end;

{ Red when Backspace or Delete is completed again: the part they took away comes straight back. }
procedure TComboAutoCompleteTest.TestBackspaceAndDeleteDoNotFightTheCompletion;
var c: TTyCustomComboBox;
begin
  c := NewCombo;
  TypeChar(c, 'a');
  AssertField('setup', c, 'Apple', 1, 4);
  Press(c, VK_BACK);
  AssertField('Backspace takes the completed part', c, 'A', 1, 0);
  AssertEquals('and the item', -1, c.ItemIndex);
  Press(c, VK_BACK);
  AssertField('and then a character', c, '', 0, 0);
  TypeChar(c, 'a');
  TypeChar(c, 'p');
  AssertField('typed again', c, 'Apple', 2, 3);
  Press(c, VK_DELETE);
  AssertField('Delete takes the completed part', c, 'Ap', 2, 0);
  TypeChar(c, 'p');
  AssertField('the next character completes again', c, 'Apple', 3, 2);
end;

{ Red when a character the field turned down leaves the completion armed: the next change --
  Backspace's, or one by code -- is completed. }
procedure TComboAutoCompleteTest.TestACharacterTheFieldTurnedDownCompletesNothingLater;
var
  c: TTyCustomComboBox;
  ed: TTyEdit;
  k: Word;
  u: TUTF8Char;
begin
  c := NewCombo;
  TComboCrack(c).OnKeyPress := @RejectX;
  ed := EditorOf(c);
  TypeChar(c, 'a');
  AssertField('setup', c, 'Apple', 1, 4);
  { The rejected character, then Backspace -- no key coming up between. }
  u := 'x';
  TEditCrack(ed).UTF8KeyPress(u);
  AssertField('x was turned down', c, 'Apple', 1, 4);
  k := VK_BACK;
  TEditCrack(ed).KeyDown(k, []);
  AssertField('Backspace is not completed', c, 'A', 1, 0);
  k := VK_BACK;
  TEditCrack(ed).KeyUp(k, []);
  { The rejected character, its key coming up, then a change by code. }
  k := VK_X;
  TEditCrack(ed).KeyDown(k, []);
  u := 'x';
  TEditCrack(ed).UTF8KeyPress(u);
  k := VK_X;
  TEditCrack(ed).KeyUp(k, []);
  c.SelText := 'p';
  AssertField('a change by code is not completed', c, 'Ap', 2, 0);
end;

{ Red when cbactEndOfLineComplete is not honoured, or is honoured when it is off. }
procedure TComboAutoCompleteTest.TestOnlyAtTheEndOfTheLineUnlessAskedOtherwise;
var c: TTyCustomComboBox;
begin
  c := NewCombo;
  { 'A' then 'pricot': completed, it would be Apple -- the first item starting with A. }
  c.Text := 'pricot';
  c.SelStart := 0;
  TypeChar(c, 'A');
  AssertField('the caret is not at the end: nothing completed', c, 'Apricot', 1, 0);
  AssertEquals('it is the item all the same', 2, c.ItemIndex);
  TComboCrack(c).AutoCompleteText := [cbactEnabled, cbactSearchAscending];
  c.Text := 'xyz';
  c.SelStart := 0;
  TypeChar(c, 'b');
  AssertField('anywhere: the item replaces the text, as LCL''s does', c, 'Banana', 1, 5);
  AssertEquals('Banana', 0, c.ItemIndex);
end;

{ Red when cbactRetainPrefixCase does not keep the typed part's case. }
procedure TComboAutoCompleteTest.TestRetainPrefixCaseKeepsWhatWasTyped;
var c: TTyCustomComboBox;
begin
  c := NewCombo;
  TypeChar(c, 'A');
  TypeChar(c, 'P');
  AssertField('without it: the item''s case', c, 'Apple', 2, 3);
  c.Text := '';
  TComboCrack(c).AutoCompleteText := [cbactEnabled, cbactEndOfLineComplete,
    cbactRetainPrefixCase, cbactSearchAscending];
  TypeChar(c, 'A');
  TypeChar(c, 'P');
  AssertField('with it: the typed part as typed', c, 'APple', 2, 3);
  AssertEquals('still the item', 1, c.ItemIndex);
end;

{ Red when cbactSearchCaseSensitive or cbactSearchAscending is not honoured. }
procedure TComboAutoCompleteTest.TestCaseSensitiveAndDescendingSearch;
var c: TTyCustomComboBox;
begin
  c := NewCombo;
  c.Items.Add('apex');
  TComboCrack(c).AutoCompleteText := [cbactEnabled, cbactEndOfLineComplete,
    cbactSearchCaseSensitive, cbactSearchAscending];
  TypeChar(c, 'a');
  AssertField('with case: the lower-case item', c, 'apex', 1, 3);
  c.Text := '';
  TComboCrack(c).AutoCompleteText := [cbactEnabled, cbactEndOfLineComplete];
  TypeChar(c, 'a');
  AssertField('from the bottom', c, 'apex', 1, 3);
  c.Text := '';
  TypeChar(c, 'A');
  TypeChar(c, 'p');
  TypeChar(c, 'p');
  AssertField('from the bottom, the first that starts so', c, 'Apple', 3, 2);
end;

{ Red when the completion is written through Text: that is where the field's undo starts again,
  and Ctrl+Z then has nothing to go back to. }
procedure TComboAutoCompleteTest.TestOneCtrlZTakesTheCompletionBack;
var c: TTyCustomComboBox;
begin
  c := NewCombo;
  TypeChar(c, 'a');
  AssertField('setup', c, 'Apple', 1, 4);
  Press(c, VK_Z, [ssCtrl]);
  AssertEquals('one undo: what was typed', 'a', c.Text);
  AssertTrue('the field still holds a change of the user''s', EditorOf(c).Modified);
end;

{ Red when ItemIndex is taken from the item and not from what the field holds. }
procedure TComboAutoCompleteTest.TestMaxLengthCutsTheCompletionShortOfTheItem;
var c: TTyCustomComboBox;
begin
  c := NewCombo;
  TComboCrack(c).MaxLength := 3;
  TypeChar(c, 'b');
  AssertField('held to MaxLength', c, 'Ban', 1, 2);
  AssertEquals('Ban is no item', -1, c.ItemIndex);
end;

{ Red when a change that no typed character made is completed -- here SelText, the route a paste
  takes through the field (the clipboard itself is the desktop's, and not a test's to write). }
procedure TComboAutoCompleteTest.TestAChangeNoCharacterMadeIsNotCompleted;
var c: TTyCustomComboBox;
begin
  c := NewCombo;
  c.SelText := 'Ap';
  AssertField('written by code', c, 'Ap', 2, 0);
  c.Text := '';
  EditorOf(c).SelText := 'Ban';
  AssertField('inserted into the field', c, 'Ban', 3, 0);
end;

{ Red when a typed character is completed while an input method has a composition open (a Korean
  IME delivers one syllable while it composes the next). }
procedure TComboAutoCompleteTest.TestNothingIsCompletedWhileAnInputMethodComposes;
var c: TComposingCombo;
begin
  c := TComposingCombo(NewCombo(TComposingCombo));
  c.Composing := True;
  TypeChar(c, 'a');
  AssertField('composing: nothing completed', c, 'a', 1, 0);
  c.Composing := False;
  TypeChar(c, 'p');
  AssertField('done composing: completed', c, 'Apple', 2, 3);
end;

{ The macOS route: the composition is the field's text while it lasts, and nothing completes it
  as it changes; once committed, it is typed text and is completed. Red when a composition is
  completed mid-way, or the commit is not. }
procedure TComboAutoCompleteTest.TestAComposedTextIsNotCompletedMidComposition;
var
  c: TTyCustomComboBox;
  ed: TTyEdit;
begin
  c := NewCombo;
  c.Items.Add('北京大学');
  ed := EditorOf(c);
  ed.ImeSessionBegin;
  ed.ImeReplace(0, 0, 'b');
  AssertEquals('composing: the field holds the composition', 'b', ed.Text);
  AssertEquals('composing: not selected', 0, ed.SelLength);
  ed.ImeReplace(0, 1, '北');
  AssertEquals('composing: still', '北', ed.Text);
  ed.ImeSessionEnd;
  AssertField('committed: completed, as a typed character is', c, '北京大学', 1, 3);
end;

{ The GTK2 route (also Qt's and GTK3's for composed text): the field's own input context takes
  every key, plain letters too, and the text arrives as a commit -- no OnUTF8KeyPress. Red when a
  commit is not completed, or when the commit leaves the completion armed for a change no
  character made (one the field turned down, then a write by code). }
procedure TComboAutoCompleteTest.TestAnInputMethodCommitCompletes;
var
  c: TTyCustomComboBox;
  ed: TTyEdit;
begin
  c := NewCombo;
  ed := EditorOf(c);
  TEditCrack(ed).HandleImeCommit('a');
  AssertField('committed a', c, 'Apple', 1, 4);
  AssertEquals('the item', 1, c.ItemIndex);
  TEditCrack(ed).HandleImeCommit('p');
  AssertField('committed p over the completed part', c, 'Apple', 2, 3);
  Press(c, VK_BACK);
  AssertField('Backspace is not completed', c, 'Ap', 2, 0);
  TComboCrack(c).ReadOnly := True;
  TEditCrack(ed).HandleImeCommit('x');   // turned down: no change
  TComboCrack(c).ReadOnly := False;
  c.SelText := 'r';
  AssertField('a write by code after it is not completed', c, 'Apr', 3, 0);
end;

{ Red when the list typing opens is filtered by the completed text (one row: the one the field
  already shows), or does not light the row the completion took. }
procedure TComboAutoCompleteTest.TestTheFilteredListIsFilteredByWhatWasTyped;
var
  c: TTyCustomComboBox;
  lst: TTyCustomListBox;
begin
  c := NewCombo;
  TComboCrack(c).AutoFilter := True;
  TypeChar(c, 'a');
  AssertField('completed', c, 'Apple', 1, 4);
  AssertTrue('the list opened', c.DroppedDown);
  lst := TComboCrack(c).PopupList;
  AssertEquals('every item starting with a', 2, lst.Items.Count);
  AssertEquals('lit: the completed row', 0, lst.ItemIndex);
  AssertEquals('Apple', 'Apple', lst.Items[lst.ItemIndex]);
  TypeChar(c, 'p');
  TypeChar(c, 'r');
  AssertEquals('apr: one', 1, lst.Items.Count);
  AssertEquals('lit: Apricot', 'Apricot', lst.Items[lst.ItemIndex]);
  c.CloseUp;
end;

{ Red when AutoFilter off still opens the filtered list, or turning it off leaves one open. }
procedure TComboAutoCompleteTest.TestAutoFilterOffOpensNothing;
var c: TTyCustomComboBox;
begin
  c := NewCombo;
  TComboCrack(c).AutoComplete := False;
  TypeChar(c, 'a');
  AssertField('typed', c, 'a', 1, 0);
  AssertFalse('nothing opened', c.DroppedDown);
  TComboCrack(c).AutoFilter := True;
  TypeChar(c, 'p');
  AssertTrue('setup: on, the filtered list opens', c.DroppedDown);
  TComboCrack(c).AutoFilter := False;
  AssertFalse('turned off: it closes', c.DroppedDown);
  c.DroppedDown := True;
  AssertTrue('setup: the whole list, from the arrow', c.DroppedDown);
  TComboCrack(c).AutoFilter := True;
  TComboCrack(c).AutoFilter := False;
  AssertTrue('a list the arrow opened is not typing''s', c.DroppedDown);
  c.CloseUp;
end;

procedure TComboAutoCompleteTest.NoteListTabStop(Sender: TObject);
begin
  FListTabStopAtCloseUp := TComboCrack(Sender).PopupList.TabStop;
end;

{ #628: while the list serves the suggestion popup it is no tab stop, so a press on it leaves the
  focus in the field; this is plain LCL state and holds on every widgetset. It is one again when
  that popup has closed, already for an OnCloseUp handler (which may open the arrow's list).
  Red when the suggestion list stays a tab stop, or when what it was is given back late or never. }
procedure TComboAutoCompleteTest.TestTheSuggestionListIsNoTabStopWhileItShows;
var
  c: TTyCustomComboBox;
  lst: TTyCustomListBox;
begin
  c := NewCombo;
  TComboCrack(c).AutoFilter := True;
  c.DroppedDown := True;
  lst := TComboCrack(c).PopupList;
  AssertTrue('setup: the arrow''s list is a tab stop', lst.TabStop);
  c.CloseUp;
  TypeChar(c, 'a');
  AssertTrue('setup: the suggestion list is open', c.DroppedDown);
  AssertFalse('the suggestion list is no tab stop', lst.TabStop);
  TypeChar(c, 'p');
  AssertFalse('nor after the next character', lst.TabStop);
  FListTabStopAtCloseUp := False;
  TComboCrack(c).OnCloseUp := @NoteListTabStop;
  c.CloseUp;
  AssertTrue('given back before OnCloseUp runs', FListTabStopAtCloseUp);
  AssertTrue('closed, it is a tab stop again', lst.TabStop);
  TComboCrack(c).OnCloseUp := nil;
  c.DroppedDown := True;
  AssertTrue('setup: the arrow''s list is open', c.DroppedDown);
  AssertTrue('the arrow''s list after a suggestion list is a tab stop', lst.TabStop);
  c.CloseUp;
end;

{ Red when the simple combo (an edit box with the list under it) is left out. }
procedure TComboAutoCompleteTest.TestASimpleComboCompletesToo;
var c: TTyCustomComboBox;
begin
  c := NewCombo;
  c.Height := 120;
  TComboCrack(c).Style := csSimple;
  TypeChar(c, 'b');
  AssertField('completed', c, 'Banana', 1, 5);
  AssertEquals('the docked list shows the row', 0, TComboCrack(c).PopupList.ItemIndex);
  AssertEquals('OnSelect', 1, FSelects);
end;

{ Red when a row the typing passes through is promoted in the MRU history: the promotion writes
  the field again and the completed part's selection is lost. }
procedure TComboAutoCompleteTest.TestTheMRUComboDoesNotPromoteAPassingRow;
var c: TTyMRUComboBox;
begin
  c := TTyMRUComboBox(NewCombo(TTyMRUComboBox));
  TypeChar(c, 'a');
  AssertField('completed', c, 'Apple', 1, 4);
  AssertEquals('OnSelect heard it', 1, FSelects);
  AssertEquals('Apple stays where it was', 'Apple', c.Items[1]);
  AssertEquals('Banana stays on top', 'Banana', c.Items[0]);
end;

{ Red when AutoComplete is a value of its own (the two could disagree in a form file), or when it
  is written to the form file beside the set. }
procedure TComboAutoCompleteTest.TestAutoCompleteIsAViewOfTheSet;
var
  c: TTyComboBox;
  ms: TMemoryStream;
  txt: TStringStream;
begin
  c := TTyComboBox.Create(FForm);
  c.AutoComplete := True;
  AssertTrue('cbactEnabled', cbactEnabled in c.AutoCompleteText);
  c.AutoCompleteText := [cbactEndOfLineComplete];
  AssertFalse('the set says off', c.AutoComplete);
  c.AutoComplete := True;
  AssertTrue('the other flags are kept', c.AutoCompleteText = [cbactEnabled, cbactEndOfLineComplete]);
  ms := TMemoryStream.Create;
  txt := TStringStream.Create('');
  try
    ms.WriteComponent(c);
    ms.Position := 0;
    ObjectBinaryToText(ms, txt);
    AssertTrue('the set is written', Pos('AutoCompleteText', txt.DataString) > 0);
    AssertEquals('AutoComplete is not', 0, Pos('AutoComplete =', txt.DataString));
  finally
    txt.Free;
    ms.Free;
  end;
end;

{ TComboAutoDropDownTest }

{ A lazy combo's OnGetItems: fills an empty list. }
procedure TComboAutoDropDownTest.CountGet(Sender: TObject);
begin
  Inc(FGets);
  with TTyCustomComboBox(Sender) do
    if Items.Count = 0 then Items.CommaText := 'Banana,Apple,Apricot';
end;

{ Red when a new combo drops its list on typing, or Down stops stepping through the items. }
procedure TComboAutoDropDownTest.TestOffByDefault;
var c: TTyCustomComboBox;
begin
  c := NewCombo;
  AssertFalse('LCL''s default', TComboCrack(c).AutoDropDown);
  TypeChar(c, 'a');
  AssertFalse('typing opens nothing (the filter is off)', c.DroppedDown);
  Press(c, VK_DOWN);
  AssertFalse('nor does Down', c.DroppedDown);
  AssertEquals('Down steps to the next item, as before', 2, c.ItemIndex);
end;

{ Red when a typed character does not open the whole list, the light does not follow the text
  (Backspace too), or the light is a pick. }
procedure TComboAutoDropDownTest.TestATypedCharacterOpensTheWholeListWithoutTheFilter;
var
  c: TTyCustomComboBox;
  lst: TTyCustomListBox;
begin
  c := NewCombo;
  TComboCrack(c).AutoComplete := False;
  TComboCrack(c).AutoDropDown := True;
  TypeChar(c, 'a');
  AssertTrue('open', c.DroppedDown);
  lst := TComboCrack(c).PopupList;
  AssertEquals('the whole list', 3, lst.Items.Count);
  AssertEquals('lit: the first item that starts so', 1, lst.ItemIndex);
  AssertEquals('lit, not picked', -1, c.ItemIndex);
  AssertEquals('no OnSelect', 0, FSelects);
  AssertField('the field keeps what was typed', c, 'a', 1, 0);
  TypeChar(c, 'p');
  TypeChar(c, 'r');
  AssertEquals('apr: Apricot', 2, lst.ItemIndex);
  Press(c, VK_BACK);
  AssertTrue('Backspace leaves it open', c.DroppedDown);
  AssertEquals('ap: Apple again', 1, lst.ItemIndex);
  Press(c, VK_RETURN);
  AssertEquals('Enter picks the lit row', 'Apple', c.Text);
  AssertEquals('the item', 1, c.ItemIndex);
  AssertEquals('OnSelect', 1, FSelects);
  Application.ProcessMessages;   // the pick's deferred close
  AssertFalse('and closes', c.DroppedDown);
end;

{ Red when the light is not on the row the completion took. }
procedure TComboAutoDropDownTest.TestWithAutoCompleteTheCompletedRowIsLit;
var
  c: TTyCustomComboBox;
  lst: TTyCustomListBox;
begin
  c := NewCombo;
  TComboCrack(c).AutoDropDown := True;
  TComboCrack(c).AutoCompleteText := [cbactEnabled, cbactEndOfLineComplete];   // from the bottom
  TypeChar(c, 'a');
  AssertField('completed from the bottom', c, 'Apricot', 1, 6);
  lst := TComboCrack(c).PopupList;
  AssertTrue('open', c.DroppedDown);
  AssertEquals('the whole list', 3, lst.Items.Count);
  AssertEquals('lit: the completed row', 2, lst.ItemIndex);
end;

{ Red when AutoDropDown replaces the filtered list with the whole one, or keeps open a list the
  filter has emptied. }
procedure TComboAutoDropDownTest.TestWithTheFilterTheListIsTheFilteredOne;
var
  c: TTyCustomComboBox;
  lst: TTyCustomListBox;
begin
  c := NewCombo;
  TComboCrack(c).AutoFilter := True;
  TComboCrack(c).AutoDropDown := True;
  TypeChar(c, 'a');
  lst := TComboCrack(c).PopupList;
  AssertTrue('open', c.DroppedDown);
  AssertEquals('the filtered list', 2, lst.Items.Count);
  AssertEquals('lit: the completed row', 'Apple', lst.Items[lst.ItemIndex]);
  Press(c, VK_END);
  TypeChar(c, 'z');
  AssertFalse('nothing starts with applez: the filter closes it', c.DroppedDown);
end;

{ Red when Up / Down in the field step through the items instead of opening the list, move the
  light as they open it, take the focus from the field, or skip OnGetItems. }
procedure TComboAutoDropDownTest.TestTheArrowsOpenTheListAndMoveNothing;
var
  c: TTyCustomComboBox;
  ed: TTyEdit;
  k: Word;
  lst: TTyCustomListBox;
begin
  c := NewCombo;
  TComboCrack(c).AutoDropDown := True;
  TComboCrack(c).OnGetItems := @CountGet;
  c.ItemIndex := 1;
  FChanges := 0;
  ed := EditorOf(c);
  k := VK_DOWN;
  TEditCrack(ed).KeyDown(k, []);
  AssertEquals('Down is taken', 0, k);
  AssertTrue('open', c.DroppedDown);
  AssertEquals('OnGetItems first, as on any open', 1, FGets);
  lst := TComboCrack(c).PopupList;
  AssertEquals('the whole list', 3, lst.Items.Count);
  AssertEquals('lit: the selected row, not the next', 1, lst.ItemIndex);
  AssertEquals('nothing picked', 1, c.ItemIndex);
  AssertEquals('no OnChange', 0, FChanges);
  Press(c, VK_DOWN);
  AssertEquals('open, Down moves the light', 2, lst.ItemIndex);
  AssertEquals('still nothing picked', 1, c.ItemIndex);
  TypeChar(c, 'x');
  AssertEquals('the field still takes the typing', 'Applex', c.Text);
  Press(c, VK_ESCAPE);
  AssertFalse('Esc closes', c.DroppedDown);
  k := VK_NEXT;
  TEditCrack(ed).KeyDown(k, []);
  AssertTrue('Page Down opens it too', c.DroppedDown);
  c.CloseUp;
end;

{ Red when a typing key does not open a pick-only combo's list, the letter picks its row instead
  of lighting it, or the opening Down also steps. }
procedure TComboAutoDropDownTest.TestAPickOnlyComboOpensOnATypingKey;
var
  c: TTyComboBox;
  k: Word;
  u: TUTF8Char;
  lst: TTyCustomListBox;
begin
  c := TTyComboBox.Create(FForm);
  c.Parent := FForm;
  c.SetBounds(0, 0, 160, 26);
  c.Items.CommaText := 'Banana,Apple,Apricot';
  c.AutoDropDown := True;
  c.ItemIndex := 1;
  c.OnChange := @CountChange;
  k := VK_B;
  TComboCrack(c).KeyDown(k, []);
  AssertTrue('B opens the list', c.DroppedDown);
  AssertEquals('a letter goes on to the type-ahead', VK_B, k);
  u := 'b';
  TComboCrack(c).UTF8KeyPress(u);
  lst := c.PopupList;
  AssertEquals('lit: Banana', 0, lst.ItemIndex);
  AssertEquals('not picked', 1, c.ItemIndex);
  AssertEquals('no OnChange', 0, FChanges);
  c.CloseUp;
  k := VK_DOWN;
  TComboCrack(c).KeyDown(k, []);
  AssertTrue('Down opens it', c.DroppedDown);
  AssertEquals('and is taken', 0, k);
  AssertEquals('lit: the selected row', 1, lst.ItemIndex);
  AssertEquals('nothing stepped', 1, c.ItemIndex);
  c.CloseUp;
  k := VK_HOME;
  TComboCrack(c).KeyDown(k, []);
  AssertFalse('Home is no typing key', c.DroppedDown);
  AssertEquals('it selects the first item, as before', 0, c.ItemIndex);
end;

{ Red when a shortcut opens the list: Ctrl+C or Ctrl+Down types nothing. }
procedure TComboAutoDropDownTest.TestShortcutsOpenNothing;
var
  c: TTyComboBox;
  e: TTyCustomComboBox;
  k: Word;
begin
  c := TTyComboBox.Create(FForm);
  c.Parent := FForm;
  c.SetBounds(0, 0, 160, 26);
  c.Items.CommaText := 'Banana,Apple,Apricot';
  c.AutoDropDown := True;
  k := VK_C;
  TComboCrack(c).KeyDown(k, [ssCtrl]);
  AssertFalse('pick-only: Ctrl+C', c.DroppedDown);
  e := NewCombo;
  TComboCrack(e).AutoDropDown := True;
  Press(e, VK_DOWN, [ssCtrl]);
  AssertFalse('editable: Ctrl+Down', e.DroppedDown);
end;

{ Red when an input method's commit -- GTK2's route for every character -- does not open the
  list the way a typed character does. }
procedure TComboAutoDropDownTest.TestACommitOpensTheList;
var
  c: TTyCustomComboBox;
  lst: TTyCustomListBox;
begin
  c := NewCombo;
  TComboCrack(c).AutoComplete := False;
  TComboCrack(c).AutoDropDown := True;
  TEditCrack(EditorOf(c)).HandleImeCommit('b');
  AssertTrue('open', c.DroppedDown);
  lst := TComboCrack(c).PopupList;
  AssertEquals('the whole list', 3, lst.Items.Count);
  AssertEquals('lit: Banana', 0, lst.ItemIndex);
  c.CloseUp;
end;

{ Red when the list a typed character opens skips OnGetItems -- a lazy combo, whose items come
  only from it, would then open nothing -- or asks after the completion has looked (the first
  character would complete against no items), or asks again while the list is open. }
procedure TComboAutoDropDownTest.TestATypedOpeningAsksForItemsFirst;
var
  c: TTyCustomComboBox;
  lst: TTyCustomListBox;
begin
  c := NewCombo;
  c.Items.Clear;
  TComboCrack(c).AutoDropDown := True;
  TComboCrack(c).OnGetItems := @CountGet;
  TypeChar(c, 'a');
  AssertEquals('asked once', 1, FGets);
  AssertTrue('open', c.DroppedDown);
  lst := TComboCrack(c).PopupList;
  AssertEquals('with the items it was given', 3, lst.Items.Count);
  AssertField('completed against them', c, 'Apple', 1, 4);
  TypeChar(c, 'p');
  AssertEquals('open: not asked again', 1, FGets);
  c.CloseUp;
end;

{ Red when a pick-only combo of the family LCL publishes AutoDropDown on does not publish it (a
  form file that sets it no longer loads after the class swap), or it does nothing there. }
procedure TComboAutoDropDownTest.TestThePickOnlyFamilyPublishesIt;
var
  Kinds: array[0..2] of TComponentClass;
  i: Integer;
  c: TTyCustomComboBox;
  k: Word;
begin
  Kinds[0] := TTyColorBox;
  Kinds[1] := TTyCheckComboBox;
  Kinds[2] := TTyFilterComboBox;
  for i := 0 to High(Kinds) do
  begin
    AssertTrue(Kinds[i].ClassName + ' publishes AutoDropDown',
      GetPropInfo(Kinds[i], 'AutoDropDown') <> nil);
    c := TTyCustomComboBox(Kinds[i].Create(FForm));
    c.Parent := FForm;
    c.SetBounds(0, 40, 160, 26);
    if c.Items.Count = 0 then c.Items.Add('Banana');
    AssertEquals(Kinds[i].ClassName + ': off by default', 0, GetOrdProp(c, 'AutoDropDown'));
    SetOrdProp(c, 'AutoDropDown', 1);
    k := VK_B;
    TComboCrack(c).KeyDown(k, []);
    AssertTrue(Kinds[i].ClassName + ': a typing key opens the list', c.DroppedDown);
    c.CloseUp;
  end;
end;

procedure TComboAutoDropDownTest.TestEditableDescendantsPublishTypingOptions;
const
  Kinds: array[0..4] of TComponentClass = (TTyAdvancedComboBox, TTyOfficeComboBox,
    TTyFontComboBox, TTyFontSizeComboBox, TTyDBComboBox);
  Props: array[0..3] of string = ('AutoFilter', 'AutoComplete', 'AutoCompleteText', 'AutoDropDown');
var
  i, j: Integer;
  info, base: PPropInfo;
begin
  for i := Low(Kinds) to High(Kinds) do
    for j := Low(Props) to High(Props) do
    begin
      info := GetPropInfo(Kinds[i], Props[j]);
      base := GetPropInfo(TTyComboBox, Props[j]);
      AssertNotNull(Kinds[i].ClassName + '.' + Props[j], info);
      AssertTrue('same type as the base combo', info^.PropType = base^.PropType);
      AssertEquals('unchanged default', base^.Default, info^.Default);
    end;
end;

{$IFDEF LCLWin32}
type
  { #628: the suggestion list an editable combo opens while the user types never takes the
    activation, not even for a moment. Its window used to be shown with the LCL's Show, which
    activated it; the field took the focus back right after, but the form the combo is on had
    been deactivated and activated again meanwhile, the field had lost the focus in the middle of
    the typing, and a popover the combo sat in took the deactivation for a click away and closed.
    These count it all: the owner form's OnDeactivate / OnActivate, every WM_ACTIVATE that
    reaches the owner's window, every WM_KILLFOCUS that reaches the field. Real windows and the
    thread's activation: keep it off the parallel runs. }
  TComboSuggestActivation628Test = class(TTestCase)
  private
    FForm: TForm;
    FCombos: TList;
    FDeactivations, FActivations: Integer;
    FOwner: TControl;
    FOwnerProc: TWndMethod;
    FOwnerInactive, FOwnerActive: Integer;
    FField: TControl;
    FFieldProc: TWndMethod;
    FKillFocus: Integer;
    FDialog: TForm;
    FDialogCombo: TTyComboBox;
    FModalFailure: string;
    FLog: string;
    procedure LogChange(Sender: TObject);
    procedure LogSelect(Sender: TObject);
    procedure LogCloseUp(Sender: TObject);
    procedure LogEnter(Sender: TObject);
    procedure LogExit(Sender: TObject);
    procedure LogPress(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure FormDeactivate(Sender: TObject);
    procedure FormActivate(Sender: TObject);
    procedure OwnerProc(var AMessage: TLMessage);
    procedure FieldProc(var AMessage: TLMessage);
    procedure Watch(AOwner: TCustomForm; C: TTyComboBox);
    procedure Unwatch;
    function NewCombo(AParent: TWinControl): TTyComboBox;
    procedure TakeActive(AOwner: TCustomForm; C: TTyComboBox);
    procedure AssertPassive(const AMsg: string; AOwner: TCustomForm; C: TTyComboBox);
    procedure InModal(Data: PtrInt);
    { #789: a combo box on AParent with the list open that typing opens. }
    function Typed(AOwner: TCustomForm; AParent: TWinControl): TTyComboBox;
    { The list goes within a moment, and OnCloseUp comes once. }
    procedure AssertCloses(const AMsg: string; C: TTyComboBox);
    procedure AssertStays(const AMsg: string; C: TTyComboBox);
    procedure InModal789(Data: PtrInt);
    { OnChange: the form goes on by 7 pixels. }
    procedure MoveTheForm(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTypingOpensTheFilteredListWithoutDeactivatingTheForm;
    procedure TestAutoDropDownOpensTheWholeListWithoutDeactivatingTheForm;
    procedure TestTheListComesUpWhereAndAsShowPutIt;
    procedure TestTheSameWindowServesBothModes;
    procedure TestAClickOnARowKeepsTheFocusInTheField;
    procedure TestAPressReleasedOutsideKeepsTheFocusInTheField;
    procedure TestTheScrollBarAndTheWheelKeepTheFocusInTheField;
    procedure TestAClickInAPopoverKeepsThePopoverOpen;
    procedure TestTheArrowsListIsATabStopAgain;
    procedure TestTheArrowsListAfterTheSimpleStyleTakesTheFocus;
    procedure TestAComboInAPopoverKeepsThePopoverOpen;
    procedure TestOverAStayOnTopForm;
    procedure TestInAModalDialog;
    { #789: the user goes elsewhere, and the list does not stay behind. }
    procedure TestGoingToAnotherFormClosesTheList;
    procedure TestLeavingTheApplicationClosesTheList;
    procedure TestAPressAnywhereElseClosesTheList;
    procedure TestAPressOnTheComboBoxIsItsOwn;
    procedure TestTheListDoesNotStayWithoutItsForm;
    procedure TestTheListDoesNotStayWhereTheComboBoxWas;
    procedure TestTheListGoesWithAFormThatTypingMoves;
    procedure TestAListWhoseComboBoxRestsIsLeftAlone;
    procedure TestTheListStaysWhileItsFormGrows;
    procedure TestGoingFromAPopoverClosesTheList;
    procedure TestADialogClosesTheList;
    procedure TestTheListsOwnWindowIsNotElsewhere;
    procedure TestTheArrowsListIsNotWatched;
    procedure TestTheWatchingEndsWithTheList;
    procedure TestAListItsWidgetsetHidesIsClosed;
    procedure TestAHiddenListClosesOnceWhenNothingMatches;
    procedure TestACloseThatIsLateLeavesTheNextListOpen;
    procedure TestAComboBoxThatIsFreedWithItsListOpen;
  end;

var
  { One form for the whole suite, as TPassiveActivation615Test has it. }
  Suggest628Form: TForm = nil;

function FieldOf(C: TTyCustomComboBox): TTyEdit;
var i: Integer;
begin
  Result := nil;
  for i := 0 to C.ControlCount - 1 do
    if C.Controls[i] is TTyEdit then Exit(TTyEdit(C.Controls[i]));
end;

function PopupOf(C: TTyCustomComboBox): TCustomForm;
begin
  Result := GetParentForm(C.PopupList);
end;

procedure TypeInto(C: TTyCustomComboBox; const AChar: TUTF8Char);
var
  k: Word;
  u: TUTF8Char;
begin
  k := VK_A;
  TEditCrack(FieldOf(C)).KeyDown(k, []);
  u := AChar;
  TEditCrack(FieldOf(C)).UTF8KeyPress(u);
  k := VK_A;
  TEditCrack(FieldOf(C)).KeyUp(k, []);
end;

procedure PressIn(C: TTyCustomComboBox; AKey: Word);
var k: Word;
begin
  k := AKey;
  TEditCrack(FieldOf(C)).KeyDown(k, []);
  k := AKey;
  TEditCrack(FieldOf(C)).KeyUp(k, []);
end;

{ A few turns of the message loop: the application window hands the focus on one turn after it
  was shown, and the LCL focuses a form's control as it comes up. }
procedure Settle;
var i: Integer;
begin
  for i := 1 to 4 do
  begin
    Forms.Application.ProcessMessages;
    Sleep(15);
  end;
  Forms.Application.ProcessMessages;
end;

function Above(AUpper, ALower: HWND): Boolean;
var h: HWND;
begin
  h := Windows.GetWindow(ALower, GW_HWNDPREV);
  while h <> 0 do
  begin
    if h = AUpper then Exit(True);
    h := Windows.GetWindow(h, GW_HWNDPREV);
  end;
  Result := False;
end;

{ A press and a release as the widgetset delivers them: through the window, so the LCL's own
  callback runs on the way to the control. }
procedure ClickAt(AWin: TWinControl; X, Y: Integer);
begin
  Windows.SendMessage(AWin.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(X, Y));
  Windows.SendMessage(AWin.Handle, WM_LBUTTONUP, 0, MakeLParam(X, Y));
end;

function RowCenter(C: TTyCustomComboBox; ARow: Integer): TPoint;
var r: TRect;
begin
  r := C.PopupList.ItemRect(ARow);
  Result := Types.Point((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
end;

function ScrollBarOf(AList: TWinControl): TTyCustomScrollBar;
var i: Integer;
begin
  Result := nil;
  for i := 0 to AList.ControlCount - 1 do
    if (AList.Controls[i] is TTyCustomScrollBar) and AList.Controls[i].Visible then
      Exit(TTyCustomScrollBar(AList.Controls[i]));
end;

procedure TComboSuggestActivation628Test.LogChange(Sender: TObject);
begin
  FLog := FLog + 'change ';
end;

procedure TComboSuggestActivation628Test.LogSelect(Sender: TObject);
begin
  FLog := FLog + 'select ';
end;

procedure TComboSuggestActivation628Test.LogCloseUp(Sender: TObject);
begin
  FLog := FLog + 'closeup ';
end;

procedure TComboSuggestActivation628Test.LogEnter(Sender: TObject);
begin
  FLog := FLog + 'enter ';
end;

procedure TComboSuggestActivation628Test.LogExit(Sender: TObject);
begin
  FLog := FLog + 'exit ';
end;

procedure TComboSuggestActivation628Test.LogPress(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FLog := FLog + 'press ';
end;

procedure TComboSuggestActivation628Test.FormDeactivate(Sender: TObject);
begin
  Inc(FDeactivations);
end;

procedure TComboSuggestActivation628Test.FormActivate(Sender: TObject);
begin
  Inc(FActivations);
end;

{ The other window of a WM_ACTIVATE -- the one activated, or the one deactivated -- is one of this
  process's. Another process taking the foreground (a test run alongside) passes one of its own, or
  none, and is no doing of the list's. }
function OfThisProcess(AWnd: HWND): Boolean;
var pid: DWORD;
begin
  Result := False;
  if AWnd = 0 then Exit;
  pid := 0;
  Windows.GetWindowThreadProcessId(AWnd, @pid);
  Result := pid = Windows.GetCurrentProcessId;
end;

procedure TComboSuggestActivation628Test.OwnerProc(var AMessage: TLMessage);
begin
  if (AMessage.Msg = LM_ACTIVATE) and OfThisProcess(TLMActivate(AMessage).ActiveWindow) then
    if TLMActivate(AMessage).Active = WA_INACTIVE then Inc(FOwnerInactive)
    else Inc(FOwnerActive);
  FOwnerProc(AMessage);
end;

procedure TComboSuggestActivation628Test.FieldProc(var AMessage: TLMessage);
begin
  if AMessage.Msg = LM_KILLFOCUS then Inc(FKillFocus);
  FFieldProc(AMessage);
end;

procedure TComboSuggestActivation628Test.Watch(AOwner: TCustomForm; C: TTyComboBox);
begin
  Unwatch;
  FOwner := AOwner;
  FOwnerProc := AOwner.WindowProc;
  AOwner.WindowProc := @OwnerProc;
  FField := FieldOf(C);
  FFieldProc := FField.WindowProc;
  FField.WindowProc := @FieldProc;
end;

procedure TComboSuggestActivation628Test.Unwatch;
begin
  if FOwner <> nil then FOwner.WindowProc := FOwnerProc;
  if FField <> nil then FField.WindowProc := FFieldProc;
  FOwner := nil;
  FField := nil;
end;

function TComboSuggestActivation628Test.NewCombo(AParent: TWinControl): TTyComboBox;
begin
  Result := TTyComboBox.Create(nil);
  FCombos.Add(Result);
  Result.Parent := AParent;
  Result.SetBounds(10, 10, 160, 26);
  Result.Style := csDropDown;
  Result.Items.Add('Banana');
  Result.Items.Add('Apple');
  Result.Items.Add('Apricot');
  Result.AutoFilter := True;
  Result.OnChange := @LogChange;
  Result.OnSelect := @LogSelect;
  Result.OnCloseUp := @LogCloseUp;
  Result.OnEnter := @LogEnter;
  Result.OnExit := @LogExit;
end;

procedure TComboSuggestActivation628Test.TakeActive(AOwner: TCustomForm; C: TTyComboBox);
begin
  Watch(AOwner, C);
  Windows.SetForegroundWindow(AOwner.Handle);   // where the desktop gives it; not needed below
  Windows.SetActiveWindow(AOwner.Handle);
  Settle;
  if FieldOf(C).CanFocus then FieldOf(C).SetFocus;
  Settle;
  { The thread's active window, not the foreground: a disconnected remote session has no
    foreground to give, and a window is activated and deactivated there all the same. One that
    is not active cannot be deactivated, and every test would pass with the bug in it. }
  AssertTrue('precondition: the owner is the active window', Windows.GetActiveWindow = AOwner.Handle);
  AssertSame('precondition: and the active form', AOwner, Screen.ActiveCustomForm);
  AssertTrue('precondition: the field has the focus', Windows.GetFocus = FieldOf(C).Handle);
  FDeactivations := 0;
  FActivations := 0;
  FOwnerInactive := 0;
  FOwnerActive := 0;
  FKillFocus := 0;
  FLog := '';
end;

procedure TComboSuggestActivation628Test.AssertPassive(const AMsg: string; AOwner: TCustomForm;
  C: TTyComboBox);
var pop: TCustomForm;
begin
  pop := PopupOf(C);
  AssertTrue(AMsg + ': the list is open', C.DroppedDown and (pop <> nil) and pop.Visible
    and Windows.IsWindowVisible(pop.Handle));
  AssertEquals(AMsg + ': OnDeactivate', 0, FDeactivations);
  AssertEquals(AMsg + ': OnActivate', 0, FActivations);
  AssertEquals(AMsg + ': WM_ACTIVATE(WA_INACTIVE) to the owner', 0, FOwnerInactive);
  AssertEquals(AMsg + ': WM_ACTIVATE to the owner', 0, FOwnerActive);
  AssertEquals(AMsg + ': WM_KILLFOCUS to the field', 0, FKillFocus);
  AssertTrue(AMsg + ': the owner is still the active window', Windows.GetActiveWindow = AOwner.Handle);
  AssertSame(AMsg + ': and the active form', AOwner, Screen.ActiveCustomForm);
  AssertTrue(AMsg + ': the field has the focus', Windows.GetFocus = FieldOf(C).Handle);
  AssertTrue(AMsg + ': the list is above the owner', Above(pop.Handle, AOwner.Handle));
end;

procedure TComboSuggestActivation628Test.SetUp;
begin
  if not WidgetSetReady then
  begin
    Forms.Application.Initialize;
    WidgetSetReady := True;
  end;
  if Suggest628Form = nil then
  begin
    Suggest628Form := TForm.CreateNew(nil);
    Suggest628Form.SetBounds(-4000, -4000, 400, 300);
    Suggest628Form.Show;
    Settle;
  end;
  FForm := Suggest628Form;
  FForm.OnDeactivate := @FormDeactivate;
  FForm.OnActivate := @FormActivate;
  FCombos := TList.Create;
end;

procedure TComboSuggestActivation628Test.TearDown;
var i: Integer;
begin
  Unwatch;
  FForm.OnDeactivate := nil;
  FForm.OnActivate := nil;
  for i := FCombos.Count - 1 downto 0 do
    TObject(FCombos[i]).Free;
  FreeAndNil(FCombos);
  Settle;
end;

procedure TComboSuggestActivation628Test.TestTypingOpensTheFilteredListWithoutDeactivatingTheForm;
var c: TTyComboBox;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  TypeInto(c, 'A');
  Settle;
  AssertPassive('the first character', FForm, c);
  AssertEquals('the list is the filtered one', 2, c.PopupList.Items.Count);

  TypeInto(c, 'p');   // the list is up: resized in place
  Settle;
  AssertPassive('the next character', FForm, c);

  c.CloseUp;
  Settle;
  AssertFalse('setup: closed', c.DroppedDown or Windows.IsWindowVisible(PopupOf(c).Handle));
  TypeInto(c, 'r');   // the same window, shown again
  Settle;
  AssertPassive('opened again', FForm, c);
  AssertEquals('filtered by what was typed', 1, c.PopupList.Items.Count);
  AssertEquals('and the field holds it', 'Apr', c.Text);
end;

procedure TComboSuggestActivation628Test.TestAutoDropDownOpensTheWholeListWithoutDeactivatingTheForm;
var c: TTyComboBox;
begin
  c := NewCombo(FForm);
  c.AutoFilter := False;
  c.AutoDropDown := True;
  TakeActive(FForm, c);
  TypeInto(c, 'B');
  Settle;
  AssertPassive('a typed character', FForm, c);
  AssertEquals('the whole list', 3, c.PopupList.Items.Count);

  c.CloseUp;
  Settle;
  PressIn(c, VK_DOWN);   // the arrow keys open the same list
  Settle;
  AssertPassive('the Down key', FForm, c);
end;

procedure TComboSuggestActivation628Test.TestTheListComesUpWhereAndAsShowPutIt;
var
  c: TTyComboBox;
  pop: TCustomForm;
  anchor: TPoint;
  r: Windows.RECT;
  rgn: HRGN;
  kind, ppi: Integer;
  wasScaled: Boolean;
  cover: TForm;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  TypeInto(c, 'A');
  Settle;
  pop := PopupOf(c);
  AssertPassive('setup', FForm, c);
  anchor := c.ClientToScreen(Types.Point(0, c.Height));
  AssertEquals('it drops from the field''s bottom edge', anchor.Y, pop.Top);
  AssertEquals('as wide as the field', c.Width, pop.Width);
  Windows.GetWindowRect(pop.Handle, r);
  AssertTrue('the window is where the form says',
    (r.Left = pop.Left) and (r.Top = pop.Top) and (r.Right - r.Left = pop.Width)
    and (r.Bottom - r.Top = pop.Height));
  AssertTrue('setup: the theme rounds the list', TComboCrack(c).ActiveController.Model.ResolveStyle(
    'TyListBox', '', []).BorderRadius > 0);
  rgn := Windows.CreateRectRgn(0, 0, 0, 0);
  try
    kind := Windows.GetWindowRgn(pop.Handle, rgn);
  finally
    Windows.DeleteObject(rgn);
  end;
  AssertTrue('its corners are rounded', (kind = SIMPLEREGION) or (kind = COMPLEXREGION));

  { Show raised it to the front; so does the passive show: over a stay-on-top window that came
    up since it was last open. }
  c.CloseUp;
  Settle;
  cover := TForm.CreateNew(nil);
  try
    cover.BorderStyle := bsNone;
    cover.FormStyle := fsStayOnTop;
    cover.SetBounds(pop.Left, pop.Top, 100, 60);
    TyShowPassive(cover, True);
    Settle;
    AssertTrue('setup: the cover is above where the list was', Above(cover.Handle, pop.Handle));
    c.Text := '';
    TypeInto(c, 'A');
    Settle;
    AssertPassive('over another stay-on-top window', FForm, c);
    AssertTrue('the list comes to the front', Above(pop.Handle, cover.Handle));
    AssertSame('in the LCL''s order too', pop, Screen.CustomFormsZOrdered[0]);
  finally
    cover.Free;
  end;

  { Show scales a form made for another DPI to its monitor's; the passive show does that too. }
  c.CloseUp;
  Settle;
  wasScaled := Forms.Application.Scaled;
  Forms.Application.Scaled := True;
  try
    ppi := pop.Monitor.PixelsPerInch;
    AssertTrue('setup: the monitor has a DPI', ppi > 0);
    pop.PixelsPerInch := 2 * ppi;
    c.Text := '';
    TypeInto(c, 'A');
    Settle;
    AssertPassive('a list made for another DPI', FForm, c);
    AssertEquals('scaled to its monitor, as Show scales it', ppi, pop.PixelsPerInch);
    AssertEquals('still where it drops', anchor.Y, pop.Top);
    AssertEquals('still as wide as the field', c.Width, pop.Width);
  finally
    Forms.Application.Scaled := wasScaled;
  end;
end;

procedure TComboSuggestActivation628Test.TestTheSameWindowServesBothModes;
var c: TTyComboBox; pop: TCustomForm;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  c.DropDown;   // the arrow's list: it takes the activation, as it always did
  Settle;
  pop := PopupOf(c);
  AssertTrue('the arrow''s list is open', c.DroppedDown and Windows.IsWindowVisible(pop.Handle));
  AssertTrue('and is the active window', Windows.GetActiveWindow = pop.Handle);
  AssertTrue('its list has the focus', Windows.GetFocus = c.PopupList.Handle);
  c.CloseUp;
  Settle;

  TakeActive(FForm, c);
  TypeInto(c, 'A');
  Settle;
  AssertPassive('a suggestion list after the arrow''s', FForm, c);
  c.CloseUp;
  Settle;

  TakeActive(FForm, c);
  c.DropDown;
  Settle;
  AssertTrue('the arrow''s list after a suggestion list takes the activation again',
    Windows.GetActiveWindow = pop.Handle);
  AssertTrue('its list has the focus again', Windows.GetFocus = c.PopupList.Handle);
  Windows.SetActiveWindow(FForm.Handle);
  Settle;
  AssertFalse('and it closes when it loses it', c.DroppedDown or Windows.IsWindowVisible(pop.Handle));
end;

{ A click on a row of the list that never took the activation picks the row and leaves the
  focus in the field: the list does not take it, so its window is not activated either. }
procedure TComboSuggestActivation628Test.TestAClickOnARowKeepsTheFocusInTheField;
var c: TTyComboBox; pt: TPoint;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  TypeInto(c, 'A');
  Settle;
  AssertPassive('setup', FForm, c);
  FLog := '';
  pt := RowCenter(c, 1);   // Apricot
  ClickAt(c.PopupList, pt.X, pt.Y);
  Settle;
  AssertEquals('the row is picked', 'Apricot', c.Text);
  AssertEquals('and is the item', 2, c.ItemIndex);
  AssertFalse('the list closes', c.DroppedDown or Windows.IsWindowVisible(PopupOf(c).Handle));
  AssertEquals('the events, as a pick has them', 'change select closeup ', FLog);
  AssertEquals('WM_ACTIVATE(WA_INACTIVE) to the owner', 0, FOwnerInactive);
  AssertEquals('WM_ACTIVATE to the owner', 0, FOwnerActive);
  AssertEquals('OnDeactivate', 0, FDeactivations);
  AssertEquals('WM_KILLFOCUS to the field', 0, FKillFocus);
  AssertTrue('the field has the focus', Windows.GetFocus = FieldOf(c).Handle);
  AssertTrue('the owner is the active window', Windows.GetActiveWindow = FForm.Handle);
end;

procedure TComboSuggestActivation628Test.TestAPressReleasedOutsideKeepsTheFocusInTheField;
var c: TTyComboBox; pt: TPoint;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  TypeInto(c, 'A');
  Settle;
  AssertPassive('setup', FForm, c);
  pt := RowCenter(c, 0);
  Windows.SendMessage(c.PopupList.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(pt.X, pt.Y));
  Windows.SendMessage(c.PopupList.Handle, WM_MOUSEMOVE, MK_LBUTTON,
    MakeLParam(pt.X, c.PopupList.Height + 40));
  Windows.SendMessage(c.PopupList.Handle, WM_LBUTTONUP, 0, MakeLParam(pt.X, c.PopupList.Height + 40));
  Settle;
  AssertEquals('WM_ACTIVATE(WA_INACTIVE) to the owner', 0, FOwnerInactive);
  AssertEquals('WM_KILLFOCUS to the field', 0, FKillFocus);
  AssertTrue('the field has the focus', Windows.GetFocus = FieldOf(c).Handle);
  AssertTrue('nothing holds the mouse', Windows.GetCapture = 0);
end;

procedure TComboSuggestActivation628Test.TestTheScrollBarAndTheWheelKeepTheFocusInTheField;
var c: TTyComboBox; sb: TTyCustomScrollBar; i, top0, x: Integer; pt: TPoint;
begin
  c := NewCombo(FForm);
  for i := 1 to 40 do c.Items.Add(Format('Item %.2d', [i]));
  TakeActive(FForm, c);
  TypeInto(c, 'I');
  Settle;
  AssertPassive('setup', FForm, c);
  sb := ScrollBarOf(c.PopupList);
  AssertNotNull('setup: a long list has a scroll bar', sb);
  AssertTrue('setup: a window of its own', sb.HandleAllocated);
  top0 := c.PopupList.TopIndex;
  x := sb.Width div 2;
  // pressed, dragged down and released on the bar
  Windows.SendMessage(sb.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(x, sb.Height div 3));
  Windows.SendMessage(sb.Handle, WM_MOUSEMOVE, MK_LBUTTON, MakeLParam(x, sb.Height div 2));
  Windows.SendMessage(sb.Handle, WM_MOUSEMOVE, MK_LBUTTON, MakeLParam(x, sb.Height - 2));
  Windows.SendMessage(sb.Handle, WM_LBUTTONUP, 0, MakeLParam(x, sb.Height - 2));
  Settle;
  AssertTrue('the bar scrolls the list', c.PopupList.TopIndex > top0);
  AssertTrue('the list stays open', c.DroppedDown);
  AssertEquals('the bar: WM_ACTIVATE(WA_INACTIVE) to the owner', 0, FOwnerInactive);
  AssertEquals('the bar: WM_KILLFOCUS to the field', 0, FKillFocus);
  AssertTrue('the bar: the field has the focus', Windows.GetFocus = FieldOf(c).Handle);
  // the wheel, over the list
  top0 := c.PopupList.TopIndex;
  pt := c.PopupList.ClientToScreen(RowCenter(c, top0 + 1));
  Windows.SendMessage(c.PopupList.Handle, WM_MOUSEWHEEL, MakeWParam(0, WHEEL_DELTA),
    MakeLParam(Word(pt.X), Word(pt.Y)));
  Settle;
  AssertTrue('the wheel scrolls the list', c.PopupList.TopIndex < top0);
  AssertEquals('the wheel: WM_KILLFOCUS to the field', 0, FKillFocus);
  AssertTrue('the wheel: the field has the focus', Windows.GetFocus = FieldOf(c).Handle);
  // and the list moved under the pointer
  pt := RowCenter(c, c.PopupList.TopIndex);
  Windows.SendMessage(c.PopupList.Handle, WM_MOUSEMOVE, 0, MakeLParam(pt.X, pt.Y));
  Settle;
  AssertEquals('hovering: WM_KILLFOCUS to the field', 0, FKillFocus);
  AssertTrue('the list is still open', c.DroppedDown);
end;

procedure TComboSuggestActivation628Test.TestAClickInAPopoverKeepsThePopoverOpen;
var
  p: TTyPopover;
  panel: TWinControl;
  c: TTyComboBox;
  win: TCustomForm;
  pt: TPoint;
begin
  c := nil;
  panel := TWinControl.Create(nil);
  p := TTyPopover.Create(nil);
  try
    panel.Parent := FForm;
    panel.SetBounds(10, 50, 200, 60);
    panel.Visible := False;
    c := NewCombo(panel);
    p.Content := panel;
    p.CloseOnClickOutside := True;
    p.AnimationOptions.FadeEffect := False;
    p.AnimationOptions.MoveEffect := False;
    p.ShowAt(Types.Rect(FForm.Left + 20, FForm.Top + 60, FForm.Left + 120, FForm.Top + 84));
    Settle;
    win := GetParentForm(panel);
    AssertTrue('setup: the popover is up in a window of its own', p.Showing
      and (win <> nil) and (win <> TCustomForm(FForm)));
    TakeActive(win, c);
    TypeInto(c, 'A');
    Settle;
    AssertPassive('setup', win, c);
    pt := RowCenter(c, 1);
    ClickAt(c.PopupList, pt.X, pt.Y);
    Settle;
    AssertEquals('the row is picked', 'Apricot', c.Text);
    AssertTrue('the popover stays open', p.Showing);
    AssertEquals('WM_ACTIVATE(WA_INACTIVE) to the popover', 0, FOwnerInactive);
    AssertEquals('WM_KILLFOCUS to the field', 0, FKillFocus);
    AssertTrue('the field has the focus', Windows.GetFocus = FieldOf(c).Handle);
    p.Hide;
    Settle;
  finally
    Unwatch;
    FCombos.Remove(c);
    c.Free;
    p.Free;
    panel.Free;
  end;
end;

{ The list serves both modes: what the suggestion list switches off is switched back for the
  arrow's, in either order. }
procedure TComboSuggestActivation628Test.TestTheArrowsListIsATabStopAgain;
var c: TTyComboBox; pt: TPoint;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  c.DropDown;
  Settle;
  AssertTrue('the arrow''s list is a tab stop', c.PopupList.TabStop);
  c.CloseUp;
  Settle;
  TakeActive(FForm, c);
  TypeInto(c, 'A');
  Settle;
  AssertPassive('a suggestion list after the arrow''s', FForm, c);
  pt := RowCenter(c, 0);
  Windows.SendMessage(c.PopupList.Handle, WM_MOUSEMOVE, 0, MakeLParam(pt.X, pt.Y));
  c.CloseUp;
  Settle;
  AssertTrue('closed, it is a tab stop again', c.PopupList.TabStop);
  TakeActive(FForm, c);
  c.DropDown;
  Settle;
  AssertTrue('the arrow''s list after a suggestion list is a tab stop', c.PopupList.TabStop);
  AssertTrue('and has the focus', Windows.GetFocus = c.PopupList.Handle);
  pt := RowCenter(c, 2);   // Apricot, in the whole list
  ClickAt(c.PopupList, pt.X, pt.Y);
  Settle;
  AssertEquals('a click on its row picks it', 'Apricot', c.Text);
end;

procedure TComboSuggestActivation628Test.TestTheArrowsListAfterTheSimpleStyleTakesTheFocus;
var c: TTyComboBox;
begin
  c := NewCombo(FForm);
  c.AutoFilter := False;
  c.Style := csSimple;
  c.Style := csDropDownList;
  Settle;
  Windows.SetActiveWindow(FForm.Handle);
  Settle;
  c.SetFocus;
  Settle;
  c.DropDown;
  Settle;
  AssertTrue('open', c.DroppedDown);
  AssertTrue('the arrow''s list is a tab stop', c.PopupList.TabStop);
  AssertTrue('and has the focus', Windows.GetFocus = c.PopupList.Handle);
  c.CloseUp;
  Settle;
end;

procedure TComboSuggestActivation628Test.TestAComboInAPopoverKeepsThePopoverOpen;
var
  p: TTyPopover;
  panel: TWinControl;
  c: TTyComboBox;
  win: TCustomForm;
begin
  panel := TWinControl.Create(nil);
  p := TTyPopover.Create(nil);
  try
    panel.Parent := FForm;
    panel.SetBounds(10, 50, 200, 60);
    panel.Visible := False;
    c := NewCombo(panel);
    p.Content := panel;
    p.CloseOnClickOutside := True;
    p.AnimationOptions.FadeEffect := False;
    p.AnimationOptions.MoveEffect := False;
    // No Target: a deactivation is a click away, with nothing to hold it for.
    p.ShowAt(Types.Rect(FForm.Left + 20, FForm.Top + 60, FForm.Left + 120, FForm.Top + 84));
    Settle;
    AssertTrue('setup: the popover is up', p.Showing);
    win := GetParentForm(panel);
    AssertTrue('setup: in a window of its own', (win <> nil) and (win <> TCustomForm(FForm)));
    TakeActive(win, c);
    TypeInto(c, 'A');
    Settle;
    AssertTrue('the popover stays open', p.Showing);
    AssertPassive('in a popover', win, c);
    c.CloseUp;
    p.Hide;
    Settle;
  finally
    Unwatch;
    FCombos.Remove(c);
    c.Free;
    p.Free;
    panel.Free;
  end;
end;

procedure TComboSuggestActivation628Test.TestOverAStayOnTopForm;
var top: TForm; c: TTyComboBox;
begin
  top := TForm.CreateNew(nil);
  try
    top.FormStyle := fsStayOnTop;
    top.SetBounds(-3500, -3500, 300, 200);
    c := NewCombo(top);
    top.Show;
    Settle;
    TakeActive(top, c);
    TypeInto(c, 'A');
    Settle;
    AssertPassive('over a stay-on-top form', top, c);
    AssertTrue('the list is in the topmost band',
      (Windows.GetWindowLong(PopupOf(c).Handle, GWL_EXSTYLE) and WS_EX_TOPMOST) <> 0);
    c.CloseUp;
    Settle;
  finally
    Unwatch;
    FCombos.Remove(c);
    c.Free;
    top.Free;
  end;
end;

procedure TComboSuggestActivation628Test.InModal(Data: PtrInt);
begin
  try
    try
      FModalFailure := '';
      TakeActive(FDialog, FDialogCombo);
      TypeInto(FDialogCombo, 'A');
      Settle;
      AssertPassive('in a modal dialog', FDialog, FDialogCombo);
    except
      on E: Exception do FModalFailure := E.Message;
    end;
  finally
    Unwatch;
    FDialogCombo.CloseUp;
    FDialog.ModalResult := mrOk;
  end;
end;

procedure TComboSuggestActivation628Test.TestInAModalDialog;
begin
  FDialog := TForm.CreateNew(nil);
  try
    FDialog.SetBounds(-3500, -3500, 300, 200);
    FDialog.PopupMode := pmExplicit;
    FDialog.PopupParent := FForm;
    FDialogCombo := NewCombo(FDialog);
    FModalFailure := 'the dialog never ran its test';
    Forms.Application.QueueAsyncCall(@InModal, 0);
    FDialog.ShowModal;
    Settle;
    if FModalFailure <> '' then Fail(FModalFailure);
  finally
    FCombos.Remove(FDialogCombo);
    FreeAndNil(FDialogCombo);
    FreeAndNil(FDialog);
  end;
end;

{ ---- #789 ---- }

function TComboSuggestActivation628Test.Typed(AOwner: TCustomForm; AParent: TWinControl): TTyComboBox;
begin
  Result := NewCombo(AParent);
  TakeActive(AOwner, Result);
  TypeInto(Result, 'A');
  Settle;
  AssertPassive('setup', AOwner, Result);
  AssertStays('setup', Result);
  FLog := '';
end;

procedure TComboSuggestActivation628Test.AssertCloses(const AMsg: string; C: TTyComboBox);
var i: Integer;
begin
  for i := 1 to 100 do
    if C.DroppedDown then Settle;
  AssertFalse(AMsg + ': the list is closed', C.DroppedDown or Windows.IsWindowVisible(PopupOf(C).Handle));
  for i := 1 to 4 do Settle;
  AssertEquals(AMsg + ': OnCloseUp', 1, Length(FLog) - Length(StringReplace(FLog, 'closeup ', 'closeup', [rfReplaceAll])));
end;

procedure TComboSuggestActivation628Test.AssertStays(const AMsg: string; C: TTyComboBox);
var i: Integer;
begin
  for i := 1 to 8 do Settle;   // longer than the list goes with the combo box after a letter
  AssertTrue(AMsg + ': the list is open', C.DroppedDown and Windows.IsWindowVisible(PopupOf(C).Handle));
  AssertEquals(AMsg + ': OnCloseUp', 0, Pos('closeup', FLog));
end;

procedure TComboSuggestActivation628Test.TestGoingToAnotherFormClosesTheList;
var c: TTyComboBox; other: TForm;
begin
  other := TForm.CreateNew(nil);
  try
    other.SetBounds(-3500, -3500, 200, 100);
    c := Typed(FForm, FForm);
    other.Show;
    Settle;
    Windows.SetActiveWindow(other.Handle);
    AssertCloses('another form', c);
    AssertEquals('the text stays', 'A', c.Text);
    // back again, and on
    TakeActive(FForm, c);
    TypeInto(c, 'p');
    Settle;
    AssertPassive('typing goes on', FForm, c);
    AssertStays('and', c);
    FLog := '';
    ClickAt(other, 20, 20);   // its press alone, as from a window that takes no activation
    AssertCloses('a press on another form', c);
  finally
    other.Free;
  end;
end;

procedure TComboSuggestActivation628Test.TestLeavingTheApplicationClosesTheList;
var c: TTyComboBox;
begin
  Forms.Application.IntfAppActivate;   // it need not have the foreground here
  try
    c := Typed(FForm, FForm);
    Forms.Application.IntfAppDeactivate;   // what the widgetset calls
    AssertCloses('another application', c);
  finally
    Forms.Application.IntfAppActivate;
  end;
end;

procedure TComboSuggestActivation628Test.TestAPressAnywhereElseClosesTheList;
var c: TTyComboBox; lab: TTyLabel; panel: TTyPanel; i: Integer;
const Msgs: array[0..3] of UINT = (WM_LBUTTONDOWN, WM_RBUTTONDOWN, WM_MBUTTONDOWN, WM_NCLBUTTONDOWN);
begin
  lab := TTyLabel.Create(nil);
  panel := TTyPanel.Create(nil);
  try
    lab.Parent := FForm;
    lab.SetBounds(10, 100, 60, 20);
    panel.Parent := FForm;
    panel.SetBounds(10, 140, 60, 40);
    panel.OnMouseDown := @LogPress;
    for i := 0 to High(Msgs) do
    begin
      c := Typed(FForm, FForm);
      { HTCLIENT for the frame: a press on the caption would start to drag the window }
      Windows.SendMessage(FForm.Handle, Msgs[i], HTCLIENT, MakeLParam(300, 250));
      AssertCloses('on the form, ' + IntToStr(i), c);
      AssertTrue('the field has the focus still', Windows.GetFocus = FieldOf(c).Handle);
      FCombos.Remove(c);
      Unwatch;
      c.Free;
    end;
    c := Typed(FForm, FForm);
    ClickAt(FForm, 20, 110);
    AssertCloses('on a label', c);
    Unwatch;
    FCombos.Remove(c);
    c.Free;
    c := Typed(FForm, FForm);
    ClickAt(panel, 5, 5);
    AssertCloses('on a panel', c);
    AssertEquals('which has its press first', 'press closeup ', FLog);
  finally
    lab.Free;
    panel.Free;
  end;
end;

procedure TComboSuggestActivation628Test.TestAPressOnTheComboBoxIsItsOwn;
var c: TTyComboBox;
begin
  c := Typed(FForm, FForm);
  ClickAt(FieldOf(c), FieldOf(c).Width - 3, 3);   // the caret after the text
  AssertStays('in the field', c);
  TypeInto(c, 'p');
  Settle;
  AssertPassive('typing goes on', FForm, c);
  Windows.SendMessage(FForm.Handle, WM_MOUSEMOVE, 0, MakeLParam(300, 250));
  AssertStays('and the pointer may go over the form', c);
  { closed by the press, the list would open again with the click }
  Windows.SendMessage(c.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(c.Width - 5, c.Height div 2));
  AssertStays('on the arrow, until the button comes up', c);
  Windows.SendMessage(c.Handle, WM_LBUTTONUP, 0, MakeLParam(c.Width - 5, c.Height div 2));
end;

procedure TComboSuggestActivation628Test.TestTheListDoesNotStayWithoutItsForm;
var c: TTyComboBox; own, other: TForm; way: Integer;
const Ways: array[0..6] of string = ('hidden', 'minimized', 'minimized by the system',
  'moved sideways', 'moved down', 'the combo box on another form', 'under a dialog of the system');
begin
  for way := 0 to High(Ways) do
  begin
    own := TForm.CreateNew(nil);
    other := TForm.CreateNew(nil);
    c := nil;
    { minimized with another form there, Windows says something of it that closes the list }
    FForm.Visible := not (way in [1, 2]);
    try
      other.SetBounds(-3500, -3500, 300, 200);
      if way = 5 then other.Show;   // in the same place: the combo box is there on either
      own.SetBounds(-3500, -3500, 300, 200);
      own.Show;
      Settle;
      c := Typed(own, own);
      case way of
        0: own.Hide;
        1:
          begin   // at once: the list still goes with a combo box that moves
            TypeInto(c, 'p');
            own.WindowState := wsMinimized;
          end;
        2: Windows.ShowWindow(own.Handle, SW_SHOWMINNOACTIVE);
        3: own.Left := own.Left + 1;
        4: own.Top := own.Top + 1;
        5: c.Parent := other;
        6: Windows.EnableWindow(own.Handle, False);   // MessageBox and the file dialogs do this
      end;
      AssertCloses(Ways[way], c);
    finally
      Unwatch;
      FCombos.Remove(c);
      c.Free;
      own.Free;
      other.Free;
      FForm.Visible := True;
    end;
  end;
end;

{ The form stays, and the place of the combo box on it changes. }
procedure TComboSuggestActivation628Test.TestTheListDoesNotStayWhereTheComboBoxWas;
var c: TTyComboBox; box: TScrollBox; inner: TTyPanel; page: TForm; way: Integer;
const Ways: array[0..3] of string = ('moved on its form', 'the panel moved', 'scrolled',
  'on a form in a form that moved');
begin
  for way := 0 to High(Ways) do
  begin
    c := nil;
    page := TForm.CreateNew(nil);
    box := TScrollBox.Create(nil);
    try
      box.SetBounds(0, 0, 300, 100);
      box.Parent := FForm;
      inner := TTyPanel.Create(box);
      inner.SetBounds(0, 0, 250, 400);
      inner.Parent := box;
      if way = 3 then
      begin
        page.BorderStyle := bsNone;
        page.SetBounds(0, 0, 200, 80);
        page.Parent := inner;
        page.Visible := True;
        c := Typed(FForm, page);
      end
      else
        c := Typed(FForm, inner);
      case way of
        0: c.Top := c.Top + 9;
        1: inner.Left := 9;
        2: box.VertScrollBar.Position := 9;
        3: page.Left := 9;
      end;
      AssertCloses(Ways[way], c);
    finally
      Unwatch;
      FCombos.Remove(c);
      c.Free;
      page.Free;
      box.Free;
    end;
  end;
end;

procedure TComboSuggestActivation628Test.MoveTheForm(Sender: TObject);
begin
  FOwner.Left := FOwner.Left + 7;
end;

{ A monitor where the forms of these tests are: a list is not put outside the one there is. }
function WideMonitor(const AAnchorScreen: TRect): TRect;
begin
  Result := Types.Rect(-10000, -10000, 10000, 10000);
end;

{ OnChange comes after the list is there. }
procedure TComboSuggestActivation628Test.TestTheListGoesWithAFormThatTypingMoves;
var c: TTyComboBox; own: TForm; i: Integer;
begin
  own := TForm.CreateNew(nil);
  c := nil;
  TyPopupWorkArea := @WideMonitor;
  try
    own.SetBounds(-3500, -3500, 300, 200);
    own.Show;
    Settle;
    c := NewCombo(own);
    c.Items.Add('Appendix');
    TakeActive(own, c);
    c.OnChange := @MoveTheForm;
    for i := 1 to 3 do   // the first letter opens it, the others find it open
    begin
      if i = 1 then TypeInto(c, 'A') else TypeInto(c, 'p');
      AssertStays('typing goes on', c);
      AssertEquals('the form moves', -3500 + 7 * i, own.Left);
      AssertEquals('and the list with it', c.ClientToScreen(Types.Point(0, 0)).X, PopupOf(c).Left);
    end;
    { and as long as it moves, as a popover does that slides in }
    TypeInto(c, 'e');
    for i := 1 to 20 do
    begin
      own.Left := own.Left + 3;
      Forms.Application.ProcessMessages;
      Sleep(25);
    end;
    AssertStays('a form that slides', c);
    AssertEquals('the list where it comes to rest', c.ClientToScreen(Types.Point(0, 0)).X,
      PopupOf(c).Left);
    own.Left := own.Left + 7;
    AssertCloses('moved by something else', c);
  finally
    TyPopupWorkArea := @TyMonitorWorkArea;
    Unwatch;
    FCombos.Remove(c);
    c.Free;
    own.Free;
  end;
end;

{ Put in its place again it would be drawn again as well: only where the combo box has moved. }
procedure TComboSuggestActivation628Test.TestAListWhoseComboBoxRestsIsLeftAlone;
var c: TTyComboBox; x: Integer;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  TypeInto(c, 'A');
  Forms.Application.ProcessMessages;   // what the opening left to do
  x := PopupOf(c).Left + 5;
  PopupOf(c).Left := x;
  AssertStays('looked at', c);
  AssertEquals('and not moved', x, PopupOf(c).Left);
end;

procedure TComboSuggestActivation628Test.TestTheListStaysWhileItsFormGrows;
var c: TTyComboBox; own: TForm;
begin
  own := TForm.CreateNew(nil);
  c := nil;
  try
    own.SetBounds(-3500, -3500, 300, 200);
    own.Show;
    Settle;
    c := Typed(own, own);
    own.Height := 260;   // room for what was found, say
    own.Width := 340;
    AssertStays('a larger form', c);
    TypeInto(c, 'p');
    AssertStays('typing goes on', c);
  finally
    Unwatch;
    FCombos.Remove(c);
    c.Free;
    own.Free;
  end;
end;

procedure TComboSuggestActivation628Test.TestGoingFromAPopoverClosesTheList;
var
  p: TTyPopover;
  panel: TWinControl;
  c: TTyComboBox;
  way: Integer;
begin
  for way := 0 to 1 do
  begin
    c := nil;
    panel := TWinControl.Create(nil);
    p := TTyPopover.Create(nil);
    try
      panel.Parent := FForm;
      panel.SetBounds(10, 50, 200, 60);
      panel.Visible := False;
      c := NewCombo(panel);
      p.Content := panel;
      p.AnimationOptions.FadeEffect := False;
      p.AnimationOptions.MoveEffect := False;
      p.ShowAt(Types.Rect(FForm.Left + 20, FForm.Top + 60, FForm.Left + 120, FForm.Top + 84));
      Settle;
      TakeActive(GetParentForm(panel), c);
      TypeInto(c, 'A');
      AssertStays('in the popover', c);
      AssertTrue('which stays, too', p.Showing);
      Unwatch;
      FLog := '';
      if way = 0 then Windows.SetActiveWindow(FForm.Handle) else p.Hide;
      AssertCloses('out of the popover, ' + IntToStr(way), c);
      AssertFalse('the popover is closed', p.Showing);
    finally
      Unwatch;
      FCombos.Remove(c);
      c.Free;
      p.Free;
      panel.Free;
    end;
  end;
end;

procedure TComboSuggestActivation628Test.InModal789(Data: PtrInt);
begin
  try
    try
      FModalFailure := '';
      AssertCloses('under a dialog', FDialogCombo);
    except
      on E: Exception do FModalFailure := E.Message;
    end;
  finally
    FDialog.ModalResult := mrOk;
  end;
end;

procedure TComboSuggestActivation628Test.TestADialogClosesTheList;
begin
  FDialogCombo := Typed(FForm, FForm);
  FDialog := TForm.CreateNew(nil);
  try
    FDialog.SetBounds(-3500, -3500, 300, 200);
    FDialog.PopupMode := pmExplicit;
    FDialog.PopupParent := FForm;
    FModalFailure := 'the dialog never ran its test';
    Forms.Application.QueueAsyncCall(@InModal789, 0);
    FDialog.ShowModal;
    Settle;
    if FModalFailure <> '' then Fail(FModalFailure);
  finally
    FreeAndNil(FDialog);
  end;
end;

{ On other widgetsets the window of the list has the activation as it shows, and after a press on it. }
procedure TComboSuggestActivation628Test.TestTheListsOwnWindowIsNotElsewhere;
var c: TTyComboBox;
begin
  c := Typed(FForm, FForm);
  Windows.SetActiveWindow(PopupOf(c).Handle);
  Settle;
  AssertSame('setup: the list has the activation', PopupOf(c), Screen.ActiveCustomForm);
  AssertStays('the list itself', c);
  Windows.SetActiveWindow(FForm.Handle);
  Settle;
  AssertSame('setup: the form has it again', FForm, Screen.ActiveCustomForm);
  AssertStays('and back', c);
end;

{ That one has the activation, and goes when it loses it, whatever else is done to it. }
procedure TComboSuggestActivation628Test.TestTheArrowsListIsNotWatched;
var c: TTyComboBox;
begin
  c := Typed(FForm, FForm);
  PressIn(c, VK_ESCAPE);
  AssertCloses('Escape', c);
  FLog := '';
  c.DropDown;
  Settle;
  Windows.SendMessage(FForm.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(300, 250));
  Windows.SendMessage(FForm.Handle, WM_LBUTTONUP, 0, MakeLParam(300, 250));
  AssertStays('the arrow''s list', c);
  Windows.SetActiveWindow(FForm.Handle);
  AssertCloses('and it goes with the activation', c);
end;

var
  Ticks789: Integer;

{ Counts what the timers of this thread send. }
function CountTicks789(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;
begin
  if (ACode = HC_ACTION) and (AWParam = PM_REMOVE) and (PMsg(ALParam)^.message = WM_TIMER) then
    Inc(Ticks789);
  Result := Windows.CallNextHookEx(0, ACode, AWParam, ALParam);
end;

{ The timers that go off in eight looks of the watching one, which is 400 ms. }
function TicksNow: Integer;
var
  hook: HHOOK;
  t0: QWord;
begin
  Ticks789 := 0;
  hook := Windows.SetWindowsHookEx(WH_GETMESSAGE, @CountTicks789, 0, Windows.GetCurrentThreadId);
  t0 := GetTickCount64;
  repeat
    Forms.Application.ProcessMessages;
    Sleep(5);
  until GetTickCount64 - t0 > 400;
  Windows.UnhookWindowsHookEx(hook);
  Result := Ticks789;
end;

procedure TComboSuggestActivation628Test.TestTheWatchingEndsWithTheList;
var c: TTyComboBox; before, open, after, i: Integer;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  before := TicksNow;   // the caret's
  TypeInto(c, 'A');
  Settle;
  AssertPassive('setup', FForm, c);
  open := 0;
  for i := 1 to 8 do   // a busy machine may send none for a while
    if open < before + 3 then open := TicksNow;
  AssertTrue(Format('setup: a timer looks while the list is open (%d, %d)', [before, open]),
    open >= before + 3);
  PressIn(c, VK_ESCAPE);
  AssertFalse('closed', c.DroppedDown);
  after := TicksNow;
  AssertTrue(Format('and not when it is closed (%d, %d, %d)', [before, open, after]),
    after <= before + 1);
end;

{ Qt does so, on a press outside, and says nothing of it. }
procedure TComboSuggestActivation628Test.TestAListItsWidgetsetHidesIsClosed;
var c: TTyComboBox; before, after: Integer;
begin
  c := NewCombo(FForm);
  TakeActive(FForm, c);
  before := TicksNow;
  TypeInto(c, 'A');
  Settle;
  AssertPassive('setup', FForm, c);
  FLog := '';
  PopupOf(c).Hide;
  AssertCloses('hidden', c);
  after := TicksNow;
  AssertTrue(Format('nothing goes on looking (%d, %d)', [before, after]), after <= before + 1);
  AssertTrue('the list is a tab stop again, for the arrow', c.PopupList.TabStop);
  FLog := '';
  TypeInto(c, 'p');
  AssertStays('and it opens again', c);
end;

{ The same, and a letter that no item has comes before the next look at the list. }
procedure TComboSuggestActivation628Test.TestAHiddenListClosesOnceWhenNothingMatches;
var c: TTyComboBox;
begin
  c := Typed(FForm, FForm);
  FLog := '';
  PopupOf(c).Hide;
  TypeInto(c, 'z');
  AssertCloses('nothing matches', c);
  AssertTrue('the list is a tab stop again, for the arrow', c.PopupList.TabStop);
end;

{ The press asks for a close, and before it comes the list is closed and opened again. }
procedure TComboSuggestActivation628Test.TestACloseThatIsLateLeavesTheNextListOpen;
var c: TTyComboBox; r: TRect;
begin
  c := Typed(FForm, FForm);
  Windows.SendMessage(FForm.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(300, 250));
  c.CloseUp;
  FLog := '';
  TypeInto(c, 'p');
  AssertTrue('setup: open again', c.DroppedDown);
  { what is to come for the new list still comes: it is put in its place once more }
  r := PopupOf(c).BoundsRect;
  PopupOf(c).SetBounds(r.Left + 5, r.Top + 5, 50, 50);
  AssertStays('the next list', c);
  AssertTrue('in its place', Types.EqualRect(r, PopupOf(c).BoundsRect));
end;

procedure TComboSuggestActivation628Test.TestAComboBoxThatIsFreedWithItsListOpen;
var c: TTyComboBox; other: TForm; i: Integer;
begin
  other := TForm.CreateNew(nil);
  try
    other.SetBounds(-3500, -3500, 200, 100);
    other.Show;
    Settle;
    c := Typed(FForm, FForm);
    Unwatch;
    FCombos.Remove(c);
    c.Free;
    for i := 1 to 4 do Settle;
    ClickAt(FForm, 300, 250);
    Windows.SetActiveWindow(other.Handle);
    Forms.Application.IntfAppActivate;
    Forms.Application.IntfAppDeactivate;
    Forms.Application.IntfAppActivate;
    Settle;
    { and with the close under way }
    c := Typed(FForm, FForm);
    ClickAt(FForm, 300, 250);
    Unwatch;
    FCombos.Remove(c);
    c.Free;
    Settle;
    AssertEquals('nothing more is heard', 0, Pos('closeup', FLog));
  finally
    other.Free;
  end;
end;
{$ENDIF}

initialization
  RegisterTest(TComboAutoCompleteTest);
  RegisterTest(TComboAutoDropDownTest);
  {$IFDEF LCLWin32}
  RegisterTest(TComboSuggestActivation628Test);
  {$ENDIF}
{$IFDEF LCLWin32}
finalization
  FreeAndNil(Suggest628Form);
{$ENDIF}
end.
