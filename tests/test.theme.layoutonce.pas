unit test.theme.layoutonce;
{$mode objfpc}{$H+}

{ #635: a change of the theme lays a window out once, not once for every container in it -- and it
  is laid out in the new theme's sizes by the time the change returns. }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, fpcunit, testregistry,
  tyControls.Types, tyControls.Controller, tyControls.Panel, tyControls.Card, tyControls.Button;

type
  { counts the times it is told to lay its children out }
  TLayoutProbe = class(TTyCard)
  protected
    procedure AlignControls(AControl: TControl; var RemainingClientRect: TRect); override;
  public
    NLayouts: Integer;
  end;

  TTyThemeLayoutOnceTest = class(TTestCase)
  private
    FForm: TForm;
    FCtl: TTyStyleController;
    FPanels: array[0..9] of TLayoutProbe;
    FInner: TLayoutProbe;
    FHeard, FLayoutsWhenHeard: Integer;
    procedure ThemeHeard(Sender: TObject);
    procedure MakeForm(ACount: Integer);
    function Layouts: Integer;
    procedure Forget;
  protected
    procedure TearDown; override;
  published
    procedure TestTheNumberOfContainersDoesNotMatter;
    procedure TestTheNewSizesAreThereWhenTheChangeReturns;
    procedure TestTheListenersFindItLaidOut;
    procedure TestTheLayoutIsLetGoAgain;
    procedure TestAControlWithoutAWindowIsNoError;
  end;

implementation

const
  CThin = ':root { --accent: #2060c0; } TyCard { background: #ffffff; padding: 1px; }';
  CThick = ':root { --accent: #2060c0; } TyCard { background: #ffffff; padding: 9px; }';
  COther = ':root { --accent: #c02060; } TyCard { background: #eeeeff; padding: 1px; }';

procedure TLayoutProbe.AlignControls(AControl: TControl; var RemainingClientRect: TRect);
begin
  Inc(NLayouts);
  inherited AlignControls(AControl, RemainingClientRect);
end;

procedure TTyThemeLayoutOnceTest.MakeForm(ACount: Integer);
var
  i: Integer;
  b: TTyButton;
begin
  FreeAndNil(FForm);
  FillChar(FPanels, SizeOf(FPanels), 0);
  FForm := TForm.CreateNew(nil);
  FForm.Position := poDesigned;
  FForm.SetBounds(-6000, -6000, 600, 500);
  FCtl := TTyStyleController.Create(FForm);
  FCtl.LoadThemeCss(CThin);
  for i := 0 to ACount - 1 do
  begin
    FPanels[i] := TLayoutProbe.Create(FForm);
    FPanels[i].Controller := FCtl;
    FPanels[i].Align := alTop;
    FPanels[i].Height := 40;
    FPanels[i].Top := i * 40;
    FPanels[i].Parent := FForm;
    b := TTyButton.Create(FForm);
    b.Controller := FCtl;
    b.Align := alLeft;
    b.Parent := FPanels[i];
  end;
  FInner := TLayoutProbe.Create(FForm);
  FInner.Controller := FCtl;
  FInner.Align := alClient;
  FInner.Parent := FPanels[0];
  { LCL lays out a window that is there and shown: off the screen, without taking the focus }
  FForm.ShowInTaskBar := stNever;
  FForm.Visible := True;
  Application.ProcessMessages;
  Forget;
end;

procedure TTyThemeLayoutOnceTest.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TTyThemeLayoutOnceTest.Forget;
var
  i: Integer;
begin
  for i := 0 to High(FPanels) do
    if FPanels[i] <> nil then FPanels[i].NLayouts := 0;
  FInner.NLayouts := 0;
end;

function TTyThemeLayoutOnceTest.Layouts: Integer;
begin
  Result := FPanels[0].NLayouts;
end;

procedure TTyThemeLayoutOnceTest.TestTheNumberOfContainersDoesNotMatter;
var
  few, many: Integer;
begin
  MakeForm(1);
  FCtl.LoadThemeCss(COther);
  few := Layouts;
  MakeForm(10);
  FCtl.LoadThemeCss(COther);
  many := Layouts;
  AssertTrue('the theme did reach the layout', few > 0);
  AssertEquals('one card, laid out beside nine others', few, many);
end;

procedure TTyThemeLayoutOnceTest.TestTheNewSizesAreThereWhenTheChangeReturns;
var
  before: TRect;
begin
  MakeForm(3);
  before := FInner.BoundsRect;
  FCtl.LoadThemeCss(CThick);
  AssertEquals('the wider padding pushed the inner card in', before.Top + 8, FInner.Top);
  AssertEquals('from the left too', before.Left + 8, FInner.Left);
  AssertEquals('and from the right', before.Right - 8, FInner.Left + FInner.Width);
end;

procedure TTyThemeLayoutOnceTest.ThemeHeard(Sender: TObject);
begin
  Inc(FHeard);
  FLayoutsWhenHeard := FInner.Top;
end;

procedure TTyThemeLayoutOnceTest.TestTheListenersFindItLaidOut;
var
  before: Integer;
begin
  { what listens to the controller may measure the controls: they are in place by then }
  MakeForm(2);
  before := FInner.Top;
  FHeard := 0;
  FCtl.AddChangeListener(@ThemeHeard);
  try
    FCtl.LoadThemeCss(CThick);
  finally
    FCtl.RemoveChangeListener(@ThemeHeard);
  end;
  AssertTrue('it was told', FHeard > 0);
  AssertEquals('with the inner card in its new place', before + 8, FLayoutsWhenHeard);
end;

procedure TTyThemeLayoutOnceTest.TestTheLayoutIsLetGoAgain;
begin
  MakeForm(2);
  FCtl.LoadThemeCss(COther);
  FPanels[0].Height := 77;
  AssertEquals('a card resized after it moves its neighbour', 77, FPanels[1].Top);
end;

procedure TTyThemeLayoutOnceTest.TestAControlWithoutAWindowIsNoError;
var
  p: TTyPanel;
begin
  MakeForm(1);
  p := TTyPanel.Create(nil);
  try
    p.Controller := FCtl;      { no parent }
    FCtl.LoadThemeCss(COther);
    FCtl.LoadThemeCss(CThin);
  finally
    p.Free;
  end;
end;

initialization
  RegisterTest(TTyThemeLayoutOnceTest);
end.
