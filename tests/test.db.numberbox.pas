unit test.db.numberbox;
{$mode objfpc}{$H+}

{ #437: the data-aware number edits publish the number box's new properties, and a step or a
  typed expression goes through the dataset as a key does: edit mode, a read-only field or
  dataset refuses it, the commit writes the number. }

interface

uses
  Classes, SysUtils, Controls, Forms, LCLType, DB, TypInfo, fpcunit, testregistry,
  dbfixtures, tyControls.Edit, tyControls.NumericEdit, tyControls.DB.Edits;

type
  TDBNumberBoxTest = class(TTestCase)
  private
    FForm: TForm;
    FFix: TDbFixture;
    FInvalid, FChanges: Integer;
    procedure CountInvalid(Sender: TObject);
    procedure CountChange(Sender: TObject);
    procedure CountFieldChange(Sender: TField);
    function Bound(AControl: TWinControl; const AField: string): TWinControl;
    procedure Key(AControl: TWinControl; AKey: Word; AShift: TShiftState = []);
    procedure TypeText(AControl: TWinControl; const S: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheNewPropertiesArePublished;
    procedure TestAStepEditsTheRecord;
    procedure TestAStepOnAReadOnlyFieldIsRefused;
    procedure TestAnExpressionIsWrittenAsItsResult;
    procedure TestAnOperatorOnAReadOnlyFieldIsRefused;
    procedure TestABadExpressionWritesTheOldValue;
    procedure TestTheDisplayFormatShowsTheFieldWithoutAnEdit;
    procedure TestTheSpinEditsLargeStepAndWrapEditTheRecord;
    { #528 }
    procedure TestFocusLeavesANullFieldAlone;
    procedure TestAnEmptiedFieldWritesItsZeroWhenEmptyIsNotAllowed;
    procedure TestAnEmptiedFieldIsNullWhenEmptyIsAllowed;
    { #529 }
    procedure TestAFractionalResultIsWrittenAsShownOnce;
    { #529 review: a field of whole numbers under the default Decimals 2 }
    procedure TestAWholeNumberFieldGetsTheShownValueRoundedHalfAway;
    { #528 / #529 review probes, kept as regression tests }
    procedure TestEscOnANullFieldLeavesItNull;
    procedure TestLeavingAnEmptiedFieldWritesTheClampedZeroShown;
    procedure TestNothingEditsWithAutoEditOff;
    procedure TestNothingEditsAReadOnlyDataSet;
    procedure TestScrollingAwayWritesTheRoundedResult;
    procedure TestARequiredFieldEmptiedAndLeftPosts;
  end;

implementation

type
  TWinAccess = class(TWinControl);
  TEditAccess = class(TTyCustomEdit);

procedure TDBNumberBoxTest.SetUp;
begin
  FInvalid := 0;
  FChanges := 0;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 400, 300);
  FFix := NewDbFixture(nil);
end;

procedure TDBNumberBoxTest.TearDown;
begin
  FreeAndNil(FForm);   // the controls first: they are bound to the fixture's data source
  FreeAndNil(FFix);
end;

procedure TDBNumberBoxTest.CountInvalid(Sender: TObject);
begin
  Inc(FInvalid);
end;

procedure TDBNumberBoxTest.CountChange(Sender: TObject);
begin
  Inc(FChanges);
end;

procedure TDBNumberBoxTest.CountFieldChange(Sender: TField);
begin
  Inc(FChanges);
end;

function TDBNumberBoxTest.Bound(AControl: TWinControl; const AField: string): TWinControl;
begin
  AControl.Parent := FForm;
  AControl.SetBounds(8, 8, 200, 28);
  SetStrProp(AControl, 'DataField', AField);
  SetObjectProp(AControl, 'DataSource', FFix.Src);
  Result := AControl;
end;

procedure TDBNumberBoxTest.Key(AControl: TWinControl; AKey: Word; AShift: TShiftState);
var
  k: Word;
begin
  k := AKey;
  TWinAccess(AControl).KeyDown(k, AShift);
end;

procedure TDBNumberBoxTest.TypeText(AControl: TWinControl; const S: string);
var
  i: Integer;
  c: TUTF8Char;
begin
  for i := 1 to Length(S) do
  begin
    c := S[i];
    TWinAccess(AControl).UTF8KeyPress(c);
  end;
end;

procedure TDBNumberBoxTest.TestTheNewPropertiesArePublished;

  procedure Check(AObj: TObject; const ANames: array of string; const AAbsent: string);
  var
    i: Integer;
  begin
    for i := 0 to High(ANames) do
      AssertNotNull(AObj.ClassName + '.' + ANames[i] + ' is published', GetPropInfo(AObj, ANames[i]));
    if AAbsent <> '' then
      AssertNull(AObj.ClassName + '.' + AAbsent + ' is not', GetPropInfo(AObj, AAbsent));
  end;

  procedure CheckEmptyDefault(AObj: TObject);
  var
    pi: PPropInfo;
  begin
    pi := GetPropInfo(AObj, 'EmptyAllowed');
    AssertEquals(AObj.ClassName + '.EmptyAllowed: declared default = the constructor''s',
      pi^.Default, GetOrdProp(AObj, pi));
    AssertEquals(AObj.ClassName + ': an empty field is NULL by default', Ord(True), GetOrdProp(AObj, pi));
  end;

var
  n: TTyDBNumericEdit;
  c: TTyDBCurrencyEdit;
  f: TTyDBFloatSpinEdit;
  s: TTyDBSpinEdit;
begin
  n := TTyDBNumericEdit.Create(FForm);
  c := TTyDBCurrencyEdit.Create(FForm);
  f := TTyDBFloatSpinEdit.Create(FForm);
  s := TTyDBSpinEdit.Create(FForm);
  Check(n, ['AcceptExpressions', 'OnInvalidExpression', 'SmallStep', 'LargeStep', 'Wrap',
    'DisplayFormat', 'EmptyAllowed'], '');
  Check(c, ['AcceptExpressions', 'OnInvalidExpression', 'SmallStep', 'LargeStep', 'Wrap',
    'DisplayFormat', 'EmptyAllowed'], '');
  Check(f, ['AcceptExpressions', 'OnInvalidExpression', 'LargeStep', 'Wrap', 'DisplayFormat',
    'EmptyAllowed', 'Increment'], 'SmallStep');
  Check(s, ['LargeStep', 'Wrap'], '');
  CheckEmptyDefault(n);
  CheckEmptyDefault(c);
  CheckEmptyDefault(f);
end;

procedure TDBNumberBoxTest.TestAStepEditsTheRecord;
var
  n: TTyDBNumericEdit;
begin
  n := TTyDBNumericEdit(Bound(TTyDBNumericEdit.Create(FForm), 'Amount'));
  n.SmallStep := 1;
  n.LargeStep := 10;
  AssertTrue('setup: browsing', FFix.DS.State = dsBrowse);
  Key(n, VK_UP);
  AssertTrue('a step puts the record in edit', FFix.DS.State = dsEdit);
  Key(n, VK_PRIOR);
  Key(n, VK_RETURN);
  AssertEquals('Enter writes the stepped number', 23.5, FFix.DS.FieldByName('Amount').AsFloat, 1e-9);
end;

procedure TDBNumberBoxTest.TestAStepOnAReadOnlyFieldIsRefused;
var
  n: TTyDBNumericEdit;
  c: TTyDBCurrencyEdit;
begin
  FFix.DS.FieldByName('Amount').ReadOnly := True;
  FFix.DS.FieldByName('Price').ReadOnly := True;
  n := TTyDBNumericEdit(Bound(TTyDBNumericEdit.Create(FForm), 'Amount'));
  n.SmallStep := 1;
  n.OnChange := @CountChange;
  Key(n, VK_UP);
  AssertEquals('a read-only field: the control does not step', 12.5, n.Value, 1e-9);
  AssertTrue('and no edit starts', FFix.DS.State = dsBrowse);
  AssertEquals('the dataset is asked first: not a moment of the stepped text', 0, FChanges);
  c := TTyDBCurrencyEdit(Bound(TTyDBCurrencyEdit.Create(FForm), 'Price'));
  c.SmallStep := 1;
  c.OnChange := @CountChange;
  Key(c, VK_DOWN);
  AssertEquals('the currency edit likewise', 3.25, c.Value, 1e-9);
  AssertTrue('no edit', FFix.DS.State = dsBrowse);
  AssertEquals('nor any change shown on the way', 0, FChanges);
end;

procedure TDBNumberBoxTest.TestAnExpressionIsWrittenAsItsResult;
var
  n: TTyDBNumericEdit;
begin
  n := TTyDBNumericEdit(Bound(TTyDBNumericEdit.Create(FForm), 'Amount'));
  n.AcceptExpressions := True;
  TWinAccess(n).DoEnter;
  n.SelectAll;
  TypeText(n, '(1+2)*4');
  AssertEquals('typed', '(1+2)*4', n.Text);
  AssertTrue('an edit', FFix.DS.State = dsEdit);
  Key(n, VK_RETURN);
  AssertEquals('Enter writes the result', 12, FFix.DS.FieldByName('Amount').AsFloat, 1e-9);
  AssertEquals('and shows it', '12.00', n.Text);
end;

procedure TDBNumberBoxTest.TestAnOperatorOnAReadOnlyFieldIsRefused;
var
  n: TTyDBNumericEdit;
begin
  FFix.DS.FieldByName('Amount').ReadOnly := True;
  n := TTyDBNumericEdit(Bound(TTyDBNumericEdit.Create(FForm), 'Amount'));
  n.AcceptExpressions := True;
  TWinAccess(n).DoEnter;
  n.SelStart := MaxInt;
  TypeText(n, '*');
  AssertEquals('a read-only field takes no operator either', '12.50', n.Text);
  AssertTrue('no edit', FFix.DS.State = dsBrowse);
end;

procedure TDBNumberBoxTest.TestABadExpressionWritesTheOldValue;
var
  n: TTyDBNumericEdit;
begin
  n := TTyDBNumericEdit(Bound(TTyDBNumericEdit.Create(FForm), 'Amount'));
  n.AcceptExpressions := True;
  n.OnInvalidExpression := @CountInvalid;
  TWinAccess(n).DoEnter;
  n.SelectAll;
  TypeText(n, '1/0');
  Key(n, VK_RETURN);
  AssertEquals('signalled', 1, FInvalid);
  AssertEquals('the field keeps its number', 12.5, FFix.DS.FieldByName('Amount').AsFloat, 1e-9);
  AssertEquals('and the control shows it', '12.50', n.Text);
end;

procedure TDBNumberBoxTest.TestTheDisplayFormatShowsTheFieldWithoutAnEdit;
var
  n: TTyDBNumericEdit;
begin
  n := TTyDBNumericEdit(Bound(TTyDBNumericEdit.Create(FForm), 'Amount'));
  n.DisplayFormat := '#,##0.00;(#,##0.00)';
  AssertEquals('row 1 in the format', '12.50', n.Text);
  AssertTrue('setup: row 2 found', FFix.DS.Locate('ID', 2, []));
  AssertEquals('row 2, its negative section', '(4.75)', n.Text);
  TWinAccess(n).DoEnter;
  AssertEquals('focused: the plain number', '-4.75', n.Text);
  TWinAccess(n).DoExit;
  AssertEquals('back to the format', '(4.75)', n.Text);
  AssertTrue('showing the field another way is no edit', FFix.DS.State = dsBrowse);
  AssertEquals('the field untouched', -4.75, FFix.DS.FieldByName('Amount').AsFloat, 1e-9);
end;

procedure TDBNumberBoxTest.TestTheSpinEditsLargeStepAndWrapEditTheRecord;
var
  s: TTyDBSpinEdit;
begin
  s := TTyDBSpinEdit(Bound(TTyDBSpinEdit.Create(FForm), 'Qty'));
  s.MinValue := 0;
  s.MaxValue := 10;
  s.LargeStep := 5;
  s.Wrap := True;
  Key(s, VK_PRIOR);
  AssertEquals('Page Up: LargeStep, stopping at the end', 10, s.Value);
  AssertTrue('an edit', FFix.DS.State = dsEdit);
  Key(s, VK_PRIOR);
  AssertEquals('then round', 0, s.Value);
  Key(s, VK_RETURN);
  AssertEquals('written', 0, FFix.DS.FieldByName('Qty').AsInteger);
  FFix.DS.FieldByName('Qty').ReadOnly := True;
  s.OnChange := @CountChange;
  Key(s, VK_NEXT);
  AssertEquals('a read-only field: Page Down refused', 0, s.Value);
  AssertEquals('before it moved anything', 0, FChanges);
end;

{ The three data-aware number edits that publish EmptyAllowed, bound to AField. }
function NewNumberEdit(AKind: Integer; AOwner: TComponent): TWinControl;
begin
  case AKind of
    0: Result := TTyDBNumericEdit.Create(AOwner);
    1: Result := TTyDBCurrencyEdit.Create(AOwner);
  else
    Result := TTyDBFloatSpinEdit.Create(AOwner);
  end;
end;

function NumberField(AKind: Integer): string;
begin
  if AKind = 1 then Result := 'Price' else Result := 'Amount';
end;

procedure TDBNumberBoxTest.TestFocusLeavesANullFieldAlone;
var
  k: Integer;
  e: TWinControl;
  f: TField;
begin
  for k := 0 to 2 do
  begin
    e := NewNumberEdit(k, FForm);
    SetOrdProp(e, 'EmptyAllowed', Ord(False));
    Bound(e, NumberField(k));
    f := FFix.DS.FieldByName(NumberField(k));
    AssertTrue('setup: row 3 found', FFix.DS.Locate('ID', 3, []));
    AssertTrue(e.ClassName + ' setup: the field is NULL', f.IsNull);
    AssertEquals(e.ClassName + ': a NULL field shows empty', '', TEditAccess(e).Text);
    TWinAccess(e).DoEnter;
    AssertEquals(e.ClassName + ': entering does not fill in a zero', '', TEditAccess(e).Text);
    AssertTrue(e.ClassName + ': entering is no edit', FFix.DS.State = dsBrowse);
    TWinAccess(e).DoExit;
    AssertTrue(e.ClassName + ': leaving is no edit', FFix.DS.State = dsBrowse);
    AssertTrue(e.ClassName + ': the field stays NULL', f.IsNull);
    FreeAndNil(e);
  end;
end;

procedure TDBNumberBoxTest.TestAnEmptiedFieldWritesItsZeroWhenEmptyIsNotAllowed;
var
  k: Integer;
  e: TWinControl;
  f: TField;
begin
  for k := 0 to 2 do
  begin
    e := NewNumberEdit(k, FForm);
    SetOrdProp(e, 'EmptyAllowed', Ord(False));
    Bound(e, NumberField(k));
    f := FFix.DS.FieldByName(NumberField(k));
    AssertTrue('setup: row 1 found', FFix.DS.Locate('ID', 1, []));
    TWinAccess(e).DoEnter;
    TEditAccess(e).SelectAll;
    Key(e, VK_BACK);
    AssertEquals(e.ClassName + ' setup: emptied', '', TEditAccess(e).Text);
    Key(e, VK_RETURN);
    AssertFalse(e.ClassName + ': Enter writes a number, not NULL', f.IsNull);
    AssertEquals(e.ClassName + ': the zero', 0, f.AsFloat, 0);
    AssertTrue(e.ClassName + ': and shows it', TEditAccess(e).Text <> '');
    FFix.DS.Post;   // a required field would refuse NULL here
    TWinAccess(e).DoExit;
    FreeAndNil(e);
    FFix.DS.Locate('ID', 1, []);
    FFix.DS.Edit;
    f.AsFloat := CFixAmounts[1];
    if k = 1 then f.AsCurrency := CFixPrices[1];
    FFix.DS.Post;
  end;
end;

procedure TDBNumberBoxTest.TestAnEmptiedFieldIsNullWhenEmptyIsAllowed;
var
  k: Integer;
  e: TWinControl;
  f: TField;
begin
  for k := 0 to 2 do
  begin
    e := NewNumberEdit(k, FForm);
    Bound(e, NumberField(k));
    f := FFix.DS.FieldByName(NumberField(k));
    AssertTrue('setup: row 1 found', FFix.DS.Locate('ID', 1, []));
    TWinAccess(e).DoEnter;
    TEditAccess(e).SelectAll;
    Key(e, VK_BACK);
    Key(e, VK_RETURN);
    AssertTrue(e.ClassName + ': EmptyAllowed (the default) writes NULL', f.IsNull);
    AssertEquals(e.ClassName + ': and stays empty', '', TEditAccess(e).Text);
    FFix.DS.Cancel;
    TWinAccess(e).DoExit;
    FreeAndNil(e);
  end;
end;

procedure TDBNumberBoxTest.TestAFractionalResultIsWrittenAsShownOnce;

  procedure Run(AKind: Integer; const AField: string; ADecimals: Integer; const AExpr: string;
    AWant: Double; const AWantText: string);
  var
    e: TWinControl;
    f: TField;
  begin
    e := NewNumberEdit(AKind, FForm);
    SetOrdProp(e, 'AcceptExpressions', Ord(True));
    SetOrdProp(e, 'Decimals', ADecimals);
    Bound(e, AField);
    f := FFix.DS.FieldByName(AField);
    AssertTrue('setup: row 1 found', FFix.DS.Locate('ID', 1, []));
    f.OnChange := @CountFieldChange;
    FChanges := 0;
    TWinAccess(e).DoEnter;
    TEditAccess(e).SelectAll;
    TypeText(e, AExpr);
    Key(e, VK_RETURN);
    AssertEquals(e.ClassName + ' ' + AField + ' ' + AExpr + ': the field gets the shown value',
      AWant, f.AsFloat, 1e-12);
    AssertEquals(e.ClassName + ' ' + AField + ': which is the number shown', AWant,
      TTyCustomNumericEdit(e).Value, 1e-12);
    if AWantText <> '' then
      AssertEquals(e.ClassName + ' ' + AField + ': shown as', AWantText, TEditAccess(e).Text);
    AssertEquals(e.ClassName + ' ' + AField + ': written once', 1, FChanges);
    TWinAccess(e).DoExit;
    AssertEquals(e.ClassName + ' ' + AField + ': leaving writes nothing more', 1, FChanges);
    AssertEquals(e.ClassName + ' ' + AField + ': the value stays', AWant, f.AsFloat, 1e-12);
    FFix.DS.Post;
    AssertTrue(e.ClassName + ' ' + AField + ': posted, browsing', FFix.DS.State = dsBrowse);
    TWinAccess(e).DoEnter;
    TWinAccess(e).DoExit;
    AssertTrue(e.ClassName + ' ' + AField + ': focus again starts no edit', FFix.DS.State = dsBrowse);
    f.OnChange := nil;
    FreeAndNil(e);
  end;

begin
  Run(0, 'Qty', 0, '5/2', 3, '3');
  Run(0, 'Amount', 2, '10/3', 3.33, '3.33');
  Run(1, 'Price', 2, '10/3', 3.33, '');
  Run(2, 'Amount', 2, '20/3', 6.67, '6.67');
  Run(2, 'Qty', 0, '7/2', 4, '4');
end;

procedure TDBNumberBoxTest.TestAWholeNumberFieldGetsTheShownValueRoundedHalfAway;

  { AHow: 0 Enter, 1 leaving, 2 a Post while the text is still typed. }
  procedure Run(AKind, AHow: Integer; const ATyped: string; AWant: Integer; const AWantText: string);
  var
    e: TWinControl;
    f: TField;
    tag: string;
  begin
    e := NewNumberEdit(AKind, FForm);
    Bound(e, 'Qty');
    f := FFix.DS.FieldByName('Qty');
    tag := e.ClassName + ' "' + ATyped + '" how ' + IntToStr(AHow);
    AssertTrue('setup: row 1 found', FFix.DS.Locate('ID', 1, []));
    AssertEquals(tag + ' setup: Decimals 2 by default', 2, GetOrdProp(e, 'Decimals'));
    TWinAccess(e).DoEnter;
    TEditAccess(e).SelectAll;
    TypeText(e, ATyped);
    case AHow of
      0: Key(e, VK_RETURN);
      1: TWinAccess(e).DoExit;
    else
      FFix.DS.Post;
    end;
    AssertEquals(tag + ': the field gets the shown value rounded half away from zero', AWant, f.AsInteger);
    AssertEquals(tag + ': and the edit shows what the field holds', AWant, TTyCustomNumericEdit(e).Value, 0);
    if AWantText <> '' then
      AssertEquals(tag + ': shown as', AWantText, TEditAccess(e).Text);
    if AHow = 0 then TWinAccess(e).DoExit;
    AssertEquals(tag + ': leaving changes nothing more', AWant, f.AsInteger);
    if FFix.DS.State in dsEditModes then FFix.DS.Post;
    TWinAccess(e).DoEnter;
    TWinAccess(e).DoExit;
    AssertTrue(tag + ': focus again starts no edit', FFix.DS.State = dsBrowse);
    FreeAndNil(e);
  end;

var
  k: Integer;
begin
  for k := 0 to 2 do
  begin
    Run(k, 0, '2.5', 3, '');
    Run(k, 0, '3.5', 4, '');
    Run(k, 0, '-2.5', -3, '');
    Run(k, 1, '2.5', 3, '');
    Run(k, 2, '6.5', 7, '');
  end;
  Run(0, 0, '2.5', 3, '3.00');
  Run(0, 1, '-2.5', -3, '-3.00');
end;

procedure TDBNumberBoxTest.TestEscOnANullFieldLeavesItNull;
var
  e: TTyDBNumericEdit;
  f: TField;
begin
  e := TTyDBNumericEdit.Create(FForm);
  e.EmptyAllowed := False;
  Bound(e, 'Amount');
  f := FFix.DS.FieldByName('Amount');
  FFix.DS.Locate('ID', 3, []);
  TWinAccess(e).DoEnter;
  TypeText(e, '7');
  AssertTrue('typed: an edit', FFix.DS.State = dsEdit);
  Key(e, VK_ESCAPE);
  AssertEquals('Esc shows the field again: empty', '', e.Text);
  TWinAccess(e).DoExit;
  AssertTrue('still NULL', f.IsNull);
  AssertEquals('still empty', '', e.Text);
end;

procedure TDBNumberBoxTest.TestLeavingAnEmptiedFieldWritesTheClampedZeroShown;
var
  e: TTyDBNumericEdit;
  f: TField;
begin
  e := TTyDBNumericEdit.Create(FForm);
  e.EmptyAllowed := False;
  e.MinValue := 1;
  e.MaxValue := 100;
  Bound(e, 'Amount');
  f := FFix.DS.FieldByName('Amount');
  FFix.DS.Locate('ID', 1, []);
  TWinAccess(e).DoEnter;
  TEditAccess(e).SelectAll;
  Key(e, VK_BACK);
  TWinAccess(e).DoExit;
  AssertEquals('shown ' + e.Text + ', field ' + f.AsString, 1, f.AsFloat, 1e-9);
  AssertEquals('the zero clamped to MinValue, shown', '1.00', e.Text);
  AssertFalse('not NULL', f.IsNull);
end;

procedure TDBNumberBoxTest.TestNothingEditsWithAutoEditOff;
var
  e: TTyDBNumericEdit;
  r: Integer;
begin
  FFix.Src.AutoEdit := False;
  e := TTyDBNumericEdit.Create(FForm);
  e.EmptyAllowed := False;
  e.AcceptExpressions := True;
  Bound(e, 'Amount');
  for r := 1 to 3 do
  begin
    FFix.DS.Locate('ID', r, []);
    TWinAccess(e).DoEnter;
    TypeText(e, '1+');
    Key(e, VK_BACK);
    Key(e, VK_RETURN);
    TWinAccess(e).DoExit;
    AssertTrue('AutoEdit off, row ' + IntToStr(r), FFix.DS.State = dsBrowse);
  end;
end;

procedure TDBNumberBoxTest.TestNothingEditsAReadOnlyDataSet;
var
  e: TTyDBCurrencyEdit;
  r: Integer;
begin
  FFix.DS.ReadOnly := True;
  e := TTyDBCurrencyEdit.Create(FForm);
  e.EmptyAllowed := False;
  e.AcceptExpressions := True;
  Bound(e, 'Price');
  for r := 1 to 3 do
  begin
    FFix.DS.Locate('ID', r, []);
    TWinAccess(e).DoEnter;
    TypeText(e, '9');
    Key(e, VK_BACK);
    Key(e, VK_RETURN);
    TWinAccess(e).DoExit;
    AssertTrue('read-only data set, row ' + IntToStr(r), FFix.DS.State = dsBrowse);
  end;
end;

procedure TDBNumberBoxTest.TestScrollingAwayWritesTheRoundedResult;
var
  e: TTyDBNumericEdit;
  f: TField;
begin
  e := TTyDBNumericEdit.Create(FForm);
  e.AcceptExpressions := True;
  Bound(e, 'Amount');
  f := FFix.DS.FieldByName('Amount');
  FFix.DS.Locate('ID', 1, []);
  TWinAccess(e).DoEnter;
  TEditAccess(e).SelectAll;
  TypeText(e, '10/3');
  FFix.DS.Next;
  FFix.DS.Locate('ID', 1, []);
  AssertEquals('the scroll wrote the result as it is shown', 3.33, f.AsFloat, 1e-9);
  AssertEquals('shown', '3.33', e.Text);
end;

procedure TDBNumberBoxTest.TestARequiredFieldEmptiedAndLeftPosts;
var
  e: TTyDBNumericEdit;
  f: TField;
begin
  f := FFix.DS.FieldByName('Amount');
  f.Required := True;
  e := TTyDBNumericEdit.Create(FForm);
  e.EmptyAllowed := False;
  Bound(e, 'Amount');
  FFix.DS.Locate('ID', 1, []);
  TWinAccess(e).DoEnter;
  TEditAccess(e).SelectAll;
  Key(e, VK_BACK);
  TypeText(e, '5');
  Key(e, VK_BACK);
  TWinAccess(e).DoExit;
  FFix.DS.Post;
  AssertEquals('the zero shown is what posts', 0, f.AsFloat, 1e-9);
end;

initialization
  RegisterTest(TDBNumberBoxTest);

end.
