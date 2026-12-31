unit test.dialogs.formfile;
{$mode objfpc}{$H+}

{ #810: a dialog designed as a form starts with other values than a TTyForm, so it needs its own
  declared defaults: a form file leaves a value out when it equals the declared default, and the
  dialog that is opened then has the value it starts with. }

interface

uses
  Classes, SysUtils, TypInfo, Controls, Forms, LResources, fpcunit, testregistry,
  tyControls.Dialogs;

type
  TDialogFormFileTest = class(TTestCase)
  private
    function Reopened(ADialog: TTyDialog): TTyDialog;
    function OpenText(const AText: string): TTyDialog;
  published
    procedure TestEveryValueOfTheFourIsThereAgain;
    procedure TestTheDefaultsAreWhatADialogStartsWith;
    procedure TestAFormFileFromBeforeOpensAsBefore;
    procedure TestAFormFileThatSaysNothingOpensAsBefore;
  end;

implementation

type
  { What the designer makes: a descendant that is read from its form file. }
  TDesignedDialog = class(TTyDialog);

function TDialogFormFileTest.OpenText(const AText: string): TTyDialog;
var
  txt: TStringStream;
  bin: TMemoryStream;
begin
  Result := TDesignedDialog.CreateNew(nil);
  txt := TStringStream.Create(AText);
  bin := TMemoryStream.Create;
  try
    LRSObjectTextToBinary(txt, bin);
    bin.Position := 0;
    bin.ReadComponent(Result);
  finally
    bin.Free;
    txt.Free;
  end;
end;

function TDialogFormFileTest.Reopened(ADialog: TTyDialog): TTyDialog;
var
  ms: TMemoryStream;
begin
  Result := TDesignedDialog.CreateNew(nil);
  ms := TMemoryStream.Create;
  try
    ms.WriteComponent(ADialog);
    ms.Position := 0;
    ms.ReadComponent(Result);
  finally
    ms.Free;
  end;
end;

procedure TDialogFormFileTest.TestEveryValueOfTheFourIsThereAgain;
var
  bad: string;

  { AValue as the Object Inspector shows it }
  procedure Check(const AName, AValue: string);
  var
    d, r: TTyDialog;
    pi: PPropInfo;
    back: string;
  begin
    d := TDesignedDialog.CreateNew(nil);
    r := nil;
    try
      pi := GetPropInfo(d, AName);
      if pi^.PropType^.Kind = tkSet then SetSetProp(d, pi, AValue)
      else SetEnumProp(d, pi, AValue);
      r := Reopened(d);
      if pi^.PropType^.Kind = tkSet then back := GetSetProp(r, pi, True)
      else back := GetEnumProp(r, pi);
      if back <> AValue then
        bad := bad + LineEnding + AName + ' = ' + AValue + ' came back as ' + back;
    finally
      r.Free;
      d.Free;
    end;
  end;

var
  p: TPosition;
  i: Integer;
begin
  bad := '';
  Check('Resizable', 'True');
  Check('Resizable', 'False');
  Check('KeyPreview', 'True');
  Check('KeyPreview', 'False');
  for p in TPosition do
    Check('Position', GetEnumName(TypeInfo(TPosition), Ord(p)));
  for i := 0 to (1 shl (Ord(High(TBorderIcon)) + 1)) - 1 do
    Check('BorderIcons', SetToString(GetPropInfo(TTyDialog, 'BorderIcons')^.PropType, i, True));
  AssertEquals('lost:' + bad, '', bad);
end;

procedure TDialogFormFileTest.TestTheDefaultsAreWhatADialogStartsWith;
var
  d: TTyDialog;
  pl: PPropList;
  pi: PPropInfo;
  n, i, seen: Integer;
  v: Int64;
  bad: string;
begin
  bad := '';
  seen := 0;
  d := TDesignedDialog.CreateNew(nil);
  try
    n := GetPropList(d, pl);
    try
      for i := 0 to n - 1 do
      begin
        pi := pl^[i];
        if not (pi^.PropType^.Kind in [tkInteger, tkChar, tkEnumeration, tkSet, tkBool]) then Continue;
        if (pi^.Default = Low(LongInt)) or (pi^.SetProc = nil) or not IsStoredProp(d, pi) then Continue;
        Inc(seen);
        v := GetOrdProp(d, pi);
        if LongInt(v) <> pi^.Default then
          bad := bad + Format(' %s(%d, declared %d)', [pi^.Name, v, pi^.Default]);
      end;
    finally
      FreeMem(pl);
    end;
  finally
    d.Free;
  end;
  AssertTrue('precondition: properties with a default were seen', seen > 10);
  AssertEquals('starts with another value than its declared default:' + bad, '', bad);
end;

procedure TDialogFormFileTest.TestAFormFileFromBeforeOpensAsBefore;
var
  d: TTyDialog;
begin
  { What a dialog saved up to now carries, whether anything was changed or not. }
  d := OpenText('object DesignedDialog: TDesignedDialog'#10
    + '  Height = 320'#10
    + '  Width = 480'#10
    + '  BorderIcons = [biSystemMenu]'#10
    + '  KeyPreview = True'#10
    + '  Position = poMainFormCenter'#10
    + '  Resizable = False'#10
    + 'end'#10);
  try
    AssertTrue('BorderIcons', d.BorderIcons = [biSystemMenu]);
    AssertTrue('KeyPreview', d.KeyPreview);
    AssertTrue('Position', d.Position = poMainFormCenter);
    AssertFalse('Resizable', d.Resizable);
  finally
    d.Free;
  end;
end;

procedure TDialogFormFileTest.TestAFormFileThatSaysNothingOpensAsBefore;
var
  d: TTyDialog;
begin
  d := OpenText('object DesignedDialog: TDesignedDialog'#10
    + '  Height = 320'#10
    + '  Width = 480'#10
    + 'end'#10);
  try
    AssertTrue('BorderIcons', d.BorderIcons = [biSystemMenu]);
    AssertTrue('KeyPreview', d.KeyPreview);
    AssertTrue('Position', d.Position = poMainFormCenter);
    AssertFalse('Resizable', d.Resizable);
  finally
    d.Free;
  end;
end;

initialization
  RegisterTest(TDialogFormFileTest);
end.
