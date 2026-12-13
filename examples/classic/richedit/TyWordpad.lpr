program TyWordpad;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, umain, LCLTranslator, SysUtils;


{ The project resource: the XP manifest with its DPI-awareness declaration. }
{$R *.res}

function LangDir(const ACatalogue: string = 'TyWordpad'): string;
var Dir: string; i: Integer;
begin
  Dir := ExtractFilePath(ExpandFileName(ParamStr(0)));
  for i := 1 to 8 do
  begin
    if FileExists(Dir + 'languages' + PathDelim + ACatalogue + '.zh_CN.po') then
      Exit(Dir + 'languages' + PathDelim);
    Dir := ExtractFilePath(ExcludeTrailingPathDelimiter(Dir));
    if Dir = '' then Break;
  end;
  Result := 'languages' + PathDelim;
end;


begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Title := 'TyWordpad';
  Application.Initialize;
  SetDefaultLang('', LangDir);
  TranslateUnitResourceStringsEx('', LangDir, 'tycontrols', 'tyControls.StrConsts');
  TranslateUnitResourceStringsEx('', LangDir('tycontrols.print.strconsts'),
    'tycontrols.print.strconsts.po', 'tyControls.Print.StrConsts');
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
