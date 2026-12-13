unit energy_window;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Types, Forms, Controls, ExtCtrls, LCLType,
  tyControls.Form, tyControls.Panel, tyControls.PaintPanel, tyControls.TyLabel,
  tyControls.Controller, tyControls.Painter, tyControls.ComboBox, tyControls.Segmented,
  tyControls.Image, tyControls.CharImage, tyControls.Shape,
  tyControls.Chart, tyControls.Sparkline, tyControls.ProgressBar,
  tyControls.GlyphButtons, tyControls.Icons.Lucide, energy_data, energy_visuals;

type
  TEnergyForm = class(TTyForm)
    WindowBar: TTyTitleBar;
    AccentPicker: TTyComboBox;
    Surface: TTyPanel;
    HeaderPanel, MetricsPanel, SupplyPanel, SolarPanel, StoragePanel,
      ZonesPanel, EnergyPanel, ComparePanel, EventsPanel: TTyPanel;
    FlowPanel: TTyPaintPanel;
    PauseButton, ModeButton, FullScreenButton: TTyGlyphButton;
    BrandMark, BrandName, OverviewTitle, SimulationState, ClockLabel, LoadHeading: TTyLabel;
    LoadValue, LoadUnit, PeakHeading, PeakValue, PeakUnit, EnergyHeading, EnergyValue: TTyLabel;
    EnergyUnit, SolarHeading, SolarValue, SolarUnit, CostHeading, CostValue: TTyLabel;
    OnlineHeading, OnlineValue, OnlineUnit, SupplyTitle, TotalLabel, UnitLabel: TTyLabel;
    GridName, GridPercent, SolarName, SolarPercent, BatteryName, BatteryPercent: TTyLabel;
    SolarTitle, SolarPower, FlowTitle, GridSource, GridReading, SolarSource: TTyLabel;
    SolarReading, BatterySource, BatteryReading, CampusName, CampusPower, StorageTitle: TTyLabel;
    BatteryState, ChargeValue, RemainingHeading, RemainingValue, OutputHeading: TTyLabel;
    OutputValue, TemperatureHeading, TemperatureValue, ZonesTitle, ZonesUnit: TTyLabel;
    ProductionName, ProductionValue, ResearchName, ResearchValue, OfficeName: TTyLabel;
    OfficeValue, UtilityName, UtilityValue, WarehouseName, WarehouseValue, EnergyTitle: TTyLabel;
    HistoryUnit, CompareTitle, CompareUnit, CurrentName, PreviousName, EventsTitle: TTyLabel;
    Event1Time, Event1Text, Event1Status, Event2Time, Event2Text, Event2Status: TTyLabel;
    Event3Time, Event3Text, Event3Status, Event4Time, Event4Text, Event4Status: TTyLabel;
    Event5Time, Event5Text, Event5Status, Event6Time, Event6Text, Event6Status: TTyLabel;
    TitleLeft, TitleRight, SimulationLight, ClockLeft, ClockRight, HeaderRule: TTyShape;
    PeakDivider, EnergyDivider, SolarDivider, CostDivider, OnlineDivider, MetricsRule: TTyShape;
    SupplyMarker, GridKey, SolarRule, SolarKey, BatteryRule, BatteryKey, SolarMarker: TTyShape;
    FlowMarker, GridLink, GridElbow, GridTail, GridInlet, GridPulse, GridPulse2: TTyShape;
    SolarLink, SolarInlet, SolarPulse, SolarPulse2, BatteryLink, BatteryElbow: TTyShape;
    BatteryTail, BatteryInlet, BatteryPulse, BatteryPulse2, CampusLine, StorageMarker: TTyShape;
    BatteryOutline, Cell1, Cell2, Cell3, Cell4, Cell5, Cell6, Cell7, Cell8, Cell9: TTyShape;
    Cell10, Cell11, Cell12, Cell13, Cell14, Cell15, Cell16, StorageRule, OutputDivider: TTyShape;
    TemperatureDivider, ZonesMarker, EnergyMarker, CompareMarker, CurrentKey: TTyShape;
    PreviousKey, EventsMarker, EventsRule, Event1Rule, Event2Rule, Event3Rule: TTyShape;
    Event4Rule, Event5Rule, Event6Rule: TTyShape;
    LoadIcon, PeakIcon, EnergyIcon, SolarIcon, CostIcon, OnlineIcon, GridDirection: TTyCharImage;
    SolarDirection, BatteryDirection, Event1Icon, Event2Icon, Event3Icon: TTyCharImage;
    Event4Icon, Event5Icon, Event6Icon: TTyCharImage;
    LoadTrend, PeakTrend, EnergyTrend, SolarTrend, CostTrend, OnlineTrend: TTySparkline;
    MixChart, SolarChart, HistoryChart, CompareChart: TTyChart;
    GridImage, SolarImage, BatteryImage, CampusImage: TTyImage;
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
    procedure PaintFlow(Sender: TObject; APainter: TTyPainter; const AContent: TRect);
  private
    FDesignSize: TSize;
    FTiles: array[0..9] of TTileLayout;
    FReadings: TReadings;
    FCells: array of TTyShape;
    FBars: array of TTyProgressBar;
    FZoneValues: array of TTyLabel;
    FElapsed, FLastTick: QWord;
    FPreviousState: TWindowState;
    {$IFDEF LCLWin32}
    FPreviousBounds: TRect;
    {$ENDIF}
    FReady, FFullScreen: Boolean;
    procedure Appearance(ADark: Boolean);
    procedure UpdateReadings;
    procedure UpdateFlow;
    procedure UpdateComparison(PeriodChanged: Boolean);
    procedure UpdateEvents;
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

  rsRunning = 'Simulation';
  rsPaused = 'Paused';
  rsToday = 'Today';
  rsYesterday = 'Yesterday';
  rsThisWeek = 'This week';
  rsLastWeek = 'Last week';
  rsThisMonth = 'This month';
  rsLastMonth = 'Last month';
  rsMon = 'Mon';
  rsTue = 'Tue';
  rsWed = 'Wed';
  rsThu = 'Thu';
  rsFri = 'Fri';
  rsSat = 'Sat';
  rsSun = 'Sun';
  rsNormal = 'Normal';
  rsWarning = 'Warning';
  rsRestored = 'Restored';
  rsAlarm = 'Alarm';
  rsEast = 'East zone load down';
  rsInverter = 'Inverter temp high';
  rsMeterOffline = 'Meter 3 offline';
  rsSolarRestored = 'Solar output restored';
  rsCompressor = 'Compressor load high';
  rsDischarge = 'Discharge started';
  rsRecovered = 'Compressor load normal';
  rsReport = 'Meter readings saved';
  rsMeterOnline = 'Meter 3 online';
  rsStable = 'Load stable';

procedure TEnergyForm.AfterConstruction;
begin
  UseRuntimeTheme(Self, PreviewTheme);
  inherited AfterConstruction;
end;

procedure TEnergyForm.FormCreate(Sender: TObject);
begin
  Controller := TyDefaultController;
  FDesignSize := Surface.ClientRect.Size;
  // Portrait coordinates (1080 x 1920). Landscape and child geometry
  // come directly from the streamed form.
  FTiles[0].Capture(HeaderPanel, 0, 0, 1080, 56);
  FTiles[1].Capture(MetricsPanel, 0, 56, 1080, 80);
  FTiles[2].Capture(SupplyPanel, 16, 684, 516, 268);
  FTiles[3].Capture(SolarPanel, 16, 968, 516, 256);
  FTiles[4].Capture(FlowPanel, 16, 152, 1048, 516);
  FTiles[5].Capture(StoragePanel, 548, 684, 516, 268);
  FTiles[6].Capture(ZonesPanel, 548, 968, 516, 256);
  FTiles[7].Capture(EnergyPanel, 16, 1568, 516, 336);
  FTiles[8].Capture(ComparePanel, 16, 1240, 1048, 312);
  FTiles[9].Capture(EventsPanel, 548, 1568, 516, 336);
  FBars := [ProductionBar, ResearchBar, OfficeBar, UtilityBar, WarehouseBar];
  FZoneValues := [ProductionValue, ResearchValue, OfficeValue, UtilityValue, WarehouseValue];
  FCells := [Cell1, Cell2, Cell3, Cell4, Cell5, Cell6, Cell7, Cell8,
    Cell9, Cell10, Cell11, Cell12, Cell13, Cell14, Cell15, Cell16];
  LoadArtwork([GridImage, SolarImage, BatteryImage, CampusImage]);
  MixChart.Categories[0] := GridName.Caption;
  MixChart.Categories[1] := SolarName.Caption;
  MixChart.Categories[2] := BatteryName.Caption;
  AccentPicker.Items[0] := rsBlue;
  AccentPicker.Items[1] := rsJade;
  AccentPicker.Items[2] := rsViolet;
  AccentPicker.Items[3] := rsAmber;
  AccentPicker.ItemIndex := 0;
  PeriodSwitch.Items[0] := rsDay;
  PeriodSwitch.Items[1] := rsWeek;
  PeriodSwitch.Items[2] := rsMonth;
  PeriodSwitch.ItemIndex := 0;
  FReady := True;
  Appearance(Controller.Mode = 'dark');
  UpdateReadings;
  FormResize(Self);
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
end;

procedure TEnergyForm.FormResize(Sender: TObject);
var
  I: Integer;
begin
  if not FReady or (Surface.Width <= 0) or (Surface.Height <= 0) then Exit;
  for I := 0 to High(FTiles) do FTiles[I].Arrange(Surface, FDesignSize);
  UpdateFlow;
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
  if Index = 2 then
  begin
    CompareChart.StyleClass := 'violet';
    PreviousKey.StyleClass := 'warning';
  end
  else
  begin
    CompareChart.StyleClass := 'compare';
    PreviousKey.StyleClass := 'storage';
  end;
  FlowPanel.Invalidate;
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
    SimulationState.Caption := rsRunning;
    SimulationLight.StyleClass := 'solar';
  end
  else
  begin
    PauseButton.GlyphName := TyIconPlay;
    PauseButton.Hint := rsResume;
    SimulationState.Caption := rsPaused;
    SimulationLight.StyleClass := 'warning';
  end;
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
  if FReady then UpdateComparison(True);
end;

function SampleText(const Data: array of Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Data) do
  begin
    if I > 0 then Result := Result + ',';
    Result := Result + IntToStr(Data[I]);
  end;
end;

procedure TEnergyForm.UpdateComparison(PeriodChanged: Boolean);
var
  Period: TPeriod;
  Data: TComparison;
  I: Integer;
  Week: array[0..6] of string;
begin
  Period := TPeriod(Max(0, PeriodSwitch.ItemIndex));
  // Only the live end of today's line changes between period selections.
  if not PeriodChanged and (Period <> perDay) then Exit;
  Data := Comparison(Period, FReadings);
  CompareChart.Series[1].Values := SampleText(Data.Current);
  if Period = perDay then
    CompareChart.Series[1].LastPointOffset := (FReadings.Clock - StartTime) / ReplaySeconds
  else
    CompareChart.Series[1].LastPointOffset := 0;
  if not PeriodChanged then Exit;
  // Blank categories reserve the full time span, including future readings.
  with CompareChart.Categories do
  begin
    BeginUpdate;
    try
      Clear;
      case Period of
        perDay:
          begin
            CurrentName.Caption := rsToday;
            PreviousName.Caption := rsYesterday;
            for I := 0 to 48 do
              if I mod 8 = 0 then Add(ClockText(I * 1800)) else Add('');
          end;
        perWeek:
          begin
            CurrentName.Caption := rsThisWeek;
            PreviousName.Caption := rsLastWeek;
            Week[0] := rsMon; Week[1] := rsTue; Week[2] := rsWed;
            Week[3] := rsThu; Week[4] := rsFri; Week[5] := rsSat; Week[6] := rsSun;
            for I := 0 to High(Week) do Add(Week[I]);
          end;
        perMonth:
          begin
            CurrentName.Caption := rsThisMonth;
            PreviousName.Caption := rsLastMonth;
            for I := 0 to 30 do
              if I mod 5 = 0 then Add(IntToStr(I + 1)) else Add('');
          end;
      end;
    finally
      EndUpdate;
    end;
  end;
  CompareChart.Series[0].Name := PreviousName.Caption;
  CompareChart.Series[0].Values := SampleText(Data.Previous);
  CompareChart.Series[1].Name := CurrentName.Caption;
end;

procedure TEnergyForm.UpdateEvents;
const
  Styles: array[TEventKind] of string = ('normal', 'warning', 'restored', 'alarm');
var
  Status: array[TEventKind] of string;
  Messages: array[0..9] of string;

  procedure Row(Index: Integer; Icon: TTyCharImage; Time, MessageText, Badge: TTyLabel);
  var
    Event: TEvent;
  begin
    Event := EventAt(FReadings, Index);
    Icon.StyleClass := Styles[Event.Kind];
    if Event.Kind in [ekAlarm, ekWarning] then Icon.GlyphName := TyIconTriangleAlert
    else Icon.GlyphName := TyIconCircleDot;
    Time.Caption := ClockText(Event.Time);
    MessageText.Caption := Messages[Event.MessageIndex];
    Badge.StyleClass := Styles[Event.Kind];
    Badge.Caption := Status[Event.Kind];
  end;

begin
  Status[ekNormal] := rsNormal;
  Status[ekWarning] := rsWarning;
  Status[ekRecovered] := rsRestored;
  Status[ekAlarm] := rsAlarm;
  Messages[0] := rsEast; Messages[1] := rsInverter;
  Messages[2] := rsMeterOffline; Messages[3] := rsSolarRestored;
  Messages[4] := rsCompressor; Messages[5] := rsDischarge;
  Messages[6] := rsRecovered; Messages[7] := rsReport;
  Messages[8] := rsMeterOnline; Messages[9] := rsStable;
  Row(0, Event1Icon, Event1Time, Event1Text, Event1Status);
  Row(1, Event2Icon, Event2Time, Event2Text, Event2Status);
  Row(2, Event3Icon, Event3Time, Event3Text, Event3Status);
  Row(3, Event4Icon, Event4Time, Event4Text, Event4Status);
  Row(4, Event5Icon, Event5Time, Event5Text, Event5Status);
  Row(5, Event6Icon, Event6Time, Event6Text, Event6Status);
end;

procedure TEnergyForm.UpdateReadings;
var
  I, SolarShare, BatteryShare, OldClock: Integer;
begin
  OldClock := FReadings.Clock;
  FReadings := ReadingsAt(FElapsed div 1000);
  with FReadings do
  begin
    ClockLabel.Caption := ClockText(Clock, True);
    LoadValue.Caption := Number(Load);
    PeakValue.Caption := Number(PeakLoad);
    EnergyValue.Caption := Number(Energy);
    SolarValue.Caption := Number(Generation);
    CostValue.Caption := UTF8String('¥') + Number(Cost);
    OnlineValue.Caption := IntToStr(Online);
    MixChart.Series[0].Values := SampleText([Grid, Solar, Battery]);
    TotalLabel.Caption := Number(Load);
    SolarShare := Round(100 * Solar / Load);
    BatteryShare := Round(100 * Battery / Load);
    GridPercent.Caption := IntToStr(100 - SolarShare - BatteryShare) + '%';
    SolarPercent.Caption := IntToStr(SolarShare) + '%';
    BatteryPercent.Caption := IntToStr(BatteryShare) + '%';
    GridReading.Caption := Number(Grid) + ' kW';
    SolarReading.Caption := Number(Solar) + ' kW';
    BatteryReading.Caption := Number(Battery) + ' kW';
    CampusPower.Caption := Number(Load) + ' kW';
    SolarPower.Caption := SolarReading.Caption;
    SolarChart.Series[0].Values := SampleText(SolarHistory(FReadings));
    SolarChart.Categories[SolarChart.Categories.Count - 1] := ClockText(Clock);
    HistoryChart.Series[0].Values := SampleText(DailyEnergy) + ',' + IntToStr(Energy);
    ChargeValue.Caption := IntToStr(Round(Charge / 10)) + '%';
    RemainingValue.Caption := IntToStr(Charge) + ' kWh';
    OutputValue.Caption := BatteryReading.Caption;
    for I := 0 to High(FCells) do
      if I < Round(Length(FCells) * Charge / 1000) then FCells[I].StyleClass := 'solar'
      else FCells[I].StyleClass := 'track';
    for I := 0 to High(FBars) do
    begin
      FBars[I].Max := Zones[0];
      FBars[I].Position := Zones[I];
      FZoneValues[I].Caption := Number(Zones[I]);
    end;
    LoadTrend.SetValues([2610, 2830, 2680, 3160, 3250, 3670, 3480, 3980, 4240, 4010, 3890, Load]);
    EnergyTrend.SetValues([6120, 8350, 12910, 16170, 19610, 22520, 26700, 33100, 41780, Energy]);
    SolarTrend.SetValues([210, 260, 460, 870, 1020, 1320, 1280, 1340, 1220, Solar]);
    CostTrend.SetValues([2830, 4150, 8080, 9760, 11080, 16420, 19510, 20710, 23580, Cost]);
    OnlineTrend.SetValues([122, 123, 123, 125, 124, 126, 127, 127, 125, 126, Online]);
  end;
  UpdateComparison(OldClock = 0);
  if OldClock div 60 <> FReadings.Clock div 60 then UpdateEvents;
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
  if StartTime + FElapsed div 1000 <> FReadings.Clock then UpdateReadings;
  UpdateFlow;
end;

procedure TEnergyForm.UpdateFlow;
var
  Phase: Double;
begin
  Phase := (FElapsed mod 1600) / 1600;
  MovePulses(GridLink, GridPulse, GridPulse2, Phase);
  MovePulses(SolarLink, SolarPulse, SolarPulse2, Phase);
  MovePulses(BatteryLink, BatteryPulse, BatteryPulse2, Phase);
end;

procedure TEnergyForm.PaintFlow(Sender: TObject; APainter: TTyPainter; const AContent: TRect);
begin
  if not FReady then Exit;
  DrawFloor(APainter, AContent, CampusLine);
  DrawGlow(APainter, GridLink, GridElbow, GridTail, '--grid-power');
  DrawGlow(APainter, SolarLink, nil, SolarLink, '--solar');
  DrawGlow(APainter, BatteryLink, BatteryElbow, BatteryTail, '--storage');
end;

end.
