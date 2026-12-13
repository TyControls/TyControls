unit energy_visuals;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, Types, Graphics, BGRABitmap, tyControls.Types, tyControls.Painter,
  tyControls.Icons.Lucide, energy_data;

type
  TTile = (etHeader, etMetrics, etSupply, etSolar, etFlow, etStorage,
    etZones, etEnergy, etCompare, etEvents);
  TTileBounds = record
    X, Y, W, H: Integer;
  end;

const
  // The LFM opens at two thirds of the 1080p presentation size.
  DesignWidth = 1920;
  DesignHeight = 1080;
  Tiles: array[TTile] of TTileBounds = (
    (X: 0; Y: 0; W: 1920; H: 68),
    (X: 0; Y: 68; W: 1920; H: 108),
    (X: 16; Y: 192; W: 440; H: 260),
    (X: 16; Y: 468; W: 440; H: 224),
    (X: 472; Y: 192; W: 976; H: 500),
    (X: 1464; Y: 192; W: 440; H: 216),
    (X: 1464; Y: 424; W: 440; H: 268),
    (X: 16; Y: 708; W: 520; H: 356),
    (X: 552; Y: 708; W: 816; H: 356),
    (X: 1384; Y: 708; W: 520; H: 356));
  // On a portrait display give the two wide charts a row each.
  PortraitTiles: array[TTile] of TTileBounds = (
    (X: 0; Y: 0; W: 1080; H: 56),
    (X: 0; Y: 56; W: 1080; H: 80),
    (X: 16; Y: 684; W: 516; H: 268),
    (X: 16; Y: 968; W: 516; H: 256),
    (X: 16; Y: 152; W: 1048; H: 516),
    (X: 548; Y: 684; W: 516; H: 268),
    (X: 548; Y: 968; W: 516; H: 256),
    (X: 16; Y: 1568; W: 516; H: 336),
    (X: 16; Y: 1240; W: 1048; H: 312),
    (X: 548; Y: 1568; W: 516; H: 336));

type
  TEnergyVisuals = class
  private
    P: TTyPainter;
    R: TReadings;
    FIcons: TTyLucideIconFont;
    FArt, FScaled: array[0..3] of TBGRABitmap;
    SX, SY, Scale: Double;
    Ink, Muted, Accent, Rule, Track, Blue, Green, Purple, Previous: TTyColor;
    SourceColors: array[0..2] of TTyColor;
    EventColors: array[TEventKind] of TTyColor;
    function Box(X, Y, W, H: Double): TRect;
    procedure Text(X, Y, W, H: Double; const S: string; Size: Integer; Color: TTyColor;
      Weight: Integer = 400; Align: TAlignment = taLeftJustify);
    procedure Line(X1, Y1, X2, Y2: Double; Color: TTyColor; Width: Double = 1);
    procedure Block(X, Y, W, H: Double; Color: TTyColor; Radius: Integer = 0);
    procedure Dot(X, Y, Radius: Double; Color: TTyColor);
    procedure Icon(const Name: string; X, Y, Size: Integer; Color: TTyColor);
    procedure Artwork(Index, X, Y, W, H: Integer);
    procedure Header(const Title: string; Paused: Boolean);
    procedure Metrics;
    procedure Supply;
    procedure Flow(Phase: Double);
    procedure Storage;
    procedure Zones;
    procedure Energy;
    procedure Trend(Solar: Boolean; Period: TPeriod);
    procedure Events;
  public
    constructor Create(AIcons: TTyLucideIconFont);
    destructor Destroy; override;
    procedure RefreshTheme(VioletAccent: Boolean);
    procedure Draw(ATile: TTile; APainter: TTyPainter; const AContent: TRect;
      const Title: string; const Readings: TReadings; Period: TPeriod;
      Paused: Boolean; Phase: Double);
  end;

function SupplyName(Index: Integer): string;

implementation

uses
  SysUtils, Math, LCLType, BGRABitmapTypes, tyControls.Controller,
  tyControls.FontUnits;

resourcestring
  rsRunning = 'Simulation';
  rsPaused = 'Paused';
  rsLoad = 'Total load';
  rsPeak = 'Peak today';
  rsEnergy = 'Energy today';
  rsSolarToday = 'Solar today';
  rsCost = 'Cost today';
  rsOnline = 'Devices online';
  rsGrid = 'Grid';
  rsSolar = 'Solar';
  rsBattery = 'Battery';
  rsCampus = 'Campus';
  rsDischarging = 'Discharging';
  rsRemaining = 'Remaining';
  rsPower = 'Output';
  rsTemp = 'Temperature';
  rsProduction = 'Production';
  rsResearch = 'R&D center';
  rsOffice = 'Offices';
  rsUtility = 'Utilities';
  rsWarehouse = 'Warehouse';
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

function Tint(Color: TTyColor; Opacity: Byte): TTyColor;
begin
  Result := TyRGBA(TyRedOf(Color), TyGreenOf(Color), TyBlueOf(Color), Opacity);
end;

function Token(const Name: string): TTyColor;
begin
  Result := TyDefaultController.Model.ResolveColorToken(Name, 0);
end;

function SupplyName(Index: Integer): string;
begin
  case Index of
    0: Result := rsGrid;
    1: Result := rsSolar;
    2: Result := rsBattery;
  end;
end;

constructor TEnergyVisuals.Create(AIcons: TTyLucideIconFont);
const
  // The three sources and campus are separate, label-free parts of one PNG.
  Parts: array[0..3] of TRect = (
    (Left: 90; Top: 38; Right: 404; Bottom: 360),
    (Left: 76; Top: 380; Right: 398; Bottom: 618),
    (Left: 66; Top: 645; Right: 413; Bottom: 912),
    (Left: 425; Top: 99; Right: 1656; Bottom: 896));
var
  Stream: TResourceStream;
  Atlas: TBGRABitmap;
  I: Integer;
begin
  inherited Create;
  FIcons := AIcons;
  Stream := TResourceStream.Create(HInstance, 'CAMPUS', RT_RCDATA);
  try
    Atlas := TBGRABitmap.Create(Stream);
    try
      for I := 0 to High(Parts) do
        FArt[I] := Atlas.GetPart(Parts[I]) as TBGRABitmap;
    finally
      Atlas.Free;
    end;
  finally
    Stream.Free;
  end;
end;

destructor TEnergyVisuals.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FArt) do
  begin
    FScaled[I].Free;
    FArt[I].Free;
  end;
  inherited Destroy;
end;

procedure TEnergyVisuals.RefreshTheme(VioletAccent: Boolean);
begin
  Ink := Token('--ink');
  Muted := Token('--muted');
  Accent := Token('--accent');
  Rule := Token('--rule');
  Track := Token('--track');
  Blue := Token('--grid-power');
  Green := Token('--solar');
  Purple := Token('--storage');
  if VioletAccent then Previous := Token('--warning') else Previous := Purple;
  SourceColors[0] := Blue;
  SourceColors[1] := Green;
  SourceColors[2] := Purple;
  EventColors[ekNormal] := Green;
  EventColors[ekWarning] := Token('--warning');
  EventColors[ekRecovered] := Accent;
  EventColors[ekAlarm] := Token('--alarm');
end;

function TEnergyVisuals.Box(X, Y, W, H: Double): TRect;
begin
  Result := Rect(Round(X * SX), Round(Y * SY), Round((X + W) * SX), Round((Y + H) * SY));
end;

procedure TEnergyVisuals.Text(X, Y, W, H: Double; const S: string; Size: Integer;
  Color: TTyColor; Weight: Integer; Align: TAlignment);
var
  Bounds: TRect;
  Pixels: Double;
  Measured: Integer;
  Face: string;
begin
  Bounds := Box(X, Y, W, H);
  Pixels := Size * Scale;
  Face := 'Segoe UI';
  {$IFDEF WINDOWS}
  // Choose a CJK sans face for translated labels while retaining tabular
  // figures for the live readings, including their currency and unit signs.
  if (S <> '') and (Ord(S[1]) >= $E0) then Face := 'Microsoft YaHei UI';
  {$ENDIF}
  Measured := P.MeasureText(S, Face, TyFontSizeFromPx(Pixels), Weight).cx;
  if Measured > Bounds.Width then Pixels := Pixels * Bounds.Width / Measured;
  P.DrawText(Bounds, S, Face, TyFontSizeFromPx(Pixels), Weight,
    Color, Align, tlCenter, False);
end;

procedure TEnergyVisuals.Line(X1, Y1, X2, Y2: Double; Color: TTyColor; Width: Double);
begin
  P.BeginPath;
  P.MoveTo(X1 * SX, Y1 * SY);
  P.LineTo(X2 * SX, Y2 * SY);
  P.StrokePath(Color, Max(96 / P.PPI, Width * Scale));
end;

procedure TEnergyVisuals.Block(X, Y, W, H: Double; Color: TTyColor; Radius: Integer);
begin
  P.BeginPath;
  P.RoundRectPath(X * SX, Y * SY, (X + W) * SX, (Y + H) * SY, Radius * Scale);
  P.FillPath(Color);
end;

procedure TEnergyVisuals.Dot(X, Y, Radius: Double; Color: TTyColor);
begin
  P.BeginPath;
  P.CirclePath(X * SX, Y * SY, Radius * Min(SX, SY));
  P.FillPath(Color);
end;

procedure TEnergyVisuals.Icon(const Name: string; X, Y, Size: Integer; Color: TTyColor);
var
  Glyph: TBGRABitmap;
  D: Integer;
begin
  D := Round(Size * Min(SX, SY));
  Glyph := FIcons.RenderGlyph(Name, D, Color);
  try
    P.Bitmap.PutImage(Round(X * SX) - D div 2, Round(Y * SY) - D div 2, Glyph,
      dmDrawWithTransparency);
  finally
    Glyph.Free;
  end;
end;

procedure TEnergyVisuals.Artwork(Index, X, Y, W, H: Integer);
var
  Ratio: Double;
  DW, DH: Integer;
begin
  Ratio := Min(W * SX / FArt[Index].Width, H * SY / FArt[Index].Height);
  DW := Max(1, Round(FArt[Index].Width * Ratio));
  DH := Max(1, Round(FArt[Index].Height * Ratio));
  if (FScaled[Index] = nil) or (FScaled[Index].Width <> DW) or
     (FScaled[Index].Height <> DH) then
  begin
    FreeAndNil(FScaled[Index]);
    FScaled[Index] := FArt[Index].Resample(DW, DH, rmFineResample) as TBGRABitmap;
  end;
  P.Bitmap.PutImage(Round((X + W / 2) * SX) - DW div 2,
    Round((Y + H / 2) * SY) - DH div 2, FScaled[Index], dmDrawWithTransparency);
end;

procedure TEnergyVisuals.Header(const Title: string; Paused: Boolean);
begin
  Block(29, 10, 48, 48, Token('--brand'), 10);
  Text(29, 8, 48, 50, 'Ty', 29, Token('--brand-text'), 700, taCenter);
  Text(93, 2, 215, 62, 'TyControls', 32, Ink, 700);
  Line(530, 34, 711, 34, Accent, 2);
  Line(1209, 34, 1390, 34, Accent, 2);
  Text(722, 0, 476, 66, Title, 39, Ink, 700, taCenter);
  if Paused then
  begin
    Dot(1434, 34, 7, EventColors[ekWarning]);
    Text(1451, 3, 104, 61, rsPaused, 20, Ink, 500);
  end
  else
  begin
    Dot(1434, 34, 7, Green);
    Text(1451, 3, 104, 61, rsRunning, 20, Ink, 500);
  end;
  Line(1568, 17, 1568, 51, Rule, 2);
  Text(1575, 1, 135, 64, ClockText(R.Clock, True), 26, Ink, 600, taCenter);
  Line(1716, 17, 1716, 51, Rule, 2);
  Line(0, 67, 1920, 67, Rule, 2);
end;

procedure TEnergyVisuals.Metrics;
const
  Names: array[0..5] of string = (TyIconZap, TyIconChartColumnIncreasing, TyIconLayers,
    TyIconSolarPanel, TyIconDatabase, TyIconMonitorCheck);
var
  I, X, ValueWidth: Integer;
  Caption, Value, UnitText: string;
  Color: TTyColor;
begin
  for I := 0 to 5 do
  begin
    X := 320 * I;
    if I > 0 then Line(X, 16, X, 92, Rule, 2);
    Color := Accent;
    UnitText := 'kW';
    case I of
      0: begin Caption := rsLoad; Value := Number(R.Load); end;
      1: begin Caption := rsPeak; Value := Number(PeakLoad); end;
      2: begin Caption := rsEnergy; Value := Number(R.Energy); UnitText := 'kWh'; end;
      3: begin Caption := rsSolarToday; Value := Number(R.Generation); UnitText := 'kWh'; Color := Green; end;
      4: begin Caption := rsCost; Value := UTF8String('¥') + Number(R.Cost); UnitText := ''; Color := Purple; end;
      5: begin Caption := rsOnline; Value := IntToStr(R.Online); UnitText := '/ 128'; end;
    end;
    Icon(Names[I], X + 41, 51, 43, Color);
    Text(X + 78, 9, 218, 36, Caption, 22, Ink, 600);
    if I <> 3 then Color := Ink;
    case I of
      2: ValueWidth := 112;
      4: ValueWidth := 158;
      5: ValueWidth := 74;
    else
      ValueWidth := 100;
    end;
    Text(X + 77, 39, ValueWidth - 4, 58, Value, 39, Color, 700);
    if UnitText <> '' then
      Text(X + 81 + ValueWidth, 56, 159 - ValueWidth, 34, UnitText, 21, Color, 500);
  end;
  Line(0, 107, 1920, 107, Rule, 2);
end;

procedure TEnergyVisuals.Supply;
var
  I, Y: Integer;
  Percent: array[0..2] of Integer;
begin
  // Let the largest source absorb rounding instead of inflating the small
  // battery share by a full percentage point.
  Percent[1] := Round(100 * R.Solar / R.Load);
  Percent[2] := Round(100 * R.Battery / R.Load);
  Percent[0] := 100 - Percent[1] - Percent[2];
  for I := 0 to 2 do
  begin
    Y := 96 + 54 * I;
    if I > 0 then Line(243, Y - 27, 418, Y - 27, Rule);
    Block(243, Y - 9, 18, 18, SourceColors[I], 3);
    Text(274, Y - 20, 78, 40, SupplyName(I), 21, Ink, 500);
    Text(356, Y - 20, 62, 40, IntToStr(Percent[I]) + '%', 23, Ink, 700, taRightJustify);
  end;
end;

procedure TEnergyVisuals.Flow(Phase: Double);
const
  Centers: array[0..2] of Integer = (145, 270, 400);
var
  I, J, X, Y, EndY, Direction: Integer;
  Value: string;
  Color: TTyColor;
  T: Double;
begin
  // The grid and all the flow coordinates live in the panel's design space.
  P.BeginPath;
  for I := -14 to 14 do
  begin
    P.MoveTo((I * 76) * SX, 52 * SY);
    P.LineTo((I * 76 + 1030) * SX, 494 * SY);
    P.MoveTo((I * 76) * SX, 494 * SY);
    P.LineTo((I * 76 + 1030) * SX, 52 * SY);
  end;
  P.StrokePath(Tint(Rule, 70), 0.9 * Scale);

  for I := 0 to 2 do
  begin
    Y := Centers[I];
    Color := SourceColors[I];
    case I of
      0: Value := Number(R.Grid);
      1: Value := Number(R.Solar);
      2: Value := Number(R.Battery);
    end;
    Text(22, Y - 36, 114, 33, SupplyName(I), 22, Ink, 600);
    Text(22, Y - 4, 126, 38, Value + ' kW', 25, Color, 700);
    Direction := 1 - I;
    EndY := 270 - Direction * 21;
    P.BeginPath;
    // Extend both ends under the equipment even on unusually wide screens.
    P.MoveTo(220 * SX, Y * SY);
    if Direction <> 0 then
    begin
      P.LineTo(390 * SX, Y * SY);
      P.QuadTo(404 * SX, Y * SY, 404 * SX, (Y + 14 * Direction) * SY);
      P.LineTo(404 * SX, (EndY - 14 * Direction) * SY);
      P.QuadTo(404 * SX, EndY * SY, 418 * SX, EndY * SY);
    end;
    P.LineTo(700 * SX, EndY * SY);
    P.StrokePath(Tint(Color, 37), 15 * Scale);
    P.StrokePath(Tint(Color, 96), 7 * Scale);
    P.StrokePath(Color, 3.5 * Scale);
    for J := 0 to 1 do
    begin
      T := Frac(Phase + J * 0.5);
      Dot(270 + 119 * T, Y, 6, Color);
      Dot(270 + 119 * T, Y, 3, Ink);
      X := 333 + 11 * J;
      Line(X, Y - 24, X + 6, Y - 18, Color, 2.5);
      Line(X + 6, Y - 18, X, Y - 12, Color, 2.5);
    end;
    Dot(430, EndY, 6, Color);
    Dot(430, EndY, 3, Ink);
  end;
  Artwork(0, 141, 51, 158, 147);
  Artwork(1, 141, 209, 158, 114);
  Artwork(2, 141, 328, 158, 124);
  Artwork(3, 438, 61, 527, 357);
  Text(512, 415, 123, 48, rsCampus, 23, Ink, 600, taRightJustify);
  Text(651, 412, 210, 50, Number(R.Load) + ' kW', 35, Ink, 700);
  Line(574, 468, 830, 468, Accent, 2);
  Line(562, 456, 574, 468, Accent, 2);
  Line(830, 468, 842, 456, Accent, 2);
end;

procedure TEnergyVisuals.Storage;
var
  I, Percent: Integer;
  Color: TTyColor;
  Caption, Value: string;
begin
  Text(245, 9, 176, 36, rsDischarging, 20, Green, 600, taRightJustify);
  Percent := Round(R.Charge / 10);
  Text(22, 55, 104, 60, IntToStr(Percent) + '%', 46, Ink, 700);
  P.BeginPath;
  P.RoundRectPath(137 * SX, 63 * SY, 418 * SX, 106 * SY, 6 * Scale);
  P.StrokePath(Muted, 1.6 * Scale);
  for I := 0 to 15 do
  begin
    if I < Round(16 * R.Charge / 1000) then Color := Green else Color := Track;
    Block(142 + 17 * I, 68, 14, 33, Color, 2);
  end;
  Line(20, 125, 420, 125, Rule);
  for I := 0 to 2 do
  begin
    if I > 0 then Line(10 + I * 140, 140, 10 + I * 140, 197, Rule);
    case I of
      0: begin Caption := rsRemaining; Value := IntToStr(R.Charge) + ' kWh'; end;
      1: begin Caption := rsPower; Value := IntToStr(R.Battery) + ' kW'; end;
      2: begin Caption := rsTemp; Value := '26 °C'; end;
    end;
    Text(14 + I * 140, 132, 132, 30, Caption, 18, Muted, 500, taCenter);
    Text(14 + I * 140, 161, 132, 39, Value, 24, Ink, 700, taCenter);
  end;
end;

procedure TEnergyVisuals.Zones;
var
  I: Integer;
  Names: array[0..4] of string;
begin
  Names[0] := rsProduction;
  Names[1] := rsResearch;
  Names[2] := rsOffice;
  Names[3] := rsUtility;
  Names[4] := rsWarehouse;
  Text(352, 9, 68, 36, 'kW', 19, Muted, 500, taRightJustify);
  for I := 0 to High(Names) do
  begin
    Text(21, 55 + 40 * I, 116, 36, Names[I], 20, Ink, 500);
    Text(348, 55 + 40 * I, 72, 36, Number(R.Zones[I]), 22, Ink, 700, taRightJustify);
  end;
end;

function Stop(Color: TTyColor; Position: Single): TTyGradStop;
begin
  Result.Color := Color;
  Result.Pos := Position;
end;

procedure TEnergyVisuals.Energy;
var
  I, Value, X, Y: Integer;
  Color: TTyColor;
begin
  Text(431, 9, 68, 36, 'kWh', 19, Muted, 500, taRightJustify);
  for I := 0 to 6 do
  begin
    Y := 304 - 38 * I;
    Line(79, Y, 504, Y, Rule);
    Text(10, Y - 14, 60, 28, Number(I * 10000), 17, Muted, 400, taRightJustify);
  end;
  for I := 0 to 6 do
  begin
    X := 110 + 60 * I;
    if I = 6 then
    begin
      Value := R.Energy;
      Color := Accent;
    end
    else
    begin
      Value := DailyEnergy[I];
      Color := Blue;
    end;
    Y := 304 - Round(228 * Value / 60000);
    P.BeginPath;
    P.RectPath((X - 21) * SX, Y * SY, (X + 21) * SX, 304 * SY);
    P.FillPathGradient([Stop(Color, 0), Stop(Tint(Color, 127), 1)],
      0, Y * SY, 0, 304 * SY, 0);
    Text(X - 29, Y - 29, 58, 26, Number(Value), 16, Ink, 600, taCenter);
    Text(X - 29, 308, 58, 34, Format('12/%.2d', [6 + I]), 17, Muted, 400, taCenter);
  end;
end;

procedure TEnergyVisuals.Trend(Solar: Boolean; Period: TPeriod);
var
  Data: TComparison;
  AxisLabels: array[0..6] of string;
  Title1, Title2: string;
  MainColor: TTyColor;
  Left, Right, Top, Bottom, MaxY, Rows, Columns, I, X, Y: Integer;
  StepX: Double;

  procedure Curve(const Samples: TSamples; Color: TTyColor; Current: Boolean);
  var
    J: Integer;
    PX, PY, X1, Y1: Double;
  begin
    PX := Left * SX;
    PY := (Bottom - Samples[0] * (Bottom - Top) / MaxY) * SY;
    P.BeginPath;
    P.MoveTo(PX, PY);
    for J := 1 to High(Samples) do
    begin
      X1 := (Left + J * StepX) * SX;
      if Current and (J = High(Samples)) then
      begin
        if Solar then X1 := Right * SX
        else if Period = perDay then X1 := (Left + (Right - Left) * R.Clock / 86400) * SX;
      end;
      Y1 := (Bottom - Samples[J] * (Bottom - Top) / MaxY) * SY;
      P.CurveTo((PX + X1) / 2, PY, (PX + X1) / 2, Y1, X1, Y1);
      PX := X1;
      PY := Y1;
    end;
    P.StrokePath(Color, 3 * Scale);
    if not Current then Exit;
    P.LineTo(PX, Bottom * SY);
    P.LineTo(Left * SX, Bottom * SY);
    P.ClosePath;
    P.FillPathGradient([Stop(Tint(Color, 97), 0), Stop(Tint(Color, 7), 1)],
      0, Top * SY, 0, Bottom * SY, 0);
    Dot(PX / SX, PY / SY, 7, Ink);
    Dot(PX / SX, PY / SY, 5, Color);
    if not Solar then
    begin
      Block(PX / SX - 37, PY / SY - 38, 74, 28, Color, 5);
      Text(PX / SX - 35, PY / SY - 38, 70, 28, Number(Samples[High(Samples)]),
        18, Token('--on-accent'), 700, taCenter);
    end;
  end;

begin
  if Solar then
  begin
    Left := 61; Right := 410; Top := 68; Bottom := 181;
    MaxY := 1500; Rows := 5; Columns := 3;
    MainColor := Green;
    Data.Current := SolarHistory(R);
    AxisLabels[0] := '06:00'; AxisLabels[1] := '09:00';
    AxisLabels[2] := '12:00'; AxisLabels[3] := ClockText(R.Clock);
    Text(253, 6, 167, 42, Number(R.Solar) + ' kW', 26, Green, 700, taRightJustify);
    StepX := (Right - Left) * 1800 / (R.Clock - 6 * 3600);
  end
  else
  begin
    Left := 78; Right := 775; Top := 84; Bottom := 304;
    MaxY := 4500; Rows := 3; Columns := 6;
    MainColor := Accent;
    Data := Comparison(Period, R);
    StepX := (Right - Left) / High(Data.Previous);
    case Period of
      perDay:
        begin
          Title1 := rsToday; Title2 := rsYesterday;
          for I := 0 to 6 do AxisLabels[I] := ClockText(I * 14400);
        end;
      perWeek:
        begin
          Title1 := rsThisWeek; Title2 := rsLastWeek;
          AxisLabels[0] := rsMon; AxisLabels[1] := rsTue;
          AxisLabels[2] := rsWed; AxisLabels[3] := rsThu;
          AxisLabels[4] := rsFri; AxisLabels[5] := rsSat; AxisLabels[6] := rsSun;
        end;
      perMonth:
        begin
          Title1 := rsThisMonth; Title2 := rsLastMonth;
          for I := 0 to 6 do AxisLabels[I] := IntToStr(1 + I * 5);
          // December has 31 days. November's curve ends one day earlier.
          StepX := (Right - Left) / 30;
        end;
    end;
    Text(254, 9, 43, 38, 'kW', 18, Muted);
    Dot(334, 29, 7, MainColor);
    Text(350, 8, 104, 40, Title1, 18, Ink, 500);
    Dot(465, 29, 7, Previous);
    Text(481, 8, 104, 40, Title2, 18, Ink, 500);
  end;
  for I := 0 to Rows do
  begin
    Y := Bottom - Round((Bottom - Top) * I / Rows);
    Line(Left, Y, Right, Y, Rule);
    Text(4, Y - 12, Left - 14, 24, Number(MaxY * I div Rows), 17, Muted, 400, taRightJustify);
  end;
  for I := 0 to Columns do
  begin
    X := Left + Round((Right - Left) * I / Columns);
    if Solar and (I < Columns) then X := Left + Round(6 * I * StepX);
    Line(X, Top, X, Bottom, Tint(Rule, 178));
    Text(X - 30, Bottom + 5, 60, 30, AxisLabels[I], 17, Muted, 400, taCenter);
  end;
  if not Solar then Curve(Data.Previous, Previous, False);
  Curve(Data.Current, MainColor, True);
end;

procedure TEnergyVisuals.Events;
var
  I, Y: Integer;
  Event: TEvent;
  Color: TTyColor;
  Status: array[TEventKind] of string;
  Messages: array[0..9] of string;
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
  Line(20, 57, 500, 57, Rule);
  for I := 0 to 5 do
  begin
    Event := EventAt(R, I);
    Color := EventColors[Event.Kind];
    Y := 80 + I * 46;
    if Event.Kind in [ekAlarm, ekWarning] then
      Icon(TyIconTriangleAlert, 36, Y, 23, Color)
    else
      Dot(36, Y, 7, Color);
    Text(64, Y - 21, 72, 42, ClockText(Event.Time), 19, Muted, 500);
    Text(142, Y - 21, 252, 42, Messages[Event.MessageIndex], 20, Ink, 500);
    Block(405, Y - 15, 92, 30, Tint(Color, 32), 6);
    Text(407, Y - 15, 88, 30, Status[Event.Kind], 17, Color, 600, taCenter);
    Line(20, Y + 23, 500, Y + 23, Rule);
  end;
end;

procedure TEnergyVisuals.Draw(ATile: TTile; APainter: TTyPainter; const AContent: TRect;
  const Title: string; const Readings: TReadings; Period: TPeriod;
  Paused: Boolean; Phase: Double);
var
  TitleWidth: Integer;
begin
  if (AContent.Width <= 0) or (AContent.Height <= 0) then Exit;
  P := APainter;
  R := Readings;
  SX := AContent.Width / Tiles[ATile].W;
  SY := AContent.Height / Tiles[ATile].H;
  // The boxes already use device pixels. Undo the painter's DPI multiplier
  // for the font and stroke sizes so a 1080p monitor always fits one page.
  Scale := Min(SX, SY * 1.12) * 96 / P.PPI;
  if ATile >= etSupply then
  begin
    Block(18, 15, 6, 25, Accent, 1);
    TitleWidth := 276;
    if ATile in [etSolar, etStorage, etCompare] then TitleWidth := 212;
    Text(36, 5, TitleWidth, 44, Title, 25, Ink, 700);
  end;
  case ATile of
    etHeader: Header(Title, Paused);
    etMetrics: Metrics;
    etSupply: Supply;
    etSolar: Trend(True, Period);
    etFlow: Flow(Phase);
    etStorage: Storage;
    etZones: Zones;
    etEnergy: Energy;
    etCompare: Trend(False, Period);
    etEvents: Events;
  end;
  P := nil;
end;

end.
