unit test.richedit.vcl;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, TypInfo, fpcunit, testregistry, Graphics, LCLType, Forms,
  BGRABitmap, BGRABitmapTypes, tyControls.Controller, tyControls.RichEdit.Model,
  tyControls.RichEdit.Text, tyControls.RichEdit.Layout, tyControls.RichEdit,
  tyControls.RichEdit.Commands, tyControls.Print.RichEdit, tyControls.StrConsts,
  test.richedit.edit;

type
  TTyRichVclTest = class(TTestCase)
  private
    C: TTyStyleController;
    R: TEditProbe;
    procedure Option(const AName: string; AValue: Integer);
    procedure Load(const ARtf: RawByteString);
    function Paint: TBGRABitmap;
    procedure Intercept(Sender: TObject; var AHandled: Boolean);
    procedure CheckWord(Sender: TObject; const AWord: string; var AMisspelled: Boolean);
    procedure Hook(const AName: string; AMethod: TMethod);
  private
    // the clipboard handlers' calls, and how deep a handler that calls the default may go
    FPasteCalls, FCopyCalls: Integer;
    procedure PasteAsText(Sender: TObject; var AHandled: Boolean);
    procedure CopyThrough(Sender: TObject; var AHandled: Boolean);
    procedure PasteCopies(Sender: TObject; var AHandled: Boolean);
    procedure CountCopy(Sender: TObject; var AHandled: Boolean);
  private
    // the spelling handlers: the words asked (each once, in order), the word flagged
    FWords: TStringList;
    FBadWord: string;
    FSpellCalls, FCaught, FPages: Integer;
    FPage: TBGRABitmap;
    procedure CollectWord(Sender: TObject; const AWord: string; var AMisspelled: Boolean);
    procedure FlagWord(Sender: TObject; const AWord: string; var AMisspelled: Boolean);
    procedure RaiseOnWord(Sender: TObject; const AWord: string; var AMisspelled: Boolean);
    procedure CatchException(Sender: TObject; E: Exception);
    procedure KeepPage(ANumber: Integer; APage: TBGRABitmap);
    function WordsAsked(const AText: string): string;
    function PaintFlagging(const AWord: string): TBGRABitmap;
    function PaintKept: TBGRABitmap;
  private
    // OnProtectChange: the calls, the last stretch asked, the answer given
    FProtectAsks: Integer;
    FProtectStart, FProtectLen: TTyRichPos;
    FAllowProtect: Boolean;
    procedure AnswerProtect(Sender: TObject; AStart, ALength: TTyRichPos; var AAllow: Boolean);
    procedure FreedInADoor(ADoor: Integer);
  public
    procedure FreeTheControl;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure LengthCountsCharactersAfterReplacement;
    procedure TooLongRichPasteKeepsSelectionAndHistory;
    procedure ReturnCanBelongToTheForm;
    procedure SelectionMayDisappearWithoutLosingTheRange;
    procedure SpaceTurnsTypedUrlIntoAField;
    procedure ProtectedRunBlocksEditsButCanBeCopied;
    procedure HiddenAndShiftedRunsKeepTheirPositions;
    procedure ClipboardEventsCanTakeOver;
    procedure SpellingOnlyChangesThePaint;
    procedure CharacterAttributesRoundTripAndUnprotect;
    procedure ProtectedMatchesStayAndDoNotBlockOtherReplacements;
    procedure ProtectedFormattingAndTableInsertion;
    procedure PlainUrlsAndPunctuation;
    procedure URLBetweenChinesePunctuationMarks;
    procedure TypingAtAHiddenBoundaryStaysVisible;
    procedure AHiddenRunHasOneCaretStop;
    procedure EnterKeyDoesNotDeleteAnOverLimitSelection;
    procedure PasteHandlerCanAskForPlainText;
    procedure CopyHandlerCanCallTheDefault;
    procedure PasteHandlerThatCopiesFiresOnCopy;
    procedure SpellingWordsAreDictionaryWords;
    procedure OnlyTheMisspelledWordIsMarked;
    procedure PrintingDrawsNoSpellingMarks;
    procedure ARaisingSpellCheckLetsThePaintFinish;
    procedure SpellingChangedAsksAgain;
    procedure TheSpellingTokenColoursTheMark;
    procedure ProtectChangeLetsOneEditThrough;
    procedure ProtectChangeCanRefuse;
    procedure ProtectChangeAsksForACommitAndAMove;
    procedure ProtectChangeIsNotAskedForCode;
    procedure CtrlEnterInsertsALineWithoutWantReturns;
    procedure DefAttributesRefusalNamesWhatItRefuses;
    procedure HideSelectionKeepsTheHighlightWhileFocused;
    procedure ProtectedEdgesRefuseEveryDoor;
    procedure MaxLengthCountsACommitADropAndASurrogatePair;
    procedure AutoURLDetectWithReadOnlyAndAfterALink;
    procedure ProtectAnswerDoesNotOutliveAFailedCut;
    procedure ADragMoveBetweenProtectedRunsAsksOnce;
    procedure AutoURLDetectNeverAsksOnProtectChange;
    procedure ADoorTouchesNothingOfAControlItsHandlerFreed;
    procedure AStaleAllowIsNotReusedByTheUserEditDoor;
  end;

implementation

procedure TTyRichVclTest.SetUp;
begin
  C := TTyStyleController.Create(nil);
  R := TEditProbe.Create(nil);
  R.Controller := C;
  R.Font.PixelsPerInch := 96;
  R.SetBounds(0, 0, 400, 180);
  R.UpdateView;
end;

procedure TTyRichVclTest.TearDown;
begin
  R.Free;
  C.Free;
  FWords.Free;
  FPage.Free;
end;

procedure TTyRichVclTest.Option(const AName: string; AValue: Integer);
begin
  AssertTrue(AName + ' available on forms', IsPublishedProp(R, AName));
  SetOrdProp(R, AName, AValue);
end;

procedure TTyRichVclTest.Hook(const AName: string; AMethod: TMethod);
begin
  AssertTrue(AName + ' available on forms', IsPublishedProp(R, AName));
  SetMethodProp(R, AName, AMethod);
end;

procedure TTyRichVclTest.Load(const ARtf: RawByteString);
var
  st: TStringStream;
begin
  st := TStringStream.Create(ARtf);
  try
    R.LoadFromStream(st, rfRtf);
    R.FinishLoading;
    R.UpdateView;
  finally
    st.Free;
  end;
end;

function TTyRichVclTest.Paint: TBGRABitmap;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.SetSize(R.Width, R.Height);
    R.PaintPart(bmp.Canvas, Rect(0, 0, R.Width, R.Height), False);
    Result := R.Surf.Duplicate as TBGRABitmap;
  finally
    bmp.Free;
  end;
end;

procedure TTyRichVclTest.LengthCountsCharactersAfterReplacement;
begin
  R.Lines.Text := 'ab';
  Option('MaxLength', 2);
  R.SelStart := 1;
  R.SelLength := 1;
  R.Key8(#$E4#$B8#$AD);
  R.Key8('x');
  AssertEquals('a'#$E4#$B8#$AD, R.Lines[0]);
  AssertEquals(1, R.Document.UndoDepth);
  R.Undo;
  AssertEquals('ab', R.Lines[0]);
end;

procedure TTyRichVclTest.TooLongRichPasteKeepsSelectionAndHistory;
begin
  R.Lines.Text := 'abc';
  R.SelStart := 1;
  R.SelLength := 1;
  R.ClipRtf := '{\rtf1 \b XY}';
  Option('MaxLength', 3);
  R.PasteFromClipboard;
  AssertEquals('abc', R.Lines[0]);
  AssertEquals('b', R.SelText);
  AssertEquals(0, R.Document.UndoDepth);
  AssertEquals(1, R.Refused);
end;

procedure TTyRichVclTest.ReturnCanBelongToTheForm;
begin
  R.Lines.Text := 'first';
  Option('WantReturns', 0);
  R.Press(VK_RETURN, []);
  AssertEquals(1, R.Lines.Count);
  Option('WantReturns', 1);
  R.Press(VK_RETURN, []);
  AssertEquals(2, R.Lines.Count);
end;

function SamePixels(A, B: TBGRABitmap): Boolean;
var
  y: Integer;
begin
  Result := False;
  if (A.Width <> B.Width) or (A.Height <> B.Height) then Exit;
  for y := 0 to A.Height - 1 do
    if not CompareMem(A.ScanLine[y], B.ScanLine[y], A.Width * SizeOf(TBGRAPixel)) then Exit;
  Result := True;
end;

procedure TTyRichVclTest.SelectionMayDisappearWithoutLosingTheRange;
var
  before, after: TBGRABitmap;
begin
  R.Lines.Text := 'word';
  R.SelectAll;
  before := Paint;
  try
    Option('HideSelection', 1);
    after := Paint;
    try
      AssertFalse('unfocused highlight removed', SamePixels(before, after));
      AssertEquals('word', R.SelText);
    finally
      after.Free;
    end;
  finally
    before.Free;
  end;
end;

procedure TTyRichVclTest.SpaceTurnsTypedUrlIntoAField;
const
  URL = 'https://example.org';
var
  i: Integer;
  s, n: TTyRichPos;
  target: string;
begin
  Option('AutoURLDetect', 1);
  for i := 1 to Length(URL) do R.Key8(URL[i]);
  R.Key8('.');
  R.Key8(' ');
  R.SelStart := 3;
  AssertTrue('clickable', R.LinkAtSelection(s, n, target));
  AssertEquals(URL, target);
  R.SelectAll;
  R.CopyToClipboard;
  AssertEquals(URL + '. ', R.ClipText);
  AssertTrue(Pos('HYPERLINK', R.ClipRtf) > 0);
  R.Undo;
  AssertEquals(URL + '.', R.Lines[0]);
end;

procedure TTyRichVclTest.ProtectedRunBlocksEditsButCanBeCopied;
begin
  Load('{\rtf1 a{\protect bc}d}');
  R.SelStart := 2;
  R.Key8('X');
  AssertEquals('abcd', R.Lines[0]);
  R.SelStart := 1;
  R.SelLength := 2;
  R.CutToClipboard;
  AssertEquals('abcd', R.Lines[0]);
  AssertEquals(0, R.ClipWrites);
  R.CopyToClipboard;
  AssertEquals('bc', R.ClipText);
  AssertTrue(Pos('\protect', R.ClipRtf) > 0);
end;

{ AWord ('\v') as a control word of its own: not the start of a longer one (\viewkind4 is in
  every header), nor with a number (\v0 turns it off). }
function HasControlWord(const ARtf, AWord: string): Boolean;
var
  i, k: Integer;
begin
  Result := False;
  i := Pos(AWord, ARtf);
  while i > 0 do
  begin
    k := i + Length(AWord);
    if (k > Length(ARtf)) or not (ARtf[k] in ['a'..'z', 'A'..'Z', '0'..'9']) then Exit(True);
    i := Pos(AWord, ARtf, k);
  end;
end;

procedure TTyRichVclTest.HiddenAndShiftedRunsKeepTheirPositions;
var
  p: TTyParaLayout;
  i, up, down: Integer;
begin
  Load('{\rtf1 A{\v hidden}{\up6 B}{\dn6 C}}');
  AssertEquals('AhiddenBC', R.Lines[0]);
  p := R.Layouter.LayoutPara(R.Document, 0, 300, 96, 1);
  try
    up := 0;
    down := 0;
    for i := 0 to p.FragmentCount - 1 do
      with p.Fragments[i] do
        case First of
          1..6: AssertEquals('no advance', 0, Width);
          7: up := Shift;
          8: down := Shift;
        end;
    AssertEquals(-4, up);
    AssertEquals(4, down);
  finally
    p.Release;
  end;
  R.SelectAll;
  R.CopyToClipboard;
  AssertTrue('hidden written ' + R.ClipRtf, HasControlWord(R.ClipRtf, '\v'));
  AssertTrue(Pos('\up6', R.ClipRtf) > 0);
  AssertTrue(Pos('\dn6', R.ClipRtf) > 0);
end;

procedure TTyRichVclTest.Intercept(Sender: TObject; var AHandled: Boolean);
begin
  AHandled := True;
end;

procedure TTyRichVclTest.ClipboardEventsCanTakeOver;
type
  TIntercept = procedure(Sender: TObject; var AHandled: Boolean) of object;
begin
  R.Lines.Text := 'abc';
  R.SelectAll;
  R.ClipText := 'new';
  Hook('OnCopy', TMethod(TIntercept(@Intercept)));
  Hook('OnCut', TMethod(TIntercept(@Intercept)));
  Hook('OnPaste', TMethod(TIntercept(@Intercept)));
  R.CopyToClipboard;
  R.CutToClipboard;
  R.PasteFromClipboard;
  AssertEquals(0, R.ClipWrites);
  AssertEquals(0, R.TextReads);
  AssertEquals('abc', R.Lines[0]);
end;

procedure TTyRichVclTest.CheckWord(Sender: TObject; const AWord: string; var AMisspelled: Boolean);
begin
  AMisspelled := AWord = 'bad';
end;

procedure TTyRichVclTest.SpellingOnlyChangesThePaint;
type
  TCheck = procedure(Sender: TObject; const AWord: string; var AMisspelled: Boolean) of object;
var
  before, after: TBGRABitmap;
begin
  R.Lines.Text := 'good bad.';
  before := Paint;
  try
    Hook('OnSpellCheck', TMethod(TCheck(@CheckWord)));
    after := Paint;
    try
      AssertFalse('underline', SamePixels(before, after));
      AssertEquals(0, R.Document.UndoDepth);
      R.SelectAll;
      R.CopyToClipboard;
      AssertEquals(0, Pos('\ul', R.ClipRtf));
    finally
      after.Free;
    end;
  finally
    before.Free;
  end;
end;

procedure TTyRichVclTest.CharacterAttributesRoundTripAndUnprotect;
var
  rtf: RawByteString;
begin
  R.Lines.Text := 'abc';
  R.SelStart := 1;
  R.SelLength := 1;
  R.SelAttributes.Offset := 55;
  AssertEquals('nearest RTF half-point', 60, R.SelAttributes.Offset);
  R.SelAttributes.Offset := -50;
  AssertEquals('set offset', -50, R.SelAttributes.Offset);
  R.SelAttributes.Hidden := True;
  AssertTrue('hidden on assignment', R.SelAttributes.Hidden);
  AssertEquals('selection of one', 1, R.SelLength);
  R.SelAttributes.&Protected := True;
  AssertTrue('protected on assignment', R.SelAttributes.&Protected);
  R.SelectAll;
  R.CopyToClipboard;
  rtf := R.ClipRtf;
  AssertTrue('exported protection ' + rtf, Pos('\protect', rtf) > 0);
  AssertTrue('exported hiding ' + rtf, HasControlWord(rtf, '\v'));
  AssertTrue('twips to half-points ' + rtf, Pos('\dn5 ', rtf) > 0);
  Load(rtf);
  R.SelStart := 1;
  R.SelLength := 1;
  AssertTrue('hidden on load ' + rtf, R.SelAttributes.Hidden);
  AssertTrue('protected on load ' + rtf, R.SelAttributes.&Protected);
  AssertEquals(-50, R.SelAttributes.Offset);
  R.SelAttributes.&Protected := False;
  R.SelAttributes.Hidden := False;
  R.Key8('z');
  AssertEquals('azc', R.Lines[0]);
  R.Undo;
  AssertEquals('abc', R.Lines[0]);
end;

procedure TTyRichVclTest.ProtectedMatchesStayAndDoNotBlockOtherReplacements;
var
  skipped: Integer;
begin
  Load('{\rtf1 abc {\protect abc} abc}');
  AssertEquals(2, R.ReplaceAll('abc', 'x', [], skipped));
  AssertEquals(1, skipped);
  AssertEquals('x abc x', R.Lines[0]);
  R.Undo;
  AssertEquals('abc abc abc', R.Lines[0]);
end;

procedure TTyRichVclTest.ProtectedFormattingAndTableInsertion;
var
  f: TTyCharFormat;
begin
  Load('{\rtf1 a{\protect bc}d}');
  R.SelStart := 1;
  R.SelLength := 2;
  AssertFalse('cut disabled', R.CanCut);
  f := TyDefaultCharFormat;
  f.Style := [fsBold];
  AssertFalse('toolbar does not change protected text', R.ApplyCharacterFormat([cffBold], f));
  R.SelLength := 0;
  R.SelStart := 2;
  AssertFalse('no table inside protection', R.InsertTable(2, 2));
  AssertEquals('abcd', R.Lines[0]);
  R.SelStart := 3;
  R.Key8('!');
  AssertEquals('abc!d', R.Lines[0]);
  R.SelStart := 3;
  R.SelLength := 1;
  AssertFalse('new text outside', R.SelAttributes.&Protected);
end;

procedure TTyRichVclTest.PlainUrlsAndPunctuation;
var
  s, n: TTyRichPos;
  target: string;
begin
  R.Lines.Text := 'see www.example.org';
  R.SelStart := R.Document.Text.Length;
  R.Key8(' ');
  R.SelStart := 8;
  AssertFalse('default', R.LinkAtSelection(s, n, target));
  R.AutoURLDetect := True;
  R.SelStart := R.Document.Text.Length - 1;
  R.Press(VK_RETURN, []);
  R.SelStart := 8;
  AssertTrue(R.LinkAtSelection(s, n, target));
  AssertEquals('https://www.example.org', target);
  R.Undo;
  AssertEquals('see www.example.org ', R.Lines[0]);
end;

procedure TTyRichVclTest.URLBetweenChinesePunctuationMarks;
const
  URL = 'https://example.org/path';
  Prefix = #$E7#$9C#$8B#$EF#$BC#$9A; // U+770B U+FF1A
  Stop = #$E3#$80#$82;                // U+3002
var
  first, n: TTyRichPos;
  target: string;
begin
  R.AutoURLDetect := True;
  R.Lines.Text := Prefix + URL + Stop;
  R.SelStart := R.Document.Text.Length;
  R.Key8(' ');
  R.SelStart := 6;
  AssertTrue('URL next to full-width punctuation', R.LinkAtSelection(first, n, target));
  AssertEquals(URL, target);
  R.SelectAll;
  AssertEquals(Prefix + URL + Stop + ' ', R.SelText);
end;

procedure TTyRichVclTest.TypingAtAHiddenBoundaryStaysVisible;
begin
  Load('{\rtf1 a{\v secret}}');
  R.SelStart := 7;
  R.Key8('!');
  R.SelStart := 7;
  R.SelLength := 1;
  AssertEquals('!', R.SelText);
  AssertFalse('a typed character is visible after a hidden run', R.SelAttributes.Hidden);
  R.SelLength := 0;
  R.SelStart := 0;
  R.SelAttributes.Hidden := True;
  R.Key8('x');
  R.SelStart := 0;
  R.SelLength := 1;
  AssertTrue('an explicit typing format wins', R.SelAttributes.Hidden);
end;

procedure TTyRichVclTest.AHiddenRunHasOneCaretStop;
begin
  Load('{\rtf1 a{\v\fs180 xyz}b}');
  R.SelStart := 0;
  R.Press(VK_RIGHT, []);
  R.Press(VK_RIGHT, []);
  AssertEquals('skip hidden', 5, R.SelStart);
  R.Press(VK_LEFT, []);
  R.Key8('!');
  AssertFalse('visible character', R.SelAttributes.Hidden);
end;

procedure TTyRichVclTest.EnterKeyDoesNotDeleteAnOverLimitSelection;
begin
  R.MaxLength := 2;
  R.Lines.Text := 'abcd';
  R.SelStart := 2;
  R.Press(VK_RETURN, []);
  AssertEquals('no growth', 1, R.Lines.Count);
  R.SelLength := 2;
  R.Key8('x');
  AssertEquals('shrink', 'abx', R.Lines[0]);
  R.Undo;
  AssertEquals('restore', 'abcd', R.Lines[0]);
end;

{ A handler of OnPaste that pastes as plain text through the control's own paste: the call
  from inside it is the default (OnPaste is not fired again), and it reads the text. The
  handler stops calling after three entries, so a control that fires the event again shows
  the count instead of overflowing the stack. }
procedure TTyRichVclTest.PasteAsText(Sender: TObject; var AHandled: Boolean);
begin
  Inc(FPasteCalls);
  AHandled := True;
  if FPasteCalls < 4 then R.PasteFromClipboard(rpaText);
end;

procedure TTyRichVclTest.CopyThrough(Sender: TObject; var AHandled: Boolean);
begin
  Inc(FCopyCalls);
  AHandled := True;
  if FCopyCalls < 4 then R.CopyToClipboard;
end;

procedure TTyRichVclTest.PasteCopies(Sender: TObject; var AHandled: Boolean);
begin
  Inc(FPasteCalls);
  AHandled := True;
  R.CopyToClipboard;
end;

procedure TTyRichVclTest.CountCopy(Sender: TObject; var AHandled: Boolean);
begin
  Inc(FCopyCalls);
end;

procedure TTyRichVclTest.PasteHandlerCanAskForPlainText;
begin
  R.Lines.Text := '';
  R.ClipRtf := '{\rtf1 \b XY}';
  R.ClipText := 'XY';
  R.OnPaste := @PasteAsText;
  R.PasteFromClipboard;
  AssertEquals('the handler entered once', 1, FPasteCalls);
  AssertEquals('pasted', 'XY', R.Lines[0]);
  AssertEquals('as text: the text read', 1, R.TextReads);
  AssertEquals('as text: no RTF read', 0, R.RtfReads);
  R.SelStart := 0;
  R.SelLength := 1;
  AssertFalse('as text: not bold', fsBold in R.SelAttributes.Style);
  AssertEquals('one step', 1, R.Document.UndoDepth);
end;

procedure TTyRichVclTest.CopyHandlerCanCallTheDefault;
begin
  R.Lines.Text := 'abc';
  R.SelectAll;
  R.OnCopy := @CopyThrough;
  R.CopyToClipboard;
  AssertEquals('the handler entered once', 1, FCopyCalls);
  AssertEquals('the control''s copy', 1, R.ClipWrites);
  AssertEquals('abc', R.ClipText);
  AssertTrue('with its RTF', Pos('abc', R.ClipRtf) > 0);
end;

procedure TTyRichVclTest.PasteHandlerThatCopiesFiresOnCopy;
begin
  R.Lines.Text := 'abc';
  R.SelectAll;
  R.OnPaste := @PasteCopies;
  R.OnCopy := @CountCopy;
  R.PasteFromClipboard;
  AssertEquals('OnPaste once', 1, FPasteCalls);
  AssertEquals('OnCopy fired from the paste handler', 1, FCopyCalls);
  AssertEquals('copied', 'abc', R.ClipText);
  AssertEquals('nothing pasted', 'abc', R.Lines[0]);
end;

procedure TTyRichVclTest.CollectWord(Sender: TObject; const AWord: string;
  var AMisspelled: Boolean);
begin
  Inc(FSpellCalls);
  if FWords.IndexOf(AWord) < 0 then FWords.Add(AWord);
  AMisspelled := False;
end;

procedure TTyRichVclTest.FlagWord(Sender: TObject; const AWord: string; var AMisspelled: Boolean);
begin
  Inc(FSpellCalls);
  AMisspelled := AWord = FBadWord;
end;

procedure TTyRichVclTest.RaiseOnWord(Sender: TObject; const AWord: string;
  var AMisspelled: Boolean);
begin
  Inc(FSpellCalls);
  raise Exception.Create('the dictionary failed');
end;

procedure TTyRichVclTest.CatchException(Sender: TObject; E: Exception);
begin
  Inc(FCaught);
end;

procedure TTyRichVclTest.KeepPage(ANumber: Integer; APage: TBGRABitmap);
begin
  Inc(FPages);
  if ANumber = 1 then
  begin
    FreeAndNil(FPage);
    FPage := APage.Duplicate as TBGRABitmap;
  end;
end;

// the words OnSpellCheck is asked for AText, each once, in order, joined by '|'
function TTyRichVclTest.WordsAsked(const AText: string): string;
var
  pic: TBGRABitmap;
  i: Integer;
begin
  if FWords = nil then
  begin
    FWords := TStringList.Create;
    FWords.CaseSensitive := True;
  end;
  FWords.Clear;
  R.OnSpellCheck := nil;
  R.Lines.Text := AText;
  R.OnSpellCheck := @CollectWord;
  pic := Paint;
  pic.Free;
  Result := '';
  for i := 0 to FWords.Count - 1 do
  begin
    if i > 0 then Result := Result + '|';
    Result := Result + FWords[i];
  end;
end;

// a window's paint: the kept surface, only what was marked dirty drawn again
function TTyRichVclTest.PaintKept: TBGRABitmap;
var
  bmp: TBitmap;
begin
  bmp := TBitmap.Create;
  try
    bmp.SetSize(R.Width, R.Height);
    R.PaintPart(bmp.Canvas, Rect(0, 0, R.Width, R.Height), True);
    Result := R.Surf.Duplicate as TBGRABitmap;
  finally
    bmp.Free;
  end;
end;

function TTyRichVclTest.PaintFlagging(const AWord: string): TBGRABitmap;
begin
  FBadWord := AWord;
  R.OnSpellCheck := nil;
  R.OnSpellCheck := @FlagWord;
  Result := Paint;
end;

// the first and last column where A and B differ (-1, -1: none)
procedure DiffColumns(A, B: TBGRABitmap; out ALeft, ARight: Integer);
var
  x, y: Integer;
begin
  ALeft := -1;
  ARight := -1;
  for y := 0 to A.Height - 1 do
    for x := 0 to A.Width - 1 do
      if A.GetPixel(x, y) <> B.GetPixel(x, y) then
      begin
        if (ALeft < 0) or (x < ALeft) then ALeft := x;
        if x > ARight then ARight := x;
      end;
end;

function HasColour(A: TBGRABitmap; ARed, AGreen, ABlue: Byte): Boolean;
var
  x, y: Integer;
  c: TBGRAPixel;
begin
  for y := 0 to A.Height - 1 do
    for x := 0 to A.Width - 1 do
    begin
      c := A.GetPixel(x, y);
      if (c.red = ARed) and (c.green = AGreen) and (c.blue = ABlue) then Exit(True);
    end;
  Result := False;
end;

const
  Apos = #$E2#$80#$99;                                  // U+2019
  NiHao = #$E4#$BD#$A0#$E5#$A5#$BD;                     // U+4F60 U+597D
  ShiJie = #$E4#$B8#$96#$E7#$95#$8C;                    // U+4E16 U+754C
  FullComma = #$EF#$BC#$8C;                             // U+FF0C
  IdeoStop = #$E3#$80#$82;                              // U+3002
  // U+0645 U+06CC U+200C U+062E U+0648 U+0627 U+0647 U+0645: a Persian word with a ZWNJ
  Persian = #$D9#$85#$DB#$8C#$E2#$80#$8C#$D8#$AE#$D9#$88#$D8#$A7#$D9#$87#$D9#$85;

{ The words a dictionary can check: an apostrophe between letters stays in the word, the
  punctuation of the scripts without spaces ends one, and such a script's run between its
  punctuation is one word. }
procedure TTyRichVclTest.SpellingWordsAreDictionaryWords;
begin
  AssertEquals('It|isn''t|here|' + NiHao + '|' + ShiJie + '|don''t',
    WordsAsked('It isn''t here. ' + NiHao + FullComma + ShiJie + IdeoStop + ' don''t'));
  AssertEquals('I' + Apos + 'm|dogs|ok', WordsAsked('I' + Apos + 'm dogs'' ok'));
  AssertEquals('ok|' + NiHao, WordsAsked('ok' + NiHao));
  AssertEquals('quoted', WordsAsked('''quoted'''));
  // joiners, the Catalan middle dot and the soft hyphen are inside a word
  AssertEquals('col' + #$C2#$B7 + 'lecci' + #$C3#$B3, WordsAsked('col' + #$C2#$B7 + 'lecci' + #$C3#$B3));
  AssertEquals(Persian, WordsAsked(Persian));
  AssertEquals('Wort' + #$C2#$AD + 'trennung', WordsAsked('Wort' + #$C2#$AD + 'trennung'));
  AssertEquals('a' + #$E2#$81#$A0 + 'b', WordsAsked('a' + #$E2#$81#$A0 + 'b'));
end;

procedure TTyRichVclTest.OnlyTheMisspelledWordIsMarked;
var
  plain, none, bad, good: TBGRABitmap;
  l1, r1, l2, r2: Integer;
begin
  R.Lines.Text := 'good bad';
  plain := Paint;
  none := PaintFlagging('zzz');
  bad := PaintFlagging('bad');
  good := PaintFlagging('good');
  try
    AssertTrue('no word flagged: nothing drawn', SamePixels(plain, none));
    DiffColumns(none, bad, l1, r1);
    DiffColumns(none, good, l2, r2);
    AssertTrue('a mark for "bad"', l1 >= 0);
    AssertTrue('a mark for "good"', l2 >= 0);
    AssertTrue(Format('the marks apart: good %d..%d, bad %d..%d', [l2, r2, l1, r1]), r2 < l1);
  finally
    plain.Free;
    none.Free;
    bad.Free;
    good.Free;
  end;
end;

procedure TTyRichVclTest.PrintingDrawsNoSpellingMarks;
var
  plain: TBGRABitmap;
begin
  R.Lines.Text := 'bad bad';
  TyRichRenderPages(R, 320, 150, 96, @KeepPage);
  AssertTrue('a page', FPage <> nil);
  plain := FPage;
  FPage := nil;
  try
    FBadWord := 'bad';
    R.OnSpellCheck := @FlagWord;
    TyRichRenderPages(R, 320, 150, 96, @KeepPage);
    AssertEquals('not asked when printing', 0, FSpellCalls);
    AssertTrue('the same page', SamePixels(plain, FPage));
  finally
    plain.Free;
  end;
end;

{ A handler that raises: the paint finishes without marks, the failure is reported once
  through the application from a queued call after the paint (never from inside it), and the
  handler is not asked again until SpellingChanged. }
type
  // the application's queue of calls, run without pumping any message
  TAppQueueAccess = class(TApplication)
  end;

procedure TTyRichVclTest.ARaisingSpellCheckLetsThePaintFinish;
var
  old: TExceptionEvent;
  pic: TBGRABitmap;
  posts: Integer;
begin
  R.Lines.Text := 'one two';
  old := Application.OnException;
  Application.OnException := @CatchException;
  try
    R.OnSpellCheck := @RaiseOnWord;
    posts := R.Posts;
    pic := Paint;
    pic.Free;
    AssertEquals('not reported inside the paint', 0, FCaught);
    AssertEquals('not asked again in that paint', 1, FSpellCalls);
    AssertEquals('the report queued', posts + 1, R.Posts);
    TAppQueueAccess(Application).ProcessAsyncCallQueue;
    AssertEquals('reported once, after the paint', 1, FCaught);
    R.Lines.Text := 'three four';
    pic := Paint;
    pic.Free;
    TAppQueueAccess(Application).ProcessAsyncCallQueue;
    AssertEquals('not asked in later paints', 1, FSpellCalls);
    AssertEquals('reported once only', 1, FCaught);
    R.SpellingChanged;
    pic := Paint;
    pic.Free;
    AssertEquals('asked again after SpellingChanged', 2, FSpellCalls);
    TAppQueueAccess(Application).ProcessAsyncCallQueue;
    AssertEquals('reported again', 2, FCaught);
  finally
    Application.OnException := old;
  end;
end;

procedure TTyRichVclTest.SpellingChangedAsksAgain;
var
  first, again: TBGRABitmap;
  n: Integer;
begin
  R.Lines.Text := 'good bad';
  FBadWord := 'bad';
  R.OnSpellCheck := @FlagWord;
  first := PaintKept;
  try
    n := FSpellCalls;
    AssertTrue('asked', n > 0);
    // the dictionary changes: "good" is the misspelled word now
    FBadWord := 'good';
    PaintKept.Free;
    AssertEquals('the kept surface asks nothing', n, FSpellCalls);
    R.SpellingChanged;
    again := PaintKept;
    try
      AssertTrue('asked again', FSpellCalls > n);
      AssertFalse('the marks moved', SamePixels(first, again));
    finally
      again.Free;
    end;
  finally
    first.Free;
  end;
end;

procedure TTyRichVclTest.TheSpellingTokenColoursTheMark;
var
  def, own, themed: TBGRABitmap;
begin
  R.Lines.Text := 'bad';
  def := PaintFlagging('bad');
  R.StyleOverride := '--richedit-spelling: #00C000;';
  own := PaintFlagging('bad');
  R.StyleOverride := '--richedit-spelling: #00C000; --richedit-colors: theme;';
  themed := PaintFlagging('bad');
  try
    AssertFalse('the default is not the override', HasColour(def, 0, $C0, 0));
    AssertTrue('the token''s colour, document look', HasColour(own, 0, $C0, 0));
    AssertTrue('the token''s colour, theme look', HasColour(themed, 0, $C0, 0));
  finally
    def.Free;
    own.Free;
    themed.Free;
  end;
end;

procedure TTyRichVclTest.AnswerProtect(Sender: TObject; AStart, ALength: TTyRichPos;
  var AAllow: Boolean);
begin
  Inc(FProtectAsks);
  FProtectStart := AStart;
  FProtectLen := ALength;
  AAllow := FAllowProtect;
end;

procedure TTyRichVclTest.ProtectChangeLetsOneEditThrough;
begin
  Load('{\rtf1 a{\protect bc}d}');
  Hook('OnProtectChange', TMethod(TTyRichProtectChangeEvent(@AnswerProtect)));
  FAllowProtect := True;
  R.SelStart := 2;
  R.Key8('X');
  AssertEquals('let through', 'abXcd', R.Lines[0]);
  AssertEquals('asked once', 1, FProtectAsks);
  AssertEquals('the insert''s place', 2, FProtectStart);
  AssertEquals('an insert', 0, FProtectLen);
  AssertEquals('one step', 1, R.Document.UndoDepth);
  AssertEquals('not refused', 0, R.Refused);
  R.SelStart := 1;
  R.SelLength := 1;
  AssertTrue('the rest stays protected', R.SelAttributes.&Protected);
  R.SelStart := 2;
  AssertTrue('typed inside: protected too', R.SelAttributes.&Protected);
  // the next edit is asked again: Backspace after the c
  R.SelLength := 0;
  R.SelStart := 4;
  R.Press(VK_BACK, []);
  AssertEquals('abXd', R.Lines[0]);
  AssertEquals('asked again', 2, FProtectAsks);
  AssertEquals('the deletion''s start', 3, FProtectStart);
  AssertEquals('the deletion''s length', 1, FProtectLen);
  R.Undo;
  AssertEquals('abXcd', R.Lines[0]);
  R.Undo;
  AssertEquals('one undo step restores', 'abcd', R.Lines[0]);
  R.Redo;
  AssertEquals('abXcd', R.Lines[0]);
  AssertEquals('undo and redo ask nothing', 2, FProtectAsks);
  R.SelStart := 2;
  R.SelLength := 1;
  AssertTrue('restored protected', R.SelAttributes.&Protected);
  // a cut of protected text, let through
  R.SelStart := 1;
  R.SelLength := 3;
  R.CutToClipboard;
  AssertEquals('ad', R.Lines[0]);
  AssertEquals('bXc', R.ClipText);
  AssertEquals('asked once for the cut', 3, FProtectAsks);
  AssertEquals(1, FProtectStart);
  AssertEquals(3, FProtectLen);
end;

procedure TTyRichVclTest.ProtectChangeCanRefuse;
begin
  Load('{\rtf1 a{\protect bc}d}');
  R.OnProtectChange := @AnswerProtect;
  FAllowProtect := False;
  R.SelStart := 2;
  R.Key8('X');
  AssertEquals('refused', 'abcd', R.Lines[0]);
  AssertEquals('asked once', 1, FProtectAsks);
  AssertEquals('told once', 1, R.Refused);
  AssertEquals('no step', 0, R.Document.UndoDepth);
  R.Key8('X');
  AssertEquals('asked again for the next key', 2, FProtectAsks);
  R.ClipText := 'Z';
  R.PasteFromClipboard;
  AssertEquals('paste refused', 'abcd', R.Lines[0]);
  AssertEquals('asked for the paste', 3, FProtectAsks);
  R.SelStart := 1;
  R.SelLength := 2;
  R.Press(VK_DELETE, []);
  AssertEquals('delete refused', 'abcd', R.Lines[0]);
  AssertEquals('asked for the delete', 4, FProtectAsks);
  AssertEquals(1, FProtectStart);
  AssertEquals(2, FProtectLen);
end;

procedure TTyRichVclTest.ProtectChangeAsksForACommitAndAMove;
begin
  Load('{\rtf1 a{\protect bc}d}');
  R.OnProtectChange := @AnswerProtect;
  FAllowProtect := False;
  R.SelStart := 2;
  R.CommitComposition('Q');
  AssertEquals('commit refused', 'abcd', R.Lines[0]);
  AssertEquals('asked for the commit', 1, FProtectAsks);
  AssertFalse('a move out of it refused', R.RunUser(TTyRichMove.Create(1, 2, 4)));
  AssertEquals('abcd', R.Lines[0]);
  AssertEquals('asked for the move', 2, FProtectAsks);
  AssertEquals('the move''s source', 1, FProtectStart);
  AssertEquals(2, FProtectLen);
  FAllowProtect := True;
  AssertTrue('a move let through', R.RunUser(TTyRichMove.Create(1, 2, 4)));
  AssertEquals('adbc', R.Lines[0]);
  AssertEquals('asked once for it', 3, FProtectAsks);
  R.Undo;
  AssertEquals('abcd', R.Lines[0]);
end;

procedure TTyRichVclTest.ProtectChangeIsNotAskedForCode;
var
  raised: Boolean;
begin
  Load('{\rtf1 a{\protect bc}d}');
  R.OnProtectChange := @AnswerProtect;
  FAllowProtect := True;
  R.SelStart := 2;
  raised := False;
  try
    R.SelText := 'Y';
  except
    on ETyRichEdit do raised := True;
  end;
  AssertTrue('code is refused', raised);
  AssertEquals('abcd', R.Lines[0]);
  AssertEquals('not asked for code', 0, FProtectAsks);
end;

{ As the memo of VCL and LCL: with WantReturns False, Enter and Shift+Enter go to the form,
  Ctrl+Enter still inserts a line. }
procedure TTyRichVclTest.CtrlEnterInsertsALineWithoutWantReturns;
begin
  R.Lines.Text := 'first';
  Option('WantReturns', 0);
  R.SelStart := 5;
  R.Press(VK_RETURN, []);
  AssertEquals('Enter: the form''s', 1, R.Lines.Count);
  R.Press(VK_RETURN, [ssShift]);
  AssertEquals('Shift+Enter: the form''s', 1, R.Lines.Count);
  R.Press(VK_RETURN, [ssCtrl]);
  AssertEquals('Ctrl+Enter: a new line', 2, R.Lines.Count);
  AssertEquals('first', R.Lines[0]);
  R.ReadOnly := True;
  R.Press(VK_RETURN, [ssCtrl]);
  AssertEquals('read-only: nothing', 2, R.Lines.Count);
end;

// the message DefAttributes raises for a write it cannot hold ('' when it raised nothing)
function DefRefusal(AEdit: TTyRichEdit; AWhich: Integer): string;
begin
  Result := '';
  try
    case AWhich of
      0: AEdit.DefAttributes.Hidden := True;
      1: AEdit.DefAttributes.&Protected := True;
      2: AEdit.DefAttributes.Offset := 60;
    end;
  except
    on E: ETyRichEdit do Result := E.Message;
  end;
end;

procedure TTyRichVclTest.DefAttributesRefusalNamesWhatItRefuses;
var
  m: string;
begin
  m := DefRefusal(R, 0);
  AssertEquals('hidden refused with the catalogued sentence', rsRichEditDefAttrsRefused, m);
  AssertTrue('names hidden text: ' + m, Pos('hidden', LowerCase(m)) > 0);
  AssertTrue('names protected text: ' + m, Pos('protect', LowerCase(m)) > 0);
  AssertTrue('names raised or lowered text: ' + m, Pos('raised', LowerCase(m)) > 0);
  AssertEquals('protected', rsRichEditDefAttrsRefused, DefRefusal(R, 1));
  AssertEquals('offset', rsRichEditDefAttrsRefused, DefRefusal(R, 2));
end;

procedure TTyRichVclTest.HideSelectionKeepsTheHighlightWhileFocused;
var
  shown, focused, hidden: TBGRABitmap;
begin
  R.Lines.Text := 'word';
  R.SelectAll;
  R.ForceFocus := True;
  shown := Paint;
  Option('HideSelection', 1);
  focused := Paint;
  R.ForceFocus := False;
  hidden := Paint;
  try
    AssertTrue('focused: the highlight as without HideSelection', SamePixels(shown, focused));
    AssertFalse('unfocused: hidden', SamePixels(shown, hidden));
  finally
    shown.Free;
    focused.Free;
    hidden.Free;
  end;
end;

type
  TTextOffer = class(TTyRichDropOffer)
  public
    Text: string;
    function Flavours: TTyRichClipFlavours; override;
    function ReadText: string; override;
  end;

function TTextOffer.Flavours: TTyRichClipFlavours;
begin
  Result := [rcfText];
end;

function TTextOffer.ReadText: string;
begin
  Result := Text;
end;

// a drop of AText from elsewhere at APos
function DropText(AEdit: TEditProbe; APos: TTyRichPos; const AText: string): TTyRichDropEffect;
var
  o: TTextOffer;
  r: TRect;
  x, y: Integer;
begin
  o := TTextOffer.Create;
  try
    o.Text := AText;
    r := AEdit.PositionRect(APos);
    x := r.Left + 1;
    y := (r.Top + r.Bottom) div 2;
    AEdit.DropEnter(o, x, y, []);
    Result := AEdit.DropOn(x, y, []);
  finally
    o.Free;
  end;
end;

{ Protected text without a handler: refused at both edges by the key that would take it, by a
  paste, an input method's commit and a move out of it; the key away from it works. }
procedure TTyRichVclTest.ProtectedEdgesRefuseEveryDoor;
begin
  Load('{\rtf1 a{\protect bc}d}');
  R.SelStart := 1;
  R.Press(VK_DELETE, []);
  AssertEquals('Delete before it', 'abcd', R.Lines[0]);
  AssertEquals(1, R.Refused);
  R.Press(VK_BACK, []);
  AssertEquals('Backspace before it takes the a', 'bcd', R.Lines[0]);
  R.Undo;
  R.SelStart := 3;
  R.Press(VK_BACK, []);
  AssertEquals('Backspace after it', 'abcd', R.Lines[0]);
  AssertEquals(2, R.Refused);
  R.SelStart := 3;
  R.Press(VK_DELETE, []);
  AssertEquals('Delete after it takes the d', 'abc', R.Lines[0]);
  R.Undo;
  R.SelStart := 2;
  R.ClipText := 'Z';
  R.PasteFromClipboard;
  AssertEquals('paste into it', 'abcd', R.Lines[0]);
  AssertEquals(3, R.Refused);
  R.SelStart := 2;
  R.CommitComposition('Q');
  AssertEquals('commit into it', 'abcd', R.Lines[0]);
  AssertEquals(4, R.Refused);
  AssertFalse('a move out of it', R.RunUser(TTyRichMove.Create(1, 2, 4)));
  AssertEquals('abcd', R.Lines[0]);
end;

procedure TTyRichVclTest.MaxLengthCountsACommitADropAndASurrogatePair;
const
  Smile = #$F0#$9F#$98#$80;   // U+1F600: four bytes, one position
var
  p: TBGRABitmap;
begin
  R.Lines.Text := 'ab';
  Option('MaxLength', 3);
  R.SelStart := 2;
  R.CommitComposition('xy');
  AssertEquals('a commit over the limit', 'ab', R.Lines[0]);
  AssertEquals(1, R.Refused);
  R.CommitComposition('x');
  AssertEquals('a commit to the limit', 'abx', R.Lines[0]);
  R.Lines.Text := 'ab';
  R.SelStart := 2;
  R.Key8(Smile);
  AssertEquals('a surrogate pair is one position', 'ab' + Smile, R.Lines[0]);
  AssertEquals(3, R.Document.Text.Length);
  R.Key8(Smile);
  AssertEquals('the next is over', 'ab' + Smile, R.Lines[0]);
  R.Lines.Text := 'ab';
  p := Paint;
  p.Free;
  AssertTrue('a drop over the limit refused', DropText(R, 1, 'xyz') = rdeNone);
  AssertEquals('ab', R.Lines[0]);
  AssertTrue('a drop to the limit', DropText(R, 1, 'x') <> rdeNone);
  AssertEquals('axb', R.Lines[0]);
end;

procedure TTyRichVclTest.AutoURLDetectWithReadOnlyAndAfterALink;
var
  s, n: TTyRichPos;
  target: string;
  i, links: Integer;
  rtf: string;
begin
  R.AutoURLDetect := True;
  R.Lines.Text := 'see https://a.example';
  R.ReadOnly := True;
  R.SelStart := R.Document.Text.Length;
  R.Key8(' ');
  AssertEquals('read-only: nothing typed', 'see https://a.example', R.Lines[0]);
  R.SelStart := 6;
  AssertFalse('read-only: no link', R.LinkAtSelection(s, n, target));
  R.ReadOnly := False;
  R.SelStart := R.Document.Text.Length;
  R.Key8(' ');
  // a second address right after the first link, and a space after it again
  for i := 1 to Length('https://b.example') do R.Key8('https://b.example'[i]);
  R.Key8(' ');
  R.Key8(' ');
  R.SelStart := 6;
  AssertTrue('the first', R.LinkAtSelection(s, n, target));
  AssertEquals('https://a.example', target);
  R.SelStart := R.Document.Text.Length - 4;
  AssertTrue('the second', R.LinkAtSelection(s, n, target));
  AssertEquals('https://b.example', target);
  R.SelectAll;
  R.CopyToClipboard;
  AssertEquals('see https://a.example https://b.example  ', R.ClipText);
  rtf := R.ClipRtf;
  links := 0;
  i := Pos('HYPERLINK', rtf);
  while i > 0 do
  begin
    Inc(links);
    rtf := Copy(rtf, i + 9, MaxInt);
    i := Pos('HYPERLINK', rtf);
  end;
  AssertEquals('two links, none wrapped again', 2, links);
end;

{ An "allow" belongs to the action it was given for: a cut whose clipboard write fails stops
  after its check; the Delete key after it is asked again. }
procedure TTyRichVclTest.ProtectAnswerDoesNotOutliveAFailedCut;
begin
  Load('{\rtf1 a{\protect bc}d}');
  R.OnProtectChange := @AnswerProtect;
  FAllowProtect := True;
  R.SelStart := 1;
  R.SelLength := 2;
  R.FailClip := True;
  try
    R.CutToClipboard;
  except
    on EInvalidOperation do ;
  end;
  R.FailClip := False;
  AssertEquals('the cut stopped', 'abcd', R.Lines[0]);
  AssertEquals('asked for the cut', 1, FProtectAsks);
  R.SelStart := 1;
  R.SelLength := 2;
  R.Press(VK_DELETE, []);
  AssertEquals('asked again for the Delete key', 2, FProtectAsks);
  AssertEquals('ad', R.Lines[0]);
end;

type
  // the control's own selection offered to its drop: a move
  TOwnMoveOffer = class(TTyRichDropOffer)
  public
    Owner: TTyCustomRichEdit;
    From, Len: TTyRichPos;
    function Flavours: TTyRichClipFlavours; override;
    function Source: TTyCustomRichEdit; override;
    function SourceRange(out AFrom, ALen: TTyRichPos): Boolean; override;
    function Allowed: TTyRichDropEffects; override;
  end;

function TOwnMoveOffer.Flavours: TTyRichClipFlavours;
begin
  Result := [rcfText];
end;

function TOwnMoveOffer.Source: TTyCustomRichEdit;
begin
  Result := Owner;
end;

function TOwnMoveOffer.SourceRange(out AFrom, ALen: TTyRichPos): Boolean;
begin
  AFrom := From;
  ALen := Len;
  Result := True;
end;

function TOwnMoveOffer.Allowed: TTyRichDropEffects;
begin
  Result := [rdeCopy, rdeMove];
end;

{ A drag-move out of one protected run into another: one question, for the source stretch. }
procedure TTyRichVclTest.ADragMoveBetweenProtectedRunsAsksOnce;
var
  o: TOwnMoveOffer;
  eff: TTyRichDropEffect;
  r0: TRect;
  x, y: Integer;
  p: TBGRABitmap;
begin
  Load('{\rtf1 a{\protect bc}d{\protect ef}}');
  p := Paint;
  p.Free;
  R.OnProtectChange := @AnswerProtect;
  FAllowProtect := True;
  R.SelStart := 1;
  R.SelLength := 2;
  o := TOwnMoveOffer.Create;
  try
    o.Owner := R;
    o.From := 1;
    o.Len := 2;
    r0 := R.PositionRect(5);
    x := r0.Left + 1;
    y := (r0.Top + r0.Bottom) div 2;
    R.DropEnter(o, x, y, []);
    eff := R.DropOn(x, y, []);
    AssertTrue(Format('moved: effect %d, text %s, asks %d', [Ord(eff), R.Lines[0], FProtectAsks]),
      eff = rdeMove);
  finally
    o.Free;
  end;
  AssertEquals('adebcf', R.Lines[0]);
  AssertEquals('asked once', 1, FProtectAsks);
  AssertEquals('for the source', 1, FProtectStart);
  AssertEquals(2, FProtectLen);
end;

{ The automatic link conversion over a protected address is left out without asking; the
  typed space goes in by the normal rule. }
procedure TTyRichVclTest.AutoURLDetectNeverAsksOnProtectChange;
var
  s, n: TTyRichPos;
  target: string;
begin
  Load('{\rtf1 see {\protect https://a.example}}');
  R.AutoURLDetect := True;
  R.OnProtectChange := @AnswerProtect;
  FAllowProtect := True;
  R.SelStart := R.Document.Text.Length;
  R.Key8(' ');
  AssertEquals('the space typed', 'see https://a.example ', R.Lines[0]);
  AssertEquals('not asked', 0, FProtectAsks);
  R.SelStart := 6;
  AssertFalse('no link', R.LinkAtSelection(s, n, target));
end;

{ ---- a handler that frees the control inside a door ----
  The control's block is kept when it is freed, filled with $11 (a pattern that reads positive,
  unlike the poison of test.richedit.control), so a write into it afterwards shows. }
var
  GKeepOld: TMemoryManager;
  GKeepBlock: Pointer;
  GKept: Boolean;

function KeepFreeMem(P: Pointer): PtrUInt;
begin
  if (P <> nil) and (P = GKeepBlock) then
  begin
    FillChar(P^, GKeepOld.MemSize(P), $11);
    GKept := True;
    Result := 0;
  end
  else
    Result := GKeepOld.FreeMem(P);
end;

function KeepFreeMemSize(P: Pointer; ASize: PtrUInt): PtrUInt;
begin
  Result := KeepFreeMem(P);
end;

type
  TFreeingHandlers = class
  public
    Test: TTyRichVclTest;
    procedure FreeOnClip(Sender: TObject; var AHandled: Boolean);
    procedure FreeOnChange(Sender: TObject);
    procedure FreeOnProtect(Sender: TObject; AStart, ALength: TTyRichPos; var AAllow: Boolean);
  end;

  // the key doors as LCL calls them, the key variables kept
  TKeyDoors = class(TEditProbe)
  end;

procedure TFreeingHandlers.FreeOnProtect(Sender: TObject; AStart, ALength: TTyRichPos;
  var AAllow: Boolean);
begin
  AAllow := True;
  Test.FreeTheControl;
end;

procedure TFreeingHandlers.FreeOnClip(Sender: TObject; var AHandled: Boolean);
begin
  AHandled := True;
  Test.FreeTheControl;
end;

procedure TFreeingHandlers.FreeOnChange(Sender: TObject);
begin
  Test.FreeTheControl;
end;

procedure TTyRichVclTest.FreeTheControl;
begin
  FreeAndNil(R);
end;

{ ADoor's handler frees the control: afterwards nothing of the control's block was written
  (it still reads $11 everywhere). }
procedure TTyRichVclTest.FreedInADoor(ADoor: Integer);
var
  h: TFreeingHandlers;
  mm: TMemoryManager;
  size, i, bad: PtrUInt;
  q: PByte;
  what: string;
  k: TUTF8Char;
  key: Word;
begin
  k := '';
  key := 0;
  if R = nil then
  begin
    R := TEditProbe.Create(nil);
    R.Controller := C;
    R.Font.PixelsPerInch := 96;
    R.SetBounds(0, 0, 400, 180);
    R.UpdateView;
  end;
  h := TFreeingHandlers.Create;
  try
    h.Test := Self;
    R.Lines.Text := 'abc';
    Paint.Free;
    case ADoor of
      0: begin what := 'Cut'; R.SelectAll; R.OnCut := @h.FreeOnClip; end;
      1: begin what := 'a typed key'; R.SelStart := 3; R.OnChange := @h.FreeOnChange; end;
      2: begin what := 'the Delete key'; R.SelStart := 0; R.OnChange := @h.FreeOnChange; end;
      4:
        begin
          what := 'a protected cut''s OnProtectChange';
          Load('{\rtf1 a{\protect bc}d}');
          R.SelStart := 1;
          R.SelLength := 2;
          R.OnProtectChange := @h.FreeOnProtect;
        end;
    else
      begin what := 'a drop'; R.OnChange := @h.FreeOnChange; end;
    end;
    size := R.InstanceSize;
    GKeepBlock := Pointer(R);
    GKept := False;
    GetMemoryManager(GKeepOld);
    mm := GKeepOld;
    mm.FreeMem := @KeepFreeMem;
    mm.FreeMemSize := @KeepFreeMemSize;
    SetMemoryManager(mm);
    try
      case ADoor of
        0, 4: R.CutToClipboard;
        1:
          begin
            k := 'x';
            TKeyDoors(R).UTF8KeyPress(k);
          end;
        2:
          begin
            key := VK_DELETE;
            TKeyDoors(R).KeyDown(key, []);
          end;
      else
        DropText(R, 1, 'x');
      end;
    finally
      SetMemoryManager(GKeepOld);
    end;
    AssertTrue(what + ': the handler freed the control', GKept and (R = nil));
    // a key door whose handler freed the control: the key is taken, LCL goes no further
    if ADoor = 1 then AssertEquals(what + ': the key taken', '', string(k));
    if ADoor = 2 then AssertEquals(what + ': the key taken', 0, key);
    q := GKeepBlock;
    bad := 0;
    for i := 0 to size - 1 do
      if q[i] <> $11 then Inc(bad);
    GKeepOld.FreeMem(GKeepBlock);
    GKeepBlock := nil;
    AssertEquals(what + ': bytes of the freed control written after its handler', 0, bad);
  finally
    h.Free;
  end;
end;

procedure TTyRichVclTest.ADoorTouchesNothingOfAControlItsHandlerFreed;
var
  d: Integer;
begin
  for d := 0 to 4 do FreedInADoor(d);
end;

{ An allow left by a cut that stopped (its clipboard write failed) is not taken by the next
  user edit through RunUserEdit - the door a picture's resize and a table edge's drag go
  through (RunMade with a user's edit). }
procedure TTyRichVclTest.AStaleAllowIsNotReusedByTheUserEditDoor;
begin
  Load('{\rtf1 a{\protect bc}d}');
  R.OnProtectChange := @AnswerProtect;
  FAllowProtect := True;
  R.SelStart := 1;
  R.SelLength := 2;
  R.FailClip := True;
  try
    R.CutToClipboard;
  except
    on EInvalidOperation do ;
  end;
  R.FailClip := False;
  AssertEquals('asked for the cut', 1, FProtectAsks);
  FAllowProtect := False;
  AssertFalse('the edit refused', R.RunUser(TTyRichDelete.Create(1, 2)));
  AssertEquals('asked again', 2, FProtectAsks);
  AssertEquals('abcd', R.Lines[0]);
end;

initialization
  RegisterTest(TTyRichVclTest);
end.
