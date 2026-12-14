unit probeholder;

{$mode objfpc}{$H+}

{ Holds two forms the program creates without an owner and frees them in this unit's
  finalization. The unit uses no tyControls unit and comes before them in the program's uses:
  it is initialized before tyControls.Controller and so finalized AFTER it -- the forms live on
  past the moment the default controller is freed. (Forms owned by Application are freed
  earlier, by the exit procedure LCL installs, TApplication.DoBeforeFinalization, before any
  unit is finalized.) }

interface

uses
  Classes, Forms;

var
  GHeldExplicit, GHeldFallback: TForm;

implementation

uses
  shutdownprobelog;

initialization
finalization
  ProbeLog('holder: freeing its forms');
  GHeldExplicit.Free;
  GHeldFallback.Free;
  ProbeLog('holder: done');
end.
