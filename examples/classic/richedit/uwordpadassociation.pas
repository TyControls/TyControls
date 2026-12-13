unit uwordpadassociation;

{ Only the two explicit Windows settings commands call into this unit.
  Never write a default value for an extension or change UserChoice. }

{$mode objfpc}{$H+}

interface

{$IFDEF MSWINDOWS}
procedure RegisterWordpad;
procedure UnregisterWordpad;
{$ENDIF}

implementation

{$IFDEF MSWINDOWS}
uses
  Windows, Registry, ShellApi, ShlObj, SysUtils;

const
  App = 'TyWordpad';
  ProgID = 'TyWordpad.Document';
  ClassesKey = 'Software\Classes\';
  Registered = 'Software\RegisteredApplications';
  Capabilities = 'Software\TyWordpad\Capabilities';
  Extensions: array[0..5] of string = ('.rtf', '.txt', '.md', '.markdown', '.html', '.htm');

resourcestring
  rsRegistrationError = 'Windows could not update the list of applications.';
  rsOpenDefaults = 'Open Default apps in Windows Settings and choose TyWordpad for the file types you want.';

procedure RegisterWordpad;
var
  reg: TRegistry;
  ext, exe: string;

  procedure Put(const Key, Name, Value: string);
  begin
    if not reg.OpenKey(Key, True) then raise Exception.Create(rsRegistrationError);
    try
      reg.WriteString(Name, Value);
    finally
      reg.CloseKey;
    end;
  end;

begin
  exe := '"' + ExpandFileName(ParamStr(0)) + '"';
  reg := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    reg.RootKey := HKEY_CURRENT_USER;
    Put(ClassesKey + ProgID, '', App);
    Put(ClassesKey + ProgID + '\DefaultIcon', '', exe + ',0');
    Put(ClassesKey + ProgID + '\shell\open\command', '', exe + ' "%1"');
    Put(Capabilities, 'ApplicationName', App);
    Put(Capabilities, 'ApplicationDescription', 'TyWordpad (RTF, TXT, Markdown, HTML)');
    Put(Capabilities, 'ApplicationIcon', exe + ',0');
    for ext in Extensions do
    begin
      Put(Capabilities + '\FileAssociations', ext, ProgID);
      Put(ClassesKey + ext + '\OpenWithProgids', ProgID, '');
    end;
    Put(Registered, App, Capabilities);
  finally
    reg.Free;
  end;
  SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, nil, nil);
  if ShellExecuteW(0, 'open', 'ms-settings:defaultapps?registeredAppUser=TyWordpad',
       nil, nil, SW_SHOWNORMAL) <= 32 then raise Exception.Create(rsOpenDefaults);
end;

procedure UnregisterWordpad;
var
  reg: TRegistry;
  ext: string;

  procedure RemoveValue(const Key, Name: string);
  begin
    if not reg.KeyExists(Key) then Exit;
    if not reg.OpenKey(Key, False) then raise Exception.Create(rsRegistrationError);
    try
      if reg.ValueExists(Name) and not reg.DeleteValue(Name) then
        raise Exception.Create(rsRegistrationError);
    finally
      reg.CloseKey;
    end;
  end;

  procedure RemoveKey(const Key: string);
  begin
    if reg.KeyExists(Key) and not reg.DeleteKey(Key) then
      raise Exception.Create(rsRegistrationError);
  end;

begin
  reg := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    reg.RootKey := HKEY_CURRENT_USER;
    RemoveValue(Registered, App);
    for ext in Extensions do RemoveValue(ClassesKey + ext + '\OpenWithProgids', ProgID);
    RemoveKey(Capabilities + '\FileAssociations');
    RemoveKey(Capabilities);
    RemoveKey(ClassesKey + ProgID + '\shell\open\command');
    RemoveKey(ClassesKey + ProgID + '\shell\open');
    RemoveKey(ClassesKey + ProgID + '\shell');
    RemoveKey(ClassesKey + ProgID + '\DefaultIcon');
    RemoveKey(ClassesKey + ProgID);
  finally
    reg.Free;
  end;
  SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, nil, nil);
end;
{$ENDIF}

end.
