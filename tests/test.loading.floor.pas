unit test.loading.floor;
{$mode objfpc}{$H+}

{ #627: while a form is read, a control's size floor -- which takes measuring its caption -- is
  worked out once, when everything it depends on has arrived, and not again at each property. }

interface

uses
  Classes, SysUtils, Controls, Forms, fpcunit, testregistry,
  tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.TyLabel, tyControls.Button,
  tyControls.CheckBox;

type
  TFloorLabel = class(TTyLabel)
  protected
    procedure DoUpdateSizeConstraints; override;
  public
    NFloors: Integer;
  end;

  TFloorButton = class(TTyButton)
  protected
    procedure DoUpdateSizeConstraints; override;
  public
    NFloors: Integer;
    NWhileRead: Integer;   // of them, while the form was still being read
  end;

  TTyLoadingFloorTest = class(TTestCase)
  private
    { a form as the designer writes it, read into a new one }
    function ReadBack(AForm: TForm): TForm;
    function MakeForm: TForm;
  published
    procedure TestTheFloorIsWorkedOutOnce;
    procedure TestItIsTheFloorOfAControlMadeInCode;
    procedure TestATooSmallControlIsAsLargeAsItWas;
    procedure TestAChangeAfterwardsMovesIt;
  end;

implementation

var
  WidgetSetReady: Boolean = False;

procedure NeedWidgetSet;
begin
  if WidgetSetReady then Exit;
  Forms.Application.Initialize;
  WidgetSetReady := True;
end;

procedure TFloorLabel.DoUpdateSizeConstraints;
begin
  Inc(NFloors);
  inherited DoUpdateSizeConstraints;
end;

procedure TFloorButton.DoUpdateSizeConstraints;
begin
  Inc(NFloors);
  if csLoading in ComponentState then Inc(NWhileRead);
  inherited DoUpdateSizeConstraints;
end;

function TTyLoadingFloorTest.MakeForm: TForm;
var
  l: TFloorLabel;
  b: TFloorButton;
  c: TTyCheckBox;
begin
  Result := TForm.CreateNew(nil);
  Result.Name := 'F';
  Result.SetBounds(0, 0, 400, 300);
  l := TFloorLabel.Create(Result);
  l.Name := 'L';
  l.Parent := Result;
  l.SetBounds(10, 10, 200, 60);
  l.Caption := 'A caption of some length';
  l.WordWrap := True;
  l.ShowAccelChar := False;
  l.StyleOverride := 'font-size: 15px; font-weight: 700;';
  l.StyleClass := 'title';
  b := TFloorButton.Create(Result);
  b.Name := 'B';
  b.Parent := Result;
  b.SetBounds(10, 100, 220, 50);
  b.Caption := 'A button with a long caption';
  b.StyleOverride := 'font-size: 17px; padding: 6px 20px;';
  b.StyleClass := 'primary';
  c := TTyCheckBox.Create(Result);
  c.Name := 'C';
  c.Parent := Result;
  c.SetBounds(10, 180, 250, 40);
  c.Caption := 'A check box';
  c.StyleOverride := 'font-size: 21px;';
end;

function TTyLoadingFloorTest.ReadBack(AForm: TForm): TForm;
var
  ms: TMemoryStream;
begin
  ms := TMemoryStream.Create;
  try
    ms.WriteComponent(AForm);
    ms.Position := 0;
    Result := TForm.CreateNew(nil);
    ms.ReadComponent(Result);
  finally
    ms.Free;
  end;
end;

procedure TTyLoadingFloorTest.TestTheFloorIsWorkedOutOnce;
var
  f, back: TForm;
begin
  NeedWidgetSet;
  f := MakeForm;
  back := nil;
  try
    back := ReadBack(f);
    AssertEquals('the label', 1, (back.FindComponent('L') as TFloorLabel).NFloors);
    { A button is worked out again after the reading: its own Loaded refits it to the style, and
      the colour a GTK3 window is erased with is set then. How often is the widgetset's affair;
      while the form is read it is never. }
    AssertEquals('the button, while the form is read', 0,
      (back.FindComponent('B') as TFloorButton).NWhileRead);
    AssertTrue('the button, afterwards', (back.FindComponent('B') as TFloorButton).NFloors > 0);
  finally
    back.Free;
    f.Free;
  end;
end;

procedure TTyLoadingFloorTest.TestItIsTheFloorOfAControlMadeInCode;
const
  cNames: array[0..2] of string = ('L', 'B', 'C');
var
  f, back: TForm;
  a, b: TControl;
  i: Integer;
begin
  NeedWidgetSet;
  f := MakeForm;
  back := nil;
  try
    back := ReadBack(f);
    for i := 0 to High(cNames) do
    begin
      a := f.FindComponent(cNames[i]) as TControl;
      b := back.FindComponent(cNames[i]) as TControl;
      AssertTrue(cNames[i] + ' has a floor', a.Constraints.EffectiveMinHeight > 0);
      AssertEquals(cNames[i] + ': height', a.Constraints.EffectiveMinHeight, b.Constraints.EffectiveMinHeight);
      AssertEquals(cNames[i] + ': width', a.Constraints.EffectiveMinWidth, b.Constraints.EffectiveMinWidth);
      AssertTrue(cNames[i] + ': the same place and size', (a.Left = b.Left) and (a.Top = b.Top)
        and (a.Width = b.Width) and (a.Height = b.Height));
    end;
  finally
    back.Free;
    f.Free;
  end;
end;

procedure TTyLoadingFloorTest.TestATooSmallControlIsAsLargeAsItWas;
var
  f, back: TForm;
  b: TFloorButton;
  s: TStringStream;
  bin: TMemoryStream;
  text: string;
begin
  { a form file from before the theme's font grew: the size in it is under the floor }
  NeedWidgetSet;
  f := MakeForm;
  back := TForm.CreateNew(nil);
  bin := TMemoryStream.Create;
  s := TStringStream.Create('');
  try
    bin.WriteComponent(f);
    bin.Position := 0;
    ObjectBinaryToText(bin, s);
    text := StringReplace(s.DataString, 'Width = 220', 'Width = 30', []);
    text := StringReplace(text, 'Height = 50', 'Height = 5', []);
    AssertTrue('the sizes were there to change', text <> s.DataString);
    s.Free;
    s := TStringStream.Create(text);
    bin.Clear;
    ObjectTextToBinary(s, bin);
    bin.Position := 0;
    bin.ReadComponent(back);
    b := back.FindComponent('B') as TFloorButton;
    { LCL applies a floor as it lays a window out: shown, off the screen }
    back.Position := poDesigned;
    back.SetBounds(-6000, -6000, 400, 300);
    back.Visible := True;
    Application.ProcessMessages;
    AssertEquals('brought up to the floor', b.Constraints.EffectiveMinWidth, b.Width);
    AssertEquals('in height too', b.Constraints.EffectiveMinHeight, b.Height);
    AssertEquals('from where it stands', 10, b.Left);
  finally
    s.Free;
    bin.Free;
    back.Free;
    f.Free;
  end;
end;

procedure TTyLoadingFloorTest.TestAChangeAfterwardsMovesIt;
var
  f, back: TForm;
  b: TFloorButton;
  before: Integer;
begin
  NeedWidgetSet;
  f := MakeForm;
  back := nil;
  try
    back := ReadBack(f);
    b := back.FindComponent('B') as TFloorButton;
    before := b.Constraints.EffectiveMinWidth;
    b.Caption := b.Caption + ' and then some more of it';
    AssertTrue('a longer caption, a wider floor', b.Constraints.EffectiveMinWidth > before);
  finally
    back.Free;
    f.Free;
  end;
end;

initialization
  RegisterClasses([TFloorLabel, TFloorButton, TTyCheckBox]);
  RegisterTest(TTyLoadingFloorTest);
end.
