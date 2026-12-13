unit test.richedit.vcl;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, TypInfo, fpcunit, testregistry, Graphics, LCLType,
  BGRABitmap, BGRABitmapTypes, tyControls.Controller, tyControls.RichEdit.Model,
  tyControls.RichEdit.Text, tyControls.RichEdit.Layout, tyControls.RichEdit, test.richedit.edit;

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
  AssertTrue(Pos('\v', R.ClipRtf) > 0);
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
  AssertTrue('exported hiding ' + rtf, Pos('\v', rtf) > 0);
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

initialization
  RegisterTest(TTyRichVclTest);
end.
