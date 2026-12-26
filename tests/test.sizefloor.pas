unit test.sizefloor;
{$mode objfpc}{$H+}

{ #704: the least size a control needs for its own content -- its size floor -- is the control's,
  and Constraints the developer's. The floor holds, follows the caption, the theme and the PPI,
  and none of it is written into Constraints; what the developer sets there is kept, and the
  larger of the two counts. }

interface

uses
  Classes, SysUtils, Types, Math, Controls, Forms, ExtCtrls, LCLType, LCLIntf, fpcunit, testregistry,
  tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.Button,
  tyControls.CheckBox, tyControls.ToggleSwitch, tyControls.TyLabel, tyControls.ButtonGroup,
  tyControls.GlyphButtons, tyControls.DropButtons, tyControls.ColorButton, tyControls.ToolBar,
  tyControls.LabeledEdit, tyControls.PageScroller, tyControls.CoolBar, tyControls.RadioGroup,
  tyControls.CheckGroup, tyControls.FlowPanel, tyControls.StackPanel, tyControls.RelativePanel;

type
  TFloorProc = procedure(AControl: TControl) of object;

  TTySizeFloorTest = class(TTestCase)
  private
    FCtl: TTyStyleController;
    FForm: TForm;
    { FForm shown, off the screen: LCL applies a minimum in a layout pass, and makes one only for
      a form that shows }
    procedure ShowForm;
    { one of every class that has a floor, with a caption, on FForm; AProc is run for each }
    function Make(AClass: TControlClass; const AName: string): TControl;
    procedure ForEach(AProc: TFloorProc);
    { as small as it can get: twice, as a switch's least width stands on its height }
    procedure Squeeze(AControl: TControl);
    function Text(AComponent: TComponent): string;
    procedure CheckNothingWritten(AControl: TControl);
    procedure CheckHoldsAlone(AControl: TControl);
    procedure CheckTheLargerCounts(AControl: TControl);
    procedure CheckKeptWhileItRuns(AControl: TControl);
    procedure CheckKeptThroughAFormFile(AControl: TControl);
    procedure CheckTheThemeMovesIt(AControl: TControl);
    procedure CheckBothWaysOverTheDensity(AControl: TControl);
    procedure CheckScaleBy(AControl: TControl);
    { FForm goes from one density to another, as on another monitor }
    procedure ToDensity(AFrom, ATo: Integer);
    { the controls that have a floor, in every layout panel and beside it, AWider x AHigher larger
      than they need to be, over several densities and back: the panel changes nothing }
    procedure CheckRoundTrips(AShown, AAutoSize: Boolean; AWider, AHigher: Integer);
    procedure SetSwitchHeight(Sender: TObject);
    function Panel(AClass: TWinControlClass; AOwner: TComponent; AParent: TWinControl): TWinControl;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure AnUntouchedControlWritesNoConstraints;
    procedure ACaptionThatWrapsLeavesConstraintsAloneToo;
    procedure TheFloorHoldsWithoutConstraints;
    procedure TheLargerMinimumCounts;
    procedure TheDevelopersMinimumIsKept;
    procedure TheDevelopersMinimumIsReadFromTheForm;
    procedure AThemeMovesTheFloorNotConstraints;
    procedure TheFloorFollowsTheDensityBothWays;
    procedure ScaleByTakesTheFloorAlong;
    procedure AMaximumIsLeftAlone;
    procedure AContainersPartsLeaveConstraintsAlone;
    procedure TheWidgetsetsLimitsAndTheFloorAreBothKept;
    procedure AFloorThatMovesOnBothSidesIsOneLayout;
    procedure AComfortableHeightIsNotUnderTheDevelopersMinimum;
    procedure AMinimumDoesNotSqueezeThePadding;
    procedure AToolBarRowHoldsACheckBox;
    procedure TheRowsOfAGroupHoldTheirItems;
    procedure AFloorThatFallsIsToldToTheContainer;
    procedure ALabelInALayoutPanelIsScaledOnce;
    procedure ALabelInALayoutPanelIsScaledByOnce;
    procedure AButtonUnderAHiddenSiblingIsScaledOnce;
    procedure AFramePutOnADenserFormIsScaledOnce;
    procedure AButtonInAFrameHasRoomForItsCaption;
    procedure AButtonAnchoredOnBothSidesKeepsItsFloor;
    procedure TheParentIsToldOnce;
    procedure AWindowIsAsLargeAsItsControl;
    procedure AVisitToADenserMonitorLeavesNothingBehind;
    procedure NorOnAFormThatShows;
    procedure NorWithAutoSize;
    procedure NorInAPanelOnAPanel;
    procedure NorInAPanelScaledAlone;
    procedure NorInAContainerThatLaysOutAtOnce;
    procedure WithoutTheParentsFontTheFloorIsMeasuredAllTheSame;
    procedure AnotherFormOfTheOldDensityIsMeasuredFor;
    procedure WithAFontOfItsOwnItIsMeasuredOnTheSpot;
    procedure ScaledAloneItIsMeasuredWhenItIsLaidOut;
    procedure AnExceptionOnTheWayLeavesThePanelLaidOut;
    procedure APanelGivesAChildTheRoomItNeeds;
    procedure ARelativePanelLeavesAChildWithoutRulesAlone;
    procedure ASwitchGivenAnotherHeightOnTheWayKeepsItsWidth;
    procedure ANewHeightOfASwitchIsToldOnce;
  end;

implementation

const
  { they lay their children out the moment one tells them of a change }
  CLayoutPanels: array[0..2] of TWinControlClass = (TTyFlowPanel, TTyStackPanel, TTyRelativePanel);
  CDensities: array[0..3] of Integer = (120, 144, 168, 192);
  { a caption, a font and a padding larger than the default theme's }
  CBigTheme =
    'TyButton, TyGlyphButton, TySpeedButton, TyToolButton, TyColorButton, TySplitButton, ' +
    'TyMenuButton, TyCheckBox, TyRadioButton, TyToggleSwitch, TyLabel, TyButtonGroup ' +
    '{ font-size: 26px; padding: 6px 9px; }';

type
  TControlCrack = class(TControl);
  TBarCrack = class(TTyCustomToolBar);   // AlignControls
  TButtonCrack = class(TTyButton)
  public
    { the room for the caption in a button ABoxH high inside its border }
    function RoomIn(ABoxH: Integer): Integer;
  end;

  { A widgetset that has limits of its own for every control -- GTK, which asks for 1 x 1 --
    writes them when the window is made: after CreateParams, before InitializeWnd. }
  TWidgetsetButton = class(TTyButton)
  protected
    procedure CreateParams(var Params: TCreateParams); override;
  public
    procedure Empty;
  end;

  { counts its layout passes, and how often a child told it of a change }
  THost = class(TCustomControl)
  protected
    procedure AlignControls(AControl: TControl; var ARect: TRect); override;
  public
    NLayouts, NTold: Integer;
    procedure AdjustSize; override;
  end;

type
  { an application's own container: side by side, each child as large as it is, the moment one of
    them tells it of a change }
  TRow = class(TCustomControl)
  private
    FBusy: Boolean;
  public
    procedure AdjustSize; override;
  end;

type
  { breaks the DPI pass off where it comes to it }
  TRaiser = class(TCustomControl)
  protected
    procedure DoAutoAdjustLayout(const AMode: TLayoutAdjustmentPolicy;
      const AXProportion, AYProportion: Double); override;
  end;

procedure TRaiser.DoAutoAdjustLayout(const AMode: TLayoutAdjustmentPolicy;
  const AXProportion, AYProportion: Double);
begin
  raise EAbort.Create('broken off');
end;

procedure TRow.AdjustSize;
var
  i, x: Integer;
begin
  inherited AdjustSize;
  if FBusy or (csDestroying in ComponentState) then Exit;
  FBusy := True;
  try
    x := 0;
    for i := 0 to ControlCount - 1 do
    begin
      Controls[i].SetBounds(x, 0, Controls[i].Width, Controls[i].Height);
      Inc(x, Controls[i].Width + 5);
    end;
  finally
    FBusy := False;
  end;
end;

function TButtonCrack.RoomIn(ABoxH: Integer): Integer;
begin
  Result := ContentBoxHeight(ABoxH, 96, CurrentStyle);
end;

procedure TWidgetsetButton.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  Constraints.SetInterfaceConstraints(3, 2, 900, 800);
end;

procedure TWidgetsetButton.Empty;
begin
  SetSizeFloor(0, 0);
end;

procedure THost.AlignControls(AControl: TControl; var ARect: TRect);
begin
  Inc(NLayouts);
  inherited AlignControls(AControl, ARect);
end;

procedure THost.AdjustSize;
begin
  Inc(NTold);
  inherited AdjustSize;
end;

procedure TTySizeFloorTest.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FForm := TForm.CreateNew(nil);
  FForm.Font.PixelsPerInch := 96;
  FForm.Font.Size := 9;
  FForm.Position := poDesigned;
  FForm.SetBounds(-6000, -6000, 800, 600);
end;

procedure TTySizeFloorTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FCtl);
end;

procedure TTySizeFloorTest.ShowForm;
begin
  FForm.Visible := True;
  Application.ProcessMessages;
end;

function TTySizeFloorTest.Make(AClass: TControlClass; const AName: string): TControl;
var
  i: Integer;
begin
  Result := AClass.Create(FForm);
  Result.Name := AName;
  if Result is TTyCustomControl then
    TTyCustomControl(Result).Controller := FCtl
  else
    TTyGraphicControl(Result).Controller := FCtl;
  Result.Parent := FForm;
  Result.SetBounds(20, 20, 400, 90);
  if Result is TTyButtonGroup then
    for i := 1 to 3 do
      TTyButtonGroup(Result).Items.Add('Number ' + IntToStr(i))
  else
    TControlCrack(Result).Caption := 'A caption to measure';
end;

procedure TTySizeFloorTest.ForEach(AProc: TFloorProc);
const
  CClasses: array[0..11] of TControlClass = (TTyButton, TTyCheckBox, TTyRadioButton,
    TTyToggleSwitch, TTyLabel, TTyButtonGroup, TTyGlyphButton, TTySpeedButton, TTyToolButton,
    TTyDropDownButton, TTyMenuButton, TTyColorButton);
var
  i: Integer;
  c: TControl;
begin
  for i := 0 to High(CClasses) do
  begin
    c := Make(CClasses[i], 'C' + IntToStr(i));
    AProc(c);
    c.Free;
  end;
end;

procedure TTySizeFloorTest.Squeeze(AControl: TControl);
begin
  AControl.SetBounds(20, 20, 1, 1);
  AControl.Invalidate;
  AControl.SetBounds(20, 20, 1, 1);
end;

function TTySizeFloorTest.Text(AComponent: TComponent): string;
var
  bin: TMemoryStream;
  s: TStringStream;
begin
  bin := TMemoryStream.Create;
  s := TStringStream.Create('');
  try
    bin.WriteComponent(AComponent);
    bin.Position := 0;
    ObjectBinaryToText(bin, s);
    Result := s.DataString;
  finally
    s.Free;
    bin.Free;
  end;
end;

procedure TTySizeFloorTest.CheckNothingWritten(AControl: TControl);
begin
  AssertTrue(AControl.ClassName + ' has a floor to write',
    AControl.Constraints.EffectiveMinHeight > 0);
  AssertEquals(AControl.ClassName + ': nobody set one', 0,
    Pos('Constraints.', Text(AControl)));
end;

procedure TTySizeFloorTest.AnUntouchedControlWritesNoConstraints;
begin
  ForEach(@CheckNothingWritten);
end;

{ A wrapping caption has a floor of another kind, worked out on a path of its own. }
procedure TTySizeFloorTest.ACaptionThatWrapsLeavesConstraintsAloneToo;

  function Wrapping(AClass: TControlClass; const AName: string): TControl;
  begin
    Result := Make(AClass, AName);
    if Result is TTyButton then TTyButton(Result).WordWrap := True
    else if Result is TTyCheckBox then TTyCheckBox(Result).WordWrap := True
    else if Result is TTyRadioButton then TTyRadioButton(Result).WordWrap := True
    else (Result as TTyLabel).WordWrap := True;
  end;

const
  CClasses: array[0..3] of TControlClass = (TTyButton, TTyCheckBox, TTyRadioButton, TTyLabel);
var
  i: Integer;
  c: TControl;
begin
  for i := 0 to High(CClasses) do
  begin
    c := Wrapping(CClasses[i], 'W' + IntToStr(i));
    CheckNothingWritten(c);
    CheckKeptWhileItRuns(c);
    c.Free;
  end;
end;

procedure TTySizeFloorTest.CheckHoldsAlone(AControl: TControl);
begin
  AssertTrue(AControl.ClassName + ': a line of text at least',
    AControl.Constraints.EffectiveMinHeight >= 8);
  { a label is clipped at its sides, not at its foot: it has no least width }
  AssertEquals(AControl.ClassName + ': a least width', not (AControl is TTyLabel),
    AControl.Constraints.EffectiveMinWidth >= 40);
  Squeeze(AControl);
  AssertEquals(AControl.ClassName + ': no lower than its content',
    AControl.Constraints.EffectiveMinHeight, AControl.Height);
  if not (AControl is TTyLabel) then
    AssertEquals(AControl.ClassName + ': no narrower either',
      AControl.Constraints.EffectiveMinWidth, AControl.Width);
end;

procedure TTySizeFloorTest.TheFloorHoldsWithoutConstraints;
begin
  ForEach(@CheckHoldsAlone);
end;

procedure TTySizeFloorTest.CheckTheLargerCounts(AControl: TControl);
var
  s: string;
  floorW, floorH: Integer;
begin
  s := AControl.ClassName + ': ';
  Squeeze(AControl);
  floorW := AControl.Width;
  floorH := AControl.Height;
  { smaller than the control's own: kept as it was set, and without effect }
  AControl.Constraints.MinWidth := 5;
  AControl.Constraints.MinHeight := 3;
  Squeeze(AControl);
  if not (AControl is TTyLabel) then
    AssertEquals(s + 'a small minimum, the width', floorW, AControl.Width);
  AssertEquals(s + 'a small minimum, the height', floorH, AControl.Height);
  AssertEquals(s + 'and it is still there', 5, AControl.Constraints.MinWidth);
  { larger }
  AControl.Constraints.MinWidth := 350;
  AControl.Constraints.MinHeight := 70;
  Squeeze(AControl);
  AssertEquals(s + 'a large minimum, the width', 350, AControl.Width);
  AssertEquals(s + 'a large minimum, the height', 70, AControl.Height);
  { and taken away again }
  AControl.Constraints.MinWidth := 0;
  AControl.Constraints.MinHeight := 0;
  AControl.Invalidate;
  AssertEquals(s + 'none any more', 0, AControl.Constraints.MinWidth);
  AssertEquals(s + 'in height either', 0, AControl.Constraints.MinHeight);
  Squeeze(AControl);
  AssertEquals(s + 'back at its own, the width', floorW, AControl.Width);
  AssertEquals(s + 'back at its own, the height', floorH, AControl.Height);
end;

procedure TTySizeFloorTest.TheLargerMinimumCounts;
begin
  ForEach(@CheckTheLargerCounts);
end;

procedure TTySizeFloorTest.CheckKeptWhileItRuns(AControl: TControl);
var
  s: string;

  procedure Same(const AWhen: string);
  begin
    AssertEquals(s + AWhen + ', the width', 11, AControl.Constraints.MinWidth);
    AssertEquals(s + AWhen + ', the height', 345, AControl.Constraints.MinHeight);
    AssertEquals(s + AWhen + ', nothing at the top', 0, AControl.Constraints.MaxWidth);
  end;

begin
  { one of them below the control's own, the other above }
  s := AControl.ClassName + ': ';
  AControl.Constraints.MinWidth := 11;
  AControl.Constraints.MinHeight := 345;
  Same('set');
  if AControl is TTyButtonGroup then
    TTyButtonGroup(AControl).Items.Add('A longer one by far')
  else
    TControlCrack(AControl).Caption := 'Another caption, a longer one by far';
  Same('another caption');
  AControl.Invalidate;
  Same('painted');
  AControl.SetBounds(20, 20, 420, 360);
  Same('another size');
  FCtl.LoadThemeCss(CBigTheme);
  Same('another theme');
  AControl.AutoSize := True;
  Same('sizing itself');
end;

procedure TTySizeFloorTest.TheDevelopersMinimumIsKept;
begin
  ShowForm;
  ForEach(@CheckKeptWhileItRuns);
end;

procedure TTySizeFloorTest.CheckKeptThroughAFormFile(AControl: TControl);
var
  back: TForm;
  bin: TMemoryStream;
  c: TControl;
  s: string;
begin
  s := AControl.ClassName + ': ';
  AControl.Constraints.MinWidth := 350;
  AControl.Constraints.MinHeight := 70;
  bin := TMemoryStream.Create;
  back := TForm.CreateNew(nil);
  try
    bin.WriteComponent(FForm);
    bin.Position := 0;
    bin.ReadComponent(back);
    c := back.FindComponent(AControl.Name) as TControl;
    AssertEquals(s + 'the width', 350, c.Constraints.MinWidth);
    AssertEquals(s + 'the height', 70, c.Constraints.MinHeight);
    AssertEquals(s + 'and nothing else', 0, c.Constraints.MaxWidth + c.Constraints.MaxHeight);
    c.SetBounds(0, 0, 1, 1);
    AssertEquals(s + 'and it counts', 350, c.Width);
    AssertEquals(s + 'in height too', 70, c.Height);
  finally
    back.Free;
    bin.Free;
  end;
end;

procedure TTySizeFloorTest.TheDevelopersMinimumIsReadFromTheForm;
begin
  ForEach(@CheckKeptThroughAFormFile);
end;

procedure TTySizeFloorTest.CheckTheThemeMovesIt(AControl: TControl);
var
  s: string;
  w, h, bigH: Integer;
begin
  s := AControl.ClassName + ': ';
  FCtl.LoadThemeCss('');
  Squeeze(AControl);
  w := AControl.Width;
  h := AControl.Height;
  FCtl.LoadThemeCss(CBigTheme);
  Application.ProcessMessages;
  bigH := AControl.Constraints.EffectiveMinHeight;
  AssertTrue(Format('%sa larger font, a larger floor (%d -> %d)', [s, h, bigH]), bigH > h + 4);
  AssertEquals(s + 'and the control has grown to it', bigH, AControl.Height);
  if not (AControl is TTyLabel) then
    AssertEquals(s + 'to both sides', AControl.Constraints.EffectiveMinWidth, AControl.Width);
  AssertEquals(s + 'nothing in Constraints', 0,
    AControl.Constraints.MinWidth + AControl.Constraints.MinHeight);
  FCtl.LoadThemeCss('');
  Application.ProcessMessages;
  AssertEquals(s + 'and back: the floor falls', h, AControl.Constraints.EffectiveMinHeight);
  AssertEquals(s + 'the size it grew to stays', bigH, AControl.Height);
  Squeeze(AControl);
  AssertEquals(s + 'until it is set', h, AControl.Height);
  AssertEquals(s + 'the width as before', w, AControl.Width);
end;

procedure TTySizeFloorTest.AThemeMovesTheFloorNotConstraints;
begin
  ShowForm;
  ForEach(@CheckTheThemeMovesIt);
end;

procedure TTySizeFloorTest.CheckBothWaysOverTheDensity(AControl: TControl);
var
  s: string;
  w, h, i: Integer;
begin
  { What a window dragged to a denser monitor and back does, for a control a few pixels above
    its floor -- a measured floor is not exactly proportional -- and with ParentFont, where the
    control's font reaches the new density only after its own bounds have been scaled. }
  s := AControl.ClassName + ': ';
  for i := 1 to 2 do   // twice, see Squeeze
  begin
    AControl.SetBounds(20, 20, AControl.Constraints.EffectiveMinWidth + 10,
      AControl.Constraints.EffectiveMinHeight + 4);
    AControl.Invalidate;
  end;
  w := AControl.Width;
  h := AControl.Height;
  AControl.Constraints.MinHeight := 10;
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 240, FForm.Width, MulDiv(FForm.Width, 240, 96));
  AssertEquals(s + 'the developer''s is scaled by LCL', 25, AControl.Constraints.MinHeight);
  AssertTrue(Format('%sthe floor is that of the monitor (%d, %d at 96)',
    [s, AControl.Constraints.EffectiveMinHeight, h]),
    AControl.Constraints.EffectiveMinHeight >= 2 * (h - 4));
  AssertEquals(s + 'the control is as much larger', MulDiv(h, 240, 96), AControl.Height);
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 240, 96, FForm.Width, MulDiv(FForm.Width, 96, 240));
  AssertEquals(s + 'and back, the height', h, AControl.Height);
  AssertEquals(s + 'and back, the width', w, AControl.Width);
  AssertEquals(s + 'the developer''s too', 10, AControl.Constraints.MinHeight);
  AssertEquals(s + 'and the floor', h - 4, AControl.Constraints.EffectiveMinHeight);
end;

procedure TTySizeFloorTest.TheFloorFollowsTheDensityBothWays;
begin
  ForEach(@CheckBothWaysOverTheDensity);
end;

procedure TTySizeFloorTest.CheckScaleBy(AControl: TControl);
var
  s: string;
  w, h: Integer;
begin
  { ScaleBy(1, 2) of a control at its floor: held to the floor of the size it has now, it would
    not get smaller at all }
  s := AControl.ClassName + ': ';
  Squeeze(AControl);
  w := AControl.Width;
  h := AControl.Height;
  FForm.DisableAutoSizing;
  try
    FForm.ScaleBy(1, 2);
    AssertTrue(Format('%shalf as high (%d of %d)', [s, AControl.Height, h]),
      AControl.Height <= h div 2 + 1);
    if not (AControl is TTyLabel) then
      AssertTrue(Format('%shalf as wide (%d of %d)', [s, AControl.Width, w]),
        AControl.Width <= w div 2 + 1);
    FForm.ScaleBy(2, 1);
  finally
    FForm.EnableAutoSizing;
  end;
end;

procedure TTySizeFloorTest.ScaleByTakesTheFloorAlong;
begin
  ForEach(@CheckScaleBy);
end;

procedure TTySizeFloorTest.AMaximumIsLeftAlone;
var
  b: TControl;
begin
  { TSizeConstraints raises a maximum below a new minimum: the measured minimum did that to the
    developer's maximum, and that was saved as well }
  b := Make(TTyButton, 'B');
  b.Constraints.MaxWidth := 30;
  b.Constraints.MaxHeight := 6;
  b.Invalidate;
  TControlCrack(b).Caption := 'A longer caption than before';
  AssertEquals('as it was set', 30, b.Constraints.MaxWidth);
  AssertEquals('the height as well', 6, b.Constraints.MaxHeight);
  b.SetBounds(20, 20, 500, 80);
  AssertEquals('the caption still has its room', b.Constraints.EffectiveMinWidth, b.Width);
end;

{ The buttons a control makes for itself and sizes by a token of its own have no floor. }
procedure TTySizeFloorTest.AContainersPartsLeaveConstraintsAlone;
var
  p: TTyPageScroller;
  e: TTyLabeledEdit;
  i: Integer;
begin
  p := TTyPageScroller.Create(FForm);
  p.Parent := FForm;
  p.Controller := FCtl;
  p.SetBounds(0, 0, 200, 40);
  for i := 0 to p.ControlCount - 1 do
    if p.Controls[i] is TTyCustomButton then
    begin
      AssertEquals('an arrow has no floor', 0, p.Controls[i].Constraints.EffectiveMinWidth);
      p.Controls[i].Constraints.MinWidth := 21;
      p.Controls[i].Invalidate;
      AssertEquals('and leaves what is set on it', 21, p.Controls[i].Constraints.MinWidth);
    end;
  e := TTyLabeledEdit.Create(FForm);
  e.Parent := FForm;
  e.Controller := FCtl;
  e.EditLabel.Caption := 'A name';
  e.EditLabel.Constraints.MinWidth := 130;
  e.EditLabel.Caption := 'Another name';
  AssertEquals('the label of an edit', 130, e.EditLabel.Constraints.MinWidth);
end;

procedure TTySizeFloorTest.TheWidgetsetsLimitsAndTheFloorAreBothKept;
var
  b: TWidgetsetButton;
  w, h: Integer;
begin
  b := Make(TWidgetsetButton, 'B') as TWidgetsetButton;
  w := b.Constraints.EffectiveMinWidth;
  h := b.Constraints.EffectiveMinHeight;
  AssertTrue('setup: a floor', (w > 40) and (h > 8));
  b.HandleNeeded;
  AssertEquals('the window is made: the floor holds, the width', w, b.Constraints.EffectiveMinWidth);
  AssertEquals('the height', h, b.Constraints.EffectiveMinHeight);
  AssertEquals('and the widgetset''s maximum', 900, b.Constraints.MaxInterfaceWidth);
  AssertEquals('in height too', 800, b.Constraints.MaxInterfaceHeight);
  b.Caption := 'A caption that takes a good deal more room';
  AssertTrue('another caption', b.Constraints.EffectiveMinWidth > w);
  AssertEquals('leaves its maximum', 900, b.Constraints.MaxInterfaceWidth);
  { made anew, as for another BorderStyle }
  w := b.Constraints.EffectiveMinWidth;
  RecreateWnd(b);
  b.HandleNeeded;
  AssertEquals('another window, the same floor', w, b.Constraints.EffectiveMinWidth);
  b.Empty;
  AssertEquals('no floor: the widgetset''s minimum is there again, the width', 3,
    b.Constraints.EffectiveMinWidth);
  AssertEquals('the height', 2, b.Constraints.EffectiveMinHeight);
end;

procedure TTySizeFloorTest.AFloorThatMovesOnBothSidesIsOneLayout;
var
  host: THost;
  c: TTyCheckBox;
begin
  { two properties set one after the other laid the whole form out twice }
  host := THost.Create(FForm);
  host.Parent := FForm;
  host.SetBounds(0, 0, 500, 300);
  c := Make(TTyCheckBox, 'C') as TTyCheckBox;
  c.Parent := host;
  ShowForm;
  c.SetBounds(20, 20, 1, 1);
  Application.ProcessMessages;
  host.NLayouts := 0;
  c.StyleOverride := 'font-size: 30px;';
  AssertEquals('grown to the new floor', c.Constraints.EffectiveMinHeight, c.Height);
  AssertEquals('in width too', c.Constraints.EffectiveMinWidth, c.Width);
  { one that finds the control too small, one that finds nothing left to do }
  AssertEquals('the layouts it took', 2, host.NLayouts);
end;

procedure TTySizeFloorTest.AComfortableHeightIsNotUnderTheDevelopersMinimum;
var
  b: TTyButton;
  bar: TTyToolBar;
  t: TTyToolButton;
  h: Integer;
begin
  b := Make(TTyButton, 'B') as TTyButton;
  h := b.ComfortableHeight;
  b.Constraints.MinHeight := 7;
  AssertEquals('a small one changes nothing', h, b.ComfortableHeight);
  b.Constraints.MinHeight := 71;
  AssertEquals('a row has to hold the button', 71, b.ComfortableHeight);
  b.Constraints.MinHeight := 0;
  AssertEquals('and not for good', h, b.ComfortableHeight);
  { and the row of a tool bar does }
  bar := TTyToolBar.Create(FForm);
  bar.Parent := FForm;
  bar.Controller := FCtl;
  t := TTyToolButton.Create(FForm);
  t.Controller := FCtl;
  t.Caption := 'Tool';
  t.Constraints.MinHeight := 71;
  t.Constraints.MinWidth := 123;
  t.Parent := bar;
  t := TTyToolButton.Create(FForm);
  t.Controller := FCtl;
  t.Caption := 'Next';
  t.Parent := bar;
  ShowForm;
  AssertEquals('the other tool is as high', 71, t.Height);
  AssertTrue('and beside the first, not under it', t.Left >= 123);
end;

procedure TTySizeFloorTest.AMinimumDoesNotSqueezeThePadding;
var
  b: TButtonCrack;
  room: Integer;
begin
  { The padding of a low button gives way to its content, and how much the content needs was
    read from Constraints: a minimum taken for it leaves no padding at all. }
  FCtl.LoadThemeCss('TyButton { padding: 8px 8px; border: none; }');
  b := Make(TButtonCrack, 'B') as TButtonCrack;
  room := b.RoomIn(71);
  AssertEquals('setup: the padding is there', 71 - 16, room);
  b.Constraints.MinHeight := 71;
  AssertEquals('and stays', room, b.RoomIn(71));
end;

{ A row is as high as the highest thing in it, and that need not be a button. }
procedure TTySizeFloorTest.AToolBarRowHoldsACheckBox;
var
  bar: TTyToolBar;
  c: TTyCheckBox;
  t: TTyToolButton;
  r: TRect;
begin
  bar := TTyToolBar.Create(FForm);
  bar.Parent := FForm;
  bar.Controller := FCtl;
  bar.ButtonHeight := 20;
  c := TTyCheckBox.Create(FForm);
  c.Controller := FCtl;
  c.StyleOverride := 'font-size: 40px;';
  c.Caption := 'Check';
  c.Parent := bar;
  t := TTyToolButton.Create(FForm);
  t.Controller := FCtl;
  t.Caption := 'Tool';
  t.Parent := bar;
  { one pass: the check box still has the height from before its floor rose }
  AssertTrue('setup: lower than it can be', c.Height < c.Constraints.EffectiveMinHeight);
  r := bar.ClientRect;
  TBarCrack(bar).AlignControls(nil, r);
  AssertEquals('placed by the height it gets, not the one it had', t.Top, c.Top);
  ShowForm;
  AssertTrue('setup: higher than a button is comfortable at',
    c.Constraints.EffectiveMinHeight > t.ComfortableHeight + 5);
  AssertEquals('the tool beside it takes the height of the row',
    c.Constraints.EffectiveMinHeight, t.Height);
  AssertEquals('and stands in the same row', c.Top, t.Top);
end;

procedure TTySizeFloorTest.TheRowsOfAGroupHoldTheirItems;

  procedure Check(AGroup: TWinControl; const AWhat: string);
  var
    i: Integer;
    a, b: TControl;
  begin
    AssertEquals(AWhat + ': setup', 3, AGroup.ControlCount);
    AssertTrue(AWhat + ': setup, higher than a row of the theme',
      AGroup.Controls[0].Constraints.EffectiveMinHeight > 30);
    for i := 1 to 2 do
    begin
      a := AGroup.Controls[i - 1];
      b := AGroup.Controls[i];
      AssertTrue(Format('%s: item %d (at %d) under the one before it (to %d)',
        [AWhat, i, b.Top, a.Top + a.Height]), b.Top >= a.Top + a.Height);
    end;
  end;

var
  r: TTyRadioGroup;
  c: TTyCheckGroup;
begin
  FCtl.LoadThemeCss(':root { --row-height: 20px; } ' +
    'TyRadioButton, TyCheckBox { font-size: 30px; }');
  r := TTyRadioGroup.Create(FForm);
  r.Parent := FForm;
  r.Controller := FCtl;
  r.SetBounds(0, 0, 200, 300);
  r.Items.CommaText := 'One,Two,Three';
  Check(r, 'the radio group');
  c := TTyCheckGroup.Create(FForm);
  c.Parent := FForm;
  c.Controller := FCtl;
  c.SetBounds(0, 0, 200, 300);
  c.Items.CommaText := 'One,Two,Three';
  Check(c, 'the check group');
end;

procedure TTySizeFloorTest.AFloorThatFallsIsToldToTheContainer;
var
  host: THost;
  c: TControl;
begin
  { one that lays its children out by what they need closes up when they need less; the control
    itself has nothing to do then }
  host := THost.Create(FForm);
  host.Parent := FForm;
  host.SetBounds(0, 0, 500, 300);
  c := Make(TTyButton, 'C');
  c.Parent := host;
  host.NTold := 0;
  c.Invalidate;
  AssertEquals('nothing new', 0, host.NTold);
  TControlCrack(c).Caption := 'A';
  AssertTrue('setup: it needs less', c.Constraints.EffectiveMinWidth < 100);
  AssertTrue('it was told', host.NTold > 0);
end;

procedure TTySizeFloorTest.ToDensity(AFrom, ATo: Integer);
begin
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, FForm.Width,
    MulDiv(FForm.Width, ATo, AFrom));
end;

function TTySizeFloorTest.Panel(AClass: TWinControlClass; AOwner: TComponent;
  AParent: TWinControl): TWinControl;
begin
  Result := AClass.Create(AOwner);
  (Result as TTyCustomControl).Controller := FCtl;
  Result.Parent := AParent;
  Result.SetBounds(10, 10, 300, 200);
end;

{ The floor was scaled first and told to the panel, which sized the label up to it at once, and
  LCL then scaled that size again. A label is where it shows: AutoSize off and a few pixels above
  its floor, as the designer leaves it. }
procedure TTySizeFloorTest.ALabelInALayoutPanelIsScaledOnce;
var
  i, k, h, ppi: Integer;
  p: TWinControl;
  l: TControl;
  s: string;
begin
  for i := 0 to High(CLayoutPanels) do
    for k := 0 to High(CDensities) do
    begin
      ppi := CDensities[k];
      p := Panel(CLayoutPanels[i], FForm, FForm);
      l := Make(TTyLabel, 'L');
      l.Parent := p;
      h := l.Constraints.EffectiveMinHeight + 2;
      l.SetBounds(0, 0, 60, h);
      s := Format('%s at %d: ', [p.ClassName, ppi]);
      ToDensity(96, ppi);
      AssertEquals(s + 'the width', Round(60 * ppi / 96), l.Width);
      AssertEquals(s + 'the height', Max(Round(h * ppi / 96), l.Constraints.EffectiveMinHeight),
        l.Height);
      ToDensity(ppi, 96);
      AssertEquals(s + 'and back, the width', 60, l.Width);
      AssertEquals(s + 'and back, the height', h, l.Height);
      l.Free;
      p.Free;
    end;
end;

procedure TTySizeFloorTest.ALabelInALayoutPanelIsScaledByOnce;
var
  i, h: Integer;
  p: TWinControl;
  l: TControl;
begin
  for i := 0 to High(CLayoutPanels) do
  begin
    p := Panel(CLayoutPanels[i], FForm, FForm);
    l := Make(TTyLabel, 'L');
    l.Parent := p;
    h := l.Constraints.EffectiveMinHeight + 2;
    l.SetBounds(0, 0, 60, h);
    FForm.ScaleBy(3, 2);
    AssertEquals(p.ClassName + ': the width', 90, l.Width);
    AssertEquals(p.ClassName + ': the height', MulDiv(h, 3, 2), l.Height);
    FForm.ScaleBy(2, 3);
    l.Free;
    p.Free;
  end;
end;

procedure TTySizeFloorTest.AButtonUnderAHiddenSiblingIsScaledOnce;
var
  k, w, h: Integer;
  p: TTyRelativePanel;
  b, hidden: TControl;
begin
  for k := 0 to High(CDensities) do
  begin
    p := Panel(TTyRelativePanel, FForm, FForm) as TTyRelativePanel;
    hidden := Make(TTyCheckBox, 'H');
    hidden.Visible := False;
    hidden.Parent := p;
    b := Make(TTyButton, 'B');
    b.Parent := p;
    p.ControlCollection.ItemOf(b).Below := hidden;
    w := b.Constraints.EffectiveMinWidth + 4;
    h := b.Constraints.EffectiveMinHeight + 2;
    b.SetBounds(0, 0, w, h);
    ToDensity(96, CDensities[k]);
    { measured there, a caption can need a little more than its share }
    AssertEquals(Format('at %d, the width', [CDensities[k]]),
      Max(Round(w * CDensities[k] / 96), b.Constraints.EffectiveMinWidth), b.Width);
    AssertEquals(Format('at %d, the height', [CDensities[k]]),
      Max(Round(h * CDensities[k] / 96), b.Constraints.EffectiveMinHeight), b.Height);
    ToDensity(CDensities[k], 96);
    b.Free;
    hidden.Free;
    p.Free;
  end;
end;

{ A frame made at 96 PPI, on a form that is at 192: LCL scales it as it arrives. }
procedure TTySizeFloorTest.AFramePutOnADenserFormIsScaledOnce;
var
  i: Integer;
  fr: TFrame;
  l: TControl;
  was: Boolean;
begin
  was := Forms.Application.Scaled;
  Forms.Application.Scaled := True;
  try
    ToDensity(96, 192);
    for i := 0 to High(CLayoutPanels) do
    begin
      fr := TFrame.Create(nil);
      try
        fr.SetBounds(0, 0, 500, 300);
        l := Make(TTyLabel, 'L');
        l.Parent := Panel(CLayoutPanels[i], fr, fr);
        l.SetBounds(0, 0, 60, 3 * l.Constraints.EffectiveMinHeight);
        AssertTrue('setup: higher than it needs to be there', l.Height > 30);
        fr.Tag := l.Height;
        fr.Parent := FForm;
        AssertEquals(CLayoutPanels[i].ClassName + ': the width', 120, l.Width);
        AssertEquals(CLayoutPanels[i].ClassName + ': the height', 2 * fr.Tag, l.Height);
        l.Free;
      finally
        fr.Free;
      end;
    end;
  finally
    Forms.Application.Scaled := was;
  end;
end;

{ LCL does not scale the frame here, but the fonts on it take the density of the form, and the
  captions need more room. A panel that lays out as soon as it is told moved the button once too
  often, before its own floor had risen, and nothing moved it again: LCL applies a minimum where
  bounds change. }
procedure TTySizeFloorTest.AButtonInAFrameHasRoomForItsCaption;
var
  fr: TFrame;
  p: TWinControl;
  l, b: TControl;
begin
  AssertFalse('setup: not scaled', Forms.Application.Scaled);
  ToDensity(96, 192);
  fr := TFrame.Create(nil);
  try
    fr.SetBounds(0, 0, 500, 300);
    p := Panel(TTyStackPanel, fr, fr);
    l := Make(TTyLabel, 'L');
    l.Parent := p;
    b := Make(TTyButton, 'B');
    b.Parent := p;
    l.SetBounds(0, 0, 200, 1);
    b.SetBounds(0, 0, 200, 1);
    AssertEquals('setup: at its floor', b.Constraints.EffectiveMinHeight, b.Height);
    fr.Parent := FForm;
    AssertTrue('setup: it needs more now', b.Constraints.EffectiveMinHeight >= 25);
    AssertEquals('and has it', b.Constraints.EffectiveMinHeight, b.Height);
    AssertEquals('as has the label above it', l.Constraints.EffectiveMinHeight, l.Height);
  finally
    fr.Free;
  end;
end;

{ The floor has to be scaled before LCL works the new bounds out, and not after: LCL holds the width
  between the two anchors to it, and with the old one the button stayed as narrow as it was. }
procedure TTySizeFloorTest.AButtonAnchoredOnBothSidesKeepsItsFloor;
var
  k, floor: Integer;
  p: TPanel;
  b: TControl;
begin
  for k := 0 to High(CDensities) do
  begin
    p := TPanel.Create(FForm);
    p.Parent := FForm;
    p.BevelOuter := bvNone;
    b := Make(TTyButton, 'B');
    floor := b.Constraints.EffectiveMinWidth;
    p.SetBounds(10, 10, floor + 20, 60);
    b.Parent := p;
    b.SetBounds(10, 10, floor, 28);
    b.Anchors := [akLeft, akTop, akRight];
    ToDensity(96, CDensities[k]);
    AssertEquals(Format('at %d', [CDensities[k]]), Round(floor * CDensities[k] / 96), b.Width);
    ToDensity(CDensities[k], 96);
    b.Free;
    p.Free;
  end;
end;

procedure TTySizeFloorTest.TheParentIsToldOnce;
var
  host: THost;
  l: TTyLabel;
begin
  host := THost.Create(FForm);
  host.Parent := FForm;
  host.SetBounds(0, 0, 500, 300);
  l := Make(TTyLabel, 'L') as TTyLabel;
  l.Parent := host;
  l.SetBounds(0, 0, 60, 1);
  host.NTold := 0;
  l.Caption := 'Two' + LineEnding + 'lines';
  AssertTrue('setup: too low now', l.Height < l.Constraints.EffectiveMinHeight);
  AssertEquals('once', 1, host.NTold);
  { what the application asks for itself goes on as ever }
  l.AdjustSize;
  AssertEquals('and once more', 2, host.NTold);
end;

{ Qt holds a widget to the maximum itself. On every widgetset, the window is what LCL says. }
procedure TTySizeFloorTest.AWindowIsAsLargeAsItsControl;
var
  b, c: TWinControl;

  procedure Check(const AWhen: string; AControl: TWinControl);
  var
    w, h: Integer;
  begin
    Application.ProcessMessages;
    AssertTrue('setup', GetWindowSize(AControl.Handle, w, h));
    AssertEquals(AWhen + ', the width', AControl.Width, w);
    AssertEquals(AWhen + ', the height', AControl.Height, h);
  end;

begin
  b := Make(TTyButton, 'B') as TWinControl;
  b.Constraints.MaxWidth := 40;
  c := Make(TTyCheckBox, 'C') as TWinControl;
  c.Constraints.MaxHeight := 6;
  c.Top := 200;
  ShowForm;
  AssertTrue('setup: wider than its maximum', b.Width > 40);
  AssertTrue('setup: higher than its maximum', c.Height > 6);
  Check('the button', b);
  Check('the check box', c);
  b.Constraints.MinHeight := 5;
  Check('after another constraint', b);
  b.Constraints.MaxWidth := 50;
  Check('another maximum', b);
  TControlCrack(b).Caption := 'A longer caption than it was';
  Check('another caption', b);
  RecreateWnd(b);
  Check('another window', b);
  ToDensity(96, 144);
  Check('another density', b);
  Check('another density, the check box', c);
end;

{ #734. A control with the font of its parent -- the usual case -- is back at the old density's font
  after its own part of the pass. Measured then, its floor was that of the monitor the form was
  leaving, and the panel, which keeps the size a child has, held it to that for good. }
procedure TTySizeFloorTest.CheckRoundTrips(AShown, AAutoSize: Boolean; AWider, AHigher: Integer);
const
  CClasses: array[0..5] of TControlClass = (TTyButton, TTyCheckBox, TTyRadioButton,
    TTyToggleSwitch, TTyLabel, TTyButtonGroup);
  CTrip: array[0..7] of Integer = (144, 96, 192, 96, 120, 168, 144, 96);
var
  i, k, n, from: Integer;
  p, beside: TWinControl;
  ins, outs: array[0..High(CClasses)] of TControl;
  ws, hs: array[0..High(CClasses)] of Integer;
  s: string;

  procedure Settle;
  begin
    if AShown then Application.ProcessMessages;
  end;

begin
  FForm.SetBounds(-6000, -6000, 1200, 900);
  if AShown then ShowForm;
  for i := 0 to High(CLayoutPanels) do
  begin
    p := Panel(CLayoutPanels[i], FForm, FForm);
    p.SetBounds(0, 0, 1100, 400);
    beside := TPanel.Create(FForm);
    beside.Parent := FForm;
    beside.SetBounds(0, 420, 1100, 400);
    for k := 0 to High(CClasses) do
    begin
      ins[k] := Make(CClasses[k], 'I' + IntToStr(k));
      outs[k] := Make(CClasses[k], 'O' + IntToStr(k));
      ins[k].Parent := p;
      outs[k].Parent := beside;
      if p is TTyRelativePanel then
        with TTyRelativePanel(p).ControlCollection.ItemOf(ins[k]) do
        begin
          AlignLeftWithPanel := True;
          if k = 0 then AlignTopWithPanel := True else Below := ins[k - 1];
        end;
      for n := 1 to 2 do   // twice, see Squeeze
      begin
        outs[k].SetBounds(0, k * 60, outs[k].Constraints.EffectiveMinWidth + AWider,
          outs[k].Constraints.EffectiveMinHeight + AHigher);
        ins[k].SetBounds(0, 0, outs[k].Width, outs[k].Height);
        outs[k].Invalidate;
        ins[k].Invalidate;
      end;
      ins[k].AutoSize := AAutoSize;
      outs[k].AutoSize := AAutoSize;
    end;
    Settle;
    for k := 0 to High(CClasses) do
    begin
      ws[k] := ins[k].Width;
      hs[k] := ins[k].Height;
    end;
    from := 96;
    for n := 0 to High(CTrip) do
    begin
      ToDensity(from, CTrip[n]);
      from := CTrip[n];
      Settle;
      for k := 0 to High(CClasses) do
      begin
        s := Format('%s, stop %d at %d, %s: ', [p.ClassName, n + 1, from, ins[k].ClassName]);
        { LCL sizes a control outside to its floor only on a form that shows }
        if AShown then
        begin
          AssertEquals(s + 'as wide as outside', outs[k].Width, ins[k].Width);
          AssertEquals(s + 'as high as outside', outs[k].Height, ins[k].Height);
        end;
        if (from = 96) and (AAutoSize or (AWider > 0)) then
        begin
          AssertEquals(s + 'the width it had', ws[k], ins[k].Width);
          AssertEquals(s + 'the height it had', hs[k], ins[k].Height);
        end;
      end;
    end;
    for k := 0 to High(CClasses) do
    begin
      ins[k].Free;
      outs[k].Free;
    end;
    p.Free;
    beside.Free;
  end;
end;

procedure TTySizeFloorTest.AVisitToADenserMonitorLeavesNothingBehind;
begin
  CheckRoundTrips(False, False, 13, 5);
end;

procedure TTySizeFloorTest.NorOnAFormThatShows;
begin
  CheckRoundTrips(True, False, 13, 5);
  { at the floor itself, where every pixel it rises shows }
  CheckRoundTrips(True, False, 0, 0);
end;

procedure TTySizeFloorTest.NorWithAutoSize;
begin
  CheckRoundTrips(True, True, 13, 5);
end;

procedure TTySizeFloorTest.NorInAPanelOnAPanel;
var
  i, k: Integer;
  host, p: TWinControl;
  b: array[0..1] of TControl;
  w, h: array[0..1] of Integer;
begin
  { between the form and the panel is another control whose font comes and goes in the pass: one of
    LCL's and one of this library's }
  for i := 0 to 1 do
  begin
    if i = 0 then
    begin
      host := TPanel.Create(FForm);
      host.Parent := FForm;
      host.SetBounds(0, 0, 700, 400);
    end
    else
      host := Panel(TTyFlowPanel, FForm, FForm);
    p := Panel(TTyFlowPanel, FForm, host);
    p.SetBounds(0, 0, 600, 200);
    for k := 0 to 1 do
    begin
      b[k] := Make(TTyButton, Format('B%d%d', [i, k]));
      b[k].Parent := p;
      if k = 1 then TTyButton(b[k]).Font.Italic := True;   // a font of its own
      b[k].SetBounds(0, 0, b[k].Constraints.EffectiveMinWidth + 3,
        b[k].Constraints.EffectiveMinHeight + 2);
      w[k] := b[k].Width;
      h[k] := b[k].Height;
    end;
    ToDensity(96, 192);
    AssertTrue('setup: it is larger there', b[0].Height >= 2 * h[0]);
    ToDensity(192, 96);
    for k := 0 to 1 do
    begin
      AssertEquals(Format('on a %s, %d, the width', [host.ClassName, k]), w[k], b[k].Width);
      AssertEquals(Format('on a %s, %d, the height', [host.ClassName, k]), h[k], b[k].Height);
    end;
    host.Free;
  end;
end;

{ What LCL does with a form shown in a control of another form: the font belongs to the panel, and
  the form around it was at the new density all the time. }
procedure TTySizeFloorTest.NorInAPanelScaledAlone;
var
  host: TPanel;
  b: TControl;
  w, h: Integer;
begin
  host := TPanel.Create(FForm);
  host.Parent := FForm;
  host.SetBounds(0, 0, 700, 400);
  host.Font.PixelsPerInch := 192;
  b := Make(TTyButton, 'B');
  b.Parent := Panel(TTyStackPanel, FForm, host);
  AssertEquals('setup: the panel''s font', 192, TControlCrack(b).Font.PixelsPerInch);
  w := b.Constraints.EffectiveMinWidth;
  h := b.Constraints.EffectiveMinHeight;
  b.SetBounds(0, 0, w + 4, h + 4);
  host.AutoAdjustLayout(lapAutoAdjustForDPI, 192, 96, 0, 0);
  AssertEquals('the width', (w + 4) div 2, b.Width);
  AssertEquals('the height', (h + 4) div 2, b.Height);
end;

{ The cure is in the controls, and holds for whatever container they are in. }
procedure TTySizeFloorTest.NorInAContainerThatLaysOutAtOnce;
const
  CClasses: array[0..5] of TControlClass = (TTyLabel, TTyButton, TTyLabel, TTyCheckBox,
    TTyButtonGroup, TTyLabel);
var
  row: TRow;
  c: array[0..High(CClasses)] of TControl;
  w, h: array[0..High(CClasses)] of Integer;
  i: Integer;
begin
  row := TRow.Create(FForm);
  row.Parent := FForm;
  row.SetBounds(0, 0, 780, 100);
  for i := 0 to High(CClasses) do
  begin
    c[i] := Make(CClasses[i], 'C' + IntToStr(i));
    c[i].Parent := row;
    c[i].SetBounds(0, 0, c[i].Constraints.EffectiveMinWidth + 13,
      c[i].Constraints.EffectiveMinHeight + 3);
    w[i] := c[i].Width;
    h[i] := c[i].Height;
  end;
  AssertEquals('setup: side by side', c[0].Width + 5, c[1].Left);
  ToDensity(96, 192);
  ToDensity(192, 96);
  for i := 0 to High(CClasses) do
  begin
    AssertEquals(Format('%d, a %s, the width', [i, c[i].ClassName]), w[i], c[i].Width);
    AssertEquals(Format('%d, a %s, the height', [i, c[i].ClassName]), h[i], c[i].Height);
  end;
end;

{ A control scaled by itself keeps the font of a parent that nobody scales. Nothing is on its way
  then, and what it needs is measured in the font it has. }
procedure TTySizeFloorTest.WithoutTheParentsFontTheFloorIsMeasuredAllTheSame;
var
  b, fresh: TControl;
begin
  b := Make(TTyButton, 'B');
  b.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 192, 0, 0);
  AssertEquals('setup: the font of the form', 96, TControlCrack(b).Font.PixelsPerInch);
  TControlCrack(b).Caption := 'Quite another caption';
  fresh := Make(TTyButton, 'F');
  TControlCrack(fresh).Caption := 'Quite another caption';
  AssertEquals('the width', fresh.Constraints.EffectiveMinWidth, b.Constraints.EffectiveMinWidth);
  AssertEquals('the height', fresh.Constraints.EffectiveMinHeight,
    b.Constraints.EffectiveMinHeight);
end;

{ The pass came to its end long ago; what it waited for must not be waited for again. LCL holds the
  layout back while a control gets another parent, as it does in a pass. }
procedure TTySizeFloorTest.AnotherFormOfTheOldDensityIsMeasuredFor;
var
  other: TForm;
  b: TControl;
  h: Integer;
begin
  b := Make(TTyButton, 'B');
  h := b.Constraints.EffectiveMinHeight;
  ToDensity(96, 192);
  ToDensity(192, 96);
  AssertEquals('setup: as before', h, b.Constraints.EffectiveMinHeight);
  other := TForm.CreateNew(nil);
  try
    other.Font.PixelsPerInch := 192;
    b.Parent := other;
    AssertEquals('setup: its font', 192, TControlCrack(b).Font.PixelsPerInch);
    AssertTrue('the floor of the denser form', b.Constraints.EffectiveMinHeight > h + h div 2);
    b.Parent := FForm;
  finally
    other.Free;
  end;
end;

{ LCL scales the floor by the factor; what holds in the end is what is measured. For a font of its
  own there is nothing to wait for, whatever the density of the form around the panel. }
procedure TTySizeFloorTest.WithAFontOfItsOwnItIsMeasuredOnTheSpot;
var
  host: TPanel;
  b, fresh: TControl;
begin
  FForm.Font.PixelsPerInch := 192;
  host := TPanel.Create(FForm);
  host.Parent := FForm;
  host.Font.PixelsPerInch := 96;
  b := Make(TTyButton, 'B');
  b.Parent := host;
  TTyButton(b).Font.Italic := True;
  TTyButton(b).Font.PixelsPerInch := 96;
  b.Invalidate;
  host.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 192, 0, 0);
  AssertEquals('setup: scaled', 192, TTyButton(b).Font.PixelsPerInch);
  fresh := Make(TTyButton, 'F');
  TTyButton(fresh).Font.Italic := True;
  AssertEquals('the width', fresh.Constraints.EffectiveMinWidth, b.Constraints.EffectiveMinWidth);
  AssertEquals('the height', fresh.Constraints.EffectiveMinHeight,
    b.Constraints.EffectiveMinHeight);
end;

{ Scaled alone, while the application holds the layout back: the lock is not the one of a pass, and
  the font that is waited for does not come. The locks LCL takes to lay the form out say nothing
  about it either. }
procedure TTySizeFloorTest.ScaledAloneItIsMeasuredWhenItIsLaidOut;
var
  above: TPanel;
  l: TControl;
  h: Integer;
begin
  above := TPanel.Create(FForm);
  above.Align := alTop;
  above.Height := 20;
  above.Parent := FForm;
  l := Make(TTyLabel, 'L');
  l.Align := alClient;
  h := l.Constraints.EffectiveMinHeight;
  ShowForm;
  FForm.DisableAlign;
  try
    l.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 192, 0, 0);
    AssertEquals('setup: the floor is scaled', 2 * h, l.Constraints.EffectiveMinHeight);
    AssertEquals('setup: the font is not', 96, TControlCrack(l).Font.PixelsPerInch);
    above.Height := 50;
  finally
    FForm.EnableAlign;
  end;
  AssertEquals('setup: laid out', 50, l.Top);
  AssertEquals('it needs what its font needs', h, l.Constraints.EffectiveMinHeight);
end;

{ These panels keep the size a child has, and SetBounds does nothing for one that is to stay as it is.
  What a control has come to need -- by its caption, or by the font of another density, which comes
  after its size has been scaled -- was never given to it there. }
procedure TTySizeFloorTest.APanelGivesAChildTheRoomItNeeds;
var
  i, shown: Integer;
  p: TWinControl;
  b, next: TControl;
  s: string;
begin
  for shown := 0 to 1 do
  begin
    if shown = 1 then ShowForm;
    for i := 0 to High(CLayoutPanels) do
    begin
      p := Panel(CLayoutPanels[i], FForm, FForm);
      p.Width := 700;
      if p is TTyStackPanel then TTyStackPanel(p).Orientation := spoHorizontal;
      b := Make(TTyButton, Format('A%d%d', [shown, i]));
      next := Make(TTyButton, Format('B%d%d', [shown, i]));
      b.Parent := p;
      next.Parent := p;
      if p is TTyRelativePanel then
        with TTyRelativePanel(p).ControlCollection do
        begin
          ItemOf(b).AlignLeftWithPanel := True;
          ItemOf(next).RightOf := b;
        end;
      b.Width := 10;
      next.Width := 10;
      s := Format('%s, shown %d: ', [p.ClassName, shown]);
      AssertEquals(s + 'setup', b.Constraints.EffectiveMinWidth, b.Width);
      TControlCrack(b).Caption := 'A caption to measure, and longer than the one it had, by far';
      AssertTrue(s + 'setup: longer', b.Constraints.EffectiveMinWidth > 250);
      AssertEquals(s + 'as wide as it has to be', b.Constraints.EffectiveMinWidth, b.Width);
      AssertTrue(s + 'and the next one beside it', next.Left >= b.Left + b.Width);
      TControlCrack(b).Caption := 'A';   // wide enough for the next font: its height is all that changes
      b.Height := 1;
      TTyButton(b).StyleOverride := 'font-size: 40px;';
      AssertTrue(s + 'setup: larger letters', b.Constraints.EffectiveMinHeight > 30);
      AssertEquals(s + 'as high as it has to be', b.Constraints.EffectiveMinHeight, b.Height);
      next.Free;
      b.Free;
      p.Free;
    end;
  end;
end;

{ A child without rules stays as it was put, and its siblings go by what it is. }
procedure TTySizeFloorTest.ARelativePanelLeavesAChildWithoutRulesAlone;
var
  p: TTyRelativePanel;
  b, next: TControl;
  gap: Integer;
begin
  p := Panel(TTyRelativePanel, FForm, FForm) as TTyRelativePanel;
  p.Width := 900;
  b := Make(TTyButton, 'A');
  next := Make(TTyButton, 'B');
  b.Parent := p;
  next.Parent := p;
  b.SetBounds(30, 20, 10, 10);
  p.ControlCollection.ItemOf(next).RightOf := b;
  gap := next.Left - b.Left - b.Width;
  TControlCrack(b).Caption := 'A caption to measure, and longer than the one it had, by far';
  AssertTrue('setup: it needs more', b.Constraints.EffectiveMinWidth > b.Width);
  p.PerformLayout;
  AssertEquals('beside it as it is', gap, next.Left - b.Left - b.Width);
end;

{ A pass that is broken off leaves the form half scaled, and it has to work all the same. }
procedure TTySizeFloorTest.AnExceptionOnTheWayLeavesThePanelLaidOut;
var
  i, k: Integer;
  p: TWinControl;
  b: array[0..1] of TControl;
  boom: TRaiser;
  s: string;
begin
  for k := 0 to 1 do
  begin
    if k = 1 then ShowForm;
    for i := 0 to 1 do
    begin
      p := Panel(CLayoutPanels[i], FForm, FForm);
      if p is TTyStackPanel then TTyStackPanel(p).Orientation := spoHorizontal;
      p.Width := 1500;
      b[0] := Make(TTyButton, Format('A%d%d', [k, i]));
      b[1] := Make(TTyButton, Format('B%d%d', [k, i]));
      b[0].Parent := p;
      b[1].Parent := p;
      b[0].SetBounds(0, 0, 10, 10);
      b[1].SetBounds(0, 0, 10, 10);
      boom := TRaiser.Create(FForm);
      boom.Parent := FForm;   // scaled after the panel
      try
        ToDensity(96, 192);
        Fail('setup: it raises');
      except
        on EAbort do ;
      end;
      s := Format('%s, shown %d: ', [p.ClassName, k]);
      AssertTrue(s + 'setup: scaled', b[0].Constraints.EffectiveMinHeight >= 24);
      AssertTrue(s + 'side by side', Abs(b[1].Left - b[0].Left - b[0].Width) <= 2);
      b[0].Width := 400;
      AssertTrue(s + 'still, when one gets wider', Abs(b[1].Left - b[0].Left - b[0].Width) <= 2);
      TControlCrack(b[0]).Caption := 'A caption to measure, and longer than the one it had, by far';
      AssertTrue(s + 'a new caption is measured', b[0].Constraints.EffectiveMinWidth > 300);
      boom.Free;
      b[1].Free;
      b[0].Free;
      p.Free;
    end;
  end;
end;

procedure TTySizeFloorTest.SetSwitchHeight(Sender: TObject);
begin
  (FForm.FindComponent('S') as TControl).Height := (Sender as TControl).Height + 10;
end;

{ An OnChangeBounds runs in the middle of the pass, and what it gives the switch is a new height to
  an old font: together they make a width that belongs to neither density. }
procedure TTySizeFloorTest.ASwitchGivenAnotherHeightOnTheWayKeepsItsWidth;
var
  sw: TControl;
  p: TPanel;
  w: Integer;
begin
  sw := Make(TTyToggleSwitch, 'S');
  p := TPanel.Create(FForm);
  p.Parent := FForm;
  p.OnChangeBounds := @SetSwitchHeight;
  p.SetBounds(0, 300, 100, 40);
  AssertEquals('setup', 50, sw.Height);
  sw.Width := 1;
  w := sw.Width;
  ToDensity(96, 192);
  AssertEquals('setup: not scaled by the pass alone', 90, sw.Height);
  ToDensity(192, 96);
  AssertEquals('the height is as it was', 50, sw.Height);
  AssertEquals('and so is the width', w, sw.Width);
end;

{ Its least width goes with the height, and the parent hears of both together: of the width first, a
  container that lays out at once would do it for the switch as it was. }
procedure TTySizeFloorTest.ANewHeightOfASwitchIsToldOnce;
var
  host: THost;
  sw: TTyToggleSwitch;

  function Told: Integer;
  begin
    sw.SetBounds(0, 0, 500, 30);
    host.NTold := 0;
    sw.Height := 60;
    Result := host.NTold;
  end;

var
  bare: Integer;
begin
  host := THost.Create(FForm);
  host.Parent := FForm;
  host.SetBounds(0, 0, 700, 300);
  sw := Make(TTyToggleSwitch, 'S') as TTyToggleSwitch;
  sw.Parent := host;
  sw.Caption := '';
  bare := Told;
  AssertTrue('setup: it is told of a height', bare > 0);
  sw.Caption := 'A caption to measure';
  AssertEquals('as often as without a caption', bare, Told);
end;

initialization
  RegisterClasses([TTyButton, TTyCheckBox, TTyRadioButton, TTyToggleSwitch, TTyLabel,
    TTyButtonGroup, TTyGlyphButton, TTySpeedButton, TTyToolButton, TTyDropDownButton, TTyMenuButton,
    TTyColorButton]);
  RegisterTest(TTySizeFloorTest);
end.
