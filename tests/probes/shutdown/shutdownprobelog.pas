unit shutdownprobelog;

{$mode objfpc}{$H+}

{ The probe's log: one line per call, appended to GLogFile. No tyControls unit here, so a unit
  that uses this one is not initialized after tyControls.Controller on its account. }

interface

var
  GMainDone: Boolean = False;
  GLogFile: string = '';

procedure ProbeLog(const S: string);

implementation

uses
  SysUtils;

procedure ProbeLog(const S: string);
var
  f: TextFile;
begin
  if GLogFile = '' then Exit;
  AssignFile(f, GLogFile);
  if FileExists(GLogFile) then Append(f) else Rewrite(f);
  WriteLn(f, S);
  CloseFile(f);
end;

end.
