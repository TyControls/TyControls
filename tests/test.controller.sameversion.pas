unit test.controller.sameversion;
{ #543: a control goes to another controller whose theme has been loaded as often, so that both
  have the same version. What it had worked out under the first one was taken for the second's:
  its own StyleOverride, where that names a token of the theme, and the size AutoSize gave it. }
{$mode objfpc}{$H+}
interface

uses
  Classes, SysUtils, Controls, Forms, Graphics, ExtCtrls, fpcunit, testregistry,
  tyControls.Types, tyControls.Controller, tyControls.Base, tyControls.Edit, tyControls.TyLabel,
  tyControls.Alert, tyControls.Badge, tyControls.Form;

type
  TSameVersionTest = class(TTestCase)
  private
    FHost: TForm;
    FPanel: TPanel;           // has a window to sit in, so that LCL sizes what is on it
    FA, FB: TTyStyleController;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAControlsOwnStyle;
    procedure TestAGraphicControlsOwnStyle;
    procedure TestAnAlertsOwnStyle;
    procedure TestAFormsOwnStyle;
    procedure TestTheSizeIsFittedAgain;
    procedure TestWhenTheControllerIsFreed;
  end;

implementation

type
  TEditAcc = class(TTyEdit);
  TLabelAcc = class(TTyLabel);
  TAlertAcc = class(TTyAlert);

const
  cOverride = 'background: var(--probe);';

procedure TSameVersionTest.SetUp;
begin
  FA := TTyStyleController.Create(nil);
  FB := TTyStyleController.Create(nil);
  FA.LoadThemeCss(':root { --probe: #FF0000; } TyForm { background: #203040; } '
    + 'TyLabel { color: #000000; font-size: 12px; } TyBadge { font-size: 12px; padding: 2px; }');
  FB.LoadThemeCss(':root { --probe: #00FF00; } TyForm { background: #506070; } '
    + 'TyLabel { color: #000000; font-size: 40px; } TyBadge { font-size: 40px; padding: 2px; }');
  AssertEquals('setup: the same version', FA.Model.ThemeVersion, FB.Model.ThemeVersion);
  FHost := TForm.CreateNew(nil);
  FPanel := TPanel.Create(nil);
  FPanel.ParentWindow := FHost.Handle;
  FPanel.SetBounds(0, 0, 600, 400);
end;

procedure TSameVersionTest.TearDown;
begin
  FreeAndNil(FPanel);
  FreeAndNil(FHost);
  FreeAndNil(FA);
  FreeAndNil(FB);
end;

procedure TSameVersionTest.TestAControlsOwnStyle;
var
  c: TEditAcc;
begin
  c := TEditAcc(TTyEdit.Create(FPanel));
  c.Controller := FA;
  c.StyleOverride := cOverride;
  AssertEquals('under A', 'FFFF0000', IntToHex(c.CurrentStyle.Background.Color, 8));
  c.Controller := FB;
  AssertEquals('under B', 'FF00FF00', IntToHex(c.CurrentStyle.Background.Color, 8));
end;

procedure TSameVersionTest.TestAGraphicControlsOwnStyle;
var
  c: TLabelAcc;
begin
  c := TLabelAcc(TTyLabel.Create(FPanel));
  c.Controller := FA;
  c.StyleOverride := cOverride;
  AssertEquals('under A', 'FFFF0000', IntToHex(c.CurrentStyle.Background.Color, 8));
  c.Controller := FB;
  AssertEquals('under B', 'FF00FF00', IntToHex(c.CurrentStyle.Background.Color, 8));
end;

procedure TSameVersionTest.TestAnAlertsOwnStyle;
var
  c: TAlertAcc;
begin
  c := TAlertAcc(TTyAlert.Create(FPanel));
  c.Controller := FA;
  c.StyleOverride := cOverride;
  AssertEquals('under A', 'FFFF0000', IntToHex(c.AlertStyle.Background.Color, 8));
  c.Controller := FB;
  AssertEquals('under B', 'FF00FF00', IntToHex(c.AlertStyle.Background.Color, 8));
end;

procedure TSameVersionTest.TestAFormsOwnStyle;
var
  f: TTyForm;
begin
  f := TTyForm.CreateNew(nil);
  try
    f.StyleOverride := cOverride;
    f.Controller := FA;
    AssertEquals('under A', Integer(TColor($0000FF)), Integer(f.Color));
    f.Controller := FB;
    AssertEquals('under B', Integer(TColor($00FF00)), Integer(f.Color));
  finally
    f.Free;
  end;
end;

procedure TSameVersionTest.TestTheSizeIsFittedAgain;
var
  b: TTyBadge;
  w, h: Integer;
begin
  b := TTyBadge.Create(FPanel);
  b.Controller := FA;
  b.Caption := 'New';
  b.AutoSize := True;
  b.Parent := FPanel;
  h := b.Height;
  w := b.Width;
  b.Controller := FB;
  AssertTrue(Format('higher (%d, was %d)', [b.Height, h]), b.Height > h + 10);
  b.Controller := FA;
  AssertEquals('and back', h, b.Height);
  AssertEquals('as wide too', w, b.Width);
end;

{ A control whose controller is freed goes by the default one. }
procedure TSameVersionTest.TestWhenTheControllerIsFreed;
var
  c: TEditAcc;
  own: string;
begin
  c := TEditAcc(TTyEdit.Create(FPanel));
  c.Controller := FA;
  c.StyleOverride := 'background: var(--accent);';
  FA.Model.SetVarOverride('accent', '#123456');
  AssertEquals('setup', 'FF123456', IntToHex(c.CurrentStyle.Background.Color, 8));
  own := IntToHex(TyDefaultController.Model.ResolveColorToken('--accent', 0), 8);
  FreeAndNil(FA);
  AssertEquals('the default theme''s', own, IntToHex(c.CurrentStyle.Background.Color, 8));
end;

initialization
  RegisterTest(TSameVersionTest);
end.
