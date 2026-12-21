unit test.css.varlist;
{$mode objfpc}{$H+}

{ TTyCssVarList, the 'name=value' list the theme's custom properties are kept in: it answers
  IndexOfName and Values[] exactly as a plain TStringList does, without comparing the name
  with every entry. }

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyControls.Css.Values;

type
  TTyCssVarListTest = class(TTestCase)
  published
    procedure TestALookupAmongManyNamesComparesNone;
    procedure TestSettingManyValuesComparesNone;
    procedure TestAnswersAsAPlainListDoes;
    procedure TestFirstOfTwoEqualNamesAnswers;
    procedure TestARenamedLineIsFoundUnderItsNewName;
    procedure TestALineWithoutSeparatorIsNoName;
    procedure TestSeparatorChangeIsFollowed;
    procedure TestCaseSensitiveListTellsCaseApart;
    procedure TestNamesOutsidePlainAsciiCompareAsInAPlainList;
    procedure TestThousandsOfNamesAreAllFound;
  end;

implementation

type
  { Counts the name comparisons the list makes: a plain list makes one for every entry it
    passes on the way to the name. }
  TCountingVarList = class(TTyCssVarList)
  public
    Compares: Integer;
    Reads: Integer;   // lines the list fetched from itself
  protected
    function DoCompareText(const s1, s2: string): PtrInt; override;
    function Get(Index: Integer): string; override;
  end;

function TCountingVarList.DoCompareText(const s1, s2: string): PtrInt;
begin
  Inc(Compares);
  Result := inherited DoCompareText(s1, s2);
end;

function TCountingVarList.Get(Index: Integer): string;
begin
  Inc(Reads);
  Result := inherited Get(Index);
end;

procedure TTyCssVarListTest.TestALookupAmongManyNamesComparesNone;
var
  l: TCountingVarList;
  i: Integer;
begin
  l := TCountingVarList.Create;
  try
    for i := 0 to 499 do
      l.Add(Format('token-%d=value %d', [i, i]));
    l.Compares := 0;
    AssertEquals('the first', 0, l.IndexOfName('token-0'));
    AssertEquals('one in the middle', 250, l.IndexOfName('Token-250'));
    AssertEquals('the last', 499, l.IndexOfName('TOKEN-499'));
    AssertEquals('one that is not there', -1, l.IndexOfName('token-500'));
    AssertEquals('its value', 'value 499', l.Values['token-499']);
    AssertEquals('no value for a missing one', '', l.Values['nothing']);
    AssertEquals('names compared with entries', 0, l.Compares);
    { the first question reads the 500 lines once; each later one reads the line it finds }
    l.Reads := 0;
    for i := 0 to 499 do
      AssertEquals(i, l.IndexOfName(Format('token-%d', [i])));
    AssertTrue(Format('500 questions read %d lines', [l.Reads]), l.Reads < 1500);
  finally
    l.Free;
  end;
end;

procedure TTyCssVarListTest.TestSettingManyValuesComparesNone;
var
  l: TCountingVarList;
  i: Integer;
begin
  l := TCountingVarList.Create;
  try
    for i := 0 to 499 do
      l.Values[Format('token-%d', [i])] := 'a';
    for i := 499 downto 0 do
      l.Values[Format('TOKEN-%d', [i])] := 'b';   // replaces, in another spelling
    AssertEquals('names compared with entries', 0, l.Compares);
    { a line added at the end, or rewritten under its name, leaves the index as it is: the
      list is read through a few times as it grows, not once for every line written }
    AssertTrue(Format('1000 writes read %d lines', [l.Reads]), l.Reads < 6000);
    AssertEquals('one line per name', 500, l.Count);
    AssertEquals('the replacement', 'b', l.Values['token-123']);
    AssertEquals('the spelling of the last write', 'TOKEN-123=b', l[123]);
  finally
    l.Free;
  end;
end;

procedure TTyCssVarListTest.TestAnswersAsAPlainListDoes;
const
  { Close together on purpose: spellings of one name, names one character apart, a name that
    is another with a hyphen or an apostrophe, a blank at the end, and names outside ASCII. }
  Names: array[0..21] of string = ('a', 'A', 'ab', 'a-b', 'a''b', 'a_b', 'accent', 'Accent',
    'ACCENT', 'accent ', 'accent-2', '', 'x', 'surface', #$C3#$A9't'#$C3#$A9, #$C3#$89't'#$C3#$A9,
    'tab'#9'bed', 'on-surface',
    { names a locale-aware comparison may take for an ASCII one: the Kelvin sign next to k,
      and ab with a soft hyphen after it }
    'k', #$E2#$84#$AA, 'ab'#$C2#$AD, 'tabbed');
var
  seed: Cardinal;

  function Next(AMax: Integer): Integer;
  begin
    seed := seed * 1103515245 + 12345;
    Result := Integer((seed shr 16) and $7FFF) mod AMax;
  end;

var
  plain: TStringList;
  fast: TTyCssVarList;
  step, op, n, i, k: Integer;
  line: string;
begin
  seed := 20261221;
  plain := TStringList.Create;
  fast := TTyCssVarList.Create;
  try
    for step := 1 to 4000 do
    begin
      op := Next(100);
      n := Next(Length(Names));
      if op < 45 then
      begin
        { the value is empty now and then }
        if Next(8) = 0 then line := '' else line := 'v' + IntToStr(step);
        plain.Values[Names[n]] := line;
        fast.Values[Names[n]] := line;
      end
      else if op < 60 then
      begin
        { Add may give a name a second line, and a line may have no separator at all }
        if Next(6) = 0 then line := Names[n] else line := Names[n] + '=added' + IntToStr(step);
        plain.Add(line);
        fast.Add(line);
      end
      else if (op < 70) and (plain.Count > 0) then
      begin
        i := Next(plain.Count);
        plain.Delete(i);
        fast.Delete(i);
      end
      else if op < 78 then
      begin
        i := Next(plain.Count + 1);
        line := Names[n] + '=inserted' + IntToStr(step);
        plain.Insert(i, line);
        fast.Insert(i, line);
      end
      else if (op < 88) and (plain.Count > 0) then
      begin
        { a line rewritten in place, under the same name or another one }
        i := Next(plain.Count);
        if Next(2) = 0 then line := plain.Names[i] else line := Names[n];
        line := line + '=put' + IntToStr(step);
        plain[i] := line;
        fast[i] := line;
      end
      else if (op < 93) and (plain.Count > 1) then
      begin
        i := Next(plain.Count);
        k := Next(plain.Count);
        plain.Exchange(i, k);
        fast.Exchange(i, k);
      end
      else if (op < 94) and (plain.Count > 1) then
      begin
        i := Next(plain.Count);
        k := Next(plain.Count);
        plain.Move(i, k);
        fast.Move(i, k);
      end
      else if op < 95 then
        fast.Assign(plain)
      else if op < 96 then
      begin
        plain.Clear;
        fast.Clear;
      end
      else if op < 98 then
      begin
        plain.Sort;
        fast.Sort;
      end;
      AssertEquals(Format('step %d: lines', [step]), plain.Count, fast.Count);
      for k := 0 to High(Names) do
        if plain.IndexOfName(Names[k]) <> fast.IndexOfName(Names[k]) then
          Fail(Format('step %d (op %d): IndexOfName(''%s'') is %d, a plain list says %d',
            [step, op, Names[k], fast.IndexOfName(Names[k]), plain.IndexOfName(Names[k])]));
    end;
    AssertEquals('the lines themselves', plain.Text, fast.Text);
  finally
    plain.Free;
    fast.Free;
  end;
end;

procedure TTyCssVarListTest.TestFirstOfTwoEqualNamesAnswers;
var
  l: TTyCssVarList;
begin
  l := TTyCssVarList.Create;
  try
    l.Add('other=0');
    l.Add('Accent=first');
    l.Add('accent=second');
    AssertEquals('the first line of the name', 1, l.IndexOfName('ACCENT'));
    AssertEquals('its value', 'first', l.Values['accent']);
    l.Delete(1);
    AssertEquals('the second one once the first is gone', 1, l.IndexOfName('ACCENT'));
    AssertEquals('its value', 'second', l.Values['accent']);
    l.Insert(0, 'ACCENT=zeroth');
    AssertEquals('a line put in ahead of it', 0, l.IndexOfName('accent'));
  finally
    l.Free;
  end;
end;

procedure TTyCssVarListTest.TestARenamedLineIsFoundUnderItsNewName;
var
  l: TTyCssVarList;
begin
  l := TTyCssVarList.Create;
  try
    l.Values['radius'] := '4px';
    l.Values['accent'] := '#123456';
    AssertEquals(0, l.IndexOfName('radius'));
    l[0] := 'corner=6px';
    AssertEquals('the old name', -1, l.IndexOfName('radius'));
    AssertEquals('the new name', 0, l.IndexOfName('corner'));
    AssertEquals('the other line', 1, l.IndexOfName('accent'));
    l[1] := 'no separator here';
    AssertEquals('a line that lost its separator', -1, l.IndexOfName('accent'));
    l[1] := 'Accent=#654321';
    AssertEquals('and has one again', '#654321', l.Values['accent']);
  finally
    l.Free;
  end;
end;

procedure TTyCssVarListTest.TestALineWithoutSeparatorIsNoName;
var
  l: TTyCssVarList;
begin
  l := TTyCssVarList.Create;
  try
    l.Add('accent');
    l.Add('=value of the empty name');
    l.Add('accent=#123456');
    AssertEquals('the line that is only a name does not answer', 2, l.IndexOfName('accent'));
    AssertEquals('the empty name', 1, l.IndexOfName(''));
    AssertEquals('a name with the separator in it', -1, l.IndexOfName('accent=#123456'));
  finally
    l.Free;
  end;
end;

procedure TTyCssVarListTest.TestSeparatorChangeIsFollowed;
var
  l: TTyCssVarList;
begin
  l := TTyCssVarList.Create;
  try
    l.Add('a=b:c');
    l.Add('d:e=f');
    AssertEquals(0, l.IndexOfName('a'));
    AssertEquals(-1, l.IndexOfName('d'));
    l.NameValueSeparator := ':';
    AssertEquals('the name now ends at the colon', 0, l.IndexOfName('a=b'));
    AssertEquals('the old name', -1, l.IndexOfName('a'));
    AssertEquals(1, l.IndexOfName('d'));
    AssertEquals('e=f', l.Values['D']);
  finally
    l.Free;
  end;
end;

procedure TTyCssVarListTest.TestCaseSensitiveListTellsCaseApart;
var
  l: TTyCssVarList;
begin
  l := TTyCssVarList.Create;
  try
    l.Add('Accent=1');
    l.Add('accent=2');
    AssertEquals(0, l.IndexOfName('accent'));
    l.CaseSensitive := True;
    AssertEquals('the spelling asked for', 1, l.IndexOfName('accent'));
    AssertEquals(-1, l.IndexOfName('ACCENT'));
    l.CaseSensitive := False;
    AssertEquals('any spelling again', 0, l.IndexOfName('ACCENT'));
  finally
    l.Free;
  end;
end;

procedure TTyCssVarListTest.TestNamesOutsidePlainAsciiCompareAsInAPlainList;
const
  cLower = #$C3#$A9;   // e acute
  cUpper = #$C3#$89;   // E acute
var
  plain: TStringList;
  l: TTyCssVarList;
begin
  plain := TStringList.Create;
  l := TTyCssVarList.Create;
  try
    plain.Add('plain=0');
    plain.Add(cLower + 'cran=1');
    plain.Add('later=2');
    l.Assign(plain);
    AssertEquals('as written', 1, l.IndexOfName(cLower + 'cran'));
    AssertEquals('in the other case: whatever a plain list answers',
      plain.IndexOfName(cUpper + 'CRAN'), l.IndexOfName(cUpper + 'CRAN'));
    AssertEquals('an ASCII name next to it', 2, l.IndexOfName('LATER'));
    l.Values[cLower + 'cran'] := 'changed';
    AssertEquals('written through Values[]', cLower + 'cran=changed', l[1]);
    AssertEquals(3, l.Count);
  finally
    plain.Free;
    l.Free;
  end;
end;

procedure TTyCssVarListTest.TestThousandsOfNamesAreAllFound;
var
  l: TTyCssVarList;
  i: Integer;
begin
  l := TTyCssVarList.Create;
  try
    for i := 0 to 4999 do
    begin
      l.Values['name-' + IntToStr(i)] := IntToStr(i);
      { asked for while the list grows, so the index is extended many times over }
      if i mod 7 = 0 then
        AssertEquals(i div 2, l.IndexOfName('NAME-' + IntToStr(i div 2)));
    end;
    for i := 0 to 4999 do
      if l.IndexOfName('name-' + IntToStr(i)) <> i then
        Fail(Format('name-%d is at %d', [i, l.IndexOfName('name-' + IntToStr(i))]));
    AssertEquals(-1, l.IndexOfName('name-5000'));
  finally
    l.Free;
  end;
end;

initialization
  RegisterTest(TTyCssVarListTest);

end.
