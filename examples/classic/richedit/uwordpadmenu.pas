unit uwordpadmenu;

{ Where TyWordpad's About command sits. Windows and Linux keep it in the Help menu, the last
  menu of the bar. macOS keeps it in the application menu, and the form hands its menu to the
  system there (TTyForm.MenuBar), so the item only has to be in the right place: the LCL makes
  the top-level item whose caption is the Apple logo the application menu, and adds Services,
  Hide and Quit below what it holds. }

{$mode objfpc}{$H+}

interface

uses
  Classes, Menus;

const
  { U+F8FF, the Apple logo. }
  CWordpadAppleMenu = #$EF#$A3#$BF;

{ Moves AAbout into AMenu's application menu, which is made as the first menu when there is
  none, and hides AHelp when that leaves it nothing to show. }
procedure WordpadAboutToApplicationMenu(AMenu: TMainMenu; AAbout, AHelp: TMenuItem);

implementation

procedure WordpadAboutToApplicationMenu(AMenu: TMainMenu; AAbout, AHelp: TMenuItem);
var
  app, item: TMenuItem;
  i: Integer;
  shown: Boolean;
begin
  app := nil;
  for i := 0 to AMenu.Items.Count - 1 do
    if AMenu.Items[i].Caption = CWordpadAppleMenu then
    begin
      app := AMenu.Items[i];
      Break;
    end;
  if app = nil then
  begin
    app := TMenuItem.Create(AMenu);
    app.Caption := CWordpadAppleMenu;
    AMenu.Items.Insert(0, app);
  end;
  if AAbout.Parent <> app then
  begin
    if AAbout.Parent <> nil then AAbout.Parent.Remove(AAbout);
    app.Add(AAbout);
  end;
  if AHelp = nil then Exit;
  // from the end: a line with no command after it divides nothing
  shown := False;
  for i := AHelp.Count - 1 downto 0 do
  begin
    item := AHelp.Items[i];
    if not item.Visible then Continue;
    if not item.IsLine then
    begin
      shown := True;
      Break;
    end;
    item.Visible := False;
  end;
  AHelp.Visible := shown;
end;

end.
