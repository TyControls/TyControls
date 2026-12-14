unit shutdownform;

{$mode objfpc}{$H+}

{ The probe's form: says in the log when the chrome is re-applied after the main program has
  ended, that is during unit finalization. }

interface

uses
  Classes, SysUtils, Forms, tyControls.Form, shutdownprobelog;

type
  TShutdownForm = class(TTyForm)
  protected
    procedure ChromeThemeChanged; override;
  public
    Tag2: string;
  end;

implementation

procedure TShutdownForm.ChromeThemeChanged;
begin
  if GMainDone then ProbeLog('rethemed during shutdown: ' + Tag2);
  inherited ChromeThemeChanged;
end;

end.
