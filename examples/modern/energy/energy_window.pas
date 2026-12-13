unit energy_window;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Types, Forms, Controls, ExtCtrls, LCLType,
  tyControls.Form, tyControls.Panel, tyControls.PaintPanel, tyControls.TyLabel,
  tyControls.Controller, tyControls.Painter, tyControls.ComboBox, tyControls.Segmented,
  tyControls.Chart, tyControls.Sparkline, tyControls.ProgressBar,
  tyControls.GlyphButtons, tyControls.Icons.Lucide, energy_data, energy_visuals;

type
  TEnergyForm = class(TTyForm)
    WindowBar: TTyTitleBar;
    AccentPicker: TTyComboBox;
    Surface: TTyPanel;
    HeaderPanel, MetricsPanel, SupplyPanel, SolarPanel, FlowPanel, StoragePanel,
      ZonesPanel, EnergyPanel, ComparePanel, EventsPanel: TTyPaintPanel;
    PauseButton, ModeButton, FullScreenButton: TTyGlyphButton;
    LoadTrend, PeakTrend, EnergyTrend, SolarTrend, CostTrend, OnlineTrend: TTySparkline;
    MixChart: TTyChart;
    TotalLabel, UnitLabel: TTyLabel;
    ProductionBar, ResearchBar, OfficeBar, UtilityBar, WarehouseBar: TTyProgressBar;
    PeriodSwitch: TTySegmented;
    PreviewTheme: TTyStyleController;
    Icons: TTyLucideIconFont;
    Replay: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ModeButtonClick(Sender: TObject);
    procedure AccentChange(Sender: TObject);
    procedure PauseButtonClick(Sender: TObject);
    procedure FullScreenButtonClick(Sender: TObject);
    procedure PeriodChange(Sender: TObject);
    procedure ReplayTimer(Sender: TObject);
    procedure PaintTile(Sender: TObject; APainter: TTyPainter; const AContent: TRect);
  private
    FPanels: array[TTile] of TTyPaintPanel;
    FTitles: array[TTile] of string;
    FTrends: array[0..5] of TTySparkline;
    FBars: array[0..4] of TTyProgressBar;
    FVisuals: TEnergyVisuals;
    FReadings: TReadings;
    FElapsed, FLastTick: QWord;
    FPreviousState: TWindowState;
    {$IFDEF LCLWin32}
    FPreviousBounds: TRect;
    {$ENDIF}
    FReady, FFullScreen: Boolean;
    procedure Appearance(ADark: Boolean);
    procedure UpdateReadings;
  public
    procedure AfterConstruction; override;
  end;

var
  EnergyForm: TEnergyForm;

implementation

uses
  Math, modern_design_theme;

{$R *.lfm}

resourcestring
  rsBlue = 'Blue';
  rsJade = 'Jade';
  rsViolet = 'Violet';
  rsAmber = 'Amber';
  rsResume = 'Resume simulation';
  rsPause = 'Pause simulation';
  rsDark = 'Switch to dark mode';
  rsLight = 'Switch to light mode';
  rsEnter = 'Full screen (F11)';
  rsLeave = 'Exit full screen (Esc)';
  rsDay = 'Day';
  rsWeek = 'Week';
  rsMonth = 'Month';

procedure TEnergyForm.AfterConstruction;
begin
  UseRuntimeTheme(Self, PreviewTheme);
  inherited AfterConstruction;
end;

procedure TEnergyForm.FormCreate(Sender: TObject);
var
  Section: TTile;
  I: Integer;
begin
  Controller := TyDefaultController;
  FVisuals := TEnergyVisuals.Create(Icons);
  FPanels[etHeader] := HeaderPanel;
  FPanels[etMetrics] := MetricsPanel;
  FPanels[etSupply] := SupplyPanel;
  FPanels[etSolar] := SolarPanel;
  FPanels[etFlow] := FlowPanel;
  FPanels[etStorage] := StoragePanel;
  FPanels[etZones] := ZonesPanel;
  FPanels[etEnergy] := EnergyPanel;
  FPanels[etCompare] := ComparePanel;
  FPanels[etEvents] := EventsPanel;
  for Section := Low(TTile) to High(TTile) do
  begin
    // Keep translated panel captions visible in the designer. At runtime
    // they are painted once with the title marker, scaled to the display.
    FTitles[Section] := FPanels[Section].Caption;
    FPanels[Section].Caption := '';
    FPanels[Section].Tag := Ord(Section);
  end;
  FTrends[0] := LoadTrend;
  FTrends[1] := PeakTrend;
  FTrends[2] := EnergyTrend;
  FTrends[3] := SolarTrend;
  FTrends[4] := CostTrend;
  FTrends[5] := OnlineTrend;
  FBars[0] := ProductionBar;
  FBars[1] := ResearchBar;
  FBars[2] := OfficeBar;
  FBars[3] := UtilityBar;
  FBars[4] := WarehouseBar;
  for I := 0 to 2 do MixChart.Categories.Add(SupplyName(I));
  AccentPicker.Items.Add(rsBlue);
  AccentPicker.Items.Add(rsJade);
  AccentPicker.Items.Add(rsViolet);
  AccentPicker.Items.Add(rsAmber);
  AccentPicker.ItemIndex := 0;
  PeriodSwitch.Items[0] := rsDay;
  PeriodSwitch.Items[1] := rsWeek;
  PeriodSwitch.Items[2] := rsMonth;
  PeriodSwitch.ItemIndex := 0;
  PeakTrend.SetValues([2190, 2420, 2580, 3110, 3450, 3690, 4100, 4240, PeakLoad, PeakLoad, PeakLoad]);
  FReady := True;
  Appearance(Controller.Mode = 'dark');
  FormResize(Self);
  UpdateReadings;
  FLastTick := GetTickCount64;
  Replay.Enabled := True;
end;

procedure TEnergyForm.FormShow(Sender: TObject);
var
  Area: TRect;
begin
  OnShow := nil;
  Area := Monitor.WorkareaRect;
  if (Width > Area.Width) or (Height > Area.Height) then
  begin
    Constraints.MinWidth := Min(Constraints.MinWidth, Area.Width);
    Constraints.MinHeight := Min(Constraints.MinHeight, Area.Height);
    Width := Min(Width, Area.Width);
    Height := Min(Height, Area.Height);
    Left := Area.Left + (Area.Width - Width) div 2;
    Top := Area.Top + (Area.Height - Height) div 2;
  end;
  if Application.HasOption('fullscreen') then FullScreenButtonClick(Self);
end;

procedure TEnergyForm.FormDestroy(Sender: TObject);
begin
  FReady := False;
  Replay.Enabled := False;
  FreeAndNil(FVisuals);
end;

procedure TEnergyForm.FormResize(Sender: TObject);
var
  Section: TTile;
  I, IconSize, D: Integer;
  SX, SY, Factor: Double;
  Portrait: Boolean;

  procedure Inside(ASection: TTile);
  begin
    SX := FPanels[ASection].ClientWidth / Tiles[ASection].W;
    SY := FPanels[ASection].ClientHeight / Tiles[ASection].H;
    Factor := Min(SX, SY) * 96 / Max(1, Font.PixelsPerInch);
  end;

  procedure Place(Control: TControl; X, Y, W, H: Integer);
  begin
    Control.SetBounds(Round(X * SX), Round(Y * SY),
      Round((X + W) * SX) - Round(X * SX), Round((Y + H) * SY) - Round(Y * SY));
  end;

begin
  if not FReady or (Surface.Width <= 0) or (Surface.Height <= 0) then Exit;
  Portrait := Surface.ClientWidth < Surface.ClientHeight;
  if Portrait then
  begin
    SX := Surface.ClientWidth / DesignHeight;
    SY := Surface.ClientHeight / DesignWidth;
  end
  else
  begin
    SX := Surface.ClientWidth / DesignWidth;
    SY := Surface.ClientHeight / DesignHeight;
  end;
  for Section := Low(TTile) to High(TTile) do
    if Portrait then
      with PortraitTiles[Section] do Place(FPanels[Section], X, Y, W, H)
    else
      with Tiles[Section] do Place(FPanels[Section], X, Y, W, H);

  Inside(etHeader);
  Place(PauseButton, 1726, 9, 50, 50);
  Place(ModeButton, 1788, 9, 50, 50);
  Place(FullScreenButton, 1850, 9, 50, 50);
  IconSize := Max(10, Round(28 * Factor));
  PauseButton.GlyphSize := IconSize;
  ModeButton.GlyphSize := IconSize;
  FullScreenButton.GlyphSize := IconSize;
  Inside(etMetrics);
  for I := 0 to High(FTrends) do Place(FTrends[I], 241 + 320 * I, 58, 67, 34);
  Inside(etZones);
  for I := 0 to High(FBars) do Place(FBars[I], 145, 65 + 40 * I, 195, 17);

  Inside(etSupply);
  Place(MixChart, 10, 42, 218, 218);
  D := Min(MixChart.Width, MixChart.Height);
  TotalLabel.Font.Size := Max(6, Round(21 * Factor));
  UnitLabel.Font.Size := Max(5, Round(13 * Factor));
  TotalLabel.SetBounds(MixChart.Left + MixChart.Width div 2 - Round(D * 0.22),
    MixChart.Top + MixChart.Height div 2 - Round(D * 0.15), Round(D * 0.44), Round(D * 0.19));
  UnitLabel.SetBounds(MixChart.Left + MixChart.Width div 2 - Round(D * 0.13),
    MixChart.Top + MixChart.Height div 2 + Round(D * 0.04), Round(D * 0.26), Round(D * 0.13));
  Inside(etCompare);
  Place(PeriodSwitch, 595, 10, 205, 38);
  PeriodSwitch.Font.Size := Max(6, Round(13 * Factor));
end;

procedure TEnergyForm.Appearance(ADark: Boolean);
const
  Accents: array[Boolean, 0..3] of string = (
    ('', '#007c68', '#7041c6', '#b15900'),
    ('', '#4df0bf', '#bb9eff', '#ffbf59'));
var
  Index: Integer;
begin
  if ADark then
  begin
    Controller.Mode := 'dark';
    ModeButton.GlyphName := TyIconSun;
    ModeButton.Hint := rsLight;
  end
  else
  begin
    Controller.Mode := 'light';
    ModeButton.GlyphName := TyIconMoon;
    ModeButton.Hint := rsDark;
  end;
  Index := AccentPicker.ItemIndex;
  if Index > 0 then Controller.SetAccent(Accents[ADark, Index])
  else Controller.ResetAccent;
  ApplyChromeTheme(Controller);
  FVisuals.RefreshTheme(Index = 2);
  Surface.Invalidate;
end;

procedure TEnergyForm.ModeButtonClick(Sender: TObject);
begin
  Appearance(Controller.Mode <> 'dark');
end;

procedure TEnergyForm.AccentChange(Sender: TObject);
begin
  if FReady then Appearance(Controller.Mode = 'dark');
end;

procedure TEnergyForm.PauseButtonClick(Sender: TObject);
begin
  Replay.Enabled := not Replay.Enabled;
  if Replay.Enabled then
  begin
    FLastTick := GetTickCount64;
    PauseButton.GlyphName := TyIconPause;
    PauseButton.Hint := rsPause;
  end
  else
  begin
    PauseButton.GlyphName := TyIconPlay;
    PauseButton.Hint := rsResume;
  end;
  HeaderPanel.Invalidate;
end;

procedure TEnergyForm.FullScreenButtonClick(Sender: TObject);
{$IFDEF LCLWin32}
var
  Display: TRect;
{$ENDIF}
begin
  FFullScreen := not FFullScreen;
  if FFullScreen then
  begin
    FPreviousState := WindowState;
    WindowBar.Hide;
    {$IFDEF LCLWin32}
    // LCL maps wsFullScreen to SW_SHOWMAXIMIZED on Windows. A borderless
    // window must cover the whole monitor, including the taskbar area.
    Display := Monitor.BoundsRect;
    WindowState := wsNormal;
    FPreviousBounds := BoundsRect;
    Resizable := False;
    BoundsRect := Display;
    {$ELSE}
    WindowState := wsFullScreen;
    {$ENDIF}
    FullScreenButton.GlyphName := TyIconMinimize;
    FullScreenButton.Hint := rsLeave;
  end
  else
  begin
    {$IFDEF LCLWin32}
    Resizable := True;
    BoundsRect := FPreviousBounds;
    {$ENDIF}
    WindowBar.Show;
    WindowState := FPreviousState;
    FullScreenButton.GlyphName := TyIconMaximize;
    FullScreenButton.Hint := rsEnter;
  end;
end;

procedure TEnergyForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Shift = []) and ((Key = VK_F11) or ((Key = VK_ESCAPE) and FFullScreen)) then
  begin
    FullScreenButtonClick(Self);
    Key := 0;
  end;
end;

procedure TEnergyForm.PeriodChange(Sender: TObject);
begin
  if FReady then ComparePanel.Invalidate;
end;

procedure TEnergyForm.UpdateReadings;
var
  I: Integer;
  Section: TTile;
begin
  FReadings := ReadingsAt(FElapsed div 1000);
  with FReadings do
  begin
    MixChart.Series[0].Values := Format('%d,%d,%d', [Grid, Solar, Battery]);
    TotalLabel.Caption := Number(Load);
    for I := 0 to High(FBars) do
    begin
      FBars[I].Max := Zones[0];
      FBars[I].Position := Zones[I];
    end;
    LoadTrend.SetValues([2610, 2830, 2680, 3160, 3250, 3670, 3480, 3980, 4240, 4010, 3890, Load]);
    EnergyTrend.SetValues([6120, 8350, 12910, 16170, 19610, 22520, 26700, 33100, 41780, Energy]);
    SolarTrend.SetValues([210, 260, 460, 870, 1020, 1320, 1280, 1340, 1220, Solar]);
    CostTrend.SetValues([2830, 4150, 8080, 9760, 11080, 16420, 19510, 20710, 23580, Cost]);
    OnlineTrend.SetValues([122, 123, 123, 125, 124, 126, 127, 127, 125, 126, Online]);
  end;
  for Section := Low(TTile) to High(TTile) do FPanels[Section].Invalidate;
end;

procedure TEnergyForm.ReplayTimer(Sender: TObject);
var
  NowTick: QWord;
begin
  // Only the power paths need animation. Avoid repainting the whole form
  // between readings and avoid counting paused time on resume.
  NowTick := GetTickCount64;
  FElapsed := (FElapsed + NowTick - FLastTick) mod (ReplaySeconds * 1000);
  FLastTick := NowTick;
  if StartTime + FElapsed div 1000 <> FReadings.Clock then UpdateReadings
  else FlowPanel.Invalidate;
end;

procedure TEnergyForm.PaintTile(Sender: TObject; APainter: TTyPainter; const AContent: TRect);
var
  Section: TTile;
begin
  if not FReady then Exit;
  Section := TTile(TTyPaintPanel(Sender).Tag);
  FVisuals.Draw(Section, APainter, AContent, FTitles[Section], FReadings,
    TPeriod(Max(0, PeriodSwitch.ItemIndex)), not Replay.Enabled, (FElapsed mod 1600) / 1600);
end;

end.
