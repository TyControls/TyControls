unit test.popover.scale;
{$mode objfpc}{$H+}

{ #666: a popover on a monitor of another scale than the primary's. Its content is at its own
  form's scale already, so it must not be scaled along with the popup window, and it goes home at
  the scale its form has by then. What is done to a content that never leaves the form (the twin)
  is what it is held against.

  Nothing is put on the desktop, except in the few tests that need a window that is up: those
  show it passively, far off the screen. }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, fpcunit, testregistry,
  tyControls.Controller, tyControls.Popover, tyControls.PlatformWS;

type
  { The popover, with the step a test answers for. Up is every step of a showing but the window
    on the desktop; Passive puts that up too, off the screen and not activated. }
  TScalePopover = class(TTyPopover)
  protected
    procedure ShowPopupWindow; override;
  public
    Passive: Boolean;
    Fits: Boolean;       // the window is scaled to its monitor, as TCustomForm.Show begins with
    function Up: TTyPopoverGeometry;
    function Win: TForm;
  end;

  TPopoverScaleTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    FPanel: TWinControl;   // the content
    FChild: TWinControl;   // on it
    FDeep: TWinControl;    // on that, with a font of its own
    FTwin, FTwinChild, FTwinDeep: TWinControl;   // NewTwin
    FPinned, FTwinPinned: TWinControl;   // on the content, held at its right and bottom
    FPop: TScalePopover;
    procedure CheckHome(const AWhat: string);
    procedure CheckSize(const AWhat: string; AWidth, AHeight: Integer);
    procedure NewTwin;
    procedure CheckLikeTwin(const AWhat: string; AHome: Boolean);
    procedure ScaleForm(AForm: TCustomForm; AToPPI: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestScaledWithThePopupAloneItGoesBackToItsForm;
    procedure TestScaledTogetherWhileUpIsScaledOnce;
    procedure TestScaledWithItsFormAloneWhileUp;
    procedure TestHeldAtItsFormsRightWhileThatIsScaled;
    procedure TestThePopupFitsItsMonitorBeforeTheContentComes;
    {$IFDEF LCLWin32}
    procedure TestOnAMonitorOfAnotherScale;
    procedure TestShownOnAMonitorOfAnotherScaleWhileUp;
    procedure TestAnApplicationThatIsNotScaled;
    {$ENDIF}
  end;

implementation

{$IFDEF LCLWin32}
uses
  LCLType, LCLIntf, InterfaceBase, Win32Int;   // a widgetset with another scale
{$ENDIF}

const
  CW = 200;    // the content's own size and place
  CH = 100;
  CL = 20;
  CT = 30;
  CTheme = ':root { --popover-arrow-size: 8px; --popover-offset: 4px; --popover-title-gap: 6px; }'
         + ' TyPopover { background: #FFFFFF; color: #111111; border-radius: 6px;'
         + ' padding: 10px 12px; font-size: 12px; }';
  CPadX = 12;
  CPadY = 10;
  CArrow = 8;
  CFar = 20000;   // off any screen

procedure TScalePopover.ShowPopupWindow;
begin
  if Fits then Win.AutoScale;
  if Passive then TyShowPassive(Win);
end;

function TScalePopover.Up: TTyPopoverGeometry;
begin
  Result := BeginShowing(Rect(CFar + 100, 100, CFar + 180, 124),
    Rect(CFar, 0, CFar + 1920, 1040), 96);
  ShowPopupWindow;
end;

function TScalePopover.Win: TForm;
begin
  Result := PopupWindow;
end;

function NewPanel(AOwner: TComponent; AParent: TWinControl; const ABounds: TRect): TWinControl;
begin
  Result := TWinControl.Create(AOwner);
  Result.Parent := AParent;
  Result.BoundsRect := ABounds;
end;

procedure TPopoverScaleTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(CTheme);
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 640, 480);
  FPanel := NewPanel(FForm, FForm, Rect(CL, CT, CL + CW, CT + CH));
  FPanel.Visible := False;
  FChild := NewPanel(FForm, FPanel, Rect(10, 12, 110, 62));
  FDeep := NewPanel(FForm, FChild, Rect(4, 6, 44, 26));
  FDeep.Font.Height := -20;
  FPop := TScalePopover.Create(nil);
  FPop.Controller := FCtl;
  FPop.Content := FPanel;
end;

procedure TPopoverScaleTest.TearDown;
begin
  FreeAndNil(FPop);
  FreeAndNil(FForm);
  FreeAndNil(FCtl);
end;

procedure TPopoverScaleTest.CheckHome(const AWhat: string);
begin
  AssertSame(AWhat + ': on its own form', FForm, FPanel.Parent);
  AssertEquals(AWhat + ': its left', CL, FPanel.Left);
  AssertEquals(AWhat + ': its top', CT, FPanel.Top);
  CheckSize(AWhat, CW, CH);
  AssertFalse(AWhat + ': hidden, as it was', FPanel.Visible);
end;

procedure TPopoverScaleTest.CheckSize(const AWhat: string; AWidth, AHeight: Integer);
begin
  AssertEquals(AWhat + ': its width', AWidth, FPanel.Width);
  AssertEquals(AWhat + ': its height', AHeight, FPanel.Height);
end;

{ A second content of the same make that never leaves the form: what the form's scaling does to
  it is what the content has to come to. }
procedure TPopoverScaleTest.NewTwin;
begin
  FTwin := NewPanel(FForm, FForm, FPanel.BoundsRect);
  FTwin.Visible := False;
  FTwin.Anchors := FPanel.Anchors;
  FTwinChild := NewPanel(FForm, FTwin, FChild.BoundsRect);
  FTwinDeep := NewPanel(FForm, FTwinChild, FDeep.BoundsRect);
  FTwinDeep.Font.Height := FDeep.Font.Height;
  FTwinPinned := NewPanel(FForm, FTwin, Rect(130, 40, 190, 90));
  FTwinPinned.Anchors := [akRight, akBottom];
  FPinned := NewPanel(FForm, FPanel, Rect(130, 40, 190, 90));
  FPinned.Anchors := [akRight, akBottom];
end;

procedure TPopoverScaleTest.CheckLikeTwin(const AWhat: string; AHome: Boolean);
begin
  CheckSize(AWhat, FTwin.Width, FTwin.Height);
  AssertTrue(AWhat + ': what is on it', EqualRect(FTwinChild.BoundsRect, FChild.BoundsRect));
  AssertTrue(AWhat + ': and on that', EqualRect(FTwinDeep.BoundsRect, FDeep.BoundsRect));
  AssertEquals(AWhat + ': the font set there', FTwinDeep.Font.Height, FDeep.Font.Height);
  AssertEquals(AWhat + ': its scale', FTwinDeep.Font.PixelsPerInch, FDeep.Font.PixelsPerInch);
  if not AHome then Exit;
  { What is held at a right or bottom edge LCL puts there when it lays out what shows. }
  FTwin.Visible := True;
  FPanel.Visible := True;
  FForm.Left := CFar;
  TyShowPassive(FForm);
  AssertTrue(AWhat + ': its place', EqualRect(FTwin.BoundsRect, FPanel.BoundsRect));
  AssertTrue(AWhat + ': what is held at its edges, laid out',
    EqualRect(FTwinPinned.BoundsRect, FPinned.BoundsRect));
  AssertTrue(AWhat + ': on the content', FPinned.Left + FPinned.Width < FPanel.Width);
end;

procedure TPopoverScaleTest.ScaleForm(AForm: TCustomForm; AToPPI: Integer);
begin
  AForm.AutoAdjustLayout(lapAutoAdjustForDPI, AForm.PixelsPerInch, AToPPI, 0, 0);
end;

procedure TPopoverScaleTest.TestScaledWithThePopupAloneItGoesBackToItsForm;
begin
  { The popup window comes to another scale while it is up, with the content on it. That went
    home at its old size with everything on it at the new one. }
  NewTwin;
  FPop.Passive := True;
  FPop.Up;
  ScaleForm(FPop.Win, FPop.Win.PixelsPerInch * 2);
  AssertEquals('setup: scaled in the popup', 200, FChild.Width);
  FPop.Hide;
  CheckHome('home');
  CheckLikeTwin('home', True);
end;

procedure TPopoverScaleTest.TestScaledTogetherWhileUpIsScaledOnce;
var
  ppi: Integer;
begin
  NewTwin;
  FPop.Passive := True;
  FPop.Up;
  ppi := FForm.PixelsPerInch * 3 div 2;
  ScaleForm(FPop.Win, ppi);
  ScaleForm(FForm, ppi);
  FPop.Hide;
  CheckLikeTwin('home', True);
end;

procedure TPopoverScaleTest.TestScaledWithItsFormAloneWhileUp;
begin
  { The form is dragged to a monitor of another scale while the popover stays where it is. }
  NewTwin;
  FPop.Passive := True;
  FPop.Up;
  ScaleForm(FForm, FForm.PixelsPerInch * 3 div 2);
  FPop.Hide;
  CheckLikeTwin('home', True);
end;

procedure TPopoverScaleTest.TestHeldAtItsFormsRightWhileThatIsScaled;
begin
  { LCL takes the place of such a content from the form's right edge, which has moved. }
  FPanel.Anchors := [akTop, akRight];
  NewTwin;
  FPop.Passive := True;
  FPop.Up;
  ScaleForm(FForm, FForm.PixelsPerInch * 3 div 2);
  FPop.Hide;
  CheckLikeTwin('home', True);
end;

procedure TPopoverScaleTest.TestThePopupFitsItsMonitorBeforeTheContentComes;
var
  was: Boolean;
  ppi: Integer;
  geo: TTyPopoverGeometry;
  child: TRect;
begin
  { TCustomForm.Show scales a form to its monitor with everything on it. The content is at its
    form's scale already, so by then the popup window must be at its monitor's. }
  was := Application.Scaled;
  Application.Scaled := True;
  try
    child := FChild.BoundsRect;
    FPop.Up;
    FPop.Hide;
    if FPop.Win.Monitor = nil then Exit;   // a session with no display attached
    ppi := FPop.Win.Monitor.PixelsPerInch;
    AssertEquals('the first time', ppi, FPop.Win.PixelsPerInch);
    ScaleForm(FPop.Win, ppi * 2);          // as it would be after a monitor of twice the DPI
    geo := FPop.Up;
    AssertEquals('at its monitor''s scale again', ppi, FPop.Win.PixelsPerInch);
    AssertTrue('and still where it is placed', EqualRect(geo.Frame, FPop.Win.BoundsRect));
    FPop.Win.AutoScale;                    // what TCustomForm.Show begins with
    CheckSize('the content is as it was', CW, CH);
    AssertTrue('and what is on it', EqualRect(child, FChild.BoundsRect));
    FPop.Hide;
    CheckHome('home');
    AssertTrue('what is on it too', EqualRect(child, FChild.BoundsRect));
  finally
    Application.Scaled := was;
  end;
end;

{$IFDEF LCLWin32}
var
  GMonitorPPI: Integer;

type
  { Every monitor has GMonitorPPI dots to the inch. In place of the application's widgetset. }
  TOneScaleWidgetSet = class(TWin32WidgetSet)
  public
    function GetDpiForMonitor(hmonitor: HMONITOR; dpiType: TMonitorDpiType; out dpiX: UINT;
      out dpiY: UINT): HRESULT; override;
  end;

function TOneScaleWidgetSet.GetDpiForMonitor(hmonitor: HMONITOR; dpiType: TMonitorDpiType;
  out dpiX: UINT; out dpiY: UINT): HRESULT;
begin
  dpiX := GMonitorPPI;
  dpiY := GMonitorPPI;
  Result := S_OK;
end;

procedure TPopoverScaleTest.TestOnAMonitorOfAnotherScale;
var
  was: Boolean;
  real: Pointer;
  turn: Integer;

  function Px(ALogical: Integer): Integer;
  begin
    Result := MulDiv(ALogical, GMonitorPPI, 96);
  end;

begin
  { The form goes to a monitor of another scale than the primary's, which Screen.PixelsPerInch
    is, and the popover is shown there; then the form comes back. ShowAt itself, and the scaling
    TCustomForm.Show begins with. }
  NewTwin;
  was := Application.Scaled;
  real := PPointer(WidgetSet)^;
  Application.Scaled := True;
  GMonitorPPI := Screen.PixelsPerInch;
  PPointer(WidgetSet)^ := Pointer(TOneScaleWidgetSet);
  try
    FPop.Fits := True;
    for turn := 0 to 2 do
    begin
      if turn = 1 then GMonitorPPI := Screen.PixelsPerInch * 3 div 2
      else GMonitorPPI := Screen.PixelsPerInch;
      ScaleForm(FForm, GMonitorPPI);
      FPop.ShowAt(Rect(CFar + 100, 100, CFar + 180, 124));
      AssertEquals(Format('showing %d: the popup is at its monitor''s scale', [turn]), GMonitorPPI,
        FPop.Win.PixelsPerInch);
      AssertEquals(Format('showing %d: and paints at it', [turn]), GMonitorPPI,
        FPop.Win.Font.PixelsPerInch);
      CheckLikeTwin(Format('showing %d: up', [turn]), False);
      { laid out in the pixels it is painted in }
      AssertEquals(Format('showing %d: the padding', [turn]), Px(CPadX), FPanel.Left);
      AssertEquals(Format('showing %d: so wide', [turn]), FTwin.Width + 2 * Px(CPadX),
        FPop.Win.Width);
      AssertEquals(Format('showing %d: so high', [turn]),
        FTwin.Height + 2 * Px(CPadY) + Px(CArrow), FPop.Win.Height);
      FPop.Hide;
      CheckLikeTwin(Format('showing %d: home', [turn]), False);
      AssertSame(Format('showing %d: on its form', [turn]), FForm, FPanel.Parent);
    end;
    CheckHome('home in the end');
  finally
    PPointer(WidgetSet)^ := real;
    Application.Scaled := was;
  end;
end;

procedure TPopoverScaleTest.TestShownOnAMonitorOfAnotherScaleWhileUp;
var
  was: Boolean;
  real: Pointer;
begin
  { Up beside one control, and then beside another whose form is on another monitor, without
    going down between: it is the popup that scales the content then. Its own form was not.
    Passive: a window that is up lays its controls out. }
  NewTwin;
  FPop.Passive := True;
  was := Application.Scaled;
  real := PPointer(WidgetSet)^;
  Application.Scaled := True;
  GMonitorPPI := Screen.PixelsPerInch;
  PPointer(WidgetSet)^ := Pointer(TOneScaleWidgetSet);
  try
    FPop.Fits := True;
    FPop.ShowAt(Rect(CFar + 100, 100, CFar + 180, 124));
    GMonitorPPI := Screen.PixelsPerInch * 2;
    FPop.ShowAt(Rect(CFar + 300, 100, CFar + 380, 124));
    AssertEquals('scaled with the popup', 200, FChild.Width);
    CheckSize('the whole of it', 2 * CW, 2 * CH);
    AssertEquals('and laid out there', 260, FPinned.Left);
    AssertEquals('which is as wide', 2 * CW + 2 * MulDiv(CPadX, GMonitorPPI, 96), FPop.Win.Width);
    FPop.Hide;
    CheckHome('home');
    GMonitorPPI := Screen.PixelsPerInch;   // the form is on its own monitor
    CheckLikeTwin('home', True);
  finally
    PPointer(WidgetSet)^ := real;
    Application.Scaled := was;
  end;
end;

procedure TPopoverScaleTest.TestAnApplicationThatIsNotScaled;
var
  was: Boolean;
  real: Pointer;
begin
  { The LCL scales no window of it, so the popup paints at the screen's scale wherever it is. }
  was := Application.Scaled;
  real := PPointer(WidgetSet)^;
  Application.Scaled := False;
  GMonitorPPI := Screen.PixelsPerInch * 2;
  PPointer(WidgetSet)^ := Pointer(TOneScaleWidgetSet);
  try
    FPop.Fits := True;
    FPop.ShowAt(Rect(CFar + 100, 100, CFar + 180, 124));
    AssertEquals('it paints at', Screen.PixelsPerInch, FPop.Win.Font.PixelsPerInch);
    AssertEquals('and is laid out at the same', MulDiv(CPadX, Screen.PixelsPerInch, 96), FPanel.Left);
    CheckSize('the content is left alone', CW, CH);
  finally
    PPointer(WidgetSet)^ := real;
    Application.Scaled := was;
  end;
end;
{$ENDIF}

initialization
  RegisterTest(TPopoverScaleTest);
end.
