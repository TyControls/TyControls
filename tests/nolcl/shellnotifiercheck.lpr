program shellnotifiercheck;
{ #547. The notifier tests (TVclShellNotifierTest, tests/test.shell.notifier.pas) without the
  LCL and without a display, so they can be run by hand on Linux (inotify) as well as on
  Windows. The gate and tytests do not build this; the Windows suite runs the same tests
  inside tytests. The fpc command lines are in the header of tests/test.shell.notifier.pas. }
{$mode objfpc}{$H+}
uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Classes, consoletestrunner, test.shell.notifier;
var
  App: TTestRunner;
begin
  DefaultFormat := fPlain;
  DefaultRunAllTests := True;
  App := TTestRunner.Create(nil);
  App.Initialize;
  App.Run;
  App.Free;
end.
