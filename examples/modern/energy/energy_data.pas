unit energy_data;

{$mode objfpc}{$H+}

interface

const
  // Replay a fixed half hour on Saturday, 12 December. All times are
  // simulated seconds since midnight, independent of local time and DST.
  StartTime = 14 * 3600 + 30 * 60;
  ReplaySeconds = 30 * 60;
  PeakLoad = 4380;
  DailyEnergy: array[0..5] of Integer = (38420, 39760, 41280, 44530, 46020, 45890);

type
  TReadings = record
    Clock, Load, Grid, Solar, Battery, Charge, Energy, Generation, Cost, Online: Integer;
    Zones: array[0..4] of Integer;
  end;
  TPeriod = (perDay, perWeek, perMonth);
  TSamples = array of Integer;
  TComparison = record
    Current, Previous: TSamples;
  end;
  TEventKind = (ekNormal, ekWarning, ekRecovered, ekAlarm);
  TEvent = record
    Time: Integer;
    Kind: TEventKind;
    MessageIndex: Integer;
  end;

function ReadingsAt(ASeconds: Integer): TReadings;
function Comparison(APeriod: TPeriod; const R: TReadings): TComparison;
function SolarHistory(const R: TReadings): TSamples;
function EventAt(const R: TReadings; ARow: Integer): TEvent;
function ClockText(ASeconds: Integer; AShowSeconds: Boolean = False): string;
function Number(AValue: Integer): string;

implementation

uses
  SysUtils, Math;

function ClockText(ASeconds: Integer; AShowSeconds: Boolean): string;
begin
  Result := Format('%.2d:%.2d', [ASeconds div 3600, ASeconds div 60 mod 60]);
  if AShowSeconds then Result := Result + Format(':%.2d', [ASeconds mod 60]);
end;

function Number(AValue: Integer): string;
begin
  Result := IntToStr(AValue);
  if AValue >= 1000 then Insert(',', Result, Length(Result) - 2);
end;

function ReadingsAt(ASeconds: Integer): TReadings;
var
  T: Integer;
  Hours: Double;
begin
  T := ASeconds mod ReplaySeconds;
  Hours := T / 3600;
  Result.Clock := StartTime + T;
  Result.Solar := 1260 + Round(42 * Sin(T / 39) - 210 * Hours + 13 * Sin(T / 6));
  Result.Battery := 120 + Round(12 * Sin(T / 17));
  Result.Charge := 680 - Round(120 * Hours + 12 * 17 / 3600 * (1 - Cos(T / 17)));
  Result.Zones[0] := 1620 + Round(85 * Sin(T / 23));
  Result.Zones[1] := 1120 + Round(48 * Sin(T / 12));
  Result.Zones[2] := 540 + Round(22 * Sin(T / 39));
  Result.Zones[3] := 400 + Round(28 * Sin(T / 6));
  Result.Zones[4] := 180 + Round(10 * Sin(T / 17));
  Result.Load := SumInt(Result.Zones);
  Result.Grid := Result.Load - Result.Solar - Result.Battery;
  // Approximate meter totals from the mean power, without accumulating
  // rounding errors or depending on how frequently the window repaints.
  Result.Energy := 46520 + Round(3860 * Hours);
  Result.Generation := 8640 + Round((1260 - 105 * Hours) * Hours);
  Result.Cost := 27830 + Round((2480 + 105 * Hours) * Hours * 0.85);
  Result.Online := 126 + Ord(T >= 15 * 60);
end;

function SolarHistory(const R: TReadings): TSamples;
begin
  Result := TSamples.Create(140, 190, 260, 290, 420, 510, 670, 770, 920,
    910, 1080, 1190, 1140, 1340, 1280, 1320, 1240, R.Solar);
end;

function Comparison(APeriod: TPeriod; const R: TReadings): TComparison;
begin
  case APeriod of
    perDay:
      begin
        // Half-hour readings. Leave the future blank for today's curve.
        Result.Current := TSamples.Create(1960, 1990, 2070, 2090, 2040, 2070, 2120, 2130,
          2140, 2280, 2450, 2560, 2880, 3010, 3280, 3380, 3480, 3720, 3850, 4120,
          4210, 4320, PeakLoad, 4260, 4110, 4020, 3950, 3900, 3880, R.Load);
        Result.Previous := TSamples.Create(1710, 1760, 1760, 1790, 1780, 1790, 1840, 1850,
          1860, 1910, 2050, 2150, 2190, 2360, 2430, 2460, 2570, 2590, 2790, 2880,
          2910, 2840, 2840, 2960, 3040, 3230, 3310, 3250, 3120, 3050, 2990, 3070,
          3220, 3260, 3260, 3380, 3420, 3360, 3220, 3140, 3130, 3170, 3330, 3360,
          3490, 3510, 3410, 3230, 3150);
      end;
    perWeek:
      begin
        Result.Current := TSamples.Create(3860, 4110, 3980, 4210, 4140, PeakLoad);
        Result.Previous := TSamples.Create(3590, 3670, 3760, 4010, 3950, 3510, 3230);
      end;
    perMonth:
      begin
        Result.Current := TSamples.Create(3620, 3890, 4010, 3780, 3910, 3590, 3860,
          4110, 3980, 4210, 4140, PeakLoad);
        Result.Previous := TSamples.Create(3340, 3460, 3870, 3730, 3780, 3750, 3410,
          3530, 3640, 3830, 3510, 3570, 3770, 3620, 3260, 3210, 3660, 3690, 3820,
          3790, 3670, 3410, 3520, 3590, 3670, 3760, 4010, 3950, 3510, 3230);
      end;
  end;
end;

function EventAt(const R: TReadings; ARow: Integer): TEvent;
const
  Minutes: array[0..9] of Integer = (-70, -49, -35, -28, -14, -2, 1, 7, 15, 24);
  Kinds: array[0..9] of TEventKind = (ekNormal, ekWarning, ekAlarm, ekRecovered,
    ekWarning, ekNormal, ekRecovered, ekNormal, ekRecovered, ekNormal);
var
  I: Integer;
begin
  I := High(Minutes);
  while StartTime + Minutes[I] * 60 > R.Clock do Dec(I);
  Dec(I, ARow);
  Result.Time := StartTime + Minutes[I] * 60;
  Result.Kind := Kinds[I];
  Result.MessageIndex := I;
end;

end.
