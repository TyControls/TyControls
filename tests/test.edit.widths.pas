unit test.edit.widths;
{ #803: where the caret can stand is measured when it is asked for, not letter by letter for the
  whole text. The places are what they were: compared with every prefix of the text measured the
  way the field draws it. }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Forms, Controls, Graphics, fpcunit, testregistry, LCLType, LazUTF8,
  BGRABitmap, tyControls.Types, tyControls.Painter, tyControls.Edit;

type
  TWidthEdit = class(TTyEdit)
  public
    function  Reference: TTyIntArray;
    function  EveryPlace: TTyIntArray;
    function  CaretX(AIndex: Integer): Integer;
    function  Start: Integer;
    function  Hit(AX: Integer): Integer;
    procedure Press(AKey: Word);
    function  Measures: Cardinal;
  end;

  TEditWidthsTest = class(TTestCase)
  private
    FForm: TForm;
    E: TWidthEdit;
    procedure CheckAll(const AWhat, AText: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestALongTextIsNotMeasuredLetterByLetter;
    procedure TestTypingInALongTextMeasuresAFewTimes;
    procedure TestAClickInALongTextMeasuresAFewTimes;
    procedure TestTheCaretStandsWhereItStood;
    procedure TestAPasswordIsMeasuredAsItIsShown;
    procedure TestAnotherFontMeasuresAgain;
    procedure TestCentredAndRightAlignedText;
    procedure TestADescendantStillGetsEveryPlace;
  end;

implementation

{ every prefix by itself, as the field used to do }
function TWidthEdit.Reference: TTyIntArray;
var
  b: TBGRABitmap;
  s: TTyStyleSet;
  i, n: Integer;
  t: string;
begin
  s := CurrentStyle;
  t := DisplayText;
  n := UTF8Length(t);
  Result := nil;
  SetLength(Result, n + 1);
  b := TBGRABitmap.Create(1, 1);
  try
    TyConfigureTextFont(b, s.FontName, EffectiveFontSize(s), s.FontWeight, Font.PixelsPerInch);
    Result[0] := 0;
    for i := 1 to n do Result[i] := b.TextSize(UTF8Copy(t, 1, i)).cx;
  finally
    b.Free;
  end;
end;

{ protected, and there since 3.0.0: a control of somebody's own may call it }
function TWidthEdit.EveryPlace: TTyIntArray;
begin
  Result := MeasureCodepointWidths(Font.PixelsPerInch);
end;

function TWidthEdit.CaretX(AIndex: Integer): Integer;
begin
  Result := CaretPixelXAt(AIndex, Font.PixelsPerInch);
end;

function TWidthEdit.Start: Integer;
begin
  Result := TextStartX(Font.PixelsPerInch);
end;

function TWidthEdit.Hit(AX: Integer): Integer;
var
  after: Boolean;
begin
  Result := CaretIndexAtX(AX, after);
end;

procedure TWidthEdit.Press(AKey: Word);
begin
  KeyDown(AKey, []);
end;

function TWidthEdit.Measures: Cardinal;
begin
  Result := WidthMeasures;
end;

procedure TEditWidthsTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 600, 200);
  E := TWidthEdit.Create(FForm);
  E.Parent := FForm;
  E.Font.PixelsPerInch := 96;
  E.SetBounds(10, 10, 300, 28);
end;

procedure TEditWidthsTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function LongText(ALength: Integer): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to ALength div 5 do Result := Result + Chr(Ord('a') + i mod 26) + 'b W' + Chr(Ord('0') + i mod 10);
end;

procedure TEditWidthsTest.TestALongTextIsNotMeasuredLetterByLetter;
var
  was: Cardinal;
begin
  was := E.Measures;
  E.Text := LongText(4000);
  AssertEquals(4000, UTF8Length(E.Text));
  AssertTrue(Format('measured %d times for 4,000 letters', [E.Measures - was]), E.Measures - was <= 4);
end;

procedure TEditWidthsTest.TestTypingInALongTextMeasuresAFewTimes;
var
  was: Cardinal;
  i: Integer;
begin
  E.Text := LongText(4000);
  E.Press(VK_HOME);
  for i := 1 to 5 do E.Press(VK_RIGHT);
  was := E.Measures;
  for i := 1 to 10 do E.SelText := 'x';
  AssertEquals('they went in', 4010, UTF8Length(E.Text));
  AssertTrue(Format('measured %d times for ten letters', [E.Measures - was]), E.Measures - was <= 40);
  was := E.Measures;
  E.Press(VK_END);
  E.Press(VK_LEFT);
  AssertTrue(Format('measured %d times for End and Left', [E.Measures - was]), E.Measures - was <= 4);
end;

procedure TEditWidthsTest.TestAClickInALongTextMeasuresAFewTimes;
var
  was: Cardinal;
begin
  E.Text := LongText(4000);
  E.Press(VK_HOME);
  was := E.Measures;
  E.Hit(150);
  AssertTrue(Format('measured %d times for a click', [E.Measures - was]), E.Measures - was <= 30);
  was := E.Measures;
  E.Hit(150);
  AssertEquals('and not again for the same place', 0, Integer(E.Measures - was));
end;

{ every place the caret can have, and every pixel one can click on }
procedure TEditWidthsTest.CheckAll(const AWhat, AText: string);
var
  w: TTyIntArray;
  i, x, n, want, got: Integer;
begin
  E.Text := AText;
  E.Press(VK_HOME);
  w := E.Reference;
  n := High(w);
  AssertEquals(AWhat, UTF8Length(AText), n);
  for i := n downto 0 do
    AssertEquals(Format('%s: the caret before letter %d', [AWhat, i]), E.Start + w[i], E.CaretX(i));
  E.Text := '';
  E.Text := AText;
  E.Press(VK_HOME);
  for x := E.Start - 3 to E.Start + w[n] + 3 do
  begin
    { the nearest of the places, the one before at the same distance }
    want := 0;
    while (want < n) and (x - E.Start > 0) and (x - E.Start > (w[want] + w[want + 1]) div 2) do Inc(want);
    got := E.Hit(x);
    if got <> want then AssertEquals(Format('%s: a click at %d', [AWhat, x]), want, got);
  end;
end;

procedure TEditWidthsTest.TestTheCaretStandsWhereItStood;
begin
  CheckAll('nothing', '');
  CheckAll('one letter', 'W');
  CheckAll('latin', 'The quick brown fox, AV To fi ffl.');
  CheckAll('chinese', '敏捷的棕色狐狸，跳过了懒狗。');
  CheckAll('both', 'abc 中文 WiW 1,234.5 混排 x');
  CheckAll('accents', 'e'#$CC#$81'e a'#$CC#$88'a nai'#$CC#$88've');
  CheckAll('a tab and spaces', 'a   b'#9'c');
  CheckAll('an emoji', 'ab '#$F0#$9F#$98#$80' cd');
end;

procedure TEditWidthsTest.TestAPasswordIsMeasuredAsItIsShown;
begin
  E.PasswordChar := '*';
  CheckAll('a password', 'WiWiWiWi');
end;

procedure TEditWidthsTest.TestAnotherFontMeasuresAgain;
var
  was: Integer;
begin
  E.Text := 'some text';
  was := E.CaretX(9);
  E.StyleOverride := 'font-size: 22px';
  AssertTrue('wider letters', E.CaretX(9) > was);
  AssertEquals(E.Start + E.Reference[9], E.CaretX(9));
  AssertEquals(E.Start + E.Reference[4], E.CaretX(4));
  E.Font.PixelsPerInch := 144;
  AssertEquals(E.Start + E.Reference[4], E.CaretX(4));
end;

procedure TEditWidthsTest.TestCentredAndRightAlignedText;
var
  w: TTyIntArray;
  room: Integer;
begin
  E.Text := 'short';
  w := E.Reference;
  room := E.Hit(E.Start + w[5]);
  AssertEquals('left', 5, room);
  E.Alignment := taRightJustify;
  AssertEquals('right: its end is at the right edge', 5, E.Hit(E.ClientWidth - 1));
  AssertEquals('and its start where the room ends', 0, E.Hit(E.Start + 2));
end;

procedure TEditWidthsTest.TestADescendantStillGetsEveryPlace;

  procedure Check(const AWhat: string);
  var
    want, got: TTyIntArray;
    i: Integer;
  begin
    want := E.Reference;
    got := E.EveryPlace;
    AssertEquals(AWhat + ': as many', Length(want), Length(got));
    for i := 0 to High(want) do
      AssertEquals(Format('%s: place %d', [AWhat, i]), want[i], got[i]);
  end;

var
  kept, was: TTyIntArray;
begin
  E.Text := '';
  Check('no text');
  E.Text := 'WiW AV 中文 end';
  Check('nothing measured before');
  E.Text := 'WiW AV 中文 and';
  E.Press(VK_HOME);
  E.Hit(E.Start + 30);
  Check('some of it measured before');
  kept := E.EveryPlace;
  was := Copy(kept);
  E.Text := 'AVAVAVAV';
  E.CaretX(3);
  AssertEquals('what was handed out does not change', was[3], kept[3]);
  E.PasswordChar := '*';
  Check('a password');
end;

initialization
  RegisterTest(TEditWidthsTest);
end.
