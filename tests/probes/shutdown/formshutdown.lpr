program formshutdown;

{$mode objfpc}{$H+}

{ A2 of the TTyForm overhaul (#568): nothing is re-themed while the application shuts down.

  tyControls.Controller's finalization frees the default controller. Forms owned by Application
  are freed before that (LCL's exit procedure), but a form that outlives it -- here two forms
  without an owner, held by probeholder, which is finalized after tyControls.Controller -- is
  told the controller is going (when it asked to be: ApplyChromeTheme(TyDefaultController)
  does) and is freed later with its binding pointing at a freed controller. Neither may
  re-create a controller, rebind or re-apply its chrome.

  Run on a hidden desktop with HEAPTRC=log=<dir>/heap.txt. Writes formshutdown.log next to the
  exe: a "rethemed during shutdown: ..." line for every chrome re-apply after the main program
  ended. heap.txt says how many blocks were never freed: a controller re-created during
  finalization never is. Application-owned forms are in the run too, to show they are gone
  before any of it. }

uses
  Interfaces, Classes, SysUtils, Forms, ExtCtrls, shutdownprobelog, probeholder,
  tyControls.Controller, tyControls.Form, shutdownform;

type
  TQuit = class
    procedure Tick(Sender: TObject);
  end;

procedure TQuit.Tick(Sender: TObject);
begin
  TTimer(Sender).Enabled := False;
  Application.Terminate;
end;

function NewForm(AOwner: TComponent; const ATag: string; AExplicit: Boolean; ALeft: Integer): TShutdownForm;
begin
  Result := TShutdownForm.CreateNew(AOwner);
  Result.Tag2 := ATag;
  Result.SetBounds(ALeft, 10, 200, 150);
  if AExplicit then Result.ApplyChromeTheme(TyDefaultController);   // a free notification on it
  Result.Show;
end;

var
  quit: TQuit;
  timer: TTimer;
begin
  GLogFile := ExtractFilePath(ParamStr(0)) + 'formshutdown.log';
  DeleteFile(GLogFile);
  Application.Initialize;
  NewForm(Application, 'app-owned explicit', True, 10);
  NewForm(Application, 'app-owned fallback', False, 220);
  GHeldExplicit := NewForm(nil, 'held explicit', True, 430);
  GHeldFallback := NewForm(nil, 'held fallback', False, 640);
  quit := TQuit.Create;
  timer := TTimer.Create(nil);
  timer.Interval := 300;
  timer.OnTimer := @quit.Tick;
  timer.Enabled := True;
  Application.Run;
  timer.Free;
  quit.Free;
  ProbeLog('main done');
  GMainDone := True;
end.
