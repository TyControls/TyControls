unit test.gtkclipboard;
{$mode objfpc}{$H+}

{ #642: on GTK the formats on the clipboard are asked for once, not whenever the program is idle.
  Needs a display and a second program on it, so the unit is empty on the other widgetsets. }

interface

{$IF DEFINED(LCLGTK2) OR DEFINED(LCLGTK3)}
uses
  Classes, SysUtils, Forms, LCLType, LCLIntf, Clipbrd, process, fpcunit, testregistry;

type
  TGtkClipboardTest = class(TTestCase)
  private
    { One poll of the clipboard. AHeld: the other program's format is there. True when the
      display was asked. }
    function PollAsks(out AHeld: Boolean): Boolean;
  published
    procedure AnUnchangedClipboardIsNotAskedAgain;
  end;
{$ENDIF}

implementation

{$IF DEFINED(LCLGTK2) OR DEFINED(LCLGTK3)}
uses
  {$IFDEF LCLGTK2}glib2,{$ELSE}LazGLib2,{$ENDIF} tyControls.PlatformWS;

const
  HoldVariable = 'TYCONTROLS_TEST_HOLD_CLIPBOARD';
  HeldFormat = 'application/x-tycontrols-test';

procedure Pump(AMs: Integer);
var
  t: QWord;
begin
  t := GetTickCount64;
  repeat
    Application.ProcessMessages;
    Sleep(5);
  until GetTickCount64 - t >= AMs;
end;

{ The LCL has no clipboard on GTK2 before a window is there. }
function ShownForm: TForm;
begin
  Result := TForm.CreateNew(nil);
  Result.SetBounds(50, 50, 200, 100);
  Result.Show;
  Pump(200);
end;

{ The other program: this one again, started with HoldVariable set (see initialization). It copies
  something and stays until it is stopped. }
procedure HoldTheClipboard;
var
  data: Integer;
begin
  Application.Initialize;
  ShownForm;
  data := 1;
  Clipboard.AddFormat(RegisterClipboardFormat(HeldFormat), data, SizeOf(data));
  Pump(30000);
  Halt(0);
end;

{ An answer of the display is waited for in GLib's loop, and what is due there runs meanwhile. }
function LoopRan(AData: gpointer): gboolean; cdecl;
begin
  PBoolean(AData)^ := True;
  Result := False;
end;

function TGtkClipboardTest.PollAsks(out AHeld: Boolean): Boolean;
var
  id: TClipboardFormat;
  ran: Boolean;
  source: guint;
begin
  Application.ProcessMessages;
  ran := False;
  source := g_timeout_add(0, @LoopRan, @ran);
  AHeld := False;
  for id in TyClipboardFormats(False) do
    if id = RegisterClipboardFormat(HeldFormat) then AHeld := True;
  Result := ran;
  if not ran then g_source_remove(source);
end;

procedure TGtkClipboardTest.AnUnchangedClipboardIsNotAskedAgain;
{ An action that can paste asks for the formats whenever the program is idle. The answer came as
  events of the display, those woke the program, and it asked again: half a processor for a window
  nobody touched. }
var
  f: TForm;
  other: TProcess;
  held, asked: Boolean;
  i: Integer;
  t: QWord;
begin
  other := nil;
  f := ShownForm;
  try
    // the LCL looks at others' clipboards again when it loses one of its own
    Clipboard.AsText := 'ours';
    Pump(200);
    PollAsks(held);
    AssertFalse('setup: the clipboard is ours', held);
    other := TProcess.Create(nil);
    other.Executable := ParamStr(0);
    for i := 1 to GetEnvironmentVariableCount do
      other.Environment.Add(GetEnvironmentString(i));
    other.Environment.Add(HoldVariable + '=1');
    other.Execute;
    asked := False;
    t := GetTickCount64;
    repeat
      Pump(50);
      if PollAsks(held) then asked := True;
    until held or (GetTickCount64 - t > 20000);
    AssertTrue('what another program copies is seen', held);
    AssertTrue('because the display was asked', asked);
    Pump(200);    // the display's word that it changed can come after that
    PollAsks(held);
    Pump(1200);   // longer than an empty answer stands
    AssertFalse('it is not asked again', PollAsks(held));
    AssertTrue('and the answer is still known', held);
    other.Terminate(0);
    other.WaitOnExit;
    // a clipboard manager may keep what the program copied, so only the asking is certain
    asked := False;
    t := GetTickCount64;
    repeat
      Pump(50);
      if PollAsks(held) then asked := True;
    until asked or (GetTickCount64 - t > 5000);
    AssertTrue('when that program is gone the display is asked again', asked);
  finally
    if (other <> nil) and other.Running then
    begin
      other.Terminate(0);
      other.WaitOnExit;
    end;
    other.Free;
    f.Free;
  end;
end;

initialization
  if GetEnvironmentVariable(HoldVariable) <> '' then HoldTheClipboard;
  RegisterTest(TGtkClipboardTest);
{$ENDIF}

end.
