unit tyControls.Css.Values;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, tyControls.Types, tyControls.StrConsts;

type
  { The 'name=value' list a theme's custom properties are kept in (a name without its '--'):
    the parser fills it, the style model merges it and the evaluators below read it. It is a
    TStringList that answers IndexOfName from a hash index, and with it Values[], which reads
    and writes through IndexOfName. A plain list compares the name with every line on the way,
    each time through the system's locale-aware comparison: among the built-in theme's 600
    variables one lookup took a quarter of a millisecond, and loading a theme makes tens of
    thousands of them (#623).

    The answers are those of a plain list whatever is done to the list. The index holds the
    names made of printable ASCII, which compare equal exactly when they are the same apart
    from the case of their letters. A line with any other name is kept apart and compared as a
    plain list compares it; so is a name asked for that is not printable ASCII. A case-sensitive
    list is not indexed. }
  TTyCssVarList = class(TStringList)
  private
    FSlots: array of Integer;   // open addressing: a line's index + 1, 0 = free
    FOdd: array of Integer;     // the lines whose name the index does not hold, ascending
    FOddCount: Integer;
    FIndexed: Integer;          // the index knows the lines [0, FIndexed)
    FIndexSep: Char;            // the separator it was built for
    FIndexOK: Boolean;
    FQuiet: Boolean;            // the change under way leaves what the index holds as it is
    procedure IndexLines(ASep: Char);
    function KeepsItsPlace(AIndex: Integer; const ANew: string): Boolean;
  protected
    procedure Changed; override;
    procedure InsertItem(Index: Integer; const S: string; O: TObject); override;
    procedure Put(Index: Integer; const S: string); override;
  public
    function IndexOfName(const Name: string): Integer; override;
  end;

  { A value names a token the variables do not have. A class of its own (#754): to whoever knows
    of a place that defines the token, that is another thing than a value that is wrong. }
  ETyCssUndefinedVariable = class(Exception)
  public
    VarName: string;     // without the leading --
    constructor CreateFor(const AName: string);
  end;

{ The font's name in the value of a 'font-family' or of a token that names a font: without the
  quotes it may be written in, as CSS has it. }
function TyCssFontName(const AValue: string): string;
function TyParseColor(const S: string): TTyColor;        // #rgb #rrggbb #rrggbbaa
function TyLighten(c: TTyColor; Pct: Single): TTyColor;  // Pct 0..100
function TyDarken(c: TTyColor; Pct: Single): TTyColor;   // Pct 0..100
function TyAlpha(c: TTyColor; A: Single): TTyColor;       // A 0..1
function TyMix(c1, c2: TTyColor; Pct: Single): TTyColor;  // Pct 0..100 of c2
function TyLuminance(c: TTyColor): Single;                // Rec.601 perceived brightness 0..1
{ How far two opaque colours are apart, as WCAG 2 measures it: 1 (the same) to 21. }
function TyContrast(a, b: TTyColor): Double;
function TyElevate(c: TTyColor; Pct: Single; const Mode: string): TTyColor;  // mode-aware darken/lighten
function TyOn(bg: TTyColor): TTyColor; overload;                              // readable black/white ink
function TyOn(bg, inkOnLight, inkOnDark: TTyColor): TTyColor; overload;       // bg light->inkOnLight

function TyEvalColor(const Expr: string; Vars: TStrings): TTyColor;  // resolves var()/funcs
{ A line style token: 'solid', 'dotted' (1 on, 1 off), 'dashed' (3 on, 3 off) or '<on> [<off>]' in
  logical pixels, as in stroke-dasharray. AOn = 0 means a solid line. }
procedure TyParseLineDash(const AText: string; out AOn, AOff: Integer);
function TyEvalLength(const Expr: string; Vars: TStrings): Integer;  // '6px'->6, var() ok
{ 把 Expr 里所有 var(...) 就地展开成它们的值,返回展开后的字符串。
  多值属性(padding)必须**先展开再切分** —— 反过来的话
  `padding: var(--pad-tooltip)`(值 '5px 9px')会被当成一个长度求值,
  '5px 9' 解析不出浮点数,整份样式表加载失败。 }
function TyExpandVars(const Expr: string; Vars: TStrings): string;
function TyEvalFloat(const Expr: string; Vars: TStrings): Single;    // '0.5'
// Exported so tyControls.StyleModel can split gradient/function arg lists with
// nested parens (e.g. 'lighten(--accent, 16%)') without mis-splitting commas.
procedure SplitArgs(const ArgStr: string; Args: TStrings);

const
  { The colour functions TyEvalColor recognises -- an enumerable mirror of its dispatch (this
    unit). 'var' is handled as a prefix rather than through the function dispatch, but the editor
    offers it alongside the rest. Unknown function names raise (unlike unknown properties, which
    are silently dropped), so this list is also what an editor should offer to avoid that error.
    test.css.catalog pins it: each name resolves, an unknown one raises. }
  TyKnownColorFns: array[0..8] of string =
    ('var', 'lighten', 'darken', 'alpha', 'mix', 'rgb', 'rgba', 'elevate', 'on');

  { What TyEvalColor / TyEvalLength / TyEvalFloat raise for a variable that leads back to
    itself (--a: var(--a); --a: var(--b) with --b: var(--a)) instead of recursing until the
    stack runs out. English, like the rest of the CSS-syntax family (not a resourcestring).
    ThemeLint reports the same cycle on the variable's definition. }
  TyCssVarCycleMsg = 'variable --%s refers back to itself';

implementation

{ ---- TTyCssVarList ---- }

{ A name the index holds: nothing but printable ASCII. }
function VarNameIsPlain(AName: PChar; ALen: Integer): Boolean;
var
  i: Integer;
begin
  for i := 0 to ALen - 1 do
    if not (AName[i] in [#32..#126]) then Exit(False);
  Result := True;
end;

{$push}{$Q-}{$R-}
{ FNV-1a over the name with A to Z folded, so that every spelling of a name hashes alike. }
function VarNameHash(AName: PChar; ALen: Integer): Cardinal;
var
  i: Integer;
  c: Cardinal;
begin
  Result := 2166136261;
  for i := 0 to ALen - 1 do
  begin
    c := Ord(AName[i]);
    if (c >= Ord('A')) and (c <= Ord('Z')) then c := c or $20;
    Result := (Result xor c) * 16777619;
  end;
end;
{$pop}

{ Two plain names are one name when they differ in the case of their letters at most. }
function VarNamesEqual(A: PChar; ALenA: Integer; B: PChar; ALenB: Integer): Boolean;
var
  i: Integer;
  ca, cb: Char;
begin
  if ALenA <> ALenB then Exit(False);
  for i := 0 to ALenA - 1 do
  begin
    ca := A[i];
    cb := B[i];
    if ca <> cb then
    begin
      if ca in ['A'..'Z'] then ca := Chr(Ord(ca) or $20);
      if cb in ['A'..'Z'] then cb := Chr(Ord(cb) or $20);
      if ca <> cb then Exit(False);
    end;
  end;
  Result := True;
end;

procedure TTyCssVarList.IndexLines(ASep: Char);
var
  i, p, size, slot, mask: Integer;
  s: string;
begin
  if (not FIndexOK) or (ASep <> FIndexSep) or (FIndexed > Count) then
  begin
    FSlots := nil;
    FIndexed := 0;
    FOddCount := 0;
    FIndexSep := ASep;
    FIndexOK := True;
  end;
  if FIndexed = Count then Exit;
  { Never more than half full, so that a probe ends soon; and four slots a line when it is
    laid out, so that a list filled line by line is laid out anew only as it doubles. }
  if Length(FSlots) < 2 * Count then
  begin
    size := 64;
    while size < 4 * Count do size := size * 2;
    FSlots := nil;
    SetLength(FSlots, size);
    FIndexed := 0;
    FOddCount := 0;
  end;
  mask := Length(FSlots) - 1;
  for i := FIndexed to Count - 1 do
  begin
    s := Get(i);
    p := Pos(ASep, s);
    if p = 0 then Continue;   // a line without a separator has no name
    if not VarNameIsPlain(PChar(s), p - 1) then
    begin
      if FOddCount = Length(FOdd) then SetLength(FOdd, FOddCount * 2 + 8);
      FOdd[FOddCount] := i;
      Inc(FOddCount);
      Continue;
    end;
    { A second line of a name lands further along the probe than the first, which therefore
      answers for the name, as it does in a plain list. }
    slot := Integer(VarNameHash(PChar(s), p - 1) and Cardinal(mask));
    while FSlots[slot] <> 0 do
      slot := (slot + 1) and mask;
    FSlots[slot] := i + 1;
  end;
  FIndexed := Count;
end;

function TTyCssVarList.IndexOfName(const Name: string): Integer;
var
  sep: Char;
  slot, mask, i, j: Integer;
  t: string;
begin
  if CaseSensitive or not VarNameIsPlain(PChar(Name), Length(Name)) then
    Exit(inherited IndexOfName(Name));
  sep := NameValueSeparator;
  IndexLines(sep);
  Result := -1;
  if Length(FSlots) > 0 then
  begin
    mask := Length(FSlots) - 1;
    slot := Integer(VarNameHash(PChar(Name), Length(Name)) and Cardinal(mask));
    while FSlots[slot] <> 0 do
    begin
      i := FSlots[slot] - 1;
      t := Get(i);
      if VarNamesEqual(PChar(Name), Length(Name), PChar(t), Pos(sep, t) - 1) then
      begin
        Result := i;
        Break;
      end;
      slot := (slot + 1) and mask;
    end;
  end;
  { A line whose name is not plain may compare equal to this one all the same, and answers
    if it stands before the line found. }
  for j := 0 to FOddCount - 1 do
  begin
    i := FOdd[j];
    if (Result >= 0) and (i > Result) then Break;
    t := Get(i);
    if DoCompareText(Name, Copy(t, 1, Pos(sep, t) - 1)) = 0 then Exit(i);
  end;
end;

function TTyCssVarList.KeepsItsPlace(AIndex: Integer; const ANew: string): Boolean;
var
  old: string;
  po, pn: Integer;
  plain: Boolean;
begin
  if (AIndex < 0) or (AIndex >= Count) then Exit(False);
  old := Get(AIndex);
  po := Pos(FIndexSep, old);
  pn := Pos(FIndexSep, ANew);
  if (po = 0) or (pn = 0) then Exit(po = pn);
  plain := VarNameIsPlain(PChar(old), po - 1);
  if plain <> VarNameIsPlain(PChar(ANew), pn - 1) then Exit(False);
  { a name that is not plain is compared when it is asked for, as the line then reads }
  Result := (not plain) or VarNamesEqual(PChar(old), po - 1, PChar(ANew), pn - 1);
end;

procedure TTyCssVarList.Changed;
begin
  { Every change to the list ends here. Two of them leave what the index holds as it is and
    say so: a line added after the lines it knows, and a line rewritten under the name it had.
    Anything else (Delete, Insert, Exchange, Move, Sort, Clear, Assign, or a way of changing a
    list this class has not heard of) has the index built again when it is next asked. }
  if FQuiet then
    FQuiet := False
  else
    FIndexOK := False;
  inherited Changed;
end;

procedure TTyCssVarList.InsertItem(Index: Integer; const S: string; O: TObject);
begin
  FQuiet := FIndexOK and (Index >= FIndexed);
  try
    inherited InsertItem(Index, S, O);
  finally
    FQuiet := False;
  end;
end;

procedure TTyCssVarList.Put(Index: Integer; const S: string);
begin
  FQuiet := FIndexOK and ((Index >= FIndexed) or KeepsItsPlace(Index, S));
  try
    inherited Put(Index, S);
  finally
    FQuiet := False;
  end;
end;

// Clamp a real channel value into the 0..255 Byte range.
function ClampByte(V: Single): Byte;
var I: Integer;
begin
  I := Round(V);
  if I < 0 then I := 0;
  if I > 255 then I := 255;
  Result := Byte(I);
end;

// Parse one hex digit; raises ETyCssError-equivalent by returning via Valid flag.
function HexDigit(Ch: Char; out OK: Boolean): Integer;
begin
  OK := True;
  case Ch of
    '0'..'9': Result := Ord(Ch) - Ord('0');
    'a'..'f': Result := Ord(Ch) - Ord('a') + 10;
    'A'..'F': Result := Ord(Ch) - Ord('A') + 10;
  else
    Result := 0; OK := False;
  end;
end;

function HexByte(Hi, Lo: Char; out OK: Boolean): Integer;
var ho, lo2: Boolean;
begin
  Result := HexDigit(Hi, ho) * 16 + HexDigit(Lo, lo2);
  OK := ho and lo2;
end;

function TyCssFontName(const AValue: string): string;
var
  n: Integer;
begin
  Result := Trim(AValue);
  n := Length(Result);
  { Only a value that is one string: '"A", "B"' is not a name in quotes. }
  if (n >= 2) and (Result[1] in ['"', '''']) and (Pos(Result[1], Result, 2) = n) then
    Result := Trim(Copy(Result, 2, n - 2));
end;

function TyParseColor(const S: string): TTyColor;
var
  T: string;
  R, G, B, A, n: Integer;
  ok1, ok2, ok3, ok4: Boolean;
begin
  T := Trim(S);
  if (T = '') or (T[1] <> '#') then
    raise Exception.CreateFmt(rsCssInvalidColorLiteral, [S]);
  T := Copy(T, 2, Length(T) - 1);
  n := Length(T);
  ok4 := True;
  A := 255;
  case n of
    3:
      begin
        // #rgb -> each digit doubled
        R := HexDigit(T[1], ok1) * 17;
        G := HexDigit(T[2], ok2) * 17;
        B := HexDigit(T[3], ok3) * 17;
      end;
    6:
      begin
        R := HexByte(T[1], T[2], ok1);
        G := HexByte(T[3], T[4], ok2);
        B := HexByte(T[5], T[6], ok3);
      end;
    8:
      begin
        R := HexByte(T[1], T[2], ok1);
        G := HexByte(T[3], T[4], ok2);
        B := HexByte(T[5], T[6], ok3);
        A := HexByte(T[7], T[8], ok4);
      end;
  else
    raise Exception.CreateFmt(rsCssInvalidColorLength, [S]);
  end;
  if not (ok1 and ok2 and ok3 and ok4) then
    raise Exception.CreateFmt(rsCssInvalidHexInColor, [S]);
  Result := TyRGBA(Byte(R), Byte(G), Byte(B), Byte(A));
end;

function TyLighten(c: TTyColor; Pct: Single): TTyColor;
var f: Single;
begin
  // each channel = ch + (255 - ch) * (Pct/100); alpha preserved
  f := Pct / 100;
  Result := TyRGBA(
    ClampByte(TyRedOf(c)   + (255 - TyRedOf(c))   * f),
    ClampByte(TyGreenOf(c) + (255 - TyGreenOf(c)) * f),
    ClampByte(TyBlueOf(c)  + (255 - TyBlueOf(c))  * f),
    TyAlphaOf(c));
end;

function TyDarken(c: TTyColor; Pct: Single): TTyColor;
var f: Single;
begin
  // each channel = ch * (1 - Pct/100); alpha preserved
  f := 1 - (Pct / 100);
  Result := TyRGBA(
    ClampByte(TyRedOf(c)   * f),
    ClampByte(TyGreenOf(c) * f),
    ClampByte(TyBlueOf(c)  * f),
    TyAlphaOf(c));
end;

function TyAlpha(c: TTyColor; A: Single): TTyColor;
begin
  // replace alpha with A (0..1 -> 0..255); rgb preserved
  Result := TyRGBA(TyRedOf(c), TyGreenOf(c), TyBlueOf(c), ClampByte(A * 255));
end;

function TyMix(c1, c2: TTyColor; Pct: Single): TTyColor;
var f: Single;
begin
  // result = c1*(1-f) + c2*f where f = Pct/100 (Pct is amount of c2)
  f := Pct / 100;
  Result := TyRGBA(
    ClampByte(TyRedOf(c1)   * (1 - f) + TyRedOf(c2)   * f),
    ClampByte(TyGreenOf(c1) * (1 - f) + TyGreenOf(c2) * f),
    ClampByte(TyBlueOf(c1)  * (1 - f) + TyBlueOf(c2)  * f),
    ClampByte(TyAlphaOf(c1) * (1 - f) + TyAlphaOf(c2) * f));
end;

function TyLuminance(c: TTyColor): Single;
begin
  // Rec.601 perceived brightness (luma), 0..1. Perceptual (not WCAG-linear) on
  // purpose: it puts saturated accents (#3B82F6 -> ~0.48) below 0.5 so on() gives
  // them white ink — matching the common convention + the existing themes.
  Result := (0.299 * TyRedOf(c) + 0.587 * TyGreenOf(c) + 0.114 * TyBlueOf(c)) / 255.0;
end;

function TyContrast(a, b: TTyColor): Double;

  function Lin(v: Byte): Double;
  begin
    Result := v / 255;
    if Result <= 0.04045 then Result := Result / 12.92
    else Result := Exp(2.4 * Ln((Result + 0.055) / 1.055));
  end;

  function Lum(c: TTyColor): Double;
  begin
    Result := 0.2126 * Lin(TyRedOf(c)) + 0.7152 * Lin(TyGreenOf(c)) + 0.0722 * Lin(TyBlueOf(c));
  end;

var
  la, lb: Double;
begin
  la := Lum(a) + 0.05;
  lb := Lum(b) + 0.05;
  if la > lb then Result := la / lb else Result := lb / la;
end;

function TyElevate(c: TTyColor; Pct: Single; const Mode: string): TTyColor;
var m: string; goDark: Boolean;
begin
  m := LowerCase(Trim(Mode));
  if m = 'light' then goDark := True          // light mode: raising elevation = darken
  else if m = 'dark' then goDark := False      // dark mode: raising elevation = lighten
  else goDark := TyLuminance(c) >= 0.5;         // no --ty-mode: coarse fallback by color
  if goDark then Result := TyDarken(c, Pct) else Result := TyLighten(c, Pct);
end;

function TyOn(bg: TTyColor): TTyColor;
begin
  if TyLuminance(bg) > 0.5 then Result := TyRGB(0, 0, 0) else Result := TyRGB(255, 255, 255);
end;

function TyOn(bg, inkOnLight, inkOnDark: TTyColor): TTyColor;
begin
  if TyLuminance(bg) > 0.5 then Result := inkOnLight else Result := inkOnDark;
end;

// Read the active --ty-mode token ('light'/'dark'/'') from a var set; '' = unset.
function ModeOf(Vars: TStrings): string;
begin
  if (Vars <> nil) and (Vars.IndexOfName('ty-mode') >= 0) then
    Result := LowerCase(Trim(Vars.Values['ty-mode']))
  else
    Result := '';
end;

// --- expression evaluation -------------------------------------------------

// The names on the current path of variable lookups, '|a|b|' (lower case), plus AKey --
// or a raise when AKey is already on it: following it again would never end. Passed by
// value down the recursion, so one variable used twice side by side (mix(var(--a),
// var(--a))) is not a cycle; only a variable reached again through itself is.
function EnterVar(const AChain, AKey: string): string;
var
  k: string;
begin
  k := LowerCase(Trim(AKey));
  if Pos('|' + k + '|', AChain) > 0 then
    raise Exception.CreateFmt(TyCssVarCycleMsg, [Trim(AKey)]);
  if AChain = '' then
    Result := '|' + k + '|'
  else
    Result := AChain + k + '|';
end;

constructor ETyCssUndefinedVariable.CreateFor(const AName: string);
begin
  CreateFmt(rsCssUndefinedVariable, [AName]);
  VarName := AName;
end;

// The raw value of the variable AKey (without the leading --). One pass over Vars: IndexOfName is
// a linear scan, and Values[] would make a second one.
function VarValue(const AKey: string; Vars: TStrings): string;
var
  k: Integer;
begin
  k := -1;
  if Vars <> nil then k := Vars.IndexOfName(AKey);
  if k < 0 then
    raise ETyCssUndefinedVariable.CreateFor(AKey);
  Result := Vars.ValueFromIndex[k];
end;

// Resolve var(--name) -> the raw string from Vars (name without leading --), and the name
// in AKey. Vars holds entries 'name=value'; var(--accent) looks up 'accent'.
function LookupVarRef(const Expr: string; Vars: TStrings; out AKey: string): string;
var
  inner: string;
begin
  inner := Trim(Copy(Expr, 5, Length(Expr) - 5)); // strip 'var(' .. ')'
  if (Length(inner) >= 2) and (inner[1] = '-') and (inner[2] = '-') then
    AKey := Copy(inner, 3, Length(inner) - 2)
  else
    AKey := inner;
  if Vars = nil then
    raise Exception.CreateFmt('var(%s) but no vars provided', [inner]);
  Result := VarValue(AKey, Vars);
end;

function ResolveVarRef(const Expr: string; Vars: TStrings): string;
var
  key: string;
begin
  Result := LookupVarRef(Expr, Vars, key);
end;

// Split the comma-separated argument list of a function call, honoring nested parens.
procedure SplitArgs(const ArgStr: string; Args: TStrings);
var
  i, depth, start: Integer;
begin
  Args.Clear;
  depth := 0;
  start := 1;
  for i := 1 to Length(ArgStr) do
  begin
    case ArgStr[i] of
      '(': Inc(depth);
      ')': Dec(depth);
      ',':
        if depth = 0 then
        begin
          Args.Add(Trim(Copy(ArgStr, start, i - start)));
          start := i + 1;
        end;
    end;
  end;
  if start <= Length(ArgStr) then
    Args.Add(Trim(Copy(ArgStr, start, Length(ArgStr) - start + 1)));
end;

// Parse a percentage/number token like '8%' or '50' into a Single.
function ParsePctOrNum(const S: string): Single;
var
  T: string;
  fmt: TFormatSettings;
begin
  T := Trim(S);
  if (T <> '') and (T[Length(T)] = '%') then
    T := Trim(Copy(T, 1, Length(T) - 1));
  fmt := DefaultFormatSettings;
  fmt.DecimalSeparator := '.';
  Result := StrToFloat(T, fmt);
end;

function EvalColor(const Expr: string; Vars: TStrings; const AChain: string): TTyColor;
var
  E, fn, body, key, val: string;
  p: Integer;
  args: TStringList;
  a: string;
  aF: Single;
begin
  E := Trim(Expr);
  if E = '' then
    raise Exception.Create(rsCssEmptyColorExpression);
  // transparent keyword -> fully transparent (alpha 0); usable anywhere a color is
  if LowerCase(E) = 'transparent' then
    Exit(tyTransparent);
  // direct hex
  if E[1] = '#' then
    Exit(TyParseColor(E));
  // var(...)
  if (Length(E) >= 4) and (LowerCase(Copy(E, 1, 4)) = 'var(') and (E[Length(E)] = ')') then
  begin
    val := LookupVarRef(E, Vars, key);     { sets key: used on the next line, not beside it }
    Exit(EvalColor(val, Vars, EnterVar(AChain, key)));
  end;
  // function call: name( args )
  p := Pos('(', E);
  if (p > 0) and (E[Length(E)] = ')') then
  begin
    fn := LowerCase(Trim(Copy(E, 1, p - 1)));
    body := Copy(E, p + 1, Length(E) - p - 1);
    args := TStringList.Create;
    try
      SplitArgs(body, args);
      if (fn = 'lighten') and (args.Count = 2) then
        Exit(TyLighten(EvalColor(args[0], Vars, AChain), ParsePctOrNum(args[1])));
      if (fn = 'darken') and (args.Count = 2) then
        Exit(TyDarken(EvalColor(args[0], Vars, AChain), ParsePctOrNum(args[1])));
      if (fn = 'alpha') and (args.Count = 2) then
      begin
        a := Trim(args[1]);
        if (a <> '') and (a[Length(a)] = '%') then
          Exit(TyAlpha(EvalColor(args[0], Vars, AChain), ParsePctOrNum(a) / 100.0))
        else
          Exit(TyAlpha(EvalColor(args[0], Vars, AChain), ParsePctOrNum(a)));
      end;
      if (fn = 'mix') and (args.Count = 3) then
        Exit(TyMix(EvalColor(args[0], Vars, AChain), EvalColor(args[1], Vars, AChain), ParsePctOrNum(args[2])));
      if (fn = 'rgb') and (args.Count = 3) then
        Exit(TyRGB(ClampByte(ParsePctOrNum(args[0])),
                   ClampByte(ParsePctOrNum(args[1])),
                   ClampByte(ParsePctOrNum(args[2]))));
      if (fn = 'rgba') and (args.Count = 4) then
      begin
        a := Trim(args[3]);
        if (a <> '') and (a[Length(a)] = '%') then
          aF := ParsePctOrNum(a) / 100.0
        else
          aF := ParsePctOrNum(a);
        Exit(TyRGBA(ClampByte(ParsePctOrNum(args[0])),
                    ClampByte(ParsePctOrNum(args[1])),
                    ClampByte(ParsePctOrNum(args[2])),
                    ClampByte(aF * 255)));
      end;
      if (fn = 'elevate') and (args.Count = 2) then
        Exit(TyElevate(EvalColor(args[0], Vars, AChain), ParsePctOrNum(args[1]), ModeOf(Vars)));
      if (fn = 'on') and (args.Count = 1) then
        Exit(TyOn(EvalColor(args[0], Vars, AChain)));
      if (fn = 'on') and (args.Count = 3) then
        Exit(TyOn(EvalColor(args[0], Vars, AChain), EvalColor(args[1], Vars, AChain), EvalColor(args[2], Vars, AChain)));
      raise Exception.CreateFmt(rsCssUnknownColorFunction, [fn, args.Count]);
    finally
      args.Free;
    end;
  end;
  // bare '--name' leaf: look up in Vars and recurse
  if (Length(E) >= 2) and (E[1] = '-') and (E[2] = '-') then
  begin
    key := Copy(E, 3, MaxInt);
    Exit(EvalColor(VarValue(key, Vars), Vars, EnterVar(AChain, key)));
  end;
  raise Exception.CreateFmt(rsCssCannotEvaluateColor, [Expr]);
end;

function TyEvalColor(const Expr: string; Vars: TStrings): TTyColor;
begin
  Result := EvalColor(Expr, Vars, '');
end;

function TyExpandVars(const Expr: string; Vars: TStrings): string;
var
  lo, ref, val: string;
  i, j, depth, guard: Integer;
begin
  Result := Expr;
  { 护栏:令牌互相引用成环时不至于转死。32 层远超任何真实主题的嵌套。 }
  guard := 0;
  while guard < 32 do
  begin
    Inc(guard);
    lo := LowerCase(Result);
    i := Pos('var(', lo);
    if i = 0 then Exit;
    { 从 'var(' 的左括号起按深度找配对的右括号 —— var() 可以嵌套
      (var(--a, var(--b))),只找第一个 ')' 会截断。 }
    depth := 0;
    j := i + 3;
    while j <= Length(Result) do
    begin
      if Result[j] = '(' then Inc(depth)
      else if Result[j] = ')' then
      begin
        Dec(depth);
        if depth = 0 then Break;
      end;
      Inc(j);
    end;
    if j > Length(Result) then Exit;   { 括号不配对:原样返回,别把输入吃掉 }
    ref := Copy(Result, i, j - i + 1);
    val := Trim(ResolveVarRef(ref, Vars));
    Result := Copy(Result, 1, i - 1) + val + Copy(Result, j + 1, MaxInt);
  end;
end;

procedure TyParseLineDash(const AText: string; out AOn, AOff: Integer);
var
  s, a, b: string;
  sp: Integer;
begin
  AOn := 0;
  AOff := 0;
  s := Trim(StringReplace(AText, ',', ' ', [rfReplaceAll]));
  if SameText(s, 'dotted') then
  begin
    AOn := 1;
    AOff := 1;
    Exit;
  end;
  if SameText(s, 'dashed') then
  begin
    AOn := 3;
    AOff := 3;
    Exit;
  end;
  if (s = '') or SameText(s, 'solid') then Exit;
  sp := Pos(' ', s);
  if sp > 0 then
  begin
    a := Trim(Copy(s, 1, sp - 1));
    b := Trim(Copy(s, sp + 1, MaxInt));
  end
  else
  begin
    a := s;
    b := s;
  end;
  try
    AOn := TyEvalLength(a, nil);
    AOff := TyEvalLength(b, nil);
  except
    AOn := 0;
    AOff := 0;
  end;
  if (AOn < 1) or (AOff < 1) then
  begin
    AOn := 0;
    AOff := 0;
  end;
end;

function EvalLength(const Expr: string; Vars: TStrings; const AChain: string): Integer;
var
  E, chain, key: string;
begin
  E := Trim(Expr);
  chain := AChain;
  if (Length(E) >= 4) and (LowerCase(Copy(E, 1, 4)) = 'var(') and (E[Length(E)] = ')') then
  begin
    E := Trim(LookupVarRef(E, Vars, key));
    chain := EnterVar(chain, key);
  end;
  // bare '--name' leaf: look up in Vars and recurse
  if (Length(E) >= 2) and (E[1] = '-') and (E[2] = '-') then
  begin
    key := Copy(E, 3, MaxInt);
    Exit(EvalLength(VarValue(key, Vars), Vars, EnterVar(chain, key)));
  end;
  if (Length(E) >= 2) and (LowerCase(Copy(E, Length(E) - 1, 2)) = 'px') then
    E := Trim(Copy(E, 1, Length(E) - 2));
  Result := Round(ParsePctOrNum(E));
end;

function TyEvalLength(const Expr: string; Vars: TStrings): Integer;
begin
  Result := EvalLength(Expr, Vars, '');
end;

function EvalFloat(const Expr: string; Vars: TStrings; const AChain: string): Single;
var
  E, chain, key: string;
begin
  E := Trim(Expr);
  chain := AChain;
  if (Length(E) >= 4) and (LowerCase(Copy(E, 1, 4)) = 'var(') and (E[Length(E)] = ')') then
  begin
    E := Trim(LookupVarRef(E, Vars, key));
    chain := EnterVar(chain, key);
  end;
  // bare '--name' leaf: look up in Vars and recurse
  if (Length(E) >= 2) and (E[1] = '-') and (E[2] = '-') then
  begin
    key := Copy(E, 3, MaxInt);
    Exit(EvalFloat(VarValue(key, Vars), Vars, EnterVar(chain, key)));
  end;
  Result := ParsePctOrNum(E);
end;

function TyEvalFloat(const Expr: string; Vars: TStrings): Single;
begin
  Result := EvalFloat(Expr, Vars, '');
end;

end.
