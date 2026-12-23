unit test.monitorscale;
{$mode objfpc}{$H+}

{ A second monitor at another scale, on a machine with one. The LCL scales a window to its monitor
  by what the widgetset answers for GetDpiForMonitor, so a widgetset that answers another number
  is all it takes: every monitor is at that scale then, while Screen.PixelsPerInch is still the
  primary one's. Only the Win32 widgetset is replaced here; on another one the tests that ask for
  this do nothing. A helper, it registers no tests. }

interface

uses
  Forms;

{ Every monitor at APPI from here on, and the application scaled per monitor. False where there is
  no replacement for the widgetset; nothing is changed then. }
function BeginMonitorScale(APPI: Integer): Boolean;
{ Another scale, between Begin and End. }
procedure ChangeMonitorScale(APPI: Integer);
procedure EndMonitorScale;
{ AForm brought to that scale, as the LCL brings a form that is moved to such a monitor. }
procedure ScaleFormToMonitor(AForm: TCustomForm);

implementation

uses
  Controls{$IFDEF LCLWin32}, LCLType, LCLIntf, InterfaceBase, Win32Int{$ENDIF};

var
  GPPI: Integer = 96;

procedure ChangeMonitorScale(APPI: Integer);
begin
  GPPI := APPI;
end;

procedure ScaleFormToMonitor(AForm: TCustomForm);
begin
  AForm.AutoAdjustLayout(lapAutoAdjustForDPI, AForm.PixelsPerInch, GPPI, 0, 0);
end;

{$IFDEF LCLWin32}
type
  TOneScaleWidgetSet = class(TWin32WidgetSet)
  public
    function GetDpiForMonitor(hmonitor: HMONITOR; dpiType: TMonitorDpiType; out dpiX: UINT;
      out dpiY: UINT): HRESULT; override;
  end;

var
  GReal: Pointer = nil;
  GWasScaled: Boolean;

function TOneScaleWidgetSet.GetDpiForMonitor(hmonitor: HMONITOR; dpiType: TMonitorDpiType;
  out dpiX: UINT; out dpiY: UINT): HRESULT;
begin
  dpiX := GPPI;
  dpiY := GPPI;
  Result := S_OK;
end;

function BeginMonitorScale(APPI: Integer): Boolean;
begin
  Result := True;
  GPPI := APPI;
  GWasScaled := Application.Scaled;
  Application.Scaled := True;
  GReal := PPointer(WidgetSet)^;
  PPointer(WidgetSet)^ := Pointer(TOneScaleWidgetSet);
end;

procedure EndMonitorScale;
begin
  if GReal = nil then Exit;
  PPointer(WidgetSet)^ := GReal;
  GReal := nil;
  Application.Scaled := GWasScaled;
end;
{$ELSE}
function BeginMonitorScale(APPI: Integer): Boolean;
begin
  Result := False;
end;

procedure EndMonitorScale;
begin
end;
{$ENDIF}

end.
