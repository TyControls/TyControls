unit test.memo.longline;
{ #804: one long line with WordWrap. Its rows are measured on from the start of each row, not from the
  start of the line, so the line no longer costs the square of its length; the rows and the places
  in them are what they were. }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Controls, StdCtrls, LCLType, LazUTF8, fpcunit, testregistry,
  tyControls.Types, tyControls.Memo;
type
  TLongLineMemo = class(TTyMemo)
  public
    { What a paint asks for: the scroll bars, the rows. }
    procedure Settle;
    function Rows: TTyVisualRowArray;
    function Room: Integer;
    procedure TypeText(const S: string);
    function PrefixMeasured: Int64;
    function PrefixAt(const ALine: string; ACol: Integer): Integer;
    { How wide the columns are when they are drawn by themselves. }
    function Drawn(const ALine: string; AFrom, ATo: Integer): Integer;
    function EveryWidth(const ALine: string): TTyIntArray;
  end;

  TMemoLongLineTest = class(TTestCase)
  private
    FMemo: TLongLineMemo;
    procedure Load(ALines: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ALongLineIsWrappedInStepWithItsLength;
    procedure TypingAtTheStartOfALongLine;
    procedure ClicksAndSelectionsInALongLine;
    procedure TheRowsOfLongLinesAreAsWideAsTheyFit;
    procedure LettersThatMoveTogetherAreMeasuredTogether;
  end;

implementation

procedure TLongLineMemo.Settle;
begin
  UpdateScrollBar;
  EnsureVisualRows(Font.PixelsPerInch);
end;

function TLongLineMemo.Rows: TTyVisualRowArray;
begin
  EnsureVisualRows(Font.PixelsPerInch);
  Result := Copy(RowsFor(ContentWidthFor(Font.PixelsPerInch), Font.PixelsPerInch));
end;

function TLongLineMemo.Room: Integer;
begin
  Result := ContentWidthFor(Font.PixelsPerInch);
end;

procedure TLongLineMemo.TypeText(const S: string);
var
  i: Integer;
begin
  for i := 1 to Length(S) do
  begin
    InjectChar(S[i]);
    Settle;   // painted after every character
  end;
end;

function TLongLineMemo.PrefixMeasured: Int64;
begin
  Result := FPrefixMeasured;
end;

function TLongLineMemo.PrefixAt(const ALine: string; ACol: Integer): Integer;
begin
  Result := PrefixWidthAt(ALine, ACol, Font.PixelsPerInch);
end;

function TLongLineMemo.EveryWidth(const ALine: string): TTyIntArray;
begin
  Result := MeasureLineWidths(ALine, Font.PixelsPerInch);
end;

function TLongLineMemo.Drawn(const ALine: string; AFrom, ATo: Integer): Integer;
begin
  Result := MeasureLineTotalWidth(UTF8Copy(ALine, AFrom + 1, ATo - AFrom), Font.PixelsPerInch);
end;

procedure TMemoLongLineTest.SetUp;
begin
  FMemo := TLongLineMemo.Create(nil);
end;

procedure TMemoLongLineTest.TearDown;
begin
  FreeAndNil(FMemo);
end;

procedure TMemoLongLineTest.Load(ALines: Integer);
var
  i: Integer;
begin
  FMemo.SetBounds(0, 0, 400, 300);
  FMemo.ScrollBars := ssAutoBoth;
  FMemo.WordWrap := True;
  FMemo.Lines.BeginUpdate;
  for i := 0 to ALines - 1 do FMemo.Lines.Add(Format('%.6d one line of the text, %d', [i, i * 13]));
  FMemo.Lines.EndUpdate;
  FMemo.Settle;
end;

{ words, numbers and Chinese, no two parts alike }
function LongLine(ALength: Integer; ASeed: Cardinal): string;
var
  i, n: Integer;
  was: Cardinal;
begin
  was := RandSeed;
  RandSeed := ASeed;
  Result := '';
  n := 0;
  while n < ALength do
    case Random(6) of
      0..3:
        begin
          for i := 1 to 1 + Random(9) do begin Result := Result + Chr(Ord('a') + Random(26)); Inc(n); end;
          Result := Result + ' '; Inc(n);
        end;
      4: begin Result := Result + IntToStr(Random(100000)) + ', '; n := UTF8Length(Result); end;
    else
      for i := 1 to 1 + Random(7) do begin Result := Result + UnicodeToUTF8($4E00 + Random(5000)); Inc(n); end;
    end;
  Result := UTF8Copy(Result, 1, ALength);
  RandSeed := was;
end;

{ the first place after AFrom where a row may end: after the spaces that follow a word, or
  beside a Chinese character }
function NextBreak(const S: string; AFrom: Integer): Integer;
var
  n: Integer;

  function Cjk(ACol: Integer): Boolean;
  begin
    Result := Length(UTF8Copy(S, ACol + 1, 1)) > 1;
  end;

  function Word(ACol: Integer): Boolean;
  begin
    Result := not Cjk(ACol) and (UTF8Copy(S, ACol + 1, 1)[1] in ['a'..'z', '0'..'9']);
  end;

begin
  n := UTF8Length(S);
  Result := AFrom;
  if Cjk(Result) then Exit(Result + 1);
  while (Result < n) and Word(Result) do Inc(Result);
  if (Result < n) and Cjk(Result) then Exit;
  while (Result < n) and not Word(Result) and not Cjk(Result) do Inc(Result);
end;

procedure TMemoLongLineTest.ALongLineIsWrappedInStepWithItsLength;
var
  was: Int64;
begin
  Load(10);
  was := FMemo.PrefixMeasured;
  FMemo.Lines[5] := LongLine(6000, 1);
  FMemo.Settle;
  AssertTrue(Format('%d characters measured for a line of 6,000', [FMemo.PrefixMeasured - was]),
    FMemo.PrefixMeasured - was < 6 * 6000);
  was := FMemo.PrefixMeasured;
  FMemo.Width := 330;
  FMemo.Settle;
  AssertTrue(Format('and %d in a narrower memo', [FMemo.PrefixMeasured - was]),
    FMemo.PrefixMeasured - was < 6 * 6000);
end;

procedure TMemoLongLineTest.TypingAtTheStartOfALongLine;
var
  was: Int64;
  other: TLongLineMemo;
  want, got: TTyVisualRowArray;
  i: Integer;
begin
  Load(10);
  FMemo.Lines[5] := LongLine(6000, 2);
  FMemo.SetCaret(5, 3);
  FMemo.Settle;
  was := FMemo.PrefixMeasured;
  FMemo.TypeText('x');
  AssertTrue(Format('%d characters measured', [FMemo.PrefixMeasured - was]), FMemo.PrefixMeasured - was < 6 * 6000);
  { the same rows as in a memo that was given the text just now }
  other := TLongLineMemo.Create(nil);
  try
    other.SetBounds(0, 0, 400, 300);
    other.ScrollBars := FMemo.ScrollBars;
    other.WordWrap := True;
    other.Lines.Assign(FMemo.Lines);
    other.Settle;
    want := other.Rows;
    got := FMemo.Rows;
    AssertEquals('as many rows', Length(want), Length(got));
    for i := 0 to High(want) do
      AssertTrue(Format('row %d', [i]), (want[i].Line = got[i].Line) and (want[i].StartCol = got[i].StartCol)
        and (want[i].EndCol = got[i].EndCol));
  finally
    other.Free;
  end;
end;

procedure TMemoLongLineTest.ClicksAndSelectionsInALongLine;
var
  s: string;
  r: TTyVisualRowArray;
  i, c, k: Integer;
  was: Int64;
begin
  Load(10);
  s := LongLine(6000, 3);
  FMemo.Lines[5] := s;
  FMemo.Settle;
  r := FMemo.Rows;
  k := High(r);
  while r[k].Line <> 5 do Dec(k);
  was := FMemo.PrefixMeasured;
  { the last rows of it }
  for i := k - 3 to k do
    for c := r[i].StartCol to r[i].EndCol do
      AssertEquals(Format('row %d, column %d', [i, c - r[i].StartCol]), FMemo.Drawn(s, r[i].StartCol, c),
        FMemo.PrefixAt(s, c) - FMemo.PrefixAt(s, r[i].StartCol));
  AssertTrue(Format('%d characters measured', [FMemo.PrefixMeasured - was]),
    FMemo.PrefixMeasured - was < 4 * 200 * 200);
end;

procedure TMemoLongLineTest.LettersThatMoveTogetherAreMeasuredTogether;
var
  other: TLongLineMemo;
  s: string;
  w: TTyIntArray;
  r: TTyVisualRowArray;
  i, c, differ: Integer;
begin
  { in one word without a break, which is cut anywhere: between an A and a V as well }
  s := '';
  for i := 1 to 120 do s := s + 'WAVEToAVYoP' + Chr(Ord('a') + i mod 26);
  other := TLongLineMemo.Create(nil);
  try
    other.StyleOverride := 'font-family: Arial; font-size: 15px';
    FMemo.StyleOverride := other.StyleOverride;
    w := other.EveryWidth(s);
    differ := 0;
    for i := 1 to High(w) do
      if w[i] - w[i - 1] <> other.Drawn(s, i - 1, i) then Inc(differ);
    AssertTrue('setup: there are such letters', differ > 50);
    Load(6);
    for i := 0 to 4 do
    begin
      FMemo.Width := 100 + i * 23;
      FMemo.Lines[3] := '';
      FMemo.Lines[3] := s;
      FMemo.Settle;
      r := FMemo.Rows;
      for c := 0 to High(r) do
      begin
        if r[c].Line <> 3 then Continue;
        AssertEquals(Format('width %d, the start of row %d', [FMemo.Width, c]), w[r[c].StartCol],
          FMemo.PrefixAt(s, r[c].StartCol));
        AssertEquals('in the row', w[(r[c].StartCol + r[c].EndCol) div 2],
          FMemo.PrefixAt(s, (r[c].StartCol + r[c].EndCol) div 2));
      end;
    end;
  finally
    other.Free;
  end;
end;

procedure TMemoLongLineTest.TheRowsOfLongLinesAreAsWideAsTheyFit;
var
  s, what: string;
  r: TTyVisualRowArray;
  i, seed, w: Integer;
begin
  { what a wrap is, said of what is drawn: no row is wider than the room, and the word or the
    character that begins the next one would not have fitted }
  Load(6);
  for seed := 10 to 15 do
  begin
    s := LongLine(1500, seed);
    FMemo.Width := 260 + seed * 17;
    FMemo.Lines[2] := s;
    FMemo.Settle;
    r := FMemo.Rows;
    w := FMemo.Room;
    for i := 0 to High(r) - 1 do
    begin
      if r[i].Line <> 2 then Continue;
      what := Format('seed %d, row %d, %d to %d', [seed, i, r[i].StartCol, r[i].EndCol]);
      AssertTrue(what + ' fits', FMemo.Drawn(s, r[i].StartCol, r[i].EndCol) <= w);
      if r[i + 1].Line = 2 then
      begin
        AssertEquals(what + ': no gap', r[i].EndCol, r[i + 1].StartCol);
        AssertTrue(what + ' could not take the next row up to its first break',
          FMemo.Drawn(s, r[i].StartCol, NextBreak(s, r[i + 1].StartCol)) > w);
      end;
    end;
  end;
end;

initialization
  RegisterTest(TMemoLongLineTest);
end.
