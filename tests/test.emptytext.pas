unit test.emptytext;
{$mode objfpc}{$H+}

{ #811: a text property that has a value from the start can be emptied in the designer.

  FPC's writer leaves an empty string out of a form file, so the starting value was back when
  the form was opened. It writes the empty string too when the property is declared `nodefault`
  -- so that is what a property with a starting value needs:

    property CurrencySymbol: string read FCurrencySymbol write SetCurrencySymbol nodefault;

  The sweep below looks at every published text of every registered class, on the control
  itself, on its sub-properties and on the items of its collections. }

interface

uses
  Classes, SysUtils, TypInfo, Graphics, Controls, Forms, LResources, fpcunit, testregistry,
  tyControls.Base, tyControls.CurrencyEdit, tyControls.URLEdit, tyControls.SearchBox,
  tyControls.ToggleSwitch, tyControls.DB.Choices,
  test.customclasses;

type
  TEmptyTextTest = class(TTestCase)
  private
    { The texts of a fresh AClass that start with a value, can be emptied and are written to a
      form file: 'TTyCurrencyEdit.CurrencySymbol', 'TTyTaskDialog.Buttons[].Caption'. }
    procedure Collect(const AClass: string; AFound: TStrings);
    { AName emptied on a fresh control, saved and opened again. }
    function Reopened(const AName: string): string;
    function InheritedForm(const AName, ABase, ADerived: string): string;
  published
    procedure TestAnEmptiedTextStaysEmpty;
    procedure TestEveryExceptionIsStillOne;
    procedure TestAnInheritedFormCanSayOtherwise;
    procedure TestTheFormFileSaysIt;
    procedure TestAFormWithTextHintEmptyStillOpens;
  end;

implementation

const
  CTextKinds = [tkSString, tkLString, tkAString, tkWString, tkUString];

  { Where the starting value may come back, and why. }
  CExceptions: array[0..6, 0..1] of string = (
    ('TTyNumericEdit.Text', 'a number edit: shows its Value'),
    ('TTyTrackEdit.Text', 'a number edit'),
    ('TTyCalcEdit.Text', 'a number edit'),
    ('TTyFloatSpinEdit.Text', 'a number edit'),
    ('TTyCurrencyEdit.Text', 'a number edit'),
    ('TTyCalcCurrencyEdit.Text', 'a number edit'),
    ('TTyShellListView.Mask', 'no mask means all files, and so does the starting *'));

type
  TEmptyTextForm = class(TForm);

  TTextProp = record
    Obj: TPersistent;
    Info: PPropInfo;
  end;

function IsException(const AName: string): Boolean;
var
  i: Integer;
begin
  for i := Low(CExceptions) to High(CExceptions) do
    if SameText(CExceptions[i, 0], AName) then Exit(True);
  Result := False;
end;

{ A form with a fresh control of the class on it, named Subject -- or a fresh form of it. }
function NewSubject(const AClass: string; out AForm: TCustomForm): TComponent;
var
  c: TComponentClass;
begin
  c := TComponentClass(GetClass(AClass));
  if c.InheritsFrom(TCustomForm) then
  begin
    AForm := TCustomFormClass(c).CreateNew(nil);
    Exit(AForm);
  end;
  AForm := TEmptyTextForm.CreateNew(nil);
  Result := c.Create(AForm);
  Result.Name := 'Subject';
  if Result is TControl then TControl(Result).Parent := AForm;
end;

{ Follows 'StateCaptions.CaptionOn' or 'Buttons[].Caption' (the last item) from AFrom. }
function FindText(AFrom: TPersistent; APath: string; AAddItem: Boolean): TTextProp;
var
  p: Integer;
  part: string;
  o: TObject;
begin
  Result.Obj := AFrom;
  p := Pos('.', APath);
  while p > 0 do
  begin
    part := Copy(APath, 1, p - 1);
    Delete(APath, 1, p);
    if Copy(part, Length(part) - 1, 2) = '[]' then
    begin
      o := GetObjectProp(Result.Obj, Copy(part, 1, Length(part) - 2));
      if AAddItem then TCollection(o).Add;
      if TCollection(o).Count = 0 then
        raise Exception.Create(part + ': no item came back');
      o := TCollection(o).Items[TCollection(o).Count - 1];
    end
    else
      o := GetObjectProp(Result.Obj, part);
    Result.Obj := o as TPersistent;
    p := Pos('.', APath);
  end;
  Result.Info := GetPropInfo(Result.Obj, APath);
end;

function FormText(ARoot, AAncestor: TComponent): string;
var
  bin: TMemoryStream;
  txt: TStringStream;
begin
  bin := TMemoryStream.Create;
  txt := TStringStream.Create('');
  try
    bin.WriteDescendent(ARoot, AAncestor);
    bin.Position := 0;
    LRSObjectBinaryToText(bin, txt);
    Result := txt.DataString;
  finally
    txt.Free;
    bin.Free;
  end;
end;

procedure ReadForm(const AText: string; ARoot: TComponent);
var
  txt: TStringStream;
  bin: TMemoryStream;
begin
  txt := TStringStream.Create(AText);
  bin := TMemoryStream.Create;
  try
    LRSObjectTextToBinary(txt, bin);
    bin.Position := 0;
    bin.ReadComponent(ARoot);
  finally
    bin.Free;
    txt.Free;
  end;
end;

function SubjectOf(AForm: TCustomForm): TComponent;
begin
  Result := AForm.FindComponent('Subject');
  if Result = nil then Result := AForm;
end;

procedure SplitName(const AName: string; out AClass, APath: string);
var
  p: Integer;
begin
  p := Pos('.', AName);
  AClass := Copy(AName, 1, p - 1);
  APath := Copy(AName, p + 1, MaxInt);
end;

{ TEmptyTextTest }

procedure TEmptyTextTest.Collect(const AClass: string; AFound: TStrings);

  procedure Walk(AObj: TPersistent; const APrefix: string; ALevel: Integer);
  var
    pl: PPropList;
    pi: PPropInfo;
    n, i: Integer;
    o: TObject;
    start: string;
  begin
    n := GetPropList(AObj, pl);
    try
      for i := 0 to n - 1 do
      begin
        pi := pl^[i];
        if pi^.PropType^.Kind in CTextKinds then
        begin
          { A component's Name is not a text; a sub-component has one from the start. }
          if (pi^.GetProc = nil) or (pi^.SetProc = nil) or SameText(pi^.Name, 'Name') then Continue;
          start := GetStrProp(AObj, pi);
          if start = '' then Continue;
          SetStrProp(AObj, pi, '');
          if (GetStrProp(AObj, pi) = '') and IsStoredProp(AObj, pi) then
            AFound.Add(AClass + '.' + APrefix + pi^.Name);
          SetStrProp(AObj, pi, start);
        end
        else if (pi^.PropType^.Kind = tkClass) and (ALevel < 3) then
        begin
          o := GetObjectProp(AObj, pi);
          { TFont.Name starts as 'default', which is LCL's word for no name. }
          if (o = nil) or (o is TFont) or not (o is TPersistent) then Continue;
          if (o is TComponent) and not (csSubComponent in TComponent(o).ComponentStyle) then Continue;
          if o is TCollection then
            Walk(TCollection(o).Add, APrefix + pi^.Name + '[].', ALevel + 1)
          else
            Walk(TPersistent(o), APrefix + pi^.Name + '.', ALevel + 1);
        end;
      end;
    finally
      FreeMem(pl);
    end;
  end;

var
  f: TCustomForm;
begin
  { Unnamed: naming a control gives it a Caption, and that is not where it starts. }
  if TComponentClass(GetClass(AClass)).InheritsFrom(TCustomForm) then
    f := TCustomFormClass(GetClass(AClass)).CreateNew(nil)
  else
    f := TEmptyTextForm.CreateNew(nil);
  try
    if f.ClassType = TEmptyTextForm then
      Walk(TComponentClass(GetClass(AClass)).Create(f), '', 0)
    else
      Walk(f, '', 0);
  finally
    f.Free;
  end;
end;

function TEmptyTextTest.Reopened(const AName: string): string;
var
  cls, path, s: string;
  f: TCustomForm;
  t: TTextProp;
begin
  SplitName(AName, cls, path);
  t := FindText(NewSubject(cls, f), path, True);
  try
    SetStrProp(t.Obj, t.Info, '');
    s := FormText(f, nil);
  finally
    f.Free;
  end;
  if GetClass(cls).InheritsFrom(TCustomForm) then
    f := TCustomFormClass(GetClass(cls)).CreateNew(nil)
  else
    f := TEmptyTextForm.CreateNew(nil);
  try
    ReadForm(s, f);
    t := FindText(SubjectOf(f), path, False);
    Result := GetStrProp(t.Obj, t.Info);
  finally
    f.Free;
  end;
end;

procedure TEmptyTextTest.TestAnEmptiedTextStaysEmpty;
var
  pop, found: TStringList;
  i: Integer;
  bad, back: string;
begin
  bad := '';
  pop := RegisteredPopulation;
  found := TStringList.Create;
  try
    for i := 0 to pop.Count - 1 do
      Collect(pop[i], found);
    { The sweep reaches a control, a sub-property and an item of a collection. }
    AssertTrue('sees TTyCurrencyEdit.CurrencySymbol', found.IndexOf('TTyCurrencyEdit.CurrencySymbol') >= 0);
    AssertTrue('sees TTyToggleSwitch.StateCaptions.CaptionOn',
      found.IndexOf('TTyToggleSwitch.StateCaptions.CaptionOn') >= 0);
    AssertTrue('sees TTyTaskDialog.Buttons[].Caption', found.IndexOf('TTyTaskDialog.Buttons[].Caption') >= 0);
    for i := 0 to found.Count - 1 do
    begin
      if IsException(found[i]) then Continue;
      back := Reopened(found[i]);
      if back <> '' then bad := bad + LineEnding + found[i] + ' is back as "' + back + '"';
    end;
  finally
    found.Free;
    pop.Free;
  end;
  AssertEquals('emptied, saved and opened again (declare it nodefault):' + bad, '', bad);
end;

procedure TEmptyTextTest.TestEveryExceptionIsStillOne;
var
  found: TStringList;
  i: Integer;
  bad, cls, path: string;
begin
  bad := '';
  found := TStringList.Create;
  try
    for i := Low(CExceptions) to High(CExceptions) do
    begin
      SplitName(CExceptions[i, 0], cls, path);
      found.Clear;
      Collect(cls, found);
      if found.IndexOf(CExceptions[i, 0]) < 0 then
        bad := bad + ' ' + CExceptions[i, 0] + '(starts empty now)'
      else if Reopened(CExceptions[i, 0]) = '' then
        bad := bad + ' ' + CExceptions[i, 0] + '(stays empty now)';
    end;
  finally
    found.Free;
  end;
  AssertEquals('exceptions that are none:' + bad, '', bad);
end;

{ What an inherited form shows: AName is ABase on the form it inherits from and ADerived on the
  form itself. Both are saved and opened, the inherited one on top of its base as the
  streaming system does it. }
function TEmptyTextTest.InheritedForm(const AName, ABase, ADerived: string): string;
var
  cls, path, baseText, ownText: string;
  b, d: TCustomForm;
  t: TTextProp;
begin
  SplitName(AName, cls, path);
  t := FindText(NewSubject(cls, b), path, True);
  d := nil;
  try
    SetStrProp(t.Obj, t.Info, ABase);
    baseText := FormText(b, nil);
    d := TEmptyTextForm.CreateNew(nil);
    ReadForm(baseText, d);
    t := FindText(SubjectOf(d), path, False);
    SetStrProp(t.Obj, t.Info, ADerived);
    ownText := FormText(d, b);
  finally
    d.Free;
    b.Free;
  end;
  d := TEmptyTextForm.CreateNew(nil);
  try
    ReadForm(baseText, d);
    ReadForm(ownText, d);
    t := FindText(SubjectOf(d), path, False);
    Result := GetStrProp(t.Obj, t.Info);
  finally
    d.Free;
  end;
end;

procedure TEmptyTextTest.TestAnInheritedFormCanSayOtherwise;
const
  CNames: array[0..3] of string = ('TTyCurrencyEdit.CurrencySymbol', 'TTySearchBox.TextHint',
    'TTyToggleSwitch.StateCaptions.CaptionOn', 'TTyDBCheckBox.ValueUnchecked');
var
  n: string;
begin
  for n in CNames do
  begin
    AssertEquals(n + ': emptied on the base form', '', InheritedForm(n, '', ''));
    AssertEquals(n + ': emptied on the base form, set on this one', 'own', InheritedForm(n, '', 'own'));
    AssertEquals(n + ': set on the base form, emptied on this one', '', InheritedForm(n, 'base', ''));
  end;
  AssertEquals('the starting value, set on this form', '$',
    InheritedForm('TTyCurrencyEdit.CurrencySymbol', '', '$'));
end;

procedure TEmptyTextTest.TestTheFormFileSaysIt;
var
  f: TCustomForm;
  e: TTyCurrencyEdit;
  s: string;
begin
  e := NewSubject('TTyCurrencyEdit', f) as TTyCurrencyEdit;
  try
    AssertTrue('a value that was not touched is written as before',
      Pos('CurrencySymbol = ''$''', FormText(f, nil)) > 0);
    e.Value := 12.5;
    e.CurrencySymbol := '';
    s := FormText(f, nil);
  finally
    f.Free;
  end;
  AssertTrue('the form file has the empty text: ' + s, Pos('CurrencySymbol = ''''', s) > 0);
  f := TEmptyTextForm.CreateNew(nil);
  try
    ReadForm(s, f);
    AssertEquals('the edit shows no symbol', '12.50', (SubjectOf(f) as TTyCurrencyEdit).Text);
  finally
    f.Free;
  end;
end;

procedure TEmptyTextTest.TestAFormWithTextHintEmptyStillOpens;
var
  f: TCustomForm;
  s: string;
begin
  { How the 4.0 alphas saved an emptied hint. }
  f := TEmptyTextForm.CreateNew(nil);
  try
    ReadForm('object EmptyTextForm: TEmptyTextForm'#10
      + '  object Subject: TTySearchBox'#10
      + '    TextHintEmpty = True'#10
      + '  end'#10
      + 'end'#10, f);
    AssertEquals('the hint is empty', '', (SubjectOf(f) as TTySearchBox).TextHint);
    s := FormText(f, nil);
    AssertEquals('and saved as any other emptied text', 0, Pos('TextHintEmpty', s));
    AssertTrue(s, Pos('TextHint = ''''', s) > 0);
  finally
    f.Free;
  end;
end;

initialization
  RegisterTest(TEmptyTextTest);
end.
